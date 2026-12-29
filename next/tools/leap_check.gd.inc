# Play through the real skill strip and model hit test. Use the CAST packet,
# not the monster's interpolated position, to check the final landing.
func check_leap() -> void:
	var c=s.map_view
	var hud=game.journey.hud
	await wait_for(func():return game.active and game.map_name=="grassland" and not s.collecting_people and not c.mobs.is_empty() and hud.slots.has(3),"草场技能验证就绪")
	var f=s.field_mouse
	var meteor: bool="--check-meteor" in OS.get_cmdline_user_args() or "--check-recovery" in OS.get_cmdline_user_args()
	assert(s.live_level==40 and f.learned & 4)
	assert(s.live_job==2 if meteor else s.live_job==1 and f.leap_enabled)
	assert(f.slow_enabled==s.field_slow_enabled)
	if f.slow_enabled:
		var slow_notes: String="".join(f.skill_notes(s.live_job,4 if meteor else 3))
		assert(("30%" if meteor else "20%") in slow_notes and "15%" in slow_notes)
		print("FIELD SLOW NOTES ",s.live_job," ",slow_notes)
	if "--check-meteor" in OS.get_cmdline_user_args():
		assert(f.frost_enabled and not (f.learned&32))
		assert("精英 0.6 秒" in f.skill_notes(2,6)[1])
		print("FROST SELF PASS mage before level 140")
	await get_tree().process_frame
	if "--check-recovery" in OS.get_cmdline_user_args():
		# Ready before any mouse event, including the first weapon pointer update.
		assert(s.Satchel.catalog.has(game.view.wardrobe.main))
		# Finish streaming the first field before timing a six-tick window.
		# The server keeps running even when the client stalls during loading.
		var smooth:=0
		var limit:=Time.get_ticks_msec()+5000
		while smooth<5 and Time.get_ticks_msec()<limit:
			var started:=Time.get_ticks_msec()
			await get_tree().process_frame
			smooth=smooth+1 if Time.get_ticks_msec()-started<80 else 0
	click_control(hud.strip,hud.slots[3].get_center())
	assert(f.bound==3 and f.skill_reach(s.live_job,3)==(6. if meteor else 4.))
	# Prefer a visible wolf near the edge of the new reach. Other wolves may
	# have closed to melee distance while this client loaded the field.
	var point:=Vector2.ZERO
	var target: Dictionary={}
	var best:=INF
	for foe in c.mobs:
		var node: Node3D=game.actors.get("m"+str(foe.eid))
		if not is_instance_valid(node):
			continue
		var projected: Vector2=game.view.camera.unproject_position(node.position+Vector3.UP*.85)
		if "--check-recovery" in OS.get_cmdline_user_args() and not f.within_reach(s,Vector2i(foe.x,foe.y))&f.BASIC:
			continue
		var score:=absf(Vector2i(foe.x,foe.y).distance_to(c.here)-4.)
		if score<best and game.enemy_at(projected).get("eid")==foe.eid:
			best=score
			point=projected
			target=foe
	assert(not target.is_empty())
	if "--check-meteor" in OS.get_cmdline_user_args():
		# A loot nameplate can overlap a live wolf. Also cover the frame
		# after the server removes the item but before the next layout.
		var labels=game.journey.loot
		var id:=987654321
		assert(not f.drops.has(id) and not labels.boxes.has(id))
		var seq: int=s.action_seq
		labels.boxes[id]=Rect2(point-Vector2(60,12),Vector2(120,24))
		f.drops[id]={"at":c.here,"coin":1,"tpl":0,"title":"1 AQUA"}
		assert(game.enemy_at(point).is_empty())
		click_point(point,true)
		f.drops.erase(id)
		assert(s.action_seq==seq and f.mode=="")
		click_point(point)
		assert(s.action_seq==seq and f.mode=="")
		labels.boxes.erase(id)
		assert(game.enemy_at(point).get("eid")==target.eid)
		print("LOOT OCCLUSION PASS right click / expired left click")
	if meteor:
		await check_meteor(point,target.eid)
		return
	var before: int=s.move_origin
	var poses: Array[Dictionary]=[]
	s.field_action.connect(func(eid,skill,_seconds,packet):
		if skill==103:
			poses.append({"eid":eid,"from":Vector2i(s._u16_of(packet,12),s._u16_of(packet,13))/4,
				"to":Vector2i(s._u16_of(packet,18),s._u16_of(packet,19))/4,"radius":s._u16_of(packet,15)}))
	print("LEAP CLICK ",c.here," -> ",Vector2i(target.x,target.y)," mob ",target.eid)
	click_point(point,true)
	await wait_for(func():return not poses.is_empty(),"右键跃斩起手")
	var cast: Dictionary=poses.front()
	print("LEAP CAST ",cast)
	assert(cast.eid==target.eid and cast.radius==1500 and cast.from!=cast.to)
	assert(cast.from.distance_squared_to(cast.to)<=16)
	if not shots.is_empty() and is_instance_valid(game.leap.mark):
		await RenderingServer.frame_post_draw
		assert(get_viewport().get_texture().get_image().save_png(shots.path_join("leap-start.png"))==OK)
	await wait_for(func():return s.move_origin!=before and c.here==cast.to and f.cooldown_left()>0,"服务器确认落地与冷却")
	await wait_for(func():return not game.leap.body and game.view.player.position.distance_to(game.target)<.02,"跃斩镜头和关节复位")
	assert(poses.size()==1 and f.mode=="" and game.live_avatar().get_meta("vault",0.)==0.)
	await shot("leap-landed")
	print("LEAP LANDING PASS ",cast.from," -> ",cast.to)
	get_tree().quit()

# The queen can back away behind a skeleton or a loot label. Sample the
# visible body, and send a real right click only if the live hit test agrees.
func combo_target(id: int) -> Vector2:
	var foe: Node3D=game.actors.get("m"+str(id))
	if not is_instance_valid(foe):
		return Vector2.ZERO
	var extent: Vector2=foe.get_meta("body_size",Vector2(1.8,.4))
	var camera: Camera3D=game.view.camera
	for height in [.55,.8,.3]:
		for side in [0.,.55,-.55]:
			var body: Vector3=foe.position+Vector3.UP*extent.x*height+camera.global_basis.x*extent.y*side
			var point:=camera.unproject_position(body)
			if game.enemy_at(point).get("eid")==id:
				return point
	return Vector2.ZERO

func check_weapon_wait() -> void:
	await wait_for(func():return game.active and game.map_name=="frostvalley" and not s.collecting_people and not queen(game).is_empty(),"武器间隔测试就绪")
	var f=s.field_mouse
	var id: int=queen(game).eid
	await get_tree().process_frame
	await wait_for(func():return not game.journey.hud.blocked and combo_target(id)!=Vector2.ZERO and combo_distance()<=3,"冰晶女王进入普攻范围")
	var interval: int=s.Satchel.profile(s.main_tpl,s.live_job,s.weapon_reach_enabled).x
	var hits: Array[int]=[]
	var waits: Array[Dictionary]=[]
	s.hit_confirmed.connect(func(eid,_damage,_crit,skill,seq):
		if eid==id and skill==0:
			hits.append(seq))
	s.basic_deferred.connect(func(eid,seq,ms):
		waits.append({"id":eid,"seq":seq,"ms":ms,"mode":f.mode,"prediction":game.predicted_target,
			"remaining":f.basic_ready_tick-f.rejected_tick,"stamp":f.rejected_tick}))
	# Prime the server's weapon interval without advancing the local mouse
	# timer. The second action goes through the normal left-click path.
	var point:=combo_target(id)
	s._server_attack(id)
	var first: int=s.action_seq
	click_point(point)
	var early: int=s.action_seq
	print("WEAPON CLICK ",id," at ",point," / ",first," -> ",early," / ",f.mode," / ",f.last_basic," / ",f.target)
	# Mouse pursuit can issue a movement stop before the basic action.
	assert(early>first and f.mode=="attack" and f.last_basic==early and f.target==id)
	await wait_for(func():return not waits.is_empty() or early in hits,"核对过早普攻回执")
	assert(waits.size()==1 and early not in hits)
	var receipt: Dictionary=waits[0]
	print("WEAPON WAIT ",receipt," interval ",interval)
	assert(receipt.id==id and receipt.seq==early and receipt.mode=="attack" and not receipt.prediction)
	assert(receipt.stamp>0 and receipt.remaining>0 and receipt.remaining<=interval)
	assert(receipt.ms==receipt.remaining*50+12)
	await wait_for(func():return hits.size()>=2,"武器间隔结束后自动续击")
	assert(hits[0]==first and hits[1]>early and early not in hits and waits.size()==1)
	assert(f.mode=="attack" and f.target==id and f.cooldown_left()==0)
	print("WEAPON WAIT PASS ",hits," skipped ",early," / ",receipt.remaining," ticks")
	get_tree().quit()

func combo_distance() -> int:
	var boss:=queen(game)
	if boss.is_empty():
		return 999
	return s._cheb(s.map_view.here,Vector2i(boss.x,boss.y))

# 506 checks its 2.8-cell circle again five ticks after the first hit.
# Start within one cell so the queen can retreat and still take both.
func close_for_sheath() -> void:
	for attempt in 6:
		if combo_distance()<=1:
			return
		var boss:=queen(game)
		assert(not boss.is_empty())
		var goal:=Vector2i(boss.x,boss.y)
		s._server_move(goal)
		await wait_for(func():return s.map_view.here==goal or combo_distance()<=1,"归鞘移至近身")
		s._server_move(s.map_view.here,false,false,true,true)
	assert(combo_distance()<=1)

func check_combo_cast() -> void:
	var hud=game.journey.hud
	await wait_for(func():return game.active and game.map_name=="frostvalley" and not s.collecting_people and hud.slots.has(6) and not queen(game).is_empty(),"冰晶女王近身战")
	var f=s.field_mouse
	print("COMBO START level ",s.live_level," learned ",f.learned," enabled ",f.combo_enabled)
	assert(s.live_job==5 and s.live_level==160 and f.learned==63 and f.charge==0)
	var casts: Dictionary={}
	var refused: Array[int]=[]
	var points: Array[int]=[]
	var shields: Array[int]=[]
	var before_sheath:=0
	var hits: Array[int]=[]
	var id: int=queen(game).eid
	s.field_action.connect(func(eid,skill,_seconds,body):
		if eid==id and skill>=501 and skill<=506:
			casts[s._u32_of(body,2)]=skill)
	s.range_rejected.connect(func(seq):
		refused.append(seq)
		casts.erase(seq))
	s.hit_confirmed.connect(func(eid,damage,_crit,skill,seq):
		if eid==id and damage>0 and skill>=501 and skill<=506:
			assert(casts.get(seq)==skill)
			hits.append(skill)
			print("COMBO SEGMENT ",skill," seq ",seq," distance ",combo_distance()," damage ",damage))
	for no in [1,4,2,6,1,1,3,5,1]:
		await wait_for(func():return f.cooldown_left()==0 and not queen(game).is_empty(),"等候技能 "+str(no))
		await get_tree().process_frame
		click_control(hud.strip,hud.slots[no].get_center())
		assert(f.bound==no)
		if no in [5,6]:
			point_at(hud.strip.position+hud.slots[no].get_center())
			await shot("combo-full" if no==6 else "combo-cut")
		# The queen retreats during windup. Only a matching range refusal
		# permits another manual click. Neither points nor cooldown are paid.
		var prev:=hits.size()
		var saved: int=f.charge
		var count:=2 if no in [4,6] else 1
		for attempt in 4:
			if no==6:
				await close_for_sheath()
			await wait_for(func():return combo_target(id)!=Vector2.ZERO,"选中冰晶女王")
			var point:=combo_target(id)
			assert(point!=Vector2.ZERO)
			if no==6:
				before_sheath=f.barrier
				print("COMBO SHEATH APPROACH ",s.map_view.here," distance ",combo_distance())
			var before: int=s.action_seq
			point_at(point)
			click_point(point,true)
			await wait_for(func():return (hits.size()>=prev+count and f.cooldown_left()>0) or (s.action_seq>before and s.action_seq in refused and f.mode==""),"结算 "+f.skill_name(5))
			if hits.size()==prev+count:
				break
			assert(attempt<3 and hits.size()==prev and f.charge==saved and f.cooldown_left()==0)
			print("COMBO RANGE REFUSAL ",s.action_seq," retained ",saved)
			await get_tree().create_timer(.2).timeout
		await get_tree().process_frame
		points.append(f.charge)
		shields.append(f.barrier)
		print("COMBO HIT ",no," ",points," ",shields," HP ",s.hp," boss ",queen(game).get("hp",0))
		if no==4:
			await shot("combo-double")
		if no==6:
			await shot("combo-shield")
	assert(casts.values()==[501,504,502,506,501,501,503,505,501])
	assert(hits==[501,504,504,502,506,506,501,501,503,505,501])
	assert(f.combo_enabled and points==[1,3,5,0,1,2,4,0,1])
	assert(shields[2]>0 and shields[3]>before_sheath and shields[4]<shields[3])
	await relog()
	await wait_for(func():return s.field_mouse.combo_enabled and s.field_mouse.charge==0 and s.field_mouse.barrier==0,"重登不保留连击和护盾")
	print("COMBO CAST PASS ",points," / ",shields," / ",hits)
	get_tree().quit()

func check_focus_shot() -> void:
	var hud=game.journey.hud
	var c=s.map_view
	await wait_for(func():return game.active and game.map_name=="grassland" and not s.collecting_people and hud.slots.has(5) and s.field_mouse.focus_enabled,"贯心箭就绪")
	var f=s.field_mouse
	assert(s.live_job==3 and s.live_level==80 and f.wind_enabled and f.learned&16)
	click_control(hud.strip,hud.slots[5].get_center())
	assert(f.bound==5 and f.skill_reach(3,5)==7.)
	await wait_for(func():return f.charge==3 and hud.meter.visible and "3 / 3" in hud.meter.tooltip_text,"站定蓄满三格")
	assert(f.piercing_percent()==224)
	point_at(hud.strip.position+hud.slots[5].get_center())
	await shot("focus-full")
	var point:=Vector2.ZERO
	for mob in c.mobs:
		var foe: Node3D=game.actors.get("m"+str(mob.eid))
		if not foe or not f.within_reach(s,Vector2i(mob.x,mob.y))&f.SKILL:
			continue
		var pos: Vector2=game.view.camera.unproject_position(foe.position+Vector3.UP*.85)
		if game.enemy_at(pos).get("eid")==mob.eid:
			point=pos
			break
	assert(point!=Vector2.ZERO)
	var starts: Array[int]=[]
	var snapshots: Array[int]=[]
	s.field_action.connect(func(_eid,skill,_windup,packet):
		if skill==305:
			starts.append(s._u32_of(packet,2)))
	# A slow frame can drain multiple SELF snapshots. Observe the actual
	# zero-charge release even when the next recharge arrives in that frame.
	s.equipment_ready.connect(func():
		if not starts.is_empty() and f.cooldown_left()>0 and (snapshots.is_empty() or snapshots.back()!=f.charge):
			snapshots.append(f.charge)
			print("FOCUS RECEIPT ",f.charge," ",f.piercing_percent(),"%"))
	point_at(point)
	var before: int=s.action_seq
	click_point(point,true)
	assert(s.action_seq>before)
	await wait_for(func():return not starts.is_empty(),"贯心箭起手回执")
	await wait_for(func():return 0 in snapshots,"放箭后消耗三格")
	assert(starts.size()==1 and f.bound==5)
	await shot("focus-released")
	await wait_for(func():return f.charge>=1,"出手后重新蓄力")
	game.go(Vector2i(10,32))
	await wait_for(func():return c.here==Vector2i(10,32) and f.charge==0,"回到营地清空专注")
	print("FOCUS SHOT PASS 224% / one shot / 188% / recharge / safe camp")
	get_tree().quit()

func check_slip(strike: bool,hero:=false,returning:=false) -> void:
	var hud=game.journey.hud
	var c=s.map_view
	var slot:=2 if hero else 3
	var id:=9002 if hero else 503
	var tag:="hero-step" if hero else "slip"
	await wait_for(func():return game.active and game.map_name=="grassland" and not s.collecting_people and hud.slots.has(slot) and s.move_origin,"穿行猎场就绪")
	var f=s.field_mouse
	var start: Vector2i=c.here
	var dest:=start+Vector2i(4 if strike else -4,0)
	if hero:
		dest=start+(Vector2i(3,0) if strike else Vector2i(-3,2))
	var before: int=s.move_origin
	var mastery: int=f.mastery[slot-1]
	var old_mp: int=s.mp
	var seq: int=s.action_seq
	if hero:
		assert(s.live_job==90 and f.hero_step_enabled and not f.slip_enabled and not f.combo_enabled)
	else:
		assert(s.live_job==5 and f.slip_enabled and f.combo_enabled and not f.wind_enabled and f.charge==0)
	await get_tree().process_frame
	assert(f.ground_skill(s)==0)
	click_control(hud.strip,hud.slots[slot].get_center())
	assert(f.ground_skill(s)==id and "点空地" in f.skill_notes(s.live_job,slot)[1])
	var camera=game.view.camera
	var far: Vector2=camera.unproject_position(game.field_ground.world(Vector2(start)+Vector2(.5,5.5)))
	click_point(far,true)
	assert(s.action_seq==seq and ("3.8 格" if hero else "4 格") in f.tip and f.mode=="")
	var point: Vector2=camera.unproject_position(game.field_ground.world(Vector2(dest)+Vector2(.5,.5)))
	point_at(point)
	await wait_for(func():return is_instance_valid(game.step_guide) and game.step_guide.visible and game.step_limit.visible,"穿行范围和落点方向")
	assert(game.step_kind==id and is_equal_approx(game.step_guide.basis.z.length(),start.distance_to(dest)))
	assert(f.active_notice(Time.get_ticks_msec())!=f.step_error(s.live_job))
	assert(c.here==start and s.action_seq==seq and game.actor_at(point).is_empty())
	var starts: Array[PackedByteArray]=[]
	var hits: Array[int]=[]
	s.field_action.connect(func(_target,skill,_windup,packet):
		if skill==id:
			starts.append(packet))
	s.hit_confirmed.connect(func(eid,damage,_crit,skill,_req):
		if skill==id and damage>0:
			hits.append(eid))
	var name_:="hit" if strike else "empty"
	print("SLIP AIM ",name_," ",start," -> ",dest)
	await shot(tag+"-"+name_+"-aim")
	click_point(point,true)
	await wait_for(func():return c.here==dest and s.move_origin!=before and f.cooldown_left()>0,"穿行实际落点")
	assert(starts.size()==1 and s._u32_of(starts[0],4)==0 and s._u8_of(starts[0],23)==1)
	assert(Vector2i(s._u16_of(starts[0],18),s._u16_of(starts[0],19))==dest*4+Vector2i(2,2))
	await shot(tag+"-"+name_+"-land")
	await wait_for(func():return not game.leap.body and game.view.player.position.distance_to(game.target)<.02,"位移结束")
	print(tag," RESULT ",name_," ",hits," points ",f.charge," mastery ",f.mastery[slot-1]-mastery," ",s.swing_note)
	assert(f.mode=="" and not game.step_guide.visible and not game.step_limit.visible)
	assert(f.barrier==0 and f.charge==int(strike and not hero) and f.mastery[slot-1]==mastery+int(strike)*(2 if hero else 1))
	assert(s.mp<old_mp and game.leap.skill_id==id)
	if strike:
		assert(not hits.is_empty() if hero else 3 in hits)
	else:
		assert(hits.is_empty() and "穿行未命中" in s.swing_note)
	print("HERO STEP PASS " if hero else "SLIP PASS ",name_," ",start," -> ",dest)
	if returning:
		await check_hero_return(start,dest)
	elif hero:
		assert(not f.pin_left(s) and not f.hero_return_enabled and not f.hero_parry_enabled)
	get_tree().quit()

func check_hero_return(pin: Vector2i,from_cell: Vector2i) -> void:
	var f=s.field_mouse
	var hud=game.journey.hud
	var c=s.map_view
	var before: int=s.move_origin
	var seq: int=s.action_seq
	var mastery: int=f.mastery[4]
	assert(f.hero_return_enabled and f.hero_parry_enabled and f.pin_cell==pin)
	assert(f.pin_left(s)>0 and f.pin_left(s)<=5000 and game.star_pin.visible)
	assert(game.star_pin.position.distance_to(game.field_ground.world(Vector2(pin)+Vector2(.5,.5)))<.1)
	click_control(hud.strip,hud.slots[5].get_center())
	assert(f.ground_skill(s)==9005 and f.skill_reach(90,5)==2.5)
	# The pointer is deliberately off the pin, beyond the attack radius.
	var ground:=from_cell+Vector2i(3,0)
	var point: Vector2=game.view.camera.unproject_position(game.field_ground.world(Vector2(ground)+Vector2(.5,.5)))
	point_at(point)
	if f.cooldown_left()>200:
		click_point(point,true)
		assert(s.action_seq==seq and f.pin_left(s)>0 and "冷却" in f.tip)
	await wait_for(func():return not f.cooldown_left(),"穿步共享冷却结束")
	assert(f.pin_left(s)>100 and s.action_seq==seq and game.actor_at(point).is_empty())
	assert(not game.step_limit.visible and not game.step_guide.visible)
	var casts: Array[PackedByteArray]=[]
	s.field_action.connect(func(_eid,skill,_duration,body):
		if skill==9005:
			casts.append(body))
	s._server_attack(0,9005,ground)
	assert(s.action_seq==seq)
	click_point(point,true)
	assert(s.action_seq==seq+1)
	await wait_for(func():return c.here==pin and s.move_origin!=before and f.cooldown_left()>0,"服务端确认返身")
	assert(casts.size()==1 and s._u8_of(casts[0],23)==1 and s._u32_of(casts[0],4)==0)
	assert(Vector2i(s._u16_of(casts[0],18),s._u16_of(casts[0],19))==pin*4+Vector2i(2,2))
	await wait_for(func():return not game.leap.body and not game.star_pin.visible,"星钉已消耗")
	assert(game.leap.skill_id==9005 and game.leap.landing==pin and "返身" in s.swing_note)
	assert(f.mastery[4]==mastery and f.barrier==0 and not f.pin_left(s) and not f.ground_skill(s))
	click_point(point,true)
	assert(s.action_seq==seq+1)
	print("HERO RETURN PASS ",from_cell," -> ",pin," attack range unchanged / no shield / no practice / single use")

func check_windstep() -> void:
	var hud=game.journey.hud
	var c=s.map_view
	await wait_for(func():return game.active and game.map_name=="grassland" and not s.collecting_people and hud.slots.has(4) and s.move_origin,"风之步猎场就绪")
	var f=s.field_mouse
	assert(s.live_job==3 and f.wind_enabled and not f.leap_enabled)
	var dest:=Vector2i(20,35)
	var here: Vector2i=c.here
	var before: int=s.move_origin
	var mastery: int=f.mastery[3]
	var seq: int=s.action_seq
	await get_tree().process_frame
	click_control(hud.strip,hud.slots[4].get_center())
	assert(f.wind_bound(s) and "空地" in f.skill_notes(3,4)[0])
	var camera=game.view.camera
	var outside: Vector2=camera.unproject_position(game.field_ground.world(Vector2(20.5,36.5)))
	click_point(outside,true)
	assert(s.action_seq==seq and "3 格" in f.tip and f.mode=="")
	var point: Vector2=camera.unproject_position(game.field_ground.world(Vector2(dest)+Vector2(.5,.5)))
	point_at(point)
	await wait_for(func():return is_instance_valid(game.step_limit) and game.step_limit.visible,"三格距离指引")
	assert(c.here==here and game.actor_at(point).is_empty() and f.barrier==0)
	var starts: Array[PackedByteArray]=[]
	s.field_action.connect(func(_target,skill,_seconds,packet):
		if skill==304:
			starts.append(packet))
	await shot("windstep-ready")
	click_point(point,true)
	await wait_for(func():return c.here==dest and s.move_origin!=before and f.barrier>0 and f.cooldown_left()>0,"风之步落点、位移标识、护盾与冷却")
	assert(starts.size()==1 and s._u32_of(starts[0],4)==0)
	var landed:=Vector2i(s._u16_of(starts[0],18),s._u16_of(starts[0],19))/4
	assert(landed==dest and f.mastery[3]==mastery and f.mode=="")
	await wait_for(func():return not game.leap.body and game.view.player.position.distance_to(game.target)<.02,"风之步收势")
	assert(not game.step_limit.visible and f.mastery[3]==mastery)
	assert("位移护盾" in s.swing_note)
	await shot("windstep-landed")
	print("WINDSTEP PASS ",here," -> ",dest," shield ",f.barrier," mastery ",mastery)
	get_tree().quit()

func check_meteor(point: Vector2,eid: int) -> void:
	var starts: Array[PackedByteArray]=[]
	var commits: Array[PackedByteArray]=[]
	var marks: Array[Node3D]=[]
	var basics: Array[Vector2i]=[]
	var meteor_hits: Array[int]=[]
	var first_basic: Array[bool]=[]
	s.field_action.connect(func(_target,skill,_seconds,packet):
		if skill==203:
			starts.append(packet))
	s.hit_confirmed.connect(func(target,_amount,_critical,skill,seq):
		if skill==203:
			meteor_hits.append(seq)
		elif skill==0:
			first_basic.append(meteor_hits.is_empty())
			basics.append(Vector2i(target,seq)))
	s.field_area.connect(func(packet):
		commits.append(packet)
		for effect in game.effects.get_children():
			if effect.get_script()==game.Area:
				marks.append(effect))
	var retry: bool="--check-recovery" in OS.get_cmdline_user_args()
	var seq:=0
	var sent:=0
	var regular:=0
	var wait_ms:=0
	var delays: Array[Dictionary]=[]
	s.basic_deferred.connect(func(target,request,duration):
		delays.append({"eid":target,"seq":request,"delay":duration,"active":s.action_seq,
			"mode":s.field_mouse.mode,"prediction":game.predicted_target,"time":Time.get_ticks_msec()}))
	point_at(point)
	click_point(point,true)
	if retry:
		# Send both clicks in order, without waiting for a network round
		# trip. Even phase 1 can be batched with phase 3 on a busy host.
		var f=s.field_mouse
		click_point(point)
		seq=s.action_seq
		sent=Time.get_ticks_msec()
		regular=f.next_hit
		assert(f.mode=="attack" and f.last_basic==seq and regular>sent)
		# Observe the accepted receipt itself. Several frames, including a
		# commit with a shorter cooldown, may be drained in one update.
		await wait_for(func():return not delays.is_empty(),"收到同一次普攻的收招等待")
		var receipt: Dictionary=delays.front()
		print("BASIC WAIT ",receipt," input=",sent," request=",seq)
		assert(receipt.eid==eid and receipt.seq==seq and receipt.active==seq)
		assert(receipt.mode=="attack" and not receipt.prediction)
		wait_ms=receipt.delay
		assert(wait_ms>0)
	await wait_for(func():return not commits.is_empty(),"流星收到地面锁定")
	assert(starts.size()==1 and commits.size()==1 and marks.size()==1)
	var cast: PackedByteArray=commits.front()
	assert(s._u32_of(cast,4)==eid and s._u32_of(cast,5)==203 and s._u8_of(cast,6)==3)
	assert(s._u8_of(starts[0],21)==1 and s._u32_of(starts[0],2)==s._u32_of(cast,2))
	assert(s._q_of(cast,9)-s._q_of(cast,7)==20 and s._u16_of(cast,20)==20)
	var centre:=Vector2(s._u16_of(cast,18),s._u16_of(cast,19))*.25
	var world: Vector3=game.field_ground.world(centre)+Vector3.UP*.05
	var mark=marks.front()
	assert(mark.position.is_equal_approx(world) and mark.delay==1. and mark.radius==2.)
	assert(not game.aim_valid and game.pending_area==Vector2i.ZERO)
	var count: int=game.effects.get_child_count()
	game.on_area(cast)
	assert(game.effects.get_child_count()==count)
	print("METEOR LOCK ",centre," radius ",mark.radius," delay ",mark.delay)
	var recovery: int=s._u16_of(cast,22)
	if retry:
		if recovery:
			assert(recovery==6 and wait_ms<=712 and wait_ms<regular-sent)
			await wait_for(func():return not basics.is_empty(),"收招后普攻命中，流星仍在下落")
			assert(first_basic==[true] and basics==[Vector2i(eid,seq+1)] and s.action_seq==seq+1)
			assert(is_instance_valid(mark) and mark.position.is_equal_approx(world))
			print("EARLY BASIC PASS ",Time.get_ticks_msec()-sent," ms after click, ahead of meteor")
		else:
			assert(basics.is_empty())
		print("BASIC RETRY PASS ",regular-sent," -> ",wait_ms," ms, sequence ",seq)
	else:
		await get_tree().create_timer(.36).timeout
		assert(is_instance_valid(mark) and mark.position.is_equal_approx(world))
	if not shots.is_empty():
		await RenderingServer.frame_post_draw
		assert(get_viewport().get_texture().get_image().save_png(shots.path_join("meteor.png"))==OK)
	await wait_for(func():return not is_instance_valid(marks.front()),"流星落地并清除落区")
	assert(starts.size()==1 and commits.size()==1)
	print("METEOR PASS confirmed centre / 20 ticks / no duplicate / cleanup")
	get_tree().quit()
