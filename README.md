# Prueba técnica DevOps · Craftech

Entrega de la prueba técnica de DevOps (nivel **Semi Senior**). Todo vive en este único repositorio, con una rama por prueba que se integra a `main` mediante pull request.

| Prueba | Contenido | Dónde |
|---|---|---|
| 1 | Diagrama de red en AWS, descripción y estimación de costos mensuales | [`prueba-1/`](prueba-1/descripcion.md) · [costos](prueba-1/costos.md) |
| 2 | Dockerización de Django + React con Docker Compose, despliegue en AWS y Kubernetes local con kind | [`prueba-2/`](#prueba-2--dockerización-de-django--react) |
| 3 | Dockerfile de nginx y pipeline de CI/CD (staging, production y rollback) | [`prueba-3/`](#prueba-3--cicd-con-nginx) |

## Uso de IA

Trabajé con agentes de IA como **guía**, no como reemplazo: me explican conceptos, me hacen preguntas, revisan mi trabajo y, cuando se lo pido de forma explícita, implementan. Cada prueba tiene su registro de decisiones y de quién propuso, revisó o decidió cada cosa:

- Prueba 1: [`prueba-1/ia-log.md`](prueba-1/ia-log.md)
  - En la estimación de costos, un agente de ChatGPT cargó los datos en la calculadora oficial de AWS; yo revisé los importes contra el PDF y el CSV exportados.
- Prueba 2: [`prueba-2/ia-log.md`](prueba-2/ia-log.md) y la sección [Uso de IA en la Prueba 2](#uso-de-ia-en-la-prueba-2)
- Prueba 3: [`prueba-3/ia-log.md`](prueba-3/ia-log.md) y la sección [Uso de IA en la Prueba 3](#uso-de-ia-en-la-prueba-3)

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
3. Editá `.env` y cambiá como mínimo `POSTGRES_PASSWORD` y `SECRET_KEY`. Si querés generar una clave larga y aleatoria (opcional: sirve cualquier valor largo):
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
docker compose config             # valida el compose y muestra la configuración final (con los valores del .env, secretos incluidos: no lo pegues en lugares públicos)
```

**Qué comprobé:** el build de las dos imágenes, el registro y el inicio de sesión desde el navegador, y que, después de `docker compose down` y `docker compose up`, el usuario registrado sigue existiendo (se verificó en una ventana privada, porque el frontend guarda la sesión en el navegador).

**Problemas frecuentes**

- *`Copiá .env.example como .env`*: falta el archivo `.env` en `prueba-2/`.
- *Los scripts `.sh` fallan en Linux (`bad interpreter`)*: tienen saltos de línea de Windows (CRLF). El repositorio incluye un `.gitattributes` que fuerza LF para `*.sh`, los Dockerfiles, `*.conf` y `*.yml`.
- *Puerto 8080 ocupado*: cambiá el puerto publicado del servicio `frontend` en `docker-compose.yml`.
- *Error 502 al abrir la página justo después de levantar*: el backend todavía está iniciando; esperá a que el log muestre `Listening at` y recargá.
- *Error 502 después de recrear solo el backend* (por ejemplo, `docker compose up -d --build backend`): nginx conserva la dirección anterior del backend. Reiniciá el frontend con `docker compose restart frontend`.

## Decisiones de diseño

| Decisión | Motivo |
|---|---|
| **Tres contenedores** (`db`, `backend`, `frontend`) | Cada uno tiene una responsabilidad y se puede escalar o reemplazar por separado. |
| **El navegador habla con un solo origen** (nginx): `/` sirve React y `/api/` se reenvía al backend | Evita CORS, no obliga a recompilar la imagen del frontend según el entorno y es el mismo patrón que usaría un Ingress. La URL de la API en React pasó de `http://localhost:8000/api/` (que apuntaba a la PC del usuario) a la ruta relativa `/api/`. |
| **La base y el backend no publican puertos**; solo el frontend (8080), y únicamente en `127.0.0.1` | Reduce la superficie expuesta: PostgreSQL y Django solo son accesibles dentro de la red de Compose, y la aplicación solo desde tu máquina, no desde la red local. |
| **`healthcheck` en la base y `depends_on: service_healthy`** | El backend no arranca hasta que PostgreSQL responde (la prueba se hace por red, con `-h 127.0.0.1`). Reemplaza el bucle con `nc` del script original, que no tenía límite de tiempo. |
| **gunicorn en lugar de `runserver`** | `runserver` es el servidor de desarrollo de Django y no está pensado para producción. |
| **El contenedor del backend corre como usuario sin privilegios** | Buena práctica: un fallo en la aplicación no da acceso de root dentro del contenedor. |
| **Frontend en dos etapas**: se construye con Node y se sirve con nginx | La imagen final no lleva Node ni `node_modules`: es más chica y expone menos. |
| **Dependencias antes del código en cada Dockerfile** | Aprovecha la caché de capas: si solo cambia el código, no se reinstalan las dependencias. |
| **Tags fijos** (`python:3.10-slim`, `node:22-alpine`, `nginx:1.28-alpine`, `postgres:16-alpine`) | Versiones acotadas: `latest` podría cambiar de versión mayor sin aviso. Un tag fijo sigue recibiendo actualizaciones menores de su rama; la repetibilidad exacta exigiría fijar el digest de la imagen. PostgreSQL 12 (el del compose original) ya no tiene soporte. |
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

> **Alcance:** esta guía describe cómo desplegar las mismas imágenes en AWS. **No la ejecuté en una cuenta real**: es el procedimiento diseñado y justificado, que se valida al desplegar. Sigue el mismo esquema que la arquitectura de la [Prueba 1](prueba-1/descripcion.md) (VPC con dos zonas, ALB público, tareas en subredes privadas y RDS Multi-AZ); la región elegida acá es São Paulo (`sa-east-1`).

### Qué servicios y por qué

| Pieza | Servicio | Motivo |
|---|---|---|
| Imágenes | **Amazon ECR** | Registro privado integrado con ECS e IAM. |
| Backend y frontend | **Amazon ECS con Fargate** | Contenedores sin administrar servidores; escala por servicio. Es la misma opción que elegí en la Prueba 1. |
| Base de datos | **Amazon RDS for PostgreSQL** (Multi-AZ) | Base administrada con respaldos y conmutación; no se guarda estado en contenedores. |
| Entrada | **Application Load Balancer** (HTTPS con un certificado de **ACM**) | Un único punto de entrada hacia el servicio del frontend, repartido entre zonas. |
| Secretos | **AWS Secrets Manager** | `SECRET_KEY` y la clave de la base se inyectan al contenedor; no van en la imagen ni en el repositorio. |
| Logs | **CloudWatch Logs** (driver `awslogs`) | Ya se escribe a la salida estándar, que es lo que recoge. |

**Alternativas descartadas:** *EC2 con Docker Compose* (hay que administrar y parchear servidores y no hay conmutación automática); *EKS* (Kubernetes completo es excesivo para tres contenedores); *Elastic Beanstalk / App Runner* (menos control sobre la red entre servicios y no coinciden con el diseño de la Prueba 1).

### Cómo se conectan las piezas

El ALB envía todo el tráfico al servicio **frontend** (nginx), igual que en Compose. nginx reenvía `/api/` al servicio **backend**, que se publica dentro del clúster con el nombre `backend` mediante **ECS Service Connect**: el backend se declara como *servidor* (puerto nombrado `http`, alias `backend` en el puerto 8000) y el frontend se une al mismo espacio de nombres como *cliente*. Así `nginx.conf` no cambia. El backend se conecta a RDS por un endpoint privado. `nginx.conf` no redefine `X-Forwarded-Proto`, de modo que el valor que pone el ALB llega intacto.

Grupos de seguridad (cada uno acepta solo lo imprescindible): ALB ← internet (443, y 80 solo para redirigir a 443); frontend ← ALB (80); backend ← frontend (8000); RDS ← backend (5432). Los servicios y la base viven en subredes privadas.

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
2. **Red:** VPC con dos zonas, subredes públicas (ALB y NAT) y privadas (servicios y base), y los grupos de seguridad descritos arriba. Las tareas en subredes privadas necesitan llegar a ECR, Secrets Manager y CloudWatch Logs: con un **NAT Gateway por zona** (como en la Prueba 1) o con **VPC endpoints** (ECR `api` y `dkr`, S3 de tipo gateway, Secrets Manager y CloudWatch Logs).
3. **Base de datos:** instancia RDS PostgreSQL 16 Multi-AZ en las subredes privadas, con la base `core` y su usuario maestro. Desde un punto dentro de la VPC (un bastión, un CloudShell asociado a la VPC o una tarea temporal con `psql`, porque RDS no es público), creá un rol propio de la aplicación en lugar de usar el maestro:
   ```
   CREATE ROLE app LOGIN PASSWORD '<clave>';
   GRANT CONNECT ON DATABASE core TO app;
   GRANT USAGE, CREATE ON SCHEMA public TO app;   -- conectado a la base core
   ```
   En PostgreSQL 15 o superior un rol común ya no puede crear tablas en el esquema `public` sin ese permiso explícito. Este paso no lo validé contra una instancia real de RDS.
4. **Secretos, logs y permisos:** en Secrets Manager, `SECRET_KEY` (valor largo y aleatorio) y la clave del rol `app`. Dos grupos de logs de CloudWatch (por ejemplo `/ecs/craftech-backend` y `/ecs/craftech-frontend`). El **rol de ejecución de las tareas** debe poder descargar de ECR, escribir en esos grupos y leer solo esos dos secretos (`secretsmanager:GetSecretValue`).
5. **ECS:** crear el clúster con un espacio de nombres de Service Connect (por ejemplo `craftech.local`). Definir dos tareas Fargate, ambas con el driver de logs `awslogs`:
   - **backend** (por ejemplo 0,5 vCPU y 1 GB): puerto 8000 con nombre `http`. Variables: `SQL_ENGINE=django.db.backends.postgresql`, `SQL_DATABASE=core`, `SQL_USER=app`, `SQL_HOST` (endpoint de RDS), `SQL_PORT=5432`, `DEBUG=0`, `LOAD_DEMO_DATA=0` y `DJANGO_ALLOWED_HOSTS` con el dominio público. `SECRET_KEY` y `SQL_PASSWORD` se toman de Secrets Manager.
   - **frontend** (por ejemplo 0,25 vCPU y 0,5 GB): puerto 80, sin variables.
6. **Servicios:**
   - **backend:** Service Connect como servidor (puerto `http`, alias `backend`, puerto 8000), sin balanceador, en subredes privadas. **La primera vez, con una sola tarea**: el `entrypoint.sh` ejecuta `migrate` al arrancar y, con una sola tarea, no hay migraciones simultáneas. Cuando esté sano, se escala.
   - **frontend:** Service Connect como cliente del mismo espacio de nombres, asociado al target group del ALB, con al menos dos tareas repartidas en las dos zonas.
7. **ALB:** público, en las subredes públicas, con un target group de tipo **`ip`** (necesario en Fargate), protocolo HTTP, puerto 80, y health check en `/` (nginx devuelve `index.html`). Listener 443 con un certificado de ACM emitido para el dominio público, que reenvía a ese target group, y listener 80 que redirige a 443. El dominio (Route 53 u otro DNS) apunta al ALB.
8. **`DJANGO_ALLOWED_HOSTS`:** debe ser el dominio público con el que entra el usuario (el mismo del certificado, por ejemplo `app.ejemplo.com`). El ALB conserva el encabezado `Host` y nginx lo reenvía a Django tal cual.
9. **Verificar:** abrir el dominio, registrar un usuario e iniciar sesión; revisar los logs en CloudWatch.

### Limitaciones conocidas del despliegue

- **Migraciones y réplicas:** `entrypoint.sh` migra al arrancar, y un override de comando de ECS no lo evita (el entrypoint corre igual). Con varias réplicas desde el inicio, dos tareas podrían migrar a la vez. La evolución natural es agregar una variable (por ejemplo `RUN_MIGRATIONS`) al entrypoint para desactivar la migración, y correr `python manage.py migrate` como una tarea única (`aws ecs run-task`) antes de cada despliegue. No se implementó.
- **Usuario de demostración:** debe quedar desactivado (`LOAD_DEMO_DATA=0`). La comprobación de "ya hay usuarios" y la carga del fixture son pasos separados, así que tampoco son seguras con varias réplicas simultáneas.
- **No se validó en una cuenta real:** el arranque conjunto de las tareas, Service Connect, la conexión a RDS y el flujo HTTPS en `sa-east-1` están diseñados contra la documentación oficial, pero no ejecutados.
- **Variante con S3 y CloudFront:** el frontend es estático, así que podría servirse desde S3 con CloudFront, con el navegador llamando al dominio público de la API (el ALB del backend). Es la arquitectura de la Prueba 1 y sería la evolución natural; se mantuvo el contenedor de nginx porque es lo que pide la consigna de esta prueba.

## Despliegue en Kubernetes local (kind)

Además de Docker Compose, la aplicación se despliega en un clúster local con **kind**, con manifiestos propios (sin Helm) en [`prueba-2/k8s/`](prueba-2/k8s/). Recorrido de una petición: `localhost:8080` → NodePort del nodo → **Traefik** → **Ingress** → Service `frontend` → nginx → (`/api/`) Service `backend` → Django → Service `db` → PostgreSQL.

### Requisitos

Docker Desktop en ejecución, [`kind`](https://kind.sigs.k8s.io/) y `kubectl`. Antes de empezar, comprobá que `kind version` y `kubectl version --client` respondan. Los comandos son de PowerShell y se ejecutan **desde la raíz del repositorio**. El puerto 8080 de tu máquina tiene que estar libre (si tenés Compose levantado, `docker compose -f prueba-2/docker-compose.yml down` desde la raíz; si un `kubectl port-forward` anterior usa ese puerto, detenelo).

### Levantar el clúster desde cero

```powershell
# 1. Clúster con el puerto 8080 de tu máquina conectado al nodo
kind create cluster --name craftech --config prueba-2/k8s/kind-config.yaml
kubectl config current-context        # debe decir: kind-craftech

# 2. Imágenes locales con tag explícito, cargadas en el nodo (sin registry)
docker build -t craftech-backend:1.0.0 prueba-2/backend
docker build -t craftech-frontend:1.0.0 prueba-2/frontend
kind load docker-image craftech-backend:1.0.0 --name craftech
kind load docker-image craftech-frontend:1.0.0 --name craftech

# 3. Namespace y configuración
kubectl apply -f prueba-2/k8s/00-namespace.yaml
kubectl apply -f prueba-2/k8s/01-configmap.yaml

# 4. Secret con valores ingresados en tu máquina (no se guardan en ningún archivo)
$pgPass = Read-Host "Clave de PostgreSQL"
$djKey  = Read-Host "SECRET_KEY de Django (un valor largo y aleatorio)"
kubectl create secret generic app-secret -n craftech --from-literal=POSTGRES_PASSWORD="$pgPass" --from-literal=SECRET_KEY="$djKey"

# 5. PostgreSQL, y esperar a que esté listo
kubectl apply -f prueba-2/k8s/03-db.yaml
kubectl rollout status statefulset/db -n craftech --timeout=180s

# 6. Backend y frontend
kubectl apply -f prueba-2/k8s/04-backend.yaml
kubectl apply -f prueba-2/k8s/05-frontend.yaml
kubectl rollout status deployment/backend -n craftech --timeout=180s
kubectl rollout status deployment/frontend -n craftech --timeout=180s

# 7. Controlador de Ingress y regla de entrada
kubectl apply -f prueba-2/k8s/06-traefik.yaml
kubectl rollout status deployment/traefik -n traefik --timeout=180s
kubectl apply -f prueba-2/k8s/07-ingress.yaml
```

Los archivos se aplican **uno por uno** y no con `kubectl apply -f prueba-2/k8s/`: esa carpeta incluye `02-secret.example.yaml`, una plantilla que crearía el Secret con valores de ejemplo, y `kind-config.yaml`, que no es un recurso de Kubernetes.

### Verificar

```powershell
kubectl get pods -A
kubectl get pvc,svc,ingress -n craftech
```

Abrí **http://localhost:8080**, registrate con cualquier correo con formato válido e iniciá sesión: el login pasa por Traefik, nginx, Django y PostgreSQL. Para detener o reiniciar todo, ver la sección siguiente.

### Detener y volver a empezar

```powershell
# Antes de levantar Kubernetes, si Compose está usando el puerto 8080:
docker compose -f prueba-2/docker-compose.yml down

# Para borrar el clúster y empezar de cero (borra también la base de datos):
kind delete cluster --name craftech
```

Las dos formas de ejecución usan el puerto 8080, así que no pueden estar activas a la vez. Compose guarda sus datos en un volumen propio y el clúster en el suyo: borrar uno no afecta al otro.

### Por qué esta estructura

| Recurso | Qué resuelve |
|---|---|
| **Namespace** `craftech` | Agrupa los recursos de la aplicación y acota sus nombres: permite usar `db`, `backend` y `frontend` como DNS interno y borrar todo junto. No aísla el tráfico de red (eso requeriría una NetworkPolicy). |
| **ConfigMap** `app-config` | Configuración no sensible (usuario y nombre de la base, host, `DEBUG`, hosts permitidos). Una sola fuente para PostgreSQL y Django. |
| **Secret** `app-secret` | `POSTGRES_PASSWORD` y `SECRET_KEY`. La clave de la base es una sola; Django la lee como `SQL_PASSWORD`. Se crea por comando para que no haya valores en el repositorio. |
| **StatefulSet + PVC** (PostgreSQL) | Identidad estable (`db-0`) y almacenamiento propio: si se reemplaza el Pod, vuelve a usar el mismo volumen. Se eligió en lugar de un Deployment por ese motivo. |
| **Services `db-headless` y `db`** | El headless gobierna la identidad del StatefulSet; `db` (ClusterIP) es el nombre que usa Django. |
| **Deployment + Service `backend`** | Una réplica con estrategia `Recreate`, porque el entrypoint migra al arrancar y no deben solaparse dos Pods. Puerto 8000, el que usa nginx. |
| **Deployment + Service `frontend`** | Sin estado: dos réplicas con `RollingUpdate`. nginx sirve React y reenvía `/api/` a `http://backend:8000`, así que el navegador usa un solo origen. |
| **Traefik** (Namespace, ServiceAccount, ClusterRole y binding, IngressClass, Deployment, Service NodePort) | Controlador que aplica las reglas de Ingress. Se escribió con manifiestos propios porque la consigna no pide Helm. Sus permisos son de lectura sobre Ingress, IngressClasses, Services, EndpointSlices, Secrets, ConfigMaps y Nodes (más amplios de lo que necesita esta aplicación; en un ambiente real se recortarían), con un permiso acotado para actualizar el estado del Ingress. |
| **Ingress** `app` | Envía `/` al Service `frontend`. No define `host`: alcanza con `localhost` y evita tocar el archivo `hosts` y la configuración de Django. |

### Variables de entorno y secretos en un ambiente real

- **ConfigMap:** solo valores no sensibles, versionados con el código y distintos por ambiente.
- **Secrets:** un gestor externo (AWS Secrets Manager, por ejemplo) sincronizado al clúster con un operador o con un driver CSI configurado para crear el objeto `Secret` (si solo se montara como archivo, la aplicación tendría que leerlo de ahí), en lugar de crearlos a mano. Los Secrets de Kubernetes están codificados en base64, no cifrados: por defecto se guardan sin cifrar en etcd, así que en un clúster real se activa el **cifrado en reposo** y se limita con **RBAC** quién puede leerlos.
- **Rotación:** Django recibe la clave como variable de entorno, que no se actualiza en un Pod que ya corre. Se rota la credencial en el gestor y en el rol de PostgreSQL, se actualiza el Secret y se reinicia el Deployment (`kubectl rollout restart`). Con un solo rol en la base, cambiar su contraseña antes de reiniciar Django puede causar una interrupción breve; un esquema con dos credenciales válidas a la vez la evitaría.

### Comportamiento y límites

- **El backend se reinició hasta 3 veces cuando se aplicó todo junto:** el entrypoint ejecuta `migrate`, y si PostgreSQL todavía no acepta conexiones falla y termina. Kubernetes reinicia el contenedor y, cuando la base responde, pasa a `Running`. La `startupProbe` solo da margen para que abra el puerto: no evita esa salida. La secuencia de arriba espera a PostgreSQL antes de crear el backend, así que normalmente no se reinicia. Un `initContainer` que espere a la base incorporaría esa espera al Pod, pero tampoco garantiza que `migrate` nunca falle.
- **Las sondas TCP solo comprueban que Gunicorn abrió el puerto 8000.** La validación completa es el registro y el login desde el navegador.
- **`imagePullPolicy: IfNotPresent`** usa la imagen local solo si está cargada en el nodo (`kind load docker-image`). Si falta, Kubernetes intenta descargarla de un registry y puede fallar.
- **`maxUnavailable: 0` del frontend** limita la indisponibilidad planificada del frontend durante una actualización, sin garantizar capacidad ante fallos de Pods. Tampoco mantiene disponible la API cuando el backend se reemplaza con `Recreate`: hay una interrupción breve.
- **Alcance:** clúster local de un nodo, una réplica de PostgreSQL y una del backend, acceso solo desde `127.0.0.1:8080`, Secrets sin cifrado en reposo. Reemplazar `db-0` conserva los datos (se probó); borrar el clúster los elimina.
- **Evidencia:** capturas en [`prueba-2/evidencia/`](prueba-2/evidencia/) (`k8s-01` a `k8s-05`).

## Riesgos y límites de esta entrega

- **Versiones sin soporte:** la aplicación original usa Django 4.0.1, que solo admite hasta Python 3.10, y ambos están fuera de soporte. Actualizarlos excede esta prueba, pero es el primer riesgo de seguridad a atender.
- **Imagen del backend:** conserva el compilador (`gcc`) que se usa para compilar `psycopg2`. Una construcción en dos etapas, o usar `psycopg2-binary`, la haría más chica.
- **Privilegios de la base:** en Compose, Django usa el mismo rol con el que la imagen de PostgreSQL crea la base (`POSTGRES_USER`, que es superusuario). Que la base no publique puertos reduce la exposición, pero ese rol tiene todos los privilegios. En AWS se usaría un rol de aplicación aparte, como se describe arriba.
- **Valores de ejemplo:** `.env.example` tiene valores de ejemplo que Compose acepta (solo exige que no estén vacíos). La guía indica cambiarlos, pero nada los impide.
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

---

# Prueba 3 · CI/CD con nginx

Una imagen de nginx con su `index.html` por defecto, construida y desplegada por **GitHub Actions**, publicada en **GitHub Container Registry (GHCR)** y desplegada con **Docker Compose** dentro del runner de GitHub. Incluye staging y production independientes, tags por commit y por versión (nunca solo `latest`) y rollback.

```
prueba-3/
├── index.html             # la página por defecto de nginx; un cambio acá dispara el pipeline
├── Dockerfile             # nginx 1.28-alpine + el index.html
├── docker-compose.yml     # un servicio; sirve para los dos ambientes
├── env/
│   ├── staging.env        # HOST_PORT=8081
│   └── production.env     # HOST_PORT=8082
├── scripts/deploy.sh      # despliega una imagen y la verifica (lo usan los tres workflows)
├── evidencia/             # capturas de las ejecuciones reales
└── ia-log.md              # registro de decisiones y uso de IA
.github/workflows/
├── prueba-3-build.yml     # staging
├── prueba-3-release.yml   # production
└── prueba-3-rollback.yml  # rollback manual
```

## Cómo funciona el pipeline

| Recorrido | Se dispara con | Qué hace |
|---|---|---|
| **Staging** (`prueba-3-build.yml`) | Push a `main` que cambia `prueba-3/index.html` (los demás cambios no lo disparan) | Construye la imagen, la publica en GHCR como `sha-<7 primeros caracteres del commit>` y la despliega en staging. Para demostrar una *actualización*, antes levanta una versión base (`nginx:1.28-alpine`) y comprueba que el contenedor se recrea. |
| **Production** (`prueba-3-release.yml`) | Un tag `prueba3-v*` (por ejemplo, al crear un Release `prueba3-v1.0.0`) | `validar`: el commit del tag está en `main`, staging terminó bien para ese commit y la imagen existe. Después espera **mi aprobación** (Environment `production`), **promueve** la imagen de staging agregándole el tag de versión (sin reconstruirla) y la despliega en production. |
| **Rollback** (`prueba-3-rollback.yml`) | Ejecución manual, con `tag` (versión a restaurar) y `current_tag` (opcional, la versión que se revierte) | Pide aprobación y redespliega una imagen **ya publicada**, sin construir nada. |

**Cómo se verifica cada deploy** (`deploy.sh`): corre la imagen pedida (por referencia y por ID), el puerto responde `200` con tiempo máximo por intento y el cuerpo servido es exactamente el `index.html` **que trae esa imagen** (por eso sirve también para versiones anteriores).

**Versionado:** cada build de staging se etiqueta con un identificador derivado del commit (`sha-cd58d4a`; el commit es la unidad de versionado, como sugiere la consigna, así que un reintento del mismo commit reutiliza el tag y publica el mismo código) y cada release suma un tag de versión (`prueba3-v1.0.0`) **sobre la misma imagen** (mismo digest). Ningún ambiente usa `latest`, y el pipeline nunca publica ese tag.

**Ambientes independientes:** staging y production son dos proyectos de Compose (`prueba3-staging` y `prueba3-production`), con contenedor, red y puerto propios (`8081` y `8082`, solo en `127.0.0.1`).

## Replicar el entorno

### Local, con las imágenes publicadas

**Requisitos:** Docker con Compose v2. Las imágenes son públicas, no hace falta iniciar sesión. Desde la carpeta `prueba-3/`, con production en la versión 1.0.0 y staging en la 1.1.0:

```bash
# bash / Git Bash
IMAGE_REF=ghcr.io/alelinamol/nginx-prueba3:prueba3-v1.0.0 docker compose -p prueba3-production --env-file env/production.env up -d --pull always
IMAGE_REF=ghcr.io/alelinamol/nginx-prueba3:prueba3-v1.1.0 docker compose -p prueba3-staging --env-file env/staging.env up -d --pull always
```

```powershell
# PowerShell
$env:IMAGE_REF="ghcr.io/alelinamol/nginx-prueba3:prueba3-v1.0.0"
docker compose -p prueba3-production --env-file env/production.env up -d --pull always
$env:IMAGE_REF="ghcr.io/alelinamol/nginx-prueba3:prueba3-v1.1.0"
docker compose -p prueba3-staging --env-file env/staging.env up -d --pull always
```

**Comprobar cuál versión sirve cada puerto:** `http://127.0.0.1:8081` (staging) muestra la línea «Versión 1.1.0» y `http://127.0.0.1:8082` (production) no.

**Limpiar** (hay que definir `IMAGE_REF`, aunque sea con cualquier valor, porque Compose lo exige al leer el archivo):

```bash
IMAGE_REF=x docker compose -p prueba3-staging --env-file env/staging.env down
IMAGE_REF=x docker compose -p prueba3-production --env-file env/production.env down
```

### En GitHub (un fork o este repositorio)

1. **Environment `production`:** Settings → Environments → New environment → `production`, con *Required reviewers* (en mi caso, mi propio usuario; el bypass de administradores está desactivado).
2. **Permisos:** no hay secretos que cargar; el pipeline usa el `GITHUB_TOKEN` de cada ejecución.
3. **Paquete público:** después de la primera publicación, Packages → `nginx-prueba3` → Package settings → Change visibility → Public (para poder descargar sin credenciales).
4. **Staging:** cambiar `prueba-3/index.html` y hacer push a `main`.
5. **Release:** crear un Release con un tag `prueba3-vX.Y.Z` sobre un commit de `main` que ya haya pasado por staging, y aprobar el despliegue en Actions.
6. **Rollback:** Actions → «Prueba 3 - rollback de production» → Run workflow en `main`, con `tag=prueba3-v1.0.0` y `current_tag=prueba3-v1.1.0`.

## Decisiones

| Decisión | Por qué | Alternativas descartadas |
|---|---|---|
| **GitHub Actions** | El código ya está en GitHub, no hay que integrar otro servicio y los runners son gratuitos en repositorios públicos. | GitLab CI, CircleCI: obligan a conectar otra plataforma. |
| **GHCR** | Se publica con el `GITHUB_TOKEN` de la ejecución, sin credenciales aparte ni límites de descarga como los de Docker Hub. | Docker Hub. |
| **Docker Compose en el runner** | No tengo infraestructura propia ni quiero pagar una VM. Compose es una de las plataformas sugeridas y alcanza para dos ambientes con puertos distintos. | VM remota con SSH (mantenimiento); runner propio en mi PC (riesgoso en un repositorio público); kind/Kubernetes (excede el alcance de esta prueba). |
| **Promover la imagen de staging al release** | Se despliega en production exactamente lo que se probó en staging. | Reconstruir desde el tag (podría producir una imagen distinta). |
| **Rollback como workflow manual con el tag como parámetro** | Vuelve a una versión ya publicada sin reconstruir; el input se valida y se pasa por variable de entorno. | Revertir el commit y esperar un build nuevo (más lento y cambia la imagen). |
| **Acciones fijadas por SHA y permisos mínimos por job** | Referencias inmutables y menor superficie si una acción se compromete. | Etiquetas de versión mutables (`@v4`). |

## Límites (qué demuestra y qué no)

- **El servicio es efímero:** los contenedores existen mientras dura el job. Lo que persiste son las imágenes versionadas en GHCR. Para un servicio persistente habría que cambiar solo el paso de deploy para apuntar a un servidor propio.
- **El rollback demuestra el cambio de versión dentro del mismo job:** `current_tag` levanta primero la versión que se revierte (solo para la demostración) y después la reemplaza por la elegida. No actúa sobre un servicio que haya quedado corriendo.
- **La aprobación es manual y propia:** la hago yo, que también inicio el despliegue (*Prevent self-review* está desactivado porque soy la única persona del repositorio). No es una revisión independiente.
- **El Environment no restringe ramas ni tags:** el pipeline sí valida que el tag apunte a un commit de `main` con staging verde, pero la restricción del Environment se podría agregar.
- **Los tags son referencias, no digests:** Compose despliega por tag, así que depende de lo que GHCR resuelva en ese momento. Los digests iguales prueban que la promoción conservó la imagen en las ejecuciones demostradas, pero el pipeline no vincula el digest verificado por staging con el release: si se reintentara el build de un commit, el tag corto podría apuntar a una imagen nueva y el release promovería esa. Para garantizarlo habría que pasar el digest de staging al release.
- **Tag de staging de 7 caracteres:** puede colisionar en teoría, y un reintento del mismo commit reutiliza el tag.
- **El release exige una ejecución verde de staging para el mismo commit:** un commit de `main` que no cambió `index.html` no tiene imagen y no se puede promocionar (el release falla con un mensaje claro).
- **Versiones del Dockerfile:** `nginx:1.28-alpine` fija la serie, no el contenido exacto de la imagen.

## Evidencia

Pruebas **locales** (Docker Desktop): build de la imagen, Compose en `127.0.0.1:8081` y `deploy.sh` en Git Bash. Pruebas **en GitHub** (todas con el resultado esperado):

| Qué | Resultado |
|---|---|
| Staging `#1` (merge del PR #3, commit `cd58d4a`) | Verde en 37 s; imagen `sha-cd58d4a`; contenedor recreado (`b681663fc43d` → `f297c0d125ab`). |
| Descarga sin credenciales | `docker pull ghcr.io/alelinamol/nginx-prueba3:sha-cd58d4a` → digest `sha256:044f6a968095b5efa2be1fe4dd1da19dfedeae5ad9365cd2d0aac64e5a2843d4`. |
| Release `prueba3-v1.0.0` | `validar` verde; `production` esperó mi aprobación; el digest de `sha-cd58d4a` y el de `prueba3-v1.0.0` son idénticos (promoción sin reconstruir); deploy verificado en el puerto 8082. |
| Segunda versión (PR #4) | Staging `#2` verde sobre `40387c7`; release `prueba3-v1.1.0` desplegado y verificado. |
| Rollback manual | Con aprobación; levantó `prueba3-v1.1.0`, la reemplazó por `prueba3-v1.0.0` (contenedor recreado) y verificó el resultado. |

Las ejecuciones están en la pestaña [Actions](https://github.com/AleLinamol/devops_interview/actions) y las capturas en [`prueba-3/evidencia/`](prueba-3/evidencia/).

## Uso de IA en la Prueba 3

**Herramientas:** *Codex* como agente guía (preguntas, explicaciones y revisiones estáticas con documentación oficial; no implementó) y *Claude* para pulir los prompts, revisar y, a pedido mío, escribir los archivos. No usé servidores MCP en esta prueba.

**Conceptos aplicados:** disparadores de GitHub Actions (filtros de rutas y de tags), permisos del `GITHUB_TOKEN`, GHCR (nombres en minúsculas y visibilidad), tags de versión y digests, Environments con aprobación, promoción de imágenes sin reconstruir, Compose con variables y proyectos separados, verificación de despliegues y rollback, y seguridad en workflows (acciones fijadas por SHA, inyección por inputs).

| Qué | Quién lo hizo | Cómo lo revisé y decidí |
|---|---|---|
| Requisitos y alternativas de plataforma | Codex las planteó; Claude las ordenó | Primero elegí kind; me di cuenta de que excedía la consigna y lo cambié por Compose en el runner. |
| `index.html`, `Dockerfile`, Compose, `deploy.sh` y los tres workflows | Claude, a pedido mío y con mis decisiones | Probé en Docker Desktop y Git Bash; después las ejecuciones reales en GitHub. |
| Revisiones | Codex, en cuatro rondas | Aceptamos las correcciones útiles: verificar el contenido contra la propia imagen (si no, el rollback habría fallado), exigir staging verde antes del release, no ocultar errores de `imagetools` y validar antes de pedir la aprobación. |
| Environment `production`, visibilidad del paquete, releases y aprobaciones | Yo | Desactivé el bypass de administradores para que la aprobación sea efectiva. |
| Pruebas en GitHub y capturas | Yo | Están en `prueba-3/evidencia/`. |

El detalle, con alternativas descartadas y la evidencia, está en [`prueba-3/ia-log.md`](prueba-3/ia-log.md).
