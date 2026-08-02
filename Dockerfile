# ─────────────────────────────────────────────────────────────────────────
# Stage 1: Build frontend assets (Vite + Tailwind)
# ─────────────────────────────────────────────────────────────────────────
FROM node:20-alpine AS frontend

WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY resources ./resources
COPY vite.config.js ./
RUN npm run build

# ─────────────────────────────────────────────────────────────────────────
# Stage 2: PHP application
# ─────────────────────────────────────────────────────────────────────────
FROM php:8.2-cli-bookworm AS app

WORKDIR /var/www/html

# System packages + PHP extensions required by composer.json
# (ext-gd, ext-intl, ext-zip) plus pdo_mysql for the MySQL database.
RUN apt-get update && apt-get install -y --no-install-recommends \
        libzip-dev \
        libicu-dev \
        libpng-dev \
        libjpeg62-turbo-dev \
        libfreetype6-dev \
        libonig-dev \
        unzip \
        git \
    && docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-install -j"$(nproc)" gd intl zip pdo_mysql bcmath \
    && rm -rf /var/lib/apt/lists/*

# Composer
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

# App source (see .dockerignore for what's excluded — no .env, vendor, node_modules, .git)
COPY . .

# Built frontend assets from stage 1
COPY --from=frontend /app/public/build ./public/build

RUN composer install --no-dev --optimize-autoloader --no-interaction \
    && mkdir -p storage/framework/{cache,sessions,views} storage/logs bootstrap/cache \
    && chmod -R 775 storage bootstrap/cache \
    && chown -R www-data:www-data storage bootstrap/cache

COPY docker/entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

EXPOSE 8080
ENTRYPOINT ["entrypoint.sh"]
