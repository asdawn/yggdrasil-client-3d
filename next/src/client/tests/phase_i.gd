extends "res://tests/phase_h.gd"

func run() -> void:
	var lab := {"Events":null,"Well":{"Stage":"","Rescue":0,"Open":false}}
	preload("res://lab/road_field.gd").normalize_frame(lab)
	check(lab.Events==[] and lab.Well=={},"lab stays on Lion Road during idle ticks")
	shell = preload("res://scenes/Main.tscn").instantiate()
	root.add_child(shell)
	shell.set_process(false)
	shell.live_scene = 11
	shell.live_cid = 9
	shell.live_job = 2
	shell.road_enabled = true
	shell.results_enabled = true
	shell.well_enabled = true
	shell.journal_enabled = true
	shell.show_roster = false
	shell.hp = 97
	shell.max_hp = 113
	shell.mp = 130
	shell.max_mp = 160
	shell._use_face(2)
	shell._layout()
	var c = shell.map_view
	c.set_online(true)
	c.open_at("cave",Vector2i(73,32))
	var tx = preload("res://view/field_tactics.gd")
	check(c.apply_mob_view("cave.well",1,["9,70,33,70,122,0,30,M,true,穴卫,8,72,32,16"]),"guard")
	check(tx.hint(c.mobs[0],c.here).contains("0.75"),"ring timing")
	shell._sync_map()
	await shot("pillar")
	c.open_at("grassland",Vector2i(216,32))
	check(c.apply_mob_view("grassland.ravine",2,["1,119,32,66,100,12,8,W,false,野狼,1,216,32,0","2,119,31,59,100,0,8,W,false,野狼,1,121,32,1","3,123,31,85,200,0,10,W,true,头狼,1,122,31,12"]),"pack")
	check(tx.hint(c.mobs[1],c.here).contains("绕后"),"flanker")
	check(tx.hint(c.mobs[2],c.here).contains("翻倍"),"alpha")
	shell._sync_map()
	await shot("pack")
	var road = shell.road
	var b := projection(false)
	var row: PackedByteArray = shell._str(15,"0,120,12,0,0,109,0")
	check(road.apply_snapshot(shell,b+row).is_empty(),"reject unnegotiated extra data")
	road.tech_enabled = true
	check(road.apply_snapshot(shell,b).is_empty(),"missing technique data")
	for bad in ["57,0,0,0,0,0,0","0,4,13,0,0,0,0","0,2,0,0,1,0,0","0,0,0,0,0,121,0","0,0,0,0","0,0,0,0,0,-1,0"]:
		check(road.apply_snapshot(shell,b+shell._str(15,bad)).is_empty(),"malformed "+bad)
	check(road.tick==0 and road.room==0,"reject before mutation")
	shell._on_frame(0x518a,b+row)
	var state: Dictionary = shell.road_view.state
	check(state.Players[0].ID==9 and state.Players[0].TechCD==0,"local order")
	check(state.Players[1].ID==4 and state.Players[1].Cover==12,"team shield")
	check(state.Players[2].TechCD==109,"archer cooldown")
	var bar = preload("res://ui/road_bar.gd")
	check(bar.tech_status(state.Players[0],state)=="就绪","two fire during lock")
	check(bar.tech_status(state.Players[1],state)=="6.0 秒","cover timer")
	check(bar.tech_status(state.Players[2],state)=="5.5 秒","round cooldown up")
	await shot("cover")
	shell._close_road()
	shell._on_frame(0x518a,projection(true)+shell._str(15,"18,109,0")+shell._str(20,"chill,9,16"))
	check(shell.road_view.state.ChillUntil==119,"chill countdown")
	check(shell.road_view.notice.contains("0.8"),"chill feedback")
	await shot("chill")
	shell.queue_free()
	await process_frame
	await create_timer(0.3).timeout
	print("Techniques checks=%d fails=%d" % [checks,fails])
	quit(1 if fails else 0)
