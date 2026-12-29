extends SceneTree
## Deterministic visual fixtures exercise the live UI and network parser.
## Use -- --out=/tmp/... with a rendering driver to capture optional PNGs.
var shell
var checks := 0
var fails := 0
var out := ""

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		push_error(what)

func shot(tag: String) -> void:
	await process_frame
	await process_frame
	if out!="":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(out.path_join(tag+".png"))==OK,tag)

func projection(well: bool) -> PackedByteArray:
	var b: PackedByteArray = shell._u32(1,11)+shell._u32(2,7 if well else 6)+shell._u32(3,101)
	if well:
		b+=shell._str(4,"front,18,118,0,0,false,610,335,610,335,1200,445,9")
		b+=shell._str(5,"9,6,2,雷杖,0,60,980,407,3,0,0,2,0,0,0,8,0,0")
		b+=shell._str(8,"echo,1,false")
	else:
		b+=shell._str(4,"lock,10,173,2,0,false,145,335,145,335,1199,162,4")
		b+=shell._str(5,"4,3,1,巨剑,8,52,305,308,3,0,0,0,0,0,0,2,0")
		b+=shell._str(6,"9,6,2,雷杖,0,60,625,394,2,0,0,2,0,0,0,2,1")
		b+=shell._str(7,"11,1,3,重弓,0,55,812,317,3,0,0,0,17,0,0,0,1")
	var rows := ["1,seal,480,178,38,1","2,fire,795,190,38,0","3,fire,795,480,38,0","4,cocoon,1040,335,35,0","5,wall,339,435,30,1"] if well else ["1,gate,1035,185,39,1","2,cart,1035,335,39,2","3,gate,1035,485,39,1","4,wall,425,155,26,1","5,wall,425,515,26,1"]
	for i in 5:
		b+=shell._str(10+i,rows[i])
	if not well:
		b+=shell._str(20,"shot,9,14")
	return b

func battle(well: bool) -> void:
	shell._on_frame(0x518a,projection(well))
	check(shell.road.tick==101 and shell.road.in_well==well,"battle projection")

func check_art() -> void:
	const Art = preload("res://view/journey_art.gd")
	for i in 16:
		var tile := Art.tile("landmarks",i) as AtlasTexture
		check(tile!=null and tile.atlas.get_size().x>=tile.region.end.x and tile.atlas.get_size().y>=tile.region.end.y,"landmark %d"%i)
	for job in ["mage_f","archer_f","warrior_m"]:
		for dir in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT,Vector2i(1,1),Vector2i(1,-1),Vector2i(-1,-1),Vector2i(-1,1)]:
			check(Art.direction(Vector2(dir)*6)==dir,"heading")
			var idle := Art.pose(job,"idle",dir,false)
			var walk := Art.pose(job,"walk",dir,false)
			var cast := Art.pose(job,"cast",dir,false)
			check(idle!=null and walk!=null and cast!=null and idle!=cast,"actions "+job)
			if dir!=Vector2i.UP:
				check(walk!=Art.pose(job,"walk",dir,true),"stride")
	const Bag = preload("res://ui/satchel.gd")
	check(Bag.group(2100002)==1 and Bag.group(2100013)==2 and Bag.group(2100014)==0,"potion groups")
	check(Bag.template(2100001).name=="小生命药" and Bag.template(-1).is_empty(),"catalog lookup")
	check(Bag.can_wear(1003001,2) and not Bag.can_wear(2100011,2) and not Bag.can_wear(1002001,2),"reject unusable equipment")

func check_storage(c) -> void:
	const Bag = preload("res://ui/satchel.gd")
	var boots := {"box":Bag.PERSONAL,"slot":47,"iid":21,"tpl":1073022,"qty":1,"bound":1,"rev":2}
	check(Bag.may_store(boots,false) and not Bag.may_store(boots,true),"bound boots stay personal")
	check(not Bag.may_store({"tpl":1003001,"bound":1},false),"no starter storage")
	var marked := {"tpl":1003001,"grade":1,"bound":1,"r1":2000035}
	check(Bag.may_store(marked,false) and not Bag.may_store(marked,true),"etched field weapon stays private")
	c.open_at("royalia",Bag.COUNTER+Vector2i.LEFT)
	shell._sync_map()
	check(c.chart.town_sites(c).has(Bag.COUNTER),"counter marked on city map")
	shell.cells.append(boots)
	shell._open_vault()
	await shot("storage")
	var bag = shell.satchel
	var vault = shell.vault
	check(shell._pages_dual() and bag.storing() and vault.items[47].iid==21,"counter opens both inventories")
	var dest: Vector2 = vault.rect_for(46).get_center()
	var data := {"inventory":bag,"item":bag.items[2]}
	check(vault._can_drop_data(dest,data),"drag from bag into vault")
	vault._drop_data(dest,data)
	check(bag.selected==2 and bag.action.text=="确认存入个人仓" and bag.items.has(2),"drag stages without moving")
	var expired: Dictionary = bag.items[2].duplicate()
	expired.rev = 99
	check(not vault._can_drop_data(dest,{"inventory":bag,"item":expired}),"stale drag")
	vault.switch(1)
	check(vault.items.is_empty() and bag.action.text=="确认存入共享页","shared tab changes destination")
	shell._latest_page("right").get_meta("close").pressed.emit()
	check(shell.focus_stack.is_empty() and not is_instance_valid(shell.vault),"closing bag leaves no orphan vault")
	shell.cells.pop_back()
	await process_frame

func run() -> void:
	check_art()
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
	shell.max_hp=160
	shell.max_mp=210
	shell.hp=113
	shell.mp=163
	shell.coins=328
	shell.main_iid=11
	shell.cells=[{"box":2,"slot":1,"iid":11,"tpl":1003001,"qty":1},{"box":1,"slot":0,"iid":12,"tpl":2100001,"qty":2},{"box":1,"slot":2,"iid":13,"tpl":2100011,"qty":3}]
	shell._use_face(2)
	shell._layout()
	var c = shell.map_view
	c.set_online(true)
	c.sound.playback_enabled = true
	c.sound.select("royalia")
	await process_frame
	await process_frame
	await create_timer(0.45).timeout
	check(c.sound.music.playing and c.sound.air.playing and not c.sound.drums.playing,"city mix")
	c.sound.cue("echo",111)
	check(c.sound.effects.echo.position.x==111,"positional cue")
	c.sound.toggle()
	await physics_frame
	check(c.sound.air.stream_paused and not c.sound.effects.echo.playing,"mute layers")
	c.sound.toggle()
	await physics_frame
	for pos in [Vector2i(48,28),Vector2i(48,55),Vector2i(27,34)]:
		c.open_at("royalia",pos)
		shell._sync_map()
		await shot("city%d"%pos.y)
	shell._push_panel("背包")
	await shot("inventory")
	check(shell.satchel.main.iid==11 and shell.satchel.selected==0 and shell.satchel.items.size()==2,"inventory")
	check(shell.hud.buttons()[6][2]==KEY_G,"city shortcuts")
	shell._pop_panel()
	await check_storage(c)
	c.open_at("grassland",Vector2i(24,31))
	c.advance(10)
	c.move_to(Vector2i(25,31))
	check(c.here==Vector2i(25,31) and c.camera()==Vector2(24,31),"logical position precedes glide")
	c.advance(13)
	c.interpolate(0.5)
	check(c.camera().is_equal_approx(Vector2(24.7,31)),"smooth motion between server ticks")
	c.advance(15)
	check(c.camera()==Vector2(c.here),"glide settles")
	c.move_to(Vector2i(26,31))
	c.advance(19)
	var early: Vector2 = c.camera()
	c.move_to(Vector2i(27,31))
	check(c.camera()==early,"early update has no jump")
	c.advance(24)
	c.move_to(Vector2i(24,31))
	check(c.camera()==Vector2(c.here),"relocations snap without sliding")
	c.apply_mob_view("grassland.farm",1,["1,27,32,83,100,9,3,W,false,野狼,1,24,31,0","2,21,31,90,90,0,2,S,false,田鼠,3,20,32,20"])
	shell._sync_map()
	await shot("field")
	var stats: PackedByteArray = shell._u16(11,2)+shell._u32(17,278)+shell._u32(18,278)+shell._u32(19,116)+shell._u32(20,116)+shell._q(21,328)
	shell._on_frame(shell.MSG_SELF,stats)
	c.advance(34)
	shell._on_frame(shell.MSG_SELF,stats)
	await shot("level")
	check(c.promoted_level==2 and c.promotion_tick==24,"level animation")
	check(c.unpack_offset(0xc030)==Vector2(0.375,-0.5),"signed waypoint offset")
	c.move_to(Vector2i(25,32),5,Vector2(0,-0.5))
	c.advance(36)
	c.interpolate(sqrt(1.25)*2.5-2.0)
	check(c.camera().is_equal_approx(Vector2(24.5,31.25)),"continuous mouse heading")
	c.advance(40)
	c.move_to(Vector2i(26,32))
	c.advance(46)
	check(c.camera()==Vector2(26,32),"angled glide reaches the target")
	c.move_to(Vector2i(24,31))
	check(shell.hud.buttons()[6][2]==KEY_M,"route shortcuts")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	shell.hud.click(press,6)
	await shot("map")
	check(c.chart.opened and shell.overlay.visible,"chart above HUD")
	c.chart.opened = false
	await create_timer(0.45).timeout
	check(c.sound.drums.playing and c.sound.drums.stream.loop_end==240000,"96 bpm loop")
	battle(false)
	await shot("road")
	check(c.sound.danger==2 and shell.road_view.shots[9]==101,"locked charge, caster")
	shell.road_view.receive(shell.road_view.state)
	check(shell.road_view.shots.size()==1,"duplicate frame")
	var arena = shell.road_view
	var frame: Dictionary = arena.state.duplicate(true)
	frame.Events = []
	frame.Tick += 1
	frame.Players[0].At.X += 12
	arena.receive(frame)
	arena.progress = 0.55
	var runner: Dictionary = frame.Players[0]
	var position_before: Vector2 = arena.display_position(runner)
	var pose_before: Vector4 = arena.strides[runner.ID].sample(frame.Tick+arena.progress)
	frame = frame.duplicate(true)
	frame.Tick += 1
	frame.Players[0].At.X += 12
	arena.receive(frame)
	check(arena.display_position(frame.Players[0]).is_equal_approx(position_before),"early arena update preserves position")
	check(arena.strides[runner.ID].sample(frame.Tick).is_equal_approx(pose_before),"early arena update preserves stride")
	arena.progress = 1.0
	frame = frame.duplicate(true)
	frame.Tick += 1
	arena.receive(frame)
	check(arena.progress==0.0,"render settling frames after stopping")
	shell._close_road()
	check(c.sound.danger==0,"return to exploration")
	battle(true)
	await shot("well")
	await create_timer(0.45).timeout
	check(c.sound.track=="cave" and c.sound.drums.stream.loop_end==288000,"80 bpm loop")
	shell.queue_free()
	await process_frame
	await create_timer(0.35).timeout
	print("Presentation checks=%d fails=%d" % [checks,fails])
	quit(1 if fails else 0)
