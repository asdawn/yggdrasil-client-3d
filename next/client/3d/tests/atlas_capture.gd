extends SceneTree

const Atlas=preload("res://world_map.gd")

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var map:=Atlas.new()
	root.add_child(map)
	var args:=OS.get_cmdline_user_args()
	assert(Atlas.MAPS.size()==Atlas.LEVELS.size() and Atlas.MAPS.size()==Atlas.BANDS.size())
	for i in Atlas.MAPS.size():
		assert(Rect2(0,0,1280,720).encloses(Atlas.label_rect(i)))
		for j in i:
			assert(not Atlas.label_rect(i).grow(3).intersects(Atlas.label_rect(j)))
		if i>=3:
			var band:Vector2i=Atlas.LEVELS[i]
			assert(Atlas.recommended(i,band.x) and Atlas.recommended(i,band.y))
			assert(not Atlas.recommended(i,band.x-1) and not Atlas.recommended(i,band.y+1))
	for level in range(1,201):
		var places:=0
		for i in Atlas.MAPS.size():
			places+=int(Atlas.recommended(i,level))
		assert(places>0)
	assert(Atlas.legs("royalia","cave")==2 and Atlas.legs("sylvan","sands")==2)
	if args.size()>1:
		map.current="royalia"
		map.player_level=int(args[1])
	if args.size()>2:
		var focus:=Atlas.MAPS.find(args[2])
		assert(focus>=0)
		map.point_at(Atlas.CENTERS[focus])
		assert(map.hovered==focus)
		map.point_at(Vector2.ZERO)
		assert(map.hovered==-1)
		map.point_at(Atlas.CENTERS[focus])
	await process_frame
	await RenderingServer.frame_post_draw
	var err:=root.get_texture().get_image().save_png(args[0])
	print("ATLAS PASS 12 regions, 200 levels, bounds, hover, travel")
	quit(err)
