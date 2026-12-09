-- Gastos compartidos. Aplicar sobre 001-010. No reparte gastos anteriores.
begin;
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
commit;
