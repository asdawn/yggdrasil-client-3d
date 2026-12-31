class_name NextMapView
extends Control

## 格子来自公共地形副本。点地用相机反算落到格上。
## follow_server 为真时落点交给会话，这里只显示服务端给的格。

const Tactics = preload("res://view/field_tactics.gd")
const Fauna = preload("res://view/fauna.gd")
var open_delphi:=false
var beast_motion_until := -100.0
const ORDER := ["royalia", "grassland", "cave", "frostvalley", "elfwood", "tower", "sands", "wasteland","sylvan","greenmarch","arcana","shadowmoor"]
const SIZE := {
	"maze": Vector2i(64,48),
	"shadowmoor": Vector2i(192,128),
	"arcana": Vector2i(96,64),
	"greenmarch": Vector2i(192,128),
	"sylvan": Vector2i(96,64),
	"royalia": Vector2i(96, 64),
	"grassland": Vector2i(576, 128),
	"cave": Vector2i(576, 128),
	"frostvalley": Vector2i(576, 128),
	"elfwood": Vector2i(576, 128),
	"tower": Vector2i(96, 64),
	"sands": Vector2i(768, 128),
	"wasteland": Vector2i(960, 128),
}
const TITLE := {
	"maze": "迷宫",
	"shadowmoor": "暮影荒原",
	"arcana": "奥瑟兰",
	"greenmarch": "荆棘林地",
	"sylvan": "艾露森",
	"royalia": "迈锡尼",
	"grassland": "阿尔戈斯平原",
	"cave": "克诺索斯迷宫",
	"frostvalley": "帕尔纳索斯山",
	"elfwood": "阿卡狄亚森林",
	"tower": "德尔斐高塔",
	"sands": "亚特兰蒂斯",
	"wasteland": "塔尔塔罗斯",
}
const BIRTH := {
	"maze": Vector2i(6,6),
	"shadowmoor": Vector2i(8,32),
	"arcana": Vector2i(48,28),
	"greenmarch": Vector2i(8,32),
	"sylvan": Vector2i(48,28),
	"royalia": Vector2i(48, 28),
	"grassland": Vector2i(8, 32),
	"cave": Vector2i(8, 32),
	"frostvalley": Vector2i(8, 32),
	"elfwood": Vector2i(8, 32),
	"tower": Vector2i(8, 32),
	"sands": Vector2i(8, 32),
	"wasteland": Vector2i(8, 32),
}

const REACH := {"M": 1500, "W": 1500, "S": 1200, "R": 7000, "B": 7000}
const BRAIN := {
	"M": {"refresh": 240, "windup": 16, "gap": 42, "pct": 100, "speed": 2000, "sight": 6000, "leash": 12000, "reach": 1500},
	"W": {"refresh": 220, "windup": 14, "gap": 40, "pct": 85, "speed": 3000, "sight": 7000, "leash": 14000, "reach": 1500},
	"S": {"refresh": 260, "windup": 14, "gap": 36, "pct": 65, "speed": 2600, "sight": 5000, "leash": 12000, "reach": 1200},
	"R": {"refresh": 300, "windup": 24, "gap": 56, "pct": 95, "speed": 1800, "sight": 8000, "leash": 14000, "reach": 7000},
	"B": {"refresh": 360, "windup": 32, "gap": 100, "pct": 140, "speed": 2200, "sight": 8000, "leash": 16000, "reach": 7000},
}
const MOB_OFF := [Vector2i(0, 0), Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, 2), Vector2i(0, -2), Vector2i(-2, 2)]

const BellPage = preload("res://ui/bell_page.gd")
var field_mouse
var rescue
var bell := preload("res://ui/bell.gd").new()
var journal := preload("res://ui/expedition_journal.gd").new()
var chart := preload("res://ui/field_map.gd").new()
var guide := preload("res://ui/city_guide.gd").new()
var road_flags := 0
var map_key := "royalia"
const MAZE_START := Vector2i(6,6)
const MAZE_GOAL := Vector2i(58,42)
const LANDSCAPE := ["sands","greenmarch","tower","wasteland","cave","grassland","elfwood","shadowmoor","frostvalley","tower"]
var temple := false
var noa := 0
const HYDRA := Vector2i(50,34)
var maze_floor := 0
var maze_depth := 0
var maze_theme := 0
var maze_level := 0
var maze_state := 0
var maze_title := ""
var maze_mask := ""
var portals := {}

func read_maze(s,body: PackedByteArray) -> bool:
	var previous := maze_floor
	maze_floor = s._u8_of(body,34)
	maze_depth = s._u8_of(body,35)
	maze_theme = clampi(s._u8_of(body,36),0,9)
	maze_title = s._str_of(body,37)
	maze_mask = s._str_of(body,38)
	maze_state = s._u8_of(body,39)
	maze_level = s._u16_of(body,40)
	temple = maze_floor>0 and s._u8_of(body,41)==1
	noa = s._u8_of(body,42)
	portals.clear()
	if maze_floor:
		portals[MAZE_START] = "返回野外"
		if maze_state==1:
			portals[MAZE_GOAL] = "进入第 %d 层"%(maze_floor+1)
		elif maze_state==2:
			portals[MAZE_GOAL] = "挑战迷宫之主"
	else:
		for row in s._str_of(body,33).split(";",false):
			var values: PackedStringArray = row.split(",")
			if values.size()==3:
				var at := Vector2i(int(values[0]),int(values[1]))
				if not portals.has(at):
					portals[at] = "迷宫入口 · %s 层"%values[2]
	return previous!=maze_floor

func landscape() -> String:
	return LANDSCAPE[maze_theme] if maze_floor else map_key

func at_altar() -> bool:
	return temple and here.distance_squared_to(MAZE_GOAL)<=2

func use_portal(s) -> bool:
	for at: Vector2i in portals:
		if s._cheb(here,at)<=1:
			s.field_mouse.start(s,"portal",0,at)
			return true
	return false

var tower_floor := 0
var tower_checkpoint := 1
var tower_ready := false
var tower_seal := 0
var tower_foes := 0
var tower_deadline := 0
var encounters := {}

# Count down from a server snapshot. Never invent the next pulse or keep
# showing the previous one after a seal, floor change or return to camp.
func sync_tower_timer(ticks: int) -> void:
	tower_deadline = Time.get_ticks_msec()+ticks*50 if tower_floor and tower_ready and ticks>0 else 0

func tower_remaining() -> int:
	return maxi(0,tower_deadline-Time.get_ticks_msec()) if tower_deadline and tower_floor and tower_ready else 0

func tower_data() -> Dictionary:
	return encounters.floors[tower_floor-1] if tower_floor>0 else {}

func tower_goal() -> Vector2i:
	if not tower_floor:
		return Vector2i(48,32)
	var f := tower_data()
	var at: Array = f.ready if not tower_ready else (f.points[tower_seal] if tower_seal<f.points.size() else f.exit)
	return Vector2i(at[0],at[1])

func tower_label() -> String:
	if not tower_floor:
		return "德尔斐高塔 · 独行"
	if not tower_ready:
		return "开启战斗门"
	var f := tower_data()
	if tower_seal<f.points.size():
		return "%s  %d/%d"%[f.trigger,tower_seal+1,f.points.size()]
	if tower_foes:
		return "清除敌人 ×%d"%tower_foes
	return "领取图样并回营" if tower_floor==10 else "进入第 %d 层"%(tower_floor+1)
var here := Vector2i(20, 30)
var blocked := PackedByteArray()
var fixtures := []
var merchants: Array = []
var mobs: Array = []
var people: Array = []
var peer_motion := {}
var peers_moving_until := -1.0
var swing := ""
var tick_now := 0
var poke_at := -1
var poke_x := 0
var poke_y := 0
var follow_server := false
var mob_revision := -1
var mob_zone:=""
var respawns: Dictionary={}
var target_eid := 0
const Journey = preload("res://view/journey_art.gd")
const Plaza = preload("res://view/plaza.gd")
var glide := Vector2.ZERO
var step_offset := Vector2.ZERO
var promotion_tick := -100.0
var promoted_level := 0
const Promotion = preload("res://view/level_up.gd")
var strike_cell := Vector2i.ZERO
var swing_eid := 0
var strike_tick := -100
var strike_damage := 0
var fx := preload("res://view/combat_fx.gd").new()
const Art = preload("res://field_art.gd")
const Plates = preload("res://plates.gd")
const Soundscape = preload("res://soundscape.gd")
var sound: Soundscape
var identity := "warrior_m"
var facing := Vector2i(0, -1)
const Gait = preload("res://view/gait.gd")
var gait := Gait.new()
const PLAYER_HEIGHT := 1.72
# The server reports the last step's duration, including web slowdowns.
const STEP_TICKS := 5.0
var step_duration := STEP_TICKS
var sub_tick := 0.0
var walk_start := -100.0
var cast_start := -100
var hit_start := -100
var down := false
var w := 1
var h := 1


func _ready() -> void:
	Comfort.restore()
	sound = Soundscape.new()
	add_child(sound)
	sound.select(map_key)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(queue_redraw)
	_load_mobs()


func open_at(key: String, at: Vector2i) -> void:
	if not SIZE.has(key):
		return
	map_key = key
	if key!="tower":
		tower_floor = 0
		tower_deadline = 0
	peer_motion.clear()
	chart.opened = false
	chart.cached_zone = -1
	if is_node_ready():
		sound.select(key)
	reset_pose()
	var sz: Vector2i = SIZE[key]
	w = sz.x
	h = sz.y
	blocked = PackedByteArray()
	blocked.resize(w * h)
	var text := "" if key=="maze" else FileAccess.get_file_as_string("res://maps/%s.txt" % key)
	if key=="maze" and maze_mask.length()==192:
		for y in h:
			for x in w:
				blocked[y*w+x] = int(maze_mask[(y>>2)*16+(x>>2)]=="#")
	elif text == "":
		blocked.fill(1)
	else:
		_parse(text)
	if merchants.is_empty():
		_load_merchants()
	_load_fixtures()
	if tower_floor:
		fixtures.clear()
		blocked.fill(1)
		for run in tower_data().walk:
			for x in range(int(run[0]),int(run[0]+run[2])):
				blocked[int(run[1])*w+x] = 0
	chart.cached_zone = -1
	if walkable(at.x, at.y):
		here = at
	else:
		here = BIRTH[key]
	swing = ""
	if not follow_server and mobs.is_empty():
		_load_mobs()
	queue_redraw()


func title() -> String:
	if maze_floor:
		return maze_title if temple else "%s  %d/%d 层"%[maze_title,maze_floor,maze_depth]
	return str(tower_data().name) if tower_floor else str(TITLE.get(map_key, map_key))


func scene_plate() -> String:
	if map_key == "cave":
		return "art/scene/well.png"
	if map_key == "grassland":
		var slot := here.x / 192
		if slot == 1:
			return "art/scene/wolf_valley.png"
		if slot >= 2:
			return "art/scene/quarry.png"
		return "art/scene/farm.png"
	return "art/scene/lion_gate.png"


func walkable(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= w or y >= h:
		return false
	return blocked[y * w + x] == 0


func ground_at(x: int, y: int) -> bool:
	return x>=0 and y>=0 and x<w and y<h and blocked[y*w+x]!=1


# Prefer the open space in front of the contact, then either side or the back.
func approach(at: Vector2i) -> Vector2i:
	if walkable(at.x,at.y):
		return at
	for offset in [Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN]:
		var point: Vector2i = at+offset
		if walkable(point.x,point.y):
			return point
	return here


func cell_of(design: Vector2, cam: Vector2) -> Vector2i:
	var g: Vector2 = load("res://view_math.gd").grid_of(design, cam)
	var cell := Vector2i(int(floor(g.x)), int(floor(g.y)))
	if exit_road(cell.x,cell.y):
		if map_key in chart.CITIES:
			return chart.LION_EXIT
		cell.x = clampi(cell.x,3,w-4)
	return cell


# Show a continuation of the road across the boundary. Clicking it still
# requests the last real tile, never a destination on another map.
func exit_road(x: int, y: int) -> bool:
	if maze_floor:
		return false
	if map_key in chart.CITIES:
		return y>57 and absi(x-48)<=1
	if y<30 or y>34:
		return false
	return x<3 or (x>w-4 and map_key!="wasteland")


func try_step(dx: int, dy: int) -> bool:
	var nx := here.x + dx
	var ny := here.y + dy
	if not walkable(nx, ny) or (dx and dy and (not walkable(nx,here.y) or not walkable(here.x,ny))):
		return false
	move_to(Vector2i(nx, ny))
	queue_redraw()
	return true


func walk_to(x: int, y: int) -> bool:
	if not walkable(x, y):
		return false
	if not _reaches(here.x, here.y, x, y):
		return false
	move_to(Vector2i(x, y))
	queue_redraw()
	return true


const Comfort = preload("res://ui/comfort.gd")

func interpolate(fraction: float) -> void:
	sub_tick = clampf(fraction,0,1)
	if tick_now<=fx.until or tick_now-walk_start<=step_duration+Gait.REST or tick_now<=peers_moving_until or tick_now<=beast_motion_until or action()=="cast" or tick_now-promotion_tick<Promotion.DURATION or (field_mouse and tick_now<=field_mouse.animate_until):
		queue_redraw()

func camera() -> Vector2:
	var weight := clampf((tick_now+sub_tick-walk_start)/step_duration,0,1)
	return Vector2(here)+step_offset-glide*(1.0-weight)


# Optional signed 1/128-cell offsets. Unextended snapshots use cell centres.
static func unpack_offset(value: int) -> Vector2:
	return Vector2(((value+128)&255)-128,(((value>>8)+128)&255)-128)/128.0


func level_up(level: int) -> void:
	promoted_level = level
	promotion_tick = tick_now+sub_tick
	if sound:
		sound.cue("loot")
	queue_redraw()

func aim_at(eid: int, damage:=0, critical:=false) -> void:
	swing_eid = eid
	gait.alert(tick_now+sub_tick)
	for m in mobs:
		if int(m.get("eid",0))!=eid or not eid:
			continue
		var dest := Vector2i(m.x,m.y)
		facing = Journey.direction(Vector2(dest-here))
		if tick_now-walk_start>=step_duration:
			gait.snap(facing)
		if damage>0:
			strike_damage = damage
			fx.number(tick_now+sub_tick,dest,damage,critical)
			strike_cell = dest
			strike_tick = tick_now
			m.flash = tick_now
		return

func reset_pose() -> void:
	fx.reset()
	swing_eid = 0
	gait.stow()
	step_offset = Vector2.ZERO
	promotion_tick = -100.0
	glide = Vector2.ZERO
	strike_tick = -100
	facing = Vector2i(0, -1)
	gait.snap(facing)
	step_duration = STEP_TICKS
	walk_start = -100
	cast_start = -100
	hit_start = -100
	down = false


func move_to(cell: Vector2i, ticks := 5, offset := Vector2.ZERO) -> void:
	var d := cell - here
	var delta := Vector2(d)+offset-step_offset
	if delta.is_zero_approx():
		return
	var previous := camera()
	step_offset = offset
	here = cell
	if maxi(absi(d.x), absi(d.y)) > 1 or down:
		walk_start = -100
		glide = Vector2.ZERO
		gait.snap(facing)
		return
	# Rebase on the visible position when the next snapshot arrives early.
	glide = Vector2(cell)+offset-previous if follow_server else Vector2.ZERO
	if glide.length()>2.0:
		glide = delta
	facing = Journey.direction(delta)
	walk_start = tick_now+sub_tick
	var pace := float(ticks) if ticks in [5,8,10,16] else STEP_TICKS
	step_duration = maxf(1.0,pace*delta.length())
	var length := glide.length() if follow_server else delta.length()
	gait.step(walk_start,step_duration,length*Gait.HEIGHT/(PLAYER_HEIGHT*0.90),follow_server and pace==STEP_TICKS,
		Vector2i((delta*256.0).round()),-1.0,identity!="warrior_m")
	if sound:
		sound.cue("step")


func action() -> String:
	if down:
		return "down"
	if tick_now - hit_start < 5:
		return "hit"
	if tick_now - cast_start < 8:
		return "cast"
	if tick_now+sub_tick-walk_start < step_duration:
		return "run" if gait.run>0 else "walk"
	return "idle"


func basic_reach(job: int, dx: int, dy: int) -> bool:
	var reach := 1750
	if job == 3:
		reach = 6000
	elif job == 2 or job == 4 or job == 6:
		reach = 5000
	var a := dx * 1000
	var b := dy * 1000
	return a * a + b * b <= reach * reach


func _on_map(zone: String) -> bool:
	return zone.begins_with(map_key + ".")


func mob_at(x: int, y: int) -> Dictionary:
	for m in mobs:
		if _on_map(str(m["zone"])) and int(m["x"]) == x and int(m["y"]) == y:
			return m
	return {}


func visible_mob(cell: Vector2i) -> Dictionary:
	for m in mobs:
		if m.hp>0 and _on_map(m.zone) and m.has("track") and Vector2i(m.track.position(tick_now+sub_tick).round())==cell:
			return m
	return mob_at(cell.x,cell.y)


func _track_mob(m: Dictionary) -> void:
	if not m.has("track"):
		m.track = Fauna.new()
	var track: Fauna = m.track
	track.update(m,here,tick_now+sub_tick,BRAIN[m.kind].speed)
	beast_motion_until = maxf(beast_motion_until,maxf(track.start+track.duration,track.impact+6.0))


func set_online(active: bool) -> void:
	follow_server = active
	mobs.clear()
	mob_revision = -1
	mob_zone=""
	respawns.clear()
	target_eid = 0
	poke_at = -1
	swing = ""
	if not active:
		_load_mobs()
	queue_redraw()


func apply_mob_view(zone: String, revision: int, encoded: Array) -> bool:
	if not follow_server or revision <= mob_revision or not _on_map(zone):
		return false
	var incoming := []
	var seen := {}
	for row in encoded:
		var v := str(row).split(",")
		var tell := Tactics.decode(v)
		if tell.is_empty() or not BRAIN.has(v[7]) or v[9].is_empty():
			return false
		for i in 7:
			if not v[i].is_valid_int() or int(v[i]) < 0:
				return false
		var eid := int(v[0])
		if eid == 0 or seen.has(eid) or int(v[3]) <= 0 or int(v[3]) > int(v[4]):
			return false
		seen[eid] = true
		incoming.append({"eid":eid, "zone":zone, "name":v[9], "art":Art.enemy(v[9]),
			"x":int(v[1]), "y":int(v[2]), "hp":int(v[3]), "max":int(v[4]), "wind":int(v[5]),
			"level":int(v[6]), "kind":v[7], "elite":v[8]=="true", "slot":eid}.merged(tell))
	var previous := {}
	for old in mobs:
		previous[old.eid] = old
	for mob in incoming:
		var old: Dictionary = previous.get(mob.eid,{})
		if old.has("track") and old.zone==zone:
			mob.track = old.track
		mob.flash = tick_now if mob.hp<old.get("hp",mob.hp) else old.get("flash",-100)
		_track_mob(mob)
		if mob.wind>0 and not old.get("wind",0) and sound:
			var at: Vector2 = preload("res://view_math.gd").design_of(Vector2(mob.x+0.5,mob.y+0.5),camera())
			if Rect2(0,0,1280,720).has_point(at):
				sound.cue("silk",at.x)
	mobs = incoming
	if not seen.has(target_eid):
		target_eid = 0
	mob_revision = revision
	if mob_zone!=zone:
		mob_zone=zone
		respawns.clear()
	queue_redraw()
	return true


func advance(now: int) -> void:
	tick_now = now
	sub_tick = 0.0
	if map_key!="royalia":
		_check_threats()
	if follow_server:
		queue_redraw()
		return
	var safe := _player_safe()
	for m in mobs:
		if _on_map(str(m["zone"])):
			_tick_mob(m, now, safe)
			_track_mob(m)
	if poke_at >= 0 and now == poke_at + 4:
		_poke_land(now)
	queue_redraw()


func _check_threats() -> void:
	for m in mobs:
		if m.hp<=0 or not _on_map(m.zone):
			continue
		var at := Vector2(m.x,m.y)
		if Vector2(here).distance_squared_to(at)<=36.0:
			gait.alert(tick_now)
		for motion in peer_motion.values():
			if motion.target.distance_squared_to(at)<=36.0:
				motion.gait.alert(tick_now)
	if gait.weapon(tick_now)>0 and gait.weapon(tick_now)<1:
		beast_motion_until = maxf(beast_motion_until,tick_now+1.0)


func player_swing(now: int) -> bool:
	if follow_server:
		return false
	if poke_at >= 0 and now < poke_at + 20:
		return false
	for m in mobs:
		if not _on_map(str(m["zone"])) or int(m["hp"]) <= 0:
			continue
		if basic_reach(1, int(m["x"]) - here.x, int(m["y"]) - here.y):
			cast_start = now
			poke_at = now
			poke_x = int(m["x"])
			poke_y = int(m["y"])
			swing = str(m["name"])
			return true
	return false


func set_people(rows: Array) -> void:
	people = rows.duplicate()
	var updated := {}
	for person in rows:
		var key := peer_key(person)
		var target: Vector2 = Vector2(person.x,person.y)+person.get("step_offset",Vector2.ZERO)
		var old: Dictionary = peer_motion.get(key,{})
		if old.is_empty() or target.distance_to(old.target)>1.5:
			updated[key] = {"target":target,"origin":target,"start":-100.0,"dir":Vector2i.UP,
				"gait":Gait.new(),"duration":STEP_TICKS}
		elif old.target==target:
			updated[key] = old
		else:
			var start := tick_now+sub_tick
			var origin := peer_position(person)
			var delta: Vector2 = target-old.target
			var dir := Journey.direction(delta)
			var duration := float(person.get("step_ticks",0))
			if duration not in [5.0,8.0,10.0,16.0]:
				duration = STEP_TICKS
			var stride: Gait = old.gait
			var running := duration==STEP_TICKS
			duration = maxf(1.0,duration*delta.length())
			stride.step(start,duration,target.distance_to(origin)*Gait.HEIGHT/(PLAYER_HEIGHT*0.90),running,
				Vector2i((delta*256.0).round()),-1.0,Art.identity(person.get("job",1))!="warrior_m")
			updated[key] = {"target":target,"origin":origin,"start":start,
				"dir":dir,"gait":stride,"duration":duration}
			peers_moving_until = maxf(peers_moving_until,start+duration+Gait.REST)
	peer_motion = updated
	queue_redraw()


static func peer_key(person: Dictionary) -> int:
	return person.cid if person.get("cid",0) else -int(person.get("eid",0))


func peer_position(person: Dictionary) -> Vector2:
	var motion: Dictionary = peer_motion.get(peer_key(person),{})
	if motion.is_empty():
		return Vector2(person.x,person.y)
	var t := clampf((tick_now+sub_tick-motion.start)/motion.duration,0,1)
	return motion.origin.lerp(motion.target,t)


func nearby() -> String:
	for m in merchants:
		if str(m["map"]) != map_key or (follow_server and bell.ready and map_key=="royalia" and m.name in ["迈锡尼药商","迈锡尼铁匠"]):
			continue
		if absi(int(m["x"]) - here.x) <= 1 and absi(int(m["y"]) - here.y) <= 1:
			return str(m["name"])
	return ""


func _player_safe() -> bool:
	return safe_at(here)


func safe_at(at: Vector2i) -> bool:
	if maze_floor:
		return _cheb(at.x,at.y,6,6)<=2
	if tower_floor:
		return not tower_ready
	if map_key=="tower" and open_delphi:
		return _cheb(at.x,at.y,8,32)<=5 or _cheb(at.x,at.y,87,32)<=5 or _cheb(at.x,at.y,48,32)<=3
	if map_key in chart.CITIES or map_key=="tower":
		return walkable(at.x, at.y)
	var ox := int(at.x / 192) * 192
	return _cheb(at.x, at.y, ox + 8, 32) <= 5 or _cheb(at.x, at.y, ox + 183, 32) <= 5


func _brain(kind: String) -> Dictionary:
	return BRAIN.get(kind, BRAIN["M"])


func _milli(dx: int, dy: int, reach: int) -> bool:
	var a := dx * 1000
	var b := dy * 1000
	return a * a + b * b <= reach * reach


func _tick_mob(m: Dictionary, now: int, safe: bool) -> void:
	var b: Dictionary = _brain(str(m["kind"]))
	var sight := int(b["sight"])
	var leash := int(b["leash"])
	var refresh := int(b["refresh"])
	if bool(m["elite"]):
		sight += 2000
		leash += 2000
		refresh = 900
	if int(m["hp"]) <= 0:
		if now < int(m["dead"]) + refresh or _milli(here.x - int(m["bx"]), here.y - int(m["by"]), 3000):
			return
		m["hp"] = m["max"]
		m["x"] = m["bx"]
		m["y"] = m["by"]
		m["chasing"] = false
		m["wind"] = 0
		m["drop"] = ""
		return
	if safe:
		m["chasing"] = false
		m["wind"] = 0
		return
	if _milli(here.x - int(m["x"]), here.y - int(m["y"]), sight):
		m["chasing"] = true
	if bool(m["chasing"]) and not _milli(int(m["x"]) - int(m["hx"]), int(m["y"]) - int(m["hy"]), leash):
		m["chasing"] = false
	if int(m["wind"]) > 0:
		m["wind"] = int(m["wind"]) - 1
		if int(m["wind"]) == 0:
			m["next"] = now + int(b["gap"])
		return
	if bool(m["chasing"]) and now >= int(m["next"]) and _milli(here.x - int(m["x"]), here.y - int(m["y"]), int(b["reach"])):
		m["wind"] = int(b["windup"])
		return
	_step_mob(m, b, leash)


func _poke_land(now: int) -> void:
	for m in mobs:
		if int(m["x"]) != poke_x or int(m["y"]) != poke_y or int(m["hp"]) <= 0:
			continue
		if not basic_reach(1, poke_x - here.x, poke_y - here.y):
			return
		if sound:
			sound.cue("hit")
		m["flash"] = now
		var dmg := int(m["atk"])
		m["hp"] = int(m["hp"]) - dmg
		if int(m["hp"]) <= 0:
			m["hp"] = 0
			m["dead"] = now
			m["chasing"] = false
			m["wind"] = 0
			m["drop"] = ("elite." if bool(m["elite"]) else "hunt.") + str(m["zone"])
		return


func _step_mob(m: Dictionary, b: Dictionary, leash: int) -> void:
	if int(m["pause"]) > 0:
		m["pause"] = int(m["pause"]) - 1
		return
	var gx := int(m["hx"])
	var gy := int(m["hy"])
	if bool(m["chasing"]):
		gx = here.x
		gy = here.y
	else:
		var pts := [Vector2i(-2, 0), Vector2i(0, 2), Vector2i(2, 0), Vector2i(0, -2)]
		var p: Vector2i = pts[(int(m["slot"]) + int(m["route"])) % 4]
		gx = int(m["hx"]) + p.x
		gy = int(m["hy"]) + p.y
		if int(m["x"]) == gx and int(m["y"]) == gy:
			m["pause"] = 20
			m["route"] = int(m["route"]) + 1
			return
	m["acc"] = int(m["acc"]) + int(b["speed"]) / 20
	if int(m["acc"]) < 1000:
		return
	m["acc"] = int(m["acc"]) - 1000
	var dx := gx - int(m["x"])
	var dy := gy - int(m["y"])
	var sx := 0
	var sy := 0
	if absi(dx) >= absi(dy):
		sx = _sgn(dx)
	else:
		sy = _sgn(dy)
	var nx := int(m["x"]) + sx
	var ny := int(m["y"]) + sy
	var ox := int(m["hx"]) - int(int(m["hx"]) % 192)
	if _cheb(nx, ny, ox + 8, 32) <= 5 or _cheb(nx, ny, ox + 183, 32) <= 5:
		return
	if _on_map(str(m["zone"])) and not walkable(nx, ny):
		return
	if bool(m["chasing"]) and not _milli(nx - int(m["hx"]), ny - int(m["hy"]), leash):
		m["chasing"] = false
		return
	m["x"] = nx
	m["y"] = ny


func _cheb(ax: int, ay: int, bx: int, by: int) -> int:
	return maxi(absi(ax - bx), absi(ay - by))


func _sgn(v: int) -> int:
	if v > 0:
		return 1
	if v < 0:
		return -1
	return 0


func _parse(text: String) -> void:
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var hand := line.find("!! hand")
		if hand >= 0:
			line = line.substr(0, hand).strip_edges()
		var parts := line.split(" ", false)
		if parts.size() < 2:
			continue
		var y := int(parts[0])
		if y < 0 or y >= h:
			continue
		var x := 0
		for i in range(1, parts.size()):
			var nv := parts[i].split(":")
			if nv.size() != 2:
				continue
			var n := int(nv[0])
			var wall := int(nv[1]) == 1
			for _k in n:
				if x < w:
					blocked[y * w + x] = 1 if wall else 0
				x += 1


func _load_fixtures() -> void:
	fixtures.clear()
	var path := "res://maps/fixtures.txt"
	for raw in FileAccess.get_file_as_string(path).split("\n"):
		var parts := raw.strip_edges().split(" ",false)
		if parts.size()!=7 or parts[0]!=map_key:
			continue
		var at := Vector2i(int(parts[2]),int(parts[3]))
		var radius := int(parts[4])
		for y in range(at.y,at.y+int(parts[5])):
			for x in range(at.x-radius,at.x+radius+1):
				if parts[1]=="gate" and x==at.x:
					continue
				if ground_at(x,y):
					blocked[y*w+x] = 2
		fixtures.append({"at":at,"kind":parts[1],"extent":float(parts[6])})
	for m in merchants:
		if m.map==map_key and ground_at(m.x,m.y):
			blocked[m.y*w+m.x] = 2


func _load_merchants() -> void:
	merchants.clear()
	var text := FileAccess.get_file_as_string("res://maps/sites.txt")
	var map_name := ""
	var title_name := ""
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("[["):
			map_name = ""
			title_name = ""
			continue
		if line.begins_with("map = "):
			map_name = _quoted(line)
		elif line.begins_with("name = "):
			title_name = _quoted(line)
		elif line.begins_with("path = [") and title_name != "":
			var body := line.trim_prefix("path = [").trim_suffix("]")
			var nums := body.split(",")
			if nums.size() >= 2:
				var at := Vector2i(int(nums[0]),int(nums[1]))
				if title_name=="迈锡尼铁匠":
					at = bell.at(5)
				elif title_name=="迈锡尼药商":
					at = bell.at(4)
				merchants.append({"map":map_name,"name":title_name,"x":at.x,"y":at.y})


func _load_mobs() -> void:
	mobs.clear()
	var text := FileAccess.get_file_as_string("res://maps/mobs.txt")
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var p := line.split(" ")
		if p.size() < 8:
			continue
		var slot := int(p[7])
		var x := int(p[5])
		var y := int(p[6])
		var off: Vector2i = MOB_OFF[slot]
		var lv := int(p[3])
		var a0 := 30 + 10 * lv
		mobs.append({
			"zone": p[0], "name": p[1], "art": Art.enemy(p[1]), "kind": p[2],
			"level": lv, "elite": int(p[4]) == 1,
			"x": x, "y": y, "slot": slot,
			"hx": x - off.x, "hy": y - off.y, "bx": x, "by": y,
			"hp": 2 * a0, "max": 2 * a0, "atk": 20 + 4 * lv,
			"acc": 0, "pause": 0, "route": 0, "wind": 0, "next": 0, "dead": -1,
			"chasing": false, "drop": "",
		})


func _quoted(line: String) -> String:
	var a := line.find("\"")
	var b := line.rfind("\"")
	if a < 0 or b <= a:
		return ""
	return line.substr(a + 1, b - a - 1)


func _reaches(x0: int, y0: int, x1: int, y1: int) -> bool:
	if x0 == x1 and y0 == y1:
		return true
	var seen := {Vector2i(x0, y0): true}
	var q: Array[Vector2i] = [Vector2i(x0, y0)]
	var cursor := 0
	while cursor<q.size():
		var p := q[cursor]
		cursor += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = p + d
			if seen.has(n) or not walkable(n.x, n.y):
				continue
			if n.x == x1 and n.y == y1:
				return true
			seen[n] = true
			q.append(n)
	return false


func _draw() -> void:
	var view: Object = load("res://view_math.gd")
	var k: float = view.K
	var cam := camera()
	var x0 := here.x - 9
	var x1 := here.x + 9
	var y0 := here.y - 6
	var y1 := here.y + 6
	draw_rect(Rect2(Vector2.ZERO, size), Color8(18, 16, 14), true)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var p: Vector2 = view.design_of(Vector2(x, y + 1), cam)
			var rect := Rect2(p.round(), (p + Vector2(k, k)).round() - p.round())
			var road := exit_road(x,y)
			var terrain := "grassland" if road and map_key in chart.CITIES else landscape()
			Art.ground(self,terrain,Vector2i(x,y),rect,road or ground_at(x,y))
	if map_key in chart.CITIES:
		Plaza.city(self,cam)
	else:
		Plaza.landscape(self,cam)
	chart.thresholds(self,cam)
	if temple:
		var anchor: Vector2 = view.design_of(Vector2(MAZE_GOAL)+Vector2(.5,.5),cam)
		draw_arc(anchor,33,0,TAU,40,Color("ffcc83"),3)
		draw_string(ThemeDB.fallback_font,anchor-Vector2(114,54),"Noa Titan · E 交谈",HORIZONTAL_ALIGNMENT_CENTER,228,19,Color("ffdc9a"))
	if map_key=="grassland":
		for item in fixtures:
			if item.kind in ["pit","sign"]:
				var base: Vector2 = view.design_of(Vector2(item.at)+Vector2(0.5,0),cam)
				if Rect2(-90,0,1650,850).has_point(base):
					preload("res://ui/road_result.gd").draw_camp(self,item.kind,base,road_flags,tick_now)
	if follow_server and map_key!="royalia":
		Tactics.draw(self)
	var actors := []
	var foot := Vector2(640+k*0.5,360)
	var target := Vector2.ZERO
	BellPage.scenery(self,cam,actors)
	if follow_server and rescue and rescue.is_here(self):
		rescue.patient(cam,actors)
	for m in merchants:
		if str(m["map"]) != map_key or (map_key=="royalia" and m.name in ["迈锡尼药商","迈锡尼铁匠"]):
			continue
		var mx := int(m["x"])
		var my := int(m["y"])
		if mx < x0 or mx > x1 or my < y0 or my > y1:
			continue
		var mp: Vector2 = view.design_of(Vector2(mx, my + 1), cam)
		var texture := Plates.get_tex("art/actor/%s.png" % Art.merchant(m["name"]))
		actors.append([texture, mp + Vector2(k * 0.5, k), k * 1.58, 10+mx%7])
	for person in people:
		var px := int(person["x"])
		var py := int(person["y"])
		if px < x0 or px > x1 or py < y0 or py > y1:
			continue
		var pp: Vector2 = view.design_of(peer_position(person)+Vector2(0.5,0),cam)
		var other := Art.identity(int(person.get("job", 1)))
		var motion: Dictionary = peer_motion.get(peer_key(person),{})
		var dir: Vector2i = motion.get("dir",Vector2i.UP)
		actors.append([other,pp,k*PLAYER_HEIGHT,motion.gait,dir,"idle"])
	for m in mobs:
		if not _on_map(str(m["zone"])) or int(m["hp"]) <= 0:
			continue
		var mob_x := int(m["x"])
		var mob_y := int(m["y"])
		if mob_x < x0 or mob_x > x1 or mob_y < y0 or mob_y > y1:
			continue
		if not m.has("track"):
			_track_mob(m)
		var animated: Vector2 = m.track.position(tick_now+sub_tick)
		var mob_p: Vector2 = view.design_of(animated+Vector2.DOWN,cam)
		var extent := k * (1.32 if bool(m["elite"]) else 1.04)
		if str(m["name"]) in ["乳狼", "幼蛛", "田鼠"]:
			extent *= 0.76
		if swing_eid and m.get("eid",0)==swing_eid:
			var center := 0.65 if m.art in ["spirit","bat"] else 0.43
			target = mob_p+Vector2(k*0.5,k-extent*center)-foot
		var reach := int(REACH.get(str(m["kind"]), 1500))
		var adx := here.x - mob_x
		var ady := here.y - mob_y
		if follow_server:
			if target_eid == m.eid:
				draw_arc(mob_p + Vector2(k * 0.5, k * 0.7), k * 0.65, 0, TAU, 28, Color("ffd661"), 2)
			if int(m.wind) > 0 and not Tactics.slam(m):
				_stamp("art/mark/telegraph.png", view.design_of(Vector2(mob_x,mob_y+1),cam), k)
		elif adx * 1000 * adx * 1000 + ady * 1000 * ady * 1000 <= reach * reach:
			_stamp("art/mark/telegraph.png", mob_p, k)
		actors.append([m,mob_p+Vector2(k*0.5,k),extent])
	draw_set_transform(foot, 0, Vector2(1, 0.34))
	draw_arc(Vector2.ZERO, k * 0.43, 0, TAU, 48, Color("ffda80"), 4.0, true)
	draw_set_transform(Vector2.ZERO)
	var promotion_age := (tick_now+sub_tick-promotion_tick)/Promotion.DURATION
	if promotion_age>=0 and promotion_age<1 and not Comfort.reduced:
		Promotion.aura(self,foot,k,promotion_age)
	var state := action()
	actors.append([identity,foot,k*PLAYER_HEIGHT,gait,facing,state,true])
	actors.sort_custom(func(a, b): return a[1].y < b[1].y)
	for entry in actors:
		if entry.size()==3:
			entry[0].track.paint(self,entry[0],entry[1],entry[2],tick_now+sub_tick)
		elif entry.size()==4:
			Journey.resident(self,entry[0],entry[1],entry[2],entry[3])
		elif entry.size()>=6:
			var now := tick_now+sub_tick
			var attack := clampf((now-cast_start)/8.0,0,1)
			Journey.adventurer(self,entry[0],entry[1],entry[2],entry[3],now,entry[5],entry[4],attack,target if entry.size()==7 else Vector2.ZERO)
			if entry.size()==7 and not down:
				Journey.gear(self,foot,entry[2],journal.relic,tick_now)
		else:
			Art.actor(self, entry[0], entry[1], entry[2], entry[3], entry[4])
	if follow_server and rescue and rescue.is_here(self):
		rescue.sign(self,cam)
	fx.draw(self,foot,cam)
	if promotion_age>=0 and promotion_age<1:
		Promotion.banner(self,foot,k,promoted_level,promotion_age,Comfort.reduced)
	if tick_now-strike_tick<11:
		var dest: Vector2 = view.design_of(Vector2(strike_cell)+Vector2(0.5,0.5),cam)
		var job := Art.HD.find(identity)+1
		if job>1:
			Journey.trail(self,job,foot-Vector2(0,85),dest,tick_now-strike_tick)

	elif state=="cast":
		Journey.glow(self,foot-Vector2(0,85),72,Color("ffe1af7a"))
	if follow_server:
		draw_rect(Rect2(0,0,1280,49),Color("0e1a25f2"))
		draw_line(Vector2(0,48),Vector2(1280,48),Color("a6814d"),1)
	if follow_server and map_key=="royalia" and guide.enabled:
		guide.draw(self)
	if follow_server and not journal.opened:
		journal.draw(self)
		if bell.ready and not chart.opened:
			BellPage.prompt(self)
	if follow_server:
		if field_mouse:
			field_mouse.draw(self)
		Comfort.toast(self,ThemeDB.fallback_font)


func _stamp(rel: String, at: Vector2, k: float) -> void:
	var tex: Texture2D = Plates.get_tex(rel)
	if tex == null:
		return
	draw_texture_rect(tex, Rect2(at, Vector2(k, k)), false)


func _gui_input(event: InputEvent) -> void:
	if field_mouse and follow_server and event is InputEventMouseMotion and not mobs.is_empty():
		queue_redraw()
	if field_mouse and follow_server and event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		if event.button_index == MOUSE_BUTTON_LEFT and rescue and rescue.is_here(self) and rescue.pick_flat(get_parent().get_parent(),event.position):
			accept_event()
			return
		field_mouse.click(get_parent().get_parent(),event)
		accept_event()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if follow_server and journal.opened:
			accept_event()
			return
		if follow_server and chart.opened:
			chart.opened = false
			accept_event()
			return
		var cell := cell_of(event.position, camera())
		if follow_server:
			var shell := get_parent().get_parent()
			if bell.ready:
				for i in bell.choices(self):
					if i!=10 and (cell==bell.at(i) or (i==9 and cell==bell.at(i)+Vector2i.LEFT)):
						bell.select(self,i)
						accept_event()
						return
			# Hit-test the rendered cell before the logical destination.
			var enemy := visible_mob(cell)
			if not enemy.is_empty() and shell.has_method("_server_attack"):
				target_eid = int(enemy.eid)
				shell._server_attack(target_eid)
			elif shell != null and shell.has_method("_server_move"):
				target_eid = 0
				var walk: bool = event.ctrl_pressed or (not event.shift_pressed and _cheb(here.x,here.y,cell.x,cell.y)<=2)
				shell._server_move(cell,walk)
			accept_event()
			return
		var mob := mob_at(cell.x, cell.y)
		if not mob.is_empty() and basic_reach(1, cell.x - here.x, cell.y - here.y):
			player_swing(tick_now)
			queue_redraw()
			var shell := get_parent().get_parent()
			if shell != null and shell.has_method("_sync_map"):
				shell._sync_map()
			accept_event()
			return
		if walk_to(cell.x, cell.y):
			var shell := get_parent().get_parent()
			if shell != null and shell.has_method("_sync_map"):
				shell._sync_map()
		accept_event()
