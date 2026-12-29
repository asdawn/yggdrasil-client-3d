extends RefCounted
## One bend target per shared bow. The bow grip is fixed. Retreat at the
## limb tips and their inward movement keep the string taut at full draw.
const Motion = preload("res://assets/humanoid.gd")
const TIP := .746
const RETREAT := .192
const LENGTH := .74
static var arrow: ArrayMesh

static func tip_delta(span: float,side: float) -> Vector3:
	var line := TIP*span+side*Motion.NOCK_HEIGHT
	var retreat := Motion.PULL-RETREAT
	var height := sqrt(line*line-retreat*retreat-Motion.REST_SIDE*Motion.REST_SIDE)
	return Vector3(side*(height-line),-RETREAT,0.)

static func tip(span: float,side: float,pull: float) -> Vector3:
	return Vector3(side*TIP*span,-Motion.BRACE_HEIGHT,0.)+tip_delta(span,side)*pull

static func flexible(source: Mesh,grip: Vector3,span: float) -> ArrayMesh:
	if source.has_meta("strung"):
		return source.get_meta("strung")
	var result:=ArrayMesh.new()
	result.add_blend_shape("Draw")
	result.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var axes:=Motion.bow_axes()
	var top:=axes*tip_delta(span,-1.)
	var bottom:=axes*tip_delta(span,1.)
	for i in source.get_surface_count():
		var rest:=source.surface_get_arrays(i)
		var drawn: Array=[]
		drawn.resize(Mesh.ARRAY_MAX)
		var verts: PackedVector3Array=rest[Mesh.ARRAY_VERTEX].duplicate()
		var normals: PackedVector3Array=rest[Mesh.ARRAY_NORMAL].duplicate()
		var tangents: PackedFloat32Array
		if rest[Mesh.ARRAY_TANGENT]!=null:
			tangents=rest[Mesh.ARRAY_TANGENT].duplicate()
		for j in verts.size():
			var v: float=(verts[j]-grip).dot(axes.x)
			var t:=clampf((absf(v)/span-.13)/(TIP-.13),0.,1.)
			if t<=0.:
				continue
			var shift := top if v<0. else bottom
			verts[j]+=shift*t*t*(3.-2.*t)
			var slope:=shift*(signf(v)*6.*t*(1.-t)/((TIP-.13)*span))
			var n:=normals[j]
			normals[j]=(n-axes.x*n.dot(slope)/(1.+slope.dot(axes.x))).normalized()
			if not tangents.is_empty():
				var tangent:=Vector3(tangents[4*j],tangents[4*j+1],tangents[4*j+2])
				tangent=(tangent+slope*tangent.dot(axes.x)).normalized()
				for k in 3:
					tangents[4*j+k]=tangent[k]
		drawn[Mesh.ARRAY_VERTEX]=verts
		drawn[Mesh.ARRAY_NORMAL]=normals
		if not tangents.is_empty():
			drawn[Mesh.ARRAY_TANGENT]=tangents
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rest,[drawn])
		result.surface_set_material(i,source.surface_get_material(i))
	source.set_meta("strung",result)
	return result

# One unit along +Y, centred on the shaft. The nocked and launched models
# share the same head, fletching, shaft length and vertex colours.
static func shaft() -> ArrayMesh:
	if arrow:
		return arrow
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array=[
		[-.5,.008,"e0b45d"],[-.467,.008,"e0b45d"],[-.46,.006,"8f613b"],
		[.346,.006,"bd8642"],[.36,.011,"fff4c2"],[.392,.011,"c78436"],
		[.37,.032,"74bad5"],[.5,.0001,"c3f5ff"]]
	for i in range(1,rings.size()):
		for j in 6:
			for point in [[i-1,j],[i,j],[i-1,j+1],[i-1,j+1],[i,j],[i,j+1]]:
				var row: Array=rings[point[0]]
				var angle: float=point[1]*TAU/6.
				surface.set_color(Color(row[2]))
				surface.add_vertex(Vector3(sin(angle)*row[1],row[0],cos(angle)*row[1]))
	for j in 3:
		var ray:=Vector3(sin(TAU*j/3.),0.,cos(TAU*j/3.))
		surface.set_color(Color("c9fff4" if j==0 else "4ccfb2"))
		for v in [Vector2(0,-.46),Vector2(.024,-.441),Vector2(0,-.32),
				Vector2(0,-.32),Vector2(.024,-.441),Vector2(.019,-.37)]:
			surface.add_vertex(ray*v.x+Vector3.UP*v.y)
	surface.generate_normals()
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.set_material(mat)
	arrow=surface.commit()
	return arrow
