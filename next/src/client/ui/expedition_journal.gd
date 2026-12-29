extends RefCounted
## Server-confirmed expedition inventory. The client sends a slot or an
## interaction, never the items, coordinates or stats to be awarded.
const BIT := 1 << 22
const VIEW := 0x518d
const ACTION := 0x510d
const ViewMath = preload("res://view_math.gd")
const GOLD := Color("f5c678")
const MINT := Color("81e4bf")
const PALE := Color("f7efdd")
const DIM := Color("a9b9c2")
const POINTS := [Vector2i(24,40),Vector2i(216,22),Vector2i(408,40),Vector2i(24,22)]
const PLACES := ["农田","狼谷","采石场","西井甬道"]
const SIGNS := ["散落的麦穗","失声的铜铃","半截车轴","割茧小刀"]
const NOTES := [
	"麦袋是从里割开的。穗结里藏着铁匠的印记，带回去试试。",
	"铜铃里塞满了蛛丝。割断它，远处响起了第二声铃。",
	"轮毂嵌在岩缝里。刻在轴上的箭头指向西井，车夫还活着。",
	"刀柄上有三道刻痕。割茧只需 0.6 秒，营地按 Q 可下井。"]
const SOURCE := ["击倒岩角牛","粮车无损","开栅并获胜","农田拾麦穗","击倒蛛后","救出车夫","回声破封","寻回铃、轴、刀"]
var opened := false
var owned := 0
var relic := 0
var sites := 0
var pending := 0
var rev := 0
var until := 0
var names := PackedStringArray()
var trades := PackedStringArray()
var receipt := ""
var message := ""

func shared() -> bool:
	return Time.get_ticks_msec()<until

func apply(shell, body: PackedByteArray) -> bool:
	if shell.live_scene==0 or shell._u32_of(body,1)!=shell.live_scene:
		return false
	var fields: Dictionary = shell._fields(body)
	var victory := fields.has(9)
	var length := 0
	for tag in fields:
		length += fields[tag].size()+2
	if length!=body.size() or fields.size()!=(19 if victory else 16):
		return false
	for tag in range(1,12 if victory else 9):
		if not fields.has(tag) or fields[tag].size()!=(1 if tag in [2,3,4] else 4):
			return false
	var mask: int = shell._u8_of(body,2)
	var slot: int = shell._u8_of(body,3)
	var seen: int = shell._u8_of(body,4)
	var seconds: int = shell._u32_of(body,8)
	if (mask&owned)!=owned or (seen&sites)!=sites or seen>15 or slot>8 or (slot>0 and not (mask & (1<<(slot-1)))) or seconds>600:
		return false
	var titles := PackedStringArray()
	var detail := PackedStringArray()
	for i in 8:
		var pair: PackedStringArray = shell._str_of(body,12+i).split("|")
		if pair.size()!=2 or pair[0]=="" or pair[1]=="":
			return false
		titles.append(pair[0])
		detail.append(pair[1])
	var count: int = shell._u32_of(body,5)
	if slot!=relic:
		message = "已装配  "+titles[slot-1] if slot else "已卸下饰物"
	elif count<pending:
		message = "小生命药已移入背包"
	if victory:
		var dmg: int = shell._u32_of(body,9)
		var counter: int = shell._u32_of(body,10)
		var work: int = shell._u32_of(body,11)
		receipt = "伤害 %d   反制 %d   救援或拆栅 %d    ·    " % [dmg,counter,work]
		if dmg>=12 or counter+work>0:
			receipt += ("药入待领柜" if count>pending else "小生命药 +1")
			if mask!=owned:
				receipt += "    I 查看新饰物"
		else:
			receipt += "未获私奖，需 12 伤害或完成一次援护"
	names = titles
	trades = detail
	owned = mask
	relic = slot
	sites = seen
	pending = count
	rev = shell._q_of(body,6)
	until = Time.get_ticks_msec()+seconds*1000
	return true

func send(shell, action: int) -> void:
	shell._send(ACTION,shell._u32(1,shell.live_scene)+shell._u8(2,action)+shell._q(3,rev))

func zone(c) -> int:
	return 3 if c.map_key=="cave" and c.here.x<192 else (floori(c.here.x/192.0) if c.map_key=="grassland" else -1)

func near(c, i: int) -> bool:
	return i>=0 and c._cheb(c.here.x,c.here.y,POINTS[i].x,POINTS[i].y)<=2

func click(shell,pos: Vector2) -> void:
	for i in 8:
		if Rect2(197,161+39*i,886,36).has_point(pos):
			key(shell,KEY_1+i)
			return
	for i in 4:
		if Rect2(202+224*i,518,218,45).has_point(pos):
			key(shell,KEY_F4+i)
			return
	if Rect2(790,76,202,44).has_point(pos):
		key(shell,KEY_L)
	elif Rect2(200,76,560,44).has_point(pos):
		key(shell,KEY_0)
	else:
		key(shell,KEY_I)

func key(shell, code: int) -> bool:
	if names.is_empty():
		return false
	var c = shell.map_view
	if code==KEY_I or (opened and code==KEY_ESCAPE):
		opened = not opened
		c.chart.opened = false
		message = ""
		c.queue_redraw()
		return true
	if not opened:
		var i := zone(c)
		if code==KEY_N and i>=0:
			c.chart.opened = false
			shell._server_move(POINTS[i])
			return true
		if code==KEY_E and near(c,i):
			send(shell,10)
			return true
		return false
	if not c._player_safe():
		message = "回到城内或营地才能整备与搭车"
	elif code>=KEY_0 and code<=KEY_8:
		var slot := code-KEY_0
		if slot==0 or (owned & (1<<(slot-1))):
			send(shell,slot)
		else:
			message = "尚未取得    ·    "+SOURCE[slot-1]
	elif code==KEY_L:
		if pending>0:
			send(shell,9)
		else:
			message = "待领柜为空"
	elif code>=KEY_F4 and code<=KEY_F7:
		var i := code-KEY_F4
		if sites & (1<<i):
			opened = false
			send(shell,11+i)
		else:
			message = "先去"+PLACES[i]+"调查"+SIGNS[i]
	c.queue_redraw()
	return true

func line(c, x: int, y: int, text: String, tint: Color, px:=18, width:=860) -> void:
	c.draw_string(ThemeDB.fallback_font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_LEFT,width,px,tint)

func draw(c) -> void:
	if names.is_empty():
		return
	var i := zone(c)
	if not opened:
		if i<0 or c.chart.opened:
			return
		var pos := ViewMath.design_of(Vector2(POINTS[i])+Vector2(0.5,0.5),c.camera())
		var found := (sites & (1<<i))!=0
		var tint := MINT if found else GOLD
		if pos.distance_to(Vector2(640,360))<770:
			c.draw_line(pos,pos-Vector2(0,56),tint,3)
			c.draw_colored_polygon(PackedVector2Array([pos-Vector2(0,56),pos+Vector2(29,-47),pos+Vector2(0,-38)]),tint)
			c.draw_arc(pos,23,0,TAU,24,tint,2)
		if near(c,i):
			c.draw_rect(Rect2(314,73,652,88),Color("101d29f6"))
			line(c,335,106,SIGNS[i]+("    ·    已标记驿站" if found else "    ·    E 调查"),tint,21)
			line(c,335,140,NOTES[i] if found else "沿路留下的线索。调查后可在营地用 I 搭车回来。",PALE,17,610)
		return

func draw_page(c) -> void:
	c.draw_rect(Rect2(0,0,1280,720),Color("080c1299"))
	c.draw_rect(Rect2(167,63,946,593),Color("0f1b29fc"))
	c.draw_rect(Rect2(167,63,946,593),Color("987a50"),false,2)
	line(c,202,111,"行旅手记    /    "+("未装备饰物" if relic==0 else names[relic-1]),GOLD,25)
	line(c,792,109,"待领柜  %d     点此取药     关闭" % pending,MINT,18,300)
	line(c,202,145,"饰物只在狮门和西井生效。点击列表换装，点标题卸下。破栅钩和轻履可另配。",DIM,17)
	for j in 8:
		var y := 186+39*j
		var have := (owned & (1<<j))!=0
		var selected := relic==j+1
		var tint := MINT if selected else (PALE if have else DIM)
		c.draw_rect(Rect2(197,y-25,886,36),Color("20504c") if selected else Color("182b3a" if j%2==0 else "142432"))
		line(c,213,y,str(j+1),GOLD)
		line(c,249,y,names[j],tint)
		line(c,408,y,trades[j],tint,17,419)
		line(c,852,y,("已装备" if selected else ("已取得" if have else SOURCE[j])),tint,17,218)
	line(c,202,509,"驿站    /    在城内与营地搭车，点击下方站名出发，野外点线索再点交互",GOLD)
	for j in 4:
		line(c,202+j*224,548,"F%d   %s  ·  %s" % [4+j,PLACES[j],"通" if sites & (1<<j) else "待查"],MINT if sites & (1<<j) else DIM,17,215)
	line(c,202,595,message if message!="" else (receipt if receipt!="" else "车夫失踪前，最后一次送粮去了农田北面。"),PALE,17)
	line(c,202,631,"个人战果    /    造成 12 伤害，或成功格挡、断冲、救援、拆栅一次。",DIM,16)
