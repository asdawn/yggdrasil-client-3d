extends "res://assets/relief.gd"
## A single oak-and-iron body, four instances of the same moving wheel,
## and a separate beacon so the captive is still visible from above.
var oak:=tint("9f623d")
var iron:=tint("495164")
var brass:=tint("c69654")
var amber:=tint("ffb458")*.69
var mint:=tint("58ffcd")*.55

func part(kind:String) -> Mesh:
	var key:="rescue_"+kind
	if meshes.has(key):
		return meshes[key]
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed=7831
	match kind:
		"body": coachwork()
		"wheel": wheel()
		"beacon": seal()
		"wreath": wreath()
	st.index()
	meshes[key]=st.commit()
	return meshes[key]

func wheel() -> void:
	# The tyre, rim and cap share one axle. Spokes stop at the inside rim.
	for i in 10:
		var p:=U*cos(TAU*i/10.)+Z*sin(TAU*i/10.)
		limb(p*.061,p*.32,.031,.022,oak,5,12)
		limb(X*.067+p*.302,X*.091+p*.302,.016,.016,brass,6,3)
	for i in 32:
		var v:=U*cos(TAU*i/32.)+Z*sin(TAU*i/32.)
		var w:=U*cos(TAU*(i+1)/32.)+Z*sin(TAU*(i+1)/32.)
		var a:=X*.062
		face(a+v*.376,a+w*.376,-a+w*.376,-a+v*.376,iron,3)
		face(a+v*.272,-a+v*.272,-a+w*.272,a+w*.272,oak*.5,12)
		for side in [-1,1]:
			var edge:Vector3=a*side
			face(edge+v*.272,edge+v*.35,edge+w*.35,edge+w*.272,oak,12)
			face(edge+v*.35,edge+v*.376,edge+w*.376,edge+w*.35,brass,3)
	limb(-X*.086,X*.09,.112,.112,iron,10,3)
	limb(X*.09,X*.14,.083,.061,brass,8,3)

func lantern(p:Vector3) -> void:
	limb(p-U*.19,p-U*.11,.055,.115,brass,8,3)
	limb(p-U*.11,p+U*.13,.094,.089,amber,8,4)
	for i in 4:
		var edge:=p+spin(i*PI*.5)*.094
		limb(edge-U*.11,edge+U*.13,.013,.013,iron,5,3)
	limb(p+U*.13,p+U*.22,.13,.047,brass,8,3)
	limb(p+U*.22,p+U*.29,.023,.023,iron,5,3)

func coachwork() -> void:
	for i in range(-3,4):
		block(Vector3(i*.2,.571,0),Vector3(.196,.125,2.14),oak*rng.randf_range(.78,1.1),12)
	for z:float in [-.69,.69]:
		limb(Vector3(-.87,.38,z),Vector3(.87,.38,z),.071,.071,iron,8,3)
		block(Vector3(0,.44,z),Vector3(1.51,.14,.19),oak*.73,12)
	for side:int in [-1,1]:
		for h:float in [.697,2.4]:
			block(Vector3(side*.691,h,0),Vector3(.135,.143,2.14),oak,12)
			block(Vector3(0,h,side*.994),Vector3(1.43,.143,.136),oak,12)
			block(Vector3(side*.762,h-.039,0),Vector3(.016,.031,2.14),brass,3)
			block(Vector3(0,h-.039,side*1.067),Vector3(1.49,.031,.016),brass,3)
		for z:float in [-.992,.992]:
			var at:=Vector3(side*.69,0,z)
			block(at+U*1.54,Vector3(.122,1.96,.122),oak*.65,12)
			for y:float in [.69,.89,2.21,2.39]:
				block(at+U*y,Vector3(.154,.092,.155),iron,3)
				limb(at+U*y+X*side*.077,at+U*y+X*side*.114,.035,.018,brass,6,3)
			limb(at+U*2.44,at+U*2.63,.096,.011,brass,6,3)
		for i in range(-2,3):
			var q:=Vector3(side*.69,0,i*.31)
			limb(q+U*.73,q+U*2.37,.029,.026,iron,7,3)
			for y:float in [.87,2.21]:
				limb(q+U*y,q+U*(y+.069),.046,.047,brass,7,3)
		for j in range(-1,2):
			var q:=Vector3(j*.327,0,side*.993)
			limb(q+U*.73,q+U*2.37,.027,.027,iron,7,3)
		var previous:=Vector3(-.69,2.4,side*.994)
		for i in range(1,17):
			var next:=Vector3(-.69*cos(PI*i/16.),2.4+.35*sin(PI*i/16.),side*.994)
			limb(previous,next,.046,.046,iron,6,3)
			previous=next
		var hook:=Vector3(side*.86,2.38,-.958)
		limb(hook-X*side*.22,hook,.042,.035,brass,6,3)
		lantern(hook-U*.29)
		# Runners taper toward the tow bar.
		limb(Vector3(.54*side,.48,-.94),Vector3(.44*side,.26,-1.63),.07,.047,oak,6,12)
	limb(Vector3(-.52,.26,-1.63),Vector3(.52,.26,-1.63),.06,.06,iron,7,3)
	# Door escutcheon, keyhole and two visible hinges.
	for y:float in [.98,2.082]:
		limb(Vector3(-.64,y,1.016),Vector3(-.25,y,1.016),.047,.021,brass,6,3)
	limb(Vector3(0,1.36,.998),Vector3(0,1.36,1.065),.161,.131,brass,6,3)
	limb(Vector3(0,1.36,1.064),Vector3(0,1.36,1.077),.081,.081,iron,8,3)
	block(Vector3(0,1.342,1.082),Vector3(.026,.072,.012),brass,3)

func seal() -> void:
	# Pendant faces the camera azimuth even with reduced motion.
	for i in 4:
		var p:=U*cos(i*PI*.5)*.233+X*sin(i*PI*.5)*.156
		var q:=U*cos((i+1)*PI*.5)*.233+X*sin((i+1)*PI*.5)*.156
		limb(p,q,.018,.018,brass,6,3)
		tri(p*.7,q*.7,Z*.077,mint*(1.17 if i%2 else .76),4)
		tri(q*.7,p*.7,-Z*.077,mint,4)
	limb(-U*.245,-U*.346,.051,.002,brass,6,3)

func wreath() -> void:
	# Open laurel leaves distinguish the dialogue point from an attack circle.
	for side:int in [-1,1]:
		for n in 13:
			var a:=spin(PI*.25+side*(.13+n*.218))
			var b:=spin(PI*.25+side*(.13+(n+1)*.218))
			var p:=U*.037
			face(p+a*.735,p+b*.735,p+b*.76,p+a*.76,brass,3)
			var tangent:=(b-a).normalized()
			var tip:=p+a*.884+tangent*.176
			var edge:=p+a*.859+tangent*.044
			tri(p+a*.757,edge,tip,mint*.82,4)
			tri(p+a*.757,tip,p+a*.786+tangent*.143,mint*.39,4)
