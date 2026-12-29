extends SceneTree
# Render the exported GLBs, not the source geometry.
const SET := ["sentinel","sunblade","cragbull","lastiara","archer"]
const NAMES := ["狮门巡守","日轮短剑","岩角牛","拉丝媞雅拉","阿卡狄亚弓手"]
const KINDS := ["ROYAL GUARD","SUNBLADE","CRAG BULL","LASTIARA","ARCADIAN ARCHER"]
var stage := Node3D.new()
var layer := CanvasLayer.new()
var models := []
var faces := []
var font := SystemFont.new()
var output := "/tmp/field_proofs"
var width := 1600
var height := 1000
var accent := Color("e8c078")

func _initialize():
	run.call_deferred()

func label(t: String,x: int,y: int,sz: int,c: Color,box := 0):
	var l := Label.new()
	l.text = t
	l.position = Vector2(x,y)
	l.add_theme_font_override("font",font)
	l.add_theme_font_size_override("font_size",sz)
	l.add_theme_color_override("font_color",c)
	if box:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size.x = box
	layer.add_child(l)

func line(x,y,w,h,c):
	var p := ColorRect.new()
	p.position = Vector2(x,y)
	p.size = Vector2(w,h)
	p.color = c
	layer.add_child(p)

func light(rot,power,shade,shadows=false):
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = rot
	sun.light_energy = power
	sun.light_color = Color(shade)
	sun.shadow_enabled = shadows
	sun.directional_shadow_max_distance = 20
	root.add_child(sun)

func pedestal(x,y,r):
	for i in 3:
		var base := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = r*(1.0-i*.025)
		mesh.bottom_radius = mesh.top_radius
		mesh.height = [.064,.012,.042][i]
		mesh.radial_segments = 48
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(["132731","b38d52","304653"][i])
		mesh.material = mat
		base.mesh = mesh
		stage.add_child(base)
		base.position = Vector3(x,y+[-.086,-.048,-.021][i],0)

func show_model(index,x,y,yaw,scale_factor,top=false):
	var actor = models[index].duplicate()
	stage.add_child(actor)
	actor.scale = Vector3.ONE*scale_factor
	actor.rotation_degrees.y = yaw
	actor.position = Vector3(x,y,0)
	if index==1:
		actor.position.y+=.19*scale_factor
		actor.rotation_degrees.z = -14
		actor.position.x-=.071*scale_factor
	if top:
		var pivot := Node3D.new()
		stage.add_child(pivot)
		pivot.position = Vector3(x,y+.76,0)
		actor.reparent(pivot)
		pivot.rotation_degrees.x = 40
	return actor

func plate(i):
	for n in stage.get_children():n.free()
	for n in layer.get_children():n.free()
	var white := Color("f5f3e7")
	var soft := Color("9eb9c2")
	var edge := Color("59808c77")
	line(65,56,46,3,accent)
	label("RELIQUIA     /     FIELD COLLECTION     +     01",130,39,20,accent)
	line(65,172,1470,1,edge)
	line(65,908,1470,1,edge)
	label("遗迹传说     /     王都与原野",65,931,21,soft)
	label("LOW POLY     ·     GLB     /     STATIC",1190,931,20,soft,345)
	if i<0:
		label("王都与原野    ·    造型对照",62,73,52,white)
		label("01    —    05      /      同一比例",1145,95,23,accent,390)
		var order := [0,1,3,4,2]
		var xs := [-1.84,-1.11,-.492,.356,1.553]
		for j in 5:
			var k: int = order[j]
			var x: float = xs[j]
			var px := int(x*333.33+800)
			pedestal(x,.22,[.335,.186,.32,.336,.664][j])
			show_model(k,x,.22,[13,0,10,-10,-4][j],.697)
			label(NAMES[k],px-120,811,26,white,240)
			label("%04d TRI"%faces[k],px-120,852,16,accent,240)
	else:
		label(NAMES[i],62,73,54,white)
		label("%02d   /   "%(i+1)+KINDS[i],1025,63,24,accent,510)
		label("%d 个三角面    ·    顶点色    ·    1 个材质"%faces[i],1025,108,20,soft,510)
		var k := .87
		if i==1:k=1.78
		if i==2:k=.435
		for j in 3:
			var x := [-1.56,0.,1.56][j] as float
			var px := int(x*333.33+800)
			if j<2:pedestal(x,.24 if i==2 else .16,.65 if i==2 else .53)
			var y := .31 if i==2 else .16
			if i==2 and j<2:y=.24
			var angle: float = [[18,156,-20],[0,145,38],[-17,144,5],[17,158,-15],[-14,155,-19]][i][j]
			show_model(i,x,y,angle,k if j<2 else (.54 if i==2 else k*.87),j==2)
			label(["01    正面斜视","02    背面斜视","03    游戏俯视   52°"][j],px-200,839,23,white,400)
		line(541,234,1,570,edge)
		line(1061,234,1,570,edge)

func run():
	DirAccess.make_dir_recursive_absolute(output)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(width,height)
	root.msaa_3d = Viewport.MSAA_4X
	font.font_names = ["Noto Sans CJK SC","Microsoft YaHei"]
	var rect := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(5,3.2)
	rect.mesh = quad
	rect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rect.position = Vector3(0,.91,0)-Vector3(0,sin(deg_to_rad(12)),cos(deg_to_rad(12)))*4
	rect.rotation_degrees.x = -12
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """shader_type spatial; render_mode unshaded,cull_disabled;
	void fragment(){
		vec2 p = UV - vec2(.5,.5);
		float k = exp(-3.8*dot(p*vec2(.76,1.34),p*vec2(.76,1.34)));
		vec3 sky=mix(vec3(.026,.064,.10),vec3(.165,.254,.298),k);
		ALBEDO=sky+(.5-fract(sin(dot(FRAGCOORD.xy,vec2(43.11,7.37)))*17135.))*.009;
	}"""
	rect.material_override = mat
	root.add_child(rect)
	root.add_child(stage)
	root.add_child(layer)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size=3
	cam.position = Vector3(0,.91,0)+Vector3(0,sin(deg_to_rad(12)),cos(deg_to_rad(12)))*8
	cam.rotation_degrees.x = -12
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e2eeff")
	env.ambient_light_energy = .68
	cam.environment = env
	light(Vector3(-33,-36,0),.71,"ffefdb",true)
	light(Vector3(-28,135,0),1.15,"b7defd")
	light(Vector3(-3,26,0),.31,"e8efff")
	for key in SET:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var path := ProjectSettings.globalize_path("res://../../art/3d/field/"+key+".glb").simplify_path()
		if doc.append_from_file(path,state)!=OK:
			quit(1)
			return
		var node := doc.generate_scene(state)
		models.append(node)
		var child = node.find_children("*","MeshInstance3D",true,false)[0]
		faces.append(child.mesh.get_faces().size()/3)
	for i in range(-1,5):
		plate(i)
		for j in 2:await RenderingServer.frame_post_draw
		var path := output.path_join(("collection" if i<0 else SET[i])+".png")
		if root.get_texture().get_image().save_png(path)!=OK:
			quit(1)
			return
		print(path)
	for m in models:m.free()
	quit()
