extends RefCounted
## Links reference the same named exits used by the local map. Each click
## only starts one walk. Conversations, payment and instance entry stay manual.
# The first pack in each of the three starting fields is centred at (24,32).
# Use a walkable approach, never a live enemy id or an automatic attack.
# The closest spawn is (22,32). Approach from the south-west, outside
# its six-cell sight, with the enemy above the action bar at normal zoom.
const TRAINING_CELL := Vector2i(16,30)
const STARTS := {"royalia":"grassland","sylvan":"greenmarch","arcana":"shadowmoor"}

# Same local pack coordinates as notifyHuntLevel. Only show the final
# leg inside its region, never a direct path across another region's boss.
const GUARDIAN_WAIT := Vector2i(635,32)
const HOUNDS_WAIT := Vector2i(39,13)
const LAVA_TURN := Vector2i(38,30)
const LAVA_WAIT := Vector2i(207,32)
const PRISON_TURN := Vector2i(272,96)
const PRISON_WAIT := Vector2i(400,32)
const CITADEL_TURN := Vector2i(512,96)
const CITADEL_WAIT := Vector2i(592,32)
const THRONE_TURN := Vector2i(704,96)
const THRONE_WAIT := Vector2i(784,32)
const TRAINING := {
	"cave": {
		0:[24,29,{"幼蛛":Vector2i(48,15)}],
		1:[38,42,{"壁蛛":Vector2i(240,51),"盲蝠":Vector2i(240,13)}],
		2:[47,50,{"弓卫":Vector2i(432,50),"甲虫":Vector2i(432,14)}],
	},
	"frostvalley": {
		1:[56,60,{"雪卫":Vector2i(240,48)}],
		2:[69,72,{"雪灵":Vector2i(432,50),"冰卫":Vector2i(432,14)}],
	},
	"elfwood": {
		1:[78,82,{"树人":Vector2i(240,50)}],
		2:[89,93,{"腐木":Vector2i(432,13),"毒蕨":Vector2i(432,51)}],
	},
	"sands": {
		0:[101,104,{"礁蟹":Vector2i(24,32)}],
		1:[119,123,{"鱼群":Vector2i(216,32)}],
		3:[138,145,{"等深海守卫":GUARDIAN_WAIT}],
	},
	"wasteland": {
		0:[151,154,{"等战犬":HOUNDS_WAIT}],
		1:[155,161,{"等焰犬":LAVA_WAIT}],
		2:[171,175,{"等狱卒":PRISON_WAIT}],
		3:[181,190,{"等盾卫":CITADEL_WAIT}],
		4:[191,199,{"等黑卫":THRONE_WAIT}],
	},
}

static func open_detour(c,at: Vector2i) -> bool:
	for portal: Vector2i in c.portals:
		if absi(portal.x-at.x)<=12 and absi(portal.y-at.y)<=12:
			return false
	return c.walkable(at.x,at.y)

# Keep the turn close to the tested starting cells. Walking back from
# the centre of either pack can be more dangerous than going east.
static func wasteland_turn(c,s,walking:=false) -> Vector2i:
	if c.map_key!="wasteland" or c.maze_floor:
		return Vector2i.ZERO
	if c.here.x<192 and s.live_level>=155 and s.live_level<=161:
		var delta: Vector2i=(c.here-HOUNDS_WAIT).abs()
		if delta.x<=2 and delta.y<=2 and open_detour(c,LAVA_TURN):
			return LAVA_TURN
	# The two overlapping five-cell areas around west camp and the
	# hound pull share one crossing. It has no level requirement.
	elif c.here.x>=195 and c.here.x<=212 and absi(c.here.y-32)<=5:
		if open_detour(c,PRISON_TURN):
			return PRISON_TURN
	elif walking and c.here.x>=384 and c.here.x<768:
		# Walking across these two roads exposes the player to many more
		# attacks. Runners keep their shorter route without a detour hint.
		var local: int=c.here.x%192
		if local>=3 and local<=21 and absi(c.here.y-32)<=5:
			var at:=CITADEL_TURN if c.here.x<576 else THRONE_TURN
			if open_detour(c,at):
				return at
	return Vector2i.ZERO

static func needs_outpost(c,s) -> bool:
	return c.map_key=="elfwood" and c.here.x<384 and s.live_level>=78 and s.live_level<=82 \
		and s.live_job!=90 and not (s.field_mouse.books&16)

static func training_stops(c,s) -> Dictionary:
	if c.maze_floor or not TRAINING.has(c.map_key) or needs_outpost(c,s):
		return {}
	var row: Array=TRAINING[c.map_key].get(c.here.x/192,[])
	if row.is_empty() or s.live_level<row[0] or s.live_level>row[1]:
		return {}
	var stops: Dictionary=row[2].duplicate()
	for title in row[2]:
		var at: Vector2i=stops[title]
		# Either proof may come first. The outpost alone never hides this stop.
		if at==GUARDIAN_WAIT and (s.live_job==90 or s.field_mouse.books&32):
			stops.erase(title)
		elif at==HOUNDS_WAIT and s.live_job!=90 and not (s.field_mouse.books&32):
			stops.erase(title)
		elif not c.walkable(at.x,at.y) or c.portals.has(at):
			stops.erase(title)
	return stops

static func practice(hunting: Dictionary,key: String,cell: Vector2i,level: int,kills: int) -> String:
	if level<1 or level>=5 or kills>=10 or cell.x>=192:
		return ""
	var area: String=STARTS.get(key,key)
	if area not in STARTS.values() or not hunting.has(area) or hunting[area].is_empty():
		return ""
	for row in hunting[area][0].mobs:
		if row.lo==1 and not row.elite:
			return row.name
	return ""

static func coaching(starter: String,mob: Dictionary,level: int,locked: int) -> String:
	if starter.is_empty() or mob.is_empty():
		return ""
	if locked and locked!=mob.eid:
		return "正在攻击另一只魔物，点这里会切换目标。"
	if mob.elite or mob.level>=level+3:
		return "精英目标  ·  建议先打 "+starter if mob.elite else "高出 %d 级  ·  建议先打 %s"%[mob.level-level,starter]
	if locked:
		return "正在持续普攻  ·  点空地停手"
	if mob.name==starter:
		return "左键点一次就会持续普攻  ·  点空地停手"
	return ""

static func route(c, destination: String) -> Array:
	if destination==c.map_key:
		return []
	var by_title := {"狼谷":"grassland","地下城":"cave","地下城 · 西井":"cave"}
	for key in c.TITLE:
		by_title[c.TITLE[key]] = key
	var paths := {}
	paths[c.map_key] = []
	var pending := [c.map_key]
	while not pending.is_empty():
		var here: String = pending.pop_front()
		var exits: Dictionary = c.chart.EXITS.get(here,{})
		# Prefer a city over a hostile detour when both use the same number of exits.
		var points: Array = exits.keys()
		points.sort_custom(func(a,b):return by_title.get(exits[a]) in c.chart.CITIES and by_title.get(exits[b]) not in c.chart.CITIES)
		for point in points:
			var key: String = by_title.get(exits[point],"")
			if key.is_empty() or paths.has(key):
				continue
			paths[key] = paths[here]+[{"area":key,"at":point,"title":exits[point]}]
			if key==destination:
				return paths[key]
			pending.append(key)
	return []

static func task(c) -> Array:
	var b = c.bell
	if b.carrying():
		return ["护送斥候 · 剩余 %d 秒"%ceili((b.escort_until-Time.get_ticks_msec())/1000.0),"grassland",10,"西营交接"]
	if not b.steps&b.LETTER:
		return ["接下家书","royalia",0,"找伊娥"]
	if c.road_flags&b.Route.DRIVER and not b.steps&b.HOME:
		return ["家书送达","royalia",8,"找阿戈"]
	if c.journal.sites&2 and not b.steps&b.BELL:
		return ["归还铜铃","royalia",0,"找伊娥"]
	if c.road_flags&b.Route.WELL and (c.road_flags&b.Route.DRIVER or b.steps&b.BELL) and not b.steps&b.REPORT:
		return ["写下证词","royalia",6,"找菲洛"]
	if not c.road_flags&b.Route.FIRE:
		return ["狮门守车","royalia",1,"找提蒙"]
	if c.road_flags&b.Route.DRIVER:
		return ["旧水道","grassland",10,"前往西营"]
	return ["下西井救车夫","grassland",10,"前往西营"]

static func summary(c, goal: Array, path: Array) -> String:
	if goal[1]==c.map_key:
		return goal[3]+"   ·   点击前往"
	if path.is_empty():
		return "查看本地出口"
	var result: String = path[0].title
	if path.size()>1:
		result += "  →  "+c.TITLE[goal[1]]+"   共 %d 段"%path.size()
	return "先到 "+result
