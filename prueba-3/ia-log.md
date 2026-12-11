# Registro de IA — Prueba 3

## Hito 1 — Requisitos y decisiones de base

- La autora definió que el adicional es obligatorio para su nivel y que ella implementa. Codex revisó la página 4 de la consigna y propuso GitHub Actions + GHCR + Docker Compose en una VM Linux remota para demostrar un despliegue persistente.
- La autora eligió inicialmente kind y luego corrigió la decisión. Para la Prueba 3 eligió GitHub Actions + GHCR + Docker Compose en un runner estándar alojado por GitHub, sin contratar infraestructura. Staging y production serán dos proyectos Compose independientes con contenedores y puertos distintos. La verificación será por HTTP y el rollback redesplegará el tag anterior desde GHCR sin reconstruir la imagen. El mismo archivo de Compose servirá para replicar el entorno localmente.
- La autora descartó la VM remota por el costo, el runner propio en su PC por el riesgo de ejecutar jobs de un repositorio público y kind por exceder el alcance de la Prueba 3. Reservó kind para el extra de la Prueba 2. Codex también presentó GitLab CI y Docker Hub como alternativas. No se informaron aportes de Claude para este hito.
- Codex recomendó un único archivo Compose parametrizado y declarar en el README que los servicios se verifican durante el job. Para demostrar un reemplazo o un rollback, la versión previa se debe recuperar de GHCR y levantar dentro del mismo job.
- La autora aprobó el hito 1 y confirmó un docker-compose.yml parametrizado, un archivo de variables y un nombre de proyecto por ambiente, y puertos en 127.0.0.1 (8081 para staging y 8082 para production). El README declarará que el servicio es efímero y que las imágenes versionadas quedan en GHCR, con nombre en minúsculas y un paso manual inicial para hacer público el paquete.
- Idea propuesta por la autora para evaluar en el hito 3: implementar el rollback como un workflow de ejecución manual que reciba el tag de imagen como parámetro y redespliegue esa versión sin reconstruirla. La implementación queda pendiente de evaluación.

## Hito 2 — Imagen y pipeline base

- La autora pidió a Claude escribir prueba-3/index.html, prueba-3/Dockerfile y .github/workflows/prueba-3-build.yml para avanzar más rápido. Claude redactó la página de bienvenida, el Dockerfile con nginx:1.28-alpine y el workflow de build y publicación en GHCR.
- Codex revisó los tres archivos y guió el diseño del paso de despliegue con Compose y verificación HTTP.

- La autora pidió a Claude aplicar la revisión del bloque 1 y redactar el bloque 2. Claude fijó las acciones por SHA, ajustó los comentarios y escribió Compose, los archivos de variables, el script de deploy y la actualización simulada de staging.
- Codex revisó el renderizado de Compose, la espera de salud, el paso de variables, la comprobación de recreación y la reutilización del deploy para production y rollback.

## Hito 3 — Release, aprobación y rollback

- La autora pidió a Claude actualizar deploy.sh y la verificación de staging, y escribir los workflows de release y rollback. Claude implementó la promoción sin rebuild, el control de ancestría y la validación de los inputs del rollback. La autora configuró el Environment production con su usuario como revisor y sin bloquear la autoaprobación.
- La autora informó que verificó en Docker Desktop y Git Bash el build local, el arranque y la limpieza de Compose, el healthcheck con wget, docker cp y las verificaciones del script. También informó que bash -n y el parseo YAML pasaron y que los archivos usan LF.
- Quedaron pendientes las pruebas en GitHub: filtros, credenciales y publicación en GHCR, promoción, aprobación y rollback. Codex revisó los archivos y guió la preparación del primer run remoto y del README.
