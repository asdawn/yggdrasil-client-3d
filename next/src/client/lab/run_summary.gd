extends RefCounted
## A two-second rolling trace. Coordinates are lane indices or world Y.
var last := {}
var previous := {}
var events := []
var trace := []

func record_event(tick: int, kind: String, lane: int) -> void:
	if events.size() == 40:
		events.pop_front()
	events.append([tick, kind, lane])

func sample(tick: int, here: int, target: int, recovery: int, phase: String) -> void:
	if trace.size() == 40:
		trace.pop_front()
	trace.append([here, target, recovery, phase])
	if phase == "lock" and (trace.size() == 1 or trace[-2][3] != "lock"):
		record_event(tick, "lock", target)

func finish_run(tick: int, hp: int, cart: int, breaks: int, shots: int, quick: bool, weapon := "") -> void:
	if not last.is_empty():
		return
	last = {"tick":tick, "hp":hp, "cart":cart, "breaks":breaks, "shots":shots, "quick":quick, "weapon":weapon if weapon != "" else ("快弓" if quick else "重弓")}
	record_event(tick, "death" if hp <= 0 else "win", -1)

func restart() -> void:
	if not last.is_empty():
		previous = last
	last = {}
	events.clear()
	trace.clear()

func compare_previous() -> String:
	if previous.is_empty():
		return "下一局试试换装备，让两栅全破、粮车无伤。"
	return "上一局 · %s    %.1f 秒    生命 %d    粮车 %d    破栅 %d    攻击 %d" % [
		previous.weapon, previous.tick / 20.0, previous.hp,
		previous.cart, previous.breaks, previous.shots]

func draw_trace(canvas: CanvasItem, base: Vector2, field := false) -> void:
	# Teal is the player. Red is the locked line. Grey is recovery.
	for i in trace.size():
		var f: Array = trace[i]
		var pos := base + Vector2(14 * i, 0)
		var player: float = float(f[0] - 140)/390.0 if field else f[0]/2.0
		var enemy: float = float(f[1] - 140)/390.0 if field else f[1]/2.0
		if f[2] > 0:
			canvas.draw_rect(Rect2(pos+Vector2(0,55),Vector2(13,5)),Color("96a3b6"))
		if f[3] in ["lock","dash"]:
			canvas.draw_rect(Rect2(pos+Vector2(0,enemy*42),Vector2(12,9)),Color("ff765c"))
		canvas.draw_circle(pos+Vector2(6,player*42+4),3,Color("69ffdc"))
