# Disposable mage provided by verify_climb.py. Enter via the actual task
# panel, leave loot on the floor, then collect it through the 3D labels.
func choose_task(title: String) -> void:
	var ui=game.journey
	ui.menu("任务")
	await wait_for(func():return ui.options.has(title),title)
	await get_tree().process_frame
	ui.scroll.ensure_control_visible(ui.options[title])
	await get_tree().process_frame
	# The first journal snapshot can replace the task list while it scrolls.
	var button=ui.options[title]
	click_control(button,button.size*.5)
	await wait_for(func():return not ui.modal(),"确认 "+title)

func remember_drops(f, saved: Dictionary) -> void:
	for id in f.drops:
		saved[id]=f.drops[id].duplicate()

func clear_corridor(c, f, saved: Dictionary) -> void:
	await wait_for(func():return c.mobs.size()>=10,"白骨长廊九名守卫与层主")
	var enemies=c.mobs.filter(func(m):return not m.elite)
	enemies.sort_custom(func(l,r):return l.eid<r.eid)
	assert(enemies.size()==9 and c.maze_theme==7)
	# Spawn order follows the rows of 白骨长廊. Sweep the west aisle
	# first, then the upper bridge and east side before ground items expire.
	for index in [4,6,7,2,0,1,3,5,8]:
		var mob=enemies[index]
		f.start(s,"attack",mob.eid,Vector2i(mob.x,mob.y))
		await wait_for(func():return not c.mobs.any(func(m):return m.eid==mob.eid),"击败守卫 %s"%index)
		await wait_for(func():return f.drops.keys().any(func(id):return not saved.has(id)),"记录守卫掉落")
		remember_drops(f,saved)

func check_maze(dense: bool) -> void:
	var site:=Vector2i(30,32)
	var c=s.map_view
	var ui=game.journey
	await wait_for(func():return game.active and game.map_name=="grassland" and c.portals.has(site) and c.bell.ready and not s.collecting_people,"恢复迷宫入口")
	var f=s.field_mouse
	var origin: int=s.move_origin
	await choose_task(c.portals[site]+"    (30, 32)")
	var saved:={}
	var floors:=1 if dense else 2
	for floor_no in range(1,floors+1):
		await wait_for(func():return c.maze_floor==floor_no and game.maze_floor==floor_no,"进入迷宫第 %d 层"%floor_no)
		assert(is_same(f,s.field_mouse))
		if origin:
			assert(s.move_origin>0 and s.move_origin!=origin)
			print("MAZE ORIGIN ",origin," -> ",s.move_origin)
		origin=s.move_origin
		if dense:
			await clear_corridor(c,f,saved)
		await choose_task("前往首领所在区域")
		await wait_for(func():return s._cheb(c.here,c.MAZE_GOAL)<=3 and c.mobs.any(func(m):return m.elite),"抵达层主")
		var boss=c.mobs.filter(func(m):return m.elite).front()
		f.start(s,"attack",boss.eid,Vector2i(boss.x,boss.y))
		var cleared:=2 if floor_no==floors else 1
		await wait_for(func():return c.maze_state==cleared and c.portals.has(c.MAZE_GOAL),"击败层主并开启传送")
		await wait_for(func():return f.drops.keys().any(func(id):return not saved.has(id)),"保留本层战利品")
		remember_drops(f,saved)
		if not dense and floor_no==1:
			# A replayed character selection is a refresh, even inside an instance.
			var seq: int=s.action_seq
			assert(seq>0)
			var snapshot:={"received":false}
			s.equipment_ready.connect(func():snapshot.received=true,CONNECT_ONE_SHOT)
			s.enter_cid=s.live_cid
			s._send_select(s.live_cid,0)
			await wait_for(func():return s.enter_cid==0 and snapshot.received and not s.collecting_people,"原地重复选角")
			assert(s.action_seq==seq and is_same(f,s.field_mouse) and c.maze_floor==1)
			assert(s.move_origin==origin)
		await choose_task(c.portals[c.MAZE_GOAL])
	await wait_for(func():return c.maze_state==3 and c.mobs.any(func(m):return m.name=="迷宫之主"),"召唤迷宫之主")
	var lord=c.mobs.filter(func(m):return m.name=="迷宫之主").front()
	f.start(s,"attack",lord.eid,Vector2i(lord.x,lord.y))
	await wait_for(func():return game.map_name=="grassland" and c.maze_floor==0 and c.here==site and not c.portals.has(site),"击败迷宫之主，入口消失")
	if origin:
		assert(s.move_origin>0 and s.move_origin!=origin)
		print("MAZE EXIT ORIGIN ",origin," -> ",s.move_origin)
	await wait_for(func():return not f.drops.is_empty() and not ui.hud.blocked,"返回野外接收掉落")
	if "--check-auto-loot" in OS.get_cmdline_user_args():
		await check_auto_room(ui,f)
		return
	if dense:
		for large in [false,true]:
			if game.Comfort.large!=large:
				ui.menu("大字显示")
			var font:=19 if large else 15
			# A replacement page can arrive between layout and this frame.
			# Equal counts alone don't guarantee we're checking the same IDs.
			await wait_for(func():return f.drops.size()==12 and ui.loot.boxes.size()==12 and ui.loot.boxes.has_all(f.drops.keys()) and ui.loot.font_px==font,"同步十二件拾取标签与地面编号 · %dpx"%font)
			for id in f.drops:
				var rect: Rect2=ui.loot.boxes[id]
				var part=game.actors["d"+str(id)].get_child(0)
				assert(not part.get_parent().has_node("Tag"))
				var row: Dictionary=f.drops[id]
				var expected: String="%d AQUA"%row.coin if row.coin else s.Satchel.template(row.tpl).get("name","物品")
				assert(row.title==expected and expected in ui.loot.titles[id])
				assert(part.has_meta("scatter") and ui.loot.anchors.has(id))
				assert(part.name==("aqua" if f.drops[id].coin else "Loot_"+game.GroundLoot.shape(f.drops[id].tpl)))
				var anchor: Vector2=ui.loot.anchors[id]
				var target: String=game.actor_at(anchor)
				assert(target=="d"+str(id),"Drop %s at %s slot %s selected '%s'"%[id,anchor,row.get("slot"),target])
				assert(ui.loot.hit(rect.get_center())==id and not ui.hud.captures(rect.get_center()))
				assert(not ui.loot.player_box.intersects(rect))
				for other in f.drops:
					assert(id==other or not rect.intersects(ui.loot.boxes[other]))
	var seen:={}
	for turn in 48:
		await get_tree().create_timer(.18).timeout
		if f.drops.is_empty():
			break
		var id=f.drops.keys().front()
		var reward: Dictionary=f.drops[id]
		assert(reward.at==site and not seen.has(id))
		if saved.has(id):
			assert(saved[id].tpl==reward.tpl and saved[id].coin==reward.coin)
			assert(saved[id].grade==reward.grade and saved[id].plus==reward.plus)
		seen[id]=true
		await wait_for(func():return ui.loot.boxes.has(id),"战利品名牌 %s"%id)
		var point: Vector2=ui.loot.boxes[id].get_center()
		if dense and turn==0:
			point=ui.loot.anchors[id]
			assert(game.actor_at(point)=="d"+str(id) and ui.loot.hit(point)<0)
			print("GROUND MODEL PASS 12 anchors / normal and large / direct click")
		point_at(point)
		await wait_for(func():return game.field_cursor.current=="拾取","手形指针")
		assert(ui.loot.hit(point)==id or (dense and turn==0 and game.actor_at(point)=="d"+str(id)))
		var old: int=s.coins
		var count: int=stock(reward.tpl)
		click_point(point)
		await wait_for(func():return not f.drops.has(id),"手动拾取 %s"%id)
		if reward.coin:
			await wait_for(func():return s.coins==old+reward.coin,"货币仅入账一次")
		else:
			await wait_for(func():return stock(reward.tpl)==count+1,"背包确认物品")
	assert(f.drops.is_empty() and saved.size()>1 and seen.size()>saved.size())
	if dense:
		assert(saved.size()>=10 and seen.size()>12)
	for id in saved:
		assert(seen.has(id))
	print("EVACUATED ",saved.size()," floor drops / ",seen.size()," total")
	print("DENSE LOOT PASS" if dense else "MAZE LOOT PASS")
	get_tree().quit()

func check_auto_room(ui,f) -> void:
	await wait_for(func():return ui.supply[0]==48 and s.locker_total==48,"确认行囊与暂存各 48 件")
	var items: Array=f.drops.keys().filter(func(id):return not f.drops[id].coin)
	assert(not items.is_empty())
	var before: Dictionary=f.drops.duplicate(true)
	var policy=ui.pickup
	policy.automatic=3
	await wait_for(func():return items.all(func(id):return policy.attempted.has(id)) and policy.nearest(s,f.drops)==-1,"自动拾取尝试满包地面件")
	await get_tree().create_timer(.85).timeout
	assert(items.all(func(id):return f.drops.has(id) and policy.waiting_for_room.has(id)))
	assert(policy.nearest(s,f.drops)==-1)
	ui.menu("背包")
	await wait_for(func():return s.satchel.items.has(42),"找到可穿戴的戒指")
	await get_tree().process_frame
	click_control(s.satchel,s.satchel.rect_for(42).get_center(),true)
	await wait_for(func():return ui.supply[0]==47 and not s.collecting_people,"右键穿戴空出一格")
	assert(items.all(func(id):return f.drops.has(id) and f.drops[id].rev==before[id].rev))
	ui.close()
	await wait_for(func():return ui.supply[0]==48 and items.any(func(id):return not f.drops.has(id)),"原地自动拾取重新装满行囊")
	assert(s.locker_total==48 and not s.collecting_people)
	assert(items.filter(func(id):return not f.drops.has(id)).size()==1)
	var next_request: int=policy.next_request
	await get_tree().create_timer(.85).timeout
	assert(policy.next_request==next_request and policy.nearest(s,f.drops)==-1)
	print("AUTO LOOT PASS full / wait / equip / one slot / same ground revision")
	get_tree().quit()
