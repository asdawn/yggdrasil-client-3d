extends SceneTree
const R = preload("res://ui/road_result.gd")
var shell
var checks := 0
var fails := 0

func check(ok: bool) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("Outcome FAIL ",checks)

func progress(room: int, flags: int, tool: int, active: int, status := 0) -> PackedByteArray:
	return shell._u32(1,11)+shell._u32(2,room)+shell._u8(3,flags)+shell._u8(4,tool)+shell._u8(5,active)+shell._u8(6,status)

func _initialize() -> void:
	test.call_deferred()

func test() -> void:
	shell = preload("res://scenes/Main.tscn").instantiate()
	root.add_child(shell)
	shell.set_process(false)
	shell.live_scene = 11
	shell.live_cid = 9
	shell.road.room = 7
	var result = shell.road_result
	shell._on_frame(R.RESULT,progress(7,3,0,0))
	check(result.flags==0)
	shell.results_enabled = true
	shell._on_frame(R.RESULT,progress(8,3,0,0))
	check(result.flags==0)
	shell._on_frame(R.RESULT,progress(7,3,0,0))
	check(result.show_choices().contains("F1") and result.show_choices().contains("F2"))
	check(result.show_route().contains("营火") and result.show_route().contains("便道"))
	shell._on_frame(R.RESULT,progress(7,3,1,2))
	check(result.tool==0)
	shell._on_frame(R.RESULT,progress(7,3,1,1))
	check(result.tool==1 and result.show_choices().contains("换回原装"))
	shell._on_frame(R.RESULT,progress(7,3,2,2))
	check(result.tool==1)
	shell._on_frame(R.RESULT,progress(7,1,1,1))
	check(result.flags==3)
	shell._close_road()
	shell.map_view.set_online(true)
	shell.map_view.open_at("grassland",Vector2i(8,32))
	shell._sync_map()
	check(shell.map_view.road_flags==3 and shell.status_lbl.text.contains("便道"))
	await process_frame
	shell._on_frame(R.RESULT,progress(0,3,1,0))
	check(result.tool==1 and result.active==0)
	var bar = preload("res://ui/road_bar.gd")
	check(bar.progress({"Tool":1,"Work":10})==0.5 and bar.progress({"Tool":2,"Work":30})==0.5)
	shell._drop_link("")
	check(shell.map_view.road_flags==0 and result.flags==0 and result.tool==0)
	shell.queue_free()
	await process_frame
	print("Outcome checks=%d fails=%d" % [checks,fails])
	quit(1 if fails else 0)
