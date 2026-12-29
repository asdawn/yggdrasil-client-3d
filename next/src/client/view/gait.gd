extends RefCounted
## Presentation clock in fractional simulation ticks. One cycle is two steps.
## Phase advances with rendered distance, including partial steps interrupted
## by a turn or an early snapshot. Never derive the leading foot from tick % N.
const WALK_STRIDE := 118.0
const RUN_STRIDE := 158.0
const LIGHT_WALK := 101.0
const LIGHT_RUN := 140.0
const WALK_SUPPORT := 0.52
const RUN_SUPPORT := 0.35
const REST := 3.2
const TURN := 2.4
const HEIGHT := 160.0
var start := -100.0
var duration := 1.0
var from_phase := 0.0
var cycles := 0.0
var from_weight := 0.0
var from_run := 0.0
var run := 0.0
var from_angle := 0.0
var angle := 0.0
var armed_until := -100.0
var draw_start := -100.0
const DRAW_TICKS := 9.0
const SHEATHE_TICKS := 12.0


func stow() -> void:
	armed_until = -100.0
	draw_start = -100.0


func alert(now: float) -> void:
	if now>armed_until:
		draw_start = now-weapon(now)*DRAW_TICKS
	armed_until = now+32.0


func weapon(now: float) -> float:
	if now<=armed_until:
		return clampf((now-draw_start)/DRAW_TICKS,0.0,1.0)
	return clampf(1.0-(now-armed_until)/SHEATHE_TICKS,0.0,1.0)


static func heading(direction: Vector2i) -> float:
	return atan2(direction.x,-direction.y)


func snap(direction: Vector2i) -> void:
	start = -100.0
	angle = heading(direction)
	from_angle = angle
	run = 0.0
	cycles = 0.0
	from_phase = 0.0


func weight(now: float) -> float:
	var age := now-start
	var engaged := lerpf(from_weight,1.0,smoothstep(0.0,1.75,age))
	return engaged*(1.0-smoothstep(duration+0.35,duration+REST,age))


func sample(now: float) -> Vector4:
	var age := now-start
	var phase := from_phase+cycles*clampf(age/duration,0.0,1.0)
	return Vector4(phase,weight(now),lerpf(from_run,run,smoothstep(0.0,3.0,age)),
		lerp_angle(from_angle,angle,smoothstep(0.0,TURN,age)))


func step(now: float, ticks: float, distance: float, running: bool, direction: Vector2i,
		visible_time := -1.0, light := false) -> void:
	# The arena resets its interpolation clock on every snapshot. Rebase both
	# feet on the last rendered pose, just as it does for the actor's position.
	var prev := sample(visible_time if visible_time>=0.0 else now)
	from_phase = fposmod(prev.x,1.0)
	from_weight = prev.y
	run = float(running)
	from_run = prev.z if prev.y>0.01 else run
	from_angle = prev.w
	angle = heading(direction)
	start = now
	duration = ticks
	cycles = distance/stride_length(run,light)


static func stride_length(sprint: float, light: bool) -> float:
	return lerpf(LIGHT_WALK,LIGHT_RUN,sprint) if light else lerpf(WALK_STRIDE,RUN_STRIDE,sprint)


# A foot stays in contact at constant world position during the support phase.
# The free foot swings past it, toes down during recovery, heel first at contact.
static func foot(phase: float, amount: float, sprint: float, light := false) -> Vector3:
	var t := fposmod(phase,1.0)
	var support := lerpf(WALK_SUPPORT,RUN_SUPPORT,sprint)
	var stride := stride_length(sprint,light)
	var swing := clampf((t-support)/(1.0-support),0.0,1.0)
	var forward := stride*(support*0.5-t)
	if swing>0.0:
		# Keep takeoff and contact velocity continuous without overextending the leg.
		var drift := (1.0-support)*swing*(1.0-swing)*pow(1.0-2.0*swing,5)
		forward = stride*(support*(smoothstep(0.0,1.0,swing)-0.5)-drift)
	var arc := sin(PI*swing)
	var lift := arc*arc*lerpf(9.0,21.0,sprint)*(1.0+0.35*cos(PI*swing))
	var roll := arc*(cos(PI*swing)*0.68+0.33)*lerpf(0.55,0.95,sprint)
	if light:
		# Land closer to the centre of mass and recover the heel behind it.
		# A constant bias during support preserves the planted foot's speed.
		forward -= lerpf(2.0,4.5,sprint)+sprint*arc*arc*4.5
		lift *= 0.88
		roll *= 0.88
	return Vector3(forward,lift,roll)*amount


# In the sagittal plane the knee is the forward intersection of two equal
# circles. Coordinates here are (forward, height above the ground).
static func knee(hip: Vector2, ankle: Vector2, segment := 39.0) -> Vector2:
	var d := ankle-hip
	var bend := sqrt(maxf(0.0,segment*segment-d.length_squared()*0.25))
	return (hip+ankle)*0.5 + Vector2(-d.y,d.x).normalized()*bend
