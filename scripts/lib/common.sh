#!/usr/bin/env bash
# Shared helpers for deploy scripts. Source this file; do not execute it.
set -euo pipefail

repo_root() {
  cd "$(dirname "${BASH_SOURCE[0]}")/../.."
  pwd
}

note() {
  printf '%s\n' "$1"
}

die() {
  echo "::error::$1"
  exit 1
}

warn() {
  echo "::warning::$1"
}

require_secrets() {
  local missing=()
  local name
  for name in "$@"; do
    if [ -z "${!name:-}" ]; then
      missing+=("$name")
    fi
  done
  if [ "${#missing[@]}" -gt 0 ]; then
    die "Missing required configuration: ${missing[*]}. Set each one in the GitHub environment or repository settings named in the README. Values are not printed."
  fi
}

require_port() {
  local value="$1"
  local label="$2"
  if ! [[ "$value" =~ ^[0-9]+$ ]]; then
    die "${label} must be a number."
  fi
  if [ "$value" -lt 1 ] || [ "$value" -gt 65535 ]; then
    die "${label} must be between 1 and 65535."
  fi
}

require_token() {
  local value="$1"
  local label="$2"
  local pattern="$3"
  if ! [[ "$value" =~ $pattern ]]; then
    die "${label} contains characters this template refuses to pass to a shell command."
  fi
}

require_dest_path() {
  local value="$1"
  local label="$2"
  require_token "$value" "$label" '^/[A-Za-z0-9._/-]+$'
  if [ "$value" = "/" ] || [[ "$value" == *..* ]]; then
    die "${label} must be a specific directory, not / and not a path with .."
  fi
  case "$value" in
    /root|/home|/etc|/usr|/bin|/sbin|/var|/opt|/tmp|/boot)
      die "${label} is too broad. Use a directory that holds only this site."
      ;;
  esac
}

write_summary() {
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    printf '%s\n' "$1" >> "$GITHUB_STEP_SUMMARY"
  fi
}

# Production publishes only from GitHub Actions on main. A local flag is not
# enough: GITHUB_ACTIONS and GITHUB_REF are set by Actions itself.
require_production_github_context() {
  if [ "${GITHUB_ACTIONS:-}" != "true" ] || [ "${GITHUB_REF:-}" != "refs/heads/main" ]; then
    die "Refusing a production deploy. This script runs only in GitHub Actions on refs/heads/main."
  fi
}
