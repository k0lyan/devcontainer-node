#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

# a new node_modules volume mounted at /workspaces/<name> starts out owned by root
[ -O node_modules ] || sudo chown node:node node_modules

# install with whichever package manager the lockfile belongs to
if [ -f pnpm-lock.yaml ]; then
  pnpm install --frozen-lockfile || pnpm install
elif [ -f yarn.lock ]; then
  yarn install --frozen-lockfile || yarn install
elif [ -f package-lock.json ]; then
  npm ci || npm install
elif [ -f package.json ]; then
  npm install
fi

# Playwright browsers for the project's own @playwright/test version: the image has them for its
# PLAYWRIGHT_VERSION, so this only downloads when the revisions differ
# (matches the package dir or, with pnpm, its symlink — at the root or one workspace level down, e.g. apps/admin)
pw=$(find . -maxdepth 5 -name .pnpm -prune -o -path '*/node_modules/@playwright/test' -print -quit 2>/dev/null)
if [ -n "$pw" ]; then
  (cd "${pw%%/node_modules/*}" && npx --no-install playwright install --only-shell chromium)
fi

# project-specific setup (migrations, seeds …) goes below

echo "✔ devcontainer ready"
