extends RefCounted
## 一次点击只追踪一个目标。位置、死亡、物品归属和结算以服务器为准。
var treasure
const Relic = preload("res://ui/relic.gd")
const Grid = preload("res://view_math.gd")
const Loot = preload("res://view/loot.gd")
const Bag = preload("res://ui/satchel.gd")
const SKILLS := {
	1: [["裂斩",1.75],["旋风扫",2.0],["跃斩",1.5],["战吼",3.0],["裂地斩",3.2],["圣裁",2.9]],
	2: [["火球",6.0],["雷爆",5.0],["流星",6.0],["冰陨",5.0],["烈焰风暴",6.0],["霜之新星",3.5]],
	3: [["穿云箭",6.0],["箭雨",6.0],["凝神射击",7.0],["风之步",3.0],["贯心箭",7.0],["疾风连射",6.5]],
	4: [["圣击",5.0],["守护契约",5.0],["净水",5.0],["庇护",3.0],["晨祷",5.0],["群体祝福",5.0]],
	5: [["划影",1.75],["烟幕",2.2],["错步",4.0],["追记",3.0],["断章",2.2],["归鞘",2.8]],
	90: [["连斩",1.75],["穿步",3.8],["回锋",2.3],["月弧",2.5],["返身",2.5],["星辉觉醒",3.0]]
}
# Casts share a recovery timer. Only the server's commit can advance it.
var skill_cost := [0,0,0,0,0,0]
var leap_enabled := false
var wind_enabled := false
var slip_enabled := false
var hero_step_enabled := false
var hero_return_enabled := false
var hero_parry_enabled := false
var pin_cell := Vector2i(-1,-1)
var pin_origin := 0
var pin_until := 0
var focus_enabled := false
var combo_enabled := false
var divine_enabled := false
var training_enabled := false
var frost_enabled := false
var slow_enabled := false
var charge := 0
var barrier := 0
var cooldown_until := 0
# Only the server snapshot starts a potion timer. A rejected drink has no timer.
const POTION_MS := [0,5000,4000]
var potion_until := [0,0,0]

func sync_potions(s,body: PackedByteArray) -> void:
	var now := Time.get_ticks_msec()
	for kind in [1,2]:
		var ms := mini(POTION_MS[kind],50*s._u16_of(body,60+kind))
		potion_until[kind]=now+ms if ms else 0

func potion_left(kind: int) -> int:
	return maxi(0,potion_until[kind]-Time.get_ticks_msec())

var cooldown_ms := 0
var rune_rank := 0
var rune_luck := 0
var ward_end := 0
var recovery_hp := 0
var recovery_mp := 0

func sync_skills(s,body: PackedByteArray) -> void:
	rune_rank = s._u8_of(body,50)
	rune_luck = s._u16_of(body,52)
	recovery_hp = s._u16_of(body,53)
	recovery_mp = s._u16_of(body,54)
	ward_end = Time.get_ticks_msec()+50*s._u16_of(body,51)
	cooldown_ms = 50*s._u16_of(body,42)
	var remaining: int = mini(cooldown_ms,50*s._u16_of(body,41))
	cooldown_until = Time.get_ticks_msec()+remaining if remaining else 0
	for i in skill_cost.size():
		skill_cost[i] = s._u32_of(body,43+i if i<4 else 51+i)
	charge = s._u8_of(body,57)
	barrier = s._u32_of(body,58)
	honours = s._u8_of(body,59)
	var steps: int=s._u8_of(body,63)
	leap_enabled = (steps&1)!=0
	wind_enabled = (steps&2)!=0
	slip_enabled = (steps&16)!=0 and s.live_job==5 and (learned&4)!=0
	hero_step_enabled = s.hero_step_enabled and s.live_job==90 and s.live_level>=20 and (learned&2)!=0
	hero_return_enabled = s.hero_return_enabled and s.live_job==90 and s.live_level>=80 and (learned&16)!=0
	hero_parry_enabled = s.hero_parry_enabled and s.live_job==90 and s.live_level>=30 and (learned&4)!=0
	# Older gates also send 57 (zero). They cannot promise this bonus.
	focus_enabled = (steps&4)!=0 and s.live_job==3 and s.live_level>=80 and (learned&16)!=0
	combo_enabled = (steps&8)!=0 and s.live_job==5
	divine_enabled = (steps&32)!=0 and s.live_job==4
	training_enabled = (steps&64)!=0
	frost_enabled = (steps&128)!=0 and s.live_job==2
	# READY.24 and SELF.63 use the same bit for different effects.
	slow_enabled = s.field_slow_enabled and s.live_job in [1,2]
	if focus_enabled:
		charge=clampi(charge,0,3)
	elif combo_enabled or divine_enabled:
		charge=clampi(charge,0,5)

# SELF.57 drives the preview. A click or a windup alone does not spend points.
func combo_bonus() -> int:
	return 6*charge if combo_enabled else 0

func sheath_ready() -> bool:
	return combo_enabled and (learned&32)!=0 and charge>=2

func combo_tip() -> String:
	var label: String="连击 %d / 5\n前四招命中积 1 点，换招多积 1 点。"%charge
	if learned&48:
		label+="\n终结倍率 +%d%%，首次命中回复最大生命的 %d%%。"%[combo_bonus(),charge]
	if learned&32:
		label+="\n归鞘的小盾已亮，命中可获 2.5 秒短盾。" if sheath_ready() else "\n再积 %d 点，归鞘命中可获短盾。"%(2-charge)
	if barrier>0:
		label+="\n当前护盾总量 %d"%barrier
	return label

func blessing_heal() -> int:
	return 2+2*charge if divine_enabled else 0

func divine_tip() -> String:
	var label := "圣能 %d / 5\n圣击、守护契约、庇护首次命中积 1 格。"%charge
	if learned&20:
		label+="\n净水、晨祷实际回血才积 1 格，多人只算一次。"
	if learned&32:
		label+="\n群体祝福倍率 +%d%%，命中回复 %d%% 生命。"%[charge*6,blessing_heal()]
	if learned&62:
		label+="\n支援同区内横纵距离均不超过 6 格的队友。"
	if barrier>0:
		label+="\n当前护盾总量 %d"%barrier
	return label

func divine_notes(no: int,reach: String) -> PackedStringArray:
	var area:="右键点敌 · 射程 %s 格"%reach
	var range_note:="支援以自己为中心，同区横纵各 6 格"
	var gain:="命中后实际回血才积 1 格，多人只算一次"
	match no:
		1: return PackedStringArray([area+" · 单体","命中回复自身 2% 生命，积 1 格圣能"])
		2: return PackedStringArray([area+" · 半径 1.6 格","首次命中积 1 格，自身回血 2% 并获 10% 盾","队友回血 2% 并获 5% 盾",range_note])
		3: return PackedStringArray([area+" · 锁定地面打击两次","首次命中为自己和队友回血 2%","自己另回 1/30 法力",gain,range_note])
		4: return PackedStringArray(["右键点敌 · 攻击自身周围 %s 格"%reach,"首次命中积 1 格，自身回血 2%","自己和队友各获 10% 盾",range_note])
		5: return PackedStringArray([area+" · 半径 2.1 格","首次命中为自己和队友回血 6%",gain,range_note])
		6: return PackedStringArray([area+" · 半径 2.3 格","扣蓝时耗尽圣能，零格也可施放","每格增加 6% 倍率，额外回血 2%","命中全员回血 %d%%，队友另获 5%% 盾"%blessing_heal(),range_note])
	return PackedStringArray([area])

func piercing_percent() -> int:
	return 188+12*clampi(charge,0,3)

func cooldown_left() -> int:
	return maxi(0,cooldown_until-Time.get_ticks_msec())

func bind_skill(s,no: int) -> void:
	var row: Array = SKILLS[s.live_job][no-1]
	if row.is_empty():
		return
	if not learned & (1<<(no-1)):
		notice(row[0]+"    "+requirement(s.live_job,no))
		return
	cancel()
	if armed:
		save_pattern(false)
	bound = no
	notice("右键已绑定  "+skill_name(s.live_job))
	s._sync_map()

func hunt_ready(job: int) -> bool:
	return job>=1 and job<=6 and not ((books|learned)&2) and beasts>=10 and fangs>=5

func requirement(job: int,no: int) -> String:
	if job==90:
		return "Lv.%d 恢复"%[1,20,30,10,80,140][no-1]
	if no>=2 and no<=4 and books&(1<<(no-1)):
		return "已领书 · Lv.%d 解锁"%((no-1)*10)
	return ["","Lv.10 猎证","Lv.20 狼谷","Lv.30 西井","Lv.80 哨所","Lv.140 沉没神殿"][no-1]

# One ordered pass per enemy click. Only a matching authoritative hit or
# area commit consumes a step. Cooldown rejections never consume a step.
const CHAIN_PATH:="user://skill_sequences.cfg"
const CHAIN_LIMIT:=6
var chain_key:=""
var pattern:Array[int]=[]
var armed:=false
var pending:Array[int]=[]
var cast_seq:=0
var cast_wait:=0
var retry_after:=0
var attempts:=0
var bound := 1

func load_pattern(s) -> void:
	var key:=("%s|%s|%d|%d"%[s.session_host,s.login_edit.text.strip_edges(),s.live_cid,s.live_job]).sha256_text()
	if key==chain_key:
		return
	cancel()
	chain_key=key
	pattern.clear()
	armed=false
	var config:=ConfigFile.new()
	if not FileAccess.file_exists(CHAIN_PATH) or config.load(CHAIN_PATH)!=OK:
		return
	var steps=config.get_value(key,"steps",[])
	if not steps is Array or steps.size()>CHAIN_LIMIT:
		return
	for index in steps:
		if not index is int or not usable(s.live_job,index):
			pattern.clear()
			return
		pattern.append(index)
	armed=not pattern.is_empty() and config.get_value(key,"enabled",false)==true

func usable(job:int,no:int) -> bool:
	return no>=1 and no<=SKILLS.get(job,[]).size() and not SKILLS[job][no-1].is_empty() and (learned&(1<<(no-1)))!=0

func save_pattern(enabled:bool) -> void:
	cancel()
	armed=enabled and not pattern.is_empty()
	if chain_key.is_empty():
		return
	var config:=ConfigFile.new()
	if FileAccess.file_exists(CHAIN_PATH):
		config.load(CHAIN_PATH)
	config.set_value(chain_key,"steps",pattern)
	config.set_value(chain_key,"enabled",armed)
	if config.save(CHAIN_PATH)!=OK:
		notice("无法保存连击，本次登录中仍可使用")

func active_slot() -> int:
	return bound if pending.is_empty() else pending[0]

func committed(s,body:PackedByteArray) -> void:
	if cast_seq==0 or s._u32_of(body,2)!=cast_seq or s._u32_of(body,5)!=s.live_job*100+active_slot():
		return
	cast_seq=0
	attempts=0
	pending.pop_front()
	if pending.is_empty():
		cancel()
	else:
		retry_after=Time.get_ticks_msec()+150

func cast_failed(seq:int) -> void:
	if cast_seq and seq==cast_seq:
		cancel()
		notice("连击中止，请检查目标、距离和法力")

var honours := 0
var learned := 1
var mastery := [0,0,0,0,0,0]
var books := 1
var beasts := 0
var fangs := 0
var bonus := 0
var drops := {}
var flights: Array[Dictionary] = []
var animate_until := -100.0
var mode := ""
var target := 0
var point := Vector2i.ZERO
var last_goal := Vector2i(-1,-1)
var retry := 0
var next_hit := 0
var last_basic := 0
var rejected_tick := 0
var basic_ready_tick := 0
var deadline := 0
var tip := ""
var expires := 0
const RECEIPT_MS := 8000
const PRIORITY_MS := 1500
var server_tip := ""
var server_until := 0
var paired_tip := ""
var paired_until := 0

func skill_name(job: int) -> String:
	return SKILLS.get(job,SKILLS[1])[bound-1][0]

const WAR_CRY := "命中获得护盾，嘲讽受伤的野外普通怪 2 秒"
const WAR_CRY_LIMIT := "精英、首领和高塔怪免疫嘲讽，已起手的攻击不会改换目标。"

# Earlier gates resolve 103 around the caster, so stay inside that radius.
func skill_reach(job: int,no: int) -> float:
	return 4. if leap_enabled and job==1 and no==3 else SKILLS[job][no-1][1]

func skill_notes(job: int,no: int) -> PackedStringArray:
	var distance := skill_reach(job,no)
	var reach := str(int(distance)) if distance==floorf(distance) else String.num(distance,2)
	if job==4 and divine_enabled:
		return divine_notes(no,reach)
	if job==90 and no==3 and hero_parry_enabled:
		return PackedStringArray(["右键点敌 · 射程 %s 格"%reach,"野外命中后 0.5 秒内招架首次直击","只挡普通怪和精英，无法抵挡地面预警"])
	if job==90 and no==5 and hero_return_enabled:
		return PackedStringArray(["右键点敌 · 周身 %s 格，命中获得护盾"%reach,"野外点地穿步后，星钉保留 5 秒","右键点空地 · 回到星钉附近，最远 8 格","返程基础耗蓝 4.2%，不攻击、不加盾"])
	if job==90 and no==2 and hero_step_enabled:
		return PackedStringArray(["右键点敌 · 原地直线攻击 %s 格"%reach,"右键点空地 · 穿行至落点，最多击中 5 敌","落点需避开敌人和预警，不可穿墙","空穿消耗法力并冷却，不增加熟练度"])
	if job==5 and no==3 and slip_enabled:
		var lines:=PackedStringArray(["右键点敌 · 原地直线攻击 %s 格"%reach,"右键点空地 · 穿行至落点，最多击中 4 敌","空穿不积点，落点需避开敌人和预警"])
		if combo_enabled:
			lines.append("首次命中积 1 点，换招多积 1 点")
		return lines
	if job==5 and combo_enabled:
		var gain:="首次命中积 1 点，换招多积 1 点"
		match no:
			1: return PackedStringArray(["自动接近至 %s 格内施放"%reach,gain])
			2: return PackedStringArray(["右键点敌 · 周身 %s 格，命中得护盾"%reach,gain])
			3: return PackedStringArray(["直线穿透 %s 格 · 起手后方向固定"%reach,gain])
			4: return PackedStringArray(["射程 %s 格 · 锁定地面后追击两次"%reach,"多段命中只结算一次连击",gain])
			5,6:
				var notes:=PackedStringArray(["周身 %s 格 · 出手消耗全部连击点"%reach,"每点提高 6% 倍率，零点也可施放","首次命中每点回复 1% 最大生命"])
				if no==6:
					notes.append("至少 2 点时，首次命中获得 2.5 秒短盾")
				return notes
	match job*100+no:
		103:
			if leap_enabled:
				var leap:=PackedStringArray(["%s 格内跃向目标附近的空地"%reach,"落点半径 1.5 格   ·   最多 4 个目标"])
				if slow_enabled:
					leap.append("野外造成伤害后减速 20%，持续 1.5 秒")
					leap.append("首领与破门兽上限 15%，不影响扑击")
				return leap
		104:
			return PackedStringArray(["半径 %s 格   ·   最多 6 个目标"%reach,WAR_CRY])
		304:
			if wind_enabled:
				return PackedStringArray(["右键 3 格内空地   ·   冲刺并获得短时护盾","右键点敌仍会攻击，点地不造成伤害"])
		203:
			return PackedStringArray(["射程 %s 格   ·   前摇 0.4 秒后锁定地面"%reach,"再过 1 秒落下，半径 2 格，不追踪移动目标"])
		204:
			if slow_enabled:
				return PackedStringArray(["射程 %s 格   ·   目标周围 2 格，最多 6 敌"%reach,"野外造成伤害后减速 30%，持续 2 秒","首领与破门兽上限 15%，不影响扑击","减速取较强效果，高塔怪免疫"])
		206:
			var notes:=PackedStringArray(["自身周围 %s 格   ·   最多 8 个目标"%reach])
			if frost_enabled:
				notes.append("野外定身 1.2 秒，精英 0.6 秒")
				notes.append("只限移动，仍能攻击和扑击")
				notes.append("首领、活动怪和高塔怪免疫定身")
			return notes
		205,302,306,403,504,605:
			var pulse: String={205:"两次灼烧",302:"三轮箭雨",306:"三轮连射",403:"两次净水",504:"两次追记",605:"两次打击"}[job*100+no]
			return PackedStringArray(["射程 %s 格   ·   %s"%[reach,pulse],"前摇结束锁定地面，后续攻击留在原处"])
		305:
			var line: String="直线穿透 %s 格   ·   起手后方向固定"%reach
			if focus_enabled:
				return PackedStringArray([line,"站定每秒积 1 格，移动每半秒减 1 格","空槽也能射击，出手消耗全部专注","每格增加 12 个百分点，倍率 188% 至 224%"])
			return PackedStringArray([line])
		301,503,9002:
			return PackedStringArray(["直线穿透 %s 格   ·   起手后方向固定"%reach])
	return PackedStringArray(["自动接近至 %s 格内施放"%reach])

func notice(value: String) -> void:
	tip = value
	expires = Time.get_ticks_msec()+2300

# A single tower clear can unlock a skill and award an item. Show the
# latest two distinct receipts, each with its own expiry across floors.
func system_notice(value: String) -> void:
	var now := Time.get_ticks_msec()
	if value!=server_tip:
		paired_until=server_until if server_until-now>RECEIPT_MS-PRIORITY_MS else 0
		paired_tip=value+"\n"+server_tip if paired_until else ""
	server_tip=value
	server_until=now+RECEIPT_MS
	tip=value
	expires=server_until

func active_notice(now: int) -> String:
	if now<server_until and (tip==server_tip or server_until-now>RECEIPT_MS-PRIORITY_MS or now>=expires):
		return paired_tip if now<paired_until else server_tip
	return tip if now<expires else ""

# A refused basic attack did not consume the weapon interval. Only adjust
# the timer for the same click that is still tracking the same live foe.
# Never queue a skill, spend mana, change cooldowns, or send from a receipt.
func combat_wait(s,body: PackedByteArray,code: int) -> bool:
	if code not in [1007,1016]:
		return false
	var fields: Dictionary=s._fields(body)
	for tag in [1,9,10,11,12,13]:
		if not fields.has(tag) or fields[tag].size()!=(2 if tag in [9,13] else 4):
			return false
	var seq: int=s._u32_of(body,1)
	if not seq or s._u32_of(body,12)!=s.live_scene or s.hp<=0:
		return true
	if s._u32_of(body,10):
		if seq==s.action_seq:
			var ticks: int=s._u16_of(body,13)
			if seq==cast_seq and target==s._u32_of(body,11) and s._u32_of(body,10)==s.live_job*100+active_slot():
				if attempts>=5:
					cast_failed(seq)
				else:
					cast_seq=0
					retry_after=Time.get_ticks_msec()+maxi(250,50*maxi(ticks,s._u16_of(body,9))+60)
				return true
			notice("技能还需 %.1f 秒"%(ceili(ticks*.5)*.1) if ticks else "正在收招，请稍候")
		return true
	if code==1007 and mode=="attack" and last_basic==seq and target==s._u32_of(body,11):
		last_basic=0
		# Allow a small margin across tick boundaries. The next normal field
		# update checks the range and target again before sending anything.
		var remaining: int=s._u16_of(body,9)
		var wait_ms:=maxi(50,remaining*50+12)
		next_hit=Time.get_ticks_msec()+wait_ms
		var stamped: bool=fields.has(14) and fields.has(15) and fields[14].size()==4 and fields[15].size()==4
		rejected_tick=s._q_of(body,14) if stamped else 0
		basic_ready_tick=rejected_tick+remaining if rejected_tick>0 and rejected_tick<(1<<62) else 0
		s.basic_deferred.emit(target,seq,wait_ms)
	return true

func ground_commit(s,body: PackedByteArray) -> void:
	# A reject and the later area commit can be read in the same frame.
	# The gate's deadline already includes the weapon interval. Only
	# subtract time proven to have elapsed on that same field.
	if mode!="attack" or not basic_ready_tick or last_basic or s.hp<=0:
		return
	if s._u32_of(body,1)!=s.live_scene or s._u32_of(body,5) not in [203,302]:
		return
	var tick: int=s._q_of(body,7)
	if tick<=rejected_tick or tick>basic_ready_tick:
		return
	next_hit=mini(next_hit,Time.get_ticks_msec()+maxi(50,(basic_ready_tick-tick)*50+12))
	basic_ready_tick=0

func cancel() -> void:
	pending.clear()
	attempts=0
	cast_seq=0
	retry_after=0
	last_basic=0
	basic_ready_tick=0
	mode = ""
	last_goal = Vector2i(-1,-1)
	retry = 0

func leave() -> void:
	clear_pin()
	cancel()
	next_hit = 0
	drops.clear()
	flights.clear()
	expires = 0

func ground(s,body: PackedByteArray) -> void:
	if s._u32_of(body,1)!=s.live_scene or s._str_of(body,2)!=s.map_view.map_key:
		return
	var rows := {}
	var fields: Dictionary=s._fields(body)
	var landed:=false
	for i in mini(12,s._u8_of(body,3)):
		var v: PackedStringArray = s._str_of(body,4+i).split(",")
		if v.size() not in [5,6]:
			return
		var id := int(v[0])
		var tpl := int(v[2])
		var amount := int(v[5]) if v.size()==6 else 0
		if id<=0 or rows.has(id) or (tpl==0)!=(amount>0):
			return
		# Entitlement can change without a new item revision. Keep the landing
		# time and slot. A malformed later row must not mutate the old snapshot.
		var raw: PackedByteArray=fields.get(16+i,PackedByteArray())
		var priority:=int(raw[0]) if raw.size()==1 and raw[0] in [1,2,3] else 0
		if drops.has(id) and drops[id].rev==int(v[1]):
			rows[id]=drops[id]
			if drops[id].get("priority",0)!=priority:
				rows[id]=drops[id].duplicate()
				rows[id].priority=priority
			continue
		var now: float = s.map_view.tick_now+s.map_view.sub_tick
		var item: Dictionary = Bag.template(tpl) if tpl else {}
		rows[id] = {"rev":int(v[1]),"tpl":tpl,"at":Vector2i(int(v[3]),int(v[4])),
			"grade":s._u8_of(body,32+i),"plus":s._u8_of(body,48+i),
			"title":"%d AQUA"%amount if amount else item.get("name","物品"),
			"coin":amount,"icon":Loot.kind(tpl,item),"born":now,"priority":priority}
		landed=true
	if landed:
		animate_until=s.map_view.tick_now+s.map_view.sub_tick+Loot.LAND_TICKS
	Loot.arrange(rows)
	drops = rows
	s.map_view.queue_redraw()

func picked(s,body: PackedByteArray) -> void:
	if s._u32_of(body,1)!=s.live_scene:
		return
	var id: int = s._q_of(body,2)
	var row: Dictionary = drops.get(id,{})
	if row.is_empty() or row.tpl!=s._u32_of(body,4) or row.coin!=s._u32_of(body,5):
		return
	drops.erase(id)
	if s._u8_of(body,6)==Bag.OVERFLOW:
		notice("行囊已满，物品已保存至背包的暂存页")
	var c = s.map_view
	var now: float = c.tick_now+c.sub_tick
	if not Loot.Comfort.reduced:
		flights.append({"slot":row.slot,"icon":row.icon,"tpl":row.get("tpl",0),"start":now})
		animate_until = maxf(animate_until,now+Loot.CLAIM_TICKS)
	c.sound.cue(Loot.SOUNDS[row.icon],Grid.design_of(Vector2(row.slot)*0.5,c.camera()).x)
	c.queue_redraw()


func plates(c) -> Dictionary:
	var result := {}
	var cam: Vector2 = c.camera()
	for id in drops:
		result[id] = Loot.rect(drops[id],cam,c.tick_now+c.sub_tick)
	return result

static func monster_at(c,cell: Vector2i) -> Dictionary:
	var mob: Dictionary = c.visible_mob(cell)
	return c.visible_mob(cell+Vector2i.UP) if mob.is_empty() else mob

func draw(c) -> void:
	if treasure:
		treasure.mark(c)
	var font := ThemeDB.fallback_font
	for cell: Vector2i in c.portals:
		var at := Grid.design_of(Vector2(cell)+Vector2(.5,.5),c.camera())
		c.draw_arc(at,23,0,TAU,32,Color("80fff1"),3,true)
		c.draw_string_outline(font,at+Vector2(-95,-35),c.portals[cell],HORIZONTAL_ALIGNMENT_CENTER,190,17,5,Color.BLACK)
		c.draw_string(font,at+Vector2(-95,-35),c.portals[cell],HORIZONTAL_ALIGNMENT_CENTER,190,17,Color("80fff1"))
	var now: float = c.tick_now+c.sub_tick
	var boxes := plates(c)
	var cursor: Vector2 = c.get_local_mouse_position()
	var over_drop := false
	for id in boxes:
		var box: Rect2 = boxes[id]
		over_drop = over_drop or box.has_point(cursor)
		if Rect2(-42,46,1364,592).has_point(box.get_center()):
			Loot.ground(c,drops[id],box,now,box.has_point(cursor) or (mode=="pick" and target==id))
	for i in range(flights.size()-1,-1,-1):
		var t: float = (now-flights[i].start)/Loot.CLAIM_TICKS
		if t>=1.0 or t<0.0 or Loot.Comfort.reduced:
			flights.remove_at(i)
		else:
			Loot.collect(c,flights[i],c.camera(),t)
	if not (over_drop or c.chart.opened or c.journal.opened or c.bell.opened) and c.get_viewport().gui_get_hovered_control()==c:
		var mob := monster_at(c,c.cell_of(cursor,c.camera()))
		if not mob.is_empty() and mob.hp>0:
			Relic.enemy_name(c,mob,52)
	var note := ""
	if mode=="talk":
		note = "前往  "+c.bell.NAMES[target]+"    ·    点击空地取消"
	if Time.get_ticks_msec()<expires:
		note = tip
	if note!="":
		c.draw_rect(Rect2(408,504,464,34),Color("101f2ef0"))
		c.draw_string(font,Vector2(408,528),note,HORIZONTAL_ALIGNMENT_CENTER,464,18,Color("ffdc9a"))

func visit(s,index: int) -> void:
	var c = s.map_view
	if index not in c.bell.choices(c):
		return
	c.bell.opened = false
	start(s,"talk",index,c.bell.at(index))

func start(s,action: String,id: int,at: Vector2i) -> void:
	cancel()
	s.held_direction = 0
	if action=="skill" and id>0 and armed:
		for no in pattern:
			if not usable(s.live_job,no):
				notice("连击中有未解锁的技能，请重新设置")
				return
		pending.assign(pattern)
	mode = action
	target = id
	point = at
	deadline = Time.get_ticks_msec()+90000
	if action in ["attack","skill"]:
		s.map_view.gait.alert(s.map_view.tick_now+s.map_view.sub_tick)
	s.map_view.target_eid = id if mode in ["attack","skill"] else 0
	step(s)

func click(s,event: InputEventMouseButton) -> void:
	var c = s.map_view
	if c.chart.opened or c.journal.opened or c.bell.opened:
		return
	var left := event.button_index==MOUSE_BUTTON_LEFT
	var pos := event.position
	var cell: Vector2i = c.cell_of(pos,c.camera())
	if left:
		if c.portals.has(cell):
			start(s,"portal",0,cell)
			return
		if treasure and treasure.pick_flat(s,pos):
			return
		var boxes := plates(c)
		for id in boxes:
			if boxes[id].has_point(pos):
				start(s,"pick",id,drops[id].at)
				return
		if c.map_key in c.chart.CITIES:
			var chest := Grid.design_of(Vector2(Bag.COUNTER)+Vector2(.5,0),c.camera())
			if Rect2(chest-Vector2(49,100),Vector2(98,109)).has_point(pos):
				s._visit_vault()
				return
		if c.map_key in ["sylvan","arcana"]:
			for at in [Vector2i(57,29),Vector2i(27,35)]:
				var contact := Grid.design_of(Vector2(at)+Vector2(0.5,0),c.camera())
				if Rect2(contact-Vector2(46,136),Vector2(92,140)).has_point(pos):
					start(s,"shop" if at.x==57 else "smith",0,at)
					return
		if c.bell.ready:
			for i in c.bell.choices(c):
				var foot := Grid.design_of(Vector2(c.bell.at(i))+Vector2(0.5,0),c.camera())
				if Rect2(foot-Vector2(47,158),Vector2(94,162)).has_point(pos):
					visit(s,i)
					return
	var mob := monster_at(c,cell)
	if not mob.is_empty():
		start(s,"attack" if left else "skill",mob.eid,Vector2i(mob.x,mob.y))
	elif left:
		cancel()
		c.target_eid = 0
		s._server_move(cell,event.ctrl_pressed or (not event.shift_pressed and s._cheb(c.here,cell)<=2),true)
	elif ground_skill(s):
		for box in plates(c).values():
			if box.has_point(pos):
				return
		step_to_ground(s,cell)
	else:
		notice("右键点击怪物施放  "+skill_name(s.live_job))

func wind_bound(s) -> bool:
	return wind_enabled and s.live_job==3 and bound==4 and (learned&8)!=0

func can_cross(id: int) -> bool:
	return (id==503 and slip_enabled) or (id==9002 and hero_step_enabled)

func clear_pin() -> void:
	pin_cell=Vector2i(-1,-1)
	pin_origin=0
	pin_until=0

# SCENE carries the original cell, not a guaranteed landing. The gate may
# choose a nearby cell at windup. A replay cannot extend the same pin.
func sync_pin(s,body: PackedByteArray) -> void:
	var c=s.map_view
	if (s.live_job!=90 or not s.hero_return_enabled or not s.move_origin or s.floor_id or c.maze_floor
			or s._u32_of(body,1)!=s.live_scene or s._q_of(body,3)!=s.live_cid):
		clear_pin()
		return
	var q:=Vector2i(s._u16_of(body,47),s._u16_of(body,48))
	var ticks: int=s._u16_of(body,49)
	var cell:=q/4
	if (ticks<=2 or ticks>100 or q%4!=Vector2i(2,2) or cell.x>=c.w or cell.y>=c.h
			or cell.x/192!=c.here.x/192):
		clear_pin()
		return
	var until:=Time.get_ticks_msec()+ticks*50
	pin_until=mini(pin_until,until) if pin_origin==s.move_origin and pin_cell==cell else until
	pin_cell=cell
	pin_origin=s.move_origin

func pin_left(s) -> int:
	if (not pin_origin or pin_origin!=s.move_origin or not hero_return_enabled or not s.hero_return_enabled
			or s.live_job!=90 or s.live_level<80 or not (learned&16) or s.hp<=0
			or s.floor_id or s.map_view.maze_floor or s.road.room):
		return 0
	var left:=pin_until-Time.get_ticks_msec()
	return left if left>100 else 0

func ground_skill(s) -> int:
	if wind_bound(s):
		return 304
	if s.live_job==5 and bound==3 and slip_enabled and learned&4 and s.move_origin:
		return 503
	if s.live_job==90 and bound==2 and hero_step_enabled and learned&2 and s.move_origin:
		return 9002
	if bound==5 and pin_left(s):
		return 9005
	return 0

static func open_step(c,cell: Vector2i) -> bool:
	return cell.x/192==c.here.x/192 and c.walkable(cell.x,cell.y) and not c.safe_at(cell) and not c.portals.has(cell)

# Walking uses a stricter corner check than shooting. Never detour or
# select a different landing. Moving enemies and hazards are checked again
# by the server at release, so this is only a local ground preview.
static func step_clear(c,cell: Vector2i,reach: float) -> bool:
	var start: Vector2i=c.here
	if start==cell or start.distance_squared_to(cell)>reach*reach or not open_step(c,start):
		return false
	var offset: Vector2i=cell-start
	var steps:=maxi(absi(offset.x),absi(offset.y))
	var prev:=start
	for i in range(1,steps+1):
		var next:=Vector2i(Vector2(start).lerp(Vector2(cell),float(i)/steps).round())
		if not open_step(c,next):
			return false
		if prev.x!=next.x and prev.y!=next.y and (not open_step(c,Vector2i(prev.x,next.y)) or not open_step(c,Vector2i(next.x,prev.y))):
			return false
		prev=next
	return c.mob_at(cell.x,cell.y).get("hp",0)<=0

func step_error(job: int) -> String:
	var reach:=skill_reach(job,bound)
	var label:=str(int(reach)) if reach==floorf(reach) else String.num(reach,2)
	return "%s需要 %s 格内无阻挡的空地"%[skill_name(job),label]

func step_to_ground(s,cell: Vector2i) -> void:
	var id:=ground_skill(s)
	if not id or s.hp<=0 or s.road.room:
		return
	var c=s.map_view
	var label:=skill_name(s.live_job)
	if c._player_safe():
		notice("离开安全区后可使用"+label)
		return
	if id==9005:
		# Any empty terrain selects the return. Never send the cursor
		# coordinate or apply the point-blank attack's reach or MP cost.
		if not c.walkable(cell.x,cell.y):
			notice("选择空地返回星钉")
			return
		if c.here==pin_cell:
			notice("已经站在星钉上")
			return
		if cooldown_left():
			notice("返身冷却中")
			return
		cell=pin_cell
	elif s.floor_id or not step_clear(c,cell,skill_reach(s.live_job,bound)):
		notice(step_error(s.live_job))
		return
	cancel()
	c.target_eid=0
	s.held_direction=0
	notice("施放  "+label)
	s._server_attack(0,id,cell)

func request_pick(s,id: int) -> void:
	if drops.has(id):
		s._send(0x5202,s._u32(1,s.live_scene)+s._str(2,"pick")+s._q(3,1)+s._q(5,1)+s._u32(7,0)+s._q(8,id)+s._q(10,drops[id].rev))

# Same corner rule as the server. When a wall blocks a shot, keep routing.
static func clear_shot(c,a: Vector2i,b: Vector2i) -> bool:
	var d := (b-a).abs()
	var step_dir := (b-a).sign()
	var ix := 0
	var iy := 0
	while ix<d.x or iy<d.y:
		var side := (1+2*ix)*d.y-(1+2*iy)*d.x
		if side==0 and not c.walkable(a.x+step_dir.x,a.y) and not c.walkable(a.x,a.y+step_dir.y):
			return false
		if side<=0:
			ix+=1
			a.x+=step_dir.x
		if side>=0:
			iy+=1
			a.y+=step_dir.y
		if not c.walkable(a.x,a.y):
			return false
	return true

# Use the same range and corner checks for the hover hint and the next step.
# This answers only whether the client would approach. The gate decides hits.
const BASIC := 1
const SKILL := 2

func within_reach(s,at: Vector2i) -> int:
	var c = s.map_view
	var distance := Vector2(c.here).distance_to(Vector2(at))
	var mask := BASIC if distance<=Bag.profile(s.main_tpl,s.live_job,s.weapon_reach_enabled).y else 0
	if distance<=skill_reach(s.live_job,active_slot()):
		mask |= SKILL
	if not mask or c._player_safe() or not clear_shot(c,c.here,at):
		return 0
	return mask

func step(s) -> void:
	if mode=="":
		return
	var c = s.map_view
	var now := Time.get_ticks_msec()
	if s.road.room or s.hp<=0 or c.bell.opened or c.journal.opened or c.chart.opened or now>deadline:
		cancel()
		return
	var close: bool = s._cheb(c.here,point)<=2
	if mode=="portal":
		if not c.portals.has(point):
			cancel()
			return
		close = c.here==point
	if mode=="vault":
		if c.map_key not in c.chart.CITIES:
			cancel()
			return
		close = s._at_vault()
	if mode in ["attack","skill"]:
		var found := false
		for m in c.mobs:
			if m.eid==target:
				point = Vector2i(m.x,m.y)
				found = true
				break
		if not found:
			cancel()
			return
		if not pending.is_empty():
			if cast_seq:
				if now>cast_wait:
					cast_failed(cast_seq)
				return
			if now<retry_after or cooldown_left()>0:
				return
			if s.mp<skill_cost[active_slot()-1]:
				notice("法力不足，连击中止")
				cancel()
				return
		close = (within_reach(s,point) & (SKILL if mode=="skill" else BASIC))!=0
	if mode=="pick" and not drops.has(target):
		cancel()
		return
	if not close:
		if now>=retry and (last_goal!=point or now>=retry+2000):
			last_goal = point
			retry = now+400
			s._server_move(c.approach(point),false,true,true)
		return
	if last_goal!=Vector2i(-2,-2):
		s._server_move(c.here,false,true,true,true)
		last_goal = Vector2i(-2,-2)
	match mode:
		"portal":
			s._server_interact(14 if c.maze_floor and point==c.MAZE_START else 13)
		"vault":
			s._open_vault()
		"shop","smith":
			s._push_panel("商店" if mode=="shop" else "修理")
		"talk":
			c.bell.select(c,target)
		"pick":
			request_pick(s,target)
		"attack":
			if now>=next_hit:
				basic_ready_tick=0
				s._server_attack(target)
				last_basic=s.action_seq
				next_hit = now+int(Bag.profile(s.main_tpl,s.live_job,s.weapon_reach_enabled).x)*50+50
			return
		"skill":
			if not pending.is_empty():
				var no:=active_slot()
				s._server_attack(target,s.live_job*100+no)
				attempts+=1
				cast_seq=s.action_seq
				cast_wait=now+8000
				notice("连击 %d/%d    %s"%[pattern.size()-pending.size()+1,pattern.size(),SKILLS[s.live_job][no-1][0]])
				return
			s._server_attack(target,s.live_job*100+bound)
			notice("施放  "+skill_name(s.live_job))
	cancel()
