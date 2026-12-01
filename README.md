# server-services

Docker Compose и скрипты управления сервисами. Прикладной слой поверх
[`server-infra`](https://github.com/antonkar1612-web/server-infra).

## Структура

    docker-compose.yml        — Portainer (loopback 127.0.0.1:9000)
    scripts/
      backup-all.sh           — локальный бэкап секретов + docker volumes
      backup-to-gdrive.sh     — выгрузка локальных бэкапов в Google Drive
      backup.env.example      — пример (~/secrets/backup.env)
      update-all.sh           — apt + docker compose
      update.env.example      — пример (~/secrets/update.env)
      healthcheck.sh          — сводка состояния
      wg-manager.sh           — управление WireGuard (клиенты, QR, config)
      wg-manager.env.example  — пример (~/secrets/wg-manager.env)
      update-wg-allowed-ips.sh — обновление AllowedIPs (Telegram/Meta/ChatGPT)
      chatgpt-ips.txt         — статические CIDR для ChatGPT (Cloudflare + спец. адреса)
      wg-routing-up.sh        — PostUp для wg0: маршрутизация WG через 109.172.92.118
      wg-routing-down.sh      — PostDown для wg0
      extra.zone.example      — доп. домены для WG-скриптов (не используется)
      wg-exclude-ru.sh        — WireGuard split-tunnel (НЕ используется)
      wg-include-blocked.sh   — WireGuard VPN для заблокированных (НЕ используется)
    docs/
      prompt.md               — контекст для нового чата

## docker-compose.yml — Portainer

Portainer CE слушает **только loopback** `127.0.0.1:9000` — наружу не
открыт, UFW-правил не требует. Доступ через SSH-туннель с локальной
машины:

    ssh -L 9000:localhost:9000 anton@<SERVER_IP>

Затем в браузере: <http://localhost:9000>. При первом входе задать
admin-пароль (хранить в менеджере паролей, в Git не коммитить).

Volume: `server-services_portainer_data` — попадает в `backup-all.sh`
через `DOCKER_VOLUMES` в `/root/secrets/backup.env`.

## WireGuard (split-tunnel)

На сервере настроен WG (подсеть `10.8.0.0/24`), работающий через
**`109.172.92.118`** (второй IP на eth0, доступен из РФ).

Для привязки WG к `109.172.92.118` используется связка `FwMark` +
policy routing + SNAT. Всё это описано в `wg0.conf` через `PostUp`/`PostDown`
и реализовано в `wg-routing-up.sh` / `wg-routing-down.sh`.

### Установка routing-скриптов (при восстановлении сервера)

После `git clone` репозитория — скопировать скрипты в `/usr/local/sbin`:

    install -m 755 scripts/wg-routing-up.sh /usr/local/sbin/wg-routing-up.sh
    install -m 755 scripts/wg-routing-down.sh /usr/local/sbin/wg-routing-down.sh

### Split-tunnel (AllowedIPs)

Клиенты получают split-tunnel: только Telegram, Meta (Facebook/Instagram/WhatsApp)
и ChatGPT идут через VPN. Остальной интернет — напрямую.

- Список CIDR: `/var/lib/wg-manager/allowed-ips.txt` (одна строка через запятую).
- Обновление: `scripts/update-wg-allowed-ips.sh` (ежедневно в 04:00 через cron).
- Скрипт берёт Telegram/Meta из `lord-alfred/ipranges` и ChatGPT из `scripts/chatgpt-ips.txt`,
  затем схлопывает через `ipaddress.collapse_addresses`.

Пример crontab (root):

    0 4 * * * /usr/local/bin/update-wg-allowed-ips.sh >> /var/log/wg-allowed-ips.log 2>&1

При восстановлении: `install -m 755 scripts/update-wg-allowed-ips.sh /usr/local/bin/`,
`install -m 644 scripts/chatgpt-ips.txt /usr/local/share/chatgpt-ips.txt`,
затем один раз запустить скрипт.

### Управление клиентами

    bash scripts/wg-manager.sh add <имя>     # создать клиента + QR
    bash scripts/wg-manager.sh remove <имя>  # удалить клиента
    bash scripts/wg-manager.sh list          # список
    bash scripts/wg-manager.sh adopt         # подхватить существующий wg0.conf

Конфиг: `/root/secrets/wg-manager.env` (см. `scripts/wg-manager.env.example`).
Клиенты: `/etc/wireguard/clients/<имя>.conf` + `<имя>.png` (QR).

## update-all.sh

    sudo ./scripts/update-all.sh [--apt-only|--docker-only|--dry-run]

Обновление: `apt update && upgrade` + `docker compose pull && up -d` во
всех каталогах из `COMPOSE_DIRS`. Лог: `/var/log/update-all.log`.
Конфиг: `/root/secrets/update.env` (опционально).

## healthcheck.sh

    sudo ./scripts/healthcheck.sh [--quiet]

Сводка: docker, ufw, fail2ban, диск, RAM, load, systemd.

## Локальный бэкап (backup-all.sh)

    sudo ./scripts/backup-all.sh

Бэкап: `SOURCES` (по умолчанию `/root/secrets /etc/wireguard`) + docker volumes из
`DOCKER_VOLUMES`. Результат: `/var/backups/server-services/`, ротация
(`KEEP_DAYS=14`). Конфиг: `/root/secrets/backup.env` (опционально).

## Внешний бэкап в Google Drive (backup-to-gdrive.sh)

    sudo ./scripts/backup-to-gdrive.sh

Синхронизирует локальную папку `/var/backups/server-services/` в папку
`server-backups` на Google Drive с помощью `rclone sync`.

## Расписание (cron)

    03:00 — backup-all.sh (локальный бэкап)
    03:30 — backup-to-gdrive.sh (выгрузка в Google Drive)
    04:00 — update-wg-allowed-ips.sh (обновление CIDR для split-tunnel)
    04:00 (Вс) — update-all.sh (обновления)

## Правила

- Секреты — только `/root/secrets/`, никогда в Git.
- Все скрипты идемпотентны, `bash -n` чист.
