extends Control
## The values are read from the field snapshot and the local, uncommitted draft.
const KEYS:=["攻击力","防御力","攻击成功率","暴击率","幸运","普攻间隔"]
var text:=""
var values:=[]
var meters:=[]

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

func _draw() -> void:
	for i in meters.size():
		var m:Array=meters[i]
		var x:=174*i
		var r:=Rect2(x,0,170,33)
		draw_rect(r,Color("140f12"))
		var bar:=r.grow(-2)
		bar.size.x*=clampf(float(m[0])/maxi(m[1],1),0.,1.)
		draw_rect(bar,Color("822331") if not i else Color("1c497c"))
		draw_rect(r,Color("a78350"),false,1.)
		draw_rect(Rect2(x+2,2,bar.size.x,4),Color("ffffff16"))
		ink(Vector2(x+7,22),"法力" if i else "生命",Color("ffe7c9"),34)
		var digits:="%d / %d"%[m[0],m[1]]
		if m[2]:
			digits+=" → %d"%(m[1]+m[2])
		ink(Vector2(x+41,22),digits,Color("aaffda") if m[2] else Color.WHITE,122,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in values.size():
		var x:=174*(i%2)
		var y:=38+34*floori(i*.5)
		draw_rect(Rect2(x,y,170,32),Color("101417da"))
		draw_line(Vector2(x,y+32),Vector2(x+170,y+32),Color("654924"))
		ink(Vector2(x+6,y+22),KEYS[i],Color("dbc095"),78)
		ink(Vector2(x+65 if i!=2 else x+87,y+22),values[i],Color("90f3c9") if "→" in values[i] else Color("fff4dc"),98 if i!=2 else 76,HORIZONTAL_ALIGNMENT_RIGHT)
