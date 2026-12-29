# Both pages start full. The only space made before the second submission
# comes from a real warehouse deposit and a normal locker withdrawal.
func book_at_board(ui, full: bool) -> void:
	await wait_for(func():return not ui.hud.blocked and ui.hud.hunt_hint(2),"猎证可交")
	click_control(ui.hud.strip,ui.hud.slots[2].get_center())
	await wait_for(func():return ui.mode=="任务" and ui.options.has("前往委托看板"),"定位委托看板")
	var notice: String=ui.book_delivery()
	assert(("先腾出" if full else "无需取回") in notice)
	# The previous complete count must survive a packet boundary in a bag refresh.
	var inventory: Array=s.cells
	s.cells=[]
	var partial: String=ui.book_delivery()
	s.cells=inventory
	assert(partial==notice)
	assert(ui.list.get_children().any(func(row):return row is Label and row.text==notice))
	await get_tree().process_frame
	click_control(ui.options["前往委托看板"],Vector2(52,18))
	var submit := "提交猎证，领取第二技能书"
	await wait_for(func():return ui.mode=="talk" and ui.options.has(submit) and not ui.options[submit].disabled,"看板允许提交")
	await get_tree().process_frame
	assert(ui.list.get_children().any(func(row):return row is Label and row.text==notice))
	assert(ui.scroll.scroll_vertical==0 and ui.options[submit].icon is AtlasTexture)
	var map_button: Button=ui.options["领取藏宝图  ·  "+s.treasure.TITLES[1]]
	assert(map_button.icon!=null and map_button.icon==s.Hud.Bronze.icon("藏宝图"))
	for title in ui.options:
		if title.begins_with("前往"):
			assert(ui.options[title].icon!=null and ui.options[title].icon==s.Hud.Bronze.icon("营救"))
	await shot("books-full" if full else "books-ready")
	click_control(ui.options[submit],Vector2(52,18))

# Refresh the open journal as the wagon or escort timer changes. The player
# must be able to keep reading lower rows and reach the next button.
func check_journal_scroll(ui) -> void:
	await wait_for(func():return s.rescue.rev>=0 and s.treasure.rev>=0,"公会营救与藏宝图就绪")
	var original: bool=game.Comfort.large
	for large in [false,true]:
		game.Comfort.large=large
		ui.text_size()
		ui.menu("任务")
		for frame in 3:
			await get_tree().process_frame
		assert(ui.scroll.scroll_vertical==0)
		ui.scroll.scroll_vertical=160
		var at: int=ui.scroll.scroll_vertical
		assert(at>0)
		ui.shown_tasks=[]
		await wait_for(func():return not ui.shown_tasks.is_empty(),"任务动态刷新")
		for frame in 3:
			await get_tree().process_frame
		print("JOURNAL SCROLL large=",large," ",at," -> ",ui.scroll.scroll_vertical)
		assert(ui.scroll.scroll_vertical==at)
		await shot("journal-large" if large else "journal")
		ui.close()
	game.Comfort.large=original
	ui.text_size()

func check_skill_locker() -> void:
	var ui=game.journey
	await wait_for(func():return game.active and not s.collecting_people and s.live_level==9 and s.locker_total==48 and s.map_view.bell.ready,"双满剑士到达看板")
	var f=s.field_mouse
	assert(f.books==1 and f.beasts==10 and f.fangs==5)
	var coins: int=s.coins
	await check_journal_scroll(ui)
	await book_at_board(ui,true)
	await wait_for(func():return game.view.prompt.visible and "再领第二技能书" in game.view.prompt.text,"双满保留领取资格")
	assert(f.books==1 and f.hunt_ready(s.live_job) and stashed(2200012)==0)
	await shot("books-retry")
	ui.menu("背包")
	await get_tree().process_frame
	var bag=s.satchel
	assert(bag.items.size()==48)
	click_control(bag,bag.tab_rect(2,bag.tabs().size()).get_center())
	await wait_for(func():return is_instance_valid(s.vault) and s._at_vault(),"前往仓库腾出格位")
	bag=s.satchel
	await transfer_at(bag,47)
	await wait_for(func():return stored(811047,11) and bag.items.size()==47,"存入个人仓")
	ui.close()
	ui.menu("背包")
	await get_tree().process_frame
	bag=s.satchel
	click_control(bag,bag.tab_rect(4,bag.tabs().size()).get_center())
	await wait_for(func():return bag.page==3 and bag.items.size()==48,"查看暂存")
	var original: int=bag.items[0].iid
	click_control(bag,bag.rect_for(0).get_center(),true)
	await wait_for(func():return stored(original,1) and s.locker_total==47,"取回暂存，行囊重新装满")
	ui.close()
	await book_at_board(ui,false)
	await wait_for(func():return f.books==3 and s.locker_total==48 and stashed(2200012)==1 and not s.collecting_people,"满包领书自动暂存")
	await wait_for(func():return game.view.prompt.visible and "第二技能书已存入背包" in game.view.prompt.text,"告知技能书去向")
	assert(not f.hunt_ready(1) and not (f.learned&2) and stock(2200012)==0 and s.coins==coins)
	await shot("books-received")
	await relog()
	await wait_for(func():return s.field_mouse.books==3 and stashed(2200012)==1,"重登仅保留一本")
	ui.menu("背包")
	await get_tree().process_frame
	bag=s.satchel
	click_control(bag,bag.tab_rect(4,bag.tabs().size()).get_center())
	await wait_for(func():return bag.page==3 and bag.items.size()==48,"重登查看技能书")
	var index: int=bag.items.keys().filter(func(k):return bag.items[k].tpl==2200012).front()
	click_control(bag,bag.rect_for(index).get_center())
	assert(bag.selected==index and bag.items[index].bound and "Lv.10" in bag.stored_book_hint(2200012))
	await shot("books-stashed")
	print("BOOK LOCKER PASS")
	get_tree().quit()
