extends RefCounted
## Only render geometry. The network terrain remains the sole walkability mask.
const Relief = preload("res://assets/relief.gd")
const Masonry = preload("res://assets/masonry.gd")
const BUILDINGS := ["parapet","merlon","watch","wreck","hurdle","sill","bower","willow","plum","orrery","shop","stone_shop","arch","ruin","plinth","fence","beacon","spring","well","spire","standard","rail","market","brazier"]
const TOWNS := ["royalia","sylvan","arcana"]
const LAND := {
	# grass, secondary plant, flowers, shrubs, tree, exposed stone
	"royalia":["short","fern","poppy","bush","olive","pebble"],
	"sylvan":["turf","fern","orchid","bush","pink","rubble"],
	"arcana":["moor","rush","glow","berry","shade","slate"],
	"grassland":["turf","wheat","sun","gorse","olive","rubble"],
	"greenmarch":["turf","fern","wild","bush","cedar","slate"],
	"shadowmoor":["moor","rush","heather","berry","bare","slate"],
	"elfwood":["fern","turf","orchid","bush","lime","slate"],
	"frostvalley":["frost","straw","glow","snowcap","snowpine","snowcap"],
	"sands":["rush","coral","glow","shell","ruin","shell"],
	"cave":["straw","moor","glow","slate","ruin","rubble"],
	"tower":["moor","short","heather","rubble","plinth","slate"],
	"wasteland":["straw","moor","poppy","basalt","bare","basalt"]
}
# The tile map, clear strip for walkers and material must follow the same lanes.
static func road_rows(depth: int) -> Vector2i:
	return Vector2i(32,95 if depth==128 else 32)

var sector_width := 96
var groups := {}
var crossings: Dictionary={}
var root: Node3D
var area: String
var mat := ShaderMaterial.new()
var rng := RandomNumberGenerator.new()
var floor_id := 0
var ground
var indoors := false
var dais_radius := 0.
var high_tower := false
var lighting

func init(parent: Node3D,terrain,key: String,floor_number := 0) -> void:
	area=key
	root=parent
	ground=terrain
	floor_id=floor_number
	indoors=area in ["tower","cave"]
	rng.seed=area.hash()+floor_id*403
	mat.shader = preload("res://assets/scatter.gdshader")
	if DisplayServer.get_name()!="headless":
		lighting=preload("res://assets/surfaces.gd").new()
		lighting.setup(mat,terrain.size,area)

func shade(floor_material: ShaderMaterial) -> void:
	floor_material.set_shader_parameter("lanes",Vector2(road_rows(ground.size.y))+Vector2(.5,.5))
	floor_material.set_shader_parameter("sector_width",float(sector_width))
	# The labyrinth can reuse the tower's stone without inheriting its straight road.
	floor_material.set_shader_parameter("high_tower",high_tower)
	if floor_id:
		floor_material.set_shader_parameter("dais_radius",dais_radius)
	if lighting:
		lighting.apply(floor_material,area,ground)
		lighting=null

func add(part: String,p: Vector3,scale: float,angle := 0.) -> void:
	# Track only the short rails, not fences or solid obstacles. The visual
	# clearance never authorizes movement or touches the server walk map.
	if part in ["sill","hurdle"]:
		var middle:=Vector2(p.x,-p.z)
		var centre:=Vector2i(middle.floor())
		var radius:=2.6 if part=="hurdle" else 1.75
		for dy in range(-3,4):
			for dx in range(-3,4):
				var at:=centre+Vector2i(dx,dy)
				if (Vector2(at)+Vector2(.5,.5)).distance_squared_to(middle)<=radius*radius:
					crossings[at]=true
	var tile := Vector2i(floori(p.x/18.),floori(-p.z/18.))
	if not groups.has(tile):
		groups[tile]={}
	if not groups[tile].has(part):
		groups[tile][part]=[]
	var tr := Transform3D(Basis(Vector3.UP,angle).scaled(Vector3.ONE*scale),p)
	if part=="snowpine":
		var shape:=sin(p.x*1.41-p.z*2.17)
		var wide:=.967-.13*shape
		tr.basis=tr.basis.scaled(Vector3(wide,1.+.15*shape,wide))
	groups[tile][part].append(tr)
	if lighting:
		lighting.imprint("shop" if part=="stone_shop" else part,p,scale,root,area)

func fixture(part: String,at: Vector2i,p: Vector3) -> bool:
	if area in ["sylvan","arcana"] and part in ["column","olive","cypress","fountain"]:
		var elf := area=="sylvan"
		var size := .91 if part=="fountain" else (.52 if part=="column" else .65)
		if not elf:
			add("orrery",p,size,at.y*.67)
			for j in 9:
				add("slate",p+Vector3(cos(j*.698),0,sin(j*.698))*.88,.36,j)
			return true
		# Local variation must not disturb the seed used by the rest of town.
		var seed_angle := at.x*2.39996+at.y*.98
		var species: String={"olive":"plum","cypress":"willow"}.get(part,"bower")
		add(species,p,size*(1.+.12*sin(seed_angle)),seed_angle)
		for j in 7:
			var a := j*2.4+seed_angle
			var pos := p+Vector3(cos(a),0,sin(a))*(.59+.22*sin(a*3.1))
			var accent := "heather" if species=="plum" else "wild"
			add("fern" if j%3 else accent,pos,.71+.25*cos(a*2.),a)
		return true
	if part=="wreck":
		add("wreck",p,1.,-.162)
		return true
	if part=="brazier":
		add(part,p,.92,at.y*.61)
		return true
	if part=="crag":
		add(LAND[area][5],p,1.51,at.x*.38)
		add("slate",p+Vector3(.22,.27,-.18),1.08,at.y*.81)
		return true
	if part in ["olive","cypress"]:
		var species := part
		if area=="greenmarch":
			species="cedar" if part=="olive" else "spruce"
		elif part=="olive" and at.x%4==1:
			species="autumn"
		var height:=rng.randf_range(.78,1.17)
		# The olive by the stonecutter is two tiles in front of her stall.
		# Prune it in place so the shop, its flowers and the NPC stay put.
		if area=="royalia" and at==Vector2i(32,32):
			height*=.45
		add(species,p,height,rng.randf()*TAU)
		for j in 5:
			add(LAND[area][2 if j%3==0 else 1],p+Vector3(cos(j*1.26),0,sin(j*1.26))*.51,.89,j)
		return true
	if part=="stall":
		var booth := (area=="royalia" and at==Vector2i(43,29)) or at.x in [53,66,79]
		var type:="market" if booth else "shop"
		if area=="royalia" and at==Vector2i(31,35):
			type="stone_shop"
		add(type,p,.95 if area=="royalia" else .91)
		return true
	if part=="fountain" or part=="portal":
		for i in range(0,16,2):
			var a := i*TAU/16.
			add(LAND[area][2],p+Vector3(cos(a),0,sin(a))*1.19,.64,a)
		if part=="fountain":
			var fountain := "well" if at.x==48 else ("spire" if at.y==34 else "spring")
			add(fountain,p,.94)
			return true
	if part=="gate":
		for side: int in [-1,1]:
			add("plinth",p+Vector3(2.7*side,0,.2),1.36)
	return false

func garden() -> void:
	for pair in [[44,32],[52,32],[40,11],[56,32],[28,36],[68,23],[46,53],[50,53]]:
		var at := Vector2(pair[0]+.5,pair[1]+.5)
		if area=="royalia":
			add("beacon",ground.world(at),.91,PI if at.x>48 else 0.)
		else:
			if pair[1]==32:
				add("wild" if area=="sylvan" else "plinth",ground.world(at),.57,at.x)
			else:
				add("bower" if area=="sylvan" else "orrery",ground.world(at),.58,at.x)
	if area=="royalia":
		for side in [-1.,1.]:
			add("standard",Vector3(48.5+side*2.76,0,-30.17),.97,side*.13)
			add("rail",Vector3(48.5+side*2.46,0,-30.),1.)
		for at in [Vector2(53.74,24.74),Vector2(58.36,25.28),Vector2(57.28,24.55)]:
			add("lilies",ground.world(at),.96,at.x)
		for at in [Vector2(53,24),Vector2(58.8,24.1),Vector2(58.9,26.05)]:
			add("rush",ground.world(at),1.49,at.x)
		for i in 12:
			add("pebble",ground.world(Vector2(53.1+i*.5,23.91)),.94,rng.randf()*TAU)
	for side: int in [-1,1]:
		for j in 5:
			var at := Vector2(48.5+side*4.55,38.4+j*2.79)
			if area!="royalia" or j!=3:
				add("cypress" if area=="royalia" else ("cedar" if area=="sylvan" else "plinth"),ground.world(at),rng.randf_range(.8,1.13),j)
	for cell in ground.tiles:
		if ground.surface(cell)!="grass" or rng.randf()>.72:
			continue
		if area!="royalia" and (absi(cell.x-48)<5 or absi(cell.y-28)<3):
			continue
		var p: Vector3 = ground.world(Vector2(cell)+Vector2(.5,.5))
		if area!="royalia" and rng.randf()>.32:
			continue
		add(LAND[area][0],p,.96,rng.randf()*TAU)
		if rng.randf()<.55:
			add([LAND[area][2],"wild",LAND[area][1]][cell.x%3],p,rng.randf_range(.64,1.15),rng.randf()*TAU)
		if area!="royalia" and rng.randf()<.07:
			add(LAND[area][4],p,rng.randf_range(.86,1.22),rng.randf()*TAU)

# The centre chamber is narrower on the split floors. Fit the seal to
# the nearest closed cell, measured from its actual edge, not its centre.
static func centre_clearance(c) -> float:
	var radius:=4.75
	for dy in range(-5,6):
		for dx in range(-5,6):
			if not c.ground_at(24+dx,26+dy):
				var nearest:=Vector2(maxf(0.,absf(dx)-.5),maxf(0.,absf(dy)-.5))
				radius=minf(radius,nearest.length()-.32)
	return maxf(0.,radius)

# A snow-covered boulder reads as a solid wall. Keep loose fragments on
# walkable ground ankle-high, and put the tall rim on the blocked side.
func rubble(c,part: String,p: Vector3,scale: float,turn: float) -> void:
	var x:=floori(p.x)
	var y:=floori(-p.z)
	if Vector2i(x,y) in crossings and c.walkable(x,y):
		add("pebble",p,minf(.53,scale),turn)
		return
	if part!="snowcap":
		add(part,p,scale,turn)
		return
	if c.walkable(x,y):
		for step in [Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT,Vector2i.UP]:
			if not c.ground_at(x+step.x,y+step.y):
				add("snowcap",Vector3(x+.5+step.x*.76,-.056,-y-.5-step.y*.76),scale*.86,turn)
				return
		scale=minf(.58,scale*.55)
		p.y=-.09
	add("snowcap",p,scale,turn)

# The field camera looks along a diagonal. A tree three tiles high can
# cover a standing actor from two to three cells in front of its home.
# Use the fixed spawn table, never a partial network snapshot or moving mobs.
func tree_clearings() -> Dictionary:
	var cells:={}
	var path:="res://maps/mobs.txt"
	if indoors or area=="sands" or not FileAccess.file_exists(path):
		return cells
	var zone:=area+"."
	for line in FileAccess.get_file_as_string(path).split("\n"):
		if not line.begins_with(zone):
			continue
		var row:=line.split(" ",false)
		if row.size()<8:
			continue
		var home:=Vector2i(int(row[5]),int(row[6]))
		for dx in 4:
			for dy in range(maxi(0,dx-1),mini(4,dx+2)):
				cells[home+Vector2i(dx,-dy)]=true
	return cells

func rural(c) -> void:
	var set_: Array=LAND[area]
	var width: int=ground.size.x
	var depth: int=ground.size.y
	high_tower=c.map_key=="tower"
	var lanes := road_rows(depth)
	if floor_id:
		dais_radius=centre_clearance(c)
	sector_width=96*c.chart.scale_for(c.map_key)
	var lush := area in ["grassland","greenmarch","elfwood","shadowmoor","sands"]
	var forest := area in ["greenmarch","elfwood"]
	var clearings:={} if c.maze_floor else tree_clearings()
	for j in range(2,width-1):
		var slot := int(j/sector_width)
		var kind := str(set_[4])
		var flower := str(set_[2])
		if area=="grassland":
			kind=["olive","spruce","bare"][slot]
			flower=["sun","wild","heather"][slot]
		if area=="elfwood":
			kind=["cedar","lime","autumn"][slot%3]
		if area=="frostvalley" and slot==0:
			kind="spruce"
		for y in range(2,depth-2):
			if not c.walkable(j,y):
				continue
			var lane := mini(absi(y-lanes.x),absi(y-lanes.y))
			var p := Vector3(j+rng.randf(),.006,-y-rng.randf())
			var r := rng.randf()
			var turn := rng.randf()*TAU
			var s := rng.randf_range(.68,1.22)
			var edge: bool = not c.ground_at(j-1,y) or not c.ground_at(j,y+1)
			if floor_id:
				if Vector2(p.x-24.5,p.z+26.5).length()<dais_radius+.88:
					continue
				if edge and r<.31:
					add("rubble" if r<.11 else "pebble",p,s*.74,turn)
				continue
			if lane<=1:
				if r<.09:
					add("pebble",p,s*.55,turn)
				continue
			# Preserve the random sequence outside the crossing. Low stubble
			# frames each landing while leaving a wolf's shoulders in view.
			if Vector2i(j,y) in crossings:
				if lush and area!="sands" and r<.58:
					add("short",p,s*.49,turn)
				elif r>.93:
					add("pebble",p,s*.42,turn)
				continue
			var band := sin(p.x*.62+cos(p.z*.72))*cos(p.z*.46+p.x*.1)+.51*sin(p.z*.21-p.x*.32)
			if lush and area!="sands" and band>-.49 and lane>=2 and lane<=10:
				add(set_[0],p+Vector3(.34,0,-.17),.74+.25*cos(p.x),turn+2.1)
				if band>.17:
					add("fern" if forest else "short",p+Vector3(-.12,0,.49),s*.88,turn+1.)
					if r>.76:
						add("wild" if band>.55 else flower,p,s*.96,turn)
			if edge and r<.47:
				rubble(c,set_[5],p,s*1.45,turn)
			elif lane>=5 and r<(.058 if forest else .018) and band>.03:
				if Vector2i(j,y) in clearings:
					# Replace this one cluster without changing the random sequence.
					add(set_[0],p,s*.62,turn)
					add("pebble",p+Vector3(.55,0,.48),s*.51,turn)
				else:
					add(kind,p,s*(1.19 if forest else .88),turn)
					rubble(c,set_[3],p+Vector3(.55,0,.48),s,turn)
			elif r<(.11 if forest else .049) and band>-.24:
				rubble(c,set_[3 if band>.23 else 5],p,s,turn)
			elif r<(.72 if lush else .26) and band>-.52:
				if area=="grassland" and slot==0 and y>=36 and j%192<33 and j%192>10:
					add("wheat",p,s*1.35,turn)
				elif r<.17 and band>.31:
					add(flower,p,s,turn)
				else:
					add(set_[1 if band>.62 else 0],p,s,turn)
			elif r>.94:
				add("pebble",p,s,turn)
	if floor_id:
		for pos in c.tower_data().points:
			add("socket",Vector3(pos[0]+.5,0,-pos[1]-.5),.62)
		for side in [-1,1]:
			add("plinth",Vector3(24.5+side*3.,0,-9.5),.99)
			add("plinth",Vector3(24.5+side*3.,0,-39.5),1.21)
			for j in 4:
				var p := Vector3(24.5+side*(6.+floor_id%3),0,-16.-j*6.)
				if c.walkable(floori(p.x),floori(-p.z)):
					add("ruin" if j==2 and floor_id%2 else "plinth",p,.83+j*.061,side*PI*.5)
		add("arch" if floor_id in [3,6,9,10] else "ruin",Vector3(24.5,0,-36.7),1.12)
		return
	if c.maze_floor:
		return
	for x in range(0,width,sector_width):
		for near in [8,sector_width-9]:
			add("beacon",Vector3(x+near+.5,0,-30),1.05)
		if area=="grassland" and x==0:
			add("olive",Vector3(14.29,0,-40.91),1.13,.42)
			add("autumn",Vector3(23.7,0,-41.28),1.16,.81)
			add("beacon",Vector3(18.3,0,-34.8),1.02)
			add("standard",Vector3(22.45,0,-35.45),.91,.62)
		if area in ["sands","cave"]:
			# Decorative growth around the ruined gate and along the bank.
			# The route remains clear and the fixture collision mask is untouched.
			for j in 7:
				var bank := Vector3(x+12.4+j*3.12,0,-32.-(4.26+sin(j*1.4))*(1 if j%3 else -1))
				if c.ground_at(floori(bank.x),floori(-bank.z)):
					var vein: String=Relief.GEODES.keys()[floori(float(x)/sector_width)%Relief.GEODES.size()]
					add("coral_fan" if area=="sands" else vein,bank,.84+.31*cos(j*1.52),j*2.4)
		if area in ["sands","shadowmoor","wasteland","cave","tower"]:
			add("arch" if area in ["tower","sands"] else "ruin",Vector3(x+22.4,0,-37.1),.87,.18)
			add("standard",Vector3(x+24.46,0,-36.7),1.16,.56)
			for i in [0,1,3,4]:
				var col := Vector3(x+14+i*4.2,0,-36.43)
				if c.walkable(floori(col.x),36):
					add("plinth",col,rng.randf_range(.62,1.13))
		if area=="frostvalley":
			for i in 6:
				add("snowpine",Vector3(x+14+i*2.37,0,-37.4-sin(i*3.8)),rng.randf_range(.79,1.32),rng.randf()*TAU)
		for j in 4:
			var base := Vector3(x+18.+j*18.,0,-36.-rng.randf()*2.)
			if forest:
				add("cedar" if j%2 else set_[4],base,1.28,j*.73)
			rubble(c,set_[5],base+Vector3(.8,0,.69),1.46,j*.82)

func finish(c=null) -> void:
	if area in TOWNS:
		garden()
	else:
		rural(c)
	for section in groups.values():
		for part in section:
			var layer := MultiMeshInstance3D.new()
			layer.name="Grove_"+part
			var mm := MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.mesh=Masonry.new().model(part,area) if part in BUILDINGS else Relief.new().build(part)
			mm.instance_count=section[part].size()
			for j in mm.instance_count:
				mm.set_instance_transform(j,section[part][j])
			layer.multimesh=mm
			layer.material_override=mat
			layer.visibility_range_end=42.
			layer.extra_cull_margin=.55
			if part in ["socket","turf","short","straw","moor","rush","pebble","frost","glow","wild","poppy","heather","orchid","sun"]:
				layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(layer)
	groups.clear()
	crossings.clear()
