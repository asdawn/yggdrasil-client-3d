extends RefCounted
## Display only. The server validates both hands and returns displaced items together.
# Skill IDs follow the character's original profession, even after Noa.
const SKILL := {1011:104,1012:301,1013:202,1014:402,1015:501}
const WEAPON := {1011:"单剑",1012:"弓",1013:"短杖",1014:"权杖",1015:"影刃"}

static func known(tpl: int) -> bool:
	return SKILL.has(base(tpl)) and tpl%1000 in range(1,201)

static func matches(weapon: int,off: int) -> bool:
	if weapon%1000 not in range(1,201) or off%1000 not in range(1,201):
		return false
	var family:=1001 if weapon==1090001 else base(weapon)
	if weapon==1074040 or family in [1022,1023]:
		family=1002
	return family in range(1001,1007) and family+10==base(off)

static func stat(tpl: int) -> String:
	var lv:=tpl%1000
	match base(tpl):
		1011: return "护甲 +%d"%((3*lv+19)/10)
		1012: return "暴击 +2%"
		1013,1014: return "法力上限 +%d"%(10+lv)
		1015: return "暴击 +1.5%"
	return ""

static func problem(main: Dictionary,off: Dictionary,job: int,level: int) -> String:
	var family: int=base(off.tpl)
	if not known(off.tpl) or SKILL[family]/100!=job:
		return "仅限原职业的副手"
	if level<off.tpl%1000:
		return "需要 Lv.%d"%(off.tpl%1000)
	if not matches(main.get("tpl",0),off.tpl):
		return "需配"+WEAPON[family]
	if level<main.tpl%1000:
		return "主手等级不足"
	if main.get("dur",0)<=0:
		return "请先修理主手"
	if off.get("dur",0)<=0:
		return "请先修理副手"
	return ""

static func lesson(tpl: int,mouse,job: int) -> String:
	var skill: int=SKILL[base(tpl)]
	var index:=skill%100-1
	var title: String=mouse.SKILLS[skill/100][index][0]
	if job!=skill/100 or not (mouse.learned&(1<<index)):
		return title+"（未学）"
	return title+" +8%"

static func summary(main: Dictionary,off: Dictionary,host) -> String:
	var issue:=problem(main,off,host.live_job,host.live_level)
	return stat(off.tpl)+"   "+(lesson(off.tpl,host.field_mouse,host.live_job) if issue.is_empty() else issue)

static func tooltip(main: Dictionary,off: Dictionary,host) -> String:
	var issue:=problem(main,off,host.live_job,host.live_level)
	var condition: String="搭配"+WEAPON[base(off.tpl)]+"，两手完好时生效"
	if not issue.is_empty():
		condition="未生效 · "+issue
	var note:=stat(off.tpl)+"    "+lesson(off.tpl,host.field_mouse,host.live_job)
	return condition+"\n"+note+"\n学会对应技能后，野外直接伤害、治疗和护盾 +8%。\n与职业加成相加。不能强化或刻纹。"

static func base(tpl:int) -> int:
	var family:=tpl/1000
	return int({1201:1002,1202:1011,1203:1003,1204:1021,1205:1022,1206:1004,1207:1003,1208:1011,1209:1011,1210:1001,1211:1005,1212:1001}.get(family,family))
