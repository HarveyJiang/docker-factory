# syntax=docker/dockerfile:1.6
# OpenChamber 统一单镜像（开发/运行全功能版）：
# oven/bun:1.4.5 + 系统工具链/Java/Maven/Python/Node/gh + 源码构建。
# 依靠 BuildKit 的 --mount=type=cache，日常依赖安装和 vite 构建秒级命中缓存。

FROM oven/bun:1.4.5 AS base
WORKDIR /app

# Manifests 阶段：只复制各 workspace 的 package.json 以利用层缓存
FROM base AS manifests
WORKDIR /app
COPY package.json bun.lock ./
COPY bun-patches ./bun-patches
COPY packages/ui/package.json ./packages/ui/
COPY packages/web/package.json ./packages/web/
COPY packages/electron/package.json ./packages/electron/
COPY packages/vscode/package.json ./packages/vscode/
COPY packages/mobile/package.json ./packages/mobile/
COPY packages/sdk/package.json ./packages/sdk/
COPY packages/account-core/package.json ./packages/account-core/

# Deps：全量依赖（--ignore-scripts 避免 postinstall 报错，后续在 builder 显式 build）
FROM manifests AS deps
WORKDIR /app
RUN bun install --frozen-lockfile --ignore-scripts

# Prod-deps：剥离非生产依赖及多余平台的原生二进制，缩减体积
FROM manifests AS prod-deps
WORKDIR /app
RUN bun install --frozen-lockfile --ignore-scripts --production \
  && rm -rf \
    node_modules/onnxruntime-node \
    node_modules/onnxruntime-web \
    node_modules/onnxruntime-common \
    node_modules/onnx-proto \
    node_modules/@xenova \
    node_modules/sherpa-onnx-node \
    node_modules/sherpa-onnx-linux-arm64 \
    node_modules/@napi-rs/canvas-linux-arm64-musl \
    node_modules/.bun/install/cache/onnxruntime-node@* \
    node_modules/.bun/install/cache/onnxruntime-web@* \
    node_modules/.bun/install/cache/onnxruntime-common@* \
    node_modules/.bun/install/cache/onnx-proto@* \
    node_modules/.bun/install/cache/@xenova+* \
    node_modules/.bun/install/cache/sherpa-onnx-node@* \
    node_modules/.bun/install/cache/sherpa-onnx-linux-arm64@* \
    node_modules/.bun/install/cache/@napi-rs+canvas-linux-arm64-musl@* \
    node_modules/.bun/@napi-rs+canvas-linux-arm64-musl@* \
  && rm -rf \
    node_modules/.bun/7zip-bin@*/node_modules/7zip-bin/mac \
    node_modules/.bun/7zip-bin@*/node_modules/7zip-bin/win \
    node_modules/.bun/7zip-bin@*/node_modules/7zip-bin/linux/ia32 \
    node_modules/.bun/7zip-bin@*/node_modules/7zip-bin/linux/x64 \
    node_modules/.bun/7zip-bin@*/node_modules/7zip-bin/linux/arm \
    node_modules/.bun/node-pty@*/node_modules/node-pty/prebuilds/win32-x64 \
    node_modules/.bun/node-pty@*/node_modules/node-pty/prebuilds/win32-arm64 \
    node_modules/.bun/node-pty@*/node_modules/node-pty/prebuilds/darwin-arm64 \
    node_modules/.bun/node-pty@*/node_modules/node-pty/prebuilds/darwin-x64 \
    node_modules/.bun/node-pty@*/node_modules/node-pty/prebuilds/linux-x64 \
  && find node_modules/.bun/sql.js@* -name '*debug*' -delete 2>/dev/null || true

# Builder：在宿主机架构上编译
FROM --platform=$BUILDPLATFORM deps AS builder
WORKDIR /app
COPY . .

COPY limit-i18n.mjs /tmp/limit-i18n.mjs
RUN bun /tmp/limit-i18n.mjs

RUN bun run --cwd packages/sdk build \
  && find packages/sdk/dist -name '*.d.ts' -delete

COPY patch-tsconfig.mjs /tmp/patch-tsconfig.mjs
RUN bun /tmp/patch-tsconfig.mjs
RUN --mount=type=cache,target=/root/.cache \
    --mount=type=cache,target=/app/node_modules/.cache \
    --mount=type=cache,target=/app/packages/web/node_modules/.vite \
    bun run build:web \
  && find packages/web/build -name '*.d.ts' -delete \
  && find packages/web/build -name '*.map' -delete

# ---------- 运行时: 完整开发环境镜像 ----------
FROM oven/bun:1.4.5 AS runtime
WORKDIR /home/openchamber

# 加载 versions.env 里的版本参数
ARG NODE_VERSION=v24.19.0
ARG OPENCODE_VERSION=2.5.1
ARG WRANGLER_VERSION=4.173.1
ARG PNPM_VERSION=12.29.0
ARG YARN_VERSION=1.22.22
ARG TYPESCRIPT_VERSION=7.0.2

# 1. 系统包 + Java 21 LTS + Maven + Python
RUN apt-get update && apt-get install -y --no-install-recommends \
  bash bzip2 build-essential ca-certificates curl git git-lfs jq less \
  openssh-client pkg-config python3 python3-dev python3-pip python3-requests python3-venv \
  libssl-dev tzdata unzip wget xz-utils zip zstd \
  openjdk-21-jdk-headless maven \
  && java -version && mvn -version \
  && rm -rf /var/lib/apt/lists/* \
  && apt-get clean \
  && rm -rf /var/cache/apt/archives/*.deb \
  && find /usr/share/locale -mindepth 1 -maxdepth 1 -type d ! -name 'en*' ! -name 'zh*' -exec rm -rf {} + \
  && rm -rf /usr/share/doc/* /usr/share/man/* /usr/share/info/*

# 2. GitHub CLI
RUN curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
    | dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg \
  && chmod go+r /usr/share/keyrings/githubcli-archive-keyring.gpg \
  && echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" > /etc/apt/sources.list.d/github-cli.list \
  && apt-get update && apt-get install -y --no-install-recommends gh \
  && rm -rf /var/lib/apt/lists/* \
  && apt-get clean \
  && rm -rf /var/cache/apt/archives/*.deb

# 3. Node.js
RUN node_arch="$(case "$(dpkg --print-architecture)" in amd64) echo x64;; arm64) echo arm64;; esac)" \
  && curl -fsSL -o /tmp/node.tar.gz "https://nodejs.org/dist/${NODE_VERSION}/node-${NODE_VERSION}-linux-${node_arch}.tar.gz" \
  && tar -xzf /tmp/node.tar.gz -C /usr/local --strip-components=1 \
  && rm -f /tmp/node.tar.gz \
  && rm -rf /usr/local/include \
  && node --version && npm --version

ENV TZ=Asia/Shanghai
RUN ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime \
  && echo "Asia/Shanghai" > /etc/timezone

RUN userdel bun \
  && groupadd -g 1000 openchamber \
  && useradd -u 1000 -g 1000 -m -s /bin/bash openchamber \
  && chown -R openchamber:openchamber /home/openchamber

USER openchamber

ENV NPM_CONFIG_PREFIX=/home/openchamber/.npm-global
ENV PATH=${NPM_CONFIG_PREFIX}/bin:${PATH}
ENV WRANGLER_CACHE_DIR=/home/openchamber/.config/.wrangler/cache
ENV NODE_ENV=production
ENV LANG=C.UTF-8

# 全局 CLI pin
RUN npm config set prefix /home/openchamber/.npm-global \
  && mkdir -p /home/openchamber/.npm-global /home/openchamber/.local /home/openchamber/.config /home/openchamber/.ssh \
  && npm install -g --cache /tmp/npm-cache \
    @opencode/cli@${OPENCODE_VERSION} \
    wrangler@${WRANGLER_VERSION} \
    pnpm@${PNPM_VERSION} \
    yarn@${YARN_VERSION} \
    typescript@${TYPESCRIPT_VERSION} \
  && find /home/openchamber/.npm-global/lib/node_modules/@opencode/cli/node_modules/@opencode \
    -mindepth 1 -maxdepth 1 -type d ! -name "cli-linux-arm64" -exec rm -rf {} + \
  && rm -rf /tmp/npm-cache /home/openchamber/.npm

COPY scripts/docker-entrypoint.sh /home/openchamber/openchamber-entrypoint.sh

COPY --from=prod-deps /app/node_modules ./node_modules
COPY --from=prod-deps /app/packages/web/node_modules ./packages/web/node_modules
COPY --from=builder /app/package.json ./package.json
COPY --from=builder /app/packages/web/package.json ./packages/web/package.json
COPY --from=builder /app/packages/web/build ./packages/web/build
COPY --from=builder /app/packages/web/dist ./packages/web/dist
COPY --from=builder /app/packages/sdk/package.json ./packages/sdk/package.json
COPY --from=builder /app/packages/sdk/dist ./packages/sdk/dist

EXPOSE 3000
ENTRYPOINT ["sh", "/home/openchamber/openchamber-entrypoint.sh"]
