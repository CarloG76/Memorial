-- Family visibility can change after publication without rotating the permanent QR
-- or public token. Delegated actions require a live, scoped family context.
create or replace function public.family_get_memorial_visibility(
 target_memorial uuid, context_key uuid default null
)
returns jsonb language plpgsql stable security definer set search_path=''
as $visibility$
declare actor_type text; m public.memorials%rowtype;
begin
 actor_type:=public.memorial_publication_actor_type(target_memorial,context_key);
 select * into m from public.memorials where id=target_memorial;
 if not found then raise exception 'MEMORIAL_NOT_FOUND' using errcode='22023';end if;
 return jsonb_build_object(
  'visibility',m.visibility,
  'status',m.status,
  'is_published',m.status='PUBLISHED_ACTIVE',
  'public_token',case when m.status='PUBLISHED_ACTIVE' then m.public_token else null end,
  'actor_type',actor_type
 );
end;
$visibility$;

create or replace function public.family_set_memorial_visibility(
 target_memorial uuid, selected_visibility text, context_key uuid default null
)
returns jsonb language plpgsql security definer set search_path=''
as $visibility$
declare actor uuid:=auth.uid(); actor_type text; m public.memorials%rowtype;
begin
 -- A family OWNER or an actual agency/platform delegate may manage visibility.
 -- The helper checks actor identity, memorial ownership and context expiry.
 actor_type:=public.memorial_publication_actor_type(target_memorial,context_key);
 if selected_visibility is null or selected_visibility not in ('UNLISTED','PUBLIC')
 then raise exception 'INVALID_VISIBILITY' using errcode='22023';end if;
 select * into m from public.memorials where id=target_memorial for update;
 if not found then raise exception 'MEMORIAL_NOT_FOUND' using errcode='22023';end if;
 if m.status<>'PUBLISHED_ACTIVE' or m.first_published_at is null
 then raise exception 'MEMORIAL_NOT_PUBLISHED' using errcode='22023';end if;
 if m.visibility is distinct from selected_visibility then
  update public.memorials set visibility=selected_visibility where id=target_memorial;
  update public.memorial_publication_approvals
   set visibility=selected_visibility where memorial_id=target_memorial;
  insert into public.memorial_presentation_audit(
   memorial_id,actor_id,action,old_values,new_values
  ) values (
   target_memorial,actor,'FAMILY_VISIBILITY_CHANGED',
   jsonb_build_object('visibility',m.visibility),
   jsonb_build_object('visibility',selected_visibility,'actor_type',actor_type,
    'context_id',context_key)
  );
  if actor_type='AGENCY_AS_FAMILY' then
   insert into public.agency_family_operator_events(context_id,actor_id,action,memorial_id,data)
   values(context_key,actor,'FAMILY_VISIBILITY_CHANGED',target_memorial,
    jsonb_build_object('from',m.visibility,'to',selected_visibility));
  elsif actor_type='SUPERADMIN_AS_FAMILY' then
   insert into public.platform_operator_context_events(
    context_id,actor_id,event_type,target_type,target_id,before_data,after_data
   ) values(context_key,actor,'FAMILY_VISIBILITY_CHANGED','MEMORIAL',target_memorial,
    jsonb_build_object('visibility',m.visibility),
    jsonb_build_object('visibility',selected_visibility));
  end if;
 end if;
 return jsonb_build_object('visibility',selected_visibility,'status',m.status,
  'public_token',m.public_token,'changed',m.visibility is distinct from selected_visibility);
end;
$visibility$;

revoke all on function public.family_get_memorial_visibility(uuid,uuid),
 public.family_set_memorial_visibility(uuid,text,uuid) from public,anon,authenticated;
grant execute on function public.family_get_memorial_visibility(uuid,uuid),
 public.family_set_memorial_visibility(uuid,text,uuid) to authenticated;
