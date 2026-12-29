# Code-adjacent 占位表：由 tools/godot/items2gd.mjs 从 dataspec/items.toml + config.toml 转写（M2 起改 PackLoader 数据驱动，勿手改数值）。
# 仅存 UI 需要字段：名称/槽位/职业/需求/攻防/bonus/堆叠/技能书槽/耐久/售价。
class_name ItemsData
extends RefCounted

const ITEMS := {
  1001: {key="war_sword_t1", name="铁脊短剑", slot=1, cls=1, level=1, req_str=20, dmg_min=6, dmg_max=12, plus_atk=1, dur=60, price=350},
  1002: {key="war_sword_t2", name="裂峰阔剑", slot=1, cls=1, level=28, req_str=60, req_agi=10, dmg_min=16, dmg_max=26, plus_atk=2, dur=80, price=1800},
  1003: {key="war_sword_t3", name="苍锋巨剑", slot=1, cls=1, level=55, req_str=110, req_agi=30, dmg_min=30, dmg_max=46, plus_atk=3, bonus_str=3, dur=100, price=9000},
  1004: {key="war_sword_t4", name="龙魄裁决", slot=1, cls=1, level=80, req_str=160, req_agi=40, dmg_min=52, dmg_max=74, plus_atk=4, bonus_str=6, bonus_vit=4, dur=120, price=42000},
  1101: {key="mage_staff_t1", name="学徒木杖", slot=1, cls=2, level=1, req_spi=10, dmg_min=5, dmg_max=10, plus_atk=1, dur=60, price=350},
  1102: {key="mage_staff_t2", name="秘纹法杖", slot=1, cls=2, level=28, req_spi=45, dmg_min=13, dmg_max=22, plus_atk=2, dur=80, price=1800},
  1103: {key="mage_staff_t3", name="星辉法杖", slot=1, cls=2, level=55, req_spi=80, dmg_min=24, dmg_max=38, plus_atk=3, bonus_spi=3, dur=100, price=9000},
  1104: {key="mage_staff_t4", name="虚空典杖", slot=1, cls=2, level=80, req_vit=30, req_spi=120, dmg_min=40, dmg_max=58, plus_atk=4, bonus_vit=4, bonus_spi=6, dur=120, price=42000},
  1201: {key="arch_bow_t1", name="猎手短弓", slot=1, cls=3, level=1, req_agi=20, dmg_min=6, dmg_max=11, plus_atk=1, dur=60, price=350},
  1202: {key="arch_bow_t2", name="风语猎弓", slot=1, cls=3, level=28, req_agi=60, dmg_min=15, dmg_max=24, plus_atk=2, dur=80, price=1800},
  1203: {key="arch_bow_t3", name="翠翎强弓", slot=1, cls=3, level=55, req_agi=110, dmg_min=28, dmg_max=44, plus_atk=3, bonus_agi=3, dur=100, price=9000},
  1204: {key="arch_bow_t4", name="月神长弓", slot=1, cls=3, level=80, req_agi=160, req_vit=60, dmg_min=46, dmg_max=68, plus_atk=4, bonus_agi=6, bonus_vit=4, dur=120, price=42000},
  4001: {key="helm_t1", name="皮帽", slot=2, level=1, def=4, plus_def=1, dur=45, price=300},
  4002: {key="helm_t2", name="链甲盔", slot=2, level=28, def=9, plus_def=1, dur=60, price=1500},
  4003: {key="helm_t3", name="守护头盔", slot=2, level=55, def=16, plus_def=2, bonus_vit=2, dur=75, price=7000},
  4004: {key="helm_t4", name="龙鳞战盔", slot=2, level=80, def=24, plus_def=3, bonus_vit=4, dur=90, price=30000},
  4101: {key="armor_t1", name="布纹轻甲", slot=3, level=1, def=8, plus_def=2, dur=55, price=500},
  4102: {key="armor_t2", name="链甲胸衣", slot=3, level=28, def=18, plus_def=3, dur=75, price=2400},
  4103: {key="armor_t3", name="铁皮护心甲", slot=3, level=55, def=32, plus_def=4, bonus_vit=3, dur=95, price=12000},
  4104: {key="armor_t4", name="龙鳞重铠", slot=3, level=80, def=50, plus_def=6, bonus_str=4, bonus_vit=6, dur=115, price=52000},
  4201: {key="pants_t1", name="皮裤", slot=4, level=1, def=4, plus_def=1, dur=45, price=300},
  4202: {key="pants_t2", name="链甲腿裙", slot=4, level=28, def=9, plus_def=1, dur=60, price=1500},
  4203: {key="pants_t3", name="铁护腿", slot=4, level=55, def=16, plus_def=2, bonus_vit=2, dur=75, price=7000},
  4204: {key="pants_t4", name="龙鳞腿甲", slot=4, level=80, def=24, plus_def=3, bonus_vit=4, dur=90, price=30000},
  4301: {key="gloves_t1", name="布手套", slot=5, level=1, def=2, plus_def=1, dur=40, price=200},
  4302: {key="gloves_t2", name="皮手套", slot=5, level=28, def=5, plus_def=1, dur=55, price=1200},
  4303: {key="gloves_t3", name="铁手甲", slot=5, level=55, def=9, plus_def=2, dur=70, price=5600},
  4304: {key="gloves_t4", name="龙爪手甲", slot=5, level=80, def=14, plus_def=2, bonus_agi=3, dur=85, price=26000},
  4401: {key="boots_t1", name="麻布鞋", slot=6, level=1, def=2, plus_def=1, dur=40, price=200},
  4402: {key="boots_t2", name="皮靴", slot=6, level=28, def=5, plus_def=1, dur=55, price=1200},
  4403: {key="boots_t3", name="铁边靴", slot=6, level=55, def=9, plus_def=2, dur=70, price=5600},
  4404: {key="boots_t4", name="疾风战靴", slot=6, level=80, def=14, plus_def=2, bonus_agi=3, dur=85, price=26000},
  5001: {key="gem_bless", name="辉石·命", level=1, stack=99, price=20000},
  5002: {key="gem_soul", name="辉石·魂", level=1, stack=99, price=60000},
  5003: {key="gem_life", name="辉石·生", level=1, stack=99, price=150000},
  5004: {key="gem_harmony", name="谐音石", level=1, stack=99, price=300000},
  5005: {key="chaos_page", name="乱流残页", level=1, stack=99, price=500000},
  5006: {key="falcon_feather", name="隼羽", level=1, stack=99, price=200000},
  5007: {key="frost_feather", name="霜羽", level=1, stack=99, price=400000},
  5008: {key="balance_feather", name="衡光羽", level=1, stack=99, price=800000},
  8101: {key="wing_falcon", name="隼翼", slot=7, price=1200000},
  8102: {key="wing_frost", name="霜翼", slot=7, price=3600000},
  8103: {key="wing_balance", name="衡光翼", slot=7, price=9000000},
  6102: {key="book_war_2", name="秘卷·旋风扫", cls=1, level=1, stack=99, skill=2, price=120000},
  6103: {key="book_war_3", name="秘卷·跃斩", cls=1, level=1, stack=99, skill=3, price=260000},
  6104: {key="book_war_4", name="秘卷·战吼", cls=1, level=1, stack=99, skill=4, price=500000},
  6202: {key="book_mage_2", name="秘典·雷爆", cls=2, level=1, stack=99, skill=2, price=120000},
  6203: {key="book_mage_3", name="秘典·流星", cls=2, level=1, stack=99, skill=3, price=260000},
  6204: {key="book_mage_4", name="秘典·冰陨", cls=2, level=1, stack=99, skill=4, price=500000},
  6302: {key="book_arch_2", name="秘录·箭雨", cls=3, level=1, stack=99, skill=2, price=120000},
  6303: {key="book_arch_3", name="秘录·凝神射击", cls=3, level=1, stack=99, skill=3, price=260000},
  6304: {key="book_arch_4", name="秘录·风之步", cls=3, level=1, stack=99, skill=4, price=500000},
  6105: {key="book_war_5", name="秘卷·裂地斩", cls=1, level=1, stack=99, skill=5, price=800000},
  6106: {key="book_war_6", name="秘卷·血怒", cls=1, level=1, stack=99, skill=6, price=1200000},
  6205: {key="book_mage_5", name="秘典·烈焰风暴", cls=2, level=1, stack=99, skill=5, price=800000},
  6206: {key="book_mage_6", name="秘典·霜之新星", cls=2, level=1, stack=99, skill=6, price=1200000},
  6305: {key="book_arch_5", name="秘录·贯心箭", cls=3, level=1, stack=99, skill=5, price=800000},
  6306: {key="book_arch_6", name="秘录·疾风连射", cls=3, level=1, stack=99, skill=6, price=1200000},
  7001: {key="scroll_recall", name="回城卷轴", level=1, stack=99, recall=1, price=1500},
  7101: {key="potion_hp_s", name="小型治疗药水", level=1, stack=99, heal_hp=60, price=200},
  7102: {key="potion_hp_m", name="中型治疗药水", level=1, stack=99, heal_hp=150, price=600},
  7103: {key="potion_hp_l", name="大型治疗药水", level=1, stack=99, heal_hp=350, price=1800},
  7201: {key="potion_mp_s", name="小型魔力药水", level=1, stack=99, heal_mp=40, price=200},
  7202: {key="potion_mp_m", name="中型魔力药水", level=1, stack=99, heal_mp=100, price=600},
  7203: {key="potion_mp_l", name="大型魔力药水", level=1, stack=99, heal_mp=220, price=1500},
  7301: {key="elixir_atk", name="狂力药剂", level=1, stack=99, buff_kind=1, buff_val=12, buff_dur_s=60, price=3000},
  7302: {key="elixir_def", name="铁壁药剂", level=1, stack=99, buff_kind=2, buff_val=15, buff_dur_s=60, price=3000},
  7303: {key="elixir_spd", name="疾风药剂", level=1, stack=99, buff_kind=3, buff_val=8, buff_dur_s=60, price=3000},
  7304: {key="quest_fang", name="兽牙", level=1, stack=99, price=60},
}

const SLOT_NAMES := {1: "武器", 2: "头", 3: "身", 4: "腿", 5: "手", 6: "脚", 7: "翼"}

# —— P6 B6-3 耐久规则（权威 = dataspec/config.toml [durability]，本段由 items2gd 转写，勿手改）——
# 语义钉子：ITEMS[*].dur = 该件的**基线耐久**；背包/装备格里的 dur 值 = **已损耗点数**（0 = 完好）。
# 上限服务端不单独下发，客户端用 dur_max 复现（对账锚 = server/internal/dataspec/durability_test.go）。
# 服务端是裁决方：repair_cost 只用于面板预估，真实扣款以 repair_result 帧（以及 bag_delta 的 dur 归零）为准。
const DUR := {weapon_wan=60, armor_wan=250, zero_stat_off=1, repair_full_pct=18, repair_min_gold=20}
const DUR_PLUS_TIER := [[1, 1], [5, 2], [9, 3], [10, 4]] # [强化分段起点, 该段内每 +1 级追加的耐久上限点数]（段间不重叠）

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
const BUFF := {max_slots=4, potion_cd_ms=1200, max_dur_s=600, max_val=2000}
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
const WING_META := {defense_base=45, defense_per_wing_lev=2, attack_base=32, attack_per_wing_lev=1, wing_plus_cap=15}
const WINGS := [
  {gen=1, name="隼翼", out=8101, out_key="wing_falcon", rate_base=55, rate_max=85, rate_plus_bonus=3, season=1, wear_level=60, absorb_base=0, absorb_lev=0, mats=[{n=1, gem=5004}, {n=1, need_slot=1, need_hi=1, need_cls=1, need_plus=9, rate_plus=1, on_fail="keep"}, {n=2, gem=5006}]},
  {gen=2, name="霜翼", out=8102, out_key="wing_frost", rate_base=45, rate_max=80, rate_plus_bonus=6, season=2, wear_level=120, absorb_base=0, absorb_lev=0, mats=[{n=1, item=8101, rate_plus=1, on_fail="reset0"}, {n=1, gem=5007}, {n=1, gem=5004}]},
  {gen=3, name="衡光翼", out=8103, out_key="wing_balance", rate_base=35, rate_max=35, rate_plus_bonus=0, season=3, wear_level=180, absorb_base=25, absorb_lev=2, mats=[{n=1, item=8102, on_fail="down2"}, {n=1, gem=5008}, {n=2, gem=5004}, {n=1, need_slot=1, need_hi=6, need_plus=13}]}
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
