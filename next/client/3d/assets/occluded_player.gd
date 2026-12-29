extends SubViewport
## Capture just the local player's lit meshes. The second camera shares the
## live rig and materials, so swapping gear and attacking never need a copy.
var observer:=Camera3D.new()
var plate:=MeshInstance3D.new()
var ink:=ShaderMaterial.new()

func setup(eye: Camera3D,player_layer: int,presentation_layer: int) -> void:
	gui_disable_input=true
	transparent_bg=true
	render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(observer)
	observer.cull_mask=player_layer
	observer.environment=Environment.new()
	observer.environment.background_mode=Environment.BG_CLEAR_COLOR
	observer.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	observer.environment.ambient_light_color=Color("b4d8fc")
	observer.environment.ambient_light_energy=.79
	plate.layers=presentation_layer
	plate.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plate.mesh=QuadMesh.new()
	plate.mesh.size=Vector2(2.,2.)
	ink.shader=preload("res://assets/occluded_player.gdshader")
	ink.render_priority=-125
	ink.set_shader_parameter("portrait",get_texture())
	plate.material_override=ink
	plate.visible=false
	eye.add_child(plate)
	plate.position.z=-1.

func update_view(eye: Camera3D,at: Vector3,small: bool,contact:=0.) -> void:
	var resolution:=Vector2i(128,128) if small else Vector2i(256,256)
	if size!=resolution:
		size=resolution
	var depth: float=-eye.to_local(at).z
	# Match the world camera's central four metres, independently of zoom.
	var aperture:=2.05/maxf(depth,1.)
	var height:=aperture/tan(deg_to_rad(eye.fov)*.5)
	var aspect:=eye.get_viewport().get_visible_rect().size.aspect()
	observer.global_transform=eye.global_transform
	observer.set_perspective(rad_to_deg(2.*atan(aperture)),eye.near,eye.far)
	ink.set_shader_parameter("extent",Vector2(height/aspect,height))
	ink.set_shader_parameter("foot",at)
	ink.set_shader_parameter("contact",contact)
	plate.visible=true
	render_target_update_mode=SubViewport.UPDATE_ALWAYS

func hide_view() -> void:
	plate.visible=false
	render_target_update_mode=SubViewport.UPDATE_DISABLED
