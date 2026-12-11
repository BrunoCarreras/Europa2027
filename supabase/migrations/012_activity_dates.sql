-- Ejecutar una sola vez sobre la instalación existente. No borra propuestas.
begin;
alter table public.activities add column if not exists planned_date date;
-- Llegada confirmada a Madrid el 1; el día 4 es el traslado a Barcelona.
update public.trips set start_date=least(start_date,date '2027-01-01') where id='20270000-0000-4000-8000-000000000001';
insert into public.trip_cities(trip_id,city_id,start_date,end_date)
values ('20270000-0000-4000-8000-000000000001','madrid','2027-01-01','2027-01-04')
on conflict(trip_id,city_id) do update set start_date=excluded.start_date,end_date=excluded.end_date;
alter table public.activities disable trigger track_activity;
update public.activities a set planned_date=(a.starts_at at time zone c.timezone)::date
from public.cities c where c.id=a.city_id and a.starts_at is not null and a.planned_date is null;
alter table public.activities enable trigger track_activity;
do $$ declare item record; begin
 for item in select conname from pg_constraint where conrelid='public.activities'::regclass and contype='c'
 and pg_get_constraintdef(oid) like '%status%' and pg_get_constraintdef(oid) like '%starts_at%'
 loop execute format('alter table public.activities drop constraint %I',item.conname); end loop;
end $$;
alter table public.activities add constraint activities_scheduled_date_check
check (status not in ('Programada','Confirmada','Realizada') or planned_date is not null or starts_at is not null);
create or replace function public.validate_activity_time() returns trigger language plpgsql set search_path='' as $$
declare trip_start date; trip_end date; stay_start date; stay_end date; city_zone text; local_day date;
begin
 -- Permite borrar y mantener datos anteriores sin alterar su fecha.
 if tg_op='UPDATE' then
  if new.trip_id is not distinct from old.trip_id and new.city_id is not distinct from old.city_id
   and new.place_id is not distinct from old.place_id and new.planned_date is not distinct from old.planned_date
   and new.starts_at is not distinct from old.starts_at then return new; end if;
 end if;
 if new.place_id is not null and not exists(select 1 from public.places where id=new.place_id and trip_id=new.trip_id and city_id=new.city_id) then
  raise exception 'El lugar y la propuesta deben pertenecer a la misma ciudad y viaje';
 end if;
 if new.planned_date is null then raise exception 'Elegí un día para la propuesta'; end if;
 select start_date,end_date into trip_start,trip_end from public.trips where id=new.trip_id;
 select start_date,end_date into stay_start,stay_end from public.trip_cities where trip_id=new.trip_id and city_id=new.city_id;
 if stay_start is null or stay_end is null then raise exception 'Primero configurá la llegada y salida de esta ciudad'; end if;
 if new.planned_date<stay_start or new.planned_date>=stay_end then
  raise exception 'La fecha debe estar entre la llegada y el día anterior a la salida de esta ciudad';
 end if;
 if new.planned_date<trip_start or new.planned_date>trip_end then raise exception 'La fecha debe estar dentro del viaje'; end if;
 if new.starts_at is not null then
  select timezone into city_zone from public.cities where id=new.city_id;
  local_day:=(new.starts_at at time zone city_zone)::date;
  if local_day<>new.planned_date then raise exception 'La hora debe corresponder al día elegido en la ciudad'; end if;
 end if;
 return new;
end $$;
grant update(planned_date) on public.activities to authenticated;
-- Los permisos de INSERT/SELECT y las políticas RLS existentes se conservan.
notify pgrst,'reload schema';
commit;
