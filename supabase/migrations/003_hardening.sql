begin;
alter table public.logistics add column start_timezone text check(start_timezone in ('Europe/Madrid','Europe/Paris','Europe/Rome','America/Argentina/Buenos_Aires'));
-- Limitar las columnas que puede cambiar el cliente, incluso con solicitudes REST manuales.
revoke update on public.places from authenticated;
grant update(name,city_id,category,description,address,maps_url,official_url,photo_url,photo_credit,photo_license_url,price_eur,duration_minutes,latitude,longitude,notes) on public.places to authenticated;
revoke update on public.activities from authenticated;
grant update(title,city_id,status,starts_at,duration_minutes,cost_eur) on public.activities to authenticated;
revoke update on public.participations from authenticated;
grant update(status) on public.participations to authenticated;
revoke update on public.trips from authenticated;
grant update(name,start_date,end_date,usd_per_eur) on public.trips to authenticated;
revoke update on public.trip_cities from authenticated;
grant update(start_date,end_date) on public.trip_cities to authenticated;
revoke all on public.trips,public.cities,public.trip_cities,public.trip_members,public.places,public.activities,public.participations,public.comments,public.logistics,public.expenses,public.movements from anon;
-- Funciones de políticas invocables únicamente por usuarios autenticados.
revoke all on function public.is_member(uuid),public.is_owner(uuid) from public;
grant execute on function public.is_member(uuid),public.is_owner(uuid) to authenticated;
-- Una foto opcional debe tener crédito y un enlace de licencia o permiso.
alter table public.places add constraint photo_attribution check(photo_url is null or (nullif(trim(photo_credit),'') is not null and nullif(trim(photo_license_url),'') is not null));
-- Evitar marcar un horario fuera del viaje mediante clientes distintos de la interfaz.
create function public.validate_activity_time() returns trigger language plpgsql set search_path='' as $$
declare trip_start date; trip_end date; city_zone text; local_day date;
begin
 if new.place_id is not null and not exists(select 1 from public.places where id=new.place_id and trip_id=new.trip_id and city_id=new.city_id) then
  raise exception 'El lugar y la actividad deben pertenecer a la misma ciudad y viaje';
 end if;
 if new.starts_at is not null then
  select start_date,end_date into trip_start,trip_end from public.trips where id=new.trip_id;
  select timezone into city_zone from public.cities where id=new.city_id;
  local_day:=(new.starts_at at time zone city_zone)::date;
  if local_day<trip_start or local_day>trip_end then raise exception 'La fecha debe estar dentro del viaje'; end if;
 end if;
 return new;
end $$;
create trigger validate_activity_time before insert or update on public.activities for each row execute function public.validate_activity_time();
create function public.prevent_place_move() returns trigger language plpgsql set search_path='' as $$ begin
 if new.city_id<>old.city_id and exists(select 1 from public.activities where place_id=old.id) then raise exception 'Este lugar tiene propuestas: no se puede cambiar su ciudad'; end if;
 return new;
end $$;
create trigger prevent_place_move before update on public.places for each row execute function public.prevent_place_move();
commit;
