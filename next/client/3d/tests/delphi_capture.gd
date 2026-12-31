extends SceneTree
## Real field, camera and rigs without creating a character on a live server.
const STOPS:=[
	["west",Vector2i(20,42),["桥卫","投手","廊弓"]],
	["mirror",Vector2i(49,42),["镜术士","石卫","双卫"]],
	["forge",Vector2i(75,42),["炉卫","塔心魔像","岩灵"]],
	["bridge",Vector2i(20,27),["桥卫","投手","桥卫"]]]
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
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
	c.open_delphi=true
	c.open_at("tower",Vector2i(20,27))
	var cells:PackedByteArray=c.blocked.duplicate()
	scene.transfer(c)
	assert(c.blocked==cells)
	for index in 3:
		var section:MeshInstance3D=scene.field.get_node("Delphi"+str(index))
		for point in section.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			assert(point.y<=.02 or point.z+section.position.z<=-46.)

	for stop in STOPS:
		var q:Vector2i=stop[1]
		view.grid.pos=Vector2(q)+Vector2(.5,.5)
		view.player.position=Vector3(q.x+.5,0,-q.y-.5)
		view.camera_distance=18.5
		view.follow_player()
		for n in scene.actors.values():
			n.free()
		scene.actors.clear()
		for j in 3:
			var enemy:String=stop[2][j]
			var at:=q+Vector2i((j-1)*3,2 if j==1 else 1)
			var id:="m"+str(100+j)
			assert(c.walkable(at.x,at.y))
			scene.place(id,scene.field_models[enemy],at,0,"",.05,{})
			var node:Node3D=scene.actors[id]
			var kit=preload("res://assets/delphi.gd")
			kit.dress(node,enemy)
			var size:Vector2=node.get_meta("body_size",Vector2.ZERO)
			kit.dress(node,enemy)
			assert(size==node.get_meta("body_size",Vector2.ZERO))
			if enemy=="塔心魔像":
				assert(size.x>2.7)
			node.rotation.y=.55
		for i in 12:
			view.follow_player()
			await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(args[0].path_join(args[1]+"-"+stop[0]+".png"))==OK)
		print(stop[0]," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	scene.queue_free()
	await process_frame
	await process_frame
	print("DELPHI PASS")
	quit()
