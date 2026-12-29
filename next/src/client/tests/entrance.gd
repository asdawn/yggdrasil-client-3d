extends SceneTree
## --verify-entrance uses a temporary server. Without --server the same screens
## can be inspected offline with -- --out=<absolute screenshot directory>.
const Gate = preload("res://ui/entrance.gd")
const CODE := [KEY_UP,KEY_UP,KEY_DOWN,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_LEFT,KEY_RIGHT,KEY_A,KEY_B,KEY_A,KEY_B]
var shell
var gate
var online := false
var out := ""
var fails := 0
var full_on_level := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--server="):
			online = true
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(out)
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		push_error(what)


func wait_for(condition: Callable, tag: String) -> void:
	var until := Time.get_ticks_msec()+15000
	while not condition.call():
		if Time.get_ticks_msec()>=until:
			push_error(tag+" timed out at "+str(shell.map_view.here)+" "+shell.log_box.get_parsed_text())
			quit(1)
			return
		await process_frame


func shot(tag: String) -> void:
	await process_frame
	if out!="":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(out.path_join(tag+".png"))==OK,tag)


func press(code: int, repeat := false) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	e.echo = repeat
	root.push_input(e)


func run() -> void:
	shell = preload("res://scenes/Main.tscn").instantiate()
	root.add_child(shell)
	gate = shell.entrance
	await shot("login")
	check(gate.page==Gate.Page.LOGIN and not shell.name_edit.visible and not shell.map_chip.visible,"login")
	var reduced: bool = gate.Comfort.reduced
	gate.Comfort.reduced = true
	gate._update_wind()
	var frozen: float = gate.elapsed
	gate._process(1.0)
	check(gate.elapsed==frozen and gate.wind.get_shader_parameter("strength")==0.0,"wind stops with reduced motion")
	gate.Comfort.reduced = reduced
	gate._update_wind()
	if online and "--resume" in OS.get_cmdline_user_args():
		shell.login_edit.text = "trial16"
		shell.pass_edit.text = "temporary"
		gate.submit()
		await wait_for(func():return shell.roster.size()==2,"restore roster")
		check(shell.roster[0].job==90 and shell.roster[1].job==2,"restored identities")
		shell.roster_list.select(0)
		gate.submit()
		await wait_for(func():return shell.max_hp==240 and shell.cells.size()==3,"restored hero")
		check(shell.live_level==1 and shell.live_rank==0 and shell.live_xp==0,"restored starting progress")
		await finish()
		return
	gate.secondary.pressed.emit()
	check(gate.confirm.visible and not shell.roster_list.visible,"registration")
	await shot("register")
	shell.login_edit.text = "trial16"
	shell.pass_edit.text = "temporary"
	gate.submit()
	check(shell.phase=="idle" and gate.hint.text.contains("不一致"),"confirmation")
	gate.confirm.text = shell.pass_edit.text
	if online:
		gate.primary.pressed.emit()
		await wait_for(func():return shell.roster_received,"registration")
	else:
		shell._on_frame(shell.MSG_AUTH_OK,PackedByteArray())
		shell._on_frame(shell.MSG_PERSON,shell._u8(6,0))
	check(gate.page==Gate.Page.ROSTER and gate.primary.disabled and shell.roster.is_empty(),"empty roster")
	await shot("empty")
	gate.secondary.pressed.emit()
	check(gate.page==Gate.Page.CREATE and shell.job_pick.item_count==6,"creation")
	await shot("creation")
	shell.name_edit.grab_focus()
	for code in CODE:
		press(code)
	check(shell.job_pick.item_count==6,"name input excludes code")
	root.gui_release_focus()
	for code in CODE.slice(0,11):
		press(code)
	press(KEY_B,true)
	check(shell.job_pick.item_count==6,"no early or repeat unlock")
	press(KEY_B)
	check(gate.cards[90].visible and shell.job_pick.get_selected_id()==11 and not shell.wait_create,"reveal only")
	gate.cards[90].pressed.emit()
	check(not shell.name_edit.visible and shell.job_pick.get_selected_id()==90,"hero choice")
	await shot("hero")
	gate.back()
	gate.back()
	check(not gate.cards[90].visible and shell.job_pick.item_count==6,"temporary option cleared")
	for code in CODE:
		press(code)
	gate.cards[90].pressed.emit()
	if online:
		gate.primary.pressed.emit()
		await wait_for(func():return shell.roster.size()==1,"hero created")
		check(shell.roster[0].level==1 and shell.roster[0].job==90,"server template")
		gate.back()
		gate.cards[2].pressed.emit()
		shell.name_edit.text = "旅人"
		gate.submit()
		await wait_for(func():return shell.roster.size()==2,"ordinary character")
		check(shell.roster_list.get_selected_items()[0]==1,"created character selected")
		gate.switch_account.pressed.emit()
		check(gate.page==Gate.Page.LOGIN and shell.roster.is_empty(),"logout")
		shell.pass_edit.text = "wrong"
		gate.submit()
		await wait_for(func():return shell.auth_error==1004,"wrong password")
		check(not gate.primary.disabled and gate.hint.text.contains("口令"),"login retry")
		shell.pass_edit.text = "temporary"
		gate.submit()
		await wait_for(func():return shell.roster.size()==2,"relogin")
	else:
		gate.go(Gate.Page.ROSTER)
		shell.roster = [{"cid":1,"job":90,"level":1,"name":"拉丝媞雅拉","place":"royalia"},{"cid":2,"job":2,"level":1,"name":"旅人","place":"royalia"}]
		shell._fill_list(0)
		gate.refresh()
	shell.roster_list.select(0)
	await shot("roster")
	if online:
		gate.submit()
		await wait_for(func():return shell.max_hp>0 and shell.cells.size()>=3,"enter")
		check(shell.hp==240 and shell.mp==108 and shell.live_job==90,"starting stats")
		check(shell.live_level==1 and shell.live_rank==0 and shell.live_xp==0 and shell.next_xp==110,"starting progress")
		check(shell.mastery==[0,0,0],"starting mastery")
		for tpl in [1090001,1090002,1090003]:
			check(shell.cells.any(func(c):return c.tpl==tpl and c.box==2 and c.bound!=0),"equipped %d"%tpl)
	else:
		shell._on_frame(shell.MSG_PRESENCE,shell._u8(2,3)+shell._q(3,1)+shell._u32(5,2))
		shell.map_view.open_at("royalia",Vector2i(48,28))
		shell.road_enabled = true
		shell.hp = 240
		shell.max_hp = 240
		shell.mp = 108
		shell.max_mp = 108
		shell._sync_map()
	var field = shell.map_view
	check(field.identity=="hero" and not gate.visible and shell.map_chip.visible,"hero in world")
	await shot("town")
	shell.menu_btns[0].pressed.emit()
	if online:
		await wait_for(func():return shell.stat_now==[10,10,10,10],"hero starting attributes")
		check(shell.stat_growth.text.contains("0 / 110") and shell.free_points==0,"starting character panel")
	await shot("hero_growth")
	shell._pop_panel()
	await process_frame
	press(KEY_M)
	await shot("town_chart")
	check(field.chart.opened and shell.overlay.visible,"city map")
	press(KEY_M)
	check(shell.map_chip.marker(Vector2(8,32),0)==shell.map_chip.marker(Vector2(200,32),192),"zone offset")
	check(shell.map_chip.marker(Vector2(8,33),0).y<shell.map_chip.marker(Vector2(8,32),0).y,"north up")
	shell._apply_scale(125)
	check(shell.map_chip.position.y>49 and shell.map_chip.position.x>983,"large map clears controls")
	shell._push_panel("背包")
	check(not shell.map_chip.visible,"map yields to bag")
	shell._pop_panel()
	shell._apply_scale(100)
	check(shell.map_chip.visible,"map restored")
	if online:
		press(KEY_UP)
		await wait_for(func():return field.here==Vector2i(48,29),"hero walks")
		check(field.action()=="walk" and field.step_duration==8,"walking pace")
		var release := InputEventKey.new()
		release.keycode = KEY_UP
		root.push_input(release)
		check(shell.held_direction==0,"release ends continuous input")
		await wait_for(func():return field.here==Vector2i(48,30),"held direction continues without key repeat")
		shell._server_move(Vector2i(48,55))
		await wait_for(func():return field.here!=Vector2i(48,30),"hero runs")
		var distance: float = (Vector2(field.here-Vector2i(48,30))+field.step_offset).length()
		check(field.action()=="run" and is_equal_approx(field.step_duration,5*distance),"running pace around fountain")
		await wait_for(func():return shell._at_lion_gate(),"walk to road")
		press(KEY_E)
		await wait_for(func():return shell.road.room!=0 and shell.road_view.is_visible_in_tree() and shell.road_view.state.has("Players"),"hero joins expedition")
		await process_frame
		check(shell.road_view.state.Players[0].Appearance==90,"expedition appearance")
		if "--mouse" in OS.get_cmdline_user_args():
			var initial: Vector2 = Vector2(shell.road_view.state.Players[0].At.X,shell.road_view.state.Players[0].At.Y)
			click(Vector2(initial.x,initial.y+80))
			await wait_for(func():return shell.road_view.state.Players[0].At.Y>initial.y,"road mouse move")
			var boss: Dictionary = shell.road_view.state.Beast
			click(Vector2(boss.X,boss.Y))
			await wait_for(func():return shell.road.mask&16,"approach and hold attack")
			var seq: int = shell.road.seq
			click(Vector2(boss.X,boss.Y),true)
			check(shell.road.seq>seq,"road right click")
			click(shell.road_mouse.BUTTONS[3].get_center())
			check(shell.road_mouse.confirm and not shell.road.quiet,"withdraw needs a second click")
			click(shell.road_mouse.BUTTONS[3].get_center())
		else:
			press(KEY_ESCAPE)
		await wait_for(func():return shell.road.room==0,"withdraw")
		press(KEY_PAGEUP)
		await wait_for(func():return field.map_key=="grassland","walk out through the arch")
		check(field.here==Vector2i(8,32) and shell.road.room==0,"arrive safely at the farm")
		shell._server_move(Vector2i(12,30))
		await wait_for(func():return field.here.x==9,"angled move")
		check(field.step_offset==Vector2(0,-0.5) and is_equal_approx(field.step_duration,sqrt(1.25)*5.0),"server angle and distance")
		await wait_for(func():return field.here==Vector2i(12,30),"end angled move")
		check(field.step_offset==Vector2.ZERO,"arrive at cell centre")
		for down in [true,false]:
			for key in [KEY_RIGHT,KEY_UP]:
				var combo := InputEventKey.new()
				combo.keycode = key
				combo.pressed = down
				Input.parse_input_event(combo)
				Input.flush_buffered_events()
		await wait_for(func():return field.here==Vector2i(13,31),"two arrows walk diagonally")
		check(is_equal_approx(field.step_duration,sqrt(2.0)*8.0) and shell.held_direction==0,"diagonal walk pace and release")
		shell._server_move(Vector2i(3,32))
		await wait_for(func():return field.map_key=="royalia","return via west edge")
		check(field.here==Vector2i(48,52),"return lands clear of the arch")
		shell.leave_button.pressed.emit()
		await wait_for(func():return shell.live_cid==0,"return to selection")
		check(gate.visible and gate.page==Gate.Page.ROSTER and not shell.map_chip.visible,"return to roster")
		shell.roster_list.select(1)
		gate.submit()
		await wait_for(func():return shell.live_job==2 and shell.max_hp>0,"ordinary character selection")
		check(field.identity=="mage_f","ordinary appearance restored")
		if "--mouse" in OS.get_cmdline_user_args():
			await wait_for(func():return field.map_key=="arcana","mage born in arcana")
			shell.field_mouse.start(shell,"shop",0,Vector2i(57,29))
			await wait_for(func():return shell._page_open("商店"),"mage city merchant")
			shell._server_price()
			await wait_for(func():return shell.quote_id>0,"mage city trade quote")
			shell._pop_panel()
			field.chart.key(shell,KEY_M)
			await process_frame
			click(field.chart.marker(48,3,0))
			await wait_for(func():return field.map_key=="royalia","mage returns by south gate")
			await mouse_loop()
	else:
		field.open_at("grassland",Vector2i(24,31))
		field.apply_mob_view("grassland.farm",1,["1,27,32,83,100,9,3,W,false,野狼,1,24,31,0"])
		shell._sync_map()
		await shot("field")
		for key in ["sylvan","arcana"]:
			shell.live_job = 3 if key=="sylvan" else 2
			field.identity = field.Art.identity(shell.live_job)
			field.open_at(key,Vector2i(48,28))
			shell._sync_map()
			await shot(key)
		field.open_at("shadowmoor",Vector2i(69,32))
		field.apply_mob_view("shadowmoor.trail",2,["3,72,32,300,300,12,12,B,true,亡灵巫师,9,69,32,0"])
		shell._sync_map()
		field.fx.cast(field,204,17,3)
		field.fx.number(field.tick_now,Vector2i(72,32),127,true)
		field.fx.number(field.tick_now,field.here,34,false,true)
		await shot("meteor")
		field.fx.finish = field.tick_now-4
		field.queue_redraw()
		await shot("ice")
		for i in 6:
			shell.field_mouse.drops[i] = {"icon":i,"at":Vector2i(67+i,30),"slot":Vector2i(135+i*2,61),"born":field.tick_now-12,"coin":120 if i==0 else 0,"tpl":0}
		field.queue_redraw()
		await shot("loot")
		shell.field_mouse.leave()
		field.open_at("sands",Vector2i(8,32))
		shell._sync_map()
		field.chart.opened = true
		await shot("regions")
		field.chart.opened = false
		field.open_at("arcana",Vector2i(56,29))
		shell._sync_map()
		shell._push_panel("商店")
		await shot("merchant")
		shell._pop_panel()
	await finish()


func click(pos: Vector2,right:=false) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
		event.position = pos
		event.global_position = pos
		event.pressed = down
		root.push_input(event,true)


func field_point(pos: Vector2) -> Vector2:
	return preload("res://view_math.gd").design_of(pos,shell.map_view.camera())


func mouse_loop() -> void:
	var c = shell.map_view
	await wait_for(func():return c.bell.ready and shell.live_scene and shell.live_job==2,"field ready")
	await create_timer(0.3).timeout
	click(field_point(Vector2(51.5,28.6)))
	await wait_for(func():return c.bell.opened and c.bell.choice==0 and c.bell.near(c),"click NPC and approach")
	await process_frame
	click(c.BellPage.MAIN.get_center())
	await wait_for(func():return c.bell.steps&1,"accept letter")
	click(c.BellPage.row(4).get_center())
	await wait_for(func():return c.bell.opened and c.bell.choice==4 and c.bell.near(c),"walk to merchant")
	await process_frame
	click(c.BellPage.EXTRA.get_center())
	await wait_for(func():return shell._page_open("商店"),"shop page")
	shell._server_price()
	await wait_for(func():return shell.quote_id>0,"price")
	check(shell.quote_total==100 and shell.trade_button.disabled==(shell.coins<100),"only affordable quotes are confirmable")
	if shell.coins<100:
		check("还差" in shell.trade_label.text and "AQUA 不足" in shell.trade_button.text,"show shortfall without debit")
	if shell.coins>=100:
		var initial: int = shell.coins
		shell.trade_button.pressed.emit()
		await wait_for(func():return shell.coins==initial-100 and not shell.trade_kind,"buy once")
	shell._pop_panel()
	shell._push_panel("技能")
	shell._pop_panel()
	shell._push_panel("更多")
	shell.Pages.dispatch(shell,["狮门",KEY_G])
	await wait_for(func():return shell._at_lion_gate(),"gate")
	shell.Pages.dispatch(shell,["绕行",KEY_E,true])
	await wait_for(func():return c.map_key=="grassland" and c.mobs.size()>0,"field")
	for x in [13,18]:
		await create_timer(0.35).timeout
		click(field_point(Vector2(x+0.5,32.5)))
		await wait_for(func():return c.here.x>=x,"click ground")
	await create_timer(0.35).timeout
	# A second mob can hit in the same render frame as the level-up packet.
	shell.promoted.connect(func(lv): full_on_level = c.promoted_level==lv and shell.hp==shell.max_hp and shell.mp==shell.max_mp)
	var wolf: Dictionary = c.mobs[0]
	var eid: int = wolf.eid
	click(field_point(Vector2(wolf.x+0.5,wolf.y+0.5)),true)
	await wait_for(func():return shell.mastery[1]>0,"right click spell")
	await create_timer(0.55).timeout
	for m in c.mobs:
		if m.eid==eid:
			click(field_point(Vector2(m.x+0.5,m.y+0.5)))
	await wait_for(func():return shell.live_level>=2 and shell.field_mouse.drops.size()>0,"kill and level")
	check(full_on_level and c.promoted_level==shell.live_level,"level flash and full vitals %s"%str([c.promoted_level,shell.live_level,shell.hp,shell.max_hp,shell.mp,shell.max_mp]))
	await wait_for(func():return shell.field_mouse.mode=="","stop on death")
	var pile := 0
	var weapon := 0
	for id in shell.field_mouse.drops:
		if shell.field_mouse.drops[id].coin>0:
			pile = id
		if shell.field_mouse.drops[id].tpl==1003001:
			weapon = id
	check(weapon!=0 and pile!=0,"staff and AQUA")
	if pile:
		var expected: int = shell.coins+shell.field_mouse.drops[pile].coin
		click(shell.field_mouse.plates(c)[pile].get_center())
		await wait_for(func():return shell.coins==expected and not shell.field_mouse.drops.has(pile),"coin pile collected")
	if weapon:
		click(shell.field_mouse.plates(c)[weapon].get_center())
		await wait_for(func():return shell.cells.any(func(h):return h.box==1 and h.tpl==1003001),"loot")
		shell._push_panel("背包")
		for h in shell.cells:
			if h.box==1 and h.tpl==1003001:
				shell._select_slot(h)
		shell._equip_back()
		await wait_for(func():return shell.field_mouse.bonus==3,"equip")
		shell._pop_panel()
	shell._push_panel("角色")
	await wait_for(func():return shell.free_points>0,"level points")
	var before: int = shell.free_points
	shell._draft_axis(3)
	shell._confirm_draft()
	await wait_for(func():return shell.free_points==before-1,"allocate")
	shell._pop_panel()
	var previous: int = shell.live_cid
	shell.tcp.disconnect_from_host()
	await wait_for(func():return shell.live_cid==0,"lost field connection")
	await wait_for(func():return shell.live_cid==previous and shell.field_mouse.bonus==3 and shell.live_level>=2,"recover field progress")
	shell._server_move(Vector2i(3,32))
	await wait_for(func():return c.map_key=="royalia","walk through west exit")
	shell.field_mouse.visit(shell,4)
	await wait_for(func():return c.bell.opened and c.bell.near(c),"return to shop")
	await process_frame
	click(c.BellPage.EXTRA.get_center())
	await wait_for(func():return shell._page_open("商店"),"reopen merchant")
	var purse: int = shell.coins
	check(purse>=100,"earned coins")
	await process_frame
	var mana: Button=shell.trade_button.get_parent().get_meta("potion_tiles")[2100011]
	click(mana.get_global_rect().get_center())
	await wait_for(func():return shell.quote_id>0,"mana potion quote")
	check(shell.coins==purse,"no cost until confirmed")
	click(shell.trade_button.get_global_rect().get_center())
	await wait_for(func():return shell.coins==purse-100 and shell.cells.any(func(h):return h.tpl==2100011 and h.box==1),"purchase with hunt reward")
	await wait_for(func():return shell.trade_kind==0,"purchase complete")
	var potion: Dictionary={}
	for row in shell.cells:
		if row.tpl==2100011 and row.box==1 and row.bound==0:
			potion=row
	check(not potion.is_empty(),"unbound purchase")
	if potion.is_empty():
		return
	# The normal right-click captures the item version for a resale.
	if not shell._page_open("背包"):
		shell._push_panel("背包")
	await process_frame
	var bag=shell.satchel
	check(bag.trading() and bag.items[potion.slot].iid==potion.iid,"bought potion in merchant bag")
	click(bag.get_global_transform_with_canvas()*bag.rect_for(potion.slot).get_center(),true)
	await wait_for(func():return shell.quote_id>0,"resale quote")
	check(shell.trade_kind==2 and shell.trade_object==potion.iid and shell.quote_total==25 and shell.coins==purse-100,"resale requires confirmation")
	click(shell.trade_button.get_global_rect().get_center())
	await wait_for(func():return shell.coins==purse-75 and not shell.trade_kind,"resale settled")
	check(not shell.cells.any(func(row):return row.iid==potion.iid),"resale removed purchased potion")
	shell._pop_panel()
	shell._pop_panel()
	shell._on_leave()
	await wait_for(func():return shell.live_cid==0 and shell.roster.size()==2,"select another class")
	gate.secondary.pressed.emit()
	gate.cards[3].pressed.emit()
	shell.name_edit.text = "林歌"
	gate.submit()
	await wait_for(func():return shell.roster.size()==3,"elf created")
	shell.roster_list.select(2)
	gate.submit()
	await wait_for(func():return shell.live_job==3 and c.map_key=="sylvan" and shell.max_hp>0,"elf born in sylvan")
	await process_frame
	click(shell.map_chip.position+shell.map_chip.marker(Vector2(48,57),0))
	await wait_for(func():return c.map_key=="greenmarch" and c.mobs.size()>0,"minimap to forest")
	check(c.mobs.any(func(m):return m.name=="强兽人" and m.kind=="R"),"ranged orc in forest")
	if not fails:
		print("Mouse PASS")


func finish() -> void:
	shell.queue_free()
	await process_frame
	await create_timer(0.25).timeout
	print("Entrance PASS" if not fails else "Entrance FAIL")
	quit(1 if fails else 0)
