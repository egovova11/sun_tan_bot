#!/usr/bin/env bash
set -euo pipefail

APP_DIR="/opt/suntan-bot"
DATA_DIR="${APP_DIR}/data"
BACKUP_DIR="${APP_DIR}/backups"
STAGING_DIR="/tmp/suntan-deploy"
SERVICE_NAME="suntan-bot"
SERVICE_USER="suntan"

if [[ "$(id -u)" -ne 0 ]]; then
  echo "Please run this script as root." >&2
  exit 1
fi

echo "==> Checking system packages (Java 17 JRE + sqlite3)..."
MISSING_PKGS=()
if ! command -v java >/dev/null 2>&1; then
  MISSING_PKGS+=(openjdk-17-jre-headless)
fi
if ! command -v sqlite3 >/dev/null 2>&1; then
  MISSING_PKGS+=(sqlite3)
fi

if [[ ${#MISSING_PKGS[@]} -gt 0 ]]; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -y
  apt-get install -y --no-install-recommends "${MISSING_PKGS[@]}"
fi

echo "==> Ensuring service user and directories..."
if ! id "${SERVICE_USER}" >/dev/null 2>&1; then
  useradd --system --no-create-home --shell /usr/sbin/nologin "${SERVICE_USER}"
fi
mkdir -p "${APP_DIR}" "${DATA_DIR}" "${BACKUP_DIR}"
chown "${SERVICE_USER}:${SERVICE_USER}" "${APP_DIR}" "${DATA_DIR}" "${BACKUP_DIR}"

if [[ -f "${STAGING_DIR}/app.jar" ]]; then
  echo "==> Installing new application JAR..."
  cp "${STAGING_DIR}/app.jar" "${APP_DIR}/app.jar.new"
  chown "${SERVICE_USER}:${SERVICE_USER}" "${APP_DIR}/app.jar.new"
  chmod 644 "${APP_DIR}/app.jar.new"
  mv -f "${APP_DIR}/app.jar.new" "${APP_DIR}/app.jar"
fi

if [[ -f "${STAGING_DIR}/bot.env" ]]; then
  echo "==> Updating runtime environment file..."
  install -m 640 -o root -g "${SERVICE_USER}" "${STAGING_DIR}/bot.env" "${APP_DIR}/bot.env"
fi

for script in backup-db.sh restore-db.sh; do
  if [[ -f "${STAGING_DIR}/${script}" ]]; then
    install -m 755 -o root -g root "${STAGING_DIR}/${script}" "${APP_DIR}/${script}"
  fi
done

echo "==> Installing systemd unit (${SERVICE_NAME}.service)..."
cat > "/etc/systemd/system/${SERVICE_NAME}.service" <<EOF
[Unit]
Description=SunTan Telegram Bot
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=${SERVICE_USER}
Group=${SERVICE_USER}
WorkingDirectory=${APP_DIR}
EnvironmentFile=${APP_DIR}/bot.env
ExecStart=/usr/bin/java \$JAVA_OPTS -jar ${APP_DIR}/app.jar
Restart=on-failure
RestartSec=5
SuccessExitStatus=143

# Basic hardening
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true
PrivateTmp=true
ReadWritePaths=${DATA_DIR} ${BACKUP_DIR}

[Install]
WantedBy=multi-user.target
EOF

echo "==> Reloading and restarting ${SERVICE_NAME}..."
systemctl daemon-reload
systemctl enable "${SERVICE_NAME}"
systemctl restart "${SERVICE_NAME}"

sleep 2
systemctl is-active --quiet "${SERVICE_NAME}"
echo "==> ${SERVICE_NAME} is active."
journalctl -u "${SERVICE_NAME}" -n 15 --no-pager
