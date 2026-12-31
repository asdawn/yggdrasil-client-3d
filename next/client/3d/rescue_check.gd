extends RefCounted
## Follow the live public event through a reconnect and the normal attack UI.
func run(check) -> void:
	var game = check.game
	var s = check.s
	var q = s.rescue
	var ui = game.journey
	var city: int = q.TOWNS.find(check.town)
	await check.wait_for(func():return game.active and q.active(city) and s.map_view.bell.ready,"公会营救通报")
	var start: int = q.started
	await check.relog()
	await check.wait_for(func():return q.started==start and q.active(city),"重登仍是同一轮")
	ui.tasks()
	for title in ui.options:
		if title.begins_with("前往"+q.PATIENTS[city]):
			ui.options[title].pressed.emit()
			break
	await check.wait_for(func():return game.map_name==q.FIELDS[city] and game.rescue_site.visible,"囚车出现在城外")
	ui.toggle_map()
	await check.wait_for(func():return ui.chart.pins.any(func(p):return p.cell==q.site and p.action==-4),"地图标出囚车")
	var point: Vector2=ui.chart.marker(q.site)
	assert(ui.chart.area.has_point(point) and ui.chart.near_pin(point).get("action")==-4)
	print("RESCUE PIN ",q.site," @ ",point," scale ",ui.chart.pixels)
	await check.shot("rescue-map")
	check.click_control(ui.chart,ui.chart.marker(q.site))
	assert(not ui.chart.expanded)
	await check.wait_for(func():return q.stage in [q.STOPPED,q.PORTAL] and q.near(s),"抵达被拦下的囚车")
	if q.stage==q.PORTAL:
		await check.wait_for(func():return game.rescue_site.portal and game.rescue_site.portal.visible and game.rescue_site.tag.text.contains("传送阵"),"边缘传送阵显示倒计时")
		var left: int = q.cars[city].seconds
		await check.wait_for(func():return q.cars[city].seconds<left,"倒计时推进")
	assert(game.rescue_site.wheels.size()==4 and game.rescue_site.pieces.size()==7)
	assert(game.rescue_site.wagon.visible and not game.rescue_site.wreath.visible)
	await check.shot("rescue-wagon")
	var charts: int = check.stock(2000051)
	var saved: Vector2i = q.site
	# A starter can be knocked back to camp by four guards. Walk back to
	# the stopped wagon and resume fighting the surviving guards.
	var until := Time.get_ticks_msec()+110000
	var next_drink := 0
	var next_try := 0
	while q.stage in [q.STOPPED,q.PORTAL] and Time.get_ticks_msec()<until:
		assert(q.site==saved)
		var now := Time.get_ticks_msec()
		if s.hp*2<s.max_hp and now>=next_drink:
			s._drink(1)
			next_drink = now+2500
		if now>=next_try:
			if s.map_view.here==Vector2i(8,32):
				game.go(q.approach())
			elif q.near(s) and s.field_mouse.mode!="attack":
				check.press_key(KEY_E)
			elif not q.near(s) and s.field_mouse.mode!="attack":
				game.go(q.approach())
			next_try = now+800
		await game.get_tree().process_frame
	await check.wait_for(func():return q.stage==q.WAITING and q.entitled(city) and game.rescue_site.visible and not game.rescue_site.wagon.visible,"获救者原地等候")
	assert(q.site==saved and check.stock(2000051)==charts)
	await check.shot("rescue-wait")
	assert(game.rescue_site.wreath.visible and game.rescue_site.beacon.visible)
	var sign:Rect2=game.rescue_site.sign_box(game.view.camera)
	assert(sign.has_area())
	for box in ui.loot.boxes.values():
		assert(not sign.intersects(box))
	check.click_point(sign.get_center())
	await check.wait_for(func():return ui.mode=="营救","点击获救者头顶提示")
	ui.close()
	await game.get_tree().process_frame
	await check.relog()
	await check.wait_for(func():return q.stage==q.WAITING and q.entitled(city) and game.rescue_site.visible,"重登仍可交谈")
	var before:int=s.cells.filter(func(h):return h.box==1 and h.grade==4 and h.plus==3).size()
	await check.wait_for(func():return game.view.player.position.distance_to(game.target)<.02 and not ui.hud.blocked and q.near(s),"重登后营救镜头到位")
	await game.get_tree().process_frame
	var aim:Vector2=game.view.camera.unproject_position(game.rescue_site.position+Vector3.UP*1.58)
	check.click_point(aim)
	await check.wait_for(func():return ui.mode=="营救" and ui.options.has("领取谢礼，送她回城"),"与获救者交谈")
	await game.get_tree().process_frame
	await check.shot("rescue-dialogue")
	check.click_point(ui.options["领取谢礼，送她回城"].get_global_rect().get_center())
	await check.wait_for(func():return q.stage==q.HOME and not game.rescue_site.visible and not s.collecting_people and s.cells.filter(func(h):return h.box==1 and h.grade==4 and h.plus==3).size()==before+1,"领取稀有武器后传送回城")
	assert(game.map_name==q.FIELDS[city])
	game.go(Vector2i(3,32))
	await check.wait_for(func():return game.map_name==check.town and game.rescue_site.visible and not game.rescue_site.wagon.visible,"被救者回到城中")
	await check.relog()
	await check.wait_for(func():return q.stage==q.HOME and not q.entitled(city),"重登不再领取")
