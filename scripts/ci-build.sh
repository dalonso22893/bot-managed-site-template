#!/usr/bin/env bash
# Build the site into dist/. Override the command with the BUILD_COMMAND
# repository variable. The output directory stays dist/.
set -euo pipefail

cd "$(dirname "$0")/.."

if [ -n "${BUILD_COMMAND:-}" ]; then
  printf '%s\n' "Build: using repository variable BUILD_COMMAND."
  bash -euo pipefail -c "$BUILD_COMMAND"
else
  printf '%s\n' "Build: npm run build (copies site/ to dist/)."
  npm run build
fi

if [ ! -s dist/index.html ]; then
  echo "::error::The build did not write dist/index.html. Point the build command at dist/."
  exit 1
fi
