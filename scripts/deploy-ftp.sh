#!/usr/bin/env bash
# Upload dist/ with FTP or explicit FTPS. Certificate checks stay on for FTPS.
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(dirname "$0")/lib/common.sh"
cd "$(repo_root)"

require_production_github_context

FTP_HOST="${FTP_HOST:-}"
FTP_USER="${FTP_USER:-}"
FTP_PASSWORD="${FTP_PASSWORD:-}"
FTP_PATH="${FTP_PATH:-}"
require_secrets FTP_HOST FTP_USER FTP_PASSWORD FTP_PATH
FTP_PROTOCOL="${FTP_PROTOCOL:-}"
FTP_PORT="${FTP_PORT:-21}"

case "$FTP_PROTOCOL" in
  ftp|ftps) ;;
  *)
    die "FTP_PROTOCOL must be ftp or ftps."
    ;;
esac

require_token "$FTP_HOST" "FTP_HOST" '^[A-Za-z0-9.-]+$'
require_token "$FTP_USER" "FTP_USER" '^[A-Za-z0-9._-]+$'
require_port "$FTP_PORT" "FTP_PORT"
require_dest_path "$FTP_PATH" "FTP_PATH"

if [ "$FTP_PROTOCOL" = "ftp" ]; then
  warn "FTP_PROTOCOL is ftp. The password is not encrypted on the network. Prefer ftps."
fi

if ! command -v lftp >/dev/null 2>&1; then
  sudo DEBIAN_FRONTEND=noninteractive apt-get update
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y lftp
fi

ssl_force="false"
ssl_allow="false"
if [ "$FTP_PROTOCOL" = "ftps" ]; then
  ssl_force="true"
  ssl_allow="true"
fi

export LFTP_PASSWORD="$FTP_PASSWORD"
trap 'unset LFTP_PASSWORD' EXIT

note "Uploading dist/ over ${FTP_PROTOCOL}."
lftp --norc <<EOF
set cmd:fail-exit yes
set net:timeout 30
set net:max-retries 1
set ftp:passive-mode true
set ftp:ssl-force ${ssl_force}
set ftp:ssl-allow ${ssl_allow}
set ssl:verify-certificate yes
open --user ${FTP_USER} --env-password ${FTP_PROTOCOL}://${FTP_HOST}:${FTP_PORT}
mkdir -p ${FTP_PATH}
cd ${FTP_PATH}
lcd dist
mirror --reverse --delete --verbose .
bye
EOF

write_summary "FTP deploy finished over ${FTP_PROTOCOL}."
