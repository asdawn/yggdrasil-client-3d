extends RefCounted
## All three wagons come from one server revision. Only combat can free a captive.
const TOWNS := ["", "royalia", "sylvan", "arcana"]
const FIELDS := ["", "grassland", "greenmarch", "shadowmoor"]
const PATIENTS := ["", "女骑士", "精灵", "女法师"]
const MOVING := 1
const STOPPED := 2
const HOME := 3
const LOST := 4
const PORTAL := 5
const Grid = preload("res://view_math.gd")
const Plates = preload("res://plates.gd")

var rev := -1
var owner := 0
var started := 0
var cars := []
var city := 0
var stage := 0
var site := Vector2i.ZERO

func reset() -> void:
	rev = -1
	owner = 0
	started = 0
	cars.clear()
	city = 0
	stage = 0
	site = Vector2i.ZERO

func sync(s) -> void:
	if owner != s.live_cid:
		reset()
		owner = s.live_cid
	if owner and s.live_scene:
		_select(s.map_view)
		s._send(0x5112,s._u32(1,s.live_scene)+s._u8(2,0)+s._u32(3,maxi(0,rev)))

func _select(c) -> void:
	city = maxi(0,maxi(TOWNS.find(c.map_key),FIELDS.find(c.map_key)))
	if not city or cars.is_empty():
		stage = 0
		site = Vector2i.ZERO
		return
	stage = cars[city].phase
	site = cars[city].at

func apply(s,body: PackedByteArray) -> bool:
	if body.size()!=144 or not s.live_scene or not s.live_cid or owner!=s.live_cid:
		return false
	var fields: Dictionary = s._fields(body)
	var v := [0]
	for i in range(1,25):
		if not fields.has(i) or fields[i].size()!=4:
			return false
		v.append(fields[i].decode_u32(0))
	if v[1]!=s.live_scene or v[2]<rev or not v[3] or v[3]<started:
		return false
	var next := [{}]
	for i in [4,10,16]:
		var phase: int = v[i]
		var at := Vector2i(v[i+1],v[i+2])
		var guards: int = v[i+3]
		var seconds: int = v[21+next.size()]
		if (phase==PORTAL)!=(seconds>0) or seconds>300:
			return false
		if phase<MOVING or phase>PORTAL or guards>4 or not v[i+4] or v[i+5]>1:
			return false
		if (phase<=STOPPED or phase==PORTAL)!=(guards>0) or (phase==MOVING and guards!=4):
			return false
		if phase==LOST:
			if at!=Vector2i.ZERO:
				return false
		elif at.x<1 or at.x>=96 or at.y<1 or at.y>=64:
			return false
		next.append({"phase":phase,"at":at,"guards":guards,"first":v[i+4],"north":v[i+5]==1,"seconds":seconds})
	if rev==v[2] and (next!=cars or started!=v[3]):
		return false
	rev = v[2]
	started = v[3]
	cars = next
	_select(s.map_view)
	return true

func active(id: int) -> bool:
	return id>0 and not cars.is_empty() and cars[id].phase in [MOVING,STOPPED,PORTAL]

func is_here(c) -> bool:
	return city>0 and ((active(city) and c.map_key==FIELDS[city]) or (stage==HOME and c.map_key==TOWNS[city]))

func near(s) -> bool:
	return is_here(s.map_view) and active(city) and not s.floor_id and s._cheb(s.map_view.here,site)<=2

func approach() -> Vector2i:
	return site+Vector2i.LEFT

func status(id: int) -> String:
	var car: Dictionary = cars[id]
	match car.phase:
		HOME: return "已传送回城"
		LOST: return "囚车已被传送走"
		PORTAL: return "传送阵 %d:%02d · 剩%d名"%[int(car.seconds/60.0),car.seconds%60,car.guards]
		STOPPED: return "已拦截 · 剩 %d 名押送怪"%car.guards
	return "向北移动" if car.north else "向南移动"

func attack(s) -> void:
	if not near(s):
		return
	var first: int = cars[city].first
	var closest := 999
	var target := 0
	for mob in s.map_view.mobs:
		if mob.eid>=first and mob.eid<first+4:
			var distance: int = s._cheb(s.map_view.here,Vector2i(mob.x,mob.y))
			if mob.elite:
				distance += 10
			if distance<closest:
				closest = distance
				target = mob.eid
	if target:
		s.field_mouse.start(s,"attack",target,Vector2i.ZERO)
	else:
		s.field_mouse.notice("寻找囚车附近的押送官和狱卒")

func interact(ui) -> bool:
	if not near(ui.s):
		return false
	ui.close()
	attack(ui.s)
	return true

func _dispatch(ui,id: int) -> void:
	if not active(id):
		return
	if ui.c.map_key==FIELDS[id]:
		if not interact(ui):
			ui.travel(approach())
		return
	var legs: Array = ui.Itinerary.route(ui.c,FIELDS[id])
	if not legs.is_empty():
		ui.travel(legs[0].at)
	else:
		ui.menu("目的地")

func board(ui) -> void:
	tasks(ui)

func tasks(ui) -> void:
	ui.list.add_child(HSeparator.new())
	ui.line("公会营救    每小时一轮",ui.s.Hud.GOLD)
	if rev<0:
		ui.option("查看公会通报",sync.bind(ui.s))
		return
	ui.line("清空押送怪，击杀者各获一张藏宝图。到达边缘后还有 5 分钟。")
	for id in range(1,4):
		var title: String = PATIENTS[id]+" · "+ui.c.TITLE[FIELDS[id]]
		if not active(id):
			ui.line(title+"    "+status(id))
			continue
		var pos: Vector2i = cars[id].at
		var verb := "前往"
		if city==id and near(ui.s):
			verb = "攻击押送怪 · "
		ui.sign_option(verb+title+" (%d, %d)  "%[pos.x,pos.y]+status(id),_dispatch.bind(ui,id),"营救")

func _flat_action(s,goal: Vector2i) -> void:
	while not s.focus_stack.is_empty():
		s._pop_panel()
	if near(s):
		attack(s)
	else:
		s.field_mouse.cancel()
		s._server_move(goal)

func flat(s,sheet,y: int) -> int:
	var c = s.map_view
	if rev<0:
		s.Pages.button(sheet,"查看公会通报",y,sync.bind(s))
		return y+46
	var id := city
	if not active(id):
		for i in range(1,4):
			if active(i):
				id = i
				break
	if not active(id):
		s.Pages.button(sheet,"本轮公会营救已结束 · 每小时刷新",y,sync.bind(s),false)
		return y+46
	var title: String = "营救"+PATIENTS[id]+" · "+c.TITLE[FIELDS[id]]
	var goal := Vector2i.ZERO
	if c.map_key==FIELDS[id]:
		goal = approach()
		title += "  (%d, %d)  "%[site.x,site.y]+("攻击押送怪" if near(s) and stage!=PORTAL else status(id))
	else:
		for at in c.chart.EXITS.get(c.map_key,{}):
			if c.chart.EXITS[c.map_key][at]==c.TITLE[FIELDS[id]]:
				goal = at
				break
	s.Pages.button(sheet,title,y,_flat_action.bind(s,goal),goal!=Vector2i.ZERO)
	return y+46

func patient(cam: Vector2,actors: Array) -> void:
	var foot := Grid.design_of(Vector2(site)+Vector2(.5,0),cam)
	if Rect2(-60,0,1400,900).has_point(foot):
		var art: String = ["","guard","archer","mystic"][city]
		actors.append([Plates.get_tex("art/actor/"+art+".png"),foot,Grid.K*1.5,18+city])

func sign(c,cam: Vector2) -> void:
	var foot := Grid.design_of(Vector2(site)+Vector2(.5,0),cam)
	if not Rect2(-60,0,1400,900).has_point(foot):
		return
	if stage==PORTAL:
		for radius in [61,76]:
			c.draw_arc(foot,radius,0,TAU,64,Color("ff9567"),3,true)
		for i in 8:
			c.draw_circle(foot+Vector2.RIGHT.rotated(i*TAU/8)*68,4,Color("ffe48a"))
	if active(city):
		for x in [-40,-20,20,40]:
			c.draw_line(foot+Vector2(x,-112),foot+Vector2(x,0),Color("788089"),4)
		for y in [-112,-12]:
			c.draw_rect(Rect2(foot+Vector2(-46,y),Vector2(92,10)),Color("754327"))
		for x in [-30,30]:
			c.draw_circle(foot+Vector2(x,3),12,Color("402f25"))
			c.draw_circle(foot+Vector2(x,3),5,Color("e1a656"))
	var label := Rect2(foot-Vector2(128,150),Vector2(256,27))
	c.draw_rect(label,Color("081c21de"))
	c.draw_string(ThemeDB.fallback_font,label.position+Vector2(0,20),PATIENTS[city]+" · "+status(city),HORIZONTAL_ALIGNMENT_CENTER,256,16,Color("ffb382") if stage==PORTAL else Color("82ffd4"))

func pick_flat(s,pos: Vector2) -> bool:
	var c = s.map_view
	if not active(city) or c.chart.opened or c.journal.opened or c.bell.opened:
		return false
	var foot := Grid.design_of(Vector2(site)+Vector2(.5,0),c.camera())
	if not Rect2(foot-Vector2(45,150),Vector2(90,155)).has_point(pos):
		return false
	_flat_action(s,approach())
	return true
