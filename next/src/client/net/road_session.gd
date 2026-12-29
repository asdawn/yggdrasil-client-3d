extends RefCounted
## NextWire 2 optional private Lion Road. Never simulate on receipt.
const Bar = preload("res://ui/road_bar.gd")
const INPUT := 0x510b
const VIEW := 0x518a
const EXIT := 0x518b
const TECH_BIT := 1 << 23
var tech_enabled := false
const WELL_BIT := 1 << 19
const BIT := 1 << 17
var in_well := false
var route_layout := 0
var plates := 0
var elapsed := 0
var beyond_sluice := false
var room := 0
var closed := 0
var tick := 0
var seq := 0
var mask := 0
var keys := {}
var quiet := false

func clear() -> void:
	closed = maxi(closed,room)
	room = 0
	in_well = false
	route_layout = 0
	plates = 0
	elapsed = 0
	beyond_sluice = false
	tick = 0
	seq = 0
	mask = 0
	quiet = false
	keys.clear()

func send_intent(shell, bits: int, tech:=false) -> void:
	if room == 0 or quiet:
		return
	seq += 1
	var body: PackedByteArray = shell._u32(1,shell.live_scene)
	body.append_array(shell._u32(2,room))
	body.append_array(shell._u32(3,seq))
	body.append_array(shell._u32(4,tick))
	body.append_array(shell._u8(5,bits))
	if tech:
		body.append_array(shell._u8(6,1))
	shell._send(INPUT,body)
	if bits == 128:
		quiet = true

func key(shell, ev: InputEventKey) -> void:
	if ev.echo:
		return
	if ev.pressed and (ev.keycode == KEY_ESCAPE or (ev.keycode == KEY_ENTER and shell.road_view.state.Done)):
		send_intent(shell,128)
		return
	if ev.pressed and ev.keycode == KEY_F10:
		shell.map_view.sound.toggle()
		return
	if shell.road_view.state.Done or shell.road_view.state.get("Waiting",0)>0:
		return
	keys[ev.keycode] = ev.pressed
	var dx := int(keys.get(KEY_D,false) or keys.get(KEY_RIGHT,false)) - int(keys.get(KEY_A,false) or keys.get(KEY_LEFT,false))
	var dy := int(keys.get(KEY_S,false) or keys.get(KEY_DOWN,false)) - int(keys.get(KEY_W,false) or keys.get(KEY_UP,false))
	var next := (1 if dx>0 else (2 if dx<0 else 0)) | (4 if dy>0 else (8 if dy<0 else 0))
	if keys.get(KEY_SPACE,false):
		next |= 16
	if keys.get(KEY_E,false):
		next |= 32
	if tech_enabled and ev.keycode==KEY_F and ev.pressed and not (next & 32):
		send_intent(shell,next,true)
		return
	var press := ev.keycode == KEY_SHIFT and ev.pressed
	if next != mask or press:
		mask = next
		send_intent(shell,mask | (64 if press else 0))

func _row(fields: Dictionary, tag: int, size: int, text_slots: Array) -> PackedStringArray:
	var raw: PackedByteArray = fields.get(tag,PackedByteArray())
	var parts := raw.get_string_from_utf8().split(",")
	if parts.size() != size:
		return PackedStringArray()
	for i in size:
		if i not in text_slots and (not parts[i].is_valid_int() or int(parts[i]) < 0):
			return PackedStringArray()
	return parts

func _point(v: PackedStringArray, i: int) -> Dictionary:
	return {"X":int(v[i]),"Y":int(v[i+1])}

func apply_snapshot(shell, body: PackedByteArray) -> Dictionary:
	if shell.live_scene == 0 or shell._u32_of(body,1) != shell.live_scene:
		return {}
	var id: int = shell._u32_of(body,2)
	var now: int = shell._u32_of(body,3)
	if id <= closed or (room != 0 and room != id) or now <= tick:
		return {}
	var fields: Dictionary = shell._fields(body)
	var length := 0
	for tag in fields:
		length += 2 + fields[tag].size()
	if length != body.size():
		return {}
	var h := _row(fields,4,13,[0,5])
	if h.is_empty() or h[5] not in ["true","false"]:
		return {}
	var dungeon := fields.has(8)
	if room != 0 and in_well != dungeon:
		return {}
	var vault := {}
	if fields.has(16):
		if not dungeon or not shell.bell_enabled:
			return {}
		var route := _row(fields,16,3,[])
		if route.is_empty() or int(route[0]) not in [1,2] or int(route[1])>3 or int(route[2])>now:
			return {}
		vault = {"Layout":int(route[0]),"Plates":int(route[1]),"Elapsed":int(route[2])}
	if room!=0 and route_layout!=vault.get("Layout",0):
		return {}
	if not vault.is_empty() and (vault.Elapsed<elapsed or (vault.Plates&plates)!=plates):
		return {}
	var well := {}
	if dungeon:
		var w := _row(fields,8,3,[0,2])
		var phases := {"sluice":["bait","crush","stun"],"open":["weave","thread"],"drag":["drag","weave","thread"],"echo":["front","echo","stun"]}
		if not shell.well_enabled or w.is_empty() or not phases.has(w[0]) or h[0] not in phases[w[0]]:
			return {}
		if int(w[1])>2 or w[2] not in ["true","false"] or int(h[2])>360:
			return {}
		if (w[0]=="echo" and w[1]=="0") or (w[0]!="echo" and w[2]=="true"):
			return {}
		if w[0]=="sluice" and (beyond_sluice or vault.is_empty() or w[1]!="0" or int(h[2])>120):
			return {}
		if not vault.is_empty() and w[0]!="sluice" and (vault.Plates==0 or (beyond_sluice and vault.Plates!=plates)):
			return {}
		well = {"Stage":w[0],"Rescue":int(w[1]),"Open":w[2]=="true"}
	elif h[0] not in ["aim","lock","dash","return","stun"]:
		return {}
	var players := []
	var inserts := 0
	if fields.has(15)!=tech_enabled:
		return {}
	var chill := 0
	var techniques := PackedStringArray()
	if tech_enabled:
		var count := 1+int(fields.has(6))+int(fields.has(7))
		techniques = _row(fields,15,1+2*count,[])
		if techniques.is_empty() or int(techniques[0])>56:
			return {}
		chill = int(techniques[0])
	var seen := {}
	for tag in range(5,8):
		if not fields.has(tag):
			break
		var p := _row(fields,tag,17+int(dungeon),[3])
		if p.is_empty() or seen.has(p[0]) or int(p[0]) == 0:
			return {}
		var kit := int(p[1])
		if kit < 1 or kit > 6 or Bar.bind_kit(kit) != p[3] or int(p[2]) != [0,3,3,1,1,2,2][kit]:
			return {}
		seen[p[0]] = true
		var actor := {"ID":int(p[0]),"At":_point(p,6),"HP":int(p[8]),"Guard":int(p[9]),
			"Cooldown":int(p[10]),"Power":int(p[11]),"Charge":int(p[12]),"Recovery":int(p[13]),
			"Work":int(p[14]),"Shots":int(p[15]),"Dodges":int(p[16]),"Quick":kit==2,
			"Kit":{"ID":kit,"Job":int(p[2]),"Name":p[3],"GuardWindow":int(p[4]),"Cooldown":int(p[5])}}
		if dungeon:
			actor.Tether = int(p[17])
			if actor.Tether > 40:
				return {}
		if tech_enabled:
			actor.TechCD = int(techniques[1+2*(tag-5)])
			actor.Cover = int(techniques[2+2*(tag-5)])
			if actor.TechCD>120 or actor.Cover>12 or (actor.Cover>0 and actor.Kit.Job!=1):
				return {}
		if fields.has(tag+12):
			if not shell.bell_enabled or fields[tag+12].size()!=1:
				return {}
			var insert: int = fields[tag+12][0]
			if insert>15 or (insert&8 and insert&3!=3) or (insert&4 and insert&3==0):
				return {}
			actor.Insert = insert&3
			actor.Tempered = insert&4!=0
			actor.Ember = insert&8!=0
			inserts+=1
		if actor.ID == shell.live_cid:
			actor.Appearance = shell.live_job
			players.push_front(actor)
		else:
			for peer in shell.people_rows:
				if peer.cid==actor.ID:
					actor.Appearance = peer.job
					break
			players.append(actor)
	if players.is_empty() or players[0].ID != shell.live_cid:
		return {}
	var objects := []
	for tag in range(10,15):
		var o := _row(fields,tag,6,[1])
		if o.is_empty() or int(o[0]) != tag-9:
			return {}
		if dungeon:
			if well.Stage=="sluice":
				if o[1]!=["plate","plate","sluice","wall","wall"][tag-10]:
					return {}
			elif o[1] != ["seal","fire","fire","cocoon","wall"][tag-10] or (tag==10 and int(o[5])!=int(not well.Open)):
				return {}
		elif o[1] not in ["gate","wall","cart"]:
			return {}
		objects.append({"ID":int(o[0]),"Kind":o[1],"At":_point(o,2),"Radius":int(o[4]),"HP":int(o[5])})
	var events := []
	while fields.has(20+events.size()):
		var e := _row(fields,20+events.size(),3,[0])
		if e.is_empty():
			return {}
		events.append({"Kind":e[0],"ID":int(e[1]),"Value":int(e[2])})
	var waiting := 0
	var remaining := 0
	if fields.has(9):
		var w := _row(fields,9,2,[])
		if not shell.formation.enabled or w.is_empty() or not events.is_empty():
			return {}
		waiting = int(w[0])
		remaining = int(w[1])
		if waiting not in [2,3] or players.size()>=waiting or remaining+now!=400:
			return {}
	if inserts!=(players.size() if shell.bell_enabled else 0):
		return {}
	if fields.size() != 9+inserts+int(fields.has(16))+players.size()+events.size()+int(dungeon)+int(fields.has(9))+int(tech_enabled):
		return {}
	room = id
	in_well = dungeon
	route_layout = vault.get("Layout",0)
	elapsed = vault.get("Elapsed",0)
	plates = vault.get("Plates",0)
	beyond_sluice = dungeon and well.Stage!="sluice"
	tick = now
	return {"Vault":vault,"ChillUntil":now+chill,"Waiting":waiting,"Remaining":remaining,"Well":well,"Tick":now,"Phase":h[0],"Left":int(h[1]),"Bull":int(h[2]),"Cart":int(h[3]),
		"Breaks":int(h[4]),"Done":h[5]=="true","Origin":_point(h,6),"Beast":_point(h,8),
		"End":_point(h,10),"Target":int(h[12]),"Players":players,"Objects":objects,"Events":events}
