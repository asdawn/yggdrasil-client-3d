extends Control
## Explicit ordered inputs. Filling a recipe is a preview, never a purchase.
const Lex = preload("res://ui/elven.gd")
const GOLD := Color("efcf87")
const MINT := Color("8ce7cc")
const WARN := Color("ffad88")
var host
var picker := OptionButton.new()
var output := TextureRect.new()
var description := Label.new()
var recipe := Label.new()
var sequence := Label.new()
var status := Label.new()
var confirm := Button.new()
var keys: Array[Button] = []
var order := []
var counts := {}
var sources := {}
var selected := 6
var pending := {}
var preview: Array=[]
var expires := 0
var near := false

func place(node: Control, x: int, y: int, w: int, h: int, font:=14) -> void:
	add_child(node)
	node.position = Vector2(x,y)
	node.size = Vector2(w,h)
	node.add_theme_font_size_override("font_size",font)

func action(title: String, x: int, w: int, callback: Callable) -> void:
	var b := Button.new()
	b.text = title
	b.pressed.connect(callback)
	place(b,x,390,w,36)

func setup(s, sheet, text) -> void:
	name = "ElvenCraft"
	host = s
	text.hide()
	sheet.add_child(self)
	position = Vector2(12,4)
	size = Vector2(344,430)
	picker.fit_to_longest_item = false
	place(picker,0,0,344,32,15)
	for i in range(6,42):
		var item: Dictionary = Lex.ROWS[i]
		var group := "大型护身符" if i>=36 else "第 %d 阶纹片"%(i/6+1)
		picker.add_item("%s  ·  %s    %d AQUA"%[group,item.label,item.fee])
	picker.item_selected.connect(choose)
	output.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	output.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	place(output,0,40,44,44)
	place(description,52,37,292,45)
	description.add_theme_color_override("font_color",GOLD)
	place(recipe,0,84,344,22,13)
	recipe.add_theme_color_override("font_color",MINT)
	for i in 36:
		var b := Button.new()
		place(b,(i%6)*58,111+(i/6)*34,54,31,12)
		b.icon = Lex.texture(Lex.ROWS[i].tpl)
		b.add_theme_constant_override("icon_max_width",23)
		b.add_theme_constant_override("h_separation",2)
		b.clip_text = true
		b.pressed.connect(append_letter.bind(i))
		keys.append(b)
	place(sequence,0,317,344,22,13)
	place(status,0,342,344,43,13)
	action("按谱放入",0,84,fill)
	action("撤回",88,57,undo)
	action("清空",149,56,reset)
	confirm.text = "确认合成"
	place(confirm,209,390,135,36,15)
	confirm.pressed.connect(submit)
	host.equipment_ready.connect(refresh)
	near = at_smith()
	choose(0)

func at_smith() -> bool:
	return host.map_view.map_key=="sylvan" and host.floor_id==0 and host.hp>0 and host._cheb(host.map_view.here,Vector2i(27,35))<=2

func _process(_delta: float) -> void:
	if near!=at_smith() or (not pending.is_empty() and Time.get_ticks_msec()>expires):
		near = at_smith()
		refresh()

func names(letters: Array) -> String:
	var parts := PackedStringArray()
	for i in letters:
		parts.append(Lex.ROWS[i].label)
	return " → ".join(parts) if letters.size()<=3 else "→".join(parts)

func choose(idx: int) -> void:
	selected = idx+6
	picker.select(idx)
	var item: Dictionary = Lex.ROWS[selected]
	output.texture = Lex.texture(item.tpl)
	description.text = item.effect+"\n"
	if selected>=36:
		description.text += "行囊最前一枚生效，入库即停用。"
	else:
		description.text += "%s · 同阶正序 %s"%[item.letter,item.pair]
	recipe.text = "配方   "+names(item.order)
	reset()

func fill() -> void:
	preview.clear()
	order = Lex.ROWS[selected].order.duplicate()
	refresh()

func append_letter(i: int) -> void:
	if order.size()<6:
		order.append(i)
		refresh()

func undo() -> void:
	if not order.is_empty():
		order.pop_back()
		refresh()

func reset() -> void:
	preview.clear()
	order.clear()
	refresh()

func stock() -> void:
	counts.clear()
	sources.clear()
	for cell in host.cells:
		var i := Lex.index(cell.tpl)
		if i<0 or i>=36 or not Lex.usable(cell):
			continue
		counts[i] = counts.get(i,0)+cell.qty
		if Lex.before(cell,sources.get(i,{})):
			sources[i] = cell

func owned(tpl: int,bound: int) -> int:
	var total:=0
	for item in host.cells:
		if item.tpl==tpl and item.get("bound",0)==bound and Lex.usable(item):
			total+=item.qty
	return total

func refresh() -> void:
	if host.collecting_people:
		confirm.disabled=true
		return
	stock()
	var result := ""
	if not pending.is_empty():
		if not host.cells.any(func(c):return c.box==1 and c.iid==pending.id and c.rev==pending.rev):
			if owned(pending.tpl,pending.bound)>pending.before:
				result = "已合成 "+Lex.row(pending.tpl).label+("（绑定）" if pending.bound else "（未绑定）")
			else:
				result = "材料已变化，请核对行囊"
			order.clear()
			pending.clear()
		elif Time.get_ticks_msec()>expires:
			result = "请核对材料、空位和 AQUA"
			order.clear()
			pending.clear()
	picker.disabled = not pending.is_empty()
	var item: Dictionary = Lex.ROWS[selected]
	var parts:=Lex.plan(host.cells,order) if order==item.order and pending.is_empty() else []
	var stale: bool=not preview.is_empty() and order==item.order and preview!=parts and pending.is_empty()
	if stale:
		order.clear()
		parts.clear()
	preview=parts
	var bound:=0
	for part in preview:
		if part.bound:
			bound+=part.take
	var missing := PackedStringArray()
	for i in 36:
		var b := keys[i]
		var n: int = counts.get(i,0)
		var need: int = item.order.count(i)
		var letter: Dictionary = Lex.ROWS[i]
		b.text = str(n) if n<100 else "99+"
		b.tooltip_text = "%s · %s ×%d\n%s"%[letter.label,letter.letter,n,letter.effect]
		b.modulate = (MINT if n>=need else WARN) if need>0 else (Color.WHITE if n else Color("787e87"))
		if need>n:
			missing.append("%s×%d"%[letter.label,need-n])
	sequence.text = "放入   "+names(order) if not order.is_empty() else "按顺序点选纹片，或按谱放入。"
	var reason := ""
	if not pending.is_empty():
		reason = "等待铁匠回应…"
	elif stale:
		reason = "材料已变化，请重新放入"
	elif not near:
		reason = "请靠近艾露森铁匠（27，35）"
	elif not order.is_empty() and order!=item.order.slice(0,order.size()):
		reason = "顺序不符，未消耗材料"
	elif not missing.is_empty():
		reason = "缺 "+" ".join(missing)
	elif host.coins<item.fee:
		reason = "AQUA 不足"
	elif order!=item.order or preview.is_empty():
		reason = "请按配方放入全部材料"
	confirm.disabled = not reason.is_empty()
	confirm.text = "合成 · %d AQUA"%item.fee
	status.add_theme_color_override("font_color",MINT if reason.is_empty() else WARN)
	var label:="成品绑定" if bound else "成品未绑定"
	var cost:="消耗  绑定 %d 枚 + 未绑定 %d 枚  →  %s"%[bound,order.size()-bound,label]
	status.text = ("AQUA %d    "%host.coins)+result+"\n"+(cost if reason.is_empty() else reason)

func submit() -> void:
	if preview.is_empty() or not pending.is_empty():
		return
	near = at_smith()
	refresh()
	if confirm.disabled:
		return
	var source: Dictionary = sources[order[0]]
	var item: Dictionary = Lex.ROWS[selected]
	var bind:=int(preview.any(func(row):return row.bound==1))
	pending = {"id":source.iid,"rev":source.rev,"tpl":item.tpl,"bound":bind,"before":owned(item.tpl,bind)}
	preview.clear()
	expires = Time.get_ticks_msec()+3000
	host._move_item(15,1,source.slot,1,item.tpl,{"iid":Lex.pattern(order),"rev":item.fee})
	refresh()
