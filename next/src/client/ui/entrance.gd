extends Control
## One modal surface owns input before entering the world. Network state lives in shell.
const RoleArt = preload("res://ui/role_art.gd")
const Art = preload("res://field_art.gd")
const Journey = preload("res://view/journey_art.gd")
const Comfort = preload("res://ui/comfort.gd")
const InputRules = preload("res://input_arbiter.gd")
const Hud = preload("res://ui/field_hud.gd")
const HERO := 90
const LEGENDS:=RoleArt.LEGENDS
const BASE:={90:90,91:2,92:4,93:4}
const NOTES:={90:["诺文.长剑  ·  亡灵一闪","无视防御  ·  冷却 60 秒"],91:["冰光鹰  ·  范围攻击并治疗","冰系、光系魔法效果 +50%"],92:["水系伤害与治疗 ×2  ·  水伤减半","克制不死系  ·  幸运减半  ·  三秒复活"],93:["幸运 ×2  ·  金币 ×2","普通战利品双份"]}
const JOBS := {11:"女剑士", 1:"男圣骑士", 2:"男法师", 4:"女神官", 3:"女精灵", 5:"男刺客", HERO:"拉丝媞雅拉",91:"史黛拉·霍华德",92:"阿库娅",93:"厄里斯"}
const ROLES := {11:"剑术  ·  旋风横扫", 1:"剑盾  ·  正面强攻", 2:"巫术  ·  火焰与雷霆", 3:"长弓  ·  箭雨齐射", 4:"弦月  ·  祝福与庇护", 5:"弯刃  ·  连击终结", HERO:"魔剑士",91:"冰光法师",92:"元素祭祀",93:"幸运祭司"}
const GOLD := Color("f6d699")
const PALE := Color("f4efe2")
const DIM := Color("a7bec9")
const EDGE := Color("a68c60")
const INK := Color("091522")
const X := 845
const W := 342
enum Page { LOGIN, REGISTER, ROSTER, CREATE }
var page := Page.LOGIN
var shell
var confirm: LineEdit
var primary: Button
var secondary: Button
var switch_account: Button
var classic_pack: Button
var sized_pack: Button
var sized_choice:=false
var hint := Label.new()
var cards := {}
var keys := PackedStringArray()
var elapsed := 0.0
var title_font := SystemFont.new()
var shade := GradientTexture2D.new()
var sky := TextureRect.new()
# The standalone flat client does not ship the 3D atlas script.
var atlas: Control
var wind := ShaderMaterial.new()


func setup(s) -> void:
	shell = s
	size = Vector2(1280,720)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sky.texture = Art.Plates.get_tex("art/ui/world-parchment.png" if atlas else "art/entrance/mycenae.png")
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.size = Vector2(1304,734)
	sky.mouse_filter = MOUSE_FILTER_IGNORE
	sky.show_behind_parent = true
	wind.shader = preload("res://view/entrance_wind.gdshader")
	if atlas:
		sky.modulate=Color("464347")
		sky.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	else:
		sky.material = wind
	add_child(sky)
	if atlas:
		add_child(atlas)
		atlas.mouse_filter=MOUSE_FILTER_IGNORE
		atlas.scale=Vector2.ONE*.58125
		atlas.position=Vector2(34,156)
	visibility_changed.connect(_update_wind)
	_update_wind()
	title_font.font_names = PackedStringArray(["STKaiti","KaiTi","Noto Serif CJK SC","SimSun","Microsoft YaHei"])
	title_font.font_weight = 700
	shade.gradient = Gradient.new()
	shade.gradient.offsets = PackedFloat32Array([0.0,0.42,0.73,1.0])
	shade.gradient.colors = PackedColorArray([Color(INK,0.02),Color(INK,0.08),Color(INK,0.56),Color(INK,0.95)])
	shade.fill_from = Vector2.ZERO
	shade.fill_to = Vector2.DOWN
	s.host_edit = _entry("服务器地址")
	s.host_edit.text = s.DEFAULT_SERVER
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--server="):
			s.host_edit.text = arg.trim_prefix("--server=")
	s.login_edit = _entry("2 至 16 位字母或数字")
	s.pass_edit = _entry("输入口令",true)
	confirm = _entry("再次输入口令",true)
	s.name_edit = _entry("输入角色名，最多 16 个字")
	s.host_edit.text_submitted.connect(func(_t): s.login_edit.grab_focus())
	s.login_edit.text_submitted.connect(func(_t): s.pass_edit.grab_focus())
	s.pass_edit.text_submitted.connect(func(_t):
		if page==Page.REGISTER:
			confirm.grab_focus()
		else:
			submit())
	confirm.text_submitted.connect(func(_t): submit())
	s.name_edit.text_submitted.connect(func(_t): primary.grab_focus())
	s.job_pick = OptionButton.new()
	s.job_pick.hide()
	add_child(s.job_pick)
	for id in JOBS:
		var card := _button(JOBS[id]+"      "+ROLES[id],_choose.bind(id))
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.add_theme_font_size_override("font_size",16)
		card.add_theme_constant_override("h_separation",12)
		card.add_theme_constant_override("icon_max_width",28)
		card.icon = RoleArt.portrait(id,true)
		if card.icon:
			card.expand_icon = true
		else:
			card.icon = Art.pose(Art.identity(BASE.get(id,id)),"idle",Vector2i.ZERO)
		cards[id] = card
		if not LEGENDS.has(id):
			s.job_pick.add_item(JOBS[id],id)
	s.roster_list = ItemList.new()
	add_child(s.roster_list)
	s.roster_list.position = Vector2(X,194)
	s.roster_list.size = Vector2(W,280)
	s.roster_list.item_activated.connect(func(_idx): submit())
	s.roster_list.item_selected.connect(func(_idx): queue_redraw())
	s.roster_list.add_theme_constant_override("v_separation",10)
	s.roster_list.add_theme_constant_override("h_separation",8)
	s.roster_list.add_theme_font_size_override("font_size",16)
	s.roster_list.add_theme_color_override("font_color",PALE)
	s.roster_list.add_theme_color_override("font_selected_color",GOLD)
	s.roster_list.add_theme_stylebox_override("panel",Hud.button_style(INK,Color("364956")))
	for state in ["selected","selected_focus","hovered"]:
		s.roster_list.add_theme_stylebox_override(state,Hud.button_style(Color("244353"),EDGE))
	primary = _button("",submit,true)
	secondary = _button("",back)
	switch_account = _button("切换账号",_logout)
	classic_pack=_button("行囊  ·  48 单格",choose_pack.bind(false))
	sized_pack=_button("行囊  ·  10×8 多格",choose_pack.bind(true))
	for button in [classic_pack,sized_pack]:
		button.add_theme_font_size_override("font_size",15)
		button.toggle_mode=true
		button.add_theme_stylebox_override("pressed",Hud.button_style(Color("28545a"),GOLD))
		button.add_theme_color_override("font_pressed_color",GOLD)
	classic_pack.tooltip_text="旧版终端兼容模式，每叠物品占一格。"
	sized_pack.tooltip_text="物品按尺寸占格，可拖动整理。创建后不能切换。\n首次启用将升级世界存档，旧版服务端无法读取。"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size",15)
	hint.add_theme_color_override("font_color",Color("ffcc95"))
	hint.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(hint)
	go(Page.LOGIN)


func _entry(placeholder: String, secret := false) -> LineEdit:
	var edit := LineEdit.new()
	edit.secret = secret
	edit.placeholder_text = placeholder
	edit.add_theme_font_size_override("font_size",17)
	edit.add_theme_color_override("font_color",PALE)
	edit.add_theme_color_override("font_placeholder_color",Color("8da0ac"))
	for state in ["normal","focus"]:
		var box := Hud.button_style(INK,GOLD if state=="focus" else Color("4f6975"))
		box.content_margin_left = 13
		box.content_margin_right = 13
		edit.add_theme_stylebox_override(state,box)
	add_child(edit)
	return edit


func _button(title: String, cb: Callable, gold := false) -> Button:
	var b := Button.new()
	b.text = title
	b.pressed.connect(cb)
	b.add_theme_font_size_override("font_size",18)
	for state in ["normal","hover","pressed","disabled"]:
		var fill := Color("dfb877") if gold else Color("1b3141")
		if state=="hover":
			fill = fill.lightened(0.12)
		if state in ["disabled","pressed"]:
			fill = fill.darkened(0.26)
		var box := Hud.button_style(fill,GOLD if gold or state=="hover" else Color("546875"))
		box.content_margin_left = 12
		b.add_theme_stylebox_override(state,box)
		b.add_theme_color_override("font_"+("" if state=="normal" else state+"_")+"color",INK if gold else PALE)
	b.add_theme_stylebox_override("focus",Hud.button_style(Color.TRANSPARENT,GOLD))
	add_child(b)
	return b


func go(next: Page) -> void:
	if page!=next:
		sized_choice=next==Page.CREATE and shell.sized_capable
	if page!=next and next in [Page.LOGIN,Page.REGISTER]:
		shell.pass_edit.clear()
	if page==Page.CREATE and next!=Page.CREATE:
		keys.clear()
		shell.job_pick.select(0)
		for key in LEGENDS:
			var at:int=shell.job_pick.get_item_index(key)
			if at>=0:
				shell.job_pick.remove_item(at)
		shell.name_edit.clear()
	page = next
	confirm.clear()
	hint.text = ""
	get_viewport().gui_release_focus()
	refresh()
	if page==Page.LOGIN or page==Page.REGISTER:
		shell.login_edit.grab_focus()
	elif page==Page.ROSTER and not shell.roster.is_empty():
		shell.roster_list.grab_focus()


func _place(c: Control, show_it: bool, y: int, height: int, x := X, width := W) -> void:
	c.visible = show_it
	if show_it:
		c.position = Vector2(x,y)
		c.size = Vector2(width,height)


func busy() -> bool:
	return shell.phase in ["hello","reconnecting","auth"] or shell.wait_create or shell.enter_cid!=0

func choose_pack(sized: bool) -> void:
	if page!=Page.CREATE or not shell.sized_capable or busy():
		return
	sized_choice=true
	hint.text=""
	refresh()

func refresh() -> void:
	var auth := page in [Page.LOGIN,Page.REGISTER]
	var reg := page==Page.REGISTER
	var make := page==Page.CREATE
	var roster := page==Page.ROSTER
	if atlas:
		atlas.visible=auth or (roster and (shell.roster_list.get_selected_items().is_empty() or shell.roster.is_empty()))
	var locked := busy()
	var hero: bool = LEGENDS.has(shell.job_pick.get_selected_id())
	for edit in [shell.host_edit,shell.login_edit,shell.pass_edit,confirm,shell.name_edit]:
		edit.editable = not locked
	_place(shell.host_edit,auth,180 if reg else 202,42)
	_place(shell.login_edit,auth,258 if reg else 292,42)
	_place(shell.pass_edit,auth,336 if reg else 382,42)
	_place(confirm,reg,414,42)
	var packs: bool=make and shell.sized_capable
	if not packs:
		sized_choice=false
	_place(shell.name_edit,make and not hero,420 if packs else 433,39 if packs else 44)
	_place(classic_pack,false,465,33,X,167)
	_place(sized_pack,packs,465,33,X,342)
	classic_pack.set_pressed_no_signal(not sized_choice)
	sized_pack.set_pressed_no_signal(sized_choice)
	classic_pack.disabled=locked
	sized_pack.disabled=locked
	for id in cards:
		var idx: int = shell.job_pick.get_item_index(id)
		if shell.job_pick.item_count>6:
			_place(cards[id],make and idx>=0,138+idx*26,25)
			cards[id].add_theme_font_size_override("font_size",14)
		else:
			_place(cards[id],make and idx>=0,139+idx*36 if packs else 132+idx*41,34 if packs else 39)
			cards[id].add_theme_font_size_override("font_size",16)
		cards[id].disabled = locked
		cards[id].add_theme_stylebox_override("normal",Hud.button_style(Color("2a4c59"),GOLD) if shell.job_pick.get_selected_id()==id else Hud.button_style(Color("172c3c"),Color("435966")))
	shell.roster_list.visible = roster and not shell.roster.is_empty()
	primary.text = ["登  录","确认注册","进入游戏","确认创建"][page]
	secondary.text = ["注册新账号","返回登录","创建角色","返回选角"][page]
	primary.disabled = locked or (roster and shell.roster.is_empty())
	secondary.disabled = locked or (roster and shell.roster.size()>=8)
	switch_account.disabled = locked
	hint.add_theme_font_size_override("font_size",14 if packs else 15)
	_place(hint,true,500 if packs else (481 if not auth else 461),33 if packs else 48)
	_place(primary,true,534 if not auth else 520,51)
	_place(secondary,true,597 if not auth else 585,45,X,211 if roster else W)
	_place(switch_account,roster,597,45,X+221,121)
	queue_redraw()


func _choose(job: int) -> void:
	shell.job_pick.select(shell.job_pick.get_item_index(job))
	hint.text = ""
	refresh()


func submit() -> void:
	if busy():
		return
	match page:
		Page.LOGIN:
			shell._on_login()
		Page.REGISTER:
			if confirm.text!=shell.pass_edit.text:
				hint.text = "两次输入的口令不一致。"
				confirm.grab_focus()
				return
			shell._on_register()
		Page.ROSTER:
			shell._on_select()
		Page.CREATE:
			shell._on_create()
	refresh()


func back() -> void:
	if not busy():
		go([Page.REGISTER,Page.LOGIN,Page.CREATE,Page.ROSTER][page])


func _logout() -> void:
	shell.session_token = ""
	shell.resume_cid = 0
	shell.pass_edit.clear()
	shell._drop_link("")


func key(ev: InputEventKey) -> bool:
	if not ev.pressed or ev.echo:
		return false
	if ev.keycode==KEY_F9:
		Comfort.toggle(KEY_F9)
		_update_wind()
		queue_redraw()
		return true
	if ev.keycode==KEY_ESCAPE and not busy():
		if page==Page.CREATE and shell.name_edit.has_focus():
			shell.name_edit.release_focus()
			return true
		if page in [Page.CREATE,Page.REGISTER]:
			back()
		elif page==Page.ROSTER:
			_logout()
		return true
	if page!=Page.CREATE or busy() or get_viewport().gui_get_focus_owner() is LineEdit:
		return false
	if ev.keycode in [KEY_SHIFT,KEY_CAPSLOCK]:
		return false
	var code: String = {KEY_UP:"up",KEY_DOWN:"down",KEY_LEFT:"left",KEY_RIGHT:"right",KEY_A:"a",KEY_B:"b"}.get(ev.keycode,"")
	keys.append(code)
	if keys.size()>12:
		keys.remove_at(0)
	if InputRules.hero_card(keys):
		for hero in LEGENDS:
			if shell.job_pick.get_item_index(hero)<0 and not shell.roster.any(func(p): return p.get("legend",16 if p.job==90 else 0)==LEGENDS[hero]):
				shell.job_pick.add_item(JOBS[hero],hero)
		hint.text = "已显示可创建的英灵。"
		refresh()
		shell.map_view.sound.cue("echo")
	return code!=""


func _process(delta: float) -> void:
	if visible and not Comfort.reduced:
		elapsed += delta
		_update_wind()
		queue_redraw()


func _update_wind() -> void:
	sky.position = Vector2(-12,-7)
	wind.set_shader_parameter("seconds",elapsed)
	wind.set_shader_parameter("strength",0.0 if Comfort.reduced else 1.0)


func _text(x: float,y: float,w: float,value: String,px: int,tint: Color,center := false) -> void:
	draw_string(get_theme_default_font(),Vector2(x,y),value,HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT,w,px,tint)


func _diamond(at: Vector2,r: float,tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at+Vector2.UP*r,at+Vector2.RIGHT*r,at+Vector2.DOWN*r,at+Vector2.LEFT*r]),tint)


func _rule(cx: float,y: float,w: float) -> void:
	for side in [-1,1]:
		draw_line(Vector2(cx+side*17,y),Vector2(cx+side*w,y),EDGE)
		_diamond(Vector2(cx+side*13,y),2.5,GOLD)
	_diamond(Vector2(cx,y),6,GOLD)
	_diamond(Vector2(cx,y),3,INK)


func _landscape() -> void:
	if not sky.texture:
		draw_rect(Rect2(Vector2.ZERO,size),INK)
	if atlas:
		draw_rect(Rect2(Vector2.ZERO,size),Color("07132373"))
		draw_texture_rect(shade,Rect2(Vector2.ZERO,size),false)
		return
	# Distant gulls cross only the opening between the two pillars.
	for i in 5:
		var t := fposmod(elapsed*0.087+0.14-i*0.054,1.0)
		var at := Vector2(289+t*145,332-35*t+sin(t*TAU+i*1.3)*10+i*4)
		var wing := -2.3+1.7*cos(elapsed*6.4+i*3.2)
		var tint := Color(INK,0.75*sin(t*PI))
		for side in [-1,1]:
			draw_polyline(PackedVector2Array([at,at+Vector2(2.5*side,wing),at+Vector2(5*side,wing+0.8)]),tint,1.1,true)
	Journey.glow(self,Vector2(88,20),330,Color(1,0.77,0.4,0.23+0.06*cos(elapsed)))
	if not Comfort.reduced:
		_leaves()
	draw_texture_rect(shade,Rect2(Vector2.ZERO,size),false)
	for i in 53:
		var age := fposmod(elapsed*0.046+i*0.311,1.0)
		var p := Vector2(fposmod(i*133.9+64*age+18*sin(elapsed*0.57+i),790),700-age*565)
		var a := sin(PI*age)*(0.55+0.25*sin(i+elapsed*1.6))
		Journey.glow(self,p,6+i%5,Color(1,0.69,0.26,a*0.63))
		draw_circle(p,1.0+i%3*0.45,Color(1,0.91,0.62,a))


func _leaves() -> void:
	# A few foreground leaves turn edge-on and catch the sun as they fall.
	for i in 6:
		var age := fposmod(elapsed*(0.096+0.008*(i%3))+i*0.317,1.0)
		var phase := elapsed*2.35+i*7.0
		var pos := Vector2(39+i*43+age*282+34*sin(phase),-8+age*495+12*sin(phase*1.68))
		var tint := Color("ebbd52").lerp(Color("859644"),0.5+0.46*sin(phase))
		tint.a = 0.82*sin(PI*age)
		draw_set_transform(pos,0.65*cos(phase)+0.55,Vector2(1.0,0.17+0.83*absf(sin(phase*1.4))))
		draw_colored_polygon(PackedVector2Array([Vector2(-7,0),Vector2(-1,-2.5),Vector2(7,0),Vector2(2,2.2)]),tint)
		draw_line(Vector2(-7,0),Vector2(5,0),Color("5a491e",tint.a*0.58),0.8,true)
	draw_set_transform(Vector2.ZERO)


func _preview(job: int, who: String, details: String) -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(INK,0.66))
	var foot := Vector2(413,502)
	var accent:Color={2:Color("99e7ef"),91:Color("9dd8fe"),92:Color("76e6d9"),93:Color("ffc786")}.get(job,GOLD)
	var card := RoleArt.portrait(job)
	if card:
		var center := Vector2(413,280)
		Journey.glow(self,center,347,Color(accent,0.19))
		for r in [205,214,270]:
			draw_arc(center,r,0,TAU,128,Color(accent,.34),1.1,true)
		for i in 48:
			var axis := Vector2.RIGHT.rotated(i*TAU/48)
			draw_line(center+axis*211,center+axis*(225 if i%4==0 else 217),Color(accent,.66),1.4,true)
			if i%4==0:
				_diamond(center+axis*270,5,accent)
		RoleArt.framed(self,card,center,493,accent)
	else:
		Journey.glow(self,foot-Vector2(0,178),287,Color(accent,0.38))
		draw_set_transform(foot,0,Vector2(1,0.23))
		for r in [169,176,201]:
			draw_arc(Vector2.ZERO,r,0,TAU,128,Color(accent,0.83),2,true)
		for i in 32:
			_diamond(Vector2.RIGHT.rotated(i*TAU/32+elapsed*0.075)*188,10 if i%4==0 else 4,accent)
		draw_set_transform(Vector2.ZERO)
		var portrait := Art.Plates.get_sprite("art/entrance/"+Art.identity(job)+".png")
		Journey.actor(self,portrait,foot,462,-27 if job==1 else 0,Color.WHITE,false)
	_text(62,585,702,who,32,PALE,true)
	_rule(413,610,148)
	_text(65,639,696,details,19,GOLD,true)
	if page==Page.CREATE and LEGENDS.has(job):
		_text(54,678,718,"英灵恢复    ·    Lv.1    /    0 阶    ·    经验与熟练度 ×2",17,PALE,true)
	elif page==Page.CREATE and RoleArt.START.has(job):
		var row: Array = RoleArt.START[job]
		_text(48,668,730,"力 / 敏 / 体 / 灵     %s     ·     每级  + %s"%[row[0],row[1]],16,PALE,true)
		_text(48,696,730,"起装    %s       ·       %s"%[row[2],row[3]],17,GOLD,true)


func _draw() -> void:
	_landscape()
	var selection := shell.roster_list.get_selected_items() as PackedInt32Array
	if page==Page.CREATE:
		var id: int = shell.job_pick.get_selected_id()
		_preview(id,JOBS[id],ROLES[id]+"   ·   "+{2:"奥瑟兰",3:"艾露森",5:"艾露森",11:"迈锡尼",91:"奥瑟兰",92:"奥瑟兰",93:"奥瑟兰"}.get(id,"迈锡尼"))
	elif page==Page.ROSTER and not selection.is_empty() and selection[0]<shell.roster.size():
		var person: Dictionary = shell.roster[selection[0]]
		var card := RoleArt.card(person.job,person.get("sex",0),person.get("legend",0))
		_preview(card,person.name,"Lv.%d    ·    %s    ·    %s"%[person.level,"无职" if person.get("noa",0)==2 else ROLES.get(LEGENDS.find_key(person.get("legend",0)),JOBS.get(card,"旅人")),shell.map_view.TITLE.get(person.place,person.place)])
	elif atlas:
		draw_string(title_font,Vector2(34,101),"遗迹传说",HORIZONTAL_ALIGNMENT_CENTER,744,62,Color("ffe6b6"))
		_rule(406,129,160)
		draw_rect(Rect2(29,151,754,429),Color("100b09"))
		draw_rect(Rect2(29,151,754,429),EDGE,false,1)
		_rule(406,607,160)
		_text(34,653,744,"失 声 的 铜 铃",23,PALE,true)
	else:
		var origin := Vector2(77,546)
		draw_string_outline(title_font,origin,"遗迹传说",HORIZONTAL_ALIGNMENT_CENTER,672,92,6,Color("09111bbd"))
		draw_string(title_font,origin,"遗迹传说",HORIZONTAL_ALIGNMENT_CENTER,672,92,Color("ffe6b6"))
		_rule(413,579,191)
		_text(77,628,672,"失 声 的 铜 铃",25,PALE,true)
	var panel := Rect2(800,47,432,632)
	draw_rect(panel,Color("0c1b29fa"))
	draw_rect(panel,EDGE,false,2)
	draw_rect(panel.grow(-7),Color("504b40"),false)
	for corner in [panel.position,panel.end,Vector2(panel.end.x,panel.position.y),Vector2(panel.position.x,panel.end.y)]:
		_diamond(corner,6,GOLD)
	_text(X,111,W,["账号登录","注册账号","选择角色","创建角色"][page],30,GOLD,true)
	_rule(X+W/2,132,131)
	if page in [Page.LOGIN,Page.REGISTER]:
		var reg := page==Page.REGISTER
		_text(X,172 if reg else 191,W,"服务器",16,DIM)
		_text(X,250 if reg else 281,W,"账号",16,DIM)
		_text(X,328 if reg else 371,W,"口令",16,DIM)
		if reg:
			_text(X,406,W,"确认口令",16,DIM)
	elif page==Page.ROSTER:
		_text(X,171,W,"账号  "+shell.login_edit.text,16,DIM)
		_text(X+272,171,70,"%d / 8"%shell.roster.size(),16,GOLD,true)
		if shell.roster.is_empty():
			_text(X,328,W,"尚无角色" if shell.roster_received else "正在读取名册…",21,PALE,true)
			_text(X,366,W,"选择下方的「创建角色」开始冒险",16,DIM,true)
	elif LEGENDS.has(shell.job_pick.get_selected_id()):
		var notes:Array=NOTES[shell.job_pick.get_selected_id()]
		_text(X,423,W,notes[0],16,GOLD,true)
		_text(X,448,W,notes[1],16,DIM,true)
	else:
		if shell.job_pick.item_count<=6:
			_text(X,413 if sized_pack.visible else 422,W,"角色名",16,DIM)
		else:
			shell.name_edit.placeholder_text="输入角色名"
	if sized_pack.visible and hint.text.is_empty():
		_text(X,521,W,"80 格  ·  装备按大小占格，可自由拖放" if sized_choice else "单格模式供旧终端兼容使用",14,GOLD if sized_choice else DIM,true)
	if page!=Page.CREATE:
		_text(32,698,640,"迈锡尼    /    Beta 5 · 英灵     F9  减少动态  "+("开" if Comfort.reduced else "关")+"      F10  声音",14,DIM)
