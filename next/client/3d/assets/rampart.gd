extends RefCounted
## The moat has no pickable planes. Its four sectors share corner vertices and
## the same water material as the fountain, including the reduced-motion mode.
const GATE := Vector2i(48,57)
const GAP := 1

static func court_beds(mask: Image) -> void:
	var north:=GATE.y+2
	var depth:=mask.get_height()-north-1
	mask.fill_rect(Rect2i(1,north,GATE.x-GAP-1,depth),Color.WHITE)
	var east:=GATE.x+GAP+1
	mask.fill_rect(Rect2i(east,north,mask.get_width()-east-1,depth),Color.WHITE)

var st:=SurfaceTool.new()

func strip(a: Vector3,b: Vector3,c: Vector3,d: Vector3,surface: int) -> void:
	st.set_uv(Vector2(surface,1.))
	for p: Vector3 in [a,c,b,a,d,c]:
		st.add_vertex(p)

func shore(a: Vector3,b: Vector3,outer: Vector3,t: float,d: float) -> Vector3:
	var p:=a.lerp(b,t)+d*(outer+(b-a).normalized()*(t*2.-1.))
	var wave:=sin(p.x*.77+p.z*.82)+.55*sin(p.z*1.46-p.x*.62)
	p.y=clampf((d-6.)*.27,-1.25,1.85)+wave*(.29+.42*smoothstep(9.,24.,d))
	return p

func outskirts(a: Vector3,b: Vector3,garden) -> void:
	var along:=(b-a).normalized()
	var outer:=along.cross(Vector3.UP)
	var water:=Vector3.DOWN*.28
	strip(a+water+(outer-along)*10.,b+water+(outer+along)*10.,b+water,a+water,3)
	const ROWS := [3.,5.,7.,10.,15.,24.,55.]
	var steps:=roundi(a.distance_to(b)/2.)
	for i in steps:
		var t:=float(i)/steps
		for j in ROWS.size()-1:
			var u:=float(i+1)/steps
			strip(shore(a,b,outer,t,ROWS[j+1]),shore(a,b,outer,u,ROWS[j+1]),
					shore(a,b,outer,u,ROWS[j]),shore(a,b,outer,t,ROWS[j]),4)
		var phase:=i*2.391+b.x+.39*a.z
		var reed:=shore(a,b,outer,t,5.35)
		if reed.y>-.61:
			garden.add("rush" if i%3 else "slate",reed-Vector3.UP*.08,1.23+.42*sin(phase),phase)
		if i%2==0:
			var p:=shore(a,b,outer,t,10.4+2.32*cos(phase))
			garden.add("far_fir",p-Vector3.UP*.17,1.21+.42*sin(phase),phase)
		elif i%5==1:
			var p:=shore(a,b,outer,t,7.)
			garden.add("rubble",p-Vector3.UP*.44,1.76,phase)
			garden.add("bush",p+.5*along,1.25,phase)

func build(grid,garden,floor_mesh: MeshInstance3D) -> void:
	var span: Vector2i=grid.SIZE
	var east:=Vector3.RIGHT*span.x
	var north:=Vector3.FORWARD*span.y
	var corners:=[Vector3.ZERO,east,east+north,north]
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var a: Vector3=corners[i]
		var b: Vector3=corners[(i+1)%4]
		outskirts(a,b,garden)
		var axis:=(b-a).normalized()
		# Each corner belongs to just one of the four runs.
		var start:=a+.5*(axis-axis.cross(Vector3.UP))
		for j in roundi(a.distance_to(b))-1:
			var p:=start+axis*j
			var at:=Vector2(p.x,-p.z)
			var part:="watch" if j%16==0 else ("merlon" if j%2==0 else "parapet")
			garden.add(part,grid.world(at),1.,i*PI*.5)
	# An ornamental setback separates the northern gate from the rampart.
	for x in range(1,span.x-1):
		var at:=Vector2(x+.5,GATE.y+1.5)
		if grid.walkable(Vector2i(at)):
			continue
		if absi(x-GATE.x)>GAP:
			garden.add("parapet",grid.world(at),1.)
		if x%5==1 and absi(x-GATE.x)>GAP+1:
			var p: Vector3=grid.world(at+Vector2.DOWN*2.)
			garden.add("far_fir",p,.87+.14*sin(x),x)
			garden.add("bush",p+Vector3(.85,0,.65),1.4,x)
			garden.add("heather",p+Vector3(.29,0,1.01),1.14,x)
	st.generate_normals()
	st.index()
	var border:=MeshInstance3D.new()
	border.name="Moat"
	border.layers=floor_mesh.layers
	border.mesh=st.commit()
	border.material_override=floor_mesh.material_override
	border.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	garden.root.add_child(border)
