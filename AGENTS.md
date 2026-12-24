# Reglas de trabajo de GD-Tickets

- Antes de editar, leer el README, el alcance, el plan, el estado y las decisiones aplicables en `documentation/`.
- Respetar la arquitectura del README. Ubicar cada archivo en la carpeta que corresponda a su responsabilidad. Si el cambio requiere crear, mover o renombrar una carpeta, actualizar el mapa y explicar el motivo en las decisiones del proyecto.
- Documentar el propósito de cada archivo nuevo de código, configuración o automatización con un comentario breve al inicio cuando el formato lo permita. Si el formato carece de comentarios, indicar su propósito en la documentación más cercana. Usar un título descriptivo en los documentos. Actualizar la explicación si cambia la responsabilidad del archivo.
- Crear una rama por tarea, fase o subfase. Preparar el commit con título y descripción, publicar la rama en GitHub y abrir un pull request hacia `main`. Comunicar el enlace, las validaciones realizadas y si GitHub informa conflictos. El responsable del proyecto revisa y fusiona con `main`. Esperar su confirmación antes de iniciar la siguiente fase o subfase.
- Redactar los títulos y las descripciones de los commits y pull requests de forma directa, formal y en primera persona. Describir lo que hice y cómo lo comprobé.
- Implementar las funcionalidades de punta a punta, con interfaz responsiva y backend verificables juntos. Validar los flujos en tamaños de notebook y teléfono.
- Mantener el README, el manual de uso y el estado al día en la misma entrega cuando cambien la instalación, la ejecución, las funciones o el avance. Registrar las decisiones técnicas que afecten el proyecto.
- Documentar por entrega los comandos y fragmentos de código usados para verificarla, sus salidas relevantes, los archivos modificados y las pruebas omitidas con su motivo. Para Gmail, usar correos de prueba y registrar la entrada, el resultado de la API, la inserción y lo que se muestra en la interfaz. Omitir secretos y anonimizar datos personales en las evidencias. Registrar los errores reportados, su corrección y la verificación posterior.
- Mantener credenciales, tokens, claves privadas, datos personales y datos de conexión fuera de Git. Pedir autorización antes de ejecutar operaciones irreversibles.

- Validar cada entrega de frontend y backend con el responsable en su notebook. Guiar paso a paso la preparación de PostgreSQL, creación del rol y la base, ejecución de migraciones, alta inicial y prueba web. El responsable ejecuta los comandos en su equipo y comunica los resultados. Documentar dónde ejecutar cada paso, qué valores usar, qué salida esperar y cómo resolver los errores observados, con fuentes oficiales cuando corresponda. Mantener las instalaciones nuevas sin datos precargados y registrar la prueba como pendiente hasta recibir su confirmación.

## Código limpio y experiencia de uso

- Implementar lo necesario para los requisitos aprobados, sin código, dependencias ni archivos especulativos. Priorizar legibilidad, seguridad, corrección y rendimiento medido antes que la cantidad de líneas.
- Reutilizar lógica cuando aporte valor y evitar abstracciones innecesarias. Antes de retirar un archivo, dependencia o función, comprobar sus referencias directas e indirectas, configuración, recursos, migraciones e historial. No eliminar archivos históricos de migración por parecer vacíos; documentar el motivo y validar el comportamiento después de cualquier eliminación.
- Refactorizar dentro del alcance de la entrega, sin cambiar reglas de negocio de manera unilateral. Registrar las pruebas y las limitaciones reales; no declarar una prueba ejecutada sin evidencia.
- Conservar el logo oficial, usar azul como acción principal y superficies neutras; usar los acentos rosado, verde y naranja según contexto, con texto o iconos además del color. Priorizar acciones visibles, jerarquía, etiquetas claras, estados de carga/error y adaptación a notebook y teléfono. No agregar controles que no tengan una función real.
