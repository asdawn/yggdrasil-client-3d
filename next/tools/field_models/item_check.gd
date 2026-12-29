extends SceneTree
## Standalone check for all GLBs in the item catalogue.
## godot --headless --path next/client/3d --script ../../tools/field_models/item_check.gd
var failed := false
var parts := 0
var tris := 0
var files := {}

func _initialize():
	check.call_deferred()

func error(key: String, why: String):
	push_error(key+" / "+why)
	failed = true

func check():
	var folder := ProjectSettings.globalize_path("res://../../").simplify_path()
	var table := FileAccess.open(folder.path_join("doc/art/item_art.csv"),FileAccess.READ)
	if not table:
		push_error("Please use --path next/client/3d")
		quit(1)
		return
	table.get_csv_line()
	while not table.eof_reached():
		var cells := table.get_csv_line()
		if cells.size()<2: continue
		var key: String = cells[0]
		if files.has(key):
			error(key,"duplicate art key")
		files[key] = true
		var file := folder.path_join("models/items/"+key+".glb")
		var reader := GLTFDocument.new()
		var state := GLTFState.new()
		if reader.append_from_file(file,state)!=OK:
			error(key,"cannot load")
			continue
		var scene := reader.generate_scene(state)
		if not scene:
			error(key,"cannot instantiate")
			continue
		root.add_child(scene)
		verify(scene,key)
		scene.free()
	if files.is_empty(): error("table","empty list")
	print("ITEMS ", "FAIL" if failed else "PASS", "  GLBs=",files.size(),"  nodes=",parts,"  triangles=",tris)
	quit(1 if failed else 0)

func verify(scene: Node,key: String):
	var named_root := scene.find_child("Root",true,false)
	if not named_root:
		error(key,"missing part root")
		return
	var pieces := named_root.find_children("*","Node3D",true,false)
	parts += pieces.size()
	var bounds := AABB()
	var first := true
	var names := {}
	for piece in pieces:
		if names.has(piece.name):error(key,"duplicate pivot "+str(piece.name))
		names[piece.name] = true
		if not piece.global_transform.is_finite():error(key,"invalid pivot")
		if not piece is MeshInstance3D:continue
		var mesh: Mesh = piece.mesh
		if mesh == null:
			error(key,"missing mesh")
			continue
		var box: AABB = piece.global_transform*mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
		for idx in mesh.get_surface_count():
			var mat := mesh.surface_get_material(idx) as StandardMaterial3D
			if not mat or not mat.vertex_color_use_as_albedo:
				error(key,"missing PBR vertex colours")
			var surface := mesh.surface_get_arrays(idx)
			var vertices: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
			var colors: PackedColorArray = surface[Mesh.ARRAY_COLOR]
			var normals: PackedVector3Array = surface[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
			if colors.size()!=vertices.size() or normals.size()!=vertices.size() or indices.is_empty() or indices.size()%3:
				error(key,"incomplete attributes")
			tris += int(indices.size()/3.0)
			for i in vertices.size():
				if not vertices[i].is_finite() or not normals[i].is_normalized():
					error(key,"invalid position or normal")
					break
	if names.size()<2 or first or not bounds.has_volume() or not bounds.is_finite() or absf(bounds.position.y)>.0001:
		error(key,"invalid extent or ground height "+str(bounds))
