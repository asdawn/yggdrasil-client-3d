extends Control
## Shares one portrait with the full equipment page. Slots here are always
## equipment IDs, kept separate from the identically numbered bag cells.
const HEIGHT := 138
const FRAME := Rect2(117,0,134,136)
const RESET := Rect2(312,92,40,40)
const LEFT := [1,2,5,10,8,9]
const RIGHT := [3,4,6,7,11]
var bag
var over := -1

func setup(owner_bag) -> void:
	bag=owner_bag
	position=Vector2(16,0)
	size=Vector2(368,HEIGHT)
	mouse_exited.connect(clear_hover)

func clear_hover() -> void:
	over=-1
	queue_redraw()

func slot_rect(slot: int) -> Rect2:
	var left:=slot in LEFT
	var index:=LEFT.find(slot) if left else RIGHT.find(slot)
	return Rect2((16 if left else 266)+46*(index%2),4+44*(index/2),40,40)

func at(point: Vector2) -> int:
	for id in bag.DOLL:
		if slot_rect(id).has_point(point):
			return id
	return -1

func _get_tooltip(point: Vector2) -> String:
	if RESET.has_point(point):
		return "恢复默认朝向"
	var id:=at(point)
	if id<0:
		return "按住左键旋转，双击复位。点「装备」可放大查看。" if FRAME.has_point(point) else ""
	var label: String=bag.Icons.SLOTS[id]
	if not bag.equipped.has(id):
		return label+" · 空"
	var item: Dictionary=bag.equipped[id]
	var title: String=label+" · "+bag.template(item.tpl).name
	var hint: String=bag.gear_tip(item)
	return (hint+"\n" if not hint.is_empty() else "")+"左键拖回下方空格，右键自动卸下"

func _make_custom_tooltip(value:String) -> Control:
	return bag.hover_card(value,bag.equipped.get(at(get_local_mouse_position()),{}))

func _process(_dt:float) -> void:
	if visible and over>0 and not bag.Icons.Loot.Comfort.reduced:
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse or not bag.figure:
		return
	over=at(event.position)
	queue_redraw()
	if bag.figure.handle(event,over,FRAME,RESET):
		accept_event()
		return
	mouse_default_cursor_shape=CURSOR_DRAG if FRAME.has_point(event.position) else (CURSOR_POINTING_HAND if RESET.has_point(event.position) or bag.equipped.has(over) else CURSOR_ARROW)
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		accept_event()
		if bag.equipped.has(over):
			bag.select_worn(over)
			if event.button_index==MOUSE_BUTTON_RIGHT and bag.worn_slot==over:
				bag.activate()

func _get_drag_data(point: Vector2):
	var id:=at(point)
	if not bag.rack_enabled() or not bag.equipped.has(id):
		return null
	var row:Dictionary=bag.equipped[id]
	if not bag.current(row):
		return null
	bag.select_worn(id)
	var preview:=Label.new()
	var dims:Vector2i=bag.Grid.footprint(row.tpl,bag.template(row.tpl))
	preview.text="  %s  %d×%d  "%[bag.template(row.tpl).name,dims.x,dims.y]
	preview.add_theme_stylebox_override("normal",bag.host.Hud.button_style(Color("102030"),bag.Icons.GOLD))
	preview.add_theme_color_override("font_color",bag.Icons.GOLD)
	set_drag_preview(preview)
	return {"inventory":bag,"rack":self,"item":row,"layout":bag.grid}

# The portrait rotates. Use its vertical landmarks and the item's own slot
# for unambiguous hand, chest and jewellery targets regardless of facing.
func body_slot(point:Vector2,info:Dictionary) -> int:
	if not FRAME.has_point(point):
		return -1
	var slot:int=info.get("slot",0)
	var band:Vector2=Vector2.ZERO
	match slot:
		3: band=Vector2(5,34)
		4,11: band=Vector2(24,72)
		5,1,2: band=Vector2(32,93)
		6: band=Vector2(63,110)
		7: band=Vector2(94,135)
		8,9:
			band=Vector2(43,92)
			if bag.equipped.has(slot) and info.has("alt_slot") and not bag.equipped.has(info.alt_slot):
				slot=info.alt_slot
		10: band=Vector2(18,53)
	return slot if point.y>=band.x and point.y<=band.y else -1

func drop_slot(point: Vector2,data) -> int:
	if not data is Dictionary or data.get("inventory")!=bag or not data.has("item"):
		return -1
	if bag.storing() or bag.trading() or bag.page!=bag.BAG :
		return -1
	var row: Dictionary=data.item
	if row.box!=bag.BAG or not bag.current(row) or (data.has("layout") and data.layout!=bag.grid):
		return -1
	var info: Dictionary=bag.template(row.tpl)
	var id:=body_slot(point,info) if FRAME.has_point(point) else at(point)
	if id<1 or id not in [info.get("slot",0),info.get("alt_slot",0)] or not bag.command(row)[1]:
		return -1
	return id

func _can_drop_data(point: Vector2,data) -> bool:
	over=drop_slot(point,data)
	queue_redraw()
	return over>0

func _drop_data(point: Vector2,data) -> void:
	var id:=drop_slot(point,data)
	if id<0:
		return
	bag.select(data.item.slot)
	bag.chosen_side=id
	# Use the normal command, including the separate first-wear binding step.
	bag.activate()

func _draw() -> void:
	if not bag or not bag.figure or not bag.figure.actor:
		return
	var gold: Color=bag.Relic.accent(bag.hero)
	var center:=FRAME.get_center()
	draw_circle(center,64.,Color("0b1421c9"),true,-1,true)
	draw_arc(center,63.,0,TAU,80,Color(gold,.68),1.,true)
	draw_arc(center,59.,0,TAU,80,Color(gold,.26),1.,true)
	for i in 32:
		var ray:=Vector2.from_angle(TAU*i/32.)
		draw_line(center+ray*59.,center+ray*(54. if i%4==0 else 57.),Color(gold,.65),1.,true)
	draw_texture_rect(bag.figure.get_texture(),FRAME,false)
	var drag=get_viewport().gui_get_drag_data()
	for id in bag.DOLL:
		var row: Dictionary=bag.equipped.get(id,{})
		var box:=slot_rect(id)
		bag.Icons.tile(self,box,row,bag.template(row.tpl) if not row.is_empty() else {},id,id==bag.worn_slot,id==over)
		if drag is Dictionary and drag.get("inventory")==bag and drop_slot(box.get_center(),drag)==id:
			draw_rect(box.grow(1),bag.Icons.MINT,false,2)
			if id==over:
				draw_rect(box,Color(bag.Icons.MINT,.25))
	draw_rect(RESET,Color("503f2c") if RESET.has_point(get_local_mouse_position()) else Color("221e1a"))
	draw_rect(RESET,Color(gold,.72),false,1)
	draw_string(get_theme_font("font"),RESET.position+Vector2(0,25),"复位",HORIZONTAL_ALIGNMENT_CENTER,40,14,gold)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_DRAG_BEGIN,NOTIFICATION_DRAG_END]:
		queue_redraw()
