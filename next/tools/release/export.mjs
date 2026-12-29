// src/tools/release/export.mjs — P6 §7 切口 5 + B0 版本注入：一条命令产出可双击的内测包
// 用法：
//   node src/tools/release/export.mjs                 # 双端导出（Win + Linux）+ 打 zip + SHA256
//   node src/tools/release/export.mjs --only=win      # 只导 Windows
//   node src/tools/release/export.mjs --no-zip        # 只导出，不打包
//   node src/tools/release/export.mjs --ver=0.6.0-b1  # 覆盖版本号（默认取 git describe）
//   node src/tools/release/export.mjs --base-url=https://dl.example.com/reliquia/ --notes-url=https://…/changelog
//                                                 # P6 C0-4：清单里的下载直链前缀 / 版本说明页（喂下载页与客户端）
//   node src/tools/release/export.mjs --min-ver=0.5.0 # P6 C0-4：低于该版的客户端会被服务端拦，提前写进清单
//   node src/tools/release/export.mjs --no-manifest   # 跳过 manifest.json/versions.json/下载页（默认会生成并 --check 对账）
// 前置：Godot 4.4.1 导出模板已安装（脚本会检查并给出一次性安装指引）；
//       exe 图标/版本戳需要 builds/toolchain/godot/rcedit.exe（缺了只告警，不影响导出）。
import { spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import { copyFileSync, existsSync, mkdirSync, readdirSync, readFileSync, rmSync, statSync, writeFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { repoRoot } from "../reporoot.mjs";

const root = repoRoot(fileURLToPath(import.meta.url));
const GODOT_VER = "4.4.1"; // 与 tools/godot 引擎版本、导出模板目录名保持一致
const args = new Set(process.argv.slice(2));
const opt = (name, dflt) => {
  for (const a of process.argv.slice(2)) if (a.startsWith(`--${name}=`)) return a.slice(name.length + 3);
  return dflt;
};

const godot = opt("godot", process.env.GODOT ||
  path.join(root, "builds", "toolchain", "godot", "Godot_v4.4.1-stable_win64_console.exe"));
if (!existsSync(godot)) fail(`找不到 Godot 控制台版：${godot}\n可用 --godot=<path> 或环境变量 GODOT 指定。`);

// ---- 0. 版本号 ----
let ver = opt("ver", "");
if (!ver) {
  const r = spawnSync("git", ["describe", "--tags", "--always"], { cwd: root, encoding: "utf8" });
  ver = (r.stdout || "").trim() || "0.0.0-unknown";
}
const numVer = numeric(ver); // Windows 资源字段只吃 x.y.z[.w]
const builtAt = new Date().toISOString().replace("T", " ").slice(0, 16) + " UTC";

// ---- 1. 导出模板自检（缺了就给指引，别让用户看到 Godot 的静默失败）----
const tplDir = path.join(process.env.APPDATA || "", "Godot", "export_templates", `${GODOT_VER}.stable`);
const needTpl = { win: "windows_release_x86_64.exe", linux: "linux_release.x86_64" };
const have = existsSync(tplDir) ? readdirSync(tplDir) : [];
for (const [k, f] of Object.entries(needTpl)) {
  if (!have.includes(f)) {
    fail(`未找到 Godot ${GODOT_VER} 的 ${k} 导出模板（期望 ${tplDir}\\${f}）。\n` +
      `一次性安装（二选一）：\n` +
      `  A. 打开 Godot 编辑器 → Editor → Manage Export Templates → Download and install\n` +
      `  B. 下载 Godot_v${GODOT_VER}-stable_export_templates.tpz，解压出的 templates/* 全部放进上面那个目录`);
  }
}
if (!existsSync(path.join(path.dirname(godot), "rcedit.exe"))) {
  log(`⚠ 未找到 ${path.dirname(godot)}\\rcedit.exe：exe 图标与版本戳会被跳过（导出仍成功）。\n` +
      `  一次性补齐：下载 https://github.com/electron/rcedit/releases/download/v2.0.0/rcedit-x64.exe 改名为 rcedit.exe 放那儿`);
}

// ---- 2. 服务端先构建（P6 B5：版本注入要问它要 dataspec 摘要，顺序不能倒）----
log("② 构建服务端（-ldflags 注入 buildVer）…");
const go = spawnSync("go", ["version"], { cwd: path.join(root, "../../yggdrasil/next", "src", "server"), encoding: "utf8" });
if (go.error || go.status !== 0) fail("找不到 go 工具链，无法构建 builds/server/reliquia-server.exe");
// cmd 目录名与产物名不同（reliquia-server 同名，robot/terraingen 不带前缀），别混。
const goBins = [
  { dir: "reliquia-server", out: "reliquia-server.exe", ver: true },
  { dir: "robot", out: "reliquia-robot.exe" },
  { dir: "terraingen", out: "reliquia-terraingen.exe" },
  { dir: "reliquia-admin", out: "reliquia-admin.exe" }, // P6 B3 存档运维（快照/回滚/对账）
];
for (const b of goBins) {
  const ld = b.ver ? ["-ldflags", `-X main.buildVer=${ver}`] : [];
  const r = spawnSync("go", ["build", ...ld, "-o", path.join(root, "builds", "server", b.out), `./cmd/${b.dir}`],
    { cwd: path.join(root, "../../yggdrasil/next", "src", "server"), encoding: "utf8" });
  if (r.status !== 0) fail(`go build ${b.dir} 失败：\n${(r.stderr || r.stdout || "").split("\n").slice(-15).join("\n")}`);
}
log(`  builds/server/reliquia-server.exe build=${ver}（-version 可验）`);

// ---- 2b. 版本注入：vergen 写 gen/build_info.gd（B5 起含 ASSET_VER / SPEC_DIGEST）----
log("③ 版本注入…");
run(process.execPath, [path.join("src", "tools", "godot", "vergen.mjs"), `--ver=${ver}`]);
const bi = readFileSync(path.join(root, "src", "godot", "gen", "build_info.gd"), "utf8");
const baked = (k) => (bi.match(new RegExp(`const ${k} := "([^"]*)"`)) || [, ""])[1];
const bakedNum = (k) => (bi.match(new RegExp(`const ${k} := (\\d+)`)) || [, "0"])[1];
const assetVer = baked("ASSET_VER"), specDigest = baked("SPEC_DIGEST");
patchPresets(numVer);
log(`  客户端 ${ver}（资源版本戳 ${numVer}）· 构建时间 ${builtAt}`);
log(`  ASSET_VER=${assetVer || "(空)"} SPEC_DIGEST=${specDigest || "(空)"} → 服务端可用 -asset-ver/-strict-* 闸门`);

// ---- 4. 资源先 import 一遍（新增 PNG 不 --import 会被导出成缺资源）----
log("④ 资源导入…");
run(godot, ["--headless", "--path", path.join(root, "src", "godot"), "--import"], { allowFail: true });

// ---- 4. 双端导出 ----
const targets = [];
const only = opt("only", "");
if (only === "" || only === "win") targets.push({ preset: "Windows Desktop", dir: path.resolve(root, opt("dir", path.join("builds", "win"))), exe: "ReliquiaPC.exe", os: "win" });
if (only === "" || only === "linux") targets.push({ preset: "Linux/X11", dir: path.resolve(root, opt("linuxDir", path.join("builds", "linux"))), exe: "ReliquiaLinux.x86_64", os: "linux" });

for (const t of targets) {
  log(`⑤ 导出 ${t.preset}…`);
  mkdirSync(t.dir, { recursive: true });
  run(godot, ["--headless", "--path", path.join(root, "src", "godot"), "--export-release", t.preset, path.join(t.dir, t.exe)]);
  if (!existsSync(path.join(t.dir, t.exe))) fail(`Godot 声称导出完成但没有 ${path.join(t.dir, t.exe)}`);
  // P6 C0-4：ca.crt 打进分发包。C0-1/C0-2 的尾巴是"让玩家自己找服主拿证书"，
  // 而证书本身是公开材料（只有公钥），随包走不增加泄露面，却省掉新手最卡的那一步。
  // 只带当前这台机器签的那份，并在说明里写清"连别人的服要覆盖"——否则换服后
  // 玩家会拿着我们的开发 CA 去验公网证书，得到一句看不懂的"握手失败"。
  const ca = path.join(root, "server", "tls", "ca.crt");
  t.ca = existsSync(ca);
  if (t.ca) copyFileSync(ca, path.join(t.dir, "ca.crt"));
  // P6 C1-5：字库是 Noto Sans CJK SC 的子集，许可为 SIL OFL 1.1——OFL 的硬条件是
  // "再分发时必须随附许可原文"。pck 里那份（export_presets.cfg 的 include_filter="*.txt"）
  // 玩家看不见摸不着，所以 zip 根目录再放一份人眼可读的，和 ca.crt 同级。
  const ofl = path.join(root, "src", "godot", "assets", "fonts", "OFL-NotoSansCJK.txt");
  if (!existsSync(ofl)) fail(`缺字库许可 ${ofl}：随包分发 OFL 字体是硬要求（见 godot/assets/fonts/README.md）`);
  copyFileSync(ofl, path.join(t.dir, "OFL-NotoSansCJK.txt"));
  // P6 C4：玩家须知/协议/隐私随包（判据"随包发布"）。首屏按钮读的是包内常量副本
  // （godot/notice_text.gd），zip 里这份给人眼与转发用。
  const notice = path.join(root, "docs", "玩家须知与用户协议.txt");
  if (!existsSync(notice)) fail(`缺 ${notice}：内测随包必带（见 TODO C4）`);
  copyFileSync(notice, path.join(t.dir, "玩家须知与用户协议.txt"));
  writeFileSync(path.join(t.dir, "启动说明.txt"), readme(t, ver), "utf8");
}
writeFileSync(path.join(root, "builds", "CHANGELOG-内测.txt"), changelog(ver), "utf8");

// ---- 5. 打 zip ----
const zips = [];
if (args.has("--no-zip")) { log("（--no-zip：跳过打包）"); }
else {
  log("⑥ 打包 zip…");
  for (const t of targets) {
    const zip = path.resolve(root, "builds", `Reliquia-${ver}-${t.os === "win" ? "win" : "linux"}.zip`);
    if (existsSync(zip)) rmSync(zip);
    const ps = spawnSync("powershell", ["-NoProfile", "-Command",
      `Compress-Archive -Path '${t.dir.replace(/'/g, "''")}\\*' -DestinationPath '${zip.replace(/'/g, "''")}' -Force`],
      { shell: false, encoding: "utf8" });
    if (ps.status !== 0 || !existsSync(zip)) fail(`打包失败：${ps.stderr || ps.stdout || zip + " 不存在"}`);
    zips.push(zip);
  }
}

// ---- 6. SHA256SUMS（覆盖 zip 与裸产物，玩家/我们自己都能验）----
log("⑦ SHA256SUMS…");
const sums = [];
const sumTargets = [...zips, path.join(root, "builds", "CHANGELOG-内测.txt"),
  ...targets.flatMap((t) => readdirSync(t.dir).map((f) => path.join(t.dir, f)))];
for (const f of sumTargets) {
  if (!statSync(f).isFile()) continue;
  sums.push(`${sha256(f)}  ${path.relative(path.join(root, "builds"), f).replace(/\\/g, "/")}`);
}
writeFileSync(path.join(root, "builds", "SHA256SUMS.txt"), sums.join("\n") + "\n", "utf8");
log(`  ${sums.length} 条 → build/SHA256SUMS.txt`);

// ---- 7. 版本清单（P6 C0-4）：build/ 变成"能直接扔上静态站"的一坨 ----
// 顺序不能反：manifest.mjs 吃的是已经写好的 zip + SHA256SUMS.txt（它要交叉对账）。
// --check 一起跑：判据是"sha256sum -c 对得上"，那就在这次导出里当场验一遍，
// 而不是等玩家下载完才发现我们发出去的是一个装不上的包。
if (zips.length && !args.has("--no-manifest")) {
  log("⑧ manifest.json / versions.json / 下载页…");
  const a = [path.join(here, "manifest.mjs"), `--ver=${ver}`, "--page", "--check"];
  for (const k of ["base-url", "notes-url", "min-ver"]) {
    const v = opt(k, "");
    if (v !== "") a.push(`--${k}=${v}`);
  }
  const out = run(process.execPath, a);
  log(out.split("\n").filter((l) => /^[✓✗‖\s]/.test(l) && l.trim()).slice(-8).map((l) => "  " + l.trim()).join("\n"));
  log("  发布：把 builds/ 里的 index.html + manifest.json + versions.json + *.zip + SHA256SUMS.txt 传到同一个静态目录，" +
    "服务端 -update-url 指到那个目录即可。");
}

done(targets, zips);

function done(ts, zs) {
  for (const t of ts) {
    const files = readdirSync(t.dir).map((f) => `  ${f}  ${(statSync(path.join(t.dir, f)).size / 1048576).toFixed(1)} MB`);
    log(`导出目录（${t.os}）：${t.dir}\n${files.join("\n")}`);
  }
  for (const z of zs) log(`内测包：${z}  (${(statSync(z).size / 1048576).toFixed(1)} MB)`);
}

function readme(t, v) {
  if (t.os === "win") return `遗迹传说 Reliquia · PC 内测包 ${v}

1) 先启动服务端（在仓库根目录）：
   builds\\server\\reliquia-server.exe -dataspec settings\\dataspec -listen 127.0.0.1:7777 -savedb=server\\savedb -lua src\\scripts\\combat.lua -maps royalia,grassland,cave,frostvalley,elfwood -allow-gm -gm-accounts=你的昵称
   · 要让别的机器连（P6 C0-2）：别手敲这一长串，用 src\\deploy\\run.sh（Git Bash 即可）——它默认开 TLS 口、
     带 -public-addr、缺证书现签，并把"运维口绑公网必须配口令"提前挡掉：
       RELIQUIA_PUBLIC_ADDR=game.example.com:7789 RELIQUIA_HTTP_USER=ops RELIQUIA_HTTP_PASS=… bash src/deploy/run.sh -check
     体检没问题就去掉 -check 真跑；Linux 上另有 src\\deploy\\reliquia-server.service（systemd），端口与防火墙见 docs\\deploy\\README.md
   · P6 B1 起默认开账号表：savedb/accounts.json（argon2id 口令 + 随机 token），-accounts=off 才回到开发放行模式
   · 同账号二次进场会顶号（旧端收"在别处登录"并下线），-top-login=false 关闭
   · -gm-accounts 留空 = -allow-gm 一开就全员可用 GM（内部自测），给真人务必填白名单
2) 双击 ReliquiaPC.exe。默认连 127.0.0.1:7777，角色名 Player。
   首次进入本机自动生成登录口令（右下角提示 + 聊天栏完整一行），存 user://reliquia_token.json；
   换设备/重装要登同一账号，用 --pass=那个口令。
2b) 版本闸门（P6 B5，本包烘焙值：资源 ${assetVer || "未烘焙"} / 数值 ${specDigest || "未烘焙"}）：
   想让旧包拿到明确提示而不是"卡在建立角色"，服务端加
     -strict-digest -strict-asset -asset-ver ${assetVer || "<本包 ASSET_VER>"} -update-url http://你的下载地址/
   闸门只拒"上报了版本且对不上"的客户端；开发包/robot/掌机固件上报为空，照常放行。
   本包与本机服务端同一次导出产出，直接开闸门是安全的；混用旧包时先别开。
3) 连别的服务器：ReliquiaPC.exe -- --host=1.2.3.4 --port=7777 --name=你的昵称 --class=1 --pass=口令
   （--class 1=战士 2=法师 3=弓手；--goto=royalia 可直接跳图，仅调试用）
3b) 连正式对外的服务器（P6 C0-2 起的标准接法，走 TLS 口，口令不再明文上网）：
    ReliquiaPC.exe -- --host=game.example.com --tls-port=7789 --tls --tls-ca=ca.crt --name=你的昵称
    · ca.crt ${t.ca ? "已随本包附上（导出时本机 server\\tls\\ca.crt 的那份）。连别人的服要用「那台服」的 ca.crt 覆盖同名文件——证书里的名字对不上就会「握手失败」"
      : "找服主拿（服务端 server\\tls\\ca.crt），和 exe 放同一目录就行；本次导出时本机没有 server\\tls\\ca.crt，所以包里没带"}
      F6「传输」那行绿色
      "已加密并校验证书"才算接对；黄色"未校验证书"=没带 --tls-ca；红色"握手失败"=CA 不是那台的，
      或证书里没有你写的这个名字（这时加 --tls-host=<证书里的名字>）
    · 服主侧：--host 要填的是服务端日志「玩家连接地址」那一行，不是 -listen 的 0.0.0.0（照抄必然连不上）
4) 键位：WASD 移动 · Space 战斗 · Tab/左键 选怪 · 1-4 技能 · Z/X/C/V 加点 · R 复活
        F1 状态 · F2/I 背包 · F3 技能 · M 地图 · F6 系统 · F7 挂机 · E 交互 · Enter 聊天 · G 接受组队 · \` GM 台
5) 版本对不对：F6 系统屏"版本：服 x / 客 y / proto 1" + "资源：服 x / 客 y"两行可核对；
   版本对不上会直接弹"客户端需更新"并停止重连（不会卡在建立角色）。
6) 出错了看右下角红字（错误码有中文文案），聊天栏也会留一条历史。
7) 存档运维（P6 B3）：服务端每 24h 自动快照到 savedb\\snap\\，停服再补一份，默认保留 14 份。
   builds\\server\\reliquia-admin.exe -savedb server\\savedb -list       # 看可用时点
                                          -snapshot -label 上线前    # 手动全量快照
                                          -restore 20261212-0930 -yes # 回滚（务必先停服！）
                                          -verify -cred Alice        # 角色档摘要（版本/写次/等级/金币/所在图）
                                          -report -kind gold         # 审计流水按人净增量（对账）
   金币/强化/转职/跳图/GM/顶号都记在 savedb\\audit-YYYYMMDD.jsonl，出事按人按时间反查。
   强化与转职结果是即时落盘的（不等 5s 批量），kill -9 也不会回档这一笔。

7b) 出盘与探活（P6 C0-3，上线前必配，见 docs/deploy/BACKUP.md）：savedb\\snap 里的快照跟存档同一块盘，
    盘坏了两者一起没——所以每天一轮把它复制到另一块盘/网络盘，并顺手盖章校验：
      bash src/deploy/backup.sh                      # 环境变量 RELIQUIA_SAVEDB / RELIQUIA_BACKUP_DIR
      → 要看到「已出盘 …（目标侧 sha 复算通过）」，出现 ⚠ 同盘警告就是异地目录选错了
    服务真死了要有人知道（连续 3 次失败才喊，一次抖动不喊）：
      bash src/deploy/probe.sh                       # /healthz + 玩家侧 TCP + TLS 三条链路
      → 事故写 logs\\probe-alert.log，配 RELIQUIA_PROBE_WEBHOOK 还会 POST 一条
    整块盘没了的恢复：reliquia-admin.exe -savedb server\\savedb -backup-dir <异地> ^
      -restore-backup latest -yes（savedb 目录不存在也会新建；回滚前一定先停服）

8) 分发与更新（P6 C0-4）：本次导出在 builds\\ 里多放三个文件，和 zip 一起传到任意静态目录即可：
     index.html    给玩家的下载页（列版本、大小、sha256、下载按钮、校验方法）
     manifest.json 给客户端吃（F6「检查更新」和版本不符时的弹窗都拉它）
     versions.json 历史版本（下载页那个"历史版本"折叠）
   服务端 -update-url 指到那个目录（给目录、给 index.html、给 manifest.json 三种写法客户端都认）：
     -update-url https://dl.example.com/reliquia/
   玩家侧：F6 系统屏有"更新"一行，点「检查更新」→ 有新版出「打开下载页」；版本被服务端判定过旧时，
   弹窗里直接带最新包与下载直链。判据是"旧包启动 10s 内拿到新包链接"，本机实测约 30ms。
   客户端**不做自替换**：更新仍是"下载新包 → 解压 → 覆盖这个目录"，自动安装留到长期运营阶段再决策。
   发版前对账：node src/tools/release/manifest.mjs --check（复算 zip 的 sha256，与 manifest、SHA256SUMS 三方比，
   对不上非零退出）；玩家自己验：certutil -hashfile Reliquia-<版本>-win.zip SHA256 要等于页面上那串。
已知裁剪：建筑/怪物仍是占位图，无音频，无登录屏（内测 PC-only）。
`;
  return `遗迹传说 Reliquia · Linux 内测包 ${v}

1) 服务端（Linux 上直接跑仓库编出的 reliquia-server，或连别人的服）：
   ./builds/server/reliquia-server -dataspec settings/dataspec -listen 127.0.0.1:7777 -savedb=server/savedb -lua src/scripts/combat.lua -maps royalia,grassland,cave,frostvalley,elfwood -allow-gm -gm-accounts=你的昵称
   （账号表默认落在 server/savedb/accounts.json，同 PC 版说明）
   对外开服走部署面（P6 C0-2）：bash src/deploy/run.sh（TLS 口 + 公告地址 + 缺证书现签），
   systemd 用 src/deploy/reliquia-server.service，环境变量写 /etc/default/reliquia；端口与防火墙见 docs/deploy/README.md。
   -public-addr 填玩家真能连的域名/IP:端口，运维口一旦绑非回环就必须配 -http-user/-http-pass（否则拒绝启动）。
2) 客户端：
   chmod +x ReliquiaLinux.x86_64 && ./ReliquiaLinux.x86_64
   连别的服：./ReliquiaLinux.x86_64 -- --host=1.2.3.4 --port=7777 --name=你的昵称 --class=1 --pass=口令
   连 TLS 服：./ReliquiaLinux.x86_64 -- --host=game.example.com --tls-port=7789 --tls --tls-ca=ca.crt --name=你的昵称
   （--tls-ca 那份 ca.crt ${t.ca ? "已随本包附上（本机开发服签的那份）；连别人的服要用那台的 ca.crt 覆盖同名文件" : "找服主拿；本次导出时本机没有 server/tls/ca.crt，所以包里没带"}；
    F6「传输」绿色才是校验通过，红色"握手失败"多半是证书里没有你写的名字，加 --tls-host=<证书里的名字>）
   首次进入本机自动生成登录口令（聊天栏有完整一行），存 ~/.local/share/godot/app_userdata/…/reliquia_token.json
3) 需要 X11/Wayland + Vulkan；无 Vulkan 时加 --rendering-driver opengl3（引擎回退）。
4) 键位同 PC 版；F6 系统屏可核对"服/客/proto"三件套与资源版本。
4b) 版本闸门同 PC 版：-strict-digest -strict-asset -asset-ver ${assetVer || "<本包 ASSET_VER>"} -update-url <地址>
    （本包烘焙 资源 ${assetVer || "未烘焙"} / 数值 ${specDigest || "未烘焙"}；旧包会收到"请更新客户端"弹窗后断连）
5) 存档运维同 PC 版：./reliquia-admin -savedb ../savedb -list / -snapshot / -restore <时点> -yes / -verify / -report。

5b) 出盘与探活（P6 C0-3，见 docs/deploy/BACKUP.md）：savedb/snap 跟存档同一块盘，盘坏了两者一起没。
    每天一轮复制到另一块盘/网络盘并盖章校验，服务死了连续 3 次探不过就写事故文件 + 发通知：
      RELIQUIA_SAVEDB=server/savedb RELIQUIA_BACKUP_DIR=/mnt/nas/reliquia-bak src/deploy/backup.sh
      src/deploy/probe.sh            # /healthz + 玩家侧 TCP + TLS；RELIQUIA_PROBE_WEBHOOK 可选
    定时：sudo systemctl enable --now deploy 里的 reliquia-backup.timer reliquia-probe.timer
    （先 cp 到 /etc/systemd/system 并写 /etc/default/reliquia）；整块盘没了用
    ./reliquia-admin -savedb server/savedb -backup-dir <异地> -restore-backup latest -yes
已知裁剪：无音频，无登录屏；Linux 侧仅按需自测，问题优先看 PC 包。
`;
}

function changelog(v) {
  const r = spawnSync("git", ["log", "-14", "--pretty=%h %s"], { cwd: root, encoding: "utf8" });
  const lines = (r.stdout || "").trim().split("\n").filter(Boolean);
  return `遗迹传说 Reliquia · 内测版本说明 ${v}
构建时间：${builtAt}
协议版本：proto ${bakedNum("EXPECT_PROTO_VER")}（不符会被服务端直接断连并给文案）
数值表：dataspec digest ${specDigest || "未烘焙"}（F6 系统屏可见，服务端启动日志也有）
资源包：asset_ver ${assetVer || "未烘焙"}（换贴图即变；服务端 -asset-ver 对上才放行）

最近改动：
${lines.map((l) => "  " + l).join("\n")}

已知问题：建筑/怪物贴图未补齐；无音频；无登录屏（命令行指定 --host/--name）；
GM 指令在内测服仍开放（-allow-gm），别把端口裸露到公网。
反馈：游戏内聊天栏 /report 说明 + 现象截图（B9 落服务端日志），或内测群。
`;
}

function run(bin, a, o = {}) {
  const r = spawnSync(bin, a, { cwd: root, encoding: "utf8", maxBuffer: 64 << 20 });
  const out = `${r.stdout || ""}${r.stderr || ""}`;
  if (r.error) fail(`执行失败 ${bin}: ${r.error.message}`);
  if (r.status !== 0 && !o.allowFail) fail(`${bin} 退出码 ${r.status}：\n${out.split("\n").slice(-25).join("\n")}`);
  const errLines = out.split("\n").filter((l) => /SCRIPT ERROR|ERROR:|Cannot open/i.test(l));
  if (errLines.length) log(`  ⚠ ${errLines.length} 条引擎告警：\n${[...new Set(errLines)].slice(0, 6).map((l) => "    " + l).join("\n")}`);
  return out;
}
function patchPresets(num) {
  const f = path.join(root, "src", "godot", "export_presets.cfg");
  const src = readFileSync(f, "utf8");
  const out = src.replace(/application\/(file|product)_version="[^"]*"/g, `application/$1_version="${num}"`);
  if (out !== src) writeFileSync(f, out, "utf8");
}
function sha256(f) {
  return createHash("sha256").update(readFileSync(f)).digest("hex");
}
function numeric(v) {
  // git describe 常见形态 "v0.5-p5-2-gdd5ac17" / "0.6.0-b1"：Windows 资源字段要 x.y.z，缺位补 0
  const m = v.replace(/^v/, "").match(/(\d+)\.(\d+)(?:\.(\d+))?/);
  return m ? `${m[1]}.${m[2]}.${m[3] || 0}` : "0.0.0";
}
function log(m) { console.log(m); }
function fail(m) { console.error(m); process.exit(1); }
