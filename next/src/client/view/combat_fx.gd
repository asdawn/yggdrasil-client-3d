extends RefCounted

const View = preload("res://view_math.gd")
const Art = preload("res://view/journey_art.gd")
const Skills = preload("res://ui/field_mouse.gd").SKILLS
const COLORS := {1:Color("ffb655"),2:Color("ff7942"),3:Color("63edc2"),90:Color("ffeda6")}
var numbers: Array[Dictionary] = []
var skill := 0
var title := ""
var target := Vector2i.ZERO
var begin := -100.0
var finish := -100.0
var until := -100.0

func reset() -> void:
	numbers.clear()
	until = -100
	finish = -100
	skill = 0

func cast(c, id: int, duration: int, eid: int) -> void:
	var job := floori(id/100.0)
	var slot := id%100-1
	if not Skills.has(job) or slot<0 or slot>=Skills[job].size() or Skills[job][slot].is_empty():
		return
	skill = id
	title = Skills[job][slot][0]
	begin = c.tick_now+c.sub_tick
	finish = begin+maxi(1,duration)
	until = maxf(until,finish+14)
	target = c.here
	for m in c.mobs:
		if m.eid==eid:
			target = Vector2i(m.x,m.y)
			break
	c.sound.cue("echo" if job==2 else ("silk" if job==3 else "slash"))


func number(now: float, at: Vector2i, amount: int, crit: bool, self_hit:=false, ember:=false) -> void:
	var tint := Color("ff414d") if self_hit else (Color("53b5ff") if crit else Art.GOLD)
	var lane := 0
	for row in numbers:
		if row.at==at and now-row.time<9:
			lane += 1
	if ember:
		tint=Color("ffab69")
	var prefix: String="余焰 " if ember else ("会心 " if crit else "")
	numbers.append({"time":now,"at":at,"text":prefix+"−%d"%amount,
		"tint":tint,"large":crit or self_hit,"self":self_hit,"shift":(lane%3)*24})
	until = maxf(until,now+21)


func label(c, at: Vector2, text: String, tint: Color, px: int) -> void:
	var font := ThemeDB.fallback_font
	var pos := at-Vector2(105,0)
	c.draw_string_outline(font,pos,text,HORIZONTAL_ALIGNMENT_CENTER,210,px,6,Color("12141e",tint.a))
	c.draw_string(font,pos,text,HORIZONTAL_ALIGNMENT_CENTER,210,px,tint)


func draw(c, foot: Vector2, cam: Vector2) -> void:
	var now: float = c.tick_now+c.sub_tick
	if skill and now>=begin and now<finish+14:
		var job := floori(skill/100.0)
		var tint: Color = COLORS[job]
		if skill in [202,204]:
			tint = Color("82dfff")
		var t := clampf((now-begin)/(finish-begin),0,1)
		var origin := foot-Vector2(0,80)
		var aim := View.design_of(Vector2(target)+Vector2(0.5,0.5),cam)
		var heading := origin.direction_to(aim)
		var age := clampf((now-finish)/14.0,0,1)
		var casting := now<finish and job==2
		label(c,foot-Vector2(0,163),("咏唱 · " if casting else "")+title,Color(tint,1-age*age),21)
		if now<finish:
			c.draw_rect(Rect2(foot-Vector2(48,154),Vector2(96,5)),Color("162231"))
			c.draw_rect(Rect2(foot-Vector2(48,154),Vector2(96*t,5)),tint)
		if not c.Comfort.reduced:
			Art.glow(c,origin,58+24*t,Color(tint,0.45*(1-age)))
			if now<finish:
				for i in 9:
					var ray := Vector2.RIGHT.rotated(TAU*i/9.0+4*t)
					c.draw_circle(origin+ray*(60-39*t),2.5,tint)
			else:
				burst(c,origin,aim,heading,tint,age)
	while not numbers.is_empty() and now-numbers[0].time>=21:
		numbers.pop_front()
	for row in numbers:
		var t := clampf((now-row.time)/21.0,0,1)
		var at := View.design_of(Vector2(row.at)+Vector2(0.5,0.5),cam)
		if row.self:
			at = foot+Vector2(53,-42)
		label(c,at-Vector2(0,65+59*t+row.shift),row.text,Color(row.tint,1-smoothstep(0.62,1,t)),27 if row.large else 22)


func burst(c, origin: Vector2, aim: Vector2, heading: Vector2, tint: Color, t: float) -> void:
	var light := Color(tint,1-t*t)
	match skill:
		201,203,204:
			var start := origin if skill==201 else aim+Vector2(95,-320)
			var orb := start.lerp(aim,minf(1.0,t*2.8))
			Art.glow(c,orb,85,light)
			c.draw_circle(orb,15*(1-t),Color("fff8ce"))
			if t>0.34:
				c.draw_arc(aim,100*(t-0.34),0,TAU,42,light,5,true)
				for i in 12:
					var ray := Vector2.RIGHT.rotated(i*PI/6)
					c.draw_line(aim+ray*45*t,aim+ray*81*t,light,4,true)
		202:
			for i in 7:
				var ray := Vector2.RIGHT.rotated(i*TAU/7.0+t*0.4)
				var prev := origin
				for j in range(1,7):
					var point := origin+ray*j*22+ray.orthogonal()*sin(j*9+i+t*11)*12
					c.draw_line(prev,point,light,3,true)
					prev = point
		301,302,303:
			for i in range(-3,4):
				if skill!=302 and i!=0:
					continue
				var start := aim+Vector2(i*25-40,-235) if skill==302 else origin
				var end := aim+Vector2(i*28,0)
				var tip := start.lerp(end,minf(t*1.8,1))
				c.draw_line(tip-start.direction_to(end)*51,tip,light,4,true)
				Art.glow(c,tip,38,light)
		_:
			var sweep := PI if skill==9004 else (TAU if skill==102 else 1.9)
			for i in 3:
				var a := heading.angle()-sweep*0.5
				c.draw_arc(origin,80+47*t-i*5,a,a+sweep*minf(1,t*2.6),46,Color(tint,light.a*(1-i*0.3)),5-i,true)
