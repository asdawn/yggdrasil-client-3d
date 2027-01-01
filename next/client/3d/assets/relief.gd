extends RefCounted
## Reusable, single-surface models. Colours are linear, UV.x is bend in metres.
static var meshes := {}
var st := SurfaceTool.new()
var rng := RandomNumberGenerator.new()
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK

func tint(hex: String) -> Color:
	return Color(hex).srgb_to_linear()

func spin(angle: float) -> Vector3:
	return Vector3(cos(angle),0,sin(angle))

func tri(a: Vector3,b: Vector3,c: Vector3,col: Color,kind := 0,bend := 0.0,base_y := 0.0) -> void:
	var n := (b-a).cross(c-a).normalized()
	if n.is_zero_approx():
		return
	st.set_uv2(Vector2.ZERO)
	st.set_normal(n)
	st.set_color(col)
	for p: Vector3 in [a,c,b]:
		st.set_uv(Vector2(bend*clampf(p.y-base_y,0,1),2.4 if kind==12 else float(kind)))
		st.add_vertex(p)

func face(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color,kind := 0,bend := 0.0) -> void:
	tri(a,b,c,col,kind,bend)
	tri(a,c,d,col,kind,bend)

func block(at: Vector3,ext: Vector3,col: Color,kind := 0) -> void:
	var x := X*ext.x*.5
	var y := U*ext.y*.5
	var z := Z*ext.z*.5
	face(at-x+y+z,at+x+y+z,at+x+y-z,at-x+y-z,col,kind)
	face(at-x-y-z,at+x-y-z,at+x-y+z,at-x-y+z,col*.62,kind)
	for v: float in [-1.0,1.0]:
		face(at-x*v-y+z*v,at+x*v-y+z*v,at+x*v+y+z*v,at-x*v+y+z*v,col,kind)
		face(at+x*v-y+z*v,at+x*v-y-z*v,at+x*v+y-z*v,at+x*v+y+z*v,col*.94,kind)

func limb(a: Vector3,b: Vector3,lo: float,hi: float,col: Color,sides := 6,kind := 2) -> void:
	var axis := (b-a).normalized()
	var left := axis.cross(X if absf(axis.x)<.95 else Z).normalized()
	var fw := left.cross(axis)
	for j in sides:
		var ang := TAU*j/sides
		var d := left*cos(ang)+fw*sin(ang)
		var e := left*cos(ang+TAU/sides)+fw*sin(ang+TAU/sides)
		face(a+d*lo,b+d*hi,b+e*hi,a+e*lo,col*rng.randf_range(.82,1.12),kind)
		if hi>.035:
			tri(b,b+e*hi,b+d*hi,col,kind)

func outcrop(pos: Vector3,ext: Vector3,col: Color,snow := false) -> void:
	# Rounded, offset strata share normals across their seams. Worn edges retain
	# just a little of the original facet to catch grazing sunlight.
	const SIDES = 12
	var tilt := spin(rng.randf()*TAU)*rng.randf_range(.15,.48)
	var rings: Array[Vector3]=[]
	var norms: Array[Vector3]=[]
	var phase := rng.randf()*TAU
	for j in SIDES:
		var angle := (j+rng.randf_range(-.29,.29))*TAU/SIDES
		var dir := spin(angle)
		var edge := dir*(1.+.17*cos(3.*angle+phase)+.084*cos(5.*angle+phase))
		for i in 5:
			var r := float([1.14,1.,.85,.69,.38][i])
			var h := float([-.24,.17,.56,.78,.94][i])+rng.randf_range(-.09,.09)-.16*tilt.dot(dir)
			# Sloping ice walls expose the bottom of a shallow snow boulder.
			# Stretch the hidden ring into the slope rather than adding faces.
			if snow and i==0:
				r=.72
				h-=1.24
			var offset := edge*r*rng.randf_range(.87,1.12)+U*h+tilt*maxf(h,-.47)
			rings.append(pos+offset*ext)
			norms.append(((dir*r+U*maxf(-.08,h*h*1.67))/ext).normalized())
	rings.append(pos+(U+tilt)*ext)
	norms.append(U)
	st.set_uv2(Vector2.ZERO)
	st.set_uv(Vector2(0.,11.))
	for j in SIDES:
		for i in 5:
			var a := j*5+i
			var b := ((j+1)%SIDES)*5+i
			var tris := [a,b,SIDES*5] if i==4 else [a,b,a+1,a+1,b,b+1]
			for q in range(0,tris.size(),3):
				var u: int=tris[q]
				var facet := (rings[tris[q+2]]-rings[u]).cross(rings[tris[q+1]]-rings[u]).normalized()
				for k in 3:
					var v: int=tris[q+k]
					var level := clampf((rings[v].y-pos.y)/ext.y,0.,1.)
					st.set_normal(norms[v].lerp(facet,.28).normalized())
					st.set_color(col*(.5+.61*level))
					st.add_vertex(rings[v])

func stone(pos: Vector3,ext: Vector3,col: Color,snow := false) -> void:
	if ext.x>.2:
		outcrop(pos,ext,col,snow)
		return
	var tilt := spin(rng.randf()*TAU)*.21
	var pts: Array[Vector3] = []
	var peak := pos+(U*.97+tilt)*ext
	for j in 7:
		var edge := spin(TAU*j/7.0)*rng.randf_range(.81,1.15)
		pts.append(pos+edge*ext)
		pts.append(pos+(edge*.87+U*rng.randf_range(.28,.72))*ext)
		pts.append(pos+(edge*.55+U*rng.randf_range(.71,.99)+tilt)*ext)
	for j in 7:
		var i := 3*j
		var k := 3*((j+1)%7)
		for tier in 2:
			var tone := col*rng.randf_range(.73,1.08)*(.68+tier*.26)
			if snow and tier==1:
				tone = tone.lerp(tint("c2d9e5"),.57)
			face(pts[i+tier],pts[i+tier+1],pts[k+tier+1],pts[k+tier],tone)
		tri(pts[i+2],peak,pts[k+2],tint("eff9ff") if snow else col*1.18)

# A continuous bent ribbon. The midrib and the tapered end share normals
# at the fold. Use the same wind response for every part of a plant.
func blade(p:Vector3,d:Vector3,w:float,h:float,reach:float,col:Color,bend:float) -> void:
	var crosswise:=Vector3(-d.z,0,d.x)*w
	var knee:=p+d*reach*.28+U*h*.74
	var tip:=p+d*reach+U*h
	var low:=(U*.19-d).normalized()
	var high:=(U*reach-d*h*.26).normalized()
	var mid:=(low+high).normalized()
	var points:=[p-crosswise,p+crosswise,knee+crosswise*.78,knee-crosswise*.78,tip]
	var normals:=[low,low,mid,mid,high]
	st.set_uv2(Vector2.ZERO)
	st.set_color(col)
	for idx in [0,2,1,0,3,2,3,4,2]:
		var v:Vector3=points[idx]
		st.set_normal(normals[idx])
		st.set_uv(Vector2(v.y*bend,15.))
		st.add_vertex(v)

func grain() -> void:
	# A slight common lean keeps the heads together while the blades fan out.
	for j in 12:
		var d:=spin(2.4*j)
		var p:=d*rng.randf_range(.09,.47)
		var h:=rng.randf_range(.44,.78)
		var stalk:=U*h+d*rng.randf_range(.055,.19)+X*.08
		var head:=p+stalk
		var w:=spin(2.4*j+PI*.5)*.011
		var ochre:=tint("caa755")*rng.randf_range(.74,1.17)
		face(p-w,p+w,head+w*.56,head-w*.56,ochre,15,.21)
		blade(p,d,.028,h*.57,.23,ochre.lerp(tint("73944a"),.58),.21)
		blade(p+stalk*.30,-d,.018,h*.41,.18,ochre,.21)
		var axis:=(stalk.normalized()+X*.27).normalized()
		for k in 6:
			var side:=spin(k*2.4+j)*(.027-.0017*k)
			var node:=head+axis*k*.021
			tri(node-side,node+side,node+axis*.072+side*1.46,ochre.lerp(tint("ffdf8a"),.39+.08*k),16,.21)
		tri(head-w,head+w,head+axis*.226,tint("ffdf91"),16,.21)

func bracken() -> void:
	for j in 10:
		var d:=spin(2.4*j)
		var side:=Vector3(-d.z,0,d.x)
		var p:=d*rng.randf_range(.01,.16)
		var axis:=d*rng.randf_range(.33,.64)+U*rng.randf_range(.22,.54)
		var col:=tint("256446").lerp(tint("88b544"),rng.randf_range(.08,.76))
		if j%2:
			spray(p,axis,side*.44,col,2,.082)
			continue
		var mid:=p+axis*.57+U*.088
		face(p-side*.009,p+side*.009,mid+side*.01,mid-side*.01,col,15,.13)
		tri(mid-side*.01,mid+side*.01,p+axis,col,15,.13)
		for k in 6:
			var t:=.14+.13*k
			var v:=p.lerp(mid,t/.57) if t<.57 else mid.lerp(p+axis,(t-.57)/.43)
			for sign_ in [-1.,1.]:
				var spread:Vector3=side*sign_*(.046+.113*sin(PI*t))
				tri(v,v+axis*.16,v+spread+d*.12+U*.035,col*(.74+.6*t),15,.13)

func meadow(key: String) -> void:
	if key=="wheat":
		grain()
		return
	if key=="fern":
		bracken()
		return
	var marsh := key in ["rush","coral"]
	var col := tint({"moor":"766a90","frost":"b6cbd2","rush":"43897c","coral":"e77973","straw":"ad8854"}.get(key,"82a948"))
	for j in 30:
		var d:=spin(j*2.4)
		var p:=spin(2.4*(j/5))*.28+d*rng.randf_range(.015,.14)
		var h:=rng.randf_range(.16,.39)*(.62 if key=="short" else (1.7 if marsh else 1.))
		var width:=rng.randf_range(.015,.034)
		var reach:=h*rng.randf_range(.34,1.18)*(.49 if marsh else 1.)
		var tone:=col*rng.randf_range(.59,1.28)
		blade(p,d,width,h,reach,tone,.22)
		if marsh and j%5==1:
			var tip:=p+d*reach+U*h
			var w:=Vector3(-d.z,0,d.x)*.019
			face(tip-w,tip+w,tip+w*.48+U*.131,tip-w*.48+U*.131,tint("995c37") if key=="rush" else tone*1.4,15,.22)

func blossom(key: String) -> void:
	var col:=tint({"poppy":"f04721","heather":"b887f2","sun":"ffba22","wild":"fff6dc","glow":"85eeff","orchid":"ff82ab"}[key])
	var leaf:=tint("529344")
	var petals:int={"sun":9,"wild":7,"poppy":4,"orchid":5,"glow":5}.get(key,5)
	var heart:=tint("602715") if key in ["sun","poppy"] else tint("ffbf39")
	for j in (6 if key in ["wild","heather"] else 5):
		var p:=spin(j*2.4)*rng.randf_range(.06,.39)
		var d:=spin(j*1.76)
		var h:=rng.randf_range(.27,.55)
		var center:=p+U*h+d*.11
		var radius:=rng.randf_range(.062,.098)*(.77 if key=="wild" else 1.)
		var w:=Vector3(-d.z,0,d.x)*.009
		face(p-w,p+w,center+w*.58,center-w*.58,leaf,15,.18)
		blade(p,-d,.039,h*.56,.22,leaf,.18)
		if key=="heather":
			for k in 8:
				var node:=center-U*.14+U*.023*k
				var side:=spin(k*2.4)*(.067-.004*k)
				var edge:=Vector3(-side.z,0,side.x)*.56
				face(node,node+side-edge,node+side*1.23+U*.047,node+side+edge,col*(.61+.095*k),16,.18)
			continue
		for n in petals:
			var axis:=spin(n*TAU/petals+j)
			var reach:=radius*(1.34 if key=="orchid" and n==0 else 1.)
			var edge:=Vector3(-axis.z,0,axis.x)*reach*(.32 if petals>=7 else .57)
			var outer:=center+(axis+U*(.38+.22*axis.dot(d)))*reach
			var tone:=col*rng.randf_range(.76,1.16)
			if key=="orchid" and n<2:
				tone=tint("ffdfdf")
			face(center,outer-axis*reach*.43+edge,outer,outer-axis*reach*.43-edge,tone,16,.18)
		var bud:=center+U*radius*.23
		var r:=radius*.27
		face(bud-X*r,bud+Z*r,bud+X*r,bud-Z*r,heart,16,.18)

func spray(at: Vector3,axis: Vector3,across: Vector3,col: Color,part: int,bend: float) -> void:
	# Two gently folded planes per spray, attached at the stem. UV2 samples a
	# quadrant of the cutout atlas. The stem and tip move by different amounts.
	var arch := U*axis.length()*.11
	var n := axis.cross(across).normalized()
	if n.y<0.:
		n=-n
	var corner := Vector2(part%2,part/2)*.5
	for side in 2:
		for uv: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
			var x := (uv.x+side)*.5
			var p := at+axis*uv.y+across*(x-.5)+arch*(1.-absf(2.*x-1.))
			st.set_uv2(corner+Vector2(.008,.008)+Vector2(x,1.-uv.y)*.484)
			st.set_uv(Vector2(bend*(.26+.74*uv.y),float(5+part)))
			st.set_color(col*(.61+.39*uv.y))
			st.set_normal((n*.69+U*.61+across.normalized()*(x-.5)*.53).normalized())
			st.add_vertex(p)

func crown(at: Vector3,ext: Vector3,col: Color,flowering := false) -> void:
	var shrub := at.y<.85
	for j in (12 if shrub else 16):
		var d := spin(j*2.4)
		var h := rng.randf_range(-.35,.93)
		var tilt := Vector3(-d.z,rng.randf_range(-.81,.81),d.x).normalized()
		var stem := at+U*ext.y*(h*.32-.25)+d*ext*.07
		var axis := (d*sqrt(1.-h*h)+U*h)*ext*rng.randf_range(1.03,1.47)
		var tone := col*rng.randf_range(.94,1.29)*(.96+h*.13)
		spray(stem,axis,tilt*ext.x*1.12,tone,3 if flowering and j%3!=0 else 0,.12)

# Two hundred triangles for the trees rooted across the moat. Whole boughs
# and the trunk carry the silhouette without modelling each twig.
func distant_fir() -> void:
	limb(-U*.36,U*3.42,.19,.022,tint("634936"),6)
	for j in 6:
		var t:=j/6.
		var r:=1.27*(1.-.82*t)
		for k in 8:
			var axis:=spin((k+j*.61+rng.randf_range(-.12,.12))*PI*.25)
			var spread:=Vector3(-axis.z,.12,axis.x)
			var p:=U*(.93+t*3.18+rng.randf_range(-.19,.12))
			var hue:=tint("568271")*(.61+t*.49)*rng.randf_range(.74,1.14)
			spray(p,axis*r+U*(.73*t-.31),spread*r*1.21,hue,1,.063)
	spray(U*3.58,U*.65,X*.43,tint("60876a"),1,.073)

func tree(key: String) -> void:
	var winter:=key=="snowpine"
	var pine := key in ["spruce","snowpine","cypress"]
	var wood := tint("604332")
	var col := tint({"olive":"97a362","lime":"acbd6c","autumn":"bf6927","pink":"db9791","cedar":"719961","cypress":"608259","snowpine":"486463","spruce":"537e6b","bare":"a26e50","shade":"644368"}.get(key,"488344"))
	var bend := spin(rng.randf()*TAU)*(.055 if pine else .22)
	for i in 6:
		limb(spin(i*TAU/6.)*.42,U*.53,.05,.115,wood,5)
	var fork := U*1.13+bend
	limb(Vector3.ZERO,fork,.175,.129,wood,9)
	limb(fork,U*(3.6 if pine else 2.85)+bend*.56,.136,.018,wood)
	if pine:
		for ring in 9:
			var f := ring/9.0
			var extent := (.63 if key=="cypress" else 1.09)*(1.-.8*f)
			for i in 11:
				var d := spin((i+f*5.)*TAU/11.+(.19*sin(i*2.3+ring*8.11) if winter else 0.))
				var left := Vector3(-d.z,0,d.x)
				var o := U*(.97+f*2.76)+bend
				var tip := o+d*extent*rng.randf_range(.81,1.19)-U*rng.randf_range(.07,.37)
				var tone := col*rng.randf_range(.53,1.26)
				var end := tip+U*(.21+f*.28)
				if key=="cypress":
					end.y+=.38
				if winter:
					# The oldest boughs bend low under the snow.
					end.y-=extent*(.18+.11*cos(i*1.81+ring))
					end+=d*(.078*sin(i*2.1+ring*1.92))
				var spray_color := tint("bcd3df") if winter and (ring%2==0 or i%3!=0) else tone
				var width:=.78 if winter else .83
				spray(o,end-o,(left+U*rng.randf_range(-.42,.42))*extent*width,spray_color,1,.096)
				if i%2==0:
					limb(o,tip,.026,.008,wood,4)
		spray(U*3.33+bend,U*.56,X*.34,col,1,.12)
		return
	for j in 8:
		var d := spin(j*2.4)
		var center := fork+d*rng.randf_range(.74,1.14)*(1.-j*.097)+U*(.66+j*.198)
		var elbow := fork.lerp(center,.49)+d*.21
		limb(fork,elbow,.082,.053,wood)
		limb(elbow,center,.056,.021,wood,5)
		for i in 3:
			limb(center.lerp(elbow,.59),center+spin(j+i*1.75)*.45+U*rng.randf_range(.08,.54),.032,.009,wood,4)
		if key!="bare":
			crown(center,Vector3(.79,.61,.77)*rng.randf_range(.73,1.15),col*rng.randf_range(.75,1.27),key=="pink")

# One mineral family per mine district. The light uses the same palette as
# its mesh, but keeps the existing distance fade and a single emitter per fan.
const GEODES := {
	"crystals":["449cb9","79cfbd","72d0ee"],
	"amethyst":["8273be","cb88b3","be98ef"],
	"citrine":["cb7844","d7ad63","ffba79"]
}

# UV2 runs across one facet and along its growth axis. Keep separate normals
# on each face so the narrow inclusions meet a clean edge from any angle.
func mineral_face(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tip: Vector3,col: Color) -> void:
	var n := (b-a).cross(c-a).normalized()
	var end := (tip-b).cross(c-b).normalized()
	var points := [a,b,c,d,tip]
	const COORDS = [Vector2.ZERO,Vector2(0,.76),Vector2(1,.76),Vector2.RIGHT,Vector2(.44,1)]
	st.set_uv(Vector2(0,14))
	st.set_normal(n)
	st.set_color(col)
	for i in [0,2,1,0,3,2]:
		st.set_uv2(COORDS[i])
		st.add_vertex(points[i])
	st.set_normal(end)
	for i in [1,2,4]:
		st.set_uv2(COORDS[i])
		st.add_vertex(points[i])

func mineral(base: Vector3,axis: Vector3,height: float,radius: float,col: Color) -> void:
	var x := axis.cross(Z).normalized()
	var z := x.cross(axis)
	var top := base+axis*height
	var tip := top+(x*.35-z*.42+axis*1.26)*radius
	var points: Array[Vector3]=[]
	for k in 6:
		var angle := (k+rng.randf_range(-.096,.096))*TAU/6.
		points.append((x*cos(angle)+z*sin(angle)*.78)*radius*rng.randf_range(.89,1.08))
	for k in 6:
		var p := points[k]
		var q := points[(k+1)%6]
		var b := top+p-axis*p.dot(x)*.72
		var c := top+q-axis*q.dot(x)*.72
		mineral_face(base+p,b,c,base+q,tip,col*rng.randf_range(.6,1.17))

func geode(key: String) -> void:
	var tones: Array=GEODES[key]
	var core := tint(tones[0])
	var outer := tint(tones[1])
	stone(Vector3.ZERO,Vector3(.396,.21,.365),tint("434253"))
	mineral(Vector3.ZERO,(U+spin(rng.randf()*TAU)*.23).normalized(),1.063,.18,core)
	for j in 7:
		var radial := spin(j*2.4)
		var base := radial*rng.randf_range(.165,.258)
		var axis := (U+radial*rng.randf_range(.36,1.05)).normalized()
		var h := rng.randf_range(.34,.79)
		var tone := core.lerp(outer,rng.randf())
		mineral(base,axis,h,h*rng.randf_range(.154,.207),tone)
		stone(radial*.36,Vector3(.165,.195,.23)*rng.randf_range(.71,1.13),tint("565052"))
		var offset := spin(j*2.4+.53)
		mineral(offset*.35,(U+offset*.93).normalized(),rng.randf_range(.18,.34),.052,outer)

func reef() -> void:
	var red := tint("c95c48")
	var pale := tint("ffad88")
	for side: float in [-1.,1.]:
		var p := Vector3.ZERO
		for n in 4:
			var tip := p+U*.23+X*side*(.16-.03*n)+Z*rng.randf_range(-.15,.15)
			limb(p,tip,.061-n*.012,.05-n*.012,red,5,1)
			for sign_: float in [-1.,1.]:
				var stem := tip+U*.12+X*sign_*.12+Z*rng.randf_range(-.08,.08)
				limb(tip,stem,.036,.024,red.lerp(pale,.24*n),4,1)
				limb(stem,stem+U*rng.randf_range(.08,.24),.024,.013,pale,4,1)
			p=tip

func lilies() -> void:
	for i in 5:
		var pad := spin(i*2.4)*.31+U*(i*.006+.02)
		var tone := tint("68a84b")*rng.randf_range(.55,1.21)
		var radius := rng.randf_range(.145,.27)
		for k in 13:
			var a := spin(i+k*.44)
			var b := spin(i+(k+1)*.44)
			tri(pad,pad+b*radius+U*.02,pad+a*radius+U*.02,tone,1)
		if i%2==0:
			for j in 11:
				var d := spin(j*2.4)
				var left := spin(j*2.4+PI*.5)*.035
				var top := pad+d*(.14-.006*j)+U*(.077+.008*j)
				var mid := pad.lerp(top,.54)
				face(pad,mid+left,top,mid-left,tint("ffafbd" if j<6 else "fbeedc"),1)
			limb(pad,pad+U*.104,.032,.021,tint("f5bd57"),6,1)

# A low bronze socket replaces the rubble around each tower trigger.
# The actual active crystal stays on its assigned cell in the region scene.
func socket() -> void:
	var gold:=tint("d5a85f")
	var slate:=tint("353741")
	for j in 16:
		var a:=spin(j*TAU/16.)
		var b:=spin((j+1)*TAU/16.)
		var inner:=U*.034
		var top:=U*.061
		var outer:=U*.022
		tri(inner,inner+b*.49,inner+a*.49,slate)
		face(inner+a*.49,inner+b*.49,top+b*.56,top+a*.56,gold,3)
		face(top+a*.56,top+b*.56,top+b*.72,top+a*.72,slate if j%4 else gold,3)
		face(top+a*.72,top+b*.72,outer+b*.79,outer+a*.79,gold*.76,3)
		face(outer+a*.79,outer+b*.79,b*.83,a*.83,slate)
		if j%4==0:
			tri(top+a*.565,inner+a*.194,top+b*.565,gold,3)

func build(key: String) -> Mesh:
	if meshes.has(key):
		return meshes[key]
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed=key.hash()
	match key:
		"far_fir": distant_fir()
		"socket": socket()
		_ when key in GEODES: geode(key)
		"coral_fan": reef()
		"lilies": lilies()
		"turf","short","wheat","fern","rush","frost","moor","straw","coral": meadow(key)
		"poppy","sun","wild","heather","glow","orchid": blossom(key)
		"pebble","slate","snowcap","basalt","shell","rubble":
			var color := tint({"basalt":"53494d","shell":"6f827e","slate":"697382","snowcap":"89949f","rubble":"8c7965"}.get(key,"968368"))
			for j in (6 if key=="pebble" else 3):
				var s := rng.randf_range(.27,.8) if key!="pebble" else rng.randf_range(.058,.139)
				stone(spin(j*2.4)*s*.65,Vector3(s,s*rng.randf_range(.43,1.16),s*.86),color,key=="snowcap")
		"bush","gorse","berry":
			crown(U*.34,Vector3(.6,.41,.55),tint({"bush":"527f36","gorse":"b48e41","berry":"894767"}[key]),key=="berry" or key=="gorse")
		_: tree(key)
	st.index()
	meshes[key] = st.commit()
	return meshes[key]
