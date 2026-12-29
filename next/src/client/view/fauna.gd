extends RefCounted
## Keep a separate track for each entity. Repeated snapshots at the same
## cell do not restart its stride, attack or recovery.
const Sheets = preload("res://view/fauna_frames.gd")
const Journey = preload("res://view/journey_art.gd")
const Plates = preload("res://plates.gd")
const CYCLE := [0,1,2,3]
const FLAP := [0,1,2,3,2,1]
var origin := Vector2.ZERO
var target := Vector2.ZERO
var heading := Vector2.DOWN
var start := -100.0
var duration := 1.0
var phase := 0.0
var distance := 0.0
var impact := -100.0
var winding := false
var ready := false


func progress(now: float) -> float:
	return clampf((now-start)/duration,0.0,1.0)


func position(now: float) -> Vector2:
	return origin.lerp(target,progress(now))


func update(m: Dictionary, viewer: Vector2i, now: float, speed: float) -> void:
	var cell := Vector2(m.x,m.y)
	var dir := cell-target
	if not ready or dir.length()>1.5:
		origin = cell
		target = cell
		start = now-100.0
		phase = float(m.slot%4)/4.0
		distance = 0.0
		impact = now-100.0
		winding = false
		ready = true
	elif not dir.is_zero_approx():
		origin = position(now)
		phase = fposmod(phase+distance*progress(now),1.0)
		target = cell
		distance = target.distance_to(origin)
		duration = 20000.0/speed
		start = now
		heading = Vector2(dir.x,-dir.y)
	if winding and m.wind==0:
		impact = now
	winding = m.wind>0
	if winding or (progress(now)>=1.0 and now-impact>=6.0):
		var aim := Vector2(m.get("aim",Vector2i.ZERO)) if winding else Vector2.ZERO
		if aim.is_zero_approx():
			aim = Vector2(viewer)
		var look := aim-cell
		if not look.is_zero_approx():
			heading = Vector2(look.x,-look.y)


func frame(m: Dictionary, now: float) -> int:
	if now-m.get("flash",-100)<2.5:
		return 2
	if winding:
		return 4
	if now-impact<6.0:
		return 5 if now-impact<3.8 else 2
	if m.art=="bat":
		return FLAP[floori(now*0.65+m.slot)%FLAP.size()]
	if progress(now)<1.0:
		return CYCLE[floori(4.0*(phase+distance*progress(now)))%4]
	return 0


func paint(c: CanvasItem, m: Dictionary, foot: Vector2, size: float, now: float) -> void:
	var age := now-impact
	var pose := frame(m,now)
	var flying: bool = m.art in ["bat","spirit"]
	var lift := size*(0.17+0.04*sin(now*0.38+m.slot)) if flying else 0.0
	var tint := Color.WHITE
	var forward := 0.0
	if winding:
		tint = Color(1.28,0.78,0.68)
		forward = -0.06*smoothstep(8.0,0.0,float(m.wind))
	elif age<6.0:
		forward = 0.22*sin(PI*age/6.0)
	if now-m.get("flash",-100)<3:
		tint = Color(1.8,1.6,1.45)
		forward = -0.09
	var offset := Vector2(0,-lift)+heading.normalized()*size*forward
	sprite(c,m.art,foot,size,heading,pose,offset,tint)


static func row(direction: Vector2) -> int:
	return clampi(roundi(atan2(absf(direction.x),direction.y)/(PI/4.0)),0,4)


static func sprite(c: CanvasItem, family: String, foot: Vector2, size: float, dir: Vector2,
		pose: int, offset := Vector2.ZERO, tint := Color.WHITE) -> void:
	var idx := preload("res://field_art.gd").FRONTIER.find(family)
	var view := row(dir)
	var sheet: Texture2D
	var region: Rect2
	if idx>=0:
		var xs := [0,242,500,746,986,1261] if idx<5 else [0,252,505,755,1007,1261]
		var ys := [0,222,484,716,974,1247] if idx<5 else [0,254,500,737,997,1247]
		var i: int = [0,1,0,2,3,4][pose]
		if idx==4:
			xs[4] = 979
		if idx==8:
			ys[3] = 724
		var j := idx%5
		sheet = Plates.get_tex("art/fauna/greenmarch.png") if idx<5 else Plates.get_sprite("art/fauna/shadowmoor.png")
		region = Rect2(xs[i]+1,ys[j]+1,xs[i+1]-xs[i]-2,ys[j+1]-ys[j]-2)
	else:
		sheet = Plates.get_tex("art/fauna/"+family+".png")
		region = Sheets.FRAMES[family][view][pose]
	if not sheet:
		return
	var mirror := dir.x<0
	# The archer's three-quarter locomotion drawings face left in the source.
	if family=="archer" and view==1 and pose<4:
		mirror = not mirror
	var dims := region.size*(size/(225.0 if idx>=0 else 210.0))
	Journey.shadow(c,foot,size)
	c.draw_set_transform(foot+offset,0,Vector2(-1 if mirror else 1,1))
	var baseline := -dims.y
	if idx>=5:
		baseline += [0.17,0.07,0.04,0.03,0.035][idx-5]*size
	if family=="bat":
		baseline = -0.37*size-dims.y*0.5
	c.draw_texture_rect_region(sheet,Rect2(Vector2(-dims.x*0.5,baseline),dims),region,tint)
	c.draw_set_transform(Vector2.ZERO)
