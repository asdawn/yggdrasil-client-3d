extends RefCounted
## Shared material library. In a staged client there is no editor import pass.
## The GPU receives the original colour and linear data maps with mip chains.
const ROOT = "res://assets/surfaces/"
const DENSITY = 5
const GEODES = preload("res://assets/relief.gd").GEODES
static var photos := {}
static var stamps := {}
var mask: Image
var span: Vector2

static func texture(key: String) -> Texture2D:
	if not photos.has(key):
		var plane := Image.load_from_file(ROOT+key)
		if not plane or plane.is_empty():
			push_error("Missing surface "+key)
			return null
		plane.generate_mipmaps(key.contains("_nor_gl_"))
		photos[key]=ImageTexture.create_from_image(plane)
	return photos[key]

static func bind_set(mat: ShaderMaterial,prefix: String,key: String) -> void:
	mat.set_shader_parameter(prefix+"_color",texture(key+"_diff_2k.jpg"))
	mat.set_shader_parameter(prefix+"_n",texture(key+"_nor_gl_2k.jpg"))
	mat.set_shader_parameter(prefix+"_arm",texture(key+"_arm_1k.jpg"))

func setup(cover: ShaderMaterial,size: Vector2i,area: String) -> void:
	span=Vector2(size)
	mask=Image.create(size.x*DENSITY,size.y*DENSITY,false,Image.FORMAT_RGBA8)
	mask.fill(Color.WHITE)
	cover.set_shader_parameter("canopy",texture("canopy.png"))
	cover.set_shader_parameter("ice",area=="frostvalley")
	cover.set_shader_parameter("glade",area=="sylvan")
	cover.set_shader_parameter("woodland",area in ["greenmarch","elfwood","sylvan"])
	cover.set_shader_parameter("inferno",area=="wasteland")
	bind_set(cover,"stone","rock_boulder_dry")
	bind_set(cover,"bark","bark_willow_02")
	bind_set(cover,"timber","wood_table_001")

# One byte per tile. Bilinear filtering gives the shader a continuous
# transition at every path, including corners and custom city layouts.
static func court_mask(ground,outer: String,royal := true) -> Texture2D:
	var edge:=Image.create(ground.size.x,ground.size.y,false,Image.FORMAT_R8)
	edge.fill(Color.BLACK)
	for cell in ground.tiles:
		if ground.surface(cell)==outer:
			edge.set_pixel(cell.x,cell.y,Color.WHITE)
	if royal:
		preload("res://assets/rampart.gd").court_beds(edge)
	return ImageTexture.create_from_image(edge)

func apply(mat: ShaderMaterial,area: String,ground) -> void:
	var road := "rocky_trail_02"
	var bed := "grass_path_2"
	match area:
		"royalia","sylvan","arcana":
			road="cobblestone_floor_08"
			mat.set_shader_parameter("court_margin",court_mask(ground,"stone" if area=="arcana" else "grass",area=="royalia"))
			if area=="sylvan":
				bed="forest_ground_04"
			elif area=="arcana":
				bed="cobblestone_floor_03"
			bind_set(mat,"plank","old_planks_02")
			bind_set(mat,"wall","castle_wall_slates")
		"greenmarch","elfwood","shadowmoor": bed="forest_ground_04"
		"sands":
			road="cobblestone_floor_03"
			bed="aerial_beach_01"
		"frostvalley": bed="snow_02"
		"cave":
			road="rock_boulder_dry"
			bed="rocky_terrain_03"
		"tower","wasteland":
			road="cobblestone_floor_03"
			bed="rocky_terrain_03"
	bind_set(mat,"road",road)
	bind_set(mat,"bed",bed)
	mask.convert(Image.FORMAT_R8)
	mask.generate_mipmaps()
	mat.set_shader_parameter("contact",ImageTexture.create_from_image(mask))
	mat.set_shader_parameter("span",span)

# Bake soft contact under scenery in map space. One lookup regardless of prop count.
func imprint(part: String,p: Vector3,s: float,parent: Node3D,area: String) -> void:
	var radius := .0
	match part:
		"short","straw","pebble","frost","coral": return
		"turf","rush","moor": radius=.44
		"wheat": radius=.51
		"orchid","wild","glow","poppy","heather","sun","fern": radius=.42
		"shop","well","spire","spring": radius=1.98
		"coral_fan","lilies": radius=.49
		_ when part in GEODES: radius=.68
		"hurdle","sill": radius=.61
		"ruin","arch":
			for side in [-1.,1.]:
				stamp(p+Vector3.RIGHT*side*1.62*s,1.52*s)
			return
		"bush","berry","gorse","beacon","fence": radius=.86
		"slate","rubble","basalt","shell","snowcap": radius=1.13
		_: radius=1.43
	if p.y<.61:
		stamp(p,radius*s)
	if part in ["beacon","plinth","shop","spring","brazier"] or part in GEODES:
		var light := OmniLight3D.new()
		light.position=p+Vector3.UP*s*(1.76 if part=="beacon" else (2.5 if part=="plinth" else 1.56))
		if part=="beacon":
			light.position.x+=.36*s
		if part=="shop":
			light.position.z+=.27
		light.light_color=Color({"arcana":"80b6ff","sands":"40fffa","tower":"b98bff","sylvan":"aaffa1","wasteland":"ff571e"}.get(area,"ffac54"))
		if part=="spring":
			light.light_color=Color("61dbfa")
		if part=="brazier":
			light.position=p+Vector3.UP*1.16
			light.light_color=Color("ff822c")
		light.omni_range=3.65*s
		light.light_energy=.59 if area not in ["wasteland","shadowmoor","tower","cave"] else 1.96
		if part in GEODES:
			light.position=p+Vector3.UP*.61*s
			light.omni_range=2.19*s
			light.light_color=Color(GEODES[part][2])
			light.light_energy=1.07
		light.light_specular=.48
		light.distance_fade_enabled=true
		light.distance_fade_begin=29.
		light.distance_fade_length=5.
		parent.add_child(light)

func stamp(p: Vector3,r: float) -> void:
	var w := clampi(roundi(r*DENSITY),2,15)
	if not stamps.has(w):
		var stamp_image := Image.create(2*w+1,2*w+1,false,Image.FORMAT_RGBA8)
		for y in 2*w+1:
			for x in 2*w+1:
				var u := Vector2(x-w,y-w).length()/w
				stamp_image.set_pixel(x,y,Color(0.,0.,0.,(.24 if w<4 else .73)*(1.-smoothstep(.0,1.,u))))
		stamps[w]=stamp_image
	var corner := Vector2i((Vector2(p.x,-p.z)*DENSITY).floor())-Vector2i(w,w)
	mask.blend_rect(stamps[w],Rect2i(0,0,2*w+1,2*w+1),corner)
