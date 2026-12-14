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

## Prueba integral en el notebook

En la fase 4.3, después de validar la exportación de la fase 4.2, se ensayará el flujo completo en el equipo de desarrollo. Antes de modificar PostgreSQL, confirmaremos el destino y los permisos. Partiremos de una base de desarrollo separada.

1. Crear el rol y la base, aplicar las migraciones, crear el administrador inicial e iniciar la aplicación.
2. Configurar un servicio SLA, una jornada y un operador con permisos de prueba.
3. Configurar un buzón de prueba autorizado, enviar un correo con adjunto y comprobar que se genera un solo ticket.
4. Editar la ficha, cerrar el ticket, revisar el cálculo de SLA y comprobar su aparición en el tablero.
5. Exportar el rango y las columnas elegidas a Excel, y registrar los resultados. La prueba con Gmail real requiere la cuenta autorizada indicada en la [guía de Gmail](gmail.md).

Los pasos y el estado de la instalación preparada se encuentran en la [guía de prueba integral local](prueba-integral.md).
