# Aplicación web en AWS: arquitectura propuesta

![Diagrama de red](Diagrama-Craftech.drawio.png)

## La aplicación

Una aplicación web genérica: un frontend en JavaScript que consume una API, datos relacionales, datos de estructura variable consultados por clave y dos microservicios externos. Se dimensionó, sin datos reales, para unos miles de usuarios registrados, unos mil activos por día y entre 100 y 150 concurrentes en el pico.

## Decisiones de arquitectura

- **Dos recorridos del navegador.** El frontend se descarga desde **CloudFront**, que lee de un bucket de **S3 privado** mediante Origin Access Control. Las llamadas a la API van por HTTPS al dominio público de la API (`/api`, con CORS si el origen es distinto), a través del **Internet Gateway** hasta el **ALB**. CloudFront es global y S3 es regional: el bucket queda dentro de la región y fuera de la VPC.
- **VPC con dos zonas de disponibilidad.** Cada zona tiene una subred pública (con su NAT Gateway) y una privada (con el backend y la base). Un único Internet Gateway sirve tanto al ALB como a la salida.
- **ALB público multi-zona.** Reparte las peticiones entre las tareas del backend de ambas zonas.
- **Backend: un servicio ECS con Fargate y Auto Scaling**, con tareas en las subredes privadas de las dos zonas. Fargate evita administrar servidores; Auto Scaling ajusta las tareas a la carga.
- **RDS PostgreSQL Multi-AZ**: instancia primaria y otra en espera con replicación sincrónica. Las tareas se conectan por el **endpoint de RDS**, un DNS que apunta a la primaria vigente, así que una conmutación no cambia la configuración (las conexiones abiertas se cortan y el backend debe volver a conectarse). Se prefirió al PostgreSQL en EC2 porque AWS opera la réplica, los respaldos y la conmutación.
- **DynamoDB** para los datos por clave: servicio regional administrado, fuera de la VPC y dependencia lógica de ambas zonas. Su tráfico sale por el NAT de cada zona (un endpoint de VPC sería una alternativa).
- **Salida a los servicios externos.** Cada tarea sale por el NAT de su zona, que permite conexiones iniciadas desde la VPC y sus respuestas, pero ninguna conexión nueva iniciada desde internet, y de ahí por el Internet Gateway hacia los microservicios A y B (HTTPS).

## Cómo se cumple cada requisito

| Requisito | Cómo se satisface |
|---|---|
| Cargas variables | Auto Scaling del backend, ALB que reparte entre zonas y CloudFront para servir el frontend desde el borde |
| Alta disponibilidad | Backend en dos zonas, ALB multi-zona, RDS Multi-AZ y un NAT por zona: si una zona cae, la otra atiende si tiene capacidad para la carga (con una breve pausa mientras RDS conmuta). Las llamadas síncronas a A y B dependen además de esos servicios |
| Frontend en JavaScript | S3 + CloudFront, publicado por separado de la API |
| Base relacional y no relacional | RDS PostgreSQL y DynamoDB |
| Dos microservicios externos | El backend los consume por HTTPS desde ambas zonas, vía NAT |
| Solución distribuida | Archivos en el borde (CloudFront), tareas en dos zonas, datos relacionales replicados entre zonas y DynamoDB regional |

## Límites

Quedan fuera el diseño de las pantallas, la autenticación, la normativa sobre los datos y el detalle de las APIs externas.
