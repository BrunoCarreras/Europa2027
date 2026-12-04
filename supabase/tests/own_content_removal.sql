-- SOLO desarrollo, con migraciones 001-006 aplicadas. Todo termina en rollback.
begin;
insert into auth.users(id,is_anonymous) values('eeeeeeee-0006-4000-8000-000000000001',true),('eeeeeeee-0006-4000-8000-000000000002',true);
insert into public.trips(id,name,start_date,end_date) values('dddddddd-0006-4000-8000-000000000001','Prueba borrado propio','2027-01-02','2027-01-17');
insert into public.trip_members(trip_id,user_id,name,role) values
('dddddddd-0006-4000-8000-000000000001','ffffffff-0006-4000-8000-000000000001','Organizador prueba','owner'),
('dddddddd-0006-4000-8000-000000000001','ffffffff-0006-4000-8000-000000000002','Autor prueba','member');
insert into europa_private.device_bindings(trip_id,auth_user_id,member_user_id) values
('dddddddd-0006-4000-8000-000000000001','eeeeeeee-0006-4000-8000-000000000001','ffffffff-0006-4000-8000-000000000001'),
('dddddddd-0006-4000-8000-000000000001','eeeeeeee-0006-4000-8000-000000000002','ffffffff-0006-4000-8000-000000000002');
insert into public.places(id,trip_id,city_id,name,origin,created_by) values
('bbbbbbbb-0006-4000-8000-000000000001','dddddddd-0006-4000-8000-000000000001','madrid','bernabeu mal escrito','manual','ffffffff-0006-4000-8000-000000000002'),
('bbbbbbbb-0006-4000-8000-000000000002','dddddddd-0006-4000-8000-000000000001','madrid','Lugar precargado','catalog',null);
insert into public.activities(id,trip_id,place_id,city_id,title,created_by) values('cccccccc-0006-4000-8000-000000000001','dddddddd-0006-4000-8000-000000000001','bbbbbbbb-0006-4000-8000-000000000001','madrid','Propuesta del otro','ffffffff-0006-4000-8000-000000000002');
insert into public.comments(id,trip_id,activity_id,user_id,body) values
('aaaaaaaa-0006-4000-8000-000000000001','dddddddd-0006-4000-8000-000000000001','cccccccc-0006-4000-8000-000000000001','ffffffff-0006-4000-8000-000000000001','Comentario que se conserva'),
('aaaaaaaa-0006-4000-8000-000000000002','dddddddd-0006-4000-8000-000000000001','cccccccc-0006-4000-8000-000000000001','ffffffff-0006-4000-8000-000000000002','Otro comentario');
insert into public.expenses(trip_id,user_id,activity_id,amount_eur,description) values('dddddddd-0006-4000-8000-000000000001','ffffffff-0006-4000-8000-000000000001','cccccccc-0006-4000-8000-000000000001',20,'Pago que se conserva');

set local role authenticated;
set local request.jwt.claims='{"sub":"eeeeeeee-0006-4000-8000-000000000001","role":"authenticated","is_anonymous":true}';
do $$ begin
 if not public.is_owner('dddddddd-0006-4000-8000-000000000001') then raise exception 'Fixture incorrecto'; end if;
 begin
  perform public.set_own_content_deleted('place','bbbbbbbb-0006-4000-8000-000000000001',true);
  raise exception 'FAIL: owner elimino lugar ajeno';
 exception when insufficient_privilege then null; end;
 begin
  perform public.set_own_content_deleted('activity','cccccccc-0006-4000-8000-000000000001',true);
  raise exception 'FAIL: owner elimino propuesta ajena';
 exception when insufficient_privilege then null; end;
 begin
  perform public.set_own_content_deleted('comment','aaaaaaaa-0006-4000-8000-000000000002',true);
  raise exception 'FAIL: owner elimino comentario ajeno';
 exception when insufficient_privilege then null; end;
 begin
  update public.activities set deleted_at=now() where id='cccccccc-0006-4000-8000-000000000001';
  raise exception 'FAIL: API directa permite cambiar deleted_at';
 exception when insufficient_privilege then null; end;
 perform public.set_own_content_deleted('comment','aaaaaaaa-0006-4000-8000-000000000001',true);
 if not exists(select 1 from public.comments where id='aaaaaaaa-0006-4000-8000-000000000001' and deleted_at is not null) then raise exception 'FAIL: comentario propio no retirado'; end if;
 perform public.set_own_content_deleted('comment','aaaaaaaa-0006-4000-8000-000000000001',false);
 raise notice 'PASS: ni el owner puede eliminar contenido ajeno; comentario propio eliminable';
end $$;

set local request.jwt.claims='{"sub":"eeeeeeee-0006-4000-8000-000000000002","role":"authenticated","is_anonymous":true}';
do $$ begin
 begin
  perform public.set_own_content_deleted('place','bbbbbbbb-0006-4000-8000-000000000002',true);
  raise exception 'FAIL: retiro lugar de catalogo';
 exception when insufficient_privilege then null; end;
 perform public.set_own_content_deleted('place','bbbbbbbb-0006-4000-8000-000000000001',true);
 if not exists(select 1 from public.activities where id='cccccccc-0006-4000-8000-000000000001' and deleted_at is null) then raise exception 'FAIL: eliminar lugar altero propuesta'; end if;
 perform public.set_own_content_deleted('activity','cccccccc-0006-4000-8000-000000000001',true);
 if not exists(select 1 from public.activities where id='cccccccc-0006-4000-8000-000000000001' and deleted_at is not null) then raise exception 'FAIL: propuesta propia no retirada'; end if;
 if (select count(*) from public.comments where activity_id='cccccccc-0006-4000-8000-000000000001' and deleted_at is null)<>2 then raise exception 'FAIL: comentarios afectados'; end if;
 if not exists(select 1 from public.expenses where activity_id='cccccccc-0006-4000-8000-000000000001' and amount_eur=20) then raise exception 'FAIL: pago eliminado'; end if;
 insert into public.activities(id,trip_id,place_id,city_id,title) values('cccccccc-0006-4000-8000-000000000002','dddddddd-0006-4000-8000-000000000001','bbbbbbbb-0006-4000-8000-000000000001','madrid','Nueva propuesta');
 begin
  perform public.set_own_content_deleted('activity','cccccccc-0006-4000-8000-000000000001',false);
  raise exception 'FAIL: restauro dos propuestas activas del mismo lugar';
 exception when unique_violation then null; end;
 perform public.set_own_content_deleted('activity','cccccccc-0006-4000-8000-000000000002',true);
 perform public.set_own_content_deleted('activity','cccccccc-0006-4000-8000-000000000001',false);
 perform public.set_own_content_deleted('place','bbbbbbbb-0006-4000-8000-000000000001',false);
 if not exists(select 1 from public.activities where id='cccccccc-0006-4000-8000-000000000001' and deleted_at is null) then raise exception 'FAIL: no pudo deshacer'; end if;
 begin
  delete from public.activities where id='cccccccc-0006-4000-8000-000000000001';
  raise exception 'FAIL: DELETE fisico accesible';
 exception when insufficient_privilege then null; end;
 raise notice 'PASS: borrado propio, deshacer, re-proponer y conservacion de pagos/comentarios';
end $$;
reset role;
set local role anon;
do $$ begin
 begin
  perform public.set_own_content_deleted('activity','cccccccc-0006-4000-8000-000000000001',true);
  raise exception 'FAIL: anon sin sesion puede eliminar';
 exception when insufficient_privilege then null; end;
 raise notice 'PASS: RPC no accesible sin sesion';
end $$;
reset role;
rollback;
