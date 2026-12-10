# Plataforma web para psicólogos: arquitectura en AWS

![Diagrama de red](Diagrama-Craftech.drawio.png)

## La aplicación

Se trata de una app en la que cada psicólogo inicia sesión y gestiona sus pacientes mediante fichas con su nombre y forma de contacto, y una agenda de turnos que consta de fecha, hora y modalidad (presencial o virtual) y notas de consulta que solo él pueda visualizar. Los pacientes no usan la plataforma, solo reciben una notificación por WhatsApp o correo con la información de su siguiente turno.

Se dimensionó para unos 3000 psicólogos registrados, 1000 activos por día y entre 100 y 150 concurrentes en el horario pico. Son supuestos, sin datos reales.

## Decisiones de arquitectura

- **Región São Paulo (sa-east-1)**, por la latencia para usuarios en Argentina (donde se concentra la mayoría).
- **Una VPC con dos zonas de disponibilidad.** Cada zona tiene una subred pública (NAT Gateway; el ALB abarca ambas) y una privada (tareas e instancias de RDS). El ALB reparte las peticiones entre las tareas de las dos zonas. Solo el ALB recibe tráfico entrante desde internet hacia la VPC; los NAT solo permiten la salida hacia los proveedores y los servicios regionales (SQS, DynamoDB).
- **Frontend en S3 privado + CloudFront.** Los archivos estáticos se distribuyen desde el borde y no pasan por el backend.
- **Autenticación con Cognito**, y el backend verifica que el expediente pertenezca al psicólogo antes de devolver datos o notas. Se eligió en lugar de una autenticación propia, que implicaría más responsabilidad sobre contraseñas y sesiones.
- **Backend en ECS con Fargate**, con una tarea de API y una de envío por zona y Auto Scaling. Evita operar servidores, a diferencia de EC2. La API escala según las solicitudes y el envío según los mensajes acumulados en la cola.
- **RDS PostgreSQL Multi-AZ** para fichas, contactos, turnos y estado de los avisos. Una restricción de unicidad por psicólogo, fecha y hora (sobre franjas fijas) impide turnos superpuestos; la interfaz solo ayuda deshabilitando los horarios ocupados. Se prefirió el servicio administrado a PostgreSQL en EC2, donde habría que operar la réplica y la conmutación.
- **DynamoDB** para las notas: tienen campos variables, se leen por expediente y nunca se buscan.
- **Avisos con SQS** (una cola, un mensaje por canal). Al agendar, el turno y sus avisos pendientes se guardan en una sola transacción de PostgreSQL. Luego un proceso en segundo plano de la API los publica en la cola, y las tareas de envío los consumen y salen por el NAT hacia los proveedores. Cada canal conserva su estado (pendiente, enviado, fallido) y, si se agotan los reintentos, el psicólogo puede reenviar desde el turno. Así un turno no se pierde si falla un proveedor.

## Cómo se cumple cada requisito

| Requisito | Cómo se satisface |
|---|---|
| Cargas variables | Auto Scaling de las tareas de API y envío, CloudFront para el frontend y SQS para absorber el pico de avisos al final de la jornada |
| Alta disponibilidad | Dos zonas, una tarea de API y una de envío por zona, RDS Multi-AZ y un NAT por zona: si una zona cae, la otra sigue atendiendo y enviando avisos (con una breve pausa mientras RDS conmuta, si cae la zona de la primaria) |
| Frontend en JavaScript | S3 + CloudFront, publicado por separado de la API |
| Base relacional y no relacional | RDS PostgreSQL (fichas, turnos, avisos) y DynamoDB (notas) |
| Dos servicios externos | Proveedores de correo y de WhatsApp, a los que se llega por el NAT |
| Solución distribuida | CloudFront, SQS, DynamoDB y RDS Multi-AZ, servicios administrados repartidos entre zonas o capas |

## Límites

Las sesiones de terapia tienen duración fija. Quedan fuera del alcance el diseño detallado de las pantallas, la normativa sobre datos de salud y el detalle de las APIs de los proveedores. Los tamaños de los recursos y el costo mensual están en [`costos.md`](costos.md).
