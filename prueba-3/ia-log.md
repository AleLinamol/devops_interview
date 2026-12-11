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

### Evidencia — Primera ejecución real (hito 3)

#### Cambios e integración

- A pedido de la autora, Claude actualizó `prueba-3-release.yml` a partir de los hallazgos de Codex. Según la autora, el job `validar` es de solo lectura y comprueba la ancestría con `main`, una ejecución exitosa de staging para el SHA mediante la API de GitHub y la disponibilidad de la imagen en GHCR, conservando el error original. El job `production` usa el Environment y concentra los permisos de escritura. La promoción imprime los digests. Esta ruta todavía está pendiente de ejecución.
- La autora mantuvo la aprobación manual a su cargo, sin revisión independiente, y decidió que el rollback siga admitiendo cualquier tag de formato válido.
- La autora abrió e integró el PR #3 (`prueba-3-cicd` → `main`, 9 commits, 10 archivos) con **Create a merge commit**, sin squash. Configuró el Environment `production` con su usuario en **Required reviewers** y **Prevent self-review** desactivado.

#### Probado en local

- En Docker Desktop para Windows, Compose arrancó staging con `IMAGE_REF=nginx-prueba3:local` en `127.0.0.1:8081`. La respuesta de `curl.exe` mostró la página de nginx y `docker compose down` eliminó el contenedor y la red.
- En Git Bash, `bash prueba-3/scripts/deploy.sh staging nginx:1.28-alpine` descargó la imagen, llegó a `Healthy`, copió 615 bytes con `docker cp` e imprimió `OK staging` para `http://127.0.0.1:8081/`. El `down` posterior eliminó el contenedor y la red. Según la autora, usó Git Bash porque en PowerShell `bash` apunta a WSL y no tiene una distribución instalada.

#### Probado en GitHub

- El push de la integración del PR #3 disparó el run #1 de **Prueba 3 - build, publicación y deploy a staging** en `main`, commit `cd58d4a`. El resumen muestra **Success** y 37 s de duración total. Es el caso positivo del filtro de rutas.
- La referencia publicada y desplegada fue `ghcr.io/alelinamol/nginx-prueba3:sha-cd58d4a`, en minúsculas y etiquetada por SHA, sin usar `latest` en el despliegue observado. El log muestra `Container prueba3-staging-web-1 Recreated`, `Healthy`, `OK staging: ghcr.io/alelinamol/nginx-prueba3:sha-cd58d4a en http://127.0.0.1:8081/ (contenedor f297c0d125ab)` y `Actualizado: b681663fc43d -> f297c0d125ab`.

#### Capturas

Carpeta propuesta: `prueba-3/evidencia/`. Los nombres son sugeridos y corresponden a las capturas adjuntas en el orden indicado.

| Captura | Nombre propuesto | Qué demuestra y qué queda fuera |
| --- | --- | --- |
| 1 | `01-production-environment.png` | Environment actualizado, revisor requerido, autoaprobación permitida y selector de refs en `No restriction`. Para demostrar la aprobación, capturar un run en espera y su revisión. |
| 2 | `02-local-compose-http-down.png` | Arranque con imagen local, cuerpo HTML en el puerto 8081 y limpieza. El comando mostrado no imprime el código HTTP ni prueba una descarga desde GHCR. |
| 3 | `03-pr-opcion-merge-commit.png` | Opción **Create a merge commit** seleccionada antes de integrar. La captura por sí sola no acredita que se completó. El título del run en 7 y 8 respalda la integración informada; si se quiere demostrar directamente el método, capturar la vista del PR fusionado y el commit de merge con sus dos padres. |
| 4 | `04-pr-commits-y-archivos.png` | Lista de 9 commits y contador de 10 archivos modificados. La cabecera con número y ramas del PR queda fuera del recorte. |
| 5 | `05-local-deploy-git-bash.png` | Pull de `nginx:1.28-alpine`, estado saludable, copia de 615 bytes, resultado `OK staging` y limpieza. El error de WSL corresponde al relato de la autora. |
| 6 | `06-staging-log-recreacion.png` | Pull de la referencia GHCR, recreación, estado saludable, resultado del script y dos IDs distintos. El pull ocurre dentro del job y no prueba acceso anónimo. |
| 7 | `07-staging-run-01-resumen.png` | Run #1, push en `main`, SHA `cd58d4a`, estado exitoso, duración total de 37 s y build completado. El resumen no muestra el paso de push desplegado. |
| 8 | `08-actions-listado-workflows.png` | Actions lista los tres workflows y un run verde de staging. La presencia de release y rollback en el menú no acredita que se hayan ejecutado. |

#### Cierre de evidencia — Hito 3 completo

Las pruebas locales quedan registradas arriba. En GitHub quedaron ejercitadas las tres rutas: staging, release y rollback. El inventario anterior (01–08) conserva sus nombres. Las capturas nuevas se identifican abajo por su orden en el último envío.

- **GHCR.** El paquete `ghcr.io/alelinamol/nginx-prueba3` figura como público. Tras `docker logout ghcr.io`, el pull de `sha-cd58d4a` terminó correctamente con digest `sha256:044f6a96...`. **Latest** es un distintivo de la interfaz junto a esa versión. El tag visible y descargado es `sha-cd58d4a`. Según la autora, el pipeline nunca publica el tag Docker `latest`.
- **Environment.** La captura 01 del envío anterior muestra la configuración guardada: revisora requerida AleLinamol, autoaprobación permitida, bypass administrativo desactivado y ramas/tags con `No restriction`.
- **Release 1.0.0.** El run #1 del tag `prueba3-v1.0.0` sobre `cd58d4a` muestra `validar` exitoso en 13 s y `production` en espera. La autora informa que aprobó con «Aprobado: primer release prueba3-v1.0.0». El log de promoción muestra el mismo digest `sha256:044f6a96...` en origen y release. El deploy muestra contenedor saludable y `OK production` con `prueba3-v1.0.0` en `http://127.0.0.1:8082/`.
- **Segunda versión.** El run #2 de staging, disparado por la integración del PR #4, terminó en Success sobre `40387c7`. La autora informa que el HTML agregó «Versión 1.1.0» y que el release separado `prueba3-v1.1.0` terminó en `OK production`. El log adjunto de esa imagen corresponde al arranque inicial dentro del rollback.
- **Rollback.** El run manual #1 se lanzó desde `main` con `tag=prueba3-v1.0.0` y `current_tag=prueba3-v1.1.0`. Las capturas muestran espera y aprobación con «Aprobado: rollback a prueba3-v1.0.0». En el mismo job se verificó primero `prueba3-v1.1.0` (contenedor `32e973ee5245`) y después la recreación y verificación de `prueba3-v1.0.0` (contenedor `4f3907c9f6c6`), usando imágenes publicadas.

| Captura nueva | Nombre propuesto en evidencia/ | Qué demuestra |
| --- | --- | --- |
| 1 | 09-ghcr-paquete-publico.png | Paquete público y referencia de descarga con tag por SHA. |
| 2 | 10-ghcr-pull-anonimo.png | Logout y descarga exitosa, con digest. |
| 3 | 18-release-run-en-cola.png | Release #1 en cola por tag y staging #1 verde sobre el mismo commit. |
| 4 | 12-release-validacion-y-espera.png | Validación verde y production esperando revisión. |
| 5 | 14-release-promocion-y-deploy.png | Parte de promoción: los digests de origen y release coinciden. |
| 6 | 19-release-v1-0-0-deploy.png | Parte de deploy: pull, Healthy y OK production en 8082. |
| 7 | 15-staging-segunda-version.png | PR #4 y run #2 verde sobre 40387c7. El HTML queda fuera del recorte. |
| 8 | 16-rollback-inputs.png | Formulario manual en main con ambos tags. |
| 9 | 20-rollback-espera.png | Run manual #1 esperando revisión de production. |
| 10 | 21-rollback-aprobacion.png | Aprobación efectiva con el comentario y despliegue en curso. |
| 11 | 22-rollback-version-inicial.png | Versión 1.1.0 levantada y verificada como estado inicial de la demo. |
| 12 | 17-rollback-run-y-deploy.png | Contenedor recreado y verificación de la versión 1.0.0 restaurada. |

#### Capturas no incluidas

Las tres rutas remotas quedaron probadas. Las siguientes capturas se omiten del inventario:

- Diff del PR #4: no incluido. `15-staging-segunda-version.png` cubre la ejecución exitosa del PR. La línea «Versión 1.1.0» se puede verificar en `prueba-3/index.html`; el recorte de Actions no muestra el diff.
- Caso negativo del filtro de rutas: no incluido. `07-staging-run-01-resumen.png` y `15-staging-segunda-version.png` cubren los casos positivos. No se documenta una prueba de un push excluido.
- Log del deploy separado de la versión 1.1.0: no incluido. `22-rollback-version-inicial.png` cubre el arranque y la verificación de esa imagen dentro del rollback. El release separado se registra según el relato de la autora.
- Aprobación del primer release: no incluida. `12-release-validacion-y-espera.png` y `19-release-v1-0-0-deploy.png` cubren la espera y el deploy posterior. El comentario de aprobación se registra según el relato de la autora. `21-rollback-aprobacion.png` muestra la aprobación efectiva del rollback.


#### Límites para el README

- Los servicios y sus puertos locales existen durante el job. GHCR conserva las imágenes publicadas.
- La autora pudo iniciar y aprobar el despliegue. El Environment tiene el bypass administrativo desactivado y permite refs sin restricción propia de ramas o tags.
- El rollback demuestra el cambio de versión dentro de un mismo job. `current_tag` prepara el estado inicial en un runner nuevo.
- Compose despliega por tag. Los digests observados sirven como evidencia de esa promoción y las referencias de deploy quedan sujetas a que se mueva el tag.
- Los tags de staging usan siete caracteres del SHA, con posibilidad de colisión. Una nueva ejecución del mismo commit reutiliza su tag.
