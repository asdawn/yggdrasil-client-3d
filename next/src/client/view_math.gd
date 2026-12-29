class_name NextView
extends RefCounted

## U01 §2。世界不乘界面倍率。k=32×(8/3)=256/3。

const K := 256.0 / 3.0


static func quant(g: float) -> int:
	return clampi(int(floor(4.0 * g + 0.5)), 0, 65535)


static func dequant(q: int) -> float:
	return float(q) / 4.0


static func world_px(g: Vector2) -> Vector2:
	return Vector2(32.0 * g.x, -32.0 * g.y)


static func design_of(g: Vector2, c: Vector2) -> Vector2:
	return Vector2(640.0 + K * (g.x - c.x), 360.0 - K * (g.y - c.y))


static func grid_of(d: Vector2, c: Vector2) -> Vector2:
	return Vector2(c.x + (d.x - 640.0) / K, c.y - (d.y - 360.0) / K)


static func client_of(d: Vector2, window: Vector2, origin := Vector2.ZERO) -> Vector2:
	var fit := _fit(window, origin)
	return fit[0] + fit[1] * d


static func design_from_client(r: Vector2, window: Vector2, origin := Vector2.ZERO) -> Vector2:
	var fit := _fit(window, origin)
	return (r - fit[0]) / fit[1]


static func on_canvas(r: Vector2, window: Vector2, origin := Vector2.ZERO) -> bool:
	var d := design_from_client(r, window, origin)
	return d.x >= 0.0 and d.x < 1280.0 and d.y >= 0.0 and d.y < 720.0


static func in_view(g: Vector2, c: Vector2) -> bool:
	var dx := g.x - c.x
	var dy := g.y - c.y
	return dx >= -7.5 and dx < 7.5 and dy > -4.21875 and dy <= 4.21875


static func _fit(window: Vector2, origin: Vector2) -> Array:
	var b := minf(window.x / 1280.0, window.y / 720.0)
	var o := origin + Vector2((window.x - 1280.0 * b) / 2.0, (window.y - 720.0 * b) / 2.0)
	return [o, b]
