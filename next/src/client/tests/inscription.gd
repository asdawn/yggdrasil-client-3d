extends SceneTree
## Local preview with the actual item tiles. Never opens a character save.
const Icons = preload("res://ui/item_art.gd")
const Mark = Icons.Mark
const Bag = preload("res://ui/satchel.gd")
var scene: Control
var broken := false
var shell

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		push_error(why)
		broken = true

func catalogue():
	var atlas := Icons.Loot.Plates.get_tex(Icons.Loot.Catalogue.SHEET)
	check(atlas!=null,"物品图集已打包")
	if atlas==null:
		return
	var seen := {}
	var bounds := Rect2(Vector2.ZERO,atlas.get_size())
	for id in Icons.Loot.Catalogue.KEYS:
		var tpl: int = 1000001+id*1000 if id<1000 else id
		if id==65:
			tpl = 1065140
		var image := Icons.Loot.portrait(tpl)
		check(image!=null and bounds.encloses(image.region),"%d 的物品小图"%tpl)
		if not image:
			continue
		check(not seen.has(image.region),"不同种类不得重用同一格 %d"%tpl)
		seen[image.region] = tpl
		if id<1000 and id!=65:
			check(Icons.Loot.portrait(tpl+199)==image,"同类 1 至 200 级装备共享模型 %d"%tpl)
	for tpl in [0,1,1001000,1012201,1065139,2000001,2000002,2000004,2000031,2000051,2000052]:
		check(Icons.Loot.portrait(tpl)==null,"保留专用图标和未知物品回退 %d"%tpl)
	print("ITEM CATALOGUE PASS ",seen.size()," shared portraits")


func run() -> void:
	catalogue()
	shell = preload("res://scenes/Main.tscn").instantiate()
	root.add_child(shell)
	await process_frame
	shell.live_scene = 11
	shell.coins = 4100
	shell.live_job = 1
	shell.map_view.map_key = "royalia"
	var sword := {"iid":9,"box":2,"slot":1,"tpl":1001001,"bound":1,"rev":1,"dur":1000,"max_dur":1000,"r1":0,"r2":0}
	var shard := {"box":1,"slot":3,"iid":10,"tpl":2000033,"qty":2,"rev":1}
	var powder := {"box":1,"slot":4,"iid":11,"tpl":2000008,"qty":3,"rev":2}
	shell.cells.assign([sword,shard,powder])
	check(Mark.problem(shell,shard.tpl,sword)=="","可刻主手")
	check(Mark.problem(shell,2000008,sword)!="","空孔不可清除")
	shell._push_panel("背包")
	var bag = shell.satchel
	bag.select(3)
	bag.activate()
	check(not bag.engraving.is_empty() and "确认刻入" in bag.action.text,"先预览再确认")
	var dust:={"box":1,"slot":18,"iid":511,"tpl":2000008,"qty":1,"rev":1,"bound":1}
	shell.cells.append(dust)
	bag.update_items(shell.cells,1)
	check(bag.engraving.is_empty(),"自动粉来源改变须重新确认")
	bag.activate()
	check("绑定粉" in bag.feedback and "未绑片" in bag.feedback,"展示本次实际材料绑定")
	dust.rev=2
	bag.update_items(shell.cells,1)
	check(bag.engraving.is_empty(),"粉的版本变化取消预览")
	shell.cells.pop_back()
	bag.update_items(shell.cells,1)
	bag.activate()
	sword.rev = 2
	bag.update_items(shell.cells,1)
	check(bag.engraving.is_empty(),"装备版本变化清除确认")
	sword.r1 = 2000033
	check(Mark.problem(shell,2000034,sword)=="","同组")
	check(Mark.problem(shell,2000031,sword)!="" and Mark.problem(shell,2000033,sword)!="","异组或重复")
	check(Mark.problem(shell,2000008,sword)=="","拆除")
	var gift := {"box":1,"slot":6,"iid":13,"tpl":2000034,"qty":1,"rev":1}
	shell.cells.append(gift)
	bag.switch(bag.tabs().find("刻纹"))
	check(bag.page==Bag.RUNES and bag.items.size()==7 and bag.selected==3,"刻纹页推荐第二孔")
	check(bag.items[2].slot==3 and bag.items[3].slot==6 and bag.items[6].slot==4,"真实行囊位置")
	var prior: int=shell.cells.size()
	shell.cells.append({"box":1,"slot":17,"iid":509,"tpl":2000034,"qty":2,"rev":1,"bound":1})
	shell.cells.append({"box":1,"slot":16,"iid":510,"tpl":2000034,"qty":1,"rev":1,"bound":1,"grade":1})
	shell.cells.append(dust)
	bag.update_items(shell.cells,1)
	check(bag.items[3].slot==17 and bag.items[3].qty==3 and bag.items[6].slot==18 and bag.items[6].qty==4,"刻纹页汇总总量，实际取绑定堆")
	shell.cells.resize(prior)
	bag.update_items(shell.cells,1)
	for i in 7:
		check(bag.at(bag.rect_for(i).get_center())==i,"目录点击 %d"%i)
	bag.select(1)
	bag.activate()
	check(bag.action.disabled and bag.engraving.is_empty(),"未获得不能刻入")
	bag.select(3)
	bag.activate()
	check(not bag.engraving.is_empty() and "确认刻入" in bag.action.text,"目录预览绑定到真实槽位")
	await process_frame
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bag-out="):
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_png(arg.trim_prefix("--bag-out="))==OK,"刻纹页截图")
	bag.switch(0)
	check(bag.page==Bag.BAG and bag.engraving.is_empty(),"切页撤销预览")
	check(Mark.salvage_powder(sword)==0 and Mark.salvage_powder({"tpl":1090001,"grade":1})==0,"起装和预设禁止拆解")
	var old := {"box":1,"slot":7,"iid":14,"tpl":1001010,"grade":1,"plus":9,"qty":1,"rev":2,"bound":1,"r1":2000033,"dur":0,"max_dur":1000}
	shell.cells.append(old)
	bag.update_items(shell.cells,1)
	bag.select(7)
	bag.preview_salvage()
	check(bag.preview.visible and "×4（角色绑定）" in bag.preview.dialog_text and "孔内纹片" in bag.preview.dialog_text,"逐件预览拆解")
	old.rev += 1
	bag.update_items(shell.cells,1)
	check(not bag.preview.visible and bag.quoted.is_empty(),"物品变更撤销拆解")
	bag.select(3)
	check(not bag.salvage.visible,"材料不可拆解")
	for i in 6:
		for px in [32,64]:
			var tex := Icons.Loot.Plates.get_tex("art/runes/r%d_%d.png"%[1+i,px])
			check(tex!=null and tex.get_width()==px,"符文图标 %d"%i)
	for g in range(1,8):
		var last := 0
		for p in 16:
			var item := {"tpl":1001040,"grade":g,"plus":p,"dur":50,"max_dur":100}
			var stat := Mark.stat(item,1)
			check(stat>last,"强化攻击递增")
			item.tpl = 1042040
			check(stat-Mark.stat(item,4)==107,"护甲与攻击统一强化")
			item.dur = 0
			check(Mark.stat(item,4)==0,"无耐久时护甲失效")
			last = stat
		check(last==120+2*(g-1)+66,"强化十五级终值")
	var b: PackedByteArray = shell._q(7,1)+shell._u32(9,4)+shell._q(11,300)+shell._q(13,2)+shell._u32(15,1001002)+shell._u32(17,1)+shell._u8(18,15)+shell._u8(23,6)+shell._u32(24,2000035)+shell._u32(25,2000036)
	shell._on_frame(0x5281,b)
	var cell: Dictionary = shell.cells.back()
	check(cell.get("grade")==6 and cell.get("plus")==15 and cell.get("r1")==2000035 and cell.get("r2")==2000036,"快照字段")
	await process_frame
	shell.queue_free()
	await process_frame
	scene = Control.new()
	root.add_child(scene)
	scene.size = Vector2(1280,720)
	scene.draw.connect(paint)
	scene.queue_redraw()
	await process_frame
	await process_frame
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_png(arg.trim_prefix("--out="))==OK,"预览图")
	print("INSCRIPTION_UI ", "FAIL" if broken else "PASS")
	quit(1 if broken else 0)

func line(x: float,y: float,label: String,ink: Color=Color("f4d596"),px:=20) -> void:
	scene.draw_string(ThemeDB.fallback_font,Vector2(x,y),label,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

func paint() -> void:
	scene.draw_rect(Rect2(0,0,1280,720),Color("0a1723"))
	line(54,64,"精灵刻纹    /    装备品质与强化光效",Color("ffebb9"),31)
	line(56,112,"Ⅰ     七种品质",Color("83cfc6"))
	for g in range(1,8):
		var x := 68+(g-1)*169
		var item := {"tpl":1001001,"grade":g,"plus":0}
		Icons.tile(scene,Rect2(x,133,68,68),item,Bag.template(item.tpl))
		line(x+77,173,Mark.NAMES[g],Color(Mark.COLORS[g]),18)
	line(56,264,"Ⅱ    强化预览     +0 至 +15",Color("83cfc6"))
	for p in 16:
		var x := 69+(p%8)*148
		var y := 285+int(p/8)*104
		var item := {"tpl":1001001,"grade":1,"plus":p}
		Icons.tile(scene,Rect2(x,y,77,77),item,Bag.template(item.tpl))
		line(x+82,y+46,"+"+str(p),Color(Mark.PLUS[p]),18)
	line(56,533,"Ⅲ    双孔刻纹",Color("83cfc6"))
	for i in 6:
		var x := 68+i*194
		var item := {"tpl":2000031+i}
		Icons.tile(scene,Rect2(x,568,72,72),item,Bag.template(item.tpl))
		line(x+85,610,Mark.RUNES[i])
