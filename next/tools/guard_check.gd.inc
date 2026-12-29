func check_harmony(hero: bool,exchange:=false) -> void:
	var ui=game.journey
	var title:="图样换碎片" if exchange else "谐音石合成"
	var tag:="exchange" if exchange else "harmony"
	var ingredient:=2000011 if exchange else 2000003
	var product:=2000003 if exchange else 2000004
	var need:=4 if exchange else 3
	var recipe:=504 if exchange else 501
	await wait_for(func():return game.active and game.map_name=="royalia" and not s.collecting_people and s.harmony_enabled,"王都铁匠可合成谐音石")
	assert((s.live_job==90)==hero and s.guard_enabled!=hero and s.coins==0)
	var purse: int=s.wallet_rev
	var revision: int=s.map_view.journal.rev
	var amount: int=need+int(hero)
	assert(s.cells.filter(func(row):return row.box==1).size()==48)
	assert(stock(ingredient)==amount+5)
	if exchange:
		assert(s.guard_exchange_enabled)
		s.guard_exchange_enabled=false
		ui.visit(5)
		await wait_for(func():return ui.mode=="talk" and ui.options.has("谐音石合成"),"旧服保留谐音石合成")
		assert(not ui.options.has(title))
		ui.close()
	else:
		s.harmony_enabled=false
	s._push_panel(title)
	assert(not is_instance_valid(s.guard_forge))
	if exchange:
		s.guard_exchange_enabled=true
	else:
		s.harmony_enabled=true
	ui.visit(5)
	await wait_for(func():return ui.mode=="talk" and ui.options.has(title),"拜访王都铁匠")
	assert(ui.options.has("卫队锻造")!=hero)
	if hero:
		assert(not s.feather_enabled and not ui.options.has("林羽披风"))
	await shot(tag+"-smith")
	if exchange and not hero:
		ui.options["修理"].pressed.emit()
		await wait_for(func():return s._page_open("修理"),"修理台保留五项配方")
		await shot("exchange-repair")
		await click_button(title)
	else:
		ui.options[title].pressed.emit()
	await wait_for(func():return is_instance_valid(s.guard_forge) and s.guard_forge.is_visible_in_tree(),"打开"+title)
	var forge=s.guard_forge
	assert(forge.harmony and forge.buttons.size()==1 and forge.buttons[0].icon)
	assert(forge.exchange==exchange and forge.recipe_base==recipe)
	assert(forge.shards.size()==need and forge.shards.all(func(pic):return pic.texture!=null))
	assert(forge.confirm.disabled and forge.stock(ingredient)==amount)
	for tpl in [2000003,2000004,2000008,2000011]:
		var material: Dictionary={"tpl":tpl,"bound":1}
		assert(s.Satchel.may_store(material,false) and not s.Satchel.may_store(material,true))
		material.plus=1
		assert(not s.Satchel.may_store(material,false))
	# A missing zero fee or zero grade must not authorize a free craft.
	forge.selected=0
	var sample: PackedByteArray=s._u32(1,s.live_scene)+s._q(7,14)+s._q(9,1)+s._q(12,recipe)+s._q(14,1)+s._u32(16,1)
	sample+=s._u32(29,25)+s._q(30,purse)+s._u32(32,product)+s._u8(33,1)
	var bad:=[s._u8(34,0)+s._q(23,0),s._q(19,0)+s._q(23,0),s._q(19,1)+s._u8(34,0)+s._q(23,0)]
	if exchange:
		bad.append(s._q(19,0)+s._u8(34,0))
		bad.append(s._q(19,0)+s._u8(34,0)+s._q(23,1))
	for extra in bad:
		forge.request=25
		forge.wallet=purse
		forge.stage=forge.Stage.REQUEST
		forge.price(sample+extra)
		assert(forge.stage==forge.Stage.IDLE and forge.confirm.disabled)
	forge.stage=forge.Stage.COST
	forge.quote=14
	forge.binding=1
	forge.cost(s._u32(1,s.live_scene)+s._q(7,14)+s._u16(9,1)+s._u32(10,ingredient)+s._u32(11,need)+s._u32(12,amount)+s._u8(13,0))
	assert(forge.stage==forge.Stage.IDLE and forge.confirm.disabled)
	if exchange:
		click_control(forge.buttons[0],forge.buttons[0].size*.5)
		await wait_for(func():return forge.stage==forge.Stage.REVIEW,"取消兑换前报价")
		ui.close()
		assert(not is_instance_valid(s.guard_forge) and stock(ingredient)==amount+5)
		ui.visit(5)
		await wait_for(func():return ui.mode=="talk" and ui.options.has(title),"取消后再次拜访")
		ui.options[title].pressed.emit()
		await wait_for(func():return is_instance_valid(s.guard_forge) and s.guard_forge.is_visible_in_tree(),"重新打开兑换")
		forge=s.guard_forge
	for attempt in 2:
		click_control(forge.buttons[0],forge.buttons[0].size*.5)
		await wait_for(func():return forge.stage==forge.Stage.REVIEW and not forge.confirm.disabled,"绑定材料与零费用报价")
		assert(forge.rows.size()==1 and forge.rows[0].have==amount and forge.binding==1)
		assert("免费" in forge.confirm.text and s.coins==0 and stock(ingredient)==amount+5)
		if not attempt:
			forge.expires=Time.get_ticks_msec()-1
			forge.submit()
			assert(forge.confirm.disabled and forge.stage==forge.Stage.IDLE)
	await shot(tag+"-review")
	var sends: int=s.seq
	click_control(forge.confirm,forge.confirm.size*.5)
	forge.submit()
	assert(forge.confirm.disabled and s.seq==sends+1)
	await wait_for(func():return not s.collecting_people and forge.stage==forge.Stage.DELIVERED,"背包满格交付成品")
	assert(s.coins==0 and s.wallet_rev==purse and s.map_view.journal.rev==revision+1)
	assert(stock(ingredient)==amount+5-need and forge.stock(ingredient)==amount-need)
	assert(s.cells.filter(func(row):return row.box==1).size()==48)
	var gems: Array=s.cells.filter(func(row):return row.box==1 and row.tpl==product)
	assert(gems.size()==1 and gems[0].bound==1 and gems[0].qty==(999 if hero else 1))
	assert(("已兑换" if exchange else "已合成") in forge.status.text and "免费" in forge.fee.text)
	await shot(tag+"-success")
	click_control(forge.buttons[0],forge.buttons[0].size*.5)
	assert(forge.confirm.disabled and "不足" in forge.status.text)
	await shot(tag+"-short")
	ui.close()
	assert(not is_instance_valid(s.guard_forge))
	print("GUARD EXCHANGE PASS " if exchange else "HARMONY PASS ",s.live_job," / bound only / no fee / full bag / qty ",gems[0].qty," / stale / single commit")
	get_tree().quit()

func pattern_goods(tpl: int,bound: int) -> Dictionary:
	var items: Array=s.cells.filter(func(row):return row.box==1 and row.tpl==tpl)
	assert(items.size()==1)
	var item: Dictionary=items[0]
	assert(item.bound==bound and item.qty==1 and item.grade==0)
	assert(s.Satchel.may_store(item,false) and s.Satchel.may_store(item,true)==(bound==0))
	return item

func pattern_submit(forge,index: int,bind: int) -> void:
	var money: int=s.coins
	var revision: int=s.map_view.journal.rev
	await wait_for(func():return forge.stage==forge.Stage.REVIEW and not forge.confirm.disabled,"确认配方、两行材料和绑定")
	assert(forge.selected==index and forge.rows.size()==2 and forge.binding==bind)
	assert(forge.rows[0].have==stock(forge.ingredients[0]) and forge.rows[1].have==stock(2000008))
	assert(forge.amount==(3000 if forge.redeem else 2000))
	var first: int=forge.products[index]
	assert(first==(2000031+2*index if forge.redeem else 2000021+index))
	if forge.redeem:
		assert(forge.second_products[index]==first+1 and forge.pair_name(index) in forge.status.text)
	if index==0:
		await shot("pattern-pair" if forge.redeem else "pattern-coupon")
	var sends: int=s.seq
	click_control(forge.confirm,forge.confirm.size*.5)
	forge.submit()
	forge.switch_mode(not forge.redeem)
	assert(forge.stage==forge.Stage.SETTLE and forge.confirm.disabled and s.seq==sends+1)
	await wait_for(func():return not s.collecting_people and forge.stage==forge.Stage.DELIVERED,"配方交付 "+str(forge.recipe_base+index))
	assert(s.coins==money-forge.amount and s.map_view.journal.rev==revision+1)
	assert(forge.costs.all(func(line):return "已用" in line.text and "剩余" in line.text))
	pattern_goods(first,bind)
	if forge.redeem:
		pattern_goods(first+1,bind)
	print("PATTERN RESULT ",forge.recipe_base+index," bound ",bind," coin ",s.coins," powder ",stock(2000008))

func check_patterns(hero: bool) -> void:
	var ui=game.journey
	await wait_for(func():return game.active and game.map_name=="royalia" and not s.collecting_people and s.pattern_enabled,"王都铁匠配方开放")
	assert((s.live_job==90)==hero and s.coins==(5000 if hero else 15000))
	s.pattern_enabled=false
	s._push_panel("纹片配方")
	assert(not is_instance_valid(s.guard_forge))
	s.pattern_enabled=true
	ui.visit(5)
	await wait_for(func():return ui.mode=="talk" and ui.options.has("纹片配方"),"拜访王都铁匠")
	await shot("pattern-smith")
	ui.options["纹片配方"].pressed.emit()
	await wait_for(func():return is_instance_valid(s.guard_forge) and s.guard_forge.is_visible_in_tree(),"打开纹片配方")
	var forge=s.guard_forge
	assert(forge.buttons.size()==3 and forge.confirm.disabled and forge.pairs.all(func(node):return node.texture!=null))
	for id in [2000009,2000021,2000022,2000023,2000031,2000032,2000033,2000034,2000035,2000036]:
		var sample:={"tpl":id,"bound":1}
		assert(s.Satchel.may_store(sample,false) and not s.Satchel.may_store(sample,true))
		sample.plus=1
		assert(not s.Satchel.may_store(sample,false))
	click_control(forge.tabs[1],forge.tabs[1].size*.5)
	assert(forge.redeem and forge.selected<0)
	# Missing, malformed or mismatched second output is never a valid pair.
	var base: PackedByteArray=s._u32(1,s.live_scene)+s._q(7,77)+s._q(9,1)+s._q(12,521)+s._q(14,1)+s._u32(16,1)
	base+=s._q(19,3000)+s._u32(29,83)+s._q(30,s.wallet_rev)+s._u32(32,2000031)+s._u8(33,1)+s._u8(34,0)
	for extra in [PackedByteArray(),s._u8(35,1),s._u32(35,2000034)]:
		forge.selected=0
		forge.request=83
		forge.wallet=s.wallet_rev
		forge.stage=forge.Stage.REQUEST
		forge.price(base+extra)
		assert(forge.stage==forge.Stage.IDLE and forge.confirm.disabled)
	if hero:
		assert(s.cells.filter(func(row):return row.box==1).size()==48)
		click_control(forge.buttons[1],forge.buttons[1].size*.5)
		await wait_for(func():return forge.stage==forge.Stage.IDLE and "格位" in forge.status.text,"只能放下一个产物时拒绝交易")
		assert(s.coins==5000 and stock(2000022)==1 and stock(2000008)==4 and stock(2000033)==0)
		await shot("pattern-full")
	click_control(forge.tabs[0],forge.tabs[0].size*.5)
	forge.selected=0
	forge.request=83
	forge.wallet=s.wallet_rev
	forge.stage=forge.Stage.REQUEST
	var bad: PackedByteArray=s._u32(1,s.live_scene)+s._q(7,77)+s._q(9,1)+s._q(12,511)+s._q(14,1)+s._u32(16,1)
	bad+=s._q(19,2000)+s._u32(29,83)+s._q(30,s.wallet_rev)+s._u32(32,2000021)+s._u8(33,1)+s._u8(34,0)
	forge.price(bad+s._u32(35,2000032))
	assert(forge.stage==forge.Stage.IDLE and forge.confirm.disabled)
	click_control(forge.buttons[0],forge.buttons[0].size*.5)
	await wait_for(func():return forge.stage==forge.Stage.REVIEW,"预览制券")
	assert(forge.rows[0].bound==int(not hero) and forge.rows[1].bound==int(hero))
	click_control(forge.tabs[1],forge.tabs[1].size*.5)
	assert(forge.stage==forge.Stage.IDLE and forge.confirm.disabled and not forge.quote and forge.rows.is_empty())
	for i in (1 if hero else 3):
		var binding:=int(i==0)
		click_control(forge.tabs[0],forge.tabs[0].size*.5)
		click_control(forge.buttons[i],forge.buttons[i].size*.5)
		await pattern_submit(forge,i,binding)
		if i==0 and not hero:
			var ticket:=pattern_goods(2000021,1)
			ui.close()
			ui.menu("背包")
			await wait_for(func():return is_instance_valid(s.satchel) and s.satchel.items.has(ticket.slot),"从行囊右击配方券")
			var grid=s.satchel
			await get_tree().process_frame
			click_control(grid,grid.rect_for(ticket.slot).get_center(),true)
			await wait_for(func():return is_instance_valid(s.guard_forge) and s.guard_forge.redeem,"定位配方券的纹片组")
			forge=s.guard_forge
		else:
			click_control(forge.tabs[1],forge.tabs[1].size*.5)
			click_control(forge.buttons[i],forge.buttons[i].size*.5)
		await pattern_submit(forge,i,binding)
		assert(stock(2000021+i)==0)
	assert(s.coins==0 and stock(2000009)==0 and stock(2000008)==0)
	assert(not hero or s.cells.filter(func(row):return row.box==1).size()==48)
	await shot("pattern-delivered")
	ui.close()
	await relog()
	await wait_for(func():return s.pattern_enabled and not s.collecting_people,"重登核对行囊")
	for i in (2 if hero else 6):
		pattern_goods(2000031+i,int(i<2))
	assert(s.coins==0 and stock(2000009)==0 and stock(2000008)==0)
	for frame in 3:
		await get_tree().process_frame
	print("PATTERN PASS ",s.live_job," / two outputs / binding / single commit / stale quotation / relog")
	get_tree().quit()

func check_rune_stacks() -> void:
	var ui=game.journey
	await wait_for(func():return game.active and game.map_name=="sylvan" and not s.collecting_people,"精灵城混合纹片与粉末")
	assert(s.live_job==3 and s.coins==1790)
	ui.visit(5)
	await wait_for(func():return ui.mode=="talk" and ui.options.has("精灵符文合成"),"拜访精灵城铁匠")
	ui.options["精灵符文合成"].pressed.emit()
	await get_tree().process_frame
	var forge=s.focus_stack.back().find_child("ElvenCraft",true,false)
	assert(is_instance_valid(forge) and forge.is_visible_in_tree())
	for node in forge.get_children():
		if node is Button and node.text=="按谱放入":
			click_control(node,node.size*.5)
	await wait_for(func():return not forge.confirm.disabled,"银羽混合绑定材料预览")
	assert(forge.counts[0]==6 and forge.sources[0].slot==27)
	assert("绑定 2" in forge.status.text and "未绑定 1" in forge.status.text and "成品绑定" in forge.status.text)
	await shot("rune-mix")
	var sends: int=s.seq
	click_control(forge.confirm,forge.confirm.size*.5)
	forge.submit()
	assert(forge.confirm.disabled and s.seq==sends+1)
	await wait_for(func():return not s.collecting_people and stock(2100101)==1 and forge.pending.is_empty(),"混合合成只成交一次")
	pattern_goods(2100101,1)
	assert(s.coins==1540 and stock(2000031)==3 and not stored(826005,1) and not stored(826006,1))
	ui.close()
	ui.menu("背包")
	await get_tree().process_frame
	var bag=s.satchel
	click_control(bag,bag.rect_for(22).get_center(),true)
	assert("未绑片" in bag.feedback and "绑定粉" in bag.feedback and s.coins==1540)
	await shot("rune-explicit")
	click_control(bag.action,bag.action.size*.5)
	await wait_for(func():return socketed("r1",2000031) and s.coins==1020,"行囊选风痕，自动优先扣绑定粉")
	assert(bag.items[22].qty==2 and bag.items[26].qty==1 and bag.items[23].qty==4)
	click_control(bag,bag.rect_for(23).get_center(),true)
	assert("未绑粉" in bag.feedback and "不返还" in bag.feedback)
	await shot("rune-clear")
	click_control(bag.action,bag.action.size*.5)
	await wait_for(func():return socketed("r1",0) and s.coins==520,"指定未绑定粉清空，不返还风痕")
	assert(bag.items[23].qty==3 and bag.items[26].qty==1 and stock(2000031)==2)
	click_control(bag,bag.tab_rect(bag.tabs().find("刻纹"),bag.tabs().size()).get_center())
	await wait_for(func():return bag.page==bag.RUNES and bag.items.size()==7,"刻纹页混合库存")
	assert(bag.items[1].qty==4 and bag.items[1].slot==25 and bag.items[6].qty==4 and bag.items[6].slot==26)
	click_control(bag,bag.rect_for(1).get_center(),true)
	assert("绑定片" in bag.feedback and "绑定粉" in bag.feedback)
	await shot("rune-automatic")
	click_control(bag.action,bag.action.size*.5)
	await wait_for(func():return socketed("r1",2000032) and s.coins==0,"刻纹页自动优先扣绑定空鸣和绑定粉")
	ui.close()
	await relog()
	await wait_for(func():return socketed("r1",2000032) and stock(2000008)==3,"重登核对主手、成品和余料")
	assert(s.coins==0 and stock(2000032)==3 and stock(2000031)==2 and not stored(826004,1))
	assert(s.cells.any(func(row):return row.iid==826003 and row.qty==1 and row.bound==1))
	assert(s.cells.any(func(row):return row.iid==826002 and row.qty==2 and row.bound==0))
	pattern_goods(2100101,1)
	print("RUNE STACK PASS mixed:2+1 explicit:22,23 automatic:25,26 powder:3 coin:0")
	get_tree().quit()

func check_feather_forge() -> void:
	var ui=game.journey
	await wait_for(func():return game.active and game.map_name=="royalia" and not s.collecting_people and s.feather_enabled,"迈锡尼开放林羽配方")
	assert(s.live_job==3 and s.live_level==80 and s.coins==20000)
	s.feather_enabled=false
	s._push_panel("林羽披风")
	assert(not is_instance_valid(s.guard_forge))
	s.feather_enabled=true
	ui.visit(5)
	await wait_for(func():return ui.mode=="talk" and ui.options.has("林羽披风"),"王都铁匠提供披风")
	await shot("feather-smith")
	ui.options["林羽披风"].pressed.emit()
	await wait_for(func():return is_instance_valid(s.guard_forge) and s.guard_forge.is_visible_in_tree(),"打开林羽配方")
	var forge=s.guard_forge
	assert(forge.feather and forge.products==[1063080] and forge.buttons[0].icon)
	assert(forge.confirm.disabled and forge.stock(2000010)==6 and forge.stock(2000008)==8)
	for i in 2:
		await click_button("林羽披风")
		await wait_for(func():return forge.stage==forge.Stage.REVIEW and not forge.confirm.disabled,"铁匠返回 531 报价与完整材料")
		assert(forge.binding==1-i and forge.rows[0].bound==1-i and forge.rows[1].bound==0)
		assert("护甲 13" in forge.compare.text and "10,000 AQUA" in forge.confirm.text)
		assert("披风·80" in forge.status.text and "一个空格" in forge.status.text)
		assert(("锻造后角色绑定" if not i else "首次穿戴后绑定") in forge.status.text)
		assert(s.coins==20000-i*10000)
		await shot("feather-free" if i else "feather-bound")
		click_control(forge.confirm,forge.confirm.size*.5)
		forge.submit()
		await wait_for(func():return not s.collecting_people and forge.stage==forge.Stage.DELIVERED,"确认交付且无重复扣款")
		assert(s.coins==10000-i*10000 and forge.stock(2000010)==3*(1-i) and forge.stock(2000008)==4*(1-i))
		assert("已支付 10,000" in forge.fee.text and not stored(827001,1))
		assert("披风·80" in forge.status.text)
		assert(s.cells.any(func(row):return row.box==1 and row.tpl==1063080 and row.bound==1-i and row.grade==1 and row.dur==1000))
	await click_button("林羽披风")
	assert("不足" in forge.status.text and forge.confirm.disabled)
	await shot("feather-shortage")
	ui.close()
	ui.menu("背包")
	await get_tree().process_frame
	var bag=s.satchel
	var loose: Dictionary=s.cells.filter(func(row):return row.box==1 and row.tpl==1063080 and not row.bound)[0]
	var point: Vector2=bag.rect_for(loose.slot).get_center()
	click_control(bag,point,true)
	assert(bag.armed==loose.iid and stored(loose.iid,1))
	# A second right click must not silently bind the new item.
	click_control(bag,point,true)
	assert(bag.action.text=="确认穿戴并绑定" and stored(loose.iid,1))
	await shot("feather-confirm")
	click_control(bag.action,bag.action.size*.5)
	await wait_for(func():return stored(loose.iid,2),"确认后穿戴披风")
	assert(s.cells.any(func(row):return row.iid==loose.iid and row.bound==1 and row.slot==11))
	print("FEATHER FORGE PASS bound priority / two quotes / 10000 each / bind on wear")
	get_tree().quit()

func check_guard_salvage() -> void:
	await wait_for(func():return game.active and game.map_name=="royalia" and not s.collecting_people and stored(824021,1),"卫队装进入行囊")
	assert(s.guard_salvage_enabled)
	var coins: int=s.coins
	s._push_panel("背包")
	await get_tree().process_frame
	var bag=s.satchel
	for row in [[20,1,10],[21,0,6]]:
		var slot: int=row[0]
		var bound: int=row[1]
		var gain: int=row[2]
		var item: Dictionary=bag.items[slot].duplicate()
		assert(bag.can_salvage(item) and bag.powder_yield(item)==gain)
		s.guard_salvage_enabled=false
		assert(not bag.can_salvage(item))
		s.guard_salvage_enabled=true
		var before:=stock(2000008)
		click_control(bag,bag.rect_for(slot).get_center())
		await wait_for(func():return bag.selected==slot and bag.salvage.visible,"选择卫队装")
		click_point(bag.salvage.get_global_rect().get_center())
		await wait_for(func():return bag.preview.visible and bag.current(item),"拆解前仍持有原件")
		assert(("刻纹粉 ×%d"%gain) in bag.preview.dialog_text)
		assert(("角色绑定" if bound else "未绑定") in bag.preview.dialog_text)
		await shot("guard-powder-"+str(slot))
		bag.preview.get_cancel_button().pressed.emit()
		await wait_for(func():return not bag.preview.visible and bag.current(item),"取消拆解保留原件")
		assert(before==stock(2000008) and s.coins==coins)
		click_point(bag.salvage.get_global_rect().get_center())
		await wait_for(func():return bag.preview.visible,"再次确认卫队装")
		bag.preview.get_ok_button().pressed.emit()
		await wait_for(func():return not s.collecting_people and not bag.current(item) and stock(2000008)==before+gain,"收到准确数量的刻纹粉")
		assert(s.cells.any(func(cell):return cell.box==1 and cell.tpl==2000008 and cell.bound==bound and cell.qty==gain))
		assert(s.coins==coins)
		await get_tree().process_frame
	print("GUARD POWDER PASS broken +9 bound 10 / unbound 6 / legacy / cancel / no fee")
	get_tree().quit()

func check_guard_forge() -> void:
	var ui=game.journey
	await wait_for(func():return game.active and game.map_name=="royalia" and not s.collecting_people and s.guard_enabled,"王都铁匠开放卫队配方")
	assert(s.live_job==1 and s.live_level==110 and s.coins==200000)
	assert(s.cells.filter(func(row):return row.box==1).size()==48)
	ui.visit(5)
	await wait_for(func():return ui.mode=="talk" and ui.options.has("卫队锻造"),"拜访王都铁匠")
	await shot("smith-options")
	ui.options["卫队锻造"].pressed.emit()
	await wait_for(func():return is_instance_valid(s.guard_forge) and s.guard_forge.is_visible_in_tree(),"打开卫队锻造")
	var forge=s.guard_forge
	assert(forge.confirm.disabled and forge.stock(2000011)==2 and forge.stock(2000008)==9)
	# Unrelated quotes, incomplete ingredient lists and duplicate rows can never authorize a charge.
	forge.stage=forge.Stage.REQUEST
	forge.request=37
	forge.price(s._u32(1,s.live_scene)+s._u32(29,36))
	assert(forge.stage==forge.Stage.REQUEST and forge.confirm.disabled)
	forge.stage=forge.Stage.COST
	forge.quote=88
	var line: PackedByteArray=s._u16(9,1)+s._u32(10,2000011)+s._u32(11,2)+s._u32(12,2)+s._u8(13,1)
	forge.cost(s._u32(1,s.live_scene)+s._q(7,87)+line)
	assert(forge.rows.is_empty() and forge.confirm.disabled)
	forge.cost(s._u32(1,s.live_scene)+s._q(7,88)+line)
	assert(forge.rows.size()==1 and forge.confirm.disabled)
	forge.cost(s._u32(1,s.live_scene)+s._q(7,88)+line)
	assert(forge.stage==forge.Stage.IDLE and forge.confirm.disabled and forge.rows.is_empty())
	for i in 3:
		await click_button(forge.buttons[i].text)
		await wait_for(func():return forge.selected==i and not forge.confirm.disabled,"绑定与两项材料就绪")
		assert(forge.binding==1 and forge.rows.size()==2 and s.coins==200000)
		assert(forge.rows[0].bound==1 and forge.rows[1].bound==0)
		assert(("护甲 %d"%[33 if i==0 else 51]) in forge.compare.text)
		if i==0:
			forge.expires=Time.get_ticks_msec()-1
			forge.submit()
			assert(forge.confirm.disabled and s.coins==200000)
	await shot("guard-review")
	assert(forge.selected==2 and "鹿皮手套" in forge.confirm.text)
	var sends: int=s.seq
	click_control(forge.confirm,forge.confirm.size*.5)
	forge.submit()
	assert(forge.confirm.disabled and s.seq==sends+1)
	await wait_for(func():return not s.collecting_people and s.coins==150000 and "已锻造" in forge.status.text,"确认一次与交付")
	var made: Array=s.cells.filter(func(row):return row.box==1 and row.tpl==1078110)
	assert(made.size()==1 and made[0].bound==1 and made[0].grade==6 and made[0].dur==1000)
	assert(s.cells.filter(func(row):return row.box==1).size()==48)
	assert(forge.stock(2000011)==0 and forge.stock(2000008)==1 and forge.confirm.disabled)
	assert("已支付" in forge.fee.text and "→" not in forge.fee.text and forge.confirm.text=="已交付")
	for template in s.Satchel.GUARD_GEAR:
		var loose: Dictionary={"tpl":template,"grade":6,"bound":0}
		assert(s.Satchel.binds_on_wear(loose))
		loose.bound=1
		assert(not s.Satchel.binds_on_wear(loose))
		assert(s.Satchel.may_store(loose,false) and not s.Satchel.may_store(loose,true))
		# Grade six identifies a forged piece. Vault validation also
		# accepts the regional grades for these families at levels 1..200,
		# even where the current hunt tables do not roll that level.
		var grades: Array={1076110:[1,2],1077110:[2],1078110:[3]}[template]
		for g in [0,1,2,3,4,5,7]:
			loose.grade=g
			assert(s.Satchel.may_store(loose,false)==grades.has(g))
			assert(not s.Satchel.may_store(loose,true))
	await shot("guard-success")
	await click_button(forge.buttons[0].text)
	assert("不足" in forge.status.text and forge.confirm.disabled and forge.confirm.text=="材料不足")
	await shot("guard-materials")
	ui.close()
	assert(not is_instance_valid(s.guard_forge))
	print("GUARD FORGE PASS 3 recipes / expired / single charge / bound / full bag")
	get_tree().quit()
