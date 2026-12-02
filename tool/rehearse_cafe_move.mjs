// Local-only two-project rehearsal; never reads .env or contacts Supabase.
// Optional test runtime (pinned, outside app dependencies):
// npm install --prefix .work/sql_verify --save-exact --ignore-scripts --no-audit --no-fund @electric-sql/pglite@0.5.15
// Run from the repository: node tool/rehearse_cafe_move.mjs
import {createRequire} from 'node:module';
const require = createRequire(new URL('../.work/sql_verify/package.json', import.meta.url));
const {PGlite} = require('@electric-sql/pglite');
const {pgcrypto} = require('@electric-sql/pglite/contrib/pgcrypto');
import {readFile,readdir} from 'node:fs/promises';
import {randomUUID} from 'node:crypto';
import path from 'node:path';
const root=path.resolve(import.meta.dirname,'..');
const migrations=(await readdir(path.join(root,'supabase/migrations'))).filter(x=>x.endsWith('.sql')).sort();
const file=async(db,f)=>db.exec((await readFile(path.join(root,f),'utf8')).replace(/^\uFEFF/,''));
const init=async()=>{const db=new PGlite({extensions:{pgcrypto}});await file(db,'supabase/tests/supabase_stubs.sql');for(const f of migrations)await file(db,`supabase/migrations/${f}`);await file(db,'supabase/tests/seed.sql');return db;};
const rpc=async(db,name,...args)=>(await db.query(`select public.${name}(${args.map((_,i)=>`$${i+1}`).join(',')}) as r`,args)).rows[0].r;
const must=(v,m)=>{if(!v)throw Error(m);};
const rejects=async(f,m)=>{let failed=false;try{await f();}catch{failed=true;}must(failed,m);};
const source=await init(),target=await init();
try{
 await target.exec("update auth.users set email='existing-target-owner@example.com'");
 const rid=(await source.query('select id from public.restaurants where slot=1')).rows[0].id;
 const sourceOwner=(await source.query('select id from public.profiles where restaurant_id=$1',[rid])).rows[0].id;
 const keeper=JSON.stringify((await target.query('select to_jsonb(r) r from public.restaurants r where slot=1')).rows[0].r);
 const device=randomUUID(),job=randomUUID();
 await source.exec(`
 set session_replication_role=replica;
 do $$ declare rid uuid:=(select id from public.restaurants where slot=1); cid uuid; cat uuid; item uuid; sid uuid; ord uuid;
 begin
  update public.restaurants set name='Moving cafe',logo_url='https://source.supabase.co/storage/v1/object/public/menu-images/'||rid||'/logo.png' where id=rid;
  insert into public.cashiers(restaurant_id,name,initials,pin_hash) values(rid,'Migrating cashier','MC',extensions.crypt('1234',extensions.gen_salt('bf',4))) returning id into cid;
  insert into public.menu_categories(restaurant_id,name_en,name_ar,image_url) values(rid,'Drinks','مشروبات','https://external.example/cat.png') returning id into cat;
  insert into public.menu_items(restaurant_id,category_id,name_en,price,image_url,stock_qty) values(rid,cat,'Coffee',4,'https://source.supabase.co/storage/v1/object/public/menu-images/'||rid||'/coffee.png',17) returning id into item;
  insert into public.shifts(restaurant_id,cashier_id,closed_at,cash_sales,transaction_count) values(rid,cid,now(),8,1) returning id into sid;
  insert into public.orders(restaurant_id,cashier_id,status,service_type,client_id) values(rid,cid,'paid','takeout',gen_random_uuid()) returning id into ord;
  insert into public.order_lines(restaurant_id,order_id,menu_item_id,name,qty,unit_price) values(rid,ord,item,'Coffee',2,4);
  insert into public.payments(restaurant_id,order_id,total_due,cash_received,change_due,cashier_id,shift_id,client_id) values(rid,ord,8,10,2,cid,sid,gen_random_uuid());
  insert into public.shift_expenses(restaurant_id,shift_id,cashier_id,paid_to_cafe,amount,description) values(rid,sid,cid,true,2,'Test expense');
  insert into public.order_number_counters(restaurant_id,scope,last_value) values(rid,'day:261108',42);
  insert into public.dining_tables(restaurant_id,number,qr_slug) values(rid,'1','paired-move-table');
  insert into storage.objects(bucket_id,name,metadata) values('menu-images',rid||'/logo.png','{"size":8}'),('menu-images',rid||'/coffee.png','{"size":12}');
 end $$;
 set session_replication_role=origin;
 `);
 await source.exec(`set role authenticated; select set_config('request.jwt.claim.sub','${sourceOwner}',false)`);
 must((await rpc(source,'cafe_move_status',rid,device,0,0,1)).ok,'register source device');
 await source.exec('reset role');
 await source.exec("insert into public.servers(id,name,url,publishable_key) values(2,'Target','https://target.supabase.co','sb_publishable_target')");
 const pre=await rpc(source,'cafe_move_preflight',rid);must(pre.ready,'source is closed and ready');
 must(pre.schema_fingerprint===(await rpc(target,'cafe_move_schema')).fingerprint,'schema behavior fingerprints match across projects');
 await rpc(source,'cafe_move_create_job',job,rid,1,1,2,2,JSON.stringify(pre.qr_slugs));
 must((await rpc(target,'cafe_move_available_slots')).slots.includes(2),'pristine target slot offered');
 await rpc(target,'cafe_move_reserve',job,2,rid);
 await rejects(()=>rpc(target,'cafe_move_reserve',randomUUID(),2,randomUUID()),'slot race rejected');
 await rpc(source,'cafe_move_prepare',rid,job,2,2);
 await source.exec(`set role authenticated; select set_config('request.jwt.claim.sub','${sourceOwner}',false)`);
 await rpc(source,'cafe_move_status',rid,device,0,0,1);await source.exec('reset role');
 must((await rpc(source,'cafe_move_freeze',rid,job)).ok,'source frozen');
 const snapshot=await rpc(source,'cafe_move_export',rid,job,'https://source.supabase.co');
 must(snapshot.manifest.money.payments===8&&snapshot.manifest.money.expenses===2,'financial totals captured');
 const imported=await rpc(target,'cafe_move_import',JSON.stringify(snapshot),job,2,'https://target.supabase.co');
 must(imported.ok&&imported.setup_code,'selective import + owner setup');
 const retry=await rpc(target,'cafe_move_import',JSON.stringify(snapshot),job,2,'https://target.supabase.co');
 must(retry.setup_code===imported.setup_code,'import retry is idempotent');
 const beforeOwner=await rpc(target,'cafe_move_verify',rid,job);must(!beforeOwner.ok&&!beforeOwner.owner_ready,'owner required before activation');
 await target.exec(`create role supabase_auth_admin nologin; grant usage on schema auth to supabase_auth_admin; grant insert,select on auth.users to supabase_auth_admin; set session authorization supabase_auth_admin;`);
 await target.query('insert into auth.users(email,raw_user_meta_data,raw_app_meta_data) values($1,$2::jsonb,$3::jsonb)',[snapshot.owners[0].email,JSON.stringify({slot:2,setup_code:imported.setup_code}),JSON.stringify({cafe_move_job:job,cafe_move_restaurant:rid})]);
 await target.exec('set session authorization postgres');

 must((await rpc(target,'cafe_move_owner_setup',rid,job)).owner_ready,'supported Auth service bootstrap allowed on receiving target');
 const ownerToCancel=await rpc(target,'cafe_move_cancel_owner',rid,job);must(!!ownerToCancel.owner_id,'only exact move-created owner is cancellable');
 await target.exec(`create role supabase_storage_admin nologin; grant service_role to supabase_storage_admin; grant usage on schema storage to service_role; grant insert,select on storage.objects to service_role; set session authorization supabase_storage_admin; set role service_role;`);
 await rejects(()=>target.query('insert into storage.objects(bucket_id,name,metadata) values($1,$2,$3::jsonb)',['menu-images',`${rid}/logo.png`,'{"size":8}']),'unmarked service storage write fenced');
 await target.query("select set_config('request.headers',$1,false)",[JSON.stringify({'x-cafe-move-job':job})]);
 for(const image of snapshot.images)await target.query('insert into storage.objects(bucket_id,name,metadata) values($1,$2,$3::jsonb)',[image.bucket_id,image.name,JSON.stringify(image.metadata)]);
 await target.exec('reset role; set session authorization postgres');
 const verified=await rpc(target,'cafe_move_verify',rid,job);must(verified.ok,'all records, financial manifest, owner and image metadata verified');
 must((await target.query("select pin_hash=extensions.crypt('1234',pin_hash) as ok from public.cashiers where restaurant_id=$1",[rid])).rows[0].ok,'same cashier PIN remains valid');
 must((await target.query("select last_value from public.order_number_counters where restaurant_id=$1 and scope='day:261108'",[rid])).rows[0].last_value===42,'receipt counter preserved exactly');
 must((await target.query('select stock_qty,image_url from public.menu_items where restaurant_id=$1',[rid])).rows[0].stock_qty===17,'stock not applied twice');
 must((await target.query('select image_url from public.menu_items where restaurant_id=$1',[rid])).rows[0].image_url.startsWith('https://target.supabase.co/'),'owned URL rewritten');
 must((await target.query('select image_url from public.menu_categories where restaurant_id=$1',[rid])).rows[0].image_url==='https://external.example/cat.png','external URL preserved');
 await rpc(source,'cafe_move_set_stage',job,'source_moved');
 await rpc(source,'cafe_move_mark_moved',rid,job,2,2);await rpc(source,'cafe_move_cutover',job);
 must((await rpc(target,'cafe_move_activate',rid,job)).ok,'target activated after route cutover');
 await target.exec('grant update on storage.objects to service_role; set session authorization supabase_storage_admin; set role service_role');
 await target.query("select set_config('request.headers',$1,false)",[JSON.stringify({'x-cafe-move-job':job})]);
 await rejects(()=>target.query("update storage.objects set metadata='{}' where bucket_id='menu-images' and name=$1",[`${rid}/logo.png`]),'late migration storage writer cannot overwrite active images');
 await target.query("select set_config('request.headers','{}',false)");
 await target.query("update storage.objects set metadata=metadata where bucket_id='menu-images' and name=$1",[`${rid}/logo.png`]);
 await target.exec('reset role; set session authorization postgres');
 await rejects(()=>rpc(target,'cafe_move_discard',rid,job),'activated target cannot be discarded');
 await rejects(()=>rpc(target,'cafe_move_cancel_owner',rid,job),'activated owner cannot be removed');
 must(JSON.stringify((await target.query('select to_jsonb(r) r from public.restaurants r where slot=1')).rows[0].r)===keeper,'other target cafe unchanged');
 must((await source.query('select count(*) n from public.payments where restaurant_id=$1',[rid])).rows[0].n===1,'source retained read-only');
 console.log('PASS paired projects: complete records/money/PIN hashes/counters, idempotent import, Auth bootstrap, storage-role fence, URL rewrite, target isolation, cutover, late image writer and post-activation rollback blocks');
 const targetOwner=(await target.query('select id from public.profiles where restaurant_id=$1',[rid])).rows[0].id;
 await target.exec(`set role authenticated; select set_config('request.jwt.claim.sub','${targetOwner}',false)`);await rpc(target,'cafe_move_status',rid,device,0,0,1);await target.exec('reset role');
 must((await rpc(target,'cafe_move_prepare',rid,randomUUID(),3,3)).ok,'previous receiving target can begin a later move');
 console.log('PASS subsequent move: active imported cafe prepares for third server');
}catch(e){console.error('FAIL',e.message);process.exitCode=1;}finally{await source.close();await target.close();}

