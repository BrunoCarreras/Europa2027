-- Solo desarrollo, con 001-010. No carga archivos reales; todo hace rollback.
begin;
insert into auth.users(id,is_anonymous) values('eeeeeeee-0010-4000-8000-000000000001',true),('eeeeeeee-0010-4000-8000-000000000002',true),('eeeeeeee-0010-4000-8000-000000000003',true);
insert into public.trips(id,name,start_date,end_date) values('dddddddd-0010-4000-8000-000000000001','Prueba avatares','2027-01-01','2027-01-17');
insert into public.trip_members(trip_id,user_id,name,role) values
('dddddddd-0010-4000-8000-000000000001','ffffffff-0010-4000-8000-000000000001','Organizador','owner'),
('dddddddd-0010-4000-8000-000000000001','ffffffff-0010-4000-8000-000000000002','Integrante','member');
insert into europa_private.device_bindings(trip_id,auth_user_id,member_user_id) values
('dddddddd-0010-4000-8000-000000000001','eeeeeeee-0010-4000-8000-000000000001','ffffffff-0010-4000-8000-000000000001'),
('dddddddd-0010-4000-8000-000000000001','eeeeeeee-0010-4000-8000-000000000002','ffffffff-0010-4000-8000-000000000002'),
('dddddddd-0010-4000-8000-000000000001','eeeeeeee-0010-4000-8000-000000000003','ffffffff-0010-4000-8000-000000000002');
set local role authenticated;
set local request.jwt.claims='{"sub":"eeeeeeee-0010-4000-8000-000000000002","role":"authenticated","is_anonymous":true}';
insert into storage.objects(bucket_id,name) values('trip-avatars','dddddddd-0010-4000-8000-000000000001/ffffffff-0010-4000-8000-000000000002/aaaaaaaa-0010-4000-8000-000000000001.jpg');
set local request.jwt.claims='{"sub":"eeeeeeee-0010-4000-8000-000000000001","role":"authenticated","is_anonymous":true}';
do $$ declare n integer; begin
 if not exists(select 1 from storage.objects where bucket_id='trip-avatars' and name='dddddddd-0010-4000-8000-000000000001/ffffffff-0010-4000-8000-000000000002/aaaaaaaa-0010-4000-8000-000000000001.jpg') then raise exception 'FAIL lectura de integrante'; end if;
 delete from storage.objects where bucket_id='trip-avatars' and name='dddddddd-0010-4000-8000-000000000001/ffffffff-0010-4000-8000-000000000002/aaaaaaaa-0010-4000-8000-000000000001.jpg';
 get diagnostics n=row_count; if n<>0 then raise exception 'FAIL owner borro foto ajena'; end if;
 begin insert into storage.objects(bucket_id,name) values('trip-avatars','dddddddd-0010-4000-8000-000000000001/ffffffff-0010-4000-8000-000000000002/aaaaaaaa-0010-4000-8000-000000000002.jpg');raise exception 'FAIL carga en carpeta ajena';exception when insufficient_privilege then null;end;
 if public.can_access_trip_avatar('../fuera.jpg',false) or public.can_access_trip_avatar('dddddddd-0010-4000-8000-000000000099/ffffffff-0010-4000-8000-000000000002/aaaaaaaa-0010-4000-8000-000000000001.jpg',false) then raise exception 'FAIL ruta invalida o viaje ajeno';end if;
end $$;
-- Otro dispositivo, mismo perfil estable: conserva permiso para cambiar su foto.
set local request.jwt.claims='{"sub":"eeeeeeee-0010-4000-8000-000000000003","role":"authenticated","is_anonymous":true}';
do $$ declare n integer; begin
 delete from storage.objects where bucket_id='trip-avatars' and name='dddddddd-0010-4000-8000-000000000001/ffffffff-0010-4000-8000-000000000002/aaaaaaaa-0010-4000-8000-000000000001.jpg';get diagnostics n=row_count;if n<>1 then raise exception 'FAIL perfil recuperado no pudo borrar';end if;
end $$;
reset role;
set local role anon;
do $$ begin
 begin perform public.can_access_trip_avatar('dddddddd-0010-4000-8000-000000000001/ffffffff-0010-4000-8000-000000000002/aaaaaaaa-0010-4000-8000-000000000001.jpg',false);raise exception 'FAIL acceso sin sesion';exception when insufficient_privilege then null;end;
end $$;
reset role;
rollback;
