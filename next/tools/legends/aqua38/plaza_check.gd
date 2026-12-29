extends SceneTree
## Offline visual check in the client plaza. No account, save or server.
var output := OS.get_cmdline_user_args()[1]
var rows := PackedStringArray()

func _initialize():
	run.call_deferred()

func log_sample(text):
	print(text)
	rows.append(text)

func run():
	root.size = Vector2i(1280,720)
	log_sample(str("GPU ",RenderingServer.get_video_adapter_name(),"  ",RenderingServer.get_current_rendering_method(),"  ",root.size))
	var plaza := preload("res://plaza.gd").new()
	root.add_child(plaza)
	if plaza.simple == null:
		quit(1)
		return
	plaza.set_physics_process(false)
	plaza.set_process_unhandled_input(false)
	plaza.simple.visible = false
	plaza.hud.hide()
	plaza.prompt.hide()
	plaza.player.rotation_degrees.y = 30
	var variants := []
	var names := ["Study38","Aqua","AquaUE","AquaField"]
	for i in names:
		var path: String = OS.get_cmdline_user_args()[0] if i=="Study38" else output.path_join(i+".glb")
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(path,state)!=OK:
			push_error("Could not load "+path)
			quit(1)
			return
		var actor := preload("res://assets/original_actor.gd").new()
		if not actor.setup(doc.generate_scene(state),"mage"):
			push_error("Setup failed "+path)
			quit(1)
			return
		plaza.player.add_child(actor)
		variants.append(actor)
		actor.visible = false
	for variant in [0,1,2,3,3,2,1,0]:
		var sample = variants[variant]
		sample.visible = true
		for j in 20:
			await RenderingServer.frame_post_draw
		var frames := PackedFloat64Array()
		var start := Time.get_ticks_usec()
		var prev := start
		for j in 90:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			frames.append((now-prev)/1000.)
			prev = now
		frames.sort()
		log_sample(str(names[variant],"   fps=%.1f  median=%.2fms  p95=%.2fms"%[90000000./(prev-start),frames[45],frames[85]],"  draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"  primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		if variant>=2:
			var image := root.get_texture().get_image()
			if image==null or image.is_empty() or image.save_png(output.path_join("plaza_"+names[variant]+".png"))!=OK:
				push_error("Failed to capture plaza")
				quit(1)
				return
		sample.visible = false
	var log_file := FileAccess.open(output.path_join("plaza.txt"),FileAccess.WRITE)
	log_file.store_line("\n".join(rows))
	log_file.close()
	quit()
