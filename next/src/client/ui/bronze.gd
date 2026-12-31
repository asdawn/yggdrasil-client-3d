extends RefCounted
## Original line icons. The same heading and focus treatment is used in both clients.
const Relic = preload("res://ui/relic.gd")
const GOLD := Color("efcd87")
const PALE := Color("f1e8d3")
const MINT := Color("96eed7")
const PATHS := {
	"讨伐":"M3 3L8 4L18 15L15 18L4 8Z M12 19L19 12 M17 17L22 22 M14 7L17 4L21 3L20 8L17 11 M9 14L3 21 M5 13L11 19",
	"营救":"M12 2Q16 5 21 5V11Q21 18 12 22Q3 18 3 11V5Q8 5 12 2Z M12 8V16 M8 12H16",
	"藏宝图":"M2 6L9 3L15 6L22 3V18L15 21L9 18L2 21Z M9 3V9 M9 15V18 M15 6V9 M15 16V21 M4 16Q6 11 11 12 M14 11L18 15 M18 11L14 15",
	"调查":"M10 3A7 7 0 1 0 10 17A7 7 0 1 0 10 3 M15 15L22 22 M6 10Q6 6 10 6",
	"高塔":"M4 3H8V6H10V3H14V6H16V3H20V9L17 12L19 21H5L7 12L4 9Z M7 10H17 M10 21V17A2 2 0 0 1 14 17V21",
	"石碑":"M6 19V6L9 3H15L18 6V19 M3 19H21V22H3Z M12 7L15 10L12 13L9 10Z M10 16H14",
	"宝箱":"M2 10V8Q2 4 7 4H17Q22 4 22 8V20H2Z M2 10H10 M14 10H22 M10 9H14V14H10Z M6 4V20 M18 4V20",
	"拾取设置":"M3 13L5 21H19L21 13 M12 2V16 M7 11L12 16L17 11 M3 5L5 7 M21 5L19 7",
	"任务":"M6 4H5Q3 4 3 6V20Q3 22 5 22H19Q21 22 21 20V6Q21 4 19 4H18 M8 2H16V6H8Z M7 11L9 13L13 9 M7 17H17 M15 12H17",
	"天气":"M6 18H18A4 4 0 0 0 18 10A6 6 0 0 0 6 10A4 4 0 0 0 6 18 M9 20L8 23M15 20L14 23",
	"强化预警":"M12 2L23 21H1Z M12 8V14 M12 17V18",
	"减少动态":"M2 7H15A2.5 2.5 0 1 0 12.5 4.5 M2 12H19A2 2 0 1 0 17 10 M3 17H13A2.5 2.5 0 1 1 10.5 19.5",
	"目的地":"M12 1V4 M12 20V23 M1 12H4 M20 12H23 M12 3A9 9 0 1 0 12 21A9 9 0 1 0 12 3 M16 7L13 13L7 17L11 10Z",
	"交互":"M3 5Q3 3 6 3H18Q21 3 21 6V14Q21 17 18 17H12L6 22V17Q3 17 3 14Z M7 8H17 M7 12H13",
	"角色":"M12 3A4 4 0 1 1 12 11A4 4 0 1 1 12 3 M2 20L4 15L8 13L12 17L16 13L20 15L22 20L12 22Z",
	"背包":"M8 7V4Q12 0 16 4V7 M5 7H19L22 19L19 22H5L2 19Z M4 11L12 15L20 11 M12 13V17",
	"技能":"M12 1L15 9L23 12L15 15L12 23L9 15L1 12L9 9Z M5 5L7 7 M19 5L17 7 M5 19L7 17 M19 19L17 17",
	"队伍":"M12 5A3 3 0 1 0 12 11A3 3 0 1 0 12 5 M6 20Q6 14 12 14Q18 14 18 20Z M5 11Q0 6 6 5 M2 18L3 15L5 14 M19 11Q24 6 18 5 M22 18L21 15L19 14",
	"返回选角":"M14 8V3H4V21H14V16 M9 12H22 M18 8L22 12L18 16",
	"商店":"M2 9L5 3H19L22 9Q19 14 15 9Q12 14 9 9Q5 14 2 9Z M5 13V21H19V13 M10 21V15H14V21",
	"属性重配":"M3 9L8 4L13 9M8 4V15Q8 20 13 20 M21 15L16 20L11 15M16 20V9Q16 4 11 4",
	"纹片配方":"M2 3H11L12 5L14 3H22V19H14L12 21L10 19H2Z M12 5V21 M5 8L7 6L9 8L7 12Z M15 8H19M15 12H19",
	"创造宝石合成":"M2 9L7 3H17L22 9L12 22Z M2 9H22 M7 3L9 9L12 22L15 9L17 3 M9 9L12 3L15 9",
	"图样换碎片":"M3 3H15V8M3 3V18H8M6 7H11M6 11H9M11 14L17 10L22 14L17 22Z M11 14H22M17 10V22",
	"卫队锻造":"M3 4L12 2L21 4V12L18 17L12 22L6 17L3 12ZM7 9L12 13L17 9M12 13V18",
	"林羽披风":"M3 21L18 6M6 18L6 12L13 5L21 3L19 11L15 15H11L13 17L6 18",
	"修理":"M3 5L9 2L19 12L15 16L12 12L4 21L1 18L10 10L6 6Z",
	"仓库":"M2 10V7L5 4H19L22 7V20H2Z M2 10H22 M6 4V20 M18 4V20 M11 10V14H13V10",
	"工坊":"M12 1L21 6V17L12 23L3 17V6Z M12 5L17 12L12 19L7 12Z",
	"对话":"M12 3L14 9L21 11L14 14L12 21L10 14L3 11L10 9Z"
}
static var icons := {}

static func icon(key: String) -> Texture2D:
	if not PATHS.has(key):
		key = "对话"
	if not icons.has(key):
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24"><path fill="none" stroke="#f0cd89" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" d="%s"/></svg>'%PATHS[key]
		var pic := Image.new()
		if pic.load_svg_from_string(svg,2)==OK:
			icons[key] = ImageTexture.create_from_image(pic)
	return icons.get(key)

static func plate(fill: Color,edge: Color,radius:=4) -> StyleBoxFlat:
	var skin := StyleBoxFlat.new()
	skin.bg_color = fill
	skin.border_color = edge
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(radius)
	skin.shadow_color = Color("0507089c")
	skin.shadow_size = 3
	skin.shadow_offset = Vector2(0,2)
	return skin

static func button(b: Button,primary := false) -> void:
	if b.has_meta("bronze"):
		return
	b.set_meta("bronze",true)
	var normal := plate(Color("5e381d") if primary else Color("241e1a"),Color("d7a967") if primary else Color("746046"))
	for state in ["normal","hover","pressed","disabled","focus"]:
		var skin := normal
		match state:
			"hover": skin = plate(Color("56402b"),GOLD)
			"pressed": skin = plate(Color("413027"),MINT)
			"disabled": skin = plate(Color("121d27"),Color("39424a"))
			"focus": skin = plate(Color.TRANSPARENT,Color("b99b65"))
		skin.set_content_margin_all(3)
		skin.content_margin_left = 6
		skin.content_margin_right = 6
		skin.border_width_bottom = 2
		if state=="focus":
			skin.shadow_size = 0
		b.add_theme_stylebox_override(state,skin)
	b.add_theme_color_override("font_color",MINT if primary else PALE)
	b.add_theme_color_override("font_hover_color",GOLD)
	b.add_theme_color_override("font_focus_color",PALE)
	b.add_theme_color_override("font_disabled_color",Color("86959c"))
	b.add_theme_font_size_override("font_size",14)

static func crest(c: Control,title: String) -> void:
	var skin := plate(Color("140f0bea"),Color("7b5e43"),6)
	skin.shadow_size = 9
	c.add_theme_stylebox_override("panel",skin)
	c.draw.connect(draw_plate.bind(c,title))

static func draw_plate(c: Control,title: String) -> void:
	var width := c.size.x
	Relic.plate(c,Rect2(-4,-4,width+8,c.size.y+8),43)
	c.draw_texture_rect(icon(title),Rect2(17,12,23,23),false)
	for k in [-1,1]:
		var x: float = width*.5+k*width*.5
		c.draw_line(Vector2(x-6*k,43),Vector2(width*.5+k*8,43),Color("89734d"),1)
		for j in 3:
			var a := Vector2(x-(15+j*8)*k,24)
			if k>0:
				c.draw_line(a,a+Vector2(4,-5),Color("d3ae6a"),1.3,true)
				c.draw_line(a,a+Vector2(4,5),Color("d3ae6a"),1.3,true)
	var p := Vector2(width*.5,43)
	c.draw_colored_polygon(PackedVector2Array([p+Vector2.UP*3,p+Vector2.RIGHT*6,p+Vector2.DOWN*3,p+Vector2.LEFT*6]),GOLD)
