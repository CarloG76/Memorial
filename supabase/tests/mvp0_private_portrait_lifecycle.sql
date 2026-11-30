-- Ephemeral CI: prove the private portrait lifecycle, including RLS SELECT.
reset role;
grant usage on schema storage to anon,authenticated;
grant select on storage.objects to anon,authenticated;
grant delete on storage.objects to authenticated;

do $$
begin
 if (select public from storage.buckets where id='memorial-portraits')
 then raise exception 'Portrait bucket remains public';end if;
end $$;

-- Existing owner-linked image starts as FAMILY_PREPARING: public gets no rows.
set role anon;
select set_config('request.jwt.claims','{}',false);
do $$
begin
 if (select count(*) from storage.objects where bucket_id='memorial-portraits')<>0
 then raise exception 'Anonymous draft portrait exposed';end if;
end $$;
reset role;

-- Family and current agency can see their own draft; unrelated users cannot.
set role authenticated;
select set_config('request.jwt.claims','{"sub":"22222222-2222-4222-8222-222222222222"}',false);
do $$
begin
 if (select count(*) from storage.objects where bucket_id='memorial-portraits')<>3
 then raise exception 'Family owner cannot read draft portrait objects';end if;
end $$;
select set_config('request.jwt.claims','{"sub":"11111111-1111-4111-8111-111111111111"}',false);
do $$
begin
 if (select count(*) from storage.objects where bucket_id='memorial-portraits')<>3
 then raise exception 'Agency cannot read own draft portrait objects';end if;
end $$;
reset role;

-- Public reads are allowed only after publication with active coverage.
update public.memorials set status='PUBLISHED_ACTIVE',first_published_at=now(),
 covered_until=now()+interval '30 days'
where id='cccccccc-cccc-4ccc-8ccc-cccccccccccc';
set role anon;
select set_config('request.jwt.claims','{}',false);
do $$
begin
 if (select count(*) from storage.objects where bucket_id='memorial-portraits')<>1
 then raise exception 'Anonymous reads not limited to linked published portrait';end if;
end $$;
reset role;
update public.memorials set covered_until=now()-interval '1 minute'
where id='cccccccc-cccc-4ccc-8ccc-cccccccccccc';
set role anon;
select set_config('request.jwt.claims','{}',false);
do $$
begin
 if (select count(*) from storage.objects where bucket_id='memorial-portraits')<>0
 then raise exception 'Expired portrait visible to anonymous user';end if;
end $$;
reset role;

-- The attached portrait is protected from Storage DELETE even for its owner.
set role authenticated;
select set_config('request.jwt.claims','{"sub":"22222222-2222-4222-8222-222222222222"}',false);
delete from storage.objects
where bucket_id='memorial-portraits' and name=
 'cccccccc-cccc-4ccc-8ccc-cccccccccccc/ffffffff-ffff-4fff-8fff-ffffffffffff.jpg';
reset role;
do $$
begin
 if not exists(select 1 from storage.objects where bucket_id='memorial-portraits'
  and name='cccccccc-cccc-4ccc-8ccc-cccccccccccc/ffffffff-ffff-4fff-8fff-ffffffffffff.jpg')
 then raise exception 'Storage DELETE removed currently linked portrait';end if;
end $$;

-- Previously created orphan may be removed by its authorized owner.
set role authenticated;
select set_config('request.jwt.claims','{"sub":"22222222-2222-4222-8222-222222222222"}',false);
delete from storage.objects
where bucket_id='memorial-portraits' and name=
 'cccccccc-cccc-4ccc-8ccc-cccccccccccc/22222222-2222-4222-8222-222222222223.webp';
reset role;
do $$
begin
 if exists(select 1 from storage.objects where bucket_id='memorial-portraits'
  and name='cccccccc-cccc-4ccc-8ccc-cccccccccccc/22222222-2222-4222-8222-222222222223.webp')
 then raise exception 'Authorized orphan cleanup blocked';end if;
end $$;
