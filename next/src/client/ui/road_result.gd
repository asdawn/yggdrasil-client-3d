extends RefCounted
## Last confirmed character progress. Clear on character change, retain on room exit.
const BIT := 1 << 18
const TOOL := 0x510c
const RESULT := 0x518c
const FIRE := 1
const ROUTE := 2
const WELL := 4
const DOOR := 8
const DRIVER := 16
const NAMES := ["原装","破栅钩","轻履"]
var flags := 0
var tool := 0
var active := 0
var status := 0
var receipt := ""

func reset() -> void:
	receipt = ""
	flags = 0
	tool = 0
	active = 0
	status = 0

func apply_result(shell, body: PackedByteArray) -> bool:
	if shell.live_cid == 0 or body.size()!=24 or shell._u32_of(body,1)!=shell.live_scene or shell._u32_of(body,2)!=shell.road.room:
		return false
	var fields: Dictionary = shell._fields(body)
	for tag in range(3,7):
		if not fields.has(tag) or fields[tag].size()!=1:
			return false
	var f: int = shell._u8_of(body,3)
	var selected: int = shell._u8_of(body,4)
	var equipped: int = shell._u8_of(body,5)
	var code: int = shell._u8_of(body,6)
	if f > (31 if shell.well_enabled else 3) or selected>2 or equipped not in [0,selected] or code>2:
		return false
	if (f & (DOOR|DRIVER)) and not (f & WELL):
		return false
	if (f & flags)!=flags or (tool!=0 and selected!=tool) or ((f & (FIRE|ROUTE))==0 and selected!=0):
		return false
	flags = f
	tool = selected
	active = equipped
	status = code
	return true

func choose(shell, key: int) -> bool:
	if (flags & (FIRE|ROUTE)) == 0:
		return false
	var action := -1
	if key == KEY_T and tool!=0:
		action = 0 if active!=0 else 3
	elif key in [KEY_F1,KEY_F2] and tool==0:
		action = 1 if key == KEY_F1 else 2
	if action < 0:
		return false
	var body: PackedByteArray = shell._u32(1,shell.live_scene)
	body.append_array(shell._u32(2,shell.road.room))
	body.append_array(shell._u8(3,action))
	shell._send(TOOL,body)
	return true

func show_choices() -> String:
	if status==1:
		return "战果未保存。按 Enter 重试，成功后再离场。"
	if status==2:
		return "装备未保存，请重新选择。"
	if (flags & (FIRE|ROUTE))==0:
		return "救下粮车或拆开木栅，车夫会留下行装。"
	if tool==0:
		return "仅选一件    F1 破栅钩 · 拆栅 1 秒，步速慢    F2 轻履 · 步速快，拆栅 3 秒"
	if active==0:
		return "原装 · 拆栅 2 秒      T 装上" + NAMES[tool]
	return NAMES[active] + (" · 拆栅 1 秒，步速慢" if active==1 else " · 步速快，拆栅 3 秒") + "      T 换回原装"

func show_route() -> String:
	var places := PackedStringArray()
	if flags & FIRE:
		places.append("H 营火休整")
	if flags & ROUTE:
		places.append("R 便道回城")
	return "    ".join(places)

func short_tool() -> String:
	if (flags & (FIRE|ROUTE)) == 0:
		return ""
	if tool == 0:
		return "    行装二选一  F1 破栅钩 / F2 轻履"
	return "    " + NAMES[active] + "  T 换装"

static func draw_camp(canvas: CanvasItem, kind: String, base: Vector2, flags_seen: int, tick: int) -> void:
	var still := preload("res://ui/comfort.gd").reduced
	if kind=="sign":
		var post := base
		canvas.draw_line(post,post+Vector2(0,-70),Color("543824"),9)
		if not flags_seen & ROUTE:
			canvas.draw_rect(Rect2(post-Vector2(30,65),Vector2(60,24)),Color("765136"))
			return
		for i in 7:
			var at := post + Vector2(-45-i*24,22+i*5)
			canvas.draw_line(at+Vector2(-3,-20),at+Vector2(4,19),Color("75462b"),19)
			canvas.draw_line(at+Vector2(-3,-19),at+Vector2(3,16),Color("c29462"),13)
		canvas.draw_colored_polygon(PackedVector2Array([post+Vector2(-48,-58),post+Vector2(-27,-76),
			post+Vector2(40,-76),post+Vector2(40,-40),post+Vector2(-27,-40)]),Color("164b48"))
		canvas.draw_string(ThemeDB.fallback_font,post+Vector2(-26,-51),"← R",HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color("fbe6a1"))
	else:
		var pit := base-Vector2(0,14)
		var flicker := 0.0 if still else sin(tick*0.61)
		for i in 10:
			canvas.draw_circle(pit+Vector2(cos(i*TAU/10)*30,sin(i*TAU/10)*14),8,Color("4a4040"))
		for side in [-1,1]:
			canvas.draw_line(pit+Vector2(-22,-8*side),pit+Vector2(22,8*side),Color("a85b30"),9)
		if not flags_seen & FIRE:
			return
		preload("res://view/journey_art.gd").glow(canvas,pit,86+flicker*5,Color(1,0.53,0.17,0.45))
		canvas.draw_colored_polygon(PackedVector2Array([pit+Vector2(-19,0),pit+Vector2(-17,-36),pit+Vector2(-7,-21),
			pit+Vector2(flicker*7,-56),pit+Vector2(17,-20),pit+Vector2(16,1)]),Color("ff6b32"))
		canvas.draw_circle(pit+Vector2(0,-12),12+flicker,Color("ffd469"))
		canvas.draw_string(ThemeDB.fallback_font,pit+Vector2(-8,-62),"H",HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color("fff0c0"))
