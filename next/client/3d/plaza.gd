extends Node3D

const Grid = preload("res://grid.gd")
const Art = preload("res://art.gd")
const VIEW_PITCH := 41.5
const VIEW_YAW := 45.0
const VIEW_FOV := 35.0
const NEAR_DISTANCE := 12.0
const FAR_DISTANCE := 24.0
var camera_distance := 19.0
const OBJECTIVES := ["查看委托看板", "把信交给伊娥", "回看板登记", "送信完成   ·   R 再来一次"]
var grid := Grid.new()
var editor
var props := {}
var defer_city := false
var scenery := Node3D.new()
var floor_node := MeshInstance3D.new()
var terrain_path := "res://maps/royalia.json"
var player := Node3D.new()
var library := preload("res://assets/library.gd").new()
var simple: Node3D
var selection := 0
var detail: Node3D
var camera := Camera3D.new()
var marker := Node3D.new()
var mat := ShaderMaterial.new()
var hud := Label.new()
var prompt := Label.new()
var notice := ""
var notice_until := 0
var wardrobe
var sun := DirectionalLight3D.new()
var gardens := preload("res://assets/groundcover.gd").new()
var climate := preload("res://assets/climate.gd").new()

# The online client also hosts the entrance, the other two cities and all
# hunting grounds. Only a transfer into Royalia needs its 3D fixtures.
func prepare_city() -> void:
	if floor_node.mesh:
		return
	floor_node.mesh = grid.terrain.mesh()
	gardens.init(scenery,grid.terrain,"royalia")
	var sign_font:=SystemFont.new()
	sign_font.font_names=["Noto Sans CJK SC","Microsoft YaHei","PingFang SC"]
	for cell in grid.fixtures:
		var root := Node3D.new()
		scenery.add_child(root)
		props[cell] = root
		root.position = grid.world(Grid.center(cell))
		var key: String = library.ROLES.get(cell, grid.fixtures[cell][0])
		if not gardens.fixture(key,cell,root.position):
			root.add_child(library.make(key,grid.fixtures[cell]))
		# Both forge roofs cover the duplicate fixture label. The adjacent
		# smith is the interaction target and retains his own nameplate.
		if key!="forge" and library.catalog.get(key,{}).has("name"):
			var label:=preload("res://region.gd").label(root,library.catalog[key].name,sign_font,
				4.2 if key=="gate" else 2.55,Color("fff0d5"))
			if key=="gate":
				label.name="GateName"
	preload("res://assets/rampart.gd").new().build(grid,gardens,floor_node)
	gardens.finish()
	gardens.shade(mat)

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--terrain="):
			terrain_path = arg.trim_prefix("--terrain=")
	if not grid.load_map(terrain_path):
		push_error("王都地图读取失败，请从仓库中的 next/client/3d 启动")
		get_tree().quit(1)
		return
	mat.shader = preload("res://paving.gdshader")
	floor_node.material_override = mat
	add_child(scenery)
	scenery.add_child(floor_node)
	floor_node.layers=climate.NO_REFLECTION
	if not defer_city:
		prepare_city()
	add_child(player)
	preview(0)
	add_child(marker)
	add_child(sun)
	sun.rotation_degrees = Vector3(-54,-32,0)
	sun.light_energy = .65
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.set_perspective(VIEW_FOV,.1,90.0)
	add_child(camera)
	camera.rotation_degrees = Vector3(-VIEW_PITCH,VIEW_YAW,0)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff3df")
	env.ambient_light_energy = .4
	camera.environment = env
	add_child(climate)
	climate.setup(self)
	if not defer_city:
		climate.change("royalia",0,mat,gardens.mat)
	var layer := CanvasLayer.new()
	add_child(layer)
	for label in [hud, prompt]:
		layer.add_child(label)
		var font := SystemFont.new()
		font.font_names = ["Noto Sans CJK SC", "Microsoft YaHei", "PingFang SC"]
		label.add_theme_font_override("font", font)
		label.add_theme_font_size_override("font_size", 19)
		var panel := StyleBoxFlat.new()
		panel.bg_color = Color("102231eb")
		panel.border_color = Art.GOLD
		panel.border_width_left = 3
		panel.set_content_margin_all(12)
		label.add_theme_stylebox_override("normal", panel)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.position = Vector2(22,20)
	prompt.position = Vector2(22,644)
	sync_view()
	if "--map-editor" in OS.get_cmdline_user_args():
		editor = preload("res://map_editor.gd").new()
		editor.setup(self,terrain_path)
	else:
		wardrobe = preload("res://assets/wardrobe.gd").new()
		wardrobe.setup(self,layer)
		if "--wardrobe" in OS.get_cmdline_user_args():
			preview(2)
			wardrobe.open_or_close()
			sync_view()

func preview(index: int, character := "") -> void:
	var next := library.make(character if character!="" else library.PREVIEWS[index])
	if next == null:
		message("模型未加载")
		return
	if simple != null:
		simple.free()
	if detail != null:
		detail.visible = false
	selection = index
	simple = next
	player.add_child(simple)

func swap() -> bool:
	if not is_instance_valid(detail):
		detail = library.make("lastiara")
		if detail == null:
			message("未能加载拉丝媞雅拉，保留灰盒")
			return false
		player.add_child(detail)
	simple.visible = not simple.visible
	detail.visible = not simple.visible
	return true

func message(value: String) -> void:
	notice = value
	notice_until = Time.get_ticks_msec() + 1800

func follow_player() -> void:
	# Keep the feet just below screen centre at every zoom level.
	camera.position = player.position + (camera.basis.z + camera.basis.y*.048)*camera_distance
	climate.follow(player.position)

func zoom(event: InputEventMouseButton) -> bool:
	if not event.pressed or event.button_index not in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		return false
	var amount := event.factor if event.factor>0 else 1.0
	camera_distance = clampf(camera_distance + (-amount if event.button_index==MOUSE_BUTTON_WHEEL_UP else amount),NEAR_DISTANCE,FAR_DISTANCE)
	follow_player()
	get_viewport().set_input_as_handled()
	return true

func walk_direction() -> Vector2i:
	var keys := Input.get_vector("ui_left","ui_right","ui_down","ui_up")
	keys.x += int(Input.is_key_pressed(KEY_D)) - int(Input.is_key_pressed(KEY_A))
	keys.y += int(Input.is_key_pressed(KEY_W)) - int(Input.is_key_pressed(KEY_S))
	return screen_to_grid(keys)

func screen_to_grid(keys: Vector2) -> Vector2i:
	# Screen up is camera forward, while grid +Y is world -Z.
	return Vector2i(keys.sign().rotated(camera.rotation.y).round()).sign()

func hit_object(point: Vector2,foot: Vector3,height: float,radius: float) -> bool:
	var head := foot+Vector3.UP*height
	if camera.is_position_behind(foot) or camera.is_position_behind(head):
		return false
	var base := camera.unproject_position(foot)
	var top := camera.unproject_position(head)
	var edge := camera.unproject_position(foot+camera.basis.x*radius)
	var width := maxf(14.0,base.distance_to(edge))
	return Geometry2D.get_closest_point_to_segment(point,base,top).distance_to(point)<=width

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (not wardrobe or not wardrobe.panel.visible) and zoom(event):
		return
	if editor:
		editor.input(self,event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_7:
			preview(event.keycode - KEY_1)
		match event.keycode:
			KEY_ESCAPE:
				if wardrobe.panel.visible:
					wardrobe.close()
				else:
					get_tree().quit()
			KEY_R:
				grid.cancel()
				grid.stage = 0
				grid.level = 0
				grid.pos = Grid.center(Grid.SPAWN)
				notice_until = 0
			KEY_V: swap()
			KEY_SPACE:
				var current = simple if simple.visible else detail
				if current.has_method("strike"):
					current.strike()
			KEY_E:
				if not grid.interact() and grid.stage < Grid.EVENTS.size():
					message("请靠近金圈内的目标")
			KEY_B:
				if grid.stage < Grid.EVENTS.size():
					grid.go(grid.target())
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cell := grid.terrain.pick(camera.project_ray_origin(event.position), camera.project_ray_normal(event.position),event.ctrl_pressed or under_bridge())
		if marker.visible and hit_object(event.position,marker.position,1.8,.42):
			cell = grid.target()
		if not grid.go(cell,grid.terrain.picked_layer):
			message("此处无法通行")

func _physics_process(delta: float) -> void:
	var dir := Vector2(walk_direction()).normalized()
	if editor:
		editor.update(self,dir,delta)
		return
	var before := grid.pos
	grid.tick(dir, delta * (7 if Input.is_key_pressed(KEY_SHIFT) else 4))
	var current = simple if simple.visible else detail
	if current.has_method("strike"):
		current.moving = before != grid.pos
		current.running = Input.is_key_pressed(KEY_SHIFT)
	if before != grid.pos:
		var step := grid.pos - before
		player.rotation.y = atan2(step.x,-step.y)
	sync_view()

func under_bridge() -> bool:
	return not editor and grid.level==0 and grid.terrain.deck.has(Vector2i(grid.pos.floor()))

func sync_view() -> void:
	player.position = grid.terrain.world(grid.pos,grid.level)
	mat.set_shader_parameter("hide_deck",under_bridge())
	follow_player()
	marker.visible = grid.stage < Grid.EVENTS.size()
	marker.position = grid.world(Grid.center(grid.target())) + Vector3.UP*.035
	mat.set_shader_parameter("target", marker.position)
	mat.set_shader_parameter("reach", Grid.REACH if marker.visible else 0.0)
	var goal: String = OBJECTIVES[grid.stage]
	if marker.visible:
		goal += "  %s" % grid.target()
	hud.text = "迈锡尼   /   王都广场      %s   ·   %s\n%s" % [Vector2i(grid.pos.floor()), library.catalog[library.PREVIEWS[selection]].name if simple.visible else "拉丝媞雅拉", goal]
	hud.text += "   ·   层 %d  高度 %.2f" % [grid.level,player.position.y]
	prompt.text = "左键 / WASD 移动    Shift 跑    B 寻路    E 交互    1–3 职业    4–7 怪物预览    V 换模    R 重置    Esc 退出"
	if Time.get_ticks_msec() < notice_until:
		prompt.text = notice
	elif grid.in_range():
		prompt.text = "E   " + goal + "       ·       V 换模"
