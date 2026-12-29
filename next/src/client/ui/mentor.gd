extends Control
## Work with historical points only. The server supplies the level-adjusted
## projection. Only an explicit click on the second button spends a bound dew.
const DEW := 2000050
const GOLD := Color("f6d493")
const MINT := Color("8be1c8")
const WARN := Color("ff9982")
const PALE := Color("eadbc2")
const ATTR := ["力量","敏捷","体力","精神"]
const STEPS := [1,5,10,50,995]
enum Phase {READ, EDIT, ASK, REVIEW, APPLY, DONE}
var host
var phase := Phase.READ
var read_mask := 0
var step := 0
var before := [0,0,0,0]
var target := [0,0,0,0]
var effect := []
var pending := []
var history: Array[Label]=[]
var projected: Array[Label]=[]
var less: Array[Button]=[]
var more: Array[Button]=[]
var totals: Label
var cost: Label
var details: Label
var instruction: Label
var stride: Button
var restore: Button
var check: Button
var confirm: Button
var ticket := 0
var version := 0
var bag_rev := 0
var char_rev := 0
var deadline := 0
var near := false
var result := ""

func place(node: Control,box: Rect2,px:=15) -> void:
	add_child(node)
	node.position=box.position
	node.size=box.size
	node.add_theme_font_size_override("font_size",px)

func label(box: Rect2,value: String,px:=15,tint:=PALE) -> Label:
	var line:=Label.new()
	place(line,box,px)
	line.mouse_filter=MOUSE_FILTER_IGNORE
	line.text=value
	line.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	line.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	line.add_theme_color_override("font_color",tint)
	return line

func button(box: Rect2,value: String,call: Callable) -> Button:
	var btn:=Button.new()
	place(btn,box)
	btn.text=value
	btn.pressed.connect(call)
	return btn

func setup(s,sheet,text) -> void:
	host=s
	text.hide()
	name="Mentor"
	position=Vector2(16,0)
	size=Vector2(352,426)
	sheet.add_child(self)
	totals=label(Rect2(0,0,352,28),"",15,GOLD)
	label(Rect2(43,28,104,24),"已投 → 目标",13)
	label(Rect2(148,28,100,24),"生效 / 待恢复",13)
	for i in 4:
		var y:=54+i*39
		label(Rect2(0,y,42,34),ATTR[i],15,GOLD)
		history.append(label(Rect2(43,y,104,34),""))
		projected.append(label(Rect2(148,y,100,34),"",15,MINT))
		less.append(button(Rect2(254,y,46,34),"−",adjust.bind(i,-1)))
		more.append(button(Rect2(306,y,46,34),"+",adjust.bind(i,1)))
		less[i].tooltip_text="收回"+ATTR[i]+"的已投点数"
		more[i].tooltip_text="把收回的点数投给"+ATTR[i]
	stride=button(Rect2(0,214,177,33),"",cycle)
	restore=button(Rect2(185,214,167,33),"还原分配",undo)
	details=label(Rect2(0,252,352,49),"",14,MINT)
	cost=label(Rect2(0,304,352,25),"",14,GOLD)
	instruction=label(Rect2(0,331,352,45),"",14)
	instruction.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	check=button(Rect2(0,383,126,40),"免费预览",ask)
	confirm=button(Rect2(134,383,218,40),"确认重配",submit)
	fetch()

func available() -> bool:
	var c=host.map_view
	return host.mentor_enabled and host.char_rev>0 and host.hp>0 and host.floor_id==0 and c.map_key=="royalia" and host._cheb(c.here,c.bell.MENTOR_CELL)<=2

func stock() -> int:
	var n:=0
	for cell in host.cells:
		if cell.box==1 and cell.tpl==DEW and cell.bound==1:
			n+=cell.qty
	return n

func fetch() -> void:
	phase=Phase.READ
	read_mask=0
	deadline=Time.get_ticks_msec()+6000
	refresh()
	host._send_stats(1)

func axis(i: int) -> void:
	if i not in [0,1,2,3]:
		return
	read_mask|=1<<i
	if read_mask!=15:
		return
	read_mask=0
	if phase==Phase.APPLY:
		if ticket==host.trade_done and target==host.stat_invested:
			before=target.duplicate()
			phase=Phase.DONE
			refresh()
		return
	if phase==Phase.READ or before!=host.stat_invested:
		before=host.stat_invested.duplicate()
		undo()

func remaining() -> int:
	var n:=0
	for i in 4:
		n+=before[i]-target[i]
	return n

func cycle() -> void:
	step=(step+1)%STEPS.size()
	refresh()

func undo() -> void:
	if phase==Phase.APPLY:
		return
	target=before.duplicate()
	edit()

func edit(message:="") -> void:
	phase=Phase.EDIT
	ticket=0
	effect.clear()
	pending.clear()
	refresh(message)

func adjust(i: int,sign_: int) -> void:
	if phase not in [Phase.EDIT,Phase.REVIEW,Phase.DONE]:
		return
	var limit: int=target[i] if sign_<0 else remaining()
	if limit>0:
		target[i]+=sign_*mini(STEPS[step],limit)
		edit()

func refresh(message:="") -> void:
	near=available()
	var total:=0
	for value in before:
		total+=value
	var left:=remaining()
	var locked:=phase in [Phase.READ,Phase.ASK,Phase.APPLY] or not near
	var ready:=phase in [Phase.REVIEW,Phase.DONE]
	totals.text="已投 %d    ·    待分配 %d    ·    自由点 %d 不变"%[total,left,host.free_points]
	for i in 4:
		history[i].text="%d  →  %d"%[before[i],target[i]]
		history[i].add_theme_color_override("font_color",MINT if target[i]!=before[i] else PALE)
		projected[i].text="%d  /  %d"%[effect[i],pending[i]] if ready else "—"
		less[i].disabled=locked or target[i]<=0
		more[i].disabled=locked or left<=0
	stride.disabled=locked
	stride.text="每次调整    "+("全部" if step==STEPS.size()-1 else "%d 点"%STEPS[step])
	restore.disabled=locked or (before==target and phase!=Phase.DONE)
	details.text=result if ready else "先用 − 收回已投点数，再用 + 重新分配。\n生效值按当前等级计算，超出部分待升级恢复。"
	var have:=stock()
	cost.text="逆衡露水    行囊 %d  ·  确认消耗 1  ·  免手续费"%have
	check.text="免费预览"
	check.disabled=locked or left!=0 or before==target or phase==Phase.REVIEW
	confirm.text="确认重配  ·  消耗 1 份露水"
	confirm.disabled=locked or phase!=Phase.REVIEW or have<1
	var warn:=not message.is_empty()
	if phase==Phase.APPLY:
		message="正在向导师确认，请勿重复提交。"
	elif not near:
		message="请靠近迈锡尼导师，站定后再试。"
		warn=true
	elif phase==Phase.READ:
		message="正在读取已投属性…"
	elif phase==Phase.ASK:
		message="正在核对重配结果…"
	elif phase==Phase.DONE:
		message="重配完成。当前生命和法力不会因重配而补满。"
		cost.text="已消耗 1 份逆衡露水    ·    行囊剩余 %d"%have
		confirm.text="已重配"
	elif message.is_empty():
		if not total:
			message="还没有已投点数，请先在角色页加点。"
		elif left:
			message="还有 %d 点待分配，已投总数必须保持不变。"%left
		elif not have:
			message="王都药商出售绑定露水，每份 50,000 AQUA。\n没有露水也可以免费预览。"
		elif phase==Phase.REVIEW:
			message="预览有效期 30 秒。确认后不可撤销。"
		else:
			message="只调整已投点数。关闭窗口将放弃本次修改。"
	instruction.text=message
	instruction.add_theme_color_override("font_color",WARN if warn else PALE)

func ask() -> void:
	if check.disabled or phase!=Phase.EDIT or host.collecting_people or not is_visible_in_tree():
		return
	if not available() or before!=host.stat_invested or remaining()!=0 or before==target:
		return
	char_rev=host.char_rev
	bag_rev=host.map_view.journal.rev
	phase=Phase.ASK
	deadline=Time.get_ticks_msec()+5000
	refresh()
	host._send_stats(3,target)

func current() -> bool:
	return available() and before==host.stat_invested and char_rev==host.char_rev and bag_rev==host.map_view.journal.rev and Time.get_ticks_msec()<deadline

func preview(body: PackedByteArray) -> void:
	if phase!=Phase.ASK or host._u32_of(body,1)!=host.live_scene:
		return
	var fields: Dictionary=host._fields(body)
	for i in range(32,51):
		var size_: int=1 if i==49 else (4 if i in [45,46,47,48] else 2)
		if not fields.has(i) or fields[i].size()!=size_:
			edit("预览不完整，请重试。")
			return
	ticket=host._q_of(body,7)
	version=host._q_of(body,9)
	var valid: bool=current() and ticket>0 and version>0 and host._q_of(body,12)==DEW and host._u32_of(body,16)==1 and host._q_of(body,19)==0
	valid=valid and host._u16_of(body,44)==host.free_points and host._u8_of(body,49)==0 and host._u16_of(body,50)==stock()
	for i in 4:
		effect.append(host._u16_of(body,36+i))
		pending.append(host._u16_of(body,40+i))
		valid=valid and host._u16_of(body,32+i)==target[i] and effect[i]+pending[i]==target[i]
	if not valid:
		edit("角色、装备或材料已变化，请重新预览。")
		return
	result="生命上限 %d → %d     法力上限 %d → %d\n攻击 %d     护甲 %d     卸装 0 件"%[host.max_hp,host._u32_of(body,45),host.max_mp,host._u32_of(body,46),host._u32_of(body,47),host._u32_of(body,48)]
	phase=Phase.REVIEW
	deadline+=25000
	refresh()

func submit() -> void:
	if phase!=Phase.REVIEW or confirm.disabled or host.collecting_people or not is_visible_in_tree():
		return
	if not current() or stock()<1:
		edit("预览已失效，请重新核对。")
		return
	phase=Phase.APPLY
	read_mask=0
	refresh()
	host._send_stats(4,target,ticket,version)

func rejected(code: int) -> bool:
	if phase not in [Phase.ASK,Phase.APPLY]:
		return false
	var msg: String={1007:"请停下脚步再预览",1008:"角色状态已变化",1011:"预览已过期",1014:"请靠近导师",1018:"请检查露水和已投点数"}.get(code,"当前无法重配")
	edit(msg+"，请重试。")
	return true

func _process(_dt: float) -> void:
	if phase in [Phase.ASK,Phase.REVIEW] and not current():
		edit("预览已失效，请重新核对。")
	elif phase==Phase.READ and Time.get_ticks_msec()>=deadline:
		instruction.text="读取超时，请重新打开导师面板。"
	elif phase!=Phase.APPLY and near!=available():
		refresh()
