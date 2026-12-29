extends RefCounted

const STONE := Color("adc1bd")
const WOOD := Color("854b37")
const GOLD := Color("ffca69")
const BLUE := Color("267e96")

static func box(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	node.material_override = mat
	parent.add_child(node)
	node.position = at
	return node

static func figure(root: Node3D, color: Color) -> void:
	for side in [-1, 1]:
		box(root, Vector3(side * .14,.22,0), Vector3(.21,.44,.26), Color("293749"))
	box(root, Vector3(0,.78,0), Vector3(.62,.8,.44), color)
	box(root, Vector3(0,.72,0), Vector3(.65,.10,.47), WOOD)
	box(root, Vector3(0,1.39,0), Vector3(.46,.46,.45), Color("ffd1a4"))
	box(root, Vector3(0,1.59,-.03), Vector3(.52,.23,.53), WOOD)
	box(root, Vector3(0,1.15,0), Vector3(.7,.12,.49), GOLD)

static func fixture(root: Node3D, data: Array) -> void:
	var z := -(float(data[2]) - 1) / 2
	match data[0]:
		"board":
			for side in [-.38,.38]:
				box(root, Vector3(side,.84,0), Vector3(.13,1.68,.2), WOOD)
			box(root, Vector3(0,1.15,0), Vector3(1.18,.88,.16), WOOD)
			box(root, Vector3(0,1.15,.09), Vector3(.68,.61,.03), Color("ffedbc"))
			box(root, Vector3(0,1.7,0), Vector3(1.36,.19,.55), BLUE)
		"npc", "driver":
			figure(root, Color("bd5043"))
		"stall":
			box(root, Vector3(0,.42,z), Vector3(2.8,.84,1.8), WOOD)
			for side in [-1,1]:
				box(root, Vector3(side*1.25,1.2,z), Vector3(.12,2.4,.12), WOOD)
			for i in range(7):
				box(root, Vector3((i-3)*.42,2.28,z), Vector3(.42,.18,2), Color("c45034") if i%2 else Color("ffe3a5")).rotation.x = .18
		"olive", "cypress":
			box(root, Vector3(0,.6,0), Vector3(.28,1.2,.28), WOOD)
			for i in range(3):
				var w := 1.25 - .25*i
				box(root, Vector3(0,1.25+i*.55,0), Vector3(w,.8,w), Color("296957").lightened(.08*i))
		"fountain":
			box(root, Vector3(0,.25,z), Vector3(2.9,.5,1.9), STONE)
			box(root, Vector3(0,.51,z), Vector3(2.6,.05,1.6), Color("45c6ce"))
			box(root, Vector3(0,.91,z), Vector3(.45,1,.45), STONE)
		"brazier":
			box(root,Vector3(0,.42,0),Vector3(.4,.84,.4),STONE)
			box(root,Vector3(0,.88,0),Vector3(.8,.24,.8),WOOD)
			box(root,Vector3(0,1.17,0),Vector3(.45,.54,.42),Color.ORANGE).rotation.z=.3
		"wagon":
			box(root,Vector3(0,.78,z),Vector3(2.4,.52,1.36),WOOD)
			for side in [-1,1]:
				box(root,Vector3(side*.86,.45,z+.74),Vector3(.74,.74,.18),GOLD).rotation.z=.42
				box(root,Vector3(side*.54,1.4,z),Vector3(.92,.72,1.1),STONE)
		"forge":
			box(root,Vector3(0,.72,z),Vector3(2.8,1.44,1.82),STONE)
			box(root,Vector3(0,.76,z+.92),Vector3(1.45,.72,.08),Color.ORANGE_RED)
			box(root,Vector3(.7,2,z),Vector3(.8,1.54,.84),WOOD)
		"table":
			box(root,Vector3(0,.44,0),Vector3(.36,.88,.36),WOOD)
			box(root,Vector3(0,.93,0),Vector3(.98,.14,.98),GOLD)
		"gate":
			for side in [-1,1]:
				box(root, Vector3(side,1.5,0), Vector3(1,3,1), STONE)
			box(root, Vector3(0,3.25,0), Vector3(3.4,.5,1.2), GOLD)
		_:
			box(root, Vector3(0,.4,z), Vector3(data[1]*.94,.8,data[2]*.94), WOOD)

static func detailed(file: String) -> Node3D:
	var path := ProjectSettings.globalize_path(file).simplify_path()
	if not FileAccess.file_exists(path):
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return null
	return doc.generate_scene(state) as Node3D
