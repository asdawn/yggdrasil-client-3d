extends RefCounted
## Draw only the current zone. Markers are from the server's last complete
## projection. Waypoints use ordinary walking and the server's pathfinder.
const ORIGIN := Vector2(304,128)
# Keep the screen footprint constant while supporting full-resolution clicks.
static func scale_for(key: String) -> int:
	return 1 if key in CITIES or key in ["tower","maze"] else 2

var cols := 96
var rows := 64
var cell_size := 7.0
const GOLD := Color("ffce70")
const JADE := Color("75ebbd")
const INK := Color("101725")
const ZONES := ["农田", "狼谷", "废矿场", "西井", "迈锡尼", "回廊", "牛首厅", "山脚", "雪原", "冰窟", "哨所外围", "古树林", "腐化林地", "德尔斐营地", "浅海遗迹", "珊瑚城区", "深海裂谷", "沉没神殿", "外营", "熔岩区", "地下监牢", "中央要塞", "王座厅", "艾露森", "荆棘林地", "奥瑟兰", "暮影荒原", "迷宫"]
const RANGES := ["Lv.1 – 10", "Lv.8 – 18", "Lv.16 – 25", "Lv.20 – 35", "安全区", "Lv.30 – 43", "Lv.40 – 50", "Lv.40 – 55", "Lv.50 – 67", "Lv.62 – 75", "Lv.65 – 80", "Lv.72 – 85", "Lv.80 – 90", "安全区", "Lv.110 – 120", "Lv.118 – 130", "Lv.125 – 140", "Lv.135 – 145", "Lv.140 – 155", "Lv.155 – 165", "Lv.165 – 180", "Lv.180 – 195", "Lv.195 – 200", "安全区", "Lv.1 – 20", "安全区", "Lv.1 – 20", "共享挑战"]
const SLOTS := {"maze":[27],"grassland": [0, 1, 2], "cave": [3, 5, 6], "royalia": [4], "frostvalley": [7, 8, 9], "elfwood": [10, 11, 12], "tower": [13], "sands": [14, 15, 16, 17], "wasteland": [18, 19, 20, 21, 22], "sylvan": [23], "greenmarch": [24], "arcana": [25], "shadowmoor": [26]}
const CITIES := ["royalia","sylvan","arcana"]
const LION_EXIT := Vector2i(48,57)
const EXITS := {
 "maze":{},
 "royalia":{LION_EXIT:"阿尔戈斯平原",Vector2i(3,28):"艾露森",Vector2i(92,28):"奥瑟兰"},
 "sylvan":{LION_EXIT:"荆棘林地",Vector2i(48,3):"迈锡尼"},
 "arcana":{LION_EXIT:"暮影荒原",Vector2i(48,3):"迈锡尼"},
 "greenmarch":{Vector2i(183,37):"狼谷",Vector2i(3,32):"艾露森",Vector2i(188,32):"亚特兰蒂斯"},
 "shadowmoor":{Vector2i(3,32):"奥瑟兰",Vector2i(188,32):"地下城 · 西井"},
 "grassland":{Vector2i(200,37):"荆棘林地",Vector2i(3,32):"迈锡尼",Vector2i(572,32):"地下城 · 西井"},
 "cave":{Vector2i(3,32):"阿尔戈斯平原",Vector2i(8,27):"暮影荒原",Vector2i(572,32):"帕尔纳索斯山"},
 "frostvalley":{Vector2i(3,32):"地下城",Vector2i(572,32):"阿卡狄亚森林"},
 "elfwood":{Vector2i(3,32):"帕尔纳索斯山",Vector2i(572,32):"德尔斐高塔"},
 "tower":{Vector2i(3,32):"阿卡狄亚森林",Vector2i(92,32):"亚特兰蒂斯"},
 "sands":{Vector2i(3,32):"德尔斐高塔",Vector2i(8,27):"荆棘林地",Vector2i(764,32):"塔尔塔罗斯"},
 "wasteland":{Vector2i(3,32):"亚特兰蒂斯"}}
const EXIT_COLOR := Color("81eeff")
var opened := false
var cached_zone := -1
var runs: Array[Rect2] = []

func next_stop(map: String, x: int, east: bool) -> int:
	var width := 96*scale_for(map)
	var points := [3,5]
	for i in SLOTS[map].size():
		if i>0:
			points.append(width*i+8)
		points.append(width*(i+1)-9)
	if map!="wasteland":
		points.append(SLOTS[map].size()*width-6)
		points.append(SLOTS[map].size()*width-4)
	if east:
		for point in points:
			if point>x:
				return point
	else:
		for i in range(points.size()-1,-1,-1):
			if points[i]<x:
				return points[i]
	return x

func key(shell, code: int) -> bool:
	var c = shell.map_view
	if code==KEY_M or (code==KEY_ESCAPE and opened):
		opened = not opened
		c.queue_redraw()
		return true
	if c.maze_floor and code==KEY_PAGEUP:
		shell._server_interact(14)
		return true
	if c.map_key in CITIES and code==KEY_PAGEUP:
		opened = false
		shell._server_move(LION_EXIT)
		return true
	if c.map_key in CITIES or code not in [KEY_PAGEUP,KEY_PAGEDOWN]:
		return false
	var dest := next_stop(c.map_key,c.here.x,code==KEY_PAGEDOWN)
	opened = false
	if dest!=c.here.x:
		shell._server_move(Vector2i(dest,32))
	return true

func zone_index(c) -> int:
	return SLOTS[c.map_key][floori(c.here.x/192.0)]

func navigate(shell, local: Vector2i) -> void:
	var c = shell.map_view
	var dest := Vector2i(floori(c.here.x/192.0)*192+local.x,64*scale_for(c.map_key)-1-local.y)
	if c.portals.has(dest):
		shell.field_mouse.start(shell,"portal",0,dest)
		return
	for exit: Vector2i in EXITS.get(c.map_key,{}):
		if Vector2(exit).distance_to(dest)<=1.5:
			dest = exit
			break
	for radius in 5:
		for dx in range(-radius,radius+1):
			for dy in range(-radius,radius+1):
				var cell := dest+Vector2i(dx,dy)
				if c.walkable(cell.x,cell.y):
					shell._server_move(cell)
					return
	shell.field_mouse.notice("无法抵达，请点击道路或营地")

func click(shell, pos: Vector2) -> void:
	var c = shell.map_view
	if Rect2(ORIGIN,Vector2(672,448)).has_point(pos):
		navigate(shell,Vector2i((pos-ORIGIN)/cell_size))
	elif Rect2(304,582,672,32).has_point(pos) and c.map_key not in CITIES:
		var slot := floori((pos.x-304)*SLOTS[c.map_key].size()/672.0)
		shell._server_move(Vector2i(192*slot+8,32))

func town_sites(c) -> Dictionary:
	if c.map_key!="royalia":
		return {Vector2i(27,35):"铁匠",Vector2i(57,29):"药商",preload("res://ui/satchel.gd").COUNTER:"仓库"}
	return {c.guide.GATE:"狮门 · 守车",c.guide.SMITH:"铁匠",c.guide.BOARD:"看板",Vector2i(57,29):"药商",preload("res://ui/satchel.gd").COUNTER:"仓库"}


func thresholds(c, cam: Vector2) -> void:
	var exits: Dictionary = EXITS.get(c.map_key,{})
	for cell: Vector2i in exits:
		var point := preload("res://view_math.gd").design_of(Vector2(cell)+Vector2(0.5,0.5),cam)
		if not Rect2(-80,0,1440,740).has_point(point):
			continue
		var axis := Vector2.UP if cell==LION_EXIT else (Vector2.LEFT if cell.x==3 else Vector2.RIGHT)
		if cell.y in [3,27]:
			axis = Vector2.DOWN
		var normal := axis.orthogonal()
		var pulse := 0.0 if c.Comfort.reduced else 3.5*sin(c.tick_now*0.21)
		for i in range(-2,3):
			if cell.y!=32 and i!=0:
				continue
			var center: Vector2 = point+normal*(i*preload("res://view_math.gd").K)
			for j in [-1,0,1]:
				var tip: Vector2 = center+axis*(pulse+13*j)
				var line := PackedVector2Array([tip-normal*15,tip+axis*9,tip+normal*15])
				c.draw_polyline(line,INK,7,true)
				c.draw_polyline(line,EXIT_COLOR,3,true)
		var at := point+Vector2(-90,-74 if cell==LION_EXIT else -57)
		if cell==LION_EXIT and at.y<51:
			at = point+Vector2(43,0)
		c.draw_rect(Rect2(at,Vector2(180,32)),Color("0c1b28ea"))
		c.draw_string(ThemeDB.fallback_font,at+Vector2(0,23),"前往"+exits[cell],HORIZONTAL_ALIGNMENT_CENTER,180,18,EXIT_COLOR)

func chart(c, zone: int, start: int) -> void:
	if zone==cached_zone:
		return
	cached_zone = zone
	runs.clear()
	cols = 96*scale_for(c.map_key)
	rows = 64*scale_for(c.map_key)
	cell_size = 672.0/cols
	for y in rows:
		var first := -1
		for x in cols+1:
			if x<cols and c.walkable(start+x,y):
				if first<0:
					first = x
			elif first>=0:
				runs.append(Rect2(Vector2(first,rows-1-y),Vector2(x-first,1)))
				first = -1

func marker(x: int, y: int, start: int) -> Vector2:
	return ORIGIN+Vector2(x-start+0.5,rows-.5-y)*cell_size

func draw(c, layer: Control) -> void:
	if not opened:
		return
	var start := floori(c.here.x/192.0)*192
	var zone := zone_index(c)
	chart(c,zone,start)
	var font := ThemeDB.fallback_font
	layer.draw_rect(Rect2(282,63,716,587),Color("101725f8"))
	layer.draw_rect(Rect2(282,63,716,587),GOLD,false,2)
	layer.draw_string(font,Vector2(304,105),c.title()+("   /   "+ZONES[zone] if c.map_key not in CITIES else "")+"     "+RANGES[zone],HORIZONTAL_ALIGNMENT_LEFT,640,22,GOLD)
	layer.draw_string(font,Vector2(783,104),"M 收起 · 不暂停",HORIZONTAL_ALIGNMENT_RIGHT,187,17,JADE)
	for rect in runs:
		layer.draw_rect(Rect2(ORIGIN+rect.position*cell_size,rect.size*cell_size),Color("314954"))
	for pin: Vector2i in c.portals:
		if pin.x<start or pin.x>=start+cols:
			continue
		var p := marker(pin.x,pin.y,start)
		layer.draw_circle(p,6,GOLD)
		layer.draw_string(font,p+Vector2(8,-6),c.portals[pin],HORIZONTAL_ALIGNMENT_LEFT,185,15,GOLD)
	if c.map_key not in CITIES and not c.maze_floor:
		for x in [start+8,start+cols-9]:
			layer.draw_rect(Rect2(marker(x,32,start)-Vector2.ONE*5.5*cell_size,Vector2.ONE*11*cell_size),Color("28695e"))
	var exits: Dictionary = EXITS.get(c.map_key,{})
	for cell: Vector2i in exits:
		if cell.x<start or cell.x>=start+cols:
			continue
		var at := marker(cell.x,cell.y,start)
		layer.draw_circle(at,7,INK)
		layer.draw_circle(at,5,EXIT_COLOR)
		var dx := -170 if cell.x-start>42 else 10
		var dy := 4 if cell==LION_EXIT else (21 if cell.y==27 else -16)
		layer.draw_string(font,at+Vector2(dx,dy),"去"+exits[cell],HORIZONTAL_ALIGNMENT_RIGHT if dx<0 else HORIZONTAL_ALIGNMENT_LEFT,160,17,EXIT_COLOR)
	if c.map_key in CITIES:
		var sites := town_sites(c)
		for pt in sites:
			var at := marker(pt.x,pt.y,start)
			layer.draw_rect(Rect2(at-Vector2(5,5),Vector2(10,10)),GOLD)
			layer.draw_string(font,at+Vector2(10,4),sites[pt],HORIZONTAL_ALIGNMENT_LEFT,90,17,GOLD)
	if zone<4 and not c.journal.names.is_empty():
		var point: Vector2i = c.journal.POINTS[zone]
		var pin := marker(point.x,point.y,start)
		var known: bool = c.journal.sites & (1<<zone) != 0
		var tint := JADE if known else GOLD
		layer.draw_rect(Rect2(pin-Vector2(7,7),Vector2(14,14)),INK)
		layer.draw_rect(Rect2(pin-Vector2(5,5),Vector2(10,10)),tint)
		layer.draw_string(font,pin+Vector2(12,6),c.journal.SIGNS[zone]+"   "+("已调查" if known else "N 寻路"),HORIZONTAL_ALIGNMENT_LEFT,250,17,tint)
	var you := marker(c.here.x,c.here.y,start)
	layer.draw_circle(you,9,INK)
	layer.draw_circle(you,6,JADE)
	var ids: Array = SLOTS[c.map_key]
	if c.map_key not in CITIES:
		var width := 672.0/ids.size()
		for i in ids.size():
			var rect := Rect2(304+width*i,582,width-3,32)
			layer.draw_rect(rect,Color("305652") if ids[i]==zone else Color("263443"))
			layer.draw_string(font,rect.position+Vector2(0,22),ZONES[ids[i]],HORIZONTAL_ALIGNMENT_CENTER,width-3,16,JADE if ids[i]==zone else GOLD)
	layer.draw_string(font,Vector2(306,637),"点击地形寻路    ·    青色出口换图    ·    "+("北门出城" if c.map_key in CITIES else "点击区名去西营    ·    绿区安全"),HORIZONTAL_ALIGNMENT_LEFT,670,17,JADE)
