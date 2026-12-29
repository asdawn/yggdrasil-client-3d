extends Node

const ROOT := "res://../../art/audio/"
# Headless simulations have no output device. Tests opt into dummy playback.
var playback_enabled := DisplayServer.get_name() != "headless"
var music := AudioStreamPlayer.new()
var air := AudioStreamPlayer.new()
var drums := AudioStreamPlayer.new()
var effects := {}
var track := ""
var muted := false
var danger := 0
var fade: Tween
var dynamics: Tween

func _ready() -> void:
	for layer in [music,air,drums]:
		add_child(layer)
	for key in ["step","hit","silk","echo","loot","slash","hurt_hero","hurt_warrior_m","hurt_mage_f","hurt_archer_f","hurt_beast"] + preload("res://view/loot.gd").SOUNDS:
		var player := AudioStreamPlayer2D.new()
		player.stream = AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(ROOT + key + ".wav"))
		player.max_polyphony = 3
		player.max_distance = 1650
		player.volume_db = -12 if key=="step" else -8
		add_child(player)
		effects[key] = player

func loop_layer(layer: AudioStreamPlayer, key: String) -> void:
	var stream := AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(ROOT+key+".wav"))
	if stream:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = roundi(stream.get_length()*stream.mix_rate)
		layer.stream = stream
		layer.play()
		layer.stream_paused = muted

func select(zone: String) -> void:
	if not playback_enabled:
		return
	var next := "grassland"
	if zone in ["royalia","arcana","sylvan"]:
		next = "royalia"
	elif zone in ["cave", "tower", "wasteland", "sands","shadowmoor"]:
		next = "cave"
	if track == next:
		return
	var stream := AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(ROOT + next + ".ogg"))
	if stream == null:
		return
	stream.loop = true
	track = next
	if fade:
		fade.kill()
	fade = create_tween()
	if music.playing:
		fade.tween_property(music, "volume_db", -48.0, 0.35)
	fade.tween_callback(func():
		music.stream = stream
		music.volume_db = -48
		music.play()
		music.stream_paused = muted
		air.volume_db = -24
		loop_layer(air,"drops" if next=="cave" else "breeze")
		# Start on the same downbeat, even when entering at exploration volume.
		drums.stop()
		if next!="royalia":
			drums.volume_db = [-80,-16,-10][danger]
			loop_layer(drums,"depth" if next=="cave" else "rush")
	)
	fade.tween_property(music,"volume_db",-8.0,0.8)

func battle(level: int) -> void:
	if danger==level or not playback_enabled:
		return
	danger = clampi(level,0,2)
	if dynamics:
		dynamics.kill()
	dynamics = create_tween().set_parallel()
	dynamics.tween_property(drums,"volume_db",float([-80,-16,-10][danger]),0.23)
	dynamics.tween_property(air,"volume_db",-24.0 if not danger else -34.0,0.36)

func cue(key: String, x:=640.0) -> void:
	var player: AudioStreamPlayer2D = effects.get(key)
	if playback_enabled and not muted and player and player.stream and (not player.playing or key.begins_with("pick_")):
		player.position = Vector2(clampf(x,0,1280),360)
		player.play()

func toggle() -> void:
	muted = not muted
	for layer in [music,air,drums]:
		layer.stream_paused = muted
	if muted:
		for player in effects.values():
			player.stop()

func _exit_tree() -> void:
	for tween in [fade,dynamics]:
		if tween:
			tween.kill()
	for player in effects.values()+[music,air,drums]:
		player.stop()
