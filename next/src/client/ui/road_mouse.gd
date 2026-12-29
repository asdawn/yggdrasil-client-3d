extends RefCounted
## Send the same directional/held/edge inputs as the keyboard. Only server
## snapshots advance steering, so a slow frame never predicts a boss hit.
const Bar = preload("res://ui/road_bar.gd")
const TECH := ["","列盾","霜缚","侧跃"]
const BUTTONS := [Rect2(505,668,176,42),Rect2(692,668,177,42),Rect2(880,668,180,42),Rect2(1071,668,158,42)]
var mode := ""
var goal := Vector2.ZERO
var pressed := false
var bow_held := false
var bow_start := 0
var last_at := Vector2.ZERO
var stuck := 0
var confirm := false

func reset() -> void:
	mode = ""
	pressed = false
	bow_held = false
	confirm = false
	stuck = 0

func stop(s) -> void:
	reset()
	s.road.keys.clear()
	if s.road.mask!=0:
		s.road.mask = 0
		s.road.send_intent(s,0)

func direction(delta: Vector2) -> int:
	var dx := absf(delta.x)
	var dy := absf(delta.y)
	var bits := 0
	if dx>8 and dx>=dy*0.4:
		bits |= 1 if delta.x>0 else 2
	if dy>8 and dy>=dx*0.4:
		bits |= 4 if delta.y>0 else 8
	return bits

func steer(s,frame: Dictionary) -> void:
	if mode=="":
		return
	if frame.Done or frame.Waiting or frame.Players[0].HP<=0:
		stop(s)
		return
	var p: Dictionary = frame.Players[0]
	var at := Vector2(p.At.X,p.At.Y)
	var bits := 0
	if mode=="attack":
		goal = Vector2(frame.Beast.X,frame.Beast.Y)
		var reach: int = [0,1280,1280,185,165,875,775][p.Kit.ID]
		if at.distance_to(goal)<=reach:
			bits = 16
			if p.Kit.Job==3 and not bow_held and p.Charge>=24:
				bits = 0
		else:
			bits = direction(goal-at)
	elif mode=="interact":
		bits = 32
	elif mode=="walk":
		bits = direction(goal-at)
		if not bits and not pressed:
			mode = ""
	if bits&15 and at==last_at and p.Recovery==0:
		stuck += 1
		if stuck>10 and not pressed:
			mode = ""
			bits = 0
	else:
		stuck = 0
	last_at = at
	if s.road.mask!=bits:
		s.road.mask = bits
		s.road.send_intent(s,bits)

func input(s,event: InputEvent) -> void:
	var f: Dictionary = s.road_view.state
	if f.is_empty() or s.road.quiet:
		return
	if event is InputEventMouseMotion:
		if mode=="walk" and pressed:
			goal = event.position.clamp(Vector2(85,145),Vector2(1195,525))
		return
	if not event is InputEventMouseButton:
		return
	var pos: Vector2 = event.position
	if event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		pressed = false
		if mode=="interact" or (bow_held and Time.get_ticks_msec()-bow_start>=220):
			stop(s)
		bow_held = false
		return
	if not event.pressed or event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		return
	var btn := -1
	for i in BUTTONS.size():
		if BUTTONS[i].has_point(pos):
			btn = i
	if f.Done:
		if btn==3:
			s.road.send_intent(s,128)
		elif not s.road.in_well and f.Bull==0 and btn in [0,1,2]:
			s.road_result.choose(s,[KEY_F1,KEY_F2,KEY_T][btn])
		return
	if btn==3:
		if confirm:
			s.road.send_intent(s,128)
		else:
			stop(s)
			confirm = true
		return
	confirm = false
	if f.get("Waiting",0) or f.Players[0].HP<=0:
		return
	var p: Dictionary = f.Players[0]
	if btn==1 and s.road.tech_enabled:
		var bits: int = s.road.mask & 31
		if p.Kit.Job==3 and not bits&15:
			bits |= 8
		s.road.send_intent(s,bits,true)
		return
	if btn==0 or event.button_index==MOUSE_BUTTON_RIGHT:
		s.road.send_intent(s,(s.road.mask & 31)|64)
		return
	s.road.keys.clear()
	stuck = 0
	pressed = true
	if btn==2:
		mode = "interact"
	elif Rect2(0,85,1280,486).has_point(pos):
		var boss := Vector2(f.Beast.X,f.Beast.Y)
		if pos.distance_to(boss-Vector2(0,17))<67:
			mode = "attack"
			bow_held = p.Kit.Job==3
			bow_start = Time.get_ticks_msec()
		else:
			mode = "walk"
			goal = pos.clamp(Vector2(85,145),Vector2(1195,525))
	else:
		return
	steer(s,f)

func draw(c) -> void:
	var f: Dictionary = c.state
	if f.is_empty() or f.Players.is_empty():
		return
	var p: Dictionary = f.Players[0]
	var labels := ["右键  "+Bar.COUNTER[p.Kit.Job],TECH[p.Kit.Job]+"  "+Bar.tech_status(p,f) if p.has("TechCD") else "", "按住救援" if f.Well else "按住拆栅","确认撤退" if confirm else "撤退"]
	var tip := "点地走位  ·  左击敌人持续攻击  ·  右键职业技"
	if p.Kit.Job==3:
		tip = "点怪自动射击  ·  长按蓄力，松开射击"
	if mode=="walk":
		c.draw_arc(goal,12,0,TAU,24,c.JADE,2)
	if f.get("Waiting",0):
		tip = "等待队员进入"
		labels = ["","","",labels[3]]
	elif f.Done:
		tip = "战斗结束"
		labels = ["","","","返回" if f.Bull else "继续旅程"]
		if c.result and not f.Well and not f.Bull and c.result.flags&3:
			if c.result.tool==0:
				labels[0] = "选破栅钩"
				labels[1] = "选轻履"
			else:
				labels[2] = "卸下行装" if c.result.active else "装备行装"
	c.draw_rect(Rect2(0,660,1280,60),Color("101d29"))
	c.label(42,695,tip,17,c.IVORY)
	for i in BUTTONS.size():
		if labels[i]=="":
			continue
		var rect: Rect2 = BUTTONS[i]
		var tint: Color = c.GOLD if i==3 else c.JADE
		c.draw_rect(rect,Color("263c4a"))
		c.draw_rect(rect,tint,false,1)
		c.draw_string(c.font,rect.position+Vector2(0,28),labels[i],HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,16,tint)
