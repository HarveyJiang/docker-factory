# Docker Factory 🏭

> 统一镜像工厂：一仓库多镜像，Base+App 双层 + 双缓存，**全部手动触发构建**

[![build-openchamber](https://github.com/HarveyJiang/docker-factory/actions/workflows/build-openchamber.yml/badge.svg)](https://github.com/HarveyJiang/docker-factory/actions/workflows/build-openchamber.yml)
[![build-deepseek-harness-base](https://github.com/HarveyJiang/docker-factory/actions/workflows/build-deepseek-harness-base.yml/badge.svg)](https://github.com/HarveyJiang/docker-factory/actions/workflows/build-deepseek-harness-base.yml)
[![build-deepseek-harness](https://github.com/HarveyJiang/docker-factory/actions/workflows/build-deepseek-harness.yml/badge.svg)](https://github.com/HarveyJiang/docker-factory/actions/workflows/build-deepseek-harness.yml)
[![build-codebuddy2api-base](https://github.com/HarveyJiang/docker-factory/actions/workflows/build-codebuddy2api-base.yml/badge.svg)](https://github.com/HarveyJiang/docker-factory/actions/workflows/build-codebuddy2api-base.yml) [![build-codebuddy2api](https://github.com/HarveyJiang/docker-factory/actions/workflows/build-codebuddy2api.yml/badge.svg)](https://github.com/HarveyJiang/docker-factory/actions/workflows/build-codebuddy2api.yml)

原 `openchamber-docker` 已重命名为 `docker-factory`，旧地址自动 301 跳转。

---

## 📦 镜像总览

| 镜像 | GHCR | 上游 | 基础层 | 应用层 | 巡检 |
|------|------|------|--------|--------|------|
| **openchamber** | `ghcr.io/harveyjiang/openchamber:latest` | [openchamber/openchamber](https://github.com/openchamber/openchamber) `main` | `images/openchamber/Dockerfile`<br>单镜像多阶段：`oven/bun:1.4.5` + JDK21/Maven/Python/Node24/gh (pinned tools) | `bun install` + `build:web`（vite + server 打包） | **仅手动触发** |
| **deepseek-harness-base** | `ghcr.io/harveyjiang/deepseek-harness-base:latest` | - | `images/deepseek-harness/Dockerfile.base`<br>`node:24-bookworm` + `pnpm@11.7.0` + `python3` | - | **仅手动触发** |
| **deepseek-harness** | `ghcr.io/harveyjiang/deepseek-harness:latest` | [deepseek-ai/deepseek-harness](https://github.com/deepseek-ai/deepseek-harness) `master` | `FROM deepseek-harness-base` | `pnpm install` + `pnpm run build` | **仅手动触发** |
| **codebuddy2api-base** | `ghcr.io/harveyjiang/codebuddy2api-base:latest` | - | `images/codebuddy2api/Dockerfile.base` `python:3.12-slim` + FastAPI 依赖层 | - | **仅手动触发** |
| **codebuddy2api** | `ghcr.io/harveyjiang/codebuddy2api:latest` | [ShouZhuo0413/codebuddy2api](https://github.com/ShouZhuo0413/codebuddy2api) `main` | `FROM codebuddy2api-base` | `COPY core/ admin/`（纯 Python 无编译） | **仅手动触发** |
| **workbuddy2api-panel** | `ghcr.io/harveyjiang/workbuddy2api-panel:latest` | [HarveyJiang/workbuddy2api-panel](https://github.com/HarveyJiang/workbuddy2api-panel) `main` | 上游自带多阶段 Dockerfile（`golang:1.23-alpine` → `alpine:3.20`），镜像侧不维护副本 | `go build` 4 个二进制（server/signin/login/credit） | **仅手动触发** |
| **mind-python** | `ghcr.io/harveyjiang/mind-python:latest` | [HarveyJiang/mind-python](https://github.com/HarveyJiang/mind-python) `master` | `images/mind-python/Dockerfile` `python:3.13-slim` + `build-essential/nodejs` + `uv pip install -r requirements.txt` | `COPY .` + 多端口 uvicorn（3040/3050/8080 各 2 worker） | **仅手动触发** |
| **orca** | `ghcr.io/harveyjiang/orca:latest` | [stablyai/orca](https://github.com/stablyai/orca) release | `images/orca/Dockerfile`<br>`node:24-trixie-slim` + Python3.13/uv + Java21/Maven + pnpm/gh + Playwright Chromium | Orca 服务端 + `opencode` / `cursor-agent` / `codebuddy`，功能测试通过才推送 | **仅手动触发** |

**缓存策略：** `Base` 用 `registry:cache`，`App` 用 `registry+gha` 双缓存。仅改基础包时 `App` 30s 内完成（`build:web` 命中）；`web` 未变更时增量 vite；上游无更新则 `skip`。

---

## 🚀 快速使用

```bash
# openchamber (原 openchamber-docker)
docker pull ghcr.io/harveyjiang/openchamber:latest
docker run -p 3000:3000 ghcr.io/harveyjiang/openchamber

# deepseek-harness
docker pull ghcr.io/harveyjiang/deepseek-harness:latest
docker run -it --rm ghcr.io/harveyjiang/deepseek-harness dsh --help
docker run -it --rm -p 3000:3000 ghcr.io/harveyjiang/deepseek-harness web

# codebuddy2api (WorkBuddy/CodeBuddy 订阅转 OpenAI/Anthropic 兼容 API)
docker pull ghcr.io/harveyjiang/codebuddy2api:latest
docker run -d -p 127.0.0.1:8787:8787 \
  -e ADMIN_KEY=$(python3 -c 'import secrets;print(secrets.token_urlsafe(36))') \
  -e CODEBUDDY2OPENAI_KEY=sk-wb-$(python3 -c 'import secrets;print(secrets.token_urlsafe(32))') \
  -v ./data/auth:/data/auth -v ./data/management:/data/management \
  ghcr.io/harveyjiang/codebuddy2api
# 管理后台 http://127.0.0.1:8787/admin/ (OAuth 添加账号)

# workbuddy2api-panel (WorkBuddy 账号网关 + Web 管理面板，Go 版)
docker pull ghcr.io/harveyjiang/workbuddy2api-panel:latest
docker run -d -p 127.0.0.1:7863:7863 \
  -v ./auths:/app/auths -v ./data:/app/data \
  ghcr.io/harveyjiang/workbuddy2api-panel
# 面板 http://127.0.0.1:7863/healthz

# mind-python (金融数据接口与爬虫服务，FastAPI)
docker pull ghcr.io/harveyjiang/mind-python:latest
docker run -d --network host --env-file .env \
  -v ./logs:/app/logs \
  ghcr.io/harveyjiang/mind-python
# 接口文档 http://127.0.0.1:8080/docs  健康检查 http://127.0.0.1:8080/healthz
```

---

## 🐳 Compose 一键运行示例

> 每个镜像目录均提供可直接复制的 `compose.yml` + `.env.example`，对照源码环境变量注释，开箱即用

### OpenChamber

```bash
# 1. 复制 compose 与环境变量模板
cp images/openchamber/compose.yml ./compose.yml
cp images/openchamber/.env.example ./.env

# 2. 生成随机密码（必填）
# macOS/Linux
echo "OPENCHAMBER_UI_PASSWORD=$(openssl rand -base64 24)" >> .env
# 或手动编辑 .env 填入 OPENCHAMBER_UI_PASSWORD

# 3. 一键启动
docker compose up -d
docker compose logs -f

# 访问 http://localhost:3000，输入 .env 中的密码
# 常用环境变量（见 compose.yml 注释）：
# OPENCHAMBER_TUNNEL_PROVIDER=cloudflare OPENCHAMBER_TUNNEL_MODE=quick
# OH_MY_OPENCODE=true  OPENCODE_HOST=http://172.17.0.1:4096
```

**对应源码：** `openchamber/openchamber:docker-compose.yml` + `scripts/docker-entrypoint.sh`

### DeepSeek Harness

```bash
# 1. 复制
cp images/deepseek-harness/compose.yml ./compose.yml
cp images/deepseek-harness/.env.example ./.env  # 可选，无必填项

# 2. 启动（默认 dsh web --help 验证，正常改为 web）
docker compose up -d
# 修改 compose.yml command 为 ["web"] 后重建
# sed -i 's/\["web", "--help"\]/["web"]/' compose.yml && docker compose up -d

docker compose logs -f
# curl http://localhost:3000
# 更多: docker exec -it deepseek-harness pnpm dsh --help
```

**对应源码：** `deepseek-ai/deepseek-harness:scripts/client-build-environment.ts` + `apps/cli`，`DSH_CLIENT_TITLE / DSH_WEB_PORT` 等

### CodeBuddy2API

```
# 1. 复制
cp images/codebuddy2api/compose.yml ./compose.yml
cp images/codebuddy2api/.env.example ./.env

# 2. 生成密钥（均必填）
echo "ADMIN_KEY=$(python3 -c 'import secrets;print(secrets.token_urlsafe(36))')" >> .env
echo "CODEBUDDY2OPENAI_KEY=sk-wb-$(python3 -c 'import secrets;print(secrets.token_urlsafe(32))')" >> .env

# 3. 一键启动
docker compose up -d
# 浏览器打开 http://127.0.0.1:8787/admin/ 用 ADMIN_KEY 登录 → OAuth 添加账号
#
# ⚠️ 密钥变更注意：ADMIN_KEY / CODEBUDDY2OPENAI_KEY 仅在 store 首次初始化时注册，
# 改 .env 后需删除 data/management/state.json 再 docker compose up -d --force-recreate 才生效
```

**对应源码：** `ShouZhuo0413/codebuddy2api:deploy/one-click`，`ADMIN_KEY / CODEBUDDY2OPENAI_KEY / CODEBUDDY_AUTH_DIR` 等

### WorkBuddy2API Panel

```
# 1. 复制
cp images/workbuddy2api-panel/compose.yml ./compose.yml
cp images/workbuddy2api-panel/config.example.json ./config.json   # 必须是文件，缺了 docker 会建成目录
mkdir -p auths data

# 2. 启动（容器默认 uid 10001，挂载目录属主不匹配会写 auths 失败）
#    解法：建 .env 写 PUID=$(id -u) PGID=$(id -g)，或 sudo chown -R 10001:10001 ./auths ./data
docker compose up -d
# 面板 http://127.0.0.1:7863
```

**对应源码：** `HarveyJiang/workbuddy2api-panel:Dockerfile` + `docker-compose.yml`，Go 1.22.5 项目，端口 7863

### Orca

```bash
cp images/orca/compose.yml ./compose.yml
cp images/orca/.env.example ./.env   # 走域名时改 ORCA_PAIRING_ADDRESS
docker compose up -d
```

构建：`gh workflow run build-orca.yml --repo HarveyJiang/docker-factory`，可加 `-f orca_version=v1.4.326` 指定版本。每次都装当时最新的系统包和 AI CLI，不走缓存。
如需通过 OpenRouter 聚合模型，在 `.env` 填 `OPENROUTER_API_KEY`（opencode 内置 OpenRouter provider，模型 ID 带 `openrouter/` 前缀）。
如需使用自定义 API（如 OpenAI 兼容接口），在 `.env` 填 `CUSTOM_BASE_URL` 和 `CUSTOM_API_KEY`，并在 OpenCode 配置文件中通过 `{env:CUSTOM_BASE_URL}` 和 `{env:CUSTOM_API_KEY}` 引用。

### 工厂统一约定

- 所有 `compose.yml` 使用 `ghcr.io/harveyjiang/<image>:latest`；升级需手动构建并改 tag
- 持久化卷统一 `./data/<name>`，`extra_hosts: host.docker.internal` 支持宿主机 MySQL（如 `10.0.0.166:3306`）
- 健康检查 `curl -f http://localhost:3000` 已内置

---

## 📁 目录结构

```
docker-factory/
├── images/
│   ├── openchamber/
│   │   └── Dockerfile        # 单镜像多阶段：deps/prod-deps/builder + runtime 内联系统依赖
│   └── deepseek-harness/
│       ├── Dockerfile.base   # Node24+pnpm+Python
│       └── Dockerfile        # FROM base + pnpm build
├── images/
│   └── codebuddy2api/
│       ├── Dockerfile.base   # Python3.12+FastAPI 依赖
│       ├── Dockerfile        # FROM base + COPY core/admin
│       ├── compose.yml
│       └── .env.example
├── images/
│   └── workbuddy2api-panel/
│       ├── compose.yml        # 部署用，Dockerfile 直接用上游自带的多阶段文件
│       └── config.example.json
│   └── mind-python/
│       ├── Dockerfile        # 单阶段：python:3.13-slim + 系统依赖 + uv 装 requirements.txt
│       ├── compose.yml       # host 网络 + 多端口（3040/3050/8080）
│       └── .env.example
├── .github/workflows/
│   ├── build-openchamber.yml
│   ├── build-deepseek-harness-base.yml
│   ├── build-deepseek-harness.yml
│   ├── build-codebuddy2api-base.yml
│   ├── build-codebuddy2api.yml
│   ├── build-workbuddy2api-panel.yml
│   ├── build-mind-python.yml
│   └── build-orca.yml
└── LAST_BUILDS.json          # {"openchamber":"<sha>","deepseek-harness":"<sha>","codebuddy2api":"<sha>","workbuddy2api-panel":"<sha>","mind-python":"<sha>"}
```

---

## ➕ 新增镜像（以 `langflow` 为例，3 步）

1. **创建目录**
```bash
mkdir -p images/langflow
# 编写 images/langflow/Dockerfile.base (系统层) 和 Dockerfile (FROM base)
```

2. **复制工作流**
```bash
cp .github/workflows/build-deepseek-harness-base.yml .github/workflows/build-langflow-base.yml
cp .github/workflows/build-deepseek-harness.yml .github/workflows/build-langflow.yml
# 修改 3 处：IMAGE, UPSTREAM_REPO/BRANCH, paths
```

3. **推送即自动构建**
```bash
git add images/langflow .github/workflows/build-langflow*.yml
git commit -m "feat: add langflow image"
git push
# 手动触发: gh workflow run build-langflow --repo HarveyJiang/docker-factory -f force=true
```

---

## ⏰ 巡检规则

- **Base 层**：`push` 触发 `paths: [images/<name>/Dockerfile.base]` + `schedule: '0 2 * * 1'` + `workflow_dispatch`
- **App 层**：手动触发时先 `git ls-remote` 上游，对比 `LAST_BUILD*`，无变更 `skip`，有变更则 `clone → cp Dockerfile → build-push`

---

## 🔧 本地调试

```bash
# 构建 openchamber（单镜像，多阶段；本地需先 clone 上游并放入 Dockerfile 与构建期补丁脚本）
git clone --depth 1 --branch main https://github.com/openchamber/openchamber.git /tmp/oc
cp images/openchamber/Dockerfile /tmp/oc/Dockerfile
cp images/openchamber/limit-i18n.mjs /tmp/oc/limit-i18n.mjs
docker build -t ghcr.io/harveyjiang/openchamber:local /tmp/oc

# 其他仍是 Base+App 双层的镜像（如 deepseek-harness / codebuddy2api）
# 先构建 base，再构建 app
```

---

## 📌 迁移说明

- 2025-08-27: `openchamber-docker` → `docker-factory`，扁平 `Dockerfile` → `images/<name>/`
- 旧镜像 `ghcr.io/harveyjiang/openchamber-docker` / `openchamber-docker-base` 仍保留，新镜像为 `.../openchamber`
- 2026-11-22: openchamber 由 Base+App 双层合并为单镜像多阶段（base 只有它一个消费者，双层带来版本漂移与联动链路成本）
