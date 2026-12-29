extends SceneTree
## Reproducible 15-second tour through the same scene and local interactions.
func _initialize():
	play.call_deferred()

func play():
	var game=load("res://sanctuary.tscn").instantiate()
	game.touring=true
	root.add_child(game)
	for frame in 450:
		match frame:
			33: game.choose(1)
			65: game.engage(game.beasts[1])
			94: game.engage(game.beasts[1])
			116: game.choose(2)
			145: game.engage(game.beasts[0])
			173: game.engage(game.beasts[0])
			198: game.choose(0)
			209: game.engage(game.loot[0])
			249: game.engage(game.beasts[2])
			302: game.engage(game.beasts[2])
			330:
				game.choose(1)
				game.engage(game.vendors[2])
			395:
				game.choose(2)
				game.move_to(Vector3(5.,0.,.5))
		await process_frame
	quit()
