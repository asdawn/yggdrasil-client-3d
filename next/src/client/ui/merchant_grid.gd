extends Control
## The whole shelf is a sale target, including occupied and empty squares.
const Icons=preload("res://ui/item_art.gd")
const Grid=preload("res://ui/pack_grid.gd")
const PITCH:=33
class StockTile extends Button:
	var catalogue
	var row:Dictionary
	func _make_custom_tooltip(value:String) -> Control:
		return catalogue.hover_card(value,row)

var host
var bag
var selected:=1
var stock:=[]
var tabs:={}
var hint:=Label.new()
var family_goods:=false

func setup(s,sheet,families:Array,library) -> void:
	host=s
	bag=library
	family_goods=not families.is_empty()
	sheet.add_child(self)
	position=Vector2(18,180)
	size=Vector2(336,316)
	sheet.custom_minimum_size.y=500
	var potions:={}
	for level in ([1,20,40,60] if family_goods else [0]):
		var items:=[]
		if family_goods:
			var tab:=Button.new()
			tab.text="Lv.%d"%level
			tab.position=Vector2(tabs.size()*84,0)
			tab.size=Vector2(81,36)
			tab.pressed.connect(page.bind(level))
			add_child(tab)
			tabs[level]=tab
			for family in families:
				items.append(1000000+family*1000+level)
		else:
			items=[2100030,2100001,2100011,2100002,2100012,2100003,2100013]
			if s.mentor_enabled and s.map_view.map_key=="royalia":
				items.append(2000050)
		var layout:=Grid.new()
		for tpl in items:
			var info:Dictionary=bag.template(tpl)
			var dims:=Grid.footprint(tpl,info)
			var place:=Rect2i()
			for index in Grid.CAPACITY:
				var spot:=Grid.area(index,dims)
				if layout.fits(-1,spot):
					place=spot
					break
			assert(place.has_area())
			layout.place(tpl,place)
			var tile:=StockTile.new()
			tile.catalogue=bag
			tile.row={"tpl":tpl,"grade":1}
			add_child(tile)
			tile.position=Vector2(place.position)*PITCH+Vector2(0,46)
			tile.size=Vector2(place.size)*PITCH-Vector2(3,3)
			tile.set_meta("stock_id",tpl)
			tile.set_meta("level",level)
			tile.tooltip_text=info.name+("    ·    Lv.%d    %d×%d"%[level,dims.x,dims.y] if level else "")
			if info.get("outfit",0):
				tile.tooltip_text+="\n"+bag.requirements(info)+"\n五件同系列    会心与防御成功率 +5%"
			if tpl==2100030:
				tile.tooltip_text+="\n野外使用，选择返回的城市。"
			if tpl==2000050:
				tile.tooltip_text+="\n导师重配 · 绑定"
			tile.pressed.connect(s._server_price.bind(1,tpl,info.name))
			tile.draw.connect(paint.bind(tile,tpl,info))
			tile.set_drag_forwarding(Callable(),_can_drop_data,_drop_data)
			tile.mouse_entered.connect(describe.bind(tile))
			tile.mouse_exited.connect(describe.bind(null))
			stock.append(tile)
			if bag.group(tpl):
				potions[tpl]=tile
	if not family_goods and s.map_view.map_key=="arcana" and s.field_options&64:
		var books:=Button.new()
		add_child(books)
		books.text="魔法技能书    ·    Lv.60 以内"
		books.position=Vector2(0,179)
		books.size=Vector2(333,43)
		books.pressed.connect(s.request_market.bind(true))
	if not potions.is_empty():
		sheet.set_meta("potion_tiles",potions)
	add_child(hint)
	hint.position=Vector2(0,258)
	hint.size=Vector2(336,52)
	hint.mouse_filter=MOUSE_FILTER_IGNORE
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size",15)
	hint.add_theme_color_override("font_color",Color("efd297"))
	page(1 if family_goods else 0)
	describe(null)

func describe(tile) -> void:
	hint.text=(str(tile.tooltip_text).get_slice("\n",0) if tile else "点击商品询价，拖入行囊物品出售")+"\n按标价整组出售，暂存页可多选"

func page(value:int) -> void:
	selected=value
	for tile in stock:
		tile.visible=tile.get_meta("level")==value
	for key in tabs:
		tabs[key].disabled=key==value
	queue_redraw()

func _draw() -> void:
	for i in 60:
		Icons.tile(self,Rect2(Vector2(i%10,i/10)*PITCH+Vector2(0,46),Vector2(PITCH-3,PITCH-3)),{},{})
	if not family_goods:
		draw_string(get_theme_default_font(),Vector2(0,27),"道具货架    ·    药剂与旅行用品",HORIZONTAL_ALIGNMENT_CENTER,336,16,Color("e8c791"))

func paint(tile:Button,tpl:int,info:Dictionary) -> void:
	var item:={"tpl":tpl,"grade":1 if family_goods else 0,"qty":1,"bound":int(tpl==2000050),"plus":0}
	Icons.tile(tile,Rect2(Vector2.ZERO,tile.size),item,info,0,host.trade_object==tpl and host.trade_kind==1,tile.is_hovered())

func _process(_delta:float) -> void:
	if is_visible_in_tree() and not Icons.Loot.Comfort.reduced:
		for tile in stock:
			if tile.visible and tile.is_hovered():
				tile.queue_redraw()

func _can_drop_data(_point:Vector2,data) -> bool:
	return data is Dictionary and data.get("inventory")==host.satchel and is_instance_valid(host.satchel) and data.has("item") and host.satchel.current(data.item) and not host.collecting_people and host.trade_kind!=-1 and bag.sale_revision(data.item,host.field_sales_enabled,(host.field_options&32)!=0)>=0

func _drop_data(point:Vector2,data) -> void:
	if _can_drop_data(point,data):
		host._ask_sale(data.item,true)
