# Real mouse interactions on the same physical stacks, including sorted grids.
func transfer_at(grid, slot: int) -> void:
	await get_tree().process_frame
	click_control(grid,grid.rect_for(slot).get_center(),true)
	assert(grid.selected==slot and not grid.action.disabled)
	assert(stored(grid.items[slot].iid,grid.page))
	click_point(grid.action.get_global_rect().get_center())

func bound_fields(row: Dictionary) -> Array:
	return [row.tpl,row.qty,row.bound,row.grade,row.plus,row.dur,row.max_dur,row.r1,row.r2]

func check_offhand() -> void:
	await wait_for(func():return game.active and not s.collecting_people and s.offhand_enabled and s.main_iid,"职业副手开放")
	assert(s.live_job==1 and s.live_level==40 and s.main_tpl==1001001 and not s.sized_bag)
	game.journey.menu("背包")
	await get_tree().process_frame
	var bag=s.satchel
	var sword: int=s.main_iid
	var start: int=bag.equipped[2].iid
	var shield: Dictionary=bag.items[20]
	var heavy: Dictionary=bag.items[21]
	assert(not bag.can_salvage(bag.equipped[2]) and bag.can_salvage(shield))
	assert(bag.may_store(shield,true) and bag.may_store(shield,false))
	var point: Vector2=bag.rect_for(20).get_center()
	var hint: String=bag._get_tooltip(point)
	assert("护甲 +8" in hint and "战吼 +8%" in hint,hint)
	click_control(bag,point)
	await shot("shield-preview")
	click_control(bag,point,true)
	await wait_for(func():return stored(shield.iid,2) and stored(start,1),"换上无绑定白盾")
	assert(not bag.equipped[2].bound and not bag.can_salvage(bag.items[20]))
	assert(bag.command(heavy)==["换装并收副手",true])
	point=bag.rect_for(21).get_center()
	click_control(bag,point)
	await shot("shield-return")
	click_control(bag,point,true)
	await wait_for(func():return stored(heavy.iid,2) and stored(sword,1) and stored(shield.iid,1),"换重剑后原剑和盾一同回包")
	assert(not bag.equipped.has(2))
	var spare: Dictionary=bag.items.values().filter(func(row):return row.iid==shield.iid)[0]
	assert(bag.command(spare)==["需配单剑",false] and bag.can_salvage(spare))
	var sent: int=s.seq
	click_control(bag,bag.rect_for(spare.slot).get_center(),true)
	assert(s.seq==sent and bag.current(spare) and bag.salvage.visible)
	await shot("shield-mismatch")
	var powder: int=stock(2000008)
	click_control(bag.salvage,bag.salvage.size*.5)
	await wait_for(func():return bag.preview.visible and "刻纹粉 ×1" in bag.preview.dialog_text,"预览副手拆解一粉")
	bag.preview.get_cancel_button().pressed.emit()
	await wait_for(func():return not bag.preview.visible and bag.current(spare),"取消后保留原盾")
	click_control(bag.salvage,bag.salvage.size*.5)
	await wait_for(func():return bag.preview.visible,"再次拆解")
	bag.preview.get_ok_button().pressed.emit()
	await wait_for(func():return not s.collecting_people and not bag.current(spare) and stock(2000008)==powder+1,"仅消耗白盾")
	assert(stored(start,1) and stored(heavy.iid,2))
	print("OFFHAND PASS 48 slots / starter / guard / heavy / mismatch / salvage")
	get_tree().quit()

func check_field_guard() -> void:
	var ui=game.journey
	await wait_for(func():return game.active and s._at_vault() and stored(827003,1),"奥瑟兰仓库旁的两批卫队防具")
	ui.menu("目的地")
	ui.options["仓库   个人与共享"].pressed.emit()
	await wait_for(func():return is_instance_valid(s.vault) and s.satchel.items.has(20),"未穿戴套装可共享")
	var bag=s.satchel
	var vault=s.vault
	click_control(vault,vault.tab_rect(1,2).get_center())
	for i in 2:
		var iid:=827000+i
		await transfer_at(bag,20+i)
		await wait_for(func():return stored(iid,12),"未穿戴入共享仓 %d"%iid)
		await transfer_at(vault,vault.selected)
		await wait_for(func():return stored(iid,1),"原物取回 %d"%iid)
	ui.close()
	ui.menu("背包")
	await get_tree().process_frame
	bag=s.satchel
	for i in 4:
		var iid:=827000+i
		var slot:=4+i%2
		var row: Dictionary=bag.items.values().filter(func(h):return h.iid==iid)[0]
		var cursor: Vector2=bag.rect_for(row.slot).get_center()
		var tip: String=bag._get_tooltip(cursor)
		assert(("首次穿戴绑定" in tip)==(i<2) and not row.bound)
		assert(bag.template(row.tpl).slot==slot)
		assert(bag.can_salvage(row)==(i<2 and s.guard_salvage_enabled))
		var sends: int=s.seq
		click_control(bag,cursor,true)
		if i<2:
			assert(stored(iid,1) and sends==s.seq and bag.action.text=="确认穿戴并绑定")
			assert(("护甲 +71" if i==0 else "护甲 +90") in tip)
			assert(bag.salvage.visible==s.guard_salvage_enabled)
			if bag.salvage.visible:
				assert(bag.powder_yield(row)==6+i and not bag.preview.visible)
				assert(not bag.action.get_rect().intersects(bag.salvage.get_rect()))
			await shot("guard-armour" if i==0 else "guard-gloves")
			click_control(bag.action,bag.action.size*.5)
		await wait_for(func():return stored(iid,2) and bag.equipped[slot].iid==iid,"穿戴检查 %d"%iid)
		assert(bag.equipped[slot].bound==int(i<2) and bag.equipped[slot].grade==row.grade)
		print("GUARD EQUIP ",row.tpl," grade ",row.grade," armour ",bag.Mark.stat(row,slot)," bound ",bag.equipped[slot].bound)
		if i==1:
			click_control(bag,bag.tab_rect(1,bag.tabs().size()).get_center())
			await wait_for(func():return bag.page==bag.GEAR and bag.items.has(5),"两件套装在身")
			click_control(bag,bag.rect_for(5).get_center())
			await shot("guard-equipped")
			click_control(bag,bag.tab_rect(0,bag.tabs().size()).get_center())
	ui.close()
	ui.menu("目的地")
	ui.options["仓库   个人与共享"].pressed.emit()
	await wait_for(func():return is_instance_valid(s.vault) and stored(827001,1),"旧品换下两件套装")
	bag=s.satchel
	vault=s.vault
	for i in 2:
		var iid:=827000+i
		var piece: Dictionary=bag.items.values().filter(func(h):return h.iid==iid)[0]
		click_control(vault,vault.tab_rect(1,2).get_center())
		click_control(bag,bag.rect_for(piece.slot).get_center(),true)
		assert(bag.action.disabled and "不可共享" in bag.action.text)
		assert(not bag.salvage.visible and not bag.can_salvage(piece))
		click_control(vault,vault.tab_rect(0,2).get_center())
		await transfer_at(bag,piece.slot)
		await wait_for(func():return stored(iid,11),"绑定套装存入个人仓 %d"%iid)
	await shot("guard-vault")
	ui.close()
	await relog()
	await wait_for(func():return stored(827001,11) and stored(827003,2),"重登后核对四件物品")
	for i in 4:
		var item: Dictionary=s.cells.filter(func(h):return h.iid==827000+i)[0]
		assert(item.box==(11 if i<2 else 2) and item.bound==int(i<2))
		assert(item.grade==[6,6,2,3][i] and item.tpl==[1077155,1078195][i%2])
	print("FIELD GUARD VAULT PASS 155/195 elite 71/90 / previous grades 2/3 / shared / personal / relog")
	get_tree().quit()

func check_spine() -> void:
	var ui=game.journey
	await wait_for(func():return game.active and s._at_vault() and stored(824004,1),"精灵带弓抵达仓库")
	ui.menu("背包")
	await wait_for(func():return s.satchel.items.has(21),"两批长弓")
	var bag=s.satchel
	for grade in [1,0]:
		await get_tree().process_frame
		var bow: Dictionary=bag.items[20+grade]
		assert(bow.grade==grade and bow.bound==0 and bag.may_store(bow,true))
		var tip: String=bag._get_tooltip(bag.rect_for(bow.slot).get_center())
		assert("装备攻击 +120" in tip and "空孔 ×2" in tip and "首次穿戴绑定" in tip)
		# Check the damaged variant in the view only. Keep the network row intact.
		var broken := bow.duplicate()
		broken.dur=0
		bag.items[bow.slot]=broken
		assert("已损坏" in bag._get_tooltip(bag.rect_for(bow.slot).get_center()))
		bag.items[bow.slot]=bow
		var sent: int=s.seq
		click_control(bag,bag.rect_for(bow.slot).get_center(),true)
		assert(bag.action.text=="确认穿戴并绑定" and not bag.salvage.visible)
		assert(stored(bow.iid,1) and sent==s.seq)
		if grade:
			await shot("spine-confirm")
		click_control(bag.action,bag.action.size*.5)
		await wait_for(func():return stored(bow.iid,2) and bag.main.get("iid")==bow.iid and s.field_mouse.bonus==120,"穿戴绑定并核对攻击")
		assert(s.main_tpl==1074040 and bag.main.bound==1 and bag.main.grade==grade)
		assert(bag.Mark.stat(bag.main,1)==120 and not bag.may_store(bag.main,true))
		if not grade:
			break
		for i in 2:
			var source: int=2000031+i
			click_control(bag,bag.rect_for(22+i).get_center(),true)
			assert(bag.action.text=="确认刻入  1300 AQUA")
			click_control(bag.action,bag.action.size*.5)
			await wait_for(func():return not s.collecting_people and bag.main.get("r%d"%(i+1))==source and s.coins==1300*(1-i),"双孔逐次扣费")
			assert(s.field_mouse.bonus==120 and bag.main.bound==1)
		assert(stock(2000008)==0)
		click_control(bag,bag.tab_rect(1,bag.tabs().size()).get_center())
		click_control(bag,bag.rect_for(1).get_center())
		tip=bag._get_tooltip(bag.rect_for(1).get_center())
		assert("装备攻击 +120" in tip and "风痕" in tip and "空鸣" in tip and "首次穿戴绑定" not in tip)
		await shot("spine-runes")
		click_control(bag,bag.tab_rect(0,bag.tabs().size()).get_center())
	ui.close()
	ui.menu("目的地")
	ui.options["仓库   个人与共享"].pressed.emit()
	await wait_for(func():return is_instance_valid(s.vault) and stored(824001,1),"打开个人仓")
	bag=s.satchel
	var vault=s.vault
	var slot: int=s.cells.filter(func(row):return row.iid==824001)[0].slot
	click_control(vault,vault.tab_rect(1,2).get_center())
	click_control(bag,bag.rect_for(slot).get_center(),true)
	assert(bag.action.disabled and "不可共享" in bag.action.text and stored(824001,1))
	click_control(vault,vault.tab_rect(0,2).get_center())
	await transfer_at(bag,slot)
	await wait_for(func():return stored(824001,11),"双孔弓入个人仓")
	await shot("spine-vault")
	ui.close()
	await relog()
	await wait_for(func():return stored(824001,11) and stored(824000,2) and s.field_mouse.bonus==120,"重登保留双孔弓和旧弓攻击")
	var item: Dictionary=s.cells.filter(func(row):return row.iid==824001)[0]
	assert(bound_fields(item)==[1074040,1,1,1,0,1000,1000,2000031,2000032])
	print("SPINE BOW PASS new + legacy / bind confirmation / 120 attack / 2 x 1300 / shared blocked / personal / relog")
	get_tree().quit()

func check_bound_vault() -> void:
	var ui=game.journey
	await wait_for(func():return game.active and s._at_vault() and stored(823009,1),"抵达奥瑟兰仓库")
	ui.menu("目的地")
	ui.options["仓库   个人与共享"].pressed.emit()
	await wait_for(func():return is_instance_valid(s.vault) and s.satchel.items.has(20),"本人绑定装备就绪")
	var bag=s.satchel
	var vault=s.vault
	await get_tree().process_frame
	click_control(bag,bag.ORDER_BUTTON.get_center())
	click_control(vault,vault.tab_rect(1,2).get_center())
	assert(vault.page==vault.SHARED and bag.sort_mode==1)
	var rows:={}
	for slot in range(20,30):
		var row: Dictionary=bag.items[slot]
		rows[row.iid]=bound_fields(row)
		assert(row.bound==1 and row.iid==823000+slot-20)
		var cursor: Vector2=bag.rect_for(slot).get_center()
		click_control(bag,cursor,true)
		assert(bag.selected==slot and bag.action.disabled and "不可共享" in bag.action.text)
		assert("个人仓库" in bag._get_tooltip(cursor))
		var payload:={"inventory":bag,"item":row}
		assert(not vault._can_drop_data(vault.rect_for(0).get_center(),payload))
		var sent: int=s.seq
		bag.activate()
		assert(sent==s.seq and stored(row.iid,1) and vault.incoming.is_empty())
	assert(rows[823000][3]==5 and rows[823001][5]==0 and rows[823005].slice(7)==[2000035,2000036])
	click_control(bag,bag.rect_for(20).get_center())
	await shot("bound-shared")
	click_control(vault,vault.tab_rect(0,2).get_center())
	assert(vault.page==vault.PERSONAL and bag.selected==20 and not bag.action.disabled)
	var drop:={"inventory":bag,"item":bag.items[20]}
	var cell: Vector2=vault.rect_for(0).get_center()
	assert(vault._can_drop_data(cell,drop))
	vault._drop_data(cell,drop)
	assert(stored(823000,1) and "确认" in bag.feedback)
	await shot("bound-personal")
	for slot in range(20,30):
		var id: int=bag.items[slot].iid
		await transfer_at(bag,slot)
		await wait_for(func():return stored(id,11),"个人仓收下原物 %d"%id)
		assert(rows[id]==bound_fields(vault.items[vault.selected]))
	assert(vault.items.size()==10)
	click_control(vault,vault.ORDER_BUTTON.get_center())
	await shot("bound-stored")
	ui.close()
	await relog()
	await wait_for(func():return stored(823009,11) and s._at_vault(),"重登保留个人仓")
	ui.menu("目的地")
	ui.options["仓库   个人与共享"].pressed.emit()
	await wait_for(func():return is_instance_valid(s.vault) and s.vault.items.size()==10,"重开个人仓")
	bag=s.satchel
	vault=s.vault
	for slot in vault.items.keys():
		var id: int=vault.items[slot].iid
		assert(rows[id]==bound_fields(vault.items[slot]))
		await transfer_at(vault,slot)
		await wait_for(func():return stored(id,1),"取回原物 %d"%id)
		assert(rows[id]==bound_fields(bag.items[bag.selected]))
	assert(vault.items.is_empty() and s.cells.all(func(row):return row.box!=12))
	await shot("bound-returned")
	print("BOUND VAULT PASS 10 items / shared blocked / sorted mouse / personal / relog / identity / sockets / wear")
	get_tree().quit()

func check_vault_stacks() -> void:
	var ui=game.journey
	await wait_for(func():return game.active and s._at_vault() and not s.collecting_people and s.cells.any(func(row):return row.iid==813104),"抵达奥瑟兰仓库")
	ui.menu("目的地")
	ui.options["仓库   个人与共享"].pressed.emit()
	await wait_for(func():return is_instance_valid(s.vault) and s.vault.items.size()==2,"个人仓整叠存取")
	var bag=s.satchel
	var vault=s.vault
	assert(bag.items.size()==48 and bag.items[40].qty==98)
	click_control(bag,bag.ORDER_BUTTON.get_center())
	click_control(vault,vault.ORDER_BUTTON.get_center())
	assert(bag.sort_mode==1 and vault.sort_mode==1)
	await transfer_at(vault,4)
	await wait_for(func():return bag.items[40].qty==99 and not s.collecting_people,"满包取回 98 + 1")
	assert(bag.items.size()==48 and bag.items[40].iid==813040 and bag.items[40].rev==2)
	assert(bag.selected==40 and bag.feedback=="已合叠  98 + 1 → 99")
	assert(not stored(813104,11) and not stored(813104,1))
	await transfer_at(vault,5)
	await wait_for(func():return vault.feedback=="行囊已满，无法整叠取回","超出 99 时保留原物")
	assert(stored(813105,11) and bag.items[40].qty==99 and bag.incoming.is_empty())
	click_control(vault,vault.tab_rect(1,2).get_center())
	assert(vault.page==12 and vault.items.size()==48)
	await transfer_at(bag,40)
	await wait_for(func():return bag.feedback=="仓库已满，无法整叠存入","满仓存入失败时保留行囊")
	assert(bag.items[40].qty==99 and vault.incoming.is_empty())
	await transfer_at(bag,41)
	await wait_for(func():return vault.items[12].qty==99 and not s.collecting_people,"共享药水 94 + 5")
	assert(vault.selected==12 and vault.feedback=="已合叠  94 + 5 → 99")
	assert(vault.items[12].iid==813212 and not stored(813041,1))
	await transfer_at(bag,42)
	await wait_for(func():return vault.items[13].qty==999 and not s.collecting_people,"共享材料 983 + 16")
	assert(vault.selected==13 and vault.feedback=="已合叠  983 + 16 → 999")
	assert(vault.items[13].iid==813213 and not stored(813042,1))
	await transfer_at(vault,12)
	await wait_for(func():return stored(813212,1),"整叠取回保留物品编号")
	assert(bag.items[bag.selected].iid==813212 and bag.feedback=="已取回 ×99")
	await transfer_at(vault,13)
	await wait_for(func():return stored(813213,1),"材料整叠取回")
	assert(bag.items.size()==48 and bag.items[bag.selected].qty==999)
	ui.close()
	await relog()
	await wait_for(func():return stored(813105,11) and stored(813213,1),"重登核对仓库和行囊")
	assert(stock(2100002)==99 and stock(2100013)==99 and stock(2000003)==999)
	assert(s.cells.filter(func(h):return h.box==1).size()==48)
	assert(s.cells.filter(func(h):return h.box==11).size()==1)
	assert(s.cells.filter(func(h):return h.box==12).size()==46)
	assert(not s.cells.any(func(h):return h.box==12 and h.tpl!=2100021))
	print("VAULT STACK PASS")
	get_tree().quit()
