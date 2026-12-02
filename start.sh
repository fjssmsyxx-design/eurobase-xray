#!/bin/sh
# Eurobase 部署启动脚本（未实测）
# 由 Procfile 的 web: 行（或 package.json 的 start 脚本）调用。
# Xray 监听内部端口 10000；server.js（Node.js 前置层）监听平台注入的 $PORT，
# 在 / 返回 200 供健康检查，并把 $WSPATH 的 WebSocket Upgrade 透传给 Xray。
# 不用 envsubst，改用 sed 生成配置。
set -eu
: "${UUID:?缺少环境变量 UUID}"
: "${WSPATH:?缺少环境变量 WSPATH}"
PORT="${PORT:-3000}"
case "$WSPATH" in /*) ;; *) WSPATH="/$WSPATH" ;; esac
cd "$(dirname "$0")"
chmod +x ./xray
sed -e "s|\${PORT}|10000|g" -e "s|<UUID>|${UUID}|g" -e "s|<WSPATH>|${WSPATH}|g" config.json.template > config.json
./xray run -c config.json &
exec node server.js
