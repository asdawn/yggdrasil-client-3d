// tools/godot/vergen.mjs — P6 B5 版本烘焙：把"这个包是哪份数据+哪堆图"写进 godot/gen/build_info.gd
// 用法：
//   node tools/godot/vergen.mjs                    # 烘焙真值（git describe + 资源指纹 + dataspec 摘要）
//   node tools/godot/vergen.mjs --ver=0.6.0-b1     # 覆盖版本号（导出脚本走这条）
//   node tools/godot/vergen.mjs --dev              # 还原仓库默认值（提交前跑这个，B0 的老教训）
//   node tools/godot/vergen.mjs --out=<path>       # 写到别处（预览用，不动工作区）
// 为什么要三个值：CLIENT_VER 只能说明"代码来自哪次提交"，改了 dataspec 或换贴图它不变；
// SPEC_DIGEST 由服务端 -print-digest 给（唯一实现，不在 Node 里重写一遍哈希，免得两端口径漂移），
// ASSET_VER 是 assets 目录的内容指纹——换包即变，玩家报"连不上"时一眼分清是数值旧还是图旧。
import { spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import { existsSync, readFileSync, readdirSync, statSync, writeFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { repoRoot } from "../reporoot.mjs";

const root = repoRoot(fileURLToPath(import.meta.url));
const opt = (name, dflt) => {
  for (const a of process.argv.slice(2)) if (a.startsWith(`--${name}=`)) return a.slice(name.length + 3);
  return dflt;
};
const has = (name) => process.argv.slice(2).includes(`--${name}`);
const profile = opt("profile", "legacy");
const outPath = opt("out", profile === "next"
  ? path.join(root, "src", "godot", "next", "gen", "build_info.gd")
  : path.join(root, "src", "godot", "gen", "build_info.gd"));
const assetDir = opt("assets", profile === "next"
  ? path.join(root, "src", "godot", "next", "assets")
  : path.join(root, "src", "godot", "assets"));
const serverBin = ["reliquia-server.exe", "reliquia-server"]
  .map((n) => path.join(root, "builds", "server", n))
  .find(existsSync) || "";
const specDir = opt("dataspec", path.join(root, "../../yggdrasil/next", "settings", profile === "next" ? "dataspec_next" : "dataspec"));
const asDev = has("dev");
if (profile === "next") {
  const norm = path.normalize(outPath).replace(/\\/g, "/");
  if (!norm.includes("/godot/next/")) {
    console.error("vergen: --profile=next 必须 --out 到 src/godot/next/…");
    process.exit(2);
  }
}

const protoVer = asDev ? 1 : protoVerFromToml();
const ver = asDev ? "dev" : (opt("ver", "") || gitDescribe());
const assetVer = asDev ? "" : assetFingerprint();
const digest = asDev ? "" : specDigest();
const builtAt = asDev ? "" : new Date().toISOString().replace("T", " ").slice(0, 16) + " UTC";

writeFileSync(outPath, header(ver, builtAt) + [
  `const CLIENT_VER := "${ver}"`,
  `const EXPECT_PROTO_VER := ${protoVer} # 与 proto/proto.toml [meta].proto_ver 对齐，不符即弹更新提示（B5）`,
  `const ASSET_VER := "${assetVer}"   # 资源目录内容指纹（换贴图即变）`,
  `const SPEC_DIGEST := "${digest}" # 烘焙时的 dataspec 摘要（服务端 -print-digest 唯一实现）`,
  `const BUILT_AT := "${builtAt}"`,
  ``,
].join("\n"), "utf8");
console.log(`${outPath}\n  CLIENT_VER=${ver} ASSET_VER=${assetVer || "(dev 空)"} SPEC_DIGEST=${digest || "(dev 空)"} proto=${protoVer}`);

function header(v, at) {
  return `# gen/build_info.gd — 客户端构建标识（P6 B0 版本注入 / P6 B5 版本闸门）\n` +
    `# 本文件由 tools/godot/vergen.mjs 生成（导出脚本在打包前调用）；仓库里的默认值是 "dev"（手改无意义，会被覆盖）。\n` +
    `# ASSET_VER / SPEC_DIGEST 留空 = 开发包：服务端与本地都不做版本比对，\n` +
    `# 免得改一张表就把冒烟、robot、掌机固件一起锁在门外（判据见 session.version_block）。\n` +
    `# 生成时间 ${at || "-"}\nextends RefCounted\n\n`;
}

function gitDescribe() {
  const r = spawnSync("git", ["describe", "--tags", "--always"], { cwd: root, encoding: "utf8" });
  return (r.stdout || "").trim() || "0.0.0-unknown";
}

// proto_ver 从唯一事实源读，不抄第二份：抄了就会有天只改 toml 不改这里。
function protoVerFromToml() {
  const f = path.join(root, "../../yggdrasil/next", "src", "proto", "proto.toml");
  const m = readFileSync(f, "utf8").match(/\[meta\][\s\S]*?proto_ver\s*=\s*(\d+)/);
  if (!m) throw new Error("proto/proto.toml 里找不到 [meta].proto_ver");
  return Number(m[1]);
}

// dataspec 摘要：问服务端二进制要（-print-digest）。没编出来就报空并说明——
// 空值等于"这个包不做闸门"，宁可比对失效，也不要拿一份错的摘要把玩家挡在门外。
function specDigest() {
  if (!serverBin) {
    console.log("  ⚠ 未找到 server/bin/reliquia-server(.exe)，SPEC_DIGEST 留空（先 go build ./cmd/reliquia-server）");
    return "";
  }
  const args = profile === "next"
    ? ["-profile", "next", "-dataspec", specDir, "-print-digest"]
    : ["-print-digest", "-dataspec", path.relative(root, specDir) || "."];
  const r = spawnSync(serverBin, args, { cwd: root, encoding: "utf8" });
  const line = (r.stdout || "").trim().split("\n").pop() || "";
  // next rules digest 为 64 hex；legacy 为 16 hex
  const re = profile === "next" ? /^[0-9a-f]{64}$/ : /^[0-9a-f]{8,}$/;
  if (r.status !== 0 || !re.test(line)) {
    console.log(`  ⚠ -print-digest 失败（${(r.stderr || r.stdout || "").trim().split("\n").pop() || r.status}），SPEC_DIGEST 留空`);
    return "";
  }
  return line;
}

// 资源指纹：排序后的 "相对路径:单文件sha256" 再哈希。
// 只吃真资源，跳过 .import（Godot 生成的派生元数据，改引擎版本会整体抖动）。
function assetFingerprint() {
  if (!existsSync(assetDir)) {
    console.log(`  ⚠ 资源目录不存在：${assetDir}，ASSET_VER 留空`);
    return "";
  }
  const files = [];
  (function walk(d) {
    for (const n of readdirSync(d)) {
      const p = path.join(d, n);
      if (statSync(p).isDirectory()) walk(p);
      else if (!p.endsWith(".import")) files.push(p);
    }
  })(assetDir);
  if (!files.length) {
    console.log("  ⚠ 资源目录里没有文件，ASSET_VER 留空");
    return "";
  }
  const h = createHash("sha256");
  for (const f of files.sort()) {
    // 相对资源目录（不是仓库根）：换台机器、换个工作区路径都不该让指纹抖一下。
    h.update(path.relative(assetDir, f).replace(/\\/g, "/") + ":");
    h.update(createHash("sha256").update(readFileSync(f)).digest("hex"));
  }
  return h.digest("hex").slice(0, 12);
}
