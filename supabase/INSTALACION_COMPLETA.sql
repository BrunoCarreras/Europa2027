-- EUROPA 2027: SOLO PARA UN PROYECTO NUEVO SIN MIGRACIONES APLICADAS.
-- Una transaccion: estructura, catalogo, permisos y acceso anonimo por invitacion.
-- No contiene tokens ni codigos predecibles. No crea usuarios ni concede plazas.
begin;

-- ===== 001_initial.sql =====
-- Ejecutar una sola vez en un proyecto Supabase nuevo, desde SQL Editor.

create extension if not exists pgcrypto;
create table public.trips(id uuid primary key default gen_random_uuid(),name text not null,start_date date not null,end_date date not null,usd_per_eur numeric not null default 1 check(usd_per_eur>0),check(end_date>=start_date));
create table public.cities(id text primary key,name text not null,country text not null,timezone text not null);
create table public.trip_cities(trip_id uuid references public.trips on delete cascade,city_id text references public.cities,start_date date,end_date date,primary key(trip_id,city_id),check(end_date>=start_date));
create table public.invites(trip_id uuid references public.trips on delete cascade,email text not null check(email=lower(trim(email))),name text not null,role text not null default 'member' check(role in ('owner','member')),primary key(trip_id,email));
create table public.trip_members(trip_id uuid references public.trips on delete cascade,user_id uuid references auth.users on delete cascade,name text not null check(length(trim(name)) between 1 and 80),color text not null default '#244e46' check(color ~ '^#[0-9a-fA-F]{6}$'),avatar_url text,role text not null default 'member' check(role in ('owner','member')),primary key(trip_id,user_id));
create function public.is_member(t uuid) returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from public.trip_members where trip_id=t and user_id=auth.uid()) $$;
create function public.is_owner(t uuid) returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from public.trip_members where trip_id=t and user_id=auth.uid() and role='owner') $$;
create function public.member_limit() returns trigger language plpgsql security definer set search_path='' as $$ begin perform 1 from public.trips where id=new.trip_id for update; if (select count(*) from public.trip_members where trip_id=new.trip_id)>=6 then raise exception 'El viaje ya tiene seis integrantes'; end if; return new; end $$;
create trigger member_limit before insert on public.trip_members for each row execute function public.member_limit();
create function public.accept_invites() returns trigger language plpgsql security definer set search_path='' as $$ begin insert into public.trip_members(trip_id,user_id,name,role) select trip_id,new.id,name,role from public.invites where email=lower(new.email) on conflict do nothing; return new; end $$;
create trigger accept_invites after insert on auth.users for each row execute function public.accept_invites();
create table public.places(id uuid primary key default gen_random_uuid(),trip_id uuid not null references public.trips on delete cascade,city_id text not null references public.cities,name text not null check(length(trim(name)) between 1 and 180),category text not null default 'Otros',description text not null default '',address text,maps_url text,official_url text,photo_url text,photo_credit text,photo_license_url text,source_url text,verified_at date,price_eur numeric check(price_eur>=0),duration_minutes integer check(duration_minutes>0),latitude double precision check(latitude between -90 and 90),longitude double precision check(longitude between -180 and 180),notes text,origin text not null default 'manual' check(origin in ('manual','catalog')),created_by uuid default auth.uid() references auth.users,unique(id,trip_id));
create unique index places_catalog_name on public.places(trip_id,city_id,lower(name)) where origin='catalog';
create table public.activities(id uuid primary key default gen_random_uuid(),trip_id uuid not null references public.trips on delete cascade,place_id uuid,city_id text not null references public.cities,title text not null check(length(trim(title)) between 1 and 180),created_by uuid not null default auth.uid() references auth.users,status text not null default 'Propuesta' check(status in ('Propuesta','En planificación','Programada','Confirmada','Realizada','Cancelada')),starts_at timestamptz,duration_minutes integer not null default 90 check(duration_minutes between 1 and 10080),cost_eur numeric check(cost_eur>=0),created_at timestamptz not null default now(),unique(id,trip_id),foreign key(place_id,trip_id) references public.places(id,trip_id),check(status not in ('Programada','Confirmada','Realizada') or starts_at is not null));
create unique index one_active_place on public.activities(trip_id,place_id) where place_id is not null and status not in ('Cancelada','Realizada');
create table public.participations(activity_id uuid not null,trip_id uuid not null,user_id uuid not null,status text not null check(status in ('Sin responder','Me interesa','Confirmado','No participaré')),primary key(activity_id,user_id),foreign key(activity_id,trip_id) references public.activities(id,trip_id) on delete cascade,foreign key(trip_id,user_id) references public.trip_members(trip_id,user_id) on delete cascade);
create table public.comments(id uuid primary key default gen_random_uuid(),trip_id uuid not null,activity_id uuid not null,user_id uuid not null default auth.uid(),body text not null check(length(trim(body)) between 1 and 3000),created_at timestamptz not null default now(),foreign key(activity_id,trip_id) references public.activities(id,trip_id) on delete cascade,foreign key(trip_id,user_id) references public.trip_members(trip_id,user_id));
create table public.logistics(id uuid primary key default gen_random_uuid(),trip_id uuid not null references public.trips on delete cascade,kind text not null check(kind in ('Vuelo','Tren','Autobús','Alojamiento')),title text not null,city_id text not null references public.cities,starts_at timestamptz not null,ends_at timestamptz,end_timezone text check(end_timezone in ('Europe/Madrid','Europe/Paris','Europe/Rome','America/Argentina/Buenos_Aires')),company text,address text,notes text,reservation text,traveler_ids uuid[] not null default '{}',latitude double precision check(latitude between -90 and 90),longitude double precision check(longitude between -180 and 180),check(ends_at>=starts_at));
create function public.validate_travelers() returns trigger language plpgsql set search_path='' as $$ begin if exists(select 1 from unnest(new.traveler_ids) u where not exists(select 1 from public.trip_members m where m.trip_id=new.trip_id and m.user_id=u)) then raise exception 'Viajero ajeno al viaje'; end if; return new; end $$;
create trigger validate_travelers before insert or update on public.logistics for each row execute function public.validate_travelers();
create table public.expenses(id uuid primary key default gen_random_uuid(),trip_id uuid not null,user_id uuid not null default auth.uid(),activity_id uuid,amount_eur numeric not null check(amount_eur>=0),description text not null,created_at timestamptz default now(),foreign key(trip_id,user_id) references public.trip_members(trip_id,user_id),foreign key(activity_id,trip_id) references public.activities(id,trip_id));
create table public.movements(id uuid primary key default gen_random_uuid(),trip_id uuid not null references public.trips on delete cascade,actor_id uuid references auth.users,action text not null,entity_name text not null,created_at timestamptz not null default now());
create function public.track_changes() returns trigger language plpgsql security definer set search_path='' as $$ declare label text; verb text; begin
 if tg_table_name='activities' then label:=new.title; verb:=case when tg_op='INSERT' then 'propuso' else 'actualizó la actividad' end;
 elsif tg_table_name='places' then label:=new.name; verb:=case when tg_op='INSERT' then 'agregó un lugar' else 'editó un lugar' end;
 elsif tg_table_name='participations' then select title into label from public.activities where id=new.activity_id; verb:='respondió «'||new.status||'» a';
 elsif tg_table_name='comments' then select title into label from public.activities where id=new.activity_id; verb:='comentó en';
 else label:=new.title; verb:='actualizó un transporte o alojamiento'; end if;
 insert into public.movements(trip_id,actor_id,action,entity_name) values(new.trip_id,auth.uid(),verb,label); return new; end $$;
create trigger track_activity after insert or update on public.activities for each row execute function public.track_changes();
create trigger track_place after insert or update on public.places for each row execute function public.track_changes();
create trigger track_response after insert or update on public.participations for each row execute function public.track_changes();
create trigger track_comment after insert on public.comments for each row execute function public.track_changes();
create trigger track_logistics after insert or update on public.logistics for each row execute function public.track_changes();
create function public.join_proposal() returns trigger language plpgsql security definer set search_path='' as $$ begin insert into public.participations(activity_id,trip_id,user_id,status) values(new.id,new.trip_id,new.created_by,'Me interesa'); return new; end $$;
create trigger join_proposal after insert on public.activities for each row execute function public.join_proposal();
create index places_trip_city on public.places(trip_id,city_id);
create index activities_trip_date on public.activities(trip_id,starts_at);
create index comments_activity on public.comments(activity_id,created_at);
create index movements_trip_date on public.movements(trip_id,created_at desc);
alter table public.trips enable row level security;
alter table public.cities enable row level security;
alter table public.trip_cities enable row level security;
alter table public.invites enable row level security;
alter table public.trip_members enable row level security;
alter table public.places enable row level security;
alter table public.activities enable row level security;
alter table public.participations enable row level security;
alter table public.comments enable row level security;
alter table public.logistics enable row level security;
alter table public.expenses enable row level security;
alter table public.movements enable row level security;
create policy read_trip on public.trips for select to authenticated using(public.is_member(id));
create policy edit_trip on public.trips for update to authenticated using(public.is_owner(id)) with check(public.is_owner(id));
create policy read_cities on public.cities for select to authenticated using(exists(select 1 from public.trip_members where user_id=auth.uid()));
create policy read_trip_cities on public.trip_cities for select to authenticated using(public.is_member(trip_id));
create policy edit_trip_cities on public.trip_cities for update to authenticated using(public.is_member(trip_id)) with check(public.is_member(trip_id));
create policy read_members on public.trip_members for select to authenticated using(public.is_member(trip_id));
create policy edit_self on public.trip_members for update to authenticated using(user_id=auth.uid() and public.is_member(trip_id)) with check(user_id=auth.uid() and public.is_member(trip_id));
revoke update on public.trip_members from authenticated;
grant update(name,color,avatar_url) on public.trip_members to authenticated;
create policy read_places on public.places for select to authenticated using(public.is_member(trip_id));
create policy insert_places on public.places for insert to authenticated with check(public.is_member(trip_id) and created_by=auth.uid() and origin='manual');
create policy edit_places on public.places for update to authenticated using(public.is_member(trip_id)) with check(public.is_member(trip_id));
create policy read_activities on public.activities for select to authenticated using(public.is_member(trip_id));
create policy insert_activities on public.activities for insert to authenticated with check(public.is_member(trip_id) and created_by=auth.uid());
create policy edit_activities on public.activities for update to authenticated using(public.is_member(trip_id)) with check(public.is_member(trip_id));
create policy read_responses on public.participations for select to authenticated using(public.is_member(trip_id));
create policy insert_response on public.participations for insert to authenticated with check(public.is_member(trip_id) and user_id=auth.uid());
create policy edit_response on public.participations for update to authenticated using(public.is_member(trip_id) and user_id=auth.uid()) with check(public.is_member(trip_id) and user_id=auth.uid());
create policy read_comments on public.comments for select to authenticated using(public.is_member(trip_id));
create policy insert_comments on public.comments for insert to authenticated with check(public.is_member(trip_id) and user_id=auth.uid());
create policy read_logistics on public.logistics for select to authenticated using(public.is_member(trip_id));
create policy insert_logistics on public.logistics for insert to authenticated with check(public.is_member(trip_id));
create policy edit_logistics on public.logistics for update to authenticated using(public.is_member(trip_id)) with check(public.is_member(trip_id));
create policy read_expenses on public.expenses for select to authenticated using(public.is_member(trip_id));
create policy insert_expenses on public.expenses for insert to authenticated with check(public.is_member(trip_id) and user_id=auth.uid());
create policy delete_expenses on public.expenses for delete to authenticated using(public.is_member(trip_id) and user_id=auth.uid());
create policy read_movements on public.movements for select to authenticated using(public.is_member(trip_id));
-- Asegurar que una actualización no pueda mover entidades a otro viaje ni cambiar su autor.
create function public.immutable_identity() returns trigger language plpgsql set search_path='' as $$ begin if new.trip_id<>old.trip_id or new.id<>old.id then raise exception 'No se puede mover el registro de viaje'; end if; if tg_table_name='activities' and to_jsonb(new)->>'created_by' is distinct from to_jsonb(old)->>'created_by' then raise exception 'Autor inmutable'; end if; return new; end $$;
create trigger immutable_activity before update on public.activities for each row execute function public.immutable_identity();
create trigger immutable_place before update on public.places for each row execute function public.immutable_identity();
create trigger immutable_logistics before update on public.logistics for each row execute function public.immutable_identity();
alter publication supabase_realtime add table public.trips,public.trip_cities,public.trip_members,public.places,public.activities,public.participations,public.comments,public.logistics,public.expenses,public.movements;
-- Ninguna tabla privada es legible para anon; las funciones auxiliares sólo exponen booleanos.
revoke all on public.invites from anon,authenticated;
revoke all on public.movements from anon;
revoke insert,update,delete on public.movements from authenticated;
revoke all on function public.accept_invites() from public;
revoke all on function public.join_proposal() from public;
revoke all on function public.track_changes() from public;
insert into public.trips(id,name,start_date,end_date) values('20270000-0000-4000-8000-000000000001','Europa 2027','2027-01-02','2027-01-17');
insert into public.cities(id,name,country,timezone) values('madrid','Madrid','España','Europe/Madrid'),('barcelona','Barcelona','España','Europe/Madrid'),('paris','París','Francia','Europe/Paris'),('roma','Roma','Italia','Europe/Rome'),('florencia','Florencia','Italia','Europe/Rome');
insert into public.trip_cities(trip_id,city_id) select '20270000-0000-4000-8000-000000000001',id from public.cities;


-- ===== 002_catalog.sql =====
-- 100 lugares iniciales. Tarifas, horarios y coordenadas sin verificar: NULL.
-- Referencias generales por ciudad; revisión individual pendiente.

insert into public.places(trip_id,city_id,name,category,description,source_url,origin) values
('20270000-0000-4000-8000-000000000001','madrid','Santiago Bernabéu','Deportes','Estadio del Real Madrid; una propuesta para quienes disfrutan del fútbol.','https://www.esmadrid.com/madrid-72-horas','catalog'),
('20270000-0000-4000-8000-000000000001','madrid','Museo del Prado','Museos','Pintura europea y grandes maestros, en el Paseo del Arte.','https://www.esmadrid.com/madrid-72-horas','catalog'),
('20270000-0000-4000-8000-000000000001','madrid','Palacio Real','Monumentos','Residencia histórica de la monarquía, junto a la plaza de Oriente.','https://www.esmadrid.com/madrid-72-horas','catalog'),
('20270000-0000-4000-8000-000000000001','madrid','Parque del Retiro','Parques','Jardines y paseos para una pausa en medio de la ciudad.','https://www.esmadrid.com/madrid-72-horas','catalog'),
('20270000-0000-4000-8000-000000000001','madrid','Puerta del Sol','Monumentos','Plaza céntrica para encontrarse y empezar a recorrer Madrid.','https://www.esmadrid.com/madrid-72-horas','catalog'),
('20270000-0000-4000-8000-000000000001','madrid','Plaza Mayor','Monumentos','Una plaza porticada en el corazón del Madrid histórico.','https://www.esmadrid.com/madrid-72-horas','catalog'),
('20270000-0000-4000-8000-000000000001','madrid','Gran Vía','Compras','Avenida de teatros, arquitectura y comercios para recorrer caminando.','https://www.esmadrid.com/madrid-72-horas','catalog'),
('20270000-0000-4000-8000-000000000001','madrid','Templo de Debod','Monumentos','Un templo egipcio en Madrid, con vistas hacia el oeste.','https://www.esmadrid.com/madrid-72-horas','catalog'),
('20270000-0000-4000-8000-000000000001','madrid','Museo Reina Sofía','Museos','Arte moderno y contemporáneo; entre sus obras está el Guernica.','https://www.esmadrid.com/madrid-72-horas','catalog'),
('20270000-0000-4000-8000-000000000001','madrid','Museo Thyssen-Bornemisza','Museos','Una colección que permite recorrer distintas épocas de la pintura.','https://www.esmadrid.com/madrid-72-horas','catalog'),
('20270000-0000-4000-8000-000000000001','madrid','Puerta de Alcalá','Monumentos','Puerta monumental junto al Retiro, sobre la plaza de la Independencia.','https://www.esmadrid.com/madrid-72-horas','catalog'),
('20270000-0000-4000-8000-000000000001','madrid','Plaza de Cibeles','Monumentos','Fuente y arquitectura monumental en uno de los cruces más reconocibles.','https://www.esmadrid.com/madrid-72-horas','catalog'),
('20270000-0000-4000-8000-000000000001','madrid','Catedral de la Almudena','Monumentos','Catedral frente al Palacio Real, para sumar al recorrido histórico.','https://www.esmadrid.com/madrid-72-horas','catalog'),
('20270000-0000-4000-8000-000000000001','madrid','Barrio de las Letras','Otros','Calles vinculadas a escritores, con bares y rincones para pasear.','https://www.esmadrid.com/madrid-72-horas','catalog'),
('20270000-0000-4000-8000-000000000001','madrid','La Latina','Gastronomía','Barrio de calles antiguas, conocido por sus bares y tapas.','https://www.esmadrid.com/madrid-72-horas','catalog'),
('20270000-0000-4000-8000-000000000001','madrid','Mercado de San Miguel','Gastronomía','Mercado gastronómico cubierto, cerca de la Plaza Mayor.','https://www.esmadrid.com/madrid-72-horas','catalog'),
('20270000-0000-4000-8000-000000000001','madrid','El Rastro','Compras','Mercadillo tradicional del barrio de Embajadores; verificar días antes de ir.','https://www.esmadrid.com/madrid-72-horas','catalog'),
('20270000-0000-4000-8000-000000000001','madrid','Jardines de Sabatini','Parques','Jardines formales al lado del Palacio Real.','https://www.esmadrid.com/madrid-72-horas','catalog'),
('20270000-0000-4000-8000-000000000001','madrid','Madrid Río','Parques','Paseos y espacios abiertos a lo largo del Manzanares.','https://www.esmadrid.com/madrid-72-horas','catalog'),
('20270000-0000-4000-8000-000000000001','madrid','Real Jardín Botánico','Parques','Colecciones de plantas junto al Paseo del Prado.','https://www.esmadrid.com/madrid-72-horas','catalog'),
('20270000-0000-4000-8000-000000000001','barcelona','Sagrada Familia','Monumentos','Basílica de Gaudí y una de las grandes referencias del modernismo.','https://www.spain.info/es/destino/barcelona/','catalog'),
('20270000-0000-4000-8000-000000000001','barcelona','Camp Nou','Deportes','Estadio del FC Barcelona; comprobar qué visitas están disponibles.','https://www.spain.info/es/destino/barcelona/','catalog'),
('20270000-0000-4000-8000-000000000001','barcelona','Parque Güell','Parques','Arquitectura de Gaudí, mosaicos y vistas sobre Barcelona.','https://www.spain.info/es/destino/barcelona/','catalog'),
('20270000-0000-4000-8000-000000000001','barcelona','Casa Batlló','Monumentos','Fachada ondulada y detalles de Gaudí en el paseo de Gràcia.','https://www.spain.info/es/destino/barcelona/','catalog'),
('20270000-0000-4000-8000-000000000001','barcelona','La Pedrera — Casa Milà','Monumentos','Edificio de Gaudí, reconocible por su fachada y azotea.','https://www.spain.info/es/destino/barcelona/','catalog'),
('20270000-0000-4000-8000-000000000001','barcelona','Barrio Gótico','Otros','Calles estrechas y plazas para descubrir la Barcelona histórica.','https://www.spain.info/es/destino/barcelona/','catalog'),
('20270000-0000-4000-8000-000000000001','barcelona','La Rambla','Otros','Paseo céntrico que conecta el entorno de Catalunya con el puerto.','https://www.spain.info/es/destino/barcelona/','catalog'),
('20270000-0000-4000-8000-000000000001','barcelona','Mercado de la Boquería','Gastronomía','Mercado de alimentos para explorar sabores y productos locales.','https://www.spain.info/es/destino/barcelona/','catalog'),
('20270000-0000-4000-8000-000000000001','barcelona','Catedral de Barcelona','Monumentos','Catedral gótica en pleno casco antiguo.','https://www.spain.info/es/destino/barcelona/','catalog'),
('20270000-0000-4000-8000-000000000001','barcelona','Santa Maria del Mar','Monumentos','Basílica del barrio de la Ribera, de arquitectura gótica.','https://www.spain.info/es/destino/barcelona/','catalog'),
('20270000-0000-4000-8000-000000000001','barcelona','Museo Picasso','Museos','Colección de Picasso en edificios históricos del barrio de la Ribera.','https://www.spain.info/es/destino/barcelona/','catalog'),
('20270000-0000-4000-8000-000000000001','barcelona','Museu Nacional d''Art de Catalunya','Museos','Colecciones de arte en el Palau Nacional de Montjuïc.','https://www.spain.info/es/destino/barcelona/','catalog'),
('20270000-0000-4000-8000-000000000001','barcelona','Fundació Joan Miró','Museos','Un encuentro con la obra de Miró en Montjuïc.','https://www.spain.info/es/destino/barcelona/','catalog'),
('20270000-0000-4000-8000-000000000001','barcelona','Montjuïc','Parques','Colina de jardines, espacios culturales y miradores sobre la ciudad.','https://www.spain.info/es/destino/barcelona/','catalog'),
('20270000-0000-4000-8000-000000000001','barcelona','Parc de la Ciutadella','Parques','Parque urbano junto al barrio del Born.','https://www.spain.info/es/destino/barcelona/','catalog'),
('20270000-0000-4000-8000-000000000001','barcelona','La Barceloneta','Otros','Barrio marinero para pasear cerca de la playa.','https://www.spain.info/es/destino/barcelona/','catalog'),
('20270000-0000-4000-8000-000000000001','barcelona','Palau de la Música Catalana','Monumentos','Sala de conciertos con una arquitectura modernista muy singular.','https://www.spain.info/es/destino/barcelona/','catalog'),
('20270000-0000-4000-8000-000000000001','barcelona','Recinte Modernista de Sant Pau','Monumentos','Antiguo complejo hospitalario, convertido en visita cultural modernista.','https://www.spain.info/es/destino/barcelona/','catalog'),
('20270000-0000-4000-8000-000000000001','barcelona','Passeig de Gràcia','Compras','Avenida de tiendas y edificios emblemáticos del modernismo.','https://www.spain.info/es/destino/barcelona/','catalog'),
('20270000-0000-4000-8000-000000000001','barcelona','Tibidabo','Entretenimiento','Montaña con vistas y un parque de atracciones histórico.','https://www.spain.info/es/destino/barcelona/','catalog'),
('20270000-0000-4000-8000-000000000001','paris','Torre Eiffel','Monumentos','La gran estructura de hierro que identifica el paisaje parisino.','https://parisjetaime.com/article/50-incontournables-parisiens-en-un-week-end-a1012','catalog'),
('20270000-0000-4000-8000-000000000001','paris','Museo del Louvre','Museos','Antiguo palacio y museo donde se conserva la Mona Lisa.','https://parisjetaime.com/article/50-incontournables-parisiens-en-un-week-end-a1012','catalog'),
('20270000-0000-4000-8000-000000000001','paris','Arco del Triunfo','Monumentos','Monumento situado en el extremo de los Campos Elíseos.','https://parisjetaime.com/article/50-incontournables-parisiens-en-un-week-end-a1012','catalog'),
('20270000-0000-4000-8000-000000000001','paris','Notre-Dame','Monumentos','Catedral gótica en la Île de la Cité.','https://parisjetaime.com/article/50-incontournables-parisiens-en-un-week-end-a1012','catalog'),
('20270000-0000-4000-8000-000000000001','paris','Montmartre','Otros','Calles en pendiente, plazas y talleres en una colina parisina.','https://parisjetaime.com/article/50-incontournables-parisiens-en-un-week-end-a1012','catalog'),
('20270000-0000-4000-8000-000000000001','paris','Basílica del Sacré-Cœur','Monumentos','Basílica sobre Montmartre, con una amplia vista de París.','https://parisjetaime.com/article/50-incontournables-parisiens-en-un-week-end-a1012','catalog'),
('20270000-0000-4000-8000-000000000001','paris','Museo de Orsay','Museos','Pintura y escultura en una antigua estación junto al Sena.','https://parisjetaime.com/article/50-incontournables-parisiens-en-un-week-end-a1012','catalog'),
('20270000-0000-4000-8000-000000000001','paris','Palacio de Versalles','Monumentos','Palacio y jardines fuera de París; requiere organizar el traslado.','https://parisjetaime.com/article/50-incontournables-parisiens-en-un-week-end-a1012','catalog'),
('20270000-0000-4000-8000-000000000001','paris','Sainte-Chapelle','Monumentos','Capilla de la Île de la Cité, célebre por sus vitrales.','https://parisjetaime.com/article/50-incontournables-parisiens-en-un-week-end-a1012','catalog'),
('20270000-0000-4000-8000-000000000001','paris','Jardines de Luxemburgo','Parques','Jardines para descansar y pasear en la orilla izquierda.','https://parisjetaime.com/article/50-incontournables-parisiens-en-un-week-end-a1012','catalog'),
('20270000-0000-4000-8000-000000000001','paris','Jardín de las Tullerías','Parques','Paseo ajardinado entre el Louvre y la plaza de la Concordia.','https://parisjetaime.com/article/50-incontournables-parisiens-en-un-week-end-a1012','catalog'),
('20270000-0000-4000-8000-000000000001','paris','Campos Elíseos','Compras','Avenida de comercios que conduce hacia el Arco del Triunfo.','https://parisjetaime.com/article/50-incontournables-parisiens-en-un-week-end-a1012','catalog'),
('20270000-0000-4000-8000-000000000001','paris','Le Marais','Otros','Barrio de calles históricas, tiendas y plazas.','https://parisjetaime.com/article/50-incontournables-parisiens-en-un-week-end-a1012','catalog'),
('20270000-0000-4000-8000-000000000001','paris','Barrio Latino','Otros','Calles universitarias y paseos en la orilla izquierda del Sena.','https://parisjetaime.com/article/50-incontournables-parisiens-en-un-week-end-a1012','catalog'),
('20270000-0000-4000-8000-000000000001','paris','Panteón de París','Monumentos','Edificio monumental vinculado a grandes figuras de la historia francesa.','https://parisjetaime.com/article/50-incontournables-parisiens-en-un-week-end-a1012','catalog'),
('20270000-0000-4000-8000-000000000001','paris','Ópera Garnier','Monumentos','Teatro de ópera con una decoración interior especialmente elaborada.','https://parisjetaime.com/article/50-incontournables-parisiens-en-un-week-end-a1012','catalog'),
('20270000-0000-4000-8000-000000000001','paris','Museo de la Orangerie','Museos','Museo de las Tullerías conocido por los Nenúfares de Monet.','https://parisjetaime.com/article/50-incontournables-parisiens-en-un-week-end-a1012','catalog'),
('20270000-0000-4000-8000-000000000001','paris','Place des Vosges','Monumentos','Plaza porticada del Marais, ideal para detener el paseo.','https://parisjetaime.com/article/50-incontournables-parisiens-en-un-week-end-a1012','catalog'),
('20270000-0000-4000-8000-000000000001','paris','Pont Neuf','Monumentos','Puente histórico que cruza el Sena por la Île de la Cité.','https://parisjetaime.com/article/50-incontournables-parisiens-en-un-week-end-a1012','catalog'),
('20270000-0000-4000-8000-000000000001','paris','Paseo junto al Sena','Otros','Un recorrido a pie para disfrutar puentes y perspectivas de París.','https://parisjetaime.com/article/50-incontournables-parisiens-en-un-week-end-a1012','catalog'),
('20270000-0000-4000-8000-000000000001','roma','Coliseo','Monumentos','Anfiteatro de la antigua Roma, punto de partida del recorrido arqueológico.','https://www.turismoroma.it/it/itinerari/roma-72-ore','catalog'),
('20270000-0000-4000-8000-000000000001','roma','Foro Romano y Palatino','Monumentos','Restos de la vida política romana y de las residencias imperiales.','https://www.turismoroma.it/it/itinerari/roma-72-ore','catalog'),
('20270000-0000-4000-8000-000000000001','roma','Fontana di Trevi','Monumentos','Fuente barroca integrada a una pequeña plaza del centro.','https://www.turismoroma.it/it/itinerari/roma-72-ore','catalog'),
('20270000-0000-4000-8000-000000000001','roma','Panteón','Monumentos','Templo antiguo transformado en iglesia, con una gran cúpula.','https://www.turismoroma.it/it/itinerari/roma-72-ore','catalog'),
('20270000-0000-4000-8000-000000000001','roma','Museos Vaticanos y Capilla Sixtina','Museos','Colecciones pontificias y frescos de Miguel Ángel en el Vaticano.','https://www.turismoroma.it/it/itinerari/roma-72-ore','catalog'),
('20270000-0000-4000-8000-000000000001','roma','Basílica de San Pedro','Monumentos','Basílica monumental en el Vaticano, junto a la plaza homónima.','https://www.turismoroma.it/it/itinerari/roma-72-ore','catalog'),
('20270000-0000-4000-8000-000000000001','roma','Castel Sant''Angelo','Museos','Antiguo mausoleo y fortaleza a orillas del Tíber.','https://www.turismoroma.it/it/itinerari/roma-72-ore','catalog'),
('20270000-0000-4000-8000-000000000001','roma','Piazza Navona','Monumentos','Plaza barroca de fuentes y fachadas monumentales.','https://www.turismoroma.it/it/itinerari/roma-72-ore','catalog'),
('20270000-0000-4000-8000-000000000001','roma','Piazza di Spagna','Monumentos','Plaza junto a la escalinata de Trinità dei Monti.','https://www.turismoroma.it/it/itinerari/roma-72-ore','catalog'),
('20270000-0000-4000-8000-000000000001','roma','Villa Borghese','Parques','Jardines y paseos en una gran zona verde romana.','https://www.turismoroma.it/it/itinerari/roma-72-ore','catalog'),
('20270000-0000-4000-8000-000000000001','roma','Galería Borghese','Museos','Colección de pintura y escultura en el entorno de Villa Borghese.','https://www.turismoroma.it/it/itinerari/roma-72-ore','catalog'),
('20270000-0000-4000-8000-000000000001','roma','Museos Capitolinos','Museos','Colecciones de arte y antigüedades en la colina del Capitolio.','https://www.turismoroma.it/it/itinerari/roma-72-ore','catalog'),
('20270000-0000-4000-8000-000000000001','roma','Piazza del Campidoglio','Monumentos','Plaza del Capitolio, rodeada de edificios históricos.','https://www.turismoroma.it/it/itinerari/roma-72-ore','catalog'),
('20270000-0000-4000-8000-000000000001','roma','Trastevere','Gastronomía','Barrio de calles y plazas para pasear y buscar una trattoria.','https://www.turismoroma.it/it/itinerari/roma-72-ore','catalog'),
('20270000-0000-4000-8000-000000000001','roma','Campo de'' Fiori','Gastronomía','Plaza del centro histórico con tradición de mercado.','https://www.turismoroma.it/it/itinerari/roma-72-ore','catalog'),
('20270000-0000-4000-8000-000000000001','roma','Piazza del Popolo','Monumentos','Amplia plaza al pie del Pincio.','https://www.turismoroma.it/it/itinerari/roma-72-ore','catalog'),
('20270000-0000-4000-8000-000000000001','roma','Circo Máximo','Monumentos','Espacio de la antigua Roma donde se celebraban carreras de carros.','https://www.turismoroma.it/it/itinerari/roma-72-ore','catalog'),
('20270000-0000-4000-8000-000000000001','roma','Gianicolo','Parques','Colina con perspectivas sobre los tejados de Roma.','https://www.turismoroma.it/it/itinerari/roma-72-ore','catalog'),
('20270000-0000-4000-8000-000000000001','roma','Puente Sant''Angelo','Monumentos','Puente monumental sobre el Tíber frente al castillo.','https://www.turismoroma.it/it/itinerari/roma-72-ore','catalog'),
('20270000-0000-4000-8000-000000000001','roma','Santa Maria Maggiore','Monumentos','Una de las grandes basílicas históricas de Roma.','https://www.turismoroma.it/it/itinerari/roma-72-ore','catalog'),
('20270000-0000-4000-8000-000000000001','florencia','Galería de la Academia — David de Miguel Ángel','Museos','Museo donde se encuentra el David original de Miguel Ángel.','https://www.italia.it/it/toscana/firenze/cosa-fare/firenze-centro-storico','catalog'),
('20270000-0000-4000-8000-000000000001','florencia','Catedral de Santa María del Fiore','Monumentos','El Duomo de Florencia, coronado por la cúpula de Brunelleschi.','https://www.italia.it/it/toscana/firenze/cosa-fare/firenze-centro-storico','catalog'),
('20270000-0000-4000-8000-000000000001','florencia','Galería Uffizi','Museos','Colecciones de pintura junto a la plaza de la Signoria.','https://www.italia.it/it/toscana/firenze/cosa-fare/firenze-centro-storico','catalog'),
('20270000-0000-4000-8000-000000000001','florencia','Ponte Vecchio','Monumentos','Puente sobre el Arno, conocido por sus pequeñas tiendas.','https://www.italia.it/it/toscana/firenze/cosa-fare/firenze-centro-storico','catalog'),
('20270000-0000-4000-8000-000000000001','florencia','Piazzale Michelangelo','Otros','Mirador para contemplar el perfil de Florencia desde la otra orilla.','https://www.italia.it/it/toscana/firenze/cosa-fare/firenze-centro-storico','catalog'),
('20270000-0000-4000-8000-000000000001','florencia','Palazzo Vecchio','Monumentos','Palacio histórico que domina la plaza de la Signoria.','https://www.italia.it/it/toscana/firenze/cosa-fare/firenze-centro-storico','catalog'),
('20270000-0000-4000-8000-000000000001','florencia','Piazza della Signoria','Monumentos','Plaza monumental con esculturas y edificios de la vida cívica florentina.','https://www.italia.it/it/toscana/firenze/cosa-fare/firenze-centro-storico','catalog'),
('20270000-0000-4000-8000-000000000001','florencia','Palazzo Pitti','Museos','Gran palacio del Oltrarno que reúne colecciones artísticas.','https://www.italia.it/it/toscana/firenze/cosa-fare/firenze-centro-storico','catalog'),
('20270000-0000-4000-8000-000000000001','florencia','Jardines de Boboli','Parques','Jardines históricos detrás del Palazzo Pitti.','https://www.italia.it/it/toscana/firenze/cosa-fare/firenze-centro-storico','catalog'),
('20270000-0000-4000-8000-000000000001','florencia','Basílica de Santa Croce','Monumentos','Basílica vinculada a figuras destacadas de la cultura italiana.','https://www.italia.it/it/toscana/firenze/cosa-fare/firenze-centro-storico','catalog'),
('20270000-0000-4000-8000-000000000001','florencia','Santa Maria Novella','Monumentos','Complejo religioso con una fachada renacentista reconocible.','https://www.italia.it/it/toscana/firenze/cosa-fare/firenze-centro-storico','catalog'),
('20270000-0000-4000-8000-000000000001','florencia','Baptisterio de San Giovanni','Monumentos','Baptisterio frente al Duomo, conocido por sus puertas.','https://www.italia.it/it/toscana/firenze/cosa-fare/firenze-centro-storico','catalog'),
('20270000-0000-4000-8000-000000000001','florencia','Campanile de Giotto','Monumentos','Campanario revestido de mármol junto a la catedral.','https://www.italia.it/it/toscana/firenze/cosa-fare/firenze-centro-storico','catalog'),
('20270000-0000-4000-8000-000000000001','florencia','Cúpula de Brunelleschi','Monumentos','La cúpula del Duomo; consultar condiciones de subida y reservas.','https://www.italia.it/it/toscana/firenze/cosa-fare/firenze-centro-storico','catalog'),
('20270000-0000-4000-8000-000000000001','florencia','Museo dell''Opera del Duomo','Museos','Obras vinculadas a la historia del conjunto de la catedral.','https://www.italia.it/it/toscana/firenze/cosa-fare/firenze-centro-storico','catalog'),
('20270000-0000-4000-8000-000000000001','florencia','Basílica de San Lorenzo','Monumentos','Iglesia histórica en el barrio asociado a los Médici.','https://www.italia.it/it/toscana/firenze/cosa-fare/firenze-centro-storico','catalog'),
('20270000-0000-4000-8000-000000000001','florencia','Capillas de los Médici','Museos','Conjunto funerario vinculado a la familia Médici y a Miguel Ángel.','https://www.italia.it/it/toscana/firenze/cosa-fare/firenze-centro-storico','catalog'),
('20270000-0000-4000-8000-000000000001','florencia','Museo del Bargello','Museos','Escultura en un antiguo palacio del centro histórico.','https://www.italia.it/it/toscana/firenze/cosa-fare/firenze-centro-storico','catalog'),
('20270000-0000-4000-8000-000000000001','florencia','Piazza Santo Spirito','Gastronomía','Plaza del Oltrarno para una pausa durante el paseo.','https://www.italia.it/it/toscana/firenze/cosa-fare/firenze-centro-storico','catalog'),
('20270000-0000-4000-8000-000000000001','florencia','Ponte Santa Trinita','Monumentos','Puente sobre el Arno con vistas hacia el Ponte Vecchio.','https://www.italia.it/it/toscana/firenze/cosa-fare/firenze-centro-storico','catalog')
on conflict (trip_id,city_id,lower(name)) where origin='catalog' do nothing;
-- No presentar la importación técnica del catálogo como movimientos del grupo.
delete from public.movements where actor_id is null and action='agregó un lugar';


-- ===== 003_hardening.sql =====

alter table public.logistics add column start_timezone text check(start_timezone in ('Europe/Madrid','Europe/Paris','Europe/Rome','America/Argentina/Buenos_Aires'));
-- Limitar las columnas que puede cambiar el cliente, incluso con solicitudes REST manuales.
revoke update on public.places from authenticated;
grant update(name,city_id,category,description,address,maps_url,official_url,photo_url,photo_credit,photo_license_url,price_eur,duration_minutes,latitude,longitude,notes) on public.places to authenticated;
revoke update on public.activities from authenticated;
grant update(title,city_id,status,starts_at,duration_minutes,cost_eur) on public.activities to authenticated;
revoke update on public.participations from authenticated;
grant update(status) on public.participations to authenticated;
revoke update on public.trips from authenticated;
grant update(name,start_date,end_date,usd_per_eur) on public.trips to authenticated;
revoke update on public.trip_cities from authenticated;
grant update(start_date,end_date) on public.trip_cities to authenticated;
revoke all on public.trips,public.cities,public.trip_cities,public.trip_members,public.places,public.activities,public.participations,public.comments,public.logistics,public.expenses,public.movements from anon;
-- Funciones de políticas invocables únicamente por usuarios autenticados.
revoke all on function public.is_member(uuid),public.is_owner(uuid) from public;
grant execute on function public.is_member(uuid),public.is_owner(uuid) to authenticated;
-- Una foto opcional debe tener crédito y un enlace de licencia o permiso.
alter table public.places add constraint photo_attribution check(photo_url is null or (nullif(trim(photo_credit),'') is not null and nullif(trim(photo_license_url),'') is not null));
-- Evitar marcar un horario fuera del viaje mediante clientes distintos de la interfaz.
create function public.validate_activity_time() returns trigger language plpgsql set search_path='' as $$
declare trip_start date; trip_end date; city_zone text; local_day date;
begin
 if new.place_id is not null and not exists(select 1 from public.places where id=new.place_id and trip_id=new.trip_id and city_id=new.city_id) then
  raise exception 'El lugar y la actividad deben pertenecer a la misma ciudad y viaje';
 end if;
 if new.starts_at is not null then
  select start_date,end_date into trip_start,trip_end from public.trips where id=new.trip_id;
  select timezone into city_zone from public.cities where id=new.city_id;
  local_day:=(new.starts_at at time zone city_zone)::date;
  if local_day<trip_start or local_day>trip_end then raise exception 'La fecha debe estar dentro del viaje'; end if;
 end if;
 return new;
end $$;
create trigger validate_activity_time before insert or update on public.activities for each row execute function public.validate_activity_time();
create function public.prevent_place_move() returns trigger language plpgsql set search_path='' as $$ begin
 if new.city_id<>old.city_id and exists(select 1 from public.activities where place_id=old.id) then raise exception 'Este lugar tiene propuestas: no se puede cambiar su ciudad'; end if;
 return new;
end $$;
create trigger prevent_place_move before update on public.places for each row execute function public.prevent_place_move();


-- ===== 004_explicit_api_grants.sql =====
-- Ejecutar despues de 001, 002 y 003.
-- Compatible con proyectos que desactivan los grants automaticos de tablas.
-- Los permisos habilitan operaciones; RLS sigue restringiendo sus filas.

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


-- ===== 005_anonymous_invitations.sql =====
-- Acceso sin email. Aplicar despues de 001-004; conserva todos los datos.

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


-- ===== 006_own_content_removal.sql =====
-- Actualizacion para bases con 001-005 ya instaladas. No borra datos existentes.

alter table public.places add column if not exists deleted_at timestamptz;
alter table public.activities add column if not exists deleted_at timestamptz;
alter table public.comments add column if not exists deleted_at timestamptz;

-- Una propuesta retirada no impide volver a proponer el mismo lugar.
drop index if exists public.one_active_place;
create unique index one_active_place on public.activities(trip_id,place_id)
where place_id is not null and deleted_at is null and status not in ('Cancelada','Realizada');

-- Retiro recuperable: las relaciones, los comentarios de otros y los pagos
-- permanecen guardados. Solo el autor estable puede retirar/restaurar su registro.
create or replace function public.set_own_content_deleted(p_kind text,p_id uuid,p_deleted boolean)
returns void language plpgsql security definer set search_path='' as $$
declare t uuid; author_id uuid; label text; origin_kind text; previous timestamptz; parent_id uuid;
begin
 if auth.uid() is null or p_deleted is null then raise exception 'Acceso no autorizado' using errcode='42501'; end if;
 if p_kind='place' then
  select trip_id,created_by,name,origin,deleted_at into t,author_id,label,origin_kind,previous from public.places where id=p_id for update;
 elsif p_kind='activity' then
  select trip_id,created_by,title,deleted_at into t,author_id,label,previous from public.activities where id=p_id for update;
 elsif p_kind='comment' then
  select trip_id,user_id,'comentario',deleted_at,activity_id into t,author_id,label,previous,parent_id from public.comments where id=p_id for update;
 else raise exception 'Tipo de contenido no valido' using errcode='22023';
 end if;
 if author_id is null or author_id is distinct from public.current_member_user_id(t) then
  raise exception 'Solo podés eliminar o restaurar contenido que creaste vos' using errcode='42501';
 end if;
 if p_kind='place' and origin_kind<>'manual' then raise exception 'Los lugares precargados no se eliminan' using errcode='42501'; end if;
 if p_kind='comment' then select title into label from public.activities where id=parent_id; end if;
 if p_deleted=(previous is not null) then return; end if;
 if not p_deleted and p_kind='comment' and not exists(select 1 from public.activities where id=parent_id and deleted_at is null) then
  raise exception 'La propuesta ya no está visible. Su autor debe restaurarla primero';
 end if;
 if p_kind='place' then update public.places set deleted_at=case when p_deleted then clock_timestamp() else null end where id=p_id;
 elsif p_kind='activity' then update public.activities set deleted_at=case when p_deleted then clock_timestamp() else null end where id=p_id;
 else update public.comments set deleted_at=case when p_deleted then clock_timestamp() else null end where id=p_id;
 end if;
 insert into public.movements(trip_id,actor_id,action,entity_name) values(t,author_id,
  (case when p_deleted then 'eliminó ' else 'restauró ' end)||(case p_kind when 'place' then 'el lugar' when 'activity' then 'la propuesta' else 'su comentario en' end),label);
end $$;

-- Evitar duplicar el historial como una simple edicion de horario/lugar.
create or replace function public.track_changes() returns trigger language plpgsql security definer set search_path='' as $$
declare label text; verb text;
begin
 if tg_op='UPDATE' then
  if (to_jsonb(new)->>'deleted_at') is distinct from (to_jsonb(old)->>'deleted_at') then return new; end if;
 end if;
 if tg_table_name='activities' then label:=new.title; verb:=case when tg_op='INSERT' then 'propuso' else 'actualizó la actividad' end;
 elsif tg_table_name='places' then label:=new.name; verb:=case when tg_op='INSERT' then 'agregó un lugar' else 'editó un lugar' end;
 elsif tg_table_name='participations' then select title into label from public.activities where id=new.activity_id; verb:='respondió «'||new.status||'» a';
 elsif tg_table_name='comments' then select title into label from public.activities where id=new.activity_id; verb:='comentó en';
 else label:=new.title; verb:='actualizó un transporte o alojamiento'; end if;
 insert into public.movements(trip_id,actor_id,action,entity_name) values(new.trip_id,public.current_member_user_id(new.trip_id),verb,label);
 return new;
end $$;

-- Nadie, ni siquiera el organizador, recibe DELETE directo de estos registros.
-- Las columnas nuevas tampoco son editables directamente por el cliente.
revoke delete on public.places,public.activities,public.comments from anon,authenticated;
revoke update(deleted_at) on public.places from public,anon,authenticated;
revoke update(deleted_at) on public.activities from public,anon,authenticated;
revoke update(deleted_at) on public.comments from public,anon,authenticated;
revoke all on function public.set_own_content_deleted(text,uuid,boolean) from public,anon,authenticated;
grant execute on function public.set_own_content_deleted(text,uuid,boolean) to authenticated;
notify pgrst,'reload schema';


-- ===== 007_catalog_photos.sql =====
-- Fotos de lugares: generadas desde metadatos de Wikimedia Commons.
-- Actualizacion incremental. No volver a ejecutar el instalador completo.

alter table public.places add column if not exists photo_source_url text;
grant update(photo_source_url) on public.places to authenticated;

update public.places p set photo_url=v.url,photo_credit=v.credit,photo_license_url=v.license,photo_source_url=v.source
from (values
('madrid','Santiago Bernabéu','https://thumb.wikimedia.org/wikipedia/commons/thumb/6/63/Estadio_Santiago_Bernab%C3%A9u_%E2%80%94_Real_Madrid_Juvenil_A_-_Santiago_Wanderers_Sub-20_%28Intercontinental_Sub-20_2026%29_%E2%80%94_R%C3%A9cord_de_asistencia_en_un_partido_de_juveniles.jpg/960px-thumbnail.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Badefa · CC0','http://creativecommons.org/publicdomain/zero/1.0/deed.en','https://commons.wikimedia.org/wiki/File:Estadio_Santiago_Bernab%C3%A9u_%E2%80%94_Real_Madrid_Juvenil_A_-_Santiago_Wanderers_Sub-20_(Intercontinental_Sub-20_2026)_%E2%80%94_R%C3%A9cord_de_asistencia_en_un_partido_de_juveniles.jpg'),
('madrid','Museo del Prado','https://thumb.wikimedia.org/wikipedia/commons/thumb/6/68/Museo_del_Prado_2016_%2825185969599%29.jpg/960px-Museo_del_Prado_2016_%2825185969599%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Emilio J. Rodríguez Posada · CC BY-SA 2.0','https://creativecommons.org/licenses/by-sa/2.0','https://commons.wikimedia.org/wiki/File:Museo_del_Prado_2016_(25185969599).jpg'),
('madrid','Palacio Real','https://thumb.wikimedia.org/wikipedia/commons/thumb/9/9b/Palacio_Real_de_Madrid_Julio_2016_%28cropped%29.jpg/960px-Palacio_Real_de_Madrid_Julio_2016_%28cropped%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Tim Adams · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Palacio_Real_de_Madrid_Julio_2016_(cropped).jpg'),
('madrid','Parque del Retiro','https://thumb.wikimedia.org/wikipedia/commons/thumb/2/2b/MADRID_051116_MXALX_041.jpg/960px-MADRID_051116_MXALX_041.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Max Alexander / PromoMadrid · CC BY-SA 2.0','https://creativecommons.org/licenses/by-sa/2.0','https://commons.wikimedia.org/wiki/File:MADRID_051116_MXALX_041.jpg'),
('madrid','Puerta del Sol','https://thumb.wikimedia.org/wikipedia/commons/thumb/f/fb/2026-09-03_-_Puerta_del_Sol_in_Madrid_Spain.jpg/960px-2026-09-03_-_Puerta_del_Sol_in_Madrid_Spain.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','© Matt Joseph / https://mattj.io · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:2026-09-03_-_Puerta_del_Sol_in_Madrid_Spain.jpg'),
('madrid','Plaza Mayor','https://thumb.wikimedia.org/wikipedia/commons/thumb/d/d2/Madrid_Plaza_Mayor_%2848733706273%29.jpg/960px-Madrid_Plaza_Mayor_%2848733706273%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Jorge Franganillo · CC BY 2.0','https://creativecommons.org/licenses/by/2.0','https://commons.wikimedia.org/wiki/File:Madrid_Plaza_Mayor_(48733706273).jpg'),
('madrid','Gran Vía','https://thumb.wikimedia.org/wikipedia/commons/thumb/9/92/Gran_V%C3%ADa_%28Madrid%29_1.jpg/960px-Gran_V%C3%ADa_%28Madrid%29_1.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Felipe Gabaldón · CC BY 2.0','https://creativecommons.org/licenses/by/2.0','https://commons.wikimedia.org/wiki/File:Gran_V%C3%ADa_(Madrid)_1.jpg'),
('madrid','Templo de Debod','https://thumb.wikimedia.org/wikipedia/commons/thumb/c/cc/2026-09-03_-_Temple_of_Debod_in_Madrid_Spain_01.jpg/960px-2026-09-03_-_Temple_of_Debod_in_Madrid_Spain_01.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','© Matt Joseph / https://mattj.io · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:2026-09-03_-_Temple_of_Debod_in_Madrid_Spain_01.jpg'),
('madrid','Museo Reina Sofía','https://thumb.wikimedia.org/wikipedia/commons/thumb/d/da/Lunar_Bird_by_Joan_Mir%C3%B3_in_the_Patio_of_the_Reina_Sof%C3%ADa_National_Art_Center_Museum.jpg/960px-Lunar_Bird_by_Joan_Mir%C3%B3_in_the_Patio_of_the_Reina_Sof%C3%ADa_National_Art_Center_Museum.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Ввласенко · CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0','https://commons.wikimedia.org/wiki/File:Lunar_Bird_by_Joan_Mir%C3%B3_in_the_Patio_of_the_Reina_Sof%C3%ADa_National_Art_Center_Museum.jpg'),
('madrid','Museo Thyssen-Bornemisza','https://thumb.wikimedia.org/wikipedia/commons/thumb/5/5c/Site_of_the_Retiro_and_the_Prado_in_Madrid_49_%2829684554308%29.jpg/960px-Site_of_the_Retiro_and_the_Prado_in_Madrid_49_%2829684554308%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Kyle Magnuson from Los Angeles, United States · CC BY 2.0','https://creativecommons.org/licenses/by/2.0','https://commons.wikimedia.org/wiki/File:Site_of_the_Retiro_and_the_Prado_in_Madrid_49_(29684554308).jpg'),
('madrid','Puerta de Alcalá','https://thumb.wikimedia.org/wikipedia/commons/thumb/0/06/Puerta_de_Alcal%C3%A1_2025.jpg/960px-Puerta_de_Alcal%C3%A1_2025.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Fernando Pascullo · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Puerta_de_Alcal%C3%A1_2025.jpg'),
('madrid','Plaza de Cibeles','https://thumb.wikimedia.org/wikipedia/commons/thumb/a/aa/Cibeles_desde_el_Ayuntamiento_%28Madrid%29_%2814203354114%29.jpg/960px-Cibeles_desde_el_Ayuntamiento_%28Madrid%29_%2814203354114%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Miguel Diaz from Boadilla del Monte, España-Spain · CC BY-SA 2.0','https://creativecommons.org/licenses/by-sa/2.0','https://commons.wikimedia.org/wiki/File:Cibeles_desde_el_Ayuntamiento_(Madrid)_(14203354114).jpg'),
('madrid','Catedral de la Almudena','https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c1/Almudena_2022_-_overview.jpg/960px-Almudena_2022_-_overview.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Fernando · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Almudena_2022_-_overview.jpg'),
('madrid','Barrio de las Letras','https://thumb.wikimedia.org/wikipedia/commons/thumb/a/a3/Barrio_de_las_Letras_%28Madrid%29_01.jpg/960px-Barrio_de_las_Letras_%28Madrid%29_01.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Jorge Láscar · CC BY-SA 2.0','https://creativecommons.org/licenses/by-sa/2.0','https://commons.wikimedia.org/wiki/File:Barrio_de_las_Letras_(Madrid)_01.jpg'),
('madrid','La Latina','https://thumb.wikimedia.org/wikipedia/commons/thumb/d/d4/StreetScene_LaLatina_district_Madrid_uncropped.jpg/960px-StreetScene_LaLatina_district_Madrid_uncropped.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Håkan Svensson (Xauxa) · CC BY 2.5','https://creativecommons.org/licenses/by/2.5','https://commons.wikimedia.org/wiki/File:StreetScene_LaLatina_district_Madrid_uncropped.jpg'),
('madrid','Mercado de San Miguel','https://thumb.wikimedia.org/wikipedia/commons/thumb/b/b3/Mercado_de_San_Miguel_2025.jpg/960px-Mercado_de_San_Miguel_2025.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Fernando · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Mercado_de_San_Miguel_2025.jpg'),
('madrid','El Rastro','https://upload.wikimedia.org/wikipedia/commons/4/46/RastroinMadrid.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail_unscaled','Msoltanolkotabii · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:RastroinMadrid.jpg'),
('madrid','Jardines de Sabatini','https://thumb.wikimedia.org/wikipedia/commons/thumb/d/d2/Palacio_Real%2C_Madrid%2C_Espa%C3%B1a%2C_2014-12-27%2C_DD_09.JPG/960px-Palacio_Real%2C_Madrid%2C_Espa%C3%B1a%2C_2014-12-27%2C_DD_09.JPG?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Diego Delso · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Palacio_Real,_Madrid,_Espa%C3%B1a,_2014-12-27,_DD_09.JPG'),
('madrid','Madrid Río','https://thumb.wikimedia.org/wikipedia/commons/thumb/c/cd/Madrid_in_May_2017_64_edited.jpg/960px-Madrid_in_May_2017_64_edited.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Nicolas Vigier · CC0','http://creativecommons.org/publicdomain/zero/1.0/deed.en','https://commons.wikimedia.org/wiki/File:Madrid_in_May_2017_64_edited.jpg'),
('madrid','Real Jardín Botánico','https://thumb.wikimedia.org/wikipedia/commons/thumb/e/ee/Puerta_de_Murillo%2C_Real_Jard%C3%ADn_Bot%C3%A1nico_de_Madrid.jpg/960px-Puerta_de_Murillo%2C_Real_Jard%C3%ADn_Bot%C3%A1nico_de_Madrid.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','A. Barra · CC BY-SA 3.0','http://creativecommons.org/licenses/by-sa/3.0/','https://commons.wikimedia.org/wiki/File:Puerta_de_Murillo,_Real_Jard%C3%ADn_Bot%C3%A1nico_de_Madrid.jpg'),
('barcelona','Sagrada Familia','https://thumb.wikimedia.org/wikipedia/commons/thumb/e/ef/SF_maig_2_cropped.jpg/960px-SF_maig_2_cropped.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Canaan · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:SF_maig_2_cropped.jpg'),
('barcelona','Camp Nou','https://thumb.wikimedia.org/wikipedia/commons/thumb/a/ad/Camp_Nou_aerial.jpg/960px-Camp_Nou_aerial.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Oh-Barcelona.com from Barcelona, Spain · CC BY 2.0','https://creativecommons.org/licenses/by/2.0','https://commons.wikimedia.org/wiki/File:Camp_Nou_aerial.jpg'),
('barcelona','Parque Güell','https://thumb.wikimedia.org/wikipedia/commons/thumb/3/33/Parc_guell_-_panoramio.jpg/960px-Parc_guell_-_panoramio.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','essetefano · CC BY 3.0','https://creativecommons.org/licenses/by/3.0','https://commons.wikimedia.org/wiki/File:Parc_guell_-_panoramio.jpg'),
('barcelona','Casa Batlló','https://thumb.wikimedia.org/wikipedia/commons/thumb/b/bf/Casa_Batllo_Overview_Barcelona_Spain_cut.jpg/960px-Casa_Batllo_Overview_Barcelona_Spain_cut.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','ChristianSchd · CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0','https://commons.wikimedia.org/wiki/File:Casa_Batllo_Overview_Barcelona_Spain_cut.jpg'),
('barcelona','La Pedrera — Casa Milà','https://thumb.wikimedia.org/wikipedia/commons/thumb/d/de/Casa_Mil%C3%A0%2C_general_view.jpg/960px-Casa_Mil%C3%A0%2C_general_view.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Thomas Ledl · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Casa_Mil%C3%A0,_general_view.jpg'),
('barcelona','Barrio Gótico','https://upload.wikimedia.org/wikipedia/commons/6/6d/Barcelona_-_Carrer_del_Bisbe.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail_unscaled','Llull · CC BY-SA 2.0','https://creativecommons.org/licenses/by-sa/2.0','https://commons.wikimedia.org/wiki/File:Barcelona_-_Carrer_del_Bisbe.jpg'),
('barcelona','La Rambla','https://thumb.wikimedia.org/wikipedia/commons/thumb/d/db/La_Rambla_%28Barcelona%2C_Spain%29_on_a_sunny_day.jpg/960px-La_Rambla_%28Barcelona%2C_Spain%29_on_a_sunny_day.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Maxpeiron · CC0','http://creativecommons.org/publicdomain/zero/1.0/deed.en','https://commons.wikimedia.org/wiki/File:La_Rambla_(Barcelona,_Spain)_on_a_sunny_day.jpg'),
('barcelona','Mercado de la Boquería','https://thumb.wikimedia.org/wikipedia/commons/thumb/9/96/Barcelona_-_Mercat_de_Sant_Josep_%28la_Boqueria%29_-_Entrance.jpg/960px-Barcelona_-_Mercat_de_Sant_Josep_%28la_Boqueria%29_-_Entrance.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Didier Descouens · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Barcelona_-_Mercat_de_Sant_Josep_(la_Boqueria)_-_Entrance.jpg'),
('barcelona','Catedral de Barcelona','https://thumb.wikimedia.org/wikipedia/commons/thumb/6/63/Barcelona_Cathedral_Saint_Eulalia.jpg/960px-Barcelona_Cathedral_Saint_Eulalia.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Fernando · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Barcelona_Cathedral_Saint_Eulalia.jpg'),
('barcelona','Santa Maria del Mar','https://thumb.wikimedia.org/wikipedia/commons/thumb/f/f8/Santa_Maria_del_Mar%2C_Barcelona_05.jpg/960px-Santa_Maria_del_Mar%2C_Barcelona_05.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Kent Wang · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Santa_Maria_del_Mar,_Barcelona_05.jpg'),
('barcelona','Museo Picasso','https://thumb.wikimedia.org/wikipedia/commons/thumb/0/0b/Museu_Picasso_Barcelona.JPG/960px-Museu_Picasso_Barcelona.JPG?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','No machine-readable author provided. 1997 assumed (based on copyright claims). · CC BY-SA 3.0','http://creativecommons.org/licenses/by-sa/3.0/','https://commons.wikimedia.org/wiki/File:Museu_Picasso_Barcelona.JPG'),
('barcelona','Museu Nacional d''Art de Catalunya','https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c7/Museu_nacional_d%27art_de_catalunya_2.jpg/960px-Museu_nacional_d%27art_de_catalunya_2.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Jvhertum · CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0','https://commons.wikimedia.org/wiki/File:Museu_nacional_d%27art_de_catalunya_2.jpg'),
('barcelona','Fundació Joan Miró','https://thumb.wikimedia.org/wikipedia/commons/thumb/9/9e/Joan_Mir%C3%B3_i_l%27Objecte_2016.jpg/960px-Joan_Mir%C3%B3_i_l%27Objecte_2016.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Kippelboy · CC0','http://creativecommons.org/publicdomain/zero/1.0/deed.en','https://commons.wikimedia.org/wiki/File:Joan_Mir%C3%B3_i_l%27Objecte_2016.jpg'),
('barcelona','Montjuïc','https://thumb.wikimedia.org/wikipedia/commons/thumb/d/d7/Fale_-_Spain_-_Barcelona_-_8.jpg/960px-Fale_-_Spain_-_Barcelona_-_8.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Fabio Alessandro Locati · CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0','https://commons.wikimedia.org/wiki/File:Fale_-_Spain_-_Barcelona_-_8.jpg'),
('barcelona','Parc de la Ciutadella','https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e4/Ciutadella_Park_fountain.jpg/960px-Ciutadella_Park_fountain.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Bernard Gagnon · CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0','https://commons.wikimedia.org/wiki/File:Ciutadella_Park_fountain.jpg'),
('barcelona','La Barceloneta','https://thumb.wikimedia.org/wikipedia/commons/thumb/7/77/Beach%2C_Barcelona_%28P1170713%29.jpg/960px-Beach%2C_Barcelona_%28P1170713%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Matti Blume · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0/deed.en','https://commons.wikimedia.org/wiki/File:Beach,_Barcelona_(P1170713).jpg'),
('barcelona','Palau de la Música Catalana','https://thumb.wikimedia.org/wikipedia/commons/thumb/4/4e/Palau_de_la_Musica_May_2026-4.jpg/960px-Palau_de_la_Musica_May_2026-4.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Alvesgaspar · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Palau_de_la_Musica_May_2026-4.jpg'),
('barcelona','Recinte Modernista de Sant Pau','https://thumb.wikimedia.org/wikipedia/commons/thumb/b/b7/Hospital_Sant_Pau%2C_main_facade.jpg/960px-Hospital_Sant_Pau%2C_main_facade.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Thomas Ledl · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Hospital_Sant_Pau,_main_facade.jpg'),
('barcelona','Passeig de Gràcia','https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e3/Via_Barcelona_Casa_Mil%C3%A0.JPG/960px-Via_Barcelona_Casa_Mil%C3%A0.JPG?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','I, Andrew · CC BY-SA 3.0','http://creativecommons.org/licenses/by-sa/3.0/','https://commons.wikimedia.org/wiki/File:Via_Barcelona_Casa_Mil%C3%A0.JPG'),
('barcelona','Tibidabo','https://thumb.wikimedia.org/wikipedia/commons/thumb/2/26/TibidaboBlocks.jpg/960px-TibidaboBlocks.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Bigtime Boy · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:TibidaboBlocks.jpg'),
('paris','Torre Eiffel','https://thumb.wikimedia.org/wikipedia/commons/thumb/8/85/Tour_Eiffel_Wikimedia_Commons_%28cropped%29.jpg/960px-Tour_Eiffel_Wikimedia_Commons_%28cropped%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Benh LIEU SONG · Public domain','https://commons.wikimedia.org/wiki/File:Tour_Eiffel_Wikimedia_Commons_(cropped).jpg','https://commons.wikimedia.org/wiki/File:Tour_Eiffel_Wikimedia_Commons_(cropped).jpg'),
('paris','Museo del Louvre','https://thumb.wikimedia.org/wikipedia/commons/thumb/6/66/Louvre_Museum_Wikimedia_Commons.jpg/960px-Louvre_Museum_Wikimedia_Commons.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Benh LIEU SONG ( Flickr ) · CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0','https://commons.wikimedia.org/wiki/File:Louvre_Museum_Wikimedia_Commons.jpg'),
('paris','Arco del Triunfo','https://thumb.wikimedia.org/wikipedia/commons/thumb/1/1a/Arc_de_Triomphe_-_Ao%C3%BBt_2026.jpg/960px-Arc_de_Triomphe_-_Ao%C3%BBt_2026.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','ZeusUpsistos · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Arc_de_Triomphe_-_Ao%C3%BBt_2026.jpg'),
('paris','Notre-Dame','https://thumb.wikimedia.org/wikipedia/commons/thumb/f/f7/Notre-Dame_de_Paris%2C_4_October_2017.jpg/960px-Notre-Dame_de_Paris%2C_4_October_2017.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Ali Sabbagh · CC0','http://creativecommons.org/publicdomain/zero/1.0/deed.en','https://commons.wikimedia.org/wiki/File:Notre-Dame_de_Paris,_4_October_2017.jpg'),
('paris','Montmartre','https://thumb.wikimedia.org/wikipedia/commons/thumb/0/00/Street_Scene_in_Montmartre%2C_Paris_May_2013.jpg/960px-Street_Scene_in_Montmartre%2C_Paris_May_2013.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Ed Ogle · CC BY 2.0','https://creativecommons.org/licenses/by/2.0','https://commons.wikimedia.org/wiki/File:Street_Scene_in_Montmartre,_Paris_May_2013.jpg'),
('paris','Basílica del Sacré-Cœur','https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c5/Le_sacre_coeur.jpg/960px-Le_sacre_coeur.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Tonchino · CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0','https://commons.wikimedia.org/wiki/File:Le_sacre_coeur.jpg'),
('paris','Museo de Orsay','https://thumb.wikimedia.org/wikipedia/commons/thumb/7/7c/Mus%C3%A9e_d%27Orsay%2C_North-West_view%2C_Paris_7e_140402.jpg/960px-Mus%C3%A9e_d%27Orsay%2C_North-West_view%2C_Paris_7e_140402.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Daniel Vorndran / DXR · CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0','https://commons.wikimedia.org/wiki/File:Mus%C3%A9e_d%27Orsay,_North-West_view,_Paris_7e_140402.jpg'),
('paris','Palacio de Versalles','https://thumb.wikimedia.org/wikipedia/commons/thumb/b/b2/Versailles_Palace_%28FRA%29_%E2%80%93_Equestrian_Olympic_Venue.jpg/960px-Versailles_Palace_%28FRA%29_%E2%80%93_Equestrian_Olympic_Venue.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','ToucanWings · CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0','https://commons.wikimedia.org/wiki/File:Versailles_Palace_(FRA)_%E2%80%93_Equestrian_Olympic_Venue.jpg'),
('paris','Sainte-Chapelle','https://thumb.wikimedia.org/wikipedia/commons/thumb/7/70/Sainte_Chapelle_-_Upper_level_1.jpg/960px-Sainte_Chapelle_-_Upper_level_1.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Didier B ( Sam67fr ) · CC BY-SA 2.5','https://creativecommons.org/licenses/by-sa/2.5','https://commons.wikimedia.org/wiki/File:Sainte_Chapelle_-_Upper_level_1.jpg'),
('paris','Jardines de Luxemburgo','https://thumb.wikimedia.org/wikipedia/commons/thumb/9/92/LuxembourgMontparnasse.JPG/960px-LuxembourgMontparnasse.JPG?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Kirua · Public domain','https://commons.wikimedia.org/wiki/File:LuxembourgMontparnasse.JPG','https://commons.wikimedia.org/wiki/File:LuxembourgMontparnasse.JPG'),
('paris','Jardín de las Tullerías','https://thumb.wikimedia.org/wikipedia/commons/thumb/4/43/Crowd_in_the_Jardin_des_Tuileries%2C_Paris_July_2014.jpg/960px-Crowd_in_the_Jardin_des_Tuileries%2C_Paris_July_2014.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Guilhem Vellut from Tokyo, Japan · CC BY 2.0','https://creativecommons.org/licenses/by/2.0','https://commons.wikimedia.org/wiki/File:Crowd_in_the_Jardin_des_Tuileries,_Paris_July_2014.jpg'),
('paris','Campos Elíseos','https://thumb.wikimedia.org/wikipedia/commons/thumb/6/6d/Avenue_des_Champs-%C3%89lys%C3%A9es_July_24%2C_2009_N1.jpg/960px-Avenue_des_Champs-%C3%89lys%C3%A9es_July_24%2C_2009_N1.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Josh Hallett · CC BY-SA 2.0','https://creativecommons.org/licenses/by-sa/2.0','https://commons.wikimedia.org/wiki/File:Avenue_des_Champs-%C3%89lys%C3%A9es_July_24,_2009_N1.jpg'),
('paris','Le Marais','https://thumb.wikimedia.org/wikipedia/commons/thumb/7/7e/H%C3%B4tel_H%C3%A9rouet%2C_Le_Marais%2C_Paris_May_2017.jpg/960px-H%C3%B4tel_H%C3%A9rouet%2C_Le_Marais%2C_Paris_May_2017.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Guilhem Vellut from Paris, France · CC BY 2.0','https://creativecommons.org/licenses/by/2.0','https://commons.wikimedia.org/wiki/File:H%C3%B4tel_H%C3%A9rouet,_Le_Marais,_Paris_May_2017.jpg'),
('paris','Barrio Latino','https://thumb.wikimedia.org/wikipedia/commons/thumb/4/46/P1300734_Paris_V_place_de_la_Sorbonne_rwk.jpg/960px-P1300734_Paris_V_place_de_la_Sorbonne_rwk.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Mbzt · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:P1300734_Paris_V_place_de_la_Sorbonne_rwk.jpg'),
('paris','Panteón de París','https://thumb.wikimedia.org/wikipedia/commons/thumb/8/80/Pantheon_of_Paris_007.JPG/960px-Pantheon_of_Paris_007.JPG?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Moonik · CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0','https://commons.wikimedia.org/wiki/File:Pantheon_of_Paris_007.JPG'),
('paris','Ópera Garnier','https://thumb.wikimedia.org/wikipedia/commons/thumb/d/dc/Paris_Opera_full_frontal_architecture%2C_May_2009.jpg/960px-Paris_Opera_full_frontal_architecture%2C_May_2009.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Peter Rivera · CC BY 2.0','https://creativecommons.org/licenses/by/2.0','https://commons.wikimedia.org/wiki/File:Paris_Opera_full_frontal_architecture,_May_2009.jpg'),
('paris','Museo de la Orangerie','https://thumb.wikimedia.org/wikipedia/commons/thumb/b/bb/Mus%C3%A9e_de_l%E2%80%99Orangerie_exterior.JPG/960px-Mus%C3%A9e_de_l%E2%80%99Orangerie_exterior.JPG?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Homonihilis · CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0','https://commons.wikimedia.org/wiki/File:Mus%C3%A9e_de_l%E2%80%99Orangerie_exterior.JPG'),
('paris','Place des Vosges','https://thumb.wikimedia.org/wikipedia/commons/thumb/3/3d/Place_des_Vosges_vue_a%C3%A9rienne.png/960px-Place_des_Vosges_vue_a%C3%A9rienne.png?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Des Racines et des Ailes · CC BY 3.0','https://creativecommons.org/licenses/by/3.0','https://commons.wikimedia.org/wiki/File:Place_des_Vosges_vue_a%C3%A9rienne.png'),
('paris','Pont Neuf','https://thumb.wikimedia.org/wikipedia/commons/thumb/9/9e/The_western_sides_of_the_%C3%8Ele_de_la_Cit%C3%A9_and_the_Pont_Neuf%2C_14_July_2008.jpg/960px-The_western_sides_of_the_%C3%8Ele_de_la_Cit%C3%A9_and_the_Pont_Neuf%2C_14_July_2008.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Rmrfstar · CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0','https://commons.wikimedia.org/wiki/File:The_western_sides_of_the_%C3%8Ele_de_la_Cit%C3%A9_and_the_Pont_Neuf,_14_July_2008.jpg'),
('paris','Paseo junto al Sena','https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c3/Parc_Rives_de_Seine_%40_Seine_%40_Paris_%2833789950794%29.jpg/960px-Parc_Rives_de_Seine_%40_Seine_%40_Paris_%2833789950794%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Guilhem Vellut from Paris, France · CC BY 2.0','https://creativecommons.org/licenses/by/2.0','https://commons.wikimedia.org/wiki/File:Parc_Rives_de_Seine_@_Seine_@_Paris_(33789950794).jpg'),
('roma','Coliseo','https://thumb.wikimedia.org/wikipedia/commons/thumb/d/de/Colosseo_2020.jpg/960px-Colosseo_2020.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','FeaturedPics · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Colosseo_2020.jpg'),
('roma','Foro Romano y Palatino','https://thumb.wikimedia.org/wikipedia/commons/thumb/6/6a/Foro_Romano_Musei_Capitolini_Roma.jpg/960px-Foro_Romano_Musei_Capitolini_Roma.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','This Photo was taken by Wolfgang Moroder . Feel free to use my photos, but please mention me as the author and send me a message . This image is not in the public domain . Please respect the copyright protection. It may only be used according to the rules mentioned here. This specifically excludes use in social media , if applicable terms of the licenses listed here are not appropriate. Please do not upload an updated image here without consultation with the Author. The author would like to make corrections only at his own source. This ensures that the changes are preserved. Please if you think that any changes should be required, please inform the author. Otherwise you can upload a new image with a new name. Please use one of the templates derivative or extract . · CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0','https://commons.wikimedia.org/wiki/File:Foro_Romano_Musei_Capitolini_Roma.jpg'),
('roma','Fontana di Trevi','https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c7/Trevi_Fountain_-_Roma.jpg/960px-Trevi_Fountain_-_Roma.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','NikonZ7II · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Trevi_Fountain_-_Roma.jpg'),
('roma','Panteón','https://thumb.wikimedia.org/wikipedia/commons/thumb/7/7b/Pantheon_%28Rome%29_-_Right_side_and_front.jpg/960px-Pantheon_%28Rome%29_-_Right_side_and_front.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','NikonZ7II · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Pantheon_(Rome)_-_Right_side_and_front.jpg'),
('roma','Museos Vaticanos y Capilla Sixtina','https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e8/Vatican_Museums_Spiral_Staircase_Looking_Up_2012.jpg/960px-Vatican_Museums_Spiral_Staircase_Looking_Up_2012.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','© User:Colin / Wikimedia Commons · CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0','https://commons.wikimedia.org/wiki/File:Vatican_Museums_Spiral_Staircase_Looking_Up_2012.jpg'),
('roma','Basílica de San Pedro','https://thumb.wikimedia.org/wikipedia/commons/thumb/f/f5/Basilica_di_San_Pietro_in_Vaticano_September_2015-1a.jpg/960px-Basilica_di_San_Pietro_in_Vaticano_September_2015-1a.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Alvesgaspar · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Basilica_di_San_Pietro_in_Vaticano_September_2015-1a.jpg'),
('roma','Castel Sant''Angelo','https://thumb.wikimedia.org/wikipedia/commons/thumb/5/57/Castel_Sant%27Angelo_at_Night.jpg/960px-Castel_Sant%27Angelo_at_Night.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Livioandronico2013 · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Castel_Sant%27Angelo_at_Night.jpg'),
('roma','Piazza Navona','https://thumb.wikimedia.org/wikipedia/commons/thumb/0/08/Piazza_Navona_%28Rome%29_at_night.jpg/960px-Piazza_Navona_%28Rome%29_at_night.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','NikonZ7II · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Piazza_Navona_(Rome)_at_night.jpg'),
('roma','Piazza di Spagna','https://thumb.wikimedia.org/wikipedia/commons/thumb/4/48/Piazza_di_Spagna.jpg/960px-Piazza_di_Spagna.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Sergey Smirnov · CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0','https://commons.wikimedia.org/wiki/File:Piazza_di_Spagna.jpg'),
('roma','Villa Borghese','https://thumb.wikimedia.org/wikipedia/commons/thumb/f/f9/Ingresso_monumentale_di_Villa_Borghese_a_Roma_su_piazzale_Flaminio_2018-02.jpg/960px-Ingresso_monumentale_di_Villa_Borghese_a_Roma_su_piazzale_Flaminio_2018-02.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Oursana · CC0','http://creativecommons.org/publicdomain/zero/1.0/deed.en','https://commons.wikimedia.org/wiki/File:Ingresso_monumentale_di_Villa_Borghese_a_Roma_su_piazzale_Flaminio_2018-02.jpg'),
('roma','Galería Borghese','https://thumb.wikimedia.org/wikipedia/commons/thumb/5/5d/Galleria_borghese_facade.jpg/960px-Galleria_borghese_facade.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','I, Alejo2083 · CC BY-SA 3.0','http://creativecommons.org/licenses/by-sa/3.0/','https://commons.wikimedia.org/wiki/File:Galleria_borghese_facade.jpg'),
('roma','Museos Capitolinos','https://thumb.wikimedia.org/wikipedia/commons/thumb/3/34/0_Cordonata_-_Dioscuri_-_Palazzo_Senatorio.JPG/960px-0_Cordonata_-_Dioscuri_-_Palazzo_Senatorio.JPG?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Jean-Pol GRANDMONT · CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0','https://commons.wikimedia.org/wiki/File:0_Cordonata_-_Dioscuri_-_Palazzo_Senatorio.JPG'),
('roma','Piazza del Campidoglio','https://thumb.wikimedia.org/wikipedia/commons/thumb/3/36/Piazza_del_Campidoglio_2015.jpg/960px-Piazza_del_Campidoglio_2015.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Kameister · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Piazza_del_Campidoglio_2015.jpg'),
('roma','Trastevere','https://thumb.wikimedia.org/wikipedia/commons/thumb/d/de/Santa_Maria_in_Trastevere_fountain.jpg/960px-Santa_Maria_in_Trastevere_fountain.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Jensens · Public domain','https://commons.wikimedia.org/wiki/File:Santa_Maria_in_Trastevere_fountain.jpg','https://commons.wikimedia.org/wiki/File:Santa_Maria_in_Trastevere_fountain.jpg'),
('roma','Campo de'' Fiori','https://thumb.wikimedia.org/wikipedia/commons/thumb/3/37/Campo_dei_Fiori.jpg/960px-Campo_dei_Fiori.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Myrabella · CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0','https://commons.wikimedia.org/wiki/File:Campo_dei_Fiori.jpg'),
('roma','Piazza del Popolo','https://thumb.wikimedia.org/wikipedia/commons/thumb/6/6c/Piazza_del_Popolo%2C_Roma_%28Rome%29.jpg/960px-Piazza_del_Popolo%2C_Roma_%28Rome%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Apaleutos25 · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Piazza_del_Popolo,_Roma_(Rome).jpg'),
('roma','Circo Máximo','https://thumb.wikimedia.org/wikipedia/commons/thumb/e/eb/CircusMaximusSO.jpg/960px-CircusMaximusSO.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Rabax63 · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:CircusMaximusSO.jpg'),
('roma','Gianicolo','https://thumb.wikimedia.org/wikipedia/commons/thumb/e/ee/Panorama_di_Roma.jpg/960px-Panorama_di_Roma.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Dv2024 · CC0','http://creativecommons.org/publicdomain/zero/1.0/deed.en','https://commons.wikimedia.org/wiki/File:Panorama_di_Roma.jpg'),
('roma','Puente Sant''Angelo','https://thumb.wikimedia.org/wikipedia/commons/thumb/8/84/Sant%27Angelo_bridge%2C_dusk%2C_Rome%2C_Italy.jpg/960px-Sant%27Angelo_bridge%2C_dusk%2C_Rome%2C_Italy.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Jebulon · CC0','http://creativecommons.org/publicdomain/zero/1.0/deed.en','https://commons.wikimedia.org/wiki/File:Sant%27Angelo_bridge,_dusk,_Rome,_Italy.jpg'),
('roma','Santa Maria Maggiore','https://thumb.wikimedia.org/wikipedia/commons/thumb/8/84/Basilica_di_Santa_Maria_Maggiore_-_Roma.jpg/960px-Basilica_di_Santa_Maria_Maggiore_-_Roma.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','NikonZ7II · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Basilica_di_Santa_Maria_Maggiore_-_Roma.jpg'),
('florencia','Galería de la Academia — David de Miguel Ángel','https://thumb.wikimedia.org/wikipedia/commons/thumb/d/d5/David_at_the_Galleria_dell%27Accademia_%2861351%29.jpg/960px-David_at_the_Galleria_dell%27Accademia_%2861351%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Rhododendrites · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:David_at_the_Galleria_dell%27Accademia_(61351).jpg'),
('florencia','Catedral de Santa María del Fiore','https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c7/Cattedrale_di_Santa_Maria_del_Fiore_%E2%80%93_Il_Duomo_di_Firenze.jpg/960px-Cattedrale_di_Santa_Maria_del_Fiore_%E2%80%93_Il_Duomo_di_Firenze.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Gary Campbell-Hall · CC BY 2.0','https://creativecommons.org/licenses/by/2.0','https://commons.wikimedia.org/wiki/File:Cattedrale_di_Santa_Maria_del_Fiore_%E2%80%93_Il_Duomo_di_Firenze.jpg'),
('florencia','Galería Uffizi','https://thumb.wikimedia.org/wikipedia/commons/thumb/d/d7/Florence%2C_Italy_-_panoramio_%28125%29.jpg/960px-Florence%2C_Italy_-_panoramio_%28125%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Arek N. · CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0','https://commons.wikimedia.org/wiki/File:Florence,_Italy_-_panoramio_(125).jpg'),
('florencia','Ponte Vecchio','https://thumb.wikimedia.org/wikipedia/commons/thumb/7/7d/Ponte_Vecchio_from_Ponte_alle_Grazie.jpg/960px-Ponte_Vecchio_from_Ponte_alle_Grazie.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Ingo Mehling · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Ponte_Vecchio_from_Ponte_alle_Grazie.jpg'),
('florencia','Piazzale Michelangelo','https://thumb.wikimedia.org/wikipedia/commons/thumb/9/99/Vista_de_Florencia_desde_Piazzale_Michelangelo%2C_Italia%2C_2022-09-18%2C_DD_212-214_HDR.jpg/960px-Vista_de_Florencia_desde_Piazzale_Michelangelo%2C_Italia%2C_2022-09-18%2C_DD_212-214_HDR.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Diego Delso · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Vista_de_Florencia_desde_Piazzale_Michelangelo,_Italia,_2022-09-18,_DD_212-214_HDR.jpg'),
('florencia','Palazzo Vecchio','https://thumb.wikimedia.org/wikipedia/commons/thumb/b/b3/Piazza_della_signoria%2C_palazzo_vecchio%2C_veduta_01.jpg/960px-Piazza_della_signoria%2C_palazzo_vecchio%2C_veduta_01.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Francesco Bini · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Piazza_della_signoria,_palazzo_vecchio,_veduta_01.jpg'),
('florencia','Piazza della Signoria','https://thumb.wikimedia.org/wikipedia/commons/thumb/e/eb/Piazza_Signoria_-_Firenze.jpg/960px-Piazza_Signoria_-_Firenze.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Zolli · CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0','https://commons.wikimedia.org/wiki/File:Piazza_Signoria_-_Firenze.jpg'),
('florencia','Palazzo Pitti','https://thumb.wikimedia.org/wikipedia/commons/thumb/6/6a/Palazzo_Pitti_nel_tardo_pomeriggio.jpg/960px-Palazzo_Pitti_nel_tardo_pomeriggio.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Almaak at Italian Wikipedia · CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0','https://commons.wikimedia.org/wiki/File:Palazzo_Pitti_nel_tardo_pomeriggio.jpg'),
('florencia','Jardines de Boboli','https://thumb.wikimedia.org/wikipedia/commons/thumb/7/7e/Jard%C3%ADn_de_B%C3%B3boli%2C_Florencia%2C_Italia%2C_2022-09-19%2C_DD_26.jpg/960px-Jard%C3%ADn_de_B%C3%B3boli%2C_Florencia%2C_Italia%2C_2022-09-19%2C_DD_26.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Diego Delso · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Jard%C3%ADn_de_B%C3%B3boli,_Florencia,_Italia,_2022-09-19,_DD_26.jpg'),
('florencia','Basílica de Santa Croce','https://thumb.wikimedia.org/wikipedia/commons/thumb/4/4d/Bas%C3%ADlica_de_la_Santa_Cruz%2C_Florencia%2C_Italia%2C_2022-09-18%2C_DD_95.jpg/960px-Bas%C3%ADlica_de_la_Santa_Cruz%2C_Florencia%2C_Italia%2C_2022-09-18%2C_DD_95.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Diego Delso · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Bas%C3%ADlica_de_la_Santa_Cruz,_Florencia,_Italia,_2022-09-18,_DD_95.jpg'),
('florencia','Santa Maria Novella','https://thumb.wikimedia.org/wikipedia/commons/thumb/8/89/Florence%2C_Santa_Maria_Novella%2C_facade.jpg/960px-Florence%2C_Santa_Maria_Novella%2C_facade.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Armin Kleiner · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Florence,_Santa_Maria_Novella,_facade.jpg'),
('florencia','Baptisterio de San Giovanni','https://thumb.wikimedia.org/wikipedia/commons/thumb/d/d6/Baptistery%2C_Florence.jpg/960px-Baptistery%2C_Florence.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Bradley Weber · CC BY 2.0','https://creativecommons.org/licenses/by/2.0','https://commons.wikimedia.org/wiki/File:Baptistery,_Florence.jpg'),
('florencia','Campanile de Giotto','https://thumb.wikimedia.org/wikipedia/commons/thumb/6/69/CampanileGiotto-01.jpg/960px-CampanileGiotto-01.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Thermos · CC BY-SA 2.5','https://creativecommons.org/licenses/by-sa/2.5','https://commons.wikimedia.org/wiki/File:CampanileGiotto-01.jpg'),
('florencia','Cúpula de Brunelleschi','https://thumb.wikimedia.org/wikipedia/commons/thumb/2/22/Florence%2C_Italy%2C_Brunelleschi%27s_Dome_of_Florence_Cathedral.jpg/960px-Florence%2C_Italy%2C_Brunelleschi%27s_Dome_of_Florence_Cathedral.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','© Vyacheslav Argenberg / http://www.vascoplanet.com/ · CC BY 4.0','https://creativecommons.org/licenses/by/4.0','https://commons.wikimedia.org/wiki/File:Florence,_Italy,_Brunelleschi%27s_Dome_of_Florence_Cathedral.jpg'),
('florencia','Museo dell''Opera del Duomo','https://thumb.wikimedia.org/wikipedia/commons/thumb/d/d6/Dommuseum_Florenz_%28Museo_dell%27Opera_del_Duomo%29.jpg/960px-Dommuseum_Florenz_%28Museo_dell%27Opera_del_Duomo%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Ricardalovesmonuments · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Dommuseum_Florenz_(Museo_dell%27Opera_del_Duomo).jpg'),
('florencia','Basílica de San Lorenzo','https://thumb.wikimedia.org/wikipedia/commons/thumb/1/18/Firenze_Basilica_di_San_Lorenzo_Esterno_Lato_Nord_1.jpg/960px-Firenze_Basilica_di_San_Lorenzo_Esterno_Lato_Nord_1.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Zairon · CC BY 4.0','https://creativecommons.org/licenses/by/4.0','https://commons.wikimedia.org/wiki/File:Firenze_Basilica_di_San_Lorenzo_Esterno_Lato_Nord_1.jpg'),
('florencia','Capillas de los Médici','https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c7/Magi_Chapel%2C_Palazzo_Medici_Riccardi%2C_Florence%2C_Italy.jpg/960px-Magi_Chapel%2C_Palazzo_Medici_Riccardi%2C_Florence%2C_Italy.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Julian Lupyan · CC0','http://creativecommons.org/publicdomain/zero/1.0/deed.en','https://commons.wikimedia.org/wiki/File:Magi_Chapel,_Palazzo_Medici_Riccardi,_Florence,_Italy.jpg'),
('florencia','Museo del Bargello','https://thumb.wikimedia.org/wikipedia/commons/thumb/a/af/Florence%2C_Bargello%2C_Sala_di_Donatello_%28detail%29.jpg/960px-Florence%2C_Bargello%2C_Sala_di_Donatello_%28detail%29.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Armin Kleiner · CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0','https://commons.wikimedia.org/wiki/File:Florence,_Bargello,_Sala_di_Donatello_(detail).jpg'),
('florencia','Piazza Santo Spirito','https://thumb.wikimedia.org/wikipedia/commons/thumb/6/6d/Chiesa_Santo_Spirito%2C_Firenze.jpg/960px-Chiesa_Santo_Spirito%2C_Firenze.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Lucarelli · CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0','https://commons.wikimedia.org/wiki/File:Chiesa_Santo_Spirito,_Firenze.jpg'),
('florencia','Ponte Santa Trinita','https://thumb.wikimedia.org/wikipedia/commons/thumb/2/24/Ponte_Santa_Trinita_seen_from_Ponte_Vecchio.jpg/960px-Ponte_Santa_Trinita_seen_from_Ponte_Vecchio.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail','Jay Stewart · CC BY-SA 2.0','https://creativecommons.org/licenses/by-sa/2.0','https://commons.wikimedia.org/wiki/File:Ponte_Santa_Trinita_seen_from_Ponte_Vecchio.jpg')
) as v(city_id,name,url,credit,license,source)
where p.city_id=v.city_id and p.name=v.name and p.origin='catalog' and p.deleted_at is null
  and nullif(trim(p.photo_url),'') is null;

notify pgrst,'reload schema';


-- ===== 008_simple_transport.sql =====
-- Transporte simple: conserva reservas anteriores y las politicas RLS.

alter table public.logistics add column if not exists departure_name text;
alter table public.logistics add column if not exists arrival_name text;
grant update(departure_name,arrival_name) on public.logistics to authenticated;
-- SELECT e INSERT de tabla ya concedidos en 004, siguen sujetos a RLS.
notify pgrst,'reload schema';


-- ===== 009_logistics_removal.sql =====
-- Aplicar sobre 001-008. No elimina reservas existentes.

alter table public.logistics add column if not exists created_by uuid;
alter table public.logistics add column if not exists deleted_at timestamptz;

-- Reservas anteriores: solo se atribuyen si el viaje siempre registra
-- un unico integrante identificable. En viajes compartidos no se adivina autoria.
update public.logistics l set created_by=m.user_id
from public.trip_members m
where l.created_by is null and m.trip_id=l.trip_id
 and (select count(*) from public.trip_members x where x.trip_id=l.trip_id)=1
 and not exists(select 1 from public.movements h where h.trip_id=l.trip_id and h.actor_id is distinct from m.user_id);

alter table public.logistics drop constraint if exists logistics_creator_member;
alter table public.logistics add constraint logistics_creator_member foreign key(trip_id,created_by) references public.trip_members(trip_id,user_id);
create or replace function public.stamp_logistics_author() returns trigger language plpgsql security definer set search_path='' as $$
declare m uuid;
begin
 if tg_op='INSERT' then
  m:=public.current_member_user_id(new.trip_id);
  if m is null then raise exception 'Acceso no autorizado' using errcode='42501'; end if;
  if new.created_by is not null and new.created_by is distinct from m then raise exception 'Autor no valido' using errcode='42501'; end if;
  if new.deleted_at is not null then raise exception 'No se puede crear una reserva eliminada' using errcode='42501'; end if;
  new.created_by:=m;
 elsif new.created_by is distinct from old.created_by then raise exception 'Autor inmutable' using errcode='42501';
 end if;
 return new;
end $$;
drop trigger if exists stamp_logistics_author on public.logistics;
create trigger stamp_logistics_author before insert or update on public.logistics for each row execute function public.stamp_logistics_author();
alter policy insert_logistics on public.logistics with check(public.is_member(trip_id) and created_by=public.current_member_user_id(trip_id));

create or replace function public.set_own_content_deleted(p_kind text,p_id uuid,p_deleted boolean)
returns void language plpgsql security definer set search_path='' as $$
declare t uuid; author_id uuid; label text; origin_kind text; previous timestamptz; parent_id uuid;
begin
 if auth.uid() is null or p_deleted is null then raise exception 'Acceso no autorizado' using errcode='42501'; end if;
 if p_kind='place' then
  select trip_id,created_by,name,origin,deleted_at into t,author_id,label,origin_kind,previous from public.places where id=p_id for update;
 elsif p_kind='activity' then
  select trip_id,created_by,title,deleted_at into t,author_id,label,previous from public.activities where id=p_id for update;
 elsif p_kind='logistics' then
  select trip_id,created_by,title,deleted_at into t,author_id,label,previous from public.logistics where id=p_id for update;
 elsif p_kind='comment' then
  select trip_id,user_id,'comentario',deleted_at,activity_id into t,author_id,label,previous,parent_id from public.comments where id=p_id for update;
 else raise exception 'Tipo de contenido no valido' using errcode='22023';
 end if;
 if author_id is null or author_id is distinct from public.current_member_user_id(t) then
  raise exception 'Solo podés eliminar o restaurar contenido que creaste vos' using errcode='42501';
 end if;
 if p_kind='place' and origin_kind<>'manual' then raise exception 'Los lugares precargados no se eliminan' using errcode='42501'; end if;
 if p_kind='comment' then select title into label from public.activities where id=parent_id; end if;
 if p_deleted=(previous is not null) then return; end if;
 if not p_deleted and p_kind='comment' and not exists(select 1 from public.activities where id=parent_id and deleted_at is null) then
  raise exception 'La propuesta ya no está visible. Su autor debe restaurarla primero';
 end if;
 if p_kind='place' then update public.places set deleted_at=case when p_deleted then clock_timestamp() else null end where id=p_id;
 elsif p_kind='activity' then update public.activities set deleted_at=case when p_deleted then clock_timestamp() else null end where id=p_id;
 elsif p_kind='logistics' then update public.logistics set deleted_at=case when p_deleted then clock_timestamp() else null end where id=p_id;
 else update public.comments set deleted_at=case when p_deleted then clock_timestamp() else null end where id=p_id;
 end if;
 insert into public.movements(trip_id,actor_id,action,entity_name) values(t,author_id,
  (case when p_deleted then 'eliminó ' else 'restauró ' end)||(case p_kind when 'place' then 'el lugar' when 'activity' then 'la propuesta' when 'logistics' then 'el transporte o alojamiento' else 'su comentario en' end),label);
end $$;


revoke delete on public.logistics from public,anon,authenticated;
revoke update(created_by,deleted_at) on public.logistics from public,anon,authenticated;
revoke all on function public.stamp_logistics_author() from public,anon,authenticated;
revoke all on function public.set_own_content_deleted(text,uuid,boolean) from public,anon,authenticated;
grant execute on function public.set_own_content_deleted(text,uuid,boolean) to authenticated;
notify pgrst,'reload schema';


-- ===== 010_profile_avatars.sql =====
-- Avatares privados del viaje. Ejecutar despues de 001-009.

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('trip-avatars','trip-avatars',false,524288,array['image/jpeg'])
on conflict(id) do update set public=false,file_size_limit=524288,allowed_mime_types=array['image/jpeg'];

create or replace function public.can_access_trip_avatar(object_name text,writing boolean default false)
returns boolean language plpgsql stable security definer set search_path='' as $$
declare parts text[]:=string_to_array(object_name,'/'); t uuid; m uuid; me uuid;
begin
 if auth.uid() is null or writing is null or object_name is null then return false; end if;
 if object_name !~ '^[0-9a-f-]{36}/[0-9a-f-]{36}/[0-9a-f-]{36}\.jpg$' then return false; end if;
 begin t:=parts[1]::uuid; m:=parts[2]::uuid; exception when invalid_text_representation then return false; end;
 me:=public.current_member_user_id(t);
 return me is not null and (not writing or me=m) and exists(select 1 from public.trip_members where trip_id=t and user_id=m);
end $$;
revoke all on function public.can_access_trip_avatar(text,boolean) from public,anon,authenticated;
grant execute on function public.can_access_trip_avatar(text,boolean) to authenticated;
grant usage on schema storage to authenticated;
grant select,insert,delete on storage.objects to authenticated;
-- Los GRANT no omiten RLS. Sin politicas para visitantes ni usuarios sin membresia.
drop policy if exists trip_avatar_read on storage.objects;
create policy trip_avatar_read on storage.objects for select to authenticated
using(bucket_id='trip-avatars' and public.can_access_trip_avatar(name,false));
drop policy if exists trip_avatar_insert on storage.objects;
create policy trip_avatar_insert on storage.objects for insert to authenticated
with check(bucket_id='trip-avatars' and public.can_access_trip_avatar(name,true));
drop policy if exists trip_avatar_delete on storage.objects;
create policy trip_avatar_delete on storage.objects for delete to authenticated
using(bucket_id='trip-avatars' and public.can_access_trip_avatar(name,true));
-- Cada foto recibe un nombre nuevo: no hace falta UPDATE ni upsert.
-- trip_members.avatar_url ya tiene GRANT UPDATE y RLS de perfil propio (004/005).
notify pgrst,'reload schema';


-- ===== 011_shared_expenses.sql =====
-- Gastos compartidos. Aplicar sobre 001-010. No reparte gastos anteriores.

alter table public.expenses add column if not exists paid_by uuid;
alter table public.expenses add column if not exists participant_ids uuid[];
update public.expenses set paid_by=user_id where paid_by is null;
alter table public.expenses drop constraint if exists expenses_payer_member;
alter table public.expenses add constraint expenses_payer_member foreign key(trip_id,paid_by) references public.trip_members(trip_id,user_id);
create or replace function public.validate_shared_expense() returns trigger language plpgsql set search_path='' as $$
begin
 if tg_op='UPDATE' then
  if new.trip_id is distinct from old.trip_id or new.user_id is distinct from old.user_id or new.id is distinct from old.id then raise exception 'Autor y viaje del gasto inmutables' using errcode='42501';end if;
 end if;
 if new.description is null or length(trim(new.description)) not between 1 and 300 then raise exception 'Agregá una descripción de hasta 300 caracteres';end if;
 if new.paid_by is null then new.paid_by:=new.user_id;end if;
 if new.participant_ids is null then select array_agg(user_id order by user_id) into new.participant_ids from public.trip_members where trip_id=new.trip_id;end if;
 if new.amount_eur is null or new.amount_eur<=0 or new.amount_eur>100000000 or new.amount_eur<>round(new.amount_eur,2) then raise exception 'El importe debe ser positivo y tener hasta dos decimales';end if;
 if new.participant_ids is null or array_ndims(new.participant_ids)<>1 or array_lower(new.participant_ids,1)<>1 or cardinality(new.participant_ids) not between 1 and 6 then raise exception 'Elegí entre uno y seis integrantes';end if;
 if (select count(distinct id) from unnest(new.participant_ids) id)<>cardinality(new.participant_ids) then raise exception 'Integrantes repetidos o nulos';end if;
 if exists(select 1 from unnest(new.participant_ids) id where not exists(select 1 from public.trip_members where trip_id=new.trip_id and user_id=id)) then raise exception 'Todos los participantes deben pertenecer al viaje' using errcode='42501';end if;
 if not exists(select 1 from public.trip_members where trip_id=new.trip_id and user_id=new.paid_by) then raise exception 'Quien pagó debe pertenecer al viaje' using errcode='42501';end if;
 return new;
end $$;
drop trigger if exists validate_shared_expense on public.expenses;
create trigger validate_shared_expense before insert or update on public.expenses for each row execute function public.validate_shared_expense();
-- INSERT/SELECT/DELETE y sello de autor estable ya provienen de 004/005.
grant select,insert,delete on public.expenses to authenticated;
grant update(amount_eur,description,activity_id,paid_by,participant_ids) on public.expenses to authenticated;
drop policy if exists update_own_expenses on public.expenses;
create policy update_own_expenses on public.expenses for update to authenticated using(public.is_member(trip_id) and user_id=public.current_member_user_id(trip_id)) with check(public.is_member(trip_id) and user_id=public.current_member_user_id(trip_id));
revoke all on function public.validate_shared_expense() from public,anon,authenticated;
notify pgrst,'reload schema';


-- ===== 012_activity_dates.sql =====
-- Ejecutar una sola vez sobre la instalación existente. No borra propuestas.

alter table public.activities add column if not exists planned_date date;
-- Llegada confirmada a Madrid el 1; el día 4 es el traslado a Barcelona.
update public.trips set start_date=least(start_date,date '2027-01-01') where id='20270000-0000-4000-8000-000000000001';
insert into public.trip_cities(trip_id,city_id,start_date,end_date)
values ('20270000-0000-4000-8000-000000000001','madrid','2027-01-01','2027-01-04')
on conflict(trip_id,city_id) do update set start_date=excluded.start_date,end_date=excluded.end_date;
alter table public.activities disable trigger track_activity;
update public.activities a set planned_date=(a.starts_at at time zone c.timezone)::date
from public.cities c where c.id=a.city_id and a.starts_at is not null and a.planned_date is null;
alter table public.activities enable trigger track_activity;
do $$ declare item record; begin
 for item in select conname from pg_constraint where conrelid='public.activities'::regclass and contype='c'
 and pg_get_constraintdef(oid) like '%status%' and pg_get_constraintdef(oid) like '%starts_at%'
 loop execute format('alter table public.activities drop constraint %I',item.conname); end loop;
end $$;
alter table public.activities add constraint activities_scheduled_date_check
check (status not in ('Programada','Confirmada','Realizada') or planned_date is not null or starts_at is not null);
create or replace function public.validate_activity_time() returns trigger language plpgsql set search_path='' as $$
declare trip_start date; trip_end date; stay_start date; stay_end date; city_zone text; local_day date;
begin
 -- Permite borrar y mantener datos anteriores sin alterar su fecha.
 if tg_op='UPDATE' then
  if new.trip_id is not distinct from old.trip_id and new.city_id is not distinct from old.city_id
   and new.place_id is not distinct from old.place_id and new.planned_date is not distinct from old.planned_date
   and new.starts_at is not distinct from old.starts_at then return new; end if;
 end if;
 if new.place_id is not null and not exists(select 1 from public.places where id=new.place_id and trip_id=new.trip_id and city_id=new.city_id) then
  raise exception 'El lugar y la propuesta deben pertenecer a la misma ciudad y viaje';
 end if;
 if new.planned_date is null then raise exception 'Elegí un día para la propuesta'; end if;
 select start_date,end_date into trip_start,trip_end from public.trips where id=new.trip_id;
 select start_date,end_date into stay_start,stay_end from public.trip_cities where trip_id=new.trip_id and city_id=new.city_id;
 if stay_start is null or stay_end is null then raise exception 'Primero configurá la llegada y salida de esta ciudad'; end if;
 if new.planned_date<stay_start or new.planned_date>=stay_end then
  raise exception 'La fecha debe estar entre la llegada y el día anterior a la salida de esta ciudad';
 end if;
 if new.planned_date<trip_start or new.planned_date>trip_end then raise exception 'La fecha debe estar dentro del viaje'; end if;
 if new.starts_at is not null then
  select timezone into city_zone from public.cities where id=new.city_id;
  local_day:=(new.starts_at at time zone city_zone)::date;
  if local_day<>new.planned_date then raise exception 'La hora debe corresponder al día elegido en la ciudad'; end if;
 end if;
 return new;
end $$;
grant update(planned_date) on public.activities to authenticated;
-- Los permisos de INSERT/SELECT y las políticas RLS existentes se conservan.
notify pgrst,'reload schema';

commit;
