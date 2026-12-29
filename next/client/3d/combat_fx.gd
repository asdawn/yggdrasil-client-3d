extends Node3D
## Short-lived effects use server coordinates. No client-side damage or timers
## feed into the combat rules.
var font: Font
var numbers := 0
var deaths := 0

var focus: Node3D
var edged: Array[MeshInstance3D]=[]
var outline := ShaderMaterial.new()
const Comfort=preload("res://ui/comfort.gd")
const Tactics=preload("res://view/field_tactics.gd")

func highlight(actor: Node3D) -> void:
	if is_instance_valid(focus) and actor==focus:
		return
	for part in edged:
		if is_instance_valid(part) and part.material_overlay==outline:
			part.material_overlay=null
	edged.clear()
	focus=actor
	if not actor:
		return
	if not outline.shader:
		outline.shader=preload("res://assets/target.gdshader")
	for part in actor.get_child(0).find_children("*","MeshInstance3D",true,false):
		if not part.material_overlay:
			part.material_overlay=outline
			edged.append(part)

# Only a confirmed receipt may produce damage or impact audio. The delay
# affects presentation, never the server cooldown or the loot transaction.
func confirm(target: Node3D,amount: int,critical: bool,delay: float,source: Vector3,audio,job: int) -> void:
	target.set_meta("impact_until",Time.get_ticks_msec()+roundi(delay*1000.)+100)
	# Godot resolves captures before the callback runs. Keep only weak
	# references across the delay, including when a return frees the enemy.
	var target_ref: WeakRef=weakref(target)
	var audio_ref: WeakRef=weakref(audio) if audio!=null else null
	var marker := Node3D.new()
	add_child(marker)
	var swing := marker.create_tween()
	swing.tween_interval(delay)
	swing.tween_callback(func():
		var actor:=target_ref.get_ref() as Node3D
		var sound=audio_ref.get_ref() if audio_ref else null
		if actor and not actor.is_queued_for_deletion():
			var size: Vector2=actor.get_meta("body_size",Vector2(1.8,0.))
			number(actor.position,amount,critical,false,size.x+.12)
			var body=actor.get_child(0)
			if body.has_method("act"):
				body.act("hurt")
			if not Comfort.reduced and not actor.has_meta("dying"):
				var offset := source.direction_to(actor.position)*(.24 if critical else .095)
				offset.y=0.
				actor.set_meta("recoil",offset)
			if is_instance_valid(sound) and not sound.is_queued_for_deletion():
				var cam=get_viewport().get_camera_3d()
				var pan := cam.unproject_position(actor.global_position).x if cam else 640.
				if job in [1,5,90]:
					sound.cue("slash",pan)
				elif job==3:
					sound.cue("pick_bow",pan)
				sound.cue("hit",pan)
				if critical or actor.has_meta("dying"):
					sound.cue("hurt_beast",pan)
		marker.queue_free())

# The window starts with the first receipt so sustained damage stays legible
# and cannot keep one old label alive. Never aggregate hits dealt to enemies.
const BURST_MS := 250
var last_hurt: HitText

func clear() -> void:
	last_hurt=null
	highlight(null)
	for child in get_children():
		child.queue_free()

# Project the hit point, then keep text in screen pixels. A world-space
# label grows into the target bar at near zoom and shrinks at far zoom.
class HitText extends Label:
	var anchor: Vector3
	var shift := Vector2.ZERO
	var rise := 0.
	var started := 0
	var total := 0
	var receipts := 1
	var style := 0

	func _process(_delta: float) -> void:
		project()

	func project() -> void:
		var camera := get_viewport().get_camera_3d()
		visible = camera!=null and not camera.is_position_behind(anchor)
		if not visible:
			return
		var point := camera.unproject_position(anchor)
		var screen := get_viewport_rect().size
		visible = point.x>=0. and point.x<=screen.x and point.y<=screen.y
		var left := point.x+shift.x-size.x*.5
		var top := point.y+shift.y-rise-size.y
		position = Vector2(clampf(left,4.,screen.x-size.x-4.),clampf(top,68.,screen.y-size.y-155.)).round()

func number(at: Vector3,amount: int,critical := false,player := false,height := 1.9,ember := false) -> HitText:
	numbers += 1
	var origin := at+Vector3.UP*height
	var incoming := player and amount>0 and not critical
	var now := Time.get_ticks_msec()
	var style := int(Comfort.large)+2*int(Comfort.contrast)+4*int(Comfort.reduced)
	if incoming and is_instance_valid(last_hurt) and not last_hurt.is_queued_for_deletion() \
			and now-last_hurt.started<BURST_MS and style==last_hurt.style \
			and origin.distance_squared_to(last_hurt.anchor)<.25:
		last_hurt.total+=amount
		last_hurt.receipts+=1
		last_hurt.text="−%d · %d次" % [last_hurt.total,last_hurt.receipts]
		_place_number(last_hurt,true)
		return last_hurt
	var node := HitText.new()
	if incoming:
		last_hurt=node
		node.started=now
		node.total=amount
		node.style=style
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.name = "Hit"
	node.text = str(amount) if amount>0 else "未中"
	if player:
		node.text = "−"+node.text
	elif ember:
		node.text = "余焰 "+node.text
	elif critical:
		node.text += " !"
	if font:
		node.add_theme_font_override("font",font)
	var ink := Color("ff8273") if player else (Color("ffd064") if critical else Color("ffefc7"))
	if ember:
		ink=Color("ffab69")
	node.add_theme_color_override("font_color",Color.WHITE if Comfort.contrast else ink)
	node.add_theme_color_override("font_outline_color",Color("130f14"))
	node.add_theme_constant_override("outline_size",8 if Comfort.contrast else 6)
	node.add_theme_font_size_override("font_size",(28 if critical else 23)+(5 if Comfort.large else 0))
	node.anchor = origin
	add_child(node)
	_place_number(node,player)
	var tween := node.create_tween().set_parallel()
	if not Comfort.reduced:
		tween.tween_property(node,"rise",36.,.82).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Fade the fill and its outline together, including high contrast mode.
	tween.tween_property(node,"modulate:a",0.0,.26).set_delay(.56)
	tween.chain().tween_callback(node.queue_free)
	return node

func _place_number(node: HitText,player: bool) -> void:
	node.reset_size()
	var direction := -1. if player else 1.
	# Compare projected rectangles, including hits from different map cells
	# which overlap in the camera. Pick one lane and keep it as we pan.
	for lane in 12:
		var column: int = [0,1,-1][lane%3]
		node.shift = Vector2(direction*(28.+column*(node.size.x+12.)),-floorf(lane/3.)*(node.size.y+4.))
		node.project()
		var occupied := false
		for other in get_children():
			if other is HitText and other!=node and not other.is_queued_for_deletion() and other.visible and node.get_rect().grow(4.).intersects(other.get_rect()):
				occupied = true
				break
		if not occupied:
			break

func defeat(actor: Node3D) -> void:
	deaths += 1
	actor.set_meta("dying",true)
	actor.reparent(self,true)
	if actor.has_node("Tell"):
		actor.get_node("Tell").hide()
	var body := actor.get_child(0) as Node3D
	if not body:
		actor.queue_free()
		return
	var tween := actor.create_tween()
	var delay := clampf((int(actor.get_meta("impact_until",0))-Time.get_ticks_msec()-100)*.001,0.,.55)
	tween.tween_interval(delay)
	tween.tween_callback(func():
		if body.has_method("act"):
			body.act("death"))
	tween.tween_interval(.12)
	tween.tween_property(actor,"rotation:z",1.38 if deaths%2 else -1.38,.33).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(actor,"position:y",actor.position.y-.65,.45)
	tween.parallel().tween_property(actor,"scale",Vector3.ONE*.08,.45)
	tween.tween_callback(actor.queue_free)

# The server sends pillar home coordinates in aim, not the guard's position.
# Use separate styles for the lock, persistent web, second rock and hollow wave.
enum Mark { IMPACT, WEB, SNARE, WAVE, ECHO }
var warning_planes := {}
var world_bosses := {}

func warning_plane(span: int,stage: int,covered:=false) -> PlaneMesh:
	var key := Vector4i(span,stage,int(Comfort.contrast),int(covered))
	if not warning_planes.has(key):
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://assets/hazard.gdshader")
		paint.set_shader_parameter("stage",stage)
		paint.set_shader_parameter("span",float(span))
		paint.set_shader_parameter("strong",Comfort.contrast)
		# Continue the border over low cover. Only large nearby attackers need
		# the full depth range. Never extend the filled area onto the player.
		var edge := ShaderMaterial.new()
		edge.render_priority=-126 # Between weather (-127) and the player (-125).
		edge.shader=preload("res://assets/covered_impact.gdshader")
		edge.set_shader_parameter("strong",Comfort.contrast)
		edge.set_shader_parameter("span",float(span))
		edge.set_shader_parameter("stage",stage)
		edge.set_shader_parameter("through_body",covered)
		paint.next_pass=edge
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE*span
		plane.material = paint
		warning_planes[key] = plane
	return warning_planes[key]

func make_warning(actor: Node3D,move: int,cross: bool) -> Node3D:
	var tell := Node3D.new()
	tell.name = "Tell"
	tell.set_meta("move",move)
	# Detaching after insertion would keep the attacker's yaw, rotating
	# the occupied cells and the hollow centre away from the world grid.
	tell.top_level = true
	actor.add_child(tell)
	if move==7:
		# Each spider has a different initial aim and a separate cast clock.
		var thread := MeshInstance3D.new()
		var silk := PlaneMesh.new()
		silk.size=Vector2(15,15)
		var ink:=ShaderMaterial.new()
		ink.shader=preload("res://assets/silk.gdshader")
		silk.material=ink
		thread.mesh=silk
		thread.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tell.add_child(thread)
		return tell
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = .40
	mesh.outer_radius = .49
	mesh.rings = 24
	mesh.ring_segments = 6
	ring.mesh = mesh
	ring.position.y = .018
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.albedo_color = Color("ff633e")
	ring.material_override = red
	tell.add_child(ring)
	var offsets := [Vector3.ZERO]
	if cross:
		offsets.append_array([Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK])
	for offset in offsets:
		var tile := MeshInstance3D.new()
		tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tile.position = offset
		tell.add_child(tile)
	if move==9:
		var fire := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = .19
		ball.height = .38
		fire.mesh = ball
		fire.material_override = red
		tell.add_child(fire)
	return tell

# Return the actual windup length only when the local player occupies a
# marked world-boss tile. Any player can enter the attack after it locks.
func warning(actor: Node3D,m: Dictionary,field=null,viewer:=Vector3.INF) -> int:
	var tell := actor.get_node_or_null("Tell") as Node3D
	var slam := Tactics.slam(m)
	var stage := Mark.IMPACT
	var span := 1
	if m.move==6:
		span=3
		stage=Mark.WEB if m.wind>0 else Mark.SNARE
	elif m.move==8:
		span=5 if m.wind>0 else 7
		if m.wind<=0:
			stage=Mark.WAVE
	elif m.move==10:
		span=3
	elif m.move==2 and m.wind<=0:
		stage=Mark.ECHO
	var live: bool = m.wind>0 and (slam or m.move in [1,2,5,6,7,8,9,10])
	match stage:
		Mark.ECHO: live=m.after>=20
		Mark.SNARE: live=m.after>0
		Mark.WAVE: live=m.elite and m.after>0
	if not live:
		if tell:
			tell.hide()
		return 0
	var cross: bool = slam or m.move==2
	if tell and tell.get_meta("move")!=m.move:
		actor.remove_child(tell)
		tell.queue_free()
		tell=null
	var wild: bool = field!=null and (slam or m.move==9) and m.elite and world_bosses.get(m.zone,"")==m.name
	if not tell:
		tell=make_warning(actor,m.move,cross)
	if m.move==7:
		# Silk follows one player. The projected aim only shows its initial
		# direction, so don't mark it as a damaging tile or a personal hit.
		tell.global_position=Vector3(m.x+.5,.08,-m.y-.5)
		var ink: ShaderMaterial=tell.get_child(0).mesh.material
		ink.set_shader_parameter("aim",Vector2(m.aim.x-m.x,m.y-m.aim.y))
		ink.set_shader_parameter("progress",1.-clampf(m.wind/32.,0.,1.))
		ink.set_shader_parameter("strong",Comfort.contrast)
		tell.show()
		return 0
	if wild and (not tell.visible or not tell.has_meta("duration")):
		# Damage during the tell must not change its original duration.
		var enraged: bool = m.after>0 if slam else m.hp*2<=m.max and m.wind<=26
		tell.set_meta("duration",26 if enraged else 32)
	tell.show()
	var center := Vector2i(m.x,m.y) if m.move==8 and m.wind>0 else Vector2i(m.aim)
	tell.global_position = Vector3(center.x+.5,.08,-center.y-.5)
	var ring := tell.get_child(0) as MeshInstance3D
	ring.visible = m.wind>0
	var duration := 34 if m.move==9 else (26 if slam and m.after>0 else 32)
	var danger := 0
	if wild:
		duration=tell.get_meta("duration")
	ring.scale=Vector3.ONE*(1.0 if Comfort.reduced else .38+.62*clampf(float(m.wind)/duration,0.,1.))
	# Broad shoulders can hide the entire locked tile. Use the current
	# occupied square, including after chasing or leaving a maze.
	var covered: bool=(slam and str(m.get("name","")).trim_prefix("愤怒的") in ["矿牛","禁军"]
		and center.distance_squared_to(Vector2i(m.x,m.y))<=9)
	var plane := warning_plane(span,stage,covered)
	# All tiles share one local viewer. Update its interpolated position
	# without making a new material as the player crosses the line.
	var foot:=Vector2(viewer.x,viewer.z) if viewer.is_finite() else Vector2(-4096.,-4096.)
	if plane.material.next_pass.get_shader_parameter("foot")!=foot:
		plane.material.next_pass.set_shader_parameter("foot",foot)
	for i in range(1,6 if cross else 2):
		var tile := tell.get_child(i) as MeshInstance3D
		if tile.mesh!=plane:
			tile.mesh=plane
		tile.visible=i==1 or m.move==2 or m.after>0
		if wild and tile.visible:
			var cell := center+Vector2i(roundi(tile.position.x),-roundi(tile.position.z))
			tile.visible=Tactics.clear_tile(field,Vector2i(m.x,m.y),cell)
			if tile.visible and field.here==cell and not field._player_safe():
				danger=duration
	if wild:
		ring.visible=tell.get_child(1).visible
	if m.move==9:
		tell.get_child(2).position.y=.45 if Comfort.reduced else m.wind*.095
		tell.get_child(2).visible=ring.visible
	return danger
