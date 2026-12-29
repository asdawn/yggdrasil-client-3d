extends "res://tests/phase_h.gd"

func chapter(values: Array) -> PackedByteArray:
	var body := PackedByteArray()
	for i in values.size():
		body+=shell._u32(i+1,values[i])
	return body

func packet(body: PackedByteArray) -> PackedByteArray:
	var header := PackedByteArray([0x8e,0x51,0,0,0,0,0])
	header.encode_u16(5,body.size())
	return header+body

func key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = code
	shell._unhandled_input(ev)

func run() -> void:
	shell = preload("res://scenes/Main.tscn").instantiate()
	root.add_child(shell)
	shell.set_process(false)
	shell.live_scene = 11
	shell.live_cid = 9
	shell.live_job = 2
	shell.bell_enabled = true
	shell.road_enabled = true
	shell.results_enabled = true
	shell.well_enabled = true
	shell.journal_enabled = true
	shell.show_roster = false
	shell.hp = 113
	shell.max_hp = 113
	shell.mp = 160
	shell.max_mp = 160
	shell._use_face(2)
	shell._layout()
	var c = shell.map_view
	var b = c.bell
	c.set_online(true)
	c.open_at("royalia",Vector2i(48,28))
	shell._on_frame(0x518e,chapter([11,0,0,0,0,0,0,0,0,0,0,0]))
	check(b.ready,"chapter enabled")
	for i in 16:
		check(c.Journey.tile("bell",i)!=null,"cast art")
	for pt in b.TOWN:
		var beside: Vector2i = c.approach(pt)
		check(not c.walkable(pt.x,pt.y) and beside==pt+Vector2i.UP and c.walkable(beside.x,beside.y),"town contact")
	for item in c.fixtures:
		check(c.walkable(item.at.x,item.at.y)==(item.kind=="gate"),"fixture "+item.kind)
	check(not c.walkable(47,57) and not c.walkable(49,57) and c._reaches(48,28,48,57),"pass through arch between solid pillars")
	for pt in [Vector2i(42,30),Vector2i(44,53),Vector2i(43,54),Vector2i(48,44),Vector2i(53,30),Vector2i(69,20)]:
		check(c.ground_at(pt.x,pt.y) and not c.walk_to(pt.x,pt.y),"solid object on open ground")
	check(c._reaches(48,28,48,55),"path around fountain to gate")
	var seq: int = shell.action_seq
	shell._server_move(Vector2i(43,53))
	check(shell.action_seq==seq,"blocked click sends no request")
	shell._sync_map()
	await shot("plaza")
	c.open_at("royalia",Vector2i(51,27))
	key(KEY_J)
	await shot("letter")
	check(b.opened and shell.overlay.visible and b.talk(c)[2]==16,"letter")
	shell._on_frame(0x518e,chapter([11,1,1,1,0,0,0,0,0,0,16,0]))
	check(b.steps==1 and b.bronze==1 and b.talk(c)[2]==0,"confirmed acceptance")
	check(not b.apply(shell,chapter([11,1,1,8,0,0,0,0,0,0,0,0])),"same revision cannot mint bronze")
	check(not b.apply(shell,chapter([11,0,0,0,0,0,0,0,0,0,0,0])),"no rollback")
	check(not b.apply(shell,chapter([11,2,1,1,1,2,0,0,0,0,0,0])),"invalid temper")
	key(KEY_4)
	check(b.choice==3 and not b.near(c),"city contacts")
	key(KEY_ESCAPE)
	c.open_at("grassland",Vector2i(32,31))
	check(not c.try_step(0,1) and c.here==Vector2i(32,31),"cannot step onto scout")
	for pt in [Vector2i(31,32),Vector2i(6,33),Vector2i(10,33),Vector2i(8,35),Vector2i(183,34)]:
		check(not c.walkable(pt.x,pt.y),"wreck and camp footprints")
	for pt in b.MARKS:
		var beside: Vector2i = c.approach(pt)
		check(c.walkable(pt.x,pt.y)==(pt==b.MARKS[1]) and c.walkable(beside.x,beside.y),"field contact")
	shell._sync_map()
	await shot("wreck")
	key(KEY_J)
	check(b.choice==9 and b.talk(c)[2]==24,"start escort")
	shell._on_frame(0x518e,chapter([11,1,1,1,0,0,0,0,0,900,24,0]))
	check(b.choice==10 and b.talk(c)[2]==25,"deliver escort")
	key(KEY_ESCAPE)
	c.open_at("royalia",Vector2i(50,54))
	c.road_flags = 20
	shell._on_frame(0x518e,chapter([11,5,65,6,0,0,0,0,0,0,0,0]))
	key(KEY_J)
	check(b.choice==8 and b.talk(c)[2]==27,"driver home")
	key(KEY_ESCAPE)
	await more(c,b)
	var first := packet(chapter([11,7,65,4,2,0,2,1,640,0,0,0]))
	var second := packet(chapter([11,8,65,5,2,0,2,2,630,0,0,0]))
	shell.inbox = first.slice(0,3)
	shell._drain()
	check(b.rev==6 and shell.inbox.size()==3,"split header")
	shell.inbox.append_array(first.slice(3)+first+second.slice(0,13))
	shell._drain()
	check(b.rev==7 and b.bronze==4 and shell.inbox.size()==13,"batched duplicates and partial tail")
	shell.inbox.append_array(second.slice(13))
	shell._drain()
	check(b.rev==8 and b.best==630 and shell.inbox.is_empty(),"complete tail")
	check(not b.apply(shell,chapter([11,9,65,6,2,0,2,3,660,0,0,0])),"best time cannot increase")
	shell.queue_free()
	await process_frame
	await create_timer(0.3).timeout
	print("PC beta checks=%d fails=%d" % [checks,fails])
	quit(1 if fails else 0)

func more(c,b) -> void:
	c.open_at("royalia",Vector2i(27,34))
	shell._sync_map()
	key(KEY_J)
	key(KEY_X)
	check(b.workshop and b.choice==5,"smith")
	key(KEY_DOWN)
	check(b.recipe==1,"browse")
	shell._on_frame(0x518e,chapter([11,6,65,3,2,0,2,0,0,0,31,0]))
	check(b.socket==2 and b.bronze==3,"forged")
	await shot("smith")
	key(KEY_ESCAPE)
	var body := projection(false)
	var inserts: PackedByteArray = shell._u8(17,0)+shell._u8(18,6)+shell._u8(19,11)
	check(shell.road.apply_snapshot(shell,body+shell._u8(17,8)).is_empty(),"invalid ember")
	var state: Dictionary = shell.road.apply_snapshot(shell,body+inserts)
	check(state.Players[0].Insert==2 and state.Players[0].Tempered and state.Players[2].Ember,"individual equipment")
	shell._close_road()
	var fight: PackedByteArray = shell._u32(1,11)+shell._u32(2,7)+shell._u32(3,69)
	fight+=shell._str(4,"crush,15,120,0,0,false,610,335,610,335,790,205,9")
	fight+=shell._str(5,"9,6,2,雷杖,0,60,853,304,3,0,0,2,0,0,0,2,0,0")
	fight+=shell._str(8,"sluice,0,false")
	var rows := ["1,plate,790,205,52,0","2,plate,790,465,52,0","3,sluice,175,335,45,1","4,wall,315,155,29,1","5,wall,315,515,29,1"]
	for i in 5:
		fight+=shell._str(10+i,rows[i])
	check(shell.road.apply_snapshot(shell,fight).is_empty(),"no guardian without challenge state")
	shell._on_frame(0x518a,fight+shell._str(16,"1,2,69")+shell._u8(17,6))
	check(shell.road.tick==69 and shell.road.in_well,"guardian")
	await shot("sluice")
	for code in [KEY_F8,KEY_F9]:
		var ev := InputEventKey.new()
		ev.pressed = true
		ev.keycode = code
		shell._input(ev)
	check(c.Comfort.contrast and c.Comfort.reduced,"accessible warning and movement")
	c.Comfort.loaded = false
	c.Comfort.reduced = false
	c.Comfort.restore()
	check(c.Comfort.reduced and c.camera()==Vector2(c.here),"restore display options")
	c.Comfort.until = 0
	await shot("contrast")
	var queen: PackedByteArray = projection(true)+shell._u8(17,6)
	for suffix in ["","2,2,101","1,1,101","1,2,65"]:
		var invalid: PackedByteArray = queen if suffix=="" else queen+shell._str(16,suffix)
		check(shell.road.apply_snapshot(shell,invalid).is_empty() and shell.road.tick==69,"bad route snapshot "+suffix)
	check(shell.road.apply_snapshot(shell,projection(true)+shell._str(16,"1,2,101")).is_empty(),"missing insert record")
	shell._on_frame(0x518a,queen+shell._str(16,"1,2,101"))
	check(shell.road.tick==101 and shell.road_view.state.Vault.Plates==2,"flooded queen")
	fight.encode_u32(14,102)
	check(shell.road.apply_snapshot(shell,fight+shell._str(16,"1,2,102")+shell._u8(17,6)).is_empty() and shell.road.tick==101,"guardian cannot return")
	await shot("flood")
	c.Comfort.toggle(KEY_F8)
	c.Comfort.toggle(KEY_F9)
	shell._close_road()
