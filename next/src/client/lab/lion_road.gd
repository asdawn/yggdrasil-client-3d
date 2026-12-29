extends RefCounted
## Local design experiment. One advance = 50 ms. No network or persistent rewards.
const AIM := 40
const LOCK := 20
const DASH := 8
const FULL := 24
const MAX_BOSS := 240
const PLAYER_CROSS := 5

var hp := 3
var cart := 2
var bull := MAX_BOSS
var lane := 0
var target := 0
var gates := [true, false, true]
var phase := "aim"
var left := AIM
var charge := 0
var recovery := 0
var quick := false
var running := false
var shots := 0
var dodges := 0
var breaks := 0
var ticks := 0
var flash := 0
var shot_lane := 0
var shot_target := 0
var last_damage := 0
var note := "先站在木栅前引牛，红线锁定后再换道。"

func finished() -> bool:
	return hp <= 0 or bull <= 0

func step_lane(delta: int) -> void:
	if finished() or recovery > 0:
		return
	var dest := clampi(lane + delta, 0, 2)
	if dest == lane:
		return
	lane = dest
	if phase == "aim":
		target = lane
	if charge > 0:
		charge = 0
		note = "收弓让路 · 重新蓄力"

func fire() -> void:
	if finished() or charge == 0 or recovery > 0:
		return
	var full := charge >= FULL
	last_damage = (28 if quick else 38) if full else 4 + charge / 2
	if phase == "stun":
		last_damage *= 2
	shot_lane = lane
	shot_target = target
	flash = 5
	shots += 1
	bull = maxi(0, bull - last_damage)
	recovery = 3 if quick else 9
	note = ("破绽 ×2" if phase == "stun" else ("满弓" if full else "快射")) + "    −%d" % last_damage
	charge = 0

func advance(held: bool) -> void:
	if not running or finished():
		return
	ticks += 1
	recovery = maxi(0, recovery - 1)
	flash = maxi(0, flash - 1)
	if held and recovery == 0:
		charge = mini(FULL, charge + 1)
	elif not held:
		fire()
	if finished():
		return
	left -= 1
	match phase:
		"aim":
			target = lane
			if left == 0:
				phase = "lock"
				left = LOCK
				note = "锁定！离开红线，别把牛引向粮车。"
		"lock":
			if left == 0:
				phase = "dash"
				left = DASH
		"dash":
			if left == DASH - PLAYER_CROSS:
				if lane == target:
					hp -= 1
					charge = 0
					note = "被撞！下次在锁线后换道。"
				else:
					dodges += 1
				if finished():
					return
			if left == 0:
				if gates[target]:
					gates[target] = false
					breaks += 1
					note = "木栅破碎 · 牛角卡住，此刻伤害翻倍！"
					phase = "stun"
					left = 36
				else:
					if target == 1 and cart > 0:
						cart -= 1
						note = "粮车受损！把下一击引向两侧。"
					phase = "return"
					left = 14
		"stun", "return":
			if left == 0:
				phase = "aim"
				left = AIM
				target = lane
				note = "黄线追踪 · 站到想让牛撞的那一路。"
