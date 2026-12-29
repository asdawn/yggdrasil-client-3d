# Synthetic footprints exercise both phases, walls and safety without
# changing the live actors used for the subsequent two-player swap.
class MarkerBoard:
	var field_mouse=preload("res://ui/field_mouse.gd").new()
	var here:=Vector2i(450,32)
	var safe:=false
	var wall:=Vector2i.ZERO
	func walkable(x: int,y: int) -> bool:
		return Vector2i(x,y)!=wall
	func _player_safe() -> bool:
		return safe

func marker_shapes() -> void:
	var board:=MarkerBoard.new()
	var node:=Node3D.new()
	game.view.add_child(node)
	var m:={"zone":"cave.horn","name":"牛首卫士","wind":32,"aim":board.here,"after":0,
		"kind":"B","elite":true,"move":0,"x":452,"y":32,"hp":100,"max":100}
	var fx=game.effects
	assert(fx.warning(node,m,board)==32)
	board.here=m.aim+Vector2i.DOWN
	assert(fx.warning(node,m,board)==0)
	m.wind=0
	assert(fx.warning(node,m,board)==0 and not node.get_node("Tell").visible)
	m.wind=26
	m.after=27
	m.hp=40
	for offset in [Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.ZERO]:
		board.here=m.aim+offset
		assert(fx.warning(node,m,board)==26)
	board.here=m.aim+Vector2i.ONE
	assert(fx.warning(node,m,board)==0)
	board.here=m.aim
	board.safe=true
	assert(fx.warning(node,m,board)==0)
	board.safe=false
	board.wall=Vector2i(451,32)
	assert(fx.warning(node,m,board)==0 and not node.get_node("Tell").get_child(1).visible)
	board.wall=Vector2i.ZERO
	m.zone="frostvalley.grotto"
	m.name="冰晶女王"
	m.kind="R"
	m.move=9
	m.hp=100
	m.wind=32
	m.after=0
	assert(fx.warning(node,m,board)==32)
	m.hp=30
	m.wind=22
	assert(fx.warning(node,m,board)==32)
	m.wind=0
	assert(fx.warning(node,m,board)==0)
	m.wind=26
	assert(fx.warning(node,m,board)==26)
	board.here=m.aim+Vector2i.UP
	assert(fx.warning(node,m,board)==0)
	node.free()
	print("SHAPES PASS single, cross, wall, camp, meteor and mid-cast phase change")

func queen(client) -> Dictionary:
	for m in client.shell.map_view.mobs:
		if m.name=="冰晶女王":
			return m
	return {}

func locked(client) -> bool:
	var boss:=queen(client)
	if boss.is_empty() or boss.wind<12:
		return false
	var foe=client.actors.get("m"+str(boss.eid))
	if not foe:
		return false
	var tell=foe.get_node_or_null("Tell")
	return tell and tell.visible and tell.get_child(1).visible

func start_boss_pair() -> void:
	peer = load("res://online.tscn").instantiate()
	peer.set_meta("peer_test",true)
	var viewport:=SubViewport.new()
	viewport.size=Vector2i(1280,720)
	viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	get_tree().root.add_child(viewport)
	viewport.add_child(peer)
	peer.set_process_unhandled_input(false)
	var other=peer.shell
	var gate=other.entrance
	gate.secondary.pressed.emit()
	other.login_edit.text="bossally"
	other.pass_edit.text="temporary"
	gate.confirm.text=other.pass_edit.text
	gate.submit()
	await wait_for(func():return other.roster_received,"注册第二玩家")
	gate.secondary.pressed.emit()
	gate.cards[1].pressed.emit()
	other.name_edit.text="同伴"
	gate.submit()
	await wait_for(func():return other.roster.size()==1,"创建第二玩家")
	print("SEED ALLY")
	await wait_for(func():return FileAccess.file_exists("res://ally.txt"),"双人出生位置就绪")
	other.roster_list.select(0)
	gate.submit()
	s.roster_list.select(0)
	s.entrance.submit()
	await wait_for(func():return game.active and peer.active and not s.collecting_people and not other.collecting_people,"两人进入冰晶女王区域")
	game.view.camera.current=true

func check_divine_party() -> void:
	await start_boss_pair()
	var other=peer.shell
	var ui=game.journey
	var hud=ui.hud
	var f=s.field_mouse
	await wait_for(func():return s.formation.candidates.has(other.live_cid) and hud.slots.has(6) and not queen(game).is_empty(),"神官与队友相遇")
	assert(s.live_job==4 and f.divine_enabled and f.learned==63 and f.charge==0)
	ui.menu("队伍")
	ui.options["创建队伍"].pressed.emit()
	await wait_for(func():return ui.options.has("邀请  同伴"),"神官建立队伍")
	ui.options["邀请  同伴"].pressed.emit()
	await wait_for(func():return other.invite_party!=0,"同伴收到邀请")
	peer.journey.menu("队伍")
	peer.journey.options["接受邀请"].pressed.emit()
	await wait_for(func():return s.party_id and other.party_id==s.party_id and s.formation.vitals.has(other.live_cid),"队友生命同步")
	ui.close()
	await wait_for(func():return hud.roster.visible and hud.blessing_range(s.map_view.here,s.people_rows,other.live_cid)=="可支援","队友在支援范围")
	await wait_for(func():return "支援范围" in hud.roster.tooltip_text,"神官队伍提示")
	var chart=ui.chart
	assert(not chart.support_box().has_area())
	click_control(chart,Vector2(32,17))
	await wait_for(func():return chart.expanded and chart.support_box().has_point(chart.marker(other.map_view.here)),"支援框覆盖同伴")
	await shot("divine-map")
	click_control(chart,Vector2(32,17))
	await wait_for(func():return not chart.expanded and not ui.modal() and hud.strip.is_visible_in_tree() and not hud.blocked,"收起支援地图并恢复技能栏")
	var id: int=queen(game).eid
	var hits: Array[int]=[]
	var refused: Array[int]=[]
	var points: Array[int]=[]
	s.hit_confirmed.connect(func(eid,damage,_crit,skill,_seq):
		if eid==id and damage>0 and skill>=401 and skill<=406:
			hits.append(skill))
	s.range_rejected.connect(func(seq):refused.append(seq))
	for no in [3,2,1,5,4,6]:
		await wait_for(func():return f.cooldown_left()==0 and not queen(game).is_empty(),"神官技能就绪 "+str(no))
		await get_tree().process_frame
		click_control(hud.strip,hud.slots[no].get_center())
		assert(f.bound==no)
		if no==6:
			assert(f.charge==5 and "+30%" in hud.meter.tooltip_text and "回复 12%" in hud.meter.tooltip_text)
		if no in [3,6]:
			point_at(hud.strip.position+hud.slots[no].get_center())
			await shot("divine-water" if no==3 else "divine-full")
		var prev:=hits.size()
		var saved: int=f.charge
		var life: int=other.hp
		var count:=2 if no==3 else 1
		for attempt in 4:
			await wait_for(func():return combo_target(id)!=Vector2.ZERO,"选中女王")
			var point:=combo_target(id)
			var before: int=s.action_seq
			point_at(point)
			click_point(point,true)
			await wait_for(func():return (hits.size()>=prev+count and f.cooldown_left()>0) or (s.action_seq>before and s.action_seq in refused and f.mode==""),"结算 "+f.skill_name(4))
			if hits.size()==prev+count:
				break
			assert(attempt<3 and hits.size()==prev and f.charge==saved and f.cooldown_left()==0)
			await get_tree().create_timer(.2).timeout
		var expected:=0 if no==6 else saved+1
		await wait_for(func():return f.charge==expected,"圣能 "+str(expected))
		points.append(f.charge)
		print("DIVINE CAST ",no," points ",points," self ",s.hp," shield ",f.barrier," peer ",life," -> ",other.hp," shield ",other.field_mouse.barrier," distance ",s._cheb(s.map_view.here,other.map_view.here))
		if no==3:
			await wait_for(func():return other.hp>life,"净水为队友恢复生命")
		if no==2:
			await wait_for(func():return f.barrier>0 and other.field_mouse.barrier>0,"契约双端护盾")
			await shot("divine-guard")
		if no==6:
			await wait_for(func():return other.hp>life and "回复 2%" in hud.meter.tooltip_text,"祝福回血后预览回到零格")
			await shot("divine-spent")
	assert(points==[1,2,3,4,5,0] and hits==[403,403,402,401,405,404,406])
	print("DIVINE PARTY PASS ",points," / ",hits)
	get_tree().quit()

func check_world_boss() -> void:
	await start_boss_pair()
	marker_shapes()
	await wait_for(func():return locked(game) and locked(peer),"两台客户端同时看到锁定")
	var boss:=queen(game)
	var aim: Vector2i=boss.aim
	var victim=peer if aim==peer.shell.map_view.here else game
	var partner=game if victim==peer else peer
	var start: Vector2i=partner.shell.map_view.here
	var key: String="m"+str(boss.eid)
	var warning=victim.journey.hud.threat
	print("MARKER ",boss.wind," ",aim," ",warning," / ",partner.journey.hud.threat)
	assert(aim==victim.shell.map_view.here and start!=aim and boss.move==9)
	assert(warning.get("eid",0)==boss.eid and warning.duration==32 and partner.journey.hud.threat.is_empty())
	for client in [victim,partner]:
		var tell=client.actors[key].get_node("Tell")
		assert(tell.visible and tell.get_child(1).visible)
		assert(tell.global_position.is_equal_approx(Vector3(aim.x+.5,.08,-aim.y-.5)))
	if victim==game:
		await shot("boss-locked")
	var life: int=partner.shell.hp
	victim.go(start)
	partner.go(aim)
	await wait_for(func():return victim.shell.map_view.here==start and partner.shell.map_view.here==aim and partner.journey.hud.threat.get("eid",0)==boss.eid and victim.journey.hud.threat.is_empty(),"换位后仅红格内玩家警示")
	assert(queen(game).aim==aim and queen(peer).aim==aim)
	if partner==game:
		await shot("boss-swapped")
	await wait_for(func():return queen(game).get("wind",-1)==0 and partner.shell.hp<life and partner.journey.hud.threat.is_empty(),"原红格在换位后命中并清除警示")
	assert(not partner.actors[key].get_node("Tell").visible)
	var ui=game.journey
	ui.toggle_map()
	var chart=ui.chart
	var spawn:=Vector2i(452,32)
	var pin: Dictionary=chart.near_pin(chart.marker(spawn))
	assert(pin.get("title")=="冰晶女王" and pin.action==chart.HUNT)
	if s.respawn_enabled:
		for client in [game,peer]:
			var c=client.shell.map_view
			assert(c.mob_zone=="frostvalley.grotto" and c.respawns.has(boss.eid))
			assert(c.respawns[boss.eid].state==1 and c.respawns[boss.eid].pos==spawn)
		assert("存活" in pin.caption and "存活" in pin.detail)
		print("RESPAWN LIVE PASS ",pin.caption," ",spawn)
	await shot("boss-route")
	click_control(chart,chart.marker(spawn))
	assert(not chart.expanded)
	await wait_for(func():return s.map_view.here==Vector2i(448,32),"点击女王真坐标后在西侧四格停步")
	await get_tree().create_timer(.45).timeout
	assert(s.map_view.here==Vector2i(448,32))
	for page in ["目的地","任务"]:
		game.go(Vector2i(450,32))
		await wait_for(func():return s.map_view.here==Vector2i(450,32),"再次走近刷新点")
		ui.menu(page)
		for frame in 3:
			await get_tree().process_frame
		var title: String=ui.options.keys().filter(func(k):return "冰晶女王" in k).front()
		ui.scroll.ensure_control_visible(ui.options[title])
		await get_tree().process_frame
		if page=="任务":
			if s.respawn_enabled:
				assert("冰晶女王  ·  存活" in ui.respawn_label.text)
			await shot("boss-journal")
		click_control(ui.options[title],ui.options[title].size*.5)
		await wait_for(func():return s.map_view.here==Vector2i(448,32) and not ui.modal(),page+"点击女王在西侧四格停步")
	print("BOSS MARKER PASS ",aim," ",life," -> ",partner.shell.hp)
	get_tree().quit()
