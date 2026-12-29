extends Node3D
## Two-second portrait. All positions are in the GLB's rest space, in metres.
const DURATION = 2.0
const EDGE = Vector3(-.391,-.89,.244)
var rig: Skeleton3D
var face_parts: Array[MeshInstance3D] = []
var camera: Camera3D
var hair_joint: String
var sky: ShaderMaterial
var flare: ShaderMaterial
var spell := OmniLight3D.new()
var illustrated: Array
var elapsed := 0.0
var frozen := false

func screen_pass(order: int, shader: Shader) -> ShaderMaterial:
	var layer := CanvasLayer.new()
	layer.layer = order
	add_child(layer)
	var rect := ColorRect.new()
	layer.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = shader
	rect.material = mat
	return mat

# Bake two expression targets from the rest mesh. The GLB and its idle remain untouched.
func expression(p: Vector3, tired: bool) -> Vector3:
	if p.z < .065 or p.y < 1.502 or p.y > 1.649:
		return p
	var x := absf(p.x)
	var cheek := smoothstep(.065,.105,p.z)
	var cx := (x-.032)/.026
	var cy := (p.y-1.603-.061*(x-.032))/.017
	var lid := exp(-pow(absf(cx),4.0)-pow(absf(cy),2.0))
	var brow := exp(-cx*cx-pow((p.y-1.622)/.008,2.0))
	var sign_x := signf(p.x)
	if tired:
		p.y -= cheek*(.011*cy*lid + .0016*brow)
	else:
		var smile := exp(-pow((x-.021)/.014,2.)-pow((p.y-1.546)/.015,2.))*cheek
		p.x += sign_x*.0028*smile
		p.y += (.0044+.00015*sign_x)*smile
		p.z -= .00075*smile
		p.y += cheek*(.0019*cy*lid + (.005*cx+.0017*sign_x)*brow)
	return p

func shape_faces(actor: Node3D):
	for node in actor.find_children("*","MeshInstance3D",true,false):
		if node.name not in ["Portrait", "Face"]:
			continue
		var base: Mesh = node.mesh
		var shaped := ArrayMesh.new()
		shaped.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		shaped.add_blend_shape("Downcast")
		shaped.add_blend_shape("Smile")
		for s in base.get_surface_count():
			var arrays := base.surface_get_arrays(s)
			# Store local portrait coordinates before deformation so ink follows the smile.
			if node.name == "Portrait" and not illustrated.is_empty():
				var features := PackedVector2Array()
				for p in arrays[Mesh.ARRAY_VERTEX]:
					features.append(Vector2(p.x,p.y-1.545))
				arrays[Mesh.ARRAY_TEX_UV2] = features
			var poses: Array[Array] = []
			for resting in [true,false]:
				var pose := []
				pose.resize(Mesh.ARRAY_MAX)
				var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX].duplicate()
				for j in positions.size():
					positions[j] = expression(positions[j],resting)
				pose[Mesh.ARRAY_VERTEX] = positions
				pose[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
				pose[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
				poses.append(pose)
			shaped.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,poses)
			shaped.surface_set_material(s,base.surface_get_material(s))
		node.mesh = shaped
		face_parts.append(node)

func setup(actor: Node3D, cam: Camera3D, instant: float, lock_frame: bool, style: String, materials: Array):
	rig = actor.find_child("*Skeleton*",true,false)
	hair_joint = rig.get_bone_name(rig.get_bone_parent(rig.find_bone("Ends")))
	camera = cam
	camera.size = .60
	camera.position = Vector3(-.018,1.503,4.)
	illustrated = materials
	shape_faces(actor)
	if style == "meadow":
		sky = screen_pass(-5,preload("res://highlands.gdshader"))
	else:
		sky = screen_pass(-5,preload("res://lanterns.gdshader"))
		sky.set_shader_parameter("prism",style=="prism")
	flare = screen_pass(5,preload("res://swordlight.gdshader"))
	flare.set_shader_parameter("painted",style=="meadow")
	flare.set_shader_parameter("prism",style=="prism")
	add_child(spell)
	spell.light_color = Color("85dcff")
	spell.omni_range = .73
	elapsed = instant
	frozen = lock_frame
	animate(instant)

func turn(joint: String, angles: Vector3):
	rig.set_bone_pose_rotation(rig.find_bone(joint),Quaternion.from_euler(angles * PI/180.))

func orient(index: int, rotation: Basis):
	var parent := rig.get_bone_parent(index)
	var basis := rig.get_bone_global_pose(parent).basis
	rig.set_bone_pose_rotation(index,(basis.inverse()*rotation).get_rotation_quaternion())

# Two-link solve, with the elbow pole outside the torso and the blade held by the hand.
func raise_sword(lift: float, settle: float):
	var upper := rig.find_bone("Arm_R")
	var elbow := rig.find_bone("Elbow_R")
	var hand := rig.find_bone("Hand_R")
	var a := rig.get_bone_global_pose(upper).origin
	var u := rig.get_bone_rest(elbow).origin
	var v := rig.get_bone_rest(hand).origin
	var reach := Vector3(-.301+.024*lift,1.055+.245*lift-.018*settle,.249+.079*lift)-a
	var along := reach.normalized()
	var across := Vector3(-.8,-1.,-.34).slide(along).normalized()
	var d := (u.length_squared()-v.length_squared()+reach.length_squared())/(2.*reach.length())
	var bend := along*d+across*sqrt(maxf(0.,u.length_squared()-d*d))
	orient(upper,Basis(Quaternion(u.normalized(),bend.normalized())))
	orient(elbow,Basis(Quaternion(v.normalized(),(reach-bend).normalized())))
	var angle := deg_to_rad(-18.+34.*lift-3.*settle)
	var aim := Vector3(cos(angle),sin(angle),-.075).normalized()
	var old := EDGE.normalized()
	var source := Basis(old,Vector3.BACK.cross(old).normalized(),Vector3.BACK.slide(old).normalized())
	var target := Basis(aim,Vector3.BACK.cross(aim).normalized(),Vector3.BACK.slide(aim).normalized())
	orient(hand,Basis(aim,-.43)*target*source.inverse())

func uv(point: Vector3) -> Vector2:
	return camera.unproject_position(rig.to_global(point))/get_viewport().get_visible_rect().size

func animate(t: float):
	var lift := smoothstep(.18,.92,t)
	var settle := smoothstep(.93,1.57,t)
	var look := smoothstep(.39,.74,t)
	var smile := smoothstep(.59,1.24,t)
	var pulse := exp(-pow((t-.94)/.145,2.))
	var wind := sin(4.2*t-.7)
	var magic := smoothstep(.58,.96,t) * (1.-.58*smoothstep(1.,1.84,t))
	for node in face_parts:
		node.set_blend_shape_value(0,.94*(1.-look))
		node.set_blend_shape_value(1,smile)
	turn("Spine",Vector3(1.2-2.*lift,11.-6.*lift,0.))
	turn("Chest",Vector3(-1.8*lift,4.-5.*lift,-2.*lift))
	turn("Neck",Vector3(4.-4.*look,0.,2.*look))
	turn("Head",Vector3(12.-15.*look+5.*settle,8.-13.*look-2.*settle,-3.+8.*smile-1.*settle))
	turn(hair_joint,Vector3(-12.+11.*lift-7.*pulse,5.*wind,4.*wind+10.*lift))
	turn("Ends",Vector3(0.,0.,12.*sin(3.8*t)))
	turn("Lock_L",Vector3(-6.+2.*wind,3.,7.*wind+8.*pulse))
	turn("Lock_R",Vector3(-3.-6.*pulse,-3.,4.*wind-9.*pulse))
	turn("Ties",Vector3(-6.*lift,0.,7.*wind))
	raise_sword(lift,settle)
	var sword := rig.get_bone_global_pose(rig.find_bone("Sword"))
	var head := rig.get_bone_global_pose(rig.find_bone("Head"))
	var axis := sword.basis*EDGE.normalized()
	var start := sword.origin+axis*.154
	var tip := sword.origin+axis*.939
	spell.position = start.lerp(tip,.31)+Vector3(0,.05,-.058)
	spell.light_energy = .067*magic+.069*pulse
	for mat in illustrated:
		mat.set_shader_parameter("power",magic)
	sky.set_shader_parameter("clock",t)
	sky.set_shader_parameter("power",magic)
	flare.set_shader_parameter("clock",t)
	flare.set_shader_parameter("power",magic)
	flare.set_shader_parameter("start",uv(start))
	flare.set_shader_parameter("tip",uv(tip))
	flare.set_shader_parameter("eye_a",uv(head*Vector3(-.033,.097,.102)))
	flare.set_shader_parameter("eye_b",uv(head*Vector3(.033,.097,.102)))

func _process(dt):
	if not frozen:
		animate(fmod(elapsed,DURATION))
		elapsed += dt

func verify() -> bool:
	if face_parts.size() != 2:
		return false
	var angle := camera.global_transform
	var hand := rig.find_bone("Hand_R")
	var sword := rig.find_bone("Sword")
	var grip := rig.get_bone_rest(sword)
	var low := Vector3.ZERO
	for i in 60:
		animate(i/30.)
		var blade := rig.get_bone_global_pose(sword)
		if not blade.is_finite() or not blade.is_equal_approx(rig.get_bone_global_pose(hand)*grip):
			return false
		if camera.global_transform != angle:
			return false
		if i == 0:
			low = blade.origin
		if i == 30 and blade.origin.y < low.y+.16:
			return false
	return face_parts[0].get_blend_shape_value(1) > .95
