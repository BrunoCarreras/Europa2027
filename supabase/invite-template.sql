-- LEGADO: no usar con el acceso anonimo por enlace. Ver CONFIGURACION_SUPABASE.md.
-- NO completar con correos reales en un commit público.
-- Pegá este archivo en SQL Editor, reemplazá los seis correos y ejecutalo allí.
-- Hacerlo ANTES de crear/invitar los usuarios desde Authentication > Users.
begin;
insert into public.invites(trip_id,email,name,role) values
('20270000-0000-4000-8000-000000000001','bruno@example.com','Bruno','owner'),
('20270000-0000-4000-8000-000000000001','daniel@example.com','Daniel','member'),
('20270000-0000-4000-8000-000000000001','viajero3@example.com','Viajero 3','member'),
('20270000-0000-4000-8000-000000000001','viajero4@example.com','Viajero 4','member'),
('20270000-0000-4000-8000-000000000001','viajero5@example.com','Viajero 5','member'),
('20270000-0000-4000-8000-000000000001','viajero6@example.com','Viajero 6','member')
on conflict(trip_id,email) do update set name=excluded.name,role=excluded.role;
-- También vincula cuentas que ya existían cuando se creó la lista autorizada.
insert into public.trip_members(trip_id,user_id,name,role)
select i.trip_id,u.id,i.name,i.role from public.invites i join auth.users u on lower(u.email)=i.email
where i.trip_id='20270000-0000-4000-8000-000000000001'
on conflict(trip_id,user_id) do nothing;
commit;
