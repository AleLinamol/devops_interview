#!/usr/bin/env bash
# Uso: bash prueba-3/scripts/deploy.sh <staging|production> <imagen:tag>
# Levanta (o actualiza) el ambiente con la imagen indicada, sin reconstruirla,
# y verifica por HTTP que se sirve exactamente el index.html del repo.
set -euo pipefail

ENV_NAME="${1:?Falta el ambiente (staging|production)}"
IMAGE_REF="${2:?Falta la imagen con tag}"
cd "$(dirname "$0")/.."

[ -f "env/${ENV_NAME}.env" ] || { echo "Ambiente desconocido: ${ENV_NAME}" >&2; exit 1; }
export IMAGE_REF
PROJECT="prueba3-${ENV_NAME}"
PORT="$(grep '^HOST_PORT=' "env/${ENV_NAME}.env" | cut -d= -f2)"
BODY="$(mktemp)"

docker compose -p "$PROJECT" --env-file "env/${ENV_NAME}.env" up -d --pull always --no-build --wait --wait-timeout 60

# La imagen que corre debe ser la pedida.
CID="$(docker compose -p "$PROJECT" --env-file "env/${ENV_NAME}.env" ps -q web)"
RUNNING="$(docker inspect --format '{{.Config.Image}}' "$CID")"
[ "$RUNNING" = "$IMAGE_REF" ] || { echo "Corre ${RUNNING}, se esperaba ${IMAGE_REF}" >&2; exit 1; }

# HTTP 200 (con reintentos acotados) y contenido igual al del repo.
code=000
for _ in $(seq 1 10); do
  code="$(curl -s -o "$BODY" -w '%{http_code}' "http://127.0.0.1:${PORT}/" || true)"
  [ "$code" = "200" ] && break
  sleep 2
done
[ "$code" = "200" ] || { echo "HTTP ${code} en el puerto ${PORT}" >&2; exit 1; }
diff -q "$BODY" index.html >/dev/null || { echo "El contenido servido no coincide con index.html" >&2; exit 1; }

echo "OK ${ENV_NAME}: ${IMAGE_REF} en http://127.0.0.1:${PORT}/ (contenedor ${CID:0:12})"
