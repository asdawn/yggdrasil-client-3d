extends SceneTree
## godot --headless --path client/3d --script <absolute path to this file>
const Library = preload("res://assets/library.gd")
const Light = preload("res://assets/gem_armour.gd")
const Weapon = preload("res://assets/weapon_light.gd")
var failed := false

func check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		failed = true

func _initialize() -> void:
	create_timer(20).timeout.connect(quit.bind(1))
	run.call_deferred()

func lit_surfaces(part: MeshInstance3D) -> int:
	if part.material_overlay:
		return part.mesh.get_surface_count()
	var count := 0
	for index in part.mesh.get_surface_count():
		var surface := part.get_active_material(index)
		if surface and surface.next_pass:
			count += 1
	return count

func run() -> void:
	var colors := []
	for i in 16:
		colors.append(Color.from_hsv(i/16.0,.5,1))
	var library := Library.new()
	var tested := 0
	for role in ["warrior","mage","archer","lastiara"]:
		for look in range(-1,Library.LOOKS.get(role,[]).size()):
			var model = library.make(role) if look<0 else library.make_portrait(role,look)
			root.add_child(model)
			var hand: MeshInstance3D = model.weapon_mesh()
			check(is_instance_valid(hand),role+" 缺少武器节点")
			if not is_instance_valid(hand):
				continue
			Weapon.apply(hand,1,12,Color.WHITE,colors[12],false)
			check(lit_surfaces(hand)>0,role+" 武器强化")
			Weapon.apply(hand,1,0,Color.WHITE,colors[0],true)
			check(lit_surfaces(hand)==0,role+" 武器复原")
			var levels := [2,6,9,12,15,11]
			if role!="lastiara":
				for slot in range(3,8):
					check(model.dress(slot,1),role+" 装备 "+str(slot))
			Light.apply(model,levels,colors,false)
			var clasp: Node3D = model.armour.clasp
			check(is_instance_valid(clasp) and clasp.get_child(0).material_overlay.get_shader_parameter("level")==11,role+" 披风扣")
			if role!="lastiara":
				model.dress(4,2)
				Light.apply(model,levels,colors,false)
				check(model.armour.clasp==clasp,role+" 换甲后披风扣保留")
			if role=="lastiara":
				check(is_instance_valid(model.fixed_armour) and lit_surfaces(model.fixed_armour)>0,"英灵服装")
			else:
				for slot in range(3,8):
					for key in model.armour.JOINTS[slot]:
						var plates: Array = model.armour.mounts[key].find_children("*","MeshInstance3D",true,false)
						check(not plates.is_empty(),"部位网格 "+key)
						for plate in plates:
							check(plate.material_overlay!=null and plate.material_overlay.get_shader_parameter("level")==levels[slot-3],"部位强化等级 "+key)
			Light.apply(model,levels,colors,true)
			check(Light.material(15,colors[15],true).get_shader_parameter("motion")==0.0,"减少动态效果")
			Light.apply(model,[0,0,0,0,0,0],colors,false)
			check(not is_instance_valid(model.armour.clasp),"披风扣卸下")
			if role=="lastiara":
				check(lit_surfaces(model.fixed_armour)==0,"英灵服装复原")
			else:
				for base in model.armour.mounts.values():
					for plate in base.find_children("*","MeshInstance3D",true,false):
						check(plate.material_overlay==null,"卸除部位强化")
			model.free()
			tested += 1
	if not failed:
		print("GEM_LIGHT_OK ",tested," models")
	quit(1 if failed else 0)
