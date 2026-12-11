# Europa 2027

Aplicación privada para organizar el viaje de seis personas del **2 al 17 de enero de 2027**: Madrid, Barcelona, París, Roma y Florencia.

## Arrancar

Requiere Node 22.12+ o 24. En Windows PowerShell usar `npm.cmd` si la política de scripts bloquea `npm.ps1`.

```powershell
cd C:\Users\pc\Desktop\Europa2027
npm.cmd install
npm.cmd run dev
```

Vite imprime el puerto disponible. Sin `.env` se abre una **vista previa claramente identificada** con el catálogo inicial, sin simular cuentas ni guardado. Para activar el trabajo grupal seguir [CONFIGURACION_SUPABASE.md](CONFIGURACION_SUPABASE.md).

## Qué incluye el código

- React + Vite + TypeScript, navegación de cinco secciones y barra inferior móvil.
- Supabase Auth anónimo, invitación privada por enlace y nombre; recuperación personal sin email ni contraseñas.
- SQL con validación de invitación, máximo seis integrantes por viaje, RLS, permisos explícitos y límites de recuperación.
- Catálogo inicial de 100 lugares, 20 por ciudad, con descripciones originales y referencias turísticas.
- Búsqueda sin tildes, filtros, fichas y lugares manuales compartidos.
- Propuestas con inscripción automática del autor, respuestas individuales, estados generales y comentarios.
- Suscripción Realtime y recarga de datos tras cada escritura confirmada.
- Agenda general/personal, horarios por ciudad, superposiciones de viajeros y transportes.
- Costos estimados, confirmados, pendientes, gratuitos y gastos pagados; cambio EUR/USD manual.
- Transportes y alojamientos con viajeros y datos de reserva privados.
- Leaflet/OpenStreetMap con marcadores solo para coordenadas cargadas.
- PWA con caché del programa; sin caché de consultas privadas ni de mapas.
- Workflow de GitHub Pages preparado. No se publicó el sitio.

## Arquitectura

```text
src/App.tsx         interfaz y formularios
src/useTrip.ts      sesión, consultas, escrituras y Realtime
src/logic.mjs       búsqueda, cálculos y zonas horarias (testeables sin navegador)
src/MapView.tsx     mapa y marcadores
src/photos.ts      fotografías y atribuciones
data/catalog.json  copia para vista previa, generada desde scripts/catalog-source.mjs
supabase/migrations  esquema, catálogo persistente y endurecimiento de permisos
supabase/tests/rls.sql  pruebas de aislamiento para un Supabase de desarrollo
```

El catálogo **real** se consulta desde `places` en Supabase. El JSON se usa únicamente en la vista previa y para generar la migración; no reemplaza la persistencia.

## Comandos de verificación

```powershell
npm.cmd test
npm.cmd run build
npm.cmd run preview
```

Para regenerar catálogo JSON y SQL: `npm.cmd run seed`. No cambia una base remota. La segunda migración es idempotente respecto de los lugares de catálogo; no borra modificaciones del usuario.

## Información turística e imágenes

Las referencias generales se investigaron el 3/12/2026. **No equivalen a una verificación individual** de cada ficha. Los precios, horarios, direcciones, coordenadas y webs individuales que no se verificaron se dejaron sin completar. Las duraciones nuevas de propuestas comienzan en 90 minutos como valor de planificación editable, no como dato turístico verificado. El cambio EUR/USD inicial es 1:1 **sin verificar**, y debe configurarlo el organizador.

Fotografías de ciudades de Wikimedia Commons con atribuciones y enlaces de licencia en la interfaz y [CREDITOS.md](CREDITOS.md). Si una falla, aparece una ilustración original. Las tarjetas de lugares sin foto usan ilustraciones, no fotos de otros edificios. Agregar una foto exige autor y licencia/permiso. No se descargan mapas para uso sin conexión, no hay geocodificación masiva ni cálculo de rutas.

## Estado real

La compilación y las pruebas locales están separadas de la verificación con cuentas reales. Consultar [ESTADO_ACTUAL.md](ESTADO_ACTUAL.md) y [PENDIENTES.md](PENDIENTES.md). Supabase y las variables públicas ya están creados; falta aplicar el instalador actualizado y probar acceso/RLS/Realtime/recuperación con dos sesiones.

## Acceso actualizado

Consultar CONFIGURACION_SUPABASE.md. Para la base nueva sin SQL aplicado: supabase/INSTALACION_COMPLETA.sql (001-005 en una transacción). Se genera con npm.cmd run sql:prepare. El primer token de organizador se crea desde SQL Editor. Los enlaces para amigos se generan e invalidan desde Mi viaje → Configuración. No usar la plantilla de emails del sistema anterior. La recuperación mantiene el perfil estable con sus planes, comentarios y gastos; el código se guarda como hash y cambia al usarlo.

## Eliminar contenido propio

Papeleras en lugares manuales, propuestas y comentarios propios, con confirmación y Deshacer. La autorización se comprueba en Supabase mediante perfil estable, no por nombre ni rol owner. La eliminación es recuperable: retira el registro de la interfaz y conserva pagos y comentarios relacionados. El catálogo precargado no se elimina. Una base ya instalada con 001-005 necesita solo supabase/migrations/006_own_content_removal.sql. El instalador completo regenerado queda reservado a bases nuevas.

## Actualizacion: fotos de los 100 lugares (4/12/2026)

Las cinco ciudades tienen fotografias locales del catalogo, con autor, licencia y enlace al original. Los creditos completos estan en FOTOS_LUGARES.md y en la aplicacion. Las imagenes se cargan al necesitarlas y no se incluyen en la precarga masiva de la PWA. Las fotos personalizadas existentes se conservan; los lugares manuales no reciben imagenes por coincidencia de nombre.

La descarga se realiza con npm.cmd run photos:fetch, sin claves ni escrituras remotas. Seis selecciones se fijaron manualmente tras revisar las imagenes; sus reemplazos fueron descargados y comprobados.

Para la base existente con 001-006 aplicadas, ejecutar unicamente supabase/migrations/007_catalog_photos.sql despues de completar las correcciones. Agrega photo_source_url y su GRANT UPDATE explicito, y completa fotos vacias del catalogo. No modifica RLS ni reemplaza fotos personalizadas. El instalador completo 001-007 queda reservado a bases nuevas. El usuario confirmo la ejecucion correcta de 007 en Supabase y las fotos visibles en la aplicacion.

El usuario confirmo la instalacion inicial, el acceso anonimo del organizador, la persistencia de su sesion y el borrado propio con 006. El servidor actual usa http://localhost:5173/. Siguen pendientes las pruebas SQL y las comprobaciones con dos viajeros. Validacion local: 18 pruebas aprobadas y compilacion correcta (aviso de tamano de paquete).

## Agregar lugares con busqueda (4/12/2026)

Alta nueva: nombre, ciudad y categoria, sin pedir foto, licencias, URL ni coordenadas. Primero muestra coincidencias del viaje para evitar duplicados. Buscar datos y foto consulta Wikipedia en espanol (API publica CORS) y limita sugerencias con coordenadas a 65 km de la ciudad seleccionada. El resultado se elige antes de guardar; categoria sugerida editable. Descripcion y fuente se atribuyen a colaboradores de Wikipedia bajo CC BY-SA 4.0 (extracto recortado). La foto opcional se acepta solo con metadatos de licencia libre y autor desde Commons. Los creditos se guardan automaticamente.

Al confirmar, el lugar completo se inserta en public.places con origin manual y RLS existente, visible para todos los integrantes y eliminable por su autor. Si no aparece o falla Internet, se permite guardar solo los tres datos basicos. Datos avanzados de lugares existentes siguen disponibles en Editar informacion. No se agregan tablas, servicios pagos, claves ni migraciones: bastan 001-007 ya instaladas y sus GRANT INSERT. No es una lista turistica exhaustiva ni una garantia de relevancia/foto de cada resultado. Busqueda y fotos nuevas requieren Internet; los resultados se consultan desde el navegador, sin enviar datos privados del viaje. Se conserva solo el lugar que se elige y guarda; no se descarga una base masiva.

Pruebas locales de filtro geografico, descarte de biografias sin coordenadas, categorias, fuente y licencias con respuestas simuladas. Consulta real desde el navegador del usuario pendiente: el entorno de comandos no tiene acceso de red a Wikimedia.

## Transporte simplificado (4/12/2026)

Formulario principal: tipo, origen, destino, fecha/hora de salida y llegada opcional. Estaciones y aeropuertos sugeridos desde lista local por tipo, ciudad, codigo y alias (atu sugiere Atocha); admite texto libre. No consulta horarios ni valida billetes. Seleccionar una sugerencia ajusta la zona horaria; el usuario ingresa los horarios locales del pasaje. Se genera el titulo del recorrido. Nuevas reservas incluyen por defecto a los integrantes actuales; se puede cambiar en Mas opciones junto con notas, codigo de reserva, titulo y zonas horarias. Alojamiento mantiene formulario simple con nombre, ciudad, direccion opcional y fechas. Se conservan empresa, direccion y coordenadas previas al editar transportes.

Ejecutar solo supabase/migrations/008_simple_transport.sql en la base existente (001-007 aplicadas): agrega departure_name y arrival_name con GRANT UPDATE explicito, sin cambiar RLS ni reservas existentes. INSERT y SELECT de tabla ya existen por 004. Instalador completo 001-008 solo para bases nuevas. 008 pendiente de aplicar por el usuario. Verificacion local de sugerencias, preservacion de campos, recorridos, horas europeas y vuelos nocturnos Argentina-Europa.

## Eliminar transportes y alojamientos

Aplicar solo 009_logistics_removal.sql sobre 001-008. Guarda autor estable desde trigger; RPC de borrado recuperable comprueba autoria, sin privilegio extra para owner. Papeleras en detalles de reserva, confirmacion y Deshacer; registros retirados no aparecen en mapa, itinerario ni conflictos. RLS permanece activa y columnas de autor/borrado sin UPDATE directo. En reservas anteriores solo se asigna autor cuando existe un unico miembro actual y ningun historial con otro actor; en viajes compartidos la autoria historica queda sin asignar y requiere revision administrativa, no se adivina por nombre. SQL de pruebas preparado en supabase/tests/logistics_removal.sql, pendiente de ejecutar en base de desarrollo. 008 confirmado aplicado por el usuario; 009 pendiente.

## Fotos de perfil desde archivo (9/12/2026)

Mi viaje > Perfil ofrece Elegir foto, vista previa, Quitar foto y Guardar perfil. Abre archivos/fotos nativos sin capture obligatorio. Procesa imagen en navegador: maximo de entrada 12 MB, recorte cuadrado central, JPEG 512x512 calidad 0.85 y maximo final 512 KiB, sin metadata original. No usa transformaciones pagas de Supabase.

Ejecutar solo supabase/migrations/010_profile_avatars.sql sobre 001-009: bucket privado trip-avatars, JPEG hasta 512 KiB, GRANT explicitos y RLS basada en perfil estable. Cualquier integrante del mismo viaje puede ver avatares; solo el perfil dueno puede insertar/eliminar su carpeta incluso despues de recuperar desde otro dispositivo. Sin excepcion para owner. No se usa public bucket ni upsert. Los nombres de archivo son aleatorios y nuevos en cada cambio; no se sobrescriben rutas compartidas.

Se guarda storage://trip-avatars/trip/profile/file.jpg en trip_members.avatar_url. La interfaz genera URLs firmadas de una hora, renueva a los 45 minutos y conserva inicial como fallback. Las URLs HTTPS anteriores siguen funcionando. Al guardar, primero se sube el archivo y se actualiza el perfil; si falla el perfil se intenta retirar la subida nueva; solo despues del guardado se intenta retirar la foto anterior propia. No se guarda la foto en Git. Si falla la limpieza, puede quedar un archivo huerfano que no afecta el perfil.

Compilacion y pruebas locales ejecutadas; carga real y pruebas SQL de Storage pendientes de aplicar la migracion y probar con el usuario. El instalador completo incorpora 010 solo para proyectos nuevos.

## Itinerario compacto y perfil sin selector de color (9/12/2026)

Se retiro el campo Tu color del perfil; guardar nombre/foto no modifica el color de respaldo existente. El usuario confirmo 010 aplicada y avatar guardado correctamente. Itinerario permite combinar ciudad, autor de propuesta (no asistentes) y busqueda por nombre sin tildes. Filtra actividades con fecha, Sin fecha y transportes/alojamientos. Las alertas de superposicion siguen calculandose contra la agenda original, aunque otra propuesta quede oculta por filtros. No se filtra Inicio ni Grupo.

Se quito la columna externa de fecha/hora y ciudad de cada actividad programada; la fecha/hora queda una sola vez dentro de la tarjeta y la ciudad se destaca con mayusculas y negrita. No cambian los detalles al abrir una propuesta, las fotos, los datos guardados ni los permisos. 29 pruebas aprobadas y build correcto; no requiere SQL.

## Reservas destacadas y datos visibles (9/12/2026)

Boton de Inicio renombrado Transportes y alojamientos. Seccion del itinerario con encabezado verde, cantidad de reservas y acceso Agregar; sigue usando datos existentes. Tarjetas con iconos por tipo, recorrido, salida/llegada con etiqueta propia y hora local, empresa/numero de vuelo o tren, codigo de reserva grande, notas y direccion de alojamiento cuando existen. Mantiene apertura al formulario y autorizaciones de borrado.

Mas opciones agrega campo explicito Aerolinea y numero de vuelo / Empresa y numero de tren, reutilizando logistics.company y sus permisos existentes. Valores anteriores de company preservados si la entrada de funcion no trae ese campo; campo editado vacio permite quitarlo. Los codigos ya guardados en reservation y notas se muestran sin requerir nueva carga. 30 pruebas aprobadas y build correcto. No requiere SQL.

## Gastos compartidos (9/12/2026)

Mi viaje abre Presupuesto; pestaña Actividades retirada para no duplicar Mi itinerario. Presupuesto incorpora gastos compartidos en EUR: descripcion, total pagado, pagador y participantes seleccionables, todos los integrantes actuales marcados por defecto. Se puede elegir cuatro de seis o cualquier subconjunto no vacio. El pagador puede no estar incluido. Se conserva actividad opcional. Se muestra reparto antes de guardar, historial del grupo, saldos pagado/parte/saldo y sugerencias de pagos para equilibrar las cuentas. No se ejecutan transferencias ni se registran devoluciones automaticamente.

Los calculos usan centavos enteros. Restos de centavos se distribuyen deterministamente por UUID ordenado para conservar el total exacto. Los saldos se recalculan con los gastos actuales; no se guardan deudas derivadas ni se mezclan con costos estimados. Presupuesto estimado por ciudad/categoria/participacion conservado en bloque plegable.

Aplicar SOLO 011_shared_expenses.sql sobre 001-010. Agrega paid_by y participant_ids a expenses; registros anteriores mantienen participant_ids NULL y no crean deuda hasta editar su reparto. Nuevos INSERT sin lista usan integrantes actuales en el servidor. Trigger valida monto positivo, dos decimales, pagador del viaje, 1-6 participantes unicos y del viaje; preserva identidad del autor y viaje. Grant UPDATE explicito y politica propia; INSERT/DELETE previos y autor estable se conservan. Se permite editar/eliminar solo gastos cargados por el perfil autor, aunque haya indicado otro pagador; owner no recibe privilegios extra. Confirmacion antes de eliminar, sin Deshacer.

37 pruebas locales aprobadas, incluyendo 100 casos de repartos, centavos sobrantes, seis/cuatro integrantes, pagador excluido, edicion, borrado y gastos viejos sin asignar. Compilacion correcta. SQL de seguridad en supabase/tests/shared_expenses.sql preparado pero no ejecutado contra PostgreSQL. Migracion 011 pendiente del usuario; hasta aplicarla, guardar muestra indicacion de configuracion. No cambia datos de propuestas, reservas, perfiles ni recuperacion.


## Fechas de propuestas (012)
Cada nueva propuesta requiere un dia de estadia; llegada incluida y salida excluida. Madrid: 1 al 3 de enero. Horario opcional, separado de la fecha. Se conservan las propuestas anteriores. Aplicar solo supabase/migrations/012_activity_dates.sql en la base existente; no repetir el instalador. La validacion tambien corre en el servidor y conserva RLS y permisos explicitos. Las otras ciudades usan sus fechas en Mi viaje > Configuracion. Las reservas de transporte no cambian.
