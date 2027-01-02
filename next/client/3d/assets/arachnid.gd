extends Node3D
## The legs step in alternating sets of four. The grid moves the actor root.
var skeleton: Skeleton3D
var moving := false
var running := false
var phase := 0.0
var clock := 0.0
var stride := 0.0
var attack := 0.0
var hurt := 0.0
var fall := 0.0
var down := false
var stinger := false
var juvenile := false
var spinners := []
var torso_radius := .31
var hips := []
var shins := []
var tail := []
var claws := []
var chest := 0
var abdomen := 0
var head := 0
var origin: Vector3

func setup(visual: Node3D,key: String) -> bool:
	var rigs := visual.find_children("*","Skeleton3D",true,false)
	if rigs.size()!=1:
		return false
	skeleton = rigs[0]
	stinger = key=="scorpion"
	juvenile = key=="spiderling"
	torso_radius = {"scorpion":.27,"spiderling":.157,"silk_weaver":.24}.get(key,.31)
	for side in ["R","L"]:
		for leg in 4:
			hips.append(skeleton.find_bone("Hip"+side+str(leg)))
			shins.append(skeleton.find_bone("Shin"+side+str(leg)))
		if stinger:
			claws.append(skeleton.find_bone("Claw"+side))
		if key=="silk_weaver":
			spinners.append(skeleton.find_bone("Spinner"+side))
	if stinger:
		for i in 6:
			tail.append(skeleton.find_bone("Tail"+str(i)))
	chest = skeleton.find_bone("Thorax")
	abdomen = skeleton.find_bone("Abdomen")
	head = skeleton.find_bone("Skull")
	if -1 in hips+shins+claws+tail+spinners+[chest,abdomen,head]:
		return false
	origin = skeleton.get_bone_rest(chest).origin
	add_child(visual)
	return true

# Keep the raised sting and the gaps between the legs out of the torso.
func target_span() -> Dictionary:
	var frame:=skeleton.global_transform
	return {
		"rear":frame*skeleton.get_bone_global_pose(abdomen).origin,
		"head":frame*skeleton.get_bone_global_pose(head).origin,
		"radius":torso_radius*frame.basis.x.length()
	}

func act(clip: String) -> void:
	match clip:
		"attack","skill":
			attack = 1.0
		"hurt":
			hurt = 1.0
		"death":
			down = true
			if juvenile or not spinners.is_empty():
				attack = 0.
		"idle","walk","run":
			down = false
			moving = clip!="idle"

func strike() -> void:
	act("attack")

func turn(i: int, rotation: Vector3) -> void:
	skeleton.set_bone_pose_rotation(i,Quaternion.from_euler(rotation))

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	clock += delta
	phase += delta*(19.2 if running else 13.5)
	attack = move_toward(attack,0.0,delta*1.93)
	hurt = move_toward(hurt,0.0,delta*3.5)
	fall = move_toward(fall,1.0 if down else 0.0,delta*2.92)
	stride = move_toward(stride,1.0 if moving and not down else 0.0,delta*8)
	var hit := sin(attack*PI)
	var coil := sin(hurt*PI)
	var wind := sin(attack*2*PI)
	var sway := sin(clock*3.5)
	var rise := .036*hit
	var breath := .013*sway
	var pitch := .154*wind
	var arch := .09*hit
	var reach := hit
	if not juvenile and spinners.is_empty() and not stinger and not down:
		# Brace the rear legs while the front pair lifts, then extend through the bite.
		var time:float=(1.-attack)/1.93
		var brace:=smoothstep(0.,.12,time)*(1.-smoothstep(.12,.241,time))
		reach=smoothstep(.136,.26,time)*(1.-smoothstep(.28,.51,time))
		arch+=.25*brace
		pitch-=.174*brace
		rise+=.044*brace
	if juvenile or not spinners.is_empty():
		# The two attacks share a release tick, but only hatchlings lay a web.
		var t := (1.-attack)/1.93
		var windup := smoothstep(.0,.175,t)*(1.-smoothstep(.205,.307,t))
		var push := smoothstep(.198,.304,t)*(1.-smoothstep(.327,.49,t))
		if juvenile:
			breath=.003*sway
			rise=.082*windup+.008*push
			pitch=-.18*windup+.019*push
			reach=windup
		else:
			breath=.005*sway
			arch=.50*windup-.153*push
			pitch=.037*windup-.036*push
			reach=0.
			for i in spinners.size():
				var side := -1. if i==0 else 1.
				turn(spinners[i],Vector3(.31*windup-.5*push,side*(-.37*windup+.44*push),0.))
	skeleton.set_bone_pose_position(chest,origin+Vector3(0,breath-.16*fall+rise,.135*hit-.067*coil))
	turn(chest,Vector3(pitch+.07*coil,0,.034*sin(phase)*stride+1.22*fall))
	turn(head,Vector3(.28*wind-.14*coil,0,0))
	turn(abdomen,Vector3(.037*sway+arch,0,0))
	for i in hips.size():
		var side := -1 if i<4 else 1
		var theta := phase+float(i%4)*PI+(PI if side>0 else 0.0)
		var lift := maxf(0,sin(theta))*stride+float(get_meta("vault",0.))+.51*float(get_meta("brace",0.))
		var lunge := reach if i%4==0 and not stinger else 0.0
		turn(hips[i],Vector3(-.28*lunge,side*(.258*cos(theta)*stride+.76*fall),side*(.28*lift+.62*lunge-.04*coil)))
		turn(shins[i],Vector3(0,-.14*side*lift,side*(-.25*lift+.43*lunge-1.1*fall)))
	for i in tail.size():
		turn(tail[i],Vector3(.026*sin(clock*3.1-i*.4)+hit*.268,.035*cos(clock*2.4),0))
	for i in claws.size():
		turn(claws[i],Vector3(.267*wind,(-1 if i==0 else 1)*(.28*wind-.137*hit),0))
