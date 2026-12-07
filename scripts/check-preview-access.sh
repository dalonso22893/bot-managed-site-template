#!/usr/bin/env bash
# Confirm the preview hostname redirects to Cloudflare Access.
# Skipped until PREVIEW_HOSTNAME is set, so the first deploy can happen
# before the hostname and Access application exist.
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(dirname "$0")/lib/common.sh"

if [ "${PREVIEW_ACCESS_CHECK:-true}" = "false" ]; then
  warn "PREVIEW_ACCESS_CHECK is false, so this run did not prove the preview is private. Set it back to true after bootstrap."
  write_summary "Preview Access probe skipped because PREVIEW_ACCESS_CHECK is false."
  exit 0
fi

if [ -z "${PREVIEW_HOSTNAME:-}" ]; then
  warn "PREVIEW_HOSTNAME is unset, so the Access probe was skipped. Set it to the preview hostname after Access is in place."
  write_summary "Preview Access probe skipped because PREVIEW_HOSTNAME is not set yet."
  exit 0
fi

require_token "$PREVIEW_HOSTNAME" "PREVIEW_HOSTNAME" '^[A-Za-z0-9.-]+$'
if [[ "$PREVIEW_HOSTNAME" != *.* ]]; then
  die "PREVIEW_HOSTNAME must be a hostname such as preview.example.com."
fi

headers="$(mktemp)"
body="$(mktemp)"
trap 'rm -f "$headers" "$body"' EXIT

status="$(curl --silent --show-error --dump-header "$headers" --output "$body" \
  --max-redirs 0 --max-time 25 --write-out '%{http_code}' \
  "https://${PREVIEW_HOSTNAME}/" || true)"

if grep -qi 'cloudflareaccess.com' "$headers" "$body"; then
  note "Preview hostname requires Cloudflare Access."
  write_summary "Preview Access probe passed for \`https://${PREVIEW_HOSTNAME}/\`."
  exit 0
fi

names="$(awk -F: 'NF { print $1 }' "$headers" | tr '\n' ' ')"
die "https://${PREVIEW_HOSTNAME}/ did not send the browser to Cloudflare Access (HTTP ${status:-none}). Header names seen: ${names:-none}. Protect the preview Worker and its hostname before sharing the URL."
