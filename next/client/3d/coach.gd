extends Node3D
const Atlas=preload("res://world_map.gd")
const Art=preload("res://art.gd")
const Region=preload("res://region.gd")
const Grid=preload("res://grid.gd")
const SITE:=Vector2i(48,24)
const SERVICE:=Vector2i(48,36)
const TITLES:={"royalia":"黑市商人","sylvan":"","arcana":"宝石商人"}
var specialist:Node3D
var service_pending:=0
var route_scene:=0
var built:=""
var steed:Node3D

func oval(center:Vector3,dims:Vector3,ink:Color,tilt:=0.) -> void:
	var part:=MeshInstance3D.new()
	var m:=SphereMesh.new()
	m.radial_segments=16
	m.rings=8
	part.mesh=m
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=ink
	part.material_override=mat
	steed.add_child(part)
	part.position=center
	part.scale=dims
	part.rotation.x=tilt

func build(game,city:String) -> void:
	for child in get_children():
		child.queue_free()
	built=city
	var wine:=Color({"royalia":"84372a","arcana":"454980","sylvan":"235349"}[city])
	var oak:=Color("693b24")
	var soot:=Color("261a19")
	var gold:=Color("d3a353")
	specialist=Node3D.new()
	add_child(specialist)
	var actor:=game.view.library.make({"royalia":"assassin","sylvan":"archer","arcana":"moon"}[city]) as Node3D
	specialist.add_child(actor)
	actor.position.z=-.25
	Region.label(specialist,TITLES[city],game.view.hud.get_theme_font("font"),2.55,Color("ffdd9b"))
	Art.box(specialist,Vector3(0,.38,.44),Vector3(1.4,.76,.46),oak)
	Art.box(specialist,Vector3(0,.77,.44),Vector3(1.48,.08,.52),gold)
	Art.box(specialist,Vector3(0,.5,.7),Vector3(1.12,.68,.04),wine)
	for i in 5:
		var gem:=Art.box(specialist,Vector3((i-2)*.24,.95,.44),Vector3(.13,.19,.13),Color(["dd5456","549ef0","5be998","e9b357","bfefff"][i]))
		gem.rotation.z=.62
	var car:=Node3D.new()
	add_child(car)
	car.position.z=.48
	for j in 6:
		Art.box(car,Vector3(0,.62+j*.105,0),Vector3(1.36,.098,1.8),oak.lightened(.033*j))
	for side in [-1,1]:
		Art.box(car,Vector3(side*.62,1.21,0),Vector3(.11,.1,1.94),gold)
		Art.box(car,Vector3(side*.46,.83,-1.6),Vector3(.06,.068,2.3),oak)
		for z in [-.6,.6]:
			Art.box(car,Vector3(side*.61,1.46,z),Vector3(.065,1.2,.065),oak)
			var wheel:=MeshInstance3D.new()
			var rim:=TorusMesh.new()
			rim.inner_radius=.34
			rim.outer_radius=.46
			rim.rings=24
			rim.ring_segments=8
			wheel.mesh=rim
			var iron:=StandardMaterial3D.new()
			iron.albedo_color=Color("342b2a")
			iron.metallic=.53
			wheel.material_override=iron
			car.add_child(wheel)
			wheel.position=Vector3(.78*side,.46,z)
			wheel.rotation.z=PI/2
			for k in 6:
				Art.box(car,wheel.position,Vector3(.066,.8,.04),oak).rotation.x=k*PI/6
			Art.box(car,wheel.position,Vector3(.28,.15,.15),gold)
	for j in range(-6,7):
		var angle:=j*.216
		Art.box(car,Vector3(.77*sin(angle),1.5+.77*cos(angle),0),Vector3(.174,.062,2.1),wine if j%3 else Color("e5c28a")).rotation.z=-angle
	steed=Node3D.new()
	add_child(steed)
	steed.position.z=-1.5
	oval(Vector3(0,1,0),Vector3(.64,.67,1.53),oak)
	oval(Vector3(0,1.4,-.57),Vector3(.44,1.15,.57),oak,-.37)
	oval(Vector3(0,1.86,-.92),Vector3(.37,.45,.72),oak,-.45)
	oval(Vector3(0,1.7,-1.23),Vector3(.31,.31,.34),soot)
	oval(Vector3(0,1.57,-.36),Vector3(.26,1,.26),soot,-.43)
	oval(Vector3(0,.8,.79),Vector3(.21,1,.25),soot,-.26)
	oval(Vector3(0,1,.12),Vector3(.68,.72,.32),wine)
	for side in [-1,1]:
		oval(Vector3(side*.12,2.11,-.79),Vector3(.09,.28,.12),soot,.3)
		oval(Vector3(side*.17,1.93,-1),Vector3(.053,.05,.067),soot)
		Art.box(steed,Vector3(side*.27,1.38,-.64),Vector3(.033,.043,1.52),gold).rotation.x=.49
		for z in [-.47,.47]:
			var x:float=side*.208
			oval(Vector3(x,.73,z),Vector3(.226,.72,.3),oak)
			oval(Vector3(x,.31,z),Vector3(.14,.58,.14),oak.darkened(.25))
			oval(Vector3(x,.078,z-.02),Vector3(.19,.17,.24),soot)
	Region.label(self,"驿站马车",game.view.hud.get_theme_font("font"),2.68,Color("ffe4a2"))

func near(s) -> bool:
	return (s.field_options&8)!=0 and s.map_view.map_key in s.map_view.chart.CITIES and s._cheb(s.map_view.here,SITE)<=3

func update_site(game) -> void:
	var s=game.shell
	var c=s.map_view
	visible=(s.field_options&8)!=0 and c.map_key in c.chart.CITIES
	if not visible or service_pending!=s.live_scene or s.hp<=0:
		service_pending=0
	if not visible or route_scene!=s.live_scene or s.hp<=0:
		route_scene=0
	if not visible:
		return
	if built!=c.map_key:
		build(game,c.map_key)
	var ground=game.view.grid.terrain if c.map_key=="royalia" else game.field_ground
	position=ground.world(Grid.center(SITE))
	specialist.visible=(s.field_options&64)!=0 and s.sized_bag and s.map_view.map_key!="sylvan"
	specialist.position=ground.world(Grid.center(SERVICE))-position
	if service_pending and near_service(s) and not game.journey.modal():
		visit_service(game.journey)
	if route_scene and near(s) and not game.journey.modal():
		visit(game.journey)

func near_service(s) -> bool:
	return visible and specialist and specialist.visible and s._cheb(s.map_view.here,SERVICE)<=3

func visit_service(ui) -> void:
	ui.close()
	route_scene=0
	service_pending=0
	if near_service(ui.s):
		ui.s.request_market()
	else:
		ui.game.go(SERVICE+Vector2i(0,-2))
		service_pending=ui.s.live_scene

func pick(game,point:Vector2) -> bool:
	if visible and specialist and specialist.visible and game.view.hit_object(point,position+specialist.position,2.5,.77):
		visit_service(game.journey)
		return true
	if not visible or not (game.view.hit_object(point,position,2.48,.8) or game.view.hit_object(point,position+steed.position,2,.53)):
		return false
	visit(game.journey)
	return true

# Atlas index, extra legs, zero-based server stop, public training band.
const TRAINING:=[
	[3,0,3,"阿尔戈斯·农田   Lv.1 – 10"],
	[3,1,12,"阿尔戈斯·狼谷   Lv.8 – 18"],
	[3,2,13,"阿尔戈斯·废矿场   Lv.16 – 25"],
	[4,0,4,"荆棘林地   Lv.1 – 20"],
	[5,0,5,"暮影荒原   Lv.1 – 20"],
	[6,0,6,"西井   Lv.20 – 35"],
	[6,1,14,"克诺索斯·回廊   Lv.30 – 43"],
	[6,2,15,"克诺索斯·牛首厅   Lv.40 – 50"],
	[7,0,7,"帕尔纳索斯·山脚   Lv.40 – 55"],
	[7,1,16,"帕尔纳索斯·雪原   Lv.50 – 67"],
	[7,2,17,"帕尔纳索斯·冰窟   Lv.62 – 75"],
	[8,0,8,"阿卡狄亚·哨所外围   Lv.65 – 80"],
	[8,1,18,"阿卡狄亚·古树林   Lv.72 – 85"],
	[8,2,19,"阿卡狄亚·腐化林地   Lv.80 – 90"],
	[10,0,10,"亚特兰蒂斯·浅海遗迹   Lv.110 – 120"],
	[10,1,20,"亚特兰蒂斯·珊瑚城区   Lv.118 – 130"],
	[10,2,21,"亚特兰蒂斯·深海裂谷   Lv.125 – 140"],
	[10,3,22,"亚特兰蒂斯·沉没神殿   Lv.135 – 145"],
	[11,0,11,"塔尔塔罗斯·外营   Lv.140 – 155"],
	[11,1,23,"塔尔塔罗斯·熔岩区   Lv.155 – 165"],
	[11,2,24,"塔尔塔罗斯·地下监牢   Lv.165 – 180"],
	[11,3,25,"塔尔塔罗斯·中央要塞   Lv.180 – 195"],
	[11,4,26,"塔尔塔罗斯·王座厅   Lv.195 – 200"],
]

func visit(ui) -> void:
	ui.close()
	var s=ui.s
	if not near(s):
		route_scene=s.live_scene
		ui.game.go(SITE)
		return
	route_scene=0
	ui.begin("马车","驿站马车    ·    选择目的地")
	ui.line("每段 40 AQUA    ·    余额 %d AQUA"%s.coins)
	var origin:String=ui.c.map_key
	for i in Atlas.MAPS.size():
		var span:=Atlas.legs(origin,Atlas.MAPS[i])
		if span==0:
			continue
		var amount:=span*40
		var title:="%s   %s    ·    %d AQUA"%[Atlas.TITLES[i],Atlas.BANDS[i],amount]
		ui.option(title,confirm.bind(ui,i,span,s.live_scene,s.wallet_rev),amount<=s.coins)
	ui.finish()

func confirm(ui,i:int,span:int,scene:int,rev:int) -> void:
	ui.begin("马车","前往"+Atlas.TITLES[i])
	if i>=3 and Atlas.MAPS[i]!="tower":
		ui.line("选择练级地点 · 抵达对应区域的安全营地")
		for stop in TRAINING:
			if stop[0]==i:
				var cost:=40*(span+int(stop[1]))
				ui.option("%s  ·  %d AQUA"%[stop[3],cost],depart.bind(ui,stop[2],cost,scene,rev),cost<=ui.s.coins)
		ui.option("重选目的地",visit.bind(ui))
		ui.finish()
		return
	ui.line("%s    ·    %d 段路程"%[Atlas.BANDS[i],span])
	ui.line("抵达城内广场。" if i<3 else "抵达西侧安全营地，可使用回城卷轴返回。")
	ui.option("支付 %d AQUA 并出发"%(span*40),depart.bind(ui,i,span*40,scene,rev))
	ui.option("重选目的地",visit.bind(ui))
	ui.finish()

func depart(ui,i:int,cost:int,scene:int,rev:int) -> void:
	ui.close()
	if not near(ui.s) or scene!=ui.s.live_scene or rev!=ui.s.wallet_rev:
		ui.s.field_mouse.notice("位置或余额有变化，请重新选择马车。")
		return
	ui.s._move_item(22,0,0,0,i+1,{"iid":rev,"rev":cost})
