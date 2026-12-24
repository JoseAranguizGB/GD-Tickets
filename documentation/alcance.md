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

## Preparación corporativa antes de producción

- Completar la validación real de Gmail y de los flujos operativos del MVP. Mantener Flutter Web, ASP.NET Core y PostgreSQL.
- Aplicar la identidad visual oficial (favicon, iconos web, acceso y cabeceras principales), con navegación y acciones intuitivas, superficies neutras y diseño adaptable. Mejorar bandeja, ficha, tablero y administración por entregas verificables.
- Ofrecer una URL HTTPS estable mediante DNS corporativo autorizado, sin depender de la IP o puerto en los marcadores de los usuarios. Confirmar el entorno, certificado y configuración con jefatura.
- Automatizar el respaldo de PostgreSQL cada 24 horas (configurable), antes de una detención controlada y manualmente. Verificar integridad, conservar temporalmente una copia local si la red falla, registrar y probar restauración. El destino de red tendrá permisos restringidos; no alojar allí la base activa.
- Configurar un servicio permanente con arranque automático y preparar GD-Tickets Server Manager para Windows: sin inicio de sesión propio, con autorización del sistema operativo, estado verificable, inicio/detención/reinicio, diagnóstico, configuración de red, PostgreSQL, Gmail, HTTPS y respaldos. Detectar cambios de equipo, proponer ajustes con confirmación y facilitar una migración asistida sin duplicar instancias de producción.

## Fases posteriores

Aplicación Android firmada para distribución interna, importación histórica manual, clasificación automática de solicitudes y automatización de las etapas de atención.
