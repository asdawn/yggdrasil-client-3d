extends Node
var game
var s
var shots := ""
# A packaged self-test runs in an isolated temporary user directory.
var signature_path := "user://snapshot_check.txt" if "--package-check" in OS.get_cmdline_user_args() else "res://snapshot_check.txt"
var swings := 0
var casts := 0
var job := 1
var peer

func projection():
	for row in peer.shell.people_rows:
		if row.cid==s.live_cid:
			var model: String=peer.view.library.player_key(row.job,row.sex)
			return peer.actors.get(peer.peer_actor_id(row,model))
	return null

func remote_outfit() -> Array:
	var node = projection()
	return [] if not node else node.get_meta("outfit",[])

func peer_shield(tpl: int) -> bool:
	var remote=projection()
	if not remote or remote.get_meta("offhand",-1)!=tpl:
		return false
	var model=remote.get_child(0)
	return model.off_hand!=null and model.off_hand.visible==(tpl>0) and model.motion.supporting==(tpl>0)

# Both test clients share one viewport. Capture only one camera and HUD.
func show_perspective(client) -> void:
	for side in [game,peer]:
		side.view.visible=side==client
		side.view.hud.get_parent().visible=side==client
		side.effects.visible=side==client
	client.view.camera.current=true

func duo() -> void:
	peer = load("res://online.tscn").instantiate()
	peer.set_meta("peer_test",true)
	get_tree().root.add_child(peer)
	peer.set_process_unhandled_input(false)
	var other = peer.shell
	var gate = other.entrance
	gate.secondary.pressed.emit()
	other.login_edit.text = "ally3d"
	other.pass_edit.text = "temporary"
	gate.confirm.text = other.pass_edit.text
	gate.submit()
	await wait_for(func():return other.roster_received,"第二个客户端注册")
	gate.secondary.pressed.emit()
	gate.cards[1].pressed.emit()
	other.name_edit.text = "同伴"
	gate.submit()
	await wait_for(func():return other.roster.size()==1,"创建同伴")
	other.roster_list.select(0)
	gate.submit()
	await wait_for(func():return peer.active and s.formation.candidates.has(other.live_cid) and remote_outfit().size()==6,"双端互见")
	var peer_name: Label3D = projection().get_node("Tag")
	assert(peer_name.visible and not peer_name.text.is_empty())
	game.view.camera.current = true
	game.journey.menu("队伍")
	game.journey.options["创建队伍"].pressed.emit()
	await wait_for(func():return game.journey.options.has("邀请  同伴"),"建队")
	game.journey.options["邀请  同伴"].pressed.emit()
	await wait_for(func():return other.invite_party!=0,"收到邀请")
	peer.journey.menu("队伍")
	var timed: bool=other.formation.invite_until>0
	var first_offer: int=other.formation.invite_revision
	if timed:
		assert(other.formation.invite_seconds() in range(1,31))
		assert("秒" in peer.journey.options["接受邀请"].text)
		var before: int=other.seq
		peer.journey.answer_invite(3,s.party_id,first_offer-1)
		assert(peer.journey.mode=="队伍" and other.invite_party==s.party_id and other.seq==before)
	peer.journey.options["接受邀请"].pressed.emit()
	await wait_for(func():return other.party_id!=0 and s.party_id==other.party_id and s.formation.members.size()==2,"组队成功")
	await wait_for(func():return s.formation.vitals.get(other.live_cid,{}).get("max_hp",0)==other.max_hp and other.formation.vitals.get(s.live_cid,{}).get("job",0)==s.live_job,"队员生命与职业")
	game.journey.close()
	await wait_for(func():return game.journey.hud.roster.visible and game.journey.hud.party_rows.has(other.live_cid),"队友卡出现")
	var supports_shield: bool=projection().has_meta("offhand") and job==1
	var paired_shield:=0
	if supports_shield:
		var shield: Dictionary=s.cells.filter(func(item):return item.box==2 and item.slot==2)[0]
		if s.offhand_enabled:
			paired_shield=shield.iid
		var weapon: int=remote_outfit()[0]
		assert(peer_shield(shield.tpl))
		s._unequip_gear(2)
		await wait_for(func():return peer_shield(0) and s.cells.any(func(item):return item.box==1 and item.iid==shield.iid),"队友看到卸盾与松手")
		assert(remote_outfit()[0]==weapon and projection().get_child(0).main_hand.visible)
		var bag: Dictionary=s.cells.filter(func(item):return item.box==1 and item.iid==shield.iid)[0]
		s._move_item(2,1,bag.slot,2,2)
		await wait_for(func():return peer_shield(shield.tpl) and s.cells.any(func(item):return item.box==2 and item.slot==2 and item.iid==shield.iid),"队友看到重新持盾")
		print("PEER SHIELD PASS explicit zero / weapon unchanged / restored")
	s._unequip_main()
	await wait_for(func():return remote_outfit().size()==6 and remote_outfit()[0]==0,"远端卸武器")
	if supports_shield:
		assert(peer_shield(0 if paired_shield else 1011001))
		if paired_shield:
			await wait_for(func():return stored(paired_shield,1),"卸剑时盾同步回包")
	s._equip_back()
	await wait_for(func():return remote_outfit().size()==6 and remote_outfit()[0]>0,"远端装备武器")
	if paired_shield:
		assert(peer_shield(0))
		await restore_offhand(paired_shield)
		await wait_for(func():return peer_shield(1011001),"队友看到重新配盾")
	await wait_for(func():return projection() and projection().get_meta("hand_light",[]).slice(0,3)==[remote_outfit()[0],1,0],"远端还原主手品质及强化")
	peer.exit_gate()
	await wait_for(func():return s.formation.vitals.get(other.live_cid,{}).get("area","")==outside and game.map_name!=outside,"异图队友")
	game.exit_gate()
	await wait_for(func():return game.map_name==outside and peer.map_name==outside and projection()!=null,"双人跨图")
	assert(projection().has_node("Tag") and projection().get_node("Tag").visible)
	game.go(Vector2i(21,32))
	peer.go(Vector2i(17,32))
	await wait_for(func():return s.map_view.here.x==21 and other.map_view.here.x==17 and not s.map_view.mobs.is_empty(),"组队狩猎")
	var m = nearest()
	s.field_mouse.start(s,"attack",m.eid,Vector2i(m.x,m.y))
	await wait_for(func():return armour()!=0,"队长击杀")
	await wait_for(func():return other.formation.vitals.get(s.live_cid,{}).get("max_hp",0)==s.max_hp,"升级后队友血量上限")
	var id = armour()
	var drop = s.field_mouse.drops[id]
	assert(not other.field_mouse.drops.has(id))
	if drop.get("priority",0)==1:
		await wait_for(func():return game.journey.loot.icons.get(id,{}).get("priority")==1,"本人优先标记")
		# Exercise the full protection window on the screenshot run. Stay
		# within ground range but outside the pack while the two clocks turn.
		if not shots.is_empty():
			game.go(Vector2i(16,30))
			await wait_for(func():return s.map_view.here==Vector2i(16,30),"队长退至猎场外沿")
			show_perspective(game)
			await shot("owner")
			await wait_for(func():return other.field_mouse.drops.get(id,{}).get("priority")==2,"原队友获得拾取权")
			assert(s.field_mouse.drops[id].priority==1)
			var ally: Dictionary=other.field_mouse.drops[id]
			show_perspective(peer)
			await wait_for(func():return peer.journey.loot.icons.get(id,{}).get("priority")==2,"队友看见同队标记")
			await shot("teammate")
			show_perspective(game)
			await wait_for(func():return other.field_mouse.drops.get(id,{}).get("priority")==3 and game.journey.loot.icons.get(id,{}).get("priority")==3,"两端同步公开")
			for key in ["rev","born","slot"]:
				assert(s.field_mouse.drops[id][key]==drop[key] and other.field_mouse.drops[id][key]==ally[key])
			for coin in s.field_mouse.drops:
				if s.field_mouse.drops[coin].coin:
					assert(not other.field_mouse.drops.has(coin))
			await shot("public")
			peer.view.show()
			peer.view.hud.get_parent().show()
			peer.effects.show()
			print("DROP RIGHTS LIVE PASS owner / teammate / public / stable slots")
	s.field_mouse.start(s,"pick",id,drop.at)
	await wait_for(func():return s.cells.any(func(cell):return cell.box==1 and cell.tpl==drop.tpl),"拾取归属")
	var panel = game.view.wardrobe
	panel.open_or_close()
	for i in panel.candidates.size():
		if panel.candidates[i][1]==4:
			panel.select_candidate(i)
			break
	panel.put_on()
	await wait_for(func():return panel.equipped.get(4)==drop.tpl,"本地显示胸甲")
	await wait_for(func():return remote_outfit().size()==6 and remote_outfit()[2]==drop.tpl and projection().get_child(0).styles[4]==1,"远端显示胸甲")
	panel.close()
	# First eligible field kill grants a life gem. Verify the actual inventory
	# confirmation, the owner's snapshot and the independent peer's outfit.
	await wait_for(func():return s.field_mouse.drops.values().any(func(d):return d.tpl==2000001),"首杀掉落辉石")
	for gem_id in s.field_mouse.drops:
		var jewel = s.field_mouse.drops[gem_id]
		if jewel.tpl==2000001:
			s.field_mouse.start(s,"pick",gem_id,jewel.at)
			break
	await wait_for(func():return not s.collecting_people and stock(2000001)>0,"拾取辉石")
	# A damage tick can invalidate the equipped chest's revision while the
	# confirmation is open. Finish both snapshots at the safe camp first.
	game.go(Vector2i(10,32))
	peer.go(Vector2i(11,32))
	await wait_for(func():return s.map_view.here==Vector2i(10,32) and other.map_view.here==Vector2i(11,32) and not s.collecting_people,"双人回营强化")
	game.journey.menu("背包")
	await wait_for(func():return is_instance_valid(s.satchel) and s.satchel.equipped.has(4),"胸甲强化预览")
	var chest: Dictionary = s.satchel.equipped[4]
	var gem: Dictionary = s.cells.filter(func(cell):return cell.tpl==2000001 and cell.box==1)[0]
	var expected: int = chest.get("plus",0)+1
	s.satchel.gems.open(gem,chest)
	await get_tree().process_frame
	await wait_for(func():return s.satchel.current(gem) and s.satchel.current(chest),"确认完整的装备快照")
	s.satchel.gems.get_ok_button().pressed.emit()
	await wait_for(func():return s.cells.any(func(cell):return cell.iid==chest.iid and cell.get("plus",0)==expected),"本地胸甲强化回执")
	await wait_for(func():return projection() and projection().get_meta("armour_light",[])[1][1]==expected,"队友收到胸甲强化光效")
	game.journey.close()
	# Disconnect the leader on the existing test connection. The other
	# player keeps a reserved seat for them until automatic re-entry.
	var captain: int=s.live_cid
	var team_id: int=s.party_id
	s.tcp.disconnect_from_host()
	await wait_for(func():return s.live_cid==0,"队长断线")
	await wait_for(func():return other.formation.away.has(captain) and other.formation.leader==other.live_cid,"队长暂离，队友代理")
	assert(other.formation.members.size()==1 and other.formation.seats()==2)
	peer.journey.menu("队伍")
	assert("离线保留" in other.party_lbl.text and "2/5" in other.party_lbl.text)
	peer.journey.close()
	await wait_for(func():return s.live_cid==captain and s.party_id==team_id and s.formation.leader==captain and other.formation.leader==captain and other.formation.away.is_empty(),"重连恢复原队长和保留席位")
	assert(other.formation.seats()==2 and other.formation.members.size()==2)
	peer.journey.menu("队伍")
	peer.journey.options["离开队伍"].pressed.emit()
	await wait_for(func():return other.party_id==0,"离队")
	peer.journey.close()
	if timed:
		await wait_for(func():return s.formation.candidates.has(other.live_cid),"可再次邀请同伴")
		game.journey.menu("队伍")
		game.journey.options["邀请  同伴"].pressed.emit()
		await wait_for(func():return other.invite_party==s.party_id and other.formation.invite_revision>first_offer,"再次邀请有新编号")
		peer.journey.menu("队伍")
		await wait_for(func():return peer.journey.options.has("拒绝邀请"),"重新打开组队面板")
		peer.journey.options["拒绝邀请"].pressed.emit()
		await wait_for(func():return not other.invite_party and not other.party_id,"拒绝邀请")
		game.journey.menu("队伍")
		game.journey.options["邀请  同伴"].pressed.emit()
		await wait_for(func():return "再次邀请" in s.field_mouse.tip,"显示静默剩余时间")
		assert(not other.invite_party)
		print("TIMED INVITE PASS valid clock / stale click / decline / cooldown")
	print("3D DUO PASS")
	get_tree().quit()

var town := ""
var outside := ""

func click_at(at: Vector2i,right := false) -> void:
	var pos: Vector3 = game.view.grid.terrain.world(Vector2(at)+Vector2(.5,.5)) if game.map_name=="royalia" else game.field_ground.world(Vector2(at)+Vector2(.5,.5))
	click_point(game.view.camera.unproject_position(pos+Vector3.UP),right)

func point_at(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	get_viewport().push_input(motion,true)

func click_point(point: Vector2,right := false) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		get_viewport().push_input(event,true)

func scroll(at: Vector2,closer: bool) -> void:
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP if closer else MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.position = at
	get_viewport().push_input(wheel,true)
	wheel.pressed = false
	get_viewport().push_input(wheel,true)

# Simulate the two last town inputs arriving after the gate transition.
# The same login scene is still valid, but the old field coordinates are not.
func check_gate_inputs(town_origin: int) -> void:
	var field_origin: int=s.move_origin
	if town_origin==0 and field_origin==0:
		print("GATE LEGACY no move origin")
		return
	assert(town_origin>0 and field_origin>0 and town_origin!=field_origin)
	var next:=Vector2i(11,32)
	var seq: int=s.action_seq
	game.go(next)
	s.move_origin=town_origin
	s._server_move(Vector2i(48,57))
	s._server_move(Vector2i(48,57),false,false,true,true)
	s.move_origin=field_origin
	assert(s.action_seq==seq+3)
	await wait_for(func():return s.map_view.here==next,"旧图移动与停止均不覆盖新路线")
	await get_tree().create_timer(.4).timeout
	assert(s.map_view.here==next and s.move_origin==field_origin)
	print("GATE INPUT PASS ",town_origin," -> ",field_origin," at ",s.map_view.here)

func check_walk() -> void:
	var v = game.view
	var terrain = v.grid.terrain if game.map_name=="royalia" else game.field_ground
	var start: Vector2i = s.map_view.here
	var distance: float = v.camera_distance
	var centre := Vector2(640,360)
	scroll(Vector2(640,670),true)
	assert(v.camera_distance==distance)
	scroll(centre,true)
	assert(v.camera_distance<distance)
	await get_tree().process_frame
	# Send real viewport clicks, wait for the server and the visible model.
	for delta in [Vector2i(-1,1),Vector2i(1,-1),Vector2i(-1,-1),Vector2i(1,1),
			Vector2i(-1,0),Vector2i(1,0),Vector2i(0,-1),Vector2i(0,1),Vector2i(-3,-1),Vector2i(3,1)]:
		var dest: Vector2i = s.map_view.here+delta
		var to: Vector3 = terrain.world(Vector2(dest)+Vector2(.5,.5))
		var forward := Vector3(delta.x,0,-delta.y).normalized()
		var where: Vector2 = v.camera.unproject_position(to)
		click_point(where)
		await wait_for(func():return s.map_view.here==dest and v.player.position.distance_to(to)<.01,"点击移动 "+str(delta))
		assert(v.player.basis.z.dot(forward)>.998,"人物朝向 "+str(delta))
		if delta==Vector2i(-3,-1):
			await shot("perspective")
	scroll(centre,false)
	assert(v.camera_distance==distance and s.map_view.here==start)

func escape() -> void:
	press_key(KEY_ESCAPE)

func press_key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		get_viewport().push_input(event,true)

func relog() -> void:
	s._on_leave()
	await wait_for(func():return not s.live_cid and not game.active and s.roster.size()==1,"返回名册")
	s.roster_list.select(0)
	s.entrance.submit()
	await wait_for(func():return s.live_cid>0 and s.max_hp>0 and game.active and not s.collecting_people,"读取存档")

func armour():
	for id in s.field_mouse.drops:
		if s.Satchel.template(s.field_mouse.drops[id].tpl).get("slot",0)==4:
			return id
	return 0

func wait_for(condition: Callable, title: String) -> void:
	var until := Time.get_ticks_msec()+22000
	while not condition.call():
		if Time.get_ticks_msec()>until:
			push_error("%s 超时 %s %s %s"%[title,s.map_view.here,s.map_view.map_key,s.log_box.get_parsed_text()])
			get_tree().quit(1)
			await get_tree().process_frame
			return
		await get_tree().process_frame
	print("OK ",title," ",s.map_view.here," layer ",s.floor_id)

func shot(name: String) -> void:
	if shots.is_empty():
		return
	await get_tree().process_frame
	if game.active:
		await wait_for(func():return game.view.player.position.distance_to(game.target)<.02,"镜头到位 "+name)
	await RenderingServer.frame_post_draw
	assert(get_viewport().get_texture().get_image().save_png(shots.path_join(name+".png"))==OK)

# Exercise the real item catalogue and preview against a separate inventory.
# No fabricated items or commands reach the temporary server.
class InventoryFixture:
	var Satchel
	var live_level := 1
	var live_job := 1
	var live_legend := 0
	var live_sex := 1
	var cells := []
	var sent := []

	func _move_item(verb,src,at,dst,slot) -> void:
		sent = [verb,src,at,dst,slot]

	func _unequip_gear(slot: int) -> void:
		_move_item(3,2,slot,1,-1)

func check_equipment(panel,avatar) -> bool:
	var fake := InventoryFixture.new()
	fake.Satchel = s.Satchel
	fake.cells.append({"box":2,"slot":1,"tpl":1001001,"iid":1})
	fake.cells.append({"box":1,"slot":23,"tpl":1041002,"iid":2})
	fake.cells.append({"box":1,"slot":24,"tpl":2100001,"iid":3})
	panel.shell = fake
	for slot in range(3,8):
		var item := {"box":1,"slot":14,"tpl":1030001+1000*(slot-2),"iid":slot+1}
		fake.cells.append(item)
		panel.sync_inventory()
		if panel.candidates.size()!=1:
			return false
		panel.put_on()
		if fake.sent!=[2,1,14,2,slot] or avatar.styles.get(slot,0)!=0:
			return false
		item.box = 2
		item.slot = slot
		panel.sync_inventory()
		if avatar.styles[slot]!=2 or panel.wear[slot].disabled:
			return false
		panel.wear[slot].pressed.emit()
		if fake.sent!=[3,2,slot,1,-1]:
			return false
		fake.cells.pop_back()
		panel.sync_inventory()
		if avatar.styles.get(slot,0)!=0:
			return false
	panel.shell = s
	panel.sync_inventory()
	print("OK inventory | 5 slots, server snapshots, level and item filters")
	return true

# The server cell may lead the rendered body while mobs chase. Aim at
# the same actor as the skill when possible, just like a player would.
func attack_visible(preferred: int) -> bool:
	var until := Time.get_ticks_msec()+3000
	while Time.get_ticks_msec()<until:
		if not s.map_view.mobs.is_empty():
			var eid: int=nearest().eid
			for mob in s.map_view.mobs:
				if mob.eid==preferred:
					eid=preferred
					break
			var actor: Node3D=game.actors.get("m"+str(eid))
			if is_instance_valid(actor):
				for height in [1.,.65,1.3,.4]:
					var at: Vector2=game.view.camera.unproject_position(actor.position+Vector3.UP*height)
					if game.enemy_at(at).get("eid")==eid:
						point_at(at)
						click_point(at)
						print("OK 普攻点击模型 ",eid," / ",at," / ",s.field_mouse.mode)
						return true
		await get_tree().process_frame
	push_error("普攻未找到可点击模型 "+str(preferred)+" / "+str(s.map_view.here))
	return false

func nearest():
	var m = s.map_view.mobs[0]
	for mob in s.map_view.mobs:
		if s._cheb(Vector2i(mob.x,mob.y),s.map_view.here)<s._cheb(Vector2i(m.x,m.y),s.map_view.here):
			m = mob
	return m

# A nearby patrol can be below the screen even at the default zoom.
# Pick a visible starter by geometry only. The separate hit test below must
# still identify that exact model, including when another enemy is nearby.
func first_hunt_target(starter: String) -> Dictionary:
	var ui=game.journey
	var best: Dictionary={}
	var distance:=INF
	for mob in s.map_view.mobs:
		if mob.name!=starter or mob.hp<=0 or mob.level!=1 or mob.elite:
			continue
		var actor: Node3D=game.actors.get("m"+str(mob.eid))
		if not is_instance_valid(actor):
			continue
		var aim:=actor.position+Vector3.UP
		if game.view.camera.is_position_behind(aim):
			continue
		var at: Vector2=game.view.camera.unproject_position(aim)
		if not ui.hud.get_rect().has_point(at) or ui.hud.captures(at):
			continue
		if ui.chart.visible and ui.chart.get_rect().has_point(at):
			continue
		var d: int=s._cheb(Vector2i(mob.x,mob.y),s.map_view.here)
		if d<distance:
			distance=d
			best=mob
	return best

func record(id: int) -> void:
	if id==0:
		swings += 1
	else:
		casts += 1
		if id==301:
			assert(not game.cast_path.is_empty() and is_equal_approx(game.cast_path.half_width,.5))
			print("PIERCING SHOT ",game.cast_path)

func click_button(title: String) -> void:
	await get_tree().process_frame
	var top: Control = s.focus_stack.back()
	for node in top.find_children("*","Button",true,false):
		if node.text==title and node.is_visible_in_tree() and not node.disabled:
			click_point(node.get_global_rect().get_center())
			return
	push_error("找不到可点击按钮 "+title)
	get_tree().quit(1)

func check_town_merchants(ui) -> void:
	for shop in [["武器店",5,1001001,240,"weapon-shop"],["装备店",5,1107001,140,"armour-shop"],["道具店",4,2100030,80,"goods-shop"]]:
		ui.visit(shop[1])
		await wait_for(func():return ui.mode=="talk" and ui.options.has(shop[0]),shop[0])
		ui.options[shop[0]].pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
		var sheet: Control=s.trade_button.get_parent()
		var tiles:=sheet.find_children("*","Button",true,false).filter(func(b):return b.get_meta("stock_id",0)==shop[2])
		if tiles.size()!=1:
			push_error("货架缺少唯一模板 "+str(shop[2]))
			get_tree().quit(1)
			return
		var tile: Button=tiles[0]
		click_point(tile.get_global_rect().get_center())
		await wait_for(func():return s.trade_kind==1 and s.trade_object==shop[2] and s.quote_id>0,shop[0]+"询价")
		assert(s.quote_total==shop[3])
		await shot(shop[4])
		if shop[2]==2100030:
			var money:int=s.coins
			await click_button(s.trade_button.text)
			await wait_for(func():return stock(2100030)==1 and s.coins==money-80 and not s.collecting_people,"购买回城卷轴")
		ui.close()
		await get_tree().process_frame
	ui.menu("世界地图")
	await get_tree().process_frame
	assert(ui.atlas.visible and ui.modal())
	assert(ui.atlas.player_level==s.live_level and ui.atlas.current==s.map_view.map_key)
	assert(ui.atlas.recommended(6,30) and not ui.atlas.recommended(9,30))
	await shot("atlas")
	ui.close()
	var purse:int=s.coins
	game.coach.visit(ui)
	await wait_for(func():return ui.mode=="马车" and ui.options.size()==12,"三城驿站和野外地图")
	await shot("coach")
	var dest:String=ui.options.keys().filter(func(name_):return name_.begins_with(s.map_view.TITLE[outside]))[0]
	ui.options[dest].pressed.emit()
	await get_tree().process_frame
	var first_stop:String=game.coach.TRAINING.filter(func(stop):return stop[0]==3 and stop[1]==0)[0][3]
	ui.options[first_stop+"  ·  40 AQUA"].pressed.emit()
	await wait_for(func():return game.map_name==outside and not ui.hud.blocked and not s.collecting_people,"马车携卷轴出城")
	assert(s.coins==purse-40 and s.map_view.safe_at(s.map_view.here))
	await get_tree().create_timer(.45).timeout
	ui.hud.belt.chosen[2]=2100030
	press_key(KEY_3)

	await wait_for(func():return ui.mode=="回城卷轴" and ui.options.has(s.map_view.TITLE[town]),"快捷栏选择主城")
	assert(stock(2100030)==1 and ui.options.size()==4)
	await shot("town-scroll")
	escape()
	await wait_for(func():return not ui.modal() and stock(2100030)==1,"取消传送保留卷轴")
	press_key(KEY_V)
	await wait_for(func():return s._page_open("背包") and s.satchel.items.values().any(func(row):return row.tpl==2100030),"行囊卷轴")
	var scroll_item:Dictionary=s.satchel.items.values().filter(func(row):return row.tpl==2100030).front()
	click_control(s.satchel,s.satchel.rect_for(scroll_item.slot).get_center(),true)
	await wait_for(func():return ui.mode=="回城卷轴","行囊使用也能选择")
	await get_tree().process_frame
	click_point(ui.options[s.map_view.TITLE[town]].get_global_rect().get_center())
	await wait_for(func():return game.map_name==town and stock(2100030)==0 and not s.collecting_people,"快捷栏回城")
	assert(s.map_view.here==Vector2i(48,28))

func check_shopping(ui) -> void:
	ui.menu("角色")
	await wait_for(func():return s.free_points>0,"获得升级点")
	var before: int = s.free_points
	await click_button("+")
	await get_tree().process_frame
	assert(s.stat_draft[0]==1 and s.free_points==before and "→" in s.stat_labels[0].text)
	assert("→" in s.stat_combat.text and "100%" in s.stat_combat.text and s.combat_crit>=1000)
	await shot("growth")
	await click_button("−")
	await get_tree().process_frame
	assert(s.stat_draft[0]==0)
	await click_button("+")
	await click_button("撤销分配")
	await get_tree().process_frame
	assert(s.stat_draft==[0,0,0,0] and s.free_points==before)
	await click_button("+")
	await click_button("确认")
	await wait_for(func():return s.free_points==before-1,"分配属性")
	ui.close()
	ui.visit(5)
	await wait_for(func():return ui.mode=="talk" and ui.options.has("修理"),"拜访铁匠")
	if job==1:
		var bell = s.map_view.bell
		var stamp := [bell.bronze,bell.rev,bell.socket]
		ui.options["嵌件工坊"].pressed.emit()
		await wait_for(func():return ui.mode=="工坊" and ui.options.has("锻造并装备   2 铜片"),"工坊就绪")
		assert(ui.options["锻造并装备   2 铜片"].disabled)
		ui.options["炉心      4 铜片"].pressed.emit()
		await wait_for(func():return ui.options.has("锻造并装备   4 铜片"),"切换配方")
		await shot("workshop")
		ui.close()
		assert([bell.bronze,bell.rev,bell.socket]==stamp)
		ui.visit(5)
		await wait_for(func():return ui.options.has("修理"),"重开铁匠")
	ui.options["修理"].pressed.emit()
	var weapon: Dictionary = s.cells.filter(func(row):return row.box==2 and row.slot==1)[0]
	assert(weapon.max_dur>weapon.dur)
	var current: int = s.coins
	var repair: String="已穿   %s   %d / %d"%[s.Satchel.template(weapon.tpl).name,weapon.dur,weapon.max_dur]
	await get_tree().process_frame
	var body: ScrollContainer=s.focus_stack.back().get_meta("body")
	var tile: Button=body.find_children("*","Button",true,false).filter(func(b):return b.text==repair)[0]
	assert(body.get_global_rect().encloses(tile.get_global_rect()),"损耗主手应在修理首页完整可见")
	await click_button(repair)
	await wait_for(func():return s.quote_id>0 and s.trade_kind==3,"损耗主手报价")
	assert(s.quote_total==0 and "耐久" in s.trade_label.text)
	await shot("repair")
	await click_button(s.trade_button.text)
	await wait_for(func():return not s.trade_kind and s.cells.any(func(row):return row.iid==weapon.iid and row.dur==row.max_dur),"修复并保留原物")
	assert(s.coins==current)
	ui.close()
	ui.visit(4)
	await wait_for(func():return ui.mode=="talk" and ui.options.has("道具店"),"回城拜访药商")
	ui.options["道具店"].pressed.emit()
	var money: int = s.coins
	var count_before := stock(2100001)
	await get_tree().process_frame
	click_point(s.trade_button.get_parent().get_meta("potion_tiles")[2100001].get_global_rect().get_center())
	await wait_for(func():return s.quote_id>0 and not s.trade_button.disabled,"取得药品报价")
	assert(s.quote_total==100 and s.coins==money)
	assert("100 AQUA" in s.trade_button.text and "100 AQUA" in s.trade_label.text)
	await click_button("+1")
	await wait_for(func():return s.quote_id>0 and s.quote_total==200,"数量变化重新询价")
	assert(s.trade_qty==2 and s.coins==money)
	await click_button("-1")
	await wait_for(func():return s.quote_id>0 and s.quote_total==100,"恢复单件报价")
	await shot("shop")
	await click_button(s.trade_button.text)
	await wait_for(func():return s.coins==money-100 and not s.trade_kind,"按报价成交一次")
	assert(s.trade_button.get_parent().get_meta("potion_tiles")[2100001].get_meta("count")==count_before+1)
	await get_tree().process_frame
	ui.close()

func click_control(grid: Control,point: Vector2,right := false) -> void:
	click_point(grid.get_global_transform_with_canvas()*point,right)

func stored(iid: int,box: int) -> bool:
	return not s.collecting_people and s.cells.any(func(row):return row.box==box and row.iid==iid)

func check_vault(ui) -> void:
	ui.menu("背包")
	await get_tree().process_frame
	var bag = s.satchel
	click_control(bag,bag.tab_rect(1,bag.tabs().size()).get_center())
	await wait_for(func():return bag.page==2 and bag.items.has(4),"图形装备栏")
	await shot("equipment")
	var chest: int = bag.items[4].iid
	click_control(bag,bag.rect_for(4).get_center(),true)
	await wait_for(func():return stored(chest,1),"右击卸甲")
	click_control(bag,bag.tab_rect(0,bag.tabs().size()).get_center())
	await get_tree().process_frame
	var piece: Dictionary = s.cells.filter(func(row):return row.iid==chest)[0]
	click_control(bag,bag.rect_for(piece.slot).get_center(),true)
	await wait_for(func():return stored(chest,2),"右击穿甲")
	var potion: Dictionary = s.cells.filter(func(row):return row.box==1 and row.tpl==2100001)[0]
	await shot("inventory")
	click_control(bag,bag.tab_rect(2,bag.tabs().size()).get_center())
	await wait_for(func():return is_instance_valid(s.vault) and s._at_vault(),"走近仓库")
	await get_tree().process_frame
	bag = s.satchel
	click_control(bag,bag.rect_for(potion.slot).get_center(),true)
	assert(stored(potion.iid,1))
	click_point(bag.action.get_global_rect().get_center())
	await wait_for(func():return stored(potion.iid,11),"个人仓库存入")
	await shot("vault")
	await relog()
	if job==3:
		await get_tree().process_frame
		click_control(ui.chart,Vector2(30,18))
		await wait_for(func():return ui.chart.expanded and ui.chart.pins.any(func(pin):return pin.action==-2 and pin.has("label")),"查看仓库地图标注")
		for pin in ui.chart.pins:
			if pin.action==-2:
				click_control(ui.chart,pin.label.get_center())
				break
	else:
		ui.menu("目的地")
		ui.options["仓库   个人与共享"].pressed.emit()
	await wait_for(func():return is_instance_valid(s.vault) and s.vault.items.size()==1,"重登查仓")
	await get_tree().process_frame
	var vault = s.vault
	click_point(vault.action.get_global_rect().get_center())
	await wait_for(func():return stored(potion.iid,1),"取回原物")
	click_control(vault,vault.tab_rect(1,2).get_center())
	assert(vault.page==12)
	assert("同一账号" in vault._get_tooltip(vault.tab_rect(1,2).get_center()))
	assert(vault.grid and vault.grid.rows_count==6 and not vault.can_sort())
	for page in [vault.PERSONAL,vault.SHARED,vault.BAG]:
		var width:=ThemeDB.fallback_font.get_string_size(vault.CAPTIONS[page],HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
		assert(width+17+8<=vault.ORDER_BUTTON.position.x)
	click_point(s.satchel.action.get_global_rect().get_center())
	await wait_for(func():return stored(potion.iid,12),"同账号共享页存入")
	await shot("shared")
	click_point(vault.action.get_global_rect().get_center())
	await wait_for(func():return stored(potion.iid,1),"共享页取回")
	ui.close()
	ui.visit(4)
	await wait_for(func():return ui.mode=="talk" and ui.options.has("道具店"),"卖掉取回的药水")
	ui.options["道具店"].pressed.emit()
	await get_tree().process_frame
	var money:int=s.coins
	var count_before:=stock(2100001)
	var stock_tile:Button=s.trade_button.get_parent().get_meta("potion_tiles")[2100001]
	var goods:Dictionary=s.satchel.items.values().filter(func(item):return item.tpl==2100001 and not item.bound)[0]
	var shelf:Control=stock_tile.get_parent()
	await drag_inventory(s.satchel,s.satchel.rect_for(goods.slot).get_center(),shelf,Vector2(197,157))
	if goods.qty>1:
		await wait_for(func():return s.trade_kind==2 and s.quote_id>0,"整叠报价")
		while s.trade_qty>1:
			await click_button("-1")
			await wait_for(func():return s.quote_id>0,"按瓶出售")
		await click_button(s.trade_button.text)
	await wait_for(func():return s.coins==money+25 and not s.trade_kind and stock(2100001)==count_before-1,"货架拖售一次")
	ui.close()

# Sample the live update path, including metadata and equipment; invoking
# motion.pose directly would not catch a lost vault/brace in _process.
func check_crossing(body) -> void:
	body._process(0.)
	var rest: Array[Quaternion]=[]
	for i in body.skeleton.get_bone_count():
		rest.append(body.skeleton.get_bone_pose_rotation(i))
	var start: Transform3D=body.transform
	for jump in [true,false]:
		body.set_meta("stance",start)
		game.barriers.pose(.5 if jump else .25,body,jump)
		body._process(0.)
		var actual: Array[Quaternion]=[]
		for i in rest.size():
			actual.append(body.skeleton.get_bone_pose_rotation(i))
		# A planted knee may already be flexed in a guard stance. Check the
		# tuck at the knee and the brace at the hip, then compare every bone.
		var index: int=body.motion.socket.Knee_R if jump else body.motion.socket.Thigh_R
		assert(rest[index].angle_to(actual[index])>.1)
		body.motion.pose(body.skeleton,1. if jump else 0.,0. if jump else 1.)
		for i in actual.size():
			assert(actual[i].angle_to(body.skeleton.get_bone_pose_rotation(i))<.005)
		game.barriers.restore(body)
		body._process(0.)
		for i in rest.size():
			assert(rest[i].angle_to(body.skeleton.get_bone_pose_rotation(i))<.005)
		assert(body.transform.is_equal_approx(start))
	print("TRAVERSAL PASS live rig / vault / brace / restore")

func check_leap_pose(body) -> void:
	var f=s.field_mouse
	var jump=game.leap
	var p=game.view.player
	var before: Transform3D=p.transform
	var rest: Transform3D=body.transform
	var source: Vector2i=s.map_view.here
	var dest:=source+Vector2i.RIGHT
	var revision: int=s.move_origin
	var enabled: bool=f.leap_enabled
	var quiet: bool=game.Comfort.reduced
	var origin: PackedByteArray=s._u16(12,source.x*4+2)+s._u16(13,source.y*4+2)+s._u16(15,1500)
	var cast: PackedByteArray=origin+s._u16(18,dest.x*4+2)+s._u16(19,dest.y*4+2)+s._u32(2,401)
	f.leap_enabled=false
	assert(not jump.begin(game,cast,.3))
	f.leap_enabled=true
	assert(not jump.begin(game,origin,.3))
	assert(jump.begin(game,cast,.3))
	s.range_rejected.emit(402)
	assert(jump.mark)
	s.range_rejected.emit(401)
	assert(not jump.mark and body.transform.is_equal_approx(rest))
	p.transform=before
	f.expires=0
	var goal:=before.origin+Vector3.RIGHT
	for reduce in [true,false]:
		game.Comfort.reduced=reduce
		assert(jump.begin(game,cast,.3))
		assert(jump.advance(game,source,revision,before.origin,.26))
		assert(p.position==before.origin and (body.position.y>rest.origin.y)==(not reduce))
		# A walk to this cell is not proof of a leap.
		assert(not jump.advance(game,dest,revision,goal,.02))
		assert(not jump.mark and body.transform.is_equal_approx(rest))
		assert(jump.begin(game,cast,.3))
		assert(jump.advance(game,dest,revision+1,goal,.08))
		assert(p.position.x>before.origin.x and (p.position==goal)==reduce)
		assert(jump.advance(game,dest,revision+1,goal,.23))
		assert(not jump.body and not jump.mark and body.transform.is_equal_approx(rest))
		assert(p.position==goal and s.map_view.here==source and s.move_origin==revision)
		p.transform=before
	f.leap_enabled=enabled
	game.Comfort.reduced=quiet
	print("LEAP POSE PASS legacy / cancel / confirmed / reduced / restore")

func check_line_paths() -> void:
	var field = preload("res://map_view.gd").new()
	field.w=64
	field.h=64
	field.blocked.resize(field.w*field.h)
	var src: PackedByteArray=s._u8(11,2)+s._u16(12,98)+s._u16(13,130)
	var lock: PackedByteArray=s._u16(18,110)+s._u16(19,134)
	var origin:=Vector3(24.5,0,-32.5)
	for spec in [[301,6000,500],[305,7000,650],[503,4000,650],[9002,3800,650]]:
		var body: PackedByteArray=src+s._u32(5,spec[0])+s._u16(15,spec[1])+s._u16(16,spec[2])
		assert(game.line_path(body+s._u8(14,1),field).is_empty())
		body+=s._u8(14,2)
		var east: Vector3=origin+Vector3.RIGHT*spec[1]*.001
		assert(game.line_path(body,field).end.is_equal_approx(east))
		var path: Dictionary=game.line_path(body+lock,field)
		assert(path.origin.is_equal_approx(origin))
		assert(path.end.is_equal_approx(origin+Vector3(3,0,-1).normalized()*spec[1]*.001))
		assert(is_equal_approx(path.half_width,spec[2]*.001))
		var flight:=preload("res://assets/release.gd").new()
		add_child(flight)
		flight.setup(origin+Vector3.UP,path.end+Vector3.UP*.72,int(spec[0]/100),spec[0],path)
		flight._process(flight.travel+.1)
		assert(flight.wake and not flight.impact and not flight.bolt.visible)
		flight.free()
		field.blocked[32*field.w+27]=1
		var clipped: Dictionary=game.line_path(body+s._u16(18,106)+s._u16(19,130),field)
		assert(clipped.end.x>=26.5 and clipped.end.x<27.)
		field.blocked[32*field.w+27]=0
	field.free()
	print("LINE PASS 301/305/503/9002  precise / legacy / wall / no false impact")

func check_field_tools() -> void:
	check_line_paths()
	var panel := Panel.new()
	var bag = s.Satchel.new()
	panel.add_child(bag)
	bag.setup(s,false,panel)
	bag.items = {17:{"tpl":1001001,"grade":2},2:{"tpl":1001040,"grade":1}}
	for page in [bag.BAG,bag.OVERFLOW]:
		bag.page=page
		for order in 4:
			bag.sort_mode=order
			bag.arrange()
			for slot in 48:
				assert(bag.at(bag.rect_for(slot).get_center())==slot)
			if order and page==bag.OVERFLOW:
				assert(bag.order[0]==(2 if order==3 else 17))
			else:
				assert(bag.order.is_empty())
	assert(bag.profile(1021001,1)==Vector2(24,2.05))
	assert(bag.profile(1022001,3)==Vector2(17,5))
	assert(bag.profile(1023001,3)==Vector2(22,6.8))
	panel.free()
	var policy = preload("res://loot_policy.gd").new()
	policy.automatic=1
	var at: Vector2i=s.map_view.here
	var drops := {7:{"coin":1,"rev":1,"at":at+Vector2i(2,0)},5:{"coin":1,"rev":2,"at":at+Vector2i(3,0)},3:{"coin":0,"tpl":2100001,"rev":1,"at":at}}
	assert(policy.nearest(s,drops)==7)
	policy.attempted[7]=1
	assert(policy.nearest(s,drops)==-1)
	policy.automatic=2
	assert(policy.nearest(s,drops)==3)
	var logbook=preload("res://expedition.gd")
	for job_id in range(1,6):
		for body in [1,2]:
			var cards: Array=logbook.routes(job_id,body)
			assert(cards.size()==2 and cards[0].Rows.size()==200 and cards[1].Skills.size()==6)
	assert(s.map_view.Tactics.decode("12,910,108,400,400,32,180,B,true,精英,0,909,107,31,0".split(",")).aim==Vector2i(909,107))
	print("FIELD TOOLS PASS 3 containers / auto loot / weapon profiles / 10 career routes / outer warning")

func audit_regions() -> void:
	check_field_tools()
	# Exercise all public meshes and both path previews without mutating any
	# live character. Only the normal on-line path below contacts the server.
	var c = s.map_view
	var chart = game.journey.chart
	var total := 0
	var hunts: Dictionary={}
	assert(game.Region.MAPS.size()==c.ORDER.size())
	assert(c.SIZE.size()==c.ORDER.size()+1 and c.SIZE.maze==Vector2i(64,48))
	c.read_maze(s,s._str(33,"45,27,3;"))
	assert(c.portals.has(Vector2i(45,27)))
	var mask := "#".repeat(16)+("#"+".".repeat(14)+"#").repeat(10)+"#".repeat(16)
	for index in 10:
		var state := index%4
		var body: PackedByteArray = s._u8(34,index+1)+s._u8(35,10)+s._u8(36,index)+s._str(37,"迷宫")+s._str(38,mask)+s._u8(39,state)
		c.read_maze(s,body)
		c.open_at("maze",c.MAZE_START)
		game.transfer(c)
		chart.refresh()
		assert(c.walkable(6,6) and c.walkable(58,42) and not c.walkable(2,2))
		assert(c.portals.has(c.MAZE_GOAL)==(state in [1,2]))
		assert(game.field.get_child_count()>0 and game.exits.get_child_count()==c.portals.size())
	var temple: PackedByteArray = s._u8(34,1)+s._u8(35,1)+s._str(37,"锁潮神殿")+s._str(38,mask)+s._u8(41,1)+s._u8(42,1)
	c.read_maze(s,temple)
	c.open_at("maze",c.MAZE_GOAL)
	game.transfer(c)
	chart.refresh()
	assert(c.at_altar() and c.noa==1 and c.portals.size()==1)
	assert(game.field.has_node("NoaTitan"))
	var hydra = game.view.library.make("hydra")
	assert(hydra.necks.size()==9 and hydra.jaws.size()==9)
	hydra.free()
	assert(c.Tactics.decode("1,50,34,400,400,32,180,B,true,九头蛇,10,51,35,0,0".split(",")).move==10)
	c.read_maze(s,PackedByteArray())
	assert(not c.temple and c.noa==0)
	print("TEMPLE PASS captive / nine heads / venom / blessing")
	print("MAZE PASS 10 themes / portals")
	for key in game.Region.MAPS:
		c.open_at(key,c.BIRTH[key])
		game.transfer(c)
		assert(game.map_name==key)
		assert(key=="royalia" or game.field.get_child_count()>0)
		assert(key=="royalia" or not game.journey.Itinerary.route(c,"royalia").is_empty())
		assert(key=="grassland" or not game.journey.Itinerary.route(c,"grassland").is_empty())
		for i in c.chart.SLOTS[key].size():
			c.here = Vector2i(192*i+8,32)
			chart.resize_map(true)
			chart.refresh()
			assert(chart.entry.key.begins_with(key+".") and not c.chart.runs.is_empty())
			if key in ["grassland","greenmarch","shadowmoor"]:
				var training: Vector2i=game.journey.Itinerary.TRAINING_CELL
				assert(c.walkable(training.x,training.y))
			for pin in chart.pins:
				assert(pin.label.has_area() and chart.area.encloses(pin.label))
				assert(chart.near_pin(pin.label.get_center()).cell==pin.cell)
				for other in chart.pins:
					assert(not pin.label.has_point(other.point))
					assert(pin==other or not pin.label.intersects(other.label))
				if pin.action==chart.HUNT:
					var at: Vector2i=chart.Expedition.approach(pin.cell)
					assert(chart.near_pin(pin.point).action==chart.HUNT and at.distance_squared_to(pin.cell)==16)
					assert(c.walkable(at.x,at.y) and not c.portals.has(at))
					hunts[pin.title]=at
			if key not in c.chart.CITIES and key!="tower":
				assert(c.h==128 and c.w==192*c.chart.SLOTS[key].size())
				var far := Vector2i(i*192+167,95)
				assert(c.walkable(far.x,far.y) and chart.area.has_point(chart.marker(far)))
				assert(Vector2i((chart.marker(far)-chart.ORIGIN)/chart.pixels)==Vector2i(167,32))
			assert(chart.relief and chart.relief.get_size()==Vector2(384,256))
			assert(chart.entry.mobs.is_empty()==(key in c.chart.CITIES or key=="tower"))
			total += 1
	for number in range(1,11):
		c.tower_floor = number
		c.open_at("tower",Vector2i(24,5))
		game.transfer(c)
		chart.refresh()
		assert(c.walkable(24,5) and c.walkable(24,39) and not c.walkable(2,2))
		for point in c.tower_data().points:
			assert(c.walkable(int(point[0]),int(point[1])))
	c.open_at("royalia",c.BIRTH["royalia"])
	game.transfer(c)
	chart.resize_map(false)
	assert(total==27 and hunts.size()==6 and hunts.get("哨所 · 破门兽")==Vector2i(68,32))
	print("HUNT ROUTES PASS ",hunts)
	print("REGION PASS ",game.Region.MAPS.size()," maps / ",total," public zones / 10 Delphi packs")

func find_coin_pile() -> int:
	# A monster may drop an item instead of money. Do not require the
	# starter armour and an AQUA pile from the same kill.
	for attempt in range(13):
		await get_tree().create_timer(0.4).timeout
		for id in s.field_mouse.drops:
			if s.field_mouse.drops[id].coin>0:
				return id
		if attempt==12:
			break
		await wait_for(func():return not s.map_view.mobs.is_empty(),"等待刷新")
		var m=nearest()
		var count:int=s.field_mouse.beasts
		s.field_mouse.start(s,"attack",m.eid,Vector2i(m.x,m.y))
		await wait_for(func():return s.field_mouse.beasts>count or s.field_mouse.mode!="attack","寻找 AQUA 掉落")
	return -1

func gather_runes() -> void:
	for turn in range(12):
		# The kill count arrives in a self snapshot. Ground piles and the
		# removal of the defeated enemy arrive in later scene updates.
		await get_tree().create_timer(0.4).timeout
		var count: int = s.field_mouse.beasts
		for id in s.field_mouse.drops.keys():
			if not s.field_mouse.drops.has(id):
				continue
			var drop: Dictionary = s.field_mouse.drops[id]
			if drop.coin>0 or drop.tpl==2000008 or drop.tpl in range(2000031,2000037) or (job!=90 and drop.tpl in range(1031001,1055201)):
				s.field_mouse.start(s,"pick",id,drop.at)
				await wait_for(func():return not s.field_mouse.drops.has(id),"拾取 AQUA 或刻纹材料")
		if count>=10:
			break
		await wait_for(func():return not s.map_view.mobs.is_empty(),"等待刷新")
		var m = nearest()
		s.field_mouse.start(s,"attack",m.eid,Vector2i(m.x,m.y))
		await wait_for(func():return s.field_mouse.beasts>count or s.field_mouse.mode!="attack","战斗轮次 %d"%(count+1))
	await wait_for(func():return s.coins>=1040 and not s.collecting_people and stock(2000008)>=2,"备齐两份粉和刻纹费用")

func stock(tpl: int) -> int:
	var amount := 0
	for row in s.cells:
		if row.box==1 and row.tpl==tpl:
			amount += row.qty
	return amount

func socketed(key: String, tpl: int) -> bool:
	return not s.collecting_people and s.cells.any(func(h):return h.box==2 and h.slot==1 and h.bound and h[key]==tpl)

func check_board(ui) -> void:
	var f=s.field_mouse
	await wait_for(func():return not ui.hud.blocked and ui.hud.hunt_hint(2),"十杀五牙，技能栏可领书")
	var cell: Vector2i=s.map_view.here
	var gold: int=s.coins
	click_control(ui.hud.strip,Vector2(25,25))
	click_control(ui.hud.choices,ui.hud.slots[2].get_center())
	await wait_for(func():return ui.mode=="任务" and ui.options.has("前往委托看板"),"从技能栏找到本城看板")
	assert(s.map_view.here==cell and f.books==1 and f.bound==1)
	await get_tree().process_frame
	click_control(ui.options["前往委托看板"],Vector2(52,18))
	var submit := "提交猎证，领取第二技能书"
	await wait_for(func():return ui.mode=="talk" and ui.options.has(submit) and not ui.options[submit].disabled,"看板允许交猎证")
	await get_tree().process_frame
	click_control(ui.options[submit],Vector2(52,18))
	await wait_for(func():return f.books&2,"服务端确认第二本技能书")
	assert(not ui.hud.hunt_hint(2) and f.bound==1 and s.coins==gold)
	assert("已领取" in f.tip and f.SKILLS[s.live_job][1][0] in f.tip)
	assert(("绑定右键" if s.live_level>=10 else "Lv.10") in f.tip)
	print("HUNT BOOK PASS ",job," ",s.map_view.map_key," ",f.tip)

func check_runes(ui) -> void:
	ui.menu("背包")
	await get_tree().process_frame
	var bag = s.satchel
	click_control(bag,bag.tab_rect(bag.tabs().find("刻纹"),bag.tabs().size()).get_center())
	await wait_for(func():return bag.page==bag.RUNES and bag.items.size()==7,"查看六纹与刻纹粉")
	var first: int = {1:2000033,2:2000035,3:2000031,4:2000035,5:2000031,6:2000035,90:2000033}[job]
	for i in range(2):
		var shard := first+i
		var key := "r%d"%(i+1)
		var before: int = s.coins
		var powder := stock(2000008)
		var qty := stock(shard)
		var index := shard-2000031
		await wait_for(func():return bag.items[index].tpl==shard and bag.items[index].qty>0,"找到职业纹片 %d"%shard)
		click_control(bag,bag.rect_for(index).get_center())
		await get_tree().process_frame
		click_point(bag.action.get_global_rect().get_center())
		await wait_for(func():return bag.action.text.begins_with("确认刻入") and s.coins==before and stock(shard)==qty,"预览不扣费")
		await shot("rune_%d"%(i+1))
		click_point(bag.action.get_global_rect().get_center())
		await wait_for(func():return socketed(key,shard) and s.coins==before-520 and stock(2000008)==powder-1 and stock(shard)==qty-1,"刻入、扣费、绑定 %d"%shard)
		await get_tree().process_frame
	await wait_for(func():return bag.selected==first+1-2000031 and bag.action.disabled,"刻满后展示组合")
	await shot("rune_pair")
	if job!=90:
		click_control(bag,bag.tab_rect(0,bag.tabs().size()).get_center())
		await wait_for(func():return bag.page==bag.BAG and bag.items.values().any(func(h):return bag.Mark.salvage_powder(h)>0),"找到可拆解的野外装备")
		var spare: Dictionary = bag.items.values().filter(func(h):return bag.Mark.salvage_powder(h)>0).front()
		var amount: int = bag.Mark.salvage_powder(spare)
		var before_dust := stock(2000008)
		click_control(bag,bag.rect_for(spare.slot).get_center())
		await wait_for(func():return bag.selected==spare.slot and bag.salvage.visible,"拆解入口")
		click_point(bag.salvage.get_global_rect().get_center())
		await wait_for(func():return bag.preview.visible and stock(2000008)==before_dust,"拆解前预览")
		bag.preview.get_cancel_button().pressed.emit()
		await wait_for(func():return not bag.preview.visible and bag.current(spare),"取消后保留原件")
		click_point(bag.salvage.get_global_rect().get_center())
		await wait_for(func():return bag.preview.visible,"再次预览拆解")
		bag.preview.get_ok_button().pressed.emit()
		await wait_for(func():return not s.collecting_people and not bag.current(spare) and stock(2000008)==before_dust+amount,"拆解原件获得刻纹粉")
		await get_tree().process_frame
	escape()
	await wait_for(func():return not ui.modal(),"关闭刻纹")

func drag_cells(bag,from: int,to: int) -> void:
	var grid=bag.Grid
	await drag_inventory(bag,grid.pixels(grid.area(from,Vector2i.ONE)).get_center(),bag,grid.pixels(grid.area(to,Vector2i.ONE)).get_center())

func drag_inventory(source: Control,origin: Vector2,target: Control,local: Vector2) -> void:
	var start: Vector2=source.get_global_transform_with_canvas()*origin
	var end: Vector2=target.get_global_transform_with_canvas()*local
	point_at(start)
	var down:=InputEventMouseButton.new()
	down.button_index=MOUSE_BUTTON_LEFT
	down.pressed=true
	down.button_mask=MOUSE_BUTTON_MASK_LEFT
	down.position=start
	get_viewport().push_input(down,true)
	var last:=start
	for pos in [start.move_toward(end,14),end]:
		var motion:=InputEventMouseMotion.new()
		motion.position=pos
		motion.relative=pos-last
		motion.button_mask=MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(motion,true)
		last=pos
		await get_tree().process_frame
	assert(get_viewport().gui_is_dragging())
	var data=get_viewport().gui_get_drag_data()
	assert(get_viewport().gui_get_hovered_control()==target)
	assert(target._can_drop_data(local,data))
	# In a headless or offscreen window Godot resolves native drops against
	# the OS cursor, not push_input(). Dispatch to the hovered control directly.
	get_viewport().gui_cancel_drag()
	var up:=InputEventMouseButton.new()
	up.button_index=MOUSE_BUTTON_LEFT
	up.position=end
	up.global_position=end
	get_viewport().push_input(up,true)
	target._drop_data(local,data)

func restore_offhand(iid: int) -> void:
	await wait_for(func():return s.main_iid and stored(iid,1),"重新配副手前核对主手与原件")
	var piece: Dictionary=s.cells.filter(func(row):return row.iid==iid)[0]
	s._move_item(2,1,piece.slot,2,2)
	await wait_for(func():return stored(iid,2),"还原副手")

func check_swap(bag,iid: int,shield: int) -> void:
	if bag.equipped.has(2):
		# Earlier gates return only the main weapon.
		assert(not s.offhand_enabled and bag.equipped[2].iid==shield)
		s._unequip_gear(2)
		await wait_for(func():return stored(shield,1) and bag.items.has(1),"单独卸盾到格 1")
	assert(bag.items[1].iid==shield)
	if s.offhand_enabled:
		assert(not bag.command(bag.items[1])[1] and "单剑" in bag.command(bag.items[1])[0])
		var sends: int=s.seq
		click_control(bag,bag.rect_for(1).get_center(),true)
		assert(s.seq==sends and stored(shield,1))
	assert(bag.grid.swap_slot(0,bag.Grid.area(1,bag.grid.boxes[0].size))<0)
	await drag_cells(bag,1,3)
	await wait_for(func():return not s.collecting_people and bag.items.has(3) and bag.items[3].iid==shield,"盾移到格 3")
	var rev: int=bag.grid.revision
	var sword_rev: int=bag.items[0].rev
	var shield_rev: int=bag.items[3].rev
	await drag_cells(bag,16,19)
	await wait_for(func():return not s.collecting_people and bag.items.has(3) and bag.items[3].iid==iid and bag.items[0].iid==shield,"长剑按末格抓取，与盾互换")
	assert(bag.grid.revision==rev+1 and bag.items[0].rev==shield_rev+1 and bag.items[3].rev==sword_rev+1)
	await shot("satchel-swap")
	await drag_cells(bag,0,3)
	await wait_for(func():return not s.collecting_people and bag.items.has(0) and bag.items[0].iid==iid,"换回原位")

func check_rack(bag) -> void:
	await wait_for(func():return bag.rack and bag.rack.is_visible_in_tree() and bag.figure and bag.figure.actor,"人物与行囊同页")
	var rack=bag.rack
	var body: ScrollContainer=bag.get_parent().get_parent()
	assert(not body.get_v_scroll_bar().visible and body.size.y>=bag.position.y+310)
	assert(rack.get_global_rect().end.y<=bag.get_global_rect().position.y)
	assert(bag.action.get_global_rect().position.y>=body.get_global_rect().end.y)
	for id in range(1,12):
		var rect: Rect2=rack.slot_rect(id)
		assert(rack.at(rect.get_center())==id and not rect.intersects(rack.FRAME) and not rect.intersects(rack.RESET))
		assert(bag.Icons.SLOTS[id] in rack._get_tooltip(rect.get_center()))
	var saved: int=s.seq
	click_control(rack,rack.slot_rect(1).get_center())
	assert(bag.worn_slot==1 and bag.selected<0 and not bag.salvage.visible and s.seq==saved)
	assert(not bag.action.disabled)
	await shot("rack-equipped")
	var preview:Control=bag.hover_card(rack._get_tooltip(rack.slot_rect(1).get_center()),bag.equipped[1])
	game.journey.root.add_child(preview)
	preview.position=Vector2(408,208)
	var model=preview.get_child(0).get_child(0)
	var yaw:float=model.pivot.rotation.y
	await get_tree().create_timer(.2).timeout
	assert(game.Comfort.reduced or not is_equal_approx(model.pivot.rotation.y,yaw))
	await shot("turntable")
	preview.queue_free()
	if job==3:
		var large: bool=game.Comfort.large
		game.Comfort.large=true
		for scale_pct in [90,110,125,100]:
			s._apply_scale(scale_pct)
			await get_tree().process_frame
			await get_tree().process_frame
			assert(body.get_global_rect().end.y<=bag.action.get_global_rect().position.y)
			assert(bag.action.get_global_rect().end.y<=650)
			assert(body.get_v_scroll_bar().visible==(scale_pct>100))
			if scale_pct==125:
				body.scroll_vertical=999
				await get_tree().process_frame
				assert(body.scroll_vertical>0)
				await shot("rack-large")
			body.scroll_vertical=0
		game.Comfort.large=large
		print("RACK SCALE PASS 90 / 100 / 110 / 125 / large")
	var original: float=bag.figure.pivot.rotation.y
	var motion:=InputEventMouseMotion.new()
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	motion.relative=Vector2(38,0)
	motion.position=rack.FRAME.get_center()
	var down:=InputEventMouseButton.new()
	down.position=motion.position
	down.button_index=MOUSE_BUTTON_LEFT
	down.pressed=true
	rack._gui_input(down)
	rack._gui_input(motion)
	down.pressed=false
	rack._gui_input(down)
	assert(not is_equal_approx(bag.figure.pivot.rotation.y,original))
	click_control(rack,rack.RESET.get_center())
	assert(is_equal_approx(bag.figure.pivot.rotation.y,bag.figure.start) and s.seq==saved)
	print("RACK PASS 11 slots / same sheet / selection / rotate / reset / hero=",job==90)

func check_satchel() -> void:
	await wait_for(func():return s.sized_bag and s.bag_layout and s.main_iid and not s.collecting_people,"多格角色的完整快照")
	assert(game.journey.bag_usage=="0/40" and game.journey.book_room)
	game.journey.menu("技能")
	await get_tree().process_frame
	assert(s.job_training.visible==s.job_training_enabled)
	if s.job_training_enabled:
		assert("职业 0 档" in s.job_training.text and "还需 50 点" in s.job_training.text)
		print("JOB TRAINING LIVE PASS ",s.job_training.text)
	else:
		print("JOB TRAINING LEGACY PASS")
	await shot("training")
	s._pop_panel()
	game.journey.menu("背包")
	await get_tree().process_frame
	var bag=s.satchel
	assert(bag.anchored and bag.grid and not bag.can_pack() and bag.items.is_empty())
	await check_rack(bag)
	var iid: int=s.main_iid
	if job==90:
		var rack=bag.rack
		var target:Vector2=bag.Grid.pixels(bag.Grid.area(3,Vector2i.ONE)).get_center()
		await drag_inventory(rack,rack.slot_rect(1).get_center(),bag,target)
		await wait_for(func():return stored(iid,1) and bag.items.has(3),"拖下起始剑到指定格")
		assert(bag.grid.boxes[3].size==Vector2i(1,3))
		await shot("sized-sword")
		await drag_inventory(bag,target,rack,rack.FRAME.get_center())
		await wait_for(func():return stored(iid,2) and bag.equipped.has(1),"拖到人物手部穿回")
	click_control(bag,bag.tab_rect(1,bag.tabs().size()).get_center())
	await wait_for(func():return bag.page==2 and bag.items.has(1),"选择主手")
	assert(not bag.rack.visible and bag.worn_slot==0)
	if job==90:
		assert(bag.command(bag.items[1])[1] and s.live_level==1 and s.live_rank==0)
		click_control(bag,bag.rect_for(1).get_center(),true)
		await wait_for(func():return stored(iid,1),"英灵卸下普通起装")
		var sword:Dictionary=s.cells.filter(func(h):return h.iid==iid)[0]
		assert(sword.bound)
		await wait_for(func():return not game.live_avatar().main_hand.visible,"卸下后不显示主手")
		s._move_item(2,1,sword.slot,2,1)
		await wait_for(func():return stored(iid,2) and game.live_avatar().main_hand.visible,"英灵重新穿戴")
		await shot("satchel-hero")
		return
	var shield: int=bag.items[2].iid if job==1 and s.live_sex==1 and s.sized_ops&1 else 0
	if shield and s.offhand_enabled:
		assert(bag.items[2].grade==0 and not bag.can_salvage(bag.items[2]))
		assert("护甲 +2" in bag._get_tooltip(bag.rect_for(2).get_center()))
		assert("副手" in bag.command(bag.items[1])[0])
	click_control(bag,bag.rect_for(1).get_center(),true)
	await wait_for(func():return stored(iid,1),"右键自动卸下主手")
	click_control(bag,bag.tab_rect(0,bag.tabs().size()).get_center())
	await wait_for(func():return bag.anchored and bag.items.has(0),"第一件自动放入零号格")
	# A sword and its shield may enter the bag together.
	assert(game.journey.supply[0]==bag.items.size() and bag.items.size()<bag.grid.cells.size())
	assert(game.journey.bag_usage=="%d/40"%bag.grid.cells.size())
	print("BAG USAGE PASS ",game.journey.bag_usage," for ",bag.items.size()," items")
	assert(game.journey.bag_usage in game.journey.hud.controls["背包"].tooltip_text)
	if shield:
		await check_swap(bag,iid,shield)
	var size: Vector2i=bag.grid.boxes[0].size
	var grab:=size.x-1+8*(size.y-1)
	var corner:=39-grab
	var first:=2 if shield else 0
	for attempt in 2:
		await drag_cells(bag,grab,39)
		await wait_for(func():return not s.collecting_people and bag.items.has(corner) and bag.items[corner].iid==iid,"拖拽物品右下格到末格")
		if attempt==0:
			await shot("satchel-corner")
			await drag_cells(bag,39,grab)
			await wait_for(func():return not s.collecting_people and bag.items.has(0) and bag.items[0].iid==iid,"拖回零号格")
		else:
			click_control(bag,bag.ORDER_BUTTON.get_center())
			await wait_for(func():return not s.collecting_people and bag.items.has(first) and bag.items[first].iid==iid,"按面积整理，主手位于格 %d"%first)
	click_control(bag,bag.rect_for(first).get_center(),true)
	await wait_for(func():return stored(iid,2) and s.main_iid==iid,"右键穿回原件")
	if shield:
		assert(bag.items[0].iid==shield and bag.command(bag.items[0])[1])
		await drag_inventory(bag,bag.rect_for(0).get_center(),bag.rack,bag.rack.slot_rect(2).get_center())
		await wait_for(func():return stored(shield,2),"拖回盾牌到同页副手槽")
	click_control(bag.rack,bag.rack.slot_rect(1).get_center(),true)
	await wait_for(func():return stored(iid,1) and bag.items.has(0),"重新卸下原件")
	if shield and s.offhand_enabled:
		assert(bag.items[1].iid==shield and not bag.equipped.has(2))
	assert(not bag.worn_slot and bag.page==bag.BAG)
	await drag_cells(bag,grab,39)
	await wait_for(func():return not s.collecting_people and bag.items.has(corner),"保留末格位置")
	await relog()
	await wait_for(func():return s.sized_bag and s.bag_layout and s.bag_layout.cells.get(39,-1)==corner and stored(iid,1),"重登保留末格和原件")
	assert(game.journey.bag_usage=="%d/40"%s.bag_layout.cells.size())
	if shield:
		assert(stored(shield,1 if s.offhand_enabled else 2))
		print("HAND PAIR PASS swap / sorted / sword first / relog / auto=",s.offhand_enabled)

func save_signature() -> String:
	var items := PackedStringArray()
	for h in s.cells:
		if h.box in [1,2,11,12]:
			items.append(str([h.iid,h.tpl,h.slot,h.box,h.qty,h.dur,h.max_dur,h.grade,h.plus,h.r1,h.r2,h.bound]))
	items.sort()
	return str([s.live_cid,s.live_job,s.live_level,s.live_xp,s.coins,game.map_name,s.sized_bag,
		s.map_view.here,s.floor_id,s.map_view.bell.steps,s.map_view.bell.bronze,items])

func restored() -> void:
	s.login_edit.text = "plaza3d"+(str(job) if "--legends" in OS.get_cmdline_user_args() else "")
	s.pass_edit.text = "temporary"
	s.entrance.submit()
	await wait_for(func():return s.roster.size()==1,"重启后进入名册")
	var roster_sized:bool=s.roster[0].sized
	s.roster_list.select(0)
	s.entrance.submit()
	await wait_for(func():return game.active and not s.collecting_people and s.map_view.bell.ready and not s.cells.is_empty(),"恢复角色和背包")
	assert(roster_sized==s.sized_bag)
	var expected := FileAccess.get_file_as_string(signature_path)
	if expected!=save_signature():
		push_error("恢复数据与关服前的快照不一致 %s / %s"%[expected,save_signature()])
		get_tree().quit(1)
		return
	print("3D RESTORE PASS")
	get_tree().quit()

func reveal_hero(gate) -> void:
	get_viewport().gui_release_focus()
	for code in [KEY_UP,KEY_UP,KEY_DOWN,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_LEFT,KEY_RIGHT,KEY_A,KEY_B,KEY_A,KEY_B]:
		var ev:=InputEventKey.new()
		ev.keycode=code
		ev.pressed=true
		gate.key(ev)

# Observe a real selection on every online smoke run, including packaged
# Play.exe -check legend-*. A logo alone cannot detect a one-frame board leak.
func check_title_map(gate) -> void:
	const Atlas=preload("res://world_map.gd")
	assert(gate.atlas!=null and gate.atlas.visible and gate.atlas.presentation)
	assert(gate.sky.texture!=null and gate.sky.texture==preload("res://plates.gd").get_tex("art/ui/world-parchment.png"))
	assert(gate.atlas.mouse_filter==Control.MOUSE_FILTER_IGNORE)
	assert(Atlas.MAPS.size()==12 and Atlas.BANDS.size()==12)
	for level in range(1,201):
		var found:=false
		for i in range(3,Atlas.MAPS.size()):
			found=found or Atlas.recommended(i,level)
		assert(found)

func check_arrival() -> void:
	var layer=game.arrival
	assert(layer!=null and s.enter_cid!=0)
	var seen:=false
	var until:=Time.get_ticks_msec()+22000
	while true:
		await get_tree().process_frame
		if Time.get_ticks_msec()>until:
			push_error("选角后未进入立体场景")
			get_tree().quit(1)
			return
		assert(not s.map_view.is_visible_in_tree())
		if layer.visible:
			seen=true
			assert(not s.visible and layer.atlas.is_visible_in_tree() and layer.atlas.presentation)
			assert(not layer.caption.text.is_empty())
		elif game.active and not s.collecting_people:
			break
		else:
			assert(not seen and not s.live_cid)
	assert(seen and game.view.visible and not s.visible and game.map_name==s.map_view.map_key)
	assert(layer.presented!="" and layer.atlas.current==game.map_name)
	print("ATLAS ENTRY PASS ",game.map_name)

func run(host) -> void:
	game = host
	s = host.shell
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--job="):
			job = int(arg.trim_prefix("--job="))
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
	if "--check-restored" in OS.get_cmdline_user_args():
		await restored()
		return
	var sized: bool="--satchel" in OS.get_cmdline_user_args()
	if job==1 and not sized and not "--duo" in OS.get_cmdline_user_args():
		audit_regions()
	var gate = s.entrance
	check_title_map(gate)
	await shot("atlas-login")
	gate.secondary.pressed.emit()
	check_title_map(gate)
	s.login_edit.text = "plaza3d"+(str(job) if "--legends" in OS.get_cmdline_user_args() else "")
	s.pass_edit.text = "temporary"
	gate.confirm.text = s.pass_edit.text
	gate.submit()
	await wait_for(func():return s.roster_received,"注册")
	gate.secondary.pressed.emit()
	town = {2:"arcana",3:"sylvan",5:"sylvan",6:"arcana"}.get(job,"royalia")
	outside = {2:"shadowmoor",3:"greenmarch",5:"greenmarch",6:"shadowmoor"}.get(job,"grassland")
	assert(s.job_pick.item_count==6)
	for i in 6:
		assert(s.job_pick.get_item_id(i)==[11,1,2,4,3,5][i])
	if "--legends" in OS.get_cmdline_user_args():
		await check_legend(gate)
		return
	if job==90:
		reveal_hero(gate)
	assert(s.job_pick.item_count==(10 if job==90 else 6))
	assert(s.job_pick.get_item_index(job)>=0)
	var card := job
	gate.cards[card].pressed.emit()
	assert(gate.sized_choice==s.sized_capable and gate.sized_pack.visible==s.sized_capable)
	assert(not gate.classic_pack.visible)
	if sized:
		assert(s.sized_capable and gate.sized_pack.button_pressed)
		click_point(gate.sized_pack.get_global_rect().get_center())
		assert(gate.sized_choice and not gate.classic_pack.button_pressed)
		gate.back()
		gate.secondary.pressed.emit()
		assert(gate.sized_choice)
		if job==90:
			# Leaving the screen hides the secret card again.
			reveal_hero(gate)
		gate.cards[card].pressed.emit()
		click_point(gate.sized_pack.get_global_rect().get_center())
		assert(gate.sized_choice)
	if card==11:
		job = 1
	await shot("creation")
	s.name_edit.text = "行者"
	gate.submit()
	await wait_for(func():return s.roster.size()==1,"创建角色 %d"%job)
	gate.switch_account.pressed.emit()
	s.pass_edit.text = "temporary"
	gate.submit()
	await wait_for(func():return s.roster.size()==1,"重新登录")
	assert(s.roster[0].sized and "10×8" in s.roster_list.get_item_text(0))
	if sized:
		await shot("satchel-roster")
	s.roster_list.select(0)
	gate.submit()
	await check_arrival()
	await wait_for(func():return game.active and game.map_name==town and s.live_job==job and not s.collecting_people,"进入 "+town)
	assert((game.view.floor_node.mesh!=null)==(town=="royalia"))
	assert(s.live_sex==gate.RoleArt.sex_of(card))
	if sized:
		# Let the initial map change finish closing any previous panels.
		await get_tree().process_frame
		await get_tree().process_frame
		await check_satchel()
		finish_snapshot()
		return
	assert(s.sized_bag and s.bag_layout!=null)
	if "--duo" in OS.get_cmdline_user_args():
		await duo()
		return
	var args := OS.get_cmdline_user_args()
	if "--markets" in args:
		await get_tree().process_frame
		await get_tree().process_frame
		game.coach.visit_service(game.journey)
		await wait_for(func():return s._page_open(game.coach.TITLES[town]),"进入城内专属商店")
		assert(s.market_rows.size()=={"royalia":9,"arcana":52,"sylvan":1}[town])
		await shot("town-service")
		var panel=game.journey
		panel.close()
		await get_tree().process_frame
		await get_tree().process_frame
		click_control(panel.hud.strip,Vector2(25,25),true)
		await wait_for(func():return panel.mode=="连击","右击技能图标进入连击设置")
		for i in 2:
			var title:String=panel.options.keys().filter(func(k):return k.begins_with("＋"))[0]
			panel.options[title].pressed.emit()
		await shot("combo")
		panel.options["保存并启用连击"].pressed.emit()
		var mouse=s.field_mouse
		assert(mouse.armed and mouse.pattern==[1,1])
		mouse.chain_key=""
		mouse.load_pattern(s)
		assert(mouse.armed and mouse.pattern==[1,1])
		mouse.pending.assign(mouse.pattern)
		mouse.cast_seq=123
		var receipt:PackedByteArray=s._u32(2,123)+s._u32(5,s.live_job*100+1)
		mouse.committed(s,s._u32(2,122)+s._u32(5,s.live_job*100+1))
		assert(mouse.pending.size()==2)
		mouse.committed(s,receipt)
		mouse.committed(s,receipt)
		assert(mouse.pending==[1] and mouse.cast_seq==0)
		mouse.cancel()
		assert(mouse.pending.is_empty() and mouse.armed)
		mouse.bind_skill(s,1)
		assert(not mouse.armed and mouse.pattern==[1,1])
		print("MARKET PASS ",town," ",s.market_rows.size())
		finish_snapshot()
		return
	if "--rescue" in args or "--treasure" in args:
		if "--rescue" in args:
			await preload("res://rescue_check.gd").new().run(self)
		if "--treasure" in args:
			await preload("res://treasure_check.gd").new().run(self)
		print("3D ONLINE PASS ",town," ",args)
		get_tree().quit()
		return
	var panel = game.view.wardrobe
	var avatar = game.live_avatar()
	var ui = game.journey
	# This test clicks a particular drop. Never inherit or save the user's auto-loot preference.
	ui.pickup.automatic=0
	ui.pickup.tier=0
	await get_tree().process_frame
	var chart = ui.chart
	check_crossing(avatar)
	if s.live_job==1:
		check_leap_pose(avatar)
	var initial_size: bool=game.Comfort.large
	if not initial_size:
		ui.menu("大字显示")
	ui.tasks()
	var preview := "转职图鉴   ·   比较两条路线"
	assert(ui.options.has(preview)==(s.live_job!=90))
	if ui.options.has(preview):
		ui.options[preview].pressed.emit()
		for lv in [140,200,80]:
			assert(ui.mode=="转职图鉴")
			ui.options["切换至 Lv.%d"%lv].pressed.emit()
		ui.options["返回任务"].pressed.emit()
		assert(ui.mode=="任务")
	await get_tree().process_frame
	await get_tree().process_frame
	assert(ui.box.get_rect().end.y<=720 and ui.scroll.custom_minimum_size.x==464)
	ui.close()
	if not initial_size:
		ui.menu("大字显示")
	await get_tree().process_frame
	print("EXPEDITION PASS")
	assert(not ui.system_menu.visible and not panel.toggle.visible)
	if not "--runes" in OS.get_cmdline_user_args():
		await check_walk()
	escape()
	await wait_for(func():return ui.system_menu.visible and ui.modal(),"Esc 打开系统菜单")
	var original_distance: float = game.view.camera_distance
	scroll(Vector2(270,380),true)
	assert(game.view.camera_distance==original_distance)
	var previous_contrast: bool = game.Comfort.contrast
	await get_tree().process_frame
	var warn_button: Button = ui.buttons["强化预警"]
	assert(ui.system_menu.bounds().encloses(warn_button.get_global_rect()))
	assert(not ui.buttons["继续游戏"].get_global_rect().intersects(warn_button.get_global_rect()))
	click_control(warn_button,Vector2(72,20))
	assert(game.Comfort.contrast!=previous_contrast and ui.system_menu.visible)
	click_control(warn_button,Vector2(72,20))
	assert(game.Comfort.contrast==previous_contrast)
	await shot("system")
	ui.buttons["天气"].pressed.emit()
	await wait_for(func():return ui.mode=="天气" and ui.options.has("斜雨"),"打开天气菜单")
	await shot("weather")
	ui.options["斜雨"].pressed.emit()
	await wait_for(func():return game.view.climate.wet>0.9 and not ui.modal(),"切换雨幕")
	await shot("rain")
	ui.open_system()
	ui.buttons["天气"].pressed.emit()
	ui.options["随地图变化"].pressed.emit()
	await wait_for(func():return game.view.climate.override_weather<0 and not ui.modal(),"恢复区域天气")
	ui.open_system()
	escape()
	await wait_for(func():return not ui.modal() and not ui.hud.blocked and s.live_cid>0,"Esc 回到世界")
	click_control(ui.hud.controls["系统"],Vector2(22,22))
	await wait_for(func():return ui.system_menu.visible,"鼠标打开菜单")
	await get_tree().process_frame
	click_control(ui.buttons["背包"],Vector2(36,22))
	await wait_for(func():return s._page_open("背包") and not ui.system_menu.visible,"从菜单打开背包")
	escape()
	await wait_for(func():return not ui.modal() and not ui.hud.blocked and chart.visible,"Esc 关闭背包")
	ui.open_system()
	await get_tree().process_frame
	click_control(ui.buttons["小地图"],Vector2(72,20))
	ui.close()
	await wait_for(func():return not chart.visible and not ui.modal(),"关闭常驻小地图")
	var prefs:=ConfigFile.new()
	assert(prefs.load(game.Comfort.FILE)==OK and prefs.get_value("view","minimap",true)==false)
	press_key(KEY_TAB)
	await wait_for(func():return chart.expanded and chart.visible,"Tab 展开地图")
	press_key(KEY_TAB)
	await wait_for(func():return not chart.expanded and not chart.visible,"Tab 关闭并保持小地图偏好")
	ui.open_system()
	await get_tree().process_frame
	click_control(ui.buttons["小地图"],Vector2(72,20))
	ui.close()
	await wait_for(func():return chart.visible,"恢复小地图")
	press_key(KEY_C)
	await wait_for(func():return s._page_open("角色") and s.combat_attack>0,"C 人物战斗属性")
	assert(ui.hud.controls["任务"].position.x<ui.hud.controls["角色"].position.x and ui.hud.controls["角色"].position.x<ui.hud.controls["背包"].position.x)
	press_key(KEY_V)
	await wait_for(func():return s._page_open("背包") and s.satchel.rack.visible,"V 装备和物品")
	assert(s._latest_page("left").visible and s._latest_page("right").visible)
	await shot("sheets")
	click_control(ui.hud.controls["角色"],Vector2(22,22))
	await wait_for(func():return not s._page_open("角色") and s._page_open("背包"),"鼠标单独关闭人物")
	click_control(ui.hud.controls["角色"],Vector2(22,22))
	await wait_for(func():return s._page_open("角色") and s._page_open("背包"),"鼠标同时打开左右面板")
	press_key(KEY_V)
	press_key(KEY_C)
	await wait_for(func():return not ui.modal() and not ui.hud.blocked,"关闭左右面板")
	press_key(KEY_Z)
	await wait_for(func():return ui.mode=="任务" and ui.options.has("查看消息记录"),"Z 任务和信息")
	ui.options["查看消息记录"].pressed.emit()
	assert(ui.mode=="信息")
	press_key(KEY_Z)
	await wait_for(func():return not ui.modal() and not ui.hud.blocked,"Z 收起信息")
	click_control(ui.hud.controls["快捷三"],Vector2(22,22),true)
	assert(ui.hud.belt.pick.visible)
	ui.hud.belt.buttons[2].pressed.emit()
	assert(ui.hud.belt.chosen[2]==2100030)
	click_control(ui.hud.strip,Vector2(25,25))
	var strip = ui.hud.choices
	assert(strip.visible)
	var locked := 4 if job==90 else 2
	var before: int = s.action_seq
	if job==1 and not shots.is_empty():
		point_at(strip.get_global_rect().position+ui.hud.slots[4].get_center())
		await shot("warcry")
		assert(ui.hud.hovered_slot==4 and s.field_mouse.bound==1 and s.action_seq==before)
	click_control(strip,ui.hud.slots[locked].get_center())
	assert(s.field_mouse.bound==1 and s.action_seq==before and "Lv.10" in s.field_mouse.tip)
	click_control(ui.hud.strip,Vector2(25,25))
	click_control(strip,ui.hud.slots[1].get_center(),true)
	var key:=InputEventKey.new()
	key.keycode=KEY_1
	key.alt_pressed=true
	key.pressed=true
	get_viewport().push_input(key,true)
	assert(not ui.hud.choices.visible)
	assert("右键已绑定" in s.field_mouse.tip and s.action_seq==before and s.field_mouse.skill_cost[0]>0)
	# Let the closed inventory and its tab leave the GUI hit-test tree.
	await get_tree().process_frame
	point_at(chart.get_global_rect().position+Vector2(32,17))
	await shot("minimap")
	click_control(chart,Vector2(32,17))
	await wait_for(func():return chart.expanded and ui.modal(),"展开区域地图")
	await shot("map")
	click_control(chart,Vector2(32,17))
	await wait_for(func():return not chart.expanded and not ui.modal(),"收起地图")
	assert(s.action_seq==before)
	for title in ["背包","角色","技能","队伍","目的地"]:
		ui.buttons[title].pressed.emit()
		assert(ui.modal())
		if title=="技能":
			await shot("skills")
		if title=="目的地":
			await shot("journey")
		ui.close()
		await get_tree().process_frame
	await wait_for(func():return s.map_view.bell.ready and not ui.hud.blocked and not ui.modal(),"任务就绪，默认收起")
	for point in [Vector2(50,42),Vector2(50,123)]:
		assert(not ui.hud.captures(point))
	press_key(KEY_J)
	await wait_for(func():return ui.mode=="任务" and ui.modal(),"J 打开任务")
	press_key(KEY_J)
	await wait_for(func():return not ui.modal(),"J 收起任务")
	escape()
	await wait_for(func():return ui.system_menu.visible,"打开菜单查看任务")
	await get_tree().process_frame
	click_control(ui.buttons["任务"],Vector2(36,22))
	await wait_for(func():return ui.mode=="任务" and not ui.system_menu.visible,"从系统菜单打开任务清单")
	await get_tree().process_frame
	await shot("tasks")
	if town=="royalia":
		assert(ui.marker(0)!="")
		assert(ui.options.has("找伊娥"))
		click_control(ui.options["找伊娥"],Vector2(45,18))
		await wait_for(func():return ui.mode=="talk" and s.map_view.bell.choice==0,"点击伊娥并走近")
		assert(not (s.map_view.bell.steps&1))
		await shot("quest")
		ui.options["接下家书   +1 铜片"].pressed.emit()
		await wait_for(func():return s.map_view.bell.steps&1,"接下家书")
		assert(ui.marker(0)=="")
		ui.close()
	else:
		var legs: Array = ui.Itinerary.route(s.map_view,"royalia")
		assert(legs.size()==1 and legs[0].area=="royalia" and ui.options.has("先到 "+legs[0].title))
		var board: Button = ui.options["前往委托看板"]
		assert(ui.scroll.get_global_rect().encloses(board.get_global_rect()),"看板按钮被任务列表裁切")
		click_control(board,Vector2(52,18))
		await wait_for(func():return ui.mode=="talk" and ui.options.has("提交猎证，领取第二技能书"),"本地猎证看板")
		assert(ui.options["提交猎证，领取第二技能书"].disabled)
		ui.close()
		ui.visit(4)
		await wait_for(func():return ui.mode=="talk","拜访药商")
		ui.options["道具店"].pressed.emit()
		assert(s._page_open("商店"))
		ui.close()
	panel.toggle.pressed.emit()
	if job==90:
		assert(avatar.motion.fitted_sword and avatar.sword_hand and avatar.footing and avatar.landing)
		assert(panel.look==0 and panel.model.motion.fitted_sword and panel.main>0)
		for index in [1,2,0]:
			panel.change_preset()
			assert(panel.look==index and panel.model and game.live_avatar()==avatar)
			panel.apply_look()
			avatar = game.live_avatar()
			assert(avatar!=panel.model and avatar.get_meta("look")==index)
			if index==0:
				assert(avatar.motion.fitted_sword and avatar.main_hand.visible and not avatar.fixed_armour.visible)
				assert(avatar.foundation and avatar.foundation.visible and avatar.styles.get(4,0)==panel.style_for(panel.equipped.get(4,0)))
		print("R99 LIVE PASS default / festival / classic / default")
	if job==1:
		assert(check_equipment(panel,avatar))
		var chest: int = avatar.styles.get(4,0)
		panel.labels[4].pressed.emit()
		panel.labels[4].pressed.emit()
		assert(avatar.styles.get(4,0)==chest and panel.model.styles[4]!=chest)
	await shot("wardrobe")
	panel.toggle.pressed.emit()
	assert(not panel.panel.visible)
	if job!=90:
		var hand = avatar.main_hand
		assert(hand!=null)
		var paired:=0
		if s.offhand_enabled:
			for piece in s.cells:
				if piece.box==2 and piece.slot==2:
					paired=piece.iid
		s._unequip_main()
		await wait_for(func():return panel.main==0 and s.bag_slot>=0 and not hand.visible,"卸下主手")
		s._equip_back()
		await wait_for(func():return panel.main>0 and hand.visible,"重新装备主手")
		if paired:
			await restore_offhand(paired)
	await shot(town)
	if job==1:
		game.go(Vector2i(48,46),1)
		await wait_for(func():return s.floor_id==1 and s.map_view.here==Vector2i(48,46),"坡道上桥")
		await shot("bridge")
		await relog()
		await wait_for(func():return s.floor_id==1 and s.map_view.here==Vector2i(48,46),"桥上重登")
		game.go(Vector2i(48,46),0)
		await wait_for(func():return s.floor_id==0 and s.map_view.here==Vector2i(48,46),"绕行桥下")
	var town_origin: int=s.move_origin
	ui.buttons["目的地"].pressed.emit()
	var starter: String=chart.starter()
	assert(starter=={"royalia":"乳狼","sylvan":"哥布林","arcana":"蜘蛛"}[town])
	var gate_label:="北门出城  ·  Lv.1 "+starter
	assert(ui.options.has(gate_label))
	if job==4:
		await shot("first-gate")
		ui.options[gate_label].pressed.emit()
	elif job==3:
		ui.close()
		await get_tree().process_frame
		await get_tree().process_frame
		click_control(chart,chart.marker(Vector2i(48,57)))
	else:
		ui.options["前往  "+s.map_view.chart.EXITS[town][Vector2i(48,57)]].pressed.emit()
	await wait_for(func():return game.map_name==outside,"穿过北门")
	await check_gate_inputs(town_origin)
	await get_tree().process_frame
	assert(chart.starter()==starter)
	if job==4:
		ui.toggle_map()
		await get_tree().process_frame
		var pin: Dictionary=chart.near_pin(chart.marker(ui.Itinerary.TRAINING_CELL))
		assert(pin.action==chart.PRACTICE and starter in pin.title)
		await shot("first-map")
		assert(chart.near_pin(pin.label.get_center()).action==chart.PRACTICE)
		click_control(chart,pin.label.get_center())
	elif job==2:
		ui.menu("任务")
		var task:="前往猎场  ·  Lv.1 "+starter
		assert(ui.options.has(task))
		ui.options[task].pressed.emit()
	else:
		click_control(chart,chart.marker(Vector2i(21,32)))
	var stop: Vector2i=ui.Itinerary.TRAINING_CELL if job in [2,4] else Vector2i(21,32)
	await wait_for(func():return s.map_view.here==stop and not s.map_view.mobs.is_empty(),"进入猎场")
	# The network cell can arrive before the view has interpolated the last step.
	await wait_for(func():return game.view.grid.pos.is_equal_approx(Vector2(stop)+Vector2(.5,.5)+s.map_view.step_offset) and game.view.player.position.distance_to(game.target)<.02,"猎场镜头到位")
	await shot(outside)
	if not shots.is_empty():
		ui.toggle_map()
		await shot("hunting")
		ui.toggle_map()
	await wait_for(func():return not ui.hud.blocked,"收起地图并恢复场景交互")
	await wait_for(func():return not first_hunt_target(starter).is_empty(),"猎物进入视野")
	var m:=first_hunt_target(starter)
	var foe: Node3D = game.actors["m"+str(m.eid)]
	var cursor: Vector2 = game.view.camera.unproject_position(foe.position+Vector3.UP)
	assert(not foe.has_node("Tag"))
	var focus: int = s.map_view.target_eid
	var under: Dictionary = game.enemy_at(cursor)
	print("HUNT PROJECTION ",job," / ",m.name," ",m.eid," ",Vector2i(m.x,m.y)," / ",cursor)
	if under.is_empty() or under.eid!=m.eid:
		for candidate in s.map_view.mobs:
			var actor: Node3D=game.actors.get("m"+str(candidate.eid))
			if actor:
				print("HUNT CANDIDATE ",candidate.name," ",candidate.eid," ",Vector2i(candidate.x,candidate.y)," / ",game.view.camera.unproject_position(actor.position+Vector3.UP))
		push_error("悬停与点击目标不一致  %s  %s  %s"%[cursor,game.actor_at(cursor),m.eid])
		get_tree().quit(1)
		return
	assert(game.enemy_at(Vector2(79,645)).is_empty())
	assert(game.enemy_at(chart.position+Vector2(20,20)).is_empty())
	# A screenshot resumes in frame_post_draw, after the HUD's _process.
	# Inject the hover at the same point in the frame as a headless check.
	if not shots.is_empty():
		await get_tree().process_frame
	point_at(cursor)
	# A moving monster can walk out from under a stationary pointer. Match
	# the HUD against the same frame's click test before tracking it again.
	var stable := 0
	for frame in 10:
		await get_tree().process_frame
		var current: Dictionary = game.enemy_at(cursor)
		if game.pointer!=cursor or current.get("eid")!=ui.hud.hovered.get("eid"):
			stable=0
			point_at(cursor)
			continue
		if current.get("eid")==m.eid:
			stable+=1
			if stable==2:
				break
		else:
			stable=0
			cursor=game.view.camera.unproject_position(foe.position+Vector3.UP)
			point_at(cursor)
	if stable!=2:
		push_error("悬停目标不符  %s %s  %s"%[cursor,game.pointer,ui.hud.hovered.get("eid")])
		get_tree().quit(1)
		return
	print("OK 悬停显示怪物名和生命")
	var hints: PackedStringArray=ui.hud.target_hints()
	assert(hints.size()==3 and "左键" in hints[1] and s.field_mouse.skill_name(job) in hints[2])
	assert(not ui.hud.captures(Vector2(640,65)))
	print("OK 悬停显示距离与左右键接近提示 ",hints)
	assert(s.map_view.target_eid==focus and not ui.hud.captures(Vector2(640,35)))
	if job in [2,3,4]:
		assert(m.name==starter and s.field_mouse.mode!="attack")
		if job in [2,4]:
			assert(s.hp==s.max_hp and s.map_view.here.distance_to(Vector2i(22,32))>6.)
		assert("持续普攻" in ui.hud.first_hunt_hint() and not ui.hud.captures(Vector2(640,91)))
		print("FIRST HUNT LIVE PASS ",starter," / ",ui.hud.first_hunt_hint())
	if not shots.is_empty():
		await RenderingServer.frame_post_draw
		assert(get_viewport().get_texture().get_image().save_png(shots.path_join("hover.png"))==OK)
	point_at(Vector2(92,670))
	await wait_for(func():return ui.hud.hovered.is_empty(),"鼠标移开隐藏生命")
	if game.live_avatar().has_signal("released"):
		game.live_avatar().released.connect(record)
		if "--chain" in args:
			s.field_mouse.pattern.assign([1,1])
			s.field_mouse.save_pattern(true)
		click_point(game.view.camera.unproject_position(foe.position+Vector3.UP),true)
		await wait_for(func():return casts==1,"技能出手")
		await wait_for(func():return s.field_mouse.cooldown_left()>0,"服务端确认冷却")
		assert(s.field_mouse.cooldown_left()<=s.field_mouse.cooldown_ms)
		if "--chain" in args:
			await wait_for(func():return casts==2 and s.field_mouse.pending.is_empty() and s.field_mouse.mode=="","同一目标连续两次技能结算")
			assert(s.field_mouse.armed and s.field_mouse.cast_seq==0)
			print("CHAIN PASS 2 casts / one click / completed")
			finish_snapshot()
			return
		await get_tree().create_timer(.16).timeout
		if is_instance_valid(foe):
			point_at(game.view.camera.unproject_position(foe.position+Vector3.UP))
		await shot("fight")
		await get_tree().create_timer(.34).timeout
		await wait_for(func():return not s.map_view.mobs.is_empty(),"普攻目标")
	if not await attack_visible(m.eid):
		get_tree().quit(1)
		return
	await wait_for(func():return s.field_mouse.beasts>0 and not s.field_mouse.drops.is_empty(),"击杀与掉落")
	if game.live_avatar().has_signal("released"):
		await wait_for(func():return swings>0,"普攻出手")
	await wait_for(func():return game.effects.numbers>0 and game.effects.deaths>0,"伤害和倒地")
	await wait_for(func():return armour()!=0,"首件防具落地")
	var item = armour()
	var picked_tpl:int=s.field_mouse.drops[item].tpl
	await wait_for(func():return ui.loot.boxes.has(item),"掉落标签")
	var loot_model=game.actors["d"+str(item)].get_child(0)
	if not s.field_mouse.drops[item].coin:
		assert(loot_model is MeshInstance3D and loot_model.name=="Loot_"+game.GroundLoot.shape(s.field_mouse.drops[item].tpl))
	assert(loot_model.has_meta("scatter") and ui.loot.closest_in_pile(item,ui.loot.anchors[item])==item)
	await shot("loot")
	await wait_for(func():return ui.loot.boxes.has(item),"镜头稳定后重取掉落标签")
	click_point(ui.loot.boxes[item].get_center())
	await wait_for(func():return not s.field_mouse.drops.has(item),"拾取")
	var worn := 0
	panel.open_or_close()
	assert(panel.candidates.size()>0)
	for i in panel.candidates.size():
		if panel.candidates[i][1]==4:
			panel.select_candidate(i)
			break
	await shot("fitting")
	var missing:Array=s.Satchel.missing_stats(s.Satchel.template(picked_tpl),s.stat_now)
	var cost:=int(missing.reduce(func(x,y):return x+y,0))
	if cost>0:
		panel.put_on()
		assert("属性不足" in panel.hint.text and not panel.equipped.has(4))
		panel.close()
		ui.menu("角色")
		await wait_for(func():return s.free_points>=cost,"领取首件防具所需升级点")
		var left:int=s.free_points-cost
		for axis in 4:
			for n in missing[axis]:
				s._draft_axis(axis)
		s._confirm_draft()
		await wait_for(func():return s.free_points==left,"为首件防具分配属性")
		ui.close()
		panel.open_or_close()
	panel.put_on()
	await wait_for(func():return panel.equipped.get(4)==picked_tpl,"穿戴掉落胸甲")
	worn = panel.equipped[4]
	await shot("armour")
	panel.close()
	var pile := await find_coin_pile()
	if pile<0:
		push_error("未找到 AQUA 掉落")
		get_tree().quit(1)
		return
	await wait_for(func():return ui.loot.boxes.has(pile),"AQUA 标签")
	assert(ui.loot.titles[pile]=="%d AQUA"%s.field_mouse.drops[pile].coin)
	assert(game.actors["d"+str(pile)].get_child(0).name=="aqua")
	var previous_balance: int=s.coins
	var amount: int=s.field_mouse.drops[pile].coin
	click_point(ui.loot.boxes[pile].get_center())
	await wait_for(func():return s.coins==previous_balance+amount and ui.hud.gains.money_gain==amount,"拾取 AQUA 并显示实收")
	await shot("wallet-gain")
	var runes := "--runes" in OS.get_cmdline_user_args()
	if runes:
		await gather_runes()
	game.exit_gate()
	await wait_for(func():return game.map_name==town,"返回 "+town)
	if runes:
		if job!=90:
			await check_board(ui)
		await check_runes(ui)
	elif job==90:
		await check_town_merchants(ui)
		ui.menu("背包")
		await get_tree().process_frame
		assert(s.sized_bag and s.satchel.anchored and not s.satchel.can_convert())
		await shot("converted")
		ui.close()
	else:
		await check_shopping(ui)
		await check_vault(ui)
	await relog()
	await wait_for(func():return game.map_name==town and panel.equipped.get(4)==worn,"保留装备和地图")
	if job==90 and not runes:
		await wait_for(func():return s.sized_bag and s.bag_layout!=null,"保留多格行囊")
	await wait_for(func():return s.map_view.bell.ready and not s.collecting_people and not s.cells.is_empty(),"记录关服前状态")
	if runes:
		if job!=90:
			await wait_for(func():return s.field_mouse.books&2,"重新进入后已持有第二本技能书")
			assert("已领取" not in s.field_mouse.tip)
		var first: int = {1:2000033,2:2000035,3:2000031,4:2000035,5:2000031,6:2000035,90:2000033}[job]
		await wait_for(func():return socketed("r1",first) and socketed("r2",first+1),"重登保留双孔刻纹")
	finish_snapshot()

func finish_snapshot() -> void:
	var save_file := FileAccess.open(signature_path,FileAccess.WRITE)
	if not save_file:
		push_error("无法记录临时验证数据")
		get_tree().quit(1)
		return
	save_file.store_string(save_signature())
	save_file.close()
	print("3D ONLINE PASS")
	get_tree().quit()

# Run against an empty test account on a disposable server.
func check_legend(gate) -> void:
	reveal_hero(gate)
	assert(s.job_pick.item_count==10)
	gate.cards[job].pressed.emit()
	gate.submit()
	await wait_for(func():return s.roster.size()==1,"英灵创角")
	var id:int=gate.LEGENDS[job]
	assert(gate.RoleArt.portrait(job).get_size()==Vector2(704,1152))
	assert(s.roster[0].legend==id and s.roster[0].level==1 and s.roster[0].sized)
	s.roster_list.select(0)
	gate.submit()
	await check_arrival()
	await wait_for(func():return game.active and s.live_legend==id and not s.collecting_people,"英灵进入地图")
	await get_tree().process_frame
	assert(s.live_job==gate.BASE[job] and s.live_sex==2 and s.sized_bag)
	if id!=16:
		var avatar=game.live_avatar()
		assert(avatar.get_meta("regalia")==id and avatar.motion.legend_id==id)
		assert(avatar.skeleton.get_bone_count()==26 and avatar.main_hand.visible)
		assert(avatar.hand==avatar.skeleton.find_bone("Hand_L" if id==38 else "Hand_R"))
	if id in [16,35]:
		var fx=preload("res://assets/release.gd").new()
		game.effects.add_child(fx)
		fx.setup(Vector3.ZERO,Vector3(1,0,2),s.live_job,9007 if id==16 else 207)
	if id==38:
		preload("res://assets/legend_fx.gd").revive(game.effects,Vector3.ZERO)
	await get_tree().process_frame
	assert(s.main_tpl=={16:1001001,35:1003001,38:1004001,39:1004001}[id])
	var lookup=s.Satchel
	lookup.load_catalog()
	var outfits:={}
	var sources:=0
	var foe:=Node3D.new()
	add_child(foe)
	for tpl in lookup.catalog:
		var row:Dictionary=lookup.catalog[tpl]
		if row.get("outfit",0):
			outfits[row.outfit]=int(outfits.get(row.outfit,0))+1
		if row.has("source"):
			sources+=1
			var hit:=Node3D.new()
			foe.add_child(hit)
			preload("res://assets/relic_arms.gd").wear(hit,{"name":row.source,"wind":4},lookup)
			assert(hit.has_node("CarriedRelic"))
	assert(sources==12 and outfits.size()==76)
	var loot=preload("res://assets/ground_loot.gd")
	var steel:MeshInstance3D=loot.make(1101020,lookup.template(1101020))
	var rose:MeshInstance3D=loot.make(1106020,lookup.template(1106020))
	foe.add_child(steel)
	foe.add_child(rose)
	assert(steel.mesh==rose.mesh and steel.material_override!=rose.material_override)
	assert(lookup.template(1101020).tint!=lookup.template(1106020).tint)
	for count in outfits.values():
		assert(count==5)
	s._push_panel("背包")
	await get_tree().process_frame
	var tip:String=s.satchel.gear_tip({"tpl":1101020,"qty":1,"grade":1,"traits":9,"box":1,"slot":0,"dur":1000,"max_dur":1000,"bound":0,"plus":0})
	assert("全套" in tip and "力量" in tip and "吸血" in tip)
	var robe={"tpl":1171180,"qty":1,"grade":7,"box":1,"slot":0,"dur":1000,"max_dur":1000,"bound":0,"plus":0}
	var label:String=s.satchel.gear_tip(robe)
	assert("女神官" in label and "潮汐回响" in label and "卓越 / 传说" in label)
	assert(lookup.may_store(robe,true))
	robe.grade=6
	assert(not lookup.may_store(robe,false))
	robe.tpl=1090001
	robe.grade=5
	assert("亡灵一闪" in s.satchel.gear_tip(robe) and lookup.may_store(robe,true))
	s._push_panel("角色")
	await get_tree().process_frame
	assert("防御成功率" in s.stat_combat.text)
	var starting:Dictionary=s.cells.filter(func(cell):return cell.box==2 and cell.slot==1)[0]
	assert(starting.grade==0 and starting.bound)
	s._unequip_gear(1)
	await wait_for(func():return stored(starting.iid,1) and s.main_tpl==0,"英灵收起主手")
	var unequipped:Dictionary=s.cells.filter(func(cell):return cell.iid==starting.iid)[0]
	assert(unequipped.bound)
	s._move_item(2,1,unequipped.slot,2,1)
	await wait_for(func():return stored(starting.iid,2) and s.main_tpl==starting.tpl,"英灵重装主手")
	print("WINDOWS LEGEND PASS ",id," ",s.roster[0].name," ",s.main_tpl," ",s.stat_combat.text)
	get_tree().quit(0)
