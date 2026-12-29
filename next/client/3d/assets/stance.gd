extends RefCounted
## Five playable human rigs. Authored ankle placements and a pole toward the
## toes determine the resting knee, independently of the actor's height.
var hip := Vector3.ZERO
var yaw := 0.
var tempo := 1.
var angles := PackedVector3Array()
var bare := PackedVector3Array()
var planted := {}

func _init(id: String, rig) -> void:
	angles.resize(rig.rest.size())
	var feet: Array
	var pose: Dictionary
	match id:
		"paladin":
			tempo=.87
			hip=Vector3(-.024,-.038,-.011)
			yaw=-.26
			feet=[Vector3(-.218,-.48,-.141),Vector3(.187,.09,.124)]
			pose={
				"Spine":Vector3(.064,.05,-.027),"Chest":Vector3(-.068,-.04,.045),
				"Head":Vector3(.025,.24,-.024),"Arm_R":Vector3(.131,-.11,-.072),
				"Elbow_R":Vector3(.036,0,0),"Hand_R":Vector3(.723,.356,.085),
				"Arm_L":Vector3(-.075,.036,.079),"Elbow_L":Vector3(-.057,-.12,0),
				"Hand_L":Vector3(.12,.056,.02),"Tabard":Vector3(-.225,0,0)}
		"swordswoman":
			hip=Vector3(.051,-.032,-.016)
			yaw=.235
			feet=[Vector3(-.132,-.18,.107),Vector3(.145,.27,-.105)]
			pose={
				"Spine":Vector3(.025,-.044,.055),"Chest":Vector3(-.049,.061,-.084),
				"Head":Vector3(.044,-.202,.092),"Arm_R":Vector3(.074,-.37,-.095),
				"Elbow_R":Vector3(.055,-.115,0),"Hand_R":Vector3(.763,.154,.092),
				"Arm_L":Vector3(.319,.182,.083),"Elbow_L":Vector3(.116,-.24,-.08),
				"Hand_L":Vector3(.214,-.21,-.102),"Tabard":Vector3(-.206,0,0)}
		"wizard":
			tempo=.74
			hip=Vector3(.025,-.029,-.014)
			yaw=.17
			feet=[Vector3(-.163,-.15,.072),Vector3(.155,.35,-.081)]
			pose={
				"Spine":Vector3(.097,-.013,.028),"Chest":Vector3(.016,.031,-.056),
				"Head":Vector3(-.056,-.156,.016),"Arm_R":Vector3(-.152,-.085,-.046),
				"Elbow_R":Vector3(.127,-.085,0),"Hand_R":Vector3(.224,.145,.044),
				"Arm_L":Vector3(.149,0,.045),"Elbow_L":Vector3(-.074,-.145,0),
				"Hand_L":Vector3(.165,-.304,-.168)}
		"moon":
			tempo=.91
			hip=Vector3(-.028,-.022,-.017)
			yaw=-.194
			feet=[Vector3(-.123,-.41,-.093),Vector3(.129,.11,.063)]
			pose={
				"Spine":Vector3(.036,.057,-.055),"Chest":Vector3(-.065,-.048,.077),
				"Head":Vector3(.064,.146,-.094),"Arm_R":Vector3(-.065,.133,-.053),
				"Elbow_R":Vector3(-.157,.175,0),"Hand_R":Vector3(.326,-.082,.103),
				"Arm_L":Vector3(-.074,.024,.19),"Elbow_L":Vector3(-.658,-.066,0),
				"Hand_L":Vector3(.071,-.074,-1.034)}
		"assassin":
			tempo=1.14
			hip=Vector3(.013,-.079,-.025)
			yaw=-.373
			feet=[Vector3(-.257,-.55,-.196),Vector3(.241,.12,.145)]
			pose={
				"Spine":Vector3(.198,.066,.035),"Chest":Vector3(.053,-.039,-.071),
				"Head":Vector3(-.135,.325,.029),"Arm_R":Vector3(.19,.083,-.116),
				"Elbow_R":Vector3(-.115,-.041,-.092),"Hand_R":Vector3(.56,-.189,-.171),
				"Arm_L":Vector3(-.145,-.127,.176),"Elbow_L":Vector3(-.421,-.327,0),
				"Hand_L":Vector3(-.283,-.44,-.29)}
	for key in pose:
		angles[rig.socket[key]]=pose[key]
	angles[rig.socket.Hips]=Vector3(0,yaw,0)
	# The generated characters have the same proportions but distinct scales.
	var scale: float=rig.rest_world[rig.socket.Hips].origin.y/.973
	hip*=scale
	plant(rig,"_R",feet[0]*Vector3(scale,1.,scale))
	plant(rig,"_L",feet[1]*Vector3(scale,1.,scale))
	bare=angles.duplicate()
	if id in ["moon","wizard"]:
		bare[rig.socket.Arm_R]=Vector3(.31,-.146,-.012)
		bare[rig.socket.Elbow_R]=Vector3(.349,.19,0)
		bare[rig.socket.Hand_R]=Vector3(.218,.33,.04)
	else:
		bare[rig.socket.Hand_R]=Vector3(.19,.075,0)
		if id=="paladin":
			bare[rig.socket.Arm_L]=Vector3(.26,.052,.126)
			bare[rig.socket.Elbow_L]=Vector3(.147,-.088,-.028)
			bare[rig.socket.Hand_L]=Vector3(.215,-.17,-.04)
		elif id=="swordswoman":
			angles[rig.socket.Arm_L]=Vector3(-.046,.082,.135)
			angles[rig.socket.Elbow_L]=Vector3(-.064,-.052,-.028)
			angles[rig.socket.Hand_L]=Vector3(.117,.086,.019)
		elif id=="assassin":
			bare[rig.socket.Elbow_L]=Vector3(-.048,-.008,0)
			bare[rig.socket.Hand_L]=Vector3(.157,-.18,-.037)

func plant(rig,suffix: String,foot: Vector3) -> void:
	var thigh: int=rig.socket["Thigh"+suffix]
	var knee: int=rig.socket["Knee"+suffix]
	var ankle: int=rig.socket["Foot"+suffix]
	var hips:=Basis(Vector3.UP,yaw)
	var start: Vector3=hip+rig.rest_world[rig.socket.Hips].origin+hips*rig.rest[thigh].origin
	var axis:=Basis(Vector3.UP,foot.y)
	var target:=Vector3(foot.x,rig.rest_world[ankle].origin.y,foot.z)
	var upper: Vector3=rig.rest[knee].origin
	var lower: Vector3=rig.rest[ankle].origin
	var length:=start.distance_to(target)
	assert(length<upper.length()+lower.length())
	var line:=start.direction_to(target)
	var pole:=axis.z.slide(line).normalized()
	var along:=(length*length+upper.length_squared()-lower.length_squared())/(2.*length)
	var bend:=start+line*along+pole*sqrt(maxf(0.,upper.length_squared()-along*along))
	var up:=Basis(Quaternion((axis*upper).normalized(),start.direction_to(bend)))*axis
	var down:=Basis(Quaternion((axis*lower).normalized(),bend.direction_to(target)))*axis
	planted[thigh]=hips.transposed()*up
	planted[knee]=up.transposed()*down
	planted[ankle]=down.transposed()*axis
	var flap: String="Apron"+suffix
	if rig.socket.has(flap):
		angles[rig.socket[flap]]=Vector3(-maxf(.067,(bend.z-start.z)*1.99),0,0)
