extends SceneTree
const Run = preload("res://lab/lion_road.gd")
var checks := 0
var fails := 0

func check(condition: bool, what: String) -> void:
	checks += 1
	if not condition:
		fails += 1
		print("Road FAIL ", what)

func advance(r: Run, n: int, held := false) -> void:
	for i in n:
		r.advance(held)

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	var scene := preload("res://lab/LionRoad.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var key := InputEventKey.new()
	key.keycode = KEY_1
	key.pressed = true
	scene._unhandled_key_input(key)
	check(scene.run.running and not scene.run.quick, "select heavy bow")
	scene.queue_free()
	var r := Run.new()
	advance(r, 100)
	check(r.ticks == 0, "wait for weapon")
	r.running = true
	advance(r, 39, true)
	r.step_lane(1)
	check(r.target == 1 and r.charge == 0, "tracking and cancellation")
	advance(r, 1)
	r.step_lane(1)
	check(r.target == 1 and r.lane == 2, "lock holds")
	advance(r, 28)
	check(r.hp == 3 and r.cart == 1 and r.dodges == 1, "dodge alone does not protect cart")
	advance(r, 14+40)
	r.step_lane(-1)
	advance(r, 28, true)
	check(r.phase == "stun" and r.breaks == 1, "break obstacle")
	advance(r, 1)
	check(r.bull == Run.MAX_BOSS-76 and r.shots == 1, "heavy stagger hit")
	r.step_lane(-1)
	check(r.lane == 1, "recovery blocks movement")
	advance(r, 9)
	r.step_lane(-1)
	check(r.lane == 0, "movement restored")
	r = Run.new()
	r.running = true
	advance(r, 1000)
	check(r.hp == 0 and r.finished(), "idle loses")
	var end := r.ticks
	advance(r, 100)
	check(r.ticks == end, "terminal is immutable")
	for quick in [false, true]:
		r = Run.new()
		r.running = true
		r.quick = quick
		for t in 1000:
			if r.finished():
				break
			if r.phase == "lock" and r.lane == r.target:
				r.step_lane(1 if r.target == 0 else -1)
			elif r.phase == "stun" and r.lane == 1:
				r.step_lane(1 if r.target == 0 else -1)
			r.advance(r.charge < Run.FULL)
		check(r.bull == 0 and r.hp == 3 and r.breaks == 2 and r.cart == 2, "clean win quick=%s" % quick)
		print("clean win quick=%s ticks=%d shots=%d" % [quick,r.ticks,r.shots])
	print("Road checks=%d fails=%d" % [checks,fails])
	quit(1 if fails else 0)
