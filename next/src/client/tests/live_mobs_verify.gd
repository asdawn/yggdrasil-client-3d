extends SceneTree

var checks := 0
var fails := 0

func check(ok: bool) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("Live FAIL ", checks)

func _initialize() -> void:
	verify.call_deferred()

func verify() -> void:
	var shell := preload("res://scenes/Main.tscn").instantiate()
	root.add_child(shell)
	var map = shell.map_view
	shell.live_scene = 10
	map.set_online(true)
	map.open_at("grassland", Vector2i(23,32))
	check(map.mobs.is_empty())
	var body := PackedByteArray()
	body.append_array(shell._u32(1,10))
	body.append_array(shell._u32(2,7))
	body.append_array(shell._str(3,"grassland.farm"))
	body.append_array(shell._u8(4,1))
	body.append_array(shell._str(5,"9,24,32,80,80,5,1,M,false,乳狼"))
	shell._on_frame(0x5189,body)
	check(map.mob_at(24,32).get("eid") == 9)
	check(not map.player_swing(0))
	for i in 120:
		map.advance(i)
	check(map.mob_at(24,32).get("hp") == 80 and map.mob_at(24,32).get("wind") == 5)
	map.target_eid = 9
	check(not map.apply_mob_view("grassland.farm",8,["bad"]))
	check(not map.apply_mob_view("grassland.farm",6,[]))
	check(map.target_eid == 9)
	check(map.apply_mob_view("grassland.farm",8,[]))
	check(map.mobs.is_empty() and map.target_eid == 0)
	shell.queue_free()
	await create_timer(0.15).timeout
	print("Live checks=%d fails=%d" % [checks,fails])
	quit(1 if fails else 0)
