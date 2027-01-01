extends Node3D
## Short-lived presentation only. Damage and item drops remain authoritative.
const Bow = preload("res://assets/ranger_bow.gd")
var from := Vector3.ZERO
var to := Vector3.ZERO
var travel := .2
var elapsed := 0.0
var arc_height := 0.
var launch_axis := Vector3.ZERO
var bolt := Node3D.new()
var impact: MeshInstance3D
var wake: StandardMaterial3D
var tone: Color
var plume: MeshInstance3D
static var sphere: SphereMesh

func setup(start: Vector3, target: Vector3, job: int, skill: int, path: Dictionary = {}) -> void:
	from = start
	to = target
	tone = {1:Color("ffd282"),2:Color("ff782a"),3:Color("76f5e3"),4:Color("fff0ad"),5:Color("df6394"),6:Color("b380ff"),90:Color("c4cbff")}.get(job,Color.WHITE)
	tone = {207:Color("83edff"),9007:Color("c1b3ff"),102:Color("ff9743"),103:Color("ffe6ab"),202:Color("b7a6ff"),203:Color("ff4c24"),204:Color("88ceff"),302:Color("76c5ff"),303:Color("caff80"),9004:Color("8ac3ff")}.get(skill,tone)
	add_child(bolt)
	bolt.position = start
	var ranged := job in [2,3,4,6]
	if job==3 or (ranged and skill not in [203,204]):
		arc_height=minf(.48,from.distance_to(to)*(.068 if job==3 else .04))
	travel = clampf(from.distance_to(to)/21.0,.09,.32) if ranged else .035
	if ranged:
		var shaft := MeshInstance3D.new()
		if job==3:
			shaft.mesh=Bow.shaft()
			shaft.rotation.x=-PI/2
			shaft.scale.y=Bow.LENGTH
		else:
			spell_glow(shaft,false)
			shaft.scale = Vector3.ONE*.155
			if skill in [203,204]:
				from = to+Vector3(.7,5.8,.3)
				travel = .92 if skill==203 else .37
				bolt.position = from
		bolt.add_child(shaft)
		if skill==207:
			shaft.scale=Vector3.ONE*.088
			travel=clampf(from.distance_to(to)/12.,.21,.44)
			preload("res://assets/legend_fx.gd").eagle(bolt,travel)
		if from.distance_squared_to(to)>.001:
			var facing:=from.direction_to(to)
			if job==3 and skill!=302:
				# At handoff the shaft is still level on the arrow rest.
				launch_axis=Vector3(facing.x,0.,facing.z).normalized()
				if not launch_axis.is_zero_approx():
					facing=launch_axis
			bolt.quaternion = Quaternion(Vector3.FORWARD,facing)
		if skill==302:
			# A falling volley around the target, without predicting any hits.
			from = to+Vector3(.6,5,.3)
			travel = .28
			bolt.position = from
			bolt.quaternion = Quaternion(Vector3.FORWARD,from.direction_to(to))
			for i in 6:
				var angle := TAU*i/6.0
				var offset := Vector3(cos(angle)*.6,sin(angle)*.6,(i%3)*.48)
				var copy := shaft.duplicate() as MeshInstance3D
				copy.position += offset
				bolt.add_child(copy)
		elif skill>0 and not preload("res://ui/comfort.gd").reduced:
			plume = MeshInstance3D.new()
			spell_glow(plume,true)
			plume.hide()
			bolt.add_child(plume)
	else:
		if skill==9007:
			preload("res://assets/legend_fx.gd").flash(self,start,target)
		slash(skill)
	if skill>0 and (job!=3 or skill==302):
		bolt.scale *= 1.45
	# The line endpoint is a range limit, not a confirmed hit. Hit effects
	# still come exclusively from the server's individual damage events.
	if not path.is_empty():
		line_wake(path.origin,path.end,path.half_width)
		return
	impact = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = .33
	ring.outer_radius = .39
	ring.rings = 24
	ring.ring_segments = 6
	impact.mesh = ring
	impact.material_override = material()
	add_child(impact)
	impact.position = to
	impact.rotation.x = .5 if ranged else -.45
	impact.visible = false

# One shared shell for the hot core and the tapering streak.
func spell_glow(node: MeshInstance3D, trail: bool) -> void:
	if sphere==null:
		sphere = SphereMesh.new()
		sphere.radius = 1.
		sphere.height = 2.
		sphere.radial_segments = 20
		sphere.rings = 12
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://assets/spell_glow.gdshader")
	mat.set_shader_parameter("tint",tone)
	mat.set_shader_parameter("streak",trail)
	mat.render_priority=-1 if trail else 0
	node.mesh=sphere
	node.material_override=mat
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# One mesh for the centre stroke and both shoulders of the skill. Taper
# only the light, keeping the outer threads at the actual half width.
func step_wake(origin: Vector3,finish: Vector3,tint: Color,half_width: float) -> void:
	# Ground steps leave a trace, never a missile or a hit ring.
	add_child(bolt)
	bolt.hide()
	tone=tint
	travel=.09
	line_wake(origin,finish,half_width)

func line_wake(origin: Vector3, finish: Vector3, half_width: float) -> void:
	var trail := MeshInstance3D.new()
	var ribbon := ImmediateMesh.new()
	trail.mesh = ribbon
	add_child(trail)
	wake = material()
	wake.cull_mode = BaseMaterial3D.CULL_DISABLED
	wake.vertex_color_use_as_albedo = true
	var side := (finish-origin).cross(Vector3.UP).normalized()
	var reduced := preload("res://ui/comfort.gd").reduced
	for lane in [0,-1,1]:
		if reduced and lane!=0:
			continue
		ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,wake)
		for i in 13:
			var u := float(i)/12.
			var glow := sin(PI*u)
			var width := (.075 if lane==0 else .026)*glow
			var point: Vector3 = origin.lerp(finish,u)+Vector3.UP*.065+side*(half_width-width)*lane
			ribbon.surface_set_color(Color(Color.WHITE,glow*(.84 if lane==0 else .55)))
			ribbon.surface_add_vertex(point-side*width)
			ribbon.surface_add_vertex(point+side*width)
		ribbon.surface_end()

func slash(skill: int) -> void:
	var arc := MeshInstance3D.new()
	var ribbon := ImmediateMesh.new()
	arc.mesh = ribbon
	var mat := material()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,mat)
	var width := 2.3 if skill in [102,9004] else 1.2
	for i in 25:
		var u := float(i)/24
		var a := lerpf(-width,width,u)
		var vec := Vector3(sin(a),0,-cos(a))
		ribbon.surface_add_vertex(vec*.86)
		ribbon.surface_add_vertex(vec*(.86+sin(PI*u)*.19))
	ribbon.surface_end()
	add_child(arc)
	arc.position = from.lerp(to,.35)
	var facing := to-from
	arc.rotation = Vector3(.1,atan2(-facing.x,-facing.z),.28 if skill>0 else -.38)
	if not preload("res://ui/comfort.gd").reduced:
		var echo := arc.duplicate() as MeshInstance3D
		add_child(echo)
		echo.rotation.y-=.24
		echo.position.y+=.06
		echo.transparency=.56
		var trail := echo.create_tween().set_parallel()
		trail.tween_property(echo,"rotation:y",arc.rotation.y+.68,.23)
		trail.tween_property(echo,"transparency",1.,.23)
	var tween := arc.create_tween().set_parallel()
	tween.tween_property(arc,"rotation:y",arc.rotation.y+.8,.21)
	tween.tween_property(arc,"transparency",1.0,.20)
	tween.tween_property(arc,"scale",Vector3.ONE*(1.7 if skill>0 else 1.18),.21)

func material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tone
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat

func _process(delta: float) -> void:
	elapsed += delta
	var progress := minf(1.,elapsed/travel)
	bolt.position = from.lerp(to,progress)+Vector3.UP*(4.*arc_height*progress*(1.-progress))
	if arc_height>0.:
		var tangent := to-from+Vector3.UP*(4.*arc_height*(1.-2.*progress))
		if tangent.length_squared()>.0001:
			var facing:=tangent.normalized()
			if elapsed<.02 and not launch_axis.is_zero_approx():
				facing=launch_axis.slerp(facing,smoothstep(0.,.02,elapsed))
			bolt.quaternion=Quaternion(Vector3.FORWARD,facing)
	# Grow backwards along the actual path. Never put a tail behind the
	# launch point, even on short casts or when the flight is curved.
	if plume and progress<1.:
		var start := maxf(0.,progress-1.15/maxf(.01,from.distance_to(to)))
		var point := from.lerp(to,start)+Vector3.UP*(4.*arc_height*start*(1.-start))
		var offset := bolt.transform.affine_inverse()*point
		plume.visible = offset.length_squared()>.0001
		if plume.visible:
			# An explicit Z axis keeps the tip exact for near-parallel shots.
			var up := Vector3.RIGHT if absf(offset.normalized().y)>.98 else Vector3.UP
			var axes := Basis.looking_at(-offset,up)
			plume.transform = Transform3D(Basis(axes.x*.082,axes.y*.082,offset*.5),offset*.5)
	if elapsed>=travel:
		bolt.hide()
		var u := minf(1,(elapsed-travel)/.22)
		if wake:
			wake.albedo_color = Color(tone,1.-u)
		else:
			impact.show()
			impact.scale = Vector3.ONE*(.35+u*1.6)
			impact.transparency = u
		if u>=1:
			queue_free()
