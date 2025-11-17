#!/usr/bin/env bash
set -euo pipefail

# 接收版本号参数用于 Docker tag/push，例如：
# ./build.sh 1.0.0
if [[ $# -lt 1 ]]; then
  echo "Usage: $(basename "$0") <version-tag>"
  exit 1
fi

VERSION="$1"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HCLIENT_BIN="/root/hclient-cli-linux-amd64"
HCLIENT_PID=""
HCLIENT_LOG="${ROOT_DIR}/hclient.log"

# 确保脚本结束时杀掉后台进程并清理临时产物
cleanup() {
  if [[ -n "${HCLIENT_PID}" ]] && kill -0 "${HCLIENT_PID}" >/dev/null 2>&1; then
    kill "${HCLIENT_PID}" >/dev/null 2>&1 || true
    wait "${HCLIENT_PID}" 2>/dev/null || true
  fi
  rm -f "${ROOT_DIR}/trilium.cby.io.lpk"
}
trap cleanup EXIT

if [[ ! -x "${HCLIENT_BIN}" ]]; then
  echo "Cannot find executable ${HCLIENT_BIN}"
  exit 1
fi

# 0. 启动 hclient 隧道并确认成功
echo "[1/4] Starting hclient tunnel…"
"${HCLIENT_BIN}" -tun >"${HCLIENT_LOG}" 2>&1 &
HCLIENT_PID=$!
sleep 2

if ! kill -0 "${HCLIENT_PID}" >/dev/null 2>&1; then
  echo "hclient failed to start, see ${HCLIENT_LOG}"
  exit 1
fi

# 1. apps/server 下构建 Debian 镜像，tag 并 push
echo "[2/4] Building Docker image…"
cd "${ROOT_DIR}/apps/server"
pnpm docker-build-debian
docker tag triliumnext-debian:latest "dev.baiyun.heiyu.space/lzc/triliumnext:${VERSION}"
docker push "dev.baiyun.heiyu.space/lzc/triliumnext:${VERSION}"

# 2. 回到根目录生成 lpk 并安装
echo "[3/4] Installing package…"
cd "${ROOT_DIR}"
lzc-cli project build -o trilium.cby.io.lpk
lzc-cli app install trilium.cby.io.lpk

echo "[4/4] Build flow complete."
