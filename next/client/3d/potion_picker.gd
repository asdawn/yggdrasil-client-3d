extends Control
## Fixed rows prevent a disappearing stack from moving the next size under a click.
const BOTTLES := {1:[2100001,2100002,2100003],2:[2100011,2100012,2100013]}
var hud
var s
var kind := 1
var owner_id := 0
var scene_id := 0

func setup(host) -> void:
	hud=host
	s=hud.s
	position=Vector2(161,455)
	size=Vector2(264,174)
	mouse_filter=MOUSE_FILTER_STOP
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	hide()

func toggle(group: int) -> void:
	if visible and kind==group:
		hide()
		return
	kind=group
	owner_id=s.live_cid
	scene_id=s.live_scene
	show()
	queue_redraw()

func current() -> bool:
	return not hud.blocked and s.live_cid==owner_id and s.live_scene==scene_id and s.hp>0

func tick() -> void:
	if visible:
		if not current():
			hide()
		else:
			queue_redraw()

func need() -> int:
	return maxi(0,s.max_hp-s.hp if kind==1 else s.max_mp-s.mp)

func row_rect(index: int) -> Rect2:
	return Rect2(8,32+40*index,248,36)

func selected(tpl: int) -> Dictionary:
	if not current() or s.collecting_people or not need() or s.field_mouse.potion_left(kind)>100:
		return {}
	# Use the shortcut's binding and slot tie-breakers only within this size.
	var item: Dictionary=s.Satchel.choose_potion(s.cells,kind,s.Satchel.POTENCY[tpl])
	return item if item.get("tpl")==tpl else {}

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		hide()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and not get_global_rect().has_point(event.position):
		if event.button_index==MOUSE_BUTTON_RIGHT:
			for title in ["生命药","法力药"]:
				if hud.controls[title].get_global_rect().has_point(event.position):
					return
		hide()

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed:
		return
	accept_event()
	if event.button_index==MOUSE_BUTTON_RIGHT:
		hide()
	elif event.button_index==MOUSE_BUTTON_LEFT:
		for i in 3:
			if row_rect(i).has_point(event.position):
				var item:=selected(BOTTLES[kind][i])
				if not item.is_empty():
					hide()
					s._drink(kind,item.iid)
				return

func caption(at: Vector2,value: String,tint: Color,width: int,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var px:=17 if preload("res://ui/comfort.gd").large else 15
	var font:=get_theme_default_font()
	while px>11 and font.get_string_size(value,align,-1,px).x>width:
		px-=1
	draw_string(font,at,value,align,width,px,tint)

func _draw() -> void:
	var missing:=need()
	var left: int=s.field_mouse.potion_left(kind)
	var title:="生命" if kind==1 else "法力"
	draw_rect(Rect2(Vector2.ZERO,size).grow(3.),Color("040809a0"))
	draw_rect(Rect2(Vector2.ZERO,size),hud.FILL)
	draw_rect(Rect2(Vector2.ZERO,size),hud.border,false)
	caption(Vector2(13,22),title+("缺 %d"%missing if missing else "已满"),hud.GOLD,115)
	var state:="同类冷却 %d 秒"%(5 if kind==1 else 4)
	if s.collecting_people:
		state="同步行囊中"
	elif left>100:
		state="冷却 %.1f 秒"%(ceilf(left/100.)*.1)
	caption(Vector2(129,22),state,hud.DIM,121,HORIZONTAL_ALIGNMENT_RIGHT)
	var counts:={}
	if not s.collecting_people:
		for cell in s.cells:
			if cell.box==s.Satchel.BAG and cell.tpl in BOTTLES[kind]:
				counts[cell.tpl]=counts.get(cell.tpl,0)+cell.get("qty",1)
	var shortcut: Dictionary=s.Satchel.choose_potion(s.cells,kind,missing) if not s.collecting_people else {}
	for i in 3:
		var tpl: int=BOTTLES[kind][i]
		var count: int=counts.get(tpl,0)
		var box:=row_rect(i)
		var usable: bool=count>0 and missing>0 and left<=100
		var hot: bool=usable and box.has_point(get_local_mouse_position())
		var tint: Color=hud.PALE if usable else hud.DIM
		draw_rect(box,Color("244749") if hot else Color("172833"))
		draw_rect(box,hud.TEAL if hot else Color("3b4a50"),false)
		var p:=box.position
		if shortcut.get("tpl")==tpl:
			caption(p+Vector2(5,24),"◆",hud.GOLD,17)
		var name_: String=s.Satchel.template(tpl).name
		caption(p+Vector2(24,24),name_,tint,88)
		caption(p+Vector2(112,24),"×%d"%count if not s.collecting_people else "…",tint,53)
		var gain: int=mini(missing,s.Satchel.POTENCY[tpl])
		caption(p+Vector2(165,24),"+%d"%gain if count else "—",hud.TEAL if usable else hud.DIM,73,HORIZONTAL_ALIGNMENT_RIGHT)
	caption(Vector2(10,166),"◆ 快捷栏首选    左键用一瓶    右键收起",hud.DIM,244,HORIZONTAL_ALIGNMENT_CENTER)
