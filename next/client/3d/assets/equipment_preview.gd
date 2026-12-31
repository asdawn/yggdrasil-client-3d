extends SubViewport
## Rate-limited turntable. Never reparent the field avatar or the fitting-room model.
const FRAME := Rect2(64,59,240,244)
var start := .34
const LEFT := [1,2,5,8,9,10]
const RIGHT := [3,4,6,7,11]
const RESET := Rect2(288,268,64,34)
var pivot := Node3D.new()
var camera := Camera3D.new()
var actor
var source := 0
var signature := []
var dragging := false
var pause_until:=0
var elapsed:=0.

func _process(delta:float) -> void:
	if not actor or dragging or not get_parent().is_visible_in_tree() or preload("res://ui/comfort.gd").reduced or Time.get_ticks_msec()<pause_until:
		return
	elapsed+=delta
	if elapsed<.033:
		return
	pivot.rotation.y+=minf(.1,elapsed)*.52
	elapsed=0
	render_target_update_mode=UPDATE_ONCE
	get_parent().queue_redraw()
	if get_parent().rack:
		get_parent().rack.queue_redraw()

func _ready() -> void:
	size = Vector2i(FRAME.size*2.)
	own_world_3d = true
	transparent_bg = true
	gui_disable_input = true
	render_target_update_mode = UPDATE_DISABLED
	msaa_3d = Viewport.MSAA_2X
	add_child(pivot)
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.34
	camera.far = 10.
	camera.position = Vector3(0,1.59,4.5)
	camera.look_at(Vector3(0,.98,0))
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color.TRANSPARENT
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("d5e1fb")
	camera.environment.ambient_light_energy = .56
	light(Vector3(-36,-31,0),Color("ffecd5"),1.08)
	light(Vector3(-29,139,0),Color("9adfff"),1.48)
	light(Vector3(-24,59,0),Color("dbc4aa"),.45)

func light(angles: Vector3,tone: Color,energy: float) -> void:
	var lamp:=DirectionalLight3D.new()
	lamp.rotation_degrees=angles
	lamp.light_color=tone
	lamp.light_energy=energy
	add_child(lamp)

func sync(game) -> void:
	var wardrobe=game.view.wardrobe
	var current=game.live_avatar()
	if not is_instance_valid(current):
		return
	if source!=current.get_instance_id():
		if actor:
			actor.free()
		var role:=String(current.name)
		var look:int=current.get_meta("look",0)
		actor=game.view.library.make_portrait(role,look-1) if look else game.view.library.make(role)
		if not actor:
			return
		pivot.add_child(actor)
		start=-.45 if role=="archer" else .34
		pivot.rotation.y=start
		dragging=false
		actor.set_process(false)
		source=current.get_instance_id()
		signature.clear()
	# Ignore unrelated inventory revisions and wear until a piece breaks.
	var state:=[game.Comfort.reduced]
	for slot in [1,2,3,4,5,6,7,11]:
		var item:Dictionary=wardrobe.gear_rows.get(slot,{})
		state.append([item.get("tpl",0),item.get("grade",0),item.get("plus",0),item.get("dur",0)>0])
	if state==signature:
		return
	signature=state
	wardrobe.apply_snapshot(actor)
	actor._process(0.)
	render_target_update_mode=UPDATE_ONCE

func handle(event: InputEventMouse,slot: int,frame:=FRAME,reset:=RESET) -> bool:
	if event is InputEventMouseMotion and dragging:
		dragging=(event.button_mask&MOUSE_BUTTON_MASK_LEFT)!=0
		if dragging:
			pivot.rotation.y+=event.relative.x*.018
			render_target_update_mode=UPDATE_ONCE
			return true
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if not event.pressed:
			var held:=dragging
			if held:
				pause_until=Time.get_ticks_msec()+2400
			dragging=false
			return held
		if reset.has_point(event.position):
			pause_until=Time.get_ticks_msec()+2400
			pivot.rotation.y=start
			render_target_update_mode=UPDATE_ONCE
			return true
		if actor!=null and slot<0 and frame.has_point(event.position):
			dragging=true
			if event.double_click:
				pivot.rotation.y=start
				render_target_update_mode=UPDATE_ONCE
			return true
	return false

func contains(point: Vector2,slot: int) -> bool:
	return actor!=null and slot<0 and FRAME.has_point(point) and not RESET.has_point(point)

func slot_rect(slot: int) -> Rect2:
	var left:=slot in LEFT
	var index:=LEFT.find(slot) if left else RIGHT.find(slot)
	return Rect2(16 if left else 314,61+41*index,38,38)

func label(panel,slot: int,text: String,ink: Color) -> void:
	var box:=slot_rect(slot)
	var point:=Vector2(56 if slot in LEFT else 283,box.position.y+24)
	panel.line(point,text,ink,12,29,HORIZONTAL_ALIGNMENT_CENTER)

func paint(panel: Control,accent: Color) -> void:
	var center:=Vector2(184,175)
	panel.draw_circle(center,104.,Color("0e1221c4"),true,-1,true)
	var gold:=Color(accent,.64)
	panel.draw_arc(center,99.,0,TAU,96,gold,1.,true)
	panel.draw_arc(center,95.,0,TAU,96,Color(accent,.32),.8,true)
	for i in 48:
		var ray:=Vector2.from_angle(TAU*i/48.)
		panel.draw_line(center+ray*95.,center+ray*(87. if i%4==0 else 92.),gold,1.,true)
	panel.draw_set_transform(Vector2(184,280),0.,Vector2(1,.22))
	panel.draw_circle(Vector2.ZERO,49.,Color("080907df"),true,-1,true)
	panel.draw_arc(Vector2.ZERO,49.,0,TAU,64,gold,1.6,true)
	panel.draw_set_transform(Vector2.ZERO)
	panel.draw_texture_rect(get_texture(),FRAME,false)
	var over:=RESET.has_point(panel.get_local_mouse_position())
	panel.draw_rect(RESET,Color("503f2c") if over else Color("221e1a"))
	panel.draw_rect(RESET,gold,false,1)
	panel.draw_string(panel.get_theme_font("font"),RESET.position+Vector2(0,22),"复位",HORIZONTAL_ALIGNMENT_CENTER,64,14,accent)
