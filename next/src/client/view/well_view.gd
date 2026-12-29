extends RefCounted
## Project the frozen server direction. Moving the player after lock never
## rotates the warning, including the dashed preview of the returning fan.
const Journey = preload("res://view/journey_art.gd")
const Art = preload("res://field_art.gd")
const Plates = preload("res://plates.gd")
const Bar = preload("res://ui/road_bar.gd")
const INK := Color("101725")
const GOLD := Color("ffcf75")
const RED := Color("ff725d")
const BLUE := Color("91dfff")
const JADE := Color("75ebbd")
const PHASE := {"weave":"瞄准","thread":"吐丝","drag":"拖茧","front":"前震","echo":"回声","stun":"破绽 ×2"}
const STATUS := ["车夫被困","车夫获救","未能救出"]
const TIP := {"weave":"丝线会跟着你。变红后横移。","thread":"避开红带！中丝后去火盆烧断。",
	"drag":"靠近白茧，停手按住 E 一秒。蛛后剩 35% 时收网。",
	"front":"避开实扇。虚线是下一击，瞄准石封能开侧门。",
	"echo":"反向回声！离开蓝色扇区。","stun":"蛛后失衡，攻击伤害翻倍。"}
const SKILL := ["","Shift 格挡 · 挡中强化下一击","Shift 耗火 · 护身 0.8 秒","Shift 半蓄诱导 · 重定吐丝或前震"]

static func receive(c, s: Dictionary, p: Dictionary) -> void:
	c.hint = TIP[s.Phase]
	if s.Phase=="drag" and p.get("Knife",false):
		c.hint = "靠近茧，按住 E 用小刀割丝（0.6 秒）。"
	if s.Phase in ["front","echo"] and s.Bull==1:
		c.hint = "护茧挡住了最后一击，先躲扇面，回声结束再打！"
	if s.Phase=="drag" and s.Well.Rescue!=0:
		c.hint = "站到蛛后右下方，让反向回声对准左上的裂石。"
	if p.Tether>0:
		c.hint = "牵丝 %.2f 秒   跑向任一火盆烧断蛛丝！" % (p.Tether/20.0)
	if p.HP<=0:
		c.hint = "已倒下。可以观战，队友仍能通关。"
	for ev in s.Events:
		if ev.ID!=p.ID:
			continue
		match ev.Kind:
			"shot":
				c.shot_at = s.Tick
				c.damage = ev.Value
			"hit":
				c.hit_at = s.Tick
			"range": c.hint = "距离太远，靠近蛛后再出手。"
			"need_draw": c.hint = "吐丝或前震时，蓄力 %d 拍才能诱导。" % Bar.draw_cost(p)
			"need_fire": c.hint = "先积火，等吐丝、前震或回声时护身。"
	if s.Tick-c.hit_at<14 and p.HP>0:
		c.hint = "受伤！中丝跑向火盆，震波看准扇面再躲。"

static func paint_tether(c, s: Dictionary, origin: Vector2, end: Vector2) -> void:
	if s.Phase=="weave":
		c.draw_dashed_line(origin,end,GOLD,3,14)
	if s.Phase=="thread":
		c.draw_line(origin,end,Color(RED,0.32),72)
		c.draw_line(origin,end,RED,4)
		c.Comfort.stripe(c,origin,end,36)
	for member in s.Players:
		if member.Tether>0:
			var pos: Vector2 = c.point(member.At)
			c.draw_line(origin,pos,BLUE,3)
			c.draw_arc(pos,32,-PI/2,-PI/2+TAU*member.Tether/40.0,32,RED,5)

static func paint_echo(c, origin: Vector2, axis: Vector2, preview: bool, tint: Color) -> void:
	var poly := PackedVector2Array([origin])
	for i in 33:
		poly.append(origin+axis.rotated(PI*(i/64.0-0.25))*520)
	var arena := PackedVector2Array([Vector2(45,105),Vector2(1235,105),Vector2(1235,565),Vector2(45,565)])
	for section in Geometry2D.intersect_polygons(poly,arena):
		if section.size()<3:
			continue
		c.draw_colored_polygon(section,Color(tint,0.08 if preview else 0.36))
		section.append(section[0])
		for i in section.size()-1:
			if preview:
				c.draw_dashed_line(section[i],section[i+1],tint,2,10)
			else:
				if c.Comfort.contrast:
					c.draw_line(section[i],section[i+1],Color.BLACK,8)
				c.draw_line(section[i],section[i+1],Color.WHITE if c.Comfort.contrast else tint,4 if c.Comfort.contrast else 3)

static func paint_exit(c, at: Vector2, opened: bool) -> void:
	c.draw_circle(at,38,INK)
	c.draw_arc(at,36,0,TAU,32,JADE if opened else GOLD,5)
	Journey.prop(c,Journey.PORTAL if opened else Journey.SEAL,at+Vector2(0,36),85,c.state.Tick)
	c.label(at.x-35,at.y+61,"回城侧门" if opened else "裂纹石封",17,JADE if opened else GOLD)

static func paint(c) -> void:
	var s: Dictionary = c.state
	var p: Dictionary = s.Players[0]
	var origin: Vector2 = c.point(s.Origin)
	var end: Vector2 = c.point(s.End)
	var direction := (end-origin).normalized()
	Journey.arena(c,true,s.Tick)
	if not s.get("Vault",{}).is_empty():
		preload("res://view/sluice.gd").tide(c,s)
	c.draw_rect(Rect2(85,145,1110,380),Color(BLUE,0.45),false,1)
	if s.Phase=="front":
		paint_echo(c,origin,direction,false,RED)
		paint_echo(c,origin,-direction,true,BLUE)
	elif s.Phase=="echo":
		paint_echo(c,origin,-direction,false,BLUE)
	paint_tether(c,s,origin,end)
	paint_exit(c,c.point(s.Objects[0].At),s.Well.Open)
	c.draw_object(s.Objects[4])
	for i in [1,2]:
		var pit: Vector2 = c.point(s.Objects[i].At)
		Journey.glow(c,pit,97,Color("ffb54b88"))
		c.draw_arc(pit,48,0,TAU,48,GOLD,1.8)
		Journey.prop(c,Journey.BRAZIER,pit+Vector2(0,23),74,s.Tick)
		c.label(pit.x-17,pit.y+46,"烧丝",16,GOLD)
	if s.Well.Rescue==0:
		var cocoon: Vector2 = c.point(s.Objects[3].At)
		if s.Phase=="drag":
			c.draw_line(origin,cocoon,Color.WHITE,2)
			c.draw_arc(cocoon,86,0,TAU,48,JADE,2)
		Journey.prop(c,Journey.COCOON,cocoon+Vector2(0,40),93,s.Tick)
		c.label(cocoon.x-37,cocoon.y+58,"长按 E" if s.Phase=="drag" else "车夫",18)
	c.draw_beast("spider",origin,end,152)
	c.draw_arc(origin,35,0,TAU,32,RED,2)
	if s.Phase in ["front","echo"]:
		c.draw_arc(origin,62,-PI/2,-PI/2+TAU*s.Left/(56.0 if s.get("ChillUntil",0)>s.Tick else 40.0),48,BLUE if s.Phase=="echo" else RED,6)
	if s.Phase=="stun":
		c.draw_arc(origin,67,-PI/2,-PI/2+TAU*s.Left/60.0,48,JADE,6)
	c.draw_party(origin)
	c.label(46,48,"克诺索斯   /   西井",29,GOLD)
	c.label(46,81,"引回声击碎石封，开辟回城侧门",17,BLUE)
	c.label(470,46,"织潮蛛后     %d / 360" % s.Bull,23)
	c.draw_rect(Rect2(470,62,344,10),Color("394451"))
	c.draw_rect(Rect2(470,62,344*s.Bull/360.0,10),RED)
	for threshold in [0.35,0.7]:
		c.draw_rect(Rect2(470+344*threshold,59,2,16),GOLD)
	c.label(943,46,"生命 %d/3    %s" % [p.HP,STATUS[s.Well.Rescue]],21,JADE)
	c.label(943,79,"侧门已开" if s.Well.Open else "侧门封闭",17,BLUE)
	c.label(45,607,"%s    %.2f 秒" % [PHASE[s.Phase],s.Left/20.0],22,GOLD)
	c.label(285,607,c.hint,19)
	c.label(928,607,p.Kit.Name+"    "+("救援 %d%%" % (p.Work*100.0/Bar.rescue_ticks(p)) if p.Work else Bar.show_recovery(p)),19,JADE)
	var tip: String = SKILL[p.Kit.Job]
	if p.Kit.Job==3 and Bar.draw_cost(p)==8:
		tip = "Shift 蓄 8 拍诱导 · 重定吐丝或前震"
	c.label(45,651,Bar.PRIMARY[p.Kit.Job]+"      "+tip+"      冷却 %.2f 秒" % (p.Cooldown/20.0),19,JADE)
	c.label(45,695,"WASD 移动    E 救人    Esc 撤退    F8 预警    F9 动态    F10 声音",18)
	c.draw_tech(p)
	if s.Done:
		c.panel(Rect2(222,190,836,304))
		c.label(274,253,"西井重归平静" if s.Bull==0 else "倒在蛛网里",31,GOLD)
		if s.Bull==0:
			c.label(274,309,STATUS[s.Well.Rescue]+"    ·    "+("回声击碎了石封" if s.Well.Open else "石封仍在"),22)
			if not s.get("Vault",{}).is_empty():
				c.label(274,361,"旧水道   %.1f 秒    ·    %s"%[s.Vault.Elapsed/20.0,"双闸齐开" if s.Vault.Plates==3 else "单闸通行"],19,BLUE)
			else:
				c.label(274,361,"持有第三本技能书，可到迈锡尼看板交付。",19,BLUE)
			c.label(274,396,c.result.receipt,17,JADE)
			c.label(274,437,exit_text(s,c.result.status),22,JADE)
		else:
			c.label(274,317,"中丝后靠近火盆。前震和回声之间有两秒可以换位。",21)
			c.label(274,433,"Enter  返回营地，再按 Q 重试",22,JADE)

static func exit_text(s: Dictionary, status: int) -> String:
	if status==1:
		return "战果未保存，按 Enter 重试"
	return "Enter  经侧门直达迈锡尼" if s.Well.Open else "Enter  沿原路返回营地"
