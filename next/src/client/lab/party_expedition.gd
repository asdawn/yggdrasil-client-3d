extends SceneTree
## Two or three independent Main scenes and TCP connections in one headless runner.
## Only use the temporary server created by tools/play_online.py.
var party := []
var seats := 3
var target := 1
var phase := "connect"
var code := KEY_E
var started := 0
var previous := 0
var saw_echo := false
var saw_charge := false
var saw_cover := false
var saw_chill := false
var saw_vault := false

func _initialize() -> void:
	begin.call_deferred()

func begin() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()==2 and args[1]=="--duo":
		seats = 2
	if args.size() not in [1,2] or not args[0].begins_with("127.0.0.1:") or not args[0].get_slice(":",1).is_valid_int():
		quit(1)
		return
	started = Time.get_ticks_msec()
	for i in seats:
		var c := preload("res://scenes/Main.tscn").instantiate()
		root.add_child(c)
		c.host_edit.text = args[0]
		c.login_edit.text = "party%d" % i
		c.pass_edit.text = "temporary"
		c.name_edit.text = "守门%d" % i
		c.job_pick.select(c.job_pick.get_item_index(i+1))
		c._on_register()
		party.append(c)

func press(c, key: int, down := true) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.pressed = down
	if c.road.room:
		c._input(ev)
	else:
		c._unhandled_input(ev)

func _process(_delta: float) -> bool:
	if party.size()!=seats:
		return false
	if Time.get_ticks_msec()-started>55000:
		for c in party:
			print("Party FAIL ",phase," ",c.live_cid," map=",c.map_view.map_key," candidates=",c.formation.candidates," members=",c.formation.members," invite=",c.invite_party," room=",c.road.room," ",c.log_box.text.right(160))
		quit(1)
		return false
	var lead = party[0]
	match phase:
		"connect":
			if party.all(func(c): return c.phase=="roster"):
				phase = "create"
				for c in party:
					c._on_create()
		"create":
			if party.all(func(c): return c.roster.size()==1):
				phase = "enter"
				for c in party:
					c.roster_list.select(0)
					c._on_select()
		"enter":
			if party.all(func(c): return c.max_hp>0 and c.live_scene!=0):
				for c in party:
					if c.map_view.map_key in ["sylvan","arcana"]:
						c._server_move(Vector2i(48,3))
				phase = "meet"
		"meet":
			if party.all(func(c): return c.live_cid!=0 and c.people_rows.size()==seats-1):
				root.gui_release_focus()
				press(lead,KEY_P)
				if not lead.party_bar.visible:
					print("Party FAIL inaccessible create button")
					quit(1)
				lead.party_btn.pressed.emit()
				phase = "invite"
		"invite":
			if lead.party_id!=0 and lead.formation.members.size()==target:
				var picker: OptionButton = lead.formation.picker
				for i in picker.item_count:
					if picker.get_item_metadata(i)==party[target].live_cid:
						picker.select(i)
						lead.party_btn.pressed.emit()
						phase = "accept"
						break
		"accept":
			var guest = party[target]
			if guest.invite_party==lead.party_id and guest.party_bar.visible:
				if lead.invite_party!=0 or guest.party_btn.text!="入队":
					print("Party FAIL invitation direction")
					quit(1)
				guest.party_btn.pressed.emit()
				target += 1
				phase = "invite" if target<seats else "walk"
		"walk":
			if party.all(func(c): return c.party_id==lead.party_id and c.formation.members.size()==seats):
				phase = "gate"
				for c in party:
					press(c,KEY_G)
		"gate":
			if party.all(func(c): return c.map_view.here==Vector2i(48,55)):
				phase = "assemble"
				press(lead,code)
		"assemble":
			if lead.road.tick>=23 and lead.road_view.state.Waiting==seats:
				phase = "start"
				press(party[1],code)
				if seats==3:
					press(party[2],code)
		"start":
			if party.all(func(c): return c.road.room>previous and c.road_view.state.Players.size()==seats):
				previous = lead.road.room
				for c in party:
					var s: Dictionary = c.road_view.state
					if c.road.room!=previous or s.Waiting!=0 or s.Players[0].ID!=c.live_cid or c.road.in_well!=(code==KEY_Q):
						print("Party FAIL inconsistent seats")
						quit(1)
				phase = "resume"
				party.back().tcp.disconnect_from_host()
		"resume":
			if party.back().tcp.get_status()==StreamPeerTCP.STATUS_CONNECTED and party.back().road.room==previous and party.back().road.tick>30:
				print("Party reconnected room=",previous," tick=",party.back().road.tick)
				if not party.all(func(c): return c.road.tech_enabled):
					print("Party FAIL no techniques")
					quit(1)
					return true
				if code==KEY_E:
					press(lead,KEY_F)
					press(lead,KEY_F,false)
					if seats==3:
						press(party[2],KEY_F)
						press(party[2],KEY_F,false)
				phase = "fight"
		"fight":
			if code==KEY_E and not saw_cover:
				saw_cover = party.all(func(c):
					return c.road_view.state.Players.any(func(member):
						return member.ID==lead.live_cid and member.TechCD>0 and member.Cover>0))
				if saw_cover:
					print("Party confirmed shared cover")
			if code==KEY_E:
				if seats==3 and not saw_vault:
					saw_vault = party.all(func(c):
						return c.road_view.state.Players.any(func(member):
							return member.Kit.Job==3 and member.TechCD>0 and member.At.Y==323))
				if not saw_chill:
					saw_chill = party.all(func(c): return c.road_view.state.ChillUntil>c.road.tick)
			saw_echo = saw_echo or lead.road_view.state.Phase=="echo"
			saw_charge = saw_charge or lead.road_view.state.Phase=="dash"
			for c in party:
				var s: Dictionary = c.road_view.state
				if not s.Done:
					var p: Dictionary = s.Players[0]
					var guarding: bool = code==KEY_E and p.Kit.Job==1 and s.Phase=="lock"
					press(c,KEY_SPACE,not guarding and (p.Kit.Job!=3 or p.Charge<24))
					if code==KEY_E and p.Kit.Job==2 and s.Phase=="lock" and p.TechCD==0 and p.Power>=2 and p.Recovery<=1:
						press(c,KEY_F)
						press(c,KEY_F,false)
					if guarding and s.Left==5 and not p.Guard:
						press(c,KEY_SHIFT)
						press(c,KEY_SHIFT,false)
			if party.all(func(c): return c.road_view.state.Done):
				var tick: int = lead.road.tick
				if not party.all(func(c): return c.road.tick==tick and c.road_view.state.Bull==0):
					print("Party FAIL wrong terminal frame")
					quit(1)
				if code==KEY_E:
					print("Party techniques cover=",saw_cover," chill=",saw_chill," vault=",saw_vault)
					if not saw_chill or (seats==3 and not saw_vault):
						print("Party FAIL techniques")
						quit(1)
						return true
				print("Joint victory room=",previous," tick=",tick)
				phase = "result"
		"result":
			var needed := 1 if code==KEY_E else 5
			if party.all(func(c): return (c.road_result.flags & needed)==needed and c.road_result.receipt!=""):
				if not saw_cover or not saw_charge or (code==KEY_Q and not saw_echo):
					print("Party FAIL skipped a signature attack")
					quit(1)
				phase = "return"
				for c in party:
					press(c,KEY_ENTER)
		"return":
			if party.all(func(c): return c.road.room==0 and c.map_view.map_key=="grassland" and c.map_view.here==Vector2i(8,32)):
				if code==KEY_E:
					phase = "equip"
					for c in party:
						press(c,KEY_I)
						if not c.map_view.journal.opened:
							print("Party FAIL journal")
							quit(1)
						press(c,KEY_1)
				else:
					print("Party PASS ",seats," professions joined, defeated both bosses and left together")
					for c in party:
						c.queue_free()
					quit(0)
		"equip":
			if party.all(func(c): return c.map_view.journal.relic==1):
				for c in party:
					print("Equipped ",c.map_view.journal.names[0]," ",c.map_view.journal.receipt)
					press(c,KEY_I)
				code = KEY_Q
				phase = "assemble"
				press(lead,code)
	return false
