extends SceneTree
## Run against a staged 3D client. Optionally pass -- <screenshot directory>.
## Feed the same equipment_ready signal as MSG_END and send real GUI events.
var game
var folder:String

func _initialize():
	create_timer(60.).timeout.connect(quit.bind(1))
	run.call_deferred()

func shot(name_:String):
	await process_frame
	await process_frame
	if folder and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(folder.path_join(name_+".png"))==OK)

func mouse(bag,point:Vector2,down:bool) -> void:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=down
	event.position=bag.get_global_transform_with_canvas()*point
	root.push_input(event,true)

func click(bag,point:Vector2) -> void:
	mouse(bag,point,true)
	mouse(bag,point,false)

func inspect_page(bag) -> void:
	var s=game.shell
	var figure=bag.figure
	var field=game.live_avatar()
	var body=figure.actor
	assert(body and body!=field and body.skeleton!=field.skeleton)
	assert(body.styles==field.styles and body.main_hand.visible==field.main_hand.visible)
	assert(not body.is_processing() and figure.own_world_3d)
	for slot in bag.DOLL:
		var box:Rect2=bag.rect_for(slot)
		assert(bag.at(box.get_center())==slot and not figure.RESET.intersects(box))
		for other in bag.DOLL:
			assert(other==slot or not box.intersects(bag.rect_for(other)))
	var look:float=figure.pivot.rotation.y
	var pose:Transform3D=field.transform
	var move:=InputEventMouseMotion.new()
	var center:Vector2=figure.FRAME.get_center()
	var selected:int=bag.selected
	mouse(bag,center,true)
	move.position=bag.get_global_transform_with_canvas()*(center+Vector2(77,0))
	move.relative=Vector2(77,0)
	move.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(move,true)
	assert(figure.dragging)
	mouse(bag,center+move.relative,false)
	assert(not figure.dragging and not is_equal_approx(look,figure.pivot.rotation.y))
	assert(field.transform==pose and bag.selected==selected)
	if s.live_job==1 and s.live_sex==1:
		await shot("rotate")
	click(bag,figure.RESET.get_center())
	assert(is_equal_approx(look,figure.pivot.rotation.y))
	if s.live_job==2:
		var off:Dictionary=bag.equipped[2]
		var original:int=off.tpl
		off.tpl=1016001
		s.equipment_ready.emit()
		s._sync_bag()
		assert(body.off_seal.visible and field.off_seal.visible)
		assert(not body.off_default.visible and not field.off_default.visible)
		assert(body.off_hand==body.off_seal and field.off_hand==field.off_seal)
		await shot("wizard_seal")
		off.tpl=original
		s.equipment_ready.emit()
		s._sync_bag()
		assert(body.off_hand.visible and field.off_hand.visible)
		assert(not body.off_seal.visible and not field.off_seal.visible)
	if s.live_job!=90:
		click(bag,bag.rect_for(4).get_center())
		assert(bag.selected==4)
		var chest:Dictionary=bag.equipped[4]
		var signature:Array=figure.signature.duplicate(true)
		chest.dur-=1
		s.equipment_ready.emit()
		s._sync_bag()
		assert(body==figure.actor and figure.signature==signature)
		chest.plus=7
		s.equipment_ready.emit()
		s._sync_bag()
		assert(body==figure.actor and figure.signature!=signature)
		var panel=game.view.wardrobe
		var previous:int=body.styles[4]
		panel.open_or_close()
		panel.cycle(4)
		assert(panel.model!=body and panel.model.styles[4]!=previous)
		assert(body.styles[4]==previous and field.styles[4]==previous)
		panel.close()
		chest.box=1
		s._sync_bag()
		assert(body.styles[4]==previous and field.styles[4]==previous)
		s.equipment_ready.emit()
		s._sync_bag()
		assert(body.styles.get(4,0)==0 and field.styles.get(4,0)==0)
		if s.live_job==1 and s.live_sex==1:
			await shot("undress")
		bag.equipped[1].box=1
		s.equipment_ready.emit()
		s._sync_bag()
		assert(not body.main_hand.visible and not field.main_hand.visible)
		if body.off_hand:
			assert(body.off_hand.visible and field.off_hand.visible)
			bag.equipped[2].box=1
			s._sync_bag()
			assert(body.off_hand.visible and field.off_hand.visible)
			s.equipment_ready.emit()
			s._sync_bag()
			assert(not body.off_hand.visible and not field.off_hand.visible)
			panel.open_or_close()
			assert(not panel.model.off_hand.visible)
			var off:int=panel.candidates.find([2,2,2])
			assert(off>=0)
			panel.select_candidate(off)
			assert(panel.model.off_hand.visible and not body.off_hand.visible and not field.off_hand.visible)
			panel.close()
			await shot(str(field.name)+"_empty")
	if s.live_job in [3,90]:
		var room=game.view.wardrobe
		var role:String=game.view.library.player_key(s.live_job,s.live_sex)
		room.open_or_close()
		for n in range(1,room.LOOK_NAMES[role].size()):
			room.change_preset()
			assert(body==figure.actor and figure.actor!=room.model)
			room.apply_look()
			s._sync_bag()
			assert(not is_instance_valid(body))
			body=figure.actor
			assert(figure.source==game.live_avatar().get_instance_id())
			assert(game.live_avatar().get_meta("look")==n)
			assert(figure.actor!=room.model and figure.actor!=game.live_avatar())
		room.close()
		await shot(role+"_look")
	click(bag,bag.tab_rect(0,bag.tabs().size()).get_center())
	assert(bag.page==bag.BAG and bag.figure==null)
	await process_frame
	assert(not is_instance_valid(body))

func sample(job:int,sex:int):
	var s=game.shell
	game.journey.close()
	var v=game.view
	game.job=job
	game.Comfort.reduced=sex==2
	s.live_job=job
	s.live_sex=sex
	v.preview({4:1,5:0}.get(job,clampi(job-1,0,2)),v.library.player_key(job,sex) if job!=90 else "")
	if job==90: v.swap()
	s.cells.clear()
	if job!=90:
		var branch:int={1:1,2:3,3:2,4:4,5:5}[job]
		for slot in [1,2,4]:
			var tpl:int=(1000001+branch*1000+(slot-1)*10000) if slot<3 else (1042001 if job==1 else 1032001)
			s.cells.append({"iid":slot,"box":2,"slot":slot,"tpl":tpl,"qty":1,"grade":2,"plus":0,"max_dur":120,"dur":112,"bound":1,"rev":1})
	s.equipment_ready.emit()
	game.journey.menu("背包")
	var bag=s.satchel
	await process_frame
	click(bag,bag.tab_rect(1,bag.tabs().size()).get_center())
	assert(bag.page==bag.GEAR)
	game.journey.tick()
	await shot(v.library.player_key(job,sex))
	await inspect_page(bag)

func run():
	if OS.get_cmdline_user_args():
		folder=OS.get_cmdline_user_args()[0]
	game=load("res://online.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	var s=game.shell
	s.set_process(false)
	s.live_cid=32
	s.hp=270
	s.mp=160
	s.max_mp=175
	s.max_hp=282
	s.live_level=11
	s.live_job=1
	s.map_view.open_at("royalia",Vector2i(55,25))
	game.show_world(true)
	var view=game.view
	view.climate.preview_hour=12.
	game.transfer(s.map_view)
	view.camera.current=true
	view.player.position=view.grid.terrain.world(Vector2(52.5,26.5),0)
	view.prompt.hide()
	view.player.rotation.y=.42
	view.follow_player()
	game.journey.tick()
	await process_frame
	for row in [[1,1],[1,2],[2,1],[3,2],[4,2],[5,1],[90,2]]:
		await sample(row[0],row[1])
		print("OK ",row)
	game.journey.close()
	await process_frame
	print("EQUIPMENT PASS 7 bodies / 3 extra looks / 11 slots / drag and reset / fitting isolation / committed gear")
	quit()
