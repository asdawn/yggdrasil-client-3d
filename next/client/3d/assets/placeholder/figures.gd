extends RefCounted
const Art = preload("res://art.gd")

static func build(root: Node3D, prop: String, coat: Color) -> void:
	if prop in ["wolf","bull","rat"]:
		animal(root,prop,coat)
		return
	Art.figure(root,coat)
	for side in [-1,1]:
		Art.box(root,Vector3(side*.37,.96,.08),Vector3(.16,.37,.24),coat)
	match prop:
		"shield":
			Art.box(root,Vector3(.42,.93,.32),Vector3(.52,.68,.13),Art.GOLD)
			Art.box(root,Vector3(.42,.93,.40),Vector3(.39,.54,.06),coat)
			Art.box(root,Vector3(-.51,1.27,.22),Vector3(.11,1.04,.08),Art.STONE).rotation.z=.18
			Art.box(root,Vector3(-.45,.97,.22),Vector3(.4,.08,.13),Art.GOLD)
			Art.box(root,Vector3(0,1.64,0),Vector3(.56,.22,.56),Art.STONE)
			Art.box(root,Vector3(0,1.82,0),Vector3(.1,.24,.52),coat)
		"staff":
			Art.box(root,Vector3(-.47,.96,.22),Vector3(.09,1.85,.09),Art.WOOD)
			Art.box(root,Vector3(-.47,1.98,.22),Vector3.ONE*.29,Color.CYAN).rotation.z=PI/4
			Art.box(root,Vector3(0,.41,0),Vector3(.76,.56,.6),coat)
			for i in 4:
				var w := .86-i*.22
				Art.box(root,Vector3(0,1.72+i*.15,0),Vector3(w,.15,w),coat)
		"bow":
			for s in [-1,1]:
				Art.box(root,Vector3(-.53,1.06+s*.32,.26),Vector3(.09,.72,.10),Art.GOLD).rotation.z=-s*.4
			Art.box(root,Vector3(-.39,1.06,.26),Vector3(.02,1.3,.02),Art.STONE)
			Art.box(root,Vector3(0,1.66,0),Vector3(.57,.2,.57),coat)
			Art.box(root,Vector3(.34,1.38,-.29),Vector3(.24,1.0,.26),Art.WOOD).rotation.z=-.32
		"letter":
			Art.box(root,Vector3(0,.93,.3),Vector3(.56,.34,.08),Color.CORNSILK)
			Art.box(root,Vector3(0,.93,.36),Vector3.ONE*.11,Color.CRIMSON)
			Art.box(root,Vector3(.23,1.67,.15),Vector3(.25,.22,.24),Art.GOLD)
		"hat":
			Art.box(root,Vector3(0,1.68,0),Vector3(.92,.12,.82),Art.GOLD)
			Art.box(root,Vector3(0,1.8,0),Vector3(.5,.2,.46),Art.GOLD)
		"hammer":
			Art.box(root,Vector3(-.45,1,.21),Vector3(.1,.82,.1),Art.WOOD)
			Art.box(root,Vector3(-.45,1.4,.21),Vector3(.48,.25,.25),Art.STONE)
		"potion","mug":
			Art.box(root,Vector3(.4,1,.32),Vector3(.25,.33,.25),Color.AQUA if prop=="potion" else Art.GOLD)
			Art.box(root,Vector3(.4,1.19,.32),Vector3(.15,.1,.15),Color.WHITE)

static func animal(root: Node3D, prop: String, coat: Color) -> void:
	var bull := prop=="bull"
	var rat := prop=="rat"
	var h := .43 if rat else .8
	var w := .92 if bull else .58
	Art.box(root,Vector3(0,h,0),Vector3(w,h*.8,1.22),coat)
	Art.box(root,Vector3(0,h+.14,.59),Vector3(w,.52,.55),coat.lightened(.1))
	Art.box(root,Vector3(0,h+.05,.92),Vector3(w*.65,.24,.24),Color("372e32"))
	for s in [-1,1]:
		for end in [-1,1]:
			Art.box(root,Vector3(s*w*.32,h*.39,end*.42),Vector3(.17,h*.78,.2),coat.darkened(.2))
		Art.box(root,Vector3(s*w*.31,h+.25,.87),Vector3.ONE*.08,Color.BLACK)
		var ear := Vector3(.27,.26,.12) if rat else Vector3(.14,.3,.15)
		Art.box(root,Vector3(s*w*.35,h+.45,.55),ear,Color.SALMON if rat else coat).rotation.z=-s*.28
		if bull:
			Art.box(root,Vector3(s*.6,h+.44,.64),Vector3(.18,.72,.2),Color.IVORY).rotation.z=-s*.74
	var thickness := .07 if rat else .18
	Art.box(root,Vector3(0,h,-.83),Vector3(thickness,thickness,.82),Color.SALMON if rat else coat).rotation.x=.5
