extends SceneTree
## Real field, camera and rigs without creating a character on a live server.
const STOPS:=[
	["farm","grassland",Vector2i(18,37),12.],
	["path","grassland",Vector2i(21,32),19.],
	["grove","elfwood",Vector2i(23,36),14.],
	["moor","shadowmoor",Vector2i(33,35),14.]]
const WEATHER:=[
	["day","elfwood",Vector2i(23,36),18.,12.,-1],
	["sunset","elfwood",Vector2i(23,36),18.,17.,-1],
	["night","elfwood",Vector2i(23,36),18.,23.,-1],
	["rain","shadowmoor",Vector2i(33,35),16.,15.,0],
	["mist","grassland",Vector2i(21,32),19.,7.5,5],
	["snow","frostvalley",Vector2i(22,32),18.,10.,1],
	["clear","elfwood",Vector2i(23,36),18.,12.,7]]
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
	var sky:="sky" in args
	var route:Array=WEATHER if sky else STOPS
	if "rails" in args:
		route=[]
		for key in ["grassland","elfwood","greenmarch","shadowmoor","frostvalley","cave","sands","wasteland","tower"]:
			route.append([key,key,Vector2i(20,32),12.])
	for stop in route:
		if sky:
			view.climate.preview_hour=stop[4]
			view.climate.override_weather=stop[5]
		var q:Vector2i=stop[2]
		c.open_at(stop[1],q)
		if not c.walkable(q.x,q.y):
			q.y=32
			c.open_at(stop[1],q)
		assert(c.walkable(q.x,q.y))
		var cells:PackedByteArray=c.blocked.duplicate()
		scene.transfer(c)
		assert(c.blocked==cells)
		if "rails" in args:
			var nearest:=INF
			var hit:=Vector2.ZERO
			for edge:Vector4i in scene.barriers.edges:
				var mid:=Vector2(edge.x+edge.z+1,edge.y+edge.w+1)*.5
				var dist:=mid.distance_to(Vector2(22,32))
				if dist<nearest:
					hit=mid
					nearest=dist
			if is_finite(nearest):
				view.grid.pos=hit-Vector2(1.45,0.)
				view.player.position=scene.field_ground.world(view.grid.pos)
		view.camera_distance=stop[3]
		if sky:
			var sky_rig=view.climate
			var beams:bool=sky_rig.layers.has(7) and bool(sky_rig.layers[7].visible)
			assert(beams==(stop[0] in ["day","sunset","clear"]))
			assert(sky_rig.layers[5].visible==(stop[0]!="clear"))
			assert(sky_rig.wet==(1. if stop[0]=="rain" else 0.))
			if stop[0]=="day":
				sky_rig.reduce(true)
				for layer in sky_rig.layers.values():
					assert(not layer.visible)
				sky_rig.reduce(false)
				var far_corner:=Vector3(573,0,-125)
				sky_rig.follow(far_corner)
				for layer in sky_rig.layers.values():
					if layer.visible:
						assert(layer.custom_aabb.has_point(far_corner+Vector3(21,8,-21)))
				sky_rig.follow(view.player.position)
				assert(sky_rig.layers[7].visible and sky_rig.layers[7].custom_aabb.has_point(view.player.position))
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
