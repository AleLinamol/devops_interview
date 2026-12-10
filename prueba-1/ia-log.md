## Resumen de la Etapa 1 · Requisitos

**Qué me pediste.** Leer la consigna oficial y convertir la Prueba 1 en un checklist verificable que distinguiera los requisitos base del desafío adicional e identificara las dudas abiertas.

**Qué conceptos expliqué.** Cargas variables, alta disponibilidad, distribución, función de las bases relacional y no relacional, y relación entre los supuestos de uso y el costo.

**Qué alternativas presenté.** Señalé que la consigna admite AWS o GCP para el diseño y pide la calculadora de AWS para el desafío adicional. Dejamos la comparación para la etapa de proveedor.

**Qué decidiste vos.** Confirmaste el checklist. Estableciste que el desafío adicional es obligatorio para tu postulación Semi Senior y que vos vas a producir los entregables.

## Resumen de la Etapa 2 · Aplicación hipotética

**Qué me pediste.** Guiarte con preguntas para definir el producto, sus usuarios, los picos de carga, los datos de cada base y el comportamiento ante fallas de los servicios externos.

**Qué conceptos expliqué.** La concurrencia en el pico orienta la capacidad necesaria y el volumen de operaciones ayuda a estimar el consumo mensual. La base relacional puede proteger una reserva ante solicitudes simultáneas mediante una restricción de unicidad, siempre que los turnos se elijan de franjas fijas que no se superponen. Una base documental encaja con notas de campos variables que se leen por expediente. El backend verifica quién puede acceder a los datos, y el estado del turno se maneja por separado del estado de cada aviso.

**Qué alternativas presenté.** Exploramos los accesos entre consultas y la planificación de agenda como momentos de mayor demanda. Para los turnos, comparamos franjas fijas con horarios de inicio libres, y el reintento automático de avisos con el reenvío manual. También revisamos si permitir uno o varios contactos y cómo elegir los canales de envío.

**Qué decidiste vos.**

- **Producto y acceso.** Una plataforma de expedientes y agenda para psicólogos. Cada profesional inicia sesión y accede únicamente a sus propios expedientes. Los pacientes solo reciben avisos.
- **Demanda.** Supuestos tentativos de 3.000 psicólogos registrados, 1.000 activos en un día típico y entre 100 y 150 concurrentes en el pico. Los accesos breves a expedientes se concentran durante el horario de consultas. La carga de turnos y el envío de avisos se concentran al final de la jornada.
- **Datos.** La base relacional guarda la ficha básica del paciente, los contactos y los turnos. La base no relacional guarda las notas de cada consulta, con campos variables y vinculadas mediante el identificador del expediente. Las notas se leen al abrir el expediente, sin búsqueda en su contenido.
- **Agenda.** Los turnos registran fecha, hora y modalidad presencial o virtual. Se eligen de una grilla de franjas fijas. La interfaz deshabilita las ocupadas y la base relacional impide que un psicólogo reserve dos veces la misma franja.
- **Avisos.** El backend usa dos proveedores externos, uno de correo y otro de WhatsApp. Cada paciente debe tener al menos un contacto y recibe el aviso por todos los canales cargados. Si falla un envío, el turno queda agendado y el aviso de ese canal queda pendiente de reintento.

## Resumen de la Etapa 3 · Proveedor

**Qué me pediste.** Comparar AWS y GCP para la Prueba 1 y explicar qué criterios pesaban, teniendo en cuenta que el desafío adicional exige la calculadora de AWS.

**Qué conceptos expliqué.** Ambos proveedores permiten distribuir recursos entre zonas. La familiaridad con el proveedor ayuda a explicar el diseño. Usar la calculadora del mismo proveedor permite presupuestar los servicios que aparecen en el diagrama.

**Qué alternativas presenté.** Diseñar y estimar en AWS, o diseñar en GCP y consultar si Craftech acepta una estimación basada en servicios equivalentes de AWS. Recomendé AWS por la correspondencia directa entre el diseño y el presupuesto.

**Qué decidiste vos.** Elegiste AWS aunque tu experiencia previa es con GCP. Priorizaste cumplir el desafío adicional y usar la misma arquitectura para el diagrama y la estimación. También comentaste que entendés que Craftech es partner de AWS y pediste referencias breves a los equivalentes de GCP cuando se presenten servicios de AWS.

## Resumen de la Etapa 4 · Diseño por capas

**Qué me pediste.** Guiarte por el flujo de una petición, la red, el cómputo y escalado, los datos, la integración con servicios externos y la alta disponibilidad. También pediste comparar São Paulo con otras regiones por latencia y costo, y usar equivalentes de GCP como referencia al presentar servicios de AWS.

**Qué conceptos expliqué.** La publicación separada del frontend y las llamadas del navegador a la API, el alcance de una VPC y sus subredes por zona, el escalado horizontal de la API, la conmutación de PostgreSQL Multi-AZ, las claves para consultar notas en DynamoDB, el registro transaccional de avisos pendientes, el procesamiento asíncrono con una cola y la continuidad de la salida a internet y de los procesos de envío ante una falla zonal.

**Qué alternativas presenté.** Servir el frontend desde el backend o publicarlo por separado. Usar subredes privadas compartidas o separar aplicación y datos en subredes distintas. Comparar São Paulo y Virginia del Norte. Ejecutar la API en ECS con Fargate o en EC2 con Auto Scaling. Usar RDS para PostgreSQL Multi-AZ u operar PostgreSQL en EC2, y usar DynamoDB para las notas. Procesar los avisos directamente desde PostgreSQL o publicarlos en SQS. Usar un NAT regional, un NAT zonal por zona o un único NAT zonal compartido. Ejecutar una tarea de envío por zona o recuperar una única tarea en la zona sana.

**Qué decidiste vos.**

- **Flujo.** Publicar el frontend JavaScript por separado para servir los archivos estáticos sin cargar la API. Tras iniciar sesión, mostrar tarjetas con el nombre elegido para cada paciente y recuperar las notas al abrir el expediente.
- **Red.** Usar São Paulo como región base por la latencia esperada para usuarios en Argentina, con Virginia del Norte como referencia de costos. Usar dos zonas, cada una con una subred pública y una privada, y separar el backend de la base relacional con reglas de acceso.
- **Cómputo.** Ejecutar la API en ECS con Fargate, con dos tareas en operación normal, una por zona, y escalar según la carga.
- **Datos.** Usar RDS para PostgreSQL Multi-AZ por la réplica y la conmutación administradas y para proteger la unicidad de los turnos. Usar DynamoDB para las notas, agrupadas por ID de expediente y ordenadas por fecha.
- **Avisos.** Guardar el turno y un aviso pendiente por canal en la misma transacción de PostgreSQL. Publicar los pendientes en una sola cola SQS. Si un canal agota sus reintentos, mostrarlo como fallido en el turno y permitir reenviarlo. Considerar SNS con una cola por canal como posible evolución.
- **Alta disponibilidad.** Mantener una tarea de envío activa y un NAT Gateway en cada zona, además de las dos tareas de la API. Evaluar una sola tarea de envío y un NAT compartido como recortes de presupuesto, aceptando que los avisos puedan quedar pendientes ante una falla zonal.

## Resumen de la Etapa 5 · Convenciones del diagrama

**Qué me pediste.** Explicar cómo representar y leer un diagrama de red de AWS. Antes de cerrar la etapa, pediste dos alternativas para publicar y distribuir el frontend, definir la entrada de la API y autenticar a los psicólogos.

**Qué conceptos expliqué.** Los recuadros muestran la región, la VPC, las zonas y las subredes. Las flechas indican quién inicia cada comunicación y sus etiquetas distinguen peticiones, consultas y avisos asíncronos. Vimos dónde ubicar los servicios administrados y los proveedores externos. También distinguimos la autenticación del psicólogo de la autorización que verifica si puede acceder a un expediente.

**Qué alternativas presenté.** S3 privado con CloudFront o Amplify Hosting para el frontend. Un ALB público o API Gateway con un ALB interno mediante VPC Link para la entrada de la API. Cognito User Pools o autenticación gestionada por el backend para el inicio de sesión.

**Qué decidiste vos.** Elegiste S3 privado con CloudFront para hacer visible la distribución del frontend, un ALB público para aprovechar las dos zonas ya elegidas y Cognito para delegar la gestión de credenciales. Priorizaste mantener simple la solución.

## Guardado de la descripción

El texto de la descripción es mío. Codex solo lo guardó en Markdown. Antes de guardarlo apliqué cuatro correcciones que me sugirió Claude tras revisar mi borrador: (a) aclarar que solo el ALB recibe tráfico desde internet y que los NAT solo permiten salida, (b) precisar que la restricción de unicidad funciona sobre franjas fijas, (c) agregar una frase sobre el rol del ALB y (d) enlazar costos.md desde «Límites». Las decidí y las aprobé yo.

## Retoques de la revisión de la Etapa 6

Apliqué al texto de la descripción cuatro retoques surgidos de la revisión de Codex: (a) precisé que las subredes privadas alojan las tareas y las instancias de RDS, (b) aclaré que solo el ALB recibe tráfico entrante desde internet hacia la VPC y que los NAT solo permiten la salida hacia los proveedores y los servicios regionales, (c) indiqué en la fila de alta disponibilidad la pausa de RDS durante la conmutación y (d) indiqué las señales de escalado de la API y del envío. También pedí a Claude que editara el archivo del diagrama para eliminar la flecha de la tarea de envío de la zona B hacia RDS en espera, que contradecía «solo conmutación». El texto de la descripción es mío y Codex solo lo guardó en Markdown.

## Supuestos de volumen mensual · Etapa 7

Adopté 1.000 psicólogos activos en un día típico, entre 4 y 8 turnos cargados por psicólogo activo y un pico de agenda de entre 1 y 2 horas al final de la jornada. Claude propuso los rangos de turnos y duración del pico, y yo los adopté como supuestos sin datos reales. Sugerí la aritmética para pasar a volúmenes mensuales: multiplicar los psicólogos activos por día por los turnos por psicólogo y por los días de actividad del mes. Para los avisos, partir del volumen de turnos y multiplicarlo por los canales cargados por paciente. Quedan por definir los días de actividad, la proporción de pacientes con uno o dos canales y los reintentos.
