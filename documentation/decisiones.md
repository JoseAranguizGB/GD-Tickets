# Decisiones del proyecto

| Tema | Decisión vigente |
| --- | --- |
| Cliente | Flutter Web con Dart para el MVP. Android se considera una segunda entrega del mismo frontend. |
| Entornos de datos | Usamos una base de desarrollo dedicada con un rol propio. Las verificaciones automatizadas pueden usar clústeres temporales aislados. Al desplegar, la base oficial partirá de las mismas migraciones, con un rol y credenciales distintos y sin datos de prueba. |
| Persistencia | PostgreSQL 16.16 es la versión de referencia para el entorno local de Windows. El cliente 16.16 y la disponibilidad del servicio local se verificaron en la fase 0.2. La fase 1.1 agregó la conexión autenticada de la API, verificada en una instancia aislada de PostgreSQL. PostgreSQL es la fuente de los datos. Excel se utiliza para exportaciones y respaldos. |
| Identidad y correlativos | El ticket tiene un ID interno estable. Número reinicia en 1 cada mes y Ticket en 1 cada año. Ambos reflejan el orden cronológico de recepción con desempate estable y se calculan antes de aplicar los filtros de consulta. |
| Correo original | Para Gmail uso el formato RAW y conservo el MIME original y sus adjuntos en PostgreSQL. La web muestra el cuerpo como texto. |
| Sincronización | Comienza desde una fecha elegida. El identificador de Gmail evita duplicados al repetir una consulta. Un correo operativo recibido tarde puede cambiar los correlativos derivados. |
| Catálogos y calendario | Las instalaciones nuevas comienzan sin registros. El administrador crea y activa las opciones. Desactivar conserva las referencias y la auditoría. Las instalaciones anteriores conservan los registros que ya tengan. |
| Área del cliente | La ficha consulta el área vigente del colaborador activo según su correo. El correo original se conserva. |
| SLA | El cierre compara el tiempo hábil desde la recepción hasta la fecha efectiva de cierre con las horas de Solución del servicio. Un resultado igual al objetivo cumple. La colación se registra para auditoría y no altera ese cálculo. El cierre conserva el calendario y el objetivo aplicados para que los cambios futuros de configuración no alteren sus resultados. Las correcciones de fecha recalculan con esos mismos insumos. |
| Tablero | Las fechas de inicio y fin son inclusivas en la zona de Santiago y filtran por recepción. El estado y el cumplimiento son los que registra el ticket al consultar. El porcentaje usa únicamente los cierres evaluados. |
| Exportación Excel | Usa la fecha de recepción en Santiago e incluye el orden de columnas elegido. Calcula los correlativos antes de filtrar. Las fechas y duraciones son tipos de Excel y los identificadores con ceros se conservan como texto. El resultado y objetivo de un ticket cerrado son los guardados al cierre. |
| Alojamiento | La web y la API se ofrecen dentro de la red corporativa, con acceso remoto mediante VPN. El equipo servidor requiere salida a Gmail. |
| Android | Distribución interna de APK. Conservar el identificador y la firma entre versiones y aumentar el código de versión. |
| Backend | ASP.NET Core sobre .NET 10 para ofrecer una API HTTP compartida y servir la compilación de Flutter Web desde el mismo origen en el equipo Windows. |

## Diseño responsivo de la bandeja y el tablero

Usaremos un diseño propio con azul del logo de Global Data como color de acción, superficies neutras y acentos del logo para estados. Cada estado llevará texto además del color. En escritorio, la bandeja tendrá búsqueda y filtros encima de la tabla. En pantallas anchas podrá mostrarse la ficha junto a la lista. En móvil, la bandeja priorizará asunto, estado y fecha, con la ficha en pantalla completa. Guardar y Cerrar ticket estarán cerca de los campos que afectan y el cierre conservará su confirmación. Validaremos los cambios con acciones reales en notebook y celular a medida que se implementen.

Referencias. [Diseño adaptable de Flutter](https://codelabs.developers.google.com/codelabs/flutter-animated-responsive-layout) · [Listas de trabajo de soporte](https://support.atlassian.com/jira-service-management-cloud/docs/what-are-queues/)
