extends RefCounted

const Plates = preload("res://plates.gd")
const HD := ["warrior_m", "mage_f", "archer_f"]
const FAMILIES := {
	"wolf": ["乳狼", "野狼", "头狼", "雪狼", "雪豹", "林狼", "战犬", "焰犬", "狱犬"],
	"rat": ["田鼠"],
	"bull": ["岩角牛", "矿牛", "石牛", "岩羊", "冰犀", "破门兽", "海牛", "车兽"],
	"spider": ["蛛蚁", "幼蛛", "织蛛", "壁蛛", "冰蛛"],
	"bat": ["穴蝠", "盲蝠", "冰蝠", "火蝠"],
	"lizard": ["矿蜥", "海蛇", "九头蛇"],
	"beetle": ["甲虫"],
	"archer": ["投石人", "弓卫", "投冰者", "游弓", "珊瑚弓", "弩兵", "斥候"],
	"tree": ["木卫", "苗木", "树人", "藤妖", "古树", "孢群", "毒蕨", "腐木", "菌王"],
	"crab": ["礁蟹", "巨蟹", "裂谷蟹"],
	"spirit": ["雪灵", "雪魇", "鱼群", "水灵", "鳐群", "水母", "暗影"],
	"mystic": ["潮巫", "神官", "火巫", "祭司"],
	"guard": ["穴卫", "廊卫", "铜卫", "路霸", "雪卫", "冰卫", "渊卫", "槊卫", "海将",
		"熔卫", "狱卒", "看守", "刑官", "盾卫", "旗官", "援兵", "骑将", "黑卫", "禁军"],
}


static func identity(job: int) -> String:
	return {1: "warrior_m", 2: "mage_f", 3: "archer_f", 4:"mage_f",5:"warrior_m",6:"mage_f", 90: "hero"}.get(job, "warrior_m")


const FRONTIER := ["哥布林","大哥布林","钩尾蝎","强兽人","魔像","蜘蛛","狗头人","骷髅怪","半兽人","亡灵巫师"]
static func enemy(label: String) -> String:
	if label in FRONTIER:
		return label
	for family in FAMILIES:
		if label in FAMILIES[family]:
			return family
	return "guard"


static func merchant(label: String) -> String:
	if label.ends_with("药商"):
		return "healer"
	if label.ends_with("铁匠"):
		return "smith"
	return "trader"


static func pose(identity: String, action: String, direction: Vector2i, alternate := false) -> Texture2D:
	var suffix := "s"
	if identity == "warrior_m" and action in ["idle", "walk"] and direction != Vector2i.ZERO:
		suffix = "n" if direction.y > 0 else ("s" if direction.y < 0 else "")
		suffix += "e" if direction.x > 0 else ("w" if direction.x < 0 else "")
	if suffix == "s" and identity in HD and action in ["idle", "walk", "cast"]:
		var frame := "stride" if alternate and action == "walk" else action
		return Plates.get_tex("art/pose_hd/%s_%s_s.png" % [identity, frame])
	return Plates.get_tex("art/pose/%s_%s_%s.png" % [identity, action, suffix])


const PALETTE := {"sylvan":Color("aadab8"),"arcana":Color("b7acef"),"shadowmoor":Color("aa88be"),
	"greenmarch":Color("9ad9ac"),"frostvalley":Color(1.2,1.45,1.65),"elfwood":Color("cde090"),
	"sands":Color("79d7ee"),"wasteland":Color("ef9772"),"tower":Color("9ebad7")}
static func ground(canvas: CanvasItem, zone: String, cell: Vector2i, rect: Rect2, open: bool) -> void:
	var atlas := Plates.get_tex("art/scene/terrain.png")
	var tile := Vector2i(1, 1)
	if open:
		tile = Vector2i(0, 1)
		if zone in ["royalia", "tower","arcana","sylvan"]:
			tile = Vector2i.ZERO
		elif zone in ["grassland", "elfwood","greenmarch","frostvalley"]:
			tile = Vector2i(1, 0)
	if atlas == null:
		canvas.draw_rect(rect, Color("847c68") if open else Color("191d28"))
		return
	# A quadrant covers 4x4 cells. Keep the pattern fixed to world coordinates.
	var offset := Vector2i(posmod(cell.x, 4), posmod(-cell.y, 4))
	var region := Rect2(Vector2(tile * 384 + offset * 96), Vector2(96, 96))
	canvas.draw_texture_rect_region(atlas, rect, region, PALETTE.get(zone,Color(0.82,0.83,0.86)))


static func actor(canvas: CanvasItem, tex: Texture2D, foot: Vector2, extent: float,
		lift := 0.0, tint := Color.WHITE) -> void:
	if tex == null:
		return
	var dims := tex.get_size() * (extent / maxf(tex.get_width(), tex.get_height()))
	canvas.draw_set_transform(foot, 0, Vector2(1, 0.29))
	canvas.draw_circle(Vector2.ZERO, extent * 0.235, Color(0.03, 0.04, 0.08, 0.4), true, -1, true)
	canvas.draw_set_transform(Vector2.ZERO)
	var corner := foot - Vector2(dims.x * 0.5, dims.y + lift)
	canvas.draw_texture_rect(tex, Rect2(corner, dims), false, tint)
