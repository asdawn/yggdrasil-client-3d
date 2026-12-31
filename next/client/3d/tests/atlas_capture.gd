extends SceneTree

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	root.add_child(preload("res://world_map.gd").new())
	await process_frame
	await RenderingServer.frame_post_draw
	var err:=root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit(err)
