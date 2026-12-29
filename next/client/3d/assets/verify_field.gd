extends SceneTree

const Library = preload("res://assets/library.gd")
const TITLES = ["迷宫之主","伤员","哥布林","大哥布林","半兽人","强兽人","狗头人","魔像","亡灵巫师","骷髅怪","药商","铁匠","蜘蛛","钩尾蝎","幼蛛","织蛛"]
const SCENERY_TITLES = ["铁匠铺","城门","火盆","仓库宝箱","断岩","石柱","蓝晶矿","传送门","担架","废墟石龛"]
var scenery := false
var models := []
var room := Node3D.new()
var bad := false
var names: Dictionary

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	root.add_child(room)
	var library := Library.new()
	var args := OS.get_cmdline_user_args()
	var capture := ""
	for arg in args:
		if arg.begins_with("--out="):
			capture = arg.trim_prefix("--out=")
	scenery = "--places" in args
	if scenery:
		check_scenery(library)
	else:
		names=JSON.parse_string(FileAccess.get_file_as_string("res://assets/bestiary.json"))
		check_actors(library)
		check_caps(library)
		check_sweep(library)
		check_yoke(library)
		check_silk(library)
		check_cleaver(library)
		check_sling(library)
		check_sentries(library)
		check_golem(library)
	if not capture.is_empty():
		await shoot(capture)
	print("FIELD SCENERY " if scenery else "FIELD MODELS ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)

func check_caps(library: Library) -> void:
	var key: String=names["菌王"]
	assert(key!=names["古树"] and key in Library.LARGE_BEASTS)
	var model=library.make(key)
	room.add_child(model)
	model.set_process(false)
	assert(model.is_in_group("field_lords"))
	var sk: Skeleton3D=model.skeleton
	var low:=sk.find_bone("ShelfR")
	var mid:=sk.find_bone("ShelfL")
	var top:=sk.find_bone("Crown")
	var spores:=sk.find_bone("Spores")
	assert(mini(mini(low,mid),mini(top,spores))>=0)
	model.strike()
	model._process(.06)
	assert(sk.get_bone_pose_scale(low).x>1.1 and sk.get_bone_pose_scale(mid).is_equal_approx(Vector3.ONE))
	model._process(.06)
	assert(sk.get_bone_pose_scale(mid).x>1.09 and sk.get_bone_pose_scale(top).is_equal_approx(Vector3.ONE))
	model._process(.18)
	assert(sk.get_bone_pose_scale(top).x>1.15 and sk.get_bone_pose_scale(spores).x>4.)
	for clip in ["hurt","death","idle"]:
		model.act(clip)
		model._process(.05)
		for bone in [low,mid,top]:
			assert(sk.get_bone_pose_scale(bone).is_equal_approx(Vector3.ONE))
		assert(sk.get_bone_pose_scale(spores).x<.02)
	model.free()
	print("CAPS PASS lower, upper, crown, release, interruptions")

func check_sweep(library: Library) -> void:
	var key: String=names["古树"]
	assert(key!=names["树人"] and key in Library.LARGE_BEASTS)
	var model=library.make(key)
	room.add_child(model)
	model.set_process(false)
	var sk: Skeleton3D=model.skeleton
	var crown:=sk.find_bone("Canopy")
	var limb:=sk.find_bone("Sweep")
	assert(mini(crown,limb)>=0)
	model.strike()
	model._process(.15)
	var high:=sk.get_bone_global_pose(crown)*Vector3.UP*1.25
	var tip:=sk.get_bone_global_pose(limb)*Vector3(-1.28,-.87,.68)
	assert(high.x>.35 and tip.x< -1.5 and tip.z<.3)
	model._process(.15)
	var hit:=sk.get_bone_global_pose(limb)*Vector3(-1.28,-.87,.68)
	assert(hit.x>0. and hit.z>1.3 and hit.y>0.1 and hit.y<1.25)
	assert((sk.get_bone_global_pose(crown)*Vector3.UP*1.25).x< -.15)
	model._process(.3)
	assert(sk.get_bone_pose_rotation(limb).angle_to(Quaternion.IDENTITY)<.06)
	model.free()
	print("SWEEP PASS ",tip," -> ",hit," and recovery")

func check_yoke(library: Library) -> void:
	var key: String=names["矿牛"]
	assert(key!=names["岩角牛"] and key in Library.LARGE_BEASTS)
	var model=library.make(key)
	room.add_child(model)
	model.set_process(false)
	var sk: Skeleton3D=model.skeleton
	var head:=sk.find_bone("Skull")
	var yoke:=sk.find_bone("Yoke")
	assert(mini(head,yoke)>=0 and model.target_span().radius>.36)
	var nose:=Vector3(0,-.083,.856)
	model.strike()
	model._process(.16)
	var low:=sk.get_bone_global_pose(head)*nose
	var bar:=sk.get_bone_pose_rotation(yoke)
	model._process(.15)
	var high:=sk.get_bone_global_pose(head)*nose
	assert(low.y>.01 and low.y<.34 and high.y>1.72)
	assert(bar.angle_to(sk.get_bone_pose_rotation(yoke))>.26)
	model.act("hurt")
	model._process(.04)
	assert(sk.get_bone_pose_rotation(yoke).angle_to(Quaternion.IDENTITY)<.04)
	model.free()
	print("YOKE PASS muzzle ",low," -> ",high," and interruption")

func check_silk(library: Library) -> void:
	assert(names["幼蛛"]!=names["织蛛"])
	for species in ["幼蛛","织蛛"]:
		var small: bool=species=="幼蛛"
		var model=library.make(names[species])
		room.add_child(model)
		model.set_process(false)
		assert(model.hips.size()==8 and model.shins.size()==8)
		assert(model.spinners.size()==(0 if small else 2))
		assert(is_equal_approx(model.target_span().radius,.157 if small else .24))
		var sk: Skeleton3D=model.skeleton
		var bone:=sk.find_bone("ShinL0" if small else "SpinnerL")
		var point:=Vector3(.82,.014,.79)*.55 if small else Vector3(.273,.681,-1.272)*.87
		var tip:=sk.get_bone_global_rest(bone).affine_inverse()*point
		model.strike()
		model._process(.175)
		var high:=sk.get_bone_global_pose(bone)*tip
		model._process(.135)
		var low:=sk.get_bone_global_pose(bone)*tip
		assert(high.y>low.y+.4 and low.y>0.)
		model.act("death")
		model._process(.1)
		assert(model.attack==0.)
		model.free()
		print("SILK PASS ",species," ",high," -> ",low)

func check_cleaver(library: Library) -> void:
	var key: String=names["穴卫"]
	assert(key!="guard")
	var model=library.make(key)
	room.add_child(model)
	model.set_process(false)
	var motion=model.motion
	var tool: int=motion.socket.Cleaver
	var bind: Transform3D=motion.rest_world[tool].affine_inverse()
	var edge: Vector3=bind*(Vector3(1.234,1.195-.231-.049,.427)*motion.unit)
	model.strike()
	for frame in 31:
		model._process(1./60. if frame else 0.)
		var blade: Transform3D=model.skeleton.get_bone_global_pose(tool)
		for hand in [motion.socket.Hand_L,motion.socket.Hand_R]:
			var glove: Transform3D=model.skeleton.get_bone_global_pose(hand)
			assert(glove.origin.distance_to(blade*(bind*motion.rest_world[hand].origin))<.001)
		var height: float=(blade*edge).y
		assert(height>0.)
		if frame==9:
			assert(height>2.5)
		if frame==18:
			assert(height<.15 and motion.release_now)
	assert(motion.state=="idle")
	model.free()
	print("CLEAVER PASS two grips, raise, release and recovery")

func check_sling(library: Library) -> void:
	var key: String=names["投石人"]
	assert(key!=names["半兽人"])
	var model=library.make(key)
	room.add_child(model)
	model.set_process(false)
	var m=model.motion
	var sk: Skeleton3D=model.skeleton
	var previous:=0.
	var circle:=0.
	model.strike()
	for frame in 31:
		model._process(1./60. if frame else 0.)
		var pouch:=sk.get_bone_global_pose(m.socket.Shot).origin
		var line:=pouch-sk.get_bone_global_pose(m.socket.Sling).origin
		assert(absf(line.length()-.508*m.unit)<.001)
		if frame<=18:
			var angle:=atan2(line.z,-line.x)
			circle+=angle_difference(previous,angle)
			previous=angle
			if frame==18:
				assert(m.release_now and absf(circle-TAU)<.01)
		if frame==20:
			assert(sk.get_bone_pose_scale(m.socket.Shot).x<.05)
			assert(sk.get_bone_pose_rotation(m.socket.LooseEnd).get_angle()>1.)
	assert(m.state=="idle" and sk.get_bone_pose_scale(m.socket.Shot).is_equal_approx(Vector3.ONE))
	model.free()
	print("SLING PASS full turn, length, open pouch and recovery")

func check_sentries(library: Library) -> void:
	for title in ["冰卫","铜卫"]:
		var key: String=names[title]
		var ice: bool=title=="冰卫"
		assert(key!=names["魔像"] and key in Library.SENTRIES)
		var model=library.make(key)
		room.add_child(model)
		model.set_process(false)
		assert(not model.is_in_group("field_lords"))
		var sk: Skeleton3D=model.skeleton
		var m=model.motion
		var joint: int=m.socket.IcePike if ice else m.socket.WallShield
		var wrist: int=m.socket.Hand_R if ice else m.socket.Hand_L
		var tip:=Vector3(0,.856,0) if ice else Vector3(-.301,.52,.28)
		model._process(0.)
		var rest:=sk.get_bone_global_pose(joint)*tip
		var drawn:=Vector3.ZERO
		model.strike()
		for frame in 31:
			model._process(1./60. if frame else 0.)
			var pose:=sk.get_bone_global_pose(joint)
			assert(pose.origin.is_equal_approx(sk.get_bone_global_pose(wrist).origin))
			if frame==9:
				drawn=pose*tip
				assert(drawn.y<rest.y-.12)
				model.act("hurt")
			if frame==18:
				var point:=pose*tip
				assert(m.release_now and point.z>drawn.z+.25)
				if ice:
					assert(pose.basis.y.z>.95 and absf(point.y-drawn.y)<.1)
				else:
					assert(point.y>drawn.y+.19 and point.z<1.)
		var recovered:=sk.get_bone_global_pose(joint)*tip
		assert(m.state=="idle" and recovered.distance_to(rest)<.04,"%s %s %s -> %s"%[key,m.state,rest,recovered])
		model.free()
	print("SENTRY PASS level spear and rising shield, wrists, release and recovery")

func check_golem(library: Library) -> void:
	var key: String=names["魔像"]
	var model=library.make(key)
	room.add_child(model)
	model.set_process(false)
	assert(model.is_in_group("field_lords") and model.motion.lord==key)
	var wrist: int=model.motion.socket.Hand_R
	var sk: Skeleton3D=model.skeleton
	model.strike()
	for frame in 31:
		model._process(1./60. if frame else 0.)
		var fist:=sk.get_bone_global_pose(wrist)
		if frame==9:
			assert(fist.origin.z<.04 and fist.origin.x<-.6)
		if frame==18:
			assert(model.motion.release_now and absf(fist.origin.x)<.08)
			assert(fist.origin.y>1.1 and fist.origin.y<1.4)
			assert(fist.origin.z>.85 and fist.origin.z<1. and fist.basis.z.z>.95)
	assert(model.motion.state=="idle")
	model.free()
	print("GOLEM PASS draw, forward punch, release and recovery")

func check_scenery(library: Library) -> void:
	for key in Library.SCENERY:
		var model := library.make(key)
		if model == null or not library.scenes.has(Library.SCENERY[key]):
			push_error("Cannot load scenery: "+key)
			bad = true
			if model: model.free()
			continue
		room.add_child(model)
		var meshes := model.find_children("*","MeshInstance3D",true,false)
		if meshes.size()!=1 or not meshes[0].get_aabb().has_volume() or meshes[0].skin!=null:
			push_error("Invalid scenery: "+key)
			bad = true
			continue
		var ix := models.size()
		model.rotation.y = -.43 if ix%2==0 else .32
		var bounds: AABB = meshes[0].global_transform * meshes[0].get_aabb()
		print(key," ",bounds)
		var scale := minf(2.68/bounds.size.x,2.53/(.85*bounds.size.y+.522*bounds.size.z))
		model.scale *= scale
		model.position += Vector3((ix%4-1.5)*2.97,.85,(floorf(ix/4.0)-1)*6.2) - bounds.get_center()*scale
		models.append(model)

func check_actors(library: Library) -> void:
	for key in Library.FIELD:
		var model = library.make(key)
		if model==null:
			push_error("Cannot load: "+key)
			bad = true
			continue
		room.add_child(model)
		var duplicate = library.make(key)
		if duplicate==null or duplicate.skeleton==model.skeleton:
			bad = true
		if duplicate:
			duplicate.free()
		var sk: Skeleton3D = model.skeleton
		var ix := models.size()
		model.position = Vector3((ix%4-1.5)*2.97,0,(floorf(ix/4.0)-1.5)*5.23)
		model.rotation.y = -.36 if ix%2==0 else .32
		models.append(model)
		var meshes := model.find_children("*","MeshInstance3D",true,false)
		if meshes.size()!=1 or meshes[0].skin==null or meshes[0].skin.get_bind_count()!=sk.get_bone_count():
			push_error("Invalid skin: "+key)
			bad = true
		print(key,": ",sk.get_bone_count()," bones ",meshes[0].get_aabb())
		model.set_process(false)
		var before := sk.get_bone_global_pose(3)
		model.moving = true
		model._process(.142)
		if sk.get_bone_global_pose(3).is_equal_approx(before):
			push_error("Static joints: "+key)
			bad = true
		for clip in ["attack","hurt","death","idle"]:
			model.act(clip)
			model._process(.19)
			for i in sk.get_bone_count():
				if not sk.get_bone_global_pose(i).is_finite():
					bad = true
		model._process(.45)

func shoot(capture: String) -> void:
	root.content_scale_size = Vector2i(1600,1260 if scenery else 1680)
	root.size = root.content_scale_size
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 9.96 if scenery else 13.28
	room.add_child(camera)
	camera.position = Vector3(0,7.33,11)
	camera.look_at(Vector3(0,.61,0))
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("111e2b")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("e2eeff")
	camera.environment.ambient_light_energy = .57
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46,-38,0)
	sun.light_color = Color("fffffc")
	sun.light_energy = .92
	room.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-34,124,0)
	rim.light_color = Color("a1dfff")
	rim.light_energy = 1.4
	room.add_child(rim)
	var font := SystemFont.new()
	font.font_names = ["Microsoft YaHei","Noto Sans CJK SC"]
	for i in models.size():
		var label := Label.new()
		label.text = SCENERY_TITLES[i] if scenery else TITLES[i]
		label.add_theme_font_override("font",font)
		label.add_theme_font_size_override("font_size",22)
		label.add_theme_color_override("font_color",Color("ffdda2"))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size.x = 330
		label.position = Vector2((i%4-1.5)*375+635,floorf(i/4.0)*408+363 if scenery else floorf(i/4.0)*397+365)
		root.add_child(label)
	await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(capture)!=OK:
		bad = true
