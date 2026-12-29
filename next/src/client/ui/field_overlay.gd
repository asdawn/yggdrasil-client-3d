extends Control
## Keep full-page maps and equipment notes above the chat, hotbar and bag.
var field
var shell
var refreshed := 0

func _process(_delta: float) -> void:
	if field.bell.opened and field.map_key!=field.bell.last_map:
		field.bell.opened = false
	visible = field.follow_server and field.is_visible_in_tree() and (field.chart.opened or field.journal.opened or field.bell.opened)
	if visible and Time.get_ticks_msec()>=refreshed:
		refreshed = Time.get_ticks_msec()+50
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if field.bell.opened:
			field.BellPage.click(shell,event.position)
		elif field.journal.opened:
			field.journal.click(shell,event.position)
		elif field.chart.opened:
			field.chart.click(shell,event.position)
		field.chart.opened = false
		accept_event()

func _draw() -> void:
	if field.bell.opened:
		field.BellPage.page(self,field)
	elif field.journal.opened:
		field.journal.draw_page(self)
	elif field.chart.opened:
		field.chart.draw(field,self)
