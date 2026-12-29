extends "res://sculpt.gd"
## Blackthorn Keep. Coordinates also define the walkable courtyard.
const STONE:=Color("535457")
const LIGHT:=Color("777571")
const TRIM:=Color("766142")
const DARK:=Color("272429")
const BRONZE:=Color("65442e")
const GOLD:=Color("b88e54")
const WOOD:=Color("61412c")
const IRON_FITTING:=Color("373639")
const RED:=Color("721d23")
const LEAF:=Color("4b573d")
var fires := []
var obstacles := []
const Spring=preload("res://spring.gd")
var spring:=Spring.new()
var meadow:MeshInstance3D
var canopy:MeshInstance3D

func waterline(x:float) -> float:
	return (.96+.105*pow(maxf(0.,6.75-x),2)+.30*sin(1.64*x-1.)
		+.097*cos(3.1*x)+.12*pow(maxf(0.,x-9.),2))

func clear(x:float,z:float) -> bool:
	if abs(x)>10.6 or z < -7.1 or z>7.6 or z>waterline(x)-0.48: return false
	for ob in obstacles:
		if Vector2(x,z).distance_squared_to(Vector2(ob.x,ob.y))<ob.z*ob.z:
			return false
	return true

func build(root:Node3D):
	rng.seed=1712
	ground()
	paving()
	bake(root,"Court and path")
	fortress()
	camp()
	wagon()
	bake(root,"Gate, forge and masonry")
	autumn()
	canopy=wind_mesh(root,"Oak boughs",2)
	foliage(root)
	bake(root,"Thornwood")
	spring.weathered(surface.get_shader_parameter("detail"),false)
	meadow.layers|=Spring.REFLECTION_LAYER
	canopy.layers|=Spring.REFLECTION_LAYER
	spring.build(root,waterline,surface.get_shader_parameter("detail"))
	obstacles.append(Vector3(spring.lantern_light.position.x,spring.lantern_light.position.z,.481))

func wind_mesh(root:Node3D,label:String,kind:int) -> MeshInstance3D:
	var material:ShaderMaterial=surface.duplicate()
	material.set_shader_parameter("wind_kind",kind)
	var node:=bake(root,label,material)
	node.extra_cull_margin=.46
	return node

func ground():
	# Triangulated meadow and a low ledge along the spring.
	box(Vector3(0,-1.28,0),Vector3(70,1,70),Color("184354"))
	for i in range(-96,96):
		var x:=i*.25
		var z0:float=minf(waterline(x),20)
		var z1:float=minf(waterline(x+.25),20)
		var a:=Vector3(x,0,z0)
		var b:=Vector3(x+.25,0,z1)
		quad(a,b,b-Y,a-Y,Color("594d42"))
		for j in 52:
			var p:=a-Z*j
			var q:=b-Z*j
			var shade:=0.10*sin(x*1.2+p.z)+0.07*sin(p.z*2-x*0.5)+0.36*sin(x*0.6-p.z*0.25)
			var grass:=Color("37362c").lerp(Color("435037"),shade+0.36)
			tri(p-Z,q-Z,p,grass*rand(0.96,1.04))
			tri(q-Z,q,p,grass*rand(0.96,1.04))
		if x>-.8 and x<15:
			var r:=rand(.11,.32)
			var rock:=a+Z*rand(-.126,.179)-Y*.117
			gem(rock,Vector3(r*1.49,rand(.128,.274),r),pick([STONE,Color("454339"),Color("383839")]),8,4,.174)

# Stagger the joints and vary the stone lengths. Dirt shows through missing setts.
func paving():
	rng.seed=974
	for j in range(-24,23):
		var z:=.438*j
		var x:=rand(-15.,-14.)
		while x<14.:
			var length:=rand(.36,.94)
			var width:=rand(.352,.448)
			var p:=Vector3(x,rand(.043,.073),z+rand(-.034,.034))
			x+=length+.023
			if z>waterline(x)-.329: continue
			var edge:=minf(absf(p.x+.09*z)-1.88,absf(z+.274*p.x)-1.466)
			edge=minf(edge,p.length()-4.207)
			if edge>rand(-.41,.618): continue
			if edge>-.26 and rand(0,1)<.309: continue
			# Two shallow wheel tracks through the main approach.
			var rut:=absf(absf(p.x+z*.14)-.926)
			var color:=Color("78716a").lerp(Color("555959"),rand(.04,.96))
			color*=rand(.762,1.079)
			if rut<.187:
				p.y-=.018
				color*=.817
			var low:=[]
			var high:=[]
			var bevel:=rand(.046,.104)
			for i in 4:
				var u:=1. if i in [1,2] else -1.
				var w:=-1. if i<2 else 1.
				var corner:=Vector3(u*(length*.5+rand(-.012,.014)),0,w*(width*.5+rand(-.011,.014)))
				var cuts:=[X*u*bevel,Z*w*bevel]
				if i%2==0: cuts.reverse()
				for cut in cuts:
					var vtx:Vector3=corner-cut*rand(.51,1.421)
					low.append(p+vtx-Y*.065)
					high.append(p+vtx*.943)
			band(low,high,color*.618)
			disk(p,high,color)
	for i in 1300:
		var p:=Vector3(rand(-12,12),0,rand(-8,8))
		if p.z>waterline(p.x) or p.length()<3.43: continue
		var size:=rand(.028,.123)
		gem(p,Vector3(size*1.61,size*.83,size),pick([STONE,WOOD,DARK,LIGHT]),5,2)

func polar(r:float,a:float,h:float) -> Vector3:
	return Vector3(cos(a)*r,h,sin(a)*r)

func column(p:Vector3,h:float):
	obstacles.append(Vector3(p.x,p.z,.88))
	box(p+Y*.177,Vector3(1.47,.354,1.47),STONE)
	box(p+Y*.412,Vector3(1.255,.162,1.255),LIGHT)
	for j in int((h-.42)/.46):
		var block:=p+Y*(.696+j*.46)
		box(block,Vector3(1.076,.448,1.076),STONE*rand(.81,1.),rand(-.035,.035))
		for d in [-1,1]:
			cone(block+Vector3(d*.461,-.224,.465),.172,.156,.448,LIGHT*.77,7)
	for i in 2:
		box(p+Y*(h-.281+i*.15),Vector3(1.28+i*.105,.146,1.28+i*.105),LIGHT*(.79+i*.08))
	for side in [-1,1]:
		for back in [-1,1]:
			var corner:=p+Vector3(.55*side,h-.027,.55*back)
			cone(corner,.155,.096,.33,STONE,5)
			cone(corner+Y*.319,.123,.003,.416,DARK,5)
	cone(p+Y*(h-.11),.49,.381,.49,STONE,8)
	cone(p+Y*(h+.32),.437,.009,1.112,DARK,6)

func banner(p:Vector3):
	rod(p-X*.889,p+X*.889,.04,.04,BRONZE)
	for d in [-1,1]: gem(p+X*d*.896,Vector3.ONE*.084,GOLD)
	for j in 24:
		var x:float=(j-12)*.048
		var h:=2.8-absf(x)*1.08-rand(.01,.156)
		var col:=RED*(.92+.23*sin(j*.702))
		if j in [1,22]: col=TRIM
		var q:=p+Vector3(x,0,.079*sin(j*.702))
		var b:=p+Vector3(x+.048,0,.079*sin((j+1)*.702))
		quad(q-Y*h+Z*.08,b-Y*h+Z*.08,b,q,col)
		rod(q+Z*.021-Y*.16,b+Z*.021-Y*.16,.012,.012,TRIM,4)
	stag(p-Y*1.52+Z*.164,.973,Color("e1c995"))
	for d in [-1,1]:
		rod(p+Vector3(.418*d,-.36,.11),p+Vector3(.418*d,-1.98,.11),.012,.012,GOLD,4)

func fire(p:Vector3):
	cone(p,.328,.276,.168,DARK,8)
	cone(p+Y*.167,.242,.156,.241,BRONZE,8)
	cone(p+Y*.361,.167,.126,.553,DARK,8)
	cone(p+Y*.783,.21,.21,.087,GOLD,8)
	cone(p+Y*.9,.188,.451,.314,DARK,10)
	cone(p+Y*1.148,.468,.468,.065,BRONZE,10)
	for i in 10:
		var a:=i*TAU/10
		rod(p+polar(.215,a,.893),p+polar(.477,a,1.511),.047,.012,DARK)
		rod(p+polar(.472,a,1.207),p+polar(.413,a,1.229),.037,.038,GOLD)
	fires.append(p+Y*1.216)
	obstacles.append(Vector3(p.x,p.z,.49))

func fortress():
	for j in 6:
		for k in range(-4,4):
			var p:=Vector3((k+.5)*.991,.11*j,-6.05-.52*j)
			box(p,Vector3(.98,.2,1.14),STONE*rand(.88,1.14))
			box(p+Vector3(0,.034,.57),Vector3(.978,.081,.063),LIGHT*.79)
	box(Vector3(0,.25,-10),Vector3(8,.8,3),STONE)
	for d in [-1,1]:
		column(Vector3(d*2.783,.441,-7.95),5.15)
		column(Vector3(d*4.85,0,-6.9),2.41 if d==1 else 1.32)
		fire(Vector3(3.82*d,.14,-5.53))
		banner(Vector3(2.76*d,3.726,-7.086))
		for i in 7:
			var x:float=(3.95+i*1.132)*d
			for j in 5:
				box(Vector3(x,j*.474,-8.93),Vector3(1.112,.463,.925),STONE*rand(.68,.97))
			box(Vector3(x,2.29,-8.93),Vector3(1.126,.16,1.121),LIGHT*.74)
			box(Vector3(x,2.671,-8.93),Vector3(.764,.626,.89),STONE)
	# An open iron gate. Behind the portcullis the causeway vanishes into fog.
	for i in range(-10,11):
		var x:=i*.2
		var h:=.7+absf(x)*.428
		rod(Vector3(x,.634,-8.46),Vector3(x,h+4.6,-8.46),.048,.045,DARK)
		rod(Vector3(x,h,-8.454),Vector3(x,h+.27,-8.454),.014,.086,BRONZE,4)
	for j in 4:
		box(Vector3(0,1.68+j*.836,-8.408),Vector3(4.49,.087,.087),BRONZE)
	for i in 19:
		var a:float=PI*(i+.5)/19.
		var arch:=Vector3(cos(a)*2.53,3.1+sin(a)*2.53,-8.193)
		box(arch,Vector3(.979,.404,1.239),STONE*rand(.77,1.04),0,a)
		box(arch+Z*.65,Vector3(.85,.334,.168),LIGHT*.78,0,a)
	for i in 2:
		var p:=Vector3(0,.78,-10.76-i*4.65)
		box(p-Y*.317,Vector3(5,.57,4.71),STONE)
		for d in [-1,1]:
			box(p+X*d*2.65+Y*1.28,Vector3(.61,3.41,4.71),STONE)
	column(Vector3(9.43,0,-6.65),2.041)

func camp():
	var stall:=Vector3(-8.534,0,-3.046)
	obstacles.append(Vector3(stall.x,stall.z,2.21))
	at(stall,.57)
	for i in [-1,1]:
		for j in [-1,1]:
			var foot:=Vector3(i*1.938,0,j*1.102)
			box(foot+Y*1.36,Vector3(.182,2.849,.182),WOOD)
			box(foot+Y*.32,Vector3(.3,.637,.3),STONE)
			rod(foot+Y*1.751,foot+Y*2.621-X*i*.697,.099,.1,WOOD,5)
		box(Vector3(0,2.608,i*1.102),Vector3(4.352,.236,.222),WOOD)
		for j in 9:
			var z:float=i*(1.6-.195*j)
			var height:=2.53+.117*j
			for k in 12:
				var x:float=(k-5.5+(j%2)*.359)*.379
				box(Vector3(x,height,z),Vector3(.374,.142,.348),Color("51463b")*rand(.68,1.24))
	# Split shingles, weathered fascia, sill and timber braces.
	box(Vector3(0,2.451,1.566),Vector3(4.653,.192,.182),WOOD)
	box(Vector3(0,2.356,1.578),Vector3(4.677,.049,.211),BRONZE)
	for d in [-1,1]:
		rod(Vector3(d*1.966,1.552,1.106),Vector3(d*1.96,2.447,1.551),.087,.086,WOOD,6)
		rod(Vector3(d*1.96,1.787,1.137),Vector3(d*1.295,2.432,1.494),.079,.098,WOOD,6)
		for h in [1.78,2.046,2.38]:
			gem(Vector3(d*1.954,h,1.193),Vector3.ONE*.035,IRON_FITTING,6)
	for i in 6:
		box(Vector3(.946,3.671+i*.22,-.38),Vector3(1.014,.21,.832),STONE*rand(.81,1.108))
	box(Vector3(.946,4.962,-.38),Vector3(1.223,.213,.977),STONE)
	for j in 15:
		box(Vector3((j-7)*.281,1.349,-1.104),Vector3(.266,2.742,.136),WOOD*rand(.71,1.06))
	for j in 9:
		box(Vector3(.899,j*.451+.202,-.626),Vector3(1.621,.444,.812),STONE*rand(.71,.948))
	for j in 5:
		box(Vector3(.899,1.458+j*.471,-.114),Vector3(1.538,.452,.522),DARK)
	for d in [-1,1]:
		box(Vector3(.9+.742*d,.719,.213),Vector3(.274,1.478,1.066),STONE)
	box(Vector3(.9,.271,.156),Vector3(1.557,.556,1.242),STONE)
	for j in 8:
		var q:=Vector3(.294+.174*j,.555,.811)
		rod(q,q+Y*.292,.024,.018,DARK)
	rod(Vector3(.18,.696,.811),Vector3(1.63,.696,.811),.027,.027,BRONZE)
	fires.append(pose*Vector3(.903,.689,.576))
	for i in 3:
		box(Vector3(-.981,.447+i*.584,.062),Vector3(1.563,.113,.856),WOOD)
		for j in 7:
			var p:=Vector3(-1.584+j*.21,.509+i*.584,rand(-.19,.36))
			var bottle:Color=pick([Color("1c4241"),Color("5c2725"),BRONZE])
			cone(p,.08,.078,.224,bottle,7)
			cone(p+Y*.224,.042,.037,.11,bottle,7)
			cone(p+Y*.312,.038,.038,.033,GOLD,7)
	at(O)
	for p in [Vector3(-6.8,0,2.4),Vector3(-7.5,0,2.9),Vector3(-5.49,0,-3.6)]:
		for i in 13:
			var a:=i*TAU/13
			rod(p+polar(.271,a,.062),p+polar(.311,a,.936),.079,.081,WOOD*rand(.71,1.24),5)
		cone(p,.296,.302,.954,WOOD)
		for h in [.14,.645,.811]:
			cone(p+Y*h,.395,.395,.059,DARK,13)
		obstacles.append(Vector3(p.x,p.z,.55))
	fire(Vector3(-7.6,0,1.75))
	cone(Vector3(-6.15,0,1.6),.431,.367,.616,WOOD)
	box(Vector3(-6.15,.711,1.6),Vector3(.729,.274,.382),DARK)
	box(Vector3(-6.13,.866,1.6),Vector3(.806,.078,.413),STONE)
	rod(Vector3(-5.799,.803,1.6),Vector3(-5.29,.906,1.6),.136,0,DARK)
	obstacles.append(Vector3(-6.1,1.6,.68))

func wagon():
	# Abandoned supply cart at the edge of the road.
	var center:=Vector3(-4.048,0,5.973)
	obstacles.append(Vector3(center.x,center.z,1.77))
	at(center,.29)
	for i in 8:
		box(Vector3(0,.656,(i-3.5)*.163),Vector3(2.314,.131,.151),WOOD*rand(.7,1.16))
	for d in [-1,1]:
		for i in 3:
			box(Vector3(0,.805+.161*i,.66*d),Vector3(2.418,.141,.072),WOOD*rand(.86,1.23))
		for x in [-1.084,.47,1.09]:
			box(Vector3(x,.889,.717*d),Vector3(.09,.687,.069),Color("352922"))
		rod(Vector3(.7,.617,.481*d),Vector3(2.468,.127,.426*d),.069,.046,WOOD,6)
		for i in 3:
			box(Vector3(-1.13,.799+.161*i,0),Vector3(.098,.133,1.296),WOOD)
		var hub:=Vector3(-.288,.712,d*.843)
		rod(hub-Z*.176,hub+Z*.172,.148,.13,IRON_FITTING,12)
		for j in 20:
			var a:=TAU*j/20.
			var b:=TAU*(j+1)/20.
			var u:=Vector3(cos(a),sin(a),0)
			var w:=Vector3(cos(b),sin(b),0)
			rod(hub+u*.646,hub+w*.646,.071,.071,WOOD,7)
			rod(hub+u*.701,hub+w*.701,.033,.033,IRON_FITTING,6)
			if j%2==0:
				rod(hub,hub+u*.624,.044,.032,Color("905530"))
				gem(hub+u*.647+Z*.068,Vector3.ONE*.018,GOLD,5)
	for i in 4:
		var q:=Vector3(rand(-.69,.648),.982+.137*i,rand(-.26,.22))
		var first:=v.size()
		var size:=Vector3(.441,.329,.344)
		gem(q,size,Color("927757")*rand(.61,1.062),22,13,.032)
		for k in range(first,v.size()):
			n[k]=(pose.basis*((pose.affine_inverse()*v[k]-q)/(size*size))).normalized()
		rod(q+Y*.269,q+Y*.399,.078,.112,TRIM,7)
		rod(q+Y*.326,q+Y*.357,.09,.089,WOOD)
	at(O)

func autumn():
	# Frame the upper corners with the last copper leaves on the oaks.
	for origin in [Vector3(-10.21,3.581,-2.64),Vector3(7.828,3.45,-6.978),Vector3(-6.139,4.68,-6.621)]:
		for k in 12:
			var p:Vector3=origin+polar(rand(.166,1.811),rand(0,TAU),rand(-.781,.512))
			var start:=v.size()
			var joint:Vector3=origin-Y*1.473
			rod(joint,p,.087,.033,WOOD,5)
			for j in 123:
				var q:=p+polar(rand(.11,1.051),rand(0,TAU),rand(-.508,.509))
				var along:=polar(rand(.062,.188),rand(0,TAU),rand(-.142,.116))
				var across:=along.cross(Y)*.642
				var tint:Color=pick([Color("96481e"),Color("a76628"),Color("783516"),Color("805828"),Color("5d4923")])
				tri(q-along,q+across,q+along,tint)
				tri(q-along,q-across-Y*.035,q+along,tint*.741)

			# Store bending weight in alpha only on the foliage mesh.
			for i in range(start,v.size()):
				var col:=c[i]
				col.a=clampf(v[i].distance_to(joint)*.43,0.,1.)
				c[i]=col

func thorn(p:Vector3,h:float):
	var start:=p
	for j in 6:
		var a:=j*1.05
		rod(p+polar(.23,a,.742),p+polar(1.527,a+.323,.029),.232,.018,WOOD)
	for j in 5:
		var tip:=start+Vector3(rand(-.391,.391),h*.21,rand(-.462,.46))
		rod(start,tip,h*(.084-j*.014),h*(.071-j*.014),WOOD,9)
		if j>0:
			for k in 3:
				var a:=k*TAU/3+j*2.4+rand(-.439,.439)
				var branch:=start+polar(rand(.782,1.514),a,rand(.388,1.595))
				rod(start,branch,.221-j*.027,.079,WOOD)
				for l in 3:
					var dir:=a+rand(-1.236,1.236)
					var twig:=branch+polar(rand(.733,1.225),dir,rand(.142,1.14))
					rod(branch,twig,.089,.029,WOOD,5)
					for m in 3:
						var end:=twig+polar(rand(.322,.929),dir+rand(-1.5,1.5),rand(.153,.949))
						rod(twig,end,.031,.002,WOOD,4)
		start=tip

func fern(p:Vector3,s:float):
	for k in 7:
		var a:=TAU*k/7+rand(-.32,.32)
		var dir:=polar(1.,a,0)
		var side:=dir.cross(Y)
		var h:=rand(.369,.923)*s
		var base:=p
		var tint:Color=pick([Color("4e5b32"),Color("283d2c"),Color("686134"),Color("435633")])
		for j in 5:
			var t:float=(j+1)*.2
			var tip:=p+dir*h*t+Y*(1.373*t-.816*t*t)*s
			rod(base,tip,.012*s,.008*s,tint,3)
			for d in [-1,1]:
				tri(base,tip,tip+side*d*.188*s*(1.-.66*t)+dir*s*.101,tint*(.665+.515*t))
			base=tip

func foliage(root:Node3D):
	for p in [Vector3(-6.77,0,-6.48),Vector3(6.75,0,-6.77),Vector3(-11.7,0,3.12),Vector3(12.16,0,-2.85),Vector3(-7.622,0,8.034)]:
		thorn(p,rand(4.94,7.53))
		obstacles.append(Vector3(p.x,p.z,.858))
	for j in 21:
		var p:=Vector3(rand(-17,17),0,rand(-17,-10))
		if absf(p.x)>2.93: thorn(p,rand(5.221,8.74))
	dress_ruins()
	bake(root,"Bare branches and headstones")
	for i in 6350:
		var p:=Vector3(rand(-13,12),0,rand(-9,10))
		if p.z>waterline(p.x)-.054 or p.length()<3.89: continue
		var road:=minf(absf(p.x+.11*p.z),absf(p.z+.29*p.x+.4*sin(p.x)))
		if road<1.31 and i%13: continue
		if i%32==0 and road>1.82:
			fern(p,rand(.263,.87))
			continue
		var tint:Color=pick([Color("4e583a"),Color("465637"),Color("74623c"),Color("38392c")])
		var s:=rand(.09,.446)
		if road<1.52: s*=.33
		for j in 5:
			var q:=p+polar(rand(.01,.096),rand(0,TAU),0)
			var d:=polar(s*rand(.24,.86),rand(0,TAU),s*rand(.52,1.17))
			var side:=d.cross(Y).normalized()*.021
			var shade:=tint*rand(.72,1.32)
			var mid:=q+Vector3(d.x*.326,d.y*.563,d.z*.326)
			quad(q-side,q+side,mid+side*.68,mid-side*.68,shade*.86)
			tri(mid-side*.68,mid+side*.68,q+d,shade)
	# Small clumps of rushes anchor the reflection along the bank.
	for x in [.62,1.15,2.69,3.08,4.79,6.34,7.61,8.59,9.37]:
		for i in 29:
			var px:=float(x)+rand(-.221,.167)
			var base:=Vector3(px,0,waterline(px)-rand(.011,.212))
			var d:=polar(rand(.066,.36),rand(0,TAU),rand(.228,.647))
			var side:=d.cross(Y).normalized()*.017
			var col:Color=pick([Color("6b703f"),Color("8b7136"),Color("454b29")])
			var mid:=base+Y*d.y*.63+d*.12
			quad(base-side,base+side,mid+side,mid-side,col*.74)
			tri(mid-side,mid+side,base+d,col)
	meadow=wind_mesh(root,"Grass and reeds",1)
	for i in 1580:
		var p:=Vector3(rand(-11,11),.078,rand(-8,8))
		if p.length()<2.18 or p.z>waterline(p.x): continue
		var d:=polar(rand(.049,.126),rand(0,TAU),.01)
		var w:=d.cross(Y)*.41
		var tint:Color=pick([Color("b0702e"),Color("97421d"),WOOD,LEAF])
		tri(p-d,p+w,p+d,tint)
		tri(p-d,p-w,p+d,tint*.67)

	# Continue the silhouettes behind the forge and along the distant bank.
	for j in 12:
		var side:=1. if j%2 else -1.
		var p:=Vector3(side*rand(12.53,16.39),0.,rand(-11.4,2.6))
		thorn(p,rand(5.12,8.69))
		for k in 5:
			var rock:=p+polar(rand(.5,1.84),rand(0,TAU),0)
			gem(rock,Vector3(rand(.79,2.42),rand(.6,2.9),rand(.74,1.9)),STONE*.78,8,5,.246)

func dress_ruins():
	# A line of broken tombs behind the traders and around the road.
	for i in 22:
		var p:=Vector3(rand(4.24,11.)*(1 if i%2 else -1),0,rand(-7.62,-4.511))
		if not clear(p.x,p.z) or (p.x<0 and p.z> -5.558): continue
		var h:=rand(.463,1.432)
		var tilt:=rand(-.284,.221)
		box(p+Y*h*.5,Vector3(.576,h,.192),STONE,0,tilt)
		box(p+Y*h*.814,Vector3(.081,h*.365,.256),DARK,0,tilt)
		box(p+Y*h*.862,Vector3(.311,.053,.256),DARK,0,tilt)
		obstacles.append(Vector3(p.x,p.z,.44))
	for j in 92:
		var p:=Vector3(rand(-12,13),0,rand(-8,10))
		if p.z>waterline(p.x) or p.length()<5.01: continue
		if absf(p.z+.29*p.x)<1.87 or absf(p.x)<3.9: continue
		var s:=rand(.126,.62)
		gem(p,Vector3(s*1.474,s,s),pick([STONE,DARK,Color("484839")]),8,4,.212)
		if s>.368: obstacles.append(Vector3(p.x,p.z,s*.83))
