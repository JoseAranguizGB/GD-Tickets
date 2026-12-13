# GD-Tickets

![Global Data Tickets](documentation/assets/logo-global-data-tickets.jpeg)

Aplicación interna de Soporte TI de Global Data. Centraliza las solicitudes recibidas en el buzón de soporte, conserva el correo original y sus adjuntos y permite gestionar tickets, medir el cumplimiento de SLA y exportar respaldos en Excel.

## Tecnologías y acceso

El MVP contempla Flutter Web y Dart para la interfaz responsiva, PostgreSQL 16.16 como versión de referencia para la persistencia local y Gmail API para el ingreso de correos. El backend usa ASP.NET Core sobre .NET 10 y sirve la web y la API desde la misma dirección. La web se alojará dentro de la red corporativa y estará disponible desde la oficina o por VPN. La aplicación Android reutilizará el backend en una fase posterior.

## Arquitectura de carpetas

La tabla indica qué se guarda en cada ruta. Las carpetas marcadas como previstas se crearán con la primera funcionalidad que las necesite.

| Ruta | Contenido |
| --- | --- |
| `frontend/` | Proyecto Flutter Web y configuración del cliente. |
| `frontend/lib/` | Punto de entrada, navegación, pantallas, componentes compartidos y cliente de la API. Organizar por funcionalidad a medida que se incorpore. |
| `frontend/test/` | Prevista. Pruebas de interfaz y comportamiento del cliente. |
| `backend/` | Proyecto del servidor y configuración de arranque. |
| `backend/src/` | Código de la API, autenticación y permisos, tickets, SLA, auditoría, integración con Gmail, dashboard y exportación. |
| `backend/tests/` | Prevista. Pruebas del backend y de integración. |
| `database/` | Prevista. Migraciones de PostgreSQL y datos iniciales reproducibles que carezcan de secretos o datos personales. |
| [`documentation/`](documentation/) | Documentación de alcance, plan, estado, decisiones y uso. |
| [`documentation/assets/`](documentation/assets/) | Recursos visuales de la documentación, incluido el logo del proyecto. |
| [`AGENTS.md`](AGENTS.md) | Reglas de trabajo, arquitectura y documentación de cambios. |

## Guía para incorporarse

1. Leer el [alcance del MVP](documentation/alcance.md) y las [decisiones vigentes](documentation/decisiones.md).
2. Revisar el [plan de desarrollo](documentation/plan.md) y el [estado actual](documentation/estado.md).
3. Leer las [reglas de trabajo](AGENTS.md) antes de modificar el repositorio.
4. Consultar el [manual de uso](documentation/manual-de-uso.md) para conocer las funciones disponibles.

## Ejecución local

Requisitos en Windows: Flutter SDK con soporte web, SDK de .NET compatible con `net10.0` y el runtime de ASP.NET Core 10. Ejecutar desde la raíz del repositorio en PowerShell.

```powershell
Push-Location frontend
try {
    flutter build web --no-web-resources-cdn
    if ($LASTEXITCODE -ne 0) { throw 'Falló la compilación web.' }
} finally {
    Pop-Location
}
New-Item -ItemType Directory -Path backend/src/wwwroot -Force | Out-Null
Copy-Item -Path 'frontend/build/web/*' -Destination backend/src/wwwroot -Recurse -Force
dotnet run --project backend/src/GdTickets.Api.csproj -- --urls http://127.0.0.1:5080
```

Abrir [GD-Tickets local](http://127.0.0.1:5080/). La portada comprueba el endpoint `/api/health` y muestra el resultado. Esta primera comprobación usa la API HTTP. PostgreSQL se incorporará al flujo de la aplicación cuando se añada la primera función con persistencia.
