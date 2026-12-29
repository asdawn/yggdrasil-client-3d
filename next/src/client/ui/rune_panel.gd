extends RefCounted
## One page per tier. Slots always point at the actual bag stacks.
const Icons = preload("res://ui/item_art.gd")
const Mark = Icons.Mark
const Relic = preload("res://ui/relic.gd")
const Elven = Mark.Elven
const SHORT := ["急速 +1%","幸运 +80","护甲 +3","生命 +20","法力 +12","首技 +1 级"]
const INK := [Color("8ee6c5"),Color("f1cb88"),Color("a4d9fc")]
const POWDER := 6

static func rect(index: int) -> Rect2:
	if index==POWDER:
		return Rect2(254,42,98,51)
	return Rect2(16+(index%2)*178,104+(index/2)*69,158,63)

static func hit(point: Vector2) -> int:
	for i in 7:
		if rect(i).has_point(point):
			return i
	return -1

static func catalogue(rows: Array,tier:=0) -> Dictionary:
	var entries := {}
	for i in 7:
		var tpl: int = Elven.ROWS[tier*6+i].tpl if i!=POWDER else 2000008
		var entry := {"tpl":tpl,"qty":0,"iid":0,"box":1,"slot":-1,"rev":0}
		var source:=Elven.pick(rows,tpl)
		if not source.is_empty():
			entry=source.duplicate()
			entry.stack_qty=source.qty
			entry.qty=0
			for row in rows:
				if row.tpl==tpl and Elven.usable(row):
					entry.qty+=row.qty
		entries[i] = entry
	return entries

static func preferred(main: Dictionary, entries: Dictionary, job: int) -> int:
	var first := int(main.get("r1",0))
	if Mark.rune(main.get("r2",0)):
		return Elven.index(main.r2)%6
	if Mark.rune(first):
		return (Elven.index(first)%6)^1
	var start: int = {1:2,2:4,3:0,4:4,5:0,6:4,90:2}.get(job,0)
	if entries[start].qty>0:
		return start
	for i in 6:
		if entries[i].qty>0:
			return i
	return start

static func gem(c: Control,index: int,box: Rect2,bright: bool) -> void:
	var tex := Elven.texture(Elven.ROWS[index].tpl)
	if tex:
		c.draw_texture_rect(tex,box,false,Color.WHITE if bright else Color(.72,.75,.81,.66))

static func panel(c, i: int, tone: Color) -> void:
	var box := rect(i)
	var focus: bool = i==c.selected
	var over: bool = i==c.hover
	c.draw_rect(box,Color("111922").lerp(tone,.17 if focus else .10 if over else .02))
	c.draw_rect(box,tone if focus else tone.darkened(.3 if over else .66),false,1.5 if focus else 1.0)
	if focus:
		c.draw_rect(Rect2(box.position,Vector2(3,box.size.y)),tone)

static func socket(c, id: int, x: float) -> void:
	var at := Vector2(x,81)
	if Mark.rune(id):
		var i := Elven.index(id)
		gem(c,i,Rect2(at-Vector2(11,11),Vector2(22,22)),true)
		c.line(at+Vector2(14,5),Elven.ROWS[i].label,INK[i%6/2],14,40)
	else:
		c.draw_circle(at,7,Color("0a141e"))
		c.draw_arc(at,7,0,TAU,24,Color("88775c"),1.5,true)
		c.line(at+Vector2(14,5),"空孔",Icons.FAINT,14,40)

static func paint(c) -> void:
	var hand: Dictionary = c.main
	var info: Dictionary = c.template(hand.tpl) if not hand.is_empty() else {}
	Icons.tile(c,Rect2(16,42,51,51),hand,info,1)
	var caption: String = info.get("name","未装备主手")
	c.line(Vector2(77,60),caption,Icons.GOLD,16,172)
	if hand.is_empty() or Mark.grade(hand)>1:
		c.line(Vector2(77,86),"请装备白色主手",Icons.FAINT,14,169)
	else:
		socket(c,hand.get("r1",0),88)
		c.line(Vector2(147,86),"→",Icons.FAINT,15,20)
		socket(c,hand.get("r2",0),186)
	panel(c,POWDER,Icons.GOLD)
	c.line(Vector2(255,63),"粉 ×%d"%c.items[POWDER].qty,Icons.GOLD,15,96,HORIZONTAL_ALIGNMENT_CENTER)
	c.line(Vector2(255,83),"清空双孔",Icons.FAINT,13,96,HORIZONTAL_ALIGNMENT_CENTER)
	for i in 6:
		var col: Color = INK[i/2]
		var box := rect(i)
		var qty: int = c.items[i].qty
		var active: bool = c.items[i].tpl in [hand.get("r1",0),hand.get("r2",0)]
		panel(c,i,col)
		var n: int = c.rune_tier*6+i
		gem(c,n,Rect2(box.position+Vector2(5,7),Vector2(49,49)),qty>0 or active)
		c.line(box.position+Vector2(54,26),Elven.ROWS[n].label,col,17,48)
		c.line(box.position+Vector2(92,26),"已刻" if active else "×%d"%qty,col if active else Icons.FAINT,13,58,HORIZONTAL_ALIGNMENT_RIGHT)
		c.line(box.position+Vector2(54,48),SHORT[i] if n<6 else Elven.ROWS[n].effect,Icons.PALE if qty>0 else Icons.FAINT,14,99)
		if i%2==0:
			c.line(box.position+Vector2(158,37),"→",col,16,20,HORIZONTAL_ALIGNMENT_CENTER)
	var id: int = c.hover if c.hover>=0 and c.engraving.is_empty() else c.selected
	if id<0 or not c.items.has(id):
		return
	Relic.plate(c,Rect2(11,311,346,92),17)
	var entry := Elven.row(c.items[id].tpl)
	var title := "刻纹粉   ·   清除" if id==POWDER else "%s · %s"%[entry.label,entry.letter]
	var detail: String = Mark.effect(c.items[id].tpl,0)
	var tip: String = "清孔后武器仍绑定角色" if id==POWDER else "左 → 右    "+entry.pair
	if not c.engraving.is_empty():
		tip=c.feedback
	elif id!=POWDER and hand.get("r2",0)!=0 and c.items[id].tpl in [hand.get("r1",0),hand.get("r2",0)]:
		if hand.get("max_dur",0)>0 and hand.dur==0:
			tip = "主手已损坏，修理后恢复加成"
		elif hand.r2==hand.r1+1:
			tip = "正序生效    "+entry.pair
		else:
			tip = "反序只保留两枚纹片各自的效果"
	elif id!=POWDER and hand.get("r1",0)==c.items[id].tpl+1 and id%2==0:
		tip = "反序只保留两枚纹片各自的效果"
	elif c.items[id].qty==0 and id!=POWDER and hand.get("r1",0)==0:
		tip = "有经验的野外怪物掉落，精英概率更高" if c.rune_tier==0 else "前往艾露森铁匠处查看合成配方"
	c.line(Vector2(24,335),title,Icons.GOLD,14,220)
	for direction in [-1,1]:
		var box := Rect2(247 if direction<0 else 316,314,28,28)
		c.draw_rect(box,Color("403328"))
		c.line(box.position+Vector2(0,20),"‹" if direction<0 else "›",Icons.GOLD,18,28,HORIZONTAL_ALIGNMENT_CENTER)
	c.line(Vector2(275,334),"%d / 6"%(c.rune_tier+1),Icons.GOLD,13,41,HORIZONTAL_ALIGNMENT_CENTER)
	c.line(Vector2(24,360),detail,Icons.PALE,14,318)
	c.line(Vector2(24,384),tip,Icons.MINT,14,318)
