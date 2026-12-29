extends Node3D
## Attached to the server's ground lock, independent of the moving target.
## A ring always shows the full radius. The inner front measures the delay.
const Comfort=preload("res://ui/comfort.gd")
const COLORS:={203:Color("ffcc63"),205:Color("ffb571"),302:Color("91f7dd"),
	306:Color("8adff4"),403:Color("f7efbc"),504:Color("e7acff"),605:Color("b7b2ff")}
var skill: int
var radius: float
var delay: float
var duration: float
var age:=0.
var edge: MeshInstance3D
var front: MeshInstance3D
var stone: Node3D

# A thin broken circumference keeps enemy telegraphs and loot visible.
static func marker(radius: float,tint:=Color("ffe29c")) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	var mesh:=ImmediateMesh.new()
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color=Color.WHITE if Comfort.contrast else tint
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,mat)
	for i in 64:
		if i%8==7:
			continue
		var a:=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/64.)
		var b:=Vector3.RIGHT.rotated(Vector3.UP,(i+1)*TAU/64.)
		var w:=.095 if i%8==3 else .032
		for v in [a*radius,a*(radius-w),b*radius,b*radius,a*(radius-w),b*(radius-w)]:
			mesh.surface_add_vertex(v)
	mesh.surface_end()
	node.mesh=mesh
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.transparency=.39
	return node

func setup(id: int,at: Vector3,span: float,first: int,last: int) -> void:
	skill=id
	radius=span
	delay=first*.05
	duration=last*.05
	position=at+Vector3.UP*.05
	edge=marker(radius,COLORS[id])
	add_child(edge)
	if not Comfort.reduced:
		front=marker(radius,Color("fff2cb"))
		front.position.y=.009
		add_child(front)
		if id==203 and delay>0.:
			stone=meteor()
			add_child(stone)
	_process(0.)

func meteor() -> Node3D:
	var rock:=Node3D.new()
	var flame:=MeshInstance3D.new()
	rock.add_child(flame)
	var mesh:=ImmediateMesh.new()
	flame.mesh=mesh
	flame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	# Bright nose, a broken copper collar, then tapered tongues of flame.
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,mat)
	for i in 16:
		var a:=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/16.)
		var b:=Vector3.RIGHT.rotated(Vector3.UP,(i+1)*TAU/16.)
		var p:=a*.265
		var q:=b*.265
		var peak:=(a+b)*(.08+.04*cos(i*2.))+Vector3.UP*(.83+.29*sin(i*4.)+.4*(i%3))
		mesh.surface_set_color(Color("fffbd4"))
		mesh.surface_add_vertex(Vector3.DOWN*.31)
		mesh.surface_set_color(Color("ffb738") if i%3 else Color("fff9a8"))
		mesh.surface_add_vertex(p)
		mesh.surface_add_vertex(q)
		mesh.surface_set_color(Color("ff7822"))
		mesh.surface_add_vertex(q)
		mesh.surface_add_vertex(p)
		mesh.surface_set_color(Color("ed530400"))
		mesh.surface_add_vertex(peak)
	mesh.surface_end()
	return rock

func _process(delta: float) -> void:
	age+=delta
	if age>=duration+.19:
		queue_free()
		return
	var fade:=clampf((age-duration)/.19,0.,1.)
	edge.transparency=lerpf(.13,1.,fade)
	if not front:
		return
	if Comfort.reduced:
		front.hide()
		if stone:
			stone.hide()
		return
	var progress:=clampf(age/duration,0.,1.)
	if stone:
		var t:=clampf(age/delay,0.,1.)
		stone.visible=t<1.
		# Constant horizontal velocity and accelerated descent, ending at the
		# fixed cell even if the monster has left the circle or disappeared.
		stone.position=Vector3(1.6*(1.-t),6.2-.9*t-5.3*t*t+.19,.65*(1.-t))
		var trail:=Vector3(1.6,.9+10.6*t,.65).normalized()
		stone.quaternion=Quaternion(Vector3.UP,trail)*Quaternion(Vector3.UP,4.*t)
		front.scale=Vector3.ONE*maxf(.06,1.-progress if age<delay else fade)
		front.transparency=.44 if age<delay else fade
	else:
		var steps:=2 if skill in [302,306] else 1
		var phase:=fmod(progress*steps,1.)
		front.scale=Vector3.ONE*(.12+.86*phase)
		front.transparency=1. if progress>=1. else .38+.58*phase
