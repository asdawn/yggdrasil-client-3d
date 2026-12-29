extends "res://ui/guard_forge.gd"
## The coupon and the two engraved pieces share the smith's quote lifecycle.
const COUPONS := [2000021,2000022,2000023]
const FIRST := [2000031,2000033,2000035]
const SECOND := [2000032,2000034,2000036]
var redeem := false
var tabs: Array[Button]=[]
var icons: Array[TextureRect]=[]
var pairs: Array[TextureRect]=[]

func setup(s,sheet,text,_combine:=false) -> void:
	host=s
	product_grade=0
	text.hide()
	name="PatternForge"
	position=Vector2(16,0)
	size=Vector2(352,426)
	sheet.add_child(self)
	for i in 2:
		var tab:=Button.new()
		tab.text=["制作配方券","兑换双孔纹片"][i]
		tab.pressed.connect(switch_mode.bind(i==1))
		place(tab,Rect2(i*180,0,172,35),15)
		tabs.append(tab)
	for i in 3:
		var tile:=Button.new()
		tile.pressed.connect(select.bind(i))
		place(tile,Rect2(i*119,43,113,77))
		buttons.append(tile)
		for side in 2:
			var glyph:=TextureRect.new()
			glyph.mouse_filter=MOUSE_FILTER_IGNORE
			glyph.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			glyph.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			place(glyph,Rect2(i*119+14+side*44,47,41,41))
			pairs.append(glyph)
	place(compare,Rect2(0,124,352,26),15)
	compare.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	compare.add_theme_color_override("font_color",GOLD)
	for i in 2:
		var icon:=TextureRect.new()
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		place(icon,Rect2(4,153+i*36,32,32))
		icons.append(icon)
		var line:=Label.new()
		place(line,Rect2(45,153+i*36,306,32))
		costs.append(line)
	place(fee,Rect2(4,226,344,30),15)
	place(status,Rect2(4,258,344,78))
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	place(confirm,Rect2(0,342,352,42),16)
	confirm.pressed.connect(submit)
	var note:=Label.new()
	place(note,Rect2(0,390,352,30),13)
	note.text="行囊内绑定材料优先使用。已有纹片可直接刻入。"
	note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_color_override("font_color",Color("cabda8"))
	host.equipment_ready.connect(snapshot)
	switch_mode(false)

func available() -> bool:
	return host.pattern_enabled and host.hp>0 and host.floor_id==0 and host.map_view.map_key=="royalia" and host._near_smith(host.map_view.here)

func pair_name(i: int) -> String:
	return Mark.RUNES[2*i]+" + "+Mark.RUNES[2*i+1]

func switch_mode(exchange: bool) -> void:
	if stage==Stage.SETTLE:
		return
	redeem=exchange
	selected=-1
	recipe_base=521 if redeem else 511
	amount=3000 if redeem else 2000
	products=FIRST if redeem else COUPONS
	second_products=SECOND if redeem else []
	needs=[1,2] if redeem else [3,2]
	ingredients=[COUPONS[0] if redeem else 2000009,2000008]
	for i in buttons.size():
		var tile:=buttons[i]
		tile.text="\n\n"+(pair_name(i) if redeem else Bag.template(COUPONS[i]).name)
		tile.tooltip_text="%s   →   %s\n按此顺序刻入白色主手，%s"%[Bag.template(COUPONS[i]).name,pair_name(i),Mark.PAIRS[i]]
		var first:=pairs[2*i]
		first.position.x=i*119+(14 if redeem else 36)
		first.texture=Mark.Elven.texture(FIRST[i]) if redeem else Loot.portrait(COUPONS[i])
		pairs[2*i+1].texture=Mark.Elven.texture(SECOND[i])
		pairs[2*i+1].visible=redeem
	reset()

func from_item(tpl: int) -> void:
	if stage==Stage.SETTLE:
		return
	switch_mode(tpl in COUPONS)
	if redeem:
		select(COUPONS.find(tpl))

func select(i: int) -> void:
	if i<0 or i>=products.size() or stage==Stage.SETTLE or host.collecting_people or not is_visible_in_tree():
		return
	if redeem:
		ingredients[0]=COUPONS[i]
	super.select(i)

func refresh(message:="",warning:=false) -> void:
	near=available()
	var busy:=stage==Stage.SETTLE
	for i in tabs.size():
		tabs[i].disabled=busy
		tabs[i].add_theme_color_override("font_color",GOLD if i==int(redeem) else Color("b8b4ae"))
	for i in buttons.size():
		buttons[i].disabled=busy
		buttons[i].add_theme_color_override("font_color",OKAY if i==selected else GOLD)
		for side in 2:
			pairs[2*i+side].modulate=Color.WHITE if selected<0 or i==selected else Color("a19c94")
	compare.text="选一组纹片查看所需配方券" if redeem else "选择配方券，确认后才会扣费"
	if selected>=0:
		compare.text=pair_name(selected)+"    ·    "+Mark.PAIRS[selected] if redeem else "此券可兑换    "+pair_name(selected)
	var shortage:=false
	for i in ingredients.size():
		var tpl: int=ingredients[i]
		var qty: int=rows[i].have if rows.has(i) else stock(tpl)
		if stage==Stage.DELIVERED:
			show_spent(i,qty)
			continue
		var lack: int=needs[i]-qty
		var hint: String="缺 %d"%lack if lack>0 else ("含绑定" if rows.has(i) and rows[i].bound else "足够")
		icons[i].texture=Loot.portrait(tpl)
		costs[i].text="%s   ×%d    持有 %d    %s"%[Bag.template(tpl).name,needs[i],qty,hint]
		costs[i].add_theme_color_override("font_color",WARN if lack>0 else OKAY)
		if redeem and selected<0 and i==0:
			icons[i].texture=null
			costs[i].text="持券    风弓 %d    岩盾 %d    潮器 %d"%[stock(COUPONS[0]),stock(COUPONS[1]),stock(COUPONS[2])]
			costs[i].add_theme_color_override("font_color",GOLD)
		else:
			shortage=shortage or lack>0
	var paid:=stage==Stage.DELIVERED
	var poor: bool=host.coins<amount and not paid
	fee.text="%s %d AQUA    余额 %d"%["已支付" if paid else "费用",amount,host.coins]
	if poor:
		fee.text="费用 %d AQUA    还差 %d"%[amount,amount-host.coins]
	fee.add_theme_color_override("font_color",WARN if poor else GOLD)
	confirm.disabled=true
	confirm.text="请选择成品" if selected<0 else "请重新选择成品询价"
	if busy:
		message="正在结算，请等待铁匠交付。"
		confirm.text="正在结算"
	elif paid or stage==Stage.REVIEW:
		var result: String=pair_name(selected)+" 各 1 枚" if redeem else Bag.template(products[selected]).name+" ×1"
		var kind: String=("两枚均绑定" if redeem else "角色绑定") if binding else "未绑定"
		message=("已放入行囊" if paid else "将获得")+"   "+result+"\n"+kind+("，仅可存入个人仓库。" if binding else "，可存入账号共享页。")
		confirm.text="已交付" if paid else "确认%s   ·   %d AQUA"%["兑换" if redeem else "制券",amount]
		confirm.disabled=paid or poor or shortage or not near
		if not paid:
			fee.text+=" → %d"%(host.coins-amount)
	elif not near:
		message="请靠近迈锡尼的铁匠，再选择成品。"
		warning=true
	elif stage in [Stage.REQUEST,Stage.COST]:
		message="正在核对材料、成品和行囊空间…"
		confirm.text="等待报价"
	elif message.is_empty():
		message="每张配方券可兑换两枚指定纹片。确认后不可撤销。" if redeem else "克诺索斯·回廊可掉落配方残片。拆解普通猎场装备可得刻纹粉。"
		if selected>=0 and (shortage or poor):
			confirm.text="材料不足" if shortage else "余额不足"
			warning=true
	if warning and redeem and "格位" in message:
		message="行囊无法同时放下两枚纹片。请腾出格位后重新询价，未扣费。"
	status.text=message
	status.add_theme_color_override("font_color",WARN if warning else Color("f4ead5"))
