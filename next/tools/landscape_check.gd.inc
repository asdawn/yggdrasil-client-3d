extends SceneTree

const SUN_TESTS := {"dusk":17.5,"night":0.0,"daybreak":6.5}
const SCENES := {
	"dusk":[48,28],"night":[48,28],"daybreak":[21,32],
	"royalia":[48,28],"grassland":[21,32],"sylvan":[48,28],"arcana":[48,28],
	"greenmarch":[21,32],"shadowmoor":[21,32],"elfwood":[21,32],"frostvalley":[21,32],
	"sands":[21,32],"tower":[21,32],"cave":[21,32],"wasteland":[21,32],
	"herbalist":[57,29],"forger":[27,35],"pool":[55,25],"tower9":[24,26],"quarry":[417,32],"grove":[422,32],"outer":[543,95],
	"shoal":[23,95],"border":[192,32]}

func _initialize() -> void:
	run.call_deferred()

func check_hunt_hint(scene,tag: String) -> void:
	var s=scene.shell
	var ui=scene.journey
	var f=s.field_mouse
	var old=[s.live_job,f.beasts,f.fangs,f.books,f.learned,f.bound]
	var here=s.map_view.here
	s.live_job=5
	f.learned=1
	f.books=1
	f.beasts=10
	f.fangs=4
	ui.hud.tick()
	assert(not ui.hud.hunt_hint(2))
	f.fangs=5
	assert(ui.hud.hunt_hint(2) and not f.hunt_ready(90))
	var click:=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.position=ui.hud.slots[2].get_center()
	click.pressed=true
	ui.hud.choose(click)
	assert(ui.mode=="任务" and s.map_view.here==here and f.books==1 and f.bound==old[5])
	if tag in s.map_view.chart.CITIES:
		assert(ui.marker(6)=="✓ " and ui.options.has("前往委托看板"))
	else:
		var town: String={"grassland":"迈锡尼","greenmarch":"艾露森","shadowmoor":"奥瑟兰"}[tag]
		assert(ui.options.has("交猎证    先到 "+town))
	ui.close()
	f.books=3
	assert(not ui.hud.hunt_hint(2) and "已领书" in f.requirement(5,2))
	s.live_job=old[0]
	f.beasts=old[1]
	f.fangs=old[2]
	f.books=old[3]
	f.learned=old[4]

func mark_shot(folder: String,label: String) -> void:
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_webp(folder.path_join(label+".webp"),true,.94)==OK)

# Measure a real foreground obstruction against the same player without trees.
# The collision grid, player rig and gameplay picking are never changed.
func silhouette_pixels(offset:=0) -> int:
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var size:=img.get_size()
	var hits:=0
	for y in range(size.y/4,size.y*2/3):
		for x in range(maxi(0,size.x*2/5+offset),mini(size.x,size.x*3/5+offset)):
			var p:=img.get_pixel(x,y)
			if p.r>.69 and p.b>.69 and p.g<.41:
				hits+=1
	return hits

# Snow lips must reach the exact tile corners at ground level. On the high
# side, vertices shared by two chunks must have one and the same normal.
func check_snow_lips(scene) -> void:
	var seen:={}
	var shared:=0
	var contacts:=0
	var curved:=0
	for patch in scene.field.find_children("Escarpment*","MeshInstance3D",true,false):
		var data: Array=patch.mesh.surface_get_arrays(0)
		var points: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array=data[Mesh.ARRAY_NORMAL]
		for i in points.size():
			var p:=points[i]
			var n:=normals[i]
			assert(p.is_finite() and n.is_finite() and absf(n.length()-1.)<.0005)
			if p.y<.001:
				assert(p.is_equal_approx(p.round()) and n.dot(Vector3.UP)>.999)
				contacts+=1
			else:
				if p.y<.29 and Vector2(p.x,p.z).distance_to(Vector2(p.x,p.z).round())>.05:
					curved+=1
				if seen.has(p):
					assert(n.dot(seen[p])>.99995)
					shared+=1
				seen[p]=n
	assert(contacts>0 and curved>.75*contacts and shared>0)
	print("SNOW PASS ",contacts," grid contacts, ",curved," bevels and ",shared," continuous joins")

# Short creatures share a generous click area with upright enemies. Their
# overlapping padding must not hide a visible neighbour's torso or feet.
func check_pack_picking(scene) -> void:
	var view=scene.view
	var camera: Camera3D=view.camera
	var zoom_before: float=view.camera_distance
	var start: Vector3=view.player.position
	var cell: Vector2i=scene.shell.map_view.here
	var models:=["wolf","war_dog","snow_wolf","rat","bull","pup","leopard","ram","rhino","spider","scorpion"]
	for elite in ["头狼","蛛后"]:
		var rig: String=scene.field_models[elite]
		if rig not in models:
			models.append(rig)
	for key in models:
		scene.place("m990",key,cell,0,"",0.,{})
		scene.place("m991",key,cell,0,"",0.,{})
		for id in ["m990","m991"]:
			var model=scene.actors[id].get_child(0)
			model.set_process(false)
			assert(model.target_span().radius>0.)
		for zoom in [12.,19.,24.]:
			view.camera_distance=zoom
			view.follow_player()
			for first in ["m990","m991"]:
				var second: String="m991" if first=="m990" else "m990"
				var front: Node3D=scene.actors[first]
				var back: Node3D=scene.actors[second]
				front.position=start+Vector3.RIGHT
				front.rotation.y=-PI*.5
				back.position=start+Vector3.FORWARD
				back.rotation.y=0.
				var hit: Dictionary=back.get_child(0).target_span()
				var height: float=hit.rear.y-start.y
				for id in [first,second]:
					var node: Node3D=scene.actors[id]
					var torso:=camera.unproject_position(node.position+Vector3.UP*height)
					assert(scene.actor_at(torso)==id, "%s at %.1f m, torso %s" % [key,zoom,id])
				if key=="wolf":
					var low:=camera.unproject_position(back.position+Vector3.UP*.53)
					assert(view.hit_object(low,front.position,1.65,.4))
					assert(scene.actor_at(low)==second)
					assert(scene.actor_at(camera.unproject_position(back.position))==second)
				front.hide()
				for aim in [back.position,back.position+Vector3.UP*1.65,back.position+camera.basis.x*.37]:
					assert(scene.actor_at(camera.unproject_position(aim))==second)
				assert(scene.actor_at(camera.unproject_position(back.position+camera.basis.x*.9))=="")
				front.show()
				# Two real bodies on the same ray still select the nearer one.
				back.position=front.position-camera.basis.z*.16
				back.rotation.y=front.rotation.y
				var overlap:=camera.unproject_position(front.position+Vector3.UP*height)
				assert(scene.actor_at(overlap)==first)
		for id in ["m990","m991"]:
			scene.actors[id].free()
			scene.actors.erase(id)
	view.camera_distance=zoom_before
	view.follow_player()
	print("PACK PASS ",models.size()," rigs, two orders, three zooms, torso, feet, margin")

# Hover and either mouse attack share this path. Exercise the crown, normal
# enemy and reverse spawn order with two targets projected onto the same ray.
func check_lord_picking(scene) -> void:
	var view=scene.view
	var start: Vector3=view.player.position
	var saved: float=view.camera_distance
	var camera: Camera3D=view.camera
	var tested:=0
	for boss in scene.shell.map_view.encounters.bosses:
		var key: String=scene.field_models[boss.name]
		if key not in view.library.LORDS:
			continue
		var height: float=view.library.LORDS[key].height
		scene.place("m901",key,scene.shell.map_view.here,0,"",.01,{})
		scene.place("m902","skeleton",scene.shell.map_view.here,0,"",.01,{})
		var lord: Node3D=scene.actors.m901
		var enemy: Node3D=scene.actors.m902
		var model=lord.get_child(0)
		assert(model.has_method("act") and model.motion.lord==key)
		for clip in ["idle","walk","run","hurt","attack","skill","death"]:
			model.act(clip)
			for frame in 17:
				var phase:=frame/16.
				model.motion.stride=phase*TAU
				model.motion.gait=1. if clip in ["walk","run"] else 0.
				model.motion.elapsed=model.motion.duration*phase
				model.motion.pose(model.skeleton)
				if key=="demon_king" and clip in ["attack","skill"]:
					var rig=model.motion
					var blade: Vector3=rig.globals[rig.socket.Hand_R]*(Vector3.UP*rig.unit*1.423)
					var wing_r: Vector3=rig.globals[rig.socket.Wing_R]*(Vector3(-.887,.323,-.195)*rig.unit)
					var wing_l: Vector3=rig.globals[rig.socket.Wing_L]*(Vector3(.887,.323,-.195)*rig.unit)
					var light: Vector3=model.skeleton.get_bone_pose_scale(rig.socket.Seal)
					if frame==7:
						assert(wing_l.distance_to(wing_r)>rig.unit*1.90)
						assert(light.y<.51 and blade.y>height, "seal %.2f sword %.2f" % [light.y,blade.y])
					if frame==10:
						assert(blade.y>=0. and blade.y<height*.22 and blade.z>height*.52, str(blade))
					if frame==16:
						assert(light.is_equal_approx(Vector3.ONE))
				if key=="chaos_lord":
					var rig=model.motion
					for suffix in ["_R","_L"]:
						var first: Vector3=rig.globals[rig.socket["Link0"+suffix]].origin
						var last:=first
						for j in range(1,9):
							var link: Vector3=rig.globals[rig.socket["Link"+str(j)+suffix]].origin
							var gap:=last.distance_to(link)
							assert(gap>rig.unit*.015 and gap<rig.unit*.134, "%s link %d at %.2f gap %.3f" % [clip,j,phase,gap/rig.unit])
							last=link
						if clip=="attack" and frame==7:
							assert(first.distance_to(last)>rig.unit*.54, "chain span %.4f" % (first.distance_to(last)/rig.unit))
							var middle: Vector3=rig.globals[rig.socket["Link4"+suffix]].origin
							assert(middle.distance_to(first.lerp(last,.5))<rig.unit*.055)
						if clip=="attack" and frame==10 and suffix=="_R":
							assert(rig.globals[rig.socket.Hand_R].origin.z>rig.unit*.51)
				if key=="abyss_warden" and clip in ["attack","skill"]:
					var rig=model.motion
					var palm: Transform3D=rig.globals[rig.socket.Hand_R]
					if frame==3:
						var tip0: Transform3D=palm.affine_inverse()*rig.globals[rig.socket.Tine0]
						var tip2: Transform3D=palm.affine_inverse()*rig.globals[rig.socket.Tine2]
						assert(tip0.origin.y-tip2.origin.y>rig.unit*.1)
					if frame==7:
						assert(rig.globals[rig.socket.Hand_L].basis.z.z>.98)
					if frame==10:
						assert(palm.basis.y.z>.98)
				if key=="horn_warden":
					var rig=model.motion
					var haft: int=rig.socket.Haft
					if clip in ["attack","skill"]:
						var blade: Vector3=rig.globals[haft]*(Vector3.LEFT*.90*rig.unit)
						if frame==6: assert(blade.y>height)
						if frame==10: assert(blade.y<height*.34 and blade.z>height*.54)
					for wrist in [rig.socket.Hand_R,rig.socket.Hand_L]:
						var offset: Vector3=rig.rest_world[wrist].origin-rig.rest_world[haft].origin
						var gap: float=rig.globals[wrist].origin.distance_to(rig.globals[haft]*offset)
						assert(gap<.005, "%s at %.2f hand gap %.3f" % [clip,phase,gap])
				for t in model.motion.globals:
					assert(t.is_finite())
		for zoom in [12.,19.,24.]:
			view.camera_distance=zoom
			view.follow_player()
			lord.position=start
			enemy.position=start+Vector3(2.,0.,-2.)
			var crown:=camera.unproject_position(start+Vector3.UP*(height-.12))
			assert(scene.actor_at(crown)=="m901")
			assert(scene.actor_at(camera.unproject_position(enemy.position+Vector3.UP))=="m902")
			var front:=start+Vector3(.78,0.,.78)
			var point:=camera.unproject_position(front+Vector3.UP*1.4)
			enemy.position=front
			assert(scene.actor_at(point)=="m902")
			lord.position=front
			enemy.position=start
			assert(scene.actor_at(point)=="m901")
		lord.free()
		enemy.free()
		scene.actors.erase("m901")
		scene.actors.erase("m902")
		tested+=1
	view.camera_distance=saved
	view.follow_player()
	assert(tested==view.library.LORDS.size())
	print("LORDS PASS ",tested," rigs, all actions, crowns, overlap, 3 zoom levels")

func check_lord_cover(view,folder: String) -> void:
	var boss: Node3D=view.library.make("demon_king")
	view.add_child(boss)
	boss.position=view.player.position+Vector3(2,0,2)
	boss.rotation.y=-2.35
	var saved: float=view.camera_distance
	var original:={}
	var paint:=StandardMaterial3D.new()
	paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color=Color.MAGENTA
	for part in view.player.find_children("*","MeshInstance3D",true,false):
		original[part]=part.material_override
	for zoom in [12.,19.,24.]:
		view.camera_distance=zoom
		view.climate.reduce(zoom==24.)
		view.follow_player()
		await process_frame
		await mark_shot(folder,"player-behind-king-%d"%int(zoom))
		for part in original:
			part.material_override=paint
		var seen:=await silhouette_pixels()
		view.climate.player_view.hide_view()
		var hidden:=await silhouette_pixels()
		boss.visible=false
		var whole:=await silhouette_pixels()
		print("BOSS COVER ",zoom," m ",hidden," -> ",seen," / ",whole)
		assert(whole>250 and hidden<whole*.4 and seen>whole*.71)
		boss.visible=true
		for part in original:
			part.material_override=original[part]
	boss.position=view.player.position-Vector3(1,0,1)
	view.follow_player()
	assert(not view.climate.player_view.plate.visible)
	assert(view.climate.player_view.render_target_update_mode==SubViewport.UPDATE_DISABLED)
	boss.free()
	view.climate.reduce(false)
	view.camera_distance=saved
	view.follow_player()

func check_tree_cover(scene,folder: String) -> void:
	var v=scene.view
	var start: Vector3=v.player.position
	var distance: float=v.camera_distance
	v.player.position=Vector3(44.5,0.,-26.5)
	var paint:=StandardMaterial3D.new()
	paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color=Color.MAGENTA
	var mask: int=v.climate.PLAYER_LIGHT
	assert(v.climate.key_light.light_cull_mask==mask and (v.floor_node.layers & mask)==0)
	var attachment:=MeshInstance3D.new()
	v.simple.add_child(attachment)
	assert((attachment.layers & mask)!=0)
	attachment.free()
	var originals:={}
	for part in v.player.find_children("*","MeshInstance3D",true,false):
		assert((part.layers & mask)!=0)
		originals[part]=part.material_override
	var trees:=[]
	for group in scene.field.find_children("*","MultiMeshInstance3D",true,false):
		if group.visible and group.material_override==v.climate.leaves:
			assert((group.layers & mask)==0)
			trees.append(group)
	assert(not trees.is_empty())
	for zoom in [12.,19.,24.]:
		v.camera_distance=zoom
		v.follow_player()
		await mark_shot(folder,"sylvan-bough-%d"%int(zoom))
		for part in originals:
			part.material_override=paint
		var seen:=await silhouette_pixels()
		# If a tree is relocated, the test must not silently measure an empty path.
		v.climate.leaves.set_shader_parameter("focus",Vector3(0.,-200.,0.))
		var blocked:=await silhouette_pixels()
		v.follow_player()
		for tree in trees:
			tree.visible=false
		var whole:=await silhouette_pixels()
		for tree in trees:
			tree.visible=true
		for part in originals:
			part.material_override=originals[part]
		print("TREE COVER ",zoom," m ",blocked," -> ",seen," / ",whole)
		assert(whole>250 and blocked<whole*.7 and seen>whole*.85)
	v.player.position=start
	v.camera_distance=distance
	v.follow_player()

func check_hazards(scene,folder: String) -> void:
	var actor:=Node3D.new()
	scene.view.add_child(actor)
	var fx=scene.effects
	var old_contrast: bool=scene.Comfort.contrast
	var old_reduced: bool=scene.Comfort.reduced
	scene.Comfort.contrast=false
	var m={"kind":"M","elite":true,"move":8,"wind":20,"after":0,"x":19,"y":32,"aim":Vector2i(21,32)}
	actor.position=Vector3(19.5,0,-32.5)
	# A roaming mob may already face a diagonal when the warning is created.
	actor.rotation.y=.81
	fx.warning(actor,m)
	var tell=actor.get_node("Tell")
	var tile=tell.get_child(1)
	assert(tell.global_position==Vector3(19.5,.08,-32.5) and tile.mesh.size==Vector2(5,5))
	assert(tile.global_basis.is_equal_approx(Basis.IDENTITY))
	await mark_shot(folder,"cave-slam")
	actor.rotation.y=-1.23
	m.wind=0
	m.after=25
	fx.warning(actor,m)
	assert(tell.global_position==Vector3(21.5,.08,-32.5) and tile.mesh.size==Vector2(7,7))
	assert(tile.global_basis.is_equal_approx(Basis.IDENTITY))
	assert(tile.mesh.material.get_shader_parameter("stage")==fx.Mark.WAVE and not tell.get_child(0).visible)
	await mark_shot(folder,"cave-wave")
	scene.Comfort.contrast=true
	scene.Comfort.reduced=true
	var player: Vector3=scene.view.player.global_position
	fx.warning(actor,m,null,player)
	assert(tile.mesh.material.get_shader_parameter("strong"))
	var edge:=tile.mesh.material.next_pass as ShaderMaterial
	assert(edge.get_shader_parameter("strong") and edge.get_shader_parameter("span")==7.)
	assert(edge.get_shader_parameter("stage")==fx.Mark.WAVE)
	await mark_shot(folder,"cave-contrast")
	fx.warning(actor,m,null,player+Vector3(.38,0,-.23))
	assert(edge==tile.mesh.material.next_pass)
	assert(edge.get_shader_parameter("foot").is_equal_approx(Vector2(player.x+.38,player.z-.23)))
	m.after=0
	fx.warning(actor,m)
	assert(not tell.visible)
	scene.Comfort.contrast=false
	m.move=6
	m.wind=24
	fx.warning(actor,m)
	tell=actor.get_node("Tell")
	tile=tell.get_child(1)
	assert(tell.visible and tile.mesh.size==Vector2(3,3))
	assert(tile.global_basis.is_equal_approx(Basis.IDENTITY))
	assert(tile.mesh.material.get_shader_parameter("stage")==fx.Mark.WEB)
	assert(tell.get_child(0).scale==Vector3.ONE)
	await mark_shot(folder,"cave-web")
	m.wind=0
	m.after=60
	m.x=22
	actor.position.x=22.5
	actor.rotation.y=.47
	fx.warning(actor,m)
	assert(tell.visible and tile.mesh.material.get_shader_parameter("stage")==fx.Mark.SNARE)
	assert(tell.global_position==Vector3(21.5,.08,-32.5))
	await mark_shot(folder,"cave-snare")
	m.after=0
	fx.warning(actor,m)
	assert(not tell.visible)
	m.move=2
	m.after=20
	fx.warning(actor,m,null,player)
	tell=actor.get_node("Tell")
	assert(tell.visible and tell.get_child_count()==6 and tell.get_child(5).visible)
	# Rockfall hits the aimed cell plus four cardinal neighbours.
	var offsets:=[Vector3.ZERO,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]
	for i in offsets.size():
		var mark:=tell.get_child(i+1) as MeshInstance3D
		assert(mark.global_basis.is_equal_approx(Basis.IDENTITY))
		assert(mark.global_position.is_equal_approx(Vector3(21.5,.08,-32.5)+offsets[i]))
	assert(tell.get_child(1).mesh.material.get_shader_parameter("stage")==fx.Mark.ECHO)
	await mark_shot(folder,"cave-rockfall")
	m.after=19
	fx.warning(actor,m)
	assert(not tell.visible)
	m.move=10
	m.wind=16
	fx.warning(actor,m)
	assert(actor.get_node("Tell").get_child(1).mesh.size==Vector2(3,3))
	# A close slam can be fully covered by the attacker. Update the
	# viewer mask as the player leaves, without moving the reserved cell.
	m.merge({"kind":"B","name":"禁军","move":0,"wind":3,"after":0},true)
	fx.warning(actor,m,null,player)
	tell=actor.get_node("Tell")
	edge=tell.get_child(1).mesh.material.next_pass
	assert(edge.get_shader_parameter("through_body") and not tell.get_child(2).visible)
	assert(edge.get_shader_parameter("foot").is_equal_approx(Vector2(player.x,player.z)))
	m.after=4
	fx.warning(actor,m,null,player+Vector3.RIGHT)
	assert(tell.get_child(1).mesh.material.next_pass==edge and tell.get_child(5).visible)
	assert(edge.get_shader_parameter("foot").is_equal_approx(Vector2(player.x+1.,player.z)))
	assert(tell.global_position==Vector3(21.5,.08,-32.5))
	m.x=25
	fx.warning(actor,m,null,player)
	assert(not tell.get_child(1).mesh.material.next_pass.get_shader_parameter("through_body"))
	actor.free()
	scene.Comfort.reduced=old_reduced
	scene.Comfort.contrast=old_contrast

func check_ground_models() -> void:
	const Trays=preload("res://assets/ground_loot.gd")
	const Loot=preload("res://view/loot.gd")
	var recipes:={}
	var peak:=0
	for code in Trays.Catalogue.KEYS+[0,2000001,2000002,2000004,2000031,2100101,2100136,2000051,2000052]:
		var id: int=1065140 if code==65 else 1000001+code*1000 if code<1000 and code else code
		var part:=Trays.make(id)
		var shape:=Trays.shape(id)
		assert(part.mesh.get_surface_count()==1 and part.mesh.surface_get_material(0))
		assert(recipes.get(shape,part.mesh)==part.mesh)
		recipes[shape]=part.mesh
		peak=maxi(peak,part.mesh.surface_get_array_index_len(0)/3)
		var low:=INF
		for v: Vector3 in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var point:=part.transform*v
			assert(point.is_finite() and point.y>=0. and point.y<.64)
			low=minf(low,point.y)
		assert(low<.025)
		part.free()
	assert(peak<=280 and recipes.size()>=24)
	assert(Trays.shape(1001001)!=Trays.shape(1042001))
	assert(Trays.shape(2100001)!=Trays.shape(2100011))
	var drops:={}
	var actors:={}
	for i in 12:
		var actor:=Node3D.new()
		actor.position=Vector3(21.5,0,-32.5)
		actor.add_child(Trays.make(2000001+i%2))
		actors["d"+str(i)]=actor
		drops[i]={"at":Vector2i(21,32)}
	Loot.arrange(drops)
	var saved:=drops.duplicate(true)
	Trays.arrange(actors,drops)
	assert(saved==drops)
	var spots:={}
	for i in drops:
		var node: Node3D=actors["d"+str(i)]
		var p: Vector3=node.get_child(0).position
		assert(node.position==Vector3(21.5,0,-32.5) and Vector2(p.x,p.z).length()<.4)
		assert(not spots.has(p))
		spots[p]=i
	drops.erase(5)
	Trays.arrange(actors,drops)
	for i in drops:
		assert(spots[actors["d"+str(i)].get_child(0).position]==i)
	for marker in actors.values():
		marker.free()
	print("MINIATURE PASS ",recipes.size()," shapes, ",peak," max tris / 12 slots / stable removal")

func check_outer_loot(scene) -> void:
	var view=scene.view
	var camera: Camera3D=view.camera
	var old_zoom: float=view.camera_distance
	var loot=scene.journey.loot
	var cell: Vector2i=scene.shell.map_view.here
	scene.place("d989","aqua",cell,0,"",0.,{})
	var node: Node3D=scene.actors.d989
	loot.icons[989]={"at":cell}
	for zoom in [12.,19.,24.]:
		view.camera_distance=zoom
		view.follow_player()
		for sign_ in [-1.,1.]:
			var edge:=camera.unproject_position(node.position+camera.global_basis.x*.43*sign_+Vector3.UP*.09)
			assert(not view.hit_object(edge,node.position,.5,.4))
			loot.anchors[989]=edge
			assert(scene.actor_at(edge)=="d989")
			assert(scene.actor_at(edge+Vector2(sign_*8,0))=="")
			node.hide()
			assert(scene.actor_at(edge)=="")
			node.show()
			loot.anchors.erase(989)
			assert(scene.actor_at(edge)=="")
	loot.icons.erase(989)
	node.free()
	scene.actors.erase("d989")
	view.camera_distance=old_zoom
	view.follow_player()
	print("EDGE LOOT PASS both sides / three zooms / hidden / removed / outside")

func check_drop_labels(scene,folder: String) -> void:
	check_ground_models()
	var labels=preload("res://loot_labels.gd").new()
	root.add_child(labels)
	labels.size=Vector2(1280,720)
	labels.art=scene.journey.loot.art
	var camera=scene.view.camera
	var roster:=Control.new()
	roster.position=Vector2(22,17)
	roster.size=Vector2(266,188)
	var ui={"hud":{"roster":roster,"blocked":false},"chart":scene.journey.chart,"game":{"pointer":Vector2(-1,-1)}}
	var actors:={}
	var drops:={}
	var old_large: bool=scene.Comfort.large
	var old_chart: bool=ui.chart.visible
	ui.chart.show()
	for i in 12:
		var marker:=Node3D.new()
		marker.add_child(Node3D.new())
		actors["d"+str(i)]=marker
		drops[i]={"title":"%d AQUA"%(i+1) if i%3==0 else "精灵长弓","coin":i+1 if i%3==0 else 0,"icon":0 if i%3==0 else 5,"grade":0 if i%3==0 else 4,"plus":i,"priority":1 if i%3==0 else i%4}
	for big in [false,true]:
		scene.Comfort.large=big
		for distance in [12.,24.,19.]:
			var player: Vector3=camera.project_position(Vector2(640,410),distance)
			for anchor in [Vector2(1000,148),Vector2(30,160),Vector2(1178,603),Vector2(638,160),Vector2(533,385),Vector2(742,380),Vector2(640,405)]:
				for marker in actors.values():
					marker.position=camera.project_position(anchor,distance)-Vector3.UP*.18
				labels.refresh(actors,camera,drops,ui,player)
				assert(labels.boxes.size()==12 and labels.font_px==(19 if big else 15))
				assert(labels.titles[0]=="1 AQUA" and labels.titles[1].ends_with("精灵长弓 +1"))
				for h in [0.,1.,2.]:
					assert(labels.player_box.has_point(camera.unproject_position(player+Vector3.UP*h)))
				for eid in drops:
					var box: Rect2=labels.boxes[eid]
					assert(labels.hit(box.get_center())==eid)
					var mark: int=0 if eid%3==0 else eid%4
					assert(labels.claim(labels.icons[eid])==mark)
					assert((labels.badge_width(labels.icons[eid])>0)==(mark>0))
					assert(labels.hit(Vector2(box.end.x-6,box.get_center().y))==eid)
					assert(not labels.player_box.intersects(box))
					assert(not roster.get_rect().intersects(box) and not ui.chart.get_rect().intersects(box))
					assert(labels.get_rect().encloses(box) and box.end.y<491)
					for other in drops:
						assert(eid==other or not box.grow(1).intersects(labels.boxes[other]))
			var mid: Vector2=labels.player_box.get_center()
			var left:=mid+Vector2.LEFT*260.
			var above:=mid+Vector2.UP*260.
			assert(is_equal_approx(labels.leader_end(left,mid+Vector2.RIGHT*260.).x,labels.player_box.position.x))
			assert(is_equal_approx(labels.leader_end(above,mid).y,labels.player_box.position.y))
			assert(labels.leader_end(left,left+Vector2.DOWN*100.)==left+Vector2.DOWN*100.)
			var first: Rect2=labels.boxes[0]
			ui.game.pointer=first.get_center()
			var dx: float=-4. if first.get_center().x>640. else 4.
			for marker in actors.values():
				marker.position=camera.project_position(Vector2(640.+dx,405),distance)-Vector3.UP*.18
			labels.refresh(actors,camera,drops,ui,player)
			assert(labels.hit(labels.pointer)==0)
			ui.game.pointer=Vector2(-1,-1)
		await mark_shot(folder,"loot-large" if big else "loot-normal")
	labels.refresh(actors,camera,{},ui,scene.view.player.position)
	assert(labels.boxes.is_empty() and labels.titles.is_empty() and labels.anchors.is_empty() and not labels.player_box.has_area())
	labels.refresh(actors,camera,drops,ui,scene.view.player.position)
	assert(labels.boxes.size()==12)
	ui.hud.blocked=true
	labels.refresh(actors,camera,drops,ui,scene.view.player.position)
	assert(labels.boxes.is_empty() and not labels.player_box.has_area())
	for marker in actors.values():
		marker.free()
	roster.free()
	labels.free()
	scene.Comfort.large=old_large
	ui.chart.visible=old_chart
	print("LOOT PASS 12 items / 7 positions / 2 font sizes / 3 zoom levels / player clearance / priority badges")

# The field approach must remain clear for a low enemy beside the rails.
# Compare only the same wolf, with and without decorative vegetation.
func check_farm_cover(scene) -> void:
	var view=scene.view
	var start: Vector3=view.player.position
	var pos: Vector2=view.grid.pos
	var distance: float=view.camera_distance
	var paint:=StandardMaterial3D.new()
	paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color=Color.MAGENTA
	var growth: Array=scene.field.find_children("*","MultiMeshInstance3D",true,false).filter(func(n):return n.visible)
	for x in [16,26]:
		view.grid.pos=Vector2(x+.5,36.5)
		view.player.position=scene.field_ground.world(view.grid.pos)
		scene.place("m903","wolf",Vector2i(x,37),0,"",0.,{})
		var wolf: Node3D=scene.actors.m903
		wolf.rotation.y=0.
		wolf.get_child(0).set_process(false)
		for part in wolf.find_children("*","MeshInstance3D",true,false):
			part.material_override=paint
		for zoom in [12.,24.]:
			view.camera_distance=zoom
			view.follow_player()
			var click: Vector2=view.camera.unproject_position(wolf.position+Vector3.UP*.5)
			assert(scene.actor_at(click)=="m903")
			var seen:=await silhouette_pixels()
			for layer in growth:
				layer.visible=false
			var whole:=await silhouette_pixels()
			for layer in growth:
				layer.visible=true
			assert(whole>240 and seen>=whole*.92)
			print("HARVEST PASS ",x," ",zoom," m ",seen," / ",whole)
		scene.actors.erase("m903")
		wolf.free()
	view.camera_distance=distance
	view.grid.pos=pos
	view.player.position=start
	view.follow_player()

# This angle puts the stonecutter's tree squarely in front of her. Check
# actual body picks, then compare her silhouette with the same camera and
# the foreground foliage hidden. The player keeps their normal cutaway.
func check_stonecutter(scene) -> void:
	var view=scene.view
	var c=scene.shell.map_view
	var saved: Array=[view.player.position,view.grid.pos,view.camera_distance,c.here,scene.shell.hp,c.bell.choice]
	var mason: Node3D=view.props[c.bell.at(7)]
	var paint:=StandardMaterial3D.new()
	paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color=Color.MAGENTA
	var masks:={}
	for part in mason.find_children("*","MeshInstance3D",true,false):
		masks[part]=part.material_override
	var growth: Array=view.scenery.find_children("Grove_olive*","MultiMeshInstance3D",true,false)
	assert(not masks.is_empty() and not growth.is_empty())
	scene.shell.hp=100
	c.here=Vector2i(30,32)
	view.grid.pos=Vector2(c.here)+Vector2(.5,.5)
	view.player.position=view.grid.world(view.grid.pos)
	for distance in [12.,19.,24.]:
		view.camera_distance=distance
		view.follow_player()
		var point: Vector2=view.camera.unproject_position(mason.global_position+Vector3.UP)
		assert(scene.journey.pick(point))
		assert(c.bell.opened and c.bell.choice==7)
		scene.journey.close()
		if DisplayServer.get_name()=="headless":
			continue
		var offset:=roundi(point.x-root.get_visible_rect().size.x*.5)
		for part in masks:
			part.material_override=paint
		var visible_pixels:=await silhouette_pixels(offset)
		for tree in growth:
			tree.hide()
		var total:=await silhouette_pixels(offset)
		for tree in growth:
			tree.show()
		for part in masks:
			part.material_override=masks[part]
		print("MASON ",distance," m ",visible_pixels," / ",total)
		assert(total>150 and visible_pixels>total*.91)
	view.player.position=saved[0]
	view.grid.pos=saved[1]
	view.camera_distance=saved[2]
	c.here=saved[3]
	scene.shell.hp=saved[4]
	c.bell.choice=saved[5]
	view.follow_player()
	print("MASON PASS body picks at three zooms")

func check_gate_sign(scene) -> void:
	var view=scene.view
	var camera: Camera3D=view.camera
	var region:=preload("res://region.gd")
	var target: Vector2i=scene.shell.map_view.chart.LION_EXIT
	var sign: Label3D
	for anchor in scene.exits.get_children():
		var label:=anchor.get_node_or_null("Destination") as Label3D
		if label and label.get_meta("exit_at")==target:
			sign=label
	assert(sign and sign.no_depth_test and sign.is_visible_in_tree())
	assert(not view.props[target].get_node("GateName").visible)
	var old_pos: Vector2=view.grid.pos
	var old_player: Vector3=view.player.position
	var zoom: float=view.camera_distance
	var large: bool=scene.Comfort.large
	var miss:=Vector2i(-1,-1)
	var prior:=0
	for big in [false,true]:
		scene.Comfort.large=big
		scene.journey.text_size()
		assert(sign.font_size>prior)
		prior=sign.font_size
		for distance in [12.,19.,24.]:
			view.grid.pos=Vector2(48.5,56.5)
			view.player.position=view.grid.world(view.grid.pos)
			view.camera_distance=distance
			view.follow_player()
			var half:=sign.font.get_string_size(sign.text,HORIZONTAL_ALIGNMENT_LEFT,-1,sign.font_size).x*sign.pixel_size*.5
			for side: float in [-1.,1.]:
				var pad:=camera.global_basis.x*side*half
				var hit:=camera.unproject_position(sign.global_position+pad*.92)
				assert(region.destination_at(scene.exits,camera,hit)==target)
				assert(scene.journey.pick(hit))
				var beyond:=camera.unproject_position(sign.global_position+pad*1.12)
				assert(region.destination_at(scene.exits,camera,beyond)==miss)
				sign.hide()
				assert(region.destination_at(scene.exits,camera,hit)==miss)
				sign.show()
	scene.Comfort.large=large
	scene.journey.text_size()
	view.player.position=view.grid.world(Vector2(48.5,28.5))
	view.follow_player()
	var off:=camera.unproject_position(sign.global_position)
	assert(not camera.get_viewport().get_visible_rect().has_point(off))
	assert(region.destination_at(scene.exits,camera,off)==miss)
	view.grid.pos=old_pos
	view.player.position=old_player
	view.camera_distance=zoom
	view.follow_player()
	print("GATE PASS text ends, outside, hidden, offscreen, 2 font sizes, 3 zoom levels")

func check_mine(scene) -> void:
	const Relief = preload("res://assets/relief.gd")
	var cell=scene.shell.map_view
	var sector: float=scene.view.climate.ground.get_shader_parameter("sector_width")
	var gems: Dictionary={}
	var counts: Dictionary={}
	for key in Relief.GEODES:
		var mesh: Mesh=Relief.new().build(key)
		assert(mesh.get_surface_count()==1 and mesh.surface_get_array_index_len(0)<=3*720)
		assert(mesh.get_aabb().end.y<1.5 and mesh.get_aabb().position.y<=0.)
		gems[mesh]=key
		counts[key]=0
	for layer in scene.field.find_children("*","MultiMeshInstance3D",true,false):
		var group: MultiMesh=layer.multimesh
		if group.mesh not in gems:
			continue
		var key: String=gems[group.mesh]
		counts[key]+=group.instance_count
		if DisplayServer.get_name()=="headless":
			continue
		for i in group.instance_count:
			var p:=group.get_instance_transform(i).origin
			assert(cell.ground_at(floori(p.x),floori(-p.z)))
			assert(absf(-p.z-32.5)>2.5)
			assert(Relief.GEODES.keys()[floori(p.x/sector)]==key)
	for n in counts.values():
		assert(n>0 and n<=7)
	print("MINE PASS ",counts)

func check_low_obstacles(scene,area: String) -> void:
	var stone:=area in ["cave","sands","frostvalley","wasteland"]
	var mesh:=preload("res://assets/masonry.gd").new().model("sill" if stone else "hurdle",area)
	var bounds:=mesh.get_aabb()
	assert(bounds.end.y<.50 and bounds.position.y<=0.)
	assert(bounds.position.x>=-.5 and bounds.end.x<=.5)
	assert(bounds.size.z<.5 and mesh.get_surface_count()==1)
	var remaining: Dictionary=scene.barriers.edges.duplicate()
	var count:=0
	for layer in scene.field.find_children("*","MultiMeshInstance3D",true,false):
		var group: MultiMesh=layer.multimesh
		if group.mesh!=mesh:
			continue
		count+=group.instance_count
		if DisplayServer.get_name()=="headless":
			continue
		for i in group.instance_count:
			var tr:=group.get_instance_transform(i)
			var p:=Vector2(tr.origin.x,-tr.origin.z)
			var x_axis:=absf(tr.basis.x.x)>.99
			var delta:=Vector2.DOWN*.5 if x_axis else Vector2.RIGHT*.5
			var a:=Vector2i((p-delta).floor())
			var b:=Vector2i((p+delta).floor())
			assert(remaining.erase(Vector4i(a.x,a.y,b.x,b.y)))
	assert(count==scene.barriers.edges.size())
	assert(DisplayServer.get_name()=="headless" or remaining.is_empty())
	print("VAULT PASS ",area," ",count," rails, ",mesh.surface_get_array_index_len(0)/3," triangles")

func check_tower_paving(scene) -> void:
	var c=scene.shell.map_view
	var centre:=Vector2(24.5,26.5)
	var radius: float=scene.view.climate.ground.get_shader_parameter("dais_radius")
	assert(radius>=0. and radius<=4.75)
	for y in range(21,32):
		for x in range(19,30):
			if not c.ground_at(x,y):
				var corner:=Vector2(x,y)
				assert(centre.clamp(corner,corner+Vector2.ONE).distance_to(centre)>=radius)
	var socket:=preload("res://assets/relief.gd").new().build("socket")
	assert(socket.get_aabb().end.y<.08)
	var points: Array[Vector2i]=[]
	for cell in c.tower_data().points:
		points.append(Vector2i(cell[0],cell[1]))
	var count:=0
	for layer in scene.field.find_children("*","MultiMeshInstance3D",true,false):
		var group: MultiMesh=layer.multimesh
		if group.mesh!=socket:
			continue
		assert(layer.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		count+=group.instance_count
		if DisplayServer.get_name()=="headless":
			continue
		for i in group.instance_count:
			var anchor:=group.get_instance_transform(i).origin
			var cell:=Vector2i(floori(anchor.x),floori(-anchor.z))
			assert(points.has(cell))
			assert(Vector3(cell.x+.5,0.,-cell.y-.5).is_equal_approx(anchor))
			points.erase(cell)
	assert(count==c.tower_data().points.size())
	print("TOWER PAVING PASS floor ",c.tower_floor," radius ",radius," sockets ",count)

func check_tower_receipt(scene,folder: String) -> void:
	var s=scene.shell
	var f=s.field_mouse
	var text: String="第 9 层首通，已满级，本层无经验。谐音碎片 ×1 已存入背包 → 暂存。"
	var message: String="高塔  "+text
	var frame: PackedByteArray=s._q(3,0)+s._str(5,"高塔")+s._str(6,text)
	s._on_frame(s.MSG_TEXT,frame)
	var until: int=f.server_until
	assert(until>Time.get_ticks_msec()+7000)
	f.notice("已拾取")
	scene.view.notice_until=0
	scene.refresh_prompt(until-7600)
	assert(scene.view.prompt.visible and scene.view.prompt.text==message)
	scene.refresh_prompt(until-6300)
	assert(scene.view.prompt.text=="已拾取")
	scene.refresh_prompt(until-4500)
	assert(scene.view.prompt.text==message)
	f.leave()
	scene.refresh_prompt(until-100)
	assert(scene.view.prompt.text==message and scene.view.prompt.visible)
	f.ward_end=until
	scene.refresh_prompt(until-100)
	assert(scene.view.prompt.position.x>143)
	f.ward_end=0
	scene.refresh_prompt(until-100)
	assert(scene.view.prompt.position.x==22)
	scene.view.hud.get_parent().visible=true
	await process_frame
	await mark_shot(folder,"tower-reward")
	print("RECEIPT RECT ",scene.view.prompt.get_rect()," MIN ",scene.view.prompt.get_combined_minimum_size())
	assert(scene.view.prompt.position.y>=490 and scene.view.prompt.get_rect().end.y<578)
	scene.view.hud.get_parent().visible=false
	scene.refresh_prompt(until)
	assert(not scene.view.prompt.visible)
	var unlock: String="第6招已解锁。点击技能格可绑定右键。"
	var reward: String="第 10 层首通，经验 +12096。卫队图样 ×1 已存入背包 → 暂存。"
	var reward_frame: PackedByteArray=s._q(3,0)+s._str(5,"高塔")+s._str(6,reward)
	s._on_frame(s.MSG_TEXT,s._q(3,0)+s._str(5,"技能")+s._str(6,unlock))
	# Stagger the two server clocks without introducing a real test delay.
	f.server_until-=350
	var first_end: int=f.server_until
	s._on_frame(s.MSG_TEXT,reward_frame)
	s._on_frame(s.MSG_TEXT,reward_frame)
	var both: String="高塔  "+reward+"\n技能  "+unlock
	until=f.server_until
	assert(f.active_notice(until-7600)==both and f.active_notice(until-4800)==both)
	f.notice("已拾取")
	assert(f.active_notice(until-7600)==both and f.active_notice(until-6300)=="已拾取")
	f.leave()
	f.ward_end=until
	scene.view.hud.get_parent().visible=true
	scene.refresh_prompt(until-4500)
	await process_frame
	assert(scene.view.prompt.text==both and scene.view.prompt.visible)
	assert(scene.view.prompt.position.x==155 and scene.view.prompt.get_rect().end.y<=572)
	await mark_shot(folder,"tower-skill-reward")
	assert(f.active_notice(first_end)=="高塔  "+reward and f.active_notice(until)=="")
	f.server_until-=2000
	f.system_notice("练级  "+"请按出口前往下一张地图。".repeat(6))
	scene.refresh_prompt(f.server_until-7800)
	await process_frame
	scene.refresh_prompt(f.server_until-7700)
	print("LONG RECEIPT ",scene.view.prompt.get_rect()," lines ",scene.view.prompt.get_line_count()," wrap ",scene.view.prompt.autowrap_mode," previous ",f.paired_until)
	assert(not f.paired_until and scene.view.prompt.size.x<=960 and scene.view.prompt.get_line_count()>1)
	assert(scene.view.prompt.get_rect().end.y<=572)
	f.system_notice("高塔  已到账")
	f.server_until-=2000
	f.system_notice("技能  已解锁")
	scene.refresh_prompt(f.server_until-7800)
	assert(scene.view.prompt.text=="技能  已解锁" and scene.view.prompt.size.x<500)
	scene.view.hud.get_parent().visible=false
	s._reset_result()
	assert(s.field_mouse.active_notice(until-7000).is_empty())
	print("RECEIPT PASS notice / pickup / floor transition / skill and reward / wrapping / timeout / character change")

func check_ground_handoff(scene) -> void:
	# Deliver the actual CAST signal, then interleave the skill hit, a
	# stale receipt and a new basic against the same stationary target.
	var s=scene.shell
	scene.active=true
	s.live_scene=91
	s.hp=100
	for row in [[203,6,6],[302,6,6],[203,0,20],[203,21,20]]:
		var id: int=row[0]
		var body: PackedByteArray=s._u32(1,91)+s._u32(2,101)+s._u32(5,id)+s._u8(6,3)
		body+=s._q(7,120)+s._q(9,140 if id==203 else 120)
		body+=s._u16(15,2000)+s._u16(18,82)+s._u16(19,130)+s._u16(20,20)
		if row[1]:
			body+=s._u16(22,row[1])
		scene.pending_area=Vector2i(101,id)
		var before:=Time.get_ticks_msec()
		s._on_frame(s.MSG_CAST,body)
		assert(scene.pending_area==Vector2i.ZERO)
		assert(scene.skill_motion_until>=before+row[2]*50)
		assert(scene.skill_motion_until<=Time.get_ticks_msec()+row[2]*50)
		scene.clear_effects()
	var foe:=Node3D.new()
	foe.add_child(Node3D.new())
	scene.add_child(foe)
	scene.actors["m9602"]=foe
	scene.predicted_target=9602
	scene.predicted_seq=102
	scene.impact_at=Time.get_ticks_msec()+450
	scene.last_skill=0
	scene.aim_valid=true
	var c=s.map_view
	var old_swing: int=c.swing_eid
	var total: int=scene.effects.numbers
	var flat: int=c.fx.numbers.size()
	c.mobs.append({"eid":9602,"x":20,"y":32})
	var burn: PackedByteArray=s._u32(2,101)+s._u32(4,9602)+s._u32(5,201)+s._u16(8,0)+s._q(9,18)+s._u32(11,100)+s._u8(13,1)
	s._on_frame(s.MSG_HIT,s._u32(1,90)+burn+s._q(6,140))
	assert(scene.effects.numbers==total and c.fx.numbers.size()==flat)
	for tick in [140,160]:
		s._on_frame(s.MSG_HIT,s._u32(1,91)+burn+s._q(6,tick))
		assert(scene.effects.get_child(-1).text=="余焰 18" and c.fx.numbers.back().text=="余焰 −18")
		assert(scene.predicted_target==9602 and scene.predicted_seq==102 and scene.aim_valid)
		assert(not foe.has_meta("impact_until") and c.swing_eid==old_swing)
	assert(scene.effects.numbers==total+2 and c.fx.numbers.size()==flat+2)
	c.mobs.pop_back()
	print("EMBER PASS two receipts / old scene / no recoil / basic preserved")
	for skill in [203,302]:
		s.hit_confirmed.emit(9602,37,false,skill,101)
		assert(scene.predicted_target==9602 and scene.predicted_seq==102)
		s.hit_confirmed.emit(0,0,false,skill,101)
		assert(scene.predicted_target==9602 and scene.aim_valid)
	s.hit_confirmed.emit(9602,20,false,0,99)
	assert(scene.predicted_target==9602)
	s.hit_confirmed.emit(9602,20,false,0,102)
	assert(scene.predicted_target==0 and scene.predicted_seq==0)
	scene.actors.erase("m9602")
	scene.clear_effects()
	foe.queue_free()
	print("GROUND HANDOFF PASS meteor / arrow rain / legacy / stale / miss / basic")

class TravelProbe:
	var requests: Array[Vector2i]=[]
	func travel(at: Vector2i) -> void:
		requests.append(at)

func check_route_cells(scene) -> void:
	var c=scene.shell.map_view
	var chart=scene.journey.chart
	for route in [
		["cave",384,Vector2i(528,96)],
		["frostvalley",384,Vector2i(528,96)],
		["frostvalley",0,Vector2i(72,80)],
		["sands",576,Vector2i(720,96)],
	]:
		var key: String=route[0]
		var start: int=route[1]
		var goal: Vector2i=route[2]
		c.open_at(key,Vector2i(start+8,32))
		for expanded in [false,true]:
			chart.resize_map(expanded)
			chart.refresh()
			var point: Vector2=chart.marker(goal)
			assert(chart.area.has_point(point) and chart.grid_cell(point)==goal)
			assert(chart.local_cell(point)==Vector2i(goal.x-start,127-goal.y))
			assert(chart.grid_cell(chart.area.position)==Vector2i(start,127))
			assert(chart.grid_cell(chart.area.end-Vector2(.1,.1))==Vector2i(start+191,0))
			assert(c.walkable(goal.x,goal.y))
			assert(chart.near_pin(point).is_empty())
			assert(chart.detour_cell()==(goal if expanded else Vector2i.ZERO))
		var probe:=TravelProbe.new()
		var click:=InputEventMouseButton.new()
		click.position=chart.DETOUR_BUTTON.get_center()
		click.pressed=true
		click.button_index=MOUSE_BUTTON_RIGHT
		chart.ui=probe
		chart._gui_input(click)
		assert(chart.expanded and probe.requests.is_empty())
		click.button_index=MOUSE_BUTTON_LEFT
		if start==0:
			c.here=Vector2i(13,37)
			assert(chart.detour_cell()==goal)
			for other in [Vector2i(14,32),Vector2i(8,26),Vector2i(392,32)]:
				c.here=other
				chart._gui_input(click)
				assert(chart.expanded and probe.requests.is_empty())
			c.here=Vector2i(8,32)
		var portal:=goal+Vector2i(-12,12)
		c.portals[portal]="迷宫入口"
		chart._gui_input(click)
		assert(chart.expanded and probe.requests.is_empty() and chart.detour_cell()==Vector2i.ZERO)
		c.portals.erase(portal)
		chart._gui_input(click)
		chart.ui=scene.journey
		assert(not chart.expanded and probe.requests==[goal])
		c.here=goal
		chart.resize_map(true)
		chart.refresh()
		assert(chart.detour_cell()==Vector2i.ZERO)
	chart.resize_map(false)
	print("MAP ROUTE PASS four regions / both scales / manual detour / portal and position guards")

class TrainingProbe:
	const Comfort=preload("res://ui/comfort.gd")
	var active:=true
	var requests: Array[Vector2i]=[]
	var walking:=false
	func go(at: Vector2i,_level:=0,walk:=false) -> void:
		walking=walk
		requests.append(at)

class WalkProbe:
	var map_view
	var requests: Array[Vector2i]=[]
	func _server_move(at: Vector2i) -> void:
		requests.append(at)

func check_camp_clicks(scene) -> void:
	var ui=scene.journey
	var c=scene.shell.map_view
	var chart=ui.chart
	var walk:=WalkProbe.new()
	walk.map_view=c
	var probe:=TrainingProbe.new()
	ui.game=probe
	var click:=InputEventMouseButton.new()
	click.pressed=true
	click.button_index=MOUSE_BUTTON_LEFT
	var checked:=0
	for key in ["grassland","greenmarch","shadowmoor","cave","frostvalley","elfwood","sands","wasteland"]:
		for region in c.chart.SLOTS[key].size():
			var start: int=region*192
			c.open_at(key,Vector2i(start+24,32))
			for big in [false,true]:
				chart.resize_map(big)
				chart.refresh()
				for at in c.chart.EXITS[key]:
					var pos: Vector2=chart.marker(at)
					if chart.area.has_point(pos):
						var exit_pin: Dictionary=chart.near_pin(pos)
						assert(exit_pin.action==chart.EXIT and exit_pin.cell==at)
						if big:
							assert(chart.near_pin(exit_pin.label.get_center())==exit_pin)
				for x in [8,183]:
					var at:=Vector2i(start+x,32)
					var pos: Vector2=chart.marker(at)
					assert(chart.grid_cell(pos)==at and c.safe_at(at) and c.walkable(at.x,at.y))
					var pin: Dictionary=chart.near_pin(pos)
					assert(pin.is_empty() or pin.cell==at)
					if not big:
						assert(pin.get("action")!=chart.CAMP)
						for dx in range(-1,2):
							for dy in range(-1,2):
								assert(chart.near_pin(pos+Vector2(dx,dy)).get("action")!=chart.EXIT)
						if pin.is_empty():
							walk.requests.clear()
							c.chart.navigate(walk,chart.local_cell(pos))
							assert(walk.requests==[at])
						continue
					assert(not pin.is_empty())
					checked+=1
					if pin.action!=chart.CAMP:
						assert(pin.title=="担架交接")
						continue
					assert(pin.label.has_area() and chart.near_pin(pin.label.get_center())==pin)
					click.position=pin.label.get_center()
					probe.requests.clear()
					if key=="wasteland" and start==0 and x==8:
						c.portals[at]="迷宫入口"
						chart._gui_input(click)
						assert(chart.expanded and probe.requests.is_empty())
						assert(chart.near_pin(pos).action==-6)
						c.portals.erase(at)
						chart.refresh()
					chart._gui_input(click)
					assert(not chart.expanded and probe.requests==[at])
					chart.resize_map(true)
	chart.resize_map(false)
	ui.game=scene
	assert(checked==46)
	print("CAMP CLICK PASS 23 regions / 46 centres / exit labels / minimap / quest / stale portal")

func check_lava_turn(scene) -> void:
	var ui=scene.journey
	var s=scene.shell
	var c=s.map_view
	var chart=ui.chart
	var saved: int=s.live_level
	var probe:=TrainingProbe.new()
	var turn:=Vector2i(38,30)
	var option:="先绕开战犬    (38, 30)"
	var click:=InputEventMouseButton.new()
	click.pressed=true
	click.button_index=MOUSE_BUTTON_LEFT
	click.position=chart.DETOUR_BUTTON.get_center()
	ui.game=probe
	c.open_at("wasteland",Vector2i(39,13))
	s.live_level=155
	chart.resize_map(false)
	chart.refresh()
	assert(chart.detour_cell()==Vector2i.ZERO)
	chart.resize_map(true)
	for level in [154,155,161,162]:
		s.live_level=level
		for dx in range(-3,4):
			for dy in range(-3,4):
				c.here=Vector2i(39+dx,13+dy)
				var allowed: bool=level in [155,161] and maxi(absi(dx),absi(dy))<=2
				assert(chart.detour_cell()==(turn if allowed else Vector2i.ZERO))
	c.here=Vector2i(39,13)
	s.live_level=155
	chart.refresh()
	var ring:=Rect2(chart.marker(turn)-Vector2(12,12),Vector2(24,24))
	for label in chart.labels:
		assert(not ring.intersects(label))
	var portal:=turn+Vector2i(12,-12)
	c.portals[portal]="迷宫入口"
	chart._gui_input(click)
	assert(chart.expanded and probe.requests.is_empty())
	c.portals.erase(portal)
	chart._gui_input(click)
	assert(not chart.expanded and probe.requests==[turn])
	ui.destinations()
	c.here=Vector2i(48,13)
	ui.options[option].pressed.emit()
	assert(not ui.options.has(option) and probe.requests==[turn])
	c.here=Vector2i(39,13)
	ui.destinations()
	ui.options[option].pressed.emit()
	assert(probe.requests==[turn,turn] and ui.mode.is_empty())
	c.here=turn
	ui.destinations()
	assert(not ui.options.has(option))
	ui.options["前往  熔岩区 西营"].pressed.emit()
	assert(probe.requests==[turn,turn,Vector2i(200,32)])
	ui.game=scene
	s.live_level=saved
	print("LAVA TURN PASS 25 cells / levels / portal / stale / separate west camp click")

func check_prison_turn(scene) -> void:
	var ui=scene.journey
	var s=scene.shell
	var c=s.map_view
	var chart=ui.chart
	var saved: int=s.live_level
	var probe:=TrainingProbe.new()
	var turn:=Vector2i(272,96)
	var option:="先绕开混沌领主    (272, 96)"
	var click:=InputEventMouseButton.new()
	click.pressed=true
	click.button_index=MOUSE_BUTTON_LEFT
	click.position=chart.DETOUR_BUTTON.get_center()
	ui.game=probe
	c.open_at("wasteland",Vector2i(200,32))
	chart.resize_map(true)
	for level in [1,155,171,200]:
		s.live_level=level
		for x in range(194,214):
			for y in range(26,39):
				c.here=Vector2i(x,y)
				var allowed:=absi(y-32)<=5 and mini(absi(x-200),absi(x-207))<=5
				assert(chart.detour_cell()==(turn if allowed else Vector2i.ZERO))
	s.live_level=155
	c.here=Vector2i(207,32)
	chart.refresh()
	var portal:=turn+Vector2i(-12,12)
	c.portals[portal]="迷宫入口"
	chart._gui_input(click)
	assert(chart.expanded and probe.requests.is_empty())
	c.portals.erase(portal)
	chart._gui_input(click)
	assert(not chart.expanded and probe.requests==[turn])
	ui.destinations()
	# Both turns are eligible at 155. A stale page must not start the other one.
	c.here=Vector2i(39,13)
	ui.options[option].pressed.emit()
	assert(not ui.options.has(option) and probe.requests==[turn])
	c.here=Vector2i(200,32)
	ui.destinations()
	ui.options[option].pressed.emit()
	assert(probe.requests==[turn,turn] and ui.mode.is_empty())
	c.here=turn
	ui.destinations()
	assert(not ui.options.has(option))
	ui.options["前往  地下监牢 西营"].pressed.emit()
	assert(probe.requests==[turn,turn,Vector2i(392,32)])
	ui.game=scene
	s.live_level=saved
	print("PRISON TURN PASS west camp / hounds / edges / level independent / portal / stale / manual onward")

func check_walking_turns(scene) -> void:
	var ui=scene.journey
	var c=scene.shell.map_view
	var chart=ui.chart
	var probe:=TrainingProbe.new()
	var click:=InputEventMouseButton.new()
	click.pressed=true
	click.button_index=MOUSE_BUTTON_LEFT
	ui.game=probe
	for start in [384,576]:
		var turn:=Vector2i(start+128,96)
		c.open_at("wasteland",Vector2i(start+8,32))
		chart.resize_map(true)
		for dx in range(2,23):
			for dy in range(-6,7):
				c.here=Vector2i(start+dx,32+dy)
				var valid:=absi(dy)<=5 and mini(absi(dx-8),absi(dx-16))<=5
				assert(chart.detour_cell()==Vector2i.ZERO)
				assert(chart.detour_cell(true)==(turn if valid else Vector2i.ZERO))
		c.here=Vector2i(start+16,32)
		chart.refresh()
		probe.requests.clear()
		click.position=chart.DETOUR_BUTTON.get_center()
		for ctrl in [false,true]:
			click.ctrl_pressed=ctrl
			click.shift_pressed=ctrl
			chart._gui_input(click)
			assert(chart.expanded and probe.requests.is_empty())
		click.shift_pressed=false
		var portal:=turn+Vector2i(-12,12)
		c.portals[portal]="迷宫入口"
		chart._gui_input(click)
		assert(chart.expanded and probe.requests.is_empty())
		c.portals.erase(portal)
		chart._gui_input(click)
		assert(not chart.expanded and probe.requests==[turn] and probe.walking)
		c.here=turn
		for shift in [false,true]:
			chart.resize_map(true)
			var east:=Vector2i(start+183,32)
			click.position=chart.marker(east)
			click.shift_pressed=shift
			chart._gui_input(click)
			assert(probe.requests.back()==east and probe.walking!=shift)
	ui.game=scene
	print("WALKING TURNS PASS two zones / slow only / shift / portals / separate camp")

func check_training_stops(scene) -> void:
	var ui=scene.journey
	var s=scene.shell
	var c=s.map_view
	var chart=ui.chart
	var saved: Array=[s.live_job,s.live_level,s.field_mouse.books]
	var probe:=TrainingProbe.new()
	ui.game=probe
	s.live_job=3
	s.field_mouse.books=16
	var click:=InputEventMouseButton.new()
	click.pressed=true
	click.button_index=MOUSE_BUTTON_LEFT
	var checked:=0
	for row in [
		["cave",0,24,29,["幼蛛"]],
		["cave",192,38,42,["壁蛛","盲蝠"]],
		["cave",384,47,50,["弓卫","甲虫"]],
		["frostvalley",192,56,60,["雪卫"]],
		["frostvalley",384,69,72,["雪灵","冰卫"]],
		["sands",0,101,104,["礁蟹"]],
		["sands",192,119,123,["鱼群"]],
		["sands",576,138,145,["等深海守卫"]],
		["wasteland",0,151,154,["等战犬"]],
		["wasteland",192,155,161,["等焰犬"]],
		["wasteland",384,171,175,["等狱卒"]],
		["wasteland",576,181,190,["等盾卫"]],
		["wasteland",768,191,199,["等黑卫"]],
		["elfwood",384,89,93,["腐木","毒蕨"]],
		["elfwood",192,78,82,["树人"]],
	]:
		c.open_at(row[0],Vector2i(row[1]+8,32))
		s.field_mouse.books=32 if row[0]=="wasteland" else 16
		for level in [row[2]-1,row[3]+1]:
			s.live_level=level
			assert(ui.Itinerary.training_stops(c,s).is_empty())
		s.live_level=row[2]
		var stops: Dictionary=ui.Itinerary.training_stops(c,s)
		assert(stops.keys()==row[4])
		s.live_level=row[3]
		assert(ui.Itinerary.training_stops(c,s)==stops)
		for title in stops:
			var at: Vector2i=stops[title]
			chart.resize_map(false)
			chart.refresh()
			assert(chart.near_pin(chart.marker(at)).is_empty())
			chart.resize_map(true)
			var pin: Dictionary=chart.near_pin(chart.marker(at))
			assert(pin.action==chart.TRAINING and pin.title==title and pin.label.has_area())
			if title=="等焰犬":
				assert(at==Vector2i(207,32) and "大生命药" in pin.detail)
				var camp: Dictionary=chart.near_pin(chart.marker(Vector2i(200,32)))
				assert(camp.action==chart.CAMP and chart.near_pin(camp.label.get_center())==camp)
			if title=="等狱卒":
				assert(at==Vector2i(400,32) and "165 级" in pin.detail)
			if title=="等盾卫":
				assert(at==Vector2i(592,32) and "180 级" in pin.detail)
			if title=="等黑卫":
				assert(at==Vector2i(784,32) and "195 级" in pin.detail)
			if title=="等深海守卫":
				assert(at==Vector2i(635,32) and "海将" in pin.detail)
				var boss: Dictionary=chart.near_pin(chart.marker(Vector2i(644,32)))
				assert(boss.action==chart.HUNT and boss.label.has_area())
				assert(chart.near_pin(boss.label.get_center())==boss)
			for other in chart.pins:
				assert(pin==other or not pin.label.intersects(other.label))
			click.position=pin.label.get_center()
			assert(chart.near_pin(click.position)==pin)
			probe.requests.clear()
			if title=="等战犬":
				assert(at==Vector2i(39,13) and "生命药" in pin.detail)
				for proof in [48,32,16,0]:
					s.field_mouse.books=proof
					assert(ui.Itinerary.training_stops(c,s).has(title)==bool(proof&32))
				chart._gui_input(click)
				assert(chart.expanded and probe.requests.is_empty())
				s.live_job=90
				assert(ui.Itinerary.training_stops(c,s).get(title)==at)
				s.live_job=3
				s.field_mouse.books=32
				chart.refresh()
			if title=="等深海守卫":
				for proof in [0,16,32,48]:
					s.field_mouse.books=proof
					assert(ui.Itinerary.training_stops(c,s).is_empty()==bool(proof&32))
				chart._gui_input(click)
				assert(chart.expanded and probe.requests.is_empty())
				s.field_mouse.books=16
				s.live_job=90
				assert(ui.Itinerary.training_stops(c,s).is_empty())
				s.live_job=3
				chart.refresh()
			c.portals[at]="迷宫入口"
			chart._gui_input(click)
			assert(chart.expanded and probe.requests.is_empty())
			c.portals.erase(at)
			chart.refresh()
			chart._gui_input(click)
			assert(not chart.expanded and probe.requests==[at])
			ui.destinations()
			var option: String="%s    (%d, %d)"%[title,at.x,at.y]
			s.live_level+=1
			ui.options[option].pressed.emit()
			assert(not ui.options.has(option) and probe.requests==[at])
			s.live_level-=1
			ui.destinations()
			ui.options[option].pressed.emit()
			assert(probe.requests==[at,at] and ui.mode.is_empty())
			checked+=1
	s.field_mouse.books=0
	assert(ui.Itinerary.needs_outpost(c,s) and ui.Itinerary.training_stops(c,s).is_empty())
	s.live_job=90
	assert(not ui.Itinerary.needs_outpost(c,s) and ui.Itinerary.training_stops(c,s).has("树人"))
	ui.game=scene
	s.live_job=saved[0]
	s.live_level=saved[1]
	s.field_mouse.books=saved[2]
	assert(checked==19)
	print("TRAINING STOPS PASS 15 regions / 19 labels / destination clicks / portal / stale / both proofs / hero / level cap")

func check_support_box(scene) -> void:
	var s=scene.shell
	var c=s.map_view
	var chart=scene.journey.chart
	var skills=s.field_mouse
	var saved: Array=[s.hp,s.party_id,skills.divine_enabled,skills.learned]
	assert(s.formation.members.is_empty())
	s.hp=20
	s.party_id=42
	skills.divine_enabled=true
	skills.learned=3
	c.open_at("frostvalley",Vector2i(451,32))
	chart.resize_map(true)
	chart.refresh()
	assert(not chart.support_box().has_area())
	s.formation.members[1]="神官"
	s.formation.members[2]="同伴"
	var box: Rect2=chart.support_box()
	assert(box.size==Vector2.ONE*13*chart.pixels)
	for delta in [Vector2i(6,6),Vector2i(-6,-6),Vector2i(6,-6),Vector2i(-6,6)]:
		assert(box.has_point(chart.marker(c.here+delta)))
	for delta in [Vector2i(7,0),Vector2i(-7,0),Vector2i(0,7),Vector2i(0,-7)]:
		assert(not box.has_point(chart.marker(c.here+delta)))
	c.here=Vector2i(384,32)
	chart.refresh()
	box=chart.support_box()
	assert(box.position.x==chart.area.position.x and box.size.x==7*chart.pixels)
	assert(not box.has_point(chart.marker(Vector2i(383,32))))
	skills.learned=1
	assert(not chart.support_box().has_area())
	skills.learned=3
	s.hp=0
	assert(not chart.support_box().has_area())
	s.hp=20
	chart.resize_map(false)
	assert(not chart.support_box().has_area())
	c.open_at("royalia",Vector2i(32,32))
	chart.resize_map(true)
	chart.refresh()
	assert(not chart.support_box().has_area())
	chart.resize_map(false)
	s.formation.members.clear()
	s.hp=saved[0]
	s.party_id=saved[1]
	skills.divine_enabled=saved[2]
	skills.learned=saved[3]
	print("SUPPORT MAP PASS 13x13 / corners / zone seam / solo / city / no skill / dead / minimap")

func run() -> void:
	var scene = load("res://online.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.shell.set_process(false)
	scene.shell.hide()
	var c=scene.shell.map_view
	var view=scene.view
	view.visible=true
	check_route_cells(scene)
	check_camp_clicks(scene)
	check_lava_turn(scene)
	check_prison_turn(scene)
	check_walking_turns(scene)
	check_training_stops(scene)
	check_support_box(scene)
	view.hud.get_parent().visible=false
	view.camera.current=true
	assert(not view.floor_node.mesh and view.props.is_empty())
	assert(not view.grid.fixtures.is_empty() and view.climate.biome.is_empty())
	var plaza_mesh: Mesh
	var plaza_children:=0
	var args=OS.get_cmdline_user_args()
	var splash: String=ProjectSettings.get_setting("application/boot_splash/image")
	assert(splash=="res://reliquia.png" and Image.load_from_file(splash)!=null)
	var cursor=scene.field_cursor
	var strip := Image.create(11*48,48,false,Image.FORMAT_RGBA8)
	strip.fill(Color("3c403e"))
	var kinds: Array=cursor.TYPES+["空手","拾取"]
	for i in kinds.size():
		var image=cursor.render(kinds[i])
		assert(image and image.get_pixel(3,3).a>.5)
		strip.blend_rect(image,Rect2i(0,0,40,40),Vector2i(i*48+4,4))
	if DisplayServer.get_name()!="headless":
		strip.save_png(args[0].path_join("cursors.png"))
	var paths=args.slice(2) if args.size()>2 else SCENES.keys()
	for tag in paths:
		var name: String={"dusk":"royalia","night":"royalia","daybreak":"elfwood","herbalist":"sylvan","forger":"arcana","pool":"royalia","outer":"grassland","shoal":"sands","border":"grassland","quarry":"grassland","tower9":"tower","grove":"elfwood"}.get(tag,tag)
		var p=SCENES[tag]
		c.tower_floor=9 if tag=="tower9" else 0
		c.open_at(name,Vector2i(p[0],p[1]))
		view.climate.preview_hour=SUN_TESTS.get(tag,12.)
		scene.transfer(c)
		if name=="royalia":
			assert(view.floor_node.mesh and view.props.size()==view.grid.fixtures.size())
			if plaza_mesh:
				assert(plaza_mesh==view.floor_node.mesh and plaza_children==view.scenery.get_child_count())
			plaza_mesh=view.floor_node.mesh
			plaza_children=view.scenery.get_child_count()
		elif not plaza_mesh:
			assert(not view.floor_node.mesh and view.props.is_empty())
		if c.h==128:
			var road: ShaderMaterial=view.climate.ground
			assert(road.get_shader_parameter("lanes")==Vector2(32.5,95.5))
			assert(road.get_shader_parameter("sector_width")==192.)
			for y in [32,95]:
				if c.ground_at(p[0],y):
					assert(scene.field_ground.surface(Vector2i(p[0],y))=="terrace")
		if tag in ["royalia","arcana","sylvan","grassland","greenmarch","shadowmoor"]:
			check_hunt_hint(scene,tag)
		if tag=="royalia":
			check_gate_sign(scene)
			await check_stonecutter(scene)
		if tag in ["sylvan","arcana"]:
			for npc in [4,5]:
				scene.journey.speak(npc)
				var greeting: String=c.bell.CITY_TRADERS[tag][npc][1]
				assert(scene.journey.list.get_children().any(func(n): return n is Label and n.text==greeting))
				scene.journey.close()
		if name=="cave":
			check_mine(scene)
		if name not in c.chart.CITIES and c.tower_floor==0:
			assert(not scene.barriers.edges.is_empty())
			check_low_obstacles(scene,name)
			for e in scene.barriers.edges:
				assert(c.walkable(e.x,e.y) and c.walkable(e.z,e.w))
		else:
			assert(scene.barriers.edges.is_empty())
		if tag=="grassland":
			var s=scene.shell
			var policy=scene.journey.pickup
			scene.journey.menu("拾取设置")
			assert(scene.journey.mode=="拾取设置" and scene.journey.options.size()==3)
			scene.journey.close()
			s.field_mouse.drops={
				711:{"tpl":1001001,"grade":1,"at":c.here,"coin":0,"rev":1},
				712:{"tpl":1023001,"grade":4,"at":c.here+Vector2i(1,0),"coin":0,"rev":1},
				713:{"tpl":0,"coin":25,"at":c.here+Vector2i(2,2),"rev":1},
				714:{"tpl":0,"coin":60,"at":c.here+Vector2i(3,0),"rev":1}}
			policy.tier=3
			policy.automatic=1
			var filtered: Dictionary=policy.visible_rows(s)
			assert(not filtered.has(711) and filtered.has(712) and filtered.size()==3)
			assert(policy.nearest(s,filtered)==713)
			policy.attempted[713]=1
			assert(policy.nearest(s,filtered)==-1)
			policy.automatic=3
			assert(policy.nearest(s,filtered)==712)
			# Eight empty cells in one row do not fit a 2x4 longbow.
			var grid=s.Satchel.Grid.new()
			var state={"locker_total":48,"sized_bag":true,"bag_layout":grid,"Satchel":s.Satchel,"collecting_people":false}
			grid.place(0,Rect2i(0,0,8,4))
			policy.record_attempt(state,1,712,filtered[712])
			assert(policy.waiting_for_room[712]==Vector2i(2,4))
			policy.inventory_changed(state,1)
			assert(policy.nearest(s,filtered)==-1)
			grid.place(0,Rect2i(0,0,6,5))
			state.collecting_people=true
			policy.inventory_changed(state,1)
			assert(policy.nearest(s,filtered)==-1)
			state.collecting_people=false
			policy.inventory_changed(state,1)
			assert(policy.nearest(s,filtered)==712)
			policy.record_attempt(state,1,712,filtered[712])
			policy.inventory_changed(state,1)
			assert(policy.nearest(s,filtered)==-1 and policy.attempted.has(713))
			state.sized_bag=false
			policy.record_attempt(state,48,712,filtered[712])
			policy.inventory_changed(state,48)
			assert(policy.nearest(s,filtered)==-1)
			policy.inventory_changed(state,47)
			assert(policy.nearest(s,filtered)==712)
			policy.inventory_changed(state,48)
			assert(policy.nearest(s,filtered)==-1)
			policy.record_attempt(state,48,712,filtered[712])
			state.locker_total=47
			policy.inventory_changed(state,48)
			assert(policy.nearest(s,filtered)==712)
			policy.reset_attempts()
			assert(policy.attempted.is_empty() and policy.waiting_for_room.is_empty() and policy.fits_now.is_empty())
			print("LOOT SPACE PASS fragmented / rearranged / partial snapshot / single / locker / no repeat")
			policy.tier=0
			policy.automatic=0
			s.field_mouse.drops.clear()
			var panel:=Panel.new()
			var bag=s.Satchel.new()
			panel.add_child(bag)
			bag.setup(s,false,panel)
			# The five field weapons and the three later replacements use identical powder rules.
			for family in [1,2,3,4,5,21,22,23]:
				var gear := {"tpl":1000000+family*1000+1,"grade":3,"plus":6,"qty":1,"bound":0}
				assert(bag.Mark.salvage_powder(gear)==5)
				gear.bound=1
				assert(bag.Mark.salvage_powder(gear)==5)
				gear.bound=2
				assert(bag.Mark.salvage_powder(gear)==0)
			for forbidden in [1006001,1020001,1021000,1022201,1024001,1074040]:
				assert(bag.Mark.salvage_powder({"tpl":forbidden,"grade":1})==0)
			assert(bag.Mark.salvage_powder({"tpl":1004001,"grade":0})==0)
			assert(bag.Mark.salvage_powder({"tpl":1005001,"grade":2,"qty":2})==0)
			var timers=s.field_mouse
			timers.sync_potions(s,s._u16(61,100)+s._u16(62,80))
			assert(timers.potion_left(1) in range(4900,5001) and timers.potion_left(2) in range(3900,4001))
			timers.sync_potions(s,s._u16(62,24))
			assert(timers.potion_left(1)==0 and timers.potion_left(2) in range(1100,1201))
			timers.sync_potions(s,PackedByteArray())
			assert(timers.potion_left(1)==0 and timers.potion_left(2)==0)
			var meds := [
				{"box":1,"slot":1,"tpl":2100003,"iid":10,"qty":1},
				{"box":1,"slot":2,"tpl":2100001,"iid":11,"qty":1},
				{"box":1,"slot":3,"tpl":2100002,"iid":12,"qty":1},
				{"box":1,"slot":4,"tpl":2100002,"iid":13,"qty":1,"bound":1},
				{"box":1,"slot":5,"tpl":2100012,"iid":14,"qty":1},
				{"box":11,"slot":0,"tpl":2100011,"iid":15,"qty":2},
				{"box":1,"slot":6,"tpl":2100013,"iid":16,"qty":0}]
			assert(bag.choose_potion(meds,1,120).iid==11)
			assert(bag.choose_potion(meds,1,121).iid==11)
			assert(bag.choose_potion(meds,1,132).iid==11)
			assert(bag.choose_potion(meds,1,133).iid==13)
			assert(bag.choose_potion(meds,1,132,12).iid==12)
			assert(bag.potion_hint(2100001)=="生命 +132  ·  同类冷却 5 秒")
			assert(bag.choose_potion(meds,1,800).iid==13)
			assert(bag.choose_potion(meds,1,801).iid==10)
			assert(bag.choose_potion(meds,1,1,10).iid==10)
			assert(bag.choose_potion(meds,1,100,14).is_empty())
			assert(bag.choose_potion(meds,1,0).is_empty())
			assert(bag.choose_potion(meds,2,1).iid==14)
			assert(bag.choose_potion(meds,2,999).iid==14)
			assert(bag.choose_potion(meds,2,1,15).is_empty())
			assert("2400" in bag.potion_hint(2100003) and "4 秒" in bag.potion_hint(2100013))
			bag.items={7:{"tpl":1023001,"grade":4},3:{"tpl":1001001,"grade":1}}
			bag.sort_mode=2
			bag.arrange()
			assert(bag.at(Vector2(28,75))==7)
			for slot in 48:
				assert(bag.at(bag.rect_for(slot).get_center())==slot)
			assert(bag.profile(1023001,3).y>bag.profile(1022001,3).y)
			panel.free()
			var boss := Node3D.new()
			view.add_child(boss)
			var base_row := "42,20,32,500,1000,32,45,B,true,石牛"
			var brute := {"x":20,"y":32,"kind":"B","elite":true,"wind":32,"hp":500,"max":1000}
			var old_row := brute.merged(c.Tactics.decode(base_row.split(",")))
			assert(not c.Tactics.has_mark(old_row))
			assert(scene.effects.warning(boss,old_row)==0 and not boss.has_node("Tell"))
			var origin := brute.merged(c.Tactics.decode((base_row+",0,0,0,0").split(",")))
			assert(c.Tactics.has_mark(origin) and origin.aim==Vector2i.ZERO)
			var slam := brute.merged(c.Tactics.decode((base_row+",0,21,32,0").split(",")))
			assert(c.Tactics.has_mark(slam) and "锁定格" in c.Tactics.hint(slam,c.here))
			assert(not c.Tactics.has_mark(slam.merged({"elite":false},true)))
			assert(c.Tactics.slam_cells(c,slam)==[Vector2i(21,32)])
			assert(not c.Tactics.clear_tile(c,Vector2i(191,32),Vector2i(192,32)))
			var wall_index: int=32*c.w+22
			var old_block: int=c.blocked[wall_index]
			c.blocked[wall_index]=1
			var clipped: Array=c.Tactics.slam_cells(c,slam.merged({"after":33},true))
			c.blocked[wall_index]=old_block
			assert(Vector2i(22,32) not in clipped and Vector2i(21,32) in clipped)
			assert(Vector2i(22,32) in c.Tactics.slam_cells(c,slam.merged({"after":33},true)))
			scene.effects.warning(boss,slam)
			var tell=boss.get_node("Tell")
			assert(tell.visible and tell.get_child_count()==6 and tell.get_child(1).visible)
			for i in range(2,6):
				assert(not tell.get_child(i).visible)
			slam=brute.merged(c.Tactics.decode((base_row+",0,22,31,33,0").split(",")))
			assert(c.Tactics.has_mark(slam) and "十字" in c.Tactics.hint(slam,c.here))
			scene.effects.warning(boss,slam)
			var cross=[Vector3.ZERO,Vector3.LEFT,Vector3.RIGHT,Vector3.BACK,Vector3.FORWARD]
			for i in range(1,6):
				var tile=tell.get_child(i)
				assert(tile.visible and tile.position in cross)
				assert(tile.global_position.is_equal_approx(Vector3(22.5,.08,-31.5)+tile.position))
				cross.erase(tile.position)
			assert(cross.is_empty())
			scene.effects.warning(boss,old_row)
			assert(not tell.visible)
			scene.effects.warning(boss,slam)
			assert(tell.visible)
			slam.wind=0
			assert(not c.Tactics.has_mark(slam))
			scene.effects.warning(boss,slam)
			assert(not tell.visible)
			# A spider's initial aim is not a stationary hazard. Keep its own
			# ground guide independent of yaw and of other simultaneous casts.
			var silk:=brute.merged(c.Tactics.decode((base_row+",7,24,35,0").split(",")))
			boss.rotation.y=1.25
			assert(scene.effects.warning(boss,silk,c)==0)
			var thread=boss.get_node("Tell")
			var paint=thread.get_child(0).mesh.material
			assert(thread.visible and thread.top_level and thread.get_child_count()==1)
			assert(thread.global_position.is_equal_approx(Vector3(20.5,.08,-32.5)))
			assert(paint.get_shader_parameter("aim")==Vector2(4,-3))
			var other:=Node3D.new()
			view.add_child(other)
			scene.effects.warning(other,silk.merged({"aim":Vector2i(17,31),"wind":16},true),c)
			var second=other.get_node("Tell").get_child(0).mesh.material
			assert(second!=paint and second.get_shader_parameter("aim")==Vector2(-3,1))
			assert(second.get_shader_parameter("progress")==.5 and paint.get_shader_parameter("progress")==0.)
			other.free()
			silk.wind=0
			scene.effects.warning(boss,silk,c)
			assert(not thread.visible)
			print("SILK PASS 32 ticks / separate aim / no locked-tile warning / cleanup")
			boss.free()
			scene.pointer=Vector2(600,300)
			view.wardrobe.main=1021001
			cursor.update(scene)
			assert(cursor.current=="重剑")
			view.wardrobe.main=1074040
			cursor.update(scene)
			assert(cursor.current=="长弓")
			scene.shell.field_mouse.drops[777]={"at":Vector2i(21,32)}
			scene.journey.loot.boxes[777]=Rect2(580,290,100,25)
			cursor.update(scene)
			assert(cursor.current=="拾取")
			scene.journey.loot.boxes.erase(777)
			scene.shell.field_mouse.mode="pick"
			scene.shell.field_mouse.target=777
			cursor.update(scene)
			assert(cursor.current=="拾取")
			scene.shell.field_mouse.cancel()
			scene.shell.field_mouse.drops.erase(777)
			cursor.update(scene)
			assert(cursor.current=="长弓")
			view.wardrobe.main=-1
			scene.pointer=Vector2(-1,-1)
			cursor.update(scene)
			assert(cursor.current=="")
			var a := Vector2i(21,32)
			var b := Vector2i(22,32)
			assert(scene.barriers.crosses(a,b) and scene.barriers.crosses(b,a))
			assert(not scene.barriers.crosses(a,b+Vector2i.RIGHT))
			var wolf=view.library.make("wolf")
			view.add_child(wolf)
			for actor in [scene.live_avatar(),wolf]:
				var rest: Transform3D=actor.transform
				scene.barriers.track(actor,a)
				scene.barriers.track(actor,b)
				var tween: Tween=actor.get_meta("crossing")
				tween.custom_step(.14)
				assert(actor.position.y>rest.origin.y+.55)
				tween.custom_step(.3)
				tween.kill()
				assert(actor.transform==rest)
				scene.barriers.contact(actor,255)
				scene.barriers.contact(actor,0)
				tween=actor.get_meta("crossing")
				tween.custom_step(.09)
				assert(actor.position.z<rest.origin.z-.1)
				tween.custom_step(.4)
				tween.kill()
				assert(actor.transform==rest)
				scene.barriers.reset(actor)
			wolf.free()
		view.grid.pos=Vector2(p[0]+.5,p[1]+.5)
		view.player.position=Vector3(view.grid.pos.x,0,-view.grid.pos.y)
		if tag in ["herbalist","forger"]:
			view.player.visible=false
		else:
			view.player.visible=true
		view.camera_distance=10. if tag in ["herbalist","forger"] else 18.5
		view.follow_player()
		view.climate.reduce(true)
		view.follow_player()
		assert(not view.climate.reflecting and view.climate.daylight==1.)
		view.climate.reduce(false)
		if tag=="night":
			assert(view.climate.daylight==0.)
		elif tag in SUN_TESTS:
			assert(view.climate.daylight>0. and view.climate.daylight<1.)
		else:
			assert(view.climate.daylight==1.)
		for i in 10:
			view.follow_player()
			await process_frame
		assert(view.climate.biome==name and view.climate.floor_id==c.tower_floor)
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			assert(view.climate.reflecting==(name in ["royalia","sands"]))
			if args[1]=="1":
				var times: Array[float]=[]
				var last=Time.get_ticks_usec()
				for i in 144:
					view.follow_player()
					await RenderingServer.frame_post_draw
					var now=Time.get_ticks_usec()
					if i>=24:
						times.append((now-last)/1000.)
					last=now
				times.sort()
				print("BENCH %s %.1f fps, median %.2f ms, p95 %.2f ms" % [tag,120000./times.reduce(func(a,b):return a+b),times[59],times[113]])
			var img=root.get_texture().get_image()
			if img.save_webp(args[0].path_join(tag+".webp"),true,.92)!=OK:
				quit(1)
				return
		print("VIEW ",tag," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," triangles ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		if tag=="frostvalley" and args[1]!="1":
			check_snow_lips(scene)
			check_lord_picking(scene)
		if tag=="wasteland" and args[1]!="1" and DisplayServer.get_name()!="headless":
			await check_lord_cover(view,args[0])
		if tag=="sylvan" and args[1]!="1" and DisplayServer.get_name()!="headless":
			await check_tree_cover(scene,args[0])
		if tag=="grassland" and args[1]!="1":
			check_pack_picking(scene)
			check_outer_loot(scene)
			if DisplayServer.get_name()!="headless":
				await check_farm_cover(scene)
			await check_drop_labels(scene,args[0])
		if c.tower_floor:
			check_tower_paving(scene)
		if tag=="tower9" and args[1]!="1":
			await check_tower_receipt(scene,args[0])
		if tag=="cave" and args[1]!="1":
			await check_hazards(scene,args[0])
	if "grassland" in paths and args[1]!="1":
		check_ground_handoff(scene)
	scene.queue_free()
	await process_frame
	await process_frame
	print("LANDSCAPE PASS")
	quit(0)
