extends RefCounted
## Both the bag and the field use the same sprite and matching pickup sound.
const Mark = preload("res://ui/inscription.gd")
const Catalogue = preload("res://ui/item_catalogue.gd")
const Gems = preload("res://ui/gem_art.gd")
const Plates = preload("res://plates.gd")
const Art = preload("res://view/journey_art.gd")
const Grid = preload("res://view_math.gd")
const Comfort = preload("res://ui/comfort.gd")
enum {COIN, LIFE, MANA, BOOK, SWORD, BOW, STAFF, ARMOR, BOOT, RUNE, POUCH, RING}
const SOUNDS := ["pick_coin","pick_life","pick_mana","pick_book","pick_sword","pick_bow",
	"pick_staff","pick_armor","pick_boot","pick_rune","pick_pouch","pick_ring"]
const COLORS := [0xfca16b,0xf94e56,0x4bbaff,0xda82ff,0xffe6ab,0xffcd76,
	0x4cd9ff,0xffcb77,0xf9b56a,0x40ffde,0xffc789,0x77ff9f]
const REGIONS := [Rect2(9,10,348,336),Rect2(375,12,341,342),Rect2(732,2,342,356),Rect2(1090,14,348,343),
	Rect2(7,371,348,347),Rect2(371,362,344,357),Rect2(729,361,343,358),Rect2(1093,364,348,355),
	Rect2(10,726,342,347),Rect2(373,730,350,343),Rect2(731,726,343,350),Rect2(1091,736,348,342)]
const SPACING := Grid.K*0.5
const CELL := Vector2.ONE*42.0
const LAND_TICKS := 8.0
const CLAIM_TICKS := 6.0


static func kind(tpl: int, data: Dictionary) -> int:
	if tpl==2000051:
		return BOOK
	if tpl in [0,2000052]:
		return COIN
	if tpl in [2100001,2100002,2100003]:
		return LIFE
	if tpl in [2100011,2100012,2100013]:
		return MANA
	match int(data.get("kind",0)):
		1:
			match int(data.get("slot",0)):
				1:
					if tpl==1090001:
						return SWORD
					match int((tpl-1000000)/1000):
						2: return BOW
						3: return STAFF
						_: return SWORD
				7: return BOOT
				8,9,10: return RING
				_: return ARMOR
		3,4: return RUNE
		5: return BOOK
		7: return MANA
		_: return POUCH


# Cache one shared atlas region per family, independent of grade or stack.
static var portraits := {}

static func portrait(tpl: int) -> AtlasTexture:
	if tpl==2100030:
		if not portraits.has(tpl):
			portraits[tpl]=preload("res://ui/return_scroll.gd").parchment()
		return portraits[tpl]
	var key := Catalogue.key(tpl)
	if not key:
		return null
	if not portraits.has(key):
		var sheet := Plates.get_tex(Catalogue.SHEET)
		if not sheet:
			return null
		var art := AtlasTexture.new()
		art.atlas = sheet
		art.region = Catalogue.cells[key]
		art.filter_clip = true
		portraits[key] = art
	return portraits[key]


static func icon(c: CanvasItem, index: int, dest: Rect2, tint := Color.WHITE, tpl:=0) -> void:
	var image := portrait(tpl)
	if image:
		c.draw_texture_rect(image,dest,false,tint)
		return
	if tpl==2000051:
		var p := dest.position
		var u := dest.size.x/32.
		c.draw_rect(dest.grow(-3*u),Color("dba55a"))
		c.draw_rect(dest.grow(-5*u),Color("ffe2a2"))
		c.draw_dashed_line(p+Vector2(8,23)*u,p+Vector2(18,12)*u,Color("66411e"),1.6*u,3*u)
		for d in [-1,1]:
			c.draw_line(p+Vector2(17,11+4*d)*u,p+Vector2(25,11-4*d)*u,Color("b73520"),2.5*u,true)
		return
	if tpl==2000052:
		var r := dest.size.x*.41
		for i in 3:
			c.draw_circle(dest.get_center(),r*(1.-i*.17),[Color("8f4e14"),Color("fff28a"),Color("e7a622")][i],true,-1,true)
		c.draw_arc(dest.get_center(),r*.46,0,TAU,4,Color("fff3a9"),2,true)
		return
	if index==COIN:
		var coin := Plates.get_tex("art/icon/aqua.png")
		if coin:
			c.draw_texture_rect(coin,dest,false,tint)
			return
	if Gems.is_gem(tpl):
		c.draw_texture_rect(Gems.texture(tpl),dest,false,tint)
		return
	if Mark.Elven.extended(tpl):
		c.draw_texture_rect(Mark.Elven.texture(tpl),dest,false,tint)
		return
	if Mark.rune(tpl):
		var tex := Plates.get_tex("art/runes/r%d_%d.png"%[tpl-2000030,32 if dest.size.x<=36 else 64])
		if tex:
			c.draw_texture_rect(tex,dest,false,tint)
			return
	var sheet := Plates.get_tex("art/icon/treasures.png")
	if sheet:
		c.draw_texture_rect_region(sheet,dest,REGIONS[index],tint)


# Reserve half-cell slots in world coordinates. Server list reordering and
# removing a neighbouring item must not move a second item under the cursor.
static func arrange(rows: Dictionary) -> void:
	var taken := {}
	for row in rows.values():
		if row.has("slot"):
			taken[row.slot] = true
	for row in rows.values():
		if row.has("slot"):
			continue
		var home: Vector2i = row.at*2+Vector2i.ONE
		for offset in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN,
				Vector2i(1,1),Vector2i(-1,1),Vector2i(1,-1),Vector2i(-1,-1),Vector2i(2,0),Vector2i(-2,0),Vector2i(0,-2)]:
			var slot: Vector2i = home+offset
			if not taken.has(slot):
				row.slot = slot
				taken[slot] = true
				break


static func rect(row: Dictionary, camera: Vector2, now: float) -> Rect2:
	var pos := Grid.design_of(Vector2(row.slot)*0.5,camera)
	var t := clampf((now-row.born)/LAND_TICKS,0.0,1.0)
	if not Comfort.reduced and t<1.0:
		pos.y -= 17.0*sin(PI*t)
	return Rect2(pos-CELL*0.5,CELL)


static func ground(c: CanvasItem, row: Dictionary, box: Rect2, now: float, hover: bool) -> void:
	var index: int = row.icon
	var color := Color.hex((COLORS[index]<<8)|255)
	var center := box.get_center()
	var phase: float = now*0.22+row.slot.x*0.73
	var shimmer := 0.0 if Comfort.reduced else sin(phase)
	var radius := 27.0 if hover else 21.0
	Art.shadow(c,center+Vector2(0,16),59)
	Art.glow(c,center,radius*1.44,Color(color,0.78 if hover else 0.40+0.09*shimmer))
	if hover:
		c.draw_arc(center,23,0,TAU,32,Color(color,0.92),1.6,true)
	var width := 45.0 if hover else (40.0 if index in [SWORD,BOW,STAFF] else 36.0)
	var dst := Rect2(center-Vector2.ONE*width*0.5,Vector2.ONE*width)
	icon(c,index,Rect2(dst.position+Vector2(0,2),dst.size),Color(0.03,0.02,0.01,0.63),row.get("tpl",0))
	icon(c,index,dst,Color.WHITE,row.get("tpl",0))
	if row.get("grade",0)>0:
		Mark.frame(c,dst,Mark.grade(row),row.get("plus",0),now*.05)
	if not Comfort.reduced and shimmer>0.58:
		var p := center+Vector2(10,-12)
		var ray := (shimmer-0.58)*12.0
		for axis in [Vector2.RIGHT,Vector2.UP]:
			c.draw_line(p-ray*axis,p+ray*axis,Color("fff3c8"),1.5,true)


static func collect(c: CanvasItem, flight: Dictionary, camera: Vector2, t: float) -> void:
	var p := Grid.design_of(Vector2(flight.slot)*0.5,camera)
	var hand := Vector2(640+Grid.K*0.5,360-Grid.K*0.7)
	p = p.lerp(hand,smoothstep(0,1,t))-Vector2(0,36*sin(PI*t))
	var size := Vector2.ONE*36.0*(1.0-t*t)
	icon(c,flight.icon,Rect2(p-size*0.5,size),Color(Color.WHITE,1.0-t*t),flight.get("tpl",0))
