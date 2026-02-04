# =============================================================================
# Stage 1: builder — frontend build & composer install environment
# =============================================================================
FROM phpswoole/swoole:6.1-php8.4-alpine AS builder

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
FROM phpswoole/swoole:6.1-php8.4-alpine AS runtime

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
