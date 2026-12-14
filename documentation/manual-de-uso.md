# Manual de uso de GD-Tickets

Para abrir la primera versión local, seguir los pasos de ejecución del [README](../README.md). Un encargado de TI prepara la base y crea el primer administrador por consola siguiendo el README.

## Iniciar y cerrar sesión

1. Abrir GD-Tickets en el navegador e ingresar el correo y la contraseña de la cuenta.
2. Seleccionar **Ingresar**. La página muestra el correo y el rol de la sesión activa.
3. Seleccionar **Cerrar sesión** al terminar.

La sesión vence después de 30 minutos sin solicitudes autenticadas o 12 horas desde su inicio. Tras cinco intentos incorrectos, la cuenta queda bloqueada por 15 minutos. Si aparece un error de conexión, comprobar que la web y el servicio estén en ejecución.

Las próximas entregas agregarán aquí las instrucciones para acceder, buscar y gestionar tickets, consultar el dashboard y exportar archivos Excel. Cada sección indicará los permisos requeridos y se actualizará cuando la función se pueda usar.

## Administrar operadores y revisar auditoría

1. Entrar con la cuenta administradora, seleccionar **Administración** y abrir **Operadores**.
2. Seleccionar **Nuevo operador**, ingresar su correo y compartir por un canal privado la contraseña que aparece una sola vez. La cuenta se crea activa y sin permisos. La contraseña temporal vence en 24 horas y el operador debe cambiarla para continuar.
3. Abrir una cuenta para conceder permisos o desactivarla. Una cuenta desactivada conserva su registro y pierde las sesiones vigentes. Si necesita una nueva contraseña, usar **Restablecer contraseña** en el menú de la cuenta. Esta acción emite otra temporal y revoca las sesiones vigentes.
4. Abrir **Auditoría** para consultar actor, fecha, cuenta afectada y, cuando corresponda, estado y permisos anteriores y nuevos. Seleccionar **Cargar más** para consultar eventos anteriores.

Los permisos de lectura, edición general, cambio de hora de contacto y cambio de fecha de inicio se aplican desde la ficha. El administrador también puede cambiar su propia contraseña desde la pantalla de sesión.

## Consultar tickets recibidos

Selecciona **Tickets recibidos**. La bandeja ordena los correos por recepción, del más reciente al más antiguo. Selecciona un ticket para ver el remitente, asunto, cuerpo y adjuntos. Selecciona un archivo para descargarlo. El administrador y los operadores con **Ver tickets** tienen acceso a esta pantalla. La guía de [conexión a Gmail](gmail.md) explica cómo activar la sincronización.

## Gestionar la ficha y los catálogos

- En **Tickets recibidos**, busca por título, correo del cliente o número anual. Abre un ticket para ver su número mensual, su correlativo anual y el correo original.
- Usa **Editar ficha** para seleccionar el portafolio y la cola, asignar un responsable, ajustar el título, los requerimientos y las observaciones, y cambiar el estado. Los permisos de contacto e inicio permiten registrar sus fechas por separado. Si la ficha cambió mientras la editabas, vuelve a abrirla antes de guardar.
- Usa **Vincular ticket** para buscar y relacionar otro ticket. El vínculo aparece en ambos registros. El administrador puede consultar el **Historial de cambios** de la ficha.
- En **Administración → Catálogos**, crea, edita o desactiva servicios, colas, áreas y colaboradores. Los tiempos de contacto, diagnóstico y solución se ingresan en minutos. Los días del SLA son referenciales. Registra el correo corporativo y el área del colaborador para que la ficha muestre el área por coincidencia con el remitente. Desactivar un servicio o una cola lo retira de las nuevas selecciones y conserva las asignaciones previas.
- El cierre y el cálculo de cumplimiento se incorporarán en la fase de SLA.
