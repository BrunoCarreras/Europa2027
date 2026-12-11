# Pendientes — acceso actualizado

## Configuración paso por paso

- [x] Proyecto Supabase y variables públicas locales.
- [x] Frontend sin email, contraseñas ni OTP.
- [x] Migración 005: invitación, perfil estable, recuperación y límites de intentos.
- [x] Instalador único de 001-005 para base nueva, con GRANT explícitos.
- [x] Activar Anonymous sign-ins.
- [ ] Confirmar que las altas Auth no estén bloqueadas globalmente; desactivar proveedores Email/Phone que no se usan.
- [x] Ejecutar instalador inicial 001-005 (confirmado por el usuario).
- [ ] Aplicar solamente 006_own_content_removal.sql para habilitar eliminar contenido propio.
- [ ] Ejecutar pruebas SQL en desarrollo y corregir fallos antes de usar datos reales.
- [x] Crear token de organizador e ingresar personalmente.
- [x] Sesión y perfil conservados al cerrar y abrir (confirmado por el usuario).
- [ ] Guardar código personal y generar enlace para amigos desde la app.
- [ ] Probar recuperación real, privacidad y conservación de planes y gastos.
- [ ] Probar dos altas simultáneas para la última plaza.

## Datos del viaje

- [ ] Fechas de ciudades y cambio EUR/USD manual.
- [ ] Completar los seis nombres y colores desde la app.
- [ ] Verificación individual de precios, horarios, direcciones, coordenadas y webs de los 100 lugares.
- [ ] Fotos con atribución y coordenadas verificadas.
- [ ] Cargar transportes y alojamientos comprados.

## Publicación

- [ ] Crear commits desde un entorno con escritura en .git; esta sesión la tiene de solo lectura.
- [ ] Secrets de Actions, Pages y publicación HTTPS.
- [ ] Dos teléfonos, PWA instalada, sesión persistente y recuperación.
- [ ] Revisar actualización de PWA y comportamiento sin conexión.

## Mejoras posteriores

Separar las demás pantallas de App.tsx; revocar dispositivos específicos; paginación; borrado recuperable; exportación de agenda; push; conciliación de deudas.

## Eliminación propia

- [x] Papeleras condicionales, confirmación y Deshacer para lugares manuales, propuestas y comentarios propios.
- [x] RPC con verificación de autor estable, GRANT explícito y sin privilegio extra para owner.
- [x] Pagos y comentarios vinculados conservados; la propuesta retirada deja de contar en agenda y estimados.
- [ ] Probar 006 con la base real y dos viajeros, incluyendo intento de borrar contenido ajeno.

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
