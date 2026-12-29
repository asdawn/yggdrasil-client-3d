extends RefCounted
## Derive cliff height from distance inside the blocked mask, without changing
## the actual navigation mesh or the centre surface used for mouse picking.
var heights := PackedFloat32Array()
var span := 0
var size: Vector2i
var seed_: int
var tower := false

func corner(x: int,y: int) -> Vector3:
	var k := y*span+x
	var d := heights[k]
	var a := sin(x*.51+cos(y*.47)+seed_*.003)
	var b := sin(y*.73+x*1.13)
	var w := minf(d,.95)
	var h := (.21+minf(2.7,d*.72))*(.97+.23*a+.17*b)
	if tower:
		h=.79+minf(1.2,floor(d*.53)*.63)
		w=0.
	return Vector3(x+sin(b*6.)*w*.28,h,-y+a*w*.28)

# A stepped coping lies entirely on the sealed side of the boundary.
# Mitre the ends of a corner inwards so two lengths never overlap.
const CARDINAL := [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
const COPING := [
	Vector3(.002,.044,1),Vector3(.016,.067,2),Vector3(.016,.112,1),
	Vector3(.056,.144,3),Vector3(.287,.144,1),Vector3(.331,.082,3),Vector3(.331,0.,1)
]

func exposed(c,tile: Vector2i,outside: Vector2i) -> bool:
	var near:=tile+outside
	return tile.x>=0 and tile.y>=0 and tile.x<size.x and tile.y<size.y and not c.ground_at(tile.x,tile.y) and c.ground_at(near.x,near.y)

func coping(c,builder,tile: Vector2i,dir: int,p: Vector3,q: Vector3,col: Color) -> void:
	# Emit one continuous length per straight wall. Every exposed corner
	# lies at distance zero, so all cells in that run share the same height.
	var step: Vector2i=CARDINAL[(dir+1)%4]
	var outside: Vector2i=CARDINAL[dir]
	var before:=tile-step
	if exposed(c,before,outside):
		return
	var after:=tile+step
	while exposed(c,after,outside):
		after+=step
	var prev: bool=c.ground_at(before.x,before.y)
	var next: bool=c.ground_at(after.x,after.y)
	var along:=q-p
	var offset:=after-step-tile
	q+=Vector3(offset.x,0,-offset.y)
	var axis:=3 if dir%2==1 else 0
	var back:=Vector3.UP.cross(along)
	var start:=back+along if prev else back
	var finish:=back-along if next else back
	var a:=p
	var b:=q
	for stop: Vector3 in COPING:
		var high:=Vector3.UP*stop.y
		var left:=p+start*stop.x+high
		var right:=q+finish*stop.x+high
		builder.face(a,b,right,left,col,int(stop.z)+axis)
		a=left
		b=right

# Compute the tangent plane once per grid vertex, before splitting the
# draw calls. Otherwise drift accumulation cuts across each grid diagonal
# and the normals on the edge of a 64 m patch acquire a different slope.
func slopes(points: PackedVector3Array,sealed: Array[Vector2i]) -> PackedVector3Array:
	points.resize(heights.size())
	var normals:=PackedVector3Array()
	normals.resize(points.size())
	# Each blocked tile pulls its four rim vertices towards its own centre.
	# Adjacent pulls cancel along a straight run and at a diagonal saddle.
	var pulls:=PackedVector2Array()
	pulls.resize(points.size())
	for tile in sealed:
		var k:=tile.x+tile.y*span
		pulls[k]+=Vector2(1.,-1.)
		pulls[k+1]+=Vector2(-1.,-1.)
		pulls[k+span]+=Vector2(1.,1.)
		pulls[k+span+1]+=Vector2(-1.,1.)
	for y in size.y+1:
		for x in span:
			var k:=x+y*span
			var p:=corner(x,y)
			if heights[k]==0.:
				var pull:=pulls[k]*(.059+.342*p.y)
				# Height drives the scatter RNG. Keep it unchanged so the
				# same pine and outcrop choices survive the new shoreline.
				p=Vector3(p.x+pull.x,p.y,p.z+pull.y)
			points[k]=p
	for y in size.y+1:
		for x in span:
			var k:=x+y*span
			var dx:=points[k+1 if x<size.x else k]-points[k-1 if x else k]
			var dy:=points[k+span if y<size.y else k]-points[k-span if y else k]
			normals[k]=dx.cross(dy).normalized()
	return normals

# Keep the contact line exactly on the grid. Only the top of a snow lip
# retreats into the sealed tiles, so a bevel cannot open a hole in the road.
func snow_lip(st: SurfaceTool,p: Vector3,q: Vector3,np: Vector3,nq: Vector3) -> void:
	var low_p:=Vector3(roundf(p.x),0.,roundf(p.z))
	var low_q:=Vector3(roundf(q.x),0.,roundf(q.z))
	st.set_normal(np)
	st.add_vertex(p)
	st.set_normal(Vector3.UP)
	st.add_vertex(low_q)
	st.add_vertex(low_p)
	st.set_normal(np)
	st.add_vertex(p)
	st.set_normal(nq)
	st.add_vertex(q)
	st.set_normal(Vector3.UP)
	st.add_vertex(low_q)

func build(parent: Node3D,c,ground,garden) -> void:
	var key: String = c.landscape()
	size=ground.size
	seed_=key.hash()
	span=size.x+1
	tower=key in ["tower","arcana","sylvan"]
	var keep:=key=="tower"
	heights.resize(span*(size.y+1))
	heights.fill(5.)
	var sealed: Array[Vector2i]=[]
	for y in size.y:
		for x in size.x:
			var k := y*span+x
			if not c.ground_at(x,y):
				sealed.append(Vector2i(x,y))
			else:
				heights[k]=0.
				heights[k+1]=0.
				heights[k+span]=0.
				heights[k+span+1]=0.
	if sealed.is_empty():
		return
	# Two sweeps for the Manhattan distance to a path edge.
	for i in heights.size():
		if i%span>0:
			heights[i]=minf(heights[i],heights[i-1]+1.)
		if i>=span:
			heights[i]=minf(heights[i],heights[i-span]+1.)
	for i in range(heights.size()-1,-1,-1):
		if i%span<size.x:
			heights[i]=minf(heights[i],heights[i+1]+1.)
		if i<heights.size()-span:
			heights[i]=minf(heights[i],heights[i+span]+1.)
	# Keep the height field and RNG global, only split draw bounds. Dense
	# mountain ranges can run nearly 1 km beyond the camera frustum.
	var patches:={}
	var points:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var rounded:=key=="frostvalley"
	if rounded:
		normals=slopes(points,sealed)
	var split:=sealed.size()>12000
	var tone := Color({"sands":"497e84","frostvalley":"a2b7c9","tower":"534f68","wasteland":"563e39","elfwood":"515e48","cave":"74655d"}.get(key,"736858")).srgb_to_linear()
	var rng := RandomNumberGenerator.new()
	rng.seed=seed_+c.tower_floor
	var outcrop: String=garden.LAND[key][5]
	for tile in sealed:
		var patch:=tile/64 if split else Vector2i.ZERO
		if not patches.has(patch):
			patches[patch]=preload("res://assets/relief.gd").new()
			patches[patch].st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var builder=patches[patch]
		var x := tile.x
		var y := tile.y
		var k:=x+y*span
		var a:=points[k] if rounded else corner(x,y)
		var b:=points[k+1] if rounded else corner(x+1,y)
		var e:=points[k+span+1] if rounded else corner(x+1,y+1)
		var d:=points[k+span] if rounded else corner(x,y+1)
		var center := (a+b+e+d)*.25
		var col := tone*rng.randf_range(.84,1.12)
		if rounded:
			var top: SurfaceTool=builder.st
			top.set_uv(Vector2.ZERO)
			top.set_uv2(Vector2.ZERO)
			top.set_color(tone)
			for j in [k,k+span+1,k+1,k,k+span,k+span+1]:
				top.set_normal(normals[j])
				top.add_vertex(points[j])
		else:
			builder.tri(a,b,e,col)
			builder.tri(a,e,d,col*.92)
		var border := false
		for dir in 4:
			var near: Vector2i=tile+CARDINAL[dir]
			if not c.ground_at(near.x,near.y):
				continue
			border=true
			var p: Vector3=[a,b,e,d][dir]
			var q: Vector3=[b,e,d,a][dir]
			if rounded:
				var corners:=[k,k+1,k+span+1,k+span]
				snow_lip(builder.st,p,q,normals[corners[dir]],normals[corners[(dir+1)%4]])
			else:
				builder.face(p,p-Vector3.UP*p.y,q-Vector3.UP*q.y,q,col*.62)
			if keep:
				coping(c,builder,tile,dir,p,q,col)
		if tower:
			if border and (x*7+y*5)%19==0:
				garden.add("plinth",center,.78)
		elif border:
			if rng.randf()<.41:
				garden.add(outcrop,center-Vector3.UP*.19,rng.randf_range(.88,1.64),rng.randf()*TAU)
		elif center.y>1.16 and rng.randf()<.095:
			var prop := outcrop
			if key in ["greenmarch","elfwood","frostvalley"] and rng.randf()<.57:
				prop=garden.LAND[key][4]
			garden.add(prop,center-Vector3.UP*.24,rng.randf_range(.91,1.65),rng.randf()*TAU)
	var material := ShaderMaterial.new()
	material.shader=preload("res://assets/banks.gdshader")
	if garden.lighting:
		garden.lighting.bind_set(material,"cliff","castle_wall_slates" if tower else "rock_face_03")
	material.set_shader_parameter("stonework",tower)
	material.set_shader_parameter("keep",keep)
	material.set_shader_parameter("woodland",key in ["greenmarch","sylvan","elfwood"])
	material.set_shader_parameter("snow",key=="frostvalley")
	material.set_shader_parameter("lava",key=="wasteland")
	for patch in patches:
		var part: SurfaceTool=patches[patch].st
		part.index()
		var bank:=MeshInstance3D.new()
		bank.mesh=part.commit()
		bank.name="Escarpment" if patch==Vector2i.ZERO else "Escarpment_%d_%d"%[patch.x,patch.y]
		bank.material_override=material
		parent.add_child(bank)
