extends Node3D
## One hit target. Each of the nine necks pivots from the same coiled body.
const SEA := Color("114350")
const DEEP := Color("123648")
const JADE := Color("32927f")
const BONE := Color("f6da9c")
const GOLD := Color("cc8638")
const MOUTH := Color("752643")
const SIDES := 12
var necks: Array[Node3D] = []
var jaws: Array[Node3D] = []
var elapsed := 0.0
var recoil := 0.0
var breath := 0.0
var surface := SurfaceTool.new()
var finish := StandardMaterial3D.new()

func vertex(p: Vector3, color: Color) -> void:
	surface.set_color(color)
	surface.add_vertex(p)

# Sweep a tapered section down a spine. Keep the ventral scales facing
# forward when the tangent curves, using parallel transport of the side axis.
func sweep(path: Array, radii: Array, skin: Color, belly: Color) -> void:
	var side := Vector3.RIGHT
	var prev := PackedVector3Array()
	for i in path.size():
		var axis: Vector3 = (path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
		if absf(axis.dot(side))>.98:
			side = Vector3.UP
		side = side.slide(axis).normalized()
		var front := side.cross(axis)
		var ring := PackedVector3Array()
		for j in SIDES:
			var a := TAU*j/SIDES
			ring.append(path[i]+(side*cos(a)+front*sin(a))*radii[i])
		if i:
			for j in SIDES:
				var k := (j+1)%SIDES
				var tint := belly if j in [2,3] else skin
				if skin==SEA:
					tint = tint.lightened(.10) if i%3==0 else tint
					if j in [1,4]:
						tint = GOLD.darkened(.28)
				vertex(prev[j],tint)
				vertex(prev[k],tint)
				vertex(ring[k],tint)
				vertex(prev[j],tint)
				vertex(ring[k],tint)
				vertex(ring[j],tint)
		prev = ring

func part(parent: Node3D) -> MeshInstance3D:
	surface.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = surface.commit()
	node.material_override = finish
	parent.add_child(node)
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return node

func _init() -> void:
	finish.vertex_color_use_as_albedo = true
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	finish.roughness = .56
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var coil := []
	var sizes := []
	for i in 42:
		var a := i*.29
		var radius := .38+i*.026
		coil.append(Vector3(radius*cos(a),.52-i*.007,radius*sin(a)))
		sizes.append(.58-i*.014)
	sweep(coil,sizes,DEEP,JADE)
	part(self)
	for i in 9:
		var x := float(i-4)*.56
		var y := 3.66-.56*absf(x)-.62*(i%2)
		var z := .15+.76*(i%2)+.16*absf(x)
		var top := Vector3(x,y,z)
		var side := signf(x) if i!=4 else 1.0
		var collar := top+Vector3(-side*.114,-.32,-.327)
		var roots := PackedVector3Array([
			Vector3(x*.23,0,.12),Vector3(x*.36,.29,-.074),
			Vector3(x*.64,y*.34,z*.28-.4),Vector3(x*.79+side*.14,y*.55,z-.73),
			Vector3(x*.94-side*.18,y*.73,z-.61),collar,top,top+Vector3(0,.02,.18)])
		var spine := []
		var widths := []
		for j in roots.size()-1:
			for step in 3:
				var t := step/3.0
				spine.append(roots[j].cubic_interpolate(roots[j+1],roots[maxi(j-1,0)],roots[mini(j+2,roots.size()-1)],t))
				widths.append(lerpf(.268,.131,(j+t)/7.0))
		spine.append(roots[-1])
		widths.append(.045)
		sweep(spine,widths,SEA,JADE)
		for j in [11,14,17]:
			var p: Vector3 = spine[j]
			sweep([p,p+Vector3(0,.084,-.181),p+Vector3(side*.04,.244,-.335)],[.093,.07,.005],DEEP,GOLD)
		sweep([collar,collar.lerp(top,.12),collar.lerp(top,.22)],[.185,.207,.17],GOLD,BONE)
		var neck := part(self)
		neck.name = "Neck%d"%(i+1)
		neck.position.y = .49
		necks.append(neck)
		# Horns curve back from the brow. The lower jaw opens separately.
		sweep([Vector3(0,0,-.23),Vector3.ZERO,Vector3(0,0,.18),Vector3(0,-.04,.43),Vector3(0,-.04,.49)],
				[.01,.255,.24,.145,.005],JADE,DEEP)
		for sign_ in [-1,1]:
			var dx: Vector3 = Vector3.RIGHT*sign_
			sweep([dx*.111+Vector3(0,.154,.29),dx*.218+Vector3(0,.141,.13),dx*.371+Vector3(0,.166,-.182)],[.032,.091,.004],DEEP,GOLD)
			sweep([dx*.164,dx*.269+Vector3(0,-.082,-.072),dx*.4+Vector3(0,-.173,-.199)],[.123,.09,.004],SEA,BONE)
			sweep([dx*.12+Vector3(0,.12,.02),dx*.22+Vector3(0,.26,-.14),dx*.28+Vector3(0,.39,-.33)],[.102,.066,.002],GOLD,BONE)
			sweep([dx*.14+Vector3(0,.02,.35),dx*.15+Vector3(0,-.09,.36),dx*.13+Vector3(0,-.23,.35)],[.035,.038,.001],BONE,BONE)
			sweep([dx*.18+Vector3(0,.066,.12),dx*.226+Vector3(0,.065,.18),dx*.174+Vector3(0,.04,.29)],[.01,.058,.01],Color("ff531d"),BONE)
		var skull := part(neck)
		skull.position = top
		skull.rotation.y = x*.19
		sweep([Vector3(0,0,-.08),Vector3.ZERO,Vector3(0,-.03,.24),Vector3(0,-.05,.46)],[.01,.17,.125,.01],DEEP,MOUTH)
		var jaw := part(skull)
		jaw.position.y = -.12
		jaws.append(jaw)

func act(next: String) -> void:
	if next=="attack":
		breath = 1.1
	elif next=="hurt":
		recoil = .25

func _process(delta: float) -> void:
	elapsed += delta
	recoil = maxf(0,recoil-delta)
	breath = maxf(0,breath-delta)
	for i in necks.size():
		var phase := elapsed*1.8+i*1.27
		necks[i].rotation = Vector3(.05*sin(phase)-.45*recoil-.16*breath,.06*cos(phase),.038*sin(phase*.75))
		jaws[i].rotation.x = .16+.08*sin(phase)+.58*breath
