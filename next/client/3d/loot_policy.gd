extends RefCounted
## Filter presentation only. Never mutate the authoritative ground snapshot.
const PATH := "user://pickup.cfg"
const LEVELS := [0,2,3,4,5]
const LABELS := ["全部装备","精制以上","魔法以上","稀有以上","卓越以上"]
const AUTO := ["关","仅 AQUA","AQUA 和药品","所有显示的掉落"]
var tier := 0
var automatic := 0
var attempted := {}
var waiting_for_room := {}
var fits_now := {}
var next_request := 0

func _init() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH)==OK:
		tier=clampi(int(cfg.get_value("loot","tier",0)),0,LEVELS.size()-1)
		automatic=clampi(int(cfg.get_value("loot","auto",0)),0,AUTO.size()-1)

func cycle(filter: bool) -> void:
	if filter:
		tier=(tier+1)%LEVELS.size()
	else:
		automatic=(automatic+1)%AUTO.size()
	reset_attempts()
	var cfg := ConfigFile.new()
	cfg.set_value("loot","tier",tier)
	cfg.set_value("loot","auto",automatic)
	if cfg.save(PATH)!=OK:
		push_warning("拾取设置仅在本次游戏生效")

func visible_rows(s) -> Dictionary:
	var rows: Dictionary=s.field_mouse.drops
	if tier==0:
		return rows
	var result := {}
	for id in rows:
		var drop: Dictionary=rows[id]
		if drop.coin or drop.get("plus",0)>0 or s.Satchel.template(drop.tpl).get("kind",0)!=1 or s.Satchel.Mark.grade(drop)>=LEVELS[tier]:
			result[id]=drop
	return result

func nearest(s,rows: Dictionary) -> int:
	var best := -1
	var dist := 3
	for id in rows:
		var drop: Dictionary=rows[id]
		if attempted.get(id,-1)==drop.rev and not fits_now.get(waiting_for_room.get(id),false):
			continue
		if not drop.coin and (automatic==1 or (automatic==2 and not s.Satchel.group(drop.tpl))):
			continue
		var d: int=s._cheb(drop.at,s.map_view.here)
		if d<dist or (d==dist and id<best):
			best=id
			dist=d
	return best

func reset_attempts() -> void:
	attempted.clear()
	waiting_for_room.clear()
	fits_now.clear()

func room_for(s,used: int,size: Vector2i) -> bool:
	if s.locker_total<48:
		return true
	if not s.sized_bag:
		return used<48
	var grid=s.bag_layout
	return grid!=null and grid.CAPACITY-grid.cells.size()>=size.x*size.y and grid.has_room(size)

# The first request is authoritative, including for stackable items. A failed
# pickup keeps its ground revision, so only rearm it when room actually opens.
func record_attempt(s,used: int,id: int,drop: Dictionary) -> void:
	attempted[id]=drop.rev
	waiting_for_room.erase(id)
	if drop.coin or s.locker_total<48 or (s.sized_bag and not s.bag_layout):
		return
	var size: Vector2i=s.Satchel.Grid.footprint(drop.tpl,s.Satchel.template(drop.tpl)) if s.sized_bag else Vector2i.ONE
	if not room_for(s,used,size):
		waiting_for_room[id]=size
		fits_now[size]=false

func inventory_changed(s,used: int) -> void:
	if waiting_for_room.is_empty() or s.collecting_people:
		return
	# Recheck once per shape. If one pickup consumes the last free slot,
	# the other drops stay blocked instead of all sending another request.
	fits_now.clear()
	for size in waiting_for_room.values():
		if not fits_now.has(size):
			fits_now[size]=room_for(s,used,size)

func tick(game,rows: Dictionary) -> void:
	var s=game.shell
	var now := Time.get_ticks_msec()
	if not automatic or now<next_request or s.collecting_people or s.hp<=0 or s.road.room or s.map_view.tower_floor or s.field_mouse.mode!="" or game.journey.pending>=0 or game.journey.modal() or game.view.wardrobe.panel.visible:
		return
	for id in attempted.keys():
		if not s.field_mouse.drops.has(id):
			attempted.erase(id)
			waiting_for_room.erase(id)
	if rows.is_empty():
		return
	var id := nearest(s,rows)
	if id<0:
		return
	# A delayed or rejected response must not flood the connection.
	next_request=now+360
	record_attempt(s,game.journey.supply[0],id,rows[id])
	s.field_mouse.request_pick(s,id)
