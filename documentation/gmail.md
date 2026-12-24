# Preparar Gmail de Soporte TI para GD-Tickets

**Para jefatura de TI.** El objetivo es preparar un cliente OAuth de escritorio para que GD-Tickets pueda leer el buzón corporativo de Soporte TI. Usa tu cuenta administrativa para configurar el proyecto. El consentimiento de lectura lo dará después la persona autorizada para operar el buzón de Soporte TI.

## 1. Elegir el proyecto y habilitar Gmail API

1. Abre [Google Cloud Console](https://console.cloud.google.com/) con tu cuenta corporativa. En el selector superior, elige el proyecto aprobado para GD-Tickets. Si aún no existe, pulsa **Proyecto nuevo**, ponle `GD-Tickets` y selecciona la organización de Global Data. Si te faltan permisos para crearlo o habilitar servicios, pide apoyo al administrador de Google Cloud de la organización.
2. Abre la [ficha de Gmail API](https://console.cloud.google.com/apis/library/gmail.googleapis.com), comprueba el proyecto seleccionado y pulsa **Habilitar**. Si aparece **Administrar**, la API ya está habilitada.

## 2. Configurar el acceso de solo lectura

1. Abre [Google Auth Platform](https://console.cloud.google.com/auth/overview). Si aparece **Comenzar** (*Get started*), púlsalo y completa el nombre `GD-Tickets`, el correo corporativo de asistencia y el de contacto que solicita Google.
2. En **Público** (*Audience*), elige **Interno** (*Internal*). Si el proyecto no permite elegirlo, confirma que pertenece a la organización antes de continuar.
3. En **Acceso a los datos** (*Data Access*), pulsa **Añadir o quitar permisos** (*Add or remove scopes*), selecciona únicamente `https://www.googleapis.com/auth/gmail.readonly` para Gmail y guarda. Este permiso permite leer correos y adjuntos. [Configurar OAuth](https://developers.google.com/workspace/guides/configure-oauth-consent) · [Permisos de Gmail API](https://developers.google.com/workspace/gmail/api/auth/scopes)

## 3. Crear y descargar el cliente

1. En **Google Auth Platform → Clientes**, pulsa **Crear cliente** (*Create client*).
2. Elige **Aplicación de escritorio** (*Desktop app*), escribe `GD-Tickets Soporte TI` y pulsa **Crear**.
3. Descarga el **JSON del cliente OAuth** y copia el **ID de cliente OAuth**. Guarda el archivo en una carpeta privada, fuera del repositorio. [Crear un cliente OAuth de escritorio](https://developers.google.com/workspace/guides/create-credentials#desktop-app)

## 4. Revisar la política de Workspace si exige aprobación

En [Google Admin Console](https://admin.google.com/), abre **Seguridad → Acceso y control de datos → Controles de API → Gestionar acceso de aplicaciones**. Si la política exige configurar el cliente, pulsa **Configurar una nueva aplicación**, búscalo por su **ID de cliente OAuth**, selecciona el cliente exacto y aplica la configuración al ámbito aprobado por TI. Si está disponible **Datos específicos de Google**, selecciona únicamente `https://www.googleapis.com/auth/gmail.readonly`. Si esa opción no aparece o la política bloquea el flujo, informa al equipo antes de ampliar permisos. Mantén sin configurar la delegación en todo el dominio para este cliente. [Controles de aplicaciones de Workspace](https://knowledge.workspace.google.com/admin/apps/control-which-third-party-and-internal-apps-access-google-workspace-data)

## Qué entregar al equipo de GD-Tickets

- El **JSON del cliente OAuth de escritorio**, por el canal interno autorizado. Si ya está guardado en el notebook, basta indicar la ruta local.
- El **nombre del proyecto** y el **ID de cliente OAuth**.
- La confirmación de que Gmail API está habilitada y si Workspace requirió configurar el acceso del cliente.

**Aquí termina la preparación de jefatura.** La fase 4.3.2 incorpora el modo `WorkspaceOAuth`. Su aceptación real sigue pendiente. Se requiere aprobación de TI y consentimiento de la persona autorizada para operar el buzón. Google concede lectura de todo ese buzón; la etiqueta y el corte limitan la importación de GD-Tickets, no el permiso de Google. No conceder permisos de envío, modificación o borrado ni delegación en todo el dominio.

## 5. Probar la rama sin Gmail

Desde la raíz del clon, detener una API anterior con Ctrl+C y comprobar que no haya cambios locales pendientes:

```powershell
git status --short
git fetch origin
git switch --track origin/feat/fase-4-3-2-gmail-corporativo
$env:Gmail__Enabled = 'false'
dotnet run --project backend/tests/GdTickets.GmailChecks.csproj
```

Si la rama ya existe localmente, usar `git switch feat/fase-4-3-2-gmail-corporativo` y `git pull --ff-only`. Debe terminar en «Todas las comprobaciones Gmail pasaron.» y código 0. No usa Google, datos empresariales ni PostgreSQL. Si falla, detenerse y comunicar la salida sin secretos.

Comprobar la web y la API con la base de desarrollo ya creada. Conservar `ConnectionStrings__GdTickets` según el README; no se requieren migraciones nuevas. Con el SDK de Flutter instalado:

```powershell
Push-Location frontend
try {
    flutter pub get
    if ($LASTEXITCODE -ne 0) { throw 'Falló pub get.' }
    flutter analyze --no-fatal-infos
    if ($LASTEXITCODE -ne 0) { throw 'El análisis encontró errores o advertencias.' }
    flutter test
    if ($LASTEXITCODE -ne 0) { throw 'Fallaron las pruebas Flutter.' }
    flutter build web --no-web-resources-cdn
    if ($LASTEXITCODE -ne 0) { throw 'Falló la compilación web.' }
} finally {
    Pop-Location
}
New-Item -ItemType Directory -Path backend/src/wwwroot -Force | Out-Null
Copy-Item -Path 'frontend/build/web/*' -Destination backend/src/wwwroot -Recurse -Force
dotnet run --project backend/src/GdTickets.Api.csproj -- --urls http://127.0.0.1:5080
```

Abrir http://127.0.0.1:5080, acceder y entrar a Tickets recibidos. Verificar «Sincronización Gmail desactivada», actualizar, buscar, abrir un ticket si ya había registros y revisar a 1280/390 px. Sin sesión el endpoint GET /api/access/tickets/sync-status debe devolver 401; un operador sin Ver tickets debe recibir 403, y con permiso 200. El permiso también protege el resto de la bandeja. Detener la API.

## 6. Consentimiento en el notebook (solo con aprobación de TI)

Usar el cliente OAuth de escritorio y la dirección primaria corporativa exacta. La cuenta de jefatura configura el cliente; el buzón autorizado da el consentimiento. Crear o elegir una etiqueta dedicada exclusivamente a correos ficticios, sin filtros automáticos ni mensajes reales. Confirmar que la carpeta de credenciales existe, está fuera del repositorio, es local y accesible solo al usuario Windows autorizado. Usar un archivo de token distinto al JSON, no uno compartido. No compartir contenido del JSON, token ni contraseña.

En la misma PowerShell, desde la raíz del proyecto:

```powershell
$env:Gmail__Enabled = 'false'
$env:Gmail__AuthMode = 'WorkspaceOAuth'
$env:Gmail__Mailbox = Read-Host 'Dirección primaria del buzón autorizado'
$env:Gmail__KeyFile = Read-Host 'Ruta absoluta privada del JSON OAuth'
$env:Gmail__TokenFile = Read-Host 'Ruta absoluta privada de un archivo .dpapi nuevo'
$env:Gmail__RequiredLabel = Read-Host 'Nombre exacto de la etiqueta de pruebas'
$env:Gmail__Since = [DateTimeOffset]::Now.ToString("yyyy-MM-dd'T'HH:mm:sszzz")
$env:Gmail__PollMinutes = '1'
dotnet run --project backend/src/GdTickets.Api.csproj -- authorize-gmail
```

1. Seleccionar exclusivamente el buzón autorizado en Google, verificar el consentimiento de solo lectura y aprobar. El comando consulta [users.getProfile](https://developers.google.com/workspace/gmail/api/reference/rest/v1/users/getProfile), exige coincidencia con el buzón y guarda el token con DPAPI para el usuario actual de Windows. Debe indicar «Autorización guardada con protección del usuario actual de Windows.» (código 0).
2. Si Google bloquea la app, revisar el cliente interno con jefatura; no ampliar el alcance. Si seleccionaste otra cuenta, repetir con la correcta. Si la sesión de Windows cambia o migras a otro equipo, repetir el consentimiento; no copiar tokens DPAPI esperando que funcionen.
3. No ejecutar el siguiente paso hasta contar con autorización explícita para la lectura de prueba.

## 7. Prueba con correo ficticio

Después del corte configurado, generar dos correos nuevos con asuntos únicos (ej. `GD-Tickets prueba A 20261224-01` y `GD-Tickets prueba B 20261224-01`), cuerpo ficticio y un adjunto de texto sin información empresarial en A. Dejar ambos en Recibidos; etiquetar solamente A. No etiquetar conversaciones reales ni habilitar importación histórica.

```powershell
$env:Gmail__Enabled = 'true'
dotnet run --project backend/src/GdTickets.Api.csproj -- --urls http://127.0.0.1:5080
```

- La API valida que la base sea local y termine en `_dev`. Antes de cada ciclo comprueba el perfil del buzón y busca la etiqueta de usuario exacta. Si la etiqueta falta o el buzón no coincide, el ciclo se detiene antes de listar mensajes. No se amplía el filtro. [messages.list](https://developers.google.com/workspace/gmail/api/reference/rest/v1/users.messages/list).
- Abrir la bandeja con el administrador y pulsar Actualizar. La consola debe informar 1 ticket nuevo y la web «Último ciclo completado», con hora y cantidad. Consultar A: asunto, remitente de prueba, texto, recepción y adjunto. B no debe aparecer. Si hay resultados previos, usar la búsqueda por asunto único.
- Enviar una respuesta al hilo A. Esperar al menos un ciclo adicional y pulsar Actualizar. Debe seguir habiendo un único registro de A; el último ciclo debe mostrar 0 nuevos. La respuesta no crea otro ticket. El estado corresponde al último ciclo completo y no se guarda tras reiniciar la API.
- En pgAdmin, conectado a `gd_tickets_dev`, ejecutar una consulta ajustando los asuntos ficticios únicos:

```sql
SELECT subject, count(*) FROM gmail_tickets
WHERE subject IN ('GD-Tickets prueba A 20261224-01', 'GD-Tickets prueba B 20261224-01')
GROUP BY subject;
```

  Esperado: una fila para A, conteo 1. Ninguna fila para B. No mostrar datos de correos reales en las evidencias.
- Completar la ficha, crear las configuraciones ficticias necesarias según [manual-de-uso.md](manual-de-uso.md), cerrar el ticket, comprobar el KPI por recepción y exportar Excel. Confirmar permisos y que los campos/adjunto coinciden.
- Detener mediante Ctrl+C y volver a dejar `$env:Gmail__Enabled = 'false'`. Si hay una falla en un ciclo se reintenta automáticamente y se conserva la última hora correcta en memoria. Si falta autorización válida, la API puede no iniciar con Gmail activo; desactivarlo y repetir el consentimiento bajo la aprobación correspondiente. No borrar ni modificar los registros para resolver una falla sin autorización.

Registrar salidas, pruebas y evidencia anonimizada en estado.md antes de fusionar. Mantener el buzón sin importación de correos reales hasta el despliegue autorizado.
