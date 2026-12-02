// Eurobase 部署前置 HTTP 层（未实测）。
// 零依赖，只用 Node.js 内置 http / net 模块。
// 职责：
//   - GET / 返回 200，供 Eurobase 健康检查（部署仅在健康路径返回 2xx/3xx 后才上线，
//     运行中平台每 30 秒检查一次，连续 3 次失败即停止向实例发流量）。
//   - $WSPATH 上的 WebSocket Upgrade 按原始请求字节原样转发到本机 Xray
//     （127.0.0.1:10000），由 Xray 自己完成 WS 握手；前置层不替它握手，只透传字节。
//   - 其他普通 HTTP 请求返回 404。
// 凭据只用环境变量 $UUID / $WSPATH（本文件不含任何真实 UUID、路径、主机名）。
'use strict';
const http = require('http');
const net = require('net');

const PORT = Number(process.env.PORT) || 3000;
let WSPATH = process.env.WSPATH || '/ws';
if (!WSPATH.startsWith('/')) WSPATH = '/' + WSPATH;
const XRAY_HOST = '127.0.0.1';
const XRAY_PORT = 10000;

const server = http.createServer((req, res) => {
  if (req.url === '/') {
    res.writeHead(200, { 'Content-Type': 'text/plain' });
    res.end('ok\n');
    return;
  }
  res.writeHead(404, { 'Content-Type': 'text/plain' });
  res.end('not found\n');
});

server.on('upgrade', (req, socket, head) => {
  let pathname = '/';
  try {
    pathname = new URL(req.url, 'http://127.0.0.1').pathname;
  } catch (e) {
    socket.destroy();
    return;
  }
  if (pathname !== WSPATH) {
    socket.destroy();
    return;
  }
  const upstream = net.connect(XRAY_PORT, XRAY_HOST, () => {
    // 把客户端的 Upgrade 请求按原样（请求行 + 原始请求头 + head）发给 Xray，
    // Xray 自己回 101；此后双向透传字节。
    let raw = req.method + ' ' + req.url + ' HTTP/' + req.httpVersion + '\r\n';
    for (let i = 0; i < req.rawHeaders.length; i += 2) {
      raw += req.rawHeaders[i] + ': ' + req.rawHeaders[i + 1] + '\r\n';
    }
    raw += '\r\n';
    upstream.write(raw);
    if (head && head.length) upstream.write(head);
    socket.pipe(upstream);
    upstream.pipe(socket);
  });
  upstream.on('error', () => socket.destroy());
  socket.on('error', () => upstream.destroy());
});

server.listen(PORT, '0.0.0.0', () => {
  console.log('front listening on 0.0.0.0:' + PORT + ' wspath=' + WSPATH);
});
