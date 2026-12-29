extends RefCounted
## Links reference the same named exits used by the local map. Each click
## only starts one walk. Conversations, payment and instance entry stay manual.
# The first pack in each of the three starting fields is centred at (24,32).
# Use a walkable approach, never a live enemy id or an automatic attack.
# The closest spawn is (22,32). Approach from the south-west, outside
# its six-cell sight, with the enemy above the action bar at normal zoom.
const TRAINING_CELL := Vector2i(16,30)
const STARTS := {"royalia":"grassland","sylvan":"greenmarch","arcana":"shadowmoor"}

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
