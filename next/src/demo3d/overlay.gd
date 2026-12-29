extends Control
## Screen-space labels and hit regions share Godot canvas coordinates.
const NAVY:=Color("100f12f2")
const BRASS:=Color("8e7044")
const GOLD:=Color("e4c185")
const IVORY:=Color("fff7db")
const FADED:=Color("ac9c82")
const ACCENTS:=[Color("e2b466"),Color("a7c4dc"),Color("b6bd86")]
var game
var face:=SystemFont.new()
var serif:=SystemFont.new()

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	face.font_names=["Noto Sans CJK SC","Microsoft YaHei","PingFang SC","WenQuanYi Micro Hei"]
	face.font_weight=500
	serif.font_names=["Noto Serif CJK SC","Songti SC","SimSun","Noto Sans CJK SC"]
	serif.font_weight=700

func title(text:String, p:Vector2, px:int, color:Color, fancy=false):
	var f:Font=serif if fancy else face
	var extent:=f.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
	var at:=(p+Vector2(-extent.x/2,(f.get_ascent(px)-f.get_descent(px))*0.5)).round()
	draw_string_outline(f,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,3,Color("09070aed"))
	draw_string(f,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func plate(mid:Vector2,w:float,h:float,fill:Color,border:Color,cut=8.0):
	var a:=mid-Vector2(w,h)*0.5
	var pts:=PackedVector2Array()
	for off in [Vector2(cut,0),Vector2(w-cut,0),Vector2(w,cut),Vector2(w,h-cut),Vector2(w-cut,h),Vector2(cut,h),Vector2(0,h-cut),Vector2(0,cut)]:
		pts.append(a+off)
	draw_colored_polygon(pts,fill)
	pts.append(pts[0])
	draw_polyline(pts,border,1.4,true)

func jewel(mid:Vector2,r:float,color:Color):
	draw_colored_polygon(PackedVector2Array([mid+Vector2.UP*r,mid+Vector2.RIGHT*r,mid+Vector2.DOWN*r,mid+Vector2.LEFT*r]),color)

func slot_center(i:int) -> Vector2:
	return Vector2(size.x/2+(i-1)*125,size.y-39)

func slot_at(p:Vector2) -> int:
	for i in 3:
		if Rect2(slot_center(i)-Vector2(61,21),Vector2(122,42)).has_point(p): return i
	return -1

func emblem(center:Vector2,index:int,color:Color):
	draw_set_transform(center,-0.69 if index==2 else 0.67)
	var p:=Vector2.ZERO
	match index:
		0:
			draw_colored_polygon(PackedVector2Array([Vector2(0,-18),Vector2(4,-12),Vector2(3,7),Vector2(-3,7),Vector2(-4,-12)]),color)
			draw_line(Vector2(0,-13),Vector2(0,6),NAVY,1.35,true)
			draw_line(Vector2(-9,7),Vector2(9,7),color,2.6,true)
			draw_line(Vector2(0,7),Vector2(0,16),color,3,true)
			jewel(Vector2.DOWN*16,3,color)
		1:
			draw_line(Vector2.DOWN*17,Vector2.UP*5,color,3,true)
			draw_arc(Vector2.UP*10,8.2,-0.43,PI+0.43,16,color,2,true)
			jewel(Vector2.UP*11,5.8,color)
			jewel(Vector2.DOWN*9,3.8,color)
		2:
			draw_arc(Vector2.RIGHT*6,16,PI/2,1.5*PI,22,color,2.9,true)
			draw_line(Vector2(6,-16),Vector2(6,16),color,1.2,true)
			draw_line(Vector2(-15,0),Vector2(13,0),color,2,true)
			jewel(p+Vector2.LEFT*15,3.9,color)
	draw_set_transform(Vector2.ZERO)

func header():
	var p:=Vector2(92,46)
	# Enamel escutcheon and forged metal edge.
	var shield:=PackedVector2Array([Vector2(31,29),Vector2(48,26),Vector2(65,29),Vector2(63,50),Vector2(58,59),Vector2(48,68),Vector2(38,59),Vector2(33,50),Vector2(31,29)])
	draw_colored_polygon(shield,Color("591f18"))
	draw_polyline(shield,Color("1c1410"),5.,true)
	draw_polyline(shield,Color("cdac71"),1.6,true)
	for d in [-1,1]:
		var q:=Vector2(48,44)
		draw_polyline([q, q+Vector2(8*d,-6),q+Vector2(10*d,-12)],GOLD,1.7,true)
		draw_line(q+Vector2(8*d,-6),q+Vector2(13*d,-8),GOLD,1.3,true)
		draw_line(q+Vector2(4*d,-3),q+Vector2(4*d,-11),GOLD,1.2,true)
	draw_colored_polygon([Vector2(43,43),Vector2(53,43),Vector2(48,57)],GOLD)
	title("黑棘堡",p+Vector2(23,-4),22,Color("ecd3a6"),true)
	draw_line(p+Vector2(-14,14),p+Vector2(72,14),Color("2d201a"),3,true)
	draw_line(p+Vector2(-14,14),p+Vector2(72,14),BRASS,1,true)
	jewel(p+Vector2(73,14),3,GOLD)

func footer():
	var m:=slot_center(1)
	plate(m,420,61,Color("151214"),Color("171415"),9)
	plate(m,415,56,Color("38322b"),Color("726558"),9)
	plate(m,388,49,NAVY,Color("211a18"),5)
	for d in [-1,1]:
		for y in [-16,0,16]:
			var p:=m+Vector2(d*199,y)
			draw_circle(p,4,Color("151310"),true,-1,true)
			draw_circle(p,3,BRASS,true,-1,true)
			draw_circle(p+Vector2(-1,-1),1,GOLD,true,-1,true)
	for i in 3:
		var mid:=slot_center(i)
		var current:bool=i==game.active
		var hovered:=slot_at(get_local_mouse_position())==i
		var tint:Color=ACCENTS[i]
		var fill:Color=Color("201c19")
		if current: fill=[Color("54251b"),Color("233239"),Color("2d392a")][i]
		if hovered: fill=fill.lightened(.058)
		plate(mid,120,41,fill,BRASS if current else Color("554b3e"),3)
		draw_line(mid+Vector2(-56,18),mid+Vector2(56,18),Color("070507"),1,true)
		draw_line(mid+Vector2(-56,-18),mid+Vector2(56,-18),Color("776048"),1,true)
		if current:
			draw_line(mid+Vector2(-55,19),mid+Vector2(55,19),GOLD,1.4,true)
			jewel(mid+Vector2(0,19),5,Color("241911"))
			jewel(mid+Vector2(0,19),3,tint)
		emblem(mid+Vector2(-34,0),i,tint if current else FADED)
		title(game.JOBS[i],mid+Vector2(7,0),18,IVORY if current else FADED,true)
		title(str(i+1),mid+Vector2(44,1),13,GOLD,true)

func _draw():
	for npc in game.vendors:
		var pos:Vector2=game.cam.unproject_position(npc.position+Vector3.UP*2.44)
		title(game.VENDORS[game.vendors.find(npc)],pos,14,Color("e2cb9f"),true)
	for actor in game.beasts:
		if not actor.visible: continue
		if game.life[actor]==game.max_life(actor) and actor!=game.hover: continue
		var bar:Vector2=game.cam.unproject_position(actor.position+Vector3.UP*(3.1 if actor==game.beasts[0] else 1.63))
		draw_rect(Rect2(bar-Vector2(32,3),Vector2(64,6)),NAVY)
		draw_rect(Rect2(bar-Vector2(31,2),Vector2(62.0*game.life[actor]/game.max_life(actor),4)),Color("fa6351"))
	var node:Node3D=game.hover
	if node and node.visible and slot_at(get_local_mouse_position())==-1:
		var pos:=get_local_mouse_position()+Vector2(0,-39)
		pos.x=clampf(pos.x,90,size.x-90)
		pos.y=maxf(24,pos.y)
		plate(pos,164,36,NAVY,BRASS)
		title(game.label_for(node),pos,17,IVORY)
	if game.seconds<game.message_until:
		var pos:=Vector2(size.x/2,size.y-114)
		plate(pos,466,47,NAVY,BRASS)
		title(game.message,pos,17,IVORY)
	header()
	footer()
