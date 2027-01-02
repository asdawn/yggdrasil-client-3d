extends Control
## The item templates are read from the same catalogue as the world.
const Relic = preload("res://ui/relic.gd")
const RoleArt = preload("res://ui/role_art.gd")
const Loot = preload("res://view/loot.gd")
const Art = preload("res://view/journey_art.gd")
static var catalog := {}
const Mark = preload("res://ui/inscription.gd")
const Offhand = preload("res://ui/offhand.gd")
const Icons = preload("res://ui/item_art.gd")
const GemPanel = preload("res://ui/gem_panel.gd")
const FIELD_CHART := 2000051
const GOLD_COIN := 2000052
const PERSONAL := 11
const SHARED := 12
const COUNTER := Vector2i(69,40)
const BAG := 1
const GEAR := 2
const OVERFLOW := 3
const RUNES := 13 # Local catalogue. Every action still uses the original bag slot.
const RunePanel = preload("res://ui/rune_panel.gd")
const DOLL := {1:Vector2(18,64),2:Vector2(18,123),5:Vector2(18,182),8:Vector2(18,241),3:Vector2(303,64),4:Vector2(303,123),6:Vector2(303,182),7:Vector2(303,241),9:Vector2(82,241),10:Vector2(82,64),11:Vector2(239,64)}
var host
var page := BAG
const ORDER_BUTTON := Rect2(135,34,126,24)
const SIZE_BUTTON := Rect2(16,34,111,24)
const Grid=preload("res://ui/pack_grid.gd")
var grid: Grid
var anchored:=false
var grid_note:=""
const CAPTIONS := {BAG:"随身物品",GEAR:"当前穿戴",PERSONAL:"仅本角色存取",SHARED:"同世界角色共用",OVERFLOW:"暂存物品"}
const SORTS := ["原始格位","物品分类","品质优先","等级优先"]
var sort_mode := 0
var sale_selection:={}
var order := []

# The visual order never replaces a physical slot in requests or drag data.
func arrange() -> void:
	order.clear()
	if is_storage() and "field_options" in host and host.field_options&16:
		grid=Grid.new()
		grid.vault_layout(items,template)
		size.y=maxi(365,grid.rows_count*42+108)
		get_parent().custom_minimum_size.y=size.y
		return
	if anchored:
		grid=host.bag_layout
		grid_note=""
		return
	if not can_pack():
		grid=null
		grid_note=""
	elif grid and not grid.matches(items):
		pack_items()
	if grid:
		return
	if not sort_mode or page!=OVERFLOW:
		return
	var rank := {}
	for slot in items:
		var row: Dictionary=items[slot]
		var info := template(row.tpl)
		var grade := Mark.grade(row)
		var lv := int(info.get("req_lv",0))
		match sort_mode:
			1: rank[slot]=int(info.get("kind",0))*10000000+row.tpl
			2: rank[slot]=-grade*10000-int(row.get("plus",0))*300-lv
			3: rank[slot]=-lv*10-grade
	order=range(48)
	order.sort_custom(func(a,b):
		var x: int=rank.get(a,1000000000)
		var y: int=rank.get(b,1000000000)
		return a<b if x==y else x<y)

func can_pack() -> bool:
	return page==BAG and not anchored and not storing() and not trading()

func can_convert() -> bool:
	return can_pack() and is_instance_valid(host) and "can_convert_bag" in host and host.can_convert_bag

func confirm_conversion() -> void:
	if not can_convert() or host.collecting_people or host.char_rev<=0 or has_meta("converting") or has_node("ConvertSatchel"):
		return
	var dialog:=ConfirmationDialog.new()
	dialog.name="ConvertSatchel"
	dialog.title="改用 10×8 多格行囊"
	dialog.dialog_text="按物品实际大小重新整理，放不下会保留原状。\n确认后不能切回单格，旧版终端将无法进入此角色。"
	dialog.ok_button_text="确认转换"
	dialog.cancel_button_text="取消"
	add_child(dialog)
	var cid:int=host.live_cid
	var rev:int=host.map_view.journal.rev
	dialog.confirmed.connect(func():
		if can_convert() and not host.collecting_people and host.live_cid==cid and rev==host.map_view.journal.rev:
			set_meta("converting",true)
			host._move_item(21,BAG,0,BAG,0))
	dialog.close_requested.connect(dialog.queue_free)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

func can_sort() -> bool:
	return page==OVERFLOW

func pack_items() -> void:
	var candidate:=Grid.new()
	grid_note=""
	if candidate.pack(items,template):
		grid=candidate
	else:
		grid=null
		grid_note="10×8 排不下，已保留全部物品"

func toggle_grid(repack:=false) -> void:
	if not can_pack():
		return
	if grid and not repack:
		grid=null
		grid_note=""
	else:
		pack_items()
	armed=-1
	arrange()
	unhover()
	refresh()

# Same 50 ms cadence and cell radius as night.BasicProfile.
static func profile(tpl: int,job: int,weapon_reach:=false) -> Vector2:
	# Older gates used the original class even for a cross-class basic weapon.
	if weapon_reach:
		match Offhand.base(tpl):
			1001: return Vector2(20,1.75)
			1002: return Vector2(20,6.)
			1003: return Vector2(20,5.)
	if tpl==1074040:
		return Vector2(22,6.8)
	match Offhand.base(tpl):
		1021: return Vector2(24,2.05)
		1022: return Vector2(17,5.)
		1023: return Vector2(22,6.8)
		1005: return Vector2(17,1.5)
		1004: return Vector2(21,5.2)
	return Vector2(20,{2:5.,3:6.,4:5.,6:5.}.get(job,1.75))

var rune_tier := 0
var equipped := {}
var figure
var rack
var worn_slot:=0
var hover := -1
var hover_tab := -1
var armed := -1
var feedback := ""
var incoming := {}
var engraving := []
var shine_time := 0.0
var action := Button.new()
var salvage := Button.new()
var swap_side := Button.new()
var chosen_side := 0
var preview := ConfirmationDialog.new()
var gems := GemPanel.new()
var quoted := {}
var items := {}
var selected := -1
var main := {}
var hero := 1
var on_slot: Callable

static func template(tpl: int) -> Dictionary:
	if Mark.Elven.extended(tpl):
		var row := Mark.Elven.row(tpl)
		return {"name":("大型护身符·" if Mark.Elven.charm(tpl) else "纹片·")+row.label,"kind":4}
	if catalog.is_empty():
		load_catalog()
	return catalog.get(tpl,{})

static func load_catalog() -> void:
	if catalog.is_empty():
		var file := FileAccess.open("res://settings/items.toml",FileAccess.READ)
		if not file:
			return
		var current := {}
		# The first lookup can happen on a combat click. Avoid a file length
		# query and a disk read for each line of the equipment catalogue.
		for raw in file.get_as_text().split("\n",false):
			var line := raw.strip_edges()
			if line=="[[item]]":
				current = {}
			elif line.begins_with("id = "):
				catalog[int(line.substr(5))] = current
			elif line.begins_with("name = "):
				current.name = line.get_slice('"',1)
			elif line.begins_with("effect = ") or line.begins_with("source = ") or line.begins_with("suit_effect = "):
				current[line.get_slice(" ",0)]=line.get_slice('"',1)
			elif line.begins_with("need_") or line.get_slice(" ",0) in ["tint","outfit","sex","family"] or line.begins_with("slot = ") or line.begins_with("alt_slot = ") or line.begins_with("kind = ") or line.begins_with("job = ") or line.begins_with("req_lv = ") or line.begins_with("skill = "):
				current[line.get_slice(" ",0)] = int(line.get_slice(" ",2))

const POTENCY := {2100001:132,2100002:800,2100003:2400,2100011:60,2100012:240,2100013:600}

func stored_book_hint(tpl: int) -> String:
	var info:=template(tpl)
	if info.get("kind")!=5 or info.get("job")!=host.live_job:
		return ""
	var no:=int(info.get("skill",0))%100
	if no<2 or no>4 or not (host.field_mouse.books&(1<<(no-1))):
		return ""
	return "无需取回 · "+("可绑定右键" if host.field_mouse.learned&(1<<(no-1)) else "Lv.%d 可绑定右键"%((no-1)*10))

static func potion_hint(tpl: int) -> String:
	if not POTENCY.has(tpl):
		return ""
	var life := group(tpl)==1
	return "%s +%d  ·  同类冷却 %d 秒"%["生命" if life else "法力",POTENCY[tpl],5 if life else 4]

# Only a shortcut may pick another stack. Never substitute for a clicked item.
static func choose_potion(rows: Array, kind: int, need: int, iid:=0) -> Dictionary:
	var pick := {}
	var best := 0
	if need<=0 or kind not in [1,2]:
		return pick
	for row in rows:
		if row.box!=BAG or group(row.tpl)!=kind or row.get("qty",1)<1:
			continue
		if iid:
			if row.iid==iid:
				return row
			continue
		var value: int = POTENCY[row.tpl]
		if value==best:
			var bound := int(row.get("bound",0)!=0)
			var prev := int(pick.get("bound",0)!=0)
			if bound<prev or (bound==prev and row.slot>=pick.slot):
				continue
		elif (best>=need and (value<need or value>best)) or (best<need and value<best):
			continue
		pick=row
		best=value
	return pick

static func group(tpl: int) -> int:
	if tpl>=2100001 and tpl<=2100003:
		return 1
	if tpl>=2100011 and tpl<=2100013:
		return 2
	return 0

# -1 is unsupported, 0 keeps the original price wire for potions and main
# hands. Regional sales need the exact instance revision. Prices come from Q19.
static func sale_revision(item: Dictionary,field_sales: bool,extended:=false) -> int:
	if item.get("box")!=BAG or item.get("bound",0) or item.get("qty",0)<1:
		return -1
	if item.get("sell",0)>0:
		return item.rev
	var tpl:=int(item.tpl)
	var family:=int(template(tpl).get("family",tpl/1000))
	if group(tpl) or tpl==1074040 or (extended and tpl==2100030):
		return 0
	if extended and field_sales and item.get("rev",0)>0:
		if tpl in range(2000001,2000013) or tpl in range(2000021,2000024) or tpl in range(2000031,2000037):
			return item.rev
		if (family in range(1011,1017) or family in range(1031,1036) or family in range(1041,1046) or family in range(1051,1056) or family in range(1061,1065)) and tpl%1000 in range(1,201) and item.qty==1 and item.get("grade",0) in range(1,8) and item.get("max_dur",0)==1000 and item.get("dur",-1) in range(0,1001):
			return item.rev
	if tpl%1000 not in range(1,201):
		return -1
	if family in range(1001,1007) or family in range(1021,1024):
		return 0
	if not field_sales or item.qty!=1 or item.get("rev",0)<=0 or item.get("plus",0) or item.get("r1",0) or item.get("r2",0):
		return -1
	if item.get("max_dur",0)!=1000 or item.get("dur",-1)<0 or item.dur>1000:
		return -1
	var quality:=int(item.get("grade",0))
	if family in range(1011,1016):
		return item.rev if quality==1 else -1
	if family==1064:
		return item.rev if quality==2 else -1
	if family in [1061,1062] or family in range(1031,1036) or family in range(1041,1046) or family in range(1051,1056):
		return item.rev if quality in [1,2] else -1
	return -1

static func sale_name(item: Dictionary) -> String:
	var title: String=template(item.tpl).get("name","物品")
	if template(item.tpl).get("kind",0)!=1:
		return title
	return Mark.NAMES[Mark.grade(item)]+"·"+title+(" +%d"%item.plus if item.get("plus",0) else "")

static func can_wear(tpl: int, job: int, jobless := false) -> bool:
	if tpl==1090001:
		return job in [1,90]
	if job==90:
		job=1
	var item := template(tpl)
	return item.get("kind",0)==1 and item.get("slot",0)==1 and (item.get("job",0) in [0,job] or (jobless and item.get("job",0) in [1,2,3,4,5]))

func setup(s, is_vault: bool, panel: Panel) -> void:
	host = s
	page = PERSONAL if is_vault else BAG
	size = Vector2(368,416)
	mouse_exited.connect(unhover)
	action.focus_mode = Control.FOCUS_NONE
	action.pressed.connect(activate)
	s.Hud.style(action)
	panel.add_child(action)
	salvage.focus_mode = Control.FOCUS_NONE
	salvage.text = "拆解"
	salvage.visible = false
	salvage.pressed.connect(preview_salvage)
	s.Hud.style(salvage)
	panel.add_child(salvage)
	swap_side.focus_mode = Control.FOCUS_NONE
	swap_side.text = "换一侧"
	swap_side.visible = false
	swap_side.pressed.connect(change_side)
	s.Hud.style(swap_side)
	panel.add_child(swap_side)
	preview.title = "拆解装备"
	preview.ok_button_text = "确认拆解"
	preview.cancel_button_text = "保留装备"
	preview.confirmed.connect(confirm_salvage)
	preview.canceled.connect(func(): quoted.clear())
	add_child(preview)
	add_child(gems)

func layout_actions(y: float) -> void:
	var both:=salvage.visible and swap_side.visible
	var panel:=action.get_parent()
	if panel and panel.has_meta("close"):
		var close:=panel.get_meta("close") as Button
		close.size.x=68 if both else 120
	salvage.position = Vector2(109 if both else 161,y)
	salvage.size = Vector2(56 if both else 80,36)
	swap_side.position = Vector2(174 if both else 161,y)
	swap_side.size = Vector2(67 if both else 80,36)
	var paired := salvage.visible or swap_side.visible
	action.position = Vector2(250 if paired else 172,y)
	action.size = Vector2(118 if paired else 196,36)

func equip_slot(item: Dictionary) -> int:
	var info := template(item.tpl)
	var primary: int = info.get("slot",0)
	var alternate: int = info.get("alt_slot",0)
	if not alternate:
		return primary
	if item.box==GEAR:
		return item.slot
	if item.box==BAG and selected==item.slot and chosen_side in [primary,alternate]:
		return chosen_side
	return alternate if equipped.has(primary) and not equipped.has(alternate) else primary

func change_side() -> void:
	if not swap_side.visible or not items.has(selected):
		return
	var item: Dictionary = items[selected]
	var info := template(item.tpl)
	chosen_side = info.alt_slot if equip_slot(item)==info.slot else info.slot
	refresh()

func powder_yield(item: Dictionary) -> int:
	return Mark.salvage_powder(item,host.guard_salvage_enabled)

func can_salvage(item: Dictionary) -> bool:
	if item.get("box")!=BAG or (Mark.field_accessory(item) and not host.accessories_enabled):
		return false
	if Offhand.known(item.get("tpl",0)) and not host.offhand_enabled:
		return false
	return page==BAG and not trading() and not storing() and host.floor_id==0 and host.map_view.map_key in host.map_view.chart.CITIES and powder_yield(item)>0

func returns_offhand(item: Dictionary) -> bool:
	if not host.offhand_enabled or not equipped.has(2) or template(item.tpl).get("slot")!=1:
		return false
	return item.get("box",0)==GEAR or (page==BAG and not Offhand.matches(item.tpl,equipped[2].tpl))

func preview_salvage() -> void:
	var item: Dictionary = items.get(selected,{})
	if item.is_empty() or not current(item) or not can_salvage(item):
		return
	quoted = item.duplicate()
	var binding := "角色绑定" if item.get("bound",0) else "未绑定"
	var note := "装备和孔内纹片都会消失，不可撤销。" if item.get("r1",0) else "装备会消失，不可撤销。"
	preview.dialog_text = "%s · %s +%d   Lv.%d\n获得刻纹粉 ×%d（%s），免费。\n%s"%[Mark.NAMES[Mark.grade(item)],template(item.tpl).get("name","装备"),item.get("plus",0),item.tpl%1000,powder_yield(item),binding,note]
	preview.popup_centered()

func confirm_salvage() -> void:
	var item := quoted
	quoted = {}
	if item.is_empty() or not current(item) or not can_salvage(item) or selected!=item.slot:
		return
	host._move_item(13,BAG,item.slot,item.get("bound",0),powder_yield(item))

func is_storage() -> bool:
	return page in [PERSONAL,SHARED]

func storing() -> bool:
	return is_instance_valid(host) and is_instance_valid(host.vault) and not host.vault.is_queued_for_deletion()

func trading() -> bool:
	return is_instance_valid(host) and host._latest_page("left")!=null and host._latest_page("left").get_meta("title") in ["商店","武器店","装备店"]

func tabs() -> Array:
	if is_storage():
		return ["个人仓库","账号共享"]
	if storing():
		return ["行囊","装备"]
	var out := ["行囊","装备","仓库","刻纹"]
	if host.cells.any(func(i):return i.box==OVERFLOW):
		out.append("暂存")
	return out

# Match the authoritative destination, including a merge that consumes the
# source ID. Do not predict stack capacity or change quantities on the client.
func received_stack(rows: Array) -> Dictionary:
	if incoming.is_empty() or not storing():
		return {}
	var source := incoming
	if rows.any(func(row):return row.box==source.box and row.iid==source.iid):
		return {}
	incoming = {}
	if page==GEAR:
		return {}
	for row in rows:
		if row.box!=page or row.tpl!=source.tpl or row.bound!=source.bound:
			continue
		if row.iid==source.iid and row.qty==source.qty:
			return {"slot":row.slot,"text":("已取回" if page==BAG else "已存入")+" ×%d"%row.qty}
		var before: Dictionary=items.get(row.slot,{})
		if before.get("iid",0)==row.iid and row.rev>before.rev and row.qty==before.qty+source.qty:
			return {"slot":row.slot,"text":"已合叠  %d + %d → %d"%[before.qty,source.qty,row.qty]}
	return {}

func update_items(rows: Array, job: int) -> void:
	var receipt := received_stack(rows)
	if page in [RUNES,OVERFLOW] and storing():
		page = BAG
		selected = -1
		unhover()
	var previous := selected
	var old: Dictionary = items.get(selected,{})
	var old_piece: Dictionary=equipped.get(worn_slot,{})
	items.clear()
	equipped.clear()
	hero = job
	selected = -1
	for item in rows:
		if item.box==GEAR:
			equipped[item.slot] = item
		if item.box==page:
			var slot: int = items.size() if page==OVERFLOW else item.slot
			items[slot] = item
			if not old.is_empty() and old.iid==item.iid:
				selected = slot
	if page!=OVERFLOW or not trading():
		sale_selection.clear()
	else:
		var retained:={}
		for row in items.values():
			if sale_selection.get(row.iid)==[row.rev,row.qty,row.get("sell",0)]:
				retained[row.iid]=sale_selection[row.iid]
		sale_selection=retained
	if page==OVERFLOW and items.is_empty():
		page = BAG
		update_items(rows,job)
		return
	var was_anchored:=anchored
	anchored=page==BAG and is_instance_valid(host) and "sized_bag" in host and host.sized_bag
	if anchored and has_meta("converting"):
		remove_meta("converting")
	if was_anchored!=anchored:
		grid=null
		unhover()
	if anchored and not host.bag_layout:
		items.clear()
		receipt={}
		selected=-1
		armed=-1
	if worn_slot and (page!=BAG or not receipt.is_empty() or old_piece.is_empty() or not current(old_piece)):
		worn_slot=0
	var old_hand := main
	main = equipped.get(1,{})
	if page==RUNES:
		if Mark.rune(main.get("r1",0)) and old_hand.get("r1",0)!=main.r1:
			rune_tier = Mark.Elven.index(main.r1)/6
		items = RunePanel.catalogue(rows,rune_tier)
		if previous>=0 and old_hand.get("r1",0)==main.get("r1",0) and old_hand.get("r2",0)==main.get("r2",0):
			selected = previous
		else:
			selected = RunePanel.preferred(main,items,job)
			feedback = ""
	arrange()
	if not engraving.is_empty() and (not items.has(selected) or engraving!=etch_version(items[selected])):
		engraving.clear()
		feedback = ""
	set_process(not Icons.Loot.Comfort.reduced and (page!=RUNES or (page==RUNES and main.get("plus",0)>0) or items.values().any(func(row):return row.get("plus",0)>0)))
	if selected<0 and not worn_slot:
		chosen_side = 0
		selected = -1 if items.is_empty() else int(items.keys().min())
		armed = -1
		feedback = ""
	if not receipt.is_empty():
		selected = receipt.slot
		feedback = receipt.text
		armed = -1
	if is_instance_valid(host):
		gems.observe(rows)
		sync_figure()
		if rack and rack.visible!=rack_enabled() and is_inside_tree():
			host._place_panels()
		refresh()
	queue_redraw()

func sync_figure() -> void:
	# The 2D client uses this panel too, without the 3D asset library.
	var game=host.get_parent() if host is Node else null
	if page not in [GEAR,BAG] or not game or not game.has_method("live_avatar") or not game.active:
		if figure:
			figure.queue_free()
			figure=null
		return
	if not figure:
		figure=load("res://assets/equipment_preview.gd").new()
		add_child(figure)
	if not rack:
		rack=load("res://assets/equipment_rack.gd").new()
		rack.setup(self)
		get_parent().add_child(rack)
		rack.hide()
	# The wardrobe consumes the same snapshot after the bag has been updated.
	sync_portrait.call_deferred(game)

func sync_portrait(game) -> void:
	if figure and is_inside_tree() and not is_queued_for_deletion() and game.active:
		figure.sync(game)
		if rack:
			rack.queue_redraw()
		queue_redraw()

func rack_enabled() -> bool:
	return page==BAG and figure!=null and not storing() and not trading() and (not anchored or grid!=null)

func show_rack() -> bool:
	if not rack:
		return false
	var active:=rack_enabled()
	if active!=rack.visible:
		rack.visible=active
		position.y=rack.HEIGHT if active else 0
		get_parent().custom_minimum_size.y=(354 if active else 402)+position.y
		get_parent().get_parent().scroll_vertical=0
		if not active:
			worn_slot=0
		if figure:
			figure.dragging=false
	return active

func select_worn(slot: int) -> void:
	if not rack or not rack.visible or not equipped.has(slot) or not current(equipped[slot]):
		return
	selected=-1
	worn_slot=slot
	chosen_side=0
	armed=-1
	engraving.clear()
	feedback=""
	refresh()

func switch(index: int) -> void:
	sale_selection.clear()
	incoming = {}
	if is_storage():
		page = [PERSONAL,SHARED][index]
	elif index==2:
		host._visit_vault()
		return
	else:
		page = [BAG,GEAR,0,RUNES,OVERFLOW][index]
		if page==RUNES and Mark.rune(main.get("r1",0)):
			rune_tier = Mark.Elven.index(main.r1)/6
	selected = -1
	worn_slot=0
	unhover()
	armed = -1
	feedback = ""
	host._sync_bag()

func unhover() -> void:
	hover = -1
	hover_tab = -1
	queue_redraw()

func rect_for(slot: int) -> Rect2:
	if grid:
		return Grid.pixels(grid.boxes[slot],is_storage()) if grid.boxes.has(slot) else Rect2()
	if page==RUNES:
		return RunePanel.rect(slot)
	if page==GEAR:
		if figure and figure.actor:
			return figure.slot_rect(slot)
		return Rect2(DOLL[slot],Vector2(47,47))
	if not order.is_empty():
		slot=order.find(slot)
	return Rect2(Vector2(17,61)+Vector2(slot%8,floori(slot/8.0))*42,Vector2(39,39))

func at(point: Vector2) -> int:
	if grid:
		return grid.cells.get(Grid.index(point,grid.rows_count,grid.columns),-1)
	if page==RUNES:
		return RunePanel.hit(point)
	if page==GEAR:
		for id in DOLL:
			if rect_for(id).has_point(point):
				return id
	else:
		var col := floori((point.x-17)/42.0)
		var row := floori((point.y-61)/42.0)
		if col>=0 and col<8 and row>=0 and row<6:
			return row*8+col if order.is_empty() else order[row*8+col]
	return -1

func tab_rect(i: int,count: int) -> Rect2:
	var width := 336.0/count
	return Rect2(16+i*width,0,width-3,32)

static func enhancement_hint(item: Dictionary) -> String:
	if not GemPanel.eligible(item):
		return ""
	var level := int(item.get("plus",0))
	var id := GemPanel.needed(level)
	if not id:
		return "强化已满 +15"
	return "升至 +%d 需要 %s ×1，右击宝石可直接强化"%[level+1,template(id).name]

func dig_label(row: Dictionary) -> String:
	var at: Vector2i = row.dig_site
	return "%s  (%d, %d)"%[host.map_view.TITLE.get(row.dig_map,row.dig_map),at.x,at.y]

func storage_hint(item: Dictionary) -> String:
	if page==GEAR:
		return "请先关闭仓库并卸下装备"
	if page==BAG:
		if not may_store(item,false):
			return "起装、任务物或绑定限制"
		if item.get("bound",0):
			return "请点左侧「个人仓库」再存入" if host.vault.page==SHARED else "仅存个人仓，仍绑定本角色"
	if template(item.tpl).get("kind",0)==1:
		return "保留强化、耐久和刻纹"
	return "整叠移动 · 同类能放下时优先合叠"

func _get_tooltip(point: Vector2) -> String:
	var tip:=item_tooltip(point)
	var row:Dictionary=items.get(at(point),{})
	if row.has("tpl") and (GemPanel.Art.stone(row.tpl) or row.tpl==GemPanel.Art.ADD):
		tip=GemPanel.Art.effect(row.tpl)+"\n右键选择装备，或拖到目标装备上"
	if row.has("tpl") and page!=RUNES and template(row.tpl).get("kind")!=1:
		var name_:String=template(row.tpl).get("name","物品")
		if not tip.begins_with(name_):
			tip=(name_+"\n"+tip).strip_edges()
	return tip

func item_tooltip(point:Vector2) -> String:
	if can_sort() and ORDER_BUTTON.has_point(point):
		return "按%s整理暂存物品"%SORTS[(sort_mode+1)%SORTS.size()]
	if page==GEAR and figure and figure.actor and figure.RESET.has_point(point):
		return "恢复初始角度"
	if page==GEAR and figure and figure.contains(point,at(point)):
		return "按住左键拖动旋转 · 双击复位"
	var gear:Dictionary=items.get(at(point),{})
	if gear.has("tpl") and page!=RUNES and template(gear.tpl).get("kind")==1:
		return gear_tip(gear)
	if trading() and not gear.is_empty():
		if gear.get("sell",0)>0:
			return sale_name(gear)+"\n整组收购 %d AQUA"%[gear.sell*gear.qty]+("\n点选或取消选择" if page==OVERFLOW else "\n拖到商店出售")
		return sale_name(gear)+("\n拖到左侧货架出售" if sale_revision(gear,host.field_sales_enabled,(host.field_options&32)!=0)>=0 else "\n绑定或不可出售")
	if page==BAG or is_storage():
		if can_pack() and SIZE_BUTTON.has_point(point):
			if can_convert():
				return "改为按尺寸占格的 10×8 行囊。需确认，物品放不下不会转换。"
			return "返回原格位显示" if grid else "按物品尺寸试排 10×8 行囊。\n只改变显示，不改变服务器容量。"
		if page==SHARED and (tab_rect(1,2).has_point(point) or Rect2(17,34,110,24).has_point(point)):
			return "同一账号在本世界的角色都可存取，绑定物品不能共享"
		if storing() and items.has(at(point)):
			return storage_hint(items[at(point)])
	if page in [BAG,GEAR] and not storing() and not trading():
		var row: Dictionary = items.get(at(point),{})
		if group(row.get("tpl",0)):
			return potion_hint(row.tpl)
		if row.get("tpl")==FIELD_CHART:
			return dig_label(row)+"  ·  到达后右键挖掘"
		if row.get("tpl")==2000010:
			return "古树林、腐化林地的魔兽掉落，精英更常见。\n迈锡尼铁匠 · 林羽材 ×3、刻纹粉 ×4 和 10,000 AQUA\n"+"可打造 80 级披风，基础护甲 +13。"
		if host.pattern_enabled and row.get("tpl",0)==2000009:
			return "迈锡尼铁匠 · 3 份残片和 2 份刻纹粉可制作一张配方券"
		if host.pattern_enabled and row.get("tpl",0) in range(2000021,2000024):
			return "迈锡尼铁匠 · 1 张券和 2 份刻纹粉可兑换一组纹片"
		if row.get("tpl")==GOLD_COIN:
			return "右键兑换 1000 AQUA"
		return equipment_hint(row)
	return ""

const NEED:=["need_str","need_agi","need_vit","need_spi"]
static func requirements(data:Dictionary) -> String:
	var parts:=PackedStringArray()
	for i in 4:
		if data.get(NEED[i],0):
			parts.append(["力量","敏捷","体力","精神"][i]+" "+str(data[NEED[i]]))
	var owner:String={1:"男圣骑士",2:"女剑士",3:"男法师",4:"女精灵",5:"女神官",6:"男刺客"}.get(int(data.get("outfit",0))/1000,"通用")
	if data.has("suit_effect"):
		owner={1:"女剑士 / 魔剑士",2:"女法师" if data.sex==2 else "男法师",3:"女精灵",4:"女神官"}.get(data.job,"通用")
	elif data.get("outfit",0)/1000==3:
		owner="法师"
	return owner+("  ·  "+"   ".join(parts) if not parts.is_empty() else "")

func gear_tip(row:Dictionary) -> String:
	var data:=template(row.tpl)
	var slot:=int(data.get("slot",0))
	var dims:=Grid.footprint(row.tpl,data)
	var lines:PackedStringArray=[sale_name(row),"%s    Lv.%d    %d×%d"%[Icons.SLOTS[slot] if slot in range(1,12) else "装备",int(data.get("req_lv",row.tpl%1000)),dims.x,dims.y]]
	if slot in [1,3,4,5,6,7,11]:
		var val:=Mark.stat(row,slot)
		var change:=val-Mark.stat(equipped.get(slot,{}),slot)
		lines.append(("%s  +%d"%["攻击力" if slot==1 else "防御力",val])+("    对比已穿 %+d"%change if change and row.get("box")==BAG else ""))
	if row.get("max_dur",0):
		lines.append("耐久   %d / %d"%[row.dur,row.max_dur])
	lines.append("角色绑定" if row.get("bound",0) else ("穿戴绑定" if binds_on_wear(row) else "未绑定"))
	for key in ["r1","r2"]:
		if row.get(key,0)>0:
			lines.append("镶嵌   "+str(template(row[key]).get("name","纹片")))
	if data.get("outfit",0):
		lines.append(requirements(data))
		var worn:=0
		var low:=15
		for index in range(3,8):
			var piece:Dictionary=equipped.get(index,{})
			if piece.get("dur",0)>0 and template(piece.tpl).get("outfit",0)==data.outfit:
				worn+=1
				low=mini(low,piece.get("plus",0))
		var total:=0 if worn<5 else (20 if low>=15 else (15 if low>=9 else 5))
		lines.append("同系列 %d/5   会心与防御成功率 +%d%%"%[worn,total])
		lines.append("全套 +5%   全部 +9 合计 15%   +15 合计 20%")
	if data.has("suit_effect"):
		if not data.get("outfit",0):
			var count:=0
			for index in [1,4,11]:
				var worn_item:Dictionary=equipped.get(index,{})
				if worn_item.get("tpl",0) in [1090001,1090002,1090003] and worn_item.get("dur",0)>0:
					count+=1
			lines.append("%s   诺文 %d/3"%[requirements(data),count])
		lines.append(("五件 · " if data.get("outfit",0) else "")+data.suit_effect)
		lines.append("仅卓越 / 传说   ·   可混穿")
	if data.has("source"):
		lines.append(data.effect+"  ·  "+data.source+" 更易掉落")
	if row.tpl==1090001:
		lines.append("装备解锁亡灵一闪（冷却 60 秒）")
	var rolled:=int(row.get("traits",0))
	var mods:=PackedStringArray()
	for i in 7:
		var v:=(rolled>>(i*3))&7
		if v:
			mods.append(["幸运","吸血","回血","回蓝","减伤","反伤","击昏"][i]+" +"+str(v)+("" if i==0 else "%"))
	if not mods.is_empty():
		lines.append("  ·  ".join(mods))
	if row.get("addition",0):
		lines.append("追加   +%d / 16"%row.addition)
	if GemPanel.eligible(row):
		for n in [1,2]:
			var gem:int=row.get("j%d"%n,0)
			lines.append("宝石孔 %d    "%n+(template(gem).name+"    "+GemPanel.Art.effect(gem) if gem else "空"))
	var note:=equipment_hint(row)
	if row.get("dur",0)>0:
		note=note.replace("装备攻击 +%d"%Mark.stat(row,1),"").replace("护甲 +%d"%Mark.stat(row,slot),"").replace("\n   空孔","\n空孔").strip_edges()
	if not note.is_empty():
		lines.append(note)
	if trading() and row.get("sell",0)>0:
		lines.append("收购价 %d AQUA  ·  "%(row.sell*row.qty)+("点选批量出售" if page==OVERFLOW else "拖到商店出售"))
	elif trading():
		lines.append("拖到商店出售" if sale_revision(row,host.field_sales_enabled,(host.field_options&32)!=0)>=0 else "不可出售")
	return "\n".join(lines)

static func hover_card(value:String,row:Dictionary) -> Control:
	if not row.has("tpl"):
		return null
	var root:=HBoxContainer.new()
	root.add_theme_constant_override("separation",10)
	var info:=template(row.tpl)
	var tint:=Color(Mark.COLORS[Mark.grade(row)]) if info.get("kind")==1 else Icons.GOLD
	if ResourceLoader.exists("res://assets/item_preview.gd"):
		var model=load("res://assets/item_preview.gd").new()
		model.setup(row.tpl,tint,info)
		root.add_child(model)
	var card:=VBoxContainer.new()
	card.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	root.add_child(card)
	var parts:=value.split("\n",true,1)
	for i in parts.size():
		var label:=Label.new()
		label.text=parts[i]
		label.add_theme_color_override("font_color",tint if i==0 else Color("f3e5cb"))
		label.add_theme_font_size_override("font_size",18 if i==0 else 15)
		card.add_child(label)
	var panel:=PanelContainer.new()
	var bg:=StyleBoxFlat.new()
	bg.bg_color=Color("110f0df6")
	bg.border_color=tint.darkened(.25)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(5)
	bg.set_content_margin_all(13)
	bg.shadow_size=6
	bg.shadow_color=Color(0,0,0,.45)
	panel.add_theme_stylebox_override("panel",bg)
	panel.add_child(root)
	return panel

func _make_custom_tooltip(value:String) -> Control:
	return hover_card(value,items.get(at(get_local_mouse_position()),{}))

func accessory_line(row: Dictionary) -> String:
	var value:=Mark.accessory_bonus(row)
	if value.x==0:
		return "饰品已损坏，加成暂停"
	var stat:="生命" if row.tpl/1000==1061 else "法力"
	return stat+"上限 +%d"%value.x+("   幸运 +%d"%value.y if value.y else "")

func equipment_hint(row: Dictionary) -> String:
	if host.accessories_enabled and Mark.field_accessory(row):
		var ring: bool=row.tpl/1000==1061
		var hint:=accessory_line(row)
		if ring:
			hint+="\n两枚戒指可叠加，也可佩戴同款"
		else:
			hint+="\n提高上限不会增加技能消耗"
		if row.get("box")==BAG:
			var dest:=equip_slot(row)
			if host.live_level<row.tpl%1000:
				hint+="\n需要达到 %d 级"%[row.tpl%1000]
			elif equipped.has(dest):
				var change:=Mark.accessory_bonus(row)-Mark.accessory_bonus(equipped[dest])
				hint+="\n替换%s   %s上限 %+d   幸运 %+d"%[Icons.SLOTS[dest],("生命" if ring else "法力"),change.x,change.y]
		return hint
	if host.offhand_enabled and Offhand.known(row.get("tpl",0)):
		return Offhand.tooltip(main,row,host)
	if not row.is_empty() and template(row.tpl).get("slot",0)==1:
		var broken: bool=row.get("max_dur",0)>0 and row.get("dur",0)<=0
		var stats := profile(0 if broken else row.tpl,hero,host.weapon_reach_enabled)
		var hint := "普攻间隔 %.2f 秒   射程 %.2f 格"%[stats.x*.05,stats.y]
		if returns_offhand(row):
			hint+="\n副手会一同收回行囊。空间不足时两件都保留原位。"
		if row.get("max_dur",0)>0:
			hint+="\n"+("已损坏，攻击加成暂停" if row.get("dur",0)<=0 else "装备攻击 +%d"%Mark.stat(row,1))
			var sockets := Mark.sockets(row)
			if not sockets.is_empty():
				hint+="   "+sockets
		if binds_on_wear(row):
			hint+="\n首次穿戴绑定，之后仅可存入个人仓库"
		if row.get("box")==BAG and not main.is_empty() and can_wear(row.tpl,hero,host.map_view.noa==2):
			var old := profile(host.main_tpl,hero,host.weapon_reach_enabled)
			hint+="\n换装变化  间隔 %+.2f 秒   射程 %+.2f 格"%[(stats.x-old.x)*.05,stats.y-old.y]
		return (hint+"\n"+enhancement_hint(row)).strip_edges()
	var detail:=enhancement_hint(row)
	if not row.is_empty() and row.get("max_dur",0)>0:
		var slot: int=template(row.tpl).get("slot",0)
		if slot in [3,4,5,6,7,11]:
			var armour: String="已损坏，护甲加成暂停" if row.get("dur",0)<=0 else "护甲 +%d"%Mark.stat(row,slot)
			if binds_on_wear(row):
				armour+="\n首次穿戴绑定，之后仅可存入个人仓库"
			return (armour+"\n"+detail).strip_edges()
	return detail

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse:
		return
	hover = at(event.position)
	if page==GEAR and figure and figure.actor and figure.handle(event,hover):
		unhover()
		accept_event()
		return
	hover_tab = -1
	var count := tabs().size()
	for i in count:
		if tab_rect(i,count).has_point(event.position):
			hover_tab = i
	var sizing := can_pack() and SIZE_BUTTON.has_point(event.position)
	var sorting := can_sort() and ORDER_BUTTON.has_point(event.position)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if sizing or sorting or hover_tab>=0 or items.has(hover) else Control.CURSOR_ARROW
	if page==GEAR and figure and figure.actor and figure.RESET.has_point(event.position):
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	elif page==GEAR and figure and figure.contains(event.position,hover):
		mouse_default_cursor_shape=Control.CURSOR_DRAG
	queue_redraw()
	if not event is InputEventMouseButton or event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		return
	accept_event()
	if not event.pressed:
		return
	grid_note=""
	if sizing and event.button_index==MOUSE_BUTTON_LEFT:
		if can_convert():
			confirm_conversion()
		else:
			toggle_grid()
		return
	if sorting and event.button_index==MOUSE_BUTTON_LEFT:
		sort_mode=(sort_mode+1)%SORTS.size()
		arrange()
		unhover()
		return
	if page==RUNES and Rect2(247,314,97,28).has_point(event.position):
		var x: float = event.position.x
		if x<=275 or x>=316:
			rune_tier = posmod(rune_tier+(-1 if x<=275 else 1),6)
			selected = -1
			engraving.clear()
			unhover()
			host._sync_bag()
		return
	if hover_tab>=0 and event.button_index==MOUSE_BUTTON_LEFT:
		switch(hover_tab)
	elif items.has(hover):
		if page==OVERFLOW and trading() and event.button_index==MOUSE_BUTTON_LEFT:
			var row: Dictionary=items[hover]
			if sale_selection.has(row.iid):
				sale_selection.erase(row.iid)
			elif row.get("sell",0)>0 and not row.get("bound",0):
				sale_selection[row.iid]=[row.rev,row.qty,row.sell]
		select(hover)
		if event.button_index==MOUSE_BUTTON_RIGHT and not storing() and not (page==OVERFLOW and trading()):
			activate()

func select(slot: int) -> void:
	worn_slot=0
	if selected!=slot:
		chosen_side=0
	selected = slot
	engraving.clear()
	armed = -1
	feedback = ""
	if page==BAG and on_slot.is_valid():
		on_slot.call(items[slot])
	refresh()

func _get_drag_data(point: Vector2):
	if page==GEAR and figure and figure.dragging:
		return null
	var slot := at(point)
	if not items.has(slot) or page in [OVERFLOW,RUNES] or (trading() and (page!=BAG or sale_revision(items[slot],host.field_sales_enabled,(host.field_options&32)!=0)<0)):
		return null
	select(slot)
	var item: Dictionary = items[slot]
	var preview := Label.new()
	preview.text = "  "+str(template(item.tpl).get("name","物品"))+"  "
	preview.add_theme_stylebox_override("normal",host.Hud.button_style(Color("102030"),Icons.GOLD))
	preview.add_theme_color_override("font_color",Icons.GOLD)
	set_drag_preview(preview)
	var data:={"inventory":self,"item":item}
	if grid:
		var i:=Grid.index(point,grid.rows_count,grid.columns)
		data.layout=grid
		data.offset=Vector2i(i%grid.columns,i/grid.columns)-grid.boxes[slot].position
	return data

func grid_target(point: Vector2,data: Dictionary) -> Rect2i:
	var i:=Grid.index(point)
	if i<0 or not grid or data.get("layout")!=grid or not grid.boxes.has(data.item.slot):
		return Rect2i()
	var target: Rect2i=Grid.area(i,grid.boxes[data.item.slot].size)
	target.position-=data.offset
	return target

func gem_target(item: Dictionary,dest: int) -> bool:
	return not storing() and GemPanel.Art.is_gem(item.tpl) and items.has(dest) and template(items[dest].tpl).get("kind",0)==1

func swap_target(slot: int,target: Rect2i) -> Dictionary:
	if not anchored or not (host.sized_ops&1):
		return {}
	var row: Dictionary=items.get(grid.swap_slot(slot,target),{})
	return row if not row.is_empty() and current(row) else {}

func worn_target(point:Vector2,data:Dictionary) -> Rect2i:
	if not rack_enabled() or data.get("rack")!=rack or not data.has("item") or data.item.box!=GEAR or not current(data.item):
		return Rect2i()
	if not grid:
		var cell:=at(point)
		return Grid.area(cell,Vector2i.ONE) if cell>=0 and not items.has(cell) else Rect2i()
	if data.get("layout")!=grid or not anchored:
		return Rect2i()
	var cell:=Grid.index(point)
	return Grid.area(cell,Grid.footprint(data.item.tpl,template(data.item.tpl))) if cell>=0 else Rect2i()

func _can_drop_data(point: Vector2,data) -> bool:
	if not data is Dictionary or not data.has("inventory") or not is_instance_valid(data.inventory):
		return false
	var dest := at(point)
	if not data.inventory.current(data.item):
		return false
	if anchored and not grid:
		return false
	if data.has("layout") and data.inventory.grid!=data.layout:
		return false
	if data.inventory==self and data.has("rack"):
		queue_redraw()
		var box:=worn_target(point,data)
		return box.has_area() and (not grid or grid.fits(-1,box))
	if data.inventory==self and is_storage():
		return false
	if data.inventory==self and (grid or data.has("layout")):
		if not grid or data.get("layout")!=grid:
			return false
		queue_redraw()
		var target:=grid_target(point,data)
		if gem_target(data.item,dest) or not swap_target(data.item.slot,target).is_empty():
			return true
		return grid.fits(data.item.slot,target) and (not anchored or target!=grid.boxes[data.item.slot])
	if dest<0 and not ((anchored or is_storage()) and Grid.index(point,grid.rows_count if grid else 6,grid.columns if grid else 8)>=0):
		return false
	if data.inventory==self:
		return page==BAG and data.item.slot!=dest
	if not storing():
		return false
	if is_storage():
		return data.item.box==BAG and may_store(data.item,page==SHARED)
	return page==BAG and data.inventory.is_storage()

func _drop_data(point: Vector2,data) -> void:
	if not _can_drop_data(point,data):
		return
	if data.inventory==self and data.has("rack"):
		var anchor:=worn_target(point,data).position
		host._move_item(3,GEAR,data.item.slot,BAG,anchor.x+Grid.COLS*anchor.y)
		unhover()
		return
	if data.inventory==self:
		if gem_target(data.item,at(point)):
			var target: Dictionary=items[at(point)]
			if not GemPanel.eligible(target):
				feedback = "此物品不能强化或需要修理"
			elif not GemPanel.accepts(data.item.tpl,target):
				feedback = "已达 +15" if target.get("plus",0)>=15 else "宝石档位不符"
			else:
				gems.open(data.item,target)
			queue_redraw()
			return
		if grid:
			var target:=grid_target(point,data)
			if anchored:
				host._move_item(1,BAG,data.item.slot,BAG,target.position.x+target.position.y*Grid.COLS,swap_target(data.item.slot,target))
			else:
				grid.place(data.item.slot,target)
			unhover()
			return
		host._move_item(1,BAG,data.item.slot,BAG,at(point))
	else:
		data.inventory.select(data.item.slot)
		data.inventory.feedback = "已选中，请点击下方按钮确认"
		data.inventory.queue_redraw()

func current(item: Dictionary) -> bool:
	if not is_instance_valid(host) or host.collecting_people:
		return false
	for row in host.cells:
		if row.box==item.box and row.slot==item.slot and row.iid==item.iid and row.get("rev",0)==item.get("rev",0):
			return true
	return false

const GUARD_GEAR := [1076110,1077110,1078110]

# The same templates also exist as unbound regional drops in grades 2 and 3.
static func field_guard(tpl: int,grade: int) -> bool:
	return grade==6 and tpl in [1077155,1078195]

static func binds_on_wear(item: Dictionary) -> bool:
	if item.get("bound",0):
		return false
	return item.tpl in [1073022,1074040,Mark.FEATHER_CLOAK] or item.tpl in GUARD_GEAR or field_guard(item.tpl,item.get("grade",0))

static func personal_gear(tpl: int,grade: int) -> bool:
	if tpl==Mark.FEATHER_CLOAK:
		return grade==1
	if tpl==1074040:
		return grade in [0,1]
	if Mark.ordinary_field_gear(tpl,grade) or tpl==1073022 or (tpl in GUARD_GEAR and grade==6) or field_guard(tpl,grade):
		return true
	if tpl%1000<1 or tpl%1000>200:
		return false
	match tpl/1000:
		1006: return grade==1
		1076: return grade in [1,2]
		1064,1077: return grade==2
		1078: return grade==3
	return false

static func may_store(item: Dictionary,shared: bool) -> bool:
	var id: int = item.tpl
	if id in [1090001,1090002,1090003] or (id>=1131100 and id<=1180200):
		return item.get("grade",0) in [5,7] and (not item.get("bound",0) or not shared)
	if id>=1101001 and id<=1212200:
		return not item.get("bound",0) or not shared
	if id==2100030:
		return not item.get("bound",0)
	if GemPanel.Art.is_gem(id) or id==2100030:
		return not shared or not item.get("bound",0)
	if Mark.Elven.extended(id):
		return not item.get("bound",0) or (not shared and item.bound==1)
	if item.get("bound",0):
		if id in [2000003,2000004,2000008,2000009,2000010,2000011] or id in range(2000021,2000024) or id in range(2000031,2000037):
			return not shared and item.bound==1 and not (item.get("grade",0) or item.get("plus",0) or item.get("dur",0) or item.get("max_dur",0) or item.get("r1",0) or item.get("r2",0))
		return not shared and item.bound==1 and (id==2000050 or personal_gear(id,item.get("grade",0)))
	return (id>=1001001 and id<1090000 and id not in [1071001,1072001]) or (id>=2000001 and id<=2000036) or id==2000050 or (id>=2100001 and id<=2100021)

func etch_version(item: Dictionary) -> Array:
	var powder: Dictionary={} if item.tpl==2000008 else Mark.Elven.pick(host.cells,2000008)
	return [item.iid,item.get("rev",0),item.get("bound",0),item.get("stack_qty",item.get("qty",0)),main.get("iid",0),main.get("rev",0),Mark.Elven.identity(powder)]

func etch_preview(item: Dictionary) -> String:
	var clearing: bool=item.tpl==2000008
	var dust: Dictionary=item if clearing else Mark.Elven.pick(host.cells,2000008)
	var powder: String="绑定粉" if dust.get("bound",0) else "未绑粉"
	if clearing:
		return powder+" ×1，清空不返还纹片"
	var piece: String="绑定片" if item.get("bound",0) else "未绑片"
	return piece+" ×1 + "+powder+" ×1，主手绑定"

static func missing_stats(info:Dictionary,stats:Array) -> Array:
	var missing:=[]
	for i in 4:
		missing.append(maxi(0,int(info.get(NEED[i],0))-int(stats[i])))
	return missing

func command(item: Dictionary) -> Array:
	var tpl: int = item.tpl
	var info := template(tpl)
	if page==OVERFLOW:
		return ["点选要出售的物品",false] if trading() else ["取回至行囊",true]
	if is_storage():
		return ["确认取回行囊",true]
	if storing():
		if page!=BAG:
			return ["先关闭仓库",false]
		var shared: bool = host.vault.page==SHARED
		if not may_store(item,shared):
			if shared and may_store(item,false):
				return ["绑定物品不可共享",false]
			return ["不可存入仓库",false]
		return ["确认存入"+("共享页" if shared else "个人仓"),true]
	if trading():
		if page!=BAG or sale_revision(item,host.field_sales_enabled,(host.field_options&32)!=0)<0:
			return ["绑定物品不可出售" if item.get("bound",0) else "药商不收此物品",false]
		return [("出售 · %d AQUA"%(item.sell*item.qty)) if item.get("sell",0) else "出售物品",true]
	if page==GEAR or (page==BAG and item.get("box",0)==GEAR):
		if returns_offhand(item):
			return ["卸下主手和副手",true]
		return ["卸下到行囊",true]
	if page==BAG and tpl==2100030:
		return ["使用回城卷轴",true] if host.map_view.map_key not in ["royalia","sylvan","arcana"] else ["已在城内",false]
	if page==BAG and tpl==FIELD_CHART:
		if item.dig_map!=host.map_view.map_key:
			return ["请前往 "+dig_label(item),false]
		return ["右键挖掘" if host.map_view.here==item.dig_site else "寻路至藏宝点",true]
	if tpl==2000050:
		return ["王都导师处重配属性",false]
	if tpl==2000003:
		return ["3 份绑定碎片可在王都铁匠处合成" if item.get("bound",0)==1 else "合成需角色绑定的碎片",false]
	if page==BAG and tpl==2000010:
		return ["查看铁匠 · 林羽披风" if host.feather_enabled else "迈锡尼铁匠 · 林羽披风",host.feather_enabled]
	if page==BAG and host.pattern_enabled and (tpl==2000009 or tpl in range(2000021,2000024)):
		return ["查看铁匠 · 纹片配方",true]
	if page==BAG and tpl==GOLD_COIN:
		return ["兑换 1000 AQUA",true]
	if page==BAG and GemPanel.Art.is_gem(tpl):
		return ["宝石强化",true]
	if Mark.Elven.charm(tpl):
		return ["行囊中第一枚自动生效",false]
	if Mark.rune(tpl) or tpl==2000008:
		if page==RUNES and tpl in [main.get("r1",0),main.get("r2",0)]:
			return ["已刻入主手",false]
		if page==RUNES and item.get("qty",0)==0:
			return ["暂无刻纹粉" if tpl==2000008 else "尚无这枚纹片",false]
		if page==BAG and not Mark.Elven.usable(item):
			return ["此材料无法刻纹",false]
		var problem := Mark.problem(host,tpl,main)
		if problem!="":
			return [problem,false]
		var label := "清除" if tpl==2000008 else "刻入"
		return [("确认" if engraving==etch_version(item) else "预览")+label+"  %d AQUA"%Mark.fee(tpl,main),true]
	if group(tpl)>0:
		return ["使用一瓶",true]
	if info.get("kind")==5:
		return ["查看技能",true]
	if info.get("kind")!=1 or not info.has("slot"):
		return ["材料",false]
	if info.has("suit_effect") and item.get("grade",0) not in [5,7]:
		return ["需要卓越或传说品质",false]
	if (info.get("job",0) not in [0,1 if hero==90 else hero] and not can_wear(tpl,hero,host.map_view.noa==2)):
		return ["职业不符",false]
	if info.get("sex",0) and info.sex!=host.live_sex and not (host.live_legend==35 and hero==2 and int(info.get("outfit",0))/1000==3):
		return ["性别不符",false]
	if info.get("outfit",0) and missing_stats(info,host.stat_now).max()>0:
		return ["属性不足 · "+requirements(info),false]
	if info.get("req_lv",1)>host.live_level:
		return ["等级不足",false]
	if host.offhand_enabled and Offhand.known(tpl) and not Offhand.matches(main.get("tpl",0),tpl):
		return ["需配"+Offhand.WEAPON[Offhand.base(tpl)],false]
	if binds_on_wear(item):
		return ["确认穿戴并绑定" if armed==item.iid else "穿戴 · 将绑定",true]
	if returns_offhand(item):
		return ["换装并收副手",true]
	var destination := equip_slot(item)
	var label: String = Icons.SLOTS[destination] if info.has("alt_slot") else "装备"
	return [("替换" if equipped.has(destination) else "穿戴")+label,true]

func marked_sales() -> Array:
	if page!=OVERFLOW or sale_selection.is_empty() or not trading():
		return []
	return items.values().filter(func(row):return sale_selection.get(row.iid)==[row.rev,row.qty,row.get("sell",0)])

func refresh() -> void:
	var cmd := command(items[selected]) if items.has(selected) else ["未选择物品",false]
	if rack:
		rack.queue_redraw()
	if worn_slot and equipped.has(worn_slot):
		cmd=command(equipped[worn_slot])
	var marked:=marked_sales()
	if not marked.is_empty():
		var total:=0
		for row in marked:
			total+=int(row.sell)*int(row.qty)
		cmd=["出售 %d 组 · %d AQUA"%[marked.size(),total],true]
	action.text = cmd[0]
	action.disabled = not cmd[1]
	salvage.visible = items.has(selected) and can_salvage(items[selected])
	swap_side.visible = page==BAG and items.has(selected) and cmd[1] and not storing() and not trading() and template(items[selected].tpl).has("alt_slot")
	layout_actions(action.position.y)
	if not quoted.is_empty() and (not salvage.visible or quoted.slot!=selected or not current(quoted)):
		quoted.clear()
		preview.hide()
	queue_redraw()

func activate() -> void:
	var marked:=marked_sales()
	if not marked.is_empty():
		host._direct_sale(marked)
		return
	if worn_slot:
		if rack and rack.visible and equipped.has(worn_slot) and not storing() and not trading() and current(equipped[worn_slot]) and command(equipped[worn_slot])[1]:
			host._unequip_gear(worn_slot)
		return
	if not items.has(selected):
		return
	var item: Dictionary = items[selected]
	if not current(item) or not command(item)[1]:
		return
	var info := template(item.tpl)
	if page==OVERFLOW:
		host._move_item(10,3,item.slot,0,0)
	elif is_storage():
		host.satchel.incoming = item
		host._move_item(9,page,item.slot,BAG,0)
	elif storing():
		host.vault.incoming = item
		host._move_item(8,BAG,item.slot,host.vault.page,0)
	elif trading():
		host._ask_sale(item)
	elif page==GEAR:
		host._unequip_gear(item.slot)
	elif item.tpl==2100030:
		host._use_scroll(item)
	elif item.tpl==FIELD_CHART:
		if host.map_view.here==item.dig_site:
			host._move_item(16,BAG,item.slot,0,0)
		else:
			host._server_move(item.dig_site)
			host.field_mouse.notice("正在前往 "+dig_label(item)+"，抵达后右键挖掘")
	elif host.feather_enabled and item.tpl==2000010:
		host._push_panel("林羽披风")
	elif host.pattern_enabled and (item.tpl==2000009 or item.tpl in range(2000021,2000024)):
		host._push_panel("纹片配方")
		if is_instance_valid(host.guard_forge) and host.guard_forge.has_method("from_item"):
			host.guard_forge.from_item(item.tpl)
	elif item.tpl==GOLD_COIN:
		host._move_item(17,BAG,item.slot,0,0)
	elif page==BAG and GemPanel.Art.is_gem(item.tpl):
		gems.open(item)
	elif Mark.rune(item.tpl) or item.tpl==2000008:
		if engraving!=etch_version(item):
			engraving = etch_version(item)
			feedback = etch_preview(item)
			refresh()
			return
		host._move_item(12 if item.tpl==2000008 else 11,BAG,item.slot,GEAR,1,main)
		engraving.clear()
		feedback = ""
		refresh()
	elif group(item.tpl)>0:
		host._drink(group(item.tpl),item.iid)
	elif info.get("kind")==5:
		host._push_panel("技能")
	elif info.get("kind")==1:
		if binds_on_wear(item) and armed!=item.iid:
			armed = item.iid
			feedback = "点下方确认，绑定后不能共享或出售"
			refresh()
			return
		host._move_item(2,BAG,item.slot,GEAR,equip_slot(item))
		armed = -1

func line(at_: Vector2, value: String, color: Color, px:=15, width:=340,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(ThemeDB.fallback_font,at_,value,align,width,px,color)

func draw_portrait() -> void:
	var role: String = {1:"warrior_m",2:"mage_f",3:"archer_f",90:"hero"}.get(hero,"warrior_m")
	var portrait := RoleArt.portrait(RoleArt.card(hero,host.live_sex if host and "live_sex" in host else 0,host.live_legend if host and "live_legend" in host else 0))
	var center := Vector2(184,173)
	if portrait:
		RoleArt.framed(self,portrait,center,202,Icons.GOLD)
	else:
		portrait = Loot.Plates.get_tex("art/portrait/"+role+".png")
		if not portrait:
			return
		var dims := Vector2(portrait.get_size())*minf(174.0/portrait.get_width(),216.0/portrait.get_height())
		draw_texture_rect(portrait,Rect2(center-dims*.5,dims),false)

func draw_doll() -> void:
	Relic.trim(self,hero,Vector2(184,173),197 if figure and figure.actor else 220)
	if figure and figure.actor:
		figure.paint(self,Relic.accent(hero))
		line(Vector2(122,52),"拖动旋转",Icons.GOLD,13,125,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		draw_portrait()
	for id in DOLL:
		draw_slot(id)
		var tint:Color=Icons.PALE if items.has(id) else Icons.FAINT
		if figure and figure.actor:
			figure.label(self,id,Icons.SLOTS[id],tint)
		else:
			line(rect_for(id).position+Vector2(-4,56),Icons.SLOTS[id],tint,12,55,HORIZONTAL_ALIGNMENT_CENTER)

func draw_slot(id: int) -> void:
	var item: Dictionary = items.get(id,{})
	Icons.tile(self,rect_for(id),item,template(item.tpl) if not item.is_empty() else {},id if page==GEAR else 0,id==selected,id==hover)
	if page==OVERFLOW and not item.is_empty() and sale_selection.has(item.iid):
		var box:=Rect2(rect_for(id))
		draw_rect(box,Icons.MINT,false,2.0)
		draw_rect(Rect2(box.position,Vector2(14,14)),Icons.MINT)
		draw_polyline(PackedVector2Array([box.position+Vector2(2,7),box.position+Vector2(6,11),box.position+Vector2(12,3)]),Color.BLACK,2.0)

func _notification(what: int) -> void:
	if what==NOTIFICATION_DRAG_END and grid:
		queue_redraw()

func draw_placement() -> void:
	var data=get_viewport().gui_get_drag_data()
	if not data is Dictionary or data.get("inventory")!=self or data.get("layout")!=grid:
		return
	var point:=get_local_mouse_position()
	if data.has("rack"):
		var target:=worn_target(point,data)
		var shown:=target.intersection(Rect2i(0,0,Grid.COLS,Grid.ROWS))
		if shown.has_area():
			var ink:Color=Icons.MINT if grid.fits(-1,target) else Color("f0775d")
			draw_rect(Grid.pixels(shown),Color(ink,.27))
			draw_rect(Grid.pixels(shown),ink,false,2)
		return
	var box:=grid_target(point,data)
	if not box.has_area():
		return
	var dest:=at(point)
	var tint:=Icons.MINT if grid.fits(data.item.slot,box) else Color("f0775d")
	var other:=swap_target(data.item.slot,box)
	if gem_target(data.item,dest):
		box=grid.boxes[dest]
		tint=Icons.GOLD
	elif not other.is_empty():
		tint=Icons.MINT
		var back:=Grid.pixels(Rect2i(grid.boxes[data.item.slot].position,grid.boxes[other.slot].size))
		draw_rect(back,Color(Icons.GOLD,.2))
		draw_rect(back,Icons.GOLD,false,2)
		line(back.position+Vector2(0,21),"互换",Icons.GOLD,14,int(back.size.x),HORIZONTAL_ALIGNMENT_CENTER)
	var visible_box:=box.intersection(Rect2i(0,0,Grid.COLS,Grid.ROWS))
	if visible_box.has_area():
		var bounds:=Grid.pixels(visible_box)
		draw_rect(bounds,Color(tint,.23))
		draw_rect(bounds,tint,false,2)

func draw_detail(item: Dictionary) -> void:
	var info := template(item.tpl)
	var slot := equip_slot(item)
	var worn: bool=item.get("box",0)==GEAR
	Icons.tile(self,Rect2(23,334,48,48),item,info)
	var name_: String = info.get("name","物品")
	var status := " 已绑定" if item.get("bound",0) else ""
	var title := name_+"   ×"+str(item.get("qty",1))+status
	var ink := Icons.GOLD
	if slot>0:
		var g := Mark.grade(item)
		title = "%s·%s +%d%s"%[Mark.NAMES[g],name_.trim_prefix("金·").trim_prefix("白·").trim_prefix("传·"),item.get("plus",0),status]
		ink = Color(Mark.COLORS[g])
	line(Vector2(83,338),title,ink,15,264)
	var extra := "右击使用" if group(item.tpl) else "选择下方操作"
	if slot>0 and slot<Icons.SLOTS.size():
		extra = Icons.SLOTS[slot]+"   Lv."+str(info.get("req_lv",1))
		if item.get("max_dur",0)>0:
			extra += "   耐久 %d/%d"%[item.get("dur",0),item.max_dur]
	if is_storage() or storing():
		extra=storage_hint(item)
	elif trading():
		extra = "确认报价后成交" if command(item)[1] else "商人不收此物品"
	elif item.tpl==FIELD_CHART:
		extra = dig_label(item)
	elif item.tpl==GOLD_COIN:
		extra = "右击兑换，每枚 1000 AQUA"
	elif GemPanel.Art.is_gem(item.tpl):
		extra = "目标等级 %s · 不占孔"%GemPanel.RANGES.get(item.tpl,GemPanel.Art.effect(item.tpl))
	if Mark.Elven.charm(item.tpl) and not storing():
		extra = Mark.Elven.row(item.tpl).effect
	var is_rune: bool = Mark.rune(item.tpl) or item.tpl==2000008
	if is_rune and page==BAG and not trading() and not storing():
		extra = Mark.effect(item.tpl,main.get("r1",0))
	var book_hint := stored_book_hint(item.tpl) if page==OVERFLOW else ""
	if page==OVERFLOW:
		extra = "右击取回行囊"
		if "sized_bag" in host and host.sized_bag:
			var dims:=Grid.footprint(item.tpl,info)
			extra="占用 %d×%d   ·   右击直接取回"%[dims.x,dims.y]
		if not book_hint.is_empty() and host.field_mouse.SKILLS.has(host.live_job):
			var slot_no:=int(info.skill)%100
			extra = "已领书  ·  "+host.field_mouse.SKILLS[host.live_job][slot_no-1][0]
	var prohibited:=storing() and page==BAG and not may_store(item,host.vault.page==SHARED)
	if trading() and page in [BAG,OVERFLOW]:
		extra="收购 %d AQUA · 每件 %d"%[item.sell*item.qty,item.sell] if item.get("sell",0) else "商店不收此物品"
	line(Vector2(83,361),extra,Color("ffa480") if prohibited else Icons.FAINT,14,267)
	var other: Dictionary = equipped.get(slot,{})
	var compare := potion_hint(item.tpl)
	if item.tpl==FIELD_CHART:
		compare = "右击寻路，抵达坐标后再右击挖掘"
	if page==BAG and GemPanel.Art.is_gem(item.tpl) and not trading() and not storing():
		compare = "右击选择装备，或拖到行囊装备上"
	if page==BAG and not worn and not other.is_empty():
		compare = "已穿  "+str(template(other.tpl).get("name","装备"))
		if slot==1 and can_wear(item.tpl,hero,host.map_view.noa==2):
			compare += "  攻击 %+d"%(Mark.stat(item,slot)-host.field_mouse.bonus)
		elif (slot>=3 and slot<=7) or (slot==11 and GemPanel.eligible(item)):
			compare = "护甲 %d    换装 %+d"%[Mark.stat(item,slot),Mark.stat(item,slot)-Mark.stat(other,slot)]
		elif other.get("max_dur",0)>0:
			compare += "  耐久 %d/%d"%[other.dur,other.max_dur]
	elif is_storage():
		compare = "取回后才能装备或使用"
	elif page==GEAR and storing():
		compare = "关闭仓库后可更换装备"
	elif worn and GemPanel.eligible(item) and slot!=1:
		compare = "护甲 +%d    "%Mark.stat(item,slot)+"右击卸下"
	elif worn:
		compare = "右击卸下，需留出行囊空间"
	elif info.get("kind")==5:
		compare = "达到对应等级后绑定技能"
	elif page==BAG and slot:
		compare = "护甲 +%d    当前部位空闲"%Mark.stat(item,slot) if slot!=1 and GemPanel.eligible(item) else "当前部位空闲"
	if Mark.Elven.charm(item.tpl):
		compare = "入库暂停生效" if page!=BAG else ("正在生效  ·  同类不叠加" if Mark.Elven.active(host.cells)==item.slot else "仅行囊中格号最小的一枚生效")
	if is_rune and page==BAG and not main.is_empty() and not trading() and not storing():
		compare = template(main.tpl).get("name","主手")+"  "+Mark.sockets(main)
	elif slot==1 and (worn or item.get("r1",0)!=0):
		var socket_line := Mark.sockets(item)
		if socket_line!="":
			compare = socket_line
	if page in [GEAR,BAG] and not storing() and not trading() and host.offhand_enabled:
		if Offhand.known(item.tpl):
			compare=Offhand.summary(main,item,host)
		elif returns_offhand(item):
			compare="同时收回副手，需留出行囊空间"
	if host.accessories_enabled and Mark.field_accessory(item) and page in [BAG,GEAR] and not trading() and not storing():
		compare=accessory_line(item)
	if slot and item.get("max_dur",0)>0 and item.dur==0:
		compare = "装备已损坏，请到铁匠处修理"
	if page==OVERFLOW:
		compare = "点选多组物品，再点出售" if trading() else book_hint
		if compare.is_empty():
			compare = "已保存，重新登录后仍可取回" if host.locker_total else "本场暂存，关服前请取回"
	if not feedback.is_empty() and hover in [-1,selected]:
		compare = feedback
	line(Vector2(83,384),compare,Icons.MINT,14,267)

func _process(delta: float) -> void:
	if not is_visible_in_tree() or Icons.Loot.Comfort.reduced:
		return
	shine_time += delta
	if shine_time>=.05:
		shine_time = 0.0
		queue_redraw()

func _draw() -> void:
	if not is_instance_valid(host):
		return
	var titles := tabs()
	for i in titles.size():
		var box := tab_rect(i,titles.size())
		var enabled: bool = page==([PERSONAL,SHARED] if is_storage() else [BAG,GEAR,0,RUNES,OVERFLOW])[i]
		draw_rect(box,Relic.accent(hero).darkened(.72) if enabled else (Color("41322a") if hover_tab==i else Color("1c1714")))
		if enabled:
			draw_rect(Rect2(box.position.x,30,box.size.x,2),Relic.accent(hero))
		line(box.position+Vector2(0,22),titles[i],Icons.GOLD if enabled else Icons.FAINT,16,int(box.size.x),HORIZONTAL_ALIGNMENT_CENTER)
	if page==RUNES:
		if items.size()==7:
			RunePanel.paint(self)
		return
	var caption: String = CAPTIONS.get(page,"")
	if page==OVERFLOW and host.locker_total>items.size():
		caption = "按拾取顺序显示，取回后补位"
	if anchored:
		caption="随身行囊 10×8"
	var sortable:=can_sort()
	var caption_end := int(ORDER_BUTTON.position.x)-8 if sortable else 227
	if can_pack():
		draw_rect(SIZE_BUTTON,Color("53402a") if SIZE_BUTTON.has_point(get_local_mouse_position()) else Color("302921"))
		draw_rect(SIZE_BUTTON,Icons.MINT if grid else Icons.GOLD,false,1)
		line(Vector2(16,51),"改用 10×8" if can_convert() else ("返回单格" if grid else "多格试排"),Icons.MINT if grid else Icons.GOLD,14,111,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		line(Vector2(17,52),caption,Icons.FAINT,14,caption_end-17)
	if sortable:
		var over := ORDER_BUTTON.has_point(get_local_mouse_position())
		draw_rect(ORDER_BUTTON,Color("53402a") if over else Color("302921"))
		draw_rect(ORDER_BUTTON,Icons.GOLD,false,1)
		var label: String="整理 · "+SORTS[sort_mode]
		line(ORDER_BUTTON.position+Vector2(0,17),label,Icons.GOLD,14,int(ORDER_BUTTON.size.x),HORIZONTAL_ALIGNMENT_CENTER)
	var amount := "%d / %d"%[items.size(),11 if page==GEAR else 48]
	if anchored and not grid:
		line(Vector2(17,162),"行囊位置异常，请重新登录",Icons.GOLD,16,334,HORIZONTAL_ALIGNMENT_CENTER)
		return
	if grid:
		amount=("%d / 48 格" if is_storage() else "%d / 80 格")%grid.cells.size()
	if page==OVERFLOW:
		amount = "共 %d 件"%maxi(items.size(),host.locker_total)
	var count_x := int(ORDER_BUTTON.end.x)+8 if sortable else 235
	line(Vector2(count_x,52),amount,Icons.GOLD,14,348-count_x,HORIZONTAL_ALIGNMENT_RIGHT)
	if page==GEAR:
		draw_doll()
	elif grid:
		for i in grid.rows_count*grid.columns:
			if not grid.cells.has(i):
				Icons.tile(self,Grid.pixels(grid.cell_box(i),is_storage()),{},{})
		for id in items:
			draw_slot(id)
		if is_storage():
			var info:="旧仓超出容量，请先取回" if grid.rows_count>6 else "拖至右侧行囊，再确认取回"
			line(Vector2(17,grid.rows_count*42+82),info if feedback.is_empty() else feedback,Icons.MINT,14,334,HORIZONTAL_ALIGNMENT_CENTER)
			return
		draw_placement()
		var viewed: Dictionary=items.get(hover,items.get(selected,{}))
		var hint:="10×8 行囊" if anchored else "10×8 试排"
		if not viewed.is_empty():
			var dims: Vector2i=grid.boxes[viewed.slot].size
			hint="占用 %d×%d"%[dims.x,dims.y]
		var help:="拖动仅试排，使用与穿戴生效"
		if anchored:
			help="拖动调整位置，松开后保存"
			if worn_slot and viewed.is_empty():
				help="将上方装备拖到空格卸下"
			if storing():
				help="拖至仓库后点击存入确认"
			elif trading():
				help="拖到左侧货架出售"
		line(Vector2(17,345),hint+"    "+help,Icons.MINT,14,334,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		for i in 48:
			draw_slot(i)
	if page in [BAG,GEAR] or is_storage():
		var msg:=grid_note if not grid_note.is_empty() else feedback
		if not msg.is_empty():
			draw_rect(Rect2(13,327 if grid else 273,342,30),Color("211711"))
			line(Vector2(16,347 if grid else 293),msg,Icons.GOLD,14,338,HORIZONTAL_ALIGNMENT_CENTER)
		return
	Relic.plate(self,Rect2(11,312,346,92),17)
	var index := hover if items.has(hover) else selected
	if items.has(index):
		draw_detail(items[index])
	elif worn_slot and equipped.has(worn_slot):
		draw_detail(equipped[worn_slot])
	else:
		var hint := "可从左侧仓库取回物品" if storing() else "去城外击杀怪物，点掉落标签拾取"
		if is_storage():
			hint = "绑定物品请存入「个人仓库」" if page==SHARED else "选择行囊物品，在右侧确认存入"
		if page==GEAR:
			hint = "在行囊中右击装备穿戴"
		elif page==BAG and rack and rack.visible:
			hint="上拖穿戴，下拖卸装，右键也可操作"
		line(Vector2(18,362),hint,Icons.FAINT,15,330,HORIZONTAL_ALIGNMENT_CENTER)
	if not grid_note.is_empty():
		draw_rect(Rect2(80,365,272,26),Color("211711"))
		line(Vector2(83,384),grid_note,Icons.GOLD,14,267)
