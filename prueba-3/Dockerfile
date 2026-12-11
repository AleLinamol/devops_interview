# Imagen de nginx con la pagina por defecto (index.html versionado en el repo).
# "1.28-alpine" fija la serie de nginx, pero el tag puede apuntar a otra imagen
# con el tiempo; para builds identicos habria que fijar el digest (ver README).
FROM nginx:1.28-alpine

# nginx sirve /usr/share/nginx/html; reemplazamos su index.html por el nuestro.
COPY index.html /usr/share/nginx/html/index.html

EXPOSE 80
