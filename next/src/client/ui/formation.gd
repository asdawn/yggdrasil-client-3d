extends RefCounted
## Full party snapshots are identified by party and revision. Invitations
## are addressed to the recipient, never to the leader sending them.
const BIT := 1 << 21
const LIMIT := 5
var enabled := false
var opened := false
var members := {}
var vitals := {}
var away := {}
var leader := 0
var party := 0
var revision := 0
var invite_revision := 0
var invite_until := 0
var picker := OptionButton.new()
var secondary := Button.new()
var candidates := {}

func bind(shell) -> void:
	picker.position = Vector2(9,43)
	picker.size = Vector2(184,30)
	picker.fit_to_longest_item = false
	secondary.position = Vector2(94,8)
	secondary.size = Vector2(97,28)
	secondary.pressed.connect(shell._on_party_leave)
	shell.party_bar.add_child(picker)
	shell.party_bar.add_child(secondary)

func reset(shell) -> void:
	shell.party_id = 0
	shell.invite_party = 0
	opened = false
	members.clear()
	vitals.clear()
	away.clear()
	candidates.clear()
	picker.clear()
	leader = 0
	party = 0
	revision = 0
	invite_revision = 0
	invite_until = 0

func invite_seconds() -> int:
	return maxi(0,ceili((invite_until-Time.get_ticks_msec())/1000.))

func expire_invite(shell) -> bool:
	if not shell.invite_party or not invite_until or Time.get_ticks_msec()<invite_until:
		return false
	reset(shell)
	refresh(shell)
	return true

func note(shell,body: PackedByteArray) -> void:
	if shell.live_cid==0 or shell.live_scene!=shell._u32_of(body,1):
		return
	var who: int = shell._q_of(body,7)
	var pid: int = shell._q_of(body,9)
	var rev: int = shell._q_of(body,11)
	var state: int = shell._u8_of(body,16)
	if state==0 and who==shell.live_cid:
		if pid==party and rev>0 and rev<(invite_revision if shell.invite_party else revision):
			return
		if pid==0 or pid==party:
			reset(shell)
		return
	if pid==0 or (pid==party and rev<revision) or (shell.party_id!=0 and pid!=shell.party_id):
		return
	if party!=pid or rev>revision:
		if party!=pid:
			away.clear()
		members.clear()
		vitals.clear()
		leader = 0
		party = pid
		revision = rev
	if state==2 and who==shell.live_cid and not shell.party_id:
		# Keep the offer identity even if a later roster snapshot changes
		# revision. An older server without field 22 has no advertised TTL.
		var duplicate: bool = pid==shell.invite_party and invite_revision==rev
		shell.invite_party = pid
		invite_revision = rev
		if not duplicate:
			invite_until=0
			if shell.spatial_feedback:
				shell.field_mouse.notice("收到组队邀请    Esc → 入队邀请")
		if shell._fields(body).has(22):
			var until := Time.get_ticks_msec()+mini(30000,shell._u16_of(body,22))
			invite_until=mini(invite_until,until) if invite_until else until
		opened = true
	elif state==1:
		members[who] = shell._str_of(body,13)
		away.erase(who)
		if shell._fields(body).has(20):
			vitals[who] = {"job":shell._u32_of(body,20),"area":shell._str_of(body,17),"hp":shell._u32_of(body,18),"max_hp":shell._u32_of(body,19)}
		if shell._u8_of(body,14)==1:
			leader = who
		if who==shell.live_cid:
			shell.party_id = pid
			shell.invite_party = 0
			invite_revision = 0
			invite_until = 0
	elif state in [0,3]:
		members.erase(who)
		vitals.erase(who)
		if state==3:
			# A fresh snapshot may arrive well into a reservation. Old servers
			# only sent the disconnect notification, with no remaining time.
			var left: int = shell._u16_of(body,21) if shell._fields(body).has(21) else 60000
			var deadline := Time.get_ticks_msec()+mini(left,60000)
			if away.has(who):
				deadline=mini(deadline,away[who].until)
			away[who] = {"name":shell._str_of(body,13),"until":deadline}
		else:
			away.erase(who)

func seats() -> int:
	var count := members.size()
	var now := Time.get_ticks_msec()
	for id in away:
		if away[id].until>now and not members.has(id):
			count+=1
	return count

func target() -> int:
	return int(picker.get_item_metadata(picker.selected)) if picker.selected>=0 else 0

func refresh(shell) -> void:
	var now := Time.get_ticks_msec()
	for id in away.keys():
		if away[id].until<=now:
			away.erase(id)
	var available := {}
	for row in shell.people_rows:
		var cid: int = row.get("cid",0)
		if cid>0 and cid!=shell.live_cid and not members.has(cid) and not away.has(cid):
			available[cid] = row.name
	if available!=candidates:
		var prior := target()
		candidates = available
		picker.clear()
		var ids := candidates.keys()
		ids.sort()
		for id in ids:
			picker.add_item(candidates[id])
			picker.set_item_metadata(picker.item_count-1,id)
			if prior==id:
				picker.select(picker.item_count-1)
	var invited: bool = shell.invite_party!=0
	var can_invite: bool = shell.party_id!=0 and leader==shell.live_cid
	var occupied := seats()
	picker.visible = can_invite and occupied<LIMIT and picker.item_count>0
	secondary.visible = invited or can_invite
	secondary.text = "拒绝" if invited else "离队"
	shell.party_btn.text = "入队" if invited else ("建队" if not shell.party_id else ("邀请" if can_invite else "离队"))
	shell.party_btn.disabled = can_invite and (picker.item_count==0 or occupied>=LIMIT)
	var lines := PackedStringArray()
	if invited:
		lines.append("%s 邀你入队" % members.get(leader,"队长"))
	elif shell.party_id:
		var status := "队伍已满" if occupied>=LIMIT else "队伍"
		lines.append("%s  %d/%d  ·  在线 %d"%[status,occupied,LIMIT,members.size()])
		lines.append("出发上限 3 人" if members.size()>3 else "同到狮门 E / 营地 Q")
		for id in members:
			var label := ("◆ " if id==leader else "· ")+str(members[id])
			var info: Dictionary = vitals.get(id,{})
			if info.get("max_hp",0)>0:
				label += "  %d/%d"%[info.hp,info.max_hp]
				if info.area!=shell.map_view.map_key:
					label += " 异图"
			lines.append(label)
		for id in away:
			if away[id].until>Time.get_ticks_msec():
				lines.append("· "+away[id].name+"  离线保留")
	elif enabled:
		lines.append("建队后可邀请同图玩家。")
	if can_invite and occupied<LIMIT and not picker.visible:
		lines.append("暂无其他同图玩家")
	shell.party_lbl.position = Vector2(8,78 if picker.visible else 43)
	shell.party_lbl.size = Vector2(shell.party_bar.size.x-16,shell.party_bar.size.y-shell.party_lbl.position.y-6)
	shell.party_lbl.clip_text = true
	shell.party_lbl.add_theme_font_size_override("font_size",14)
	shell.party_lbl.text = "\n".join(lines)
	shell.party_bar.visible = shell.live_cid!=0 and opened

static func draw_wait(c, state: Dictionary) -> void:
	var place := "西井" if state.Well else "狮门"
	c.draw_rect(Rect2(-640,-360,2560,1440),Color("101d29"))
	c.panel(Rect2(213,154,854,408))
	c.label(267,224,place+"    /    "+("集结取消" if state.Done else "等待队友"),30,Color("ffce70"))
	c.label(267,286,"到场 %d / %d       剩余 %.1f 秒" % [state.Players.size(),state.Waiting,state.Remaining/20.0],22)
	var kits := PackedStringArray()
	for p in state.Players:
		kits.append(p.Kit.Name)
	c.label(267,343,"     ".join(kits),22,Color("75ebbd"))
	if state.Done:
		c.label(267,447,"队友离开或等待超时。按 Enter 返回集合点。",21)
	else:
		c.label(267,418,"队友在平原营地按 Q 加入。" if state.Well else "队友在狮门按 E 加入。",21)
		c.label(267,501,"全员到齐后开战      Esc 取消集结",18)
