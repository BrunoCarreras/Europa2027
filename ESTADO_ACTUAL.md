# Estado actual — Europa 2027

Actualizado: 4/12/2026.

## Resultado local

Proyecto creado en el repositorio `BrunoCarreras/Europa2027`. Interfaz navegable y código de integración Supabase implementados. La vista previa está disponible en el servidor de desarrollo que abrió el usuario en `http://localhost:5174/`.

**Variables de conexion configuradas para el proyecto Supabase creado por el usuario; esquema remoto pendiente de aplicar. No esta publicada.** La vista previa no guarda datos del grupo. No se afirma que autenticación, SQL, RLS o Realtime hayan sido probados contra una base real.

## Avance por etapa

| Etapa | Implementación | Verificación |
| --- | --- | --- |
| 1: estructura, diseño, navegación, acceso, ciudades y esquema | Código completo de la base inicial; acceso por cuenta autorizada; cinco ciudades y perfiles configurables | TypeScript y build pasan; escritorio y celular revisados; Auth y migración pendientes de Supabase |
| 2: catálogo, búsqueda, filtros, fichas y creación manual | 100 lugares, datos de importación SQL, formularios, avisos de duplicados, fichas con fuentes | Pruebas de catálogo y búsqueda pasan; «bernabeu» encuentra el estadio en navegador; creación persistente pendiente de Supabase |
| 3: propuestas, respuestas, coincidencias, comentarios y Realtime | Código integrado; autor se anota mediante trigger; índice evita dos propuestas activas para un mismo lugar | Compila; flujo sin cuenta bloqueado correctamente; prueba concurrente entre dos usuarios pendiente |
| 4: itinerario, presupuesto y mapas | Agenda grupal/personal, costos, gastos pagados, cambio manual y mapa Leaflet | Pruebas de cálculos, superposición y zonas horarias pasan; interfaz de presupuesto revisada; mapas sin marcadores iniciales por falta de coordenadas verificadas |
| 5: logística, historial, PWA y despliegue | Formularios privados de reservas, historial por triggers, manifiesto y SW, workflow de Pages | Build PWA pasa; instalación HTTPS y despliegue pendientes; reservas e historial requieren base conectada |

## Verificaciones ejecutadas

- `npm.cmd test`: **8 pruebas aprobadas**.
- `npm.cmd run build`: TypeScript, Vite y generación PWA correctos.
- Navegador real: inicio, navegación, catálogo Madrid, búsqueda sin tildes, ficha del Bernabéu y bloqueo de guardado sin cuenta.
- Diseño revisado en escritorio y a 390 × 844; barra inferior visible en celular. Ajustado el buscador móvil tras la revisión.
- Mi viaje → Presupuesto abre correctamente. El mapa base OSM carga con controles y atribución; se carga en un módulo separado para reducir el inicio. No se observaron errores de JavaScript en la consola durante esa revisión.
- SQL de pruebas RLS preparado en `supabase/tests/rls.sql`, **no ejecutado**: requiere PostgreSQL/Supabase de desarrollo.

## Decisiones

- Solo herramientas sin IA paga. React, Vite, TypeScript, Supabase, Leaflet y OpenStreetMap.
- Autenticación real, con registro público desactivado; la selección de nombre no concede acceso.
- Toda entidad privada tiene `trip_id`, políticas RLS y comprobaciones de relaciones entre viajes.
- Membresía máxima de seis con bloqueo para altas simultáneas. Roles y lista de correos no editables por el cliente.
- Importes desconocidos son `NULL`; cero significa gratis. Costos estimados y pagos se registran aparte.
- Se guardan instantes UTC y se presentan las horas de Madrid, París o Roma. Transportes admiten zona horaria independiente de salida y llegada, incluyendo Buenos Aires.
- Se consultan datos reales desde Supabase al iniciar sesión. El JSON local sirve solo a la vista previa e importación.
- Fotografías de cinco ciudades con licencias y atribuciones; ilustraciones de respaldo. Las fotos de lugares manuales requieren crédito y permiso.
- El mapa no inventa ubicaciones: muestra únicamente coordenadas cargadas. El mapa base usa mosaicos OSM sin descarga masiva ni offline.
- El código admite varios viajes; la configuración inicial usa uno solo.

## Bloqueos y límites conocidos

- Supabase: proyecto creado y variables publicas configuradas en `.env`. Faltan migraciones e invitaciones. Agregada 004 con permisos explicitos porque el usuario desactivo los grants automaticos. Instrucciones en `CONFIGURACION_SUPABASE.md`.
- No hay credenciales privadas almacenadas ni enviadas.
- Los 100 lugares tienen referencias generales. La verificación individual de tarifas, horarios, direcciones, coordenadas y webs oficiales sigue pendiente. No se muestran esos datos como verificados.
- El acceso por contraseña no depende de SMTP. El modo opcional de enlace/OTP requiere SMTP propio para correos fuera del equipo de Supabase.
- No se realizó una prueba de escritura, recarga, seguridad o sincronización con cuentas reales.
- No se publicó el sitio. Workflow listo, requiere variables en GitHub y habilitar Pages.
- No se pudieron crear commits: `git add` devolvió `Unable to create .git/index.lock: Permission denied`. Esta sesión tiene `.git` de solo lectura. Los archivos de trabajo sí se guardaron. Se pueden versionar desde GitHub Desktop.
- El servidor iniciado por el agente no resultó accesible desde Chrome. El usuario inició uno accesible en el puerto 5174.

## Próxima acción indispensable

Aplicar las cuatro migraciones SQL, configurar cuentas autorizadas y luego ejecutar pruebas RLS y de dos usuarios antes de publicar. El usuario solicito instrucciones de un paso por vez.

## Verificacion de la configuracion Supabase

URL y clave publishable cargadas en `.env` (Git confirma que esta ignorado). El SDK crea el cliente correctamente; ocho pruebas y build pasan. La consulta remota de solo lectura a Auth no pudo completarse desde este entorno por ENOTFOUND. No se verificaron aun el servidor, las migraciones ni las cuentas. Nueva migracion 004 preparada con grants explicitos para tablas y columnas, sin depender de acceso automatico.

## Cambio de acceso — 4/12/2026

El usuario reemplazó el acceso por correo por invitación privada, nombre y Auth anónimo. Confirmó que todavía no ejecutó SQL. Los informes previos de interfaz y acceso por correo corresponden a la versión anterior; CONFIGURACION_SUPABASE.md y PENDIENTES.md describen el flujo vigente.

Implementado: acceso sin email ni contraseñas; sesión persistente; enlace en fragmento; validación y seis plazas en servidor; generación/revocación por owner; recuperación con bcrypt, rotación y límites persistentes por código, sesión y global. Un esquema privado vincula los dispositivos con UUID de perfil estable. Políticas, autores y frontend usan ese UUID, conservando propuestas, comentarios, gastos, participantes, transportes y alojamientos. Se desactiva el trigger de altas por email sin borrar datos.

Migración 005 para actualizar 001-004; instalador completo para la base nueva; bootstrap de organizador solo administrativo. No se generaron tokens ni usuarios reales.

Verificación local: 11 pruebas Node aprobadas; TypeScript/Vite/PWA compilan. SQL y RLS todavía no probados contra PostgreSQL/Supabase: el entorno sigue sin DNS a npm y no dispone de PostgreSQL/Docker. Pruebas SQL preparadas en supabase/tests/anonymous_access.sql, sin presentarlas como ejecutadas. La interfaz nueva requiere prueba real con Supabase conectado. Siguiente paso: habilitar Anonymous sign-ins antes de aplicar SQL.

## Eliminación propia — 4/12/2026

El usuario confirmó instalación de 001-005, Anonymous habilitado, acceso owner exitoso y persistencia del perfil al cerrar y abrir. No repetir el instalador completo. Se pausa la publicación mientras se realizan cambios de funcionalidad.

Implementadas papeleras para lugares manuales, propuestas y comentarios propios; confirmación y Deshacer. La RPC set_own_content_deleted valida autor contra el perfil estable sin excepción para owner; permisos EXECUTE explícitos y sin DELETE directo ni UPDATE de deleted_at. Se usa retiro recuperable, preservando gastos, participaciones y comentarios relacionados. Las propuestas retiradas no aparecen en agenda/coincidencias/estimados, y los pagos registrados se conservan. Una propuesta retirada no bloquea proponer de nuevo el mismo lugar.

Nueva migración incremental 006, pruebas SQL own_content_removal.sql e instalador regenerado para bases futuras. La consulta de datos sigue compatible antes de aplicar 006; el botón avisa si falta la RPC. Verificación local: 14 pruebas Node aprobadas y TypeScript/Vite/PWA compilan. Nuevas reglas SQL aún no ejecutadas por esta sesión contra Supabase. Siguiente paso del usuario: ejecutar únicamente 006 en SQL Editor.

## Actualizacion: fotos de los 100 lugares (4/12/2026)

Las cinco ciudades tienen fotografias locales del catalogo, con autor, licencia y enlace al original. Los creditos completos estan en FOTOS_LUGARES.md y en la aplicacion. Las imagenes se cargan al necesitarlas y no se incluyen en la precarga masiva de la PWA. Las fotos personalizadas existentes se conservan; los lugares manuales no reciben imagenes por coincidencia de nombre.

La descarga se realiza con npm.cmd run photos:fetch, sin claves ni escrituras remotas. Seis selecciones se fijaron manualmente tras revisar las imagenes; sus reemplazos fueron descargados y comprobados.

Para la base existente con 001-006 aplicadas, ejecutar unicamente supabase/migrations/007_catalog_photos.sql despues de completar las correcciones. Agrega photo_source_url y su GRANT UPDATE explicito, y completa fotos vacias del catalogo. No modifica RLS ni reemplaza fotos personalizadas. El instalador completo 001-007 queda reservado a bases nuevas. El usuario confirmo la ejecucion correcta de 007 en Supabase y las fotos visibles en la aplicacion.

El usuario confirmo la instalacion inicial, el acceso anonimo del organizador, la persistencia de su sesion y el borrado propio con 006. El servidor actual usa http://localhost:5173/. Siguen pendientes las pruebas SQL y las comprobaciones con dos viajeros. Validacion local: 18 pruebas aprobadas y compilacion correcta (aviso de tamano de paquete).

## Textos de la interfaz (4/12/2026)

Se quitaron esloganes, subtitulos promocionales y frases decorativas de inicio, barra lateral, pie, explorar, grupo e itinerario. Titulos y ayudas mas cortos, con voseo argentino sin jerga forzada. Se conservaron las funciones, los creditos de fotos y las indicaciones de acceso y recuperacion. Este cambio no requiere SQL.

## Agregar lugares con busqueda (4/12/2026)

Alta nueva: nombre, ciudad y categoria, sin pedir foto, licencias, URL ni coordenadas. Primero muestra coincidencias del viaje para evitar duplicados. Buscar datos y foto consulta Wikipedia en espanol (API publica CORS) y limita sugerencias con coordenadas a 65 km de la ciudad seleccionada. El resultado se elige antes de guardar; categoria sugerida editable. Descripcion y fuente se atribuyen a colaboradores de Wikipedia bajo CC BY-SA 4.0 (extracto recortado). La foto opcional se acepta solo con metadatos de licencia libre y autor desde Commons. Los creditos se guardan automaticamente.

Al confirmar, el lugar completo se inserta en public.places con origin manual y RLS existente, visible para todos los integrantes y eliminable por su autor. Si no aparece o falla Internet, se permite guardar solo los tres datos basicos. Datos avanzados de lugares existentes siguen disponibles en Editar informacion. No se agregan tablas, servicios pagos, claves ni migraciones: bastan 001-007 ya instaladas y sus GRANT INSERT. No es una lista turistica exhaustiva ni una garantia de relevancia/foto de cada resultado. Busqueda y fotos nuevas requieren Internet; los resultados se consultan desde el navegador, sin enviar datos privados del viaje. Se conserva solo el lugar que se elige y guarda; no se descarga una base masiva.

Pruebas locales de filtro geografico, descarte de biografias sin coordenadas, categorias, fuente y licencias con respuestas simuladas. Consulta real desde el navegador del usuario pendiente: el entorno de comandos no tiene acceso de red a Wikimedia.

## Transporte simplificado (4/12/2026)

Formulario principal: tipo, origen, destino, fecha/hora de salida y llegada opcional. Estaciones y aeropuertos sugeridos desde lista local por tipo, ciudad, codigo y alias (atu sugiere Atocha); admite texto libre. No consulta horarios ni valida billetes. Seleccionar una sugerencia ajusta la zona horaria; el usuario ingresa los horarios locales del pasaje. Se genera el titulo del recorrido. Nuevas reservas incluyen por defecto a los integrantes actuales; se puede cambiar en Mas opciones junto con notas, codigo de reserva, titulo y zonas horarias. Alojamiento mantiene formulario simple con nombre, ciudad, direccion opcional y fechas. Se conservan empresa, direccion y coordenadas previas al editar transportes.

Ejecutar solo supabase/migrations/008_simple_transport.sql en la base existente (001-007 aplicadas): agrega departure_name y arrival_name con GRANT UPDATE explicito, sin cambiar RLS ni reservas existentes. INSERT y SELECT de tabla ya existen por 004. Instalador completo 001-008 solo para bases nuevas. 008 pendiente de aplicar por el usuario. Verificacion local de sugerencias, preservacion de campos, recorridos, horas europeas y vuelos nocturnos Argentina-Europa.

## Eliminar transportes y alojamientos

Aplicar solo 009_logistics_removal.sql sobre 001-008. Guarda autor estable desde trigger; RPC de borrado recuperable comprueba autoria, sin privilegio extra para owner. Papeleras en detalles de reserva, confirmacion y Deshacer; registros retirados no aparecen en mapa, itinerario ni conflictos. RLS permanece activa y columnas de autor/borrado sin UPDATE directo. En reservas anteriores solo se asigna autor cuando existe un unico miembro actual y ningun historial con otro actor; en viajes compartidos la autoria historica queda sin asignar y requiere revision administrativa, no se adivina por nombre. SQL de pruebas preparado en supabase/tests/logistics_removal.sql, pendiente de ejecutar en base de desarrollo. 008 confirmado aplicado por el usuario; 009 pendiente.

## Ajustes Safari/iPhone (5/12/2026)

Anchos minimos de formularios y contenedores flex/grid corregidos, formularios en una columna hasta 580px, fuentes de controles de 16px para evitar autozoom de iOS, fechas con apariencia controlada y viewport-fit=cover con margenes seguros. Barra inferior y ventanas respetan safe-area; max-height usa fallback vh y dvh. Se conserva desplazamiento horizontal intencional de ciudades y pestanas. 25 pruebas aprobadas y compilacion PWA correcta; no hay navegador WebKit disponible en esta sesion. Verificacion visual en el iPhone del usuario pendiente de captura y prueba.

## Lectura mas comoda (5/12/2026)

Tipografia principal 16px, campos moviles 17px, titulos de tarjetas 21px y texto secundario 15px. Controles de al menos 44-46px, navegacion inferior 52px y etiquetas 13px para conservar las cinco opciones en pantallas angostas. Textos tenues con mas contraste. Se permiten saltos de linea y paneles de presupuesto en una columna hasta 1150px; integrantes en dos columnas en telefonos. Build TypeScript/Vite/PWA correcto. Validacion visual en dispositivos reales pendiente; no cambia datos ni SQL.

## Tipografia neutra (5/12/2026)

Se reemplazaron DM Sans y Manrope por la pila del sistema (-apple-system, BlinkMacSystemFont, Segoe UI, Roboto, Arial, sans-serif), incluidos titulos y tarjetas. Se retiro la importacion de Google Fonts y el espaciado negativo de letras. Se conservan los tamanos de lectura ampliados y monoespaciado de codigos personales.

## Avisos de guardado (7/12/2026)

Confirmaciones de run desaparecen a los cuatro segundos de finalizar la operacion. El temporizador se cancela al cambiar el aviso, comenzar otra accion o desmontar el componente. Errores y validaciones siguen visibles; Deshacer conserva su aviso independiente. Compilacion TypeScript/Vite/PWA correcta. No requiere SQL.

## Eliminacion sin Deshacer (7/12/2026)

Por pedido del usuario se quitaron el boton Deshacer, su aviso persistente y los textos de restauracion en la interfaz. Se mantiene confirmacion previa, autorizacion por autor y aviso de exito de cuatro segundos. El mecanismo SQL de retiro conserva registros relacionados como antes; no se expone restauracion en la app. Compilacion correcta, sin cambios SQL. Esta nota reemplaza lo indicado antes sobre mantener visible el aviso Deshacer.

## Fotos en propuestas e itinerario (9/12/2026)

activityCard incorpora foto del lugar asociado, reutilizando PlacePhoto (archivo local y fallback remoto) y descripcion resumida a tres lineas. Aplica tanto a planes con fecha como Sin fecha y a tarjetas compartidas de Grupo/Inicio/Mi viaje. Foto y titulo abren el detalle de actividad existente; no se modifican sus opciones. Eventos sin lugar asociado o sin datos conservan su tarjeta simple. Compilacion TypeScript/Vite/PWA correcta; sin SQL ni cambios en datos remotos.

## Fotos de perfil desde archivo (9/12/2026)

Mi viaje > Perfil ofrece Elegir foto, vista previa, Quitar foto y Guardar perfil. Abre archivos/fotos nativos sin capture obligatorio. Procesa imagen en navegador: maximo de entrada 12 MB, recorte cuadrado central, JPEG 512x512 calidad 0.85 y maximo final 512 KiB, sin metadata original. No usa transformaciones pagas de Supabase.

Ejecutar solo supabase/migrations/010_profile_avatars.sql sobre 001-009: bucket privado trip-avatars, JPEG hasta 512 KiB, GRANT explicitos y RLS basada en perfil estable. Cualquier integrante del mismo viaje puede ver avatares; solo el perfil dueno puede insertar/eliminar su carpeta incluso despues de recuperar desde otro dispositivo. Sin excepcion para owner. No se usa public bucket ni upsert. Los nombres de archivo son aleatorios y nuevos en cada cambio; no se sobrescriben rutas compartidas.

Se guarda storage://trip-avatars/trip/profile/file.jpg en trip_members.avatar_url. La interfaz genera URLs firmadas de una hora, renueva a los 45 minutos y conserva inicial como fallback. Las URLs HTTPS anteriores siguen funcionando. Al guardar, primero se sube el archivo y se actualiza el perfil; si falla el perfil se intenta retirar la subida nueva; solo despues del guardado se intenta retirar la foto anterior propia. No se guarda la foto en Git. Si falla la limpieza, puede quedar un archivo huerfano que no afecta el perfil.

Compilacion y pruebas locales ejecutadas; carga real y pruebas SQL de Storage pendientes de aplicar la migracion y probar con el usuario. El instalador completo incorpora 010 solo para proyectos nuevos.

## Itinerario compacto y perfil sin selector de color (9/12/2026)

Se retiro el campo Tu color del perfil; guardar nombre/foto no modifica el color de respaldo existente. El usuario confirmo 010 aplicada y avatar guardado correctamente. Itinerario permite combinar ciudad, autor de propuesta (no asistentes) y busqueda por nombre sin tildes. Filtra actividades con fecha, Sin fecha y transportes/alojamientos. Las alertas de superposicion siguen calculandose contra la agenda original, aunque otra propuesta quede oculta por filtros. No se filtra Inicio ni Grupo.

Se quito la columna externa de fecha/hora y ciudad de cada actividad programada; la fecha/hora queda una sola vez dentro de la tarjeta y la ciudad se destaca con mayusculas y negrita. No cambian los detalles al abrir una propuesta, las fotos, los datos guardados ni los permisos. 29 pruebas aprobadas y build correcto; no requiere SQL.

## Solo filtro por ciudad (9/12/2026)

Por correccion del usuario se retiraron Propuesto por y Buscar lugar o propuesta. Itinerario conserva un unico selector Todas las ciudades / ciudad, aplicado tambien a Sin fecha y transportes/alojamientos. Resto de tarjetas y opciones sin cambios. Esta nota reemplaza la interfaz de tres filtros de la seccion anterior.

## Acceso a vuelos/trenes y alojamientos desde Inicio (9/12/2026)

Nuevo boton debajo de Ver lugares, dentro del bloque verde de Inicio. Abre Itinerario, restablece Todas las ciudades y Todo el grupo y enfoca/desplaza al encabezado de Transportes y alojamientos. Reutiliza los registros existentes, sin nueva pantalla, duplicados ni cambios SQL. Espacio del bloque inicial ajustado en celulares para los dos botones. Compilacion TypeScript/Vite/PWA correcta.

## Reservas destacadas y datos visibles (9/12/2026)

Boton de Inicio renombrado Transportes y alojamientos. Seccion del itinerario con encabezado verde, cantidad de reservas y acceso Agregar; sigue usando datos existentes. Tarjetas con iconos por tipo, recorrido, salida/llegada con etiqueta propia y hora local, empresa/numero de vuelo o tren, codigo de reserva grande, notas y direccion de alojamiento cuando existen. Mantiene apertura al formulario y autorizaciones de borrado.

Mas opciones agrega campo explicito Aerolinea y numero de vuelo / Empresa y numero de tren, reutilizando logistics.company y sus permisos existentes. Valores anteriores de company preservados si la entrada de funcion no trae ese campo; campo editado vacio permite quitarlo. Los codigos ya guardados en reservation y notas se muestran sin requerir nueva carga. 30 pruebas aprobadas y build correcto. No requiere SQL.

## Orden continuo de propuestas (9/12/2026)

Itinerario muestra primero las propuestas con fecha, despues las propuestas Sin fecha, y al final Transportes y alojamientos. Las reservas no interrumpen las propuestas. Se mantienen filtro de ciudad, encabezado verde, codigos visibles y acceso directo de Inicio mediante el mismo ref. Comprobacion de orden y compilacion correctas, sin SQL.

## Gastos compartidos (9/12/2026)

Mi viaje abre Presupuesto; pestaña Actividades retirada para no duplicar Mi itinerario. Presupuesto incorpora gastos compartidos en EUR: descripcion, total pagado, pagador y participantes seleccionables, todos los integrantes actuales marcados por defecto. Se puede elegir cuatro de seis o cualquier subconjunto no vacio. El pagador puede no estar incluido. Se conserva actividad opcional. Se muestra reparto antes de guardar, historial del grupo, saldos pagado/parte/saldo y sugerencias de pagos para equilibrar las cuentas. No se ejecutan transferencias ni se registran devoluciones automaticamente.

Los calculos usan centavos enteros. Restos de centavos se distribuyen deterministamente por UUID ordenado para conservar el total exacto. Los saldos se recalculan con los gastos actuales; no se guardan deudas derivadas ni se mezclan con costos estimados. Presupuesto estimado por ciudad/categoria/participacion conservado en bloque plegable.

Aplicar SOLO 011_shared_expenses.sql sobre 001-010. Agrega paid_by y participant_ids a expenses; registros anteriores mantienen participant_ids NULL y no crean deuda hasta editar su reparto. Nuevos INSERT sin lista usan integrantes actuales en el servidor. Trigger valida monto positivo, dos decimales, pagador del viaje, 1-6 participantes unicos y del viaje; preserva identidad del autor y viaje. Grant UPDATE explicito y politica propia; INSERT/DELETE previos y autor estable se conservan. Se permite editar/eliminar solo gastos cargados por el perfil autor, aunque haya indicado otro pagador; owner no recibe privilegios extra. Confirmacion antes de eliminar, sin Deshacer.

37 pruebas locales aprobadas, incluyendo 100 casos de repartos, centavos sobrantes, seis/cuatro integrantes, pagador excluido, edicion, borrado y gastos viejos sin asignar. Compilacion correcta. SQL de seguridad en supabase/tests/shared_expenses.sql preparado pero no ejecutado contra PostgreSQL. Migracion 011 pendiente del usuario; hasta aplicarla, guardar muestra indicacion de configuracion. No cambia datos de propuestas, reservas, perfiles ni recuperacion.


## Fechas de propuestas (012)
Cada nueva propuesta requiere un dia de estadia; llegada incluida y salida excluida. Madrid: 1 al 3 de enero. Horario opcional, separado de la fecha. Se conservan las propuestas anteriores. Aplicar solo supabase/migrations/012_activity_dates.sql en la base existente; no repetir el instalador. La validacion tambien corre en el servidor y conserva RLS y permisos explicitos. Las otras ciudades usan sus fechas en Mi viaje > Configuracion. Las reservas de transporte no cambian.
