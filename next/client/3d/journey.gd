extends RefCounted
## All pages run over the live world and submit the same intents as the flat client.
var game
var s
var c
var root := Control.new()
var pages := Control.new()
var loot := preload("res://loot_labels.gd").new()
const Expedition = preload("res://expedition.gd")
const CONTACT_SIGNS := {4:"商店",5:"修理",6:"任务"}
const Itinerary = preload("res://itinerary.gd")
var hud := preload("res://field_hud.gd").new()
var chart := preload("res://field_chart.gd").new()
var atlas:=preload("res://world_map.gd").new()
var system_menu
var supply := [0,0,0]
var bag_usage := "0/48"
var book_room := true
var box := PanelContainer.new()
var list := VBoxContainer.new()
var scroll := ScrollContainer.new()
var resume_y := 0
var close_button: Button
var pickup := preload("res://loot_policy.gd").new()
var overflow := 0
var shown_tasks := []
var respawn_label: Label
var last_journal := ""
var last_return := 0
var buttons := {}
var mode := ""
var pending := -1
var spoken := ""
var target_map := ""
var deadline := 0
var options := {}
var hint := ""

func setup(host,layer: CanvasLayer) -> void:
	game = host
	s = host.shell
	c = s.map_view
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = host.view.wardrobe.toggle.theme
	root.add_child(loot)
	loot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	hud.setup(self)
	root.add_child(chart)
	chart.setup(self)
	loot.art = s.Satchel.Loot
	system_menu = s.Hud.SystemPanel.new()
	system_menu.setup(root,["任务","目的地","交互","背包","人物装备","角色","技能","队伍","声音","天气","拾取设置","小地图","大字显示","减少动态","强化预警","世界地图","返回选角","继续游戏"],menu)
	buttons = system_menu.buttons
	root.add_child(atlas)
	atlas.hide()
	buttons["小地图"].tooltip_text = "切换常驻缩略图。按 Tab 随时打开或关闭区域地图。"
	buttons["任务"].tooltip_text = "J · 查看任务清单"
	buttons["强化预警"].tooltip_text = "F8 · 用高对比边线和交叉纹标识危险格"
	s.Hud.style(game.view.wardrobe.toggle)
	s.equipment_ready.connect(refresh_supplies)
	s.scroll_requested.connect(choose_town)
	root.add_child(box)
	box.position = Vector2(22,105)
	box.custom_minimum_size.x = 350
	var skin := StyleBoxFlat.new()
	skin.set_content_margin_all(14)
	skin.set_corner_radius_all(8)
	skin.set_border_width_all(1)
	skin.shadow_size = 8
	skin.shadow_color = Color("06090bb0")
	skin.bg_color = Color("0c1823fc")
	skin.border_color = Color("bd995c")
	box.add_theme_stylebox_override("panel",skin)
	var column := VBoxContainer.new()
	box.add_child(column)
	column.add_child(scroll)
	close_button = add(column,"关闭",close)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(list)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.hide()
	root.add_child(pages)
	pages.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.view.wardrobe.toggle.pressed.connect(close)

func add(row: Control,title: String,action: Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 33
	s.Hud.style(b)
	if game.Comfort.large:
		b.add_theme_font_size_override("font_size",19)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.y = 40
	b.pressed.connect(action)
	row.add_child(b)
	return b

func enable(active: bool) -> void:
	close()
	hud.gains=hud.RecentGains.new()
	s.panel_host = pages if active else null
	root.visible = active
	if active:
		c.chart.opened = false
		c.journal.opened = false
		refresh_supplies()

func refresh_supplies() -> void:
	if s.collecting_people:
		return
	var count := [0,0,0]
	overflow = 0
	for cell in s.cells:
		if cell.box==s.Satchel.OVERFLOW:
			overflow += 1
		if cell.box!=s.Satchel.BAG:
			continue
		count[0] += 1
		var kind: int = s.Satchel.group(cell.tpl)
		if kind>0:
			count[kind] += cell.get("qty",1)
	if overflow:
		overflow = maxi(overflow,s.locker_total)
	bag_usage = "%d/48"%count[0]
	book_room = count[0]<48
	if s.sized_bag:
		var grid = s.bag_layout
		bag_usage = "%d/%d"%[grid.cells.size(),grid.CAPACITY] if grid else "?/40"
		book_room = not grid or grid.has_room(Vector2i(1,2))
	buttons["背包"].text = "背包 "+bag_usage if not overflow else "暂存 %d"%overflow
	var tip := "随身 "+bag_usage+(" 格" if s.sized_bag else " 件")
	if overflow:
		tip += "   暂存 %d 件，"%overflow+("重新登录后仍可取回" if s.locker_total else "关服前取回")
	buttons["背包"].tooltip_text = tip
	hud.controls["背包"].tooltip_text = "背包  ·  "+tip
	supply = count
	pickup.inventory_changed(s,count[0])

func clear() -> void:
	respawn_label=null
	for node in list.get_children():
		list.remove_child(node)
		node.queue_free()
	options.clear()
	box.reset_size()

func close() -> void:
	hud.collapse()
	system_menu.hide()
	atlas.hide()
	chart.resize_map(false)
	pending = -1
	mode = ""
	spoken = ""
	c.bell.opened = false
	c.bell.workshop = false
	while not s.focus_stack.is_empty():
		s._pop_panel()
	box.hide()

func modal() -> bool:
	return atlas.visible or system_menu.visible or chart.expanded or box.visible or not s.focus_stack.is_empty()

func open_system() -> void:
	if modal() or game.view.wardrobe.panel.visible:
		close()
		game.view.wardrobe.close()
		return
	s.field_mouse.cancel()
	pending = -1
	text_size()
	buttons["声音"].text = "声音   关" if c.sound.muted else "声音   开"
	buttons["减少动态"].text = "减少动态   "+("开" if game.Comfort.reduced else "关")
	buttons["强化预警"].text="强化预警   "+("开" if game.Comfort.contrast else "关")
	buttons["小地图"].text="小地图   "+("开" if game.Comfort.minimap else "关")
	system_menu.reveal(s.live_job)

func choose_town(item:Dictionary) -> void:
	close()
	game.view.wardrobe.close()
	s.field_mouse.cancel()
	begin("回城卷轴","回城卷轴    ·    选择地图")
	line("选择后消耗一张，关闭可取消。",Color("c3c9c1"))
	for id in [1,2,3] if s.field_options&2 else [0]:
		var title:String=c.TITLE[s.rescue.TOWNS[id]] if id else "返回当地主城"
		var action:=return_to_town.bind(item,id,s.live_cid,s.live_scene)
		var art:Texture2D=preload("res://ui/return_scroll.gd").city(id) if id else loot.art.portrait(2100030)
		illustrated_option(title,action,art)
		var tile:Button=options[title]
		tile.add_theme_constant_override("icon_max_width",94)
		tile.add_theme_constant_override("h_separation",18)
		tile.alignment=HORIZONTAL_ALIGNMENT_LEFT
		tile.add_theme_font_size_override("font_size",18)
		tile.add_theme_color_override("font_color",[s.Hud.GOLD,Color("ffdc94"),Color("9eedbe"),Color("bec9ff")][id])
		tile.custom_minimum_size.y=67
		tile.tooltip_text=title+"   ·   主城安全区  (48, 28)"
		if id:
			preload("res://ui/return_scroll.gd").style_card(tile,id,game.Comfort.large,(s.field_options&72)==72 and s.sized_bag)
	finish()

func return_to_town(item:Dictionary,id:int,cid:int,scene:int) -> void:
	if mode!="回城卷轴":
		return
	close()
	if s.live_cid==cid and s.live_scene==scene:
		s._use_scroll(item,id)

func toggle_map() -> void:
	if chart.expanded:
		chart.resize_map(false)
		return
	close()
	game.view.wardrobe.close()
	chart.resize_map(true)

func line(text: String,color := Color("ebd9b4")) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color",color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 322
	if game.Comfort.large:
		label.add_theme_font_size_override("font_size",20)
	list.add_child(label)
	return label

func option(title: String,action: Callable,enabled := true) -> void:
	var b := add(list,title,action)
	b.disabled = not enabled
	options[title] = b

func icon_option(title: String,action: Callable,kind: int,enabled := true) -> void:
	var art := AtlasTexture.new()
	art.atlas = loot.art.Plates.get_tex("art/icon/treasures.png")
	art.region = loot.art.REGIONS[kind]
	illustrated_option(title,action,art,enabled)

func sign_option(title: String,action: Callable,key: String) -> void:
	illustrated_option(title,action,s.Hud.Bronze.icon(key))

func illustrated_option(title: String,action: Callable,art: Texture2D,enabled := true) -> void:
	option(title,action,enabled)
	var tile: Button = options[title]
	tile.icon = art
	tile.expand_icon = true
	tile.add_theme_constant_override("icon_max_width",24)
	tile.add_theme_constant_override("h_separation",9)

func begin(name: String,title: String) -> void:
	# Live updates rebuild the rows, including once per second during an escort.
	resume_y = scroll.scroll_vertical if box.visible and mode==name else 0
	clear()
	mode = name
	box.show()
	var banner := HBoxContainer.new()
	banner.add_theme_constant_override("separation",9)
	list.add_child(banner)
	var sign_ := TextureRect.new()
	var symbol := name
	if name=="talk":
		symbol = CONTACT_SIGNS.get(c.bell.choice,"交互")
	sign_.texture = loot.art.portrait(2100030) if name=="回城卷轴" else s.Hud.Bronze.icon(symbol)
	sign_.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sign_.custom_minimum_size = Vector2(24,24)
	sign_.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	banner.add_child(sign_)
	var heading := Label.new()
	heading.add_theme_color_override("font_color",s.Hud.GOLD)
	heading.add_theme_font_size_override("font_size",22 if game.Comfort.large else 18)
	heading.custom_minimum_size.y = 32
	heading.text = title
	banner.add_child(heading)
	list.add_child(HSeparator.new())

func finish() -> void:
	options["关闭"] = close_button
	resize_box()
	resize_box.call_deferred()

func resize_box() -> void:
	scroll.custom_minimum_size = Vector2(464 if game.Comfort.large else 344,minf(467,list.get_combined_minimum_size().y))
	scroll.scroll_vertical = resume_y
	box.reset_size()

func choose_weather(kind: int) -> void:
	game.view.climate.override_weather=kind
	game.view.climate.apply_weather()
	close()
	if game.Comfort.reduced:
		s.field_mouse.notice("减少动态已开启，按 F9 恢复粒子和倒影")

var draft:Array[int]=[]

func combo_menu(change:=0) -> void:
	var f=s.field_mouse
	f.cancel()
	if change==0:
		close()
		draft.assign(f.pattern)
	elif change==-1:
		draft.pop_back()
	elif change==-2:
		draft.clear()
	elif draft.size()<f.CHAIN_LIMIT and f.usable(s.live_job,change):
		draft.append(change)
	begin("连击","技能连击    ·    %d / %d"%[draft.size(),f.CHAIN_LIMIT])
	var names:=PackedStringArray()
	var mana:=0
	for no in draft:
		names.append(f.SKILLS[s.live_job][no-1][0])
		mana+=f.skill_cost[no-1]
	line(" → ".join(names) if draft else "按顺序点击下方技能，可重复添加。",Color("ffda91"))
	line("共需 %d 法力。右键点敌人施放一轮，移动、换目标或 Esc 可中止。"%mana)
	option("保存并启用连击",save_combo.bind(true),not draft.is_empty())
	option("保存并使用单招",save_combo.bind(false))
	for no in range(1,1+f.SKILLS[s.live_job].size()):
		if f.usable(s.live_job,no):
			option("＋  %s    ·    法力 %d"%[f.SKILLS[s.live_job][no-1][0],f.skill_cost[no-1]],combo_menu.bind(no),draft.size()<f.CHAIN_LIMIT)
	option("撤销最后一招",combo_menu.bind(-1),not draft.is_empty())
	option("清空序列",combo_menu.bind(-2),not draft.is_empty())
	finish()

func save_combo(enable_chain:bool) -> void:
	var f=s.field_mouse
	f.pattern.assign(draft)
	f.save_pattern(enable_chain)
	close()
	f.notice("右键连击    ·    %d 招"%draft.size() if f.armed else "右键单招    ·    "+f.skill_name(s.live_job))

func pickup_menu(change := -1) -> void:
	if change>=0:
		pickup.cycle(change==0)
	begin("拾取设置","拾取设置")
	line("只过滤装备。药品、AQUA、材料与已强化物品始终显示。")
	option("地面显示    "+pickup.LABELS[pickup.tier],pickup_menu.bind(0))
	option("自动拾取    "+pickup.AUTO[pickup.automatic],pickup_menu.bind(1))
	line("点击切换并保存。自动拾取只取两格内的可见物品，手动操作优先。")
	line("行囊和暂存都放不下时，腾出位置后会再试一次。")
	line("野外普通掉落",Color("8fe4eb"))
	line("优先 · 首次命中者先拾取。\n同队 · 5 秒后，开战时的队友也能捡。\n公开 · 10 秒后，所有人都能捡。")
	line("AQUA 仅本人可见和拾取。")
	finish()

func weather_menu() -> void:
	begin("天气","天气    ·    仅改变本机画面")
	var climate=game.view.climate
	var names := ["斜雨","飘雪","风吹落叶","萤光","余烬","流雾","","晴朗"]
	line("本区默认    "+names[climate.settings[5]])
	for i in [-1,7,2,5,0,1,3,4]:
		var name_: String="随地图变化" if i<0 else names[i]
		option(name_+("   ✓" if i==climate.override_weather else ""),choose_weather.bind(i))
	line("手动天气保留到关闭游戏。F9 减少动态。")
	finish()

func text_size() -> void:
	game.Region.size_signs(game)
	buttons["大字显示"].text="大字显示   "+("开" if game.Comfort.large else "关")
	for button in buttons.values()+[close_button]:
		if game.Comfort.large:
			button.add_theme_font_size_override("font_size",19)
		else:
			button.remove_theme_font_size_override("font_size")
	hud.queue_redraw()

func sheets_only() -> bool:
	if box.visible or chart.expanded or system_menu.visible or s.focus_stack.is_empty():
		return false
	for panel in s.focus_stack:
		if panel.get_meta("title") not in ["角色","背包"]:
			return false
	return true

func toggle_sheet(title:String) -> void:
	if not sheets_only():
		close()
		game.view.wardrobe.close()
	s.field_mouse.cancel()
	for panel in s.focus_stack:
		if panel.get_meta("title")==title:
			s._close_panel(panel)
			return
	s._push_panel(title)

func messages() -> void:
	begin("信息","任务与信息    ·    消息记录")
	option("返回任务清单",tasks)
	var entries:PackedStringArray=s.log_box.get_parsed_text().strip_edges().split("\n",false)
	if entries.is_empty():
		line("暂无新消息")
	for i in range(entries.size()-1,maxi(-1,entries.size()-21),-1):
		line(entries[i])
	finish()

func menu(title: String) -> void:
	if title=="世界地图":
		close()
		atlas.current=c.map_key
		atlas.player_level=s.live_level
		atlas.move_to_front()
		atlas.show()
		atlas.queue_redraw()
		return
	if title=="小地图":
		game.Comfort.minimap=not game.Comfort.minimap
		game.Comfort.save()
		buttons[title].text="小地图   "+("开" if game.Comfort.minimap else "关")
		return
	if title=="大字显示":
		game.Comfort.large=not game.Comfort.large
		game.Comfort.save()
		text_size()
		return
	if title=="强化预警":
		game.Comfort.toggle(KEY_F8)
		buttons[title].text="强化预警   "+("开" if game.Comfort.contrast else "关")
		return
	if title=="减少动态":
		game.Comfort.toggle(KEY_F9)
		game.view.climate.reduce(game.Comfort.reduced)
		buttons[title].text="减少动态   "+("开" if game.Comfort.reduced else "关")
		return
	if title=="声音":
		c.sound.toggle()
		buttons["声音"].text = "声音   关" if c.sound.muted else "声音   开"
		return
	if title=="继续游戏":
		close()
		return
	if title=="系统":
		open_system()
		return
	if title in ["生命药","法力药"]:
		var index := 1 if title=="生命药" else 2
		if supply[index]>0:
			s._drink(index)
		elif s.starter_supplies:
			menu("任务")
		else:
			s.field_mouse.notice(title+"已用完  ·  去城内药商补给，或拾取普通怪掉落的药品。")
		return
	if mode==title or s._page_open(title):
		close()
		return
	close()
	game.view.wardrobe.close()
	s.field_mouse.cancel()
	match title:
		"天气": weather_menu()
		"拾取设置": pickup_menu()
		"人物装备": game.view.wardrobe.open_or_close()
		"任务": tasks()
		"藏宝图": s.treasure.page(self)
		"目的地": destinations()
		"交互": interact()
		"返回选角": s._on_leave()
		"队伍": party()
		"商店","武器店","装备店":
			s._push_panel("背包")
			s._push_panel(title)
		_: s._push_panel(title)

func party() -> void:
	begin("队伍","同行者")
	var f = s.formation
	f.refresh(s)
	line(s.party_lbl.text.replace("同到狮门 E / 营地 Q","同到狮门或营地，点交互出发"))
	if s.invite_party:
		option("接受邀请",answer_invite.bind(3,s.invite_party,f.invite_revision))
		option("拒绝邀请",answer_invite.bind(4,s.invite_party,f.invite_revision))
		invite_clock()
	elif not s.party_id:
		option("创建队伍",s._on_party)
	else:
		if f.leader==s.live_cid and f.seats()<f.LIMIT:
			for cid in f.candidates:
				option("邀请  "+f.candidates[cid],party_command.bind(2,cid))
		option("离开队伍",s._on_party_leave)
	finish()

func invite_clock() -> void:
	if s.invite_party and s.formation.invite_until and options.has("接受邀请"):
		options["接受邀请"].text = "接受邀请    ·    %d 秒"%s.formation.invite_seconds()

func answer_invite(verb: int,pid: int,rev: int) -> void:
	if pid==s.invite_party and rev==s.formation.invite_revision:
		party_command(verb,0)

func party_command(verb: int,cid: int) -> void:
	s._send_party(verb,cid)
	close()

func contacts() -> Array:
	if c.map_key in ["arcana","sylvan"]:
		return [4,5,6]
	var people: Array=c.bell.choices(c)
	if s.mentor_enabled and c.map_key=="royalia":
		people.append(c.bell.MENTOR)
	return people

func marker(i: int) -> String:
	if i==6 and c.map_key in c.chart.CITIES and s.field_mouse.hunt_ready(s.live_job):
		return "✓ "
	if c.map_key not in ["royalia","grassland"] or not c.bell.ready:
		return ""
	var b = c.bell
	var action: int = b.talk(c,i)[2]
	if action in [16,17,24]:
		return "！"
	if action in [18,19,20,21,25,26,27,28]:
		return "✓ "
	return ""

var tower_pending := 0
var tower_until := 0

func tower_go(verb := 10) -> void:
	close()
	if c.map_key!="tower":
		return
	if verb==11:
		tower_pending = 0
		s._server_interact(verb)
		return
	if c.tower_floor and c.tower_ready and c.tower_seal>=c.tower_data().points.size() and c.tower_foes>0:
		var closest := Vector2i(-1,-1)
		for m in c.mobs:
			var at := Vector2i(m.x,m.y)
			if closest.x<0 or at.distance_squared_to(c.here)<closest.distance_squared_to(c.here):
				closest = at
		if closest.x>=0:
			game.go(closest)
		else:
			s.field_mouse.notice("下一波敌人即将到来")
		return
	game.go(c.tower_goal())
	tower_pending = verb
	tower_until = Time.get_ticks_msec()+60000

func task_state() -> Array:
	var f = s.field_mouse
	var escort := maxi(0,ceili((c.bell.escort_until-Time.get_ticks_msec())/1000.0))
	var zone: int = c.journal.zone(c)
	return [c.map_key,c.maze_floor,c.maze_state,c.noa,c.at_altar(),hash(c.portals),c.bell.ready,c.bell.rev,c.road_flags,escort,c.journal.rev,zone,
		c.journal.near(c,zone),c._player_safe(),s.live_level,f.beasts,f.fangs,f.books,f.learned,f.honours,
		s.commission_map,s.rescue.rev,s.rescue.near(s),s.treasure.rev,s.treasure.near(s),book_delivery(),s.starter_supplies,
		c.tower_floor,c.tower_label() if c.map_key=="tower" else ""]

func portal(at: Vector2i) -> void:
	close()
	s.field_mouse.start(s,"portal",0,at)

func speak_noa() -> void:
	close()
	s.talk_noa()

func maze_options() -> bool:
	if c.temple:
		line("锁潮神殿    ·    九头蛇  Lv.%d"%c.maze_level,s.Hud.GOLD)
		line("两根石柱间，锁链缠住了 Noa Titan。")
		if not c.noa:
			line("击败守卫，获得祝福。毒潮锁定九格，立刻向外移动两格。半血后蓄力加快。")
			option("前往九头蛇巢穴",travel.bind(c.HYDRA))
		elif c.noa==2:
			line("你已转为无职。经验与熟练度按一成获得。")
		elif s.live_job==90:
			line("已获祝福，英灵保留自身职业。")
		else:
			line("你已获得祝福。可在囚台转为无职，也可日后再来。",s.Hud.GOLD)
		if c.at_altar():
			option("与 Noa Titan 交谈",speak_noa)
		else:
			option("前往囚台    抵达后按 E",travel.bind(c.MAZE_GOAL))
		option("返回海底",interact_verb.bind(14))
		finish()
		return true
	if c.maze_floor:
		line(c.title()+"    Lv.%d"%c.maze_level,s.Hud.GOLD)
		if c.maze_state in [0,3]:
			line("击败阶层首领才能继续前进。" if not c.maze_state else "击败迷宫之主，所有人将返回野外。")
			option("前往首领所在区域",travel.bind(c.MAZE_GOAL))
		else:
			option(c.portals[c.MAZE_GOAL],portal.bind(c.MAZE_GOAL))
		option("返回野外",interact_verb.bind(14))
		finish()
		return true
	for at in c.portals:
		option("%s    (%d, %d)"%[c.portals[at],at.x,at.y],portal.bind(at))
	for row in s.cells:
		if row.tpl==s.Satchel.FIELD_CHART and row.dig_map==c.map_key:
			sign_option("藏宝点    (%d, %d)   抵达后右击图纸"%[row.dig_site.x,row.dig_site.y],travel.bind(row.dig_site),"藏宝图")
	return false

func book_delivery() -> String:
	# MSG_BEGIN clears cells while the next inventory is still in flight.
	# Use the last complete layout, including gaps between multi-cell items.
	if book_room:
		return ""
	if s.sized_bag:
		if s.locker_total>=48:
			return "暂存已满，请先在行囊中腾出纵向相邻的两格再领书。"
		return "行囊缺少纵向相邻的两格，书将放入背包 → 暂存，无需取回。"
	if s.locker_total>=48:
		return "行囊和暂存已满，请先腾出一格再领书。"
	return "行囊已满，书将放入背包 → 暂存，无需取回。"

func book_note() -> void:
	var notice:=book_delivery()
	if not notice.is_empty():
		line(notice,s.Hud.GOLD)

func hunt_route() -> void:
	var f = s.field_mouse
	line("领取第二技能书    ·    "+f.SKILLS[s.live_job][1][0],s.Hud.GOLD)
	line("猎证已齐，领书后从 Lv.10 起可绑定右键。")
	book_note()
	if c.map_key in c.chart.CITIES:
		icon_option("前往委托看板",visit.bind(6),3)
		return
	var legs: Array = []
	for town in c.chart.CITIES:
		var path := Itinerary.route(c,town)
		if not path.is_empty() and (legs.is_empty() or path.size()<legs.size()):
			legs=path
	if legs.is_empty():
		option("查看目的地",menu.bind("目的地"))
		return
	var board := ["猎证",legs.back().area,6,"前往委托看板"]
	line("委托看板    ·    "+c.TITLE[board[1]])
	icon_option("交猎证    "+Itinerary.summary(c,board,legs),travel.bind(legs[0].at),3)

func practice_option() -> void:
	var prey: String=chart.starter()
	if not prey.is_empty():
		var label: String="北门出城" if c.map_key in c.chart.CITIES else "前往猎场"
		sign_option(label+"  ·  Lv.1 "+prey,travel_practice,"讨伐")

func travel_practice() -> void:
	if chart.starter().is_empty():
		return
	if c.map_key in c.chart.CITIES:
		travel(c.chart.LION_EXIT)
	else:
		travel(Itinerary.TRAINING_CELL)
		s.field_mouse.notice("抵达后左键点一只"+chart.starter()+"，持续普攻至击杀。")

func starter_option() -> void:
	if s.starter_supplies:
		icon_option("领取补给   小红药 ×5   小蓝药 ×3",interact_verb.bind(16),1)
		line("每个角色限领一次，药品绑定。",s.Hud.GOLD)

func profession_options() -> void:
	var f = s.field_mouse
	var job: Array = s.Pages.profession_task(s)
	line(job[0],s.Hud.GOLD)
	line(job[1])
	practice_option()
	if s.live_job==90 or (f.books&63)==63:
		option("查看技能",menu.bind("技能"))
	elif not f.books&2 and c.map_key in c.chart.CITIES:
		icon_option("前往委托看板",visit.bind(6),3)
	elif f.books&2 and not f.books&4 and c.map_key=="grassland":
		icon_option("前往狼谷路口",travel.bind(Vector2i(240,32)),3)
	elif f.books&4 and not f.books&8 and c.map_key=="royalia":
		icon_option("前往委托看板",visit.bind(6),3)
	else:
		option("查看目的地",menu.bind("目的地"))

func tasks() -> void:
	shown_tasks = task_state()
	begin("任务","任务清单    ·    Z")
	option("查看消息记录",messages)
	starter_option()
	if maze_options():
		return
	if c.map_key=="tower" and c.open_delphi:
		line("德尔斐高塔    ·    Lv.85–120",s.Hud.GOLD)
		line("西侧断桥到东侧熔炉可自由狩猎。精英掉落谐音碎片，塔心魔像掉落卫队图样。")
	elif c.map_key=="tower":
		line("德尔斐高塔    "+("第 %d 层"%c.tower_floor if c.tower_floor else "营地"),s.Hud.GOLD)
		sign_option(c.tower_label(),tower_go,"高塔")
		if c.tower_floor:
			option("撤回营地",tower_go.bind(11))
			finish()
			return
		list.add_child(HSeparator.new())
	var f = s.field_mouse
	var ready: bool = f.hunt_ready(s.live_job)
	# Keep local objectives above the route to a different starting town.
	var local_hunt: bool = c.map_key in ["arcana","sylvan"] and s.live_job!=90 and not f.books&2
	if ready:
		hunt_route()
		list.add_child(HSeparator.new())
	elif local_hunt:
		profession_options()
		list.add_child(HSeparator.new())
	if c.bell.ready:
		var goal := Itinerary.task(c)
		var legs := Itinerary.route(c,goal[1])
		line("驿路    "+goal[0],s.Hud.GOLD)
		if c.map_key==goal[1]:
			sign_option(goal[3],visit.bind(goal[2]),"交互")
		elif not legs.is_empty():
			line("目的地    "+c.TITLE[goal[1]]+"  ·  "+goal[3])
			sign_option(Itinerary.summary(c,goal,legs),travel.bind(legs[0].at),"目的地")
		else:
			option("查看本地出口",menu.bind("目的地"))
		list.add_child(HSeparator.new())
	if not ready and not local_hunt:
		profession_options()
	Expedition.add_goals(self)
	if not s.commission_map.is_empty():
		s.rescue.tasks(self)
		s.treasure.tasks(self)
	list.add_child(HSeparator.new())
	line("区域调查",s.Hud.GOLD)
	line(s.Pages.investigations(c.journal))
	var zone: int = c.journal.zone(c)
	if zone>=0 and not c.journal.sites&(1<<zone):
		if c.journal.near(c,zone):
			sign_option("调查   "+c.journal.SIGNS[zone],journal_action.bind(10),"调查")
		else:
			sign_option("前往   "+c.journal.SIGNS[zone],travel.bind(c.journal.POINTS[zone]),"调查")
	if c.journal.pending:
		icon_option("副本待领   小生命药 ×%d"%c.journal.pending,journal_action.bind(9),1,c._player_safe())
		if not c._player_safe():
			line("回到城内或营地领取，背包满时保留。")
	finish()

func destinations() -> void:
	begin("目的地",c.title()+"    ·    自动寻路")
	if maze_options():
		return
	if s.field_options&8 and c.map_key in c.chart.CITIES:
		if s.field_options&64 and s.sized_bag:
			option(game.coach.TITLES[c.map_key],game.coach.visit_service.bind(self))
		option("驿站马车   ·   选图出发",game.coach.visit.bind(self))
	if c.map_key=="tower" and c.open_delphi:
		option("断桥   ·   Lv.87",travel.bind(Vector2i(20,27)))
		option("石卫遗迹   ·   Lv.102",travel.bind(Vector2i(49,46)))
		option("塔心魔像   ·   Lv.116",travel.bind(Vector2i(75,43)))
	elif c.map_key=="tower":
		option(c.tower_label(),tower_go)
		if c.tower_floor:
			line("按顺序激活机关并清除敌人。第 3、6、9 层出口记录进度。")
			option("撤回德尔斐营地",tower_go.bind(11))
			finish()
			return
		line("建议 Lv.87 起。通关每三层获得谐音碎片，塔心奖励卫队图样。")
		if c.tower_checkpoint>1:
			option("从第 %d 层继续"%c.tower_checkpoint,tower_go.bind(12))
	practice_option()
	var turn:=Itinerary.wasteland_turn(c,s)
	if turn==Itinerary.LAVA_TURN:
		line("绕开战犬约多跑 8 秒，到点后再选熔岩区西营。",s.Hud.GOLD)
		sign_option("先绕开战犬    (38, 30)",travel_turn.bind(turn),"目的地")
	elif turn==Itinerary.PRISON_TURN:
		line("避开混沌领主约多跑 27 秒，沿途仍有怪。",s.Hud.GOLD)
		line("到点再从地图选东营，或从目的地选地下监牢西营。")
		sign_option("先绕开混沌领主    (272, 96)",travel_turn.bind(turn),"目的地")
	var stops:=Itinerary.training_stops(c,s)
	if not stops.is_empty():
		if Itinerary.GUARDIAN_WAIT in stops.values():
			line("第六招 · 在西侧等守卫，上下走一格躲陨石。",s.Hud.GOLD)
			line("小心海将，向东追击或有人引怪时可能遭遇。")
		elif Itinerary.HOUNDS_WAIT in stops.values():
			line("备好生命药，从西营跑去等 147 级战犬。",s.Hud.GOLD)
		elif Itinerary.LAVA_WAIT in stops.values():
			line("补满血，备好大生命药，再去等 155 级焰犬。",s.Hud.GOLD)
		elif Itinerary.PRISON_WAIT in stops.values():
			line("带好生命药，等 165 级狱卒。攒钱可回熔岩区。",s.Hud.GOLD)
		elif Itinerary.CITADEL_WAIT in stops.values():
			line("补满血，从西营出发等 180 级盾卫。",s.Hud.GOLD)
		elif Itinerary.THRONE_WAIT in stops.values():
			line("补满血，从西营出发等 195 级黑卫。",s.Hud.GOLD)
		else:
			line("本区练级    到达后左键点怪",s.Hud.GOLD)
		for title in stops:
			var at: Vector2i=stops[title]
			sign_option("%s    (%d, %d)"%[title,at.x,at.y],travel_training.bind(title,at),"讨伐")
	if c.map_key==Expedition.OUTPOST_MAP:
		if Itinerary.needs_outpost(c,s):
			line("击败破门兽取得凭证，80 级可用第五招。",s.Hud.GOLD)
		sign_option("哨所 · 破门兽",travel_hunt.bind(Expedition.OUTPOST),"讨伐")
	for boss in c.encounters.bosses:
		if c._on_map(boss.zone):
			sign_option("首领   "+boss.name+"   Lv."+str(int(boss.level)),travel_hunt.bind(Vector2i(boss.x,boss.y)),"讨伐")
	if c.bell.ready:
		var goal: Array = Itinerary.task(c)
		var legs: Array = Itinerary.route(c,goal[1])
		if not legs.is_empty():
			var names := PackedStringArray()
			for step in legs:
				names.append(step.title)
			line(goal[0]+"    "+ " → ".join(names))
			sign_option("走向第一处出口",travel.bind(legs[0].at),"目的地")
	if c.journal.pending:
		icon_option("副本待领   小生命药 ×%d"%c.journal.pending,journal_action.bind(9),1,c._player_safe())
		if not c._player_safe():
			line("回到城内或营地领取，背包满时保留。")
	var zone: int = c.journal.zone(c)
	if zone>=0:
		var near: bool = c.journal.near(c,zone)
		sign_option(("调查   " if near else "前往   ")+c.journal.SIGNS[zone]+("   已查" if c.journal.sites&(1<<zone) else ""),journal_action.bind(10) if near else travel.bind(c.journal.POINTS[zone]),"调查")
	for at in c.chart.EXITS[c.map_key]:
		option("前往  "+c.chart.EXITS[c.map_key][at],travel.bind(at))
	if c.map_key in c.chart.CITIES:
		sign_option("仓库   个人与共享",visit_vault,"仓库")
	for i in contacts():
		sign_option(marker(i)+c.bell.JOBS[i]+"   "+c.bell.contact_name(c.map_key,i),visit.bind(i),CONTACT_SIGNS.get(i,"交互"))
	if c.map_key in ["greenmarch","shadowmoor"]:
		option("北部猎场   Lv.12 – 20",travel.bind(Vector2i(54,42)))
	if c.map_key=="grassland" and s.live_job!=90 and s.field_mouse.books&2 and not (s.field_mouse.books&4):
		option("狼谷路口   到达后点交互领第三本",travel.bind(Vector2i(240,32)))
	if c.map_key not in c.chart.CITIES:
		if c.h==128:
			var base := Vector2i(floori(c.here.x/192.0)*192,0)
			for pt in [Vector2i(24,95),Vector2i(167,95),Vector2i(119,32)]:
				var heading: String="东路" if pt.y==32 else ("西北" if pt.x==24 else "东北")
				option("本区"+heading+"猎场    (%d, %d)"%[base.x+pt.x,pt.y],travel.bind(base+pt))
		for x in range(0,c.w,192):
			option("前往  "+c.chart.ZONES[c.chart.SLOTS[c.map_key][x/192]]+" 西营",travel.bind(Vector2i(x+8,32)))
	finish()

func visit_vault() -> void:
	close()
	game.view.wardrobe.close()
	s._visit_vault()

func travel_hunt(spawn: Vector2i) -> void:
	var at := Expedition.approach(spawn)
	travel(at)
	s.field_mouse.notice("前往刷新点西侧 4 格等候  (%d, %d)"%[at.x,at.y])

func travel_turn(at: Vector2i) -> void:
	if Itinerary.wasteland_turn(c,s)==at:
		travel(at)
	elif mode=="目的地":
		destinations()

func travel_training(title: String,at: Vector2i) -> void:
	# The player may cross a zone seam or gain a level with this page open.
	if Itinerary.training_stops(c,s).get(title)!=at:
		if mode=="目的地":
			destinations()
		return
	travel(at)

func travel(at: Vector2i) -> void:
	close()
	game.go(at)

func walk_to(at: Vector2i) -> void:
	close()
	game.go(at,0,true)

func visit(index: int) -> void:
	close()
	game.view.wardrobe.close()
	s.field_mouse.cancel()
	pending = index
	target_map = c.map_key
	deadline = Time.get_ticks_msec()+90000
	var at: Vector2i = c.bell.at(index)
	if s._cheb(c.here,at)>2 or s.floor_id!=0:
		s._server_move(c.approach(at))
	tick()

func journal_action(action: int) -> void:
	if action==9 and (not c._player_safe() or not c.journal.pending):
		return
	if action==10 and not c.journal.near(c,c.journal.zone(c)):
		return
	close()
	c.journal.send(s,action)

func camp_actions() -> void:
	icon_option("下西井",interact_verb.bind(6),4)
	icon_option("旧水道",interact_verb.bind(8),9,c.bell.unlocked(c))
	if c.journal.pending:
		icon_option("副本待领   小生命药 ×%d"%c.journal.pending,journal_action.bind(9),1)

func interact() -> void:
	if c.at_altar():
		speak_noa()
		return
	if c.use_portal(s):
		return
	if c.maze_floor:
		tasks()
		return
	if s.rescue.interact(self) or s.treasure.interact(self):
		return
	if game.coach.near_service(s):
		game.coach.visit_service(self)
		return
	if game.coach.near(s):
		game.coach.visit(self)
		return
	if c.tower_floor or (c.map_key=="tower" and not c.open_delphi and s._cheb(c.here,c.tower_goal())<=2):
		tower_go()
		return
	if c.journal.near(c,c.journal.zone(c)):
		journal_action(10)
		return
	if s._at_vault():
		visit_vault()
		return
	for at in c.chart.EXITS[c.map_key]:
		if s._cheb(c.here,at)<=2:
			travel(at)
			return
	for i in contacts():
		if s._cheb(c.here,c.bell.at(i))<=2:
			visit(i)
			return
	if c.map_key=="grassland" and s._cheb(c.here,Vector2i(240,32))<=2:
		begin("交互","狼谷路口")
		if s.live_job==90:
			line("英灵随等级恢复剑技")
		elif s.field_mouse.books&4:
			line("已领取第三技能书")
		elif s.field_mouse.books&2:
			option("领取第三技能书",interact_verb.bind(1))
			book_note()
		else:
			line("先在主城看板提交猎证。")
		finish()
	elif c._player_safe() and c.map_key in ["grassland","cave"]:
		begin("交互","营地")
		camp_actions()
		option("调查",interact_verb.bind(1))
		finish()
	else:
		s._server_interact()

func interact_verb(verb: int) -> void:
	close()
	s._server_interact(verb)

func claim() -> void:
	close()
	s._claim_hunt()

func dialogue_state() -> String:
	var b = c.bell
	var state := [b.rev,b.message,s.field_mouse.books]
	if b.choice==4:
		state.append(s.starter_supplies)
	if b.choice==6:
		state.append_array([s.commission_map,s.rescue.rev,s.treasure.rev,book_delivery()])
	return str(state)

func dew_offer() -> void:
	menu("商店")
	s._server_price(1,2000050,"逆衡露水")

func speak(i: int) -> void:
	var b = c.bell
	b.choice = i
	b.opened = true
	b.last_map = c.map_key
	begin("talk",b.JOBS[i]+"    "+b.contact_name(c.map_key,i))
	if b.CITY_TRADERS.get(c.map_key,{}).has(i):
		line(b.CITY_TRADERS[c.map_key][i][1])
	if c.map_key in ["royalia","grassland"]:
		var speech: Array = b.talk(c)
		line(speech[0]+"\n"+speech[1])
		if speech[2]>0:
			icon_option(speech[3],submit.bind(speech[2]),1 if speech[2]==22 else 0)
		if i==4 and b.bronze>0:
			icon_option("买法力药    1 铜片",submit.bind(23),2)
		if i==1:
			sign_option("守卫粮车",interact_verb.bind(2),"营救")
	if i in [4,5]:
		var page := "商店" if i==4 else "修理"
		if i==5:
			sign_option("武器店",menu.bind("武器店"),"修理")
			sign_option("装备店",menu.bind("装备店"),"人物装备")
			sign_option(page,menu.bind(page),page)
		else:
			icon_option("道具店",menu.bind(page),1)
	if i==4:
		starter_option()
	if s.mentor_enabled and c.map_key=="royalia":
		if i==b.MENTOR:
			sign_option("属性重配",menu.bind("属性重配"),"角色")
			sign_option("前往药商 · 逆衡露水",visit.bind(4),"商店")
		elif i==4:
			sign_option("逆衡露水 · 50,000 AQUA",dew_offer,"商店")
			sign_option("前往导师 · 属性重配",visit.bind(b.MENTOR),"角色")
	if i==5 and c.map_key=="sylvan":
		icon_option("精灵符文合成",menu.bind("精灵符文"),9)
	if i==5 and c.map_key=="royalia" and s.feather_enabled:
		sign_option("林羽披风",menu.bind("林羽披风"),"林羽披风")
	if i==5 and c.map_key=="royalia" and s.guard_enabled and s.live_job!=90:
		sign_option("卫队锻造",menu.bind("卫队锻造"),"卫队锻造")
	if i==5 and c.map_key=="royalia" and s.harmony_enabled:
		sign_option("创造宝石合成",menu.bind("创造宝石合成"),"创造宝石合成")
	if i==5 and c.map_key=="royalia" and s.guard_exchange_enabled:
		sign_option("图样换碎片",menu.bind("图样换碎片"),"图样换碎片")
	if i==5 and c.map_key=="royalia" and s.pattern_enabled:
		sign_option("纹片配方",menu.bind("纹片配方"),"纹片配方")
	if i==5 and c.map_key=="royalia" and b.ready:
		sign_option("嵌件工坊",workshop.bind(-1),"工坊")
	if i==10 and c._player_safe():
		camp_actions()
	if i==6:
		line("猎证    魔兽 %d / 10     兽牙 %d / 5"%[mini(s.field_mouse.beasts,10),s.field_mouse.fangs])
		if s.live_job==90:
			line("英灵随等级恢复剑技")
		elif s.field_mouse.books&2:
			line("已领取第二技能书")
			if c.map_key=="royalia" and s.field_mouse.books&4 and not (s.field_mouse.books&8):
				option("查看看板 · 通关后领取西井书",interact_verb.bind(1))
				book_note()
		else:
			var ready: bool=s.field_mouse.hunt_ready(s.live_job)
			icon_option("提交猎证，领取第二技能书",claim,3,ready)
			if ready:
				book_note()
		if not s.commission_map.is_empty():
			s.rescue.board(self)
			s.treasure.board(self)
	if not b.message.is_empty() and Time.get_ticks_msec()<b.expires:
		line(b.message)
	spoken = dialogue_state()
	finish()

func workshop(recipe: int) -> void:
	var b = c.bell
	if not b.opened or b.choice!=5 or c.map_key!="royalia" or not b.near(c):
		close()
		return
	var book = load("res://ui/workshop.gd")
	b.workshop = true
	if recipe>=0:
		b.recipe = recipe
		b.message = ""
	begin("工坊","墨隆的工坊      ·      铜片 ×%d"%b.bronze)
	line("嵌件槽    "+book.NAMES[b.socket]+"    ·    仅狮门和西井生效")
	for i in 3:
		var status := "%d 铜片"%(i+2)
		if b.forged&(1<<i):
			status = "精炼" if b.tempered&(1<<i) else "已锻造"
		if b.socket==i+1:
			status += "  已装备"
		icon_option(("◆ " if b.recipe==i else "")+book.NAMES[i+1]+"      "+status,workshop.bind(i),[4,9,11][i])
	var idx: int = b.recipe
	var effect: String = [book.DETAILS[clampi(s.live_job,1,3)] if s.live_job!=90 else "职业进攻嵌件", "战技冷却缩短 1.5 / 2.5 秒","首次致命伤保留 1 生命"][idx]
	line(effect+"\n"+["步速 −2","主攻底伤 −3","主攻底伤 −4 / −2"][idx]+"    ·    普通 / 精炼")
	if not b.forged&(1<<idx):
		var need: int = idx+2
		if b.bronze<need:
			line("还差 %d 铜片，可调查路标或击败首领。"%(need-b.bronze))
		icon_option("锻造并装备   %d 铜片"%need,submit.bind(30+idx),0,b.bronze>=need)
	else:
		if b.socket!=idx+1:
			option("免费换装",submit.bind(33+idx))
		if not b.tempered&(1<<idx):
			var unlocked: bool = b.steps&(b.AXLE|b.REPORT|b.SCOUT)!=0
			if not unlocked:
				line("修好车轴、写证词或护送斥候可解锁精炼。")
			icon_option("精炼   3 铜片",submit.bind(36+idx),0,unlocked and b.bronze>=3)
	if b.socket:
		option("卸下嵌件",submit.bind(39))
	if not b.message.is_empty() and Time.get_ticks_msec()<b.expires:
		line(b.message)
	spoken = dialogue_state()
	finish()

func submit(action: int) -> void:
	if not c.bell.near(c) or not c.bell.opened:
		close()
		return
	c.bell.send(s,action)
	for title in options:
		if title!="关闭":
			options[title].disabled = true

func tick() -> void:
	s.rescue.tick(self)
	if tower_pending:
		if c.map_key!="tower" or Time.get_ticks_msec()>tower_until or s.hp<=0:
			tower_pending = 0
		elif c.here==c.tower_goal():
			s._server_interact(tower_pending)
			tower_pending = 0
	var side_open: bool = atlas.visible or system_menu.visible or box.visible or not s.focus_stack.is_empty() or game.view.wardrobe.panel.visible
	game.view.wardrobe.toggle.visible = game.view.wardrobe.panel.visible
	chart.visible = not side_open and (chart.expanded or game.Comfort.minimap)
	if chart.visible:
		chart.refresh()
	hud.tick()
	buttons["任务"].text = "任务 · 待领 ×%d"%c.journal.pending if c.journal.pending else "任务    J"
	if mode=="藏宝图" and shown_tasks!=task_state():
		s.treasure.page(self)
	if mode=="任务" and shown_tasks!=task_state():
		tasks()
	elif mode=="任务" and is_instance_valid(respawn_label):
		var status:=Expedition.status_lines(c)
		if status!=respawn_label.text:
			respawn_label.text=status
	var receipt: String = str([c.journal.rev,c.journal.pending,c.journal.sites])
	if receipt!=last_journal:
		if not last_journal.is_empty() and c.journal.message!="":
			s.field_mouse.notice(c.journal.message)
		last_journal = receipt
	if s.camp_returns!=last_return:
		last_return = s.camp_returns
		pending = -1
		close()
	buttons["队伍"].text = "入队邀请" if s.invite_party else ("队伍 · %d"%s.formation.members.size() if s.party_id else "队伍")
	if mode=="队伍":
		var sig := str([s.party_id,s.invite_party,s.formation.invite_revision,s.formation.members,s.formation.candidates,s.formation.vitals,s.formation.away,s.formation.seats()])
		if sig!=hint:
			hint = sig
			party()
		else:
			invite_clock()
	if pending>=0:
		if c.map_key!=target_map or s.hp<=0 or Time.get_ticks_msec()>deadline:
			pending = -1
		elif s._cheb(c.here,c.bell.at(pending))<=2 and s.floor_id==0:
			var i := pending
			pending = -1
			s._server_move(c.here,false,true,true,true)
			c.bell.message = ""
			speak(i)
	if mode in ["talk","工坊"]:
		if not c.bell.near(c) or s.hp<=0:
			close()
		elif spoken!=dialogue_state():
			if mode=="工坊":
				workshop(-1)
			else:
				speak(c.bell.choice)

func pick(point: Vector2) -> bool:
	var ground = game.view.grid.terrain if c.map_key=="royalia" else game.field_ground
	for cell: Vector2i in c.portals:
		if game.view.hit_object(point,ground.world(Vector2(cell)+Vector2(.5,.5)),2.5,.88):
			portal(cell)
			return true
	if c.map_key=="tower" and not c.open_delphi:
		if game.view.hit_object(point,ground.world(Vector2(c.tower_goal())+Vector2(.5,.5)),2.2,.68):
			tower_go()
			return true
		if c.tower_floor:
			return false
	if c.map_key in c.chart.CITIES:
		var chest: Vector3 = ground.world(Vector2(s.Satchel.COUNTER)+Vector2(.5,.5))
		if game.view.hit_object(point,chest,1.8,.7):
			visit_vault()
			return true
	var destination: Vector2i=game.Region.destination_at(game.exits,game.view.camera,point)
	if c.chart.EXITS[c.map_key].has(destination):
		travel(destination)
		return true
	for at in c.chart.EXITS[c.map_key]:
		var pos: Vector3 = ground.world(Vector2(at)+Vector2(.5,.5))
		var top := 4.2 if at.y==57 else 1.65
		if game.view.hit_object(point,pos,top,.63):
			travel(at)
			return true
	for i in contacts():
		var pos: Vector3 = ground.world(Vector2(c.bell.at(i))+Vector2(.5,.5))
		if game.view.hit_object(point,pos,2.45,.4):
			visit(i)
			return true
	return false
