extends SceneTree

var checks := 0
var fails := 0


func _initialize() -> void:
	_run_shell_checks.call_deferred()


func _run_shell_checks() -> void:
	var input: Object = load("res://input_arbiter.gd")
	_eq("意图", input.intent(true, true, true, true, false, false), "tag")
	_eq("拾取", input.intent(true, false, false, false, false, true), "pickup")
	_eq("原地", input.intent(false, false, true, true, true, false), "stay")
	_eq("地面", input.intent(false, false, false, true, false, false), "move")
	checks += 1
	if not input.lock_on_second(1000, 1400) or input.lock_on_second(1000, 1401):
		fails += 1
		print("M1 FAIL 双击锁定")
	else:
		print("M1 ok 双击锁定")
	var keys := PackedStringArray(["up", "up", "down", "down", "left", "right", "left", "right", "a", "b", "a"])
	checks += 1
	if input.hero_card(keys):
		fails += 1
		print("M1 FAIL 少一次 B 不该出卡")
	else:
		print("M1 ok 序列未完成")
	keys.append("b")
	checks += 1
	if not input.hero_card(keys):
		fails += 1
		print("M1 FAIL 末次 B 应出卡")
	else:
		print("M1 ok 拉丝媞雅拉出卡")
	var shell: Control = load("res://scenes/Main.tscn").instantiate()
	root.add_child(shell)
	await process_frame
	shell.free_points = 5
	shell._draft_axis(0)
	shell._draft_axis(0)
	shell._draft_axis(1)
	shell._draft_axis(0)
	shell._draft_axis(0)
	shell._draft_axis(0)
	checks += 1
	if shell.stat_draft != [4, 1, 0, 0]:
		fails += 1
		print("M1 FAIL 草稿 %s" % [shell.stat_draft])
	else:
		print("M1 ok 草稿不超过可投")
	shell._push_panel("角色")
	var before_axes: Array = shell.stat_now.duplicate()
	var before_draft: Array = shell.stat_draft.duplicate()
	var before_free: int = shell.free_points
	shell._confirm_draft()
	checks += 1
	if (shell.stat_now != before_axes or shell.stat_draft != before_draft
			or shell.free_points != before_free or shell.draft_status.text != "未提交"):
		fails += 1
		print("M1 FAIL 确认改了点数")
	else:
		print("M1 ok 确认不加自由点")
	shell._push_panel("背包")
	var quote := shell.get_node("board/focus_背包/body").find_child("quote", true, false) as Label
	checks += 1
	if quote == null or quote.text.find("2600") < 0 or quote.text.find("不扣费") < 0:
		fails += 1
		print("M1 FAIL 报价 %s" % [quote.text if quote != null else "null"])
	else:
		print("M1 ok 刻纹报价")
	shell._note_input(10, "move")
	shell._note_input(20, "attack")
	shell._blur_input()
	checks += 1
	if shell.input_log != PackedStringArray(["10 move", "20 attack"]) or not shell.held_keys.is_empty():
		fails += 1
		print("M1 FAIL 输入记录 %s held=%s" % [shell.input_log, shell.held_keys])
	else:
		print("M1 ok 输入记录与失焦")
	checks += 1
	if shell._roster_line({"name": "甲", "level": 1, "place": "royalia"}) != "甲  Lv1  迈锡尼":
		fails += 1
		print("M1 FAIL 名册行")
	else:
		print("M1 ok 名册行")
	var walk: Object = load("res://walk_grid.gd")
	var blocked: Vector2i = walk.step("grassland.farm", 2, 1, 1, 0)
	var around: Vector2i = walk.step("grassland.farm", 2, 2, 1, 0)
	checks += 1
	if blocked != Vector2i(2, 1) or around != Vector2i(3, 2):
		fails += 1
		print("M1 FAIL 走格 %s %s" % [blocked, around])
	else:
		print("M1 ok 农田走格")
	var maps: Object = load("res://map_view.gd").new()
	maps.open_at("royalia", Vector2i(20, 30))
	var view: Object = load("res://view_math.gd")
	var design: Vector2 = view.design_of(Vector2(21.5, 30.5), Vector2(20, 30))
	var landed: Vector2i = maps.cell_of(design, Vector2(20, 30))
	checks += 1
	if not maps.walkable(48, 28) or maps.walkable(0, 0) or maps.walkable(20, 36) or landed != Vector2i(21, 30):
		fails += 1
		print("M1 FAIL 迈锡尼格 %s" % landed)
	else:
		print("M1 ok 迈锡尼可走")
	checks += 1
	if not maps.walk_to(22, 30) or maps.here != Vector2i(22, 30) or maps.walk_to(0, 0):
		fails += 1
		print("M1 FAIL 点地 %s" % maps.here)
	else:
		print("M1 ok 点地走到 (22,30)")
	maps.open_at("grassland", Vector2i(8, 32))
	maps.open_at("wasteland", Vector2i(8, 32))
	checks += 1
	if not maps.walkable(8, 32) or not maps.walk_to(200, 32):
		fails += 1
		print("M1 FAIL 前线通路")
	else:
		print("M1 ok 前线通路")
	checks += 1
	var grass: Object = load("res://map_view.gd").new()
	grass.open_at("grassland", Vector2i(8, 32))
	if not grass.walkable(190, 32) or not grass.walk_to(192 + 8, 32):
		fails += 1
		print("M1 FAIL 农田到狼谷")
	else:
		print("M1 ok 农田走到狼谷")
	checks += 1
	grass._load_mobs()
	var wolf: Dictionary = grass.mob_at(24, 32)
	if str(wolf.get("name", "")) != "乳狼" or not grass.basic_reach(1, 1, 1) or grass.basic_reach(1, 2, 0):
		fails += 1
		print("M1 FAIL 乳狼 %s" % wolf)
	else:
		print("M1 ok 乳狼与普攻距离")
	grass.here = Vector2i(24, 31)
	checks += 1
	if not grass.player_swing(0):
		fails += 1
		print("M1 FAIL 普攻起手")
	else:
		for t in 5:
			grass.advance(t)
		var hp := int(grass.mob_at(24, 32).get("hp", -1))
		if hp != 56:
			fails += 1
			print("M1 FAIL 普攻扣血 %s" % hp)
		else:
			print("M1 ok 普攻扣到 56")
	maps.free()
	grass.free()
	shell.queue_free()
	# Let deferred frees and audio playback finish before shutting down the tree.
	await create_timer(0.15).timeout
	print("M1 断言 checks=%d fails=%d" % [checks, fails])
	quit(1 if fails else 0)


func _eq(label: String, got: String, want: String) -> void:
	checks += 1
	if got != want:
		fails += 1
		print("M1 FAIL %s: %s 期望 %s" % [label, got, want])
	else:
		print("M1 ok %s" % label)
