#!/usr/bin/env bash
# Sets up or updates a project's .devcontainer from this repo.
#   ./install.sh <project-dir> [<name>]      name defaults to the project dir's basename
# - host-auth.sh: always copied (overwritten) — it's the shared part, edit it here, not in projects.
# - template/*:   copied only when missing, with __NAME__ replaced — after that, the project owns them.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
target=${1:?usage: install.sh <project-dir> [<name>]}
target=$(cd "$target" && pwd)
name=${2:-$(basename "$target")}
case $name in *[!a-z0-9-]*) echo "name must be lowercase letters, digits, dashes: $name" >&2; exit 1 ;; esac

dest="$target/.devcontainer"
mkdir -p "$dest"

cp "$here/scripts/host-auth.sh" "$dest/host-auth.sh"
echo "updated  .devcontainer/host-auth.sh"

for f in "$here"/template/*; do
  base=$(basename "$f")
  if [ -e "$dest/$base" ]; then
    echo "kept     .devcontainer/$base"
  else
    sed "s/__NAME__/$name/g" "$f" > "$dest/$base"
    echo "created  .devcontainer/$base"
  fi
done

# host-auth.sh writes secrets to .devcontainer/.env.host
if ! git -C "$target" check-ignore -q .devcontainer/.env.host 2>/dev/null; then
  printf '\n# devcontainer: host credentials written by host-auth.sh\n.devcontainer/.env.host\n' >> "$target/.gitignore"
  echo "added    .devcontainer/.env.host to .gitignore"
fi
