# world/map_view.gd — 程序化地表（M1）+ P5 世界层（建筑外观 + 逐格可走性位图）。
#
# 与服务端 terrain.go 严格同源：
#   - 坐标：tile 连续系，y 北正；screen = (x*TILE, -y*TILE)；
#   - 覆盖：矩形 [x,x+w)×[y,y+h)（左下闭、右上开）；
#   - 可走性权威 = map_cells 逐格阻挡 run（map_info.n_cell 声明条数）；
#     map_struct 仅外观（贴图键/遮挡高度/雷达描边），老服务端 n_cell=0 时才回退按 flags bit0 栅格化。
class_name MapView
extends Node2D

const TILE := 32.0
var map_size := Vector2(256, 256)
var cam_tile := Vector2(128, 128) # 相机中心（tile 坐标，y 北正）
var biome := "grassland"

# P6 C1-6：地表按 biome 分套。之前只有"草地/森林"两副色板，霜鸣谷是"绿草地+冰墙"、
# 洞窟是"绿草地+石笋"——biome 早就下发了，地表却没听它的。每套三阶色（哈希挑色用）
# 加 _draw 里各自的点缀规则；键名与 dataspec/maps.toml 的 biome 列同名，
# 闸门 server/internal/world/c16_biome_test.go 逐键对账（加图不加地表就红）。
var _pal := {
	"town": [Color8(96, 88, 78), Color8(104, 96, 85), Color8(112, 103, 91)],       # 石板广场
	"grassland": [Color8(46, 82, 44), Color8(52, 92, 50), Color8(58, 99, 55)],     # 草原
	"cave": [Color8(52, 46, 44), Color8(60, 53, 50), Color8(68, 60, 56)],          # 洞窟岩地
	"snow": [Color8(206, 215, 226), Color8(218, 226, 236), Color8(229, 236, 244)], # 雪原
	"forest": [Color8(28, 54, 30), Color8(34, 64, 34), Color8(40, 72, 38)],        # 林下腐叶
	"tower": [Color8(74, 70, 84), Color8(82, 78, 92), Color8(90, 86, 100)],        # 塔内石砖
	"sunken_ruins": [Color8(36, 72, 82), Color8(42, 80, 90), Color8(48, 88, 98)],  # 水没遗迹
	"desert": [Color8(196, 168, 116), Color8(206, 178, 124), Color8(214, 187, 132)], # 沙海
	"trial": [Color8(86, 116, 64), Color8(94, 124, 70), Color8(102, 132, 76)],        # 教学嫩草地
	"event": [Color8(122, 84, 72), Color8(130, 92, 78), Color8(138, 100, 84)],        # 活动场夯土
	"sand_island": [Color8(222, 204, 150), Color8(230, 212, 158), Color8(236, 220, 166)], # 隐藏沙洲
}

# ---------- P5 世界层状态 ----------
var structs: Array = [] # [{id,kind,key,x,y,w,h,height,flags}]（下发序 = 表内序）
var cell_runs: Array = [] # [{y,x,run,kind}]（阻挡 run，对账/调试）
var struct_count := 0
var cell_count := 0
var cells_authoritative := false # true = 位图来自 map_cells（逐格权威）
var _bits := PackedByteArray()
var _want_struct := 0
var _want_cell := 0
var _got_struct := 0
var _got_cell := 0
var _bnode_root: Node2D
var _bnodes: Array = []
var host_root: Node2D # 建筑节点挂载点（= entities_root，与 EntityView 同父才能按 z 交错遮挡）


func _ready() -> void:
	pass


func _process(_dt: float) -> void:
	queue_redraw()


# 建筑挂载点：优先 host_root（main.gd 传 entities_root），否则退回自身子节点
func _broot() -> Node2D:
	if host_root != null and is_instance_valid(host_root):
		return host_root
	if _bnode_root == null or not is_instance_valid(_bnode_root):
		_bnode_root = Node2D.new()
		add_child(_bnode_root)
	return _bnode_root


# ---------- P5 进场世界层（map_info 哨兵 → map_struct×n → map_cells×m） ----------

func begin_struct_layer(n_struct: int, n_cell: int) -> void:
	structs.clear()
	cell_runs.clear()
	struct_count = 0
	cell_count = 0
	cells_authoritative = false
	_want_struct = n_struct
	_want_cell = n_cell
	_got_struct = 0
	_got_cell = 0
	var ncell := int(map_size.x) * int(map_size.y)
	_bits = PackedByteArray()
	_bits.resize((ncell + 7) >> 3)
	_bits.fill(0)
	_ensure_bnodes_cleared()
	_maybe_finish() # 双哨兵皆 0（空图全可走）也要收尾


func _ensure_bnodes_cleared() -> void:
	for b in _bnodes:
		if is_instance_valid(b):
			b.queue_free()
	_bnodes.clear()


func add_struct(d: Dictionary) -> void:
	structs.append(d)
	struct_count += 1
	_got_struct += 1
	var b := Building.new()
	_broot().add_child(b)
	b.setup(d, TILE)
	_bnodes.append(b)
	_maybe_finish()


func add_cell(d: Dictionary) -> void:
	cell_runs.append(d)
	cell_count += 1
	_got_cell += 1
	var iy := int(d["y"])
	var run := int(d["run"])
	var x0 := int(d["x"])
	var blocked := int(d["kind"]) == 1
	if iy < 0 or iy >= int(map_size.y) or run <= 0:
		return
	for k in range(run):
		set_blocked(x0 + k, iy, blocked)
	_maybe_finish()


# 逐格位图写位（越界忽略；kind≠1 视作放行，预留水/单向格扩展）
func set_blocked(ix: int, iy: int, v: bool) -> void:
	var mw := int(map_size.x)
	var mh := int(map_size.y)
	if ix < 0 or iy < 0 or ix >= mw or iy >= mh:
		return
	var b := iy * mw + ix
	var byte := b >> 3
	var mask := 1 << (b & 7)
	if v:
		_bits[byte] = _bits[byte] | mask
	else:
		_bits[byte] = _bits[byte] & ~mask


func is_blocked(ix: int, iy: int) -> bool:
	var mw := int(map_size.x)
	var mh := int(map_size.y)
	if ix < 0 or iy < 0 or ix >= mw or iy >= mh:
		return true # 越界=阻挡（服务端同规则，图内边界另有 clamp）
	if _bits.is_empty():
		return false
	var b := iy * mw + ix
	return ((_bits[b >> 3] >> (b & 7)) & 1) != 0


# 连续 tile 坐标是否可走（本地预测位移用，语义 = 服务端 Map.walkable）
func walkable(x: float, y: float) -> bool:
	return not is_blocked(int(floor(x)), int(floor(y)))


# 哨兵到齐后收尾：老服务端（n_cell=0）按矩形 flags 回退栅格化
func _maybe_finish() -> void:
	if _got_struct < _want_struct or _got_cell < _want_cell:
		return
	if _want_cell == 0:
		for s in structs:
			if int(s["flags"]) & 1 == 0:
				continue
			for ix in range(int(s["x"]), int(s["x"]) + int(s["w"])):
				for iy in range(int(s["y"]), int(s["y"]) + int(s["h"])):
					set_blocked(ix, iy, true)
	else:
		cells_authoritative = true


# ---------- 地表绘制 ----------

func _draw() -> void:
	var pal: Array = _pal.get(biome, _pal["grassland"])
	var g0: Color = pal[0]
	var g1: Color = pal[1]
	var g2: Color = pal[2]
	# 可见范围（含边距），坐标翻转：screen_y = -world_y
	var half := Vector2(20.0, 14.0)
	var x0 := int(cam_tile.x - half.x)
	var x1 := int(cam_tile.x + half.x) + 1
	var y0 := int(cam_tile.y - half.y)
	var y1 := int(cam_tile.y + half.y) + 1
	for ix in range(x0, x1):
		for iy in range(y0, y1):
			if ix < 0 or iy < 0 or ix >= int(map_size.x) or iy >= int(map_size.y):
				draw_rect(Rect2(ix * TILE, -iy * TILE - TILE, TILE, TILE), Color8(16, 20, 16))
				continue
			var h := (ix * 73856093) ^ (iy * 19349663)
			h = abs(h & 0x7FFFFFFF)
			if is_blocked(ix, iy):
				# 逐格阻挡的地面证词：压暗 + 斜纹（缺贴图也看得出走不过去）
				draw_rect(Rect2(ix * TILE, -iy * TILE - TILE, TILE, TILE), g0.darkened(0.55))
				draw_line(Vector2(ix * TILE, -iy * TILE), Vector2(ix * TILE + TILE, -iy * TILE - TILE),
					Color(0, 0, 0, 0.16), 1.0)
				continue
			var c := g0
			match h % 3:
				1: c = g1
				2: c = g2
			if h % 41 == 0:
				c = c.darkened(0.25) # 踩痕/草斑
			draw_rect(Rect2(ix * TILE, -iy * TILE - TILE, TILE, TILE), c)
			_deco(biome, h, ix, iy)
	# 1 格细网格（弱）
	var line := Color(0, 0, 0, 0.08)
	for ix in range(x0, x1 + 1):
		draw_line(Vector2(ix * TILE, -y0 * TILE), Vector2(ix * TILE, -y1 * TILE), line)
	for iy in range(y0, y1 + 1):
		draw_line(Vector2(x0 * TILE, -iy * TILE), Vector2(x1 * TILE, -iy * TILE), line)


# C1-6 地表点缀：同一套哈希在每副色板上撒各自的东西，让 biome 一眼可辨。
# 全部是"每 N 格一个"的稀疏规则，不增加每格开销。
func _deco(b: String, h: int, ix: int, iy: int) -> void:
	var cx := ix * TILE + TILE * 0.5
	var cy := -iy * TILE - TILE * 0.5
	match b:
		"forest":
			if h % 7 == 3:
				var trunk := Color8(70, 50, 34)
				var canopy := Color8(30, 74, 36) if h % 3 == 0 else Color8(38, 88, 42)
				draw_rect(Rect2(cx - 3, cy - 6, 6, 14), trunk)
				draw_circle(Vector2(cx, cy - 14), 11.0 + float(h % 5), canopy)
				draw_circle(Vector2(cx, cy - 14), 11.0 + float(h % 5), canopy.darkened(0.3), false, 1.0)
			elif h % 23 == 5:
				draw_circle(Vector2(cx, cy), 3.0, Color8(190, 80, 90)) # 毒菇点缀
				draw_circle(Vector2(cx, cy), 3.0, Color8(120, 50, 60), false, 1.0)
		"snow":
			if h % 9 == 2: # 雪堆：亮弧 + 底影
				draw_circle(Vector2(cx, cy + 4), 7.0 + float(h % 4), Color8(240, 245, 251))
				draw_circle(Vector2(cx, cy + 4), 7.0 + float(h % 4), Color8(150, 165, 185), false, 1.0)
			elif h % 31 == 7:
				draw_rect(Rect2(cx - 1, cy - 1, 2, 2), Color8(255, 255, 255)) # 雪面反光
		"cave":
			if h % 11 == 4: # 石笋
				var p := PackedVector2Array([Vector2(cx - 5, cy + 8), Vector2(cx + 5, cy + 8), Vector2(cx, cy - 8)])
				draw_colored_polygon(p, Color8(84, 76, 72))
				draw_polyline(PackedVector2Array([p[0], p[2], p[1], p[0]]), Color8(40, 36, 34), 1.0)
			elif h % 37 == 9:
				draw_rect(Rect2(cx - 2, cy - 2, 4, 4), Color8(96, 190, 200)) # 矿脉微光
		"desert":
			if h % 13 == 5: # 沙纹
				draw_arc(Vector2(cx, cy + 6), 9.0, 3.4, 6.0, 8, Color8(168, 140, 92), 1.0)
			elif h % 43 == 9:
				draw_rect(Rect2(cx - 2, cy - 8, 4, 14), Color8(74, 116, 66)) # 枯仙人掌
				draw_rect(Rect2(cx - 6, cy - 4, 4, 3), Color8(74, 116, 66))
		"sunken_ruins":
			if h % 8 == 3: # 水面波光
				draw_line(Vector2(cx - 9, cy), Vector2(cx + 9, cy), Color8(120, 200, 210, 0.55), 1.0)
			elif h % 29 == 6:
				draw_rect(Rect2(cx - 3, cy - 9, 6, 12), Color8(120, 118, 108)) # 断柱
				draw_rect(Rect2(cx - 4, cy - 11, 8, 3), Color8(136, 134, 122))
		"town":
			if h % 6 == 0: # 石板缝
				draw_line(Vector2(ix * TILE + 4, cy), Vector2(ix * TILE + TILE - 4, cy), Color(0, 0, 0, 0.14), 1.0)
			elif h % 53 == 11:
				draw_circle(Vector2(cx, cy), 3.0, Color8(168, 74, 74)) # 花箱
		"tower":
			if h % 17 == 8: # 地砖符文
				draw_circle(Vector2(cx, cy), 8.0, Color8(150, 120, 200, 0.5), false, 1.0)
				draw_circle(Vector2(cx, cy), 2.0, Color8(180, 150, 230, 0.7))
		"grassland":
			if h % 23 == 5:
				draw_rect(Rect2(cx - 1, cy - 3, 2, 5), Color8(96, 140, 78)) # 草簇
			elif h % 61 == 17:
				draw_circle(Vector2(cx, cy), 2.0, Color8(214, 190, 96)) # 野花
		"trial":
			if h % 12 == 4: # 教学场的指路木牌
				draw_rect(Rect2(cx - 1, cy - 6, 2, 10), Color8(96, 72, 48))
				draw_rect(Rect2(cx - 5, cy - 10, 10, 5), Color8(150, 116, 74))
			elif h % 29 == 9:
				draw_circle(Vector2(cx, cy), 2.0, Color8(230, 150, 170)) # 花圃
		"event":
			if h % 10 == 3: # 场地白线
				draw_line(Vector2(ix * TILE + 3, cy), Vector2(ix * TILE + TILE - 3, cy), Color8(232, 224, 210, 0.5), 1.0)
			elif h % 37 == 5:
				draw_rect(Rect2(cx - 1, cy - 9, 2, 12), Color8(88, 66, 50)) # 角旗杆
				draw_colored_polygon(PackedVector2Array([Vector2(cx + 1, cy - 9), Vector2(cx + 9, cy - 6), Vector2(cx + 1, cy - 3)]), Color8(196, 70, 60))
		"sand_island":
			if h % 11 == 6: # 贝壳
				draw_circle(Vector2(cx, cy), 2.5, Color8(240, 226, 200))
				draw_circle(Vector2(cx, cy), 2.5, Color8(190, 168, 140), false, 1.0)
			elif h % 19 == 2:
				draw_rect(Rect2(cx - 2, cy - 4, 4, 6), Color8(110, 148, 88)) # 滨草


# ---------- 建筑占位绘制（外观层；正式素材 = assets/buildings/<key>.png，缺图按 kind 占位） ----------
class Building:
	extends Node2D
	var d: Dictionary = {}
	var tile := 32.0
	var tex: Texture2D = null

	const PAL := {
		1: Color8(150, 122, 88), # house
		2: Color8(126, 128, 134), # wall
		3: Color8(142, 140, 150), # tower
		4: Color8(46, 96, 48), # tree
		5: Color8(104, 100, 96), # rock
		6: Color8(128, 116, 96), # well
		7: Color8(178, 170, 152), # statue
		8: Color8(166, 96, 78), # altar
		9: Color8(140, 132, 120), # arch
		10: Color8(172, 138, 92), # tent
		11: Color8(120, 176, 208), # crystal
		12: Color8(104, 148, 168), # fountain
		13: Color8(122, 92, 58), # fence
	}

	func setup(p: Dictionary, t: float) -> void:
		d = p
		tile = t
		var k := String(d.get("key", ""))
		if k != "":
			var path := "res://assets/buildings/%s.png" % k
			if ResourceLoader.exists(path):
				tex = load(path)
				if tex != null:
					texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR # C10：建筑体块高清贴图线性采样（贴图无可写 filter，口径在 CanvasItem 上）
		# 锚点＝占地南缘（靠近镜头的一侧），体块向上挤出。
		# 遮挡排序交给 entities_root 的 y_sort（Godot 按子节点原点 y 排序）：
		# 建筑原点取南缘 → 站在南侧（屏幕更低）的实体后画=在前，走进占地北侧则被体块盖住。
		position = Vector2(int(d["x"]) * tile, -int(d["y"]) * tile)
		queue_redraw()

	func _pal() -> Color:
		return PAL.get(int(d.get("kind", 1)), Color8(140, 132, 118))

	func _process(_dt: float) -> void:
		queue_redraw()


	# 占位风格：俯视占地（footprint）＋南缘墙带。不用"整块挤出"是因为大方地
	# （如 8×8 祭坛、2×64 城墙）会被画成遮天高墙；俯视铺地＋边缘厚度更贴近 0.97k 的观感。
	func _draw() -> void:
		var bw := float(int(d["w"]) * tile)
		var bh := float(int(d["h"]) * tile) # 占地竖向跨度：南缘 y=0 → 北缘 y=-bh
		var c := _pal()
		var kk := int(d.get("kind", 1))
		var hv := float(maxi(int(d.get("height", 0)), 0)) # 遮挡高度（顶饰/厚度参考）
		var foot := Rect2(0, -bh, bw, bh)
		# 圆形占地的（树/岩/井/水晶/喷泉）用椭圆接地影＋免描边，避免大方地上出现黑盒子
		var roundy := kk == 4 or kk == 5 or kk == 6 or kk == 11 or kk == 12
		if roundy:
			draw_set_transform(Vector2(bw * 0.5, -bh * 0.5), 0.0, Vector2(bw * 0.5 + 3.0, bh * 0.5 + 3.0))
			draw_circle(Vector2.ZERO, 1.0, Color(0, 0, 0, 0.26))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_rect(foot.grow(2.0), Color(0, 0, 0, 0.28))
		if tex != null:
			var th := float(tex.get_height())
			draw_texture_rect(tex, Rect2(0, -maxf(th, bh), float(tex.get_width()), th), false)
			return
		match kk:
			1:
				_draw_house(foot, bw, bh, c, false)
			3:
				_draw_house(foot, bw, bh, c, true)
			2:
				_draw_wallband(bw, bh, c)
			4:
				_draw_tree(bw, bh, c, hv)
			5:
				_draw_rock(bw, bh, c)
			6:
				_draw_well(bw, bh, c)
			7:
				_draw_statue(bw, bh, c, hv)
			8:
				_draw_altar(bw, bh, c)
			9:
				_draw_arch(bw, bh, c)
			10:
				_draw_tent(bw, bh, c)
			11:
				_draw_crystal(bw, bh, c, hv)
			12:
				_draw_fountain(bw, bh, c)
			13:
				_draw_fence(bw, bh, c)
			_:
				draw_rect(foot, c)
		if not roundy:
			draw_rect(foot, c.darkened(0.55), false, 1.0)

	# 房屋/塔：南墙（带门窗）＋坡屋顶（椽线）；塔加圆形顶台
	func _draw_house(foot: Rect2, bw: float, bh: float, c: Color, tower: bool) -> void:
		var wall := minf(bh * 0.55, 16.0)
		var roof := Rect2(0, -bh, bw, bh - wall)
		draw_rect(roof, c.lightened(0.10))
		draw_rect(Rect2(0, -wall, bw, wall), c.darkened(0.20))
		var ridge := bh - wall - maxf((bh - wall) * 0.5, 3.0)
		draw_line(Vector2(0, -ridge), Vector2(bw, -ridge), c.darkened(0.34), 1.5)
		var ribs := maxi(1, int(bw / 26.0))
		for ri in ribs + 1:
			var rx := float(ri) * bw / float(ribs)
			draw_line(Vector2(rx, -bh), Vector2(rx, -wall), c.darkened(0.10), 1.0)
		var dw := minf(14.0, bw * 0.24)
		draw_rect(Rect2(bw * 0.5 - dw * 0.5, -wall, dw, wall), Color8(48, 34, 24))
		var cols := maxi(1, int(bw / 44.0))
		for ci in cols:
			var wx := bw * (float(ci) + 0.5) / float(cols) - 3.0
			if absf(wx + 3.0 - bw * 0.5) < dw * 0.9:
				continue # 门位留空
			draw_rect(Rect2(wx, -wall + 3.0, 6.0, 7.0), Color8(236, 198, 110, 225))
			draw_rect(Rect2(wx, -wall + 3.0, 6.0, 7.0), Color(0, 0, 0, 0.4), false, 1.0)
		if tower:
			var tr := minf(bw * 0.34, 14.0)
			draw_circle(Vector2(bw * 0.5, -bh - tr * 0.4), tr, c.darkened(0.24))
			draw_circle(Vector2(bw * 0.5, -bh - tr * 0.4), tr, c.darkened(0.5), false, 1.0)
			draw_line(Vector2(bw * 0.5, -bh - tr * 1.5), Vector2(bw * 0.5, -bh - tr * 0.4),
				c.darkened(0.5), 1.5)

	# 城墙：砖带＋垛口（南北向长墙与东西向长墙同一段代码，按占地自适应）
	func _draw_wallband(bw: float, bh: float, c: Color) -> void:
		draw_rect(Rect2(0, -bh, bw, bh), c)
		draw_rect(Rect2(0, -bh, bw, minf(bh, 5.0)), c.lightened(0.14))
		var rows := maxi(1, int(bh / 13.0))
		for r in rows:
			var ry := -bh + float(r + 1) * (bh / float(rows))
			draw_line(Vector2(0, ry), Vector2(bw, ry), c.darkened(0.24), 1.0)
		var cols2 := maxi(1, int(bw / 13.0))
		for cc in cols2:
			var cx2 := float(cc) * (bw / float(cols2))
			draw_line(Vector2(cx2, -bh), Vector2(cx2, 0), c.darkened(0.12), 1.0)
		if bw >= bh: # 横墙：北缘垛口
			var merl := maxi(1, int(bw / 20.0))
			var stepx := bw / float(merl)
			for mi in merl:
				if mi % 2 == 0:
					draw_rect(Rect2(mi * stepx + 1.0, -bh - 6.0, maxf(stepx - 3.0, 2.0), 6.0), c.lightened(0.08))
		else: # 纵墙：西缘垛口
			var merly := maxi(1, int(bh / 20.0))
			var stepy := bh / float(merly)
			for mi in merly:
				if mi % 2 == 0:
					draw_rect(Rect2(-6.0, -bh + mi * stepy + 1.0, 6.0, maxf(stepy - 3.0, 2.0)), c.lightened(0.08))

	func _draw_tree(bw: float, bh: float, c: Color, hv: float) -> void:
		var cx := bw * 0.5
		var cy := -bh * 0.5
		var rad := clampf(minf(bw, bh) * 0.46, 12.0, 46.0)
		var lift := minf(hv * 0.22, 14.0)
		draw_rect(Rect2(cx - 3.5, cy, 7.0, bh * 0.5), Color8(74, 54, 36)) # 树干
		draw_circle(Vector2(cx + 2.0, cy + 3.0 - lift), rad, Color(0, 0, 0, 0.28))
		draw_circle(Vector2(cx, cy - lift), rad, c)
		draw_circle(Vector2(cx - rad * 0.34, cy - lift - rad * 0.34), rad * 0.42, c.lightened(0.20))
		draw_circle(Vector2(cx, cy - lift), rad, c.darkened(0.42), false, 1.0)

	func _draw_rock(bw: float, bh: float, c: Color) -> void:
		var pts := PackedVector2Array([
			Vector2(bw * 0.06, 0), Vector2(0, -bh * 0.46), Vector2(bw * 0.26, -bh * 0.94),
			Vector2(bw * 0.68, -bh), Vector2(bw, -bh * 0.52), Vector2(bw * 0.9, 0)])
		draw_colored_polygon(pts, c)
		draw_polyline(pts + PackedVector2Array([pts[0]]), c.darkened(0.45), 1.0)
		draw_line(Vector2(bw * 0.3, -bh * 0.86), Vector2(bw * 0.56, -bh * 0.2), c.lightened(0.14), 1.5)

	func _draw_well(bw: float, bh: float, c: Color) -> void:
		var ctr := Vector2(bw * 0.5, -bh * 0.5)
		var rr := minf(bw, bh) * 0.42
		draw_circle(ctr, rr, c)
		draw_circle(ctr, rr * 0.62, Color8(38, 62, 80))
		draw_circle(ctr, rr, c.darkened(0.45), false, 1.0)
		draw_line(Vector2(ctr.x - rr, ctr.y - rr * 1.1), Vector2(ctr.x + rr, ctr.y - rr * 1.1),
			Color8(96, 70, 46), 3.0)

	func _draw_statue(bw: float, bh: float, c: Color, hv: float) -> void:
		var cx := bw * 0.5
		var base := minf(bh * 0.34, 12.0)
		draw_rect(Rect2(cx - bw * 0.34, -base, bw * 0.68, base), c.darkened(0.28))
		var body := minf(bh - base, maxf(hv * 0.5, 16.0))
		draw_rect(Rect2(cx - bw * 0.2, -base - body, bw * 0.4, body), c)
		draw_circle(Vector2(cx, -base - body - 5.0), minf(bw * 0.16, 7.0), c.lightened(0.18))
		draw_line(Vector2(cx - bw * 0.28, -base - body * 0.7), Vector2(cx + bw * 0.28, -base - body * 0.7),
			c.darkened(0.3), 1.0)

	func _draw_altar(bw: float, bh: float, c: Color) -> void:
		draw_rect(Rect2(0, -bh, bw, bh), c.darkened(0.30))
		draw_rect(Rect2(bw * 0.08, -bh * 0.92, bw * 0.84, bh * 0.72), c)
		draw_rect(Rect2(bw * 0.2, -bh * 0.86, bw * 0.6, bh * 0.5), c.darkened(0.18))
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 420.0)
		var ctr := Vector2(bw * 0.5, -bh * 0.62)
		draw_circle(ctr, 7.0 + 4.0 * pulse, Color(0.92, 0.55, 1.0, 0.42 + 0.3 * pulse))
		draw_circle(ctr, 4.0, Color(1, 0.9, 1.0, 0.9))
		var runes := maxi(2, int(bw / 30.0))
		for ri in runes:
			var rx := bw * (float(ri) + 0.5) / float(runes)
			draw_rect(Rect2(rx - 1.5, -4.0, 3.0, 3.0), Color8(240, 210, 140))

	func _draw_arch(bw: float, bh: float, c: Color) -> void:
		var pw := minf(bw * 0.26, 10.0)
		draw_rect(Rect2(0, -bh, pw, bh), c)
		draw_rect(Rect2(bw - pw, -bh, pw, bh), c)
		draw_rect(Rect2(0, -bh, bw, minf(bh * 0.26, 9.0)), c.lightened(0.10))
		draw_rect(Rect2(pw, -bh * 0.42, bw - pw * 2.0, 3.0), c.darkened(0.2))

	func _draw_tent(bw: float, bh: float, c: Color) -> void:
		var pts := PackedVector2Array([
			Vector2(0, 0), Vector2(bw * 0.5, -bh * 1.12), Vector2(bw, 0)])
		draw_colored_polygon(pts, c)
		draw_polyline(pts + PackedVector2Array([pts[0]]), c.darkened(0.42), 1.0)
		draw_line(Vector2(bw * 0.5, -bh * 1.12), Vector2(bw * 0.5, 0), c.darkened(0.3), 1.0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(bw * 0.5, -bh * 0.5), Vector2(bw * 0.36, 0), Vector2(bw * 0.64, 0)]), Color8(40, 28, 20))

	func _draw_crystal(bw: float, bh: float, c: Color, hv: float) -> void:
		var cx := bw * 0.5
		var tip := -bh - minf(hv * 0.4, 22.0)
		var pts := PackedVector2Array([
			Vector2(cx, tip), Vector2(bw * 0.92, -bh * 0.42), Vector2(cx, 0), Vector2(bw * 0.08, -bh * 0.42)])
		draw_colored_polygon(pts, Color(c.r, c.g, c.b, 0.92))
		draw_colored_polygon(PackedVector2Array([Vector2(cx, tip), Vector2(bw * 0.92, -bh * 0.42),
			Vector2(cx, -bh * 0.3)]), c.lightened(0.30))
		draw_polyline(pts + PackedVector2Array([pts[0]]), c.darkened(0.35), 1.0)
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 520.0)
		draw_circle(Vector2(cx, -bh * 0.5), maxf(bw, bh) * (0.4 + 0.12 * pulse), Color(c.r, c.g, 1.0, 0.10 + 0.08 * pulse))

	func _draw_fountain(bw: float, bh: float, c: Color) -> void:
		var ctr := Vector2(bw * 0.5, -bh * 0.5)
		var rr := minf(bw, bh) * 0.48
		draw_circle(ctr, rr, c.darkened(0.15))
		draw_circle(ctr, rr * 0.82, Color8(64, 124, 168))
		var t := Time.get_ticks_msec() / 700.0
		for ring in 2:
			var f := fmod(t + float(ring) * 0.5, 1.0)
			draw_circle(ctr, rr * (0.24 + 0.58 * f), Color(1, 1, 1, 0.22 * (1.0 - f)), false, 1.0)
		draw_circle(ctr, rr * 0.16, Color8(150, 190, 210))
		draw_circle(ctr, rr, Color(0, 0, 0, 0.45), false, 1.0)

	func _draw_fence(bw: float, bh: float, c: Color) -> void:
		var ph := minf(bh, 14.0)
		var posts := maxi(2, int(bw / 16.0))
		for pi in posts:
			var px := float(pi) * (bw / float(posts - 1)) - 2.0
			draw_rect(Rect2(px, -ph, 4.0, ph), c)
			draw_rect(Rect2(px, -ph, 4.0, ph), c.darkened(0.4), false, 1.0)
		draw_rect(Rect2(0, -ph * 0.78, bw, 2.5), c.darkened(0.10))
		draw_rect(Rect2(0, -ph * 0.40, bw, 2.5), c.darkened(0.10))
