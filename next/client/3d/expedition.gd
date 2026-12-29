extends RefCounted
## Server-backed expedition log. The separate career catalogue is read-only.
const SEALS := {"cave.horn":1,"frostvalley.grotto":2,"sands.temple":4,"wasteland.lava":8,"wasteland.throne":16}
const TOWER := 32
const OUTPOST := Vector2i(72,32)
const OUTPOST_MAP := "elfwood"
const RESPAWN_HINT := "击败后至少等待 45 秒。所有存活玩家离开出生点 3 格范围后，目标才会再次出现。"

static func status(row: Dictionary,short:=false) -> String:
	match row.state:
		1: return "存活"
		2: return "%d 秒"%row.seconds if short else "距刷新至少 %d 秒"%row.seconds
		3: return "请退开" if short else "你离出生点太近，请退到 3 格外"
		4: return "有人靠近" if short else "等待其他玩家离开出生点 3 格范围"
	return ""

static func status_lines(c) -> String:
	var lines:=PackedStringArray()
	for row in c.respawns.values():
		lines.append("%s  ·  %s"%[row.title,status(row)])
	return "\n".join(lines) if not lines.is_empty() else RESPAWN_HINT

const Careers := "res://maps/careers.json"
static var catalogue := {}

# The pins identify the actual spawn. Waiting on it would indefinitely
# suppress respawn for everyone on the field.
static func approach(spawn: Vector2i) -> Vector2i:
	return spawn + Vector2i.LEFT*4

static func routes(job: int, sex: int) -> Array:
	if catalogue.is_empty():
		catalogue = JSON.parse_string(FileAccess.get_file_as_string(Careers))
	return catalogue.Cards.filter(func(row):return int(row.Job)==job and int(row.Sex)==sex)

static func show_routes(ui,level: int) -> void:
	ui.begin("转职图鉴","转职试算    ·    Lv.%d"%level)
	ui.line("下一版路线预览。按推荐分配计算裸装面板，保留当前角色和存档。")
	var cards := routes(ui.s.live_job,ui.s.live_sex)
	var models := {}
	for m in catalogue.get("Models",[]):
		models[m.Key]=m
	for card in cards:
		var stages: Array=card.Path.Stages
		var row: Dictionary=card.Rows[level-1]
		var tier := 2 if level>=140 else 1
		var plan: Array=card.Plans[tier]
		var stage: Dictionary=models[stages[tier]]
		ui.line("%s → %s → %s"%[models[stages[0]].Name,models[stages[1]].Name,models[stages[2]].Name],ui.s.Hud.GOLD)
		ui.line("%s   ·   被动「%s」"%[card.Skills[3+tier].Name,stage.Passive])
		ui.line("力 / 敏 / 体 / 精    +%d / %d / %d / %d"%plan)
		ui.line("生命 %d   法力 %d   攻击 %d   甲 %d"%[row.HP,row.MP,row.Attack,row.Armor])
		ui.line(card.Path.Tactic)
	for lv in [80,140,200]:
		if lv!=level:
			ui.option("切换至 Lv.%d"%lv,show_routes.bind(ui,lv))
	ui.option("返回任务",ui.tasks)
	ui.finish()

static func waypoint(ui, title: String, key: String, pos: Vector2i) -> void:
	var tower := key=="tower"
	var symbol := "高塔" if tower else "讨伐"
	if key==ui.c.map_key:
		ui.sign_option(title,ui.travel.bind(pos) if tower else ui.travel_hunt.bind(pos),symbol)
	else:
		var legs: Array=ui.Itinerary.route(ui.c,key)
		if not legs.is_empty():
			ui.sign_option(title+"   → "+legs[0].title,ui.travel.bind(legs[0].at),symbol)

static func add_goals(ui) -> void:
	var f=ui.s.field_mouse
	var c=ui.c
	if ui.s.live_job in [1,2,3,4,5]:
		if not f.books&16:
			waypoint(ui,"哨所 · 破门兽",OUTPOST_MAP,OUTPOST)
		ui.sign_option("转职图鉴   ·   比较两条路线",show_routes.bind(ui,80),"角色")
	var wins := 0
	for mask in [1,2,4,8,16,TOWER]:
		if f.honours & mask:
			wins+=1
	ui.line("远征战绩    %d / 6"%wins,ui.s.Hud.GOLD)
	if c.map_key==OUTPOST_MAP or c.encounters.bosses.any(func(b):return c._on_map(b.zone)):
		ui.respawn_label=ui.line(status_lines(c))
	if wins==6:
		ui.line("五位野外首领已击败，德尔斐高塔已登顶。")
	for boss in c.encounters.bosses:
		var mark := "已胜" if f.honours & int(SEALS[boss.zone]) else "挑战"
		var title := "%s   %s  Lv.%d"%[mark,boss.name,boss.level]
		waypoint(ui,title,boss.zone.get_slice(".",0),Vector2i(boss.x,boss.y))
	waypoint(ui,"已登顶   德尔斐高塔" if f.honours&TOWER else "挑战   德尔斐高塔","tower",Vector2i(48,32))
