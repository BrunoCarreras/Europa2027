-- Solo base de pruebas con migraciones 001-012. No ejecutado desde este entorno.
begin;
insert into auth.users(id,is_anonymous) values('eeeeeeee-0012-4000-8000-000000000001',true);
insert into public.trips(id,name,start_date,end_date) values('dddddddd-0012-4000-8000-000000000001','Prueba fechas','2027-01-01','2027-01-17');
insert into public.trip_cities(trip_id,city_id,start_date,end_date) values('dddddddd-0012-4000-8000-000000000001','madrid','2027-01-01','2027-01-04');
insert into public.trip_members(trip_id,user_id,name,role) values('dddddddd-0012-4000-8000-000000000001','ffffffff-0012-4000-8000-000000000001','Autor','member');
insert into europa_private.device_bindings(trip_id,auth_user_id,member_user_id) values('dddddddd-0012-4000-8000-000000000001','eeeeeeee-0012-4000-8000-000000000001','ffffffff-0012-4000-8000-000000000001');
set local role authenticated;
set local request.jwt.claims='{"sub":"eeeeeeee-0012-4000-8000-000000000001","role":"authenticated"}';
insert into public.activities(id,trip_id,city_id,title,planned_date,status) values('bbbbbbbb-0012-4000-8000-000000000001','dddddddd-0012-4000-8000-000000000001','madrid','Sin hora','2027-01-01','Confirmada');
update public.activities set planned_date='2027-01-03',starts_at='2027-01-03T09:00Z' where id='bbbbbbbb-0012-4000-8000-000000000001';
do $$ declare rejected boolean; begin
 rejected:=false;
 begin update public.activities set planned_date='2027-01-04',starts_at=null where id='bbbbbbbb-0012-4000-8000-000000000001'; exception when raise_exception then rejected:=true; end;
 if not rejected then raise exception 'FAIL: aceptó el día de salida'; end if;
 rejected:=false;
 begin update public.activities set starts_at='2027-01-02T09:00Z' where id='bbbbbbbb-0012-4000-8000-000000000001'; exception when raise_exception then rejected:=true; end;
 if not rejected then raise exception 'FAIL: aceptó otra fecha local'; end if;
 rejected:=false;
 begin insert into public.activities(trip_id,city_id,title) values('dddddddd-0012-4000-8000-000000000001','madrid','Sin día'); exception when raise_exception then rejected:=true; end;
 if not rejected then raise exception 'FAIL: aceptó una propuesta nueva sin día'; end if;
 perform public.set_own_content_deleted('activity','bbbbbbbb-0012-4000-8000-000000000001',true);
end $$;
reset role;
rollback;
