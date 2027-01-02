extends RefCounted
## Per-wearer objects only. Blender meshes and immutable finishes are shared.
const Art = preload("res://art.gd")
const SLOTS := [1,3,4,5,6,7,11]
const PROFILES := [0,1,2,3,4,5,6,4,5,3,4,3,5,3,7,5,5]
static var meshes := {}
static var finishes := {}
var ornaments: Array = []
var signature := []
var active_set := 0
var orbit: MeshInstance3D
var clock := 0.0
var quiet := false

static func load_meshes() -> void:
	if not meshes.is_empty():
		return
	var root := Art.detailed("res://../../models/field/atelier.glb")
	if not root:
		return
	for piece in root.find_children("*","MeshInstance3D",true,false):
		meshes[String(piece.name)]=piece.mesh
	root.free()

static func finish(tag:String,hue:Color,active:bool) -> StandardMaterial3D:
	var key := tag+hue.to_html(false)+str(active)
	if not finishes.has(key):
		var m:=StandardMaterial3D.new()
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		match tag:
			"Enamel":
				m.albedo_color=hue.lerp(Color("182132"),.27)
				m.metallic=.48
				m.roughness=.31
			"Filigree":
				m.albedo_color=Color("dfbc79").lerp(hue,.12)
				m.metallic=.73
				m.roughness=.28
			_:
				m.albedo_color=hue.lightened(.21)
				m.roughness=.19
				m.emission_enabled=active
				m.emission=hue.lightened(.3)
				m.emission_energy_multiplier=.52
		finishes[key]=m
	return finishes[key]

func ornament(actor,key:String,socket:String,offset:Vector3,scale:Vector3,hue:Color,lit:bool,axis:=Basis.IDENTITY) -> MeshInstance3D:
	if not meshes.has(key) or not actor.motion.socket.has(socket):
		return null
	var part := MeshInstance3D.new()
	part.mesh=meshes[key]
	part.name="Inlay_"+socket
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in part.mesh.get_surface_count():
		var mat:=part.mesh.surface_get_material(i)
		part.set_surface_override_material(i,finish(mat.resource_name,hue,lit))
	actor.skeleton.add_child(part)
	ornaments.append([part,socket,Transform3D(axis*Basis.from_scale(scale),offset)])
	return part

func clear() -> void:
	for row in ornaments:
		row[0].free()
	ornaments.clear()
	orbit=null
	signature=[]
	active_set=0
	clock=0.

func apply(actor,rows:Dictionary,catalog,reduced:bool) -> void:
	quiet=reduced
	var stamp:=[]
	var complete:=true
	var first:=0
	for slot in SLOTS:
		var row:Dictionary=rows.get(slot,{})
		var tpl:int=row.get("tpl",0)
		var good:bool=tpl>0 and (row.get("max_dur",0)==0 or row.get("dur",0)>0)
		stamp.append(tpl if good else -tpl)
		if slot>=3 and slot<=7:
			var piece:int=catalog.template(tpl).get("outfit",0) if tpl>0 else 0
			if slot==3:
				first=piece
			complete=complete and good and piece!=0 and first==piece
	if signature==stamp:
		return
	clear()
	for slot in actor.fitted:
		actor.cuts.remove(slot)
		if slot==6 and actor.cuts.hem:
			actor.cuts.hem.visible=actor.fitted[slot].visible
		actor.fitted[slot].material_override=null
	signature=stamp
	var noven:bool=stamp[0]==1090001 and stamp[2]==1090002 and stamp[6]==1090003
	active_set=1090 if noven else (first if complete else 0)
	if stamp.all(func(n):return n==0):
		return
	load_meshes()
	var aura:=Color("75cddd")
	for i in range(1,SLOTS.size()):
		var slot:int=SLOTS[i]
		var tpl:=absi(stamp[i])
		if tpl==0:
			continue
		var info:Dictionary=catalog.template(tpl)
		var series:=int(info.get("outfit",0))/1000
		var level:=int(info.get("req_lv",1))
		var rank:=2 if level>=160 else (1 if level>=80 else 0)
		var style:int=PROFILES[clampi(series,0,PROFILES.size()-1)]
		var tint:=Color((int(info.tint)<<8)|255) if info.has("tint") else Color("a0b9d3")
		if tpl in [1090002,1090003]:
			style=7
			tint=Color("588995")
			rank=2
		if slot==11:
			ornament(actor,"Mantle","Chest",Vector3(0,.064,-.025),Vector3.ONE,tint,false)
			continue
		if not style or actor.styles.get(slot,0)==0:
			continue
		tint=actor.cuts.palette(info.get("outfit",0),tint)
		if actor.fitted.has(slot):
			var fabric:String="Scale" if style in [1,2,7] else "Vest"
			var metal:Material=actor.cuts.material(fabric,tint.lightened(.1),stamp[i]>0,info.get("outfit",0))
			actor.fitted[slot].material_override=metal
			actor.cuts.fit(slot,info.get("outfit",0),tpl,tint,stamp[i]>0,style)
		var lit:bool=stamp[i]>0 and (active_set>0 or rank==2)
		var size:=.72+.24*rank+.08*(level%80)/80.
		if style==4:
			tint=tint.lerp([Color("739843"),Color("1aa18f"),Color("49d2b7")][rank],.52)
		match slot:
			3:
				var anchor:Vector3=actor.armour.Crown.SETTING.get(actor.armour.wearer,Vector3(0,.145,.125))
				ornament(actor,"Diadem%d"%rank,"Head",anchor+Vector3(0,.043 if actor.motion.role=="lastiara" else .0,0),Vector3.ONE*size,tint,lit)
			4:
				aura=tint
				var y:float=(actor.motion.rest_world[actor.motion.socket.Arm_L].origin.y-actor.motion.rest_world[actor.motion.socket.Chest].origin.y)/actor.motion.unit
				ornament(actor,"Brooch%d"%rank,"Chest",Vector3(0,y*.86-.098,.149),Vector3.ONE*size*.82,tint,lit)
				for sign_ in [-1.,1.]:
					ornament(actor,"Wing%d_%d"%[style,rank],"Arm_R" if sign_<0 else "Arm_L",Vector3(sign_*.005,.011,-.009),Vector3(sign_*size,size,size)*.86,tint,lit)
			5,6,7:
				if slot==6:
					ornament(actor,"Fauld%d"%rank,"Hips",Vector3.ZERO,Vector3.ONE,tint,lit)
				for k in actor.armour.JOINTS[slot]:
					var side:float=-1. if k.ends_with("_R") else 1.
					var span:=Vector3(.032*side,-.126,.085)
					var basis:=Basis.IDENTITY
					if slot!=6:
						# Follow the mounted cuff's local axis on bent elbows and knees.
						var cuff:Node3D=actor.armour.mounts[k].get_child(0)
						basis=cuff.basis
						span=cuff.transform*Vector3(.017*side,.0,.052 if slot==5 else .068)
					ornament(actor,"Guard%d"%rank,k,span,Vector3.ONE*size*(.54 if slot==6 else .8),tint,lit,basis)
	if active_set:
		orbit=ornament(actor,"Orbit","Chest",Vector3(0,.225,-.189),Vector3.ONE,aura,true)
	update(actor,0.)

func update(actor,delta:float) -> void:
	if ornaments.is_empty():
		return
	clock+=delta
	for row in ornaments:
		var t:Transform3D=actor.armour.attachment(actor.motion,row[1])*row[2]
		if row[0]==orbit and not quiet:
			t.basis=t.basis.rotated(t.basis.z.normalized(),.105*sin(clock*1.8))
		if row[0].mesh==meshes.get("Mantle"):
			t.basis=t.basis*Basis(Vector3.RIGHT,.08+(.24 if actor.moving else .025)*(.78+.22*sin(clock*7.)))
		row[0].transform=t
