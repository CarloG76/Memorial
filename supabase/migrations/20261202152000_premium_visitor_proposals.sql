-- Premium proposals belong to published memorials under active coverage,
-- regardless of DEMO/real status. The Edge Function validates an UNLISTED
-- share token before invoking this service-only rate limiter.
create or replace function public.visitor_memory_allow(memorial_key uuid, ip_key text)
returns boolean language plpgsql security definer set search_path=''
as $visitor$
declare ip_total integer; memorial_total integer;
day_key date:=(now() at time zone 'utc')::date;
begin
 if auth.role()<>'service_role' then
  raise exception 'NOT_AUTHORIZED' using errcode='42501';
 end if;
 if memorial_key is null or ip_key is null or length(ip_key)<>64 then return false;end if;
 if not exists(
  select 1 from public.memorials m
  where m.id=memorial_key and m.visibility in ('PUBLIC','UNLISTED')
   and m.status='PUBLISHED_ACTIVE' and m.first_published_at is not null
   and m.covered_until>now() and m.tier='PREMIUM'
 ) then return false;end if;
 insert into app_private.visitor_memories_rate_limit(rate_key,submitted_on,total)
 values('ip:'||ip_key,day_key,1)
 on conflict(rate_key,submitted_on) do update
 set total=app_private.visitor_memories_rate_limit.total+1
 returning total into ip_total;
 insert into app_private.visitor_memories_rate_limit(rate_key,submitted_on,total)
 values('memorial:'||memorial_key::text,day_key,1)
 on conflict(rate_key,submitted_on) do update
 set total=app_private.visitor_memories_rate_limit.total+1
 returning total into memorial_total;
 return ip_total<=8 and memorial_total<=40;
end
$visitor$;
revoke all on function public.visitor_memory_allow(uuid,text) from public,anon,authenticated;
grant execute on function public.visitor_memory_allow(uuid,text) to service_role;
