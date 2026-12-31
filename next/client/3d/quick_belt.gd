extends RefCounted
## Slot values identify a consumable type, never a mutable bag position.
## 1 and 2 use the best available dose for missing HP / MP.
const KEYS := ["生命药","法力药","快捷三","快捷四"]
const TYPES := [1,2,2100030,2100001,2100011,2100002,2100012,2100003,2100013,0]
const SETTINGS := "user://quick_belt.cfg"
var chosen := [1,2,2100030,2100001]
var owner_key := ""
var hud
var s
var pick := Panel.new()
var buttons: Array[Button] = []
var editing := -1

func setup(host) -> void:
	hud=host
	s=host.s
	pick.hide()
	pick.size=Vector2(338,226)
	hud.add_child(pick)
	var heading:=Label.new()
	heading.text="绑定快捷物品    ·    按物品种类记忆"
	heading.position=Vector2(15,8)
	heading.add_theme_color_override("font_color",hud.GOLD)
	pick.add_child(heading)
	for i in TYPES.size():
		var btn:=Button.new()
		btn.size=Vector2(153,32)
		btn.position=Vector2(12+(i%2)*160,39+(i/2)*36)
		btn.focus_mode=Control.FOCUS_NONE
		btn.pressed.connect(assign.bind(TYPES[i]))
		pick.add_child(btn)
		s.Hud.style(btn)
		buttons.append(btn)

func tick() -> void:
	var key:=str(s.live_cid)
	if key!=owner_key:
		owner_key=key
		pick.hide()
		var cfg:=ConfigFile.new()
		if "--verify-online" not in OS.get_cmdline_user_args():
			cfg.load(SETTINGS)
		chosen=[1,2,2100030,2100001]
		for i in 4:
			var saved=cfg.get_value(key,str(i),chosen[i])
			if saved is int and saved in TYPES:
				chosen[i]=saved
	if hud.blocked or s.hp<=0:
		pick.hide()

func title(tpl:int) -> String:
	match tpl:
		0: return "空格"
		1: return "自动选生命药"
		2: return "自动选法力药"
		_: return s.Satchel.template(tpl).get("name","消耗品")

func count(tpl:int) -> int:
	if tpl==0:
		return 0
	if tpl<=2:
		return hud.ui.supply[tpl]
	var total:=0
	for h in s.cells:
		if h.box==1 and h.tpl==tpl:
			total+=h.get("qty",1)
	return total

func toggle(i:int) -> void:
	var close:=pick.visible and editing==i
	hud.collapse()
	if close:
		return
	editing=i
	for j in TYPES.size():
		var tpl:int=TYPES[j]
		buttons[j].text=("◆ " if chosen[i]==tpl else "")+title(tpl)+("  ×%d"%count(tpl) if tpl else "")
	pick.position=Vector2(hud.quick[KEYS[i]].position.x-90,407)
	pick.show()

func assign(tpl:int) -> void:
	if editing<0 or tpl not in TYPES or owner_key!=str(s.live_cid):
		return
	chosen[editing]=tpl
	pick.hide()
	if "--verify-online" in OS.get_cmdline_user_args():
		return
	var cfg:=ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value(owner_key,str(editing),tpl)
	if cfg.save(SETTINGS)!=OK:
		s.field_mouse.notice("快捷栏已更新，本地偏好未能写入")

func use_slot(i:int) -> void:
	if s.hp<=0 or s.collecting_people or i not in range(4):
		return
	var tpl:int=chosen[i]
	if tpl==0:
		toggle(i)
		return
	hud.collapse()
	if tpl<=2:
		hud.ui.menu(KEYS[tpl-1])
		return
	for h in s.cells:
		if h.box==1 and h.tpl==tpl and h.qty>0:
			if tpl==2100030:
				s._use_scroll(h)
			else:
				s._drink(s.Satchel.group(tpl),h.iid)
			return
	s.field_mouse.notice(title(tpl)+"已用完    ·    城内道具店可购买")

func describe(i:int) -> void:
	var tpl:int=chosen[i]
	var tile:Control=hud.controls[KEYS[i]]
	if tpl in [1,2]:
		hud.potion_tip(tile,tpl)
	else:
		tile.tooltip_text=title(tpl)
		if tpl in s.Satchel.POTENCY:
			tile.tooltip_text+="\n"+s.Satchel.potion_hint(tpl)
		if tpl==2100030:
			tile.tooltip_text+="\n公共野外使用，选择返回的主城"
	if tpl:
		tile.tooltip_text+="\n随身 ×%d    左键或 %d 使用    右键更换物品"%[count(tpl),i+1]
	else:
		tile.tooltip_text+="    ·    点击设置物品"

func paint(i:int,box:Rect2,warn:bool) -> void:
	var tpl:int=chosen[i]
	var kind:int=tpl if tpl<=2 else s.Satchel.group(tpl)
	var qty:=count(tpl)
	var p:=box.position
	var tint:Color=Color.WHITE if qty else Color("848484b0")
	if box.has_point(hud.ui.game.pointer):
		describe(i)
	if kind:
		var art=hud.ui.loot.art
		var icon:Texture2D=art.portrait(tpl) if tpl>2 else null
		if icon:
			hud.draw_texture_rect(icon,box.grow(-5),false,tint)
		else:
			hud.draw_texture_rect_region(art.Plates.get_tex("art/icon/treasures.png"),box.grow(-6),art.REGIONS[kind],tint)
		var left:int=s.field_mouse.potion_left(kind)
		if left>0:
			hud.recharge(p+Vector2(25,19),left,s.field_mouse.POTION_MS[kind])
		elif kind==1 and warn and qty:
			hud.draw_rect(box.grow(-3),Color("ffb565"),false,2.)
	elif tpl==2100030:
		hud.draw_texture_rect(hud.ui.loot.art.portrait(tpl),box.grow(-2),false,tint)
	else:
		hud.text(p+Vector2(0,32),"+",23,hud.DIM,50,HORIZONTAL_ALIGNMENT_CENTER)
	hud.draw_rect(Rect2(p+Vector2(1,1),Vector2(16,17)),Color("08121fe0"))
	hud.text(p+Vector2(2,15),str(i+1),13,hud.GOLD,14,HORIZONTAL_ALIGNMENT_CENTER)
	if tpl:
		hud.draw_rect(Rect2(p+Vector2(15,33),Vector2(34,16)),Color("08121fd0"))
		hud.text(p+Vector2(15,46),str(qty),13,hud.PALE if qty else hud.DIM,31,HORIZONTAL_ALIGNMENT_RIGHT)
