	print("SEED CLIMB")
	await wait_for(func():return FileAccess.file_exists("res://ready.txt"),"测试角色就绪")
	gate.switch_account.pressed.emit()
	s.pass_edit.text = "temporary"
	gate.submit()
	await wait_for(func():return s.roster.size()==1,"重新登录")
	if "--check-divine" in OS.get_cmdline_user_args():
		await check_divine_party()
		return
	if "--check-boss" in OS.get_cmdline_user_args():
		await check_world_boss()
		return
	s.roster_list.select(0)
	gate.submit()
	if ["--check-starter","--check-starter-elf","--check-starter-hero"].any(func(arg):return arg in OS.get_cmdline_user_args()):
		await check_starter_supplies()
		print("STARTER SUPPLIES PASS ",job," ",town)
		get_tree().quit()
		return
	if "--check-mentor" in OS.get_cmdline_user_args() or "--check-mentor-hero" in OS.get_cmdline_user_args():
		await check_mentor("--check-mentor-hero" in OS.get_cmdline_user_args())
		return
	if "--check-harmony" in OS.get_cmdline_user_args() or "--check-harmony-hero" in OS.get_cmdline_user_args():
		await check_harmony("--check-harmony-hero" in OS.get_cmdline_user_args())
		return
	if "--check-guard-exchange" in OS.get_cmdline_user_args() or "--check-guard-exchange-hero" in OS.get_cmdline_user_args():
		await check_harmony("--check-guard-exchange-hero" in OS.get_cmdline_user_args(),true)
		return
	if "--check-pattern" in OS.get_cmdline_user_args() or "--check-pattern-hero" in OS.get_cmdline_user_args():
		await check_patterns("--check-pattern-hero" in OS.get_cmdline_user_args())
		return
	if "--check-rune-stacks" in OS.get_cmdline_user_args():
		await check_rune_stacks()
		return
	if "--check-guard" in OS.get_cmdline_user_args():
		await check_guard_forge()
		return
	if "--check-guard-salvage" in OS.get_cmdline_user_args():
		await check_guard_salvage()
		return
	if "--check-feather" in OS.get_cmdline_user_args():
		await check_feather_forge()
		return
	if "--check-slip" in OS.get_cmdline_user_args() or "--check-slip-hit" in OS.get_cmdline_user_args():
		await check_slip("--check-slip-hit" in OS.get_cmdline_user_args())
		return
	if "--check-hero-return" in OS.get_cmdline_user_args():
		await check_slip(false,true,true)
		return
	if "--check-hero-step" in OS.get_cmdline_user_args() or "--check-hero-step-hit" in OS.get_cmdline_user_args():
		await check_slip("--check-hero-step-hit" in OS.get_cmdline_user_args(),true)
		return
	if "--check-combo" in OS.get_cmdline_user_args():
		await check_combo_cast()
		return
	if "--check-weapon-wait" in OS.get_cmdline_user_args():
		await check_weapon_wait()
		return
	if "--check-focus" in OS.get_cmdline_user_args():
		await check_focus_shot()
		return
	if "--check-windstep" in OS.get_cmdline_user_args():
		await check_windstep()
		return
	if OS.get_cmdline_user_args().has("--check-leap") or OS.get_cmdline_user_args().has("--check-meteor") or OS.get_cmdline_user_args().has("--check-recovery"):
		await check_leap()
		return
	if "--check-books" in OS.get_cmdline_user_args():
		await check_skill_locker()
		return
	if "--check-field-guard" in OS.get_cmdline_user_args():
		await check_field_guard()
		return
	if "--check-offhand" in OS.get_cmdline_user_args():
		await check_offhand()
		return
	if "--check-sales" in OS.get_cmdline_user_args():
		await check_field_sales()
		print("FIELD SALES PASS")
		get_tree().quit()
		return
	if "--check-accessories" in OS.get_cmdline_user_args():
		await check_accessories()
		print("ACCESSORIES PASS")
		get_tree().quit()
		return
	if "--check-spine" in OS.get_cmdline_user_args():
		await check_spine()
		return
	if "--check-bound-vault" in OS.get_cmdline_user_args():
		await check_bound_vault()
		return
	if "--check-vault" in OS.get_cmdline_user_args():
		await check_vault_stacks()
		return
	var dense: bool="--check-drops" in OS.get_cmdline_user_args()
	if dense or "--check-maze" in OS.get_cmdline_user_args() or "--check-auto-loot" in OS.get_cmdline_user_args():
		await check_maze(dense)
		return
	await wait_for(func():return game.active and game.map_name=="tower" and not s.collecting_people,"进入营地")
	var c = s.map_view
	var ui = game.journey
	if "--check-rings" in OS.get_cmdline_user_args():
		await check_rings(ui)
		print("RINGS PASS")
		get_tree().quit()
		return
	var medicine = Timer.new()
	add_child(medicine)
	medicine.timeout.connect(func():
		if s.hp*10 < s.max_hp*7:
			s._drink(1))
	medicine.start(1.0)
	if "--check-hazard" in OS.get_cmdline_user_args():
		await check_tower_hazards(ui,c)
		return
	var full: bool="--full-bag" in OS.get_cmdline_user_args()
	assert(s.live_level==200)
	if full:
		await wait_for(func():return s.cells.filter(func(row):return row.box==1).size()==48,"背包全满")
	var rewards = stock(2000003)
	var prize = stock(2000011)
	ui.tower_go()
	for floor_no in range(1,11):
		await wait_for(func():return c.tower_floor==floor_no and game.floor_number==floor_no,"到达 %d 层"%floor_no)
		ui.tower_go()
		await wait_for(func():return c.tower_ready,"整备")
		if floor_no<5:
			assert(c.tower_remaining()==0)
		for i in c.tower_data().points.size():
			ui.tower_go()
			await wait_for(func():return c.tower_seal>i,"机关 %d"%i)
		assert(c.tower_remaining()==0)
		while c.tower_foes>0:
			await wait_for(func():return not c.mobs.is_empty(),"等候波次")
			var mob = nearest()
			s.field_mouse.start(s,"attack",mob.eid,Vector2i(mob.x,mob.y))
			await wait_for(func():return c.tower_floor==floor_no and not c.mobs.any(func(m):return m.eid==mob.eid),"清怪 "+str(mob.name))
		ui.tower_go()
		# This fixture starts at the level cap in a fresh world. Check the
		# complete first-clear line even if a second receipt shares the HUD.
		var receipt: String="高塔  第 %d 层首通，已满级，本层无经验。"%floor_no
		if floor_no in [3,6,9,10]:
			var item: String = "卫队图样" if floor_no==10 else "谐音碎片"
			var where: String = "已存入背包 → 暂存" if full else "已收入背包"
			receipt+="%s ×1 %s。"%[item,where]
		await wait_for(func():return game.view.prompt.visible and receipt in game.view.prompt.text.split("\n"),receipt)
		if floor_no in [3,6,9,10]:
			await wait_for(func():return tower_delivery(floor_no,full,rewards,prize),"第 %d 层背包与暂存实收"%floor_no)
	await wait_for(func():return c.tower_floor==0 and game.floor_number==0 and c.tower_checkpoint==10,"通关返回营地")
	if full:
		await wait_for(func():return stashed(2000003)==3 and stashed(2000011)==1,"四次奖励均已暂存")
		assert(stock(2000003)==rewards and stock(2000011)==prize)
	else:
		await wait_for(func():return stock(2000003)==rewards+3 and stock(2000011)==prize+1,"四次奖励")
	ui.tower_go(12)
	await wait_for(func():return c.tower_floor==10 and game.floor_number==10,"续打第十层")
	ui.tower_go(11)
	await wait_for(func():return c.tower_floor==0,"撤回营地")
	print("CLIMB PASS ", "locker" if full else "bag")
	get_tree().quit()

func tower_delivery(floor_no: int,full: bool,rewards: int,prize: int) -> bool:
	if s.collecting_people:
		return false
	var shards:=floori(floor_no/3.0)
	var pattern:=int(floor_no==10)
	if full:
		return stock(2000003)==rewards and stock(2000011)==prize and stashed(2000003)==shards and stashed(2000011)==pattern
	return stock(2000003)==rewards+shards and stock(2000011)==prize+pattern and stashed(2000003)==0 and stashed(2000011)==0

func pulse_imminent(c) -> bool:
	var ms: int=c.tower_remaining()
	return ms>0 and ms<=3000

# Start at the ordinary floor-seven checkpoint. Wait through a pulse on
# each side of the platform boundary before suppressing the mechanism.
func check_tower_hazards(ui,c) -> void:
	assert(c.tower_checkpoint==7 and c.tower_remaining()==0)
	ui.tower_go(12)
	await wait_for(func():return c.tower_floor==7 and game.floor_number==7,"续打风廊")
	assert(c.tower_remaining()==0)
	ui.tower_go()
	await wait_for(func():return c.tower_ready and c.tower_remaining()>0,"震击开始计时")
	assert(c.tower_remaining()<=6000)
	game.go(Vector2i(24,10))
	await wait_for(func():return c.here==Vector2i(24,10) and pulse_imminent(c),"入口第十行安全")
	var hud=ui.hud
	assert(hud.tower_advice()=="入口平台可避震击" and not hud.captures(hud.TOWER_BOX.get_center()))
	assert(hud.TOWER_BOX.end.y<92 and hud.TOWER_BOX.end.x<ui.chart.position.x and hud.TOWER_BOX.position.x>840)
	ui.menu("任务")
	await wait_for(func():return ui.mode=="任务" and hud.blocked,"任务打开时仍可读预警")
	await shot("tower-safe")
	ui.close()
	var initial: int=s.hp
	await wait_for(func():return c.tower_remaining()>6000,"站立不动也同步下一轮震击")
	assert(s.hp==initial)
	var origin: int=s.move_origin
	s.enter_cid=s.live_cid
	s._send_select(s.live_cid,0)
	await wait_for(func():return s.enter_cid==0 and not s.collecting_people,"原地选角刷新机关")
	assert(s.move_origin==origin and c.tower_floor==7 and c.tower_remaining()>0)
	game.go(Vector2i(24,11))
	await wait_for(func():return c.here==Vector2i(24,11) and pulse_imminent(c),"第十一行提示退回入口")
	assert("震击" in hud.tower_advice())
	await shot("tower-shock")
	await wait_for(func():return s.hp<initial and c.tower_remaining()>5000,"第十一行实收震击")
	print("SHOCK HP ",initial," -> ",s.hp)
	for i in c.tower_data().points.size():
		ui.tower_go()
		await wait_for(func():return c.tower_seal>i,"点亮避风台 %d"%i)
	assert(c.tower_deadline==0)
	while c.tower_foes>0:
		await wait_for(func():return not c.mobs.is_empty(),"风廊敌人抵达")
		var mob=nearest()
		s.field_mouse.start(s,"attack",mob.eid,Vector2i(mob.x,mob.y))
		await wait_for(func():return c.tower_floor==7 and not c.mobs.any(func(m):return m.eid==mob.eid),"清怪 "+str(mob.name))
	ui.tower_go()
	await wait_for(func():return c.tower_floor==8 and game.floor_number==8,"进入断援")
	assert(c.tower_deadline==0 and s.move_origin!=origin)
	ui.tower_go()
	await wait_for(func():return c.tower_ready and c.tower_remaining()>8000,"号角十一秒周期")
	game.go(Vector2i(24,11))
	await wait_for(func():return c.here.y==11 and pulse_imminent(c),"增援到来前警示")
	assert("增援" in hud.tower_advice())
	var count: int=c.tower_foes
	var large: bool=game.Comfort.large
	var contrast: bool=game.Comfort.contrast
	game.Comfort.large=true
	game.Comfort.contrast=true
	await shot("tower-horn")
	game.Comfort.large=large
	game.Comfort.contrast=contrast
	await wait_for(func():return c.tower_foes==count+1 and c.tower_remaining()>8000,"号角增援一名")
	print("HORN FOES ",count," -> ",c.tower_foes)
	ui.tower_go(11)
	await wait_for(func():return c.tower_floor==0 and c.tower_deadline==0,"退回营地清除警示")
	print("TOWER HAZARD PASS")
	get_tree().quit()

func check_starter_supplies() -> void:
	await wait_for(func():return game.active and game.map_name==town and s.starter_supplies and not s.collecting_people,"出生城可领补给")
	var ui=game.journey
	var label:="领取补给   小红药 ×5   小蓝药 ×3"
	assert(s.live_job==job and s.live_level==1 and s.live_rank==0 and s.sized_bag==(job!=2))
	assert(ui.supply==[0,0,0] and not ui.modal())
	ui.speak(4)
	assert(ui.options.has("商店") and ui.options.has(label))
	ui.close()
	await get_tree().process_frame
	var bottle: Control=ui.hud.controls["法力药" if job==2 else "生命药"]
	bottle.mouse_entered.emit()
	assert("新手补给" in bottle.tooltip_text)
	click_control(bottle,bottle.size*.5)
	await wait_for(func():return ui.mode=="任务" and ui.options.has(label),"空药瓶点击只打开任务")
	await get_tree().process_frame
	var claim: Button=ui.options[label]
	assert(ui.supply==[0,0,0] and ui.scroll.get_global_rect().encloses(claim.get_global_rect()))
	await shot("starter-offer")
	if job in [2,3]:
		var board: Button=ui.options["前往委托看板"]
		assert(ui.scroll.get_global_rect().encloses(board.get_global_rect()),"看板应在任务首页完整可点 %s / %s"%[board.get_global_rect(),ui.scroll.get_global_rect()])
		var previous_size: bool=game.Comfort.large
		game.Comfort.large=true
		ui.tasks()
		await get_tree().process_frame
		await get_tree().process_frame
		board=ui.options["前往委托看板"]
		assert(ui.scroll.get_global_rect().encloses(board.get_global_rect()),"大字模式看板被裁切 %s / %s"%[board.get_global_rect(),ui.scroll.get_global_rect()])
		await shot("starter-large")
		game.Comfort.large=previous_size
		ui.tasks()
		await get_tree().process_frame
		await get_tree().process_frame
		claim=ui.options[label]
	click_control(claim,claim.size*.5)
	await wait_for(func():return not s.collecting_people and not s.starter_supplies and ui.supply==[2,5,3],"领取绑定补给并刷新快捷栏")
	var potions:={}
	for cell in s.cells:
		if cell.box==s.Satchel.BAG:
			assert(cell.bound==1)
			potions[cell.tpl]=cell.qty
	assert(potions=={2100001:5,2100011:3} and s.live_level==1 and s.live_rank==0)
	assert(ui.bag_usage==("2/40" if s.sized_bag else "2/48"))
	await shot("starter-received")
	ui.tasks()
	assert(not ui.options.has(label))
	ui.speak(4)
	assert(ui.options.has("商店") and not ui.options.has(label))

func check_field_sales() -> void:
	await wait_for(func():return game.active and game.map_name=="royalia" and stored(813000,1),"法师在药商旁持有四件可售物品")
	assert(s.field_sales_enabled)
	# Drink before the trading checks. Town regeneration during a long
	# series of quotes could otherwise fill the character's health.
	await check_potion_picker()
	var coins: int=s.coins
	s._push_panel("商店")
	s._push_panel("背包")
	await get_tree().process_frame
	var goods=s.trade_button.get_parent()
	var tiles: Dictionary=goods.get_meta("potion_tiles")
	assert(tiles.size()==6 and tiles[2100001].text.ends_with("随身 4 瓶"))
	assert(tiles[2100002].text.ends_with("随身 0 瓶") and tiles[2100003].text.ends_with("随身 99 瓶"))
	assert("含绑定 99 瓶" in tiles[2100003].tooltip_text and "含绑定 0 瓶" in tiles[2100001].tooltip_text)
	for tile in tiles.values():
		var dose: Label=tile.get_child(0)
		assert(tile.size.y<68 and tile.size.x<=330,"购药格尺寸 %s，面板 %s"%[tile.size,goods.size])
		assert(tile.get_global_rect().encloses(dose.get_global_rect()),"药效说明超出购药格")
	print("POTION LAYOUT ",tiles[2100001].size," / ",tiles[2100001].get_child(0).size)
	var extra: Array=[{"box":1,"tpl":2100001,"qty":99,"bound":1},{"box":1,"tpl":2100001,"qty":5}]
	for box in [3,11,12]:
		extra.append({"box":box,"tpl":2100001,"qty":10})
	s.Pages.paint_potion_stock(goods,s.cells+extra)
	assert("随身 108 瓶，含绑定 99 瓶" in tiles[2100001].tooltip_text)
	s._sync_bag()
	assert(tiles[2100001].text.ends_with("随身 4 瓶"))
	var bag=s.satchel
	var piece: Dictionary=bag.items[20]
	assert(bag.trading() and not bag.rack.visible and not bag.command(bag.items[1])[1])
	assert(not bag.command(bag.equipped[1])[1] and bag.command(bag.items[21])[1])
	s.field_sales_enabled=false
	assert(not bag.command(piece)[1] and bag.command(bag.items[21])[1])
	s.field_sales_enabled=true
	click_control(bag,bag.rect_for(20).get_center(),true)
	await wait_for(func():return s.quote_id>0 and not s.trade_button.disabled,"按物品版本询价半耐久披风")
	assert(s.trade_sale_rev==11 and s.trade_object==813000 and s.quote_total==622 and s.coins==coins)
	assert(s.trade_cap==1 and "500/1000" in s.trade_qty_label.text and "622 AQUA" in s.trade_button.text)
	await shot("cape-quote")
	# A matching request number alone must never authorize a different revision.
	var stale=s._u32(1,s.live_scene)+s._u8(11,2)+s._q(12,813000)+s._q(14,10)+s._u32(16,1)+s._u32(29,s.trade_req)
	s._on_frame(s.MSG_QUOTE,stale)
	assert(s.quote_id==0 and s.trade_button.disabled and "版本" in s.trade_label.text)
	s._server_confirm()
	assert(s.trade_commit==0 and s.coins==coins and bag.current(piece))
	click_control(bag,bag.rect_for(20).get_center(),true)
	await wait_for(func():return s.quote_id>0,"获取有效披风报价")
	s.trade_sale.rev+=1
	s._server_confirm()
	assert(s.quote_id==0 and s.trade_button.disabled and s.trade_commit==0 and s.coins==coins)
	click_control(bag,bag.rect_for(20).get_center(),true)
	await wait_for(func():return s.quote_id>0,"成交前按最新版本重询")
	click_control(s.trade_button,s.trade_button.size*.5)
	await wait_for(func():return not s.trade_kind and s.coins==coins+622 and not stored(813000,1) and not s.collecting_people,"两栏同开仅卖出指定披风")
	assert(s.satchel==bag and bag.trading() and not bag.items.has(20))
	var sheet=s.trade_button.get_parent()
	var products:=0
	var bow: Button
	for button in sheet.find_children("*","Button",true,false):
		if button.text.begins_with("出售"):
			products+=1
			if "猎弓" in button.text:
				bow=button
	assert(products==3 and bow!=null)
	var scroll=sheet.get_parent()
	scroll.scroll_vertical=9999
	await get_tree().process_frame
	await get_tree().process_frame
	assert(scroll.get_global_rect().encloses(bow.get_global_rect()))
	await shot("shop-resale")
	click_control(bow,bow.size*.5)
	await wait_for(func():return s.quote_id and s.trade_object==813001,"药商列表询价非本职猎弓")
	assert(s.trade_sale_rev==0 and s.quote_total==230)
	click_control(s.trade_button,s.trade_button.size*.5)
	await wait_for(func():return not s.trade_kind and s.coins==coins+852 and not s.collecting_people,"旧协议猎弓成交")
	click_control(bag,bag.rect_for(22).get_center(),true)
	await wait_for(func():return s.quote_id and s.trade_object==813002,"旧协议红药询价")
	assert(s.trade_sale_rev==0 and s.quote_total==25 and s.trade_cap==4)
	click_control(s.trade_steps[1],s.trade_steps[1].size*.5)
	await wait_for(func():return s.quote_id and s.quote_total==50,"卖出两瓶的报价")
	click_control(s.trade_button,s.trade_button.size*.5)
	await wait_for(func():return not s.trade_kind and s.coins==coins+902 and not s.collecting_people and bag.items[22].qty==2,"药品原堆余两瓶")
	assert(bag.items[23].iid==813003 and bag.items[1].qty==99 and bag.items[1].bound)
	tiles=s.trade_button.get_parent().get_meta("potion_tiles")
	assert(tiles[2100001].text.ends_with("随身 2 瓶") and tiles[2100003].text.ends_with("随身 99 瓶"))
	await get_tree().process_frame
	await shot("potion-stock")
	click_control(tiles[2100001],tiles[2100001].size*.5)
	await wait_for(func():return s.quote_id and s.quote_total==100 and s.trade_qty==1,"按随身数量选购小生命药")
	assert(tiles[2100001].text.ends_with("随身 2 瓶") and s.coins==coins+902)
	click_control(s.trade_button,s.trade_button.size*.5)
	await wait_for(func():return not s.trade_kind and s.coins==coins+802 and not s.collecting_people,"买回一瓶药")
	assert(s.trade_button.get_parent().get_meta("potion_tiles")[2100001].text.ends_with("随身 3 瓶"))

func check_potion_picker() -> void:
	var ui=game.journey
	ui.close()
	var hud=ui.hud
	var picker=hud.picker
	var red: Control=hud.controls["生命药"]
	await wait_for(func():return red.is_visible_in_tree() and not hud.blocked and not s.collecting_people and stored(813004,1),"底栏与三档药品就绪")
	assert(s.max_hp-s.hp>800 and stock(2100001)==4 and stock(2100002)==1 and stock(2100003)==99)
	assert(s.Satchel.choose_potion(s.cells,1,s.max_hp-s.hp).tpl==2100003)
	var before: int=s.action_seq
	click_control(red,red.size*.5,true)
	await wait_for(func():return picker.visible and picker.kind==1,"右键查看生命药")
	var blue: Control=hud.controls["法力药"]
	click_control(blue,blue.size*.5,true)
	assert(picker.visible and picker.kind==2)
	click_control(picker,picker.row_rect(1).get_center())
	assert(picker.visible and s.action_seq==before)
	escape()
	assert(not picker.visible and not ui.modal())
	click_control(red,red.size*.5,true)
	assert(picker.visible and picker.kind==1)
	await get_tree().process_frame
	if game.view.prompt.visible:
		assert(not picker.get_global_rect().intersects(game.view.prompt.get_global_rect()))
	await shot("potion-picker")
	var life: int=s.hp
	click_control(picker,picker.row_rect(1).get_center())
	await wait_for(func():return not s.collecting_people and not picker.visible and stock(2100002)==0 and s.hp>=life+800,"指定中瓶，保留小瓶和大瓶")
	assert(stock(2100001)==4 and stock(2100003)==99 and s.field_mouse.potion_left(1)>100)
	click_control(red,red.size*.5,true)
	click_control(picker,picker.row_rect(2).get_center())
	await shot("potion-cooldown")
	assert(picker.visible and stock(2100003)==99 and s.action_seq==before)
	click_control(picker,picker.row_rect(2).get_center(),true)
	assert(not picker.visible)
	print("POTION PICKER PASS right click / mana / escape / missing / exact medium / shared cooldown / no skill")

func check_accessories() -> void:
	await wait_for(func():return game.active and game.map_name=="arcana" and not s.collecting_people and s.max_hp>0,"法师回城")
	assert(s.accessories_enabled)
	game.journey.menu("背包")
	await get_tree().process_frame
	var bag=s.satchel
	var life: int=s.max_hp
	var mana: int=s.max_mp
	var luck: int=s.field_mouse.rune_luck
	var first: Dictionary=bag.items[20]
	assert("生命上限 +25" in bag.equipment_hint(first) and "幸运 +10" in bag.equipment_hint(first))
	assert(bag.can_salvage(first))
	s.accessories_enabled=false
	assert(not bag.can_salvage(first) and "生命上限" not in bag.equipment_hint(first))
	s.accessories_enabled=true
	for index in 2:
		click_control(bag,bag.rect_for(20+index).get_center(),true)
		await wait_for(func():return stored(812000+index,2) and s.max_hp==life+25*(index+1) and s.field_mouse.rune_luck==luck+10*(index+1),"同款戒指逐枚加生命与幸运")
	assert(bag.equipped[8].iid==first.iid and bag.equipped[9].iid==812001)
	assert(not bag.equipped[8].bound and not bag.can_salvage(bag.equipped[8]))
	click_control(bag,bag.rect_for(23).get_center(),true)
	await wait_for(func():return stored(812003,2) and s.max_mp==mana+40 and s.field_mouse.rune_luck==luck+30,"绿纹章加法力和幸运")
	assert("法力上限 +40" in bag.equipment_hint(bag.equipped[10]))
	click_control(bag,bag.rect_for(22).get_center())
	await get_tree().process_frame
	assert(bag.action.text=="替换左戒" and bag.salvage.visible and bag.swap_side.visible)
	var close=bag.action.get_parent().get_meta("close")
	assert(close.get_rect().end.x<=bag.salvage.position.x and bag.salvage.get_rect().end.x<=bag.swap_side.position.x and bag.swap_side.get_rect().end.x<=bag.action.position.x)
	click_control(bag.swap_side,bag.swap_side.size*.5)
	var hint: String=bag.equipment_hint(bag.items[22])
	assert("替换右戒" in hint and "生命上限 +5" in hint and "幸运 -10" in hint,hint)
	await shot("ring-comparison")
	click_control(bag.action,bag.action.size*.5)
	await wait_for(func():return stored(812002,2) and stored(812001,1) and s.max_hp==life+55 and s.field_mouse.rune_luck==luck+20,"替换右戒，左戒不变")
	assert(bag.equipped[8].iid==first.iid and bag.equipped[9].iid==812002)
	var spare: Dictionary=bag.items.values().filter(func(row):return row.iid==812001)[0]
	var powder: int=stock(2000008)
	click_control(bag,bag.rect_for(spare.slot).get_center())
	await shot("ring-powder")
	click_control(bag.salvage,bag.salvage.size*.5)
	await wait_for(func():return bag.preview.visible and "刻纹粉 ×2（未绑定）" in bag.preview.dialog_text,"绿戒指拆解确认")
	bag.preview.get_ok_button().pressed.emit()
	await wait_for(func():return not s.collecting_people and not bag.current(spare) and stock(2000008)==powder+2,"只消耗行囊中的同款绿戒指")
	click_control(bag.rack,bag.rack.slot_rect(10).get_center(),true)
	await wait_for(func():return stored(812003,1) and s.max_mp==mana and s.field_mouse.rune_luck==luck+10,"卸下纹章恢复上限")
	assert(s.max_hp==life+55 and close.size.x==120)

func check_rings(ui) -> void:
	ui.menu("背包")
	await wait_for(func():return s.satchel.items.has(44),"三枚测试戒指")
	await get_tree().process_frame
	var bag = s.satchel
	click_control(bag,bag.rect_for(42).get_center())
	assert(bag.swap_side.visible and bag.action.text=="穿戴左戒")
	click_control(bag,bag.rect_for(42).get_center(),true)
	await wait_for(func():return bag.equipped.get(8,{}).get("tpl",0)==1061001,"第一枚戴入左戒槽")
	click_control(bag,bag.rect_for(43).get_center())
	assert(bag.action.text=="穿戴右戒")
	click_control(bag,bag.rect_for(43).get_center(),true)
	await wait_for(func():return bag.equipped.get(9,{}).get("tpl",0)==1061002,"优先空闲右戒槽")
	click_control(bag,bag.rect_for(44).get_center())
	assert(bag.action.text=="替换左戒" and not bag.salvage.visible)
	await get_tree().process_frame
	click_control(bag.swap_side,bag.swap_side.size*.5)
	assert(bag.action.text=="替换右戒" and bag.equip_slot(bag.items[44])==9)
	assert(not bag.swap_side.get_global_rect().intersects(bag.action.get_global_rect()))
	click_control(bag.action,bag.action.size*.5)
	await wait_for(func():return bag.equipped.get(9,{}).get("tpl",0)==1061003,"替换指定右戒")
	assert(bag.equipped[8].tpl==1061001 and stock(1061002)==1)
	click_control(bag,bag.tab_rect(1,bag.tabs().size()).get_center())
	await wait_for(func():return bag.page==bag.GEAR and bag.items.has(9),"双戒装备页")
	assert(not bag.swap_side.visible and bag.equip_slot(bag.items[9])==9)
	click_control(bag,bag.rect_for(9).get_center(),true)
	await wait_for(func():return stock(1061003)==1 and not bag.equipped.has(9),"独立卸下右戒")
	assert(bag.equipped[8].tpl==1061001)
	click_control(bag,bag.tab_rect(0,bag.tabs().size()).get_center())
	await wait_for(func():return bag.page==bag.BAG and bag.rack.visible,"装备回到行囊同页")
	var ring: Dictionary=bag.items.values().filter(func(row):return row.tpl==1061003)[0]
	var data:={"inventory":bag,"item":ring}
	assert(not bag.rack._can_drop_data(bag.rack.slot_rect(3).get_center(),data))
	await drag_inventory(bag,bag.rect_for(ring.slot).get_center(),bag.rack,bag.rack.slot_rect(8).get_center())
	await wait_for(func():return bag.equipped[8].tpl==1061003 and not bag.equipped.has(9),"拖到指定左戒，保留右戒空位")
	assert(not bag.rack._can_drop_data(bag.rack.slot_rect(9).get_center(),data))
	click_control(bag.rack,bag.rack.slot_rect(8).get_center())
	assert(bag.worn_slot==8 and bag.selected==-1 and not bag.salvage.visible)
	click_control(bag.action,bag.action.size*.5)
	await wait_for(func():return stock(1061003)==1 and not bag.equipped.has(8) and not bag.worn_slot,"同页按钮卸下戒指")

func stashed(tpl: int) -> int:
	var amount := 0
	for row in s.cells:
		if row.box==3 and row.tpl==tpl:
			amount+=row.qty
	return amount
