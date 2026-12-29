func open_mentor() -> void:
	var ui=game.journey
	await wait_for(func():return ui.options.has("属性重配") and ui.mode=="talk","导师会面")
	ui.options["属性重配"].pressed.emit()
	await wait_for(func():return is_instance_valid(s.mentor) and s.mentor.is_visible_in_tree() and s.mentor.phase==s.mentor.Phase.EDIT,"读取四项历史投入")

func tap_axis(btn: Button) -> void:
	assert(not btn.disabled and btn.is_visible_in_tree())
	point_at(btn.get_global_rect().get_center())
	click_control(btn,btn.size*.5)

func check_mentor(hero: bool) -> void:
	var ui=game.journey
	var bell=s.map_view.bell
	await wait_for(func():return game.active and game.map_name=="royalia" and not s.collecting_people and s.mentor_enabled and game.actors.has("trainer"),"王都导师可见")
	assert(s.char_rev>0 and (s.live_job==90)==hero and s.guard_enabled!=hero)
	assert(ui.contacts().has(bell.MENTOR))
	s.mentor_enabled=false
	assert(not ui.contacts().has(bell.MENTOR))
	s._push_panel("属性重配")
	assert(not is_instance_valid(s.mentor))
	s.mentor_enabled=true
	await shot("mentor-town")
	click_at(bell.MENTOR_CELL)
	await open_mentor()
	var page=s.mentor
	var original: Array=[398,299,199,99] if hero else [40,0,30,20]
	var expected: Array=[398,299,99,199] if hero else [35,5,30,20]
	var free: int=0 if hero else 10
	assert(page.target==original and s.free_points==free and page.confirm.disabled and page.check.disabled)
	if not hero:
		tap_axis(page.stride)
		tap_axis(page.less[0])
		assert(page.remaining()==5 and page.check.disabled)
		tap_axis(page.more[1])
		assert(page.target==expected and page.stock()==0)
		tap_axis(page.check)
		await wait_for(func():return page.phase==page.Phase.REVIEW,"没有露水也可免费预览")
		assert(page.confirm.disabled and s.coins==65000 and s.stat_invested==original)
		await shot("mentor-trial")
		ui.close()
		ui.visit(bell.MENTOR)
		await wait_for(func():return ui.mode=="talk" and ui.options.has("前往药商 · 逆衡露水"),"导师指路")
		ui.options["前往药商 · 逆衡露水"].pressed.emit()
		await wait_for(func():return ui.mode=="talk" and ui.options.has("逆衡露水 · 50,000 AQUA"),"自动寻路至王都药商")
		await shot("mentor-shop")
		ui.options["逆衡露水 · 50,000 AQUA"].pressed.emit()
		await wait_for(func():return s.quote_id>0 and s.trade_object==2000050,"单份露水报价")
		assert(s.trade_cap==1 and s.trade_qty==1 and s.quote_total==50000 and "绑定" in s.trade_button.text)
		for btn in s.trade_steps.values():
			assert(btn.disabled)
		await shot("mentor-offer")
		await click_button(s.trade_button.text)
		await wait_for(func():return s.coins==15000 and not s.trade_kind and not s.collecting_people,"绑定露水入包")
		ui.close()
		ui.visit(4)
		await wait_for(func():return ui.mode=="talk" and ui.options.has("前往导师 · 属性重配"),"药商指路")
		ui.options["前往导师 · 属性重配"].pressed.emit()
		await open_mentor()
		page=s.mentor
	assert(page.stock()==1 and page.target==original)
	var dew: Array=s.cells.filter(func(r):return r.box==1 and r.tpl==2000050)
	assert(dew.size()==1 and s.Satchel.may_store(dew[0],false) and not s.Satchel.may_store(dew[0],true))
	for _count in (3 if hero else 1):
		tap_axis(page.stride)
	for _count in (2 if hero else 1):
		tap_axis(page.less[2 if hero else 0])
	assert(page.check.disabled and page.confirm.disabled)
	for _count in (2 if hero else 1):
		tap_axis(page.more[3 if hero else 1])
	assert(page.target==expected and not page.check.disabled and page.confirm.disabled)
	tap_axis(page.check)
	await wait_for(func():return not page.confirm.disabled,"实测属性投影、绑定材料与确认分离")
	assert(page.effect==([42,32,10,21] if hero else expected))
	assert(page.pending==([356,267,89,178] if hero else [0,0,0,0]))
	var old: int=s.seq
	page.deadline=Time.get_ticks_msec()-1
	page.submit()
	assert(s.seq==old and page.confirm.disabled and page.stock()==1)
	tap_axis(page.check)
	await wait_for(func():return not page.confirm.disabled,"过期后免费重新预览")
	await shot("mentor-hero" if hero else "mentor-review")
	var price: int=s.coins
	var version: int=s.char_rev
	var health: int=s.hp
	var mana: int=s.mp
	old=s.seq
	tap_axis(page.confirm)
	page.submit()
	assert(s.seq==old+1 and page.confirm.disabled)
	await wait_for(func():return page.phase==page.Phase.DONE and not s.collecting_people,"确认仅扣一份，收到四条属性回执")
	assert(page.stock()==0 and s.coins==price and s.char_rev>version and s.stat_invested==expected)
	assert(s.free_points==free and s.hp<=health and s.mp<=mana)
	await shot("mentor-done")
	ui.close()
	ui.visit(bell.MENTOR)
	await open_mentor()
	assert(s.mentor.target==expected and s.mentor.stock()==0)
	ui.close()
	if not hero:
		ui.menu("角色")
		await wait_for(func():return s.free_points==10 and s.stat_invested==expected,"仍可普通加点")
		await click_button("+")
		await click_button("确认")
		await wait_for(func():return s.free_points==9 and s.stat_invested==[36,5,30,20],"重配不吞自由点")
	print("MENTOR PASS ",s.live_job," / free preview / bound / single debit / history preserved")
	get_tree().quit()
