extends RefCounted
## Head jewellery follows the existing hairline, hat or head wrap. Dimensions
## are relative to the head pivot, shared by the three finishes of each fit.
const SETTING={
	"paladin":Vector3(0,.13,.118),
	"swordswoman":Vector3(0,.128,.119),
	"wizard":Vector3(-.007,.22,.137),
	"moon":Vector3(0,.178,.127),
	"archer":Vector3(0,.144,.133),
	"assassin":Vector3(.065,.177,.134),
}
static var cache: Dictionary={}
var surfaces: Array[SurfaceTool]=[SurfaceTool.new(),SurfaceTool.new()]

static func mesh(fit: String,style: int) -> ArrayMesh:
	var id:=StringName(fit+str(style))
	if not cache.has(id):
		cache[id]=new().build(fit,style)
	return cache[id]

# A series of faceted ovals. Turn the local frame with the path so the
# decorative ridge faces out even where a band wraps around the temple.
func strip(tone: int,path: Array,normal: Vector3) -> void:
	var surface:=surfaces[tone]
	var previous:=PackedVector3Array()
	var front:=normal.normalized()
	const SIDES=6
	for i in path.size():
		var pos: Vector3=path[i][0]
		var radius: float=path[i][1]
		var depth: float=path[i][2]
		var tangent: Vector3=(path[mini(i+1,path.size()-1)][0]-path[maxi(0,i-1)][0]).normalized()
		var across:=tangent.cross(front).normalized()
		front=across.cross(tangent).normalized()
		var ring:=PackedVector3Array()
		for j in SIDES:
			var a:=j*TAU/SIDES
			ring.append(pos+across*radius*sin(a)+front*depth*cos(a))
		if i>0:
			for j in SIDES:
				var k: int=(j+1)%SIDES
				var n:=(previous[k]-previous[j]).cross(ring[j]-previous[j]).normalized()
				var light:=.76+.22*maxf(0.,front.dot(n))
				for point in [previous[j],ring[j],previous[k],previous[k],ring[j],ring[k]]:
					surface.set_color(Color(light,light,light))
					surface.set_normal(n)
					surface.add_vertex(point)
		previous=ring

func leaf(p: Vector3,q: Vector3,width: float,normal:=Vector3.BACK) -> void:
	var middle:=p.lerp(q,.46)
	strip(0,[[p,width*.24,.003],[middle,width,.006],[q,.0007,.001]],normal)
	strip(1,[[p+normal*.003,.002,.002],[middle+normal*.006,width*.26,.003],
			[q+normal*.001,.0006,.0007]],normal)

func frame(o: Vector3,compact: bool) -> void:
	var w:=.019 if compact else .026
	var h:=.022 if compact else .03
	var r:=o-Vector3.BACK*.005
	strip(1,[[r-Vector3.UP*h,.001,.001],[r,w,.012],[r+Vector3.UP*h,.001,.001]],Vector3.BACK)
	strip(0,[[o-Vector3.UP*h*.85,.001,.001],[o,w*.8,.011],[o+Vector3.UP*h*.85,.001,.001]],Vector3.BACK)

func circlet(fit: String,o: Vector3,style: int) -> void:
	var elf:=fit=="archer"
	var light:=fit=="swordswoman"
	var y:=o.y
	for s in [-1.,1.]:
		var band: Array=[]
		var trim: Array=[]
		for i in 11:
			var t:=i*.1
			var a:=t*(1.02 if elf else 2.09)
			var w:=.096 if elf else .121
			w*=1.-.29*smoothstep(.74,1.,t)
			var height:=y+sin(t*PI)*(.016 if light else .008)+.014*t
			var reach:=o.z+.005*sin(2.9*t)
			if elf:
				reach-=.004*smoothstep(0.,.17,t)
			var p:=Vector3(w*sin(a)*s,height,reach*cos(a))
			band.append([p,.008 if light else .011,.005])
			trim.append([p+Vector3(s*.004*sin(a),-.007,.005*cos(a)),.003,.002])
		strip(0,band,Vector3.BACK)
		strip(1,trim,Vector3.BACK)
		var pin: Vector3=band[6][0]
		var tip:=pin+Vector3(.035*s,.04,-.047)
		if elf:
			pin+=Vector3(s*.003,-.007,-.011)
			tip=pin+Vector3(.052*s,.061,-.053)
		if light:
			pin=band[5][0]
			tip=pin+Vector3(.019*s,.054,-.048)
		var normal:=Vector3(s*.65,0,1.).normalized()
		leaf(pin,tip,.013,normal)
		if style!=3:
			leaf(pin+Vector3.UP*.006,tip+Vector3(-s*.017,.01,.016),.009,normal)
		if not elf:
			var first:=o+Vector3(s*.012,.012,.002)
			var end: Vector3=band[5][0]
			strip(1,[[first,.003,.002],[o+Vector3(s*.042,.029,0),.006,.003],
					[end+Vector3.BACK*.003,.001,.001]],Vector3.BACK)

func hat(o: Vector3,style: int) -> void:
	for s in [-1.,1.]:
		var ribbon: Array=[]
		for i in 19:
			var a:=i*PI/18.
			var p:=Vector3(-.005+.136*s*sin(a),.22+.006*sin(a*3.),-.008+.142*cos(a))
			ribbon.append([p,.008,.004])
		strip(0,ribbon,Vector3.BACK)
		leaf(o+Vector3(s*.012,0,0),o+Vector3(.061*s,.019,-.009),.011)
		if style!=3:
			leaf(o+Vector3(s*.008,.009,-.003),o+Vector3(.036*s,.054,-.017),.01)
	strip(1,[[o,.008,.009],[o+Vector3(0,.033,-.004),.01,.006],[o+Vector3(-.005,.076,-.027),.001,.001]],Vector3.BACK)

func crest(fit: String,o: Vector3,style: int) -> void:
	if fit=="assassin":
		strip(1,[[o,.006,.005],[Vector3(.015,.16,.135),.004,.004],
			[Vector3(-.047,.151,.128),.004,.003],[Vector3(-.085,.149,.102),.003,.003],
			[Vector3(-.113,.152,.058),.003,.003],[Vector3(-.12,.152,.026),.001,.002]],Vector3.BACK)
		leaf(o-Vector3.BACK*.005,Vector3(.129,.249,.039),.021)
		leaf(o-Vector3.BACK*.004,Vector3(.142,.216,.064),.012)
		if style!=3:
			leaf(o+Vector3(0,.006,-.006),Vector3(.094,.264,.061),.013)
		return
	# The high crescent is part of the priest's own silhouette.
	for s in [-1.,1.]:
		var base:=o+Vector3(s*.014,-.006,-.005)
		strip(1,[[base,.005,.005],[Vector3(.034*s,.138,.115),.006,.004],
			[Vector3(.065*s,.149,.089),.002,.003]],Vector3.BACK)
		leaf(base,Vector3(.073*s,.191,.077),.012)
		if style!=3:
			leaf(base,Vector3(.048*s,.211,.079),.01)

func build(fit: String,style: int) -> ArrayMesh:
	var o: Vector3=SETTING[fit]
	for surface in surfaces:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match fit:
		"wizard": hat(o,style)
		"moon","assassin": crest(fit,o,style)
		_: circlet(fit,o,style)
	frame(o,fit in ["swordswoman","archer"])
	var built:=ArrayMesh.new()
	for surface in surfaces:
		surface.index()
		surface.commit(built)
	return built
