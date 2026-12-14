# Conectar Gmail a GD-Tickets

## Preparar Workspace

1. Habilita Gmail API en el proyecto de Google Cloud.
2. Crea una cuenta de servicio para GD-Tickets. Guarda el archivo de credenciales autorizado para esa cuenta fuera del repositorio, con acceso restringido al usuario que ejecuta la API.
3. En la consola de administración de Google Workspace, un superadministrador debe autorizar al ID de cliente OAuth de esa cuenta de servicio mediante delegación de dominio. El alcance es únicamente `https://www.googleapis.com/auth/gmail.readonly`.
4. Define qué buzón y desde qué instante se leerá. Para validar la integración, usa un buzón de prueba y envíale un correo nuevo con un archivo de ejemplo. Mantén el correo original en Recibidos.

## Configurar el proceso

Aplica primero las migraciones de PostgreSQL descritas en el README. En la misma sesión que usas para iniciar el backend, configura las siguientes variables sustituyendo los valores de ejemplo.

```powershell
$env:Gmail__Mailbox = 'buzon-de-prueba@example.com'
$env:Gmail__KeyFile = 'C:\ruta-privada\cuenta-de-servicio.json'
$env:Gmail__Since = '2026-12-14T00:00:00-03:00'
$env:Gmail__PollMinutes = '5'
$env:Gmail__Enabled = 'true'
```

Al iniciar, la API consulta inmediatamente Gmail. Cada ciclo revisa Recibidos desde la fecha elegida, conserva el primer mensaje del hilo cuando cumple el filtro y omite los hilos ya guardados. Usa la fecha de recepción de Gmail para ordenar la bandeja. Cada correo y sus adjuntos se guardan juntos. Al reiniciar o repetir un ciclo, los IDs de Gmail impiden duplicados. El alcance actual revisa mensajes que siguen en Recibidos durante la consulta.

## Comprobar el resultado

1. Inicia la API y abre **Tickets recibidos** con el administrador o un operador con permiso **Ver tickets**.
2. Comprueba el asunto, remitente, hora, cuerpo y descarga del archivo. El contenido se muestra como texto. Si el correo contiene solo HTML, verás su código como texto, sin ejecutarlo.
3. Espera otro ciclo y comprueba que el correo sigue apareciendo una sola vez. Las salidas de consola indican cuántos tickets se incorporaron. En caso de error muestran el tipo y el estado HTTP disponible.
4. Para desactivar la conexión, establece `Gmail__Enabled` en `false` y reinicia el backend. La consulta de los tickets guardados sigue disponible.

La ficha operativa y los correlativos están disponibles en la bandeja. La importación histórica permanece planificada para una fase posterior.

Referencias: [Delegación de dominio](https://developers.google.com/workspace/guides/create-credentials) y [Gmail API](https://developers.google.com/workspace/gmail/api/guides/list-messages).
