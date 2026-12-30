# Estado del proyecto

## Fase 0.1 · Arquitectura y documentación

Fusionada en main. Incluye el mapa de carpetas, las reglas para ubicar y documentar archivos, el alcance y el plan.

## Fase 0.2 · Entorno local

Lista para revisión. La portada de Flutter Web consulta la API de ASP.NET Core seleccionada para el proyecto. El [README](../README.md) documenta cómo compilar y arrancar ambos componentes.

| Verificación | Resultado observado |
| --- | --- |
| `dotnet build backend/src/GdTickets.Api.csproj -v minimal` | Compilación correcta, 0 advertencias y 0 errores. |
| `flutter analyze` en frontend | No issues found. |
| `flutter build web --no-web-resources-cdn` en frontend | Generó build/web. Flutter emitió un aviso del empaquetador de fuentes sobre CupertinoIcons. |
| GET /api/health | HTTP 200 con respuesta `{"status":"ok"}`. |
| Chrome local | La portada mostró «API conectada» a 1280 y 390 píxeles de ancho. |
| `psql --version` | PostgreSQL 16.16. |
| `pg_isready -h 127.0.0.1 -p 5432` | accepting connections. Servicio postgresql-x64-16 en ejecución y arranque automático. |

Quedan pendientes las pruebas de conexión autenticada desde la API y las operaciones de datos. Esta subfase aún carece de funciones que persistan datos.


## Fase 1.1 · Administrador inicial y sesión

Disponible para revisión. Apliqué `database/migrations/001_access.sql` con `psql -v ON_ERROR_STOP=1` en un clúster temporal de PostgreSQL 16 aislado del servicio habitual. Usé una cuenta ficticia y detuve PostgreSQL al terminar.

| Verificación | Resultado observado |
| --- | --- |
| `dotnet build backend/src/GdTickets.Api.csproj -v minimal` | Compilación correcta, 0 advertencias y 0 errores. |
| `flutter analyze` | Sin hallazgos después de corregir un aviso de estilo. |
| `flutter build web --no-web-resources-cdn` | Generó build/web. Se repitió el aviso de Flutter sobre la fuente CupertinoIcons, sin impedir la compilación. |
| `dotnet GdTickets.Api.dll bootstrap-admin` | El primer alta se registró y la segunda se rechazó en la misma base. |
| `POST /api/access/login` | HTTP 200 con credenciales válidas, 401 con clave incorrecta y 403 sin el encabezado esperado. |
| `GET /api/access/session` y `POST /api/access/logout` | La sesión se recuperó con HTTP 200. Al salir, HTTP 204 y la consulta posterior devolvió 401. |
| Límites de acceso | HTTP 401 tras 31 minutos simulados de inactividad y 13 horas de vigencia simulada. Cinco errores bloquearon la cuenta. Al simular el vencimiento del bloqueo, el acceso volvió a responder 200. |
| `SELECT action, count(*) FROM access_events GROUP BY action` | Registró 1 alta, 1 bloqueo, 4 intentos fallidos previos al bloqueo, 4 ingresos y 1 cierre durante la prueba de API. |
| Chrome | Verifiqué el formulario a 390 y 1280 píxeles. Inicié sesión desde el formulario de escritorio y confirmé que se mantuvo al recargar. |

La gestión de operadores, permisos y consulta de auditoría corresponden a la subfase 1.2. El restablecimiento por correo y la prueba con HTTPS corporativo quedan pendientes.


## Fase 1.2 · Operadores, permisos y auditoría

Disponible para revisión. Agregué el panel de administración, el alta de operadores sin permisos, la gestión de cuentas activas, la contraseña temporal de 24 horas y el historial de cambios.

| Verificación | Resultado observado |
| --- | --- |
| `dotnet build backend/src/GdTickets.Api.csproj -v minimal` | Compilación correcta, 0 advertencias y 0 errores. |
| `flutter analyze` y `flutter build web --no-web-resources-cdn` | Análisis sin hallazgos y compilación web exitosa. Se repitió el aviso de Flutter sobre CupertinoIcons. |
| `psql -v ON_ERROR_STOP=1 -f database/migrations/002_operator_management.sql` | Migración aplicada después de 001 en un clúster aislado de PostgreSQL 16. Una segunda ejecución detectó las columnas existentes y terminó correctamente. |
| `POST /api/access/admin/operators` | HTTP 201 con cuenta activa, cero permisos y contraseña temporal. Correo repetido: HTTP 409. |
| API de administración y sesión | HTTP 401 sin sesión y 403 para operadores. Validé el rechazo de permisos desconocidos, la concesión de permisos, la desactivación, la reactivación y la revocación de sesiones. |
| `POST /api/access/password` y restablecimiento | HTTP 204 al cambiar la clave, 400 para una clave insuficiente y 401 al consultar una sesión revocada o usar una clave temporal expirada. |
| `GET /api/access/admin/audit` | HTTP 200 para administración. Confirmé actor, fecha, valores anteriores y nuevos, consulta de eventos anteriores y ausencia de credenciales en el resultado. |
| Chrome con PostgreSQL aislado | Creé un operador desde el formulario de escritorio. A 390 píxeles se mostró como activo y sin permisos, y la auditoría mostró el alta y su actor. |

La base oficial se preparará con las mismas migraciones al desplegar. Los permisos de tickets quedaron disponibles para asignar y se aplicarán a las operaciones de la ficha al implementarlas. El restablecimiento del administrador por correo y la prueba con HTTPS corporativo siguen pendientes.

## Fase 2.1 · Sincronización de Gmail

Implementé la lectura de Recibidos, el almacenamiento del MIME original y sus adjuntos en PostgreSQL, y una bandeja web con acceso controlado.

| Verificación | Resultado observado |
| --- | --- |
| `dotnet build backend/src/GdTickets.Api.csproj` | Compilación correcta, 0 advertencias y 0 errores. |
| `psql -v ON_ERROR_STOP=1 -f database/migrations/003_gmail_intake.sql` | Migración aplicada después de 001 y 002 en PostgreSQL 16 aislado. |
| Gmail simulado con el transporte HTTP de la API | Dos páginas por ciclo. Importé el primer correo, omití su respuesta y un hilo anterior al corte. El primer ciclo ingresó un ticket. El siguiente ingresó cero. Asunto, remitente, cuerpo y bytes del adjunto coincidieron. |
| `GET /api/access/tickets/` y descarga del adjunto | Comprobé HTTP 401 sin sesión y 403 para un operador sin permiso. El administrador consultó el detalle y descargó el adjunto con HTTP 200. |
| `flutter analyze --no-pub` | Sin hallazgos tras corregir un aviso de estilo. |

| `flutter build web --no-web-resources-cdn --no-pub` | Compilación correcta. Flutter volvió a emitir el aviso de la fuente CupertinoIcons. |
| Chrome con PostgreSQL aislado | Inicié sesión, abrí la bandeja y consulté el correo simulado. Revisé en 390 píxeles el remitente, el cuerpo y el acceso al adjunto. |

La prueba con un buzón Google Workspace autorizado queda pendiente. La [guía para jefatura](gmail.md) documenta la preparación del cliente OAuth de Soporte TI.

## Fase 2.2 · Ficha, catálogos y relaciones

Implementé la ficha operativa sin sobrescribir el correo original. Incorporé catálogos, área por remitente, correlativos y vínculos auditados.

| Verificación | Resultado observado |
| --- | --- |
| `dotnet build backend/src/GdTickets.Api.csproj` y `flutter analyze --no-pub` | Backend compilado y análisis Flutter sin hallazgos. |
| `flutter build web --no-pub --no-web-resources-cdn` | Compilación web correcta. Se repitió el aviso de la fuente CupertinoIcons. |
| Migraciones de PostgreSQL 16 en clúster aislado usando `psql -v ON_ERROR_STOP=1` | Apliqué 001 a 005. La carga creó 58 servicios y el servicio de prueba conservó 240 minutos de solución. |
| `GET /api/access/tickets/?query=Correo` | Un correo atrasado movió los correlativos de diciembre de 1 a 2 aun con el filtro activo. Enero del año siguiente quedó en 1. |
| `POST /api/access/tickets/{id}/operations` | Guardado HTTP 204; revisión antigua, HTTP 409. Confirmé que el asunto y el cuerpo originales permanecieron intactos. |
| `POST /api/access/admin/catalog` y `GET /api/access/tickets/{id}/operations` | Creé área, colaborador y cola. La ficha obtuvo el área por correo. Desactivé la cola y conservó su referencia. |
| Permisos y auditoría | HTTP 401 sin sesión, 403 al editar el estado con permiso solo de contacto y 204 al registrar la hora de contacto. La auditoría mostró actor, fecha y valores anterior y nuevo. |
| `POST /api/access/tickets/{id}/links` | HTTP 204 en ambos sentidos y un solo vínculo visible. HTTP 400 al intentar vincular un ticket consigo mismo. |
| Chrome con datos sintéticos | Abrí la bandeja y el historial. Guardé una edición desde el formulario y confirmé HTTP 204. Revisé el detalle a 1280 y 390 píxeles. |

La consola de Windows rechazó caracteres acentuados en las inserciones de prueba pasadas con `psql -c`. Repetí con datos sintéticos ASCII y apliqué el catálogo desde su archivo SQL UTF-8. El cierre y el cálculo de cumplimiento siguen en la fase 3. La prueba con Gmail real sigue pendiente.

## Fase 3.1 · Calendario laboral y catálogos

Implementé un calendario semanal configurable y excepciones por fecha, con cálculo de minutos hábiles en la zona de Santiago. Agregué la administración de estados y la habilitación de responsables. Las instalaciones nuevas comienzan con catálogos y calendario vacíos.

| Verificación | Resultado observado |
| --- | --- |
| `dotnet build backend/src/GdTickets.Api.csproj` y `flutter analyze --no-pub` | Backend compilado sin advertencias ni errores. Análisis Flutter sin hallazgos. |
| `flutter build web --no-pub --no-web-resources-cdn --no-wasm-dry-run` | Compilación correcta. Se repitió el aviso de CupertinoIcons. |
| Migraciones 001 a 006 con `psql -v ON_ERROR_STOP=1` en PostgreSQL 16 aislado | Creé las tablas y verifiqué que los catálogos y el calendario tenían cero filas. |
| Vista previa del calendario | Dio 0 minutos sin jornadas, 180 al cruzar un fin de semana, 90 con un feriado o una jornada especial de 90 minutos y 600 al volver a aplicar el lunes completo tras desactivar la excepción. |
| API de calendario | Una jornada duplicada devolvió HTTP 409. Verifiqué HTTP 401 sin sesión y 403 para un operador. El historial guardó actor y valores anterior y nuevo. |
| Estados y responsables | Rechacé la asignación de un responsable que aún no estaba habilitado. Después de habilitarlo y asignarlo, desactivé el estado y el responsable y comprobé que se conservaron ambas referencias. |
| Chrome | Verifiqué el calendario en escritorio y a 390 píxeles. Edité una jornada desde el formulario y confirmé HTTP 200 con la API y PostgreSQL en ejecución. |
| `pg_dump -Fc` y `pg_restore --no-owner --no-acl --single-transaction --exit-on-error` | Restauré 10 tablas y un estado ficticio en otra base vacía de la instancia temporal. |

La [guía de PostgreSQL](postgresql.md) incluye las consultas de creación, las migraciones y el procedimiento de traslado. Las pruebas usaron instancias aisladas. El cálculo de cumplimiento al cerrar un ticket corresponde a la fase 3.2.

## Fase 3.2 · Cierre y cumplimiento

Implementé la fecha efectiva de cierre, la confirmación auditada, el resultado de cumplimiento y el registro manual de solución y colación.

| Verificación | Resultado observado |
| --- | --- |
| `dotnet build backend/src/GdTickets.Api.csproj` y `flutter analyze --no-pub` | Backend compilado sin advertencias ni errores. Análisis Flutter sin hallazgos. |
| `flutter build web --no-pub --no-web-resources-cdn --no-wasm-dry-run` | Compilación correcta. Se repitió el aviso de CupertinoIcons. |
| Migraciones 001 a 007 con `psql -v ON_ERROR_STOP=1` | Apliqué todos los archivos en PostgreSQL 16 temporal e ingresé dos correos ficticios. |
| `POST /api/access/tickets/{id}/closure` | HTTP 422 sin portafolio o calendario, 400 al cerrar antes de las fechas registradas y 409 con una revisión obsoleta. HTTP 403 al intentar cerrar o corregir sin el permiso correspondiente. |
| Cierre al límite y corrección | Guardé 180 minutos hábiles entre viernes y lunes con objetivo de 180 y resultado Cumple. Corregí a 181 y pasó a No cumple. Entre ambas operaciones cambié el servicio y el calendario. El ticket conservó su objetivo de 180 minutos, la confirmación y el calendario originales. La auditoría registró ambos resultados. |
| Colación y solución | Registré una colación de 50 minutos y la hora de solución. El cálculo mantuvo los 180 minutos hábiles entre recepción y cierre efectivo. |
| Chrome | Cerré el segundo ticket desde el formulario. Verifiqué HTTP 204 y revisé en 1280 y 390 píxeles la fecha efectiva, la confirmación, el tiempo de atención, el objetivo y el resultado. |

Las pruebas usaron bases aisladas. El README y la guía de PostgreSQL indican cómo preparar una base nueva y qué agrega la migración 007.

## Fase 4.1 · Tablero administrativo

Implementé el tablero que se muestra al administrador al iniciar sesión. El período usa la fecha de recepción en Santiago. Los recuentos reflejan el estado y cumplimiento actuales de esa selección. Esta subfase no agrega migraciones.

| Verificación | Resultado observado |
| --- | --- |
| `dotnet build backend/src/GdTickets.Api.csproj` y `flutter analyze --no-pub` | Compilación del backend sin errores ni advertencias. Análisis Flutter sin hallazgos. |
| `flutter build web --no-pub --no-web-resources-cdn --no-wasm-dry-run` | Compilación web correcta. Se repitió el aviso de CupertinoIcons. |
| `GET /api/access/admin/dashboard?from=2026-12-01&until=2026-12-31` con datos sintéticos | 5 recibidos, 3 sin cerrar, 2 cerrados, 1 que cumple y 1 que no cumple. Un estado inactivo con tickets siguió apareciendo en el desglose. |
| Límites y períodos de recepción | Comprobé los límites de noviembre, diciembre y enero en hora de Santiago, el acumulado anual y un período sin tickets. Los cierres registrados en enero se contaron en diciembre cuando la recepción fue en diciembre. |
| Acceso y entradas inválidas | HTTP 401 sin sesión, HTTP 403 para operador con lectura de tickets y HTTP 400 para un rango invertido o incompleto. |
| Chrome | El tablero abrió al iniciar sesión. Cambié de Mes a Año y confirmé que se consultó el período anual. Revisé el resultado a 1280 y 390 píxeles. |

La validación se hizo en PostgreSQL temporal. La prueba integral en el notebook queda descrita en la [fase 4.3 del plan](plan.md).

## Fase 4.2 · Exportación a Excel

Implementé la descarga XLSX desde el tablero del administrador. Permite seleccionar un intervalo de recepción y elegir y ordenar las 18 columnas operativas. Esta subfase no agrega migraciones.

| Verificación | Resultado observado |
| --- | --- |
| `dotnet build backend/src/GdTickets.Api.csproj` y `flutter analyze --no-pub` | Compilación del backend sin errores ni advertencias. Análisis Flutter sin hallazgos. |
| `flutter build web --no-pub --no-web-resources-cdn --no-wasm-dry-run` | Compilación web correcta. Se repitió el aviso de CupertinoIcons. |
| `GET /api/access/admin/export/columns` y `POST /api/access/admin/export` | 18 columnas disponibles. Descargué archivos con todas las columnas, un orden parcial y un rango vacío. El rango respetó ambos límites en hora de Santiago y conservó los correlativos del período completo. |
| Permisos y validación | HTTP 401 sin sesión, 403 para operador con lectura de tickets o POST sin el encabezado requerido, y 400 para rango invertido o selección inválida, duplicada o vacía. |
| Archivos abiertos con lector XLSX | Verifiqué encabezados, grupos HORAS, filtro, fechas nativas y duraciones de 30 y 36 horas. Comprobé texto literal con signos de fórmula, manejo de texto largo, saltos de línea y celdas vacías en tickets sin cerrar. Revisé una vista previa del archivo parcial. |
| Chrome | Quité la selección, marqué Número y Ticket, los reordené y descargué el archivo. Abrí la descarga y verifiqué los encabezados Ticket y Número, cuatro tickets del rango y los ceros iniciales. Revisé el selector a 1280 y 390 píxeles. |

Usé PostgreSQL temporal y correos ficticios. La prueba en el notebook con un buzón autorizado se realizará en la fase 4.3.

## Fase 4.3 · Prueba integral en el notebook

Preparé una instancia PostgreSQL de desarrollo separada en `127.0.0.1:55441`. Creé `gd_tickets_dev` y su rol exclusivo, apliqué las migraciones y dejé GD-Tickets escuchando en `127.0.0.1:5089`. La instancia habitual no recibió cambios.

| Verificación | Resultado observado |
| --- | --- |
| `initdb --auth=scram-sha-256`, `pg_ctl` y migraciones 001 a 007 con `psql -v ON_ERROR_STOP=1` | El servidor respondió en 55441. Confirmé el destino `gd_tickets_dev:gd_tickets_dev_app:55441` y el rechazo del rol al conectar a `postgres`. |
| Creación inicial e inicio de sesión | Creé el administrador inicial en la base dedicada. Guardé las credenciales localmente con protección de Windows. |
| Sincronización con transporte Gmail simulado | El primer ciclo creó un ticket y el siguiente cero. Comprobé el cuerpo del correo y la descarga de un adjunto ficticio desde la API. |
| Operadores y ficha | Verifiqué el cambio de contraseña temporal, el rechazo de lectura antes de conceder el permiso, el acceso posterior a la bandeja y el rechazo del tablero al operador. El ticket tomó el área del colaborador. |
| Cierre y auditoría | Cerré el ticket con 180 minutos hábiles frente a un SLA de 180. El estado quedó Cerrado, el resultado Cumple y el cierre apareció en el historial. |
| Dashboard y Excel | El período por recepción devolvió 1 ticket, 1 cierre y 1 cumplimiento. Abrí el XLSX generado y comprobé seis columnas, un ticket y las duraciones nativas de tres horas. |
| Chrome | Entré al tablero en la instalación del notebook y abrí la ficha cerrada. Verifiqué la presentación a 1280 y 390 píxeles. |

El recorrido local con datos ficticios quedó verificado. Aún falta verificar el buzón real de Google Workspace y el despliegue corporativo. Detallé los pasos de ingreso y reinicio en la [guía de prueba integral local](prueba-integral.md).

## Prueba local con Gmail personal

Agregué el modo OAuth de escritorio y su [guía](gmail-personal.md). El token se cifra con DPAPI para el usuario de Windows y la importación personal exige una base de desarrollo local y una etiqueta de prueba. Actualicé la guía corporativa para identificar el buzón de Soporte TI y la cuenta de jefatura.

- Compilé con `dotnet build backend/src/GdTickets.Api.csproj -o <carpeta-aislada>`. Resultado de 0 errores y 0 advertencias. Usé una salida aislada porque la API de desarrollo tenía abierto el archivo de compilación habitual.
- Ejecuté un verificador local con `dotnet run --project <ruta>/Verify.csproj`, Gmail simulado y PostgreSQL temporal. Entraron dos correos ficticios etiquetados, uno directo y uno por alias. Se omitieron un original sin etiqueta y un hilo con etiqueta solo en la respuesta. Otro ciclo insertó cero duplicados. Una etiqueta inexistente bloqueó la importación. En modo corporativo sin filtro entró un correo normal.
- Quedan pendientes el consentimiento real de Google y la revisión de los tickets importados en la interfaz. La prueba simulada verificó la inserción en PostgreSQL.

## Primera validación guiada en el notebook

El responsable verificó PostgreSQL 16.16 en el puerto 5432, creó el rol y la base `gd_tickets_dev`, aplicó las migraciones y consultó las tablas. Confirmó la conexión con `SELECT current_database(), current_user, inet_server_port();` y el rol con `SELECT current_user;`.

El alta inicial encontró un bloqueo de la DLL en la compilación habitual (MSB3027 y MSB3021). Repetimos con `dotnet build backend/src/GdTickets.Api.csproj -o $salidaAdmin` y ejecutamos `dotnet (Join-Path $salidaAdmin 'GdTickets.Api.dll') bootstrap-admin`. PostgreSQL devolvió 28P01 al recibir la contraseña nueva del aplicativo como credencial de conexión. Confirmamos el rol en psql y usamos su contraseña existente para conectar. El responsable completó el alta con una contraseña nueva para la web y recibió **Administrador inicial creado.**

El responsable compiló la web con `flutter build web --no-web-resources-cdn`, la copió a `backend/src/wwwroot` e inició la DLL aislada en el puerto 5080 con Gmail desactivado. Confirmó inicio de sesión y navegación. Quedan pendientes la importación real, las acciones de tickets, el cierre y la exportación. El siguiente paso es preparar el cliente OAuth corporativo descrito en [gmail.md](gmail.md) y adaptar GD-Tickets al consentimiento del buzón de Soporte TI.

## Entrega 4.3.1 · Identidad visual y acceso

Preparé la identidad oficial a partir de `documentation/assets/logo-global-data-tickets.jpeg` sin alterar su arte original. Reemplacé los recursos web genéricos, añadí el símbolo compartido en el acceso y cabecera del tablero, organicé el formulario en dos columnas cuando hay 900 px o más y en una columna en pantallas estrechas, y mantuve las mismas llamadas, permisos y mensajes de autenticación. Agregué el control para mostrar u ocultar la contraseña y mejoré la etiqueta de la acción de ingreso. No modifiqué el backend, el esquema de PostgreSQL ni la integración de Gmail.

Registré las reglas de código limpio y los requisitos corporativos aprobados: diseño adaptable, DNS interno HTTPS, respaldo periódico/manual/por detención y Server Manager independiente sin inicio de sesión propio, sujeto a los permisos de Windows. Su implementación es posterior y no se da por validada en esta entrega.

| Verificación | Resultado observado |
| --- | --- |
| Lectura de main y PR | Base 19b709d4f2dacc919772ff711eea4e774d874626, sin PR abiertos al preparar la entrega. |
| `git hash-object` del JPEG de origen | Coincide con el blob b6f90fd67c28e2d34999e76cc58b109b721f330f del repositorio. |
| `magick identify frontend/web/favicon.png frontend/web/icons/*.png frontend/assets/branding/mark.png` | PNG con 48×48, 192×192, 512×512 y marca de 256×256; los iconos maskable tienen margen de seguridad. Revisé visualmente el símbolo recortado. |
| Verificación estática con Python: `json.loads` del manifest, firma PNG y dimensiones IHDR, rutas de favicon/manifest/pubspec e importación de BrandTitle | Manifest válido; seis recursos y sus dimensiones correctos, todas las referencias verificadas. |
| `flutter analyze`, `flutter test test/brand_test.dart`, `flutter build web --no-web-resources-cdn` y prueba junto al backend | Pendientes: el entorno de revisión no tiene los SDK Dart, Flutter ni .NET. Añadí pruebas de widgets, sin ejecutarlas. No se pudo clonar por validación de certificado de la conexión Git; usé la lectura de archivos y la API de GitHub sin desactivar esa verificación. |
| Prueba guiada en el notebook nuevo del responsable | Aceptación funcional confirmada; resultados registrados abajo. |

Archivos modificados: AGENTS.md, README.md, documentation/{alcance,plan,decisiones,estado,continuidad,manual-de-uso}.md; frontend/pubspec.yaml, frontend/lib/main.dart, frontend/lib/access/access_page.dart, frontend/lib/reports/dashboard_page.dart, frontend/web/index.html, frontend/web/manifest.json, frontend/web/favicon.png y los cuatro PNG de frontend/web/icons/. Archivos nuevos: frontend/lib/branding/brand.dart, frontend/assets/branding/mark.png y frontend/test/brand_test.dart.

### Procedimiento reproducible de validación guiada

Desde la raíz del clon, con la API de desarrollo anterior detenida de forma controlada y sin cambiar la base ya preparada:

```powershell
git fetch origin
git switch --track origin/feat/fase-4-3-1-identidad-visual
Push-Location frontend
try {
    flutter pub get
    flutter analyze --no-fatal-infos
    if ($LASTEXITCODE -ne 0) { throw 'El análisis encontró errores o advertencias.' }
    flutter test test/brand_test.dart
    if ($LASTEXITCODE -ne 0) { throw 'Fallaron las pruebas de identidad.' }
    flutter build web --no-web-resources-cdn
    if ($LASTEXITCODE -ne 0) { throw 'Falló la compilación web.' }
} finally {
    Pop-Location
}
New-Item -ItemType Directory -Path backend/src/wwwroot -Force | Out-Null
Copy-Item -Path 'frontend/build/web/*' -Destination backend/src/wwwroot -Recurse -Force
$env:Gmail__Enabled = 'false'
dotnet run --project backend/src/GdTickets.Api.csproj -- --urls http://127.0.0.1:5080
```

La sesión de PowerShell debe tener configurada `ConnectionStrings__GdTickets` según README.md. Si la rama ya existe localmente, usar `git switch feat/fase-4-3-1-identidad-visual` y `git pull --ff-only` tras comprobar un árbol limpio. No crear otra base ni ejecutar migraciones por esta entrega. Confirmar el destino de desarrollo, no producción.

Abrir http://127.0.0.1:5080 en Chrome o Edge. Verificar el favicon del navegador (si conserva el anterior, actualización fuerte o ventana privada), logo en acceso y tablero, correo y contraseña, mostrar/ocultar contraseña, ingreso y cierre de sesión, pantalla de operador y acceso a tickets con permiso. Probar credenciales incorrectas sin llegar al bloqueo. En herramientas de desarrollador revisar 1280 y 390 px, sin recorte ni desborde horizontal, conservando los botones y la navegación. Comprobar que GET /api/health responde HTTP 200 y que la API de acceso conserva el comportamiento. Si hay un error, registrar solo mensajes y capturas anonimizados, sin credenciales. Las observaciones informativas siguen visibles; documentarlas y revisar su causa. No iniciar 4.3.2 hasta que el responsable confirme la prueba y fusione el PR.

### Confirmación del responsable en el notebook nuevo (24/12/2026)

El responsable confirmó que instaló PostgreSQL, creó el rol `gd_tickets_dev_app`, la base `gd_tickets_dev`, aplicó las migraciones 001 a 007, verificó las tablas y creó el administrador inicial. Confirmó que validó la rama de la entrega, compiló Flutter, copió la salida a `backend/src/wwwroot` e inició `dotnet run --project backend/src/GdTickets.Api.csproj` con `Gmail__Enabled=false`. No se activó el buzón real.

| Verificación ejecutada por el responsable | Resultado reportado |
| --- | --- |
| `flutter pub get` | Got dependencies! material_color_utilities 0.13.0 y test_api 0.7.14; dos versiones más recientes no compatibles con las restricciones actuales. |
| `flutter analyze` | 15 observaciones informativas deprecated_member_use, sin errores ni advertencias en la salida. Importaciones de package:flutter/material.dart y GlobalMaterialLocalizations obsoletas a partir de Flutter 3.47.0-0.0.pre. No se informó la versión exacta del SDK ni el código de salida. |
| `flutter test test/brand_test.dart` | 2 de 2 pruebas aprobadas (All tests passed!). |
| `flutter build web --no-web-resources-cdn` | Wasm dry run succeeded; tree-shaking de fuentes; Built build/web (35,8 s de compilación web). No se ejecutó un build con --wasm. |
| Navegador e inicio de sesión | Confirmó favicon oficial, logo de acceso, mostrar/ocultar contraseña, ingreso correcto, logo en tablero, navegación por Tickets y Administración, adaptación a 1280 y 390 px y cierre de sesión correcto. |
| Aceptación | El responsable declaró aprobadas todas las comprobaciones de aceptación anteriores. No informó una consulta independiente de /api/health, pruebas de permisos con operador, cierre de tickets con datos reales ni exportación; quedan para la validación integral. |

Revisé el commit del responsable `137d1081b2db6d3352c2129ad19e52aaece65402` en la rama: cambia únicamente `frontend/pubspec.lock`. Agrega listen 1.0.1 y actualiza las dependencias transitivas meta 1.18.3 → 1.19.0, test_api 0.7.12 → 0.7.14 y vector_math 2.4.0 → 2.4.4, con sus hashes correspondientes. Conservo ese cambio sin editar los hashes ni actualizar otras dependencias. Solicitaremos la versión exacta de Flutter/Dart para reproducibilidad.

Deuda técnica registrada: evaluar la migración oficial a [material_ui](https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui), incluidos los delegates de localización y la compatibilidad de dependencias, en una entrega acotada con pruebas; no ocultar las observaciones ni cambiar paquetes sin validar. El responsable considera funcional y aceptable la interfaz actual, pero solicita modernizar su apariencia de manera progresiva: mejor jerarquía, espaciado, componentes, navegación intuitiva y estados, con la identidad institucional y sin sacrificar el flujo. Incorporar ese feedback al diseño de las siguientes entregas, especialmente 4.3.3.

La prueba fue realizada y reportada por el responsable, no reejecutada en mi entorno. Esta actualización documenta la aceptación funcional de 4.3.1; en ese momento el PR #18 quedaba pendiente de fusión por el responsable. No adelanté 4.3.2 en aquella entrega ni cambié los requisitos de seguridad.

### Fusión de 4.3.1

El responsable confirmó la fusión sin conflicto. Verifiqué en GitHub que el PR #18 está fusionado y que main apunta a a947277f265576ccb34ef6bd86ae24fd2c64119b al continuar. Con esto doy por cerrada la entrega 4.3.1.

## Entrega 4.3.2 · Gmail corporativo

Adapté el consentimiento existente con el modo WorkspaceOAuth para el buzón principal de Soporte TI. Conservo PersonalOAuth y ServiceAccount, el alcance de solo lectura y los filtros del primer correo, corte y etiqueta. Para los dos modos OAuth exijo la base local terminada en _dev para importar y verifico la identidad del buzón antes de cada ciclo. El JSON y el token se mantienen fuera del repositorio; el token se protege mediante DPAPI. No activé Gmail real ni solicité credenciales.

Agregué el estado del último ciclo a la API protegida y a Tickets recibidos, así como la acción visible de búsqueda. El estado es de lectura, no fuerza la importación ni persiste al reiniciar. No cambié el esquema, las dependencias ni las reglas operativas de la ficha.

| Verificación | Resultado observado |
| --- | --- |
| Lectura de PR #18, main y árbol Git | PR fusionado; base a947277f265576ccb34ef6bd86ae24fd2c64119b. |
| Python: ElementTree.parse de los dos csproj | XML válido para GdTickets.Api.csproj y GdTickets.GmailChecks.csproj. |
| Python: comprobación de referencias y orden en el código (perfil → etiqueta → messages → raw), corte, deduplicación, alcance readonly, filtro tickets.read y ruta /sync-status del cliente | Todas las aserciones estáticas pasaron. El archivo renombrado no conserva referencias al nombre anterior en código C#. No es una prueba de ejecución. |
| command -v dotnet dart flutter | Los tres SDK no están instalados en el entorno de revisión. |
| dotnet run --project backend/tests/GdTickets.GmailChecks.csproj | Aprobada por el responsable tras corregir la paginación: informó «Todas las comprobaciones Gmail pasaron». Las comprobaciones usan respuestas HTTP ficticias: modo y base, rechazo previo de perfil/etiqueta, corte, paginación, original del hilo, MIME y adjunto, deduplicación y estado. |
| flutter pub get, flutter analyze --no-fatal-infos, flutter test, flutter build web --no-web-resources-cdn | El responsable confirmó el flujo web correcto después de las instrucciones de compilación; no compartió las salidas individuales de Flutter ni códigos de salida. Se conserva la deuda de material_ui de 4.3.1. |
| API + web con Gmail desactivado, 1280/390 px y permisos del estado | El responsable aprobó las siete comprobaciones de la interfaz; no informó una prueba independiente de respuestas 401/403/200 con los roles. La prueba de permisos de la API queda pendiente. |
| Consentimiento real de Workspace, correo ficticio etiquetado, control sin etiqueta, inserción PostgreSQL, lectura y adjunto, ficha, cierre, KPI y Excel | Pendiente de autorización de TI y ejecución guiada en el notebook. No ejecuté ninguna conexión Gmail real ni migración ni cambios a PostgreSQL. |

Archivos modificados: README.md, documentation/{continuidad,decisiones,estado,gmail,gmail-personal,manual-de-uso,plan}.md; backend/src/{Program.cs,GdTickets.Api.csproj,Gmail/GmailIntake.cs,Gmail/TicketStore.cs,Gmail/TicketEndpoints.cs}; frontend/lib/inbox/inbox_page.dart. Renombré backend/src/Gmail/GmailPersonalOAuth.cs a GmailMailboxOAuth.cs para reutilizar ambos modos. Añadí GmailSettings.cs y GmailSyncMonitor.cs en backend/src/Gmail/, y backend/tests/{GdTickets.GmailChecks.csproj,Program.cs}. No hay cambios a database/migrations/ ni a pubspec.lock.

Los comandos y resultados esperados de esta entrega están en [gmail.md](gmail.md), pasos 5–7. Usar la conexión de desarrollo que ya preparó el responsable. Confirmar en primera instancia la prueba simulada y el estado desactivado; solicitar autorización antes de cualquier consentimiento/importación corporativa. Registrar resultados reales en estado.md sin datos personales. El responsable debe confirmar la prueba y fusionar la rama antes de iniciar 4.3.3.

### Corrección de la prueba simulada de paginación

El responsable ejecutó `dotnet run --project backend/tests/GdTickets.GmailChecks.csproj`. La compilación permitió iniciar el ejecutable y se obtuvo «OK: configuración, aislamiento local, modos OAuth y filtros obligatorios.». El siguiente paso terminó con `KeyNotFoundException: The given key 'pageToken' was not present in the dictionary.` en `FakeGmail.SendAsync` (backend/tests/Program.cs, línea 135). No se completaron las demás comprobaciones.

La primera consulta de `GmailIntake.SyncAsync` tiene pageToken nulo y QueryHelpers.AddQueryString omite ese parámetro. El transporte ficticio lo leía con acceso directo al diccionario, aunque es opcional. Corregí únicamente `backend/tests/Program.cs`: uso `query.TryGetValue("pageToken", out var token)`, devuelvo la primera página si no está presente, y exijo el token esperado «next» para la segunda. Añadí aserciones de dos consultas de listado en el primer ciclo y cuatro acumuladas después del segundo para comprobar que la paginación ocurre en ambos ciclos. No modifiqué el código de producción ni los filtros.

Revisé estáticamente las sustituciones y las aserciones; no dispongo del SDK .NET en el entorno de revisión. Pendiente de verificar la ejecución corregida: actualizar la misma rama con `git pull --ff-only` y repetir `dotnet run --project backend/tests/GdTickets.GmailChecks.csproj` desde la raíz con Gmail desactivado. Esperar «Todas las comprobaciones Gmail pasaron.» y código 0 antes de continuar a Flutter. El PR #19 sigue abierto y no corresponde fusionarlo antes de la aceptación completa.

### Resultado de la repetición

El responsable confirmó que, tras actualizar la rama y repetir `dotnet run --project backend/tests/GdTickets.GmailChecks.csproj`, todas las comprobaciones Gmail pasaron. Registro literalmente su resultado informado; no recibí la salida completa ni el código de salida y no reejecuté la prueba en mi entorno. La incidencia de paginación queda corregida y verificada por el responsable. La validación de Flutter, la API con Gmail desactivado, los permisos y el ensayo de Google Workspace con correos ficticios autorizados aún están pendientes. Continuar con el paso 5 de [gmail.md](gmail.md) sin repetir migraciones ni el alta del administrador. Mantener abierto el PR #19 hasta la aceptación integral.

### Aceptación de la validación web inicial

El responsable confirmó que las siete comprobaciones de la interfaz solicitadas después de las pruebas simuladas funcionan correctamente: inicio de sesión, acceso a Tickets recibidos, indicador de Gmail desactivado, actualización, búsqueda, diseño a 1280 y 390 px y cierre de sesión. Se solicitó ejecutar `flutter pub get`, `flutter analyze --no-fatal-infos`, `flutter test`, `flutter build web --no-web-resources-cdn`, copiar la compilación a `backend/src/wwwroot` e iniciar la API con `Gmail__Enabled=false` y `dotnet run --project backend/src/GdTickets.Api.csproj -- --urls http://127.0.0.1:5080`. Registré la aceptación funcional comunicada, sin atribuirle salidas no recibidas ni una nueva ejecución propia.

Siguiente: confirmar con jefatura la habilitación de Gmail API, el cliente OAuth de escritorio interno, el consentimiento del buzón y la autorización expresa de lectura de prueba. Seguir los pasos 6 y 7 de [gmail.md](gmail.md), sin incluir credenciales ni datos reales en Git. Falta comprobar el flujo Workspace con mensajes ficticios, control sin etiqueta, deduplicación, permisos, ficha, cierre, KPI y Excel. Aunque el PR #19 esté libre de conflictos, no fusionarlo ni iniciar 4.3.3 hasta que el responsable valide los criterios restantes o acuerde expresamente una modificación del alcance de la entrega.

### Responsabilidades administrativas de Google

El responsable indicó que dispone de una cuenta de administrador delegado de Workspace; jefatura y otro miembro de TI son superadministradores, y los tickets proceden de un buzón corporativo independiente. Actualicé [gmail.md](gmail.md) con las responsabilidades separadas, los permisos IAM de Cloud y el privilegio de Configuración de servicios para controles de Workspace, citando exclusivamente guías oficiales de Google. El rol delegado no prueba que disponga de esos permisos. Jefatura o el administrador autorizado de Cloud puede preparar el proyecto y cliente y entregar el JSON por un canal interno, sin compartir sus credenciales de sesión. Mantengo el consentimiento del buzón como paso independiente y el alcance de solo lectura, sin delegación en todo el dominio. No he comprobado permisos efectivos de la organización, creado proyectos, ni conectado al buzón. La fase 4.3.2 sigue pendiente de autorización y prueba real.

### Consentimiento OAuth corporativo de prueba

El responsable informó que completó sin errores el comando `dotnet run --project backend/src/GdTickets.Api.csproj -- authorize-gmail` y otorgó acceso de solo lectura al buzón autorizado. Registro su confirmación; no recibí la salida completa ni el código de salida, no inspeccioné el token y no ejecuté el comando en mi entorno. La autorización queda reportada como completada, pero no demuestra todavía la importación de tickets.

Siguiente prueba: con aprobación de TI, mantener el corte de fecha establecido antes de enviar los correos, crear la etiqueta dedicada en Gmail ([ayuda oficial de Google](https://support.google.com/mail/answer/118708?hl=es-319)), enviar dos mensajes ficticios independientes y aplicar manualmente la etiqueta únicamente al primero desde el buzón receptor. Dejar ambos en Recibidos y no etiquetar mensajes reales. En la misma sesión de PowerShell y con la base local de desarrollo, activar `Gmail__Enabled=true` e iniciar la API con `dotnet run --project backend/src/GdTickets.Api.csproj -- --urls http://127.0.0.1:5080`. Se espera un ticket nuevo correspondiente al mensaje etiquetado y ninguno correspondiente al control. Pendientes: resultado del ciclo real, registro e interfaz, deduplicación y demás criterios de aceptación de [gmail.md](gmail.md). No se modificó código, configuración ni datos; el PR #19 permanece abierto.

### Arranque del ensayo: conexión local no configurada

El responsable reportó que, al ejecutar `$env:Gmail__Enabled = 'true'` y `dotnet run --project backend/src/GdTickets.Api.csproj -- --urls http://127.0.0.1:5080`, recibió «Configura ConnectionStrings__GdTickets para iniciar GD-Tickets.». Revisé `backend/src/Program.cs`: el arranque termina si `GetConnectionString("GdTickets")` es nulo o vacío, antes de registrar los servicios. No es evidencia de un fallo de OAuth ni de PostgreSQL. La autorización anterior no requiere esa cadena para completarse.

Indiqué configurar la variable de sesión mediante `Read-Host -AsSecureString` y los comandos de la sección Ejecución local del README, con el rol y la base local de desarrollo ya creados. Conservar la configuración de Gmail y el corte anterior al envío de los mensajes ficticios; repetir el arranque sin recrear la base ni el administrador. No cambié código ni almacené credenciales. Falta confirmar el nuevo arranque y la sincronización en el notebook; no he ejecutado ninguno de ambos.

### Primera importación de Gmail y clasificación manual

Tras seguir la configuración privada de PostgreSQL, el responsable reportó que el ticket de prueba A apareció en la web. La conexión de desarrollo y primera importación quedan verificadas funcionalmente por el responsable; no recibí la salida del ciclo, evidencia de los campos/adjunto ni consulta SQL. Antes de lograrlo, también reportó un ParserError MissingArgument al pegar la cadena de conexión directamente en el prompt de PowerShell. Indiqué usar el prompt de `Read-Host -AsSecureString`, no ejecutar la cadena como instrucción, y cambiar la contraseña que había quedado expuesta. No registro sus valores. El arranque posterior permitió ver el ticket A. Quedan por confirmar la ausencia de B, la deduplicación del hilo, persistencia, permisos, ficha, cierre, KPI y Excel.

El responsable solicitó que TI decida manualmente qué correos se importan aplicando la etiqueta de usuario `Ticket` en Gmail. Revisé `GmailIntake.cs` y `GmailSettings.cs`: la etiqueta exacta es configurable mediante `Gmail__RequiredLabel`; requiere Recibidos y el corte de recepción en el mensaje inicial, y evita duplicados por buzón/hilo. No requiere modificar código ni ampliar permisos. Documenté el flujo propuesto para el despliegue autorizado y una prueba opcional con una etiqueta nueva que contenga únicamente mensajes ficticios. No se habilitó la lectura de correos reales ni se ejecutó el ensayo adicional en mi entorno. El PR #19 sigue abierto hasta completar la aceptación.
