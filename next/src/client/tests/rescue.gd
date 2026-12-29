extends SceneTree
var shell
var failures := 0

func _initialize() -> void:
	verify.call_deferred()

func check(value: bool,what: String) -> void:
	if not value:
		failures += 1
		push_error("救援校验失败  "+what)

func frame(rev: int,phase: int,where: Vector2i,guards: int,seconds:=0) -> PackedByteArray:
	var body := PackedByteArray()
	var values := [shell.live_scene,rev,1000]
	for i in 3:
		values.append_array([phase,where.x,where.y,guards,340+i*4,0])
	values.append_array([seconds,seconds,seconds])
	for i in values.size():
		body += shell._u32(i+1,values[i])
	return body

func button_text() -> String:
	var sheet := Control.new()
	root.add_child(sheet)
	check(shell.rescue.flat(shell,sheet,42)==88,"任务入口间距")
	var text: String = sheet.get_child(0).text
	sheet.free()
	return text

func verify() -> void:
	shell = preload("res://scenes/Main.tscn").instantiate()
	root.add_child(shell)
	shell.set_process(false)
	shell.live_cid = 7
	shell.live_scene = 123
	shell.live_job = 1
	var q = shell.rescue
	var c = shell.map_view
	c.set_online(true)
	q.owner = shell.live_cid
	var site := Vector2i(23,20)
	var initial := frame(1,1,site,4)
	for bad in [initial.slice(0,59),frame(1,5,site,4),frame(1,5,site,4,301),frame(1,2,site,4,1),frame(1,1,Vector2i(0,20),4),frame(1,3,site,1)]:
		check(not q.apply(shell,bad),"拒绝错误数据")
	for id in range(1,4):
		var base := id*8
		c.open_at(q.TOWNS[id],Vector2i(46,32))
		var moving := frame(base,1,site,4)
		shell._on_frame(0x5192,moving)
		check(q.city==id and button_text().contains(q.PATIENTS[id]),"城内营救路线")
		check(not q.is_here(c),"囚车未回城")
		check(not q.apply(shell,frame(base,1,site+Vector2i.LEFT,4)),"同版本禁止偏移")
		check(not q.apply(shell,initial),"进度不回退")
		c.open_at(q.FIELDS[id],Vector2i(8,32))
		shell._on_frame(0x5192,frame(base+1,1,site+Vector2i.UP,4))
		check(q.site==site+Vector2i.UP and q.is_here(c) and not q.near(shell),"囚车移动")
		c.here = q.approach()
		shell._on_frame(0x5192,frame(base+2,2,q.site,3))
		await process_frame
		check(q.near(shell) and button_text().contains("攻击押送怪"),"近身截车")
		shell.floor_id = 1
		check(not q.near(shell),"不同高度")
		shell.floor_id = 0
		shell.live_scene += 1
		check(not q.apply(shell,moving),"旧场景")
		var edge := Vector2i(23,3)
		shell._on_frame(0x5192,frame(base+3,5,edge,4,300))
		check(q.is_here(c) and q.active(id) and button_text().contains("5:00"),"传送阵开启")
		c.here = q.approach()
		shell._on_frame(0x5192,frame(base+4,5,edge,1,1))
		check(q.near(shell) and q.status(id).contains("0:01"),"最后一秒仍可营救")
		var home := frame(base+5,3,Vector2i(45,32),0)
		shell._on_frame(0x5192,home)
		check(not q.is_here(c),"移除囚车")
		c.open_at(q.TOWNS[id],Vector2i(46,32))
		check(q.is_here(c) and not q.near(shell),"被救者已回城")
		shell._on_frame(0x5192,frame(base+6,4,Vector2i.ZERO,0))
		check(not q.is_here(c) and button_text().contains("结束"),"逃脱")
	shell._reset_commissions()
	check(q.rev==-1 and q.cars.is_empty() and q.owner==0,"切换角色清理")
	shell.queue_free()
	await process_frame
	print("Rescue client failures=",failures)
	quit(1 if failures else 0)
