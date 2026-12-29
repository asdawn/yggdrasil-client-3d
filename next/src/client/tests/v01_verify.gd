# tests/v01_verify.gd — V01/05 名册壳底栏矩形断言 + 真窗截图取证。
# 不改 shell.gd 本体：实例化 res://scenes/Main.tscn，读它的控件做断言，并按帧定时截屏。
# 运行（真窗截图）：godot --path next/src/client --script res://tests/v01_verify.gd -- --out=<dir> --shots=1
# 运行（离线断言）：godot --headless --path next/src/client --script res://tests/v01_verify.gd -- --shots=0
# 断言基线来自 V01 卡：底栏 y=608–719（高 112）、双球约 96、六格 48、经验条高 8。
extends SceneTree

const MAIN_SCENE := "res://scenes/Main.tscn"

var out_dir := ""
var do_shots := true
var shell: Control = null
var board: Control = null
var frame := 0
var checks := 0
var fails := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--shots="):
			do_shots = arg.substr(8) == "1"
	if out_dir == "":
		out_dir = OS.get_temp_dir() + "/reliquia-v01-shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var packed: PackedScene = load(MAIN_SCENE)
	if packed == null:
		print("V01 FAIL: 载不到 " + MAIN_SCENE)
		quit(1)
		return
	shell = packed.instantiate()
	root.add_child(shell)
	# board 上挂了所有控件；缩放默认 100% → scale (1,1)、position (0,0)，控件 get_rect 即视口坐标。
	board = shell.get_node_or_null("board")
	print("V01 out_dir=" + out_dir + " shots=" + str(do_shots))


func _process(_dt: float) -> bool:
	frame += 1
	if shell == null:
		quit(1)
		return true
	match frame:
		4:
			if do_shots:
				_shot("01_roster.png")
		6:
			# 打开一块面板（焦点栈）：走 shell 自己的真实代码路径。
			if shell.has_method("_push_panel"):
				shell._push_panel("角色")
		9:
			if do_shots:
				_shot("02_panel.png")
			_assert_focus_stack(1)
		11:
			# Esc 关闭：构造真实的 InputEventKey 交给 shell 的 _unhandled_input。
			var ev := InputEventKey.new()
			ev.keycode = KEY_ESCAPE
			ev.pressed = true
			shell._unhandled_input(ev)
		14:
			if do_shots:
				_shot("03_after_esc.png")
			_assert_focus_stack(0)
		16:
			_assert_rects()
			print("V01 断言 checks=%d fails=%d" % [checks, fails])
			if fails == 0:
				print("V01 ASSERT PASS")
			else:
				print("V01 ASSERT FAIL")
			quit(1 if fails > 0 else 0)
			return true
	return false


func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	var path := out_dir + "/" + name
	var err := img.save_png(path)
	print("V01 shot " + name + " size=" + str(img.get_size()) + " err=" + str(err) + " -> " + path)


func _assert_focus_stack(want: int) -> void:
	checks += 1
	var got = shell.focus_stack.size()
	if got != want:
		fails += 1
		print("V01 FAIL focus_stack: 期望 %d 实得 %d" % [want, got])
	else:
		print("V01 ok focus_stack=%d" % got)


func _rect_of(node: Node) -> Rect2:
	return (node as Control).get_rect()


func _expect_rect(label: String, node: Node, want_pos: Vector2, want_size: Vector2) -> void:
	checks += 1
	if node == null:
		fails += 1
		print("V01 FAIL %s: 节点缺失" % label)
		return
	var r := _rect_of(node)
	var ok := r.position.distance_to(want_pos) <= 0.5 and r.size.distance_to(want_size) <= 0.5
	if not ok:
		fails += 1
		print("V01 FAIL %s: rect=%s 期望 pos=%s size=%s" % [label, r, want_pos, want_size])
	else:
		print("V01 ok %s rect=%s" % [label, r])


func _assert_rects() -> void:
	if board == null:
		board = shell.get_node_or_null("board")
	if board == null:
		checks += 1
		fails += 1
		print("V01 FAIL board: 找不到 board 节点")
		return
	# 缩放档位应为默认 100%，否则坐标不是视口坐标。
	checks += 1
	if board.scale.distance_to(Vector2(1, 1)) > 0.001:
		fails += 1
		print("V01 FAIL board.scale: 期望 (1,1) 实得 %s" % board.scale)
	else:
		print("V01 ok board.scale=%s" % board.scale)

	_expect_rect("bottom_bar", shell.get_node_or_null("board/bottom_bar"), Vector2(0, 608), Vector2(1280, 112))
	_expect_rect("hp_orb", shell.hp_orb, Vector2(16, 612), Vector2(96, 96))
	_expect_rect("mp_orb", shell.mp_orb, Vector2(1168, 612), Vector2(96, 96))
	_expect_rect("exp_bar", shell.exp_bar, Vector2(0, 712), Vector2(1280, 8))
	# U01 §3.1：药 (253+54i,644)，普攻 (421,644)，技能 (481+54i,644)，镜片 (811,644)。
	_expect_rect("attack", shell.attack_pad, Vector2(421, 644), Vector2(48, 48))
	_expect_rect("lens", shell.lens_pad, Vector2(811, 644), Vector2(48, 48))
	for i in shell.potions.size():
		_expect_rect("potion_%d" % [i + 1], shell.potions[i], Vector2(253 + i * 54, 644), Vector2(48, 48))
	for i in shell.slots.size():
		_expect_rect("slot_%d" % [i + 1], shell.slots[i], Vector2(481 + i * 54, 644), Vector2(48, 48))
	for i in shell.menu_btns.size():
		_expect_rect("menu_%d" % [i + 1], shell.menu_btns[i], Vector2(871 + i * 40, 650), Vector2(36, 36))
	# 六格数量断言（V01 卡：六格 48）。
	checks += 1
	if shell.slots.size() != 6:
		fails += 1
		print("V01 FAIL slots.count: 期望 6 实得 %d" % shell.slots.size())
	else:
		print("V01 ok slots.count=6")
	# 底栏顶边应恰在 y=608，高 112 → 覆盖 608..719。
	checks += 1
	var bar := shell.get_node_or_null("board/bottom_bar") as Control
	if bar != null and (bar.position.y != 608 or bar.size.y != 112 or int(bar.position.y + bar.size.y) - 1 != 719):
		fails += 1
		print("V01 FAIL 底栏区间: y=%d..%d 期望 608..719" % [bar.position.y, int(bar.position.y + bar.size.y) - 1])
	else:
		print("V01 ok 底栏 y=608..719")
	_expect_rect("party", shell.get_node_or_null("board/party_bar"), Vector2(12, 12), Vector2(248, 220))
	_expect_rect("target", shell.get_node_or_null("board/target_bar"), Vector2(420, 8), Vector2(440, 40))
	_expect_rect("map", shell.get_node_or_null("board/map_chip"), Vector2(1056, 58), Vector2(212, 170))
	_expect_rect("chat", shell.get_node_or_null("board/chat_box"), Vector2(12, 528), Vector2(360, 72))
	_expect_rect("pickup", shell.get_node_or_null("board/pickup_box"), Vector2(972, 528), Vector2(296, 72))
	_expect_rect("world", shell.get_node_or_null("board/world_mark"), Vector2(768, 296), Vector2(8, 8))
	shell._apply_scale(125)
	_expect_rect("bar_125", shell.get_node_or_null("board/bottom_bar"), Vector2(0, 580), Vector2(1280, 140))
	checks += 1
	var hp_r: Rect2 = shell.hp_orb.get_rect()
	if absf(hp_r.position.x + hp_r.size.x - 140.0) > 0.51:
		fails += 1
		print("V01 FAIL hp_125 右端: %s 期望 140" % hp_r)
	else:
		print("V01 ok hp_125 右端=%.2f" % (hp_r.position.x + hp_r.size.x))
	checks += 1
	var pot_r: Rect2 = shell.potions[0].get_rect()
	if absf(pot_r.position.x - 156.25) > 0.51:
		fails += 1
		print("V01 FAIL potion_125 左端: %s 期望 156.25" % pot_r)
	else:
		print("V01 ok potion_125 左端=%.2f" % pot_r.position.x)
	checks += 1
	var party_r: Rect2 = shell.party_bar.get_rect()
	var target_r: Rect2 = shell.target_bar.get_rect()
	var world_r: Rect2 = shell.world_mark.get_rect()
	if absf(party_r.position.x + party_r.size.x - 325.0) > 0.51 or absf(target_r.position.x - 365.0) > 0.51 or absf(world_r.position.x - 768.0) > 0.51:
		fails += 1
		print("V01 FAIL 125 队栏/目标/世界 party=%s target=%s world=%s" % [party_r, target_r, world_r])
	else:
		print("V01 ok 125 队栏右=325 目标左=365 世界不缩放")
	shell._apply_scale(100)
	_expect_view()
	_expect_pages()


func _near(got: float, want: float) -> bool:
	return absf(got - want) <= 0.05


func _expect_view() -> void:
	var view: Object = load("res://view_math.gd")
	var c := Vector2(20, 30)
	var g := Vector2(21.5, 30.75)
	var q := Vector2i(view.quant(g.x), view.quant(g.y))
	var p: Vector2 = view.world_px(g)
	var d: Vector2 = view.design_of(g, c)
	var back: Vector2 = view.grid_of(d, c)
	checks += 1
	if q != Vector2i(86, 123) or not _near(p.x, 688) or not _near(p.y, -984) or not _near(d.x, 768) or not _near(d.y, 296) or not _near(back.x, 21.5) or not _near(back.y, 30.75):
		fails += 1
		print("V01 FAIL 相机金样 q=%s p=%s d=%s back=%s" % [q, p, d, back])
	else:
		print("V01 ok 相机金样 d=(768,296)")
	var r960: Vector2 = view.client_of(d, Vector2(960, 540))
	var r1080: Vector2 = view.client_of(d, Vector2(1920, 1080))
	var rwide: Vector2 = view.client_of(d, Vector2(2560, 1080))
	checks += 1
	if not _near(r960.x, 576) or not _near(r960.y, 222) or not _near(r1080.x, 1152) or not _near(r1080.y, 444) or not _near(rwide.x, 1472) or not _near(rwide.y, 444):
		fails += 1
		print("V01 FAIL 客户点 960=%s 1080=%s wide=%s" % [r960, r1080, rwide])
	else:
		print("V01 ok 客户点")
	checks += 1
	if view.on_canvas(Vector2(319, 444), Vector2(2560, 1080)) or view.on_canvas(Vector2(2240, 444), Vector2(2560, 1080)) or not view.on_canvas(rwide, Vector2(2560, 1080)):
		fails += 1
		print("V01 FAIL 黑边")
	else:
		print("V01 ok 黑边")
	checks += 1
	var q3: int = view.quant(3.125)
	if q3 != 13 or not _near(view.dequant(q3), 3.25):
		fails += 1
		print("V01 FAIL 量化 %d" % q3)
	else:
		print("V01 ok 量化 3.125→13→3.25")
	checks += 1
	if not view.in_view(Vector2(12.5, 30), c) or view.in_view(Vector2(27.5, 30), c) or view.in_view(Vector2(20, 34.25), c):
		fails += 1
		print("V01 FAIL 视野界")
	else:
		print("V01 ok 视野界")


func _visual(panel: Control) -> Rect2:
	return Rect2(panel.position, panel.size * panel.scale)


func _expect_pages() -> void:
	shell._push_panel("角色")
	shell._push_panel("背包")
	_expect_dual(100, 400.0, 880.0, 608.0)
	shell._apply_scale(90)
	_expect_bar_top(90, 619.2)
	_expect_dual(90, 360.0, 920.0, 619.2)
	shell._apply_scale(110)
	_expect_bar_top(110, 596.8)
	_expect_single("背包")
	shell._apply_scale(125)
	_expect_single("背包")
	shell.in_city = false
	shell._apply_scale(100)
	_expect_single("背包")
	shell.in_city = true
	shell._apply_scale(100)


func _expect_bar_top(percent: int, y: float) -> void:
	checks += 1
	var bar := shell.get_node_or_null("board/bottom_bar") as Control
	if bar == null or not _near(bar.position.y, y):
		fails += 1
		print("V01 FAIL 底栏顶 %d: %s 期望 %.1f" % [percent, bar.position if bar != null else "null", y])
	else:
		print("V01 ok 底栏顶 %d=%.1f" % [percent, bar.position.y])


func _expect_dual(percent: int, left_w: float, right_x: float, height: float) -> void:
	checks += 1
	var left := shell.get_node_or_null("board/focus_角色") as Control
	var right := shell.get_node_or_null("board/focus_背包") as Control
	if left == null or right == null:
		fails += 1
		print("V01 FAIL 双页缺页")
		return
	var lr := _visual(left)
	var rr := _visual(right)
	var mid := rr.position.x - (lr.position.x + lr.size.x)
	if not left.visible or not right.visible or not _near(lr.size.x, left_w) or not _near(rr.position.x, right_x) or not _near(lr.size.y, height) or not _near(mid, 1280.0 - 2.0 * left_w):
		fails += 1
		print("V01 FAIL 双页 %d left=%s right=%s mid=%.1f" % [percent, lr, rr, mid])
	else:
		print("V01 ok 双页 %d 中缝=%.0f" % [percent, mid])


func _expect_single(top_title: String) -> void:
	checks += 1
	var top := shell.get_node_or_null("board/focus_%s" % top_title) as Control
	var other := shell.get_node_or_null("board/focus_角色") as Control
	if top_title == "角色":
		other = shell.get_node_or_null("board/focus_背包") as Control
	var tab := shell.get_node_or_null("board/tab_角色") as Control
	if top == null or other == null or tab == null or not top.visible or other.visible or not tab.visible:
		fails += 1
		print("V01 FAIL 单页 top=%s other_visible=%s tab=%s" % [top, other.visible if other != null else "null", tab])
	else:
		print("V01 ok 单页置顶 %s" % top_title)
