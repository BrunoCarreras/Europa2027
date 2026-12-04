-- Ejecutar ÚNICAMENTE en un proyecto de desarrollo con las migraciones aplicadas.
-- Todas las cuentas y datos de prueba se revierten al terminar.
begin;
insert into auth.users(id,email) values
('eeeeeeee-0000-4000-8000-000000000001','rls-a@example.invalid'),
('eeeeeeee-0000-4000-8000-000000000002','rls-b@example.invalid'),
('eeeeeeee-0000-4000-8000-000000000003','rls-outsider@example.invalid');
insert into public.trips(id,name,start_date,end_date) values
('dddddddd-0000-4000-8000-000000000001','RLS A','2027-01-02','2027-01-17'),
('dddddddd-0000-4000-8000-000000000002','RLS B','2027-01-02','2027-01-17');
insert into public.trip_members(trip_id,user_id,name,role) values
('dddddddd-0000-4000-8000-000000000001','eeeeeeee-0000-4000-8000-000000000001','Prueba A','owner'),
('dddddddd-0000-4000-8000-000000000002','eeeeeeee-0000-4000-8000-000000000002','Prueba B','owner');
insert into europa_private.device_bindings(trip_id,auth_user_id,member_user_id) select trip_id,user_id,user_id from public.trip_members where trip_id in ('dddddddd-0000-4000-8000-000000000001','dddddddd-0000-4000-8000-000000000002');
insert into public.activities(id,trip_id,city_id,title,created_by) values
('cccccccc-0000-4000-8000-000000000001','dddddddd-0000-4000-8000-000000000001','madrid','Plan A','eeeeeeee-0000-4000-8000-000000000001'),
('cccccccc-0000-4000-8000-000000000002','dddddddd-0000-4000-8000-000000000002','paris','Plan B','eeeeeeee-0000-4000-8000-000000000002');
set local role authenticated;
set local request.jwt.claims='{"sub":"eeeeeeee-0000-4000-8000-000000000001","role":"authenticated"}';
do $$ begin
 if (select count(*) from public.trips)<>1 then raise exception 'FAIL: aislamiento de viajes'; end if;
 if (select count(*) from public.activities)<>1 then raise exception 'FAIL: aislamiento de actividades'; end if;
 if not exists(select 1 from public.participations where activity_id='cccccccc-0000-4000-8000-000000000001' and status='Me interesa') then raise exception 'FAIL: autor no anotado'; end if;
 begin
  insert into public.participations(activity_id,trip_id,user_id,status) values('cccccccc-0000-4000-8000-000000000002','dddddddd-0000-4000-8000-000000000002','eeeeeeee-0000-4000-8000-000000000001','Me interesa');
  raise exception 'FAIL: pudo participar en otro viaje';
 exception when insufficient_privilege then null; end;
 begin
  update public.trip_members set role='member' where user_id=auth.uid();
  raise exception 'FAIL: cliente puede cambiar roles';
 exception when insufficient_privilege then null; end;
 begin
  insert into public.movements(trip_id,action,entity_name) values('dddddddd-0000-4000-8000-000000000001','falso','falso');
  raise exception 'FAIL: cliente puede falsificar historial';
 exception when insufficient_privilege then null; end;
 begin
  select email from public.invites;
  raise exception 'FAIL: lista de correos expuesta';
 exception when insufficient_privilege then null; end;
 update public.trip_members set name='Nombre actualizado' where user_id=auth.uid();
 update public.participations set status='Confirmado' where user_id=auth.uid();
 if not exists(select 1 from public.participations where user_id=auth.uid() and status='Confirmado') then raise exception 'FAIL: no pudo responder'; end if;
 raise notice 'PASS: aislamiento, roles, historial, invitaciones, perfil y participación';
end $$;
set local request.jwt.claims='{"sub":"eeeeeeee-0000-4000-8000-000000000003","role":"authenticated"}';
do $$ begin
 if exists(select 1 from public.trips) or exists(select 1 from public.activities) or exists(select 1 from public.places) or exists(select 1 from public.logistics) then raise exception 'FAIL: cuenta ajena puede leer datos'; end if;
 raise notice 'PASS: cuenta sin membresía no ve datos';
end $$;
reset role;
set local role anon;
do $$ begin
 begin
  perform 1 from public.logistics;
  raise exception 'FAIL: anon puede consultar reservas';
 exception when insufficient_privilege then null; end;
 raise notice 'PASS: anónimo sin acceso a reservas';
end $$;
reset role;
rollback;
