extends SceneTree
## Run in a staged 3D project. Exercise the real field HUD with deterministic
## character switches, without booting the server or changing an account.
const FieldHud = preload("res://field_hud.gd")
const Shared = preload("res://ui/field_hud.gd")
const Mouse = preload("res://ui/field_mouse.gd")
const Loot = preload("res://view/loot.gd")

class Host:
	var game := {"active":true,"pointer":Vector2(-1,-1),"view":{"wardrobe":{"panel":{"visible":false}}}}
	var s := {"map_view":{"noa":0},"live_cid":1,"live_job":1,"live_level":150,"hp":1870,"mp":371,"max_hp":2210,"max_mp":483,
		"live_scene":1,"collecting_people":false,"wallet_rev":1,
		"formation":{},"party_id":0,"coins":2360,"live_xp":8346,"next_xp":13000,"invite_party":0,"starter_supplies":false}
	var c = preload("res://map_view.gd").new()
	var mode := ""
	var box := {"visible":false}
	var supply := [12,8,6]
	var bag_usage := "12/48"
	var overflow := 0
	var chart := {"expanded":false}
	var system_menu := {"visible":false}
	var loot := {}
	var busy := false
	func sheets_only() -> bool:
		return false
	func modal() -> bool:
		return busy

func _initialize() -> void:
	create_timer(20).timeout.connect(quit.bind(1))
	call_deferred("run")

func run() -> void:
	var ui := Host.new()
	var f := Mouse.new()
	ui.s.map_view = ui.c
	ui.game.Comfort = preload("res://ui/comfort.gd")
	ui.s.Hud = Shared
	ui.s.Entrance = preload("res://ui/entrance.gd")
	ui.s.live_sex = 1
	ui.s.live_template = 0
	ui.s.field_mouse = f
	ui.s.Satchel = preload("res://ui/satchel.gd")
	ui.s.cells = []
	ui.loot.art = Loot
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280,720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var backdrop := ColorRect.new()
	backdrop.color = Color("213640")
	backdrop.size = viewport.size
	viewport.add_child(backdrop)
	var hud := FieldHud.new()
	viewport.add_child(hud)
	hud.setup(ui)
	check_potion_preview(hud,ui)
	check_first_hunt()
	var jobs := [1,11,2,3,4,5,90]
	var gallery := Image.create(1280,155*(jobs.size()+1),false,Image.FORMAT_RGB8)
	var row := 0
	for card in jobs+[4]:
		preload("res://ui/comfort.gd").large = row==jobs.size()
		var job: int=1 if card==11 else card
		ui.s.live_sex = ui.s.Entrance.RoleArt.sex_of(card)
		ui.s.live_job = job
		ui.busy = false
		f.bound = 4 if job==90 else 1
		f.learned = 1 if card==5 else 63
		f.books = f.learned
		f.beasts = 10
		f.fangs = 5
		f.charge = 2
		f.focus_enabled = card==3
		f.combo_enabled = card==5
		f.divine_enabled = card==4
		f.frost_enabled = card==2
		ui.s.hp = 420 if card in [2,3] else 1870
		ui.supply[1] = 0 if card==3 else 8
		if row==jobs.size():
			ui.s.live_level = 199
			ui.s.hp = 124578
			ui.s.max_hp = 250000
			ui.s.mp = 56789
			ui.s.max_mp = 120000
			ui.s.coins = 1234567890
			ui.s.live_xp = 123456789
			ui.s.next_xp = 256000000
			f.bound = 6
			f.potion_until[1]=Time.get_ticks_msec()+3400
			f.potion_until[2]=Time.get_ticks_msec()+1800
			f.cooldown_ms=1500
			f.cooldown_until=Time.get_ticks_msec()+1125
			f.charge = 5
			f.barrier = 123456
		hud.tick()
		assert(hud.hunt_hint(2)==(card==5) and not hud.hunt_hint(3))
		if card==2:
			assert("点击红药" in hud.life_hint())
			f.potion_until[1]=Time.get_ticks_msec()+3500
			assert(hud.life_hint().is_empty())
			f.potion_until[1]=0
			ui.s.hp=0
			assert(hud.life_hint().is_empty())
			ui.s.hp=420
		elif card==3:
			assert("已用完" in hud.life_hint())
		else:
			assert(hud.life_hint().is_empty())
		for no in hud.slots:
			var hints: PackedStringArray=f.skill_notes(job,no)
			assert(not hints.is_empty())
			for hint in hints:
				assert(hud.get_theme_default_font().get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=318)
		if card==2:
			assert("0.4 秒" in f.skill_notes(2,3)[0] and "1 秒" in f.skill_notes(2,3)[1])
			var frost: PackedStringArray=f.skill_notes(2,6)
			assert("3.5 格" in frost[0] and "8 个目标" in frost[0])
			assert("1.2 秒" in frost[1] and "0.6 秒" in frost[1])
			assert("扑击" in frost[2] and "免疫" in frost[3])
			f.frost_enabled=false
			assert(f.skill_notes(2,6)==PackedStringArray([frost[0]]))
		if card==3:
			assert("三轮" in f.skill_notes(3,2)[0] and "锁定地面" in f.skill_notes(3,6)[1])
		if card in [1,11]:
			assert("嘲讽" in f.skill_notes(job,4)[1] and "高塔" in f.WAR_CRY_LIMIT)
			assert(hud.role_title()==("剑士" if card==11 else "圣骑士"))
		if card==90:
			assert(hud.role_title()==ui.s.Entrance.JOBS[90])
		assert(hud.last_job==job and hud.border==Shared.Relic.Heraldry.metal(job))
		assert(hud.meter.visible==(job in [3,4,5]))
		if card==3:
			assert(f.piercing_percent()==212 and "专注 2 / 3" in hud.meter.tooltip_text)
			var solo: float=hud.meter.size.x
			f.barrier=250
			hud.tick()
			assert(hud.meter.size.x>=solo+104)
			f.focus_enabled=false
			hud.tick()
			assert(hud.meter.visible and hud.meter.size.x<solo and hud.meter.tooltip_text.is_empty())
			f.barrier=0
			hud.tick()
			assert(not hud.meter.visible)
			f.focus_enabled=true
			hud.tick()
		if card==4:
			assert("圣能 %d / 5"%f.charge in hud.meter.tooltip_text)
			var width: float=hud.meter.size.x
			assert(width==(414 if f.barrier>0 else 302))
			f.learned=31
			hud.tick()
			assert("群体祝福" not in hud.meter.tooltip_text and hud.meter.size.x==width-158)
			f.learned=63
			f.divine_enabled=false
			hud.tick()
			assert(hud.meter.tooltip_text.is_empty() and hud.meter.size.x==width-158)
			f.divine_enabled=true
			hud.tick()
		if card==5:
			assert("连击 2 / 5" in hud.meter.tooltip_text and "归鞘" not in hud.meter.tooltip_text)
			var solo: float=hud.meter.size.x
			f.learned=31
			hud.tick()
			assert(hud.meter.size.x>solo and "+12%" in hud.meter.tooltip_text and "归鞘" not in hud.meter.tooltip_text)
			f.learned=63
			f.barrier=567
			hud.tick()
			assert("归鞘" in hud.meter.tooltip_text and "567" in hud.meter.tooltip_text and hud.meter.size.x>=solo+184)
			f.combo_enabled=false
			f.barrier=0
			f.learned=1
			hud.tick()
			assert(hud.meter.size.x==solo and hud.meter.tooltip_text.is_empty())
			f.combo_enabled=true
			hud.tick()
		if hud.meter.visible:
			assert(hud.captures(hud.meter.get_rect().get_center()))
			assert(not hud.meter.get_rect().intersects(hud.strip.get_rect()))
		if f.barrier>0:
			assert(str(ui.s.live_xp) in hud.rail.tooltip_text)
		assert(Shared.Relic.Heraldry._crest(job,1)!=Shared.Relic.Heraldry._crest(job,2))
		var seen := {}
		for no in hud.slots:
			var path: String = Shared.Relic.Heraldry.GLYPHS[job*100+no]
			assert(not path.is_empty() and not seen.has(path))
			seen[path] = true
		assert(hud.slots.size()==6)
		for box in hud.quick.values():
			assert(not hud.strip.get_rect().intersects(box))
		assert(hud.captures(Vector2(79,645)) and hud.captures(Vector2(1201,645)))
		assert(hud.captures(hud.strip.get_rect().get_center()))
		assert(not hud.captures(Vector2(640,425)))
		assert(not hud.captures(Vector2(54,50)) and not hud.captures(Vector2(54,122)))
		await process_frame
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
		if DisplayServer.get_name()!="headless":
			var shot := viewport.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			gallery.blit_rect(shot,Rect2i(0,565,1280,155),Vector2i(0,row*155))
		ui.busy = true
		ui.s.hp = 0
		ui.s.mp = ui.s.max_mp
		hud.tick()
		assert(hud.strip.visible and hud.rail.visible and hud.blocked and hud.captures(Vector2(79,645)))
		await process_frame
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
		ui.s.hp = 1870
		ui.s.mp = 371
		row += 1
	if DisplayServer.get_name()!="headless":
		var err := gallery.save_png(OS.get_cmdline_user_args()[0])
		assert(err==OK)
	check_reach(ui,hud,f)
	ui.c.tower_floor = 7
	ui.c.tower_ready = true
	ui.c.here.y = 11
	ui.c.sync_tower_timer(60)
	ui.mode = "任务"
	ui.box.visible = true
	assert(ui.c.tower_remaining()>0 and "躲避震击" in hud.tower_advice())
	assert(not hud.captures(hud.TOWER_BOX.get_center()))
	hud.queue_redraw()
	await process_frame
	ui.c.here.y = 10
	ui.c.tower_floor = 8
	assert("可阻增援" in hud.tower_advice())
	ui.c.tower_ready = false
	assert(ui.c.tower_remaining()==0)
	check_area_timing(viewport)
	await check_numbers(viewport)
	viewport.queue_free()
	ui.c.free()
	await flat_tasks()
	print("HUD PASS")
	quit()

func check_reach(ui: Host,hud: Control,f: RefCounted) -> void:
	ui.s.weapon_reach_enabled=false
	ui.s.main_tpl=0
	ui.s.live_job=3
	ui.c.map_key="grassland"
	ui.c.w=64
	ui.c.h=64
	ui.c.blocked.resize(64*64)
	ui.c.here=Vector2i(20,32)
	f.bound=3
	f.cooldown_until=0
	hud.hovered={"x":26,"y":35}
	var hints: PackedStringArray=hud.target_hints()
	# The extended reach applies only to a gate that actually moves the player.
	ui.s.live_job=1
	assert(f.skill_reach(1,3)==1.5 and not f.within_reach(ui.s,Vector2i(24,32)))
	ui.s.main_tpl=1002001
	assert(not f.within_reach(ui.s,Vector2i(26,32)))
	ui.s.weapon_reach_enabled=true
	assert(f.within_reach(ui.s,Vector2i(26,32))==f.BASIC and not f.within_reach(ui.s,Vector2i(26,33)))
	assert(f.skill_reach(1,3)==1.5)
	ui.s.main_tpl=1003100
	assert(f.within_reach(ui.s,Vector2i(24,35))==f.BASIC and not f.within_reach(ui.s,Vector2i(24,36)))
	ui.s.live_job=3
	ui.s.main_tpl=1001200
	assert(f.within_reach(ui.s,Vector2i(21,33))&f.BASIC and not (f.within_reach(ui.s,Vector2i(22,32))&f.BASIC))
	ui.s.main_tpl=0
	assert(f.within_reach(ui.s,Vector2i(26,32))&f.BASIC)
	ui.s.live_job=1
	print("WEAPON REACH PASS sword / bow / staff / empty / legacy / fixed skill")
	f.leap_enabled=true
	assert(f.within_reach(ui.s,Vector2i(24,32))==f.SKILL)
	assert(not f.within_reach(ui.s,Vector2i(24,33)))
	assert("4 格" in f.skill_notes(1,3)[0] and "1.5 格" in f.skill_notes(1,3)[1])
	f.leap_enabled=false
	ui.s.live_job=3
	# A diagonal reach of sqrt(45) fits the 7-cell skill but not a 6-cell bow.
	assert(hints[0]=="6.7 格" and "接近普攻" in hints[1] and hints[2]=="右键  凝神射击")
	ui.s.main_tpl=1074040
	assert(hud.target_hints()[1]=="左键  普攻")
	ui.c.blocked[32*64+21]=1
	assert("接近" in hud.target_hints()[1] and "接近" in hud.target_hints()[2])
	ui.c.blocked[32*64+21]=0
	ui.c.here=Vector2i(13,32)
	hud.hovered={"x":14,"y":32}
	assert(f.within_reach(ui.s,Vector2i(14,32))==0)
	f.skill_cost[2]=ui.s.mp+22
	assert("缺蓝 22" in hud.target_hints()[2])
	f.skill_cost[2]=1
	f.cooldown_until=Time.get_ticks_msec()+1350
	assert("冷却" in hud.target_hints()[2])
	hud.threat={"wind":1}
	assert(hud.target_hints().is_empty())
	hud.threat={}
	hud.hovered={}
	assert(hud.target_hints().is_empty())
	ui.s.live_job=4

func check_area_timing(viewport: SubViewport) -> void:
	var comfort=preload("res://ui/comfort.gd")
	var saved: bool=comfort.reduced
	var ground:=Vector3(23.5,0.,-31.5)
	for reduced in [false,true]:
		comfort.reduced=reduced
		for row in [[203,2.,20,20],[205,2.1,0,8],[302,2.,0,20],[306,1.9,0,10],[403,2.,0,6],[504,2.,0,5],[605,2.1,0,7]]:
			var effect:=preload("res://assets/ground_cast.gd").new()
			viewport.add_child(effect)
			effect.setup(row[0],ground,row[1],row[2],row[3])
			assert(effect.edge and (effect.front==null)==reduced)
			assert(effect.edge.mesh.get_aabb().size.x>=2.*row[1]-.001)
			var stop: float=row[3]*.05
			effect._process(stop*.5)
			assert(effect.position.is_equal_approx(ground+Vector3.UP*.05))
			if not reduced and row[0]==203:
				assert(effect.stone.visible and effect.stone.position.y>2.)
			else:
				assert(not effect.stone)
			effect._process(stop*.5)
			assert(not effect.is_queued_for_deletion() and (not effect.stone or not effect.stone.visible))
			effect._process(.2)
			assert(effect.is_queued_for_deletion())
	comfort.reduced=saved
	print("GROUND CAST PASS 7 locks / real radius / duration / reduced / cleanup")

func check_potion_preview(hud,ui) -> void:
	var host=ui.s
	var saved:=[host.hp,host.mp]
	var life: Control=hud.controls["生命药"]
	var mana: Control=hud.controls["法力药"]
	var small: int=host.Satchel.POTENCY[2100001]
	host.cells=[{"box":1,"slot":0,"tpl":2100001,"iid":10},
		{"box":1,"slot":1,"tpl":2100002,"iid":11,"bound":1},
		{"box":1,"slot":2,"tpl":2100011,"iid":12}]
	host.hp=host.max_hp-small
	life.mouse_entered.emit()
	assert("小生命药" in life.tooltip_text and "可回满" in life.tooltip_text)
	host.hp-=1
	life.mouse_entered.emit()
	assert("绑定" in life.tooltip_text and ("超出上限 %d"%(799-small)) in life.tooltip_text)
	var picker=hud.picker
	picker.toggle(1)
	assert("右键" in life.tooltip_text and hud.captures(picker.get_rect().get_center()))
	assert(picker.selected(2100001).iid==10 and picker.selected(2100002).iid==11)
	assert(picker.selected(2100003).is_empty())
	host.cells.append({"box":1,"slot":3,"tpl":2100001,"iid":15,"bound":1})
	assert(picker.selected(2100001).iid==15)
	host.collecting_people=true
	assert(picker.selected(2100001).is_empty())
	host.collecting_people=false
	host.live_scene+=1
	assert(picker.selected(2100001).is_empty())
	picker.tick()
	assert(not picker.visible)
	host.live_scene-=1
	picker.toggle(1)
	host.field_mouse.potion_until[1]=Time.get_ticks_msec()+4000
	assert(picker.selected(2100002).is_empty())
	picker.toggle(2)
	assert(picker.kind==2 and picker.selected(2100011).iid==12 and picker.selected(2100012).is_empty())
	picker.toggle(1)
	life.mouse_entered.emit()
	assert("冷却中" in life.tooltip_text)
	mana.mouse_entered.emit()
	assert("可使用" in mana.tooltip_text and "371 → 431 / 483" in mana.tooltip_text and "还缺 52" in mana.tooltip_text)
	host.field_mouse.potion_until[1]=0
	host.hp=host.max_hp
	life.mouse_entered.emit()
	assert(life.tooltip_text.begins_with("生命已满") and picker.selected(2100001).is_empty())
	picker.toggle(1)
	assert(not picker.visible)
	host.cells=[]
	mana.mouse_entered.emit()
	assert(mana.tooltip_text.begins_with("法力药已用完") and "药商" in mana.tooltip_text)
	host.starter_supplies=true
	ui.supply[1]=0
	life.mouse_entered.emit()
	assert("新手补给" in life.tooltip_text and "×5" in life.tooltip_text)
	ui.supply[1]=8
	life.mouse_entered.emit()
	assert(life.tooltip_text.begins_with("生命已满"))
	host.starter_supplies=false
	host.hp=saved[0]
	host.mp=saved[1]
	print("POTION PREVIEW PASS cap / overflow / shortage / bound / cooldown / empty")

func check_first_hunt() -> void:
	var routes=preload("res://itinerary.gd")
	var packs: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://maps/hunting.json"))
	for row in [["royalia","grassland","乳狼"],["sylvan","greenmarch","哥布林"],["arcana","shadowmoor","蜘蛛"]]:
		for name_ in [row[0],row[1]]:
			assert(routes.practice(packs,name_,Vector2i(8,32),1,0)==row[2])
			assert(routes.practice(packs,name_,Vector2i(15,32),4,9)==row[2])
			assert(routes.practice(packs,name_,Vector2i(15,32),5,0).is_empty())
			assert(routes.practice(packs,name_,Vector2i(15,32),2,10).is_empty())
	assert(routes.practice(packs,"grassland",Vector2i(200,32),1,0).is_empty())
	assert(routes.practice(packs,"tower",Vector2i(8,32),1,0).is_empty())
	var foe:={"level":5,"name":"野狼","elite":false,"eid":27}
	assert("高出 4 级" in routes.coaching("乳狼",foe,1,0))
	assert("切换" in routes.coaching("乳狼",foe,1,99))
	assert(routes.coaching("乳狼",foe,4,0).is_empty())
	foe.elite=true
	assert("精英" in routes.coaching("乳狼",foe,4,0))
	foe={"level":1,"name":"乳狼","elite":false,"eid":42}
	assert("点一次" in routes.coaching("乳狼",foe,1,0))
	assert("停手" in routes.coaching("乳狼",foe,1,42))
	assert(routes.coaching("",foe,1,0).is_empty())
	print("FIRST HUNT PASS 3 cities / 3 packs / locked target / level / elite / cutoff")

func check_numbers(viewport: SubViewport) -> void:
	var camera:= Camera3D.new()
	viewport.add_child(camera)
	camera.current=true
	camera.fov=35.
	camera.rotation_degrees=Vector3(-41.5,45.,0.)
	var fx:=preload("res://combat_fx.gd").new()
	viewport.add_child(fx)
	var comfort=preload("res://ui/comfort.gd")
	var saved:=[comfort.contrast,comfort.large,comfort.reduced]
	comfort.large=false
	comfort.reduced=false
	comfort.contrast=false
	camera.position=camera.basis.z*12.
	var a=fx.number(Vector3.ZERO,102)
	var b=fx.number(Vector3.ZERO,115)
	var c=fx.number(Vector3.ZERO,7851,true)
	var hurt=fx.number(Vector3.ZERO,23,false,true)
	var nodes:=[a,b,c,hurt]
	var width: float=a.size.x
	for distance in [12.,19.,24.]:
		camera.position=camera.basis.z*distance
		for node in nodes:
			node.project()
			assert(node.visible and node.mouse_filter==Control.MOUSE_FILTER_IGNORE)
			assert(node.position.y>=68 and node.get_rect().end.y<=565)
		assert(is_equal_approx(a.size.x,width))
		for i in nodes.size():
			for j in i:
				assert(not nodes[i].get_rect().intersects(nodes[j].get_rect()))
	assert(c.text=="7851 !" and hurt.text=="−23")
	comfort.large=true
	comfort.reduced=true
	comfort.contrast=true
	var still=fx.number(Vector3.ZERO,102,false,false,4.8)
	assert(still.size.x>width and still.get_theme_color("font_color")==Color.WHITE)
	await create_timer(.16).timeout
	assert(a.rise>0. and still.rise==0.)
	await create_timer(.82).timeout
	assert(not is_instance_valid(a) and not is_instance_valid(still))
	var before: int=fx.numbers
	var burst=fx.number(Vector3.ZERO,4,false,true)
	var dealt=fx.number(Vector3.ZERO,4)
	for i in 8:
		assert(fx.number(Vector3.ZERO,4,false,true)==burst)
	assert(burst.text=="−36 · 9次" and fx.numbers==before+10)
	assert(not burst.get_rect().intersects(dealt.get_rect()) and burst.rise==0.)
	assert(fx.number(Vector3.ZERO,4)!=dealt)
	assert(fx.number(Vector3.ZERO,0)!=burst and fx.number(Vector3.ZERO,9,true,true)!=burst)
	assert(burst.text=="−36 · 9次")
	burst.started-=fx.BURST_MS
	var next=fx.number(Vector3.ZERO,3,false,true)
	assert(next!=burst and next.text=="−3")
	var moved=fx.number(Vector3.RIGHT,6,false,true)
	assert(moved!=next)
	comfort.large=false
	var smaller=fx.number(Vector3.RIGHT,5,false,true)
	assert(smaller!=moved)
	fx.clear()
	assert(fx.number(Vector3.RIGHT,5,false,true)!=smaller)
	fx.clear()
	print("INCOMING PASS sum / count / lanes / outgoing / time / movement / comfort / clear")
	comfort.contrast=saved[0]
	comfort.large=saved[1]
	comfort.reduced=saved[2]
	print("DAMAGE TEXT PASS near / medium / far / stacked / comfort")
	# A return to camp may free an enemy while its confirmed hit is in flight.
	var gone:=Node3D.new()
	viewport.add_child(gone)
	var live:=Node3D.new()
	live.add_child(Node3D.new())
	viewport.add_child(live)
	var audio:=Node.new()
	viewport.add_child(audio)
	before=fx.numbers
	fx.confirm(gone,15,false,.03,Vector3.LEFT,audio,1)
	fx.confirm(live,13,false,.03,Vector3.LEFT,audio,1)
	gone.free()
	audio.free()
	await create_timer(.12).timeout
	assert(fx.numbers==before+1)
	live.free()
	fx.clear()
	await process_frame
	assert(fx.get_child_count()==0)
	print("IMPACT PASS removed target / removed sound / surviving target / marker cleanup")

func check_invites(shell) -> void:
	var f=shell.formation
	var pid:= (1<<37)+22
	var rev:= (1<<36)+7
	var offer: PackedByteArray=shell._u32(1,shell.live_scene)+shell._q(7,shell.live_cid)+shell._q(9,pid)
	var current: PackedByteArray=offer+shell._q(11,rev)
	f.note(shell,current+shell._u8(16,2)+shell._u16(22,8500))
	assert(shell.invite_party==pid and f.invite_revision==rev and f.invite_seconds() in [8,9])
	var deadline: int=f.invite_until
	f.note(shell,current+shell._u8(16,2)+shell._u16(22,30000))
	f.note(shell,offer+shell._q(11,rev-1)+shell._u8(16,0))
	assert(f.invite_until==deadline and shell.invite_party==pid)
	for verb in [1,2,3,4,5]:
		var response: PackedByteArray=shell._party_body(verb,0)
		assert(shell._q_of(response,5)==(pid if verb in [3,4] else 0))
		assert(shell._q_of(response,7)==(rev if verb in [3,4] else 0))
	f.invite_until=Time.get_ticks_msec()-1
	var seq: int=shell.seq
	shell._send_party(3)
	assert(not shell.invite_party and shell.seq==seq and f.invite_seconds()==0)
	f.note(shell,current+shell._u8(16,2))
	assert(shell.invite_party==pid and not f.expire_invite(shell))
	f.note(shell,current+shell._u8(16,0))
	assert(not shell.invite_party and not f.opened)
	shell._on_frame(shell.MSG_REJECT,shell._u16(3,1007)+shell._u8(4,1)+shell._u16(8,41))
	assert("3 秒后可再次邀请" in shell.field_mouse.tip)
	print("INVITE PASS timed / stale / accept / decline / expired / legacy / cancelled / cooldown")

func check_seats(shell) -> void:
	var f=shell.formation
	var header: PackedByteArray=shell._u32(1,shell.live_scene)+shell._q(9,31)+shell._q(11,4)
	shell.people_rows.append({"cid":8,"name":"山雀"})
	for id in range(1,5):
		f.note(shell,header+shell._q(7,id)+shell._str(13,"队员%d"%id)+shell._u8(14,int(id==1))+shell._u8(16,1))
	var held: PackedByteArray=header+shell._q(7,5)+shell._str(13,"青木")+shell._u8(16,3)
	var now:=Time.get_ticks_msec()
	f.note(shell,held+shell._u16(21,12500))
	f.refresh(shell)
	assert(f.seats()==5 and f.members.size()==4 and now+12500<=f.away[5].until and f.away[5].until<=Time.get_ticks_msec()+12500)
	assert(shell.party_btn.disabled and not f.picker.visible and "队伍已满" in shell.party_lbl.text)
	var deadline: int=f.away[5].until
	f.note(shell,held)
	assert(f.away[5].until==deadline)
	f.away[5].until=now-1
	assert(f.seats()==4)
	f.refresh(shell)
	assert(f.away.is_empty() and not shell.party_btn.disabled and f.target()==8)
	f.note(shell,held)
	assert(f.away[5].until-Time.get_ticks_msec()>59000)
	f.note(shell,header+shell._q(7,5)+shell._str(13,"青木")+shell._u8(16,1))
	assert(f.away.is_empty() and f.seats()==5)
	shell.people_rows.clear()
	f.reset(shell)
	print("PARTY SEATS PASS partial / repeated / full / expired / legacy / rejoin")

func check_sized_bag(shell,bag) -> void:
	var grid=bag.Grid
	var fragments=grid.new()
	for slot in range(8,32):
		if slot<16 or slot>=24:
			fragments.place(slot,grid.area(slot,Vector2i.ONE))
	var book: Vector2i=grid.footprint(2200012,bag.template(2200012))
	assert(book==Vector2i(1,2) and fragments.cells.size()==16 and not fragments.has_room(book))
	fragments.place(15,grid.area(7,Vector2i.ONE))
	assert(fragments.cells.size()==16 and fragments.has_room(book))
	bag.template(1001001)
	var ids: Array=bag.catalog.keys()
	ids.append_array(range(2100101,2100137))
	ids.sort()
	var rows:=PackedStringArray()
	for tpl in ids:
		var dims: Vector2i=grid.footprint(tpl,bag.template(tpl))
		assert(dims.x>0 and dims.y>0,"missing footprint "+str(tpl))
		rows.append("%d,%d,%d\n"%[tpl,dims.x,dims.y])
	# Same canonical table as the server. Size changes need an explicit cross-check.
	assert(ids.size()==7528 and "".join(rows).sha256_text()=="88d61437952d934bc766285f607eee9330b34439e2fad470b813acac02db9bde")
	var sequence: int=shell.action_seq
	var bow:={"box":1,"slot":47,"iid":203,"rev":5,"tpl":1074040,"qty":1,"grade":1,"dur":800,"max_dur":1000}
	var cloak:={"box":1,"slot":11,"iid":204,"rev":1,"tpl":1064050,"qty":1,"grade":2,"dur":1000,"max_dur":1000}
	var pots:={"box":1,"slot":0,"iid":201,"rev":2,"tpl":2100001,"qty":19}
	shell.cells.assign([pots,cloak,bow])
	shell._sync_bag()
	var evt:=InputEventMouseButton.new()
	evt.position=bag.SIZE_BUTTON.get_center()
	evt.pressed=true
	evt.button_index=MOUSE_BUTTON_LEFT
	bag._gui_input(evt)
	assert(bag.grid and bag.grid.cells.size()==15 and bag.items.size()==3)
	assert(bag.grid.boxes[47]==Rect2i(0,0,2,4))
	for i in [0,1,8,9,16,17,24,25]:
		assert(bag.at(grid.pixels(grid.area(i,Vector2i.ONE)).get_center())==47)
	assert(bag.at(bag.rect_for(11).get_center())==11 and bag.at(Vector2(14,61))==-1)
	assert(bag.at(Vector2(17,271))==-1 and bag.at(Vector2(353,61))==-1)
	var data:={"inventory":bag,"item":bow,"layout":bag.grid,"offset":Vector2i(1,3)}
	assert(not bag._can_drop_data(Vector2(18,62),data))
	assert(not bag._can_drop_data(Vector2(150,198),data))
	var corner:=Vector2(332,250)
	assert(bag._can_drop_data(corner,data))
	bag._drop_data(corner,data)
	assert(bag.grid.boxes[47]==Rect2i(6,1,2,4) and bag.at(corner)==47)
	assert(bag.at(Vector2(18,62))==-1 and bow.slot==47 and shell.action_seq==sequence)
	pots.qty=18
	shell._sync_bag()
	assert(bag.at(corner)==47 and bag.grid.cells.size()==15)
	bag.toggle_grid(true)
	assert(bag.grid.boxes[47]==Rect2i(0,0,2,4) and not bag._can_drop_data(corner,data))
	# Area-first fragments the two right columns. Retry from an empty board by height.
	for tpl in [1032080,1031080,1001030,2100131,1035040,2100002,2100012,2000008,2000031,2000032]:
		var next: int=shell.cells.size()
		shell.cells.append({"box":1,"slot":next+12,"iid":300+next,"rev":1,"tpl":tpl,"qty":1})
	shell._sync_bag()
	assert(bag.grid and bag.grid.cells.size()==40 and bag.items.size()==13)
	var anchors:=[0,2,4,26,28,6,7,30,31,32,33,38,39]
	var ordered:=[47,11,15,16,19,17,18,0,20,21,22,23,24]
	for i in ordered.size():
		var pos: Vector2i=bag.grid.boxes[ordered[i]].position
		assert(pos.x+pos.y*8==anchors[i],"server anchor "+str(ordered[i]))
	for slot in bag.items:
		assert(bag.at(bag.rect_for(slot).get_center())==slot)
	shell.cells.clear()
	for i in 48:
		shell.cells.append({"box":1,"slot":i,"iid":300+i,"rev":1,"tpl":2100001,"qty":1})
	shell._sync_bag()
	assert(not bag.grid and bag.items.size()==48 and not bag.grid_note.is_empty())
	for i in 48:
		assert(bag.at(bag.rect_for(i).get_center())==i)
	assert(shell.action_seq==sequence)
	shell.cells.clear()
	shell._sync_bag()
	print("PACK GRID PASS 7502 templates / stack / 8 covered cells / drag / collision / stale / 48 fallback")

func check_anchored_bag(shell,bag) -> void:
	var old_char: int=shell.char_rev
	var old_rev: int=shell.map_view.journal.rev
	var old_cid: int=shell.live_cid
	var gear:={"box":2,"slot":1,"iid":401,"rev":3,"tpl":1001030,"qty":1}
	var bow:={"box":1,"slot":14,"iid":402,"rev":5,"tpl":1074040,"qty":1,"grade":1,"dur":800,"max_dur":1000}
	var pots:={"box":1,"slot":4,"iid":403,"rev":2,"tpl":2100001,"qty":19}
	shell.cells.assign([gear,bow,pots])
	var body: PackedByteArray=shell._item_body(3,2,1,1,-1)
	assert(shell._q_of(body,3)==1 and shell._q_of(body,5)==1 and shell._u32_of(body,21)==0)
	assert(shell._item_body(18,1,0,1,0).is_empty())
	shell.live_cid=0 # Never send the fixture to a server.
	shell.sized_bag=true
	shell.char_rev=0x100000001
	shell.map_view.journal.rev=0x200000003
	shell._sync_bag()
	assert(bag.anchored and not bag.can_pack() and bag.can_sort())
	assert(bag.grid.boxes[14]==Rect2i(6,1,2,4) and bag.grid.cells.size()==9)
	bag.toggle_grid(true)
	assert(bag.at(Vector2(332,250))==14 and bag.at(Vector2(18,62))==-1)
	var data:={"inventory":bag,"item":bow,"layout":bag.grid,"offset":Vector2i(1,3)}
	var point:=Vector2(80,208)
	assert(bag.grid_target(point,data)==Rect2i(0,0,2,4))
	assert(bag._can_drop_data(point,data) and not bag._can_drop_data(Vector2(332,250),data))
	assert(not bag._can_drop_data(Vector2(206,208),data))
	shell.collecting_people=true
	assert(not bag._can_drop_data(point,data) and shell._item_body(1,1,14,1,0).is_empty())
	shell.collecting_people=false
	bag._drop_data(point,data)
	assert(bag.grid.boxes[14]==Rect2i(6,1,2,4)) # No speculative rearrangement.
	body=shell._item_body(1,1,14,1,0)
	assert(shell._q_of(body,3)==shell.char_rev and shell._q_of(body,5)==shell.map_view.journal.rev)
	assert(shell._q_of(body,8)==402 and shell._q_of(body,10)==5 and shell._u32_of(body,12)==1)
	assert(shell._u32_of(body,15)==14 and shell._u32_of(body,21)==0)
	assert(shell._u32_of(shell._item_body(3,2,1,1,-1),21)==0xffffffff)
	assert(shell._u32_of(shell._item_body(3,2,1,1,0),21)==0)
	assert(shell._item_body(2,1,39,2,1).is_empty())
	shell._sync_bag()
	assert(bag._can_drop_data(point,data)) # Identical snapshot while dragging.
	shell.map_view.journal.rev+=1
	assert(shell._item_body(1,1,14,1,0).is_empty())
	shell._sync_bag()
	assert(not bag._can_drop_data(point,data))
	bow.slot=0
	shell.map_view.journal.rev+=1
	shell._sync_bag()
	assert(bag.at(point)==0 and bag.at(Vector2(332,250))==-1)
	body=shell._item_body(18,1,0,1,0)
	assert(shell._u8_of(body,7)==18 and shell._q_of(body,13)==1 and shell._q_of(body,19)==1)
	for tag in [8,10,12,15,16,18,21,22]:
		assert(shell._u32_of(body,tag)==0)
	shell._on_frame(shell.MSG_REJECT,shell._u16(3,1012))
	assert("连续空格" in bag.feedback and bag.at(point)==0)
	check_pack_ops(shell,bag,bow,pots)
	for bad in [{"slot":0},{"slot":17},{"slot":40},{"tpl":0},{"iid":bow.iid}]:
		var broken:=pots.duplicate()
		broken.merge(bad,true)
		shell.cells.assign([bow,broken])
		shell._sync_bag()
		assert(bag.anchored and not bag.grid and not bag.can_sort() and bag.items.is_empty())
		assert(shell._item_body(18,1,0,1,0).is_empty())
	bow.slot=7
	shell.cells.assign([bow])
	shell._sync_bag()
	assert(not bag.grid)
	shell.sized_bag=false
	shell.char_rev=old_char
	shell.map_view.journal.rev=old_rev
	shell.live_cid=old_cid
	shell.cells.clear()
	shell._sync_bag()
	assert(not bag.anchored and not bag.grid and bag.can_pack())
	print("PACK GRID PASS sparse anchors / versioned moves / zero vs auto / tidy / invalid snapshots / legacy")

func check_pack_ops(shell,bag,bow: Dictionary,pots: Dictionary) -> void:
	var old_ops: int=shell.sized_ops
	var held:={"box":3,"slot":217,"iid":405,"rev":3,"tpl":2100002,"qty":9}
	shell.sized_ops=0
	shell.cells.assign([bow,pots,held])
	shell._sync_bag()
	var data:={"inventory":bag,"item":bow,"layout":bag.grid,"offset":Vector2i(1,3)}
	var destination:=Vector2(248,208) # bottom right grabbed, top left is 4
	assert(not bag._can_drop_data(destination,data))
	assert(shell._item_body(1,1,0,1,4,pots).is_empty())
	shell.sized_ops=1
	assert(bag._can_drop_data(destination,data))
	var target: Dictionary=bag.swap_target(0,bag.grid_target(destination,data))
	assert(target.iid==pots.iid)
	var body: PackedByteArray=shell._item_body(1,1,0,1,4,target)
	assert(shell._q_of(body,16)==pots.iid and shell._q_of(body,22)==pots.rev)
	assert(shell._item_body(1,1,0,1,5,target).is_empty())
	assert(bag.grid.swap_slot(4,Rect2i(1,0,1,1))==-1) # covered, not anchored
	assert(bag.grid.swap_slot(4,Rect2i(0,0,1,1))==0)
	shell.cells.append({"box":1,"slot":21,"iid":406,"rev":1,"tpl":2100001,"qty":1})
	shell._sync_bag()
	data.layout=bag.grid
	assert(not bag._can_drop_data(destination,data)) # third item blocks the bow
	assert(bag.grid.swap_slot(4,Rect2i(0,0,1,1))==-1) # and the return path
	assert(bag.grid.swap_slot(21,Rect2i(0,0,1,1))==-1) # bow would cross lower edge
	bag.switch(bag.tabs().find("暂存"))
	assert(not bag.can_claim_sorted() and shell._item_body(19,3,217,1,0).is_empty())
	shell.sized_ops=2
	assert(bag.can_claim_sorted() and "当前选中" in bag._get_tooltip(bag.ORDER_BUTTON.get_center()))
	body=shell._item_body(19,3,held.slot,1,0)
	assert(shell._u8_of(body,7)==19 and shell._q_of(body,8)==held.iid and shell._q_of(body,10)==held.rev)
	assert(shell._u32_of(body,12)==1 and shell._q_of(body,13)==3 and shell._u32_of(body,15)==217)
	assert(shell._q_of(body,16)==0 and shell._q_of(body,19)==1 and shell._u32_of(body,21)==0 and shell._q_of(body,22)==0)
	assert(shell._item_body(19,3,0,1,0).is_empty())
	assert(shell._item_body(19,3,217,1,0,pots).is_empty())
	assert(shell._u8_of(shell._item_body(10,3,217,0,0),7)==10)
	shell._on_frame(shell.MSG_REJECT,shell._u16(3,1012))
	assert("连续空格" in bag.feedback and "暂存" in bag.feedback)
	bag.switch(0)
	shell.sized_ops=old_ops
	print("PACK GRID PASS swap and back / third piece / gated sorted claim / real locker slot")

func check_offhand_rules(shell) -> void:
	var bag=shell.Satchel
	var sale:={"box":1,"tpl":1064025,"rev":12,"bound":0,"qty":1,"grade":2,"dur":500,"max_dur":1000}
	for family in [1011,1012,1013,1014,1015,1031,1032,1033,1034,1035,1041,1042,1043,1044,1045,1051,1052,1053,1054,1055,1061,1062,1064]:
		for quality in [1,2]:
			for level in [1,200]:
				var sample:=sale.merged({"tpl":family*1000+level,"grade":quality},true)
				var allowed: bool=quality==1 if family<=1015 else (quality==2 or family!=1064)
				assert(bag.sale_revision(sample,false)==-1)
				assert(bag.sale_revision(sample,true)==(12 if allowed else -1))
	for change in [{"box":2},{"box":3},{"rev":0},{"bound":1},{"qty":2},{"r1":2000031},{"r2":2000032},{"plus":1},{"max_dur":999},{"dur":-1},{"dur":1001},{"grade":3},{"tpl":1064000},{"tpl":1064201},{"tpl":1076110},{"tpl":1077155},{"tpl":1063080},{"tpl":1090001}]:
		assert(bag.sale_revision(sale.merged(change,true),true)==-1)
	for legacy in [1001001,1002200,1003100,1004001,1005001,1006001,1021020,1022040,1023060,1074040,2100001,2100013]:
		for enabled in [true,false]:
			assert(bag.sale_revision(sale.merged({"tpl":legacy},true),enabled)==0)
	print("SALE RULES PASS 23 families / stale / bound / legacy")
	for family in [1061,1062]:
		for lv in [1,70,200]:
			for quality in [1,2]:
				var piece:={"tpl":family*1000+lv,"grade":quality,"qty":1,"dur":500,"max_dur":1000}
				assert(bag.Mark.accessory_bonus(piece)==Vector2i(5+lv,10 if quality==2 else 0))
				assert(bag.may_store(piece,true) and bag.may_store(piece,false) and not bag.binds_on_wear(piece))
				assert(not bag.GemPanel.eligible(piece) and bag.Mark.sockets(piece).is_empty())
				for field in [{"grade":0},{"grade":3},{"qty":2},{"plus":1},{"bound":1},{"r1":2000031},{"r2":2000032},{"tpl":family*1000},{"tpl":family*1000+201}]:
					var invalid:=piece.merged(field,true)
					assert(not bag.Mark.field_accessory(invalid) and bag.Mark.salvage_powder(invalid)==0)
				piece.dur=0
				assert(bag.Mark.accessory_bonus(piece)==Vector2i.ZERO and bag.Mark.salvage_powder(piece)==quality)
	print("ACCESSORY RULES PASS life / mana / luck / broken / invalid / storage")
	var rules=bag.Offhand
	var old: Array=[shell.live_job,shell.live_level,shell.field_mouse.learned]
	shell.live_level=40
	for vector in [[1011,1,"护甲 +8","战吼"],[1012,3,"暴击 +2%","穿云箭"],[1013,2,"法力上限 +32","雷爆"],[1014,4,"法力上限 +32","守护契约"],[1015,5,"暴击 +1.5%","划影"]]:
		var off:={"tpl":vector[0]*1000+22,"grade":1,"qty":1,"dur":1000,"max_dur":1000,"bound":0}
		var main:={"tpl":off.tpl-10000,"dur":1000}
		shell.live_job=vector[1]
		shell.field_mouse.learned=63
		assert(bag.template(off.tpl).job==shell.live_job and bag.template(main.tpl).job==shell.live_job)
		assert(rules.matches(main.tpl,off.tpl) and rules.stat(off.tpl)==vector[2])
		assert(vector[3]+" +8%" in rules.summary(main,off,shell))
		assert("原职业" in rules.problem(main,off,90,40))
		assert("Lv.22" in rules.problem(main,off,shell.live_job,21))
		shell.field_mouse.learned=0
		assert("未学" in rules.summary(main,off,shell))
		main.dur=0
		assert("修理主手" in rules.summary(main,off,shell))
		main.dur=1000
		off.dur=0
		assert("修理副手" in rules.summary(main,off,shell))
		off.dur=1000
		assert(not bag.GemPanel.eligible(off) and bag.Mark.sockets(off)=="")
		assert(bag.Mark.salvage_powder(off)==1 and bag.may_store(off,true) and bag.may_store(off,false))
		for field in [{"grade":0},{"grade":2},{"plus":1},{"bound":1},{"r1":2000031},{"r2":2000032},{"qty":2}]:
			assert(bag.Mark.salvage_powder(off.merged(field,true))==0)
		off.grade=0
		off.bound=1
		assert(not bag.may_store(off,true) and not bag.may_store(off,false))
		assert(rules.problem(main,off,shell.live_job,40).is_empty())
	for tpl in [1002001,1022001,1023200,1074040]:
		assert(rules.matches(tpl,1012025))
	for tpl in [1001001,1002000,1021200,1022201,1074039,1074041,0]:
		assert(not rules.matches(tpl,1012025))
	for tpl in [1011000,1012201,1016001]:
		assert(not rules.known(tpl) and bag.Mark.salvage_powder({"tpl":tpl,"grade":1})==0)
	assert(not rules.matches(1021025,1011022) and rules.stat(1011001)=="护甲 +2")
	shell.live_job=old[0]
	shell.live_level=old[1]
	shell.field_mouse.learned=old[2]
	print("OFFHAND RULES PASS 5 jobs / 4 bows / pairing / durability / starter / salvage")

func check_bound_gear(bag) -> void:
	for family in [1001,1002,1003,1004,1005,1006,1021,1022,1023,1031,1032,1033,1034,1035,1041,1042,1043,1044,1045,1051,1052,1053,1054,1055,1064,1076,1077,1078]:
		for lv in [0,1,97,200,201]:
			for grade in range(9):
				var item:={"tpl":family*1000+lv,"bound":1,"grade":grade}
				var expected: bool=grade in range(1,8)
				match family:
					1006: expected=grade==1
					1076: expected=grade in [1,2]
					1064,1077: expected=grade==2
					1078: expected=grade==3
				assert(bag.may_store(item,false)==(lv in range(1,201) and expected),"个人仓装备 "+str(item))
				assert(not bag.may_store(item,true))
				item.bound=2
				assert(not bag.may_store(item,false))
	for tpl in [1007001,1024001,1036001,1046001,1056001,1061001,1071001,1072001,1074039,1074041]:
		for grade in range(8):
			assert(not bag.may_store({"tpl":tpl,"grade":grade,"bound":1},false))
	for tpl in [1090001,1090002,1090003]:
		for grade in range(8):
			var starter:={"tpl":tpl,"grade":grade,"bound":1}
			assert(bag.may_store(starter,false)==(grade==0))
			assert(not bag.may_store(starter,true))
	for grade in range(8):
		var bow:={"tpl":1074040,"grade":grade,"bound":0,"max_dur":1000,"dur":1000}
		assert(bag.binds_on_wear(bow) and bag.may_store(bow,true))
		bow.bound=1
		assert(not bag.binds_on_wear(bow) and not bag.may_store(bow,true))
		assert(bag.may_store(bow,false)==(grade in [0,1]))
		assert(bag.Mark.salvage_powder(bow)==0)
		if grade in [0,1]:
			assert(bag.Mark.stat(bow,1)==120)
			bow.plus=1
			assert(bag.Mark.stat(bow,1)==123)
			bow.dur=0
			assert(bag.Mark.stat(bow,1)==0)
		bow.bound=2
		assert(not bag.may_store(bow,false))
	assert(bag.Mark.stat({"tpl":1002001,"grade":0,"bound":1},1)==0)
	for tpl in [1077154,1077155,1077156,1077195,1078155,1078194,1078195,1078196]:
		for grade in range(9):
			var row:={"tpl":tpl,"bound":0,"grade":grade,"max_dur":1000,"dur":1000}
			var elite: bool=tpl in [1077155,1078195] and grade==6
			var regional: bool=grade==(2 if tpl/1000==1077 else 3)
			assert(bag.binds_on_wear(row)==elite and bag.may_store(row,true),"精英穿戴绑定 "+str(row))
			row.bound=1
			assert(not bag.binds_on_wear(row) and not bag.may_store(row,true))
			assert(bag.may_store(row,false)==(elite or regional))
			assert(bag.Mark.salvage_powder(row)==0)
			if elite:
				var slot:=4 if tpl==1077155 else 5
				assert(bag.Mark.stat(row,slot)==(71 if slot==4 else 90))
				row.dur=0
				assert(bag.Mark.stat(row,slot)==0)
	print("FIELD GUARD PASS elite grade / old grades / adjacent levels / personal / damaged")
	for tpl in [1076110,1077110,1078110,1077155,1078195]:
		var piece:={"tpl":tpl,"grade":6,"qty":1,"bound":0,"max_dur":1000,"dur":1000}
		for plus in 16:
			piece.plus=plus
			for bind in [0,1]:
				piece.bound=bind
				for dur in [0,1000]:
					piece.dur=dur
					assert(bag.Mark.salvage_powder(piece)==0)
					assert(bag.Mark.salvage_powder(piece,true)==(6 if tpl==1077155 else 7)+plus/3)
		for invalid in [{"grade":2},{"grade":3},{"grade":5},{"tpl":1076111},{"tpl":1076195},{"qty":2},{"bound":2},{"r1":1},{"r2":1},{"max_dur":0},{"dur":1001},{"dur":-1},{"plus":-1},{"plus":16}]:
			assert(bag.Mark.salvage_powder(piece.merged(invalid,true),true)==0)
	print("GUARD SALVAGE PASS five templates / 16 levels / binding / sockets / damaged / legacy")
	for tpl in [1076110,1077110,1078110,1073022,2000050]:
		var row:={"tpl":tpl,"bound":1,"grade":6 if tpl in bag.GUARD_GEAR else 0}
		assert(bag.may_store(row,false) and not bag.may_store(row,true))
	for lv in [50,67]:
		var cape:={"tpl":1064000+lv,"bound":0,"grade":2,"max_dur":1000,"dur":1000}
		var base:=10 if lv==50 else 13
		var info: Dictionary=bag.template(cape.tpl)
		assert(info.name=="寒地披风·%d"%lv and info.slot==11 and info.req_lv==lv)
		assert(not bag.binds_on_wear(cape) and bag.may_store(cape,true))
		assert(bag.GemPanel.eligible(cape) and bag.Mark.stat(cape,11)==base)
		assert(bag.Mark.sockets(cape)=="" and bag.Mark.salvage_powder(cape)==0)
		cape.plus=1
		cape.bound=1
		assert(bag.Mark.stat(cape,11)==base+3 and bag.may_store(cape,false) and not bag.may_store(cape,true))
		cape.dur=0
		assert(not bag.GemPanel.eligible(cape) and bag.Mark.stat(cape,11)==0)
	assert(bag.Mark.stat({"tpl":1076050,"grade":1,"max_dur":1000,"dur":1000},11)==8)
	print("FROST CAPE PASS 50/67 / armour / upgrade / vault / damaged / legacy")
	for lv in [79,80,81]:
		var cloak:={"tpl":1063000+lv,"bound":0,"grade":1,"max_dur":1000,"dur":1000}
		assert(bag.Mark.stat(cloak,11)==(13 if lv==80 else 0))
		assert(bag.GemPanel.eligible(cloak)==(lv==80))
		assert(bag.binds_on_wear(cloak)==(lv==80))
		assert(bag.Mark.sockets(cloak)=="" and bag.Mark.salvage_powder(cloak)==0)
		assert(bag.may_store(cloak,true))
		cloak.bound=1
		assert(not bag.binds_on_wear(cloak) and not bag.may_store(cloak,true))
		for grade in range(8):
			cloak.grade=grade
			assert(bag.may_store(cloak,false)==(lv==80 and grade==1))
		cloak.grade=1
		cloak.plus=1
		assert(bag.Mark.stat(cloak,11)==(16 if lv==80 else 0))
		cloak.dur=0
		assert(not bag.GemPanel.eligible(cloak) and bag.Mark.stat(cloak,11)==0)
	for tpl in [2000010,2000008]:
		var material:={"tpl":tpl,"bound":0}
		assert(bag.may_store(material,true))
		material.bound=1
		assert(bag.may_store(material,false) and not bag.may_store(material,true))
		material.dur=1
		assert(not bag.may_store(material,false))
	print("FEATHER CAPE PASS level 80 only / armour / wear / upgrade / vault / damaged")
	print("BOUND GEAR PASS 28 families / level and grade limits / shared / presets / guard / spine bow")

func check_peer_identity(shell) -> void:
	var online=load("res://online.gd")
	var peers=shell.people_rows
	var field=shell.map_view
	var was_enabled: bool=shell.formation.enabled
	shell.formation.enabled=true
	var cid: int=(1<<48)+2
	var frame: PackedByteArray=shell._u32(1,shell.live_scene)+shell._u32(7,258)+shell._u8(8,1)+shell._u32(9,1)
	frame+=shell._u16(11,102)+shell._u16(12,130)
	var a: PackedByteArray=frame+shell._q(16,cid)+shell._str(10,"溪")
	var b: PackedByteArray=frame+shell._q(16,cid+256)+shell._str(10,"岚")
	shell._on_frame(shell.MSG_ENTITY,a+shell._u8(35,2))
	shell._on_frame(shell.MSG_ENTITY,b+shell._u8(35,2))
	assert(peers.size()==2 and field.peer_motion.has(cid) and field.peer_motion.has(cid+256))
	var one: String=online.peer_actor_id(peers[0],"swordswoman")
	assert(one!=online.peer_actor_id(peers[1],"swordswoman"))
	shell._on_frame(shell.MSG_ENTITY,a)
	assert(peers.size()==2 and peers.back().sex==2 and online.peer_actor_id(peers.back(),"swordswoman")==one)
	shell._on_frame(shell.MSG_ENTITY,a+shell._u8(35,0))
	assert(peers.back().sex==2)
	shell._on_frame(shell.MSG_ENTITY,a+shell._u8(35,1))
	assert(peers.back().sex==1 and online.peer_actor_id(peers.back(),"paladin")!=one)
	var gone: PackedByteArray=shell._u32(1,shell.live_scene)+shell._u32(7,258)+shell._u8(8,0)
	shell._on_frame(shell.MSG_ENTITY,gone+shell._q(16,cid))
	assert(peers.size()==1 and peers[0].cid==cid+256 and peers[0].sex==2)
	shell._on_frame(shell.MSG_ENTITY,frame+shell._str(10,"星"))
	assert(peers.size()==2 and peers.back().sex==0 and field.peer_motion.has(-258))
	shell._on_frame(shell.MSG_ENTITY,gone)
	assert(peers.size()==1 and peers[0].cid==cid+256)
	shell._on_frame(shell.MSG_ENTITY,gone+shell._q(16,cid+256))
	assert(peers.is_empty() and field.peer_motion.is_empty())
	shell.formation.enabled=was_enabled
	print("PEER ID PASS two CIDs / same EID / legacy / sex / correction / removal")

func check_ground_rights(shell) -> void:
	var f=shell.field_mouse
	var labels=preload("res://loot_labels.gd")
	var policy=preload("res://loot_policy.gd").new()
	policy.automatic=3
	var at: Vector2i=shell.map_view.here
	var header: PackedByteArray=shell._u32(1,shell.live_scene)+shell._str(2,shell.map_view.map_key)
	var point: String="%d,%d"%[at.x,at.y]
	var first: PackedByteArray=shell._str(4,"107,5,1041002,"+point)
	var pair: PackedByteArray=header+shell._u8(3,2)+first+shell._str(5,"206,7,2000001,"+point)
	var original: PackedByteArray=pair+shell._u8(16,1)+shell._u8(17,2)+shell._u8(32,4)+shell._u8(48,6)
	shell._on_frame(0x528b,original)
	assert(f.drops.size()==2 and labels.claim(f.drops[107])==1 and labels.claim(f.drops[206])==2)
	assert(f.drops[107].grade==4 and f.drops[107].plus==6 and f.drops[107].slot!=f.drops[206].slot)
	var before: Dictionary=f.drops.duplicate(true)
	var ends: float=f.animate_until
	shell.map_view.tick_now+=210
	policy.attempted={107:5,206:7}
	# State changes are atomic even if a later row is malformed.
	shell._on_frame(0x528b,header+shell._u8(3,2)+first+shell._str(5,"bad")+shell._u8(16,3))
	assert(f.drops==before)
	shell._on_frame(0x528b,pair+shell._u8(16,3)+shell._u8(17,3))
	for id in before:
		before[id].priority=3
	assert(f.drops==before and f.animate_until==ends and policy.nearest(shell,f.drops)==-1)
	shell._on_frame(0x528b,pair)
	assert(labels.claim(f.drops[107])==0 and labels.claim(f.drops[206])==0)
	shell._on_frame(0x528b,pair+shell._u16(16,1)+shell._u8(17,255))
	assert(labels.claim(f.drops[107])==0 and labels.claim(f.drops[206])==0)
	shell._on_frame(0x528b,header+shell._u8(3,1)+shell._str(4,"107,6,0,"+point+",120")+shell._u8(16,1))
	assert(f.drops.size()==1 and labels.claim(f.drops[107])==0 and f.drops[107].coin==120)
	assert(f.drops[107].born>before[107].born and policy.nearest(shell,f.drops)==107)
	shell._on_frame(0x528b,header+shell._u8(3,0))
	assert(f.drops.is_empty())
	print("LOOT RIGHTS PASS owner / party / public / legacy / malformed / coin / no replay")

func check_respawn(shell) -> void:
	const Expedition=preload("res://expedition.gd")
	var c=shell.map_view
	var old: Array=[shell.live_scene,c.map_key,c.follow_server,shell.respawn_enabled]
	shell.live_scene=86
	c.map_key="frostvalley"
	c.set_online(true)
	var zone:="frostvalley.grotto"
	var view: PackedByteArray=shell._u32(1,86)+shell._u32(2,1)+shell._str(3,zone)+shell._u8(4,0)
	var who: PackedByteArray=shell._u32(1,86)+shell._str(2,zone)
	var pos: PackedByteArray=shell._str(4,"冰晶女王")+shell._u16(5,452)+shell._u16(6,32)
	var alive: PackedByteArray=shell._u32(3,71)+pos+shell._u8(7,1)+shell._u16(8,0)
	shell.respawn_enabled=true
	shell._on_frame(shell.MSG_RESPAWN,who+alive)
	assert(c.respawns.is_empty()) # wait for the matching 5189
	shell._on_frame(shell.MSG_MOBS,view)
	assert(c.mob_zone==zone and c.mobs.is_empty())
	shell.respawn_enabled=false
	shell._on_frame(shell.MSG_RESPAWN,who+alive)
	assert(c.respawns.is_empty() and Expedition.status_lines(c)==Expedition.RESPAWN_HINT)
	shell.respawn_enabled=true
	for header in [shell._u32(1,85)+shell._str(2,zone),shell._u32(1,86)+shell._str(2,"frostvalley.west")]:
		shell._on_frame(shell.MSG_RESPAWN,header+alive)
	assert(c.respawns.is_empty())
	shell._on_frame(shell.MSG_RESPAWN,who+alive)
	assert("冰晶女王  ·  存活" in Expedition.status_lines(c))
	var second: PackedByteArray=who+shell._u32(3,72)+shell._str(4,"试炼首领")+shell._u16(5,460)+shell._u16(6,32)
	for left in [900,21,20,1]:
		shell._on_frame(shell.MSG_RESPAWN,second+shell._u8(7,2)+shell._u16(8,left))
		assert(c.respawns.size()==2 and c.respawns[72].seconds==ceili(left/20.0))
	assert("至少 1 秒" in Expedition.status_lines(c))
	for bad in [shell._u8(7,2),shell._u8(7,2)+shell._u16(8,0),shell._u8(7,2)+shell._u16(8,901),shell._u8(7,5)+shell._u16(8,0),shell._u8(7,1)+shell._u16(8,5)]:
		shell._on_frame(shell.MSG_RESPAWN,second+bad)
		assert(c.respawns[72].state==2 and c.respawns[72].seconds==1)
	shell._on_frame(shell.MSG_RESPAWN,second+shell._u8(7,3)+shell._u16(8,0))
	assert("请退到 3 格外" in Expedition.status_lines(c))
	shell._on_frame(shell.MSG_RESPAWN,second+shell._u8(7,4)+shell._u16(8,0))
	assert("其他玩家" in Expedition.status_lines(c))
	shell._on_frame(shell.MSG_RESPAWN,who+shell._u32(3,72)+shell._str(4,"")+shell._u16(5,0)+shell._u16(6,0)+shell._u8(7,0)+shell._u16(8,0))
	assert(c.respawns.size()==1 and c.respawns.has(71))
	assert(c.apply_mob_view(zone,2,[]) and c.respawns.has(71))
	assert(not c.apply_mob_view("frostvalley.west",1,[]) and c.respawns.has(71))
	assert(c.apply_mob_view("frostvalley.west",3,[]) and c.respawns.is_empty())
	assert(c.apply_mob_view(zone,4,[]))
	shell._on_frame(shell.MSG_RESPAWN,who+alive)
	c.map_key=old[1]
	c.set_online(old[2])
	shell.live_scene=old[0]
	shell.respawn_enabled=old[3]
	assert(c.respawns.is_empty() and c.mob_zone.is_empty())
	print("RESPAWN PASS 5189 / empty zone / multi / timer / blocked / stale / remove / legacy")

class NearbyTarget:
	extends "res://ui/field_mouse.gd"
	func within_reach(_s,_at: Vector2i) -> int:
		return BASIC

func check_late_frame(shell,reply: PackedByteArray) -> void:
	# A slow frame outlasted the predicted interval, but the matching reject
	# is already waiting in the socket. Do not replace its sequence first.
	var listener:=TCPServer.new()
	assert(listener.listen(0,"127.0.0.1")==OK)
	var sock:=StreamPeerTCP.new()
	assert(sock.connect_to_host("127.0.0.1",listener.get_local_port())==OK)
	var limit:=Time.get_ticks_msec()+3000
	while not listener.is_connection_available() and Time.get_ticks_msec()<limit:
		sock.poll()
		OS.delay_msec(1)
	assert(listener.is_connection_available())
	var peer:=listener.take_connection()
	var frame:=PackedByteArray()
	frame.resize(7)
	frame.encode_u16(0,shell.MSG_REJECT)
	frame.encode_u16(5,reply.size())
	frame.append_array(reply)
	assert(peer.put_data(frame)==OK)
	while sock.get_available_bytes()<frame.size() and Time.get_ticks_msec()<limit:
		sock.poll()
		OS.delay_msec(1)
	assert(sock.get_available_bytes()>=frame.size())
	shell.tcp=sock
	shell.phase="roster"
	shell.live_cid=1
	var f:=NearbyTarget.new()
	shell.field_mouse=f
	shell.map_view.field_mouse=f
	shell.map_view.mobs=[{"eid":23,"x":18,"y":32}]
	shell.map_view.bell.opened=false
	shell.map_view.journal.opened=false
	shell.map_view.chart.opened=false
	f.mode="attack"
	f.target=23
	f.last_goal=Vector2i(-2,-2)
	f.last_basic=shell.action_seq
	f.next_hit=Time.get_ticks_msec()-1
	f.deadline=Time.get_ticks_msec()+5000
	var before: int=shell.action_seq
	shell._process(0.)
	peer.disconnect_from_host()
	sock.disconnect_from_host()
	listener.stop()
	print("RECOVERY QUEUED ",before," -> ",shell.action_seq," pending=",f.last_basic)
	assert(shell.action_seq==before and not f.last_basic and f.mode=="attack" and f.next_hit>Time.get_ticks_msec())

func check_recovery(shell) -> void:
	var f=shell.field_mouse
	shell.live_scene=17
	shell.hp=355
	shell.action_seq=404
	var info: PackedByteArray=shell._u16(3,1007)+shell._u16(9,5)+shell._u32(10,0)+shell._u16(13,83)
	var deferred: Array[Vector3i]=[]
	shell.basic_deferred.connect(func(eid,seq,ms):deferred.append(Vector3i(eid,seq,ms)))
	var original: int=Time.get_ticks_msec()+1100
	f.mode="attack"
	f.target=23
	f.last_basic=404
	f.next_hit=original
	var valid: PackedByteArray=shell._u32(1,404)+shell._u32(11,23)+shell._u32(12,17)
	for wrong in [[404,23,18],[403,23,17],[404,11,17]]:
		shell._on_frame(shell.MSG_REJECT,info+shell._u32(1,wrong[0])+shell._u32(11,wrong[1])+shell._u32(12,wrong[2]))
		assert(f.next_hit==original and f.last_basic==404)
	shell._on_frame(shell.MSG_REJECT,shell._u16(3,1007)+valid)
	assert(f.next_hit==original and f.last_basic==404)
	var now:=Time.get_ticks_msec()
	shell._on_frame(shell.MSG_REJECT,info+valid)
	assert(f.next_hit>=now+250 and f.next_hit<=Time.get_ticks_msec()+300 and f.last_basic==0)
	assert(f.mode=="attack" and f.target==23 and shell.action_seq==404)
	var next: int=f.next_hit
	shell._on_frame(shell.MSG_REJECT,info+valid)
	assert(f.next_hit==next and shell.action_seq==404)
	f.last_basic=404
	f.cancel()
	shell._on_frame(shell.MSG_REJECT,info+valid)
	assert(f.mode=="" and f.next_hit==next and not f.last_basic)
	assert(deferred==[Vector3i(23,404,262)])
	var commit: PackedByteArray=shell._u32(1,17)+shell._u32(5,203)+shell._u8(6,3)
	var busy: PackedByteArray=shell._u16(3,1007)+shell._u16(9,17)+shell._u32(10,0)+shell._u16(13,91)+valid
	for stamp in [PackedByteArray(),shell._u16(14,300),shell._u32(14,300),shell._q(14,300)]:
		f.mode="attack"
		f.last_basic=404
		shell._on_frame(shell.MSG_REJECT,busy+stamp)
		var before: int=f.next_hit
		shell._on_frame(shell.MSG_CAST,commit+shell._q(7,299))
		shell._on_frame(shell.MSG_CAST,commit+shell._q(7,320))
		assert(f.next_hit==before)
		now=Time.get_ticks_msec()
		shell._on_frame(shell.MSG_CAST,commit+shell._q(7,308))
		if stamp.size()==shell._q(14,300).size():
			# Remaining weapon lock is nine ticks, even with six-tick recovery.
			assert(f.next_hit>=now+450 and f.next_hit<=Time.get_ticks_msec()+462)
		else:
			assert(f.next_hit==before)
		next=f.next_hit
		f.cancel()
		shell._on_frame(shell.MSG_CAST,commit+shell._q(7,315))
		assert(f.next_hit==next)
	var prior: int=f.cooldown_until
	var spell: PackedByteArray=shell._u16(3,1016)+shell._u16(9,0)+shell._u32(10,103)+shell._u16(13,11)
	shell._on_frame(shell.MSG_REJECT,spell+valid)
	assert("0.6 秒" in f.tip and f.cooldown_until==prior and f.next_hit==next)
	assert(shell.action_seq==404 and f.mode=="")
	check_late_frame(shell,info+valid)
	print("RECOVERY PASS wait / scene / target / sequence / duplicate / cancel / legacy / skill")

func check_job_training(shell) -> void:
	var old: Array=[shell.live_level,shell.mastery[0],shell.live_job,shell.map_view.noa,shell.job_training_enabled]
	var line: Label=shell.job_training
	var hand: Label=shell.skill_training
	assert(not line.visible)
	shell.job_training_enabled=true
	var tile: Button=line.get_parent().find_children("*","Button",true,false)[0]
	for job in [1,2,3,4,5,90]:
		shell.live_job=job
		var tier:=0
		for row in [[10,50],[35,250],[80,1000],[140,4000],[180,12000]]:
			shell.live_level=row[0]-1
			shell.mastery[0]=row[1]
			shell._paint_stats()
			assert(line.visible and "职业 %d 档"%tier in line.text and "Lv.%d"%row[0] in line.text)
			shell.mastery[0]-=1
			shell.live_level+=1
			shell._paint_stats()
			assert("还需 1 点" in line.text and "职业 %d 档"%tier in line.text)
			shell.mastery[0]+=1
			tier+=1
			shell._paint_stats()
			assert("技能 +%d%%"%tier in line.text and line.get_combined_minimum_size().x<=330)
			assert(hand.get_rect().end.y<=line.position.y and line.get_rect().end.y<=tile.position.y)
		assert("已满" in line.text and "普攻" in line.tooltip_text and "护盾" in line.tooltip_text)
	shell.live_job=1
	shell.map_view.noa=2
	shell.live_level=140
	shell.mastery[0]=4000
	shell._paint_stats()
	assert("无职" in line.tooltip_text and "技能 +4%" in line.text)
	assert("Lv.180" in line.text and "还需 8000 点" in line.text and line.get_combined_minimum_size().x<=330)
	shell.live_level=old[0]
	shell.mastery[0]=old[1]
	shell.live_job=old[2]
	shell.map_view.noa=old[3]
	shell.job_training_enabled=old[4]
	shell._paint_stats()
	assert(not line.visible and hand.visible)
	print("JOB TRAINING PASS 6 classes / jobless / 5 gates / layout / legacy")

func check_frost_flag(shell) -> void:
	var f=shell.field_mouse
	var job: int=shell.live_job
	shell.live_job=2
	for bits in [128,192,64,255,0]:
		f.sync_skills(shell,shell._u8(63,bits))
		assert(f.training_enabled==bool(bits&64))
		assert(f.frost_enabled==bool(bits&128))
		assert(("定身" in "".join(f.skill_notes(2,6)))==bool(bits&128))
		assert("定身" not in "".join(f.skill_notes(2,5)))
	shell.live_job=1
	f.sync_skills(shell,shell._u8(63,128))
	assert(not f.frost_enabled)
	shell.live_job=job
	print("FROST NOTES PASS legacy / caster / training / reset / other skills")

func check_slow_flag(shell) -> void:
	var f=shell.field_mouse
	var saved: Array=[shell.live_job,shell.field_slow_enabled]
	for job in [1,2,3]:
		shell.live_job=job
		for slow in [true,false]:
			shell.field_slow_enabled=slow
			for bits in [1,129,128,0]:
				f.sync_skills(shell,shell._u8(63,bits))
				var no:=3 if job==1 else 4
				var lines: PackedStringArray=f.skill_notes(job,no)
				var joined:="".join(lines)
				var expected: bool=slow and (job==2 or job==1 and bits&1)
				assert(("减速" in joined)==expected)
				assert(f.frost_enabled==(job==2 and bool(bits&128)))
				if expected:
					assert("15%" in joined and "扑击" in joined)
					assert(("20%，持续 1.5 秒" if job==1 else "30%，持续 2 秒") in joined)
				for line in lines:
					assert(shell.get_theme_default_font().get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=318)
	shell.live_job=saved[0]
	shell.field_slow_enabled=saved[1]
	f.sync_skills(shell,PackedByteArray())
	print("SLOW NOTES PASS leap / ice / root flag independent / boss / legacy")

func check_main_training(shell) -> void:
	var f=shell.field_mouse
	var saved: Array=[shell.live_level,shell.mastery[2],shell.main_iid,shell.main_tpl]
	var label: Label=shell.skill_training
	assert(not label.visible)
	var before: PackedByteArray=shell._u8(63,65)+shell._u16(41,23)+shell._u16(42,140)
	f.sync_skills(shell,before)
	assert(f.leap_enabled and f.cooldown_ms==7000)
	shell.main_iid=42
	shell.main_tpl=1001001
	for row in [[10,25,0.5],[35,100,1.0],[80,400,1.5],[140,1200,2.0],[180,3000,2.5]]:
		shell.live_level=row[0]-1
		shell.mastery[2]=row[1]
		shell._paint_stats()
		assert(label.visible and "Lv.%d"%row[0] in label.text and "还需" not in label.text)
		shell.live_level+=1
		shell.mastery[2]-=1
		shell._paint_stats()
		assert("还需 1 点" in label.text)
		shell.mastery[2]+=1
		shell._paint_stats()
		assert("急速 +%.1f%%"%row[2] in label.text)
		assert(label.get_combined_minimum_size().x<=330)
		assert(label.get_parent().get_child(0).get_rect().end.y<=label.position.y)
		assert(label.get_rect().end.y<=shell.job_training.position.y,str([label.get_rect(),shell.job_training.get_rect(),label.get_combined_minimum_size(),label.get_line_height()]))
	assert("已满" in label.text and "普攻" in label.tooltip_text)
	shell.live_level=179
	shell.mastery[2]=1200
	shell._paint_stats()
	assert("Lv.180" in label.text and "还需 1800 点" in label.text and label.get_combined_minimum_size().x<=330)
	shell.main_tpl=0
	shell._paint_stats()
	assert("修理" in label.text and "急速 +" not in label.text)
	shell.main_iid=0
	shell._paint_stats()
	assert("装备" in label.text and f.cooldown_ms==7000)
	check_job_training(shell)
	f.sync_skills(shell,shell._u8(63,1))
	shell._paint_stats()
	assert(not label.visible and f.leap_enabled)
	shell.live_level=saved[0]
	shell.mastery[2]=saved[1]
	shell.main_iid=saved[2]
	shell.main_tpl=saved[3]
	f.sync_skills(shell,PackedByteArray())
	print("MAIN TRAINING PASS five gates / wear / empty / cooldown / legacy")

func check_focus(shell) -> void:
	var f=shell.field_mouse
	var saved: Array=[shell.live_job,shell.live_level,f.learned]
	shell.live_job=3
	shell.live_level=80
	f.learned=31
	for stacks in 4:
		f.sync_skills(shell,shell._u8(63,6)+shell._u8(57,stacks))
		assert(f.focus_enabled and f.wind_enabled and not f.leap_enabled)
		assert(f.piercing_percent()==[188,200,212,224][stacks])
		assert("站定" in f.skill_notes(3,5)[1] and "7 格" in f.skill_notes(3,5)[0])
	f.sync_skills(shell,shell._u8(63,6)+shell._u8(57,255))
	assert(f.charge==3)
	for limits in [[3,79,31,6],[3,80,15,6],[3,80,31,2],[4,80,31,6]]:
		shell.live_job=limits[0]
		shell.live_level=limits[1]
		f.learned=limits[2]
		f.sync_skills(shell,shell._u8(63,limits[3])+shell._u8(57,5))
		assert(not f.focus_enabled and f.skill_notes(3,5).size()==1 and f.charge==5)
	shell.live_job=saved[0]
	shell.live_level=saved[1]
	f.learned=saved[2]
	f.sync_skills(shell,PackedByteArray())
	print("FOCUS HUD PASS 0..3 / cap / level / skill / old gate / class / shield")

func check_star_pin(shell) -> void:
	var f=shell.field_mouse
	var c=shell.map_view
	var saved: Array=[shell.live_job,shell.live_level,f.learned,f.bound,shell.move_origin,shell.hp,
			shell.hero_return_enabled,shell.hero_parry_enabled,c.w,c.h,c.here,c.maze_floor,shell.floor_id]
	shell.live_job=90
	shell.live_level=80
	shell.hp=100
	shell.move_origin=7
	shell.floor_id=0
	c.maze_floor=0
	c.w=384
	c.h=64
	c.here=Vector2i(14,34)
	f.bound=5
	f.learned=31
	var head: PackedByteArray=shell._u32(1,shell.live_scene)+shell._q(3,shell.live_cid)
	var valid: PackedByteArray=head+shell._u16(47,70)+shell._u16(48,130)+shell._u16(49,100)
	for state in [[false,80,31],[true,79,31],[true,80,15],[true,80,31]]:
		shell.hero_return_enabled=state[0]
		shell.hero_parry_enabled=state[0]
		shell.live_level=state[1]
		f.learned=state[2]
		f.sync_skills(shell,PackedByteArray())
		f.sync_pin(shell,valid)
		var enabled: bool=state==[true,80,31]
		assert(f.ground_skill(shell)==(9005 if enabled else 0))
		assert(("星钉" in "".join(f.skill_notes(90,5)))==enabled)
		assert(("招架" in "".join(f.skill_notes(90,3)))==bool(state[0]))
	for no in [3,5]:
		for line in f.skill_notes(90,no):
			assert(shell.get_theme_default_font().get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=318)
	assert(f.pin_cell==Vector2i(17,32))
	shell.hp=0
	assert(not f.pin_left(shell))
	shell.hp=100
	c.maze_floor=1
	assert(not f.pin_left(shell))
	c.maze_floor=0
	f.pin_until=Time.get_ticks_msec()+600
	f.sync_pin(shell,valid)
	assert(f.pin_left(shell)<=600)
	shell.move_origin+=1
	assert(not f.pin_left(shell))
	shell.move_origin-=1
	f.pin_until=Time.get_ticks_msec()+100
	assert(not f.ground_skill(shell))
	for triple in [[0,130,80],[70,0,80],[70,130,0],[70,130,2],[70,130,101],[69,130,80],[770,130,80],[70,258,80]]:
		f.clear_pin()
		f.sync_pin(shell,valid)
		assert(f.pin_left(shell))
		var packet:=head.duplicate()
		for i in 3:
			if triple[i]:
				packet.append_array(shell._u16(47+i,triple[i]))
		f.sync_pin(shell,packet)
		assert(not f.pin_left(shell) and f.pin_origin==0)
	f.sync_pin(shell,valid)
	f.leave()
	assert(not f.pin_left(shell))
	shell.live_job=saved[0]
	shell.live_level=saved[1]
	f.learned=saved[2]
	f.bound=saved[3]
	shell.move_origin=saved[4]
	shell.hp=saved[5]
	shell.hero_return_enabled=saved[6]
	shell.hero_parry_enabled=saved[7]
	c.w=saved[8]
	c.h=saved[9]
	c.here=saved[10]
	c.maze_floor=saved[11]
	shell.floor_id=saved[12]
	f.sync_skills(shell,PackedByteArray())
	print("STAR PIN PASS legacy / learned / level / expiry / zone / malformed / replay / leave")

func check_ground_step(shell) -> void:
	var f=shell.field_mouse
	var saved: Array=[shell.live_job,f.learned,f.bound,shell.move_origin]
	f.bound=3
	for state in [[5,1,24,42],[5,5,8,42],[5,5,24,0],[4,5,24,42],[5,5,24,42]]:
		shell.live_job=state[0]
		f.learned=state[1]
		shell.move_origin=state[3]
		f.sync_skills(shell,shell._u8(63,state[2]))
		var active: bool=state==[5,5,24,42]
		assert(f.ground_skill(shell)==(503 if active else 0))
		if not f.slip_enabled:
			assert("点空地" not in "".join(f.skill_notes(5,3)))
	for line in f.skill_notes(5,3):
		assert(shell.get_theme_default_font().get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=318)
	var field=load("res://map_view.gd").new()
	field.map_key="grassland"
	field.w=384
	field.h=64
	field.blocked.resize(field.w*field.h)
	field.here=Vector2i(20,32)
	var hero_saved: Array=[shell.hero_step_enabled,shell.live_level]
	f.bound=2
	for state in [[90,20,3,1,false],[90,19,3,1,true],[90,20,1,1,true],[5,20,3,1,true],[90,20,3,0,true],[90,20,3,1,true]]:
		shell.live_job=state[0]
		shell.live_level=state[1]
		f.learned=state[2]
		shell.move_origin=state[3]
		shell.hero_step_enabled=state[4]
		f.sync_skills(shell,shell._u8(63,16))
		var enabled: bool=state==[90,20,3,1,true]
		assert(f.ground_skill(shell)==(9002 if enabled else 0))
		if not f.hero_step_enabled:
			assert("点空地" not in "".join(f.skill_notes(90,2)))
	assert("3.8 格" in f.step_error(90) and "5 敌" in f.skill_notes(90,2)[1])
	assert(f.step_clear(field,Vector2i(23,34),f.skill_reach(90,2)))
	assert(not f.step_clear(field,Vector2i(24,32),f.skill_reach(90,2)))
	for line in f.skill_notes(90,2):
		assert(shell.get_theme_default_font().get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=318)
	check_star_pin(shell)
	shell.hero_step_enabled=hero_saved[0]
	shell.live_level=hero_saved[1]
	print("HERO STEP PASS level / learned / legacy / origin / diagonal / 3.8")
	assert(f.step_clear(field,Vector2i(24,32),4))
	assert(not f.step_clear(field,Vector2i(24,33),4))
	assert(not f.step_clear(field,field.here,4))
	field.mobs=[{"zone":"grassland.farm","x":22,"y":32,"hp":42}]
	assert(not f.step_clear(field,Vector2i(22,32),4))
	assert(f.step_clear(field,Vector2i(24,32),4))
	field.blocked[32*field.w+21]=1
	assert(not f.step_clear(field,Vector2i(24,32),4))
	assert(not f.step_clear(field,Vector2i(22,34),4))
	field.here=Vector2i(15,32)
	assert(not f.step_clear(field,Vector2i(13,32),4))
	field.here=Vector2i(191,32)
	assert(not f.step_clear(field,Vector2i(192,32),4))
	field.free()
	shell.live_job=saved[0]
	f.learned=saved[1]
	f.bound=saved[2]
	shell.move_origin=saved[3]
	f.sync_skills(shell,PackedByteArray())
	print("GROUND STEP PASS class / skill / capability / origin / distance / monster / corner / camp / zone")

func check_divine(shell) -> void:
	var f=shell.field_mouse
	var saved: Array=[shell.live_job,f.learned]
	shell.live_job=4
	f.learned=63
	for points in [0,1,2,3,4,5,255]:
		f.sync_skills(shell,shell._u8(63,63)+shell._u8(57,points)+shell._u32(58,507))
		assert(f.divine_enabled and not f.combo_enabled and not f.slip_enabled and not f.focus_enabled)
		assert(f.charge==mini(points,5) and f.blessing_heal()==2+mini(points,5)*2)
		assert("507" in f.divine_tip() and "+%d%%"%(mini(points,5)*6) in f.divine_tip())
		assert("6 格" not in "".join(f.skill_notes(4,1)))
		for no in range(2,7):
			assert("横纵各 6 格" in "".join(f.skill_notes(4,no)))
		for no in [3,5]:
			assert("实际回血" in "".join(f.skill_notes(4,no)))
		assert("扣蓝" in f.skill_notes(4,6)[1] and "队友另获" in f.skill_notes(4,6)[3])
	for state in [[4,31],[4,0],[5,63],[3,63],[90,63]]:
		shell.live_job=state[0]
		f.sync_skills(shell,shell._u8(63,state[1])+shell._u8(57,3))
		assert(not f.divine_enabled and f.blessing_heal()==0 and "支援" not in "".join(f.skill_notes(4,3)))
	var peers: Array=[{"cid":8,"x":16,"y":26},{"cid":9,"x":17,"y":20},{"cid":10,"x":192,"y":20}]
	assert(FieldHud.blessing_range(Vector2i(10,20),peers,8)=="可支援")
	assert(FieldHud.blessing_range(Vector2i(10,20),peers,9)=="7 格")
	assert(FieldHud.blessing_range(Vector2i(191,20),peers,10)=="跨区")
	assert(FieldHud.blessing_range(Vector2i(10,20),peers,11)=="同图")
	shell.live_job=saved[0]
	f.learned=saved[1]
	f.sync_skills(shell,PackedByteArray())
	print("DIVINE HUD PASS 0..5 / cap / shield / six skills / party 6,7 / zone / legacy")

func check_combo(shell) -> void:
	var f=shell.field_mouse
	var saved: Array=[shell.live_job,f.learned]
	shell.live_job=5
	f.learned=63
	for points in [0,1,2,3,4,5,255]:
		f.sync_skills(shell,shell._u8(63,15)+shell._u8(57,points)+shell._u32(58,507))
		assert(f.combo_enabled and not f.focus_enabled and f.barrier==507)
		assert(f.charge==mini(points,5) and f.combo_bonus()==6*mini(points,5))
		assert(f.sheath_ready()==(points>=2))
		assert("命中" in f.skill_notes(5,2)[0] and "直线" in f.skill_notes(5,3)[0])
		assert("两次" in f.skill_notes(5,4)[0] and "一次" in f.skill_notes(5,4)[1])
		assert("换招" in f.skill_notes(5,1)[1] and "2.5 秒" in f.skill_notes(5,6)[3])
		assert("短盾" not in "".join(f.skill_notes(5,5)))
	f.learned=31
	assert(not f.sheath_ready())
	for state in [[5,7],[4,15],[5,0]]:
		shell.live_job=state[0]
		f.sync_skills(shell,shell._u8(63,state[1])+shell._u8(57,3))
		assert(not f.combo_enabled and f.charge==3 and "短盾" not in "".join(f.skill_notes(5,6)))
	shell.live_job=saved[0]
	f.learned=saved[1]
	f.sync_skills(shell,PackedByteArray())
	print("COMBO HUD PASS 0..5 / cap / 2-point shield / learned / class / legacy")

func check_recent_gains() -> void:
	var state:={"live_cid":3,"live_scene":8,"live_level":75,"live_xp":200,"coins":900,"wallet_rev":5,"collecting_people":false}
	var gains:=FieldHud.RecentGains.new()
	gains.read(state,0)
	assert(gains.xp_gain==0 and gains.money_gain==0)
	state.collecting_people=true
	state.live_xp+=1542
	state.coins+=4272
	state.wallet_rev+=6
	gains.read(state,10)
	assert(gains.xp_gain==0 and gains.money_gain==0)
	state.collecting_people=false
	gains.read(state,20)
	gains.read(state,21)
	assert(gains.xp_gain==1542 and gains.money_gain==4272)
	state.live_xp+=60
	state.coins+=12
	state.wallet_rev+=1
	gains.read(state,210)
	assert(gains.xp_gain==1602 and gains.money_gain==4284)
	state.wallet_rev-=1
	state.coins-=12
	gains.read(state,215)
	assert(gains.money_gain==4284)
	state.wallet_rev+=2
	state.coins-=88
	gains.read(state,220)
	assert(gains.money_gain==0 and gains.xp_gain==1602)
	gains.read(state,20+gains.WINDOW_MS)
	assert(gains.xp_gain==0)
	state.live_level+=1
	state.live_xp=5000
	state.coins+=10
	state.wallet_rev+=1
	gains.read(state,3000)
	assert(gains.xp_gain==0 and gains.money_gain==10)
	state.live_scene+=1
	state.live_xp+=200
	gains.read(state,3010)
	assert(gains.xp_gain==0 and gains.money_gain==0)
	state.live_cid+=1
	state.coins+=50000
	state.wallet_rev+=1
	gains.read(state,3020)
	assert(gains.money_gain==0)
	print("RECENT GAINS PASS snapshot / duplicate / batched kills / spend / expiry / level / scene / character")

func flat_tasks() -> void:
	var shell = load("res://scenes/Main.tscn").instantiate()
	root.add_child(shell)
	shell.set_process(false)
	shell.live_cid = 1
	shell.live_job = 1
	check_focus(shell)
	check_combo(shell)
	check_divine(shell)
	check_recent_gains()
	check_ground_step(shell)
	shell.map_view.bell.ready = true
	shell._gate_chrome()
	assert(not shell._page_open("任务"))
	shell.toggle_system()
	shell.system_menu.buttons["任务"].pressed.emit()
	assert(shell._page_open("任务") and not shell.system_menu.visible)
	await process_frame
	shell._pop_panel()
	var f = shell.field_mouse
	shell.live_level = 150
	f.learned = 63
	for books in [1,3,7,15,31,63]:
		f.books = books
		f.learned = books
		var job: Array = shell.Pages.profession_task(shell)
		assert(job[0]=={1:"猎场委托",3:"第三本技能书",7:"第四本技能书",15:"第五招",31:"第六招",63:"职业技能"}[books])
	f.learned = 15
	assert(shell.Pages.profession_task(shell)[0]=="哨所已解围")
	f.learned = 31
	assert(shell.Pages.profession_task(shell)[0]=="深海守卫已击败")
	shell.live_job = 90
	f.learned = 1
	assert("月弧" in shell.Pages.profession_task(shell)[1])
	var field = shell.map_view
	field.map_key = "grassland"
	field.mobs.clear()
	field.mobs.append({"hp":40,"max":100,"zone":"grassland.test","x":24,"y":32,"eid":777})
	assert(f.monster_at(field,Vector2i(24,32)).eid==777)
	assert(f.monster_at(field,Vector2i(24,33)).eid==777)
	assert(f.monster_at(field,Vector2i(25,32)).is_empty())
	shell.live_scene = 11
	check_seats(shell)
	check_invites(shell)
	shell.live_job=1
	shell._push_panel("技能")
	await process_frame
	var body: ScrollContainer=shell.focus_stack.back().get_meta("body")
	var tiles:=body.get_child(0).find_children("*","Button",true,false)
	assert(tiles.size()==6 and tiles[5].get_rect().end.y<=body.size.y)
	for i in range(1,tiles.size()):
		assert(tiles[i-1].get_rect().end.y<=tiles[i].position.y,"skills %d %s %s in %s"%[i,tiles[i-1].get_rect(),tiles[i].get_rect(),body.size])
	assert("嘲讽" in tiles[3].tooltip_text and "高塔" in tiles[3].tooltip_text)
	check_frost_flag(shell)
	check_slow_flag(shell)
	check_main_training(shell)
	shell._pop_panel()
	var held := {"box":3,"slot":101,"iid":94,"rev":1,"tpl":2100001,"qty":1}
	shell.cells.assign([held])
	shell.locker_total = 1
	shell._push_panel("背包")
	var bag = shell.satchel
	bag.switch(bag.tabs().find("暂存"))
	assert(bag.items[0].slot==101 and bag.command(held)[0]=="取回至行囊")
	shell._on_frame(shell.MSG_REJECT,shell._u16(3,1012))
	assert("暂存" in f.tip and "腾出" in shell.status_lbl.text)
	bag.switch(0)
	shell.locker_total = 48
	shell._on_frame(shell.MSG_REJECT,shell._u16(3,1012))
	assert("行囊和暂存已满" in f.tip)
	shell.cells.clear()
	shell.locker_total = 0
	shell._sync_bag()
	assert(bag.page==bag.BAG and not "暂存" in bag.tabs())
	check_sized_bag(shell,bag)
	check_anchored_bag(shell,bag)
	shell._pop_panel()
	check_ground_rights(shell)
	check_peer_identity(shell)
	check_bound_gear(shell.Satchel)
	check_offhand_rules(shell)
	check_respawn(shell)
	check_recovery(shell)
	shell.free()
