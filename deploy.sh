#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Reading App (Backend + Web Admin) - Ubuntu VPS Deployment Script
# Stack: Docker (MSSQL 2022) + Node.js (PM2: reading-backend) + Vite Web Admin + Nginx
# Co the chay doc lap tren VPS moi: sudo bash deploy.sh
# Hoac chay ben trong thu muc backend/repo da clone: sudo bash deploy.sh
# ==============================================================================

APP_NAME="reading-backend"
NGINX_SITE_NAME="reading-app"
PROJECT_REPO_URL="${PROJECT_REPO_URL:-https://github.com/22520221/mobile-app-project.git}"
BACKEND_REPO_URL="${BACKEND_REPO_URL:-https://github.com/22520221/reading-app-backend.git}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="${PROJECT_DIR:-/var/www/mobile-app-project}"
APP_PORT="${PORT:-3000}"

DB_CONTAINER="reading-mssql"
DB_IMAGE="mcr.microsoft.com/mssql/server:2022-latest"
DB_VOLUME="reading_mssql_data"
DB_SERVER="${DB_SERVER:-127.0.0.1}"
DB_PORT="${DB_PORT:-1433}"
DB_NAME="${DB_NAME:-ReadingAppDB}"
DB_USER="${DB_USER:-sa}"
DB_PASSWORD="${DB_PASSWORD:-}"

JWT_EXPIRES_IN="${JWT_EXPIRES_IN:-1h}"
SERVER_NAME="${SERVER_NAME:-_}"
SEED_DEMO_DATA="${SEED_DEMO_DATA:-true}"
DEPLOY_ADMIN_WEB="${DEPLOY_ADMIN_WEB:-true}"
VITE_API_BASE_URL="${VITE_API_BASE_URL:-/api}"

NGINX_SITE="/etc/nginx/sites-available/${NGINX_SITE_NAME}"

log()  { echo -e "\n\033[1;34m[INFO]\033[0m $*"; }
warn() { echo -e "\033[1;33m[WARN]\033[0m $*"; }
err()  { echo -e "\033[1;31m[ERROR]\033[0m $*" >&2; }

if [[ "${EUID}" -ne 0 ]]; then
  err "Vui long chay script voi quyen root/sudo: sudo bash deploy.sh"
  exit 1
fi

RUN_USER="${SUDO_USER:-root}"
RUN_HOME="$(eval echo "~${RUN_USER}")"

# ------------------------------------------------------------------------------
# 1. Cai dat goi co ban & Clone/Cap nhat ma nguon
# ------------------------------------------------------------------------------
log "Cap nhat apt va cai dat cong cu co ban (git, curl, nginx, ...)..."
apt-get update -y
apt-get install -y git curl ca-certificates gnupg openssl nginx

# Dam bao git cho phep thao tac khi chay bang sudo
git config --global --add safe.directory '*' >/dev/null 2>&1 || true

# Xac dinh vi tri Backend va Web Admin
if [[ -f "${SCRIPT_DIR}/package.json" && -f "${SCRIPT_DIR}/src/server.js" ]]; then
  BACKEND_DIR="${SCRIPT_DIR}"
  log "Phat hien ma nguon Backend tai ${BACKEND_DIR}."
  if [[ -d "${SCRIPT_DIR}/../admin-web" && -f "${SCRIPT_DIR}/../admin-web/package.json" ]]; then
    ADMIN_DIR="$(cd "${SCRIPT_DIR}/../admin-web" && pwd)"
    log "Phat hien ma nguon Web Admin tai ${ADMIN_DIR}."
  fi
fi

if [[ -z "${BACKEND_DIR:-}" || ( "${DEPLOY_ADMIN_WEB}" == "true" && -z "${ADMIN_DIR:-}" ) ]]; then
  if [[ -d "${PROJECT_DIR}/.git" ]]; then
    log "Repo tong da ton tai tai ${PROJECT_DIR}, dang cap nhat code moi nhat..."
    git -C "${PROJECT_DIR}" pull --ff-only
    git -C "${PROJECT_DIR}" submodule update --init --recursive
  else
    log "Dang clone repo tong (Backend + Web Admin) tu ${PROJECT_REPO_URL} ve ${PROJECT_DIR}..."
    mkdir -p "$(dirname "${PROJECT_DIR}")"
    git clone --recurse-submodules "${PROJECT_REPO_URL}" "${PROJECT_DIR}"
  fi
  chown -R "${RUN_USER}:${RUN_USER}" "${PROJECT_DIR}"

  if [[ -z "${BACKEND_DIR:-}" ]]; then
    BACKEND_DIR="${PROJECT_DIR}/backend"
  fi
  if [[ -z "${ADMIN_DIR:-}" && -d "${PROJECT_DIR}/admin-web" ]]; then
    ADMIN_DIR="${PROJECT_DIR}/admin-web"
  fi
fi

# Fallback neu submodule backend chua duoc khoi tao
if [[ ! -f "${BACKEND_DIR}/package.json" ]]; then
  log "Clone Backend tu ${BACKEND_REPO_URL} ve ${BACKEND_DIR}..."
  rm -rf "${BACKEND_DIR}"
  git clone "${BACKEND_REPO_URL}" "${BACKEND_DIR}"
  chown -R "${RUN_USER}:${RUN_USER}" "${BACKEND_DIR}"
fi

# ------------------------------------------------------------------------------
# 2. Load hoac tao .env cho Backend
# ------------------------------------------------------------------------------
cd "${BACKEND_DIR}"

if [[ -f "${BACKEND_DIR}/.env" ]]; then
  log "Da tim thay file ${BACKEND_DIR}/.env, dang nap cau hinh..."
  set -a
  # shellcheck disable=SC1091
  source "${BACKEND_DIR}/.env"
  set +a
  APP_PORT="${PORT:-3000}"
  DB_PORT="${DB_PORT:-1433}"
  DB_NAME="${DB_NAME:-ReadingAppDB}"
  DB_USER="${DB_USER:-sa}"
fi

if [[ -z "${DB_PASSWORD}" ]]; then
  read -r -s -p "Nhap mat khau cho SQL Server (${DB_USER}) [>=8 ky tu, co chu hoa, thuong, so/ky tu dac biet]: " DB_PASSWORD
  echo ""
  if [[ -z "${DB_PASSWORD}" ]]; then
    err "DB_PASSWORD khong duoc de trong."
    exit 1
  fi
fi

if [[ -z "${JWT_SECRET:-}" ]]; then
  JWT_SECRET="$(openssl rand -hex 32)"
fi

if [[ ! -f "${BACKEND_DIR}/.env" ]]; then
  log "Tao file ${BACKEND_DIR}/.env tu cau hinh..."
  cat > "${BACKEND_DIR}/.env" <<EOF
PORT=${APP_PORT}

DB_SERVER=${DB_SERVER}
DB_PORT=${DB_PORT}
DB_NAME=${DB_NAME}
DB_USER=${DB_USER}
DB_PASSWORD=${DB_PASSWORD}

JWT_SECRET=${JWT_SECRET}
JWT_EXPIRES_IN=${JWT_EXPIRES_IN}
EOF
  chown "${RUN_USER}:${RUN_USER}" "${BACKEND_DIR}/.env"
  chmod 600 "${BACKEND_DIR}/.env"
fi

# ------------------------------------------------------------------------------
# 3. Cai dat Docker, Node.js 22 va PM2
# ------------------------------------------------------------------------------
if ! command -v docker >/dev/null 2>&1; then
  log "Cai dat Docker..."
  curl -fsSL https://get.docker.com | sh
  systemctl enable --now docker
  if [[ "${RUN_USER}" != "root" ]]; then
    usermod -aG docker "${RUN_USER}" || true
  fi
fi

if ! command -v node >/dev/null 2>&1 || [[ "$(node -v | sed 's/v//' | cut -d. -f1)" -lt 22 ]]; then
  log "Cai dat Node.js 22.x..."
  curl -fsSL https://deb.nodesource.com/setup_22.x | bash -
  apt-get install -y nodejs
fi

if ! command -v pm2 >/dev/null 2>&1; then
  log "Cai dat PM2 global..."
  npm install -g pm2
fi

# ------------------------------------------------------------------------------
# 4. Khoi tao Docker container MSSQL 2022 & import SQL scripts
# ------------------------------------------------------------------------------
if ! docker ps -a --format '{{.Names}}' | grep -qx "${DB_CONTAINER}"; then
  log "Tao Docker container MSSQL 2022 (${DB_CONTAINER})..."
  docker volume create "${DB_VOLUME}" >/dev/null
  docker run -d \
    --name "${DB_CONTAINER}" \
    --restart unless-stopped \
    -e "ACCEPT_EULA=Y" \
    -e "MSSQL_SA_PASSWORD=${DB_PASSWORD}" \
    -p "127.0.0.1:${DB_PORT}:1433" \
    -v "${DB_VOLUME}:/var/opt/mssql" \
    "${DB_IMAGE}"
else
  log "Container ${DB_CONTAINER} da ton tai, dam bao dang chay..."
  docker start "${DB_CONTAINER}" >/dev/null
fi

SQLCMD_BIN=""
for candidate in "/opt/mssql-tools18/bin/sqlcmd" "/opt/mssql-tools/bin/sqlcmd"; do
  if docker exec "${DB_CONTAINER}" test -x "${candidate}"; then
    SQLCMD_BIN="${candidate}"
    break
  fi
done

if [[ -z "${SQLCMD_BIN}" ]]; then
  err "Khong tim thay sqlcmd ben trong container ${DB_CONTAINER}."
  exit 1
fi

log "Dang cho SQL Server san sang ket noi..."
READY=false
for i in $(seq 1 30); do
  if docker exec "${DB_CONTAINER}" "${SQLCMD_BIN}" -S localhost -U "${DB_USER}" -P "${DB_PASSWORD}" -C -Q "SELECT 1" >/dev/null 2>&1; then
    READY=true
    break
  fi
  sleep 2
done

if [[ "${READY}" != "true" ]]; then
  err "SQL Server khong phan hoi sau 60 giay. Kiem tra log: docker logs ${DB_CONTAINER}"
  exit 1
fi

run_sql_file() {
  local sql_file="$1"
  local base_name
  base_name="$(basename "${sql_file}")"
  docker cp "${sql_file}" "${DB_CONTAINER}:/tmp/${base_name}"
  docker exec -u 0 "${DB_CONTAINER}" chmod 644 "/tmp/${base_name}"
  docker exec "${DB_CONTAINER}" "${SQLCMD_BIN}" \
    -S localhost -U "${DB_USER}" -P "${DB_PASSWORD}" -C -b -i "/tmp/${base_name}"
  docker exec -u 0 "${DB_CONTAINER}" rm -f "/tmp/${base_name}"
}

log "Kiem tra va khoi tao Database ${DB_NAME}..."
run_sql_file "${BACKEND_DIR}/database/01_create_database.sql"

TABLE_COUNT="$(docker exec "${DB_CONTAINER}" "${SQLCMD_BIN}" -S localhost -U "${DB_USER}" -P "${DB_PASSWORD}" -C -d "${DB_NAME}" -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped = 0;" | tr -d '\r' | awk '/^[0-9]+$/ {val=$1} END {print val+0}')"
if [[ "${TABLE_COUNT}" == "0" ]]; then
  log "Tao bang tu database/02_create_tables.sql..."
  run_sql_file "${BACKEND_DIR}/database/02_create_tables.sql"
else
  warn "Database ${DB_NAME} da co ${TABLE_COUNT} bang, bo qua 02_create_tables.sql."
fi

# ------------------------------------------------------------------------------
# 5. Chuan bi thu muc uploads, sample EPUB, cai packages & chay PM2
# ------------------------------------------------------------------------------
log "Tao thu muc uploads va sao chep EPUB mau..."
mkdir -p "${BACKEND_DIR}/uploads" "${BACKEND_DIR}/upload-temp"
chmod 700 "${BACKEND_DIR}/upload-temp"

if [[ "${SEED_DEMO_DATA}" == "true" ]]; then
  USER_COUNT="$(docker exec "${DB_CONTAINER}" "${SQLCMD_BIN}" -S localhost -U "${DB_USER}" -P "${DB_PASSWORD}" -C -d "${DB_NAME}" -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM dbo.Users;" | tr -d '\r' | awk '/^[0-9]+$/ {val=$1} END {print val+0}')"
  if [[ "${USER_COUNT}" == "0" ]]; then
    cp -n "${BACKEND_DIR}"/sample-data/*.epub "${BACKEND_DIR}/uploads/" || true
    log "Import du lieu mau tu database/03_seed_data.sql..."
    run_sql_file "${BACKEND_DIR}/database/03_seed_data.sql"
  else
    warn "Bang dbo.Users da co du lieu, bo qua 03_seed_data.sql."
  fi
fi

chown -R "${RUN_USER}:${RUN_USER}" "${BACKEND_DIR}/uploads" "${BACKEND_DIR}/upload-temp"

log "Cai dat Node.js dependencies cho Backend (npm ci)..."
sudo -u "${RUN_USER}" -H bash -c "cd '${BACKEND_DIR}' && npm ci --omit=dev"

log "Khoi chay Backend voi PM2 (${APP_NAME})..."
if sudo -u "${RUN_USER}" -H pm2 describe "${APP_NAME}" >/dev/null 2>&1; then
  sudo -u "${RUN_USER}" -H pm2 delete "${APP_NAME}" >/dev/null
fi
sudo -u "${RUN_USER}" -H bash -c "cd '${BACKEND_DIR}' && pm2 start npm --name '${APP_NAME}' -- start"

sudo -u "${RUN_USER}" -H pm2 save
if [[ "${RUN_USER}" == "root" ]]; then
  pm2 startup systemd -u root --hp /root >/dev/null || true
else
  env PATH="$PATH:/usr/bin" pm2 startup systemd -u "${RUN_USER}" --hp "${RUN_HOME}" >/dev/null || true
fi

# ------------------------------------------------------------------------------
# 6. Build Web Admin (Vite React) neu DEPLOY_ADMIN_WEB=true
# ------------------------------------------------------------------------------
ADMIN_DIST_DIR=""
if [[ "${DEPLOY_ADMIN_WEB}" == "true" && -n "${ADMIN_DIR:-}" && -f "${ADMIN_DIR}/package.json" ]]; then
  log "Cai dat dependencies va build Web Admin tai ${ADMIN_DIR}..."
  sudo -u "${RUN_USER}" -H bash -c "cd '${ADMIN_DIR}' && npm ci && VITE_API_BASE_URL='${VITE_API_BASE_URL}' npm run build"
  if [[ -f "${ADMIN_DIR}/dist/index.html" ]]; then
    ADMIN_DIST_DIR="${ADMIN_DIR}/dist"
    chmod -R a+rX "${ADMIN_DIR}/dist"
  else
    warn "Build Web Admin khong tao ra ${ADMIN_DIR}/dist/index.html."
  fi
fi

# ------------------------------------------------------------------------------
# 7. Cau hinh Nginx reverse proxy (port 80)
# ------------------------------------------------------------------------------
log "Cau hinh Nginx tai ${NGINX_SITE}..."

if [[ -n "${ADMIN_DIST_DIR}" ]]; then
  cat > "${NGINX_SITE}" <<EOF
server {
    listen 80;
    server_name ${SERVER_NAME};

    # Khop voi gioi han MAX_FILE_SIZE = 50MB trong epubUploadMiddleware.js (+ multipart overhead)
    client_max_body_size 55M;

    # Phuc vu giao dien Web Admin
    location / {
        root ${ADMIN_DIST_DIR};
        index index.html;
        try_files \$uri \$uri/ /index.html;
    }

    # Chuyen huong API ve Backend Node.js
    location /api/ {
        proxy_pass http://127.0.0.1:${APP_PORT};
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_cache_bypass \$http_upgrade;
        proxy_read_timeout 120s;
        proxy_send_timeout 120s;
    }

    # Chuyen huong file tinh /uploads ve Backend Node.js
    location /uploads/ {
        proxy_pass http://127.0.0.1:${APP_PORT};
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
    }
}
EOF
else
  cat > "${NGINX_SITE}" <<EOF
server {
    listen 80;
    server_name ${SERVER_NAME};

    # Khop voi gioi han MAX_FILE_SIZE = 50MB trong epubUploadMiddleware.js (+ multipart overhead)
    client_max_body_size 55M;

    location / {
        proxy_pass http://127.0.0.1:${APP_PORT};
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_cache_bypass \$http_upgrade;
        proxy_read_timeout 120s;
        proxy_send_timeout 120s;
    }
}
EOF
fi

rm -f /etc/nginx/sites-enabled/default /etc/nginx/sites-enabled/reading-backend
ln -sf "${NGINX_SITE}" "/etc/nginx/sites-enabled/${NGINX_SITE_NAME}"

nginx -t
systemctl enable --now nginx
systemctl reload nginx

# ------------------------------------------------------------------------------
# 8. Kiem tra (Verify) sau deploy
# ------------------------------------------------------------------------------
log "Kiem tra trang thai PM2, Backend va Nginx..."
sleep 2
sudo -u "${RUN_USER}" -H pm2 status

echo "--- Verify Node.js /api/health ---"
curl -fsS "http://127.0.0.1:${APP_PORT}/api/health" && echo ""

echo "--- Verify Node.js /api/health/db ---"
curl -fsS "http://127.0.0.1:${APP_PORT}/api/health/db" && echo ""

echo "--- Verify Nginx port 80 -> /api/health ---"
curl -fsS "http://127.0.0.1/api/health" && echo ""

if [[ -n "${ADMIN_DIST_DIR}" ]]; then
  echo "--- Verify Nginx port 80 -> Web Admin (/) ---"
  curl -fsSI "http://127.0.0.1/" | head -n 5
fi

log "Deploy hoan tat!"
