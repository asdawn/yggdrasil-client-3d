extends Node3D
## The server places the same captive in the field or beside the town board.
const Region = preload("res://region.gd")
const Grid = preload("res://grid.gd")
const Art = preload("res://art.gd")
const MINT := Color("82ffd4")
const IRON := Color("454452")
const OAK := Color("794328")
var beacon:Node3D
var tag: Label3D
var wagon: Node3D
var portal: Node3D
var captive: Node3D
var shown_city := 0
var wheels: Array[Node3D] = []

func _init() -> void:
	hide()

func _wheel(x: float,z: float) -> void:
	var hub := Node3D.new()
	wagon.add_child(hub)
	hub.position = Vector3(x,.34,z)
	wheels.append(hub)
	var rim := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = .26
	mesh.outer_radius = .35
	mesh.rings = 20
	mesh.ring_segments = 6
	rim.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = IRON
	mat.metallic = .52
	rim.material_override = mat
	hub.add_child(rim)
	rim.rotation.z = PI/2
	for i in 4:
		Art.box(hub,Vector3.ZERO,Vector3(.075,.6,.052),OAK).rotation.x = i*PI/4
	Art.box(hub,Vector3.ZERO,Vector3(.2,.15,.15),Art.GOLD)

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
	for i in range(-2,3):
		Art.box(wagon,Vector3(i*.29,.54,0),Vector3(.28,.18,1.94),OAK)
	for side in [-1,1]:
		for z in [-.61,.61]:
			_wheel(side*.81,z)
		for i in range(-3,4):
			Art.box(wagon,Vector3(side*.65,1.51,i*.29),Vector3(.055,1.78,.055),IRON)
		for i in range(-1,2):
			Art.box(wagon,Vector3(i*.32,1.51,side*.87),Vector3(.05,1.78,.05),IRON)
		for h in [.7,2.36]:
			Art.box(wagon,Vector3(side*.65,h,0),Vector3(.12,.12,1.85),OAK)
			Art.box(wagon,Vector3(0,h,side*.87),Vector3(1.4,.12,.12),OAK)
			for z in [-.87,.87]:
				Art.box(wagon,Vector3(side*.65,h,z),Vector3(.15,.16,.15),Art.GOLD)
	beacon=Node3D.new()
	add_child(beacon)
	for i in 4:
		var bar:=Art.box(beacon,Vector3(sin(i*PI/2),cos(i*PI/2),0)*.13,Vector3(.2,.032,.032),Color("ffcd63"))
		bar.rotation.z=i*PI/2
		bar.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	beacon.rotation.z=PI/4
	tag = Region.label(self,"",game.view.hud.get_theme_font("font"),2.82,MINT)

func update_site(game) -> void:
	var q = game.shell.rescue
	var c = game.shell.map_view
	if not q.is_here(c):
		hide()
		return
	if not tag:
		_build(game)
	if shown_city!=q.city:
		if captive:
			captive.queue_free()
		shown_city = q.city
		captive = game.view.library.make(["","swordswoman","archer","moon"][shown_city])
		if not captive:
			captive = Node3D.new()
			Art.figure(captive,MINT)
		add_child(captive)
		captive.rotation.y = -.55
	var imprisoned: bool = q.active(q.city)
	wagon.visible = imprisoned
	beacon.visible=q.stage==q.WAITING
	beacon.position.y=2.35 if game.Comfort.reduced else 2.35+.06*sin(Time.get_ticks_msec()*.003)
	if beacon.visible and not game.Comfort.reduced:
		beacon.rotation.y+=get_process_delta_time()*1.4
	if q.stage==q.PORTAL and not portal:
		portal = _portal()
	if portal:
		portal.visible = q.stage==q.PORTAL
		if portal.visible and not game.Comfort.reduced:
			portal.rotation.y += get_process_delta_time()*.34
	tag.modulate = Color("ffb382") if q.stage==q.PORTAL else MINT
	captive.scale = Vector3.ONE*(.85 if imprisoned else 1.)
	captive.position.y = .63 if imprisoned else 0.
	var ground = game.view.grid.terrain if c.map_key=="royalia" else game.field_ground
	var dest: Vector3 = ground.world(Grid.center(q.site))
	if visible and q.stage==q.MOVING and position.distance_to(dest)<1.5 and not game.Comfort.reduced:
		var old_z := position.z
		position = position.move_toward(dest,get_process_delta_time()*1.35)
		for wheel in wheels:
			wheel.rotation.x += (position.z-old_z)/.34
	else:
		position = dest
	tag.text = q.PATIENTS[q.city]+" · "+q.status(q.city)
	show()

func pick(game,point: Vector2) -> bool:
	var q = game.shell.rescue
	if not visible or q.stage==q.HOME or not q.is_here(game.shell.map_view) or not game.view.hit_object(point,position,2.6,.65):
		return false
	q.visit(game.journey)
	return true
