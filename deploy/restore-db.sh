#!/usr/bin/env bash
set -euo pipefail

BACKUP_FILE="${1:-}"
DB_PATH="/opt/suntan-bot/data/suntan.db"
BACKUP_DIR="/opt/suntan-bot/backups"
SERVICE_NAME="suntan-bot"
SERVICE_USER="suntan"

if [[ "$(id -u)" -ne 0 ]]; then
  echo "Please run this script as root." >&2
  exit 1
fi

if [[ -z "${BACKUP_FILE}" || ! -f "${BACKUP_FILE}" ]]; then
  echo "Usage: $0 /path/to/backup.db" >&2
  exit 1
fi

echo "==> Verifying SQLite backup integrity..."
CHECK="$(sqlite3 "${BACKUP_FILE}" "PRAGMA integrity_check;")"
if [[ "${CHECK}" != "ok" ]]; then
  echo "Integrity check failed: ${CHECK}" >&2
  exit 1
fi

echo "==> Stopping ${SERVICE_NAME}..."
systemctl stop "${SERVICE_NAME}" || true

mkdir -p "$(dirname "${DB_PATH}")" "${BACKUP_DIR}"
if [[ -f "${DB_PATH}" ]]; then
  SAFETY_FILE="${BACKUP_DIR}/pre-restore-$(date -u +%Y%m%dT%H%M%SZ).db"
  sqlite3 "${DB_PATH}" ".backup '${SAFETY_FILE}'"
  echo "==> Saved safety backup to ${SAFETY_FILE}"
fi

rm -f "${DB_PATH}-wal" "${DB_PATH}-shm"
cp "${BACKUP_FILE}" "${DB_PATH}"
chown "${SERVICE_USER}:${SERVICE_USER}" "${DB_PATH}"
chmod 640 "${DB_PATH}"

echo "==> Starting ${SERVICE_NAME}..."
systemctl start "${SERVICE_NAME}"
sleep 2
systemctl is-active --quiet "${SERVICE_NAME}"
echo "==> Restore complete and ${SERVICE_NAME} is active."
