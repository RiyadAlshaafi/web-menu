begin;
do $test$
declare rid uuid:=gen_random_uuid(); owner_id uuid:=gen_random_uuid(); job uuid:=gen_random_uuid();
 source_r jsonb; tables jsonb:='{}'; snapshot jsonb; data jsonb; v jsonb; retry jsonb; t text; setup text; placeholder jsonb;
 rejected boolean; source_id uuid:=(select id from public.restaurants where slot=1); before_schema text;
begin
 -- Synthetic source snapshot uses fresh global UUIDs; the real two-project rehearsal
 -- also verifies a populated source without mutating its retained copy.
 select to_jsonb(r) into source_r from public.restaurants r where id=source_id;
 source_r:=jsonb_set(jsonb_set(source_r,'{id}',to_jsonb(rid)),'{name}','"Imported cafe"');
 foreach t in array private.cafe_move_tables() loop
  if t in ('payment_types','expense_categories') then
   execute format('select jsonb_agg(to_jsonb(r)||jsonb_build_object(''id'',gen_random_uuid(),''restaurant_id'',$1)) from public.%I r where restaurant_id=$2',t) into data using rid,source_id;
  else data:='[]'; end if;
  tables:=tables||jsonb_build_object(t,coalesce(data,'[]'));
 end loop;
 snapshot:=jsonb_build_object('format','tawla-cafe-move-v1','restaurant_id',rid,'source_url','https://original.supabase.co',
  'schema_fingerprint',public.cafe_move_schema()->>'fingerprint','restaurant',source_r,'tables',tables,
  'owners',jsonb_build_array(jsonb_build_object('id',owner_id,'email','moved-owner@example.com','profile',
   jsonb_build_object('id',owner_id,'restaurant_id',rid,'role','admin','display_name','Original owner','created_at',now()))),
  'images','[]'::jsonb,'qr_slugs','[]'::jsonb,'manifest',private.cafe_move_manifest(tables,source_r));
 select to_jsonb(r) into placeholder from public.restaurants r where slot=2;
 update public.restaurants set logo_url='https://custom.example/logo.png' where slot=3;
 assert not (public.cafe_move_available_slots()->'slots') @> '[3]'::jsonb,'inactive cafe with custom settings is not an empty destination';
 update public.restaurants set logo_url='' where slot=3;
 rejected:=false;
 begin perform public.cafe_move_import(snapshot-'images',gen_random_uuid(),3,'https://destination.supabase.co'); exception when raise_exception then rejected:=true; end;
 assert rejected,'missing image inventory cannot silently become an empty backup';
 rejected:=false;
 begin perform public.cafe_move_import(jsonb_set(snapshot,'{tables,payment_types,0,name_en}','"altered"'),gen_random_uuid(),3,'https://destination.supabase.co'); exception when raise_exception then rejected:=true; end;
 assert rejected,'tampered backup must fail manifest verification';
 assert not exists(select 1 from private.cafe_move_reservations where slot=3),'failed import rolls back reservation';
 before_schema:=public.cafe_move_schema()->>'fingerprint';
 create function public._move_future_behavior() returns integer language sql as 'select 1';
 assert public.cafe_move_schema()->>'fingerprint'<>before_schema,'behavior drift changes fingerprint even with equal columns';
 rejected:=false;
 begin perform public.cafe_move_import(snapshot,gen_random_uuid(),3,'https://destination.supabase.co'); exception when raise_exception then rejected:=true; end;
 assert rejected,'RPC behavior drift blocks restore';
 drop function public._move_future_behavior();
 perform public.cafe_move_reserve(job,2,rid);
 rejected:=false;
 begin perform public.cafe_move_reserve(gen_random_uuid(),2,gen_random_uuid()); exception when raise_exception then rejected:=true; end;
 assert rejected,'concurrent destination reservation rejected';
 v:=public.cafe_move_import(snapshot,job,2,'https://destination.supabase.co');
 assert (v->>'ok')::boolean and v->>'owner_email'='moved-owner@example.com','owner reconstruction contract';
 setup:=v->>'setup_code';
 retry:=public.cafe_move_import(snapshot,job,2,'https://destination.supabase.co');
 assert setup=retry->>'setup_code','same job import is idempotent';
 assert exists(select 1 from public.profiles where restaurant_id=source_id),'existing target owner is preserved';
 v:=public.cafe_move_verify(rid,job);
 assert not (v->>'ok')::boolean and not (v->>'owner_ready')::boolean,'cannot activate without owner';
 insert into auth.users(email,raw_user_meta_data,raw_app_meta_data) values('moved-owner@example.com',
  jsonb_build_object('slot',2,'setup_code',setup),jsonb_build_object('cafe_move_job',job,'cafe_move_restaurant',rid));
 v:=public.cafe_move_owner_setup(rid,job);
 assert (v->>'owner_ready')::boolean,'owner profile reconstructed';
 assert (select display_name from public.profiles where restaurant_id=rid)='Original owner','owner display metadata restored';
 assert (public.cafe_move_verify(rid,job)->>'ok')::boolean,'full manifest and owner verify';
 v:=public.cafe_move_cancel_owner(rid,job);
 assert (v->>'owner_id')::uuid=(select id from public.profiles where restaurant_id=rid),'only new owner selected for cleanup';
 update auth.users set raw_app_meta_data='{}' where id=(v->>'owner_id')::uuid;
 rejected:=false;
 begin perform public.cafe_move_cancel_owner(rid,job); exception when raise_exception then rejected:=true; end;
 assert rejected,'missing protected metadata forbids Auth deletion';
 update auth.users set raw_app_meta_data=jsonb_build_object('cafe_move_job',job,'cafe_move_restaurant',rid) where id=(v->>'owner_id')::uuid;
 rejected:=false;
 begin perform public.cafe_move_discard(rid,job); exception when raise_exception then rejected:=true; end;
 assert rejected,'cannot orphan an Auth owner by bypassing its cleanup';
 -- Trusted Auth delete is simulated by auth.users delete; its profile cascades.
 delete from auth.users where id=(v->>'owner_id')::uuid;
 assert public.cafe_move_cancel_owner(rid,job)->'owner_id'='null','owner deletion retry is idempotent';
 perform public.cafe_move_discard(rid,job);
 rejected:=false;
 begin perform public.cafe_move_import(snapshot,job,2,'https://destination.supabase.co'); exception when raise_exception then rejected:=true; end;
 assert rejected,'late forward worker cannot replay a discarded job';
 assert (select to_jsonb(r) from public.restaurants r where slot=2)=placeholder,'cancel restores pristine target slot';
 assert not exists(select 1 from public.restaurants where id=rid),'only imported cafe removed';
 assert exists(select 1 from public.profiles where restaurant_id=source_id),'existing cafe still untouched';
 -- A private tenant table must not evade inventory just because its name starts cafe_.
 create table private.cafe_future_unreviewed(restaurant_id uuid);
 rejected:=false;
 begin perform public.cafe_move_schema(); exception when raise_exception then rejected:=true; end;
 assert rejected,'unreviewed private tenant table blocks moves';
 drop table private.cafe_future_unreviewed;
 -- Numeric scale normalization survives JSON decoder/encoder round trips.
 assert private.cafe_move_canonical('{"amount":4.00,"items":[2.0]}')::text='{"items": [2], "amount": 4}', 'manifest numeric scale is canonical';
end $test$;
rollback;
