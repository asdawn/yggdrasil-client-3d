extends RefCounted

const SIZE := Vector2i(96, 64)
const SPAWN := Vector2i(48, 28)
const BOARD := Vector2i(46, 34)
const IO := Vector2i(51, 28)
const REACH := 2.0
const EVENTS := [BOARD, IO, BOARD]
var terrain := preload("res://terrain.gd").new()
var blocked := {}
var nav := AStar3D.new()
var fixtures: Dictionary = {}
var pos := center(SPAWN)
var route: Array[Vector3i] = []
var level := 0
var stage := 0
var pending := false

static func center(cell: Vector2i) -> Vector2:
	return Vector2(cell) + Vector2.ONE * 0.5

func world(p: Vector2) -> Vector3:
	return terrain.world(p)

func id(c: Vector2i, floor_id := 0) -> int:
	return (floor_id*SIZE.y+c.y)*SIZE.x+c.x

func load_map(path := "res://maps/royalia.json") -> bool:
	if not terrain.load_layers(SIZE,path):
		return false
	var root := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	var rows := 0
	for line in FileAccess.get_file_as_string(root.path_join("src/client/maps/royalia.txt")).split("\n", false):
		if line.begins_with("#"):
			continue
		var parts := line.strip_edges().split(" ", false)
		if parts.is_empty() or int(parts[0]) != rows or rows >= SIZE.y:
			return false
		var x := 0
		for run in parts.slice(1):
			var pair := run.split(":")
			if pair.size() != 2 or int(pair[0]) <= 0 or x + int(pair[0]) > SIZE.x:
				return false
			if pair[1] != "0":
				for col in range(x, x + int(pair[0])):
					blocked[Vector2i(col, rows)] = true
			x += int(pair[0])
		if x != SIZE.x:
			return false
		rows += 1
	if rows != SIZE.y:
		return false
	for line in FileAccess.get_file_as_string(root.path_join("src/client/maps/fixtures.txt")).split("\n", false):
		var f := line.strip_edges().split(" ", false)
		if f.is_empty() or f[0] != "royalia":
			continue
		if f.size() != 7:
			return false
		var foot := Vector2i(int(f[2]), int(f[3]))
		var half := int(f[4])
		var depth := int(f[5])
		fixtures[foot] = [f[1], half * 2 + 1, depth]
		for y in range(foot.y, foot.y + depth):
			for x in range(foot.x - half, foot.x + half + 1):
				if f[1] != "gate" or x != foot.x:
					blocked[Vector2i(x, y)] = true
	rebuild()
	return walkable(SPAWN) and fixtures.get(BOARD, [""])[0] == "board" and fixtures.get(IO, [""])[0] == "npc"

func rebuild() -> void:
	cancel()
	nav.clear()
	for y in SIZE.y:
		for x in SIZE.x:
			var c := Vector2i(x,y)
			if blocked.has(c) or terrain.surface(c) == "water":
				continue
			nav.add_point(id(c),world(center(c)))
			for prev in [c-Vector2i.RIGHT,c-Vector2i.DOWN]:
				if walkable(prev) and terrain.joined(c,prev):
					nav.connect_points(id(c),id(prev))
	for c in terrain.deck:
		nav.add_point(id(c,1),terrain.world(center(c),1))
	for c in terrain.deck:
		for offset in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var dest: Vector2i = c+offset
			for l in 2:
				if walkable(dest,l) and terrain.joined(c,dest,1,l) and not nav.are_points_connected(id(c,1),id(dest,l)):
					nav.connect_points(id(c,1),id(dest,l))
	for point in nav.get_point_ids():
		var cell := Vector2i(point%SIZE.x,(point/SIZE.x)%SIZE.y)
		var layer := int(point/(SIZE.x*SIZE.y))
		for d in [Vector2i(-1,-1),Vector2i(1,-1)]:
			if can_step(cell,cell+d,layer,layer):
				nav.connect_points(point,id(cell+d,layer))

func can_step(a: Vector2i,b: Vector2i,from: int,to: int) -> bool:
	if not walkable(b,to):
		return false
	if a.x==b.x or a.y==b.y:
		return terrain.joined(a,b,from,to)
	if from!=to:
		return false
	for side in [Vector2i(a.x,b.y),Vector2i(b.x,a.y)]:
		if not walkable(side,from) or not terrain.joined(a,side,from,from) or not terrain.joined(side,b,from,to):
			return false
	return true

func walkable(cell: Vector2i, floor_id := 0) -> bool:
	return Rect2i(Vector2i.ZERO,SIZE).has_point(cell) and nav.has_point(id(cell,floor_id))

func target() -> Vector2i:
	return EVENTS[stage] if stage < EVENTS.size() else Vector2i(-1, -1)

func in_range() -> bool:
	return level==0 and stage < EVENTS.size() and can_reach(pos)

func can_reach(p: Vector2) -> bool:
	var end := center(target())
	if p.distance_to(end) > REACH or absf(world(p).y-world(end).y) > .55:
		return false
	# Walk every crossed cell boundary, including narrow corner crossings.
	var cell := Vector2i(p.floor())
	var delta := end-p
	var step := Vector2i(delta.sign())
	var stride := Vector2(1/absf(delta.x) if delta.x else INF,1/absf(delta.y) if delta.y else INF)
	var boundary := Vector2(cell) + Vector2(maxi(step.x,0),maxi(step.y,0))
	var t := Vector2(absf(boundary.x-p.x)*stride.x if step.x else INF,
		absf(boundary.y-p.y)*stride.y if step.y else INF)
	while cell != target():
		var next := cell
		if t.x < t.y:
			next.x += step.x
			t.x += stride.x
		else:
			next.y += step.y
			t.y += stride.y
		if not terrain.joined(cell,next) or (next != target() and not walkable(next)):
			return false
		cell = next
	return true

func interact() -> bool:
	if not in_range():
		return false
	cancel()
	stage += 1
	return true

func cancel() -> void:
	route.clear()
	pending = false

func go(cell: Vector2i, dest_level := 0) -> bool:
	cancel()
	var start := Vector2i(pos.floor())
	pending = dest_level==0 and cell == target() and stage < EVENTS.size()
	if pending and in_range():
		return interact()
	var best := PackedInt64Array()
	var radius := int(REACH) if pending else 0
	for x in range(-radius, radius + 1):
		for y in range(-radius, radius + 1):
			var dest := cell + Vector2i(x, y)
			if not walkable(dest,dest_level) or (pending and not can_reach(center(dest))):
				continue
			var path := nav.get_id_path(id(start,level), id(dest,dest_level))
			if not path.is_empty() and (best.is_empty() or path.size() < best.size()):
				best = path
	if best.is_empty():
		cancel()
		return false
	for step in best:
		route.append(Vector3i(step%SIZE.x,(step/SIZE.x)%SIZE.y,step/(SIZE.x*SIZE.y)))
	return true

func tick(direction: Vector2, distance: float) -> void:
	if direction != Vector2.ZERO:
		cancel()
		var steps := maxi(1,ceili(distance/.25))
		var delta := direction.normalized() * distance / steps
		for i in steps:
			for shift in [Vector2(delta.x, 0), Vector2(0, delta.y)]:
				var dest := Vector2i((pos + shift).floor())
				var src := Vector2i(pos.floor())
				for to in [level,1-level]:
					if walkable(dest,to) and terrain.joined(src,dest,level,to):
						pos += shift
						level = to
						break
	elif not route.is_empty():
		var next := Vector2i(route[0].x,route[0].y)
		pos = pos.move_toward(center(next), distance)
		if Vector2i(pos.floor())==next:
			level = route[0].z
		if pos == center(next):
			route.remove_at(0)
		if pending and in_range():
			interact()
