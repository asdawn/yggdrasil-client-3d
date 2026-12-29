extends SceneTree

const Journal = preload("res://ui/expedition_journal.gd")
var shell
var checks := 0
var fails := 0

func check(ok: bool) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("Journal FAIL ",checks)

func frame(scene: int, owned: int, slot: int, sites: int, win:=false) -> PackedByteArray:
	var body: PackedByteArray = shell._u32(1,scene)+shell._u8(2,owned)+shell._u8(3,slot)+shell._u8(4,sites)
	body += shell._u32(5,1)+shell._q(6,15)+shell._u32(8,500)
	if win:
		body += shell._u32(9,0)+shell._u32(10,1)+shell._u32(11,0)
	for i in 8:
		body += shell._str(12+i,"饰物%d|裂斩 +5，硬直 +0.20 秒" % i)
	return body

func _initialize() -> void:
	verify.call_deferred()

func verify() -> void:
	shell = preload("res://scenes/Main.tscn").instantiate()
	root.add_child(shell)
	shell.set_process(false)
	shell.live_cid = 4
	shell.live_scene = 5
	shell.live_job = 1
	shell.road_enabled = true
	shell.results_enabled = true
	var c = shell.map_view
	c.set_online(true)
	c.open_at("royalia",Vector2i(48,28))
	var j = c.journal
	shell._on_frame(Journal.VIEW,frame(5,7,1,1))
	check(j.names.is_empty())
	shell.journal_enabled = true
	for bad in [frame(4,7,1,1),frame(5,0,3,0),frame(5,1,9,0),frame(5,255,0,16),frame(5,7,1,0).slice(0,76)]:
		check(not j.apply(shell,bad))
	check(j.names.is_empty())
	shell._on_frame(Journal.VIEW,frame(5,7,2,1,true))
	check(j.owned==7 and j.relic==2 and j.sites==1 and j.pending==1 and j.rev==15)
	check(j.receipt.contains("反制 1") and j.receipt.contains("待领柜") and j.shared())
	check(not j.apply(shell,frame(5,1,0,0)))
	check(j.key(shell,KEY_I) and j.opened)
	check(j.key(shell,KEY_8) and j.message.contains("尚未取得") and j.relic==2)
	await process_frame
	check(j.key(shell,KEY_ESCAPE) and not j.opened)
	for i in 4:
		var pos: Vector2i = j.POINTS[i]
		c.open_at("cave" if i==3 else "grassland",pos)
		shell._sync_map()
		check(j.zone(c)==i and j.near(c,i) and c.walkable(pos.x,pos.y))
		await process_frame
		c.chart.key(shell,KEY_M)
		await process_frame
		check(c.chart.opened and j.key(shell,KEY_I) and not c.chart.opened)
		check(j.key(shell,KEY_1) and j.message.contains("营地"))
		j.key(shell,KEY_ESCAPE)
	c.open_at("grassland",Vector2i(8,32))
	shell._sync_map()
	check(shell.status_lbl.text.contains("借道"))
	shell._reset_result()
	check(c.journal.names.is_empty() and not c.journal.shared() and shell.road_result.receipt=="")
	shell.queue_free()
	await process_frame
	print("Journal checks=%d fails=%d" % [checks,fails])
	quit(1 if fails else 0)
