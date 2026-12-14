# Preparar y trasladar PostgreSQL para GD-Tickets

El entorno local de ejemplo usa PostgreSQL 16.16, una base `gd_tickets_dev` y un rol `gd_tickets_dev_app`. Para producción, usa nombres y credenciales propios. Las instalaciones nuevas empiezan con los catálogos y el calendario vacíos.

## Crear la base y su usuario

1. Conéctate por `psql` con tu usuario administrador de PostgreSQL. Si ese usuario se llama `postgres`, el comando es el siguiente. Introduce la contraseña en el aviso de `psql`.

   ```powershell
   $pg = 'C:\Program Files\PostgreSQL\16\bin'
   & "$pg/psql.exe" -h 127.0.0.1 -U postgres -d postgres -v ON_ERROR_STOP=1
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

   En pgAdmin puedes ejecutar las sentencias SQL por separado desde **Query Tool** conectado a `postgres`. Para la contraseña, usa las propiedades del rol en **Login/Group Roles**. `\password` es un comando de `psql`.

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

## Crear las tablas

Desde la raíz del repositorio, aplica los archivos SQL en orden. Cada archivo documenta lo que crea o modifica. Si partes desde cero, ejecuta 001 a 007. Si ya aplicaste migraciones, continúa desde la primera pendiente. La versión actual de 005 queda como referencia de numeración y no agrega servicios. Los catálogos cargados por versiones anteriores se pueden desactivar desde administración.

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
$pg = 'C:\Program Files\PostgreSQL\16\bin'
foreach ($migration in (Get-ChildItem database/migrations/*.sql | Sort-Object Name)) {
    & "$pg/psql.exe" -h 127.0.0.1 -U gd_tickets_dev_app -d gd_tickets_dev -v ON_ERROR_STOP=1 -f $migration.FullName
    if ($LASTEXITCODE -ne 0) { throw "Falló $($migration.Name)" }
}
```

Verifica dónde estás conectado y qué tablas quedaron. El comando es de solo lectura.

```sql
SELECT current_database(), current_user;
SELECT tablename FROM pg_tables WHERE schemaname = 'public' ORDER BY tablename;
```

Continúa con la cadena de conexión y el alta única del administrador del aplicativo indicadas en el [README](../README.md). El administrador del aplicativo y el rol de PostgreSQL son cuentas distintas.

## Trasladar una base a otro notebook

1. Detén GD-Tickets para que el buzón y la ficha queden en el mismo punto lógico durante el respaldo. Ejecuta el respaldo desde el equipo de origen y guarda el archivo en una ubicación interna protegida. Incluye correos, adjuntos y credenciales con hash.

   ```powershell
   $pg = 'C:\Program Files\PostgreSQL\16\bin'
   & "$pg/pg_dump.exe" -h 127.0.0.1 -U gd_tickets_dev_app -d gd_tickets_dev -Fc -f gd_tickets_dev.dump
   if ($LASTEXITCODE -ne 0) { throw 'Falló el respaldo' }
   Get-FileHash -Algorithm SHA256 gd_tickets_dev.dump
   ```

2. En el equipo nuevo, instala PostgreSQL compatible y crea la base **vacía** y su rol como se describe arriba. Compara el SHA-256 tras transferir el archivo. Restaura el esquema y los datos juntos, en una sola transacción. Este comando no elimina tablas existentes.

   ```powershell
   $pg = 'C:\Program Files\PostgreSQL\16\bin'
   & "$pg/pg_restore.exe" -h 127.0.0.1 -U gd_tickets_dev_app -d gd_tickets_dev --no-owner --no-acl --single-transaction --exit-on-error gd_tickets_dev.dump
   if ($LASTEXITCODE -ne 0) { throw 'Falló la restauración' }
   ```

3. Si el código de destino incluye migraciones posteriores a la versión respaldada, aplica solo esas migraciones después de restaurar. Configura la cadena de conexión privada y los valores de Gmail del nuevo equipo. La clave de Gmail se administra por separado.
4. Inicia GD-Tickets, entra con un usuario existente y verifica un ticket con adjunto, los catálogos y el calendario. Conserva el respaldo y el origen hasta completar estas comprobaciones. Para una instalación nueva sin datos, aplica las migraciones en vez de restaurar una copia.

Referencias de PostgreSQL 16. [Autentificación por base y rol](https://www.postgresql.org/docs/16/auth-pg-hba-conf.html) · [pg_dump](https://www.postgresql.org/docs/16/app-pgdump.html) · [pg_restore](https://www.postgresql.org/docs/16/app-pgrestore.html)
