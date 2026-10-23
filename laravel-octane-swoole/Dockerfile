# =============================================================================
# Stage 0: swoole — PHP + Swoole, собранные на официальном php:8.4.27
# =============================================================================
# phpswoole/swoole:6.1-php8.4-alpine ещё на PHP 8.4.15 (CVE-2026-109618 / CVE-2026-109619),
# поэтому повторяем его рецепт сами. pecl.php.net недоступен: расширения берём из тегов GitHub.
ARG PHP_VERSION=8.4.27
ARG PHP_ALPINE_VERSION=3.23

FROM php:${PHP_VERSION}-cli-alpine${PHP_ALPINE_VERSION} AS swoole

ARG SWOOLE_VERSION=6.1.4
ARG PHPREDIS_VERSION=6.3.0

RUN set -ex \
    && apk add --no-cache libstdc++ libpq libssh2 libucontext unixodbc liblzf zstd-libs brotli-libs \
    && apk add --no-cache --virtual .build-deps $PHPIZE_DEPS curl-dev linux-headers brotli-dev postgresql-dev \
        openssl-dev pcre-dev pcre2-dev sqlite-dev zlib-dev libssh2-dev libucontext-dev unixodbc-dev \
        liblzf-dev zstd-dev \
    && docker-php-ext-install pdo_mysql sockets \
    && docker-php-source extract \
    && mkdir -p /usr/src/php/ext/redis /usr/src/php/ext/swoole \
    && curl -fsSL https://codeload.github.com/phpredis/phpredis/tar.gz/refs/tags/${PHPREDIS_VERSION} | tar xz --strip=1 -C /usr/src/php/ext/redis \
    && docker-php-ext-configure redis --enable-redis-lzf --with-liblzf=/usr --enable-redis-zstd --with-libzstd=/usr \
    && docker-php-ext-install -j "$(nproc)" redis \
    && curl -fsSL https://github.com/swoole/swoole-src/archive/v${SWOOLE_VERSION}.tar.gz | tar xz --strip=1 -C /usr/src/php/ext/swoole \
    && export LDFLAGS="${LDFLAGS} -lucontext" \
    && docker-php-ext-configure swoole \
        --enable-brotli \
        --enable-mysqlnd \
        --enable-sockets \
        --enable-swoole-curl \
        --enable-swoole-pgsql \
        --enable-swoole-sqlite \
        --enable-zstd \
    && docker-php-ext-install -j "$(nproc)" swoole \
    && docker-php-source delete \
    && apk del .build-deps \
    && php -r 'exit(extension_loaded("swoole") && extension_loaded("redis") ? 0 : 1);'

# =============================================================================
# Stage 1: builder — frontend build & composer install environment
# =============================================================================
FROM swoole AS builder

# Install Node.js and npm
RUN apk add --no-cache nodejs npm

# Install Composer from official image
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

# Install build dependencies needed for composer packages
RUN apk add --no-cache \
    postgresql-dev \
    libzip-dev \
    icu-dev \
    libxml2-dev \
    oniguruma-dev \
    && docker-php-ext-install \
    pdo_pgsql \
    pgsql \
    zip \
    intl \
    bcmath \
    pcntl

WORKDIR /app

# =============================================================================
# Stage 2: runtime — production environment
# =============================================================================
FROM swoole AS runtime

ARG UID=1000
ARG GID=1000

# Install runtime dependencies and PHP extensions
RUN apk add --no-cache \
    # Runtime libraries
    postgresql-libs \
    libzip \
    icu-libs \
    libxml2 \
    oniguruma \
    # Utility
    netcat-openbsd \
    # Build dependencies (will be removed after compilation)
    && apk add --no-cache --virtual .build-deps \
    postgresql-dev \
    libzip-dev \
    icu-dev \
    libxml2-dev \
    oniguruma-dev \
    $PHPIZE_DEPS \
    # Install PHP extensions
    && docker-php-ext-install -j$(nproc) \
    pdo_pgsql \
    pgsql \
    mbstring \
    xml \
    zip \
    bcmath \
    pcntl \
    intl \
    # Install redis extension (skip if already present in base image)
    && if ! php -m | grep -qi redis; then pecl install redis && docker-php-ext-enable redis; fi \
    # Cleanup build dependencies
    && apk del .build-deps \
    && rm -rf /tmp/pear /var/cache/apk/*

# Copy PHP configs and entrypoint
COPY rootfs/ /

# Make entrypoint executable
RUN chmod +x /usr/local/bin/entrypoint.sh

# Create laravel user
RUN addgroup -g ${GID} laravel \
    && adduser -u ${UID} -G laravel -s /bin/sh -D laravel

# Create application directory and hook directories
RUN mkdir -p /app \
    /docker-entrypoint.d/pre-init \
    /docker-entrypoint.d/post-init

WORKDIR /app

# Create storage structure and set ownership
RUN mkdir -p \
    storage/app/public \
    storage/framework/cache/data \
    storage/framework/sessions \
    storage/framework/testing \
    storage/framework/views \
    storage/logs \
    bootstrap/cache \
    && chown -R laravel:laravel /app /docker-entrypoint.d

USER laravel

EXPOSE 8000

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]

CMD ["php", "artisan", "octane:start", "--server=swoole", "--host=0.0.0.0", "--port=8000", "--workers=auto", "--max-requests=500"]
