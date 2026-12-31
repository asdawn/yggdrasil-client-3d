extends RefCounted
## Fit a few rigid sole contacts once per fitted dress. Walking, recoil and
## breathing then use the same support measurement without reading the mesh.
var soles := {}
var running_soles := {}
var toe_support := {}

func bind(body: MeshInstance3D, rig) -> bool:
	if not body.mesh or not body.skin or body.mesh.get_surface_count()!=1:
		return false
	var arrays := body.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	if bones.size()!=4*points.size() or weights.size()!=bones.size():
		return false
	for key in ["Foot_L","Foot_R"]:
		var bone: int = rig.socket[key]
		var slot := -1
		for i in body.skin.get_bind_count():
			if body.skin.get_bind_bone(i)==bone or body.skin.get_bind_name(i)==key:
				slot = i
				break
		if slot<0:
			return false
		var bind_pose := body.skin.get_bind_pose(slot)
		var sole := PackedVector3Array()
		for i in points.size():
			if points[i].y<.025 and bones[i*4]==slot and weights[i*4]>.9999:
				sole.append(bind_pose*points[i])
		if sole.is_empty():
			return false
		# Probe heel and toe at both edges, covering the planted foot's
		# range of pitch and roll. Keep the extremal vertices in bone space.
		var marks := PackedVector3Array()
		var tips := PackedVector3Array()
		for bank in [-.12,.12]:
			for tilt in [-.21,-.07,0.,.09,.23,-6.]:
				var up := Vector3(bank,1.,tilt)
				var best := sole[0]
				for point in sole:
					if up.dot(point)<up.dot(best):
						best = point
				# Only the push from prone uses the very front of the toe.
				if tilt < -1.:
					tips.append(best)
				elif not marks.has(best):
					marks.append(best)
		soles[bone] = marks
		running_soles[bone] = sole
		toe_support[bone] = marks + tips
	return true

func apply(sk: Skeleton3D, rig, traversal: float, landing, full_contact:=false) -> void:
	# Airborne poses, deep landings and the GLB's own fall bear weight
	# elsewhere. Ease out of sole support while transferring to them.
	var weight := (1.-smoothstep(0.,.20,traversal))*(1.-smoothstep(.24,.36,landing.amount))
	if weight<=0.:
		return
	var floor_y := INF
	var contacts := toe_support if landing.rise>0. and landing.amount>0. else (running_soles if full_contact else soles)
	for bone in contacts:
		var foot: Transform3D = rig.globals[bone]
		for point in contacts[bone]:
			floor_y = minf(floor_y,(foot*point).y)
	var offset := (.0005-floor_y)*weight
	# Keep the global hand and armour sockets aligned with the visible skin.
	for i in rig.globals.size():
		rig.globals[i].origin.y += offset
	var root: int = rig.socket.Root
	sk.set_bone_pose_position(root,rig.globals[root].origin)
