extends SceneTree
## Exercise the same gear sockets and template data as the live wardrobe.
const Library=preload("res://assets/library.gd")
const Wardrobe=preload("res://assets/wardrobe.gd")
const Bag=preload("res://ui/satchel.gd")
const Catalogue=preload("res://ui/item_catalogue.gd")
const Keys=["paladin","swordswoman","wizard","archer","moon","assassin","lastiara","glacier","tide","grace"]
const Wildlife=["wolf","alpha_wolf","snow_wolf","pup","war_dog","spider","silk_weaver","spiderling","bull","quarry_bull","ram","rhino"]
var lib=Library.new()
var stage:=Node3D.new()
var camera:=Camera3D.new()

func _initialize() -> void:
	create_timer(240.).timeout.connect(quit.bind(1))
	run.call_deferred()

func outfit(line:int,lv:int) -> Dictionary:
	var result:={}
	for i in 5:
		var tpl:=(1101+(line-1)*5+i)*1000+lv
		assert(Bag.template(tpl).outfit==line*1000+lv)
		result[i+3]={"tpl":tpl,"dur":100,"max_dur":100}
	return result

func dress(actor,rows:Dictionary) -> void:
	actor.set_weapon(rows.get(1,{}).get("tpl",0))
	actor.set_offhand(rows.get(2,{}).get("tpl",0))
	for i in range(3,8):
		var tpl:int=rows.get(i,{}).get("tpl",0)
		assert(actor.dress(i,Wardrobe.style_for(tpl)))
		if tpl:
			actor.armour.quality(i,5,Color("dbb578"),Catalogue.dye(Bag.template(tpl)))
	actor.attire.apply(actor,rows,Bag,false)
	actor._process(.016)

func spawn(key:String):
	var actor=lib.make(key)
	assert(actor)
	stage.add_child(actor)
	actor.set_process(false)
	return actor

func check_clothes(actor,chest:bool,legs:bool) -> void:
	for slot in [4,6]:
		var equipped:=chest if slot==4 else legs
		var common:MeshInstance3D=actor.town_clothes[slot]
		var backing:MeshInstance3D=actor.field_clothes[slot]
		assert(common.skin and backing.skin)
		assert(common.visible!=equipped and backing.visible==equipped)
		assert(actor.fitted[slot].visible==equipped)

func check_all() -> void:
	for index in Keys.size():
		var key:String=Keys[index]
		var actor=spawn(key)
		dress(actor,{})
		assert(actor.foundation and actor.foundation.skin and actor.foundation.visible)
		assert(actor.fitted.size()==2 and not actor.fitted[4].visible and not actor.fitted[6].visible)
		for part in actor.stock.values():
			assert(not part.visible)
		var weapon=actor.longbow if actor.longbow else actor.weapon_mesh()
		assert(weapon and not weapon.visible)
		var series:int=[1,14,3,4,5,6,14,11,15,16][index]
		var lv:int=[100,160,100,200,100,100,160,140,180,200][index]
		var suit:=outfit(series,lv)
		check_clothes(actor,false,false)
		assert(actor.cuts.parts.size()==26)
		# Each fitted piece must reach the belt, and the leg layer must have
		# its own mid-thigh hem even with every optional panel disabled.
		var torso:AABB=actor.fitted[4].mesh.get_aabb()
		var lower:AABB=actor.fitted[6].mesh.get_aabb().merge(actor.cuts.hem.mesh.get_aabb())
		assert(torso.size.y>.34 and lower.size.y>.22)
		assert(lower.end.y-torso.position.y>.024)
		for part in actor.cuts.parts.values():
			assert(part.skin and part.mesh.get_surface_count()==1)
		check_cuts(actor,"","")
		dress(actor,{4:suit[4]})
		check_clothes(actor,true,false)
		dress(actor,{6:suit[6]})
		check_clothes(actor,false,true)
		dress(actor,{1:{"tpl":1001001},3:suit[3],5:suit[5],7:suit[7]})
		check_clothes(actor,false,false)
		dress(actor,suit)
		check_clothes(actor,true,true)
		var pattern:Array=actor.cuts.PATTERNS[series*1000+lv]
		check_cuts(actor,pattern[0],pattern[1])
		assert(actor.attire.active_set==series*1000+lv and actor.attire.orbit)
		assert(actor.attire.ornaments.size()==12 and actor.fitted[4].visible and actor.fitted[6].visible)
		assert(not actor.armour.mounts.Chest.visible and not actor.armour.mounts.Thigh_L.visible)
		for clip in ["walk","run","attack","hurt","death","idle"]:
			actor.act(clip)
			for i in 9:
				actor._process(.045)
				for row in actor.attire.ornaments:
					assert(row[0].transform.is_finite())
		suit[4].dur=0
		dress(actor,suit)
		assert(actor.attire.active_set==0 and not actor.attire.orbit and actor.attire.ornaments.size()==11)
		suit[4].dur=100
		suit.erase(5)
		dress(actor,suit)
		assert(actor.attire.active_set==0 and actor.attire.ornaments.size()==9)
		if key in ["swordswoman","lastiara"]:
			dress(actor,{1:{"tpl":1090001},4:{"tpl":1090002},11:{"tpl":1090003}})
			assert(actor.attire.active_set==1090 and weapon.visible)
			check_cuts(actor,"Vest Yoke Bell","")
		dress(actor,{})
		check_clothes(actor,false,false)
		assert(not weapon.visible and actor.attire.ornaments.is_empty())
		assert(actor.armour.mounts.is_empty() and actor.foundation.visible)
		actor.free()
	get_all_sets()
	for key in Wildlife:
		var mob=spawn(key)
		assert(mob.find_child("Pelt",true,false) or mob.find_child("Carapace",true,false))
		for clip in ["walk","attack","hurt","death","idle"]:
			mob.act(clip)
			for i in 18:
				mob._process(.03)
				for j in mob.skeleton.get_bone_count():
					assert(mob.skeleton.get_bone_pose(j).is_finite())
		mob.free()
	print("ATELIER PASS 10 bodies, 12 creatures, mixed/broken/empty and Noven sets")

func check_cuts(actor,upper:String,lower:String) -> void:
	assert(actor.cuts.hem.visible==(actor.fitted[6].visible and not actor.cuts.parts.Robe.visible))
	var shown:=0
	if actor.cuts.crest:
		assert(actor.cuts.crest.visible and actor.fitted[4].visible)
		shown+=1
	for slot in [4,6]:
		var names:PackedStringArray=(upper if slot==4 else lower).split(" ",false)
		assert(actor.cuts.selected[slot].size()==names.size())
		for name in names:
			var part:MeshInstance3D=actor.cuts.parts[name]
			assert(part.skin and part.visible and part.material_override and part in actor.cuts.selected[slot])
			shown+=1
	for part in actor.cuts.parts.values():
		if part.visible:
			shown-=1
	assert(shown==0)

func check_coverage(actor,sets:Dictionary) -> void:
	assert(actor.cuts.parts.size()==26)
	assert(actor.cuts.PATTERNS.size()==sets.size())
	var designs:={}
	for line in sets:
		var pattern:Array=actor.cuts.PATTERNS[line]
		dress(actor,sets[line])
		check_cuts(actor,pattern[0],pattern[1])
		var series:int=line/1000
		assert(actor.cuts.crest==actor.cuts.parts["Mark%d"%actor.attire.PROFILES[series]])
		var key:String=str(series)+"|"+pattern[0]+"|"+pattern[1]
		assert(not designs.has(key))
		designs[key]=true
		assert(actor.attire.active_set==line and actor.attire.ornaments.size()==12)
	# Same armour weight, different chest and leg templates. No stale layers.
	var mixed:={4:sets[2160][4].duplicate(),6:sets[2100][6]}
	dress(actor,mixed)
	check_cuts(actor,"Scale Gorget Sleeve","Blade Braid")
	assert(not actor.attire.active_set)
	mixed[4].dur=0
	dress(actor,mixed)
	check_cuts(actor,"Scale Gorget Sleeve","Blade Braid")
	assert(not actor.cuts.parts.Scale.material_override.get_shader_parameter("intact"))
	mixed.erase(4)
	dress(actor,mixed)
	check_cuts(actor,"","Blade Braid")
	check_clothes(actor,false,true)
	dress(actor,sets[2100])
	check_cuts(actor,"","Blade Braid")
	dress(actor,{})
	check_cuts(actor,"","")
	check_clothes(actor,false,false)
	print("CUTS PASS ",designs.size()," sets / split slots / broken / restored")

func get_all_sets() -> void:
	var sets:={}
	for id in Bag.catalog:
		var data:Dictionary=Bag.catalog[id]
		var line:int=data.get("outfit",0)
		if line:
			if not sets.has(line):
				sets[line]={}
			sets[line][data.slot]={"tpl":id,"dur":10,"max_dur":10}
	assert(sets.size()==76)
	var actor=spawn("swordswoman")
	for line in sets:
		assert(sets[line].size()==5)
	check_coverage(actor,sets)
	var mixed:=outfit(4,1)
	mixed[7]=outfit(4,100)[7]
	dress(actor,mixed)
	assert(not actor.attire.active_set and not actor.attire.orbit)
	actor.free()
	print("CATALOGUE PASS ",sets.size()," complete sets and mismatched tiers")

func rig_overlay(actor) -> void:
	var sk:Skeleton3D=actor.skeleton
	var lines:=ImmediateMesh.new()
	var overlay:=MeshInstance3D.new()
	overlay.mesh=lines
	var pen:=StandardMaterial3D.new()
	pen.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	pen.no_depth_test=true
	pen.render_priority=50
	pen.vertex_color_use_as_albedo=true
	lines.surface_begin(Mesh.PRIMITIVE_LINES,pen)
	for i in sk.get_bone_count():
		var p:=sk.get_bone_parent(i)
		if p<0:
			continue
		var here:=sk.get_bone_global_pose(i).origin
		var prev:=sk.get_bone_global_pose(p).origin
		lines.surface_set_color(Color("55ffff"))
		for dir in [Vector3.ZERO,Vector3.UP*.003,Vector3.RIGHT*.003]:
			lines.surface_add_vertex(here+dir)
			lines.surface_add_vertex(prev+dir)
		var socket:bool=sk.get_bone_name(i) in ["Head","Hips","Chest","Arm_R","Arm_L","Hand_R","Hand_L","Elbow_R","Elbow_L","Knee_R","Knee_L","Thigh_R","Thigh_L","BowGrip"]
		lines.surface_set_color(Color("ffb344" if socket else "fafbff"))
		for k in 12:
			for j in [k,k+1]:
				var a:float=j*TAU/12
				lines.surface_add_vertex(here+Vector3(cos(a),sin(a),0)*(.02 if socket else .009))
	lines.surface_end()
	sk.add_child(overlay)

func save_view(file:String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(file)!=OK:
		quit(1)

func outfit_review(folder:String) -> void:
	camera.size=2.34
	camera.position=Vector3(0,1.47,5.)
	camera.look_at(Vector3(0,.98,0))
	var groups:={
		"blades":[["swordswoman",2100],["swordswoman",2040],["swordswoman",2120],["swordswoman",2160]],
		"forest":[["archer",4001],["archer",4140],["archer",4100],["archer",4200]],
		"temple":[["moon",5100],["moon",5080],["moon",5140],["moon",5200]],
		"legends":[["lastiara",14160],["glacier",11140],["tide",15180],["grace",16200]],
		"travellers":[["paladin",1100],["wizard",3100],["assassin",6100],["paladin",1200]],
		"stride":[["swordswoman",2160],["archer",4100],["tide",15180],["moon",5200]],
	}
	for group in groups:
		var models:=[]
		for i in 4:
			var entry:Array=groups[group][i]
			var code:int=entry[1]
			var actor=spawn(entry[0])
			models.append(actor)
			actor.position.x=(i-1.5)*1.122
			actor.rotation.y=-.19
			dress(actor,outfit(code/1000,code%1000))
			if group=="stride":
				actor.rotation.y=[-.97,.48,-2.51,.76][i]
				actor.act("run")
				for frame in 6+i*2:
					actor._process(1./30.)
			else:
				actor.act("idle")
				actor._process(.016)
		await save_view(folder.path_join(group+".png"))
		for actor in models:
			actor.free()

func common_dress(folder:String) -> void:
	camera.size=2.23
	camera.position=Vector3(0,1.55,5.)
	camera.look_at(Vector3(0,.96,0))
	var groups:=[["paladin","swordswoman","archer","wizard","assassin"],["moon","lastiara","glacier","tide","grace"],["lastiara","lastiara","lastiara","lastiara","lastiara"]]
	for group in groups.size():
		var models:=[]
		for i in 5:
			var actor=spawn(groups[group][i])
			models.append(actor)
			actor.position.x=(i-2)*.871
			actor.rotation.y=-.18
			var suit:=outfit(14,160)
			if group==2 and i==4:
				dress(actor,suit)
			dress(actor,[{},{4:suit[4]},{6:suit[6]},suit,{}][i] if group==2 else {})
			actor.act("idle")
			actor._process(.016)
		await save_view(folder.path_join(["guild","orders","mix"][group]+".png"))
		if group<2:
			for i in models.size():
				var actor=models[i]
				actor.rotation.y=[-.79,.62,2.54,-.6,-2.9][i]
				actor.act("run")
				for frame in 7+i*2:
					actor._process(1./30.)
			await save_view(folder.path_join(["guild-run","orders-run"][group]+".png"))
		for actor in models:
			actor.free()

func profiles(folder:String) -> void:
	for key in ["lastiara","archer","swordswoman","wolf","alpha_wolf","spider"]:
		var human:bool=key in Keys
		camera.size=2.36 if human else 5.34
		var y:=.98 if human else .7
		camera.position=Vector3(0,y+(0. if human else 1.3),5.)
		camera.look_at(Vector3(0,y,0))
		var models:=[]
		for i in 4:
			var actor=spawn(key)
			models.append(actor)
			actor.position.x=(i-1.5)*camera.size*.496
			actor.rotation.y=[0.,PI*.5,PI,0.][i]
			if human:
				dress(actor,{})
			actor.act("idle")
			actor._process(.016)
		await process_frame
		rig_overlay(models[3])
		await save_view(folder.path_join(key+"-profile.png"))
		for actor in models:
			actor.free()

func compare(folder:String,old:String) -> void:
	# Use the same controller, scale, lighting and camera on both mesh revisions.
	for human in [true,false]:
		camera.size=2.4 if human else 4.18
		camera.position=Vector3(0,1.8 if human else 3.4,5.)
		camera.look_at(Vector3(0,.99 if human else .7,0))
		var models:=[]
		var baseline=Library.new()
		for i in 4:
			var key:String=(["lastiara","archer"] if human else ["alpha_wolf","spider"])[i>>1]
			var actor
			if i%2==0:
				var file:String={"lastiara":"art/3d/lastiara_r99_field","archer":"art/3d/archer_fantasy_field"}.get(key,"models/field/"+key)
				var source:=old.path_join("next/"+file+".glb")
				assert(FileAccess.file_exists(source))
				if human:
					actor=baseline.original(source,key)
				else:
					baseline.actors[key]=source
					actor=baseline.make_field(key)
				stage.add_child(actor)
				actor.set_process(false)
			else:
				actor=spawn(key)
				if human:
					dress(actor,{})
			if human:
				actor.set_weapon(0)
				actor.set_offhand(0)
			models.append(actor)
			actor.position.x=(i-1.5)*camera.size*.49
			actor.rotation.y=-.18 if human else -.41
			actor.act("idle")
			actor._process(.02)
		await save_view(folder.path_join("compare-people.png" if human else "compare-wild.png"))
		for actor in models:
			actor.free()

func review(folder:String) -> void:
	root.content_scale_size=Vector2i(1536,760)
	root.size=root.content_scale_size
	root.msaa_3d=Viewport.MSAA_4X
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=2.48
	camera.position=Vector3(0,1.8,5.)
	stage.add_child(camera)
	camera.look_at(Vector3(0,.99,0))
	camera.environment=Environment.new()
	camera.environment.background_mode=Environment.BG_COLOR
	camera.environment.background_color=Color("182433")
	camera.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color=Color("d6e5ff")
	camera.environment.ambient_light_energy=.68
	for yaw in [-28,152]:
		var light:=DirectionalLight3D.new()
		light.rotation_degrees=Vector3(-34,yaw,0)
		light.light_energy=1.18
		light.light_color=Color("ffecd5" if yaw<0 else "9adfff")
		stage.add_child(light)
	var clip:=OS.get_cmdline_user_args().has("--frames")
	for group in ["moon","elf","wild"]:
		var models:=[]
		for i in 3:
			var key:String={"moon":["lastiara","lastiara","swordswoman"],"elf":["archer","archer","archer"],"wild":["wolf","alpha_wolf","spider"]}[group][i]
			var actor=spawn(key)
			models.append(actor)
			actor.position.x=(i-1)*1.58
			actor.rotation.y=-.26
			if group=="wild":
				actor.rotation.y=-.68
				actor.position.x=[-2.18,-.34,1.92][i]
			else:
				var rows:={}
				if group=="elf":
					rows=outfit(4,[1,100,200][i])
					rows[1]={"tpl":1002001}
					rows[2]={"tpl":1012001}
				elif i>0:
					rows=outfit(14,160)
					rows[1]={"tpl":1001001}
				dress(actor,rows)
			actor.act("idle")
			actor._process(.02)
		if group=="wild":
			camera.size=3.34
			camera.position=Vector3(0,3.6,5.2)
			camera.look_at(Vector3(0,.7,0))
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(folder.path_join(group+".png"))==OK)
		if clip:
			var base:int={"moon":0,"elf":84,"wild":168}[group]
			var origin:=camera.transform
			var size:=camera.size
			for frame in 84:
				if frame==54:
					camera.set_perspective(35.,.1,90.)
					camera.rotation_degrees=Vector3(-41.5,45,0)
					camera.position=(camera.basis.z+camera.basis.y*.048)*19.
				for actor in models:
					if frame in [0,18,42,54]:
						actor.act({0:"run",18:"attack",42:"hurt",54:"attack"}[frame])
					actor._process(1./30.)
				await save_view(folder.path_join("take-%04d.png"%(base+frame)))
			camera.set_orthogonal(size,.05,100.)
			camera.transform=origin
		for actor in models:
			actor.free()
	await outfit_review(folder)
	await common_dress(folder)
	await profiles(folder)
	var args:=OS.get_cmdline_user_args()
	if "--baseline" in args:
		await compare(folder,args[args.find("--baseline")+1])

func skeleton_frame(sk:Skeleton3D,rest:bool) -> Array:
	var row:=[]
	for i in sk.get_bone_count():
		var t:=sk.get_bone_global_rest(i) if rest else sk.get_bone_global_pose(i)
		assert(t.is_finite())
		row.append([t.basis.x.x,t.basis.y.x,t.basis.z.x,t.origin.x,
			t.basis.x.y,t.basis.y.y,t.basis.z.y,t.origin.y,
			t.basis.x.z,t.basis.y.z,t.basis.z.z,t.origin.z])
	return row

func capture_poses(folder:String) -> void:
	# Capture the field controller's skeleton in armature space, never world travel.
	for key in Keys+Wildlife:
		var data:={"fps":30,"clips":{}}
		for clip in ["idle","run","attack","hurt","death"]:
			var actor=spawn(key)
			if key in Keys:
				var rows:=outfit(4,100) if key=="archer" else {}
				var family:int={"archer":2,"wizard":3,"moon":4,"assassin":5,"glacier":3,"grace":4}.get(key,1)
				rows[1]={"tpl":1000001+family*1000}
				dress(actor,rows)
			var sk:Skeleton3D=actor.skeleton
			if not data.has("names"):
				data.names=[]
				for i in sk.get_bone_count():
					data.names.append(sk.get_bone_name(i))
				data.rest=skeleton_frame(sk,true)
			actor.act(clip)
			var samples:=[]
			for frame in (45 if clip=="idle" or clip=="death" else 31):
				actor._process(1./30.)
				samples.append(skeleton_frame(sk,false))
			data.clips[clip]=samples
			actor.free()
		var output:=FileAccess.open(folder.path_join(key+".json"),FileAccess.WRITE)
		assert(output)
		output.store_string(JSON.stringify(data,"",false,true))
		output.close()
	print("POSE PASS ",Keys.size()+Wildlife.size()," rigs")

func run() -> void:
	root.add_child(stage)
	Bag.load_catalog()
	check_all()
	var args:=OS.get_cmdline_user_args()
	if "--poses" in args:
		capture_poses(args[args.find("--poses")+1])
	if not args.is_empty() and args[0]!="--poses":
		await review(args[0])
	stage.queue_free()
	if not camera.is_inside_tree():
		camera.free()
	await process_frame
	quit()
