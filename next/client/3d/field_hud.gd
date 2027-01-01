extends Control
## The live action strip, vitals and target share one 1280 x 720 canvas.
const GOLD := Color("f3d08c")
const EDGE := Color("a68251")
const TEAL := Color("88eed8")
const PALE := Color("fff3dc")
const DIM := Color("a3bac3")
const INK := Color("09141f")
const FILL := Color("0e202df5")
const SUPPORT_RANGE := 6
const ROLES := {1:"圣骑士",2:"法师",3:"精灵",4:"神官",5:"刺客",90:"拉丝媞雅拉"}
var ui
var s
var c
var f
var strip := Control.new()
const Belt=preload("res://quick_belt.gd")
var belt:=Belt.new()
var choices:=Control.new()
var quick := {
	"生命药":Rect2(328,649,50,50),"法力药":Rect2(384,649,50,50),
	"快捷三":Rect2(440,649,50,50),"快捷四":Rect2(496,649,50,50),
	"交互":Rect2(648,649,50,50),"任务":Rect2(716,649,50,50),
	"角色":Rect2(774,649,50,50),"背包":Rect2(832,649,50,50),"系统":Rect2(900,649,50,50)
}
const SHORT_NAMES={"交互":"交互 E","角色":"人物 C","背包":"物品 V","任务":"任务 Z","系统":"Esc"}
var controls := {}
var picker:=preload("res://potion_picker.gd").new()
const METERS := {4:["圣能",5],5:["连击",5],6:["契灵",3]}
var meter := Control.new()
var strip_center: float
var rail := Control.new()
var shields := []
var roster := Control.new()
var party_rows := []
var slots := {}
var hovered := {}
var hovered_slot := 0
var threat := {}
var last_job := 0
var border := EDGE
var energy := TEAL
var enamel := FILL
var blocked := false

# One snapshot can settle several kills. Show the actual balance change
# without guessing which monster, party member or pickup paid it.
class RecentGains:
	const WINDOW_MS := 2600
	var cid := 0
	var scene_id := 0
	var level := 0
	var xp := 0
	var balance := 0
	var revision := 0
	var xp_gain := 0
	var money_gain := 0
	var xp_until := 0
	var money_until := 0

	func read(s,now: int) -> void:
		if now>=xp_until:
			xp_gain=0
		if now>=money_until:
			money_gain=0
		if s.collecting_people:
			return
		if not s.live_cid or cid!=s.live_cid or scene_id!=s.live_scene:
			cid=s.live_cid
			scene_id=s.live_scene
			level=s.live_level
			xp=s.live_xp
			balance=s.coins
			revision=s.wallet_rev
			xp_gain=0
			money_gain=0
			return
		# Level changes have their own notice. XP restarts at zero and
		# the snapshot need not contain every intervening level.
		if level!=s.live_level or s.live_xp<xp:
			xp_gain=0
		elif s.live_xp>xp:
			if not xp_gain:
				xp_until=now+WINDOW_MS
			xp_gain+=s.live_xp-xp
		level=s.live_level
		xp=s.live_xp
		if s.wallet_rev>revision:
			if s.coins<balance:
				money_gain=0
			elif s.coins>balance:
				if not money_gain:
					money_until=now+WINDOW_MS
				money_gain+=s.coins-balance
			balance=s.coins
			revision=s.wallet_rev

var gains := RecentGains.new()

var signature:=Button.new()
var rescue_clock:=Label.new()

func signature_owner() -> int:
	if s.main_tpl==1090001 and s.live_job in [1,90] and s.live_sex==2:
		return 16
	return s.live_legend

func use_signature() -> void:
	if ui.modal() or s.hp<=0 or s.live_cid==0:
		return
	var id:int={16:9007,35:207,38:407}.get(signature_owner(),0)
	if not id:
		return
	if id==9007 and s.legend_ready>Time.get_ticks_msec():
		f.notice("亡灵一闪仍在冷却")
		return
	var eid:=int(f.target)
	if not hovered.is_empty():
		eid=int(hovered.get("eid",eid))
	s._server_attack(0 if id==407 else eid,id)

func signature_state() -> void:
	var left:int=maxi(0,ceili((s.legend_ready-Time.get_ticks_msec())/1000.0))
	var spell:String={16:"亡灵一闪",35:"冰光鹰",38:"复活"}.get(signature_owner(),"")
	signature.visible=not spell.is_empty() and not ui.modal() and s.hp>0
	var ink:Color={16:Color("cdb4ff"),35:Color("8feaff"),38:Color("75f8d4")}.get(signature_owner(),GOLD)
	if signature.get_meta("hero",0)!=signature_owner():
		signature.set_meta("hero",signature_owner())
		for state in ["normal","hover","pressed","disabled"]:
			var plate:=StyleBoxFlat.new()
			plate.bg_color=Color("0e1727f2").lerp(ink,.18 if state=="hover" else .07)
			plate.border_color=ink if state=="hover" else Color(ink,.52)
			plate.set_border_width_all(1)
			plate.set_corner_radius_all(5)
			plate.shadow_size=3
			plate.shadow_color=Color("000000ad")
			plate.content_margin_left=35
			plate.content_margin_right=8
			signature.add_theme_stylebox_override(state,plate)
		signature.add_theme_color_override("font_color",ink.lightened(.25))
	signature.text=spell+("  %d 秒"%left if left else "")
	signature.disabled=left>0 or (signature_owner()==16 and s.main_tpl!=1090001)
	signature.tooltip_text={16:"装备诺文.长剑后可用，攻击指定或附近目标",35:"冰系范围攻击，同时治疗自己和附近队友",38:"八格内最近的倒地同伴在三秒内满血复活"}.get(signature_owner(),"")
	rescue_clock.visible=s.down_end>0 and s.hp==0
	if rescue_clock.visible:
		rescue_clock.text="等待复活    %.1f 秒    ·    到时返回营地"%maxf(0.0,(s.down_end-Time.get_ticks_msec())/1000.0)

func inscribe() -> void:
	var tone:Color={16:Color("cdb4ff"),35:Color("8feaff"),38:Color("75f8d4")}.get(signature_owner(),GOLD)
	if signature.disabled:
		tone=Color("848996")
	var center:=Vector2(20,18)
	var rim:=PackedVector2Array()
	for i in 8:
		rim.append(center+Vector2.RIGHT.rotated(i*PI*.25)*13)
	signature.draw_colored_polygon(rim,Color("0c111d"))
	rim.append(rim[0])
	signature.draw_polyline(rim,tone,1.2,true)
	signature.draw_string(ThemeDB.fallback_font,Vector2(8,24),"T",HORIZONTAL_ALIGNMENT_CENTER,24,16,tone)
	for side in [-1,1]:
		var x:int=92+90*side
		signature.draw_line(Vector2(x-side*9,2),Vector2(x,2),GOLD,1.5)
		signature.draw_line(Vector2(x-side*9,34),Vector2(x,34),GOLD,1.5)
func setup(host) -> void:
	add_child(signature)
	signature.draw.connect(inscribe)
	signature.add_theme_font_size_override("font_size",16)
	signature.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	signature.position=Vector2(548,592)
	signature.size=Vector2(184,36)
	signature.visible=false
	signature.focus_mode=Control.FOCUS_NONE
	signature.pressed.connect(use_signature)
	add_child(rescue_clock)
	rescue_clock.position=Vector2(382,245)
	rescue_clock.size=Vector2(516,50)
	rescue_clock.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	rescue_clock.add_theme_font_size_override("font_size",24)
	rescue_clock.add_theme_color_override("font_color",Color("ffe1a5"))
	rescue_clock.add_theme_constant_override("outline_size",6)
	rescue_clock.visible=false
	ui = host
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	strip_center = 597.
	add_child(meter)
	s = host.s
	c = host.c
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rail.position.y = 640
	rail.size = Vector2(1280,80)
	add_child(rail)
	for x in [6,1130]:
		var region := Control.new()
		region.position = Vector2(x,578)
		region.size = Vector2(145,142)
		region.tooltip_text = "生命" if x==6 else "法力"
		shields.append(region)
		add_child(region)
	for title in quick:
		var tile := Control.new()
		tile.position = quick[title].position
		tile.size = quick[title].size
		tile.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		tile.tooltip_text = "任务与信息    ·    Z" if title=="任务" else SHORT_NAMES.get(title,title)
		if title in Belt.KEYS:
			tile.mouse_entered.connect(belt.describe.bind(Belt.KEYS.find(title)))
		tile.gui_input.connect(activate.bind(title))
		controls[title] = tile
		add_child(tile)
	add_child(strip)
	strip.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	strip.gui_input.connect(open_skills)
	strip.tooltip_text="左键选技能    ·    右键设连击    ·    Alt + 1 至 6 切回单招"
	choices.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	choices.gui_input.connect(choose)
	choices.hide()
	add_child(choices)
	var sequence:=Button.new()
	sequence.text="连击设置"
	sequence.position=Vector2(0,-47)
	sequence.size=Vector2(104,36)
	choices.add_child(sequence)
	sequence.pressed.connect(func():
		collapse()
		ui.combo_menu()
	)
	add_child(roster)
	roster.position = Vector2(22,17)
	roster.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	roster.gui_input.connect(open_party)
	roster.hide()
	add_child(picker)
	picker.setup(self)
	belt.setup(self)

func potion_tip(tile: Control,kind: int) -> void:
	if s.starter_supplies and not ui.supply[kind]:
		tile.tooltip_text = "点击查看新手补给\n可领取绑定小红药 ×5、小蓝药 ×3。"
		return
	var need: int = s.max_hp-s.hp if kind==1 else s.max_mp-s.mp
	if need<=0:
		tile.tooltip_text = "生命已满" if kind==1 else "法力已满"
		if ui.supply[kind]:
			tile.tooltip_text+="    Shift + 左键查看各档数量"
		return
	var item: Dictionary = s.Satchel.choose_potion(s.cells,kind,need)
	if item.is_empty():
		tile.tooltip_text = "生命药已用完" if kind==1 else "法力药已用完"
		tile.tooltip_text += "\n城内药商有售，普通怪也可能掉落。"
		return
	var value: int = s.Satchel.POTENCY[item.tpl]
	var current: int = s.hp if kind==1 else s.mp
	var gain := mini(value,need)
	var cap := current+need
	var note := "可回满" if gain==need else "还缺 %d"%(need-gain)
	if value>need:
		note = "超出上限 %d"%(value-need)
	var wait_ms: int = s.field_mouse.potion_left(kind)
	var state := "冷却中" if wait_ms>100 else "可使用"
	var title: String = s.Satchel.template(item.tpl).name
	if item.get("bound",0):
		title += "（绑定）"
	tile.tooltip_text = "%s  ·  %s\n预计 %d → %d / %d  ·  %s\n%s"%[title,state,current,current+gain,cap,note,s.Satchel.potion_hint(item.tpl)]
	tile.tooltip_text+="\nShift + 左键选择药量"

func activate(event: InputEvent,title: String) -> void:
	if not event is InputEventMouseButton or not event.pressed:
		return
	if blocked and (title not in ["任务","角色","背包"] or not ui.sheets_only()):
		return
	var i:=Belt.KEYS.find(title)
	if event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		return
	controls[title].accept_event()
	if i>=0:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			belt.toggle(i)
		elif event.shift_pressed and belt.chosen[i] in [1,2]:
			picker.toggle(belt.chosen[i])
		else:
			belt.use_slot(i)
	elif event.button_index==MOUSE_BUTTON_LEFT:
		collapse()
		if title in ["角色","背包"]:
			ui.toggle_sheet(title)
		else:
			ui.menu(title)

func collapse() -> void:
	choices.hide()
	belt.pick.hide()
	picker.hide()

func open_skills(event:InputEvent) -> void:
	if blocked or not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		strip.accept_event()
		var show_all:=not choices.visible
		collapse()
		if event.button_index==MOUSE_BUTTON_RIGHT:
			ui.combo_menu()
		else:
			choices.visible=show_all

func shortcut(key:InputEventKey) -> bool:
	if not key.pressed or key.ctrl_pressed or key.meta_pressed or key.shift_pressed:
		return false
	var code:=key.keycode
	if code==KEY_T and signature.visible and not key.alt_pressed:
		if not key.echo:
			use_signature()
		return true
	if code==KEY_ESCAPE and (choices.visible or belt.pick.visible or picker.visible):
		collapse()
		return true
	if key.alt_pressed:
		if code<KEY_1 or code>KEY_6 or blocked:
			return false
		var no:=code-KEY_1+1
		if not key.echo and slots.has(no):
			collapse()
			s.field_mouse.bind_skill(s,no)
		return true
	if code in [KEY_C,KEY_V,KEY_Z,KEY_J]:
		if not key.echo:
			collapse()
			if code in [KEY_Z,KEY_J]:
				if ui.mode=="信息":
					ui.close()
				else:
					ui.menu("任务")
			else:
				ui.toggle_sheet("角色" if code==KEY_C else "背包")
		return true
	if code>=KEY_1 and code<=KEY_4 and not blocked:
		if not key.echo:
			belt.use_slot(code-KEY_1)
		return true
	return false

func open_party(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		roster.accept_event()
		ui.menu("队伍")

func update_party() -> void:
	roster.visible = false
	if blocked:
		return
	var team = s.formation
	party_rows.clear()
	if not s.party_id:
		return
	for id in team.members:
		if id!=s.live_cid:
			party_rows.append(id)
	for id in team.away:
		if team.away[id].until>Time.get_ticks_msec() and not team.members.has(id):
			party_rows.append(id)
	roster.size = Vector2(266,mini(party_rows.size(),4)*47)
	roster.visible = not party_rows.is_empty()
	roster.tooltip_text="点此查看队伍" if not shows_support() else "按 M 查看神官支援范围，点此查看队伍。\n首次命中时须在同一猎区，横纵各不超过 6 格。\n队友在效果送达前离队、倒地或移出范围，无法获得支援。"

func shows_support() -> bool:
	var skills=s.field_mouse
	return skills.divine_enabled and (skills.learned&62)!=0 and s.hp>0 \
		and s.party_id!=0 and s.formation.members.size()>1 and s.floor_id==0 \
		and not s.road.room and not c.maze_floor and c.map_key not in ["tower","maze"] \
		and c.map_key not in c.chart.CITIES

# Use the character id and last field snapshot. Team vitals by
# themselves say nothing about distance, so leave unknown peers unmarked.
static func blessing_range(here: Vector2i,peers: Array,id: int) -> String:
	for row in peers:
		if id<=0 or row.get("cid",0)!=id or not row.has("x") or not row.has("y"):
			continue
		var goal:=Vector2i(row.x,row.y)
		if here.x/192!=goal.x/192:
			return "跨区"
		var distance:=maxi(absi(here.x-goal.x),absi(here.y-goal.y))
		return "可支援" if distance<=SUPPORT_RANGE else "%d 格"%distance
	return "同图"

func party_card() -> void:
	if not roster.visible:
		return
	var team = s.formation
	for row in mini(party_rows.size(),4):
		var id: int = party_rows[row]
		# A leave notification can arrive between update_party and _draw.
		if not team.members.has(id) and not team.away.has(id):
			continue
		var y := int(roster.position.y)+row*47
		frame(Rect2(22,y,266,43),border.darkened(.28))
		if not team.members.has(id):
			var lost: Dictionary = team.away[id]
			text(Vector2(35,y+27),"%s   离线保留 %d 秒"%[lost.name,maxi(0,ceili((lost.until-Time.get_ticks_msec())/1000.0))],14,DIM,241)
			continue
		var info: Dictionary = team.vitals.get(id,{})
		var leader: bool = team.leader==id
		var name_: String = ("队长 " if leader else "")+team.members[id]
		text(Vector2(34,y+19),name_,14,GOLD if leader else PALE,137)
		var area: String = info.get("area","")
		var state := "同图" if area==c.map_key else ("异图" if area else "位置未知")
		if info.get("hp",-1)==0 and info.get("max_hp",0)>0:
			state = "倒地"
		elif area==c.map_key and info.get("hp",0)>0 and shows_support():
			state=blessing_range(c.here,s.people_rows,id)
		text(Vector2(170,y+19),("剑士" if info.get("job",0)==1 and info.get("sex",0)==2 else ROLES.get(info.get("job",0),""))+"  "+state,13,TEAL,105,HORIZONTAL_ALIGNMENT_RIGHT)
		var cap: int = info.get("max_hp",0)
		if cap>0:
			draw_rect(Rect2(35,y+27,143,8),INK)
			draw_rect(Rect2(35,y+27,143.0*clampi(info.hp,0,cap)/cap,8),Color("50ae98") if info.hp*4>cap else Color("d95549"))
			text(Vector2(178,y+37),"%d / %d"%[info.hp,cap],13,PALE,96,HORIZONTAL_ALIGNMENT_RIGHT)
		else:
			text(Vector2(34,y+36),"生命未知",13,DIM,160)

func tick() -> void:
	f = s.field_mouse
	signature_state()
	gains.read(s,Time.get_ticks_msec())
	blocked = ui.modal() or ui.game.view.wardrobe.panel.visible
	picker.tick()
	belt.tick()
	controls["背包"].tooltip_text="物品    ·    V\n行囊  "+ui.bag_usage+"    暂存  "+str(ui.overflow)
	controls["角色"].tooltip_text="人物属性    ·    C"
	if blocked:
		choices.hide()
	strip.visible = true
	rail.visible = true
	rail.tooltip_text = "已满级" if s.live_level>=200 else "经验 %d / %d"%[s.live_xp,s.next_xp]
	var focus: bool=s.live_job==3 and f.focus_enabled and s.hp>0
	meter.visible = (focus or METERS.has(s.live_job) or f.barrier>0)
	if meter.visible:
		var width := (248 if focus else (144 if METERS.has(s.live_job) else 0))+(112 if f.barrier>0 else 0)
		meter.tooltip_text="贯心箭   专注 %d / 3\n站定每秒积 1 格，安全区不蓄力。\n移动每半秒减 1 格，放箭时消耗全部专注。"%f.charge if focus else ""
		if s.live_job==4 and f.divine_enabled:
			meter.tooltip_text=f.divine_tip()
			if f.learned&32:
				width+=158
		if s.live_job==5 and f.combo_enabled:
			meter.tooltip_text=f.combo_tip()
			if f.learned&48:
				width+=84
		meter.position = Vector2(strip_center-width*.5,587)
		meter.size = Vector2(width,30)
	for node in shields+controls.values():
		node.visible = true
	update_party()
	if s.live_job!=last_job:
		last_job = s.live_job
		var heraldry = s.Hud.Relic.Heraldry
		border = heraldry.metal(last_job)
		energy = heraldry.gem(last_job)
		enamel = Color(heraldry.field(last_job).darkened(.45),.95)
		slots.clear()
		var rows: Array = f.SKILLS[last_job]
		for i in rows.size():
			if not rows[i].is_empty():
				slots[i+1] = Rect2(Vector2(slots.size()*56,0),Vector2(50,50))
		choices.size=Vector2(slots.size()*56-6,50)
		choices.position=Vector2(floorf(strip_center-choices.size.x*.5),548)
		strip.size = Vector2(50,50)
		strip.position = Vector2(strip_center-25,649)
		collapse()
	queue_redraw()

func captures(point: Vector2) -> bool:
	if signature.visible and signature.get_rect().has_point(point):
		return true
	if choices.visible and (choices.get_rect().has_point(point) or choices.get_child(0).get_global_rect().has_point(point)):
		return true
	if belt.pick.visible and belt.pick.get_rect().has_point(point):
		return true
	if picker.visible and picker.get_rect().has_point(point):
		return true
	if (point.y>=640 or (point.y>=578 and (point.x<151 or point.x>1129))):
		return true
	if not blocked:
		if meter.visible and meter.get_rect().has_point(point):
			return true
		if roster.visible and roster.get_rect().has_point(point):
			return true
		return strip.get_rect().has_point(point)
	return false

func hunt_hint(no: int) -> bool:
	return no==2 and f.hunt_ready(s.live_job) and not c.maze_floor and not c.temple and not c.tower_floor and s.map_view.noa!=2

func choose(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	choices.accept_event()
	if event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		for no in slots:
			if slots[no].has_point(event.position):
				collapse()
				if hunt_hint(no):
					ui.menu("任务")
				else:
					f.bind_skill(s,no)
				return

func text(point: Vector2,value: String,px: int,tint: Color,w: int,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := get_theme_default_font()
	if preload("res://ui/comfort.gd").large:
		var bigger := mini(px+3,19)
		while bigger>px and font.get_string_size(value,align,-1,bigger).x>w:
			bigger-=1
		px=maxi(px,bigger)
	draw_string_outline(font,point,value,align,w,px,3,Color("071220bb"))
	draw_string(font,point,value,align,w,px,tint)

func jewel(p: Vector2,r: float,color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r]),color)

func frame(rect: Rect2,tint: Color) -> void:
	draw_rect(rect.grow(2),Color("06101ab0"))
	draw_rect(rect,enamel)
	draw_rect(rect,tint,false)
	draw_rect(rect.grow(-3),Color(tint,.26),false)
	for point in [rect.position,rect.end,Vector2(rect.position.x,rect.end.y),Vector2(rect.end.x,rect.position.y)]:
		jewel(point,2.7,tint)

# A polished setting and a baked starburst sit beneath the readable glyph.
# Cache at double resolution, at most one face per class / element / state.
static var medallions := {}

static func medallion(job: int,color: Color) -> Texture2D:
	var key := Vector2i(job,color.to_rgba32())
	if medallions.has(key):
		return medallions[key]
	var image := Image.create(84,84,false,Image.FORMAT_RGBA8)
	var facets: int={1:8,2:12,3:5,4:6,5:4,6:3,90:10}.get(job,8)
	for y in 84:
		for x in 84:
			var p := (Vector2(x,y)-Vector2(41.5,41.5))/42.
			var r := p.length()
			if r>=1.:
				continue
			var a := p.angle()
			var k := cos(float(facets)*a+(.8*r if job==3 else 0.))
			var light := -.37*p.x-.83*p.y
			var shade := .13+.14*r+.075*k*r+.04*light
			var face := INK.lerp(color,shade)
			if r>.72:
				face=face.darkened(.39)
			if r>.8:
				var edge := clampf(.38+.33*light+.22*cos(2.*a+.75)+.09*k,0.,1.)
				face=color.darkened(.8).lerp(color.lightened(.48),edge)
			if r>.89:
				face=face.darkened(.3+.26*light)
			if r>.94:
				face=INK
			var gleam := Vector2((p.x+.23)*2.5,(p.y+.61)*9.)
			face=face.lerp(Color.WHITE,.25*exp(-gleam.length_squared()))
			image.set_pixel(x,y,face)
	image.generate_mipmaps()
	medallions[key]=ImageTexture.create_from_image(image)
	return medallions[key]

func rune(p: Vector2,id: int,tint: Color) -> void:
	draw_texture_rect(medallion(last_job,tint),Rect2(p-Vector2(21,21),Vector2(42,42)),false)
	s.Hud.Relic.Heraldry.glyph(self,last_job,id,p+Vector2(0,1.5),Color("040810"))
	s.Hud.Relic.Heraldry.glyph(self,last_job,id,p,tint.lightened(.15))

func recharge(center: Vector2,left: int,total: int) -> void:
	var ratio := clampf(float(left)/maxi(1,total),0.,1.)
	var start := -PI*.5
	var end := start+TAU*ratio
	draw_circle(center,17,Color("020509ad"),true,-1,true)
	draw_arc(center,16,start,end,40,energy,2.2,true)
	draw_circle(center+Vector2.from_angle(end)*16.,1.6,PALE,true,-1,true)
	text(center+Vector2(-25,6),"%.1f"%[ceilf(left/100.0)*.1],17,PALE,50,HORIZONTAL_ALIGNMENT_CENTER)

func skill(no: int,box: Rect2) -> void:
	var selected: bool = no==f.bound
	var learned: bool = f.learned & (1<<(no-1)) != 0
	var over := box.has_point(ui.game.pointer)
	var cost: int = f.skill_cost[no-1]
	var left: int = f.cooldown_left()
	var id: int = s.live_job*100+no
	var tint: Color = {1:GOLD,2:Color("ff9558"),3:TEAL,4:Color("ffe896"),5:Color("ff879e"),6:energy,90:Color("b8f8ff")}[s.live_job]
	if s.live_job==1 and s.live_sex==2:
		tint=Color("d3e4ef")
	if id in [202,204,206]:
		tint = SKY
	s.Hud.Relic.Heraldry.socket(self,last_job,box.grow(2))
	var p := box.position
	rune(p+Vector2(25,25),id,tint if learned else DIM.darkened(.43))
	var sub: String = f.requirement(s.live_job,no)
	var pin_ms: int=f.pin_left(s) if id==9005 else 0
	if learned:
		sub = "法力 %d"%cost if cost else "点击绑定"
		if s.mp<cost:
			sub = "缺蓝 %d"%(cost-s.mp)
			if not pin_ms:
				draw_rect(box.grow(-2),Color("45070d88"))
		if id==9005 and f.hero_return_enabled:
			sub="点敌"+sub
		if left>0:
			recharge(box.get_center(),left,f.cooldown_ms)
	elif hunt_hint(no):
		sub = "查看领书路线"
		draw_rect(Rect2(p+Vector2(3,24),Vector2(44,23)),Color("301a08ee"))
		text(p+Vector2(3,41),"可领",15,GOLD,44,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		draw_arc(p+Vector2(37,35),4,PI,TAU,16,GOLD,2,true)
		draw_rect(Rect2(p+Vector2(31,35),Vector2(12,9)),GOLD)
		draw_circle(p+Vector2(37,39),1.6,INK)
	if no==1 and learned and f.rune_rank>0:
		text(p+Vector2(29,15),"+%d"%f.rune_rank,13,SKY,22)
	if selected or over:
		draw_arc(box.get_center(),20.,0,TAU,48,energy if selected else PALE,1.65,true)
		for q in 4:
			var a := q*PI*.5
			draw_arc(box.get_center(),21.5,a-.18,a+.18,5,PALE,1.35,true)
	if selected:
		jewel(p+Vector2(25,0),5,border)
		jewel(p+Vector2(25,0),3,energy)
	# The shield belongs only to Sheathe. Keep it off the shared damage
	# preview so it never looks like the fifth skill can grant one too.
	if id==506 and learned and f.combo_enabled:
		var mark:=p+Vector2(40,39)
		var guard:=PackedVector2Array([mark+Vector2(-7,-5),mark+Vector2(0,-8),mark+Vector2(7,-5),mark+Vector2(6,3),mark+Vector2(0,9),mark+Vector2(-6,3)])
		draw_colored_polygon(guard,energy if f.sheath_ready() else INK)
		guard.append(guard[0])
		draw_polyline(guard,PALE if f.sheath_ready() else DIM,1.25,true)
		if f.sheath_ready():
			jewel(mark,3,PALE)
	if pin_ms:
		draw_rect(Rect2(p+Vector2(1,34),Vector2(48,16)),Color("061724ed"))
		text(p+Vector2(1,47),"星钉%.1f"%(ceilf(pin_ms/100.)*.1),12,Color("93ebff"),48,HORIZONTAL_ALIGNMENT_CENTER)
	if over:
		hovered_slot = no
		var lines: PackedStringArray=f.skill_notes(s.live_job,no)
		var width := 374 if ui.game.Comfort.large else 334
		var h := 39+lines.size()*22
		var tip := Rect2(p.x+25-width*.5,p.y-(69 if meter.visible else 35)-h,width,h)
		s.Hud.Relic.plate(self,tip,12,last_job)
		text(tip.position+Vector2(8,25),f.SKILLS[s.live_job][no-1][0]+"  ·  "+sub,15,GOLD,width-16,HORIZONTAL_ALIGNMENT_CENTER)
		for i in lines.size():
			text(tip.position+Vector2(8,47+i*22),lines[i],14,PALE,width-16,HORIZONTAL_ALIGNMENT_CENTER)

func life_hint() -> String:
	if s.hp<=0 or s.hp*4>s.max_hp or f.potion_left(1)>0:
		return ""
	return "生命危急  点击红药" if ui.supply[1]>0 else "生命危急  红药已用完"

func shortcuts(warn: bool) -> void:
	for title in quick:
		var box: Rect2 = quick[title]
		var p := box.position
		s.Hud.Relic.Heraldry.socket(self,last_job,box.grow(2))
		var over := box.has_point(ui.game.pointer)
		if over:
			draw_rect(box.grow(-3),energy,false,1.5)
		var i:=Belt.KEYS.find(title)
		if i>=0:
			belt.paint(i,box,warn)
		else:
			panel_icon(title,p)

func panel_icon(title:String,p:Vector2) -> void:
	if title=="系统":
		for j in 3:
			draw_line(p+Vector2(13,12+j*7),p+Vector2(37,12+j*7),border,2,true)
		if s.invite_party or c.journal.pending:
			jewel(p+Vector2(44,6),6,TEAL)
	else:
		draw_texture_rect(s.Hud.Bronze.icon(title),Rect2(p+Vector2(11,3),Vector2(28,28)),false)
		if title=="背包" and ui.overflow:
			jewel(p+Vector2(45,6),5,GOLD)
	text(p+Vector2(0,46),SHORT_NAMES[title],13,PALE,50,HORIZONTAL_ALIGNMENT_CENTER)

const SKY := Color("9edeff")

func enemy() -> void:
	if not hovered.is_empty():
		s.Hud.Relic.enemy_name(self,hovered,22)
	if not c.target_eid or s.hp<=0:
		return
	var foe = ui.game.actors.get("m"+str(c.target_eid))
	if foe:
		var point: Vector2 = ui.game.view.camera.unproject_position(foe.position)
		for i in 4:
			draw_arc(point,24,i*PI/2+.12,(i+1)*PI/2-.12,16,Color("ffe090"),2,true)

func target_hints() -> PackedStringArray:
	if hovered.is_empty() or not threat.is_empty() or s.hp<=0:
		return PackedStringArray()
	var cell := Vector2i(hovered.x,hovered.y)
	var mask: int = f.within_reach(s,cell)
	var basic := "普攻" if mask & f.BASIC else "接近普攻"
	var skill: String = f.skill_name(s.live_job)
	var left: int = f.cooldown_left()
	var missing: int = f.skill_cost[f.bound-1]-s.mp
	if missing>0:
		skill = "缺蓝 %d"%missing
	elif left>0:
		skill = "冷却 %.1f 秒"%(ceilf(left/100.)*.1)
	elif not mask & f.SKILL:
		skill = "接近"+skill
	return PackedStringArray(["%.1f 格"%Vector2(c.here).distance_to(Vector2(cell)),"左键  "+basic,"右键  "+skill])

func first_hunt_hint() -> String:
	if hovered.is_empty() or s.live_level>=5 or not threat.is_empty() or not f.drops.is_empty() or s.hp*4<=s.max_hp:
		return ""
	var locked: int=f.target if f.mode=="attack" else 0
	return ui.Itinerary.coaching(ui.chart.starter(),hovered,s.live_level,locked)

# A live danger warning always wins over mouse guidance.
func warning_strip() -> void:
	if threat.is_empty():
		var labels := target_hints()
		if not labels.is_empty():
			draw_rect(Rect2(451,53,378,26),Color("07101cda"))
			fitted_label(Vector2(454,71),labels[0],14,PALE,72)
			fitted_label(Vector2(533,71),labels[1],14,GOLD,126)
			fitted_label(Vector2(666,71),labels[2],14,TEAL,160)
			for x in [529,662]:
				jewel(Vector2(x,66),2.5,border)
			var tip:=first_hunt_hint()
			if hovered.get("move",0)==7 and hovered.wind>0 and f.drops.is_empty():
				tip="蛛丝蓄力  ·  靠近织蛛两格内，或退到七格外"
			if not tip.is_empty():
				var tint:=Color("ffba81") if hovered.elite or hovered.level>=s.live_level+3 else TEAL
				draw_rect(Rect2(451,79,378,24),Color("07101cda"))
				fitted_label(Vector2(456,96),tip,14,Color.WHITE if ui.game.Comfort.contrast else tint,368)
		return
	var tint := Color.WHITE if ui.game.Comfort.contrast else Color("ffac77")
	var bar := Rect2(470,54,340,32)
	frame(bar,tint)
	var time := ceili(threat.wind*.5)*.1
	text(Vector2(476,76),"%s   %.1f 秒   ·   走出红格"%[threat.name,time],17,tint,328,HORIZONTAL_ALIGNMENT_CENTER)
	var remain := clampf(float(threat.wind)/threat.duration,0.,1.)
	draw_rect(Rect2(474,81,332.*remain,3),tint)

# The free space between the enemy nameplate and minimap ends above the
# first loot label. This is drawn on the click-through HUD, never a button.
const TOWER_BOX := Rect2(851,19,180,64)

func tower_advice() -> String:
	if c.here.y<=10:
		return "入口平台可阻增援" if c.tower_floor==8 else "入口平台可避震击"
	return "退回入口阻止增援" if c.tower_floor==8 else "退回入口躲避震击"

func tower_warning() -> void:
	var ms: int=c.tower_remaining()
	if not ms or s.hp<=0:
		return
	var safe: bool=c.here.y<=10
	var urgent: bool=not safe and ms<=3000
	var tint := TEAL if safe else (Color("ff9363") if urgent else GOLD)
	if ui.game.Comfort.contrast:
		tint=Color.WHITE
	var p:=TOWER_BOX.position
	frame(TOWER_BOX,tint)
	var mark:=p+Vector2(19,18)
	if safe:
		draw_arc(mark,9,0,TAU,24,tint,1.8,true)
		draw_polyline(PackedVector2Array([mark+Vector2(-5,0),mark+Vector2(-1,4),mark+Vector2(5,-4)]),tint,2.,true)
	else:
		draw_polyline(PackedVector2Array([mark+Vector2(0,-10),mark+Vector2(10,8),mark+Vector2(-10,8),mark+Vector2(0,-10)]),tint,1.8,true)
		draw_line(mark+Vector2(0,-4),mark+Vector2(0,2),tint,2.,true)
		draw_circle(mark+Vector2(0,5),1.2,tint)
	var hazard := "增援号角" if c.tower_floor==8 else "高塔震击"
	text(p+Vector2(34,24),hazard,17,tint,79)
	text(p+Vector2(110,24),"%.1f 秒"%(ceili(ms/100.0)*.1),16,tint,62,HORIZONTAL_ALIGNMENT_RIGHT)
	text(p+Vector2(6,48),tower_advice(),16,PALE,168,HORIZONTAL_ALIGNMENT_CENTER)
	# One segment per second for the last three seconds.
	for i in 3:
		var at:=p+Vector2(8+i*56,55)
		draw_rect(Rect2(at,Vector2(52,3)),Color(tint,.18))
		var fraction:=clampf(ms*.001-i,0.,1.)
		draw_rect(Rect2(at,Vector2(52*fraction,3)),tint if urgent else Color(tint,.72))

func resource_meter() -> void:
	var box := meter.get_rect()
	frame(box,border)
	if last_job==3 and f.focus_enabled and s.hp>0:
		fitted_label(box.position+Vector2(6,20),"贯心箭专注",14,border,89)
		for i in 3:
			var p:=box.position+Vector2(110+24*i,15)
			var full: bool=i<f.charge
			var tint: Color=energy if full else border.darkened(.35)
			var leaf:=PackedVector2Array([p+Vector2(-8,5),p+Vector2(-4,-3),p+Vector2(8,-5),p+Vector2(4,3)])
			draw_colored_polygon(leaf,tint if full else INK)
			leaf.append(leaf[0])
			draw_polyline(leaf,tint,1.3,true)
			if full:
				draw_line(p+Vector2(-6,4),p+Vector2(5,-3),PALE,1.4,true)
		fitted_label(box.position+Vector2(173,20),"%d%%"%f.piercing_percent(),15,energy if f.charge==3 else PALE,67)
	elif METERS.has(last_job):
		var spec: Array = METERS[last_job]
		var count: int = spec[1]
		text(box.position+Vector2(10,20),spec[0],14,border,35)
		for i in count:
			var p := box.position+Vector2(45+90.0*(i+.5)/count,15)
			var tint := energy if i<f.charge else border.darkened(.65)
			match last_job:
				4:
					jewel(p,7,tint)
					jewel(p,3,PALE if i<f.charge else enamel)
				5:
					draw_line(p+Vector2(-4,7),p+Vector2(4,-7),tint,5,true)
				6:
					draw_arc(p,7,0,TAU,25,tint,1.5,true)
					jewel(p,4,tint)
		if last_job==4 and f.divine_enabled and f.learned&32:
			fitted_label(box.position+Vector2(136,20),"祝福 +%d%%  回血 %d%%"%[f.charge*6,f.blessing_heal()],14,energy if f.charge==5 else PALE,153)
		if last_job==5 and f.combo_enabled and f.learned&48:
			fitted_label(box.position+Vector2(136,20),"终结 +%d%%"%f.combo_bonus(),14,PALE if f.charge else DIM,82)
	if f.barrier>0:
		fitted_label(Vector2(box.end.x-108,box.position.y+20),"护盾 %d"%f.barrier,14,PALE,104)

func fitted_label(point: Vector2,value: String,px: int,tint: Color,width: int) -> void:
	var font := get_theme_default_font()
	while px>10 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:
		px -= 1
	text(point,value,px,tint,width,HORIZONTAL_ALIGNMENT_CENTER)

func _draw() -> void:
	hovered_slot = 0
	if not f or not ui.game.active or s.live_job!=last_job:
		return
	var relic = s.Hud.Relic
	party_card()
	var ward_ms: int = f.ward_end-Time.get_ticks_msec()
	if ward_ms>0:
		relic.plate(self,Rect2(15,548,128,28),12,last_job)
		text(Vector2(18,568),"岩脊  −12%%  %.1fs"%(ward_ms*.001),14,GOLD,122,HORIZONTAL_ALIGNMENT_CENTER)
	enemy()
	warning_strip()
	tower_warning()
	var bar := Rect2(91,637,1098,89)
	relic.plate(self,bar,36,last_job)
	relic.Heraldry.rail(self,last_job,bar,strip_center-bar.get_center().x)
	if meter.visible:
		resource_meter()
	relic.orb(self,Vector2(79,645),last_job,1,s.hp,s.max_hp,140)
	relic.orb(self,Vector2(1201,645),last_job,2,s.mp,s.max_mp,140)
	if gains.xp_gain:
		fitted_label(Vector2(156,626),"经验  +%d"%gains.xp_gain,16,TEAL,164)
	if gains.money_gain:
		fitted_label(Vector2(960,626),"AQUA  +%d"%gains.money_gain,16,GOLD,168)
	var pct: float = relic.experience(self,Rect2(150,706,980,8),s.live_level,s.live_xp,s.next_xp,last_job)
	var alert := life_hint()
	if alert.is_empty():
		text(Vector2(156,670),"Lv.%d   %s"%[s.live_level,role_title()],16,relic.accent(last_job),165)
	else:
		text(Vector2(156,670),alert,15,Color("ffac85"),158)
	var detail := rail.tooltip_text
	if s.live_level<200:
		detail += "  %.1f%%"%(pct*100)
	if get_theme_default_font().get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x>164:
		detail = "经验 %.1f%%"%(pct*100)
	text(Vector2(156,691),detail,13,PALE,164)
	shortcuts(not alert.is_empty())
	if slots.has(f.bound):
		var primary:int=f.pattern[0] if f.armed else f.bound
		skill(f.active_slot() if f.cast_seq else primary,strip.get_rect())
		draw_colored_polygon(PackedVector2Array([Vector2(590,641),Vector2(597,636),Vector2(604,641)]),border)
	if choices.visible:
		relic.plate(self,choices.get_rect().grow(10),10,last_job)
		for no in slots:
			var box: Rect2=slots[no]
			box.position+=choices.position
			skill(no,box)
			text(box.position+Vector2(3,14),str(no),12,GOLD,16)
	fitted_label(Vector2(960,669),"左键普攻   右键"+("连击×%d"%f.pattern.size() if f.armed else f.skill_name(last_job)),14,PALE,168)
	fitted_label(Vector2(960,690),"AQUA %d   ·   Esc 菜单"%s.coins,13,border,168)

func role_title() -> String:
	if s.map_view.noa==2:
		return "无职"
	return {16:"魔剑士",35:"冰光法师",38:"元素祭祀",39:"幸运祭司"}.get(s.live_legend,"剑士" if s.live_job==1 and s.live_sex==2 else ROLES[s.live_job])
