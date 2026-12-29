extends RefCounted
## Hurdles span edges between walkable cells. Never authorize movement here.
var edges := {}

func build(c,garden) -> void:
	edges.clear()
	if c.map_key in c.chart.CITIES or c.tower_floor or c.maze_floor:
		return
	for x in range(0,c.w,96):
		for xy in [Vector2i(22,31),Vector2i(43,25),Vector2i(67,38),Vector2i(81,30)]:
			strip(c,garden,xy+Vector2i(x,0),Vector2i.RIGHT,3)
		for xy in [Vector2i(34,39),Vector2i(58,30),Vector2i(73,21)]:
			strip(c,garden,xy+Vector2i(x,0),Vector2i.DOWN,3)
		if c.map_key=="grassland" and x==0:
			for v in [12,23]:
				strip(c,garden,Vector2i(v,36),Vector2i.DOWN,8)

func strip(c,garden,start: Vector2i,n: Vector2i,count: int) -> void:
	for i in count:
		var b := start+Vector2i(n.y,n.x)*i
		var a := b-n
		if not c.walkable(a.x,a.y) or not c.walkable(b.x,b.y):
			continue
		edges[Vector4i(a.x,a.y,b.x,b.y)]=true
		var mid := Vector2(a+b+Vector2i.ONE)*.5
		var rock: bool = c.map_key in ["cave","sands","frostvalley","wasteland"]
		garden.add("sill" if rock else "hurdle",garden.ground.world(mid),1.,PI*.5 if n.x else 0.)

func crosses(a: Vector2i,b: Vector2i) -> bool:
	var d := (a-b).abs()
	if maxi(d.x,d.y)!=1:
		return false
	var x := mini(a.x,b.x)
	var y := mini(a.y,b.y)
	for row in [a.y,b.y]:
		if d.x and edges.has(Vector4i(x,row,x+1,row)):
			return true
	for col in [a.x,b.x]:
		if d.y and edges.has(Vector4i(col,y,col,y+1)):
			return true
	return false

func track(body: Node3D,cell: Vector2i) -> void:
	if edges.is_empty():
		return
	var old: Vector2i=body.get_meta("field_cell",cell)
	body.set_meta("field_cell",cell)
	if old!=cell and crosses(old,cell):
		animate(body,true)

func contact(body: Node3D,hits: int) -> void:
	if hits!=body.get_meta("field_hits",hits):
		animate(body,false)
	body.set_meta("field_hits",hits)

func animate(body: Node3D,jumping: bool) -> void:
	var last: Tween=body.get_meta("crossing") if body.has_meta("crossing") else null
	if last and last.is_valid():
		if not jumping:
			return
		last.kill()
		restore(body)
	body.set_meta("stance",body.transform)
	var tween := body.create_tween()
	body.set_meta("crossing",tween)
	tween.tween_method(pose.bind(body,jumping),0.,1.,.29 if jumping else .34)
	tween.tween_callback(restore.bind(body))

func restore(body: Node3D) -> void:
	if body.has_meta("stance"):
		body.transform=body.get_meta("stance")
		body.remove_meta("stance")
		body.remove_meta("crossing")
	body.set_meta("vault",0.)
	body.set_meta("brace",0.)

func reset(body: Node3D) -> void:
	var last: Tween=body.get_meta("crossing") if body.has_meta("crossing") else null
	if last and last.is_valid():
		last.kill()
	restore(body)
	body.remove_meta("field_cell")

func pose(t: float,body: Node3D,jumping: bool) -> void:
	var rest: Transform3D=body.get_meta("stance")
	var lift := 4.*t*(1.-t) if jumping else 0.
	var stop := 0. if jumping else sin(PI*sqrt(t))
	body.set_meta("vault",lift)
	body.set_meta("brace",stop)
	rest.origin+=Vector3(0,.67*lift-.065*stop,-.15*stop)
	rest.basis=Basis(Vector3.RIGHT,.19*lift*(2.*t-1.)-.20*stop)*rest.basis
	body.transform=rest
