extends SceneTree
const Gait = preload("res://view/gait.gd")
const Rig = preload("res://view/traveler.gd")
const Art = preload("res://view/journey_art.gd")
const TYPES := ["hero","warrior_m","mage_f","archer_f"]
var rig := Rig.new()
var board := Node2D.new()
var view := 0
var errors := 0
var folder := ""
var phase := 0.0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(folder)
	verify.call_deferred()


func check(passed: bool, msg: String) -> void:
	if not passed:
		push_error(msg)
		errors += 1


func verify() -> void:
	for run in [0.0,1.0]:
		var stride := lerpf(Gait.WALK_STRIDE,Gait.RUN_STRIDE,run)
		var origin := Gait.foot(0.0,1.0,run)
		for j in 100:
			var t := j/100.0
			var foot := Gait.foot(t,1.0,run)
			check(absf(foot.x)<34.0,"compact stride")
			if t<lerpf(Gait.WALK_SUPPORT,Gait.RUN_SUPPORT,run):
				check(absf(origin.x-foot.x-t*stride)<0.001 and foot.y==0.0,"planted sole")
			check(foot.is_equal_approx(Gait.foot(t+1.0,1.0,run)),"cycle seam")
	for run in [0.0,1.0]:
		var first := Gait.foot(0,1,run,true)
		var last := Gait.foot(lerpf(Gait.WALK_SUPPORT,Gait.RUN_SUPPORT,run),1,run,true)
		check(first.x<25 and first.x<absf(last.x),"compact forward landing")
		for j in 100:
			var t := j/100.0
			var foot := Gait.foot(t,1,run,true)
			if t<lerpf(Gait.WALK_SUPPORT,Gait.RUN_SUPPORT,run):
				check(absf(first.x-foot.x-t*Gait.stride_length(run,true))<0.001 and foot.y==0,"short stride contact")
			check(foot.is_equal_approx(Gait.foot(t+1,1,run,true)),"short cycle seam")
	var g := Gait.new()
	g.step(0,8,85,false,Vector2i.RIGHT)
	var current := g.sample(7.6)
	g.step(7.6,5,85,true,Vector2i.DOWN)
	check(current.is_equal_approx(g.sample(7.6)),"phase and heading continuous on early step")
	check(g.sample(11).z==1.0 and g.weight(16.0)==0.0,"run and stop")
	root.add_child(board)
	board.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	board.draw.connect(draw)
	for v in 5:
		view = v
		board.queue_redraw()
		await process_frame
		if folder!="":
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_png(folder.path_join("pose%d.png"%v))==OK,"screenshot")
	board.queue_free()
	await process_frame
	print("Locomotion errors=",errors)
	quit(int(errors!=0))


func draw() -> void:
	board.draw_rect(Rect2(0,0,1280,720),Color("6c655c"))
	for row in TYPES.size():
		for i in 7:
			var at := Vector2(93+180*i,170+178*row)
			board.draw_line(at+Vector2(-80,0),at+Vector2(80,0),Color("efc38785"),1.0)
			var angle := i*PI/4.0 if view==0 else PI/2.0
			if view>=3:
				angle = 0.0
			var sample := Vector4(phase+i/7.0,float(view!=0),float(view in [2,4]),angle)
			Art.shadow(board,at,164.0)
			rig.draw(board,TYPES[row],at,164.0,sample,0)
