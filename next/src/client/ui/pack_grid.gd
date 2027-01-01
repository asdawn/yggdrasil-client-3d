extends RefCounted
## Keep the server's physical slot as the key. A covered cell is never a new item.
const COLS:=10
var columns:=COLS
const ROWS:=8
var rows_count:=ROWS
const CAPACITY:=COLS*ROWS
const PITCH:=33
const ORIGIN:=Vector2(17,61)
var boxes: Dictionary={}
var cells: Dictionary={}
var identity: Dictionary={}
var revision:=0

static func footprint(tpl: int,info: Dictionary) -> Vector2i:
	if tpl>=2100131 and tpl<=2100136:
		return Vector2i(1,3)
	if info.get("kind",0)==5:
		return Vector2i(1,2)
	if info.get("kind",0)!=1:
		return Vector2i.ONE
	var family:=int(info.get("family",tpl/1000))
	match int(info.get("slot",0)):
		1:
			match family:
				1021,1023,1074: return Vector2i(2,4)
				1002,1022: return Vector2i(2,3)
				1003,1005: return Vector2i(1,2)
				1001,1004,1006,1090: return Vector2i(1,3)
		2:
			match family:
				1011: return Vector2i(2,3)
				1012: return Vector2i(1,3)
				1013,1014: return Vector2i(2,2)
				1015: return Vector2i(1,2)
				1016: return Vector2i.ONE
		3,5,7: return Vector2i(2,2)
		4,6: return Vector2i(2,3)
		8,9,10: return Vector2i.ONE
		11: return Vector2i(3,2) if family==1065 else Vector2i(2,3)
	return Vector2i.ZERO

static func index(point: Vector2,height:=ROWS,width:=COLS) -> int:
	var pitch:=42 if width==8 else PITCH
	var p:=Vector2i(((point-ORIGIN)/pitch).floor())
	return p.x+p.y*width if p.x>=0 and p.x<width and p.y>=0 and p.y<height else -1

static func pixels(box: Rect2i,vault:=false) -> Rect2:
	var pitch:=42 if vault else PITCH
	return Rect2(ORIGIN+Vector2(box.position)*pitch,Vector2(box.size)*pitch-Vector2(3,3))

func cell_box(i:int,dims:=Vector2i.ONE) -> Rect2i:
	return Rect2i(Vector2i(i%columns,i/columns),dims)

static func area(at: int,dims: Vector2i) -> Rect2i:
	return Rect2i(Vector2i(at%COLS,at/COLS),dims)

func fits(slot: int,box: Rect2i) -> bool:
	if not box.has_area() or not Rect2i(0,0,columns,rows_count).encloses(box):
		return false
	for other in boxes:
		if other!=slot and box.intersects(boxes[other]):
			return false
	return true

# The preview's top-left cell must be the other item's real anchor.
# Check both final rectangles before offering a two-item exchange.
func swap_slot(slot: int,target: Rect2i) -> int:
	var bounds:=Rect2i(0,0,COLS,ROWS)
	if not boxes.has(slot) or boxes[slot].size!=target.size or not bounds.encloses(target):
		return -1
	var other:=target.position.x+target.position.y*COLS
	if slot==other or not boxes.has(other) or boxes[other].position!=target.position:
		return -1
	var back:=Rect2i(boxes[slot].position,boxes[other].size)
	if not bounds.encloses(back) or target.intersects(back):
		return -1
	for key in boxes:
		if key!=slot and key!=other and (target.intersects(boxes[key]) or back.intersects(boxes[key])):
			return -1
	return other

func place(slot: int,box: Rect2i) -> void:
	if boxes.has(slot):
		for i in cells.keys():
			if cells[i]==slot:
				cells.erase(i)
	boxes[slot]=box
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			cells[x+y*columns]=slot

# Decode before indexing by slot so duplicate anchors cannot silently replace an item.
func read_anchors(rows: Array,lookup: Callable,bag_rev: int) -> bool:
	if bag_rev<=0:
		return false
	var seen:={}
	for row in rows:
		if row.box!=1:
			continue
		var slot: int=row.slot
		if slot<0 or slot>=CAPACITY or boxes.has(slot) or row.iid<=0 or seen.has(row.iid):
			return false
		var info: Dictionary=lookup.call(row.tpl)
		var box:=area(slot,footprint(row.tpl,info))
		if info.is_empty() or not fits(slot,box):
			return false
		place(slot,box)
		seen[row.iid]=true
		identity[slot]=[row.iid,row.tpl]
	revision=bag_rev
	return true

# Construct a candidate separately. Failure must not hide or truncate a legacy bag.
func pack(items: Dictionary,lookup: Callable) -> bool:
	var dims:={}
	var total:=0
	for slot in items:
		var row: Dictionary=items[slot]
		var info: Dictionary=lookup.call(row.tpl)
		var size:=footprint(row.tpl,info)
		total+=size.x*size.y
		if info.is_empty() or size==Vector2i.ZERO or total>CAPACITY:
			return false
		dims[slot]=size
		identity[slot]=[row.iid,row.tpl]
	var order:=items.keys()
	order.sort_custom(func(a,b):
		var u: Vector2i=dims[a]
		var v: Vector2i=dims[b]
		if u.x*u.y!=v.x*v.y:
			return u.x*u.y>v.x*v.y
		return u.y>v.y if u.y!=v.y else a<b)
	if fill(order,dims):
		return true
	# Two 2×2 pieces can block the last tall strip even in a perfect 80-cell fit.
	order.sort_custom(func(a,b):
		var u: Vector2i=dims[a]
		var v: Vector2i=dims[b]
		if u.y!=v.y:
			return u.y>v.y
		return u.x>v.x if u.x!=v.x else a<b)
	return fill(order,dims)

func has_room(dims: Vector2i) -> bool:
	for start in CAPACITY:
		if fits(-1,area(start,dims)):
			return true
	return false

func fill(order: Array,dims: Dictionary) -> bool:
	boxes.clear()
	cells.clear()
	for slot in order:
		for start in CAPACITY:
			var box:=area(start,dims[slot])
			if fits(slot,box):
				place(slot,box)
				break
		if not boxes.has(slot):
			return false
	return true

func matches(items: Dictionary) -> bool:
	if items.size()!=identity.size():
		return false
	for slot in items:
		if identity.get(slot,[])!=[items[slot].iid,items[slot].tpl]:
			return false
	return true

# The server uses the same slot order and first-fit scan. Expand the
# withdrawal view for an overfull legacy page without enabling deposits.
func vault_layout(items:Dictionary,lookup:Callable) -> void:
	columns=8
	rows_count=6
	var keys:=items.keys()
	keys.sort()
	for slot in keys:
		var dims:=footprint(items[slot].tpl,lookup.call(items[slot].tpl))
		if dims.x<1 or dims.x>columns or dims.y<1:
			dims=Vector2i.ONE
		while not boxes.has(slot):
			for i in rows_count*columns:
				var box:=cell_box(i,dims)
				if fits(slot,box):
					place(slot,box)
					break
			if not boxes.has(slot):
				rows_count+=1
