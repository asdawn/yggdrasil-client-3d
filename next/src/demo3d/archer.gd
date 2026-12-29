extends "res://lastiara.gd"
## Fixed camera, shared light stage and independent portable ranger GLBs.
const LOOKS = ["fantasy", "comic", "gothic"]

func rig_ok(actor: Node3D) -> bool:
	var bones := actor.find_child("*Skeleton*",true,false) as Skeleton3D
	if not bones or bones.get_bone_count() != 27:
		return false
	var parents := {"BowGrip":"Hand_R","ArrowCase":"Chest","Plait":"Head","BraidTip":"Plait"}
	for bone in parents:
		var index := bones.find_bone(bone)
		if index < 0 or bones.get_bone_parent(index) != bones.find_bone(parents[bone]):
			return false
	var loop := player(actor).get_animation("Idle")
	for i in loop.get_track_count():
		var last := loop.track_get_key_count(i)-1
		if not loop.track_get_key_value(i,0).is_equal_approx(loop.track_get_key_value(i,last)):
			return false
	return is_equal_approx(loop.length,4.) and loop.get_track_count() >= 16

func preview():
	root.content_scale_size = root.size
	style = "fantasy"
	mode = "folio"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="): shot = arg.trim_prefix("--shot=")
		if arg.begins_with("--view="): mode = arg.trim_prefix("--view=")
		if arg.begins_with("--style="): style = arg.trim_prefix("--style=")
		if arg.begins_with("--time="): instant = arg.trim_prefix("--time=").to_float()
		if arg == "--game-mesh": low = true
		if arg == "--check": check = true
	if style not in LOOKS or mode not in ["keep","study","folio"]:
		push_error("Unknown style or view")
		quit(1)
		return
	var path := "res://../../art/3d/archer_"+style+("_field" if low else "")+".glb"
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(path).simplify_path(),state) != OK:
		push_error("Unable to read "+path)
		quit(1)
		return
	var actor := doc.generate_scene(state) as Node3D
	if not actor or not player(actor) or not player(actor).has_animation("Idle"):
		push_error("Missing model or animation")
		quit(1)
		return
	if check:
		var valid := rig_ok(actor)
		print(path, " / rig + Idle loop ", valid)
		actor.free()
		studio.free()
		quit(0 if valid else 1)
		return
	filter_maps(actor)
	if style == "comic":
		load("res://illustration.gd").apply_to(actor,"prism")
	if mode == "keep":
		var keep = load("res://sanctuary.tscn").instantiate()
		keep.touring = true
		root.add_child(keep)
		keep.heroes[2].hide()
		keep.hud.hide()
		keep.set_process_unhandled_input(false)
		keep.add_child(studio)
		studio.position = keep.heroes[2].position
		pose(actor,0.,-12.,1.38)
		for item in actor.find_children("*","MeshInstance3D",true,false):
			item.layers |= 2
		await capture()
		return
	root.add_child(studio)
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = -5
	if mode == "folio":
		var layer := CanvasLayer.new()
		layer.layer = -5
		studio.add_child(layer)
		var panel := ColorRect.new()
		layer.add_child(panel)
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://woodland.gdshader")
		mat.set_shader_parameter("look",LOOKS.find(style))
		panel.material = mat
	else:
		backdrop(false)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a7b2ca" if style == "gothic" else "c7d8e1")
	env.ambient_light_energy = .28 if style == "gothic" else .50
	var sky := WorldEnvironment.new()
	sky.environment = env
	studio.add_child(sky)
	if style == "gothic":
		light(Vector3(-.87,.86,1.2),"ffd4ac",.51)
		light(Vector3(.68,.26,.68),"b0ccff",.14)
		light(Vector3(.77,.31,-1.1),"a1d0ff",1.7)
		light(Vector3(-.59,.24,-1.28),"ff9238",3.35)
	else:
		light(Vector3(-.76,1.,1.35),"ffead5",.58)
		light(Vector3(.93,.26,.76),"dce6ff",.22)
		light(Vector3(.75,.88,-1.05),"ffdfaf",.84)
		light(Vector3(-.76,.35,-1.15),"beddfa",.53)
	var cam := Camera3D.new()
	studio.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.99
	cam.position = Vector3(0,.914,6.)
	cam.far = 18.
	if mode == "folio":
		pose(actor.duplicate(),-.81,14.,3.02,-3.62)
		pose(actor,.94,-15.,1.)
	else:
		pose(actor.duplicate(),-1.062,0.,.862,.109)
		pose(actor.duplicate(),.0,88.,.862,.109)
		pose(actor,1.062,180.,.862,.109)
	await capture()
