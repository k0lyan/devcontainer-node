#!/usr/bin/env bash
# Managed by github.com/k0lyan/devcontainer-node (scripts/host-auth.sh) — edit it there and rerun its install.sh.
# Runs on the HOST (devcontainer `initializeCommand`) before the container starts and writes .env.host
# (gitignored by `.env.*`), which compose.yml loads into the container. Never fails the container start:
# whatever is missing is reported and skipped. Project-agnostic: usage `host-auth.sh <project>`, where
# <project> names the ~/.devcontainer-claude/<project> dir that compose.yml mounts as ~/.claude.
#  - GH_TOKEN: the host git's github.com credential (Keychain, gh, whatever the host uses). Inside, git
#    authenticates via `gh auth git-credential`, which reads GH_TOKEN.
#  - GIT_{AUTHOR,COMMITTER}_{NAME,EMAIL}: the host's commit identity (the container has no ~/.gitconfig).
#  - CLAUDE_CODE_OAUTH_TOKEN: the host's long-lived Claude Code token, from the host env or
#    ~/.devcontainer-claude/oauth-token (create once on the host: `claude setup-token`, paste the token
#    into that file). A long-lived token instead of copying the host's ~/.claude/.credentials.json /
#    Keychain login: that login's refresh token rotates, so whichever side refreshed first would log the
#    other one out.
set -uo pipefail
cd "$(dirname "$0")"

project=${1:-$(basename "$(cd .. && pwd)")}
claude_home="$HOME/.devcontainer-claude"
claude_dir="$claude_home/$project"   # bind-mounted as the container's ~/.claude (CLAUDE_CONFIG_DIR)

token=$(printf 'protocol=https\nhost=github.com\n\n' \
  | GIT_TERMINAL_PROMPT=0 GIT_ASKPASS=/bin/false SSH_ASKPASS=/bin/false git credential fill 2>/dev/null \
  | sed -n 's/^password=//p')

name=$(git config --get user.name 2>/dev/null | tr -d '\r\n')
email=$(git config --get user.email 2>/dev/null | tr -d '\r\n')

claude_token=${CLAUDE_CODE_OAUTH_TOKEN:-}
if [ -z "$claude_token" ] && [ -r "$claude_home/oauth-token" ]; then
  claude_token=$(tr -d ' \t\r\n' < "$claude_home/oauth-token")
fi

umask 077
: > .env.host
if [ -n "$token" ]; then
  printf 'GH_TOKEN=%s\n' "$token" >> .env.host
else
  echo "host-auth: no github.com credential on the host; git push inside the container won't authenticate" >&2
fi
if [ -n "$name" ] && [ -n "$email" ]; then
  printf 'GIT_AUTHOR_NAME=%s\nGIT_COMMITTER_NAME=%s\nGIT_AUTHOR_EMAIL=%s\nGIT_COMMITTER_EMAIL=%s\n' \
    "$name" "$name" "$email" "$email" >> .env.host
else
  echo "host-auth: no git user.name/user.email on the host; commits inside the container will fail" >&2
fi

# Create the mount source as the host user — a missing one is created by Docker as root on Linux,
# and Claude in the container then can't write its config.
mkdir -p "$claude_dir"
if [ -n "$claude_token" ]; then
  printf 'CLAUDE_CODE_OAUTH_TOKEN=%s\n' "$claude_token" >> .env.host
  # an env token skips the login but not the first-run wizard (theme + "log in"): mark onboarding done,
  # also in a config the container's Claude already created without it
  cfg="$claude_dir/.claude.json"
  if [ ! -s "$cfg" ]; then
    printf '{"hasCompletedOnboarding":true}\n' > "$cfg"
  elif ! grep -q '"hasCompletedOnboarding": *true' "$cfg"; then
    if command -v jq >/dev/null; then
      jq '.hasCompletedOnboarding = true' "$cfg" > "$cfg.tmp" && mv "$cfg.tmp" "$cfg"
    elif command -v python3 >/dev/null; then
      python3 -c 'import json,sys; p=sys.argv[1]; d=json.load(open(p)); d["hasCompletedOnboarding"]=True; json.dump(d,open(p,"w"),indent=2)' "$cfg"
    else
      echo "host-auth: neither jq nor python3 on the host; set \"hasCompletedOnboarding\": true in $cfg by hand" >&2
    fi
  fi
else
  echo "host-auth: no Claude Code token on the host; run \`claude setup-token\` on the host and save the token to $claude_home/oauth-token (or log in inside the container)" >&2
fi
exit 0
