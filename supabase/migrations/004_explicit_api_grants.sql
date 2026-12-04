-- Ejecutar despues de 001, 002 y 003.
-- Compatible con proyectos que desactivan los grants automaticos de tablas.
-- Los permisos habilitan operaciones; RLS sigue restringiendo sus filas.
begin;

grant usage on schema public to authenticated;

revoke all on table
 public.trips,public.cities,public.trip_cities,public.invites,
 public.trip_members,public.places,public.activities,public.participations,
 public.comments,public.logistics,public.expenses,public.movements
from anon,authenticated;

grant select on table
 public.trips,public.cities,public.trip_cities,public.trip_members,
 public.places,public.activities,public.participations,public.comments,
 public.logistics,public.expenses,public.movements
to authenticated;

grant insert on table public.places,public.activities,public.participations,
 public.comments,public.logistics,public.expenses to authenticated;

grant update(name,start_date,end_date,usd_per_eur) on public.trips to authenticated;
grant update(start_date,end_date) on public.trip_cities to authenticated;
grant update(name,color,avatar_url) on public.trip_members to authenticated;
grant update(name,city_id,category,description,address,maps_url,official_url,
 photo_url,photo_credit,photo_license_url,price_eur,duration_minutes,
 latitude,longitude,notes) on public.places to authenticated;
grant update(title,city_id,status,starts_at,duration_minutes,cost_eur)
 on public.activities to authenticated;
grant update(status) on public.participations to authenticated;
-- trip_id forma parte del payload actual; el trigger immutable_logistics
-- impide cambiarlo a otro viaje (tambien bloquea modificar el id).
grant update(trip_id,kind,title,city_id,starts_at,start_timezone,ends_at,
 end_timezone,company,address,notes,reservation,traveler_ids,latitude,longitude)
 on public.logistics to authenticated;
grant delete on public.expenses to authenticated;

revoke all on function public.is_member(uuid),public.is_owner(uuid) from public;
grant execute on function public.is_member(uuid),public.is_owner(uuid) to authenticated;

-- invites: solo administracion desde SQL Editor; movements: solo triggers.
-- Sin SELECT a anon ni INSERT/UPDATE de membresias o invitaciones por el cliente.
notify pgrst, 'reload schema';
commit;
