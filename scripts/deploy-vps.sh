#!/usr/bin/env bash
# Upload dist/ to a VPS with rsync over SSH.
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(dirname "$0")/lib/common.sh"
cd "$(repo_root)"

require_production_github_context

VPS_HOST="${VPS_HOST:-}"
VPS_USER="${VPS_USER:-}"
VPS_SSH_KEY="${VPS_SSH_KEY:-}"
VPS_KNOWN_HOSTS="${VPS_KNOWN_HOSTS:-}"
VPS_PATH="${VPS_PATH:-}"
require_secrets VPS_HOST VPS_USER VPS_SSH_KEY VPS_KNOWN_HOSTS VPS_PATH
VPS_PORT="${VPS_PORT:-22}"

require_token "$VPS_HOST" "VPS_HOST" '^[A-Za-z0-9.-]+$'
require_token "$VPS_USER" "VPS_USER" '^[A-Za-z0-9._-]+$'
require_port "$VPS_PORT" "VPS_PORT"
require_dest_path "$VPS_PATH" "VPS_PATH"

if ! command -v rsync >/dev/null 2>&1 || ! command -v ssh >/dev/null 2>&1; then
  die "rsync and ssh are required on the runner."
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
key_file="${work}/deploy_key"
known_file="${work}/known_hosts"

printf '%s' "$VPS_SSH_KEY" > "$key_file"
if ! grep -q $'\n' "$key_file"; then
  printf '%b' "$VPS_SSH_KEY" > "$key_file"
fi
chmod 600 "$key_file"

if ! grep -q -- '-----BEGIN ' "$key_file"; then
  die "VPS_SSH_KEY does not look like a private key. Store the PEM text, including the BEGIN and END lines."
fi
if ! ssh-keygen -y -f "$key_file" >/dev/null 2>&1; then
  die "VPS_SSH_KEY could not be parsed."
fi

printf '%s\n' "$VPS_KNOWN_HOSTS" > "$known_file"
chmod 644 "$known_file"
if ! grep -Eq 'ssh-ed25519|ssh-rsa|ecdsa-sha2-|ssh-ed25519-cert' "$known_file"; then
  die "VPS_KNOWN_HOSTS does not contain a host key. Store the output of ssh-keyscan for this host."
fi

note "Syncing dist/ to the VPS path configured in VPS_PATH."
rsync -rlpt --delete --chmod=D755,F644 \
  -e "ssh -i ${key_file} -o IdentitiesOnly=yes -o BatchMode=yes -o StrictHostKeyChecking=yes -o UserKnownHostsFile=${known_file} -p ${VPS_PORT}" \
  dist/ "${VPS_USER}@${VPS_HOST}:${VPS_PATH}/"

write_summary "VPS deploy finished."
