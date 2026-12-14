# Alcance del MVP

- Aplicación web interna en español, responsiva en navegador de notebook y teléfono, con Flutter Web y PostgreSQL.
- Ingreso automático desde Gmail por una fecha de inicio configurable. Conservar el mensaje inicial de cada hilo, sus adjuntos y los metadatos de recepción. Identificar mensajes ya registrados y retomar la sincronización al reiniciar el servicio.
- Operación manual del ticket. Seleccionar el portafolio según el catálogo de servicios y registrar las fechas operativas. Al cerrar, comparar las horas hábiles desde la recepción hasta el cierre efectivo con las horas de Solución del servicio. Mostrar Cumple o No cumple. Los días del SLA son referenciales.
- Administrar el calendario laboral y sus excepciones. El administrador configura la jornada y las excepciones. Como referencia operativa, la jornada indicada es lunes y martes de 08:30 a 18:30 y miércoles a viernes de 08:30 a 17:30. Registrar la colación del operador cuando corresponda para auditoría.
- Completar Cliente con el remitente y Área mediante el registro de colaboradores. Gestionar colas, servicios, áreas y colaboradores desde administración. Permitir vincular tickets relacionados.
- Crear el administrador inicial por consola una sola vez. Crear operadores sin permisos y asignarlos desde administración. Registrar los cambios administrativos y operativos en auditoría.
- Mostrar al administrador un dashboard al iniciar sesión con recuentos por estado y cumplimiento. Filtrar por fecha de recepción. Exportar XLSX con selección y orden de columnas.

## Ficha y exportación

Las 18 columnas de referencia son Número, Ticket, Portafolio, Título, Requerimientos, Observaciones, Creado en cuenta Soporte TI, Fecha de contacto, Fecha de inicio, Fecha de cierre, Tiempo de atención, SLA, Cumplimiento, Responsable, Cola, Estado, Cliente y Área. El grupo visual HORAS reúne Tiempo de atención, SLA y Cumplimiento.

## Fases posteriores

Aplicación Android firmada para distribución interna, importación histórica manual, clasificación automática de solicitudes y automatización de las etapas de atención.
