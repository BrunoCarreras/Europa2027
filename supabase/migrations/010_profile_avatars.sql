-- Avatares privados del viaje. Ejecutar despues de 001-009.
begin;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('trip-avatars','trip-avatars',false,524288,array['image/jpeg'])
on conflict(id) do update set public=false,file_size_limit=524288,allowed_mime_types=array['image/jpeg'];

create or replace function public.can_access_trip_avatar(object_name text,writing boolean default false)
returns boolean language plpgsql stable security definer set search_path='' as $$
declare parts text[]:=string_to_array(object_name,'/'); t uuid; m uuid; me uuid;
begin
 if auth.uid() is null or writing is null or object_name is null then return false; end if;
 if object_name !~ '^[0-9a-f-]{36}/[0-9a-f-]{36}/[0-9a-f-]{36}\.jpg$' then return false; end if;
 begin t:=parts[1]::uuid; m:=parts[2]::uuid; exception when invalid_text_representation then return false; end;
 me:=public.current_member_user_id(t);
 return me is not null and (not writing or me=m) and exists(select 1 from public.trip_members where trip_id=t and user_id=m);
end $$;
revoke all on function public.can_access_trip_avatar(text,boolean) from public,anon,authenticated;
grant execute on function public.can_access_trip_avatar(text,boolean) to authenticated;
grant usage on schema storage to authenticated;
grant select,insert,delete on storage.objects to authenticated;
-- Los GRANT no omiten RLS. Sin politicas para visitantes ni usuarios sin membresia.
drop policy if exists trip_avatar_read on storage.objects;
create policy trip_avatar_read on storage.objects for select to authenticated
using(bucket_id='trip-avatars' and public.can_access_trip_avatar(name,false));
drop policy if exists trip_avatar_insert on storage.objects;
create policy trip_avatar_insert on storage.objects for insert to authenticated
with check(bucket_id='trip-avatars' and public.can_access_trip_avatar(name,true));
drop policy if exists trip_avatar_delete on storage.objects;
create policy trip_avatar_delete on storage.objects for delete to authenticated
using(bucket_id='trip-avatars' and public.can_access_trip_avatar(name,true));
-- Cada foto recibe un nombre nuevo: no hace falta UPDATE ni upsert.
-- trip_members.avatar_url ya tiene GRANT UPDATE y RLS de perfil propio (004/005).
notify pgrst,'reload schema';
commit;
