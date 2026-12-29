extends SceneTree
## Replay public chart frames through the same 2D shell as live sessions.
var shell
var failures := 0

func _initialize() -> void:
	verify.call_deferred()

func check(value: bool,what: String) -> void:
	if not value:
		failures += 1
		push_error("藏宝图校验失败  "+what)

func frame(rev: int,city: int,stage: int,where: Vector2i,done: int,action:=0,status:=0) -> PackedByteArray:
	var body := PackedByteArray()
	var values := [shell.live_scene,rev,city,stage,where.x,where.y,done,action,status]
	for i in values.size():
		body += shell._u32(i+1,values[i])
	return body

func button_text() -> String:
	var sheet := Control.new()
	root.add_child(sheet)
	check(shell.treasure.flat(shell,sheet,42)==88,"任务入口间距")
	var caption: String = sheet.get_child(0).text
	sheet.free()
	return caption

func verify() -> void:
	shell = preload("res://scenes/Main.tscn").instantiate()
	root.add_child(shell)
	shell.set_process(false)
	shell.live_cid = 7
	shell.live_scene = 123
	shell.live_job = 1
	var q = shell.treasure
	var c = shell.map_view
	c.set_online(true)
	q.owner = shell.live_cid
	var initial := frame(0,0,0,Vector2i.ZERO,0)
	check(not q.apply(shell,initial.slice(0,53)),"错误长度")
	shell._on_frame(0x5193,initial)
	check(q.rev==0 and shell.field_mouse.treasure==q,"初始同步")
	var done := 0
	for id in range(1,4):
		var base := (id-1)*3
		var stone := Vector2i(14+id,32)
		var chest := Vector2i(9+id,45)
		c.open_at(q.TOWNS[id],Vector2i(46,32))
		check(button_text().contains("领取藏宝图"),"看板领取")
		var scroll := frame(base+1,id,1,stone,done,1)
		shell._on_frame(0x5193,scroll)
		check(q.site==stone and not q.is_here(c),"城内不显示目标")
		check(not q.apply(shell,frame(base+1,id,1,chest,done)),"同版不可变更目标")
		c.open_at(q.FIELDS[id],Vector2i(8,32))
		check(q.is_here(c) and button_text().contains("前往寻迹石碑"),"前往石碑")
		c.here = q.approach()
		check(button_text().contains("拓印碑文"),"拓印碑文")
		shell._on_frame(0x5193,frame(base+2,id,2,chest,done,2))
		check(not q.apply(shell,scroll),"过期进度")
		check(q.site==chest and not q.near(shell),"改为宝箱位置")
		c.here = q.approach()
		shell._on_frame(0x5193,frame(base+2,id,2,chest,done,3,6))
		check(button_text().contains("开启宝箱") and q.site==chest,"空间不足允许重试")
		done |= 1<<(id-1)
		shell._on_frame(0x5193,frame(base+3,0,0,Vector2i.ZERO,done,3))
		check(q.done==done and q.stage==0 and not q.is_here(c),"开箱完成")
	check(button_text().contains("全部完成"),"三城完成")
	shell._reset_commissions()
	check(q.owner==0 and q.rev==-1 and q.done==0,"换角清理")
	shell.queue_free()
	await process_frame
	print("Treasure client failures=",failures)
	quit(1 if failures else 0)
