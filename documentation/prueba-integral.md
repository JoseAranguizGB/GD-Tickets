# Prueba integral local de GD-Tickets

## Qué quedó disponible

La instalación de desarrollo usa su propio clúster PostgreSQL 16.16 en `127.0.0.1:55441`, la base `gd_tickets_dev` y el rol `gd_tickets_dev_app`. El acceso web de esta prueba es [http://127.0.0.1:5089/](http://127.0.0.1:5089/). Las dos conexiones quedan limitadas al notebook.

La base contiene un administrador inicial, un operador con permiso de lectura y un ticket ficticio con su adjunto. Los catálogos y jornadas de prueba quedaron registrados desde la API en esta base de desarrollo. Las migraciones siguen creando instalaciones nuevas vacías.

## Ingresar al entorno de prueba

La cuenta administradora es `admin-local@example.test`. La contraseña inicial quedó en el archivo local cifrado `app-admin.clixml`. El mismo usuario de Windows que creó el archivo puede copiarla al portapapeles desde PowerShell. Para el operador de prueba, usa `app-operator.clixml` y `operador-local@example.test`.

```powershell
$entorno = Read-Host 'Ruta de la carpeta local de la fase 4.3'
$credencial = Import-Clixml -LiteralPath (Join-Path $entorno 'app-admin.clixml')
Set-Clipboard -Value $credencial.GetNetworkCredential().Password
Remove-Variable credencial
```

Pega la contraseña en la aplicación y, después de iniciar sesión, puedes limpiar el portapapeles con `Set-Clipboard -Value ''`. Si cambias la contraseña en el menú de la cuenta, usa la nueva en los ingresos siguientes.

## Repetir la prueba

1. Entra como administrador. El tablero debe mostrar un ticket cerrado y un SLA cumplido en diciembre de 2026. Si la fecha actual cae en otro período, selecciona diciembre de 2026.
2. Abre **Tickets recibidos** y busca **prueba integral local**. Debe aparecer una sola fila. Abre la ficha y descarga `evidencia-prueba.txt`.
3. Comprueba **Area de prueba local**, el portafolio **SLA de prueba integral** y el estado **Cerrado**. El tiempo de atención es **3 h**, el objetivo es **3 h** y el resultado es **Cumple**. El cálculo abarca el tramo hábil del viernes 11 y del lunes 14 de diciembre.
4. En el tablero, elige **Exportar a Excel** y el día **11/12/2026** como fecha de recepción. Con las columnas **Ticket**, **Título**, **Fecha de cierre**, **Tiempo de atención**, **SLA** y **Cumplimiento**, el archivo debe contener un ticket y mostrar el resultado **Cumple**.
5. Entra como operador. Debe poder consultar la bandeja y la ficha. El tablero, la administración y la exportación quedan reservados al administrador.

## Volver a iniciar después de apagar el equipo

Desde la raíz de GD-Tickets, ejecuta los siguientes comandos en PowerShell con el usuario de Windows que preparó el clúster. No ejecutes un segundo backend si el de prueba sigue activo.

```powershell
$entorno = Read-Host 'Ruta de la carpeta local de la fase 4.3'
$pg = 'C:\Program Files\PostgreSQL\16\bin'
$cluster = Join-Path $entorno 'postgresql'
& "$pg/pg_ctl.exe" -D $cluster status
if ($LASTEXITCODE -ne 0) {
    & "$pg/pg_ctl.exe" -D $cluster -l (Join-Path $entorno 'postgresql.log') -w start
    if ($LASTEXITCODE -ne 0) { throw 'No se pudo iniciar la instancia de desarrollo.' }
}
$rol = Import-Clixml -LiteralPath (Join-Path $entorno 'pg-app.clixml')
$env:ConnectionStrings__GdTickets = 'Host=127.0.0.1;Port=55441;Database=gd_tickets_dev;Username=gd_tickets_dev_app;Password=' + $rol.GetNetworkCredential().Password
Remove-Variable rol
$env:Gmail__Enabled = 'false'
try {
    dotnet run --project backend/src/GdTickets.Api.csproj -- --urls http://127.0.0.1:5089
} finally {
    Remove-Item Env:ConnectionStrings__GdTickets,Env:Gmail__Enabled -ErrorAction SilentlyContinue
}
```

Si actualizas el frontend, recompílalo y copia la salida siguiendo el [README](../README.md). Para mover la base y los datos, usa la [guía de PostgreSQL](postgresql.md) y prepara credenciales nuevas en el equipo de destino. Los archivos cifrados de la prueba están ligados al usuario de Windows que los creó.

## Validación pendiente con Gmail real

El ensayo usó respuestas Gmail simuladas para pasar el correo original y su adjunto por el código de importación, persistencia y deduplicación. La prueba con un buzón autorizado de Google Workspace y el despliegue corporativo quedan pendientes. La preparación del cliente corporativo está en [gmail.md](gmail.md). La prueba de importación queda pendiente de la adaptación y el consentimiento de Soporte TI. La prueba con una cuenta personal está en [gmail-personal.md](gmail-personal.md).
