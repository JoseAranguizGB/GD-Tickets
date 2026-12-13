# Plan de desarrollo

| Fase | Subfases | Criterio de aceptación |
| --- | --- | --- |
| 0. Base del proyecto | 0.1 Arquitectura y documentación. 0.2 Elección del backend y entorno local. | El repositorio explica su estructura, alcance y reglas. La primera base ejecutable tiene instrucciones reproducibles. |
| 1. Acceso | 1.1 Administrador inicial y sesión. 1.2 Operadores, permisos y auditoría. | Se puede iniciar sesión y gestionar permisos desde la web. El backend aplica los permisos y registra los cambios. |
| 2. Ingreso y ficha | 2.1 Sincronización de Gmail. 2.2 Ficha, catálogo, colaboradores y relaciones. | Un correo de prueba aparece en la web con sus datos y adjuntos. Repetir la sincronización conserva un solo registro del mensaje. |
| 3. SLA y cierre | 3.1 Calendario y plazos. 3.2 Cierre y cumplimiento. | El cierre calcula el resultado con el calendario laboral y el objetivo del servicio, incluidos feriados y cierres anticipados. |
| 4. Reportes y entrega | 4.1 Dashboard. 4.2 Exportación. 4.3 Puesta en marcha. | El administrador filtra por recepción, exporta las columnas elegidas y dispone de instrucciones de uso y despliegue. |
| 5. Evolución posterior al MVP | 5.1 Android. 5.2 Importación histórica y automatizaciones. | Los criterios se detallarán al iniciar cada subfase. |

En cada subfase funcional, validar el flujo en la interfaz junto con el backend y registrar el resultado en [estado.md](estado.md).
