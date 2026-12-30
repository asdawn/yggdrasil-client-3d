extends RefCounted
## Rise from a settled prone pose. Align the left palm and both boots with
## the floor, without moving the actor or changing the length of a limb.

# The small rotations near toe contact can round to identity when
# constructing a quaternion from two almost parallel directions.
static func arc(before: Vector3, after: Vector3) -> Basis:
	var axis := before.cross(after)
	if axis.length_squared()<1.e-14:
		return Basis.IDENTITY
	return Basis(axis.normalized(),before.angle_to(after))

static func reach(source: Array[Transform3D], top: int, mid: int, end: int,
		target: Vector3, pole: Vector3) -> void:
	var a := source[top].origin
	var b := source[mid].origin
	var c := source[end].origin
	var upper := b.distance_to(a)
	var lower := c.distance_to(b)
	var axis := a.direction_to(target)
	var span := clampf(a.distance_to(target),absf(upper-lower)+.001,upper+lower-.001)
	var along := (upper*upper-lower*lower+span*span)/(2.*span)
	var bend := sqrt(maxf(0.,upper*upper-along*along))
	var joint := a + axis*along + pole.slide(axis).normalized()*bend
	var tip := a + axis*span
	source[top].basis = arc(b-a,joint-a)*source[top].basis
	source[mid].basis = arc(c-b,tip-joint)*source[mid].basis

static func brace(source: Array[Transform3D], sockets: Dictionary, shoulder: Vector3,
		anchor: Transform3D, phase: float) -> void:
	var upper: int = sockets.Arm_L
	var elbow: int = sockets.Elbow_L
	var wrist: int = sockets.Hand_L
	var press := smoothstep(0.,.10,phase)
	var hold := 1.-smoothstep(.31,.64,phase)
	if hold<=0.:
		return
	var palm := anchor.origin - Vector3.UP*.016*press
	var target := palm + source[upper].origin - shoulder
	var aim := source[wrist].origin.lerp(target,hold)
	reach(source,upper,elbow,wrist,aim,source[elbow].origin-source[upper].origin)
	var flat := Basis(Vector3.RIGHT,-.20*press)*anchor.basis
	source[wrist].basis = source[wrist].basis.slerp(flat,hold)

static func draw_leg(source: Array[Transform3D], actor, side: String, hip: Vector3,
		tilt: float, tuck: float, phase: float) -> void:
	var sockets: Dictionary = actor.motion.socket
	var thigh: int = sockets["Thigh"+side]
	var knee: int = sockets["Knee"+side]
	var boot: int = sockets["Foot"+side]
	var turn := Basis(Vector3.RIGHT,tilt)
	var foot := turn*source[boot].basis
	var ankle := hip + turn*(source[boot].origin-source[thigh].origin)
	# Lead with the free-hand side, leaving a staggered base for the push.
	ankle.z -= (.105 if side=="_R" else .046)*tuck
	var low := INF
	for point in actor.footing.toe_support[boot]:
		low = minf(low,(foot*point).y)
	var planted := smoothstep(0.,.05,phase)*(1.-smoothstep(.73,.815,phase))
	ankle.y = lerpf(source[boot].origin.y,.0005-low,planted)
	var pole := source[knee].origin-source[thigh].origin + Vector3.BACK*.38*tuck
	reach(source,thigh,knee,boot,ankle+source[thigh].origin-hip,pole)
	source[boot].basis = foot

static func pose(actor, phase: float, anchor: Transform3D) -> void:
	var rig = actor.motion
	var sk: Skeleton3D = actor.skeleton
	var source: Array[Transform3D] = rig.globals.duplicate()
	var push := smoothstep(.015,.24,phase)*(1.-smoothstep(.26,.66,phase))
	var lift := smoothstep(0.,.17,phase)*(1.-smoothstep(.25,.55,phase))
	var tuck := smoothstep(.275,.505,phase)*(1.-smoothstep(.505,.815,phase))
	var tilt := -.55*tuck
	var fold := .30*smoothstep(.19,.425,phase)*(1.-smoothstep(.46,.76,phase))
	for i in source.size():
		var parent: int = rig.parents[i]
		if parent<0:
			continue
		var base: Transform3D = rig.globals[parent]
		var origin: Vector3 = base*rig.rest[i].origin
		var key: String = rig.channels[i]
		var pitch := 0.
		match key:
			"Hips","Train","Hem": pitch = tilt
			"Spine": pitch = -.14*push+.19*tuck
			"Chest": pitch = -.22*push+.29*tuck
			"Neck": pitch = -.12*push-.25*lift+.27*tuck
			"Head","Crown": pitch = -.10*push-.31*lift+.16*tuck
			"Hair": pitch = -.14*push-.10*lift+.19*tuck
			"Arm_L": brace(source,rig.socket,origin,anchor,phase)
			"Grip_L": source[i].basis = base.basis*rig.rest[i].basis
			"Thigh_L","Thigh_R":
				if phase>0.:
					draw_leg(source,actor,key.right(2),origin,tilt,tuck,phase)
		var axes := Basis(Vector3.RIGHT,pitch)*source[i].basis
		sk.set_bone_pose_rotation(i,(base.basis.transposed()*axes).orthonormalized().get_rotation_quaternion())
		if key in ["Train","Hem"]:
			# Gather only the free cloth panels as the knees fold underneath.
			axes.y *= 1.-fold
			sk.set_bone_pose_scale(i,Vector3(1.,1.-fold,1.))
		rig.globals[i] = Transform3D(axes,origin)
