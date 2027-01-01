extends "res://assets/relief.gd"
## Create roof courses, carved arches, lanterns and masonry as a single mesh per kit.
var ashlar: Color
var roof: Color
var trim: Color
var lamp: Color

# One metre of dressed stone. The plinth descends below the moat surface.
func parapet(part: String) -> void:
	var dressed:=tint("ac9d89")
	var body:=dressed*.62
	block(-U*.19,Vector3(1.,1.26,.84),body*.63)
	block(U*.11,Vector3(.997,.22,.94),body*.84)
	block(U*.38,Vector3(.982,.293,.87),body)
	block(U*.568,Vector3(.996,.074,.947),body*.76)
	block(U*.626,Vector3(.996,.044,.933),trim*.56,3)
	block(U*.706,Vector3(.986,.116,.985),dressed*.71)
	if part=="merlon":
		block(U*.875,Vector3(.71,.227,.82),body)
		block(U*1.03,Vector3(.78,.086,.88),dressed*.76)
	elif part=="watch":
		block(U*.936,Vector3(.82,.36,.81),body*.86)
		block(U*1.133,Vector3(.92,.081,.92),trim*.73,3)
		block(U*1.226,Vector3(.99,.11,.99),dressed*.93)
		for j in 2:
			limb(U*(1.26+j*.076),U*(1.34+j*.076),.433-j*.13,.361-j*.134,trim*.64,8,3)
		limb(U*1.413,U*1.63,.181,.12,lamp,8,4)
		limb(U*1.621,U*1.814,.23,.012,trim*.86,8,3)
		for j in 4:
			var p:=spin(j*PI*.5)*.17
			limb(U*1.39+p,U*1.628+p*.81,.02,.015,trim*.49,4,3)

func post(x: float,z: float,h: float,r: float) -> void:
	var p := Vector3(x,0,z)
	for t in [0.,h-.22]:
		block(p+U*(t+.065),Vector3(3.2*r,.13,3.2*r),ashlar*.76)
		block(p+U*(t+.145),Vector3(2.6*r,.07,2.6*r),ashlar*1.17)
	for i in 6:
		var t := (h-.33)/6.
		limb(p+U*(.16+t*i),p+U*(.15+t*(i+1)),r*(1.1-i*.024),r*(1.06-i*.024),ashlar*rng.randf_range(.87,1.1),10,0)
	if r>.16:
		for j in 14:
			var d := spin(TAU*j/14.)
			limb(p+U*.27+d*r*1.07,p+U*(h-.29)+d*r*.92,.024,.021,ashlar*1.08,5,0)
		for ring in 3:
			limb(p+U*(h-.42+.085*ring),p+U*(h-.34+.085*ring),r*(1.09+.16*ring),r*(1.19+.16*ring),ashlar,16,0)
	for t in [.27,h*.76,h-.28]:
		limb(p+U*t,p+U*(t+.046),r*1.14,r*1.14,trim,10,3)

func window(p: Vector3,w: float,h: float) -> void:
	block(p,Vector3(w+.14,h+.15,.07),ashlar*.38)
	block(p+Z*.05,Vector3(w,h,.035),lamp,4)
	for t: float in [-.5,0.,.5]:
		block(p+X*w*t+Z*.09,Vector3(.041,h+.06,.07),trim,3)
		block(p+U*h*t+Z*.09,Vector3(w+.09,.041,.07),trim,3)
	block(p-U*(.5*h+.1)+Z*.13,Vector3(w+.28,.12,.31),ashlar)

# A fluted sample and its unfinished companion sit on the same counter as
# the town shop kit. Nothing projects into the stonecutter's standing space.
func stone_samples() -> void:
	var pale:=tint("ada89a")
	var grey:=tint("898a82")
	var iron:=tint("485161")
	var base:=Vector3(-.77,1.03,.182)
	block(base+U*.055,Vector3(.47,.11,.46),grey)
	limb(base+U*.11,base+U*.18,.225,.154,pale,10,0)
	limb(base+U*.18,base+U*.536,.151,.128,pale*.77,12,0)
	for i in 12:
		var d:=spin(i*TAU/12.)
		limb(base+d*.153+U*.17,base+d*.13+U*.521,.021,.017,pale,5,0)
	limb(base+U*.52,base+U*.64,.135,.223,pale,10,0)
	block(base+U*.68,Vector3(.48,.085,.47),pale)
	for i in 3:
		block(Vector3(.74,1.08+.102*i,.19-.019*i),Vector3(.55-.065*i,.091,.49),[grey,pale,ashlar][i])
	var rough:=Vector3(.729,1.42,.162)
	stone(rough,Vector3(.197,.144,.175),pale)
	# A polished tablet with a raised, graduated bronze square.
	block(Vector3(-.17,1.23,.03),Vector3(.45,.39,.092),grey*.56)
	block(Vector3(-.296,1.244,.099),Vector3(.044,.313,.029),trim,3)
	block(Vector3(-.157,1.112,.099),Vector3(.255,.043,.029),trim,3)
	for i in 4:
		block(Vector3(-.273,1.188+i*.056,.12),Vector3(.029,.009,.012),trim,3)
	# Punch and mallet, laid diagonally across the bench.
	limb(Vector3(-.32,1.057,.234),Vector3(.09,1.062,.402),.034,.014,iron,6,3)
	limb(Vector3(.198,1.077,.41),Vector3(.294,1.115,.051),.028,.026,tint("784124"),7,12)
	limb(Vector3(.144,1.132,.033),Vector3(.435,1.132,.113),.089,.095,iron,8,3)

func stone_badge(center: Vector3) -> void:
	# A bronze mallet and steel chisel, on a slate octagon.
	limb(center-Z*.113,center,.369,.376,trim,8,3)
	limb(center,center+Z*.042,.335,.329,tint("253745"),8,0)
	var mallet:=center+Z*.077
	var handle:=(X+U).normalized()
	var crossbar:=Vector3(-1.,1.,0.).normalized()
	limb(mallet-handle*.247,mallet+handle*.19,.039,.032,trim,7,3)
	for side: float in [-1.,1.]:
		var head:=mallet+handle*.159
		limb(head,head+crossbar*.132*side,.071,.08,trim,7,3)
	var point:=center+Z*.133
	limb(point+crossbar*.226,point-crossbar*.237,.045,.011,ashlar*1.7,6,0)
	limb(point+crossbar*.172,point+crossbar*.239,.047,.068,trim,7,3)

# A cast brass astrolabe recessed in the gable, with a lit stone at its centre.
func observatory(h:float) -> void:
	var core:=Vector3(0,h+.751,.672)
	for j in 32:
		var q:=TAU*j/32.
		var u:=TAU*(j+1)/32.
		var arm:=Vector3(cos(q),sin(q),0.)
		var following:=Vector3(cos(u),sin(u),0.)
		tri(core-Z*.034,core+arm*.435-Z*.034,core+following*.435-Z*.034,roof*.5)
		limb(core+arm*.458,core+following*.458,.027,.027,trim,5,3)
		limb(core+arm*.354,core+following*.354,.012,.012,trim,5,3)
		limb(core+arm*.39,core+arm*(.525 if j%4==0 else .444),.015,.009,trim,5,3)
		if j%4==0:
			limb(core+Z*.021+arm*.102,core+Z*.021+arm*.337,.046,.006,lamp*.62,5,4)
	limb(core-Z*.032,core+Z*.11,.144,.104,trim,10,3)
	limb(core+Z*.11,core+Z*.197,.106,.0,lamp,8,4)
	for s:float in [-1.,1.]:
		for i in 3:
			var foot:=Vector3(s*(.658+i*.225),h+.218,.639)
			var tip:=foot+U*(.61-.155*i)
			limb(foot,tip,.056,.028,roof,6,0)
			limb(foot+U*.032+Z*.052,tip+Z*.025,.023,.008,lamp*.77,6,4)

func shop(key: String,workshop:=false) -> void:
	if workshop:
		ashlar=tint("9b988a")
		roof=tint("4d6a71")
		trim=tint("bc8d53")
	var timber := tint("363355" if key=="arcana" else "63371e")
	var h := 2.24
	for i in 3:
		block(Vector3(0,i*.09,-.54),Vector3(3.31-.15*i,.11,2.27-.13*i),ashlar*(.62+i*.11))
	for x in [-1.21,1.21]:
		post(x,.21,h,.111)
		post(x,-1.31,h,.126)
		if workshop:
			block(Vector3(x,1.19,-.57),Vector3(.12,1.86,1.29),ashlar*.36)
			for row in 5:
				var joint:=.44 if row%2 else .81
				for span: Vector2 in [Vector2(0.,joint),Vector2(joint,1.25)]:
					var z:=-1.195+(span.x+span.y)*.5
					var stone_color:=ashlar*rng.randf_range(.72,1.29)
					block(Vector3(x,.436+row*.369,z),Vector3(.174,.35,span.y-span.x-.016),stone_color)
		else:
			block(Vector3(x,1.19,-.57),Vector3(.1,1.86,1.29),timber,12)
			for j in 8:
				block(Vector3(x, .36+.213*j,-.57),Vector3(.142,.198,1.25),timber*rng.randf_range(.75,1.6),12)
	block(Vector3(0,1.17,-1.32),Vector3(2.48,1.95,.16),timber,2)
	for x in [-.79,.79]:
		window(Vector3(x,1.42,-1.21),.51,.78)
	for i in 10:
		block(Vector3(-.99+i*.22,.61,.17),Vector3(.203,.78,.47),timber*rng.randf_range(.72,1.36),12)
	block(Vector3(0,.97,.17),Vector3(2.31,.12,.69),ashlar)
	if workshop:
		stone_samples()
	else:
		for i in 6:
			var center := Vector3(-.9+i*.36,1.04,.19)
			var pot := [roof,trim,ashlar*.71][i%3] as Color
			limb(center,center+U*.19,.1,.147,pot,9,0)
			limb(center+U*.19,center+U*.31,.147,.073,pot,9,0)
			limb(center+U*.31,center+U*.35,.082,.081,trim,9,3)
	block(Vector3(0,h,-.55),Vector3(3.21,.23,2.13),ashlar)
	for y in [h-.15,h+.12]:
		block(Vector3(0,y,-.55),Vector3(3.35,.058,2.21),trim,3)
	if not workshop:
		for side in [-1.,1.]:
			for f in 4:
				var at := Vector3(side*(.46+.19*f),1.92,.34)
				limb(at,at+U*.28,.013,.014,trim,6,3)
				limb(at-U*.22,at,.096,.153,roof if f%2==0 else ashlar,8,0)
	for i in 19:
		block(Vector3(-1.48+i*.164,h,.545),Vector3(.081,.13,.09),roof)
	var rise := {"royalia":.82,"arcana":1.72,"sylvan":1.19}.get(key,1.0) as float
	var half := 1.77
	for side: float in [-1.,1.]:
		for i in 8:
			var f := i/8.0
			var g := f+.132
			var a := Vector3(side*half*f,h+.16+rise*(1.-f),0)
			var b := Vector3(side*half*g,h+.16+rise*(1.-g),0)
			if key=="sylvan":
				a.y+=pow(f,4)*.32
				b.y+=pow(g,4)*.32
			for j in 11:
				var z := -1.85+.23*j
				var tone := roof*rng.randf_range(.64,1.28)
				face(a+Z*z,a+Z*(z+.226),b+Z*(z+.226),b+Z*z,tone)
				limb(a+Z*z,b+Z*z,.023,.033,tone*1.24,5,0)
			limb(a+Z*.68,b+Z*.68,.069,.068,trim,6,3)
			limb(a-Z*1.84,b-Z*1.84,.063,.065,trim,5,3)
		tri(Vector3(0,h+.14,.59),Vector3(side*1.77,h+.14,.59),Vector3(0,h+rise+.17,.59),ashlar*.76)
	limb(Vector3(0,h+rise+.18,-1.93),Vector3(0,h+rise+.18,.78),.086,.084,trim,10,3)
	if key=="arcana":
		observatory(h)
	elif workshop:
		stone_badge(Vector3(0,h+.414,.754))
	else:
		for j in 12:
			var v := spin(j*TAU/12.)
			var d := Vector3(v.x,v.z,0)
			var ctr := Vector3(0,h+.44,.67)
			limb(ctr+d*.07,ctr+d*.235,.031,.008,trim,5,3)
	if key!="royalia":
		for i in [0,.75,1.5]:
			var tip := Vector3(0,h+rise+.15,-i)
			limb(tip,tip+U*.71,.093,.005,trim,7,3)
	for s in [-1.,1.]:
		var p := Vector3(s*1.28,1.67,.65)
		limb(p,p+U*.46,.015,.015,timber)
		window(p,.175,.26)
		if key=="sylvan":
			# Flowering runners follow the two curved eaves.
			for i in 6:
				var vine := Vector3(s*1.74,h+.42,.51-i*.41)
				var bud: Vector3=vine-U*(.56+.18*cos(i*1.74))+X*s*.09
				limb(vine,bud,.021,.01,tint("496437"),5)
				spray(vine,-U*.57+X*s*.27,Z*.48,tint("77ae48"),0,.063)
				spray(bud+U*.28,-U*.45,Z*.47,tint("ff94b5"),3,.056)
		elif key=="arcana":
			var finial := Vector3(s*1.58,h+.31,.59)
			limb(finial-U*.27,finial,.14,.086,trim,7,3)
			jewel(finial+U*.22,.11,lamp)
		elif key=="royalia":
			# Acanthus leaves and gold sun medallions on the outer lintels.
			var corner := Vector3(s*1.54,h+.19,.62)
			for j in 5:
				var a := (j-2)*.46
				var d := Vector3(s*sin(a),cos(a),0)
				limb(corner,corner+d*(.45-.047*absi(j-2)),.064,.009,trim,5,3)
			limb(corner,corner+Z*.08,.085,.095,trim,9,3)

func arch(ruin: bool) -> void:
	for side in [-1.,1.]:
		post(side*1.62,0,2.54,.29)
		for j in 3:
			block(Vector3(side*1.62,.13+j*.15,0),Vector3(1.43-.17*j,.18,1.36-.16*j),ashlar*.87)
	for i in (5 if ruin else 17):
		for dir in ([-1.,1.] if ruin else [1.]):
			var a := PI*i/17.
			var b := PI*(i+.976)/17.
			var dx := Vector3(cos(a)*dir,sin(a),0)
			var dy := Vector3(cos(b)*dir,sin(b),0)
			var p := U*2.54
			var rad := 1.98 if i==8 else 1.88
			var col := ashlar*rng.randf_range(.68,1.08)
			for z in [-.29,.29]:
				face(p+dx*1.34+Z*z,p+dx*rad+Z*z,p+dy*rad+Z*z,p+dy*1.34+Z*z,col)
				limb(p+dx*1.78+Z*z,p+dy*1.78+Z*z,.035,.034,trim,5,3)
			for r in [1.34,rad]:
				face(p+dx*r-Z*.29,p+dx*r+Z*.29,p+dy*r+Z*.29,p+dy*r-Z*.29,col*.86)
	if not ruin:
		for i in 2:
			block(Vector3(0,4.48+i*.13,0),Vector3(4.5-.25*i,.14,.87),ashlar)
		tri(Vector3(-2.13,4.68,.39),Vector3(2.13,4.68,.39),Vector3(0,5.41,.39),roof)
		for side in [-1.,1.]:
			limb(Vector3(side*2.14,4.67,.42),Vector3(0,5.41,.42),.085,.09,trim,6,3)
		window(Vector3(0,4.91,.46),.25,.29)
		for i in 17:
			block(Vector3((i-8)*.233,4.61,.47),Vector3(.111,.176,.17),trim,3)
		for j in 3:
			var tip := Vector3((j-1)*2.01,5.36-abs(j-1)*.65,.45)
			limb(tip,tip+U*.38,.129,.015,trim,8,3)

# A darker base and uneven panes keep the crystal faceted even at noon.
# It shares the existing lantern material and adds no light or draw pass.
func crystal_lamp(y: float,r: float,h: float) -> void:
	var base:=U*y
	var colours: Array[Color]=[lamp*.071,lamp*.32,lamp.lerp(Color.WHITE,.24)*.75,lamp*.43,lamp*.95]
	var levels: Array[Vector3]=[base,base+U*h*.24,base+U*h*.49,base+U*h*.68,base+U*h]
	var radius: Array[float]=[.42*r,.89*r,r,.79*r,.025*r]
	st.set_uv2(Vector2.ZERO)
	st.set_uv(Vector2(0,4))
	for side in 8:
		var a:=spin(side*PI*.25)
		var b:=spin((side+1)*PI*.25)
		var light:=.66+.23*cos(side*2.3)+.16*sin(side*1.73)
		for j in 4:
			var n:=((levels[j+1]+a*radius[j+1])-(levels[j]+a*radius[j])).cross(b-a)
			st.set_normal(n.normalized())
			for i in [0,2,1,0,3,2]:
				var tier:=j+int(i==1 or i==2)
				var axis:=a if i<2 else b
				st.set_color(colours[tier]*light)
				st.add_vertex(levels[tier]+axis*radius[tier])
	var brass:=trim*.57
	limb(base-U*h*.06,base+U*h*.063,1.52*r,1.24*r,brass,8,3)
	limb(base+U*h*.052,base+U*h*.134,.86*r,1.18*r,trim,8,3)
	for side in 4:
		var axis:=spin(PI*side*.5)
		var knee:=levels[2]+axis*r*1.08
		limb(base+U*h*.08+axis*r*.92,knee,r*.154,r*.086,brass,5,3)
		limb(knee,levels[4]+axis*r*.089,r*.097,r*.066,trim,5,3)
	limb(levels[4]-U*h*.056,levels[4]+U*h*.065,r*.275,r*.023,brass,8,3)

func beacon() -> void:
	var wood := tint("5e3926")
	limb(Vector3.ZERO,U*.4,.25,.18,ashlar,8,0)
	limb(U*.38,U*2.62,.082,.065,wood,8)
	limb(U*2.41-X*.2,U*2.41+X*.77,.068,.059,trim,5,3)
	limb(U*2.03,U*2.4+X*.48,.041,.042,wood,5)
	limb(U*2.4+X*.52,U*2.09+X*.52,.017,.017,trim,4,3)
	var c := U*1.96+X*.52
	limb(c-U*.24,c+U*.11,.13,.17,lamp,6,4)
	limb(c+U*.1,c+U*.25,.24,.04,trim,6,3)
	limb(c-U*.32,c-U*.22,.055,.18,trim,6,3)
	for i in 6:
		var d := spin(i*TAU/6.)
		limb(c-U*.24+d*.13,c+U*.12+d*.17,.015,.019,trim,4,3)

func ring(y: float,r: float,w: float,paint: Color,kind: int) -> void:
	for i in 32:
		var a := spin(i*TAU/32.)
		var b := spin((i+1)*TAU/32.)
		limb(U*y+a*r,U*y+b*r,w,w,paint,6,kind)

func spring(part: String) -> void:
	var water := tint("366e74")
	for i in 3:
		limb(U*(i*.088),U*(.086+i*.088),1.16-i*.083,1.15-i*.083,ashlar*(.63+.16*i),20,0)
	limb(U*.254,U*.345,.92,.92,water,32,9)
	for j in 24:
		var d := spin(j*TAU/24.)
		var e := spin((j+.97)*TAU/24.)
		var c := ashlar*rng.randf_range(.74,1.13)
		face(U*.22+d*.98,U*.22+e*.98,U*.48+e*1.03,U*.48+d*1.03,c)
		face(U*.48+d*1.03,U*.48+e*1.03,U*.48+e*.88,U*.48+d*.88,c*1.18)
		face(U*.48+d*.88,U*.48+e*.88,U*.28+e*.86,U*.28+d*.86,c*.7)
		if j%3==0:
			limb(U*.35+d*.96,U*.35+d*1.08,.113,.044,trim,8,3)
	ring(.23,1.01,.04,trim,3)
	ring(.451,1.032,.021,trim,3)
	if part=="well":
		for i in 7:
			var o := spin(TAU*i/7.)*.53
			limb(o+U*.31,o+U*.47,.09,.107,tint("52744e"),8,0)
			limb(o+U*.47,o+U*.61,.081,.0,tint("ffe2cc"),6,0)
		return
	if part=="spire":
		post(0.,0.,2.26,.237)
		for i in 4:
			var d := spin(PI*i*.5)
			limb(U*1.86+d*.21,U*1.77+d*.44,.131,.072,trim,8,3)
			for j in 10:
				var f := j/10.
				var a := U*(1.77-1.43*f*f)+d*(.44+.29*f)
				var b := U*(1.77-1.43*(f+.1)*(f+.1))+d*(.44+.29*(f+.1))
				limb(a,b,.025,.026,water,5,9)
		limb(U*2.21,U*2.42,.28,.14,trim,12,3)
		crystal_lamp(2.41,.267,.81)
		return
	limb(U*.31,U*1.54,.195,.093,ashlar,16,0)
	for level in 2:
		var h := .94+.54*level
		var r := .54-.245*level
		limb(U*(h-.27),U*h,.122,r,ashlar,24,0)
		limb(U*h,U*(h+.019),r,r,water,24,9)
		ring(h,r,.036,trim,3)
		for i in 9:
			var d := spin((i+.49*level)*TAU/9.)
			var a := U*h+d*r
			for j in 7:
				var f := (j+1)/7.
				var b := U*(h-.604*f*f)+d*(r+.196*f)
				limb(a,b,.019,.016,water,5,9)
				a=b
	limb(U*1.49,U*1.73,.108,.029,trim,14,3)
	crystal_lamp(1.72,.104,.36)

func cloth_point(x: float,y: float) -> Vector3:
	return Vector3((x-.5)*1.15,2.95-y*(1.65-.26*absf(sin(x*PI*2.))),.098+.079*sin(x*18.+y*3.)+.21*y*y)

func standard() -> void:
	limb(Vector3.ZERO,U*.22,.29,.21,ashlar,10,0)
	limb(U*.19,U*3.18,.067,.044,trim,9,3)
	limb(U*3.16,U*3.44,.107,0.,trim,7,3)
	limb(U*2.99-X*.68,U*2.99+X*.68,.043,.042,trim,8,3)
	for side in [-1.,1.]:
		var o: Vector3 = U*2.99+X*.67*side
		limb(o,o+X*side*.16,.081,.017,trim,7,3)
		limb(o,o-U*.44,.022,.012,trim,6,3)
	for i in 14:
		for j in 8:
			for uv: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
				var q := (Vector2(i,j)+uv)/Vector2(14.,8.)
				st.set_normal(Vector3(.53*cos(q.x*18.+q.y*3.),.13,1.).normalized())
				st.set_uv(Vector2(q.y*q.y*.34,10.))
				st.set_uv2(q)
				st.set_color(roof*(.78+.25*cos(q.x*18.+q.y*3.)))
				st.add_vertex(cloth_point(q.x,q.y))

func rail() -> void:
	var step := Vector3(0,1.,-2.)
	for i in 9:
		var p := step*i/8.
		var tall := i%4==0
		var r := .103 if tall else .051
		limb(p,p+U*.84,r,r*.78,ashlar,8,0)
		if tall:
			block(p+U*.11,Vector3(.28,.21,.28),ashlar)
			block(p+U*.85,Vector3(.253,.13,.253),ashlar)
			limb(p+U*.93,p+U*1.14,.081,.0,trim,7,3)
	for t in [.16,.74,.82]:
		limb(U*t,U*t+step,.055,.055,trim if t>.8 else ashlar,8,3 if t>.8 else 0)

func market() -> void:
	var wood := tint("996539")
	for x in [-1.14,1.14]:
		for z in [-1.32,.4]:
			var foot := Vector3(x,0,z)
			limb(foot,foot+U*2.19,.067,.051,wood,8,12)
			for h in [.12,.86,1.93]:
				limb(foot+U*h,foot+U*(h+.058),.082,.082,trim,8,3)
	for i in 12:
		var x := -1.1+i*.2
		block(Vector3(x,.45,.27),Vector3(.191,.86,.46),wood*rng.randf_range(.7,1.1),12)
	block(Vector3(0,.89,.25),Vector3(2.56,.081,.79),wood,12)
	for i in 4:
		var p := Vector3(-.81+i*.54,.936,.28)
		var fruit := [tint("aa2421"),tint("879743"),tint("ec8535"),tint("855a86")][i] as Color
		for t in [-.24,.24]:
			block(p+Z*t,Vector3(.53,.14,.036),wood,12)
			block(p+X*t,Vector3(.034,.14,.48),wood,12)
		for k in 16:
			var base := p+X*(k%4-1.5)*.106+Z*(floori(k/4.)-1.5)*.107+U*rng.randf_range(.034,.12)
			limb(base,base+U*.072,.062,.045,fruit,7,0)
	for i in 13:
		var x := -1.43+i*.22
		var dye := roof*.62 if i%2==0 else tint("cbaa71")
		for j in 10:
			var f := j/10.
			var a := Vector3(x,2.04+.54*sin(PI*f),-1.55+2.3*f)
			var b := Vector3(x,2.04+.54*sin(PI*(f+.1)),-1.55+2.3*(f+.1))
			face(a,b,b+X*.22,a+X*.22,dye)
		var lip := Vector3(x,2.04,.75)
		face(lip,lip-U*.16,lip-U*.16+X*.22,lip+X*.22,dye)
		tri(lip-U*.16,lip-U*.26+X*.11,lip-U*.16+X*.22,dye)
		limb(lip-U*.26+X*.11,lip-U*.36+X*.11,.016,.03,trim,5,3)

func hearth() -> void:
	limb(Vector3.ZERO,U*.17,.46,.4,ashlar,12,0)
	limb(U*.17,U*.57,.29,.18,ashlar,12,0)
	limb(U*.52,U*.86,.22,.54,trim*.46,16,3)
	ring(.84,.53,.046,trim,3)
	for i in 12:
		var d := spin(i*TAU/12.)
		limb(d*.51+U*.83,d*.54+U*1.05,.044,.007,trim,5,3)
		var base := U*.84+d*rng.randf_range(.06,.34)
		var mid := base+U*rng.randf_range(.18,.32)+d*.071
		limb(base,mid,.111,.082,lamp,6,13)
		limb(mid,mid+U*rng.randf_range(.17,.57)-d*.17,.082,.0,lamp,6,13)

func jewel(p: Vector3,r: float,col: Color) -> void:
	limb(p-U*r*1.65,p,.005,r,col*.56,6,4)
	limb(p,p+U*r*1.84,r,.005,col,6,4)

# The same leaf atlas and emissive glass serve a flowering tree, a willow,
# and the taller, open-sided bower at fountains. All are single-surface meshes.
func bower(part: String) -> void:
	var plum := part=="plum"
	var willow := part=="willow"
	var wood := tint("ab7355" if plum else "987358")
	var canopy := tint("ca8ba4" if plum else ("619c80" if willow else "41876e"))
	if plum or willow:
		var bend := Vector3(.27,0,-.13) if plum else Vector3(-.31,0,.19)
		var fork := U*(1.34 if plum else 1.73)+bend
		limb(-U*.025,U*.47,.33,.19,wood,9)
		limb(U*.41,fork,.20,.14,wood,9)
		for i in 5:
			var d := spin(i*2.4)
			limb(d*rng.randf_range(.55,.79)-U*.04,U*.39+d*.13,.036,.14,wood)
		var top := -bend+U*(2.96 if plum else 4.42)
		limb(fork,top,.147,.047,wood)
		for i in 7:
			var d := spin(i*2.4)
			var start := fork.lerp(top,.12*i)
			var end := start+d*rng.randf_range(.85,1.39)*(1.-i*.06)+U*rng.randf_range(.43,.81)
			var elbow := start.lerp(end,.54)+spin(i*2.4+1.32)*.18-U*.16
			limb(start,elbow,.098,.069,wood)
			limb(elbow,end,.071,.021,wood,5)
			var tone := canopy*rng.randf_range(.81,1.23)
			if plum:
				crown(end,Vector3(.74,.49,.72),tone,true)
				# Short flowering spurs above the branch, dark leaves beneath.
				spray(elbow,end-elbow+d*.29,spin(i*2.4+PI*.5)*.81,tint("567d56"),0,.07)
				for j in 3:
					var across := spin(i*2.4+j*2.)
					spray(end,across*.55+U*.29,spin(i*2.4+j*2.+1.57)*.62,tint("ffe3db"),3,.091)
			else:
				crown(end,Vector3(.73,.61,.69),tone)
				for j in 6:
					var a := i*2.4+j*1.04
					var p := end+spin(a)*.26
					var width := spin(a+PI*.5)*rng.randf_range(.26,.42)
					var axis := spin(a)*.49-U*rng.randf_range(1.28,1.94)
					spray(p,axis,width,tone*rng.randf_range(.86,1.69),0,.19)
				if i%2==0:
					pendant(elbow,.77+i*.094,tint("9ff9d5"))
		crown(top,Vector3(.78,.62,.71),canopy*1.31,plum)
		return
	# Interlaced roots surround a spring. Keep the arch open.
	for i in 5:
		var a := i*TAU/5.
		var d := spin(a)
		var foot := d*.87+U*.32
		var elbow := spin(a+.22)*.77+U*1.52
		var fork := spin(a+.64)*.36+U*2.63
		var end := d*1.27+U*(3.22+.38*sin(i*4.))
		limb(d*1.21-U*.06,foot,.16,.21,wood)
		limb(spin(a-.51)*1.08-U*.05,foot,.069,.15,wood)
		limb(foot,elbow,.219,.144,wood)
		limb(elbow,fork,.15,.09,wood)
		limb(fork,end,.11,.043,wood)
		limb(elbow.lerp(fork,.52),spin(a-TAU/5.+.64)*.36+U*2.63,.058,.04,trim,5,3)
		crown(end,Vector3(1.03,.74,.97),tint("559e80" if i%2 else "86b556"))
		crown(end+d*.33-U*.24,Vector3(.51,.49,.53),tint("ffa47e"),true)
		pendant(end,.82+.25*cos(i*2.4),tint("ffce76"))
	crown(U*3.83,Vector3(1.48,1.13,1.43),canopy)
	var water := tint("61bcbe")
	limb(-U*.04,U*.25,.77,.83,ashlar,21,0)
	limb(U*.24,U*.37,.77,.71,water,23,9)
	ring(.38,.74,.045,trim,3)
	limb(U*.37,U*1.02,.30,.11,ashlar,8,0)
	limb(U*.98,U*1.19,.15,.39,trim,12,3)
	limb(U*1.185,U*1.215,.36,.373,water,14,9)
	for i in 5:
		var d := spin((i+.5)*TAU/5.)
		var side := spin((i+.5)*TAU/5.+PI*.5)
		var base := U*1.18+d*.19
		var tip := base+U*.34+d*.17
		for sign_x in [-1.,1.]:
			tri(base,base+U*.145+side*.145*sign_x,tip,trim,3)
		for j in 4:
			var t := j*.25
			var a := U*(1.26-.89*t*t)+d*(.26+.31*t)
			var b := U*(1.26-.89*(t+.25)*(t+.25))+d*(.26+.31*(t+.25))
			limb(a,b,.031,.035,water,4,9)
	jewel(U*1.39,.14,lamp)

func pendant(p: Vector3,drop: float,col: Color) -> void:
	var bud := p-U*drop
	limb(p,bud,.017,.011,trim,4,3)
	limb(bud+U*.24,bud+U*.137,.027,.10,trim,6,3)
	jewel(bud,.094,col)
	limb(bud-U*.107,bud-U*.18,.09,.032,trim,6,3)

func orrery() -> void:
	for i in 4:
		limb(U*i*.14,U*(i+1)*.14,1.-i*.14,.96-i*.14,ashlar*.61,8,0)
	ring(.58,.55,.04,trim,3)
	limb(U*.55,U*1.34,.49,.21,roof,8,0)
	jewel(U*2.36,.39,lamp)
	for j in 3:
		var tilt := Basis(U,j*2.09)*Basis(X,.58+j*.38)
		var r := 1.33-.19*j
		for i in 32:
			var a := U*2.36+tilt*spin(TAU*i/32.)*r
			var b := U*2.36+tilt*spin(TAU*(i+1)/32.)*r
			limb(a,b,.038,.038,trim if j!=1 else lamp,5,3 if j!=1 else 4)
			if i%8==0:
				jewel(a,.105,lamp)
	for i in 6:
		var d := spin(i*TAU/6.)
		limb(d*.71,d*.89+U*1.35,.16,.012,trim,5,3)

func regalia(elf: bool,smith: bool) -> void:
	var cloth := tint(("265941" if smith else "509059") if elf else ("38317d" if smith else "4764aa"))
	limb(U*.15,U*1.03,.42,.224,cloth,14,0)
	limb(U*.13,U*.18,.43,.42,trim,14,3)
	limb(U*1.25,U*1.47,.406,.205,cloth,12,0)
	limb(U*1.24,U*1.28,.415,.40,trim,12,3)
	var rod := X*(.52 if smith else -.52)+Z*.16
	limb(rod,rod+U*1.83,.033,.026,trim,7,3)
	jewel(rod+U*1.94,.126,lamp)
	if elf:
		for i in 12:
			var d := spin(i*TAU/12.)
			limb(d*.166+U*1.66,d*.29+U*(1.83+.12*cos(i*2.1)),.068,.004,trim if i%2 else cloth,5,3)
			spray(rod+U*1.77,d*.245+U*.31,spin(i*TAU/12.+PI*.5)*.17,cloth,0,.01)
	else:
		limb(U*1.695,U*1.745,.41,.28,cloth,14,0)
		limb(U*1.745,U*2.15+X*.135,.24,.005,cloth,10,0)
		limb(U*1.75,U*1.79,.25,.23,trim,12,3)
		ring(1.94,.226,.017,lamp,4)

# Only the roadside patrol wagon is overturned. The two market wagons
# remain intact. A cut rim and sheared axle expose the wheel that came off.
func wheel(center: Vector3,frame: Basis,broken := false,underside := false) -> void:
	var wood:=tint("ac7140")
	var iron:=tint("5a6269")
	var radius:=.227
	var segments:=8 if underside else 16
	for i in segments:
		if broken and i in [5,6,7]:
			continue
		var a:=frame*Vector3(cos(TAU*i/segments),sin(TAU*i/segments),0)
		var b:=frame*Vector3(cos(TAU*(i+1)/segments),sin(TAU*(i+1)/segments),0)
		limb(center+a*radius,center+b*radius,.026,.026,wood,5,12)
		if not underside:
			limb(center+a*(radius+.018),center+b*(radius+.018),.011,.011,iron,4,3)
		if i%2==0:
			limb(center,center+a*(radius-.01),.021,.013,wood,4,12)
	var axis:=frame.z
	limb(center-axis*.044,center+axis*.062,.058,.061,trim,8,3)
	limb(center+axis*.061,center+axis*.079,.044,.034,iron,8,3)

func wreck() -> void:
	var wood:=tint("985e36")
	var oak:=tint("5c341e")
	var base:=Vector3(-.092,.393,.081)
	var frame:=Basis(X,-1.272)
	var up:=frame.y
	var side:=frame.z
	for n in range(-3,4):
		var row:=base+side*.092*n
		var end:=.598 if n<1 else rng.randf_range(.344,.507)
		limb(row-X*.635,row+X*end,.066,.061,wood,4,12)
	for s: float in [-1.,1.]:
		var rail:=base+side*.29*s
		for i in 3:
			var a:=rail+up*(.076+i*.091)
			limb(a-X*.596,a+X*(.52 if s<0. else .413-.105*i),.064,.058,wood,4,12)
		for d: float in [-.53,-.184,.27]:
			var tip:=up*(.344 if d<0. else .225)
			limb(rail+X*d,rail+X*d+tip,.041,.036,oak,5,12)
			limb(rail+X*d+tip*.82,rail+X*d+tip*.94,.044,.044,trim,5,3)
		var hub:=base+X*.387*s-up*.136
		limb(hub-side*.388,hub+side*(.45 if s<0. else .26),.048,.039,oak,6,12)
		wheel(hub-side*.355,frame,false,true)
		var clamp_at:=base+X*.276*s-up*.062
		limb(clamp_at-side*.3,clamp_at+side*.307,.021,.024,tint("434653"),4,3)
		for v: float in [-1.,1.]:
			var peg:=clamp_at+side*.216*v
			limb(peg,peg-up*.042,.028,.021,trim,5,3)
		if s<0.:
			wheel(hub+side*.355,frame)
	wheel(Vector3(.46,.225,.406),Basis(X,-.516),true)
	# Bent hoops and a split, sagging canvas over the back half.
	for i in 10:
		var a:=PI*i/10.
		var b:=PI*(i+1)/10.
		var p:=base+up*(.32+.34*sin(a))+side*.319*cos(a)
		var q:=base+up*(.32+.34*sin(b))+side*.319*cos(b)
		limb(p-X*.547,q-X*.547,.025,.025,trim,5,3)
		limb(p-X*.091,q-X*.091,.021,.021,oak,5,12)
		var sag:=up*(.036+.07*sin(a))
		var torn:=.18 if i in [1,3,6] else -.062
		var cloth:=tint("376761") if i in [2,3] else tint("ceb58a")
		face(p-X*.544,p-X*.264-sag,q-X*.264-sag,q-X*.544,cloth)
		face(p-X*.264-sag,p+X*torn,q-X*.095,q-X*.264-sag,cloth)
	limb(Vector3(.06,.18,.26),Vector3(.564,.016,-.298),.046,.018,wood,5,12)
	limb(Vector3(-.59,.026,.44),Vector3(.155,.025,.57),.04,.026,oak,4,12)
	# A torn red pennant beside the wounded scout.
	var pennon:=Vector3(.08,.886,-.109)
	limb(base+up*.1,pennon+U*.27,.026,.014,oak,6,12)
	tri(pennon,pennon+U*.235,pennon-X*.345+U*.112,tint("be3124"),12)
	tri(pennon+U*.081,pennon-X*.242+Z*.043,pennon-X*.106+U*.146,roof*.75,12)

# The same brass clasps mark a vaultable edge in every biome. Keep their
# highest point below the 0.50 m cutout threshold in scatter.gdshader.
func saddle(x: float,path: Array[Vector3],width: float,col: Color,kind: int) -> void:
	var l:=X*(x-width*.5)
	var r:=X*(x+width*.5)
	for j in path.size()-1:
		face(path[j]+l,path[j]+r,path[j+1]+r,path[j+1]+l,col,kind)

func seal(at: Vector3) -> void:
	var points: Array[Vector3]=[-X*.171,-Z*.116,X*.171,Z*.116]
	for i in 4:
		var a:=points[i]
		var b:=points[(i+1)%4]
		face(at+a,at+a*.65+U*.022,at+b*.65+U*.022,at+b,trim*(.98+.049*i),3)
		tri(at+a*.65+U*.022,at+U*.051,at+b*.65+U*.022,tint("9b6526")*(.58+.23*i),4)

func sill(key: String) -> void:
	var foot:=tint({"wasteland":"493e43","sands":"468477","cave":"696576","frostvalley":"64788c"}[key])
	var top:=tint({"wasteland":"957064","sands":"adc39f","cave":"ad9c9d","frostvalley":"9ab6c9"}[key])
	var rim: Array[Vector3]=[
		Vector3(0,-.025,.16),Vector3(0,.111,.183),Vector3(0,.292,.155),
		Vector3(0,.344,.112),Vector3(0,.344,-.124),Vector3(0,.283,-.164),
		Vector3(0,.115,-.183),Vector3(0,-.025,-.156)]
	for j in rim.size()-1:
		var a:=rim[j]
		var b:=rim[j+1]
		var color:=top if j==3 else (foot.lerp(top,.42) if j in [2,4] else foot*.76)
		face(a-X*.491,a+X*.491,b+X*.491,b-X*.491,color)
		for side: float in [-1.,1.]:
			var end:=X*.491*side
			if side<0.:
				tri(a+end,b+end,end+U*.18,foot*.69)
			else:
				tri(b+end,a+end,end+U*.18,foot*.69)
	var leather: Array[Vector3]=[]
	var copper: Array[Vector3]=[]
	for v in rim:
		leather.append(v*Vector3(1.,1.041,1.147))
		copper.append(v*Vector3(1.,1.067,1.195))
	for side: float in [-1.,1.]:
		block(Z*.173*side+U*.225,Vector3(.977,.035,.029),trim*.64,3)
		saddle(.321*side,leather,.128,tint("5a4641"),3)
		saddle(.321*side,copper,.051,trim*.79,3)
	sill_detail(key)
	seal(U*.347)

# All accents use the existing atlas and share the one-metre rail's surface.
func sill_detail(key: String) -> void:
	for side:float in [-1.,1.]:
		var normal:=Z*side
		var front:=normal*.19
		if key=="frostvalley":
			# Wind packs snow against the strap and leaves the seal exposed.
			var snow:=tint("e1f1ff")
			var a:=X*.176*side+U*.346
			var b:=X*.391*side+U*.406
			var c:=X*.49*side+U*.362
			for edge:float in [-1.,1.]:
				var rim:=Z*edge
				face(a,a+rim*.113,b+rim*.139,b,snow,11)
				face(b,b+rim*.139,c+rim*.12,c,snow*.92,11)
				face(a+rim*.113,a+rim*.155-U*.054,b+rim*.182-U*.09,b+rim*.139,snow*.78,11)
			for k in 3:
				var start:=front+U*.328+X*(.309+.058*k)*side
				limb(start,start-U*(.104+.047*(k%2)),.025,.002,tint("bce6ff"),4,15)
		elif key=="wasteland":
			# Broken lines of glassy lava, backed by charred basalt.
			var a:=front-X*.43+U*.126
			for k in 6:
				var b:=front+X*(-.43+.143*(k+1))+U*(.13+.058*sin(2.7*k))
				face(a-U*.029,a+U*.029,b+U*.026,b-U*.026,tint("241527"))
				face(a+normal*.004-U*.012,a+normal*.004+U*.012,b+normal*.004+U*.008,b+normal*.004-U*.008,tint("c9400f"),4)
				a=b
		elif key=="sands":
			# Overlapping shell scales, cut from weathered blue-green metal.
			for j in 5:
				var center:=front+X*(j-2)*.099+U*.222
				var lip:=center-U*(.092+.037*(j%2))+normal*.024
				tri(center-X*.073,center,lip,tint("3d8b86"),3)
				tri(center,center+X*.073,lip,tint("93c3a5"),3)
				limb(center-X*.068,lip,.009,.009,trim,4,3)
		else:
			var basalt:=tint("393845")
			block(front+U*.111,Vector3(.99,.073,.038),basalt,3)
			for x:float in [-.34,0.,.34]:
				var p:=front+U*.118+X*x
				limb(p,p+normal*.047,.061,.041,trim,6,3)
				limb(p+normal*.047,p+normal*.051,.027,.022,tint("ecc57b"),5,3)

func weave(side:float,elm:bool) -> void:
	var tint_leaf:=tint("72aa54" if elm else "517957")
	var origin:=X*.36*side+U*.065
	var last:=origin
	for j in 7:
		var arc:=j*.56
		var node:=origin+Z*side*sin(arc)*.185+U*(.169-.16*cos(arc))-X*side*.026*j
		limb(last,node,.021,.017,tint("79613b"),4)
		last=node
		if j<1:
			continue
		var across:=X*side*(.11 if j%2 else -.113)
		var tip:=node+across+Z*side*.044+U*(.044 if j>3 else .079)
		var mid:Vector3=node.lerp(tip,.48)+U*.015
		var wing:=Z*side*.042+U*.033
		face(node,mid-wing,tip,mid+wing,tint_leaf*(.85+.072*j),15)
		if j==4 and elm:
			limb(mid,mid+U*.044,.037,.011,tint("edb9bd"),5,16)

func hurdle(key: String) -> void:
	var oak:=tint({"grassland":"986446","greenmarch":"856344","shadowmoor":"755748","elfwood":"7c5337"}.get(key,"926347"))
	var fittings:=tint({"greenmarch":"699489","elfwood":"91aa67","shadowmoor":"754838","tower":"a6a1c4"}.get(key,"c99b53"))
	var p:=U*.305
	limb(p-X*.497,p+X*.497,.134,.117,oak,9)
	limb(p-X*.492,p-X*.499,.131,.108,oak*1.43,9,12)
	var brace:=X*-.386
	limb(brace-U*.027,brace+U*.478,.098,.075,oak*.54,7)
	limb(brace+U*.419,brace+U*.49,.093,.084,fittings,7,3)
	limb(brace-U*.014,brace+U*.101,.109,.094,oak*.38,7)
	for side: float in [-1.,1.]:
		var grip:=p+X*.237*side
		limb(grip-X*.061,grip+X*.061,.144,.144,tint("493632"),9,3)
		limb(grip-X*.026,grip+X*.026,.154,.154,fittings,9,3)
		if key in ["elfwood","greenmarch"]:
			weave(side,key=="elfwood")
		elif key=="grassland":
			# Hemp lashings cross the grain and loop around the worn hide.
			for k:float in [-1.,1.]:
				var a:=grip+X*k*.048+U*.153
				for j in range(1,11):
					var angle:=j*TAU/10.
					var b:=grip+X*k*.048*cos(angle*2.)+(.153+.004*k)*(U*cos(angle)+Z*sin(angle))
					limb(a,b,.012,.012,tint("e9c483")*(.84+.12*k),4,12)
					a=b
		elif key=="tower":
			block(grip-U*.153,Vector3(.158,.344,.26),tint("504763"))
			block(grip-U*.204,Vector3(.19,.045,.31),fittings,3)
		else:
			# Chains sag below the wet timber.
			var prev:=grip+Z*side*.13
			for j in range(1,8):
				var at:=grip+Z*side*.135-X*side*(.474*j/7.)-U*.202*sin(PI*j/7.)
				limb(prev,at,.017,.018,fittings,5,3)
				limb(prev-U*.038,at-U*.038,.009,.009,fittings,4,3)
				limb(prev,prev-U*.038,.012,.012,fittings,4,3)
				prev=at
	limb(p-X*.122,p+X*.128,.132,.135,tint("5a3b28"),8,3)
	seal(p+U*.134)

func model(part: String,key: String) -> Mesh:
	var code := key+"_"+part
	if meshes.has(code):
		return meshes[code]
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed=code.hash()
	ashlar=tint({"royalia":"d7ba93","sylvan":"dbca98","arcana":"a5abc8","tower":"a39799","sands":"8ea39e","wasteland":"665655","cave":"746757"}.get(key,"ac9d88"))
	roof=tint({"sylvan":"1a7354","arcana":"304677","wasteland":"6b3029"}.get(key,"ac482a"))
	lamp=tint({"sylvan":"aaffab","arcana":"a0cbff","tower":"e2aaff","sands":"65deff"}.get(key,"ffad43"))
	trim=tint("d59d50")
	match part:
		"bower","willow","plum": bower(part)
		"parapet","merlon","watch": parapet(part)
		"orrery": orrery()
		"herbalist","forger": regalia(key=="sylvan",part=="forger")
		"hurdle": hurdle(key)
		"sill": sill(key)
		"wreck": wreck()
		"market": market()
		"brazier": hearth()
		"standard": standard()
		"rail": rail()
		"spring","well","spire": spring(part)
		"shop","stone_shop": shop(key,part=="stone_shop")
		"arch","ruin": arch(part=="ruin")
		"beacon": beacon()
		"plinth":
			post(0,0,2.25,.24)
			crystal_lamp(2.28,.211,.545)
		"fence":
			for i in [-1,0,1]:
				limb(X*i*1.31,U*.87+X*i*1.31,.062,.05,tint("644433"))
			for h in [.27,.66]:
				limb(U*h-X*1.38,U*h+X*1.38,.063,.066,tint("896145"))
	st.index()
	meshes[code]=st.commit()
	return meshes[code]
