extends TextureRect
## The field miniature is indexed once per item family. Only its transform,
## camera and light are local to the tooltip. No change to inventory state.
const Loot=preload("res://assets/ground_loot.gd")
const Comfort=preload("res://ui/comfort.gd")
var stage:=SubViewport.new()
var pivot:=Node3D.new()
var age:=0.

func setup(tpl:int,tint:Color,info:Dictionary={}) -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	custom_minimum_size=Vector2(128,128)
	expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stage.size=Vector2i(256,256)
	stage.transparent_bg=true
	stage.own_world_3d=true
	stage.gui_disable_input=true
	stage.msaa_3d=Viewport.MSAA_2X
	stage.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(stage)
	stage.add_child(pivot)
	var piece:=Loot.make(tpl,info)
	var bounds:=piece.mesh.get_aabb()
	piece.transform=Transform3D(Basis.IDENTITY,-bounds.get_center())
	pivot.add_child(piece)
	pivot.rotation.y=-.31
	var cam:=Camera3D.new()
	stage.add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=maxf(.1,bounds.size.length()*1.07)
	cam.position=Vector3(0,.47,2.8)
	cam.look_at_from_position(cam.position,Vector3.ZERO)
	cam.environment=Environment.new()
	cam.environment.background_mode=Environment.BG_COLOR
	cam.environment.background_color=Color.TRANSPARENT
	cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color=Color("ebefff")
	cam.environment.ambient_light_energy=.72
	for side in [-1,1]:
		var light:=DirectionalLight3D.new()
		stage.add_child(light)
		light.rotation_degrees=Vector3(-32,31 if side==1 else -135,0)
		light.light_energy=1.42 if side==1 else 1.05
		light.light_color=Color("fff3d6") if side==1 else tint
	texture=stage.get_texture()

func _process(delta:float) -> void:
	if Comfort.reduced or not is_visible_in_tree():
		return
	age+=delta
	if age>=.033:
		pivot.rotation.y+=minf(age,.10)*1.28
		age=0.
		stage.render_target_update_mode=SubViewport.UPDATE_ONCE
