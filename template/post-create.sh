#!/usr/bin/env bash
set -euo pipefail
cd /workspace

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

# project-specific setup (migrations, seeds, playwright install …) goes below

echo "✔ devcontainer ready"
