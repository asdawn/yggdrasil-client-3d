extends RefCounted
## Render the same map, collision and fixture data that the network view uses.
const Grid = preload("res://grid.gd")
const Art = preload("res://art.gd")
const Climate = preload("res://assets/climate.gd")
const Groundcover = preload("res://assets/groundcover.gd")
const MAPS = Climate.REGIONS
const TINT = {"sylvan":"aeefcc","arcana":"c2bdff","shadowmoor":"bc99cc","greenmarch":"a9e89a","cave":"aca3ac","sands":"83d5e5","frostvalley":"abcfff","elfwood":"7fb690","tower":"c3b5da","wasteland":"b6796b"}
const PARTS = {"sign":"board","pit":"brazier","shrine":"alcove"}

const SIGN_GROUP := &"WorldLandmark"
static var sign_size:=34

static func size_signs(game) -> void:
	sign_size=41 if game.Comfort.large else 34
	game.get_tree().call_group(SIGN_GROUP,&"set_font_size",sign_size)

static func label(base: Node3D,text: String,font: Font,height: float,color: Color) -> Label3D:
	var tag := Label3D.new()
	tag.layers=Climate.NO_REFLECTION
	tag.text = text
	tag.position.y = height
	tag.font = font
	tag.modulate = color
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.pixel_size = .008
	tag.font_size = sign_size
	tag.outline_size = 9
	tag.no_depth_test=true
	tag.render_priority=3
	tag.outline_render_priority=2
	tag.add_to_group(SIGN_GROUP)
	base.add_child(tag)
	return tag

# The rendered line can be much wider than the destination's circle. Project
# the same font metrics and camera-facing scale without enlarging the circle.
static func destination_at(exits: Node3D,camera: Camera3D,point: Vector2) -> Vector2i:
	var miss:=Vector2i(-1,-1)
	if not camera.get_viewport().get_visible_rect().has_point(point):
		return miss
	for anchor in exits.get_children():
		var sign:=anchor.get_node_or_null("Destination") as Label3D
		if not sign or not sign.is_visible_in_tree() or not (sign.layers & camera.cull_mask):
			continue
		var p:=sign.global_position
		var depth:=camera.global_basis.z.dot(camera.global_position-p)
		if depth<camera.near or depth>camera.far:
			continue
		var centre:=camera.unproject_position(p)
		var ppm:=centre.distance_to(camera.unproject_position(p+camera.global_basis.x))
		var size:=sign.font.get_string_size(sign.text,HORIZONTAL_ALIGNMENT_LEFT,-1,sign.font_size)
		size*=sign.pixel_size*ppm
		if Rect2(centre-size*.5,size).has_point(point):
			return sign.get_meta("exit_at")
	return miss

static func build(game,c) -> void:
	var field: Node3D = game.field
	var ground = game.field_ground
	var key: String = c.landscape()
	var town: bool = key in c.chart.CITIES
	var stone := key in ["arcana","cave","tower","wasteland","frostvalley","sands"]
	var size := Vector2i(48,48) if c.tower_floor else Vector2i(c.w,c.h)
	ground.configure(size,[{"rect":[0,0,size.x,size.y],"surface":"stone" if stone else "grass","height":0}])
	var lanes := Groundcover.road_rows(size.y)
	var tint: Color = Color(TINT.get(key,"ffffff"))
	if c.maze_floor:
		tint = Color(["60dcec","92b876","c1e5ff","ff915a","ffcf79","cced96","6ea879","aa9ccb","c2f7ff","efbf93"][c.maze_theme])
	for y in size.y:
		for x in size.x:
			if not c.ground_at(x,y):
				continue
			var plaza: bool = town and (absi(x-48)<=2 or absi(y-28)<=2 or (x>=24 and x<60 and y>=32 and y<=36))
			var road: bool = not c.maze_floor and not town and mini(absi(y-lanes.x),absi(y-lanes.y))<=1
			if plaza or road:
				ground.tiles[Vector2i(x,y)] = ["terrace" if stone or road else "stone",0.0,Vector2.ZERO]
	var mesh := MeshInstance3D.new()
	mesh.mesh = ground.field_mesh()
	var mat: ShaderMaterial = game.view.mat.duplicate()
	mat.set_shader_parameter("region_tint",tint)
	mesh.material_override = mat
	field.add_child(mesh)
	mesh.layers=Climate.NO_REFLECTION
	var garden := Groundcover.new()
	garden.init(field,ground,key,c.tower_floor)
	game.view.climate.change(key,c.tower_floor,mat,garden.mat)
	var font: Font = game.view.hud.get_theme_font("font")
	if c.temple:
		var captive := preload("res://assets/shrine.gd").build(game,c)
		label(captive,"Noa Titan   ·   E 交谈",font,4.2,Color("ffe2a6"))
	for fixture in c.fixtures:
		var base := Node3D.new()
		field.add_child(base)
		base.position = ground.world(Grid.center(fixture.at))
		var part: String = PARTS.get(fixture.kind,fixture.kind)
		if garden.fixture(part,fixture.at,base.position):
			continue
		if part=="board" and town:
			label(base,"委托看板",font,2.4,Color("ffe2a6"))
		if part in ["column","crag","crystal","portal"]:
			var landmark: Node3D = game.view.library.make(part)
			if landmark:
				base.add_child(landmark)
				if part in ["column","crag","crystal"]:
					landmark.scale.y = clampf(fixture.extent/2.0,.71,1.38)
				if part in ["crag","crystal"]:
					landmark.rotation.y = sin(fixture.at.x*.81+fixture.at.y*.48)*.65
				continue
			var prism := MeshInstance3D.new()
			var body := CylinderMesh.new()
			body.radial_segments = 6
			body.top_radius = .29 if part=="column" else .03
			body.bottom_radius = .38 if part!="crag" else .94
			body.height = clampf(fixture.extent,.8,3.2)
			prism.mesh = body
			prism.position.y = body.height*.5
			var finish := StandardMaterial3D.new()
			finish.albedo_color = Color("74768a") if part=="crag" else tint
			if part=="crystal":
				finish.emission_enabled = true
				finish.emission = Color("599bdb")
				prism.rotation.z = .28
			prism.material_override = finish
			base.add_child(prism)
		else:
			base.add_child(game.view.library.make(part,[part,1,1]))
	preload("res://assets/banks.gd").new().build(field,c,ground,garden)
	if c.map_key=="tower" and c.open_delphi and not c.tower_floor:
		preload("res://assets/delphi.gd").build_field(field,garden)
	game.barriers.build(c,garden)
	garden.finish(c)
	garden.shade(mat)
	if town:
		for i in [4,5]:
			var at: Vector2i = c.bell.at(i)
			var part: String = ["healer","smith"][i-4]
			var base := Node3D.new()
			field.add_child(base)
			base.position = ground.world(Grid.center(at))
			var vendor = game.view.library.make("apothecary" if i==4 else "armorer")
			base.add_child(vendor if vendor else game.view.library.make(part,[part,1,1]))
			var title: String=c.bell.JOBS[i]
			if key in ["sylvan","arcana"]:
				title=c.bell.contact_name(key,i)+" · "+title
				var attire := MeshInstance3D.new()
				attire.mesh=preload("res://assets/masonry.gd").new().model("herbalist" if i==4 else "forger",key)
				attire.material_override=garden.mat
				base.add_child(attire)
			label(base,title,font,2.4,Color("ffe2a6"))
	elif key=="grassland" and not c.maze_floor:
		for i in [9,10,11]:
			var base := Node3D.new()
			field.add_child(base)
			base.position = ground.world(Grid.center(c.bell.at(i)))
			if i==10:
				var stretcher: Node3D = game.view.library.make("stretcher")
				if stretcher:
					base.add_child(stretcher)
					stretcher.position.z = -.88
			label(base,c.bell.JOBS[i],font,2.8,Color("ffe2a6"))

static func exits(game,c) -> void:
	size_signs(game)
	for node in game.exits.get_children():
		node.free()
	var ground = game.view.grid.terrain if c.map_key=="royalia" else game.field_ground
	for at: Vector2i in c.portals:
		var gate := Node3D.new()
		game.exits.add_child(gate)
		gate.position = ground.world(Grid.center(at))
		var portal: Node3D = game.view.library.make("portal")
		if portal:
			gate.add_child(portal)
		var circle := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = .79
		ring.outer_radius = .91
		circle.mesh = ring
		circle.position.y = .1
		var light := StandardMaterial3D.new()
		var glow := Color("ffb766" if c.maze_state==2 and at==c.MAZE_GOAL else "67f7ea")
		light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		light.albedo_color = glow
		circle.material_override = light
		gate.add_child(circle)
		label(gate,c.portals[at],game.view.hud.get_theme_font("font"),2.75,glow)
	if c.map_key=="tower" and not c.open_delphi:
		var seal := Node3D.new()
		game.exits.add_child(seal)
		seal.position = ground.world(Grid.center(c.tower_goal()))
		var stone: Node3D = game.view.library.make("crystal" if c.tower_floor else "portal")
		if stone:
			seal.add_child(stone)
		label(seal,c.tower_label(),game.view.hud.get_theme_font("font"),2.6,Color("ffe896"))
		if c.tower_floor:
			return
	if c.map_key in c.chart.CITIES:
		var chest := Node3D.new()
		game.exits.add_child(chest)
		chest.position = ground.world(Grid.center(game.shell.Satchel.COUNTER))
		var coffer: Node3D = game.view.library.make("treasure")
		if coffer:
			chest.add_child(coffer)
		else:
			Art.box(chest,Vector3(0,.44,0),Vector3(1.52,.78,.82),Color("244354"))
			Art.box(chest,Vector3(0,.85,0),Vector3(1.59,.11,.91),Art.GOLD)
			Art.box(chest,Vector3(0,.99,0),Vector3(1.54,.22,.82),Art.WOOD)
			for side in [-.56,.56]:
				Art.box(chest,Vector3(side,.6,0),Vector3(.09,1.08,.88),Color("cf9d55"))
			Art.box(chest,Vector3(0,.73,.45),Vector3(.23,.28,.08),Art.GOLD)
			Art.box(chest,Vector3(0,.73,.51),Vector3(.085,.13,.04),Art.BLUE)
		label(chest,"仓库",game.view.hud.get_theme_font("font"),2.05,Color("ffe29c"))
	for point in c.chart.EXITS[c.map_key]:
		var base := Node3D.new()
		game.exits.add_child(base)
		base.position = ground.world(Grid.center(point))
		var seal := MeshInstance3D.new()
		var disk := PlaneMesh.new()
		disk.size=Vector2(1.96,1.96)
		seal.mesh=disk
		seal.position.y=.043
		seal.layers=Climate.NO_REFLECTION
		seal.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var aura := ShaderMaterial.new()
		aura.shader=preload("res://assets/waystone.gdshader")
		seal.material_override=aura
		base.add_child(seal)
		var lion: bool=point==c.chart.LION_EXIT
		var title: String="前往 "+c.chart.EXITS[c.map_key][point]
		if lion and c.map_key=="royalia" and game.view.props.has(point):
			# The standalone town preview still displays the original landmark.
			var landmark: Label3D=game.view.props[point].get_node_or_null("GateName")
			if landmark:
				landmark.hide()
				title=landmark.text+" · "+title
		var sign:=label(base,title,game.view.hud.get_theme_font("font"),3.57 if lion else 2.34,Color("a5fff3"))
		sign.name="Destination"
		sign.set_meta("exit_at",point)
