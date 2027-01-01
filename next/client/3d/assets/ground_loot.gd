extends RefCounted
## One indexed surface per ground miniature. Only the visual child is offset.
## The bag and the ground share the family key even for named variations.
const Catalogue=preload("res://ui/item_catalogue.gd")
const Relief=preload("res://assets/relief.gd")
const Gems=preload("res://ui/gem_art.gd")
const Elven=preload("res://ui/elven.gd")
const U=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const GOLD:=Color(.95,.525,.123)
const RIM:=Color(1.,.84,.39)
const STEEL:=Color(.50,.72,.92)
const LIGHT:=Color(.9,.96,1.)
const IRON:=Color(.063,.105,.18)
const LEATHER:=Color(.302,.092,.029)
const JADE:=Color(.023,.761,.538)
const RED:=Color(.95,.045,.082)
const BLUE:=Color(.031,.293,1.)
static var cache:={}
static var finish: ShaderMaterial
static var glazes:Dictionary={}

static func shape(tpl: int) -> String:
	if Gems.stone(tpl):
		return ["ruby","sapphire","emerald","amber","diamond"][(tpl-2010000)/10]
	if tpl==Gems.ADD:
		return "amethyst"
	if Gems.is_gem(tpl):
		return {Gems.LIFE:"ruby",Gems.SOUL:"sapphire",Gems.HARMONY:"amber"}[tpl]
	if Elven.index(tpl)>=0:
		return "charm" if Elven.charm(tpl) else "rune"
	if tpl==2100030:
		return "scroll"
	if tpl==2000051:
		return "page"
	if tpl==2000052:
		return "medal"
	match Catalogue.key(tpl):
		1,5,21,1090001: return "sword"
		2,22,23,1074040: return "bow"
		3,4,6,13: return "staff"
		11: return "shield"
		12: return "quiver"
		31,41,51: return "helm"
		32,42,52,77,1090002,1090003: return "chest"
		33,43,53,78,15: return "glove"
		34,44,54: return "legs"
		35,45,55,1071001,1072001,1073022: return "boot"
		63,64,65,76: return "cape"
		61: return "ring"
		16,62,1075135,2000006,2000007,2300002: return "medal"
		2000003,2000005: return "amber"
		2000009,2000011,2000013,2000014,2000021,2000022,2000023: return "page"
		2000010,2000012: return "plume"
		2000050: return "dew"
		2100001,2100002,2100003: return "life"
		2100011,2100012,2100013: return "mana"
		2100021: return "tonic"
		2300001: return "fang"
		14: return "book"
	if tpl>=2200000 and tpl<2300000:
		return "book"
	return "pouch"

# The photographed face points towards +Z. The tilt below lays it down
# against the field so a blade remains distinct from the player's weapon.
static func forge(m,type: String) -> Vector2:
	var tilt:=-.98
	var roll:=.21
	match type:
		"life","mana","tonic","dew":
			var liquid: Color={"life":RED,"mana":BLUE,"tonic":GOLD,"dew":JADE}[type]
			tilt=0.
			roll=0.
			m.limb(U*.012,U*.16,.108,.165,liquid*.72,10)
			m.limb(U*.16,U*.246,.165,.145,liquid,10)
			m.limb(U*.246,U*.317,.145,.074,liquid,10)
			m.limb(U*.3,U*.37,.075,.075,IRON,8)
			m.limb(U*.354,U*.398,.099,.103,RIM,8)
			m.limb(U*.396,U*.454,.059,.073,LEATHER,8)
			m.limb(U*.449,U*.47,.071,.053,m.tint("c39159"),8)
			m.limb(U*.273,U*.292,.119,.106,GOLD,9)
			m.limb(U*.011,U*.044,.114,.124,GOLD,10)
			m.limb(Vector3(-.081,.173,.141),Vector3(-.074,.273,.101),.026,.014,LIGHT)
		"sword":
			roll=-.78
			m.limb(-U*.343,-U*.156,.028,.033,LEATHER)
			m.limb(-U*.382,-U*.32,.023,.047,GOLD)
			m.limb(-X*.121-U*.15,X*.121-U*.15,.022,.022,GOLD)
			m.limb(-U*.089+Z*.03,U*.272+Z*.029,.011,.002,IRON,4)
			for sign_: float in [-1.,1.]:
				m.limb(X*.104*sign_-U*.15,X*.164*sign_-U*.097,.028,.006,RIM)
				var edge:=X*.056*sign_
				var root:=U*-.141
				var tip:=U*.37
				var bevel:=U*.235
				var metal:=STEEL if sign_>0. else LIGHT
				m.face(root+edge,bevel+edge,bevel+Z*.03,root+Z*.03,metal)
				m.tri(bevel+edge,tip,bevel+Z*.03,metal)
				m.face(root+edge,root-Z*.014,bevel-Z*.014,bevel+edge,IRON)
				m.tri(bevel+edge,bevel-Z*.014,tip,IRON)
			m.limb(-U*.15,-U*.15+Z*.052,.07,.041,RIM,4)
		"bow":
			roll=-.38
			m.limb(Vector3(-.124,-.329,0),Vector3(-.124,.329,0),.008,.008,LIGHT,4)
			for s: float in [-1.,1.]:
				var grip:=X*.109
				var bend:=Vector3(.078,.162*s,0)
				var flank:=Vector3(-.079,.264*s,0)
				m.limb(grip,bend,.021,.036,LEATHER)
				m.limb(bend,flank,.039,.025,GOLD)
				m.limb(flank,Vector3(-.124,.329*s,0),.024,.01,RIM)
			m.limb(X*.109-U*.058,X*.109+U*.058,.029,.029,JADE)
		"staff":
			roll=-.58
			m.limb(-U*.352,U*.16,.018,.032,GOLD)
			m.limb(U*.128,U*.197,.039,.091,RIM)
			m.limb(U*.16,U*.271,.038,.103,BLUE,7)
			m.limb(U*.271,U*.376,.103,.008,JADE,7)
			for s: float in [-1.,1.]:
				m.limb(U*.168,U*.309+X*s*.131,.028,.012,GOLD)
		"quiver":
			m.limb(-U*.261,U*.119,.073,.11,LEATHER)
			m.limb(U*.095,U*.126,.115,.115,GOLD)
			for i in range(-1,2):
				var tip:=U*.322+X*.082*i
				m.limb(X*.047*i,tip,.011,.014,RIM)
				m.limb(tip-U*.091,tip,.026,.021,JADE)
		"ruby","sapphire","amber","emerald","diamond","amethyst":
			var gem: Color={"ruby":RED,"sapphire":BLUE,"amber":GOLD,"emerald":JADE,"diamond":LIGHT,"amethyst":Color("cb4ebf")}[type]
			tilt=-.24
			roll=.0
			var n:=6 if type=="ruby" else 5 if type=="sapphire" else 8
			tilt=-.59 if type!="amber" else -.25
			roll=-.19 if type=="sapphire" else .14
			m.limb(Vector3(-.016,-.108,.035),U*.148,.004,.194,gem*.66,n)
			m.limb(U*.148,U*.242,.194,.129,gem,n)
			m.limb(U*.242,U*.292,.129,.056,gem.lerp(LIGHT,.28),n)
		"rune","charm","medal","shield":
			var disc:=type=="medal" or type=="shield"
			roll=.0 if disc else PI*.25
			var n:=10 if disc else 4
			var r:=.282 if type=="shield" else .206
			m.limb(-Z*.06,Z*.018,r*.9,r,IRON,n)
			m.limb(Z*.012,Z*.052,r,r*.91,GOLD if type!="rune" else STEEL,n)
			m.limb(Z*.052,Z*.064,r*.78,r*.78,IRON,n)
			m.limb(Z*.063,Z*.113,r*.39,r*.187,GOLD if disc else JADE,n if disc else 4)
			if type=="shield":
				for i in 6:
					var a:=i*TAU/6
					m.limb(Z*.084,X*cos(a)*.205+U*sin(a)*.205+Z*.073,.036,.006,RIM,4)
				m.limb(Z*.107,Z*.143,.060,.035,RED)
			elif type=="charm":
				m.limb(-X*.155+Z*.107,X*.155+Z*.107,.018,.018,RIM)
		"scroll":
			var paper:Color=m.tint("f4d49c")
			m.block(Vector3.ZERO,Vector3(.322,.367,.024),paper)
			for sign_:float in [-1.,1.]:
				var side:=U*.178*sign_
				m.limb(side-X*.188,side+X*.188,.046,.046,paper,18)
				for tip:float in [-1.,1.]:
					m.limb(side+X*.171*tip,side+X*.198*tip,.049,.031,GOLD,12)
					m.limb(side+X*.198*tip,side+X*.217*tip,.03,.012,JADE,8)
			for i in 5:
				m.block(Vector3(0,.104-.028*i,.014),Vector3(.245-.016*(i%3),.006,.004),LEATHER)
			for sign_:float in [-1.,1.]:
				m.block(Vector3(0,-.066,.018*sign_),Vector3(.331,.04,.01),RED)
			m.limb(Vector3(0,-.062,.024),Vector3(0,-.062,.055),.061,.054,RED,14)
			m.limb(Vector3(0,-.062,.056),Vector3(0,-.062,.061),.036,.029,GOLD,4)
		"book","page":
			var page:=type=="page"
			m.block(Vector3.ZERO,Vector3(.334,.428,.081),RIM)
			for s: float in [-1.,1.]:
				m.block(Z*.05*s,Vector3(.354,.448,.028),m.tint("ffda99") if page else m.tint("792958"))
			m.block(-X*.165,Vector3(.054,.46,.142),LEATHER if page else GOLD)
			m.block(Z*.074,Vector3(.355,.052,.024),GOLD)
			for s: float in [-1.,1.]:
				m.block(U*.15*s+Z*.064,Vector3(.297,.016,.012),LEATHER if page else GOLD)
			m.limb(Z*.079,Z*.112,.113,.073,RED if page else JADE,4)
		"chest","helm","glove","boot","legs","cape":
			armour(m,type)
		"ring":
			for i in 10:
				var a:=TAU*i/10.
				var b:=TAU*(i+1)/10.
				m.limb((U*cos(a)+X*sin(a))*.144,(U*cos(b)+X*sin(b))*.144,.026,.026,GOLD)
			m.limb(U*.139,U*.219,.067,.034,JADE)
		"plume","fang":
			var tint:=STEEL if type=="plume" else LIGHT
			m.limb(-U*.246,U*.096,.008,.102,tint)
			m.limb(U*.096,X*.08+U*.24,.102,.038,tint)
			m.limb(U*.096-Z*.01,U*.126-Z*.01,.111,.109,GOLD)
			if type=="plume":
				m.limb(-U*.228,U*.209+X*.063,.012,.009,JADE)
				for i in 4:
					var at:=U*(.076*i-.159)
					m.limb(at,at-X*.108+U*.104,.036,.01,STEEL,5)
		_:
			tilt=0.
			roll=0.
			m.limb(Vector3.ZERO,U*.116,.128,.194,LEATHER,9)
			m.limb(U*.116,U*.28,.194,.069,m.tint("b46833"),9)
			m.limb(U*.25,U*.286,.106,.09,GOLD)
			m.limb(U*.279,U*.373,.067,.137,LEATHER,9)
			m.limb(Z*.148+U*.164,Z*.198+U*.164,.084,.063,RIM,6)
	return Vector2(tilt,roll)

static func armour(m,type: String) -> void:
	match type:
		"helm":
			m.limb(-U*.175,U*.1,.182,.215,IRON,9)
			m.limb(U*.1,U*.223,.215,.07,STEEL,9)
			m.limb(U*.072,U*.111,.218,.221,GOLD,9)
			for s: float in [-1.,1.]:
				m.limb(X*.071*s-U*.171+Z*.145,X*.153*s+U*.037+Z*.122,.037,.058,STEEL,5)
			m.block(Vector3(0,.012,.197),Vector3(.052,.205,.052),STEEL)
		"boot","glove":
			var hand:=type=="glove"
			m.limb(-U*.122,U*.149,.089,.123,IRON)
			m.limb(U*.127,U*.204,.137,.142,GOLD)
			m.limb(-U*.058+Z*.058,U*.102+Z*.069,.081,.098,STEEL)
			if hand:
				for i in 4:
					var o:=X*(i-1.5)*.05
					m.limb(o-U*.091,o-U*(.19+.043*sin(i)),.028,.023,LEATHER)
				m.limb(X*.067,-U*.134+X*.15,.045,.027,GOLD)
			else:
				m.limb(-X*.046-U*.14,X*.174-U*.14,.094,.087,STEEL,7)
				m.limb(X*.146-U*.14,X*.208-U*.14,.092,.062,RIM)
		"legs":
			m.block(U*.178,Vector3(.333,.085,.166),GOLD)
			for s: float in [-1.,1.]:
				var base:=X*s*.085
				m.limb(base-U*.21,base+U*.148,.068,.102,IRON)
				m.limb(base-U*.091,base+U*.094,.081,.102,STEEL)
				m.limb(base-U*.153,base-U*.126,.082,.081,GOLD)
		"cape":
			m.face(-X*.234-U*.21,X*.234-U*.21,X*.124+U*.206,-X*.124+U*.206,RED)
			m.limb(-X*.231-U*.2,X*.231-U*.2,.019,.019,RIM)
			for s: float in [-1.,1.]:
				m.limb(X*.108*s+U*.2,X*.18*s-U*.221,.05,.03,LEATHER)
			m.limb(U*.193,U*.193+Z*.074,.075,.041,GOLD)
		_:
			m.limb(-U*.202,U*.104,.143,.201,IRON,8)
			m.limb(-U*.188,-U*.132,.158,.164,GOLD,8)
			m.limb(-U*.092,U*.093,.159,.211,STEEL*.72,8)
			m.limb(U*.178,U*.194,.089,.089,IRON,8)
			m.limb(U*.093,U*.181,.211,.113,STEEL*.67,8)
			m.limb(U*.156,U*.189,.128,.122,GOLD,8)
			for s: float in [-1.,1.]:
				var at:=X*.194*s
				m.limb(at+U*.061,at+U*.149,.103,.084,GOLD)
				m.limb(at+U*.101,at+U*.213,.109,.039,STEEL)
				m.limb(U*.111+at*.712+Z*.148,U*-.034+Z*.186,.018,.013,GOLD)
			m.limb(-U*.048+Z*.176,U*.079+Z*.232,.034,.012,IRON,4)

static func make(template_id: int,info:Dictionary={}) -> MeshInstance3D:
	var type:=shape(template_id)
	if not finish:
		finish=ShaderMaterial.new()
		finish.shader=preload("res://assets/ground_loot.gdshader")
	if not cache.has(type):
		var m:=Relief.new()
		m.st.begin(Mesh.PRIMITIVE_TRIANGLES)
		m.rng.seed=type.hash()
		var angle:=forge(m,type)
		var pose:=Basis(U,PI*.25)*Basis(X,angle.x)*Basis(Z,angle.y)
		m.st.index()
		m.st.set_material(finish)
		var mesh:=m.st.commit()
		var low:=INF
		for v: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			low=minf(low,(pose*v).y)
		cache[type]=[mesh,Transform3D(pose,U*(.012-low))]
	var piece:=MeshInstance3D.new()
	piece.name="Loot_"+type
	piece.mesh=cache[type][0]
	if info.has("tint"):
		var hue:=Catalogue.dye(info)
		var k:=hue.to_rgba32()
		if not glazes.has(k):
			var glaze:=finish.duplicate() as ShaderMaterial
			glaze.set_shader_parameter("enamel",hue.lightened(.24))
			glazes[k]=glaze
		piece.material_override=glazes[k]
	piece.transform=cache[type][1]
	return piece

# Reuse the half-cell slots already reserved by Loot.arrange(). Keep this
# miniature inside the original 0.4 m pickup radius. Never change the server
# position, label, or row when filtering, sorting or removing a neighbour.
static func arrange(actors: Dictionary,visible_drops: Dictionary) -> void:
	var counts:={}
	for row: Dictionary in visible_drops.values():
		counts[row.at]=counts.get(row.at,0)+1
	for id in visible_drops:
		var base: Node3D=actors.get("d"+str(id))
		if not base:
			continue
		var part: Node3D=base.get_child(0)
		var row: Dictionary=visible_drops[id]
		var home: Vector2i=row.at*2+Vector2i.ONE
		var delta: Vector2i=row.get("slot",home)-home
		var count: int=counts[row.at]
		var scale:=1. if count==1 else .66 if count<=5 else .48
		var offset:=Vector3(delta.x,0,-delta.y)*.318
		if absi(delta.x)+absi(delta.y)==2:
			offset=offset.normalized()*.379
		if absi(delta.x)==2 or absi(delta.y)==2:
			offset*=.44
		var state:=Vector3(offset.x,scale,offset.z)
		if part.get_meta("scatter",Vector3.ZERO)==state:
			continue
		if not part.has_meta("rest"):
			part.set_meta("rest",part.transform)
		var rest: Transform3D=part.get_meta("rest")
		part.transform=Transform3D(rest.basis.scaled(Vector3.ONE*scale),rest.origin*scale+offset)
		part.set_meta("scatter",state)
