extends RefCounted
## North is +Y in the world. Battle positions are screen coordinates.
const Art = preload("res://field_art.gd")
const Ambient = preload("res://view/ambient.gd")
const Gait = preload("res://view/gait.gd")
const Traveler = preload("res://view/traveler.gd")
static var rig := Traveler.new()
const Plates = preload("res://plates.gd")
const View = preload("res://view_math.gd")
const GOLD := Color("ffd991")
const MINT := Color("8cebc9")
const INK := Color("0c1622")
const BARRICADE := 0
const WAGON := 1
const COLUMN := 2
const SPLINTERS := 3
const BRAZIER := 4
const COCOON := 5
const SEAL := 6
const PORTAL := 7
const STALL := 8
const FORGE := 9
const GATE := 10
const FOUNTAIN := 11
const CYPRESS := 12
const OLIVE := 13
const CRAG := 14
const CRYSTAL := 15
static var tiles := {}
static var light: GradientTexture2D

static func tile(sheet: String, cell: int) -> Texture2D:
	var key := sheet+str(cell)
	if tiles.has(key):
		return tiles[key]
	var tex := Plates.get_tex("art/journey/"+sheet+".png")
	if tex==null:
		return null
	var result := AtlasTexture.new()
	result.atlas = tex
	var side := tex.get_width()/4.0
	result.region = Rect2(roundf(cell%4*side)+2,roundf(floori(cell/4.0)*side)+2,floorf(side)-4,floorf(side)-4)
	result.filter_clip = true
	tiles[key] = result
	return result

static func direction(delta: Vector2) -> Vector2i:
	if delta.is_zero_approx():
		return Vector2i(0,-1)
	return Vector2i(Vector2.RIGHT.rotated(roundf(delta.angle()/(PI/4))*PI/4).round())

# Sole line in each 309 px directional tile (idle, left step, right step).
# The drawings have different bottom margins, especially in profile.
const SOLES := {
	"warrior_m": [293,293,293,294, 291,291,283,293, 293,293,285,294],
	"mage_f": [297,298,298,299, 297,297,291,297, 296,295,291,299],
	"archer_f": [301,302,302,301, 301,301,298,302, 299,300,296,302],
}

static func pose(id: String, action: String, facing: Vector2i, second: bool) -> Texture2D:
	if facing==Vector2i(0,-1) or facing==Vector2i.ZERO or id not in Art.HD or action in ["hit","down"]:
		return Art.pose(id,action,Vector2i.ZERO,second)
	var column := 0 if facing.x==0 else 2-facing.y
	var row := 3 if action=="cast" else (1+int(second) if action=="walk" else 0)
	var index := row*4+column
	var tex := tile(id,index)
	if tex and row<3 and not tex.has_meta("sole"):
		tex.set_meta("sole",SOLES[id][index])
	return tex

static func glow(c, pos: Vector2, radius: float, color: Color) -> void:
	if not light:
		light = GradientTexture2D.new()
		light.width = 128
		light.height = 128
		light.gradient = Gradient.new()
		light.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0.3),Color.TRANSPARENT])
		light.gradient.offsets = PackedFloat32Array([0,0.44,1])
		light.fill = GradientTexture2D.FILL_RADIAL
		light.fill_from = Vector2(0.5,0.5)
		light.fill_to = Vector2(0.5,0)
	c.draw_texture_rect(light,Rect2(pos-Vector2.ONE*radius,Vector2.ONE*radius*2),false,color)

static func gear(c,foot: Vector2, extent: float, slot: int, clock: int) -> void:
	if slot==0:
		return
	# A coloured cut stone carried on the shoulder also identifies the active slot.
	var at := foot+Vector2(-0.23,-0.68)*extent
	var tint: Color = [GOLD,Color("ff9b73"),MINT,Color("e1da87"),Color("c8a6ff"),Color("8dd9ff"),Color("ff93b9"),Color("a0eeee")][slot-1]
	glow(c,at,extent*0.19,Color(tint,0.55+sin(clock*0.12)*0.12))
	for k in [1.0,0.62]:
		var r: float = maxf(5.0,extent*0.045)*k
		c.draw_colored_polygon(PackedVector2Array([at+Vector2.UP*r*1.3,at+Vector2.LEFT*r,at+Vector2.DOWN*r*1.3,at+Vector2.RIGHT*r]),INK if k==1.0 else tint)

static func shadow(c,foot: Vector2, size: float) -> void:
	c.draw_set_transform(foot,0,Vector2(1,0.35))
	glow(c,Vector2.ZERO,size*0.44,Color("080c16bf"))
	c.draw_set_transform(Vector2.ZERO)

static func actor(c, tex: Texture2D, foot: Vector2, extent: float, lift: float, tint: Color, mirror: bool) -> void:
	if not tex:
		return
	var dims := tex.get_size()*(extent/tex.get_height())
	if tex is AtlasTexture:
		dims *= 0.95
	shadow(c,foot,extent)
	c.draw_set_transform(foot,0,Vector2(-1,1) if mirror else Vector2.ONE)
	var sole := float(tex.get_meta("sole",tex.get_height()*(0.95 if tex is AtlasTexture else 0.988)))
	c.draw_texture_rect(tex,Rect2(Vector2(-dims.x/2,-dims.y*sole/tex.get_height()-lift),dims),false,tint)
	c.draw_set_transform(Vector2.ZERO)


static func adventurer(c, id: String, foot: Vector2, extent: float, gait: Gait, now: float,
		state: String, facing: Vector2i, attack := 0.0, target := Vector2.ZERO, battle := false) -> void:
	if state=="down" or not Traveler.supported(id):
		var tex := pose(id,"walk" if state=="run" else state,facing,false)
		actor(c,tex,foot,extent,0,Color.WHITE,facing.x<0)
		return
	var sample := gait.sample(now)
	if state in ["cast","hit"]:
		sample.w = Gait.heading(facing)
	shadow(c,foot,extent)
	var drawn := 1.0 if battle or state=="cast" else gait.weapon(now)
	rig.draw(c,id,foot,extent,sample,now*0.05,attack if state=="cast" else -1.0,state=="hit",target,drawn)

static func resident(c, tex: Texture2D, foot: Vector2, extent: float, id: int) -> void:
	if not tex:
		return
	var dims := tex.get_size()*(extent/maxf(tex.get_width(),tex.get_height()))
	var baseline := 1.0
	if tex is AtlasTexture:
		dims *= 0.95
		baseline = 0.95
	shadow(c,foot,extent)
	var rect := Rect2(foot-Vector2(dims.x*0.5,dims.y*baseline),dims)
	Ambient.paint(c,tex,rect,Color.WHITE,"resident",c.tick_now*0.05,id)


const MOVING := {CYPRESS:"tree",OLIVE:"tree",STALL:"canopy",GATE:"banner",WAGON:"grain"}
static func prop(c, cell: int, foot: Vector2, size: float, tick: int, tint:=Color.WHITE) -> void:
	if foot.x < -size or foot.x>1280+size or foot.y<0 or foot.y>720+size:
		return
	var tex := tile("landmarks",cell)
	if not tex:
		return
	shadow(c,foot-Vector2(0,size*0.09),size*1.2)
	var rect := Rect2(foot-Vector2(size*0.5,size),Vector2.ONE*size)
	if MOVING.has(cell):
		Ambient.paint(c,tex,rect,tint,MOVING[cell],tick*0.05)
	else:
		c.draw_texture_rect(tex,rect,false,tint)
	if Comfort.reduced:
		return
	if cell==FOUNTAIN:
		_fountain(c,foot,size,tick,tint.a)
	if cell==FORGE:
		var chimney := foot+Vector2(0.117,-0.97)*size
		for j in 6:
			var drift := fposmod(tick*0.013+j/6.0,1.0)
			var puff := chimney+Vector2(drift*0.23+sin(drift*9)*0.025,-drift*0.49)*size
			glow(c,puff,size*(0.07+0.16*drift),Color(0.84,0.8,0.71,0.34*tint.a*sin(PI*drift)))
	if cell in [BRAZIER,FORGE,CRYSTAL,PORTAL]:
		var hot := cell in [BRAZIER,FORGE]
		var flame := foot-Vector2(0,size*(0.7 if cell==BRAZIER else 0.36))
		if cell==FORGE:
			flame = foot+Vector2(0.124,-0.39)*size
		var tone := Color("ffac40") if hot else Color("58e8ff")
		var scale := size*0.46 if cell==FORGE else size
		glow(c,flame,scale*(0.51+sin(tick*0.38+cell)*0.05),Color(tone,tint.a*(0.52 if hot else 0.22)))
		for i in 7:
			var age := fposmod(tick*0.034+i*0.39,1.0)
			var spark := flame+scale*Vector2(sin(i*8.2+age*2)*0.15,-age*0.52)
			c.draw_circle(spark,1.7,Color(tone,(1-age)*tint.a))


static func _fountain(c, foot: Vector2, size: float, tick: int, alpha: float) -> void:
	var water := Color("bdf8ff")
	for tier in 2:
		var center := foot-Vector2(0,size*(0.52 if tier==0 else 0.29))
		var width := size*(0.064 if tier==0 else 0.16)
		glow(c,center,width*1.7,Color("63deff",0.31*alpha))
		for j in 10:
			var age := fposmod(tick*0.054+j*0.321+tier*0.65,1.0)
			var drop := center+Vector2(width*sin(j*13.9),size*0.18*(age*age-1.0))
			c.draw_line(drop,drop+Vector2(0,2.0+age*5.0),Color(water,0.72*alpha*sin(PI*age)),1.6,true)
		c.draw_set_transform(center,0.0,Vector2(1,0.29))
		for j in 3:
			var age := fposmod(tick*0.024+j/3.0,1.0)
			c.draw_arc(Vector2.ZERO,width*(0.65+age),0.15,2.95,25,Color(water,alpha*(1-age)),1.8,true)
		c.draw_set_transform(Vector2.ZERO)

const Comfort = preload("res://ui/comfort.gd")
static func specks(c,tick: int,cold: bool, offset:=Vector2.ZERO) -> void:
	if Comfort.reduced:
		return
	var tint := Color("95e7ff") if cold else Color("ffe9a6")
	for i in 40:
		var f := i*123.13
		var x := fposmod(f+offset.x+tick*0.61+sin(f+tick*0.045)*18,1280)
		var y := 103+fposmod(f*17.9+offset.y+tick*(-0.45 if cold else 0.52),462)
		c.draw_circle(Vector2(x,y),1.2+i%3*0.36,Color(tint,0.31+0.26*sin(f+tick*0.047)))

static func arena(c, well: bool, tick: int) -> void:
	c.draw_rect(Rect2(-640,-360,2560,1440),INK)
	var img := Plates.get_tex("art/scene/arenas.png")
	if img:
		var rect := Rect2(0,94,1280,482)
		c.draw_texture_rect_region(img,rect,Rect2(0,513 if well else 1,1536,510),Color("efefff") if well else Color("e5dfd7"))
		for i in 24:
			var edge := Color(INK,0.82*pow(1-i/24.0,2))
			c.draw_line(Vector2(0,94+i),Vector2(1280,94+i),edge)
			c.draw_line(Vector2(0,575-i),Vector2(1280,575-i),edge)
		specks(c,tick,well)
	for y in [93,577]:
		c.draw_line(Vector2(0,y),Vector2(1280,y),Color("947345"),1)
		for side in [-1,1]:
			for i in 3:
				var center := Vector2(640+side*(10+i*17),y)
				c.draw_colored_polygon(PackedVector2Array([center+Vector2.LEFT*6,center+Vector2.UP*4,center+Vector2.RIGHT*6,center+Vector2.DOWN*4]),GOLD if i==0 else Color("ad8852"))

static func impact(c, at: Vector2, toward: Vector2, age: int, tint: Color, heavy:=false) -> void:
	if Comfort.reduced or age<0 or age>=10:
		return
	var t := age/10.0
	var radius := 56 if heavy else 30
	glow(c,at,radius*1.5,Color(tint,(1-t)*0.56))
	for i in 10:
		var dir := toward.rotated((i-5)*0.56)
		var pt := at+dir*(6+radius*(1.8*t-t*t)*(1+0.2*(i%3)))+Vector2.DOWN*20*t*t
		c.draw_line(pt,pt+dir*(1-t)*10,Color(tint,1-t),2,true)

static func trail(c,job: int,from: Vector2,to: Vector2,age: int) -> void:
	if age<0 or age>=8:
		return
	var t := age/8.0
	var axis := (to-from).normalized()
	var tint := [Color.WHITE,GOLD,Color("ffb257"),MINT][job] as Color
	if job==1:
		var end := axis.angle()+1.12-t*0.45
		for j in range(5):
			c.draw_arc(from,61+j*3,end-2.2*(1-t),end,30,Color(tint,(1-t)*(0.92-j*0.15)),3,true)
	else:
		var tip := from.lerp(to,minf(1,(age+1)/3.0))
		var tail := from.lerp(to,minf(1,age/5.0))
		if job==2:
			c.draw_line(tail,tip,Color("ff742a66"),8,true)
			glow(c,tip,34*(1-t),Color("ff9e39"))
		else:
			c.draw_line(tip-axis*30,tip,Color("472f1e"),4,true)
			for side in [-1,1]:
				c.draw_line(tip,tip-axis.rotated(0.48*side)*10,GOLD,2,true)
		c.draw_line(tail,tip,Color(tint,1-t),2.3,true)
	if age>=2:
		impact(c,to,axis,age-2,tint)
