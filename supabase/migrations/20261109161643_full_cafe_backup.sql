-- Full cafe archives are local encrypted files. These rows contain checkpoints only.
create table private.cafe_backup_routes (
  id uuid primary key,
  restaurant_id uuid not null,
  server_id integer not null,
  slot integer not null check(slot between 1 and 8),
  kind text not null check(kind in ('backup','restore')),
  phase text not null default 'paused' check(phase in ('paused','unpaused','completed','cancelled')),
  previous_job_id uuid,
  success boolean,
  created_at timestamptz not null default now()
);
create unique index cafe_backup_one_route on private.cafe_backup_routes(restaurant_id)
  where phase in ('paused','unpaused');
create table private.cafe_backup_jobs (
  id uuid primary key,
  restaurant_id uuid not null references public.restaurants(id),
  kind text not null check(kind in ('backup','restore')),
  stage text not null default 'preparing' check(stage in ('preparing','frozen','backup_verified','staging','restored','cancelling','completed','cancelled')),
  previous_lock jsonb,
  restore_hash text,
  archive_hash text,
  archive_manifest jsonb,
  image_map jsonb not null default '[]',
  restored_manifest jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index cafe_backup_one_job on private.cafe_backup_jobs(restaurant_id)
  where stage not in ('completed','cancelled');
alter table private.cafe_backup_routes enable row level security;
alter table private.cafe_backup_jobs enable row level security;
revoke all on private.cafe_backup_routes,private.cafe_backup_jobs from public,anon,authenticated,service_role;

create function private.cafe_backup_locked_job(p_id uuid) returns private.cafe_backup_jobs
language plpgsql set search_path='' as $$
declare j private.cafe_backup_jobs;
begin
 select * into j from private.cafe_backup_jobs where id=p_id;
 if j.id is null then return j; end if;
 perform pg_advisory_xact_lock(hashtext('cafe-server-move'),hashtext(j.restaurant_id::text));
 select * into j from private.cafe_backup_jobs where id=p_id for update;
 return j;
end $$;

create function public.cafe_backup_route_pause(p_id uuid,p_restaurant_id uuid,p_server_id integer,p_slot integer,p_kind text,p_aliases jsonb)
returns jsonb language plpgsql set search_path='' as $$
declare j private.cafe_backup_routes; r private.cafe_routes; alias text;
begin
 perform private.cafe_move_admin();
 if p_id is null or p_restaurant_id is null or p_server_id is null or p_server_id not between 1 and 99
  or p_slot is null or p_slot not between 1 and 8 or p_kind is null or p_kind not in ('backup','restore')
  or jsonb_typeof(p_aliases) is distinct from 'array' then raise exception 'Invalid backup operation'; end if;
 if p_server_id<>1 and not exists(select 1 from public.servers where id=p_server_id and active) then raise exception 'Server is no longer registered'; end if;
 perform pg_advisory_xact_lock(hashtext('cafe-server-move'),hashtext(p_restaurant_id::text));
 select * into j from private.cafe_backup_routes where id=p_id for update;
 if found then
  if j.restaurant_id<>p_restaurant_id or j.server_id<>p_server_id or j.slot<>p_slot or j.kind<>p_kind then raise exception 'Backup operation identity changed'; end if;
  return to_jsonb(j)||jsonb_build_object('ok',true);
 end if;
 if exists(select 1 from private.cafe_move_jobs where restaurant_id=p_restaurant_id and stage not in ('completed','cancelled')) then raise exception 'Finish the existing server move first'; end if;
 select * into r from private.cafe_routes where restaurant_id=p_restaurant_id for update;
 if found and (r.state<>'active' or r.server_id<>p_server_id or r.slot<>p_slot) then raise exception 'Cafe location changed or another operation is active'; end if;
 insert into private.cafe_backup_routes(id,restaurant_id,server_id,slot,kind,previous_job_id)
 values(p_id,p_restaurant_id,p_server_id,p_slot,p_kind,r.job_id);
 insert into private.cafe_routes(restaurant_id,source_server_id,source_slot,server_id,slot,state,job_id)
 values(p_restaurant_id,p_server_id,p_slot,p_server_id,p_slot,'preparing',p_id)
 on conflict(restaurant_id) do update set state='preparing',job_id=p_id;
 for alias in select jsonb_array_elements_text(p_aliases) loop
  if alias is null or length(alias) not between 1 and 256 then raise exception 'Invalid QR alias'; end if;
  if exists(select 1 from private.cafe_route_aliases where qr_slug=alias and restaurant_id<>p_restaurant_id)
   or exists(select 1 from public.dining_tables where qr_slug=alias and restaurant_id<>p_restaurant_id) then raise exception 'A QR alias belongs to another cafe'; end if;
  insert into private.cafe_route_aliases values(alias,p_restaurant_id) on conflict(qr_slug) do nothing;
 end loop;
 return jsonb_build_object('ok',true,'phase','paused');
end $$;

create function public.cafe_backup_route_job(p_id uuid) returns jsonb
language plpgsql set search_path='' as $$
declare j private.cafe_backup_routes;
begin
 perform private.cafe_move_admin(); select * into j from private.cafe_backup_routes where id=p_id;
 if not found then return jsonb_build_object('ok',true,'found',false); end if;
 return to_jsonb(j)||jsonb_build_object('ok',true,'found',true);
end $$;

create function public.cafe_backup_list_jobs() returns jsonb
language plpgsql set search_path='' as $$
begin
 perform private.cafe_move_admin();
 return jsonb_build_object('ok',true,'jobs',coalesce((select jsonb_agg(to_jsonb(j) order by j.created_at) from private.cafe_backup_routes j where phase in ('paused','unpaused')),'[]'));
end $$;

create function public.cafe_backup_route_end(p_id uuid,p_success boolean) returns jsonb
language plpgsql set search_path='' as $$
declare j private.cafe_backup_routes;
begin
 perform private.cafe_move_admin(); select * into j from private.cafe_backup_routes where id=p_id for update;
 if not found or p_success is null then raise exception 'Backup operation not found'; end if;
 if j.phase<>'paused' then
  if j.success is distinct from p_success then raise exception 'Operation outcome cannot change'; end if;
  return jsonb_build_object('ok',true,'phase',j.phase);
 end if;
 update private.cafe_routes set state='active',job_id=j.previous_job_id,
  generation=generation+case when p_success and j.kind='restore' then 1 else 0 end
 where restaurant_id=j.restaurant_id and job_id=p_id and server_id=j.server_id and slot=j.slot;
 if not found then raise exception 'Cafe route changed during backup'; end if;
 update private.cafe_backup_routes set phase='unpaused',success=p_success where id=p_id;
 return jsonb_build_object('ok',true,'phase','unpaused');
end $$;

create function public.cafe_backup_route_finalize(p_id uuid,p_success boolean) returns jsonb
language plpgsql set search_path='' as $$
begin
 perform private.cafe_move_admin();
 if not exists(select 1 from private.cafe_backup_routes where id=p_id and phase in ('unpaused','completed','cancelled') and success=p_success) then raise exception 'Finish reopening the cafe first'; end if;
 update private.cafe_backup_routes set phase=case when p_success then 'completed' else 'cancelled' end where id=p_id;
 return jsonb_build_object('ok',true);
end $$;

create function public.cafe_backup_begin(p_id uuid,p_restaurant_id uuid,p_kind text,p_restore_hash text default null) returns jsonb
language plpgsql set search_path='' as $$
declare j private.cafe_backup_jobs; l private.cafe_move_locks; pre jsonb;
begin
 perform private.cafe_move_admin(); perform private.cafe_move_inventory();
 if p_id is null or p_restaurant_id is null or p_kind is null or p_kind not in ('backup','restore')
  or (p_kind='restore' and (p_restore_hash is null or p_restore_hash!~'^[a-f0-9]{64}$')) then raise exception 'Invalid backup operation'; end if;
 perform pg_advisory_xact_lock(hashtext('cafe-server-move'),hashtext(p_restaurant_id::text));
 select * into j from private.cafe_backup_jobs where id=p_id for update;
 if found then
  if j.restaurant_id<>p_restaurant_id or j.kind<>p_kind or j.restore_hash is distinct from p_restore_hash then raise exception 'Backup identity or selected restore file changed'; end if;
  return to_jsonb(j)||jsonb_build_object('ok',true);
 end if;
 select * into l from private.cafe_move_locks where restaurant_id=p_restaurant_id for update;
 if found and l.state<>'active' then raise exception 'Finish the existing maintenance operation first'; end if;
 pre:=public.cafe_move_preflight(p_restaurant_id);
 if not (pre->>'ready')::boolean then return jsonb_build_object('ok',false,'error','Close all work and connect every updated till first','blockers',pre->'blockers'); end if;
 insert into private.cafe_backup_jobs(id,restaurant_id,kind,previous_lock,restore_hash)
 values(p_id,p_restaurant_id,p_kind,case when l.restaurant_id is null then null else to_jsonb(l) end,p_restore_hash);
 insert into private.cafe_move_locks(restaurant_id,job_id,state) values(p_restaurant_id,p_id,'preparing')
 on conflict(restaurant_id) do update set job_id=p_id,state='preparing',updated_at=now();
 return jsonb_build_object('ok',true,'stage','preparing');
end $$;

create function public.cafe_backup_job(p_id uuid) returns jsonb
language plpgsql set search_path='' as $$
declare j private.cafe_backup_jobs;
begin
 perform private.cafe_move_admin(); select * into j from private.cafe_backup_jobs where id=p_id;
 if not found then return jsonb_build_object('ok',true,'found',false); end if;
 return to_jsonb(j)||jsonb_build_object('ok',true,'found',true);
end $$;

create function public.cafe_backup_freeze(p_id uuid) returns jsonb
language plpgsql set search_path='' as $$
declare j private.cafe_backup_jobs; result jsonb;
begin
 perform private.cafe_move_admin(); j:=private.cafe_backup_locked_job(p_id);
 if j.id is null or j.stage not in ('preparing','frozen') then raise exception 'Backup is not preparing'; end if;
 result:=public.cafe_move_freeze(j.restaurant_id,p_id);
 if (result->>'ok')::boolean then update private.cafe_backup_jobs set stage='frozen',updated_at=now() where id=p_id; end if;
 return result;
end $$;

create function private.cafe_backup_data_schema() returns text
language sql stable set search_path='' as $$
 select md5(string_agg(x.signature,E'\n' order by x.signature)) from (
  select c.table_name||'.'||c.column_name||':'||c.udt_name||':'||c.is_nullable as signature
  from information_schema.columns c where c.table_schema='public' and (c.table_name='restaurants' or c.table_name=any(private.cafe_move_tables()))
  union all
  select c.relname||':'||pg_get_constraintdef(k.oid) from pg_constraint k join pg_class c on c.oid=k.conrelid join pg_namespace n on n.oid=c.relnamespace
  where n.nspname='public' and (c.relname='restaurants' or c.relname=any(private.cafe_move_tables()))
 ) x;
$$;

create function public.cafe_backup_export(p_id uuid,p_source_url text) returns jsonb
language plpgsql set search_path='' set timezone='UTC' as $$
declare j private.cafe_backup_jobs; snapshot jsonb;
begin
 perform private.cafe_move_admin(); select * into j from private.cafe_backup_jobs where id=p_id;
 if not found or j.stage<>'frozen' then raise exception 'Freeze the cafe before creating its archive'; end if;
 snapshot:=public.cafe_move_export(j.restaurant_id,p_id,p_source_url);
 return snapshot||jsonb_build_object('backup_format','tawla-full-backup-v1','backup_data_schema',private.cafe_backup_data_schema(),'captured_at',now());
end $$;

create function public.cafe_backup_mark_archive(p_id uuid,p_hash text,p_manifest jsonb) returns jsonb
language plpgsql set search_path='' set timezone='UTC' as $$
declare j private.cafe_backup_jobs; r jsonb;
begin
 perform private.cafe_move_admin(); select * into j from private.cafe_backup_jobs where id=p_id for update;
 if not found or p_hash is null or p_hash!~'^[a-f0-9]{64}$' then raise exception 'Invalid archive proof'; end if;
 if j.archive_hash is not null then
  if j.archive_hash<>p_hash or j.archive_manifest is distinct from p_manifest then raise exception 'Choose the original verified archive'; end if;
  return jsonb_build_object('ok',true,'stage',j.stage);
 end if;
 if j.stage<>'frozen' then raise exception 'Cafe must remain frozen until archive verification'; end if;
 select to_jsonb(x) into r from public.restaurants x where id=j.restaurant_id;
 if p_manifest is distinct from private.cafe_move_manifest(private.cafe_move_rows(j.restaurant_id),r) then raise exception 'Archive records do not match the frozen cafe'; end if;
 update private.cafe_backup_jobs set archive_hash=p_hash,archive_manifest=p_manifest,stage='backup_verified',updated_at=now() where id=p_id;
 return jsonb_build_object('ok',true,'stage','backup_verified');
end $$;

create function private.cafe_backup_validate_snapshot(p_restaurant_id uuid,p_snapshot jsonb) returns void
language plpgsql set search_path='' as $$
declare t text; image jsonb;
begin
 perform private.cafe_move_inventory();
 if jsonb_typeof(p_snapshot) is distinct from 'object' or p_snapshot->>'backup_format' is distinct from 'tawla-full-backup-v1'
  or p_snapshot->>'backup_data_schema' is distinct from private.cafe_backup_data_schema()
  or p_snapshot->>'restaurant_id' is distinct from p_restaurant_id::text
  or p_snapshot->'restaurant'->>'id' is distinct from p_restaurant_id::text
  or coalesce(p_snapshot->>'source_url','')!~'^https://[a-z0-9-]+\.supabase\.co$' then raise exception 'Backup identity, format or data schema does not match this cafe'; end if;
 if jsonb_typeof(p_snapshot->'tables') is distinct from 'object'
  or (select count(*) from jsonb_object_keys(p_snapshot->'tables'))<>cardinality(private.cafe_move_tables())
  or exists(select 1 from jsonb_object_keys(p_snapshot->'tables') k where not k=any(private.cafe_move_tables()))
  or jsonb_typeof(p_snapshot->'images') is distinct from 'array' then raise exception 'Incomplete backup inventory'; end if;
 foreach t in array private.cafe_move_tables() loop
  if jsonb_typeof(p_snapshot->'tables'->t) is distinct from 'array'
   or exists(select 1 from jsonb_array_elements(p_snapshot->'tables'->t) v where v->>'restaurant_id' is distinct from p_restaurant_id::text) then raise exception 'Backup contains another cafe or malformed records'; end if;
 end loop;
 if p_snapshot->'manifest' is distinct from private.cafe_move_manifest(p_snapshot->'tables',p_snapshot->'restaurant') then raise exception 'Backup record manifest failed'; end if;
 for image in select value from jsonb_array_elements(p_snapshot->'images') loop
  if image->>'bucket_id' is distinct from 'menu-images' or image->>'name' is null
   or not starts_with(image->>'name',p_restaurant_id::text||'/') or image->>'name'~'(^|/)\.{1,2}(/|$)' or position(chr(92) in image->>'name')>0 then raise exception 'Backup image belongs to another cafe or has an unsafe name'; end if;
 end loop;
 if (select count(distinct v->>'name') from jsonb_array_elements(p_snapshot->'images') v)<>jsonb_array_length(p_snapshot->'images') then raise exception 'Duplicate backup images'; end if;
end $$;

create function public.cafe_backup_check_restore(p_restaurant_id uuid,p_snapshot jsonb) returns jsonb
language plpgsql set search_path='' as $$
begin
 perform private.cafe_move_admin(); perform private.cafe_backup_validate_snapshot(p_restaurant_id,p_snapshot);
 if not exists(select 1 from public.restaurants where id=p_restaurant_id) then raise exception 'The selected cafe no longer exists'; end if;
 return jsonb_build_object('ok',true,'manifest',p_snapshot->'manifest','qr_slugs',
  coalesce((select jsonb_agg(v->>'qr_slug') from jsonb_array_elements(p_snapshot->'tables'->'dining_tables') v where coalesce(v->>'qr_slug','')<>''),'[]'));
end $$;

create function public.cafe_backup_stage_images(p_id uuid,p_images jsonb) returns jsonb
language plpgsql set search_path='' as $$
declare j private.cafe_backup_jobs; image jsonb;
begin
 perform private.cafe_move_admin(); select * into j from private.cafe_backup_jobs where id=p_id for update;
 if not found or j.kind<>'restore' or j.stage not in ('backup_verified','staging') or j.archive_hash is null
  or jsonb_typeof(p_images) is distinct from 'array' then raise exception 'Verify the safety backup before staging images'; end if;
 if j.stage='staging' then
  if j.image_map is distinct from p_images then raise exception 'The restore image plan changed'; end if;
  return jsonb_build_object('ok',true);
 end if;
 for image in select value from jsonb_array_elements(p_images) loop
  if image->>'old_name' is null or not starts_with(image->>'old_name',j.restaurant_id::text||'/')
   or image->>'new_name' is null or image->>'new_name'!~('^'||j.restaurant_id::text||'/_restores/'||p_id::text||'/[a-f0-9]{64}$')
   or coalesce(image->>'size','')!~'^[0-9]{1,9}$' or coalesce(image->>'sha256','')!~'^[a-f0-9]{64}$' then raise exception 'Invalid restore image plan'; end if;
 end loop;
 if (select count(distinct v->>'old_name') from jsonb_array_elements(p_images) v)<>jsonb_array_length(p_images)
  or (select count(distinct v->>'new_name') from jsonb_array_elements(p_images) v)<>jsonb_array_length(p_images) then raise exception 'Duplicate restore image names'; end if;
 update private.cafe_backup_jobs set stage='staging',image_map=p_images,updated_at=now() where id=p_id;
 return jsonb_build_object('ok',true);
end $$;

create function private.cafe_backup_image_url(p_value text,p_source_url text,p_target_url text,p_restaurant_id uuid,p_images jsonb) returns text
language plpgsql immutable set search_path='' as $$
declare image jsonb; prefix text:=p_source_url||'/storage/v1/object/public/menu-images/';
begin
 if p_value is null or not starts_with(p_value,prefix||p_restaurant_id::text||'/') then return p_value; end if;
 for image in select value from jsonb_array_elements(p_images) loop
  if p_value=prefix||(image->>'old_name') or p_value=prefix||(image->>'encoded_name') then
   return p_target_url||'/storage/v1/object/public/menu-images/'||(image->>'new_name');
  end if;
 end loop;
 raise exception 'A cafe image is missing from the restore archive';
end $$;

create function public.cafe_backup_restore_commit(p_id uuid,p_snapshot jsonb,p_target_url text,p_hash text,p_confirm_name text) returns jsonb
language plpgsql set search_path='' set timezone='UTC' as $$
declare j private.cafe_backup_jobs; current_r jsonb; r jsonb; data jsonb; t text; changed jsonb; image jsonb;
 expected jsonb; actual jsonb; replication text; assignments text;
begin
 perform private.cafe_move_admin(); j:=private.cafe_backup_locked_job(p_id);
 if j.id is null or j.kind<>'restore' then raise exception 'Restore job not found'; end if;
 if j.restore_hash is distinct from p_hash then raise exception 'The selected restore file changed'; end if;
 if j.stage in ('restored','completed') then return jsonb_build_object('ok',true,'stage',j.stage,'manifest',j.restored_manifest); end if;
 if j.stage<>'staging' or j.archive_hash is null or j.restore_hash is distinct from p_hash then raise exception 'Safety backup or selected archive is not verified'; end if;
 if p_target_url is null or p_target_url!~'^https://[a-z0-9-]+\.supabase\.co$' then raise exception 'Invalid server URL'; end if;
 perform pg_advisory_xact_lock(hashtext('cafe-server-move'),hashtext(j.restaurant_id::text));
 if not exists(select 1 from private.cafe_move_locks where restaurant_id=j.restaurant_id and job_id=p_id and state='frozen') then raise exception 'Cafe must remain frozen'; end if;
 perform private.cafe_backup_validate_snapshot(j.restaurant_id,p_snapshot);
 select to_jsonb(x) into current_r from public.restaurants x where id=j.restaurant_id;
 if (case when nullif(btrim(current_r->>'name'),'') is null then j.restaurant_id::text else current_r->>'name' end) is distinct from p_confirm_name then raise exception 'Cafe name changed; verify the selected cafe before restoring'; end if;
 if j.archive_manifest is distinct from private.cafe_move_manifest(private.cafe_move_rows(j.restaurant_id),current_r) then raise exception 'Cafe changed after its safety backup'; end if;
 if jsonb_array_length(j.image_map)<>jsonb_array_length(p_snapshot->'images') then raise exception 'Restore image count does not match the archive'; end if;
 for image in select value from jsonb_array_elements(j.image_map) loop
  if not exists(select 1 from jsonb_array_elements(p_snapshot->'images') v where v->>'name'=image->>'old_name')
   or not exists(select 1 from storage.objects o where o.bucket_id='menu-images' and o.name=image->>'new_name' and o.metadata->>'size'=image->>'size') then raise exception 'A restored image has not been staged completely'; end if;
 end loop;
 r:=p_snapshot->'restaurant'; data:=p_snapshot->'tables';
 -- Restore cafe settings while preserving location, creation identity and suspension.
 foreach t in array array['id','slot','slug','created_at','active','suspended_at','public_menu_url'] loop
  if current_r?t then r:=jsonb_set(r,array[t],current_r->t); end if;
 end loop;
 r:=jsonb_set(r,'{logo_url}',coalesce(to_jsonb(private.cafe_backup_image_url(r->>'logo_url',p_snapshot->>'source_url',p_target_url,j.restaurant_id,j.image_map)),'null'));
 foreach t in array array['menu_categories','menu_items'] loop
  select coalesce(jsonb_agg(case when v?'image_url' then jsonb_set(v,'{image_url}',coalesce(to_jsonb(private.cafe_backup_image_url(v->>'image_url',p_snapshot->>'source_url',p_target_url,j.restaurant_id,j.image_map)),'null')) else v end),'[]') into changed
  from jsonb_array_elements(data->t) v;
  data:=jsonb_set(data,array[t],changed);
 end loop;
 expected:=private.cafe_move_manifest(data,r);
 replication:=current_setting('session_replication_role'); perform set_config('session_replication_role','replica',true);
 delete from public.cashier_presence where restaurant_id=j.restaurant_id;
 delete from public.cashier_sessions where restaurant_id=j.restaurant_id;
 delete from public.table_claims where restaurant_id=j.restaurant_id;
 foreach t in array private.cafe_move_tables() loop execute format('delete from public.%I where restaurant_id=$1',t) using j.restaurant_id; end loop;
 select string_agg(format('%I=x.%I',a.attname,a.attname),',' order by a.attnum) into assignments
  from pg_attribute a where a.attrelid='public.restaurants'::regclass and a.attnum>0 and not a.attisdropped and a.attname<>'id';
 execute format('update public.restaurants r set %s from jsonb_populate_record(null::public.restaurants,$1) x where r.id=$2',assignments) using r,j.restaurant_id;
 foreach t in array private.cafe_move_tables() loop
  execute format('insert into public.%I select * from jsonb_populate_recordset(null::public.%I,$1)',t,t) using data->t;
 end loop;
 perform set_config('session_replication_role',replication,true);
 perform private.cafe_move_validate_refs(j.restaurant_id);
 select to_jsonb(x) into current_r from public.restaurants x where id=j.restaurant_id;
 actual:=private.cafe_move_manifest(private.cafe_move_rows(j.restaurant_id),current_r);
 if actual is distinct from expected then raise exception 'Restored records or financial totals did not match'; end if;
 update private.cafe_move_devices set session_id=null,ack_job=null where restaurant_id=j.restaurant_id;
 update private.cafe_backup_jobs set stage='restored',restored_manifest=actual,updated_at=now() where id=p_id;
 return jsonb_build_object('ok',true,'stage','restored','manifest',actual);
exception when others then
 if replication is not null then perform set_config('session_replication_role',replication,true); end if;
 raise;
end $$;

create function public.cafe_backup_cancel_claim(p_id uuid,p_restaurant_id uuid default null,p_kind text default null) returns jsonb
language plpgsql set search_path='' as $$
declare j private.cafe_backup_jobs;
begin
 perform private.cafe_move_admin(); j:=private.cafe_backup_locked_job(p_id);
 if j.id is null then
  if p_restaurant_id is null or p_kind is null or p_kind not in ('backup','restore') then return jsonb_build_object('ok',true,'found',false); end if;
  perform pg_advisory_xact_lock(hashtext('cafe-server-move'),hashtext(p_restaurant_id::text));
  select * into j from private.cafe_backup_jobs where id=p_id for update;
  if j.id is null then
   -- Fence a delayed begin even when cancellation wins before local preparation.
   insert into private.cafe_backup_jobs(id,restaurant_id,kind,stage) values(p_id,p_restaurant_id,p_kind,'cancelled') returning * into j;
   return to_jsonb(j)||jsonb_build_object('ok',true);
  end if;
 end if;
 if (p_restaurant_id is not null and j.restaurant_id<>p_restaurant_id) or (p_kind is not null and j.kind<>p_kind) then raise exception 'Cancellation identity changed'; end if;
 perform pg_advisory_xact_lock(hashtext('cafe-server-move'),hashtext(j.restaurant_id::text));
 if j.stage in ('restored','completed') or (j.kind='backup' and j.stage='backup_verified') then raise exception 'This operation must resume to completion; it cannot be cancelled now'; end if;
 if j.stage='cancelled' then return to_jsonb(j)||jsonb_build_object('ok',true); end if;
 update private.cafe_backup_jobs set stage='cancelling',updated_at=now() where id=p_id;
 update private.cafe_move_locks set state='cancelling',updated_at=now() where restaurant_id=j.restaurant_id and job_id=p_id;
 return to_jsonb(j)||jsonb_build_object('ok',true,'stage','cancelling');
end $$;

create function public.cafe_backup_finish(p_id uuid,p_success boolean) returns jsonb
language plpgsql set search_path='' as $$
declare j private.cafe_backup_jobs;
begin
 perform private.cafe_move_admin(); j:=private.cafe_backup_locked_job(p_id);
 if j.id is null or p_success is null then raise exception 'Backup operation not found'; end if;
 if j.stage in ('completed','cancelled') then
  if (j.stage='completed')<>p_success then raise exception 'Operation outcome cannot change'; end if;
  return jsonb_build_object('ok',true,'stage',j.stage);
 end if;
 if (p_success and not ((j.kind='backup' and j.stage='backup_verified') or (j.kind='restore' and j.stage='restored')))
  or (not p_success and j.stage<>'cancelling') then raise exception 'The operation is not ready to finish'; end if;
 perform pg_advisory_xact_lock(hashtext('cafe-server-move'),hashtext(j.restaurant_id::text));
 if not p_success and exists(select 1 from storage.objects o where o.bucket_id='menu-images' and o.name in (select v->>'new_name' from jsonb_array_elements(j.image_map) v)) then raise exception 'Remove only this cancelled restore image staging first'; end if;
 if not exists(select 1 from private.cafe_move_locks where restaurant_id=j.restaurant_id and job_id=p_id) then raise exception 'Maintenance lock changed'; end if;
 delete from private.cafe_move_locks where restaurant_id=j.restaurant_id and job_id=p_id;
 if j.previous_lock is not null then insert into private.cafe_move_locks select * from jsonb_populate_record(null::private.cafe_move_locks,j.previous_lock); end if;
 update private.cafe_backup_jobs set stage=case when p_success then 'completed' else 'cancelled' end,updated_at=now() where id=p_id;
 return jsonb_build_object('ok',true,'stage',case when p_success then 'completed' else 'cancelled' end);
end $$;

create function private.cafe_backup_storage_allowed(p_restaurant_id uuid,p_old_name text,p_new_name text,p_op text) returns boolean
language plpgsql security definer set search_path='' as $$
declare j private.cafe_backup_jobs; requested text;
begin
 if current_setting('role',true) is distinct from 'service_role' then return false; end if;
 requested:=coalesce(nullif(current_setting('request.headers',true),''),'{}')::jsonb->>'x-cafe-move-job';
 if requested is null then return false; end if;
 perform pg_advisory_xact_lock_shared(hashtext('cafe-server-move'),hashtext(p_restaurant_id::text));
 select * into j from private.cafe_backup_jobs where id::text=requested and restaurant_id=p_restaurant_id;
 if not found or j.kind<>'restore' or j.stage not in ('staging','cancelling')
  or not exists(select 1 from private.cafe_move_locks where restaurant_id=p_restaurant_id and job_id=j.id and state in ('frozen','cancelling')) then return false; end if;
 if j.stage='cancelling' and p_op<>'DELETE' then return false; end if;
 if p_old_name is not null and not exists(select 1 from jsonb_array_elements(j.image_map) v where v->>'new_name'=p_old_name) then return false; end if;
 if p_new_name is not null and not exists(select 1 from jsonb_array_elements(j.image_map) v where v->>'new_name'=p_new_name) then return false; end if;
 return p_old_name is not null or p_new_name is not null;
end $$;

-- Pause every guest RPC through the shared table lookup during local maintenance.
create or replace function private.table_for_slug(p_qr_slug text) returns public.dining_tables
language plpgsql stable security definer set search_path='' as $$
declare t public.dining_tables;
begin
 select x.* into t from public.dining_tables x join public.restaurants r on r.id=x.restaurant_id
 where x.qr_slug=nullif(btrim(coalesce(p_qr_slug,'')),'') and not x.archived and r.suspended_at is null limit 1;
 if t.id is not null and exists(select 1 from private.cafe_backup_jobs where restaurant_id=t.restaurant_id and stage not in ('completed','cancelled')) then raise exception 'cafe_maintenance'; end if;
 return t;
end $$;

-- Generated compatibility hooks; existing move behavior remains guarded.
create or replace function private.cafe_move_inventory() returns void
language plpgsql set search_path='' as $$
declare unexpected text;
begin
 select string_agg(c.table_schema||'.'||c.table_name,',') into unexpected
 from information_schema.columns c
 where c.table_schema in ('public','private') and c.column_name='restaurant_id'
 and not (c.table_schema='public' and c.table_name=any(private.cafe_move_tables()||array['profiles','restaurant_setup','cashier_sessions','cashier_presence','table_claims']))
 and not (c.table_schema='private' and c.table_name=any(array['cafe_routes','cafe_route_aliases','cafe_move_jobs','cafe_move_locks','cafe_move_devices','cafe_move_reservations','cafe_move_receipts','cafe_move_cancelled_jobs','cafe_backup_routes','cafe_backup_jobs']));
 if unexpected is not null then raise exception 'Unreviewed tenant tables: %',unexpected; end if;
 select string_agg(distinct n.nspname||'.'||c.relname,',') into unexpected
 from pg_constraint f join pg_class c on c.oid=f.conrelid join pg_namespace n on n.oid=c.relnamespace
 where f.contype='f' and n.nspname in ('public','private')
 and f.confrelid in (select cl.oid from pg_class cl join pg_namespace ns on ns.oid=cl.relnamespace
   where ns.nspname='public' and (cl.relname='restaurants' or cl.relname=any(private.cafe_move_tables())))
 and not (n.nspname='private' and c.relname=any(array['cafe_routes','cafe_route_aliases','cafe_move_jobs','cafe_move_locks','cafe_move_devices','cafe_move_reservations','cafe_move_receipts','cafe_move_cancelled_jobs','cafe_backup_routes','cafe_backup_jobs']))
 and not exists(select 1 from pg_attribute a where a.attrelid=c.oid and a.attname='restaurant_id' and not a.attisdropped);
 if unexpected is not null then raise exception 'Unreviewed indirect tenant tables: %',unexpected; end if;
end $$;
create or replace function private.cafe_move_row_guard() returns trigger
language plpgsql security definer set search_path='' as $$
declare old_id uuid; new_id uuid; old_storage_name text; new_storage_name text;
begin
 if tg_table_schema='storage' then
  if tg_op<>'INSERT' and old.bucket_id='menu-images' and split_part(old.name,'/',1)~'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then old_id:=split_part(old.name,'/',1)::uuid; end if;
  if tg_op<>'DELETE' and new.bucket_id='menu-images' and split_part(new.name,'/',1)~'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then new_id:=split_part(new.name,'/',1)::uuid; end if;

  if tg_op<>'INSERT' and old.bucket_id='menu-images' then old_storage_name:=old.name; end if;
  if tg_op<>'DELETE' and new.bucket_id='menu-images' then new_storage_name:=new.name; end if;
  if (tg_op='INSERT' or old_storage_name is not null) and (tg_op='DELETE' or new_storage_name is not null)
    and (old_id is null or new_id is null or old_id=new_id)
    and private.cafe_backup_storage_allowed(coalesce(old_id,new_id),old_storage_name,new_storage_name,tg_op) then
    return case when tg_op='DELETE' then old else new end;
  end if;
 elsif tg_table_name='restaurants' then
  if tg_op<>'INSERT' then old_id:=old.id; end if;
  if tg_op<>'DELETE' then new_id:=new.id; end if;
 else
  if tg_op<>'INSERT' then old_id:=old.restaurant_id; end if;
  if tg_op<>'DELETE' then new_id:=new.restaurant_id; end if;
 end if;
 perform private.cafe_move_guard_one(old_id,case when tg_table_schema='storage' then 'storage.objects' else tg_table_name end);
 if new_id is distinct from old_id then perform private.cafe_move_guard_one(new_id,case when tg_table_schema='storage' then 'storage.objects' else tg_table_name end); end if;
 return case when tg_op='DELETE' then old else new end;
end $$;
do $$ declare f record; begin
 for f in select p.oid::regprocedure as name from pg_proc p join pg_namespace n on n.oid=p.pronamespace
  where (n.nspname='private' or n.nspname='public') and p.proname like 'cafe_backup_%'
 loop execute format('revoke all on function %s from public,anon,authenticated,service_role',f.name); end loop;
end $$;
