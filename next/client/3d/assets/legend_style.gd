extends RefCounted
## Joint-space ornaments. Reuse the animated staff rig and keep all material
## overrides local to this instance, including in the rotating paper doll.
const Relief=preload("res://assets/relief.gd")
const DYES={
	35:["e0f7ff","172b50","91bad3","d5eaff","62eaff"],
	38:["60bef4","0d475d","3cc2c4","f9ce78","1ed9ed"],
	39:["cfa6ef","402345","996797","ffc971","ffbc54"]
}
static var pieces:Dictionary={}

static func apply(actor,id:int) -> void:
	if not is_instance_valid(actor) or not DYES.has(id) or actor.has_meta("regalia") or not "armour" in actor:
		return
	var colors:Array=DYES[id]
	var dye:={"velvet":1,"leather":1,"silk":2,"linen":2,"Plain linen":2,"brocade":3,"gold":3,"gem":4}
	for part in actor.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var base:Material=part.get_active_material(i)
			if not base:
				continue
			var tag:=base.resource_name
			if base is ShaderMaterial and tag in ["tresses","wisps","hair"]:
				var locks:=base.duplicate() as ShaderMaterial
				locks.set_shader_parameter("dye",Color(Color(colors[0]),.91))
				part.set_surface_override_material(i,locks)
			elif base is StandardMaterial3D and dye.has(tag):
				var finish:=base.duplicate() as StandardMaterial3D
				finish.vertex_color_use_as_albedo=false
				finish.albedo_color=Color(colors[dye[tag]])
				if tag in ["gem","iris"]:
					finish.emission_enabled=true
					finish.emission=finish.albedo_color
					finish.emission_energy_multiplier=.32
				part.set_surface_override_material(i,finish)
	actor.cloth_ready=true
	if actor.stock.has(4):
		actor.stock[4].visible=actor.styles.get(4,0)==0
	if is_instance_valid(actor.armour.underlayer):
		actor.armour.underlayer.visible=false
	for piece in actor.find_children("*","MeshInstance3D",true,false):
		if piece.name not in ["Body","StockTorso"]:
			continue
		for i in piece.mesh.get_surface_count():
			var original:Material=piece.mesh.surface_get_material(i)
			if not original or original.resource_name not in ["silk","linen","brocade","velvet","leather"]:
				continue
			var fabric:=ShaderMaterial.new()
			fabric.shader=preload("res://assets/legend_robe.gdshader")
			fabric.set_shader_parameter("shade",Color(colors[1]))
			fabric.set_shader_parameter("silk",Color(colors[2]))
			fabric.set_shader_parameter("gilt",Color(colors[3]))
			fabric.set_shader_parameter("pattern",float(id))
			fabric.set_shader_parameter("layer",1 if piece.name=="StockTorso" else int({"leather":2,"brocade":3}.get(original.resource_name,0)))
			piece.set_surface_override_material(i,fabric)
	var gems:={}
	for key in ["Head","Chest"]:
		var node:=MeshInstance3D.new()
		node.name="Finery_"+key
		node.mesh=forge(id,key)
		actor.skeleton.add_child(node)
		gems[key]=node
	actor.set_meta("regalia",gems)
	animate(actor)

static func animate(actor) -> void:
	var gems:Dictionary=actor.get_meta("regalia")
	for key in gems:
		gems[key].visible=actor.styles.get(3 if key=="Head" else 4,0)==0
		gems[key].transform=actor.armour.attachment(actor.motion,key)

static func facet(m,root:Vector3,tip:Vector3,w:float,base:Color) -> void:
	var axis:=root.direction_to(tip)
	var span:=Vector3(-axis.y,axis.x,0)*w
	var mid:=root.lerp(tip,.38)
	var crest:=mid+Vector3.BACK*w*.78
	for sign_:float in [-1.,1.]:
		var lip:=mid+span*sign_
		m.tri(root,lip,crest,base*.68)
		m.tri(crest,lip,tip,base*(1. if sign_>0 else .64))
		m.tri(root,lip,tip-Vector3.BACK*w*.2,base*.52)

static func forge(id:int,key:String) -> ArrayMesh:
	var cache_key:=str(id)+key
	if pieces.has(cache_key):
		return pieces[cache_key]
	var m=Relief.new()
	m.st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gold:Color=m.tint(DYES[id][3])
	var gem:Color=m.tint(DYES[id][4])
	var pale:Color=m.tint(DYES[id][2])
	var dark:Color=m.tint(DYES[id][1])
	var y:=Vector3.UP
	var z:=Vector3.BACK
	if key=="Head":
		for side:float in [-1.,1.]:
			var anchor:=Vector3(side*.108,.156,.042)
			var old:=Vector3(0,.157,.139)
			for k in range(1,10):
				var u:=float(k)/9
				var q:=Vector3(.126*side*sin(1.22*u),.157+.028*sin(PI*u),.138*cos(u*1.22))
				m.limb(old,q,.0045,.004,gold)
				old=q
			match id:
				35:
					for i in 5:
						var base:=anchor+z*.016-y*.01*i
						var point:=base+Vector3(side*(.04+.029*i),.19-.032*i,-.065)
						facet(m,base,point,.021,pale if i%2 else gem)
						m.limb(base,point,.003,.0004,gold)
				38:
					for i in 6:
						var tip:=anchor+Vector3(side*(.064+.04*sin(i*.95)),.091-.028*i,-.064)
						facet(m,anchor,tip,.025,gem if i%2 else pale)
					m.limb(anchor,anchor-y*.115,.002,.002,gold)
					facet(m,anchor-y*.09,anchor-y*.16,.014,gem)
				39:
					for i in (9 if side>0 else 0):
						var theta:=i*PI/9.
						var p:=Vector3(.174*cos(theta),.196+.174*sin(theta),-.092)
						var q:=Vector3(.174*cos(theta+PI/9.),.196+.174*sin(theta+PI/9.),-.092)
						m.limb(p,q,.006,.005,gold)
						var ray:=Vector3(cos(theta),sin(theta),0)
						facet(m,p,p+ray*(.047 if i%2==0 else .026),.012,gold)
					m.limb(anchor,anchor-y*.097,.002,.002,gold)
					facet(m,anchor-y*.067,anchor-y*.119,.016,gem)
				_:
					pass
		facet(m,Vector3(0,.148,.14),Vector3(0,.211,.136),.017,gem)
	else:
		for side:float in [-1.,1.]:
			var root:=Vector3(.135*side,.124,.052)
			for i in 4:
				var tip:=root+Vector3(side*(.13-.012*i),.072-.022*i,.008+.027*i)
				facet(m,root,tip,.027,pale if i%2 else gold)
				m.limb(root,tip,.006,.002,gold)
			var last:=root
			for k in range(1,10):
				var u:=float(k)/9
				var q:=Vector3(side*.14*(1.-u),.134-.116*u-.024*sin(PI*u),.045+.137*sin(PI*.5*u))
				m.limb(last,q,.004,.003,gold)
				last=q
			for i in 5:
				var t:=float(i)/4.
				var origin:=Vector3(side*(.04+t*.115),.046,-.09)
				var edge:=origin+Vector3(side*(.045+t*.075),-.48-.26*sin(PI*t),-.14)
				facet(m,origin,edge,.032,dark if i%2 else pale)
				m.limb(origin,edge,.003,.001,gold)
		facet(m,Vector3(0,.034,.184),Vector3(0,-.058,.19),.03,gem)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://assets/legend_crystal.gdshader")
	mat.set_shader_parameter("gleam",Color(DYES[id][4]))
	m.st.set_material(mat)
	m.st.index()
	pieces[cache_key]=m.st.commit()
	return pieces[cache_key]
