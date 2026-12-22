-- SOLO desarrollo con 001-011. Todo termina en rollback. No ejecutado desde este entorno.
begin;
insert into auth.users(id,is_anonymous) values('eeeeeeee-0011-4000-8000-000000000001',true),('eeeeeeee-0011-4000-8000-000000000002',true),('eeeeeeee-0011-4000-8000-000000000003',true);
insert into public.trips(id,name,start_date,end_date) values('dddddddd-0011-4000-8000-000000000001','Gastos prueba','2027-01-01','2027-01-17'),('dddddddd-0011-4000-8000-000000000002','Otro viaje','2027-01-01','2027-01-17');
insert into public.trip_members(trip_id,user_id,name,role) select 'dddddddd-0011-4000-8000-000000000001',('ffffffff-0011-4000-8000-'||lpad(n::text,12,'0'))::uuid,'Persona '||n,case when n=2 then 'owner' else 'member' end from generate_series(1,6) n;
insert into public.trip_members(trip_id,user_id,name,role) values('dddddddd-0011-4000-8000-000000000002','ffffffff-0011-4000-8000-000000000009','Ajeno','owner');
insert into europa_private.device_bindings(trip_id,auth_user_id,member_user_id) values
('dddddddd-0011-4000-8000-000000000001','eeeeeeee-0011-4000-8000-000000000001','ffffffff-0011-4000-8000-000000000001'),
('dddddddd-0011-4000-8000-000000000001','eeeeeeee-0011-4000-8000-000000000002','ffffffff-0011-4000-8000-000000000002'),
('dddddddd-0011-4000-8000-000000000001','eeeeeeee-0011-4000-8000-000000000003','ffffffff-0011-4000-8000-000000000001');
set local role authenticated;
set local request.jwt.claims='{"sub":"eeeeeeee-0011-4000-8000-000000000001","role":"authenticated","is_anonymous":true}';
insert into public.expenses(id,trip_id,amount_eur,description) values('bbbbbbbb-0011-4000-8000-000000000001','dddddddd-0011-4000-8000-000000000001',120,'Cena');
do $$ begin
 if not exists(select 1 from public.expenses where id='bbbbbbbb-0011-4000-8000-000000000001' and cardinality(participant_ids)=6 and paid_by='ffffffff-0011-4000-8000-000000000001' and user_id=paid_by) then raise exception 'FAIL reparto por defecto y autor';end if;
 begin insert into public.expenses(trip_id,amount_eur,description,paid_by) values('dddddddd-0011-4000-8000-000000000001',10,'Ajeno','ffffffff-0011-4000-8000-000000000009');raise exception 'FAIL pagador ajeno';exception when insufficient_privilege then null;end;
 begin insert into public.expenses(trip_id,amount_eur,description,participant_ids) values('dddddddd-0011-4000-8000-000000000001',10,'Ajeno',array['ffffffff-0011-4000-8000-000000000009']::uuid[]);raise exception 'FAIL participante ajeno';exception when insufficient_privilege then null;end;
 begin insert into public.expenses(trip_id,amount_eur,description,participant_ids) values('dddddddd-0011-4000-8000-000000000001',10,'Duplicado',array['ffffffff-0011-4000-8000-000000000001','ffffffff-0011-4000-8000-000000000001']::uuid[]);raise exception 'FAIL duplicados aceptados' using errcode='XX000';exception when raise_exception then null;end;
 begin insert into public.expenses(trip_id,amount_eur,description) values('dddddddd-0011-4000-8000-000000000001',1.234,'Decimales');raise exception 'FAIL decimales extras' using errcode='XX000';exception when raise_exception then null;end;
end $$;
set local request.jwt.claims='{"sub":"eeeeeeee-0011-4000-8000-000000000002","role":"authenticated","is_anonymous":true}';
do $$ declare n integer;begin
 if not exists(select 1 from public.expenses where id='bbbbbbbb-0011-4000-8000-000000000001') then raise exception 'FAIL grupo no ve gasto';end if;
 update public.expenses set amount_eur=1 where id='bbbbbbbb-0011-4000-8000-000000000001';get diagnostics n=row_count;if n<>0 then raise exception 'FAIL owner cambio gasto ajeno';end if;
 delete from public.expenses where id='bbbbbbbb-0011-4000-8000-000000000001';get diagnostics n=row_count;if n<>0 then raise exception 'FAIL owner borro gasto ajeno';end if;
end $$;
set local request.jwt.claims='{"sub":"eeeeeeee-0011-4000-8000-000000000003","role":"authenticated","is_anonymous":true}';
update public.expenses set participant_ids=array['ffffffff-0011-4000-8000-000000000001','ffffffff-0011-4000-8000-000000000002','ffffffff-0011-4000-8000-000000000003','ffffffff-0011-4000-8000-000000000004']::uuid[] where id='bbbbbbbb-0011-4000-8000-000000000001';
do $$ begin if not exists(select 1 from public.expenses where id='bbbbbbbb-0011-4000-8000-000000000001' and cardinality(participant_ids)=4) then raise exception 'FAIL perfil recuperado no edita';end if;end $$;
reset role;
set local role anon;
do $$ begin
 begin perform 1 from public.expenses;raise exception 'FAIL lectura anonima';exception when insufficient_privilege then null;end;
end $$;
reset role;
rollback;
