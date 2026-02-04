# Laravel Octane (Swoole) — Base Docker Image

Переиспользуемый базовый Docker-образ для запуска Laravel 12 проектов на Octane/Swoole.

## Поддерживаемые теги

| Тег | Описание |
|---|---|
| `8.4` | Runtime-образ (PHP 8.4 + Swoole 6.1 + Alpine) |
| `8.4-builder` | Builder-образ (runtime + Node.js + Composer) |

## Быстрый старт

### 1. Создайте `Dockerfile` в своём проекте

```dockerfile
# Stage 1: Build
FROM ghcr.io/nighthtr/laravel-octane-swoole:8.4-builder AS builder

COPY composer.json composer.lock ./
RUN composer install --no-dev --no-scripts --no-interaction --prefer-dist

COPY . .
RUN composer run-script post-autoload-dump
RUN npm ci && npm run build

# Stage 2: Runtime
FROM ghcr.io/nighthtr/laravel-octane-swoole:8.4

COPY --chown=laravel:laravel . /app
COPY --chown=laravel:laravel --from=builder /app/vendor /app/vendor
COPY --chown=laravel:laravel --from=builder /app/public/build /app/public/build
```

### 2. Соберите и запустите

```bash
docker build -t my-app .
docker run -p 8000:8000 \
  -e APP_KEY=base64:... \
  -e APP_ENV=production \
  my-app
```

## Что включено

### Runtime-образ (`8.4`)

- **PHP 8.4** + **Swoole 6.1** (Alpine)
- PHP-расширения: redis, pdo_pgsql, pgsql, mbstring, xml, zip, bcmath, pcntl, intl
- OPcache с JIT (production-настройки)
- Пользователь `laravel` (UID/GID 1000)
- Универсальный entrypoint с системой хуков
- Утилита `netcat` для проверки доступности сервисов

### Builder-образ (`8.4-builder`)

- Всё из runtime + Node.js + npm + Composer 2
- PHP-расширения для сборки: pdo_pgsql, pgsql, zip, intl, bcmath, pcntl

## Переменные окружения

| Переменная | По умолчанию | Описание |
|---|---|---|
| `REQUIRED_ENV_VARS` | `APP_KEY,APP_ENV` | Обязательные переменные (через запятую) |
| `WAIT_FOR_DB` | `true` | Ждать доступности PostgreSQL |
| `WAIT_FOR_REDIS` | `true` | Ждать доступности Redis |
| `WAIT_TIMEOUT` | `30` | Таймаут ожидания в секундах |
| `RUN_MIGRATIONS` | `false` | Запускать `php artisan migrate --force` |
| `RUN_OPTIMIZE` | `true` | Запускать `php artisan optimize` |

Также используются стандартные переменные Laravel:

| Переменная | Описание |
|---|---|
| `APP_KEY` | Ключ шифрования приложения |
| `APP_ENV` | Окружение (`production`, `staging`, и т.д.) |
| `DB_HOST` | Хост PostgreSQL (если задан — включает ожидание БД) |
| `DB_PORT` | Порт PostgreSQL (по умолчанию `5432`) |
| `REDIS_HOST` | Хост Redis (если задан — включает ожидание Redis) |
| `REDIS_PORT` | Порт Redis (по умолчанию `6379`) |

## Система хуков

Entrypoint поддерживает выполнение пользовательских скриптов на этапе инициализации:

- `/docker-entrypoint.d/pre-init/*.sh` — выполняются **до** проверки переменных, миграций и оптимизации
- `/docker-entrypoint.d/post-init/*.sh` — выполняются **после** всех стандартных шагов, перед запуском приложения

Скрипты выполняются через `source` (`. $f`), поэтому имеют доступ к функциям `log_info`, `log_step`, `log_ok`, `log_warn`, `log_error`.

### Пример хука

Создайте файл `docker/hooks/post-init/10-passport-keys.sh`:

```bash
# Генерация ключей Passport, если отсутствуют
if [ ! -f storage/oauth-private.key ]; then
    log_step "Generating Passport keys..."
    php artisan passport:keys --force
    log_ok "Passport keys generated"
fi
```

Скопируйте в downstream Dockerfile:

```dockerfile
COPY --chown=laravel:laravel docker/hooks/post-init/ /docker-entrypoint.d/post-init/
```

## Порядок инициализации

1. Детекция команды (если не `octane:start` — сразу `exec`)
2. Pre-init хуки
3. Валидация обязательных переменных окружения
4. Создание структуры `storage/`
5. Ожидание PostgreSQL (если `WAIT_FOR_DB=true` и `DB_HOST` задан)
6. Ожидание Redis (если `WAIT_FOR_REDIS=true` и `REDIS_HOST` задан)
7. Проверка прав на запись
8. Миграции (если `RUN_MIGRATIONS=true`)
9. Оптимизация (если `RUN_OPTIMIZE!=false`)
10. Post-init хуки
11. Вывод информации о среде
12. Запуск приложения (`exec "$@"`)

## PHP-конфигурация

Конфигурационные файлы расположены в `/usr/local/etc/php/conf.d/` и могут быть переопределены точечно:

- **`opcache.ini`** — OPcache + JIT для production
- **`swoole.ini`** — `swoole.use_shortname=Off`
- **`php-production.ini`** — memory_limit=512M, upload=50M, display_errors=Off

## Сборка и публикация

### Логин в GitHub Container Registry

```bash
echo $GITHUB_TOKEN | docker login ghcr.io -u nighthtr --password-stdin
```

### Сборка образов

```bash
# Builder
docker build --target builder -t ghcr.io/nighthtr/laravel-octane-swoole:8.4-builder ./laravel-octane-swoole

# Runtime
docker build --target runtime -t ghcr.io/nighthtr/laravel-octane-swoole:8.4 ./laravel-octane-swoole
```

### Публикация образов

```bash
# Push builder и runtime
docker push ghcr.io/nighthtr/laravel-octane-swoole:8.4-builder
docker push ghcr.io/nighthtr/laravel-octane-swoole:8.4

# Пометить как latest
docker tag ghcr.io/nighthtr/laravel-octane-swoole:8.4 ghcr.io/nighthtr/laravel-octane-swoole:latest
docker push ghcr.io/nighthtr/laravel-octane-swoole:latest
```

### Настройка UID/GID

```bash
docker build --build-arg UID=1001 --build-arg GID=1001 \
  --target runtime -t ghcr.io/nighthtr/laravel-octane-swoole:8.4 ./laravel-octane-swoole
```

## Использование в downstream проекте

```bash
docker pull ghcr.io/nighthtr/laravel-octane-swoole:8.4
docker pull ghcr.io/nighthtr/laravel-octane-swoole:8.4-builder
```

## Примеры

Смотрите директорию [`examples/`](./examples/) для готовых примеров:

- [`Dockerfile`](./examples/Dockerfile) — downstream Dockerfile для проекта
- [`docker-compose.yml`](./examples/docker-compose.yml) — полный стек: app + queue (Horizon) + scheduler + PostgreSQL + Redis
