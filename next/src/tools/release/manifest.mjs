// tools/release/manifest.mjs — P6 C0-4 分发闭环的"给"这一半：把 build/ 里的产物变成一份机器可读的 manifest。
//
// B5 只会说"你旧了，去这里"（0x8005 + 弹窗），但公网玩家看到之后无处可去——
// 没有下载页、没有 manifest 消费方、没有替换流程。这一条补齐：
//   manifest.json  = 最新发布（客户端"检查更新"吃它）
//   versions.json  = 历史（下载页列版本吃它）
//   index.html     = 下载页（和上面两个放同一个目录，任意静态站都能托管）
//
// 用法：
//   node tools/release/manifest.mjs                       # 扫 build/，写 manifest.json + versions.json
//   node tools/release/manifest.mjs --base-url=https://dl.example.com/reliquia/1.0.0/
//   node tools/release/manifest.mjs --page                # 顺手把下载页拷进 build/
//   node tools/release/manifest.mjs --check               # 复算 sha256 与 manifest/SHA256SUMS 对账（CI/发布前）
//   node tools/release/manifest.mjs --serve --port=8099   # 本机起个静态站，验页面与客户端拉取
//
// 判据（TODO_上线版本.md C0-4）：改一次版本号，旧包启动 10s 内拿到新包链接且 `sha256sum -c` 对得上。
import { spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import { createServer } from "node:http";
import { copyFileSync, existsSync, mkdirSync, readFileSync, readdirSync, statSync, writeFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { repoRoot } from "../reporoot.mjs";

const root = repoRoot(fileURLToPath(import.meta.url));
const argv = process.argv.slice(2);
const opt = (name, dflt) => {
  for (const a of argv) if (a.startsWith(`--${name}=`)) return a.slice(name.length + 3);
  return dflt;
};
const flag = (name) => argv.includes(`--${name}`);

const dir = path.resolve(root, opt("dir", "builds"));
if (!existsSync(dir)) fail(`没有导出目录 ${dir}（先跑 node tools/release/export.mjs）`);

// ---- 1. 版本与元数据（三个来源，别只信一个）----
let ver = opt("ver", "");
if (!ver) {
  const r = spawnSync("git", ["describe", "--tags", "--always"], { cwd: root, encoding: "utf8" });
  ver = (r.stdout || "").trim();
}
const channel = opt("channel", "beta");
const protoVer = Number((readText(path.join(root, "../../yggdrasil/next", "src", "proto", "proto.toml")).match(/^proto_ver\s*=\s*(\d+)/m) || [, "0"])[1]);
// build_info.gd 是导出时烘焙的那份（vergen.mjs 写）；仓库默认值 "dev"/空串要如实带出去，别假装知道。
const bi = readText(path.join(root, "src", "godot", "gen", "build_info.gd"));
const baked = (k) => (bi.match(new RegExp(`const ${k} := "([^"]*)"`)) || [, ""])[1];
const bakedNum = (k) => (bi.match(new RegExp(`const ${k} := (\\d+)`)) || [, "0"])[1];
const clientVer = baked("CLIENT_VER") || ver;
const assetVer = baked("ASSET_VER");
const specDigest = baked("SPEC_DIGEST");
const builtAt = new Date().toISOString().replace("T", " ").slice(0, 16) + "Z";

// ---- 2. 扫产物：只认 Reliquia-<ver>-<os>.zip 这个命名（export.mjs 就这么打的名）----
const all = readdirSync(dir).filter((f) => /^Reliquia-.*\.zip$/.test(f)).sort();
if (!all.length) fail(`${dir} 里没有 Reliquia-*.zip（--no-zip 导出的话补跑一次打包）`);
const verOf = (f) => f.replace(/^Reliquia-/, "").replace(/-(win|linux)\.zip$/, "");
const osOf = (f) => (/-(win)\.zip$/.test(f) ? "windows" : /-(linux)\.zip$/.test(f) ? "linux" : "");
// 指定了 --ver 就只发那一版；没指定则取"最新的一版"（按数字比，不按字符串，否则 -p10 排在 -p9 前面）
const want = opt("ver", "");
const latest = all.map(verOf).sort(cmpVer).pop();
const pick = want || latest;
const files = all.filter((f) => verOf(f) === pick).map((f) => {
  const p = path.join(dir, f);
  return { name: f, os: osOf(f), size: statSync(p).size, sha256: sha256(p) };
});
if (!files.length) fail(`没有版本 ${pick} 的产物（build/ 里有：${[...new Set(all.map(verOf))].join(" ")}）`);

// 空 --base-url 时保持**真相对**（就是文件名），不要退化成 "/xxx.zip"：
// 根相对路径在子目录托管（GitHub Pages 的 /repo/、CDN 的 /dl/game/）下必然 404，
// 而文件名由页面按自身位置解析、由客户端按 manifest 地址解析，两边都对。
const baseUrl = opt("base-url", "").replace(/\/?$/, (m) => (m ? "/" : ""));
const notesUrl = opt("notes-url", "");
const manifest = {
  schema: 1,
  ver: pick,
  channel,
  built_at: builtAt,
  proto_ver: protoVer,
  spec_digest: specDigest,
  asset_ver: assetVer,
  client_ver: clientVer,
  base_url: baseUrl,
  notes_url: notesUrl,
  // 客户端拿这三条决定"要不要催"：低于 min_ver 直接拦，低于 latest 只提示。
  min_ver: opt("min-ver", ""),
  files: files.map((f) => ({ ...f, url: baseUrl + f.name })),
};
const out = path.join(dir, opt("out", "manifest.json"));
const histPath = path.join(dir, opt("history", "versions.json"));
const history = upsertHistory(histPath, manifest);

// ---- 3. --check：复算 sha256，跟 manifest 与 SHA256SUMS.txt 三方对账 ----
if (flag("check")) process.exit(check(out, histPath, dir));

writeFileSync(out, JSON.stringify(manifest, null, 2) + "\n", "utf8");
log(`manifest ${pick}：${files.length} 个产物 → ${out}`);
for (const f of files) log(`  ${f.name}  ${(f.size / 1048576).toFixed(1)} MB  sha256 ${f.sha256.slice(0, 16)}…`);
log(`versions.json：${history.length} 个版本（最新 ${history[0].ver}）→ ${histPath}`);
if (!baseUrl) log("提示：没给 --base-url，url 是相对文件名——静态托管时 manifest.json 与 zip 放同一目录即可；" +
  "分目录/CDN 就重跑一次带上 --base-url=https://…/");

if (flag("page")) {
  const src = path.join(here, "page", "index.html");
  if (!existsSync(src)) fail(`下载页模板缺失：${src}`);
  copyFileSync(src, path.join(dir, "index.html"));
  log(`下载页 → ${path.join(dir, "index.html")}（和 manifest.json/versions.json/zip 一起传上去就行）`);
}

if (flag("serve")) serve(dir, Number(opt("port", "8099")));

// ---------------------------------------------------------------- 细节
function upsertHistory(p, m) {
  const list = readJson(p) || [];
  const row = {
    ver: m.ver, channel: m.channel, built_at: m.built_at, notes_url: m.notes_url,
    proto_ver: m.proto_ver, spec_digest: m.spec_digest, asset_ver: m.asset_ver,
    files: m.files.map((f) => ({ name: f.name, os: f.os, size: f.size, sha256: f.sha256, url: f.url })),
  };
  const rest = list.filter((x) => x && x.ver !== m.ver);
  const next = [row, ...rest].sort((a, b) => cmpVer(b.ver, a.ver)).slice(0, Number(opt("keep", "20")));
  writeFileSync(p, JSON.stringify(next, null, 2) + "\n", "utf8");
  return next;
}

// check 存在的意义：发布出去的包 sha 对不上，比没有包更坏——玩家下完解压失败，只会怀疑我们。
function check(manifestPath, histFile, d) {
  let bad = 0;
  const m = readJson(manifestPath);
  if (!m) { console.error(`✗ 没有 ${manifestPath}（先不带 --check 跑一次生成）`); return 1; }
  for (const f of m.files) {
    const p = path.join(d, f.name);
    if (!existsSync(p)) { console.error(`✗ ${f.name} 不在 ${d}（manifest 指向的文件没了）`); bad++; continue; }
    const got = sha256(p);
    if (got !== f.sha256) { console.error(`✗ ${f.name} sha256 不符\n    manifest ${f.sha256}\n    实际     ${got}`); bad++; continue; }
    if (statSync(p).size !== f.size) { console.error(`✗ ${f.name} 大小不符（manifest ${f.size}，实际 ${statSync(p).size}）`); bad++; continue; }
    console.log(`✓ ${f.name}  ${(f.size / 1048576).toFixed(1)} MB  ${got.slice(0, 16)}…`);
  }
  const sums = readText(path.join(d, "SHA256SUMS.txt"));
  if (sums) {
    const map = new Map();
    for (const line of sums.split(/\r?\n/)) {
      const mm = line.match(/^([0-9a-f]{64})\s+\*\s*(.+)$/) || line.match(/^([0-9a-f]{64})\s{2}(.+)$/);
      if (mm) map.set(mm[2].replace(/\\/g, "/").split("/").pop(), mm[1]);
    }
    for (const f of m.files) {
      if (map.get(f.name) && map.get(f.name) !== f.sha256) {
        console.error(`✗ ${f.name} 与 SHA256SUMS.txt 不一致（两个清单有一个是旧的）`); bad++;
      }
    }
    console.log(`SHA256SUMS.txt：${map.size} 条，与 manifest 交叉核对${bad ? "有出入" : "一致"}`);
  } else {
    console.log("注：没有 SHA256SUMS.txt（export.mjs 会生成；手工放 zip 进目录时记得补）");
  }
  const hist = readJson(histFile) || [];
  if (!hist.some((x) => x.ver === m.ver)) { console.error(`✗ versions.json 里没有 ${m.ver}（历史与最新脱节）`); bad++; }
  if (bad) { console.error(`\n✗ 对账失败 ${bad} 项——别发这一版`); return 1; }
  console.log(`\n✓ manifest/versions/SHA256SUMS 三方一致（${m.ver}）`);
  console.log(`  玩家侧校验：cd 下载目录 && sha256sum -c SHA256SUMS.txt（Windows 用 certutil -hashfile <文件> SHA256）`);
  return 0;
}

// 一个几十行的静态站：验下载页与客户端拉取用，不是给公网跑的（公网交给 nginx/CDN/对象存储）。
function serve(d, port) {
  const types = { ".html": "text/html; charset=utf-8", ".json": "application/json; charset=utf-8", ".txt": "text/plain; charset=utf-8" };
  createServer((req, res) => {
    const name = decodeURIComponent((req.url || "/").split("?")[0]).replace(/^\/+/, "") || "index.html";
    const p = path.resolve(d, name);
    if (!p.startsWith(path.resolve(d) + path.sep) || !existsSync(p) || !statSync(p).isFile()) {
      res.writeHead(404, { "content-type": "text/plain; charset=utf-8" }); res.end("404\n"); return;
    }
    res.writeHead(200, { "content-type": types[path.extname(p)] || "application/octet-stream", "access-control-allow-origin": "*" });
    res.end(readFileSync(p));
  }).listen(port, "127.0.0.1", () => log(`本机静态站 http://127.0.0.1:${port}/　目录 ${d}\n  下载页 http://127.0.0.1:${port}/index.html　manifest http://127.0.0.1:${port}/manifest.json`));
}

function readJson(p) {
  if (!existsSync(p)) return null;
  try { return JSON.parse(readFileSync(p, "utf8")); } catch (e) { fail(`${p} 解析失败：${e.message}`); }
}
function readText(p) { return existsSync(p) ? readFileSync(p, "utf8") : ""; }
function sha256(f) { return createHash("sha256").update(readFileSync(f)).digest("hex"); }
// 版本比较要同时吃 "1.0.0"、"v0.5-p5-20-g31ffba4" 和 "0.6.0-b1"：取里面所有数字段，逐段比。
function cmpVer(a, b) {
  const na = String(a).match(/\d+/g) || ["0"], nb = String(b).match(/\d+/g) || ["0"];
  for (let i = 0; i < Math.max(na.length, nb.length); i++) {
    const d = (Number(na[i]) || 0) - (Number(nb[i]) || 0);
    if (d) return d;
  }
  return String(a) < String(b) ? -1 : String(a) > String(b) ? 1 : 0;
}
function log(m) { console.log(m); }
function fail(m) { console.error(m); process.exit(1); }
