extends "res://assets/relief.gd"
## Architectural fragments in the sealed north wall. Only flush inlays reach
## the fighting floor. Each section shares the garden material in one draw.
const STATIONS:=[Vector2i(20,27),Vector2i(21,43),Vector2i(32,20),Vector2i(35,44),Vector2i(45,22),Vector2i(49,44),Vector2i(58,20),Vector2i(61,44),Vector2i(73,20),Vector2i(75,43)]
const LAMPS:=["ffb450","62ceff","ff5514"]
const COLORS:={
	"桥卫":"d3462b","甲兵":"d09d45","旗官":"b42f3f","浮卫":"40bfc4",
	"双卫":"669ef0","镜术士":"ae78eb","石卫":"65dcc9","石灵":"81dcf8",
	"风弓":"58d4c0","廊弓":"cf8e39","投手":"d55b39",
	"炉卫":"fc6325","塔心魔像":"ffbf39","岩灵":"ff824f",
}
var stone_:=tint("a19a91")
var bronze:=tint("c59a5d")
var dark:=tint("4e4650")
var lamp:Color

static func build_field(field:Node3D,garden) -> void:
	for region in 3:
		var instance:=MeshInstance3D.new()
		instance.name="Delphi"+str(region)
		var origin:=Vector3([21.5,49.5,75.5][region],0,-48.54 if region==2 else -47.55)
		instance.mesh=new().district(region,origin)
		instance.material_override=garden.mat
		instance.position=origin
		field.add_child(instance)
		var glow:=OmniLight3D.new()
		glow.position=Vector3(0,2.7,1.25)
		glow.light_color=Color(LAMPS[region])
		glow.light_energy=[1.8,2.7,4.][region]
		glow.omni_range=7.5
		glow.distance_fade_enabled=true
		glow.distance_fade_begin=25.
		glow.distance_fade_length=8.
		instance.add_child(glow)

func district(region:int,origin:Vector3) -> Mesh:
	var key:="delphi_"+str(region)
	if meshes.has(key):
		return meshes[key]
	rng.seed=13+region
	lamp=tint(LAMPS[region])*.58
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# End columns, truncated shafts and broken voussoirs vary by district.
	for side:int in [-1,1]:
		for i in 3:
			var base:=X*side*(7.4+i*3.05)
			var height:=rng.randf_range(1.95,4.1)
			pillar(base,height,.69)
			if i==0 or (i==2 and side<0):
				finial(base+U*height,.82)
		pillar(X*side*3.25,3.9,.92)
		finial(X*side*3.25+U*3.9,1.03)
	arch(Vector3(0,3.44,0),3.25,region==0)
	match region:
		0:
			for i in 8:
				var p:=Vector3((i-3.5)*.69,1.26,.2)
				block(p,Vector3(.65,.57+rng.randf()*.84,.97),stone_*rng.randf_range(.7,1.1))
			for side:int in [-1,1]:
				pillar(Vector3(side*1.89,0,.71),2.47,.63)
				finial(Vector3(side*1.89,2.47,.71),.75)
		1:
			var eye:=U*3.76+Z*.48
			for radius in [1.23,1.8,2.02]:
				wheel(eye,radius,bronze,.063)
			for j in 12:
				var ray:=X*cos(TAU*j/12.)+U*sin(TAU*j/12.)
				limb(eye+ray*1.26,eye+ray*1.97,.058,.12,bronze,6,3)
				limb(eye+ray*2.,eye+ray*2.43,.14,.009,lamp,6,4)
			limb(eye-U*1.11,eye,.01,.49,lamp,6,4)
			limb(eye,eye+U*1.11,.49,.01,lamp,6,4)
			for i in 4:
				block(Vector3(0,.62+i*.27,0),Vector3(5.6-.51*i,.29,2.-i*.22),stone_)
		2:
			furnace()
	for cell in STATIONS:
		var district_id:=0 if cell.x<34 else (1 if cell.x<67 else 2)
		if district_id==region:
			var pos:=Vector3(cell.x+.5,0,-cell.y-.5)-origin
			mosaic(pos,region+3)
	st.index()
	meshes[key]=st.commit()
	return meshes[key]

func pillar(at:Vector3,height:float,r:float) -> void:
	block(at+U*.61,Vector3(1.72*r,1.22,1.72*r),dark)
	block(at+U*1.22,Vector3(1.84*r,.18,1.84*r),stone_)
	limb(at+U*1.3,at+U*(height-.32),r*.78,r*.63,stone_,12,0)
	for j in 12:
		var dir:=spin(TAU*j/12.)
		limb(at+U*1.3+dir*r*.75,at+U*(height-.31)+dir*r*.61,r*.093,r*.075,stone_*1.18,5,0)
	for h in [1.35,height-.48,height-.33]:
		limb(at+U*h,at+U*(h+.1),r*.85,r*.84,bronze,12,3)
	block(at+U*(height-.12),Vector3(1.64*r,.24,1.64*r),stone_)
	block(at+U*height,Vector3(1.8*r,.065,1.8*r),bronze,3)

func finial(at:Vector3,s:float) -> void:
	limb(at,at+U*.33*s,.29*s,.59*s,bronze,12,3)
	limb(at+U*.33*s,at+U*.52*s,.53*s,.3*s,lamp,9,4)
	for j in 6:
		var dir:=spin(j*TAU/6.)
		limb(at+dir*.43*s+U*.33*s,at+dir*.45*s+U*1.04*s,.094*s,.01,bronze,5,3)
	limb(at+U*.48*s,at+U*1.39*s,.32*s,.02,lamp,7,4)

func arch(at:Vector3,r:float,broken:bool) -> void:
	for i in 27:
		if broken and i in range(6,18):
			continue
		var a:=PI*(i+.014)/27.
		var b:=PI*(i+.986)/27.
		var left:=X*cos(a)+U*sin(a)
		var right:=X*cos(b)+U*sin(b)
		var outer:=r+(.58 if i%3==1 else .45)
		var front:=at+Z*(.49 if i%3==1 else .41)
		var inner:=r-.26
		var p:=front+left*inner
		var q:=front+right*inner
		var s:=front+left*outer
		var t:=front+right*outer
		var depth:=Z*.89
		var tone:=stone_*rng.randf_range(.75,1.24)
		face(p,s,t,q,tone)
		face(t,s,s-depth,t-depth,tone)
		face(p,q,q-depth,p-depth,dark)
		face(s,p,p-depth,s-depth,tone*.68)
		face(q,t,t-depth,q-depth,tone*.68)
		face(q-depth,t-depth,s-depth,p-depth,tone*.63)
		for radius in [r-.19,r+.38]:
			face(front+Z*.01+left*radius,front+Z*.01+left*(radius+.046),front+Z*.01+right*(radius+.046),front+Z*.01+right*radius,bronze,3)
		if i%3==1:
			limb(front+left*(r+.07),front+right*(r+.07),.069,.069,lamp,6,4)

func wheel(at:Vector3,r:float,col:Color,width:float) -> void:
	for i in 40:
		var a:=TAU*i/40.
		var b:=TAU*(i+1)/40.
		limb(at+(X*cos(a)+U*sin(a))*r,at+(X*cos(b)+U*sin(b))*r,width,width,col,5,3)

func furnace() -> void:
	for j in 10:
		var h:=.42*j
		limb(U*h,U*(h+.405),2.22-.045*j,2.19-.045*j,dark if j%2 else stone_,16,0)
		limb(U*(h+.405),U*(h+.42),2.13-.045*j,2.13-.045*j,bronze,16,3)
	limb(U*4.2,U*5.52,1.83,.88,dark,16,3)
	for h in [4.22,5.52,5.91]:
		limb(U*h,U*(h+.24),1.96 if h<5 else 1.,1.96 if h<5 else .99,bronze,16,3)
	limb(U*5.61,U*6.07,.85,.85,lamp,16,4)
	# Firebox and cast-iron grate. The opening faces the playable terrace.
	var mouth:=Vector3(0,2.56,2.1)
	wheel(mouth,1.28,bronze,.18)
	limb(mouth-Z*.24,mouth+Z*.13,1.31,1.19,tint("f68c2b")*.67,16,4)
	for i in range(-3,4):
		var half:=sqrt(1.42-i*i*.093)
		var p:=mouth+X*i*.305+Z*.16
		limb(p-U*half,p+U*half,.062,.062,dark,7,3)
	for side:int in [-1,1]:
		var p:=X*side*2.48+Z*.61
		limb(p,p+U*3.63,.37,.3,bronze,9,3)
		limb(p+U*3.63,U*4.68+Z*.61+X*side,.3,.32,bronze,9,3)

func mosaic(at:Vector3,points:int) -> void:
	var p:=at+U*.019
	for i in 48:
		var left:=spin(TAU*i/48.)
		var right:=spin(TAU*(i+1)/48.)
		var col:=dark if i%2 else dark*.81
		face(p+left*2.09,p+right*2.09,p+right*2.45,p+left*2.45,col)
		for r in [1.88,2.09,2.42]:
			face(p+left*r,p+right*r,p+right*(r+.046),p+left*(r+.046),bronze,3)
		if i%3==0:
			tri(p+left*2.13,p+right*2.13,p+spin(TAU*(i+.5)/48.)*2.37,bronze*.78,3)
	for i in points*2:
		var ray:=spin(TAU*i/(points*2))
		var edge:=ray.cross(U)*.17
		var tip:=p+ray*(1.86 if i%2==0 else 1.39)
		tri(p+ray*.34,p+ray*.84+edge,tip,bronze,3)
		tri(p+ray*.34,tip,p+ray*.84-edge,dark,3)

# Only override resources on this instance. A golem in a different region
# must keep its original green mineral, body size and collision shape.
static func dress(actor:Node3D,enemy:String) -> void:
	if actor.has_meta("delphi_variant") or not COLORS.has(enemy):
		return
	actor.set_meta("delphi_variant",enemy)
	var hue:=Color(COLORS[enemy])
	var model:=actor.get_child(0) as Node3D
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh:
			continue
		for slot in mesh.mesh.get_surface_count():
			var mat:=mesh.get_active_material(slot) as StandardMaterial3D
			if not mat or mat.resource_name not in ["jade","ember","amber","silk","gold","metal","steel"]:
				continue
			var part:=mat.duplicate() as StandardMaterial3D
			if mat.resource_name in ["jade","ember","amber"]:
				part.albedo_color=hue
				part.emission_enabled=true
				part.emission=hue
				part.emission_energy_multiplier=.69 if enemy=="塔心魔像" else .46
			elif mat.resource_name=="silk":
				part.albedo_color=hue
			else:
				part.albedo_color=hue.lerp(Color("fff2d4"),.36)
				part.metallic=.64
				part.roughness=.39
			mesh.set_surface_override_material(slot,part)
	if enemy=="塔心魔像":
		model.scale*=1.31
		var size:Vector2=actor.get_meta("body_size",Vector2(2.15,.68))
		actor.set_meta("body_size",size*1.31)
