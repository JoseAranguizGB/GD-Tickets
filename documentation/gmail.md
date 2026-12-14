# Conectar Gmail a GD-Tickets

## Elegir el tipo de conexión

Para probar con una cuenta personal @gmail.com, sigue la [guía de Gmail personal](gmail-personal.md). Esta página es para el buzón corporativo y la delegación administrada por jefatura. La cuenta con la que jefatura entra a Admin Console es independiente del buzón de Soporte TI que se configura en GD-Tickets.

## Antes de empezar

La primera prueba se hará con Gmail personal. Para conectar después el buzón principal de **Soporte TI**, confirma su dirección exacta, acuerda un corte reciente y empieza con un correo ficticio. Quien configura el proyecto necesita permisos en Google Cloud. Quien pulsa **Autorizar** en la consola de Workspace debe ser **superadministrador de Workspace**. La misma persona puede hacer ambas partes si tiene los dos accesos. [Credenciales de Google Workspace](https://developers.google.com/workspace/guides/create-credentials)

**Permiso solicitado** `https://www.googleapis.com/auth/gmail.readonly`. Permite leer mensajes y adjuntos, y no permite enviar, borrar, cambiar etiquetas ni marcar mensajes como leídos. GD-Tickets consulta Recibidos del buzón indicado en su configuración y guarda una copia de los correos que coincidan. [Alcances de Gmail API](https://developers.google.com/workspace/gmail/api/auth/scopes)

**Importante para la autorización.** La delegación se concede al cliente a nivel de dominio. Google no ofrece un selector de buzón en ese formulario. Aunque GD-Tickets se configure para un solo buzón, la credencial delegada podría usarse para solicitar lectura en nombre de otros usuarios del dominio. Si la autorización de tu jefatura exige que Google limite técnicamente el acceso a un único buzón, detén este procedimiento antes de pulsar **Autorizar**. En ese caso hay que adaptar GD-Tickets para usar OAuth con consentimiento de la cuenta del buzón. [Delegación de dominio](https://developers.google.com/identity/protocols/oauth2/service-account#delegatingauthority) · [OAuth para Gmail](https://developers.google.com/workspace/gmail/api/auth/web-server)

## 1. Abrir el proyecto y habilitar Gmail API

1. Entra en [Google Cloud Console](https://console.cloud.google.com/) con tu cuenta corporativa.
2. En la barra superior, pulsa el **selector de proyectos** y elige el proyecto corporativo aprobado para GD-Tickets. Si tu organización permite que lo crees y aún no existe, en ese selector pulsa **Proyecto nuevo** (*New Project*), escribe un nombre como `GD-Tickets Pruebas`, elige la organización o carpeta que te indique TI y pulsa **Crear**. Después selecciónalo en la barra superior.
3. Abre el menú ☰ y sigue **APIs y servicios → Biblioteca** (*APIs & Services → Library*). Puedes abrir directamente la [ficha de Gmail API](https://console.cloud.google.com/apis/library/gmail.googleapis.com) y comprobar arriba que está seleccionado el proyecto correcto.
4. Busca **Gmail API**, abre el resultado y pulsa **Habilitar** (*Enable*). Si aparece **Administrar** (*Manage*), ya está habilitada para ese proyecto. [Habilitar APIs de Workspace](https://developers.google.com/workspace/guides/enable-apis)

## 2. Crear la cuenta de servicio y obtener el ID

1. En Google Cloud Console, abre **IAM y administración → Cuentas de servicio** (*IAM & Admin → Service Accounts*). También puedes ir al [listado de cuentas de servicio](https://console.cloud.google.com/iam-admin/serviceaccounts).
2. Pulsa **Crear cuenta de servicio** (*Create service account*). Escribe un nombre como `GD-Tickets Gmail Pruebas`, deja que Google proponga el ID de la cuenta de servicio y pulsa **Crear y continuar** (*Create and continue*).
3. Si aparecen pasos para otorgar acceso al proyecto o agregar usuarios a la cuenta, déjalos vacíos y pulsa **Listo** (*Done*). La integración de lectura no necesita asignar a la cuenta de servicio roles de administrador de Workspace ni los roles Propietario o Editor del proyecto.
4. Vuelve al listado y pulsa el **correo de la cuenta de servicio** recién creada. En **Detalles**, pulsa **Mostrar configuración avanzada** (*Show advanced settings*), busca **Delegación en todo el dominio** (*Domain-wide delegation*) y copia el **ID de cliente** numérico. Ese número es el valor que se pega en Workspace. La dirección terminada en `iam.gserviceaccount.com` identifica la cuenta, pero pertenece a otro campo. [Crear una cuenta de servicio](https://developers.google.com/workspace/guides/create-credentials)

## 3. Autorizar solo lectura en Google Workspace

Este paso lo realiza la jefatura o el superadministrador autorizado.

1. Entra en [Google Admin Console](https://admin.google.com/) con la cuenta de superadministrador del dominio al que pertenece el buzón.
2. Abre el menú ☰ y sigue **Seguridad → Control de acceso y de datos → Controles de API** (*Security → Access and data control → API controls*).
3. Localiza **Delegación en todo el dominio** y pulsa **Gestionar la delegación en todo el dominio** (*Manage Domain Wide Delegation*).
4. Pulsa **Añadir nuevo** (*Add new*). En **ID de cliente** pega el número copiado de Google Cloud. En **Alcances de OAuth** pega solo esta línea:

   ```text
   https://www.googleapis.com/auth/gmail.readonly
   ```

5. Pulsa **Autorizar** (*Authorize*). Si la organización exige la aprobación de un segundo superadministrador, espera a que la complete. Después confirma que la fila del cliente aparece con ese único alcance. Google indica que la propagación puede tardar hasta 24 horas. [Controlar el acceso con delegación de dominio](https://support.google.com/a/answer/162106)

## 4. Descargar y entregar la credencial

1. Regresa a **Google Cloud Console → IAM y administración → Cuentas de servicio** y abre la misma cuenta. En **Claves** (*Keys*), pulsa **Añadir clave → Crear clave nueva** (*Add key → Create new key*).
2. Elige **JSON** y pulsa **Crear**. El navegador descargará el archivo de credenciales de la cuenta de servicio. Si la política corporativa impide crear claves, comunica el mensaje exacto a TI para que determine un método aprobado.
3. Entrega el archivo **por el canal seguro que autorice TI** o colócalo directamente en el notebook, en una carpeta privada fuera del repositorio. El proceso de GD-Tickets debe poder leerlo. Evita adjuntarlo por chat, correo o GitHub. [Crear claves](https://developers.google.com/workspace/guides/create-credentials#service-account-key) · [Custodia de claves](https://docs.cloud.google.com/iam/docs/best-practices-for-managing-service-account-keys)

Para continuar, jefatura debe confirmar al equipo:

| Dato | Qué necesitamos |
| --- | --- |
| Buzón | Dirección exacta del buzón corporativo de Soporte TI. |
| Proyecto y cliente | ID del proyecto y el ID de cliente numérico. Sirven para identificar la autorización. |
| Permiso | Confirmación de que el cliente figura autorizado con `gmail.readonly` como único alcance. |
| Credencial | Ruta local del JSON en el notebook una vez entregado por el canal seguro. No hace falta mostrar su contenido ni entregar la contraseña del buzón o de jefatura. |
| Inicio de la prueba | Fecha y hora de corte para que el equipo envíe el correo ficticio después de ese momento. |

## Configurar el proceso

Aplica primero las migraciones de PostgreSQL descritas en el README. En la misma sesión que usas para iniciar el backend, configura estas variables. Reemplaza la fecha y la hora por el corte acordado y usa el desfase UTC que corresponda, como -03:00 en el ejemplo.

```powershell
$env:Gmail__AuthMode = 'ServiceAccount'
$env:Gmail__Mailbox = 'soporte-ti@miempresa.cl'
$env:Gmail__KeyFile = 'C:\ruta-privada\cuenta-de-servicio.json'
$env:Gmail__Since = 'AAAA-MM-DDTHH:mm:ss-03:00'
$env:Gmail__PollMinutes = '5'
$env:Gmail__Enabled = 'true'
```

Al iniciar, la API consulta inmediatamente Gmail. Cada ciclo revisa Recibidos desde la fecha elegida, conserva el primer mensaje del hilo cuando cumple el filtro y omite los hilos ya guardados. Usa la fecha de recepción de Gmail para ordenar la bandeja. Cada correo y sus adjuntos se guardan juntos. Al reiniciar o repetir un ciclo, los IDs de Gmail impiden duplicados. El alcance actual revisa mensajes que siguen en Recibidos durante la consulta.

Si antes usaste Gmail personal en esa misma consola, inicia una sesión nueva de PowerShell antes de aplicar esta configuración. Para admitir todos los mensajes nuevos de Recibidos, deja `Gmail__RequiredLabel` sin configurar. Si quieres limitar la entrada a una etiqueta corporativa, indica su nombre exacto. El correo debe seguir en Recibidos en ambos casos.

Para iniciar con el buzón principal, acuerda un corte reciente y envía un correo ficticio nuevo después de ese instante. El filtro temporal y la etiqueta, si se usa, limitan la importación de GD-Tickets. El alcance de Google sigue siendo de solo lectura del buzón delegado.

## Comprobar el resultado

1. Inicia la API y abre **Tickets recibidos** con el administrador o un operador con permiso **Ver tickets**.
2. Comprueba el asunto, remitente, hora, cuerpo y descarga del archivo. El contenido se muestra como texto. Si el correo contiene solo HTML, verás su código como texto, sin ejecutarlo.
3. Espera otro ciclo y comprueba que el correo sigue apareciendo una sola vez. Las salidas de consola indican cuántos tickets se incorporaron. En caso de error muestran el tipo y el estado HTTP disponible.
4. Para desactivar la conexión, establece `Gmail__Enabled` en `false` y reinicia el backend. La consulta de los tickets guardados sigue disponible.

La ficha operativa y los correlativos están disponibles en la bandeja. La importación histórica permanece planificada para una fase posterior.

Referencias: [Delegación de dominio](https://developers.google.com/workspace/guides/create-credentials) y [Gmail API](https://developers.google.com/workspace/gmail/api/guides/list-messages).
