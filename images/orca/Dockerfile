# Orca 服务端 + 开发工具链（单镜像，由 build-orca.yml 在 GitHub Actions 构建）。
# 底座选 trixie：Node 24、Python 3.13、Java 21 都能直接满足各项目要求。
# 注意：/home/orca 部署时会被挂载目录盖住，预装工具一律不放在那里。
FROM node:24-trixie-slim

ENV DEBIAN_FRONTEND=noninteractive
ENV LANG=C.UTF-8
ENV TZ=Asia/Shanghai

# 1. 系统包：基础工具 + 编译 + Python + Java/Maven + 网络/数据库排查
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl wget git git-lfs openssh-client rsync \
    build-essential pkg-config \
    python3 python3-dev python3-pip python3-venv \
    openjdk-21-jdk-headless maven \
    jq ripgrep less nano file patch procps tzdata \
    unzip zip xz-utils zstd \
    bind9-dnsutils iputils-ping default-mysql-client \
    && { command -v mysql || ln -s "$(command -v mariadb)" /usr/local/bin/mysql; } \
    && ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime \
    && rm -rf /var/lib/apt/lists/*

# 2. GitHub CLI：用官方 apt 源，Debian 自带的版本太旧
RUN mkdir -p -m 755 /etc/apt/keyrings && \
    curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg -o /etc/apt/keyrings/githubcli-archive-keyring.gpg && \
    chmod 644 /etc/apt/keyrings/githubcli-archive-keyring.gpg && \
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" > /etc/apt/sources.list.d/github-cli.list && \
    apt-get update && apt-get install -y --no-install-recommends gh && \
    rm -rf /var/lib/apt/lists/*

# 3. uv（Python 依赖与版本管理）、pnpm（会按项目的 packageManager 自动切换版本）
COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvx /usr/local/bin/
ARG PNPM_VERSION=12.29.0
RUN npm install -g --cache /tmp/npm-cache "pnpm@${PNPM_VERSION}" && rm -rf /tmp/npm-cache

# 4. Playwright 无头 Chromium（含系统依赖和中文字体）。版本要和项目里的 playwright 一致
ARG PLAYWRIGHT_VERSION=1.63.0
ENV PLAYWRIGHT_BROWSERS_PATH=/opt/ms-playwright
RUN npx -y --cache /tmp/npm-cache "playwright@${PLAYWRIGHT_VERSION}" install --with-deps --only-shell chromium && \
    rm -rf /tmp/npm-cache /var/lib/apt/lists/*

# 工作区仓库属主混有 root 和 uid 1000，避免 git dubious ownership 报错
RUN git config --system --add safe.directory '*'

# 5. Orca 服务端（ORCA_VERSION 为 release tag，如 v1.4.326）
ARG ORCA_VERSION
RUN arch=$(uname -m | sed 's/x86_64/x64/;s/aarch64/arm64/') && \
    base="https://github.com/stablyai/orca/releases/download/${ORCA_VERSION:?需要传入 ORCA_VERSION}" && \
    cd /tmp && \
    curl -fsSLO "$base/orca-server-linux-$arch.tar.gz" && \
    curl -fsSLO "$base/orca-server-sha256sums.txt" && \
    sha256sum --check --ignore-missing orca-server-sha256sums.txt && \
    mkdir -p /opt/orca-server && \
    tar -xzf "orca-server-linux-$arch.tar.gz" -C /opt/orca-server --strip-components=1 && \
    ln -s /opt/orca-server/bin/orca-ide /usr/local/bin/orca-ide && \
    rm -f "orca-server-linux-$arch.tar.gz" orca-server-sha256sums.txt

# 6. AI 编程 CLI：opencode2、Cursor、CodeBuddy
RUN export HOME=/opt/agent-cli && mkdir -p "$HOME" && \
    curl -fsSL https://opencode.ai/v2/install -o /tmp/opencode.sh && \
    bash /tmp/opencode.sh --no-modify-path && \
    curl -fsSL https://cursor.com/install -o /tmp/cursor.sh && \
    bash /tmp/cursor.sh && \
    npm install -g @tencent-ai/codebuddy-code && \
    ln -s "$HOME/.opencode/bin/opencode" "$HOME/.opencode/bin/opencode2" /usr/local/bin/ && \
    ln -s "$(readlink -f "$HOME/.local/bin/cursor-agent")" /usr/local/bin/cursor-agent && \
    ln -s cursor-agent /usr/local/bin/agent && \
    rm -rf /tmp/opencode.sh /tmp/cursor.sh "$HOME/.npm"

LABEL org.opencontainers.image.source=https://github.com/HarveyJiang/docker-factory

ENV HOME=/home/orca
ENV ORCA_USER_DATA_PATH=/home/orca/.orca
ENV ORCA_BIND_ADDRESS=0.0.0.0
ENV ORCA_PAIRING_ADDRESS=127.0.0.1
ENV ORCA_PORT=6768

WORKDIR /home/orca
EXPOSE 6768

ENTRYPOINT ["sh", "-c", "exec orca-ide serve --bind $ORCA_BIND_ADDRESS --pairing-address $ORCA_PAIRING_ADDRESS --port $ORCA_PORT --supervise"]
