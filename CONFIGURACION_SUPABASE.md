# Supabase: acceso por enlace privado, sin correo ni contraseña

Proyecto: nlxogualteihhixmzwjg. URL y clave publishable ya están en .env, excluido de Git. El usuario confirmó que instaló correctamente 001-005, habilitó Anonymous, ingresó como organizador y conservó la sesión al cerrar y abrir el navegador. Dar instrucciones de un paso por vez.

## Actualización actual: eliminar contenido propio

La base del usuario ya está instalada: ejecutar SOLO supabase/migrations/006_own_content_removal.sql, una vez, en SQL Editor. No volver a ejecutar INSTALACION_COMPLETA.sql sobre esta base. No cambia cuentas, invitaciones ni perfiles.

La interfaz muestra la papelera solamente para lugares manuales, propuestas y comentarios del autor actual. El servidor usa current_member_user_id para verificarlo, sin excepción para owner. Se retiran de la interfaz con marca de fecha para permitir Deshacer y conservar pagos y datos vinculados de otros viajeros. Los lugares precargados no se eliminan. La selección del contenido visible es compatible con la versión previa del esquema: las demás funciones siguen operativas antes de aplicar 006; intentar eliminar en ese momento muestra una instrucción para aplicar la migración.

Pruebas de base nuevas: supabase/tests/own_content_removal.sql, solo en desarrollo. Verifica autorización, rol owner sin privilegio de borrado ajeno, código de perfil estable, preservación de comentarios/pagos, deshacer y rechazo de DELETE/UPDATE directos. Todavía no ejecutadas contra PostgreSQL en esta sesión.

## Configuración inicial del panel (ya realizada)

Authentication → Sign In / Providers → Anonymous → Enable anonymous sign-ins → Guardar. Según la versión puede figurar como Providers. Las altas anónimas necesitan que no esté bloqueada globalmente la creación de usuarios Auth.

Conservar Data API habilitada, RLS automático y Grant API access to new tables automatically DESACTIVADO. Los SQL incluyen los permisos explícitos. No hacen falta SMTP ni contraseñas de viajeros. En pasos posteriores desactivar proveedores Email/Phone que no se usarán, conservando Anonymous.

Referencia: https://supabase.com/docs/guides/auth/auth-anonymous

## SQL para la base nueva (después del paso del panel)

Archivo: supabase/INSTALACION_COMPLETA.sql. Combina 001-006 en una única transacción: estructura, catálogo de 100 lugares, permisos y nuevo acceso. Ejecutar una sola vez en la base nueva. NO ejecutar además las migraciones individuales después.

Regenerar el archivo con npm.cmd run sql:prepare. Si otro entorno ya aplicó 001-004, aplicar únicamente 005_anonymous_invitations.sql. No usar el instalador completo sobre tablas existentes.

La plantilla invite-template.sql es legada. La migración 005 desactiva el trigger de altas por email y mantiene privada la tabla antigua para no borrar datos.

## Primer acceso del organizador

Después del instalador, ejecutar supabase/CREAR_ACCESO_ORGANIZADOR.sql desde SQL Editor, rol postgres. Devuelve un token aleatorio de organizador, de un solo uso y válido 24 horas. Esa función no está disponible a los clientes de la app.

Abrir personalmente URL-DE-LA-APP/#invite=TOKEN-DEVUELTO, escribir el nombre y guardar el código personal. Ese primer enlace es SOLO para el organizador: no compartirlo con amigos.

Luego generar el enlace para amigos en Mi viaje → Configuración → Invitaciones del viaje. El enlace de amigos no concede rol owner. Generar otro invalida los anteriores. También se pueden invalidar sin generar otro. No se envían mensajes automáticamente: se copia el enlace y se comparte por WhatsApp.

## Acceso y recuperación

Cada amigo abre el enlace, escribe su nombre y presiona Ingresar al viaje. La app crea una sesión anónima y el servidor valida token, vencimiento, nombre y seis plazas. Escribir el nombre de otra persona NO recupera su identidad.

El navegador recuerda la sesión. Para otro dispositivo, abrir la app y elegir Ya tengo un perfil, e ingresar el código personal. Recuperar no ocupa otra plaza ni cambia propuestas, gastos, comentarios o roles.

Al usar o regenerar el código, el anterior deja de funcionar: guardar el nuevo. Las sesiones ya abiertas siguen activas. Invalidar invitaciones no expulsa miembros ni bloquea códigos personales.

Si se pierde la pantalla inicial del código pero la sesión sigue activa, se puede generar otro desde Configuración. Si se pierden todas las sesiones y el código, no existe recuperación automática mediante el nombre.

## Diseño y privacidad

- UUID de perfil estable, separado del usuario Auth de cada dispositivo. europa_private.device_bindings vincula dispositivos con perfiles.
- RLS comprueba esa vinculación. Una sesión anónima sin invitación validada no ve el viaje.
- Tokens: 32 bytes aleatorios; solo se almacena SHA-256. El secreto va en el fragmento URL, no en parámetros ni Referer.
- Recuperación: selector de 8 caracteres y secreto aleatorio de 128 bits, almacenado con bcrypt y sal. Solo se muestra al generarlo.
- Límites de recuperación: 5 intentos por código/15 minutos, 10 por sesión/15 minutos y 60 globales/15 minutos. Los límites por código y global no se reinician creando otras sesiones.
- Los fallos DEVUELVEN JSON en lugar de lanzar excepciones, para no revertir contadores. No se usa espera activa.
- Las altas también tienen límites por sesión/global y bloquean la fila del viaje para comprobar seis plazas de forma atómica.
- Tokens, hashes, dispositivos y contadores viven en un esquema privado con RLS y sin GRANT directo a anon/authenticated.
- Las RPC públicas tienen GRANT EXECUTE explícito. Bootstrap de organizador solo se concede a postgres.
- Los límites globales pueden pausar temporalmente el acceso de todos ante abuso. No reemplazan los límites IP de Auth. Si aumenta la exposición, evaluar CAPTCHA gratuito adicional.
- Recuperar no revoca dispositivos anteriores. La revocación selectiva de dispositivos es una mejora futura.

Referencia de permisos: https://supabase.com/docs/guides/api/securing-your-api

## Pruebas todavía pendientes en Supabase

Después del instalador, en un proyecto de desarrollo, ejecutar supabase/tests/rls.sql y supabase/tests/anonymous_access.sql. Terminan con ROLLBACK; no usan usuarios reales.

El segundo prueba token inválido, seis plazas, nombre ajeno, hash privado, recuperación con los mismos planes/comentarios/gastos, código anterior rechazado, límites entre sesiones y revocación de enlaces. No se ejecutaron todavía contra PostgreSQL desde este entorno.

Después probar dos dispositivos reales: sesión recordada, propuestas/comentarios en vivo y recuperación. Probar también dos altas simultáneas cuando quede una plaza: el total debe seguir siendo seis. Una compilación local no demuestra por sí sola la seguridad SQL.

No eliminar cuentas Auth con sesiones en uso. El perfil recuperado es independiente del usuario Auth original, pero borrar una cuenta elimina la vinculación de ese dispositivo.

## Publicación

localhost solo sirve en esa computadora. Antes de compartir con amigos, publicar sobre HTTPS. El workflow de Pages conserva las dos variables públicas de Supabase como secrets de Actions y la ruta /Europa2027/.

No subir tokens privados, códigos personales ni reservas a Git. El código estático puede ser público; los datos quedan detrás de Auth, RLS y permisos.

## Actualizacion: fotos de los 100 lugares (4/12/2026)

Las cinco ciudades tienen fotografias locales del catalogo, con autor, licencia y enlace al original. Los creditos completos estan en FOTOS_LUGARES.md y en la aplicacion. Las imagenes se cargan al necesitarlas y no se incluyen en la precarga masiva de la PWA. Las fotos personalizadas existentes se conservan; los lugares manuales no reciben imagenes por coincidencia de nombre.

La descarga se realiza con npm.cmd run photos:fetch, sin claves ni escrituras remotas. Seis selecciones se fijaron manualmente tras revisar las imagenes; sus reemplazos fueron descargados y comprobados.

Para la base existente con 001-006 aplicadas, ejecutar unicamente supabase/migrations/007_catalog_photos.sql despues de completar las correcciones. Agrega photo_source_url y su GRANT UPDATE explicito, y completa fotos vacias del catalogo. No modifica RLS ni reemplaza fotos personalizadas. El instalador completo 001-007 queda reservado a bases nuevas. El usuario confirmo la ejecucion correcta de 007 en Supabase y las fotos visibles en la aplicacion.

El usuario confirmo la instalacion inicial, el acceso anonimo del organizador, la persistencia de su sesion y el borrado propio con 006. El servidor actual usa http://localhost:5173/. Siguen pendientes las pruebas SQL y las comprobaciones con dos viajeros. Validacion local: 18 pruebas aprobadas y compilacion correcta (aviso de tamano de paquete).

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

## Gastos compartidos (9/12/2026)

Mi viaje abre Presupuesto; pestaña Actividades retirada para no duplicar Mi itinerario. Presupuesto incorpora gastos compartidos en EUR: descripcion, total pagado, pagador y participantes seleccionables, todos los integrantes actuales marcados por defecto. Se puede elegir cuatro de seis o cualquier subconjunto no vacio. El pagador puede no estar incluido. Se conserva actividad opcional. Se muestra reparto antes de guardar, historial del grupo, saldos pagado/parte/saldo y sugerencias de pagos para equilibrar las cuentas. No se ejecutan transferencias ni se registran devoluciones automaticamente.

Los calculos usan centavos enteros. Restos de centavos se distribuyen deterministamente por UUID ordenado para conservar el total exacto. Los saldos se recalculan con los gastos actuales; no se guardan deudas derivadas ni se mezclan con costos estimados. Presupuesto estimado por ciudad/categoria/participacion conservado en bloque plegable.

Aplicar SOLO 011_shared_expenses.sql sobre 001-010. Agrega paid_by y participant_ids a expenses; registros anteriores mantienen participant_ids NULL y no crean deuda hasta editar su reparto. Nuevos INSERT sin lista usan integrantes actuales en el servidor. Trigger valida monto positivo, dos decimales, pagador del viaje, 1-6 participantes unicos y del viaje; preserva identidad del autor y viaje. Grant UPDATE explicito y politica propia; INSERT/DELETE previos y autor estable se conservan. Se permite editar/eliminar solo gastos cargados por el perfil autor, aunque haya indicado otro pagador; owner no recibe privilegios extra. Confirmacion antes de eliminar, sin Deshacer.

37 pruebas locales aprobadas, incluyendo 100 casos de repartos, centavos sobrantes, seis/cuatro integrantes, pagador excluido, edicion, borrado y gastos viejos sin asignar. Compilacion correcta. SQL de seguridad en supabase/tests/shared_expenses.sql preparado pero no ejecutado contra PostgreSQL. Migracion 011 pendiente del usuario; hasta aplicarla, guardar muestra indicacion de configuracion. No cambia datos de propuestas, reservas, perfiles ni recuperacion.


## Fechas de propuestas (012)
Cada nueva propuesta requiere un dia de estadia; llegada incluida y salida excluida. Madrid: 1 al 3 de enero. Horario opcional, separado de la fecha. Se conservan las propuestas anteriores. Aplicar solo supabase/migrations/012_activity_dates.sql en la base existente; no repetir el instalador. La validacion tambien corre en el servidor y conserva RLS y permisos explicitos. Las otras ciudades usan sus fechas en Mi viaje > Configuracion. Las reservas de transporte no cambian.
