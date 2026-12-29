extends "res://sculpt.gd"
## Human scale is two units. +Z faces forward. Metal uses vertex alpha 0.5.
const INK:=Color("211e1c")
const STEEL:=Color("73767a80")
const IRON:=Color("47464480")
const EDGE:=Color("c7c3af80")
const BRASS:=Color("ae854b80")
const RUSSET:=Color("885430")
const LEATHER:=Color("503626")
const WOOD:=Color("704326")
const PARCHMENT:=Color("d8c7a1")
const SKIN:=Color("ddaa84")
const CLARET:=Color("821e1c")
const SAGE:=Color("2d4454")
const PINE:=Color("344936")
const ICE:=Color("a0deed")
const CLOTH:=[CLARET,SAGE,PINE,Color("78452e"),Color("54443a"),Color("a39a80")]
const TUNIC:=[STEEL,Color("293445"),Color("69452a"),Color("63523a"),Color("74523c"),Color("58524b")]
const STAFF_LIGHT:=Vector3(-.483,.878,.312)
const BOW_HAND:=Vector3(-.335,-.296,.354)
const DRAW_HAND:=Vector3(-.038,-.431,.252)
const BOW_AXIS:=Vector3(-.174,.984,-.036)
const BOW_BACK:=Vector3(.984,.174,0)
const BRACE:=.33
const NOCK:=.043

func part(parent:Node3D, label:String, p:Vector3) -> Node3D:
	var joint:=Node3D.new()
	parent.add_child(joint)
	joint.name=label
	joint.position=p
	return joint

func sweep(a:Vector3,b:Vector3,tip:Vector3,r:float,tint:Color):
	rod(a,b,r,r*.59,tint,7)
	rod(b,tip,r*.60,0,tint,7)

# Each row of a patch describes an outline, with the next row toward
# the top. Derivatives use the neighboring rows, including across a closed seam.
func fabric(rows:Array, tint:Color, closed:=true):
	var count:int=rows[0].size()
	var start:=v.size()
	var normals:=[]
	for j in rows.size():
		var line:PackedVector3Array=rows[j]
		var before:PackedVector3Array=rows[maxi(0,j-1)]
		var after:PackedVector3Array=rows[mini(rows.size()-1,j+1)]
		var directions:=PackedVector3Array()
		for k in count:
			var right:int=(k+1)%count if closed else mini(k+1,count-1)
			var left:int=(k+count-1)%count if closed else maxi(0,k-1)
			var normal:Vector3=(after[k]-before[k]).cross(line[right]-line[left])
			directions.append((pose.basis*normal).normalized())
		normals.append(directions)
	for j in range(1,rows.size()):
		for k in range(count if closed else count-1):
			var m:=(k+1)%count
			var a:Vector3=rows[j-1][k]
			var b:Vector3=rows[j-1][m]
			var f:Vector3=rows[j][m]
			var g:Vector3=rows[j][k]
			v.append_array(PackedVector3Array([pose*a,pose*b,pose*f,pose*a,pose*f,pose*g]))
			n.append_array(PackedVector3Array([normals[j-1][k],normals[j-1][m],normals[j][m],normals[j-1][k],normals[j][m],normals[j][k]]))
	for i in range(start,v.size()): c.append(tint)

# A varying-radius quadratic tube for organic curved silhouettes.
func curve(a:Vector3,mid:Vector3,b:Vector3,radii:Vector3,tint:Color,steps:=12):
	var rows:=[]
	var up:=Z if absf((b-a).normalized().dot(Y))>.832 else Y
	for j in range(steps+1):
		var t:=j/float(steps)
		var p:=a.lerp(mid,t)
		var q:=mid.lerp(b,t)
		var center:=p.lerp(q,t)
		var axis:=(q-p).normalized()
		var side:=axis.cross(up).normalized()
		up=side.cross(axis)
		var radius:=lerpf(lerpf(radii.x,radii.y,t),lerpf(radii.y,radii.z,t),t)
		var line:=PackedVector3Array()
		for k in 16:
			var angle:=TAU*k/16.
			line.append(center+(side*cos(angle)+up*sin(angle))*radius)
		rows.append(line)
	fabric(rows,tint)
	disk(a,Array(rows[0]),tint,false)
	disk(b,Array(rows[-1]),tint)

# Cross sections follow the length of an articulated limb.
func shape(a:Vector3,b:Vector3,profile:Array,tint:Color,fold:=0.):
	var dir:=(b-a).normalized()
	var right:=dir.cross(Z if absf(dir.z)<.91 else X).normalized()
	var front:=right.cross(dir)
	var rows:=[]
	for j in range(profile.size()-1):
		var lo:Vector3=profile[j]
		var hi:Vector3=profile[j+1]
		for step in (4 if j==profile.size()-2 else 3):
			var level:=lo.cubic_interpolate(hi,profile[maxi(j-1,0)],profile[mini(j+2,profile.size()-1)],step/3.)
			var center:=a.lerp(b,level.x)
			var line:=PackedVector3Array()
			for k in 24:
				var angle:=TAU*k/24.
				var wrinkle:=1.+fold*sin(level.x*19.+cos(angle*2.))*sin(PI*level.x)
				line.append(center+(right*cos(angle)*level.y+front*sin(angle)*level.z)*wrinkle)
			rows.append(line)
	fabric(rows,tint)
	disk(a.lerp(b,profile[0].x),Array(rows[0]),tint,false)
	disk(a.lerp(b,profile[-1].x),Array(rows[-1]),tint)

func oval(p:Vector3,r:Vector3,color:Color,sides:=12):
	var start:=v.size()
	var radius:=maxf(r.x,maxf(r.y,r.z))
	sides=maxi(sides,28 if radius>.115 else (16 if radius>.053 else 8))
	gem(p,r,color,sides,maxi(6,sides/2))
	var inverse:=pose.affine_inverse()
	for i in range(start,v.size()):
		n[i]=(pose.basis*((inverse*v[i]-p)/(r*r))).normalized()

func figure(id:int) -> Node3D:
	var actor:=Node3D.new()
	var top:=part(actor,"Torso",Y*.985)
	var width:float=[1.08,1.,.86,1.05,1.17,.88][id]
	var skin:Color=Color([SKIN,Color("c39171"),Color("e5b38e"),Color("c3926c"),Color("b47953"),SKIN][id],.25)
	for side in [-1,1]:
		var d:=float(side)
		var leg:=part(actor,"LeftLeg" if d<0 else "RightLeg",Vector3(.116*d*width,.985,0))
		boot(leg,id,d,width)
		var arm:=part(top,"Weapon" if d<0 else "Offhand",Vector3(.256*d*width,.629,0))
		sleeve(id,d,skin)
		bake(arm,"Sleeve")
		if id==2 and d<0:
			# Scale in the string's local X axis, keeping both limb tips fixed.
			for tip in [-1.,1.]:
				rod(Y*float(tip)*1.074,X*NOCK,.006,.006,PARCHMENT,4)
			var string:=bake(arm,"Bowstring")
			string.transform=Transform3D(Basis(BOW_BACK,BOW_AXIS,BOW_BACK.cross(BOW_AXIS)),BOW_HAND+BOW_BACK*BRACE)
			rod(O,-BOW_BACK*.93,.011,.008,WOOD)
			rod(-BOW_BACK*.871,-BOW_BACK*1.01,.031,0,EDGE,4)
			rod(-BOW_BACK*.132,O,.022,.027,PARCHMENT,4)
			bake(arm,"Arrow").hide()
	tunic(id,width)
	var tilt:=Basis(X,-.303 if id<3 else -.168)
	pose=Transform3D(tilt,Y*.739-tilt*(Y*.739))
	head(id,skin)
	bake(top,"Regalia")
	return actor

func boot(leg:Node3D,id:int,d:float,w:float):
	var spread:=.142 if id==0 else .089
	var knee:=Vector3(spread*d*.65,-.445,.082-d*.102)
	var heel:=Vector3(spread*d,-.859,-.044-d*.157)
	var toe:=heel+Vector3(.061*d,-.045,.189)
	var armor:=id==0
	var cover:=STEEL if armor else LEATHER
	shape(O,knee,[Vector3(-.081,.127,.117),Vector3(.184,.148,.144),Vector3(.512,.129,.131),Vector3(.858,.102,.101),Vector3(1.03,.093,.098)],Color("40352b"),.054)
	bake(leg,"Thigh")
	var shin:=part(leg,"Knee",knee)
	pose=Transform3D(Basis.IDENTITY,-knee)
	shape(knee,heel,[Vector3(0,.091,.098),Vector3(.266,.113,.124),Vector3(.46,.105,.112),Vector3(.807,.074,.084),Vector3(1.,.079,.092)],cover,0. if armor else .059)
	oval(knee,Vector3(.117,.128,.12)*w,IRON if armor else LEATHER)
	oval(heel-Y*.034,Vector3(.099,.113,.116)*w,LEATHER)
	rod(heel-Y*.057,toe-Y*.032,.099*w,.091*w,INK,10)
	oval(toe,Vector3(.105,.086,.151)*w,cover)
	if armor:
		for j in 3:
			var p:=heel.lerp(toe,.293+j*.268)
			rod(p,p+Z*.06,.117-j*.008,.112-j*.007,STEEL,12)
		oval(knee+Z*.058,Vector3(.133,.125,.108),STEEL)
		rod(knee+Z*.169,knee-Y*.371+Z*.026,.018,.006,EDGE,5)
	else:
		rod(knee+Y*.023,knee-Y*.096,.139*w,.131*w,RUSSET,10)
	for t in [.27,.77]:
		var p:=knee.lerp(heel,t)
		var r:float=(.121-.036*t)*w
		rod(p,p-Y*.038,r,r-.003,LEATHER if armor else INK,10)
		box(p+X*d*r,Vector3(.021,.05,.06),BRASS)

	bake(shin,"Boot")

func sleeve(id:int,d:float,skin:Color):
	var elbow:=Vector3(d*.128,-.311,-.031)
	var hand:=Vector3(.094*d,-.578,.153)
	if d<0 and id in [1,2,5]:
		elbow+=Vector3(-.009,.058,.034)
		hand=BOW_HAND if id==2 else Vector3(-.26,-.273,.307)
	elif id==0: hand=Vector3(d*.211,-.388 if d>0 else -.499,.339)
	elif id==1: hand=Vector3(.206,-.23,.322)
	elif id==2: hand=DRAW_HAND
	var w:=.84 if id in [2,5] else 1.
	var cloth:Color=CLOTH[id]
	var upper:=skin if id==4 else cloth
	shape(O,elbow,[Vector3(-.119,.092*w,.093*w),Vector3(.195,.121*w,.135*w),Vector3(.548,.109*w,.127*w),Vector3(.855,.08*w,.099*w),Vector3(1.,.09*w,.083*w)],upper,.047 if id!=4 else 0.)
	oval(elbow,Vector3.ONE*.106*w,IRON if id==0 else upper)
	shape(elbow,hand,[Vector3(0,.082*w,.087*w),Vector3(.23,.11*w,.112*w),Vector3(.49,.091*w,.092*w),Vector3(.801,.066*w,.063*w),Vector3(1.,.06*w,.051*w)],LEATHER if id<3 else skin)
	if id==0:
		# Lapped steel pauldrons, rolled edges and brass rivets.
		for j in 3:
			var p:=Vector3(d*(.019+j*.035),.043-j*.077,.005)
			var r:=.188-j*.012
			oval(p,Vector3(r,.121,r*1.041),STEEL)
			cone(p-Y*.034,r+.002,r+.002,.022,IRON,16,1.032)
			for i in 5:
				var a:float=.26+i*.621
				oval(p+Vector3(cos(a)*r,-.023,sin(a)*r*1.034),Vector3.ONE*.014,BRASS,6)
		rod(elbow,hand,.122,.078,STEEL,12)
		oval(elbow+Vector3(d*.036,.019,-.018),Vector3(.134,.124,.119),STEEL)
	elif id in [1,3,5]:
		shape(elbow,hand,[Vector3(-.084,.111*w,.11*w),Vector3(.237,.122*w,.132*w),Vector3(.41,.126*w,.132*w),Vector3(.717,.144*w,.152*w),Vector3(.905,.157*w,.158*w)],cloth,.06)
		rod(elbow.lerp(hand,.79),elbow.lerp(hand,.92),.161*w,.163*w,LEATHER,14)
		rod(elbow.lerp(hand,.8),elbow.lerp(hand,.837),.165*w,.165*w,PARCHMENT,14)
	else:
		oval(O,Vector3(.122,.13,.14)*w,upper)
		if id==2: rod(elbow,hand,.104,.063,RUSSET,10)
	if id in [0,2,4]:
		for t in [.23,.82]:
			var r:float=(.132-.043*t)*w
			rod(elbow.lerp(hand,t),elbow.lerp(hand,t+.121),r,r*.96,LEATHER,10)
	var glove:=LEATHER if id in [0,2] else skin
	oval(hand-Z*.018,Vector3(.057,.081,.068)*w,glove)
	var gripping:=d<0 and id!=3
	for j in 4:
		var knuckle:=hand+Vector3(d*.034,(j-1.5)*.032,.026)
		var bend:=knuckle+Vector3(-d*.019,-.005,.034)
		var tip:=bend+Vector3(-d*.056,.004,-.011) if gripping else bend-Y*.055
		oval(knuckle,Vector3(.027,.019,.03)*w,STEEL if id==0 else glove,8)
		rod(knuckle,bend,.018*w,.017*w,glove,7)
		rod(bend,tip,.017*w,.013*w,glove,7)
		oval(tip,Vector3.ONE*.014*w,glove,6)
	oval(hand+Vector3(-d*.05,.02,.017),Vector3(.024,.041,.029)*w,glove,8)
	if d>0:
		if id==0: shield(hand+Z*.12)
		return
	match id:
		0: sword(hand)
		1,5: staff(hand,id==1)
		2: bow(hand)
		4:
			rod(hand-Y*.21,hand+Y*.59,.035,.038,WOOD)
			box(hand+Y*.512,Vector3(.382,.168,.162),IRON)
			box(hand+Y*.512,Vector3(.101,.188,.175),STEEL)

func tunic(id:int,w:float):
	var cloth:Color=CLOTH[id]
	var base:Color=TUNIC[id]
	var long:=id in [1,3,5]
	var hem:=-.898 if long else (-.548 if id==4 else -.332)
	var skirt:Color=IRON if id==0 else base
	# Folded wool skirts and mail with a split over the boots.
	var folds:=[]
	for row in 15:
		var t:=row/14.
		var line:=PackedVector3Array()
		for j in 88:
			var a:=TAU*j/88.
			var d:=Vector3(cos(a),0,sin(a))
			var r:float=(.393 if long else .316)*w
			var h:=hem+.023*sin(a*3.)+.011*sin(9*a)
			if not long: h+=.145*smoothstep(.43,.98,d.z)
			var pleat:=.061*sin(a*10.+.171*t)+.031*sin(a*17.-.57*t)+.018*sin(a*4.+3.*t)
			var radius:=lerpf(.212*w,r,pow(1.-t,1.416))*(1.+pleat*(1.-t*.69))
			line.append(d*radius+Y*lerpf(h,.101,t)-Z*.044*(1.-t))
		folds.append(line)
	fabric(folds,skirt)
	for i in 88:
		var j:=(i+1)%88
		rod(folds[0][i],folds[0][j],.008,.008,BRASS if id==1 else LEATHER,4)
	if id==0:
		quad(Vector3(-.124,-.446,.319),Vector3(.106,-.394,.321),Vector3(.126,.065,.207),Vector3(-.142,.065,.207),CLARET)
		for d in [-1,1]:
			rod(Vector3(.104*d,-.396,.324),Vector3(.113*d,.025,.221),.009,.008,BRASS)
	var body:=[]
	for level in [Vector3(.222,0,.162),Vector3(.19,.182,.138),Vector3(.226,.347,.173),Vector3(.274,.504,.197),Vector3(.281,.589,.173),Vector3(.214,.661,.143),Vector3(.115,.703,.103)]:
		body.append(PackedVector3Array(circle(Y*level.y,level.x*w,36,0,level.z/(level.x*w))))
	fabric(body,base)
	if id==0:
		oval(Vector3(0,.466,.063),Vector3(.284,.214,.172),STEEL,20)
		for d in [-1,1]:
			for i in 3:
				var q:=Vector3(d*(.064+.05*i),.604,.171-.012*i)
				rod(q,Vector3(.02*d,.296,.171),.013,.006,IRON)
		for j in 3:
			cone(Y*(.154+j*.05),.251-j*.009,.234-j*.009,.065,STEEL,18,.811)
	if id==2: quiver()
	if id in [1,2,3]:
		# Leather baldric, shoulder to opposite hip.
		var strap:=[Vector3(.242,.639,.126),Vector3(.093,.457,.189),Vector3(-.047,.314,.186),Vector3(-.211,.096,.107)]
		for j in 3: rod(strap[j],strap[j+1],.039,.039,LEATHER,6)
		gem(strap[1]+Z*.031,Vector3(.042,.046,.013),BRASS)
	if id==4:
		quad(Vector3(-.254,-.536,.34),Vector3(.264,-.536,.34),Vector3(.195,.564,.212),Vector3(-.195,.564,.212),LEATHER)
		for d in [-1,1]: rod(Vector3(.16*d,.537,.21),Vector3(.131*d,.689,.082),.035,.023,LEATHER)
	cone(Y*.04,.245*w,.233*w,.109,LEATHER,18,.887)
	box(Vector3(0,.092,.224),Vector3(.132,.089,.035),BRASS)
	box(Vector3(0,.094,.246),Vector3(.097,.057,.018),INK)
	for d in [-1,1]:
		var pouch:=Vector3(.212*d,-.014,.138)
		oval(pouch,Vector3(.088,.114,.088),RUSSET if d>0 else LEATHER)
		box(pouch+Y*.028+Z*.055,Vector3(.146,.055,.062),LEATHER)
		gem(pouch+Z*.093+Y*.025,Vector3.ONE*.015,BRASS,6)
	if id!=4: cloak(id,w)
	if id in [1,5]:
		for d in [-1,1]:
			rod(Vector3(0,.384,.204),Vector3(.152*d,.658,.136),.009,.01,BRASS)
		oval(Vector3(0,.362,.217),Vector3(.059,.069,.019),BRASS)
		oval(Vector3(0,.362,.23),Vector3(.039,.044,.013),ICE if id==1 else PARCHMENT)

func cloak(id:int,w:float):
	var cloth:Color=CLOTH[id]
	var panels:=[]
	for k in 20:
		var t:=k/19.
		var line:=PackedVector3Array()
		for j in 73:
			var s:=j/36.-1.
			var f:=cos(s*PI*5.+.617*t)+.37*sin(s*PI*9.-1.31*t)+.19*sin(s*PI*15.+.29*t)
			var hem:=Vector3(s*.51*w+.181,-.869+.214*s*s+.021*f,-.556-.061*f-.144*s)
			var collar:=Vector3(s*.347*w,.651,-.183+.138*s*s)
			var q:=hem.lerp(collar,t)
			q.z+=sin(PI*t)*(.178*s*s-.051*f)
			q.x-=.054*sin(PI*t)
			line.append(q)
		panels.append(line)
	fabric(panels,cloth,false)
	for j in 72: rod(panels[0][j],panels[0][j+1],.008,.008,BRASS if id==0 else LEATHER,4)
	oval(Y*.649-Z*.029,Vector3(.359*w,.122,.222),cloth,16)
	cone(Y*.622,.189,.161,.12,cloth,14)
	for d in [-1,1]:
		rod(Vector3(.253*d,.624,.104),Vector3(.062*d,.553,.191),.062,.048,cloth,10)
		oval(Vector3(.164*d,.599,.183),Vector3(.043,.046,.021),BRASS)
		if id in [0,2]:
			for i in 34:
				var a:=rand(.15,2.96)
				var p:=Vector3(d*rand(.11,.288),.699+rand(-.019,.054),cos(a)*.137)
				var fur:Color=pick([Color("493428"),Color("604b39"),Color("81694e"),Color("a68b63")])
				rod(p,p+Vector3(.092*d,rand(-.161,-.063),cos(a)*.125),.046,.006,fur,5)

# Jaw, cheekbone, eye socket and forehead profiles (y, width, depth, offset).
func face(p:Vector3,id:int,skin:Color,hair:Color):
	var profile:=[Vector4(-.162,.023,.041,.067),Vector4(-.151,.052,.069,.051),
		Vector4(-.124,.087,.102,.024),Vector4(-.085,.113,.121,.009),
		Vector4(-.048,.12,.134,.002),Vector4(-.013,.131,.139,.001),
		Vector4(.021,.132,.137,0),Vector4(.052,.131,.143,0),
		Vector4(.096,.125,.136,-.004),Vector4(.136,.104,.108,-.011),
		Vector4(.164,.068,.063,-.013),Vector4(.175,.02,.025,-.015)]
	var rings:=[]
	for level in profile:
		var line:=PackedVector3Array()
		for k in 48:
			var a:=TAU*k/48.
			var x:float=level.y*cos(a)
			var y:float=level.x
			# Blend the nose bridge and shadowed eye sockets into the cranium.
			var z:float=level.z*sin(a)+level.w
			if sin(a)>.31:
				var eye:=Vector2((absf(x)-.053)/.033,(y-.016)/.024)
				z-=.016*exp(-eye.length_squared())
				z+=.021*exp(-pow(x/.019,2)-pow((y-.003)/.056,2))
				z+=.01*exp(-pow((absf(x)-.057)/.038,2)-pow((y+.018)/.017,2))
			line.append(p+Vector3(x,y,z))
		rings.append(line)
	fabric(rings,skin)
	disk(p+Y*.178,Array(rings[-1]),skin)
	oval(p+Vector3(0,-.019,.155),Vector3(.022,.022,.024),skin)
	oval(p+Vector3(0,-.065,.134),Vector3(.034,.009,.009),Color("9b5e4c40"),12)
	for side in [-1.,1.]:
		var d:=float(side)
		var eye:=p+Vector3(.051*d,.015,.129)
		oval(eye,Vector3(.025,.01,.009),Color("c2b19c40"),12)
		oval(eye+Z*.008,Vector3(.009,.009,.004),Color("30262240"),10)
		oval(eye+Vector3(.002,.004,.012),Vector3.ONE*.0025,PARCHMENT,6)
		var brow:=p+Vector3(.019*d,.048,.145)
		var outer:=p+Vector3(.089*d,.043,.106)
		var arch:=brow.lerp(outer,.59)+Vector3(0,.011,.012)
		sweep(brow,arch,outer,.007,hair.darkened(.34))
		sweep(eye+Vector3(-.019*d,0,.008),eye+Y*.009+Z*.009,eye+Vector3(.036*d,.006,-.018),.005,INK)
		oval(p+Vector3(.015*d,-.031,.155),Vector3(.006,.004,.007),Color("603b2840"),8)
		rod(p+Vector3(.002*d,-.062,.143),p+Vector3(.039*d,-.061,.13),.004,.001,Color("622b2040"))
		oval(p+Vector3(.13*d,-.015,.008),Vector3(.021,.049,.025),skin)
		if id in [1,3,4]:
			var grey:=hair.lightened(.14)
			for j in 30:
				var t:=j/29.
				var start:=p+Vector3(.115*d*t,-.09+.073*t*t,.13-.104*t*t)
				var end:=p+Vector3(d*t*rand(.046,.094),-.112-(.276 if id==1 else .105)*(1.-t*t*.47)+rand(-.039,.029),.203-.061*t*t)
				var mid:=start.lerp(end,.42)+Vector3(d*rand(.003,.021),.019,.034)
				curve(start,mid,end,Vector3(.024,rand(.011,.026),.001),grey.darkened(rand(0,.28)),6)
			for j in 8:
				var lip:=p+Vector3(.01*d,-.043,.16)
				sweep(lip,lip+Vector3(.047*d,-.012,.008),p+Vector3(d*rand(.056,.089),rand(-.14,-.103),.141),.016,grey.darkened(rand(.061,.274)))
		else:
			for j in 11:
				var start:=p+Vector3(.107*d,.089,.076-.006*j)
				var end:=p+Vector3(d*rand(.115,.161),rand(-.454,-.289),.194-.009*j)
				sweep(start,start+Vector3(.017*d,-.187,.054),end,.023,hair.lightened(rand(.01,.106)))

func head(id:int,skin:Color):
	var p:=Vector3(0,.868,.043)
	cone(Y*.667,.085,.076,.184,skin,14)
	if id==0:
		# Visored bascinet with a brass comb and a short horsehair crest.
		oval(p,Vector3(.17,.208,.18),STEEL,28)
		cone(p-Y*.137,.163,.174,.179,IRON,28,1.049)
		cone(p-Y*.148,.172,.168,.029,STEEL,28,1.03)
		for d in [-1,1]:
			var cheek:=p+Vector3(.157*d,-.034,.074)
			var chin:=p+Vector3(0,-.142,.194)
			var point:=p+Vector3(0,.057,.22)
			var visor:=[]
			for row in 6:
				var line:=PackedVector3Array()
				for k in 17:
					var u:=k/16.
					var value:Vector3=chin.lerp(cheek-Y*.076,u).lerp((point-Y*.067).lerp(cheek+Y*.033,u),row*.2)
					line.append(value+Z*(sin(PI*u)*.048+.019))
				visor.append(line)
			fabric(visor,STEEL)
			for k in 16:
				rod(visor[0][k],visor[0][k+1],.009,.009,BRASS,5)
				rod(visor[5][k]+Y*.017,visor[5][k+1]+Y*.017,.016,.016,INK)
				rod(visor[5][k]+Y*.038,visor[5][k+1]+Y*.038,.011,.011,EDGE)
			for k in range(3,13,2):
				rod(visor[1][k]+Z*.004,visor[4][k]+Z*.004,.005,.005,INK,5)
			oval(p+Vector3(.172*d,.029,.016),Vector3(.027,.042,.042),BRASS)
		rod(p+Z*.215-Y*.135,p+Z*.24+Y*.066,.016,.018,BRASS)
		sweep(p+Z*.208+Y*.071,p+Y*.222+Z*.047,p+Y*.15-Z*.145,.031,BRASS)
		rod(p+Y*.169,p+Y*.264,.057,.044,BRASS,10)
		for j in 31:
			var a:=p+Y*.247
			var b:=a+Vector3(rand(-.051,.051),rand(.067,.149),rand(-.161,-.072))
			var tip:=b+Vector3(rand(-.199,.032),rand(-.325,-.189),rand(-.458,-.257))
			sweep(a,b,tip,.023,CLARET.lightened(rand(0,.14)))
		return
	var hair:Color=[INK,Color("b2a995"),Color("914426"),Color("695240"),Color("4c3022"),Color("71553a")][id]
	var hood:Color=CLOTH[id].lightened(.031)
	face(p,id,Color(skin,.25),hair)
	if id in [3,4]:
		oval(p+Y*.065-Z*.064,Vector3(.135,.127,.134),hair)
	if id==4: return
	if id==3:
		oval(p+Y*.146,Vector3(.18,.104,.189),Color("86462c"))
		cone(p+Y*.074,.191,.186,.074,LEATHER,16)
		oval(p+Vector3(.089,.112,.161),Vector3(.029,.029,.016),BRASS)
		return
	# Rolled cowl with a recessed face and a softly gathered neckline.
	var cowl:=[]
	for j in 20:
		var t:=j/19.
		var line:=PackedVector3Array()
		for k in 64:
			var a:=TAU*k/64.
			var up:=sin(a)
			var side:=cos(a)
			var below:=smoothstep(.09,.987,-up)
			var brow:=smoothstep(.248,1.,up)
			var swell:=sin(t*PI*.811)
			var taper:=1.-.962*pow(t,3.)
			var pleat:=(.005+.009*below)*sin(a*9.+t*2.)+.005*cos(a*14.-t*.82)
			var width:=(.151+.071*swell+pleat)*taper
			var depth:=lerpf(.153+.036*brow-.159*below,-.29,t)
			var height:=up*(.182+.071*swell+pleat)*taper-.114*below*(1.-t)-.071*t*t
			line.append(p+Vector3(side*width,height,depth))
		cowl.append(line)
	fabric(cowl,hood)
	disk(p-Z*.312-Y*.071,Array(cowl[-1]),hood)
	for j in 64:
		rod(cowl[0][j],cowl[0][(j+1)%64],.009,.009,BRASS if id==1 else hood.lightened(.075),6)
		rod(cowl[1][j],cowl[1][(j+1)%64],.006,.006,hood.darkened(.223),5)

func shield(p:Vector3):
	# Curved heater shield, oak core under red hide.
	var edge:=[Vector2(-.372,.441),Vector2(0,.493),Vector2(.372,.441),Vector2(.355,.041),Vector2(.265,-.206),Vector2(.136,-.398),Vector2(0,-.526),Vector2(-.136,-.398),Vector2(-.265,-.206),Vector2(-.355,.041)]
	var rim:=[]
	for q in edge:
		rim.append(p+Vector3(q.x,q.y,.158-.858*q.x*q.x))
	var panels:=[]
	for j in 13:
		var t:=j/12.
		var strip:=PackedVector3Array()
		for i in 41:
			var u:=i/20.-1.
			var top:=.493-.052*absf(u)
			var bottom:=-.526+.312*absf(u)+.254*pow(absf(u),4.)
			var x:=u*lerpf(.355,.372,t)
			strip.append(p+Vector3(x,lerpf(bottom,top,t),.158-.858*x*x))
		panels.append(strip)
	fabric(panels,CLARET,false)
	for i in rim.size():
		var a:Vector3=rim[i]
		var b:Vector3=rim[(i+1)%rim.size()]
		quad(a,b,b-Z*.08,a-Z*.08,WOOD)
		rod(a,b,.029,.029,STEEL,8)
		rod(a.lerp(p+Z*.177,.088),b.lerp(p+Z*.177,.088),.011,.011,BRASS)
		for t in [.15,.65]:
			oval(a.lerp(b,t)+Z*.024,Vector3.ONE*.016,EDGE,6)
	stag(p+Z*.17-Y*.033,.667,PARCHMENT)

func sword(p:Vector3):
	var dir:=Vector3(-.86,-.48,.186).normalized()
	var crossbar:=Vector3(-.48,.86,0).normalized()
	var base:=p+dir*.177
	rod(p-dir*.244,base,.031,.034,LEATHER,10)
	oval(p-dir*.252,Vector3.ONE*.068,BRASS)
	for d in [-1.,1.]:
		var s:=crossbar*float(d)
		rod(base,base+s*.244,.043,.024,STEEL,8)
		oval(base+s*.245,Vector3.ONE*.033,BRASS,8)
		var tip:=base+dir*1.346
		var edge:=base+dir*1.088+s*.05
		var ridge:=base+Z*.029
		quad(base+s*.081,edge,ridge+dir*1.088,ridge,STEEL if d<0 else EDGE)
		tri(edge,tip,ridge+dir*1.088,EDGE if d<0 else STEEL)
		rod(base+s*.081,edge,.007,.005,EDGE,4)
		rod(ridge+dir*.039,ridge+dir*.92,.011,.004,IRON,4)
	gem(base+Z*.036,Vector3.ONE*.055,BRASS,8)

func staff(p:Vector3,mage:bool):
	var q:=STAFF_LIGHT
	var a:=p+Vector3(.136,-1.307,-.053)
	var neck:=q+Vector3(.049,-.281,0)
	rod(a,p,.033,.037,LEATHER,10)
	rod(p,neck,.037,.049,WOOD,10)
	rod(a,a+Y*.132,.041,.043,IRON)
	for j in 4:
		rod(neck-Y*.043*j,neck-Y*(.043*j+.022),.063,.063,BRASS)
	for j in 5:
		var angle:=TAU*j/5.
		var side:=Vector3(cos(angle),0,sin(angle))
		var elbow:=q+side*.144-Y*.032
		sweep(neck,elbow,q+side*.072+Y*rand(.148,.248),.041,WOOD)
		rod(elbow-Y*.021,elbow+Y*.018,.028,.03,BRASS)
	oval(q,Vector3(.087,.123,.087),ICE if mage else BRASS)

func quiver():
	var a:=Vector3(.084,.163,-.241)
	var b:=Vector3(.392,.791,-.306)
	var axis:=(b-a).normalized()
	rod(a,b,.083,.121,LEATHER,12)
	rod(b-axis*.083,b,.126,.128,RUSSET,12)
	for j in 8:
		var q:=b+Vector3(rand(-.091,.093),0,rand(-.119,.084))
		var end:=q+axis*rand(.266,.474)+X*rand(-.051,.076)
		rod(q,end,.01,.009,WOOD,5)
		rod(end-axis*.114,end,.015,.032,PARCHMENT if j%3 else CLARET,4)

func bow(p:Vector3):
	var axis:=BOW_AXIS
	var normal:=BOW_BACK
	for side in [-1.,1.]:
		var last:=p
		for j in 16:
			var f:float=(j+1)/16.
			var q:=p+axis*float(side)*f*1.074+normal*((BRACE+.064)*f*f-.064*pow(f,9))
			rod(last,q,.034-.023*f,.033-.023*f,RUSSET if j>2 else LEATHER,8)
			rod(last-normal*.021,q-normal*.021,.008,.006,PARCHMENT,4)
			last=q
		rod(last-axis*side*.059,last,.018,.013,BRASS)
func monster(giant:bool) -> Node3D:
	var actor:=Node3D.new()
	var top:=part(actor,"Torso",Y*(.85 if giant else .51))
	for side in [-1.,1.]:
		var d:=float(side)
		var leg:=part(actor,"LeftLeg" if d<0 else "RightLeg",Vector3((.346 if giant else .152)*d,top.position.y,0))
		if giant:
			var knee:=Vector3(.052*d,-.311,.214)
			var ankle:=Vector3(.108*d,-.598,-.161)
			rod(Y*.157,knee,.226,.17,Color("513327"),10)
			rod(knee,ankle,.184,.102,Color("3f291c"),10)
			rod(ankle,ankle+Vector3(.024*d,-.196,.183),.115,.125,LEATHER,10)
			oval(knee+Z*.049,Vector3(.178,.193,.143),IRON)
			for j in 2: rod(knee.lerp(ankle,j*.484+.12),knee.lerp(ankle,j*.484+.269),.195-j*.036,.184-j*.036,LEATHER)
			for t in [-1,1]:
				var q:=Vector3(d*.108+.083*t,-.847,.092)
				cone(q,.121,.083,.191,INK,9,1.73)
		else:
			for z in [-.461,.414]:
				var knee:=Vector3(.016*d,-.174,z+(.143 if z<0 else -.057))
				var ankle:=Vector3(0,-.359,z-.122)
				var foot:=Vector3(.011*d,-.466,z+.029)
				rod(Z*z+Y*.172,knee,.152,.093,Color("473a30"))
				rod(knee,ankle,.089,.043,Color("655747"))
				rod(ankle,foot,.055,.042,LEATHER)
				oval(foot,Vector3(.076,.057,.138),Color("94836a"),8)
		bake(leg,"Limb")
	if giant: minotaur()
	else: wolf()
	bake(top,"Monster")
	return actor

func minotaur():
	var hide:=Color("6e412b")
	var fur:=Color("40281d")
	oval(Vector3(0,.642,.049),Vector3(.58,.737,.454),hide,16)
	oval(Vector3(0,1.159,-.074),Vector3(.753,.544,.544),fur,16)
	cone(-Y*.193,.584,.438,.521,LEATHER,18,.874)
	cone(Y*.144,.541,.522,.167,IRON,18,.855)
	for j in 13:
		var a:=j*TAU/13.
		var dir:=Vector3(cos(a),0,.872*sin(a))
		rod(dir*.521+Y*.156,dir*.631-Y*rand(.193,.372),.124,.093,fur)
		oval(dir*.547+Y*.233,Vector3.ONE*.036,BRASS,7)
	for side in [-1.,1.]:
		var d:=float(side)
		oval(Vector3(d*.319,.964,.358),Vector3(.353,.25,.204),hide)
		var shoulder:=Vector3(.732*d,1.138,.018)
		var elbow:=Vector3(.978*d,.587,-.074)
		var hand:=Vector3(1.092*d,.013 if d<0 else .301,.412 if d<0 else .766)
		oval(shoulder,Vector3(.336,.366,.349),hide)
		shape(shoulder,elbow,[Vector3(0,.257,.244),Vector3(.21,.281,.279),Vector3(.513,.27,.251),Vector3(.87,.21,.187),Vector3(1.,.193,.182)],hide)
		oval(shoulder.lerp(elbow,.52)+Z*.114,Vector3(.25,.291,.193),hide)
		oval(elbow,Vector3.ONE*.201,fur)
		shape(elbow,hand,[Vector3(0,.189,.171),Vector3(.283,.243,.236),Vector3(.538,.192,.183),Vector3(.937,.134,.13),Vector3(1.,.121,.131)],hide)
		rod(elbow.lerp(hand,.22),elbow.lerp(hand,.84),.236,.17,LEATHER,10)
		for t in [.25,.71]:
			rod(elbow.lerp(hand,t),elbow.lerp(hand,t+.1),.269-.103*t,.25-.1*t,IRON,10)
		oval(hand,Vector3(.206,.184,.171),hide)
		for j in 4:
			var palm:=hand+Vector3((j-1.5)*.076,-.063,.073)
			oval(palm,Vector3(.059,.136,.121),hide,8)
			if d<0: sweep(palm,palm+Z*.117-Y*.116,palm+Z*.069-Y*.24,.047,PARCHMENT)
		if d>0:
			axe(hand)
			oval(shoulder+Y*.141,Vector3(.441,.297,.442),IRON)
			cone(shoulder+Y*.087,.451,.452,.053,BRASS,15)
			for j in 9:
				var a:float=TAU*j/9.
				gem(shoulder+Vector3(cos(a)*.44,.115,sin(a)*.44),Vector3.ONE*.043,STEEL)
		else:
			for j in 3:
				var a:=shoulder+Vector3(-.013,.228-j*.116,.229)
				rod(a,Vector3(.338,.316+j*.097,.479),.063,.047,LEATHER,8)
		# The swept horns and downward snout remain readable from above.
		var root:=Vector3(.274*d,1.531,.522)
		var mid:=root+Vector3(d*.372,.033,.097)
		var end:=root+Vector3(d*.698,.276,.214)
		curve(root,mid+Vector3(.382*d,-.072,.187),end+Vector3(.083*d,.437,-.094),Vector3(.158,.113,.002),PARCHMENT,24)
		for j in 4:
			var base:=root+Vector3(.754*d,-.039,.284).lerp(Vector3(.781*d,.713,.12),.033*j)*(.134*j)
			var dir:=Vector3(d,.056+j*.059,.321).normalized()
			rod(base,base+dir*.052,.165-j*.004,.163-j*.004,BRASS if j==0 else LEATHER,16)
		sweep(root-Y*.131,root+Vector3(.153*d,-.114,.102),root+Vector3(.29*d,-.249,.077),.104,fur)
		var eye:=Vector3(.177*d,1.395,.872)
		rod(eye-X*d*.062,eye+X*d*.064+Y*.039,.024,.036,Color("ff9726"))
		rod(eye+Y*.061,eye+Vector3(.14*d,.141,-.093),.064,.052,fur,9)
		for j in 57:
			var a:=rand(.12,1.671)
			var p:=Vector3(d*rand(.212,.612),rand(1.267,1.581),cos(a)*.56)
			curve(p,p+Vector3(.043*d,.216,-.032),p+Vector3(d*.172,.064,-.284),Vector3(.079,.057,.003),fur.lightened(rand(0,.106)),5)
	oval(Vector3(0,1.392,.551),Vector3(.354,.373,.337),fur,16)
	rod(Vector3(0,1.435,.65),Vector3(0,1.166,1.051),.212,.171,hide,12)
	oval(Vector3(0,1.117,1.034),Vector3(.237,.164,.166),Color("392925"))
	for d in [-1,1]:
		oval(Vector3(.102*d,1.153,1.174),Vector3(.042,.031,.022),INK,8)
		sweep(Vector3(.147*d,1.066,.93),Vector3(.21*d,1.181,1.057),Vector3(.192*d,1.289,1.143),.048,PARCHMENT)
	for j in 14:
		var a:=TAU*j/14.
		var b:=TAU*(j+1)/14.
		var q:=Vector3(0,1.038,1.201)
		rod(q+Vector3(cos(a),sin(a),0)*.093,q+Vector3(cos(b),sin(b),0)*.093,.018,.018,BRASS,6)

func axe(p:Vector3):
	var axis:=Vector3(.252,.931,-.254).normalized()
	var blade:=Vector3(.887,-.133,.443).normalized()
	var hub:=p+axis*.998
	rod(p-axis*.711,hub+axis*.164,.052,.049,WOOD,10)
	rod(hub-axis*.127,hub+axis*.22,.111,.102,IRON,10)
	sweep(hub,hub-blade*.264,hub-blade*.412+axis*.124,.097,STEEL)
	for j in 16:
		var points:=[]
		for k in [j,j+1]:
			var t:float=k/8.-1.
			var lo:=hub+axis*t*.114
			var hi:=hub+blade*(.61-.193*t*t)+axis*(t*.448-.126)
			points.append([lo,hi.lerp(lo,.169),hi])
		for k in 2:
			quad(points[0][k],points[0][k+1],points[1][k+1],points[1][k],IRON if k==0 else EDGE)

func wolf():
	var fur:=Color("615344")
	var mane:=Color("362e26")
	oval(Vector3(0,.157,-.028),Vector3(.248,.246,.712),fur)
	oval(Vector3(0,.273,.359),Vector3(.314,.348,.396),mane)
	oval(Vector3(0,.31,.647),Vector3(.221,.23,.279),fur)
	rod(Vector3(0,.287,.766),Vector3(0,.186,1.081),.151,.077,Color("9e8466"),10)
	oval(Vector3(0,.215,1.085),Vector3(.083,.053,.054),INK,8)
	for d in [-1,1]:
		var ear:=Vector3(.137*d,.464,.629)
		curve(ear,ear+Vector3(.039*d,.191,-.028),ear+Vector3(.124*d,.323,-.114),Vector3(.104,.071,.003),mane)
		curve(ear+Z*.075,ear+Vector3(.049*d,.171,.031),ear+Vector3(.097*d,.259,-.067),Vector3(.061,.035,.003),Color("916c53"))
		rod(Vector3(.081*d,.326,.902),Vector3(.149*d,.353,.847),.016,.023,Color("f69630"))
		rod(Vector3(.081*d,.138,1.002),Vector3(.081*d,.054,.989),.024,0,PARCHMENT)
		for i in 72:
			var t:=rand(-.514,.427)
			var h:=.346+.112*sin(t*3.14)
			var q:=Vector3(d*rand(.012,.218),h-rand(.024,.175),t)
			var tip:=q+Vector3(d*.084,-.049,-rand(.23,.37))
			curve(q,q+Vector3(d*.073,.208,-.124),tip,Vector3(.079,.051,.003),mane.lightened(rand(.061,.163)),5)
	curve(-Z*.466+Y*.149,Vector3(.191,.377,-.926),Vector3(.291,-.058,-1.293),Vector3(.109,.196,.012),fur)

func item(index:int) -> Node3D:
	var node:=Node3D.new()
	match index:
		0:
			gem(O,Vector3(0.185,0.211,0.185),Color("922821"),8)
			cone(Y*0.138,0.076,0.084,0.167,PARCHMENT,8)
			cone(Y*0.204,0.114,0.102,0.082,BRASS)
			cone(Y*0.289,0.062,0.059,0.074,WOOD)
		1:
			cone(-Y*0.286,0.0,0.194,0.35,Color("287381"),6)
			cone(Y*0.064,0.194,0.0,0.252,ICE,6)
			cone(Y*0.042,0.204,0.205,0.032,BRASS,6)
		2:
			sword(Y*.227+X*.965)
		3:
			for j in 6:
				cone(Vector3(rand(-0.18,0.18),rand(-0.154,0.01),rand(-0.15,0.15)),0.155,0.155,0.054,BRASS)
	var model:=bake(node,"Relic")
	if index==2:
		model.scale=Vector3.ONE*.74
		model.rotation.x=-1.26
		model.rotation.z=-.27
	return node
