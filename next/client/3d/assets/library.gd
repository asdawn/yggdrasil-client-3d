extends RefCounted
const Art = preload("res://art.gd")
const Figures = preload("res://assets/placeholder/figures.gd")
const PREVIEWS := ["warrior","mage","archer","pup","wolf","rat","bull"]
const ROLES := {
	Vector2i(51,28):"io", Vector2i(46,55):"guard", Vector2i(44,28):"miller",
	Vector2i(53,34):"keeper", Vector2i(57,29):"healer", Vector2i(27,35):"smith",
	Vector2i(32,34):"mason"
}
const TOWN := ["stall","board","table","olive","cypress","fountain","wagon"]
const BEASTS := ["war_dog","alpha_wolf","snow_wolf","leopard","ram","rhino","wolf","pup","rat","bull","lizard","bat","eagle","fish","manatee","serpent","ray","wisp","jelly","crab","beetle","treant"]
var sources := {}
var actors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/actors.json"))
var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/catalog.json"))

# Motion role and clickable body dimensions. Decorative tips are excluded.
const LORDS := {
	"ice_queen":{"role":"mage","height":2.61,"radius":0.56},
	"horn_warden":{"role":"warrior","height":3.5,"radius":0.82},
	"abyss_warden":{"role":"warrior","height":3.85,"radius":0.84},
	"chaos_lord":{"role":"warrior","height":4.1,"radius":0.93},
	"demon_king":{"role":"warrior","height":4.65,"radius":1},
}
const LARGE_BEASTS := {
	"fungus_king":{"height":3.02,"radius":.77},
	"elder_tree":{"height":3.79,"radius":.83},
	"quarry_bull":{"height":2.44,"radius":.87},
}
const SENTRIES := {
	"ice_sentry":{"height":2.26,"radius":.47},
	"copper_sentry":{"height":2.25,"radius":.50},
}
# The detached crystal tips sit above the head and outside the torso.
const GOLEM_BODY := {"height":2.15,"radius":.68}

const FIELD := ["maze_lord","scout","goblin","hobgoblin","orc","orc_archer","kobold","golem","lich","skeleton","apothecary","armorer","spider","scorpion","spiderling","silk_weaver"]
const SCENERY := {
	"forge":"smithy", "gate":"lion_pass", "brazier":"firebowl", "treasure":"treasure",
	"crag":"outcrop", "column":"fluted_column", "crystal":"quartz", "portal":"whorl",
	"stretcher":"stretcher", "alcove":"alcove"
}
# Parsed meshes and materials can be shared. Each instance has its own bone poses.
var scenes := {}

func body_dimensions(key: String) -> Dictionary:
	if key=="golem":
		return GOLEM_BODY
	if key in SENTRIES:
		return SENTRIES[key]
	return LORDS[key] if key in LORDS else LARGE_BEASTS.get(key,{})

# Keep the jade readable against dark foliage without clipping its facets
# to neon. All field instances share the same adjusted material.
static func finish_golem(visual: Node3D) -> void:
	for part in visual.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var source:=part.get_active_material(i) as StandardMaterial3D
			if source and source.resource_name=="jade":
				var jade:=source.duplicate() as StandardMaterial3D
				jade.emission_energy_multiplier=.37
				jade.roughness=.28
				jade.metallic=.16
				jade.albedo_color=Color("d6e7f1")
				part.mesh.surface_set_material(i,jade)

func field_scene(key: String, file := "") -> Node3D:
	if not scenes.has(key):
		var path := file if file!="" else "res://../../models/field/"+key+".glb"
		var visual := Art.detailed(path)
		if not visual:
			return null
		preload("res://assets/field_lod.gd").prepare(visual,STARTERS.has(key) or key=="ice_queen")
		preload("res://assets/finish.gd").apply(visual)
		if key=="golem":
			finish_golem(visual)
		var packed := PackedScene.new()
		var status := packed.pack(visual)
		visual.free()
		if status!=OK:
			return null
		scenes[key] = packed
		sources[key] = path
	return scenes[key].instantiate()

func make_field(key: String) -> Node3D:
	var model := field_scene(key,actors.get(key,""))
	if not model:
		return null
	if key in BEASTS or key in LARGE_BEASTS:
		var beast := preload("res://assets/beast.gd").new()
		if beast.setup(model,key):
			if key in LARGE_BEASTS:
				beast.add_to_group("field_lords")
			return beast
		model.free()
		beast.free()
		return null
	var segmented := key in ["spider","scorpion","spiderling","silk_weaver"]
	var actor = preload("res://assets/arachnid.gd").new() if segmented else preload("res://assets/original_actor.gd").new()
	var role: String = {"maze_lord":"mage","lich":"mage","orc_archer":"archer","archer":"archer","mage":"mage"}.get(key,"warrior")
	if key in LORDS:
		role=LORDS[key].role
	var large:=key in LORDS or key=="golem"
	if large:
		actor.motion.lord=key
	if actor.setup(model,key if segmented else role):
		actor.name = key
		if large:
			actor.add_to_group("field_lords")
		return actor
	model.free()
	actor.free()
	return null

const LOOKS = {
	"archer":["archer_gothic_field","archer_comic_field"],
	"lastiara":["lastiara_festival_field","lastiara_field"]
}

func original(file: String,key: String) -> Node3D:
	var visual := field_scene(file.get_file().get_basename(),file)
	if visual==null or key not in ["warrior","mage","archer","lastiara"]:
		return visual
	var actor := preload("res://assets/original_actor.gd").new()
	var id:=file.get_file().get_basename()
	if STARTERS.has(id):
		actor.motion.legend_id={"glacier":35,"tide":38,"grace":39}.get(id,0)
		actor.motion.starter="moon" if actor.motion.legend_id else id
	if actor.setup(visual,key,id=="lastiara_r99_field"):
		if actor.motion.legend_id:
			preload("res://assets/legend_style.gd").apply(actor,actor.motion.legend_id)
		return actor
	actor.free()
	return visual

func make_portrait(key: String, index := 0) -> Node3D:
	if not LOOKS.has(key) or index<0 or index>=LOOKS[key].size():
		return null
	return original("res://../../art/3d/"+LOOKS[key][index]+".glb",key)

const STARTERS := {"paladin":"warrior","swordswoman":"warrior","assassin":"warrior","wizard":"mage","moon":"mage","glacier":"mage","tide":"mage","grace":"mage"}

static func player_key(job: int, sex: int,legend:=0) -> String:
	if legend in [35,38,39]:
		return {35:"glacier",38:"tide",39:"grace"}[legend]
	if job==1:
		return "swordswoman" if sex==2 else "paladin"
	return {2:"wizard",3:"archer",4:"moon",5:"assassin",90:"lastiara"}.get(job,"warrior")

# The tutor borrows the wizard's skeleton, cloth maps and seal. Use only
# instance overrides so a second wizard never inherits the tutor's colours.
func mentor() -> Node3D:
	var actor=original("res://../../models/field/wizard.glb","mage")
	if not actor:
		return null
	actor.set_offhand(1016001)
	const DYE:={"linen":Color("225854"),"silk":Color("a8cab6"),"velvet":Color("1d625e"),
		"gem":Color("39c7be"),"brocade":Color(1.08,1.09,.61)}
	for part in actor.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var base:=part.get_active_material(i) as StandardMaterial3D
			if not base or not DYE.has(base.resource_name):
				continue
			var material:=base.duplicate() as StandardMaterial3D
			material.vertex_color_use_as_albedo=false
			material.albedo_color=DYE[base.resource_name]
			if base.resource_name=="gem":
				material.emission_enabled=true
				material.emission=material.albedo_color
				material.emission_energy_multiplier=.19
			part.set_surface_override_material(i,material)
	return actor

func make(key: String, data: Array = []) -> Node3D:
	var spec: Dictionary = catalog.get(key,{})
	var visual: Node3D
	if key=="hydra":
		visual = preload("res://assets/hydra.gd").new()
	elif spec.get("coin",false):
		visual = field_scene(key,spec.glb)
	elif key=="mentor":
		visual=mentor()
	elif key in STARTERS:
		visual = original("res://../../models/field/"+key+".glb", STARTERS[key])
	elif key in LORDS or key in FIELD or key in BEASTS or key in LARGE_BEASTS or actors.has(key):
		visual = make_field(key)
	elif key in TOWN:
		visual = field_scene(key)
	elif key in SCENERY:
		visual = field_scene(SCENERY[key])
	if visual == null and spec.has("glb"):
		visual = original(spec.glb,key)
		if key=="lastiara" and (not visual or not visual.has_method("set_weapon") or not visual.sword_hand or not visual.landing):
			if visual:
				visual.free()
			push_warning("R99 rig unavailable, using the classic Lastiara model")
			visual = original("res://../../art/3d/lastiara_field.glb",key)
	if visual == null:
		visual = Node3D.new()
		if spec.has("prop"):
			Figures.build(visual,spec.prop,Color(spec.color))
		elif not data.is_empty():
			Art.fixture(visual,data)
		else:
			visual.free()
			return null
	if key in ["olive","cypress"]:
		# Stable placement and turning are set by the fixture parent.
		visual.position.y -= .02
	visual.name = key
	visual.scale *= float(spec.get("scale",1))
	visual.rotation_degrees.y += float(spec.get("yaw",0))
	visual.position.y += float(spec.get("lift",0))
	return visual
