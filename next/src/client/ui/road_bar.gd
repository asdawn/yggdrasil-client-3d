extends RefCounted

const NAMES := ["", "重弓","快弓","巨剑","盾剑","焰杖","雷杖"]
const TECH := ["","F  列盾 · 站定护住圈内队友 0.6 秒","F  霜缚 · 耗两层火，锁招延迟 0.8 秒","F  侧跃 · 方向键选落点，带蓄力闪出红区即满弓"]
const COUNTER := ["","格挡","雷爆","诱导箭"]
const PRIMARY := ["","近身按住空格裂斩","按住空格叠火","空格蓄力，松开发射"]
const TIP := ["","快撞到时按 Shift，格挡后反击。","红线时按 Shift，耗尽火层断冲。","半蓄按 Shift 重新引牛，再横移。"]

static func bind_kit(id: int) -> String:
	return NAMES[id] if id >= 1 and id <= 6 else "未选"

static func show_recovery(p: Dictionary, rate:=20.0) -> String:
	if p.Work > 0:
		return "拆除中"
	if p.Guard > 0:
		return "格挡 %.2f 秒" % (p.Guard/rate)
	if p.Recovery > 0:
		return "硬直 %.2f 秒" % (p.Recovery/rate)
	match int(p.Kit.Job):
		1: return "下一击强化" if p.Power > 0 else "近身裂斩"
		2: return "火层 %d / 3" % p.Power
		_: return "满弓" if p.Charge >= 24 else "蓄力"

static func draw_cost(p: Dictionary) -> int:
	return 8 if p.get("Relic",0)==6 else 12

static func rescue_ticks(p: Dictionary) -> int:
	return 12 if p.get("Knife",false) else 20

static func show_cooldowns(p: Dictionary, phase := "lock", rate:=20.0) -> String:
	var available := "就绪"
	if p.Cooldown > 0:
		available = "%.2f 秒" % (p.Cooldown/rate)
	elif p.Recovery > 0 or p.Work > 0:
		available = "忙碌"
	elif p.Kit.Job == 2 and p.Power == 0:
		available = "缺火层"
	elif p.Kit.Job == 3 and p.Charge < draw_cost(p):
		available = "需蓄 8 拍" if draw_cost(p)==8 else "需半蓄"
	elif p.Kit.Job != 1 and phase != "lock":
		available = "等待红线"
	return "Shift  %s · %s" % [COUNTER[int(p.Kit.Job)],available]

static func tech_status(p: Dictionary, state: Dictionary) -> String:
	if p.HP<=0:
		return "倒下"
	if p.TechCD>0:
		return "%.1f 秒" % (ceilf(p.TechCD*10.0/(12 if state.get("Practice",false) else 20))/10)
	if p.Guard>0 or p.Work>0 or p.Recovery>0:
		return "忙碌"
	if p.Kit.Job==2:
		if state.get("ChillUntil",0)>state.Tick:
			return "已延迟"
		if p.Power<2:
			return "需两火"
		if state.Phase not in ["lock","thread","front","echo","crush"]:
			return "等锁定"
	return "就绪"

static func cost(p: Dictionary, rate:=20.0) -> String:
	var trade := ""
	match int(p.Kit.Job):
		1: trade = "格挡 %.2f 秒 · 挡中强化下一击" % (p.Kit.GuardWindow / rate)
		2: trade = "保留一层火 · 放弃撞栅" if p.get("Relic",0)==6 else "消耗全部火层 · 断冲也会放弃撞栅"
		3: trade = "蓄 8 拍 · 改向后仍需闪避" if draw_cost(p)==8 else "消耗半蓄以上 · 改向后仍需闪避"
	return "%s    冷却 %.2f 秒" % [trade, p.Kit.Cooldown / rate]

static func progress(p: Dictionary) -> float:
	if p.Work > 0:
		return p.Work / [40.0,20.0,60.0][int(p.get("Tool",0))]
	match int(p.Kit.Job):
		1: return p.Guard / float(p.Kit.GuardWindow) if p.Guard > 0 else minf(1,p.Power / 14.0)
		2: return p.Power / 3.0
		_: return p.Charge / 24.0
