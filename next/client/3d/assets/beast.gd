extends Node3D
## Four independent leg chains. Opposite legs share the load at a trot.
const CAPS := ["ShelfR","ShelfL","Crown"]
var skeleton: Skeleton3D
var moving := false
var running := false
var role := ""
var phase := 0.0
var stride := 0.0
var clip := "idle"
var elapsed := 0.0
var joints := {}

func setup(visual: Node3D,key: String) -> bool:
	var rigs := visual.find_children("*","Skeleton3D",true,false)
	if rigs.size()!=1: return false
	skeleton = rigs[0]
	role = key
	for i in skeleton.get_bone_count():
		joints[skeleton.get_bone_name(i)] = i
	if key not in ["wolf","alpha_wolf","pup","rat","bull","quarry_bull","snow_wolf","war_dog","leopard","ram","rhino"]:
		add_child(visual)
		return joints.has("Body")
	for name_ in ["Body","Neck","Skull","Tail","FrontL","FrontR","HindL","HindR"]:
		if not joints.has(name_): return false
		if name_[-1] in ["L","R"] and (not joints.has("Shin"+name_) or not joints.has("Paw"+name_)): return false
	add_child(visual)
	return true

# The animal's long axis follows the pose. Ignore the thin tail, ears and horns.
func target_span() -> Dictionary:
	if not joints.has("Neck") or not joints.has("FrontL"):
		return {}
	var frame:=skeleton.global_transform
	var shoulder:=skeleton.get_bone_global_rest(joints.FrontL).origin
	var width:=clampf(absf(shoulder.x)*1.68,.18,.48)
	return {
		"rear":frame*skeleton.get_bone_global_pose(joints.Tail).origin,
		"head":frame*skeleton.get_bone_global_pose(joints.Skull).origin,
		"radius":width*frame.basis.x.length()
	}

func act(next: String) -> void:
	clip = next
	elapsed = 0
	if next in ["idle","walk","run"]:
		moving = next!="idle"
		running = next=="run"

func strike() -> void:
	act("attack")

func bend(joint: String,angle: float,turn:=0.0,roll:=0.0) -> void:
	skeleton.set_bone_pose_rotation(joints[joint],Quaternion.from_euler(Vector3(angle,turn,roll)))

func open_caps() -> void:
	# The last six ticks of the ranged windup drive one rising wave.
	var t := elapsed if clip in ["attack","skill"] else 0.
	for i in CAPS.size():
		var cap: String=CAPS[i]
		var dt := t-i*.064
		var spread := smoothstep(0.,.116,dt)*(1.-smoothstep(.196,.393,dt))
		var hinge := skeleton.get_bone_rest(joints[cap]).origin
		hinge.y += (.175 if i==2 else .08)*spread
		skeleton.set_bone_pose_position(joints[cap],hinge)
		var width := 1.+(.16 if i==2 else .22)*spread
		skeleton.set_bone_pose_scale(joints[cap],Vector3(width,1.-.26*spread,width))
		var roll := -.36 if i==0 else (.36 if i==1 else 0.)
		bend(cap,-.24*spread if i==2 else 0.,0.,roll*spread+.032*sin(phase-i))
	var spray := smoothstep(.205,.38,t)
	var spore := skeleton.get_bone_rest(joints.Spores).origin
	spore.y += (.44+.33*spray)*smoothstep(.204,.288,t)
	spore.z += .97*spray
	skeleton.set_bone_pose_position(joints.Spores,spore)
	skeleton.set_bone_pose_scale(joints.Spores,Vector3.ONE*maxf(.01,9.5*spray*(1.-smoothstep(.38,.51,t))))

func sweep_branch() -> void:
	# The crown leans away before the low branch swings past the player.
	var t := elapsed if clip in ["attack","skill"] else 0.
	var wind := smoothstep(0.,.124,t)*(1.-smoothstep(.15,.286,t))
	var cut := smoothstep(.146,.337,t)*(1.-smoothstep(.35,.568,t))
	var sway := sin(phase*.84)
	bend("Sweep",-.19*wind+.09*cut,-.52*wind+1.67*cut,.05*sway-.21*wind)
	bend("Brace",.14*wind-.31*cut,-.38*cut,-.058*sway)
	bend("Canopy",.113-.104*wind+.06*cut,-.24*wind+.16*cut,.047*sway-.38*wind+.26*cut)

func heave_yoke(recoil: float) -> void:
	var t := elapsed if clip in ["attack","skill"] else 0.
	var lower := smoothstep(.0,.16,t)*(1.-smoothstep(.201,.301,t))
	var thrust := smoothstep(.21,.319,t)*(1.-smoothstep(.34,.56,t))
	var shake := sin(55.*(t-.216))*smoothstep(.18,.26,t)*(1.-smoothstep(.31,.52,t))
	bend("Neck",1.11*lower-.273*thrust-.14*recoil+.029*sin(phase),.023*cos(phase*.5))
	bend("Skull",.41*lower-.137*thrust)
	bend("Yoke",.032*sin(phase)+.21*lower-.113*thrust+.094*shake,0.,.036*shake)

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	elapsed += delta
	var fallen := minf(1.0,elapsed/.49) if clip=="death" else 0.0
	stride = move_toward(stride,1.0 if moving and not fallen else 0.0,delta*8)
	var tempo := 11.2 if role in ["bull","quarry_bull","rhino"] else 19.8 if role=="rat" else 14.5
	if role in ["pup","wolf","alpha_wolf","snow_wolf","war_dog"]:
		tempo={"pup":18.3,"wolf":14.5,"alpha_wolf":12.4,"snow_wolf":13.4,"war_dog":15.5}[role]
	phase += delta*lerpf(2.4,tempo*(1.28 if running else 1.0),stride)
	var bite := sin(PI*minf(elapsed/.54,1.0)) if clip in ["attack","skill"] else 0.0
	var recoil := sin(PI*minf(elapsed/.26,1.0)) if clip=="hurt" else 0.0
	var anchor := skeleton.get_bone_rest(joints.Body).origin
	anchor.y *= 1.0+.012*sin(phase)+.034*stride*cos(phase*2)-.48*fallen
	var wolf:=role in ["wolf","alpha_wolf","pup","snow_wolf","war_dog"]
	var gather:=0.
	if wolf and clip in ["attack","skill"]:
		gather=smoothstep(0.,.115,elapsed)*(1.-smoothstep(.115,.231,elapsed))
		bite=smoothstep(.103,.27,elapsed)*(1.-smoothstep(.27,.54,elapsed))
		var weight:=1.25 if role=="alpha_wolf" else (.62 if role=="pup" else 1.)
		anchor.y+=weight*(.056*bite-.058*gather)
		anchor.z-=weight*.081*gather
	anchor.z += .155*bite-.09*recoil
	skeleton.set_bone_pose_position(joints.Body,anchor)
	bend("Body",.077*bite-.11*recoil,.036*sin(phase)*stride,1.49*fallen)
	if not joints.has("Neck"):
		if role=="fungus_king":
			open_caps()
		elif role=="elder_tree":
			sweep_branch()
		for joint in joints:
			var side := 1 if joint.ends_with("L") else -1
			var beat: float = phase*1.73+joints[joint]*.32
			if joint.begins_with("Tail"):
				bend(joint,.05*cos(beat),.22*sin(beat))
			elif joint.begins_with("Leg"):
				bend(joint,.33*sin(2*phase+joints[joint]*PI)*stride)
			elif joint.begins_with("Ray"):
				bend(joint,.14*sin(beat),.17*cos(beat))
			elif joint.begins_with("Claw"):
				bend(joint,-.72*bite,side*(.11*sin(phase)+.28*bite))
			elif joint.begins_with("Wing") or joint.begins_with("Tip"):
				var swing := .47 if role in ["bat","eagle","ray"] else .18
				bend(joint,-.6*bite,0,side*swing*sin(phase*1.32+(.62 if joint.begins_with("Tip") else 0.0)))
			elif joint=="Head":
				bend(joint,.21*bite,.08*sin(beat))
		return
	if role=="quarry_bull":
		heave_yoke(recoil)
	else:
		bend("Neck",.045*sin(phase)+.32*bite-.17*recoil+.25*gather,.059*cos(phase*.5))
		bend("Skull",-.055*sin(phase)+.12*bite)
	bend("Tail",-.12*stride+.065*sin(phase),sin(phase*.86)*(.29+stride*.19))
	for leg in ["FrontL","FrontR","HindL","HindR"]:
		var t := phase+(PI if leg in ["FrontR","HindL"] else 0.0)
		var up := maxf(0.0,sin(t))*stride+.9*float(get_meta("vault",0.))+.46*float(get_meta("brace",0.))
		var swing := .56*cos(t)*stride+(.29*bite-.15*gather if wolf and leg.begins_with("Front") else 0.)
		var flex := (.81 if leg.begins_with("Front") else -.88)*up
		bend(leg,swing-flex*.48)
		bend("Shin"+leg,flex)
		bend("Paw"+leg,-swing-flex*.52)
