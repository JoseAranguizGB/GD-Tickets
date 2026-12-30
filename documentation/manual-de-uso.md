# Manual de uso de GD-Tickets

Para abrir la primera versión local, seguir los pasos de ejecución del [README](../README.md). Un encargado de TI prepara la base y crea el primer administrador por consola siguiendo el README.

## Iniciar y cerrar sesión

1. Abrir GD-Tickets en el navegador e ingresar el correo y la contraseña de la cuenta.
2. Seleccionar **Iniciar sesión**. El acceso muestra el símbolo de Global Data Tickets; en pantallas estrechas el formulario se presenta debajo de la marca. El icono del campo de contraseña permite mostrarla u ocultarla. La página muestra el correo y el rol de la sesión activa.
3. Seleccionar **Cerrar sesión** al terminar.

La sesión vence después de 30 minutos sin solicitudes autenticadas o 12 horas desde su inicio. Tras cinco intentos incorrectos, la cuenta queda bloqueada por 15 minutos. Si aparece un error de conexión, comprobar que la web y el servicio estén en ejecución.

El navegador presenta el favicon oficial; el tablero del administrador conserva el nombre y símbolo de GD-Tickets. Las funciones operativas se describen en las secciones siguientes.

## Administrar operadores y revisar auditoría

1. Entrar con la cuenta administradora, seleccionar **Administración** y abrir **Operadores**.
2. Seleccionar **Nuevo operador**, ingresar su correo y compartir por un canal privado la contraseña que aparece una sola vez. La cuenta se crea activa y sin permisos. La contraseña temporal vence en 24 horas y el operador debe cambiarla para continuar.
3. Abrir una cuenta para conceder permisos o desactivarla. Una cuenta desactivada conserva su registro y pierde las sesiones vigentes. Si necesita una nueva contraseña, usar **Restablecer contraseña** en el menú de la cuenta. Esta acción emite otra temporal y revoca las sesiones vigentes.
4. Abrir **Auditoría** para consultar actor, fecha, cuenta afectada y, cuando corresponda, estado y permisos anteriores y nuevos. Seleccionar **Cargar más** para consultar eventos anteriores.

Los permisos de lectura, edición general, cambio de hora de contacto y cambio de fecha de inicio se aplican desde la ficha. El administrador también puede cambiar su propia contraseña desde la pantalla de sesión.

## Consultar tickets recibidos

Selecciona **Tickets recibidos**. La bandeja ordena los correos por recepción, del más reciente al más antiguo. Selecciona un ticket para ver el remitente, asunto, cuerpo y adjuntos. Selecciona un archivo para descargarlo. El administrador y los operadores con **Ver tickets** tienen acceso a esta pantalla. La preparación del cliente de Soporte TI se explica en [gmail.md](gmail.md). Para activar una prueba con Gmail personal, consulta [gmail-personal.md](gmail-personal.md).

En la parte superior de la bandeja se muestra el estado de la sincronización de Gmail: desactivada, esperando, en curso, completada o interrumpida. Cuando existe un último ciclo correcto, muestra su fecha/hora y la cantidad de tickets nuevos de ese ciclo. Pulsa **Actualizar bandeja y estado** para consultar PostgreSQL y el estado actual; el botón no obliga a Gmail a sincronizar. Si Gmail está desactivado o falla un ciclo, los tickets guardados siguen disponibles. En una interrupción se reintenta según la configuración de TI.

## Gestionar la ficha y los catálogos

- En **Tickets recibidos**, busca por título, correo del cliente o número anual con el botón de lupa o Enter. Abre un ticket para ver su número mensual, su correlativo anual y el correo original.
- Usa **Editar ficha** para seleccionar el portafolio y la cola, asignar un responsable, ajustar el título, los requerimientos y las observaciones, y cambiar el estado. Los permisos de contacto e inicio permiten registrar sus fechas por separado. Si la ficha cambió mientras la editabas, vuelve a abrirla antes de guardar.
- Usa **Vincular ticket** para buscar y relacionar otro ticket. El vínculo aparece en ambos registros. El administrador puede consultar el **Historial de cambios** de la ficha.
- En **Administración → Catálogos**, crea, edita, activa o desactiva servicios, estados, colas, áreas y colaboradores. Los tiempos de contacto, diagnóstico y solución se ingresan en minutos. Los días del SLA son referenciales. Registra el correo corporativo y el área del colaborador para que la ficha muestre el área por coincidencia con el remitente. Desactivar un servicio o una cola lo retira de las nuevas selecciones y conserva las asignaciones previas.
- La ficha muestra el cierre y el resultado del SLA cuando se confirma la fecha efectiva.

## Configurar responsables y calendario

- En **Administración → Responsables**, habilita las cuentas que podrán recibir tickets. Puedes volver a deshabilitarlas. Esta opción es independiente del acceso de la cuenta y conserva las asignaciones existentes.
- En **Administración → Calendario**, añade las jornadas semanales con su apertura y cierre en hora de Santiago. Las instalaciones nuevas empiezan vacías. Una jornada inactiva o sin registrar no suma minutos.
- Añade una excepción por fecha para un feriado o una jornada especial. **Sin jornada** hace que ese día no sume tiempo. Si desactivas la excepción, vuelve a aplicarse la jornada semanal.
- Usa **Probar intervalo** para verificar los minutos hábiles antes de usar el calendario con tickets reales. El selector interpreta las horas en la zona local del dispositivo y el servidor calcula los tramos en Santiago. El historial registra quién creó o modificó las reglas.

## Cerrar un ticket y consultar el SLA

1. Selecciona un portafolio con tiempo de Solución y confirma que el administrador haya configurado una jornada activa.
2. En **Editar ficha**, registra las fechas operativas según tus permisos. Puedes añadir el intervalo de colación y una observación. Ese registro queda para auditoría.
3. Selecciona **Cerrar ticket** y confirma la fecha y hora efectiva. El sistema guarda también cuándo se confirmó el cierre. En **Horas** verás **Tiempo de atención**, **SLA** y **Cumplimiento**.
4. Usa **Corregir cierre** si tienes permiso para cambiar la fecha efectiva de un ticket cerrado. El cálculo usa el calendario y el objetivo que quedaron guardados en ese cierre. La confirmación original se conserva y el historial registra el ajuste.

El tiempo de atención suma las horas hábiles entre la recepción y el cierre. Si es igual o inferior al objetivo de Solución, se muestra **Cumple**. Las fechas de contacto, inicio y solución son operativas. La colación se registra para auditoría y la jornada configurada se cuenta completa.

## Consultar el tablero de tickets

El tablero se abre al iniciar sesión como administrador. Usa **Mes**, **Año** o **Rango** para elegir el período. El botón de fecha permite elegir otro mes, año o intervalo. Ambos extremos cuentan según la fecha de recepción en la zona de Santiago.

**Recibidos** es el total del período. **Cerrados** y **Sin cerrar** muestran la situación actual de esos tickets. El porcentaje de cumplimiento se calcula sobre los cierres evaluados. Si el período queda vacío, el tablero muestra cero tickets.

Desde el mismo tablero puedes abrir **Tickets recibidos** o **Administración**. El menú de cuenta permite cambiar la contraseña o cerrar sesión.

## Exportar un respaldo a Excel

1. En el tablero del administrador, selecciona **Exportar a Excel**. Se propone el rango de recepción que estabas consultando. Puedes cambiarlo en la pantalla de exportación.
2. Marca las columnas que quieras incluir. Usa las flechas de cada fila para cambiar el orden en que aparecerán en el archivo. El botón de descarga indica cuántas columnas seleccionaste.
3. Selecciona **Descargar XLSX**. Las fechas usan hora de Santiago. Las duraciones se pueden sumar en Excel y muestran las horas acumuladas, incluso al superar las 24 horas. Los correlativos conservan los ceros iniciales.
4. Si no hay tickets en el rango, el archivo contiene los encabezados elegidos. Puedes guardar la descarga en la carpeta compartida del equipo.

El grupo **HORAS** identifica las columnas de Tiempo de atención, SLA y Cumplimiento cuando están seleccionadas. Si las separas con otras columnas, el grupo se muestra por tramo. Los textos que exceden el tamaño de una celda terminan en puntos suspensivos. Los saltos de línea por encima del límite se muestran como espacios. El contenido original sigue disponible en la ficha. [Límites de Excel](https://support.microsoft.com/en-us/excel/excel-specifications-and-limits?re=true)
