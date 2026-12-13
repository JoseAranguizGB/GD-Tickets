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
