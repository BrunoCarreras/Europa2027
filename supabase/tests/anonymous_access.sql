-- SOLO proyecto de desarrollo, despues del instalador actualizado.
-- Identidades anonimas simuladas desde SQL Editor; todo termina en ROLLBACK.
begin;
insert into auth.users(id,is_anonymous,aud,role)
select ('eeeeeeee-0000-4000-8000-'||lpad(n::text,12,'0'))::uuid,true,'authenticated','authenticated' from generate_series(1,9) n;
insert into public.trips(id,name,start_date,end_date) values('dddddddd-0000-4000-8000-000000000001','Prueba invitacion','2027-01-02','2027-01-17');
create temp table access_test_context(key text primary key,value jsonb);
grant select,insert,update on access_test_context to authenticated;
insert into access_test_context values('owner_invite',public.bootstrap_trip_owner('dddddddd-0000-4000-8000-000000000001'));

set local role authenticated;
set local request.jwt.claims='{"sub":"eeeeeeee-0000-4000-8000-000000000001","role":"authenticated","is_anonymous":true}';
do $$ declare r jsonb; begin
 r:=public.join_trip_with_invitation((select value->>'owner_token' from access_test_context where key='owner_invite'),'Bruno prueba');
 if not (r->>'ok')::boolean or r->>'recovery_code' is null then raise exception 'FAIL: primer acceso'; end if;
 insert into access_test_context values('owner_join',r);
 if not public.is_owner('dddddddd-0000-4000-8000-000000000001') then raise exception 'FAIL: bootstrap owner'; end if;
 insert into access_test_context values('friend_invite',public.rotate_trip_invitation('dddddddd-0000-4000-8000-000000000001'));
 insert into public.activities(id,trip_id,city_id,title) values('cccccccc-0000-4000-8000-000000000001','dddddddd-0000-4000-8000-000000000001','madrid','Plan conservado');
 insert into public.comments(trip_id,activity_id,body) values('dddddddd-0000-4000-8000-000000000001','cccccccc-0000-4000-8000-000000000001','Comentario conservado');
 insert into public.expenses(trip_id,amount_eur,description) values('dddddddd-0000-4000-8000-000000000001',12,'Gasto conservado');
 raise notice 'PASS: alta sin email y autor asignado del lado servidor';
end $$;

set local request.jwt.claims='{"sub":"eeeeeeee-0000-4000-8000-000000000009","role":"authenticated","is_anonymous":true}';
do $$ declare r jsonb; begin
 if exists(select 1 from public.trips) or exists(select 1 from public.activities) then raise exception 'FAIL: anonimo sin membresia ve datos'; end if;
 r:=public.join_trip_with_invitation(repeat('0',64),'Intruso');
 if (r->>'ok')::boolean then raise exception 'FAIL: acepto token invalido'; end if;
 r:=public.join_trip_with_invitation((select value->>'invitation_token' from access_test_context where key='friend_invite'),'Bruno prueba');
 if (r->>'ok')::boolean or public.is_member('dddddddd-0000-4000-8000-000000000001') then raise exception 'FAIL: acceso por nombre ajeno'; end if;
 r:=public.rotate_trip_invitation('dddddddd-0000-4000-8000-000000000001');
 if (r->>'ok')::boolean then raise exception 'FAIL: intruso genero enlace'; end if;
 begin
  perform 1 from europa_private.recovery_codes;
  raise exception 'FAIL: hashes expuestos';
 exception when insufficient_privilege then null; end;
 begin
  perform public.bootstrap_trip_owner('dddddddd-0000-4000-8000-000000000001');
  raise exception 'FAIL: bootstrap disponible por API';
 exception when insufficient_privilege then null; end;
 begin
  insert into public.trip_members(trip_id,user_id,name) values('dddddddd-0000-4000-8000-000000000001',auth.uid(),'Intruso');
  raise exception 'FAIL: alta directa evita invitacion';
 exception when insufficient_privilege then null; end;
 raise notice 'PASS: token obligatorio, nombre no autentica y secretos privados';
end $$;

do $$ declare n integer; r jsonb; begin
 for n in 2..6 loop
  perform set_config('request.jwt.claims',jsonb_build_object('sub','eeeeeeee-0000-4000-8000-'||lpad(n::text,12,'0'),'role','authenticated','is_anonymous',true)::text,true);
  r:=public.join_trip_with_invitation((select value->>'invitation_token' from access_test_context where key='friend_invite'),'Viajero prueba '||n);
  if not (r->>'ok')::boolean then raise exception 'FAIL: alta de viajero %: %',n,r; end if;
 end loop;
 perform set_config('request.jwt.claims','{"sub":"eeeeeeee-0000-4000-8000-000000000007","role":"authenticated","is_anonymous":true}',true);
 r:=public.join_trip_with_invitation((select value->>'invitation_token' from access_test_context where key='friend_invite'),'Viajero de mas');
 if (r->>'ok')::boolean then raise exception 'FAIL: supero seis plazas'; end if;
 raise notice 'PASS: seis integrantes, septimo rechazado';
end $$;

set local request.jwt.claims='{"sub":"eeeeeeee-0000-4000-8000-000000000008","role":"authenticated","is_anonymous":true}';
do $$ declare r jsonb; original_member uuid; begin
 original_member:=(select (value->>'member_id')::uuid from access_test_context where key='owner_join');
 r:=public.recover_trip_profile((select value->>'recovery_code' from access_test_context where key='owner_join'));
 if not (r->>'ok')::boolean or (r->>'member_id')::uuid<>original_member then raise exception 'FAIL: recuperacion no conserva perfil'; end if;
 insert into access_test_context values('recovered',r);
 if public.current_member_user_id('dddddddd-0000-4000-8000-000000000001')<>original_member then raise exception 'FAIL: dispositivo no vinculado'; end if;
 if not public.is_owner('dddddddd-0000-4000-8000-000000000001') then raise exception 'FAIL: rol perdido'; end if;
 if (select count(*) from public.trip_members)<>6 then raise exception 'FAIL: recuperacion ocupa otra plaza'; end if;
 if not exists(select 1 from public.activities where created_by=original_member and title='Plan conservado') then raise exception 'FAIL: propuestas perdidas'; end if;
 if not exists(select 1 from public.comments where user_id=original_member and body='Comentario conservado') then raise exception 'FAIL: comentarios perdidos'; end if;
 if not exists(select 1 from public.expenses where user_id=original_member and amount_eur=12) then raise exception 'FAIL: gastos perdidos'; end if;
 update public.participations set status='Confirmado' where activity_id='cccccccc-0000-4000-8000-000000000001' and user_id=original_member;
 if not exists(select 1 from public.participations where user_id=original_member and status='Confirmado') then raise exception 'FAIL: escritura recuperada bloqueada'; end if;
 r:=public.recover_trip_profile((select value->>'recovery_code' from access_test_context where key='owner_join'));
 if (r->>'ok')::boolean then raise exception 'FAIL: codigo anterior no fue invalidado'; end if;
 raise notice 'PASS: otro dispositivo conserva identidad, rol, planes, comentarios y gastos';
end $$;

reset role;
-- Restablecer SOLO el contador de este codigo de prueba para aislar el escenario.
delete from europa_private.rate_limits where key='recover-code:'||(select left(value->>'recovery_code',8) from access_test_context where key='recovered');
set local role authenticated;
do $$ declare n integer; r jsonb; bad_code text; begin
 bad_code:=(select left(value->>'recovery_code',8) from access_test_context where key='recovered')||repeat('f',32);
 for n in 2..6 loop
  perform set_config('request.jwt.claims',jsonb_build_object('sub','eeeeeeee-0000-4000-8000-'||lpad(n::text,12,'0'),'role','authenticated','is_anonymous',true)::text,true);
  r:=public.recover_trip_profile(bad_code);
  if (r->>'ok')::boolean then raise exception 'FAIL: codigo incorrecto aceptado'; end if;
 end loop;
 perform set_config('request.jwt.claims','{"sub":"eeeeeeee-0000-4000-8000-000000000008","role":"authenticated","is_anonymous":true}',true);
 r:=public.recover_trip_profile((select value->>'recovery_code' from access_test_context where key='recovered'));
 if (r->>'ok')::boolean or r->>'error' not like '%15 minutos%' then raise exception 'FAIL: sesiones nuevas evitan rate limit'; end if;
 r:=public.revoke_trip_invitations('dddddddd-0000-4000-8000-000000000001');
 if not (r->>'ok')::boolean then raise exception 'FAIL: owner no pudo invalidar'; end if;
 perform set_config('request.jwt.claims','{"sub":"eeeeeeee-0000-4000-8000-000000000007","role":"authenticated","is_anonymous":true}',true);
 r:=public.join_trip_with_invitation((select value->>'invitation_token' from access_test_context where key='friend_invite'),'Otro nombre');
 if (r->>'ok')::boolean or r->>'error' not like '%invitación%' then raise exception 'FAIL: enlace revocado aceptado'; end if;
 raise notice 'PASS: rate limit persistente entre sesiones y revocacion de enlaces';
end $$;
reset role;
delete from auth.users where id='eeeeeeee-0000-4000-8000-000000000001';
set local role authenticated;
set local request.jwt.claims='{"sub":"eeeeeeee-0000-4000-8000-000000000008","role":"authenticated","is_anonymous":true}';
do $$ begin
 if not exists(select 1 from public.activities where title='Plan conservado') or not public.is_owner('dddddddd-0000-4000-8000-000000000001') then raise exception 'FAIL: perfil dependia del usuario Auth original'; end if;
 raise notice 'PASS: perfil estable aun si se elimina la identidad Auth del dispositivo original';
end $$;
reset role;
rollback;
