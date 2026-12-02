// Local-only rehearsal. No .env, real cafe, Supabase or network access.
// Optional runtime: npm install --prefix .work/sql_verify --save-exact --ignore-scripts --no-audit --no-fund @electric-sql/pglite@0.5.15
// Run: node tool/rehearse_full_backup.mjs
import {createRequire} from 'node:module';
import {readFile,readdir} from 'node:fs/promises';
import {randomUUID} from 'node:crypto';
import path from 'node:path';
const require=createRequire(new URL('../.work/sql_verify/package.json',import.meta.url));
const {PGlite}=require('@electric-sql/pglite');
const {pgcrypto}=require('@electric-sql/pglite/contrib/pgcrypto');
const root=path.resolve(import.meta.dirname,'..');
const files=(await readdir(path.join(root,'supabase/migrations'))).filter(x=>x.endsWith('.sql')).sort();
const run=async(db,f)=>db.exec((await readFile(path.join(root,f),'utf8')).replace(/^\uFEFF/,''));
const init=async()=>{const db=new PGlite({extensions:{pgcrypto}});await run(db,'supabase/tests/supabase_stubs.sql');for(const f of files)await run(db,`supabase/migrations/${f}`);await run(db,'supabase/tests/seed.sql');return db;};
const rpc=async(db,name,...args)=>(await db.query(`select public.${name}(${args.map((_,i)=>`$${i+1}`).join(',')}) as r`,args)).rows[0].r;
const must=(v,message)=>{if(!v)throw Error(message);};
const main=await init(),source=await init();
try {
 const rid=(await source.query('select id from public.restaurants where slot=1')).rows[0].id;
 const owner=(await source.query('select id from public.profiles where restaurant_id=$1',[rid])).rows[0].id;
 const device=randomUUID(),backupId=randomUUID(),restoreId=randomUUID();
 const mainBefore=JSON.stringify((await main.query('select jsonb_agg(to_jsonb(r) order by slot) r from public.restaurants r')).rows[0].r);
 await main.exec("insert into public.servers(id,name,url,publishable_key) values(2,'Secondary','https://secondary.supabase.co','sb_publishable_test')");
 const ack=async()=>{await source.exec('set role authenticated');await source.query("select set_config('request.jwt.claim.sub',$1,false)",[owner]);await rpc(source,'cafe_move_status',rid,device,0,0,1);await source.exec('reset role');};
 await source.query('update public.restaurants set name=$1 where id=$2',['Original cafe',rid]);
 await ack();
 const pause=async(id,kind,hash)=>{
  await rpc(main,'cafe_backup_route_pause',id,rid,2,1,kind,'[]');
  await rpc(source,'cafe_backup_begin',id,rid,kind,hash??null);
  await ack();
  must((await rpc(source,'cafe_backup_freeze',id)).ok,'all tills acknowledged');
 };
 const finish=async(id)=>{
  await rpc(main,'cafe_backup_route_end',id,true);
  must((await rpc(main,'cafe_backup_list_jobs')).jobs.some(j=>j.id===id),'recovery remains listed until local finish');
  await rpc(source,'cafe_backup_finish',id,true);
  await rpc(main,'cafe_backup_route_finalize',id,true);
 };
 await pause(backupId,'backup');
 const selected=await rpc(source,'cafe_backup_export',backupId,'https://secondary.supabase.co');
 await rpc(source,'cafe_backup_mark_archive',backupId,'a'.repeat(64),JSON.stringify(selected.manifest));
 await finish(backupId);
 await source.query('update public.restaurants set name=$1 where id=$2',['Current cafe',rid]);
 await rpc(source,'cafe_backup_check_restore',rid,JSON.stringify(selected));
 await pause(restoreId,'restore','b'.repeat(64));
 const safety=await rpc(source,'cafe_backup_export',restoreId,'https://secondary.supabase.co');
 must(safety.restaurant.name==='Current cafe','safety captures later settings');
 await rpc(source,'cafe_backup_mark_archive',restoreId,'c'.repeat(64),JSON.stringify(safety.manifest));
 await rpc(source,'cafe_backup_stage_images',restoreId,'[]');
 const commitArgs=[restoreId,JSON.stringify(selected),'https://secondary.supabase.co','b'.repeat(64),'Current cafe'];
 await rpc(source,'cafe_backup_restore_commit',...commitArgs);
 // Retry simulates a committed transaction whose HTTP response was lost.
 must((await rpc(source,'cafe_backup_restore_commit',...commitArgs)).stage==='restored','restore replay only returns its checkpoint');
 await rpc(main,'cafe_backup_route_end',restoreId,true);
 await finish(restoreId);
 const route=await rpc(main,'resolve_cafe_route',rid);
 must(route.server_id===2&&route.slot===1&&route.generation===2,'same server and slot; one generation change');
 must((await source.query('select name from public.restaurants where id=$1',[rid])).rows[0].name==='Original cafe','original settings restored');
 must((await source.query('select id from public.profiles where restaurant_id=$1',[rid])).rows[0].id===owner,'owner login unchanged');
 must(JSON.stringify((await main.query('select jsonb_agg(to_jsonb(r) order by slot) r from public.restaurants r')).rows[0].r)===mainBefore,'main project cafes untouched');
 must((await rpc(main,'cafe_backup_list_jobs')).jobs.length===0,'no incomplete jobs');
 console.log('PASS separate main/source projects: closed-cafe backup, automatic safety snapshot, same-cafe restore, lost commit response, discoverable recovery, unchanged server/slot/owner and isolated main cafes');
 const before=(await rpc(source,'cafe_move_schema')).fingerprint;
 await run(source,'supabase/rollbacks/20261109161643_full_cafe_backup.down.sql');
 await rpc(source,'cafe_move_schema');
 await run(source,'supabase/migrations/20261109161643_full_cafe_backup.sql');
 must((await rpc(source,'cafe_move_schema')).fingerprint===before,'rollback/reapply fingerprint stable');
 const regression=await init();
 try {await run(regression,'supabase/tests/full_cafe_backup_test.sql');} finally {await regression.close();}
 console.log('PASS rollback/reapply and full record/image restore regression');
} catch(e) {console.error('FAIL',e.message);process.exitCode=1;} finally {await main.close();await source.close();}
