extends RefCounted
## A bound map lives in the journal. Only the current clue travels over the wire.
const TOWNS := ["", "royalia", "sylvan", "arcana"]
const FIELDS := ["", "grassland", "greenmarch", "shadowmoor"]
const TITLES := ["", "麦垄下的誓印", "荆棘月痕", "星盘余烬"]
const INSCRIPTIONS := ["", "麦穗刻在路碑上，守粮人的誓言在背面。", "月光穿过荆棘，旧石上的叶脉仍在发亮。", "折断的星盘指向古道，石上留着一道焦痕。"]
const RUNES := ["", "岩脊", "风痕", "潮息"]
const SYMBOLS := ["藏宝图","石碑","宝箱"]
const TARGETS := ["委托看板","寻迹石碑","封印宝箱"]
const ACTIONS := ["领取藏宝图","拓印碑文","开启宝箱"]
const ERRORS := ["","请靠近看板或图上标明的地点","藏宝图已更新，请重新操作","请按图上顺序寻宝","本城宝藏已领取","暂未找到可达的藏点，请重试","背包空间不足，请腾出两格后再开箱","暂时无法读取藏宝图，请稍后重试"]
const BOARD := Vector2i(46,34)
const Grid = preload("res://view_math.gd")
var owner := 0
var rev := -1
var city := 0
var stage := 0
var site := Vector2i.ZERO
var done := 0

func reset() -> void:
	owner = 0
	rev = -1
	city = 0
	stage = 0
	site = Vector2i.ZERO
	done = 0

func sync(s) -> void:
	if owner != s.live_cid:
		reset()
		owner = s.live_cid
	_send(s,0)

func _send(s,action: int) -> void:
	if s.live_cid and s.live_scene and owner == s.live_cid:
		s._send(0x5113,s._u32(1,s.live_scene)+s._u8(2,action)+s._u32(3,maxi(0,rev)))

func apply(s,body: PackedByteArray) -> bool:
	if body.size()!=54 or not s.live_scene or not s.live_cid or owner!=s.live_cid:
		return false
	var fields: Dictionary = s._fields(body)
	var v := [0]
	for i in range(1,10):
		if not fields.has(i) or fields[i].size()!=4:
			return false
		v.append(fields[i].decode_u32(0))
	var town: int = v[3]
	var target := Vector2i(v[5],v[6])
	if v[1]!=s.live_scene or town>=TOWNS.size() or v[4]>2 or v[7]>7 or v[8]>3 or v[9]>=ERRORS.size():
		return false
	if v[9]==7:
		s.field_mouse.notice(ERRORS[7])
		return true
	if v[2]<rev or (done & v[7])!=done or (v[2]==rev and [town,v[4],target,v[7]]!=[city,stage,site,done]):
		return false
	if not v[4]:
		if town or target!=Vector2i.ZERO:
			return false
	elif not town or (v[7] & (1 << (town-1))) or target.x<1 or target.y<1 or target.x>63 or target.y>63:
		return false
	var changed: bool = rev!=v[2]
	var previous := city
	rev = v[2]
	city = town
	stage = v[4]
	site = target
	done = v[7]
	if v[9]:
		s.field_mouse.notice(ERRORS[v[9]])
	elif changed and v[8]:
		if stage:
			s.field_mouse.notice("藏宝图  ·  "+_location(s.map_view)+"  ·  J 查看")
		else:
			s.field_mouse.notice("寻宝完成  ·  辉石·魂 ×1   "+RUNES[previous]+" ×1")
			s.map_view.sound.cue("loot")
	return true

func is_here(c) -> bool:
	return stage>0 and c.map_key==FIELDS[city]

func near(s) -> bool:
	return is_here(s.map_view) and not s.floor_id and s._cheb(s.map_view.here,site)<=2

# The server checks that this neighboring cell is walkable before assigning a site.
func approach() -> Vector2i:
	return site+Vector2i.LEFT

func _choice(c) -> int:
	if city:
		return city
	var local := maxi(TOWNS.find(c.map_key),FIELDS.find(c.map_key))
	if local>0 and not (done & (1 << (local-1))):
		return local
	for i in range(1,4):
		if not (done & (1 << (i-1))):
			return i
	return 0

func _location(c) -> String:
	return "%s  %s (%d, %d)"%[c.TITLE[FIELDS[city]],TARGETS[stage],site.x,site.y]

func _perform(ui,action: int) -> void:
	ui.close()
	ui.s.field_mouse.cancel()
	_send(ui.s,action)

func interact(ui) -> bool:
	if not near(ui.s):
		return false
	_perform(ui,stage+1)
	return true

func board(ui) -> void:
	var local := TOWNS.find(ui.c.map_key)
	if local<1:
		return
	ui.list.add_child(HSeparator.new())
	if rev<0:
		ui.option("读取藏宝图",sync.bind(ui.s))
	elif city:
		ui.sign_option("展开藏宝图  ·  "+TITLES[city],ui.menu.bind("藏宝图"),"藏宝图")
	elif done & (1 << (local-1)):
		ui.line("寻宝已完成  ·  "+TITLES[local],ui.s.Hud.GOLD)
	else:
		ui.sign_option("领取藏宝图  ·  "+TITLES[local],_perform.bind(ui,1),"藏宝图")

func tasks(ui) -> void:
	var id := _choice(ui.c)
	if rev<0:
		ui.option("读取藏宝图",sync.bind(ui.s))
	elif id:
		ui.sign_option("藏宝图  ·  "+TITLES[id]+"    "+["可领取","寻碑","开箱"][stage],ui.menu.bind("藏宝图"),"藏宝图")
	else:
		ui.line("三城寻宝    全部完成",ui.s.Hud.GOLD)

func page(ui) -> void:
	var id := _choice(ui.c)
	if not id:
		ui.tasks()
		return
	ui.shown_tasks = ui.task_state()
	ui.begin("藏宝图","藏宝图    "+TITLES[id])
	var dest: String = FIELDS[id] if stage else TOWNS[id]
	if stage:
		var scroll := Parchment.new()
		scroll.goal = site
		if is_here(ui.c):
			scroll.player = ui.c.here
		ui.list.add_child(scroll)
		ui.line(_location(ui.c),ui.s.Hud.GOLD)
		ui.line(INSCRIPTIONS[id] if stage==1 else "碑文已拓印。循红印前往营地"+("北面" if site.y<32 else "南面")+"，开启封印。")
	else:
		ui.line(ui.c.TITLE[dest]+"  ·  委托看板 (46, 34)",ui.s.Hud.GOLD)
		ui.line("领取此卷，出城寻找石碑。拓下碑文才能看见宝箱的位置。")
	ui.line("宝藏    辉石·魂 ×1    "+RUNES[id]+" ×1",ui.s.Hud.GOLD)
	if dest!=ui.c.map_key:
		var legs: Array = ui.Itinerary.route(ui.c,dest)
		if legs.is_empty():
			ui.option("查看本地出口",ui.menu.bind("目的地"))
		else:
			ui.sign_option("前往"+legs[0].title,ui.travel.bind(legs[0].at),"目的地")
	elif not stage:
		ui.sign_option("前往寻宝看板",ui.visit.bind(6),"藏宝图")
	elif near(ui.s):
		ui.sign_option(ACTIONS[stage],_perform.bind(ui,stage+1),SYMBOLS[stage])
	else:
		ui.sign_option("前往"+TARGETS[stage],ui.travel.bind(approach()),SYMBOLS[stage])
	ui.finish()

func _flat_action(s,action: int,goal: Vector2i) -> void:
	while not s.focus_stack.is_empty():
		s._pop_panel()
	s.field_mouse.cancel()
	if action:
		_send(s,action)
	else:
		s._server_move(goal)
		s.field_mouse.notice("抵达后打开任务清单，继续寻宝")

func flat(s,sheet,y: int) -> int:
	var c = s.map_view
	var id := _choice(c)
	if rev<0:
		s.Pages.button(sheet,"读取藏宝图",y,sync.bind(s))
	elif not id:
		s.Pages.button(sheet,"三城寻宝    全部完成",y,sync.bind(s),false)
	else:
		var title: String = "藏宝图  ·  "+TITLES[id]+"    "
		var dest: String = FIELDS[id] if stage else TOWNS[id]
		var goal := Vector2i.ZERO
		var action := 0
		if dest!=c.map_key:
			title += "前往"+c.TITLE[dest]
			var exits: Dictionary = c.chart.EXITS.get(c.map_key,{})
			for at in exits:
				if exits[at]==c.TITLE[dest]:
					goal = at
					break
		elif near(s) or (not stage and s._cheb(c.here,BOARD)<=2 and not s.floor_id):
			action = stage+1
			title += ACTIONS[stage]
		else:
			goal = approach() if stage else BOARD+Vector2i(0,-2)
			var destination := site if stage else BOARD
			title += "前往"+TARGETS[stage]+" (%d, %d)"%[destination.x,destination.y]
		s.Pages.button(sheet,title,y,_flat_action.bind(s,action,goal),action!=0 or goal!=Vector2i.ZERO)
	return y+46

func pick_flat(s,pos: Vector2) -> bool:
	var c = s.map_view
	if not is_here(c) or Grid.design_of(Vector2(site)+Vector2(.5,.5),c.camera()).distance_to(pos)>20:
		return false
	_flat_action(s,stage+1 if near(s) else 0,approach())
	return true

func mark(c) -> void:
	if not is_here(c):
		return
	var point := Grid.design_of(Vector2(site)+Vector2(.5,.5),c.camera())
	c.draw_circle(point,14,Color("342519"))
	c.draw_arc(point,13,0,TAU,24,Color("edc981"),2,true)
	for d in [Vector2(6,6),Vector2(6,-6)]:
		c.draw_line(point-d,point+d,Color("ffbc56"),3,true)

class Parchment extends Control:
	var goal: Vector2i
	var player := Vector2i(-1,-1)
	const INK := Color("694324")
	const RUBY := Color("9f2c19")

	func _init() -> void:
		custom_minimum_size = Vector2(300,166)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _project(cell: Vector2i) -> Vector2:
		return Vector2(25+cell.x*8,83+(cell.y-32)*3.55)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,size),Color("b78a52"))
		draw_rect(Rect2(Vector2(3,3),size-Vector2(6,6)),Color("e1bf83"))
		draw_rect(Rect2(Vector2(7,7),size-Vector2(14,14)),INK,false,1)
		for i in range(1,12):
			var start := Vector2(13,i*12+10)
			for x in range(19,int(size.x)-12,5):
				var end := Vector2(x,10+i*12+4*sin(x*.06+i)+2*cos(x*.12))
				draw_line(start,end,Color("865b302f"),1,true)
				start = end
		for x in range(5):
			var peak := Vector2(146+x*17,36+sin(x*4.0)*7)
			draw_polyline([peak+Vector2(-11,8),peak+Vector2(0,-9),peak+Vector2(12,8)],INK,1.3,true)
			draw_line(peak+Vector2(0,-7),peak+Vector2(5,5),INK,1,true)
		var center := Vector2(size.x-38,39)
		for i in range(8):
			var arm := Vector2.UP.rotated(i*PI/4)
			draw_colored_polygon([center,center+arm*float(19-8*(i%2)),center+arm.orthogonal()*4],RUBY if i==0 else INK)
		draw_arc(center,13,0,TAU,32,INK,1,true)
		var camp := _project(Vector2i(8,32))
		var end := _project(goal)
		draw_line(Vector2(12,83),Vector2(size.x-12,83),Color("b08c55"),6,true)
		draw_polyline([camp+Vector2(-9,5),camp+Vector2(0,-9),camp+Vector2(9,5),camp+Vector2(-9,5)],INK,2,true)
		var steps := maxi(4,roundi(camp.distance_to(end)/6))
		for i in range(1,steps):
			var t := float(i)/steps
			draw_circle(camp.lerp(end,t)+Vector2(4,-9)*sin(t*PI),1.55,INK)
		for d in [Vector2(6,6),Vector2(6,-6)]:
			draw_line(end-d,end+d,RUBY,3.5,true)
		draw_arc(end,11,0,TAU,24,RUBY,1.1,true)
		if player.x>=0:
			var p := _project(player)
			if Rect2(Vector2(12,12),size-Vector2(24,24)).has_point(p):
				draw_circle(p,5,Color("fff1c1"))
				draw_circle(p,3.5,Color("135860"))
