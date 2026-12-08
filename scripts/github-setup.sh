#!/usr/bin/env bash
# Apply main-branch protection and the preview and production environments.
# A person runs this after CODEOWNERS names a real reviewer. It changes
# GitHub settings. It does not deploy the site and it does not print secrets.
set -euo pipefail

cd "$(dirname "$0")/.."

if [ "${I_UNDERSTAND:-}" != "1" ]; then
  printf '%s\n' "This script creates a ruleset and two GitHub environments."
  printf '%s\n' "Read the Protected main section of the README, replace the CODEOWNERS placeholder, then run:"
  printf '%s\n' "  I_UNDERSTAND=1 bash scripts/github-setup.sh"
  exit 1
fi

if ! command -v gh >/dev/null 2>&1; then
  printf '%s\n' "The gh command is required."
  exit 1
fi

if grep -q 'REPLACE_WITH_GITHUB_USERNAME' .github/CODEOWNERS; then
  printf '%s\n' "Replace REPLACE_WITH_GITHUB_USERNAME in .github/CODEOWNERS before protecting main."
  printf '%s\n' "Until that user exists, code-owner review cannot be satisfied."
  exit 1
fi

repo="$(gh repo view --json nameWithOwner --jq .nameWithOwner)"
printf '%s\n' "Repository: ${repo}"

ensure_environment() {
  local name="$1"
  local branch="$2"
  if gh api "/repos/${repo}/environments/${name}" >/dev/null 2>&1; then
    printf '%s\n' "Environment ${name} already exists. Leaving its reviewers and branch policy unchanged."
    return 0
  fi
  printf '%s\n' "Creating environment ${name}, limited to branch ${branch}."
  gh api --method PUT \
    -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2026-03-10" \
    "/repos/${repo}/environments/${name}" \
    --input - <<EOF
{
  "wait_timer": 0,
  "reviewers": [],
  "deployment_branch_policy": {
    "protected_branches": false,
    "custom_branch_policies": true
  }
}
EOF
  gh api --method POST \
    -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2026-03-10" \
    "/repos/${repo}/environments/${name}/deployment-branch-policies" \
    --input - <<EOF
{"name":"${branch}"}
EOF
}

ensure_ruleset() {
  local name="$1"
  local file="$2"
  local existing
  existing="$(gh api "/repos/${repo}/rulesets" --jq ".[] | select(.name==\"${name}\") | .id")"
  if [ -n "$existing" ]; then
    printf '%s\n' "Ruleset ${name} already exists. Not creating a duplicate."
    return 0
  fi
  printf '%s\n' "Creating ruleset ${name}."
  gh api --method POST \
    -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2026-03-10" \
    "/repos/${repo}/rulesets" \
    --input "$file" >/dev/null
}

ensure_environment "preview" "preview"
ensure_environment "production" "main"
ensure_ruleset "protect-main" ".github/rulesets/protect-main.json"

if [ "${SKIP_PREVIEW_RULESET:-}" = "1" ]; then
  printf '%s\n' "Skipped the preview ruleset because SKIP_PREVIEW_RULESET=1."
else
  ensure_ruleset "protect-preview" ".github/rulesets/protect-preview.json"
fi

printf '%s\n' ""
printf '%s\n' "Main now requires a pull request, one code-owner approval, resolved conversations, and the build check."
printf '%s\n' "Repository admins can bypass for pull requests only; nobody can push straight to main."
printf '%s\n' "Preview can still receive direct pushes. Force-push and deletion are blocked for everyone, admins included."
printf '%s\n' "The production environment has no required reviewer yet. Add one in"
printf '%s\n' "Settings, Environments, production, if a person should approve the deploy itself."
printf '%s\n' "Do not add required reviewers to the preview environment. The site bot must be able to deploy preview without a click."
printf '%s\n' "If creating the ruleset fails on a private personal repository, GitHub Pro, Team, or a public repository is required for rulesets."
