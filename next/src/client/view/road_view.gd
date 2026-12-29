extends Node2D
## One renderer for both the laboratory and the authenticated server.
const Journey = preload("res://view/journey_art.gd")
const Fauna = preload("res://view/fauna.gd")
const Gait = preload("res://view/gait.gd")
const Well = preload("res://view/well_view.gd")
const Bar = preload("res://ui/road_bar.gd")
const Art = preload("res://field_art.gd")
const Plates = preload("res://plates.gd")
const INK := Color("101d29")
const GOLD := Color("ffce70")
const JADE := Color("6ce5c2")
const RED := Color("ff7761")
const IVORY := Color("fff3da")
const PHASE := {"aim":"追踪", "lock":"已锁定 · 闪避", "dash":"冲锋", "stun":"破绽 ×2", "return":"回身"}
var sound
var online := false
var result
var summary := preload("res://lab/run_summary.gd").new()
var font := SystemFont.new()
var state := {}
const Comfort = preload("res://ui/comfort.gd")
var practice := false
var menu := true
var mouse_controls
var paused := false
var connected := false
var hint := "引向木栅，锁线变红后闪开。"
var shot_at := -20
var loss := 0
var loss_tick := -100
var hit_at := -20
var damage := 0
var headings := {}
var motions := {}
var strides := {}
var previous_positions := {}
var progress := 1.0
var shots := {}
var impacts := []
var vaults := {}
var notice := ""
var notice_until := -1
const TECH_NOTES := {
	"ember":"炉心碎裂，挡下致命伤。本场无法再次触发。",
	"tech_busy":"等硬直、交互或冷却结束，再按 F。",
	"need_chill":"需要两层火和已锁定的攻击，每次锁定只能延迟一次。",
	"no_path":"侧跃受阻。换方向，或松开方向键自动横移。",
	"vault":"侧跃保留蓄力。带蓄力跳出锁定区可直接满弓。",
	"perfect":"闪出攻击区！已满弓，松开空格射击。",
	"cover":"列盾中 · 圈内可挡蛛丝与震波，牛角碰盾会失衡。",
	"protect":"列盾挡下攻击！",
	"chill":"霜缚 · 落招推迟 0.8 秒，锁定方向保留。"
}

func _ready() -> void:
	Comfort.restore()
	if sound == null:
		sound = preload("res://soundscape.gd").new()
		add_child(sound)
		sound.select("grassland")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	font.font_names = PackedStringArray(["Noto Sans CJK SC", "Microsoft YaHei", "PingFang SC"])

func reset_view() -> void:
	notice_until = -1
	headings.clear()
	motions.clear()
	strides.clear()
	previous_positions.clear()
	progress = 1.0
	shots.clear()
	impacts.clear()
	vaults.clear()
	summary.restart()
	menu = false
	paused = false
	state = {}
	shot_at = -20
	loss_tick = -100
	hit_at = -20
	hint = "沿蹄印引牛，红线锁定后闪开。"

func _process(delta: float) -> void:
	if visible and not paused and progress<1.0:
		progress = minf(1.0,progress+delta*(12.0 if practice else 20.0))
		queue_redraw()


func display_position(member: Dictionary) -> Vector2:
	var dest := point(member.At)
	var origin: Vector2 = previous_positions.get(member.ID,dest)
	return origin.lerp(dest,progress)


func receive(frame: Dictionary) -> void:
	if not state.is_empty() and frame.Tick <= state.Tick:
		return
	var p: Dictionary = frame.Players[0]
	var urgent: bool = frame.Phase in ["lock","dash","thread","front","echo","crush"]
	sound.battle(0 if frame.Done or frame.get("Waiting",0)>0 else (2 if urgent else 1))
	if frame.Phase!=state.get("Phase","") and urgent:
		sound.cue("echo" if frame.Phase in ["lock","echo"] else "silk",frame.Beast.X)
	if frame.Done and frame.Bull==0 and not state.get("Done",false):
		sound.cue("loot")
	var visible_time := float(state.get("Tick",frame.Tick))+progress
	var animating := false
	var origins := {}
	var current := {}
	for member in frame.Players:
		var id: int = member.ID
		var stride: Gait = strides.get(id)
		if not stride:
			stride = Gait.new()
		current[id] = stride
		var dir := point(frame.Beast)-point(member.At)
		var moving := false
		var relocated := false
		for prev in state.get("Players",[]):
			if prev.ID==id and id==p.ID and prev.HP>member.HP:
				loss = prev.HP-member.HP
				loss_tick = frame.Tick
				sound.cue("hurt_"+Art.identity(member.get("Appearance",member.Kit.Job)))
			if prev.ID==id and prev.At!=member.At:
				dir = point(member.At)-point(prev.At)
				if dir.length()<=32: # Vaults and relocations retain the authoritative landing.
					origins[id] = display_position(prev)
					moving = true
					motions[id] = frame.Tick
				else:
					relocated = true
		if frame.Tick-motions.get(id,-100)>=3 or moving or relocated:
			headings[id] = Journey.direction(Vector2(dir.x,-dir.y))
		if moving:
			var height := 106.0 if id==p.ID else 95.0
			var distance := point(member.At).distance_to(origins[id])*Gait.HEIGHT/(height*0.9)
			stride.step(frame.Tick,1.0,distance,dir.length()>9.0,Vector2i(Vector2(dir.x,-dir.y)*256),visible_time,
				Art.identity(member.get("Appearance",member.Kit.Job))!="warrior_m")
			if id==p.ID and floori(stride.from_phase*2)!=floori((stride.from_phase+stride.cycles)*2):
				sound.cue("step")
		elif not strides.has(id) or relocated:
			stride.snap(headings[id])
		elif frame.Tick-motions.get(id,-100)>Gait.REST+1:
			stride.snap(headings[id])
		if frame.Tick-motions.get(id,-100)<=Gait.REST+1:
			animating = true
	strides = current
	impacts = impacts.filter(func(hit): return frame.Tick-hit.tick<10)
	for ev in frame.Events:
		if ev.Kind in ["vault","perfect"]:
			for actor in state.get("Players",[]):
				if actor.ID==ev.ID:
					vaults[ev.ID] = {"from":point(actor.At),"tick":frame.Tick}
		if TECH_NOTES.has(ev.Kind) and (ev.ID==p.ID or ev.Kind=="chill" or (ev.Kind=="protect" and ev.Value==p.ID)):
			notice = TECH_NOTES[ev.Kind]
			notice_until = frame.Tick+24
			if ev.Kind in ["vault","perfect","cover","protect","chill"]:
				sound.cue("silk" if ev.Kind=="vault" else "echo",p.At.X)
		if ev.Kind=="shot":
			shots[ev.ID] = frame.Tick
			for member in frame.Players:
				if member.ID==ev.ID:
					sound.cue(["","hit","echo","silk"][member.Kit.Job],member.At.X)
		if ev.Kind in ["gate","cart","wall","seal","clear","parry","hit","interrupt"]:
			var pos := point(frame.Beast)
			var items: Array = frame.Players if ev.Kind in ["parry","hit","interrupt"] else frame.Objects
			for item in items:
				if item.ID==ev.ID:
					pos = point(item.At)
			sound.cue("echo" if ev.Kind in ["interrupt","seal","parry"] else "hit",pos.x)
			impacts.append({"pos":pos,"tick":frame.Tick})
	previous_positions = origins
	# Keep sampling the planted foot and settling cloth after the last step.
	progress = 0.0 if animating and not frame.Done else 1.0
	state = frame
	var t := int(frame.Tick)
	if frame.get("Waiting",0)>0:
		queue_redraw()
		return
	if frame.get("Well",{}):
		if frame.Well.Stage=="sluice":
			preload("res://view/sluice.gd").receive(self,frame,p)
		else:
			Well.receive(self,frame,p)
		queue_redraw()
		return
	var a := point(frame.Origin)
	var ray := point(frame.End) - a
	var y: float = a.y + ray.y * (p.At.X-a.x) / ray.x if absf(ray.x)>0.01 else float(frame.End.Y)
	summary.sample(t,int(p.At.Y),clampi(int(y),140,530),int(p.Recovery),frame.Phase)
	if frame.Events:
		for ev in frame.Events:
			if ev.Kind not in ["cart","gate","clear","wall","lock","parry","interrupt","lure"] and ev.ID != p.ID:
				continue
			if ev.Kind in ["parry","interrupt","lure"] and ev.ID != p.ID:
				hint = "队友改变了冲锋方向或打断了冲锋。"
				continue
			summary.record_event(t,ev.Kind,int(p.At.Y))
			match ev.Kind:
				"shot":
					shot_at = t
					damage = int(ev.Value)
				"hit":
					hit_at = t
					hint = "被撞！红线锁定后横向闪避。"
				"cart": hint = "车轮受损。下次把牛引向外侧。"
				"gate": hint = "木栅撞开！趁失衡打出双倍伤害。"
				"guard_miss": hint = "格挡落空。下次等牛角靠近再按 Shift。"
				"guard": hint = "格挡中 · 挡住牛角才能反击。"
				"parry": hint = "格挡成功！下一次裂斩强化。"
				"interrupt": hint = "雷爆断冲，粮车安全。"
				"lure": hint = "已重新引牛，立刻闪避！"
				"busy": hint = "动作尚未结束或技能仍在冷却。"
				"need_draw": hint = "红线锁定时，蓄力 %d 拍才能改变方向。" % Bar.draw_cost(p)
				"need_fire": hint = "先用火球叠火，再于锁定时近身雷爆。"
				"range": hint = "靠近岩角牛再出手。"
				"blocked": hint = "被掩体挡住了。换个角度出手。"
				"wall": hint = "石柱挡住了冲锋。"
				"clear": hint = "已拆除木栅。"
				"lock":
					hint = Bar.TIP[int(p.Kit.Job)]
					sound.cue("step")
	if frame.Players.size()>1 and frame.Phase=="aim":
		hint = "牛正盯着你！往栅前引，或停手准备格挡。" if p.ID==frame.Target else "队友正被盯上。失衡时集中火力，重击破甲。"
	elif frame.Phase == "aim" and frame.Left == 40:
		hint = "黄线跟着你，选好下一次撞击点。"
	if frame.Done:
		summary.finish_run(t,int(p.HP),int(frame.Cart),int(frame.Breaks),int(p.Shots),p.Quick,p.Kit.Name)
	queue_redraw()

func point(v: Dictionary) -> Vector2:
	return Vector2(v.X,v.Y)

func label(x: float, y: float, text: String, size := 20, color := IVORY) -> void:
	draw_string(font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func panel(rect: Rect2) -> void:
	draw_rect(rect,Color(INK,0.96))
	draw_rect(rect,GOLD,false,2)

func draw_object(o: Dictionary) -> void:
	var pos := point(o.At)
	var cart: bool = o.Kind=="cart"
	var cell := Journey.WAGON if cart else Journey.BARRICADE
	if o.Kind=="wall":
		Journey.prop(self,Journey.COLUMN,pos+Vector2(0,27),74,state.Tick)
		return
	if o.HP<=0:
		cell = Journey.SPLINTERS
	Journey.prop(self,cell,pos+Vector2(0,47),111 if cart else 98,state.Tick)
	var title := ("粮车 %d/2"%o.HP if cart else "木栅") if o.HP>0 else ("车毁" if cart else "已通行")
	draw_rect(Rect2(pos+Vector2(58,-16),Vector2(98,32)),Color("111e26db"))
	label(pos.x+67,pos.y+6,title,18,JADE if cart else GOLD)

func _draw() -> void:
	if state.get("Waiting",0)>0:
		preload("res://ui/formation.gd").draw_wait(self,state)
	elif state.get("Well",{}):
		if state.Well.Stage=="sluice":
			preload("res://view/sluice.gd").paint(self)
		else:
			Well.paint(self)
	else:
		draw_field()
	Comfort.toast(self,font)
	if mouse_controls:
		mouse_controls.draw(self)

func draw_threat(bull: Vector2, ray: Vector2) -> void:
	if state.Phase in ["lock","dash"]:
		draw_line(bull,ray,Color("a8211e91"),82)
		var normal := (ray-bull).normalized().orthogonal()*41
		for side in [-1,1]:
			draw_line(bull+normal*side,ray+normal*side,Color("ffe1aa"),2,true)
		draw_line(bull,ray,RED,4)
		Comfort.stripe(self,bull,ray,41)
	elif state.Phase == "aim":
		draw_dashed_line(bull,ray,INK,6,16)
		draw_dashed_line(bull,ray,GOLD,3,16)

func draw_field() -> void:
	Journey.arena(self,false,state.get("Tick",0))
	label(48,50,"狮门外   /   岩角牛"+("    练习 60%" if practice else ""),30,GOLD)
	label(48,82,"阿尔戈斯   ·   引牛破栅，保住粮车",17)
	if menu or state.is_empty():
		panel(Rect2(133,129,1014,407))
		label(182,181,"选一件武器，守住狮门。",31,GOLD)
		label(182,227,"引牛撞栅可破防。黄线追踪，红线锁定。粮车只能挨两次撞击。",21)
		label(182,288,"弓手     1 重弓 · 高伤     2 快弓 · 灵活       半蓄诱导，重定冲锋",22,JADE)
		label(182,349,"战士     3 巨剑 · 重击     4 盾剑 · 稳守       近身格挡，失衡反击",22,IVORY)
		label(182,410,"法师     5 焰杖 · 爆发     6 雷杖 · 速断       火球叠层，雷爆断冲",22,GOLD)
		label(182,486,"按 1–6 选择武器并开始" if connected else hint,20)
		label(638,486,"F2  缓速练习 · 60%" if practice else "F2  标准速度 · 100%",20,JADE)
		label(54,708,"F8 强化预警     F9 减少动态     F10 声音      练习不影响冒险存档。",17)
		label(54,620,"WASD 移动     空格 主攻     Shift 职业技     E 靠近木栅长按拆除",21)
		label(54,670,"弓手按住蓄力、松开射击。战士与法师按住连续攻击。硬直期间无法移动。",18,GOLD)
		return
	var p: Dictionary = state.Players[0]
	var bull := point(state.Beast)
	var ray := point(state.End)
	var t := int(state.Tick)
	var rate := 12.0 if practice else 20.0
	label(522,36,"岩角牛    %d / 240" % state.Bull,22)
	draw_rect(Rect2(522,49,322,10),Color("394451"))
	draw_rect(Rect2(522,49,322*state.Bull/240.0,10),RED)
	if state.Players.size()>1:
		label(522,83,"失衡 · 全队集火" if state.Phase=="stun" else "合围 · 格挡或撞栅可破甲",16,JADE if state.Phase=="stun" else GOLD)
	label(948,48,"生命 %d/3    破栅 %d/2" % [p.HP,state.Breaks],23,JADE)
	label(948,79,"粮车 %d/2     %.1f 秒" % [state.Cart,t/rate],18)
	draw_rect(Rect2(85,145,1110,380),Color(IVORY,0.4),false,1)
	draw_threat(bull,ray)
	for o in state.Objects:
		draw_object(o)
	draw_beast("bull",bull,ray,148)
	draw_arc(bull,25,0,TAU,36,RED,2)
	draw_party(bull)
	label(45,607,"%s   %.2f s" % [PHASE[state.Phase],state.Left/rate],24,RED if state.Phase=="lock" else GOLD)
	label(310,607,hint,20)
	label(937,605,str(p.Kit.Name)+"   /   "+Bar.show_recovery(p,rate),20,JADE)
	draw_rect(Rect2(937,621,270,8),Color("394451"))
	draw_rect(Rect2(937,621,270*Bar.progress(p),8),JADE)
	label(46,650,Bar.PRIMARY[int(p.Kit.Job)]+"    "+Bar.show_cooldowns(p,state.Phase,rate),19,JADE)
	label(593,650,Bar.cost(p,rate),18,IVORY)
	if online:
		label(46,695,"WASD 移动   E 拆栅   Esc 撤退   F8 预警   F9 动态   F10 声音",18)
	else:
		label(46,695,"WASD  移动      E  拆栅      R  换装备      Esc  暂停      F10  声音",18)
	draw_tech(p)
	if online and state.Done and state.Bull==0 and result!=null:
		panel(Rect2(160,145,960,410))
		label(202,202,"岩角牛已倒下    ·    粮车 %d/2    木栅 %d/2" % [state.Cart,state.Breaks],27,GOLD)
		label(202,249,"末段轨迹    绿点 你     红带 冲锋     灰条 硬直",17)
		summary.draw_trace(self,Vector2(202,265),true)
		label(202,375,result.show_choices(),20,IVORY)
		label(202,424,result.show_route(),20,JADE)
		label(202,454,result.receipt,17,JADE)
		label(202,484,"Enter  前往营地    ·    行装也可在营地选择，下次守车生效" if result.status!=1 else "Enter  重试保存",18,GOLD)
		return
	if paused or state.Done:
		panel(Rect2(180,165,920,358))
		var title := "倒在狮门外" if p.HP<=0 else "岩角牛已倒下"
		if online and state.Bull == 0 and p.HP <= 0:
			title = "队友击倒岩角牛"
		if p.HP>0 and state.Breaks==2 and state.Cart==2:
			title = "狮门畅通 · 粮车无伤"
		label(223,224,"暂停" if paused else title,31,GOLD)
		label(223,269,"破栅 %d/2     粮车 %d/2     闪避 %d     攻击 %d" % [state.Breaks,state.Cart,p.Dodges,p.Shots])
		label(223,312,"最后两秒     绿点 你     红线 冲锋     灰条 硬直",17)
		summary.draw_trace(self,Vector2(223,329),true)
		label(223,436,summary.compare_previous(),18)
		if online:
			label(223,484,"Enter  前往阿尔戈斯营地" if state.Bull == 0 else "Enter  返回狮门重整",21,JADE)
		else:
			label(223,484,"Esc 继续" if paused else "1–6 换装备再战       R 返回选择",21,JADE)

func draw_tech(p: Dictionary) -> void:
	if not p.has("TechCD"):
		return
	var desc: String = Bar.TECH[p.Kit.Job]
	if practice:
		desc = desc.replace("0.6 秒","1 秒").replace("0.8 秒","1.33 秒")
	if state.Tick<notice_until:
		desc = notice
	var available := Bar.tech_status(p,state)
	label(663,695,desc,17,GOLD if state.Tick<notice_until else IVORY)
	label(1120,695,"F  "+available,17,JADE if available=="就绪" else GOLD)

func draw_beast(family: String, at: Vector2, aim: Vector2, extent: float) -> void:
	var dir := aim-at
	if dir.length()<1:
		dir = point(state.Players[0].At)-at
	var pose := 0
	match state.Phase:
		"lock","crush","front","echo","thread":
			pose = 4 if state.Left>3 else 5
		"dash","drag","return":
			if state.Phase=="return":
				dir = point(state.Origin)-at
			pose = Fauna.CYCLE[int(state.Tick/2)%4]
		"stun":
			pose = 2
	Fauna.sprite(self,family,at+Vector2(0,extent*0.32),extent,dir,pose)


func draw_party(bull: Vector2) -> void:
	var p: Dictionary = state.Players[0]
	var at := point(p.At)
	var t := int(state.Tick)
	if p.get("Insert",0)>0:
		var title: String = preload("res://ui/workshop.gd").NAMES[p.Insert]
		title += "  精炼" if p.Tempered else ""
		if p.Insert==3 and not p.Ember:
			title += "  已消耗"
		draw_rect(Rect2(45,105,170,29),Color("101b28dc"))
		label(56,125,title,16,GOLD)
	if state.get("ChillUntil",0)>t:
		draw_arc(bull,73,0,TAU,56,Color("8edffe"),4)
		Journey.glow(self,bull,119,Color("74d6ff69"))
	for other in state.Players:
		if other.get("Cover",0)>0 and other.HP>0:
			var center := point(other.At)
			draw_circle(center,145,Color("7cffcd20"))
			draw_arc(center,145,0,TAU,72,JADE,2)
			draw_arc(center,51,-PI/2,-PI/2+TAU*other.Cover/12.0,44,JADE,5)
		var id: int = other.ID
		var local: bool = id==p.ID
		var peer := display_position(other)
		if not Comfort.reduced and vaults.has(id) and t-vaults[id].tick<6:
			var start: Vector2 = vaults[id].from
			var tint := Color(JADE,0.75-(t-vaults[id].tick)*0.12)
			for dy in [-14,0,14]:
				var offset := Vector2(0,dy-12)
				draw_line(start+offset,peer+offset,tint,3,true)
			Journey.glow(self,peer,65,tint)
		var age: int = t-shots.get(id,-100)
		var action := "idle"
		if age<6 or other.Charge>0 or other.Guard>0:
			action = "cast"
		if local and t-hit_at<5:
			action = "hit"
		if other.HP<=0:
			action = "down"
		var facing: Vector2i = headings.get(id,Vector2i.LEFT)
		var identity := Art.identity(other.get("Appearance",other.Kit.Job))
		var height := 106.0 if local else 95.0
		var foot := peer+Vector2(0,25)
		var attack := clampf((age+progress)/6.0,0,1) if age<6 else 0.0
		if action=="cast" and age<6:
			facing = Journey.direction(Vector2(bull.x-peer.x,peer.y-bull.y))
		if strides.has(id):
			Journey.adventurer(self,identity,foot,height,strides[id],t+progress,action,facing,attack,bull-foot if age<6 else Vector2.ZERO,true)
		if local and t-loss_tick<14:
			label(peer.x+8,peer.y-88-(t-loss_tick)*2,"−%d"%loss,25,Color("ff424d"))
		if local and other.HP>0:
			Journey.gear(self,foot,height,other.get("Relic",0),t)
		if not local:
			draw_arc(peer,19,0,TAU,28,GOLD if other.Guard else IVORY,2)
			draw_rect(Rect2(peer.x-39,peer.y-92,78,23),Color("101b28d9"))
			label(peer.x-33,peer.y-74,"%s · %d" % [other.Kit.Name,other.HP],16)
		if not Comfort.reduced and other.Kit.Job!=1:
			Journey.trail(self,other.Kit.Job,peer-Vector2(0,24),bull,age)
	for hit in impacts:
		Journey.impact(self,hit.pos,Vector2.UP,t-hit.tick,GOLD,true)
	if p.Guard>0:
		draw_arc(at,38,0,TAU,36,GOLD,6)
	if p.Kit.Job == 2:
		for i in 3:
			draw_circle(at+Vector2(-14+i*14,-87),5,RED if i<p.Power else INK)
	elif p.Kit.Job == 3 and p.Charge>0:
		draw_arc(at,26,-PI/2,-PI/2+TAU*p.Charge/24.0,36,GOLD if p.Charge>=Bar.draw_cost(p) else IVORY,4)
	elif p.Kit.Job == 1 and p.Power>0:
		draw_arc(at,25,0,TAU,36,GOLD,3)
	if p.Work>0:
		draw_arc(at,32,-PI/2,-PI/2+TAU*(float(p.Work)/Bar.rescue_ticks(p) if state.get("Well",{}) else Bar.progress(p)),40,GOLD,4)
	draw_arc(at,16,0,TAU,28,JADE,3)
	if t-shot_at < 6:
		label(bull.x-20,bull.y-43,"−%d" % damage if damage else "护茧",25,GOLD)
	if state.Players.size()>1 and state.Phase in ["aim","lock","weave","thread","front"]:
		for member in state.Players:
			if member.ID==state.Target:
				var mark := point(member.At)+Vector2(0,37)
				draw_colored_polygon(PackedVector2Array([mark+Vector2(-9,9),mark,mark+Vector2(9,9)]),RED)
				draw_arc(point(member.At),32,0,TAU,32,Color(RED,0.7),2)
