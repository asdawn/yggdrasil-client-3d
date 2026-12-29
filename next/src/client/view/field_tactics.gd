extends RefCounted

const Journey = preload("res://view/journey_art.gd")
const View = preload("res://view_math.gd")
const BIT := 1 << 20
const WARN := Color("ff845e")
const ICE := Color("89dbff")
const SAFE := Color("77e6b4")
const GOLD := Color("ffd681")
const ADVICE := ["","避开咬击格，别让两狼前后夹攻","落石砸两次，沿对角走出十字","田鼠偷粮后会回巢回血，抢在它回巢前击倒",
	"背甲减伤，诱它咬空再反击","离开落点，趁穴蝠落地追击","绕开蛛网，网内移速减半","冲进两格内让蛛丝松弛，或退到七格外",
	"把穴卫引出柱旁三格，避开震地","陨石锁定一格，离开火圈","九头蛇锁定九格毒潮，退开两格"]

static func decode(v: PackedStringArray) -> Dictionary:
	if v.size()==10:
		# A legacy row has no target. (0,0) itself can be a valid lock.
		return {"move":0,"aim":Vector2i.ZERO,"after":0,"has_aim":false}
	if v.size()==15:
		if not v[14].is_valid_int() or int(v[14])<0 or int(v[14])>255:
			return {}
	elif v.size()!=14:
		return {}
	for i in range(10,14):
		if not v[i].is_valid_int() or int(v[i])<0:
			return {}
	if int(v[10])>=ADVICE.size() or int(v[11])>=960 or int(v[12])>=128 or int(v[13])>60:
		return {}
	return {"hits":int(v[14]) if v.size()==15 else 0,"move":int(v[10]),"aim":Vector2i(int(v[11]),int(v[12])),"after":int(v[13])}

static func tile(c,center: Vector2,radius: int,color: Color) -> void:
	var half := Vector2.ONE*View.K*(radius+0.5)
	var rect := Rect2(center-half,half*2)
	c.draw_rect(rect,Color(color,0.14))
	c.draw_rect(rect,color,false,2)
	if Journey.Comfort.contrast and color==WARN:
		c.draw_rect(rect,Color.BLACK,false,7)
		c.draw_rect(rect,Color.WHITE,false,3)
		c.draw_line(rect.position,rect.end,Color.WHITE,3)
		c.draw_line(center+Vector2(half.x,-half.y),center+Vector2(-half.x,half.y),Color.WHITE,3)

static func slam(m: Dictionary) -> bool:
	return m.get("move",-1)==0 and m.wind>0 and m.kind=="B" and m.elite and m.get("has_aim",true)

static func has_mark(m: Dictionary) -> bool:
	return m.get("move",0)!=0 or slam(m)

static func clear_tile(c,source: Vector2i,cell: Vector2i) -> bool:
	return floori(cell.x/192.)==floori(source.x/192.) and c.field_mouse.clear_shot(c,source,cell)

static func slam_cells(c,m: Dictionary) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var source := Vector2i(m.x,m.y)
	for delta in [Vector2i.ZERO,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		var cell: Vector2i = m.aim+delta
		if clear_tile(c,source,cell):
			cells.append(cell)
		if m.after==0:
			break
	return cells

static func mark(c,m: Dictionary,cam: Vector2) -> void:
	if slam(m):
		for cell in slam_cells(c,m):
			tile(c,View.design_of(Vector2(cell)+Vector2(0.5,0.5),cam),0,WARN)
		return
	var at := View.design_of(Vector2(m.x+0.5,m.y+0.5),cam)
	var aim := View.design_of(Vector2(m.aim)+Vector2(0.5,0.5),cam)
	var active: bool = m.wind>0
	match m.move:
		1:
			if active:
				tile(c,aim,0,WARN)
				c.draw_line(at,aim,WARN,3)
			elif m.after>0 and m.elite:
				c.draw_arc(at,40,0,TAU,30,SAFE,4)
			elif m.after>0:
				c.draw_dashed_line(at,aim,GOLD,3,9)
				tile(c,aim,0,GOLD)
		2:
			if active or m.after>=20:
				for delta in [Vector2.ZERO,Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
					tile(c,aim+delta*View.K,0,WARN if active else GOLD)
		3:
			if m.after>0:
				c.draw_dashed_line(at,aim,GOLD,4,12)
				c.draw_circle(at-Vector2(0,58),7,GOLD)
		4:
			if at!=aim and m.after==0:
				var rear := (at-aim).angle()
				c.draw_arc(at,42,rear-PI*0.5,rear+PI*0.5,22,ICE,7)
		5:
			if active:
				c.draw_dashed_line(at,aim,WARN,3,10)
				tile(c,aim,0,WARN)
		6:
			if active or m.after>0:
				tile(c,aim,1,WARN if active else ICE)
				if m.after>0:
					for i in 8:
						c.draw_line(aim,aim+Vector2.RIGHT.rotated(i*PI/4)*115,Color(ICE,0.65),2)
		7:
			if active:
				c.draw_line(at,aim,ICE,3)
				tile(c,at,2,SAFE)
		10:
			if active:
				tile(c,aim,1,WARN)
		9:
			if active:
				var t := clampf(1.0-(m.wind-c.sub_tick)/34.0,0,1)
				tile(c,aim,0,WARN)
				c.draw_arc(aim,32,-PI/2,-PI/2+TAU*t,48,GOLD,4,true)
				var rock := aim+Vector2(122,-340)*(1.0-t*t)
				for i in 9:
					c.draw_circle(rock+Vector2(3,-9)*i,20-i*1.8,Color(WARN,0.65-i*0.065))
				c.draw_circle(rock,13,GOLD)
				c.draw_string(ThemeDB.fallback_font,aim+Vector2(-70,68),"单格陨石",HORIZONTAL_ALIGNMENT_CENTER,140,19,GOLD)
			elif m.after>0:
				Journey.glow(c,aim,140,Color(WARN,m.after/10.0))
				c.draw_arc(aim,70-m.after*5,0,TAU,40,GOLD,3)
		8:
			tile(c,aim,3,ICE)
			Journey.glow(c,aim,130,Color("70d6ff6f"))
			Journey.prop(c,Journey.COLUMN,aim+Vector2(0,25),100,c.tick_now)
			c.draw_arc(aim,49,0,TAU,56,ICE,2)
			if active:
				tile(c,at,2,WARN)
			elif m.after>0:
				# Ring of Chebyshev radius 2..3. The 3x3 core stays safe.
				for side in [-1,1]:
					for rect in [Rect2(-3.5,side*2.5-1,7,2),Rect2(side*2.5-1,-1.5,2,3)]:
						c.draw_rect(Rect2(aim+rect.position*View.K,rect.size*View.K),Color(WARN,0.35))
				tile(c,aim,1,SAFE)
				c.draw_arc(aim,60,-PI/2,-PI/2+TAU*(m.after-1)/24.0,52,GOLD,4)
				for side in [-1,1]:
					for i in range(-3,4):
						for offset in [Vector2(i,side*3),Vector2(side*3,i)]:
							var p: Vector2 = aim+offset*View.K
							c.draw_line(p-Vector2(8,8),p+Vector2(8,8),WARN,2)
							c.draw_line(p-Vector2(8,-8),p+Vector2(8,-8),WARN,2)
	if (m.move in [3,4,5]) and m.after>0:
		c.draw_arc(at,39,0,TAU,32,SAFE,4)

static func hint(m: Dictionary, here: Vector2i) -> String:
	if slam(m):
		return "十字重击 · 从中心向斜角闪避" if m.after>0 else "重击 · 离开锁定格"
	if m.move==1 and m.after>0:
		if m.elite:
			return "头狼扑空 · 绿环内反击伤害翻倍"
		return "狼群绕后 · 离开咬击格" if m.after<=2 else "伤狼退向巢穴 · 留意狼群"
	if m.move==8 and m.after>0:
		return "石柱余震 %.2f 秒 · 进绿框或退出柱外三格" % (maxi(0,m.after-1)/20.0)
	if m.move==6 and m.after>0 and maxi(absi(m.aim.x-here.x),absi(m.aim.y-here.y))<=1:
		return "陷入蛛网 · 移速减半，离开蓝框"
	if m.after>0 and m.move in [3,4,5]:
		return "绿环破绽 · 现在攻击伤害翻倍"
	if m.move==2 and m.after>=20:
		return "还有第二轮落石 · 立即离开十字"
	return ADVICE[m.move]

static func draw(c) -> void:
	var best := -1000
	var focus := {}
	for m in c.mobs:
		if not has_mark(m):
			continue
		var d := maxi(absi(m.x-c.here.x),absi(m.y-c.here.y))
		if d>15:
			continue
		mark(c,m,c.camera())
		var priority := -d
		if m.wind>0:
			priority += 100 - int(m.wind)
		elif m.move==8 and m.after>0:
			priority += 110-int(m.after)
		elif m.after>0:
			priority += 40
		elif d>6:
			continue
		if m.eid==c.target_eid:
			priority += 10
		if priority>best:
			best = priority
			focus = m
	if focus.is_empty():
		return
	var warning := str(focus.name)+"   "+hint(focus,c.here)
	if focus.wind>0:
		warning += "   %.2f 秒" % (focus.wind/20.0)
	c.draw_rect(Rect2(329,82,622,37),Color("101725e5"))
	c.draw_string(ThemeDB.fallback_font,Vector2(338,107),warning,HORIZONTAL_ALIGNMENT_CENTER,604,17,GOLD)
