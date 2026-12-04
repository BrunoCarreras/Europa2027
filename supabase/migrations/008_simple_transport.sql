-- Transporte simple: conserva reservas anteriores y las politicas RLS.
begin;
alter table public.logistics add column if not exists departure_name text;
alter table public.logistics add column if not exists arrival_name text;
grant update(departure_name,arrival_name) on public.logistics to authenticated;
-- SELECT e INSERT de tabla ya concedidos en 004, siguen sujetos a RLS.
notify pgrst,'reload schema';
commit;
