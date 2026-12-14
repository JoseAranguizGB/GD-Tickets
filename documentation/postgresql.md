# Preparar y trasladar PostgreSQL para GD-Tickets

El entorno local de ejemplo usa PostgreSQL 16.16, una base `gd_tickets_dev` y un rol `gd_tickets_dev_app`. Para producción, usa nombres y credenciales propios. Las instalaciones nuevas empiezan con los catálogos y el calendario vacíos.

## 1. Comprobar el servidor instalado en pgAdmin

1. Abre **pgAdmin 4** desde Inicio. Expande **Servers**. Si ya aparece **PostgreSQL 16**, haz doble clic y escribe la contraseña del superusuario que definiste al instalar PostgreSQL.
2. Si no aparece, haz clic derecho en **Servers → Register → Server**. En **General → Name**, escribe `PostgreSQL 16 local`. En **Connection** completa **Host name/address** con `127.0.0.1`, **Port** con el puerto que elegiste al instalar (habitualmente `5432`), **Maintenance database** con `postgres` y **Username** con tu superusuario (habitualmente `postgres`). Introduce su contraseña y pulsa **Save**. Este registro guarda la conexión a una instancia ya instalada. [Registrar servidores en pgAdmin](https://www.pgadmin.org/docs/pgadmin4/latest/connecting.html)
3. Expande el servidor y **Databases**. Haz clic derecho en **postgres → Query Tool**, pega la consulta y pulsa **F5**. En **Data Output** debe aparecer una fila con la versión, la base, el usuario y el puerto.

```sql
SELECT version(), current_database(), current_user, inet_server_port();
```

Si aparece **connection refused**, revisa que el servicio de PostgreSQL 16 esté iniciado en **Servicios** de Windows y que el puerto coincida con el de instalación. Si aparece **password authentication failed**, revisa el usuario y su contraseña de PostgreSQL. Conserva el puerto que devuelva la consulta para los pasos siguientes. El entorno de ensayo documentado en `prueba-integral.md` usa otro puerto.

## 2. Crear el rol y la base

1. Abre PowerShell. Usa el puerto y el usuario comprobados en el paso 1. El comando abre `psql`. Escribe la contraseña de PostgreSQL cuando la pida y espera el indicador `postgres=#`. [psql en PostgreSQL 16](https://www.postgresql.org/docs/16/app-psql.html)

   ```powershell
   $puerto = 5432 # Cambia este valor si tu instancia usa otro puerto.
   $pg = 'C:\Program Files\PostgreSQL\16\bin'
   & "$pg/psql.exe" -h 127.0.0.1 -p $puerto -U postgres -d postgres -v ON_ERROR_STOP=1
   ```

2. Dentro de `psql`, ejecuta cada instrucción en orden. El rol podrá iniciar sesión y será dueño de su base de desarrollo. `\password` abre un aviso para registrar la contraseña sin escribirla en el historial. `CREATE DATABASE` debe ejecutarse fuera de una transacción.

   ```sql
   SET password_encryption = 'scram-sha-256';
   CREATE ROLE gd_tickets_dev_app LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
   \password gd_tickets_dev_app
   CREATE DATABASE gd_tickets_dev OWNER gd_tickets_dev_app;
   REVOKE CONNECT, TEMPORARY ON DATABASE gd_tickets_dev FROM PUBLIC;
   GRANT CONNECT ON DATABASE gd_tickets_dev TO gd_tickets_dev_app;
   ```

   Ejecuta una línea por vez. Espera `CREATE ROLE` antes de ejecutar `\password`. Ese comando pide la contraseña nueva del rol de aplicación dos veces sin mostrarla. Después espera `CREATE DATABASE`, `REVOKE` y `GRANT`. Si sale un error de objeto existente, detente y comparte el mensaje para comprobar qué quedó creado. Sal con `\q` antes de ejecutar las migraciones desde PowerShell. [CREATE ROLE](https://www.postgresql.org/docs/16/sql-createrole.html) · [CREATE DATABASE](https://www.postgresql.org/docs/16/sql-createdatabase.html)

3. Si tu instancia hospeda otras bases, restringe el rol a la suya con reglas de autentificación. `SHOW hba_file;` indica dónde está `pg_hba.conf`. Conserva una copia del archivo. Para una API local que conecta por `127.0.0.1`, coloca estas reglas antes de reglas genéricas que puedan coincidir con el rol. Las primeras dos permiten el acceso a la base dedicada desde el mismo notebook. Las dos últimas rechazan el resto de las conexiones TCP para ese rol.

   ```text
   host gd_tickets_dev gd_tickets_dev_app 127.0.0.1/32 scram-sha-256
   host gd_tickets_dev gd_tickets_dev_app ::1/128      scram-sha-256
   host all            gd_tickets_dev_app 0.0.0.0/0   reject
   host all            gd_tickets_dev_app ::/0        reject
   ```

   Revisa el archivo y luego recarga desde la sesión administradora. Conserva abierta esa sesión hasta comprobar que el rol se conecta a `gd_tickets_dev` y que falla al conectarse a `postgres`.

   ```sql
   SELECT line_number, error FROM pg_hba_file_rules WHERE error IS NOT NULL;
   SELECT pg_reload_conf();
   ```

## 3. Crear las tablas

Abre PowerShell y ejecuta `Set-Location -LiteralPath "C:\GitHub-Proyects\GD-Tickets"`. Aplica los archivos en orden como el rol de aplicación. Cada invocación puede pedir la contraseña de ese rol. Ante un error, conserva el nombre del archivo y el mensaje para ubicar el punto de reanudación. Cada archivo documenta lo que crea o modifica. Si partes desde cero, ejecuta 001 a 007. Si ya aplicaste migraciones, continúa desde la primera pendiente. La versión actual de 005 queda como referencia de numeración y no agrega servicios. Los catálogos cargados por versiones anteriores se pueden desactivar desde administración.

| Archivo | Para qué sirve |
| --- | --- |
| [001_access.sql](../database/migrations/001_access.sql) | Cuentas, sesiones, alta inicial y auditoría de acceso. |
| [002_operator_management.sql](../database/migrations/002_operator_management.sql) | Permisos, contraseñas temporales y datos de auditoría administrativa. |
| [003_gmail_intake.sql](../database/migrations/003_gmail_intake.sql) | Correos, adjuntos e identificadores de Gmail. |
| [004_ticket_operations.sql](../database/migrations/004_ticket_operations.sql) | Catálogos, campos de ficha, relaciones y numeración. |
| [005_seed_services.sql](../database/migrations/005_seed_services.sql) | Marcador de la migración anterior. Queda sin carga inicial. |
| [006_work_calendar.sql](../database/migrations/006_work_calendar.sql) | Estados, disponibilidad de responsables y reglas del calendario. |
| [007_ticket_closure.sql](../database/migrations/007_ticket_closure.sql) | Registro de solución y colación, cierre efectivo, resultado SLA y copia de sus insumos. |

```powershell
$puerto = 5432 # Cambia este valor si tu instancia usa otro puerto.
   $pg = 'C:\Program Files\PostgreSQL\16\bin'
foreach ($migration in (Get-ChildItem database/migrations/*.sql | Sort-Object Name)) {
    & "$pg/psql.exe" -h 127.0.0.1 -p $puerto -U gd_tickets_dev_app -d gd_tickets_dev -v ON_ERROR_STOP=1 -f $migration.FullName
    if ($LASTEXITCODE -ne 0) { throw "Falló $($migration.Name)" }
}
```

En pgAdmin, actualiza **Databases** con clic derecho → **Refresh**. Abre **gd_tickets_dev → Query Tool** y ejecuta las consultas con **F5**. Espera `gd_tickets_dev` en la primera fila y la lista de tablas en el segundo resultado. Ejecuta cada consulta por separado para ver ambas salidas.

```sql
SELECT current_database(), current_user;
SELECT tablename FROM pg_tables WHERE schemaname = 'public' ORDER BY tablename;
```

Continúa con la cadena de conexión y el alta única del administrador del aplicativo indicadas en el [README](../README.md). El administrador del aplicativo y el rol de PostgreSQL son cuentas distintas.

## Trasladar una base a otro notebook

1. Detén GD-Tickets para que el buzón y la ficha queden en el mismo punto lógico durante el respaldo. Ejecuta el respaldo desde el equipo de origen y guarda el archivo en una ubicación interna protegida. Incluye correos, adjuntos y credenciales con hash.

   ```powershell
   $puerto = 5432 # Cambia este valor si tu instancia usa otro puerto.
   $pg = 'C:\Program Files\PostgreSQL\16\bin'
   & "$pg/pg_dump.exe" -h 127.0.0.1 -p $puerto -U gd_tickets_dev_app -d gd_tickets_dev -Fc -f gd_tickets_dev.dump
   if ($LASTEXITCODE -ne 0) { throw 'Falló el respaldo' }
   Get-FileHash -Algorithm SHA256 gd_tickets_dev.dump
   ```

2. En el equipo nuevo, instala PostgreSQL compatible y crea la base **vacía** y su rol como se describe arriba. Compara el SHA-256 tras transferir el archivo. Restaura el esquema y los datos juntos, en una sola transacción. Este comando no elimina tablas existentes.

   ```powershell
   $puerto = 5432 # Cambia este valor si tu instancia usa otro puerto.
   $pg = 'C:\Program Files\PostgreSQL\16\bin'
   & "$pg/pg_restore.exe" -h 127.0.0.1 -p $puerto -U gd_tickets_dev_app -d gd_tickets_dev --no-owner --no-acl --single-transaction --exit-on-error gd_tickets_dev.dump
   if ($LASTEXITCODE -ne 0) { throw 'Falló la restauración' }
   ```

3. Si el código de destino incluye migraciones posteriores a la versión respaldada, aplica solo esas migraciones después de restaurar. Configura la cadena de conexión privada y los valores de Gmail del nuevo equipo. La clave de Gmail se administra por separado.
4. Inicia GD-Tickets, entra con un usuario existente y verifica un ticket con adjunto, los catálogos y el calendario. Conserva el respaldo y el origen hasta completar estas comprobaciones. Para una instalación nueva sin datos, aplica las migraciones en vez de restaurar una copia.

Referencias de PostgreSQL 16. [Autentificación por base y rol](https://www.postgresql.org/docs/16/auth-pg-hba-conf.html) · [pg_dump](https://www.postgresql.org/docs/16/app-pgdump.html) · [pg_restore](https://www.postgresql.org/docs/16/app-pgrestore.html)
