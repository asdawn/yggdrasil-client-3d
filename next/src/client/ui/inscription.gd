extends RefCounted
## One presentation for the satchel, wardrobe, ground drops and item preview.
const Elven = preload("res://ui/elven.gd")
const Comfort = preload("res://ui/comfort.gd")
const FEATHER_CLOAK := 1063080
const Offhand = preload("res://ui/offhand.gd")
const NAMES := ["","素胚","精制","魔法","稀有","卓越","套装","传说"]
const COLORS := ["#9aaab0","#e5e7e1","#80e38e","#80bfff","#ffda6e","#54eed5","#ce9bff","#ffa352"]
const RUNES := ["风痕","空鸣","岩脊","回响","潮息","凝霜"]
const EFFECTS := ["急速 +1%（技能冷却向下取整）","幸运 +80，命中转会心 +1%","护甲 +3，受击减伤 12% 持续 3 秒","生命 +20，击杀回复生命 1%","法力 +12，击杀回蓝 0.25%","抗性 +1%，第一技能 +1 级"]
const PAIRS := ["冷却再缩短 8%","击杀回血翻倍","施法省蓝 10%"]
const PLUS := ["#8b979d","#c3d0d5","#ebf4f5","#c7ffec","#9ae8ff","#6ec6ff","#9da9ff","#b599ff","#ddacff","#ffc1ea","#ffb18f","#ff955d","#ffc64b","#fff0a1","#c5fff9","#fff9df"]

static func grade(item: Dictionary) -> int:
	var g := int(item.get("grade",0))
	if g>0:
		return clampi(g,1,7)
	match int(item.get("tpl",0)):
		1073022: return 4
		1075135: return 7
	return 1

# The displayed comparison mirrors gearBoost, equippedBonus and
# loadEquipment. Do not count cosmetic quest appearances as rolled grades.
static func stat(item: Dictionary,slot: int) -> int:
	if item.is_empty() or (item.get("max_dur",0)>0 and item.get("dur",0)<=0):
		return 0
	var tpl := int(item.get("tpl",0))
	var level := tpl%1000
	var g := int(item.get("grade",0))
	var p := clampi(item.get("plus",0),0,15)
	var d := maxi(0,p-9)
	var boost := maxi(0,g-1)*(1+level/40)+3*p+d*(d+1)/2
	var blessed:=int(item.get("blessing",0))
	if blessed>0:
		var old:=maxi(1,level/3)
		var now:=maxi(1,blessed/3)
		if slot==1:
			old=0 if tpl==1090001 else 3*(level-(1 if item.get("bound",0) and g==0 and tpl!=1074040 else 0))
			now=blessed*3
		elif slot==11:
			old=maxi(1,level/6)
			now=maxi(1,blessed/6)
		boost=maxi(boost,now-old+2*(1+blessed/40)+3*p+d*(d+1)/2)
	boost+=int(item.get("addition",0))
	if slot==1 and tpl==1090001:
		return boost
	# The first batches of the named bow have grade 0 but are field loot.
	if slot==1 and tpl==1074040:
		return 3*level+boost
	if slot==1 and ((tpl>=1001001 and tpl<=1006200) or (tpl>=1021001 and tpl<=1023200)):
		return 3*(level-(1 if item.get("bound",0) and g==0 else 0))+boost
	if slot==11 and (tpl==FEATHER_CLOAK or tpl/1000 in [1064,1076]) and item.get("max_dur",0)>0:
		return maxi(1,level/6)+boost
	if slot>=3 and slot<=7 and item.get("max_dur",0)>0:
		return maxi(1,level/3)+boost
	return 0

# Tier 1 field drops only. Starter copies share the template but have no grade.
# Match nxstore.ordinaryFieldGear. Binding a field drop does not make
# it a starter. Region loot uses separate rules and cannot be salvaged.
static func ordinary_field_gear(tpl: int,g: int) -> bool:
	var k := tpl/1000-1000
	var weapon := (k>=1 and k<=5) or (k>=21 and k<=23)
	var armour := (k>=31 and k<=35) or (k>=41 and k<=45) or (k>=51 and k<=55)
	return (weapon or armour) and tpl%1000>=1 and tpl%1000<=200 and g>=1 and g<=7

# Mirrors nxstore.FieldAccessory. A broken piece still yields powder.
static func field_accessory(item: Dictionary) -> bool:
	var id:=int(item.get("tpl",0))
	return id/1000 in [1061,1062] and id%1000 in range(1,201) and item.get("grade",0) in [1,2] and item.get("qty",1)==1 and not item.get("bound",0) and not item.get("plus",0) and not item.get("r1",0) and not item.get("r2",0)

static func accessory_bonus(item: Dictionary) -> Vector2i:
	if not field_accessory(item) or item.get("max_dur",0)<=0 or item.get("dur",0)<=0:
		return Vector2i.ZERO
	return Vector2i(5+item.tpl%1000,10 if item.grade==2 else 0)

static func salvage_powder(item: Dictionary,guard_enabled:=false) -> int:
	var g := int(item.get("grade",0))
	var p := int(item.get("plus",0))
	if field_accessory(item):
		return g
	if Offhand.known(item.get("tpl",0)):
		return int(g==1 and p==0 and item.get("qty",1)==1 and not item.get("bound",0) and not item.get("r1",0) and not item.get("r2",0))
	if p not in range(16) or item.get("bound",0) not in [0,1] or item.get("qty",1)!=1:
		return 0
	var tpl:=int(item.get("tpl",0))
	if ordinary_field_gear(tpl,g):
		return g+p/3
	# Cyan set items use grade 6 in storage but quality 5 for recycling.
	# Old regional drops may share a template. Never infer a grade from it.
	if not guard_enabled or g!=6 or item.get("max_dur")!=1000 or item.get("r1",0) or item.get("r2",0):
		return 0
	var durability:=int(item.get("dur",-1))
	if durability<0 or durability>1000:
		return 0
	match tpl:
		1077155: return 6+p/3
		1076110,1077110,1078110,1078195: return 7+p/3
	return 0

static func rune(id: int) -> bool:
	return (id>=2000031 and id<=2000036) or (id>=2100101 and id<=2100130)

static func effect(source: int, first: int) -> String:
	if source==2000008:
		return "消耗粉 ×1，清空双孔，纹片不返还"
	if not rune(source):
		return ""
	if Elven.extended(source):
		var info := Elven.row(source)
		if first==0 or not rune(first) or (Elven.index(first)^1)!=Elven.index(source):
			return info.effect
		return "正序 · "+info.pair if first==source-1 else "反序 · 只保留单枚效果"
	if first==0:
		return EFFECTS[source-2000031]
	if first==source-1 and first%2==1:
		return "正序 · "+PAIRS[(first-2000031)/2]
	return "反序 · 只保留单枚效果"

static func sockets(item: Dictionary) -> String:
	# White accessories, cloaks and offhands never have main-hand sockets.
	if int(item.get("tpl",0))/1000 in [1011,1012,1013,1014,1015,1016,1061,1062,1063,1064,1076]:
		return ""
	var a := int(item.get("r1",0))
	var b := int(item.get("r2",0))
	if not rune(a):
		return "空孔 ×2" if grade(item)==1 else ""
	var title: String = Elven.row(a).label
	if rune(b):
		title += "·"+Elven.row(b).label+" "+(Elven.row(a).pair if b==a+1 else "反序")
	else:
		title += " · 空孔 ×1"
	return title

static func problem(host, source: int, hand: Dictionary) -> String:
	if hand.is_empty():
		return "请先装备主手"
	if not host.map_view.map_key in host.map_view.chart.CITIES or host.floor_id!=0:
		return "回主城后刻纹"
	if grade(hand)!=1:
		return "仅限白色主手"
	if hand.get("max_dur",0)>0 and hand.dur<=0:
		return "请先修理武器"
	var first := int(hand.get("r1",0))
	if source==2000008:
		if first==0:
			return "暂无刻纹可清除"
	else:
		if hand.get("r2",0)!=0:
			return "孔满，请用粉清除"
		var i := Elven.index(source)
		if not rune(source) or first!=0 and (Elven.index(first)^1)!=i:
			return "需要同阶同组另一枚"
		var base: int = hand.tpl/1000
		if base in [1002,1022,1023,1074] and i%6/2!=0:
			return "弓限每阶第一组"
		if base==1011 and i%6/2!=1:
			return "盾限每阶第二组"
		if base==1013 and i%6/2!=2:
			return "法器限每阶第三组"
		if Elven.pick(host.cells,2000008).is_empty():
			return "缺刻纹粉"
	if host.coins<fee(source,hand):
		return "AQUA 不足"
	return ""

static func fee(source: int,hand: Dictionary) -> int:
	return 500 if source==2000008 else 500+20*(int(hand.get("tpl",0))%1000)

static func frame(c: CanvasItem, box: Rect2, g: int, level: int, phase: float) -> void:
	var color := Color(COLORS[g])
	var a := box.position+Vector2.ONE
	var b := box.end-Vector2.ONE
	var mid := box.get_center()
	var top := Vector2(mid.x,a.y)
	var width := minf(box.size.x,box.size.y)
	var l := clampi(level,0,15)
	var lit := Color(PLUS[l])
	var time := 0.0 if Comfort.reduced else phase
	if g==2:
		var d := width*.15
		c.draw_polyline(PackedVector2Array([a+Vector2(d,0),Vector2(b.x-d,a.y),Vector2(b.x,a.y+d),b-Vector2(0,d),b-Vector2(d,0),Vector2(a.x+d,b.y),Vector2(a.x,b.y-d),a+Vector2(0,d),a+Vector2(d,0)]),color,1.5,true)
	else:
		c.draw_rect(box.grow(-1),color,false,1.35,true)
	match g:
		3: c.draw_line(a+Vector2(3,3),Vector2(b.x-3,a.y+3),color,1.4,true)
		4:
			for corner in [a,b,Vector2(a.x,b.y),Vector2(b.x,a.y)]:
				c.draw_circle(corner,2.3,color)
		5: c.draw_colored_polygon(PackedVector2Array([top-Vector2(7,0),top+Vector2(0,6),top+Vector2(7,0)]),color)
		6:
			for i in [-1,1]:
				c.draw_arc(top+Vector2(i*3,2.5),4,0,TAU,16,color,1.7,true)
		7:
			for i in range(-3,4):
				c.draw_line(top+Vector2(i*4,0),top+Vector2(i*3,7-abs(i)),color,1.7,true)
	# The unenhanced item has no glow. Light, moving glints, orbital
	# sparks and finally a second counter-rotating stream build in stages.
	if l>0:
		var speed := .55+.073*l
		var pulse := .82+.18*sin(time*speed*3)
		for i in range(1+int(l/4.0)):
			c.draw_rect(box.grow(-3-i),Color(lit,(.11+.017*l)*pulse),false,1.5,true)
		var r := width*.39
		var pos := mid+Vector2(cos(time*speed),-sin(time*speed))*r
		if l>=2:
			c.draw_circle(pos,1.3,lit)
		if l>=4:
			c.draw_arc(mid,r,time*speed,time*speed+.24*l,20,Color(lit,.75),1.1,true)
		if l>=7:
			for i in range(1+(l-7)/2):
				var p := mid+Vector2.from_angle(time*speed+i*2.4)*r
				for axis in [Vector2.UP,Vector2.RIGHT]:
					c.draw_line(p-axis*2.5,p+axis*2.5,lit,1,true)
		if l>=12:
			c.draw_arc(mid,r*.78,-time*speed,-time*speed+.65*(l-9),18,Color("fff1c6"),1.4,true)
		if l==15:
			for i in 8:
				var v := Vector2.from_angle(time*.35+i*TAU/8)
				c.draw_line(mid+v*r*.76,mid+v*r*1.06,Color("ffffdc"),1.5,true)
	c.draw_string_outline(ThemeDB.fallback_font,a+Vector2(1,13),NAMES[g].left(1),HORIZONTAL_ALIGNMENT_LEFT,-1,12,3,Color("081322"))
	c.draw_string(ThemeDB.fallback_font,a+Vector2(1,13),NAMES[g].left(1),HORIZONTAL_ALIGNMENT_LEFT,-1,12,color)
	var text := "+"+str(l)
	var where := b-Vector2(7*text.length()+2,3)
	c.draw_string_outline(ThemeDB.fallback_font,where,text,HORIZONTAL_ALIGNMENT_LEFT,-1,12,3,Color("081322"))
	c.draw_string(ThemeDB.fallback_font,where,text,HORIZONTAL_ALIGNMENT_LEFT,-1,12,lit if l else Color("cfdbdf"))
