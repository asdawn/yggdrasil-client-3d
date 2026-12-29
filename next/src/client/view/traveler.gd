extends RefCounted
## Orthographic character rig. Distances use a 160-unit reference figure.
## Project the two chains on each side of the pelvis, then layer the near
## limbs, mantle and equipment according to the camera-facing side.
const Gait = preload("res://view/gait.gd")
var blade := preload("res://view/blade.gd").new()
const Plates = preload("res://plates.gd")
const Comfort = preload("res://ui/comfort.gd")
const ROW := {"hero":0,"warrior_m":1,"mage_f":2,"archer_f":3}
const TOP := [9,285,564,831]
const BASE := [268,545,810,1094]
# The joint is at the belt, not at the centre of the hair or cape.
const BELTS := [[153,445,708,984,1250],[152,441,705,984,1250],
	[153,444,709,984,1250],[153,444,710,980,1250]]
const CUT := [18,296,568,844,1123,1380]
# Waist, cape, wrist, greave, weapon. Bounds exclude neighbouring drawings.
const KIT := [
	[Rect2(42,12,266,269),Rect2(338,10,310,274),Rect2(719,17,87,264),Rect2(946,10,145,269),Rect2(1214,0,85,278)],
	[Rect2(42,319,266,216),Rect2(348,290,282,265),Rect2(705,300,109,251),Rect2(944,300,151,249),Rect2(1206,284,100,266)],
	[Rect2(31,562,285,271),Rect2(366,562,251,272),Rect2(715,569,82,263),Rect2(939,599,143,222),Rect2(1225,553,62,280)],
	[Rect2(44,877,260,205),Rect2(338,852,308,261),Rect2(711,855,90,253),Rect2(935,851,154,257),Rect2(1219,839,81,273)]]
const LIMBS := [
	[Rect2(138,65,169,288),Rect2(473,52,141,305),Rect2(790,38,144,333)],
	[Rect2(126,398,182,283),Rect2(461,390,160,316),Rect2(791,379,138,339)],
	[Rect2(132,759,169,273),Rect2(467,734,150,323),Rect2(798,743,124,315)],
	[Rect2(136,1113,177,280),Rect2(465,1099,155,318),Rect2(797,1087,128,334)]]
const STRIPS := 8
static var cloth_indices := PackedInt32Array()
var canvas: CanvasItem
var parts: Texture2D
var limbs: Texture2D
var row: int
var side: float
var front: float
var phase: float
var weight: float
var sprint: float
var hip: float
var segment: float
var pelvis_shift: float
var belt: Vector2
var lean: float
var reach: float
var flip: int
var swing_time: float
var aim: Vector2
var sway: float
var clock: float


static func supported(id: String) -> bool:
	return ROW.has(id)


func draw(c: CanvasItem, id: String, anchor: Vector2, extent: float, pose: Vector4,
		time: float, attack := -1.0, hurt := false, target := Vector2.ZERO, drawn := 0.0) -> void:
	canvas = c
	row = ROW[id]
	parts = Plates.get_tex("art/journey/kit.png")
	limbs = Plates.get_tex("art/journey/limbs.png")
	phase = pose.x
	weight = pose.y
	sprint = pose.z
	front = cos(pose.w)
	side = absf(sin(pose.w))
	clock = 0.0 if Comfort.reduced else time
	swing_time = attack
	reach = smoothstep(0.16,0.47,attack)*(1.0-smoothstep(0.65,1.0,attack))
	var scale := extent*0.9/Gait.HEIGHT
	flip = -1 if sin(pose.w)<-0.001 else 1
	aim = target*Vector2(flip,1)/scale
	canvas.draw_set_transform(anchor,0,Vector2(flip,1)*scale)
	# Atlas space is mirrored. Keep the phase attached to the anatomical
	# limb, even when a turn changes which shoulder is closest to the camera.
	var light := row!=1
	segment = 36.5 if light else 39.0
	pelvis_shift = weight*lerpf(1.5,4.5,sprint) if light else 0.0
	var far := Gait.foot(phase+limb_phase(1),weight,sprint,light)
	var near := Gait.foot(phase+limb_phase(-1),weight,sprint,light)
	if row<=1:
		var lead := 12.0*drawn*(1.0-weight)*flip
		near.x += lead
		far.x -= lead
	var passing := sin(phase*TAU)*flip
	var extension := 2.0*segment-0.2
	hip = extension+lerpf(2.2,passing*passing*1.5,weight)
	for f: Vector3 in [far,near]:
		hip = minf(hip,7.0+f.y+sqrt(maxf(0.0,extension*extension-f.x*f.x)))
	sway = (-1.25 if light else -1.8)*weight*passing
	belt = Vector2(front*sway,-hip-12.0)
	lean = side*(weight*lerpf(0.04,0.155,sprint)+reach*0.19-(0.13 if hurt else 0.0))
	var sword := row<=1
	if sword:
		blade.setup(belt,pose.w,flip,row==0,drawn)
	if front>=-0.01:
		_mantle()
	var sheath_behind := front< -0.3 or (side>0.85 and flip==1)
	if sword and sheath_behind:
		_scabbard()
	var far_arm_behind := front<=0.32
	if far_arm_behind:
		_arm(1,far)
	if front*(far.x-near.x)>side*16.0:
		_leg(-1,near)
		_leg(1,far)
	else:
		_leg(1,far)
		_leg(-1,near)
	_skirt(far,near)
	if sword and not sheath_behind:
		_scabbard()
	if not far_arm_behind:
		_arm(1,far)
	_torso(hurt)
	_arm(-1,near)
	if front< -0.01:
		_mantle()
	canvas.draw_set_transform(Vector2.ZERO)
	canvas = null


func _project(lateral: float, forward: float, altitude: float) -> Vector2:
	return Vector2(front*lateral+side*forward,-altitude+0.41*(front*forward-side*lateral))


func _part(index: int, pivot: Vector2, origin: Vector2, dims: Vector2, angle: float, shade := 1.0, visible_height := 1.0) -> void:
	var atlas := parts if index<5 else limbs
	var src: Rect2 = KIT[row][index] if index<5 else LIMBS[row][index-5]
	var corners := PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
	var uv := PackedVector2Array()
	var pts := PackedVector2Array()
	for v in corners:
		v.y *= visible_height
		pts.append(pivot+((v-origin)*dims).rotated(angle))
		uv.append((src.position+v*src.size)/atlas.get_size())
	canvas.draw_polygon(pts,PackedColorArray([Color(shade,shade,shade)]),uv,atlas)


func _torso(hurt: bool) -> void:
	var col := clampi(roundi(acos(clampf(front,-1,1))/(PI/4.0)),0,4)
	var src := Rect2(CUT[col],TOP[row],CUT[col+1]-CUT[col],BASE[row]-TOP[row])
	var atlas := Plates.get_tex("art/journey/torso.png")
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	var breathe := (1.0-weight)*sin(clock*2.4+row)*0.65
	var h := 67.0+breathe
	var pivot := Vector2(BELTS[row][col],BASE[row])
	var twist := weight*cos(TAU*phase)*0.025*front
	for v in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		var p: Vector2 = src.position+v*src.size
		pts.append(belt+((p-pivot)*Vector2(67.0,h)/src.size.y).rotated(lean+twist))
		uv.append(p/atlas.get_size())
	canvas.draw_polygon(pts,PackedColorArray([Color(1.38,0.69,0.62) if hurt else Color.WHITE]),uv,atlas)


func _leg(signum: int, f: Vector3) -> void:
	var z := 7.0+f.y
	var lateral := signum*(8.0 if row==1 else 6.6)
	var k := Gait.knee(Vector2(0,hip),Vector2(f.x,z),segment)
	k.x = lerpf(2.5,k.x,weight)
	var thigh := _project(lateral+sway,-pelvis_shift,hip)
	var knee := _project(lateral,k.x-pelvis_shift,k.y)
	var ankle := _project(lateral+signum*(1.0-weight)*2.0,f.x-pelvis_shift,z)
	var shade := 0.79 if signum>0 and side>0.32 else 1.0
	var upper := knee-thigh
	var thigh_size := Vector2(19.0 if row==1 else 16.5,upper.length()+11.0)
	_part(6,knee,Vector2(0.5,0.83),thigh_size,upper.angle()-PI/2.0,shade)
	_boot(knee,ankle,f.z,shade)


# The shaft follows the shin. Below the ankle the sole stays parallel to
# the ground while planted, and pivots independently in the swing phase.
func _boot(knee: Vector2, ankle: Vector2, roll: float, shade: float) -> void:
	var profile := side>=0.38
	var atlas := parts if profile else limbs
	var region: Rect2 = KIT[row][3] if profile else LIMBS[row][2]
	var width := 16.0 if row==1 else 13.5
	if profile:
		width = (24.0 if row==1 else 21.5)*(0.66+0.34*side)
	var heel := 0.295 if profile else 0.5
	var shin := ankle-knee
	var axis := atan2(-shin.x,shin.y)
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	for y: float in [0.0,0.64,0.82,1.0]:
		var joint := smoothstep(0.60,0.92,y)
		var tilt := lerp_angle(axis,roll*side,joint)
		var center := ankle+Vector2(0,(y-0.82)*44.0).rotated(roll*side)
		if y<0.82:
			center = ankle+shin*((y-0.82)/0.765)
		for x: float in [0.0,1.0]:
			pts.append(center+Vector2(width*(x-heel),0).rotated(tilt))
			uv.append((region.position+Vector2(x,y)*region.size)/atlas.get_size())
			colors.append(Color(shade,shade,shade))
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(),
		PackedInt32Array([0,1,2,1,3,2,2,3,4,3,5,4,4,5,6,5,7,6]),pts,colors,uv,
		PackedInt32Array(),PackedFloat32Array(),atlas.get_rid())


func right_limb(signum: int) -> bool:
	return signum*flip<0


func limb_phase(signum: int) -> float:
	return 0.5 if right_limb(signum) else 0.0


func _scabbard() -> void:
	blade.scabbard(canvas,row==0)
	if blade.draw_amount<=0.26:
		blade.sword(canvas,blade.hilt,blade.angle(-1))


func _arm(signum: int, f: Vector3) -> void:
	var strong := right_limb(signum)
	var armed := strong if row!=3 else not strong
	var swing := -f.x/41.0
	var counter := swing*lerpf(0.46,0.75,sprint)
	var bend := lerpf(0.21,0.95,weight*sprint)
	if armed and row==2:
		counter *= 0.38
		bend += 0.58
	if armed and row>1:
		counter = lerpf(counter,1.02,reach)
		bend = lerpf(bend,0.38,reach)
	var x := (17.0 if row==1 else 14.8)*signum
	var shoulder := belt+Vector2(35.0*lean+x*front,-28.5-signum*side*1.65)
	var elbow := shoulder+_project(signum*3.3,sin(counter-bend*0.55)*25.0,-cos(counter-bend*0.55)*25.0)
	var fist := elbow+_project(signum*2.2,sin(counter+bend*0.7)*26.5,-cos(counter+bend*0.7)*26.5)
	if armed and row<=1 and blade.draw_amount>0:
		fist = blade.grip(shoulder,fist,aim,swing_time)
		elbow = elbow.lerp(blade.elbow(shoulder,fist),smoothstep(0.0,0.26,blade.draw_amount))
	var shade := 0.82 if signum>0 and side>0.25 else 1.0
	var width := 12.0 if row==1 else 9.6
	var upper := elbow-shoulder
	var mirror := -1 if signum*front>0.3 else 1
	_part(5,shoulder,Vector2(0.49,0.22),Vector2(mirror*width*1.62,upper.length()+10),upper.angle()-PI/2.0,shade)
	if armed:
		_weapon(fist,counter,signum)
	var fore := fist-elbow
	_part(2,fist,Vector2(0.5,0.87),Vector2(width*1.21,fore.length()*1.26),fore.angle()-PI/2.0,shade)


func _weapon(fist: Vector2, swing: float, signum: int) -> void:
	var tilt := 0.065*weight*sin(phase*TAU+0.6)
	match row:
		0,1:
			if blade.draw_amount<=0.26:
				return
			var length := blade.length
			var angle := blade.angle(swing_time)
			if swing_time>0.27 and swing_time<0.67 and not Comfort.reduced:
				var fade := 1.0-smoothstep(0.5,0.67,swing_time)
				var edge := blade.angle(maxf(0.23,swing_time-0.135))
				for i in 3:
					canvas.draw_arc(fist,length*0.81-i*2.6,edge+PI/2,angle+PI/2,
						16,Color(1.0,0.84,0.5,fade*(0.76-0.24*i)),2.2,true)
			blade.sword(canvas,fist,angle)
		2:
			_part(4,fist,Vector2(0.5,0.56),Vector2(22,119),-0.28*front*flip+0.48*side+tilt+reach*0.82)
		3:
			_part(4,fist,Vector2(0.3,0.5),Vector2(-23 if signum>0 else 23,83),-0.36+tilt-swing*0.5)


func _mantle() -> void:
	var drift := weight*lerpf(16.0,45.0,sprint)
	var start := belt+Vector2(-side*9.0+lean*23.0,-34.0)
	var length := (101.0 if row!=3 else 90.0)-drift*0.38
	if front< -0.01:
		# The upper back is already on the directional chest piece.
		start = belt+Vector2(-side*6.0,-4.0)
		length -= 30.0
	_cloth(1,start,84.0-32.0*side,94.0-34.0*side,length,-side*(16.0+drift),0)


func _skirt(a: Vector3,b: Vector3) -> void:
	var long := row==0 or row==2
	var spread := absf(a.x-b.x)*0.5
	var width := (71.0 if long else 53.0)+side*spread*(0.86 if long else 0.6)
	var length := (68.0 if long else 37.0)-weight*(3.0+2.5*sprint)
	_cloth(0,belt-Vector2(0,4),72.0 if long else 54.0,width,length,side*(4.0-6.0*weight-pelvis_shift),spread)


# Each draped strip trails its attachment, with progressively delayed folds.
func _cloth(part: int, at: Vector2, top: float, bottom: float, length: float, trail: float, spread: float) -> void:
	if cloth_indices.is_empty():
		for j in STRIPS:
			var n := 2*j
			cloth_indices.append_array(PackedInt32Array([n,n+1,n+2,n+1,n+3,n+2]))
	var region: Rect2 = KIT[row][part]
	var uv := PackedVector2Array()
	var pts := PackedVector2Array()
	var colors := PackedColorArray()
	var flutter := weight*(1.4+sprint*1.5) if part==0 else 2.0+weight*(2.0+sprint*2.5)
	if Comfort.reduced:
		flutter = 0.0
	for i in range(STRIPS+1):
		var y := float(i)/STRIPS
		var wave := sin(phase*TAU-y*3.6)*weight+0.37*sin(clock*2.8-y*4.2)
		var center := at+Vector2(trail*y*y+flutter*wave*y,length*y)
		var half := lerpf(top,bottom,y)*0.5
		for s in [-1.0,1.0]:
			var lift: float = y*y*(s*wave*flutter*0.48-spread*0.07)
			var pleat := 0.0
			if part==0 and s>0 and row in [0,2]:
				pleat = side*weight*sin(PI*y)*(9+10*sprint)
			pts.append(center+Vector2(half*s+pleat,lift))
			uv.append((region.position+Vector2(0.5+s*0.5,y)*region.size)/parts.get_size())
			var v: float = 1.0+0.05*y*s*wave
			colors.append(Color(v,v,v))
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(),cloth_indices,pts,colors,uv,
			PackedInt32Array(),PackedFloat32Array(),parts.get_rid())
