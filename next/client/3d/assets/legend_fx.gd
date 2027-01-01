extends RefCounted
## Cosmetic only. The caster and collision centre come from combat snapshots.
const Relief=preload("res://assets/relief.gd")
const Comfort=preload("res://ui/comfort.gd")
static var wings:Dictionary={}

static func crystal_wing(side:int) -> ArrayMesh:
	if wings.has(side):
		return wings[side]
	var m=Relief.new()
	m.st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ice:Color=m.tint("8debff")
	var rim:Color=m.tint("f3ffff")
	for i in 8:
		var u:=i/7.
		var p:=Vector3(side*(.015+.38*u),.04*sin(PI*u),-.114+.12*u)
		var mid:=p+Vector3(side*(.06+.15*u),.05,.11)
		var tip:=Vector3(side*(.16+.57*u),.12*u,.36-.28*u)
		var other:=mid+Vector3(.059*side,-.021,.024)
		m.tri(p,mid,other,rim)
		m.tri(mid,tip,other,ice if i%2 else Color("7aa4fa"))
		m.limb(p,tip,.012,.001,rim,4)
	m.limb(Vector3.ZERO,Vector3(0,0,-.21),.064,.029,rim)
	m.limb(Vector3(0,0,-.206),Vector3(0,-.042,-.28),.032,.001,Color("ffc670"))
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.st.set_material(mat)
	wings[side]=m.st.commit()
	return wings[side]

static func eagle(bolt:Node3D,flight:float) -> void:
	for side:int in [-1,1]:
		var wing:=MeshInstance3D.new()
		wing.mesh=crystal_wing(side)
		bolt.add_child(wing)
		wing.rotation.z=side*.54
		var move:=wing.create_tween().set_trans(Tween.TRANS_SINE)
		move.tween_property(wing,"rotation:z",-.29*side,flight*.51)
		move.tween_property(wing,"rotation:z",.33*side,flight*.49)

static func glow(tone:Color) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.albedo_color=tone
	return m

static func revive(parent:Node3D,point:Vector3) -> void:
	var aura:=Node3D.new()
	parent.add_child(aura)
	aura.position=point
	for i in (2 if Comfort.reduced else 5):
		var mesh:=TorusMesh.new()
		mesh.inner_radius=.57 if i%2 else .55
		mesh.outer_radius=.59
		mesh.rings=48
		mesh.ring_segments=6
		var band:=MeshInstance3D.new()
		band.mesh=mesh
		band.material_override=glow(Color("6af5dd") if i%2 else Color("e7fff8"))
		aura.add_child(band)
		band.scale=Vector3.ONE*.15
		var rise:=band.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
		rise.tween_property(band,"position:y",1.93,.84).set_delay(.092*i)
		rise.tween_property(band,"scale",Vector3.ONE*(1.65-.14*i),.54).set_delay(.092*i)
		rise.tween_property(band,"transparency",1.,.52).set_delay(.092*i+.32)
	if not Comfort.reduced:
		var dust:=SphereMesh.new()
		dust.radius=.018
		dust.height=.13
		var mat:=glow(Color("a8ffe2"))
		for i in 24:
			var bead:=MeshInstance3D.new()
			aura.add_child(bead)
			bead.mesh=dust
			bead.material_override=mat
			bead.position=Vector3(sin(i*2.4),0,cos(i*2.4))*(.38+.19*sin(4.*i))
			var float_up:=bead.create_tween().set_parallel()
			float_up.tween_property(bead,"position:y",1.83+.24*sin(i),.86).set_delay(.03*(i%9))
			float_up.tween_property(bead,"scale",Vector3.ZERO,.52).set_delay(.55)
	aura.create_tween().tween_callback(aura.queue_free).set_delay(1.32)

static func flash(parent:Node3D,start:Vector3,finish:Vector3) -> void:
	var span:=start.distance_to(finish)
	if span<.01:
		return
	var sweep:=Node3D.new()
	parent.add_child(sweep)
	sweep.position=start
	sweep.quaternion=Quaternion(Vector3.FORWARD,start.direction_to(finish))
	for i in (1 if Comfort.reduced else 5):
		var node:=MeshInstance3D.new()
		sweep.add_child(node)
		var ribbon:=ImmediateMesh.new()
		node.mesh=ribbon
		ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,glow(Color("eafcff") if i==0 else Color("808cf0")))
		for j in 33:
			var t:=j/32.
			var curve:=sin(t*PI)
			var p:=Vector3((.20*i+.14)*curve,.23*curve,-(span+.68)*t)
			var normal:=Vector3(.022 if i else .06,.012,0)*curve
			ribbon.surface_add_vertex(p+normal)
			ribbon.surface_add_vertex(p-normal)
		ribbon.surface_end()
		node.rotation.z=TAU*i/5.
		var trail:=node.create_tween().set_parallel()
		trail.tween_property(node,"rotation:z",node.rotation.z+.64,.23)
		trail.tween_property(node,"transparency",1.,.21)
	sweep.create_tween().tween_callback(sweep.queue_free).set_delay(.25)
