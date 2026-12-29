extends SceneTree

const Art = preload("res://field_art.gd")
const Plates = preload("res://plates.gd")
var failures := 0
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func run() -> void:
	var shell := preload("res://scenes/Main.tscn").instantiate()
	root.add_child(shell)
	var view = shell.map_view
	for id in ["warrior_m", "warrior_f", "mage_m", "mage_f", "archer_f", "archer_f_b", "hero"]:
		for state in ["idle", "walk", "cast", "hit", "down"]:
			var pose := Art.pose(id, state, Vector2i.ZERO)
			var hd: bool = id in Art.HD and state in ["idle", "walk", "cast"]
			var dims := Vector2(192, 256) if hd else Vector2(96, 128)
			check(pose != null and pose.get_size() == dims, id + state)
			if hd and state == "walk":
				var other := Art.pose(id, state, Vector2i.ZERO, true)
				check(other != null and other != pose and other.get_size() == dims, id + " stride")
	for x in range(-1, 2):
		for y in range(-1, 2):
			for state in ["idle", "walk"]:
				check(Art.pose("warrior_m", state, Vector2i(x, y)) != null, state)
	for mob in view.mobs:
		check(mob.art==mob.name if mob.name in Art.FRONTIER else mob.name in Art.FAMILIES[mob.art], mob.name)
	for kind in Art.FAMILIES.keys() + ["healer", "smith", "trader"]:
		check(Plates.get_tex("art/actor/%s.png" % kind) != null, kind)
	check(Plates.get_tex("art/scene/terrain.png").get_size() == Vector2(768, 768), "terrain")
	for cue in ["step", "hit"]:
		check(view.sound.effects[cue].stream.mix_rate == 48000, cue)
	view.sound.playback_enabled = true
	for zone in ["royalia", "cave", "grassland"]:
		view.open_at(zone, view.BIRTH[zone])
		await create_timer(0.55).timeout
		var player = view.sound.music
		check(player.playing and player.stream.loop and view.sound.track == zone, zone)
		check(absf(player.stream.get_length() - {"royalia": 43.636, "grassland": 40.0, "cave": 48.0}[zone]) < 0.05, zone + " length")
	view.sound.toggle()
	check(view.sound.music.stream_paused, "mute")
	view.sound.toggle()
	check(not view.sound.music.stream_paused, "unmute")
	shell._use_face(2)
	check(view.identity == "mage_f", "mage")
	view.open_at("grassland", Vector2i(24, 30))
	view.move_to(Vector2i(24, 31))
	check(view.action() == "walk", "stride")
	check(view.player_swing(view.tick_now) and view.action() == "cast", "attack")
	for i in range(1, 9):
		view.advance(view.tick_now + 1)
	check(view.action() == "idle" and view.mob_at(24, 32).hp == 56, "local hit")
	shell.max_hp = 100
	shell._update_hp(100)
	shell._update_hp(80)
	check(view.action() == "hit", "damage")
	shell._update_hp(0)
	check(view.action() == "down", "down")
	shell._update_hp(100)
	check(not view.down, "revive")
	shell.live_scene = 23
	view.reset_pose()
	shell._on_frame(shell.MSG_CAST, shell._u32(1, 22) + shell._u8(6, 1))
	check(view.action() == "idle", "stale cast")
	shell._on_frame(shell.MSG_CAST, shell._u32(1, 23) + shell._u8(6, 1))
	check(view.action() == "cast", "server cast")
	view.reset_pose()
	shell._on_frame(shell.MSG_HIT, shell._u32(1, 23) + shell._u32(5, 0) + shell._u16(8, 1) + shell._u32(11, 100))
	check(view.action() == "cast" and shell.hp == 100, "basic strike miss")
	shell.queue_free()
	await create_timer(0.25).timeout
	print("Field art checks=%d fails=%d" % [checks, failures])
	quit(1 if failures else 0)
