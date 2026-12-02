-- Closed-cafe moves. Privileged Management API SQL coordinates the projects;
-- public clients can only resolve routes and report their own device readiness.
create table private.cafe_routes (
  restaurant_id uuid primary key,
  source_server_id integer not null,
  source_slot integer not null check (source_slot between 1 and 8),
  server_id integer not null,
  slot integer not null check (slot between 1 and 8),
  generation bigint not null default 1,
  state text not null check (state in ('active','preparing','frozen')),
  job_id uuid,
  unique (source_server_id, source_slot)
);
create table private.cafe_route_aliases (
  qr_slug text primary key,
  restaurant_id uuid not null references private.cafe_routes(restaurant_id)
);
create table private.cafe_move_jobs (
  id uuid primary key,
  restaurant_id uuid not null,
  source_server_id integer not null,
  source_slot integer not null,
  target_server_id integer not null,
  target_slot integer not null check (target_slot between 1 and 8),
  stage text not null default 'preparing',
  detail jsonb not null default '{}',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index cafe_move_one_job on private.cafe_move_jobs(restaurant_id)
  where stage not in ('completed','cancelled');
create unique index cafe_move_slot_reservation on private.cafe_move_jobs(target_server_id,target_slot)
  where stage not in ('completed','cancelled');
create table private.cafe_move_locks (
  restaurant_id uuid primary key,
  job_id uuid not null unique,
  state text not null check (state in ('preparing','frozen','receiving','moved','active','cancelling')),
  target_server_id integer,
  target_slot integer,
  generation bigint not null default 1,
  updated_at timestamptz not null default now()
);
create table private.cafe_move_devices (
  restaurant_id uuid not null references public.restaurants(id) on delete cascade,
  device_id uuid not null,
  last_seen timestamptz not null,
  pending integer not null,
  failed integer not null,
  protocol integer not null,
  session_id uuid,
  ack_job uuid,
  primary key(restaurant_id,device_id)
);
create table private.cafe_move_reservations (
  slot integer primary key check(slot between 1 and 8),
  job_id uuid not null unique,
  restaurant_id uuid not null,
  placeholder_id uuid not null,
  original_restaurant jsonb not null,
  original_tables jsonb not null
);
create table private.cafe_move_receipts (
  job_id uuid primary key,
  restaurant_id uuid not null unique,
  manifest jsonb not null,
  images jsonb not null,
  owner jsonb not null,
  owner_id uuid,
  setup_code text,
  activated_at timestamptz
);
create table private.cafe_move_cancelled_jobs (
  job_id uuid primary key,
  restaurant_id uuid not null,
  cancelled_at timestamptz not null default now()
);
do $$ declare t text; begin
  foreach t in array array['cafe_routes','cafe_route_aliases','cafe_move_jobs','cafe_move_locks','cafe_move_devices','cafe_move_reservations','cafe_move_receipts','cafe_move_cancelled_jobs'] loop
    execute format('alter table private.%I enable row level security',t);
    execute format('revoke all on private.%I from public,anon,authenticated,service_role',t);
  end loop;
end $$;
create function public.cafe_move_create_job(p_job_id uuid,p_restaurant_id uuid,p_source_server_id integer,p_source_slot integer,p_target_server_id integer,p_target_slot integer,p_qr_slugs jsonb)
returns jsonb language plpgsql set search_path='' as $$
declare existing private.cafe_move_jobs; route private.cafe_routes; alias text;
begin
 perform private.cafe_move_admin();
 if p_job_id is null or p_restaurant_id is null or p_source_server_id=p_target_server_id or p_source_slot not between 1 and 8 or p_target_slot not between 1 and 8
  or jsonb_typeof(p_qr_slugs)<>'array' then raise exception 'Invalid move job'; end if;
 if (p_source_server_id<>1 and not exists(select 1 from public.servers where id=p_source_server_id and active))
  or (p_target_server_id<>1 and not exists(select 1 from public.servers where id=p_target_server_id and active)) then raise exception 'Unknown registered server'; end if;
 select * into existing from private.cafe_move_jobs where id=p_job_id;
 if found then
  if existing.restaurant_id<>p_restaurant_id or existing.source_server_id<>p_source_server_id or existing.source_slot<>p_source_slot
    or existing.target_server_id<>p_target_server_id or existing.target_slot<>p_target_slot then raise exception 'Job identity mismatch'; end if;
  return jsonb_build_object('ok',true,'job_id',p_job_id,'stage',existing.stage);
 end if;
 select * into route from private.cafe_routes where restaurant_id=p_restaurant_id for update;
 if found and (route.state<>'active' or route.server_id<>p_source_server_id or route.slot<>p_source_slot) then raise exception 'Cafe route changed or another move is active'; end if;
 insert into private.cafe_move_jobs(id,restaurant_id,source_server_id,source_slot,target_server_id,target_slot)
 values(p_job_id,p_restaurant_id,p_source_server_id,p_source_slot,p_target_server_id,p_target_slot);
 insert into private.cafe_routes(restaurant_id,source_server_id,source_slot,server_id,slot,state,job_id)
 values(p_restaurant_id,p_source_server_id,p_source_slot,p_source_server_id,p_source_slot,'preparing',p_job_id)
 on conflict(restaurant_id) do update set state='preparing',job_id=p_job_id;
 for alias in select jsonb_array_elements_text(p_qr_slugs) loop
  if alias is null or length(alias)>256 then raise exception 'Invalid QR alias'; end if;
  if exists(select 1 from private.cafe_route_aliases where qr_slug=alias and restaurant_id<>p_restaurant_id) then raise exception 'QR alias belongs to another cafe'; end if;
  if exists(select 1 from public.dining_tables where qr_slug=alias and restaurant_id<>p_restaurant_id) then raise exception 'QR alias belongs to an unmoved cafe on the main server'; end if;
  insert into private.cafe_route_aliases values(alias,p_restaurant_id) on conflict(qr_slug) do nothing;
 end loop;
 return jsonb_build_object('ok',true,'job_id',p_job_id,'stage','preparing');
end $$;

create function public.cafe_move_job(p_job_id uuid) returns jsonb
language plpgsql set search_path='' as $$
declare j private.cafe_move_jobs;
begin
 perform private.cafe_move_admin(); select * into j from private.cafe_move_jobs where id=p_job_id;
 if not found then return jsonb_build_object('ok',true,'found',false); end if;
 return to_jsonb(j)||jsonb_build_object('ok',true,'found',true,'job_id',j.id);
end $$;

create function private.cafe_move_validate_refs(p_restaurant_id uuid) returns void
language plpgsql set search_path='' as $$
declare f record; link text; present text; tenant text; bad boolean;
begin
 for f in select k.*,c.relname as child,p.relname as parent,n.nspname as parent_schema
  from pg_constraint k join pg_class c on c.oid=k.conrelid join pg_class p on p.oid=k.confrelid
  join pg_namespace n on n.oid=p.relnamespace
  where k.contype='f' and k.conrelid in (select ('public.'||t)::regclass from unnest(private.cafe_move_tables()) t)
 loop
  select string_agg(format('p.%I=c.%I',pa.attname,ca.attname),' and ' order by z.i),
   string_agg(format('c.%I is not null',ca.attname),' and ' order by z.i) into link,present
  from generate_subscripts(f.conkey,1) z(i)
  join pg_attribute ca on ca.attrelid=f.conrelid and ca.attnum=f.conkey[z.i]
  join pg_attribute pa on pa.attrelid=f.confrelid and pa.attnum=f.confkey[z.i];
  tenant:=case when exists(select 1 from pg_attribute a where a.attrelid=f.confrelid and a.attname='restaurant_id' and not a.attisdropped)
    then ' and p.restaurant_id=c.restaurant_id' else '' end;
  execute format('select exists(select 1 from public.%I c where c.restaurant_id=$1 and %s and not exists(select 1 from %I.%I p where %s%s))',
    f.child,present,f.parent_schema,f.parent,link,tenant) into bad using p_restaurant_id;
  if bad then raise exception 'Imported records have invalid or cross-cafe references in %',f.child; end if;
 end loop;
end $$;

create function private.cafe_move_rewrite_url(p_url text,p_source_url text,p_target_url text,p_restaurant_id uuid) returns text
language sql immutable set search_path='' as $$
 select case when starts_with(p_url,p_source_url||'/storage/v1/object/public/menu-images/'||p_restaurant_id::text||'/')
  then p_target_url||substring(p_url from length(p_source_url)+1) else p_url end;
$$;

create function public.cafe_move_owner_setup(p_restaurant_id uuid,p_job_id uuid) returns jsonb
language plpgsql set search_path='' as $$
declare rec private.cafe_move_receipts; code text; restored_owner uuid;
begin
 perform private.cafe_move_admin();
 select * into rec from private.cafe_move_receipts where job_id=p_job_id and restaurant_id=p_restaurant_id for update;
 if not found or rec.activated_at is not null then raise exception 'Target is not receiving this move'; end if;
 if exists(select 1 from public.profiles where restaurant_id=p_restaurant_id) then
  select p.id into restored_owner from public.profiles p join auth.users u on u.id=p.id
    where p.restaurant_id=p_restaurant_id and lower(u.email)=lower(rec.owner->>'email')
      and u.raw_app_meta_data->>'cafe_move_job'=p_job_id::text
      and u.raw_app_meta_data->>'cafe_move_restaurant'=p_restaurant_id::text;
  if restored_owner is null or (rec.owner_id is not null and rec.owner_id<>restored_owner) then raise exception 'Unexpected owner identity on receiving cafe'; end if;
  update private.cafe_move_receipts set owner_id=restored_owner where job_id=p_job_id;
  update public.profiles set display_name=coalesce(rec.owner->'profile'->>'display_name',''),
    role=coalesce(rec.owner->'profile'->>'role','admin'),created_at=coalesce((rec.owner->'profile'->>'created_at')::timestamptz,created_at)
    where restaurant_id=p_restaurant_id;
  return jsonb_build_object('ok',true,'owner_ready',true,'owner_email',rec.owner->>'email','setup_code',null);
 end if;
 code:=coalesce(rec.setup_code,encode(extensions.gen_random_bytes(24),'hex'));
 insert into public.restaurant_setup(restaurant_id,code_hash) values(p_restaurant_id,extensions.crypt(code,extensions.gen_salt('bf')))
 on conflict(restaurant_id) do update set code_hash=excluded.code_hash;
 update private.cafe_move_receipts set setup_code=code where job_id=p_job_id;
 return jsonb_build_object('ok',true,'owner_ready',false,'owner_email',rec.owner->>'email','setup_code',code);
end $$;

create function public.cafe_move_import(p_snapshot jsonb,p_job_id uuid,p_target_slot integer,p_target_url text) returns jsonb
language plpgsql set search_path='' set timezone='UTC' as $$
declare rid uuid; rs private.cafe_move_reservations; rec private.cafe_move_receipts; t text; data jsonb; row_value jsonb;
 r jsonb; original_manifest jsonb; expected jsonb; original_replication text; source_url text; image jsonb; owner jsonb;
begin
 perform private.cafe_move_admin(); perform private.cafe_move_inventory();
 if exists(select 1 from private.cafe_move_cancelled_jobs where job_id=p_job_id) then raise exception 'Move job was cancelled; do not replay this backup'; end if;
 if jsonb_typeof(p_snapshot) is distinct from 'object' or p_snapshot->>'format' is distinct from 'tawla-cafe-move-v1'
  or p_snapshot->>'schema_fingerprint' is distinct from public.cafe_move_schema()->>'fingerprint'
  or p_target_url is null or p_target_url!~'^https://[a-z0-9-]+\.supabase\.co$' then raise exception 'Backup schema or format does not match this server'; end if;
 rid:=(p_snapshot->>'restaurant_id')::uuid; source_url:=p_snapshot->>'source_url';
 if rid is null or source_url is null or source_url!~'^https://[a-z0-9-]+\.supabase\.co$' or source_url=p_target_url then raise exception 'Invalid backup identity'; end if;
 perform pg_advisory_xact_lock(hashtext('cafe-move-slot'),p_target_slot);
 select * into rec from private.cafe_move_receipts where job_id=p_job_id;
 if found then
  if rec.restaurant_id<>rid then raise exception 'Job identity mismatch'; end if;
  return jsonb_build_object('ok',true,'manifest',rec.manifest)||public.cafe_move_owner_setup(rid,p_job_id);
 end if;
 perform public.cafe_move_reserve(p_job_id,p_target_slot,rid);
 select * into rs from private.cafe_move_reservations where slot=p_target_slot for update;
 if exists(select 1 from public.restaurants where id=rid) then raise exception 'Cafe UUID already exists on target'; end if;
 data:=p_snapshot->'tables'; r:=p_snapshot->'restaurant';
 if r->>'id' is distinct from rid::text or jsonb_typeof(data) is distinct from 'object'
  or (select count(*) from jsonb_object_keys(data))<>cardinality(private.cafe_move_tables())
  or exists(select 1 from jsonb_object_keys(data) k where not k=any(private.cafe_move_tables())) then raise exception 'Backup table inventory mismatch'; end if;
 if jsonb_typeof(p_snapshot->'owners') is distinct from 'array' or jsonb_array_length(p_snapshot->'owners')<>1 then raise exception 'Exactly one owner must be restored'; end if;
 if jsonb_typeof(p_snapshot->'images') is distinct from 'array' or jsonb_typeof(p_snapshot->'qr_slugs') is distinct from 'array' then raise exception 'Backup image or route inventory is missing'; end if;
 owner:=p_snapshot->'owners'->0;
 if coalesce(owner->>'email','')='' or exists(select 1 from auth.users where lower(email)=lower(owner->>'email')) then raise exception 'Owner email already exists on target or is missing'; end if;
 foreach t in array private.cafe_move_tables() loop
  if jsonb_typeof(data->t) is distinct from 'array' or exists(select 1 from jsonb_array_elements(data->t) v where v->>'restaurant_id' is distinct from rid::text) then raise exception 'Backup contains another cafe or malformed rows'; end if;
 end loop;
 original_manifest:=private.cafe_move_manifest(data,r);
 if original_manifest is distinct from p_snapshot->'manifest' then raise exception 'Backup manifest mismatch'; end if;
 for image in select value from jsonb_array_elements(p_snapshot->'images') loop
  if image->>'bucket_id' is distinct from 'menu-images' or image->>'name' is null or not starts_with(image->>'name',rid::text||'/')
    or image->>'name' ~ '(^|/)\.{1,2}(/|$)' or position(chr(92) in image->>'name')>0 then raise exception 'Backup contains another cafe image or unsafe path'; end if;
 end loop;
 -- Normalize only source-owned menu image URLs; unrelated external images stay unchanged.
 r:=jsonb_set(jsonb_set(r,'{slot}',to_jsonb(p_target_slot)),'{slug}',rs.original_restaurant->'slug');
 r:=jsonb_set(r,'{logo_url}',coalesce(to_jsonb(private.cafe_move_rewrite_url(r->>'logo_url',source_url,p_target_url,rid)),'null'));
 foreach t in array array['menu_categories','menu_items'] loop
  select coalesce(jsonb_agg(case when v?'image_url' then jsonb_set(v,'{image_url}',coalesce(to_jsonb(private.cafe_move_rewrite_url(v->>'image_url',source_url,p_target_url,rid)),'null')) else v end),'[]') into row_value
   from jsonb_array_elements(data->t) v;
  data:=jsonb_set(data,array[t],row_value);
 end loop;
 original_replication:=current_setting('session_replication_role');
 perform set_config('session_replication_role','replica',true);
 -- Controlled import suppresses stock, numbering, live-ping and business side effects.
 -- Explicit foreign-key and tenant validation below replaces the skipped FK triggers.
 foreach t in array private.cafe_move_tables() loop
  execute format('delete from public.%I where restaurant_id=$1',t) using rs.placeholder_id;
 end loop;
 delete from public.restaurants where id=rs.placeholder_id;
 insert into public.restaurants select * from jsonb_populate_record(null::public.restaurants,r);
 foreach t in array private.cafe_move_tables() loop
  execute format('insert into public.%I select * from jsonb_populate_recordset(null::public.%I,$1)',t,t) using data->t;
 end loop;
 perform set_config('session_replication_role',original_replication,true);
 perform private.cafe_move_validate_refs(rid);
 expected:=private.cafe_move_manifest(data,r);
 insert into private.cafe_move_locks(restaurant_id,job_id,state,target_slot) values(rid,p_job_id,'receiving',p_target_slot);
 insert into private.cafe_move_receipts(job_id,restaurant_id,manifest,images,owner)
 values(p_job_id,rid,expected,p_snapshot->'images',owner);
 return jsonb_build_object('ok',true,'manifest',expected)||public.cafe_move_owner_setup(rid,p_job_id);
exception when others then
 if original_replication is not null then perform set_config('session_replication_role',original_replication,true); end if;
 raise;
end $$;

create function public.cafe_move_verify(p_restaurant_id uuid,p_job_id uuid) returns jsonb
language plpgsql set search_path='' set timezone='UTC' as $$
declare rec private.cafe_move_receipts; r jsonb; m jsonb; owner_ready boolean; images_ready boolean; bad boolean; image jsonb;
begin
 perform private.cafe_move_admin();
 select * into rec from private.cafe_move_receipts where job_id=p_job_id and restaurant_id=p_restaurant_id;
 if not found then raise exception 'Imported move not found'; end if;
 if exists(select 1 from public.profiles where restaurant_id=p_restaurant_id) then perform public.cafe_move_owner_setup(p_restaurant_id,p_job_id); end if;
 select to_jsonb(x) into r from public.restaurants x where x.id=p_restaurant_id;
 m:=private.cafe_move_manifest(private.cafe_move_rows(p_restaurant_id),r);
 perform private.cafe_move_validate_refs(p_restaurant_id);
 select count(*)=1 and bool_and(lower(u.email)=lower(rec.owner->>'email')) into owner_ready
  from public.profiles p join auth.users u on u.id=p.id where p.restaurant_id=p_restaurant_id;
 images_ready:=true;
 for image in select value from jsonb_array_elements(rec.images) loop
  if not exists(select 1 from storage.objects o where o.bucket_id='menu-images' and o.name=image->>'name'
   and (image->'metadata'->>'size' is null or o.metadata->>'size'=image->'metadata'->>'size')) then images_ready:=false; end if;
 end loop;
 if (select count(*) from storage.objects where bucket_id='menu-images' and starts_with(name,p_restaurant_id::text||'/'))<>jsonb_array_length(rec.images) then images_ready:=false; end if;
 return jsonb_build_object('ok',m=rec.manifest and coalesce(owner_ready,false) and images_ready,
   'manifest',m,'records_ready',m=rec.manifest,'owner_ready',coalesce(owner_ready,false),'images_ready',images_ready);
end $$;

create function public.cafe_move_mark_moved(p_restaurant_id uuid,p_job_id uuid,p_target_server_id integer,p_target_slot integer) returns jsonb
language plpgsql set search_path='' as $$
begin
 perform private.cafe_move_admin();
 perform pg_advisory_xact_lock(hashtext('cafe-server-move'),hashtext(p_restaurant_id::text));
 update private.cafe_move_locks set state='moved',target_server_id=p_target_server_id,target_slot=p_target_slot,updated_at=now()
  where restaurant_id=p_restaurant_id and job_id=p_job_id and state in ('frozen','moved');
 if not found then raise exception 'Source must be frozen before marking moved'; end if;
 return jsonb_build_object('ok',true,'state','moved');
end $$;

create function public.cafe_move_cutover(p_job_id uuid) returns jsonb
language plpgsql set search_path='' as $$
declare j private.cafe_move_jobs;
begin
 perform private.cafe_move_admin(); select * into j from private.cafe_move_jobs where id=p_job_id for update;
 if not found then raise exception 'Move job not found'; end if;
 if j.stage in ('cutover','completed') then return jsonb_build_object('ok',true,'stage',j.stage); end if;
 if j.stage<>'source_moved' then raise exception 'Verify target and mark source moved before cutover'; end if;
 update private.cafe_routes set server_id=j.target_server_id,slot=j.target_slot,generation=generation+1,state='active',job_id=null
 where restaurant_id=j.restaurant_id and job_id=p_job_id;
 if not found then raise exception 'Route generation changed'; end if;
 update private.cafe_move_jobs set stage='cutover',updated_at=now() where id=p_job_id;
 return jsonb_build_object('ok',true,'stage','cutover');
end $$;

create function public.cafe_move_activate(p_restaurant_id uuid,p_job_id uuid) returns jsonb
language plpgsql set search_path='' as $$
declare verified jsonb; rec private.cafe_move_receipts;
begin
 perform private.cafe_move_admin();
 select * into rec from private.cafe_move_receipts where job_id=p_job_id and restaurant_id=p_restaurant_id for update;
 if not found then raise exception 'Imported move not found'; end if;
 if rec.activated_at is not null then return jsonb_build_object('ok',true,'state','active'); end if;
 verified:=public.cafe_move_verify(p_restaurant_id,p_job_id);
 if not (verified->>'ok')::boolean then return verified; end if;
 update private.cafe_move_receipts set activated_at=now(),setup_code=null where job_id=p_job_id;
 update private.cafe_move_locks set state='active',generation=generation+1,updated_at=now() where restaurant_id=p_restaurant_id and job_id=p_job_id and state='receiving';
 if not found then raise exception 'Target is not receiving this move'; end if;
 delete from private.cafe_move_reservations where job_id=p_job_id;
 return jsonb_build_object('ok',true,'state','active');
end $$;

create function public.cafe_move_cancel(p_restaurant_id uuid,p_job_id uuid) returns jsonb
language plpgsql set search_path='' as $$
begin
 perform private.cafe_move_admin();
 perform pg_advisory_xact_lock(hashtext('cafe-server-move'),hashtext(p_restaurant_id::text));
 if not exists(select 1 from private.cafe_move_locks where restaurant_id=p_restaurant_id and job_id=p_job_id and state='cancelling')
   and not exists(select 1 from private.cafe_move_cancelled_jobs where restaurant_id=p_restaurant_id and job_id=p_job_id) then
  raise exception 'Claim source cancellation before final cleanup';
 end if;
 if exists(select 1 from private.cafe_move_locks where restaurant_id=p_restaurant_id and (job_id<>p_job_id or state<>'cancelling')) then raise exception 'Claim source cancellation before cleanup; moved sources cannot be cancelled'; end if;
 delete from private.cafe_move_locks where restaurant_id=p_restaurant_id and job_id=p_job_id;
 insert into private.cafe_move_cancelled_jobs(job_id,restaurant_id) values(p_job_id,p_restaurant_id) on conflict(job_id) do nothing;
 return jsonb_build_object('ok',true);
end $$;

create function public.cafe_move_cancel_job(p_job_id uuid) returns jsonb
language plpgsql set search_path='' as $$
declare j private.cafe_move_jobs;
begin
 perform private.cafe_move_admin(); select * into j from private.cafe_move_jobs where id=p_job_id for update;
 if not found then return jsonb_build_object('ok',true); end if;
 if j.stage in ('source_moved','cutover','completed') then raise exception 'Cutover moves require reconciliation, not rollback'; end if;
 update private.cafe_routes set state='active',job_id=null where restaurant_id=j.restaurant_id and job_id=p_job_id;
 update private.cafe_move_jobs set stage='cancelled',updated_at=now() where id=p_job_id;
 return jsonb_build_object('ok',true);
end $$;

create function public.cafe_move_discard(p_restaurant_id uuid,p_job_id uuid) returns jsonb
language plpgsql set search_path='' as $$
declare rs private.cafe_move_reservations; rec private.cafe_move_receipts; t text; original_replication text;
begin
 perform private.cafe_move_admin();
 select * into rs from private.cafe_move_reservations where job_id=p_job_id and restaurant_id=p_restaurant_id for update;
 if not found then
  if exists(select 1 from private.cafe_move_receipts where job_id=p_job_id and activated_at is not null) then raise exception 'Active target cannot be discarded'; end if;
  return jsonb_build_object('ok',true);
 end if;
 select * into rec from private.cafe_move_receipts where job_id=p_job_id;
 if rec.activated_at is not null then raise exception 'Active target cannot be discarded'; end if;
 if rec.job_id is not null then
  if exists(select 1 from public.profiles where restaurant_id=p_restaurant_id)
    or (rec.owner_id is not null and exists(select 1 from auth.users where id=rec.owner_id)) then
   raise exception 'Remove the verified move-created owner through the Auth API before discarding';
  end if;
  if exists(select 1 from storage.objects where bucket_id='menu-images' and starts_with(name,p_restaurant_id::text||'/')) then
   raise exception 'Remove receiving target image objects through Storage before discarding';
  end if;
  original_replication:=current_setting('session_replication_role'); perform set_config('session_replication_role','replica',true);
  foreach t in array private.cafe_move_tables()||array['profiles','restaurant_setup','cashier_sessions','cashier_presence','table_claims'] loop
   execute format('delete from public.%I where restaurant_id=$1',t) using p_restaurant_id;
  end loop;
  -- Do not delete any Auth account: owner cleanup is a separate trusted Auth operation.
  delete from public.restaurants where id=p_restaurant_id;
  insert into public.restaurants select * from jsonb_populate_record(null::public.restaurants,rs.original_restaurant);
  foreach t in array private.cafe_move_tables() loop
   execute format('insert into public.%I select * from jsonb_populate_recordset(null::public.%I,$1)',t,t) using rs.original_tables->t;
  end loop;
  perform set_config('session_replication_role',original_replication,true);
  delete from private.cafe_move_receipts where job_id=p_job_id;
  delete from private.cafe_move_locks where restaurant_id=p_restaurant_id and job_id=p_job_id;
 end if;
 delete from private.cafe_move_reservations where job_id=p_job_id;
 insert into private.cafe_move_cancelled_jobs(job_id,restaurant_id) values(p_job_id,p_restaurant_id) on conflict(job_id) do nothing;
 return jsonb_build_object('ok',true);
exception when others then
 if original_replication is not null then perform set_config('session_replication_role',original_replication,true); end if;
 raise;
end $$;

create function public.cafe_move_set_stage(p_job_id uuid,p_stage text,p_detail jsonb default '{}') returns jsonb
language plpgsql set search_path='' as $$
declare j private.cafe_move_jobs; stages text[]:=array['preparing','reserved','frozen','backed_up','imported','owner_ready','verified','source_moved','cutover','completed'];
begin
 perform private.cafe_move_admin(); select * into j from private.cafe_move_jobs where id=p_job_id for update;
 if not found or array_position(stages,p_stage) is null or j.stage='cancelled' or jsonb_typeof(p_detail)<>'object'
  or array_position(stages,p_stage)<array_position(stages,j.stage) then raise exception 'Invalid job stage'; end if;
 if p_stage='cutover' and j.stage not in ('cutover','completed') then raise exception 'Use cafe_move_cutover'; end if;
 if p_stage='completed' and j.stage not in ('cutover','completed') then raise exception 'Cutover required before completion'; end if;
 -- Only allow small public checkpoint metadata. Never persist credentials or local paths.
 if pg_column_size(p_detail)>32768 or exists(select 1 from jsonb_object_keys(p_detail) k where k~*'password|token|secret|setup_code|path') then raise exception 'Unsafe checkpoint metadata'; end if;
 update private.cafe_move_jobs set stage=p_stage,detail=detail||p_detail,updated_at=now() where id=p_job_id;
 return jsonb_build_object('ok',true,'stage',p_stage);
end $$;

create function public.cafe_move_prepare(p_restaurant_id uuid,p_job_id uuid,p_target_server_id integer,p_target_slot integer) returns jsonb
language plpgsql set search_path='' as $$
declare l private.cafe_move_locks; pre jsonb;
begin
 perform private.cafe_move_admin();
 perform pg_advisory_xact_lock(hashtext('cafe-server-move'),hashtext(p_restaurant_id::text));
 if exists(select 1 from private.cafe_move_cancelled_jobs where job_id=p_job_id) then raise exception 'Move job was cancelled'; end if;
 select * into l from private.cafe_move_locks where restaurant_id=p_restaurant_id;
 if found and l.state<>'active' then
  if l.job_id<>p_job_id or l.state not in ('preparing','frozen') then raise exception 'Cafe already belongs to another move'; end if;
  return jsonb_build_object('ok',true,'state',l.state);
 end if;
 pre:=public.cafe_move_preflight(p_restaurant_id);
 if not (pre->>'ready')::boolean then return jsonb_build_object('ok',false,'waiting',false,'error','Resolve cafe blockers before preparing','blockers',pre->'blockers'); end if;
 insert into private.cafe_move_locks(restaurant_id,job_id,state,target_server_id,target_slot)
 values(p_restaurant_id,p_job_id,'preparing',p_target_server_id,p_target_slot)
 on conflict(restaurant_id) do update set job_id=excluded.job_id,state='preparing',target_server_id=excluded.target_server_id,
  target_slot=excluded.target_slot,updated_at=now();
 return jsonb_build_object('ok',true,'state','preparing');
end $$;

create function public.cafe_move_freeze(p_restaurant_id uuid,p_job_id uuid) returns jsonb
language plpgsql set search_path='' as $$
declare l private.cafe_move_locks;
begin
 perform private.cafe_move_admin();
 perform pg_advisory_xact_lock(hashtext('cafe-server-move'),hashtext(p_restaurant_id::text));
 select * into l from private.cafe_move_locks where restaurant_id=p_restaurant_id for update;
 if not found or l.job_id<>p_job_id or l.state not in ('preparing','frozen') then raise exception 'Cafe is not preparing this job'; end if;
 if l.state='frozen' then return jsonb_build_object('ok',true,'state','frozen'); end if;
 if exists(select 1 from public.cashier_presence p join public.cashier_sessions s on s.id=p.session_id
   where p.restaurant_id=p_restaurant_id and p.last_seen>now()-interval '90 seconds' and s.expires_at>now()
   and not exists(select 1 from private.cafe_move_devices d where d.restaurant_id=p_restaurant_id and d.session_id=p.session_id and d.protocol=1)) then
  return jsonb_build_object('ok',false,'waiting',false,'error','An active till does not support server moves');
 end if;
 if not exists(select 1 from private.cafe_move_devices where restaurant_id=p_restaurant_id)
  or exists(select 1 from private.cafe_move_devices where restaurant_id=p_restaurant_id
   and (last_seen<now()-interval '90 seconds' or ack_job is distinct from p_job_id or pending<>0 or failed<>0 or protocol<>1)) then
  return jsonb_build_object('ok',false,'waiting',true,'error','Waiting for all tills to finish syncing','blockers',
   coalesce((select jsonb_agg(jsonb_build_object('device_id',device_id,'pending',pending,'failed',failed,'last_seen',last_seen)) from private.cafe_move_devices where restaurant_id=p_restaurant_id),'[]'));
 end if;
 if exists(select 1 from public.shifts where restaurant_id=p_restaurant_id and closed_at is null)
  or exists(select 1 from public.orders where restaurant_id=p_restaurant_id and status::text<>'paid')
  or exists(select 1 from public.cart_lines where restaurant_id=p_restaurant_id) then raise exception 'Cafe still has open work'; end if;
 update private.cafe_move_locks set state='frozen',updated_at=now() where restaurant_id=p_restaurant_id;
 return jsonb_build_object('ok',true,'state','frozen');
end $$;

create function private.cafe_move_pristine(p_slot integer) returns boolean
language plpgsql set search_path='' as $$
declare r public.restaurants; t text; n bigint; expected_defaults jsonb; default_sql text;
begin
 select * into r from public.restaurants where slot=p_slot;
 if not found or r.active or r.name<>'' or r.suspended_at is not null then return false; end if;
 if r.slug is distinct from 'cafe-'||p_slot::text or r.locale not in ('en','ar')
  or r.service_charge_rate not in (0,0.10) or r.public_menu_url not in ('','https://web-menu-akakus.vercel.app') then return false; end if;
 -- Old blank slots predate the fee/language default changes above. Other
 -- branding/settings must still be untouched defaults, not merely inactive.
 select string_agg(format('%L,(%s)',a.attname,coalesce(pg_get_expr(d.adbin,d.adrelid),'null')),',' order by a.attnum) into default_sql
 from pg_attribute a left join pg_attrdef d on d.adrelid=a.attrelid and d.adnum=a.attnum
 where a.attrelid='public.restaurants'::regclass and a.attnum>0 and not a.attisdropped
  and a.attname<>all(array['id','slot','slug','created_at','locale','service_charge_rate','public_menu_url']);
 execute 'select jsonb_build_object('||default_sql||')' into expected_defaults;
 if (to_jsonb(r)-array['id','slot','slug','created_at','locale','service_charge_rate','public_menu_url']) is distinct from expected_defaults then return false; end if;
 foreach t in array private.cafe_move_tables()||array['profiles','restaurant_setup','cashier_sessions','cashier_presence','table_claims'] loop
  if t=any(array['payment_types','expense_categories']) then continue; end if;
  execute format('select count(*) from public.%I where restaurant_id=$1',t) into n using r.id;
  if n>0 then return false; end if;
 end loop;
 if (select count(*) from public.payment_types where restaurant_id=r.id)<>4 or exists(
  select 1 from public.payment_types where restaurant_id=r.id and (not enabled or archived or (name_en,name_ar,sort_order) not in (
   ('Cash','نقداً',0),('Card','بطاقة',1),('Bank Transfer','تحويل مصرفي',2),('Mobile Wallet','محفظة',3)))) then return false; end if;
 if (select count(*) from public.expense_categories where restaurant_id=r.id)<>2 or exists(
  select 1 from public.expense_categories where restaurant_id=r.id and (not enabled or (name_en,name_ar,sort_order) not in (
   ('Café Expense','مصروف المقهى',0),('Cash Withdrawal','سحب نقدي',1)))) then return false; end if;
 if exists(select 1 from storage.objects where bucket_id='menu-images' and split_part(name,'/',1)=r.id::text) then return false; end if;
 return true;
end $$;

create function public.cafe_move_available_slots() returns jsonb
language plpgsql set search_path='' as $$
begin
 perform private.cafe_move_admin();
 return jsonb_build_object('ok',true,'slots',coalesce((select jsonb_agg(n order by n) from generate_series(1,8) n
  where private.cafe_move_pristine(n) and not exists(select 1 from private.cafe_move_reservations where slot=n)),'[]'));
end $$;

create function public.cafe_move_reserve(p_job_id uuid,p_target_slot integer,p_restaurant_id uuid) returns jsonb
language plpgsql set search_path='' set timezone='UTC' as $$
declare r public.restaurants; old_res private.cafe_move_reservations;
begin
 perform private.cafe_move_admin();
 perform pg_advisory_xact_lock(hashtext('cafe-move-slot'),p_target_slot);
 if exists(select 1 from private.cafe_move_cancelled_jobs where job_id=p_job_id) then raise exception 'Move job was cancelled'; end if;
 select * into old_res from private.cafe_move_reservations where slot=p_target_slot;
 if found then
  if old_res.job_id<>p_job_id or old_res.restaurant_id<>p_restaurant_id then raise exception 'Destination slot already reserved'; end if;
  return jsonb_build_object('ok',true,'reserved',true);
 end if;
 select * into r from public.restaurants where slot=p_target_slot for update;
 if not private.cafe_move_pristine(p_target_slot) then raise exception 'Destination slot contains cafe data'; end if;
 perform pg_advisory_xact_lock(hashtext('cafe-server-move'),hashtext(r.id::text));
 insert into private.cafe_move_reservations(slot,job_id,restaurant_id,placeholder_id,original_restaurant,original_tables)
 values(p_target_slot,p_job_id,p_restaurant_id,r.id,to_jsonb(r),private.cafe_move_rows(r.id));
 return jsonb_build_object('ok',true,'reserved',true);
end $$;

create function public.cafe_move_export(p_restaurant_id uuid,p_job_id uuid,p_source_url text) returns jsonb
language plpgsql set search_path='' set timezone='UTC' as $$
declare l private.cafe_move_locks; r jsonb; data jsonb; pre jsonb; owners jsonb;
begin
 perform private.cafe_move_admin(); perform private.cafe_move_inventory();
 select * into l from private.cafe_move_locks where restaurant_id=p_restaurant_id;
 if not found or l.job_id<>p_job_id or l.state<>'frozen' then raise exception 'Freeze the cafe before exporting'; end if;
 if p_source_url!~'^https://[a-z0-9-]+\.supabase\.co$' then raise exception 'Invalid source project URL'; end if;
 select to_jsonb(x) into r from public.restaurants x where id=p_restaurant_id;
 data:=private.cafe_move_rows(p_restaurant_id); pre:=public.cafe_move_preflight(p_restaurant_id);
 select jsonb_agg(jsonb_build_object('id',p.id,'email',u.email,'profile',to_jsonb(p))) into owners
  from public.profiles p join auth.users u on u.id=p.id where p.restaurant_id=p_restaurant_id;
 return jsonb_build_object('format','tawla-cafe-move-v1','restaurant_id',p_restaurant_id,'source_url',p_source_url,
  'schema_fingerprint',public.cafe_move_schema()->>'fingerprint','restaurant',r,'tables',data,'owners',owners,
  'images',pre->'images','qr_slugs',pre->'qr_slugs','manifest',private.cafe_move_manifest(data,r));
end $$;

create function private.cafe_move_privileged() returns boolean
language sql stable set search_path='' as $$
  select session_user in ('postgres','supabase_admin')
    and coalesce(nullif(current_setting('role',true),''),'none') in ('none','postgres','supabase_admin');
$$;

create function private.cafe_move_admin() returns void
language plpgsql set search_path='' as $$
begin
  if not private.cafe_move_privileged() then raise exception 'cafe_move_privileged_only'; end if;
end $$;

-- Explicit inventory makes a future tenant table/schema change fail closed until reviewed.
create function private.cafe_move_tables() returns text[]
language sql immutable set search_path='' as $$
 select array['kitchens','payment_types','expense_categories','cashiers','dining_tables',
  'menu_categories','menu_items','shifts','orders','payments','order_lines','carts','cart_lines',
  'order_number_counters','receipt_blocks','shift_expenses','payment_method_changes','feedback',
  'guest_visit_days','guest_visits','staff_calls']::text[];
$$;

create function private.cafe_move_inventory() returns void
language plpgsql set search_path='' as $$
declare unexpected text;
begin
 select string_agg(c.table_schema||'.'||c.table_name,',') into unexpected
 from information_schema.columns c
 where c.table_schema in ('public','private') and c.column_name='restaurant_id'
 and not (c.table_schema='public' and c.table_name=any(private.cafe_move_tables()||array['profiles','restaurant_setup','cashier_sessions','cashier_presence','table_claims']))
 and not (c.table_schema='private' and c.table_name=any(array['cafe_routes','cafe_route_aliases','cafe_move_jobs','cafe_move_locks','cafe_move_devices','cafe_move_reservations','cafe_move_receipts','cafe_move_cancelled_jobs']));
 if unexpected is not null then raise exception 'Unreviewed tenant tables: %',unexpected; end if;
 select string_agg(distinct n.nspname||'.'||c.relname,',') into unexpected
 from pg_constraint f join pg_class c on c.oid=f.conrelid join pg_namespace n on n.oid=c.relnamespace
 where f.contype='f' and n.nspname in ('public','private')
 and f.confrelid in (select cl.oid from pg_class cl join pg_namespace ns on ns.oid=cl.relnamespace
   where ns.nspname='public' and (cl.relname='restaurants' or cl.relname=any(private.cafe_move_tables())))
 and not (n.nspname='private' and c.relname=any(array['cafe_routes','cafe_route_aliases','cafe_move_jobs','cafe_move_locks','cafe_move_devices','cafe_move_reservations','cafe_move_receipts','cafe_move_cancelled_jobs']))
 and not exists(select 1 from pg_attribute a where a.attrelid=c.oid and a.attname='restaurant_id' and not a.attisdropped);
 if unexpected is not null then raise exception 'Unreviewed indirect tenant tables: %',unexpected; end if;
end $$;

create function public.cafe_move_schema() returns jsonb
language plpgsql set search_path='' as $$
declare v text;
begin
 perform private.cafe_move_admin(); perform private.cafe_move_inventory();
 select md5(string_agg(x.signature,E'\n' order by x.signature)) into v from (
   select c.table_schema||'.'||c.table_name||'.'||c.column_name||':'||c.udt_name||':'||c.is_nullable as signature
   from information_schema.columns c where c.table_schema='public'
    and (c.table_name='restaurants' or c.table_name=any(private.cafe_move_tables()||array['profiles','restaurant_setup']))
   union all
   select c.relname||':'||pg_get_constraintdef(k.oid) from pg_constraint k
    join pg_class c on c.oid=k.conrelid join pg_namespace n on n.oid=c.relnamespace
    where n.nspname='public' and (c.relname='restaurants' or c.relname=any(private.cafe_move_tables()))
   union all
   select n.nspname||'.'||p.proname||':'||pg_get_functiondef(p.oid) from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname in ('public','private') and p.prokind='f'
   union all
   select 'index:'||pg_get_indexdef(i.indexrelid) from pg_index i join pg_class c on c.oid=i.indrelid
    join pg_namespace n on n.oid=c.relnamespace where n.nspname='public'
    and (c.relname='restaurants' or c.relname=any(private.cafe_move_tables()))
   union all
   select 'trigger:'||pg_get_triggerdef(t.oid) from pg_trigger t join pg_class c on c.oid=t.tgrelid
    join pg_namespace n on n.oid=c.relnamespace where n.nspname in ('public','storage') and not t.tgisinternal
    and (c.relname='restaurants' or c.relname='objects' or c.relname=any(private.cafe_move_tables()))
 ) x;
 return jsonb_build_object('fingerprint',v,'protocol',1);
end $$;

-- JSON parsers may serialize numeric 4.00 as 4. Normalize recursively before
-- hashing so a lossless JSON round-trip does not invalidate the backup.
create function private.cafe_move_canonical(p_value jsonb) returns jsonb
language plpgsql immutable set search_path='' as $$
declare result jsonb;
begin
 case jsonb_typeof(p_value)
 when 'number' then return to_jsonb(trim_scale((p_value#>>'{}')::numeric));
 when 'object' then
  select coalesce(jsonb_object_agg(k,private.cafe_move_canonical(v)),'{}') into result from jsonb_each(p_value) e(k,v);
  return result;
 when 'array' then
  select coalesce(jsonb_agg(private.cafe_move_canonical(v) order by n),'[]') into result from jsonb_array_elements(p_value) with ordinality e(v,n);
  return result;
 else return p_value;
 end case;
end $$;

create function private.cafe_move_manifest(p_tables jsonb,p_restaurant jsonb) returns jsonb
language plpgsql immutable set search_path='' as $$
declare t text; a jsonb; m jsonb:='{}';
begin
 foreach t in array private.cafe_move_tables() loop
  select coalesce(jsonb_agg(private.cafe_move_canonical(v) order by private.cafe_move_canonical(v)::text),'[]'::jsonb) into a from jsonb_array_elements(p_tables->t) v;
  m:=m||jsonb_build_object(t,jsonb_build_object('count',jsonb_array_length(a),'md5',md5(a::text)));
 end loop;
 return jsonb_build_object('tables',m,'restaurant_md5',md5(private.cafe_move_canonical(p_restaurant)::text),
  'money',jsonb_build_object('payments',coalesce((select sum((v->>'total_due')::numeric) from jsonb_array_elements(p_tables->'payments') v),0),
   'expenses',coalesce((select sum((v->>'amount')::numeric) from jsonb_array_elements(p_tables->'shift_expenses') v),0)));
end $$;

create function private.cafe_move_rows(p_restaurant_id uuid) returns jsonb
language plpgsql set search_path='' set timezone='UTC' as $$
declare t text; a jsonb; result jsonb:='{}';
begin
 foreach t in array private.cafe_move_tables() loop
  execute format('select coalesce(jsonb_agg(to_jsonb(x) order by to_jsonb(x)::text),''[]''::jsonb) from public.%I x where restaurant_id=$1',t) into a using p_restaurant_id;
  result:=result||jsonb_build_object(t,a);
 end loop;
 return result;
end $$;

create function private.cafe_move_guard_one(p_restaurant_id uuid,p_table text) returns void
language plpgsql security definer set search_path='' as $$
declare l private.cafe_move_locks; j uuid; headers jsonb;
begin
 if p_restaurant_id is null or private.cafe_move_privileged() then return; end if;
 perform pg_advisory_xact_lock_shared(hashtext('cafe-server-move'),hashtext(p_restaurant_id::text));
 select * into l from private.cafe_move_locks where restaurant_id=p_restaurant_id;
 if p_table='storage.objects' then
  headers:=coalesce(nullif(current_setting('request.headers',true),''),'{}')::jsonb;
  if headers?'x-cafe-move-job' then
   if l.state='receiving' and current_setting('role',true)='service_role' and headers->>'x-cafe-move-job'=l.job_id::text then return; end if;
   raise exception 'cafe_maintenance';
  end if;
 end if;
 if not found then
  if exists(select 1 from private.cafe_move_reservations where placeholder_id=p_restaurant_id) then raise exception 'cafe_maintenance'; end if;
  return;
 end if;
 if l.state in ('active','preparing') then return; end if;
 if l.state='moved' then raise exception 'cafe_moved'; end if;
 -- Only the trusted Auth service may bootstrap the expected owner on a receiving target.
 if l.state='receiving' and session_user='supabase_auth_admin' and p_table in ('profiles','restaurants','restaurant_setup') then return; end if;
 raise exception 'cafe_maintenance';
end $$;

create function private.cafe_move_row_guard() returns trigger
language plpgsql security definer set search_path='' as $$
declare old_id uuid; new_id uuid;
begin
 if tg_table_schema='storage' then
  if tg_op<>'INSERT' and old.bucket_id='menu-images' and split_part(old.name,'/',1)~'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then old_id:=split_part(old.name,'/',1)::uuid; end if;
  if tg_op<>'DELETE' and new.bucket_id='menu-images' and split_part(new.name,'/',1)~'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then new_id:=split_part(new.name,'/',1)::uuid; end if;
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
do $$ declare t text; begin
 foreach t in array private.cafe_move_tables()||array['restaurants','profiles','restaurant_setup','cashier_sessions','cashier_presence','table_claims'] loop
  execute format('create trigger a_cafe_move_fence before insert or update or delete on public.%I for each row execute function private.cafe_move_row_guard()',t);
 end loop;
 create trigger a_cafe_move_fence before insert or update or delete on storage.objects for each row execute function private.cafe_move_row_guard();
end $$;

create function public.resolve_cafe_route(p_restaurant_id uuid default null,p_server_id integer default null,p_slot integer default null,p_qr_slug text default null)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare r private.cafe_routes; s public.servers;
begin
 if p_qr_slug is not null then select d.* into r from private.cafe_routes d join private.cafe_route_aliases a on a.restaurant_id=d.restaurant_id where a.qr_slug=p_qr_slug;
 elsif p_restaurant_id is not null then select * into r from private.cafe_routes where restaurant_id=p_restaurant_id;
 else select * into r from private.cafe_routes where source_server_id=p_server_id and source_slot=p_slot; end if;
 if r.restaurant_id is null then return jsonb_build_object('ok',true,'found',false); end if;
 if r.server_id<>1 then
  select * into s from public.servers where id=r.server_id and active;
  if not found then return jsonb_build_object('ok',false,'error','route_unavailable'); end if;
 end if;
 return jsonb_build_object('ok',true,'found',true,'restaurant_id',r.restaurant_id,'server_id',r.server_id,'slot',r.slot,
  'generation',r.generation,'state',r.state,'job_id',r.job_id,'url',s.url,'publishable_key',s.publishable_key);
end $$;

create function public.cafe_move_status(p_restaurant_id uuid,p_device_id uuid,p_pending integer,p_failed integer,p_protocol integer default 1)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid; sid uuid; l private.cafe_move_locks;
begin
 select p.restaurant_id into actor from public.profiles p where p.id=auth.uid();
 if actor is null then
  select s.restaurant_id,s.id into actor,sid from public.cashier_sessions s where s.expires_at>now()
   and s.token_hash=encode(extensions.digest(coalesce(private.header('x-cashier-token'),''),'sha256'),'hex') limit 1;
 end if;
 if actor is distinct from p_restaurant_id or p_device_id is null then return jsonb_build_object('ok',false,'error','sign_in_required'); end if;
 if p_pending is null or p_failed is null or p_pending<0 or p_failed<0 or p_protocol<>1 then return jsonb_build_object('ok',false,'error','unsupported_protocol'); end if;
 select * into l from private.cafe_move_locks where restaurant_id=actor;
 insert into private.cafe_move_devices(restaurant_id,device_id,last_seen,pending,failed,protocol,session_id,ack_job)
 values(actor,p_device_id,now(),p_pending,p_failed,p_protocol,sid,case when p_pending=0 and p_failed=0 then l.job_id end)
 on conflict(restaurant_id,device_id) do update set last_seen=excluded.last_seen,pending=excluded.pending,failed=excluded.failed,
  protocol=excluded.protocol,session_id=excluded.session_id,ack_job=excluded.ack_job;
 return jsonb_build_object('ok',true,'state',case when l.state='cancelling' then 'frozen' else coalesce(l.state,'active') end,'job_id',l.job_id,'generation',coalesce(l.generation,1),
  'target_server_id',l.target_server_id,'target_slot',l.target_slot);
end $$;

create function public.cafe_move_preflight(p_restaurant_id uuid) returns jsonb
language plpgsql set search_path='' set timezone='UTC' as $$
declare r public.restaurants; blockers jsonb:='[]'; owners jsonb; devices jsonb;
begin
 perform private.cafe_move_admin(); perform private.cafe_move_inventory();
 select * into r from public.restaurants where id=p_restaurant_id;
 if not found then raise exception 'Cafe not found'; end if;
 select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'email',u.email,'display_name',p.display_name)),'[]') into owners
 from public.profiles p join auth.users u on u.id=p.id where p.restaurant_id=r.id;
 if jsonb_array_length(owners)<>1 or coalesce(owners->0->>'email','')='' then blockers:=blockers||'"Exactly one owner account with an email is required"'::jsonb; end if;
 if exists(select 1 from public.shifts where restaurant_id=r.id and closed_at is null) then blockers:=blockers||'"Close all shifts before preparing a move"'::jsonb; end if;
 if exists(select 1 from public.orders where restaurant_id=r.id and status::text<>'paid') or exists(select 1 from public.cart_lines where restaurant_id=r.id) then blockers:=blockers||'"Settle all orders and clear carts before preparing a move"'::jsonb; end if;
 select coalesce(jsonb_agg(to_jsonb(d) order by d.device_id),'[]') into devices from private.cafe_move_devices d where d.restaurant_id=r.id;
 if jsonb_array_length(devices)=0 then blockers:=blockers||'"Sign in every till using the server-move compatible app"'::jsonb; end if;
 return jsonb_build_object('ok',true,'restaurant',jsonb_build_object('id',r.id,'slot',r.slot,'name',r.name,'guest_menu_url',r.public_menu_url,'public_menu_url',r.public_menu_url),
  'schema_fingerprint',public.cafe_move_schema()->>'fingerprint','owners',owners,'devices',devices,'blockers',blockers,'ready',jsonb_array_length(blockers)=0,
  'images',coalesce((select jsonb_agg(jsonb_build_object('bucket_id',o.bucket_id,'name',o.name,'metadata',o.metadata) order by o.name) from storage.objects o where o.bucket_id='menu-images' and split_part(o.name,'/',1)=r.id::text),'[]'),
  'qr_slugs',coalesce((select jsonb_agg(t.qr_slug order by t.qr_slug) from public.dining_tables t where t.restaurant_id=r.id),'[]'));
end $$;

-- Never grant privileged migration operations to API roles. Only the two client
-- endpoints below are callable using a publishable key, with their own scope checks.
do $$ declare f record; begin
 for f in select p.oid::regprocedure as name from pg_proc p join pg_namespace n on n.oid=p.pronamespace
  where (n.nspname='private' and p.proname like 'cafe_move_%') or (n.nspname='public' and (p.proname like 'cafe_move_%' or p.proname='resolve_cafe_route'))
 loop execute format('revoke all on function %s from public,anon,authenticated,service_role',f.name); end loop;
end $$;
grant execute on function public.resolve_cafe_route(uuid,integer,integer,text) to anon,authenticated;
grant execute on function public.cafe_move_status(uuid,uuid,integer,integer,integer) to anon,authenticated;

create function public.cafe_move_list_jobs() returns jsonb
language plpgsql set search_path='' as $$
begin
 perform private.cafe_move_admin();
 return jsonb_build_object('ok',true,'jobs',coalesce((select jsonb_agg(to_jsonb(j)||jsonb_build_object('job_id',j.id) order by j.updated_at desc)
  from private.cafe_move_jobs j where j.stage not in ('completed','cancelled')),'[]'));
end $$;
revoke all on function public.cafe_move_list_jobs() from public,anon,authenticated,service_role;

create function public.cafe_move_cancel_owner(p_restaurant_id uuid,p_job_id uuid) returns jsonb
language plpgsql set search_path='' as $$
declare rec private.cafe_move_receipts; owner_to_remove uuid; candidate uuid;
begin
 perform private.cafe_move_admin();
 select * into rec from private.cafe_move_receipts where job_id=p_job_id and restaurant_id=p_restaurant_id for update;
 if not found then
  if exists(select 1 from private.cafe_move_reservations where job_id=p_job_id and restaurant_id=p_restaurant_id) then return jsonb_build_object('ok',true,'owner_id',null,'images','[]'::jsonb); end if;
  return jsonb_build_object('ok',true,'owner_id',null,'images','[]'::jsonb);
 end if;
 if rec.activated_at is not null or not exists(select 1 from private.cafe_move_locks where restaurant_id=p_restaurant_id and job_id=p_job_id and state='receiving') then
  raise exception 'Activated or unrelated owner cannot be removed';
 end if;
 select p.id into candidate from public.profiles p where p.restaurant_id=p_restaurant_id;
 candidate:=coalesce(candidate,rec.owner_id);
 if candidate is null then return jsonb_build_object('ok',true,'owner_id',null,'images',rec.images); end if;
 select u.id into owner_to_remove from auth.users u where u.id=candidate
  and lower(u.email)=lower(rec.owner->>'email')
  and u.raw_app_meta_data->>'cafe_move_job'=p_job_id::text
  and u.raw_app_meta_data->>'cafe_move_restaurant'=p_restaurant_id::text;
 if owner_to_remove is null then
  if not exists(select 1 from auth.users where id=candidate) then return jsonb_build_object('ok',true,'owner_id',null,'images',rec.images); end if;
  raise exception 'Owner was not created by this move; cancellation requires manual review';
 end if;
 if rec.owner_id is not null and rec.owner_id<>owner_to_remove then raise exception 'Owner identity changed'; end if;
 update private.cafe_move_receipts set owner_id=owner_to_remove where job_id=p_job_id;
 return jsonb_build_object('ok',true,'owner_id',owner_to_remove,'images',rec.images);
end $$;
revoke all on function public.cafe_move_cancel_owner(uuid,uuid) from public,anon,authenticated,service_role;

create function public.cafe_move_cancel_claim(p_restaurant_id uuid,p_job_id uuid) returns jsonb
language plpgsql set search_path='' as $$
declare l private.cafe_move_locks;
begin
 perform private.cafe_move_admin();
 perform pg_advisory_xact_lock(hashtext('cafe-server-move'),hashtext(p_restaurant_id::text));
 if not exists(select 1 from public.restaurants where id=p_restaurant_id) then raise exception 'Source cafe not found'; end if;
 if exists(select 1 from private.cafe_move_cancelled_jobs where job_id=p_job_id and restaurant_id=p_restaurant_id) then return jsonb_build_object('ok',true,'state','cancelled'); end if;
 select * into l from private.cafe_move_locks where restaurant_id=p_restaurant_id for update;
 if found then
  if l.state='moved' or l.state='receiving' or (l.job_id<>p_job_id and l.state<>'active') or (l.state='active' and l.job_id=p_job_id) then
   raise exception 'Source has moved or belongs to another job; do not discard target';
  end if;
 end if;
 insert into private.cafe_move_locks(restaurant_id,job_id,state) values(p_restaurant_id,p_job_id,'cancelling')
 on conflict(restaurant_id) do update set job_id=p_job_id,state='cancelling',updated_at=now();
 return jsonb_build_object('ok',true,'state','cancelling');
end $$;
revoke all on function public.cafe_move_cancel_claim(uuid,uuid) from public,anon,authenticated,service_role;

-- Retained source copies and receiving targets are not active fleet members.
-- Café activity, not billed resource allocation. Uses completed calendar days in Tripoli;
-- offline receipts appear only after upload. Storage is a current snapshot of menu-images.
create or replace function public.vendor_cafe_usage(p_password text, p_days integer default 30)
returns jsonb
language plpgsql
volatile -- dev_allowed records failed password attempts
security definer
set search_path = ''
as $$
declare
  today date := (now() at time zone 'Africa/Tripoli')::date;
  starts timestamptz;
  ends timestamptz := today::timestamp at time zone 'Africa/Tripoli';
  report jsonb;
begin
  if not private.dev_allowed(p_password) then
    return jsonb_build_object('ok', false);
  end if;
  if p_days is null or p_days not in (7, 30) then
    return jsonb_build_object('ok', false, 'error', 'Choose 7 or 30 days.');
  end if;
  starts := (today - p_days)::timestamp at time zone 'Africa/Tripoli';

  with files as materialized (
    select r.id as restaurant_id,
      -- Missing or malformed size metadata must not silently become zero bytes.
      case when o.metadata->>'size' ~ '^[0-9]{1,18}$'
        then (o.metadata->>'size')::bigint end as bytes
    from storage.objects o
    left join public.restaurants r
      on split_part(o.name, '/', 1) = r.id::text and position('/' in o.name) > 0
    where o.bucket_id = 'menu-images'
  ), file_totals as (
    select restaurant_id, count(*) as objects, count(*) filter (where bytes is null) as unknown_objects,
      case when count(*) filter (where bytes is null) = 0
        then coalesce(sum(bytes), 0) end as bytes
    from files
    group by restaurant_id
  ), cafe_reports as (
    select r.id, r.name, r.slot, r.created_at,
      a.orders_yesterday, a.payments_yesterday, a.visitors_yesterday,
      a.orders_period, a.payments_period, a.visitors_period,
      case when f.objects is null then 0 else f.bytes end as storage_bytes,
      coalesce(f.objects, 0) as storage_objects,
      coalesce(f.unknown_objects, 0) as storage_unknown_objects,
      a.days
    from public.restaurants r
    left join file_totals f on f.restaurant_id = r.id
    cross join lateral (
      -- Independent, bounded scans use the existing (restaurant_id, timestamp) indexes.
      -- Aggregate before joining so multiple payments never multiply order counts.
      with order_days as (
        select (o.created_at at time zone 'Africa/Tripoli')::date as day, count(*) as orders
        from public.orders o
        where o.restaurant_id = r.id and o.created_at >= starts and o.created_at < ends
        group by 1
      ), payment_days as (
        select (p.paid_at at time zone 'Africa/Tripoli')::date as day, count(*) as payments
        from public.payments p
        where p.restaurant_id = r.id and p.paid_at >= starts and p.paid_at < ends
        group by 1
      ), daily as (
        select today - p_days + g.offset_day as day,
          coalesce(o.orders, 0) as orders, coalesce(p.payments, 0) as payments,
          coalesce(v.visitors, 0) as visitors
        from generate_series(0, p_days - 1) as g(offset_day)
        left join order_days o on o.day = today - p_days + g.offset_day
        left join payment_days p on p.day = today - p_days + g.offset_day
        left join public.guest_visit_days v
          on v.restaurant_id = r.id and v.day = today - p_days + g.offset_day
      )
      select coalesce(sum(d.orders) filter (where d.day = today - 1), 0) as orders_yesterday,
        coalesce(sum(d.payments) filter (where d.day = today - 1), 0) as payments_yesterday,
        coalesce(sum(d.visitors) filter (where d.day = today - 1), 0) as visitors_yesterday,
        coalesce(sum(d.orders), 0) as orders_period,
        coalesce(sum(d.payments), 0) as payments_period,
        coalesce(sum(d.visitors), 0) as visitors_period,
        jsonb_agg(to_jsonb(d) order by d.day) as days
      from daily d
    ) a
    where not exists(select 1 from private.cafe_move_locks ml where ml.restaurant_id=r.id and ml.state in ('moved','receiving'))
  )
  select jsonb_build_object(
    'ok', true,
    'span_days', p_days,
    'timezone', 'Africa/Tripoli',
    'sampled_at', now(),
    'period_start', today - p_days,
    'period_end', today - 1,
    'storage_unattributed_bytes', case when exists (select 1 from file_totals where restaurant_id is null)
      then (select bytes from file_totals where restaurant_id is null) else 0 end,
    'storage_unattributed_objects', coalesce((select objects from file_totals where restaurant_id is null), 0),
    'storage_unattributed_unknown_objects', coalesce((select unknown_objects from file_totals where restaurant_id is null), 0),
    'cafes', coalesce((select jsonb_agg(to_jsonb(c) order by c.orders_period desc, c.slot nulls last, c.name)
      from cafe_reports c), '[]'::jsonb)
  ) into report;
  return report;
end;
$$;

-- This intentionally follows the existing vendor RPC model: cross-café reads require
-- the rate-limited developer password, even when called with a valid app JWT.
revoke all on function public.vendor_cafe_usage(text, integer) from public, anon, authenticated;
grant execute on function public.vendor_cafe_usage(text, integer) to anon, authenticated;

create or replace function public.vendor_fleet(p_password text)
returns jsonb
language plpgsql
volatile -- the password check records failed attempts, so this cannot be stable
security definer
set search_path = ''
as $$
begin
  if not private.dev_allowed(p_password) then
    return jsonb_build_object('ok', false);
  end if;

  return jsonb_build_object(
    'ok', true,
    'min_app_version', coalesce((select r.min_app_version from public.app_release r where r.id), '0.0.0'),
    'new_feedback', (select count(*) from public.feedback f where f.status = 'new'),
    'cafes', coalesce((
      select jsonb_agg(c order by c.slot nulls last, c.name)
      from (
        select
          r.id,
          r.name,
          r.slot,
          r.created_at,
          r.suspended_at is not null as suspended,
          coalesce(max(p.last_seen) > now() - interval '75 seconds', false) as online,
          max(p.last_seen) as last_seen,
          (array_agg(p.app_version order by p.last_seen desc) filter (where p.app_version is not null))[1] as app_version,
          count(distinct p.session_id) filter (where p.last_seen > now() - interval '75 seconds') as tills_online
        from public.restaurants r
        left join public.cashier_presence p on p.restaurant_id = r.id
        where not exists(select 1 from private.cafe_move_locks ml where ml.restaurant_id=r.id and ml.state in ('moved','receiving'))
      group by r.id
      ) c
    ), '[]'::jsonb)
  );
end;
$$;
