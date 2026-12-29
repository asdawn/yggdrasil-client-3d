extends RefCounted
## Mesh builder for the scenery and articulated actors. Bake rigid parts together to share one draw.
var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var pose := Transform3D.IDENTITY
var rng := RandomNumberGenerator.new()
const Y := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const O := Vector3.ZERO

# Share the same seamless, mipmapped grain among the courtyard and all actors.
var surface: ShaderMaterial
var curved:=false
func weathered(grain:Texture2D, actor:bool):
	curved=actor
	surface=ShaderMaterial.new()
	surface.shader=preload("res://surface.gdshader")
	surface.set_shader_parameter("detail",grain)
	surface.set_shader_parameter("actor",actor)

static func patina() -> Texture2D:
	var stone:=FastNoiseLite.new()
	stone.frequency=0.032
	stone.fractal_octaves=6
	stone.fractal_gain=0.63
	var seams:=FastNoiseLite.new()
	seams.noise_type=FastNoiseLite.TYPE_CELLULAR
	seams.frequency=0.056
	seams.fractal_type=FastNoiseLite.FRACTAL_NONE
	seams.cellular_return_type=FastNoiseLite.RETURN_DISTANCE2_SUB
	var img:=stone.get_seamless_image(512,512)
	img.convert(Image.FORMAT_RGB8)
	var cells:=seams.get_seamless_image(512,512)
	var dice:=RandomNumberGenerator.new()
	dice.seed=5321
	for y in 512:
		for x in 512:
			img.set_pixel(x,y,Color(img.get_pixel(x,y).r,1.0-cells.get_pixel(x,y).r,dice.randf()))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _init(seed_value=51):
	rng.seed = seed_value

func rand(a: float, b: float) -> float:
	return rng.randf_range(a,b)

func pick(colors: Array):
	return colors[rng.randi_range(0,colors.size()-1)]

func at(p: Vector3, yaw=0.0, size=1.0):
	pose = Transform3D(Basis(Y,yaw).scaled(Vector3.ONE*size),p)

func tri(a: Vector3,b: Vector3,d: Vector3,col: Color):
	var normal := pose.basis * (d-a).cross(b-a)
	if normal.length_squared()<1e-14: return
	normal = normal.normalized()
	v.append(pose*a)
	v.append(pose*b)
	v.append(pose*d)
	for i in 3:
		n.append(normal)
		c.append(col)

func quad(a: Vector3,b: Vector3,d: Vector3,e: Vector3,col: Color):
	tri(a,b,d,col)
	tri(a,d,e,col)

# Circumference winds from +X towards +Z. Top faces have +Y normals.
func band(lower:Array, upper:Array, col:Color, variance=0.0):
	for i in lower.size():
		var j := (i+1)%lower.size()
		var tint:=col*rand(1-variance,1+variance)
		tint.a=col.a
		quad(lower[i],lower[j],upper[j],upper[i],tint)

func disk(center:Vector3, ring:Array, col:Color, upside=true):
	for i in ring.size():
		var j := (i+1)%ring.size()
		if upside: tri(center,ring[i],ring[j],col)
		else: tri(center,ring[j],ring[i],col)

func circle(p:Vector3, radius:float, sides:int, phase=0.0, thick=1.0) -> Array:
	var pts := []
	for i in sides:
		var a: float = TAU*i/sides + phase
		pts.append(p+Vector3(cos(a),0,sin(a)*thick)*radius)
	return pts

func ring(p:Vector3,r:float,width:float,col:Color,sides=48):
	band(circle(p,r,sides),circle(p,r-width,sides),col)

func cone(p:Vector3, r:float, top:float, h:float, col:Color, sides=10, thick=1.0):
	if curved: sides=maxi(sides,24 if maxf(r,top)>.108 else 10)
	var lo := circle(p,r,sides,PI/sides,thick)
	var hi := circle(p+Y*h,top,sides,PI/sides,thick)
	var start:=v.size()
	band(lo,hi,col)
	if curved: smooth_sides(start,p,Y,h,r,top,thick)
	if top>0: disk(p+Y*h,hi,col)
	if r>0: disk(p,lo,col,false)

func box(p:Vector3, s:Vector3, col:Color, yaw=0.0, tilt=0.0):
	var b := Basis(Y,yaw)*Basis(Z,tilt)
	var x := b.x*s.x*0.5
	var y := b.y*s.y*0.5
	var z := b.z*s.z*0.5
	var lo := [p-x-y-z,p+x-y-z,p+x-y+z,p-x-y+z]
	var hi := [p-x+y-z,p+x+y-z,p+x+y+z,p-x+y+z]
	band(lo,hi,col)
	quad(hi[0],hi[1],hi[2],hi[3],col)
	quad(lo[3],lo[2],lo[1],lo[0],col)

func rod(a:Vector3,b:Vector3,r:float,end:float,col:Color,sides=6):
	if curved:
		var radius:=maxf(r,end)
		sides=maxi(sides,20 if radius>.072 else (12 if radius>.029 else 6))
	var dir := (b-a).normalized()
	if dir==O: return
	var right := dir.cross(Z if abs(dir.z)<0.95 else X).normalized()
	var front := right.cross(dir)
	var lo := []
	var hi := []
	for i in sides:
		var k:float = TAU*(i+0.5)/sides
		var vec := right*cos(k)+front*sin(k)
		lo.append(a+vec*r)
		hi.append(b+vec*end)
	var start:=v.size()
	band(lo,hi,col)
	if curved: smooth_sides(start,a,dir,(b-a).length(),r,end,1.)
	if end>0: disk(b,hi,col)
	if r>0: disk(a,lo,col,false)

# A conical frustum has a continuous radial normal, independent of tessellation.
# Only the side vertices are touched. Cap seams, box edges and blades stay sharp.
func smooth_sides(start:int,p:Vector3,axis:Vector3,h:float,r:float,end:float,aspect:float):
	var local:=pose.affine_inverse()
	var slope:=(r-end)/h
	for i in range(start,v.size()):
		var q:Vector3=local*v[i]-p
		var radial:=q-axis*axis.dot(q)
		if radial.length_squared()<1e-10: continue
		radial.z/=aspect
		radial=radial.normalized()
		radial.z/=aspect
		n[i]=(pose.basis*(radial+axis*slope)).normalized()

func gem(p:Vector3, size:Vector3, col:Color, sides=7, rows=4, rough=0.0):
	var prev := []
	var phase := rand(0,TAU)
	for j in range(rows+1):
		var a:float = PI*(float(j)/rows-0.5)
		var pts := []
		for i in sides:
			var angle: float = TAU*(i+0.36*(j%2))/sides + phase
			pts.append(p+Vector3(cos(a)*cos(angle),sin(a),cos(a)*sin(angle))*size*rand(1-rough,1+rough))
		if j>0: band(prev,pts,col,rough*0.4)
		prev = pts

func mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v
	arrays[Mesh.ARRAY_NORMAL]=n
	arrays[Mesh.ARRAY_COLOR]=c
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	v.clear()
	n.clear()
	c.clear()
	pose = Transform3D.IDENTITY
	return result

func bake(parent: Node3D, label: String, material: Material = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh()
	node.material_override=surface if material==null else material
	parent.add_child(node)
	return node

# House device shared by the guard's shield and the two gate standards.
func stag(p:Vector3, s:float, col:Color):
	for sign_x in [-1.,1.]:
		var dx:=X*s*float(sign_x)
		var up:=Y*s
		var ear:=p+dx*.134+up*.064
		var fork:=p+dx*.322+up*.309
		# Rounded brow, muzzle, ears and antlers of the heraldic stag.
		quad(p+up*.084,ear,p+dx*.098-up*.089,p-up*.096,col)
		quad(p-up*.091,p+dx*.098-up*.088,p+dx*.043-up*.257,p-up*.258,col)
		rod(p+dx*.11+up*.038,p+dx*.268+up*.079,s*.039,s*.008,col,8)
		rod(p-up*.246,p-up*.284,s*.045,s*.033,col,8)
		gem(p+dx*.067+up*.008+Z*s*.014,Vector3(.019,.013,.008)*s,Color("491e14"),8,4)
		rod(ear,fork,.028*s,.025*s,col,4)
		rod(fork,fork+up*.28+dx*.023,.026*s,.001,col,4)
		rod(fork,fork+dx*.163+up*.153,.024*s,.001,col,4)
		rod(ear.lerp(fork,.55),ear+up*.383,.022*s,.001,col,4)
