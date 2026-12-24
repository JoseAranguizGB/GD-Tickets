# GD-Tickets

![Global Data Tickets](documentation/assets/logo-global-data-tickets.jpeg)

Aplicación interna de Soporte TI de Global Data. Centraliza las solicitudes recibidas en el buzón de soporte, conserva el correo original y sus adjuntos y permite gestionar tickets, medir el cumplimiento de SLA y exportar respaldos en Excel.

## Tecnologías y acceso

El MVP contempla Flutter Web y Dart para la interfaz responsiva, PostgreSQL 16.16 como versión de referencia para la persistencia local y Gmail API para el ingreso de correos. El backend usa ASP.NET Core sobre .NET 10 y sirve la web y la API desde la misma dirección. La web se alojará en un servidor o VM corporativo autorizado, accesible desde la oficina o por VPN mediante HTTPS y un nombre DNS interno estable. El desarrollo continuará en el notebook. Los respaldos se guardarán en un recurso de red restringido; PostgreSQL mantendrá sus datos activos en almacenamiento administrado del servidor. La aplicación Android reutilizará el backend en una fase posterior.

## Arquitectura de carpetas

La tabla indica qué se guarda en cada ruta. Las carpetas marcadas como previstas se crearán con la primera funcionalidad que las necesite.

| Ruta | Contenido |
| --- | --- |
| `frontend/` | Proyecto Flutter Web y configuración del cliente. |
| `frontend/lib/` | Punto de entrada, navegación, pantallas, componentes compartidos y cliente de la API. Organizar por funcionalidad a medida que se incorpore. |
| `frontend/lib/branding/` | Componentes compartidos de identidad visual. |
| `frontend/assets/branding/` | Símbolo oficial de Flutter derivado del logo de documentación. |
| `frontend/web/` | Inicialización web, favicon y manifest/iconos derivados del logo oficial. |
| `server-manager/` | Prevista. Aplicación administrativa independiente para Windows, se creará al implementar la fase 4.6. |
| `frontend/test/` | Pruebas de interfaz y comportamiento del cliente. |
| `backend/` | Proyecto del servidor y configuración de arranque. |
| `backend/src/` | Código de la API, autenticación y permisos, tickets, SLA, auditoría, integración con Gmail, dashboard y exportación. |
| `backend/src/Gmail/` | Ingreso del correo, almacenamiento del original y consulta de sus adjuntos. |
| `backend/src/Tickets/` | Ficha, catálogos, permisos operativos, relaciones y auditoría de cambios. |
| `backend/src/Reports/` | Indicadores, períodos por recepción y generación del respaldo Excel. |
| `frontend/lib/reports/` | Tablero administrativo, filtros y selección de columnas para Excel. |
| `frontend/lib/inbox/` | Bandeja, ficha del ticket y cliente HTTP para su operación. |
| `backend/tests/` | Comprobaciones ejecutables del ingreso de Gmail con transporte y datos ficticios, sin conexión externa. |
| `database/` | Migraciones de PostgreSQL y datos iniciales reproducibles que carezcan de secretos o datos personales. |
| [`documentation/`](documentation/) | Documentación de alcance, plan, estado, decisiones y uso. |
| [`documentation/assets/`](documentation/assets/) | Recursos visuales de la documentación, incluido el logo del proyecto. |
| [`AGENTS.md`](AGENTS.md) | Reglas de trabajo, arquitectura y documentación de cambios. |

## Guía para incorporarse

1. Leer el [alcance del MVP](documentation/alcance.md) y las [decisiones vigentes](documentation/decisiones.md).
2. Revisar el [plan de desarrollo](documentation/plan.md) y el [estado actual](documentation/estado.md).
3. Leer las [reglas de trabajo](AGENTS.md) antes de modificar el repositorio.
4. Consultar el [manual de uso](documentation/manual-de-uso.md) para conocer las funciones disponibles.
5. Consultar la [prueba integral local](documentation/prueba-integral.md) para repetir el ensayo en el notebook.

## Ejecución local

Requisitos en Windows: Flutter SDK con soporte web, SDK de .NET compatible con `net10.0`, runtime de ASP.NET Core 10 y PostgreSQL 16.16. Ejecutar desde la raíz del repositorio en PowerShell.

### Preparar la base y el administrador

La [guía de PostgreSQL](documentation/postgresql.md) contiene las consultas para crear el rol y la base, limitar el acceso, aplicar migraciones y trasladar un respaldo a otro notebook.

1. En pgAdmin, usar el superusuario solo para preparar el entorno. Crear el rol `gd_tickets_dev_app` con inicio de sesión y contraseña propia, y una base `gd_tickets_dev` con ese rol como propietario. Mantener desactivados los privilegios de superusuario, creación de bases y creación de roles. Aplicar las migraciones en orden con la cuenta de desarrollo. Si ya aplicaste alguna, continúa con la primera migración pendiente.

   ```powershell
   $psql = 'C:\Program Files\PostgreSQL\16\bin\psql.exe'
   & $psql -h 127.0.0.1 -U gd_tickets_dev_app -d gd_tickets_dev -v ON_ERROR_STOP=1 -f database/migrations/001_access.sql
   & $psql -h 127.0.0.1 -U gd_tickets_dev_app -d gd_tickets_dev -v ON_ERROR_STOP=1 -f database/migrations/002_operator_management.sql
   & $psql -h 127.0.0.1 -U gd_tickets_dev_app -d gd_tickets_dev -v ON_ERROR_STOP=1 -f database/migrations/003_gmail_intake.sql
   & $psql -h 127.0.0.1 -U gd_tickets_dev_app -d gd_tickets_dev -v ON_ERROR_STOP=1 -f database/migrations/004_ticket_operations.sql
   & $psql -h 127.0.0.1 -U gd_tickets_dev_app -d gd_tickets_dev -v ON_ERROR_STOP=1 -f database/migrations/005_seed_services.sql
   & $psql -h 127.0.0.1 -U gd_tickets_dev_app -d gd_tickets_dev -v ON_ERROR_STOP=1 -f database/migrations/006_work_calendar.sql
   & $psql -h 127.0.0.1 -U gd_tickets_dev_app -d gd_tickets_dev -v ON_ERROR_STOP=1 -f database/migrations/007_ticket_closure.sql
   ```

2. Configurar la cadena privada en la sesión actual de PowerShell. Usar el formato `Host=127.0.0.1;Port=5432;Database=gd_tickets_dev;Username=gd_tickets_dev_app;Password=...` con los valores locales.

   ```powershell
   $secureConnection = Read-Host 'Cadena de conexión local de GD-Tickets' -AsSecureString
   $env:ConnectionStrings__GdTickets = [System.Net.NetworkCredential]::new('', $secureConnection).Password
   Remove-Variable secureConnection
   ```

3. Crear el primer administrador y confirmar el nombre de la base mostrado en pantalla. El comando solicitará el correo y una contraseña. La contraseña debe tener entre 6 y 128 caracteres, con mayúscula, minúscula, número y símbolo. La base registra el alta inicial y rechaza intentos de repetirla.

   ```powershell
   dotnet run --project backend/src/GdTickets.Api.csproj -- bootstrap-admin
   ```


   Ejecuta el comando en una ventana de PowerShell interactiva, desde la raíz del repositorio y en la misma sesión donde configuraste la conexión. La contraseña de la cadena de conexión corresponde al rol `gd_tickets_dev_app`.

   1. En **Base de datos de destino**, comprueba que aparece `gd_tickets_dev`. En **Escribe el nombre de la base para confirmar**, escribe exactamente ese nombre y pulsa Enter.
   2. En **Correo del administrador**, escribe el correo que usarás para iniciar sesión en GD-Tickets y pulsa Enter.
   3. En **Contraseña**, escribe la contraseña nueva del aplicativo y pulsa Enter. La consola no muestra caracteres ni asteriscos mientras escribes. En **Confirma la contraseña**, repítela y pulsa Enter.
   4. Espera **Administrador inicial creado.** Si aparece **Ya se creó el administrador inicial en esta base**, comprueba a qué base te conectaste y usa la cuenta inicial existente. Si aparece otro error, conserva el mensaje sin incluir contraseñas ni la cadena de conexión.
### Compilar y abrir la web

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

Abrir [GD-Tickets local](http://127.0.0.1:5080/). Ingresar con el administrador creado por consola. El endpoint `/api/health` informa si la API está en ejecución. Para acceder desde otro equipo, utilizar HTTPS con un certificado de confianza para la red corporativa. El HTTP de estas instrucciones es para la prueba en el mismo equipo.

## Preparación corporativa (pendiente)

La URL estable, el servicio 24/7, las copias de seguridad automáticas y el Server Manager se implementarán por entregas según [plan.md](documentation/plan.md). No usar credenciales ni direcciones reales en Git; el responsable confirma la configuración con jefatura. Los comandos de desarrollo anteriores permanecen vigentes hasta validar el despliegue corporativo.

## Integración de Gmail

Comparte [gmail.md](documentation/gmail.md) con jefatura para preparar el cliente OAuth de Soporte TI. El modo `WorkspaceOAuth` permite ensayar el consentimiento del buzón corporativo en desarrollo local, con etiqueta y fecha de corte obligatorias. Está pendiente la aceptación en el notebook; no habilites la sincronización real sin autorización de TI. Para pruebas locales con una cuenta @gmail.com, usa [gmail-personal.md](documentation/gmail-personal.md).

Ejecuta desde la raíz `dotnet run --project backend/tests/GdTickets.GmailChecks.csproj` para comprobar las reglas de importación simuladas sin credenciales. No reemplaza la prueba con Google y PostgreSQL. En Tickets recibidos, el estado de Gmail se consulta con el botón Actualizar; no fuerza una importación.

## Continuar el desarrollo desde otro equipo

Consulta [continuidad.md](documentation/continuidad.md) para recuperar el contexto del proyecto, preparar el entorno y retomar las pruebas pendientes.
