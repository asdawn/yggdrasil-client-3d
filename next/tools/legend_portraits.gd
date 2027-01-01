extends SceneTree
## Render at the same scale and with the same skinned layers as the field.
func _initialize():
	render.call_deferred()

func render():
	var library=load("res://assets/library.gd").new()
	var vp=SubViewport.new()
	vp.size=Vector2i(704,1152)
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	vp.msaa_3d=Viewport.MSAA_4X
	vp.own_world_3d=true
	root.add_child(vp)
	var cam=Camera3D.new()
	vp.add_child(cam)
	cam.environment=Environment.new()
	cam.environment.background_mode=Environment.BG_COLOR
	cam.environment.background_color=Color("111726")
	cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color=Color("d5e1fb")
	cam.environment.ambient_light_energy=.52
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=1.16
	cam.position=Vector3(0,1.49,4)
	cam.look_at(Vector3(0,1.408,0))
	for setup in [[-36,-31,"ffead3",.88],[-21,145,"9adcff",1.55],[-19,62,"efcec6",.34]]:
		var lamp=DirectionalLight3D.new()
		vp.add_child(lamp)
		lamp.rotation_degrees=Vector3(setup[0],setup[1],0)
		lamp.light_color=Color(setup[2])
		lamp.light_energy=setup[3]
	var bg=MeshInstance3D.new()
	bg.mesh=QuadMesh.new()
	bg.mesh.size=Vector2(1,1.5)
	bg.position=Vector3(0,1.38,-1)
	vp.add_child(bg)
	var mat=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code="""
shader_type spatial;
render_mode unshaded,cull_disabled;
uniform vec3 accent:source_color;
void fragment(){
	vec2 p=(SCREEN_UV-vec2(.5,.32))*vec2(.61111,1.);
	float r=length(p);
	float a=atan(p.y,p.x);
	float f=min(abs(r-.250),abs(r-.285));
	float rings=1.-smoothstep(.0002,.0013,f);
	float ray=abs(sin(a*32.));
	float gild=(1.-smoothstep(.02,.105,ray))*(1.-smoothstep(.006,.017,abs(r-.267)));
	float star=pow(max(cos(a*8.),0.),18.)*exp(-abs(r-.28)*45.);
	float dust=fract(sin(dot(floor(SCREEN_UV*vec2(309.,502.)),vec2(12.9898,78.233)))*43758.5);
	vec3 base=vec3(.004,.007,.018)+accent*(.32*exp(-r*5.2)+.009*dust);
	ALBEDO=base+(accent*.7+vec3(.37,.24,.09))*(rings*.36+gild*.35+star*.6+step(.999,dust)*.3);
}
"""
	bg.material_override=mat
	for id in [16,35,38,39]:
		if id!=16:
			cam.size=1.04 if id==38 else .94
			var focus:=1.324 if id==38 else 1.294
			cam.position.y=focus+.072
			cam.look_at(Vector3(0,focus,0))
		var model=library.make(library.player_key({16:90,35:2,38:4,39:4}[id],2,id))
		vp.add_child(model)
		model.rotation.y={16:.257,35:-.27,38:.23,39:-.22}[id]
		mat.set_shader_parameter("accent",Color({16:"da905a",35:"76bffd",38:"30ebde",39:"dc8ce0"}[id]))
		model.set_weapon({16:1090001,35:1003001,38:1004001,39:1004001}[id])
		if id!=16:
			for slot in range(3,8):
				model.dress(slot,0)
			load("res://assets/legend_style.gd").apply(model,id)
		model._process(.01)
		model.set_process(false)
		for f in 4:await process_frame
		await RenderingServer.frame_post_draw
		var file=OS.get_cmdline_user_args()[0].path_join("legend_%d.png"%id)
		assert(vp.get_texture().get_image().save_png(file)==OK)
		model.queue_free()
	quit()
