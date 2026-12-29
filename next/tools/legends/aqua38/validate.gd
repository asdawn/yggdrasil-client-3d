extends SceneTree
## Validate the converted GLBs with the client's actual controller and material pass.
const Actor = preload("res://assets/original_actor.gd")
var errors := PackedStringArray()
var args := OS.get_cmdline_user_args()

func _initialize():
	run.call_deferred()

func check(ok, why):
	if not ok and why not in errors:
		errors.append(why)
		push_error(why)

func run():
	var data := {}
	if args.size() < 2 or args.size() > 3 or (args.size() == 3 and args[2] != "--full"):
		push_error("Expected MODEL_DIR REPORT_PATH [--full]")
		quit(1)
		return
	var levels := ["Aqua", "AquaField", "AquaUE"]
	if args.has("--full"):
		levels.insert(2, "AquaRaw")
	for level in levels:
		var file: String = level+".glb"
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(args[0].path_join(file), state)!=OK:
			check(false,"Cannot load "+file)
			continue
		var model := doc.generate_scene(state)
		var actor := Actor.new()
		if not model or not actor.setup(model,"mage"):
			check(false,"Cannot set up actor "+file)
			if model: model.free()
			actor.free()
			continue
		root.add_child(actor)
		actor.set_process(false)
		var sk := actor.skeleton
		var parts := model.find_children("*","MeshInstance3D",true,false)
		check(sk.get_bone_count()==21 and parts.size()==1,file+" skeleton or mesh count")
		var stats := {"bones":sk.get_bone_count(),"surfaces":[],"clips":{}}
		var tris := 0
		for part in parts:
			var mesh: Mesh = part.mesh
			var skin: Skin = part.skin
			var bounds := mesh.get_aabb()
			stats.height_m = bounds.size.y
			stats.floor_m = bounds.position.y
			check(absf(bounds.size.y-1.781)<.005 and absf(bounds.position.y)<.002,file+" scale or pivot")
			check(mesh.get_surface_count()==1 and skin!=null,file+" surfaces or skin")
			if not skin: continue
			stats.bind_count = skin.get_bind_count()
			check(stats.bind_count==21, file+" bind count")
			var err := 0.
			for j in skin.get_bind_count():
				var b := sk.find_bone(skin.get_bind_name(j)) if skin.get_bind_name(j)!=&"" else skin.get_bind_bone(j)
				check(b>=0 and b<sk.get_bone_count(),file+" invalid joint")
				if b<0 or b>=sk.get_bone_count(): continue
				var x := sk.get_bone_global_rest(b)*skin.get_bind_pose(j)
				err=maxf(err,x.origin.length())
				for axis in 3: err=maxf(err,x.basis[axis].distance_to(Basis.IDENTITY[axis]))
			stats.max_bind_error = err
			check(err<(.001 if level=="AquaRaw" else .00001),file+" inconsistent bind matrices")
			for i in mesh.get_surface_count():
				var a := mesh.surface_get_arrays(i)
				var n: int = a[Mesh.ARRAY_VERTEX].size()
				var count: int = a[Mesh.ARRAY_INDEX].size()/3
				tris+=count
				var m = part.get_active_material(i)
				var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
				var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
				var slots := w.size()/n
				check(slots==4 and bones.size()==w.size(),file+" missing weights")
				check(a[Mesh.ARRAY_TEX_UV]!=null and a[Mesh.ARRAY_NORMAL]!=null and a[Mesh.ARRAY_TANGENT]!=null,file+" missing UV, normals or tangents")
				var max_err := 0.
				var valid := true
				for v in n:
					var total := 0.
					for j in slots:
						var k := v*slots+j
						total+=w[k]
						if w[k]>0 and (bones[k]<0 or bones[k]>=skin.get_bind_count()): valid=false
					max_err=maxf(max_err,absf(1.-total))
				check(valid and max_err<.001,file+" invalid skin weights")
				check(m is BaseMaterial3D and m.normal_enabled,file+" missing normal")
				var tex := {}
				for key in ["albedo","metallic","roughness","normal"]:
					var t = m.get(key+"_texture")
					check(t!=null,file+" missing "+key)
					if t:
						tex[key]=[t.get_width(),t.get_height()]
						var cap := 1024 if level=="AquaField" else 2048
						check(t.get_width()==cap and t.get_height()==cap,file+" unexpected texture size")
				stats.surfaces.append({"triangles":count,"vertices":n,"slots":slots,"max_weight_error":max_err,"textures":tex})
		stats.triangles=tris
		check(tris==(39852 if level=="AquaField" else 181150),file+" triangle count")
		for action in actor.motion.CLIPS:
			actor.act("idle")
			actor.act(action)
			check(actor.motion.state==action,"Controller did not enter "+action)
			var previous: Vector3 = actor.release_point()
			var path := 0.
			var events := 0
			var coherent := true
			for j in 36:
				actor._process(1./30.)
				if actor.motion.release_now: events+=1
				var point := actor.release_point()
				path+=point.distance_to(previous)
				previous=point
				for b in sk.get_bone_count():
					var p := sk.get_bone_global_pose(b)
					if not p.is_finite() or absf(p.basis.determinant()-1.)>.01 or p.origin.length()>4.0:
						coherent=false
			check(coherent and path>.0001,file+" invalid poses "+action)
			check(events==(1 if action in ["attack","skill"] else 0),file+" release count "+action)
			stats.clips[action]={"frames":36,"hand_travel_m":path,"releases":events,"finite_rigid":coherent}
		data[file]=stats
		print(file," ",JSON.stringify(stats))
		actor.free()
	var stream := FileAccess.open(args[1],FileAccess.WRITE)
	if stream == null:
		push_error("Cannot write report to " + args[1])
		quit(1)
		return
	stream.store_line(JSON.stringify({"results":data,"errors":errors},"  "))
	stream.close()
	print("Validation errors ",errors)
	quit(0 if errors.is_empty() and data.size()==levels.size() else 1)
