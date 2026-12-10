# Uso de IA en la Prueba 2

## Diagnóstico (etapas 1 a 4)

- **Decisión de alcance:** la autora priorizó Dockerfiles, Compose y README. Kubernetes local con kind queda para después de la entrega base. La autora implementará y verificará los cambios. Codex revisará los archivos en bloque cuando se lo pida.
- **Quién propuso qué:** Claude inspeccionó el repo y propuso el diagnóstico. La autora lo revisó, lo adoptó y compartió sus hallazgos. Codex contrastó el diagnóstico con el código y la documentación oficial, sin ejecutar la aplicación.
- **Hallazgos:** el script de arranque tiene CRLF, contiene un `flush` activo y ejecuta `runserver` antes de `exec`. Django y PostgreSQL reciben configuraciones distintas. React hace la petición desde el navegador con una URL fija. El fixture trae un usuario con contraseña hasheada y no establece privilegios de superusuario.
- **Alternativas:** ruta relativa con proxy o URL de API fijada durante el build. Codex recomendó la primera para reutilizar la imagen y servir la API bajo el mismo origen. La elección de implementación queda a cargo de la autora. Se descartó conservar el `flush` en el arranque habitual por su efecto sobre los datos.

### Decisiones de la autora

La autora tomó estas decisiones a partir de las recomendaciones de Claude que revisó y adoptó. Codex verificó su coherencia con la consigna y el diagnóstico. La prueba de conexión queda para la implementación.

- **Fixture:** cargar el usuario de demostración una sola vez, en un paso aparte del arranque, para probar el login. Documentar que en la nube se debe cambiar o quitar la cuenta de demostración.
- **Puerto de PostgreSQL:** mantener el puerto 5432 interno porque los servicios se comunican por nombre en la red de Compose. Habilitarlo temporalmente si hace falta acceder desde Windows.
- **Imagen de PostgreSQL:** usar un tag explícito de una rama soportada (por ejemplo, `16-alpine`), descartando `latest` para evitar saltos de versión mayor. Verificar el soporte oficial y la conexión con Django.
- **Frontend:** usar `/api/` con proxy en Nginx para compartir origen y mantener la configuración actual de CORS. Se descartó fijar la URL de la API durante el build.
- **Backend:** usar Gunicorn como servidor de producción. Quitar `flush` y `makemigrations` del arranque para conservar datos y aplicar migraciones existentes. Usar LF y `*.sh text eol=lf` en `.gitattributes` para que los scripts funcionen en Linux.
- **Configuración:** obtener `SECRET_KEY`, `DEBUG` y `ALLOWED_HOSTS` del entorno, con valores seguros ante omisiones. Entregar `.env.example` como referencia y excluir el `.env` real vía `.gitignore` para evitar publicar secretos.
- **Cambios al original:** mantenerlos al mínimo, agruparlos en un commit aparte y explicarlos en «Cambios al código original» en el README, con un motivo por cambio, para facilitar la revisión.

## Implementación (hito: Compose)

- **Quién hizo qué:** la autora le pidió a Claude que implementara los cambios y los archivos nuevos, con las decisiones de arriba ya tomadas por ella, y que le consultara lo pendiente. Esto reemplaza lo anotado en el diagnóstico sobre quién implementaba. La autora revisa el resultado y es quien lo adopta.
- **Consultas resueltas por la autora:** usuario de demostración cargado automáticamente solo si todavía no hay usuarios y solo si `LOAD_DEMO_DATA=1`; frontend publicado en el puerto 8080.
- **Cambios al código original:** `entrypoint.sh` (LF, sin `flush` ni `makemigrations`, `migrate`, usuario de demostración condicional y `exec "$@"`), `settings.py` (`SECRET_KEY` obligatoria del entorno, `DEBUG` en 0 por defecto, `DJANGO_ALLOWED_HOSTS` restringido por defecto), `constant.js` (`API_SERVER` pasa a `/api/`) y `requirements.txt` (se agrega `gunicorn`).
- **Archivos nuevos:** `.gitattributes`, `prueba-2/docker-compose.yml`, `prueba-2/.env.example`, `backend/Dockerfile`, `backend/.dockerignore`, `frontend/Dockerfile`, `frontend/.dockerignore` y `frontend/nginx.conf`. El `.gitignore` de la raíz ahora excluye `.env`.
- **Pruebas hechas por Claude (sin Docker, que no estaba disponible en su entorno):** backend con Python 3.10, entrypoint y gunicorn contra SQLite (migra, carga el usuario una vez, registro y login, rechazo de hosts no permitidos con 400, el usuario sobrevive al reinicio, falla explícita sin `SECRET_KEY`); `npm ci` y `npm run build` con Node 22 (el bundle usa `/api/`); `docker compose config` con y sin `.env`; `psycopg2==2.9.0` compila en Python 3.10 con `gcc` y `libpq-dev` (esta prueba se hizo en un entorno que ya tenía las cabeceras de C, y la imagen slim no las trae: ver la corrección siguiente); nginx con sintaxis válida, la ruta `/api/` llega completa al backend con `Host: localhost` y el fallback de la SPA responde `index.html`.
- **Pendiente de la autora:** probar `docker compose up --build` con Docker Desktop (build real de las imágenes, PostgreSQL 16 y la persistencia tras `docker compose down` sin `-v`) y revisar el resultado.
- **Riesgos a documentar en el README:** Django 4.0.1 y Python 3.10 ya no tienen soporte oficial; la app original lo exige y actualizarlos excede la prueba. La imagen del backend conserva `gcc` (una compilación en dos etapas la reduciría).
- **Corrección tras el primer build real:** `pip install` falló al compilar `psycopg2` con `limits.h: No such file or directory`. La imagen `python:3.10-slim` no trae las cabeceras de C y, con `--no-install-recommends`, `libc6-dev` no se instala sola. Claude lo había pasado por alto porque su entorno de prueba ya la tenía. Se agregó `libc6-dev` al `apt-get install` del Dockerfile del backend. La falla la detectó la autora al ejecutar el build y es un ejemplo de por qué la validación sin Docker no reemplaza al build real.
- **Limpieza del original (mencionar en el README final):** se eliminaron `backend/docker-compose.yml` y `backend/.env.postgres`. El primero solo levantaba la base y publicaba el puerto 5432; el segundo guardaba credenciales de ejemplo en un archivo versionado. Quedaron reemplazados por `prueba-2/docker-compose.yml` y `prueba-2/.env.example` (el `.env` real queda fuera del repositorio). Evita tener dos Compose y dos archivos de variables que confundan a quien evalúe. Los originales siguen disponibles en el repositorio de Craftech y en el historial de Git. Decisión de la autora, ejecutada por Claude con su autorización.
