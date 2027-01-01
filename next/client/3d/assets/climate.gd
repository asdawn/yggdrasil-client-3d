extends Node3D
## One camera-local climate rig per world. Each region supplies sky, wind,
## precipitation, haze, and a matching ground material.
const Beast = preload("res://assets/beast.gd")
const REGIONS := ["royalia","grassland","sylvan","arcana","greenmarch","shadowmoor","cave","sands","frostvalley","elfwood","tower","wasteland"]
# ambient light, sunlight, fog, density, wind, drifting material, ground mist
const SKY := {
	"royalia":["c1d3ed","ffe3ba","ced7da",.003,.68,2,.10],
	"grassland":["b4cae7","ffe1a4","c1cbb3",.005,1.18,2,.19],
	"sylvan":["adcbd9","ffe6c4","97c6ab",.008,.75,2,.44],
	"arcana":["92b0dc","ffe8c1","7084aa",.005,.62,3,.31],
	"greenmarch":["aacaca","cef0d5","87afaa",.012,1.42,0,.86],
	"shadowmoor":["9d98bb","b9bbec","827f9c",.014,1.83,0,1.1],
	"cave":["8f90b1","f9bc81","564b66",.014,.25,3,.72],
	"sands":["71b5d3","d0fff2","67aaba",.014,.56,3,.33],
	"frostvalley":["b6cbee","e0f5ff","c8e2f7",.014,1.3,1,.56],
	"elfwood":["9bbfcb","ffe0a5","739582",.011,1.04,2,.94],
	"tower":["aaa3ca","e9caff","8780a1",.009,.32,3,.56],
	"wasteland":["bd91a2","ffb27c","995140",.012,1.07,4,.59]
}
const PARTICLES := [1150,870,98,123,265,43,370,19]
const SUNBEAM := 7
const CANOPY := ["sylvan","greenmarch","elfwood"]
const HUES := ["c4deff","f4fcff","ffcea1","9effe2","ff8035","c2cbd9","b5dbe5","ffebb6"]
const NO_REFLECTION := 1<<17
const PLAYER_LIGHT := 1<<18
var host
var biome := ""
var settings: Array
var ground: ShaderMaterial
var leaves: ShaderMaterial
var reduced := false
var layers := {}
var reflection: SubViewport
var mirror: Camera3D
var reflecting := false
var reflected_at_ms := -1000
var override_weather := -1
# Each real minute advances the outdoor clock by an hour. Map transfers
# sample the same UTC phase, independent of player login or time zone.
const OUTDOORS := ["royalia","grassland","greenmarch","sylvan","arcana","shadowmoor","elfwood","frostvalley"]
var preview_hour := -1.
var clock_delay := 0.
var daylight := 1.
var altitude := 0.
var wet := 0.
var floor_id := 0
var rim: OmniLight3D
var key_light: OmniLight3D
var lens: MeshInstance3D
var player_view

func watch_player(node: Node) -> void:
	# New equipment and replacement avatars join the same light layer on entry.
	if node is MeshInstance3D:
		node.layers|=PLAYER_LIGHT
	if not node.child_entered_tree.is_connected(watch_player):
		node.child_entered_tree.connect(watch_player)
		for child in node.get_children():
			if child.is_inside_tree():
				watch_player(child)

func setup(view) -> void:
	host=view
	if DisplayServer.get_name()=="headless":
		return
	# A short-range fill keeps the active character readable against dark ground.
	rim=OmniLight3D.new()
	rim.omni_range=3.65
	rim.light_color=Color("b7dafa")
	rim.light_specular=1.04
	add_child(rim)
	watch_player(host.player)
	key_light=OmniLight3D.new()
	key_light.light_cull_mask=PLAYER_LIGHT
	key_light.omni_range=3.2
	key_light.light_specular=0.18
	add_child(key_light)
	lens=MeshInstance3D.new()
	lens.layers=NO_REFLECTION
	lens.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lens.mesh=QuadMesh.new()
	lens.mesh.size=Vector2(2,2)
	lens.material_override=ShaderMaterial.new()
	lens.material_override.shader=preload("res://assets/lens.gdshader")
	lens.material_override.render_priority=-127
	host.camera.add_child(lens)
	lens.position.z=-1.
	# A second camera in the same world captures only objects above the pool.
	# Exclude receiving surfaces and all atmospheric sprites from this pass.
	reflection=SubViewport.new()
	reflection.size=Vector2i(512,288)
	reflection.render_target_update_mode=SubViewport.UPDATE_DISABLED
	reflection.disable_3d=false
	reflection.gui_disable_input=true
	add_child(reflection)
	mirror=Camera3D.new()
	mirror.cull_mask=host.camera.cull_mask & ~NO_REFLECTION
	mirror.environment=Environment.new()
	mirror.environment.background_mode=Environment.BG_COLOR
	mirror.environment.background_color=Color("79a4bb")
	mirror.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	mirror.environment.ambient_light_energy=.64
	reflection.add_child(mirror)
	mirror.current=true

func sheet(kind: int) -> MultiMeshInstance3D:
	if layers.has(kind):
		return layers[kind]
	var node := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	var quad := QuadMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.mesh=quad
	mm.instance_count=PARTICLES[kind]
	var dice := RandomNumberGenerator.new()
	dice.seed=88421+kind
	for i in mm.instance_count:
		mm.set_instance_transform(i,Transform3D.IDENTITY)
		mm.set_instance_custom_data(i,Color(dice.randf(),dice.randf(),dice.randf(),dice.randf()))
	node.multimesh=mm
	node.name="Drift"+str(kind)
	node.layers=NO_REFLECTION
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb=AABB(Vector3(-45,-15,-45),Vector3(90,32,90))
	var shader := ShaderMaterial.new()
	shader.shader=preload("res://assets/drift.gdshader")
	shader.set_shader_parameter("kind",kind)
	shader.set_shader_parameter("tint",Color(HUES[kind]))
	node.material_override=shader
	node.visible=false
	add_child(node)
	layers[kind]=node
	return node

func change(area: String,number: int,material: ShaderMaterial,foliage: ShaderMaterial) -> void:
	biome=area
	floor_id=number
	ground=material
	leaves=foliage
	settings=SKY[area]
	ground.set_shader_parameter("biome",REGIONS.find(area))
	ground.set_shader_parameter("storey",float(number))
	ground.set_shader_parameter("reflection_on",false)
	if reflection:
		ground.set_shader_parameter("looking_glass",reflection.get_texture())
	altitude=-.28 if area=="royalia" else 0.
	var env: Environment=host.camera.environment
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color(settings[2]).darkened(.42)
	host.sun.directional_shadow_max_distance=48.
	host.sun.shadow_bias=.045
	host.sun.shadow_normal_bias=1.3
	if rim:
		lens.material_override.set_shader_parameter("radiance",.39 if area in ["wasteland","cave"] else (.24 if area=="arcana" else .16))
		lens.material_override.set_shader_parameter("shadow",.64 if area in ["arcana","royalia","sylvan"] else .33)
	env.fog_enabled=true
	env.fog_light_energy=.71
	env.fog_aerial_perspective=.08
	apply_weather()

func apply_weather() -> void:
	var kind: int = settings[5] if override_weather<0 else override_weather
	wet=1.0 if kind==0 else 0.
	var speed := .11 if reduced else 1.
	for layer in layers.values():
		layer.hide()
	if not reduced and DisplayServer.get_name()!="headless":
		if kind<5:
			var main := sheet(kind)
			main.show()
		if kind==0:
			sheet(6).show()
		if kind!=7:
			sheet(5).show()
	leaves.set_shader_parameter("wind",float(settings[4])*speed)
	leaves.set_shader_parameter("wet",wet)
	ground.set_shader_parameter("wet",wet)
	ground.set_shader_parameter("motion",speed)
	var mist: float = minf(.009,settings[3])
	if kind==5:
		mist=.019
	elif kind==7:
		mist=.002
	host.camera.environment.fog_density=mist*(.32 if reduced else 1.)
	update_sun()

func _process(delta: float) -> void:
	if not is_instance_valid(host) or not host.visible or reduced or biome not in OUTDOORS:
		return
	clock_delay-=delta
	if clock_delay<=0.:
		update_sun()

func update_sun() -> void:
	clock_delay=.35
	var hour := preview_hour if preview_hour>=0. else fposmod(Time.get_unix_time_from_system(),1440.)/60.
	var outside := biome in OUTDOORS and not reduced
	var phase := TAU*(hour-12.)/24. if outside else 0.
	var altitude_sun := cos(phase)
	daylight=smoothstep(-.24,.49,altitude_sun)
	var twilight := (1.-smoothstep(.06,.55,absf(altitude_sun-.10)))*(.93-.54*wet)
	var night := 1.-daylight
	var kind: int=settings[5] if override_weather<0 else override_weather
	var env: Environment=host.camera.environment
	var sky := Color(settings[0]).lerp(Color("879dda"),night*.8)
	env.ambient_light_color=sky.lerp(Color("b7a7c6"),.42*twilight)
	env.ambient_light_energy=.43 if biome in ["cave","wasteland"] else .63-.10*night
	env.fog_light_color=Color(settings[2]).lerp(Color("6274a6"),.91*night).lerp(Color("ecae87"),.47*twilight)
	var direct := Color(settings[1]).lerp(Color("c4d5ef"),.61*wet)
	host.sun.light_color=direct.lerp(Color("9dbdf5"),night).lerp(Color("ff8842"),.85*twilight)
	host.sun.light_energy=(.68 if biome=="frostvalley" else 1.04)*(.68 if kind in [0,5] or biome in ["cave","tower"] else 1.)*(1.-night*.51)
	host.sun.rotation_degrees=Vector3(-54.+24.*twilight,-32.+45.*sin(phase),0.)
	if biome=="arcana":
		# Let warm grazing light catch the bronze cornices against the cool square.
		host.sun.rotation_degrees=Vector3(-38.,-52.,0.)
		env.ambient_light_energy=.575
		host.sun.light_energy=.94
	ground.set_shader_parameter("daylight",daylight)
	leaves.set_shader_parameter("daylight",daylight)
	if rim:
		# The ground mist picks up both skylight and grazing sun. Weather 7
		# means clear sky, while layer 7 is a separate shaft under foliage.
		if layers.has(2) and layers[2].visible:
			var leaf_tint:=Color("ffc7d6") if biome=="sylvan" else Color(HUES[2])
			layers[2].material_override.set_shader_parameter("tint",leaf_tint.lerp(Color("8496b6"),.78*night))
		if layers.has(5) and layers[5].visible:
			var vapor:ShaderMaterial=layers[5].material_override
			var tone:=env.fog_light_color.lerp(sky,.32).lightened(.16*daylight)
			vapor.set_shader_parameter("tint",tone.lerp(Color("ffe5be"),.28*twilight))
			var density:float=1.56 if kind==5 else settings[6]
			vapor.set_shader_parameter("strength",density*(.91+.23*twilight-.14*night))
		if not reduced and biome in CANOPY and kind not in [0,1,5] and daylight>.04:
			var shafts:=sheet(SUNBEAM)
			var sun:Vector3=host.sun.global_basis.z
			var direct_tint:=Color("fff0bd").lerp(Color("ffad66"),twilight)
			shafts.material_override.set_shader_parameter("tint",direct_tint)
			shafts.material_override.set_shader_parameter("sun",sun)
			shafts.material_override.set_shader_parameter("strength",daylight*(.96+.44*twilight))
			shafts.show()
		elif layers.has(SUNBEAM):
			layers[SUNBEAM].hide()
		rim.light_energy=(.91 if biome in ["wasteland","shadowmoor","cave","greenmarch","tower"] else .5)+night*.51
		# Low fill opposite the noon sun. Reduce it in direct light to protect
		# blonde hair and polished armour, and keep night noticeably cooler.
		key_light.light_color=Color("fff0dc").lerp(Color("bbddff"),night)
		key_light.light_energy=1.34-.40*host.sun.light_energy
		if biome=="arcana":
			key_light.light_energy=.83
			rim.light_energy=.47
		mirror.environment.background_color=Color("79a4bb").lerp(Color("2e3c60"),night).lerp(Color("c29485"),twilight*.53)
		mirror.environment.ambient_light_color=sky

func suspend() -> void:
	if player_view:
		player_view.hide_view()
	if reflection:
		reflection.render_target_update_mode=SubViewport.UPDATE_DISABLED
	reflecting=false

func reduce(value: bool) -> void:
	if reduced!=value:
		reduced=value
		if lens:
			lens.visible=not reduced
		apply_weather()

func check_foreground(at: Vector3) -> void:
	var eye: Camera3D=host.camera
	if host.player.is_visible_in_tree() and eye.current:
		var forward:=Vector2(eye.global_basis.z.x,eye.global_basis.z.z).normalized()
		for boss in get_tree().get_nodes_in_group("field_lords"):
			if not host.is_ancestor_of(boss) or not boss.is_visible_in_tree():
				continue
			var beast := boss is Beast
			if (boss.clip if beast else boss.motion.state)=="death":
				continue
			var d: Vector3=boss.global_position-at
			var along:=Vector2(d.x,d.z).dot(forward)
			var height: float=host.library.body_dimensions(boss.role if beast else boss.motion.lord).height
			if along>height+1. or absf(d.dot(eye.global_basis.x))>height*.53+.69:
				continue
			var contact:=0.
			if along<.05:
				# A bull can reach across the player even with its body a
				# square behind. Check the animated skull and muzzle locally.
				var centre:=Vector2(d.x,d.z)
				if not beast or boss.role!="quarry_bull" or centre.length_squared()>=3.24:
					continue
				var sk: Skeleton3D=boss.skeleton
				var skull:=sk.global_transform*sk.get_bone_global_pose(boss.joints.Skull)
				var tip:=skull*Vector3(0,-.083,.856)-at
				var near:=Geometry2D.get_closest_point_to_segment(Vector2.ZERO,centre,Vector2(tip.x,tip.z))
				contact=(1.-smoothstep(.34,.82,near.length()))*(1.-smoothstep(1.42,1.8,centre.length()))
				if contact<=0.:
					continue
			if not player_view:
				player_view=preload("res://assets/occluded_player.gd").new()
				add_child(player_view)
				player_view.setup(eye,PLAYER_LIGHT,NO_REFLECTION)
			player_view.update_view(eye,at,reduced,contact)
			return
	if player_view:
		player_view.hide_view()

func follow(at: Vector3) -> void:
	if not ground:
		return
	leaves.set_shader_parameter("focus",at)
	if rim:
		rim.position=at+Vector3(-.75,2.24,-.81)
		key_light.position=at+Vector3(1.41,1.07,-.68)
	for layer in layers.values():
		if layer.visible:
			# Weather wraps around the player in world space. Keep its
			# culling volume nearby even beyond the final map sector.
			if layer.custom_aabb.get_center().distance_squared_to(at)>144.:
				layer.custom_aabb=AABB(at-Vector3(45,16,45),Vector3(90,32,90))
			layer.material_override.set_shader_parameter("center",at)
	if not reflection:
		return
	check_foreground(at)
	var near_water: bool=biome=="sands" or (biome=="royalia" and Vector2(at.x-56,at.z+25).length()<host.camera_distance*.98)
	near_water = near_water and not reduced and host.visible and host.camera.current
	if near_water:
		var eye: Camera3D=host.camera
		var aspect := get_viewport().get_visible_rect().size.aspect()
		var resolution := Vector2i(clampi(roundi(288.*aspect),224,900),288)
		if reflection.size!=resolution:
			reflection.size=resolution
		var above := eye.global_transform
		var forward := above.basis.z
		forward.y = -forward.y
		var pose := Transform3D(Basis(above.basis.x,forward.cross(above.basis.x),forward),Vector3(above.origin.x,2.*altitude-above.origin.y,above.origin.z))
		var now := Time.get_ticks_msec()
		# Reproject immediately when moving. A stationary camera can reuse its
		# reflection for 33 ms; surface waves still update every render frame.
		if not reflecting or not pose.is_equal_approx(mirror.global_transform) or now-reflected_at_ms>=33:
			mirror.global_transform=pose
			mirror.set_perspective(eye.fov,eye.near,eye.far)
			reflection.render_target_update_mode=SubViewport.UPDATE_ONCE
			reflected_at_ms=now
	else:
		reflection.render_target_update_mode=SubViewport.UPDATE_DISABLED
	ground.set_shader_parameter("reflection_on",near_water)
	reflecting=near_water
