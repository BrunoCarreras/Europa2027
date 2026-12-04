-- Ejecutar SOLO despues de INSTALACION_COMPLETA.sql, desde SQL Editor (rol postgres).
-- El resultado es tu token PRIVADO de organizador, de un solo uso y 24h de duracion.
-- Abrilo vos primero. No lo compartas con los amigos ni lo publiques en Git.
select public.bootstrap_trip_owner('20270000-0000-4000-8000-000000000001');
-- En el navegador: URL-DE-LA-APP/#invite=TOKEN-DEVUELTO
-- Al entrar como organizador, crea el enlace para amigos en Mi viaje > Configuracion.
