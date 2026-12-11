# Estimación de costos mensual

Estimación del caso base de la [arquitectura propuesta](descripcion.md), hecha con la [calculadora oficial de AWS](https://calculator.aws/). Todos los importes son los que muestra la calculadora; no se usaron precios de otras fuentes.

- **Región:** South America (São Paulo), `sa-east-1`: se supone que los usuarios están en Argentina. Virginia del Norte se mide solo como comparación de costos.
- **Moneda y período:** USD por mes, con un mes de 30 días.
- **Fecha de la estimación:** 11/12/2026.
- **Carga:** hipotética, sin datos reales. Los supuestos están abajo.

## Supuestos de carga

| Supuesto | Valor | Resultado |
|---|---|---|
| Usuarios activos | 1.000 por día, los 30 días del mes | |
| Peticiones a la API | 50 por usuario activo por día | **1.500.000 por mes** (0,58 por segundo en promedio) |
| Pico | 100–150 usuarios concurrentes, una petición cada 10 s | 10–15 por segundo, durante 30 minutos por día |
| Visitas al frontend | 2 por usuario activo por día | 60.000 por mes; la mitad descarga archivos de CloudFront |
| DynamoDB | De cada 100 peticiones, 40 leen y 10 escriben; ítems de hasta 2 KB | 600.000 lecturas y 150.000 escrituras por mes |
| Llamadas a servicios externos | De cada 100 peticiones, 20 llaman a un servicio y 5 a ambos | 450.000 llamadas por mes |

## Desglose mensual

| Servicio | Parámetros cargados | Justificación | USD/mes |
|---|---|---|---:|
| **Fargate (permanente)** | 2 tareas de 1 vCPU y 2 GB, Linux x86_64, 720 h | Una tarea por zona de disponibilidad: el mínimo responde a la alta disponibilidad, no a la carga. | 122,11 |
| **Fargate (adicional)** | 30 tareas de 1 h (1 h por día) | Una tarea extra durante el pico de 30 minutos, con margen de arranque y reducción. | 2,55 |
| **RDS PostgreSQL** | Multi-AZ (primaria y standby), `db.t4g.medium`, 20 GB gp2, sin backup adicional | Clase con 4 GiB para tener margen de caché y conexiones mientras no se mide la carga real. | 209,49 |
| **DynamoDB** | Bajo demanda, clase estándar, ítems de 2 KB, 2 GB, 150.000 escrituras y 600.000 lecturas eventuales | Datos consultados por clave; la lectura eventual consume la mitad de unidades. | 1,09 |
| **Application Load Balancer** | 1 ALB, 30 GB procesados, 0,58 conexiones nuevas por segundo, 5 s de duración media | Una conexión nueva por petición, como cota alta. | 25,15 |
| **CloudFront** | 45 GB a internet, 360.000 solicitudes HTTPS, usuarios en Sudamérica | Entrega del frontend desde el borde. | 5,74 |
| **S3 Standard** | 1 GB, 18.000 solicitudes GET (el 5 % de las de CloudFront llega al origen) | Cota simple para las versiones del frontend. | 0,05 |
| **Transferencia de datos** | 28 GB a internet, 5 GB entre zonas | Respuestas de la API (27 GB) y llamadas salientes (0,45 GB), redondeadas hacia arriba; tráfico SQL entre zonas. | 4,30 |
| **IPv4 públicas** | 4 direcciones en uso, 730 h | 2 del ALB y 1 por cada NAT Gateway. | 14,60 |
| **Subtotal guardado en la estimación** | | Total que muestra la calculadora y que contienen el PDF, el CSV y el enlace. | **385,08** |
| **NAT Gateway** | 2 gateways (uno por zona), 730 h, 2,4 GB procesados por gateway | Salida de las tareas privadas hacia los servicios externos y DynamoDB. Cálculo mostrado por la calculadora: 67,89 de horas y 0,22 de datos por gateway. | **136,22** |
| **Total mensual del caso base** | | 385,08 + 136,22 | **521,30** |

Los tres servicios que más pesan son RDS (40 %), el NAT Gateway (26 %) y Fargate (24 %).

## Notas y límites

- **El NAT Gateway no quedó guardado en la estimación.** La calculadora muestra su cálculo, pero el formulario exige además completar los datos de un NAT Gateway regional, que el diseño no usa, y no permite guardar. Por eso el enlace, el PDF y el CSV suman 385,08 y los 136,22 del NAT se agregan a mano a partir del cálculo que la calculadora muestra (capturas de respaldo). El total de 521,30 es esa suma.
- **Horas:** Fargate se cargó con 720 h (30 días), mientras que RDS, ALB, NAT e IPv4 usan 730 h, el mes promedio con el que la calculadora cotiza esas partidas. Se conservaron los importes tal como los muestra la calculadora.
- **Transferencia:** el formulario solo acepta GB enteros; se cargaron 28 GB y 5 GB en lugar de 27,45 GB y 4,5 GB. Es una cota alta.
- **Franquicias:** la calculadora anuncia cupos gratuitos mensuales (por ejemplo, en CloudFront y en transferencia saliente) que pide descontar a mano. No se descontaron, así que el total es una cota superior para los servicios y consumos modelados, sin impuestos ni consumos adicionales.
- **RDS:** la calculadora propuso almacenamiento gp2. Los 7 días de retención de backups no tienen un campo propio: el respaldo adicional quedó en 0 GB.
- **Hipótesis a validar:** el tamaño de las tareas de Fargate y de la instancia de RDS se confirmaría con una prueba de carga a 15 peticiones por segundo, que incluya llamadas a los servicios externos.
- **Impuestos:** no están incluidos. Los precios corresponden a la fecha de la estimación.

## Trade-off: presupuesto 30 % menor

**Escenario.** El presupuesto baja 30 % respecto del caso base: de 521,30 a **364,91 USD por mes**, es decir, hay que ahorrar al menos **156,39 USD**. Como los tres servicios más caros son RDS, el NAT Gateway y Fargate, se midieron en la calculadora cuatro variantes, cada una **por separado y partiendo del caso base** (los ahorros no están acumulados):

| Variante | Qué cambia | Ahorro mensual | Total mensual | Reducción |
|---|---|---:|---:|---:|
| A. RDS más chico | `db.t4g.small` (2 GiB) en lugar de `db.t4g.medium` (4 GiB), siempre Multi-AZ | 100,74 | 420,56 | 19,3 % |
| B. Un solo NAT Gateway | 1 gateway con todo el tráfico (4,8 GB) y 3 IPv4 públicas en lugar de 4 | 71,53 | 449,77 | 13,7 % |
| C. Fargate más chico | Tareas de 0,5 vCPU y 1 GB, con las mismas horas | 62,34 | 458,96 | 12,0 % |
| D. Región | Todo en US East (N. Virginia), con los mismos parámetros | 243,65 | 277,65 | 46,7 % |

Ninguna variante sola de A, B o C llega a la meta. La variante D sí, pero es otra clase de decisión (ver más abajo).

**Combinación elegida: A + C**, con un total de **358,22 USD por mes** (521,30 − 100,74 − 62,34), una reducción de **31,3 %**. Los ahorros se suman porque las dos partidas son independientes; el total es esa suma aritmética y no una estimación única medida en la calculadora.

- **Qué se mantiene:** el diagrama completo. Siguen las dos zonas de disponibilidad, RDS Multi-AZ, un NAT Gateway por zona y el ALB multi-zona, por lo que se conserva la topología de alta disponibilidad. Que una sola zona pueda absorber el pico con tareas más chicas no está demostrado: depende de la prueba de carga.
- **Qué se recorta:** capacidad. La base pasa de 4 a 2 GiB de memoria y cada tarea del backend de 1 vCPU y 2 GB a 0,5 vCPU y 1 GB.
- **Qué se acepta:** menos margen ante picos. Hay menos memoria para caché y conexiones en la base, y cada tarea soporta menos concurrencia. Es un riesgo de rendimiento y, ante saturación o pérdida de una zona, también de disponibilidad. Se controla con una prueba de carga a 15 peticiones por segundo (con llamadas a los servicios externos) antes de adoptar los tamaños. Si no alcanzan, habría que sumar tareas o volver a un tamaño mayor, y el ahorro final dependería de cuánto se necesite; también depende de la prueba de carga que una sola zona pueda absorber el pico con tareas más chicas.

**Alternativas descartadas**

- **B (un solo NAT Gateway)** es el recorte que más cambia el diseño: si cae la zona del NAT, las tareas de la otra zona pierden la salida hacia los servicios externos y también hacia DynamoDB, que en este diseño va por el NAT. Además, el tráfico de la zona sin NAT cruzaría de zona y se factura; ese cargo no se cotizó, así que el ahorro de 71,53 USD está levemente sobrestimado. Ahorra 71,53 USD, pero resigna la alta disponibilidad de la salida. Un endpoint de VPC para DynamoDB reduciría la dependencia del NAT, pero no es parte de este diagrama.
- **A + B** (349,03 USD, −33,0 %, subtotal antes del cargo de cruce entre zonas que no se cotizó) llega a la meta, pero a costa de esa disponibilidad.
- **D (región)** ahorra más que todas, pero no es un recorte de capacidad sino un cambio de ubicación: los usuarios se suponen en Argentina y la API pasaría a responder desde Norteamérica, con más latencia. Es un trade-off de latencia contra costo, y CloudFront y las IPv4 públicas no cambian de precio, según las capturas de la variante. Queda medido como referencia.

Las capturas de cada variante están en [`costos/variantes/`](costos/variantes/). En la variante D, el resumen conserva el título «Caso base São Paulo» porque la estimación se duplicó; el cambio de región se ve en las capturas individuales `D-0.jpg` a `D-7.jpg`. Los importes de NAT de las variantes B y D se calcularon con lo que muestra la calculadora, que tampoco permite guardarlos.

## Respaldo

- [Estimación en la calculadora de AWS](https://calculator.aws/#/estimate?id=20655f208a0e078173c7c39496f932a5f89066d5) (el enlace vence al año).
- [PDF](costos/AWS.pdf) y [CSV](costos/AWS.csv) exportados de la calculadora.
- Capturas en [`costos/`](costos/): [NAT](costos/nat.jpg), [cálculo del NAT que no se pudo guardar](costos/nat-error.jpg), [DynamoDB](costos/dynamo.jpg), [ALB](costos/alb.jpg) y [resumen](costos/resumen.jpg).
