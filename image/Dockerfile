# Shared devcontainer base image: ghcr.io/k0lyan/devcontainer-node:<major>, built from release tags by
# .github/workflows/image.yml (amd64 + arm64). A breaking change here needs a new major (README «Versions»).
# Projects use it directly (`image:` in compose.yml) or extend it (`FROM` in their own .devcontainer/Dockerfile)
# for project-specific tools (ffmpeg, extra fonts, Ansible via install-ansible …).
ARG NODE_VERSION=24
FROM node:${NODE_VERSION}-bookworm

# git/gh for the workflow, system Chromium + fonts for Puppeteer / chrome-devtools MCP, psql for the projects'
# postgres services, pipx for Python CLIs (install-ansible)
RUN apt-get update && apt-get install -y --no-install-recommends \
      git curl ca-certificates gnupg unzip jq procps less openssh-client sudo postgresql-client pipx \
      chromium fonts-liberation fonts-dejavu-core fonts-noto-color-emoji \
      libnss3 libatk-bridge2.0-0 libdrm2 libxkbcommon0 libgbm1 libasound2 libxshmfence1 \
    && curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg -o /usr/share/keyrings/githubcli-archive-keyring.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" > /etc/apt/sources.list.d/github-cli.list \
    && apt-get update && apt-get install -y --no-install-recommends gh \
    && rm -rf /var/lib/apt/lists/*

# git over HTTPS to github.com authenticates via gh, which reads GH_TOKEN — passed in from the host's
# git credential by host-auth.sh (initializeCommand → .env.host → compose env_file). Editor-independent.
RUN git config --system credential.https://github.com.helper '' \
    && git config --system --add credential.https://github.com.helper '!/usr/bin/gh auth git-credential'

# GIT_OPTIONAL_LOCKS=0: the workspace is shared with the host (host git, editors); keeps background
# `git status` from taking .git/index.lock, which otherwise races and leaves «index.lock: File exists».
# CLAUDE_CONFIG_DIR: the host's ~/.devcontainer-claude/<project> is bind-mounted there (see template/compose.yml).
ENV LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    GIT_OPTIONAL_LOCKS=0 \
    CLAUDE_CONFIG_DIR=/home/node/.claude \
    PNPM_HOME=/home/node/.local/share/pnpm \
    PATH=/home/node/.local/bin:/home/node/.local/share/pnpm:$PATH \
    COREPACK_ENABLE_DOWNLOAD_PROMPT=0 \
    PUPPETEER_SKIP_DOWNLOAD=1 \
    PUPPETEER_EXECUTABLE_PATH=/usr/bin/chromium \
    PLAYWRIGHT_BROWSERS_PATH=/ms-playwright \
    TURBO_TELEMETRY_DISABLED=1 \
    DO_NOT_TRACK=1

# Playwright e2e: system libs as root here, the browser as `node` below. Only Chromium's headless shell
# (~280 MB) — what headless test runs launch; full Chromium (headed/--ui, ~410 MB) and WebKit (~280 MB +
# GStreamer libs) aren't used by any project, install them per project if one needs them. Browsers live in
# PLAYWRIGHT_BROWSERS_PATH=/ms-playwright, outside ~/.cache, so the projects' cache volume can't hide or
# stale them. A project on another @playwright/test version re-runs the install in its post-create
# (a no-op when the browser revisions match).
ARG PLAYWRIGHT_VERSION=1.65.2
RUN npx -y playwright@${PLAYWRIGHT_VERSION} install-deps chromium \
    && rm -rf /var/lib/apt/lists/* /root/.npm

# corepack: pnpm (and yarn berry) on demand, pinned by package.json#packageManager; yarn v1 ships with the image.
# Volume mount points pre-created so named volumes start out owned by `node`. Projects live in
# /workspaces/<name> (the folder name is what VS Code shows); their node_modules volume can't be
# pre-created here, so post-create claims it with the passwordless sudo below (dev-only image).
# /workspace/node_modules: the old /workspace layout, until every project has moved.
RUN corepack enable \
    && echo 'node ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/node && chmod 0440 /etc/sudoers.d/node \
    && mkdir -p /workspaces /workspace/node_modules /home/node/.claude /home/node/.cache/yarn /home/node/.local/share/pnpm/store /ms-playwright \
    && chown -R node:node /workspaces /workspace /home/node /ms-playwright

# devcontainer-init: the shared post-create (node_modules volume, Claude history, deps, Playwright), run by
# the metadata below. install-ansible: `RUN install-ansible <collections…>` in a project's Dockerfile.
COPY --chmod=755 devcontainer-init install-ansible /usr/local/bin/

# The shared part of every project's devcontainer.json, carried by the image (and by images built FROM it):
# the Dev Containers extension merges it under the project's own devcontainer.json — extensions are added
# together, the project's settings win key by key, and this postCreateCommand runs before the project's.
LABEL devcontainer.metadata='[{ \
  "remoteUser": "node", \
  "postCreateCommand": "devcontainer-init", \
  "otherPortsAttributes": { "onAutoForward": "ignore" }, \
  "customizations": { "vscode": { \
    "extensions": ["dbaeumer.vscode-eslint", "esbenp.prettier-vscode", "Anthropic.claude-code"], \
    "settings": { \
      "editor.formatOnSave": true, \
      "editor.defaultFormatter": "esbenp.prettier-vscode", \
      "typescript.tsdk": "node_modules/typescript/lib" \
    } \
  } } \
}]'

USER node
RUN npx -y playwright@${PLAYWRIGHT_VERSION} install --only-shell chromium \
    && rm -rf /home/node/.npm
# Claude Code CLI for the terminal (the VS Code extension bundles its own); native install → ~/.local/bin
RUN curl -fsSL https://claude.ai/install.sh | bash && claude --version
WORKDIR /workspaces
CMD ["sleep", "infinity"]
