#!/usr/bin/env bash
# Sets up or updates a project's .devcontainer from this repo.
#   ./install.sh <project-dir> [<name>]
# <name> defaults to the "name" in the project's devcontainer.json, else the project dir's basename.
# - managed/*:  always written (overwritten), with __NAME__ replaced — the shared part, edit it here, not in projects.
# - template/*: copied only when missing, with __NAME__ replaced — after that, the project owns them.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
target=${1:?usage: install.sh <project-dir> [<name>]}
target=$(cd "$target" && pwd)
dest="$target/.devcontainer"
# a devcontainer.json not built on compose.base.yml (e.g. asylmal's) gets only the shared host-auth.sh
if [ -f "$dest/devcontainer.json" ] && ! grep -q 'compose\.base\.yml' "$dest/devcontainer.json"; then
  echo "$(basename "$target"):"
  cp "$here/managed/host-auth.sh" "$dest/host-auth.sh"
  echo "  updated  .devcontainer/host-auth.sh"
  echo "  skipped  the rest: devcontainer.json doesn't use compose.base.yml (list it in dockerComposeFile to adopt it)"
  exit 0
fi

name=${2:-}
if [ -z "$name" ] && [ -f "$dest/devcontainer.json" ]; then
  name=$(sed -n 's/^[[:space:]]*"name":[[:space:]]*"\([^"]*\)".*/\1/p' "$dest/devcontainer.json" | head -1)
fi
name=${name:-$(basename "$target")}
case $name in *[!a-z0-9-]*) echo "name must be lowercase letters, digits, dashes: $name" >&2; exit 1 ;; esac

mkdir -p "$dest"
echo "$name:"

for f in "$here"/managed/*; do
  base=$(basename "$f")
  sed "s/__NAME__/$name/g" "$f" > "$dest/$base"
  echo "  updated  .devcontainer/$base"
done

for f in "$here"/template/*; do
  base=$(basename "$f")
  if [ -e "$dest/$base" ]; then
    echo "  kept     .devcontainer/$base"
  else
    sed "s/__NAME__/$name/g" "$f" > "$dest/$base"
    echo "  created  .devcontainer/$base"
  fi
done

# the managed files above belong to the image major the template names (README «Versions»)
major=$(sed -n 's#.*ghcr\.io/k0lyan/devcontainer-node:\([^[:space:]`]*\).*#\1#p' "$here/template/compose.yml" | head -1)
{ grep -rnoE "ghcr\.io/k0lyan/devcontainer-node:[^[:space:]\`]+" "$dest" 2>/dev/null || true; } \
  | { grep -v ":$major\$" || true; } | while IFS= read -r hit; do
  echo "  WARNING  ${hit#"$target"/} — these files are for :$major; update the tag in the same commit" >&2
done

# host-auth.sh writes secrets to .devcontainer/.env.host
if ! git -C "$target" check-ignore -q .devcontainer/.env.host 2>/dev/null; then
  printf '\n# devcontainer: host credentials written by host-auth.sh\n.devcontainer/.env.host\n' >> "$target/.gitignore"
  echo "  added    .devcontainer/.env.host to .gitignore"
fi
