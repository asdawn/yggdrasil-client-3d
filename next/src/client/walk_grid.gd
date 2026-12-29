class_name NextWalk
extends RefCounted

## 和 night.Step 同一张农田墙：(3,1) 不能进入。服务端不收这条移动。


static func step(zone: String, x: int, y: int, dx: int, dy: int) -> Vector2i:
	if zone != "grassland.farm" and zone != "grassland.ravine" and zone != "grassland.quarry" and zone != "cave.well" and zone != "royalia.center":
		return Vector2i(x, y)
	var nx := x + dx
	var ny := y + dy
	if zone == "grassland.farm" and nx == 3 and ny == 1:
		return Vector2i(x, y)
	return Vector2i(nx, ny)
