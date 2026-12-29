extends SceneTree
const Run = preload("res://lab/lion_road.gd")

func _initialize() -> void:
	var checks := 0
	var fails := 0
	var tapes: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/lion_road.json"))
	for tape in tapes:
		var r := Run.new()
		r.running = true
		r.quick = tape.quick
		for i in tape.commands.size():
			var cmd: Array = tape.commands[i]
			r.step_lane(int(cmd[1]))
			for j in int(cmd[0]):
				r.advance(cmd[2])
			var actual := [r.ticks,r.phase,r.left,r.lane,r.target,r.hp,r.cart,r.bull,r.breaks,r.charge,r.recovery]
			checks += 1
			var expected: Array = tape.expected[i].duplicate()
			for col in expected.size():
				if col != 1:
					expected[col] = int(expected[col])
			if actual != expected:
				fails += 1
				print("Parity FAIL ",actual," expected ",tape.expected[i])
	print("Parity checks=%d fails=%d" % [checks,fails])
	quit(1 if fails else 0)
