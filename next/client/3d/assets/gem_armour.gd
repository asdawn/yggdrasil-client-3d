extends RefCounted
## Armour pieces share their base materials, never edit those resources.
const Shine = preload("res://assets/gem_armour.gdshader")
static var effects := {}

static func material(level: int, tint: Color, reduced: bool) -> ShaderMaterial:
	if level==0:
		return null
	var key := Vector3i(level,int(reduced),tint.to_rgba32() >> 8)
	if not effects.has(key):
		var effect := ShaderMaterial.new()
		effect.shader = Shine
		effect.set_shader_parameter("glint",tint)
		effect.set_shader_parameter("level",float(level))
		effect.set_shader_parameter("motion",0.0 if reduced else 1.0)
		effects[key] = effect
	return effects[key]

static func apply(actor, levels: Array, colors: Array, reduced: bool) -> void:
	if not is_instance_valid(actor) or not "armour" in actor:
		return
	var cloak := clampi(int(levels[5]),0,15) if levels.size()>=6 else 0
	cloak_light(actor,cloak,Color(colors[cloak]),reduced)
	for slot in actor.armour.JOINTS:
		var level := clampi(int(levels[slot-3]),0,15) if levels.size()>=5 else 0
		var effect := material(level,Color(colors[level]),reduced)
		if slot==4 and is_instance_valid(actor.fixed_armour):
			costume(actor.fixed_armour,effect)
		for key in actor.armour.JOINTS[slot]:
			var joint: Node3D = actor.armour.mounts.get(key)
			if not joint or joint.get_meta("gem_level",Vector2i.ZERO)==Vector2i(level,int(reduced)):
				continue
			joint.set_meta("gem_level",Vector2i(level,int(reduced)))
			for part in joint.find_children("*","MeshInstance3D",true,false):
				part.material_overlay = effect

# The named hero wears a single skinned mesh. Apply only to the actual
# cloth and metal surfaces, leaving hair, eyes and skin untouched.
static func costume(part: MeshInstance3D, effect: ShaderMaterial) -> void:
	var id := effect.get_instance_id() if effect else 0
	if part.get_meta("gem_effect",0)==id:
		return
	part.set_meta("gem_effect",id)
	for i in part.mesh.get_surface_count():
		var base := part.mesh.surface_get_material(i)
		if not base or base.resource_name.to_lower() not in ["dress","sash","coat","sleeve","satin","gold","champagne"]:
			continue
		if effect:
			var copy := base.duplicate() as Material
			copy.next_pass = effect
			part.set_surface_override_material(i,copy)
		else:
			part.set_surface_override_material(i,null)

# A cloak has no independent rig. Its clasp follows the collar even if
# the player removes or replaces the breastplate.
static func cloak_light(actor, level: int, tint: Color, reduced: bool) -> void:
	var armour = actor.armour
	var stamp := Vector2i(level,int(reduced))
	if is_instance_valid(armour.clasp):
		if armour.clasp.get_meta("gem_level")==stamp:
			return
		armour.clasp.free()
		armour.clasp = null
	var pose = actor.motion
	if not level or not pose.socket.has_all(["Arm_L","Arm_R","Chest"]):
		return
	var base := Node3D.new()
	base.name = "CloakClasp"
	base.set_meta("gem_level",stamp)
	actor.skeleton.add_child(base)
	armour.clasp = base
	base.transform = armour.attachment(pose,"Chest")
	var left: Vector3 = pose.rest_world[pose.socket.Arm_L].origin
	var right: Vector3 = pose.rest_world[pose.socket.Arm_R].origin
	var collar: Vector3 = ((left+right)*.5-pose.rest_world[pose.socket.Chest].origin)/pose.unit
	var jewel := StandardMaterial3D.new()
	jewel.albedo_color = tint.darkened(.18)
	jewel.emission_enabled = true
	jewel.emission = tint
	jewel.emission_energy_multiplier = .46+.08*level
	var edge: Material = armour.mat(1,1)
	for sign_ in [-1.0,1.0]:
		var pin := collar+Vector3(.131*sign_,.039,.061)
		armour.plate(base,pin,Vector3(.058,.043,.047),edge,-sign_*.33,true)
		armour.plate(base,pin+Vector3(0,.016,.008),Vector3(.042,.041,.043),jewel,-sign_*.33,true)
		for i in 3:
			var feather := pin+Vector3(sign_*(.042+.019*i),.004-.019*i,-.054)
			armour.plate(base,feather,Vector3(.017,.019,.079+.011*i),edge,-sign_*.42)
	var effect := material(level,tint,reduced)
	for plate in base.get_children():
		plate.material_overlay = effect
