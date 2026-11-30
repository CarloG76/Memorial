-- Portraits stay private before publication and after coverage expires.
-- Existing profile URLs remain unchanged; the client downloads with Storage RLS.
-- Requires the verified mvp0_agency_portrait_delegation migration.
update storage.buckets set public=false where id='memorial-portraits';

create or replace function public.can_read_memorial_portrait(target_memorial uuid, object_key text)
returns boolean language sql stable security definer set search_path=''
as $$
 select exists(
  select 1 from public.memorials m
  left join public.memorial_public_demo_profiles p on p.memorial_id=m.id
  where m.id=target_memorial
   and (
    -- Anonymous visitors may read only the currently attached, published,
    -- covered portrait. Guessing an old object key never exposes a draft.
    (m.status='PUBLISHED_ACTIVE' and m.first_published_at is not null
     and m.covered_until>now()
     and p.portrait_url='/storage/v1/object/public/memorial-portraits/'||object_key)
    or (
     auth.uid() is not null and (
      exists(select 1 from public.family_members f
       where f.memorial_id=m.id and f.user_id=auth.uid() and f.active
        and (f.role='OWNER' or (f.role='EDITOR' and f.can_edit_content)))
      or exists(select 1 from public.agency_members a
       where a.agency_id=m.agency_id and a.user_id=auth.uid()
        and a.active and a.role in ('OWNER','OPERATOR'))
      or exists(select 1 from public.platform_memberships pm
       where pm.user_id=auth.uid() and pm.role='OWNER' and pm.active)
     )
    )
   )
 );
$$;
revoke all on function public.can_read_memorial_portrait(uuid,text) from public,anon,authenticated;
grant execute on function public.can_read_memorial_portrait(uuid,text) to anon,authenticated;

drop policy if exists memorial_portrait_controlled_read on storage.objects;
create policy memorial_portrait_controlled_read on storage.objects
for select to anon,authenticated
using(
 bucket_id='memorial-portraits'
 and case when name ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}[.](jpg|png|webp)$'
  then public.can_read_memorial_portrait(split_part(name,'/',1)::uuid,name)
  else false end
);

-- Policy evaluation runs as authenticated/anon, which cannot SELECT the
-- private profile table. Keep the cleanup check in a narrowly scoped definer.
create or replace function public.can_delete_orphan_portrait(target_memorial uuid, object_key text)
returns boolean language sql stable security definer set search_path=''
as $portrait_cleanup$
 select public.can_upload_memorial_portrait(target_memorial)
 and not exists(
  select 1 from public.memorial_public_demo_profiles p
  where p.memorial_id=target_memorial
   and p.portrait_url='/storage/v1/object/public/memorial-portraits/'||object_key
 );
$portrait_cleanup$;
revoke all on function public.can_delete_orphan_portrait(uuid,text) from public,anon,authenticated;
grant execute on function public.can_delete_orphan_portrait(uuid,text) to authenticated;

-- Clean up only unlinked files owned by an authorized editor.
-- The latest attached portrait must not be deleted directly via Storage.
drop policy if exists memorial_portrait_orphan_cleanup on storage.objects;
create policy memorial_portrait_orphan_cleanup on storage.objects
for delete to authenticated
using (
 bucket_id='memorial-portraits'
 and case when name ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}[.](jpg|png|webp)$'
  then public.can_delete_orphan_portrait(split_part(name,'/',1)::uuid,name)
  else false end
);
