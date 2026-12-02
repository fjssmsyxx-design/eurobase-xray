#!/bin/sh
# Eurobase 部署启动脚本（未实测）
# 由 Procfile 的 web: 行（或 package.json 的 start 脚本）调用。
# Xray 监听内部端口 10000；server.js（Node.js 前置层）监听平台注入的 $PORT，
# 在 / 返回 200 供健康检查，并把 $WSPATH 的 WebSocket Upgrade 透传给 Xray。
# 不用 envsubst，改用 sed 生成配置。
# 设计变更（用户 2026-12-02 批准）：GitHub 网页上传单档限 25MB，35MB 的 xray 二进
# 制放不进仓库，改放 GitHub Release 附件；容器启动时若本地无 xray 即从 Release 下载。
# Release：fjssmsyxx-design/eurobase-xray，tag xray-v26.10.31，附件名 xray。
set -eu
: "${UUID:?缺少环境变量 UUID}"
: "${WSPATH:?缺少环境变量 WSPATH}"
PORT="${PORT:-3000}"
case "$WSPATH" in /*) ;; *) WSPATH="/$WSPATH" ;; esac
cd "$(dirname "$0")"
if [ ! -x ./xray ]; then
  echo "xray binary not in repo, downloading from GitHub Release..."
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL -o ./xray "https://github.com/fjssmsyxx-design/eurobase-xray/releases/download/xray-v26.10.31/xray"
  else
    wget -O ./xray "https://github.com/fjssmsyxx-design/eurobase-xray/releases/download/xray-v26.10.31/xray"
  fi
fi
chmod +x ./xray
sed -e "s|\${PORT}|10000|g" -e "s|<UUID>|${UUID}|g" -e "s|<WSPATH>|${WSPATH}|g" config.json.template > config.json
./xray run -c config.json &
exec node server.js
