extends Control
## Shared atlas for the splash, travel prices and the in-game chart.
const MAPS:=["royalia","sylvan","arcana","grassland","greenmarch","shadowmoor","cave","frostvalley","elfwood","tower","sands","wasteland"]
const TITLES:=["迈锡尼","艾露森","奥瑟兰","阿尔戈斯平原","荆棘林地","暮影荒原","克诺索斯迷宫","帕尔纳索斯山","阿卡狄亚森林","德尔斐高塔","亚特兰蒂斯","塔尔塔罗斯"]
const BANDS:=["主城","森林之城","魔法之城","Lv.1 – 25","Lv.1 – 20","Lv.1 – 20","Lv.20 – 50","Lv.40 – 75","Lv.65 – 90","Lv.85 – 120","Lv.110 – 145","Lv.140 – 200"]
const CENTERS:=[Vector2(177,367),Vector2(197,229),Vector2(171,547),Vector2(362,320),Vector2(386,176),Vector2(365,475),Vector2(619,519),Vector2(615,238),Vector2(895,203),Vector2(887,413),Vector2(895,627),Vector2(1134,487)]
const EDGES:=[[0,1],[0,2],[0,3],[1,4],[2,5],[4,3],[4,10],[5,6],[3,6],[6,7],[7,8],[8,9],[9,10],[10,11]]
var current:=""

static func legs(city:String,stop:String) -> int:
	var origin:=MAPS.find(city)
	var costs:={origin:0}
	var queue:=[origin]
	while not queue.is_empty():
		var at:int=queue.pop_front()
		if MAPS[at]==stop:
			return costs[at]
		for pair in EDGES:
			if at not in pair:
				continue
			var other:int=pair[1] if at==pair[0] else pair[0]
			if not costs.has(other):
				costs[other]=costs[at]+1
				queue.append(other)
	return 0

func _ready() -> void:
	size=Vector2(1280,720)
	mouse_filter=MOUSE_FILTER_STOP

func _gui_input(event:InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [1,2]:
		accept_event()
		hide()

func ink(at:Vector2,t:String,px:int,color:Color) -> void:
	var font:=get_theme_default_font()
	draw_string(font,at-Vector2(150,0),t,HORIZONTAL_ALIGNMENT_CENTER,300,px,color)

func plaque(p:Vector2,w:float,h:float,fill:Color,trim:Color) -> void:
	var r:=Rect2(p-Vector2(w,h)*.5,Vector2(w,h))
	var path:=PackedVector2Array()
	for v in [Vector2(1,1),Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1)]:
		var corner:Vector2=p+v*r.size*.5
		var dx:Vector2=corner-Vector2(v.x*8,0)
		var dy:Vector2=corner-Vector2(0,v.y*8)
		path.append(dy if v.x==v.y else dx)
		path.append(dx if v.x==v.y else dy)
	draw_colored_polygon(path,fill)
	path.append(path[0])
	draw_polyline(path,Color("39200e"),4,true)
	draw_polyline(path,trim,1.4,true)
	for side in [-1,1]:
		draw_circle(p+Vector2(side*(w*.5-6),0),2,trim)

func _draw() -> void:
	var paper:=preload("res://plates.gd").get_tex("art/ui/world-parchment.png")
	if paper:
		draw_texture_rect(paper,Rect2(0,0,1280,720),false)
	var gold:=Color("efc47a")
	for pair in EDGES:
		var p:Vector2=CENTERS[pair[0]]
		var q:Vector2=CENTERS[pair[1]]
		draw_dashed_line(p,q,Color("622e1cf0"),3,6)
		draw_dashed_line(p,q,Color("fce1a7"),1,6)
	plaque(Vector2(640,64),322,58,Color("302017f9"),gold)
	ink(Vector2(640,73),"遗 迹 传 说    ·    世 界 图 志",23,Color("ffe7a9"))
	for i in MAPS.size():
		var pos:Vector2=CENTERS[i]
		var here:bool=current==MAPS[i]
		plaque(pos,148 if i>=3 else 126,51,Color("76341e") if here else (Color("1e3830f5") if i<3 else Color("352418f2")),Color.WHITE if here else gold)
		ink(pos-Vector2(0,3),TITLES[i],17,Color("fff2d3"))
		ink(pos+Vector2(0,17),BANDS[i],15,gold)
	if current:
		plaque(Vector2(640,663),260,36,Color("352418"),gold)
		ink(Vector2(640,669),"朱红标记为所在地   ·   点击返回",15,gold)
