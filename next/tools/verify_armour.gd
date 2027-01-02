extends SceneTree
## In a staged client, render three shared styles on the six starter bodies.
## The final viewport is optional; assertions run without a GPU.
const Library=preload("res://assets/library.gd")
const Mark=preload("res://ui/inscription.gd")
const Glow=preload("res://assets/gem_armour.gd")
const Release=preload("res://assets/release.gd")
const Weapons=preload("res://assets/weapon_light.gd")

func _initialize() -> void:
	create_timer(30.).timeout.connect(quit.bind(1))
	run.call_deferred()

func check_flight(actor) -> void:
	var start: Vector3=actor.release_point()
	var target:=start+Vector3(1,-.2,5)
	for skill in [0,301,302]:
		var flight:=Release.new()
		flight.setup(start,target,3,skill)
		assert(flight.bolt.get_child(0).mesh==actor.string_parts[2].mesh)
		var arrow: MeshInstance3D=flight.bolt.get_child(0)
		if skill==302:
			assert(flight.bolt.get_child_count()==7 and flight.from.y>target.y)
		else:
			assert(flight.bolt.position.is_equal_approx(start))
			flight._process(0.)
			assert(is_zero_approx((flight.bolt.basis*arrow.basis.y).y))
		flight._process(flight.travel*.5)
		var axis:=flight.bolt.basis*arrow.basis.y
		assert(axis.normalized().dot(flight.from.direction_to(target))>.999)
		assert(flight.bolt.visible and not flight.impact.visible)
		flight._process(flight.travel*.5)
		assert(not flight.bolt.visible and flight.impact.visible)
		assert(flight.bolt.position.is_equal_approx(target))
		flight.free()

func check_skirt(actor) -> void:
	var motion=actor.motion
	assert(motion.socket.has_all(["Apron_L","Apron_R","Skirt"]))
	var saved=motion.stride
	var gait=motion.gait
	motion.gait=1.
	for stride in [-1.57,1.57]:
		motion.stride=stride
		for jump in [0.,.9]:
			motion.pose(actor.skeleton,jump)
			actor.armour.update(motion)
			var lifts: Array=[]
			for side in ["_L","_R"]:
				var plate: Node3D=actor.armour.mounts["Thigh"+side]
				var skirt: Transform3D=motion.globals[motion.socket["Apron"+side]]
				assert(plate.position.is_equal_approx(skirt.origin))
				var hips: Transform3D=motion.globals[motion.socket.Hips]
				lifts.append((hips.basis.inverse()*skirt.basis).get_euler().x)
			assert(minf(lifts[0],lifts[1])<-.46)
			assert((lifts[0]<lifts[1])==(jump>0. or stride<0.))
	motion.stride=saved
	motion.gait=gait
	motion.pose(actor.skeleton)
	actor.armour.update(motion)

func check_hair(part: MeshInstance3D,index: int) -> void:
	var mat:=part.get_active_material(index) as ShaderMaterial
	assert(mat and mat.shader==preload("res://assets/hair.gdshader"))
	var shape:=part.mesh.surface_get_arrays(index)
	var vertices: int=shape[Mesh.ARRAY_VERTEX].size()
	assert(shape[Mesh.ARRAY_TEX_UV].size()==vertices and shape[Mesh.ARRAY_TANGENT].size()==4*vertices)
	var texture: Texture2D=mat.get_shader_parameter("strands")
	assert(texture)
	if DisplayServer.get_name()!="headless":
		assert(texture.get_image().has_mipmaps())
	var cutoff: float={"wisps":.44,"Filaments":.43}.get(mat.resource_name,0.)
	assert(is_equal_approx(mat.get_shader_parameter("cutoff"),cutoff))
	assert(mat.get_shader_parameter("single_sided")==(mat.resource_name=="tresses"))

func check_portrait(actor) -> void:
	var body: MeshInstance3D=actor.find_child("Body",true,false)
	assert(body and body.skin)
	var surfaces:={}
	for i in body.mesh.get_surface_count():
		var mat:=body.get_active_material(i)
		if not mat or mat.resource_name not in ["skin","iris","tresses","wisps"]:
			continue
		var geometry:=body.mesh.surface_get_arrays(i)
		assert(geometry[Mesh.ARRAY_COLOR].size()==geometry[Mesh.ARRAY_VERTEX].size())
		assert(geometry[Mesh.ARRAY_BONES].size()==4*geometry[Mesh.ARRAY_VERTEX].size())
		if mat.resource_name in ["tresses","wisps"]:
			check_hair(body,i)
		elif mat.resource_name=="skin":
			assert(geometry[Mesh.ARRAY_TEX_UV].size()==geometry[Mesh.ARRAY_VERTEX].size())
			assert(mat.albedo_texture)
			if DisplayServer.get_name()!="headless":
				assert(mat.albedo_texture.get_image().has_mipmaps())
		surfaces[mat.resource_name]=mat
	assert(surfaces.skin.has_meta("portrait_finish"))
	assert(surfaces.has_all(["skin","iris","tresses","wisps"]))
	assert(surfaces.iris.roughness<surfaces.skin.roughness)

func check_shells() -> void:
	const Shell=preload("res://assets/lamellar.gd")
	for piece in Shell.COURSES.size():
		for style in [1,2,3]:
			var mesh:=Shell.mesh(piece,style)
			assert(mesh==Shell.mesh(piece,style) and mesh.get_surface_count()==2)
			check_surface(mesh)
			for fit in Shell.FIT.values():
				var alt:=Shell.mesh(piece,style,fit)
				if piece in [Shell.CUIRASS,Shell.PAULDRON]:
					assert(mesh!=alt and alt==Shell.mesh(piece,style,fit))
					assert(alt.get_surface_count()==2)
					check_surface(alt)
				else:
					assert(mesh==alt)
	const Crown=preload("res://assets/circlet.gd")
	for fit in Crown.SETTING:
		# Keep the centre and side pieces above brow height.
		var brow: float=.119 if fit=="archer" else .094
		for style in [1,2,3]:
			var head:=Crown.mesh(fit,style)
			assert(head==Crown.mesh(fit,style) and head.get_surface_count()==2)
			assert(head.get_aabb().position.y>brow)
			check_surface(head)

func check_surface(mesh: ArrayMesh) -> void:
	for part in 2:
		var arrays:=mesh.surface_get_arrays(part)
		var verts: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		assert(normals.size()==verts.size() and arrays[Mesh.ARRAY_COLOR].size()==verts.size())
		assert(not indices.is_empty() and indices.size()%3==0)
		for j in normals.size():
			assert(verts[j].is_finite() and normals[j].is_finite() and normals[j].length_squared()>.99)
		for j in range(0,indices.size(),3):
			var a:=verts[indices[j]]
			var b:=verts[indices[j+1]]
			var c:=verts[indices[j+2]]
			assert((b-a).cross(c-a).length_squared()>1e-15)

func run() -> void:
	check_shells()
	if DisplayServer.get_name()!="headless":
		root.content_scale_size=Vector2i(1936,640)
		root.size=root.content_scale_size
	root.msaa_3d=Viewport.MSAA_4X
	var library=Library.new()
	var stage:=Node3D.new()
	root.add_child(stage)
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=2.56
	camera.position=Vector3(0,1.36,5.)
	stage.add_child(camera)
	camera.look_at(Vector3(0,1.08,0))
	camera.environment=Environment.new()
	camera.environment.background_mode=Environment.BG_COLOR
	camera.environment.background_color=Color("182e42")
	camera.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color=Color("d6e5ff")
	camera.environment.ambient_light_energy=.68
	for yaw in [-24,148]:
		var light:=DirectionalLight3D.new()
		light.rotation_degrees=Vector3(-38,yaw,0)
		light.light_energy=1.1
		light.light_color=Color("ffecd5" if yaw<0 else "9adfff")
		stage.add_child(light)
	var keys:=["paladin","swordswoman","wizard","moon","archer","assassin"]
	var trims: Array=[]
	for i in keys.size():
		var actor=library.make(keys[i])
		stage.add_child(actor)
		actor.position.x=(i-2.5)*1.02
		actor.rotation.y=-.31
		actor.set_process(false)
		actor._process(.05)
		if i!=4:
			check_portrait(actor)
		if i in [0,1,4]:
			var weapon: MeshInstance3D=actor.weapon_mesh()
			var base: Mesh=weapon.mesh
			actor.set_weapon(1022001 if i==4 else 1021001)
			assert(weapon.mesh!=base and weapon.mesh.get_surface_count()==base.get_surface_count())
			if i==4:
				check_flight(actor)
				var small: float=weapon.mesh.get_aabb().size.y
				actor.set_weapon(1023001)
				assert(weapon.mesh.get_aabb().size.y>small*1.3)
			actor.set_weapon(1002001 if i==4 else 1001001)
			assert(weapon.mesh==base)
			if i==4:
				actor.set_weapon(1023001)
			if i==1:
				actor.set_weapon(1021001)
		if i==4 and DisplayServer.get_name()!="headless":
			var checked := {}
			for part in actor.find_children("*","MeshInstance3D",true,false):
				for id in part.mesh.get_surface_count():
					var material=part.get_active_material(id)
					if not material or material.resource_name not in ["coat","Hair","Filaments"]:
						continue
					if material.resource_name=="coat":
						assert(material.albedo_texture.get_image().has_mipmaps())
						assert(material.metallic_texture.get_image().has_mipmaps())
						assert(material.roughness_texture.get_image().has_mipmaps())
					else:
						check_hair(part,id)
					checked[material.resource_name]=true
			assert(checked.size()==3)
		# All six field skins have swappable shoulder layers.
		# Only the two sword characters also carry metal knee guards, bracers and a split skirt.
		var expected: Array=[4,5,6,7] if i<2 else [4]
		assert(actor.stock.size()==expected.size())
		assert(actor.armour.split_skirt==(i<2))
		if i<2:
			assert(actor.motion.socket.has("Tabard"))
			assert(actor.stock[6].name=="StockTassets")
		# As in the wardrobe, apply the empty inventory before changing slots.
		# Regular characters wear a tunic instead of the original stock armour.
		for slot in expected:
			assert(actor.dress(slot,0) and not actor.stock[slot].visible)
		assert(actor.armour.underlayer.visible and actor.armour.underlayer.get_child_count()>0)
		for slot in expected:
			var stock: MeshInstance3D=actor.stock[slot]
			assert(stock.skin and not stock.visible)
			for style in [1,2,3]:
				assert(actor.dress(slot,style) and not stock.visible)
				assert(actor.armour.underlayer.visible==(slot!=4))
				for other in expected:
					assert(not actor.stock[other].visible)
			assert(not actor.dress(slot,4) and not stock.visible)
			assert(actor.dress(slot,0) and not stock.visible and actor.armour.underlayer.visible)
		var grade: int=[1,7,4,5,6,3][i]
		var level: int=[0,4,6,8,10,12][i]
		for slot in range(3,8):
			assert(actor.dress(slot,1+floori(i/2.)))
			actor.armour.quality(slot,grade,Color(Mark.COLORS[grade]))
		if i==4:
			check_skirt(actor)
		var head: Node3D=actor.armour.mounts.Head
		assert(head.get_child_count()==2)
		assert(head.get_child(0).mesh==actor.armour.Crown.mesh(keys[i],1+floori(i/2.)))
		var body: MeshInstance3D=actor.armour.mounts.Chest.get_child(0)
		assert(body.mesh.get_surface_count()==2)
		for slot in expected:
			assert(not actor.stock[slot].visible)
		var left: Node3D=actor.armour.mounts.Arm_L
		var right: Node3D=actor.armour.mounts.Arm_R
		assert(left.get_child_count()==1 and right.get_child_count()==1)
		var l:=left.get_child(0) as MeshInstance3D
		var r:=right.get_child(0) as MeshInstance3D
		const Shell=preload("res://assets/lamellar.gd")
		var fit: int=Shell.FIT.get(keys[i],Shell.FORGE)
		assert(actor.armour.wearer==keys[i])
		assert(body.mesh==Shell.mesh(Shell.CUIRASS,1+floori(i/2.),fit))
		assert(l.mesh==Shell.mesh(Shell.PAULDRON,1+floori(i/2.),fit))
		assert(l.mesh==r.mesh and not l.scale.is_equal_approx(r.scale))
		assert((r.scale.y>l.scale.y)==(actor.motion.role=="archer"))
		var trim: StandardMaterial3D=body.get_surface_override_material(1)
		trims.append(trim.albedo_color)
		actor.armour.quality(4,1,Color(Mark.COLORS[1]))
		if grade>1:
			assert(body.get_surface_override_material(1)!=trim)
		actor.armour.quality(4,grade,Color(Mark.COLORS[grade]))
		assert(body.get_surface_override_material(1)==trim)
		Glow.apply(actor,[level,level,level,level,level,0],Mark.PLUS,true)
		assert((body.material_overlay!=null)==(level>0))
		Weapons.apply(actor.weapon_mesh(),grade,level,Color(Mark.COLORS[grade]),Color(Mark.PLUS[level]),true)
	assert(trims[0]!=trims[1] and trims[2]!=trims[3] and trims[4]!=trims[5])
	await process_frame
	if DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])==OK)
	for actor in stage.get_children():
		if not actor.has_method("dress"):
			continue
		var shoulder: Node3D=actor.armour.mounts.Arm_L
		var rig=actor.motion
		var lifts:=false
		var bind_pose := shoulder.transform
		var animated := false
		for clip in ["run","attack","skill"]:
			actor.act(clip)
			for frame in 10:
				actor._process(.085)
				assert(shoulder.transform.is_finite())
				if clip=="run" and rig.socket.has("Tabard"):
					var hips: Transform3D=rig.globals[rig.socket.Hips]
					var tabard: Transform3D=rig.globals[rig.socket.Tabard]
					lifts=lifts or (hips.basis.inverse()*tabard.basis).get_euler().x<-.2
				animated=animated or not shoulder.transform.is_equal_approx(bind_pose)
				for part in actor.stock.values():
					assert(not part.visible)
		assert(animated and (not actor.armour.split_skirt or lifts))
		for slot in actor.stock:
			assert(actor.dress(slot,0) and not actor.stock[slot].visible)
		assert(actor.armour.underlayer.visible)
	print("ARMOUR PASS 6 bodies / 5 profiles / 3 styles / base clothing / quality reset / shared shells / motion")
	stage.queue_free()
	await process_frame
	quit()
