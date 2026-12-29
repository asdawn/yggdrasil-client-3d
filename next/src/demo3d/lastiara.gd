extends SceneTree
## Independent preview. Load the exact GLB from the art tree, without the editor import cache.
const MODEL := "res://../../art/3d/lastiara.glb"
var studio := Node3D.new()
var shot := ""
var mode := "study"
var instant := 0.
var low := false
var festival := false
var check := false
var style := "studio"

func _initialize():
	preview.call_deferred()

func light(source: Vector3, tint: String, energy: float):
	var key := DirectionalLight3D.new()
	studio.add_child(key)
	key.look_at(-source, Vector3.UP)
	key.light_color = Color(tint)
	key.light_energy = energy
	key.light_angular_distance = 3.

func player(actor: Node3D) -> AnimationPlayer:
	return actor.find_child("AnimationPlayer", true, false) as AnimationPlayer

func pose(actor: Node3D, x: float, yaw: float, scale: float, height := 0.):
	studio.add_child(actor)
	actor.position = Vector3(x, height, 0.)
	actor.rotation.y = deg_to_rad(yaw)
	actor.scale *= scale
	var anim := player(actor)
	anim.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
	anim.play("Idle")
	anim.advance(instant)
	if shot != "":
		anim.pause()

# GLTFDocument loads embedded PNGs directly at runtime. Give them mipmaps, like editor imports.
func filter_maps(actor: Node3D):
	var seen := {}
	for child in actor.find_children("*","MeshInstance3D",true,false):
		for i in child.mesh.get_surface_count():
			var mat: StandardMaterial3D = child.mesh.surface_get_material(i)
			if mat == null or seen.has(mat):
				continue
			seen[mat] = true
			for channel in [BaseMaterial3D.TEXTURE_ALBEDO,BaseMaterial3D.TEXTURE_METALLIC,BaseMaterial3D.TEXTURE_ROUGHNESS]:
				var tex := mat.get_texture(channel)
				if not tex:
					continue
				var pixels := tex.get_image()
				if pixels and not pixels.has_mipmaps():
					pixels.generate_mipmaps()
					mat.set_texture(channel, ImageTexture.create_from_image(pixels))
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

func backdrop(folio: bool):
	var panel := ColorRect.new()
	var canvas := CanvasLayer.new()
	canvas.layer = -5
	studio.add_child(canvas)
	canvas.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://atelier.gdshader")
	ink.set_shader_parameter("folio",folio)
	panel.material = ink

func preview():
	root.content_scale_size = root.size

	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.trim_prefix("--shot=")
		if arg.begins_with("--view="):
			mode = arg.trim_prefix("--view=")
		if arg.begins_with("--style="):
			style = arg.trim_prefix("--style=")
		if arg.begins_with("--time="):
			instant = arg.trim_prefix("--time=").to_float()
		if arg == "--game-mesh":
			low = true
		if arg == "--festival":
			festival = true
		if arg == "--check":
			check = true
	if style not in ["studio", "meadow", "prism"]:
		push_error("Unknown style: " + style)
		quit(1)
		return
	# The facial targets need the two separate meshes from the portrait rig.
	if mode == "awakening":
		low = false
	var path := MODEL.replace(".glb","_field.glb") if low else MODEL
	if "--couture" in OS.get_cmdline_user_args():
		path = MODEL.replace(".glb","_couture.glb")
	if "--mature" in OS.get_cmdline_user_args():
		path = MODEL.replace(".glb","_mature.glb")
	if "--low-carry" in OS.get_cmdline_user_args():
		path = MODEL.replace(".glb","_carry.glb")
	if festival:
		path = path.replace("lastiara", "lastiara_festival")
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(path).simplify_path(),state)
	if err != OK:
		push_error("GLB could not be loaded (%s)" % err)
		quit(1)
		return
	var actor := doc.generate_scene(state) as Node3D
	if not actor or not player(actor) or not player(actor).has_animation("Idle"):
		push_error("Missing model or animation")
		quit(1)
		return
	if check and mode != "awakening":
		var skeleton := actor.find_child("*Skeleton*", true, false) as Skeleton3D
		var valid := skeleton != null and skeleton.get_bone_count() == 26
		if valid:
			var sword := skeleton.find_bone("Sword")
			valid = sword >= 0 and skeleton.get_bone_parent(sword) == skeleton.find_bone("Hand_R")
			var idle := player(actor).get_animation("Idle")
			valid = valid and is_equal_approx(idle.length, 4.0)
			for track in idle.get_track_count():
				var end := idle.track_get_key_count(track) - 1
				var first = idle.track_get_key_value(track, 0)
				var last = idle.track_get_key_value(track, end)
				valid = valid and first.is_equal_approx(last)
		print("GLB ", path, " / Idle ", player(actor).get_animation("Idle").length, " s / rig ", valid)
		actor.free()
		studio.free()
		quit(0 if valid else 1)
		return
	filter_maps(actor)
	var illustrated := []
	if style != "studio":
		illustrated = load("res://illustration.gd").apply_to(actor,style)
	if mode == "keep":
		var keep = load("res://sanctuary.tscn").instantiate()
		keep.touring = true
		root.add_child(keep)
		keep.heroes[0].hide()
		keep.hud.hide()
		keep.set_process_unhandled_input(false)
		keep.add_child(studio)
		studio.position = keep.heroes[0].position
		pose(actor,0.,9.,1.38)
		for item in actor.find_children("*", "MeshInstance3D", true, false):
			item.layers |= 2
		await capture()
		return
	root.add_child(studio)
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = -5
	if mode != "awakening":
		backdrop(mode == "folio")
	env.background_color = Color("1c2836")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c4ccdf")
	env.ambient_light_energy = .50
	var sky := WorldEnvironment.new()
	sky.environment = env
	studio.add_child(sky)
	if mode == "awakening":
		env.ambient_light_color = Color("a0b5e5")
		env.ambient_light_energy = .26
		light(Vector3(-.87,.86,1.2),"ffe2c2",.54)
		light(Vector3(.68,.26,.68),"b0ccff",.10)
		light(Vector3(.77,.31,-1.1),"93dbff",2.4)
		light(Vector3(-.59,.24,-1.28),"ffbd54",2.9)
	else:
		light(Vector3(-.76,1.,1.35),"ffead5",.58)
		light(Vector3(.93,.26,.76),"dce6ff",.22)
		light(Vector3(.75,.88,-1.05),"ffdfaf",.84)
		light(Vector3(-.76,.35,-1.15),"beddfa",.53)
	var cam := Camera3D.new()
	studio.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.97
	cam.position = Vector3(0,.896,5.)
	cam.far = 20
	match mode:
		"awakening":
			studio.add_child(actor)
			var performance = load("res://awakening.gd").new()
			studio.add_child(performance)
			performance.setup(actor,cam,instant,shot != "",style,illustrated)
			if check:
				var valid: bool = performance.verify()
				print("Awakening / 60 frames / ", valid)
				quit(0 if valid else 1)
				return
		"folio":
			pose(actor.duplicate(),-.85,19.,3.14,-3.79)
			pose(actor,.992,-17.,1.)
		"grip":
			cam.size = .43
			cam.position = Vector3(-.38,.93,5.)
			pose(actor,0.,-10.,1.)
		"stance":
			pose(actor.duplicate(),-.93,-18.,1.)
			pose(actor,.76,84.,1.)
		"hands":
			cam.size = .53
			cam.position.y = .9
			pose(actor,.03,0.,1.)
		"face":
			cam.size = .55
			cam.position.y = 1.535
			pose(actor,0,0,1.)
		"single":
			pose(actor,.04,-12,1.)
		_:
			pose(actor.duplicate(),-1.062,0.,.862,.109)
			pose(actor.duplicate(),.0,88.,.862,.109)
			pose(actor,1.062,180.,.862,.109)
	await capture()

func capture():
	if shot != "":
		for i in 6:
			await RenderingServer.frame_post_draw
		quit(root.get_texture().get_image().save_png(shot))

func _process(_dt):
	return Input.is_action_just_pressed("ui_cancel")
