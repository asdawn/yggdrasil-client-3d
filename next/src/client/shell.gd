extends Control

## M0 壳：1280×720，名册进出。帧头 7 字节，体为 TLV。

const NEXT_WIRE := 2
const DEFAULT_PORT := 54321
const DEFAULT_SERVER := "127.0.0.1:%d" % DEFAULT_PORT
const MSG_MOBS := 0x5189
const MSG_RESPAWN := 0x5194
const RESPAWN_BITS := (1 << 30) | (1 << 16)
var respawn_enabled:=false
const Road = preload("res://net/road_session.gd")
const RoadResult = preload("res://ui/road_result.gd")
const Journal = preload("res://ui/expedition_journal.gd")
var journal_enabled := false
var bell_enabled := false
const Bell = preload("res://ui/bell.gd")
const TRAINING_BIT := 1 << 25
const SIZED_BITS := (1 << 5) | (1 << 29)
const CAPS := SIZED_BITS | RESPAWN_BITS | (1 << 28) | (1 << 15) | (1 << 27) | (1 << 26) | TRAINING_BIT | Bell.BIT | Road.TECH_BIT | Journal.BIT | 383 | Road.BIT | RoadResult.BIT | Road.WELL_BIT | preload("res://ui/formation.gd").BIT | preload("res://view/field_tactics.gd").BIT # 15 再加移动、物品、委托和附近聊天
const MSG_HELLO := 0x0001
const MSG_PING := 0x0002
const MSG_WELCOME := 0x0081
const MSG_PONG := 0x0082
const MSG_REG := 0x0003
const MSG_LOGIN := 0x0004
const MSG_AUTH_OK := 0x0083
const MSG_ERROR := 0x8001
const MSG_REDIRECT := 0x8005
const MSG_CAPS := 0x5001
const MSG_READY := 0x5081
const MSG_ROSTER := 0x5002
const MSG_PERSON := 0x5082
const MSG_CREATE := 0x5003
const MSG_SELECT := 0x5004
const MSG_LEAVE := 0x5005
const MSG_PRESENCE := 0x5083
const MSG_RECEIPT := 0x5084
const MSG_REJECT := 0x5085
const MSG_MOVE := 0x5104
const MSG_ACTION := 0x5105
const MSG_INTERACT := 0x5109
const MSG_STATS := 0x5101
const MSG_CAST := 0x5185
const MSG_HIT := 0x5186
const MSG_AXES := 0x5181
const MSG_ITEM := 0x5201
const MSG_PRICE := 0x5204
const MSG_DIRECT_SALE := 0x5206
const MSG_CONFIRM := 0x5205
const MSG_QUOTE := 0x5284
const MSG_COST := 0x5287
const MSG_CELL := 0x5281
const MSG_SELF := 0x508b
const MSG_BEGIN := 0x5088
const MSG_END := 0x5089
const MSG_SCENE := 0x508a
const MSG_ENTITY := 0x508c
const MSG_OBJECTIVE := 0x5381
const MSG_PARTY := 0x5302
const MSG_MEMBER := 0x5382
const MSG_CHAT := 0x5401
const MSG_TEXT := 0x5483

var road := Road.new()
var field_mouse := preload("res://ui/field_mouse.gd").new()
var rescue := preload("res://ui/rescue.gd").new()
var treasure := preload("res://ui/treasure.gd").new()
var commission_map := ""
var road_mouse := preload("res://ui/road_mouse.gd").new()
var road_view := preload("res://view/road_view.gd").new()
var well_enabled := false
var road_enabled := false
var results_enabled := false
var road_result := RoadResult.new()
var road_focused := true
var tcp := StreamPeerTCP.new()
var inbox := PackedByteArray()
var seq := 0
var phase := "idle"
var roster: Array = []
var live_job := 1
var live_sex := 1
var floor_id := 0
var terrain_digest := ""
var live_cid := 0
var live_scene := 0
var move_origin := 0
var action_seq := 0
var duty_count := 0
var duty_need := 1
var hp := 0
var max_hp := 0
var mp := 0
var max_mp := 0
var wallet_rev := 1
var coins := 0
var req_n := 0
var quote_id := 0
var quote_rev := 0
var quote_total := 0
const Pages = preload("res://ui/field_pages.gd")
var guard_enabled := false
var feather_enabled := false
var starter_supplies := false
var harmony_enabled := false
var guard_exchange_enabled := false
var pattern_enabled := false
const SMITH_PAGES := ["林羽披风","卫队锻造","创造宝石合成","纹片配方","图样换碎片"]
var guard_forge
var mentor_enabled := false
var char_rev := 0
const PackGrid = preload("res://ui/pack_grid.gd")
var sized_capable := false
var sized_ops := 0
var sized_bag := false
var bag_layout: PackGrid
var mentor
var trade_kind := 0
var trade_object := 0
var trade_sale: Dictionary={}
var trade_sale_rev:=0
var trade_item := ""
var trade_label: Label
var trade_button: Button
var trade_qty_label: Label
var trade_steps := {}
var trade_qty := 1
var trade_cap := 1
var trade_req := 0
var trade_commit := 0
var trade_done := 0
var quick_sale_req:=0
var trade_wallet := 0
var trade_deadline := 0
var trade_wear := ""
var camp_returns := 0
var swing_note := ""
var session_token := ""
var roster_received := false
var auth_error := 0
var resume_cid := 0
var session_host := ""
var session_login := ""
var rejoin := 0
var retry_at := 0
var enter_cid := 0
var enter_took := false
var wait_create := false
var ping_acc := 0.0
var connect_until := 0
var cells: Array = []
var locker_total := 0
var people_rows: Array = []
var collecting_people := false
var party_id := 0
var formation := preload("res://ui/formation.gd").new()
var invite_party := 0
var main_tpl := 0
var main_iid := 0
var bag_slot := -1
var pending := ""

var host_edit: LineEdit
var login_edit: LineEdit
var pass_edit: LineEdit
var name_edit: LineEdit
var job_pick: OptionButton
var scale_pick: OptionButton
var log_box: RichTextLabel
var roster_list: ItemList
const Entrance = preload("res://ui/entrance.gd")
var entrance := Entrance.new()
var leave_button: Button
var created_cid := 0
var status_lbl: Label
var board: Control
var bar: ColorRect
var hp_orb: ColorRect
var mp_orb: ColorRect
var exp_bar: ColorRect
var attack_pad: ColorRect
var lens_pad: ColorRect
var potions: Array = []
var slots: Array = []
var menu_btns: Array = []
var focus_stack: Array = []
var panel_host: Control
var ui_u := 1.0
var in_city := true
var party_bar: ColorRect
var target_bar: ColorRect
var map_chip := preload("res://ui/minimap.gd").new()
var chat_box: ColorRect
var chat_edit: LineEdit
var party_btn: Button
var party_lbl: Label
const Satchel = preload("res://ui/satchel.gd")
const Hud = preload("res://ui/field_hud.gd")
var overlay := preload("res://ui/field_overlay.gd").new()
var hud := Hud.new()
var system_menu := Hud.SystemPanel.new()
var system_button := Button.new()
var satchel: Satchel
var vault: Satchel
var pickup_box: ColorRect
var world_mark: ColorRect
var map_view
var show_roster := false
var cam_cell := Vector2(20, 30)
var free_points := 0
signal promoted(level: int)
signal scroll_requested(item:Dictionary)
var field_options:=0
var market_rows:=[]
var market_stamp:=0
var market_until:=0
var market_scene:=0
var market_title:=""
var market_req:=0
var market_buying:=false

func request_market(books_only:=false) -> void:
	if not field_options&64 or not live_scene or not sized_bag:
		return
	market_title="魔法书店" if books_only else {"royalia":"黑市商人","arcana":"宝石商人"}.get(map_view.map_key,"")
	if market_title.is_empty():
		return
	while not focus_stack.is_empty():
		_pop_panel()
	market_scene=live_scene
	market_req=Time.get_ticks_msec()+5000
	market_buying=false
	market_rows.clear()
	_move_item(24,0,0,0,0)

func market_receive(body:PackedByteArray) -> void:
	if _u32_of(body,1)!=live_scene or market_scene!=live_scene or market_req<Time.get_ticks_msec():
		return
	var start:=_u8_of(body,5)
	var total:=_u8_of(body,6)
	if not start:
		market_rows.clear()
		market_stamp=_q_of(body,2)
		market_until=Time.get_ticks_msec()+1000*_u16_of(body,4)
	if start!=market_rows.size() or market_stamp!=_q_of(body,2):
		return
	for index in range(start,mini(start+18,total)):
		var parts:=_str_of(body,10+index-start).split(",")
		if parts.size()!=7:
			return
		market_rows.append({"index":index,"tpl":int(parts[0]),"cost":int(parts[1]),"grade":int(parts[2]),"plus":int(parts[3]),"input":int(parts[4]),"book":int(parts[5]),"bless":int(parts[6])})
	if market_rows.size()==total:
		market_req=0
		_push_panel("背包")
		_push_panel(market_title)

## Optional 3D presentation consumes the same confirmed packets as the 2D view.
var spatial_feedback := false
signal basic_started(eid: int)
signal basic_deferred(eid: int, seq: int, delay_ms: int)
signal field_action(target_id: int, skill_id: int, windup: float, cast: PackedByteArray)
signal range_rejected(request: int)
signal field_area(cast: PackedByteArray)
signal health_changed(before: int, after: int)
signal equipment_ready
signal ember_confirmed(target_id: int, damage: int)
signal hit_confirmed(target_id: int, damage: int, critical: bool, skill: int, seq: int)
var live_level := 1
var live_rank := 0
var live_xp := 0
var next_xp := 0
var mastery := [0, 0, 0]
var stat_growth: Label
var skill_training: Label
var job_training: Label
var job_training_enabled:=false
var offhand_enabled:=false
var accessories_enabled:=false
var field_sales_enabled:=false
var guard_salvage_enabled:=false
var field_slow_enabled:=false
var hero_step_enabled:=false
var hero_return_enabled:=false
var hero_parry_enabled:=false
var weapon_reach_enabled:=false
var stat_invested := [0, 0, 0, 0]
var stat_draft := [0, 0, 0, 0]
var stat_now := [0, 0, 0, 0]
var stat_labels: Array = []
var stat_combat
var combat_attack := 0
var combat_armour := 0
var live_legend:=0
var legend_ready:=0
var down_end:=0
var gear_values:=[0,0,0,0,0,0,0,0]
var combat_luck := 0
var combat_crit := -1
var combat_raw := 0
var combat_axis := 0
var combat_percent := 100
var can_convert_bag := false
var converting_cid:=0
var draft_status: Label
var quote_label: Label
var held_keys := {}
var input_log := PackedStringArray()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	road_view.sound = map_view.sound
	road_view.online = true
	road_view.mouse_controls = road_mouse
	map_view.field_mouse = field_mouse
	map_view.rescue = rescue
	field_mouse.treasure = treasure
	road_view.result = road_result
	road_view.visible = false
	road_view.z_index = 1000
	add_child(road_view)


var path_open := false
var map_tick := 0
var map_acc := 0.0
const DIRECTIONS := {KEY_LEFT:Vector2i.LEFT,KEY_RIGHT:Vector2i.RIGHT,KEY_UP:Vector2i.DOWN,KEY_DOWN:Vector2i.UP}
var held_direction := 0
var held_target := Vector2i.ZERO


func _process(delta: float) -> void:
	if invite_party and formation.expire_invite(self):
		field_mouse.notice("入队邀请已过期")
	if quote_id and trade_deadline and Time.get_ticks_msec()>=trade_deadline:
		_trade_error("报价已过期，请重新选取物品。")
	# A delayed frame can outlast the predicted weapon interval. Read the
	# pending combat receipt before step() can replace its action sequence.
	_poll_server(delta)
	if map_view != null and road.room == 0 and live_cid:
		field_mouse.step(self)
		if path_open!=map_view.journal.shared():
			path_open = not path_open
			_sync_map()
		# Discard old visual debt after suspension. Simulation lives on the server.
		map_acc = minf(0.1,map_acc+delta)
		var stepped := 0
		while map_acc >= 0.05 and stepped < 2:
			map_acc -= 0.05
			stepped += 1
			map_tick += 1
			map_view.advance(map_tick)
			map_chip.queue_redraw()
		map_view.interpolate(map_acc/0.05)

func _poll_server(delta: float) -> void:
	if tcp.get_status() == StreamPeerTCP.STATUS_CONNECTED and phase == "roster":
		ping_acc += delta
		if ping_acc >= 5.0:
			ping_acc = 0.0
			_send(MSG_PING, _u32(1, Time.get_ticks_msec()))
	if retry_at and Time.get_ticks_msec() >= retry_at:
		retry_at = 0
		if phase == "idle" and session_host == host_edit.text and session_login == login_edit.text:
			pending = "resume"
			_ensure()
		else:
			rejoin = 0
	if phase in ["reconnecting","hello","auth"] and Time.get_ticks_msec()>connect_until:
		_drop_link("连接超时，请检查服务器地址。")
		return
	if tcp.get_status() == StreamPeerTCP.STATUS_NONE:
		if (live_cid and session_token!="") or road.room != 0 or phase in ["reconnecting","hello","auth"]:
			_lost_connection()
		return
	tcp.poll()
	var link := tcp.get_status()
	if link == StreamPeerTCP.STATUS_CONNECTED:
		if phase == "reconnecting":
			phase = "hello"
			_send(MSG_HELLO, _u16(1, NEXT_WIRE))
		var avail := tcp.get_available_bytes()
		if avail > 0:
			var chunk := tcp.get_data(avail)
			if chunk[0] == OK:
				inbox.append_array(chunk[1])
				_drain()
	elif link != StreamPeerTCP.STATUS_CONNECTING and phase != "idle":
		_lost_connection()


func _lost_connection() -> void:
	var seat := live_cid if not road.room or (not road.quiet and not road_view.state.get("Done",false)) else 0
	_drop_link("连接中断。请再点登录。" if not seat else "正在重连。失败时请登录原角色。")
	if seat and session_token != "":
		rejoin = seat
		retry_at = Time.get_ticks_msec() + 500


func _build() -> void:
	var face := SystemFont.new()
	face.font_names = PackedStringArray(["Noto Sans CJK SC","Microsoft YaHei","PingFang SC"])
	theme = Theme.new()
	theme.default_font = face
	if board != null:
		return
	var bg := ColorRect.new()
	bg.color = Color8(18, 16, 14)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	board = Control.new()
	board.name = "board"
	board.clip_contents = true
	add_child(board)
	map_view = load("res://map_view.gd").new()
	map_view.name = "world_layer"
	map_view.position = Vector2.ZERO
	map_view.size = Vector2(1280, 720)
	board.add_child(map_view)
	map_view.open_at("royalia", Vector2i(20, 30))
	cam_cell = Vector2(map_view.here)
	status_lbl = Label.new()
	status_lbl.text = "迈锡尼 · 名册"
	status_lbl.clip_text = true
	status_lbl.add_theme_color_override("font_color",Color("ffedd0"))
	status_lbl.add_theme_font_size_override("font_size",16)
	_add(status_lbl)
	scale_pick = OptionButton.new()
	scale_pick.name = "ui_scale"
	scale_pick.add_item("90%", 90)
	scale_pick.add_item("100%", 100)
	scale_pick.add_item("110%", 110)
	scale_pick.add_item("125%", 125)
	scale_pick.select(1)
	scale_pick.item_selected.connect(_on_scale)
	_add(scale_pick)
	leave_button = Button.new()
	leave_button.text = "返回选角"
	leave_button.pressed.connect(_on_leave)
	Hud.style(leave_button)
	_add(leave_button)
	log_box = RichTextLabel.new()
	log_box.visible = false
	log_box.bbcode_enabled = true
	log_box.scroll_following = true
	log_box.add_theme_color_override("default_color", Color8(245, 203, 98))
	_add(log_box)
	_chrome()
	_bottom_bar()
	bar.add_child(hud)
	hud.setup(self)
	system_menu.setup(board,["角色","背包","技能","任务","更多","声音","界面缩放","返回选角","继续游戏"],system_action)
	system_button.text = "Esc"
	system_button.tooltip_text = "系统菜单"
	system_button.focus_mode = Control.FOCUS_NONE
	system_button.pressed.connect(toggle_system)
	Hud.style(system_button)
	_add(system_button)
	overlay.field = map_view
	overlay.shell = self
	overlay.visible = false
	overlay.z_index = 700
	overlay.size = Vector2(1280,720)
	_add(overlay)
	_add(entrance)
	entrance.setup(self)
	_apply_scale(100)
	_sync_map()


func _add(node: Node) -> void:
	board.add_child(node)


func _on_scale(index: int) -> void:
	_apply_scale(scale_pick.get_item_id(index))


func _apply_scale(percent: int) -> void:
	ui_u = percent / 100.0
	board.scale = Vector2.ONE
	_layout()


func _layout() -> void:
	# 设计画布固定 1280×720。u 只绕各组锚点缩放界面，不把整板放大。
	var logical := Vector2(1280, 720)
	board.size = logical
	status_lbl.position = Vector2(18,10)
	status_lbl.size = Vector2(977,28)
	leave_button.position = Vector2(1004,7)
	leave_button.size = Vector2(115,34)
	scale_pick.position = Vector2(1135,7)
	scale_pick.size = Vector2(125,34)
	_place_bar(720.0 - 112.0 * ui_u)


func _around(anchor: Vector2, local_pos: Vector2, local_size: Vector2) -> Rect2:
	return Rect2(anchor + ui_u * (local_pos - anchor), local_size * ui_u)


func _chrome() -> void:
	world_mark = _swatch("world_mark", Color8(90, 140, 90))
	party_bar = _swatch("party_bar", Color8(36, 40, 48))
	target_bar = _swatch("target_bar", Color8(64, 42, 36))
	map_chip.setup(self)
	_add(map_chip)
	chat_box = _swatch("chat_box", Color8(24, 28, 32))
	chat_edit = LineEdit.new()
	chat_edit.name = "chat_edit"
	chat_edit.placeholder_text = "附近"
	chat_edit.visible = false
	chat_edit.text_submitted.connect(_send_chat)
	chat_box.add_child(chat_edit)
	party_btn = Button.new()
	party_btn.name = "party_btn"
	party_btn.text = "建队"
	party_btn.visible = false
	party_btn.pressed.connect(_on_party)
	party_bar.add_child(party_btn)
	party_lbl = Label.new()
	party_lbl.name = "party_lbl"
	party_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	party_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	party_bar.add_child(party_lbl)
	formation.bind(self)
	pickup_box = _swatch("pickup_box", Color8(42, 36, 24))


func _bottom_bar() -> void:
	bar = ColorRect.new()
	bar.name = "bottom_bar"
	bar.color = Color8(28, 24, 20)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add(bar)
	_dress(bar, "art/ui/hud_bar.png")
	hp_orb = _swatch("hp_orb", Color8(140, 42, 36))
	mp_orb = _swatch("mp_orb", Color8(36, 72, 140))
	for i in 3:
		potions.append(_swatch("potion_%d" % [i + 1], Color8(92, 64, 36)))
	attack_pad = _swatch("attack", Color8(72, 64, 48))
	attack_pad.mouse_filter = Control.MOUSE_FILTER_STOP
	attack_pad.gui_input.connect(_on_attack)
	for i in 6:
		slots.append(_swatch("slot_%d" % [i + 1], Color8(48, 42, 36)))
	lens_pad = _swatch("lens", Color8(70, 78, 88))
	for title in ["角色", "背包", "技能", "更多"]:
		var btn := Button.new()
		btn.text = title
		btn.focus_mode = Control.FOCUS_ALL
		btn.pressed.connect(_on_menu.bind(title))
		Hud.style(btn)
		var font := btn.get_theme_font("font")
		var px := 14
		while px>9 and font.get_height(px)>30:
			px -= 1
		btn.add_theme_font_size_override("font_size",px)
		menu_btns.append(btn)
		_add(btn)
	exp_bar = _swatch("exp_bar", Color8(220, 190, 60))


func _swatch(node_name: String, color: Color) -> ColorRect:
	var box := ColorRect.new()
	box.name = node_name
	box.color = color
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add(box)
	_dress(box, _plate_for(node_name))
	return box


func _plate_for(node_name: String) -> String:
	if node_name == "hp_orb":
		return "art/ui/orb_hp.png"
	if node_name == "mp_orb":
		return "art/ui/orb_mp.png"
	if node_name.begins_with("potion_"):
		var which := {"potion_1": "art/icon/potion_hp.png", "potion_2": "art/icon/potion_mp.png", "potion_3": "art/icon/book.png"}
		return str(which.get(node_name, ""))
	if node_name == "attack" or node_name.begins_with("slot_") or node_name == "lens":
		return "art/ui/slot.png"
	return ""


func _dress(box: ColorRect, rel: String) -> void:
	if rel == "":
		return
	var tex: Texture2D = load("res://plates.gd").get_tex(rel)
	if tex == null:
		return
	box.color = Color(0, 0, 0, 0)
	var pic := TextureRect.new()
	pic.name = "plate"
	pic.texture = tex
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	box.add_child(pic)


func _place_box(node: Control, anchor: Vector2, local_pos: Vector2, local_size: Vector2) -> void:
	var r := _around(anchor, local_pos, local_size)
	node.position = r.position
	node.size = r.size


func _place_bar(bar_y: float) -> void:
	# U01 §3.1。血球锚在画布左下，蓝球锚在右下，中组锚 (640,720)。
	bar.position = Vector2(0, bar_y)
	bar.size = Vector2(1280, 112.0 * ui_u)
	var foot := Vector2(0, 720)
	var foot_r := Vector2(1280, 720)
	var mid := Vector2(640, 720)
	_place_box(hp_orb, foot, Vector2(16, 612), Vector2(96, 96))
	_place_box(mp_orb, foot_r, Vector2(1168, 612), Vector2(96, 96))
	for i in potions.size():
		_place_box(potions[i], mid, Vector2(253 + 54 * i, 644), Vector2(48, 48))
	_place_box(attack_pad, mid, Vector2(421, 644), Vector2(48, 48))
	for i in slots.size():
		_place_box(slots[i], mid, Vector2(481 + 54 * i, 644), Vector2(48, 48))
	_place_box(lens_pad, mid, Vector2(811, 644), Vector2(48, 48))
	for i in menu_btns.size():
		var btn := menu_btns[i] as Button
		btn.visible = false
		btn.clip_text = true
		_place_box(btn, mid, Vector2(871 + 40 * i, 650), Vector2(36, 36))
	_place_box(system_button,mid,Vector2(880,644),Vector2(60,48))
	exp_bar.position = Vector2(0, 720.0 - 8.0 * ui_u)
	exp_bar.size = Vector2(1280, 8.0 * ui_u)
	_place_box(party_bar, Vector2(0, 0), Vector2(12, 12), Vector2(248, 220))
	_place_box(target_bar, Vector2(640, 0), Vector2(420, 8), Vector2(440, 40))
	map_chip.scale = Vector2.ONE*ui_u
	map_chip.position = Vector2(1268-map_chip.size.x*ui_u,58)
	_place_box(chat_box, Vector2(0, 720), Vector2(12, 528), Vector2(360, 72))
	if chat_edit != null:
		chat_box.color = Color.TRANSPARENT
		chat_edit.position = Vector2(16,bar_y-43)-chat_box.position
		chat_edit.size = Vector2(208,35)
		chat_edit.visible = live_cid != 0
	if party_btn != null:
		party_btn.position = Vector2(8,8)
		party_btn.size = Vector2(76,28)
		party_btn.visible = live_cid!=0
		formation.refresh(self)
	_place_box(pickup_box, Vector2(1280, 720), Vector2(972, 528), Vector2(296, 72))
	var mark: Vector2 = load("res://view_math.gd").design_of(Vector2(21.5, 30.75), cam_cell)
	world_mark.position = mark
	world_mark.size = Vector2(8, 8)
	_place_panels()
	_gate_chrome()


func _gate_chrome() -> void:
	var playing := live_cid != 0
	entrance.visible = not playing
	if playing:
		hud.queue_redraw()
	else:
		entrance.refresh()
	if not playing or road.room:
		system_menu.hide()
	scale_pick.hide()
	leave_button.hide()
	for node in [map_view,status_lbl,system_button]:
		node.visible = playing
	for node in [target_bar, pickup_box]:
		if node != null:
			node.visible = false
	world_mark.visible = false # V01 坐标校验点
	for node in [chat_box, bar, exp_bar, hp_orb, mp_orb, attack_pad, lens_pad]:
		if node != null:
			node.visible = playing
	if party_bar != null:
		party_bar.visible = playing and formation.opened
	for n in potions:
		n.visible = playing
	for n in slots:
		n.visible = playing
	for btn in menu_btns:
		(btn as Button).visible = false


func toggle_system() -> void:
	if system_menu.visible:
		system_menu.hide()
		return
	if not focus_stack.is_empty():
		_pop_panel()
		return
	if not live_cid or road.room:
		return
	field_mouse.cancel()
	held_direction = 0
	system_menu.buttons["声音"].text = "声音   关" if map_view.sound.muted else "声音   开"
	system_menu.buttons["界面缩放"].text = "缩放   %d%%"%roundi(ui_u*100)
	system_menu.reveal(live_job)

func system_action(title: String) -> void:
	if title=="声音":
		map_view.sound.toggle()
		system_menu.buttons[title].text = "声音   关" if map_view.sound.muted else "声音   开"
		return
	if title=="界面缩放":
		scale_pick.select((scale_pick.selected+1)%scale_pick.item_count)
		_on_scale(scale_pick.selected)
		system_menu.buttons[title].text = "缩放   %d%%"%roundi(ui_u*100)
		return
	system_menu.hide()
	if title=="返回选角":
		_on_leave()
	elif title!="继续游戏":
		_on_menu(title)

func _on_menu(title: String) -> void:
	_push_panel(title)


func _at_vault() -> bool:
	return map_view.map_key in map_view.chart.CITIES and floor_id==0 and _cheb(map_view.here,Satchel.COUNTER)<=2 and hp>0

func _visit_vault() -> void:
	if not map_view.map_key in map_view.chart.CITIES:
		if is_instance_valid(satchel):
			satchel.feedback = "请回主城，在东侧仓库存取"
			satchel.queue_redraw()
		field_mouse.notice("请回主城，在东侧仓库存取")
		return
	while not focus_stack.is_empty():
		_pop_panel()
	map_view.bell.opened = false
	field_mouse.notice("前往东侧仓库")
	field_mouse.start(self,"vault",0,Satchel.COUNTER)

func _open_vault() -> void:
	if not _at_vault():
		return
	while not focus_stack.is_empty():
		_pop_panel()
	_push_panel("背包")
	_push_panel("仓库")

func _page_side(title: String) -> String:
	if title == "背包" or title == "行囊" or title == "更多":
		return "right"
	return "left"


func _push_panel(title: String) -> void:
	if title=="属性重配" and (not mentor_enabled or map_view.map_key!="royalia"):
		return
	if title=="卫队锻造" and (not guard_enabled or map_view.map_key!="royalia"):
		return
	if title=="林羽披风" and (not feather_enabled or live_job not in [1,2,3,4,5,90] or map_view.map_key!="royalia"):
		return
	if title=="创造宝石合成" and (not harmony_enabled or map_view.map_key!="royalia"):
		return
	if title=="图样换碎片" and (not guard_exchange_enabled or map_view.map_key!="royalia"):
		return
	if title=="纹片配方" and (not pattern_enabled or map_view.map_key!="royalia"):
		return
	# All smith recipes use the same quote channel. Do not leave an inactive
	# order listening behind another smith tab.
	if title in SMITH_PAGES:
		for panel in focus_stack:
			var other: String=panel.get_meta("title")
			if other in SMITH_PAGES and other!=title:
				if is_instance_valid(guard_forge) and guard_forge.stage==guard_forge.Stage.SETTLE:
					return
				_close_panel(panel)
				break
	field_mouse.cancel()
	if title=="仓库" and not _at_vault():
		return
	if is_instance_valid(vault) and title!="仓库":
		while not focus_stack.is_empty():
			_pop_panel()
	for old in focus_stack:
		if old.get_meta("title")==title:
			_raise_panel(old)
			return
	var panel := Panel.new()
	panel.name = "focus_%s" % title
	Hud.Bronze.crest(panel,title)
	panel.focus_mode = Control.FOCUS_ALL
	panel.set_meta("side", _page_side(title))
	panel.set_meta("title", title)
	var title_lbl := Label.new()
	title_lbl.text = {"角色":"人物   ·   C","背包":"物品   ·   V","商店":"道具店"}.get(title,title)
	title_lbl.add_theme_color_override("font_color",Hud.GOLD)
	title_lbl.add_theme_font_size_override("font_size",22)
	title_lbl.position = Vector2(50, 9)
	panel.add_child(title_lbl)
	var body := ScrollContainer.new()
	body.name = "body"
	panel.add_child(body)
	panel.set_meta("body", body)
	_fill_page(panel, title, body)
	var close := Button.new()
	close.text = "关闭"
	close.focus_mode = Control.FOCUS_ALL
	close.pressed.connect(_close_panel.bind(panel))
	panel.add_child(close)
	panel.set_meta("close", close)
	var tab := Button.new()
	tab.name = "tab_%s" % title
	tab.text = title
	tab.focus_mode = Control.FOCUS_ALL
	tab.visible = false
	tab.pressed.connect(_raise_panel.bind(panel))
	panel.set_meta("tab", tab)
	Hud.style(tab)
	for btn in panel.find_children("*","Button",true,false):
		Hud.style(btn)
	var host: Control = panel_host if is_instance_valid(panel_host) else board
	host.add_child(panel)
	host.add_child(tab)
	focus_stack.append(panel)
	_place_panels()
	if is_instance_valid(satchel):
		satchel.refresh()
	close.grab_focus()


func _latest_page(side: String) -> Control:
	for i in range(focus_stack.size() - 1, -1, -1):
		var panel := focus_stack[i] as Control
		if str(panel.get_meta("side")) == side:
			return panel
	return null


func _pages_dual() -> bool:
	# 3D 世界左右面板各 400u，最大缩放时仍可并排查看。
	return (in_city or is_instance_valid(panel_host)) and ui_u <= 1.25 and _latest_page("left") != null and _latest_page("right") != null


func _place_panels() -> void:
	var inset := Vector2(22,104) if is_instance_valid(panel_host) else Vector2.ZERO
	var local_h := (720.0 / ui_u - 112.0) if inset.y==0 else 536.0/ui_u
	var page_w := 400.0 * ui_u
	var show_left: Control = null
	var show_right: Control = null
	if _pages_dual():
		show_left = _latest_page("left")
		show_right = _latest_page("right")
	elif not focus_stack.is_empty():
		var top := focus_stack.back() as Control
		if str(top.get_meta("side")) == "left":
			show_left = top
		else:
			show_right = top
	map_chip.visible = live_cid!=0 and show_right==null and map_view.map_key in map_view.SIZE and not road.room
	var tab_y := {"left": 0.0, "right": 0.0}
	for panel in focus_stack:
		var side := str(panel.get_meta("side"))
		var tab := panel.get_meta("tab") as Button
		var shown: bool = (panel == show_left) or (panel == show_right)
		panel.visible = shown
		tab.visible = not shown
		if shown:
			var combined: bool=panel.has_meta("inventory") and panel.get_meta("inventory").show_rack()
			var height:=610.0/ui_u if combined else (640.0/ui_u if panel.get_meta("title") in ["角色","商店","武器店","装备店","黑市商人","宝石商人","魔法书店"] else local_h)
			panel.scale = Vector2(ui_u, ui_u)
			panel.size = Vector2(400, height)
			panel.position = Vector2(inset.x if side == "left" else 1280.0 - page_w - inset.x, 8.0 if combined or panel.get_meta("title") in ["角色","商店","武器店","装备店","黑市商人","宝石商人","魔法书店"] else inset.y)
			var body := panel.get_meta("body") as Control
			body.position = Vector2(0, 48)
			body.size = Vector2(400, local_h - 152)
			var close := panel.get_meta("close") as Button
			close.position = Vector2(16, local_h - 88)
			close.size = Vector2(120, 36)
			if panel.get_meta("title") in ["精灵符文","属性重配","技能","修理"] or panel.get_meta("title") in SMITH_PAGES:
				body.size.y = local_h-104
				close.position.y = local_h-48
			if panel.get_meta("title") in ["角色","商店","武器店","装备店","黑市商人","宝石商人","魔法书店"]:
				body.size.y=height-100
				close.position.y=height-46
			if panel.has_meta("inventory"):
				var grid: Control = panel.get_meta("inventory")
				body.size.y = height-(100 if combined else 116)
				close.position = Vector2(32,height-(48 if combined else 56))
				grid.layout_actions(close.position.y)
		else:
			var x := 0.0 if side == "left" else 1280.0 - minf(page_w, 160.0)
			tab.position = Vector2(x, inset.y+tab_y[side])
			tab.size = Vector2(minf(page_w, 160.0), 32)
			tab_y[side] = tab_y[side] + 36.0


func _raise_panel(panel: Control) -> void:
	var at := focus_stack.find(panel)
	if at < 0:
		return
	focus_stack.remove_at(at)
	focus_stack.append(panel)
	_place_panels()
	(panel.get_meta("close") as Control).grab_focus()


func _close_panel(panel: Control) -> void:
	if panel in focus_stack:
		_raise_panel(panel)
		_pop_panel()


func _pop_panel() -> void:
	if focus_stack.is_empty():
		get_viewport().gui_release_focus()
		return
	var panel: Node = focus_stack.pop_back()
	if panel.get_meta("title")=="仓库":
		vault = null
		if is_instance_valid(satchel):
			satchel.incoming = {}
	if panel.get_meta("title")=="背包":
		satchel = null
		quote_label = null
	if panel.get_meta("title")=="属性重配":
		mentor=null
	if panel.get_meta("title") in SMITH_PAGES:
		guard_forge=null
	if panel.get_meta("title") in ["商店","修理","武器店","装备店"]:
		quote_id = 0
		trade_kind = 0
		trade_commit = 0
		trade_button = null
		trade_steps.clear()
	var tab := panel.get_meta("tab") as Node
	panel.queue_free()
	tab.queue_free()
	if is_instance_valid(satchel):
		satchel.refresh()
	if is_instance_valid(vault) and not is_instance_valid(satchel):
		_pop_panel()
		return
	_place_panels()
	if focus_stack.is_empty():
		get_viewport().gui_release_focus()
	else:
		(focus_stack.back() as Control).grab_focus()


func _page_sheet(body: Control) -> Control:
	var sheet := Control.new()
	sheet.custom_minimum_size = Vector2(368, 440)
	sheet.size = sheet.custom_minimum_size
	body.add_child(sheet)
	return sheet


func _fill_page(panel: Panel, title: String, body: Control) -> void:
	var sheet := _page_sheet(body)
	var text := Label.new()
	text.position = Vector2(16, 8)
	text.size = Vector2(340, 56)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sheet.add_child(text)
	if title == "角色":
		stat_growth = text
		stat_combat=preload("res://ui/combat_sheet.gd").new()
		stat_combat.position=Vector2(12,60)
		stat_combat.size=Vector2(344,142)
		stat_combat.tooltip_text="野外普攻对有效目标无随机闪避。距离、遮挡、出手时目标离开仍可能导致空挥。\n箭头表示本次加点后的数值，确认后生效。"
		sheet.add_child(stat_combat)
		sheet.custom_minimum_size.y=510
		text.add_theme_font_size_override("font_size",15)
		text.add_theme_color_override("font_color",Hud.GOLD)
		var hint := Label.new()
		hint.position = Vector2(16,458)
		hint.size = Vector2(340,52)
		hint.add_theme_font_size_override("font_size",14)
		hint.text = "加点预览    箭头显示确认后的数值。"
		if live_job==Entrance.HERO:
			hint.text = "英灵恢复    经验与熟练度 ×2\n剑系装备    初始装备可卸下，绑定本人"
		sheet.add_child(hint)
		stat_labels.clear()
		var axes := ["力", "敏", "体", "灵"]
		for i in axes.size():
			var row := Label.new()
			row.position = Vector2(47, 211 + i * 38)
			row.size = Vector2(190, 32)
			row.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			sheet.add_child(row)
			stat_labels.append(row)
			var plus := Button.new()
			plus.text = "+"
			plus.position = Vector2(302, 211 + i * 38)
			plus.size = Vector2(48, 32)
			plus.pressed.connect(_draft_axis.bind(i))
			sheet.add_child(plus)
			var minus := Button.new()
			minus.text = "−"
			minus.position = plus.position - Vector2(54,0)
			minus.size = plus.size
			minus.pressed.connect(_undo_axis.bind(i))
			sheet.add_child(minus)
		draft_status = Label.new()
		draft_status.name = "draft_status"
		draft_status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		draft_status.add_theme_color_override("font_color",Hud.Bronze.MINT)
		draft_status.position = Vector2(16, 370)
		draft_status.size = Vector2(340, 28)
		sheet.add_child(draft_status)
		var confirm := Button.new()
		confirm.text = "确认"
		confirm.position = Vector2(16, 410)
		confirm.size = Vector2(120, 36)
		confirm.pressed.connect(_confirm_draft)
		sheet.add_child(confirm)
		var reset := Button.new()
		reset.text = "撤销分配"
		reset.position = Vector2(186,410)
		reset.size = Vector2(164,36)
		reset.pressed.connect(_undo_axis.bind(-1))
		sheet.add_child(reset)
		_paint_stats()
		if live_cid != 0:
			_send_stats(1)
	elif title in ["背包","仓库"]:
		var grid := Satchel.new()
		panel.set_meta("inventory",grid)
		if title=="背包":
			satchel = grid
			satchel.on_slot = _select_slot
			quote_label = text
			text.name = "quote"
			if not live_cid:
				var rules: Object = load("res://settings/runes_data.gd")
				var quote: int = int(rules.socket_coin(601,40))+int(rules.socket_coin(602,40))
				text.text = "孔序 风痕→空鸣 报价 %d AQUA 确认前不扣费"%quote
		else:
			vault = grid
		text.position = Vector2(16,404)
		text.size = Vector2(340,24)
		text.add_theme_color_override("font_color",Hud.FAINT)
		text.add_theme_font_size_override("font_size",14)
		grid.position.x = 16
		sheet.custom_minimum_size = Vector2(384,432 if not live_cid else 402)
		sheet.size = sheet.custom_minimum_size
		sheet.add_child(grid)
		grid.setup(self,title=="仓库",panel)
		_sync_bag()
	elif title=="属性重配":
		sheet.custom_minimum_size.y=426
		mentor=preload("res://ui/mentor.gd").new()
		mentor.setup(self,sheet,text)
	elif title in SMITH_PAGES:
		sheet.custom_minimum_size.y=426
		if title=="纹片配方":
			guard_forge=preload("res://ui/pattern_forge.gd").new()
		else:
			guard_forge=preload("res://ui/guard_forge.gd").new()
			guard_forge.feather=title=="林羽披风"
			guard_forge.exchange=title=="图样换碎片"
		guard_forge.setup(self,sheet,text,title in ["创造宝石合成","图样换碎片"])
	elif title=="精灵符文":
		sheet.custom_minimum_size.y = 432
		preload("res://ui/elven_craft.gd").new().setup(self,sheet,text)
	elif title=="技能":
		Pages.skill(self,sheet,text)
	elif title=="任务":
		Pages.tasks(self,sheet,text)
	elif title=="更多":
		Pages.more(self,sheet,text)
	elif title in ["黑市商人","宝石商人","魔法书店"]:
		text.hide()
		preload("res://ui/city_market.gd").new().setup(self,sheet,Satchel,title)
	elif title in ["商店","修理","武器店","装备店"]:
		Pages.shop(self,sheet,text,title=="修理",title)


func _projection(value:int,after:int,preview:bool) -> String:
	return "%d → %d"%[value,after] if preview else str(value)

func _paint_stats() -> void:
	if is_instance_valid(skill_training) and not collecting_people:
		Pages.paint_training(self)
	if not is_instance_valid(stat_growth):
		return
	var xp_text := "已满级" if live_level==200 else "%d / %d" % [live_xp,next_xp]
	stat_growth.text = "Lv.%d    %d 阶    经验 %s\n熟练度    职业 %d    首招 %d    主手 %d" % [live_level,live_rank,xp_text,mastery[0],mastery[1],mastery[2]]
	var preview:=stat_draft.any(func(n):return n>0)
	if is_instance_valid(stat_combat):
		# Mirror progress.Attack and Armor with integer truncation before the class bonus.
		var main:=combat_axis if combat_raw else int({2:3,3:1,4:3,5:1,6:3}.get(live_job,0))
		var attr:=int(stat_now[main])
		var gain:=int((attr+int(stat_draft[main]))*6/5)-int(attr*6/5)
		var atk:=int((combat_raw+gain)*combat_percent/100) if combat_raw else combat_attack+gain
		var defence:=combat_armour+int((stat_now[2]+stat_draft[2])/2)-int(stat_now[2]/2)
		var crit:="%.2f%%"%(combat_crit/100.) if combat_crit>=0 else "—"
		var shown:=_projection(combat_attack,atk,preview) if combat_raw or live_job not in [2,4,6] or live_level<77 or not gain else "%d → 待确认"%combat_attack
		var speed:=Satchel.profile(main_tpl,live_job,weapon_reach_enabled)
		stat_combat.update_growth(live_level,live_xp,next_xp,stat_draft)
		stat_combat.update_values(hp,max_hp,mp,max_mp,2*int(stat_draft[2]),int(stat_draft[3]),[shown if combat_attack else "—",_projection(combat_armour,defence,preview) if combat_attack else "—","100%" if combat_attack else "—",crit,str(combat_luck) if combat_attack else "—","%.2f 秒"%(speed.x*.05),"+%d%%"%gear_values[1],"+%d"%gear_values[0]])
		stat_combat.tooltip_text="吸血 %d%%    每5秒回血 %d%%    回蓝 %d%%\n减伤 %d%%    反伤 %d%%    击昏 %d%%"%gear_values.slice(2)
	var names := ["力量", "敏捷", "体力", "精神"]
	for i in stat_labels.size():
		var lbl := stat_labels[i] as Label
		if lbl == null or not is_instance_valid(lbl):
			continue
		var extra := int(stat_draft[i]) if i < stat_draft.size() else 0
		var line := "%s  %d" % [names[i], int(stat_now[i]) if i < stat_now.size() else 0]
		if extra > 0:
			line += "   →   %d   (+%d)" % [stat_now[i]+extra,extra]
		lbl.text = line
		lbl.add_theme_color_override("font_color",Hud.Bronze.MINT if extra else Hud.PALE)
	if draft_status != null and is_instance_valid(draft_status):
		var used := int(stat_draft.reduce(func(a,b):return a+b,0))
		draft_status.text = "可投 %d    待确认 %d    剩余 %d" % [free_points,used,maxi(0,free_points-used)]


func _undo_axis(index: int) -> void:
	if index<0:
		stat_draft.fill(0)
	else:
		stat_draft[index] = maxi(0,stat_draft[index]-1)
	_paint_stats()


func _draft_axis(index: int) -> void:
	var used := 0
	for n in stat_draft:
		used += int(n)
	if used >= free_points:
		return
	stat_draft[index] = int(stat_draft[index]) + 1
	_paint_stats()


func _confirm_draft() -> void:
	if live_cid == 0:
		if draft_status != null:
			draft_status.text = "未提交"
		return
	_send_stats(2)


func _send_stats(mode: int,allocation: Array=[],ticket:=0,version:=0) -> void:
	if live_cid == 0 or live_scene == 0:
		return
	if mode in [3,4] and (not mentor_enabled or allocation.size()!=4 or char_rev<=0):
		return
	var body := _u32(1,live_scene)+_str(2,"")+_q(3,char_rev if mode in [3,4] else 1)+_u8(5,mode)
	for i in 4:
		var value:=int(stat_invested[i])+int(stat_draft[i]) if mode==2 else 0
		body+=_u16(6+i,allocation[i] if mode in [3,4] else value)
	_send(MSG_STATS,body+_q(10,ticket)+_q(12,version))


func _send_chat(text: String) -> void:
	if live_cid == 0 or live_scene == 0 or text == "":
		return
	req_n += 1
	var body := PackedByteArray()
	body.append_array(_u32(1, req_n))
	body.append_array(_u32(2, live_scene))
	body.append_array(_u8(3, 1))
	body.append_array(_q(4, 0))
	body.append_array(_str(6, text))
	body.append_array(_q(7, 0))
	_send(MSG_CHAT, body)
	if chat_edit != null:
		chat_edit.text = ""


func _on_party() -> void:
	if invite_party!=0:
		_send_party(3)
	elif party_id==0:
		_send_party(1)
	elif formation.leader!=live_cid:
		_send_party(5)
	elif formation.target()!=0:
		_send_party(2,formation.target())


func _on_party_leave() -> void:
	_send_party(4 if invite_party else 5)


func _send_party(verb: int, peer := 0) -> void:
	if live_cid==0 or live_scene==0 or road.room!=0:
		return
	if verb in [3,4] and (not invite_party or formation.expire_invite(self)):
		return
	_send(MSG_PARTY,_party_body(verb,peer))


func _party_body(verb: int, peer: int) -> PackedByteArray:
	var reply := verb in [3,4]
	var body := PackedByteArray()
	body.append_array(_u32(1, live_scene))
	body.append_array(_str(2, ""))
	body.append_array(_q(3, 1))
	body.append_array(_q(5, invite_party if reply else 0))
	body.append_array(_q(7, formation.invite_revision if reply else 0))
	body.append_array(_u8(9, verb))
	body.append_array(_q(10, peer))
	body.append_array(_u32(12, 0))
	body.append_array(_u8(13, 0))
	return body


func _unequip_main() -> void:
	_unequip_gear(1)

func _unequip_gear(slot: int) -> void:
	_move_item(3,2,slot,1,-1)


func _equip_back() -> void:
	if bag_slot < 0:
		return
	_move_item(2, 1, bag_slot, 2, 1)


func _move_item(verb: int, src_box: int, src_slot: int, dst_box: int, dst_slot: int, etch_target: Dictionary = {}) -> void:
	if live_cid == 0 or live_scene == 0:
		return
	var body:=_item_body(verb,src_box,src_slot,dst_box,dst_slot,etch_target)
	if not body.is_empty():
		_send(MSG_ITEM,body)

func _item_body(verb: int,src_box: int,src_slot: int,dst_box: int,dst_slot: int,etch_target: Dictionary={}) -> PackedByteArray:
	var body := PackedByteArray()
	var converting:=verb in [21,23]
	if verb in [18,19]:
		return body
	var tidy:=converting
	if converting and (sized_bag or not can_convert_bag or char_rev<=0 or src_box!=1 or dst_box!=1 or src_slot!=0 or dst_slot!=0 or not etch_target.is_empty()):
		return body
	if collecting_people:
		return body
	if verb==1 and not etch_target.is_empty():
		if not sized_bag or not (sized_ops&1) or etch_target.get("box")!=1 or etch_target.get("slot")!=dst_slot or not etch_target.get("iid") or not etch_target.get("rev"):
			return body
	if sized_bag:
		if not bag_layout or char_rev<=0 or bag_layout.revision!=map_view.journal.rev:
			return body
		if tidy and (src_box!=1 or dst_box!=1 or src_slot!=0 or dst_slot!=0 or not etch_target.is_empty()):
			return body
	# The new layout can target the top left cell explicitly. Only -1 requests auto-placement.
	if verb==3 and dst_slot==-1:
		dst_slot=0xffffffff if sized_bag else 0
	var source := {}
	if verb==25:
		source={"rev":etch_target.get("bless",0)}
	if not tidy:
		for item in cells:
			if item.box==src_box and item.slot==src_slot:
				source = item
				break
		if sized_bag and verb in [1,2,3] and (not source.get("iid",0) or not source.get("rev",0)):
			return body
		if verb in [8,9] and (source.is_empty() or not _at_vault()):
			return body
	body.append_array(_u32(1, live_scene))
	body.append_array(_str(2, "item"))
	body.append_array(_q(3, char_rev if sized_bag or converting else 1))
	body.append_array(_q(5, map_view.journal.rev if converting else (bag_layout.revision if sized_bag else 1)))
	body.append_array(_u8(7, verb))
	body.append_array(_q(8,source.get("iid",0)))
	body.append_array(_q(10,source.get("rev",0)))
	body.append_array(_u32(12,0 if tidy else source.get("qty",1)))
	body.append_array(_q(13, src_box))
	body.append_array(_u32(15, src_slot))
	body.append_array(_q(16, etch_target.get("iid",0)))
	body.append_array(_u8(18, 0))
	body.append_array(_q(19, dst_box))
	body.append_array(_u32(21, dst_slot))
	body.append_array(_q(22, etch_target.get("rev",0)))
	return body


func _select_slot(item: Dictionary) -> void:
	var can_equip: bool = Satchel.can_wear(item.tpl,live_job,map_view.noa==2) and item.tpl%1000<=live_level and live_job!=Entrance.HERO
	bag_slot = item.slot if can_equip else -1

func _sync_bag() -> void:
	if collecting_people:
		return
	if is_instance_valid(trade_button):
		Pages.paint_potion_stock(trade_button.get_parent(),cells)
	if sized_bag:
		var candidate:=PackGrid.new()
		if not candidate.read_anchors(cells,Satchel.template,map_view.journal.rev):
			bag_layout=null
		elif not bag_layout or bag_layout.revision!=candidate.revision or bag_layout.identity!=candidate.identity:
			bag_layout=candidate
	else:
		bag_layout=null
	if is_instance_valid(vault):
		if not _at_vault():
			while not focus_stack.is_empty():
				_pop_panel()
			return
		vault.update_items(cells,live_job)
	if is_instance_valid(satchel):
		satchel.update_items(cells,live_job)
		if satchel.page==1 and satchel.items.has(satchel.selected):
			_select_slot(satchel.items[satchel.selected])

func _use_scroll(item:Dictionary,destination:=-1) -> void:
	if live_cid==0 or collecting_people or hp<=0 or item.get("tpl")!=2100030 or item.get("box")!=1:
		return
	if map_view.map_key in ["royalia","sylvan","arcana"] or floor_id!=0 or road.room or map_view.maze_floor or map_view.temple or map_view.tower_floor:
		field_mouse.notice("回城卷轴仅可在公共野外使用")
		return
	if not cells.any(func(h):return h.iid==item.iid and h.rev==item.rev and h.box==1 and h.slot==item.slot):
		return
	if destination<0:
		if scroll_requested.has_connections():
			scroll_requested.emit(item.duplicate())
			return
		var popup:=PopupMenu.new()
		add_child(popup)
		for id in [1,2,3] if field_options&2 else [0]:
			popup.add_item("返回 "+map_view.TITLE[rescue.TOWNS[id]] if id else "返回当地主城",id)
		popup.id_pressed.connect(func(id): _use_scroll(item,id))
		popup.popup_hide.connect(popup.queue_free)
		popup.popup_centered()
		return
	if destination>3 or destination>0 and not field_options&2:
		return
	field_mouse.cancel()
	_move_item(20,1,item.slot,0,destination)

func _drink(group: int,iid:=0) -> void:
	var need := max_hp-hp if group==1 else max_mp-mp
	if need<=0:
		field_mouse.notice("生命已满" if group==1 else "法力已满")
		return
	var left: int = field_mouse.potion_left(group)
	if left>100:
		field_mouse.notice("%s冷却中  %.1f 秒"%["生命药" if group==1 else "法力药",ceilf(left/100.)*.1])
		return
	var cell := Satchel.choose_potion(cells,group,need,iid)
	if cell.is_empty():
		field_mouse.notice("背包里没有这种药。")
		return
	var body := _u32(1,live_scene)+_str(2,"drink")+_q(3,1)+_q(5,1)+_u8(7,group)
	_send(0x5106,body+_q(8,cell.iid)+_q(10,cell.get("rev",0)))

func _note_input(ms: int, name: String) -> void:
	load("res://input_arbiter.gd").note(input_log, ms, name)
	held_keys[name] = true


func _blur_input() -> void:
	load("res://input_arbiter.gd").blur(held_keys)


func _at_lion_gate() -> bool:
	return road_enabled and live_cid != 0 and map_view.map_key == "royalia" and _cheb(map_view.here,Vector2i(48,55)) <= 2


func _reset_result() -> void:
	sized_bag=false
	bag_layout=null
	guard_enabled=false
	feather_enabled=false
	starter_supplies=false
	harmony_enabled=false
	guard_exchange_enabled=false
	pattern_enabled=false
	mentor_enabled=false
	char_rev=0
	field_mouse = preload("res://ui/field_mouse.gd").new()
	map_view.field_mouse = field_mouse
	map_view.rescue = rescue
	field_mouse.treasure = treasure
	held_direction = 0
	road_result.reset()
	collecting_people = false
	map_view.set_people([])
	stat_now.fill(0)
	combat_attack=0
	combat_crit=-1
	combat_raw=0
	combat_armour=0
	combat_luck=0
	gear_values.fill(0)
	live_legend=0
	down_end=0
	legend_ready=0
	stat_invested.fill(0)
	live_level = 1
	live_rank = 0
	live_xp = 0
	next_xp = 0
	mastery.fill(0)
	stat_draft.fill(0)
	free_points = 0
	swing_note = ""
	quote_total = 0
	quote_id = 0
	trade_kind = 0
	trade_done = 0
	trade_commit = 0
	camp_returns = 0
	chat_edit.clear()
	map_view.journal = Journal.new()
	map_view.bell = Bell.new()
	map_view.guide.clear()
	map_view.chart.opened = false
	map_view.road_flags = 0
	map_view.queue_redraw()


func _close_road() -> void:
	road_mouse.reset()
	road.clear()
	road_view.visible = false
	road_view.state = {}
	if map_view != null:
		map_view.sound.battle(0)
		map_view.sound.select(map_view.map_key)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and not event.pressed and event.keycode==held_direction:
		held_direction = 0
		for code in DIRECTIONS:
			if code!=event.keycode and Input.is_key_pressed(code):
				held_direction = code
				break
	if not live_cid and event is InputEventKey and entrance.key(event):
		get_viewport().set_input_as_handled()
		return
	if live_cid and event is InputEventKey and event.pressed and not event.echo and map_view.Comfort.toggle(event.keycode):
		map_view.queue_redraw()
		road_view.queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if road.room == 0:
		return
	if road_focused and event is InputEventMouse:
		road_mouse.input(self,event)
	if event is InputEventKey and road_focused:
		if event.pressed and not event.echo:
			road_mouse.reset()
		if results_enabled and not road.in_well and event.pressed and not event.echo and road_view.state.Done and road_view.state.Bull==0:
			if road_result.choose(self,event.keycode):
				get_viewport().set_input_as_handled()
				return
		road.key(self,event)
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		field_mouse.cancel()
		road_mouse.stop(self)
		held_direction = 0
		road_focused = false
		road.keys.clear()
		road.mask = 0
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		road_focused = true


func _unhandled_input(event: InputEvent) -> void:
	if road.room != 0:
		return
	if system_menu.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
			system_menu.hide()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F10:
		map_view.sound.toggle()
		_log("声音已关闭" if map_view.sound.muted else "声音已开启")
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and live_cid and journal_enabled and not (get_viewport().gui_get_focus_owner() is LineEdit):
		if bell_enabled and map_view.bell.key(self,event.keycode):
			get_viewport().set_input_as_handled()
			return
		if map_view.journal.key(self,event.keycode):
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo and live_cid!=0 and map_view.map_key in map_view.SIZE and not road.room and not (get_viewport().gui_get_focus_owner() is LineEdit):
		if map_view.chart.key(self,event.keycode):
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if get_viewport().gui_get_focus_owner() is LineEdit:
			get_viewport().gui_release_focus()
		else:
			toggle_system()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and not (get_viewport().gui_get_focus_owner() is LineEdit):
		if live_cid and event.keycode in [KEY_2,KEY_3]:
			_drink(1 if event.keycode==KEY_2 else 2)
			get_viewport().set_input_as_handled()
			return
		if formation.enabled and live_cid and event.keycode==KEY_P:
			formation.opened = not formation.opened
			formation.refresh(self)
			get_viewport().set_input_as_handled()
			return
		if results_enabled and live_cid != 0 and map_view._player_safe():
			if road_result.choose(self,event.keycode):
				get_viewport().set_input_as_handled()
				return
			if map_view.map_key in ["grassland","cave"]:
				if well_enabled and event.keycode==KEY_Q:
					var verb := 7 if event.shift_pressed!=map_view.guide.alternate else 6
					if event.ctrl_pressed:
						if not bell_enabled or not map_view.bell.unlocked(map_view):
							status_lbl.text = "旧水道未开。先击倒蛛后或打开采石场的石龛。"
							get_viewport().set_input_as_handled()
							return
						verb += 2
					_server_interact(verb)
					get_viewport().set_input_as_handled()
					return
				if event.keycode==KEY_R and map_view.map_key=="grassland" and (road_result.flags & RoadResult.ROUTE or map_view.journal.shared()):
					_server_interact(4)
					get_viewport().set_input_as_handled()
					return
				if event.keycode==KEY_H and map_view.map_key=="grassland" and road_result.flags & RoadResult.FIRE:
					_server_interact(5)
					get_viewport().set_input_as_handled()
					return
		if road_enabled and live_cid != 0 and map_view.map_key == "royalia" and map_view.guide.handle(self,event.keycode):
			get_viewport().set_input_as_handled()
			return
		if live_cid != 0 and event.keycode in [KEY_1, KEY_SPACE, KEY_E]:
			if event.keycode == KEY_E:
				if map_view.at_altar():
					talk_noa()
				elif map_view.use_portal(self):
					pass
				elif _at_lion_gate() and not event.ctrl_pressed:
					_server_interact(3 if event.shift_pressed!=map_view.guide.alternate else 2)
				else:
					_server_interact()
			else:
				_server_attack(map_view.target_eid, live_job * 100 + field_mouse.bound if event.keycode == KEY_1 else 0)
			get_viewport().set_input_as_handled()
			return
		var axis := {KEY_Z: 0, KEY_X: 1, KEY_C: 2, KEY_V: 3}
		if axis.has(event.keycode) and _page_open("角色"):
			_draft_axis(int(axis[event.keycode]))
			get_viewport().set_input_as_handled()
			return
		if live_cid and DIRECTIONS.has(event.keycode) and map_view != null:
			_direction_step(event.keycode,event.shift_pressed)
			get_viewport().set_input_as_handled()


func _sync_map() -> void:
	if map_view == null:
		return
	cam_cell = Vector2(map_view.here)
	var who: String = map_view.nearby()
	if live_cid != 0:
		status_lbl.text = "%s (%d,%d) 生命 %d/%d 法力 %d/%d AQUA %d" % [map_view.title(), map_view.here.x, map_view.here.y, hp, max_hp, mp, max_mp, coins]
		if quote_id:
			status_lbl.text += "  %s %d AQUA" % [trade_item,quote_total]
		if swing_note != "":
			status_lbl.text += "  " + swing_note
	else:
		status_lbl.text = "%s (%d,%d) 本地" % [map_view.title(), map_view.here.x, map_view.here.y]
	if who != "":
		status_lbl.text += "  " + who
	if map_view.swing != "":
		status_lbl.text += "  普攻 " + str(map_view.swing)
	map_view.guide.enabled = road_enabled and live_cid!=0
	map_view.guide.job = {4:2,5:1,6:2,90:1}.get(live_job,live_job)
	if map_view.map_key in ["sylvan","arcana"]:
		status_lbl.text = map_view.TITLE[map_view.map_key]+"    北门出城   ·   南门去迈锡尼   ·   M 地图寻路"
	if map_view.guide.enabled and map_view.map_key=="royalia":
		status_lbl.text = "迈锡尼    /    狮门驿路        PgUp 步行出城   F 铁匠   B 看板   G 狮门   F3 教学"
	if _at_lion_gate():
		status_lbl.text = "穿过门洞出城    E / Shift+E 守车  %s / %s      Ctrl+E 到营地" % [map_view.guide.Bar.NAMES[map_view.guide.kit()],map_view.guide.Bar.NAMES[map_view.guide.kit(true)]]
	if results_enabled and live_cid!=0 and map_view._player_safe():
		if map_view.map_key == "grassland":
			status_lbl.text = "营地    生命 %d/%d    法力 %d/%d    " % [hp,max_hp,mp,max_mp] + road_result.show_route()
			if not (road_result.flags & RoadResult.ROUTE) and map_view.journal.shared():
				status_lbl.text += "   更多 · 借道回城"
			if well_enabled:
				status_lbl.text += "    西井 · 点下井挑战蛛后"
		elif map_view.map_key == "cave" and journal_enabled:
			status_lbl.text = "井下营地    点下井挑战蛛后"
		elif map_view.map_key == "royalia" and road_result.flags & RoadResult.WELL and not _at_lion_gate():
			status_lbl.text = ("车夫已归" if road_result.flags & RoadResult.DRIVER else "西井已清") + "    看板 (46,34) E 交付 · 需第三本书    G 狮门"
		if map_view.map_key in ["grassland","cave"] and bell_enabled and map_view.bell.unlocked(map_view):
			status_lbl.text = "营地    Q 西井    Ctrl+Q 旧水道    "+map_view.bell.record()+"    "+("R 便道" if road_result.flags&RoadResult.ROUTE else "E 出口")
		status_lbl.text += road_result.short_tool()
	if live_cid and map_view.map_key in ["grassland","cave"]:
		status_lbl.text += "    M 地图" + ("   N 线索" if journal_enabled else "")
	if live_cid and journal_enabled:
		status_lbl.text += "   I 手记"+("   J 行程" if bell_enabled else "")
	if live_cid and formation.enabled:
		status_lbl.text += "    P 组队"
	_paint_stats()
	map_chip.queue_redraw()
	if bar != null:
		_place_bar(720.0 - 112.0 * ui_u)
	map_view.queue_redraw()


func _use_face(job: int) -> void:
	if map_view == null:
		return
	map_view.identity = map_view.Art.identity(job)
	map_view.reset_pose()
	map_view.queue_redraw()


func _face_of(cid: int) -> void:
	for person in roster:
		if int(person.get("cid", 0)) == cid:
			live_job = int(person.get("job", 1))
			live_sex = person.get("sex",Entrance.RoleArt.sex_of(live_job))
			_use_face(live_job)
			return


func _page_open(title: String) -> bool:
	for panel in focus_stack:
		if panel.visible and panel.get_meta("title")==title:
			return true
	return false


func _on_register() -> void:
	if phase == "roster" or live_cid != 0:
		_log("已登录，请选择角色。")
		return
	if not _check_auth():
		return
	auth_error = 0
	pending = "register"
	_ensure()
	_flush_pending()


func _on_login() -> void:
	if phase == "roster" or live_cid != 0:
		_log("已登录，请选择角色。")
		return
	if not _check_auth():
		return
	auth_error = 0
	pending = "login"
	_ensure()
	_flush_pending()


func _check_auth() -> bool:
	var name := login_edit.text.strip_edges()
	login_edit.text = name
	if name == "" or pass_edit.text == "":
		_log("先填写账号和口令。")
		return false
	if pass_edit.text.to_utf8_buffer().size()>255:
		_log("口令过长，请缩短后再试。")
		return false
	var parts := host_edit.text.strip_edges().split(":")
	if parts.size()>2 or (parts.size()==2 and (parts[0]=="" or not parts[1].is_valid_int() or int(parts[1])<1 or int(parts[1])>65535)):
		_log("请填写服务器地址和有效端口，例如 %s。" % DEFAULT_SERVER)
		return false
	if name.length() < 2 or name.length() > 16:
		_log("账号要 2 到 16 位。汉字不能当账号。")
		return false
	for i in name.length():
		var c := name.unicode_at(i)
		var good := (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122)
		good = good or c == 95 or c == 45 or c == 46 or c == 32
		if not good:
			_log("账号只能用字母、数字、下划线、点或横线。汉字不能当账号。")
			return false
	return true


func _flush_pending() -> void:
	if phase != "ready" or pending == "":
		return
	var act := pending
	pending = ""
	if act == "resume":
		var token_body := _str(1, session_login)
		token_body.append_array(_str(2, ""))
		token_body.append_array(_str(3, session_token))
		_send(MSG_LOGIN, token_body)
	elif act == "register":
		_send(MSG_REG, _auth_body())
	else:
		_send(MSG_LOGIN, _auth_body())
	phase = "auth"


func _on_create() -> void:
	if phase != "roster":
		_log("先登录")
		return
	if wait_create or live_cid:
		return
	var card := job_pick.get_selected_id()
	var job := 1 if card==Entrance.RoleArt.SWORD else card
	var sex := Entrance.RoleArt.sex_of(card)
	var hero := Entrance.LEGENDS.has(card)
	if not hero and not _check_char():
		return
	var raw := "%x%x0123456789abcdef0123456789abcdef" % [Time.get_ticks_usec(), randi()]
	var op := raw.substr(0, 32)
	var body := PackedByteArray()
	body.append_array(_str(1, op))
	body.append_array(_q(2, 0))
	body.append_array(_str(4, "" if hero else name_edit.text))
	body.append_array(_u8(5, 2 if hero else 1))
	body.append_array(_u8(6, Entrance.LEGENDS.get(card,0)))
	body.append_array(_u32(7, 0 if hero else (3 if job==3 else sex)))
	body.append_array(_u8(8, 0 if hero else sex))
	body.append_array(_u32(9, 0 if hero else job))
	if sized_capable and entrance.page==Entrance.Page.CREATE and entrance.sized_choice:
		body.append_array(_u8(10,1))
	wait_create = true
	_send(MSG_CREATE, body)


func _check_char() -> bool:
	var name := name_edit.text.strip_edges()
	name_edit.text = name
	if name == "":
		_log("先在角色名一栏填写名字。汉字、字母或数字都可以。")
		return false
	if name.length() > 16:
		_log("角色名最多 16 个字。")
		return false
	return true


func _ask_roster(page: int) -> void:
	var body := PackedByteArray()
	body.append_array(_q(2, 0))
	body.append_array(_u16(4, page))
	_send(MSG_ROSTER, body)


func _create_reason(code: int) -> String:
	match code:
		1001:
			return "角色名不对。用 1 到 16 个汉字、字母或数字。"
		1005:
			return "这个角色名已经有人用了，换一个。"
		1006:
			return "这个账号的名册已满。"
		1016:
			return "这个职业还不能创建。"
		1017:
			return "这位英灵已在你的名册中。"
		_:
			return "创建没有完成，码=%d" % code


func _on_select() -> void:
	if roster_list.get_selected_items().is_empty():
		_log("先选中名册里的人")
		return
	var idx := roster_list.get_selected_items()[0]
	if idx >= roster.size():
		return
	enter_cid = int(roster[idx]["cid"])
	enter_took = false
	_send_select(enter_cid, 1 if enter_cid == resume_cid else 0)


func _send_select(cid: int, take: int) -> void:
	var body := PackedByteArray()
	body.append_array(_q(2, 0))
	body.append_array(_q(4, cid))
	body.append_array(_u8(6, take))
	_send(MSG_SELECT, body)


func _drop_link(why: String) -> void:
	offhand_enabled=false
	accessories_enabled=false
	field_sales_enabled=false
	guard_salvage_enabled=false
	field_slow_enabled=false
	hero_step_enabled=false
	hero_return_enabled=false
	hero_parry_enabled=false
	field_mouse.clear_pin()
	trade_sale={}
	weapon_reach_enabled=false
	retry_at = 0
	rejoin = 0
	inbox.clear()
	_close_road()
	road_enabled = false
	road.tech_enabled = false
	formation.enabled = false
	formation.reset(self)
	people_rows.clear()
	results_enabled = false
	well_enabled = false
	_reset_result()
	road.closed = 0
	if map_view != null:
		map_view.set_online(false)
	if tcp.get_status() != StreamPeerTCP.STATUS_NONE:
		tcp.disconnect_from_host()
	phase = "idle"
	pending = ""
	wait_create = false
	enter_cid = 0
	created_cid = 0
	roster.clear()
	roster_list.clear()
	roster_received = false
	live_cid = 0
	_reset_commissions()
	while not focus_stack.is_empty():
		_pop_panel()
	if entrance.page!=Entrance.Page.REGISTER:
		entrance.go(Entrance.Page.LOGIN)
	live_scene = 0
	move_origin = 0
	action_seq = 0
	if why != "":
		_log(why)
	if status_lbl != null:
		status_lbl.text = "迈锡尼 · 名册"
	_layout()


func _auth_reason(code: int) -> String:
	match code:
		1001:
			return "账号或口令格式不对。账号用 2 到 16 位字母或数字，口令不能空。"
		1004:
			return "账号或口令不对。请用注册时的口令点登录，不要再点注册。"
		1005:
			return "这个账号已经注册过。请点登录，不要再点注册。"
		1007:
			return "这个角色还占着位子。"
		1020:
			return "这个账号已有别的角色在场，请先离开。"
		_:
			return "没有完成，码=%d" % code


func _direction_step(code: int, running: bool) -> void:
	var delta: Vector2i = DIRECTIONS[code]
	for other in DIRECTIONS:
		if code!=other and Input.is_key_pressed(other):
			delta += DIRECTIONS[other]
	held_direction = 0
	if delta==Vector2i.ZERO:
		return
	var here: Vector2i = map_view.here
	var goal := here+delta
	if not map_view.walkable(goal.x,goal.y):
		return
	if delta.x and delta.y and (not map_view.walkable(goal.x,here.y) or not map_view.walkable(here.x,goal.y)):
		return
	_server_move(goal,not running,true)
	held_target = goal
	held_direction = code


func _server_move(cell: Vector2i, walking := false, _keyboard := false, automatic := false, stopping := false, dest_layer := 0) -> void:
	if map_view and map_view.tick_now<map_view.fx.finish:
		map_view.fx.skill = 0
	held_direction = 0
	if not automatic:
		field_mouse.cancel()
	if live_cid == 0 or live_scene == 0 or map_view == null:
		return
	if dest_layer==0 and not map_view.walkable(cell.x,cell.y):
		for m in map_view.merchants:
			if m.map==map_view.map_key and cell==Vector2i(m.x,m.y):
				cell = map_view.approach(cell)
				break
		if not map_view.walkable(cell.x,cell.y):
			return
	action_seq += 1
	var body := PackedByteArray()
	body.append_array(_u32(1, live_scene))
	body.append_array(_u32(2, action_seq))
	body.append_array(_u8(3, 4 if stopping else 2))
	body.append_array(_u8(4, 0))
	body.append_array(_u16(5, cell.x * 4 + 2))
	body.append_array(_u16(6, cell.y * 4 + 2))
	body.append_array(_u32(7, 0))
	if walking:
		body.append_array(_u8(8,1))
	if dest_layer:
		body.append_array(_u8(9,dest_layer))
	# A click and a stop refer to the field visible when they were sent.
	if move_origin:
		body.append_array(_u32(10,move_origin))
	_send(MSG_MOVE, body)


func _on_attack(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_server_attack()


func _server_attack(target := 0, skill := 0, ground := Vector2i(-1,-1)) -> void:
	if live_cid == 0 or live_scene == 0:
		return
	var step := ground!=Vector2i(-1,-1)
	if step and skill==9005 and ground!=field_mouse.pin_cell:
		return
	if step and (target!=0 or ground.x<0 or ground.y<0 or skill==0 or field_mouse.ground_skill(self)!=skill):
		return
	action_seq += 1
	var body := PackedByteArray()
	body.append_array(_u32(1, live_scene))
	body.append_array(_u32(2, action_seq))
	body.append_array(_u32(3, 1))
	body.append_array(_u8(4, 1))
	body.append_array(_u8(5, 1))
	body.append_array(_u8(6, 0))
	body.append_array(_u32(7, skill))
	body.append_array(_u8(8, 4 if step else 0))
	body.append_array(_u32(9, target))
	body.append_array(_u16(10, ground.x*4+2 if step else 0))
	body.append_array(_u16(11, ground.y*4+2 if step else 0))
	if step and move_origin:
		body.append_array(_u32(12,move_origin))
	_send(MSG_ACTION, body)
	if skill==0 and target>0:
		basic_started.emit(target)


func _claim_hunt() -> void:
	_send(0x5301,_u32(1,live_scene)+_str(2,"hunt")+_q(3,1)+_u32(5,1)+_q(6,1)+_u8(8,2)+_u32(9,0)+_u32(10,0))


func _sale_current() -> bool:
	if collecting_people or trade_sale.is_empty():
		return false
	for row in cells:
		if row.iid==trade_sale.iid:
			return row.rev==trade_sale.rev and row.tpl==trade_sale.tpl and row.slot==trade_sale.slot and row.qty==trade_sale.qty and Satchel.sale_revision(row,field_sales_enabled,(field_options&32)!=0)==trade_sale_rev
	return false

func _direct_sale(rows: Array,confirmed:=false) -> void:
	var shop:=_latest_page("left")
	if rows.is_empty() or rows.size()>48 or trade_kind==-1 or not shop or shop.get_meta("title") not in ["商店","武器店","装备店"]:
		return
	var total:=0
	var body:=PackedByteArray()
	body.resize(20+20*rows.size())
	body.encode_u32(0,live_scene)
	body.encode_s64(4,wallet_rev)
	for i in rows.size():
		var row: Dictionary=rows[i]
		if row.get("sell",0)<=0 or row.get("bound",0) or not satchel.current(row):
			return
		total+=int(row.sell)*int(row.qty)
		body.encode_s64(20+i*20,row.iid)
		body.encode_s64(28+i*20,row.rev)
		body.encode_u32(36+i*20,row.qty)
	if not confirmed and rows.any(func(row):return Satchel.Mark.grade(row)>=4 or row.get("plus",0)>0 or row.get("j1",0)>0 or row.get("j2",0)>0 or row.get("r1",0)>0 or row.get("r2",0)>0 or row.get("addition",0)>0 or row.get("traits",0)>0):
		var warning:=ConfirmationDialog.new()
		warning.title="出售贵重装备"
		warning.dialog_text="包含高品质或加工过的装备。确认出售 %d 组，获得 %d AQUA？"%[rows.size(),total]
		warning.confirmed.connect(_direct_sale.bind(rows.duplicate(true),true))
		warning.visibility_changed.connect(func():
			if not warning.visible:
				warning.queue_free())
		add_child(warning)
		warning.popup_centered()
		return
	quote_id=0
	quick_sale_req=0
	trade_kind=0
	if is_instance_valid(trade_button):
		trade_button.disabled=true
		trade_label.text="出售 %d 组  ·  %d AQUA"%[rows.size(),total]
	body.encode_s64(12,total)
	_send(MSG_DIRECT_SALE,body)

func _ask_sale(row: Dictionary,drag:=false) -> void:
	var shop:=_latest_page("left")
	if trade_kind==-1 or not shop or shop.get_meta("title") not in ["商店","武器店","装备店"]:
		return
	if not shop.visible:
		_raise_panel(shop)
	if row.get("sell",0)>0:
		_direct_sale([row])
		return
	trade_sale=row.duplicate()
	trade_sale_rev=Satchel.sale_revision(row,field_sales_enabled,(field_options&32)!=0)
	_server_price(2,row.iid,Satchel.sale_name(row),mini(99,row.qty) if drag else 1)
	if drag and row.qty==1 and (row.tpl<2000000 or row.tpl>=2100000) and Satchel.Mark.grade(row)<4 and not row.get("plus",0) and not row.get("r1",0) and not row.get("r2",0) and not row.get("addition",0) and not row.get("traits",0) and not row.get("j1",0) and trade_kind==2:
		quick_sale_req=trade_req

func _change_order(delta: int) -> void:
	if trade_kind in [1,2]:
		_server_price(trade_kind,trade_object,trade_item,clampi(trade_qty+delta,1,trade_cap))

func _trade_error(message: String) -> void:
	quote_id = 0
	trade_commit = 0
	trade_kind = 0
	if is_instance_valid(trade_button):
		trade_button.text = "请重新询价"
		trade_button.disabled = true
		trade_label.text = message
		for btn in trade_steps.values():
			btn.disabled = true

func _server_price(kind:=1,object:=2100001,item:="小生命药",qty:=1) -> void:
	if not live_cid or not live_scene or not object or trade_kind==-1:
		return
	if kind==2:
		if trade_sale_rev<0 or trade_sale.get("iid")!=object or not _sale_current():
			_trade_error("行囊物品已变化，请重新选择。")
			return
	else:
		trade_sale={}
		trade_sale_rev=0
	quote_id = 0
	req_n += 1
	trade_req = req_n
	if is_instance_valid(trade_label):
		var scroll := trade_label.get_parent().get_parent() as ScrollContainer
		if scroll:
			scroll.scroll_vertical = 0
	trade_kind = kind
	trade_object = object
	trade_item = item
	trade_cap = 99 if kind==1 and object>=2100000 else 1
	trade_wear = ""
	if kind!=1:
		for row in cells:
			if row.iid!=object:
				continue
			if kind==2:
				trade_cap = mini(99,row.qty)
			else:
				trade_wear = "耐久  %d → %d"%[row.dur,row.max_dur]
			break
	trade_qty = clampi(qty,1,trade_cap)
	if is_instance_valid(trade_button):
		trade_button.disabled = true
		trade_button.text = "正在询价"
		trade_label.text = "%s   ×%d\n正在获取报价…"%[trade_item,trade_qty]
		trade_qty_label.text = "单件修理" if kind==3 else "数量    %d"%trade_qty
		if kind==2 and not Satchel.group(trade_sale.tpl):
			trade_qty_label.text="耐久 %d/%d"%[trade_sale.dur,trade_sale.max_dur]
		if kind==1 and object==2000050:
			trade_qty_label.text="绑定  ×1"
		for delta in trade_steps:
			trade_steps[delta].disabled = trade_qty+delta<1 or trade_qty+delta>trade_cap
	_send_price(trade_req,kind,object,trade_qty,trade_sale_rev)

func _send_price(request: int,kind: int,object: int,quantity: int,sale_rev:=0) -> void:
	var smith_sale:bool=kind==2 and _latest_page("left")!=null and _latest_page("left").get_meta("title") in ["武器店","装备店"]
	var body := _u32(1,request)+_u32(2,live_scene)+_u8(3,kind)+_u32(4,2 if smith_sale or kind in [3,5] or (kind==1 and object<2000000) else 1)
	body += _q(5,object)+_q(7,1 if kind==5 else sale_rev)+_u32(9,quantity)+_u32(10,0)+_q(11,0)+_q(13,0)
	_send(MSG_PRICE,body)

func _server_confirm() -> void:
	if quote_id==0 or trade_kind<=0:
		return
	if trade_kind==2 and not _sale_current():
		_trade_error("行囊物品已变化，未出售。")
		return
	if trade_wallet!=wallet_rev or Time.get_ticks_msec()>=trade_deadline:
		_trade_error("余额或报价已变化，请重新询价。")
		return
	if trade_kind!=2 and quote_total>coins:
		_trade_error("AQUA 不足，未扣款。")
		return
	trade_commit = quote_id
	for button in trade_steps.values():
		button.disabled = true
	quote_id = 0
	trade_kind = -1
	if is_instance_valid(trade_button):
		trade_button.disabled = true
		trade_button.text = "正在结算"
	_send_confirmation(trade_commit,quote_rev,wallet_rev)

func _send_confirmation(id: int,version: int,wallet: int) -> void:
	var body := _u32(1,live_scene)+_str(2,"")+_q(3,1)+_q(5,1)
	_send(MSG_CONFIRM,body+_q(7,id)+_q(9,version)+_q(11,wallet))


func _smith_cell(cell: Vector2i) -> bool:
	return cell in [Vector2i(26, 36), Vector2i(28, 36), Vector2i(28, 34), Vector2i(26, 34)]


func _near_smith(at: Vector2i) -> bool:
	for cell in [Vector2i(26, 36), Vector2i(28, 36), Vector2i(28, 34), Vector2i(26, 34)]:
		if _cheb(at, cell) <= 2:
			return true
	return false


func _potion_cell(cell: Vector2i) -> bool:
	return cell in [Vector2i(56, 30), Vector2i(58, 30), Vector2i(58, 28), Vector2i(56, 28)]


func _near_potion(at: Vector2i) -> bool:
	for cell in [Vector2i(56, 30), Vector2i(58, 30), Vector2i(58, 28), Vector2i(56, 28)]:
		if _cheb(at, cell) <= 2:
			return true
	return false


func talk_noa() -> void:
	if not map_view.at_altar():
		return
	if map_view.noa==0:
		field_mouse.notice("先击败九头蛇，取得 Noa Titan 的祝福。")
		return
	if live_job==Entrance.HERO or map_view.noa==2:
		field_mouse.notice("英灵保留自身职业。" if live_job==Entrance.HERO else "你已转为无职。")
		return
	field_mouse.cancel()
	var dialog := ConfirmationDialog.new()
	dialog.title = "Noa Titan 的祝福"
	dialog.dialog_text = "永久转为无职？保留等级、加点与招式，可用五职武器。\n四项成长改为每级各 1 点，失去原职业专长。\n经验与熟练度按一成获得。"
	dialog.ok_button_text = "确认转为无职"
	dialog.cancel_button_text = "保留祝福"
	var owner_id := live_cid
	dialog.confirmed.connect(func():
		if live_cid==owner_id and map_view.at_altar() and map_view.noa==1:
			_server_interact(15)
	)
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free()
	)
	add_child(dialog)
	dialog.popup_centered()

func _server_interact(verb := 1) -> void:
	field_mouse.cancel()
	if live_cid == 0 or live_scene == 0:
		return
	action_seq += 1
	var body := PackedByteArray()
	body.append_array(_u32(1, live_scene))
	body.append_array(_u32(2, action_seq))
	body.append_array(_u32(3, 0))
	body.append_array(_u8(4, verb))
	_send(MSG_INTERACT, body)


func _reset_commissions() -> void:
	commission_map = ""
	rescue.reset()
	treasure.reset()

func _apply_scene(body: PackedByteArray) -> void:
	if map_view == null:
		return
	var key := _str_of(body, 7)
	if key == "":
		return
	var origin := _u32_of(body,43)
	if move_origin and origin!=move_origin:
		held_direction = 0
		field_mouse.cancel()
	move_origin = origin # Older servers omit this field.
	mentor_enabled=key=="royalia" and (_u8_of(body,45)&2)!=0
	guard_enabled=key=="royalia" and (_u8_of(body,45)&1)!=0
	harmony_enabled=key=="royalia" and (_u8_of(body,45)&4)!=0
	guard_exchange_enabled=key=="royalia" and (_u8_of(body,45)&64)!=0
	pattern_enabled=key=="royalia" and (_u8_of(body,45)&8)!=0
	feather_enabled=key=="royalia" and live_job in range(1,6) and (_u8_of(body,45)&16)!=0
	floor_id = _u8_of(body,25)
	starter_supplies=floor_id==0 and key in ["royalia","arcana","sylvan"] and (_u8_of(body,45)&32)!=0
	terrain_digest = _str_of(body,26)
	var cx := (_u16_of(body, 13) - 2) / 4
	var cy := (_u16_of(body, 14) - 2) / 4
	if _cheb(map_view.here,Vector2i(cx,cy))>2:
		field_mouse.cancel()
	var previous_noa: int = map_view.noa
	var maze_changed: bool = map_view.read_maze(self,body)
	if previous_noa!=map_view.noa:
		for person in roster:
			if person.cid==live_cid:
				person.noa = map_view.noa
		if map_view.temple and map_view.noa==1:
			field_mouse.notice("获得 Noa Titan 的祝福    前往囚台按 E 交谈")
		elif map_view.noa==2:
			field_mouse.notice("无职    可用五职武器，经验和熟练度 ×0.1")
	var tower := _u8_of(body,28) if key=="tower" else 0
	map_view.tower_checkpoint = maxi(1,_u8_of(body,27))
	map_view.tower_seal = _u8_of(body,29)
	map_view.tower_foes = _u8_of(body,30)
	map_view.tower_ready = _u8_of(body,31)!=0
	if maze_changed or map_view.map_key != key or map_view.tower_floor!=tower:
		map_view.tower_floor = tower
		field_mouse.leave()
		held_direction = 0
		map_view.set_online(true)
		map_view.open_at(key, Vector2i(cx, cy))
	elif int(map_view.here.x / 192) != int(cx / 192):
		map_view.set_online(true)
		map_view.chart.opened = false
	map_view.sync_tower_timer(_u16_of(body,44))
	if map_view.follow_server:
		map_view.move_to(Vector2i(cx,cy),_u8_of(body,23),map_view.unpack_offset(_u16_of(body,24)))
	else:
		map_view.here = Vector2i(cx, cy)
	map_view.follow_server = true
	field_mouse.sync_pin(self,body)
	if live_cid and live_scene and bell_enabled and commission_map!=key and _u8_of(body,32)==1:
		commission_map = key
		rescue.sync(self)
		treasure.sync(self)
	# Continue only after the authoritative step, independent of OS key repeat.
	if held_direction and map_view.here==held_target:
		if road.room or not road_focused or not focus_stack.is_empty() or map_view.bell.opened or map_view.chart.opened or map_view.journal.opened or get_viewport().gui_get_focus_owner() is LineEdit:
			held_direction = 0
		else:
			_direction_step(held_direction,Input.is_key_pressed(KEY_SHIFT))
	map_view.queue_redraw()
	_sync_map()


func _cheb(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func _on_leave() -> void:
	if live_cid == 0:
		_log("当前没有在场角色")
		return
	_send(MSG_LEAVE, _q(3, live_cid))


func _ensure() -> void:
	if tcp.get_status() == StreamPeerTCP.STATUS_CONNECTED and phase == "ready":
		return
	if tcp.get_status() != StreamPeerTCP.STATUS_NONE:
		tcp.disconnect_from_host()
	if pending != "resume":
		retry_at = 0
		rejoin = 0
		session_token = ""
	var raw := host_edit.text.strip_edges()
	if raw == "":
		raw = DEFAULT_SERVER
		host_edit.text = raw
	var parts := raw.split(":")
	var host := parts[0]
	var port := DEFAULT_PORT
	if parts.size() > 1 and parts[1].is_valid_int():
		port = int(parts[1])
	session_host = host_edit.text
	session_login = login_edit.text
	inbox = PackedByteArray()
	phase = "reconnecting"
	connect_until = Time.get_ticks_msec()+9000
	if tcp.connect_to_host(host, port) != OK:
		_drop_link("连接失败 %s:%d" % [host, port])
		return
	_log("正在连接服务器…")


func _drain() -> void:
	# After a delayed read, copy the incomplete tail once per batch.
	var offset := 0
	while inbox.size()-offset >= 7:
		var blen := inbox[offset+5] | (inbox[offset+6] << 8)
		var end := offset+7+blen
		if inbox.size()<end:
			break
		var id := inbox[offset] | (inbox[offset+1] << 8)
		_on_frame(id,inbox.slice(offset+7,end))
		if inbox.is_empty():
			return # The frame closed the connection.
		offset = end
	if offset:
		inbox = inbox.slice(offset)


func _update_hp(value: int) -> void:
	var before := hp
	if value < hp and max_hp > 0 and not map_view.down:
		map_view.hit_start = map_view.tick_now
		map_view.fx.number(map_view.tick_now+map_view.sub_tick,map_view.here,hp-value,false,true)
		map_view.sound.cue("hurt_"+map_view.identity)
	hp = value
	map_view.down = hp == 0
	if not hp:
		field_mouse.clear_pin()
	if before!=hp:
		health_changed.emit(before,hp)


func _respawn(body: PackedByteArray) -> void:
	if not respawn_enabled or not live_scene or road.room or not map_view.follow_server:
		return
	var fields:=_fields(body)
	for tag in [1,2,3,4,5,6,7,8]:
		if not fields.has(tag):
			return
		var width: int=[0,4,0,4,0,2,2,1,2][tag]
		if width and fields[tag].size()!=width:
			return
	var zone:=_str_of(body,2)
	if _u32_of(body,1)!=live_scene or zone!=map_view.mob_zone or not map_view._on_map(zone):
		return
	var eid:=_u32_of(body,3)
	var title:=_str_of(body,4)
	var pos:=Vector2i(_u16_of(body,5),_u16_of(body,6))
	var state:=_u8_of(body,7)
	var left:=_u16_of(body,8)
	if not eid or state>4 or (state==2)!=(left>0) or left>900:
		return
	if state==0:
		if title.is_empty() and pos==Vector2i.ZERO:
			map_view.respawns.erase(eid)
		return
	if title.strip_edges().is_empty():
		return
	# Only an authoritative change can switch a countdown to a living enemy.
	map_view.respawns[eid]={"title":title,"pos":pos,"state":state,"seconds":ceili(left/20.)}

func _on_frame(id: int, body: PackedByteArray) -> void:
	match id:
		MSG_WELCOME:
			job_training_enabled=false
			offhand_enabled=false
			accessories_enabled=false
			field_sales_enabled=false
			guard_salvage_enabled=false
			field_slow_enabled=false
			hero_step_enabled=false
			hero_return_enabled=false
			hero_parry_enabled=false
			weapon_reach_enabled=false
			respawn_enabled=false
			sized_capable=false
			can_convert_bag=false
			converting_cid=0
			field_options=0
			sized_ops=0
			var caps := PackedByteArray()
			caps.append_array(_str(1, "next"))
			caps.append_array(_u16(2, NEXT_WIRE))
			caps.append_array(_u32(3, CAPS))
			_send(MSG_CAPS, caps)
		MSG_READY:
			var training_flags:=_u8_of(body,24) if (_u32_of(body,4)&TRAINING_BIT)!=0 else 0
			job_training_enabled=(training_flags&1)!=0
			offhand_enabled=(training_flags&2)!=0
			accessories_enabled=(training_flags&4)!=0
			field_sales_enabled=(training_flags&8)!=0 and (_u32_of(body,4)&(1<<5))!=0
			guard_salvage_enabled=(training_flags&64)!=0 and (_u32_of(body,4)&(1<<5))!=0
			field_slow_enabled=(training_flags&128)!=0
			var field_flags:=_u8_of(body,25) if (_u32_of(body,4)&(1<<26))!=0 else 0
			hero_step_enabled=(field_flags&1)!=0
			hero_return_enabled=(field_flags&2)!=0
			hero_parry_enabled=(field_flags&4)!=0
			weapon_reach_enabled=(training_flags&16)!=0
			respawn_enabled=(_u32_of(body,4)&RESPAWN_BITS)==RESPAWN_BITS
			sized_capable=(CAPS & _u32_of(body,4) & SIZED_BITS)==SIZED_BITS
			sized_ops=_u8_of(body,23) if sized_capable else 0
			field_options=_u8_of(body,27)
			map_view.open_delphi=(field_options&4)!=0
			can_convert_bag=sized_capable and _u8_of(body,26)==1
			road_enabled = (_u32_of(body,4) & Road.BIT) != 0
			formation.enabled = (_u32_of(body,4) & formation.BIT)!=0
			road.tech_enabled = road_enabled and (_u32_of(body,4) & Road.TECH_BIT)!=0
			results_enabled = road_enabled and (_u32_of(body,4) & RoadResult.BIT)!=0
			journal_enabled = results_enabled and (_u32_of(body,4) & Journal.BIT)!=0
			bell_enabled = journal_enabled and (_u32_of(body,4)&Bell.BIT)!=0
			well_enabled = results_enabled and (_u32_of(body,4) & Road.WELL_BIT)!=0
			tcp.set_no_delay(true)
			phase = "ready"
			_flush_pending()
			_log("正在验证账号…")
		MSG_AUTH_OK:
			roster_received = false
			roster.clear()
			roster_list.clear()
			phase = "roster"
			session_token = _str_of(body, 2)
			show_roster = true
			pass_edit.clear()
			entrance.go(Entrance.Page.ROSTER)
			_layout()
		MSG_PONG:
			pass
		MSG_PERSON:
			roster_received = true
			_show_person(body)
		MSG_RECEIPT:
			wait_create = false
			var made := _q_of(body, 6)
			if _u8_of(body, 4) == 1 and made != 0:
				created_cid = made
				entrance.go(Entrance.Page.ROSTER)
				_log("角色已创建，正在更新名册。")
				_ask_roster(0)
			else:
				_log("创建没有写入名册。")
		MSG_PRESENCE:
			var state := _u8_of(body, 2)
			var cid := _q_of(body, 3) if state == 3 else 0
			var scene := _u32_of(body, 5) if state == 3 else 0
			enter_cid = 0
			# Re-select on the same connection just refreshes the snapshot.
			# Keep the action sequence, instance controls and pending inputs.
			if cid != 0 and cid == live_cid and scene != 0 and scene == live_scene:
				return
			_reset_commissions()
			formation.reset(self)
			_close_road()
			_reset_result()
			get_viewport().gui_release_focus()
			while not focus_stack.is_empty():
				_pop_panel()
			live_cid = cid
			field_mouse.clear_pin()
			move_origin = 0
			if state == 3:
				live_scene = scene
				map_view.set_online(true)
				resume_cid = live_cid
				action_seq = 0
				show_roster = false
				hp = 0
				max_hp = 0
				_face_of(live_cid)
			else:
				show_roster = true
				entrance.go(Entrance.Page.ROSTER)
				_ask_roster(0)
				resume_cid = 0
				live_scene = 0
				action_seq = 0
				duty_count = 0
				party_id = 0
				invite_party = 0
				people_rows.clear()
				cells.clear()
				if map_view != null:
					map_view.reset_pose()
					map_view.set_online(false)
					map_view.set_people([])
			status_lbl.text = "迈锡尼 · 在场" if state == 3 else "迈锡尼 · 名册"
			entrance.hint.text = ""
			_layout()
		MSG_SCENE:
			_apply_scene(body)
		MSG_OBJECTIVE:
			if _u32_of(body, 7) == 1:
				duty_count = _u32_of(body, 9)
				duty_need = _u32_of(body, 10)
				_sync_map()
		MSG_BEGIN:
			collecting_people = true
			people_rows.clear()
			cells.clear()
			main_iid = 0
			main_tpl = 0
			bag_slot = -1
		MSG_END:
			collecting_people = false
			market_buying=false
			if field_options&16 and can_convert_bag and live_cid and not sized_bag and live_cid!=converting_cid and char_rev>0 and map_view.journal.rev>0:
				converting_cid=live_cid
				_move_item(23,1,0,1,0)
			if trade_kind==2 and not _sale_current():
				_trade_error("行囊物品已变化，请重新选择。")
			if trade_kind==-1 and trade_commit and trade_done==trade_commit and is_instance_valid(trade_button):
				trade_kind = 0
				# The right-hand bag can still own focus after a sale.
				var sheet:=trade_button.get_parent()
				var body_scroll:=sheet.get_parent() as ScrollContainer
				var shop:=body_scroll.get_parent() as Panel
				if shop and shop in focus_stack:
					body_scroll.remove_child(sheet)
					sheet.queue_free()
					_fill_page(shop,shop.get_meta("title"),body_scroll)
					for btn in body_scroll.find_children("*","Button",true,false):
						Hud.style(btn)
					trade_label.text = "交易完成    余额 %d AQUA"%coins
			if map_view != null:
				map_view.set_people(people_rows)
			_sync_bag()
			# Listeners need the layout for this snapshot, not the previous bag revision.
			equipment_ready.emit()
			_sync_map()
		MSG_ENTITY:
			if live_scene==0 or _u32_of(body,1)!=live_scene or road.room!=0:
				return
			var peer_id := _q_of(body,16) if formation.enabled else 0
			var entity := _u32_of(body,7)
			var peer_job:=_u32_of(body,9)
			var peer_name:=_str_of(body,10)
			var peer_sex:=_u8_of(body,35)
			var identity:=peer_id if peer_id else -entity
			for i in range(people_rows.size()-1,-1,-1):
				var old: Dictionary=people_rows[i]
				if map_view.peer_key(old)!=identity:
					continue
				# Older movement frames may omit sex or send zero. Never
				# inherit a different character's model from a reused EID.
				if peer_sex not in [1,2] and old.get("job")==peer_job and old.name==peer_name:
					peer_sex=old.get("sex",0)
				people_rows.remove_at(i)
			if formation.enabled and _u8_of(body,8)==0:
				if not collecting_people:
					map_view.set_people(people_rows)
				formation.refresh(self)
				return
			var appearance: Dictionary=_fields(body) if formation.enabled else {}
			var row := {
				"cid":peer_id,
				"offhand": _u32_of(body,36) if appearance.has(36) and appearance[36].size()==4 else -1,
				"eid": entity,
				"job": peer_job,
				"sex": peer_sex,"legend":_u8_of(body,34) if _u8_of(body,34)>15 else 0,
				"broken":_u8_of(body,38),"cloak":_u32_of(body,39),
				"name": peer_name,
				"x": (_u16_of(body, 11) - 2) / 4,
				"y": (_u16_of(body, 12) - 2) / 4,
				"step_ticks": _u8_of(body,19),
				"layer": _u8_of(body,20),
				"weapon_grade": _u8_of(body,27), "weapon_plus": _u8_of(body,28),
				"armour_plus": [_u8_of(body,29),_u8_of(body,30),_u8_of(body,31),_u8_of(body,32),_u8_of(body,33),_u8_of(body,37) if _u8_of(body,34)>15 else _u8_of(body,34)],
				"outfit": [_u32_of(body,21),_u32_of(body,22),_u32_of(body,23),_u32_of(body,24),_u32_of(body,25),_u32_of(body,26)] if appearance.has(21) else [],
				"step_offset": map_view.unpack_offset(_u16_of(body,18)),
			}
			people_rows.append(row)
			if map_view != null and not collecting_people:
				map_view.set_people(people_rows)
			formation.refresh(self)
		MSG_CELL:
			var box := _q_of(body, 7)
			var slot := _u32_of(body, 9)
			var iid := _q_of(body, 11)
			var tpl := _u32_of(body, 15)
			cells.append({"box": box, "slot": slot, "iid": iid, "tpl": tpl, "qty": _u32_of(body, 17), "rev":_q_of(body,13), "bound":_u8_of(body,22),"dur":_u32_of(body,19),"max_dur":_u32_of(body,20),
				"plus":_u8_of(body,18),"grade":_u8_of(body,23),"r1":_u32_of(body,24),"r2":_u32_of(body,25),
				"j1":_u32_of(body,29),"j2":_u32_of(body,30),"addition":_u8_of(body,31),"traits":_u32_of(body,34),"sell":_u32_of(body,33),
				"dig_map":_str_of(body,26),"dig_site":Vector2i(_u16_of(body,27),_u16_of(body,28))})
			if box == 2 and slot == 1:
				main_iid = iid
				if _u32_of(body,19)>0 or _u32_of(body,20)==0:
					main_tpl = tpl
			if box == 1 and Satchel.can_wear(tpl,live_job,map_view.noa==2):
				bag_slot = slot
		MSG_SELF:
			sized_bag=sized_capable and _u8_of(body,64)==1
			live_legend=_u8_of(body,67)
			down_end=Time.get_ticks_msec()+50*_u16_of(body,65) if _u16_of(body,65)>0 else 0
			legend_ready=Time.get_ticks_msec()+50*_u16_of(body,66)
			char_rev=_q_of(body,9)
			field_mouse.sync_potions(self,body)
			locker_total = _u32_of(body,60)
			var old_level := live_level
			live_level = maxi(1,_u16_of(body,11))
			live_rank = _u8_of(body,12)
			live_xp = _q_of(body,13)
			next_xp = _q_of(body,15)
			trade_done = _q_of(body,47)
			var returns := _u32_of(body,49)
			if returns>camp_returns:
				field_mouse.clear_pin()
				field_mouse.cancel()
				map_view.target_eid = 0
				field_mouse.notice("已回营地    生命已恢复"+("    请检查装备耐久" if live_level>20 else ""))
			camp_returns = returns
			if _u8_of(body,32):
				field_mouse.beasts = _u32_of(body,30)
				field_mouse.fangs = _u32_of(body,31)
				field_mouse.learned = _u8_of(body,32)
				field_mouse.load_pattern(self)
				field_mouse.sync_skills(self,body)
				var books_now := _u8_of(body,33)
				var acquired: int = books_now & ~field_mouse.books
				field_mouse.books = books_now
				if max_hp>0 and live_job!=90 and acquired&14:
					for slot in [2,3,4]:
						var bit: int = 1<<(slot-1)
						if acquired&bit:
							var skill: String = field_mouse.SKILLS[live_job][slot-1][0]
							var hint := "点击技能格绑定右键" if field_mouse.learned&bit else "Lv.%d 可绑定"%((slot-1)*10)
							var note := "已领取「%s」    %s"%[skill,hint]
							field_mouse.notice(note)
							if map_view.bell.opened:
								map_view.bell.note(note)
							break
				field_mouse.bonus = _u32_of(body,34)
				for i in field_mouse.mastery.size():
					field_mouse.mastery[i] = _u32_of(body,35+i)
			var advanced := live_level>old_level and max_hp>0
			for i in 3:
				mastery[i] = _u32_of(body,27+i)
			if (live_level!=old_level or map_view.journal.rev!=_q_of(body,25)) and _page_open("角色"):
				_send_stats(1)
			_update_hp(_u32_of(body, 17))
			max_hp = _u32_of(body, 18)
			mp = _u32_of(body, 19)
			max_mp = _u32_of(body, 20)
			if advanced:
				map_view.level_up(live_level)
				field_mouse.notice("升至 Lv.%d    打开角色面板加点"%live_level)
				promoted.emit(live_level)
			coins = _q_of(body, 21)
			wallet_rev = _q_of(body, 23)
			map_view.journal.rev = _q_of(body,25)
			_sync_map()
		MSG_AXES:
			var axis := _u8_of(body, 7)
			if axis==0:
				combat_attack = _u32_of(body,15)
				combat_armour = _u32_of(body,16)
				combat_luck = _u16_of(body,17)
				for i in 8:
					gear_values[i]=_u8_of(body,22+i)
				combat_raw = _u32_of(body,19)
				combat_crit = _u16_of(body,18) if combat_raw else -1
				combat_axis = clampi(_u8_of(body,20),0,3)
				combat_percent = clampi(_u8_of(body,21),100,123)
			if axis < stat_now.size():
				if stat_invested[axis]!=_u32_of(body,10):
					stat_draft[axis]=0
				stat_invested[axis] = _u32_of(body, 10)
				stat_now[axis] = _u32_of(body, 13)
			free_points = _u32_of(body, 14)
			_paint_stats()
			if is_instance_valid(mentor) and _u32_of(body,1)==live_scene:
				mentor.axis(axis)
		MSG_MEMBER:
			formation.note(self,body)
			formation.refresh(self)
		MSG_TEXT:
			if _q_of(body,3)==0:
				field_mouse.system_notice(_str_of(body,5)+"  "+_str_of(body,6))
			_log("%s：%s" % [_str_of(body, 5), _str_of(body, 6)])
			if _str_of(body,5)=="冒险者公会" and _q_of(body,3)==1:
				var news := _str_of(body,6)
				field_mouse.notice("公会召集 · 按 J 查看三城营救" if news.begins_with("速来截车") else news)
		0x5192:
			if rescue.apply(self,body):
				map_view.queue_redraw()
		0x5193:
			if treasure.apply(self,body):
				map_view.queue_redraw()
		Bell.VIEW:
			if bell_enabled and map_view.bell.apply(self,body):
				_sync_map()
		Journal.VIEW:
			if journal_enabled and map_view.journal.apply(self,body):
				road_result.receipt = map_view.journal.receipt
				map_view.queue_redraw()
				road_view.queue_redraw()
				_sync_map()
		RoadResult.RESULT:
			if results_enabled and road_result.apply_result(self,body):
				map_view.road_flags = road_result.flags
				if road_result.status == 1:
					road.quiet = false
				road_view.queue_redraw()
				_sync_map()
		Road.VIEW:
			if not road_enabled:
				return
			var fresh := road.room == 0
			var state := road.apply_snapshot(self,body)
			if state.is_empty():
				return
			if fresh:
				get_viewport().gui_release_focus()
				road_view.reset_view()
				field_mouse.leave()
				road_result.receipt = ""
				map_view.bell.opened = false
				map_view.journal.opened = false
				map_view.chart.opened = false
				road_view.result = road_result if results_enabled else null
				road_view.visible = true
				map_view.sound.select("cave" if road.in_well else "grassland")
			state.Players[0].Tool = road_result.active
			state.Players[0].Relic = map_view.journal.relic
			state.Players[0].Knife = (map_view.journal.sites & 8)!=0
			road_view.receive(state)
			if road_focused:
				road_mouse.steer(self,state)
			if road_focused and not state.Done and state.Waiting==0 and road.tick % 4 == 0:
				road.send_intent(self,road.mask)
		Road.EXIT:
			if road.room != 0 and _u32_of(body,1) == live_scene and _u32_of(body,2) == road.room:
				action_seq = _u32_of(body,3)
				_close_road()
		0x528a:
			pass # 可拾取的地面件由下一份带位置的完整列表给出。
		0x528b:
			field_mouse.ground(self,body)
		0x528c:
			field_mouse.picked(self,body)
		MSG_RESPAWN:
			_respawn(body)
		MSG_MOBS:
			if road.room != 0:
				return
			if live_scene == 0 or _u32_of(body, 1) != live_scene:
				return
			var rows := []
			var count := _u8_of(body, 4)
			var fields := _fields(body)
			if fields.size() != 4 + count:
				return
			for i in count:
				if not fields.has(5 + i):
					return
				rows.append(fields[5 + i].get_string_from_utf8())
			map_view.apply_mob_view(_str_of(body, 3), _u32_of(body, 2), rows)
		MSG_CAST:
			if _u32_of(body, 1) != live_scene:
				return
			var phase_id := _u8_of(body,6)
			if phase_id==3:
				# Ground locked at commit. This is not another attack or windup.
				field_mouse.committed(self,body)
				field_mouse.ground_commit(self,body)
				field_area.emit(body)
			elif phase_id==1:
				field_action.emit(_u32_of(body,4),_u32_of(body,5),maxi(1,_q_of(body,9)-_q_of(body,7))*.05,body)
				map_view.cast_start = map_view.tick_now
				map_view.aim_at(_u32_of(body,4))
				map_view.fx.cast(map_view,_u32_of(body,5),_q_of(body,9)-_q_of(body,7),_u32_of(body,4))
		MSG_HIT:
			if _u32_of(body, 1) != live_scene:
				return
			field_mouse.committed(self,body)
			var step_id:=_u32_of(body,5)
			if (step_id==304 or field_mouse.can_cross(step_id) or (step_id==9005 and field_mouse.hero_return_enabled)) and _u32_of(body,3)!=0 and _u32_of(body,4)==_u32_of(body,3) and _q_of(body,9)==0 and _u16_of(body,8)==0:
				if step_id==9005:
					field_mouse.clear_pin()
					swing_note="返身   ·   已回到星钉附近"
				else:
					swing_note="风之步   ·   位移护盾" if step_id==304 else ("穿步" if step_id==9002 else "错步")+"   ·   穿行未命中"
				field_mouse.notice(swing_note)
				_update_hp(_u32_of(body,11))
				_sync_map()
				return
			# Delayed fire damage is a receipt, not a new swing. Keep the
			# current target, attack animation and facing on both clients.
			if _u32_of(body,5)==201 and _u8_of(body,13)==1:
				var burn: int=_q_of(body,9)
				var victim: int=_u32_of(body,4)
				if burn>0 and victim and _u16_of(body,8)==0:
					ember_confirmed.emit(victim,burn)
					swing_note="余焰  %d"%burn
					for mob in map_view.mobs:
						if mob.get("eid",0)==victim:
							map_view.fx.number(map_view.tick_now+map_view.sub_tick,Vector2i(mob.x,mob.y),burn,false,false,true)
							break
				_update_hp(_u32_of(body,11))
				_sync_map()
				return
			if _u32_of(body, 5) == 0:
				field_action.emit(_u32_of(body,4),0,0.0,PackedByteArray())
				map_view.cast_start = map_view.tick_now
			hit_confirmed.emit(_u32_of(body,4),_q_of(body,9),_u8_of(body,12)==1,_u32_of(body,5),_u32_of(body,2))
			if _u16_of(body, 8) == 0 and _q_of(body, 9) > 0:
				map_view.aim_at(_u32_of(body,4),_q_of(body,9),_u8_of(body,12)==1)
				if not spatial_feedback:
					if _u32_of(body,5)==0 and live_job in [1,90]:
						map_view.sound.cue("slash")
					map_view.sound.cue("hurt_beast")
					map_view.sound.cue("hit")
			swing_note = "未中" if _u16_of(body, 8) == 1 else "命中  %d"%_q_of(body,9)
			_update_hp(_u32_of(body, 11))
			_sync_map()
		MSG_COST:
			if is_instance_valid(guard_forge):
				guard_forge.cost(body)
		0x528d:
			market_receive(body)
		MSG_QUOTE:
			if _u8_of(body,11)==11:
				if is_instance_valid(mentor):
					mentor.preview(body)
				return
			if _u8_of(body,11)==5:
				if is_instance_valid(guard_forge):
					guard_forge.price(body)
				return
			if trade_kind!=_u8_of(body,11) or trade_object!=_q_of(body,12) or live_scene!=_u32_of(body,1):
				return
			if trade_req!=_u32_of(body,29) or trade_qty!=_u32_of(body,16):
				return
			if trade_kind==2 and (_q_of(body,14)!=trade_sale_rev or not _sale_current()):
				_trade_error("物品版本已变化，请重新询价。")
				return
			trade_wallet = _q_of(body,30)
			trade_deadline = Time.get_ticks_msec()+30000
			quote_id = _q_of(body,7)
			quote_rev = _q_of(body,9)
			quote_total = _q_of(body,19)
			if is_instance_valid(trade_button):
				trade_button.text = "确认%s  ·  %d AQUA"%[["","购买","出售","修理"][trade_kind],quote_total]
				var balance := coins+(quote_total if trade_kind==2 else -quote_total)
				var detail := trade_wear if trade_kind==3 else "单价 %d AQUA"%int(quote_total/trade_qty)
				trade_label.text = "%s   ×%d     %s\n%s %d AQUA   余额 %d → %d\n%s"%[trade_item,trade_qty,detail,"收入" if trade_kind==2 else "支出",quote_total,coins,maxi(0,balance),"还差 %d AQUA"%(-balance) if balance<0 else "报价有效期 30 秒"]
				if balance<0:
					trade_button.text = "AQUA 不足    调整数量或重新选择"
				if trade_kind==1 and trade_object==2000050:
					if quote_total!=50000 or trade_qty!=1 or not mentor_enabled:
						_trade_error("逆衡露水报价已变化，请重新询价。")
						return
					trade_button.text="确认购买绑定露水  ·  50,000 AQUA" if balance>=0 else "余额不足"
				trade_button.disabled = balance<0
				if trade_kind==2 and quick_sale_req==trade_req and quick_sale_req!=0 and trade_button.is_visible_in_tree():
					quick_sale_req=0
					_server_confirm()
		MSG_REJECT:
			var code := _u16_of(body, 3)
			if market_buying or market_req>Time.get_ticks_msec():
				market_buying=false
				market_req=0
				field_mouse.notice({1013:"AQUA 不足",1012:"行囊空间不足",1014:"请走近商人",1011:"商品已换批，请重新选择",1008:"物品或余额已变化，请重选"}.get(code,"请检查材料、等级、已学技能或本阶段祝福次数"))
			if code==1007 and live_cid and _u8_of(body,4)==1 and _u16_of(body,8)>0:
				status_lbl.text = "对方已拒绝，%d 秒后可再次邀请"%ceili(_u16_of(body,8)/20.)
				field_mouse.notice(status_lbl.text)
				return
			if live_cid and field_mouse.combat_wait(self,body,code):
				return
			field_mouse.cast_failed(_u32_of(body,1))
			if is_instance_valid(mentor) and _u32_of(body,1)==0 and mentor.rejected(code):
				return
			if is_instance_valid(guard_forge) and guard_forge.rejected(_u32_of(body,1),code):
				return
			if is_instance_valid(satchel) and not trade_kind:
				var full := ""
				if code==1012 and is_instance_valid(vault):
					if not vault.incoming.is_empty():
						full = "仓库已满，无法整叠存入"
					elif not satchel.incoming.is_empty():
						full = "请腾出连续空格再取回" if sized_bag else "行囊已满，无法整叠取回"
				if satchel.has_meta("converting"):
					satchel.remove_meta("converting")
					if code==1012:
						full="10×8 放不下，请先存仓。原行囊和物品未变。"
				if code==1012 and sized_bag and full.is_empty() and satchel.page in [Satchel.BAG,Satchel.GEAR]:
					full = "无法排下，请腾出连续空格，物品仍在原处"
				for grid in [satchel,vault]:
					if is_instance_valid(grid):
						grid.incoming = {}
						grid.feedback = {1008:"物品已变化，请重选",1012:"目标空间已满，物品留在原处",1014:"请靠近仓库",1018:"当前条件不允许",1019:"物品已变化，请重选",1021:"此物品受绑定限制"}.get(code,"操作未完成，请重试")
						if full!="":
							grid.feedback = full
						grid.queue_redraw()
				if full!="":
					status_lbl.text = full
					field_mouse.notice(full)
					return
			if trade_kind and is_instance_valid(trade_button) and _u32_of(body,1) in [0,trade_req]:
				_trade_error({1008:"物品或余额已变化，请重新询价。",1011:"报价已过期，请重新询价。",1012:"行囊空间不足，未扣款。",1013:"AQUA 不足，未扣款。",1014:"请走近商人再交易。",1018:"装备耐久已满或物品数量不足。"}.get(code,"条件不符，交易未完成。"))
				return
			elif live_cid:
				field_mouse.notice({1007:"正在出招，请稍候",1012:"背包空间不足",1014:"目标太远或被阻挡",1016:"技能冷却中或暂未开放",1017:"已经领取",1018:"请检查法力、等级或任务条件",1019:"物品或目标已消失"}.get(code,"操作未完成  [%d]"%code))
			if code==1014 and live_cid:
				range_rejected.emit(_u32_of(body,1))
			if code==1012 and is_instance_valid(satchel) and satchel.page==Satchel.OVERFLOW:
				if sized_bag:
					satchel.feedback="连续空格不足，物品仍在暂存页"
				field_mouse.notice("请腾出连续空格，物品仍在暂存页" if sized_bag else "行囊已满，物品仍在暂存页")
				status_lbl.text = "请先腾出行囊格位，再取回暂存物。"
			elif code==1012 and live_cid and not wait_create:
				if map_view.journal.opened:
					map_view.journal.message = "背包已满，药品仍在待领柜"
					map_view.queue_redraw()
					status_lbl.text = map_view.journal.message
				elif locker_total>=48 and not is_instance_valid(vault):
					status_lbl.text = "行囊和暂存已满，请先腾出格位。"
					field_mouse.notice(status_lbl.text)
				else:
					status_lbl.text = "目标空间不足，物品留在原处。"
			elif code==1006 and live_cid and not wait_create:
				status_lbl.text = "出发限 1–3 人，请检查队伍人数。"
			elif code == 1007 and live_cid!=0 and formation.opened:
				status_lbl.text = "队伍或场次已变动，请重新集结。"
			elif code == 1007 and enter_cid != 0 and not enter_took:
				enter_took = true
				_log("上次的角色还占着位子，正在接回来")
				_send_select(enter_cid, 1)
			elif wait_create:
				wait_create = false
				_log(_create_reason(code))
			elif code == 1013:
				_log("余额不足，没有扣 AQUA")
				quote_id = 0
			else:
				enter_cid = 0
				_log(_auth_reason(code))
		MSG_ERROR:
			auth_error = _u16_of(body,1)
			_drop_link(_auth_reason(auth_error))
		MSG_REDIRECT:
			_drop_link("协议不符，已断开")
		_:
			_log("未识别报文 %d" % id)


func _show_person(body: PackedByteArray) -> void:
	var pages := _u16_of(body, 4)
	var page := _u16_of(body, 5)
	if _u8_of(body, 6) == 0:
		roster.clear()
		roster_list.clear()
		entrance.refresh()
		return
	var cid := _q_of(body, 7)
	var person := {
		"cid": cid,
		"name": _str_of(body, 9),
		"legend":_u32_of(body,11),
		"level": _u16_of(body, 15),
		"job": _u32_of(body, 14),
		"noa": _u8_of(body,23),
		"sized": sized_capable and _u8_of(body,24)==1,
		"sex": _u8_of(body,13),
		"place": _str_of(body, 18),
	}
	var pick := roster.size()
	var known := false
	for i in roster.size():
		if int(roster[i]["cid"]) == cid:
			roster[i] = person
			pick = i
			known = true
			break
	if not known:
		roster.append(person)
	if cid==created_cid:
		created_cid = 0
		entrance.hint.text = "创建成功，已选中 "+person.name
	elif not roster_list.get_selected_items().is_empty():
		pick = roster_list.get_selected_items()[0]
	_fill_list(pick)
	entrance.refresh()
	if cid == rejoin:
		rejoin = 0
		enter_cid = cid
		enter_took = true
		_send_select(cid,1)
	if page == 0:
		for i in range(1, pages):
			_ask_roster(i)


func _roster_line(person: Dictionary) -> String:
	var place: String = map_view.TITLE.get(person.place,person.place)
	return "%s  Lv%d  %s" % [person.name,person.level,place]+("  ·  10×8" if person.get("sized",false) else "")


func _fill_list(pick: int = -1) -> void:
	roster_list.clear()
	for person in roster:
		var card := Entrance.RoleArt.card(person.job,person.get("sex",0),person.get("legend",0))
		var idx := roster_list.add_item(_roster_line(person),Entrance.RoleArt.portrait(card,true))
		roster_list.set_item_tooltip(idx, _roster_line(person)+"   "+("无职" if person.get("noa",0)==2 else Entrance.JOBS.get(card,"旅人")))
	roster_list.fixed_icon_size = Vector2i(32,42)
	if roster.is_empty():
		return
	if pick < 0 or pick >= roster.size():
		pick = roster.size() - 1
	roster_list.select(pick)
	roster_list.ensure_current_is_visible()


func _auth_body() -> PackedByteArray:
	var body := PackedByteArray()
	body.append_array(_str(1, login_edit.text))
	body.append_array(_str(2, pass_edit.text))
	if pass_edit.text == "" and session_token != "":
		body.append_array(_str(3, session_token))
	return body


func _send(id: int, body: PackedByteArray) -> void:
	seq += 1
	var frame := PackedByteArray()
	frame.resize(7 + body.size())
	frame[0] = id & 255
	frame[1] = (id >> 8) & 255
	frame[3] = seq & 255
	frame[4] = (seq >> 8) & 255
	frame[5] = body.size() & 255
	frame[6] = (body.size() >> 8) & 255
	for i in body.size():
		frame[7 + i] = body[i]
	tcp.put_data(frame)


func _tlv(tag: int, payload: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray()
	out.append(tag)
	out.append(payload.size())
	out.append_array(payload)
	return out


func _u8(tag: int, v: int) -> PackedByteArray:
	return _tlv(tag, PackedByteArray([v & 255]))


func _u16(tag: int, v: int) -> PackedByteArray:
	return _tlv(tag, PackedByteArray([v & 255, (v >> 8) & 255]))


func _u32(tag: int, v: int) -> PackedByteArray:
	return _tlv(tag, PackedByteArray([v & 255, (v >> 8) & 255, (v >> 16) & 255, (v >> 24) & 255]))


func _q(tag: int, v: int) -> PackedByteArray:
	var lo := v & 0xffffffff
	var hi := (v >> 32) & 0xffffffff
	var out := _u32(tag, lo)
	out.append_array(_u32(tag + 1, hi))
	return out


func _str(tag: int, s: String) -> PackedByteArray:
	return _tlv(tag, s.to_utf8_buffer())


func _fields(body: PackedByteArray) -> Dictionary:
	var out := {}
	var i := 0
	while i + 2 <= body.size():
		var tag := body[i]
		var ln := body[i + 1]
		i += 2
		out[tag] = body.slice(i, i + ln)
		i += ln
	return out


func _u8_of(body: PackedByteArray, tag: int) -> int:
	var raw: PackedByteArray = _fields(body).get(tag, PackedByteArray())
	return raw[0] if raw.size() == 1 else 0


func _u16_of(body: PackedByteArray, tag: int) -> int:
	var raw: PackedByteArray = _fields(body).get(tag, PackedByteArray())
	if raw.size() != 2:
		return 0
	return raw[0] | (raw[1] << 8)


func _u32_of(body: PackedByteArray, tag: int) -> int:
	var raw: PackedByteArray = _fields(body).get(tag, PackedByteArray())
	if raw.size() != 4:
		return 0
	return raw[0] | (raw[1] << 8) | (raw[2] << 16) | (raw[3] << 24)


func _q_of(body: PackedByteArray, tag: int) -> int:
	return _u32_of(body, tag) | (_u32_of(body, tag + 1) << 32)


func _str_of(body: PackedByteArray, tag: int) -> String:
	var raw: PackedByteArray = _fields(body).get(tag, PackedByteArray())
	return raw.get_string_from_utf8()


func _log(text: String) -> void:
	log_box.add_text(text + "\n")
	if not live_cid:
		entrance.hint.text = text
		entrance.refresh()
