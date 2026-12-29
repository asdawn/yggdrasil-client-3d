extends RefCounted
## Replace only the preview instance's materials. The GLB stays portable.
const LOOK := preload("res://illustration.gdshader")

static func category(mesh_name: String, material: String) -> int:
	if material == "Complexion":
		return 1 if mesh_name == "Portrait" else 2
	if material == "Skin":
		return 2
	if mesh_name == "Hair":
		return 3
	if material in ["Steel", "Edge"]:
		return 6
	if material in ["Ruby", "Gold", "Champagne"]:
		return 4
	if material in ["Ivory", "Lashes", "Lips", "Brows"]:
		return 5
	return 0

static func apply_to(actor: Node3D, style: String) -> Array:
	var cache := {}
	for node in actor.find_children("*","MeshInstance3D",true,false):
		for j in node.mesh.get_surface_count():
			var original: StandardMaterial3D = node.mesh.surface_get_material(j)
			var kind := category(node.name,original.resource_name)
			var key := [original, kind]
			if not cache.has(key):
				var mat := ShaderMaterial.new()
				mat.shader = LOOK
				mat.set_shader_parameter("painted",style=="meadow")
				mat.set_shader_parameter("surface_type",kind)
				mat.set_shader_parameter("tint",original.albedo_color)
				mat.set_shader_parameter("cutout",original.resource_name=="Filaments")
				if original.albedo_texture:
					mat.set_shader_parameter("cloth",original.albedo_texture)
				cache[key] = mat
			# Preserve the style when the animation adds facial blend shapes.
			node.mesh.surface_set_material(j,cache[key])
	return cache.values()
