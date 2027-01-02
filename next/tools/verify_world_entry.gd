extends SceneTree
## No network or save file. Force gaps between the messages which localhost
## usually delivers together, then exercise cancellation and re-entry.
func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	var game=load("res://online.tscn").instantiate()
	root.add_child(game)
	var s=game.shell
	var arrival=game.arrival
	await process_frame
	assert(arrival and not arrival.visible and s.entrance.atlas.is_visible_in_tree())
	assert(not s.map_view.is_visible_in_tree())
	s.enter_cid=17
	for i in 3:
		await process_frame
		assert(arrival.visible and not s.visible and not game.active)
	# Server acknowledges entry before sending the actor and the scene.
	s.enter_cid=0
	s.live_cid=17
	s.live_scene=9
	s.map_view.map_key="royalia"
	s._gate_chrome()
	assert(s.map_view.visible)
	for i in 3:
		await process_frame
		assert(arrival.visible and not s.map_view.is_visible_in_tree() and not game.active)
	s.max_hp=240
	s.terrain_digest="obsolete"
	await process_frame
	assert(arrival.visible and "版本不符" in arrival.caption.text)
	assert(not s.map_view.is_visible_in_tree())
	s.terrain_digest=game.digest
	s.collecting_people=true
	await process_frame
	assert(arrival.visible and not game.active and not s.visible)
	arrival.started-=11000
	await process_frame
	assert("Esc" in arrival.caption.text)
	var cancel:=InputEventKey.new()
	cancel.pressed=true
	cancel.keycode=KEY_ESCAPE
	game._input(cancel)
	await process_frame
	assert(not arrival.visible and not s.live_cid and s.entrance.atlas.is_visible_in_tree())
	s.enter_cid=17
	await process_frame
	assert(arrival.visible)
	s._lost_connection()
	await process_frame
	assert(not arrival.visible and s.visible and not s.map_view.is_visible_in_tree())
	# Scene replacement uses the same lifecycle even when HP is already known.
	game.set_process(false)
	s.live_cid=17
	s.live_scene=10
	s.collecting_people=false
	assert(arrival.update_scene(s,true,"") and arrival.visible)
	await process_frame
	assert(not arrival.update_scene(s,true,"") and arrival.visible)
	await process_frame
	assert(not arrival.update_scene(s,true,"") and not arrival.visible)
	assert(not arrival.update_scene(s,true,"") and not arrival.visible)
	s.map_view.map_key="sylvan"
	assert(arrival.update_scene(s,true,"") and arrival.visible)
	assert(arrival.atlas.current=="sylvan")
	print("ATLAS RECOVERY PASS")
	quit()
