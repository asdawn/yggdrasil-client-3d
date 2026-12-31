extends Control
## Each tile refers to a server offer. The price and batch are echoed on commit.
const Shelf=preload("res://ui/merchant_grid.gd")
const Icons=preload("res://ui/item_art.gd")
const Grid=preload("res://ui/pack_grid.gd")
const Gems=preload("res://ui/gem_art.gd")
const SPELLS:=["","","雷爆","流星","冰陨"]
var host
var bag
var shop:=""
var tabs:=[]
var goods:=[]
var header:=Label.new()
var description:=Label.new()
var commit:=Button.new()
var current:={}
var preview
var selected_wallet:=0
var selected_bag:=0
var reload_once:=false

func setup(s,sheet,library,store:String) -> void:
	host=s
	bag=library
	shop=store
	sheet.add_child(self)
	sheet.custom_minimum_size.y=525
	position=Vector2(18,0)
	size=Vector2(340,520)
	add_child(header)
	header.position=Vector2(0,4)
	header.size=Vector2(340,30)
	header.add_theme_color_override("font_color",Color("edd49b"))
	header.add_theme_font_size_override("font_size",15)
	var groups:Array=["珍品","武备","秘宝"] if shop=="黑市商人" else (["购买宝石","三合一","魔法书"] if shop=="宝石商人" else [shop])
	for i in groups.size():
		var tab:=Button.new()
		tabs.append(tab)
		tab.text=groups[i]
		tab.position=Vector2(i*113,35)
		tab.size=Vector2(109,35)
		tab.pressed.connect(show_page.bind(i))
		add_child(tab)
	add_child(description)
	description.position=Vector2(0,300)
	description.size=Vector2(336,142)
	description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_color_override("font_color",Color("f6dba8"))
	description.add_theme_font_size_override("font_size",15)
	add_child(commit)
	commit.position=Vector2(0,452)
	commit.size=Vector2(336,45)
	commit.pressed.connect(buy)
	show_page(0)

func page_of(row:Dictionary) -> int:
	if shop=="黑市商人":
		return row.index/3
	if shop=="魔法书店":
		return 0 if row.book else -1
	return 2 if row.book else (1 if row.input else 0)

func show_page(index:int) -> void:
	for tile in goods:
		tile.hide()
		tile.queue_free()
	goods.clear()
	for i in tabs.size():
		tabs[i].disabled=i==index
	current={}
	description.text="点击商品查看价格和属性，确认后成交。"
	commit.disabled=true
	commit.text="请选择物品"
	var grid:=Grid.new()
	for row in host.market_rows:
		if page_of(row)!=index:
			continue
		if row.bless:
			choose(row)
			continue
		var info:Dictionary=bag.template(row.tpl)
		var dims:=Grid.footprint(row.tpl,info)
		var box:=Rect2i()
		for i in Grid.CAPACITY:
			var cell:=Grid.area(i,dims)
			if grid.fits(-1,cell):
				box=cell
				break
		if not box.has_area():
			continue
		grid.place(row.index,box)
		var tile:=Shelf.StockTile.new()
		tile.catalogue=bag
		tile.row=row
		add_child(tile)
		goods.append(tile)
		tile.position=Vector2(box.position)*42+Vector2(0,81)
		tile.size=Vector2(box.size)*42-Vector2(3,3)
		tile.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		tile.tooltip_text=details(row)
		tile.draw.connect(paint.bind(tile))
		tile.pressed.connect(choose.bind(row))
	if not goods.is_empty():
		choose(goods[0].row)
	queue_redraw()

func details(row:Dictionary) -> String:
	if row.bless:
		return "大精灵的祝福    ·    Lv.%d\n每十级可祝福一次当前穿戴的装备。将基础数值提升至当前等级魔法装备的水平。保留较高数值、强化、追加、宝石与刻纹。\n不足 10 级、未穿装备或本阶段已祝福时无法领取。"%row.bless
	var item_name:String=bag.sale_name(row)
	var line:="售价  %d AQUA"%row.cost
	if row.book:
		item_name="法师 · "+SPELLS[row.book]
		line+="\nLv.%d 起，购入后直接学习并获得绑定书。"%((row.book-1)*10)
	elif row.input:
		line="需要 %s ×3\n合成费 %d AQUA"%[bag.template(row.input).name,row.cost]
	elif row.grade:
		var info:Dictionary=bag.template(row.tpl)
		var part:int=info.slot
		var dims:=Grid.footprint(row.tpl,info)
		line+="\n%s  +%d    Lv.%d   %d×%d"%["攻击" if part==1 else "防御",bag.Mark.stat(row.merged({"max_dur":1,"dur":1}),part),row.tpl%1000,dims.x,dims.y]
		line+="\n"+("职业通用" if not info.get("job",0) else "请核对适用职业")
	if Gems.is_gem(row.tpl):
		line+="\n"+bag.GemPanel.RANGES.get(row.tpl,Gems.effect(row.tpl))
	return item_name+"\n"+line

func choose(row:Dictionary) -> void:
	current=row
	selected_wallet=host.wallet_rev
	selected_bag=host.map_view.journal.rev
	if is_instance_valid(preview):
		preview.queue_free()
		preview=null
	if not row.bless and ResourceLoader.exists("res://assets/item_preview.gd"):
		preview=load("res://assets/item_preview.gd").new()
		preview.setup(row.tpl,Color("edd395"))
		add_child(preview)
		preview.position=Vector2(0,305)
		preview.size=Vector2(128,128)
	description.position=Vector2(0,112) if row.bless else Vector2(135,300)
	description.size=Vector2(336,224) if row.bless else Vector2(202,150)
	description.text=details(row)
	description.add_theme_color_override("font_color",Color(bag.Mark.COLORS[row.grade]) if row.grade else Color("f6dba8"))
	commit.disabled=host.coins<row.cost or (row.book and (host.live_job!=2 or host.live_level<(row.book-1)*10 or (host.field_mouse.books&(1<<(row.book-1))))) or (row.bless and row.bless<10)
	commit.text="祝福当前穿戴" if row.bless else ("AQUA 不足" if host.coins<row.cost else (("确认合成" if row.input else "确认购买")+"    ·    %d AQUA"%row.cost))
	if row.book and commit.disabled and host.coins>=row.cost:
		commit.text="职业、等级不符或已学习"
	for tile in goods:
		tile.queue_redraw()

func buy() -> void:
	if not current or host.collecting_people or host.market_buying or host.market_scene!=host.live_scene:
		return
	if selected_wallet!=host.wallet_rev or selected_bag!=host.map_view.journal.rev:
		choose(current)
		description.text+="\n物品或余额已变，请再确认。"
		return
	host.market_buying=true
	host._move_item(25,0,current.index,0,current.cost,{"iid":selected_wallet,"rev":host.market_stamp,"bless":current.bless})
	commit.disabled=true

func paint(tile:Button) -> void:
	var row:Dictionary=tile.row
	Icons.tile(tile,Rect2(Vector2.ZERO,tile.size),row.merged({"qty":1,"bound":0}),bag.template(row.tpl),0,row==current,tile.is_hovered())

func _draw() -> void:
	if shop!="大精灵":
		for i in 40:
			Icons.tile(self,Rect2(Vector2(i%8,i/8)*42+Vector2(0,81),Vector2(39,39)),{},{})

func _process(_dt:float) -> void:
	if not is_visible_in_tree():
		return
	var left:int=maxi(0,(host.market_until-Time.get_ticks_msec()+999)/1000)
	header.text="余额 %d AQUA"%host.coins+("    ·    换货 %02d:%02d"%[left/60,left%60] if shop=="黑市商人" else "")
	if not host.market_buying and current and selected_bag!=host.map_view.journal.rev:
		choose(current)
	elif not host.market_buying and current and commit.disabled and commit.text.begins_with("确认") and host.coins>=current.cost:
		commit.disabled=false
	if shop=="黑市商人" and left==0 and not reload_once and not host.market_buying:
		reload_once=true
		host.request_market.call_deferred()
