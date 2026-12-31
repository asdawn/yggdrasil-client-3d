extends Node3D
## The server places the same captive in the field or beside the town board.
const Region = preload("res://region.gd")
const Grid = preload("res://grid.gd")
const Art = preload("res://art.gd")
const MINT := Color("82ffd4")
const Wagon=preload("res://assets/rescue_wagon.gd")
var parts:=Wagon.new()
var pieces:Array[MeshInstance3D]=[]
var finish:ShaderMaterial
var wreath:Node3D
var lamp:OmniLight3D
var beacon:Node3D
var tag: Label3D
var wagon: Node3D
var portal: Node3D
var captive: Node3D
var shown_city := 0
var wheels: Array[Node3D] = []

func _init() -> void:
	hide()

func piece(parent:Node3D,kind:String,at:Vector3) -> MeshInstance3D:
	var section:=MeshInstance3D.new()
	section.mesh=parts.part(kind)
	section.position=at
	parent.add_child(section)
	pieces.append(section)
	return section

func sign_box(camera:Camera3D) -> Rect2:
	if not tag or not tag.is_visible_in_tree() or camera.is_position_behind(tag.global_position):
		return Rect2()
	var at:=tag.global_position
	var centre:=camera.unproject_position(at)
	var pixels:=centre.distance_to(camera.unproject_position(at+camera.global_basis.x))
	var extent:=tag.font.get_string_size(tag.text,HORIZONTAL_ALIGNMENT_LEFT,-1,tag.font_size)*tag.pixel_size*pixels
	return Rect2(centre-extent*.5,extent).grow(5.)

func _portal() -> Node3D:
	var seal := Node3D.new()
	add_child(seal)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("ff8b61")
	for radius in [1.41,1.82]:
		var ring := MeshInstance3D.new()
		var mesh := TorusMesh.new()
		mesh.inner_radius = radius-.026
		mesh.outer_radius = radius+.026
		ring.mesh = mesh
		ring.material_override = glow
		seal.add_child(ring)
	for i in 12:
		var angle := i*TAU/12
		var mark := Art.box(seal,Vector3(sin(angle),0,cos(angle))*1.61,Vector3(.14,.035,.14),Art.GOLD)
		mark.rotation.y = angle+PI/4
		mark.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	seal.position.y = .12
	return seal

func _build(game) -> void:
	wagon = Node3D.new()
	add_child(wagon)
	piece(wagon,"body",Vector3.ZERO)
	for side:int in [-1,1]:
		for z:float in [-.69,.69]:
			var wheel:=piece(wagon,"wheel",Vector3(side*.839,.38,z))
			wheel.rotation.y=PI if side<0 else 0.
			wheels.append(wheel)
	lamp=OmniLight3D.new()
	lamp.light_color=Color("ffad56")
	lamp.light_energy=.76
	lamp.omni_range=2.4
	lamp.position=Vector3(.5,2.,-.69)
	add_child(lamp)
	beacon=piece(self,"beacon",Vector3.UP*2.35)
	beacon.rotation.y=PI*.25
	wreath=piece(self,"wreath",Vector3.ZERO)
	tag=Region.label(self,"",game.view.hud.get_theme_font("font"),3.1,MINT)
	tag.outline_size=13
	tag.outline_modulate=Color("142226")

func update_site(game) -> void:
	var q = game.shell.rescue
	var c = game.shell.map_view
	if not q.is_here(c):
		hide()
		return
	if not tag:
		_build(game)
	if finish!=game.view.climate.leaves:
		finish=game.view.climate.leaves
		for section in pieces:
			section.material_override=finish
	if shown_city!=q.city:
		if captive:
			captive.queue_free()
		shown_city = q.city
		captive = game.view.library.make(["","swordswoman","archer","moon"][shown_city])
		if not captive:
			captive = Node3D.new()
			Art.figure(captive,MINT)
		add_child(captive)
		captive.rotation.y=PI*.25
		if captive.has_method("set_weapon"):
			captive.set_weapon(0)
		if captive.has_method("set_offhand"):
			captive.set_offhand(0)
	var imprisoned: bool = q.active(q.city)
	wagon.visible = imprisoned
	beacon.visible=q.stage==q.WAITING
	wreath.visible=beacon.visible
	lamp.visible=imprisoned or beacon.visible
	lamp.position=Vector3(.61,1.96,.63) if imprisoned else Vector3(.37,1.91,.61)
	lamp.light_color=Color("ffb465") if imprisoned else Color("9beaff")
	lamp.light_energy=1.21 if imprisoned else .84
	tag.position=Vector3.UP*(3.69 if imprisoned else (3.16 if beacon.visible else 2.73))
	beacon.position.y=2.41 if game.Comfort.reduced else 2.41+.062*sin(Time.get_ticks_msec()*.003)
	if q.stage==q.PORTAL and not portal:
		portal = _portal()
	if portal:
		portal.visible = q.stage==q.PORTAL
		if portal.visible and not game.Comfort.reduced:
			portal.rotation.y += get_process_delta_time()*.34
	tag.modulate = Color("ffb382") if q.stage==q.PORTAL else MINT
	captive.scale = Vector3.ONE*(.85 if imprisoned else 1.)
	captive.position.y = .64 if imprisoned else 0.
	captive.rotation.x=.074 if imprisoned else 0.
	if beacon.visible:
		var look:Vector3=game.view.player.position-position
		if look.length_squared()>.25:
			var angle:=atan2(look.x,look.z)
			captive.rotation.y=angle if game.Comfort.reduced else rotate_toward(captive.rotation.y,angle,get_process_delta_time()*3.2)
	else:
		captive.rotation.y=PI*.25
	var ground = game.view.grid.terrain if c.map_key=="royalia" else game.field_ground
	var dest: Vector3 = ground.world(Grid.center(q.site))
	if visible and q.stage==q.MOVING and position.distance_to(dest)<1.5 and not game.Comfort.reduced:
		var old_z := position.z
		position = position.move_toward(dest,get_process_delta_time()*1.35)
		for wheel in wheels:
			wheel.rotate_object_local(Vector3.RIGHT,(position.z-old_z)*signf(wheel.position.x)/.38)
	else:
		position = dest
	tag.text = q.PATIENTS[q.city]+" · "+q.status(q.city)
	show()
	var camera:Camera3D=game.view.camera
	var sign:=sign_box(camera)
	if sign.has_area() and sign.intersects(Rect2(Vector2.ZERO,camera.get_viewport().get_visible_rect().size)):
		var player:Rect2=game.journey.loot.silhouette(camera,game.view.player.position)
		if sign.intersects(player):
			var anchor:=tag.global_position
			var ppm:=camera.unproject_position(anchor).distance_to(camera.unproject_position(anchor+camera.global_basis.y))
			tag.position+=camera.global_basis.y*((sign.end.y-player.position.y+4.)/maxf(1.,ppm))

func pick(game,point: Vector2) -> bool:
	var q = game.shell.rescue
	if not visible or q.stage==q.HOME or not q.is_here(game.shell.map_view) or not game.view.hit_object(point,position,2.6,.65):
		return false
	q.visit(game.journey)
	return true
