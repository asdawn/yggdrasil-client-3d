# Code-adjacent 只读表：由 tools/godot/uidata2gd.mjs 从 dataspec/{classes,portals,maps}.toml 转写（勿手改）。
# 用途：P4 技能屏/地图屏/传送列表 + P6 错误码文案。服务端为唯一裁决方，此表仅 UI 展示。
class_name UiData
extends RefCounted

# 错误码 -> 玩家可读文案（P6：server_error 信号过去有发无接，err21~26 全静默）
const ERRORS := {
  1: "协议版本不符：客户端过旧，请用仓库重新导出的版本",
  2: "指令时序异常（多为断线瞬间误操作），会自动重连",
  3: "职业不存在：请重新选择职业",
  4: "无法进入世界：角色数据异常或地图已满",
  5: "技能槽无效",
  6: "法力不足",
  7: "服务器未开放 GM 指令（或该账号不在 -gm-accounts 白名单）",
  8: "登录凭证被拒",
  9: "请先登录（注册）再进入游戏",
  10: "昵称已被占用，请直接登录",
  11: "物品不存在（GM 的 key 拼错）",
  12: "穿戴条件不足：等级/职业/属性不够",
  13: "背包已满",
  14: "这个格子是空的",
  15: "金币不足",
  16: "该商品不在当前货架",
  17: "这是别人的掉落（首拾保护中）",
  18: "该档位受赛季限制，暂未开放（强化档位或翅膀代数）",
  19: "强化材料不足",
  20: "该技能已经学会",
  21: "技能未学习：需要先读技能书",
  22: "转职条件不足：等级或试炼进度未达成",
  23: "无法传送：传送口太远、等级不足或目标地图未开放",
  24: "组队操作被拒：不在队/队已满/目标非法/重复操作",
  25: "说话太快了（冷却 0.5 秒）",
  26: "Lua 战斗表热载失败：坏表已回退，服务端仍用上一版公式",
  27: "没有这个账号，可以注册",
  28: "口令不正确",
  29: "昵称不合法：2~16 位字母/数字/下划线",
  30: "GM 参数越界（金币/等级/数量有上限，见服务端日志审计行）",
  31: "服务器或该地图人数已满，请稍后再试（可先待在游戏内，或换一张图）",
  43: "注册需要邀请码：向邀请你的人要一个（内测白名单）",
  44: "账号已被封禁（有误请联系管理员）",
  32: "指令过于频繁，本端已断开（疑似脚本/误触连点）；60 秒后可重连",
  33: "客户端版本过旧：数值表或资源对不上，请用最新内测包（详见更新指引弹窗）",
  34: "无法对玩家出手：安全区/该图未开放 PK/等级差过大（详见服务端提示）",
  35: "技能还在冷却（服务端已重推冷却时间，见技能栏遮罩）",
  36: "这件装备没有需要修理的耐久损耗（面板过期或重复点击，刷新后重试）",
  37: "现在用不上：血蓝已满没有可回的量，或这件在此刻不可使用",
  38: "刚喝过，共用冷却还没过（见服务端 [buff].potion_cd_ms）",
  39: "增益位已满：等同一条到期，或先补同一种（不会挤掉你已有的 buff）",
  40: "这一格不是配方要的关键件（空格、职业不符或强化等级不够；见合成师面板的材料行）",
  41: "没有这一代翅膀：客户端数值表与服务端不一致，请换最新内测包",
  42: "注销的确认串和账号名不一致，没有删任何东西（这个按钮是删数据的，请原样打一遍账号名）",
}

# err_text：文案 + 服务端附带的原始 msg（截断防刷屏），用于右下角 toast 与聊天栏
static func err_text(code: int, detail: String = "") -> String:
	var base := String(ERRORS.get(code, "未知错误（码 %d）" % code))
	var d := detail.strip_edges()
	if d == "" or d == base:
		return base
	return "%s｜%s" % [base, d.substr(0, 90)]

# 职业 id -> 技能槽 1..4（mult=伤害倍率，shape point/line/circle/cone/sector8）
const SKILLS := {
  1: [{slot=1, name="裂斩", mult=1.3, hits=1, mp=8, shape="point", tier=1, cd=900, delay=0}, {slot=2, name="旋风扫", mult=0.9, hits=3, mp=18, shape="circle", tier=2, cd=2600, delay=240}, {slot=3, name="跃斩", mult=1.6, hits=1, mp=22, shape="point", tier=3, cd=5000, delay=320}, {slot=4, name="战吼", mult=0, hits=0, mp=30, shape="circle", tier=4, cd=30000, delay=400}, {slot=5, name="裂地斩", mult=2.4, hits=1, mp=45, shape="point", tier=4, cd=10000, delay=360}, {slot=6, name="血怒", mult=0, hits=0, mp=50, shape="circle", tier=4, cd=45000, delay=300}],
  2: [{slot=1, name="火球", mult=1.4, hits=1, mp=12, shape="line", tier=1, cd=1000, delay=0}, {slot=2, name="雷爆", mult=1.2, hits=1, mp=26, shape="circle", tier=2, cd=3500, delay=300}, {slot=3, name="流星", mult=2, hits=1, mp=55, shape="circle", tier=3, cd=9000, delay=520}, {slot=4, name="冰陨", mult=1.8, hits=1, mp=60, shape="point", tier=4, cd=12000, delay=480}, {slot=5, name="烈焰风暴", mult=1.2, hits=2, mp=65, shape="circle", tier=4, cd=14000, delay=500}, {slot=6, name="霜之新星", mult=0.8, hits=1, mp=55, shape="circle", tier=4, cd=16000, delay=420}],
  3: [{slot=1, name="穿云箭", mult=1.5, hits=1, mp=10, shape="line", tier=1, cd=900, delay=0}, {slot=2, name="箭雨", mult=0.8, hits=4, mp=30, shape="sector8", tier=2, cd=3200, delay=260}, {slot=3, name="凝神射击", mult=2.6, hits=1, mp=28, shape="point", tier=3, cd=6000, delay=1200}, {slot=4, name="风之步", mult=0, hits=0, mp=40, shape="point", tier=4, cd=15000, delay=200}, {slot=5, name="贯心箭", mult=3, hits=1, mp=50, shape="point", tier=4, cd=12000, delay=400}, {slot=6, name="疾风连射", mult=0.7, hits=6, mp=60, shape="sector8", tier=4, cd=16000, delay=300}],
}

# 传送口（portals.toml；map=所在图 key，name=目标图名）
const PORTALS := [
  {key="ry_gr", name="翠风草原", map="royalia", to="grassland", level=1},
  {key="gr_ry", name="罗兰斯王都", map="grassland", to="royalia", level=0},
  {key="gr_cv", name="地鸣洞窟", map="grassland", to="cave", level=15},
  {key="cv_gr", name="翠风草原", map="cave", to="grassland", level=0},
  {key="cv_fv", name="霜鸣谷", map="cave", to="frostvalley", level=35},
  {key="fv_cv", name="地鸣洞窟", map="frostvalley", to="cave", level=15},
  {key="fv_ew", name="风语林", map="frostvalley", to="elfwood", level=50},
  {key="ew_fv", name="霜鸣谷", map="elfwood", to="frostvalley", level=35},
  {key="ew_tw", name="登衡塔", map="elfwood", to="tower", level=85},
  {key="tw_ew", name="风语林", map="tower", to="elfwood", level=50},
  {key="tw_sd", name="沉沙海窟", map="tower", to="sands", level=110},
  {key="sd_tw", name="登衡塔", map="sands", to="tower", level=85},
  {key="sd_wl", name="枯焰荒原", map="sands", to="wasteland", level=140},
  {key="wl_sd", name="沉沙海窟", map="wasteland", to="sands", level=110},
]

# 地图 id -> 元信息（maps.toml）
const MAPS := {
  1: {key="royalia", name="罗兰斯王都", biome="town", safe=1, w=256, h=256},
  2: {key="grassland", name="翠风草原", biome="grassland", safe=0, w=256, h=256},
  3: {key="cave", name="地鸣洞窟", biome="cave", safe=0, w=256, h=256},
  4: {key="frostvalley", name="霜鸣谷", biome="snow", safe=0, w=256, h=256},
  5: {key="elfwood", name="风语林", biome="forest", safe=0, w=256, h=256},
  6: {key="tower", name="登衡塔", biome="tower", safe=0, w=128, h=128},
  7: {key="sands", name="沉沙海窟", biome="sunken_ruins", safe=0, w=256, h=256},
  8: {key="wasteland", name="枯焰荒原", biome="desert", safe=0, w=256, h=256},
  9: {key="trial", name="启印试炼场", biome="trial", safe=0, w=128, h=128},
  10: {key="event_ds", name="虚影战场", biome="event", safe=0, w=192, h=192},
  11: {key="event_bc", name="王都戍卫", biome="event", safe=0, w=128, h=128},
  12: {key="secret", name="流沙岛", biome="sand_island", safe=0, w=128, h=128},
}

# 聊天快捷词表（P4 掌机纪律的 PC 版；词条对应 dataspec 词表演示，热更留 M3 PackLoader）
const CHAT_WORDS := [
  "你好", "组队吗", "收货", "出售", "缺奶", "来打手", "稍等", "再见",
  "加我", "谢谢", "小心Boss", "这里怪多",
]
