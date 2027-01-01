extends RefCounted
## Keep the original sculpt's per-vertex palette. Individual costume meshes are
## driven by their skin, so appearance is identical for player, peers and gear UI.
static var materials:Dictionary={}

static func apply(actor,id:int) -> void:
	if not is_instance_valid(actor) or not id in [35,38,39] or actor.has_meta("regalia") or not "armour" in actor:
		return
	if actor.motion.legend_id!=id:
		return
	actor.set_meta("regalia",id)
	actor.cloth_ready=true
	actor.set_offhand(0)
	if actor.stock.has(4):
		actor.stock[4].visible=actor.styles.get(4,0)==0
	if is_instance_valid(actor.armour.underlayer):
		actor.armour.underlayer.visible=false
	for part in actor.find_children("*","MeshInstance3D",true,false):
		if part.name not in ["Body","StockTorso"]:
			continue
		for i in part.mesh.get_surface_count():
			var base:Material=part.mesh.surface_get_material(i)
			if not base:
				continue
			var tag:=base.resource_name.to_lower()
			if not tag in ["cloth","silk","hair","leather","jewel","eye","skin","metal","edge","ink","light"]:
				continue
			var key:=str(id)+tag
			if not materials.has(key):
				var mat:=ShaderMaterial.new()
				mat.resource_name=tag
				if tag in ["jewel","eye","ink","light","skin"]:
					mat.shader=preload("res://assets/legend_crystal.gdshader")
					mat.set_shader_parameter("surface",["jewel","eye","ink","light","skin"].find(tag))
				else:
					mat.shader=preload("res://assets/legend_robe.gdshader")
					mat.set_shader_parameter("surface",["cloth","silk","hair","leather","edge","metal"].find(tag))
					mat.set_shader_parameter("legend",id)
				materials[key]=mat
			part.set_surface_override_material(i,materials[key])
