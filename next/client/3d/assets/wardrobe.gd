extends RefCounted
## Preview is local to a separate actor. The live avatar only uses server snapshots.
const SLOT_NAMES = ["头部","胸甲","手套","护腿","靴子"]
const STYLE_NAMES = ["基础内衬","重甲","中甲","轻甲"]
const JOBS = ["warrior","mage","archer","lastiara"]
const ACTIONS = ["idle","walk","run","attack","skill","hurt","death"]
const TITLES = ["待机","走路","奔跑","普攻","技能","受击","倒地"]
var view
var shell
var toggle := Button.new()
var panel := PanelContainer.new()
var pane := SubViewport.new()
var pivot := Node3D.new()
var model
var role := ""
var styles := {}
var labels := {}
var wear := {}
var hint := Label.new()
var options := OptionButton.new()
var candidates := []
var preview_role := OptionButton.new()
var equipped := {}
var gear_rows := {}
var icons
const WeaponLight = preload("res://assets/weapon_light.gd")
const GemArmour = preload("res://assets/gem_armour.gd")
var strip := HBoxContainer.new()
var tray := ScrollContainer.new()
var confirm: Button
var bind_iid := -1
var inspected := -1
const DOLL_ORDER := [1,2,5,8,9,10,3,4,6,7,11]
const DOLL_NAMES := ["","主手","副手","头部","胸甲","手套","护腿","靴子","左戒","右戒","纹章","披风"]
var main := -1
signal changed
var preset := Button.new()
var use_look := Button.new()
var look := 0
const LOOK_NAMES = {"archer":["奇幻写实","哥特","动漫"],"lastiara":["星辉 R99","礼装","原版"]}

static func style_for(tpl: int) -> int:
	if tpl in [1073022,1071001,1072001,1090002,1090003]:
		return 1
	if tpl>=1101001 and tpl<=1180200:
		return [1,1,2,3,2,3,3,2,2,3,2,2,2,1,2,2][(tpl/1000-1101)/5]
	match int(tpl/10000):
		103: return 2
		104: return 1
		105: return 3
	if int(tpl/1000)==1077:
		return 2
	if int(tpl/1000)==1078:
		return 3
	return 0

func setup(host,layer: CanvasLayer) -> void:
	view = host
	var theme := Theme.new()
	theme.default_font = view.hud.get_theme_font("font")
	theme.default_font_size = 15
	toggle.theme = theme
	toggle.position = Vector2(1110,20)
	toggle.size = Vector2(146,41)
	toggle.text = "人物 · 装备"
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.pressed.connect(open_or_close)
	layer.add_child(toggle)
	layer.add_child(panel)
	panel.theme = theme
	panel.hide()
	panel.position = Vector2(839,69)
	panel.custom_minimum_size.x = 418
	var style := StyleBoxFlat.new()
	style.bg_color = Color("101c2af9")
	style.set_corner_radius_all(10)
	style.set_content_margin_all(12)
	style.border_color = Color("b59758")
	style.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel",style)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",5)
	panel.add_child(col)
	var row := HBoxContainer.new()
	col.add_child(row)
	preview_role.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for title in ["战士","法师","精灵弓手","拉丝媞雅拉"]:
		preview_role.add_item(title)
	preview_role.item_selected.connect(choose)
	row.add_child(preview_role)
	preset.text = "原创外观"
	preset.pressed.connect(change_preset)
	row.add_child(preset)
	use_look.text = "场景使用"
	use_look.pressed.connect(apply_look)
	row.add_child(use_look)
	button(row,"还原",restore)
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(390,312)
	col.add_child(stage)
	var surface := SubViewportContainer.new()
	surface.size = stage.custom_minimum_size
	stage.add_child(surface)
	pane.size = Vector2i(390,312)
	if FileAccess.file_exists("res://ui/item_art.gd"):
		icons = load("res://ui/item_art.gd")
	for i in DOLL_ORDER.size():
		var slot: int = DOLL_ORDER[i]
		var part := Button.new()
		stage.add_child(part)
		part.position = Vector2(6 if i<6 else 296,6+51*(i%6))
		part.size = Vector2(88,46)
		part.focus_mode = Control.FOCUS_NONE
		part.flat = true
		part.draw.connect(draw_gear.bind(part,slot))
		part.pressed.connect(remove.bind(slot))
		part.gui_input.connect(gear_input.bind(part,slot))
		part.mouse_entered.connect(inspect.bind(slot))
		wear[slot] = part
	pane.own_world_3d = true
	pane.render_target_update_mode = SubViewport.UPDATE_DISABLED
	surface.add_child(pane)
	surface.gui_input.connect(rotate_preview)
	pane.add_child(pivot)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.28
	camera.far = 10
	pane.msaa_3d = Viewport.MSAA_4X
	camera.position = Vector3(0,1.65,4.5)
	pane.add_child(camera)
	camera.look_at(Vector3(0,.98,0))
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("182e42")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("d6e5ff")
	camera.environment.ambient_light_energy = .65
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38,-24,0)
	key.light_energy = 1.1
	pane.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-29,148,0)
	rim.light_color = Color("9adfff")
	rim.light_energy = 1.25
	pane.add_child(rim)
	row = HBoxContainer.new()
	col.add_child(row)
	for i in ACTIONS.size():
		button(row,TITLES[i],preview_action.bind(ACTIONS[i]))
	row = HBoxContainer.new()
	col.add_child(row)
	for slot in range(3,8):
		labels[slot] = button(row,SLOT_NAMES[slot-3],cycle.bind(slot))
		labels[slot].add_theme_font_size_override("font_size",13)
	tray.custom_minimum_size = Vector2(390,59)
	tray.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tray.add_child(strip)
	col.add_child(tray)
	row = HBoxContainer.new()
	col.add_child(row)
	options.custom_minimum_size.x = 216
	options.clip_text = true
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.name = "Inventory"
	row.add_child(options)
	options.item_selected.connect(select_candidate)
	confirm = button(row,"穿戴选中",put_on)
	row.hide()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color",Color("ebca8c"))
	hint.custom_minimum_size.x = 370
	col.add_child(hint)

func draw_gear(part: Button,slot: int) -> void:
	var item: Dictionary = gear_rows.get(slot,{})
	var fill := Color("273e52") if part.is_hovered() else Color("0d1c2cc9")
	var tint := Color("88dccc") if not item.is_empty() else Color("acbbc5")
	part.draw_rect(Rect2(Vector2.ZERO,part.size),fill)
	if icons:
		var info: Dictionary = shell.Satchel.template(item.tpl) if not item.is_empty() else {}
		icons.tile(part,Rect2(3,3,40,40),item,info,slot,false,part.is_hovered())
	else:
		part.draw_rect(Rect2(4,4,38,38),Color("45617a"),false,1)
		part.draw_string(part.get_theme_font("font"),Vector2(4,28),"◇",HORIZONTAL_ALIGNMENT_CENTER,38,22,Color("e8c587"))
	part.draw_string(part.get_theme_font("font"),Vector2(45,28),DOLL_NAMES[slot],HORIZONTAL_ALIGNMENT_CENTER,40,14,tint)

func inspect(slot: int) -> void:
	var part: Button = wear[slot]
	if not part.tooltip_text.is_empty():
		hint.text = part.tooltip_text

func gear_input(event: InputEvent,part: Button,slot: int) -> void:
	if not part.disabled and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		part.accept_event()
		remove(slot)

func button(row: Control,title: String,action: Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(action)
	row.add_child(b)
	return b

func rotate_preview(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		pivot.rotation.y += event.relative.x*.014
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		var camera := pane.get_camera_3d()
		camera.size = clampf(camera.size+(-.22 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .22),1.2,3.3)

func open_or_close() -> void:
	if panel.visible:
		close()
		return
	if shell and shell.stat_now.max()==0:
		shell._send_stats(1)
	panel.show()
	toggle.text = "关闭人物   ×"
	pane.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var which: int = 3 if is_instance_valid(view.detail) and view.detail.visible else mini(view.selection,2)
	preview_role.disabled = shell!=null
	preview_role.select(which)
	choose(which)

func close() -> void:
	panel.hide()
	bind_iid = -1
	pane.render_target_update_mode = SubViewport.UPDATE_DISABLED
	toggle.text = "人物 · 装备"
	if is_instance_valid(model):
		model.free()
	model = null

func choose(i: int) -> void:
	role = view.library.player_key(shell.live_job,shell.live_sex,shell.live_legend) if shell else JOBS[i]
	if shell:
		preview_role.set_item_text(i,shell.entrance.JOBS[shell.entrance.RoleArt.card(shell.live_job,shell.live_sex,shell.live_legend)])
	var current = view.simple if view.simple.visible else view.detail
	look = current.get_meta("look",0) if current and current.name==role else 0
	reset()

func restore() -> void:
	look = 0
	reset()

func apply_look() -> void:
	var index := JOBS.find(role)
	if shell and (role!=view.library.player_key(shell.live_job,shell.live_sex,shell.live_legend) or shell.hp<=0):
		return
	var current = view.simple if view.simple.visible else view.detail
	if shell and current.has_method("act") and current.motion.pending_release:
		hint.text = "出手后可以切换造型"
		return
	var next = view.library.make_portrait(role,look-1) if look else view.library.make(role)
	if not next:
		hint.text = "造型资源不可用，保留场景人物"
		return
	next.name = role
	next.set_meta("look",look)
	if index==3:
		if is_instance_valid(view.detail):
			view.detail.free()
		view.detail = next
		view.simple.hide()
	else:
		view.simple.free()
		view.simple = next
		view.selection = index
		if is_instance_valid(view.detail):
			view.detail.hide()
	view.player.add_child(next)
	if shell:
		apply_live()
		changed.emit()
	elif next.has_method("dress"):
		for slot in styles:
			next.dress(slot,styles[slot])
	hint.text = "已在本机场景使用，角色属性和物品保持不变"

func change_preset() -> void:
	look = (look+1)%LOOK_NAMES[role].size()
	reset()

func reset() -> void:
	if is_instance_valid(model):
		model.free()
	model = view.library.make_portrait(role,look-1) if look>0 else view.library.make(role)
	if not model:
		look = 0
		model = view.library.make(role)
	use_look.visible = shell==null or role in LOOK_NAMES
	preset.visible = role in LOOK_NAMES
	if role in LOOK_NAMES:
		preset.text = LOOK_NAMES[role][look]+"  ›"
		preset.tooltip_text = "切换原创外观"
	pivot.rotation.y = -.48
	pane.get_camera_3d().size = 2.28
	if model:
		pivot.add_child(model)
		if shell and main>=0 and model.has_method("set_weapon"):
			model.set_weapon(main)
			light_weapon(model,gear_rows.get(1,{}))
			if model.has_method("set_offhand"):
				model.set_offhand(gear_rows.get(2,{}).get("tpl",0))
	styles.clear()
	for slot in labels:
		styles[slot] = style_for(equipped.get(slot,0))
		labels[slot].disabled = not model or not model.has_method("dress")
		if not labels[slot].disabled:
			model.dress(slot,styles[slot])
		update_preview_label(slot)
	if shell:
		preload("res://assets/legend_style.gd").apply(model,shell.live_legend)
	light_local(model,armour_levels())
	hint.text = "拖动旋转 · 滚轮缩放 · 穿戴以服务器为准" if shell else "拖动旋转 · 滚轮缩放 · 点击部位试穿"
	if not model:
		hint.text = "当前素材不可用"
	refresh_inventory()

func update_preview_label(slot: int) -> void:
	var tag: String = "固定" if labels[slot].disabled else ["原","重","中","轻"][styles[slot]]
	labels[slot].text = SLOT_NAMES[slot-3]+"·"+tag
	labels[slot].tooltip_text = "试穿 · "+STYLE_NAMES[styles[slot]]+"（预览不改装备）"
	wear[slot].queue_redraw()

func cycle(slot: int) -> void:
	var next: int = (styles[slot]+1)%4
	if model.dress(slot,next):
		styles[slot] = next
		light_local(model,armour_levels())
		update_preview_label(slot)
		hint.text = "正在试穿"+SLOT_NAMES[slot-3]+" · "+STYLE_NAMES[next]+"，当前装备未变"
	else:
		hint.text = "部件不可用，保留原外观"

func preview_action(clip: String) -> void:
	if not model or not model.has_method("act"):
		hint.text = "当前模型未绑定动作"
		return
	model.act("idle")
	model.act(clip)
	hint.text = "预览 · "+TITLES[ACTIONS.find(clip)]+"    拖动人物旋转"

func sync_inventory() -> void:
	var previous := equipped
	var last_main := main
	var last_off: int=gear_rows.get(2,{}).get("tpl",0)
	equipped = {}
	gear_rows = {}
	main = 0
	for item in shell.cells:
		if item.box==2:
			gear_rows[item.slot] = item
			if item.slot==1:
				main = item.tpl
			elif item.slot in labels and (style_for(item.tpl)>0 or item.tpl in [1071001,1072001]):
				equipped[item.slot] = item.tpl
	apply_live()
	if panel.visible:
		if previous!=equipped or last_main!=main or last_off!=gear_rows.get(2,{}).get("tpl",0):
			reset()
		else:
			light_weapon(model,gear_rows.get(1,{}))
			light_local(model,armour_levels())
			refresh_inventory()

func light_weapon(actor, item: Dictionary) -> void:
	if not icons or not is_instance_valid(actor) or not actor.has_method("weapon_mesh"):
		return
	var grade: int = icons.Mark.grade(item)
	var plus := clampi(int(item.get("plus",0)),0,15)
	if item.get("max_dur",0)>0 and item.get("dur",0)<=0:
		grade = 1
		plus = 0
	var info:Dictionary=shell.Satchel.template(item.get("tpl",0)) if shell else {}
	var hue:=Color((int(info.tint)<<8)|255) if info.has("tint") else Color(icons.Mark.COLORS[grade])
	WeaponLight.apply(actor.weapon_mesh(),grade,plus,hue,Color(icons.Mark.PLUS[plus]),icons.Loot.Comfort.reduced)

func armour_levels() -> Array:
	var levels := []
	for slot in [3,4,5,6,7,11]:
		var row: Dictionary = gear_rows.get(slot,{})
		levels.append(row.get("plus",0) if row.get("dur",0)>0 else 0)
	return levels

func light_armour(actor, plus_array: Array) -> void:
	if icons:
		GemArmour.apply(actor,plus_array,icons.Mark.PLUS,icons.Loot.Comfort.reduced)

func light_local(actor,levels: Array,candidate: Dictionary={},candidate_slot: int=0) -> void:
	if icons and is_instance_valid(actor) and "fixed_armour" in actor and is_instance_valid(actor.fixed_armour):
		var chest:Dictionary=candidate if candidate_slot==4 else gear_rows.get(4,{})
		if chest.get("dur",0)>0:
			levels=levels.duplicate()
			levels[1]=maxi(levels[1],1+icons.Mark.grade(chest))
	light_armour(actor,levels)
	if not icons or not is_instance_valid(actor) or not "armour" in actor:
		return
	for slot in actor.armour.JOINTS:
		var item: Dictionary=candidate if candidate_slot==slot else gear_rows.get(slot,{})
		var broken: bool=item.get("max_dur",0)>0 and item.get("dur",0)<=0
		var grade: int=1 if broken else icons.Mark.grade(item)
		var info:Dictionary=shell.Satchel.template(item.get("tpl",0)) if shell else {}
		var cloth:=preload("res://ui/item_catalogue.gd").dye(info)
		actor.armour.quality(slot,grade,Color(icons.Mark.COLORS[grade]),cloth)
	if shell and "attire" in actor:
		var worn:=gear_rows.duplicate()
		if candidate_slot:
			worn[candidate_slot]=candidate
		for slot in actor.armour.JOINTS:
			if actor.styles.get(slot,0)!=style_for(worn.get(slot,{}).get("tpl",0)):
				worn.erase(slot)
		actor.attire.apply(actor,worn,shell.Satchel,icons.Loot.Comfort.reduced)

func apply_peer(actor,worn:Array,peer:Dictionary) -> void:
	var pieces:={}
	var ids:=worn.duplicate()
	ids.append(peer.get("cloak",0))
	var broken:int=peer.get("broken",0)
	for i in ids.size():
		if ids[i]>0:
			var slot:int=[1,3,4,5,6,7,11][i]
			pieces[slot]={"tpl":ids[i],"max_dur":1,"dur":0 if broken&(1<<i) else 1}
	if shell and "attire" in actor:
		for slot in actor.armour.JOINTS:
			var item:Dictionary=shell.Satchel.template(pieces.get(slot,{}).get("tpl",0))
			actor.armour.quality(slot,1,Color.WHITE,preload("res://ui/item_catalogue.gd").dye(item))
		actor.attire.apply(actor,pieces,shell.Satchel,icons.Loot.Comfort.reduced)

func apply_live() -> void:
	var avatar = view.detail if shell and shell.live_job==90 else view.simple
	apply_snapshot(avatar)

# Only committed inventory data belongs on the player and equipment page.
# The fitting room keeps its own pending choices in model, styles and look.
func apply_snapshot(avatar) -> void:
	if not is_instance_valid(avatar):
		return
	if avatar.has_method("set_weapon") and main>=0:
		avatar.set_weapon(main)
	if shell:
		preload("res://assets/legend_style.gd").apply(avatar,shell.live_legend)
	light_weapon(avatar,gear_rows.get(1,{}))
	if avatar.has_method("dress"):
		for slot in labels:
			avatar.dress(slot,style_for(equipped.get(slot,0)))
		light_local(avatar,armour_levels())
	if avatar.has_method("set_offhand") and main>=0:
		avatar.set_offhand(gear_rows.get(2,{}).get("tpl",0))

func refresh_inventory() -> void:
	var enabled: bool = shell!=null
	options.get_parent().visible = enabled
	for slot in wear:
		var button_: Button = wear[slot]
		button_.disabled = not enabled or not gear_rows.has(slot)
		button_.tooltip_text = DOLL_NAMES[slot]+"  ·  未装备"
		if gear_rows.has(slot) and shell:
			var row: Dictionary = gear_rows[slot]
			button_.tooltip_text = shell.Satchel.template(row.tpl).get("name","装备")+" +%d"%row.get("plus",0)+"  ·  点击卸下"
			var next: String = shell.Satchel.enhancement_hint(row)
			if not next.is_empty():
				button_.tooltip_text += "\n"+next
		button_.queue_redraw()
	tray.visible = false
	if not enabled:
		return
	var keep := inspected
	options.clear()
	candidates.clear()
	for child in strip.get_children():
		child.free()
	for item in shell.cells:
		if item.box!=1:
			continue
		var info: Dictionary = shell.Satchel.template(item.tpl)
		if info.get("kind")!=1 or not wear.has(info.get("slot")) or info.get("job",0) not in [0,1 if shell.live_job==90 else shell.live_job]:
			continue
		if info.get("req_lv",1)>shell.live_level:
			continue
		if info.slot!=2 and not style_for(item.tpl) and not shell.Satchel.can_wear(item.tpl,shell.live_job) and item.tpl not in [1071001,1072001,1090002,1090003]:
			continue
		var index := candidates.size()
		options.add_item(info.name+" +%d"%item.get("plus",0)+("（穿戴绑定）" if shell.Satchel.binds_on_wear(item) else ""))
		candidates.append([item.slot,info.slot,item.iid])
		if icons:
			var icon := Button.new()
			icon.custom_minimum_size = Vector2(44,44)
			icon.tooltip_text = info.name
			icon.flat = true
			icon.focus_mode = Control.FOCUS_NONE
			icon.pressed.connect(select_candidate.bind(index))
			icon.draw.connect(draw_candidate.bind(icon,item,info,index))
			strip.add_child(icon)
		if item.iid==keep:
			options.select(index)
	if candidates.is_empty():
		options.add_item("行囊中没有可穿戴的装备")
		inspected = -1
	else:
		tray.visible = icons!=null
		inspected = candidates[options.selected][2]
	options.disabled = candidates.is_empty()
	confirm.disabled = candidates.is_empty()
	confirm.text = "确认绑定" if bind_iid>=0 and inspected==bind_iid else "穿戴选中"

func draw_candidate(icon: Button,item: Dictionary,info: Dictionary,index: int) -> void:
	icons.tile(icon,Rect2(1,1,42,42),item,info,0,options.selected==index,icon.is_hovered())

func select_candidate(index: int) -> void:
	if index<0 or index>=candidates.size():
		return
	options.select(index)
	inspected = candidates[index][2]
	bind_iid = -1
	confirm.text = "穿戴选中"
	for child in strip.get_children():
		child.queue_redraw()
	for item in shell.cells:
		if item.iid!=inspected:
			continue
		var slot: int = candidates[index][1]
		if slot==1 and model and model.has_method("set_weapon"):
			model.set_weapon(item.tpl)
			light_weapon(model,item)
			light_local(model,armour_levels(),item,slot)
		elif slot==2 and model and model.has_method("set_offhand"):
			model.set_offhand(item.tpl)
		elif slot==11 and model:
			light_local(model,armour_levels(),item,slot)
		elif labels.has(slot) and model and model.has_method("dress"):
			styles[slot] = style_for(item.tpl)
			model.dress(slot,styles[slot])
			var preview_levels := armour_levels()
			preview_levels[slot-3] = item.get("plus",0) if item.get("dur",0)>0 else 0
			light_local(model,preview_levels,item,slot)
			update_preview_label(slot)
		var reason:=requirement_hint(item)
		hint.text = "试穿  "+options.get_item_text(index)+"  ·  "+(reason if reason else "确认穿戴后生效")

func requirement_hint(item:Dictionary) -> String:
	var info:Dictionary=shell.Satchel.template(item.tpl)
	if info.get("outfit",0) and shell.stat_now.max()>0 and shell.Satchel.missing_stats(info,shell.stat_now).max()>0:
		return "属性不足 · "+shell.Satchel.requirements(info)
	return ""

func put_on() -> void:
	if not shell or options.selected<0 or options.selected>=candidates.size():
		return
	var pair: Array = candidates[options.selected]
	for item in shell.cells:
		if item.box==1 and item.slot==pair[0] and item.iid==pair[2]:
			var reason:=requirement_hint(item)
			if reason:
				hint.text=reason
				return
			if shell.Satchel.binds_on_wear(item) and bind_iid!=item.iid:
				bind_iid = item.iid
				hint.text = "穿戴后绑定本角色，不能共享或出售"
				confirm.text = "确认绑定"
				return
			bind_iid = -1
			shell._move_item(2,1,pair[0],2,pair[1])
			return

func remove(slot: int) -> void:
	if shell and gear_rows.has(slot):
		shell._unequip_gear(slot)

func captures(pos: Vector2) -> bool:
	return (toggle.visible and toggle.get_global_rect().has_point(pos)) or (panel.visible and panel.get_global_rect().has_point(pos))
