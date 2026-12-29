extends SceneTree
# Use an empty --path so the editor will not import unrelated project assets.
func _initialize() -> void:
    var folder := OS.get_cmdline_user_args()[0]
    var records = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("models.json")))
    if not (records is Array) or records.size() != 10:
        push_error("Expected ten models")
        quit(1)
        return
    var failed := false
    for record in records:
        var doc := GLTFDocument.new()
        var state := GLTFState.new()
        var err := doc.append_from_file(folder.path_join(record.file), state)
        if err != OK:
            push_error(str("Failed to read ",record.file, " error ",err))
            failed = true
            continue
        var root := doc.generate_scene(state)
        if not root:
            failed = true
            continue
        var meshes := root.find_children("*", "MeshInstance3D", true, false)
        var bounds := AABB()
        var tris := 0
        var vertex_color_ok := true
        for node in meshes:
            var mesh: Mesh = node.mesh
            bounds = bounds.merge(mesh.get_aabb())
            for s in mesh.get_surface_count():
                var arrays := mesh.surface_get_arrays(s)
                tris += arrays[Mesh.ARRAY_INDEX].size() / 3
                var mat = mesh.surface_get_material(s)
                if not mat or mat.albedo_texture != null or arrays[Mesh.ARRAY_COLOR] == null or arrays[Mesh.ARRAY_COLOR].size() != arrays[Mesh.ARRAY_VERTEX].size():
                    vertex_color_ok = false
        var passed: bool = meshes.size() == record.parts and vertex_color_ok and tris == record.triangles and absf(bounds.end.y - record.height) < 0.001
        print(record.file, " ", "OK" if passed else "FAIL", "  meshes=", meshes.size(), "  tris=", tris, "  vertex colors=",vertex_color_ok, "  size=", bounds.size)
        if not passed:
            failed = true
        root.free()
    quit(1 if failed else 0)
