#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

# shared steps from the base image: node_modules volume, Claude history, dependencies, Playwright browser
devcontainer-init

# project-specific setup (migrations, seeds …) goes below

echo "✔ devcontainer ready"
