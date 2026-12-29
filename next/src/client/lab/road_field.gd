extends "res://view/road_view.gd"
## The local playtest owns only its ephemeral connection and controls.
var round_no := 0
var verify := false
var socket := StreamPeerTCP.new()
var buffer := PackedByteArray()
var verify_kit := 1
var special := false
var tech := false
var last_input := ""
var time_started := 0

func _ready() -> void:
	super()
	var port := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--port="):
			port = int(arg.get_slice("=",1))
		if arg.begins_with("--kit="):
			verify_kit = int(arg.get_slice("=",1))
		if arg == "--practice":
			practice = true
		if arg == "--verify":
			verify = true
	time_started = Time.get_ticks_msec()
	if port <= 0 or socket.connect_to_host("127.0.0.1",port) != OK:
		hint = "请从项目根启动 bash next/tools/play_road.sh"
		set_process(false)

func send_controls(cmd: Dictionary) -> void:
	var data := JSON.stringify(cmd) + "\n"
	if connected and data != last_input:
		last_input = data
		socket.put_data(data.to_utf8_buffer())

func start(kit: int) -> void:
	if not connected:
		return
	reset_view()
	round_no += 1
	special = false
	tech = false
	send_controls({"Kit":kit,"Practice":practice})

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and connected and not menu and not verify and not state.get("Done",false):
		paused = true
		send_controls({"Paused":true})
		queue_redraw()

func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev is InputEventKey or not ev.pressed or ev.echo:
		return
	var ended := not state.is_empty() and bool(state.Done)
	if Comfort.toggle(ev.keycode):
		queue_redraw()
		get_tree().create_timer(2.2).timeout.connect(queue_redraw)
		return
	if ev.keycode == KEY_F2 and menu:
		practice = not practice
	elif ev.keycode == KEY_F10:
		sound.toggle()
	elif ev.keycode == KEY_R and not menu:
		menu = true
		paused = true
		send_controls({"Paused":true})
	elif ev.keycode == KEY_ESCAPE and not menu and not ended:
		paused = not paused
	elif (menu or ended) and ev.keycode >= KEY_1 and ev.keycode <= KEY_6:
		start(1 + ev.keycode - KEY_1)
	elif ev.keycode == KEY_SHIFT and not paused and not menu and not ended:
		special = true
	elif ev.keycode == KEY_F and not paused and not menu and not ended:
		tech = true
	queue_redraw()

func _process(delta: float) -> void:
	super(delta)
	socket.poll()
	if verify and Time.get_ticks_msec() - time_started > (42000 if practice else 24000):
		print("RoadField FAIL timeout")
		get_tree().quit(1)
		return
	if socket.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		if connected or socket.get_status() == StreamPeerTCP.STATUS_ERROR:
			hint = "模拟器连接中断，请重新启动。"
			connected = false
			menu = true
			queue_redraw()
			set_process(false)
			if verify:
				get_tree().quit(1)
		return
	if not connected:
		connected = true
		socket.set_no_delay(true)
		if verify:
			start(verify_kit)
		queue_redraw()
	var available := socket.get_available_bytes()
	if available > 0:
		# Keep incomplete UTF-8 bytes until a full loadout snapshot arrives.
		var packet := socket.get_data(available)
		if packet[0] != OK:
			return
		buffer.append_array(packet[1])
		while buffer.has(10):
			var end := buffer.find(10)
			var data: Dictionary = JSON.parse_string(buffer.slice(0,end).get_string_from_utf8())
			buffer = buffer.slice(end+1)
			if not menu and int(data.Round) == round_no:
				receive(data)
	if menu or state.is_empty() or state.Done:
		return
	if paused:
		special = false
		tech = false
		send_controls({"Paused":true})
	elif verify:
		var p: Dictionary = state.Players[0]
		if p.Kit.Job != 3:
			var move_y := 1 if p.Kit.Job == 2 and state.Phase == "lock" and p.Cooldown > 0 else 0
			send_controls({"DY":move_y,"Held":state.Phase != "lock","Special":state.Phase=="lock" and state.Left==6})
			return
		var y := 252
		if (state.Breaks == 0 and state.Phase in ["lock","dash"]) or (state.Breaks == 1 and state.Phase in ["aim","stun"]) or (state.Breaks >= 2 and state.Phase in ["lock","dash"]):
			y = 420
		send_controls({"DY":signi(y-int(p.At.Y)), "Held":p.Charge < 24})
	else:
		var dx := int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
		var dy := int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
		send_controls({"DX":dx,"DY":dy,"Held":Input.is_key_pressed(KEY_SPACE),"Interact":Input.is_key_pressed(KEY_E),"Special":special,"Tech":tech})
		special = false
		tech = false

static func normalize_frame(frame: Dictionary) -> void:
	# Go's empty event slice is encoded as null on quiet laboratory ticks.
	if frame.Events==null:
		frame.Events = []
	if frame.get("Well",{}).get("Stage","")=="":
		frame.Well = {}

func receive(frame: Dictionary) -> void:
	normalize_frame(frame)
	super(frame)
	if verify and frame.Done:
		var p: Dictionary = frame.Players[0]
		var t := int(frame.Tick)
		var success: bool = frame.Practice==practice and frame.Bull == 0 and p.HP == 3 and frame.Cart == 2 and (frame.Breaks == 2 or p.Kit.Job != 3) and p.Kit.ID == verify_kit and p.Kit.Name == Bar.bind_kit(verify_kit)
		print("RoadField live ticks=%d shots=%d hp=%d gates=%d cart=%d" % [t,p.Shots,p.HP,frame.Breaks,frame.Cart])
		get_tree().quit(0 if success else 1)
