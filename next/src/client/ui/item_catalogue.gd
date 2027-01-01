extends RefCounted
## Offline portraits of models/items. Codes under 1000 are equipment families.
## Fixed cells keep the runtime independent of CSV ordering and the model library.
const SHEET := "art/ui/catalogue.png"
const CELL := 96
const COLS := 13
const KEYS := [
	1,2,3,4,5,6,11,12,13,14,15,16,21,
	22,23,31,32,33,34,35,41,42,43,44,45,51,
	52,53,54,55,61,62,63,64,65,76,77,78,1071001,
	1072001,1073022,1074040,1075135,1090001,1090002,1090003,
	2000003,2000005,2000006,2000007,2000008,2000009,
	2000010,2000011,2000012,2000013,2000014,2000021,2000022,2000023,
	2000041,2000042,2000043,2000050,2100001,
	2100002,2100003,2100011,2100012,2100013,2100021,
	2200012,2200013,2200014,2200022,2200023,2200024,2200032,
	2200033,2200034,2200042,2200043,2200044,2200052,2200053,2200054,
	2200062,2200063,2200064,2300001,2300002,
]
static var cells := _regions()

static func _regions() -> Dictionary:
	var result := {}
	for i in KEYS.size():
		result[KEYS[i]] = Rect2((i%COLS)*CELL,(i/COLS)*CELL,CELL,CELL)
	return result

static func key(tpl: int) -> int:
	if tpl>=1101001 and tpl<=1180200:
		var k:=tpl/1000-1101
		return int([41,41,31,51,31,51,51,31,31,51,31,31,31,41,31,31][k/5])+k%5
	if tpl>=1201001 and tpl<=1212200:
		return int([2,11,3,21,22,4,3,11,11,1,5,1][tpl/1000-1201])
	if tpl>1000000 and tpl<1079000 and not cells.has(tpl):
		var family := (tpl-1000000)/1000
		var level := tpl%1000
		if level<1 or level>200 or (family==65 and level!=140):
			return 0
		return family if cells.has(family) else 0
	return tpl if tpl>=1000000 and cells.has(tpl) else 0

# One palette for the inventory, shops, dropped mesh and the worn pieces.
static func dye(info:Dictionary) -> Color:
	if not info.has("tint"):
		return Color.WHITE
	var base:=Color((int(info.tint)<<8)|255)
	if info.get("outfit",0):
		var tier:=clampi(int(info.get("req_lv",1))/20,0,10)
		base=base.lightened(tier*.018)
	return base
