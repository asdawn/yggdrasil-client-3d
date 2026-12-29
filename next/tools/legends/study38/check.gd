extends SceneTree
## Validate GLB imports and compatibility with the existing controller.
var args := OS.get_cmdline_user_args()
var failures := 0

func require(condition: bool, note: String):
	if not condition:
		failures += 1
		push_error(note)

func _initialize():
	check.call_deferred()

func check():
	if args.size()!=2:
		push_error("Expected absolute paths to the next folder and the GLB folder")
		quit(1)
		return
	var controller = load(args[0].path_join("client/3d/assets/humanoid.gd"))
	if not controller:
		quit(1)
		return
	var previous := 100000
	for i in 3:
		var path := args[1].path_join("Study38_L%d.glb" % i)
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(path,state) != OK:
			push_error(path)
			quit(1)
			return
		var model := doc.generate_scene(state)
		root.add_child(model)
		var skeletons := model.find_children("*","Skeleton3D",true,false)
		var meshes := model.find_children("*","MeshInstance3D",true,false)
		if skeletons.size()!=1 or meshes.size()!=1:
			push_error("Unexpected nodes")
			quit(1)
			return
		var sk: Skeleton3D = skeletons[0]
		var instance: MeshInstance3D = meshes[0]
		var mesh := instance.mesh
		var arr := mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var faces: int = arr[Mesh.ARRAY_INDEX].size()/3
		var mat: StandardMaterial3D = mesh.surface_get_material(0)
		require(faces<previous and faces>4000,"Unexpected triangle count")
		require(absf(mesh.get_aabb().size.y-1.778)<.02, "Unexpected model scale")
		previous = faces
		require(mesh.get_surface_count()==1 and sk.get_bone_count()==21,"Surface/rig counts")
		require(instance.get_node(instance.skeleton)==sk and instance.skin!=null,"Missing skin")
		require(mat.vertex_color_use_as_albedo and mat.normal_enabled,"Missing color/normal")
		require(mat.albedo_texture!=null and mat.normal_texture!=null and mat.roughness_texture!=null and mat.metallic_texture!=null,"PBR texture missing")
		require(mat.albedo_texture.get_width()==(2048>>i),"Texture size")
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		require(uvs.size()==vertices.size() and bones.size()==vertices.size()*4 and weights.size()==bones.size(),"Missing attributes")
		var invalid := 0
		var skin := instance.skin
		require(skin.get_bind_count()==21,"Wrong number of skin binds")
		var max_delta := 0.0
		for j in skin.get_bind_count():
			var index := sk.find_bone(skin.get_bind_name(j))
			if index < 0:
				index = skin.get_bind_bone(j)
			require(index>=0 and index<sk.get_bone_count(),"Unknown joint")
			var delta: Transform3D = sk.get_bone_global_rest(index)*skin.get_bind_pose(j)
			max_delta = maxf(max_delta, delta.origin.length())
			require(delta.basis.is_equal_approx(Basis.IDENTITY),"Rest rotation mismatch")
		require(max_delta < .0001,"Bind offset mismatch")
		for k in vertices.size():
			var uv := uvs[k]
			var total := 0.
			for j in 4:
				var a := k*4+j
				total+=weights[a]
				if not is_finite(weights[a]) or weights[a]<0 or (weights[a]>0 and bones[a]>=skin.get_bind_count()):
					invalid+=1
			if not vertices[k].is_finite() or absf(total-1)>.001 or not Rect2(0,0,1,1).has_point(uv):
				invalid+=1
		require(invalid==0,"Invalid vertices: %d" % invalid)
		var signatures := {}
		for action in controller.CLIPS:
			var driver = controller.new()
			require(driver.bind(sk,[],"mage",1.),"Incompatible joint names")
			driver.play(action)
			var trajectory := []
			for step in 30:
				driver.advance(.033)
				driver.pose(sk)
				var wrist = driver.socket.Hand_R
				sk.set_bone_pose_rotation(wrist,sk.get_bone_rest(wrist).basis.get_rotation_quaternion())
				for j in sk.get_bone_count():
					var pose := sk.get_bone_global_pose(j)
					require(pose.is_finite() and absf(pose.basis.determinant()-1)<.001,"Bad pose "+action)
				trajectory.append(sk.get_bone_global_pose(driver.socket.Hand_L))
				trajectory.append(sk.get_bone_global_pose(driver.socket.Foot_R))
			signatures[hash(trajectory)] = true
		require(signatures.size()==controller.CLIPS.size(),"Controller did not change pose")
		print("LOD",i,"  triangles=",faces,"  vertices=",vertices.size(),"  bind_error_m=",max_delta,"  bones=",sk.get_bone_count(),"  poses=",signatures.size(),"  invalid=",invalid)
		model.free()
	print("Checks failed: ",failures)
	quit(1 if failures else 0)
