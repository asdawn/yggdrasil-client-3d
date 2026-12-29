extends RefCounted
## The fitted gown, loose hair and blade have a shared landing in the GLB.
## Sample that section with the combat clock. Leave AnimationPlayer stopped.
var clip: Animation
var root_track := -1
var rotations := PackedInt32Array()
var face: MeshInstance3D
var eyelids := -1
var blink_track := -1
var start: Array[Transform3D] = []
var amount := 0.
var falling := false
var rise := 0.

func bind(visual: Node3D, sk: Skeleton3D) -> bool:
	for player in visual.find_children("*","AnimationPlayer",true,false):
		if player.has_animation("death"):
			clip = player.get_animation("death")
			break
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
		blink_track = clip.find_track(NodePath(String(sk.name)+"/Lastiara:Blink"), Animation.TYPE_BLEND_SHAPE)
	return true

func pose(actor, delta: float, vault: float, brace: float) -> bool:
	var rig = actor.motion
	var dead: bool = rig.state=="death"
	if not dead and amount<=0. and not falling:
		return false
	if not dead and amount>0. and delta==0. and not rig.release_now:
		return true
	var sk: Skeleton3D = actor.skeleton
	if dead!=falling:
		start.clear()
		for i in sk.get_bone_count():
			start.append(sk.get_bone_pose(i))
		rise = amount
	if dead:
		amount = maxf(amount, lerpf(rise,1.,rig.progress()))
	else:
		# Stand up under the idle or locomotion pose. A new attack must
		# regain control in time for its own windup.
		var seconds := .62
		if rig.pending_release:
			seconds = minf(seconds, .45 * rig.duration)
		amount = move_toward(amount, 0., delta/maxf(seconds,.001))
		if rig.release_now:
			amount = 0.
	falling = dead
	var weight := smoothstep(0., .245, amount)
	# Give the shoulder roll more time than the lead-in and rebound.
	var x := amount-.596
	var elapsed := (.738+.225*x+.51*x*x*x+.022*smoothstep(.8,1.,amount))*clip.length
	var wake := 1.
	# Rising starts from the actual held pose. Skip the impact bounce.
	if not dead and amount>.70:
		wake = 1.-smoothstep(.70, rise, amount)
		elapsed = minf(elapsed,.762*clip.length)
	if eyelids>=0 and blink_track>=0:
		face.set_blend_shape_value(eyelids, weight*clip.blend_shape_track_interpolate(blink_track,elapsed))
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
			if i == rig.socket.Root:
				# Keep the toes near the ground through the knee blend.
				pose.origin.y += .073*weight*(1.-weight)
		elif wake<1.:
			pose = start[i].interpolate_with(pose,wake)
		var parent: int = rig.parents[i]
		rig.globals[i] = pose if parent<0 else rig.globals[parent]*pose
		sk.set_bone_pose_position(i,pose.origin)
		sk.set_bone_pose_rotation(i,pose.basis.get_rotation_quaternion())
	return true
