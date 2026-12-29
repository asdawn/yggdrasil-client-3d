extends SceneTree

const Plaza = preload("res://plaza.gd")
const Grid = preload("res://grid.gd")

func _initialize() -> void:
	create_timer(15).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	var scene := Plaza.new()
	root.add_child(scene)
	scene.set_physics_process(false)
	var g := scene.grid
	camera_checks(scene)
	field_checks()
	rampart_checks(scene)
	terrain_checks(scene)
	bridge_checks(scene)
	var library = scene.library
	for key in library.actors.keys()+library.TOWN:
		assert(library.sources.has(key),key)
		var file: String = library.sources[key]
		assert(file.ends_with(".glb") and (file.begins_with("res://../../models/field/") or file.begins_with("res://../../art/3d/")))
		var instance = library.make(key)
		assert(instance and instance.find_children("*","MeshInstance3D",true,false).size()>0)
		if library.actors.has(key):
			assert(instance.has_method("act") and instance.skeleton.get_bone_count()>=16)
		instance.free()
	check_bestiary(library)
	check_coins(library)
	print("GLB replacements PASS ",library.actors.size()," actors, ",library.TOWN.size()," props")
	assert(g.walkable(Grid.SPAWN) and not g.walkable(Grid.BOARD))
	assert(g.walkable(Vector2i(48,57)) and not g.walkable(Vector2i(47,57)))
	assert(not g.go(Vector2i(43,29)))
	assert(not g.interact())
	g.pos = Grid.center(Grid.BOARD) + Vector2(0,-2.001)
	assert(not g.in_range())
	g.pos = Grid.center(Grid.BOARD) + Vector2(0,-2)
	assert(g.in_range())
	g.pos = Grid.center(Grid.SPAWN)
	assert(g.go(Vector2i(43,31)))
	for i in 300:
		g.tick(Vector2.ZERO, 0.1)
		assert(g.walkable(Vector2i(g.pos.floor())))
	assert(g.pos == Grid.center(Vector2i(43,31)))
	g.pos = Grid.center(Grid.SPAWN)
	scene.sync_view()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = scene.camera.unproject_position(scene.marker.position + Vector3.UP)
	scene._unhandled_input(click)
	assert(g.pending and not g.route.is_empty())
	g.tick(Vector2.RIGHT, .1)
	assert(not g.pending and g.route.is_empty())
	g.pos = Grid.center(Grid.SPAWN)
	for stage in 3:
		assert(g.go(g.target()))
		g.tick(Vector2.ZERO,.1)
		var old := g.pos
		var path := g.route.duplicate()
		scene.sync_view()
		var anchor := scene.marker.position
		if "--model" in OS.get_cmdline_user_args():
			assert(scene.swap())
		scene.sync_view()
		assert(g.stage == stage and g.pos == old and g.route == path and g.pending)
		assert(scene.marker.position == anchor and scene.player.position == g.world(old))
		for i in 300:
			g.tick(Vector2.ZERO, .1)
			assert(g.walkable(Vector2i(g.pos.floor())))
			if g.stage != stage:
				break
		assert(g.stage == stage+1 and not g.pending and g.route.is_empty())
	assert(not g.interact())
	print("PASS: map, route, reach, anchors, three events. GLB: ", is_instance_valid(scene.detail))
	quit()

func check_bestiary(library) -> void:
	var aliases: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/bestiary.json"))
	var used := {}
	assert(aliases.size()==123)
	for mob in aliases:
		var key: String = aliases[mob]
		if used.has(key): continue
		var model = library.make(key)
		assert(model and model.has_method("act") and library.sources.has(key), mob)
		root.add_child(model)
		var rig: Skeleton3D = model.skeleton
		assert(rig.get_bone_count()>0, key)
		for clip in ["walk","attack","hurt","death"]:
			model.act(clip)
			model._process(.17)
			for bone in rig.get_bone_count():
				assert(rig.get_bone_global_pose(bone).is_finite(),key)
		model.free()
		used[key] = true
	print("Bestiary PASS ",aliases.size()," entries, ",used.size()," animated rigs")

func camera_checks(scene: Plaza) -> void:
	var camera := scene.camera
	assert(camera.projection==Camera3D.PROJECTION_PERSPECTIVE and is_equal_approx(camera.fov,35.0))
	assert(camera.rotation_degrees.is_equal_approx(Vector3(-41.5,45,0)))
	var centre := camera.unproject_position(scene.player.position)
	var distance := scene.camera_distance
	var wheel := InputEventMouseButton.new()
	wheel.pressed = true
	wheel.factor = 100
	for button in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		wheel.button_index = button
		scene._unhandled_input(wheel)
		assert(scene.camera_distance==(scene.NEAR_DISTANCE if button==MOUSE_BUTTON_WHEEL_UP else scene.FAR_DISTANCE))
		assert(centre.distance_to(camera.unproject_position(scene.player.position))<.01)
		for x in range(-1,2):
			for y in range(-1,2):
				if x==0 and y==0:
					continue
				var d := scene.screen_to_grid(Vector2(x,y))
				var pos := Grid.SPAWN+d
				var point := camera.unproject_position(scene.grid.world(Grid.center(pos)))
				assert(Vector2i((point-centre).round().sign())==Vector2i(x,-y))
				var hit := scene.grid.terrain.pick(camera.project_ray_origin(point),camera.project_ray_normal(point))
				assert(hit==pos,str([point,hit,pos,camera.project_ray_origin(point),camera.project_ray_normal(point)]))
	scene.camera_distance = distance
	scene.follow_player()
	print("PASS: perspective, zoom limits, screen-relative keys and eight ground picks")

func check_coins(library) -> void:
	var diameters := {"gold_aqua":.040,"silver_aqua":.032,"aqua":.024}
	for key in diameters:
		var coin: Node3D = library.make(key)
		assert(coin and library.sources[key].ends_with("-lite.glb"))
		var bounds := AABB()
		var parts := coin.find_children("*","MeshInstance3D",true,false)
		assert(parts.size()==3)
		for part in parts:
			bounds = bounds.merge(part.mesh.get_aabb())
			if part.name!="Rim":
				var metal: StandardMaterial3D = part.get_active_material(0)
				assert(metal.albedo_texture and metal.normal_enabled and metal.normal_texture)
		var d: float = diameters[key]
		assert(bounds.size.is_equal_approx(Vector3(d,d,d*.1)))
		coin.free()
	print("AQUA PASS 40 / 32 / 24 mm")

func field_checks() -> void:
	var ground:=preload("res://terrain.gd").new()
	assert(ground.configure(Vector2i(192,128),[{"rect":[0,0,192,128],"surface":"grass","height":0}]))
	for row in [32,95]:
		for x in 192:
			ground.tiles[Vector2i(x,row)]=["terrace",0.,Vector2.ZERO]
	# A different material on just one cell must split both axes.
	ground.tiles[Vector2i(79,32)]=["stone",0.,Vector2.ZERO]
	var data:=ground.field_mesh().surface_get_arrays(0)
	var verts: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var kinds: PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	assert(verts.size()==3*5*6)
	for i in range(0,verts.size(),6):
		var a:=Vector2i(int(verts[i].x),int(-verts[i].z))
		var b:=Vector2i(int(verts[i+1].x),int(-verts[i+1].z))
		for x in range(a.x,b.x):
			for y in range(a.y,b.y):
				assert(kinds[i].x==ground.SURFACE_IDS[ground.surface(Vector2i(x,y))])
	for p in [Vector2i.ZERO,Vector2i(79,32),Vector2i(80,32),Vector2i(191,127)]:
		var ray:=Vector3(p.x+.5,5.,-p.y-.5)
		assert(ground.pick(ray,Vector3.DOWN)==p)
	# Future non-flat regions must retain the full mesh and picking data.
	ground.tiles[Vector2i.ZERO]=["ramp",.5,Vector2(.25,0)]
	ground.field_mesh()
	assert(not ground.walls.is_empty() and ground.ground_planes.size()==2)
	ground.tiles[Vector2i.ZERO]=["grass",0.,Vector2.ZERO]
	ground.field_mesh()
	assert(ground.walls.is_empty() and ground.ground_planes.size()==1 and ground.upper_start==0)
	print("FIELD PASS merged lanes, isolated stone, ray hits, ramp fallback")

func rampart_checks(scene: Plaza) -> void:
	var g:=scene.grid
	var bank: MeshInstance3D=scene.scenery.get_node("Moat")
	assert(bank.material_override==scene.mat and bank.layers==scene.floor_node.layers)
	var masonry:=preload("res://assets/masonry.gd").new()
	var blocks: Array[Mesh]=[]
	for part in ["watch","merlon","parapet"]:
		blocks.append(masonry.model(part,"royalia"))
	var count:=0
	for node in scene.scenery.get_children():
		if not node is MultiMeshInstance3D or node.multimesh.mesh not in blocks:
			continue
		var group: MultiMesh=node.multimesh
		count+=group.instance_count
		if DisplayServer.get_name()=="headless":
			continue
		for i in group.instance_count:
			var pos:=group.get_instance_transform(i).origin
			assert(not g.walkable(Vector2i(pos.x,-pos.z)))
	assert(count>=2*(g.SIZE.x+g.SIZE.y)-4)
	for outside in [Vector3(-3,4,-33),Vector3(52,4,-67)]:
		assert(g.terrain.pick(outside,Vector3.DOWN)==Vector2i(-1,-1))
	var distance:=scene.camera_distance
	for cell in [Vector2i(1,31),Vector2i(94,31),Vector2i(2,57),Vector2i(48,57),Vector2i(4,1)]:
		assert(g.walkable(cell))
		g.pos=Grid.center(cell)
		for zoom in [scene.NEAR_DISTANCE,scene.FAR_DISTANCE]:
			scene.camera_distance=zoom
			scene.sync_view()
			var click:=scene.camera.unproject_position(scene.player.position)
			assert(g.terrain.pick(scene.camera.project_ray_origin(click),scene.camera.project_ray_normal(click))==cell)
	scene.camera_distance=distance
	g.pos=Grid.center(Grid.SPAWN)
	scene.sync_view()
	print("RAMPART PASS ",count," blocks, moat excluded from picking, near/far border hits")

func terrain_checks(scene: Plaza) -> void:
	var g := scene.grid
	for index in scene.library.PREVIEWS.size():
		scene.preview(index)
		assert(scene.simple.name == scene.library.PREVIEWS[index])
		check_actor(scene.simple)
		assert(scene.simple.get_child_count() > 0 and g.pos == Grid.center(Grid.SPAWN))
	scene.preview(0)
	for cell in g.fixtures:
		var key: String = scene.library.ROLES.get(cell,g.fixtures[cell][0])
		assert(scene.library.catalog.has(key))
	assert(not g.go(Vector2i(55,25)))
	assert(g.terrain.surface(Vector2i(54,27))=="grass")
	assert(g.world(Vector2(48.5,31)).y == .5)
	assert(g.world(Vector2(48.5,40)).y == .5)
	assert(g.world(Grid.center(Grid.BOARD)).y == 1.0)
	for p in [Vector2(48.5,31.5), Vector2(45.5,33.5), Vector2(55.5,25.5)]:
		var screen := scene.camera.unproject_position(g.world(p))
		var cell := g.terrain.pick(scene.camera.project_ray_origin(screen), scene.camera.project_ray_normal(screen))
		assert(cell == Vector2i(p))
	# Isolate interaction checks from navigation by changing just one surface.
	var cell := Vector2i(46,33)
	var original: Array = g.terrain.tiles[cell]
	g.pos = Grid.center(cell)
	assert(g.in_range())
	g.terrain.tiles[cell] = ["stone",0.0,Vector2.ZERO]
	assert(not g.interact())
	g.terrain.tiles[cell] = ["stone",0.7,Vector2.ZERO]
	assert(not g.interact())
	g.terrain.tiles[cell] = original
	assert(g.in_range() and g.stage == 0)
	g.pos = Vector2(45.5,31.5)
	g.tick(Vector2.DOWN,1.2)
	assert(g.pos.y < 32)
	g.tick(Vector2.RIGHT,1.2)
	assert(g.pos.x < 46)
	assert(g.go(Vector2i(45,32)))
	var last := g.pos
	for i in 250:
		g.tick(Vector2.ZERO,.1)
		assert(absf(g.world(last).y-g.world(g.pos).y) < .06)
		last = g.pos
	assert(g.pos == Vector2(45.5,32.5))
	g.pos = Vector2(48.5,29.5)
	g.tick(Vector2.DOWN,3)
	assert(g.world(g.pos).y == 1)
	g.pos = Vector2(55.5,26.5)
	g.tick(Vector2.UP,4)
	assert(g.pos.y >= 26)
	g.pos = Grid.center(Grid.SPAWN)

func check_actor(actor: Node3D) -> void:
	assert(actor.has_method("strike"))
	var bones: Skeleton3D = actor.skeleton
	var rest := bones.get_bone_global_pose(3)
	actor.moving = true
	actor._process(.16)
	assert(not bones.get_bone_global_pose(3).is_equal_approx(rest))
	actor.strike()
	actor._process(.21)
	for i in bones.get_bone_count():
		assert(bones.get_bone_global_pose(i).is_finite())
	actor._process(.7)

func bridge_checks(scene: Plaza) -> void:
	var g := scene.grid
	var mid := Vector2i(48,46)
	g.pos = Grid.center(Vector2i(38,46))
	g.tick(Vector2.RIGHT,10)
	assert(g.level==1 and g.terrain.world(g.pos,1).y==2.5)
	g.tick(Vector2.DOWN,3)
	assert(g.pos.y<48 and g.level==1)
	assert(g.go(mid,0))
	for i in 500:
		g.tick(Vector2.ZERO,.12)
	assert(g.pos==Grid.center(mid) and g.level==0)
	var ray := Vector3(48.5,10,-46.5)
	assert(g.terrain.pick(ray,Vector3.DOWN)==mid and g.terrain.picked_layer==1)
	assert(g.terrain.pick(ray,Vector3.DOWN,true)==mid and g.terrain.picked_layer==0)
	g.pos = Grid.center(Grid.SPAWN)
	var tool := preload("res://map_editor.gd").new()
	tool.rows = JSON.parse_string(FileAccess.get_file_as_string(scene.terrain_path))
	var changes := tool.rows.duplicate(true)
	changes.append({"surface":"water","rect":[48,28,49,29],"height":0})
	assert(tool.apply(scene,changes) and not tool.validate(scene))
	assert(tool.apply(scene,tool.history[0]) and tool.validate(scene))
	tool.output = "user://test-export.json"
	assert(tool.save(scene))
	var exported := Grid.new()
	assert(exported.load_map(tool.output) and exported.walkable(mid,1))
