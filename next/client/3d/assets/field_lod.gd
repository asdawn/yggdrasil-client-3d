extends RefCounted
## GLTFDocument loads our external GLBs without the editor's LOD import pass.
## Keep the full surface for close-ups. Godot selects indices by projected size.
const MIN_FACES := 850
const MAX_ERROR := .045
const MIN_RATIO := .12

static func prepare(visual: Node3D, portrait:=false) -> void:
	for part: MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
		if not part.skin or not part.mesh is ArrayMesh:
			continue
		var mesh: ArrayMesh = part.mesh
		if mesh.get_blend_shape_count() or part.name in ["MainHand","Longbow","Longsword"]:
			continue
		var reducer := ImporterMesh.new()
		var active := false
		for i in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(i)
			if mesh.surface_get_primitive_type(i)!=Mesh.PRIMITIVE_TRIANGLES or arrays[Mesh.ARRAY_INDEX]==null:
				active=false
				break
			active = active or arrays[Mesh.ARRAY_INDEX].size()>=MIN_FACES*3
			reducer.add_surface(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},mesh.surface_get_material(i),mesh.surface_get_name(i))
		if not active:
			continue
		# These skins are authored in mesh space, so rest * inverse bind is identity.
		var rest := []
		rest.resize(part.skin.get_bind_count())
		rest.fill(Transform3D.IDENTITY)
		reducer.generate_lods(25,60,rest)
		var result := ArrayMesh.new()
		var saved := 0
		for i in mesh.get_surface_count():
			var arrays := reducer.get_surface_arrays(i)
			var count: int = arrays[Mesh.ARRAY_INDEX].size()
			var lods := {}
			var last := count
			# Detailed eyes and skin occupy a small fraction of each starter's
			# silhouette. Keep full resolution for wardrobe and close shots.
			var material:=mesh.surface_get_material(i)
			var face:=portrait and part.name=="Body" and material!=null and material.resource_name in ["skin","iris"]
			var ratio:=.07 if face else MIN_RATIO
			if count>=MIN_FACES*3:
				for level in reducer.get_surface_lod_count(i):
					var error := reducer.get_surface_lod_size(i,level)
					var ids := reducer.get_surface_lod_indices(i,level)
					if error<=0 or error>MAX_ERROR or ids.size()<maxf(count*ratio,192) or ids.size()>=last:
						continue
					var threshold:=maxf(.004,error*.39) if face else maxf(.006,error)
					lods[threshold] = ids
					last=ids.size()
			saved+=count-last
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods)
			result.surface_set_material(i,mesh.surface_get_material(i))
			result.surface_set_name(i,mesh.surface_get_name(i))
		if saved>0:
			result.resource_name=mesh.resource_name
			part.mesh=result
