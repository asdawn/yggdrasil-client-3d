extends RefCounted
## A captive titan, held between two fluted pillars above the altar.
static func build(game, c) -> Node3D:
	var dais := Node3D.new()
	dais.name = "NoaTitan"
	game.field.add_child(dais)
	dais.position = game.field_ground.world(preload("res://grid.gd").center(c.MAZE_GOAL))
	var titan: Node3D = game.view.library.make("golem")
	if titan:
		titan.scale = Vector3.ONE*1.68
		titan.position = Vector3(0,.24,-1.05)
		dais.add_child(titan)
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color("e8ad58")
	bronze.metallic = .64
	bronze.roughness = .36
	var ring := TorusMesh.new()
	ring.inner_radius = .11
	ring.outer_radius = .17
	ring.rings = 12
	ring.ring_segments = 6
	ring.material = bronze
	for side in [-1,1]:
		var column: Node3D = game.view.library.make("column")
		if column:
			column.position = Vector3(2.25*side,0,-1.4)
			column.scale = Vector3.ONE*1.4
			dais.add_child(column)
		for j in 10:
			var link := MeshInstance3D.new()
			link.mesh = ring
			var t := j/9.
			link.position = Vector3(side*(.36+1.88*t),1.72+1.22*t-.26*sin(t*PI),-.42-.98*t)
			link.rotation = Vector3((j%2)*PI/2.,side*.46,side*(.54-.29*cos(t*PI)))
			dais.add_child(link)
	for i in 3:
		var seal := MeshInstance3D.new()
		var rim := TorusMesh.new()
		rim.outer_radius = 1.85-.23*i
		rim.inner_radius = rim.outer_radius-.056
		rim.material = bronze
		seal.mesh = rim
		seal.position = Vector3(0,.08+i*.06,-.78)
		dais.add_child(seal)
	return dais
