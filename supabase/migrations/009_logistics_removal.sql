-- Aplicar sobre 001-008. No elimina reservas existentes.
begin;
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
commit;
