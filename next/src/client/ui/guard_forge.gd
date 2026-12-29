extends Control
## Only the gate can select ingredient stacks and settle an order.
const Bag = preload("res://ui/satchel.gd")
const Mark = preload("res://ui/inscription.gd")
const Loot = preload("res://view/loot.gd")
var harmony := false
var exchange := false
var feather := false
var products := Bag.GUARD_GEAR
var second_products := []
var product_grade := 6
var recipe_base := 532
var shards: Array[TextureRect]=[]
var ingredients := [2000011,2000008]
var needs := [2,8]
var amount := 50000
const GOLD := Color("f6d493")
const OKAY := Color("8be1c8")
const WARN := Color("ff9982")

enum Stage {IDLE, REQUEST, COST, REVIEW, SETTLE, DELIVERED}
var host
var stage := Stage.IDLE
var selected := -1
var buttons: Array[Button]=[]
var costs: Array[Label]=[]
var compare := Label.new()
var status := Label.new()
var fee := Label.new()
var confirm := Button.new()
var request := 0
var quote := 0
var version := 0
var wallet := 0
var bag := 0
var binding := 0
var expires := 0
var rows := {}
var near := false

func place(node: Control,rect: Rect2,px:=14) -> void:
	add_child(node)
	node.position=rect.position
	node.size=rect.size
	node.add_theme_font_size_override("font_size",px)
	if node is Label:
		node.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		node.mouse_filter=MOUSE_FILTER_IGNORE

func setup(s,sheet,text,combine:=false) -> void:
	host=s
	harmony=combine
	if harmony:
		products=[2000003 if exchange else 2000004]
		recipe_base=504 if exchange else 501
		product_grade=0
		ingredients=[2000011 if exchange else 2000003]
		needs=[4 if exchange else 3]
		amount=0
	elif feather:
		products=[Mark.FEATHER_CLOAK]
		recipe_base=531
		product_grade=1
		ingredients=[2000010,2000008]
		needs=[3,4]
		amount=10000
	text.hide()
	name="GuardForge"
	position=Vector2(16,0)
	size=Vector2(352,426)
	sheet.add_child(self)
	var title:=Label.new()
	place(title,Rect2(0,0,352,28))
	title.text="点击谐音石预览合成    ·    确认后才消耗碎片" if harmony else "选择成品询价     ·     卫队套装     ·     Lv.110 可穿"
	if feather:
		title.text="点击披风询价    ·    可提前打造，Lv.80 可穿"
		var source:=Label.new()
		place(source,Rect2(123,32,225,88))
		source.text="阿卡狄亚 · 古树林、腐化林地\n击败精英更容易获得林羽材\n拆解装备可获得刻纹粉"
		source.add_theme_color_override("font_color",Color("cabda8"))
	if harmony:
		if exchange:
			title.text="点击谐音碎片预览    ·    确认后才消耗图样"
		var side:=36 if exchange else 46
		for i in needs[0]:
			var shard:=TextureRect.new()
			shard.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			shard.texture=Loot.portrait(ingredients[0])
			place(shard,Rect2(5+i*(side+6),76-side/2,side,side))
			shards.append(shard)
		var arrow:=Label.new()
		arrow.text="→"
		arrow.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		arrow.add_theme_color_override("font_color",GOLD)
		place(arrow,Rect2(164,32,56,88),26)
		var source:=Label.new()
		source.text="高塔第 3、6、9 层各可获得一份碎片"
		if exchange:
			source.text="每 3 份绑定碎片可合成 1 颗谐音石" if host.live_job==90 else "锻造每件卫队装备还需 2 张图样，请预留"
		source.add_theme_color_override("font_color",Color("cabda8"))
		place(source,Rect2(5,190,340,32))
	title.add_theme_color_override("font_color",GOLD)
	for i in products.size():
		var tile:=Button.new()
		var info:=Bag.template(products[i])
		tile.text="林羽披风" if feather else info.name.get_slice("·",0)
		tile.icon=Loot.Gems.texture(products[i]) if harmony and not exchange else Loot.portrait(products[i])
		tile.expand_icon=true
		tile.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		tile.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
		tile.add_theme_constant_override("icon_max_width",56)
		tile.pressed.connect(select.bind(i))
		place(tile,Rect2(235 if harmony else i*119,32,113,88))
		buttons.append(tile)
	place(compare,Rect2(0,122,352,28),15)
	compare.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	compare.add_theme_color_override("font_color",OKAY)
	for i in ingredients.size():
		var y:=154+i*36
		var icon:=TextureRect.new()
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture=Loot.portrait(ingredients[i])
		place(icon,Rect2(5,y,32,32))
		var line:=Label.new()
		place(line,Rect2(45,y,306,32))
		costs.append(line)
	place(fee,Rect2(4,228,344,30),15)
	place(status,Rect2(4,260,344,76))
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	place(confirm,Rect2(0,344,352,42),16)
	confirm.pressed.connect(submit)
	var note:=Label.new()
	place(note,Rect2(0,390,352,28),13)
	note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	note.text="只用行囊内绑定碎片。个人仓和暂存中的请先取回。" if harmony else "材料取自行囊，优先消耗绑定材料。锻造不可撤销。"
	if exchange:
		note.text="只消耗行囊内绑定图样。未绑定的图样不会被使用。"
	note.add_theme_color_override("font_color",Color("cabda8"))
	host.equipment_ready.connect(snapshot)
	refresh()

func available() -> bool:
	var enabled: bool=host.harmony_enabled if harmony else host.guard_enabled and host.live_job!=90
	if exchange:
		enabled=host.guard_exchange_enabled
	if feather:
		enabled=host.feather_enabled and host.live_job in range(1,6)
	return enabled and host.hp>0 and host.floor_id==0 and host.map_view.map_key=="royalia" and host._near_smith(host.map_view.here)

func stock(tpl: int) -> int:
	var count:=0
	for cell in host.cells:
		if cell.box!=1 or cell.tpl!=tpl or cell.get("bound",0) not in [0,1]:
			continue
		if (harmony and cell.bound!=1) or cell.qty<1 or cell.qty>999 or cell.slot<0 or cell.slot>=48:
			continue
		if not (cell.grade or cell.plus or cell.r1 or cell.r2 or cell.dur or cell.max_dur):
			count+=cell.qty
	return count

func show_spent(i: int,qty: int) -> void:
	costs[i].text="%s    已用 %d    剩余 %d"%[Bag.template(ingredients[i]).name,needs[i],qty]
	costs[i].add_theme_color_override("font_color",OKAY)

func show_comparison() -> void:
	if harmony:
		compare.text="绑定卫队图样 ×4   →   绑定谐音碎片 ×1" if exchange else "绑定碎片 ×3   →   绑定谐音石 ×1"
		var have:=stock(ingredients[0])
		for i in shards.size():
			shards[i].modulate=Color.WHITE if i<have else Color("79797877")
		return
	if selected<0:
		compare.text="披风·80    素胚    护甲 13    可强化" if feather else "披风、胸甲或手套，任选一件"
		return
	var tpl: int=products[selected]
	var slot: int=Bag.template(tpl).slot
	var prior:=0
	for cell in host.cells:
		if cell.box==2 and cell.slot==slot:
			prior=Mark.stat(cell,slot)
			break
	var armour:=Mark.stat({"tpl":tpl,"grade":product_grade,"dur":1000,"max_dur":1000},slot)
	compare.text="%s    护甲 %d    换装 %+d"%[buttons[selected].text,armour,armour-prior]

func refresh(message:="",warning:=false) -> void:
	near=available()
	for i in buttons.size():
		var tile:=buttons[i]
		tile.disabled=stage==Stage.SETTLE
		tile.add_theme_color_override("font_color",OKAY if i==selected else GOLD)
		tile.modulate=Color.WHITE if i==selected or selected<0 else Color("b3b1ab")
	show_comparison()
	var shortage:=false
	for i in ingredients.size():
		var qty: int=rows[i].have if rows.has(i) else stock(ingredients[i])
		if stage==Stage.DELIVERED:
			show_spent(i,qty)
			continue
		var lack: int=needs[i]-qty
		var hint: String="缺 %d"%lack if lack>0 else ("含绑定" if rows.has(i) and rows[i].bound else "足够")
		costs[i].text="%s   ×%d       持有 %d    %s"%[Bag.template(ingredients[i]).name,needs[i],qty,hint]
		if exchange:
			costs[i].text="行囊内绑定图样    %d    ·    %s"%[qty,"还差 %d 张"%lack if lack>0 else "换后剩 %d 张"%(qty-needs[i])]
		elif harmony:
			costs[i].text="行囊内可用碎片    %d    ·    %s"%[qty,"还差 %d 份"%lack if lack>0 else "材料足够"]
		costs[i].add_theme_color_override("font_color",WARN if lack>0 else OKAY)
		shortage=shortage or lack>0
	var price_label:="%d,000 AQUA"%(amount/1000)
	fee.text="费用 %s    余额 %d"%[price_label,host.coins]
	if harmony:
		fee.text="%s    ·    余额 %d AQUA"%["免费兑换" if exchange else "免费合成",host.coins]
	elif stage==Stage.DELIVERED:
		fee.text="已支付 %s    余额 %d"%[price_label,host.coins]
	elif host.coins<amount:
		fee.text="费用 %s    还差 %d"%[price_label,amount-host.coins]
	elif stage==Stage.REVIEW:
		fee.text+=" → %d"%(host.coins-amount)
	fee.add_theme_color_override("font_color",WARN if host.coins<amount and stage!=Stage.DELIVERED else GOLD)
	confirm.disabled=true
	confirm.text="请选择成品" if selected<0 else "请重新选择成品询价"
	if shortage or host.coins<amount:
		confirm.text="材料不足" if shortage else "余额不足"
	if stage==Stage.SETTLE:
		message="正在合成，请等待铁匠交付。" if harmony else "正在锻造，请等待铁匠交付。"
		if exchange:
			message="正在兑换，请等待铁匠交付。"
		confirm.text="正在结算"
	elif stage==Stage.DELIVERED:
		message="已合成 1 颗绑定谐音石，已放入行囊。" if harmony else "已锻造%s，成品已放入行囊。"%buttons[selected].text
		if exchange:
			message="已兑换 1 份绑定谐音碎片，已放入行囊。"
		if feather:
			message="已将「%s」放入行囊。%s"%[Bag.template(products[selected]).name,"已绑定本角色。" if binding else "首次穿戴后绑定。"]
		confirm.text="已交付"
	elif not near:
		message="英灵使用固定装备。" if host.live_job==90 and not harmony else "请靠近迈锡尼的铁匠。"
		warning=true
	elif stage in [Stage.REQUEST,Stage.COST]:
		message="正在核对材料及成品绑定…"
		confirm.text="等待报价"
	elif stage==Stage.REVIEW:
		var result: String="锻造后角色绑定" if binding else "首次穿戴后绑定"
		message="%s  ·  %s\n消耗以上材料和费用，成品放入行囊。"%[buttons[selected].text,result]
		if feather:
			message="成品「%s」  ·  %s\n消耗材料后，行囊需留出%s。"%[Bag.template(products[selected]).name,result,"连续 2×3 格" if host.sized_bag else "一个空格"]
		confirm.text="确认锻造%s  ·  %s"%[buttons[selected].text,price_label]
		if exchange:
			message="将消耗 4 张绑定卫队图样，获得 1 份绑定谐音碎片。\n兑换后不可撤销。"
			confirm.text="确认兑换谐音碎片  ·  免费"
		elif harmony:
			message="将消耗 3 份绑定碎片，获得 1 颗绑定谐音石。\n合成后不可撤销。"
			confirm.text="确认合成谐音石  ·  免费"
		confirm.disabled=shortage or host.coins<amount
	elif exchange and message.is_empty():
		message="点击右上方的谐音碎片查看用料。每次只兑换一份。"
		if shortage:
			message="行囊内绑定图样不足。通关高塔十层可得图样，个人仓或暂存中的请先取回。"
			warning=true
	elif harmony and message.is_empty():
		message="谐音石可用于强化当前 +9 至 +14 的装备。点击右上方的成品查看本次用料。"
		if shortage:
			message="行囊内绑定碎片不足。请挑战高塔，或从个人仓和暂存页取回碎片。"
			warning=true
	elif feather and message.is_empty():
		message="可用宝石强化，无法刻纹。消耗材料后，行囊需留出"+("连续 2×3 格。" if host.sized_bag else "一个空格。")
		if shortage or host.coins<amount:
			message="材料或余额不足。请先取回仓库或暂存柜里的材料，再点击披风询价。"
			warning=true
	elif message.is_empty():
		message="高塔通关可获卫队图样。点击上方成品预览护甲变化，确认前不扣费。"
		if shortage or host.coins<amount:
			message="材料或余额不足。通关高塔十层或击败王座厅首领可得图样。刻纹粉可拆解装备获得，暂存的材料需先取回。"
			warning=true
	status.text=message
	status.add_theme_color_override("font_color",WARN if warning else Color("f4ead5"))

func reset(message:="",warning:=false) -> void:
	stage=Stage.IDLE
	rows.clear()
	request=0
	quote=0
	refresh(message,warning)

func select(i: int) -> void:
	if i<0 or i>=products.size() or stage==Stage.SETTLE or host.collecting_people or not is_visible_in_tree():
		return
	selected=i
	reset()
	if not near or host.coins<amount:
		return
	for pos in ingredients.size():
		if stock(ingredients[pos])<needs[pos]:
			return
	stage=Stage.REQUEST
	host.req_n+=1
	request=host.req_n
	bag=host.map_view.journal.rev
	wallet=host.wallet_rev
	expires=Time.get_ticks_msec()+5000
	refresh()
	host._send_price(request,5,recipe_base+i,1)

func price(body: PackedByteArray) -> void:
	if stage!=Stage.REQUEST or host._u32_of(body,1)!=host.live_scene or host._u32_of(body,29)!=request:
		return
	quote=host._q_of(body,7)
	version=host._q_of(body,9)
	binding=host._u8_of(body,33)
	var valid: bool=quote>0 and version>0 and selected>=0 and selected<products.size()
	valid=valid and host._q_of(body,12)==recipe_base+selected and host._q_of(body,14)==1
	valid=valid and host._u32_of(body,16)==1 and host._q_of(body,19)==amount and host._q_of(body,30)==wallet
	valid=valid and host._u32_of(body,32)==products[selected] and host._u8_of(body,34)==product_grade
	valid=valid and (binding==1 if harmony else binding in [0,1])
	# A missing amount or grade decodes as zero. A free recipe still
	# needs both halves of the quoted amount and an explicit grade.
	var fields: Dictionary=host._fields(body)
	if exchange:
		valid=valid and host._q_of(body,23)==0
		for tag in [12,13,14,15,23,24]:
			valid=valid and fields.has(tag) and fields[tag].size()==4
	# One coupon redeems both named shards. Reject partial, extra or
	# swapped outputs before exposing the confirmation button.
	if second_products.is_empty():
		valid=valid and not fields.has(35)
	else:
		valid=valid and fields.has(35) and fields[35].size()==4 and host._u32_of(body,35)==second_products[selected]
	for tag in [19,20,30,31,33,34]:
		if not fields.has(tag) or fields[tag].size()!=(4 if tag<32 else 1):
			valid=false
	if not valid:
		reset("报价已变化，请重新选择成品。",true)
		return
	stage=Stage.COST
	# Start at the request, so clock skew cannot extend the 30 s gate limit.
	expires+=25000

func cost(body: PackedByteArray) -> void:
	if stage!=Stage.COST or host._u32_of(body,1)!=host.live_scene or host._q_of(body,7)!=quote:
		return
	var pos: int=host._u16_of(body,9)-1
	var bound: int=host._u8_of(body,13)
	var fields: Dictionary=host._fields(body)
	if pos<0 or pos>=ingredients.size() or not fields.has(13) or fields[13].size()!=1 or bound>1 or (harmony and bound!=1):
		reset("材料清单不完整，请重新询价。",true)
		return
	var have: int=host._u32_of(body,12)
	if rows.has(pos) or host._u32_of(body,10)!=ingredients[pos] or host._u32_of(body,11)!=needs[pos] or have<needs[pos] or (exchange and have!=stock(ingredients[pos])):
		reset("材料已变化，请重新询价。",true)
		return
	rows[pos]={"have":have,"bound":bound}
	if rows.size()==ingredients.size():
		if binding!=int(rows.values().any(func(row):return row.bound==1)):
			reset("成品绑定已变化，请重新询价。",true)
			return
		stage=Stage.REVIEW
		refresh()

func changed() -> bool:
	return wallet!=host.wallet_rev or bag!=host.map_view.journal.rev or not available()

func submit() -> void:
	if stage!=Stage.REVIEW or confirm.disabled or host.collecting_people or not is_visible_in_tree():
		return
	if changed() or host.coins<amount or Time.get_ticks_msec()>=expires:
		reset("背包、余额或报价已变化，请重新询价。",true)
		return
	stage=Stage.SETTLE
	refresh()
	host._send_confirmation(quote,version,wallet)

func rejected(req: int,code: int) -> bool:
	if stage==Stage.IDLE or (req!=request and not (stage==Stage.SETTLE and req==0)):
		return false
	var reason: String={1008:"物品或余额已变化",1011:"报价已过期",1012:"请先腾出行囊格位",1013:"AQUA 不足",1014:"请走近王都铁匠",1018:"材料不足或条件不符",1021:"材料绑定限制"}.get(code,"锻造条件不符")
	if code==1012 and feather and host.sized_bag:
		reason="请整理行囊，留出连续 2×3 格"
	reset(reason+"，请重新询价。",true)
	return true

func snapshot() -> void:
	if stage==Stage.SETTLE:
		if host.trade_done==quote:
			stage=Stage.DELIVERED
			request=0
			quote=0
			rows.clear()
			refresh()
		return
	if stage==Stage.DELIVERED:
		refresh()
	elif stage!=Stage.IDLE and changed():
		reset("物品或余额已变化，请重新询价。",true)
	elif stage==Stage.IDLE:
		refresh()

func _process(_delta: float) -> void:
	if stage in [Stage.REQUEST,Stage.COST,Stage.REVIEW] and Time.get_ticks_msec()>=expires:
		reset("报价已过期，请重新选择成品。",true)
	elif stage!=Stage.SETTLE and near!=available():
		reset()
