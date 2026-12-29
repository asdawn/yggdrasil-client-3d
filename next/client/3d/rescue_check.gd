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
	await check.wait_for(func():return q.stage==q.HOME and not game.rescue_site.visible and check.stock(2000051)>charts,"清场获赠藏宝图")
	game.go(Vector2i(3,32))
	await check.wait_for(func():return game.map_name==check.town and game.rescue_site.visible and not game.rescue_site.wagon.visible and (not game.rescue_site.portal or not game.rescue_site.portal.visible),"被救者传送回城")
	await check.relog()
	await check.wait_for(func():return q.stage==q.HOME and check.stock(2000051)>charts,"重登保留赠图和回城结果")
