extends SceneTree
const Well = preload("res://view/well_view.gd")
var shell
var checks := 0
var fails := 0

func check(ok: bool) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("Well FAIL ",checks)

func frame(tick: int, phase: String, stage: String, tether := 0, saved := 0, opened := false) -> PackedByteArray:
	var b: PackedByteArray = shell._u32(1,11)+shell._u32(2,7)+shell._u32(3,tick)
	b.append_array(shell._str(4,"%s,18,118,0,0,false,610,335,610,335,1200,445,9" % phase))
	b.append_array(shell._str(5,"9,6,2,雷杖,0,60,980,407,3,0,0,0,0,0,0,0,0,%d" % tether))
	b.append_array(shell._str(8,"%s,%d,%s" % [stage,saved,str(opened)]))
	var rows := ["1,seal,480,178,38,%d" % int(not opened),"2,fire,795,190,38,0","3,fire,795,480,38,0","4,cocoon,1040,335,35,0","5,wall,339,435,30,1"]
	for i in 5:
		b.append_array(shell._str(10+i,rows[i]))
	return b

func _initialize() -> void:
	test.call_deferred()

func test() -> void:
	shell = preload("res://scenes/Main.tscn").instantiate()
	root.add_child(shell)
	shell.set_process(false)
	shell.live_scene = 11
	shell.live_cid = 9
	shell.road_enabled = true
	shell.results_enabled = true
	shell._on_frame(0x518a,frame(1,"thread","open"))
	check(shell.road.room==0)
	shell.well_enabled = true
	shell._on_frame(0x518a,frame(2,"weave","open",41))
	check(shell.road.room==0)
	shell._on_frame(0x518a,frame(2,"weave","open",40))
	check(shell.road.in_well and shell.road_view.state.Players[0].Tether==40)
	check(shell.road_view.hint.contains("火盆"))
	await process_frame
	shell._on_frame(0x518a,frame(3,"front","drag"))
	shell._on_frame(0x518a,frame(4,"drag","drag",0,0,true))
	shell._on_frame(0x518a,frame(5,"echo","echo",0,0))
	check(shell.road.tick==2)
	shell._on_frame(0x518a,frame(6,"drag","drag"))
	check(shell.road_view.hint.contains("E"))
	await process_frame
	shell._on_frame(0x518a,frame(7,"front","echo",0,1))
	check(shell.road_view.state.Well.Rescue==1)
	await process_frame
	shell._on_frame(0x518a,frame(8,"echo","echo",0,1))
	check(Well.exit_text(shell.road_view.state,0).contains("营地"))
	await create_timer(0.12).timeout
	check(not shell.road_view.state.Well.Open and shell.road.tick==8)
	shell._on_frame(0x518a,frame(9,"stun","echo",0,1,true))
	check(Well.exit_text(shell.road_view.state,0).contains("侧门"))
	check(Well.exit_text(shell.road_view.state,1).contains("重试"))
	var header: PackedByteArray = shell._u32(1,11)+shell._u32(2,7)+shell._u8(3,28)
	shell._on_frame(0x518c,header+shell._u8(4,2)+shell._u8(5,2)+shell._u8(6,0))
	check(shell.road_result.flags==0)
	shell._on_frame(0x518c,header+shell._u8(4,0)+shell._u8(5,0)+shell._u8(6,0))
	check(shell.road_result.flags==28 and shell.road_result.short_tool()=="")
	await process_frame
	shell._on_frame(0x518b,shell._u32(1,11)+shell._u32(2,7)+shell._u32(3,3))
	check(not shell.road.in_well and shell.road.room==0)
	shell.queue_free()
	await process_frame
	print("Well checks=%d fails=%d" % [checks,fails])
	quit(1 if fails else 0)
