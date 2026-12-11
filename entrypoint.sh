#!/bin/bash
set -euo pipefail

gomplate --file /pg_back.conf.tmpl --out /etc/pg_back/pg_back.conf

echo "${POSTGRES_HOST}:${POSTGRES_PORT}:*:${POSTGRES_USER}:${POSTGRES_PASSWORD}" > ~/.pgpass
chmod 0600 ~/.pgpass

PG_CLIENT_DIR="/usr/libexec/postgresql${POSTGRES_VERSION}"
if [ ! -d "$PG_CLIENT_DIR" ]; then
    AVAILABLE_VERSIONS="$(ls -d /usr/libexec/postgresql[0-9]* | sed 's|.*/postgresql||' | tr '\n' ' ')"
    echo "Error: PostgreSQL ${POSTGRES_VERSION} client is not installed. Available versions: ${AVAILABLE_VERSIONS% }" >&2
    exit 1
fi
rm -f /usr/libexec/postgresql
ln -s "$PG_CLIENT_DIR" /usr/libexec/postgresql

if [[ $# -ne 0 ]]; then
    exec "$@"
fi

echo "$BACKUP_CRON /usr/local/bin/pg_back" > /main.crontab

if [[ "${DISABLE_CRON,,}" == "true" ]] || [[ "${DISABLE_CRON,,}" == "yes" ]] || [[ "${DISABLE_CRON,,}" == "1" ]]; then
    tail -f /dev/null
else
    supercronic /main.crontab
fi
