-- Acceso sin email. Aplicar despues de 001-004; conserva todos los datos.
begin;
create schema if not exists europa_private;
revoke all on schema europa_private from public,anon,authenticated;

-- Usar pgcrypto donde este realmente instalado, sin depender del search_path.
do $migration$
declare crypto_schema text;
begin
 select n.nspname into crypto_schema from pg_extension e join pg_namespace n on n.oid=e.extnamespace where e.extname='pgcrypto';
 if crypto_schema is null then raise exception 'Falta pgcrypto: aplicar primero 001'; end if;
 execute format('create function europa_private.random_hex(n integer) returns text language sql volatile set search_path='''' as %L',format('select pg_catalog.encode(%I.gen_random_bytes(n),''hex'')',crypto_schema));
 execute format('create function europa_private.token_hash(value text) returns text language sql immutable set search_path='''' as %L',format('select pg_catalog.encode(%I.digest(value,''sha256''),''hex'')',crypto_schema));
 execute format('create function europa_private.password_hash(value text) returns text language sql volatile set search_path='''' as %L',format('select %I.crypt(value,%I.gen_salt(''bf'',10))',crypto_schema,crypto_schema));
 execute format('create function europa_private.password_matches(value text,hash text) returns boolean language sql immutable set search_path='''' as %L',format('select %I.crypt(value,hash)=hash',crypto_schema));
end $migration$;

create table europa_private.device_bindings (
 trip_id uuid not null,
 auth_user_id uuid not null references auth.users on delete cascade,
 member_user_id uuid not null,
 created_at timestamptz not null default now(),
 primary key(trip_id,auth_user_id),
 foreign key(trip_id,member_user_id) references public.trip_members(trip_id,user_id) on delete cascade
);
insert into europa_private.device_bindings(trip_id,auth_user_id,member_user_id)
select trip_id,user_id,user_id from public.trip_members;

-- El perfil se vuelve estable e independiente del usuario Auth del primer celular.
-- Los ids existentes se mantienen. No se reasignan propuestas ni gastos.
do $migration$
declare c record;
begin
 for c in select conrelid::regclass as tbl,conname from pg_constraint
 where contype='f' and confrelid='auth.users'::regclass
 and conrelid in ('public.trip_members'::regclass,'public.activities'::regclass,'public.places'::regclass,'public.movements'::regclass)
 loop execute format('alter table %s drop constraint %I',c.tbl,c.conname); end loop;
end $migration$;
alter table public.activities add constraint activities_creator_member foreign key(trip_id,created_by) references public.trip_members(trip_id,user_id);
alter table public.places add constraint places_creator_member foreign key(trip_id,created_by) references public.trip_members(trip_id,user_id);
alter table public.movements add constraint movements_actor_member foreign key(trip_id,actor_id) references public.trip_members(trip_id,user_id);

create table europa_private.invitations (
 id uuid primary key default gen_random_uuid(),
 trip_id uuid not null references public.trips on delete cascade,
 token_hash text not null unique,
 kind text not null check(kind in ('owner','member')),
 created_at timestamptz not null default now(),
 expires_at timestamptz not null,
 revoked_at timestamptz
);
create index invitations_trip on europa_private.invitations(trip_id);
create table europa_private.recovery_codes (
 trip_id uuid not null,
 member_user_id uuid not null,
 selector text not null unique check(selector ~ '^[0-9a-f]{8}$'),
 secret_hash text not null,
 updated_at timestamptz not null default now(),
 primary key(trip_id,member_user_id),
 foreign key(trip_id,member_user_id) references public.trip_members(trip_id,user_id) on delete cascade
);
create table europa_private.rate_limits (
 key text primary key,
 started_at timestamptz not null default clock_timestamp(),
 hits integer not null default 1
);
create index rate_limits_time on europa_private.rate_limits(started_at);
alter table europa_private.device_bindings enable row level security;
alter table europa_private.invitations enable row level security;
alter table europa_private.recovery_codes enable row level security;
alter table europa_private.rate_limits enable row level security;
revoke all on all tables in schema europa_private from public,anon,authenticated;

create function public.current_member_user_id(t uuid) returns uuid
language sql stable security definer set search_path='' as $$
 select member_user_id from europa_private.device_bindings where trip_id=t and auth_user_id=auth.uid()
$$;
create or replace function public.is_member(t uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select public.current_member_user_id(t) is not null
$$;
create or replace function public.is_owner(t uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.trip_members where trip_id=t and user_id=public.current_member_user_id(t) and role='owner')
$$;

-- Los fallos de acceso DEVUELVEN JSON (no RAISE), para no revertir los contadores.
create function europa_private.take_attempt(k text,max_hits integer,period interval) returns boolean
language plpgsql volatile set search_path='' as $$
declare n integer; ts timestamptz:=clock_timestamp();
begin
 insert into europa_private.rate_limits(key,started_at,hits) values(k,ts,1)
 on conflict(key) do update set
 hits=case when europa_private.rate_limits.started_at<=ts-period then 1 else europa_private.rate_limits.hits+1 end,
 started_at=case when europa_private.rate_limits.started_at<=ts-period then ts else europa_private.rate_limits.started_at end
 returning hits into n;
 return n<=max_hits;
end $$;

create function europa_private.issue_recovery(t uuid,m uuid) returns text
language plpgsql volatile set search_path='' as $$
declare s text; secret text:=europa_private.random_hex(16);
begin
 select selector into s from europa_private.recovery_codes where trip_id=t and member_user_id=m for update;
 if found then
  update europa_private.recovery_codes set secret_hash=europa_private.password_hash(secret),updated_at=now() where trip_id=t and member_user_id=m;
 else
  loop
   s:=europa_private.random_hex(4);
   begin
    insert into europa_private.recovery_codes(trip_id,member_user_id,selector,secret_hash) values(t,m,s,europa_private.password_hash(secret));
    exit;
   exception when unique_violation then
    -- El perfil puede haber recibido un codigo en una solicitud concurrente.
    select selector into s from europa_private.recovery_codes where trip_id=t and member_user_id=m for update;
    if found then
     update europa_private.recovery_codes set secret_hash=europa_private.password_hash(secret),updated_at=now() where trip_id=t and member_user_id=m;
     exit;
    end if;
   end;
  end loop;
 end if;
 return s||'-'||substr(secret,1,8)||'-'||substr(secret,9,8)||'-'||substr(secret,17,8)||'-'||substr(secret,25,8);
end $$;

create function public.join_trip_with_invitation(p_token text,p_name text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare inv europa_private.invitations%rowtype; uid uuid:=auth.uid(); m uuid; display_name text:=trim(p_name); code text; permitted boolean;
begin
 if uid is null or not coalesce((auth.jwt()->>'is_anonymous')::boolean,false) then return jsonb_build_object('ok',false,'error','Necesitás una sesión anónima para ingresar.'); end if;
 permitted:=europa_private.take_attempt('join-global',120,interval '15 minutes');
 if not europa_private.take_attempt('join-user:'||uid,10,interval '15 minutes') or not permitted then return jsonb_build_object('ok',false,'error','Demasiados intentos. Esperá 15 minutos.'); end if;
 delete from europa_private.rate_limits where started_at<now()-interval '1 day';
 if p_token is null or p_token !~ '^[0-9a-f]{64}$' then return jsonb_build_object('ok',false,'error','La invitación no es válida o venció.'); end if;
 select * into inv from europa_private.invitations where token_hash=europa_private.token_hash(p_token);
 if not found then return jsonb_build_object('ok',false,'error','La invitación no es válida o venció.'); end if;
 -- Orden de bloqueos constante: dispositivo, viaje, invitacion.
 perform 1 from auth.users where id=uid for update;
 perform 1 from public.trips where id=inv.trip_id for update;
 select * into inv from europa_private.invitations where id=inv.id for update;
 if inv.revoked_at is not null or inv.expires_at<=now() then return jsonb_build_object('ok',false,'error','La invitación no es válida o venció.'); end if;
 m:=public.current_member_user_id(inv.trip_id);
 if m is not null then return jsonb_build_object('ok',true,'trip_id',inv.trip_id,'member_id',m); end if;
 if display_name is null or length(display_name) not between 1 and 80 then return jsonb_build_object('ok',false,'error','Escribí un nombre de entre 1 y 80 caracteres.'); end if;
 if exists(select 1 from public.trip_members where trip_id=inv.trip_id and lower(trim(name))=lower(display_name)) then return jsonb_build_object('ok',false,'error','Ese nombre ya está en el viaje. Si es tu perfil, usá tu código de recuperación.'); end if;
 if (select count(*) from public.trip_members where trip_id=inv.trip_id)>=6 then return jsonb_build_object('ok',false,'error','El viaje ya tiene seis integrantes.'); end if;
 if inv.kind='owner' and exists(select 1 from public.trip_members where trip_id=inv.trip_id and role='owner') then return jsonb_build_object('ok',false,'error','El acceso de organizador ya fue utilizado.'); end if;
 m:=gen_random_uuid();
 insert into public.trip_members(trip_id,user_id,name,role) values(inv.trip_id,m,display_name,case when inv.kind='owner' then 'owner' else 'member' end);
 insert into europa_private.device_bindings(trip_id,auth_user_id,member_user_id) values(inv.trip_id,uid,m);
 code:=europa_private.issue_recovery(inv.trip_id,m);
 if inv.kind='owner' then update europa_private.invitations set revoked_at=now() where id=inv.id; end if;
 insert into public.movements(trip_id,actor_id,action,entity_name) values(inv.trip_id,m,'se sumó al viaje',display_name);
 return jsonb_build_object('ok',true,'trip_id',inv.trip_id,'member_id',m,'recovery_code',code);
end $$;

create function public.recover_trip_profile(p_code text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); clean text:=lower(regexp_replace(coalesce(p_code,''),'[-[:space:]]','','g')); r europa_private.recovery_codes%rowtype; bound uuid; new_code text; permitted boolean;
begin
 if uid is null or not coalesce((auth.jwt()->>'is_anonymous')::boolean,false) then return jsonb_build_object('ok',false,'error','Necesitás una sesión anónima para recuperar el perfil.'); end if;
 permitted:=europa_private.take_attempt('recover-global',60,interval '15 minutes');
 if not europa_private.take_attempt('recover-user:'||uid,10,interval '15 minutes') or not permitted then return jsonb_build_object('ok',false,'error','Demasiados intentos. Esperá 15 minutos.'); end if;
 delete from europa_private.rate_limits where started_at<now()-interval '1 day';
 if length(clean)<>40 or clean !~ '^[0-9a-f]{40}$' then return jsonb_build_object('ok',false,'error','Código inválido o no disponible.'); end if;
 -- El selector limita intentos aunque se creen sesiones anonimas nuevas.
 if not europa_private.take_attempt('recover-code:'||substr(clean,1,8),5,interval '15 minutes') then return jsonb_build_object('ok',false,'error','Demasiados intentos. Esperá 15 minutos.'); end if;
 perform 1 from auth.users where id=uid for update;
 select * into r from europa_private.recovery_codes where selector=substr(clean,1,8) for update;
 if not found then return jsonb_build_object('ok',false,'error','Código inválido o no disponible.'); end if;
 if not europa_private.password_matches(substr(clean,9),r.secret_hash) then return jsonb_build_object('ok',false,'error','Código inválido o no disponible.'); end if;
 bound:=public.current_member_user_id(r.trip_id);
 if bound is not null and bound<>r.member_user_id then return jsonb_build_object('ok',false,'error','Este dispositivo ya está asociado a otro perfil del viaje.'); end if;
 insert into europa_private.device_bindings(trip_id,auth_user_id,member_user_id) values(r.trip_id,uid,r.member_user_id) on conflict(trip_id,auth_user_id) do nothing;
 new_code:=europa_private.issue_recovery(r.trip_id,r.member_user_id);
 insert into public.movements(trip_id,actor_id,action,entity_name) values(r.trip_id,r.member_user_id,'recuperó su perfil','un nuevo dispositivo');
 return jsonb_build_object('ok',true,'trip_id',r.trip_id,'member_id',r.member_user_id,'recovery_code',new_code);
end $$;

create function public.renew_my_recovery_code(p_trip_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare m uuid:=public.current_member_user_id(p_trip_id);
begin
 if m is null then return jsonb_build_object('ok',false,'error','No pertenecés al viaje.'); end if;
 if not europa_private.take_attempt('renew:'||m,5,interval '15 minutes') then return jsonb_build_object('ok',false,'error','Esperá 15 minutos antes de generar otro código.'); end if;
 return jsonb_build_object('ok',true,'recovery_code',europa_private.issue_recovery(p_trip_id,m),'trip_id',p_trip_id,'member_id',m);
end $$;

-- Solo el organizador genera o invalida los enlaces compartidos.
create function public.rotate_trip_invitation(p_trip_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare token text; invite_id uuid; expires timestamptz:=now()+interval '60 days';
begin
 perform 1 from public.trips where id=p_trip_id for update;
 if not public.is_owner(p_trip_id) then return jsonb_build_object('ok',false,'error','Solo el organizador puede generar invitaciones.'); end if;
 update europa_private.invitations set revoked_at=now() where trip_id=p_trip_id and revoked_at is null;
 token:=europa_private.random_hex(32);
 insert into europa_private.invitations(trip_id,token_hash,kind,expires_at) values(p_trip_id,europa_private.token_hash(token),'member',expires) returning id into invite_id;
 return jsonb_build_object('ok',true,'invitation_id',invite_id,'invitation_token',token,'expires_at',expires);
end $$;
create function public.revoke_trip_invitations(p_trip_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
begin
 perform 1 from public.trips where id=p_trip_id for update;
 if not public.is_owner(p_trip_id) then return jsonb_build_object('ok',false,'error','Solo el organizador puede invalidar invitaciones.'); end if;
 update europa_private.invitations set revoked_at=now() where trip_id=p_trip_id and revoked_at is null;
 return jsonb_build_object('ok',true);
end $$;
create function public.trip_invitation_status(p_trip_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare active integer;
begin
 if not public.is_owner(p_trip_id) then return jsonb_build_object('ok',false,'error','Solo el organizador puede consultar invitaciones.'); end if;
 select count(*) into active from europa_private.invitations where trip_id=p_trip_id and kind='member' and revoked_at is null and expires_at>now();
 return jsonb_build_object('ok',true,'active',active);
end $$;

-- Bootstrap administrativo, NO invocable mediante la Data API de clientes.
create function public.bootstrap_trip_owner(p_trip_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare token text;
begin
 perform 1 from public.trips where id=p_trip_id for update;
 if not found then raise exception 'El viaje no existe'; end if;
 if exists(select 1 from public.trip_members where trip_id=p_trip_id and role='owner') then raise exception 'El viaje ya tiene organizador'; end if;
 update europa_private.invitations set revoked_at=now() where trip_id=p_trip_id and revoked_at is null;
 token:=europa_private.random_hex(32);
 insert into europa_private.invitations(trip_id,token_hash,kind,expires_at) values(p_trip_id,europa_private.token_hash(token),'owner',now()+interval '1 day');
 return jsonb_build_object('owner_token',token,'expires_in','24 horas');
end $$;

-- Sustituir el alta por correo; conservar la tabla antigua sin exponerla.
drop trigger if exists accept_invites on auth.users;
revoke all on public.invites from anon,authenticated;

-- La identidad de autor proviene del dispositivo validado, nunca del nombre.
alter table public.activities alter column created_by drop default;
alter table public.places alter column created_by drop default;
alter table public.comments alter column user_id drop default;
alter table public.expenses alter column user_id drop default;
create function public.stamp_member_identity() returns trigger language plpgsql set search_path='' as $$
declare m uuid;
begin
 if auth.uid() is null then return new; end if;
 m:=public.current_member_user_id(new.trip_id);
 if m is null then raise exception 'No pertenecés al viaje'; end if;
 if tg_table_name in ('activities','places') then
  if new.created_by is not null and new.created_by<>m then raise exception 'No podés usar otro perfil'; end if;
  new.created_by:=m;
 else
  if new.user_id is not null and new.user_id<>m then raise exception 'No podés usar otro perfil'; end if;
  new.user_id:=m;
 end if;
 return new;
end $$;
create trigger stamp_activity before insert on public.activities for each row execute function public.stamp_member_identity();
create trigger stamp_place before insert on public.places for each row execute function public.stamp_member_identity();
create trigger stamp_comment before insert on public.comments for each row execute function public.stamp_member_identity();
create trigger stamp_expense before insert on public.expenses for each row execute function public.stamp_member_identity();

create or replace function public.track_changes() returns trigger language plpgsql security definer set search_path='' as $$
declare label text; verb text;
begin
 if tg_table_name='activities' then label:=new.title; verb:=case when tg_op='INSERT' then 'propuso' else 'actualizó la actividad' end;
 elsif tg_table_name='places' then label:=new.name; verb:=case when tg_op='INSERT' then 'agregó un lugar' else 'editó un lugar' end;
 elsif tg_table_name='participations' then select title into label from public.activities where id=new.activity_id; verb:='respondió «'||new.status||'» a';
 elsif tg_table_name='comments' then select title into label from public.activities where id=new.activity_id; verb:='comentó en';
 else label:=new.title; verb:='actualizó un transporte o alojamiento'; end if;
 insert into public.movements(trip_id,actor_id,action,entity_name) values(new.trip_id,public.current_member_user_id(new.trip_id),verb,label);
 return new;
end $$;

alter policy read_cities on public.cities using(exists(select 1 from public.trip_members where public.is_member(trip_id)));
alter policy edit_self on public.trip_members using(user_id=public.current_member_user_id(trip_id)) with check(user_id=public.current_member_user_id(trip_id));
alter policy insert_places on public.places with check(public.is_member(trip_id) and created_by=public.current_member_user_id(trip_id) and origin='manual');
alter policy insert_activities on public.activities with check(public.is_member(trip_id) and created_by=public.current_member_user_id(trip_id));
alter policy insert_response on public.participations with check(public.is_member(trip_id) and user_id=public.current_member_user_id(trip_id));
alter policy edit_response on public.participations using(public.is_member(trip_id) and user_id=public.current_member_user_id(trip_id)) with check(public.is_member(trip_id) and user_id=public.current_member_user_id(trip_id));
alter policy insert_comments on public.comments with check(public.is_member(trip_id) and user_id=public.current_member_user_id(trip_id));
alter policy insert_expenses on public.expenses with check(public.is_member(trip_id) and user_id=public.current_member_user_id(trip_id));
alter policy delete_expenses on public.expenses using(public.is_member(trip_id) and user_id=public.current_member_user_id(trip_id));

-- GRANTS EXPLICITOS: no dependen de los valores predeterminados del proyecto.
revoke all on all functions in schema europa_private from public,anon,authenticated;
revoke all on function public.current_member_user_id(uuid),public.join_trip_with_invitation(text,text),public.recover_trip_profile(text),public.renew_my_recovery_code(uuid),public.rotate_trip_invitation(uuid),public.revoke_trip_invitations(uuid),public.trip_invitation_status(uuid),public.bootstrap_trip_owner(uuid),public.stamp_member_identity() from public,anon,authenticated;
grant execute on function public.current_member_user_id(uuid),public.join_trip_with_invitation(text,text),public.recover_trip_profile(text),public.renew_my_recovery_code(uuid),public.rotate_trip_invitation(uuid),public.revoke_trip_invitations(uuid),public.trip_invitation_status(uuid) to authenticated;
grant execute on function public.bootstrap_trip_owner(uuid) to postgres;
notify pgrst,'reload schema';
commit;
