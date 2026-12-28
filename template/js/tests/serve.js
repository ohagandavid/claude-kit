'use strict';
// Serves this checkout's page to this machine, for a browser that refuses a page opened as a
// file, as Playwright's MCP server does (CLAUDE.md, "Looking at the live page"):
//   node tests/serve.js        on a free port; it prints the address and runs until it is stopped
//   node tests/serve.js 8080   on that port
// It gives out the files of this folder and nothing else: not a file outside it, whatever the
// address says or a link leads to, and not a hidden one (.git, .claude).
const fs = require('fs'), http = require('http'), path = require('path');

const ROOT = fs.realpathSync(path.join(__dirname, '..'));
const TYPES = {
  html: 'text/html; charset=utf-8', css: 'text/css; charset=utf-8', js: 'text/javascript; charset=utf-8',
  mjs: 'text/javascript; charset=utf-8', json: 'application/json', txt: 'text/plain; charset=utf-8',
  svg: 'image/svg+xml', png: 'image/png', jpg: 'image/jpeg', jpeg: 'image/jpeg', gif: 'image/gif',
  webp: 'image/webp', ico: 'image/x-icon', woff2: 'font/woff2', woff: 'font/woff', ttf: 'font/ttf',
  mp3: 'audio/mpeg', ogg: 'audio/ogg', wav: 'audio/wav', mp4: 'video/mp4', webm: 'video/webm',
  wasm: 'application/wasm',
};

// The file an address asks for, or null when it is not one to give out.
function fileFor(url) {
  try {
    const name = decodeURIComponent(new URL(url, 'http://localhost').pathname).replace(/\/$/, '/index.html');
    if (name.split(/[\\/]/).some(part => part.startsWith('.'))) return null; // hidden, or a way up
    const file = fs.realpathSync(path.join(ROOT, name)); // where a link really leads
    return file.startsWith(ROOT + path.sep) && fs.statSync(file).isFile() ? file : null;
  } catch { return null; } // no such file, or an address that makes no sense
}

function answer(req, res) {
  // Another site's page could have its own name lead to this machine, and read the answers.
  if (!/^(127\.0\.0\.1|localhost)(:\d+)?$/.test(req.headers.host || '')) return res.writeHead(403).end();
  const file = fileFor(req.url);
  // Every browser asks for an icon by itself: a 404 would read as a mistake of the page's.
  if (!file) return res.writeHead(req.url === '/favicon.ico' ? 204 : 404).end();
  fs.readFile(file, (err, data) => {
    if (err) return res.writeHead(404).end();
    // no-store: a reload always shows the last save
    const type = TYPES[path.extname(file).slice(1).toLowerCase()] || 'application/octet-stream';
    res.writeHead(200, { 'Content-Type': type, 'Cache-Control': 'no-store' }).end(data);
  });
}

const port = Number(process.argv[2] || 0);
if (!Number.isInteger(port) || port < 0 || port > 65535) {
  console.error('usage: node tests/serve.js [port]');
  process.exit(2);
}
const server = http.createServer(answer);
server.on('error', e => {
  console.error(e.code === 'EADDRINUSE' ? `Port ${port} is in use: leave the number out for a free one.` : e.message);
  process.exit(1);
});
server.listen(port, '127.0.0.1', () => {
  console.log(`This folder's page is at http://127.0.0.1:${server.address().port}/ (this machine only, until this is stopped)`);
});
