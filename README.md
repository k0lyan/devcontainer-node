# devcontainer-node

Shared dev container setup for Node projects (VS Code Dev Containers + docker compose):

- **`image/`**: the base image `ghcr.io/k0lyan/devcontainer-node`, built for amd64 and arm64 by [`.github/workflows/image.yml`](.github/workflows/image.yml). Projects use the major version, `:1` (see [Versions](#versions)). It contains:
  - Node (24 by default) with yarn v1, plus pnpm through corepack
  - git, and gh set up as git's GitHub credential helper
  - the Claude Code command-line tool
  - Chromium and fonts
  - passwordless `sudo` for `node` (dev-only image)
  - `psql`, and `pipx` with `install-ansible`: in a project's Dockerfile, `RUN install-ansible ansible.posix community.general` installs ansible-core plus those Galaxy collections, retrying Galaxy's transient failures
  - `devcontainer-init`: the shared post-create. It claims a fresh `node_modules` volume, carries Claude history over from the old `/workspace` path, installs dependencies with the lockfile's package manager and installs the Playwright browser for the project's version
  - **`devcontainer.metadata`**: the shared part of every devcontainer.json, carried by the image and by images built `FROM` it. The Dev Containers extension merges it under the project's own devcontainer.json: `remoteUser: node`, no auto-forwarded ports, the ESLint/Prettier/Claude Code extensions with format-on-save, and `postCreateCommand: devcontainer-init`. Extensions are added together, the project's settings win key by key, and the image's `devcontainer-init` runs before the project's own `postCreateCommand`
  - Playwright: system libraries plus Chromium's headless shell in `/ms-playwright` (`PLAYWRIGHT_VERSION` build arg), which is enough for headless test runs. `devcontainer-init` reruns `playwright install --only-shell chromium` for the project's version; that only downloads when the browser revisions differ. Headed runs (`--headed`, `--ui`) need `playwright install chromium`. WebKit needs `playwright install webkit`, plus `playwright install-deps webkit` as root in the project's Dockerfile.
- **`managed/`**: files `install.sh` writes into every project's `.devcontainer/` and overwrites on every run. Edit them here, never in a project:
  - `host-auth.sh`: runs on the host as the devcontainer `initializeCommand` and writes `.devcontainer/.env.host`, which compose loads into the container. That file holds:
    - `GH_TOKEN`: the host git's github.com credential, so git push and gh work inside the container
    - your git commit name and email
    - `CLAUDE_CODE_OAUTH_TOKEN`: a long-lived Claude Code token, if one is set up (see below)
  - `compose.base.yml`: the shared part of the dev stack. It names the stack `<name>-dev` and mounts the code at `/workspaces/<name>`, so VS Code's title bar, Explorer and Open Recent show the project's name. It also sets up the `node_modules`, package-cache and pnpm-store volumes, the Claude settings mount, `.env.host`, `TZ` and `host.docker.internal`, and routes `<name>.localhost` → port 5173 through the shared Traefik.
- **`template/`**: a starter `devcontainer.json` and `compose.yml`, created only when they are missing. After that the project owns them.

## Use in a project

```sh
./install.sh ~/Documents/Projects/<project> [<name>]
```

The name defaults to `"name"` in the project's devcontainer.json, or else to the folder name. Rerun `install.sh` in every project after changing `managed/`.

A project's `.devcontainer/` then holds only what is its own:

- **`devcontainer.json`**: name, `"dockerComposeFile": ["compose.base.yml", "compose.yml"]`, workspace folder, `initializeCommand`. It also holds the project's own extensions, settings and ports, and a `postCreateCommand` if the project has setup steps.
- **`compose.yml`**: merged over `compose.base.yml`. It holds `image:` or `build: .`, ports, environment, `depends_on` and extra services (postgres, redis …). To change the Traefik port, override `traefik.http.services.<name>.loadbalancer.server.port`; for more hostnames, add routers, each with its own `.service=`. By hand: `docker compose -f .devcontainer/compose.base.yml -f .devcontainer/compose.yml …`.
- **`post-create.sh`** (optional): setup that runs after `devcontainer-init` (migrations, seeds …). Don't call `devcontainer-init` from it: the image already runs it.
- **`Dockerfile`** (optional): project-specific tools, starting `FROM ghcr.io/k0lyan/devcontainer-node:1`. In compose.yml, use `build: .` instead of `image:`.

Projects on this setup: alamed, furniture-constructor, kadr, osm, pattayaspa. asylmal (a Java umbrella on another base image) uses only `host-auth.sh`.

## Versions

The image is versioned by release tags `vX.Y.Z`. Projects pin the **major**, `:1`, in `compose.yml` (`image:`) or in their Dockerfile (`FROM`). That way fixes reach every project, and breaking changes reach none until it moves.

| Tag | Published by | Moves? |
|---|---|---|
| `1.2.3` | pushing the release tag `v1.2.3` | never: a rollback point |
| `1.2`, `1`, `latest` | the release, then the monthly rebuild (or a manual run) of the newest release, which picks up base-image, apt and Claude Code updates | yes |
| `main`, `sha-<short>` | every push to `main` that touches `image/` | yes: for trying a change out (`image: …:main`) before releasing it |

`latest` is the newest release; no project should use it.

- **Fix or addition** (a new tool, a `devcontainer-init` fix, a new extension): bump the minor or patch version, `git tag v1.3.0 && git push origin v1.3.0`. Projects get it with their next `docker pull ghcr.io/k0lyan/devcontainer-node:1` (plus Rebuild Container, or rebuilding a project Dockerfile with `--pull`).
- **Breaking change** (a new Node major; renaming or removing something projects rely on, such as `devcontainer-init`, `install-ansible`, the metadata's `postCreateCommand` or the paths and volumes `compose.base.yml` expects): bump the major version. Change the tag in `template/compose.yml` too, since `install.sh` reads the current major from there. Then move each project in one commit: change its `:1` to `:2` and rerun `install.sh`, so its files and its image always match. When a project still names another major, `install.sh` warns.
- The monthly rebuild only refreshes the newest release. An older major stops getting updates once a newer one is out.

## One-time host setup

- **Pull access:** none needed: the image is public.
- **Claude login:** run `claude setup-token` and save the token to `~/.devcontainer-claude/oauth-token`. Every container then starts logged in. Without it, log in once inside each container.
- **Claude settings:** each project's history and settings are kept on the host in `~/.devcontainer-claude/<name>`.
- **Docker MTU behind a VPN:** if downloads inside containers or builds reset or time out while the host is fine, the VPN tunnel's MTU is lower than Docker's 1500. Set `"mtu"` and `"default-network-opts": {"bridge": {"com.docker.network.driver.mtu": "<tunnel mtu>"}}` in `/etc/docker/daemon.json` and restart Docker, or build with `--network=host`.
- **Portless URLs:** for `<name>.localhost`, run the shared Traefik on the host (Traefik v3, Docker provider, `traefik` network).
