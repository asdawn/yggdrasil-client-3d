extends RefCounted
## Rigid overlay pieces are measured in character metres. A joint carries a
## piece in bind-space axes, independent of the bone's native orientation.
const Cloth=preload("res://assets/base_cloth.gd")
var underlayer:Node3D
const Shell = preload("res://assets/lamellar.gd")
const Crown = preload("res://assets/circlet.gd")
const Finish = preload("res://assets/finish.gd")
const PALETTE = [
	[],
	["344462","e7ac59","e46036"],
	["315683","dfecff","73eafa"],
	["175551","deb46b","56ecac"]
]
const JOINTS = {3:["Head"],4:["Chest","Arm_L","Arm_R"],5:["Elbow_L","Elbow_R"],6:["Thigh_L","Thigh_R"],7:["Knee_L","Knee_R"]}
# The silhouette follows the wearer. The enamel is blended with the
# equipment's steel, silver or leather base, leaving quality trim intact.
const ENAMEL := {
	"swordswoman":Color("a74152"),"archer":Color("23975a"),
	"wizard":Color("593caa"),"moon":Color("ccdcff"),"assassin":Color("321e3f")
}
var wearer := ""
var split_skirt := false
var mounts := {}
var clasp: Node3D
var styles := {}
var materials := {}

func mat(style: int,tone: int) -> StandardMaterial3D:
	var id := style*10+tone
	if not materials.has(id):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(PALETTE[style][tone])
		m.metallic = .44 if tone<2 else .18
		m.roughness = .28
		if tone==2:
			m.emission_enabled = true
			m.emission = m.albedo_color
			m.emission_energy_multiplier = .66
		materials[id] = m
	return materials[id]

func shell_material(style: int,tone: int,grade: int=1,tint:=Color.WHITE) -> StandardMaterial3D:
	var key := Vector4i(style,tone,grade,tint.to_rgba32())
	if not materials.has(key):
		var m := mat(style,tone).duplicate() as StandardMaterial3D
		m.vertex_color_use_as_albedo=true
		if tone==0:
			if ENAMEL.has(wearer):
				var enamel: Color=ENAMEL[wearer]
				m.albedo_color=m.albedo_color.lerp(enamel,.52 if style!=3 else .32)
			if tint!=Color.WHITE:
				m.albedo_color=m.albedo_color.lerp(tint,.78)
			var hide := style==3
			var kind := "leather" if hide else "metal"
			m.albedo_texture=Finish.swatch(kind)
			m.uv1_triplanar=true
			m.uv1_triplanar_sharpness=4.
			m.uv1_scale=Vector3.ONE*.51
			Finish.weave(m,kind,.81 if hide else .92)
			if not hide:
				m.albedo_color=m.albedo_color.lerp(Color("b7d4e7"),.135)
				m.normal_scale=.197
				m.rim_enabled=true
				m.rim=.136
				m.rim_tint=.61
			m.metallic=.035 if hide else .69
			m.roughness=.86 if hide else .452
		elif tone==1:
			m.metallic=.72
			m.roughness=.24
			if grade>1:
				m.albedo_color=m.albedo_color.lerp(tint,.53 if grade<4 else .78)
				m.rim_enabled=true
				m.rim=.12 if grade<5 else .34
				m.rim_tint=.74
		elif grade>1:
			m.albedo_color=tint
			m.emission=tint
			m.emission_energy_multiplier=.37+grade*.072
		materials[key]=m
	return materials[key]

func shell(parent: Node3D,piece: int,style: int,at: Vector3,size: Vector3,angle:=0.) -> void:
	var node := MeshInstance3D.new()
	node.mesh=Shell.mesh(piece,style,Shell.FIT.get(wearer,Shell.FORGE))
	node.scale=size
	node.rotation.z=angle
	node.position=at
	node.set_surface_override_material(0,shell_material(style,0))
	node.set_surface_override_material(1,shell_material(style,1))
	parent.add_child(node)

# A candidate and the worn item can share a mesh, never a surface override.
func quality(slot: int,grade: int,tint: Color,cloth:=Color.WHITE) -> void:
	var style: int=styles.get(slot,0)
	if not style:
		return
	for key in JOINTS[slot]:
		var mount: Node3D=mounts[key]
		if mount.get_meta("grade",1)==grade and mount.get_meta("cloth",Color.WHITE)==cloth:
			continue
		mount.set_meta("grade",grade)
		mount.set_meta("cloth",cloth)
		for part in mount.find_children("*","MeshInstance3D",true,false):
			if part.mesh is ArrayMesh:
				part.set_surface_override_material(0,shell_material(style,0,1,cloth))
				part.set_surface_override_material(1,shell_material(style,1,grade,tint))
			elif part.has_meta("jewel"):
				part.material_override=shell_material(style,2,grade,tint)

func plate(parent: Node3D,at: Vector3,r: Vector3,material: Material,angle := 0.0,gem := false) -> void:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radial_segments = 6 if gem else 12
	mesh.rings = 1 if gem else 6
	node.mesh = mesh
	node.scale = r*2
	node.rotation.z = angle
	node.position = at
	node.material_override = material
	if gem and material is StandardMaterial3D and material.emission_enabled:
		node.set_meta("jewel",true)
	parent.add_child(node)

func equip(sk: Skeleton3D, motion,slot: int,style: int) -> bool:
	if not JOINTS.has(slot) or style<0 or style>3:
		return false
	if styles.get(slot,-1)==style:
		return true
	for key in JOINTS[slot]:
		if not motion.socket.has(key):
			return false
	wearer="lastiara" if motion.role=="lastiara" else ("archer" if motion.socket.has("BowGrip") else motion.starter)
	var slim:=wearer in Cloth.FEMININE
	if slot==4:
		if not is_instance_valid(underlayer):
			underlayer=Node3D.new()
			underlayer.name="BaseClothing"
			underlayer.add_child(Cloth.tunic(wearer,motion))
			sk.add_child(underlayer)
		underlayer.visible=style==0
	for key in JOINTS[slot]:
		if mounts.has(key):
			mounts[key].free()
			mounts.erase(key)
		if style==0:
			continue
		var base := Node3D.new()
		base.name = "Gear_"+key
		sk.add_child(base)
		mounts[key] = base
		var side := -1.0 if key.ends_with("_R") else 1.0
		var body := mat(style,0)
		var edge := mat(style,1)
		var jewel := mat(style,2)
		var bulk := [1.0,1.1,1.0,.89][style] as float
		match slot:
			3:
				var fit:=wearer
				if Crown.SETTING.has(fit):
					var crown:=MeshInstance3D.new()
					crown.mesh=Crown.mesh(fit,style)
					crown.set_surface_override_material(0,shell_material(style,0))
					crown.set_surface_override_material(1,shell_material(style,1))
					base.add_child(crown)
					var compact:=fit in ["swordswoman","archer"]
					var pos: Vector3=Crown.SETTING[fit]+Vector3.BACK*.009
					var size:=Vector3(.009,.016,.005) if compact else Vector3(.013,.021,.007)
					plate(base,pos,size,jewel,0,true)
					continue
				var y := .174 if wearer=="lastiara" else (.126 if motion.unit>2 else .106)
				var z := .124 if wearer=="lastiara" else (.117 if motion.unit>2 else .10)
				for sign_ in [-1.0,1.0]:
					plate(base,Vector3(sign_*.058,y,z*.88),Vector3(.063,.014,.014),edge,sign_*.26)
					for i in range(3 if style==3 else 2):
						plate(base,Vector3(sign_*(.088+.019*i),y+.029+.013*i,.042),Vector3(.017,.065*bulk,.022),edge if i==0 else body,-sign_*(.34+.19*i),true)
				plate(base,Vector3(0,y-.004,z),Vector3(.027,.043,.019),edge,0,true)
				plate(base,Vector3(0,y-.004,z+.014),Vector3(.017,.031,.012),jewel,0,true)
			4:
				if key=="Chest":
					var shoulder: Vector3 = (motion.rest_world[motion.socket.Arm_L].origin+motion.rest_world[motion.socket.Arm_R].origin)*.5
					var collar: Vector3 = (shoulder-motion.rest_world[motion.socket.Chest].origin)/motion.unit
					var breadth: float=motion.rest_world[motion.socket.Arm_L].origin.distance_to(shoulder)/motion.unit
					var broad:=clampf((breadth-.174)/.041,0.,1.)
					var middle:=collar+Vector3(0,-.144,.008)
					var size:=Vector3(.194+.034*broad,.181,.147+.009*broad)
					if motion.role=="archer":
						size=Vector3(.188,.171,.155)
						middle.y-=.025
					if slim:
						size.x*=.97
						size.z*=1.045
					shell(base,Shell.CUIRASS,style,middle,size)
					var centre:=middle+Vector3(0,.016,size.z*1.083)
					if slim:
						for sign_ in [-1.,1.]:
							plate(base,centre+Vector3(.033*sign_,.022,-.004),Vector3(.013,.044,.008),edge,-sign_*.72,true)
					plate(base,centre,Vector3(.031,.054,.015),edge,0,true)
					plate(base,centre+Vector3(0,.002,.012),Vector3(.018,.033,.009),jewel,0,true)
					continue
				# Raise the left shoulder to guard. The sword side leaves the
				# elbow free and the bow hand clears the string at full draw.
				var raised:=side>0. if motion.role!="archer" else side<0.
				var near_arm:=Vector3(side*.011,.018 if raised else .011,0)
				var size:=Vector3(.121 if raised else .112,.094 if raised else .081,.118)*bulk
				match wearer:
					"archer":
						size*=Vector3(.89,.81,.97)
					"wizard":
						size*=Vector3(.93,1.1,.98)
					"assassin":
						size*=Vector3(.84,.83,.88)
				size*=Vector3(.9,.89,.97) if slim else Vector3(1.045,1.02,1.)
				shell(base,Shell.PAULDRON,style,near_arm,size*.75,-side*(.49 if slim else .31))
			5,6,7:
				if slot==6 and motion.socket.has("Apron_L"):
					# Hang the thigh guards on the outside of the two skirts.
					# As with the embroidered edges, each follows the leading knee.
					var long_robe: bool=motion.socket.has("Overskirt")
					var guard:=Node3D.new()
					base.add_child(guard)
					guard.position=Vector3(side*.043,-.114,.018 if long_robe else .037)
					guard.rotation=Vector3(-.112,side*.45,.14*side)
					var guard_size:=Vector3(.068*bulk,.138,.028)
					if wearer=="archer":
						guard.position=Vector3(side*.059,-.125,.047)
						guard.rotation=Vector3(-.256,side*.68,.155*side)
						guard_size=Vector3(.061*bulk,.131,.027)
					shell(guard,Shell.HANGING,style,Vector3.ZERO,guard_size)
					plate(guard,Vector3(0,.016,.032),Vector3(.018,.047,.009),edge,0,true)
					plate(guard,Vector3(0,.016,.04),Vector3(.01,.023,.006),jewel,0,true)
					continue
				var index := slot-5
				var end: Vector3 = motion.rest[motion.socket[["Hand","Knee","Foot"][index]+key.right(2)]].origin
				var joint: int = motion.socket[key]
				end = motion.rest_world[joint].basis*end/motion.unit
				var center := end*(.567 if slot==5 else .34)
				var radius: float = [.066,.096,.086][index]*maxf(.98,bulk)
				# Fit guards to the distance between sockets so shorter rigs
				# can bend a knee or a wrist without a plate crossing the joint.
				var length: float = [.085,.123,.153][index]
				# Cover the flared fabric cuffs without reaching into the palm.
				if slot==5 and motion.stance:
					var narrow_cuffs: bool=motion.starter in ["swordswoman","moon"]
					if motion.role=="mage":
						radius=.081 if narrow_cuffs else .102
						center=end*.53
					else:
						radius=.067 if narrow_cuffs else .083
					length=end.length()*.341
				elif slot==5 and motion.role=="mage":
					radius=.105
					length=.081
					center=end*.55
				elif slot==7 and motion.role=="archer":
					radius=.092
				if end.length()>.08:
					length=minf(length,minf(center.length(),(end-center).length())*.94)
				if slot==5 or slot==7:
					radius=(.052 if slot==5 else .062)*(1. if slim else 1.12)
					length*=.85
				var piece:=Shell.CUFF
				var depth := radius*1.08
				var crest_z := radius*.952
				if slot==6 and split_skirt:
					# The folded waist guard covers the upper rim as the knee rises.
					piece=Shell.TASSET
					center=end*.392+Vector3(side*.007,0.,.008)
					length=end.length()*.31
					radius=.106
					depth=.128
					crest_z=depth*.87
				var sleeve := Node3D.new()
				base.add_child(sleeve)
				sleeve.position = center
				sleeve.quaternion = Quaternion(Vector3.DOWN,end.normalized())
				shell(sleeve,piece,style,Vector3.ZERO,Vector3(radius,length,depth))
				var crest:=Vector3(side*radius*.37,length*.143,crest_z+.004)
				var size:=.69 if slot==5 else .82
				plate(sleeve,crest,Vector3(.025,length*.55,.013)*size,edge,0,true)
				plate(sleeve,crest+Vector3(0,.004,.009),Vector3(.014,.034,.011)*size,jewel,0,true)
	styles[slot] = style
	update(motion)
	return true

func attachment(motion,key: String) -> Transform3D:
	if key.begins_with("Thigh") and motion.socket.has("Apron_L"):
		key="Apron"+key.right(2)
	var i: int = motion.socket[key]
	var t: Transform3D = motion.globals[i]
	t.basis = (t.basis*motion.rest_world[i].basis.transposed()).scaled(Vector3.ONE*motion.unit)
	return t

func update(motion) -> void:
	if is_instance_valid(underlayer) and underlayer.visible:
		underlayer.transform=attachment(motion,"Chest")
	for key in mounts:
		mounts[key].transform = attachment(motion,key)
	if is_instance_valid(clasp):
		clasp.transform = attachment(motion,"Chest")
