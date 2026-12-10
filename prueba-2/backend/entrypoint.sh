#!/bin/sh
set -e

# La espera a la base la resuelve docker compose (healthcheck + depends_on).
echo "Aplicando migraciones..."
python manage.py migrate --noinput

# Usuario de demostración: solo si se pide y solo si todavía no hay usuarios.
if [ "${LOAD_DEMO_DATA:-0}" = "1" ]; then
    if python manage.py shell -c "import sys; from django.contrib.auth import get_user_model; sys.exit(0 if get_user_model().objects.exists() else 1)"; then
        echo "Ya hay usuarios: no se carga el usuario de demostración."
    else
        echo "Cargando usuario de demostración..."
        python manage.py loaddata initial_data.json
    fi
fi

# Lo que defina el CMD del Dockerfile (gunicorn).
exec "$@"
