extends SceneTree
var checks := 0
var fails := 0

func check(ok: bool) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("Replay FAIL ", checks)

func press(scene, code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	scene._unhandled_key_input(event)

func _initialize() -> void:
	verify.call_deferred()

func verify() -> void:
	var scene := preload("res://lab/LionRoad.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	press(scene, KEY_1)
	press(scene, KEY_S)
	for i in 68:
		scene._process(0.05)
	check(scene.run.cart == 1 and scene.summary.events[-1][1]=="cart")
	press(scene,KEY_ESCAPE)
	scene._process(0.1)
	check(scene.run.ticks == 68)
	press(scene,KEY_ESCAPE)
	press(scene,KEY_W)
	for i in 500:
		scene._process(0.05)
	check(scene.run.finished() and scene.summary.last.hp == 0)
	check(scene.summary.trace.size()==40 and scene.summary.events[-1][1]=="death")
	check(scene.summary.events.any(func(ev): return ev[1]=="gate"))
	press(scene,KEY_2)
	check(scene.run.running and scene.run.quick and scene.summary.previous.cart == 1)
	check(scene.summary.compare_previous().contains("重弓") and scene.summary.trace.is_empty())
	scene._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	scene._process(0.1)
	check(scene.paused and scene.run.ticks == 0)
	scene.queue_free()
	await create_timer(0.2).timeout
	print("Replay checks=%d fails=%d" % [checks,fails])
	quit(1 if fails else 0)
