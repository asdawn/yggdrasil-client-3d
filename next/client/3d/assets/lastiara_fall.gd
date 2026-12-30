extends RefCounted
## The fitted gown, loose hair and blade have a shared landing in the GLB.
## Sample that section with the combat clock. Leave AnimationPlayer stopped.
const Rise := preload("res://assets/lastiara_rise.gd")
const RECOVERY := 1.04
var support := Transform3D.IDENTITY
var gaze := 0.
var folded := false
var clip: Animation
var root_track := -1
var rotations := PackedInt32Array()
var face: MeshInstance3D
var eyelids := -1
var blink_track := -1
var idle: Animation
var impact: Animation
var idle_track := -1
var impact_track := -1
var start: Array[Transform3D] = []
var amount := 0.
var falling := false
var rise := 0.

static func eyelid_track(animation: Animation, path: NodePath) -> int:
	if not animation:
		return -1
	var track := animation.find_track(path,Animation.TYPE_BLEND_SHAPE)
	return track if track>=0 and animation.track_get_key_count(track)>0 else -1

func bind(visual: Node3D, sk: Skeleton3D) -> bool:
	for player in visual.find_children("*","AnimationPlayer",true,false):
		if player.has_animation("death"):
			clip = player.get_animation("death")
			if player.has_animation("idle"):
				idle = player.get_animation("idle")
			if player.has_animation("hit"):
				impact = player.get_animation("hit")
			break
	for key in ["Train","Hem","Thigh_R","Thigh_L"]:
		if sk.find_bone(key)<0:
			return false
	if not clip or clip.length <= 0:
		return false
	var prefix := String(sk.name)+":"
	root_track = clip.find_track(NodePath(prefix+"Root"), Animation.TYPE_POSITION_3D)
	if root_track < 0 or clip.track_get_key_count(root_track)==0:
		return false
	for i in sk.get_bone_count():
		var path := NodePath(prefix+String(sk.get_bone_name(i)))
		var track := clip.find_track(path, Animation.TYPE_ROTATION_3D)
		if track >= 0 and clip.track_get_key_count(track)==0:
			return false
		# The exporter omits rotation tracks for these static nodes.
		if track < 0 and sk.get_bone_name(i) not in ["Root","Crown","Sword","Hand_L","Grip_L"]:
			return false
		rotations.append(track)
	for mesh in visual.find_children("Lastiara","MeshInstance3D",true,false):
		face = mesh
		eyelids = face.find_blend_shape_by_name("Blink")
		var path := NodePath(String(sk.name)+"/Lastiara:Blink")
		blink_track = eyelid_track(clip,path)
		idle_track = eyelid_track(idle,path)
		impact_track = eyelid_track(impact,path)
	return true

# Reuse the fitted model's eyelid tracks without playing its body clips.
func expression(rig, delta: float) -> void:
	if eyelids < 0:
		return
	var blink := 0.
	if rig.state=="hurt" and impact_track>=0:
		# Keep the sharp close and compress the tail to fit a short recoil.
		var phase: float = rig.progress()
		var t := .36*phase + .52*smoothstep(.48,1.,phase)
		blink = impact.blend_shape_track_interpolate(impact_track,t)
	elif idle_track>=0:
		# One blink per slow head turn. Do not close during a strike.
		var t := fmod(rig.clock,TAU/1.31)
		if t<idle.length:
			blink = idle.blend_shape_track_interpolate(idle_track,t)
			if rig.state in ["attack","skill"]:
				blink *= 1.-smoothstep(0.,.15,rig.progress())
	# A flinch may start mid-blink, or a thrust may end mid-cycle.
	# Limit eyelid travel across those transitions, even at zero delta.
	var previous := face.get_blend_shape_value(eyelids)
	# A long frame can cross both the release and return to idle.
	if rig.release_now:
		blink = 0.
	else:
		blink = move_toward(previous,blink,24.*delta)
	if previous!=blink:
		face.set_blend_shape_value(eyelids,blink)

func pose(actor, delta: float, vault: float, brace: float) -> bool:
	var rig = actor.motion
	var dead: bool = rig.state=="death"
	if not dead and amount<=0. and not falling:
		expression(rig,delta)
		return false
	if not dead and amount>0. and delta==0. and not rig.release_now:
		return true
	var sk: Skeleton3D = actor.skeleton
	if dead!=falling:
		support = rig.globals[rig.socket.Hand_L]
		if eyelids>=0:
			gaze = face.get_blend_shape_value(eyelids)
		start.clear()
		for i in sk.get_bone_count():
			start.append(sk.get_bone_pose(i))
		rise = amount
	if folded:
		for key in ["Train","Hem"]:
			sk.set_bone_pose_scale(rig.socket[key],Vector3.ONE)
		folded = false
	if dead:
		amount = maxf(amount, lerpf(rise,1.,rig.progress()))
	else:
		# Stand up under the idle or locomotion pose. A new attack must
		# regain control in time for its own windup.
		var seconds := RECOVERY if actor.footing and rise>=.98 and rig.state=="idle" else .62
		if rig.pending_release:
			seconds = minf(seconds, .45 * rig.duration)
		amount = move_toward(amount, 0., delta/maxf(seconds,.001))
		if rig.release_now:
			amount = 0.
	falling = dead
	var weight := smoothstep(0., .245, amount)
	# A second fall can interrupt the push. Blend from the actual hand
	# support and gathered skirt before resuming the landing track.
	var refall := smoothstep(0.,.18,rig.progress()) if dead and rise>0. else 1.
	weight *= refall
	# Give the shoulder roll more time than the lead-in and rebound.
	var x := amount-.596
	var elapsed := (.738+.225*x+.51*x*x*x+.022*smoothstep(.8,1.,amount))*clip.length
	var wake := 1.
	# Rising starts from the actual held pose. Skip the impact bounce.
	if not dead and amount>.70:
		wake = 1.-smoothstep(.70, rise, amount)
		elapsed = minf(elapsed,.762*clip.length)
	var recovering := not dead and rise>=.98 and actor.footing!=null
	var phase := 1.-amount/rise if recovering else 0.
	if eyelids>=0 and blink_track>=0:
		var blink := weight*clip.blend_shape_track_interpolate(blink_track,elapsed)
		if dead:
			blink += gaze*(1.-weight)
		if recovering:
			blink *= 1.-smoothstep(.03,.21,phase)
		face.set_blend_shape_value(eyelids,blink)
	if not dead and weight<1.:
		if amount<=0.:
			return false
		rig.pose(sk,vault,brace)
	for i in sk.get_bone_count():
		var pose := sk.get_bone_rest(i)
		if i == rig.socket.Root:
			pose.origin = clip.position_track_interpolate(root_track, elapsed)
		if rotations[i]>=0:
			pose.basis = Basis(clip.rotation_track_interpolate(rotations[i],elapsed))
		if weight<1.:
			var guard := start[i] if dead else sk.get_bone_pose(i)
			pose = guard.interpolate_with(pose,weight)
			if refall<1. and i in [rig.socket.Train,rig.socket.Hem]:
				sk.set_bone_pose_scale(i,pose.basis.get_scale())
				folded = true
			if i == rig.socket.Root:
				# Keep the toes near the ground through the knee blend.
				pose.origin.y += .073*weight*(1.-weight)
		elif wake<1.:
			pose = start[i].interpolate_with(pose,wake)
		var parent: int = rig.parents[i]
		rig.globals[i] = pose if parent<0 else rig.globals[parent]*pose
		sk.set_bone_pose_position(i,pose.origin)
		sk.set_bone_pose_rotation(i,pose.basis.get_rotation_quaternion())
	if recovering and phase<.815:
		Rise.pose(actor,phase,support)
		folded = true
	return true
