extends RefCounted
const Art = preload("res://view/journey_art.gd")
const View = preload("res://view_math.gd")
const K := View.K
const PROPS := {"stall":Art.STALL,"fountain":Art.FOUNTAIN,"olive":Art.OLIVE,
	"cypress":Art.CYPRESS,"forge":Art.FORGE,"gate":Art.GATE,"wagon":Art.WAGON,"brazier":Art.BRAZIER,
	"column":Art.COLUMN,"crystal":Art.CRYSTAL,"crag":Art.CRAG,"portal":Art.PORTAL}
static func city(c,cam: Vector2) -> void:
	var plaza := View.design_of(Vector2(48.5,28.5),cam)
	var ochre: Color = {"arcana":Color("d8baffc7"),"sylvan":Color("a4ebb6ca")}.get(c.map_key,Color("d9ac5caa"))
	var ink := Color("3a2924a3")
	for side in [-1,1]:
		var x: float = plaza.x+side*K*1.66
		c.draw_line(Vector2(x,0),Vector2(x,720),ink,13)
		for j in [-1,1]:
			c.draw_line(Vector2(x+j*5,0),Vector2(x+j*5,720),ochre,1.5)
		for k in range(-1,14):
			var pt := Vector2(x,fposmod(plaza.y,K/2)+k*K/2)
			c.draw_colored_polygon(PackedVector2Array([pt+Vector2.LEFT*4,pt+Vector2.UP*9,pt+Vector2.RIGHT*4,pt+Vector2.DOWN*9]),ochre)
	if plaza.distance_to(Vector2(640,360))<970:
		c.draw_set_transform(plaza,0,Vector2(1,0.82))
		c.draw_circle(Vector2.ZERO,127,Color("162c30ac"))
		for r in [76,85,119,125]:
			c.draw_arc(Vector2.ZERO,r,0,TAU,96,ochre,2,true)
		var petals := 12 if c.map_key=="sylvan" else 24
		for i in petals:
			var axis := Vector2.RIGHT.rotated(i*TAU/petals)
			if c.map_key=="arcana" and i%4==0:
				var ray := axis.rotated(c.tick_now*0.006 if not c.Comfort.reduced else 0.0)
				c.draw_line(ray*108,ray.rotated(TAU/3)*108,ochre,1.6,true)
				c.draw_circle(ray*108,5,ochre)
			c.draw_colored_polygon(PackedVector2Array([axis*87,axis.rotated(0.086)*101,axis*117,axis.rotated(-0.086)*101]),ochre)
			if i%3==0:
				c.draw_colored_polygon(PackedVector2Array([Vector2.ZERO,axis.rotated(0.31)*27,axis*75,axis.rotated(-0.31)*27]),ochre)
		c.draw_set_transform(Vector2.ZERO)
	if c.map_key!="royalia":
		Art.specks(c,c.tick_now,c.map_key=="arcana",Vector2(-cam.x,cam.y)*K)
	fixtures(c,cam)
	var chest := View.design_of(Vector2(preload("res://ui/satchel.gd").COUNTER)+Vector2(.5,0),cam)
	c.draw_rect(Rect2(chest-Vector2(39,45),Vector2(78,45)),Color("1e3d4e"))
	c.draw_rect(Rect2(chest-Vector2(40,56),Vector2(80,15)),Color("915730"))
	for x in [-30,24]:
		c.draw_rect(Rect2(chest+Vector2(x,-54),Vector2(6,53)),Art.GOLD)
	c.draw_rect(Rect2(chest-Vector2(40,42),Vector2(80,4)),Art.GOLD)
	c.draw_rect(Rect2(chest-Vector2(7,44),Vector2(14,16)),Art.GOLD)
	c.draw_rect(Rect2(chest-Vector2(3,40),Vector2(6,8)),Color("294256"))
	c.draw_rect(Rect2(chest-Vector2(41,90),Vector2(82,29)),Color("102433ee"))
	c.draw_string(ThemeDB.fallback_font,chest+Vector2(-40,-69),"仓库",HORIZONTAL_ALIGNMENT_CENTER,80,18,Art.GOLD)

static func fixtures(c,cam: Vector2) -> void:
	for item in c.fixtures:
		if item.kind=="board": # BellPage.scenery supplies the interactive board.
			continue
		if item.extent<=0 or absf(item.at.x-cam.x)>12 or absf(item.at.y-cam.y)>10:
			continue
		var foot := View.design_of(Vector2(item.at)+Vector2(0.5,0),cam)
		var extent: float = item.extent*K
		var opacity := 0.36 if absf(foot.x-683)<extent*0.38 and foot.y>=355 and foot.y<360+extent else 1.0
		Art.prop(c,PROPS[item.kind],foot,extent,c.tick_now,Color(1,1,1,opacity))

static func landscape(c,cam: Vector2) -> void:
	fixtures(c,cam)
	var cave: bool = c.map_key in ["cave","shadowmoor","sands"]
	var quarry: bool = cave or c.map_key in ["tower","wasteland","frostvalley"] or (c.map_key=="grassland" and c.here.x>=192)
	for y in range(c.here.y-5,c.here.y+7):
		for x in range(c.here.x-9,c.here.x+10):
			if c.ground_at(x,y) or c.exit_road(x,y):
				continue
			var seed_val := posmod(x*47+y*13+x*y*17,29)
			if seed_val%3!=0:
				continue
			var kind := Art.OLIVE if seed_val%2 else Art.CYPRESS
			if quarry or seed_val%5==0:
				kind = Art.CRYSTAL if cave and seed_val%2 else Art.CRAG
			var foot := View.design_of(Vector2(x+0.5,y+0.08),cam)
			Art.prop(c,kind,foot,K*(1.22+seed_val*0.017),c.tick_now,Color("aab9c8") if cave else Color("dccfb4"))
	if cave:
		c.draw_rect(Rect2(0,0,1280,720),Color("071b354f"))
		Art.glow(c,Vector2(683,335),285,Color("ffe8ac45"))
	Art.specks(c,c.tick_now,cave,Vector2(-cam.x,cam.y)*K)
