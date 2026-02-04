#!/bin/sh
set -e

# =============================================================================
# Laravel Octane (Swoole) — Universal Entrypoint
# =============================================================================

# ---------------------------------------------------------------------------
# Configuration (overridable via environment variables)
# ---------------------------------------------------------------------------
REQUIRED_ENV_VARS="${REQUIRED_ENV_VARS:-APP_KEY,APP_ENV}"
WAIT_FOR_DB="${WAIT_FOR_DB:-true}"
WAIT_FOR_REDIS="${WAIT_FOR_REDIS:-true}"
WAIT_TIMEOUT="${WAIT_TIMEOUT:-30}"
RUN_MIGRATIONS="${RUN_MIGRATIONS:-false}"
RUN_OPTIMIZE="${RUN_OPTIMIZE:-true}"

# ---------------------------------------------------------------------------
# Logging helpers
# ---------------------------------------------------------------------------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

log_info()  { printf "${BLUE}[INFO]${NC}  %s\n" "$*"; }
log_step()  { printf "${CYAN}[STEP]${NC}  %s\n" "$*"; }
log_ok()    { printf "${GREEN}[ OK ]${NC}  %s\n" "$*"; }
log_warn()  { printf "${YELLOW}[WARN]${NC}  %s\n" "$*"; }
log_error() { printf "${RED}[ERR]${NC}  %s\n" "$*" >&2; }

# ---------------------------------------------------------------------------
# 1. Command detection — if not octane:start, exec immediately
# ---------------------------------------------------------------------------
case "$*" in
    *octane:start*) ;;
    *)
        exec "$@"
        ;;
esac

log_info "=========================================="
log_info " Laravel Octane (Swoole) — Starting..."
log_info "=========================================="

# ---------------------------------------------------------------------------
# 2. Pre-init hooks
# ---------------------------------------------------------------------------
if [ -d /docker-entrypoint.d/pre-init ]; then
    for f in /docker-entrypoint.d/pre-init/*.sh; do
        [ -f "$f" ] || continue
        log_step "Running pre-init hook: $(basename "$f")"
        . "$f"
    done
fi

# ---------------------------------------------------------------------------
# 3. Validate required environment variables
# ---------------------------------------------------------------------------
log_step "Validating environment variables..."
MISSING_VARS=""
OLD_IFS="$IFS"
IFS=','
for var in $REQUIRED_ENV_VARS; do
    var=$(echo "$var" | xargs)  # trim whitespace
    eval val=\$$var
    if [ -z "$val" ]; then
        MISSING_VARS="$MISSING_VARS $var"
    fi
done
IFS="$OLD_IFS"

if [ -n "$MISSING_VARS" ]; then
    log_error "Missing required environment variables:$MISSING_VARS"
    exit 1
fi
log_ok "All required environment variables are set"

# ---------------------------------------------------------------------------
# 4. Ensure storage directory structure
# ---------------------------------------------------------------------------
log_step "Ensuring storage directory structure..."
mkdir -p \
    storage/app/public \
    storage/framework/cache/data \
    storage/framework/sessions \
    storage/framework/testing \
    storage/framework/views \
    storage/logs \
    bootstrap/cache
log_ok "Storage directories ready"

# ---------------------------------------------------------------------------
# 5. Wait for PostgreSQL
# ---------------------------------------------------------------------------
if [ "$WAIT_FOR_DB" = "true" ] && [ -n "$DB_HOST" ]; then
    DB_PORT="${DB_PORT:-5432}"
    log_step "Waiting for PostgreSQL at ${DB_HOST}:${DB_PORT}..."

    elapsed=0
    while [ "$elapsed" -lt "$WAIT_TIMEOUT" ]; do
        if nc -z "$DB_HOST" "$DB_PORT" 2>/dev/null; then
            log_ok "PostgreSQL is available"
            break
        fi
        elapsed=$((elapsed + 1))
        sleep 1
    done

    if [ "$elapsed" -ge "$WAIT_TIMEOUT" ]; then
        log_error "PostgreSQL not available after ${WAIT_TIMEOUT}s — aborting"
        exit 1
    fi
fi

# ---------------------------------------------------------------------------
# 6. Wait for Redis
# ---------------------------------------------------------------------------
if [ "$WAIT_FOR_REDIS" = "true" ] && [ -n "$REDIS_HOST" ]; then
    REDIS_PORT="${REDIS_PORT:-6379}"
    log_step "Waiting for Redis at ${REDIS_HOST}:${REDIS_PORT}..."

    elapsed=0
    while [ "$elapsed" -lt "$WAIT_TIMEOUT" ]; do
        if nc -z "$REDIS_HOST" "$REDIS_PORT" 2>/dev/null; then
            log_ok "Redis is available"
            break
        fi
        elapsed=$((elapsed + 1))
        sleep 1
    done

    if [ "$elapsed" -ge "$WAIT_TIMEOUT" ]; then
        log_error "Redis not available after ${WAIT_TIMEOUT}s — aborting"
        exit 1
    fi
fi

# ---------------------------------------------------------------------------
# 7. Check permissions
# ---------------------------------------------------------------------------
log_step "Checking directory permissions..."
for dir in storage bootstrap/cache; do
    if [ -d "$dir" ] && [ ! -w "$dir" ]; then
        log_error "Directory '$dir' is not writable"
        exit 1
    fi
done
log_ok "Directory permissions OK"

# ---------------------------------------------------------------------------
# 8. Run migrations
# ---------------------------------------------------------------------------
if [ "$RUN_MIGRATIONS" = "true" ]; then
    log_step "Running database migrations..."
    php artisan migrate --force --no-interaction
    log_ok "Migrations completed"
fi

# ---------------------------------------------------------------------------
# 9. Optimize application
# ---------------------------------------------------------------------------
if [ "$RUN_OPTIMIZE" != "false" ]; then
    log_step "Optimizing application..."
    php artisan optimize
    log_ok "Optimization completed"
fi

# ---------------------------------------------------------------------------
# 10. Post-init hooks
# ---------------------------------------------------------------------------
if [ -d /docker-entrypoint.d/post-init ]; then
    for f in /docker-entrypoint.d/post-init/*.sh; do
        [ -f "$f" ] || continue
        log_step "Running post-init hook: $(basename "$f")"
        . "$f"
    done
fi

# ---------------------------------------------------------------------------
# 11. Print startup info
# ---------------------------------------------------------------------------
log_info "=========================================="
log_info " Environment : ${APP_ENV:-unknown}"
log_info " App URL     : ${APP_URL:-not set}"
if [ -n "$DB_HOST" ]; then
    log_info " Database    : ${DB_CONNECTION:-pgsql}://${DB_HOST}:${DB_PORT:-5432}/${DB_DATABASE:-laravel}"
fi
if [ -n "$REDIS_HOST" ]; then
    log_info " Redis       : ${REDIS_HOST}:${REDIS_PORT:-6379}"
fi
log_info "=========================================="

# ---------------------------------------------------------------------------
# 12. Start application
# ---------------------------------------------------------------------------
log_info "Executing: $*"
exec "$@"
