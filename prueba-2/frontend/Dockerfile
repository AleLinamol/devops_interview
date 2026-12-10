# Etapa 1: construir la aplicación de React.
FROM node:22-alpine AS build

WORKDIR /app

# Primero las dependencias (capa reutilizable). npm ci instala exactamente lo del lockfile.
COPY package.json package-lock.json ./
RUN npm ci

COPY . .
RUN npm run build

# Etapa 2: servir solo el resultado con nginx (la imagen final no lleva Node).
FROM nginx:1.28-alpine

COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/build /usr/share/nginx/html

EXPOSE 80
