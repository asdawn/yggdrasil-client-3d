extends RefCounted
const SURFACES := ["stone","grass","water","terrace","ramp","deck"]
const SLOPES := [[.5,0],[0,.5],[-.5,0],[0,-.5]]
var rows: Array
var history: Array = []
var patch := 0
var height := 0.0
var direction := 0
var start := Vector2i(-1,-1)
var output := "user://royalia.json"
var status := "左键依次选矩形两角，右键删除整块"

func setup(scene,path: String) -> void:
	rows = JSON.parse_string(FileAccess.get_file_as_string(path))
	scene.player.hide()
	scene.grid.pos = Vector2(48.5,46.5)
	scene.grid.stage = 3
	scene.sync_view()

func apply(scene, next: Array) -> bool:
	var candidate := preload("res://terrain.gd").new()
	var g = scene.grid
	if not candidate.configure(g.SIZE,next):
		status = "无效区域、同层重叠或桥下净空不足两格"
		return false
	g.terrain = candidate
	g.rebuild()
	history.append(rows)
	rows = next
	scene.floor_node.mesh = candidate.mesh()
	if DisplayServer.get_name()!="headless":
		var margin:=preload("res://assets/surfaces.gd").court_mask(candidate,"grass")
		scene.mat.set_shader_parameter("court_margin",margin)
	for c in scene.props:
		scene.props[c].position = g.world(g.center(c))
	status = "草稿已修改，F5 验证并保存"
	return true

func validate(scene) -> bool:
	var g = scene.grid
	if not g.walkable(g.SPAWN):
		return false
	for cell in [Vector2i(48,57),Vector2i(46,33),Vector2i(50,28)]:
		if not g.walkable(cell) or g.nav.get_id_path(g.id(g.SPAWN),g.id(cell)).is_empty():
			return false
	for cell in g.terrain.deck:
		if g.nav.get_id_path(g.id(g.SPAWN),g.id(cell,1)).is_empty():
			return false
	return true

func save(scene) -> bool:
	if not validate(scene):
		status = "保存失败，出生点、狮门、看板、伊娥或桥面不可达"
		return false
	var file := FileAccess.open(output+".tmp",FileAccess.WRITE)
	if not file:
		return false
	file.store_string(JSON.stringify(rows,"  ")+"\n")
	file.flush()
	var ok := file.get_error()==OK
	file.close()
	if not ok or DirAccess.rename_absolute(ProjectSettings.globalize_path(output+".tmp"),ProjectSettings.globalize_path(output))!=OK:
		status = "写入失败"
		return false
	status = "已保存 "+ProjectSettings.globalize_path(output)
	return true

func input(scene,event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode>=KEY_1 and event.keycode<=KEY_6:
			patch = event.keycode-KEY_1
			height = [0.0,0.0,-.25,1.0,0.0,2.5][patch]
		match event.keycode:
			KEY_Q: height -= .25
			KEY_E: height += .25
			KEY_R: direction = (direction+1)%4
			KEY_F5: save(scene)
			KEY_Z:
				if not history.is_empty():
					var old: Array = history.pop_back()
					if apply(scene,old):
						history.pop_back()
						status = "已撤销"
			KEY_ESCAPE:
				if start.x<0:
					scene.get_tree().quit()
				start = Vector2i(-1,-1)
	if event is InputEventMouseButton and event.pressed:
		var terrain = scene.grid.terrain
		var camera = scene.camera
		var cell: Vector2i = terrain.pick(camera.project_ray_origin(event.position),camera.project_ray_normal(event.position),event.ctrl_pressed)
		if cell.x<0:
			return
		var next := rows.duplicate(true)
		if event.button_index==MOUSE_BUTTON_RIGHT:
			start = Vector2i(-1,-1)
			for row in rows:
				var r = row.rect
				if row.get("layer",0)==terrain.picked_layer and Rect2i(r[0],r[1],r[2]-r[0],r[3]-r[1]).has_point(cell):
					next.erase(row)
					apply(scene,next)
					return
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if start.x<0:
				start = cell
				return
			var row := {"rect":[mini(start.x,cell.x),mini(start.y,cell.y),maxi(start.x,cell.x)+1,maxi(start.y,cell.y)+1],"height":height,"surface":SURFACES[patch]}
			if patch==4:
				row.slope = SLOPES[direction]
			if patch==5:
				row.layer = 1
			next.append(row)
			apply(scene,next)
			start = Vector2i(-1,-1)

func update(scene,dir: Vector2,delta: float) -> void:
	scene.grid.pos = (scene.grid.pos+dir*delta*10).clamp(Vector2.ONE,Vector2(95,63))
	scene.sync_view()
	scene.hud.text = "王都地图编辑   %s   高度 %.2f   坡向 %s   起点 %s\n%s"%[SURFACES[patch],height,SLOPES[direction],start,status]
	scene.prompt.text = "WASD 平移   1 石  2 草  3 水  4 台  5 坡  6 桥   Q/E 高度   R 转坡   Z 撤销   F5 保存   Esc 取消或退出"
