#!/usr/bin/env bash
set -euo pipefail

DB_PATH="/opt/suntan-bot/data/suntan.db"
BACKUP_DIR="/opt/suntan-bot/backups"
TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"
OUT_FILE="${1:-${BACKUP_DIR}/suntan-${TIMESTAMP}.db}"

if [[ ! -f "${DB_PATH}" ]]; then
  echo "Database not found at ${DB_PATH}" >&2
  exit 1
fi

mkdir -p "$(dirname "${OUT_FILE}")"
sqlite3 "${DB_PATH}" ".backup '${OUT_FILE}'"
chmod 600 "${OUT_FILE}"

echo "${OUT_FILE}"
