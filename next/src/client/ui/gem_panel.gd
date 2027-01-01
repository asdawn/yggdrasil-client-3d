extends ConfirmationDialog
## Only the server snapshot may acknowledge a successful upgrade.
const Art = preload("res://ui/gem_art.gd")
const Mark = preload("res://ui/inscription.gd")
const RANGES := {Art.LIFE:"+1 至 +6", Art.SOUL:"+7 至 +9", Art.HARMONY:"+10 至 +15"}
var source := {}
var candidates := []
var pick := OptionButton.new()
var jewel := TextureRect.new()
var cost := Label.new()
var detail := Label.new()
var pending := {}

static func needed(plus: int) -> int:
	if plus < 0 or plus >= 15:
		return 0
	return Art.LIFE if plus < 6 else (Art.SOUL if plus < 9 else Art.HARMONY)

static func eligible(item: Dictionary) -> bool:
	var tpl := int(item.get("tpl",0))
	if item.get("qty",1)!=1 or item.get("dur",0)<=0 or item.get("max_dur",0)<=0 or tpl%1000 not in range(1,201):
		return false
	var family := tpl/1000
	if tpl==Mark.FEATHER_CLOAK:
		return true
	return (family in range(1101,1181) or (family in range(1201,1213) and family not in [1202,1208,1209])) or family in range(1001,1007) or family in range(1021,1024) or family in range(1031,1036) or family in range(1041,1046) or family in range(1051,1056) or family in [1064,1076,1077,1078] or tpl in [1073022,1074040,1090001,1090002,1090003]

func _init() -> void:
	title = "宝石强化"
	ok_button_text = "确认强化"
	cancel_button_text = "取消"
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 364
	column.add_theme_constant_override("separation",10)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation",12)
	jewel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	jewel.custom_minimum_size = Vector2(52,52)
	top.add_child(jewel)
	top.add_child(cost)
	column.add_child(top)
	column.add_child(pick)
	column.add_child(detail)
	add_child(column)
	pick.item_selected.connect(show_stats)
	confirmed.connect(submit)

static func accepts(tpl:int,target:Dictionary) -> bool:
	return eligible(target) and (Art.available(tpl,target) or needed(target.get("plus",0))==tpl)

func open(gem: Dictionary, target: Dictionary={}) -> void:
	var bag = get_parent()
	source = gem.duplicate()
	pick.clear()
	candidates.clear()
	jewel.texture = Art.texture(gem.tpl)
	cost.text = "%s ×1    目标等级 %s\n必定成功 · 无需 AQUA · 保留刻纹"%[bag.template(gem.tpl).name,RANGES.get(gem.tpl,"")]
	title="宝石镶嵌" if Art.stone(gem.tpl) else ("装备追加" if gem.tpl==Art.ADD else "宝石强化")
	ok_button_text="确认"+title.right(2)
	cost.modulate=Color(Art.colors_for(gem.tpl)[0])
	if not RANGES.has(gem.tpl):
		cost.text=bag.template(gem.tpl).name+"  ×1    "+Art.effect(gem.tpl)+("\n镶嵌后无法取下，保留原有刻纹。" if Art.stone(gem.tpl) else "\n独立于强化等级，保留原有刻纹。")
	var selected := 0
	for box in [bag.GEAR,bag.BAG]:
		for slot in range(48):
			var row: Dictionary = bag.equipped.get(slot,{}) if box==bag.GEAR else bag.items.get(slot,{})
			if not accepts(gem.tpl,row):
				continue
			if not target.is_empty() and row.iid==target.iid:
				selected = candidates.size()
			candidates.append(row.duplicate())
			var location := "穿戴" if row.box==bag.GEAR else "行囊 %d"%(row.slot+1)
			pick.add_item("%s  ·  %s  %s  +%d"%[location,Mark.NAMES[Mark.grade(row)],bag.template(row.tpl).get("name","装备"),row.get("plus",0)])
	pick.visible = not candidates.is_empty()
	get_ok_button().disabled = candidates.is_empty()
	if candidates.is_empty():
		detail.text = "没有符合此档位的武器、防具或披风。\n损坏的装备须先修理。"
		detail.modulate = Color("f5c79d")
	else:
		pick.select(selected)
		show_stats(selected)
	popup_centered()

func show_stats(index: int) -> void:
	var bag = get_parent()
	var target: Dictionary = candidates[index]
	var slot: int = bag.template(target.tpl).get("slot",0)
	if Art.stone(source.tpl) or source.tpl==Art.ADD:
		detail.text=("镶嵌至第 %d 孔"%(2 if target.get("j1",0) else 1) if Art.stone(source.tpl) else "追加  +%d  →  +%d"%[target.addition,target.addition+4])+"\n"+("使用绑定宝石后，此装备将绑定角色" if source.get("bound",0) else "不改变绑定状态")
		detail.modulate=Color("ffda88")
		return
	var result := target.duplicate()
	result.plus = target.get("plus",0)+1
	result.bound = maxi(target.get("bound",0),source.get("bound",0))
	var note := "不改变绑定状态"
	if result.bound and not target.get("bound",0):
		note = "使用绑定宝石后，此装备将绑定角色"
	detail.text = "+%d  →  +%d     %s  %d  →  %d\n%s"%[result.plus-1,result.plus,"攻击" if slot==1 else "护甲",Mark.stat(target,slot),Mark.stat(result,slot),note]
	detail.modulate = Color(Mark.PLUS[result.plus])

func submit() -> void:
	var bag = get_parent()
	if pick.selected<0 or pick.selected>=candidates.size():
		return
	var target: Dictionary = candidates[pick.selected]
	if bag.page!=bag.BAG or bag.storing() or bag.trading() or not bag.current(source) or not bag.current(target):
		bag.feedback = "物品有变化，请重新选择"
		bag.queue_redraw()
		return
	pending = target
	bag.host._move_item(14,bag.BAG,source.slot,target.box,target.slot,target)

func observe(rows: Array) -> void:
	if pending.is_empty():
		return
	for row in rows:
		if row.iid!=pending.iid or row.rev==pending.rev:
			continue
		if row.get("addition",0)>pending.get("addition",0) or row.get("j1",0)!=pending.get("j1",0) or row.get("j2",0)!=pending.get("j2",0):
			var badge=get_parent()
			badge.host.field_mouse.notice("追加成功  +%d"%row.addition if row.addition>pending.addition else "宝石已镶嵌")
		elif row.get("plus",0)==pending.get("plus",0)+1:
			var bag = get_parent()
			bag.feedback = "强化成功 · %s +%d"%[bag.template(row.tpl).get("name","装备"),row.plus]
			bag.host.field_mouse.notice(bag.feedback)
		pending = {}
		return
