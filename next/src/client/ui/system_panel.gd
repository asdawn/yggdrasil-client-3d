extends ColorRect
## Modal input layer shared by the flat client and 3D overlay.
const Relic = preload("res://ui/relic.gd")
const Bronze = preload("res://ui/bronze.gd")
const PITCH := 58
var buttons := {}
var job := 1

func setup(parent: Control,choices: Array,action: Callable) -> void:
	parent.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color("05040694")
	hide()
	# Keep button hit boxes on the same row spacing as the panel,
	# independent of the font metrics of the current display driver.
	var origin:=Vector2(457,top(choices.size())+100)
	for title in choices:
		var button := Button.new()
		button.text = title
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(177,44)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		Bronze.button(button,title=="继续游戏")
		button.icon = Bronze.icon(title)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width",21)
		button.pressed.connect(action.bind(title))
		var i:=buttons.size()
		button.position=origin+Vector2(189*(i%2),PITCH*floori(i*.5))
		if choices.size()%2==1 and title==choices.back():
			button.custom_minimum_size.x=366
		button.size=button.custom_minimum_size
		add_child(button)
		buttons[title] = button
	gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and not bounds().has_point(e.position):
			accept_event()
			action.call("继续游戏"))

func top(count: int) -> float:
	return minf(148.,(720.-146.-PITCH*ceili(count*.5))*.5)

func bounds() -> Rect2:
	return Rect2(418,top(buttons.size()),444,146+PITCH*ceili(buttons.size()*.5))

func reveal(role: int) -> void:
	job = role
	show()
	move_to_front()
	queue_redraw()
	get_viewport().gui_release_focus()

func _draw() -> void:
	Relic.plate(self,bounds(),54)
	draw_string(get_theme_default_font(),Vector2(456,bounds().position.y+63),"系   统   菜   单",HORIZONTAL_ALIGNMENT_CENTER,368,24,Relic.accent(job))
	draw_line(Vector2(456,bounds().position.y+78),Vector2(824,bounds().position.y+78),Color("87643b"))
	draw_string(get_theme_default_font(),Vector2(450,bounds().end.y-26),"Esc  返回游戏   ·   联机世界继续运行",HORIZONTAL_ALIGNMENT_CENTER,380,14,Color("d2c3ae"))
