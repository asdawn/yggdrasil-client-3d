extends RefCounted
## Screen-space sword and two-link arm. All calculations are made in
## right-facing atlas space. Only the final draw transform mirrors the cut.
const Plates = preload("res://plates.gd")
const STEEL := [Rect2(73,19,225,1213),Rect2(667,12,243,1222)]
const LEATHER := [Rect2(407,227,141,1004),Rect2(1026,227,142,1004)]
var style := 0
var waist: Vector2
var front: float
var side: float
var flip: int
var length: float
var draw_amount: float
var hilt: Vector2
var sheath_axis: Vector2
var contact: Vector2
var direction: float
var hit_angle: float
var end_angle: float


func setup(belt: Vector2, facing: float, mirror: int, hero: bool, drawn: float) -> void:
	front = cos(facing)
	side = absf(sin(facing))
	flip = mirror
	style = int(hero)
	waist = belt
	length = 77.0 if hero else 81.0
	draw_amount = drawn
	# Opposite hip to the sword arm. The mouth sits just below the guard.
	sheath_axis = Vector2(-0.61*side+0.20*front*flip,0.80).normalized()
	hilt = belt+Vector2(19.0*front*flip-2.0*side,8.0)-sheath_axis*(length*0.086)


# The painted pivot is the fist, 11% from the pommel. Clip at the throat
# while drawing so the blade never shows through the leather.
func piece(c: CanvasItem, src: Rect2, at: Vector2, pivot: Vector2, tilt: float, height: float, portion:=1.0) -> void:
	var tex := Plates.get_tex("art/journey/scabbards.png")
	if not tex:
		return
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for point: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2(1,portion),Vector2(0,portion)]:
		points.append(at+((point-pivot)*src.size*(height/src.size.y)).rotated(tilt))
		uv.append((src.position+point*src.size)/tex.get_size())
	c.draw_polygon(points,PackedColorArray([Color.WHITE]),uv,tex)


func sword(c: CanvasItem, hand: Vector2, tilt: float) -> void:
	piece(c,STEEL[style],hand,Vector2(0.495,0.11),tilt,length,exposed())


func scabbard(c: CanvasItem, _hero: bool) -> void:
	var mouth := hilt+sheath_axis*(length*0.086)
	var strap := Color("724731") if style==0 else Color("1c4a50")
	for i in 2:
		var loop := mouth+sheath_axis*length*(0.08+0.13*i)
		var rivet := waist+Vector2(front*flip*(10.0+i*5.0)+side*(5.0-i*16.0),1)
		c.draw_line(rivet,loop,Color("352423"),4,true)
		c.draw_line(rivet,loop,strap,2.7,true)
		c.draw_circle(rivet,1.65,Color("e9c980"))
	piece(c,LEATHER[style],mouth,Vector2(0.43,0.0),sheath_axis.angle()-PI/2,length*0.82)


func grip(shoulder: Vector2, loose: Vector2, target: Vector2, t: float) -> Vector2:
	# Rest in a high forward guard with a bent elbow. The sword, wrist and
	# shoulder rise together before the downward swing begins.
	var guard := shoulder+Vector2(27.0*side+6.0*front*flip,22.0+3.0*front+style*3.0)
	if draw_amount<1.0:
		if draw_amount<0.26:
			return loose.lerp(hilt,smoothstep(0.0,0.26,draw_amount))
		var pulled := hilt-sheath_axis*36.0
		if draw_amount<0.65:
			return hilt.lerp(pulled,smoothstep(0.26,0.65,draw_amount))
		return pulled.lerp(guard,smoothstep(0.65,1.0,draw_amount))
	var high := shoulder+Vector2(24.0*side-7.0*front*flip,-18.0)
	var offset := target-shoulder
	contact = shoulder+Vector2(44.0*side,front*28.0+8.0)
	if not target.is_zero_approx() and offset.length()>54.0:
		contact = shoulder+offset.normalized()*48.0
	# Compute the impact direction from the final wrist, not the moving
	# wrist. Otherwise the sword can reverse halfway through a slash.
	var toward := Vector2(side,front)
	if not target.is_zero_approx() and offset.length()>54.0:
		toward = contact.direction_to(target)
	direction = 1.0 if side>0.38 else (-flip if front>0 else flip)
	hit_angle = atan2(toward.x*direction,-toward.y)
	if front>0.8 and hit_angle<0.0:
		hit_angle += TAU
	end_angle = minf(hit_angle+0.55,PI+0.24)
	if front< -0.90:
		end_angle = 0.4
	var follow := shoulder+Vector2(30.0*side+4.0*front*flip,35.0+7.0*front)
	if t<0.23:
		return guard.lerp(high,smoothstep(0.0,0.23,t))
	if t<0.5:
		var a := (t-0.23)/0.27
		return high.lerp(contact,a*a*(2.0-a))+Vector2(side*8,-5)*sin(PI*a)
	if t<0.67:
		var b := (t-0.5)/0.17
		return contact.lerp(follow,b*(2.0-b))
	return follow.lerp(guard,smoothstep(0.67,1.0,t))


func elbow(shoulder: Vector2, hand: Vector2) -> Vector2:
	var axis := hand-shoulder
	var bend := sqrt(maxf(0.0,25.6*25.6-axis.length_squared()*0.25))
	var normal := Vector2(-axis.y,axis.x).normalized()
	if side<0.38:
		# A front-view elbow is foreshortened and stays outside the ribs.
		normal = Vector2(-flip*front,1.0).normalized()
		bend *= 0.72
	return (shoulder+hand)*0.5+normal*bend


func angle(t: float) -> float:
	# Zero tilt from vertical means point up. In profile both orientations
	# follow the same high-to-low arc before mirroring into world space.
	var rest := 0.68*side-0.32*front*flip
	if draw_amount<1.0:
		var in_sheath := atan2(-sheath_axis.x,sheath_axis.y)
		# Rotate past the ground and forward, never through the face.
		var guard := -PI+rest
		if side<0.38 and in_sheath>0:
			guard += TAU
		return lerpf(in_sheath,guard,smoothstep(0.65,1.0,draw_amount))
	var high := -0.08*direction
	var cut := hit_angle*direction
	var low := end_angle*direction
	if t<0.23:
		return -PI+lerpf(rest,high,smoothstep(0.0,0.23,t))
	if t<0.50:
		return -PI+lerpf(high,cut,pow((t-0.23)/0.27,1.65))
	if t<0.67:
		return -PI+lerpf(cut,low,1.0-pow((0.67-t)/0.17,2))
	return -PI+lerpf(low,rest,smoothstep(0.67,1.0,t))


func exposed() -> float:
	if draw_amount<=0.26:
		return 0.196
	if draw_amount<0.65:
		return 0.196+36.0/length*smoothstep(0.26,0.65,draw_amount)
	return lerpf(0.196+36.0/length,1.0,smoothstep(0.65,0.82,draw_amount))
