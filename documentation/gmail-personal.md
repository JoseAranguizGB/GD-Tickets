# Probar GD-Tickets con Gmail personal

Esta guía es para pruebas locales en Windows con una cuenta personal @gmail.com. Para preparar el cliente corporativo con jefatura, usa [gmail.md](gmail.md). Google pedirá consentimiento de solo lectura para el buzón. GD-Tickets exigirá una etiqueta personalizada y una fecha de corte, y solo descargará el correo original si tiene esa etiqueta y está en Recibidos. El filtro limita lo que importa la app. El permiso de Google permite leer el buzón de la cuenta que da su consentimiento. [OAuth de escritorio](https://developers.google.com/identity/protocols/oauth2/native-app) · [Alcances de Gmail](https://developers.google.com/workspace/gmail/api/auth/scopes)

## Preparar la etiqueta de prueba

1. Entra a [Gmail](https://mail.google.com/). En la barra izquierda, junto a **Etiquetas**, pulsa **Crear etiqueta** (+), escribe `GD-Tickets-Pruebas` y pulsa **Crear**.
2. Para la prueba con dirección normal, envía o pide un correo **nuevo** con un asunto de prueba a `micorreo@gmail.com`. En Recibidos, marca ese mensaje, pulsa el icono **Etiquetas** y selecciona **GD-Tickets-Pruebas**. Usa un asunto distinto para cada envío para evitar que Gmail los agrupe en el mismo hilo.
3. Para comprobar un alias, usa `micorreo+gdtickets@gmail.com`. El sufijo entrega al mismo buzón. Puedes aplicar la misma etiqueta a mano o crear un filtro en **Mostrar opciones de búsqueda → Para → Crear filtro → Aplicar la etiqueta → GD-Tickets-Pruebas**. Conserva el correo en Recibidos. Deja sin marcar **Omitir Recibidos** y **Aplicar también a las conversaciones que coincidan** durante la primera prueba. [Alias de Gmail](https://support.google.com/mail/answer/22370) · [Crear filtros](https://support.google.com/mail/answer/6579)

## Crear el cliente OAuth

1. Abre [Google Cloud Console](https://console.cloud.google.com/) con tu Gmail personal. En el selector de proyectos, pulsa **Proyecto nuevo**, usa un nombre como `GD-Tickets pruebas personales`, pulsa **Crear** y selecciónalo.
2. Abre [Gmail API](https://console.cloud.google.com/apis/library/gmail.googleapis.com). Verifica que estás en tu proyecto de pruebas y pulsa **Habilitar**.
3. Abre [Google Auth Platform](https://console.cloud.google.com/auth/overview). Si aparece **Comenzar** (*Get started*), púlsalo y completa el nombre de la app y el correo de asistencia. En **Público** (*Audience*) elige **Externo** y deja el estado en **Pruebas**. En **Usuarios de prueba**, pulsa **Añadir usuarios** y agrega tu Gmail. Si ya configuraste la pantalla, revisa estas opciones directamente en **Branding** y **Público**.
4. En **Acceso a los datos** (*Data Access*), pulsa **Añadir o quitar permisos** (*Add or remove scopes*) y agrega únicamente `https://www.googleapis.com/auth/gmail.readonly` para Gmail.
5. En **Clientes** (*Clients*), pulsa **Crear cliente**, elige **Aplicación de escritorio**, escribe un nombre como `GD-Tickets notebook` y pulsa **Crear**. Descarga el **JSON** y guárdalo en una carpeta privada fuera del repositorio. No es el JSON de una cuenta de servicio. No envíes su contenido ni tu contraseña. [Credenciales OAuth de Workspace](https://developers.google.com/workspace/guides/create-credentials#desktop-app)

## Autorizar y verificar

El equipo configura en PowerShell las variables siguientes. El directorio debe existir. La fecha usa el formato del ejemplo y debe corresponder a un momento previo al primer correo de prueba.

```powershell
$env:Gmail__AuthMode = 'PersonalOAuth'
$env:Gmail__Mailbox = 'micorreo@gmail.com'
$env:Gmail__KeyFile = 'C:\ruta-privada\cliente-oauth-escritorio.json'
$env:Gmail__TokenFile = 'C:\ruta-privada\gmail-personal.dpapi'
$env:Gmail__RequiredLabel = 'GD-Tickets-Pruebas'
$env:Gmail__Since = '2026-12-14T15:00:00-03:00'
dotnet run --project backend/src/GdTickets.Api.csproj -- authorize-gmail
```

1. El comando abre Google en el navegador. Allí seleccionas tu cuenta personal, revisas el alcance de lectura y das el consentimiento. GD-Tickets comprueba que el buzón consentido coincide con la dirección configurada. El token queda cifrado para tu usuario de Windows. El consentimiento por sí solo todavía no inicia la importación.
2. Para importar, el equipo configura la cadena de PostgreSQL de desarrollo existente y `Gmail__Enabled=true` al iniciar el backend. El modo personal exige una base local cuyo nombre termine en `_dev`. Antes de cada ciclo comprueba el perfil del buzón. Si el perfil no coincide, la etiqueta no existe o se renombra, la importación se detiene antes de listar mensajes. La bandeja permite consultar el estado del último ciclo.
3. Comprueba que aparecen los correos nuevos y etiquetados, incluidos los enviados al alias, y que el correo de control sin etiqueta queda fuera. Repite un ciclo para comprobar que no se duplica.
4. Para detener la prueba, desactiva `Gmail__Enabled` y reinicia la API. También puedes retirar el acceso del cliente desde [Conexiones de tu cuenta de Google](https://myaccount.google.com/connections). Con un proyecto externo en modo Pruebas, Google puede exigir renovar el consentimiento al vencer el token de renovación de siete días. [Vencimiento de tokens OAuth](https://developers.google.com/identity/protocols/oauth2#expiration)

Cuando pasemos al buzón de Soporte TI, usaremos su propia configuración y autorización. El JSON y el token personales se quedan fuera de esa instalación. [Guía para jefatura](gmail.md)
