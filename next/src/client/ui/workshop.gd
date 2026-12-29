extends RefCounted
const NAMES := ["未镶嵌","归雁","灯芯","炉心"]
const DETAILS := ["","战士反击额外伤害 +14 / +21","法师每层火额外伤害 +2 / +3","弓手蓄力 18–23 拍时伤害 +10 / +15"]
const TEMPER := Rect2(476,549,318,43)
const REMOVE := Rect2(814,549,290,43)

static func line(c,x: int,y: int,t: String,tint:=Color("fff1d6"),px:=18) -> void:
	c.draw_string(ThemeDB.fallback_font,Vector2(x,y),t,HORIZONTAL_ALIGNMENT_LEFT,636,px,tint)

static func use(s,code: int) -> void:
	var b = s.map_view.bell
	if code in [KEY_UP,KEY_DOWN]:
		b.recipe = posmod(b.recipe+(1 if code==KEY_DOWN else -1),3)
		b.message = ""
	elif code==KEY_X:
		b.workshop = false
	elif code==KEY_0 and b.socket:
		b.send(s,39)
	elif code==KEY_T:
		if not (b.steps&(b.AXLE|b.REPORT|b.SCOUT)):
			b.note("先完成修轴、证词或护送任一任务。")
		elif not b.forged&(1<<b.recipe) or b.tempered&(1<<b.recipe):
			b.note("只能精炼已锻造的普通嵌件。")
		elif b.bronze<3:
			b.note("精炼需要 3 铜片。")
		else:
			b.send(s,36+b.recipe)
	elif code in [KEY_ENTER,KEY_KP_ENTER]:
		if b.socket==b.recipe+1:
			b.note("已装备。按 0 卸下，换装免费。")
		elif b.forged&(1<<b.recipe):
			b.send(s,33+b.recipe)
		elif b.bronze>=b.recipe+2:
			b.send(s,30+b.recipe)
		else:
			b.note("铜片不足。首次调查路标或赢得首领战可获得。")

static func click(s,pos: Vector2) -> bool:
	for i in 3:
		if Rect2(476,204+58*i,628,51).has_point(pos):
			s.map_view.bell.recipe = i
			return true
	if TEMPER.has_point(pos):
		use(s,KEY_T)
		return true
	if REMOVE.has_point(pos):
		use(s,KEY_0)
		return true
	return false

static func page(c,field) -> void:
	var b = field.bell
	var ui = field.BellPage
	line(c,476,176,"墨隆的工坊     /     点击选嵌件    ·    可与饰物叠用",ui.GOLD,21)
	for i in 3:
		var rect := Rect2(476,204+58*i,628,51)
		var active: bool = b.socket==i+1
		var made: bool = b.forged&(1<<i)!=0
		c.draw_rect(rect,Color("23504b") if b.recipe==i else ui.STONE)
		if b.recipe==i:
			c.draw_rect(rect,ui.MINT,false,1)
		line(c,495,236+58*i,NAMES[i+1]+("   ✦ 精炼" if b.tempered&(1<<i) else ""),ui.GOLD)
		line(c,744,236+58*i,["职业进攻","战技循环","保命"][i],ui.LIGHT)
		line(c,972,236+58*i,"已装备" if active else ("已锻造" if made else "%d 铜片"%(i+2)),ui.MINT)
	var i: int = b.recipe
	var effect: String = [DETAILS[field.guide.job],"F 冷却缩短 1.5 / 2.5 秒","每场首次致命伤保留 1 生命"][i]
	line(c,476,408,effect,ui.LIGHT,20)
	line(c,476,443,["步速 −2","主攻底伤 −3","主攻底伤 −4 / −2"][i]+"      ·      数值顺序为普通 / 精炼",ui.DIM,16)
	var action := "锻造并装备   %d 铜片"%(i+2)
	if b.forged&(1<<i):
		action = "已装备" if b.socket==i+1 else "换装   免费"
	ui.button(c,ui.MAIN,action,b.socket!=i+1)
	ui.button(c,ui.SECOND,"返回对话",true)
	ui.button(c,TEMPER,"精炼   3 铜片",b.forged&(1<<i)!=0 and b.tempered&(1<<i)==0)
	ui.button(c,REMOVE,"卸下嵌件",b.socket!=0)
	line(c,149,627,b.message if Time.get_ticks_msec()<b.expires else "修好车轴、写下证词或护送斥候，任选一项开放精炼。嵌件只在狮门与西井生效。",ui.MINT,17)
