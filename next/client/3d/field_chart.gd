extends Control
## One region, with the same north-up transform as the flat client.
const Expedition = preload("res://expedition.gd")
const Itinerary = preload("res://itinerary.gd")
const HUNT := -7
const PRACTICE := -8
const TRAINING := -9
const CAMP := -10
const EXIT := -11
const GOLD := Color("f5cf87")
const TEAL := Color("84ffe4")
const SKY := Color("90dbff")
const INK := Color("08131f")
const ORIGIN := Vector2(12,34)
const DETOUR_BUTTON := Rect2(715,430,211,33)
const DETOURS := {
	"cave.horn": Vector2i(528,96),
	"frostvalley.grotto": Vector2i(528,96),
	"sands.temple": Vector2i(720,96),
	"frostvalley.foot": Vector2i(72,80),
}
var ui
var c
var s
var hunting := {}
var entry := {}
var expanded := false
var pixels := 2.0
var pins := []
var labels := []
var relief: Texture2D
var atlas_key := ""
var map_key := ""
var zone := -1
var start := 0
var area := Rect2()

func setup(host) -> void:
	hunting = JSON.parse_string(FileAccess.get_file_as_string("res://maps/hunting.json"))
	ui = host
	s = host.s
	c = host.c
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	resize_map(false)

func resize_map(big: bool) -> void:
	expanded = big
	pixels = 7 if big else 2
	area = Rect2(ORIGIN,Vector2(96,64)*pixels)
	size = area.size+Vector2(274 if big else 24,66)
	position = Vector2(167,72) if big else Vector2(1042,16)
	# Never expose minimap pins with the enlarged map's transform. Outdoor
	# regions have twice as many cells as a city in the same drawing area.
	zone = -1
	pins.clear()
	labels.clear()
	if big and ui.game.active:
		refresh()
	else:
		queue_redraw()

func marker(cell: Vector2i) -> Vector2:
	return ORIGIN+Vector2(cell.x-start+.5,c.chart.rows-.5-cell.y)*pixels

# Resolve the same grid square for the tooltip and the movement request.
func local_cell(point: Vector2) -> Vector2i:
	return Vector2i((point-ORIGIN)/pixels)

func grid_cell(point: Vector2) -> Vector2i:
	var local := local_cell(point)
	return Vector2i(start+local.x,c.chart.rows-1-local.y)

func update_zone() -> void:
	var index: int = c.chart.zone_index(c)
	if index==zone and map_key==c.map_key:
		return
	zone = index
	map_key=c.map_key
	start = floori(c.here.x/192.0)*192
	entry = {} if c.maze_floor else hunting[c.map_key][int(start/192)]
	c.chart.chart(c,zone,start)
	pixels = area.size.x/c.chart.cols
	var stamp := str(map_key,"/",start,"/",c.tower_floor,"/",hash(c.chart.runs))
	if stamp!=atlas_key:
		atlas_key=stamp
		build_relief()

# The map mask comes from the exact walkable runs used by point navigation.
# Bake hill shading and contour ink once per area, never per input event.
func build_relief() -> void:
	var stride: int = 384/c.chart.cols
	var mask := Image.create(c.chart.cols,c.chart.rows,false,Image.FORMAT_R8)
	for r: Rect2 in c.chart.runs:
		mask.fill_rect(Rect2i(r),Color.WHITE)
	var ink := Image.create(384,256,false,Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.seed=map_key.hash()+start
	noise.frequency=.018
	noise.fractal_octaves=4
	var hills := noise.get_image(386,258)
	var base := Color({"grassland":"527255","sylvan":"426957","greenmarch":"44664a","arcana":"55547b","shadowmoor":"664d6c","sands":"32748b","wasteland":"814936","frostvalley":"608599","elfwood":"346450","tower":"655c72","cave":"5d5953"}.get(map_key,"486572"))
	var city: bool=map_key in c.chart.CITIES
	var arch := Color("b5a170")
	var road := Color("a48c5a")
	var rng := RandomNumberGenerator.new()
	rng.seed=noise.seed
	for y in 256:
		for x in 384:
			var cell := Vector2i(x/stride,y/stride)
			var level := hills.get_pixel(x+1,y+1).r
			var light := hills.get_pixel(x,y).r-hills.get_pixel(x+2,y+2).r
			var tone := Color("0d1c24").lerp(Color("242e35"),level)
			if mask.get_pixelv(cell).r>.5:
				tone=base.darkened(.31).lerp(base.lightened(.085),level)
				var dist := absf(y-125.5)
				if stride==2:
					dist=minf(absf(y-190.5),absf(y-64.5))
				if city:
					dist=minf(absf(y-141.5),absf(x-193.5))
				if not c.tower_floor and not c.maze_floor:
					tone=tone.lerp(road,.64*(1.-smoothstep(1.,6.,dist)))
				if x%stride in [0,stride-1] or y%stride in [0,stride-1]:
					var across := Vector2i(cell.x+(-1 if x%stride==0 else 1),cell.y)
					var down := Vector2i(cell.x,cell.y+(-1 if y%stride==0 else 1))
					if mask.get_pixel(clampi(across.x,0,c.chart.cols-1),cell.y).r<.5 or mask.get_pixel(cell.x,clampi(down.y,0,c.chart.rows-1)).r<.5:
						tone=arch
			var stroke := .85 if fposmod(level*8.,1.)<.095 else 1.
			ink.set_pixel(x,y,tone*stroke*clampf(1.+light*1.9+rng.randf_range(-.066,.066),.61,1.41))
	ink.generate_mipmaps()
	relief=ImageTexture.create_from_image(ink)

func trim(box: Rect2) -> void:
	draw_rect(box.grow(2),Color("05090e"),false)
	draw_rect(box,Color("9d8150"),false)
	for corner in [Vector2.ZERO,Vector2.UP,Vector2.RIGHT,Vector2(1,-1)]:
		var at: Vector2=box.position+box.size*Vector2(corner.x,-corner.y)
		var a: Vector2=Vector2.RIGHT*(1.-2.*corner.x)
		var b: Vector2=Vector2.DOWN*(1.+2.*corner.y)
		draw_polyline(PackedVector2Array([at+a*15.,at+a*5.+b*5.,at+b*15.]),GOLD,1.3,true)
		draw_circle(at,2.4,GOLD)

func starter() -> String:
	if c.tower_floor or c.maze_floor or s.hp<=0:
		return ""
	return Itinerary.practice(hunting,c.map_key,c.here,s.live_level,s.field_mouse.beasts)

func refresh() -> void:
	update_zone()
	pins.clear()
	labels.clear()
	for cell in c.portals:
		add_pin(cell,c.portals[cell],-6,TEAL)
	if c.maze_floor:
		if c.temple:
			add_pin(c.MAZE_GOAL,"囚台 · Noa Titan",-1,GOLD)
			add_pin(c.HYDRA,"九头蛇巢穴",-1,Color("ff986d"))
		elif c.maze_state in [0,3]:
			add_pin(c.MAZE_GOAL,"阶层首领" if not c.maze_state else "迷宫之主",-1,Color("ff986d"))
		position_labels()
		return
	for row in s.cells:
		if row.tpl==s.Satchel.FIELD_CHART and row.dig_map==c.map_key:
			add_pin(row.dig_site,"藏宝点 · 右键使用图纸",-1,GOLD)
	if s.field_options&8 and c.map_key in c.chart.CITIES:
		if s.field_options&64 and s.sized_bag:
			add_pin(ui.game.coach.SERVICE,ui.game.coach.TITLES[c.map_key],-9,GOLD)
		add_pin(Vector2i(48,24),"驿站马车",-8,GOLD)
	if c.map_key=="tower" and c.open_delphi:
		add_pin(Vector2i(20,27),"断桥 · Lv.87",-1,GOLD)
		add_pin(Vector2i(49,46),"石卫 · Lv.102",-1,GOLD)
		add_pin(Vector2i(75,43),"塔心魔像 · Lv.116",-1,GOLD)
	elif c.map_key=="tower":
		add_pin(c.tower_goal(),c.tower_label(),-3,GOLD)
		if c.tower_floor:
			position_labels()
			return
	if c.map_key==Expedition.OUTPOST_MAP:
		add_pin(Expedition.OUTPOST,"哨所 · 破门兽",HUNT,Color("ff986d"))
	for boss in c.encounters.bosses:
		if c._on_map(boss.zone):
			add_pin(Vector2i(boss.x,boss.y),boss.name,HUNT,Color("ff986d"))
	for cell in c.chart.EXITS[c.map_key]:
		add_pin(cell,"出口 · "+c.chart.EXITS[c.map_key][cell],EXIT,SKY)
	if c.map_key in c.chart.CITIES:
		add_pin(s.Satchel.COUNTER,"仓库",-2,TEAL)
	if s.treasure.is_here(c):
		add_pin(s.treasure.site,"藏宝图 · "+s.treasure.TARGETS[s.treasure.stage],-5,GOLD)
	if s.rescue.is_here(c):
		add_pin(s.rescue.site,s.rescue.PATIENTS[s.rescue.city]+" · "+s.rescue.status(s.rescue.city),-4,TEAL)
	for i in ui.contacts():
		add_pin(c.bell.at(i),ui.marker(i)+c.bell.JOBS[i],i,GOLD)
	var place: int = c.journal.zone(c)
	if place>=0:
		add_pin(c.journal.POINTS[place],c.journal.SIGNS[place],-1,TEAL)
	if expanded and c.map_key not in c.chart.CITIES:
		var prey:=starter()
		if not prey.is_empty():
			add_pin(Itinerary.TRAINING_CELL,"新手猎场 · "+prey,PRACTICE,Color("c1ef90"))
		var stops: Dictionary=Itinerary.training_stops(c,s)
		for title in stops:
			var at: Vector2i=stops[title]
			if near_pin(marker(at)).is_empty():
				add_pin(at,title,TRAINING,Color("c1ef90"))
		if c.chart.cols==192:
			for x in [8,183]:
				var at:=Vector2i(start+x,32)
				# Keep existing quest or portal actions at the camp itself.
				if c.walkable(at.x,at.y) and near_pin(marker(at)).is_empty():
					add_pin(at,"西营" if x==8 else "东营",CAMP,TEAL)
	position_labels()

func add_pin(cell: Vector2i,title: String,action: int,tint: Color) -> void:
	var point := marker(cell)
	if area.has_point(point):
		var caption:=title
		var detail:=title
		if action==CAMP:
			detail="%s  (%d, %d)    走到营地中心"%[title,cell.x,cell.y]
		if action==TRAINING:
			if cell==Itinerary.GUARDIAN_WAIT:
				caption="第六招 · "+title
				detail="(635, 32) 等守卫    上下走一格躲陨石，向东追可能引来海将"
			elif cell==Itinerary.HOUNDS_WAIT:
				caption="练级 · "+title
				detail="(39, 13) 等 147 级战犬    备好生命药，从西营跑过去"
			elif cell==Itinerary.LAVA_WAIT:
				caption="练级 · "+title
				detail="(207, 32) 等 155 级焰犬    先补满血，备好大生命药"
			elif cell==Itinerary.PRISON_WAIT:
				caption="练级 · "+title
				detail="(400, 32) 等 165 级狱卒    备好生命药，想攒钱可留在熔岩区"
			elif cell==Itinerary.CITADEL_WAIT:
				caption="练级 · "+title
				detail="(592, 32) 等 180 级盾卫    从中央要塞西营出发，先补满血"
			elif cell==Itinerary.THRONE_WAIT:
				caption="练级 · "+title
				detail="(784, 32) 等 195 级黑卫    从王座厅西营出发，先补满血"
			else:
				caption="练级 · "+title
				detail="%s  (%d, %d)    抵达后左键点怪"%[title,cell.x,cell.y]
		if action==HUNT:
			for row in c.respawns.values():
				if row.pos==cell:
					caption+=" · "+Expedition.status(row,true)
					detail+=" · "+Expedition.status(row)
					break
		pins.append({"point":point,"cell":cell,"title":title,"caption":caption,"detail":detail,"action":action,"tint":tint})

# Reserve every landmark and the player before placing any labels. In the
# western camp an exit, a stretcher and a hunt can be just a few pixels apart.
func position_labels() -> void:
	queue_redraw()
	if not expanded:
		return
	var occupied: Array[Rect2]=[Rect2(marker(c.here)-Vector2(15,15),Vector2(30,30))]
	var turn:=detour_cell(walk_modifier())
	if turn!=Vector2i.ZERO:
		occupied.append(Rect2(marker(turn)-Vector2(13,13),Vector2(26,26)))
	for pin in pins:
		occupied.append(Rect2(pin.point-Vector2(7,7),Vector2(14,14)))
	for pin in pins:
		var width:=get_theme_default_font().get_string_size(pin.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+10.
		var pt: Vector2=pin.point
		var box:=place_label(pt,width,occupied)
		pin.label=box
		labels.append(box)
		occupied.append(box.grow(1.))

func place_label(pt: Vector2,width: float,occupied: Array[Rect2]) -> Rect2:
	var xmin:=area.position.x+3.
	var xmax:=area.end.x-width-3.
	for i in 41:
		var y:=pt.y-10.+ceili(i*.5)*22.*(1. if i%2 else -1.)
		if y<area.position.y+2 or y>area.end.y-22:
			continue
		for x in [pt.x+10.,pt.x-10.-width,pt.x-width*.5]:
			var box:=Rect2(clampf(x,xmin,xmax),y,width,20)
			if not occupied.any(func(other):return other.intersects(box)):
				return box
	return Rect2()

func near_pin(point: Vector2) -> Dictionary:
	var nearest := {}
	var best := 10.0 if expanded else 6.5
	for pin in pins:
		var d: float = point.distance_to(pin.point)
		if d<best:
			# The centre of a field camp is just five minimap pixels from
			# the exit. Preserve direct walking in its central 3x3 cells.
			if not expanded and pin.action==EXIT and c.chart.cols==192:
				var at:=grid_cell(point)-Vector2i(start,32)
				if absi(at.y)<=1 and (absi(at.x-8)<=1 or absi(at.x-183)<=1):
					continue
			best = d
			nearest = pin
	if expanded and nearest.is_empty():
		for pin in pins:
			if pin.has("label") and pin.label.has_area() and pin.label.has_point(point):
				return pin
	return nearest

func walk_modifier() -> bool:
	return Input.is_key_pressed(KEY_CTRL) and not Input.is_key_pressed(KEY_SHIFT)

# Re-check the live portals on click. Never redirect an exit or queue leg two.
func detour_cell(walking:=false) -> Vector2i:
	if not expanded or c.maze_floor or map_key!=c.map_key:
		return Vector2i.ZERO
	var key: String=entry.get("key","")
	if map_key=="wasteland":
		if c.here.x<start or c.here.x>=start+192:
			return Vector2i.ZERO
		return Itinerary.wasteland_turn(c,s,walking)
	if not DETOURS.has(key):
		return Vector2i.ZERO
	# At the foothill only offer the bend right by west camp. Heading
	# farther east here can already draw the bandit off the road.
	var last:=13 if key=="frostvalley.foot" else 32
	if c.here.x<start+3 or c.here.x>start+last or absi(c.here.y-32)>5:
		return Vector2i.ZERO
	var at: Vector2i=DETOURS[key]
	return at if Itinerary.open_detour(c,at) else Vector2i.ZERO

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	accept_event()
	if not event.pressed or event.button_index!=MOUSE_BUTTON_LEFT:
		return
	var walking: bool=event.ctrl_pressed and not event.shift_pressed
	if expanded and event.position.x>area.end.x+12 and event.position.y>31:
		if DETOUR_BUTTON.has_point(event.position):
			var at:=detour_cell(walking)
			if at!=Vector2i.ZERO:
				resize_map(false)
				if walking:
					ui.walk_to(at)
				else:
					ui.travel(at)
		return
	if not area.has_point(event.position):
		resize_map(not expanded)
		return
	var shown := near_pin(event.position)
	refresh()
	var pin := near_pin(event.position)
	if shown.get("action") in [TRAINING,CAMP] and (pin.get("action")!=shown.action or pin.cell!=shown.cell or pin.title!=shown.title):
		return
	var local := local_cell(event.position)
	resize_map(false)
	if not pin.is_empty():
		match pin.action:
			PRACTICE: ui.travel_practice()
			TRAINING: ui.travel_training(pin.title,pin.cell)
			HUNT: ui.travel_hunt(pin.cell)
			-6: ui.portal(pin.cell)
			-5:
				if not s.treasure.interact(ui):
					ui.travel(s.treasure.approach())
			-4:
				s.rescue.visit(ui)
			-9: ui.game.coach.visit_service(ui)
			-8: ui.game.coach.visit(ui)
			-3: ui.tower_go()
			-2: ui.visit_vault()
			CAMP:
				if walking:
					ui.walk_to(pin.cell)
				else:
					ui.travel(pin.cell)
			-1,EXIT: ui.travel(pin.cell)
			_: ui.visit(pin.action)
		return
	ui.close()
	c.target_eid = 0
	c.chart.navigate(s,local)

func label(pos: Vector2,title: String,width: int,tint: Color,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(get_theme_default_font(),pos,title,align,width,14,tint)

func compass(at: Vector2) -> void:
	draw_circle(at,23,Color("10222ad9"))
	draw_arc(at,19,0,TAU,40,Color("907e5c"),1.3,true)
	for i in 8:
		var d := Vector2.UP.rotated(i*TAU/8.0)
		var t := d.orthogonal()
		var r := 24 if i%2==0 else 13
		draw_colored_polygon(PackedVector2Array([at+d*r,at+t*3,at,at-t*3]),GOLD if i==0 else Color("799999"))
	draw_circle(at,3,GOLD)
	label(at-Vector2(16,27),"北",32,GOLD,HORIZONTAL_ALIGNMENT_CENTER)

func guide(pointer: Vector2) -> void:
	var x := 707
	draw_rect(Rect2(x-10,10,1,size.y-20),Color("706043"))
	if c.maze_floor:
		label(Vector2(x+9,24),c.maze_title,208,GOLD)
		if c.temple:
			label(Vector2(x+9,62),"九头蛇    Lv.%d"%c.maze_level,208,TEAL)
			label(Vector2(x+9,103),["击败九头蛇","已获祝福","无职"][c.noa],208,GOLD)
			label(Vector2(x+9,138),"在囚台旁按 E 交谈",208,TEAL)
			label(Vector2(x+9,167),"PgUp 返回海底",208,TEAL)
			return
		label(Vector2(x+9,62),"第 %d / %d 层    Lv.%d"%[c.maze_floor,c.maze_depth,c.maze_level],210,TEAL)
		label(Vector2(x+9,103),["击败阶层首领","通道已开启","挑战迷宫之主","击败迷宫之主"][c.maze_state],214,GOLD)
		label(Vector2(x+9,138),"点击地标寻路或进入",208,Color("d1dfdc"))
		label(Vector2(x+9,167),"PgUp 返回野外",208,Color("d1dfdc"))
		label(Vector2(x+9,204),"周一零点关闭",208,Color("d1dfdc"))
		return
	var rows: Array = entry.mobs
	label(Vector2(x+9,24),"◆   "+c.title(),200,GOLD)
	draw_rect(Rect2(x+8,35,211,1),Color("45524b"))
	var band: Array = entry.range
	var zone_title: String = c.chart.ZONES[zone]
	var level := "Lv.%d – %d"%band if band[0]>0 else "整备区"
	label(Vector2(x+9,64),zone_title,124,TEAL)
	label(Vector2(x+110,64),level,108,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	if rows.is_empty():
		label(Vector2(x+9,99),"区域服务",195,Color("abc4c5"))
		var lines := ["委托看板    ·    猎证与技能书","药商    ·    补给与出售","铁匠    ·    装备修理","仓库    ·    个人与共享"]
		if c.map_key=="tower":
			lines = ["高塔遗迹   ·   Lv.85 – 120","西侧断桥    ·    桥卫与投手","中央遗迹    ·    镜术士与石卫","东侧熔炉    ·    塔心魔像"] if c.open_delphi else ["塔外营地"]
		elif c.map_key=="royalia":
			lines.append("墨隆    ·    嵌件工坊")
			if s.mentor_enabled:
				lines.append("弥隆    ·    属性重配")
		for i in lines.size():
			label(Vector2(x+10,130+31*i),lines[i],215,Color("f0e6cf"))
	else:
		var prey:=starter()
		label(Vector2(x+9,99),"本区魔物    /    ◆ 精英",209,Color("abc4c5"))
		for i in rows.size():
			var row: Dictionary = rows[i]
			var y := 127+28*i
			var tint := Color("ffbb7c") if row.elite else Color("e3e7dd")
			var mark: String="◆ " if row.elite else "·  "
			if row.name==prey:
				mark="推荐  "
				tint=Color("c1ef90")
			label(Vector2(x+9,y),mark+row.name,124,tint)
			var span := "Lv.%d"%row.lo if row.lo==row.hi else "Lv.%d–%d"%[row.lo,row.hi]
			label(Vector2(x+103,y),span,112,tint,HORIZONTAL_ALIGNMENT_RIGHT)
		label(Vector2(x+9,284),"常驻掉落",189,GOLD)
		var loot := ["AQUA","生命药","法力药"] if s.live_job==90 else ["AQUA","武器","防具","药品"]
		for i in loot.size():
			s.Satchel.Loot.icon(self,[0,1,2][i] if s.live_job==90 else [0,4,7,1][i],Rect2(x+12+53*i,296,32,32))
			label(Vector2(x+1+53*i,347),loot[i],54,Color("e4dbbb"),HORIZONTAL_ALIGNMENT_CENTER)
		label(Vector2(x+9,373),"普通怪可掉药品，精英不掉药",215,Color("abc4c5"))
	draw_rect(Rect2(x+8,396,211,1),Color("45524b"))
	var walking:=walk_modifier()
	var waypoint:=detour_cell(walking)
	if waypoint!=Vector2i.ZERO:
		var hot:=DETOUR_BUTTON.has_point(pointer)
		var foothill: bool=entry.key=="frostvalley.foot"
		var heading:=("绕开路霸" if foothill else "西营往东")+("  ·  多走约 41 秒" if walking else "  ·  多跑约 25 秒")
		if waypoint==Itinerary.LAVA_TURN:
			heading="绕开战犬  ·  "+("多走约 13 秒" if walking else "多跑约 8 秒")
		elif waypoint==Itinerary.PRISON_TURN:
			heading="避开混沌领主  ·  "+("多走约 43 秒" if walking else "多跑约 27 秒")
		elif waypoint==Itinerary.CITADEL_TURN:
			heading="绕开刑官  ·  多走约 43 秒"
		elif waypoint==Itinerary.THRONE_TURN:
			heading="绕开骑将  ·  多走约 40 秒"
		label(Vector2(x+9,420),heading,211,GOLD)
		draw_rect(DETOUR_BUTTON,Color("215556") if hot else Color("14383c"))
		draw_rect(DETOUR_BUTTON,TEAL if hot else Color("527e77"),false)
		label(Vector2(x+8,452),"前往绕行点  (%d, %d)"%[waypoint.x,waypoint.y],211,TEAL,HORIZONTAL_ALIGNMENT_CENTER)
		var onward:="到达后再点东口，沿路仍有怪"
		if foothill:
			onward="到点再选「目的地」→ 雪原西营"
		elif waypoint==Itinerary.LAVA_TURN:
			onward="到点再选目的地 → 熔岩区西营"
		elif waypoint==Itinerary.PRISON_TURN:
			onward="到点再选东营或地下监牢西营"
		elif waypoint==Itinerary.CITADEL_TURN:
			onward="到点再选东营或中央要塞西营"
		elif waypoint==Itinerary.THRONE_TURN:
			onward="到点再选东营或王座厅西营"
		label(Vector2(x+9,486),onward,218,Color("d1dfdc"))
		draw_arc(marker(waypoint),10.,0.,TAU,32,TEAL,3. if hot else 1.5,true)
		return
	label(Vector2(x+9,422),"鼠标左键",200,GOLD)
	label(Vector2(x+9,448),"点地标前往    ·    点空地寻路",215,Color("d1dfdc"))
	var hint:="Tab / Esc 收起地图"
	if entry.get("key","") in ["wasteland.prison","wasteland.citadel"]:
		hint="按住 Ctrl 可步行前往营地"
	label(Vector2(x+9,478),hint,218,Color("abc4c5"))

# Preview the cells around the caster, not the enemy's damage radius.
# Clip at this hunting region's seam and leave terrain clicks untouched.
func support_box() -> Rect2:
	if not expanded or map_key!=c.map_key or not ui.hud.shows_support():
		return Rect2()
	var radius: float=(ui.hud.SUPPORT_RANGE+.5)*pixels
	return Rect2(marker(c.here)-Vector2.ONE*radius,Vector2.ONE*radius*2).intersection(area)

# At one cell apart the player arrow hides the entire teammate dot.
# Keep their exact coordinates, but move the names clear of the preview.
func support_peers(support: Rect2) -> void:
	var occupied: Array[Rect2]=[support.grow(2.),Rect2(marker(c.here)-Vector2(15,15),Vector2(30,30))]
	for pin in pins:
		occupied.append(pin.label.grow(2.))
		occupied.append(Rect2(pin.point-Vector2(7,7),Vector2(14,14)))
	for peer in s.people_rows:
		var point:=marker(Vector2i(peer.x,peer.y))
		if not area.has_point(point) or not s.formation.members.has(peer.cid):
			continue
		var width:=get_theme_default_font().get_string_size(peer.name,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+10.
		var box:=place_label(point,width,occupied)
		if box.has_area():
			occupied.append(box.grow(2.))
			draw_line(point,box.get_center(),Color("d5cbff"),1.,true)
			draw_rect(box,Color("1b1730ef"))
			label(box.position+Vector2(5,15),peer.name,int(width),Color("e3daff"))
		draw_circle(point,4,INK)
		draw_circle(point,2.8,Color("c0a8ff"))

func _draw() -> void:
	if zone<0 or not ui.game.active:
		return
	draw_rect(Rect2(Vector2.ZERO,size).grow(4),Color("03090d92"))
	draw_rect(Rect2(Vector2.ZERO,size),Color("0b1823fa"))
	trim(Rect2(Vector2.ZERO,size))
	var map_width := int(area.size.x)+24
	label(Vector2(12,23),"迷宫 %d/%d"%[c.maze_floor,c.maze_depth] if c.maze_floor else ("高塔 · %d"%c.tower_floor if c.tower_floor else c.chart.ZONES[zone]),map_width-100,GOLD)
	label(Vector2(60,23),"%d, %d   %s"%[c.here.x,c.here.y,"收起" if expanded else "＋"],map_width-72,Color("d2e3df"),HORIZONTAL_ALIGNMENT_RIGHT)
	draw_rect(area,INK)
	if relief:
		draw_texture_rect(relief,area,false)
	var pointer: Vector2=get_global_transform_with_canvas().affine_inverse()*ui.game.pointer
	if expanded:
		guide(pointer)
		compass(Vector2(60,100))
	for x in range(16,c.chart.cols,16):
		draw_line(ORIGIN+Vector2(x*pixels,0),ORIGIN+Vector2(x*pixels,area.size.y),Color("bddfdb1c"))
	for y in range(16,c.chart.rows,16):
		draw_line(ORIGIN+Vector2(0,y*pixels),ORIGIN+Vector2(area.size.x,y*pixels),Color("bddfdb1c"))
	trim(area)
	if c.map_key not in c.chart.CITIES and not c.maze_floor:
		for x in [8,c.chart.cols-9]:
			var spot := marker(Vector2i(start+x,32))
			draw_circle(spot,5*pixels,Color("6deabe30"))
			draw_arc(spot,5*pixels,0,TAU,24,Color("52b59a"),1,true)
	var support:=support_box()
	if support.has_area():
		draw_rect(support,Color("96f58132"))
		draw_rect(support,Color("bfff98"),false,-1.)
	for peer in s.people_rows:
		var at := marker(Vector2i(peer.x,peer.y))
		if area.has_point(at):
			var ally: bool = s.formation.members.has(peer.cid)
			if ally and support.has_area():
				continue
			draw_circle(at,4 if ally else 2,Color("ad9aff") if ally else SKY)
			if ally and expanded:
				label(at+Vector2(6,-4),peer.name,100,Color("d5cbff"))
	var hovered := near_pin(pointer)
	if expanded and area.has_point(pointer):
		var cell: Vector2i=grid_cell(pointer) if hovered.is_empty() else hovered.cell
		var tint:=TEAL if not hovered.is_empty() or c.walkable(cell.x,cell.y) else Color("ffb697")
		label(Vector2(165,23),"指向  (%d, %d)"%[cell.x,cell.y],map_width-330,tint,HORIZONTAL_ALIGNMENT_CENTER)
		if hovered.is_empty():
			draw_rect(Rect2(marker(cell)-Vector2.ONE*pixels*.5,Vector2.ONE*pixels),tint,false,1.)
	if expanded:
		for pin in pins:
			var box: Rect2=pin.label
			if box.has_area() and absf(box.get_center().y-pin.point.y)>11:
				var edge:=Vector2(clampf(pin.point.x,box.position.x+4.,box.end.x-4.),clampf(pin.point.y,box.position.y,box.end.y))
				draw_line(pin.point,edge,Color(pin.tint,.88 if pin==hovered else .42),1.2,true)
	for pin in pins:
		var p: Vector2 = pin.point
		var r := 5.0 if expanded or pin==hovered else 3.5
		draw_circle(p,r+1.4,INK)
		draw_colored_polygon(PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r]),pin.tint)
		if expanded and pin.label.has_area():
			var box: Rect2 = pin.label
			draw_rect(box,Color("1b4348") if pin==hovered else Color("0b1922de"))
			draw_rect(box,Color(pin.tint,.54),false)
			label(box.position+Vector2(5,15),pin.caption,int(box.size.x),pin.tint)
	var here := marker(c.here)
	var f: Vector2i = c.facing
	var tip := Vector2(f.x,-f.y).normalized()*9.0 if f!=Vector2i.ZERO else Vector2.UP*9.0
	draw_circle(here,13,Color("00201c66"))
	draw_arc(here,11,0.,TAU,32,TEAL,1.3,true)
	draw_circle(here,8,INK)
	draw_colored_polygon(PackedVector2Array([here+tip,here+tip.rotated(2.4)*.75,here+tip.rotated(-2.4)*.75]),TEAL)
	var legend := "点图寻路   ·   Tab 展开" if not expanded else "青绿  仓库      金色  人物      蓝色  出口      紫色  队友      红色  怪物"
	if support.has_area():
		support_peers(support)
		legend="绿框  支援范围预览（横纵各 6 格）    紫色  队友    蓝色  出口    红色  怪物"
	if not hovered.is_empty():
		legend = (hovered.detail if expanded else hovered.caption)+"  ›"
		draw_arc(hovered.point,8,0,TAU,24,hovered.tint,1.4,true)
	label(Vector2(8,size.y-10),legend,map_width-16,Color("d6e8df"),HORIZONTAL_ALIGNMENT_CENTER)
