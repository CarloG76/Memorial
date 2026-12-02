-- Ephemeral Postgres only. Use existing published memorial fixtures.
create role service_role nologin;
grant usage on schema auth to service_role;
create function auth.role() returns text language sql stable set search_path=''
as $role$ select nullif(current_setting('request.jwt.claims',true),'')::jsonb->>'role' $role$;
create schema app_private;
create table app_private.visitor_memories_rate_limit(
 rate_key text not null,submitted_on date not null,total integer not null,
 primary key(rate_key,submitted_on)
);
alter table public.memorials add column tier text not null default 'STANDARD';
alter table public.memorials add column is_demo boolean not null default false;
update public.memorials set tier='PREMIUM',is_demo=false,status='PUBLISHED_ACTIVE',
 visibility='UNLISTED',first_published_at=now(),covered_until=now()+interval '1 year'
where id='cccccccc-cccc-4ccc-8ccc-cccccccccccc';

set role service_role;
select set_config('request.jwt.claims','{"role":"service_role"}',false);
do $test$
begin
 if not public.visitor_memory_allow('cccccccc-cccc-4ccc-8ccc-cccccccccccc',repeat('1',64))
 then raise exception 'Real UNLISTED PREMIUM proposal blocked';end if;
end
$test$;
reset role;

update public.memorials set visibility='PUBLIC'
where id='cccccccc-cccc-4ccc-8ccc-cccccccccccc';
set role service_role;
select set_config('request.jwt.claims','{"role":"service_role"}',false);
do $test$
begin
 if not public.visitor_memory_allow('cccccccc-cccc-4ccc-8ccc-cccccccccccc',repeat('2',64))
 then raise exception 'Real PUBLIC PREMIUM proposal blocked';end if;
end
$test$;
reset role;

update public.memorials set tier='STANDARD' where id='cccccccc-cccc-4ccc-8ccc-cccccccccccc';
set role service_role;
select set_config('request.jwt.claims','{"role":"service_role"}',false);
do $test$
begin
 if public.visitor_memory_allow('cccccccc-cccc-4ccc-8ccc-cccccccccccc',repeat('3',64))
 then raise exception 'STANDARD memorial accepted Premium photo proposal';end if;
end
$test$;
reset role;

update public.memorials set tier='PREMIUM',covered_until=now()-interval '1 day'
where id='cccccccc-cccc-4ccc-8ccc-cccccccccccc';
set role service_role;
select set_config('request.jwt.claims','{"role":"service_role"}',false);
do $test$
begin
 if public.visitor_memory_allow('cccccccc-cccc-4ccc-8ccc-cccccccccccc',repeat('4',64))
 then raise exception 'Expired memorial accepted photo proposal';end if;
end
$test$;
reset role;

update public.memorials set status='FAMILY_PREPARING',covered_until=now()+interval '1 year'
where id='cccccccc-cccc-4ccc-8ccc-cccccccccccc';
set role service_role;
select set_config('request.jwt.claims','{"role":"service_role"}',false);
do $test$
begin
 if public.visitor_memory_allow('cccccccc-cccc-4ccc-8ccc-cccccccccccc',repeat('5',64))
 then raise exception 'Unpublished memorial accepted photo proposal';end if;
end
$test$;
reset role;

-- Never permit an authenticated user to bypass the service's anonymous gate.
set role authenticated;
select set_config('request.jwt.claims','{"sub":"22222222-2222-4222-8222-222222222222","role":"authenticated"}',false);
do $test$
declare denied boolean:=false;
begin
 begin perform public.visitor_memory_allow('cccccccc-cccc-4ccc-8ccc-cccccccccccc',repeat('6',64));
 exception when insufficient_privilege then denied:=true;end;
 if not denied then raise exception 'Authenticated actor called service-only rate limiter';end if;
end
$test$;
reset role;
