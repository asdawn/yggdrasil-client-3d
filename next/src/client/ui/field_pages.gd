extends RefCounted
const Hud = preload("res://ui/field_hud.gd")
const Bag = preload("res://ui/satchel.gd")

static func button(sheet: Control,title: String,y: int,action: Callable,enabled:=true) -> Button:
	var btn := Button.new()
	btn.position = Vector2(16,y)
	btn.size = Vector2(330,38)
	btn.text = title
	Hud.style(btn)
	btn.disabled = not enabled
	btn.pressed.connect(action)
	sheet.add_child(btn)
	sheet.custom_minimum_size.y = maxi(sheet.custom_minimum_size.y,y+52)
	return btn

# Display only. Never estimate or restart the cooldown from a change in tier.
const TRAINING_LEVELS := [10,35,80,140,180]
const HAND_VALUES := [25,100,400,1200,3000]
const JOB_VALUES := [50,250,1000,4000,12000]

static func paint_training(s) -> void:
	s.skill_training.visible=s.field_mouse.training_enabled
	s.job_training.visible=s.job_training_enabled
	if s.skill_training.visible:
		paint_tier(s,s.skill_training,HAND_VALUES,s.mastery[2],false)
	if s.job_training.visible:
		paint_tier(s,s.job_training,JOB_VALUES,s.mastery[0],true)
		if s.offhand_enabled:
			var hand: Dictionary={}
			var off: Dictionary={}
			for item in s.cells:
				if item.box==Bag.GEAR:
					if item.slot==1:
						hand=item
					if item.slot==2:
						off=item
			if Bag.Offhand.known(off.get("tpl",0)):
				s.job_training.tooltip_text+="\n副手 · "+Bag.Offhand.summary(hand,off,s)

static func paint_tier(s,line: Label,values: Array,points: int,job: bool) -> void:
	var tier:=0
	while tier<values.size() and s.live_level>=TRAINING_LEVELS[tier] and points>=values[tier]:
		tier+=1
	var status:="已满"
	var track:="职业" if job else "主手"
	line.tooltip_text="%s熟练度 %d"%[track,points]
	if tier<values.size():
		var needs:=PackedStringArray()
		if s.live_level<TRAINING_LEVELS[tier]:
			needs.append("Lv.%d"%TRAINING_LEVELS[tier])
		if points<values[tier]:
			needs.append("还需 %d 点"%(values[tier]-points))
		status=" · ".join(needs)
		line.tooltip_text+="\n下一档需要 Lv.%d 和 %d 点熟练度。"%[TRAINING_LEVELS[tier],values[tier]]
	var benefit:="急速 +%.1f%%"%(tier*0.5) if tier else "尚无加成"
	if job:
		benefit="技能 +%d%%"%tier if tier else "尚无加成"
		line.tooltip_text+="\n野外本职主动技能每档提高 1% 直接伤害、治疗和护盾。\n按前摇结束时的档位逐段计算，小数舍去。\n普攻、灼烧、吸蓝和被动回复不变。"
		if s.map_view.noa==2:
			line.tooltip_text+="\n无职保留原职业招式的加成。"
	else:
		if not s.main_tpl:
			benefit="请修理武器" if s.main_iid else "请装备武器"
		line.tooltip_text+="\n主手完好时，每档提供 0.5% 急速。\n只影响野外技能的共用冷却，普攻间隔不变。\n冷却按 0.05 秒计，短技能可能看不出变化。"
	line.text="%s %d 档    %s    %s"%[track,tier,benefit,status]

static func training_line(sheet: Control,y: float,color: Color,font: Font) -> Label:
	var line:=Label.new()
	sheet.add_child(line)
	line.position=Vector2(16,y)
	line.add_theme_font_override("font",font)
	line.add_theme_font_size_override("font_size",14)
	line.size=Vector2(330,24)
	line.add_theme_color_override("font_color",color)
	line.mouse_filter=Control.MOUSE_FILTER_PASS
	return line

static func skill(s,sheet,text) -> void:
	var f = s.field_mouse
	text.size.y = 46
	text.add_theme_font_size_override("font_size",15)
	text.text = "左键普攻    右键「%s」    点下方切换"%f.skill_name(s.live_job)
	text.tooltip_text = "左键点怪持续普攻，点地面停手并移动。\n右键施放已绑定的技能。"
	text.mouse_filter=Control.MOUSE_FILTER_PASS
	var face:=SystemFont.new()
	face.font_names=PackedStringArray(["Microsoft YaHei","Noto Sans CJK SC","SimHei"])
	s.skill_training=training_line(sheet,58,Hud.GOLD,face)
	s.job_training=training_line(sheet,s.skill_training.get_rect().end.y,Color("a6ded4"),face)
	paint_training(s)
	var y:=maxi(110,ceili(s.job_training.get_rect().end.y)+4)
	for i in f.SKILLS[s.live_job].size():
		var row: Array = f.SKILLS[s.live_job][i]
		if row.is_empty():
			continue
		var learned: bool = f.learned & (1<<i) != 0
		var req: String = f.requirement(s.live_job,i+1)
		var cost: String = "  法力 %d"%f.skill_cost[i] if f.skill_cost[i] else ""
		var rank: String = " +%d"%f.rune_rank if i==0 and f.rune_rank>0 else ""
		var label: String = row[0]+rank+cost+"  "+(("熟练 %d  "%f.mastery[i]+("已绑定" if f.bound==i+1 else "绑定右键")) if learned else req)
		var tile:=button(sheet,label,y,bind_skill.bind(s,i+1),learned)
		tile.tooltip_text="\n".join(f.skill_notes(s.live_job,i+1))
		if s.live_job==1 and i==3:
			tile.tooltip_text+="\n"+f.WAR_CRY_LIMIT
		y += 49
	var note := Label.new()
	note.position = Vector2(16,y+8)
	note.size = Vector2(330,336)
	note.add_theme_font_size_override("font_size",14)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.text = "英灵恢复    经验和熟练度 ×2\n连斩攻击两次，月弧清理周围敌人。" if s.live_job==90 else "猎证    魔兽 %d / 10    兽牙 %d / 5\n%s\n狼谷路口 (240,32) 可取得第三本。"%[mini(f.beasts,10),f.fangs,"第二本已领取" if f.books&2 else "满额后找城内看板领取第二本。"]
	if s.live_job!=90:
		note.text += "\n第五招   哨所外围 · 破门兽   "+("已击败" if f.books&16 else "待击败")
		note.text += "\n第六招   沉没神殿 · 深海守卫   "+("已击败" if f.books&32 else "待击败")
	if s.live_job==1:
		note.text += "\n战吼    "+f.WAR_CRY+"。"+f.WAR_CRY_LIMIT
	if s.live_job==4:
		if f.divine_enabled:
			note.text += "\n右键点敌，首次命中支援同区内横纵距离均不超过 6 格的存活队友。高塔独自作战。"
			note.text += "\n圣击、守护契约和庇护命中积 1 格圣能。净水和晨祷需实际回复自己或队友的生命，每次最多积 1 格。"
			note.text += "\n群体祝福扣蓝时消耗全部圣能。每格增加 6% 倍率，命中回血从 2% 提至最高 12%。队友另获 5% 护盾。"
		else:
			note.text += "\n守护契约、庇护和晨祷命中可护佑同区六格内队友。群体祝福消耗全部圣能。"
	if s.live_job==5:
		if f.combo_enabled:
			note.text += "\n划影、烟幕、错步和追记命中积 1 点，换招多积 1 点。每招只算一次，最多 5 点。"
			note.text += "\n断章和归鞘出手消耗全部连击点。每点提高 6% 倍率，首次命中回复 1% 最大生命。"
			note.text += "\n归鞘消耗至少 2 点时，首次命中获得 2.5 秒短盾，盾值为自身攻击力的 18% × 消耗点数。"
		else:
			note.text += "\n划影、错步和追记交替命中积点更快。断章和归鞘耗点增伤并回复生命。"
	if s.map_view.noa==2:
		note.text += "\n无职    可用五职武器。经验和熟练度 ×0.1。"
	elif s.live_job!=90:
		var card := Bag.RoleArt.card(s.live_job,s.live_sex)
		note.text += "\n专长    "+Bag.RoleArt.START[card][3]
	if s.live_job==5:
		note.text += "\n烟幕或错步命中至少两敌时回血 8%，冷却 6 秒。"
	elif s.live_job in [1,90]:
		note.text += "\n群攻命中两敌时回血 8%，冷却 6 秒。"
	if f.rune_rank>0:
		note.text += "\n符文 · 首技 +%d，伤害提高 %d%%。"%[f.rune_rank,8*f.rune_rank]
	if f.rune_luck>0:
		note.text += "\n%s · 幸运 +%d，提升品质机会。"%[("装备" if s.accessories_enabled else "符文"),f.rune_luck]
	if f.recovery_hp>0:
		note.text += "\n调息 · 击杀回血 %.2f%%、回蓝 %.2f%%\n有经验的敌人触发，精英翻倍。\n最多回到生命 65%%、法力 40%%。"%[f.recovery_hp/100.0,f.recovery_mp/100.0]
	note.add_theme_color_override("font_color",Hud.GOLD)
	sheet.add_child(note)
	sheet.custom_minimum_size.y = maxf(sheet.custom_minimum_size.y,y+16+maxf(note.size.y,note.get_combined_minimum_size().y))

static func bind_skill(s,no: int) -> void:
	if not s.field_mouse.learned & (1<<(no-1)):
		return
	s.field_mouse.bind_skill(s,no)
	s._pop_panel()

# Both clients read the same server-confirmed progress when the log opens.
static func profession_task(s) -> Array:
	var f = s.field_mouse
	if s.live_job==90:
		var detail := "经验与熟练度 ×2"
		for no in [4,2,3,5,6]:
			if not (f.learned & (1<<(no-1))):
				return ["英灵恢复",detail+"    "+f.requirement(90,no)+"「"+f.SKILLS[90][no-1][0]+"」"]
		return ["英灵恢复",detail+"    剑技已全部恢复"]
	if not f.books&2:
		var progress := "魔兽 %d / 10    兽牙 %d / 5"%[mini(f.beasts,10),mini(f.fangs,5)]
		if f.beasts>=10 and f.fangs>=5:
			progress += "    可交猎证"
		return ["猎场委托",progress]
	if not f.books&4:
		return ["第三本技能书","前往狼谷路口（240, 32），交互领书。"]
	if not f.books&8:
		return ["第四本技能书","通关西井后，在迈锡尼看板领取。"]
	if not f.books&16:
		return ["第五招","在哨所外围击败破门兽，80 级可用。"]
	if not f.books&32:
		return ["第六招","在沉没神殿击败深海守卫，140 级可用。"]
	if not f.learned&16:
		return ["哨所已解围","升至 Lv.80 解锁第五招。"]
	if not f.learned&32:
		return ["深海守卫已击败","升至 Lv.140 解锁第六招。"]
	return ["职业技能","六招已全部解锁。"]

static func investigations(journal) -> String:
	var rows := PackedStringArray()
	for i in journal.SIGNS.size():
		var mark := "已查" if journal.sites&(1<<i) else "未查"
		rows.append("%s   %s  ·  %s"%[mark,journal.PLACES[i],journal.SIGNS[i]])
	return "\n".join(rows)

static func tasks(s,sheet,text) -> void:
	var c = s.map_view
	var job := profession_task(s)
	text.size.y = 320
	text.text = "驿路\n"+c.bell.objective(c)+"\n\n"+job[0]+"\n"+job[1]+"\n\n区域调查\n"+investigations(c.journal)
	button(sheet,"行程与委托",336,dispatch.bind(s,["行程与委托",KEY_J]),c.bell.ready)
	button(sheet,"手记与驿站",382,dispatch.bind(s,["手记与驿站",KEY_I]),not c.journal.names.is_empty())
	var y := 428
	if not s.commission_map.is_empty():
		y = s.rescue.flat(s,sheet,y)
		y = s.treasure.flat(s,sheet,y)
	if c.map_key in c.chart.CITIES and s.live_job!=90:
		button(sheet,"前往委托看板",y,dispatch.bind(s,["看板",-7]))

static func more(s,sheet,text) -> void:
	var c = s.map_view
	text.size.y = 74
	text.text = c.bell.objective(c)
	var actions := [["行程与委托",KEY_J],["手记与驿站",KEY_I]]
	if c.map_key=="royalia":
		actions += [["伊娥  ·  家书",-1],["药商  ·  购买与出售",-5],["铁匠  ·  工坊",-6],["看板  ·  交猎证",-7],["前往狮门",KEY_G],["守卫粮车",KEY_E],["绕行出城  ·  平原练级",KEY_E,true],["城镇地图",KEY_M]]
	elif c.map_key in ["sylvan","arcana"]:
		text.text = "北门通往城外。南门前往迈锡尼，找伊娥领取家书。"
		actions = [["拜访药商",-110],["拜访铁匠",-111],["看板  ·  交猎证",-7],["北门出城",KEY_PAGEUP],["南门 · 前往迈锡尼",-112],["城镇地图",KEY_M]]
	elif c.map_key not in ["grassland","cave"] or (c.map_key=="cave" and c.here.x>=192):
		text.text = "点击地图上的青色箭头换图，点击区名寻路到西营。"
		actions = [["区域地图",KEY_M],["前往西站",KEY_PAGEUP],["前往东站",KEY_PAGEDOWN],["就地过门",KEY_E]]
	else:
		actions += [["就地交互  ·  调查或过门",KEY_E],["寻找线索",KEY_N],["前往西站",KEY_PAGEUP],["前往东站",KEY_PAGEDOWN],["营地  ·  下西井",KEY_Q],["营地  ·  旧水道",KEY_Q,true],["借道回城",KEY_R],["营火补给",KEY_H]]
		if c.map_key=="grassland":
			actions += [["前往西门  ·  交互回城",-100],["前往狼谷路口  ·  交互领书",-101]]
	if c.map_key=="sylvan":
		actions.insert(2,["精灵符文合成  ·  铁匠旁",-114])
	if c.map_key in c.chart.CITIES:
		actions.push_front(["仓库  ·  个人与共享",-113])
	actions += [["切换声音",KEY_F10]]
	for item in s.cells:
		if item.box==3:
			actions.append(["取回暂存物  ·  "+str(Bag.template(item.tpl).get("name","物品")),-102,item.slot])
	for i in actions.size():
		var a: Array = actions[i]
		var enabled: bool = (c.map_key!="royalia" or a[1]!=KEY_E or s._at_lion_gate()) and (a[1]!=KEY_Q or (c._player_safe() and (a.size()<3 or c.bell.unlocked(c))))
		button(sheet,a[0],84+46*i,dispatch.bind(s,a),enabled)

static func dispatch(s,a: Array) -> void:
	while not s.focus_stack.is_empty():
		s._pop_panel()
	if a[1]==-114:
		if s._cheb(s.map_view.here,Vector2i(27,35))<=2:
			s._push_panel("精灵符文")
		else:
			s._server_move(s.map_view.approach(Vector2i(27,35)))
			s.field_mouse.notice("抵达铁匠旁后，打开更多选择精灵符文合成")
	elif a[1]==-113:
		s._visit_vault()
	elif a[1]==-112:
		s._server_move(Vector2i(48,3))
	elif a[1] in [-110,-111]:
		s.field_mouse.start(s,"shop" if a[1]==-110 else "smith",0,Vector2i(57,29) if a[1]==-110 else Vector2i(27,35))
	elif a[1]==-102:
		s._move_item(10,3,a[2],0,0)
	elif a[1]<=-100:
		s._server_move(Vector2i(5,32) if a[1]==-100 else Vector2i(240,32))
	elif a[1]<0:
		s.field_mouse.visit(s,-1-a[1])
	else:
		var event := InputEventKey.new()
		event.keycode = a[1]
		event.ctrl_pressed = a.size()>2
		event.pressed = true
		s._unhandled_input(event)

const Loot = preload("res://view/loot.gd")

static func fit_potion_lines(control: Control,sample: String) -> void:
	# Some fallback fonts reserve nearly three em per line. Trim the
	# outside leading only, keeping the actual glyph size and click area.
	var font := control.get_theme_font("font")
	var size := control.get_theme_font_size("font_size")
	var height := font.get_string_size(sample,HORIZONTAL_ALIGNMENT_LEFT,-1,size).y
	if height<=25:
		return
	var compact := FontVariation.new()
	compact.base_font = font
	compact.spacing_top = -ceili((height-25)*0.5)
	compact.spacing_bottom = -floori((height-25)*0.5)
	control.add_theme_font_override("font",compact)

static func product(sheet, title: String, y: int, tpl: int, action: Callable, enabled:=true) -> Button:
	var tile := button(sheet,title,y,action,enabled)
	if Bag.group(tpl) and title.begins_with("购买"):
		tile.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tile.tooltip_text = Bag.potion_hint(tpl)
		var dose := Label.new()
		dose.position = Vector2(174,4)
		dose.size = Vector2(142,54)
		dose.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		dose.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		dose.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dose.text = tile.tooltip_text.replace("  ·  ","\n")
		dose.add_theme_font_size_override("font_size",15)
		dose.add_theme_color_override("font_color",Color("cae6dd"))
		tile.add_child(dose)
		fit_potion_lines(tile,title)
		fit_potion_lines(dose,"同类冷却 5 秒")
		dose.update_minimum_size()
		dose.size.y = 54
	var art := Loot.portrait(tpl)
	if not art:
		art = AtlasTexture.new()
		art.atlas = Loot.Plates.get_tex("art/icon/treasures.png")
		art.region = Loot.REGIONS[Loot.kind(tpl,Bag.template(tpl))]
	tile.expand_icon = true
	tile.add_theme_constant_override("icon_max_width",52)
	tile.add_theme_constant_override("h_separation",14)
	tile.icon = art
	tile.size.y = 62
	tile.add_theme_color_override("font_color",Color("90dfc5") if title.begins_with("出售") else Color("f8d294"))
	sheet.custom_minimum_size.y = maxi(sheet.custom_minimum_size.y,y+74)
	return tile

static func paint_potion_stock(sheet: Control,rows: Array) -> void:
	if not sheet.has_meta("potion_tiles"):
		return
	var tiles: Dictionary = sheet.get_meta("potion_tiles")
	var counts := {}
	for row in rows:
		if row.box!=Bag.BAG or not tiles.has(row.tpl):
			continue
		var qty: int = row.get("qty",1)
		var count: Vector2i = counts.get(row.tpl,Vector2i.ZERO)
		counts[row.tpl] = count + Vector2i(qty,qty if row.get("bound",0) else 0)
	for tpl in tiles:
		var tile: Button = tiles[tpl]
		var stock: Vector2i = counts.get(tpl,Vector2i.ZERO)
		tile.text = "购买    %s\n随身 %d 瓶"%[Bag.template(tpl).name,stock.x]
		tile.tooltip_text = Bag.potion_hint(tpl)+"\n随身 %d 瓶，含绑定 %d 瓶。"%[stock.x,stock.y]

# Public shelves use the same vendor IDs and levels in all three cities.
# The server quotes the price and rechecks the vendor at checkout.
static func shop(s,sheet,text,smith: bool,store_name := "商店") -> void:
	s.quote_id = 0
	s.trade_kind = 0
	s.trade_qty = 1
	s.trade_label = text
	text.size.y = 80
	text.add_theme_font_size_override("font_size",15)
	text.text = "余额   %d AQUA\n选择装备查看修理费，初始武器免费修理。"%s.coins if smith else "余额   %d AQUA\n选商品询价，可调整数量。确认后才成交。"%s.coins
	s.trade_button = button(sheet,"等待报价",130,s._server_confirm,false)
	s.trade_qty_label = Label.new()
	var label = s.trade_qty_label
	label.position = Vector2(118,89)
	label.size = Vector2(126,34)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color",Hud.GOLD)
	label.text = "单件修理" if smith else "数量    1"
	sheet.add_child(label)
	s.trade_steps.clear()
	if not smith:
		for delta in [-10,-1,1,10]:
			var b := button(sheet,("+%d" if delta>0 else "%d")%delta,86,s._change_order.bind(delta),false)
			b.position.x = {-10:16,-1:70,1:242,10:296}[delta]
			b.size.x = 50
			s.trade_steps[delta] = b
	var y := 184
	if store_name in ["武器店","装备店"]:
		var school: int = 1 if s.live_job==90 else s.live_job
		var weapon: int = [0,1,3,2,4,5][school] if school in range(1,6) else 1
		var families: Array = [weapon,weapon+10]
		if store_name=="装备店":
			var first: int = {1:41,2:31,3:51,4:31,5:51}.get(school,31)
			families=[first+1,first+2,first+3,first+4,first]
		elif weapon==1:
			families.append(21)
		elif weapon==2:
			families.append_array([22,23])
		text.text="余额   %d AQUA\n本职业白装    ·    选中询价，确认后购买"%s.coins
		for level in [1,10,25]:
			for family in families:
				var id: int=1000000+family*1000+level
				var product_name: String=Bag.template(id).name
				var tile:=product(sheet,"Lv.%d    %s"%[level,product_name],y,id,s._server_price.bind(1,id,product_name))
				tile.tooltip_text="需要 Lv.%d    ·    耐久 1000 / 1000"%level
				tile.set_meta("stock_id",id)
				y+=68
		return
	if smith:
		# Leave room for the first worn weapon even with every recipe enabled.
		if s.map_view.map_key=="royalia":
			var recipes: Array[String]=[]
			if s.feather_enabled:
				recipes.append("林羽披风")
			if s.guard_enabled and s.live_job!=90:
				recipes.append("卫队锻造")
			if s.harmony_enabled:
				recipes.append("谐音石合成")
			if s.guard_exchange_enabled:
				recipes.append("图样换碎片")
			if s.pattern_enabled:
				recipes.append("纹片配方")
			for i in recipes.size():
				var compact:=recipes.size()>4
				var row:=i/3 if compact else i/2
				var tile:=button(sheet,recipes[i],y+row*50,s._push_panel.bind(recipes[i]))
				if compact and row==0:
					tile.position.x+=114*i
					tile.size.x=108
					tile.add_theme_font_size_override("font_size",14)
				elif compact or i%2 or i+1<recipes.size():
					tile.position.x+=170*((i-3) if compact else i%2)
					tile.size.x=160
			y+=mini(2,(recipes.size()+1)/2)*50
		if s.map_view.map_key=="sylvan":
			button(sheet,"精灵符文合成",y,s._push_panel.bind("精灵符文"))
			y += 46
		var worn := []
		var whole := []
		for h in s.cells:
			if h.box not in [1,2] or h.tpl>=1090000 or h.get("max_dur",0)<=0 or h.tpl in [1071001,1072001]:
				continue
			if Bag.template(h.tpl).get("kind",0)!=1:
				continue
			if h.dur<h.max_dur:
				worn.append(h)
			else:
				whole.append(h)
		if worn.is_empty():
			text.text = "余额   %d AQUA\n当前没有需要修理的装备。"%s.coins
		for h in worn+whole:
			var name_: String = Bag.template(h.tpl).name
			var title := "%s   %s   %d / %d"%["已穿" if h.box==2 else "行囊",name_,h.dur,h.max_dur]
			product(sheet,title,y,h.tpl,s._server_price.bind(3,h.iid,name_),h.dur<h.max_dur)
			y += 68
		return
	var scroll:=product(sheet,"回城卷轴    ·    公共野外返回主城",y,2100030,s._server_price.bind(1,2100030,"回城卷轴"))
	scroll.tooltip_text="右键使用，或放入底栏快捷格。城内与副本不可用。"
	scroll.set_meta("stock_id",2100030)
	y+=68
	var tiles := {}
	for tpl in [2100001,2100011,2100002,2100012,2100003,2100013]:
		var name_: String = Bag.template(tpl).name
		tiles[tpl] = product(sheet,"购买    "+name_,y,tpl,s._server_price.bind(1,tpl,name_))
		y += 68
	sheet.set_meta("potion_tiles",tiles)
	if not s.collecting_people:
		paint_potion_stock(sheet,s.cells)
	if s.mentor_enabled and s.map_view.map_key=="royalia":
		product(sheet,"逆衡露水  ·  导师重配  ·  角色绑定",y,2000050,s._server_price.bind(1,2000050,"逆衡露水"))
		y+=68
	for h in s.cells:
		if Bag.sale_revision(h,s.field_sales_enabled)<0:
			continue
		var suffix: String="×%d"%h.qty if Bag.group(h.tpl) else "耐久 %d"%h.dur
		product(sheet,"出售    "+Bag.sale_name(h)+"    "+suffix,y,h.tpl,s._ask_sale.bind(h))
		y += 68
