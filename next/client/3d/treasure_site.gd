extends Node3D
const Region = preload("res://region.gd")
const Grid = preload("res://grid.gd")
const Art = preload("res://art.gd")
const GOLD := Color("e8b059")
var tag: Label3D
var stone: Node3D
var chest: Node3D

func _init() -> void:
	hide()

func _build(game) -> void:
	stone = Node3D.new()
	chest = Node3D.new()
	add_child(stone)
	add_child(chest)
	Art.box(stone,Vector3(0,.12,0),Vector3(.95,.28,.68),Color("585447"))
	Art.box(stone,Vector3(0,.74,0),Vector3(.72,1.22,.4),Color("737468"))
	Art.box(stone,Vector3(0,1.37,0),Vector3(.84,.12,.52),GOLD)
	for i in [-1,1]:
		for j in [-1,1]:
			var rune := Art.box(stone,Vector3(i*.104,.87+.18*j,.21),Vector3(.046,.44,.036),GOLD)
			rune.rotation.z = i*j*.52
			var mat: StandardMaterial3D = rune.material_override
			mat.emission_enabled = true
			mat.emission = GOLD
	Art.box(chest,Vector3(0,.28,0),Vector3(1.16,.56,.7),Color("672d20"))
	Art.box(chest,Vector3(0,.62,0),Vector3(1.2,.2,.74),Color("994a23"))
	for x in [-.46,.46]:
		Art.box(chest,Vector3(x,.38,0),Vector3(.1,.75,.78),GOLD)
	Art.box(chest,Vector3(0,.52,0),Vector3(1.24,.06,.78),GOLD)
	Art.box(chest,Vector3(0,.46,.41),Vector3(.19,.24,.05),GOLD)
	Art.box(chest,Vector3(0,.47,.44),Vector3(.05,.11,.04),Color("3d2521"))
	tag = Region.label(self,"",game.view.hud.get_theme_font("font"),1.9,Color("ffdb88"))

func update_site(game) -> void:
	var q = game.shell.treasure
	if not q.is_here(game.shell.map_view):
		hide()
		return
	if not tag:
		_build(game)
	position = game.field_ground.world(Grid.center(q.site))
	stone.visible = q.stage==1
	chest.visible = q.stage==2
	stone.rotation.y = game.view.camera.rotation.y-.2
	chest.rotation.y = stone.rotation.y
	tag.position.y = 1.9 if stone.visible else 1.38
	tag.text = ("E  ·  "+q.ACTIONS[q.stage]) if q.near(game.shell) else q.TARGETS[q.stage]
	show()

func pick(game,point: Vector2) -> bool:
	var q = game.shell.treasure
	if not visible or not q.is_here(game.shell.map_view) or not game.view.hit_object(point,position,1.8,.6):
		return false
	if not q.interact(game.journey):
		game.journey.travel(q.approach())
	return true
