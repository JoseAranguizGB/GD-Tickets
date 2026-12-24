# Continuidad de GD-Tickets

Usa este archivo como contexto al abrir un chat de Codex en otro notebook. El repositorio es JoseAranguizGB/GD-Tickets. Indica al nuevo chat la ruta local del clon y pídele que lea AGENTS.md, README.md, documentation/estado.md, documentation/decisiones.md y documentation/plan.md.

## Estado confirmado

- El responsable preparó PostgreSQL 16.16 en el puerto 5432, creó gd_tickets_dev y su rol gd_tickets_dev_app y aplicó las migraciones 001 a 007.
- Creó el administrador con bootstrap-admin, compiló Flutter web e inició sesión. Navegó por la interfaz. Quedan por probar las acciones de tickets, el cierre y la exportación en su instalación.
- Cambió el correo de inicio de sesión del administrador mediante pgAdmin.
- Creó una etiqueta en el buzón corporativo de Soporte TI. Confirmar su nombre exacto al configurar la prueba.
- El primer acceso real a Gmail sigue pendiente. El modo OAuth de escritorio actual solo admite cuentas personales @gmail.com. La tarea de Gmail pendiente (4.3.2, después de validar y fusionar la identidad visual 4.3.1) es adaptarlo al consentimiento de la cuenta corporativa de Soporte TI, con gmail.readonly, etiqueta y fecha de corte. La cuenta de jefatura aprueba la configuración de Workspace y la cuenta de Soporte TI consiente el acceso a su buzón.
- La guía corporativa gmail.md describe la preparación del cliente de escritorio para jefatura. Después, usar consentimiento OAuth del buzón y verificar su identidad. Probar con un correo ficticio etiquetado y verificar que se importa una sola vez.

## Forma de trabajo

- Trabajar en español. Indicar los nombres de los archivos .md.
- Crear rama, publicar y abrir PR hacia main. Redactar commits y PR en primera persona. El responsable revisa y fusiona.
- Desarrollar frontend y backend en conjunto. El responsable ejecuta comandos y prueba en su notebook. Dar pasos concretos y documentar sus resultados. Mantener README, manual de uso y estado al día.
- Mantener las instalaciones nuevas sin datos precargados. Los catálogos se administran mediante activación y desactivación.
- Usar la paleta del logo y un diseño responsivo para la bandeja, la ficha y el tablero.

Para reinstalar o restaurar PostgreSQL, usar documentation/postgresql.md. Para el alta y arranque, usar README.md. Mantener contraseñas, JSON y tokens fuera del repositorio y del chat.

## Qué problema resuelve el proyecto

GD-Tickets reemplaza el registro manual en Excel de las solicitudes que llegan a Soporte TI. El correo da origen a la ficha y los operadores completan su gestión. El administrador consulta KPI y exporta Excel como respaldo para Drive. La edición de tickets y catálogos debe conservar auditoría. El Excel anterior sirve de referencia para las columnas del reporte, mientras que los registros y correlativos salen de PostgreSQL.

## Decisiones del negocio que debes conservar

- Importar el primer correo de cada hilo. Las respuestas del mismo hilo quedan fuera. Un correo nuevo sobre el mismo problema se gestiona como ticket independiente y se puede relacionar manualmente con otros. Ordenar por fecha y hora de recepción y deduplicar por identificador de Gmail.
- La fecha de recepción define el rango de consultas, KPI, exportación y numeración. Número mensual desde 1 y Ticket anual desde 1. Un correo antiguo insertado en su posición puede desplazar los correlativos siguientes del mes y del año. La identidad interna debe ser estable. Importación histórica manual y clasificación automática por IA quedan para después.
- MVP: importar asunto, cuerpo, fecha/hora, nombre y correo del remitente y adjuntos. El operador selecciona el portafolio manualmente. Vincular el área al remitente cuando coincide con un colaborador registrado. Mantener observaciones como campo opcional.
- MVP: el cumplimiento automático compara las horas hábiles entre recepción y cierre efectivo con las horas de solución del servicio seleccionado. SLA en días es referencial. Contacto, diagnóstico y cierre automático se pueden ampliar en otra etapa. El administrador configura el calendario, feriados y jornadas especiales. Como referencia operativa, lunes y martes 08:30 a 18:30 y miércoles a viernes 08:30 a 17:30. La colación se registra para auditoría y el cálculo sigue contando durante ella. La corrección de marcas de tiempo requiere permiso y auditoría.
- Un operador nuevo parte sin permisos. Con permiso de consulta puede ver todos los tickets. Edita según los permisos concedidos. El administrador puede crear, editar y activar o desactivar catálogos como SLA, estados, colas, áreas y colaboradores. El histórico debe conservar las referencias a valores desactivados.
- El tablero es la pantalla inicial del administrador. Mostrar cantidades y cumplimiento por rango de recepción. En Excel, permitir seleccionar y ordenar las columnas y elegir un rango de fechas.
- Web responsiva primero. El servicio quedará en un notebook corporativo, accesible desde la red corporativa o por VPN. La APK Android queda para después, con distribución interna, firma estable y aviso de actualización ahora o más tarde. Aplicar la paleta del logo a medida que se validen las pantallas.

## Arquitectura y fuentes

- Repositorio: https://github.com/JoseAranguizGB/GD-Tickets. Usar la ruta local del clon.
- Frontend Flutter en frontend/. Backend ASP.NET Core .NET 10 en backend/src/. PostgreSQL 16 y migraciones SQL en database/migrations/. Documentación en documentation/.
- Leer primero AGENTS.md, README.md, documentation/alcance.md, documentation/plan.md, documentation/estado.md y documentation/decisiones.md. Para cualquier discrepancia entre este resumen y el código, revisar el historial y confirmar la regla antes de modificarla.
- Versiones de referencia verificadas durante las pruebas: PostgreSQL 16.16 y aplicación compilada para net10.0. Verificar la herramienta Flutter instalada en el equipo nuevo. No asumir que PowerShell conserva variables del notebook anterior.

## Continuidad de la evolución corporativa

La entrega 4.3.1 incorpora identidad visual y reglas de código limpio. Confirmar en main si el PR está fusionado y si el responsable validó el acceso en notebook y teléfono antes de continuar a 4.3.2. El plan incluye, después de Gmail y la mejora responsiva de los flujos, respaldos cada 24 horas, manuales y por detención controlada, servicio permanente, DNS interno HTTPS y Server Manager sin cuenta propia, con permisos de Windows y configuración/migración asistida. Son requisitos planificados, no funciones disponibles todavía. Consultar plan.md y decisiones.md; confirmar con jefatura el entorno y las autorizaciones.

## Reanudar la integración de Gmail

1. Revisar en el clon backend/src/Gmail/GmailPersonalOAuth.cs, backend/src/Gmail/GmailIntake.cs y backend/src/Program.cs. Revisar también documentation/gmail-personal.md y documentation/gmail.md. El flujo de escritorio existente usa consentimiento de solo lectura, valida la identidad del buzón y cifra el token local con DPAPI. El modo personal está limitado a @gmail.com y a una base local terminada en _dev. La prueba simulada verificó la etiqueta, el original del hilo y la deduplicación. La prueba con Google real sigue pendiente.
2. El plan acordado es usar OAuth por buzón para Soporte TI. La cuenta de jefatura administra Workspace y es distinta del buzón. Verificar si jefatura ya preparó en Google Cloud un cliente OAuth de escritorio para público interno y si la política de Workspace requirió permitirlo. La integración solicita únicamente https://www.googleapis.com/auth/gmail.readonly. Este camino usa el consentimiento individual del buzón. Mantener la delegación en todo el dominio fuera de esta prueba.
3. Preparar una rama para la adaptación. Reutilizar el flujo OAuth, validar que el perfil devuelto sea el buzón configurado y conservar la exigencia de etiqueta, corte y entorno de desarrollo. Verificar cómo queda el comportamiento de los modos existentes. Actualizar la guía corporativa con los botones y comandos efectivos. Trabajar con el responsable para ejecutar el consentimiento en su propio notebook. El cliente JSON se guarda fuera del repositorio. Pedir como contexto la ruta local, la etiqueta exacta y si jefatura terminó la configuración.
4. Prueba de extremo a extremo: escoger el corte antes de un correo ficticio nuevo, dejarlo en Recibidos y aplicarle la etiqueta. Verificarlo en Tickets recibidos y comparar remitente, asunto, cuerpo y fecha. Usar otro correo ficticio sin etiqueta como control. En el ciclo siguiente, comprobar que el primer ticket aparece una sola vez. Registrar la evidencia sin datos personales ni credenciales. Confirmar con el responsable antes de registrar el paso como completado.
5. Creación y revisión del PR: nombre y cuerpo en primera persona, validaciones y pendientes. El responsable revisa y fusiona. Tras la importación real, probar ficha, catálogos, cierre y KPI/Excel antes de considerarlos validados en su equipo.

## Si el notebook nuevo parte desde cero

1. Clonar el repositorio y actualizar main. Revisar git status y no asumir que el PR anterior está fusionado sin comprobarlo.
2. Seguir postgresql.md desde la conexión en pgAdmin. Crear el rol y la base y aplicar las migraciones en orden, o restaurar el respaldo en una base vacía. El entorno antiguo de prueba de la fase 4.3 usaba 55441. La instalación que el responsable preparó y probó usaba 5432.
3. Si la base es nueva, configurar ConnectionStrings__GdTickets en PowerShell con la contraseña ya creada para el rol de PostgreSQL. Ejecutar bootstrap-admin y confirmar gd_tickets_dev. En los avisos finales se elige la contraseña nueva para entrar a la web. Un error 28P01 en la prueba anterior se debió a introducir esa contraseña nueva en el aviso destinado al rol PostgreSQL. Si se restaura el respaldo, la cuenta existente ya viene en la base.
4. Seguir README.md para compilar Flutter y arrancar la API, con Gmail desactivado para el primer acceso. Si otra API mantiene bloqueada GdTickets.Api.dll, compilar a una carpeta aislada con dotnet build backend/src/GdTickets.Api.csproj -o <ruta-de-salida> y ejecutar la DLL de esa salida. Confirmar inicio de sesión antes de probar Gmail.

## Mensaje para pegar en el nuevo chat

Estoy continuando GD-Tickets desde otro notebook. Lee documentation/continuidad.md. Lee el archivo completo y las guías del repositorio mencionadas. Confirma en el clon qué está en main y qué queda pendiente, y conserva el flujo de ramas y PR. Quiero retomar la integración OAuth de solo lectura para el buzón de Soporte TI y probarla por pasos en mi notebook. Yo ejecuto los pasos de PostgreSQL, Google y la prueba en el equipo, y te comparto la salida sin secretos. Antes de iniciar, confirma que la entrega 4.3.1 se fusionó y validó. Después revisa el OAuth existente y la documentación, y avanza con la adaptación sin activar la sincronización real hasta que yo haga el consentimiento.
