-- Desarrollo solamente, migraciones 001-009. No ejecutado desde este entorno.
begin;
insert into auth.users(id,is_anonymous) values('eeeeeeee-0009-4000-8000-000000000001',true),('eeeeeeee-0009-4000-8000-000000000002',true);
insert into public.trips(id,name,start_date,end_date) values('dddddddd-0009-4000-8000-000000000001','Prueba reservas','2027-01-02','2027-01-17');
insert into public.trip_members(trip_id,user_id,name,role) values
('dddddddd-0009-4000-8000-000000000001','ffffffff-0009-4000-8000-000000000001','Owner','owner'),
('dddddddd-0009-4000-8000-000000000001','ffffffff-0009-4000-8000-000000000002','Autor','member');
insert into europa_private.device_bindings(trip_id,auth_user_id,member_user_id) values
('dddddddd-0009-4000-8000-000000000001','eeeeeeee-0009-4000-8000-000000000001','ffffffff-0009-4000-8000-000000000001'),
('dddddddd-0009-4000-8000-000000000001','eeeeeeee-0009-4000-8000-000000000002','ffffffff-0009-4000-8000-000000000002');
set local role authenticated;
set local request.jwt.claims='{"sub":"eeeeeeee-0009-4000-8000-000000000002","role":"authenticated"}';
insert into public.logistics(id,trip_id,kind,title,city_id,starts_at) values('bbbbbbbb-0009-4000-8000-000000000001','dddddddd-0009-4000-8000-000000000001','Tren','Madrid Barcelona','madrid','2027-01-04T10:00Z');
set local request.jwt.claims='{"sub":"eeeeeeee-0009-4000-8000-000000000001","role":"authenticated"}';
do $$ begin
 begin perform public.set_own_content_deleted('logistics','bbbbbbbb-0009-4000-8000-000000000001',true);raise exception 'FAIL owner borro reserva ajena';exception when insufficient_privilege then null;end;
 begin update public.logistics set created_by='ffffffff-0009-4000-8000-000000000001' where id='bbbbbbbb-0009-4000-8000-000000000001';raise exception 'FAIL cambio autor';exception when insufficient_privilege then null;end;
 begin update public.logistics set deleted_at=now() where id='bbbbbbbb-0009-4000-8000-000000000001';raise exception 'FAIL borrado directo';exception when insufficient_privilege then null;end;
end $$;
set local request.jwt.claims='{"sub":"eeeeeeee-0009-4000-8000-000000000002","role":"authenticated"}';
do $$ begin
 perform public.set_own_content_deleted('logistics','bbbbbbbb-0009-4000-8000-000000000001',true);
 if not exists(select 1 from public.logistics where id='bbbbbbbb-0009-4000-8000-000000000001' and deleted_at is not null) then raise exception 'FAIL no eliminado';end if;
 perform public.set_own_content_deleted('logistics','bbbbbbbb-0009-4000-8000-000000000001',false);
 if not exists(select 1 from public.logistics where id='bbbbbbbb-0009-4000-8000-000000000001' and deleted_at is null) then raise exception 'FAIL no restaurado';end if;
end $$;
reset role;
rollback;
