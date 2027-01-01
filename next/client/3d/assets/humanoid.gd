extends RefCounted
## World-axis deltas on a semantic humanoid rig. Each mesh keeps its own
## bind offsets. Root motion belongs exclusively to the grid/server.
const BIP = {
	"Bip01":"Root", "Bip01 Pelvis":"Hips", "Bip01 Spine":"Spine", "Bip01 Spine1":"Chest",
	"Bip01 Neck":"Neck", "Bip01 Head":"Head", "Bip01 Ponytail1":"Hair", "Bip01 Ponytail11":"Ends",
	"Bone02":"Train", "Bone03":"Hem", "Bone06":"Cape_R", "Bone07":"Cape_L"
}
const LIMBS = {"UpperArm":"Arm", "Forearm":"Elbow", "Hand":"Hand", "Thigh":"Thigh", "Calf":"Knee", "Foot":"Foot"}
const CLIPS = ["idle","walk","run","attack","skill","hurt","death"]
var role := ""
var starter := ""
var legend_id:=0
var stance
var lord := ""
var gripping := false
var fitted_sword := false
var supporting := false
var state := "idle"
var moving := false
var running := false
var clock := 0.0
var stride := 0.0
var gait := 0.0
var elapsed := 0.0
var duration := 0.0
var pending_release := false
var release_now := false
var skill_id := 0
var channels := PackedStringArray()
var rest := []
var parents := PackedInt32Array()
var globals: Array[Transform3D] = []
var unit := 1.0
var idle_source
var idle_map := {}
var base_y := 0.0
var start_y := 0.0
var socket := {}
var draw := 0.0
var rest_world: Array[Transform3D] = []
var bow_side := 1.0
var bend := {}
var goals := {}
var haft := Transform3D.IDENTITY
var cleaver := false
var slinger := false
var sentry_side := 0.
var sentry_reach := Vector3.ZERO
var knuckles := Vector3.ZERO
var sling_lift := 0.
var sling_throw := 0.
var haft_bone := -1
# Local axes authored in tools/archer/generate.py.
const DOWN = Vector3(.089,-1,.024)
# The resting bow is a child of the right palm. Rotate the palm, so fingers
# wrap the leather grip throughout the draw instead of turning the bow alone.
const NOCK_HEIGHT := .058
const BRACE_HEIGHT := .101
const REST_SIDE := .021
const PULL := .399
const LOOSE := .62

static func pulling_hand() -> Basis:
	return Basis(Vector3.UP,-.16)*Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP)

# A steeper string rolls back into the curl as the two limbs bend.
static func pinch(tension: float) -> Vector3:
	return Vector3(.012,-.105+.004*tension,.034)

static func nock_offset(tension: float) -> Vector3:
	return Vector3(-NOCK_HEIGHT,-BRACE_HEIGHT-PULL*tension,REST_SIDE*tension)

static func arrow_rest() -> Vector3:
	return Vector3(-NOCK_HEIGHT,0.,REST_SIDE)

static func bow_axes() -> Basis:
	var down := DOWN.normalized()
	var out := down.cross(Vector3.BACK).normalized()
	return Basis(down,out, out.cross(down))

static func semantic(joint: String) -> String:
	if BIP.has(joint):
		return BIP[joint]
	if joint.begins_with("Bip01 L ") or joint.begins_with("Bip01 R "):
		var limb := joint.substr(8)
		if LIMBS.has(limb):
			return LIMBS[limb]+"_"+joint.substr(6,1)
	if joint.ends_with(".L") or joint.ends_with(".R"):
		var raw := joint.get_slice(".",0)
		return str({"UpperArm":"Arm","Forearm":"Elbow","Shin":"Knee"}.get(raw,raw))+"_"+joint.right(1)
	return joint

func bind(sk: Skeleton3D, names: Array, job: String, size: float, donor = null) -> bool:
	role = job
	unit = size
	idle_source = donor
	for i in sk.get_bone_count():
		var name_: String = names[i] if i<names.size() else sk.get_bone_name(i)
		var key := semantic(name_)
		channels.append(key)
		parents.append(sk.get_bone_parent(i))
		rest.append(sk.get_bone_rest(i))
		rest_world.append(sk.get_bone_global_rest(i))
		globals.append(Transform3D.IDENTITY)
		socket[key] = i
		if idle_source and key in ["Head","Chest","Spine","Arm_L","Arm_R","Hair","Ends"]:
			var j: int = idle_source.names.find(name_)
			if j>=0 and not idle_source.tracks[j].is_empty():
				idle_map[i] = j
	bow_side = -1.0 if socket.has("BowGrip") else 1.0
	for key in ["Arm_L","Elbow_L","Arm_R","Elbow_R","Root","Hips","Spine","Chest","Head","Hand_L","Hand_R","Knee_L","Knee_R","Foot_L","Foot_R"]:
		if not socket.has(key):
			return false
	if not starter.is_empty() and not legend_id:
		stance=preload("res://assets/stance.gd").new(starter,self)
	cleaver=socket.has("Cleaver")
	slinger=socket.has("Sling")
	sentry_side=-1. if socket.has("IcePike") else (1. if socket.has("WallShield") else 0.)
	if cleaver or lord=="horn_warden":
		haft_bone=socket.Cleaver if cleaver else socket.Haft
	if not lord.is_empty() or cleaver or slinger:
		unit=rest[socket.Hips].origin.y/.973
	return true

func play(clip: String, seconds := 0.0, skill := 0) -> void:
	if clip not in CLIPS or (state=="death" and clip!="idle"):
		return
	if clip=="hurt" and state in ["attack","skill"] and pending_release:
		return
	state = clip
	elapsed = 0.0
	skill_id = skill
	pending_release = clip in ["attack","skill"]
	release_now = false
	duration = {"attack":.65,"skill":.88,"hurt":.29,"death":.86}.get(clip,0.0)
	if (cleaver or slinger or sentry_side!=0. or lord=="golem") and clip=="attack":
		# Field attacks start six server ticks before impact.
		duration=.30/LOOSE
	if seconds>0 and pending_release:
		# Release at the end of the server windup, then recover.
		duration = seconds/LOOSE
	if clip in ["idle","walk","run"]:
		moving = clip!="idle"
		running = clip=="run"

func advance(delta: float) -> void:
	release_now = false
	clock += delta
	elapsed += delta
	if pending_release and elapsed>=duration*LOOSE:
		pending_release = false
		release_now = true
	if state!="death" and elapsed>=duration:
		state = ("run" if running else "walk") if moving else "idle"
		duration = 0.0
	var walking := state=="walk" or state=="run"
	gait = move_toward(gait,1.0 if walking else 0.0,delta*8.5)
	stride += delta*(13.8 if running else 9.6)
	var p := progress()
	draw = 0.0
	if state in ["attack","skill"]:
		draw = smoothstep(.30,.59,p)*(1.-smoothstep(LOOSE,.70,p))

func progress() -> float:
	return clampf(elapsed/duration,0,1) if duration>0 else 0.0

# Analytic two-link solve. Mirror both the aim and the elbow poles when the
# grip is attached to the right wrist. The bind lengths remain unchanged.
func reach(side: float, shoulder: Vector3) -> void:
	var suffix := "_R" if side<0 else "_L"
	var holding := side==bow_side
	var a: float = rest[socket["Elbow"+suffix]].origin.length()
	var b: float = rest[socket["Hand"+suffix]].origin.length()
	var goal := Vector3(-.025*bow_side,shoulder.y/unit+.014,.84 if holding else .13)*unit
	if lord=="golem":
		goal=shoulder+globals[socket.Root].basis*knuckles
	elif sentry_side!=0.:
		goal=shoulder+globals[socket.Root].basis*sentry_reach*unit
	elif slinger:
		var guard:=Vector3(-.255,-.463,.159)
		var lift:=Vector3(-.326,.432,-.026)
		var toss:=Vector3(-.235,.108,.473)
		var arm:=guard.slerp(lift,sling_lift).slerp(toss,sling_throw)
		goal=shoulder+globals[socket.Root].basis*arm*unit
	elif haft_bone>=0:
		var offset: Vector3=rest_world[socket["Hand"+suffix]].origin-rest_world[haft_bone].origin
		goal=haft*offset
	elif lord=="chaos_lord":
		var wide:=globals[socket.Chest]*(Vector3(side*.819,.035,.253)*unit)
		var thrust:=Vector3(.211,-.173,.459) if side<0. else Vector3(.147,-.352,.243)
		goal=wide.lerp(shoulder+thrust*unit,smoothstep(.43,.62,progress()))
	elif bow_side<0:
		var p:=progress()
		var tension:=smoothstep(.30,.59,p)
		if holding:
			# Begin with a bent elbow. The bow hand presses forward as the
			# draw hand comes back, keeping both targets inside arm reach.
			goal=Vector3(-.041,shoulder.y+.082,lerpf(.46,.706,tension))
		else:
			# The bow arm precedes the drawing arm in the ranger skeleton.
			# Keep the fingers at the cheek for a short follow-through.
			var grip: Transform3D=globals[socket.Hand_R]*rest[socket.BowGrip]
			var pin:=grip.origin+grip.basis*bow_axes()*nock_offset(tension)
			goal=pin-pulling_hand()*pinch(tension)-Vector3.BACK*.038*smoothstep(LOOSE,.73,p)
	var line := shoulder.direction_to(goal)
	var reach_len := clampf(shoulder.distance_to(goal),absf(a-b)+.001*unit,(a+b)*.985)
	var projected := (a*a-b*b+reach_len*reach_len)/(2.0*reach_len)
	var pole := Vector3(side,-.54 if holding else .24,-.5)
	if sentry_side!=0. or lord=="golem":
		pole=globals[socket.Root].basis*Vector3(.76*side,-.72,-.66)
	var normal := (pole-line*pole.dot(line)).normalized()
	bend[suffix] = shoulder+projected*line+normal*sqrt(maxf(0,a*a-projected*projected))
	goals[suffix] = shoulder+reach_len*line

func aim_joint(key: String, i: int, base: Transform3D, weight: float) -> Basis:
	var suffix := key.right(2)
	var target: Basis = base.basis
	if key.begins_with("Arm_") or key.begins_with("Elbow_"):
		var upper := key.begins_with("Arm_")
		if upper:
			reach(-1.0 if suffix=="_R" else 1.0,base.origin)
		var end: Vector3 = bend[suffix] if upper else goals[suffix]
		var next: int = socket[("Elbow" if upper else "Hand")+suffix]
		var axis: Vector3 = base.basis*rest[next].origin
		target = Basis(Quaternion(axis.normalized(),base.origin.direction_to(end)))*base.basis
	elif slinger or lord in ["chaos_lord","golem"]:
		target=Basis.IDENTITY
	elif haft_bone>=0:
		target=haft.basis
	elif key=="Hand_R" and bow_side<0:
		target = Basis(Vector3.DOWN,Vector3.BACK,Vector3.RIGHT)*bow_axes().transposed()
	elif key=="Hand_L":
		target = pulling_hand() if bow_side<0 else rest_world[i].basis
	else:
		return base.basis
	return base.basis.orthonormalized().slerp(target.orthonormalized(),weight)

# The hands follow the same rigid haft throughout the windup and impact.
# Space its two grip points from the bind pose, without lengthening either arm.
func lift_axe(chest: Transform3D,raise: float,slash: float,step: float) -> Transform3D:
	var tool: Transform3D=rest[socket.Haft]
	tool.origin+=Vector3(0,.677*raise-.845*slash+.034*step,.02*raise-.022*slash)*unit
	tool.basis=Basis(Vector3.UP,.13-.31*raise+1.69*slash)*Basis(Vector3.BACK,-.31-.92*raise+1.63*slash)
	return chest*tool

# Start high at the left shoulder, lift off the rim and drive the broad
# end down. The left palm stays on the blunt back, clear of the edge.
func tilt_cleaver(chest: Transform3D,raise: float,slash: float,step: float) -> Transform3D:
	var tool: Transform3D=rest[socket.Cleaver]
	var turn:=smoothstep(.0,.58,slash)
	var cut:=smoothstep(.11,1.,slash)
	var lift:=raise*(1.-cut)
	tool.origin+=Vector3(.057*raise+.113*turn,.422*lift-.117*cut+.026*step,.037*raise-.072*cut)*unit
	tool.basis=Basis(Vector3.UP,lerpf(.49-.88*raise,-2.10,turn))*Basis(Vector3.BACK,lerpf(.79+.42*raise,-.61,cut))
	return chest*tool

# Each chain binds nine alternating oval links between a chest stud and a fist.
# Let the free span sag in gravity, keeping the two attachments on their sockets.
func chain_link(key: String,hand: Transform3D,side: float) -> Transform3D:
	var origin:=Vector3(.154*side,.043,.247)*unit
	var grip:=Vector3(0,.06,.102)*unit
	var bind:=rest_world[socket["Hand"+key.right(2)]].origin+grip-rest_world[socket.Chest].origin-origin
	var start:=globals[socket.Chest]*origin
	var line:=hand*grip-start
	var t:=(float(key.substr(4,1).to_int())+.5)/9.
	var sag:=sqrt(maxf(0.,.65*.65*unit*unit-line.length_squared()))*.44
	var down:=(Vector3.DOWN+globals[socket.Chest].basis.z*.6).slide(line.normalized()).normalized()
	var pivot:=start+line*t+down*(4.*sag*t*(1.-t))
	var tangent:=line+down*(4.*sag*(1.-2.*t))
	var tilt:=Basis(Quaternion(bind.normalized(),tangent.normalized()))
	return hand.affine_inverse()*Transform3D(tilt,pivot)

func pose(sk: Skeleton3D,vault:=0.,brace:=0.) -> void:
	var phase := progress()
	var fall := smoothstep(.06,.98,phase) if state=="death" else 0.0
	var flinch := sin(PI*phase) if state=="hurt" else 0.0
	var swing := state in ["attack","skill"]
	var power := 1.0 if state=="attack" else 1.28
	var raise := smoothstep(.02,.46,phase)*(1.0-smoothstep(.64,1,phase)) if swing else 0.0
	if role=="archer" and bow_side<0 and swing:
		raise=smoothstep(.01,.30,phase)*(1.-smoothstep(.70,.99,phase))
	var slash := smoothstep(.32,.62,phase)*(1-smoothstep(.66,1,phase)) if swing else 0.0
	if slinger:
		sling_lift=smoothstep(.0,.22,phase)*(1.-smoothstep(.66,1.,phase)) if swing else 0.
		sling_throw=smoothstep(.51,.64,phase)*(1.-smoothstep(.70,.97,phase)) if swing else 0.
		raise=sling_lift
		slash=sling_throw
	if cleaver and swing:
		raise=smoothstep(.0,.34,phase)*(1.-smoothstep(.68,1.,phase))
		# Ease the turn and cut separately in tilt_cleaver.
		slash=clampf((phase-.30)/.32,0.,1.)*(1.-clampf((phase-.68)/.32,0.,1.))
	var cycle: float=clock*stance.tempo if stance else clock
	var breath := sin(cycle*2.62)*(1-gait)*(1-fall)
	var step := sin(stride)*gait
	var speed := 1.42 if running else 1.0
	if lord=="golem" and swing:
		# Let the shoulder lead while the knuckles lag behind, then drive
		# one fist straight through the target line at the end of windup.
		raise=smoothstep(.0,.30,phase)*(1.-smoothstep(.71,1.,phase))
		slash=smoothstep(.35,LOOSE,phase)*(1.-smoothstep(.69,.97,phase))
		knuckles=Vector3(-.264,-.327,.165).lerp(Vector3(.326,-.303,.499),slash)
	if sentry_side!=0.:
		# Draw the spear back at waist height, or crouch behind the shield.
		# Release each from a bent elbow, keeping its leading edge in front.
		raise=smoothstep(0.,.30,phase)*(1.-smoothstep(.68,1.,phase)) if swing else 0.
		slash=smoothstep(.34,LOOSE,phase)*(1.-smoothstep(.65,1.,phase)) if swing else 0.
		if sentry_side<0.:
			sentry_reach=Vector3(-.166,-.458,.316+.065*step).lerp(Vector3(-.215,-.371,.072),raise)
			sentry_reach=sentry_reach.lerp(Vector3(.046,-.34,.388),slash)
		else:
			sentry_reach=Vector3(-.075,-.367,.385-.052*step).lerp(Vector3(-.225,-.508,.409),raise)
			sentry_reach=sentry_reach.lerp(Vector3(-.137,-.288,.348),slash)
	# The fitted sword is steeper than the legacy prop. Roll the forearm
	# into the cut before the slash reaches the server's release phase.
	var blade_turn := smoothstep(.20,LOOSE,phase)*(1.-smoothstep(.66,1.,phase)) if fitted_sword and swing else 0.
	var stride_scale := .29 if role=="lastiara" or lord=="ice_queen" else 1.0
	var apron:=socket.has("Apron_L")
	var robe:=socket.has("Overskirt")
	if apron or socket.has("Tabard"):
		# Fade the walk cycle into the tuck. Adding a full stride to the
		# leading knee at the apex would lift it above the belt.
		stride_scale=(.74 if robe else 1.)*(1.-vault)*(1.-.67*brace)
	if legend_id==39:
		stride_scale*=.57
	var stride_angle:=.48*step*speed*stride_scale
	var bend_angle:=.19*gait*stride_scale+.16*flinch+.68*vault+.24*brace
	var lead:=stride_angle-.25*vault
	var planted := (1.-gait)*(1.-vault)*(1.-brace) if fitted_sword else 0.
	var crouch := .16*flinch
	if planted>0. and swing:
		var windup := smoothstep(.02,.31,phase)*(1.-smoothstep(.34,.66,phase))
		crouch = (.21 if state=="attack" else .26)*windup+.086*slash
	# The feet stay put while attacking. Only the upper body changes from
	# its resting guard to the shared attack, aim and release pose.
	var guard: float=(1.-gait)*(1.-vault)*(1.-brace)*(1.-fall) if stance else 0.
	var relaxed:=guard*(1.-raise)*(1.-flinch)
	var carrying:=supporting and role=="mage" and socket.has("HandRelic")
	var shift:=sin(cycle*1.31)*relaxed
	for i in rest.size():
		var key := channels[i]
		var side := -1.0 if key.ends_with("_R") else 1.0
		var t: Transform3D = rest[i]
		var parent := Transform3D.IDENTITY if parents[i]<0 else globals[parents[i]]
		var turn := Vector3.ZERO
		if idle_map.has(i) and state=="idle":
			var j: int = idle_map[i]
			var n: int = idle_source.frames[0]
			var pos := fmod(clock*4.2,float(n))
			var k := int(pos)
			var first: Transform3D = idle_source.sample(j,0,0)
			var raw: Transform3D = idle_source.sample(j,0,k).interpolate_with(idle_source.sample(j,0,(k+1)%n),pos-k)
			var diff := first.basis.transposed()*raw.basis
			t.basis = t.basis*Basis.IDENTITY.slerp(diff,.44*(1-gait))
		match key:
			"Root":
				t.origin.y += unit*((.008*breath-.058*flinch)*(1.-guard)-.038*step*step)
				# Rotate about hip height and lower it to the floor. No grid translation.
				turn.x = -1.52*fall
				if fall>0:
					var pelvis: Vector3 = rest[socket.Hips].origin
					t.origin.y += unit*(-.87*fall)+pelvis.y*(1.0-cos(turn.x))
					t.origin.z -= pelvis.y*sin(turn.x)
			"Hips":
				turn.y = step*.105
				turn.z = step*.036
			"Spine":
				turn.x = .11*gait*speed-.35*flinch+.014*breath
				turn.y = -.15*step
			"Chest":
				turn.z = -.14*flinch
				turn.y = (.31*raise-.66*slash) if role!="archer" else -bow_side*1.05*raise
				turn.x = -.025*breath+.09*slash
			"Head":
				turn.y = .055*sin(cycle*1.31)*(1-gait)+(bow_side*1.02*raise if role=="archer" else -.18*raise)
				turn.x = .18*flinch+.18*fall
			"Apron_L","Apron_R":
				var rise:=maxf(0.,bend_angle-lead*side)
				var other:=maxf(0.,bend_angle+lead*side)
				turn.x=-.86*maxf(rise,other*.56)
			"Overskirt":
				turn.x=.58*maxf(0.,absf(lead)-bend_angle)+.13*gait+.12*vault
			"Tabard":
				# The apron lifts clear of whichever thigh is advancing.
				turn.x=-.36*(sqrt(step*step+.01)-.1)*speed*stride_scale-.47*vault-.08*brace
			"Thigh_L","Thigh_R":
				turn.x = lead*side-bend_angle
				turn.z = side*(.045+.075*fall+.055*raise)
			"Knee_L","Knee_R":
				turn.x = maxf(0,side*cos(stride))*.81*gait*speed*stride_scale+.24*flinch+.16*fall
			"Foot_L","Foot_R":
				turn.x = -.22*side*step-.27*maxf(0,side*cos(stride))*gait
			"Arm_L","Arm_R":
				turn.z = side*(.09+.65*fall+.12*flinch)
				turn.x = -.11-.35*step*side*speed-.37*flinch
				if role=="archer":
					turn.x -= .75*raise
				elif role=="mage":
					turn.x -= (1.52 if side<0 else 1.05)*raise*power-.49*slash
					turn.z += side*.34*raise
				elif side<0:
					turn.x -= 1.95*raise*power-1.24*slash
					turn.z -= .72*raise-.86*slash
				else:
					turn.x -= .56*raise
			"Elbow_L","Elbow_R":
				turn.x = -.22-.28*gait-.15*absf(step)
				if role=="archer":
					turn.x += .17*raise
				else:
					turn.x -= .39*raise
			"Hand_R":
				if role not in ["archer","mage"]:
					turn.z = .56*raise-.88*slash
			"Hair","Ends","Plait","BraidTip","Cape_L","Cape_R","Train","Hem","Skirt","Mantle":
				turn.x = .045*sin(clock*3.0+side)+.23*gait+.08*step+.11*raise
				if role=="lastiara" and key in ["Train","Hem"]:
					turn.x = -.04*gait-.02*absf(step)
		if fitted_sword:
			match key:
				"Thigh_L","Thigh_R":
					# The fitted thighs and shins are nearly equal in length.
					# Fold them in opposite directions to keep the ankles planted.
					turn.z -= side*.055*raise*planted
					turn.x -= (crouch-.16*flinch)*planted
				"Knee_L","Knee_R":
					turn.x += (2.*crouch-.24*flinch)*planted
				"Foot_L","Foot_R":
					turn.x -= crouch*planted
				"Neck":
					# Keep the target in view as the shoulders lead the cut.
					turn.y = -.10*raise+.26*slash
				"Head":
					turn.y = lerpf(turn.y,-.18*raise,raise)+.32*slash
				"Arm_L":
					# Clear the bodice as the elbow folds back. Guard the chest on
					# a low cut and open the free arm below a high skill strike.
					turn.x += .14*raise+.79*slash
					turn.z += .09*raise+(.19 if state=="skill" else .11)*slash
				"Elbow_L":
					turn.x -= .21*raise+(.65 if state=="skill" else 1.34)*slash
					turn.y -= (.32 if state=="skill" else .78)*slash
				"Hand_L":
					turn.x += .09*slash
					turn.y -= .24*slash
				"Arm_R":
					# Leave space for the sleeve on the return past the belt.
					turn.z -= .18*blade_turn
					turn.x += (.24 if state=="skill" else .04)*raise
				"Elbow_R":
					turn.x += (.10 if state=="skill" else .04)*slash
					turn.y += .54*blade_turn
				"Hand_R":
					# Lift the point when the right hand swings back at speed.
					turn.x += .035*slash-.12*maxf(0.,step)*gait
					turn.y += (.34 if state=="skill" else .43)*blade_turn
		if supporting and starter in ["paladin","swordswoman"]:
			# The shield has a vertical grip. Lead the swing with the elbow,
			# and leave the wrist enough range to keep the guard facing out.
			match key:
				"Arm_L":
					turn.x=-.11-.13*step-.19*raise-.13*flinch
					turn.z+=.16*raise-.06*slash
				"Elbow_L":
					turn.x=-.22-.055*gait-.112*raise
				"Hand_L":
					turn.x=.32*raise+.138*gait+.21*flinch
					turn.y=.16*slash-.083*raise
		if role=="mage" and gripping and swing:
			if key=="Arm_R":
				turn.x=-.11-1.61*raise-.14*slash
				turn.z=-.09-.21*raise+.12*slash
			elif key=="Chest":
				turn.y=.11*raise+.25*slash
		if sentry_side!=0.:
			match key:
				"Chest":
					turn.y=sentry_side*(.27*raise-.67*slash)
					turn.x+=.106*raise-.117*slash
				"Head":
					turn.y=sentry_side*(-.23*raise+.50*slash)
				"Mantle_L","Mantle_R":
					turn.x=.76*raise-.64*slash if sentry_side<0. else .11*raise
					turn.z=side*(.31*raise-.48*slash)
				"Arm_L","Arm_R":
					turn=Vector3(-.11-.29*step*side-.62*raise+.86*slash,0.,side*(.13+.28*fall))
				"Elbow_L","Elbow_R":
					turn.x=-.38-.21*raise
		if slinger:
			match key:
				"Chest":
					turn.y=-.49*raise+.99*slash
				"Head":
					turn.y=.42*raise-.79*slash
				"Arm_L":
					turn.x=-.25-.27*step-.93*raise+.77*slash
					turn.z=.29+.19*raise
				"Elbow_L":
					turn.x=-.31-.59*slash
		if cleaver:
			if key=="Chest":
				turn.y=.26*raise-.36*slash
			if key=="Head":
				turn.y=-.26*raise+.36*slash
				turn.x+=.13*slash
		if lord=="golem" and swing:
			match key:
				"Chest":
					turn.y=-.53*raise+1.24*slash
					turn.x+=-.077*raise+.158*slash
				"Head":
					turn.y=.51*raise-1.19*slash
				"Arm_L":
					turn.x=-.11-.79*raise+.99*slash
					turn.z=.09+.16*raise
				"Arm_R":
					turn.x=-.11
					turn.z=-.09
				"Hand_R":
					turn.z=.23*raise
		if lord=="horn_warden":
			if key=="Chest":
				turn.y=-1.03*raise+1.20*slash
			if key=="Head":
				turn.y+=.66*raise-.59*slash
				turn.x-=.14
		if lord=="abyss_warden":
			match key:
				"Arm_R":
					turn.x=-.12-.22*step-.29*raise-.74*slash
					turn.z=-.16-.12*raise+.30*slash
				"Arm_L":
					turn.x=-.23+.17*step-.61*raise+.24*slash
					turn.z=.16-.34*raise
				"Elbow_L","Elbow_R":
					turn.x=-.06-.13*raise+.34*slash
				"Chest":
					turn.y=-.32*raise+.56*slash
				"Tine0","Tine1","Tine2":
					var delay:=.09*float(key.right(1).to_int())
					var lift:=smoothstep(.04+delay,.16+delay,phase)*(1.-smoothstep(.61,.94,phase))
					t.origin.y+=unit*.115*lift if swing else 0.
		if lord=="chaos_lord":
			match key:
				"Arm_R","Arm_L":
					turn.z=side*(.11+1.33*raise-1.19*slash)
					turn.x=-.13-.18*step*side-.07*raise-(.88 if side<0 else .2)*slash
				"Elbow_R","Elbow_L":
					turn.x=-.14+.42*raise-.29*slash
				"Chest":
					turn.y=-.22*raise+.89*slash
				"Hand_R":
					turn.z=0.
			if key.begins_with("Link"):
				t=chain_link(key,parent,side)
		if lord=="demon_king":
			match key:
				"Wing_R","Wing_L":
					turn.y=side*(.59+.036*breath-.627*raise+.14*fall)
					turn.z=side*(-.15+.27*raise-.06*step)
				"Arm_R":
					turn.z=-.21-.34*raise+.68*slash
					turn.x=-.13-.14*step-1.69*raise+.97*slash
				"Arm_L":
					turn.z=.16+.63*raise-.46*slash
					turn.x=-.14+.21*step-.38*raise
				"Elbow_R":
					turn.x=-.09-.19*raise+.72*slash
				"Chest":
					turn.y=-.26*raise+.69*slash
		if lord=="ice_queen":
			if key=="Head":
				turn.x-=.16
			if swing and key in ["Arm_L","Arm_R"]:
				# Raise both wrists to the crown, then lower the stave to aim.
				turn.x=-.11-2.16*raise+1.14*slash
				turn.z=side*(.09+.27*raise)
		match key:
			"Knee_L","Knee_R": turn.x+=vault*.92+.44*brace
			"Spine": turn.x+=.28*brace+.16*vault
			"Arm_L","Arm_R": turn.z+=side*(.39*vault+.16*brace)
		if guard>0.:
			var holding:=supporting if key in ["Arm_L","Elbow_L","Hand_L"] else gripping
			var angle: Vector3=stance.angles[i] if holding else stance.bare[i]
			if key=="Hips":
				t.origin+=stance.hip*guard
			if key in ["Hips","Tabard","Apron_L","Apron_R"]:
				turn+=angle*guard
			else:
				turn+=angle*relaxed
			if key=="Spine":
				t.origin.y+=.004*breath*guard
				turn.y-=stance.yaw*(guard-relaxed)
				turn.z+=.017*shift
			elif key=="Head":
				turn.x+=.021*breath*relaxed
				turn.z-=.015*shift
			elif key=="Arm_R" or key=="Arm_L":
				turn.x+=.024*shift*side
				turn.z+=.018*breath*relaxed*side
			elif key=="Hand_L":
				turn.x+=.039*breath*relaxed
		if legend_id:
			# The archived meshes already hold a specific bent-elbow pose.
			# Move from that pose, keeping their grip in local hand space.
			var wand_side:=1. if legend_id==38 else -1.
			var focus_hand:=side==wand_side
			match key:
				"Arm_L","Arm_R":
					var sweep:=.18 if focus_hand else .34
					turn.x=-step*side*sweep*speed-.19*flinch+.014*breath
					turn.z=side*(.019+.039*gait+.35*vault+.21*brace+.58*fall)
					if focus_hand:
						turn.x-=(1.42*raise-.37*slash) if legend_id==38 else .47*raise+.40*slash
						turn.z+=side*(.31*raise-.23*slash)
					else:
						turn.x-=.32*raise
						turn.z+=side*.22*raise
				"Elbow_L","Elbow_R":
					turn.x=.015*breath-.09*gait
					if focus_hand:
						turn.x+=(-.31*raise+.51*slash) if legend_id==38 else .19*raise+.41*slash
					else:
						turn.x-=.26*raise
				"Hand_L","Hand_R":
					if focus_hand:
						turn.x=.19*raise-.24*slash
						turn.z=side*.11*raise
				"Head":
					turn.x+=.052*raise-.02*breath
				"Hair","Ends":
					turn.x=.018*sin(clock*2.4+float(i))+.123*gait+.08*step+.11*raise
					turn.z=.034*step+.044*slash
				"Chest":
					turn.y=-wand_side*(.24*raise-.5*slash)
				"Overskirt":
					turn.x=.53*maxf(0.,absf(lead)-bend_angle)+.125*gait+.09*vault
		if carrying:
			# Carry the left palm forward through the stride, letting the
			# forearm absorb the swing instead of tipping the open book.
			match key:
				"Arm_L":
					turn.x = -.03-.087*step-.26*raise-.15*flinch
					turn.z = .19+.18*raise+.24*vault+.18*brace+.42*fall+.017*breath
				"Elbow_L":
					turn = Vector3(-1.21+.071*step+.05*slash+.11*vault+.32*fall,.062,.023)
				"Hand_L":
					var palm := Basis(Vector3.DOWN,Vector3.FORWARD,Vector3.RIGHT)
					var tilt := Basis.from_euler(Vector3(.07+.037*step-.11*raise,.13,.026*breath))
					t.basis = (parent.basis.transposed()*globals[socket.Root].basis*tilt*palm).orthonormalized()
					turn = Vector3.ZERO
				"HandRelic","ArcaneSeal":
					var reading := starter=="moon"
					var lift := .073 if reading else .184+.012*breath+.023*raise
					t.origin = Vector3(-lift,-.041,.004)
					var angle := -1.13 if reading else -.22
					t.basis = Basis(Vector3.BACK,Vector3.LEFT,Vector3.DOWN)*Basis(Vector3.RIGHT,angle)
		if not turn.is_zero_approx():
			t.basis = parent.basis.transposed()*Basis.from_euler(turn)*parent.basis*t.basis
		if guard>0. and stance.planted.has(i):
			t.basis=stance.planted[i] if guard==1. else t.basis.orthonormalized().slerp(stance.planted[i],guard)
		if key in ["Sleeve_L","Sleeve_R"]:
			# A hanging stole pivots from the upper arm, but its fall is
			# measured against gravity, not the staff's attacking direction.
			var drift:=.036*sin(cycle*2.38+side)+.194*gait+.09*vault+.05*raise
			var drape:=Basis(Vector3.RIGHT,drift)*Basis(Vector3.BACK,side*(.045+.104*raise))
			t.basis=parent.basis.orthonormalized().transposed()*globals[socket.Root].basis*drape
		elif key in ["Fold_L","Fold_R"]:
			var tail:=.074*sin(cycle*2.38+side-.86)+.117*step+.092*slash
			t.basis=Basis(Vector3.RIGHT,tail)*Basis(Vector3.UP,side*.13*raise)
		if lord=="golem" and raise>0. and key in ["Arm_R","Elbow_R","Hand_R"]:
			t.basis=parent.basis.orthonormalized().transposed()*aim_joint(key,i,parent*t,raise)
		if sentry_side!=0. and side==sentry_side:
			match key:
				"Arm_R","Arm_L","Elbow_R","Elbow_L":
					t.basis=parent.basis.orthonormalized().transposed()*aim_joint(key,i,parent*t,1.)
				"Hand_R","Hand_L":
					var grip: Basis
					if sentry_side<0.:
						grip=Basis(Vector3.UP,.163*slash)*Basis(Vector3.RIGHT,.29+.045*step-.13*fall+1.19*raise+.09*slash)
					else:
						grip=Basis(Vector3.BACK,.12-.07*raise-.48*slash)*Basis(Vector3.RIGHT,-.16+.05*raise+.24*slash)
					t.basis=parent.basis.transposed()*globals[socket.Root].basis*grip
		if slinger:
			match key:
				"Arm_R","Elbow_R","Hand_R":
					t.basis=parent.basis.orthonormalized().transposed()*aim_joint(key,i,parent*t,1.)
				"Sling":
					# Lift the sling, make one turn above the hood, then let it drop.
					var u:=clampf((phase-.17)/.45,0.,1.) if swing else 0.
					var spin:=TAU*u*u*(2.-u)
					var axis:=Basis(Vector3.BACK,.42*raise)*Basis(Vector3.UP,spin)*Basis(Vector3.BACK,-.10-1.47*raise-.98*fall)
					t.basis=parent.basis.transposed()*globals[socket.Root].basis*axis
				"LooseEnd","Shot":
					var loose:=smoothstep(.59,.65,phase)*(1.-smoothstep(.79,.97,phase)) if swing else 0.
					if key=="Shot":
						sk.set_bone_pose_scale(i,Vector3.ONE*(1.-.99*loose))
					else:
						t.basis=Basis(Vector3.RIGHT,1.26*loose)
		if haft_bone>=0:
			if key=="Chest":
				haft=tilt_cleaver(parent*t,raise,slash,step) if cleaver else lift_axe(parent*t,raise,slash,step)
			if i==haft_bone:
				t=parent.affine_inverse()*haft
			elif key in ["Arm_R","Elbow_R","Arm_L","Elbow_L","Hand_L","Hand_R"]:
				t.basis=parent.basis.orthonormalized().transposed()*aim_joint(key,i,parent*t,1.)
		if (role=="archer" or lord=="chaos_lord") and raise>0 and key in ["Arm_R","Elbow_R","Arm_L","Elbow_L","Hand_L","Hand_R"]:
			t.basis = parent.basis.orthonormalized().transposed()*aim_joint(key,i,parent*t,raise)
		if lord=="abyss_warden" and key in ["Hand_L","Hand_R"]:
			# Brace with a forward-facing shield, then level the spear.
			var pivot:=Basis(Vector3.UP,.79*(1.-raise))*Basis(Vector3.RIGHT,-.16)
			if key=="Hand_R":
				pivot=Basis(Vector3.RIGHT,.12-.37*raise+1.91*slash)
			t.basis=(parent.basis.transposed()*globals[socket.Root].basis*pivot).orthonormalized()
		if lord=="demon_king":
			if key=="Seal":
				var flare:=1.-.72*raise+.31*slash
				sk.set_bone_pose_scale(i,Vector3.ONE*flare)
			if key=="Hand_R":
				var cutting:=smoothstep(.40,.62,phase)*(1.-smoothstep(.66,1.,phase)) if swing else 0.
				var edge:=Basis(Vector3.RIGHT,.29-.89*raise+3.01*cutting)*Basis(Vector3.BACK,.26*(1.-cutting))
				t.basis=(parent.basis.transposed()*globals[socket.Root].basis*edge).orthonormalized()
		if role=="mage" and not legend_id and raise>0 and key in ["Hand_R","Elbow_R"]:
			var wand:=Basis(Vector3.RIGHT,.18*raise+.68*slash)*rest_world[socket.Hand_R].basis
			if key=="Hand_R":
				t.basis=t.basis.orthonormalized().slerp((parent.basis.transposed()*wand).orthonormalized(),raise)
			elif gripping:
				# Extend the forearm across the staff instead of lifting the
				# hand back through the sleeve as the wand tips forward.
				var shaft:=wand*Vector3(-.141,.98,.14).normalized()
				var axis: Vector3=parent.basis*t.basis*rest[socket.Hand_R].origin
				var ahead:=Vector3(-.16,0,1.).slide(shaft).normalized()
				var align:=Basis(Quaternion(axis.normalized(),ahead))
				var target:=parent.basis.transposed()*align*parent.basis*t.basis
				t.basis=t.basis.orthonormalized().slerp(target.orthonormalized(),raise)
		globals[i] = parent*t
		sk.set_bone_pose_position(i,t.origin)
		sk.set_bone_pose_rotation(i,t.basis.get_rotation_quaternion())
