extends SceneTree
## godot --headless --fixed-fps 60 --script verify.gd
var game
var failed:=0

func _initialize():
	run.call_deferred()

func check(ok:bool, label:String):
	if ok:
		print("OK ",label)
	else:
		push_error(label)
		failed+=1

func click(where:Vector2, button=MOUSE_BUTTON_LEFT):
	var event:=InputEventMouseButton.new()
	event.button_index=button
	event.pressed=true
	event.position=where
	root.push_input(event,true)
	event.pressed=false
	root.push_input(event,true)

func key(code:Key):
	var event:=InputEventKey.new()
	event.pressed=true
	event.keycode=code
	root.push_input(event,true)
	event.pressed=false
	root.push_input(event,true)

func frames(count:int):
	for j in count:
		await process_frame

func check_spring():
	var scene=game.grove
	var pool=scene.spring
	var mirrored:Camera3D=pool.camera
	check(scene.canopy.material_override.get_shader_parameter("wind_kind")==2 and scene.meadow.material_override.get_shader_parameter("wind_kind")==1,"grass and canopy use separate wind weights")
	check(is_equal_approx(mirrored.position.y+game.cam.position.y,2.*pool.LEVEL) and mirrored.fov==game.cam.fov,"mirror camera reflected at water height")
	var p:=Vector3(3.4,pool.LEVEL,2.27)
	var view_uv:Vector2=game.cam.unproject_position(p)/root.get_visible_rect().size
	var mirror_uv:Vector2=mirrored.unproject_position(p)/Vector2(pool.mirror.size)
	check(view_uv.is_equal_approx(Vector2(mirror_uv.x,1.-mirror_uv.y)),"mirror aligns with fixed perspective")
	check((pool.water.layers & mirrored.cull_mask)==0,"mirror excludes its own surface")
	for hero in game.heroes:
		var mesh:MeshInstance3D=hero.get_node("Torso/Regalia")
		check((mesh.layers & mirrored.cull_mask)!=0,"reflected "+game.label_for(hero))
	var dry:=true
	for actor in game.heroes+game.vendors+game.loot+game.beasts:
		if actor.position.z>=scene.waterline(actor.position.x): dry=false
	check(dry,"shoreline keeps all spawns above water")
	check(not scene.clear(5.1,2.73),"water cannot be walked on")
	var start:Vector3=pool.leaves[0].position
	pool.update(.8)
	check(start.distance_to(pool.leaves[0].position)>.03 and pool.drops[0].z>0.,"floating leaf and expanding ripple")
	pool.update(3.)
	check(pool.drops[0].z<0 and pool.leaves[0].position.y>pool.LEVEL,"no ripple before impact")
	pool.update(game.seconds)

func run():
	game=load("res://sanctuary.tscn").instantiate()
	root.add_child(game)
	await frames(3)
	check_spring()
	var fixed:Transform3D=game.cam.global_transform
	var fov:float=game.cam.fov
	check(game.cam.projection==Camera3D.PROJECTION_PERSPECTIVE,"perspective projection")
	check(game.heroes.size()==3 and game.vendors.size()==3 and game.beasts.size()==4 and game.loot.size()==4,"population")
	var point:Vector3=game.floor_at(Vector3(0,0,2.5))
	click(game.cam.unproject_position(point))
	await frames(45)
	check(game.heroes[0].position.distance_to(point)<0.2,"click movement")
	for i in 3:
		var npc:Node3D=game.vendors[i]
		click(game.cam.unproject_position(npc.position+Vector3.UP))
		await frames(162)
		check(game.message.begins_with(game.VENDORS[i]),game.VENDORS[i])
		var offset:Vector2=game.cam.unproject_position(npc.position)-game.cam.unproject_position(game.heroes[0].position)
		check(absf(offset.x)>root.get_visible_rect().size.x*.054,"speaker visible "+str(i))
	for item in game.loot:
		click(game.cam.unproject_position(item.position))
		await frames(195)
		check(not item.visible,game.label_for(item))
	await frames(372)
	check(game.loot.all(func(it): return it.visible),"loot restored")
	for i in 3:
		click(game.hud.slot_center(i))
		check(game.active==i,game.JOBS[i])
		var brute:Node3D=game.beasts[0]
		click(game.cam.unproject_position(brute.position+Vector3.UP*1.33))
		await frames(228)
		check(game.life[brute]==4-i,"attack "+game.JOBS[i])
	key(KEY_2)
	check(game.active==1,"keyboard switch")
	var wolf:Node3D=game.beasts[1]
	for i in 2:
		click(game.cam.unproject_position(wolf.position+Vector3.UP*0.63))
		await frames(92)
	check(not wolf.visible,"defeat")
	await frames(320)
	check(wolf.visible and game.life[wolf]==2,"monster returned")
	key(KEY_H)
	check(not game.hud.visible,"hide HUD")
	check(game.cam.global_transform==fixed and game.cam.fov==fov,"movement and combat keep camera fixed")
	click(Vector2(60,60),MOUSE_BUTTON_WHEEL_UP)
	await frames(48)
	check(game.cam.global_transform==fixed and game.cam.fov==fov,"wheel up ignored")
	click(Vector2(720,405),MOUSE_BUTTON_WHEEL_DOWN)
	await frames(48)
	check(game.cam.global_transform==fixed and game.cam.fov==fov,"wheel down ignored")
	var safe:=true
	for x in range(-22,23):
		for z in range(-15,17):
			if game.nav.is_point_solid(Vector2i(x,z)): continue
			var tile:Vector3=game.floor_at(Vector3(x*.5,0,z*.5))
			var foot:Vector2=game.cam.unproject_position(tile)
			var top:Vector2=game.cam.unproject_position(tile+Vector3.UP*2.9)
			if not root.get_visible_rect().has_point(foot) or not root.get_visible_rect().has_point(top):
				safe=false
	check(safe,"all walkable cells keep the full character on screen")
	var spot:Vector3=game.heroes[game.active].position+Vector3.UP
	check(game.pick_actor(game.cam.unproject_position(spot))==game.heroes[game.active],"character picking")
	var ground:Vector3=game.floor_at(Vector3(1.5,0,-1.0))
	check(game.ground_point(game.cam.unproject_position(ground)).distance_to(ground)<.01,"ground picking")
	print("Failures ",failed)
	quit(failed)
