extends SceneTree
## Run with Godot 4.4.1 --path next/src/client --script <absolute path to this file>.
## Optional arguments after -- are the model directory and the destination PNG.
const Catalogue = preload("res://ui/item_catalogue.gd")
const SIZE := Catalogue.CELL * 4
var stage := Node3D.new()
var camera := Camera3D.new()
var display := SubViewport.new()

func _initialize():
	bake.call_deferred()

# Studio reflections, sky edge and a warm bounce across the base. Screen-space
# lights are only used for baking, so the live client samples one atlas region.
const STUDIO = """shader_type spatial;
render_mode unshaded;
uniform float metal;
uniform float glass;
void fragment(){
	vec3 n = normalize(NORMAL);
	vec2 p = SCREEN_UV-0.5;
	vec3 c = COLOR.rgb;
	// Preserve the bevels of blackened blades after downsampling.
	c += vec3(.15,.20,.29)*metal*(1.-smoothstep(.08,.21,c.r));
	float key = max(0.,dot(n,normalize(vec3(-0.55,0.76,0.65))));
	float fill = max(0.,dot(n,normalize(vec3(0.66,-0.48,0.62))));
	float edge = pow(1.-clamp(n.z,0.,1.),2.);
	float highlight = pow(max(0.,dot(n,normalize(vec3(-0.38,0.42,0.86)))),39.);
	float band = n.y+0.31*n.x-0.52*p.y-0.25*p.x;
	float sheen = 1.-smoothstep(.0,.19,abs(band-.35));
	float lower = 1.-smoothstep(.0,.13,abs(band+.51));
	vec3 light = vec3(.12,.13,.18)+key*vec3(1.3,1.19,1.14)+fill*vec3(.33,.36,.44);
	vec3 base = c*light*(1.03-p.y*.55);
	base += (.16+c)*vec3(.85,.95,1.)*edge*(.38+metal*.6+glass*.35);
	base += (.055+metal*.94+glass*.23)*(.17+.89*c)*(sheen+.65*lower);
	base += (metal*.85+glass*.68+.14)*vec3(1.,.99,.89)*highlight;
	base += glass*c*(.04+.76*(1.-smoothstep(.0,.37,length(p-vec2(.04,.21)))));
	base *= vec3(1.,.98,.97);
	ALBEDO = pow(max(vec3(0.),base),vec3(1.12));
}
"""
var studio := Shader.new()
var paint := {}

func coat(model: Node3D):
	for node in model.find_children("*","MeshInstance3D",true,false):
		for i in node.mesh.get_surface_count():
			var part: StandardMaterial3D = node.mesh.surface_get_material(i)
			var name := part.resource_name
			if not paint.has(name):
				var finish := ShaderMaterial.new()
				finish.shader = studio
				finish.set_shader_parameter("metal",part.metallic)
				finish.set_shader_parameter("glass",1. if name in ["glass","gem"] else 0.)
				paint[name] = finish
			node.set_surface_override_material(i,paint[name])

func pose(key: int) -> Vector3:
	match key:
		1,21,1090001: return Vector3(5,-10,137)
		2,1074040: return Vector3(4,-7,-34)
		22: return Vector3(10,21,-29)
		23: return Vector3(5,-11,-39)
		3,4,6: return Vector3(4,-16,-38)
		5: return Vector3(8,17,-25)
		11,16,62,1075135: return Vector3(7,-19,8)
		12: return Vector3(13,-19,-23)
		13: return Vector3(15,7,-16)
		14: return Vector3(20,12,-11)
		15,33,43: return Vector3(10,-19,-26)
		53: return Vector3(-12,26,13)
		78: return Vector3(6,25,-5)
		31,41,51: return Vector3(14,-33,-4)
		34,44,54: return Vector3(11,-16,-7)
		35,45,55: return Vector3(18,55,-7)
		1071001: return Vector3(11,67,1)
		1072001: return Vector3(6,-74,22)
		1073022: return Vector3(15,-68,-9)
		61: return Vector3(23,-23,24)
		63,64,76: return Vector3(6,-18,-13)
		65: return Vector3(4,-7,0)
		2000010,2000012: return Vector3(8,-15,-20)
	if key>=2200000 and key<2300000: return Vector3(16,19,9.0*(key%10-3)-8)
	if key>=2100000 or key==2000050: return Vector3(10,-6,0)
	return Vector3(12,-16,-5)

func bounds(model: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for node in model.find_children("*","MeshInstance3D",true,false):
		var vertices: PackedVector3Array = node.mesh.get_faces()
		for vertex in vertices:
			var world: Vector3 = node.global_transform*vertex
			if first:
				box = AABB(world,Vector3.ZERO)
				first = false
			else:
				box = box.expand(world)
	return box

func bake():
	var folder := ProjectSettings.globalize_path("res://../../").simplify_path()
	var models := folder.path_join("models/items")
	var output := folder.path_join(Catalogue.SHEET)
	var args := OS.get_cmdline_user_args()
	if args.size()>=2:
		models = args[0]
		output = args[1]
	display.size = Vector2i(SIZE,SIZE)
	display.transparent_bg = true
	display.own_world_3d = true
	display.msaa_3d = Viewport.MSAA_4X
	root.add_child(display)
	display.add_child(stage)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	stage.add_child(camera)
	studio.code = STUDIO
	var n := Catalogue.COLS
	var cell := Catalogue.CELL
	var sheet := Image.create(cell*n,cell*ceili(Catalogue.KEYS.size()/float(n)),false,Image.FORMAT_RGBA8)
	for key in Catalogue.KEYS:
		var name := ("gear." if key<1000 else "item.")+str(key)
		var gltf := GLTFDocument.new()
		var state := GLTFState.new()
		if gltf.append_from_file(models.path_join(name+".glb"),state)!=OK:
			push_error("Missing model "+name)
			quit(1)
			return
		var model := gltf.generate_scene(state) as Node3D
		stage.add_child(model)
		model.rotation_order = EULER_ORDER_ZXY
		model.rotation_degrees = pose(key)
		# A register of narrow shafts can disappear entirely on a 32 px tile.
		if key in [1,4,5,6,21,1090001]:
			model.scale.x = 1.52 if key in [1,1090001] else 1.23
		if key in [2,22,23,1074040]:
			model.scale.x = 1.64
		coat(model)
		var box := bounds(model)
		camera.position = box.get_center()+Vector3.BACK*5.
		camera.size = maxf(box.size.x,box.size.y)*1.1
		if key>=2100001 and key<=2100013:
			camera.size *= [1.,1.25,1.11,1.][key%10]
		display.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var shot := display.get_texture().get_image()
		model.free()
		shot.convert(Image.FORMAT_RGBA8)
		shot.fix_alpha_edges()
		shot.resize(cell,cell,Image.INTERPOLATE_LANCZOS)
		shot.fix_alpha_edges()
		var used := shot.get_used_rect()
		if used.size.x<4 or used.size.y<4:
			push_error("Empty portrait "+name)
			quit(1)
			return
		sheet.blit_rect(shot,Rect2i(0,0,cell,cell),Catalogue.cells[key].position)
	if sheet.save_png(output)!=OK:
		quit(1)
		return
	print("CATALOGUE PASS ",Catalogue.KEYS.size()," portraits ",sheet.get_size())
	quit()
