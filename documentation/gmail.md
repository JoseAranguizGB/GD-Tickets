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

**Aquí termina la preparación de jefatura.** La adaptación del OAuth corporativo en GD-Tickets sigue pendiente. Cuando esté lista, el equipo abrirá el consentimiento desde el notebook y la persona autorizada seleccionará el buzón de Soporte TI. La primera importación se comprobará con un correo ficticio, una etiqueta y una fecha de corte. Esos filtros limitan lo que importa la aplicación.
