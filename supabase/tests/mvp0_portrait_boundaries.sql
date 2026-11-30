-- Ephemeral CI ONLY. Assert allowed and forbidden actions after applying the
-- full 20261127154500_mvp0_agency_portrait_delegation.sql migration.
-- Agency operator BEFORE delegation:
set role authenticated;
select set_config('request.jwt.claims','{"sub":"11111111-1111-4111-8111-111111111111"}',false);
do $$
begin
 if public.can_upload_memorial_portrait('dddddddd-dddd-4ddd-8ddd-dddddddddddd')
 then raise exception 'Cross-agency upload authorized';end if;
 if not public.can_upload_memorial_portrait('cccccccc-cccc-4ccc-8ccc-cccccccccccc')
 then raise exception 'Valid delegated upload rejected';end if;
end $$;
-- Even WITH a delegation, a direct unlogged portrait write must be denied.
do $$
declare denied boolean:=false;
begin
 begin
  perform public.set_memorial_portrait(
   'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
   'cccccccc-cccc-4ccc-8ccc-cccccccccccc/ffffffff-ffff-4fff-8fff-ffffffffffff.jpg'
  );
 exception when insufficient_privilege then denied:=true;end;
 if not denied then raise exception 'Agency bypassed context-aware portrait RPC';end if;
end $$;
-- The context-aware, audit-backed route is allowed.
select public.agency_family_set_memorial_portrait(
 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
 'cccccccc-cccc-4ccc-8ccc-cccccccccccc/ffffffff-ffff-4fff-8fff-ffffffffffff.jpg',
 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee'
);
reset role;
do $$
begin
 if (select count(*) from public.agency_family_operator_events
  where actor_id='11111111-1111-4111-8111-111111111111'
   and action='FAMILY_PORTRAIT_UPDATED')<>1
 then raise exception 'Delegated edit missing audit';end if;
end $$;
-- An active delegation permits a Storage upload only under its own memorial.
reset role;
grant usage on schema storage to authenticated;
grant insert on storage.objects to authenticated;
set role authenticated;
select set_config('request.jwt.claims','{"sub":"11111111-1111-4111-8111-111111111111"}',false);
insert into storage.objects(bucket_id,name)
values ('memorial-portraits',
 'cccccccc-cccc-4ccc-8ccc-cccccccccccc/44444444-4444-4444-8444-444444444444.jpg');
reset role;

-- Close the context, then both upload authorization and delegated updates deny.
update public.agency_family_operator_contexts set closed_at=now()
 where id='eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee';
set role authenticated;
select set_config('request.jwt.claims','{"sub":"11111111-1111-4111-8111-111111111111"}',false);
do $$
declare denied boolean:=false;
begin
 if public.can_upload_memorial_portrait('cccccccc-cccc-4ccc-8ccc-cccccccccccc')
 then raise exception 'Closed context can still upload portrait';end if;
 begin
  perform public.agency_family_set_memorial_portrait(
   'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
   'cccccccc-cccc-4ccc-8ccc-cccccccccccc/ffffffff-ffff-4fff-8fff-ffffffffffff.jpg',
   'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee'
  );
 exception when insufficient_privilege then denied:=true;end;
 if not denied then raise exception 'Closed context can still update portrait';end if;
end $$;
-- Family owner remains able to upload and save directly.
select set_config('request.jwt.claims','{"sub":"22222222-2222-4222-8222-222222222222"}',false);
do $$
begin
 if not public.can_upload_memorial_portrait('cccccccc-cccc-4ccc-8ccc-cccccccccccc')
 then raise exception 'Family owner lost upload access';end if;
 if public.can_upload_memorial_portrait('dddddddd-dddd-4ddd-8ddd-dddddddddddd')
 then raise exception 'Family owner gained cross-tenant access';end if;
end $$;
select public.set_memorial_portrait(
 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
 'cccccccc-cccc-4ccc-8ccc-cccccccccccc/ffffffff-ffff-4fff-8fff-ffffffffffff.jpg'
);
-- Platform OWNER remains able to save directly.
select set_config('request.jwt.claims','{"sub":"33333333-3333-4333-8333-333333333333"}',false);
do $$
begin
 if not public.can_upload_memorial_portrait('cccccccc-cccc-4ccc-8ccc-cccccccccccc')
 then raise exception 'Platform OWNER lost upload access';end if;
end $$;
select public.set_memorial_portrait(
 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
 'cccccccc-cccc-4ccc-8ccc-cccccccccccc/ffffffff-ffff-4fff-8fff-ffffffffffff.jpg'
);
reset role;
-- No anonymous RPC or helper execution, and RLS still enabled on storage.
do $$
begin
 if has_function_privilege('anon','public.set_memorial_portrait(uuid,text)','EXECUTE') or
 has_function_privilege('anon','public.can_upload_memorial_portrait(uuid)','EXECUTE') or
 has_function_privilege('anon','public.agency_family_set_memorial_portrait(uuid,text,uuid)','EXECUTE')
 then raise exception 'Anonymous portrait authorization entrypoint exposed';end if;
 if not (select relrowsecurity from pg_class where oid='storage.objects'::regclass)
 then raise exception 'Storage RLS disabled';end if;
end $$;


-- Platform-owner delegated upload requires a live family context and audits it.
set role authenticated;
select set_config('request.jwt.claims','{"sub":"33333333-3333-4333-8333-333333333333"}',false);
select public.platform_context_set_memorial_portrait(
 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
 'cccccccc-cccc-4ccc-8ccc-cccccccccccc/ffffffff-ffff-4fff-8fff-ffffffffffff.jpg',
 '99999999-9999-4999-8999-999999999999'
);
reset role;
do $$
begin
 if (select count(*) from public.platform_operator_context_events
 where event_type='FAMILY_PORTRAIT_UPDATED'
 and actor_id='33333333-3333-4333-8333-333333333333'
 and context_id='99999999-9999-4999-8999-999999999999')<>1
 then raise exception 'SuperAdmin delegated edit missing context audit';end if;
end $$;
update public.platform_operator_contexts set closed_at=now()
where id='99999999-9999-4999-8999-999999999999';
set role authenticated;
select set_config('request.jwt.claims','{"sub":"33333333-3333-4333-8333-333333333333"}',false);
do $$
declare denied boolean:=false;
begin
 begin
 perform public.platform_context_set_memorial_portrait(
 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
 'cccccccc-cccc-4ccc-8ccc-cccccccccccc/ffffffff-ffff-4fff-8fff-ffffffffffff.jpg',
 '99999999-9999-4999-8999-999999999999'
 );
 exception when insufficient_privilege then denied:=true;end;
 if not denied then raise exception 'Closed SuperAdmin context allowed portrait edit';end if;
end $$;
reset role;
do $$
begin
 if has_function_privilege('anon',
 'public.platform_context_set_memorial_portrait(uuid,text,uuid)','EXECUTE')
 then raise exception 'Anonymous SuperAdmin context RPC';end if;
end $$;

-- Verify the actual Storage INSERT policy, not only its authorization helper.
-- Privileges here reproduce Supabase's authenticated Storage Data API role.
reset role;
grant usage on schema storage to authenticated;
grant insert on storage.objects to authenticated;

-- An agency operator with a closed context cannot place a new object.
set role authenticated;
select set_config('request.jwt.claims','{"sub":"11111111-1111-4111-8111-111111111111"}',false);
do $$
declare denied boolean:=false;
begin
 begin
  insert into storage.objects(bucket_id,name)
  values ('memorial-portraits',
   'cccccccc-cccc-4ccc-8ccc-cccccccccccc/11111111-1111-4111-8111-111111111112.png');
 exception when insufficient_privilege or check_violation then denied:=true;end;
 if not denied then raise exception 'Storage INSERT bypassed closed delegation';end if;
end $$;

-- A family OWNER may upload to their own memorial but never another tenant.
select set_config('request.jwt.claims','{"sub":"22222222-2222-4222-8222-222222222222"}',false);
insert into storage.objects(bucket_id,name)
values ('memorial-portraits',
 'cccccccc-cccc-4ccc-8ccc-cccccccccccc/22222222-2222-4222-8222-222222222223.webp');
do $$
declare denied boolean:=false;
begin
 begin
  insert into storage.objects(bucket_id,name)
  values ('memorial-portraits',
   'dddddddd-dddd-4ddd-8ddd-dddddddddddd/22222222-2222-4222-8222-222222222224.jpg');
 exception when insufficient_privilege or check_violation then denied:=true;end;
 if not denied then raise exception 'Cross-tenant Storage INSERT allowed';end if;
end $$;

-- Forged paths and unsupported formats are denied before UUID casting.
do $$
declare denied boolean:=false;
begin
 begin
  insert into storage.objects(bucket_id,name)
  values ('memorial-portraits','not-a-uuid/something.svg');
 exception when insufficient_privilege or check_violation then denied:=true;end;
 if not denied then raise exception 'Malformed Storage object path accepted';end if;
end $$;
reset role;
