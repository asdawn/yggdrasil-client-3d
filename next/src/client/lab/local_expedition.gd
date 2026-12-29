extends SceneTree
## Launcher for a disposable loopback server. Hand off in town unless --verify.
var verify := false
var mode := ""
var shell
var job := 1
var stage := "register"
var seen_tick := 0
var kit := 0
var started := 0
var result := ""
var expected_flags := 0
var visit := 0
var vault_attempted := false
var station_origin := 0
var waiting_for := -1
# After the normal run, visit the daughter, driver, board, mill, inn,
# merchant and workshop using the player's actual keyboard shortcuts.
const VISITS := [0,8,6,2,3,4,5,5]
func errands() -> void:
	var c = shell.map_view
	var b = c.bell
	if waiting_for>=0:
		if b.rev<=waiting_for:
			return
		waiting_for = -1
		key(KEY_J,true)
		visit+=1
		if visit==VISITS.size():
			if b.socket!=1 or b.tempered!=1 or b.steps&279!=279:
				print("Chapter FAIL ",b.steps," ",b.socket," ",b.tempered)
				quit(1)
				return
			print("Chapter PASS letter, reunion, report, bread, inn, purchase and temper")
			stage = "park"
			shell._server_move(Vector2i(48,52))
			return
	var pick: int = VISITS[visit]
	if b.opened:
		return
	key(KEY_J,true)
	key(KEY_1+pick,true)
	if b.near(c):
		waiting_for = b.rev
		if pick==5:
			key(KEY_X,true)
			if visit==VISITS.size()-1:
				key(KEY_T,true)
				return
	key(KEY_ENTER,true)
	if waiting_for<0:
		stage = "walking_errand"



func _initialize() -> void:
	begin.call_deferred()

func begin() -> void:
	var args := OS.get_cmdline_user_args()
	mode = args[2] if args.size()==3 else ""
	verify = mode in ["--verify","--verify-new","--verify-resume","--verify-vault"]
	if args.size()<2 or not args[0].begins_with("127.0.0.1:") or not args[0].get_slice(":",1).is_valid_int() or int(args[1]) not in range(1,7):
		quit(1)
		return
	kit = int(args[1])
	job = [0,3,3,1,1,2,2][kit]
	shell = preload("res://scenes/Main.tscn").instantiate()
	root.add_child(shell)
	shell.host_edit.text = args[0]
	shell.login_edit.text = "road%d" % kit
	var key := OS.get_environment("LION_LOCAL_KEY")
	shell.pass_edit.text = key if key!="" else "temporary"
	shell.name_edit.text = "狮门%d" % kit
	shell.job_pick.select(shell.job_pick.get_item_index(job))
	started = Time.get_ticks_msec()
	if mode in ["--resume","--verify-resume"]:
		stage = "login"
		shell._on_login()
	else:
		shell._on_register()

func key(code: int, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.ctrl_pressed = stage in ["detour","guardian"] and code in [KEY_E,KEY_Q]
	ev.pressed = down
	ev.shift_pressed = code in [KEY_E,KEY_Q] and kit % 2 == 0 and kit!=4
	if shell.road.room == 0:
		shell._unhandled_input(ev)
	else:
		shell._input(ev)

func drive(frame: Dictionary) -> void:
	var p: Dictionary = frame.Players[0]
	if job != 3:
		key(KEY_SPACE,frame.Phase != "lock")
		key(KEY_S,job==2 and frame.Phase=="lock" and p.Cooldown>0)
		if frame.Phase=="lock" and frame.Left==6:
			key(KEY_SHIFT,true)
			key(KEY_SHIFT,false)
		return
	var y := 252
	if (frame.Breaks != 1 and frame.Phase in ["lock","dash"]) or (frame.Breaks == 1 and frame.Phase in ["aim","stun"]):
		y = 420
	key(KEY_S,p.At.Y<y)
	key(KEY_W,p.At.Y>y)
	key(KEY_SPACE,p.Charge<24)

func drive_well(frame: Dictionary) -> void:
	var p: Dictionary = frame.Players[0]
	var rescue: bool = kit%2==1 and frame.Phase=="drag" and frame.Well.Rescue==0
	var aim: bool = kit%2==1 and frame.Phase=="drag" and not rescue and p.At.Y<407
	key(KEY_E,rescue)
	key(KEY_S,aim)
	key(KEY_SPACE,not rescue and not aim and frame.Phase not in ["front","echo"] and (job!=3 or p.Charge<24))

func _process(_delta: float) -> bool:
	if shell == null or stage == "playing":
		return false
	if Time.get_ticks_msec()-started>(145000 if mode in ["--verify-new","--verify-vault"] else 75000):
		print("Online FAIL timeout ",stage," ",shell.log_box.text," tick=",seen_tick)
		quit(1)
		return false
	match stage:
		"login":
			if shell.phase=="roster" and not shell.roster.is_empty():
				stage = "create"
			elif shell.phase=="roster" and shell.roster_received:
				stage = "register"
			elif shell.phase=="idle" and shell.auth_error==1004:
				stage = "register"
				shell._on_register()
		"register":
			if shell.phase == "roster":
				stage = "create"
				shell._on_create()
		"create":
			if not shell.roster.is_empty():
				stage = "enter"
				shell.roster_list.select(0)
				shell._on_select()
		"enter":
			if shell.live_scene!=0 and shell.max_hp>0 and mode in ["--resume","--verify-resume"]:
				root.gui_release_focus()
				stage = "playing"
				if mode=="--verify-resume":
					var j = shell.map_view.journal
					var ok: bool = shell.map_view.map_key=="royalia" and shell.map_view.here==Vector2i(48,52) and j.relic==4 and j.sites==1 and j.owned&8 and shell.road_result.flags==29 and shell.map_view.bell.socket==1 and shell.map_view.bell.tempered==1 and shell.map_view.bell.steps&279==279
					print("Resume PASS position, gear, discoveries and outcomes" if ok else "Resume FAIL")
					shell.queue_free()
					quit(0 if ok else 1)
				else:
					print("PC beta character restored")
			elif verify and shell.live_scene!=0 and shell.map_view.map_key in ["arcana","sylvan"]:
				shell._server_move(Vector2i(48,3))
				stage = "south_gate"
			elif shell.live_scene!=0 and shell.map_view.here==Vector2i(48,28):
				root.gui_release_focus()
				if verify:
					stage = "smith" if kit==4 else "gate"
					key(KEY_F if kit==4 else KEY_G,true)
				else:
					stage = "playing"
					print("Town ready. M for map. From a starter city take the south gate to Mycenae.")
		"south_gate":
			if shell.map_view.map_key=="royalia":
				stage = "enter"
		"smith":
			if shell.map_view.here==Vector2i(27,34):
				key(KEY_E,true)
				key(KEY_E,false)
				stage = "gate"
				key(KEY_G,true)
		"gate":
			if shell.map_view.here==Vector2i(48,55) and shell._at_lion_gate():
				stage = "battle"
				if kit==4:
					print("Smith default ",shell.map_view.guide.kit())
				root.gui_release_focus()
				key(KEY_E,true)
				key(KEY_E,false)
		"battle":
			if shell.road.room==0 or seen_tick==shell.road.tick:
				return false
			var frame: Dictionary = shell.road_view.state
			var p: Dictionary = frame.Players[0]
			if p.ID != shell.live_cid or p.Kit.Job!=job or p.Kit.ID!=kit or not shell.road_view.visible:
				print("Online FAIL wrong actor")
				quit(1)
				return false
			seen_tick = frame.Tick
			if frame.Done:
				if frame.Bull>0 or p.HP!=3 or frame.Cart!=2 or (job==3 and frame.Breaks!=2):
					print("Online FAIL ",frame)
					quit(1)
					return false
				result = "job=%d kit=%d ticks=%d hp=%d gates=%d cart=%d" % [job,p.Kit.ID,seen_tick,p.HP,frame.Breaks,frame.Cart]
				stage = "reward"
				expected_flags = 3 if frame.Breaks>0 else 1
			else:
				drive(frame)
		"reward":
			if shell.road_result.flags==expected_flags:
				stage = "choice"
				key(KEY_F1 if kit%2 else KEY_F2,true)
		"choice":
			if shell.road_result.active == (1 if kit%2 else 2):
				stage = "camp"
				key(KEY_ENTER,true)
		"camp":
			if shell.road.room==0 and not shell.road_view.visible and shell.map_view.map_key=="grassland" and shell.map_view.here==Vector2i(8,32) and not shell.map_view.mobs.is_empty():
				if not shell.map_view.mobs.any(func(m): return m.get("move",0)==3):
					print("Online FAIL farming tactics missing")
					quit(1)
					return false
				stage = "chart"
				key(KEY_M,true)
		"chart":
			if shell.map_view.chart.opened:
				key(KEY_M,true)
				key(KEY_H,true)
				if mode=="--verify-vault":
					stage = "wreck"
					key(KEY_J,true)
					key(KEY_1,true)
					key(KEY_ENTER,true)
				elif kit==3:
					stage = "clue"
					key(KEY_N,true)
				else:
					stage = "walk"
					shell._server_move(Vector2i(9,32))
		"wreck":
			if shell.map_view.here==Vector2i(32,31):
				key(KEY_J,true)
				key(KEY_ENTER,true)
				stage = "carry"
		"carry":
			if shell.map_view.bell.carrying():
				key(KEY_ENTER,true)
				stage = "escort"
		"escort":
			if shell.map_view.here==Vector2i(8,32):
				key(KEY_J,true)
				key(KEY_ENTER,true)
				stage = "handoff"
		"handoff":
			if shell.map_view.bell.steps&64:
				print("Escort PASS")
				key(KEY_J,true)
				stage = "clue"
				key(KEY_N,true)
		"clue":
			if shell.map_view.here==Vector2i(24,40):
				stage = "find"
				key(KEY_E,true)
		"find":
			if shell.map_view.journal.sites==1 and shell.map_view.journal.owned&8:
				print("Farm clue found")
				stage = "station"
				shell._server_move(Vector2i(8,32))
		"station":
			if shell.map_view.here==Vector2i(8,32):
				station_origin = shell.move_origin
				key(KEY_I,true)
				key(KEY_F4,true)
				stage = "arrival"
		"arrival":
			# This stop is at the departure cell. Even a same-cell trip
			# invalidates old movement, so wait for the arrival snapshot.
			if shell.move_origin!=station_origin and shell.map_view.map_key=="grassland" and shell.map_view.here==Vector2i(8,32):
				print("Station PASS origin ",station_origin," -> ",shell.move_origin)
				stage = "walk"
				shell._server_move(Vector2i(9,32))
		"walk":
			if shell.map_view.here==Vector2i(9,32):
				stage = "stored"
				key(KEY_T,true)
		"stored":
			if shell.road_result.active==0:
				stage = "well"
				seen_tick = 0
				key(KEY_Q,true)
				key(KEY_Q,false)
		"well":
			if shell.road.room==0 or seen_tick==shell.road.tick:
				return false
			var frame: Dictionary = shell.road_view.state
			seen_tick = shell.road.tick
			if not shell.road.in_well or frame.Players[0].Kit.ID!=kit:
				print("Online FAIL wrong well kit")
				quit(1)
				return false
			if not frame.Done:
				drive_well(frame)
			elif frame.Bull!=0 or frame.Well.Open!=(kit%2==1) or frame.Well.Rescue!=(1 if kit%2 else 2):
				print("Online FAIL well ",frame)
				quit(1)
			else:
				stage = "settled"
				result += " well=%d rescue=%d side=%s" % [seen_tick,frame.Well.Rescue,str(frame.Well.Open)]
		"settled":
			if shell.road_result.flags==(expected_flags | (28 if kit%2 else 4)) and shell.road_result.active==0:
				stage = "home" if kit%2 else "back"
				key(KEY_ENTER,true)
		"back":
			if shell.road.room==0 and shell.map_view.map_key=="grassland" and shell.map_view.here==Vector2i(9,32):
				stage = "return"
				if expected_flags==3:
					key(KEY_R,true)
				else:
					key(KEY_PAGEUP,true)
		"return":
			if expected_flags==1 and shell.map_view.here==Vector2i(5,32):
				key(KEY_E,true)
				stage="home"
			elif expected_flags==3 and shell.map_view.map_key=="royalia":
				stage="home"
		"errands":
			errands()
		"walking_errand":
			var target: Vector2i = shell.map_view.approach(shell.map_view.bell.at(VISITS[visit]))
			if shell.map_view.here==target:
				stage = "errands"
		"park":
			if shell.map_view.here==Vector2i(48,52):
				print("Online PASS ",result," chapter saved")
				shell.queue_free()
				quit(0)
		"vault_gate":
			if shell.map_view.here==Vector2i(48,55) and shell._at_lion_gate():
				stage = "detour"
				key(KEY_E,true)
				key(KEY_E,false)
		"detour":
			if shell.map_view.map_key=="grassland" and shell.map_view.here==Vector2i(8,32) and shell.map_view.bell.ready:
				stage = "guardian"
				seen_tick = -1
				key(KEY_Q,true)
				key(KEY_Q,false)
		"guardian":
			if shell.road.room==0 or seen_tick==shell.road.tick:
				return false
			var frame: Dictionary = shell.road_view.state
			seen_tick = shell.road.tick
			if frame.Vault.is_empty() or frame.Done:
				print("Vault FAIL ",frame.Well)
				quit(1)
				return false
			if frame.Well.Stage!="sluice":
				for k in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SPACE]:
					key(k,false)
				if frame.Vault.Plates!=3:
					quit(1)
					return false
				stage = "well"
				return false
			var p: Dictionary = frame.Players[0]
			var target: Dictionary = frame.Objects[1 if frame.Vault.Plates==1 else 0].At
			if frame.Phase!="bait":
				target = {"X":735,"Y":335}
			key(KEY_D,target.X-p.At.X>7)
			key(KEY_A,target.X-p.At.X < -7)
			key(KEY_S,target.Y-p.At.Y>7)
			key(KEY_W,target.Y-p.At.Y < -7)
			key(KEY_SPACE,frame.Phase=="stun" and frame.Vault.Plates==3)
		"home":
			if shell.map_view.map_key=="royalia" and shell.map_view.here==Vector2i(48,52):
				if mode=="--verify-vault":
					var b = shell.map_view.bell
					if not b.ready:
						return false
					if not vault_attempted:
						vault_attempted = true
						stage = "vault_gate"
						key(KEY_G,true)
						return false
					if b.vaults!=1 or b.best<=0 or b.bronze!=8:
						print("Vault FAIL ",b.record()," bronze=",b.bronze)
						quit(1)
						return false
					print("Vault PASS ",b.record())
				if mode=="--verify-new" and shell.map_view.journal.relic!=4:
					if not shell.map_view.journal.opened:
						key(KEY_I,true)
						key(KEY_4,true)
					return false
				if mode=="--verify-new":
					if shell.map_view.journal.opened:
						key(KEY_I,true)
					stage = "errands"
					return false
				print("Online PASS ",result," gear=",shell.road_result.tool," route=",expected_flags," back in town")
				shell.queue_free()
				quit(0)
	return false
