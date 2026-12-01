# Промт-блок для нового чата (server-services v0.5.0)

Вставьте блок ниже в начало чата с ассистентом.

## Контекст: server-services (прикладной слой) — v0.5.0

- Репозиторий: https://github.com/antonkar1612-web/server-services
- Назначение: Docker Compose + конфиги + скрипты управления сервисами.
  Базовая инфраструктура — отдельный репозиторий `server-infra`.
- Публикация: локальный `/root/services-src/` → репозиторий,
  минорный бамп тега, push.
- Стек: Ubuntu 24.04, Docker 29.x, Docker Compose v5.x.

## Состав

    docker-compose.yml        — Portainer CE, только 127.0.0.1:9000
    scripts/backup-all.sh     — бэкап секретов + docker volumes
    scripts/update-all.sh     — apt + docker compose по COMPOSE_DIRS
    scripts/healthcheck.sh    — сводка состояния
    scripts/wg-manager.sh     — управление WireGuard (add/remove/list/adopt)
    scripts/update-wg-allowed-ips.sh — обновление AllowedIPs (Telegram/Meta/ChatGPT)
    scripts/chatgpt-ips.txt   — статические CIDR для ChatGPT
    scripts/wg-routing-up.sh  — PostUp для wg0 (маршрутизация через 109.172.92.118)
    scripts/wg-routing-down.sh — PostDown для wg0
    scripts/wg-exclude-ru.sh   — WireGuard split-tunnel (НЕ используется)
    scripts/wg-include-blocked.sh — WireGuard VPN (НЕ используется)

## Portainer

- Образ: `portainer/portainer-ce:latest`
- Порт: `127.0.0.1:9000:9000` — **только loopback**, наружу не открыт.
- Доступ: `ssh -L 9000:localhost:9000 anton@<SERVER_IP>` →
  <http://localhost:9000>.
- UFW-правил для 9000 **не добавлять** (порт не должен слушать наружу).
- Volume: `server-services_portainer_data` (входит в бэкап через
  `DOCKER_VOLUMES` в `/root/secrets/backup.env`).
- `/var/run/docker.sock` монтируется **read-only** (`:ro`).

## Конфиги в /root/secrets/ (chmod 600)

- `server-infra.env` — из `server-infra/bootstrap.sh` (`ADMIN_USER`,
  `SSH_PORT`, `SERVER_IP`; `WG_*` — только если `INSTALL_WG=yes`).
- `backup.env` — `BACKUP_DIR`, `KEEP_DAYS`, `MIN_FREE_MB`, `SOURCES`,
  `DOCKER_VOLUMES`. Пример: `scripts/backup.env.example`.
- `update.env` — `COMPOSE_DIRS`, `APT_AUTOREMOVE`, `DOCKER_PRUNE`.
  Пример: `scripts/update.env.example`.
- Секреты никогда не коммитить в Git. `.gitignore` уже исключает
  `.env`, `secrets/`, `*.log`, `*.conf`.

## WireGuard — ВКЛЮЧЁН, split-tunnel

- Сервер `forcibly`, подсеть `10.8.0.0/24`. Endpoint для клиентов: `109.172.92.118:51820`.
- Привязка WG к `109.172.92.118` реализована через `FwMark = 0x109` +
  policy routing (таблица `wg109`) + SNAT.
- В `wg0.conf` используются `PostUp`/`PostDown`, вызывающие
  `/usr/local/sbin/wg-routing-up.sh` и `/usr/local/sbin/wg-routing-down.sh`.
- Split-tunnel: через VPN идут только Telegram, Meta (Facebook/Instagram/WhatsApp)
  и ChatGPT. Остальной трафик — напрямую.
- Список CIDR: `/var/lib/wg-manager/allowed-ips.txt`. Обновляется скриптом
  `update-wg-allowed-ips.sh` (cron, 04:00).
- Управление клиентами: `wg-manager.sh` (`add`, `remove`, `list`, `adopt`).
  Клиенты и QR лежат в `/etc/wireguard/clients/`.
- **При восстановлении сервера** сначала скопировать routing-скрипты в
  `/usr/local/sbin/`, а `update-wg-allowed-ips.sh` и `chatgpt-ips.txt` — в
  `/usr/local/bin/` и `/usr/local/share/` соответственно.
- **НЕ менять** сетевую маршрутизацию/SNAT без явного запроса (текущая схема рабочая).

## Правила для ассистента

- Один шаг = одна команда/скрипт, с проверкой вывода.
- Перед изменением сети/UFW/Docker — **сначала спросить**.
- Идемпотентность обязательна, `bash -n` для скриптов.
- Секреты — только `/root/secrets/`, никогда в Git.
- Не выдумывать диагностические скрипты без конкретной задачи —
  сначала уточнить точный симптом.
- Учитывать бесплатный лимит OpenRouter (50 запросов/день).
