extends SceneTree
## Deterministic A/B test. Pass an empty output directory after -- to render 30 fps.
const Library := preload("res://assets/library.gd")
const CUES := {0:"待机",12:"起步与行走",60:"由走转跑",108:"急停出剑",135:"技能与收势",171:"重新起步",213:"停步"}
var cue:Label
var timeline:ColorRect

func _initialize() -> void:
	call_deferred("run")

func caption(pos:Vector2,width:int,words:String,ink:Color,px:int) -> Label:
	var label:=Label.new()
	label.position=pos
	label.size=Vector2(width,38)
	label.text=words
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",ink)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(label)
	return label

func rect(pos:Vector2,extent:Vector2,ink:Color) -> ColorRect:
	var r:=ColorRect.new()
	r.position=pos
	r.size=extent
	r.color=ink
	root.add_child(r)
	return r

func studio() -> void:
	var world:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("141e2c")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("dde5ff")
	env.ambient_light_energy=.49
	world.environment=env
	root.add_child(world)
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=2.76
	camera.position=Vector3(0,1.64,6)
	root.add_child(camera)
	camera.look_at(Vector3(0,.86,0))
	for i in 2:
		var key:=DirectionalLight3D.new()
		key.rotation_degrees=Vector3(-38,32,0) if i==0 else Vector3(-23,-154,0)
		key.light_color=Color("ffe5c9") if i==0 else Color("93d9ff")
		key.light_energy=.9 if i==0 else 1.28
		key.shadow_enabled=i==0
		root.add_child(key)
		var disk:=MeshInstance3D.new()
		var shape:=CylinderMesh.new()
		shape.top_radius=.86
		shape.bottom_radius=.84
		shape.height=.038
		disk.mesh=shape
		disk.position=Vector3((i-.5)*2.38,-.019,0)
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color("293a50")
		disk.material_override=mat
		root.add_child(disk)
	rect(Vector2(640,87),Vector2(1,520),Color("324258"))
	caption(Vector2(0,34),640,"旧版    /    通用步态",Color("a5b7d1"),21)
	caption(Vector2(640,34),640,"新版    /    专属步态与过渡",Color("f4d39c"),21)
	caption(Vector2(0,622),1280,"拉丝媞雅拉    ·    R99     /     同一模型  ·  同一出手时刻",Color("9eafc8"),15)
	cue=caption(Vector2(0,651),1280,"",Color("f6ead8"),23)
	rect(Vector2(64,703),Vector2(1152,3),Color("374861"))
	timeline=rect(Vector2(64,703),Vector2(0,3),Color("f2c489"))

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var out:=args[0] if args.size()>0 else ""
	if out:
		studio()
	var library:=Library.new()
	var actors:=[]
	for i in 2:
		var actor=library.make(library.player_key(90,2))
		if not actor or not actor.locomotion:
			push_error("Missing native R99 gait")
			quit(1)
			return
		root.add_child(actor)
		actor.set_process(false)
		actor.set_weapon(1001001)
		actor.position.x=(i-.5)*2.38
		actor.rotation.y=.96
		if not i:
			actor.locomotion=null
		actors.append(actor)
	var before:=[Vector3.ZERO,Vector3.ZERO]
	var wrist:=[0.,0.]
	var angles:=[[[],[]],[[],[]]]
	var hits:=[[],[]]
	for frame in 240:
		if out and CUES.has(frame):
			cue.text=CUES[frame]
		for i in 2:
			var actor=actors[i]
			match frame:
				0,213: actor.act("idle")
				12,171: actor.act("walk")
				60: actor.act("run")
				108,135:
					actor.moving=false
					actor.running=false
					if frame==108:
						actor.act("attack",.32,0)
					else:
						actor.act("skill",.46,606)
			actor._process(1./30.)
			var rig=actor.motion
			if rig.release_now:
				hits[i].append(frame)
			var hand:Vector3=rig.globals[actor.hand].origin
			if frame==108:
				wrist[i]=hand.distance_to(before[i])*1000.
			before[i]=hand
			if (frame>=21 and frame<60) or (frame>=72 and frame<108):
				var q:Quaternion=actor.skeleton.get_bone_pose_rotation(rig.socket.Thigh_L)
				angles[i][int(frame>=72)].append(q.get_euler().x)
		if out:
			timeline.size.x=1152.*(frame+1)/240.
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_png(out.path_join("%04d.png"%frame))!=OK:
				quit(1)
				return
	var spans:=[]
	for i in 2:
		var walk:Array=angles[i][0]
		var run_angles:Array=angles[i][1]
		spans.append(Vector2(walk.max()-walk.min(),run_angles.max()-run_angles.min()))
		print("R99 %d walk=%.2f run=%.2f first_swing_mm=%.2f hits="%[i,rad_to_deg(walk.max()-walk.min()),rad_to_deg(run_angles.max()-run_angles.min()),wrist[i]],hits[i])
	if spans[1].x<=spans[0].x or spans[1].y<=spans[0].y or hits[0]!=[117,148] or hits[0]!=hits[1] or wrist[1]>=wrist[0] or actors[1].locomotion.amount>0.:
		push_error("R99 release or blend regression")
		quit(1)
		return
	quit()
