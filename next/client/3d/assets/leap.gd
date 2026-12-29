extends RefCounted
## A CAST marks the server's chosen landing cell. Never move the player
## horizontally until a matching scene snapshot confirms that landing.
const Comfort = preload("res://ui/comfort.gd")
var body: Node3D
var mark: MeshInstance3D
var source: Vector2i
var landing: Vector2i
var origin: int
var request: int
var start: Vector3
var wind: float
var elapsed: float
var flight: float
var dash:=false
var slip:=false
var skill_id:=0
const SLIP_COLOR:=Color("ff85b5")
const HERO_COLOR:=Color("ffda88")
const PIN_COLOR:=Color("93ebff")
const HALF_WIDTH:=.65

static func tint(id: int) -> Color:
	if id==9005:
		return PIN_COLOR
	return HERO_COLOR if id==9002 else SLIP_COLOR

# The local z axis runs from the current cell to the aimed cell. Only its
# length changes on pointer motion, never the two edges of the hit corridor.
static func guide(id:=503) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	var mesh:=ImmediateMesh.new()
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo=true
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,mat)
	for sign_x in [-1.,1.]:
		for seg in [[HALF_WIDTH,.06,HALF_WIDTH,.97],[.35,.80,0.,1.],[.25,.65,0.,.82]]:
			mesh.surface_set_color(Color.WHITE if Comfort.contrast or seg[0]<HALF_WIDTH else tint(id))
			var a:=Vector3(sign_x*seg[0],0.,seg[1])
			var b:=Vector3(sign_x*seg[2],0.,seg[3])
			var w:=Vector3(.039,0.,0.)
			for p in [a-w,a+w,b-w,b-w,a+w,b+w]:
				mesh.surface_add_vertex(p)
	mesh.surface_end()
	node.mesh=mesh
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.transparency=.12
	return node

func clear(barriers) -> void:
	if is_instance_valid(body):
		barriers.reset(body)
	body=null
	if is_instance_valid(mark):
		mark.queue_free()
	mark=null

func begin(game,cast: PackedByteArray,seconds: float,dodge:=false) -> bool:
	var s=game.shell
	skill_id=s._u32_of(cast,5)
	var crossing: bool=dodge and skill_id in [503,9002]
	var returning: bool=dodge and skill_id==9005
	if crossing or returning:
		var supported: bool=s.field_mouse.hero_return_enabled if returning else s.field_mouse.can_cross(skill_id)
		if not supported or not s.move_origin or s._u8_of(cast,23)!=1 or s._u32_of(cast,4)!=0:
			return false
	elif cast.is_empty() or not (s.field_mouse.wind_enabled if dodge else s.field_mouse.leap_enabled):
		return false
	var from_q:=Vector2i(s._u16_of(cast,12),s._u16_of(cast,13))
	var to_q:=Vector2i(s._u16_of(cast,18),s._u16_of(cast,19))
	if from_q%4!=Vector2i(2,2) or to_q%4!=Vector2i(2,2) or to_q==from_q:
		return false
	source=from_q/4
	landing=to_q/4
	var radius: float=s._u16_of(cast,15)*.001
	if (radius<=0. and not dodge) or not s.map_view.walkable(landing.x,landing.y):
		return false
	if crossing or returning:
		var reach: float=8.0 if returning else s.field_mouse.skill_reach(skill_id/100,skill_id%100)
		if source.distance_squared_to(landing)>reach*reach or source!=s.map_view.here:
			return false
	slip=crossing or returning
	dash=dodge
	request=s._u32_of(cast,2)
	origin=s.move_origin
	body=game.live_avatar()
	game.barriers.reset(body)
	body.set_meta("stance",body.transform)
	start=game.view.player.position
	wind=maxf(.05,seconds)
	elapsed=0.
	flight=-1.
	var dest: Vector3=game.field_ground.world(Vector2(to_q)*.25)
	var direction:=dest-start
	game.view.player.rotation.y=atan2(direction.x,direction.z)
	var area=preload("res://assets/ground_cast.gd")
	mark=area.marker(.46,tint(skill_id) if slip else Color("9effe6")) if dash else area.marker(radius)
	game.effects.add_child(mark)
	mark.visible=not dash
	mark.position=dest+Vector3.UP*.053
	return true

func advance(game,cell: Vector2i,revision: int,goal: Vector3,delta: float) -> bool:
	if not is_instance_valid(body):
		if is_instance_valid(mark):
			clear(game.barriers)
		return false
	elapsed+=delta
	if body!=game.live_avatar() or game.shell.hp<=0:
		clear(game.barriers)
		return false
	if cell==source and revision==origin and flight<0. and elapsed<wind+.45:
		# Plant, then tuck. Keep the camera and movement origin on the ground.
		var t:=minf(1.,elapsed/wind)
		if not Comfort.reduced and not dash:
			if t<.52:
				game.barriers.pose((t/.52)*(t/.52),body,false)
			else:
				game.barriers.pose(.24*smoothstep(.52,1.,t),body,true)
		return true
	if cell!=landing or revision==origin:
		clear(game.barriers)
		return false
	if flight<0.:
		flight=0.
		mark.visible=true
		mark.transparency=.04
		if dash and not Comfort.reduced:
			var trace:=preload("res://assets/release.gd").new()
			game.effects.add_child(trace)
			trace.step_wake(start,goal,tint(skill_id) if slip else Color("99ffe6"),HALF_WIDTH if slip and skill_id!=9005 else .24)
	flight+=delta
	var progress:=minf(1.,flight/.165)
	game.view.player.position=start.lerp(goal,progress) if not Comfort.reduced else goal
	if not Comfort.reduced:
		if dash:
			# Keep the stride low for an evasive step. No arrow or impact.
			game.barriers.pose(progress*progress,body,false)
		else:
			game.barriers.pose(lerpf(.24,1.,progress),body,true)
	if progress>=1.:
		mark.transparency=clampf((flight-.165)/.13,0.,1.)
		if flight>=.295:
			clear(game.barriers)
	return true
