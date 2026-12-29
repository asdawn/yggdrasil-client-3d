extends SceneTree
const Lex = preload("res://ui/elven.gd")
const Mark = preload("res://ui/inscription.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, message: String) -> void:
	if not value:
		push_error(message)
		failed = true

func run() -> void:
	var shell = preload("res://scenes/Main.tscn").instantiate()
	root.add_child(shell)
	await process_frame
	shell.live_scene = 11
	shell.live_job = 1
	shell.hp = 120
	shell.coins = 12000
	shell.map_view.map_key = "sylvan"
	shell.map_view.here = Vector2i(28,35)
	var sword := {"box":2,"slot":1,"tpl":1001001,"rev":1,"iid":500,"r1":0,"r2":0,"max_dur":50,"dur":50}
	shell.cells.assign([sword,{"iid":501,"box":1,"slot":42,"tpl":2000008,"qty":3,"rev":1}])
	var codes := {}
	for i in 42:
		var row: Dictionary = Lex.ROWS[i]
		shell.cells.append({"iid":100+i,"box":1,"slot":i,"tpl":row.tpl,"qty":4 if i<36 else 1,"rev":1})
		check(Lex.index(row.tpl)==i and Lex.texture(row.tpl)!=null,"missing glyph %d"%i)
		check(Mark.rune(row.tpl)==(i<36),"wrong category %d"%i)
		if i>=6:
			var code := Lex.pattern(row.order)
			check(not codes.has(code),"duplicate recipe")
			codes[code] = true
	check(Lex.active(shell.cells)==36,"first bag charm")
	shell._push_panel("精灵符文")
	var forge = shell.find_child("ElvenCraft",true,false)
	if forge==null:
		push_error("missing forge")
		quit(1)
		return
	var prior: int=shell.cells.size()
	var later:={"iid":502,"slot":45,"box":1,"tpl":2000031,"qty":1,"bound":1,"rev":1}
	var first:={"iid":503,"slot":43,"box":1,"tpl":2000031,"qty":1,"bound":1,"rev":1}
	shell.cells.append(later)
	shell.cells.append(first)
	for change in [{"slot":48},{"slot":-1},{"bound":2},{"qty":0},{"qty":1000},{"plus":1},{"grade":1},{"dur":1},{"max_dur":1},{"r1":1},{"r2":1}]:
		var bad:=first.duplicate()
		bad.slot=44
		bad.merge(change,true)
		shell.cells.append(bad)
	forge.choose(0)
	forge.fill()
	check(forge.counts[0]==6 and forge.sources[0].iid==503,"bound first, lower slot breaks ties, bad stacks excluded")
	check("绑定 2" in forge.status.text and "未绑定 1" in forge.status.text and "成品绑定" in forge.status.text,"mixed stacks must show the resulting bind")
	later.rev=2
	forge.refresh()
	check(forge.confirm.disabled and forge.order.is_empty(),"changed second ingredient invalidates the review")
	first.qty=5
	forge.fill()
	check(forge.sources[0].iid==502 and "绑定 3" in forge.status.text,"short stack before lower slot")
	shell.cells.resize(prior)
	forge.fill()
	check("成品未绑定" in forge.status.text and not forge.confirm.disabled,"loose-only result")
	for i in range(6,42):
		forge.choose(i-6)
		check(forge.confirm.disabled,"empty input")
		forge.fill()
		check(not forge.confirm.disabled,"valid ordering %d"%i)
		forge.undo()
		check(forge.confirm.disabled,"partial order")
	forge.choose(35)
	forge.fill()
	await process_frame
	for node in forge.get_children():
		check(node.position.x+node.size.x<=345,"overflow %s"%node.name)
	forge.choose(30)
	for i in 6:
		forge.append_letter(i)
	check(forge.confirm.disabled,"wrong order")
	forge.fill()
	shell.coins = 1
	forge.refresh()
	check(forge.confirm.disabled,"fee")
	shell.coins = 12000
	shell.map_view.here = Vector2i(36,35)
	await process_frame
	await process_frame
	check(forge.confirm.disabled,"left smith")
	shell._pop_panel()
	shell._push_panel("背包")
	var bag = shell.satchel
	bag.switch(bag.tabs().find("刻纹"))
	for tier in 6:
		if tier>0:
			var mouse := InputEventMouseButton.new()
			mouse.position = Vector2(329,325)
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.pressed = true
			bag._gui_input(mouse)
		check(bag.rune_tier==tier,"click next tier")
		for col in 6:
			var i := tier*6+col
			var item: Dictionary = bag.items[col]
			check(item.slot==i and item.tpl==Lex.ROWS[i].tpl,"bad catalogue")
			check(Mark.problem(shell,item.tpl,sword)=="","cannot engrave %d"%i)
			var hand := sword.duplicate()
			hand.r1 = item.tpl
			hand.r2 = Lex.ROWS[i^1].tpl
			check(Mark.sockets(hand).contains(Lex.ROWS[i].label),"invalid sockets")
			bag.select(col)
			check(not bag.action.disabled,"cannot preview slot %d"%i)
			await process_frame
	bag.switch(0)
	bag.select(36)
	check(bag.action.disabled,"charm is passive")
	print("ELVEN ", "FAILED" if failed else "PASS")
	quit(1 if failed else 0)
