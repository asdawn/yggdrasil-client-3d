extends SceneTree
const Beast = preload("res://view/fauna.gd")
const Traveler = preload("res://view/traveler.gd")
const Plates = preload("res://plates.gd")
const Art = preload("res://field_art.gd")
var rig := Traveler.new()
var board := Node2D.new()
var page := 0
var folder := ""
var errors := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(folder)
	verify.call_deferred()


func check(ok: bool, reason: String) -> void:
	if not ok:
		errors += 1
		push_error(reason)


func verify() -> void:
	for kind in Art.FAMILIES:
		var sheet := Plates.get_tex("art/fauna/"+kind+".png")
		check(sheet!=null,kind+" atlas")
		if sheet==null:
			continue
		for row in Beast.Sheets.FRAMES[kind]:
			check(row.size()==6,kind+" strips")
			for rect: Rect2 in row:
				check(Rect2(Vector2.ZERO,sheet.get_size()).encloses(rect) and rect.get_area()>4000,kind+" bounds")
	for i in 8:
		var screen := Vector2.DOWN.rotated(-i*PI/4.0).round().normalized()
		rig.front = screen.y
		rig.flip = -1 if screen.x<0 else 1
		rig.blade.setup(Vector2.ZERO,i*PI/4.0,rig.flip,true,1.0)
		rig.blade.grip(Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,0.5)
		var tip := Vector2.DOWN.rotated(rig.blade.angle(0.5))*Vector2(rig.flip,1)
		check(tip.dot(screen)>0.999,"blade passes through heading %d"%i)
		check(rig.right_limb(-rig.flip) and not rig.right_limb(rig.flip),"right hand %d"%i)
		if i in [2,6]:
			var ready := Vector2.DOWN.rotated(rig.blade.angle(0.0))
			check(ready.y<0.0 and ready.x>0.0,"forward high guard")
			var target := Vector2(85,-34)
			var high := rig.blade.grip(Vector2(0,-120),Vector2.ZERO,target,0.23)
			var wrist := rig.blade.grip(Vector2(0,-120),Vector2.ZERO,target,0.5)
			var raised := high+Vector2.DOWN.rotated(rig.blade.angle(0.23))*70
			var strike := wrist+Vector2.DOWN.rotated(rig.blade.angle(0.5))*70
			check(raised.y<strike.y-85 and strike.distance_to(target)<14,"overhead cut reaches a wolf from either side")
	var gait := preload("res://view/gait.gd").new()
	gait.alert(3)
	check(gait.weapon(3)==0.0 and gait.weapon(7)>0.0 and gait.weapon(12)==1.0,"drawing")
	check(gait.weapon(35)==1.0 and gait.weapon(47)==0.0,"sheathe after combat")
	gait.alert(52)
	var before_draw := gait.weapon(90)
	gait.alert(90)
	check(is_equal_approx(before_draw,gait.weapon(90)),"reversing a partial draw")
	var track := Beast.new()
	var m := {"x":5,"y":8,"wind":0,"art":"wolf","slot":1}
	track.update(m,Vector2i(3,8),0,2000)
	m.x = 4
	track.update(m,Vector2i(3,8),10,2000)
	track.update(m,Vector2i(3,8),14,2000)
	check(track.position(15)==Vector2(4.5,8) and track.heading.x<0,"repeat preserves movement")
	var before := track.position(17)
	m.y = 9
	track.update(m,Vector2i(3,8),17,2000)
	check(track.position(17)==before and track.heading.y<0,"turn preserves visible position")
	m.wind = 4
	m.aim = Vector2i(5,9)
	track.update(m,Vector2i(3,8),28,2000)
	check(track.heading==Vector2.RIGHT and track.frame(m,28)==4,"locked windup faces aim")
	m.wind = 0
	track.update(m,Vector2i(3,8),32,2000)
	check(track.frame(m,33)==5 and track.frame(m,37)==2 and track.frame(m,39)==0,"strike and recovery")
	root.add_child(board)
	board.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	board.draw.connect(draw)
	for i in 8:
		page = i
		board.queue_redraw()
		await process_frame
		if folder!="":
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_png(folder.path_join("motion%d.png"%i))==OK,"capture")
	board.queue_free()
	await process_frame
	print("Field motion errors=",errors)
	quit(int(errors!=0))


func draw() -> void:
	board.draw_rect(Rect2(0,0,1280,720),Color("38505a"))
	if page==0:
		for row in 4:
			for i in 8:
				var at := Vector2(83+158*i,168+177*row)
				var pose := Vector4(0.32,float(row==0),0,i*PI/4.0)
				rig.draw(board,"hero" if row!=3 else "warrior_m",at,141,pose,0,[-1.0,-1.0,0.5,0.5][row],false,Vector2.ZERO,float(row>0))
		return
	if page>=6:
		for j in 5:
			var name: String = Art.FRONTIER[(page-6)*5+j]
			board.draw_string(ThemeDB.fallback_font,Vector2(20,89+j*141),name,HORIZONTAL_ALIGNMENT_LEFT,158,21,Color.WHITE)
			for i in 5:
				Beast.sprite(board,name,Vector2(242+i*216,141+j*141),116,Vector2.RIGHT,[0,1,3,4,5][i])
		return
	if page>=4:
		for r in 3:
			for i in 6:
				var at := Vector2(108+210*i,226+237*r)
				var face := PI/2.0 if r!=2 else -PI/2.0
				var pose := Vector4(0.32,0.0,0.0,face)
				var time := -1.0 if r==0 else float([0.0,0.23,0.38,0.50,0.66,0.92][i])
				var target := Vector2(85 if r!=2 else -85,-34)
				if r!=0:
					board.draw_circle(at+target,9,Color("cf9650"))
				rig.draw(board,"hero" if page==4 else "warrior_m",at,170,pose,0,time,false,target,i/5.0 if r==0 else 1.0)
		return
	for j in 5:
		var index := (page-1)*5+j
		if index>=Art.FAMILIES.size():
			break
		var id: String = Art.FAMILIES.keys()[index]
		for i in 8:
			var at := Vector2(83+158*i,139+143*j)
			Beast.sprite(board,id,at,119,Vector2.DOWN.rotated(-i*PI/4.0).round(),[0,1,3,4,0,5,2,3][i])
