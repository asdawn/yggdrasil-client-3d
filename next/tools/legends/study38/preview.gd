extends SceneTree
## Godot 4.4.1. Use a clean --path. See README for the positional arguments.
var args := OS.get_cmdline_user_args()
var sources: Array[Node3D] = []
var font := SystemFont.new()
var tri_counts := []
var failed := false
var controller_path := ""

func _initialize():
	run.call_deferred()

func run():
	if args.size()<2:
		push_error("Expected the original 38.glb and the output directory")
		quit(1)
		return
	print("GPU ",RenderingServer.get_video_adapter_name(), "  ",RenderingServer.get_current_rendering_method())
	controller_path = args[0].get_base_dir().path_join("../../client/3d/assets/humanoid.gd").simplify_path()
	font.font_names = PackedStringArray(["Noto Sans CJK SC","DejaVu Sans"])
	for i in range(-1,3):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var path := args[0] if i<0 else args[1].path_join("Study38_L%d.glb"%i)
		if doc.append_from_file(path,state)!=OK:
			push_error(path)
			quit(1)
			return
		var visual := doc.generate_scene(state)
		sources.append(visual)
		if i>=0:
			var mesh = visual.find_children("*","MeshInstance3D",true,false)[0].mesh
			tri_counts.append(mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3)
	if args.size()>2 and args[2]=="bench":
		await bench()
	else:
		await sheet()
	for model in sources:
		model.free()
	quit(1 if failed else 0)

func light(stage,cam):
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("243348")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("f1f5ff")
	env.ambient_light_energy = .57
	cam.environment = env
	for item in [[-36,-34,"fff1de",.86],[-26,141,"a0deff",1.20],[12,38,"afd8ff",.25]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(item[0],item[1],0)
		sun.light_color = Color(item[2])
		sun.light_energy = item[3]
		stage.add_child(sun)

func label(text,x,y,size,color):
	var node := Label.new()
	node.text = text
	node.position = Vector2(x,y)
	node.add_theme_font_override("font",font)
	node.add_theme_font_size_override("font_size",size)
	node.add_theme_color_override("font_color",Color(color))
	root.add_child(node)

func frame(index,rect,zoom,center,turn,action=""):
	var stage := SubViewport.new()
	stage.size = rect.size
	stage.own_world_3d = true
	stage.msaa_3d = Viewport.MSAA_4X
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(stage)
	var image := TextureRect.new()
	image.texture = stage.get_texture()
	image.position = rect.position
	root.add_child(image)
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.set_orthogonal(zoom,.1,20)
	cam.position = Vector3(0,center,4)
	light(stage,cam)
	var instance := sources[index].duplicate()
	stage.add_child(instance)
	instance.rotation_degrees.y = turn
	if action!="":
		var controller = load(controller_path).new()
		var sk = instance.find_children("*","Skeleton3D",true,false)[0]
		controller.bind(sk,[],"mage",1.)
		controller.play(action)
		for j in (4 if action=="hurt" else 12):
			controller.advance(.033)
			controller.pose(sk)
		# This model holds its wand in the left hand. The standard mage
		# controller locks the right wrist to a staff; let it follow its elbow.
		var free_hand = controller.socket.Hand_R
		sk.set_bone_pose_rotation(free_hand,sk.get_bone_rest(free_hand).basis.get_rotation_quaternion())

func panel():
	for child in root.get_children():
		child.free()
	var bg := ColorRect.new()
	bg.size = Vector2(1600,1000)
	bg.color = Color("101c2c")
	root.add_child(bg)

func save_png(file):
	for j in 4:
		await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	if im==null or im.is_empty() or im.save_png(args[1].path_join(file))!=OK:
		push_error("Capture failed")
		failed = true
		return
	print("Saved ",file," ",im.get_size())

func sheet():
	root.size = Vector2i(1600,1000)
	panel()
	label("38    /    MATERIAL STUDY",28,15,26,"f9e3ab")
	label("GODOT   4.4.1      •      MATCHED LIGHTING",1140,23,18,"a2c2db")
	for i in 2:
		var x := 24+i*779
		label(["原始模型    /    Sculpt 04","材质样板    /    LOD 0"][i],x,68,23,"f3f7ff")
		frame(i,Rect2i(x,115,414,846),2.055,.89,1)
		frame(i,Rect2i(x+420,115,347,417),.53,1.545,-12)
		frame(i,Rect2i(x+420,538,347,423),.700,1.015,18)
	await save_png("comparison.png")
	panel()
	label("38    /    LEVELS OF DETAIL",28,15,26,"f9e3ab")
	for i in 3:
		var x := 25+i*520
		label("LOD %d     /     %d triangles     /     %d px" % [i,tri_counts[i],2048>>i],x,64,20,"def1ff")
		frame(i+1,Rect2i(x,112,507,659),1.927,.89,-25)
		frame(i+1,Rect2i(x,778,247,199),1.93,.89,154)
		frame(i+1,Rect2i(x+254,778,253,199),1.93,.89,50)
	await save_png("levels.png")
	if FileAccess.file_exists(controller_path):
		panel()
		label("38    /    RIG CHECK     •     LOD 1",28,15,26,"f9e3ab")
		for i in 8:
			var action = ["idle","walk","run","attack","skill","hurt","death","run"][i]
			var x = 20+391*(i%4)
			var y = 78+451*(i/4)
			label(["待机","行走","奔跑","攻击","施法","受击","倒地","奔跑 · 背面"][i],x,y,20,"def1ff")
			frame(2,Rect2i(x,y+38,383,401),2.18,.89 if i!=6 else .42,[0,-50,60,-32,25,12,55,148][i],action)
		await save_png("poses.png")

func bench():
	root.size = Vector2i(1280,720)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.set_perspective(35,.1,75)
	camera.rotation_degrees = Vector3(-41.5,45,0)
	camera.position = camera.basis.z*19.0 + Vector3.UP*.87
	light(root,camera)
	for index in [0,1,2,3,3,2,1,0,2,0,3,1]:
		var group := Node3D.new()
		root.add_child(group)
		for k in 20:
			var body := sources[index].duplicate()
			group.add_child(body)
			body.position = camera.basis.x*((k%5-2)*2.08) + Vector3(1,0,1).normalized()*((int(k/5)-1.5)*2.20)
		for j in 30:
			await RenderingServer.frame_post_draw
		var samples := PackedFloat64Array()
		var start := Time.get_ticks_usec()
		var prev := start
		for j in 120:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			samples.append((now-prev)/1000.)
			prev = now
		samples.sort()
		print("20 instances   ",["source","LOD0","LOD1","LOD2"][index],"   ",root.size,"   fps=%.1f  median=%.2fms  p95=%.2fms"%[120000000./(prev-start),samples[60],samples[113]],"  draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"  primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		group.free()
