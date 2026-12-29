extends RefCounted

const STEP := 0.20
const SURFACE_IDS := {"stone":0, "terrace":1, "ramp":2, "water":3, "grass":4,"deck":5}
const COLORS := {
	"stone": Color("a6b6b2"), "terrace": Color("e2c498"),
	"ramp": Color("c89b65"), "water": Color("288ba0"), "grass": Color("71965c"), "deck":Color("c09262")
}
var size: Vector2i
var tiles := {}
var deck := {}
var ground_planes := {}
var deck_planes := {}
var upper_start := 0
var picked_layer := 0
var walls := PackedVector3Array()

func load_layers(bounds: Vector2i, path: String) -> bool:
	return configure(bounds,JSON.parse_string(FileAccess.get_file_as_string(path)))

func configure(bounds: Vector2i, layers: Variant) -> bool:
	size = bounds
	tiles.clear()
	deck.clear()
	if not layers is Array:
		return false
	for layer in layers:
		if not layer is Dictionary or not COLORS.has(layer.get("surface")):
			return false
		var level = layer.get("layer",0)
		if (level!=0 and level!=1) or (level==1)!=(layer.surface=="deck"):
			return false
		var table := deck if level==1 else tiles
		var r = layer.get("rect")
		var slope = layer.get("slope", [0.0,0.0])
		if not r is Array or r.size() != 4 or not slope is Array or slope.size() != 2:
			return false
		for v in r:
			if typeof(v) not in [TYPE_FLOAT,TYPE_INT] or v != floor(v):
				return false
		for v in [layer.get("height"),slope[0],slope[1]]:
			if typeof(v) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(v) or absf(v)>128:
				return false
		var gradient := Vector2(slope[0], slope[1])
		if gradient.length() > .5 or r[0]<0 or r[1]<0 or r[2]>size.x or r[3]>size.y or r[0]>=r[2] or r[1]>=r[3]:
			return false
		for x in range(r[0],r[2]):
			for y in range(r[1],r[3]):
				var c := Vector2i(x,y)
				if table.has(c):
					return false
				table[c] = [layer.surface, layer.height + gradient.dot(Vector2(x-r[0], y-r[1])), gradient]
	for cell in deck:
		for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.ONE]:
			var point := Vector2(cell)+Vector2(corner)
			if elevation(cell,point,1)-elevation(cell,point)<2.0:
				return false
	return true

func surface(c: Vector2i) -> String:
	return tiles[c][0] if tiles.has(c) else "stone"

func elevation(c: Vector2i, p: Vector2, level := 0) -> float:
	var table := tiles if level==0 else deck
	if not table.has(c):
		return 0
	var tile: Array = table[c]
	return tile[1] + tile[2].dot(p - Vector2(c))

func world(p: Vector2, level := 0) -> Vector3:
	return Vector3(p.x, elevation(Vector2i(p.floor()), p,level), -p.y)

# Both endpoints of the shared edge must join. No lateral shortcut onto ramps.
func joined(a: Vector2i, b: Vector2i, source := 0, dest := 0) -> bool:
	if (source==1 and not deck.has(a)) or (dest==1 and not deck.has(b)):
		return false
	if a == b:
		return source==dest
	if source!=dest and surface(a if source==0 else b)!="ramp":
		return false
	var d := b-a
	if absi(d.x)+absi(d.y) != 1:
		return false
	var corner := Vector2(maxi(a.x,b.x),maxi(a.y,b.y))
	var end := corner + Vector2(absi(d.y),absi(d.x))
	return absf(elevation(a,corner,source)-elevation(b,corner,dest)) <= STEP and absf(elevation(a,end,source)-elevation(b,end,dest)) <= STEP

func vertex(c: Vector2i, p: Vector2) -> Vector3:
	return Vector3(p.x,elevation(c,p),-p.y)

func quad(st: SurfaceTool, a: Vector3,b: Vector3,c: Vector3,d: Vector3, color: Color, surface_id := 0) -> void:
	var n := (b-a).cross(c-a)
	if n.is_zero_approx():
		n = (c-a).cross(d-a)
	st.set_normal(n.normalized())
	st.set_color(color)
	st.set_uv(Vector2(surface_id,0))
	if n.y!=0:
		var planes := deck_planes if surface_id==SURFACE_IDS.deck else ground_planes
		planes[Plane(n.normalized(),a)] = true
	for p in [a,c,b,a,d,c]:
		st.add_vertex(p)
		if n.y==0:
			walls.append(p)

# The world material uses metres, not per-cell UVs. Split a flat field only
# where the surface changes. All rows and columns use the same cut positions
# so the shadow and colour passes cannot open a crack at a T-junction.
func field_mesh() -> ArrayMesh:
	if not deck.is_empty() or tiles.size()!=size.x*size.y:
		return mesh()
	var along_x:={0:true,size.x:true}
	var along_y:={0:true,size.y:true}
	for cell: Vector2i in tiles:
		var tile: Array=tiles[cell]
		if tile[1]!=0. or tile[2]!=Vector2.ZERO:
			return mesh()
		if cell.x and tile[0]!=tiles[cell-Vector2i.RIGHT][0]:
			along_x[cell.x]=true
		if cell.y and tile[0]!=tiles[cell-Vector2i.DOWN][0]:
			along_y[cell.y]=true
	var xs:=along_x.keys()
	var ys:=along_y.keys()
	xs.sort()
	ys.sort()
	ground_planes.clear()
	deck_planes.clear()
	walls.clear()
	upper_start=0
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,xs.size()):
		for j in range(1,ys.size()):
			var x: int=xs[i-1]
			var y: int=ys[j-1]
			var kind:=surface(Vector2i(x,y))
			quad(st,Vector3(x,0,-y),Vector3(xs[i],0,-y),Vector3(xs[i],0,-ys[j]),Vector3(x,0,-ys[j]),COLORS[kind],SURFACE_IDS[kind])
	return st.commit()

func mesh() -> ArrayMesh:
	ground_planes.clear()
	deck_planes.clear()
	walls.clear()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in size.x:
		for y in size.y:
			var cell := Vector2i(x,y)
			var a := Vector2(x,y)
			var b := a+Vector2.RIGHT
			var c := b+Vector2.DOWN
			var d := a+Vector2.DOWN
			quad(st,vertex(cell,a),vertex(cell,b),vertex(cell,c),vertex(cell,d),COLORS[surface(cell)],SURFACE_IDS[surface(cell)])
			for offset in [Vector2i.RIGHT, Vector2i.DOWN]:
				var other: Vector2i = cell + offset
				var p := b if offset == Vector2i.RIGHT else d
				if elevation(cell,p) != elevation(other,p) or elevation(cell,c) != elevation(other,c):
					quad(st,vertex(cell,p),vertex(cell,c),vertex(other,c),vertex(other,p),Color("735744"))
	upper_start = walls.size()
	for cell in deck:
		var points := PackedVector3Array()
		for delta in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
			var p := Vector2(cell)+Vector2(delta)
			points.append(Vector3(p.x,elevation(cell,p,1),-p.y))
		quad(st,points[0],points[1],points[2],points[3],COLORS.deck,5)
		for i in 4:
			var a := points[i]
			var b := points[(i+1)%4]
			var mid := (a+b)*.5
			var outside := mid+(mid-Vector3(cell.x+.5,mid.y,-cell.y-.5))*.1
			if not deck.has(Vector2i(floori(outside.x),floori(-outside.z))):
				quad(st,a,b,b-Vector3.UP*.16,a-Vector3.UP*.16,Color("77563d"),5)
	return st.commit()

# Intersect each distinct floor plane once. At a 45 degree yaw a ray through
# a tile centre can fall through the shared diagonal of its two triangles.
func pick(origin: Vector3, direction: Vector3, beneath := false) -> Vector2i:
	picked_layer = 0
	var closest := INF
	var result := Vector2i(-1,-1)
	for level in range(1 if beneath else 2):
		var planes := ground_planes if level==0 else deck_planes
		for plane: Plane in planes:
			var hit = plane.intersects_ray(origin,direction)
			if hit==null or origin.distance_squared_to(hit)>=closest:
				continue
			var point := Vector2(hit.x,-hit.z)
			var cell := Vector2i(point.floor())
			if not Rect2i(Vector2i.ZERO,size).has_point(cell) or (level==1 and not deck.has(cell)):
				continue
			if absf(hit.y-elevation(cell,point,level))>.0001:
				continue
			picked_layer = level
			closest = origin.distance_squared_to(hit)
			result = cell
	# A cliff or the side of the bridge still blocks the ground behind it.
	for i in range(0,upper_start if beneath else walls.size(),3):
		var hit = Geometry3D.ray_intersects_triangle(origin,direction,walls[i],walls[i+1],walls[i+2])
		if hit!=null and origin.distance_squared_to(hit)<closest:
			picked_layer = 0
			return Vector2i(-1,-1)
	return result
