// tools/godot/uidata2gd.mjs — dataspec → godot/ui_data.gd（P4 六屏只读表）
// 转 classes.toml 技能（职业→槽1..6，C2-3 起 skill_slot_cap=6）、portals.toml（传送点）、maps.toml（地图名）。
// 用法：node tools/godot/uidata2gd.mjs   （改表后必跑，同 items2gd 纪律）
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { repoRoot } from "../reporoot.mjs";

const root = repoRoot(fileURLToPath(import.meta.url));
const opt = (name, dflt) => {
  for (const a of process.argv.slice(2)) if (a.startsWith(`--${name}=`)) return a.slice(name.length + 3);
  return dflt;
};
const profile = opt("profile", "legacy");
const specRoot = opt("dataspec", path.join(root, "../../yggdrasil/next", "settings", profile === "next" ? "dataspec_next" : "dataspec"));
const outPath = opt("out", profile === "next"
  ? path.join(root, "src", "godot", "next", "gen", "ui_data.gd")
  : path.join(root, "src", "godot", "ui_data.gd"));
if (profile === "next") {
  const norm = path.normalize(outPath).replace(/\\/g, "/");
  if (!norm.includes("/godot/next/")) {
    console.error("uidata2gd: --profile=next 必须 --out 到 src/godot/next/…");
    process.exit(2);
  }
  // next 布局与旧单文件不同；B02 只锁出口，内容生成交 V01
  if (!existsSync(path.join(specRoot, "maps", "maps.toml"))) {
    console.error(`uidata2gd: 缺表 maps/maps.toml under ${specRoot}`);
    process.exit(2);
  }
  console.error("uidata2gd: next 投影改走服务端 -export-display（本脚本暂不生成 next UI 表）");
  process.exit(2);
}
const read = (f) => readFileSync(path.join(specRoot, f), "utf8").split(/\r?\n/);

// 极简 TOML 块扫描：仅处理 [[table]] + 单行 key = value（与 items2gd 同纪律）
function blocks(lines, tag) {
  const out = [];
  let cur = null;
  for (const raw of lines) {
    const line = raw.trim();
    if (line === `[[${tag}]]`) { cur = {}; out.push(cur); continue; }
    if (!cur || !line || line.startsWith("#") || line.startsWith("[")) continue;
    const m = line.match(/^([a-z_]+)\s*=\s*(.+)$/);
    if (!m) continue;
    const [, k, vraw] = m;
    const v = vraw.replace(/\s+#.*$/, "").trim();
    if (/^-?\d+(\.\d+)?$/.test(v)) cur[k] = v.includes(".") ? parseFloat(v) : parseInt(v, 10);
    else if (v === "true" || v === "false") cur[k] = v === "true";
    else cur[k] = v.replace(/^"|"$/g, "");
  }
  return out;
}

// ---- 技能：[[class]] 的 id + 其下 [[class.skill]] 依序=槽 1..6 ----
const classLines = read("classes.toml");
const skillRows = [];
let curCls = null;
for (const raw of classLines) {
  const line = raw.trim();
  if (line === "[[class]]") { curCls = { id: 0, skills: [], cur: null }; skillRows.push(curCls); continue; }
  if (!curCls) continue;
  if (line === "[[class.skill]]") { curCls.cur = {}; curCls.skills.push(curCls.cur); continue; }
  if (line.startsWith("[[")) { curCls.cur = null; continue; } // job_change 等其它子节
  if (!line || line.startsWith("#")) continue;
  const m = line.match(/^([a-z_]+)\s*=\s*(.+)$/);
  if (!m) continue;
  const [, k, vraw] = m;
  const v = vraw.replace(/\s+#.*$/, "").trim();
  if (/^-?\d+(\.\d+)?$/.test(v)) {
    const num = v.includes(".") ? parseFloat(v) : parseInt(v, 10);
    if (k === "id" && !curCls.cur) curCls.id = num;
    else if (curCls.cur) curCls.cur[k] = num;
  } else if (curCls.cur) curCls.cur[k] = v.replace(/^"|"$/g, "");
}
const byCls = {};
for (const c of skillRows) {
  if (!c.id) continue;
  // P6 B6-2：cd/delay 一起转过来，HUD 遮罩才有"该画多长"的初值（真值仍以 skill_cd 帧为准）。
  // 缺省与 server 侧 normalizeSkillTiming 同口径：cd 回落 [skill].default_cd_ms=500，delay 回落 0。
  byCls[c.id] = (c.skills || []).slice(0, 6).map((s, i) =>
    `{slot=${i + 1}, name="${s.key || "?"}", mult=${(s.mult ?? 0)}, hits=${s.hits ?? 1}, mp=${s.mp ?? 0}, shape="${s.shape || "point"}", tier=${s.tier ?? 1}, cd=${s.cd_ms ?? 500}, delay=${s.delay_ms ?? 0}}`);
}
const skillsGd = Object.entries(byCls)
  .map(([cid, arr]) => `  ${cid}: [${arr.join(", ")}],`)
  .join("\n");

// ---- 传送点 ----
const portals = blocks(read("portals.toml"), "portal").map((p, i) =>
  `  {key="${p.key}", name="${p.name}", map="${p.map}", to="${p.to}", level=${p.level ?? 0}},`);

// ---- 地图（id/key→中文名）----
const maps = blocks(read("maps.toml"), "map").map((m) =>
  `  ${m.id}: {key="${m.key}", name="${m.name}", biome="${m.biome}", safe=${m.safe ? 1 : 0}, w=${m.w}, h=${m.h}},`);

// ---- 错误码文案表（编号权威 = server/internal/gen/errors.go）----
// 两端不发散由 server/internal/gen/errors_test.go 对账：少一行/多一行都红。
const ERRORS = [
  [1, "协议版本不符：客户端过旧，请用仓库重新导出的版本"],
  [2, "指令时序异常（多为断线瞬间误操作），会自动重连"],
  [3, "职业不存在：请重新选择职业"],
  [4, "无法进入世界：角色数据异常或地图已满"],
  [5, "技能槽无效"],
  [6, "法力不足"],
  [7, "服务器未开放 GM 指令（或该账号不在 -gm-accounts 白名单）"],
  [8, "登录凭证被拒"],
  [9, "请先登录（注册）再进入游戏"],
  [10, "昵称已被占用，请直接登录"],
  [11, "物品不存在（GM 的 key 拼错）"],
  [12, "穿戴条件不足：等级/职业/属性不够"],
  [13, "背包已满"],
  [14, "这个格子是空的"],
  [15, "金币不足"],
  [16, "该商品不在当前货架"],
  [17, "这是别人的掉落（首拾保护中）"],
  [18, "该档位受赛季限制，暂未开放（强化档位或翅膀代数）"],
  [19, "强化材料不足"],
  [20, "该技能已经学会"],
  [21, "技能未学习：需要先读技能书"],
  [22, "转职条件不足：等级或试炼进度未达成"],
  [23, "无法传送：传送口太远、等级不足或目标地图未开放"],
  [24, "组队操作被拒：不在队/队已满/目标非法/重复操作"],
  [25, "说话太快了（冷却 0.5 秒）"],
  [26, "Lua 战斗表热载失败：坏表已回退，服务端仍用上一版公式"],
  [27, "没有这个账号，可以注册"],
  [28, "口令不正确"],
  [29, "昵称不合法：2~16 位字母/数字/下划线"],
  [30, "GM 参数越界（金币/等级/数量有上限，见服务端日志审计行）"],
  [31, "服务器或该地图人数已满，请稍后再试（可先待在游戏内，或换一张图）"],
  [43, "注册需要邀请码：向邀请你的人要一个（内测白名单）"],
  [44, "账号已被封禁（有误请联系管理员）"],
  [32, "指令过于频繁，本端已断开（疑似脚本/误触连点）；60 秒后可重连"],
  [33, "客户端版本过旧：数值表或资源对不上，请用最新内测包（详见更新指引弹窗）"],
  [34, "无法对玩家出手：安全区/该图未开放 PK/等级差过大（详见服务端提示）"],
  [35, "技能还在冷却（服务端已重推冷却时间，见技能栏遮罩）"],
  [36, "这件装备没有需要修理的耐久损耗（面板过期或重复点击，刷新后重试）"],
  [37, "现在用不上：血蓝已满没有可回的量，或这件在此刻不可使用"],
  [38, "刚喝过，共用冷却还没过（见服务端 [buff].potion_cd_ms）"],
  [39, "增益位已满：等同一条到期，或先补同一种（不会挤掉你已有的 buff）"],
  [40, "这一格不是配方要的关键件（空格、职业不符或强化等级不够；见合成师面板的材料行）"],
  [41, "没有这一代翅膀：客户端数值表与服务端不一致，请换最新内测包"],
  [42, "注销的确认串和账号名不一致，没有删任何东西（这个按钮是删数据的，请原样打一遍账号名）"],
];
const errorsGd = ERRORS.map(([c, t]) => `  ${c}: "${t}",`).join("\n");

const out = `# Code-adjacent 只读表：由 tools/godot/uidata2gd.mjs 从 dataspec/{classes,portals,maps}.toml 转写（勿手改）。
# 用途：P4 技能屏/地图屏/传送列表 + P6 错误码文案。服务端为唯一裁决方，此表仅 UI 展示。
class_name UiData
extends RefCounted

# 错误码 -> 玩家可读文案（P6：server_error 信号过去有发无接，err21~26 全静默）
const ERRORS := {
${errorsGd}
}

# err_text：文案 + 服务端附带的原始 msg（截断防刷屏），用于右下角 toast 与聊天栏
static func err_text(code: int, detail: String = "") -> String:
	var base := String(ERRORS.get(code, "未知错误（码 %d）" % code))
	var d := detail.strip_edges()
	if d == "" or d == base:
		return base
	return "%s｜%s" % [base, d.substr(0, 90)]

# 职业 id -> 技能槽 1..4（mult=伤害倍率，shape point/line/circle/cone/sector8）
const SKILLS := {
${skillsGd}
}

# 传送口（portals.toml；map=所在图 key，name=目标图名）
const PORTALS := [
${portals.join("\n")}
]

# 地图 id -> 元信息（maps.toml）
const MAPS := {
${maps.join("\n")}
}

# 聊天快捷词表（P4 掌机纪律的 PC 版；词条对应 dataspec 词表演示，热更留 M3 PackLoader）
const CHAT_WORDS := [
  "你好", "组队吗", "收货", "出售", "缺奶", "来打手", "稍等", "再见",
  "加我", "谢谢", "小心Boss", "这里怪多",
]
`;
writeFileSync(outPath, out, "utf8");
console.log(`ui_data.gd: classes=${Object.keys(byCls).length} portals=${portals.length} maps=${maps.length}`);
