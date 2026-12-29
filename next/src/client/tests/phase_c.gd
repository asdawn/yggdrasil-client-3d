extends SceneTree
const Tactics = preload("res://view/field_tactics.gd")
var checks := 0
var fails := 0

func check(ok: bool) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("Adventure FAIL ",checks)

func _initialize() -> void:
	verify.call_deferred()

func verify() -> void:
	var shell := preload("res://scenes/Main.tscn").instantiate()
	root.add_child(shell)
	shell.set_process(false)
	shell.live_cid = 4
	shell.live_scene = 1
	shell.live_job = 1
	shell.road_enabled = true
	shell.results_enabled = true
	shell.well_enabled = true
	var c = shell.map_view
	c.set_online(true)
	c.open_at("royalia",Vector2i(48,28))
	shell._sync_map()
	check(c.guide.enabled and c.guide.kit()==3)
	check(c.guide.handle(shell,KEY_F3) and c.guide.lesson)
	await process_frame
	check(c.guide.handle(shell,KEY_F3) and not c.guide.lesson)
	check(not c.guide.handle(shell,KEY_E))
	c.open_at("royalia",Vector2i(27,34))
	check(c.guide.handle(shell,KEY_E) and c.guide.kit()==4 and c.guide.kit(true)==3)
	await process_frame
	c.open_at("royalia",Vector2i(48,55))
	shell._sync_map()
	check(shell.status_lbl.text.contains("盾剑 / 巨剑"))
	c.road_flags = 31
	await process_frame
	c.open_at("grassland",Vector2i(8,32))
	shell._sync_map()
	check(shell.status_lbl.text.contains("西井"))
	check(c.chart.next_stop("grassland",8,false)==5 and c.chart.next_stop("grassland",8,true)==87)
	check(c.chart.next_stop("grassland",392,true)==567 and c.chart.next_stop("cave",183,true)==200)
	check(c.chart.key(shell,KEY_M) and c.chart.opened)
	c.chart.chart(c,0,0)
	check(not c.chart.runs.is_empty())
	await process_frame
	check(c.chart.key(shell,KEY_ESCAPE) and not c.chart.opened)
	shell._reset_result()
	check(not c.guide.alternate and c.road_flags==0)
	c.open_at("grassland",Vector2i(24,32))
	for i in range(1,10):
		var row := "1,25,32,80,80,24,5,W,false,测试,%d,24,32,0" % i
		check(c.apply_mob_view("grassland.farm",i*2,[row]))
		check(not Tactics.hint(c.mobs[0],c.here).is_empty())
		await process_frame
		row = "1,25,32,80,80,0,5,W,false,测试,%d,24,32,25" % i
		check(c.apply_mob_view("grassland.farm",i*2+1,[row]))
		await process_frame
	check(not c.apply_mob_view("grassland.farm",80,["1,25,32,80,80,0,5,W,false,测试,10,0,0,0"]))
	check(c.mob_revision==19)
	shell.queue_free()
	await process_frame
	print("Adventure checks=%d fails=%d" % [checks,fails])
	quit(1 if fails else 0)
