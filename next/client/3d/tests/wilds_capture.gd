extends SceneTree
## Real field, camera and rigs without creating a character on a live server.
const STOPS:=[
	["farm","grassland",Vector2i(18,37),12.],
	["path","grassland",Vector2i(21,32),19.],
	["grove","elfwood",Vector2i(23,36),14.],
	["moor","shadowmoor",Vector2i(33,35),14.]]
func _initialize() -> void:
	run.call_deferred()

func check_models() -> void:
	var models=preload("res://assets/relief.gd").new()
	var keys:=["wheat","fern","rush","frost","moor","straw","coral","turf","short","poppy","sun","wild","glow","orchid","heather"]
	for key in keys:
		var m:Mesh=models.build(key)
		assert(m.get_surface_count()==1 and m==models.build(key))
		var arrays:=m.surface_get_arrays(0)
		var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
		var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		var rooted:=false
		for i in points.size():
			assert(points[i].is_finite() and points[i].y<1.14 and normals[i].is_finite())
			if points[i].y<.001 and uv[i].x<.001:
				rooted=true
		assert(rooted and m.get_aabb().size.y>.16)
		assert(arrays[Mesh.ARRAY_INDEX].size()<=540)
	print("GROWTH PASS ",keys.size()," cached meshes, fixed roots, <=180 triangles")

func run() -> void:
	check_models()
	var scene=load("res://online.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.shell.set_process(false)
	scene.shell.hide()
	var c=scene.shell.map_view
	var view=scene.view
	view.visible=true
	view.camera.current=true
	view.hud.get_parent().visible=false
	view.climate.preview_hour=12.
	var args:=OS.get_cmdline_user_args()
	for stop in STOPS:
		var q:Vector2i=stop[2]
		c.open_at(stop[1],q)
		if not c.walkable(q.x,q.y):
			q.y=32
			c.open_at(stop[1],q)
		assert(c.walkable(q.x,q.y))
		var cells:PackedByteArray=c.blocked.duplicate()
		scene.transfer(c)
		assert(c.blocked==cells)
		view.camera_distance=stop[3]
		var count:=0
		for layer in scene.field.get_children():
			if layer is MultiMeshInstance3D and layer.material_override is ShaderMaterial and layer.material_override.shader==preload("res://assets/scatter.gdshader"):
				count+=layer.multimesh.instance_count
		assert(count>0)
		for i in 15:
			view.follow_player()
			await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(args[0].path_join(args[1]+"-"+stop[0]+".png"))==OK)
		print(stop[0]," ",q," plants/props ",count," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," prim ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	scene.queue_free()
	await process_frame
	await process_frame
	print("WILDS PASS")
	quit()
