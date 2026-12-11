#!/usr/bin/env bash
# Uso: bash prueba-3/scripts/deploy.sh <staging|production> <imagen:tag>
# Levanta (o actualiza) el ambiente con la imagen indicada, sin reconstruirla,
# y verifica que corre ESA imagen y que HTTP sirve el index.html que ella contiene.
# El contenido esperado sale de la propia imagen, asi sirve igual para staging,
# production y rollback (una version vieja puede tener otra pagina que el checkout).
set -euo pipefail

ENV_NAME="${1:?Falta el ambiente (staging|production)}"
IMAGE_REF="${2:?Falta la imagen con tag}"
cd "$(dirname "$0")/.."

[ -f "env/${ENV_NAME}.env" ] || { echo "Ambiente desconocido: ${ENV_NAME}" >&2; exit 1; }
export IMAGE_REF
PROJECT="prueba3-${ENV_NAME}"
PORT="$(grep '^HOST_PORT=' "env/${ENV_NAME}.env" | cut -d= -f2)"
BODY="$(mktemp)"
EXPECTED="$(mktemp)"
compose() { docker compose -p "$PROJECT" --env-file "env/${ENV_NAME}.env" "$@"; }

compose up -d --pull always --no-build --wait --wait-timeout 60

CID="$(compose ps -q web)"
[ -n "$CID" ] || { echo "No hay contenedor del servicio web" >&2; exit 1; }

# 1) Corre la referencia pedida y exactamente la imagen descargada (por ID).
RUNNING_REF="$(docker inspect --format '{{.Config.Image}}' "$CID")"
[ "$RUNNING_REF" = "$IMAGE_REF" ] || { echo "Corre ${RUNNING_REF}, se esperaba ${IMAGE_REF}" >&2; exit 1; }
WANTED_ID="$(docker image inspect --format '{{.Id}}' "$IMAGE_REF")"
RUNNING_ID="$(docker inspect --format '{{.Image}}' "$CID")"
[ "$RUNNING_ID" = "$WANTED_ID" ] || { echo "El contenedor no usa la imagen descargada" >&2; exit 1; }

# 2) HTTP 200 con tiempo maximo por intento y reintentos acotados.
ok=0
for _ in $(seq 1 10); do
  code="$(curl -sS --max-time 5 -o "$BODY" -w '%{http_code}' "http://127.0.0.1:${PORT}/")" && [ "$code" = "200" ] && { ok=1; break; }
  sleep 2
done
[ "$ok" = "1" ] || { echo "Sin respuesta HTTP 200 en el puerto ${PORT}" >&2; exit 1; }

# 3) El cuerpo servido es el index.html de la imagen.
docker cp "${CID}:/usr/share/nginx/html/index.html" "$EXPECTED"
cmp -s "$BODY" "$EXPECTED" || { echo "El contenido servido no coincide con el de la imagen" >&2; exit 1; }

echo "OK ${ENV_NAME}: ${IMAGE_REF} en http://127.0.0.1:${PORT}/ (contenedor ${CID:0:12})"
