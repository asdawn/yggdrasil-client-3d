extends SceneTree
var c
var checks := 0
var fails := 0

func check(ok: bool) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("Party FAIL ",checks)

func entity(cid: int, visible: bool, x: int) -> PackedByteArray:
	# Two different characters can share the low 32 bits of a display EID.
	return c._u32(1,5)+c._u32(7,257)+c._u8(8,int(visible))+c._str(10,"旅人%d" % cid)+c._u16(11,x*4+2)+c._u16(12,130)+c._q(16,cid)

func note(who: int, rev: int, state: int) -> PackedByteArray:
	return c._u32(1,5)+c._q(7,who)+c._q(9,42)+c._q(11,rev)+c._str(13,"队员%d" % who)+c._u8(14,int(who==1))+c._u8(16,state)

func pending(tick: int, extra: String) -> PackedByteArray:
	var b: PackedByteArray = c._u32(1,5)+c._u32(2,1)+c._u32(3,tick)
	b.append_array(c._str(4,"aim,40,240,2,0,false,145,335,145,335,1199,162,1"))
	b.append_array(c._str(5,"1,3,1,巨剑,8,52,305,308,3,0,0,0,0,0,0,0,0"))
	b.append_array(c._str(9,extra))
	var rows := ["1,gate,1035,185,39,1","2,cart,1035,335,39,2","3,gate,1035,485,39,1","4,wall,425,155,26,1","5,wall,425,515,26,1"]
	for i in 5:
		b.append_array(c._str(10+i,rows[i]))
	return b

func _initialize() -> void:
	verify.call_deferred()

func verify() -> void:
	c = preload("res://scenes/Main.tscn").instantiate()
	root.add_child(c)
	c.set_process(false)
	c.live_scene = 5
	c.live_cid = 1
	c.road_enabled = true
	c._on_frame(c.Road.VIEW,pending(1,"3,399"))
	check(c.road.room==0)
	c.formation.enabled = true
	c._sync_map()
	var ev := InputEventKey.new()
	ev.keycode = KEY_P
	ev.pressed = true
	root.gui_release_focus()
	c._unhandled_input(ev)
	check(c.party_bar.visible and c.party_btn.visible)
	var peer := 1<<48 | 9
	c._on_frame(c.MSG_ENTITY,entity(peer,true,23))
	c._on_frame(c.MSG_ENTITY,entity(peer,true,24))
	check(c.people_rows.size()==1 and c.people_rows[0].x==24)
	check(c.map_view.peer_position(c.people_rows[0])==Vector2(23,32))
	c.map_view.advance(2)
	c.map_view.interpolate(0.5)
	check(c.map_view.peer_position(c.people_rows[0])==Vector2(23.5,32))
	c._on_frame(c.MSG_ENTITY,entity(9,true,26))
	check(c.people_rows.size()==2)
	c._on_frame(c.MSG_ENTITY,entity(9,false,0))
	check(c.formation.target()==peer)
	c._on_frame(c.MSG_MEMBER,note(1,1,1))
	c._on_frame(c.MSG_MEMBER,note(peer,1,2))
	check(c.party_id==42 and c.invite_party==0 and c.party_btn.text=="邀请")
	c._on_frame(c.MSG_MEMBER,note(1,2,1))
	c._on_frame(c.MSG_MEMBER,note(peer,2,1))
	c._on_frame(c.MSG_MEMBER,note(peer,2,1))
	check(c.formation.members.size()==2 and c.formation.target()==0)
	c._on_frame(c.MSG_MEMBER,note(1,3,1))
	c._on_frame(c.MSG_MEMBER,note(peer,3,3))
	c._on_frame(c.MSG_MEMBER,note(peer,2,1))
	check(c.formation.members.size()==1)
	c._on_frame(c.MSG_MEMBER,note(1,4,0))
	check(c.party_id==0 and c.formation.members.is_empty())
	c._on_frame(c.MSG_MEMBER,note(1,5,2))
	check(c.invite_party==42 and c.party_btn.text=="入队" and c.party_bar.visible)
	c._on_frame(c.Road.VIEW,pending(2,"4,398"))
	c._on_frame(c.Road.VIEW,pending(3,"3,396"))
	check(c.road.room==0)
	c._on_frame(c.Road.VIEW,pending(4,"3,396"))
	check(c.road.room==1 and c.road_view.state.Waiting==3)
	ev.keycode = KEY_SPACE
	c._input(ev)
	check(c.road.mask==0 and c.road.seq==0)
	await process_frame
	c._drop_link("")
	check(c.formation.members.is_empty() and c.invite_party==0 and c.party_id==0)
	c.queue_free()
	await process_frame
	print("Party checks=%d fails=%d" % [checks,fails])
	quit(1 if fails else 0)
