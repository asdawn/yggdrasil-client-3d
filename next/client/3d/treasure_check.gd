extends RefCounted
## Run through the normal board, journal, movement and interaction handlers.
var ui

func choose(prefix: String) -> void:
	for caption in ui.options:
		if caption.begins_with(prefix) and not ui.options[caption].disabled:
			ui.options[caption].pressed.emit()
			return
	push_error("找不到寻宝操作 %s  %s"%[prefix,ui.options.keys()])
	ui.list.get_tree().quit(1)

func run(check) -> void:
	var game = check.game
	var s = check.s
	var q = s.treasure
	ui = game.journey
	var city: int = q.TOWNS.find(check.town)
	var rune: int = [0,2000033,2000031,2000035][city]
	await check.wait_for(func():return q.rev==0 and s.map_view.bell.ready,"读取三城藏宝图记录")
	if check.town=="sylvan":
		ui.visit(5)
		await check.wait_for(func():return ui.options.has("精灵符文合成"),"找到艾露森铁匠")
		choose("精灵符文合成")
		await check.wait_for(func():return s._page_open("精灵符文"),"打开符文合成")
		await check.shot("elven-workshop")
		ui.close()
	ui.visit(6)
	await check.wait_for(func():return ui.mode=="talk" and s.map_view.bell.choice==6,"找到寻宝看板")
	await check.shot("board")
	choose("领取藏宝图")
	await check.wait_for(func():return q.stage==1 and q.city==city,"领取藏宝图")
	var stone: Vector2i = q.site
	var combined: bool = s.rescue.active(city)
	var rescue_start: int = s.rescue.started
	await check.relog()
	await check.wait_for(func():return q.stage==1 and q.site==stone,"重登后碑文位置不变")
	check.press_key(KEY_J)
	await check.wait_for(func():return ui.mode=="任务","J 打开委托清单")
	choose("藏宝图")
	await check.shot("treasure-scroll")
	choose("前往"+s.map_view.TITLE[check.outside])
	await check.wait_for(func():return game.map_name==check.outside and game.treasure_site.visible,"出城寻找石碑")
	ui.toggle_map()
	await check.wait_for(func():return ui.chart.pins.any(func(p):return p.cell==stone and p.action==-5),"藏宝图当前线索")
	if combined:
		await check.wait_for(func():return ui.chart.pins.any(func(p):return p.cell==s.rescue.site and p.action==-4),"囚车与石碑分别标记")
	check.click_control(ui.chart,ui.chart.marker(stone))
	await check.wait_for(func():return q.near(s) and s.map_view.here==q.approach(),"按图导航到石碑")
	await check.shot("stone")
	check.press_key(KEY_E)
	await check.wait_for(func():return q.stage==2 and q.site!=stone,"拓印解锁藏宝地")
	var gems: int = check.stock(2000002)
	var runes: int = check.stock(rune)
	ui.menu("藏宝图")
	await check.shot("treasure-cache")
	choose("前往封印宝箱")
	await check.wait_for(func():return q.near(s) and s.map_view.here==q.approach(),"按图导航到宝箱")
	await check.shot("chest")
	check.click_at(q.site)
	await check.wait_for(func():return q.done==(1<<(city-1)) and q.stage==0 and not game.treasure_site.visible,"开箱移除标记")
	if combined:
		await check.wait_for(func():return s.rescue.started==rescue_start,"开箱不影响公会营救")
	await check.wait_for(func():return check.stock(2000002)==gems+1 and check.stock(rune)==runes+1,"宝石和符文到账")
	await check.relog()
	await check.wait_for(func():return q.done==(1<<(city-1)) and check.stock(2000002)==gems+1 and check.stock(rune)==runes+1,"重登后保留宝物和任务记录")
