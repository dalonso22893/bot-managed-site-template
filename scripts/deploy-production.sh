#!/usr/bin/env bash
# Run the production target selected by DEPLOY_TARGET.
# Refuses unless GitHub Actions is running on refs/heads/main.
# Unset or "none" skips the deploy. A chosen target fails if its secrets
# are missing. Unknown values fail.
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(dirname "$0")/lib/common.sh"
cd "$(repo_root)"

require_production_github_context

target="$(printf '%s' "${DEPLOY_TARGET:-}" | tr '[:upper:]' '[:lower:]')"

case "$target" in
  ""|none)
    note "DEPLOY_TARGET is not set. Production deploy skipped."
    write_summary "Production deploy skipped because DEPLOY_TARGET is not set. Set it to \`vps\`, \`cloudflare\`, or \`ftp\` when a host is ready."
    exit 0
    ;;
  vps)
    note "Production target: vps"
    bash scripts/deploy-vps.sh
    ;;
  cloudflare)
    note "Production target: cloudflare"
    bash scripts/deploy-cloudflare.sh production
    ;;
  ftp)
    note "Production target: ftp"
    bash scripts/deploy-ftp.sh
    ;;
  *)
    die "DEPLOY_TARGET must be vps, cloudflare, ftp, or empty. It is currently set to an unsupported value."
    ;;
esac
