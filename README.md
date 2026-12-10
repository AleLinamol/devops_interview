# Prueba técnica DevOps · Craftech

Entrega de la prueba técnica de DevOps (nivel **Semi Senior**: incluye los desafíos adicionales). Todo vive en este único repositorio, con una rama por prueba que se integra a `main` mediante pull request.

| Prueba | Contenido | Dónde |
|---|---|---|
| 1 | Diagrama de red en AWS, descripción y costos | [`prueba-1/`](prueba-1/descripcion.md) |
| 2 | Dockerización de Django + React con Docker Compose, y despliegue en AWS | [`prueba-2/`](#prueba-2--dockerización-de-django--react) |
| 3 | Dockerfile de nginx y pipeline de CI/CD | `prueba-3/` |

## Uso de IA

Trabajé con agentes de IA como **guía**, no como reemplazo: me explican conceptos, me hacen preguntas, revisan mi trabajo y, cuando se lo pido de forma explícita, implementan. Cada prueba tiene su registro de decisiones y de quién propuso, revisó o decidió cada cosa:

- Prueba 1: [`prueba-1/ia-log.md`](prueba-1/ia-log.md)
- Prueba 2: [`prueba-2/ia-log.md`](prueba-2/ia-log.md) y la sección [Uso de IA en la Prueba 2](#uso-de-ia-en-la-prueba-2)

---

# Prueba 2 · Dockerización de Django + React

La aplicación (de Craftech) es un backend Django + Django REST Framework con autenticación por JWT, un frontend React y una base PostgreSQL. Se levanta completa con un solo `docker-compose.yml`.

```
prueba-2/
├── docker-compose.yml     # los tres servicios: db, backend y frontend
├── .env.example           # plantilla de variables (el .env real no se versiona)
├── backend/               # Django + gunicorn
│   ├── Dockerfile
│   ├── entrypoint.sh      # migra la base, carga el usuario de demostración y arranca
│   └── .dockerignore
└── frontend/              # React construido y servido por nginx
    ├── Dockerfile         # dos etapas: build con Node y servido con nginx
    ├── nginx.conf         # sirve la SPA y reenvía /api/ al backend
    └── .dockerignore
```

## Levantar la aplicación en local

**Requisitos:** Docker Desktop (o Docker Engine) con Docker Compose v2. No hace falta instalar Python, Node ni PostgreSQL.

1. Ubicate en la carpeta de la prueba:
   ```
   cd prueba-2
   ```
2. Creá tu archivo de variables a partir de la plantilla:
   ```
   cp .env.example .env
   ```
   (En PowerShell también sirve `Copy-Item .env.example .env`.)
3. Editá `.env` y cambiá como mínimo `POSTGRES_PASSWORD` y `SECRET_KEY`. Para generar una clave larga y aleatoria:
   ```
   python -c "import secrets; print(secrets.token_urlsafe(50))"
   ```
4. Construí y levantá todo:
   ```
   docker compose up --build
   ```
   La primera vez tarda unos minutos (descarga imágenes e instala dependencias). Está listo cuando el backend muestra `Listening at: http://0.0.0.0:8000`.
5. Abrí **http://localhost:8080**, registrate con cualquier correo con formato válido y una clave, e iniciá sesión. Llegás al dashboard de la aplicación.

**Comandos útiles**

```
docker compose logs -f backend    # logs de un servicio (backend, frontend o db)
docker compose down               # detiene y elimina los contenedores; conserva los datos
docker compose down -v            # además borra el volumen de la base (empezar de cero)
docker compose config             # valida el compose y muestra la configuración final
```

**Qué comprobé:** el build de las dos imágenes, el registro y el inicio de sesión desde el navegador, y que, después de `docker compose down` y `docker compose up`, el usuario registrado sigue existiendo (se verificó en una ventana privada, porque el frontend guarda la sesión en el navegador).

**Problemas frecuentes**

- *`Copiá .env.example como .env`*: falta el archivo `.env` en `prueba-2/`.
- *Los scripts `.sh` fallan en Linux (`bad interpreter`)*: tienen saltos de línea de Windows (CRLF). El repositorio incluye un `.gitattributes` que fuerza LF para `*.sh`, los Dockerfiles, `*.conf` y `*.yml`.
- *Puerto 8080 ocupado*: cambiá el puerto publicado del servicio `frontend` en `docker-compose.yml`.

## Decisiones de diseño

| Decisión | Motivo |
|---|---|
| **Tres contenedores** (`db`, `backend`, `frontend`) | Cada uno tiene una responsabilidad y se puede escalar o reemplazar por separado. |
| **El navegador habla con un solo origen** (nginx): `/` sirve React y `/api/` se reenvía al backend | Evita CORS, no obliga a recompilar la imagen del frontend según el entorno y es el mismo patrón que usaría un Ingress. La URL de la API en React pasó de `http://localhost:8000/api/` (que apuntaba a la PC del usuario) a la ruta relativa `/api/`. |
| **La base y el backend no publican puertos**; solo el frontend (8080) | Reduce la superficie expuesta: PostgreSQL y Django solo son accesibles dentro de la red de Compose. |
| **`healthcheck` en la base y `depends_on: service_healthy`** | El backend no arranca hasta que PostgreSQL responde. Reemplaza el bucle con `nc` del script original, que no tenía límite de tiempo. |
| **gunicorn en lugar de `runserver`** | `runserver` es el servidor de desarrollo de Django y no está pensado para producción. |
| **El contenedor del backend corre como usuario sin privilegios** | Buena práctica: un fallo en la aplicación no da acceso de root dentro del contenedor. |
| **Frontend en dos etapas**: se construye con Node y se sirve con nginx | La imagen final no lleva Node ni `node_modules`: es más chica y expone menos. |
| **Dependencias antes del código en cada Dockerfile** | Aprovecha la caché de capas: si solo cambia el código, no se reinstalan las dependencias. |
| **Tags fijos** (`python:3.10-slim`, `node:22-alpine`, `nginx:1.28-alpine`, `postgres:16-alpine`) | Builds repetibles; `latest` podría cambiar de versión mayor sin aviso. PostgreSQL 12 (el del compose original) ya no tiene soporte. |
| **Configuración por variables de entorno desde `.env`**; el real no se sube (`.gitignore`) y se entrega `.env.example` | Los secretos no viven en la imagen ni en el repositorio. Las credenciales de la base se definen una sola vez y las comparten la base y el backend. |
| **Usuario de demostración opcional** (`LOAD_DEMO_DATA=1`): se carga solo si todavía no hay usuarios | Permite probar la aplicación al evaluarla. En un entorno real se pone en `0`. |

## Cambios al código original

Se mantuvieron al mínimo y se hicieron en un commit aparte. Ningún cambio toca la lógica de la aplicación.

| Archivo | Cambio | Motivo |
|---|---|---|
| `backend/entrypoint.sh` | LF en lugar de CRLF; se quitan `flush` y `makemigrations`; `migrate`; usuario de demostración condicional; `exec "$@"` | El `flush` **borraba todos los datos en cada arranque**; `makemigrations core` no corresponde (`core` no es una app instalada y las migraciones ya existen); `runserver` bloqueaba y nunca se alcanzaba `exec "$@"`; con CRLF el script falla en Linux. |
| `backend/core/settings.py` | `SECRET_KEY` obligatoria desde el entorno; `DEBUG` en 0 por defecto; `DJANGO_ALLOWED_HOSTS` restringido por defecto | Los valores por defecto inseguros (clave publicada en el código, depuración encendida, `*` como host) no deben llegar a producción. |
| `backend/requirements.txt` | Se agrega `gunicorn` | Servidor de aplicación para producción. |
| `frontend/src/config/constant.js` | `API_SERVER` pasa a `/api/` | La petición la hace el navegador, para el que `localhost` es su propia máquina. Con la ruta relativa funciona en cualquier entorno. |

**Archivos del original que se eliminaron:** `backend/docker-compose.yml` (solo levantaba la base y publicaba el puerto 5432) y `backend/.env.postgres` (credenciales de ejemplo en un archivo versionado). Quedaron reemplazados por `prueba-2/docker-compose.yml` y `prueba-2/.env.example`, para no tener dos Compose ni dos archivos de variables que confundan. Siguen disponibles en el repositorio de origen y en el historial de Git.

## Despliegue en AWS

> **Alcance:** esta guía describe cómo desplegar las mismas imágenes en AWS. **No la ejecuté en una cuenta real**: es el procedimiento diseñado y justificado, que se valida al desplegar. Es coherente con la arquitectura de la [Prueba 1](prueba-1/descripcion.md) (región São Paulo, `sa-east-1`).

### Qué servicios y por qué

| Pieza | Servicio | Motivo |
|---|---|---|
| Imágenes | **Amazon ECR** | Registro privado integrado con ECS e IAM. |
| Backend y frontend | **Amazon ECS con Fargate** | Contenedores sin administrar servidores; escala por servicio. Es la misma opción que elegí en la Prueba 1. |
| Base de datos | **Amazon RDS for PostgreSQL** (Multi-AZ) | Base administrada con respaldos y conmutación; no se guarda estado en contenedores. |
| Entrada | **Application Load Balancer** (HTTPS con un certificado de **ACM**) | Un único punto de entrada hacia el servicio del frontend, repartido entre zonas. |
| Secretos | **AWS Secrets Manager** | `SECRET_KEY` y la clave de la base se inyectan al contenedor; no van en la imagen ni en el repositorio. |
| Logs | **CloudWatch Logs** (driver `awslogs`) | Ya se escribe a la salida estándar, que es lo que recoge. |

**Alternativas descartadas:** *EC2 con Docker Compose* (hay que administrar y parchear servidores y no hay conmutación automática); *EKS* (Kubernetes completo es excesivo para tres contenedores; el desafío adicional de esta prueba cubre Kubernetes en local); *Elastic Beanstalk / App Runner* (menos control sobre la red entre servicios y no coinciden con el diseño de la Prueba 1).

### Cómo se conectan las piezas

El ALB envía todo el tráfico al servicio **frontend** (nginx), igual que en Compose. nginx reenvía `/api/` al servicio **backend**, que se publica internamente con el nombre `backend` mediante **ECS Service Connect**; así no hay que cambiar `nginx.conf`. El backend se conecta a RDS por un endpoint privado.

Grupos de seguridad (cada uno acepta solo lo imprescindible): ALB ← internet (443); frontend ← ALB (80); backend ← frontend (8000); RDS ← backend (5432). Los servicios y la base viven en subredes privadas.

### Pasos

1. **Publicar las imágenes en ECR** (reemplazar `<cuenta>`):
   ```
   aws ecr create-repository --repository-name craftech/backend  --region sa-east-1
   aws ecr create-repository --repository-name craftech/frontend --region sa-east-1
   aws ecr get-login-password --region sa-east-1 | docker login --username AWS --password-stdin <cuenta>.dkr.ecr.sa-east-1.amazonaws.com
   docker build -t <cuenta>.dkr.ecr.sa-east-1.amazonaws.com/craftech/backend:1.0  ./backend
   docker build -t <cuenta>.dkr.ecr.sa-east-1.amazonaws.com/craftech/frontend:1.0 ./frontend
   docker push <cuenta>.dkr.ecr.sa-east-1.amazonaws.com/craftech/backend:1.0
   docker push <cuenta>.dkr.ecr.sa-east-1.amazonaws.com/craftech/frontend:1.0
   ```
2. **Red:** VPC con dos zonas, subredes públicas (ALB) y privadas (servicios y base), y los grupos de seguridad descritos arriba.
3. **Base de datos:** crear una instancia RDS PostgreSQL 16 Multi-AZ en las subredes privadas, con la base `core` y un usuario propio de la aplicación.
4. **Secretos:** crear en Secrets Manager `SECRET_KEY` (valor largo y aleatorio) y la clave de la base.
5. **ECS:** crear el clúster y un espacio de nombres de Service Connect. Definir dos tareas Fargate:
   - **backend** (por ejemplo 0,5 vCPU y 1 GB), puerto 8000, con estas variables: `SQL_ENGINE=django.db.backends.postgresql`, `SQL_DATABASE`, `SQL_USER`, `SQL_HOST` (endpoint de RDS), `SQL_PORT=5432`, `DEBUG=0`, `LOAD_DEMO_DATA=0`, `DJANGO_ALLOWED_HOSTS` (el dominio del ALB), y `SECRET_KEY` y `SQL_PASSWORD` tomadas de Secrets Manager.
   - **frontend** (por ejemplo 0,25 vCPU y 0,5 GB), puerto 80, sin variables.
6. **Servicios:** crear el servicio `backend` (Service Connect con el alias `backend`, sin balanceador) y el servicio `frontend` (asociado al target group del ALB, con al menos dos tareas repartidas en las dos zonas).
7. **ALB:** listener HTTPS 443 con el certificado de ACM hacia el target group del frontend, y listener 80 que redirige a 443. Apuntar el dominio al ALB.
8. **Verificar:** abrir el dominio, registrar un usuario e iniciar sesión; revisar los logs en CloudWatch.

### Limitaciones conocidas del despliegue

- **Migraciones:** hoy `entrypoint.sh` migra al arrancar. Con varias réplicas del backend, dos tareas podrían migrar a la vez. En un entorno real conviene correr las migraciones como una tarea única (`aws ecs run-task` con el comando `python manage.py migrate`) antes de desplegar, y quitar `migrate` del arranque.
- **Usuario de demostración:** debe quedar desactivado (`LOAD_DEMO_DATA=0`).
- **Variante con S3 y CloudFront:** el frontend es estático, así que podría servirse desde S3 con CloudFront, con `/api/*` hacia el ALB del backend. Es la arquitectura de la Prueba 1 y sería la evolución natural; se mantuvo el contenedor de nginx porque es lo que pide la consigna de esta prueba.

## Riesgos y límites de esta entrega

- **Versiones sin soporte:** la aplicación original usa Django 4.0.1, que solo admite hasta Python 3.10, y ambos están fuera de soporte. Actualizarlos excede esta prueba, pero es el primer riesgo de seguridad a atender.
- **Imagen del backend:** conserva el compilador (`gcc`) que se usa para compilar `psycopg2`. Una construcción en dos etapas, o usar `psycopg2-binary`, la haría más chica.
- **Secretos:** en local viven en el `.env`, que es un archivo en la máquina de quien lo usa; en la nube deben estar en un gestor de secretos (Secrets Manager), no en archivos.

## Uso de IA en la Prueba 2

**Herramientas:** *Codex* como agente guía de esta prueba (prompt de rol propio: guía con preguntas, explica y revisa, y no implementa salvo pedido explícito); *Claude* para pulir los prompts, hacer el diagnóstico del código, revisar mi trabajo y, a pedido mío, implementar los archivos. No usé servidores MCP en esta prueba.

**Conceptos aplicados:** imágenes y capas, caché de build, build en varias etapas, entrypoint y CMD, healthchecks y orden de arranque, variables de entorno y secretos, redes de Compose, proxy inverso con nginx y mismo origen, servidor de aplicación (gunicorn), saltos de línea CRLF/LF, y despliegue en ECS Fargate con RDS.

| Qué | Quién lo hizo | Cómo lo revisé y decidí |
|---|---|---|
| Lectura de la consigna y del código | Codex guió con preguntas; yo leí los archivos | Contrasté los hallazgos con el código. |
| Diagnóstico de problemas de la app original (`flush`, variables que no coinciden, URL fija, CRLF, etc.) | Claude lo hizo leyendo mis archivos; Codex lo verificó contra el código y la documentación oficial | Lo revisé y corregimos dos afirmaciones de Claude que eran exageradas (el usuario del fixture y la versión de Python). |
| Decisiones (usuario de demostración, puertos, versión de PostgreSQL, proxy `/api/`, gunicorn, variables) | Yo, con alternativas planteadas por Claude y Codex | Las elegí y las justifiqué en el [registro](prueba-2/ia-log.md). |
| Implementación de Dockerfiles, nginx, compose y cambios al original | Claude, a pedido mío y con mis decisiones | Probé el build real en mi equipo: apareció un error que Claude no había visto (faltaba `libc6-dev` al compilar `psycopg2`), que se corrigió. |
| Guía de despliegue en AWS | Claude redactó; yo definí que debía ser coherente con la Prueba 1 | Es un procedimiento diseñado, **no ejecutado** en una cuenta real. |

El detalle completo, con las alternativas descartadas y las correcciones, está en [`prueba-2/ia-log.md`](prueba-2/ia-log.md).
