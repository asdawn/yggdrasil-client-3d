# Run with a rendered Windows staging project at 1536x896.
# Pass a PNG path after --. Each pair shows idle/run above and cast/armour below.
extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var library=load("res://assets/library.gd").new()
	var stage=Node3D.new()
	root.add_child(stage)
	var cam=Camera3D.new()
	stage.add_child(cam)
	cam.environment=Environment.new()
	cam.environment.background_mode=Environment.BG_COLOR
	cam.environment.background_color=Color("111726")
	cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color=Color("d5e1fb")
	cam.environment.ambient_light_energy=.55
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=4.45
	cam.position=Vector3(0,1.25,4.5)
	cam.look_at(Vector3(0,.97,0))
	for setup in [[-36,-31,"ffecd5",1.08],[-29,139,"9adfff",1.48],[-24,59,"dbc4aa",.45]]:
		var lamp=DirectionalLight3D.new()
		stage.add_child(lamp)
		lamp.rotation_degrees=Vector3(setup[0],setup[1],0)
		lamp.light_color=Color(setup[2])
		lamp.light_energy=setup[3]
	for idx in 12:
		var id=[35,38,39][(idx%6)/2]
		var pose=(idx%2)+(2 if idx>=6 else 0)
		var job=2 if id==35 else 4
		var model=library.make(library.player_key(job,2,id))
		stage.add_child(model)
		model.position.x=(idx%6-2.5)*1.22
		model.position.y=.99 if idx<6 else -1.07
		model.rotation.y=[.18,.88,.68,-.21][pose]
		model.set_process(false)
		assert(model.motion.legend_id==id and model.skeleton.get_bone_count()==26)
		assert(model.hand==model.skeleton.find_bone("Hand_L" if id==38 else "Hand_R"))
		model.set_weapon(0)
		assert(not model.main_hand.visible)
		model.set_weapon(1003001 if id==35 else 1004001)
		assert(model.main_hand.visible)
		model.set_offhand((1013001 if id==35 else 1014001) if pose==3 else 0)
		for slot in range(3,8):
			model.dress(slot,2 if pose==3 else 0)
		model.act(["idle","run","skill","idle"][pose],.4 if pose==2 else 0.,207)
		for j in (18 if pose==2 else 28):
			model._process(.01667)
		assert(model.release_point().is_finite())
	print("POSES OK")
	for f in 4:await process_frame
	await RenderingServer.frame_post_draw
	var error:=root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit(0 if error==OK else 1)
