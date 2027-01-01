extends Control
## The values are read from the field snapshot and the local, uncommitted draft.
const KEYS:=["攻击力","防御力","攻击成功率","会心率","掉宝幸运","普攻间隔","防御成功率","装备幸运"]
var text:=""
var values:=[]
var meters:=[]
var xp_fill:=0.
var points:=[0,0,0,0]

func update_growth(level:int,xp:int,need:int,draft:Array) -> void:
	var fill:=1. if level>=200 else clampf(float(xp)/maxi(need,1),0.,1.)
	if xp_fill!=fill or points!=draft:
		xp_fill=fill
		points=draft.duplicate()
		queue_redraw()

func update_values(hp:int,mhp:int,mp:int,mmp:int,life_gain:int,mana_gain:int,rows:Array) -> void:
	var bars:=[[hp,mhp,life_gain],[mp,mmp,mana_gain]]
	if values==rows and meters==bars:
		return
	values=rows
	meters=bars
	text=""
	for i in values.size():
		text+=KEYS[i]+" "+values[i]+"  "
	queue_redraw()

func ink(pos:Vector2,words:String,color:Color,width:int,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font:=get_theme_default_font()
	var px:=15
	while px>11 and font.get_string_size(words,align,-1,px).x>width:
		px-=1
	draw_string(font,pos,words,align,width,px,color)

func _attribute(i:int) -> void:
	var y:=151+38*i
	var tone:Color=[Color("ffc294"),Color("a1e4d7"),Color("ec9f98"),Color("b8c6ff")][i]
	var selected:bool=points[i]>0
	var tint:=Color("8aeac5") if selected else tone
	draw_rect(Rect2(0,y,226,32),Color("183632") if selected else Color("11181df2"))
	draw_rect(Rect2(0,y,3,32),tint.darkened(.35))
	draw_line(Vector2(3,y+31),Vector2(226,y+31),Color(tint,.42))
	var c:=Vector2(18,y+16)
	draw_circle(c,12,Color("0c1013"))
	draw_arc(c,11,0.,TAU,24,Color(tint,.6),1.,true)
	# Sword, fletching, shield and a four-point star.
	var marks:Array=[
		[-5,5, 3,-5, 6,-6, 5,-3, -4,5, -5,5, -6,6],
		[-5,6, -3,-1, 2,-6, 6,-6, 5,-2, 0,3, -3,3, 4,-4],
		[0,-6, 6,-4, 5,2, 0,7, -5,2, -6,-4, 0,-6, 0,4],
		[0,-8, 2,-2, 7,0, 2,2, 0,8, -2,2, -7,0, -2,-2, 0,-8]
	][i]
	var path:=PackedVector2Array()
	for k in range(0,marks.size(),2):
		path.append(c+Vector2(marks[k],marks[k+1]))
	draw_polyline(path,tint,1.5,true)
	if i==0:
		draw_line(c+Vector2(-6,0),c+Vector2(0,6),tone,1.6,true)

func _draw() -> void:
	draw_rect(Rect2(0,-8,344,5),Color("070d13"))
	draw_rect(Rect2(0,-7,344*xp_fill,3),Color("ecb454"))
	for k in range(1,10):
		draw_rect(Rect2(floori(34.4*k),-8,1,5),Color("634933"))
	for i in 4:
		_attribute(i)
	for i in meters.size():
		var m:Array=meters[i]
		var x:=174*i
		var r:=Rect2(x,0,170,33)
		draw_rect(r,Color("140f12"))
		var bar:=r.grow(-2)
		bar.size.x*=clampf(float(m[0])/maxi(m[1],1),0.,1.)
		var tint:=Color("ab2737") if not i else Color("245d9e")
		draw_rect(bar,tint)
		for j in 8:
			draw_rect(Rect2(x+2,31-2*j,bar.size.x,2),Color(Color.BLACK,.48-.056*j))
		draw_rect(Rect2(x+2,3,bar.size.x,1),Color("fff1d474"))
		for k in range(1,5):
			draw_rect(Rect2(x+2+floori(33.2*k),27,1,4),Color("ffdaa392"))
		draw_rect(r,Color("a78350"),false,1.)
		draw_rect(Rect2(x+2,2,bar.size.x,4),Color("ffffff16"))
		ink(Vector2(x+7,22),"法力" if i else "生命",Color("ffe7c9"),34)
		var digits:="%d / %d"%[m[0],m[1]]
		if m[2]:
			digits+=" → %d"%(m[1]+m[2])
		ink(Vector2(x+41,22),digits,Color("aaffda") if m[2] else Color.WHITE,122,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in values.size():
		var x:=174*(i%2)
		var y:=37+27*floori(i*.5)
		var changed:bool="→" in values[i] and values[i].get_slice(" → ",0)!=values[i].get_slice(" → ",1)
		draw_rect(Rect2(x,y,170,25),Color("14332e") if changed else Color("101417da"))
		if changed:
			draw_rect(Rect2(x,y,2,25),Color("90f3c9"))
		draw_line(Vector2(x,y+25),Vector2(x+170,y+25),Color("654924"))
		ink(Vector2(x+6,y+18),KEYS[i],Color("dbc095"),78)
		ink(Vector2(x+65 if i!=2 else x+87,y+18),values[i] if changed else values[i].get_slice(" → ",0),Color("90f3c9") if changed else Color("fff4dc"),98 if i!=2 else 76,HORIZONTAL_ALIGNMENT_RIGHT)
