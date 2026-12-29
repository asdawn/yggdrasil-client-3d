# world/entity_view.gd — 实体表现：占位纸片人 + 名牌/血条 + 受击反馈 + 死亡淡出
# 服务端 1/4 格坐标插值；damage floaters 挂在实体上方。
class_name EntityView
extends Node2D

const TILE := 32.0
const UIF := preload("res://ui_font.gd") # P6 C1-5：飘字/名牌走包内字体；draw_string 不查 Theme，原来传系统回落字体会与控件不一致
const LERP_SPEED := 14.0

# P4 系统设置（main.gd 的 F6 面板全局开关，作用于所有实体实例）
static var show_names := true
static var floaters_on := true

# ---------- P4 纸娃娃分层（14 号 §2 z-order：wings_back→body→armor→helm→weapon→glow_front） ----------
# 母版=素材/14_纸娃娃分层：warrior_t3 走 composite-demo 六阶段差分（pdcomposite.py）；
# 其余 5 套走 gear 母版"整套穿着图"（mkpd.py，C1-4d）。均 96×128，锚点=脚底中心(48,126)。
# 命中口径（C11 起）=**5 件共用防具整套**（武器不再参与整套判定）；手持武器按 item id
# 换 wpn_* 叠层、翅膀按 8101-8103 换 wing_* 背层（mkgear.py 切片）；散件混搭保持占位色块+装备色带。
const PD_CLASS_NAMES := {1: "warrior", 2: "mage", 3: "archer"} # model=class_id（world.go:380）
const PD_TIER_SHARED := {1: [4001, 4101, 4201, 4301, 4401], 3: [4003, 4103, 4203, 4303, 4403]}
# C11：武器 item → 手持叠层（mkgear.py 从 07 号母版切片，96×128 对齐套件 weapon 墨框）
const PD_WPN_KEYS := {
	1001: "wpn_war_sword_t1", 1002: "wpn_war_sword_t2", 1003: "wpn_war_sword_t3", 1004: "wpn_war_sword_t4",
	1101: "wpn_mage_staff_t1", 1102: "wpn_mage_staff_t2", 1103: "wpn_mage_staff_t3", 1104: "wpn_mage_staff_t4",
	1201: "wpn_arch_bow_t1", 1202: "wpn_arch_bow_t2", 1203: "wpn_arch_bow_t3", 1204: "wpn_arch_bow_t4",
}
const PD_WING_KEYS := {8101: "wing_falcon", 8102: "wing_frost", 8103: "wing_balance"}
const PD_LAYERS := ["wings_back", "body", "armor", "helm", "weapon", "glow_front"]
const PD_SCALE := 0.55

# C10 多端渲染分层：怪/纸娃娃/掉落全部 2x HD 烘焙（mkmobs.py HD=2），PC 端按普通 2D
# 走线性采样。采样口径挂在 CanvasItem 上（Godot 4 的 CompressedTexture2D 没有可写
# filter，改贴图会崩），所以整个实体节点统一 LINEAR；项目默认 nearest 继续管 UI/字体。
func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
static var _pd_cache := {}
var pd_ids: Array[int] = []
var pd_on := false
var pd_glow := false
var pd_wing := false # P6 B6-5：只有真穿了翅膀（槽 7 非空）才画 wings_back 层
var pd_dir := ""     # 命中的套件目录名（warrior_t3/mage_t1/…）；空=未命中
var pd_wpn := ""     # C11：手持武器叠层名；空=用套件自带 weapon 层
var pd_wing_ovr := "" # C11：翅膀代际叠层名；空=用套件自带 wings_back


static func _pd_tex(nm: String, dir: String) -> Texture2D:
	var key := dir + "/" + nm
	if not _pd_cache.has(key):
		var p := "res://assets/pd/" + key + ".png"
		var t: Texture2D = load(p) if ResourceLoader.exists(p) else null
		_pd_cache[key] = t
	return _pd_cache[key]


# C11：assets/pd 根下的独立叠层（wpn_*/wing_*，mkgear.py 切片），与套件目录平级
static func _pd_flat(nm: String) -> Texture2D:
	var key := "flat/" + nm
	if not _pd_cache.has(key):
		var p := "res://assets/pd/" + nm + ".png"
		var t: Texture2D = load(p) if ResourceLoader.exists(p) else null
		_pd_cache[key] = t
	return _pd_cache[key]


# equip 串（槽1..7 items.id 逗号分隔，空槽=空串）→ 纸娃娃开关 + 套件目录
# 槽 7=翅膀：只能合成、没有耐久、不上货架，所以它出现在串里就等于"这人真打过翅膀"——
# wings_back 层因此单独受 pd_wing 管，别让一套 T3 白板装白送一对翅膀。
func set_equip(s: String) -> void:
	pd_ids.clear()
	for t in s.split(",", true):
		pd_ids.append(int(String(t).strip_edges()))
	pd_wing = pd_ids.size() > 6 and pd_ids[6] > 0
	pd_wpn = ""
	pd_wing_ovr = ""
	pd_on = false
	pd_dir = ""
	if kind != 1 or pd_ids.size() < 6 or not PD_CLASS_NAMES.has(model):
		return
	# C11：武器/翅膀叠层不依赖整套命中。武器恒在 id[0]（6 件即有），翅膀恒在 id[6]（须 7 件）
	pd_wpn = PD_WPN_KEYS.get(pd_ids[0], "")
	if pd_ids.size() > 6:
		pd_wing_ovr = PD_WING_KEYS.get(pd_ids[6], "")
	# T3 优先：同职业两档只差 item 后缀，高档命中即不再试低档（C11：只看 5 件共用防具）
	for tier in [3, 1]:
		var shared: Array = PD_TIER_SHARED[tier]
		var hit := true
		for i in shared.size():
			if pd_ids[i + 1] != shared[i]:
				hit = false
				break
		if hit:
			pd_on = true
			pd_dir = PD_CLASS_NAMES[model] + "_t" + str(tier)
			return


func set_glow(on: bool) -> void:
	pd_glow = on


func _draw_papercraft(f: float, off := Vector2.ZERO) -> void:
	# C5：走路摆/压缩作用在整叠纸片上（以脚底原点做 transform，影子和名牌在变换外不受影响）
	draw_set_transform(Vector2.ZERO, _lean, Vector2(1.0, _squash))
	for nm in PD_LAYERS:
		if nm == "glow_front" and not pd_glow:
			continue
		if nm == "wings_back" and not pd_wing: # 没穿翅膀就没有背翼（否则 T3 全套白送翅膀）
			continue
		var tex: Texture2D = null
		if nm == "wings_back" and pd_wing_ovr != "":
			tex = _pd_flat(pd_wing_ovr) # C11：按实际翅膀代际换层（8101-8103）
		elif nm == "weapon" and pd_wpn != "":
			tex = _pd_flat(pd_wpn) # C11：手持武器独立换层（12 把切片对齐套件 weapon 墨框）
		if tex == null:
			tex = _pd_tex(nm, pd_dir)
		if tex == null:
			continue
		var sz := Vector2(tex.get_width(), tex.get_height()) * PD_SCALE
		var r := Rect2(-48.0 * PD_SCALE * f - (sz.x if f < 0.0 else 0.0), -128.0 * PD_SCALE, sz.x, sz.y)
		r.position += off
		draw_texture_rect(tex, r, false, Color(1, 1, 1, 0.92) if f < 0.0 else Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ---------- 像素形象贴图（A 线母版 → tools/godot/spriteslice.py walk/rects 切片入库） ----------
# pl_<class>_<dir>：走位表 4 行（s/n/w/e）×3 职业（tools/godot/spriteslice.py walk/rects）；
# mon_<key>：47 怪专属图（tools/godot/mkmobs.py，见 C1-4b 说明）。
# 未命中贴图（NPC/elfwood 新怪/法师弓手未切时）回退占位色块。
const PL_CLASS := {1: "warrior", 2: "mage", 3: "archer"}
const PL_DIRS := {0: "n", 1: "e", 2: "e", 3: "e", 4: "s", 5: "w", 6: "w", 7: "w", 8: "s"}
# C1-4b：47 怪 47 皮，一怪一张专属图（tools/godot/mkmobs.py 从 sheet 切出，
# 尺寸口径见那张脚本头注释：PNG 高 = round(46 × MOB_SCALE[id])，Go 侧 TestC14b 对账）。
# 加怪：先写 dataspec/monsters.toml，再补 sheet + MOBS 表，跑脚本，最后回这里加一行。
const MON_KEYS := {
	# ---- 翠风草原 ----
	1021: "tuftkit",	# 草跃兔 Lv3
	1022: "dunescarab",	# 沙背甲虫 Lv6
	1001: "rockhorn",	# 岩角牛 Lv8
	1002: "windlizard",	# 风原蜥 Lv10
	1003: "galehound",	# 裂风犬 Lv13
	2001: "rockhorn_chieftain",	# 岩角牛·头领 Lv15（精英）
	1023: "azurebristle",	# 青鬃獾 Lv18
	1004: "duskcaster",	# 暮施者 Lv20
	1024: "greyplumed",	# 灰羽雕 Lv22
	1005: "bonesoldier",	# 骨兵 Lv25
	# ---- 幽暗洞穴 ----
	1006: "webweaver",	# 穴织者 Lv24
	1025: "gnawling",	# 蚀骨幼虫 Lv27
	1007: "stonebeetle",	# 石背怪 Lv30
	1026: "gloomstabber",	# 幽影刺客 Lv33
	1008: "rockarmguard",	# 岩臂守卫 Lv35
	1027: "bonearcher",	# 骨弓手 Lv38
	1009: "cyclopsbrute",	# 独眼壮汉 Lv40
	2004: "cyclopsoverseer",	# 独眼督军 Lv43（精英）
	1010: "wailingshade",	# 哭嚎影 Lv45
	3001: "spiderqueen",	# 穴蛛女王 Lv50（区域 Boss）
	# ---- 霜语谷地 ----
	1028: "frostcrawler",	# 霜壳爬兽 Lv44
	1011: "frostgolem",	# 霜傀儡 Lv48
	1012: "frostwolf",	# 霜狼 Lv52
	1029: "rimeterror",	# 霜骇妖姬 Lv56
	1013: "cryopriest",	# 冰晶祭司 Lv60
	1030: "frostherald",	# 寒晶巫祝 Lv64
	2005: "rimehowler",	# 霜脊狼·头领 Lv66（精英）
	3002: "icequeen",	# 冰晶女王 Lv70（区域 Boss）
	3006: "hoarcolossus",	# 衡霜巨像 Lv78（世界 Boss）
	# ---- 仙踪林 ----
	1018: "leafsprite",	# 叶影精 Lv45
	1019: "thornsprite",	# 棘精 Lv50
	1014: "bramblefiend",	# 刺藤魔 Lv55
	1020: "venomspore",	# 毒孢妖 Lv60
	1031: "sporecaller",	# 孢语者 Lv65
	2003: "thornelder",	# 棘老 Lv70（精英）
	1032: "mosscolossus",	# 苔岩巨像 Lv75
	2006: "thornmatriarch",	# 棘母 Lv80（精英）
	3003: "eldertreant",	# 古树人 Lv85（区域 Boss）
	# ---- 高塔（未开图） ----
	1015: "towergolem",	# 塔卫魔像 Lv90
	1033: "runearchon",	# 铭文祭司 Lv96
	2002: "floorlord",	# 守层统领 Lv100（精英）
	# ---- 沉沙海窟（未开图） ----
	1016: "vortexdrifter",	# 涡渊游魔 Lv110
	1034: "deepwatcher",	# 渊视者 Lv118
	3004: "vortexmanta",	# 涡渊海魔 Lv125（区域 Boss）
	# ---- 荒原（未开图） ----
	1017: "ashenreaver",	# 枯焰劫掠者 Lv140
	2007: "ashenwarlord",	# 枯焰督军 Lv150（精英）
	3005: "chaoslord",	# 区域混沌领主 Lv165（世界 Boss·最终）
	# ---- C2-1 三图补员 ----
	1035: "runesentry",	# 符文哨卫 Lv93
	1036: "brineshade",	# 咸潮魅影 Lv114
	1037: "drownedmaw",	# 溺渊巨口 Lv132
	1038: "ashenworm",	# 灰烬钻虫 Lv145
	1039: "emberfiend",	# 余燼魔 Lv158
}
# C11：NPC 立绘（model=npcs.toml 的 model 列）。P1 起 NPC 一直是 _npc_colors 里的纯色矩形，
# 玩家一眼看穿"商店=蓝块、铁匠=橙块"。这里按 MON_KEYS 同一套路补真贴图：
# 母版 素材/23_NPC/ → tools/godot/mknpc.py 抠图 → res://assets/sprites/npc_<key>.png，
# 高 = NPC_DRAW_H × HD；跨端闸门 TestC14d 对账"表里每个 model 都有图"。
const NPC_KEYS := {
	3101: "merchant",	# 杂货商/行商（func=shop）
	3102: "smith",		# 锻造师（func=enhance）
	3103: "scholar",	# 书商/游学者（func=book）
	3104: "priest",		# 转职导师（func=job）
	3106: "wingwright",	# 羽翼匠（func=mix；3105 是传送口光环，不是 NPC）
}
const NPC_DRAW_H := 50.0 # 世界绘制高（怪 46，人略高一点才压得住店门）
static var _sp_cache := {}


static func _sp_tex(nm: String) -> Texture2D:
	if not _sp_cache.has(nm):
		var p := "res://assets/sprites/" + nm + ".png"
		var t: Texture2D = load(p) if ResourceLoader.exists(p) else null
		_sp_cache[nm] = t
	return _sp_cache[nm]


# 脚底锚点画贴图；f=-1 水平镜像；闪白/死亡灰；off=P5 攻击演出身体位移（影子/血条不跟随）；
# sy=C5 走路换步的纵向压缩（1=不变形；缩放围绕脚底锚点，压下去=踩地一沉）
func _draw_sprite(tex: Texture2D, h: float, f: float, flash: bool, isdead: bool, off := Vector2.ZERO, col := Color(1, 1, 1), sy := 1.0) -> void:
	var w := h * float(tex.get_width()) / float(tex.get_height())
	var tint := (Color(2.0, 2.0, 2.0) if flash else (Color(0.5, 0.5, 0.5, 0.8) if isdead else Color(1, 1, 1, 1))) * col
	draw_set_transform(off, 0.0, Vector2(f, sy))
	draw_texture_rect(tex, Rect2(-w / 2.0, -h, w, h), false, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


var eid := 0
var kind := 1
var model := 1
var label := "???"
var dir := 8
var target := Vector2.ZERO # tile 坐标（y 北正）
var moving := false
var selected := false
var dead := false
var is_self := false

var hp_now := -1
var hp_max := 0

# P3 击退：服务端 damage_event.kdir（0..7 八向，攻击者→受击者；8=无）。纯视觉位移，衰减归零
const KDIR_DX := [0.0, 0.7071, 1.0, 0.7071, 0.0, -0.7071, -1.0, -0.7071]
const KDIR_DY := [1.0, 0.7071, 0.0, -0.7071, -1.0, -0.7071, 0.0, 0.7071]
var _knock := Vector2.ZERO

# ---------- P5 D8 攻击前摇演出（纯客户端，不影响任何逻辑/位置权威） ----------
# 节奏口径：命中帧 = 服务端 damage_event 到达时刻；两次命中之间按面板 atk_ms 循环，
# 出手前 30% 间隔做"后拉蓄力"，命中瞬间前冲＋挥击弧。伤害仍来自服务端，本演出只借其节拍。
var _sw_period := 0.0          # 出手间隔（秒），0 = 未演出
var _sw_prev := 0.0            # 上一击命中时刻（秒，Time.get_ticks_msec 基准）
var _sw_dir := Vector2.RIGHT   # 挥击方向（指向目标，屏幕坐标）
var _sw_off := Vector2.ZERO    # 本帧身体位移（仅绘制用，不改 position）
var _sw_arc := 0.0             # 挥击弧剩余秒（>0 绘制）
const SW_WIND_F := 0.34        # 前摇占间隔比例（设定/15 §1.4 手感档）
# C5：挥击弧按职业上色——战士金白/法师冰蓝/弓手翠青，一眼分辨"谁在砍我"
const SWING_COL := {1: Color(1.0, 0.92, 0.7), 2: Color(0.55, 0.75, 1.0), 3: Color(0.65, 1.0, 0.72)}

# ---------- C5 走路演出（纯绘制层：抬升 bob / 换步压缩 / 重心微摆，不改 position） ----------
var _walk_ph := 0.0   # 步频相位（rad）
var _bob := 0.0       # 垂直抬升（负=上），随 sin 半波=每一步只抬起一次
var _lean := 0.0      # 以脚底为轴的微摆（rad），取半步频=左右脚交替感
var _squash := 1.0    # 换步瞬间的纵向压缩（绘制缩放 y）
var _spark := 0.0     # 受击火花剩余秒
var _cast_t := -1.0   # 施法脚底光环动画进度（<0=未播）
var _last_pos := Vector2.ZERO # 上帧位置（自己走位判据：主控走 set_now，不置 moving）
const WALK_OMEGA := 11.5


# C5：技能出手瞬间的本地反馈（服务端确认帧不改这份演出）
func cast_fx() -> void:
	if dead:
		return
	_cast_t = 0.0
	queue_redraw()


# main.gd 在 melee 命中帧调用：period_ms 取面板 atk_ms（他人/怪缺省 520ms 首发档）
func attack_beat(period_ms: float, to: Vector2) -> void:
	if dead:
		return
	# 每次命中帧重新锚定节拍：演出天然与服务端 damage_event 对齐（服务端 cd 决定真实间隔）
	_sw_period = clampf(period_ms / 1000.0, 0.16, 1.20)
	_sw_prev = Time.get_ticks_msec() / 1000.0
	if to.length_squared() > 4.0:
		_sw_dir = to.normalized()
	_sw_arc = minf(0.16, _sw_period * 0.3)
	queue_redraw()


# 相位 a∈[0,1)：0=命中瞬间。命中后 12% 前冲回收，66%~96% 后拉蓄力，末段瞬间前挥
static func _swing_len(a: float) -> float:
	if a < 0.12:
		return 7.0 * (1.0 - a / 0.12)
	if a < 0.66:
		return 0.0
	if a < 0.94:
		return -5.0 * smoothstep(0.66, 0.94, a)
	return lerpf(-5.0, 8.0, (a - 0.94) / 0.06)


var _lbl: Label
var _red := false # P6 B6：当前名牌是否已按红名着色（避免每帧重设主题覆盖）
var _flash := 0.0 # 受击闪白剩余秒
var _fade := -1.0 # 尸体淡出进度（<0 未启动）
var _floaters: Array = [] # [{text, color, t, pos}]


func setup(p_eid: int, p_kind: int, p_model: int, p_name: String, qx: int, qy: int) -> void:
	eid = p_eid
	kind = p_kind
	model = p_model
	label = p_name
	target = Vector2(qx / 4.0, qy / 4.0)
	position = Vector2(target.x * TILE, -target.y * TILE)
	_lbl = Label.new()
	_lbl.text = label
	_lbl.add_theme_font_size_override("font_size", 10)
	_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_lbl.add_theme_constant_override("outline_size", 3)
	_lbl.position = Vector2(-40, -74 if p_kind == 2 else (-30 if p_kind == 4 else -64))
	_lbl.size = Vector2(80, 14)
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.visible = show_names
	_lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST # C10：名牌不吃节点的线性采样，维持 C9 nearest 字面观感
	add_child(_lbl)


# 服务端同步帧（1/4 tile 量化值）
func sync(qx: int, qy: int, p_dir: int) -> void:
	if dead:
		return
	target = Vector2(qx / 4.0, qy / 4.0)
	dir = p_dir
	moving = true


# 本地主控（自己）：直接设定，不走插值抖动
func set_now(x: float, y: float, p_dir: int) -> void:
	target = Vector2(x, y)
	position = Vector2(x * TILE, -y * TILE)
	dir = p_dir


func set_hp(cur: int, maxv: int) -> void:
	hp_now = cur
	hp_max = maxv


# P4：名牌开关切换后刷新已存在实例
func refresh_name() -> void:
	if _lbl:
		_lbl.visible = show_names and not dead


# P6 B6：红名描红。用主题色覆盖而不是换字体——红名要"一眼认出这人杀过人"，
# 但不该把名字挪位或撑大（名牌参与 y 排序遮挡，动布局会连带抖动）。
func set_red(red: bool) -> void:
	if _lbl == null or _red == red:
		return
	_red = red
	_lbl.add_theme_color_override("font_color",
		Color(1.0, 0.28, 0.24) if red else Color(0.92, 0.92, 0.88))


# P3 受击击退（main.gd 按 kdir 调用）
func knock(p_dir: int) -> void:
	if dead or p_dir > 7:
		return
	_knock = Vector2(KDIR_DX[p_dir], -KDIR_DY[p_dir]) * 11.0


# 受击反馈：闪白 + 飘字（miss=灰、crit=橙大、伤害=白）
func apply_hit(dmg: int, flags: int) -> void:
	var miss := flags & 1 != 0
	var crit := flags & 2 != 0
	if not miss:
		_flash = 0.12
		_spark = 0.18 # C5：命中火花（比闪白稍长，覆盖"打到了"的确认瞬间）
	var text := "MISS" if miss else (str(dmg) + "!" if crit else str(dmg))
	var col := Color(0.75, 0.75, 0.8) if miss else (Color(1.0, 0.65, 0.2) if crit else Color.WHITE)
	var size := 16.0 if crit else 12.0
	var off := Vector2(randf_range(-10, 10), -40)
	if floaters_on:
		_floaters.append({"text": text, "color": col, "size": size, "t": 0.0, "pos": off})
	if kind == 2 and not miss and hp_max > 0:
		hp_now = maxi(0, hp_now - dmg)
	if flags & 8 != 0: # victim_died
		die()


func die() -> void:
	if dead:
		return
	dead = true
	_fade = 0.0
	_sw_period = 0.0
	_sw_off = Vector2.ZERO
	_sw_arc = 0.0
	_bob = 0.0
	_lean = 0.0
	_squash = 1.0
	_cast_t = -1.0
	if _lbl:
		_lbl.visible = false


var _body_colors := {
	1: Color8(200, 70, 60),   # 战士
	2: Color8(80, 110, 220),  # 法师
	3: Color8(70, 170, 90),   # 弓手
}
var _npc_colors := { # P1 NPC（model=npcs.toml：3101 商店/3102 强化/3103 书商）
	3101: Color8(90, 160, 110),
	3102: Color8(200, 120, 60),
	3103: Color8(110, 120, 210),
	3104: Color8(190, 170, 90),  # P2 转职导师（命运祭司/精灵长老）
	3106: Color8(150, 200, 235), # P6 B6-5 羽翼匠（翅膀合成师；3105 是传送口光环，别混）
}
var _mob_colors := { # model=monster id；贴图怪拿它做色相偏移、占位块拿它当本体色（B6-6 全怪覆盖）
	# 翠风草原
	1021: Color8(180, 150, 100), # 丛鼠
	1001: Color8(150, 120, 90),  # 岩角兽
	1002: Color8(120, 180, 140), # 风蜥
	1022: Color8(190, 160, 80),  # 沙甲虫
	1003: Color8(150, 170, 200), # 疾风犬
	1023: Color8(90, 130, 210),  # 蓝鬃猪
	2001: Color8(120, 90, 70),   # 岩角族长（精英）
	1024: Color8(170, 170, 175), # 灰羽禽
	1004: Color8(120, 90, 160),  # 暮光术士
	1005: Color8(210, 205, 180), # 骨战士
	# 幽暗洞穴
	1006: Color8(110, 140, 90),  # 结网蛛
	1025: Color8(160, 130, 110), # 地穴啮虫
	1007: Color8(140, 140, 150), # 石甲虫
	1026: Color8(90, 110, 150),  # 暗刺兽
	1008: Color8(150, 150, 140), # 岩甲卫
	1009: Color8(170, 120, 100), # 独眼巨汉
	2004: Color8(200, 120, 80),  # 独眼督军（精英）
	1027: Color8(200, 195, 165), # 枯骨弓手
	1010: Color8(140, 120, 190), # 哭嚎影
	3001: Color8(190, 80, 140),  # 蛛后（boss）
	# 霜语谷地
	1028: Color8(150, 200, 220), # 霜爬兽
	1011: Color8(160, 200, 235), # 冰霜傀儡
	1012: Color8(190, 215, 235), # 霜狼
	1029: Color8(120, 160, 210), # 霜怖
	1013: Color8(100, 180, 220), # 冰晶祭司
	1030: Color8(180, 220, 245), # 霜使
	2005: Color8(130, 170, 200), # 霜嚎（精英）
	3002: Color8(200, 235, 255), # 冰后（boss）
	3006: Color8(140, 190, 255), # 衡霜巨像（世界 boss）
	# 仙踪林
	1018: Color8(110, 180, 80), # 叶灵
	1019: Color8(60, 140, 70),  # 荆棘灵
	1020: Color8(140, 170, 60), # 毒孢妖
	1014: Color8(150, 90, 170), # 棘魔
	1031: Color8(170, 150, 70),  # 孢子唤者
	1032: Color8(100, 140, 110), # 苔藓巨像
	2003: Color8(90, 120, 60),  # 荆棘长老（精英）
	3003: Color8(70, 90, 50),   # 古树人（boss）
	2006: Color8(120, 150, 90), # 荆棘母（精英）
	# 未开图（塔/沙/荒原）
	1015: Color8(130, 130, 140),
	1033: Color8(150, 120, 200), # 符文执政官
	2002: Color8(190, 60, 60),
	1016: Color8(100, 120, 160),
	1034: Color8(90, 140, 180),  # 深渊守望者
	3004: Color8(80, 150, 190),
	1017: Color8(170, 80, 70),
	2007: Color8(200, 110, 60),  # 枯焰督军（精英）
	3005: Color8(200, 40, 60),
	# C2-1 三图补员
	1035: Color8(110, 130, 150), # 符文哨卫
	1036: Color8(80, 150, 160),  # 咸潮魅影
	1037: Color8(70, 90, 110),   # 溺渊巨口
	1038: Color8(140, 110, 90),  # 灰烬钻虫
	1039: Color8(210, 120, 50),  # 余燼魔
}
# 每怪的体量档（贴图高度 = 46 × 本值，与 mkmobs.py 的 scale 表同源）。
# 精英/boss 必须明显比同图普通怪大一号，玩家靠剪影判断该不该跑。
const MOB_SCALE := {
	# 翠风草原
	1021: 0.72, 1022: 0.68, 1001: 1.25, 1002: 1.0, 1003: 1.0, 2001: 1.45, 1023: 0.95, 1004: 1.15, 1024: 1.05, 1005: 1.1,
	# 幽暗洞穴
	1006: 1.1, 1025: 0.62, 1007: 0.8, 1026: 1.0, 1008: 1.3, 1027: 1.05, 1009: 1.5, 2004: 1.3, 1010: 1.2, 3001: 1.7,
	# 霜语谷地
	1028: 0.9, 1011: 1.35, 1012: 1.1, 1029: 1.2, 1013: 1.2, 1030: 1.3, 2005: 1.3, 3002: 1.7, 3006: 1.9,
	# 仙踪林
	1018: 0.75, 1019: 0.8, 1014: 1.3, 1020: 0.85, 1031: 1.0, 2003: 1.35, 1032: 1.35, 2006: 1.3, 3003: 1.65,
	# 高塔（未开图）
	1015: 1.4, 1033: 1.3, 2002: 1.5,
	# 沉沙海窟（未开图）
	1016: 1.1, 1034: 1.25, 3004: 1.7,
	# 荒原（未开图）
	1017: 1.25, 2007: 1.3, 3005: 1.8,
	# C2-1 三图补员
	1035: 1.3, 1036: 1.15, 1037: 1.35, 1038: 1.15, 1039: 1.25,
}


func _process(dt: float) -> void:
	if dead:
		if _fade >= 0.0:
			_fade += dt
			modulate.a = clampf(1.0 - _fade / 1.6, 0.15, 1.0)
			if _fade > 2.0:
				_fade = -1.0
		queue_redraw()
		return
	var dest := Vector2(target.x * TILE, -target.y * TILE) + _knock
	if position.distance_to(dest) > 0.5:
		position = position.lerp(dest, minf(1.0, LERP_SPEED * dt))
		moving = true
	else:
		moving = false
	if _knock != Vector2.ZERO:
		_knock = _knock.move_toward(Vector2.ZERO, 90.0 * dt)
	# C5 走路演出：移动中累计步频相位 → 抬升/微摆/换步压缩；停下后短促归零（不硬切，防顿跳）。
	# 自己走位是主控 set_now 直接覆盖坐标（moving 只在 sync/lerp 路径置位），所以补一条
	# "逐帧实际位移"判据，否则别人都在迈步、自己是贴地滑行。
	var shift := position.distance_to(_last_pos)
	_last_pos = position
	if moving or shift > 0.3:
		_walk_ph += dt * WALK_OMEGA
		_bob = -absf(sin(_walk_ph)) * 2.2
		_lean = sin(_walk_ph * 0.5) * 0.05
		_squash = 1.0 + 0.035 * cos(_walk_ph)
	else:
		_walk_ph = 0.0
		_bob = move_toward(_bob, 0.0, 14.0 * dt)
		_lean = move_toward(_lean, 0.0, 0.4 * dt)
		_squash = lerpf(_squash, 1.0, minf(1.0, 12.0 * dt))
	if _spark > 0.0:
		_spark -= dt
	if _cast_t >= 0.0:
		_cast_t += dt
		if _cast_t > 0.55:
			_cast_t = -1.0
	# P5 攻击演出：距上一击的相位 → 身体位移（命中后前冲，随后蓄力）；超时停拍
	if _sw_period > 0.0:
		var since := Time.get_ticks_msec() / 1000.0 - _sw_prev
		if since > _sw_period * 1.35:
			_sw_period = 0.0
			_sw_off = Vector2.ZERO
		else:
			_sw_off = _sw_dir * _swing_len(clampf(since / _sw_period, 0.0, 1.0))
		if _sw_arc > 0.0:
			_sw_arc -= dt
	if _flash > 0.0:
		_flash -= dt
	for f in _floaters:
		f["t"] += dt
	_floaters = _floaters.filter(func(f): return f["t"] < 0.9)
	queue_redraw()


func _draw() -> void:
	# P2 传送口：旋转光环门（kind=5，model=3105，名称服务端带）
	if kind == 5:
		var t := Time.get_ticks_msec() / 1000.0
		var pulse := 0.5 + 0.5 * sin(t * 2.4)
		draw_set_transform(Vector2(0, 0), 0, Vector2(1, 0.35))
		draw_circle(Vector2(0, -2), 17.0, Color(0.45, 0.75, 1.0, 0.08 + 0.10 * pulse))
		draw_arc(Vector2(0, -2), 15.0, t * 1.8, t * 1.8 + TAU * 0.6, 28, Color(0.6, 0.85, 1.0, 0.85), 2.0)
		draw_arc(Vector2(0, -2), 11.0, -t * 1.4, -t * 1.4 + TAU * 0.45, 24, Color(0.85, 0.95, 1.0, 0.55), 1.5)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		draw_rect(Rect2(-3, -34, 6, 30), Color(0.6, 0.85, 1.0, 0.30 + 0.25 * pulse))
		_draw_floaters()
		return
	# P1 掉落实体：金色盒子 + 脉动光环（model = items.id，名称由服务端带）
	if kind == 4:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 180.0)
		draw_set_transform(Vector2(0, 0), 0, Vector2(1, 0.35))
		draw_circle(Vector2(0, -2), 13.0, Color(1, 0.85, 0.3, 0.10 + 0.16 * pulse))
		draw_circle(Vector2(0, -2), 9.0, Color(0, 0, 0, 0.30))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		var gc := Color8(220, 178, 60).lightened(0.15 * pulse)
		draw_rect(Rect2(-7, -14, 14, 12), gc)
		draw_rect(Rect2(-7, -14, 14, 12), gc.darkened(0.4), false, 1.0)
		draw_line(Vector2(-7, -8), Vector2(7, -8), gc.darkened(0.4), 1.0)
		_draw_floaters()
		return
	var c: Color = _body_colors.get(model, Color8(160, 140, 90)) if kind == 1 else (
		_npc_colors.get(model, Color8(150, 140, 90)) if kind == 3 else _mob_colors.get(model, Color8(120, 110, 90)))
	var sc: float = MOB_SCALE.get(model, 1.0) if kind == 2 else 1.0
	# 选中圈（目标指示）
	if selected:
		draw_set_transform(Vector2(0, 0), 0, Vector2(1, 0.35))
		draw_arc(Vector2(0, -2), 16.0 * sc, 0, TAU, 24, Color(1, 0.9, 0.3, 0.9), 2.0)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# 影子
	draw_set_transform(Vector2(0, 0), 0, Vector2(1, 0.35))
	draw_circle(Vector2(0, -2), 10.0 * sc, Color(0, 0, 0, 0.30))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# 身体（脚底锚点）；怪用菱形区分
	var bw := 8.0 * sc
	var bh := 26.0 * sc
	if _flash > 0.0:
		c = c.lerp(Color.WHITE, 0.75)
	if dead:
		c = c.darkened(0.5)
	# C5：身体位移 = 攻击前冲 + 走路抬升（影子/血条/施法环不跟随，钉在地面）
	var wo := _sw_off + Vector2(0.0, _bob)
	if kind == 2:
		# 像素怪贴图优先（美术面向左 → 向右移动时镜像）；未切到的怪回退菱形占位
		var mk: String = MON_KEYS.get(model, "")
		var mtex: Texture2D = _sp_tex("mon_" + mk) if mk != "" else null
		if mtex != null:
			# C1-4b 起每怪一张专属图，原皮直接按本色绘制（B6-6 的 0.22 色相偏移是给
			# "10 张皮喂 47 怪"用的，现在留着只会把冰晶女王染成紫色）。
			# 受击闪白/死亡压暗由 _draw_sprite 内部处理，c 只服务下面的占位菱形。
			_draw_sprite(mtex, 46.0 * sc, -1.0 if (dir >= 1 and dir <= 3) else 1.0, _flash > 0.0, dead, wo, Color(1, 1, 1), lerpf(1.0, _squash, 0.6))
		else:
			var pts := PackedVector2Array([
				Vector2(0, -bh), Vector2(bw, -bh * 0.5), Vector2(0, 0), Vector2(-bw, -bh * 0.5),
			])
			for i in 4:
				pts[i] += wo
			draw_colored_polygon(pts, c)
			draw_polyline(pts + PackedVector2Array([pts[0]]), c.darkened(0.35), 1.0)
			if dead:
				# 尸体：压扁
				draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.4))
				draw_colored_polygon(PackedVector2Array([
					Vector2(0, -bh * 0.6), Vector2(bw * 1.3, -bh * 0.3), Vector2(0, 0), Vector2(-bw * 1.3, -bh * 0.3),
				]), c.darkened(0.4))
				draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	else:
		# P4 纸娃娃：战士 T3 全套命中 → 分层贴图（左右朝向镜像），替代占位色块
		var drawn := false
		if kind == 1 and pd_on:
			var flip := -1.0 if dir >= 5 and dir <= 7 else 1.0
			_draw_papercraft(flip, wo)
			drawn = true
		elif kind == 1:
			# 三职业走位像素图（4 方向按 dir 选帧）
			var cn: String = PL_CLASS.get(model, "")
			var ptex: Texture2D = _sp_tex("pl_%s_%s" % [cn, PL_DIRS.get(dir, "s")]) if cn != "" else null
			if ptex != null:
				_draw_sprite(ptex, 46.0, 1.0, _flash > 0.0, dead, wo, Color(1, 1, 1), _squash)
				drawn = true
		elif kind == 3:
			# C11：NPC 立绘优先，缺图才退回下面的色块+头（闸门 TestC14d 会把它判红，不该再发生）
			var nk: String = NPC_KEYS.get(model, "")
			var ntex: Texture2D = _sp_tex("npc_" + nk) if nk != "" else null
			if ntex != null:
				_draw_sprite(ntex, NPC_DRAW_H, 1.0, _flash > 0.0, dead, wo, Color(1, 1, 1), _squash)
				drawn = true
		if not drawn:
			draw_rect(Rect2(-bw + wo.x, -bh + wo.y, bw * 2, bh), c)
			draw_rect(Rect2(-bw + wo.x, -bh + wo.y, bw * 2, bh), c.darkened(0.35), false, 1.0)
			# 装备色带：每个已穿槽位一条横带（占位视觉，未命中纸娃娃验证集时）
			var worn := 0
			if kind == 1:
				for pid in pd_ids:
					if pid > 0:
						worn += 1
				for i in mini(worn, 6):
					draw_rect(Rect2(-bw + wo.x, -bh + 2.0 + i * 3.5 + wo.y, bw * 2, 2.2),
						Color8(210, 180, 90).lightened(0.06 * i))
			# 头
			var skin := Color8(225, 190, 160)
			if model == 3:
				skin = Color8(235, 215, 195)
			draw_circle(Vector2(0, -bh - 7) + wo, 7.0, c.lightened(0.2) if _flash > 0.0 else skin)
	# C5 受击火花：命中帧向外的短放射线（打中=有星星，MISS 不放）
	if _spark > 0.0 and not dead:
		var sq := clampf(_spark / 0.18, 0.0, 1.0)
		var sr := 6.0 + 11.0 * (1.0 - sq)
		for i in 5:
			var an := float(i) * 1.257 + 0.42
			var dv := Vector2(cos(an), sin(an))
			draw_line(dv * sr * 0.45 + wo, dv * sr + wo, Color(1.0, 0.86, 0.42, 0.85 * sq), 1.6)
	# C5 施法脚底光环：出手瞬间从脚下撑开一圈（kind=1 才有；跟挥击弧互不遮挡）
	if _cast_t >= 0.0 and kind == 1 and not dead:
		var cq := clampf(_cast_t / 0.55, 0.0, 1.0)
		var cr := lerpf(6.0, 26.0, cq)
		draw_set_transform(Vector2(0, -2), 0, Vector2(1, 0.35))
		draw_circle(Vector2.ZERO, cr * 0.75, Color(0.55, 0.8, 1.0, 0.16 * (1.0 - cq)))
		draw_arc(Vector2.ZERO, cr, 0, TAU, 28, Color(0.72, 0.9, 1.0, 0.85 * (1.0 - cq)), 2.0)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# P5 挥击弧：命中瞬间短暂画出（前摇蓄力已在 _sw_off 的位移里体现）；C5 按职业上色
	if _sw_arc > 0.0 and not dead:
		var a0 := _sw_dir.angle()
		var q := clampf(_sw_arc / maxf(0.02, minf(0.16, _sw_period * 0.3)), 0.0, 1.0)
		var r := 20.0 + 6.0 * (1.0 - q)
		var ac: Color = SWING_COL.get(model, Color(1.0, 0.95, 0.75)) if kind == 1 else Color(1.0, 0.95, 0.75)
		draw_arc(Vector2(0, -bh * 0.55) + wo, r, a0 - 0.85, a0 + 0.85, 14,
			Color(ac.r, ac.g, ac.b, 0.55 * q), 2.4)
	# 朝向箭头
	if dir < 8 and not dead:
		var dx: float = [0.0, 0.7071, 1.0, 0.7071, 0.0, -0.7071, -1.0, -0.7071][dir]
		var dy: float = [1.0, 0.7071, 0.0, -0.7071, -1.0, -0.7071, 0.0, 0.7071][dir]
		var base := Vector2(0, -bh - 18)
		var dv := Vector2(dx, -dy)
		var tip := base + dv * 10.0
		var b1 := base + dv.rotated(2.6) * 5.0
		var b2 := base + dv.rotated(-2.6) * 5.0
		draw_colored_polygon(PackedVector2Array([tip, b1, b2]), Color(1, 1, 1, 0.85))
	# 怪血条
	if kind == 2 and hp_max > 0 and not dead:
		var w := 30.0 * sc
		var top := -bh - 14
		var r := float(hp_now) / float(maxi(hp_max, 1))
		draw_rect(Rect2(-w / 2, top, w, 4), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-w / 2, top, w * r, 4), Color8(210, 60, 50) if r > 0.3 else Color8(230, 160, 40))
		draw_rect(Rect2(-w / 2, top, w, 4), Color(1, 1, 1, 0.25), false, 1.0)
	# 伤害飘字
	_draw_floaters()


func _draw_floaters() -> void:
	var inv := 1.0 / maxf(scale.x, 0.01) # C9：体量放大但飘字回原字号（D2 伤害数字不随怪变大）；起点仍吃放大后的高度
	for f in _floaters:
		var a: float = clampf(1.0 - float(f["t"]) / 0.9, 0, 1)
		var p: Vector2 = f["pos"] as Vector2 + Vector2(0, -float(f["t"]) * 26.0)
		draw_string(UIF.FONT, p + Vector2(-20.0 * inv, 0), String(f["text"]),
			HORIZONTAL_ALIGNMENT_CENTER, 40.0 * inv, int(float(f["size"]) * inv), Color(f["color"].r, f["color"].g, f["color"].b, a))


# P1：拾取/强化等非伤害反馈飘字
func show_text(text: String, col: Color) -> void:
	if not floaters_on:
		return
	_floaters.append({"text": text, "color": col, "size": 12.0, "t": 0.0, "pos": Vector2(0, -44)})
