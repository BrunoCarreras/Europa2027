-- Actualizacion para bases con 001-005 ya instaladas. No borra datos existentes.
begin;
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
commit;
