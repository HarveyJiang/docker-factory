# syntax=docker/dockerfile:1.6
# OpenChamber 应用层：FROM openchamber-base，只装依赖与编译产物
# 工具链升级走 images/openchamber/Dockerfile.base；本文件只跟上游代码。
# bun 1.4.5 对齐上游 packageManager bun@1.4.5

# ---------- 依赖安装（构建用，仍基于 oven/bun） ----------
FROM oven/bun:1.4.5 AS base
WORKDIR /app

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

FROM manifests AS deps
WORKDIR /app
RUN bun install --frozen-lockfile --ignore-scripts

# Runtime production deps only.
FROM manifests AS prod-deps
WORKDIR /app
RUN bun install --frozen-lockfile --ignore-scripts --production   && rm -rf     node_modules/onnxruntime-node     node_modules/onnxruntime-web     node_modules/onnxruntime-common     node_modules/onnx-proto     node_modules/@xenova     node_modules/sherpa-onnx-node     node_modules/sherpa-onnx-linux-arm64     node_modules/@napi-rs/canvas-linux-arm64-musl     node_modules/.bun/install/cache/onnxruntime-node@*     node_modules/.bun/install/cache/onnxruntime-web@*     node_modules/.bun/install/cache/onnxruntime-common@*     node_modules/.bun/install/cache/onnx-proto@*     node_modules/.bun/install/cache/@xenova+*     node_modules/.bun/install/cache/sherpa-onnx-node@*     node_modules/.bun/install/cache/sherpa-onnx-linux-arm64@*     node_modules/.bun/install/cache/@napi-rs+canvas-linux-arm64-musl@*     node_modules/.bun/@napi-rs+canvas-linux-arm64-musl@*   && rm -rf     node_modules/.bun/7zip-bin@*/node_modules/7zip-bin/mac     node_modules/.bun/7zip-bin@*/node_modules/7zip-bin/win     node_modules/.bun/7zip-bin@*/node_modules/7zip-bin/linux/ia32     node_modules/.bun/7zip-bin@*/node_modules/7zip-bin/linux/x64     node_modules/.bun/7zip-bin@*/node_modules/7zip-bin/linux/arm     node_modules/.bun/node-pty@*/node_modules/node-pty/prebuilds/win32-x64     node_modules/.bun/node-pty@*/node_modules/node-pty/prebuilds/win32-arm64     node_modules/.bun/node-pty@*/node_modules/node-pty/prebuilds/darwin-arm64     node_modules/.bun/node-pty@*/node_modules/node-pty/prebuilds/darwin-x64     node_modules/.bun/node-pty@*/node_modules/node-pty/prebuilds/linux-x64   && find node_modules/.bun/sql.js@* -name '*debug*' -delete 2>/dev/null || true

# Builder：在 BUILDPLATFORM 编译一次；vite/server 输出跨平台
FROM --platform=$BUILDPLATFORM deps AS builder
WORKDIR /app
COPY . .

COPY limit-i18n.mjs /tmp/limit-i18n.mjs
RUN bun /tmp/limit-i18n.mjs

# sdk：--ignore-scripts 跳过了 root postinstall，需显式构建
RUN bun run --cwd packages/sdk build   && find packages/sdk/dist -name '*.d.ts' -delete

# account-core：不要在此单独 build。
# packages/web/scripts/build-server.mjs 的 vendorAccountCore() 会编译并
# vendor 进 packages/web/build/server/vendor/account-core，同时改写 import。
# 重复 build + 再 COPY packages/account-core 是双份死重。

COPY patch-tsconfig.mjs /tmp/patch-tsconfig.mjs
RUN bun /tmp/patch-tsconfig.mjs
RUN --mount=type=cache,target=/root/.cache     --mount=type=cache,target=/app/node_modules/.cache     --mount=type=cache,target=/app/packages/web/node_modules/.vite     bun run build:web   && find packages/web/build -name '*.d.ts' -delete   && find packages/web/build -name '*.map' -delete

# ---------- 运行时：FROM 工具链 base（开发环境） ----------
FROM ghcr.io/harveyjiang/openchamber-base:latest AS runtime
WORKDIR /home/openchamber
USER openchamber

COPY scripts/docker-entrypoint.sh /home/openchamber/openchamber-entrypoint.sh

COPY --from=prod-deps /app/node_modules ./node_modules
COPY --from=prod-deps /app/packages/web/node_modules ./packages/web/node_modules
COPY --from=builder /app/package.json ./package.json
COPY --from=builder /app/packages/web/package.json ./packages/web/package.json
COPY --from=builder /app/packages/web/build ./packages/web/build
COPY --from=builder /app/packages/web/dist ./packages/web/dist
COPY --from=builder /app/packages/sdk/package.json ./packages/sdk/package.json
COPY --from=builder /app/packages/sdk/dist ./packages/sdk/dist
# account-core 已 vendor 进 packages/web/build/server/vendor/account-core，无需再 COPY

EXPOSE 3000
ENTRYPOINT ["sh", "/home/openchamber/openchamber-entrypoint.sh"]
