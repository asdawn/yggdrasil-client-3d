extends Control
const Relic = preload("res://ui/relic.gd")
const SystemPanel = preload("res://ui/system_panel.gd")
const Bronze = preload("res://ui/bronze.gd")
const Art = preload("res://view/journey_art.gd")
const Plates = preload("res://plates.gd")
const Bag = preload("res://ui/satchel.gd")
const INK := Color("0e1a25")
const GOLD := Color("f4cd84")
const PALE := Color("ede7d7")
const FAINT := Color("9fb3bc")
var shell
var bindings := []

static func button_style(fill: Color,border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	return style

static func style(btn: Button) -> void:
	Bronze.button(btn,btn.text in ["确认","确认购买","确认存入","确认取回","接受邀请"] or btn.text.begins_with("锻造并装备"))

func setup(s) -> void:
	shell = s
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for node in [s.hp_orb,s.mp_orb,s.lens_pad,s.attack_pad,s.exp_bar]+s.potions+s.slots:
		node.self_modulate = Color.TRANSPARENT
		for child in node.get_children():
			child.visible = false
	s.bar.get_node("plate").visible = false
	s.bar.color = INK
	bindings = s.potions+[s.attack_pad]+s.slots+[s.lens_pad]
	for i in bindings.size():
		var btn: Control = bindings[i]
		if btn!=s.attack_pad:
			btn.mouse_filter = Control.MOUSE_FILTER_STOP
			btn.gui_input.connect(click.bind(i))

func buttons() -> Array:
	var field = shell.map_view
	var city: bool = field.map_key=="royalia"
	var outpost: bool = field.map_key not in ["royalia","grassland","cave"] or (field.map_key=="cave" and field.here.x>=192)
	var town: bool = field.map_key in ["arcana","sylvan"]
	return [["2","生命",KEY_2],["3","法力",KEY_3],["I","手记",KEY_I],["空格","普攻",KEY_SPACE],
		["右键",shell.field_mouse.skill_name(shell.live_job),KEY_1],["E","交互",KEY_E],
		["G","狮门",KEY_G] if city else ["M","地图",KEY_M],
		["B","看板",KEY_B] if city else (["PgUp","出城" if town else "西行",KEY_PAGEUP] if outpost else ["N","线索",KEY_N]),
		["F","铁匠",KEY_F] if city else (["J","行程",KEY_J] if outpost else ["Q","下井",KEY_Q]),
		["P","队伍",KEY_P],["F3","教学",KEY_F3] if city or town else ["PgDn","东行",KEY_PAGEDOWN]]

func click(event: InputEvent,i: int) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed and i==4:
		var f = shell.field_mouse
		var count: int = f.SKILLS[shell.live_job].size()
		for offset in count:
			var no: int = (f.bound+offset)%count+1
			if f.learned & (1<<(no-1)):
				f.bound = no
				f.notice("右键已绑定  "+f.skill_name(shell.live_job))
				queue_redraw()
				break
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		get_viewport().gui_release_focus()
		var key := InputEventKey.new()
		key.keycode = buttons()[i][2]
		key.pressed = true
		if shell.map_view.map_key=="royalia" and i in [7,8] and shell.map_view.bell.ready:
			shell.field_mouse.visit(shell,6 if i==7 else 5)
		else:
			shell._unhandled_input(key)
		get_viewport().set_input_as_handled()

func text(pos: Vector2, width: float, value: String, size_px: int, tint: Color) -> void:
	draw_string(ThemeDB.fallback_font,pos,value,HORIZONTAL_ALIGNMENT_CENTER,width,size_px,tint)

func _draw() -> void:
	if not shell or not shell.live_cid:
		return
	var u: float = shell.ui_u
	var role: int = shell.live_job
	var rail := Rect2(-5,-3,1290,size.y+8)
	Relic.plate(self,rail,32,role)
	Relic.Heraldry.rail(self,role,rail)
	var ratio := Relic.experience(self,Rect2(137,size.y-12,1006,8),shell.live_level,shell.live_xp,shell.next_xp,role)
	for i in 2:
		var orb: Control = [shell.hp_orb,shell.mp_orb][i]
		Relic.orb(self,orb.get_rect().get_center()-shell.bar.position,shell.live_job,i+1,shell.hp if i==0 else shell.mp,shell.max_hp if i==0 else shell.max_mp,orb.size.x*1.14)
	var labels := buttons()
	var counts := [0,0,0]
	for item in shell.cells:
		if item.box==1:
			counts[Bag.group(item.tpl)]+=item.qty
	for i in bindings.size():
		var box: Control = bindings[i]
		var rect := Rect2(box.position-shell.bar.position,box.size)
		var at := rect.position
		var w := rect.size.x
		var key: String = labels[i][0]
		var label: String = labels[i][1]
		var tint := Relic.Heraldry.gem(role) if i in [2,4] else Relic.accent(role)
		Relic.Heraldry.socket(self,role,rect.grow(2))
		if i in [3,4]:
			draw_line(at+Vector2(10,3),at+Vector2(w-10,3),tint,2)
		text(at-Vector2(0,7*u),w,key,roundi(14*u),tint)
		if i<2:
			var icon := Plates.get_tex("art/icon/"+("potion_hp" if i==0 else "potion_mp")+".png")
			draw_texture_rect(icon,Rect2(at+Vector2(1,1)*u,Vector2(33,39)*u),false)
			text(at+Vector2(24,43)*u,24*u,str(counts[i+1]),roundi(14*u),PALE)
		else:
			text(at+Vector2(0,30*u),w,label,roundi(minf(16*u,w/maxi(label.length(),1))),PALE)
	if u<=1.1:
		var job: String = {1:("剑士" if shell.live_sex==2 else "圣骑士"),2:"法师",3:"精灵",4:"神官",5:"刺客",90:"剑士"}.get(shell.live_job,"旅人")
		text(Vector2(115,size.y*0.47),115,"%s Lv.%d"%[job,shell.live_level],16,Relic.accent(role))
		text(Vector2(115,size.y*0.7),115,"AQUA  %d"%shell.coins,15,FAINT)
		text(Vector2(1040,size.y*0.48),116,"(%d, %d)"%[shell.map_view.here.x,shell.map_view.here.y],16,PALE)
		text(Vector2(1040,size.y*0.7),116,"经验 %.1f%%"%(ratio*100),14,FAINT)
