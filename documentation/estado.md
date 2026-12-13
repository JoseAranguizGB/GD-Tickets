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
