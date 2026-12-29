#!/usr/bin/env node
// 本地图片预览服务（零依赖，单文件）
//
// 用法:
//   node tools/imgserve.mjs [目录或图片路径] [--port 8080] [--host 127.0.0.1]
//
// 示例:
//   node tools/imgserve.mjs                              # 以当前目录为根
//   node tools/imgserve.mjs next/src/godot/assets        # 以指定目录为根
//   node tools/imgserve.mjs path/to/foo.jpg              # 启动后直接打开这张图
//   node tools/imgserve.mjs next --host 0.0.0.0          # 允许局域网设备访问（打印局域网地址）
//
// 说明:
//   - 只暴露根目录内的图片文件（png/jpg/jpeg/gif/webp/svg/bmp/ico/avif/apng）
//   - 默认仅监听 127.0.0.1；--host 0.0.0.0 可让局域网访问；端口被占用时自动向后尝试
//   - 页面支持缩略图网格、面包屑导航、灯箱大图（← → 切换、Esc 关闭、点击图片切换 1:1）

import http from 'node:http';
import fs from 'node:fs';
import fsp from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';

const IMAGE_EXTS = new Set(['.png', '.jpg', '.jpeg', '.gif', '.webp', '.svg', '.bmp', '.ico', '.avif', '.apng']);
const MIME = {
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.gif': 'image/gif',
  '.webp': 'image/webp',
  '.svg': 'image/svg+xml',
  '.bmp': 'image/bmp',
  '.ico': 'image/x-icon',
  '.avif': 'image/avif',
  '.apng': 'image/apng',
};

function printHelp() {
  console.log('用法: node tools/imgserve.mjs [目录或图片路径] [--port 8080] [--host 127.0.0.1]');
  console.log('  不指定路径时以当前目录为根；指定图片文件时启动后直接打开该图。');
}

function parseArgs(argv) {
  let target = null;
  let port = 8080;
  let host = '127.0.0.1';
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '-h' || a === '--help') {
      printHelp();
      process.exit(0);
    } else if (a === '--port' || a === '-p') {
      port = parseInt(argv[++i], 10);
    } else if (a.startsWith('--port=')) {
      port = parseInt(a.slice('--port='.length), 10);
    } else if (a === '--host') {
      host = argv[++i];
    } else if (a.startsWith('--host=')) {
      host = a.slice('--host='.length);
    } else if (!target) {
      target = a;
    } else {
      console.error('未知参数: ' + a);
      process.exit(1);
    }
  }
  if (!Number.isInteger(port) || port < 0 || port > 65535) {
    console.error('端口无效: ' + port);
    process.exit(1);
  }
  return { target, port, host };
}

const { target, port, host } = parseArgs(process.argv.slice(2));

// ── 解析根目录 ───────────────────────────────────────────────
let root;
let initialOpen = '';
{
  const t = path.resolve(target || '.');
  let st;
  try {
    st = fs.statSync(t);
  } catch {
    console.error('路径不存在: ' + t);
    process.exit(1);
  }
  if (st.isFile()) {
    initialOpen = path.basename(t);
    if (!IMAGE_EXTS.has(path.extname(initialOpen).toLowerCase())) {
      console.error('不是支持的图片格式: ' + initialOpen);
      process.exit(1);
    }
    root = path.dirname(t);
  } else if (st.isDirectory()) {
    root = t;
  } else {
    console.error('不支持的路径类型: ' + t);
    process.exit(1);
  }
}

// ── 路径安全 ─────────────────────────────────────────────────
// 将相对路径规范化为 `/` 分隔的清洁相对路径；含 `..` 或隐藏段（. 开头）时返回 null。
function sanitizeRel(rel) {
  if (rel == null) return '';
  const segs = String(rel).replace(/\\/g, '/').split('/').filter((s) => s !== '' && s !== '.');
  for (const s of segs) {
    if (s === '..' || s.startsWith('.')) return null;
  }
  return segs.join('/');
}

function resolveSafe(cleanRel) {
  if (cleanRel === null) return null;
  const full = path.resolve(root, cleanRel.split('/').join(path.sep));
  const r = path.relative(root, full);
  if (r === '') return full;
  if (r === '..' || r.startsWith('..' + path.sep) || path.isAbsolute(r)) return null;
  return full;
}

// ── 目录列表 ─────────────────────────────────────────────────
async function listDir(cleanRel) {
  const full = resolveSafe(cleanRel);
  if (!full) return { status: 403, body: { error: '禁止访问该路径' } };
  let st;
  try {
    st = await fsp.stat(full);
  } catch {
    return { status: 404, body: { error: '目录不存在' } };
  }
  if (!st.isDirectory()) return { status: 400, body: { error: '不是目录' } };

  let entries;
  try {
    entries = await fsp.readdir(full, { withFileTypes: true });
  } catch {
    return { status: 500, body: { error: '读取目录失败' } };
  }

  const dirs = [];
  const images = [];
  for (const e of entries) {
    if (e.name.startsWith('.')) continue;
    if (e.isDirectory()) {
      dirs.push(e.name);
      continue;
    }
    if (!e.isFile()) continue;
    if (!IMAGE_EXTS.has(path.extname(e.name).toLowerCase())) continue;
    let size = 0;
    try {
      size = (await fsp.stat(path.join(full, e.name))).size;
    } catch {}
    images.push({ name: e.name, size });
  }

  const cmp = (a, b) => a.localeCompare(b, 'zh-Hans-CN', { numeric: true, sensitivity: 'base' });
  dirs.sort(cmp);
  images.sort((a, b) => cmp(a.name, b.name));

  const segs = cleanRel ? cleanRel.split('/') : [];
  const parent = segs.length === 0 ? null : segs.slice(0, -1).join('/');
  return { status: 200, body: { dir: cleanRel, parent, dirs, images } };
}

// ── HTTP 工具 ────────────────────────────────────────────────
function sendText(res, status, text, headOnly) {
  const headers = { 'Content-Type': 'text/plain; charset=utf-8', 'Cache-Control': 'no-store' };
  res.writeHead(status, headers);
  if (headOnly) res.end();
  else res.end(text);
}

function sendJson(res, status, obj, headOnly) {
  const text = JSON.stringify(obj);
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Content-Length': Buffer.byteLength(text),
    'Cache-Control': 'no-store',
  });
  if (headOnly) res.end();
  else res.end(text);
}

// ── HTML 页面 ────────────────────────────────────────────────
const HTML = `<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>图片预览</title>
<style>
  :root { color-scheme: dark; }
  * { box-sizing: border-box; }
  html, body { margin: 0; height: 100%; }
  body {
    background: #101012; color: #e6e6ea;
    font: 14px/1.5 "Segoe UI", "Microsoft YaHei", system-ui, sans-serif;
  }
  button { font: inherit; color: inherit; }
  header {
    position: sticky; top: 0; z-index: 10;
    display: flex; align-items: center; gap: 10px;
    padding: 10px 16px;
    background: rgba(16,16,18,.88); backdrop-filter: blur(8px);
    border-bottom: 1px solid #26262c;
  }
  .btn {
    background: #1d1d22; border: 1px solid #2c2c34; border-radius: 8px;
    padding: 5px 10px; cursor: pointer; white-space: nowrap;
  }
  .btn:hover:not(:disabled) { background: #26262e; border-color: #3a3a46; }
  .btn:disabled { opacity: .4; cursor: default; }
  nav { display: flex; align-items: center; gap: 2px; flex: 1; min-width: 0; overflow: hidden; }
  .crumb {
    background: none; border: 0; padding: 4px 8px; border-radius: 6px;
    cursor: pointer; color: #9fd3ff; max-width: 180px; overflow: hidden;
    text-overflow: ellipsis; white-space: nowrap;
  }
  button.crumb:hover { background: #1d1d22; }
  .crumb.cur { color: #e6e6ea; cursor: default; }
  .sep { color: #55555f; }
  #count { color: #8b8b96; font-size: 13px; white-space: nowrap; }
  main {
    display: grid; grid-template-columns: repeat(auto-fill, minmax(150px, 1fr));
    gap: 12px; padding: 16px; max-width: 1600px; margin: 0 auto;
  }
  .card {
    display: flex; flex-direction: column; gap: 4px; text-align: left;
    background: #1a1a1f; border: 1px solid #26262c; border-radius: 10px;
    padding: 8px; cursor: pointer; transition: border-color .12s, transform .12s;
    min-width: 0;
  }
  .card:hover { border-color: #4a7fd4; transform: translateY(-1px); }
  .thumb {
    aspect-ratio: 1; display: flex; align-items: center; justify-content: center;
    border-radius: 6px; overflow: hidden;
    background: repeating-conic-gradient(#1e1e24 0 25%, #17171c 0 50%) 0 0 / 16px 16px;
  }
  .thumb img { max-width: 100%; max-height: 100%; display: block; }
  .thumb svg { width: 42%; height: 42%; }
  .name { font-size: 13px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .size { font-size: 11px; color: #8b8b96; }
  #empty { text-align: center; color: #8b8b96; padding: 60px 0; }

  #lightbox {
    position: fixed; inset: 0; z-index: 100;
    background: rgba(6,6,8,.94); display: flex; flex-direction: column;
  }
  #lightbox[hidden] { display: none; }
  #lb-head { display: flex; align-items: center; gap: 12px; padding: 12px 18px; min-height: 52px; }
  #lb-name { font-weight: 600; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  #lb-meta { color: #8b8b96; font-size: 13px; white-space: nowrap; }
  #lb-close {
    margin-left: auto; background: #1d1d22; border: 1px solid #2c2c34;
    border-radius: 8px; padding: 5px 10px; cursor: pointer; white-space: nowrap;
  }
  #lb-close:hover { background: #2a2a33; }
  #lb-stage { flex: 1; min-height: 0; overflow: auto; display: flex; padding: 0 64px 20px; }
  #lb-img { margin: auto; display: block; flex: none; cursor: zoom-in; }
  #lb-img.fit { max-width: 100%; max-height: 100%; }
  #lb-img.actual { max-width: none; max-height: none; cursor: zoom-out; }
  .lb-btn {
    position: absolute; top: 50%; transform: translateY(-50%);
    width: 44px; height: 64px; border-radius: 10px;
    background: rgba(30,30,36,.7); border: 1px solid #2c2c34;
    font-size: 28px; line-height: 1; cursor: pointer; color: #cfcfd8;
  }
  .lb-btn:hover { background: rgba(50,50,60,.9); }
  .lb-btn[hidden] { display: none; }
  #lb-prev { left: 10px; }
  #lb-next { right: 10px; }
  @media (max-width: 640px) {
    #lb-stage { padding: 0 8px 12px; }
    .lb-btn { width: 36px; height: 52px; }
  }
</style>
</head>
<body>
<header>
  <button id="up" class="btn" title="上一级">↑ 上级</button>
  <nav id="crumbs"></nav>
  <span id="count"></span>
  <button id="refresh" class="btn" title="刷新当前目录">刷新</button>
</header>
<main id="grid"></main>
<div id="empty" hidden>此目录下没有图片</div>

<div id="lightbox" hidden>
  <div id="lb-head">
    <span id="lb-name"></span>
    <span id="lb-meta"></span>
    <button id="lb-close" title="关闭 (Esc)">✕ 关闭</button>
  </div>
  <div id="lb-stage">
    <img id="lb-img" class="fit" alt="">
  </div>
  <button id="lb-prev" class="lb-btn" title="上一张 (←)">‹</button>
  <button id="lb-next" class="lb-btn" title="下一张 (→)">›</button>
</div>

<script>
(function () {
  'use strict';
  var $ = function (id) { return document.getElementById(id); };
  var params = new URLSearchParams(location.search);
  var curDir = normalize(params.get('dir') || '');
  var data = null;
  var lbList = [];
  var lbIndex = -1;

  var FOLDER_SVG = '<svg viewBox="0 0 24 24" fill="none" stroke="#8fb7e8" stroke-width="1.5" stroke-linejoin="round"><path d="M3 6a2 2 0 0 1 2-2h4l2 3h8a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V6z"/></svg>';

  function normalize(s) { return s.replace(/\\\\/g, '/').replace(/^\\/+|\\/+$/g, ''); }
  function join(a, b) { return a ? a + '/' + b : b; }
  function encPath(p) { return p.split('/').map(encodeURIComponent).join('/'); }
  function fileUrl(rel) { return '/f/' + encPath(rel); }
  function fmtSize(n) {
    if (n < 1024) return n + ' B';
    if (n < 1048576) return (n / 1024).toFixed(1) + ' KB';
    return (n / 1048576).toFixed(2) + ' MB';
  }

  function setQuery(dir) {
    var qs = dir ? '?dir=' + encodeURIComponent(dir) : '';
    history.replaceState(null, '', '/' + qs);
  }

  function load(dir) {
    return fetch('/api/list?dir=' + encodeURIComponent(dir))
      .then(function (res) {
        if (!res.ok) {
          return res.text().then(function (t) { throw new Error(t || ('HTTP ' + res.status)); });
        }
        return res.json();
      })
      .then(function (d) {
        data = d;
        curDir = d.dir;
        setQuery(curDir);
        render();
        window.scrollTo(0, 0);
      })
      .catch(function (err) {
        data = null;
        $('grid').innerHTML = '';
        $('count').textContent = '';
        var empty = $('empty');
        empty.hidden = false;
        empty.textContent = '无法打开目录：' + err.message;
      });
  }

  function render() {
    var grid = $('grid');
    grid.innerHTML = '';
    $('up').disabled = data.parent === null;
    $('up').onclick = function () { if (data.parent !== null) load(data.parent); };

    // 面包屑
    var nav = $('crumbs');
    nav.innerHTML = '';
    var parts = curDir ? curDir.split('/') : [];
    var acc = '';
    var rootEl;
    if (parts.length === 0) {
      rootEl = document.createElement('span');
      rootEl.className = 'crumb cur';
    } else {
      rootEl = document.createElement('button');
      rootEl.className = 'crumb';
      rootEl.onclick = function () { load(''); };
    }
    rootEl.textContent = '根目录';
    nav.appendChild(rootEl);
    parts.forEach(function (p, i) {
      var sep = document.createElement('span');
      sep.className = 'sep';
      sep.textContent = '/';
      nav.appendChild(sep);
      acc = join(acc, p);
      var targetDir = acc;
      var el;
      if (i === parts.length - 1) {
        el = document.createElement('span');
        el.className = 'crumb cur';
      } else {
        el = document.createElement('button');
        el.className = 'crumb';
        el.onclick = function () { load(targetDir); };
      }
      el.textContent = p;
      nav.appendChild(el);
    });

    $('count').textContent = data.images.length + ' 张图片 · ' + data.dirs.length + ' 个文件夹';
    $('refresh').onclick = function () { load(curDir); };

    data.dirs.forEach(function (d) {
      var el = document.createElement('button');
      el.className = 'card';
      el.title = d;
      var thumb = document.createElement('div');
      thumb.className = 'thumb';
      thumb.innerHTML = FOLDER_SVG;
      var nm = document.createElement('div');
      nm.className = 'name';
      nm.textContent = d;
      var sz = document.createElement('div');
      sz.className = 'size';
      sz.textContent = '文件夹';
      el.appendChild(thumb); el.appendChild(nm); el.appendChild(sz);
      el.onclick = function () { load(join(curDir, d)); };
      grid.appendChild(el);
    });

    data.images.forEach(function (f, i) {
      var rel = join(curDir, f.name);
      var el = document.createElement('button');
      el.className = 'card';
      el.title = f.name;
      var thumb = document.createElement('div');
      thumb.className = 'thumb';
      var img = document.createElement('img');
      img.loading = 'lazy';
      img.decoding = 'async';
      img.src = fileUrl(rel);
      img.alt = f.name;
      thumb.appendChild(img);
      var nm = document.createElement('div');
      nm.className = 'name';
      nm.textContent = f.name;
      var sz = document.createElement('div');
      sz.className = 'size';
      sz.textContent = fmtSize(f.size);
      el.appendChild(thumb); el.appendChild(nm); el.appendChild(sz);
      el.onclick = function () { openLightbox(i); };
      grid.appendChild(el);
    });

    var empty = $('empty');
    var total = data.dirs.length + data.images.length;
    empty.hidden = total > 0;
    empty.textContent = '此目录下没有图片';
  }

  // ── 灯箱 ──
  function openLightbox(i) {
    lbList = data.images;
    lbIndex = i;
    $('lightbox').hidden = false;
    document.documentElement.style.overflow = 'hidden';
    showLb();
  }

  function closeLb() {
    $('lightbox').hidden = true;
    document.documentElement.style.overflow = '';
  }

  function step(d) {
    if (lbList.length < 2) return;
    lbIndex = (lbIndex + d + lbList.length) % lbList.length;
    showLb();
  }

  function showLb() {
    var f = lbList[lbIndex];
    var rel = join(curDir, f.name);
    var img = $('lb-img');
    img.classList.remove('actual');
    img.classList.add('fit');
    $('lb-name').textContent = f.name;
    $('lb-meta').textContent = fmtSize(f.size) + ' · ' + (lbIndex + 1) + ' / ' + lbList.length;
    function fillMeta() {
      if (!img.naturalWidth) return;
      $('lb-meta').textContent = img.naturalWidth + ' × ' + img.naturalHeight + ' · ' + fmtSize(f.size) + ' · ' + (lbIndex + 1) + ' / ' + lbList.length;
    }
    img.onload = fillMeta;
    img.src = fileUrl(rel);
    if (img.complete && img.naturalWidth) fillMeta();
    $('lb-prev').hidden = lbList.length < 2;
    $('lb-next').hidden = lbList.length < 2;
  }

  $('lb-prev').onclick = function (e) { e.stopPropagation(); step(-1); };
  $('lb-next').onclick = function (e) { e.stopPropagation(); step(1); };
  $('lb-close').onclick = closeLb;
  $('lightbox').onclick = function (e) {
    if (e.target === $('lightbox') || e.target === $('lb-stage')) closeLb();
  };
  $('lb-img').onclick = function () {
    var img = $('lb-img');
    var actual = img.classList.toggle('actual');
    img.classList.toggle('fit', !actual);
  };
  document.addEventListener('keydown', function (e) {
    if ($('lightbox').hidden) return;
    if (e.key === 'Escape') closeLb();
    else if (e.key === 'ArrowLeft') step(-1);
    else if (e.key === 'ArrowRight') step(1);
  });

  // ── 初始化 ──
  var initialOpen = params.get('open');
  load(curDir).then(function () {
    if (!initialOpen || !data) return;
    for (var i = 0; i < data.images.length; i++) {
      if (data.images[i].name === initialOpen) { openLightbox(i); break; }
    }
  });
})();
</script>
</body>
</html>
`;

// ── HTTP 处理 ────────────────────────────────────────────────
async function handler(req, res) {
  const headOnly = req.method === 'HEAD';
  try {
    if (req.method !== 'GET' && req.method !== 'HEAD') {
      return sendText(res, 405, '仅支持 GET/HEAD', false);
    }
    const url = new URL(req.url, 'http://localhost');
    const pathname = url.pathname;

    // 首页
    if (pathname === '/' || pathname === '/index.html') {
      res.writeHead(200, {
        'Content-Type': 'text/html; charset=utf-8',
        'Content-Length': Buffer.byteLength(HTML),
        'Cache-Control': 'no-store',
      });
      return res.end(headOnly ? undefined : HTML);
    }

    // 目录列表
    if (pathname === '/api/list') {
      const clean = sanitizeRel(url.searchParams.get('dir') || '');
      if (clean === null) return sendJson(res, 403, { error: '禁止访问该路径' }, headOnly);
      const r = await listDir(clean);
      return sendJson(res, r.status, r.body, headOnly);
    }

    // 图片文件
    if (pathname.startsWith('/f/')) {
      let rel;
      try {
        rel = decodeURIComponent(pathname.slice(3));
      } catch {
        return sendText(res, 400, '路径编码错误', headOnly);
      }
      const clean = sanitizeRel(rel);
      if (!clean) return sendText(res, 403, '禁止访问该路径', headOnly);
      const full = resolveSafe(clean);
      if (!full) return sendText(res, 403, '禁止访问该路径', headOnly);
      const ext = path.extname(clean).toLowerCase();
      if (!IMAGE_EXTS.has(ext)) return sendText(res, 403, '仅允许访问图片文件', headOnly);
      let st;
      try {
        st = await fsp.stat(full);
      } catch {
        return sendText(res, 404, '文件不存在', headOnly);
      }
      if (!st.isFile()) return sendText(res, 404, '文件不存在', headOnly);

      const headers = {
        'Content-Type': MIME[ext] || 'application/octet-stream',
        'Content-Length': st.size,
        'Cache-Control': 'no-cache',
      };
      // 直接打开 SVG 时禁止脚本执行
      if (ext === '.svg') {
        headers['Content-Security-Policy'] = "default-src 'none'; style-src 'unsafe-inline'; sandbox";
      }
      res.writeHead(200, headers);
      if (headOnly) return res.end();
      const stream = fs.createReadStream(full);
      stream.on('error', () => res.destroy());
      stream.pipe(res);
      return;
    }

    return sendText(res, 404, '404 Not Found', headOnly);
  } catch (err) {
    console.error('请求处理出错:', err);
    if (!res.headersSent) res.writeHead(500, { 'Content-Type': 'text/plain; charset=utf-8' });
    res.end('服务器内部错误');
  }
}

// ── 启动 ────────────────────────────────────────────────────
function listenOn(p, h) {
  return new Promise((resolve, reject) => {
    const srv = http.createServer(handler);
    srv.once('error', reject);
    srv.listen(p, h, () => {
      srv.removeListener('error', reject);
      resolve(srv);
    });
  });
}

let srv = null;
let actualPort = port;
for (let i = 0; i < 20 && !srv; i++) {
  try {
    srv = await listenOn(actualPort, host);
  } catch (e) {
    if (e.code === 'EADDRINUSE' && port !== 0) {
      actualPort++;
      continue;
    }
    throw e;
  }
}
if (!srv) {
  console.error('端口 ' + port + ' 起连续 20 个端口均被占用，请用 --port 指定其他端口');
  process.exit(1);
}
actualPort = srv.address().port;

function lanAddresses() {
  const out = [];
  const ifaces = os.networkInterfaces();
  for (const name of Object.keys(ifaces)) {
    for (const info of ifaces[name] || []) {
      if (info.family === 'IPv4' && !info.internal) out.push({ name, address: info.address });
    }
  }
  return out;
}

const wildcard = host === '0.0.0.0' || host === '::';
const base = 'http://' + (wildcard ? '127.0.0.1' : host) + ':' + actualPort;
const lans = wildcard ? lanAddresses() : [];

console.log('');
console.log('图片预览服务已启动');
console.log('  根目录: ' + root);
console.log('  本机:   ' + base + '/');
for (const l of lans) {
  console.log('  局域网: http://' + l.address + ':' + actualPort + '/   (' + l.name + ')');
}
if (wildcard && lans.length) {
  console.log('  (局域网设备访问不通时，检查 Windows 防火墙是否放行 Node.js)');
}
if (initialOpen) {
  console.log('  打开:   ' + base + '/?open=' + encodeURIComponent(initialOpen));
  for (const l of lans) {
    console.log('  打开:   http://' + l.address + ':' + actualPort + '/?open=' + encodeURIComponent(initialOpen));
  }
}
if (actualPort !== port) {
  console.log('  (端口 ' + port + ' 被占用，已改用 ' + actualPort + ')');
}
console.log('  按 Ctrl+C 停止');
console.log('');
