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

func studio(compare:bool) -> void:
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
	caption(Vector2(0,34),640,"Beta 4    /    原步态" if compare else "旧版    /    通用步态",Color("a5b7d1"),21)
	caption(Vector2(640,34),640,"美术试玩    /    重心与出剑过渡" if compare else "新版    /    专属步态与过渡",Color("f4d39c"),21)
	caption(Vector2(0,622),1280,"拉丝媞雅拉    ·    R99     /     同一模型  ·  同一出手时刻",Color("9eafc8"),15)
	cue=caption(Vector2(0,651),1280,"",Color("f6ead8"),23)
	rect(Vector2(64,703),Vector2(1152,3),Color("374861"))
	timeline=rect(Vector2(64,703),Vector2(0,3),Color("f2c489"))

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var out:=args[0] if args.size()>0 else ""
	# Stage the previous lastiara_motion.gd as reference_steps.gd for
	# side-by-side review. The normal headless comparison needs no copy.
	var compare:="--reference" in args
	if out:
		studio(compare)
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
		if not i and compare:
			actor.locomotion=load("res://reference_steps.gd").new()
			if not actor.locomotion.bind(actor,actor.skeleton):
				push_error("Cannot load the reference locomotion")
				quit(1)
				return
		elif not i:
			actor.locomotion=null
		actors.append(actor)
	var before:=[Vector3.ZERO,Vector3.ZERO]
	var wrist:=[0.,0.]
	var peak:=[Vector3.ZERO,Vector3.ZERO]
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
			var delta_mm:=hand.distance_to(before[i])*1000.
			if frame in range(108,118):
				peak[i].x=maxf(peak[i].x,delta_mm)
			if frame in range(135,149):
				peak[i].y=maxf(peak[i].y,delta_mm)
			if frame in range(171,182):
				peak[i].z=maxf(peak[i].z,delta_mm)
			before[i]=hand
			if (frame>=21 and frame<60) or (frame>=72 and frame<108):
				var q:Quaternion=actor.skeleton.get_bone_pose_rotation(rig.socket.Thigh_L)
				angles[i][int(frame>=72)].append(q.get_euler().x)
		if out:
			timeline.size.x=1152.*(frame+1)/240.
			await RenderingServer.frame_post_draw
			var file:="%04d.png"%frame
			if root.get_texture().get_image().save_png(out.path_join(file))!=OK:
				quit(1)
				return
	var spans:=[]
	for i in 2:
		var walk:Array=angles[i][0]
		var run_angles:Array=angles[i][1]
		spans.append(Vector2(walk.max()-walk.min(),run_angles.max()-run_angles.min()))
		print("R99 %d walk=%.2f run=%.2f first_swing_mm=%.2f hits="%[i,rad_to_deg(walk.max()-walk.min()),rad_to_deg(run_angles.max()-run_angles.min()),wrist[i]],hits[i])
		print("Wrist peak mm per frame (attack, skill, restart) ",peak[i])
	var failed:=false
	if compare:
		failed=peak[1].x>=peak[0].x or peak[1].y>=peak[0].y or peak[1].z>=peak[0].z
	else:
		failed=spans[1].x<=spans[0].x or spans[1].y<=spans[0].y or wrist[1]>=wrist[0]
	var steps=actors[1].locomotion
	if failed or hits[0]!=[117,148] or hits[0]!=hits[1] or steps.amount>0. or steps.sprint>0. or steps.phase not in [0.,.5] or peak[1].x>245. or peak[1].y>162. or peak[1].z>67.:
		push_error("R99 release or blend regression")
		quit(1)
		return
	if not check_cadence(actors[1]):
		push_error("R99 interrupted locomotion or release timing regression")
		quit(1)
		return
	print("STRIDE PASS")
	quit()

func check_cadence(actor) -> bool:
	var steps=actor.locomotion
	for rate in [24,30,60,120]:
		var dt:float=1./rate
		actor.act("run")
		for tick in rate:
			actor._process(dt)
		# One dropped movement snapshot must not restart the gait.
		actor.act("idle")
		actor._process(dt)
		if steps.amount<.99 or steps.sprint<.75:
			return false
		actor.act("run")
		actor._process(dt)
		actor.moving=false
		actor.running=false
		for clip in ["attack","skill"]:
			var windup:=.24 if clip=="attack" else .46
			actor.act(clip,windup,606)
			var hits:=0
			for tick in rate:
				actor._process(dt)
				if actor.motion.release_now:
					hits+=1
					var lag:float=(tick+1)*dt-windup
					if lag<-.0001 or lag>dt+.0001 or not steps.source.is_empty():
						return false
			if hits!=1 or steps.amount!=0. or steps.sprint!=0. or steps.phase not in [0.,.5]:
				return false
		actor.act("walk")
		actor._process(dt)
		if steps.sprint!=0. or steps.amount<=0.:
			return false
	print("R99 cadence PASS 24/30/60/120")
	return true
