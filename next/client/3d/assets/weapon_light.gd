extends RefCounted
## Applied only to a held mesh. Do not mutate the shared model or revive
## the hidden static bowstring replaced by the actor's working draw string.
const Shine = preload("res://assets/weapon_light.gdshader")

static func apply(part: MeshInstance3D, grade: int, plus: int, tint: Color, accent: Color, reduced: bool) -> void:
	if not is_instance_valid(part) or not part.mesh:
		return
	var state := [part.mesh,grade,plus,tint,accent,reduced]
	if part.get_meta("weapon_light",[])==state:
		return
	part.set_meta("weapon_light",state)
	var effect: ShaderMaterial
	if grade>1 or plus>0:
		effect = ShaderMaterial.new()
		effect.shader = Shine
		var bounds := part.mesh.get_aabb()
		var longest := bounds.size.max_axis_index()
		var axis := Vector3.ZERO
		axis[longest] = 1
		effect.set_shader_parameter("metal",tint)
		effect.set_shader_parameter("glint",accent)
		effect.set_shader_parameter("grade",float(grade))
		effect.set_shader_parameter("plus",float(plus))
		effect.set_shader_parameter("motion",0.0 if reduced else 1.0)
		effect.set_shader_parameter("axis",axis)
		effect.set_shader_parameter("origin",bounds.position[longest])
		effect.set_shader_parameter("inv_length",1.0/maxf(.0001,bounds.size[longest]))
	# All seven surfaces of the named hero's sword are opaque. A single
	# overlay preserves every original material, including both outfits.
	if part.name=="Longsword":
		part.material_overlay = effect
		return
	for index in part.mesh.get_surface_count():
		var surface := part.get_active_material(index)
		if surface==null or (surface is BaseMaterial3D and surface.albedo_color.a==0.0):
			continue
		if surface.next_pass!=null and (not surface.next_pass is ShaderMaterial or surface.next_pass.shader!=Shine):
			continue
		if surface.next_pass==null and effect==null:
			continue
		var copy := surface.duplicate() as Material
		copy.next_pass = effect
		part.set_surface_override_material(index,copy)
