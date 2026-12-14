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

La prueba con un buzón Google Workspace autorizado queda pendiente. La [guía de conexión](gmail.md) documenta la configuración, la prueba y la recuperación tras un reinicio.
