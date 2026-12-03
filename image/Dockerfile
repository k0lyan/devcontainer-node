# Shared devcontainer base image: ghcr.io/k0lyan/devcontainer (built by .github/workflows/image.yml,
# amd64 + arm64). Projects use it directly (`image:` in compose.yml) or extend it (`FROM` in their own
# .devcontainer/Dockerfile) for project-specific tools (postgres client, Ansible, Playwright browsers …).
ARG NODE_VERSION=24
FROM node:${NODE_VERSION}-bookworm

# git/gh for the workflow, Chromium + fonts for Playwright / Puppeteer / chrome-devtools MCP
RUN apt-get update && apt-get install -y --no-install-recommends \
      git curl ca-certificates gnupg unzip jq procps less openssh-client \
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
    TURBO_TELEMETRY_DISABLED=1 \
    DO_NOT_TRACK=1

# corepack: pnpm (and yarn berry) on demand, pinned by package.json#packageManager; yarn v1 ships with the image.
# Volume mount points pre-created so named volumes start out owned by `node`.
RUN corepack enable \
    && mkdir -p /workspace/node_modules /home/node/.claude /home/node/.cache/yarn /home/node/.local/share/pnpm/store \
    && chown -R node:node /workspace /home/node

USER node
# Claude Code CLI for the terminal (the VS Code extension bundles its own); native install → ~/.local/bin
RUN curl -fsSL https://claude.ai/install.sh | bash && claude --version
WORKDIR /workspace
CMD ["sleep", "infinity"]
