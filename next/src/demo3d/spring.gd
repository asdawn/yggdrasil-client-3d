extends "res://sculpt.gd"
## The main camera stays locked. An upside-down view from beneath the pond
## supplies the sky and the live silhouettes, including the moving characters.
const LEVEL:=-.113
const REFLECTION_LAYER:=2
var mirror:SubViewport
var camera:Camera3D
var water:MeshInstance3D
var waves:=ShaderMaterial.new()
var lantern_light:=OmniLight3D.new()
var leaves:Array[MeshInstance3D]=[]
var drops:=PackedVector4Array()
var sky_mat:=ShaderMaterial.new()
const LANDINGS:=[Vector3(5.11,LEVEL,2.73),Vector3(7.53,LEVEL,2.06),Vector3(3.48,LEVEL,3.57)]

func build(root:Node3D,shore:Callable,grain:Texture2D):
	# Rows follow the terrain samples exactly. UV.y is the distance from shore
	# in world units, so a change of bank shape also moves the foam.
	var uv:=PackedVector2Array()
	var vertices:=PackedVector3Array()
	var indices:=PackedInt32Array()
	const ROWS:=72
	for x_index in 85:
		var x:float=-4.+.25*x_index
		var coast:float=shore.call(x)
		for j in ROWS:
			var d:float=(j-2)*.111
			var i:=vertices.size()
			vertices.append(Vector3(x,LEVEL,coast+d))
			uv.append(Vector2(x,d))
			if j>0 and x_index>0:
				indices.append_array(PackedInt32Array([i-ROWS-1,i-1,i,i-ROWS-1,i,i-ROWS]))
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_INDEX]=indices
	var plane:=ArrayMesh.new()
	plane.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	waves.shader=preload("res://water.gdshader")
	waves.set_shader_parameter("grain",grain)
	sky_mat.shader=preload("res://evening.gdshader")
	sky_mat.set_shader_parameter("grain",grain)
	water=MeshInstance3D.new()
	water.name="Blackthorn spring"
	water.mesh=plane
	water.material_override=waves
	water.extra_cull_margin=.1
	water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(water)
	shore_light(root,Vector3(6.28,0,shore.call(6.28)))
	leaf_fall(root)
	update(0.)

func shore_light(root:Node3D,p:Vector3):
	# An old iron lantern stands a little way out from the bank.
	var wood:=Color("513820")
	var iron:=Color("292222")
	var cap:=Color("85623c")
	var stand:=p-Z*.06
	cone(stand-Y*.49,.117,.098,1.523,wood,10)
	for h in [.096,.908,1.008]:
		cone(stand+Y*h,.112,.112,.055,iron,10)
	var eye:=stand+Y*1.081
	cone(eye,.197,.156,.064,cap,8)
	cone(eye+Y*.394,.224,.032,.173,iron,8)
	cone(eye+Y*.522,.056,.051,.084,cap,8)
	for i in 6:
		var a:=TAU*i/6.
		var q:=eye+Vector3(cos(a)*.144,.05,sin(a)*.144)
		rod(q,q+Y*.36,.016,.014,iron)
	var post:=bake(root,"Lantern post")
	post.layers|=REFLECTION_LAYER
	cone(eye+Y*.056,.129,.145,.341,Color("ffe096"),6)
	var glass:=StandardMaterial3D.new()
	glass.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.vertex_color_use_as_albedo=true
	var lantern:=bake(root,"Lantern glass",glass)
	lantern.layers|=REFLECTION_LAYER
	lantern.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lantern_light.light_color=Color("ff9237")
	lantern_light.omni_range=3.46
	lantern_light.position=eye+Y*.209
	root.add_child(lantern_light)

func reflect_scene(root:Node3D,view:Camera3D,actors:Array):
	for actor in actors:
		for instance in actor.find_children("*","MeshInstance3D",true,false):
			instance.layers|=REFLECTION_LAYER
	mirror=SubViewport.new()
	mirror.name="Reflected sky and actors"
	mirror.size=Vector2i(832,468)
	mirror.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	mirror.handle_input_locally=false
	mirror.gui_disable_input=true
	root.add_child(mirror)
	camera=Camera3D.new()
	camera.cull_mask=REFLECTION_LAYER
	camera.keep_aspect=view.keep_aspect
	camera.fov=view.fov
	camera.far=view.far
	# A procedural evening sky fills unoccupied pixels of the mirror.
	var sky:=Sky.new()
	sky.sky_material=sky_mat
	sky.radiance_size=Sky.RADIANCE_SIZE_32
	var env:Environment=root.env.duplicate()
	env.background_mode=Environment.BG_SKY
	env.sky=sky
	env.fog_enabled=false
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	camera.environment=env
	mirror.add_child(camera)
	var forward:=-view.global_basis.z
	forward.y=-forward.y
	camera.global_position=view.global_position
	camera.global_position.y=2.*LEVEL-view.global_position.y
	camera.look_at(camera.global_position+forward)
	waves.set_shader_parameter("reflected_view",mirror.get_texture())

func leaf_fall(root:Node3D):
	rng.seed=425
	# A few leaves spiral out of the canopy. The first three touch water.
	for i in 16:
		var tint:Color=pick([Color("bd6927"),Color("b6913e"),Color("8f3616")])
		for d in [-1.,1.]:
			tri(-X*.119,Z*d*.061+Y*.027,X*.11,tint)
		var leaf:=bake(root,"Drifting oak leaf")
		leaf.layers|=REFLECTION_LAYER
		leaf.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		leaves.append(leaf)
	drops.resize(LANDINGS.size())

func update(t:float):
	for i in leaves.size():
		var leaf:=leaves[i]
		var lands_on_water:=i<drops.size()
		var period:=8.1+.387*(i%4)
		var phase:=fmod(t+5.96+i*2.651,period)
		var after:=phase-period*.72
		var k:=minf(1.,phase/(period*.72))
		var end:=Vector3(-8.52+fmod(i*4.473,15.64),.089,-4.33+fmod(i*1.229,5.13))
		if lands_on_water:
			end=LANDINGS[i]
			drops[i]=Vector4(end.x,end.z,after,0.)
		var remaining:=1.-k
		leaf.position=end+Vector3(-2.19*remaining+.441*sin(phase*2.+i)*sqrt(remaining),4.8*remaining,.366*remaining*cos(phase*2.4))
		leaf.rotation=Vector3(remaining*sin(phase*4.),1.24*minf(phase,period*.72),remaining*phase*4.7)
		if lands_on_water and after>0.:
			leaf.position+=Vector3(.173*after,.022+.016*sin(4.*t+i),.082*after)
			leaf.rotation.y+=.15*after
		leaf.scale=Vector3.ONE*(1.-smoothstep(period-.782,period,phase))*smoothstep(0.,.632,phase)
	lantern_light.light_energy=2.11+.123*sin(11.6*t)+.072*sin(18.9*t)
	waves.set_shader_parameter("impacts",drops)
	waves.set_shader_parameter("seconds",t)
