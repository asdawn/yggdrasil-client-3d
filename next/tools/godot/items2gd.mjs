// tools/godot/items2gd.mjs — dataspec/items.toml → godot/items_data.gd
// 单行一项，仅存 UI 字段；缺省键省略。用法：node tools/godot/items2gd.mjs
// P6 B6-3：dur 字段 + config.toml [durability] 规则一起转过来（客户端要显示"剩余/上限"和修理预估价）。
//   对账锚 = server/internal/dataspec/durability_test.go：表改了没重跑 = 测试红。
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
const src = profile === "next"
  ? path.join(specRoot, "items", "items.toml")
  : path.join(specRoot, "items.toml");
const dst = opt("out", profile === "next"
  ? path.join(root, "src", "godot", "next", "gen", "items_data.gd")
  : path.join(root, "src", "godot", "items_data.gd"));
if (profile === "next") {
  const norm = path.normalize(dst).replace(/\\/g, "/");
  if (!norm.includes("/godot/next/")) {
    console.error("items2gd: --profile=next 必须 --out 到 src/godot/next/…，禁止覆盖旧 items_data.gd");
    process.exit(2);
  }
  if (!existsSync(src)) {
    console.error(`items2gd: 缺表 items path=${src}（B02 起装占位在 starter/；物品主表交后续卡）`);
    process.exit(2);
  }
}

const NKEYS = new Set(["id", "slot", "alt_slot", "cls", "level", "kind", "job", "req_lv", "stack", "skill", "price", "dur", "model",
  "dmg_min", "dmg_max", "def", "plus_atk", "plus_def", "req_str", "req_agi", "req_vit", "req_spi",
  "bonus_str", "bonus_agi", "bonus_vit", "bonus_spi",
  // P6 B6-4：消耗品与增益（客户端要能判断"这件可不可点"并拼出效果文案）
  "heal_hp", "heal_mp", "buff_kind", "buff_val", "buff_dur_s", "use_cd", "recall"]);
const ORDER = ["key", "kind", "slot", "alt_slot", "job", "req_lv", "cls", "level", "req_str", "req_agi", "req_vit", "req_spi",
  "dmg_min", "dmg_max", "def", "plus_atk", "plus_def", "bonus_str", "bonus_agi", "bonus_vit",
  "bonus_spi", "stack", "skill", "dur", "recall", "heal_hp", "heal_mp", "buff_kind", "buff_val",
  "buff_dur_s", "use_cd", "price"];

const items = [];
let cur = null;
for (const raw of readFileSync(src, "utf8").split(/\r?\n/)) {
  const line = raw.trim();
  if (line === "[[item]]") { cur = {}; items.push(cur); continue; }
  if (!cur || !line || line.startsWith("#") || line.startsWith("[")) continue;
  const m = line.match(/^([a-z_]+)\s*=\s*(.+)$/);
  if (!m) continue;
  const [, k, vraw] = m;
  const v = vraw.replace(/\s+#.*$/, "").trim();
  if (k === "id" || NKEYS.has(k)) cur[k] = parseInt(v, 10);
  else if (k === "key" || k === "name") cur[k] = v.replace(/^"|"$/g, "");
}

// ---- P6 B6-3：config.toml [durability] + [[durability.plus_tier]] ----
// 与 server 侧 dataspec.Durability.Normalize 同口径：表里缺键时回落同样的首发定稿值，
// 免得"服务端在读默认、客户端在读空"。
// P6 B6-4：同一个循环顺带读 [buff]（增益节奏），别开第二个解析器——两处切表法最容易走偏。
const DUR_DEF = { weapon_wan: 60, armor_wan: 250, repair_full_pct: 18, repair_min_gold: 20 };
const dur = { ...DUR_DEF, zero_stat_off: true };
const BUFF_DEF = { max_slots: 4, potion_cd_ms: 1200, max_dur_s: 600, max_val: 2000 };
const buffRuleCfg = { ...BUFF_DEF };
const tiers = [];
if (profile !== "next") {
  let sect = null, curT = null;
  for (const raw of readFileSync(path.join(root, "../../yggdrasil/next", "settings", "dataspec", "config.toml"), "utf8").split(/\r?\n/)) {
    const line = raw.trim();
    if (line === "[[durability.plus_tier]]") { sect = "tier"; curT = {}; tiers.push(curT); continue; }
    if (line === "[durability]") { sect = "dur"; continue; }
    if (line === "[buff]") { sect = "buff"; continue; }
    if (line.startsWith("[")) { sect = null; curT = null; continue; } // 其它小节：耐久键只认 durability 名下
    if (!line || line.startsWith("#") || !sect) continue;
    const m = line.match(/^([a-z_]+)\s*=\s*(.+)$/);
    if (!m) continue;
    const v = m[2].replace(/\s+#.*$/, "").trim();
    if (v === "true" || v === "false") { if (sect === "dur") dur[m[1]] = v === "true"; continue; }
    const num = Number.parseInt(v, 10);
    if (Number.isNaN(num)) continue;
    if (sect === "dur") dur[m[1]] = num;
    else if (sect === "tier") curT[m[1]] = num;
    else if (sect === "buff") buffRuleCfg[m[1]] = num;
  }
}
if (profile !== "next" && tiers.length === 0) tiers.push({ plus: 1, gain: 1 }, { plus: 5, gain: 2 }, { plus: 9, gain: 3 }, { plus: 10, gain: 4 });
if (profile === "next") {
  for (const k of Object.keys(dur)) dur[k] = 0;
  dur.zero_stat_off = false;
  for (const k of Object.keys(buffRuleCfg)) buffRuleCfg[k] = 0;
}
tiers.sort((a, b) => a.plus - b.plus);
const durRule = `weapon_wan=${dur.weapon_wan}, armor_wan=${dur.armor_wan}, zero_stat_off=${dur.zero_stat_off ? 1 : 0}, ` +
  `repair_full_pct=${dur.repair_full_pct}, repair_min_gold=${dur.repair_min_gold}`;
const durTiers = tiers.map((t) => `[${t.plus}, ${t.gain}]`).join(", ");
const buffRule = `max_slots=${buffRuleCfg.max_slots}, potion_cd_ms=${buffRuleCfg.potion_cd_ms}, ` +
  `max_dur_s=${buffRuleCfg.max_dur_s}, max_val=${buffRuleCfg.max_val}`;

// ---- P6 B6-5：enhance.toml [[wing]] + [wing_meta] ----
// 翅膀只能合成（不上货架/不进掉落），所以客户端这块表是面板的全部依据：
// 材料里的"谓词件"（need_slot/need_plus）没有 item id，文案得由 wing_mat_text 现拼——
// 与服务层 wingMatText 同式，两边读出来不一样就是配方在骗人。对账锚 = dataspec/wing_test.go。
const byKey = new Map(items.map((it) => [it.key, it.id]));
const keyId = (k) => (byKey.has(k) ? byKey.get(k) : byKey.has("gem_" + k) ? byKey.get("gem_" + k) : 0);
const WING_META_DEF = { defense_base: 45, defense_per_wing_lev: 2, attack_base: 32, attack_per_wing_lev: 1, wing_plus_cap: 15 };
const wingMeta = { ...WING_META_DEF };
if (profile === "next") {
  for (const k of Object.keys(wingMeta)) wingMeta[k] = 0;
}
const wings = [];
if (profile !== "next") {
  let sect = null, cur = null, inMat = false;
  const inline = (s) => {
    const o = {};
    for (const m of s.slice(1, -1).matchAll(/([a-z_]+)\s*=\s*("[^"]*"|[^\s,]+)/g)) {
      const raw = m[2];
      if (raw.startsWith('"')) o[m[1]] = raw.slice(1, -1);
      else if (raw === "true") o[m[1]] = 1;
      else if (raw === "false") o[m[1]] = 0;
      else o[m[1]] = Number.parseInt(raw, 10);
    }
    return o;
  };
  for (const raw of readFileSync(path.join(root, "../../yggdrasil/next", "settings", "dataspec", "enhance.toml"), "utf8").split(/\r?\n/)) {
    const line = raw.trim();
    if (line === "[[wing]]") { sect = "wing"; cur = { materials: [] }; wings.push(cur); inMat = false; continue; }
    if (line === "[wing_meta]") { sect = "meta"; continue; }
    if (line.startsWith("[")) { sect = null; cur = null; inMat = false; continue; }
    if (!line || line.startsWith("#") || !sect) continue;
    if (sect === "wing" && line.startsWith("materials")) { inMat = true; continue; }
    if (inMat) {
      if (line.startsWith("]")) { inMat = false; continue; }
      for (const t of line.match(/\{[^}]*\}/g) ?? []) cur.materials.push(inline(t));
      continue;
    }
    const m = line.match(/^([a-z_]+)\s*=\s*(.+)$/);
    if (!m) continue;
    const v = m[2].replace(/\s+#.*$/, "").trim();
    if (v.startsWith('"')) { if (cur) cur[m[1]] = v.slice(1, -1); else wingMeta[m[1]] = v; continue; }
    const num = Number.parseInt(v, 10);
    if (Number.isNaN(num)) continue;
    if (sect === "meta") wingMeta[m[1]] = num; else cur[m[1]] = num;
  }
}
if (profile !== "next" && wings.length === 0) {
  console.error("enhance.toml 里没有 [[wing]]：客户端翅膀面板会空（服务端此时应已拒表）");
}
const matGD = (mt) => {
  const p = [`n=${mt.n ?? 1}`];
  if (mt.gem) p.push(`gem=${keyId(mt.gem)}`);
  if (mt.item) p.push(`item=${keyId(mt.item)}`);
  if (mt.need_slot) p.push(`need_slot=${mt.need_slot}`, `need_hi=${mt.need_slot_hi ?? mt.need_slot}`);
  if (mt.need_cls) p.push("need_cls=1");
  if (mt.need_plus) p.push(`need_plus=${mt.need_plus}`);
  if (mt.rate_plus) p.push("rate_plus=1");
  if (mt.on_fail) p.push(`on_fail="${mt.on_fail}"`);
  return `{${p.join(", ")}}`;
};
const wingGD = (w) => {
  const p = [`gen=${w.gen}`, `name="${w.name ?? ""}"`, `out=${keyId(w.out)}`, `out_key="${w.out ?? ""}"`,
    `rate_base=${w.rate_base ?? 0}`, `rate_max=${w.rate_max ?? 0}`, `rate_plus_bonus=${w.rate_plus_bonus ?? 0}`,
    `season=${w.season ?? 1}`, `wear_level=${w.wear_level ?? 0}`,
    `absorb_base=${w.damage_absorb_base ?? 0}`, `absorb_lev=${w.damage_absorb_per_wing_lev ?? 0}`,
    `mats=[${w.materials.map(matGD).join(", ")}]`];
  return `  {${p.join(", ")}}`;
};
const wingRows = wings.map(wingGD).join(",\n");
const metaKeys = Object.keys(WING_META_DEF).map((k) => `${k}=${wingMeta[k] ?? 0}`).join(", ");

const lines = items.map(it => {
  const parts = [`key="${it.key}"`, `name="${it.name}"`];
  for (const k of ORDER.filter(k => k !== "key")) {
    const v = it[k];
    if (v === undefined || v === 0) continue; // 0/缺省省略（slot=0 材料/书由 stack|skill 表达）
    parts.push(`${k}=${v}`);
  }
  return `  ${it.id}: {${parts.join(", ")}},`;
});

const out = `# Code-adjacent 占位表：由 tools/godot/items2gd.mjs 从 dataspec/items.toml + config.toml 转写（M2 起改 PackLoader 数据驱动，勿手改数值）。
# 仅存 UI 需要字段：名称/槽位/职业/需求/攻防/bonus/堆叠/技能书槽/耐久/售价。
class_name ItemsData
extends RefCounted

const ITEMS := {
${lines.join("\n")}
}

const SLOT_NAMES := {1: "武器", 2: "头", 3: "身", 4: "腿", 5: "手", 6: "脚", 7: "翼"}

# —— P6 B6-3 耐久规则（权威 = dataspec/config.toml [durability]，本段由 items2gd 转写，勿手改）——
# 语义钉子：ITEMS[*].dur = 该件的**基线耐久**；背包/装备格里的 dur 值 = **已损耗点数**（0 = 完好）。
# 上限服务端不单独下发，客户端用 dur_max 复现（对账锚 = server/internal/dataspec/durability_test.go）。
# 服务端是裁决方：repair_cost 只用于面板预估，真实扣款以 repair_result 帧（以及 bag_delta 的 dur 归零）为准。
const DUR := {${durRule}}
const DUR_PLUS_TIER := [${durTiers}] # [强化分段起点, 该段内每 +1 级追加的耐久上限点数]（段间不重叠）

static func dur_gain(plus: int) -> int:
	var p := clampi(plus, 0, 15)
	var g := 0
	for i in DUR_PLUS_TIER.size():
		var start := int(DUR_PLUS_TIER[i][0])
		if p < start:
			break
		var end := 15
		if i + 1 < DUR_PLUS_TIER.size():
			end = int(DUR_PLUS_TIER[i + 1][0]) - 1
		if p < end:
			end = p
		g += (end - start + 1) * int(DUR_PLUS_TIER[i][1])
	return g

# 该件在 +plus 时的耐久上限；0 = 不参与耐久（材料/书/未配 dur 的旧数据）
static func dur_max(item_id: int, plus: int) -> int:
	var base := int(ITEMS.get(item_id, {}).get("dur", 0))
	if base <= 0:
		return 0
	return base + dur_gain(plus)

static func dur_broken(item_id: int, plus: int, lost: int) -> bool:
	var mx := dur_max(item_id, plus)
	return mx > 0 and lost >= mx

# 修 lost 点损耗的预估花费：整件修满 = 件价 repair_full_pct%，按损耗比例线性折算，有地板价。
# 用 float 除法再 int() 截断（GDScript 的 int/int 语义跨版本易踩），数值远小于 2^53 不丢精度。
static func repair_cost(item_id: int, plus: int, lost: int) -> int:
	var it: Dictionary = ITEMS.get(item_id, {})
	var mx := dur_max(item_id, plus)
	var price := int(it.get("price", 0))
	if mx <= 0 or lost <= 0 or price <= 0:
		return 0
	var l := mini(lost, mx)
	var num := float(l) * float(price) * float(DUR.repair_full_pct)
	return maxi(int(DUR.repair_min_gold), int(num / float(100 * mx)))

# —— P6 B6-4 消耗品与临时增益（权威 = dataspec/config.toml [buff] + items.toml，勿手改）——
# 服务端是唯一裁决方（冷却/位上限/到期回落都在 buff.go）。本段只够客户端做两件事：
# 右键前判断"这件能不能用"（省一次往返）、把效果文案拼出来。对账锚 = dataspec/buff_test.go。
const BUFF := {${buffRule}}
const BUFF_KIND_NAMES := {1: "攻击", 2: "防御", 3: "攻速"} # 与 dataspec.BuffKindName 同序

static func buff_kind_name(kind: int) -> String:
	return String(BUFF_KIND_NAMES.get(kind, "未知"))

# 治疗/增益类（吃公共冷却的那一类）。回城卷与技能书不在此列——它们走各自的既有链路，不受冷却。
static func is_heal(item_id: int) -> bool:
	var it: Dictionary = ITEMS.get(item_id, {})
	return int(it.get("heal_hp", 0)) > 0 or int(it.get("heal_mp", 0)) > 0 or int(it.get("buff_kind", 0)) > 0

# 该件使用冷却 ms（表里 use_cd 缺省/0 = 跟随全局；负数 = 该件不吃冷却，与 dataspec 同式）
static func use_cd(item_id: int) -> int:
	var it: Dictionary = ITEMS.get(item_id, {})
	if not it.has("use_cd"):
		return int(BUFF.potion_cd_ms)
	var c := int(it.use_cd)
	if c < 0:
		return 0
	if c > 0:
		return c
	return int(BUFF.potion_cd_ms)

# 效果短语（与服务层 Item.UsableText 同文案；不一致时以服务端 toast 为准）
static func usable_text(item_id: int) -> String:
	var it: Dictionary = ITEMS.get(item_id, {})
	var out := ""
	if int(it.get("heal_hp", 0)) > 0:
		out += "HP +%d" % int(it.heal_hp)
	if int(it.get("heal_mp", 0)) > 0:
		out += ("·" if out != "" else "") + "MP +%d" % int(it.heal_mp)
	if int(it.get("buff_kind", 0)) > 0:
		out += ("·" if out != "" else "") + "%s +%d / %d秒" % [
			buff_kind_name(int(it.buff_kind)), int(it.get("buff_val", 0)), int(it.get("buff_dur_s", 0))]
	if int(it.get("recall", 0)) > 0:
		out += ("·" if out != "" else "") + "返回安全区"
	if int(it.get("skill", 0)) > 0:
		out += ("·" if out != "" else "") + "习得技能 %d" % int(it.skill)
	return out

# —— P6 B6-5 翅膀配方（权威 = dataspec/enhance.toml [[wing]] + [wing_meta]，本段由 items2gd 转写，勿手改）——
# 翅膀只能合成：不上货架、不进掉落，所以这张表就是面板的全部依据。
# 服务端是唯一裁决方（onMixOp 拦赛季/材料/空位并掷概率），本段只做展示与本地预算。
# 对账锚 = server/internal/dataspec/wing_test.go（表侧）+ world/b6_mix_test.go（裁决侧）。
const WING_META := {${metaKeys}}
const WINGS := [
${wingRows}
]

static func wing_by_gen(gen: int) -> Dictionary:
	for i in WINGS.size():
		if int(WINGS[i].gen) == gen:
			return WINGS[i]
	return {}

# 代数开放位图：与 npc_menu.wing_mask 同式（bit i = gen i+1 在当前赛季可合）
static func wing_mask(season: int) -> int:
	var mask := 0
	for i in WINGS.size():
		var gen := int(WINGS[i].gen)
		if gen >= 1 and gen <= 8 and int(WINGS[i].season) <= season:
			mask |= 1 << (gen - 1)
	return mask

# 关键件 +key_plus 时的成功率（服务端 dataspec.WingRow.RateAt 同式：夹 rate_max，必成的赌没有赌）
static func wing_rate(row: Dictionary, key_plus: int) -> int:
	var n := int(row.get("rate_base", 0))
	var bonus := int(row.get("rate_plus_bonus", 0))
	if bonus > 0:
		n += bonus * maxi(key_plus, 0)
	return mini(n, int(row.get("rate_max", 0)))

# 翼级 lev 的伤害吸收（服务端 WingRow.AbsorbAt 同式：夹 80，留 20% 给"照样会被打死"）
static func wing_absorb(row: Dictionary, lev: int) -> int:
	return mini(int(row.get("absorb_base", 0)) + int(row.get("absorb_lev", 0)) * maxi(lev, 0), 80)

# 一条材料的人话（与服务层 wingMatText 同式：谓词件没有 item id，只能按槽/职业/强化描述）
static func wing_mat_text(m: Dictionary) -> String:
	var n := int(m.get("n", 1))
	if int(m.get("need_slot", 0)) > 0:
		var hi := int(m.get("need_hi", m.get("need_slot", 0)))
		var s := "装备槽 %d" % int(m.need_slot)
		if hi != int(m.need_slot):
			s += "~%d" % hi
		if int(m.get("need_cls", 0)) > 0:
			s += "·本职业"
		s += "·≥+%d" % int(m.get("need_plus", 0))
		if n > 1:
			s += "×%d" % n
		return s
	var item := int(m.get("gem", m.get("item", 0)))
	var nm := String(ITEMS.get(item, {}).get("name", "材料"))
	return nm + ("×%d" % n if n > 1 else "")

# 整条配方的说明行（tooltip 用全串；面板要拆两行——一行塞满会被面板宽度裁掉尾巴）
static func wing_text(row: Dictionary) -> String:
	return wing_mats_text(row) + "｜" + wing_rate_text(row)

# 配方前半：只列材料（面板第一行）
static func wing_mats_text(row: Dictionary) -> String:
	var mats := []
	for m in row.get("mats", []):
		mats.append(wing_mat_text(m))
	return "吃：" + "、".join(mats)

# 配方后半：概率、关键件加成、穿戴门槛、吸收（面板第二行；"个百分点"写成 % 省宽）
static func wing_rate_text(row: Dictionary) -> String:
	var t := "%d%%~%d%%" % [int(row.get("rate_base", 0)), int(row.get("rate_max", 0))]
	if int(row.get("rate_plus_bonus", 0)) > 0:
		t += "（关键件每+1级+%d%%）" % int(row.rate_plus_bonus)
	t += "｜需 %d 级" % int(row.get("wear_level", 0))
	if int(row.get("absorb_base", 0)) + int(row.get("absorb_lev", 0)) > 0:
		t += "｜吸收 %d%%+%d/翼级" % [int(row.absorb_base), int(row.absorb_lev)]
	return t
`;
writeFileSync(dst, out, "utf8");
console.log(`items_data.gd: ${items.length} items (dur=${items.filter(i => (i.dur ?? 0) > 0).length}) tiers=${tiers.length} -> ${dst}`);
