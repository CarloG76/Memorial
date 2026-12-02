-- Ephemeral-only authorisation fixture for the post-publication visibility RPC.
-- The preceding portrait tests deliberately revoke both delegation contexts.
alter table public.memorials add column visibility text not null default 'UNLISTED';
alter table public.memorials add column public_token text;
create table public.memorial_publication_approvals(
 memorial_id uuid primary key references public.memorials(id), visibility text not null
);
create table public.memorial_presentation_audit(
 id bigint generated always as identity primary key,
 memorial_id uuid not null references public.memorials(id),
 actor_id uuid not null references auth.users(id),
 action text not null,old_values jsonb not null,new_values jsonb not null
);
insert into public.memorial_publication_approvals(memorial_id,visibility)
 values('cccccccc-cccc-4ccc-8ccc-cccccccccccc','UNLISTED');
update public.memorials
 set status='PUBLISHED_ACTIVE',first_published_at=now(),covered_until=now()+interval '1 year',
  visibility='UNLISTED',public_token=repeat('a',48)
 where id='cccccccc-cccc-4ccc-8ccc-cccccccccccc';
-- Model real family-owner and contextual actor checks; the earlier tests use
-- the smaller agency-only stub and have already finished by this point.
create or replace function public.memorial_publication_actor_type(target_memorial uuid,context_key uuid)
returns text language plpgsql stable security definer set search_path=''
as $context$
begin
 if auth.uid() is null then raise exception 'NOT_AUTHORIZED' using errcode='42501';end if;
 if context_key is null and exists(
  select 1 from public.family_members f where f.memorial_id=target_memorial
   and f.user_id=auth.uid() and f.active and f.role='OWNER')
 then return 'FAMILY_OWNER';end if;
 if context_key is not null then
  if exists(select 1 from public.agency_family_operator_contexts c
   join public.memorials m on m.id=c.memorial_id and m.agency_id=c.agency_id
   join public.agency_members a on a.user_id=c.actor_id and a.agency_id=c.agency_id
   where c.id=context_key and c.memorial_id=target_memorial and c.actor_id=auth.uid()
    and c.closed_at is null and c.expires_at>now() and a.active
    and a.role in ('OWNER','OPERATOR'))
  then return 'AGENCY_AS_FAMILY';end if;
  if exists(select 1 from public.platform_operator_contexts c
   join public.platform_memberships p on p.user_id=c.actor_id
   where c.id=context_key and c.memorial_id=target_memorial and c.actor_id=auth.uid()
    and c.context_type='FAMILY' and c.closed_at is null and c.expires_at>now()
    and p.active and p.role='OWNER')
  then return 'SUPERADMIN_AS_FAMILY';end if;
 end if;
 raise exception 'NOT_AUTHORIZED' using errcode='42501';
end
$context$;

-- Owner updates visibility without rotating the token.
set role authenticated;
select set_config('request.jwt.claims','{"sub":"22222222-2222-4222-8222-222222222222"}',false);
do $check$
declare result jsonb;
begin
 result:=public.family_set_memorial_visibility('cccccccc-cccc-4ccc-8ccc-cccccccccccc','PUBLIC',null);
 if result->>'visibility'<>'PUBLIC' or result->>'public_token'<>repeat('a',48)
 then raise exception 'Owner update failed or public token rotated';end if;
 result:=public.family_get_memorial_visibility('cccccccc-cccc-4ccc-8ccc-cccccccccccc',null);
 if result->>'visibility'<>'PUBLIC' then raise exception 'Owner cannot read current visibility';end if;
end
$check$;
reset role;

-- Same value is idempotent and never duplicates audit.
set role authenticated;
select set_config('request.jwt.claims','{"sub":"22222222-2222-4222-8222-222222222222"}',false);
select public.family_set_memorial_visibility('cccccccc-cccc-4ccc-8ccc-cccccccccccc','PUBLIC',null);
reset role;
do $check$
begin
 if (select count(*) from public.memorial_presentation_audit where action='FAMILY_VISIBILITY_CHANGED')<>1
 then raise exception 'Idempotent visibility change created duplicate audit';end if;
 if (select visibility from public.memorial_publication_approvals where memorial_id='cccccccc-cccc-4ccc-8ccc-cccccccccccc')<>'PUBLIC'
 then raise exception 'Publication approval visibility not synchronized';end if;
end
$check$;

-- Owner cannot modify a memorial belonging to another tenant.
set role authenticated;
select set_config('request.jwt.claims','{"sub":"22222222-2222-4222-8222-222222222222"}',false);
do $check$
declare blocked boolean:=false;
begin
 begin perform public.family_set_memorial_visibility('dddddddd-dddd-4ddd-8ddd-dddddddddddd','PUBLIC',null);
 exception when insufficient_privilege then blocked:=true;end;
 if not blocked then raise exception 'Cross-tenant visibility update allowed';end if;
end
$check$;
reset role;

-- Closed delegated contexts cannot bypass owner membership.
set role authenticated;
select set_config('request.jwt.claims','{"sub":"11111111-1111-4111-8111-111111111111"}',false);
do $check$
declare blocked boolean:=false;
begin
 begin perform public.family_set_memorial_visibility(
  'cccccccc-cccc-4ccc-8ccc-cccccccccccc','UNLISTED',
  'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee');
 exception when insufficient_privilege then blocked:=true;end;
 if not blocked then raise exception 'Closed agency delegation edited visibility';end if;
end
$check$;
reset role;

-- Reopen context in disposable DB to verify audit and successful delegated write.
update public.agency_family_operator_contexts set closed_at=null
 where id='eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee';
set role authenticated;
select set_config('request.jwt.claims','{"sub":"11111111-1111-4111-8111-111111111111"}',false);
select public.family_set_memorial_visibility('cccccccc-cccc-4ccc-8ccc-cccccccccccc','UNLISTED','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee');
reset role;
do $check$
begin
 if (select count(*) from public.agency_family_operator_events where action='FAMILY_VISIBILITY_CHANGED')<>1
 then raise exception 'Delegation visibility event absent';end if;
 if (select public_token from public.memorials where id='cccccccc-cccc-4ccc-8ccc-cccccccccccc')<>repeat('a',48)
 then raise exception 'Permanent link was rotated';end if;
 if has_function_privilege('anon','public.family_set_memorial_visibility(uuid,text,uuid)','execute')
 then raise exception 'Anonymous visibility mutation exposed';end if;
end
$check$;
