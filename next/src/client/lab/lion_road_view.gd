extends Node2D
const Art = preload("res://field_art.gd")
const Run = preload("res://lab/lion_road.gd")
const Plates = preload("res://plates.gd")
const INK := Color("101d29")
const GOLD := Color("ffce70")
const JADE := Color("6ce5c2")
const RED := Color("ff7761")
const IVORY := Color("fff3da")
const LABEL := {"aim":"追踪", "lock":"锁定 · 换道", "dash":"冲锋", "stun":"破绽 ×2", "return":"回身"}
var run := Run.new()
var summary := preload("res://lab/run_summary.gd").new()
var acc := 0.0
var paused := false
var font := SystemFont.new()
var bull_art: Texture2D
var farm: Texture2D
var sound := preload("res://soundscape.gd").new()
var moved_at := -10
var hurt_at := -10

func _ready() -> void:
	add_child(sound)
	sound.select("grassland")
	font.font_names = PackedStringArray(["Noto Sans CJK SC", "Microsoft YaHei", "PingFang SC"])
	farm = Plates.get_tex("art/scene/farm.png")
	var path := "art/actor/bull.png"
	if FileAccess.file_exists(ProjectSettings.globalize_path("res://../../" + path)):
		bull_art = Plates.get_tex(path)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and run != null and run.running and not run.finished():
		paused = true
		queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	queue_redraw()
	if event.keycode == KEY_F10:
		sound.toggle()
	elif event.keycode == KEY_R or (run.finished() and event.keycode in [KEY_1, KEY_2]):
		summary.restart()
		moved_at = -10
		hurt_at = -10
		run = Run.new()
		run.running = event.keycode != KEY_R
		run.quick = event.keycode == KEY_2
		paused = false
		acc = 0
	elif event.keycode == KEY_ESCAPE:
		if run.running and not run.finished():
			paused = not paused
	elif not paused and not run.running:
		if event.keycode in [KEY_1, KEY_2]:
			run.quick = event.keycode == KEY_2
			run.running = true
	elif not paused:
		var old_lane := run.lane
		match event.keycode:
			KEY_W, KEY_UP: run.step_lane(-1)
			KEY_S, KEY_DOWN: run.step_lane(1)
		if old_lane != run.lane:
			moved_at = run.ticks
			sound.cue("step")

func _process(delta: float) -> void:
	if paused or not run.running or run.finished():
		return
	acc += minf(delta, 0.15)
	while acc >= 0.05 and not run.finished():
		var old_phase := run.phase
		var old_cart := run.cart
		var old_hp := run.hp
		var old_bull := run.bull
		run.advance(Input.is_key_pressed(KEY_SPACE))
		summary.sample(run.ticks, run.lane, run.target, run.recovery, run.phase)
		if run.phase != old_phase:
			if run.phase == "lock":
				sound.cue("step")
			if run.phase == "stun":
				summary.record_event(run.ticks, "gate", run.target)
				sound.cue("hit")
		if run.cart < old_cart:
			summary.record_event(run.ticks, "cart", run.target)
		if run.finished():
			summary.finish_run(run.ticks,run.hp,run.cart,run.breaks,run.shots,run.quick)
		if old_hp > run.hp:
			hurt_at = run.ticks
		if old_hp > run.hp or old_bull > run.bull:
			sound.cue("hit")
		acc -= 0.05
	queue_redraw()

func label(x: float, y: float, msg: String, size := 20, color := IVORY) -> void:
	draw_string(font, Vector2(x, y), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func bar(x: float, y: float, width: float, ratio: float, color: Color) -> void:
	draw_rect(Rect2(x,y,width,9), Color("304354"))
	draw_rect(Rect2(x,y,width * ratio,9), color)

func obstacle(row: int, y: float) -> void:
	var intact: bool = run.cart > 0 if row == 1 else run.gates[row]
	var tint := JADE if row == 1 else GOLD
	if not intact:
		label(1050,y + 7,"车毁" if row == 1 else "已通行",20,IVORY)
		return
	for dx in range(0, 120, 24):
		draw_rect(Rect2(1040+dx,y-27,19,54), Color("a36b42"))
	draw_line(Vector2(1034,y-12),Vector2(1160,y-12),tint,5)
	draw_line(Vector2(1034,y+12),Vector2(1160,y+12),tint,5)
	if row == 1:
		for x in [1060,1135]:
			draw_circle(Vector2(x,y+28),13,INK)
			draw_arc(Vector2(x,y+28),13,0,TAU,20,tint,3)
	label(1040,y-37,("粮车   %d/2" % run.cart) if row == 1 else "引牛撞栅",18,tint)

func _draw() -> void:
	draw_rect(Rect2(-640,-360,2560,1440),INK)
	if farm:
		draw_texture_rect(farm,Rect2(0,100,1280,465),false,Color(0.75,0.8,0.9,0.48))
	label(46,45,"狮门外   /   岩角牛",29,GOLD)
	label(46,80,"引牛破栅    ·    保住粮车    ·    击败岩角牛",18)
	label(550,44,"岩角牛    %d / %d" % [run.bull,Run.MAX_BOSS],21)
	bar(550,62,360,float(run.bull)/Run.MAX_BOSS,RED)
	label(985,49,"生命  %d / 3" % run.hp,23,JADE)
	label(985,80,"破栅  %d / 2     %.1f 秒" % [run.breaks,run.ticks/20.0],16)
	var danger := run.phase in ["lock","dash"]
	var tint := RED if danger else GOLD
	if run.phase in ["stun","return"]:
		tint = JADE
	var ty: float = 185 + run.target*150
	var py: float = 185 + run.lane*150
	for i in 3:
		var y := 185.0 + i*150
		draw_rect(Rect2(36,y-68,1208,136),Color(INK,0.63))
		if i == run.target:
			draw_rect(Rect2(36,y-68,1208,136),Color(tint,0.19))
			draw_rect(Rect2(36,y-68,1208,136),tint, false,3)
			if danger:
				draw_line(Vector2(250,y),Vector2(1020,y),tint,6)
			else:
				draw_dashed_line(Vector2(250,y),Vector2(1020,y),tint,3,14)
		if run.gates[i]:
			for j in 5:
				for side in [-1,1]:
					draw_circle(Vector2(781+j*45,y+side*7),5,Color(GOLD,0.55))
		obstacle(i,y)
	var bx := 155.0
	if run.phase == "dash":
		bx += 805.0*(Run.DASH-run.left)/Run.DASH
	elif run.phase in ["stun","return"]:
		bx = 960.0
	if bull_art:
		draw_set_transform(Vector2(bx,ty),0,Vector2(-1,1) if run.phase != "return" else Vector2.ONE)
		draw_texture_rect(bull_art,Rect2(-56,-63,112,110),false)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_circle(Vector2(bx,ty),35,Color("b47b54"))
		for side in [-1,1]:
			draw_line(Vector2(bx+15,ty+22*side),Vector2(bx+55,ty+35*side),IVORY,8)
	label(277,ty-27,"%s    %.2f s" % [LABEL[run.phase],run.left/20.0],21,tint)
	var pose := "cast" if run.charge or run.flash else "idle"
	if run.hp <= 0:
		pose = "down"
	elif run.ticks - hurt_at < 5:
		pose = "hit"
	elif pose == "idle" and run.ticks - moved_at < 5:
		pose = "walk"
	var archer := Art.pose("archer_f",pose,Vector2i.ZERO,run.lane == 1)
	draw_circle(Vector2(660,py+43),24,Color(JADE,0.45))
	if archer:
		draw_set_transform(Vector2(660,py),0,Vector2(-1,1) if bx < 660 else Vector2.ONE)
		draw_texture_rect(archer,Rect2(-44,-62,88,117),false)
		draw_set_transform(Vector2.ZERO)
	if run.flash:
		draw_line(Vector2(660,185+run.shot_lane*150),Vector2(bx,185+run.shot_target*150),IVORY,4)
		label(bx-18,ty-39,"−%d" % run.last_damage,25,GOLD)
	if run.running:
		label(46,605,run.note,22,GOLD)
		label(46,653,"W / S  换道      空格  按住蓄力、松开发射      R  重试      Esc  暂停",19)
		label(46,692,"换道取消蓄力。红线锁定后不再跟随。射后硬直期间无法换道。",16,IVORY)
		var state := "硬直 %.2f s" % (run.recovery/20.0) if run.recovery else ("满弓" if run.charge == Run.FULL else "蓄力")
		label(915,612,("快弓" if run.quick else "重弓")+"   /   "+state,22,JADE)
		bar(915,640,295,float(run.charge)/Run.FULL,JADE)
	else:
		label(46,605,"黄虚线跟随你，红实线锁定后换道。撞栅时，岩角牛受到双倍伤害。",21)
		label(46,650,"按 1   重弓   38 伤害 / 0.45 秒硬直       按 2   快弓   28 伤害 / 0.15 秒硬直",23,GOLD)
		label(46,692,"选弓即开始    ·    W / S 换道    ·    按住空格蓄力，松开发射    ·    R 重选",18)
	if run.finished() or paused:
		draw_rect(Rect2(175,178,930,395),Color(INK,0.98))
		draw_rect(Rect2(175,178,930,395),GOLD,false,2)
		var title := "狮门畅通" if run.breaks == 2 and run.cart > 0 else "牛已倒下"
		if run.hp <= 0:
			title = "倒在狮门外"
		label(225,238,"暂停" if paused else title,34,GOLD)
		label(225,280,"破栅 %d/2      粮车 %d/2      闪避 %d      箭数 %d" % [run.breaks,run.cart,run.dodges,run.shots],22)
		label(225,326,"最后两秒     绿点 你     红线 冲锋     灰条 射后硬直",18)
		summary.draw_trace(self,Vector2(225,346))
		label(225,460,summary.compare_previous(),19)
		label(225,525,"Esc 继续" if paused else "1 重弓再战       2 快弓再战       R 返回选弓",21,JADE)
