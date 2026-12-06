# devcontainer-node

Shared dev container setup for Node projects (VS Code Dev Containers + docker compose):

- **`image/`**: the base image `ghcr.io/k0lyan/devcontainer-node`, built for amd64 and arm64 by [`.github/workflows/image.yml`](.github/workflows/image.yml). It is rebuilt on every push to `image/` and once a month. It contains:
  - Node (24 by default) with yarn v1, plus pnpm through corepack
  - git, and gh set up as git's GitHub credential helper
  - the Claude Code command-line tool
  - Chromium and fonts
  - passwordless `sudo` for `node` (dev-only image)
  - `devcontainer-init`: the shared first step of every project's `post-create.sh` — claims a fresh `node_modules` volume, carries Claude history over from the old `/workspace` path, installs dependencies with the lockfile's package manager and the Playwright browser for the project's version
  - Playwright: system libraries plus Chromium's headless shell in `/ms-playwright` (`PLAYWRIGHT_VERSION` build arg) — enough for headless test runs. A project on another Playwright version runs `playwright install --only-shell chromium` in its `post-create.sh`; that only downloads when the browser revisions differ. Headed runs (`--headed`, `--ui`) need `playwright install chromium`; WebKit needs `playwright install webkit` plus `playwright install-deps webkit` as root in the project's Dockerfile.
- **`scripts/host-auth.sh`**: runs on the host as the devcontainer `initializeCommand` and writes `.devcontainer/.env.host`, which compose loads into the container. That file holds:
  - `GH_TOKEN`: the host git's github.com credential, so git push and gh work inside the container
  - your git commit name and email
  - `CLAUDE_CODE_OAUTH_TOKEN`: a long-lived Claude Code token, if one is set up (see below)
- **`template/`**: a starter `.devcontainer/` (devcontainer.json, compose.yml, post-create.sh). The code is mounted at `/workspaces/<name>`, so VS Code's title bar, Explorer and Open Recent show the project's name; `node_modules` is a named volume.

## Use in a project

```sh
./install.sh ~/Documents/Projects/<project> [<name>]
```

- **`host-auth.sh`** is always overwritten, so rerun `install.sh` after changing it here.
- **Template files** are only created when they are missing. After that the project owns them: add services, ports and extensions there.
- **Project-specific tools** go in the project's own `.devcontainer/Dockerfile`, starting `FROM ghcr.io/k0lyan/devcontainer-node:latest`. In its compose file, replace `image:` with `build: .`.

## One-time host setup

- **Pull access:** none needed: the image is public.
- **Claude login:** run `claude setup-token` and save the token to `~/.devcontainer-claude/oauth-token`. Every container then starts logged in. Without it, log in once inside each container.
- **Claude settings:** each project's history and settings are kept on the host in `~/.devcontainer-claude/<name>`.
- **Docker MTU behind a VPN:** if downloads inside containers or builds reset or time out while the host is fine, the VPN tunnel's MTU is lower than Docker's 1500. Set `"mtu"` and `"default-network-opts": {"bridge": {"com.docker.network.driver.mtu": "<tunnel mtu>"}}` in `/etc/docker/daemon.json` and restart Docker, or build with `--network=host`.
- **Portless URLs:** for `<name>.localhost`, run the shared Traefik on the host (Traefik v3, Docker provider, `traefik` network).
