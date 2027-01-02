extends Node

const Plaza = preload("res://plaza.gd")
const Grid = preload("res://grid.gd")
const Art = preload("res://art.gd")
const GroundLoot = preload("res://assets/ground_loot.gd")
const Region = preload("res://region.gd")
const Comfort = preload("res://ui/comfort.gd")
var field_models: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/bestiary.json"))
const FALLBACKS := {
	"goblin":"pup","hobgoblin":"bull","orc_archer":"bull","orc":"bull","kobold":"wolf",
	"golem":"bull","lich":"bull","skeleton":"wolf","spider":"rat","scorpion":"wolf"
}
var coach:=preload("res://coach.gd").new()
var rescue_site := preload("res://rescue_site.gd").new()
var treasure_site := preload("res://treasure_site.gd").new()
var journey := preload("res://journey.gd").new()
var exits := Node3D.new()
var shell
var view := Plaza.new()
var field := Node3D.new()
var field_ground := preload("res://terrain.gd").new()
var actors := {}
var barriers := preload("res://assets/traversal.gd").new()
var leap := preload("res://assets/leap.gd").new()
var step_limit: MeshInstance3D
var step_guide: MeshInstance3D
var step_kind:=0
var star_pin: MeshInstance3D
var map_name := ""
var maze_floor := 0
var gate_labels := {}
var floor_number := 0
var seal_key := ""
var wisps: Array[Node3D] = []
var job := 0
var flat_ui := false
var arrival: CanvasLayer
var active := false
var target := Vector3.ZERO
var digest := ""
var held_at := 0
var held_dir := Vector2i.ZERO
var aim := Vector3.ZERO
var aim_valid := false
var cast_path := {}
const Area = preload("res://assets/ground_cast.gd")
var pending_area := Vector2i.ZERO
var predicted_target := 0
var predicted_seq := 0
var skill_motion_until := 0
var predicted_at := -1000
var impact_at := 0
var last_skill := 0
var field_cursor := preload("res://assets/field_cursor.gd").new()
var pointer := Vector2(-1,-1)
var owner_cid := 0
var effects := preload("res://combat_fx.gd").new()

func _ready() -> void:
	if not FileAccess.file_exists("res://scenes/Main.tscn"):
		push_error("请从仓库根运行 python3 next/tools/play_3d.py")
		set_process(false)
		get_tree().quit(1)
		return
	shell = load("res://scenes/Main.tscn").instantiate()
	# The weapon pointer must never parse the item table on a player's first click.
	shell.Satchel.load_catalog()
	# Android supplies its own touch-aware loading layer. Both share the title map.
	shell.entrance.atlas=preload("res://world_map.gd").new()
	shell.entrance.atlas.presentation=true
	if ProjectSettings.get_setting("application/run/main_scene")=="res://online.tscn":
		arrival=preload("res://world_arrival.gd").new()
		add_child(arrival)
		# Observe pending selections, errors and snapshots before deciding what to draw.
		shell.process_priority=process_priority-1
	add_child(shell)
	shell.map_view.encounters = JSON.parse_string(FileAccess.get_file_as_string("res://maps/encounters.json"))
	view.defer_city = true
	add_child(view)
	add_child(effects)
	for boss in shell.map_view.encounters.bosses:
		effects.world_bosses[boss.zone]=boss.name
	effects.font = view.hud.get_theme_font("font")
	shell.hit_confirmed.connect(on_hit)
	shell.ember_confirmed.connect(on_ember)
	shell.basic_started.connect(begin_basic)
	shell.basic_deferred.connect(defer_basic)
	view.wardrobe.shell = shell
	view.wardrobe.changed.connect(refresh_avatar)
	shell.field_action.connect(on_action)
	shell.field_area.connect(on_area)
	shell.range_rejected.connect(on_range_rejected)
	shell.health_changed.connect(on_health)
	shell.equipment_ready.connect(view.wardrobe.sync_inventory)
	view.set_physics_process(false)
	view.set_process_unhandled_input(false)
	view.grid.stage = 3
	view.sync_view()
	view.add_child(field)
	view.add_child(rescue_site)
	view.add_child(coach)
	view.add_child(treasure_site)
	view.add_child(exits)
	journey.setup(self,view.hud.get_parent())
	view.prompt.position.y = 522
	view.hud.hide()
	field.hide()
	show_world(false)
	digest = FileAccess.get_sha256(view.terrain_path)
	if "--verify-online" in OS.get_cmdline_user_args() and not has_meta("peer_test"):
		var test := preload("res://online_check.gd").new()
		add_child(test)
		test.run.call_deferred(self)

func _exit_tree() -> void:
	field_cursor.apply("")

func show_world(enable: bool) -> void:
	if not enable:
		field_cursor.apply("")
	active = enable
	shell.spatial_feedback=enable
	journey.enable(enable)
	effects.visible = enable
	if not enable:
		view.climate.suspend()
		view.wardrobe.close()
		clear_effects()
	_shell_visible(not active and not (arrival and arrival.visible))
	view.visible = active
	view.hud.get_parent().visible = active

func _shell_visible(enable:bool) -> void:
	shell.visible=enable
	shell.set_process_input(enable)
	shell.set_process_unhandled_input(enable)

func clear_effects() -> void:
	if is_instance_valid(star_pin):
		star_pin.hide()
	skill_motion_until=0
	pending_area=Vector2i.ZERO
	leap.clear(barriers)
	predicted_target=0
	predicted_seq=0
	impact_at=0
	aim_valid = false
	effects.clear()

func live_avatar():
	return view.simple if view.simple.visible else view.detail

func refresh_avatar() -> void:
	aim_valid = false
	var avatar = live_avatar()
	view.wardrobe.apply_snapshot(avatar)
	if avatar.has_signal("released") and not avatar.released.is_connected(release):
		avatar.released.connect(release)
	if avatar.has_method("act"):
		avatar.act("idle")
		if shell.hp<=0:
			avatar.act("death")

func begin_basic(eid: int) -> void:
	# A speculative slash must not interrupt a windup or a pending dodge.
	# If the gate accepts the click, MSG_HIT will play the real attack.
	if Time.get_ticks_msec()<skill_motion_until or leap.body:
		return
	if not active or not actors.has("m"+str(eid)) or shell.hp<=0:
		return
	predicted_target=eid
	predicted_seq=shell.action_seq
	predicted_at=Time.get_ticks_msec()
	var tempo: float=shell.Satchel.profile(shell.main_tpl,job,shell.weapon_reach_enabled).x
	var draw := .19*tempo/20.
	on_action(eid,0,draw)
	var flight := clampf(view.player.position.distance_to(aim)/21.,.09,.32) if job in [2,3,4,6] else .035
	impact_at=predicted_at+roundi(1000.*(draw+flight))

# An explicit busy receipt invalidates just that speculative swing. It can
# arrive before the skill windup or after the next click on another target.
func defer_basic(eid: int,seq: int,_delay_ms: int) -> void:
	if predicted_target!=eid or predicted_seq!=seq:
		return
	predicted_target=0
	predicted_seq=0
	impact_at=0
	if not last_skill and pending_area==Vector2i.ZERO and cast_path.is_empty():
		aim_valid=false

func on_ember(eid: int,damage: int) -> void:
	var foe: Node3D=actors.get("m"+str(eid))
	if active and is_instance_valid(foe):
		var size: Vector2=foe.get_meta("body_size",Vector2(1.8,0.))
		effects.number(foe.position,damage,false,false,size.x+.12,true)

func on_hit(eid: int,amount: int,critical: bool,skill: int,seq: int) -> void:
	if not active:
		return
	# A meteor or an arrow-rain tick can land on the same enemy while
	# the next basic projectile is in flight. Match the actual request.
	var basic := skill==0 and (not seq or seq==predicted_seq)
	var matched := basic and predicted_target!=0 and (not eid or eid==predicted_target)
	if matched:
		predicted_target=0
		predicted_seq=0
	var foe = actors.get("m"+str(eid))
	if amount>0 and foe:
		var delay := 0.
		if matched and last_skill==0:
			delay=clampf((impact_at-Time.get_ticks_msec())*.001,0.,.55)
		effects.confirm(foe,amount,critical,delay,view.player.position,shell.map_view.sound,job)
	elif not amount and not eid:
		if matched and cast_path.is_empty():
			aim_valid=false
		effects.number(view.player.position,0)

var fallen_cid:int=0

func on_health(before: int, after: int) -> void:
	if not active:
		return
	var avatar = live_avatar()
	if avatar and avatar.has_method("act"):
		if after<=0:
			fallen_cid=shell.live_cid
			avatar.act("death")
			pending_area=Vector2i.ZERO
			aim_valid = false
		elif before<=0:
			avatar.act("idle")
			if before==0 and shell.live_cid and fallen_cid==shell.live_cid:
				fallen_cid=0
				preload("res://assets/legend_fx.gd").revive(effects,view.player.position)
		elif after<before:
			avatar.act("hurt")
			effects.number(view.player.position,before-after,false,true)

# Freeze the server ray at cast start. Actor interpolation and a moving
# target during windup must not steer a piercing arrow or a blade wave.
func line_path(body: PackedByteArray, field_map) -> Dictionary:
	if body.is_empty() or shell._u8_of(body,14)!=2:
		return {}
	var reach: float = shell._u16_of(body,15)*.001
	var half_width: float = shell._u16_of(body,16)*.001
	if reach<=0. or half_width<=0.:
		return {}
	var source := Vector2(shell._u16_of(body,12),shell._u16_of(body,13))*.25
	var lock := Vector2(shell._u16_of(body,18),shell._u16_of(body,19))*.25
	var angle: float = shell._u8_of(body,11)*PI/4.
	var axis := Vector2(sin(angle),cos(angle))
	# Older servers only send the eight-way facing. Cell centres are never zero.
	var contact := 0.
	if lock.x>0. and lock.y>0. and lock!=source:
		axis=source.direction_to(lock)
		contact=source.distance_to(lock)
	# The selected cell has already passed the server's line-of-sight check.
	# Clip the continuation at a wall instead of showing a shot through it.
	var distance := contact
	var last := Vector2i(source+axis*distance)
	while distance<reach and not field_map.blocked.is_empty():
		distance=minf(reach,distance+.125)
		var cell := Vector2i((source+axis*distance).floor())
		if cell!=last and not shell.field_mouse.clear_shot(field_map,last,cell):
			reach=maxf(.01,distance-.125)
			break
		last=cell
	return {"origin":field_ground.world(source),"end":field_ground.world(source+axis*reach),"half_width":half_width}

func on_area(packet: PackedByteArray) -> void:
	if not active or shell.hp<=0 or pending_area==Vector2i.ZERO:
		return
	var key:=Vector2i(shell._u32_of(packet,2),shell._u32_of(packet,5))
	if key!=pending_area or shell._u32_of(packet,1)!=shell.live_scene:
		return
	var lock:=Vector2i(shell._u16_of(packet,18),shell._u16_of(packet,19))
	var first: int=shell._q_of(packet,9)-shell._q_of(packet,7)
	var last: int=shell._u16_of(packet,20)
	var radius: float=shell._u16_of(packet,15)*.001
	if lock%4!=Vector2i(2,2) or radius<=0. or last<=0 or first<0 or first>last:
		return
	pending_area=Vector2i.ZERO
	var point:=field_ground.world(Vector2(lock)*.25)
	var area:=Area.new()
	effects.add_child(area)
	area.setup(key.y,point,radius,first,last)
	# Tag 20 describes the effect lifetime. Tag 22 is the independent
	# recovery after commit. Older gates still lock until the last hit.
	var recovery: int=shell._u16_of(packet,22)
	if recovery<=0 or recovery>last:
		recovery=last
	skill_motion_until=Time.get_ticks_msec()+recovery*50
	if key.y!=203:
		# Keep the existing hand / bow animation but aim its single release
		# at the confirmed centre. The meteor has its own timed descent.
		emit_release(key.y,point+Vector3.UP*.72,{})

func on_range_rejected(request: int) -> void:
	if request and request==pending_area.x:
		pending_area=Vector2i.ZERO
	if request and request==leap.request and is_instance_valid(leap.body) and leap.flight<0.:
		leap.clear(barriers)
		if shell.hp>0:
			live_avatar().act("idle")
			if leap.skill_id==9005:
				shell.field_mouse.notice("返身落点失效，请检查星钉时间和附近道路")
				return
			var step_name: String="穿步" if leap.skill_id==9002 else ("错步" if leap.slip else "风之步")
			shell.field_mouse.notice(step_name+"落点已失效，请重选空地" if leap.dash else "跃斩落点已失效，请重新选敌")

func on_action(eid: int, skill: int, windup: float, cast:=PackedByteArray()) -> void:
	if skill==0 and windup==0. and eid==predicted_target and Time.get_ticks_msec()-predicted_at<800:
		return
	last_skill=skill
	if skill:
		predicted_target=0
		predicted_seq=0
	if not active or shell.hp<=0:
		return
	var avatar = live_avatar()
	var foe = actors.get("m"+str(eid))
	if not avatar or not avatar.has_method("act"):
		return
	leap.clear(barriers)
	if skill:
		skill_motion_until=Time.get_ticks_msec()+ceili(windup*1000.)
		pending_area=Vector2i.ZERO
	var dodge:=skill in [304,503,9002,9005] and eid==0
	if (skill==103 or dodge) and leap.begin(self,cast,windup,dodge):
		aim_valid=false
		cast_path={}
		if dodge:
			avatar.act("idle")
		else:
			avatar.act("skill",windup,skill)
		return
	if dodge:
		aim_valid=false
		cast_path={}
		return
	cast_path = line_path(cast,shell.map_view)
	aim_valid = not cast_path.is_empty() or is_instance_valid(foe)
	if aim_valid:
		var line := not cast_path.is_empty()
		aim = (cast_path.end if line else foe.position)+Vector3.UP*.72
		var delta_pos: Vector3 = aim-(cast_path.origin if line else view.player.position)
		view.player.rotation.y = atan2(delta_pos.x,delta_pos.z)
	if skill in Area.COLORS and shell._u8_of(cast,21)==1:
		pending_area=Vector2i(shell._u32_of(cast,2),skill)
		aim_valid=false
	avatar.act("skill" if skill>0 else "attack",windup,skill)

func release(skill: int) -> void:
	if not active or not aim_valid:
		return
	aim_valid = false
	emit_release(skill,aim,cast_path)

func emit_release(skill: int,destination: Vector3,path: Dictionary) -> void:
	var avatar = live_avatar()
	var start: Vector3 = view.player.position+Vector3.UP*1.18
	if avatar.has_method("release_point"):
		start = avatar.release_point()
	var effect := preload("res://assets/release.gd").new()
	effects.add_child(effect)
	effect.setup(start,destination,job,skill,path)
	if job==6 and skill in [602,605,606]:
		for spirit in wisps:
			var spark := preload("res://assets/release.gd").new()
			effects.add_child(spark)
			spark.setup(spirit.global_position,destination,job,skill)

# A contract has at most three spirits. Only the server decides their
# contribution to a cast, so the visual never supplies a second attack.
func sync_spirits() -> void:
	var count := clampi(shell.field_mouse.charge,0,3) if active and job==6 and shell.hp>0 else 0
	while wisps.size()>count:
		wisps.pop_back().queue_free()
	while wisps.size()<count:
		var spirit := view.library.make("wisp")
		if not spirit:
			return
		spirit.scale *= .48
		view.player.add_child(spirit)
		wisps.append(spirit)
	var now := Time.get_ticks_msec()*.001
	for i in wisps.size():
		var phase := now*1.6+TAU*i/count
		wisps[i].position = Vector3(cos(phase)*.91,1.05+.15*sin(phase*2.0),sin(phase)*.91)
		wisps[i].rotation.y = -phase

func transfer(c) -> void:
	journey.pickup.reset_attempts()
	barriers.edges.clear()
	barriers.reset(live_avatar())
	clear_effects()
	for n in actors.values():
		n.free()
	actors.clear()
	journey.close()
	shell.field_mouse.cancel()
	for child in field.get_children():
		child.free()
	map_name = c.map_key
	floor_number = c.tower_floor
	maze_floor = c.maze_floor
	gate_labels = c.portals.duplicate()
	journey.tower_pending = 0
	journey.chart.zone = -1
	seal_key = ""
	view.scenery.visible = map_name=="royalia"
	field.visible = not view.scenery.visible
	if field.visible:
		Region.build(self,c)
	else:
		view.prepare_city()
		view.climate.change("royalia",0,view.mat,view.gardens.mat)
	Region.exits(self,c)
	view.grid.pos = Grid.center(c.here)
	view.grid.level = shell.floor_id
	target = view.grid.terrain.world(view.grid.pos,view.grid.level) if view.scenery.visible else field_ground.world(view.grid.pos)
	view.player.position = target

# Legacy gates could assign the same EID to two CIDs. Use the same key
# as movement, and refresh the rig if a later snapshot corrects the model.
static func peer_actor_id(row: Dictionary,model: String) -> String:
	return "p%d/%s"%[preload("res://map_view.gd").peer_key(row),model]

func place(id: String,key: String,cell: Vector2i,level: int,title: String,delta: float,seen: Dictionary,offset := Vector2.ZERO,tpl:=0) -> void:
	var point := Grid.center(cell)+offset
	if point.distance_to(view.grid.pos)>view.camera_distance*1.35:
		return
	seen[id] = true
	var goal := view.grid.terrain.world(point,level) if map_name=="royalia" else field_ground.world(point)
	var is_drop := key=="loot" or key=="aqua"
	# Enemies use the hover HUD and loot has its own screen-space labels.
	var needs_tag := not is_drop and not id.begins_with("m")
	if not actors.has(id):
		var actor := Node3D.new()
		view.add_child(actor)
		actor.position = goal
		var size: Dictionary=view.library.body_dimensions(key)
		if size:
			actor.set_meta("body_size",Vector2(size.height,size.radius))
		if is_drop:
			var coin := view.library.make("aqua") if key=="aqua" else null
			if coin:
				# Enlarge the 24 mm coin only for ground visibility. The tag and pickup stay at the drop.
				coin.scale *= 16
				coin.rotation_degrees = Vector3(-28,Plaza.VIEW_YAW,0)
				coin.position = Vector3.UP*.20 - coin.basis.y*.012
				actor.add_child(coin)
			else:
				actor.add_child(GroundLoot.make(2000052 if key=="aqua" else tpl,shell.Satchel.template(tpl) if tpl>0 else {}))
		else:
			var visual := view.library.make(key)
			if not visual and FALLBACKS.has(key):
				visual = view.library.make(FALLBACKS[key])
			if visual:
				actor.add_child(visual)
			else:
				Art.figure(actor,Art.BLUE)
		if needs_tag:
			var tag := Label3D.new()
			tag.layers=view.climate.NO_REFLECTION
			tag.name = "Tag"
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.position.y = 2.25
			tag.font = view.hud.get_theme_font("font")
			tag.font_size = 32
			tag.pixel_size = .008
			tag.outline_size = 9
			actor.add_child(tag)
		actors[id] = actor
	var node: Node3D = actors[id]
	if needs_tag:
		node.get_node("Tag").text = title
	var diff := goal-node.position
	if diff.length()>.01:
		if not node.has_meta("recoil") and node.get_meta("recover",0.)<=0:
			node.rotation.y = atan2(diff.x,diff.z) if diff.length()<=delta*6.+.01 else rotate_toward(node.rotation.y,atan2(diff.x,diff.z),delta*20.)
	if node.has_meta("recoil"):
		var recoil: Vector3=node.get_meta("recoil")
		node.position+=recoil
		node.remove_meta("recoil")
		node.set_meta("recover",.07)
	var recover: float=node.get_meta("recover",0.)
	if recover>0:
		node.set_meta("recover",recover-delta)
	else:
		node.position = node.position.move_toward(goal,delta*6)
	if not is_drop:
		barriers.track(node.get_child(0),cell)
	if node.get_child(0).has_method("strike"):
		node.get_child(0).moving = diff.length()>.01

func _process(delta: float) -> void:
	var c = shell.map_view
	if not shell.live_cid:
		flat_ui = false
		map_name = ""
		owner_cid = 0
	var ready:bool=shell.live_cid!=0 and shell.max_hp>0 and shell.road.room==0 and (c.map_key in Region.MAPS or c.maze_floor>0)
	var problem:=""
	if ready and c.map_key=="royalia" and digest!=shell.terrain_digest:
		ready=false
		problem="立体地形版本不符，请更新客户端"
		shell.status_lbl.text=problem
	if arrival:
		# Only explicit F2 comparison and independent escort rooms use the flat view.
		if flat_ui or shell.road.room or (not shell.enter_cid and not shell.live_cid):
			arrival.reset()
			if not active and not shell.visible:
				_shell_visible(true)
		else:
			var waiting:bool=arrival.update_scene(shell,ready,problem)
			if arrival.visible:
				_shell_visible(false)
				held_dir=Vector2i.ZERO
				held_at=0
				aim_valid=false
			if waiting:
				return
	if active!=(ready and not flat_ui):
		show_world(ready and not flat_ui)
		if active and owner_cid==shell.live_cid:
			refresh_avatar()
	if not active:
		return
	if map_name!=c.map_key or floor_number!=c.tower_floor or maze_floor!=c.maze_floor:
		transfer(c)
	if gate_labels!=c.portals:
		gate_labels = c.portals.duplicate()
		Region.exits(self,c)
	if floor_number and seal_key!=c.tower_label():
		seal_key = c.tower_label()
		Region.exits(self,c)
	if job!=shell.live_job or owner_cid!=shell.live_cid:
		owner_cid = shell.live_cid
		view.wardrobe.close()
		job = shell.live_job
		view.preview({4:1,5:0}.get(job,clampi(job-1,0,2)),view.library.player_key(job,shell.live_sex,shell.live_legend) if job!=90 else "")
		if job==90:
			view.swap()
		refresh_avatar()
		if not shell.collecting_people:
			view.wardrobe.sync_inventory()
	sync_spirits()
	journey.tick()
	var city := map_name=="royalia"
	var g := view.grid
	g.level = shell.floor_id
	g.pos = Grid.center(c.here)+Vector2(c.step_offset)
	target = g.terrain.world(g.pos,g.level) if city else field_ground.world(g.pos)
	var jumping := leap.advance(self,c.here,shell.move_origin,target,delta)
	var diff := target-view.player.position
	if not jumping:
		if diff.length()>.01:
			var heading := atan2(diff.x,diff.z)
			# Complete the turn by the last movement frame even on short taps.
			view.player.rotation.y = heading if diff.length()<=delta*7.+.01 else rotate_toward(view.player.rotation.y,heading,delta*28.)
		# Never interpolate stale snapshots across several cells or across a cliff.
		if diff.length()>1.45 or absf(diff.y)>.6:
			view.player.position = target
		else:
			view.player.position = view.player.position.move_toward(target,delta*7.0)
	view.climate.reduce(Comfort.reduced)
	view.follow_player()
	rescue_site.update_site(self)
	coach.update_site(self)
	treasure_site.update_site(self)
	view.mat.set_shader_parameter("hide_deck",city and view.under_bridge())
	var visible_model = live_avatar()
	if shell.hp>0 and not jumping:
		barriers.track(visible_model,c.here)
	if visible_model.has_method("strike"):
		visible_model.moving = not jumping and diff.length()>.01 and shell.hp>0
		visible_model.running = c.gait.run>.5 if c.follow_server else c.step_duration<=c.STEP_TICKS
	var seen := {}
	var present := {}
	if city and shell.mentor_enabled:
		place("trainer","mentor",c.bell.MENTOR_CELL,0,"导师 · "+c.bell.NAMES[c.bell.MENTOR],delta,seen)
	for row in shell.people_rows:
		var key: String = view.library.player_key(row.job,row.get("sex",0),row.get("legend",0))
		var actor_id:=peer_actor_id(row,key)
		place(actor_id,key,Vector2i(row.x,row.y),row.get("layer",0),row.name,delta,seen,row.get("step_offset",Vector2.ZERO))
		var remote = actors.get(actor_id)
		if remote and remote.get_child(0).has_method("act"):
			remote.get_child(0).running = row.step_ticks<=c.STEP_TICKS
			preload("res://assets/legend_style.gd").apply(remote.get_child(0),row.get("legend",0))
			var worn: Array = row.get("outfit",[])
			if worn.size()==6 and remote.get_meta("outfit",[])!=worn:
				var model = remote.get_child(0)
				if model.has_method("set_weapon"):
					model.set_weapon(worn[0])
				if model.has_method("dress"):
					for slot in range(3,8):
						model.dress(slot,view.wardrobe.style_for(worn[slot-2]))
				remote.set_meta("outfit",worn)
			if worn.size()==6:
				# Keep the original hand pose on legacy snapshots. A zero
				# from the gate explicitly hides just the offhand mesh.
				var offhand: int=row.get("offhand",-1)
				if offhand>=0 and row.job!=90 and remote.get_meta("offhand",-1)!=offhand:
					var model=remote.get_child(0)
					if model.has_method("set_offhand"):
						model.set_offhand(offhand)
						remote.set_meta("offhand",offhand)
				var grade: int = row.get("weapon_grade",0)
				var plus: int = row.get("weapon_plus",0)
				var light := [worn[0],grade,plus,Comfort.reduced]
				if remote.get_meta("hand_light",[])!=light:
					view.wardrobe.light_weapon(remote.get_child(0),{"tpl":worn[0],"grade":grade,"plus":plus})
					remote.set_meta("hand_light",light)
				var armour: Array = row.get("armour_plus",[])
				var tint := [worn,armour,Comfort.reduced,row.get("broken",0),row.get("cloak",0)]
				if remote.get_meta("armour_light",[])!=tint:
					view.wardrobe.apply_peer(remote.get_child(0),worn,row)
					view.wardrobe.light_armour(remote.get_child(0),armour)
					remote.set_meta("armour_light",tint)
	journey.hud.threat = {}
	if map_name not in c.chart.CITIES:
		for m in c.mobs:
			present["m"+str(m.eid)] = true
			var key: String = "hydra" if m.name=="九头蛇" else field_models.get(str(m.name).trim_prefix("愤怒的"),"wolf")
			place("m"+str(m.eid),key,Vector2i(m.x,m.y),0,"",delta,seen)
			var foe = actors.get("m"+str(m.eid))
			if foe:
				if c.map_key=="tower" and c.open_delphi and not floor_number:
					preload("res://assets/delphi.gd").dress(foe,str(m.name).trim_prefix("愤怒的"))
				foe.set_meta("zone",m.zone)
				preload("res://assets/relic_arms.gd").wear(foe,m,shell.Satchel)
				barriers.contact(foe.get_child(0),m.get("hits",0))
				var duration: int=effects.warning(foe,m,c,view.player.global_position)
				if duration and shell.hp>0 and m.wind<journey.hud.threat.get("wind",99):
					var strike: String="陨石" if m.move==9 else ("十字重击" if m.after>0 else "重击")
					journey.hud.threat={"name":strike,"wind":m.wind,"duration":duration,"eid":m.eid}
			if foe and foe.get_child(0).has_method("act"):
				if foe.get_meta("last_hp",m.hp)>m.hp and foe.get_meta("impact_until",0)<Time.get_ticks_msec():
					foe.get_child(0).act("hurt")
				elif m.wind>0 and m.wind<=6 and (foe.get_meta("wind",0)==0 or foe.get_meta("wind",0)>6):
					if m.get("move",0)!=4 and m.get("aim",Vector2i.ZERO)!=Vector2i.ZERO:
						var look := Vector2(m.aim.x-m.x,m.y-m.aim.y)
						if look.length_squared()>0.:
							foe.rotation.y=atan2(look.x,look.y)
					foe.get_child(0).act("attack")
				foe.set_meta("last_hp",m.hp)
				foe.set_meta("wind",m.wind)
	var visible_drops: Dictionary=journey.pickup.visible_rows(shell)
	journey.pickup.tick(self,visible_drops)
	for id in visible_drops:
		var drop = visible_drops[id]
		var key := "d"+str(id)
		place(key,"aqua" if drop.coin else "loot",drop.at,0,"",delta,seen,Vector2.ZERO,drop.tpl)
	if not visible_drops.is_empty():
		GroundLoot.arrange(actors,visible_drops)
	journey.loot.refresh(actors,view.camera,visible_drops,journey,view.player.position,rescue_site)
	for id in actors.keys():
		if not seen.has(id):
			var old: Node3D = actors[id]
			var zone: String = old.get_meta("zone","")
			if id.begins_with("m") and not present.has(id) and c._on_map(zone) and floori(old.position.x/192.0)==floori(c.here.x/192.0) and old.position.distance_to(view.player.position)<15:
				effects.defeat(old)
			else:
				old.free()
			actors.erase(id)
	# Re-evaluate after movement and camera updates, even with a stationary mouse.
	journey.hud.hovered = enemy_at(pointer)
	effects.highlight(actors.get("m"+str(journey.hud.hovered.get("eid",0))))
	field_cursor.update(self)
	update_step_limit(c)
	refresh_prompt(Time.get_ticks_msec())
	if journey.modal() or view.wardrobe.panel.visible:
		return
	var dir := view.walk_direction()
	if dir!=held_dir:
		held_dir = dir
		held_at = 0
	if dir!=Vector2i.ZERO and Time.get_ticks_msec()>=held_at:
		held_at = Time.get_ticks_msec()+190
		var dest: Vector2i = c.here + dir
		if not city:
			if dir.x and dir.y and (not c.walkable(dest.x,c.here.y) or not c.walkable(c.here.x,dest.y)):
				barriers.animate(live_avatar(),false)
				return
			go(dest,0,not Input.is_key_pressed(KEY_SHIFT))
		else:
			for layer in [g.level,1-g.level]:
				if g.can_step(c.here,dest,g.level,layer):
					go(dest,layer,not Input.is_key_pressed(KEY_SHIFT))
					break

# Distance guide only. Final checks for walls, red cells and other
# occupants happen on the gate when the cast starts and when it lands.
func update_step_limit(c) -> void:
	var f=shell.field_mouse
	# A pin remembers where the last step started, even while that
	# skill is on cooldown. The gate alone chooses the return landing.
	if f.pin_left(shell):
		if not is_instance_valid(star_pin):
			star_pin=Area.marker(.58,leap.PIN_COLOR)
			view.add_child(star_pin)
		star_pin.position=field_ground.world(Grid.center(f.pin_cell))+Vector3.UP*.058
		star_pin.transparency=.05 if f.bound==5 else .30
		star_pin.show()
	elif is_instance_valid(star_pin):
		star_pin.hide()
	var id: int=f.ground_skill(shell)
	var show_limit: bool=(
		id!=0 and id!=9005 and shell.hp>0 and not shell.floor_id and not leap.body and not c._player_safe()
		and not f.cooldown_left() and shell.mp>=f.skill_cost[f.bound-1]
		and not journey.hud.blocked and journey.hud.hovered.is_empty()
		and journey.hud.get_rect().has_point(pointer) and not journey.hud.captures(pointer)
		and journey.loot.hit(pointer)<0
		and not (journey.chart.visible and journey.chart.get_rect().has_point(pointer)))
	if is_instance_valid(step_guide):
		step_guide.hide()
	if show_limit:
		var reach: float=f.skill_reach(shell.live_job,f.bound)
		if not is_instance_valid(step_limit) or step_kind!=id:
			if is_instance_valid(step_limit):
				step_limit.queue_free()
			if is_instance_valid(step_guide):
				step_guide.queue_free()
				step_guide=null
			step_kind=id
			step_limit=Area.marker(reach,leap.tint(id) if f.can_cross(id) else Color("7fffd8"))
			step_limit.transparency=.45
			view.add_child(step_limit)
		step_limit.position=field_ground.world(Grid.center(c.here))+Vector3.UP*.045
		if f.can_cross(id) and actor_at(pointer).is_empty():
			var camera:=view.camera
			var cell: Vector2i=field_ground.pick(camera.project_ray_origin(pointer),camera.project_ray_normal(pointer))
			if f.step_clear(c,cell,reach):
				if not is_instance_valid(step_guide):
					step_guide=leap.guide(id)
					view.add_child(step_guide)
				var axis: Vector3=field_ground.world(Grid.center(cell))-field_ground.world(Grid.center(c.here))
				step_guide.transform=Transform3D(Basis(Vector3.UP.cross(axis).normalized(),Vector3.UP,axis),step_limit.position)
				step_guide.show()
				if f.expires>Time.get_ticks_msec() and f.tip==f.step_error(shell.live_job):
					f.notice(f.skill_name(shell.live_job)+"   ·   右键沿线穿行")
	if is_instance_valid(step_limit):
		step_limit.visible=show_limit

func go(cell: Vector2i,level := 0,walk := false) -> void:
	journey.tower_pending = 0
	coach.service_pending=0
	if shell.map_view.tower_floor and not shell.map_view.tower_ready and cell.y>8:
		journey.tower_go()
		return
	journey.pending = -1
	shell.map_view.target_eid = 0
	if level==0 and not shell.map_view.walkable(cell.x,cell.y):
		if shell.map_view.here.distance_squared_to(cell)<=2:
			barriers.animate(live_avatar(),false)
		view.message("地形或设施阻挡")
		return
	if map_name=="royalia" and not view.grid.walkable(cell,level):
		view.message("地形或设施阻挡")
		return
	shell._server_move(cell,walk,false,false,false,level)

func refresh_prompt(now: int) -> void:
	var message: String = shell.field_mouse.active_notice(now)
	if now<view.notice_until:
		message=view.notice
	elif journey.pending>=0:
		message="前往  "+shell.map_view.bell.JOBS[journey.pending]
	view.prompt.visible=not message.is_empty() and not journey.modal() and not view.wardrobe.panel.visible
	if view.prompt.visible:
		var picker=journey.hud.picker
		var left: float=picker.get_rect().end.x+16 if picker.visible else (155 if shell.field_mouse.ward_end>now else 22)
		var max_width:=minf(960.,1258.-left)
		if view.prompt.text!=message or view.prompt.position.x!=left:
			view.prompt.position.x=left
			view.prompt.autowrap_mode=TextServer.AUTOWRAP_OFF
			view.prompt.text=message
			view.prompt.reset_size()
			# Leave space for the bottle picker and the shield timer.
			if view.prompt.size.x>max_width:
				view.prompt.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
				view.prompt.update_minimum_size()
				view.prompt.size=Vector2(max_width,0)
		# Fallback fonts can make even a single line taller than the desktop font.
		view.prompt.position.y=minf(522.,572.-view.prompt.size.y)

func exit_gate() -> void:
	if maze_floor:
		shell._server_interact(14)
		return
	if floor_number:
		shell._server_interact(11)
		return
	go(Vector2i(48,57) if map_name in shell.map_view.chart.CITIES else Vector2i(3,32))

func _input(event: InputEvent) -> void:
	if arrival and arrival.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
			shell._drop_link("已取消进入场景。")
		if event is InputEventFromWindow:
			get_viewport().set_input_as_handled()
		return
	if active and shell.live_cid and shell.road.room==0 and journey and journey.hud.f:
		if event is InputEventKey:
			var focus:=get_viewport().gui_get_focus_owner()
			if event.keycode==KEY_TAB and event.pressed and not (focus is LineEdit or focus is TextEdit) and not (event.alt_pressed or event.ctrl_pressed or event.meta_pressed or event.shift_pressed):
				if not event.echo:
					journey.toggle_map()
				get_viewport().set_input_as_handled()
				return
			if not (focus is LineEdit or focus is TextEdit) and journey.hud.shortcut(event):
				get_viewport().set_input_as_handled()
				return
		elif event is InputEventMouseButton and event.pressed:
			var bar=journey.hud
			if (bar.choices.visible or bar.belt.pick.visible) and not bar.captures(event.position):
				bar.collapse()
				get_viewport().set_input_as_handled()
				return
	if event is InputEventMouse:
		pointer = event.position

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_MOUSE_EXIT or what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		pointer = Vector2(-1,-1)

# Share the projected model hit test with attacks, without changing combat focus.
func actor_at(point: Vector2) -> String:
	var nearest := INF
	var best := ""
	var outer_drop := ""
	var edge_limit := 6.0*6.0
	var camera: Camera3D=view.camera
	var eye := camera.project_ray_origin(point)
	var end := eye+camera.project_ray_normal(point)*camera.far
	for id in actors:
		var drop: bool = id.begins_with("d")
		if not drop and not id.begins_with("m"):
			continue
		var node: Node3D = actors[id]
		if not node.is_visible_in_tree():
			continue
		var size:=Vector2(.5 if drop else 1.65,.4)
		var foot:=node.position
		if node.has_meta("body_size"):
			size=node.get_meta("body_size")
			# Inset the ends of tall capsules so clicks below a boss still move.
			foot.y+=size.y*.63
			size.x-=size.y*1.26
		if not view.hit_object(point,foot,size.x,size.y):
			# At diagonal pile slots a model's projected centre can sit
			# just outside the shared cell capsule. Rescue direct clicks
			# only when no ordinary target (including a mob) wins.
			if drop and best.is_empty():
				var eid:=int(id.substr(1))
				if journey.loot.anchors.has(eid):
					var gap:=point.distance_squared_to(journey.loot.anchors[eid])
					if gap<edge_limit:
						edge_limit=gap
						outer_drop=id
			continue
		# Keep the generous upright hit area for a lone target. In a crowd
		# sort actual torsos before feet, then the original mouse padding.
		var tip:=foot+Vector3.UP*size.x
		var radius:=size.y
		var model:=node.get_child(0) if not drop and node.get_child_count()>0 else null
		var span: Dictionary=model.target_span() if model and model.has_method("target_span") else {}
		var depth:=body_depth(eye,end,span.rear,span.head,span.radius) if span else body_depth(eye,end,foot,tip,radius)
		if depth==INF and span:
			var legs:=foot+Vector3.UP*clampf(span.rear.y-foot.y,.15,.75)
			depth=camera.far+body_depth(eye,end,foot,legs,.24)
		if depth==INF:
			depth=camera.far*2.+body_depth(eye,end,foot,tip,radius,true)
		if depth<nearest:
			nearest=depth
			best=id
	# Keep the cell test and monster occlusion. Within one pile choose
	# the visible miniature nearest the cursor instead of the first ID.
	if best.begins_with("d"):
		best="d"+str(journey.loot.closest_in_pile(int(best.substr(1)),point))
	return outer_drop if best.is_empty() else best

# Approximate the front surface along the camera ray by the half-chord.
func body_depth(eye: Vector3,end: Vector3,a: Vector3,b: Vector3,radius: float,padded:=false) -> float:
	var pair:=Geometry3D.get_closest_points_between_segments(eye,end,a,b)
	var chord:=radius*radius-pair[0].distance_squared_to(pair[1])
	if chord<0. and not padded:
		return INF
	return eye.distance_to(pair[0])-sqrt(maxf(chord,0.))

func enemy_at(point: Vector2) -> Dictionary:
	if shell.hp<=0 or shell.map_view.mobs.is_empty() or journey.modal() or view.wardrobe.panel.visible:
		return {}
	if not journey.hud.get_rect().has_point(point) or journey.hud.captures(point):
		return {}
	if (journey.chart.visible and journey.chart.get_rect().has_point(point)) or journey.loot.hit(point)>=0:
		return {}
	var hit := actor_at(point)
	if hit.begins_with("m"):
		var eid := int(hit.substr(1))
		for mob in shell.map_view.mobs:
			if mob.eid==eid and mob.hp>0:
				return mob
	return {}

func _unhandled_input(event: InputEvent) -> void:
	if active and event is InputEventKey and event.pressed and event.echo and event.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		return
	if active and journey.modal() and event is InputEventKey and event.pressed and event.keycode!=KEY_F2:
		if event.keycode==KEY_M and not event.echo:
			journey.toggle_map()
			get_viewport().set_input_as_handled()
			return
		if event.keycode!=KEY_ESCAPE:
			return
		journey.close()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and shell.live_cid:
		if event.keycode==KEY_ESCAPE and view.wardrobe.panel.visible:
			view.wardrobe.close()
			get_viewport().set_input_as_handled()
			return
		if event.keycode==KEY_F2:
			flat_ui = not flat_ui
			get_viewport().set_input_as_handled()
		elif active:
			match event.keycode:
				KEY_F8:
					journey.menu("强化预警")
					view.message("强化预警  "+("开" if Comfort.contrast else "关"))
					get_viewport().set_input_as_handled()
				KEY_F9:
					Comfort.toggle(KEY_F9)
					view.message("减少动态  "+("开" if Comfort.reduced else "关"))
					get_viewport().set_input_as_handled()
				KEY_ESCAPE:
					journey.open_system()
					get_viewport().set_input_as_handled()
				KEY_PAGEUP: exit_gate()
				KEY_M: journey.toggle_map()
				KEY_E: journey.interact()
				KEY_SPACE: shell._server_attack()
	if not active or not event is InputEventMouseButton or not event.pressed:
		return
	if view.wardrobe.captures(event.position) or view.wardrobe.options.get_popup().visible or journey.hud.captures(event.position):
		return
	if not journey.modal() and not view.wardrobe.panel.visible and view.zoom(event):
		return
	if event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		return
	if journey.modal():
		journey.close()
		return
	# A visible loot label obscures the actor below it, even during the
	# last frame between removal by the server and the next label layout.
	var left: bool = event.button_index==MOUSE_BUTTON_LEFT
	var pick_id: int = journey.loot.hit(event.position)
	if pick_id>=0 and (not left or not shell.field_mouse.drops.has(pick_id)):
		return
	journey.pending = -1
	journey.tower_pending = 0
	coach.route_scene=0
	coach.service_pending=0
	shell.rescue.approaching=0
	if pick_id>=0:
		shell.field_mouse.start(shell,"pick",pick_id,shell.field_mouse.drops[pick_id].at)
		return
	var camera := view.camera
	if left and rescue_site.visible and shell.rescue.stage==shell.rescue.WAITING and shell.rescue.is_here(shell.map_view):
		if rescue_site.sign_box(camera).has_point(event.position):
			shell.rescue.visit(journey)
			return
		if rescue_site.pick(self,event.position):
			return
	var hit := actor_at(event.position)
	if hit.begins_with("m"):
		shell.field_mouse.start(shell,"attack" if left else "skill",int(hit.substr(1)),Vector2i.ZERO)
		return
	if not left and hit.is_empty() and shell.field_mouse.ground_skill(shell):
		if journey.chart.visible and journey.chart.get_rect().has_point(event.position):
			return
		var aim_cell: Vector2i=field_ground.pick(camera.project_ray_origin(event.position),camera.project_ray_normal(event.position))
		shell.field_mouse.step_to_ground(shell,aim_cell)
		return
	if left and hit.begins_with("d"):
		var eid := int(hit.substr(1))
		if shell.field_mouse.drops.has(eid):
			shell.field_mouse.start(shell,"pick",eid,shell.field_mouse.drops[eid].at)
			return
	if left:
		if coach.pick(self,event.position) or rescue_site.pick(self,event.position) or treasure_site.pick(self,event.position):
			return
		if journey.pick(event.position):
			return
		var city := map_name=="royalia"
		var ground = view.grid.terrain if city else field_ground
		var cell: Vector2i = ground.pick(camera.project_ray_origin(event.position),camera.project_ray_normal(event.position),city and (event.ctrl_pressed or view.under_bridge()))
		go(cell,ground.picked_layer,not event.shift_pressed and (event.ctrl_pressed or Vector2(cell).distance_to(view.grid.pos)<=2.0))
