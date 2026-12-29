extends ColorRect
## Same zone footprint and north-up coordinates as the expanded chart.
const Map = preload("res://ui/field_map.gd")
const ORIGIN := Vector2(10,32)
func cell_size() -> float:
	return 2.0/Map.scale_for(field.map_key)

const AREA := Rect2(ORIGIN,Vector2(192,128))
const GOLD := Color("f4cc82")
const INK := Color("0c1825")
var field
var shell


func setup(s) -> void:
	shell = s
	field = s.map_view
	name = "map_chip"
	size = Vector2(212,170)
	color = Color("0c1825f2")
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	tooltip_text = "点击地图寻路，点击标题或按 M 展开"


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		get_viewport().gui_release_focus()
		if AREA.has_point(event.position):
			field.chart.navigate(shell,Vector2i((event.position-ORIGIN)/cell_size()))
		else:
			field.chart.key(shell,KEY_M)
		accept_event()


func marker(cell: Vector2, start: int) -> Vector2:
	return ORIGIN+Vector2(cell.x-start+0.5,64*Map.scale_for(field.map_key)-.5-cell.y)*cell_size()


func pin(cell: Vector2i, start: int, tint: Color) -> void:
	var point := marker(cell,start)
	if AREA.has_point(point):
		draw_rect(Rect2(point-Vector2(3,3),Vector2(6,6)),INK)
		draw_rect(Rect2(point-Vector2(2,2),Vector2(4,4)),tint)


func _draw() -> void:
	var start := floori(field.here.x/192.0)*192
	var zone: int = field.chart.zone_index(field)
	field.chart.chart(field,zone,start)
	var font := get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO,size),Color("af8b56"),false)
	draw_string(font,Vector2(11,22),Map.ZONES[zone],HORIZONTAL_ALIGNMENT_LEFT,98,15,GOLD)
	draw_string(font,Vector2(104,22),"%d, %d   M"%[field.here.x,field.here.y],HORIZONTAL_ALIGNMENT_RIGHT,96,14,Color("b1d3d5"))
	draw_rect(AREA,Color("131d29"))
	for rect: Rect2 in field.chart.runs:
		draw_rect(Rect2(ORIGIN+rect.position*cell_size(),rect.size*cell_size()),Color("405969"))
	draw_rect(AREA,Color("677e85"),false)
	if field.map_key in Map.CITIES:
		for p in field.chart.town_sites(field):
			pin(p,start,GOLD)
	elif not field.maze_floor:
		for x in [start+8,start+field.chart.cols-9]:
			var camp := marker(Vector2(x,32),start)
			draw_rect(Rect2(camp-Vector2.ONE*5.5*cell_size(),Vector2.ONE*11*cell_size()),Color("2c887b"))
			pin(Vector2i(x,32),start,Map.JADE)
		if zone<4 and not field.journal.names.is_empty():
			pin(field.journal.POINTS[zone],start,GOLD)
	if field.bell.ready:
		for i in field.bell.choices(field):
			pin(field.bell.at(i),start,GOLD)
	for cell: Vector2i in field.portals:
		pin(cell,start,GOLD)
	for cell: Vector2i in Map.EXITS.get(field.map_key,{}):
		pin(cell,start,Map.EXIT_COLOR)
	for person in field.people:
		var at := marker(field.peer_position(person),start)
		if AREA.has_point(at):
			draw_circle(at,2.5,Color("89d2ff"))
	var here := marker(field.camera(),start)
	draw_rect(Rect2(here-Vector2(15,7),Vector2(30,14)).intersection(AREA),Color("e2fffb99"),false)
	var facing: Vector2i = field.facing
	var tip := Vector2(facing.x,-facing.y).normalized()*8
	draw_circle(here,5.5,INK)
	draw_colored_polygon(PackedVector2Array([here+tip,here+tip.rotated(2.4)*0.65,here+tip.rotated(-2.4)*0.65]),Map.JADE)
