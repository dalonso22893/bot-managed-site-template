#!/usr/bin/env bash
# Deploy dist/ to a Workers environment. Production is refused unless the
# GitHub Actions production workflow sets ALLOW_PRODUCTION_DEPLOY=1.
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(dirname "$0")/lib/common.sh"
cd "$(repo_root)"

target="${1:-}"
case "$target" in
  preview|production) ;;
  *)
    die "Usage: deploy-cloudflare.sh preview|production"
    ;;
esac

if [ "$target" = "production" ] && [ "${ALLOW_PRODUCTION_DEPLOY:-}" != "1" ]; then
  die "Refusing a production Cloudflare deploy. Production publishes from GitHub Actions after a merge to main."
fi

require_secrets CLOUDFLARE_API_TOKEN CLOUDFLARE_ACCOUNT_ID
export WRANGLER_SEND_METRICS=false

if [ ! -x node_modules/.bin/wrangler ]; then
  npm ci
fi

note "Deploying Workers environment: ${target}"
npx wrangler deploy --env "$target"
write_summary "Cloudflare Workers deploy finished for environment \`${target}\`."
