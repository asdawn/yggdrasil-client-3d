extends SceneTree
var shell
var checks := 0
var fails := 0

func check(ok: bool) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("Road FAIL ",checks)

func _initialize() -> void:
	test.call_deferred()

func frame(room: int, tick: int) -> PackedByteArray:
	var b: PackedByteArray = shell._u32(1,11)
	b.append_array(shell._u32(2,room))
	b.append_array(shell._u32(3,tick))
	b.append_array(shell._str(4,"aim,37,240,2,0,false,145,335,145,335,1199,162,4"))
	b.append_array(shell._str(5,"4,3,1,巨剑,8,52,305,308,3,0,0,0,0,0,0,0,0"))
	b.append_array(shell._str(6,"9,6,2,雷杖,0,60,650,252,3,0,0,0,0,0,0,0,0"))
	for i in 5:
		b.append_array(shell._str(10+i,["1,gate,1035,185,39,1","2,cart,1035,335,39,2","3,gate,1035,485,39,1","4,wall,425,155,26,1","5,wall,425,515,26,1"][i]))
	return b

func test() -> void:
	shell = preload("res://scenes/Main.tscn").instantiate()
	root.add_child(shell)
	shell.set_process(false) # Offline fixtures replace the TCP poller.
	shell.live_scene = 11
	shell.live_cid = 9
	shell._on_frame(0x518a,frame(2,3))
	check(shell.road.room == 0)
	shell.road_enabled = true
	shell._on_frame(0x518a,frame(2,3))
	check(shell.road_view.visible and shell.road.tick == 3)
	check(shell.road_view.state.Players[0].Kit.ID == 6 and shell.road_view.state.Players[1].ID == 4)
	var broken := frame(2,4)
	broken.resize(broken.size()-1)
	shell._on_frame(0x518a,broken)
	shell._on_frame(0x518a,frame(2,2))
	shell._on_frame(0x518a,frame(8,5))
	check(shell.road.tick == 3)
	shell._on_frame(0x518a,frame(2,6))
	check(shell.road.tick == 6)
	await create_timer(0.11).timeout
	check(shell.road_view.state.Tick == 6)
	shell._on_frame(0x518b,shell._u32(1,11)+shell._u32(2,1)+shell._u32(3,5))
	check(shell.road.room == 2)
	shell._on_frame(0x518b,shell._u32(1,11)+shell._u32(2,2)+shell._u32(3,5))
	check(shell.road.room == 0 and not shell.road_view.visible and shell.action_seq == 5)
	shell._on_frame(0x518a,frame(2,7))
	check(shell.road.room == 0)
	shell._on_frame(0x518a,frame(3,1))
	check(shell.road.room == 3 and shell.road.tick == 1)
	shell._drop_link("")
	check(shell.road.room == 0 and shell.road.closed == 0 and not shell.road_view.visible)
	shell.queue_free()
	await process_frame
	print("Road checks=%d fails=%d" % [checks,fails])
	quit(1 if fails else 0)
