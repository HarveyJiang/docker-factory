#!/usr/bin/env bash
# 推送前的功能测试：工具都能运行、无头浏览器能开网页、Orca 服务能启动。
# 用法: bash images/orca/smoke-test.sh <镜像>
set -euo pipefail
IMAGE="$1"

echo "== 工具（/home/orca 挂空目录，模拟真实部署）"
docker run --rm -i --tmpfs /home/orca:exec --entrypoint bash "$IMAGE" -s <<'IN'
set -euo pipefail
show() { printf '%-14s' "$1"; shift; out=$("$@" 2>&1) || { echo "失败: $out"; exit 1; }; echo "${out%%$'\n'*}"; }
show node node --version
show pnpm pnpm --version
show yarn yarn --version
show python3 python3 --version
show pip pip3 --version
show uv uv --version
show java java -version
show maven mvn -version
show gh gh --version
show git-lfs git lfs version
show mysql mysql --version
show dig dig -v
show ping ping -V
show opencode2 opencode2 --version
show cursor-agent cursor-agent --version
show codebuddy codebuddy --version
for t in unzip zip xz zstd rsync patch file wget nano jq rg make g++ ssh orca-ide; do
  command -v "$t" >/dev/null || { echo "缺少 $t"; exit 1; }
done
python3 -m venv /tmp/venv && /tmp/venv/bin/pip --version >/dev/null && echo "venv OK"
mkdir /tmp/pw && cd /tmp/pw && npm init -y >/dev/null
npm install --silent --no-audit --no-fund "playwright@1.63.0"
node -e '
const { chromium } = require("playwright");
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage();
  await p.setContent("<title>中文 OK</title>");
  console.log("chromium", b.version(), await p.title());
  await b.close();
})().catch((e) => { console.error(e); process.exit(1); });'
IN

echo "== Orca 服务"
cid=$(docker run -d -p 127.0.0.1:16768:6768 "$IMAGE")
trap 'docker rm -f "$cid" >/dev/null' EXIT
code=000
for _ in $(seq 1 30); do
  code=$(curl -s -o /dev/null -m 3 -w '%{http_code}' http://127.0.0.1:16768/ || true)
  [ "$code" != "000" ] && break
  sleep 2
done
if [ "$code" = "000" ] || [ "$(docker inspect -f '{{.State.Running}}' "$cid")" != "true" ]; then
  echo "Orca 没有正常启动，容器状态：$(docker inspect -f '{{.State.Status}}' "$cid")"
  exit 1
fi
echo "Orca 已启动，HTTP $code"
