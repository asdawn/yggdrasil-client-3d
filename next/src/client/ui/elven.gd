extends RefCounted
## Template and recipe lookup shared by the smith, bag and engraving panel.
const ROWS = preload("res://ui/elven_table.gd").ROWS
const Plates = preload("res://plates.gd")
static var images := {}

# Mirror the server's visible plain-stack checks. Only it sees expiry.
static func usable(row: Dictionary) -> bool:
	if row.get("box")!=1 or row.get("slot",-1) not in range(48) or row.get("bound",0) not in [0,1]:
		return false
	if row.get("qty",0)<1 or row.qty>999 or row.get("iid",0)<=0 or row.get("rev",0)<=0:
		return false
	return not (row.get("grade",0) or row.get("plus",0) or row.get("dur",0) or row.get("max_dur",0) or row.get("r1",0) or row.get("r2",0))

static func before(row: Dictionary,other: Dictionary) -> bool:
	if other.is_empty():
		return true
	if row.get("bound",0)!=other.get("bound",0):
		return row.get("bound",0)==1
	return row.qty<other.qty or (row.qty==other.qty and row.slot<other.slot)

static func pick(rows: Array,tpl: int) -> Dictionary:
	var choice := {}
	for row in rows:
		if row.tpl==tpl and usable(row) and before(row,choice):
			choice=row
	return choice

static func identity(row: Dictionary) -> Array:
	return [] if row.is_empty() else [row.iid,row.rev,row.slot,row.qty,row.get("bound",0)]

# After a unit is consumed, the preferred stack is still the smallest
# of its binding class. Drain it before moving to the next one.
static func plan(rows: Array,order: Array) -> Array:
	var bins := {}
	for letter in order:
		bins[letter]=[]
	for row in rows:
		var letter:=index(row.tpl)
		if letter in bins and usable(row):
			bins[letter].append(row)
	var parts: Array=[]
	for letter in bins:
		var need:=order.count(letter)
		bins[letter].sort_custom(before)
		for row in bins[letter]:
			var take:=mini(need,row.qty)
			parts.append({"source":identity(row),"take":take,"bound":row.get("bound",0)})
			need-=take
			if need==0:
				break
		if need>0:
			return []
	return parts

static func extended(tpl: int) -> bool:
	return tpl>=2100101 and tpl<=2100136

static func charm(tpl: int) -> bool:
	return tpl>=2100131 and tpl<=2100136

static func index(tpl: int) -> int:
	if tpl>=2000031 and tpl<=2000036:
		return tpl-2000031
	return tpl-2100101+6 if extended(tpl) else -1

static func row(tpl: int) -> Dictionary:
	var i := index(tpl)
	return ROWS[i] if i>=0 else {}

static func texture(tpl: int) -> Texture2D:
	if not extended(tpl):
		return Plates.get_tex("art/runes/r%d_64.png"%(tpl-2000030))
	if not images.has(tpl):
		var image := Image.new()
		if image.load_svg_from_string(row(tpl).svg)!=OK:
			return null
		images[tpl] = ImageTexture.create_from_image(image)
	return images[tpl]

static func pattern(order: Array) -> int:
	var code := 0
	for i in order:
		code = (code<<6)|(i+1)
	return code

static func active(rows: Array) -> int:
	var slot := 48
	for item in rows:
		if item.box==1 and item.slot<slot and charm(item.tpl):
			slot = item.slot
	return slot
