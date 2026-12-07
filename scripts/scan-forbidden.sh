#!/usr/bin/env bash
# Fail if the tree contains committed secrets, private keys, or email addresses.
set -euo pipefail

cd "$(dirname "$0")/.."

fail=0
files="$(find . \
  \( -path './.git' -o -path './node_modules' -o -path './dist' -o -path './.tools' -o -path './.wrangler' \) -prune \
  -o -type f ! -name 'scan-forbidden.sh' -print)"

while IFS= read -r file; do
  [ -n "$file" ] || continue
  case "$file" in
    ./.env.example) continue ;;
  esac
  base="$(basename "$file")"
  case "$base" in
    .env|.env.*)
      printf '%s\n' "Forbidden env file: ${file}"
      fail=1
      ;;
  esac
done <<< "$files"

report() {
  local label="$1"
  local pattern="$2"
  local hits
  hits="$(printf '%s\n' "$files" | xargs -r grep -nE -I -e "$pattern" || true)"
  if [ -n "$hits" ]; then
    printf '%s\n' "${label}"
    printf '%s\n' "$hits"
    fail=1
  fi
}

# Patterns are split so this script does not contain the literal it searches for.
report "Email address found. Keep addresses out of the repository." \
  '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'
report "Private key material found." \
  "$(printf '%s%s%s%s' '-----BE' 'GIN [A-Z ]*PRI' 'VATE KE' 'Y-----')"
report "Token-like string found." \
  "$(printf '%s%s|%s%s|%s%s|%s%s|%s%s' 'gh' 'p_' 'github_' 'pat_' 'AK' 'IA' 'sk_' 'live_' 'cf' 'ut_')"

if [ "$fail" -ne 0 ]; then
  echo "::error::Repository scan failed. Remove the reported material before merging."
  exit 1
fi

printf '%s\n' "Forbidden-content scan passed."
