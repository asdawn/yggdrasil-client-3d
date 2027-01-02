extends Control
## Shared atlas for the splash, travel prices and the in-game chart.
const MAPS:=["royalia","sylvan","arcana","grassland","greenmarch","shadowmoor","cave","frostvalley","elfwood","tower","sands","wasteland"]
const TITLES:=["迈锡尼","艾露森","奥瑟兰","阿尔戈斯平原","荆棘林地","暮影荒原","克诺索斯迷宫","帕尔纳索斯山","阿卡狄亚森林","德尔斐高塔","亚特兰蒂斯","塔尔塔罗斯"]
const LEVELS:=[Vector2i.ZERO,Vector2i.ZERO,Vector2i.ZERO,Vector2i(1,25),Vector2i(1,20),Vector2i(1,20),Vector2i(20,50),Vector2i(40,75),Vector2i(65,90),Vector2i(85,120),Vector2i(110,145),Vector2i(140,200)]
static var BANDS:=make_bands()

static func make_bands() -> Array[String]:
	var result:Array[String]=["战士之城","森林之城","魔法之城"]
	for i in range(3,LEVELS.size()):
		result.append("Lv.%d – %d"%[LEVELS[i].x,LEVELS[i].y])
	return result

const CENTERS:=[Vector2(177,367),Vector2(197,229),Vector2(171,547),Vector2(362,320),Vector2(386,176),Vector2(365,475),Vector2(619,519),Vector2(615,238),Vector2(895,203),Vector2(887,413),Vector2(895,627),Vector2(1134,487)]
const EDGES:=[[0,1],[0,2],[0,3],[1,4],[2,5],[4,3],[4,10],[5,6],[3,6],[6,7],[7,8],[8,9],[9,10],[10,11]]
const GOLD:=Color("e3b364")
const IVORY:=Color("fff2cd")
const OXIDE:=Color("361f11")
const VERDIGRIS:=Color("80ebc7")
const PALETTE:=["185349","155443","214c51","61411d","34451e","473347","503627","26475a","254931","51402c","19495a","622c1e"]
# Only the interactive map accepts clicks or advertises a return action.
var presentation:=false
var current:=""
var player_level:=0
var hovered:=-1

static func recommended(i:int,level:int) -> bool:
	return i>=3 and i<LEVELS.size() and level>=LEVELS[i].x and level<=LEVELS[i].y

static func label_rect(i:int) -> Rect2:
	var span:=Vector2(162 if i>=3 else 142,50)
	return Rect2(CENTERS[i]-span*.5,span)

func point_at(at:Vector2) -> void:
	var found:=-1
	for i in MAPS.size():
		if label_rect(i).has_point(at):
			found=i
			break
	if hovered!=found:
		hovered=found
		queue_redraw()

func reset_hover() -> void:
	hovered=-1
	queue_redraw()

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
	mouse_exited.connect(reset_hover)
	visibility_changed.connect(reset_hover)

func _gui_input(event:InputEvent) -> void:
	if presentation:
		return
	if event is InputEventMouseMotion:
		point_at(event.position)
	if event is InputEventMouseButton and event.pressed and event.button_index in [1,2]:
		accept_event()
		hide()

func ink(at:Vector2,t:String,px:int,color:Color) -> void:
	var font:=get_theme_default_font()
	draw_string(font,at-Vector2(300,-1),t,HORIZONTAL_ALIGNMENT_CENTER,600,px,Color("150e09"))
	draw_string(font,at-Vector2(300,0),t,HORIZONTAL_ALIGNMENT_CENTER,600,px,color)

# The embossed edge uses three parallel mitres and a narrow reflected top edge.
func bevel(p:Vector2,extent:Vector2,cut:float) -> PackedVector2Array:
	var x:=extent.x
	var y:=extent.y
	return PackedVector2Array([p+Vector2(-x+cut,-y),p+Vector2(x-cut,-y),p+Vector2(x,-y+cut),
		p+Vector2(x,y-cut),p+Vector2(x-cut,y),p+Vector2(-x+cut,y),p+Vector2(-x,y-cut),
		p+Vector2(-x,-y+cut),p+Vector2(-x+cut,-y)])

func plaque(p:Vector2,w:float,h:float,fill:Color,trim:Color) -> void:
	var span:=Vector2(w,h)*.5
	var path:=bevel(p,span,8)
	draw_colored_polygon(bevel(p+Vector2(0,3),span+Vector2.ONE*2,10),Color("29150860"))
	draw_colored_polygon(path,fill)
	draw_polyline(path,Color("20130f"),4,true)
	draw_polyline(path,Color("935d31"),2.5,true)
	draw_polyline(path,trim,1.0,true)
	draw_polyline(bevel(p,span-Vector2.ONE*3,6),Color(trim,.38),.8,true)
	for y in 10:
		var edge:=p-Vector2(span.x-5,span.y-4-y)
		draw_line(edge,edge+Vector2(w-10,0),Color(trim,.078-.007*y),1)
		draw_line(Vector2(edge.x,2*p.y-edge.y),Vector2(edge.x+w-10,2*p.y-edge.y),Color(0,0,0,.16-.014*y),1)
	draw_line(path[0],path[1],trim.lightened(.6),1.5,true)

func star(p:Vector2,r:float,shade:Color) -> void:
	var points:=PackedVector2Array()
	for i in 8:
		points.append(p+Vector2.RIGHT.rotated(PI*i/4)*r*(1.0 if i%2==0 else .32))
	draw_colored_polygon(points,shade)

func seal(p:Vector2,i:int,trim:Color) -> void:
	draw_circle(p,15,OXIDE)
	draw_circle(p,14,trim,false,1.1,true)
	draw_circle(p,12,Color(PALETTE[i]))
	draw_circle(p,11,Color("1a130e8c"))
	draw_arc(p,11.4,PI,TAU,20,Color(trim,.5),1,true)
	var mark:=PackedVector2Array()
	match i:
		0: # Crown
			mark=PackedVector2Array([Vector2(-6,4),Vector2(-7,-4),Vector2(-3,-1),Vector2(0,-7),Vector2(3,-1),Vector2(7,-4),Vector2(6,4),Vector2(-6,4)])
			draw_line(p+Vector2(-5,6),p+Vector2(5,6),trim,1.3,true)
		4,8:
			mark=PackedVector2Array([Vector2(0,-8),Vector2(-5,-1),Vector2(-3,-1),Vector2(-7,5),Vector2(7,5),Vector2(3,-1),Vector2(5,-1),Vector2(0,-8)])
			draw_line(p+Vector2(0,5),p+Vector2(0,8),trim,1.4,true)
		1: # Frond
			draw_line(p+Vector2(-4,7),p+Vector2(4,-5),trim,1.4,true)
			for side in [-1,1]:
				var start:=p+Vector2(-3,4)
				var end:=p+Vector2(6,-7)
				var bend:=Vector2(side*8,side*5)
				for n in 10:
					var q:=start.bezier_interpolate(start+bend,end+bend*.55,end,n/10.)
					var r:=start.bezier_interpolate(start+bend,end+bend*.55,end,(n+1)/10.)
					draw_line(q,r,trim,1.4,true)
		2,3:
			star(p,8,trim)
			draw_circle(p,5 if i==2 else 7,trim,false,1.2,true)
			if i==3:
				draw_circle(p,3,trim)
		5:
			draw_circle(p,7,trim)
			draw_circle(p+Vector2(3,-2),6.4,Color("2a1c25"))
			star(p+Vector2(4,-4),3.2,trim)
		6:
			mark=PackedVector2Array([Vector2(6,6),Vector2(-6,6),Vector2(-6,-6),Vector2(6,-6),Vector2(6,3),Vector2(-3,3),Vector2(-3,-3),Vector2(3,-3),Vector2(3,0),Vector2(0,0)])
		11:
			mark=PackedVector2Array([Vector2(-8,6),Vector2(-3,0),Vector2(-2,-3),Vector2(2,-3),Vector2(4,2),Vector2(8,6),Vector2(-8,6)])
			for k in [-1,0,1]:
				draw_line(p+Vector2(k*3,-5),p+Vector2(k*5,-8),trim,1.4,true)
		7:
			mark=PackedVector2Array([Vector2(-8,5),Vector2(-1,-6),Vector2(2,-1),Vector2(4,-3),Vector2(8,5),Vector2(-8,5)])
			draw_line(p+Vector2(-4,-1),p+Vector2(2,-1),trim,1.3,true)
		9:
			mark=PackedVector2Array([Vector2(-5,7),Vector2(-4,-2),Vector2(-6,-3),Vector2(-6,-7),Vector2(-3,-7),Vector2(-3,-4),Vector2(3,-4),Vector2(3,-7),Vector2(6,-7),Vector2(6,-3),Vector2(4,-2),Vector2(5,7),Vector2(-5,7)])
			draw_line(p+Vector2(0,6),p+Vector2(0,2),trim,2,true)
		10:
			for y in [-5,0,5]:
				var wave:=PackedVector2Array()
				for x in range(-7,8):
					wave.append(p+Vector2(x,y+1.65*sin(x*.46)))
				draw_polyline(wave,trim,1.4,true)
	if not mark.is_empty():
		for j in mark.size():
			mark[j]+=p
		draw_polyline(mark,trim,1.45,true)

func destination(i:int) -> void:
	var p:Vector2=CENTERS[i]
	var rect:=label_rect(i)
	var here:bool=current==MAPS[i]
	var fits:=recommended(i,player_level)
	var fill:=Color("8c3123") if here else Color(PALETTE[i]).darkened(.43)
	var trim:=VERDIGRIS if fits else (IVORY if hovered==i or here else GOLD)
	if hovered==i:
		fill=fill.lightened(.12)
	plaque(p,rect.size.x,rect.size.y,fill,trim)
	seal(p+Vector2(24-rect.size.x*.5,0),i,trim)
	ink(p+Vector2(16,-3),TITLES[i],17,IVORY)
	ink(p+Vector2(16,17),BANDS[i],15,VERDIGRIS if fits else Color("f9cd80"))
	if here or fits:
		var head:=p-Vector2(0,31)
		var accent:=IVORY if here else VERDIGRIS
		draw_colored_polygon(PackedVector2Array([head+Vector2(-10,-6),head+Vector2(10,-6),head+Vector2(0,8)]),OXIDE)
		draw_colored_polygon(PackedVector2Array([head+Vector2(-6,-4),head+Vector2(6,-4),head+Vector2(0,5)]),accent)

func route(pair:Array) -> void:
	var p:Vector2=CENTERS[pair[0]]
	var q:Vector2=CENTERS[pair[1]]
	var focus:=hovered in pair
	var bend:=(q-p).orthogonal().normalized()*19
	var a:=p.lerp(q,.33)+bend
	var b:=p.lerp(q,.67)+bend
	# Keep the long northern pass distinct from the labyrinth trail.
	if pair==[4,10]:
		a=Vector2(822,-13)
		b=Vector2(671,310)
	elif pair==[3,6]:
		a=Vector2(427,425)
		b=Vector2(451,480)
	elif pair==[6,7]:
		a=Vector2(471,432)
		b=Vector2(527,330)
	elif pair==[8,9]:
		a=Vector2(1001,268)
		b=Vector2(973,334)
	var curve:=Curve2D.new()
	curve.add_point(p,Vector2.ZERO,a-p)
	curve.add_point(q,b-q)
	var length:=curve.get_baked_length()
	var path:=curve.get_baked_points()
	draw_polyline(path,Color("fff3c8ec") if focus else Color("f2dcad92"),5 if focus else 3.5,true)
	for k in range(0,ceili(length),10):
		var start:=curve.sample_baked(k)
		var stop:=curve.sample_baked(minf(k+6.5,length))
		draw_line(start,stop,Color("a32c18") if focus else Color("602f18"),2.8 if focus else 1.9,true)

func _draw() -> void:
	var paper:=preload("res://plates.gd").get_tex("art/ui/world-parchment.png")
	if paper:
		draw_texture_rect(paper,Rect2(0,0,1280,720),false)
	for pair in EDGES:
		if hovered not in pair:
			route(pair)
	if hovered>=0:
		for pair in EDGES:
			if hovered in pair:
				route(pair)
	var title:=Vector2(640,62)
	plaque(title,380,52,Color("301e16"),GOLD)
	for side in [-1,1]:
		var p:=title+Vector2(side*163,0)
		draw_circle(p,11,GOLD,false,1,true)
		star(p,16,GOLD)
		star(p,7,IVORY)
	ink(title+Vector2(0,8),"遗 迹 传 说    ·    世 界 图 志",22,IVORY)
	for i in MAPS.size():
		destination(i)
	if current and not presentation:
		var caption:="朱红为所在地    ·    悬停查路线    ·    点击返回"
		if hovered>=0:
			var adjacent:=PackedStringArray()
			for edge in EDGES:
				if hovered in edge:
					adjacent.append(TITLES[edge[0] if edge[1]==hovered else edge[1]])
			caption=TITLES[hovered]+"   ›   "+"、".join(adjacent)
		var width:=maxf(330,get_theme_default_font().get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+36)
		plaque(Vector2(538,668),width,35,Color("302119"),GOLD)
		ink(Vector2(538,674),caption,15,IVORY)
		if player_level>0:
			plaque(Vector2(179,668),234,35,Color("162d28"),GOLD)
			ink(Vector2(179,674),"Lv.%d    ·    翡翠标记适合练级"%player_level,15,VERDIGRIS)
