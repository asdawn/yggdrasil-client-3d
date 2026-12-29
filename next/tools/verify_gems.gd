extends SceneTree
## godot --headless --path src/client --script <absolute path to this file>
## The real satchel and item encoder run without a network connection or save.
const Gems = preload("res://ui/gem_panel.gd")

class ShellSpy extends "res://shell.gd":
	var sent := []
	func _send(id: int, body: PackedByteArray) -> void:
		sent.append([id,body])

var broken := false

func check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		broken = true

func _initialize() -> void:
	create_timer(10).timeout.connect(quit.bind(1))
	run.call_deferred()

func click(grid: Control,slot: int) -> void:
	var point: Vector2 = grid.get_global_transform_with_canvas()*grid.rect_for(slot).get_center()
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_RIGHT
		event.pressed = down
		event.position = point
		event.global_position = point
		root.push_input(event,true)

func run() -> void:
	for tpl in [2000001,2000002,2000004]:
		check(Gems.Art.texture(tpl).get_width()==64,"宝石图标 %d"%tpl)
	for plus in 16:
		check(Gems.needed(plus)==(2000001 if plus<6 else (2000002 if plus<9 else (2000004 if plus<15 else 0))),"强度分档 %d"%plus)
	var s := ShellSpy.new()
	root.add_child(s)
	await process_frame
	s.live_cid = 611
	s.live_scene = 11
	s.live_job = 1
	s.map_view.map_key = "royalia"
	var sword := {"iid":909,"box":2,"slot":1,"tpl":1001001,"bound":1,"rev":12,"dur":921,"max_dur":1000,"plus":0,"r1":2000033,"r2":2000034}
	var gem := {"iid":123,"box":1,"slot":3,"tpl":2000001,"qty":2,"rev":14}
	var armour := {"iid":779,"box":1,"slot":4,"tpl":1042001,"grade":5,"rev":4,"dur":580,"max_dur":1000,"plus":4}
	var broken_gear := {"iid":704,"box":1,"slot":5,"tpl":1042001,"grade":6,"rev":1,"dur":0,"max_dur":1000,"plus":0}
	s.cells.assign([sword,gem,armour,broken_gear])
	s._push_panel("背包")
	var bag = s.satchel
	check("辉石·命" in bag.enhancement_hint(sword),"装备提示下一阶宝石")
	await process_frame
	await process_frame
	click(bag,3)
	await process_frame
	var dialog = bag.gems
	check(dialog.visible and dialog.pick.item_count==2 and dialog.pick.selected==0,"右键打开，优先主手，过滤损坏装备")
	check("+0  →  +1" in dialog.detail.text and "攻击  0  →  3" in dialog.detail.text,"攻击预览")
	check(s.sent.is_empty() and gem.qty==2 and sword.plus==0,"预览未扣宝石")
	if broken:
		quit(1)
		return
	dialog.get_cancel_button().pressed.emit()
	await process_frame
	check(not dialog.visible and s.sent.is_empty(),"取消未发送命令")
	click(bag,3)
	await process_frame
	sword.rev += 1
	dialog.get_ok_button().pressed.emit()
	await process_frame
	check(s.sent.is_empty(),"装备版本变化清除确认")
	click(bag,3)
	await process_frame
	dialog.get_ok_button().pressed.emit()
	await process_frame
	check(s.sent.size()==1 and s.sent[0][0]==s.MSG_ITEM,"确认发送一条物品命令")
	if s.sent.is_empty():
		quit(1)
		return
	var body: PackedByteArray = s.sent[0][1]
	check(s._u8_of(body,7)==14 and s._q_of(body,8)==gem.iid and s._q_of(body,10)==gem.rev and s._u32_of(body,15)==gem.slot,"宝石与来源版本")
	check(s._q_of(body,16)==sword.iid and s._q_of(body,22)==sword.rev and s._q_of(body,19)==2 and s._u32_of(body,21)==1,"主手与目标版本")
	check(sword.plus==0 and gem.qty==2,"等待服务端回执")
	sword.rev += 1
	sword.plus = 1
	gem.qty = 1
	gem.rev += 1
	s._sync_bag()
	check("强化成功" in s.field_mouse.tip,"收到服务端快照后提示成功")
	bag._drop_data(bag.rect_for(4).get_center(),{"inventory":bag,"item":gem})
	await process_frame
	check(dialog.visible and dialog.pick.selected==1 and "护甲" in dialog.detail.text,"拖放预选行囊护甲")
	dialog.get_ok_button().pressed.emit()
	check(s.sent.size()==2 and s._q_of(s.sent[1][1],16)==armour.iid and s._q_of(s.sent[1][1],19)==1,"行囊目标")
	if not broken:
		print("GEM_UI_OK right-click / preview / stale / confirm / snapshot / bag drag")
	quit(1 if broken else 0)
