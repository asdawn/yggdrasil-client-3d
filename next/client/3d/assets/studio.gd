extends SceneTree
## One orthographic viewport, four replicated rest poses and a larger lit study.
## The rig overlay is projected from the imported bind transforms, never traced.
const Finish = preload("res://assets/finish.gd")
const Art = preload("res://art.gd")
const H := 768
const W := 504
const FULL := H+4*W
const SKY := Color("6fddf5")
const GOLD := Color("f4c87c")
var stage := SubViewport.new()
var camera := Camera3D.new()
var ink := Control.new()
var world := Node3D.new()
var strokes := []
var markers := []
var status := ""
var font := SystemFont.new()
var exported := 0

func _initialize() -> void:
	go.call_deferred()

func go() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	font.font_names = ["Microsoft YaHei","Noto Sans CJK SC","PingFang SC"]
	stage.size = Vector2i(FULL,H)
	stage.own_world_3d = true
	stage.msaa_3d = Viewport.MSAA_2X
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(stage)
	stage.add_child(world)
	world.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.0
	camera.position = Vector3(0,0,5)
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("141d26")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("e1e7ff")
	camera.environment.ambient_light_energy = .52
	for spec in [[-35,-37,"fff2de",.78],[-27,139,"b1ddff",1.24],[18,38,"c1dcff",.23]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(spec[0],spec[1],0)
		sun.light_color = Color(spec[2])
		sun.light_energy = spec[3]
		world.add_child(sun)
	stage.add_child(ink)
	ink.size = stage.size
	ink.draw.connect(diagram)
	var args := OS.get_cmdline_user_args()
	var queue: Array = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	for row in queue:
		var ok := await capture(row)
		if not ok:
			push_error("Model sheet failed: "+row.key)
			quit(1)
			return
	print("STUDIO PASS ",exported)
	quit()

func capture(row: Dictionary) -> bool:
	var raw := Art.detailed(row.path)
	if not raw: return false
	for player in raw.find_children("*","AnimationPlayer",true,false):
		player.autoplay = ""
		player.stop()
	var finishes := Finish.apply(raw)
	var holder := Node3D.new()
	world.add_child(holder)
	strokes.clear()
	markers.clear()
	var views := []
	var boxes := []
	var common := .0
	for i in 5:
		var body := Node3D.new()
		holder.add_child(body)
		body.add_child(raw if i==0 else raw.duplicate())
		body.rotation = Vector3(.245,-.589,0) if i==0 else Vector3(0,[0.,0.,PI/2,PI,-.36][i],0)
		var bounds := AABB()
		var first := true
		for mesh in body.find_children("*","MeshInstance3D",true,false):
			var box: AABB = mesh.global_transform*mesh.get_aabb()
			bounds = box if first else bounds.merge(box)
			first = false
		if first: return false
		boxes.append(bounds)
		views.append(body)
		if i>0: common = maxf(common,maxf(bounds.size.x/.56,bounds.size.y/.825))
	for i in 5:
		var box: AABB = boxes[i]
		var body: Node3D = views[i]
		var scale := 1.0/(maxf(box.size.x/.855,box.size.y/.89) if i==0 else common)
		var x := H*.5 if i==0 else H+(i-.5)*W
		body.scale = Vector3.ONE*scale
		body.position = Vector3((x-FULL*.5)/H,0 if i==0 else -.018,0)-box.get_center()*scale
		if i==4:
			mark_rig(body,row.key)
	ink.queue_redraw()
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image := stage.get_texture().get_image()
	var prefix: String = row.out
	var ok := image.get_region(Rect2i(0,0,H,H)).save_webp(prefix+"-render.webp",true,.93)==OK
	ok = ok and image.get_region(Rect2i(H,0,4*W,H)).save_webp(prefix+"-views.webp",true,.93)==OK
	holder.free()
	exported += 1
	print(row.key,"  ",status,"  materials ",finishes)
	return ok

func project(v: Vector3) -> Vector2:
	return Vector2(FULL*.5+v.x*H,H*(.5-v.y))

func mark_rig(body: Node3D,_key: String) -> void:
	var rigs := body.find_children("*","Skeleton3D",true,false)
	var shade := StandardMaterial3D.new()
	shade.albedo_color = Color("506376")
	shade.roughness = .94
	var pieces := []
	for mesh in body.find_children("*","MeshInstance3D",true,false):
		mesh.material_override = shade
		pieces.append(mesh)
	if not rigs.is_empty():
		var sk: Skeleton3D = rigs[0]
		for i in sk.get_bone_count():
			var at := project(sk.to_global(sk.get_bone_global_rest(i).origin))
			var parent := sk.get_bone_parent(i)
			if parent>=0:
				strokes.append([project(sk.to_global(sk.get_bone_global_rest(parent).origin)),at])
			markers.append(at)
		status = "骨架   /   %02d 关节"%markers.size()
	elif pieces.size()>1:
		for mesh in pieces:
			var origin := project(mesh.global_position)
			var center := project(mesh.to_global(mesh.get_aabb().get_center()))
			markers.append(origin)
			strokes.append([origin,center])
		status = "部件   /   %02d 枢轴"%markers.size()
	else:
		var mesh: MeshInstance3D = pieces[0]
		var edges := {}
		for i in mesh.mesh.get_surface_count():
			var data := mesh.mesh.surface_get_arrays(i)
			var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var ids: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			for j in range(0,ids.size(),3):
				for n in 3:
					var a := ids[j+n]
					var b := ids[j+(n+1)%3]
					if edges.has(Vector2i(mini(a,b),maxi(a,b))): continue
					edges[Vector2i(mini(a,b),maxi(a,b))] = true
					strokes.append([project(mesh.to_global(vertices[a])),project(mesh.to_global(vertices[b]))])
		status = "静态网格   /   线框"

func diagram() -> void:
	var color := Color("496375")
	for i in 4:
		var x := H+i*W
		ink.draw_line(Vector2(x,0),Vector2(x,H),color)
		ink.draw_string(font,Vector2(x+25,42),["01    正面     FRONT","02    侧面     SIDE","03    背面     BACK","04    "+status][i],HORIZONTAL_ALIGNMENT_LEFT,W-50,22,GOLD)
		ink.draw_line(Vector2(x+25,61),Vector2(x+W-25,61),color)
		ink.draw_line(Vector2(x+25,H-32),Vector2(x+W-25,H-32),color)
		for j in 21:
			var at := Vector2(x+25+(W-50)*j*.05,H-32)
			ink.draw_line(at,at+Vector2.DOWN*(10 if j%5==0 else 4),color)
	for pair in strokes:
		if markers.is_empty():
			ink.draw_line(pair[0],pair[1],Color("98d3ee66"),1)
		else:
			ink.draw_line(pair[0],pair[1],Color("101d27"),6,true)
			ink.draw_line(pair[0],pair[1],SKY,2.8,true)
	for at in markers:
		ink.draw_circle(at,6,Color("122025"),true,-1,true)
		ink.draw_circle(at,4,GOLD,true,-1,true)
