# =============================================================================
# Stage 1: Build assets and install dependencies
# =============================================================================
FROM ghcr.io/nighthtr/laravel-octane-swoole:8.4-builder AS builder

# Install PHP dependencies
COPY composer.json composer.lock ./
RUN composer install --no-dev --no-scripts --no-interaction --prefer-dist

# Copy application source
COPY . .

# Run composer scripts (post-autoload-dump, etc.)
RUN composer run-script post-autoload-dump

# Build frontend assets
RUN npm ci && npm run build

# =============================================================================
# Stage 2: Production runtime
# =============================================================================
FROM ghcr.io/nighthtr/laravel-octane-swoole:8.4

# Copy application code
COPY --chown=laravel:laravel . /app

# Copy vendor from builder
COPY --chown=laravel:laravel --from=builder /app/vendor /app/vendor

# Copy built frontend assets from builder
COPY --chown=laravel:laravel --from=builder /app/public/build /app/public/build

# (Optional) Copy custom entrypoint hooks
# COPY --chown=laravel:laravel docker/hooks/pre-init/ /docker-entrypoint.d/pre-init/
# COPY --chown=laravel:laravel docker/hooks/post-init/ /docker-entrypoint.d/post-init/
