# main.gd — PC 客户端主控（M1 仙踪林竖切）：会话、8 向移动+预测、智能战斗/技能、
# 目标选择（Tab/点击）、加点、HUD（HP/MP/EXP 条、技能栏、状态）、伤害飘字、死亡/复活。
extends Node2D

const TILE := 32.0
# C9 尺度批（"纸片人和怪物和地图适当放大，参考暗黑比例"）：
# 相机整数倍 zoom + 人/怪/NPC 相对地块 1.5 倍——D2 里角色约 1.5~2 格高、
# 一屏约 13~17 格；960x540 视口在 zoom 2 下可见 15x8.4 格，贴图 nearest 不糊。
const SPR_SCALE := 1.5
const CAM_ZOOM := 2.0
const UIF := preload("res://ui_font.gd")        # P6 C1-5：全局唯一字体入口（draw_string 不查 Theme）
const BI := preload("res://gen/build_info.gd")   # P6 B0：客户端构建号
const MSG := preload("res://gen/messages_gen.gd") # P6 B0：F6 显示 proto 版本
const UPD := preload("res://net/update.gd")       # P6 C0-4：拉 manifest.json 比版本、给下载链接
const NOTICE := preload("res://notice_text.gd")  # P6 C4：玩家须知/协议/隐私声明（烘焙文本，首屏未连服也要能读）
const PLAYER_SPEED := 4.0 # 与服务端 config player_speed 一致
const MAP_SIZE := Vector2(256, 256)
# 与 server dirDX/DY 同表（0=N 顺时针，8=停）
const DIR_DX := [0.0, 0.7071, 1.0, 0.7071, 0.0, -0.7071, -1.0, -0.7071]
const DIR_DY := [1.0, 0.7071, 0.0, -0.7071, -1.0, -0.7071, 0.0, 0.7071]
const SKILL_NAMES := {
	1: ["裂斩", "旋风扫", "跃斩", "战吼", "裂地斩", "血怒"],
	2: ["火球", "雷爆", "流星", "冰陨", "烈焰风暴", "霜之新星"],
	3: ["穿云箭", "箭雨", "凝神射击", "风之步", "贯心箭", "疾风连射"],
}

var session: NetSession
var map_view: MapView
var entities_root: Node2D
var cam: Camera2D
var layer: CanvasLayer
var lbl_status: Label
var lbl_info: Label
var lbl_hint: Label
var lbl_toast: Label   # P6：服务端 error 帧的右下角飘字（4s 自动隐，同屏只留最新一条）
var _toast_until := -1.0
# P6 指针批 D2b：HP/MP 改暗黑式红蓝球（Orb 控件），EXP 仍是一条细 ProgressBar。orb_*_lbl 是球心数字。
var orb_hp: Control
var orb_mp: Control
var orb_hp_lbl: Label
var orb_mp_lbl: Label
var bar_exp: ProgressBar
var lbl_bars: Label
var lbl_stats: Label
var panel_death: Label
var lbl_target: Label # C5 UI：顶部居中目标信息条（无目标隐藏）
var _lbl_lvup: Label  # C5 UI：升级庆祝大字（首用时创建）
var _lvup_tw: Tween
var _tgt_acc := 0.0   # C5：目标条低频刷新计时（秒）
var gm_edit: LineEdit

# P0 背包/装备（I 键面板；bag/equip: 槽号 -> {item_id, plus, qty}）
var inv_open := false
var panel_inv: Control
var lbl_inv_stats: Label
var lbl_inv_tip: Label
var bag_cells := {} # 1..64 -> Label
var eq_cells := {}  # 1..7 -> Label（7=翅膀，P6 B6-5）
var bag := {}
var equip := {}

# P1 NPC 交互面板（E 键；mode 1=商店 2=强化台 3=书商；npc_entries 随 shop_entry 帧填充）
var panel_npc: Control
var npc_open := false
var npc_mode := 0
var npc_eid := 0 # P6 B6-3：修理要指名 NPC（服务端复核职能/距离），菜单帧带来 eid
var npc_entries: Array = []
var npc_expect := 0
var npc_wing_mask := 0 # P6 B6-5 mode=5：bit i = 第 i+1 代翅膀在当前赛季可合（服务端算，客户端只读）
var lbl_npc_title: Label
var lbl_npc_tip: Label
var box_npc_rows: VBoxContainer
var skill_labels: Array = []
# P6 B6-2 逐技能冷却。分工：cd 真值只来自服务端 skill_cd 帧（0x108e），
# 本地表（UiData.SKILLS 的 cd/delay）只用于"提前挡一次键"省往返与画公共硬直，
# 到点前后都以服务端重推为准——客户端永远不是裁决方。
var skill_masks: Array = []          # 每格遮罩 ColorRect（高度∝剩余）
var skill_caps: Array = []           # "[1] 裂斩" 原文，冷却数字消失后回填
var skill_cd_until := [0, 0, 0, 0, 0, 0]   # 槽 1..6 冷却到期时刻（ticks_msec，0=转好；C2-3 六槽）
var skill_cd_len := [0, 0, 0, 0, 0, 0]     # 本次冷却总长 ms（算遮罩比例）
var cast_lock_until := 0             # 公共施法硬直终点（delay_ms 本地复刻）
var skill_mask_h := 24.0             # 遮罩满高（与格高一致，_mk_skill_hud 里对齐）
# P6 B6-4 临时增益。分工与 skill_cd 同构：真值只来自服务端 buff_sync 帧（0x108f），
# 本地倒计时只做视觉。同 src 覆盖（同源刷新不叠层），remain=0 即到期——
# 客户端**不自行判过期**：到期那拍服务端还会重发面板，本地先删会出现"条没了但攻还高着"。
var buff_data := {}                  # src -> {kind, val, until, dur}
var buff_chips: Array = []           # 每格一个 Label（上限 = ItemsData.BUFF.max_slots）
var job_last := {} # P2 转职对话 {stage,state,count,goal,text}
# P6 试玩批 D2 底部动作条（暗黑/MU 式一体栏）。原则：底栏按钮与键盘热键走同一段代码，
# 不另起一套开合——否则点一下和按一下会出现两种状态。数组记录控件 + 该槽绑定的背包格。
var skill_btns: Array = []           # 6 格透明 Button（盖在冷却格上，点击 → _cast(i+1)）
var potion_btns: Array = []          # 快捷消耗品 Button（点击 → send_bag_op(4, slot)）
var potion_lbls: Array = []          # 每槽数量文案
var potion_slots: Array = []         # 每槽绑定的背包格（-1 = 空槽，禁用点击）
var bar_panel_btns: Array = []       # 状态/背包/技能/地图 面板快捷键

# P3 聊天/组队/特效
var fx_root: Node2D          # 弹道、AoE 指示器挂载层
var chat_log: RichTextLabel
var chat_edit: LineEdit
var lbl_party: Label
var party_members := {}      # 显示名 -> {level,hp,maxhp,cls,map_id,self}
var party_size := 0
var party_invite := ""       # 待处理邀请来源（G 接受）

# P4 六屏框架（F1 状态 · I/F2 背包 · F3 技能 · M 地图 · Enter 聊天 · F6 系统 · F7 挂机）
var panel_stack: Array[String] = []
var panel_status: Control
var panel_skill: Control
var panel_map: Control
var panel_sys: Control
var panel_idle: Control
var box_status_rows: VBoxContainer
var box_skill_rows: VBoxContainer
var box_map_rows: VBoxContainer
var box_sys_rows: VBoxContainer
var box_idle_rows: VBoxContainer
var lbl_map_head: Label
# ---------- P6 C0-5 账号自助面（F6 里的改口令/注销 + 进场失败时的登录面板） ----------
# 输入框里的字要在面板重建之间活下来：_rebuild_sys 会清空整个 VBox，
# 只靠 LineEdit 自身保存的话，点一下"改口令"按钮刚填的东西就没了。
var acct_open := false
var set_open := false  # P6 C1-3：F6 的"设置"折叠段（音量/窗口/键位）
var keys_open := false # 键位重绑再套一层：整段展开有 20 行，默认只到"设置"这一层
var acct_old := ""
var acct_new := ""
var acct_note_txt := ""
var acct_pass := "" # 注销用的口令（和改口令分开：一边填一边改会互相覆盖）
var acct_word := ""
var acct_arm := false # 注销两段式确认：第一次点只武装按钮，第二次才真的发帧
var acct_closed := false # 本机已注销：随后那条 err8 不该被读成"认证失败，正在重新登录"
var panel_login: Control
var panel_notice: Control # P6 C4：玩家须知面板（首屏行 + F6 行同入口；文本烘焙在 notice_text.gd）
var _hz_at := -1 # 发起探测的 tick 毫秒（算延迟用）
var srv_status := {} # 行号 → 探活结果人话（首屏状态列；空=还没探）
var _srv_add: Array = [] # --srvadd 暂存：_load_servers 会清空 srv_list，参数行要在加载后补挂
var box_login_rows: VBoxContainer
var login_open := false
var login_name := ""
var login_pass := ""
var login_invite := ""  # P6 C4：内测邀请码（注册用；服务端没开白名单时留空即可）

# ---------- P6 C1-1 登录屏（首屏：选服 + 账号 + 职业，替掉"启动即连默认地址"） ----------
# 判据：双击 exe → 注册 → 创角 → 进游戏，全程不碰命令行。
# 但**老玩家与 CI 不能被这道屏挡住**：命令行给过身份/网络参数、或本机对默认服已存过凭证，
# 一律沿用旧行为直接连（`--quit-after` 体检、net_smoke、robot 取证都走这条）。
var panel_launch: Control
var launch_dim: ColorRect # 首屏的不透明底，与 panel_launch 同开同关
var box_launch_rows: VBoxContainer
var launch_on := false
var srv_list: Array = [] # [{"name","host","port","tls","ca"}]，持久化在 user://servers.json
var srv_pick := 0
var launch_name := ""
var launch_pass := ""
var launch_class := 1
var launch_tls := false
var launch_ca := ""
var launch_note := ""
var _launch_pending := false # 从首屏点出去、还没进过世界：这段时间的失败一律回首屏说人话
var ever_in_world := false # P6 C4：本进程进过世界没有。session.ever_up 在握手就真（太早），
# 存凭证直连被白名单挡下时 _launch_pending 是 false——只有"从没进过世界"才该回首屏补邀请码/口令
var launch_shot_n := -1   # --launchshot=帧数：首屏取证截图后退出（不连服，拍的就是玩家第一眼）
var launch_notice_at := -1 # --launchnotice=帧数：P6 C4 取证，第 N 帧在首屏打开须知面板（配 --launchshot 拍"首屏可看"）
var font_check_n := -1    # --fontcheck=帧数：P6 C1-5 取证，打印"字是包里字体画的"证据后退出
var _fc_cnt := 0
var launch_go_at := 0     # --launchgo=帧数：到点自动点首屏按钮（证明全程不碰命令行）
var launch_go_act := "enter" # --launchgoact=enter|register|quick：点哪一个（quick 才是"陌生人首跑"全链）
var _launch_cnt := 0
var _editing_srv := false # 服务器行的编辑小节是否展开（首屏默认只看到列表，别一上来就一堆输入框）
var _args_gave_net := false # 命令行给过 --host/--port/--name/--tls-*：老行为，不弹屏
var force_screen := false   # --login-screen=1 强制弹（取证用）
var force_connect := false  # --fastconnect=1 强制跳过（老脚本用）
# ---------- P6 C1-2 首局引导（30s 讲清"怎么动 / 怎么打 / 去哪练 / 看什么"） ----------
# 判据是"新号不看文档能走到 10 级"，所以这块**不是**教学关卡：不挡输入、不挡视线、随时可关，
# 30s 后自己缩成一行；做过的四件事就地打勾，让玩家看得到"我已经会了三个"。
var panel_guide: Control
var box_guide_rows: VBoxContainer
var guide_title: Label # 折叠时标题也要跟着换，否则"新手引导 · 30 秒"挂在一行小字上面自相矛盾
var guide_bg: Control # C6：_mk_panel 的头子现在是 Panel（皮肤），不再是 ColorRect
var guide_scroll: ScrollContainer
var guide_on := false
var guide_t0 := 0.0 # 展开起点（ticks_msec）；过 GUIDE_MS 折叠成一行
var guide_collapsed := false
var guide_steps := [false, false, false, false] # 走动 / 出手打怪 / 看一眼面板 / 到 10 级
var guide_spawn := Vector2i(-9999, -9999) # 进场点：判"真的挪过格子"，不是本地预测抖动
var guide_shot_n := -1 # --guideshot=毫秒：取证预算（超时即失败退出）
var _guide_ms0 := -1.0 # 取证起点（首次 _process 记），全程按毫秒推进
var _guide_ph := 0 # 取证阶段：0=等展开 1=已拍展开 2=已拍折叠
var guide_pending := false # 刚进场，等 char_info 落定再决定要不要展开
var _guide_wait := 0.0
# P6 C1-2 断线取证：--netdrop=毫秒 到点掐链路（在游戏里掉线），--deadshot=1 连个不通的口
# （根本没连上），--recon-cap=N 下调退避封顶好让"放弃"那一屏拍得到。
var net_drop_at := 0.0
var dead_shot := false
var recon_cap := 0
var conn_to := 0.0 # --conn-timeout=秒：只在取证里下调，0=用 session 默认 12s
var recon_hold := 1200.0 # --reconhold=毫秒：横幅出现后等多久拍（要留出"已断 Xs"的数字）
var kick_shot := false # --kickshot=1：被踢那一发截横幅（三种横幅里只有它不靠退避时间窗）
var kick_shot_at := 0.0
var upd_shot := false    # --updshot=1：版本不符横幅上屏后截一张（真链路：-strict-digest 的服 + 烘焙了不符 digest 的包）
var upd_shot_at := 0.0
var _net_ph := 0
var _net_t0 := 0.0 # 横幅出现那一刻的 nel，reconhold 从这儿算（不是从掐链路算，见 _process 注释）
var _run_ms0 := -1.0
const GUIDE_SEEN_PATH := "user://guide_seen.json"
const GUIDE_POS := Vector2(700, 175)
const GUIDE_SIZE := Vector2(470, 330)
const GUIDE_SIZE_FOLD := Vector2(300, 116)
const GUIDE_MS := 30000.0
const GUIDE_GOAL_LV := 10
var login_note := ""
var chat_words: HFlowContainer
var chat_channel := 1        # P4 快捷发送/词表通道
var cur_map_id := 0
var minimap: MinimapFX
var quest_lbl: Label # C2-2 任务追踪器（雷达下方常驻一行，done 后收起）
var _quest: Dictionary = {} # 最近一次 quest_sync（id 变化=新任务，toast 一次）
var edge_arrows: EdgeArrows
var banner_net: ColorRect
var banner_net_lbl: Label
var banner_net_act: Button # P6 C1-2 横幅主按钮：断线=立即重试，版本不符=打开下载页
var banner_net_back: Button # P6 C1-2 横幅退路：换服/改地址，别把人钉死在这一屏
var _banner_kind := "" # ""/recon/gaveup/kick/update/tls/closed：决定按钮组合与每秒要不要刷
var _banner_t0 := 0.0 # 断线起点（ticks_msec 减去 session 已计的下线时长），横幅"已断 Xs"由它推
var _banner_try := 0
var _banner_next := 0.0
var _banner_tick := 0.0
# P6 B4 公告（0x8004 notice）：横幅 / 维护倒计时条 / 居中弹窗三件套 + 各自的过期时刻
var banner_notice: ColorRect
var banner_notice_lbl: Label
var maint_bar: ColorRect
var maint_lbl: Label
var notice_dlg: Panel
var notice_dlg_lbl: Label
var notice_dlg_hint: Label
var _banner_until := -1.0
var _dlg_until := -1.0
var _maint_until := -1.0     # 维护到点的毫秒时刻（-1=无倒计时）
var _maint_shown := -1       # 上次刷新的剩余秒（只在整秒变化时改文本，省 label 重排）
var _maint_src := ""         # 服务端原文（本地每秒按它重算，别把改过的串当原文越改越短）
var _maint_final := false    # secs=0：维护已开始，倒计时条改成"维护中"常驻
var idle_skills := [false, false, false, false, false, false]
var idle_revive := false
var _idle_cast_t := 0.0
var _idle_revive_t := 0.0
# P6 C1-3：设置分三类（画面开关 / 音频 / 窗口）+ 键位重绑表。默认值必须等于"什么都没改"：
# win_mode/win_size 用 "default" 表示不去动 DisplayServer，否则老玩家的窗口会被启动流程重置。
var cfg := {
	"floaters": true, "names": true, "minimap": true,
	"vol_master": 100, "vol_music": 80, "vol_sfx": 90,
	"music_on": true, "sfx_on": true,
	"win_mode": "default", "win_size": "default",
	"keys": {}, # 只存"与默认不同"的项：改键表以后加动作时，老存档不会缺键
}

# 可重绑的动作与默认键。F1/F2/F3/F6/F7 与 Esc 故意不在表里——它们是"面板还能关"的逃生口，
# 一旦允许改绑，玩家就能把自己锁在一个开不了也关不掉的界面上。方向键也永久保留为移动备用键。
const KEYMAP_DEFAULT := {
	"move_up": KEY_W, "move_down": KEY_S, "move_left": KEY_A, "move_right": KEY_D,
	"attack": KEY_SPACE, "target": KEY_TAB, "bag": KEY_I, "map": KEY_M,
	"skill1": KEY_1, "skill2": KEY_2, "skill3": KEY_3, "skill4": KEY_4,
	"skill5": KEY_5, "skill6": KEY_6, # C2-3：六技能槽（skill_slot_cap=6 的快捷键侧）
	"revive": KEY_R, "alloc1": KEY_Z, "alloc2": KEY_X, "alloc3": KEY_C, "alloc4": KEY_V,
	"interact": KEY_E, "chat": KEY_ENTER, "invite": KEY_G, "gm": KEY_QUOTELEFT,
}
const KEY_LABEL := {
	"move_up": "向上走", "move_down": "向下走", "move_left": "向左走", "move_right": "向右走",
	"attack": "出手 / 停止", "target": "选最近怪", "bag": "背包", "map": "地图",
	"skill1": "技能 1", "skill2": "技能 2", "skill3": "技能 3", "skill4": "技能 4",
	"skill5": "技能 5", "skill6": "技能 6",
	"revive": "原地复活", "alloc1": "加点·力量", "alloc2": "加点·敏捷", "alloc3": "加点·体力",
	"alloc4": "加点·智", "interact": "交互 / 传送", "chat": "聊天", "invite": "接受组队",
	"gm": "GM 台",
}
# 战斗类动作：任一面板开着时让位（沿用 P4 那条纪律，改键不改变优先级）
const COMBAT_ACTS := ["attack", "target", "skill1", "skill2", "skill3", "skill4",
	"skill5", "skill6", "revive", "alloc1", "alloc2", "alloc3", "alloc4"]
const KEY_NAME := { # 只列"光看图标认不出来"的键，其余走 name_to_ascii
	KEY_SPACE: "空格", KEY_TAB: "Tab", KEY_ENTER: "回车", KEY_QUOTELEFT: "`",
	KEY_ESCAPE: "Esc", KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←", KEY_RIGHT: "→",
	KEY_SHIFT: "Shift", KEY_CTRL: "Ctrl", KEY_ALT: "Alt",
}
var rebind_act := "" # 非空 = 正在等玩家按一个新键
var rebind_note := ""
var set_shot_n := -1   # --setshot=毫秒：设置取证预算（同 --guideshot 的口径）
var set_edit := false  # --setedit=1：这一趟动手改（另一趟不带它只读回）
var _set_ph := 0
var _set_ms0 := -1.0
var audio_shot_ms := 0   # --audioshot=毫秒：P6 C1-4 音频取证预算
var _audio_ph := 0
var _audio_ms0 := -1.0
var _audio_try := 0 # 取证里 spawnmob 只发一次，别每帧拉一队怪
var _bus := {"master": -1, "music": -1, "sfx": -1}
var _bgm_player: AudioStreamPlayer
var _sfx_pool: Array = []
var _bgm_path := ""
var _sfx_at := {} # 同名音效上次播放时刻（ms）——自动战斗一拍多发，不拦会把耳朵打穿
var sfx_played := {} # 取证用：每种音效真被触发过几次（听不见不等于没响）
# P6 C1-4：素材由 tools/godot/mkaudio.mjs 程序化合成（可复现、许可干净、循环点按整拍栅格保证）。
# 表在这里而不在各调用点，是为了让"少一个文件"退化成"那一声不出"，而不是启动报一排 ResourceNotFound。
const BGM_MAIN := "res://audio/bgm/reliquia_theme.wav"
const SFX := {
	"swing": "res://audio/sfx/swing.wav",   # 出手/施法（按下那一刻）
	"hit": "res://audio/sfx/hit.wav",       # 命中（服务端权威伤害帧到达）
	"crit": "res://audio/sfx/crit.wav",     # 暴击（flags bit1）
	"hurt": "res://audio/sfx/hurt.wav",     # 自己挨一下
	"loot": "res://audio/sfx/loot.wav",     # 东西真进包
	"levelup": "res://audio/sfx/levelup.wav", # 升级
	"ui": "res://audio/sfx/ui.wav",         # 面板开合
	"error": "res://audio/sfx/error.wav",   # 被服务端拒绝
}
var shot_n := -1             # --shot=帧数：窗口版自截图（P4 目验证据链）
var worldshot_n := -1        # --worldshot=帧数：P5 世界层目验截图（不喂 P4 造号数据）
var update_shot_n := -1      # --updateshot=帧数：P6 B5 旧包闸门取证（没进世界，走不了 worldshot）
var _update_shot_cnt := 0
var shot_name := ""          # --shotname=文件名（p5_town / p5_forest…）
var walk_dir := -1           # --walk=方向 0..7：世界层到齐后第 60 帧起持续走（撞墙证据图）
var fight_shot := false      # --fight=1：截图前召怪 + 锁最近怪 + 开自动平A（P5 D8 前摇演出证据）
var burst_n := 1             # --burst=张数：连拍（默认 1 张，与旧 --worldshot 行为一致）
var burst_gap := 5           # --burstgap=帧：连拍间隔（5 帧 ≈0.083s，6 张正好铺满一次 500ms 挥击）
var _worldshot_cnt := 0
var _pdforce := "" # --pdforce=<set>：C1-4d 取证钩子，强制自身纸娃娃套件目录
var _ws_panels_open := false  # --worldshot + --open：只在第一次存图前开一次面板
var _walk_sent := false
var _fight_stage := 0
var _shot_i := 0             # 已存连拍张数
var self_beats := 0          # P5 取证：自己平A 命中帧计数（= D8 前摇演出锚点数）
var fight_mobs := 6          # --mobs=N：D8 取证召怪数（1 便于看清挥击位移）
var fight_fast := false      # --fast=1：D8 攻速 A/B 取证（穿 T1 快剑，面板 515→301ms）
var goto_map := ""           # --goto=图名：截图管线阶段1附带 GM goto（怪物形象目验）
var _goto_done := false
# P6 B6 取证钩子：--pk=对手名（每 0.7s 模拟一次"点人出手"）、--gm=a;b（进场后按序发 GM）。
# 为什么要钩子而不是手点：红名阈值 60 要砍 30 刀（≈14s），截图窗口会变成运气活；
# GM 直设 pk 后"红名描红 + 状态面板 PK 行"才是可复现的一张图。缺省不发，正常客户端零影响。
var pk_target := ""
var pk_sends := 0    # P6 B6 取证：--pk 实际发出的出手次数（视野里没这个人时为 0，别把"没打"读成"打不动"）
var pvp_deny_n := 0  # P6 B6 取证：收到 err34 的次数
var gm_cmd := ""
var _revive_done := false # 取证夹具：--gm 串里的 revive 只发一次（与 goto 前置发法互斥）
var repair_at := 0           # --repair=N：worldshot 取证在第 N 帧发一键修理（-open=npc 必须先给出菜单帧）
var acct_shot := ""          # --acctshot=旧;新;注销口令：P6 C0-5 账号自助取证（任一段留空=跳过该段）
var _as_stage := 0           # 取证机：0 未起跑 →1 等改密回执 →2 拍改密图 →3 等注销回执 →4 拍注销图
var _as_t0 := 0              # 起跑时刻（ms），用于 8s 超时判红
var _as_shot_at := 0         # 到点拍照（面板重绘要跨一帧，同帧拍是空图）
var _as_receipt := 0         # _on_account_state 收到就写 kind，取证机只认真回执
var buff_at := 0             # --buff=N：第 N 帧起走消耗品取证链（造缺口→发药→喝→上增益）
var _buff_stage := 0         # 0=发 GM 1=等落包 2=等公共冷却 3=完事 -1=链已停（只跑一次）
var _buff_ms := 0            # 链起点（Time.get_ticks_msec）：冷却节奏按毫秒，不按帧号
# C7/C8 操作批取证钩子：--c7=1 在 worldshot 窗口内合成鼠标动作（双击锁目标→右键技能→左键按住持续走），
# 走的就是 _unhandled_input/_pick_* 同一套代码，不开旁路；缺省不发，正常客户端零影响。
var c7_sim := 0 # 1=全链（双击锁定+右键技能+左键按住走）；2=只演锁定（把"锁定·"目标条留在存图帧上）
var _c7_stage := 0           # 0 待召怪 →1 首击 →2 双击锁定 →3 右键技能/左键按住走 →4 交卷打印
var _c7_pos0 := Vector2.INF  # 左键按住走起点（末帧打印位移量作证据）
var _c7_drop := 0            # 模式3：掉落实体 eid
var _c7_scr := Vector2.INF   # 模式3：warp 反馈校正的上一拍落点（warp 有 DPI/延迟系统偏差 ~6%，同帧重算修不掉，跨帧反馈收敛）
var _c7_mob := 0             # C8：模式1/2 收敛点选的怪（eid）
var _c7_fr2 := 0             # C8：首击帧号（0=未出手；>0=下一拍补双击）
var _c7_try := 0             # C8：点选收敛已用拍数（上限 8 拍，防怪乱跑死循环）
var _sim_no_release := false # 合成按住没有物理释放：跳过 is_mouse_button_pressed 兜底（仅 --c7 置位）
var _buff_hp_slot := 0
var _buff_el_slot := 0
var _pk_last_ms := -100000
var _gm_sent := false
var _shot_cnt := 0
var _open_list: Array[String] = []
var _shot_stage := 0
var _shot_t2_slot := 0 # C11 取证：强化延后到 npc_eid 落到锻造师那一帧再发（见 stage2/3）

var host := "127.0.0.1"
var port := 7777
# P6 C0-1：PC 端连 TLS 口。--tls 开加密；--tls-ca= 钉自己的 CA（加密且校验）；
# --tls-insecure 只加密不校验（自签开发链，F6 会明说"未校验"）；--tls-port= 换口；
# --tls-host= 按证书里的名字校验（用 IP 连或走反代时给）。
var use_tls := false
var tls_ca := ""
var tls_insecure := false
var tls_sni := ""
var tls_port := 0
# P6 C0-4 更新闭环：--update-url= 覆盖服务端公告的地址（离线自测/换 CDN 时用）。
# _upd 是 UpdateCheck.decide 的结论；_upd_fetch 每帧 poll，跑完就置 null（不常驻，免得断线后还在打）。
var update_url_cmd := ""
var _upd := {}
var _upd_fetch = null
var _upd_from := ""
var _upd_started := false
var _upd_reason := 0  # P6 B5：0x8005.reason（1=proto 2=digest 3=asset 4=强制维护），弹窗文案用
var _upd_detail := ""
var _upd_url := ""
var char_name := "Player"
var class_id := 1
var auth_pass_cmd := ""      # P6 B1：--pass=（缺省则本机随机生成并持久化）
var auth_mode := -1          # P6 B1：welcome.auth_mode（-1=还没 welcome）
var auth_state_txt := "未登录"
var map_label := "elfwood"

var self_eid := 0
var self_pos := Vector2(128, 128) # tile，y 北正
var move_target := Vector2.INF # P6 试玩批 D1：点击移动的目标格（tile 空间），INF = 无。键盘一按即让位
var _last_move_sent_ms := -100000 # C5：换向合并窗（80ms），防贴墙方向抖动把 move 小门刷爆触发 RATE 断连
# ---- C7 操作逻辑批（暗黑2/MU 手感对齐）----
var _rb_held := false      # C8：右键按住＝对当前目标连放绑定技能（450ms 节拍）；弹层开/失焦自动落
var _lb_held := false      # 左键按住怪＝目标跟随光标下那只怪（MU 按住连砍的换目标部分）
var _lw_held := false      # C8：左键按空地按住＝朝光标持续走（D2 左键通道，原右键按住走的迁移）
var _rmb_skill := 1        # C8：右键绑定技能槽＝最后一次出手的槽（底栏右键点格可直接改绑）
var _rmb_acc := 0.0        # C8：右键连拍累加器（100ms tick 累计，450ms 一发）
var _lb_acc := 0.0
var _goto_pickup := 0      # 点了够不着的掉落：走过去自动捡（服务端 2.5 格，留 0.3 余量）
var _goto_npc := 0         # 点了 NPC：走过去自动对话（服务端 3.5 格）
var _goto_portal := 0      # 点了传送口：走过去自动跳图
var _goto_acc := 0.0       # 走位交互重发节拍：本地预测比服务端权威快约 1 格（80ms 合并窗+转向延迟），
var _goto_age := 0.0       # 到阈值只发一次会被判"距离过远"。持续走+每 0.35s 重发，4s 作废。
var _err_last_code := 0    # 错误 toast 去重：同 code+msg 1.2s 内只上屏一次（重发节拍会连发距离过远）
var _err_last_msg := ""
var _err_last_ms := -100000
var target_lock := 0       # 双击锁定的目标（MU）：0=未锁；按住跟随/击杀换目标都让位
var _last_click_eid := 0
var _last_click_ms := -100000
var self_dir := 8
var views := {} # eid -> EntityView
var rtt := -1
var last_tick := 0
var _ping_acc := 0.0
var spec_digest := ""
var srv_build_lbl := "?" # P6 B0：welcome.build_ver（F6 系统屏"服/客/digest"三件套）
var _ui_acc := 0.0
var _death_at := -1.0
var _entered_at := -100000 # P6 C1-4：进场那一下服务端会把整包背包按格子刷过来，
# 全走 bag_delta。不给个"落稳"窗口的话，每次登录都会听见一声莫名其妙的拾取。

# 游戏状态（char_info 全量 + self_update 增量合并；0=未变化）
var st := {
	"level": 1, "exp": 0, "next_exp": 100, "hp": 0, "hp_max": 1,
	"mp": 0, "mp_max": 1, "str": 0, "agi": 0, "vit": 0, "spi": 0,
	"free": 0, "gold": 0, "skills": 1, "stage": 1,
}
var alive := true
var auto_fight := false
var target_eid := 0


func _ready() -> void:
	_parse_args()
	RenderingServer.set_default_clear_color(Color8(20, 28, 20))
	map_view = MapView.new()
	map_view.map_size = MAP_SIZE
	add_child(map_view)
	entities_root = Node2D.new()
	entities_root.y_sort_enabled = true # P5：实体与建筑同父按 y 排序 → 走到建筑北侧被遮挡
	add_child(entities_root)
	map_view.host_root = entities_root # P5：建筑节点挂这里（与 EntityView 同父才能互相遮挡）
	fx_root = Node2D.new() # 世界层，随相机移动；实体死亡/跳图时清空
	add_child(fx_root)
	cam = Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 8.0
	add_child(cam)
	cam.zoom = Vector2(CAM_ZOOM, CAM_ZOOM) # C9：地图/实体整体放大（HUD 在 CanvasLayer，不受影响）
	cam.make_current()
	_build_hud()
	_build_inventory()
	_build_npc_panel()
	_build_chat()
	_load_cfg()
	_apply_settings() # P6 C1-3：音量总线 / 窗口 / 键位在建树之前就生效，面板只是它的第二个入口
	lbl_hint.text = _hint_txt()
	_build_panels()
	_build_overlays()
	_build_launch() # P6 C1-1：首屏（默认隐藏，_launch_should_show 决定弹不弹）
	_build_guide() # P6 C1-2：首局引导（进图后按"本机没看过 + 等级低"才展开，非阻塞）

	session = NetSession.new()
	add_child(session)
	session.status.connect(_on_status)
	session.welcomed.connect(_on_welcomed)
	session.entered.connect(_on_entered)
	session.map_info.connect(_on_map_info)
	session.char_info.connect(_on_char_info)
	session.self_update.connect(_on_self_update)
	session.entity_self.connect(_on_entity_self)
	session.entity_added.connect(_on_entity_add)
	session.entity_synced.connect(_on_entity_sync)
	session.entity_deleted.connect(_on_entity_del)
	session.damage_event.connect(_on_damage_event)
	session.death_notice.connect(_on_death_notice)
	session.mob_hp.connect(_on_mob_hp)
	session.bag_delta.connect(_on_bag_delta)
	session.npc_menu.connect(_on_npc_menu)
	session.shop_entry.connect(_on_shop_entry)
	session.enhance_result.connect(_on_enhance_result)
	session.repair_result.connect(_on_repair_result)
	session.mix_result.connect(_on_mix_result)   # P6 B6-5 翅膀合成回执
	session.job_dialog.connect(_on_job_dialog)
	session.chat_pack.connect(_on_chat_pack)
	session.party_state.connect(_on_party_state)
	session.party_member.connect(_on_party_member)
	session.projectile.connect(_on_projectile)
	session.skill_area.connect(_on_skill_area)
	session.equip_sync.connect(_on_equip_sync)
	session.map_struct.connect(_on_map_struct)
	session.map_cells.connect(_on_map_cells)
	session.ponged.connect(_on_pong)
	session.server_error.connect(_on_server_error) # P6：过去有发无接，err21~26 全静默
	session.auth_ready.connect(_on_auth_ready)     # P6 B1
	session.auth_note.connect(_on_auth_note)       # P6 B1
	session.auth_ok.connect(_on_auth_ok)           # P6 B1
	session.kicked.connect(_on_kicked)             # P6 B1
	session.notice.connect(_on_notice)             # P6 B4
	session.quest_synced.connect(_on_quest_sync)   # C2-2 任务追踪器
	session.update_needed.connect(_on_update_needed) # P6 B5
	session.pk_state.connect(_on_pk_state) # P6 B6
	session.skill_cd.connect(_on_skill_cd) # P6 B6-2 逐技能冷却（HUD 遮罩）
	session.buff_sync.connect(_on_buff_sync) # P6 B6-4 临时增益（HUD 增益条 + F1 明细）
	session.account_state.connect(_on_account_state) # P6 C0-5 改密/注销回执
	session.auth_failed.connect(_on_auth_failed) # P6 C0-5 进场前口令错 → 手输登录面板
	session.reconnect_state.connect(_on_reconnect_state) # P6 C1-2 断线横幅：第几次 / 已断多久
	session.reconnect_gave_up.connect(_on_reconnect_gave_up) # P6 C1-2 退避封顶：停手要说话并给出口
	session.disconnected.connect(func():
		# P6 C1-1：首屏点"进入"之后连不上（地址错/端口不通/服没起）→ 回首屏说人话，别在背后退避重连
		if _launch_pending and self_eid == 0:
			_launch_back("连不上 %s:%d（地址写错、端口不通或服务没起）。换一台或改一下地址再试。" % [host, port])
		# P6 B5：版本闸门断的线不能再喊"自动重连中"——它不会重连，喊了只会让人以为网络坏了
		if session.update_block != "":
			_on_status("版本不符，已停止重连：请更新客户端")
			_set_banner("update", "客户端版本不符，进不去世界——更新后重开（F6 有下载页按钮）", true, true)
		elif session.tls_state.begins_with("error:") or session.tls_state == "mismatch":
			# P6 C0-1：TLS 连不上（证书不对/主机名不符/连错口）时别喊"自动重连中"。
			# P6 C1-2：这两种都是"配置错"，重试治不好，所以只给退路不给重试。
			_on_status("TLS 连接失败，已停止重连：F6 查看传输状态"
				if session.tls_state != "mismatch" else "证书校验不通过，已停止重连：F6 查看传输状态")
			_set_banner("tls", "加密连接没建立（证书或地址不对）——重试没用，改配置或换服", false, true)
		elif acct_closed:
			# P6 C0-5：注销后的断线是**我们自己要的**。喊"自动重连中（SUSPENDED 60s 内可接管）"
			# 会让刚销号的人以为还能救回来，而服务端那边账号已经没了——取证图里这两句原本同时出现。
			_on_status("账号已注销，已断开（本机凭证已清除）")
			_set_banner("closed", "账号已注销，本机凭证已清除（换号请重开客户端）", false, false)
		else:
			# 从没上过线就别喊"连接断开/可接管"——那一刻没有任何会话可接管，玩家看到的是两句假话。
			if session.ever_up:
				_on_status("连接断开——自动重连中（SUSPENDED 60s 内可接管）")
			else:
				_on_status("正在尝试连接 %s:%d…" % [host, port]))
	session.cred = char_name
	session.auth_pass = auth_pass_cmd
	session.auth_invite = login_invite # P6 C4：args/首屏预填的邀请码，启动直连那次注册也要带上
	# P6 C0-1：传输层配置要在 connect_server 之前给（session 在握手时才读这几个值）
	session.use_tls = use_tls
	session.tls_ca_path = tls_ca
	session.tls_insecure = tls_insecure
	session.tls_sni = tls_sni
	# 进场统一由 session 在 welcome 后自动发 char_enter（首进与重连同一路径，避免双发触发 E2 状态错）
	session.char_name = char_name
	session.char_class = class_id
	# P6 C1-1：首跑（本机没存过任何凭证、命令行也没指路）必须先看见登录屏，不能"启动即连 127.0.0.1"
	# 然后弹一句玩家看不懂的 E27。老玩家/脚本仍走直连。
	if _launch_should_show():
		_open_launch()
	else:
		session.connect_server(host, tls_port if use_tls and tls_port > 0 else port)


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", false, 1)
		if kv.size() != 2:
			# 纯开关（没有 =）：C0-1 的 --tls / --tls-insecure。其余老参数照旧忽略。
			match kv[0]:
				"tls": use_tls = true
				"tls-insecure":
					use_tls = true
					tls_insecure = true
			continue
		match kv[0]:
			"name":
				char_name = kv[1]
				_args_gave_net = true # P6 C1-1：命令行指定过身份/网络 = 老行为，不弹登录屏
			"pass": auth_pass_cmd = kv[1] # P6 B1：账号口令（缺省=本机随机生成并持久化）
			"invite": login_invite = kv[1] # P6 C4：预填首屏邀请码（白名单服注册用；取证/脚本免手输）
			"class": class_id = kv[1].to_int()
			"pdforce":
				# C1-4d 取证钩子：把自身外观强制成指定纸娃娃套件（纯客户端、不动协议、
				# 不改装备数据）。跨职业截图不需要"先练个法师"，五套母版一次拍齐。
				_pdforce = kv[1]
			"host":
				host = kv[1]
				_args_gave_net = true
			"port":
				port = kv[1].to_int()
				_args_gave_net = true
			"login-screen": force_screen = kv[1].to_int() != 0 # P6 C1-1 取证：强制弹首屏
			"fastconnect": force_connect = kv[1].to_int() != 0 # P6 C1-1：强制跳过首屏（老脚本口径）
			"fontcheck": font_check_n = kv[1].to_int() # P6 C1-5 取证：第 N 帧打印字库证据并退出
			"launchshot": launch_shot_n = kv[1].to_int() # P6 C1-1 取证：第 N 帧拍首屏并退出
			"launchgo": launch_go_at = kv[1].to_int() # P6 C1-1 取证：第 N 帧自动点「进入世界」
			"launchgoact": # P6 C1-1 取证：点哪个按钮。enter=进入世界（默认）/ register=只注册 / quick=快速开始（零输入）
				launch_go_act = kv[1]
			"launchnotice": launch_notice_at = kv[1].to_int() # P6 C4 取证：首屏第 N 帧打开须知面板
			"srvadd": # P6 C4 取证：首屏服务器列表临时加一行（name|host|port[|http]），只活在这次进程里
				var f := kv[1].split("|")
				if f.size() >= 3:
					_srv_add.append({"name": f[0], "host": f[1], "port": f[2].to_int(), "tls": false, "ca": "",
						"http": f[3] if f.size() >= 4 else ""})
			"srvpick": # P6 C4 取证：首屏默认选中第 N 行（配 srvadd 拍"够不着"那一支）
				srv_pick = clampi(kv[1].to_int(), 0, 8)
			"guideshot": guide_shot_n = kv[1].to_int() # P6 C1-2 取证：毫秒预算，拍展开态 + 折叠态
			"netdrop": net_drop_at = kv[1].to_float() # P6 C1-2 取证：第 N 毫秒主动掐一次链路
			"deadshot": dead_shot = kv[1].to_int() != 0 # P6 C1-2 取证：连不通的口，一路拍到"放弃"
			"recon-cap": recon_cap = kv[1].to_int() # P6 C1-2 取证：退避封顶下调（生产不传，用默认 8）
			"conn-timeout": conn_to = kv[1].to_float() # P6 C1-2 取证：单次 connect 等待上限（生产 12s）
			"kickshot": kick_shot = kv[1].to_int() != 0 # P6 C1-2 取证：被踢时截一张横幅
			"updshot": upd_shot = kv[1].to_int() != 0 # P6 C1-2 取证：版本不符横幅上屏后截一张
			"setshot": set_shot_n = kv[1].to_int() # P6 C1-3 取证：设置面板毫秒预算
			"setedit": set_edit = kv[1].to_int() != 0 # P6 C1-3 取证：这一趟真的改三项
			"audioshot": audio_shot_ms = kv[1].to_int() # P6 C1-4 取证：打起来之后音频到底响没响
			"reconhold": recon_hold = kv[1].to_float() # P6 C1-2 取证：横幅出现后隔多久拍（留出"已断 Xs"的读数）
			"tls-ca":
				use_tls = true
				tls_ca = kv[1]
				_args_gave_net = true
			"tls-port":
				use_tls = true
				tls_port = kv[1].to_int()
				_args_gave_net = true
			"tls-host": tls_sni = kv[1]
			"update-url": update_url_cmd = kv[1] # P6 C0-4：指定更新清单地址（覆盖服务端公告）
			"shot": shot_n = kv[1].to_int()
			"worldshot": worldshot_n = kv[1].to_int()
			"updateshot": update_shot_n = kv[1].to_int()
			"shotname": shot_name = kv[1]
			"walk": walk_dir = kv[1].to_int()
			"fight": fight_shot = kv[1].to_int() != 0
			"burst": burst_n = maxi(1, kv[1].to_int())
			"burstgap": burst_gap = maxi(1, kv[1].to_int())
			"mobs": fight_mobs = kv[1].to_int() # P5 D8 取证：召怪数（1=画面干净，挥击位移看得清）
			"fast": fight_fast = kv[1].to_int() != 0 # P5 D8 取证：穿快剑做攻速 A/B
			"goto": goto_map = kv[1]
			"open":
				for nm in kv[1].split(","):
					_open_list.append(nm)
			"pk": pk_target = kv[1] # P6 B6 取证：按名锁定对手出手
			"idle": # P6 B6-2 取证：窗口版按键受前台锁（见验收清单），挂机技能槽用命令行开，
					# 冷却遮罩才有"连续循环"的证据图；面板里点 x 是同一份 idle_skills，不改语义。
				for s in kv[1].split(","):
					var si := s.to_int()
					if si >= 1 and si <= 6:
						idle_skills[si - 1] = true
			"gm": gm_cmd = kv[1] # P6 B6 取证：进场后按序发的 GM 串（分号分隔）
			"repair": repair_at = kv[1].to_int() # P6 B6-3 取证：第 N 帧发一键修理（配合 --open=npc）
			"buff": buff_at = kv[1].to_int() # P6 B6-4 取证：第 N 帧起走喝药/上增益链（配合 --open=status）
			"acctshot": acct_shot = kv[1] # P6 C0-5 取证：改口令/注销走面板同一份出口，截图只认服务端回执
			"c7": c7_sim = kv[1].to_int() # C7/C8 操作批取证：1=双击锁定+右键技能+左键按住走全链；2=只演锁定


# ---------- C6 UI 皮肤（9-slice，日式动漫风贴图） ----------
# 素材在 godot/assets/ui/（已替换为日式动漫风；mkskin.py 是旧程序化皮肤源，勿重跑覆盖）→--import→重启即生效。
const SKIN_DIR := "res://assets/ui/"
var _skin_tex: Dictionary = {}


func _tex(n: String) -> Texture2D:
	if not _skin_tex.has(n):
		_skin_tex[n] = load(SKIN_DIR + n + ".png")
	return _skin_tex[n]


# C11：物品 key → 装备图标（res://assets/gear/gi_<key>.png，mkgear.py 切片；
# book_*_5/6 高档书借 _4 图标——母版只出了 2/3/4 三档色系）
var _gear_tex: Dictionary = {}


func _gear_icon(key: String) -> Texture2D:
	if key == "":
		return null
	var k := key
	if k.begins_with("book_") and (k.ends_with("_5") or k.ends_with("_6")):
		k = k.substr(0, k.length() - 1) + "4"
	if not _gear_tex.has(k):
		var p := "res://assets/gear/gi_" + k + ".png"
		_gear_tex[k] = load(p) if ResourceLoader.exists(p) else null
	return _gear_tex[k]


func _gear_icon_of(iid: int) -> Texture2D:
	return _gear_icon(String(ItemsData.ITEMS.get(iid, {}).get("key", "")))


func _sb9(n: String, m: float) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = _tex(n)
	sb.texture_margin_left = m
	sb.texture_margin_top = m
	sb.texture_margin_right = m
	sb.texture_margin_bottom = m
	return sb


# 整层主题：按钮/输入框/滚动条/滑条/tooltip 一次换装。底栏透明热区（_mk_bar_btn）
# 自己覆写了四态 stylebox，不会被这层主题糊上。
func _build_ui_theme() -> Theme:
	var th := Theme.new()
	for pair in [["normal", "btn9"], ["hover", "btn9_h"], ["pressed", "btn9_p"], ["disabled", "btn9_d"]]:
		th.set_stylebox(pair[0], "Button", _sb9(pair[1], 8))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font", "Button", Color(0.93, 0.88, 0.76))
	th.set_color("font_hover", "Button", Color(1, 0.96, 0.82))
	th.set_color("font_pressed", "Button", Color(0.85, 0.78, 0.6))
	th.set_color("font_disabled", "Button", Color(0.52, 0.5, 0.46))
	th.set_font_size("font", "Button", 11)
	th.set_stylebox("normal", "LineEdit", _sb9("edit9", 6))
	th.set_stylebox("read_only", "LineEdit", _sb9("edit9", 6))
	th.set_color("font", "LineEdit", Color(0.95, 0.93, 0.85))
	th.set_color("font_placeholder", "LineEdit", Color(0.6, 0.58, 0.5))
	th.set_font_size("font", "LineEdit", 11)
	th.set_stylebox("scroll", "VScrollBar", _sb9("scroll_track", 5))
	th.set_stylebox("grabber", "VScrollBar", _sb9("scroll_grab", 5))
	th.set_stylebox("grabber_highlight", "VScrollBar", _sb9("scroll_grab", 5))
	th.set_stylebox("panel", "Tooltip", _sb9("tip9", 6))
	th.set_font_size("font", "TooltipLabel", 10)
	th.set_color("font_color", "TooltipLabel", Color(0.95, 0.9, 0.75))
	th.set_stylebox("slider", "HSlider", _sb9("edit9", 6))
	var ga := StyleBoxFlat.new()
	ga.bg_color = Color(0.48, 0.38, 0.2)
	ga.set_corner_radius_all(2)
	ga.set_content_margin_all(2)
	th.set_stylebox("grabber_area", "HSlider", ga)
	var gah := StyleBoxFlat.new()
	gah.bg_color = Color(0.69, 0.55, 0.31)
	gah.set_corner_radius_all(2)
	gah.set_content_margin_all(2)
	th.set_stylebox("grabber_area_highlight", "HSlider", gah)
	return th


func _build_hud() -> void:
	layer = CanvasLayer.new()
	add_child(layer)
	# C6：CanvasLayer 没有 theme 属性，挂到窗口根——Control 主题沿祖先链回溯到 Window，
	# 面板/按钮/输入框全都吃到同一份皮肤（_ready 时已在树内）。
	get_tree().root.theme = _build_ui_theme()
	lbl_status = Label.new()
	lbl_status.position = Vector2(12, 8)
	lbl_status.add_theme_font_size_override("font_size", 12)
	layer.add_child(lbl_status)
	lbl_info = Label.new()
	lbl_info.position = Vector2(12, 26)
	lbl_info.add_theme_font_size_override("font_size", 12)
	layer.add_child(lbl_info)

	# P6 指针批 D2b：HP/MP 从顶部条改成暗黑式"底角红蓝球"，EXP 收成一条贴底细线（MU 习惯）。
	# 数值仍走服务端（self_update/char_info），球只是另一种读法；点左球开状态面板、点右球开技能面板。
	orb_hp = _mk_orb(Vector2(6, 452), 72.0, Color8(212, 62, 54))
	orb_mp = _mk_orb(Vector2(882, 452), 72.0, Color8(74, 128, 226))
	orb_hp_lbl = _orb_label(Vector2(6, 480), 72.0)
	orb_mp_lbl = _orb_label(Vector2(882, 480), 72.0)
	_mk_bar_btn(Vector2(6, 452), Vector2(72, 72), "", _toggle_status).tooltip_text = "状态面板（F1）"
	_mk_bar_btn(Vector2(882, 452), Vector2(72, 72), "", _toggle_skill).tooltip_text = "技能面板（F3）"
	bar_exp = _mk_bar(Vector2(82, 480), Color8(220, 190, 60))
	bar_exp.size = Vector2(796, 8)
	bar_exp.show_percentage = false
	lbl_bars = Label.new()
	lbl_bars.position = Vector2(12, 46)
	lbl_bars.add_theme_font_size_override("font_size", 11)
	layer.add_child(lbl_bars)
	lbl_stats = Label.new()
	lbl_stats.position = Vector2(12, 108)
	lbl_stats.add_theme_font_size_override("font_size", 11)
	lbl_stats.modulate = Color(1, 1, 1, 0.85)
	layer.add_child(lbl_stats)
	# C5 收尾：左上 HUD 四行加黑描边。传送口名牌等世界层文字会从字缝里透出来
	# （c5_lvup2_01 实测「翠风草原」压进 lbl_stats 的"智5"上），描边后前景字可读、层次也分得开。
	for _hl in [lbl_status, lbl_info, lbl_bars, lbl_stats]:
		_hl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		_hl.add_theme_constant_override("outline_size", 3)

	# P6 指针批 D2b 底栏背板：夹在两球之间（x=82..878），承载"技能×6 + 快捷药水×3 + 面板×4"。
	# 半透明深色，下层冷却格与文字照样透出；左右各留 6px 到球的间距，互不吃点击。
	var bar_bg := Panel.new() # C6：横带皮肤（bar9：薄石底+单金线）
	bar_bg.add_theme_stylebox_override("panel", _sb9("bar9", 6))
	bar_bg.self_modulate = Color(1, 1, 1, 0.92)
	bar_bg.position = Vector2(82, 494)
	bar_bg.size = Vector2(796, 28)
	layer.add_child(bar_bg)

	var names: Array = SKILL_NAMES.get(class_id, ["?", "?", "?", "?", "?", "?"])
	skill_labels.clear()
	skill_masks.clear()
	skill_caps.clear()
	for i in 6:
		# P6 B6-2 冷却格：底板 + 遮罩（自上而下随剩余收缩）+ 文案。
		# 遮罩盖在文字下面（先加子节点），文字始终可读——只黑掉一格比糊掉一行字好认。
		var box := Panel.new() # C6：槽位皮肤（slot9：铜圈内凹，和背包格同族）
		box.add_theme_stylebox_override("panel", _sb9("slot9", 6))
		box.position = Vector2(80 + i * 78, 494)
		box.size = Vector2(74, skill_mask_h)
		layer.add_child(box)
		var mk := ColorRect.new()
		mk.color = Color(0.0, 0.0, 0.0, 0.6)
		mk.position = box.position
		mk.size = Vector2(box.size.x, 0)
		layer.add_child(mk)
		skill_masks.append(mk)
		var sl := Label.new()
		sl.position = Vector2(84 + i * 78, 500)
		sl.add_theme_font_size_override("font_size", 12)
		sl.add_theme_color_override("font_outline_color", Color.BLACK)
		sl.add_theme_constant_override("outline_size", 4)
		sl.text = "[%d] %s" % [i + 1, names[i]]
		layer.add_child(sl)
		skill_labels.append(sl)
		skill_caps.append(sl.text)

	# ---- P6 试玩批 D2：底栏交互层（叠在背板/冷却格之上，指针优先，键盘仍可用）----
	# 技能位：透明 Button 盖住整格，左键点 = _cast(i+1)；C8：右键点格＝直接绑定右键技能槽
	# （不必先出手一次）。文字/冷却遮罩在下层，点得到也看得见。
	skill_btns.clear()
	for i in 6:
		var si := i
		var sb := _mk_bar_btn(Vector2(80 + si * 78, 494), Vector2(74, skill_mask_h), "",
			func(): _cast(si + 1))
		sb.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
				_rmb_skill = si + 1
				_refresh_skill_masks()
				_toast("右键技能已绑定：%s" % String(skill_caps[si])))
		sb.tooltip_text = "左键施放 / 右键绑为右键技能（键盘 %d）" % (si + 1)
		skill_btns.append(sb)
	# 快捷药水位：绑定由 _refresh_potions 从背包挑（血/蓝/增益各一），点击 = send_bag_op(4, slot)，
	# 数量、公共冷却、"是否真为可用消耗品"一律交服务端裁决，客户端只是快捷入口。
	potion_btns.clear()
	potion_lbls.clear()
	potion_slots.clear()
	for j in 3: # C6：药水位垫底（与技能格同款槽皮；点击仍在透明按钮上）
		var pp := Panel.new()
		pp.add_theme_stylebox_override("panel", _sb9("slot9", 6))
		pp.position = Vector2(556 + j * 46, 494)
		pp.size = Vector2(42, skill_mask_h)
		pp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(pp)
	for j in 3:
		var pj := j
		var pb := _mk_bar_btn(Vector2(556 + pj * 46, 494), Vector2(42, skill_mask_h), "",
			func(): _use_potion(pj))
		var pl := Label.new()
		pl.position = Vector2(559 + pj * 46, 501)
		pl.add_theme_font_size_override("font_size", 11)
		pl.add_theme_color_override("font_outline_color", Color.BLACK)
		pl.add_theme_constant_override("outline_size", 3)
		layer.add_child(pl)
		potion_btns.append(pb)
		potion_lbls.append(pl)
		potion_slots.append(-1)
	# 面板快捷键：调 _toggle_* ——与 F1/I/F3/M 完全同一段代码，键鼠不会分叉。
	bar_panel_btns.clear()
	var plabels := ["状态", "背包", "技能", "地图"]
	var pcalls := [_toggle_status, _toggle_inv, _toggle_skill, _toggle_map]
	for k in 4:
		bar_panel_btns.append(
			_mk_bar_btn(Vector2(700 + k * 44, 494), Vector2(42, skill_mask_h), plabels[k], pcalls[k]))
	_refresh_potions()

	# P6 B6-4 增益条：竖排在状态行下方（x=12，y=130 起每行 16px）。
	# 不放技能格旁边：那一带 y=472 是快捷词行、y=494 是冷却格，挤进去必然叠字。
	# 用 Label 而不是图标：这一批还没有 buff 图标素材，而"还剩几秒"本身就是最需要读的信息。
	var nslots: int = int(ItemsData.BUFF.get("max_slots", 4))
	buff_chips.clear()
	for i in nslots:
		var bl := Label.new()
		bl.position = Vector2(12, 130 + i * 16)
		bl.add_theme_font_size_override("font_size", 11)
		bl.add_theme_color_override("font_outline_color", Color.BLACK)
		bl.add_theme_constant_override("outline_size", 4)
		bl.visible = false
		layer.add_child(bl)
		buff_chips.append(bl)

	# C5 UI：目标信息条（顶部居中，无目标隐藏）。血量以权威 mob_hp 帧为准、
	# damage_event 本地扣减兜底；它只是"知道在打谁还剩多少"，不是第二份战斗真值。
	lbl_target = Label.new()
	lbl_target.position = Vector2(0, 50)
	lbl_target.size = Vector2(960, 18)
	lbl_target.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_target.add_theme_font_size_override("font_size", 12)
	lbl_target.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl_target.add_theme_constant_override("outline_size", 4)
	lbl_target.visible = false
	layer.add_child(lbl_target)

	panel_death = Label.new()
	panel_death.text = "你死了\n按 R 复活"
	panel_death.position = Vector2(0, 200)
	panel_death.size = Vector2(768, 90)
	panel_death.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel_death.add_theme_font_size_override("font_size", 30)
	panel_death.add_theme_color_override("font_color", Color8(230, 80, 70))
	panel_death.visible = false
	layer.add_child(panel_death)

	gm_edit = LineEdit.new()
	gm_edit.position = Vector2(450, 506)
	gm_edit.size = Vector2(500, 26)
	gm_edit.placeholder_text = "GM（服务器需 -allow-gm）: level 60 / gold 1000 / heal / spawnmob / killnearest / boss / killme"
	gm_edit.visible = false
	gm_edit.text_submitted.connect(_on_gm_submit)
	layer.add_child(gm_edit)

	lbl_hint = Label.new()
	lbl_hint.text = _hint_txt()
	lbl_hint.position = Vector2(12, 518)
	lbl_hint.add_theme_font_size_override("font_size", 11)
	lbl_hint.modulate = Color(1, 1, 1, 0.7)
	layer.add_child(lbl_hint)


func _mk_bar(pos: Vector2, col: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.position = pos
	b.size = Vector2(200, 14)
	b.show_percentage = false
	b.min_value = 0
	b.max_value = 1
	b.value = 1
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	b.add_theme_stylebox_override("background", bg)
	var fg := StyleBoxFlat.new()
	fg.bg_color = col
	b.add_theme_stylebox_override("fill", fg)
	layer.add_child(b)
	return b


# 暗黑式"球"：一个自定义绘制的 Control，水面自底向上按 HP/MP 比例填充。只在数值变化时
# queue_redraw，平时零开销。放 layer（CanvasLayer）里，压在地图下缘两角。
func _mk_orb(pos: Vector2, diam: float, col: Color) -> Control:
	var o := Orb.new()
	o.col = col
	o.position = pos
	o.size = Vector2(diam, diam)
	layer.add_child(o)
	return o


func _orb_label(pos: Vector2, w: float) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = Vector2(w, 18)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE # 数字不挡球上的点击（点球＝开面板）
	layer.add_child(l)
	return l


# 可点击的扁按钮（底栏统一）：透明背景让下层格子/文字透出，hover/按下才亮。
func _mk_bar_btn(pos: Vector2, sz: Vector2, txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = sz
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.flat = true
	b.add_theme_font_size_override("font_size", 11)
	var cols := {"normal": Color(0, 0, 0, 0), "hover": Color(1, 1, 1, 0.15),
		"pressed": Color(0.4, 0.7, 1.0, 0.34), "focus": Color(0, 0, 0, 0),
		"disabled": Color(0, 0, 0, 0)}
	for s in cols:
		var sb := StyleBoxFlat.new()
		sb.bg_color = cols[s]
		b.add_theme_stylebox_override(s, sb)
	if cb.is_valid():
		b.pressed.connect(cb)
	layer.add_child(b)
	return b


# 底栏药水位点击：把绑定的背包格交给服务端走 bag_op(4)。空槽/越界直接吞掉（按钮此时已 disabled）。
func _use_potion(j: int) -> void:
	if j < 0 or j >= potion_slots.size():
		return
	var slot := int(potion_slots[j])
	if slot < 0 or not bag.has(slot):
		return
	session.send_bag_op(4, slot)


# 从背包挑三个快捷消耗品位：回血最高的占 0、回蓝最高的占 1、其余增益占 2。
# 只在 _build_hud 初建与 bag_delta（zone=0）后刷新；数量随背包实时更新，真值仍由服务端裁决。
func _refresh_potions() -> void:
	var hp_slot := -1
	var hp_val := 0
	var mp_slot := -1
	var mp_val := 0
	var other_slot := -1
	for slot in bag:
		var it: Dictionary = bag[slot]
		var iid := int(it.get("item_id", 0))
		if iid == 0 or int(it.get("qty", 0)) <= 0:
			continue
		if not ItemsData.is_heal(iid):
			continue
		var def: Dictionary = ItemsData.ITEMS.get(iid, {})
		var hh := int(def.get("heal_hp", 0))
		var hm := int(def.get("heal_mp", 0))
		if hh > hp_val:
			hp_val = hh
			hp_slot = int(slot)
		elif hm > mp_val:
			mp_val = hm
			mp_slot = int(slot)
		elif other_slot < 0:
			other_slot = int(slot)
	var chosen := [hp_slot, mp_slot, other_slot]
	for j in potion_btns.size():
		var s := int(chosen[j]) if j < chosen.size() else -1
		potion_slots[j] = s
		var b: Button = potion_btns[j]
		var l: Label = potion_lbls[j]
		if s >= 0 and bag.has(s):
			var def2: Dictionary = ItemsData.ITEMS.get(int(bag[s].get("item_id", 0)), {})
			var tag := "HP" if int(def2.get("heal_hp", 0)) > 0 else ("MP" if int(def2.get("heal_mp", 0)) > 0 else "BU")
			b.disabled = false
			b.tooltip_text = "%s ×%d" % [String(def2.get("name", "消耗品")), int(bag[s].get("qty", 0))]
			l.text = "%s×%d" % [tag, int(bag[s].get("qty", 0))]
		else:
			b.disabled = true
			b.tooltip_text = "（背包里暂无该类消耗品）"
			l.text = ""


func _on_gm_submit(text: String) -> void:
	session.send_gm(text)
	gm_edit.text = ""
	gm_edit.visible = false


# ---------- 会话回调 ----------

func _on_status(text: String) -> void:
	lbl_status.text = text
	# P6 C0-1：状态行同时进 stdout——headless 取证没有 F6 可看，传输口径（加密/校验/明文）
	# 必须能在日志里留下证据，否则"TLS 通了"只是我说的。
	print("[status] %s" % text)
	# P6 C1-2：断线横幅改由 reconnect_state / reconnect_gave_up 驱动（有第几次、有已断多久、有按钮）。
	# 这里只兜底那些没有结构化信号、但字面确实说了"重连"的状态句，避免老文案变哑。
	if text.contains("重连") and _banner_kind == "":
		_set_banner("misc", text, false, false)


# 横幅统一入口：一句人话 + 最多两颗钮。kind 决定"每秒要不要自己刷时长"和退出时清不清状态。
func _set_banner(kind: String, text: String, act: bool, back: bool) -> void:
	_banner_kind = kind
	_stop_bgm() # P6 C1-4：横幅＝链路出事，音乐继续放会让玩家以为程序卡死而非断线
	banner_net_lbl.text = text
	banner_net_act.visible = act
	if act: # 主按钮的语义随 kind 变，留空就成了一个按下去不知道干什么的光板
		banner_net_act.text = "打开下载页" if kind == "update" else "立即重试"
	banner_net_back.visible = back
	banner_net.visible = true
	# 横幅就压在状态行上面（同一行只有 640 的净空），两句都留着就是状态行被拦腰截字。
	# 横幅本来就是"状态行里最该被看见的那一句"的放大版，收掉状态行不丢信息（F6 还有全量）。
	if lbl_status != null:
		lbl_status.visible = false


# 收横幅：状态行必须跟着回来，否则链路正常时左上角只剩一条角色信息。
func _banner_hide() -> void:
	_banner_kind = ""
	if banner_net != null:
		banner_net.visible = false
	if lbl_status != null:
		lbl_status.visible = true


# P6 C1-2：断线中的横幅。玩家真正要知道的是"还在不在试、试了几次、还要多久"，
# 而不是同一句"自动重连中"每 RTT 刷一遍——那既看不出进展，也看不出该不该放弃。
func _on_reconnect_state(try_n: int, next_in: float, down_s: float) -> void:
	_banner_try = try_n
	_banner_next = next_in
	_banner_t0 = float(Time.get_ticks_msec()) - down_s * 1000.0
	_banner_tick = 0.0
	_set_banner("recon", "", true, true)
	_refresh_banner_recon()


func _refresh_banner_recon() -> void:
	var down := (float(Time.get_ticks_msec()) - _banner_t0) / 1000.0
	banner_net_act.text = "立即重试"
	# 掉线和"根本没连上"是两件事，别共用一句"与服务器断开"：后者玩家会去查自己家路由器。
	if session.ever_up:
		banner_net_lbl.text = "与服务器断开 · 第 %d/%d 次 · 已断 %.0fs · %.0fs 后再试" % [
			_banner_try, session.recon_max_try, down, _banner_next]
	else:
		banner_net_lbl.text = "连不上 %s:%d · 第 %d/%d 次 · 已试 %.0fs · %.0fs 后再试" % [
			host, port, _banner_try, session.recon_max_try, down, _banner_next]


# 退避封顶：停手这件事必须说出来并给出口，否则"横幅停在第 8 次然后什么都不发生"会被读成程序死了。
func _on_reconnect_gave_up(try_n: int, down_s: float) -> void:
	# 和横幅同一套措辞分叉：掉过线的才说"断"，从头没连上的说"试"，否则玩家会去找自家路由器。
	var txt := "重连 %d 次都没成（已断 %.0fs）——多半是服务器在重启" % [
		try_n, down_s] if session.ever_up else "试了 %d 次都没连上（%.0fs）——地址、端口或服务有问题" % [
		try_n, down_s]
	_set_banner("gaveup", txt, true, true)
	_toast("自动重连已停止：可立即重试，或回登录屏换一台服")
	_chat_line("red", "[系统] 自动重连已停止（第 %d 次后放弃，已断 %.0fs）" % [try_n, down_s])


# P6 切口 1：error 帧不再静默。右下角 toast + 聊天栏红字（历史可回看）。
# code 8 = 服务端严格认证拒绝：本机凭证作废，清掉后重连即走首连（免死循环）。
func _on_server_error(code: int, msg: String) -> void:
	var text := UiData.err_text(code, msg)
	var now_ms := Time.get_ticks_msec()
	if code == _err_last_code and text == _err_last_msg and now_ms - _err_last_ms < 1200:
		return # 重发节拍/连点造成的同款错误连发：首条已上屏，后续静默（行为照常）
	_err_last_code = code
	_err_last_msg = text
	_err_last_ms = now_ms
	_toast(text)
	_chat_line("red", "[系统] %s" % text)
	# P6 C1-4：被拒要有声音。玩家盯着角色不会每次都扫右下角，而"我按了却没反应"
	# 是最容易被误判成卡死的一种手感故障。
	_sfx("error", -8.0, 220)
	if code == 34:
		pvp_deny_n += 1 # P6 B6 取证：截图行里要能数出"被打回了几次"，否则图只有画面没有判据
	if acct_open and (code == 28 or code == 42 or code == 9 or code == 27):
		# 自助口子的失败原因就地显示在面板里：光有 toast 三秒就没了，而这几条恰恰是
		# "为什么我的密码没改掉/号没注销掉"的答复，玩家要能回看。
		acct_note_txt = "E%d %s" % [code, msg]
		_rebuild_sys()
	if code == 8:
		session.clear_token()
		if login_open:
			login_note = "E%d %s" % [code, msg]
			_rebuild_login()
		elif acct_closed:
			pass # P6 C0-5 注销后服务端补的那条 err8：session 已停自动重连，别再喊"正在重新登录"
		else:
			_on_status("认证被拒，正在重新登录…")


# ---------- P6 B1 账号模式 ----------

func _on_auth_ready(mode: int) -> void:
	auth_mode = mode
	auth_state_txt = "账号模式" if mode == 1 else "开发模式（无账号表）"


# 口令只存本机 json，弹一次让玩家抄走：toast 会截断长文案，完整内容留在聊天栏。
func _on_auth_note(text: String) -> void:
	_toast("本机生成了登录口令（完整见聊天栏）")
	_chat_line("yellow", "[账号] %s" % text)


func _on_auth_ok(info: Dictionary) -> void:
	var nm := String(info.get("name", ""))
	auth_state_txt = "%s · token_ver %d" % [nm, int(info.get("token_ver", 0))]
	_toast("登录成功：%s" % nm)
	if int(info.get("is_new", 0)) == 1:
		_chat_line("yellow", "[账号] 已为你注册新账号 %s" % nm)
	if login_open:
		_close_login() # 手输口令换回来的这一次，面板就该收了


# P6 C0-5 自助回执：kind=1 改密成功（token 已在 session 里跟着换），kind=2 已注销（随后断连）。
# 文案由服务端给（它才知道 token_ver 和第几步），客户端只负责留在面板里可回看。
func _on_account_state(kind: int, _token: String, ver: int, text: String) -> void:
	_as_receipt = kind # P6 C0-5 取证机只认真回执（本地伪造的文案截出来是假图）
	acct_note_txt = text
	_chat_line("yellow", "[账号] %s" % text)
	_toast("太长看 F6" if text.length() > 26 else text)
	if kind == 1:
		acct_old = ""
		acct_new = ""
		auth_state_txt = "%s · token_ver %d" % [char_name, ver]
	elif kind == 2:
		acct_closed = true
		acct_arm = false
		acct_pass = ""
		acct_word = ""
		auth_state_txt = "已注销（本机凭证已清除）"
		login_note = ""
		_close_login()
		_set_banner("closed", "账号已注销——本端不再自动重连（换号请重开客户端或用 --name=）", false, false)
	_rebuild_sys_if_open()


# P6 C0-5 判据入口：本机自动凭证在服务端不认（换设备/重装/token 与口令双双失效）。
# B2 之后这里只有退避重连，等于告诉玩家"你的号没了"；现在把口令交回给人手输。
func _on_auth_failed(code: int, text: String) -> void:
	# P6 C4：首屏是"人"唯一能补邀请码/口令的地方。进场前的认证失败不止"从首屏点出去"这一种——
	# 老玩家存凭证直连（--name=/token 自动登录）被白名单挡下时 _launch_pending 是 false，
	# 旧判据会把人留在黑屏+退避重连的死循环里。所以判据改成"从没进过世界"；
	# 游玩中重连认证失败（进过世界）才走下面的登录面板。
	if _launch_pending or (self_eid == 0 and not ever_in_world):
		if code == 43:
			# 白名单拒绝的补救动作是"填邀请码"，而邀请码行就在首屏——把人送回首屏并指到那一格
			_launch_back("注册被服务端白名单拒绝：%s 在首屏「邀请码」一格填上邀请你的人给的码，再点进入世界。" % text)
		elif code == 44:
			# 封禁不是"凭证不对"：快速开始/重试都没用，补救只能走人工申诉——文案指路，别无暗示
			_launch_back("账号已被封禁：%s 若认为有误，请用 /report 或社群渠道联系管理员申诉。" % text)
		else:
			_launch_back("服务端不认这个账号：%s。名字没注册过就点「快速开始」，或勾「注册新账号」。" % text)
		return
	if auth_mode == 0:
		return # 开发模式没有账号表，弹登录面板只会误导
	login_note = "E%d %s" % [code, text]
	if login_name == "":
		login_name = char_name
	login_open = true
	panel_login.visible = true
	_rebuild_login()


# 焦点要还给输入框，不然 Esc 之后键全落回热键层（打字打到一半角色开始走位）。
func _close_login() -> void:
	login_open = false
	if panel_login != null:
		panel_login.visible = false
	var fo := get_viewport().gui_get_focus_owner()
	if fo != null and panel_login != null and panel_login.is_ancestor_of(fo):
		fo.release_focus()


# 顶号（reason=1）时 session 已关掉自动重连，避免和新端互相踢；手动重连走 F6 系统屏。
func _on_kicked(reason: int, text: String) -> void:
	var why: String = ["未知", "顶号", "维护", "封禁"][clampi(reason, 0, 3)]
	_toast("你已下线（%s）" % why)
	_chat_line("red", "[系统] 你已下线（%s）：%s" % [why, text])
	auth_state_txt = "已下线（%s）" % why
	# P6 C1-2：被踢的横幅要说清"是谁的原因、还能不能自己救"。顶号是另一台设备在登（重试会被反踢，
	# 所以只给退路）；维护是服务端的事（可以给重试）；封禁两者都不该给。
	if reason == 2:
		_set_banner("kick", "服务器维护中：%s" % text, true, true)
	elif reason == 3:
		_set_banner("kick", "账号被封禁：%s" % text, false, false)
	else:
		_set_banner("kick", "本端下线（%s）：%s" % [why, text], false, true)
	if kick_shot_at == 0.0 and kick_shot:
		# 留 400ms 让这一帧真的把横幅画出来再截：在信号栈里截到的是"上一条画面"。
		kick_shot_at = float(Time.get_ticks_msec()) + 400.0


# P6 B4 公告：一条 notice 帧三种停留方式（style 决定表现，服务端不关心客户端怎么画）。
# 聊天栏一定留档：toast/横幅会自己消失，玩家想回看"刚才说什么"时得有地方翻。
# C2-2 任务追踪器：雷达下方常驻一行；id 变化=接了新任务（toast 一次），done=整链毕收起。
# 进度拼显示在服务端给的原文后面（kill 型服务端已推 prog/need 原值，客户端不持有任务逻辑）。
func _on_quest_sync(q: Dictionary) -> void:
	var prev_id := int(_quest.get("id", -1))
	var prev_done := int(_quest.get("done", 0))
	_quest = q
	if int(q["done"]) == 1:
		quest_lbl.text = ""
		if prev_done != 1:
			_toast("任务链完成：你已是老练猎人")
		return
	var line := "【%s】%s" % [q["title"], q["text"]]
	if int(q["type"]) == 2:
		line += "（%d/%d）" % [int(q["prog"]), int(q["need"])]
	elif int(q["type"]) == 3:
		line += "（需 %d 枚）" % int(q["need"])
	quest_lbl.text = line
	if int(q["id"]) != prev_id:
		_toast("新任务·%s：%s" % [q["title"], q["text"]])

func _on_notice(style: int, secs: int, text: String) -> void:
	if text == "":
		return
	_chat_line("yellow", "[公告] %s" % text)
	var now := float(Time.get_ticks_msec())
	match style:
		2:
			banner_notice_lbl.text = text
			banner_notice.visible = true
			_banner_until = now + float(maxi(secs, 8)) * 1000.0
		3:
			notice_dlg_lbl.text = text
			notice_dlg.visible = true
			_fit_notice_dlg()
			_dlg_until = now + float(maxi(secs, 12)) * 1000.0
		4:
			maint_bar.visible = true
			if secs <= 0:
				_maint_final = true
				_maint_until = -1.0
				_maint_src = ""
				maint_lbl.text = text
			else:
				_maint_final = false
				_maint_until = now + float(secs) * 1000.0
				_maint_shown = -1
				_maint_src = text
				_refresh_maint_text(text, secs)
		_:
			_toast(text)


# 服务端每条公告都带完整文案；本地把秒数换成实时值，否则停在上一条的秒数上更误导。
# 两种句式都要能改：开场"服务器将于 240 秒后维护停机：X"、里程碑"维护倒计时 剩余 120 秒"。
func _refresh_maint_text(text: String, left: int) -> void:
	var src := _maint_src if _maint_src != "" else text
	var cut := src.find("剩余 ")
	if cut >= 0:
		maint_lbl.text = src.substr(0, cut) + "剩余 %d 秒" % left
		return
	var tail := src.find(" 秒后")
	if tail > 0:
		var head := tail - 1
		while head >= 0 and src[head] >= "0" and src[head] <= "9":
			head -= 1
		if head < tail - 1: # 确实有数字段可换（没有就照抄，别把句子改坏）
			maint_lbl.text = src.substr(0, head + 1) + str(left) + src.substr(tail)
			return
	maint_lbl.text = src


func _on_notice_dlg_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		notice_dlg.visible = false


# 弹窗按内容长高：14 号字 + 412 宽下，一条 240 字的公告能折到 6 行，
# 固定 110 高会把最后一行和"点击关闭"糊在一起（B4 首版截图就撞了）。
func _fit_notice_dlg() -> void:
	var h := clampf(notice_dlg_lbl.get_combined_minimum_size().y, 40.0, 260.0)
	notice_dlg_lbl.size = Vector2(412, h)
	notice_dlg_hint.position = Vector2(14, h + 22)
	notice_dlg.size = Vector2(440, h + 44)


# P6 B5 版本闸门：旧包连新服要看见"哪儿不对 + 去哪儿更新"，而不是卡在建立角色或无限重连。
# 复用公告弹窗（同层级、同点击关闭），但 _dlg_until 给到永不过期——这条不更新就一直挡着。
# 关掉弹窗只是不想看，进不了世界由 session.update_block 保证（send_char_enter 出口拦住）。
func _on_update_needed(reason: int, url: String, detail: String) -> void:
	_upd_reason = reason
	_upd_detail = detail
	_upd_url = url
	_render_update_dlg()
	_chat_line("red", "[需更新] " + (_upd_detail if _upd_detail != "" else "客户端版本过旧"))
	if _upd_url != "":
		_chat_line("red", "[需更新] 更新地址：%s" % _upd_url)
	notice_dlg_hint.text = "点击可关闭（仍无法进入世界，需更新）"
	notice_dlg.visible = true
	_fit_notice_dlg()
	_dlg_until = 1e15
	_toast("客户端需更新：见屏幕中央提示")
	_check_update(true) # P6 C0-4：既然已经确定"旧了"，就把新包链接抓来放进弹窗，别只给一个地址


# 弹窗文案单独成函数：清单是异步拿到的，拿到后要能把"新版号 + 直链"补回这张已经挡着的弹窗，
# 而不是让玩家关掉再打开。
func _render_update_dlg() -> void:
	var txt := _upd_detail if _upd_detail != "" else "客户端版本过旧（原因码 %d），请更新后重试" % _upd_reason
	var lines := ["[需更新] " + txt,
		"本机包：%s · 资源 %s · proto %d" % [BI.CLIENT_VER,
			BI.ASSET_VER if BI.ASSET_VER != "" else "未烘焙", MSG.PROTO_VER]]
	if _upd_url != "":
		lines.append("更新地址：" + _upd_url)
	var latest := String(_upd.get("latest", ""))
	if latest != "":
		lines.append("最新包：%s（%s）" % [latest, String(_upd.get("note", ""))])
	if String(_upd.get("dl", "")) != "":
		lines.append("下载：" + String(_upd.get("dl", "")))
		lines.append("（F6 系统屏有「打开下载页」按钮；下完可用 sha256 核对）")
	lines.append("已停止自动重连；更新客户端后重开游戏即可。")
	notice_dlg_lbl.text = "\n".join(lines)
	_fit_notice_dlg()


# ---------- P6 C0-4 更新闭环：拉 manifest → 比版本 → 给可点的下载链接 ----------

# 地址优先级：命令行 --update-url= > 服务端公告（welcome.update_url / 0x8005.manifest_url）。
# 前者是给"服务端还没配 -update-url 但我知道去哪下"的人留的口子（本机自测、换 CDN、内网镜像）。
func _update_base() -> String:
	if update_url_cmd != "":
		return update_url_cmd
	return session.update_url


func _check_update(manual := false) -> void:
	var url := UPD.manifest_url(_update_base())
	if url == "":
		_upd = {"state": "empty", "note": "没配更新地址（服务端 -update-url 空，本机也没 --update-url=）",
			"latest": "", "url": "", "files": [], "dl": "", "blocked": false}
		if manual:
			_toast("没配更新地址：F6 系统屏有说明")
			_rebuild_sys_if_open()
		return
	if _upd_fetch != null and _upd_from == url:
		if manual:
			_toast("正在检查更新…")
		return
	_upd_from = url
	_upd_fetch = UPD.Fetch.new()
	_upd_fetch.start(url)
	_upd = {"state": "checking", "note": "检查中：%s" % url, "latest": "", "url": "", "files": [],
		"dl": "", "blocked": false}
	if manual:
		_rebuild_sys_if_open()


# 每帧推进一步（Fetch 是非阻塞的：断网时这里不会卡住主循环，最多 8s 后自己判失败）。
func _tick_update() -> void:
	if _upd_fetch == null or not _upd_fetch.poll():
		return
	var f = _upd_fetch
	_upd_fetch = null
	if f.state == f.FAILED:
		_upd = {"state": "failed", "note": "检查失败：" + f.err, "latest": "", "url": "",
			"files": [], "dl": "", "blocked": false}
	else:
		_upd = UPD.decide(BI.CLIENT_VER, f.result())
		# 清单没配 --base-url 时 url 是相对的（"/xxx.zip"），这里统一补成能点开的绝对链接
		_upd["dl"] = UPD.resolve(String(UPD.pick_file(_upd.get("files", []), OS.get_name())), _update_base())
		if _upd.get("state", "") == "update" or _upd.get("state", "") == "behind":
			# 只在"确实有新版"时出声：已最新不该每次进图都弹一条
			_chat_line("yellow", "[更新] %s　下载：%s" % [_upd.note, _upd.get("dl", "见下载页")])
			_toast("有新版 %s（F6 系统屏可打开下载页）" % _upd.get("latest", ""))
	_rebuild_sys_if_open()
	if session.update_block != "" and notice_dlg.visible:
		_render_update_dlg() # 被闸门挡住时：清单到手就把"新版号 + 直链"补进已经挡着的弹窗


func _rebuild_sys_if_open() -> void:
	if panel_sys != null and panel_sys.visible:
		_rebuild_sys()


func _open_download_page() -> void:
	# 有本平台包就直链 zip（玩家多半就要那个文件），否则开更新说明页/根地址。
	var target := String(_upd.get("dl", ""))
	if target == "":
		target = UPD.resolve(String(_upd.get("url", "")), _update_base()) # 清单里的 notes_url 也可能是相对的
	if target == "":
		target = _update_base()
	if target == "":
		_toast("没有可打开的地址（服务端没配 -update-url）")
		return
	var e := OS.shell_open(target)
	if e == OK:
		_toast("已在系统浏览器打开：%s" % target)
	else:
		_toast("打不开浏览器（错误码 %d），请手动访问 %s" % [e, target])
	_chat_line("green", "[更新] 打开：%s" % target)


func _tick_notice() -> void:
	var now := float(Time.get_ticks_msec())
	if banner_notice.visible and now > _banner_until:
		banner_notice.visible = false
	if notice_dlg.visible and now > _dlg_until:
		notice_dlg.visible = false
	if maint_bar.visible and not _maint_final and _maint_until > 0:
		var left := int(ceil((_maint_until - now) / 1000.0))
		if left <= 0:
			_maint_final = true
			maint_lbl.text = "服务器维护中，请稍后再试"
		elif left != _maint_shown:
			_maint_shown = left
			_refresh_maint_text(maint_lbl.text, left)


# 自截图落盘目录：仓库内跑（编辑器/冒烟）写 test/img；导出的 exe 里 res:// 在 pck 内，
# globalize_path 会退回相对路径 → 改写 user://shots（%APPDATA%/Godot/app_userdata/…/shots）。
func _shot_dir() -> String:
	var d := ProjectSettings.globalize_path("res://../test/img")
	if d.contains(":") and DirAccess.dir_exists_absolute(d):
		return d
	var alt := OS.get_user_data_dir() + "/shots"
	DirAccess.make_dir_recursive_absolute(alt)
	return alt


func _toast(text: String) -> void:
	if lbl_toast == null:
		return
	# 右下角单行飘字，超过 40 字截断（完整文案在聊天栏留档），否则右对齐也会溢出屏幕
	var t := text
	if t.length() > 40:
		t = t.substr(0, 39) + "…"
	lbl_toast.text = t
	lbl_toast.visible = true
	_toast_until = Time.get_ticks_msec() + 4000.0


func _on_welcomed(_sess_id: int, digest: String, srv_build: String) -> void:
	spec_digest = digest
	srv_build_lbl = srv_build if srv_build != "" else "?"
	_banner_hide() # 链路回来了就先收横幅：kind 不清的话"每秒刷时长"会拿旧断线起点算出 900s
	# P6 C0-4：连上就把版本清单拉一次（判据：旧包启动 10s 内拿到新包链接）。
	# 只自动跑一次：重连不该反复打分发站，玩家想再查按 F6 的"检查更新"。
	if not _upd_started:
		_upd_started = true
		_check_update(false)


func _on_entered(map_id: int, tick: int) -> void:
	_launch_pending = false # P6 C1-1：进过世界之后，掉线就是普通的断线重连，不再往首屏回退
	cur_map_id = map_id
	last_tick = tick
	_banner_hide()
	# P2 统一进场序列（enter_scene 恒为起点）：清场重建，跳图/接管同一处理
	for v in views.values():
		v.queue_free()
	views.clear()
	bag.clear()
	equip.clear()
	self_eid = 0
	_set_target(0)
	auto_fight = false
	for c in fx_root.get_children():
		c.queue_free()
	if npc_open:
		npc_open = false
		panel_npc.visible = false
	# P6 B6-2：进场先把本地冷却显示清空，紧跟其后的 skill_cd 帧会按服务端真剩余重推
	# （跳图保留 CD，靠的就是这一发补发；不清空会残留上一图的假遮罩）。
	for i in 6:
		skill_cd_until[i] = 0
		skill_cd_len[i] = 0
	cast_lock_until = 0
	_refresh_skill_masks()
	# P6 B6-4：增益同理——先清本地显示，紧跟的 buff_sync 补发帧会按服务端真剩余重建。
	# 跳图/接管时 buff 不丢（挂在 CharData 上），丢的只是这里的画面。
	buff_data.clear()
	_refresh_buff_chips()
	# P6 C1-2：引导**不在这一刻**判等级——char_info 在 enter_scene 之后才到，此刻 st["level"]
	# 还是上一号或默认 1，直接判会把一个 Lv50 的老号当成新人糊一脸。等 1.5s 再决定。
	guide_pending = true
	_guide_wait = 1.5
	# P6 C1-4：进场才起音乐（登录/首屏不放——放了一段又断，比不放更像坏了）
	_play_bgm(BGM_MAIN)
	_entered_at = int(Time.get_ticks_msec())


func _on_map_info(info: Dictionary) -> void:
	map_view.biome = info["biome"]
	map_view.map_size = Vector2(info["w"], info["h"])
	# P6 C1-6：HUD/雷达显示**图名**（霜鸣谷），不再是 biome 键+尺寸（snow 256x256 玩家读不懂）。
	# 表里没有的 map_id 才回落 biome 键——那种情况本身就是转表漏了，留个能认的字。
	var _m: Dictionary = UiData.MAPS.get(int(info.get("map_id", 0)), {})
	map_label = String(_m.get("name", "")) if _m.get("name", "") != "" else String(info["biome"])
	# P5：随后 n_struct 条 map_struct + n_cell 条 map_cells（先清世界层再收）
	map_view.begin_struct_layer(int(info.get("n_struct", 0)), int(info.get("n_cell", 0)))


func _on_map_struct(info: Dictionary) -> void:
	map_view.add_struct(info)


func _on_map_cells(info: Dictionary) -> void:
	map_view.add_cell(info)


func _on_char_info(info: Dictionary) -> void:
	var lv0 := int(st.get("level", 0))
	for k in info:
		st[k] = int(info[k])
	# C5：GM level 会同拍推 char_info + self_update，char_info 先到就把基线改了，
	# 只挂 self_update 的话"升级"被它咽掉。这里同判（首包 lv0=0 不算，登录不放庆祝）。
	# 正常打怪升级只走 self_update，两处判据互斥，不会双响。
	if lv0 > 0 and int(st["level"]) > lv0:
		_sfx("levelup", -4.0, 900)
		_levelup_fx(int(st["level"]))
	alive = int(st["hp"]) > 0
	if views.has(self_eid):
		views[self_eid].set_hp(int(st["hp"]), int(st["hp_max"]))
	_refresh_hud()
	if inv_open:
		_refresh_inv()


func _on_self_update(info: Dictionary) -> void:
	var lv0 := int(st.get("level", 0))
	for k in info:
		if int(info[k]) != 0:
			st[k] = int(info[k])
	# P6 C1-4：升级音挂"服务端把新等级推下来"这一刻，不挂本地经验条跨过阈值——
	# 前者是权威，后者会在跳图/接管时凭空响一声。lv0=0 是首包（还没值），不算升级。
	if lv0 > 0 and int(st["level"]) > lv0:
		_sfx("levelup", -4.0, 900)
		_levelup_fx(int(st["level"]))
	# pk 是唯一"0 有语义"的字段（洗白回 0），不能跟着"0=无变化"的规矩走。
	# 自己的名字颜色不在这儿算：阈值在服务端表里，客户端不复制一份判据（两处阈值迟早不一致），
	# 由 pk_state 帧统一着色（sendPkState 的可见集含自己）。
	if info.has("pk"):
		st["pk"] = int(info["pk"])
	alive = int(st["hp"]) > 0
	if views.has(self_eid):
		views[self_eid].set_hp(int(st["hp"]), int(st["hp_max"]))
	_refresh_hud()


func _on_entity_self(eid: int, x: int, y: int) -> void:
	self_eid = eid
	ever_in_world = true
	self_pos = Vector2(x / 4.0, y / 4.0)
	if not views.has(eid):
		_spawn_view(eid, 1, class_id, char_name + "（你）", x, y)
	else:
		views[eid].sync(x, y, 8)
	views[eid].is_self = true
	views[eid].set_hp(int(st["hp"]), int(st["hp_max"]))
	if int(st["hp"]) > 0:
		alive = true
	_refresh_self_look() # 进场序列中 bag 全量可能早于本帧，落位后补刷纸娃娃
	panel_death.visible = not alive
	if party_size > 0: # 跳图重进场：拉回队伍花名册（服务端注册表跨图存活）
		session.send_party_op(6)


func _on_entity_add(info: Dictionary) -> void:
	if c7_sim == 3 and int(info["kind"]) == 4:
		print("C7ev add4 eid=", info["eid"], " pos=(", info["x"], ",", info["y"], ") cnt=", _worldshot_cnt)
	var v := _spawn_view(info["eid"], info["kind"], info["model"], info["name"], info["x"], info["y"])
	if info["kind"] == 2:
		v.dir = info["dir"]
	elif info["kind"] == 1: # P4 他端纸娃娃快照
		v.set_equip(String(info.get("equip", "")))
		v.set_red(int(info.get("pk", 0)) != 0) # P6 B6：进视野就带上红名颜色，别等下一次 pk_state


func _on_pk_state(eid: int, red: int, pk: int) -> void:
	# P6 B6：红名着色唯一入口（他人 + 自己都在可见集内），阈值判据留在服务端表里。
	if views.has(eid):
		views[eid].set_red(red != 0)
	if eid == self_eid:
		st["pk"] = pk
		st["pk_red"] = red != 0


func _view_eid_by_name(nm: String) -> int:
	# P6 B6 取证用：按名字找视野里的实体 eid（真人靠鼠标点，脚本没有光标）。
	for eid in views:
		if views[eid].label == nm:
			return int(eid)
	return 0


# 取证用：按 --open=status,inv,… 的顺序把面板摆出来（P4 造号截图阶段3 与 --worldshot 存图前共用）。
# 抽成函数而不是两处各写一份 match：漏一个面板名就是"截图里看不到、验收却说已验"。
func _open_named_panels() -> void:
	for nm in _open_list:
		match nm:
			"status": _panel_show(panel_status, "status", _rebuild_status)
			"inv":
				inv_open = true
				panel_inv.visible = true
				_refresh_inv()
			"skill": _panel_show(panel_skill, "skill", _rebuild_skill)
			"map": _panel_show(panel_map, "map", _rebuild_map)
			"sys": _panel_show(panel_sys, "sys", _rebuild_sys)
			"idle": _panel_show(panel_idle, "idle", _rebuild_idle)
			"npc": # P6 B6-3 取证：修理面板的行只由服务端菜单帧驱动，所以这里走真 npc_talk 而不是本地伪造面板
					#（伪造会把"菜单根本没下发"截成一张漂亮但假的图）。取视野里最近的锻造师 model=3102。
				_open_npc_panel(3102, "锻造师（3102）：先 --goto=royalia 并走近 130,126")
			"mix": # P6 B6-5 取证：翅膀面板同理，只认真菜单帧（mode=5 的开放位图也来自服务端）
				_open_npc_panel(3106, "羽翼匠（3106）：先 --goto=elfwood 并走近 125,128")
			"acct": # P6 C0-5 取证：账号自助是 F6 里的**折叠段**，默认收起——只 --open=sys 拍到的是
					# 一行"▶ 账号自助"，看不出改口令/注销长什么样，所以先把段展开再走同一个重建函数。
				acct_open = true
				_panel_show(panel_sys, "sys", _rebuild_sys)
			"login": # P6 C0-5 取证：现场由 auth_failed 触发，这里直接调同一个 _open_login（同一份面板与
						# 同一组校验），不是另搭一个演示壳。
				_open_login("")
			"shop": # C11 取证：商店买/卖行带图标卡，同样只认真菜单帧（3101=杂货商，王都出生图就有）
				_open_npc_panel(3101, "杂货商（3101）：王都出生图内，走近再拍")
			"notice": # P6 C4 取证：场内重读须知与首屏行同一个入口
				_open_notice()


# 取证用：找到视野里最近的某 model 的 NPC 并发真 npc_talk（面板内容一律由服务端菜单帧驱动）
func _open_npc_panel(model: int, hint: String) -> void:
	var pick := 0
	var best := INF
	var me: EntityView = views.get(self_eid)
	for eid in views:
		var v: EntityView = views[eid]
		if v.kind != 3 or v.model != model:
			continue
		var d := 0.0 if me == null else v.position.distance_squared_to(me.position)
		if d < best:
			best = d
			pick = eid
	if pick != 0:
		npc_eid = pick # 菜单帧也会带回 eid，这里先占位保证首拍就有行
		session.send_npc_talk(pick)
		print("取证 npc_talk model=", model, " eid=", pick, " me=", self_pos, " npc=",
			views[pick].position if views.has(pick) else "?", "（面板行只由服务端菜单帧驱动）")
	else:
		print("取证 WARN --open 需要 " + hint)


func _spawn_view(eid: int, kind: int, model: int, nm: String, qx: int, qy: int) -> EntityView:
	if views.has(eid):
		views[eid].queue_free()
		views.erase(eid)
	var v := EntityView.new()
	v.setup(eid, kind, model, nm, qx, qy)
	if kind == 1 or kind == 2 or kind == 3:
		v.scale = Vector2(SPR_SCALE, SPR_SCALE) # C9：人/怪/NPC 放大；掉落/传送口贴地物保持地块尺度
		v._lbl.scale = Vector2(1.0 / SPR_SCALE, 1.0 / SPR_SCALE) # C9：名牌字号回原（D2 名牌不随体量涨，王都密集 NPC 会糊成片）
		v._lbl.position /= SPR_SCALE # 名牌世界高度维持放大前：正好压在大头之上
	entities_root.add_child(v)
	views[eid] = v
	if eid == target_eid:
		v.selected = true
	return v


func _on_entity_sync(eid: int, x: int, y: int, dir: int) -> void:
	if views.has(eid):
		views[eid].sync(x, y, dir)


func _on_entity_del(eid: int) -> void:
	if c7_sim == 3:
		print("C7ev del eid=", eid, " cnt=", _worldshot_cnt)
	if views.has(eid):
		views[eid].queue_free()
		views.erase(eid)
	if eid == target_eid:
		# C5：目标倒地消失 → 自动战斗就地换最近怪（不换的话空格档一直对空出手，
		# 目标条也永远空着）。没怪可换才停手，与服务端"目标失效"口径一致。
		# C7：双击锁定的目标倒了＝解锁（MU 口径：锁定是玩家点名，不自动改判）。
		if target_lock == eid:
			target_lock = 0
		var nxt := _nearest_mob() if auto_fight else 0
		if nxt != 0:
			_set_target(nxt)
			session.send_action(1, nxt)
		else:
			target_eid = 0


func _on_damage_event(info: Dictionary) -> void:
	var dst := int(info["dst"])
	var fl := int(info["flags"])
	if views.has(dst):
		views[dst].apply_hit(int(info["dmg"]), fl)
		var kdir := int(info.get("kdir", 8)) # P3 击退：0..7 八向，8=无
		if kdir < 8:
			views[dst].knock(kdir)
	# P6 C1-4：音效只挂**服务端权威伤害帧**，不挂本地猜测——
	# 命中、暴击、挨打这三声必须和真实结算同拍，否则"听着打中了其实没掉血"比没声音更糟。
	# miss（bit0）不出声：出手那一下已经响过，落空再加一声只会变噪音。
	if int(info["src"]) == self_eid and dst != self_eid and fl & 1 == 0:
		if fl & 2 != 0:
			_sfx("crit", -3.0)
		else:
			_sfx("hit", -5.0)
		if fl & 8 != 0: # 击杀：给一记更亮的收尾（复用 crit 的高音，素材翻倍不值）
			_sfx("crit", -9.0, 90)
	# P5 D8 攻击前摇演出：平A（skill=0）以命中帧为原点，按出手间隔本地循环"蓄力→挥击"。
	# 自己取面板 atk_ms（char_info/self_update 下发），他人或怪无该数据 → 用首发档 520ms 近似。
	var src := int(info["src"])
	var src_v: EntityView = views.get(src)
	if src_v != null and int(info.get("skill", 0)) == 0 and views.has(dst):
		var dst_v: EntityView = views[dst]
		var per := 520
		if src == self_eid and int(st.get("atk_ms", 0)) > 0:
			per = int(st["atk_ms"])
			self_beats += 1 # P5 取证：自己平A 命中帧数（=演出锚点数）
			if fight_shot:
				print("P5 BEAT #%d t=%dms per=%dms" % [self_beats, Time.get_ticks_msec(), per])
			_guide_step(1) # P6 C1-2 引导第 2 步：真打中一下才算"会出手了"，按键本身不算（可能被安全区挡回）
		src_v.attack_beat(float(per), dst_v.position - src_v.position)
	if dst == self_eid and fl & 1 == 0:
		st["hp"] = maxi(0, int(st["hp"]) - int(info["dmg"]))
		_refresh_hud()
		if fl & 8 != 0:
			_sfx("hurt", 0.0) # 致命这一下要最响（前面几发都被音量池压着）
		else:
			_sfx("hurt", -7.0)


func _on_death_notice(eid: int, _killer: int) -> void:
	if views.has(eid):
		views[eid].die()
	if eid == self_eid:
		alive = false
		auto_fight = false
		st["hp"] = 0 # P5 目验修正：死亡瞬间清零，避免"满血 + 你死了"的错位 HUD（GM heal 也不该给尸体回血）
		_refresh_hud()
		print("P5 DEATH self=%d → 前摇演出停拍（auto_fight off）" % eid)
		panel_death.visible = true
		_set_target(0)
		_death_at = Time.get_ticks_msec()


func _on_mob_hp(eid: int, hp: int, max_hp: int) -> void:
	if views.has(eid):
		views[eid].set_hp(hp, max_hp)


func _on_pong(_t: int, srv_tick: int) -> void:
	rtt = Time.get_ticks_msec() - _t
	last_tick = srv_tick


# ---------- 目标/战斗 ----------

func _set_target(eid: int) -> void:
	if target_eid != 0 and views.has(target_eid):
		views[target_eid].selected = false
	target_eid = eid
	if eid != 0 and views.has(eid):
		views[eid].selected = true


func _nearest_mob() -> int:
	var best := 0
	var bd := 1e18
	var me := Vector2(self_pos.x * TILE, -self_pos.y * TILE)
	for eid in views:
		var v: EntityView = views[eid]
		if v.kind != 2 or v.dead:
			continue
		var d: float = v.position.distance_to(me)
		if d < bd:
			bd = d
			best = eid
	return best


# 空格 / 掌机 A 短按：拾取脚下最近的一件掉落（kind=4）。命中即发拾取并返回 true，
# 脚下没掉落返回 false，交调用方继续走"出手/停止"。坐标口径同 _nearest_mob（self_pos×TILE）。
func _pickup_nearest_drop() -> bool:
	var me := Vector2(self_pos.x * TILE, -self_pos.y * TILE)
	var best := 0
	var bd := 48.0 # 脚下拾取半径 px（≈2 格，比鼠标点拾取 30px 宽一点，站上去即捡）
	for eid in views:
		var v: EntityView = views[eid]
		if v.kind != 4:
			continue
		var d: float = v.position.distance_to(me)
		if d < bd:
			bd = d
			best = eid
	if best == 0:
		return false
	session.send_pickup(best)
	return true


func _cast(slot: int) -> void:
	if not alive:
		return
	# C8：最后一次出手的槽＝右键绑定技能（数字键/底栏左点/右键本身共用这一条口径，
	# 玩家不需要理解"绑定"这个动作，所见即所得）。
	if _rmb_skill != slot:
		_rmb_skill = slot
		_refresh_skill_masks()
	# P6 B6-2：本地遮罩到点前不发帧（省一次必被 err35 打回的往返）。
	# 注意这只是"提前挡"，裁决仍在服务端：本地表与服务端表不同版本时，
	# 表现是"发出去了但被拒"，那时 skill_cd 帧会把权威剩余重推回来。
	if not _skill_ready(slot):
		_toast("技能 %d 冷却中（还剩 %.1fs）" % [slot, float(skill_cd_until[slot - 1] - Time.get_ticks_msec()) / 1000.0])
		_sfx("error", -10.0)
		return
	auto_fight = false
	_mark_cast(slot)
	session.send_action(2, target_eid, slot)
	_sfx("swing", -6.0)


# ---------- P6 B6-2 冷却状态（真值=服务端 skill_cd 帧，本地表只用于提前挡键） ----------

func _skill_row(slot: int) -> Dictionary:
	var arr: Array = UiData.SKILLS.get(class_id, [])
	if slot < 1 or slot > arr.size():
		return {}
	return arr[slot - 1]


func _skill_ready(slot: int) -> bool:
	var i := slot - 1
	if i < 0 or i >= 6:
		return false
	var now := Time.get_ticks_msec()
	return now >= skill_cd_until[i] and now >= cast_lock_until


func _mark_cast(slot: int) -> void:
	var row := _skill_row(slot)
	var now := Time.get_ticks_msec()
	var d := int(row.get("delay", 0))
	if d > 0:
		cast_lock_until = now + d
	var cd := int(row.get("cd", 0))
	if cd > 0 and slot >= 1 and slot <= 4:
		skill_cd_until[slot - 1] = now + cd
		skill_cd_len[slot - 1] = cd
	# C5：出手即反馈——脚底撑开咏唱环（本地演出，不等服务端确认，手感不空）
	if views.has(self_eid):
		views[self_eid].cast_fx()


func _on_skill_cd(slot: int, cd_ms: int, remain_ms: int) -> void:
	if slot < 1 or slot > 6:
		return
	var i := slot - 1
	if remain_ms <= 0:
		skill_cd_until[i] = 0
		skill_cd_len[i] = 0
	else:
		skill_cd_until[i] = Time.get_ticks_msec() + remain_ms
		skill_cd_len[i] = maxi(cd_ms, 1) # 掌机档 ×1.5 后的真值也由这条帧带，客户端不必知道档位
	_refresh_skill_masks()


func _refresh_skill_masks() -> void:
	var now := Time.get_ticks_msec()
	for i in 6:
		if i >= skill_masks.size() or i >= skill_labels.size() or i >= skill_caps.size():
			return
		var cap := String(skill_caps[i])
		if i + 1 == _rmb_skill:
			cap = "R·" + cap # C8：右键绑定槽角标（冷却读数照样追加）
		var left: int = skill_cd_until[i] - now
		if left <= 0:
			skill_masks[i].size.y = 0
			skill_labels[i].text = cap
			continue
		var frac: float = clampf(float(left) / float(maxi(skill_cd_len[i], 1)), 0.0, 1.0)
		skill_masks[i].size.y = skill_mask_h * frac
		skill_labels[i].text = "%s %.1fs" % [cap, float(left) / 1000.0]


# ---------- P6 B6-4 增益状态（真值=服务端 buff_sync 帧，本地只做倒计时显示） ----------

func _on_buff_sync(src: int, kind: int, val: int, dur_ms: int, remain_ms: int) -> void:
	if src <= 0:
		return
	if remain_ms <= 0:
		buff_data.erase(src) # 服务端说结束了才删（到期那帧还会跟着重发面板，两边同拍）
	else:
		buff_data[src] = {
			"kind": kind, "val": val,
			"until": Time.get_ticks_msec() + remain_ms,
			"dur": maxi(dur_ms, 1),
		}
	_refresh_buff_chips()


func _refresh_buff_chips() -> void:
	var now := Time.get_ticks_msec()
	var keys: Array = buff_data.keys()
	# 稳定顺序（按 src 升序）：否则同源刷新一次，HUD 三条就会左右换位，看着像掉了又上
	keys.sort()
	for i in buff_chips.size():
		var bl: Label = buff_chips[i]
		if i >= keys.size():
			bl.visible = false
			continue
		var e: Dictionary = buff_data[keys[i]]
		var left: int = int(e["until"]) - now
		if left <= 0:
			# 收尾帧若因网络丢了也不至于挂一条永不清零的假 buff；删本地显示即可，
			# 面板数值仍以服务端 char_info 为准（客户端无权改判定）。
			buff_data.erase(keys[i])
			bl.visible = false
			continue
		bl.visible = true
		bl.text = "%s +%d  %.0fs" % [ItemsData.buff_kind_name(int(e["kind"])), int(e["val"]), float(left) / 1000.0]
		match int(e["kind"]):
			1:
				bl.modulate = Color8(235, 120, 100)
			2:
				bl.modulate = Color8(120, 175, 235)
			3:
				bl.modulate = Color8(150, 225, 140)
			_:
				bl.modulate = Color8(225, 210, 140)
	# F1 那一节的"剩 Xs"不在这儿刷：面板开着时 _process 已有 0.5s 的 _rebuild_status 周期，
	# 这里再插一次会变成每秒重建两遍面板（且和挂机环的滚动位置打架）。


# 增益汇总一行（F1 面板用；没有就直接返回空串，别留个光秃秃的标题）
func _buff_lines() -> String:
	if buff_data.is_empty():
		return ""
	var keys: Array = buff_data.keys()
	keys.sort()
	var out: Array = []
	var now := Time.get_ticks_msec()
	for k in keys:
		var e: Dictionary = buff_data[k]
		var it: Dictionary = ItemsData.ITEMS.get(int(k), {})
		var left: float = float(int(e["until"]) - now) / 1000.0
		out.append("%s +%d（%s，剩 %.0fs）" % [
			ItemsData.buff_kind_name(int(e["kind"])), int(e["val"]),
			String(it.get("name", "#%d" % int(k))), maxf(left, 0.0)])
	return "\n".join(out)


# ---------- 输入 ----------

func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton) or not ev.pressed:
		return
	# C8：右键按下＝技能攻击（D2 右手通道）——光标在怪身上先选中，再施放绑定槽；
	# 按住＝450ms 连拍（_process 兜底）。面板/背包/NPC 开着时指针归 GUI，不接管。
	if ev.button_index == MOUSE_BUTTON_RIGHT:
		if not (_any_panel() or inv_open or npc_open) and alive:
			var _rgp := get_global_mouse_position()
			var _rpick := _pick_mobs(_rgp)
			if _rpick != 0:
				_set_target(_rpick)
			if target_eid == 0:
				_toast("没有技能目标：先左键点一只怪")
			else:
				_rb_held = true
				_rmb_acc = 0.0
				move_target = Vector2.INF # 右键出手接管：取消上一次单击点位的旧目标
				_goto_pickup = 0
				_goto_npc = 0
				_goto_portal = 0
				_cast(_rmb_skill)
		return
	if ev.button_index != MOUSE_BUTTON_LEFT:
		return
	if gm_edit.visible:
		return
	# P6 指针批 D2b：面板/背包/NPC 开着时，指针属于 GUI（关面板、点货架），不再兼作打怪/走位，
	# 免得"点一下面板边缘"顺手锁了个目标。空面板状态下才走下面的点地/点怪。
	if _any_panel() or inv_open or npc_open:
		return
	var gp := get_global_mouse_position()
	# P1/C7：金盒掉落优先——够得着直接拾，够不着"走过去到了再捡"（MU 点物即走即捡）。
	# 两段距离口径共用 _goto_* 到达判定，不再和键盘/点地各写一份。
	var drop := _pick_drop(gp)
	if drop != 0:
		var dv: EntityView = views[drop]
		if _tiles_to(dv.position) <= 2.2:
			session.send_pickup(drop)
		else:
			move_target = Vector2(dv.position.x / TILE, -dv.position.y / TILE)
			_goto_pickup = drop
			_goto_npc = 0
			_goto_portal = 0
			_goto_acc = 0.0
			_goto_age = 0.0
		return
	# C7：NPC(kind=3)/传送口(kind=5) 点击＝走过去自动交互（原来只能走近了按 E，
	# 新玩家根本不知道 E 的存在；服务端 3.5 格半径，留 0.3 余量）。
	var talk := _pick_talk(gp)
	if talk != 0:
		var tv: EntityView = views[talk]
		var tpos := Vector2(tv.position.x / TILE, -tv.position.y / TILE)
		if tv.kind == 3:
			if _tiles_to(tv.position) <= 3.2:
				session.send_npc_talk(talk)
			else:
				move_target = tpos
				_goto_npc = talk
				_goto_pickup = 0
				_goto_portal = 0
				_goto_acc = 0.0
				_goto_age = 0.0
		else:
			if _tiles_to(tv.position) <= 3.2:
				session.send_map_jump(talk)
			else:
				move_target = tpos
				_goto_portal = talk
				_goto_pickup = 0
				_goto_npc = 0
				_goto_acc = 0.0
				_goto_age = 0.0
		return
	var pick := _pick_mobs(gp)
	_set_target(pick)
	if pick != 0:
		# C7 双击锁目标（MU）：400ms 内连点同一只＝锁定/解锁切换。锁定后按住跟随、
		# 击杀换目标都让位于它——"就打死这个"的意图得到尊重。
		var now_ms := Time.get_ticks_msec()
		if pick == _last_click_eid and now_ms - _last_click_ms < 400:
			target_lock = 0 if target_lock == pick else pick
		elif target_lock != 0 and target_lock != pick:
			target_lock = 0 # 点了别的怪＝手改判：MU 口径下重新选择即释放锁定
		_last_click_eid = pick
		_last_click_ms = now_ms
		# P6 指针批 D2b 鼠标为主：点怪/玩家＝选中并立刻开打（MU 式"点谁打谁"）。
		# act=1 让服务端持续普攻该目标；技能走底栏/数字键/右键绑定槽。移动会自动脱离（见 _process）。
		if alive:
			auto_fight = true
			session.send_action(1, pick)
			_sfx("swing", -6.0)
			_lb_held = true # C7：按住左键怪上＝目标跟着光标走（松手/换面板由 _process 兜底）
	else:
		# 点空地 = 走过去（暗黑式点击移动）。gp 是世界像素（main 是 Node2D，
		# 世界 px = tile_x*TILE, -tile_y*TILE），换算回 tile 空间存目标格；键盘一按即让位。
		move_target = Vector2(gp.x / TILE, -gp.y / TILE)
		_lw_held = true # C8：左键按空地＝开始"按住走"（原右键通道迁入；释放/失焦 _process 兜底）


# ---- C7 光标命中三连（点选与按住跟随共用，杜绝两套半径各说各话）----

func _tiles_to(world_pos: Vector2) -> float:
	return Vector2(self_pos.x * TILE, -self_pos.y * TILE).distance_to(world_pos) / TILE


func _pick_drop(gp: Vector2) -> int:
	var best := 0
	var bd := 30.0
	for eid in views:
		var v: EntityView = views[eid]
		if v.kind != 4:
			continue
		var d: float = v.position.distance_to(gp)
		if d < bd:
			bd = d
			best = eid
	return best


func _pick_mobs(gp: Vector2) -> int:
	var best := 0
	var bd := 42.0 # C9：拾取半径随 SPR_SCALE 放大（怪贴图 46×1.5，点躯干上沿也要够得着）
	for eid in views:
		var v: EntityView = views[eid]
		# P6 B6：可选中玩家（PK 图上"点谁打谁"必须和点怪同一条路径，
		# 另做一套"锁定对手"的 UI 只会让裁决分叉）。自己当然排除。
		if (v.kind != 2 and v.kind != 1) or v.dead or eid == self_eid:
			continue
		var d: float = v.position.distance_to(gp)
		if d < bd:
			bd = d
			best = eid
	return best


func _pick_talk(gp: Vector2) -> int:
	var best := 0
	var bd := 44.0 # C9：NPC 同样吃 SPR_SCALE
	for eid in views:
		var v: EntityView = views[eid]
		if v.kind != 3 and v.kind != 5:
			continue
		var d: float = v.position.distance_to(gp)
		if d < bd:
			bd = d
			best = eid
	return best


# P6 试玩批 D2：面板开合抽成单入口。键盘（F1/F2·I/F3/M）与底部动作条按钮都调这里，
# 避免"按出来的状态"和"点出来的状态"两套实现各说各话。
func _toggle_status() -> void:
	_panel_toggle(panel_status, "status", _rebuild_status)


func _toggle_inv() -> void:
	inv_open = not inv_open
	panel_inv.visible = inv_open
	_sfx("ui", -10.0)
	if inv_open:
		_refresh_inv()
		_grab_first(panel_inv)


func _toggle_skill() -> void:
	_panel_toggle(panel_skill, "skill", _rebuild_skill)


func _toggle_map() -> void:
	_panel_toggle(panel_map, "map", _rebuild_map)


func _input(ev: InputEvent) -> void:
	if not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	if gm_edit.visible:
		if ev.keycode == KEY_ESCAPE:
			gm_edit.visible = false
		return
	if chat_edit.visible:
		if ev.keycode == KEY_ESCAPE:
			chat_edit.visible = false
			chat_words.visible = false
			chat_edit.release_focus()
		return
	# P6 C0-5：面板里的口令输入框拿到焦点时，按键属于打字不属于热键。原先只有 gm/chat
	# 两个游离输入框有这道前置 return，F6 里塞了 LineEdit 就必须按"焦点是 LineEdit"判，
	# 否则框里敲 Enter 会弹出聊天框、敲 r/m 会被当热键（角色一边打字一边走位）。
	var fo := get_viewport().gui_get_focus_owner()
	if fo is LineEdit:
		if ev.keycode == KEY_ESCAPE:
			fo.release_focus()
		return
	# P6 C1-3：重绑捕获态——下一个键就是新键，Esc 取消。放在所有热键之前，
	# 否则"正在等按键"的时候按 Space 会顺手把自动战斗打开。
	if rebind_act != "":
		_set_key(rebind_act, ev.keycode)
		return
	# 逃生键固定（见 KEYMAP_DEFAULT 那段注释）：面板开合永远有键能按到。
	match ev.keycode:
		KEY_F1:
			_toggle_status()
			return
		KEY_F2:
			_toggle_inv()
			return
		KEY_F3:
			_toggle_skill()
			return
		KEY_F6:
			_panel_toggle(panel_sys, "sys", _rebuild_sys)
			return
		KEY_F7:
			_panel_toggle(panel_idle, "idle", _rebuild_idle)
			return
		KEY_ESCAPE:
			_close_top_panel()
			return
		KEY_KP_ENTER: # 小键盘回车永远是"聊天"，不占重绑表
			chat_edit.visible = true
			chat_words.visible = true
			chat_edit.grab_focus()
			return
	match _action_of(ev.keycode):
		"chat": # P3 聊天输入
			chat_edit.visible = true
			chat_words.visible = true
			chat_edit.grab_focus()
		"invite": # 接受组队邀请
			if party_invite != "":
				session.send_party_op(3)
				party_invite = ""
		"bag":
			_toggle_inv()
		"map": _toggle_map()
		"interact":
			# P1/P2 交互：面板开合 → 就近 NPC 对话 → 就近传送口跳图
			if npc_open:
				npc_open = false
				panel_npc.visible = false
			elif _any_panel():
				return
			else:
				var npc := _nearest_npc()
				if npc != 0:
					session.send_npc_talk(npc)
				else:
					var pt := _nearest_portal()
					if pt != 0:
						session.send_map_jump(pt)
			return
		"gm":
			gm_edit.visible = true
			gm_edit.grab_focus()
			return
	# P4 纪律：任一面板开启时其余战斗热键让位（方向/Tab/Enter 走 GUI 焦点导航）
	if _any_panel() or npc_open or inv_open:
		return
	match _action_of(ev.keycode):
		"attack":
			# 空格优先拾取脚下掉落；脚下没掉落才出手/停止（与掌机 A 短按同口径）
			if _pickup_nearest_drop():
				return
			if alive:
				auto_fight = not auto_fight
				session.send_action(1 if auto_fight else 8, target_eid)
				if auto_fight:
					_sfx("swing", -6.0) # 只给起手这一声，后续节奏由真命中的伤害帧带（见 _on_damage_event）
		"target": _set_target(_nearest_mob())
		"skill1": _cast(1)
		"skill2": _cast(2)
		"skill3": _cast(3)
		"skill4": _cast(4)
		"skill5": _cast(5)
		"skill6": _cast(6)
		"revive":
			if not alive:
				session.send_action(9)
		"alloc1": _alloc(1)
		"alloc2": _alloc(2)
		"alloc3": _alloc(3)
		"alloc4": _alloc(4)


# ---------- P4 面板框架（焦点导航：打开即聚焦首个按钮，方向键/Tab 走位，Enter 确认） ----------

func _any_panel() -> bool:
	return not panel_stack.is_empty()


func _panel_toggle(p: Control, nm: String, rebuild: Callable) -> void:
	if nm in panel_stack:
		panel_stack.erase(nm)
		p.visible = false
		_sfx("ui", -10.0)
		return
	_panel_show(p, nm, rebuild)


func _panel_show(p: Control, nm: String, rebuild: Callable) -> void:
	if not panel_stack.has(nm):
		panel_stack.append(nm)
	rebuild.call()
	p.visible = true
	_grab_first(p)
	_guide_step(2) # P6 C1-2 引导第 3 步：只要真的翻开过任一屏就算"看过"，不要求点到具体某行
	_sfx("ui", -10.0)


func _close_top_panel() -> void:
	if login_open or not panel_stack.is_empty() or npc_open or inv_open:
		_sfx("ui", -12.0) # P6 C1-4：关掉也要有反馈，否则玩家不确定"按到了没"
	# P6 C0-5：登录面板不在 panel_stack 里（它不是"六屏"之一，而是 auth_failed 弹出来的兜底），
	# 所以 Esc 得单独认它一次，否则会先关掉底下的 F6 而登录框还挂在那儿。
	if login_open:
		_close_login()
		return
	if not panel_stack.is_empty():
		var nm: String = panel_stack.pop_back()
		var p := {"status": panel_status, "skill": panel_skill, "map": panel_map,
			"sys": panel_sys, "idle": panel_idle}[nm] as Control
		if p:
			p.visible = false
		return
	if npc_open:
		npc_open = false
		panel_npc.visible = false
		return
	if inv_open:
		inv_open = false
		panel_inv.visible = false


func _grab_first(p: Control) -> void:
	var btns := p.find_children("*", "Button", true, false)
	if not btns.is_empty():
		btns[0].grab_focus()


# ---------- P0 背包/装备 ----------

func _build_inventory() -> void:
	panel_inv = Control.new()
	panel_inv.position = Vector2(300, 64)
	panel_inv.visible = false
	layer.add_child(panel_inv)
	var bg := Panel.new() # C6：与 _mk_panel 同族皮肤
	bg.add_theme_stylebox_override("panel", _sb9("panel9", 10))
	bg.size = Vector2(468, 412)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	panel_inv.add_child(bg)
	var title := Label.new()
	title.text = "背包 · 装备"
	title.position = Vector2(14, 7)
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.91, 0.78, 0.44))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("outline_size", 3)
	panel_inv.add_child(title)
	var dv := TextureRect.new()
	dv.texture = _tex("divider")
	dv.position = Vector2(14, 22)
	dv.size = Vector2(468 - 62, 6)
	dv.stretch_mode = TextureRect.STRETCH_SCALE
	panel_inv.add_child(dv)
	var close := TextureButton.new() # C6：与 _mk_panel 同款关闭钮（走同一份隐藏逻辑）
	close.texture_normal = _tex("close")
	close.texture_hover = _tex("close_h")
	close.ignore_texture_size = true
	close.stretch_mode = TextureButton.STRETCH_KEEP_CENTERED
	close.position = Vector2(468 - 30, 7)
	close.size = Vector2(18, 18)
	close.pressed.connect(func():
		inv_open = false
		panel_inv.visible = false)
	panel_inv.add_child(close)
	lbl_inv_stats = Label.new()
	lbl_inv_stats.position = Vector2(14, 30)
	lbl_inv_stats.add_theme_font_size_override("font_size", 11)
	lbl_inv_stats.modulate = Color(0.75, 0.95, 0.75)
	panel_inv.add_child(lbl_inv_stats)

	# 装备区：7 槽竖排（1..6 常规件 + 7=翅膀；翅膀只能合成，见羽翼匠 mode=5）
	for slot in range(1, 8):
		var cap := Label.new()
		cap.text = ItemsData.SLOT_NAMES[slot]
		cap.position = Vector2(12, 48 + (slot - 1) * 47 + 30)
		cap.add_theme_font_size_override("font_size", 9)
		cap.modulate = Color(1, 1, 1, 0.55)
		panel_inv.add_child(cap)
		var cell := _mk_cell(Vector2(12, 48 + (slot - 1) * 47), Color8(60, 70, 90))
		cell.gui_input.connect(_on_eq_cell_input.bind(slot))
		eq_cells[slot] = cell.get_child(1) # C11：child0=图标 child1=文字（旧代码取 0 会抓到 TextureRect）

	# 背包区：8×8 格
	for i in range(1, 65):
		var col := (i - 1) % 8
		var row := int((i - 1) / 8)
		var cell := _mk_cell(Vector2(96 + col * 46, 48 + row * 44), Color8(40, 50, 40))
		cell.gui_input.connect(_on_bag_cell_input.bind(i))
		bag_cells[i] = cell.get_child(1)

	lbl_inv_tip = Label.new()
	lbl_inv_tip.text = "点背包格=穿戴·读书·用卷轴 · 点装备格=卸下（方向键走格，Enter 确认）"
	lbl_inv_tip.position = Vector2(14, 396)
	lbl_inv_tip.size = Vector2(450, 14)
	lbl_inv_tip.add_theme_font_size_override("font_size", 10)
	lbl_inv_tip.modulate = Color(0.8, 0.85, 0.75)
	panel_inv.add_child(lbl_inv_tip)


func _mk_cell(pos: Vector2, col: Color) -> Panel:
	var r := Panel.new() # C6：D2 式内凹槽（slot9）；col 保留签名兼容（旧色底由贴图接管）
	r.add_theme_stylebox_override("panel", _sb9("slot9", 6))
	r.position = pos
	r.size = Vector2(42, 40)
	r.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	r.focus_mode = Control.FOCUS_ALL # P4：方向键走格，Enter/空格=同点击
	panel_inv.add_child(r)
	var ic := TextureRect.new() # C11：真图标打底，文字退化成角标（+N/×n/耐久叹号）
	ic.position = Vector2(4, 1)
	ic.size = Vector2(34, 34)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(ic)
	var l := Label.new()
	l.position = Vector2(2, 2)
	l.size = Vector2(38, 36)
	l.add_theme_font_size_override("font_size", 9)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(l)
	return r


func _cell_activated(ev: InputEvent) -> bool:
	if ev is InputEventMouseButton:
		return ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT
	if ev is InputEventKey:
		return ev.pressed and not ev.echo and (ev.keycode == KEY_ENTER or ev.keycode == KEY_KP_ENTER or ev.keycode == KEY_SPACE)
	return false


func _on_bag_cell_input(ev: InputEvent, slot: int) -> void:
	if not _cell_activated(ev):
		return
	if not bag.has(slot):
		lbl_inv_tip.text = "空格 %d" % slot
		return
	var it: Dictionary = ItemsData.ITEMS.get(int(bag[slot]["item_id"]), {})
	if int(it.get("skill", 0)) > 0:
		session.send_bag_op(4, slot) # P1 读技能书
	elif int(it.get("slot", 0)) >= 1:
		session.send_bag_op(1, slot) # 穿戴（服务端裁决需求）
	elif ItemsData.is_heal(int(bag[slot]["item_id"])):
		# P6 B6-4 药水/增益剂：本地只提前挡一次"明显没意义"的点击（满血满蓝），
		# 真裁决（冷却/位上限/扣件）全在服务端——这里判多了就会出现"客户端放行的服务端拒"。
		var can_hp: bool = int(it.get("heal_hp", 0)) > 0 and int(st["hp"]) < int(st["hp_max"])
		var can_mp: bool = int(it.get("heal_mp", 0)) > 0 and int(st["mp"]) < int(st["mp_max"])
		if int(it.get("buff_kind", 0)) == 0 and not can_hp and not can_mp:
			lbl_inv_tip.text = "状态完好，不用喝（服务端也会拒这次使用）"
		else:
			session.send_bag_op(4, slot)
			lbl_inv_tip.text = "%s：%s（冷却 %.1fs）" % [String(it.get("name", "?")),
				ItemsData.usable_text(int(bag[slot]["item_id"])),
				float(ItemsData.use_cd(int(bag[slot]["item_id"]))) / 1000.0]
	elif String(it.get("key", "")).begins_with("scroll"):
		session.send_bag_op(4, slot) # P2 卷轴类：直接使用（回城等，服务端裁决）
	else:
		lbl_inv_tip.text = _item_tip(bag[slot]) + "（材料：可在强化台/商店使用）"


func _on_eq_cell_input(ev: InputEvent, slot: int) -> void:
	if not _cell_activated(ev):
		return
	if equip.has(slot):
		lbl_inv_tip.text = _item_tip(equip[slot])
		session.send_bag_op(2, 0, slot) # 卸下
	else:
		lbl_inv_tip.text = "%s：空（需先有背包空位）" % ItemsData.SLOT_NAMES[slot]


func _item_tip(bs: Dictionary) -> String:
	var it: Dictionary = ItemsData.ITEMS.get(int(bs["item_id"]), {})
	if it.is_empty():
		return "未知物品 #%d" % bs["item_id"]
	var nm: String = it.get("name", "?")
	if int(bs.get("plus", 0)) > 0:
		nm += " +%d" % bs["plus"]
	if int(it.get("slot", 0)) == 0: # 消耗品/技能书/材料
		var q := int(bs.get("qty", 1))
		var tail := ""
		var iid := int(bs["item_id"])
		if int(it.get("skill", 0)) > 0:
			tail = " · 职业技能书（点击阅读）"
		elif ItemsData.is_heal(iid):
			# P6 B6-4：把效果与冷却写在格子旁边，否则玩家只能盲点——
			# "公共冷却 1.2 秒"这条在 [buff] 表里，客户端只转述，不做裁决
			tail = " · " + ItemsData.usable_text(iid) + "（点击使用 · 冷却 %.1fs）" % (
				float(ItemsData.use_cd(iid)) / 1000.0)
		elif int(it.get("recall", 0)) > 0:
			tail = " · 回城卷轴（点击使用）"
		return "%s ×%d · 价 %d%s" % [nm, q, int(it.get("price", 0)), tail]
	var reqs: Array[String] = []
	if int(it.get("slot", 0)) == 7:
		return _wing_tip(bs, it) # 翅膀的属性是 [wing_meta] 注入的，items 行里没有，走下面那行会显示"攻0-0 防0"
	if int(it.get("level", 1)) > int(st["level"]):
		reqs.append("需 Lv%d" % it["level"])
	for pair in [["str", "req_str", "力"], ["agi", "req_agi", "敏"], ["vit", "req_vit", "体"], ["spi", "req_spi", "智"]]:
		if int(st[pair[0]]) < int(it.get(pair[1], 0)):
			reqs.append("需%s%d" % [pair[2], it[pair[1]]])
	var t: String = "%s [%s] 攻%d-%d 防%d" % [nm, ItemsData.SLOT_NAMES.get(int(it["slot"]), "?"),
		int(it.get("dmg_min", 0)) + int(it.get("plus_atk", 0)) * int(bs.get("plus", 0)),
		int(it.get("dmg_max", 0)) + int(it.get("plus_atk", 0)) * int(bs.get("plus", 0)),
		int(it.get("def", 0)) + int(it.get("plus_def", 0)) * int(bs.get("plus", 0))]
	if not reqs.is_empty():
		t += " · " + " ".join(reqs) + "（不足）"
	return t + _dur_text(bs) # P6 B6-3：耐久只属于穿戴件（材料在上面那行就返回了）


# 翅膀属性行（P6 B6-5）。items.toml 的翼件只有身份/售价，攻防与吸收是服务端按
# [wing_meta] + [[wing]] 注入的，所以面板同样"现算"：基础 + 系数×翼级（翼级=强化等级）。
# 翅膀没有耐久 → 不接 _dur_text，且明说"不上货架"，免得玩家去商店找第二把刀。
func _wing_tip(bs: Dictionary, it: Dictionary) -> String:
	var lev := int(bs.get("plus", 0))
	var meta: Dictionary = ItemsData.WING_META
	var atk := int(meta.get("attack_base", 0)) + int(meta.get("attack_per_wing_lev", 0)) * lev
	var dfs := int(meta.get("defense_base", 0)) + int(meta.get("defense_per_wing_lev", 0)) * lev
	var nm := String(it.get("name", "翼")) + (" +%d（翼级 %d）" % [lev, lev] if lev > 0 else "")
	var t := "%s [翼] 攻%d 防%d（攻 %d+%d/翼级 · 防 %d+%d/翼级，上限 +%d）" % [
		nm, atk, dfs,
		int(meta.get("attack_base", 0)), int(meta.get("attack_per_wing_lev", 0)),
		int(meta.get("defense_base", 0)), int(meta.get("defense_per_wing_lev", 0)),
		int(meta.get("wing_plus_cap", 15))]
	var w := _wing_row_by_out(int(bs["item_id"]))
	if not w.is_empty():
		var need := int(w.get("wear_level", 0))
		if need > int(st["level"]):
			t += " · 需 Lv%d（不足）" % need
		var ab := ItemsData.wing_absorb(w, lev)
		if ab > 0:
			t += " · 伤害吸收 %d%%" % ab
	return t + " · 无耐久（不吃磨损）· 只能合成"


func _wing_row_by_out(item_id: int) -> Dictionary:
	if item_id <= 0:
		return {}
	for w in ItemsData.WINGS:
		if int(w.get("out", 0)) == item_id:
			return w
	return {}


func _on_bag_delta(info: Dictionary) -> void:
	var zone := int(info["zone"])
	var slot := int(info["slot"])
	var d := bag if zone == 0 else equip
	var old := int(d.get(slot, {}).get("qty", 0))
	if int(info["qty"]) <= 0:
		d.erase(slot)
	else:
		# dur = 已损耗点数（P6 B6-3）。服务端只在变化时下发单格增量，进场的 bag_op 9 全量也带同字段。
		d[slot] = {"item_id": int(info["item_id"]), "plus": int(info["plus"]),
			"qty": int(info["qty"]), "dur": int(info.get("dur", 0))}
	# P6 C1-4：拾取音挂"背包里真多出来了"这一刻，不挂点击掉落盒——
	# 首拾保护会判给别人，点了没到手就响是骗耳朵。减少（吃/丢）也不响。
	if zone == 0 and int(info["qty"]) > old and int(info["item_id"]) != 0 \
			and int(Time.get_ticks_msec()) - _entered_at > 1500:
		_sfx("loot", -6.0)
	if inv_open:
		_refresh_inv()
	if zone == 0:
		_refresh_potions() # D2 底栏药水数量/绑定随背包实时更新
	if zone == 1:
		_refresh_self_look()


# P4 自身装备 → 纸娃娃（equip 区任意 bag_delta 后重建外观串；服务端对 self 跳过 equip_sync）
func _refresh_self_look() -> void:
	if self_eid == 0 or not views.has(self_eid):
		return
	var ids: Array[String] = []
	for s in range(1, 8): # 槽 7=翅膀：串到 7 位，entity_view 才据此决定画不画背翼
		var bs: Dictionary = equip.get(s, {})
		ids.append(str(int(bs.get("item_id", 0))) if not bs.is_empty() else "")
	while ids.size() > 0 and ids[ids.size() - 1] == "":
		ids.pop_back()
	var v: EntityView = views[self_eid]
	v.set_equip(",".join(ids))
	if _pdforce != "":
		v.pd_on = true
		v.pd_dir = _pdforce
	var wpn: Dictionary = equip.get(1, {})
	v.set_glow(int(wpn.get("plus", 0)) >= 7) # 武器 +7 起光晕层（MU 习惯）


func _on_equip_sync(eid: int, eq: String) -> void:
	if views.has(eid):
		views[eid].set_equip(eq)


func _refresh_inv() -> void:
	for slot in range(1, 65):
		var l: Label = bag_cells[slot]
		var ic: TextureRect = l.get_parent().get_child(0)
		var bs: Dictionary = bag.get(slot, {})
		if bs.is_empty():
			l.text = ""
			ic.texture = null
		else:
			var it: Dictionary = ItemsData.ITEMS.get(int(bs["item_id"]), {})
			var t := _gear_icon(String(it.get("key", "")))
			ic.texture = t
			var badge := ""
			var nm: String = String(it.get("name", "?")).substr(0, 2)
			if int(bs.get("plus", 0)) > 0:
				badge += "+%d" % bs["plus"]
			if int(bs.get("qty", 1)) > 1:
				badge += "×%d" % bs["qty"]
			l.text = badge if t != null else nm + badge # 无图标兜底保持旧口径（名字+角标连写）
			var islot := int(it.get("slot", 0))
			l.modulate = Color(1, 0.7, 0.4) if islot == 1 else (
				Color(0.85, 0.75, 1) if int(it.get("skill", 0)) > 0 or islot == 0 else Color(0.7, 0.85, 1))
			# P6 B6-3：磨损中的格子压过稀有度配色（一眼找出该修的件），完好不加标记
			var bd := _dur_state(bs)
			if int(bd[2]) == 1:
				l.modulate = Color(1, 0.35, 0.3)
				l.text += "!"
			elif int(bd[0]) > 0:
				l.modulate = Color(1, 0.8, 0.45)
			if t != null: # 图标在格：磨损状态顺手把图标也染色，坏件一眼红
				ic.modulate = Color(1, 0.4, 0.35) if int(bd[2]) == 1 else (
					Color(1, 0.85, 0.55) if int(bd[0]) > 0 else Color.WHITE)
	for slot in range(1, 8):
		var l: Label = eq_cells[slot]
		var ic: TextureRect = l.get_parent().get_child(0)
		var bs: Dictionary = equip.get(slot, {})
		if bs.is_empty():
			l.text = ""
			l.modulate = Color(1, 1, 1)
			ic.texture = null
		else:
			var it: Dictionary = ItemsData.ITEMS.get(int(bs["item_id"]), {})
			var te := _gear_icon(String(it.get("key", "")))
			ic.texture = te
			l.text = String(it.get("name", "?"))
			if int(bs.get("plus", 0)) > 0:
				l.text += " +%d" % bs["plus"]
			var d := _dur_state(bs)
			if te != null: # C11：有图标就不写全名（42px 格塞不下），名字交给悬停提示
				var bt := ("+%d" % bs["plus"]) if int(bs.get("plus", 0)) > 0 else ""
				l.text = bt
				ic.modulate = Color.WHITE
			if int(d[1]) > 0:
				if int(d[2]) == 1:
					# 别写"耐 0/60 坏"：装备格只有 ~46px 宽，"坏"会被折行截成"…坏"（取证图里就是这样）。
					# 红色 + 叹号已经表达"坏了"，数字留全（玩家要看的正是 0）。
					l.text += "耐0/%d!" % int(d[1]) if te != null else "\n耐 0/%d!" % int(d[1])
					l.modulate = Color(1, 0.35, 0.3)
					if te != null:
						ic.modulate = Color(1, 0.4, 0.35)
				elif int(d[0]) > 0:
					l.text += ("耐%d/%d" % [int(d[1]) - int(d[0]), int(d[1])]) if te != null else (
						"\n耐 %d/%d" % [int(d[1]) - int(d[0]), int(d[1])])
					l.modulate = Color(1, 0.8, 0.45) if int(d[0]) * 4 >= int(d[1]) else Color(0.75, 1, 0.8)
					if te != null:
						ic.modulate = Color(1, 0.85, 0.55)
				else:
					l.modulate = Color(1, 1, 1)
			elif te == null:
				l.modulate = Color(1, 1, 1)
	lbl_inv_stats.text = "攻 %d-%d · 防 %d · 攻速 %d（%.0fms）· 力%d 敏%d 体%d 智%d" % [
		st.get("atk_min", 0), st.get("atk_max", 0), st.get("def", 0),
		st.get("as_rating", 0), float(st.get("atk_ms", 0)),
		st["str"], st["agi"], st["vit"], st["spi"]
	]


# ---------- P1 NPC 商店/强化/掉落 ----------

func _build_npc_panel() -> void:
	panel_npc = Control.new()
	panel_npc.position = Vector2(300, 84)
	panel_npc.visible = false
	layer.add_child(panel_npc)
	var bg := Panel.new() # C6：NPC 面板同族皮肤
	bg.add_theme_stylebox_override("panel", _sb9("panel9", 10))
	bg.size = Vector2(456, 380)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	panel_npc.add_child(bg)
	lbl_npc_title = Label.new()
	lbl_npc_title.position = Vector2(14, 7)
	lbl_npc_title.add_theme_font_size_override("font_size", 13)
	lbl_npc_title.add_theme_color_override("font_color", Color(0.91, 0.78, 0.44))
	lbl_npc_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	lbl_npc_title.add_theme_constant_override("outline_size", 3)
	panel_npc.add_child(lbl_npc_title)
	var dv := TextureRect.new()
	dv.texture = _tex("divider")
	dv.position = Vector2(14, 22)
	dv.size = Vector2(456 - 62, 6)
	dv.stretch_mode = TextureRect.STRETCH_SCALE
	panel_npc.add_child(dv)
	var close := TextureButton.new() # C6：NPC 面板关闭钮（与 Esc 同一份隐藏逻辑）
	close.texture_normal = _tex("close")
	close.texture_hover = _tex("close_h")
	close.ignore_texture_size = true
	close.stretch_mode = TextureButton.STRETCH_KEEP_CENTERED
	close.position = Vector2(456 - 30, 7)
	close.size = Vector2(18, 18)
	close.pressed.connect(func():
		npc_open = false
		panel_npc.visible = false)
	panel_npc.add_child(close)
	lbl_npc_tip = Label.new()
	lbl_npc_tip.position = Vector2(14, 30)
	lbl_npc_tip.add_theme_font_size_override("font_size", 11)
	lbl_npc_tip.modulate = Color(0.75, 0.95, 0.75)
	panel_npc.add_child(lbl_npc_tip)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(10, 48)
	scroll.size = Vector2(436, 322)
	panel_npc.add_child(scroll)
	box_npc_rows = VBoxContainer.new()
	box_npc_rows.size = Vector2(420, 0)
	scroll.add_child(box_npc_rows)


func _nearest_npc() -> int:
	var best := 0
	var bd := 1e18
	var me := Vector2(self_pos.x * TILE, -self_pos.y * TILE)
	for eid in views:
		var v: EntityView = views[eid]
		if v.kind != 3:
			continue
		var d: float = v.position.distance_to(me)
		if d <= 3.5 * TILE and d < bd:
			bd = d
			best = eid
	return best


# P2 传送口（kind=5）：与服务端 onJumpReq 同半径 3.5 格
func _nearest_portal() -> int:
	var best := 0
	var bd := 1e18
	var me := Vector2(self_pos.x * TILE, -self_pos.y * TILE)
	for eid in views:
		var v: EntityView = views[eid]
		if v.kind != 5:
			continue
		var d: float = v.position.distance_to(me)
		if d <= 3.5 * TILE and d < bd:
			bd = d
			best = eid
	return best


func _on_job_dialog(info: Dictionary) -> void:
	job_last = info
	if not npc_open or npc_mode != 4:
		return
	var state := int(info["state"])
	lbl_npc_tip.text = "%s（试炼 %d/%d）" % [info["text"], info["count"], info["goal"]]
	for ch in box_npc_rows.get_children():
		ch.queue_free()
	var stage := int(info["stage"])
	if state == 1:
		_mk_row("接受 %d 转试炼" % stage, func(): session.send_job_op(1, stage))
	elif state == 2:
		_mk_row("试炼进行中…点击查询进度", func(): session.send_job_op(3, stage))
	elif state == 3:
		_mk_row("交付试炼（扣转职费，晋升 %d 转）" % stage, func(): session.send_job_op(2, stage))


func _on_npc_menu(info: Dictionary) -> void:
	npc_mode = int(info["mode"])
	npc_eid = int(info.get("npc_eid", 0))
	npc_entries.clear()
	npc_expect = int(info["count"])
	npc_wing_mask = int(info.get("wing_mask", 0))
	npc_open = true
	panel_npc.visible = true
	if worldshot_n > 0 or shot_n > 0: # 取证：面板没画出来时，先证明"菜单帧到底有没有到"
		print("取证 npc_menu mode=", npc_mode, " count=", npc_expect, " mask=", npc_wing_mask)
	var titles := {1: "杂货商店", 2: "强化台 · 铁匠", 3: "技能书商", 4: "转职导师", 5: "羽翼匠 · 翅膀合成"}
	lbl_npc_title.text = "%s · 金币 %d" % [titles.get(npc_mode, "NPC"), st["gold"]]
	if npc_mode == 2:
		lbl_npc_tip.text = "+1~+9 宝石直敲 / +10 起混沌合成（服务端裁决）· 下方可修理耐久"
	elif npc_mode == 4:
		lbl_npc_tip.text = "转职条件核验中…"
		_rebuild_npc_rows()
		return
	elif npc_mode == 5:
		# 配方行由客户端表（items_data.gd 的 WINGS）渲染；开放位与裁决都在服务端。
		var open_n := 0
		for i in 8:
			if npc_wing_mask & (1 << i) != 0:
				open_n += 1
		lbl_npc_tip.text = "本图共 %d 代翅膀，当前赛季可合 %d 代（%s）。材料取背包格，先投装备再合。" % [
			npc_expect, open_n, _wing_open_list()]
		_rebuild_npc_rows()
		return
	else:
		lbl_npc_tip.text = "货架读取中…"
	_rebuild_npc_rows()


# 已开放代数的中文清单（面板副标题用，避免玩家对着灰行猜"是不是表坏了"）
func _wing_open_list() -> String:
	var cn := ["一", "二", "三", "四", "五", "六", "七", "八"]
	var out: Array[String] = []
	for i in 8:
		if npc_wing_mask & (1 << i) != 0:
			out.append(cn[i])
	return "、".join(out) if not out.is_empty() else "无"


func _on_shop_entry(info: Dictionary) -> void:
	if not npc_open:
		return
	npc_entries.append(info)
	if npc_entries.size() >= npc_expect and npc_mode != 2:
		lbl_npc_tip.text = "点击购买（单件）· 下方列出售出（半价）"
	_rebuild_npc_rows()


func _mk_row(text: String, cb: Callable, iid := 0) -> void:
	var btn := Button.new()
	btn.text = text
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.add_theme_font_size_override("font_size", 11)
	if iid > 0: # C11：物品行=图标卡片（真贴图打底，读不出图标的行退回纯文字）
		var t := _gear_icon_of(iid)
		if t != null:
			btn.icon = t
			btn.expand_icon = true
			btn.add_theme_constant_override("icon_max_width", 30)
			btn.custom_minimum_size = Vector2(0, 40)
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.pressed.connect(cb)
	box_npc_rows.add_child(btn)


func _rebuild_npc_rows() -> void:
	for ch in box_npc_rows.get_children():
		ch.queue_free()
	if npc_mode == 4:
		return # P2 转职行由 _on_job_dialog 填充
	if npc_mode == 2:
		# 强化区：背包内 1..7 槽装备 → enhance_op（含翅膀：翼级=强化等级，上限走 [wing_meta] 的 15）
		var found := false
		for slot in bag.keys():
			var bs: Dictionary = bag[slot]
			var it: Dictionary = ItemsData.ITEMS.get(int(bs["item_id"]), {})
			if int(it.get("slot", 0)) < 1 or int(it.get("slot", 0)) > 7:
				continue
			found = true
			var s := int(slot)
			var plus := int(bs.get("plus", 0))
			var cap := ItemsData.WING_META.wing_plus_cap if int(it.get("slot", 0)) == 7 else 15
			_mk_row("强化 %s +%d/%d（背包格 %d）" % [it.get("name", "?"), plus, cap, s],
				func(): session.send_enhance_op(npc_eid, s), int(bs["item_id"]))
		if not found:
			lbl_npc_tip.text = "背包没有可强化的装备（先在商店买一把武器）"
		_rebuild_repair_rows()
		return
	if npc_mode == 5:
		_rebuild_wing_rows()
		return
	# 商店/书商：买入区 + 卖出区
	for e in npc_entries:
		var it: Dictionary = ItemsData.ITEMS.get(int(e["item_id"]), {})
		var iid := int(e["item_id"])
		var price := int(e["price"])
		var tag: String = "技能书" if int(it.get("skill", 0)) > 0 else String(ItemsData.SLOT_NAMES.get(int(it.get("slot", 0)), "材料"))
		_mk_row("买 %s [%s] — %d 金" % [it.get("name", "?%d" % iid), tag, price],
			func(): session.send_shop_buy(iid, 1), iid)
	var sells: Array = []
	for slot in bag.keys():
		sells.append(int(slot))
	sells.sort()
	for s in sells:
		var bs: Dictionary = bag[s]
		var it2: Dictionary = ItemsData.ITEMS.get(int(bs["item_id"]), {})
		if int(it2.get("price", 0)) <= 0:
			continue
		var qty := maxi(1, int(bs.get("qty", 1)))
		var half: int = int(int(it2.get("price", 0)) / 2) * qty
		_mk_row("卖 %s +%d ×%d — 得 %d 金（格 %d）" % [it2.get("name", "?"), int(bs.get("plus", 0)),
			qty, half, s],
			func(): session.send_shop_sell(s), int(bs["item_id"]))
	if npc_entries.is_empty():
		lbl_npc_tip.text = "读取货架…"


func _on_enhance_result(info: Dictionary) -> void:
	var ev := int(info["event"])
	if npc_open:
		lbl_npc_tip.text = ("强化成功 → +%d！" % info["new_plus"]) if ev == 1 else (
			"强化失败…回落 +%d（装备保留）" % info["new_plus"] if ev == 2 else "强化未变")
	if views.has(self_eid):
		views[self_eid].show_text("强化 +%d" % info["new_plus"] if ev == 1 else "强化失败",
			Color(0.4, 1, 0.5) if ev == 1 else Color(1, 0.4, 0.3))


# ---------- P6 B6-3 耐久与修理 ----------

# dur 语义钉子：格子里的 dur = **已损耗点数**（0=完好），上限客户端用 ItemsData.dur_max 复现。
# 返回 [损耗, 上限, 是否归零]；上限 0 = 该件不参与耐久（材料/书）。
func _dur_state(bs: Dictionary) -> Array:
	var mx := ItemsData.dur_max(int(bs.get("item_id", 0)), int(bs.get("plus", 0)))
	if mx <= 0:
		return [0, 0, 0]
	var lost: int = mini(int(bs.get("dur", 0)), mx)
	return [lost, mx, 1 if lost >= mx else 0]


# 耐久提示串（拼在 _item_tip 尾部）。归零要说"属性失效"——玩家最容易把"面板突然变低"读成服务器吞属性。
func _dur_text(bs: Dictionary) -> String:
	var d := _dur_state(bs)
	if int(d[1]) <= 0:
		return ""
	if int(d[2]) == 1:
		return " · 耐久 0/%d（已损坏：该件属性失效，找铁匠修理）" % int(d[1])
	return " · 耐久 %d/%d" % [int(d[1]) - int(d[0]), int(d[1])]


# 铁匠（强化台 mode=2）修理区：只列**真有损耗**的件，已穿在前；价格用表预估，实收以 repair_result 为准。
func _rebuild_repair_rows() -> void:
	var worn: Array = []
	var packs: Array = []
	var total := 0
	# 已穿区只到槽 6：翅膀（7）没有耐久，铁匠那儿压根不该出现它（服务端 repair_op 同口径报"没有耐久"）
	for s in range(1, 7):
		var bs: Dictionary = equip.get(s, {})
		if bs.is_empty():
			continue
		var d := _dur_state(bs)
		if int(d[1]) <= 0 or int(d[0]) <= 0:
			continue
		var iid := int(bs["item_id"])
		var cost := ItemsData.repair_cost(iid, int(bs.get("plus", 0)), int(d[0]))
		worn.append([s, String(ItemsData.ITEMS.get(iid, {}).get("name", "?")), int(d[0]), int(d[1]), cost, int(d[2]), iid])
		total += cost
	for slot in bag.keys():
		var bs: Dictionary = bag[slot]
		var d := _dur_state(bs)
		if int(d[1]) <= 0 or int(d[0]) <= 0:
			continue
		var iid := int(bs["item_id"])
		var cost := ItemsData.repair_cost(iid, int(bs.get("plus", 0)), int(d[0]))
		packs.append([int(slot), String(ItemsData.ITEMS.get(iid, {}).get("name", "?")), int(d[0]), int(d[1]), cost, int(d[2]), iid])
		total += cost
	if worn.is_empty() and packs.is_empty():
		_mk_row("全身装备耐久良好（无需修理）", func(): pass)
		return
	var can := int(st.get("gold", 0)) >= total
	_mk_row("一键修理全身：%d 件 · 约 %d 金%s" % [worn.size() + packs.size(), total,
		"" if can else "（金币不足）"], func(): session.send_repair_op(npc_eid, 4))
	for r in worn:
		var s := int(r[0])
		_mk_row("修理 %s（已穿·%s）耐久 %d/%d · 约 %d 金%s" % [r[1], ItemsData.SLOT_NAMES.get(s, "?"),
			int(r[3]) - int(r[2]), int(r[3]), int(r[4]), " ←已损坏" if int(r[5]) == 1 else ""],
			func(): session.send_repair_op(npc_eid, 1, 1, s), int(r[6]))
	for r in packs:
		var sb := int(r[0])
		_mk_row("修理 %s（背包格 %d）耐久 %d/%d · 约 %d 金%s" % [r[1], sb,
			int(r[3]) - int(r[2]), int(r[3]), int(r[4]), " ←已损坏" if int(r[5]) == 1 else ""],
			func(): session.send_repair_op(npc_eid, 1, 0, sb), int(r[6]))


func _on_repair_result(info: Dictionary) -> void:
	var cnt := int(info["count"])
	if npc_open:
		lbl_npc_tip.text = "修理完成：%d 件 · 花费 %d 金 · 恢复 %d 点耐久" % [
			cnt, int(info["gold"]), int(info["restored"])]
		_rebuild_npc_rows() # 修完那几件不再需要修理，行要撤掉（否则连点会吃到 err36）
	if inv_open:
		_refresh_inv()
	_refresh_self_look()
	if views.has(self_eid):
		views[self_eid].show_text("修理 %d 件" % cnt if cnt > 0 else "无需修理",
			Color(0.5, 0.9, 1) if cnt > 0 else Color(1, 0.8, 0.4))


# ---------- P6 B6-5 翅膀合成（mode=5）----------
# 配方、概率曲线、材料文案全部来自 items_data.gd 的 WINGS（权威=enhance.toml，items2gd 转写；
# 对账锚 = server/internal/dataspec/wing_test.go）。本面板只回答两个问题：
# "我现在缺哪格" 和 "这点该点谁"。吞件与掷骰都在服务端（world/wing.go onMixOp），
# 所以这里的一切判断都只是**省一次往返**，不是资格判定——拒单文案一律以 error 帧为准。
func _rebuild_wing_rows() -> void:
	var open_n := 0
	for w in ItemsData.WINGS:
		var gen := int(w.get("gen", 0))
		if gen < 1 or gen > 8:
			continue
		if npc_wing_mask & (1 << (gen - 1)) == 0:
			_mk_row("第 %d 代 %s — 赛季 %d 才开（当前不可合）" % [gen, w.get("name", "?"), int(w.get("season", 1))],
				func(): pass)
			continue
		open_n += 1
		var lack := _wing_lack(w)
		# 两行而不是一行：面板宽 ~490px，配方全串（材料+概率+门槛+吸收）一行写不完会被裁掉尾巴
		#（B6-5 取证图第一版就是这样，"个百分点"那半句看不见）。
		_mk_row("配方 %s" % ItemsData.wing_mats_text(w), func(): pass)
		_mk_row("     %s" % ItemsData.wing_rate_text(w), func(): pass)
		if lack != "":
			_mk_row("  缺 %s（背包格里的件才算，已穿的先卸下）" % lack, func(): pass)
		var key := _wing_key_mat(w)
		var mats: Array = w.get("mats", [])
		if key < 0:
			_mk_row("  直接合成 %s（%d%%）" % [w.get("name", "?"), ItemsData.wing_rate(w, 0)],
				func(): session.send_mix_op(npc_eid, gen, 0), 8100 + gen if gen <= 3 else 0)
			continue
		var cells := _wing_key_cells(mats[key])
		if cells.is_empty():
			_mk_row("  没有达标关键件（%s）" % ItemsData.wing_mat_text(mats[key]), func(): pass)
			continue
		for c in cells:
			var s := int(c[0])
			var p := int(c[1])
			_mk_row("  用 格 %d（+%d）合 %s → %d%%" % [s, p, w.get("name", "?"), ItemsData.wing_rate(w, p)],
				func(): session.send_mix_op(npc_eid, gen, s), 8100 + gen if gen <= 3 else 0)
		_mk_row("  自动选最优关键件（服务端挑 +%d 那格）" % int(cells[0][1]),
			func(): session.send_mix_op(npc_eid, gen, 0), 8100 + gen if gen <= 3 else 0)
	if open_n == 0:
		_mk_row("本赛季没有开放的翅膀代数", func(): pass)


# 关键件（rate_plus 那条）下标；-1=固定率配方（3 代就是这么写的）
func _wing_key_mat(w: Dictionary) -> int:
	var mats: Array = w.get("mats", [])
	for i in mats.size():
		if int(mats[i].get("rate_plus", 0)) > 0:
			return i
	return -1


# 背包里满足这条谓词材料的格（[格号, plus]），按强化**从高到低**——
# 服务端对 rate_plus 件就是取最高那格，面板把同一格放第一行，两端读数才一致。
func _wing_key_cells(mt: Dictionary) -> Array:
	var lo := int(mt.get("need_slot", 0))
	if lo <= 0:
		return []
	var hi := int(mt.get("need_hi", lo))
	var np := int(mt.get("need_plus", 0))
	var out: Array = []
	for slot in bag.keys():
		var bs: Dictionary = bag[slot]
		var it: Dictionary = ItemsData.ITEMS.get(int(bs["item_id"]), {})
		var sl := int(it.get("slot", 0))
		if sl < lo or sl > hi:
			continue
		var ic := int(it.get("cls", 0))
		if int(mt.get("need_cls", 0)) > 0 and ic != 0 and ic != class_id:
			continue
		if int(bs.get("plus", 0)) < np:
			continue
		out.append([int(slot), int(bs.get("plus", 0))])
	out.sort_custom(func(a, b): return int(a[1]) > int(b[1]))
	return out


# 缺料串（够料返回空串）。谓词件按"格数"算，指名件按"总量"算——与服务端 mixPick 同口径。
func _wing_lack(w: Dictionary) -> String:
	var miss: Array[String] = []
	for mt in w.get("mats", []):
		var need := maxi(1, int(mt.get("n", 1)))
		var have := 0
		if int(mt.get("need_slot", 0)) > 0:
			have = _wing_key_cells(mt).size()
		else:
			have = _bag_count(int(mt.get("gem", mt.get("item", 0))))
		if have < need:
			miss.append("%s（%d/%d）" % [ItemsData.wing_mat_text(mt), have, need])
	return "、".join(miss)


func _bag_count(item_id: int) -> int:
	var n := 0
	if item_id <= 0:
		return 0
	for slot in bag.keys():
		var bs: Dictionary = bag[slot]
		if int(bs["item_id"]) == item_id:
			n += maxi(1, int(bs.get("qty", 1)))
	return n


# 合成回执：账单是服务端写好的（mix_result.text），客户端不二次拼文案。
func _on_mix_result(info: Dictionary) -> void:
	var ok := int(info["event"]) == 1
	var nm := String(ItemsData.ITEMS.get(int(info["item_id"]), {}).get("name", "?"))
	if npc_open and npc_mode == 5:
		lbl_npc_tip.text = String(info["text"])
		_rebuild_npc_rows() # 吞完料，缺料行与可选关键件格都变了，得重算
	_toast(String(info["text"]))
	if views.has(self_eid):
		views[self_eid].show_text(("获得 " + nm) if ok else "合成失败",
			Color(0.45, 1, 0.55) if ok else Color(1, 0.45, 0.3))
	if inv_open:
		_refresh_inv()
	_refresh_self_look() # 成功那件进背包后不改外观，但"卸下旧翼"这类联动仍要靠它对齐


func _alloc(axis: int) -> void:
	if int(st["free"]) > 0:
		session.send_stat_alloc(axis, 1)


# ---------- P3 聊天 / 组队 / 弹道与 AoE ----------

func _build_chat() -> void:
	chat_log = RichTextLabel.new()
	chat_log.position = Vector2(12, 268)
	chat_log.size = Vector2(430, 200)
	chat_log.add_theme_stylebox_override("background", _sb9("tip9", 6)) # C6：墨底金细线浮层框
	chat_log.scroll_following = true
	chat_log.add_theme_font_size_override("normal_font_size", 11)
	chat_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(chat_log)

	# P4 快捷词表行（随聊天输入显隐；[附近]/[世界] 通道钮 + CHAT_WORDS 连发）
	chat_words = HFlowContainer.new()
	chat_words.position = Vector2(12, 472)
	chat_words.size = Vector2(700, 24)
	chat_words.visible = false
	layer.add_child(chat_words)
	var chan_btn := Button.new()
	chan_btn.text = "频道:附近"
	chan_btn.add_theme_font_size_override("font_size", 10)
	chan_btn.pressed.connect(func():
		chat_channel = 2 if chat_channel == 1 else 1
		chan_btn.text = "频道:世界" if chat_channel == 2 else "频道:附近")
	chat_words.add_child(chan_btn)
	for w in UiData.CHAT_WORDS:
		var wb := Button.new()
		wb.text = String(w)
		wb.add_theme_font_size_override("font_size", 10)
		wb.pressed.connect(_send_word.bind(String(w)))
		chat_words.add_child(wb)

	chat_edit = LineEdit.new()
	chat_edit.position = Vector2(450, 506)
	chat_edit.size = Vector2(500, 26)
	chat_edit.placeholder_text = "聊天：直接输入走[频道钮]通道 · /w 世界 · /party [昵称] 创建/邀请 · /leave /query /accept /reject"
	chat_edit.visible = false
	chat_edit.text_submitted.connect(_on_chat_submit)
	layer.add_child(chat_edit)

	lbl_party = Label.new()
	lbl_party.position = Vector2(560, 46)
	lbl_party.size = Vector2(210, 160)
	lbl_party.add_theme_font_size_override("font_size", 11)
	lbl_party.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl_party.add_theme_constant_override("outline_size", 3)
	lbl_party.visible = false
	layer.add_child(lbl_party)


func _send_word(w: String) -> void:
	session.send_chat(chat_channel, w)
	chat_edit.grab_focus() # 保持聊天模式，可连发


# ---------- P4 六屏：面板构建 / 内容重建 / 本地配置 ----------

const UI_CFG_PATH := "user://reliquia_ui.json"
const CLASS_NAMES := {1: "战士", 2: "法师", 3: "弓手"}
const SHAPE_CN := {"point": "单体", "line": "弹道", "circle": "圆形", "cone": "扇形", "sector8": "八向"}


func _mk_panel(title: String, pos := Vector2(250, 70), sz := Vector2(460, 400)) -> Array:
	var p := Control.new()
	p.position = pos
	p.visible = false
	layer.add_child(p)
	var bg := Panel.new() # C6：MU 式厚石底+双金线+铆钉（panel9 九宫格）
	bg.add_theme_stylebox_override("panel", _sb9("panel9", 10))
	bg.size = sz
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	p.add_child(bg)
	var tl := Label.new()
	tl.text = title
	tl.position = Vector2(14, 7)
	tl.add_theme_font_size_override("font_size", 13)
	tl.add_theme_color_override("font_color", Color(0.91, 0.78, 0.44)) # 标题金
	tl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	tl.add_theme_constant_override("outline_size", 3)
	p.add_child(tl)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(12, 38)
	scroll.size = sz - Vector2(24, 50)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED # 宽度=面板宽，行内自动折行
	p.add_child(scroll)
	var box := VBoxContainer.new()
	box.size = Vector2(sz.x - 36, 0)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	# 金线/关闭钮排在 scroll 之后：既有 get_child(0/2) 取 bg/scroll 的调用点不串位，
	# 装饰又压在内容层之上。
	var dv := TextureRect.new() # 标题下金线（左右渐隐）
	dv.texture = _tex("divider")
	dv.position = Vector2(14, 26)
	dv.size = Vector2(sz.x - 62, 6)
	dv.stretch_mode = TextureRect.STRETCH_SCALE
	p.add_child(dv)
	var close := TextureButton.new() # 右上角 x：与 Esc/快捷键同一份隐藏逻辑
	close.texture_normal = _tex("close")
	close.texture_hover = _tex("close_h")
	close.ignore_texture_size = true
	close.stretch_mode = TextureButton.STRETCH_KEEP_CENTERED
	close.position = Vector2(sz.x - 30, 7)
	close.size = Vector2(18, 18)
	close.pressed.connect(func(): p.visible = false)
	p.add_child(close)
	return [p, box, tl]


# 参数是 Container 不是 VBoxContainer：设置段要把"试听"和两个分轨开关并到一行，
# 收窄成 VBox 就只能竖着排满整屏。
func _mk_row_in(box: Container, text: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.add_theme_font_size_override("font_size", 11)
	btn.pressed.connect(cb)
	box.add_child(btn)
	return btn


func _row_lbl(box: VBoxContainer, text: String, col := Color(0.85, 0.9, 0.8)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 11)
	l.modulate = col
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(l)
	return l


func _clear_box(box: VBoxContainer) -> void:
	for ch in box.get_children():
		ch.queue_free()


# P6 C0-5：面板里的输入框。on_change 收 text_changed（不是 text_submitted）——
# Enter 在 LineEdit 里默认是"提交"，我们要它能提交，也要玩家改到一半点旁边按钮时值是对的。
func _row_edit(box: VBoxContainer, ph: String, val: String, on_change: Callable, secret := true) -> LineEdit:
	var le := LineEdit.new()
	le.placeholder_text = ph
	le.text = val
	le.secret = secret
	le.add_theme_font_size_override("font_size", 11)
	le.custom_minimum_size = Vector2(0, 24)
	le.text_changed.connect(on_change)
	box.add_child(le)
	return le


# P6 C1-3：滑条行。数值直接写在名字后面而不是另起一行——面板窄，两行会被 VBox 拉开后
# 把下面的"试听"按钮挤出可视区（折叠段本来就靠滚动，滚不动就等于没这个设置）。
func _row_slider(box: VBoxContainer, nm: String, val: int, on_change: Callable) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	var t := Label.new()
	t.text = "%s %d%%" % [nm, val]
	t.custom_minimum_size = Vector2(132, 22)
	t.add_theme_font_size_override("font_size", 11)
	var sl := HSlider.new()
	sl.min_value = 0
	sl.max_value = 100
	sl.step = 5
	sl.value = val
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.custom_minimum_size = Vector2(180, 20)
	sl.value_changed.connect(func(v: float):
		t.text = "%s %d%%" % [nm, int(v)]
		on_change.call(int(v)))
	hb.add_child(t)
	hb.add_child(sl)
	box.add_child(hb)


# 一行里塞多个"当前值/候选"按钮（窗口模式、分辨率都用它），点谁选谁，选中那个加 ▶。
func _row_opts(box: VBoxContainer, nm: String, cur: String, opts: Array, on_pick: Callable) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	var t := Label.new()
	t.text = nm
	t.custom_minimum_size = Vector2(72, 22)
	t.add_theme_font_size_override("font_size", 11)
	hb.add_child(t)
	for o in opts:
		var b := Button.new()
		b.text = ("%s" % o) if String(o) != cur else ("▶%s" % o)
		b.add_theme_font_size_override("font_size", 11)
		b.custom_minimum_size = Vector2(0, 22)
		b.pressed.connect(func(): on_pick.call(String(o)))
		hb.add_child(b)
	box.add_child(hb)


func _build_panels() -> void:
	var r := _mk_panel("状态（F1/Esc 关）")
	panel_status = r[0]
	box_status_rows = r[1]
	r = _mk_panel("技能（F3）")
	panel_skill = r[0]
	box_skill_rows = r[1]
	r = _mk_panel("地图（M）")
	panel_map = r[0]
	box_map_rows = r[1]
	lbl_map_head = r[2]
	r = _mk_panel("系统设置（F6）", Vector2(250, 60), Vector2(460, 420))
	panel_sys = r[0]
	box_sys_rows = r[1]
	r = _mk_panel("挂机（F7）")
	panel_idle = r[0]
	box_idle_rows = r[1]
	# P6 C0-5：进场前认证失败的兜底入口。默认不显示，auth_failed 才弹；
	# 位置居中偏上，因为它出现时人还没进世界，下面那排 HUD 无意义。
	r = _mk_panel("登录（账号 + 口令）", Vector2(300, 140), Vector2(420, 300))
	panel_login = r[0]
	box_login_rows = r[1]


func _rebuild_status() -> void:
	_clear_box(box_status_rows)
	_row_lbl(box_status_rows, "%s · Lv%d · %d转 · EXP %d/%d" % [
		CLASS_NAMES.get(class_id, "?"), int(st["level"]), int(st.get("stage", 1)),
		int(st["exp"]), int(st["next_exp"])])
	_row_lbl(box_status_rows, "HP %d/%d · MP %d/%d · 金 %d" % [
		int(st["hp"]), int(st["hp_max"]), int(st["mp"]), int(st["mp_max"]), int(st["gold"])])
	_row_lbl(box_status_rows, "攻击 %d-%d · 防御 %d · 攻速 %d（%.0fms ≈ %.2f 次/秒）" % [
		int(st.get("atk_min", 0)), int(st.get("atk_max", 0)), int(st.get("def", 0)),
		int(st.get("as_rating", 0)), float(st.get("atk_ms", 0)),
		(1000.0 / float(st["atk_ms"])) if int(st.get("atk_ms", 0)) > 0 else 0.0])
	# P6 B6-5：伤害吸收来自翅膀（槽 7）。值取 char_info.absorb——服务端 recalc 后下发，
	# 客户端不自算：面板说的百分比和实际扣的那一刀必须同源，否则就是"面板骗人"。
	# 和 PK 行同样的规矩：0 不占行，白装玩家不该看见"吸收 0%"。
	if int(st.get("absorb", 0)) > 0:
		_row_lbl(box_status_rows, "伤害吸收 %d%%（翅膀·按翼级成长，受击时服务端扣）" % int(st["absorb"]),
			Color(0.55, 0.9, 1))
	_row_lbl(box_status_rows, "四维 力%d 敏%d 体%d 智%d · 可用点 %d" % [
		int(st["str"]), int(st["agi"]), int(st["vit"]), int(st["spi"]), int(st["free"])],
		Color(1, 0.9, 0.5))
	if int(st["free"]) > 0:
		var names := ["+力量", "+敏捷", "+体力", "+智力"]
		for ax in range(1, 5):
			_mk_row_in(box_status_rows, names[ax - 1] + "（或按 %s）" % ["Z", "X", "C", "V"][ax - 1],
				func():
					session.send_stat_alloc(ax, 1)
					_rebuild_status())
	_row_lbl(box_status_rows, "背包 %d/64 格 · 装备 %d 件（F2/I 打开）" % [bag.size(), equip.size()])
	# P6 B6：PK 值只在非零时占一行——白名玩家的面板不该多一条没人看得懂的"PK 0"。
	# 红/白判定取服务端的 pk_state 帧（阈值在 config [pk]，客户端不复制判据）。
	if int(st.get("pk", 0)) > 0:
		var red := bool(st.get("pk_red", false))
		_row_lbl(box_status_rows, "PK 值 %d · %s（红名死亡惩罚更重且可能爆装备）" % [
			int(st["pk"]), "红名" if red else "白名"],
			Color(1, 0.35, 0.3) if red else Color(0.9, 0.75, 0.5))
	# P6 B6-4：有增益才占行（上面那行"攻击 12-20"已经是含加成的实际值，
	# 这里只是说清"涨的几点是谁给的、还剩多久"，免得看着面板怀疑装备）。
	if not buff_data.is_empty():
		_row_lbl(box_status_rows, "—— 临时加成（服务端裁决，跳图保留；到期自动回落）——", Color(0.6, 0.85, 1))
		for ln in _buff_lines().split("\n"):
			if String(ln).strip_edges() == "":
				continue
			_row_lbl(box_status_rows, "  " + String(ln), Color(0.78, 1, 0.85))


func _rebuild_skill() -> void:
	_clear_box(box_skill_rows)
	_row_lbl(box_skill_rows, "点击已学技能=对当前目标施放（未学=读技能书，灰显）")
	var sk: Array = UiData.SKILLS.get(class_id, [])
	var now := Time.get_ticks_msec()
	for s in sk:
		var slot := int(s["slot"])
		var learned := int(st.get("skills", 1)) & (1 << (slot - 1)) != 0
		# P6 B6-2：cd/delay 由 uidata2gd 从 classes.toml 转过来；"还剩"看服务端 skill_cd 帧的真值。
		var left := 0
		if slot >= 1 and slot <= 6:
			left = int(skill_cd_until[slot - 1]) - now
		var cd_txt := "CD %.1fs" % (float(int(s.get("cd", 0))) / 1000.0)
		if left > 0:
			cd_txt += "（还剩 %.1fs）" % (float(left) / 1000.0)
		var b := _mk_row_in(box_skill_rows, "%d %s · ×%d%% · %d段 · MP%d · %s · %s · 硬直%.2fs %s" % [
			slot, String(s["name"]), int(round(float(s["mult"]) * 100.0)), int(s["hits"]),
			int(s["mp"]), String(SHAPE_CN.get(String(s["shape"]), String(s["shape"]))),
			cd_txt, float(int(s.get("delay", 0))) / 1000.0,
			"" if learned else "（未学）"],
			func(): _cast(slot))
		b.disabled = not learned
		if learned:
			b.modulate = Color(0.9, 1, 0.9) if left <= 0 else Color(0.6, 0.6, 0.65)


func _rebuild_map() -> void:
	_clear_box(box_map_rows)
	var m: Dictionary = UiData.MAPS.get(cur_map_id, {})
	var mkey := String(m.get("key", ""))
	lbl_map_head.text = "地图（M） — %s" % String(m.get("name", "未知图"))
	_row_lbl(box_map_rows, "本图 %s · %s · %dx%d · 安全区=%s" % [
		mkey, String(m.get("biome", "?")), int(m.get("w", 256)), int(m.get("h", 256)),
		"是" if int(m.get("safe", 0)) == 1 else "否"])
	_row_lbl(box_map_rows, "—— 本图传送口（走近青色光环门按 E 出发）——", Color(0.6, 0.85, 1))
	var found := false
	for p in UiData.PORTALS:
		if String(p["map"]) != mkey:
			continue
		found = true
		var lvl := int(p["level"])
		var ok := int(st["level"]) >= lvl
		var to: Dictionary = {}
		for q in UiData.MAPS.values():
			if String(q["key"]) == String(p["to"]):
				to = q
				break
		var b := _mk_row_in(box_map_rows, "→ %s%s" % [String(p["name"]),
			"" if ok else "（需 Lv%d，当前 Lv%d）" % [lvl, int(st["level"])]], func(): pass)
		b.disabled = true
		b.tooltip_text = String(to.get("name", String(p["to"])))
	if not found:
		_row_lbl(box_map_rows, "（本图无传送口）")
	_row_lbl(box_map_rows, "图例：绿点=你 · 红=怪 · 金=掉落 · 青=传送口 · 右上雷达常驻（F6 可关）")


# P6 C0-1：传输行的配色要能一眼看出"到底校没校验"。
# 绿=加密且验过证书；灰=明文（本机开发/固件口）；黄=只加密没验或握手中；红=验不过/已停手。
func tls_state_color(s: String) -> Color:
	if s == "ok":
		return Color(0.55, 0.85, 0.6)
	if s == "":
		return Color(0.7, 0.75, 0.7)
	if s == "unsafe" or s == "handshake":
		return Color(0.95, 0.85, 0.5)
	return Color(0.95, 0.6, 0.5)


func _rebuild_sys() -> void:
	_clear_box(box_sys_rows)
	_mk_row_in(box_sys_rows, ("✓ " if cfg["floaters"] else "× ") + "伤害飘字",
		func():
			cfg["floaters"] = not cfg["floaters"]
			EntityView.floaters_on = bool(cfg["floaters"])
			_save_cfg()
			_rebuild_sys())
	_mk_row_in(box_sys_rows, ("✓ " if cfg["names"] else "× ") + "实体名牌",
		func():
			cfg["names"] = not cfg["names"]
			EntityView.show_names = bool(cfg["names"])
			for eid in views:
				views[eid].refresh_name()
			_save_cfg()
			_rebuild_sys())
	_mk_row_in(box_sys_rows, ("✓ " if cfg["minimap"] else "× ") + "右上雷达小地图",
		func():
			cfg["minimap"] = not cfg["minimap"]
			minimap.visible = bool(cfg["minimap"])
			_save_cfg()
			_rebuild_sys())
	# ---------- P6 C1-3 设置：音量 / 窗口 / 键位重绑 ----------
	# 折叠段而不是常驻：F6 已经有账号自助与传输状态两块，全展开会滚到看不见"版本"那几行，
	# 而那几行才是报障截图里最需要的。判据"可改且落盘"靠 set_open 打开后那一段完成。
	_mk_row_in(box_sys_rows, ("▼ " if set_open else "▶ ") + "设置（音量 / 窗口 / 键位）", func():
		set_open = not set_open
		_rebuild_sys())
	if set_open:
		_row_slider(box_sys_rows, "总音量", int(cfg["vol_master"]), func(v: int):
			cfg["vol_master"] = v
			_apply_audio()
			_save_cfg())
		_row_slider(box_sys_rows, "音乐", int(cfg["vol_music"]), func(v: int):
			cfg["vol_music"] = v
			_apply_audio()
			_save_cfg())
		_row_slider(box_sys_rows, "音效", int(cfg["vol_sfx"]), func(v: int):
			cfg["vol_sfx"] = v
			_apply_audio()
			_save_cfg())
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 4)
		_mk_row_in(hb, ("✓ " if cfg["music_on"] else "× ") + "放音乐", func():
			cfg["music_on"] = not cfg["music_on"]
			_apply_audio()
			if not bool(cfg["music_on"]):
				if _bgm_player != null:
					_bgm_player.stop()
			elif _bgm_path != "" and _bgm_player != null and _bgm_player.stream != null:
				_bgm_player.play()
			_save_cfg()
			_rebuild_sys())
		_mk_row_in(hb, ("✓ " if cfg["sfx_on"] else "× ") + "放音效", func():
			cfg["sfx_on"] = not cfg["sfx_on"]
			_apply_audio()
			_save_cfg()
			_rebuild_sys())
		var ap := _audio_present()
		_mk_row_in(hb, "试听", func():
			# 素材在包里就放真音效（顺带验证 res:// 的音频资源真被打进导出包），
			# 不在才退回合成正弦——两条路都走 SFX/Music 总线，音量滑条的效果都测得到。
			if bool(ap["bgm"]):
				_play_bgm(BGM_MAIN)
			else:
				_beep(880.0, 0.30, "Music")
			_sfx("hit", -4.0, 0)
			if int(ap["sfx"]) == 0:
				_beep(660.0, 0.22, "SFX"))
		box_sys_rows.add_child(hb)
		if not bool(ap["bgm"]) or int(ap["sfx"]) < int(ap["sfx_total"]):
			_row_lbl(box_sys_rows, "包内素材不全：BGM %s，音效 %d/%d（缺失的那几样静默跳过，不放占位音）。" % [
				"在" if bool(ap["bgm"]) else "缺", int(ap["sfx"]), int(ap["sfx_total"])],
				Color(0.62, 0.66, 0.6))
		else:
			_row_lbl(box_sys_rows, "音频素材齐：1 段循环 BGM（18.5s）+ %d 条音效，都由 tools/godot/mkaudio.mjs 合成，重跑即复现。" % int(ap["sfx"]),
				Color(0.56, 0.72, 0.56))
		if _bus["music"] < 0 or _bus["sfx"] < 0:
			_row_lbl(box_sys_rows, "音频总线缺 Music/SFX（bus_layout.tres 没加载？）：现在只能调总音量。",
				Color(0.9, 0.6, 0.5))
		_row_opts(box_sys_rows, "窗口", String(cfg["win_mode"]),
			["default", "windowed", "maximized", "fullscreen"], func(o: String):
				cfg["win_mode"] = o
				_apply_window()
				_save_cfg()
				_rebuild_sys())
		_row_opts(box_sys_rows, "分辨率", String(cfg["win_size"]),
			["default", "1280x720", "1600x900", "1920x1080"], func(o: String):
				cfg["win_size"] = o
				_apply_window()
				_save_cfg()
				_rebuild_sys())
		_row_lbl(box_sys_rows, "窗口设置只在选过之后才生效（default = 不动你手动拖好的尺寸）；全屏下如果画面变黑，Alt+Tab 切回来再改。",
			Color(0.62, 0.66, 0.6))
		_mk_row_in(box_sys_rows, ("▼ " if keys_open else "▶ ") + "按键重绑（%d 个动作）" % KEYMAP_DEFAULT.size(), func():
			keys_open = not keys_open
			_rebuild_sys())
		if keys_open:
			for act in KEYMAP_DEFAULT:
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 4)
				var lb := Label.new()
				lb.text = "%s" % KEY_LABEL[act]
				lb.custom_minimum_size = Vector2(118, 22)
				lb.add_theme_font_size_override("font_size", 11)
				row.add_child(lb)
				var cur := _key_name(_key(act))
				var bound := int(KEYMAP_DEFAULT[act]) != _key(act)
				_mk_row_in(row, ("改绑 → " if rebind_act == act else "当前 %s%s" % [
					cur, "（已改）" if bound else ""]), func():
						rebind_act = "" if rebind_act == act else String(act)
						rebind_note = "按下要绑的键（Esc 取消）" if rebind_act != "" else ""
						_rebuild_sys())
				box_sys_rows.add_child(row)
			_mk_row_in(box_sys_rows, "恢复默认键位", func(): _reset_keys())
			if rebind_note != "":
				_row_lbl(box_sys_rows, rebind_note, Color(0.95, 0.85, 0.5))
		_row_lbl(box_sys_rows, "设置存 %s（本机、不含账号口令）" % UI_CFG_PATH, Color(0.62, 0.66, 0.6))
	# ---------- P6 C0-5 账号自助：改口令 / 注销 ----------
	# 判据是"没有我们插手，用户能改口令并重新登录"，所以这一屏必须存在且能看懂；
	# 但它不是正式登录屏（那在 C1-1），这里只解决"已经在玩的人改密码/销号"。
	_row_lbl(box_sys_rows, "账号：%s · %s" % [session.cred, auth_state_txt], Color(0.75, 0.8, 0.6))
	_mk_row_in(box_sys_rows, ("▼ " if acct_open else "▶ ") + "账号自助（改口令 / 注销）", func():
		acct_open = not acct_open
		acct_arm = false
		_rebuild_sys())
	if acct_open:
		if auth_mode == 0:
			_row_lbl(box_sys_rows, "服务端未开账号表（开发模式）：改口令/注销都会被拒，登录面板也不会弹。",
				Color(0.85, 0.7, 0.5))
		_row_edit(box_sys_rows, "旧口令", acct_old, func(t: String): acct_old = t)
		_row_edit(box_sys_rows, "新口令（服务端要求 ≥6 位，且不能与旧口令相同）", acct_new,
			func(t: String): acct_new = t)
		_mk_row_in(box_sys_rows, "提交改口令", func():
			if acct_new.strip_edges().length() < 6:
				acct_note_txt = "新口令太短（至少 6 位），这次没有发送"
				_rebuild_sys()
				return
			session.send_passwd(acct_old, acct_new)
			acct_note_txt = "已提交，等待服务端回执（account_state）…"
			_rebuild_sys())
		_row_lbl(box_sys_rows, "注销不可撤销：口令 + 原样打一遍账号名（%s）才会执行，成功后角色存档删除并断连。" % session.cred,
			Color(0.9, 0.62, 0.5))
		_row_edit(box_sys_rows, "账号口令", acct_pass, func(t: String): acct_pass = t)
		_row_edit(box_sys_rows, "确认串 = 账号名", acct_word, func(t: String): acct_word = t, false)
		var close_txt := "再点一次：真的要注销 %s" % session.cred if acct_arm else "注销账号（不可撤销）"
		_mk_row_in(box_sys_rows, close_txt, func():
			if not acct_arm:
				acct_arm = true
				acct_note_txt = "已武装：再点一次才会发送（这一步会删存档）"
				_rebuild_sys()
				return
			if acct_word.strip_edges().to_lower() != session.cred.to_lower():
				acct_arm = false
				acct_note_txt = "确认串和账号名不一致，没有发送"
				_rebuild_sys()
				return
			session.send_close_account(acct_pass, acct_word)
			acct_arm = false
			acct_pass = ""
			_rebuild_sys())
		_mk_row_in(box_sys_rows, "打开登录面板（手输账号口令）", func(): _open_login(""))
		_mk_row_in(box_sys_rows, "重读《玩家须知与用户协议》", func(): _open_notice())
		if acct_note_txt != "":
			_row_lbl(box_sys_rows, acct_note_txt, Color(0.95, 0.85, 0.5))
	_mk_row_in(box_sys_rows, "断开并立即重连", func():
		session.auto_reconnect = true # P6 B1：被顶号后手动重连＝主动把对面踢下去
		session.reconnect_now())
	_mk_row_in(box_sys_rows, "退出游戏", func(): get_tree().quit())
	_row_lbl(box_sys_rows, "服务器 %s:%d · RTT %dms · 实体 %d · tick %d" % [
		host, tls_port if use_tls and tls_port > 0 else port, rtt, views.size(), last_tick])
	# P6 C0-1：传输状态必须说人话且不能含糊——"已加密"和"已加密并校验"是两回事
	var tls_txt := session._tls_state_text()
	_row_lbl(box_sys_rows, "传输：%s" % tls_txt, tls_state_color(session.tls_state))
	# P6 C0-2：服务器公告的对外地址（welcome.srv_addr）。和实际连的不一致是常态
	# （内网口、反代、NAT），所以只陈述事实、不判错；但它让"这人连的到底是哪台"在报障截图里一眼可见。
	if session.srv_addr != "":
		var dialed := "%s:%d" % [host, tls_port if use_tls and tls_port > 0 else port]
		var same := session.srv_addr == dialed
		_row_lbl(box_sys_rows, "对外公告：%s%s" % [
			session.srv_addr, "" if same else "（与你连的 %s 不同：内网/反代属正常）" % dialed],
			Color(0.7, 0.75, 0.7) if same else Color(0.9, 0.8, 0.45))
	_row_lbl(box_sys_rows, "版本：服 %s / 客 %s / proto %d" % [srv_build_lbl, BI.CLIENT_VER, MSG.PROTO_VER],
		Color(0.7, 0.75, 0.7))
	_row_lbl(box_sys_rows, "dataspec digest=%s · 存档 token: %s" % [spec_digest, session.TOKEN_PATH],
		Color(0.7, 0.75, 0.7))
	# P6 B5：包内自证——换包即变的资源指纹 + 烘焙摘要（"未烘焙"=仓库里跑的 dev 包）
	_row_lbl(box_sys_rows, "资源：服 %s / 客 %s · 烘焙 digest %s" % [
		session.srv_asset if session.srv_asset != "" else "未声明",
		BI.ASSET_VER if BI.ASSET_VER != "" else "未烘焙",
		BI.SPEC_DIGEST if BI.SPEC_DIGEST != "" else "未烘焙"],
		Color(0.7, 0.75, 0.7))
	# P6 C0-4：更新闭环的可见面——查过没有、结论是什么、点哪儿能下。
	# 状态色分开：有新版=橙、已最新=绿、查不了=红灰，报障截图里一眼能分清"没查"和"查了失败"。
	var up_state := String(_upd.get("state", ""))
	var up_col := Color(0.6, 0.6, 0.55)
	if up_state == "update" or up_state == "behind":
		up_col = Color(0.95, 0.7, 0.35)
	elif up_state == "current":
		up_col = Color(0.55, 0.85, 0.6)
	elif up_state == "failed" or up_state == "empty":
		up_col = Color(0.85, 0.6, 0.55)
	_row_lbl(box_sys_rows, "更新：%s" % String(_upd.get("note", "未检查（进图时自动查一次）")), up_col)
	var up_sha := UPD.sha_hint(_upd.get("files", []))
	if up_sha != "" and up_state != "current":
		_row_lbl(box_sys_rows, "包指纹：%s" % up_sha, Color(0.62, 0.66, 0.6))
	_mk_row_in(box_sys_rows, "检查更新", func(): _check_update(true))
	if String(_upd.get("dl", "")) != "" or String(_upd.get("url", "")) != "" or _update_base() != "":
		_mk_row_in(box_sys_rows, "打开下载页%s" % ("（新版 %s）" % _upd.get("latest", "") if up_state == "update" or up_state == "behind" else ""),
			func(): _open_download_page())
	_row_lbl(box_sys_rows, "固定键：F1 状态 · F2 背包 · F3 技能 · F6 系统 · F7 挂机 · Esc 关面板（这五个允许改绑就等于允许把自己关在里面）",
		Color(0.7, 0.75, 0.7))


# ---------- P6 C0-5 登录面板（进场前认证失败的兜底） ----------

# 最小形态，不是正式登录屏（那在 C1-1）：账号名 + 口令 + 登录/注册/关闭。
# 出现条件只有一个——auth_failed（err28 且本机自愈额度用完）。开发模式不弹，见 _on_auth_failed。
func _rebuild_login() -> void:
	if box_login_rows == null:
		return
	_clear_box(box_login_rows)
	_row_lbl(box_login_rows,
		login_note if login_note != "" else "本机保存的凭证在这台服务端上认不出来。",
		Color(0.95, 0.75, 0.5))
	_row_lbl(box_login_rows, "口令存在这台机器的 %s 里；换设备/重装后需要手输一次原来那个。" % session.TOKEN_PATH,
		Color(0.7, 0.75, 0.7))
	_row_edit(box_login_rows, "账号名", login_name, func(t: String): login_name = t, false)
	var pw := _row_edit(box_login_rows, "口令", login_pass, func(t: String): login_pass = t)
	_row_edit(box_login_rows, "邀请码(注册用)", login_invite, func(t: String): login_invite = t)
	_mk_row_in(box_login_rows, "登录并进入世界", func(): _login_submit(false))
	_mk_row_in(box_login_rows, "用这个名字注册新账号", func(): _login_submit(true))
	_mk_row_in(box_login_rows, "关闭（F6 系统屏可再打开）", func(): _close_login())
	pw.text_submitted.connect(func(_t: String): _login_submit(false))
	pw.grab_focus() # 光标落在口令框：出错时人最想改的就是这一格


# P6 C4 合规判据"客户端首屏可看"：首屏那一刻还没连服，文本烘焙在 notice_text.gd（真源是
# 仓库根 txt，随 zip 同发一份）。首屏行与 F6 行同入口；面板只建一次，z 抬最高防被首屏整屏面板盖住。
func _open_notice() -> void:
	if panel_notice == null:
		var r := _mk_panel("玩家须知与用户协议、隐私声明 · 玩前读一遍", Vector2(170, 40), Vector2(620, 470))
		panel_notice = r[0]
		var lb := Label.new()
		lb.text = NOTICE.TEXT
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.size = Vector2(584, 0)
		lb.add_theme_font_size_override("font_size", 12)
		lb.add_theme_color_override("font_color", Color(0.88, 0.92, 0.86))
		r[1].add_child(lb)
		_mk_row_in(r[1], "收起（首屏 / F6 随时可再打开）", func(): _close_notice())
		panel_notice.z_index = 60
	panel_notice.visible = true


func _close_notice() -> void:
	if panel_notice != null:
		panel_notice.visible = false


# P6 C4：服务器列表"要有状态"——玩家不知道该连哪个时，列表不能只给地址。/healthz 的 JSON 分支
# 已带 online/conns/max_conns/maint 四语义（回环免鉴权；公网运维口带口令=探不动，照实说），
# 所以服务端零改动。延迟=这次 HTTP 往返毫秒；首屏打开时**逐行**探，换行只换显示不重探。
func _probe_srv() -> void:
	_hz_at = Time.get_ticks_msec()
	for i in srv_list.size():
		var req := HTTPRequest.new()
		req.timeout = 2.0
		add_child(req)
		var s: Dictionary = srv_list[i]
		var base := String(s.get("http", ""))
		if base == "":
			base = "http://%s:%d" % [String(s.get("host", "127.0.0.1")), int(s.get("port", 7777)) + 1]
		srv_status[i] = "探活中…"
		var idx := i
		req.request_completed.connect(func(r: int, c: int, h: PackedStringArray, b: PackedByteArray):
			_on_hz_done(idx, r, c, b)
			req.queue_free())
		if req.request(base + "/healthz?format=json") != OK:
			srv_status[i] = "够不着（健康口拒绝连接）"


func _on_hz_done(idx: int, result: int, code: int, body: PackedByteArray) -> void:
	var ms := Time.get_ticks_msec() - _hz_at
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		var word := "无回应 err%d" % result
		match result: # Godot 4.4 HTTPRequest.Result：2=连不上 3=解析不了 5=TLS 握手失败 13=超时
			2: word = "拒绝连接"
			3: word = "域名解析不了"
			5: word = "TLS 握手失败"
			13: word = "等 2 秒无回应"
		srv_status[idx] = "健康口带口令，客户端探不了（服主把运维口设回回环或给这行配 http 字段）" if code == 401 \
			else "够不着（健康口%s）" % word
	else:
		var d: Dictionary = JSON.parse_string(body.get_string_from_utf8())
		if d == null or not d.has("online"):
			srv_status[idx] = "健康口回应读不懂（不是 reliquia 的 /healthz）"
		elif int(d.get("maint_seconds_left", 0)) > 0:
			srv_status[idx] = "维护中·剩 %ds（现在进场会吃倒计时横幅）" % int(d.get("maint_seconds_left", 0))
		elif int(d.get("max_conns", 0)) > 0 and int(d.get("conns", 0)) >= int(d.get("max_conns", 0)):
			srv_status[idx] = "满员 %d/%d·稍后再试" % [int(d.get("conns", 0)), int(d.get("max_conns", 0))]
		else:
			srv_status[idx] = "在线 %d 人·延迟约 %dms" % [int(d.get("online", 0)), ms]
	if launch_on:
		_rebuild_launch()


func _open_login(note: String) -> void:
	if note != "":
		login_note = note
	if login_name == "":
		login_name = session.cred
	login_open = true
	panel_login.visible = true
	_rebuild_login()


func _login_submit(register_it: bool) -> void:
	var nm := login_name.strip_edges()
	if nm == "" or login_pass == "":
		login_note = "账号名和口令都得填"
		_rebuild_login()
		return
	char_name = nm # B1 口径：cred 与角色名同源，改名等于换账号，状态行/F1 要跟着走
	session.auth_invite = login_invite  # P6 C4：注册走白名单时随 register 帧带上
	session.login_with(nm, login_pass, register_it)
	_on_status("已提交%s，等待服务端回执…" % ("注册" if register_it else "登录"))


# ---------- P6 C1-1 登录屏（首屏：选服 + 账号 + 职业） ----------

const SERVERS_PATH := "user://servers.json"

# 首屏不是"六屏"之一：它要在**没有世界**的时候盖住整个视口。这时 HUD 后面是空的清屏色，
# 露出来会被读成"程序停在报错画面"，所以配一层不透明底（launch_dim），与 panel_launch 同开同关。
func _build_launch() -> void:
	_load_servers()
	launch_dim = ColorRect.new()
	launch_dim.color = Color(0.02, 0.03, 0.02, 1.0)
	launch_dim.size = get_viewport_rect().size
	launch_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	launch_dim.visible = false
	layer.add_child(launch_dim)
	var r := _mk_panel("遗迹传说 · 开始", Vector2(310, 40), Vector2(560, 600))
	panel_launch = r[0]
	box_launch_rows = r[1]


func _launch_show(v: bool) -> void:
	if launch_dim != null:
		launch_dim.visible = v
	panel_launch.visible = v

# 内置兜底：仓库里跑开发时那台。玩家加了别的服之后这条排最后（列表按加入顺序，索引 0 优先）。
func _default_servers() -> Array:
	return [{"name": "本机开发服", "host": "127.0.0.1", "port": 7777, "tls": false, "ca": ""}]


func _load_servers() -> void:
	srv_list = []
	if FileAccess.file_exists(SERVERS_PATH):
		var f := FileAccess.open(SERVERS_PATH, FileAccess.READ)
		var data = JSON.parse_string(f.get_as_text()) if f != null else null
		if typeof(data) == TYPE_ARRAY:
			for e in data:
				if typeof(e) == TYPE_DICTIONARY and String(e.get("host", "")) != "":
					srv_list.append({
						"name": String(e.get("name", "未命名")),
						"host": String(e["host"]),
						"port": int(e.get("port", 7777)),
						"tls": bool(e.get("tls", false)),
						"ca": String(e.get("ca", "")),
					})
	for d in _default_servers():
		var dup := false
		for s in srv_list:
			if s["host"] == d["host"] and int(s["port"]) == int(d["port"]):
				dup = true
				break
		if not dup:
			srv_list.append(d)
	for a in _srv_add: # --srvadd 取证行：_parse_args 早于 _build_launch→_load_servers，暂存到这里补挂
		srv_list.append(a)
	if srv_pick >= srv_list.size():
		srv_pick = 0


func _save_servers() -> void:
	var f := FileAccess.open(SERVERS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(srv_list, "  "))


# 什么时候**不**弹屏，三条都是硬要求：
# ① 命令行给过身份/网络参数（CI、robot 取证、老用户的快捷方式）；② 无头（没得点，弹了就是连不上）；
# ③ 本机对默认服已存过凭证（老玩家双击即进，这是 B1 免密登录的全部意义）。
func _launch_should_show() -> bool:
	if force_screen:
		return true
	if force_connect or _args_gave_net:
		return false
	if DisplayServer.get_name() == "headless":
		return false
	return not session.saved_identity(host, port, char_name)


func _open_launch() -> void:
	launch_on = true
	launch_name = char_name if char_name != "" else _suggest_name()
	launch_pass = auth_pass_cmd
	launch_class = class_id if class_id in CLASS_NAMES else 1
	var s: Dictionary = srv_list[srv_pick]
	launch_tls = bool(s.get("tls", false))
	launch_ca = String(s.get("ca", ""))
	_probe_srv() # P6 C4：每次回/开首屏逐行重探（状态会过期，宁可花一次往返也不误导人）
	# 老号别再喊"第一次玩"：同一屏里绿字说"会免密登录"、黄字说"第一次玩点快速开始"，
	# 玩家只会怀疑自己是不是选错了号。两句留一句。
	if session.saved_identity(String(s.get("host", "")), int(s.get("port", 0)), launch_name):
		launch_note = ""
	else:
		launch_note = "第一次玩？直接点「快速开始」，名字和口令我们替你生成，进去再改。"
	_launch_show(true)
	_rebuild_launch()


# 随机名：两个音节 + 3 位数，避开"Player/Player1"这种一眼撞名的默认值（撞名会吃 err 并让人以为坏了）。
func _suggest_name() -> String:
	var pre := ["艾尔", "赛琳", "洛萨", "温娜", "卡德", "薇拉", "索林", "米拉"]
	var suf := ["风", "星", "刃", "歌", "辉", "影", "语", "冠"]
	var c := Crypto.new()
	var b := c.generate_random_bytes(4).hex_encode()
	var i1 := int(b.substr(0, 2).to_int()) % pre.size()
	var i2 := int(b.substr(2, 2).to_int()) % suf.size()
	return "%s%s%d" % [pre[i1], suf[i2], 100 + (int(b) % 900)]


func _rebuild_launch() -> void:
	if box_launch_rows == null:
		return
	_clear_box(box_launch_rows)
	_row_lbl(box_launch_rows, "遗迹传说 · Reliquia　客 %s / proto %d" % [BI.CLIENT_VER, MSG.PROTO_VER],
		Color(0.72, 0.8, 0.62))
	_row_lbl(box_launch_rows, "选择世界", Color(0.85, 0.9, 0.8))
	for i in srv_list.size():
		var s: Dictionary = srv_list[i]
		var mark := "▶ " if i == srv_pick else "   "
		var proto := "TLS" if bool(s.get("tls", false)) else "明文"
		_mk_row_in(box_launch_rows, "%s%s · %s:%d · %s" % [mark, s.get("name", "?"), s.get("host", "?"),
			int(s.get("port", 0)), proto], func():
			srv_pick = i
			var cur: Dictionary = srv_list[i]
			launch_tls = bool(cur.get("tls", false))
			launch_ca = String(cur.get("ca", ""))
			_rebuild_launch())
	_mk_row_in(box_launch_rows, "＋ 添加 / 编辑服务器", func():
		_editing_srv = not _editing_srv
		_rebuild_launch())
	if _editing_srv:
		var cur: Dictionary = srv_list[srv_pick]
		_row_edit(box_launch_rows, "显示名", String(cur.get("name", "")), func(t: String):
			srv_list[srv_pick]["name"] = t, false)
		_row_edit(box_launch_rows, "地址（域名或 IP）", String(cur.get("host", "")), func(t: String):
			srv_list[srv_pick]["host"] = t, false)
		_row_edit(box_launch_rows, "端口", str(int(cur.get("port", 7777))), func(t: String):
			srv_list[srv_pick]["port"] = maxi(1, t.to_int()), false)
		_mk_row_in(box_launch_rows, ("✓ " if launch_tls else "○ ") + "加密连接（TLS）", func():
			launch_tls = not launch_tls
			srv_list[srv_pick]["tls"] = launch_tls
			_rebuild_launch())
		_row_edit(box_launch_rows, "自签 CA 路径（留空=用系统信任库；公网证书留空即可）", launch_ca,
			func(t: String):
				launch_ca = t
				srv_list[srv_pick]["ca"] = t, false)
		_mk_row_in(box_launch_rows, "保存这行", func():
			_save_servers()
			_editing_srv = false
			launch_note = "已保存到本机列表（%s）" % SERVERS_PATH
			_rebuild_launch())
	if srv_status.has(srv_pick):
		_row_lbl(box_launch_rows, "服务器状态：%s" % srv_status[srv_pick], Color(0.6, 0.85, 0.65))
	_row_lbl(box_launch_rows, "你的账号", Color(0.85, 0.9, 0.8))
	_row_edit(box_launch_rows, "账号名（2~16 位，字母/数字/_-. 或中文）", launch_name,
		func(t: String): launch_name = t, false)
	_row_edit(box_launch_rows, "口令（留空=本机生成并记住，换设备要这个口令）", launch_pass,
		func(t: String): launch_pass = t)
	_row_edit(box_launch_rows, "邀请码（白名单服注册必填，没开留空）", login_invite,
		func(t: String): login_invite = t)
	var cls_txt := ""
	for k in [1, 2, 3]:
		cls_txt += ("%s%d %s " % ["▶" if launch_class == k else "　", k, CLASS_NAMES[k]])
	_mk_row_in(box_launch_rows, "职业（点一下换）：" + cls_txt, func():
		launch_class = launch_class % 3 + 1
		_rebuild_launch())
	# 老号提示要说清楚"这次是免密进去的"，否则玩家改了名字却发现进了别人的号会一头雾水
	var s0: Dictionary = srv_list[srv_pick]
	if session.saved_identity(String(s0.get("host", "")), int(s0.get("port", 0)), launch_name.strip_edges()):
		_row_lbl(box_launch_rows, "本机存过「%s」在这台服上的凭证：会免密登录，不需要口令。" % launch_name,
			Color(0.6, 0.85, 0.65))
	if launch_note != "":
		_row_lbl(box_launch_rows, launch_note, Color(0.95, 0.85, 0.5))
	_mk_row_in(box_launch_rows, "进入世界（有账号就登录，没有就注册）", func(): _launch_go(false, false))
	_mk_row_in(box_launch_rows, "只注册新账号（名字已存在就报错，不会误进别人的号）", func(): _launch_go(false, true))
	_mk_row_in(box_launch_rows, "快速开始（自动取名 + 本机口令，进去再改）", func(): _launch_go(true, false))
	_row_lbl(box_launch_rows, "口令与 token 只存在这台机器（%s）；忘了口令 = 换设备登不回来，这是内测期的取舍。"
		% session.TOKEN_PATH, Color(0.62, 0.66, 0.6))
	_mk_row_in(box_launch_rows, "玩家须知与用户协议（玩前读一遍：数据可能回档、口令不存明文、脚本=封号）",
		func(): _open_notice())


# 首屏点"进入"之后的一切：把选择落到 session 上再连。
# quick=true 时不要求玩家填任何东西：名字随机、口令交给 _ensure_pass()（B1 既有路径，会持久化并 auth_note 播报）。
func _launch_go(quick: bool, register_only: bool = false) -> void:
	var s: Dictionary = srv_list[srv_pick]
	host = String(s.get("host", "127.0.0.1"))
	port = int(s.get("port", 7777))
	use_tls = bool(s.get("tls", false))
	tls_ca = String(s.get("ca", ""))
	tls_port = 0 # 登录屏的一条记录只有一个端口：TLS 就连那个口，别再套 --tls-port 的口径
	tls_insecure = false
	var nm := launch_name.strip_edges() if not quick else _suggest_name()
	if nm.length() < 2:
		launch_note = "账号名至少 2 个字符（服务端同规则），这次没有发送"
		_rebuild_launch()
		return
	char_name = nm
	class_id = launch_class
	launch_on = false
	_launch_show(false)
	_save_servers()
	session.use_tls = use_tls
	session.tls_ca_path = tls_ca
	session.tls_insecure = tls_insecure
	session.cred = nm
	session.char_name = nm
	session.char_class = class_id
	session.auth_pass = "" if quick else launch_pass
	session.auth_invite = login_invite # P6 C4：白名单服注册随 register 帧带邀请码
	# register_only 才是"创角"：名字已存在时服务端会报错，而不是把人送进一个老号里。
	# 口令非空**不代表**要注册——那是最常见的登录动作，以前这里写反了。
	session.force_register = register_only
	session.auto_reconnect = true # 上一次"连不上"会关掉它（停在首屏等人改地址），这次是新的尝试
	_launch_pending = true
	_on_status("正在连接 %s:%d%s…" % [host, port, "（TLS）" if use_tls else ""])
	session.connect_server(host, port)


# 连不上/登不进时**回到首屏说人话**，而不是留一句状态行然后开始无感退避重连。
# 公网玩家最常见的是地址写错、端口不通、服务端重启；转圈会被读成"程序卡了"，然后他就去重启电脑了。
# 只在 `_launch_pending`（从首屏点出去、还没进过世界）这段窗口生效，正常游玩掉线不受影响。
func _launch_back(text: String) -> void:
	# 调用方自己判窗口（断线路径看 _launch_pending，认证失败路径看"还没上过线"），
	# 这里只负责"停手+回首屏+说人话"三件事。
	_launch_pending = false
	session.auto_reconnect = false # 停在首屏等人改东西，别在背后反复撞同一堵墙
	if launch_name.strip_edges() == "" and char_name != "":
		launch_name = char_name # 被弹回的人该看见刚试过的名字，别让他对着空行重打一遍
	launch_on = true
	launch_note = text
	_launch_show(true)
	_rebuild_launch()


# ---------- P6 C1-2 首局引导 ----------

func _build_guide() -> void:
	# 位置在画面中偏右下一点：正好避开人物（屏幕中心）、雷达（右上）和聊天框（左下）。
	# 首屏那 30 秒玩家要看的就是"我的人物在动"，把面板糊在中间等于让人怀疑卡住了。
	var r := _mk_panel("新手引导 · 30 秒", GUIDE_POS, GUIDE_SIZE)
	panel_guide = r[0]
	box_guide_rows = r[1]
	guide_title = r[2]
	guide_bg = panel_guide.get_child(0)
	guide_scroll = panel_guide.get_child(2)


# 折叠必须连底框一起缩：只换内容的话，那块 470×330 的黑底还杵在那儿挡视线、还吃点击，
# "收成一行"就只是句文案（实测折叠图里黑框原样留着，就是这个问题）。
func _guide_shape() -> void:
	var sz := GUIDE_SIZE if not guide_collapsed else GUIDE_SIZE_FOLD
	if guide_bg != null:
		guide_bg.size = sz
	if guide_scroll != null:
		guide_scroll.size = sz - Vector2(20, 40)
	if guide_title != null:
		guide_title.text = "新手引导 · 30 秒" if not guide_collapsed else "新手引导"


# 只在"这个号确实像第一次玩"时展开：本机没标记过 + 等级还低。
# 老号被 GM 拉到 1 级、或者换机器登录同一个号，都不该被四行大字糊脸。
func _maybe_guide() -> void:
	if guide_shot_n <= 0 and _guide_seen():
		return
	if int(st["level"]) > GUIDE_GOAL_LV:
		return
	guide_spawn = Vector2i(int(self_pos.x), int(self_pos.y))
	guide_steps = [false, false, false, false]
	guide_collapsed = false
	guide_t0 = float(Time.get_ticks_msec())
	guide_on = true
	panel_guide.visible = true
	_rebuild_guide()


func _guide_seen() -> bool:
	if not FileAccess.file_exists(GUIDE_SEEN_PATH):
		return false
	var f := FileAccess.open(GUIDE_SEEN_PATH, FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text()) if f != null else null
	if typeof(data) != TYPE_DICTIONARY:
		return false
	return bool(data.get(session.cred.to_lower(), false))


func _guide_mark_seen() -> void:
	var d: Dictionary = {}
	if FileAccess.file_exists(GUIDE_SEEN_PATH):
		var f := FileAccess.open(GUIDE_SEEN_PATH, FileAccess.READ)
		var data = JSON.parse_string(f.get_as_text()) if f != null else null
		if typeof(data) == TYPE_DICTIONARY:
			d = data
	d[session.cred.to_lower()] = true
	var w := FileAccess.open(GUIDE_SEEN_PATH, FileAccess.WRITE)
	if w != null:
		w.store_string(JSON.stringify(d, "  "))


# 折叠/展开都走这一句：折叠不是"关掉"，是把四行大字变成一行"点这里再看"。
# 引导挡视线本身就够烦，而完全消失又会让新人回头找不到入口。
func _guide_show(v: bool, collapse: bool = false) -> void:
	guide_on = v
	guide_collapsed = collapse
	panel_guide.visible = v
	if v:
		_guide_shape()
		_rebuild_guide()
	if collapse or not v:
		_guide_mark_seen()


func _guide_step(i: int) -> void:
	if i < 0 or i >= guide_steps.size() or guide_steps[i]:
		return
	guide_steps[i] = true
	if guide_on:
		_rebuild_guide()


# 每帧由 _process 调：走动与到级这两步没有独立信号，只能从状态里推。
func _guide_tick() -> void:
	if not guide_on or guide_collapsed:
		return
	if Vector2i(int(self_pos.x), int(self_pos.y)) != guide_spawn:
		_guide_step(0)
	if int(st["level"]) >= GUIDE_GOAL_LV:
		_guide_step(3)
	if float(Time.get_ticks_msec()) - guide_t0 > GUIDE_MS:
		_guide_show(true, true)


func _rebuild_guide() -> void:
	if box_guide_rows == null:
		return
	_clear_box(box_guide_rows)
	var done := 0
	for b in guide_steps:
		if b:
			done += 1
	if guide_collapsed:
		_row_lbl(box_guide_rows, "已完成 %d/4 · 走动 / 出手 / 看面板 / 到 Lv%d" % [done, GUIDE_GOAL_LV],
			Color(0.62, 0.78, 0.6))
		_mk_row_in(box_guide_rows, "▶ 展开再看一遍", func(): _guide_show(true, false))
		_mk_row_in(box_guide_rows, "不再显示", func(): _guide_show(false))
		return
	_row_lbl(box_guide_rows,
		"目标：不看文档走到 Lv%d。下面四件事做完就算过关（%d/4）。" % [GUIDE_GOAL_LV, done],
		Color(0.72, 0.8, 0.62))
	_row_lbl(box_guide_rows, "%s 走动：WASD 或点地面，先离开出生点" % _guide_mark(0), Color(0.85, 0.9, 0.8))
	_row_lbl(box_guide_rows, "%s 出手：走到怪身边按 Space（自动索敌最近那只）" % _guide_mark(1), Color(0.85, 0.9, 0.8))
	_row_lbl(box_guide_rows, "%s 看一眼：F1 属性（Z/X/C/V 加点）、M 地图、F6 系统/传输" % _guide_mark(2), Color(0.85, 0.9, 0.8))
	_row_lbl(box_guide_rows, "%s 练级：王都传送门去「翠风草原」（Lv1 起），怪在门外环带上" % _guide_mark(3), Color(0.85, 0.9, 0.8))
	_row_lbl(box_guide_rows, "打不动了就回王都（安全区里怪打不了你）；F7 挂机、Tab 选怪。", Color(0.62, 0.66, 0.6))
	_row_lbl(box_guide_rows, "30 秒后自动收成一行，不会挡住战斗。", Color(0.62, 0.66, 0.6))
	_mk_row_in(box_guide_rows, "我试过了，收起（本机记住已看过）", func(): _guide_show(false))
	_mk_row_in(box_guide_rows, "先别挡屏幕，收成一行", func(): _guide_show(true, true))


func _guide_mark(i: int) -> String:
	return "■" if guide_steps[i] else "□"


# 断线取证：把横幅**当前那句**一起打出来，图里看不清时日志还能对账（同 --acctshot 的口径）。
func _shoot_banner(tag: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(_shot_dir() + "/" + tag + ".png")
	print("P6 C12 SHOT %s kind=%s try=%d text=%s" % [
		tag, _banner_kind, session.recon_try, banner_net_lbl.text.replace("\n", " ⏎ ")])


# 取证截图：文件名固定（不吃 --shotname），因为一次跑要出两张，靠后缀区分。
func _shoot_guide(tag: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(_shot_dir() + "/" + tag + ".png")
	print("P6 C12 SHOT %s guide_on=%s collapsed=%s steps=%s lv=%d pos=%s" % [
		tag, str(guide_on), str(guide_collapsed), str(guide_steps), int(st["level"]), str(self_pos)])


func _rebuild_idle() -> void:

	_clear_box(box_idle_rows)
	_mk_row_in(box_idle_rows, ("■ " if auto_fight else "□ ") + "智能战斗（同 Space，移动即停）",
		func():
			if alive:
				auto_fight = not auto_fight
				session.send_action(1 if auto_fight else 8, target_eid)
				if auto_fight:
					_sfx("swing", -6.0) # 只给起手这一声，后续节奏由真命中的伤害帧带（见 _on_damage_event）
			_rebuild_idle())
	_row_lbl(box_idle_rows, "技能自动循环：开启后每 ~0.8s 对当前目标施放（仅已学槽）")
	var sk: Array = UiData.SKILLS.get(class_id, [])
	for s in sk:
		var slot := int(s["slot"])
		var learned := int(st.get("skills", 1)) & (1 << (slot - 1)) != 0
		var b := _mk_row_in(box_idle_rows, "[%s] %d %s 自动施放" % [
			"x" if idle_skills[slot - 1] else " ", slot, String(s["name"])],
			func():
				idle_skills[slot - 1] = not idle_skills[slot - 1]
				_rebuild_idle())
		b.disabled = not learned
	_mk_row_in(box_idle_rows, "[%s] 死亡自动复活（3s 后）" % ("x" if idle_revive else " "), func():
		idle_revive = not idle_revive
		_rebuild_idle())


# 底部那行提示按**当前绑定**生成：改了键还写着"WASD 移动"就是在教错东西，
# 而新手唯一会看的就是这一行。
func _hint_txt() -> String:
	# C8：鼠标主通道改口——左键管走/打/捡（按住＝持续走），右键管技能（按住＝连拍）。
	return "%s%s%s%s/左键按住 移动 · %s 战斗 · %s/左键 选怪·双击锁定 · 右键 技能 · %s~%s 技能 · %s/%s/%s/%s 加点 · %s 复活 · " % [
		_key_name(_key("move_up")), _key_name(_key("move_left")), _key_name(_key("move_down")), _key_name(_key("move_right")),
		_key_name(_key("attack")), _key_name(_key("target")),
		_key_name(_key("skill1")), _key_name(_key("skill6")),
		_key_name(_key("alloc1")), _key_name(_key("alloc2")), _key_name(_key("alloc3")),
		_key_name(_key("alloc4")), _key_name(_key("revive"))] \
		+ "F1 状态 · F2/%s 背包 · F3 技能 · %s 地图 · F6 系统 · F7 挂机 · %s 交互 · %s 聊天 · " % [
			_key_name(_key("bag")), _key_name(_key("map")),
			_key_name(_key("interact")), _key_name(_key("chat"))] \
		+ "%s 接邀请 · %s GM台（面板内方向键+Enter 全可操作，Esc 关闭）" % [
			_key_name(_key("invite")), _key_name(_key("gm"))]


func _load_cfg() -> void:
	if FileAccess.file_exists(UI_CFG_PATH):
		# 4.4.1 的 FileAccess 只有 get_as_text()，没有 get_as_string()。这行从 P4 起就是错的，
		# 但 _load_cfg 在 _ready 里没被 pcall 包住也只是刷一条 SCRIPT ERROR 后继续跑，
		# 于是"飘字/名牌/雷达"三个开关从来没真正读过盘——C1-3 要落盘才撞出来。
		var d = JSON.parse_string(FileAccess.open(UI_CFG_PATH, FileAccess.READ).get_as_text())
		if typeof(d) == TYPE_DICTIONARY:
			for k in cfg:
				if not d.has(k) or k == "keys":
					continue
				var v = d[k]
				# 只收"类型对得上"的值：JSON 把所有数字都写成 float，直接塞进 cfg 会让
				# 后面 `vol / 100.0` 这类整数运算拿到 float，也会让旧文件里的字符串脏值一路带到 DisplayServer。
				if typeof(cfg[k]) == TYPE_BOOL and typeof(v) == TYPE_INT:
					cfg[k] = int(v) != 0 # 兼容最早那版把 bool 存成 0/1 的文件
				elif typeof(cfg[k]) == TYPE_INT and typeof(v) == TYPE_FLOAT:
					cfg[k] = int(v)
				elif typeof(cfg[k]) == TYPE_STRING and typeof(v) == TYPE_STRING:
					cfg[k] = String(v)
				elif typeof(cfg[k]) == TYPE_BOOL and typeof(v) == TYPE_BOOL:
					cfg[k] = bool(v)
			if typeof(d.get("keys", null)) == TYPE_DICTIONARY:
				var kk := {}
				for a in d["keys"]:
					if KEYMAP_DEFAULT.has(a) and typeof(d["keys"][a]) in [TYPE_INT, TYPE_FLOAT]:
						kk[a] = int(d["keys"][a])
				cfg["keys"] = kk
	EntityView.show_names = bool(cfg["names"])
	EntityView.floaters_on = bool(cfg["floaters"])


func _save_cfg() -> void:
	var f := FileAccess.open(UI_CFG_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(cfg, "  "))


# ---------- P6 C1-3 设置：音频总线 / 窗口 / 键位重绑 ----------

# 总线名在导出包里是"资源加载出来的"，名字打错不会报错、只会让声音静默落到 Master，
# 所以拿不到就退回 -1 并在 F6 上明说，而不是假装调成功了。
func _bus_idx(n: String) -> int:
	for i in AudioServer.bus_count:
		if AudioServer.get_bus_name(i) == n:
			return i
	return -1


func _apply_audio() -> void:
	if _bus["master"] < 0:
		_bus["master"] = _bus_idx("Master")
		_bus["music"] = _bus_idx("Music")
		_bus["sfx"] = _bus_idx("SFX")
	var m: int = _bus["master"]
	if m < 0:
		return
	AudioServer.set_bus_volume_db(m, linear_to_db(maxf(float(cfg["vol_master"]) / 100.0, 0.001)))
	AudioServer.set_bus_mute(m, int(cfg["vol_master"]) == 0)
	for pair in [["music", "vol_music", "music_on"], ["sfx", "vol_sfx", "sfx_on"]]:
		var i: int = _bus[pair[0]]
		if i < 0:
			continue
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(float(cfg[pair[1]]) / 100.0, 0.001)))
		# 分轨开关单独存在：玩家关 BGM 不该把音效一起静音，反之同理
		AudioServer.set_bus_mute(i, not bool(cfg[pair[2]]))


# 窗口设置只在"玩家真选过"时生效：默认值 default 一个 DisplayServer 调用都不发，
# 否则每次启动都会把人家手动拖好的窗口尺寸打回去。
func _apply_window() -> void:
	var mode := String(cfg["win_mode"])
	var size := String(cfg["win_size"])
	if mode == "default" and size == "default":
		return
	if DisplayServer.get_name() == "headless":
		return
	match mode:
		"fullscreen":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		"maximized":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
		"windowed":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		_:
			pass
	if mode != "fullscreen" and size != "default" and size.contains("x"):
		var w := size.split("x")[0].to_int()
		var h := size.split("x")[1].to_int()
		if w >= 640 and h >= 360:
			DisplayServer.window_set_size(Vector2i(w, h))
			# 4.4.1 的 Window 没有 center()（试过了：Nonexistent function 'center' in base 'Window'），
			# 改尺寸后窗口会往左上角缩，所以自己按屏幕原点算一次。
			var scr := DisplayServer.screen_get_size()
			var spos := DisplayServer.screen_get_position()
			var ws := DisplayServer.window_get_size()
			DisplayServer.window_set_position(Vector2i(
				spos.x + int((scr.x - ws.x) / 2.0), spos.y + int((scr.y - ws.y) / 2.0)))


func _apply_settings() -> void:
	_apply_audio()
	_apply_window()


func _key(act: String) -> int:
	var k = cfg["keys"]
	if typeof(k) == TYPE_DICTIONARY and k.has(act):
		return int(k[act])
	return int(KEYMAP_DEFAULT.get(act, 0))


func _action_of(keycode: int) -> String:
	for act in KEYMAP_DEFAULT:
		if _key(act) == keycode:
			return act
	return ""


func _key_name(keycode: int) -> String:
	if KEY_NAME.has(keycode):
		return String(KEY_NAME[keycode])
	var n := OS.get_keycode_string(keycode)
	return n if n != "" else str(keycode)


# 换绑是"抢键 + 互换"，不是静默覆盖：一键两职会让出手和聊天同时触发，
# 玩家只会觉得游戏发疯，而且他看不出是哪个键引起的。
func _set_key(act: String, keycode: int) -> void:
	if act == "" or keycode <= 0:
		return
	if keycode in [KEY_ESCAPE, KEY_F1, KEY_F2, KEY_F3, KEY_F6, KEY_F7]:
		rebind_note = "%s 是保留键（面板要能关），没改" % _key_name(keycode)
		rebind_act = ""
		_rebuild_sys()
		return
	var keys: Dictionary = cfg["keys"]
	var old := _key(act)
	var owner := ""
	for a in KEYMAP_DEFAULT:
		if a != act and _key(a) == keycode:
			owner = a
			break
	if owner != "":
		keys[owner] = old # 互换：原来那个动作拿走刚让出来的键
		rebind_note = "「%s」和「%s」互换了按键" % [KEY_LABEL[act], KEY_LABEL[owner]]
	else:
		rebind_note = "「%s」现在是 %s" % [KEY_LABEL[act], _key_name(keycode)]
	keys[act] = keycode
	if int(keys[act]) == int(KEYMAP_DEFAULT[act]):
		keys.erase(act) # 改回默认就删条目：以后加动作不会被人手写的旧表挡住
	cfg["keys"] = keys
	rebind_act = ""
	_save_cfg()
	_rebuild_sys()


func _reset_keys() -> void:
	cfg["keys"] = {}
	rebind_act = ""
	rebind_note = "全部键位已回到默认"
	_save_cfg()
	_rebuild_sys()


# C1-4：真素材进包后，这里从"按路径放"改成"按语义放"——调用点只说 hit/crit/loot，
# 换素材不用改战斗代码。三层护栏各挡一类真实故障：
#   ① 开关/音量/总线缺失 → 不出声（玩家的"静音"必须是真静音，不是假静音）
#   ② 同名冷却 → 自动战斗连打时不会叠成一坨白噪声
#   ③ 文件没进包 → 安静跳过（取证日志干净，玩家也不会以为游戏坏了）
func _sfx(kind: String, vol_db := 0.0, min_gap_ms := 45) -> void:
	if not bool(cfg["sfx_on"]) or int(cfg["vol_sfx"]) == 0 or _bus["sfx"] < 0:
		return
	var path: String = SFX.get(kind, "")
	if path == "" or not ResourceLoader.exists(path):
		return
	var now := int(Time.get_ticks_msec())
	var last := int(_sfx_at.get(kind, -1000000))
	# get_ticks_msec 是 uint32 回绕值，减法比"是否过期"用有符号判定才稳
	if now - last < min_gap_ms and now >= last:
		return
	_sfx_at[kind] = now
	var st := load(path)
	if st == null:
		return
	var p := AudioStreamPlayer.new()
	p.bus = "SFX"
	p.volume_db = vol_db
	# 每次 ±4% 微调音高：同一声 hit 连放 20 次会听成缝纫机，这点抖动就"活"了
	p.pitch_scale = clampf(1.0 + (float(now % 17) - 8.0) / 200.0, 0.9, 1.1)
	p.stream = st
	add_child(p)
	_sfx_pool.append(p)
	if _sfx_pool.size() > 8:
		_sfx_pool.pop_front().queue_free()
	p.play()
	sfx_played[kind] = int(sfx_played.get(kind, 0)) + 1
	p.finished.connect(func():
		if is_instance_valid(p):
			_sfx_pool.erase(p)
			p.queue_free())


func _play_bgm(path: String) -> void:
	if _bgm_path == path:
		return
	_bgm_path = path
	if _bgm_player == null:
		_bgm_player = AudioStreamPlayer.new()
		_bgm_player.bus = "Music"
		add_child(_bgm_player)
	_bgm_player.stop()
	if path == "" or not ResourceLoader.exists(path):
		_bgm_player.stream = null
		return
	var st := load(path)
	if st == null:
		return
	if st is AudioStreamInteractive or st is AudioStreamMP3 or st is AudioStreamOggVorbis:
		st.loop = true
	elif st is AudioStreamWAV:
		# WAV 的循环点在运行时设，不写进 .import：导入器每次重导都会按自己的默认值覆盖，
		# 表现是"某台机器上 BGM 放一遍就停"，而这种问题在本地永远复现不了。
		var w := st as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = _wav_frames(w)
	_bgm_player.stream = st
	if bool(cfg["music_on"]) and int(cfg["vol_music"]) > 0:
		_bgm_player.play()


# 导入后的 WAV 有多少**样本帧**——注意不能拿 data.size()/2 算。
# wav 导入器默认 compress/mode=2，会把文件重编成 IMA ADPCM（实测 format=3），
# 那时 data 装的是压缩后的字节，408KB 的 BGM 只剩 164,760 字节，
# 除以 2 得 82,380 帧：循环点提前到 3.7 秒，18.5 秒的曲子每圈在第 1 小节半被掐断重头放，
# 听着像卡带。而文件本身、时长、峰值全都正常——这类错只在耳朵里，不在日志里。
# 时长与采样率是解码后口径，任何 format 都成立，所以从它们反推。
# 向下取整到 4 的倍数：ADPCM 以 4 样本为一个解码块，loop_end 越过末尾会引发越界定位。
func _wav_frames(w: AudioStreamWAV) -> int:
	var n := int(round(w.get_length() * float(w.mix_rate)))
	if n <= 0:
		n = w.data.size() / 2 # 拿不到时长时退回未压缩 16bit 单声道口径（format=3 时这个值是错的）
	return int(float(n) / 4.0) * 4


# 断线/被踢/版本不符时把音乐掐掉：留着一段欢快循环配"连接已断开"的横幅，
# 玩家第一反应会是"程序卡住了还在放音乐"。重连成功后 _on_entered 会重新起。
func _stop_bgm() -> void:
	_bgm_path = ""
	if _bgm_player != null:
		_bgm_player.stop()


# 关窗前先把音频放掉：真实退出路径（玩家点 X）不留一段还在混音的流，
# 顺带避免拆除场景时 player→playback→stream 这条引用链还挂着。
# 实测口径（4.4.1，--verbose）：BGM **正在播**时退出会留
# `Leaked instance: AudioStreamPlaybackWAV` + `ERROR: 1 resources still in use`，
# 同一份资源**加载但没播**时退出零泄漏——差在 AudioServer 的 playback_deleted
# 队列要等下一次混音才清空，而 quit 之后没有下一次。所以这里 stop 是必要的
# 卫生（也真的掐掉关窗后的音频尾巴），但那条退出告警消不掉：--quit-after 由引擎
# 直接 quit，脚本没有"停完再退"的窗口。它是每次退出一句、不累积，不影响闸门。
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if _bgm_player != null:
			_bgm_player.stop()
		for p in _sfx_pool:
			if is_instance_valid(p):
				p.stop()


# 设置屏的"试听"：合成一段正弦短音，走的是与真音效同一条 SFX 总线。
# 为什么不用占位音频文件——放一个 .ogg 进仓库会被 C1-4 的真素材顶掉，
# 而"拖完滑条能不能听出差别"这件事本身不需要任何素材就能证明。
func _beep(freq := 660.0, dur := 0.28, bus := "SFX") -> void:
	if _bus_idx(bus) < 0:
		return
	var sr := int(AudioServer.get_mix_rate())
	var n := int(sr * dur)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	var buf := PackedByteArray()
	buf.resize(n * 2)
	for i in n:
		var t := float(i) / float(sr)
		var env := clampf(t / 0.01, 0.0, 1.0) * clampf(1.0 - (t - (dur - 0.06)) / 0.06, 0.0, 1.0)
		buf.encode_s16(i * 2, int(sin(TAU * freq * t) * env * 0.32 * 32767.0))
	wav.data = buf
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.stream = wav
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


# 有没有真素材可放（C1-4 之前恒为 false）：F6 上这句要说清楚，
# 否则玩家拖完 BGM 滑条听不出差别，会以为音量是假的。
# 素材到底在不在包里。上一版查的是 res://assets/audio，而真目录是 res://audio——
# 路径写错的自检查不会报错，只会永远回答"没有"，于是设置面板一直显示"素材还没进包"。
# 所以现在分开报 BGM 与音效条数：面板上"缺哪一样"要说得出数字。
func _audio_present() -> Dictionary:
	var n := 0
	for k in SFX:
		if ResourceLoader.exists(SFX[k]):
			n += 1
	return {"bgm": ResourceLoader.exists(BGM_MAIN), "sfx": n, "sfx_total": SFX.size()}


func _shoot_set(tag: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(_shot_dir() + "/" + tag + ".png")
	print("P6 C13 SHOT %s" % tag)


# 判据是"可改且落盘"，所以日志要同时给出三个口径：cfg 里的值、AudioServer 上真实生效的
# 增益/静音、以及窗口实际尺寸。只打 cfg 等于自证"我写进了字典"，证明不了声音真的变了。
func _dump_settings(pfx: String) -> void:
	var parts := []
	for k in cfg:
		if k == "keys":
			continue
		parts.append("%s=%s" % [k, str(cfg[k])])
	print(pfx, " CFG ", " ".join(parts))
	var kp := []
	for a in cfg["keys"]:
		kp.append("%s→%s" % [a, _key_name(int(cfg["keys"][a]))])
	print(pfx, " KEYS ", str(kp) if not kp.is_empty() else "（全默认）")
	var win := DisplayServer.window_get_size()
	print(pfx, " LIVE master=%.1fdB/%s music=%.1fdB/%s sfx=%.1fdB/%s win=%dx%d mode=%d" % [
		AudioServer.get_bus_volume_db(maxi(_bus["master"], 0)),
		str(AudioServer.is_bus_mute(maxi(_bus["master"], 0))),
		AudioServer.get_bus_volume_db(maxi(_bus["music"], 0)),
		str(AudioServer.is_bus_mute(maxi(_bus["music"], 0))),
		AudioServer.get_bus_volume_db(maxi(_bus["sfx"], 0)),
		str(AudioServer.is_bus_mute(maxi(_bus["sfx"], 0))),
		win.x, win.y, DisplayServer.window_get_mode()])
	# P6 C1-4：音频是"看不见"的功能，取证只能靠数字：包里有几条、真响过几次、
	# 循环点是不是落在文件末尾（loop_end == 总样本数才对，差一个样本就是每圈一次爆音）。
	var ap := _audio_present()
	var sp := []
	for k in sfx_played:
		sp.append("%s×%d" % [k, int(sfx_played[k])])
	var bs := "无"
	if _bgm_player != null and _bgm_player.stream is AudioStreamWAV:
		var w := _bgm_player.stream as AudioStreamWAV
		var fr := _wav_frames(w)
		bs = "frames=%d fmt=%d loop_mode=%d loop_end=%d 循环整圈=%s playing=%s" % [
			fr, int(w.format), int(w.loop_mode), int(w.loop_end),
			str(int(w.loop_end) == fr), str(_bgm_player.playing)]
	print(pfx, " ASSETS bgm=%s sfx=%d/%d played=%s bgm=%s" % [
		str(bool(ap["bgm"])), int(ap["sfx"]), int(ap["sfx_total"]),
		str(sp) if not sp.is_empty() else "（还没响过）", bs])


# 取证出手一律走面板上那批控件本身：滑条设 value 会发 value_changed，按钮 emit pressed，
# 与玩家鼠标操作的出口完全同一条。直接写 cfg 只能证明字典能写，证明不了 UI 接对了。
func _set_edit_run() -> void:
	var sliders: Array = []
	var btns: Array = []
	var q: Array = [box_sys_rows]
	while not q.is_empty():
		var n = q.pop_front()
		for c in n.get_children():
			if c is HSlider:
				sliders.append(c)
			elif c is Button:
				btns.append(c)
			q.append(c)
	print("P6 C13 面板控件 slider=", sliders.size(), " button=", btns.size())
	if sliders.size() >= 3:
		sliders[0].value = 85
		sliders[1].value = 40
		sliders[2].value = 60
	for b in btns:
		if String(b.text) == "1280x720":
			b.pressed.emit()
			break # 这个回调里就 rebuild 了，后面的按钮对象已经没了
	_set_key("attack", KEY_F)


func _build_overlays() -> void:
	minimap = MinimapFX.new()
	minimap.host = self
	minimap.position = Vector2(800, 8)
	minimap.size = Vector2(152, 152)
	minimap.visible = bool(cfg["minimap"])
	layer.add_child(minimap)
	# C2-2 任务追踪器：雷达正下方常驻（新号第一眼就能看到"下一步去哪"），自动换行三行封顶
	quest_lbl = Label.new()
	quest_lbl.position = Vector2(700, 164)
	quest_lbl.size = Vector2(252, 64)
	quest_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_lbl.add_theme_font_size_override("font_size", 11)
	quest_lbl.add_theme_color_override("font_color", Color(0.95, 0.88, 0.6))
	quest_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quest_lbl.text = ""
	layer.add_child(quest_lbl)
	edge_arrows = EdgeArrows.new()
	edge_arrows.host = self
	edge_arrows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge_arrows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(edge_arrows)
	banner_net = ColorRect.new()
	banner_net.color = Color(0.5, 0.08, 0.08, 0.85)
	banner_net.position = Vector2(150, 2)
	# 收到 640 宽为止（原 700 会压到雷达左上角那截字）：横幅在状态行和雷达之间，只有 650 的净空。
	banner_net.size = Vector2(640, 28)
	banner_net.visible = false
	layer.add_child(banner_net)
	banner_net_lbl = Label.new()
	banner_net_lbl.position = Vector2(8, 6)
	banner_net_lbl.size = Vector2(430, 20) # 给到按钮左沿为止：Label 在 Control 里不会自己撑开，不写死就按 0 宽裁字
	banner_net_lbl.add_theme_font_size_override("font_size", 12)
	banner_net.add_child(banner_net_lbl)
	# P6 C1-2：断线不能只是一句红字。横幅上要能读出"第几次/断了多久/还要等多久"，
	# 并且给两颗按得动的钮——玩家等的不是"我们在努力"，是"我现在能做什么"。
	banner_net_act = Button.new()
	banner_net_act.position = Vector2(442, 3)
	banner_net_act.size = Vector2(96, 22)
	banner_net_act.add_theme_font_size_override("font_size", 11)
	banner_net_act.visible = false
	banner_net_act.pressed.connect(func():
		if _banner_kind == "update":
			_open_download_page()
		else:
			_on_status("手动重试：重新连接 %s:%d…" % [host, port])
			session.reconnect_now())
	banner_net.add_child(banner_net_act)
	banner_net_back = Button.new()
	banner_net_back.text = "回登录屏"
	banner_net_back.position = Vector2(544, 3)
	banner_net_back.size = Vector2(92, 22)
	banner_net_back.add_theme_font_size_override("font_size", 11)
	banner_net_back.visible = false
	banner_net_back.pressed.connect(func():
		_launch_pending = false
		session.auto_reconnect = false
		_banner_hide()
		_open_launch())
	banner_net.add_child(banner_net_back)
	# P6 B4 公告层（960×540 内安全区，实测窗口 1152×648 时 HUD 按 1:1 落位）：
	# 左栏文字占到 y=126（lbl_stats 在 108），雷达占 x≥800/y≤160，聊天框从 y=268 起——
	# 所以横幅 136、倒计时条 162、弹窗 192，三层互不压字（截图目验过上一版会盖住 lbl_info）。
	banner_notice = ColorRect.new()
	banner_notice.color = Color(0.62, 0.45, 0.08, 0.9)
	banner_notice.position = Vector2(180, 136)
	banner_notice.size = Vector2(600, 22)
	banner_notice.visible = false
	banner_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(banner_notice)
	banner_notice_lbl = Label.new()
	banner_notice_lbl.position = Vector2(8, 3)
	banner_notice_lbl.add_theme_font_size_override("font_size", 12)
	banner_notice.add_child(banner_notice_lbl)
	maint_bar = ColorRect.new()
	maint_bar.color = Color(0.55, 0.1, 0.1, 0.9)
	maint_bar.position = Vector2(280, 162)
	maint_bar.size = Vector2(400, 22)
	maint_bar.visible = false
	maint_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(maint_bar)
	maint_lbl = Label.new()
	maint_lbl.position = Vector2(8, 3)
	maint_lbl.add_theme_font_size_override("font_size", 12)
	maint_lbl.add_theme_color_override("font_color", Color(1, 0.9, 0.75))
	maint_bar.add_child(maint_lbl)
	notice_dlg = Panel.new() # C6：小一号 panel9（弹窗也要有"游戏界面"的样子）
	notice_dlg.add_theme_stylebox_override("panel", _sb9("panel9", 10))
	# 弹窗放中右（x 460..900）：左下聊天框 x≤442，压上去就看不见聊天滚动；雷达在 y≤160 也不碰
	notice_dlg.position = Vector2(460, 190)
	notice_dlg.size = Vector2(440, 110)
	notice_dlg.visible = false
	notice_dlg.gui_input.connect(_on_notice_dlg_input)
	layer.add_child(notice_dlg)
	notice_dlg_lbl = Label.new()
	notice_dlg_lbl.position = Vector2(14, 12)
	notice_dlg_lbl.size = Vector2(412, 72) # 4 行 × 14 号字（服务端文案上限 240 字，超出会被裁）
	notice_dlg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice_dlg_lbl.add_theme_font_size_override("font_size", 14)
	notice_dlg_lbl.add_theme_color_override("font_color", Color(1, 0.92, 0.7))
	notice_dlg.add_child(notice_dlg_lbl)
	notice_dlg_hint = Label.new()
	notice_dlg_hint.position = Vector2(14, 88)
	notice_dlg_hint.add_theme_font_size_override("font_size", 11)
	notice_dlg_hint.add_theme_color_override("font_color", Color(0.7, 0.68, 0.6))
	notice_dlg_hint.text = "点击关闭"
	notice_dlg.add_child(notice_dlg_hint)
	# P6 错误 toast：右下角（提示行之上），右对齐长文案不溢出，4s 自动隐
	# HUD 先按 960×540 落位，_fit_design_canvas 再平移到底边与右边，对齐 1280×720。
	lbl_toast = Label.new()
	lbl_toast.position = Vector2(60, 486)
	lbl_toast.size = Vector2(840, 22)
	lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_toast.add_theme_font_size_override("font_size", 13)
	lbl_toast.add_theme_color_override("font_color", Color(1, 0.45, 0.4))
	lbl_toast.visible = false
	lbl_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(lbl_toast)
	_fit_design_canvas()


func _fit_design_canvas() -> void:
	# 设计画布 1280×720。原先按 960×540 落位：底栏下移 180，右列右移 320。
	for child in layer.get_children():
		if not (child is Control):
			continue
		var c := child as Control
		var p := c.position
		if p.y >= 440.0:
			p.y += 180.0
		if p.x >= 780.0:
			p.x += 320.0
		c.position = p
		if c.size.x >= 900.0 or (p.y >= 440.0 and c.size.x >= 700.0):
			c.size.x += 320.0


func _chat_line(col: String, text: String) -> void:
	chat_log.append_text("[color=%s]%s[/color]\n" % [col, text])


func _on_chat_submit(text: String) -> void:
	chat_edit.text = ""
	chat_edit.visible = false
	chat_words.visible = false
	chat_edit.release_focus()
	var t := text.strip_edges()
	if t == "":
		return
	if t.begins_with("/"):
		var parts := t.substr(1).split(" ", false, 1)
		var cmd := String(parts[0]).to_lower()
		var rest := String(parts[1]).strip_edges() if parts.size() > 1 else ""
		match cmd:
			"w":
				if rest != "":
					session.send_chat(2, rest)
			"party", "p":
				session.send_party_op(2 if rest != "" else 1, rest) # 带名=邀请，否则创建
			"leave":
				session.send_party_op(5)
			"query":
				session.send_party_op(6)
			"accept":
				session.send_party_op(3)
			"reject":
				session.send_party_op(4)
			_:
				_chat_line("gray", "未知指令 · /w 世界发言 · /party [昵称] 创建/邀请 · /leave /query /accept /reject")
		return
	session.send_chat(chat_channel, t)


func _on_chat_pack(info: Dictionary) -> void:
	var ch := int(info["channel"])
	var src := String(info["src_name"])
	if src == "SYS":
		_chat_line("orange", "【系统】%s" % info["text"])
	elif ch == 2:
		_chat_line("yellow", "[世界] %s: %s" % [src, info["text"]])
	else:
		_chat_line("white", "[附近] %s: %s" % [src, info["text"]])


func _on_party_state(info: Dictionary) -> void:
	var ev := int(info["event"])
	var nm := String(info["name"])
	match ev:
		1: # 收到邀请
			party_invite = nm
			_chat_line("cyan", "%s 邀请你加入队伍（G 接受 / /reject 拒绝）" % nm)
		2: # 入队（含创建：name 为空=自己）
			_chat_line("green", "%s 加入队伍（现 %d 人）" % [nm if nm != "" else "你", int(info["size"])])
		3: # 某人离开
			party_members.erase(nm)
			_chat_line("gray", "%s 离开了队伍" % nm)
			_refresh_party()
		4: # 解散
			party_members.clear()
			party_size = 0
			_chat_line("gray", "队伍已解散")
			_refresh_party()
		5: # 花名册头：随后逐个 party_member 帧重建
			party_size = int(info["size"])
			party_members.clear()
			_refresh_party()
		6: # 被拒
			_chat_line("red", "组队请求被拒：%s" % info["text"])


func _on_party_member(info: Dictionary) -> void:
	party_members[String(info["name"])] = info
	_refresh_party()


func _refresh_party() -> void:
	if party_members.is_empty():
		lbl_party.visible = false
		return
	lbl_party.visible = true
	var lines: Array[String] = []
	for n in party_members:
		var m: Dictionary = party_members[n]
		var tag := " ★" if int(m["self"]) == 1 else ""
		lines.append("%s Lv%d %d/%d%s" % [n, int(m["level"]), int(m["hp"]), int(m["maxhp"]), tag])
	lbl_party.text = "—— 队伍 %d/%d ——\n%s" % [party_members.size(), maxi(party_size, party_members.size()), "\n".join(lines)]


func _on_projectile(info: Dictionary) -> void:
	var from_v: EntityView = views.get(int(info["src"]))
	var to_v: EntityView = views.get(int(info["dst"]))
	if from_v == null and int(info["src"]) == self_eid:
		from_v = views.get(self_eid)
	if from_v == null or to_v == null:
		return # 目标不在本地视野（远处/已消失）：跳过表现
	var model := int(info["model"])
	var p := ProjectileFX.new()
	p.from = from_v.position
	p.to = to_v.position
	p.dur = maxf(0.06, int(info["flight_ms"]) / 1000.0)
	if model / 100 == 3: # 弓手：箭矢
		p.arrow = true
		p.col = Color8(215, 200, 150)
	else: # 法师球体系：201 火球 / 202 雷爆 / 203 流星 / 204 冰陨
		p.col = [Color8(255, 140, 50), Color8(190, 230, 110), Color8(255, 90, 80), Color8(150, 220, 255)][clampi(model % 100 - 1, 0, 3)]
	fx_root.add_child(p)


func _on_skill_area(info: Dictionary) -> void:
	var fx := SkillAreaFX.new()
	fx.position = Vector2(int(info["xq"]) / 4.0 * TILE, -int(info["yq"]) / 4.0 * TILE)
	fx.radius = maxf(1.0, int(info["rq"]) / 4.0) * TILE
	fx.sector = int(info["kind"]) == 2
	fx.col = Color(0.9, 0.7, 0.3) if int(info["skill"]) == 3 else Color(0.55, 0.85, 1.0)
	fx_root.add_child(fx)


# P6 指针批 D2b：HP/MP 红蓝球。Godot 4 的 CanvasItem 没有 draw_set_clip，改用"圆缺多边形"
# 画水面：沿圆底弧采样一串点，闭合即下半个圆盘（水面=弦）。只在 set_v 里 queue_redraw，无每帧开销。
class Orb:
	extends Control
	var col := Color8(212, 62, 54)
	var ratio := 1.0
	var _shown := 1.0 # C5：水面过渡——受击/喝药时液面 0.2s 内涨落，不再一格一格瞬跳

	func set_v(cur: float, mx: float) -> void:
		ratio = clampf(cur / mx, 0.0, 1.0) if mx > 0.0 else 0.0
		queue_redraw()

	func _process(dt: float) -> void:
		if not is_equal_approx(_shown, ratio):
			_shown = lerpf(_shown, ratio, minf(1.0, 12.0 * dt))
			if absf(_shown - ratio) < 0.002:
				_shown = ratio
			queue_redraw()

	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.5 - 2.0 # C6：让出 2px 给铜环
		var c := size * 0.5
		draw_circle(c, r + 2.0, Color(0.04, 0.03, 0.02, 0.95)) # 外墨线
		draw_arc(c, r + 1.0, 0.0, TAU, 56, Color(0.48, 0.38, 0.2), 2.0) # 铜环（与面板框同色族）
		draw_arc(c, r + 1.0, -2.4, -0.6, 24, Color(0.78, 0.62, 0.33), 1.0) # 左上受光
		draw_arc(c, r + 1.0, 0.7, 2.4, 24, Color(0.29, 0.23, 0.12), 1.0) # 右下背光
		draw_circle(c, r, Color(0.05, 0.06, 0.09, 0.9)) # 球壳底
		var fr := r - 1.0
		if _shown > 0.004 and fr > 1.0:
			# 水面圆缺：y 越大越靠底，angle a0=asin(dy/fr)，扫过 [a0, PI-a0] 即水面以下的圆弧
			var water := c.y - fr + fr * 2.0 * (1.0 - _shown)
			var a0 := asin(clampf((water - c.y) / fr, -1.0, 1.0))
			var pts := PackedVector2Array()
			for k in range(27):
				var a := a0 + (PI - 2.0 * a0) * (float(k) / 26.0)
				pts.append(c + Vector2(cos(a), sin(a)) * fr)
			draw_colored_polygon(pts, col)
		for k in 4: # 四铆钉压在环带上（斜 45° 位，和面板角钉同语言）
			var ra := PI * 0.25 * (2.0 * k + 1.0)
			draw_circle(c + Vector2(cos(ra), sin(ra)) * (r + 1.0), 1.4, Color(0.79, 0.66, 0.42))
		draw_circle(c + Vector2(-r * 0.3, -r * 0.36), r * 0.16, Color(1, 1, 1, 0.16)) # 反光


class ProjectileFX:
	extends Node2D
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	var dur := 0.3
	var t := 0.0
	var col := Color8(255, 140, 50)
	var arrow := false

	func _process(dt: float) -> void:
		t += dt
		if t >= dur:
			queue_free()
			return
		position = from.lerp(to, clampf(t / dur, 0.0, 1.0))
		queue_redraw()

	func _draw() -> void:
		if arrow:
			var d := (to - from).normalized()
			if d == Vector2.ZERO:
				d = Vector2.RIGHT
			draw_line(-d * 11.0, d * 3.0, col, 2.0)
			draw_colored_polygon(PackedVector2Array([
				d * 10.0, d * 2.0 + d.rotated(2.4) * 4.0, d * 2.0 + d.rotated(-2.4) * 4.0,
			]), col)
		else:
			draw_circle(Vector2.ZERO, 8.0, Color(col.r, col.g, col.b, 0.22))
			draw_circle(Vector2.ZERO, 4.0, col)
			draw_circle(Vector2.ZERO, 1.6, Color(1, 1, 1, 0.9))


class SkillAreaFX:
	extends Node2D
	var radius := 40.0
	var t := 0.0
	var life := 0.6
	var sector := false
	var col := Color(0.55, 0.85, 1.0)

	func _process(dt: float) -> void:
		t += dt
		if t >= life:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var a := 1.0 - t / life
		var grow := 1.0 + 0.1 * t / life
		draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.35)) # 地面透视，同传送门画法
		var c := Color(col.r, col.g, col.b)
		if sector: # 扇形（无方向信息：断环示意）
			for i in 8:
				draw_arc(Vector2.ZERO, radius * grow, i * TAU / 8.0 + 0.12, (i + 1) * TAU / 8.0 - 0.12, 6, Color(c.r, c.g, c.b, 0.8 * a), 3.0)
		else:
			draw_circle(Vector2.ZERO, radius * grow, Color(c.r, c.g, c.b, 0.13 * a))
			draw_arc(Vector2.ZERO, radius * grow, 0, TAU, 48, Color(c.r, c.g, c.b, 0.75 * a), 2.0)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


# ---------- P4 常驻覆盖层：雷达小地图 / 屏外掉落方向箭头 ----------

class MinimapFX:
	extends Control
	var host
	var _tex9: Texture2D # C6：雷达外框走 panel9 九宫格（懒加载；_draw 里不能碰 load 竞争）
	const SKIN_M := 10.0 # panel9 的纹理留边（与 host._sb9 同口径）

	func _process(_d: float) -> void:
		queue_redraw()

	# C6 原用 StyleBoxTexture.draw(self,...)——脚本层该绑定第一参要 RID 不是 CanvasItem，
	# 每帧刷 "canvas_item is null"（窗口里其实没画出来）。改为手铺九宫格，走 draw_texture_rect
	# 同 Orb/雷达点一样的可靠原语。
	func _draw() -> void:
		if _tex9 == null and host != null:
			_tex9 = host._tex("panel9")
		if _tex9 != null:
			var tw: float = float(_tex9.get_width())
			var th: float = float(_tex9.get_height())
			var m: float = SKIN_M
			var sw: float = size.x
			var sh: float = size.y
			# 四角（1:1 原样贴）
			draw_texture_rect_region(_tex9, Rect2(0, 0, m, m), Rect2(0, 0, m, m))
			draw_texture_rect_region(_tex9, Rect2(sw - m, 0, m, m), Rect2(tw - m, 0, m, m))
			draw_texture_rect_region(_tex9, Rect2(0, sh - m, m, m), Rect2(0, th - m, m, m))
			draw_texture_rect_region(_tex9, Rect2(sw - m, sh - m, m, m), Rect2(tw - m, th - m, m, m))
			# 四边（单向拉伸）
			draw_texture_rect_region(_tex9, Rect2(m, 0, sw - 2 * m, m), Rect2(m, 0, tw - 2 * m, m))
			draw_texture_rect_region(_tex9, Rect2(m, sh - m, sw - 2 * m, m), Rect2(m, th - m, tw - 2 * m, m))
			draw_texture_rect_region(_tex9, Rect2(0, m, m, sh - 2 * m), Rect2(0, m, m, th - 2 * m))
			draw_texture_rect_region(_tex9, Rect2(sw - m, m, m, sh - 2 * m), Rect2(tw - m, m, m, th - 2 * m))
			# 中心（拉伸铺满）
			draw_texture_rect_region(_tex9, Rect2(m, m, sw - 2 * m, sh - 2 * m), Rect2(m, m, tw - 2 * m, th - 2 * m))
		else:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.05, 0.03, 0.72))
		if host == null or host.self_eid == 0:
			draw_string(UIF.FONT, Vector2(6, 16), "载入地图…",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.7, 0.8, 0.7))
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.5, 0.7, 0.5, 0.5), false, 1.0)
			return
		var mw: float = host.map_view.map_size.x
		var mh: float = host.map_view.map_size.y
		# 以玩家为中心的局部雷达（±24 格）：自己永远在正中；全图看 M 键面板
		var me: Vector2 = host.self_pos
		var span := 48.0
		var s: float = minf(size.x, size.y) / span
		var ctr := size * 0.5
		# 地图边界（走到边缘时可见框线）
		draw_rect(Rect2(ctr + Vector2(-me.x, -(mh - me.y)) * s, Vector2(mw, mh) * s),
			Color(0.5, 0.7, 0.5, 0.55), false, 1.0)
		# 32 格参考网格（随移动滚动，直观体现“我在走”）
		for gx in range((int(me.x - span * 0.5) / 32) * 32, int(me.x + span * 0.5) + 32, 32):
			if gx >= 0 and gx <= int(mw):
				var px: float = ctr.x + (gx - me.x) * s
				draw_line(Vector2(px, 0), Vector2(px, size.y), Color(0.5, 0.7, 0.5, 0.12))
		for gy in range((int(me.y - span * 0.5) / 32) * 32, int(me.y + span * 0.5) + 32, 32):
			if gy >= 0 and gy <= int(mh):
				var py: float = ctr.y - (gy - me.y) * s
				draw_line(Vector2(0, py), Vector2(size.x, py), Color(0.5, 0.7, 0.5, 0.12))
		# P5 世界层：阻挡 run 铺底（逐格权威）+ 建筑矩形描边（外观层）
		var mv = host.map_view
		for cr in mv.cell_runs:
			var cy: int = int(cr["y"])
			if cy < int(me.y - span * 0.5) - 1 or cy > int(me.y + span * 0.5) + 1:
				continue
			var cx0: float = ctr.x + (int(cr["x"]) - me.x) * s
			var cw: float = float(int(cr["run"])) * s
			if cx0 > size.x or cx0 + cw < 0:
				continue
			draw_rect(Rect2(cx0, ctr.y - (cy + 1 - me.y) * s, cw, maxf(s, 1.0)), Color(0.06, 0.09, 0.07, 0.95))
		for st in mv.structs:
			var rx: float = ctr.x + (int(st["x"]) - me.x) * s
			var ry: float = ctr.y - (int(st["y"]) + int(st["h"]) - me.y) * s
			var rsz := Vector2(float(int(st["w"])) * s, float(int(st["h"])) * s)
			if rx > size.x or ry > size.y or rx + rsz.x < 0.0 or ry + rsz.y < 0.0:
				continue
			var bc := Color(0.72, 0.62, 0.44)
			match int(st["kind"]):
				2, 3: bc = Color(0.70, 0.72, 0.78) # 墙/塔
				4: bc = Color(0.38, 0.72, 0.40) # 树
				5: bc = Color(0.60, 0.56, 0.52) # 岩
				11: bc = Color(0.46, 0.76, 0.92) # 水晶
			var fill_a := 0.10 if int(st["flags"]) & 1 != 0 else 0.04
			draw_rect(Rect2(rx, ry, rsz.x, rsz.y), Color(bc.r, bc.g, bc.b, fill_a))
			draw_rect(Rect2(rx, ry, rsz.x, rsz.y), Color(bc.r, bc.g, bc.b, 0.62), false, 1.0)
		for eid in host.views:
			var v = host.views[eid]
			if v.dead:
				continue
			var is_me: bool = int(v.eid) == int(host.self_eid)
			var c := Color(0.85, 0.3, 0.3)
			match int(v.kind):
				1: c = Color(0.5, 0.95, 0.6)
				2: c = Color(0.85, 0.3, 0.3)
				3: c = Color(0.92, 0.82, 0.3)
				4: c = Color(1, 0.75, 0.2)
				5: c = Color(0.4, 0.8, 1)
			var pt: Vector2 = ctr + Vector2(v.target.x - me.x, -(v.target.y - me.y)) * s
			if is_me:
				c = Color(1, 1, 1)
				draw_circle(pt, 5.5, Color(1, 1, 1, 0.25))
			draw_circle(pt, 2.6 if is_me else 1.8, c)
		# 上=北
		draw_string(UIF.FONT, Vector2(size.x - 16, 14), "N",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.8, 0.9, 0.8, 0.8))
		draw_string(UIF.FONT, Vector2(6, 16), "雷达 %s" % String(host.map_label),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.8, 0.9, 0.8))


class EdgeArrows:
	extends Control
	var host

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if host == null or host.self_eid == 0:
			return
		var vp := get_viewport_rect().size
		var wt := get_viewport().get_canvas_transform()
		var center := vp * 0.5
		var m := 26.0
		var n := 0
		for eid in host.views:
			var v = host.views[eid]
			if int(v.kind) != 4 or v.dead:
				continue
			var sp: Vector2 = wt * v.position
			if sp.x > m and sp.x < vp.x - m and sp.y > m and sp.y < vp.y - m:
				continue # 已在屏内
			var dir := (sp - center)
			if dir.length_squared() < 1.0:
				continue
			dir = dir.normalized()
			var ts: Array[float] = []
			if dir.x > 0.001:
				ts.append((vp.x - m - center.x) / dir.x)
			elif dir.x < -0.001:
				ts.append((m - center.x) / dir.x)
			if dir.y > 0.001:
				ts.append((vp.y - m - center.y) / dir.y)
			elif dir.y < -0.001:
				ts.append((m - center.y) / dir.y)
			if ts.is_empty():
				continue
			ts.sort()
			var pos := center + dir * maxf(0.0, ts[0])
			var tip := pos + dir * 9.0
			var b1 := pos + dir.rotated(2.5) * 7.0
			var b2 := pos + dir.rotated(-2.5) * 7.0
			draw_colored_polygon(PackedVector2Array([tip, b1, b2]), Color(1, 0.8, 0.2, 0.9))
			n += 1
			if n >= 6:
				break


func _input_dir() -> int:
	var ax := 0
	var ay := 0
	# 重绑只动 WASD，方向键永久保留：改完键还能走，是"改坏了也救得回来"的底线。
	if Input.is_key_pressed(_key("move_left")) or Input.is_key_pressed(KEY_LEFT):
		ax -= 1
	if Input.is_key_pressed(_key("move_right")) or Input.is_key_pressed(KEY_RIGHT):
		ax += 1
	if Input.is_key_pressed(_key("move_up")) or Input.is_key_pressed(KEY_UP):
		ay -= 1
	if Input.is_key_pressed(_key("move_down")) or Input.is_key_pressed(KEY_DOWN):
		ay += 1
	if ax == 0 and ay == 0:
		return 8
	var wy := -ay # 屏幕 → 世界（y 北正）
	var q := int(round(rad_to_deg(atan2(wy, ax)) / 45.0)) % 8
	if q < 0:
		q += 8
	return (2 - q + 8) % 8


func _process(dt: float) -> void:
	# P6 C1-2：断线横幅每秒自己刷"已断 Xs"。放在所有 return 之前——掉线时 self_eid 还在，
	# 但取证钩子那几段会提前 quit，横幅计时不能跟着停。
	if _banner_kind == "recon":
		_banner_tick -= dt
		if _banner_tick <= 0.0:
			_banner_tick = 1.0
			_refresh_banner_recon()
	# C5：目标条低频刷新（100ms 扫一次状态即可，掉血数字肉眼不需要更高频）
	_tgt_acc += dt
	if _tgt_acc >= 0.1:
		_tgt_acc = 0.0
		_refresh_target()
	# P6 C1-2 引导：等 char_info 落定再判等级，然后每帧推"走动/到级"两步。
	# 取证路径（--guideshot）必须走在 self_eid 那道 return 之前，且自己管展开时机。
	if guide_shot_n > 0:
		# 时间驱动而不是帧驱动：折叠判据本身就是 30s 定时，用帧数会在不同帧率下漂。
		if _guide_ms0 < 0.0:
			_guide_ms0 = float(Time.get_ticks_msec())
		var gel := float(Time.get_ticks_msec()) - _guide_ms0
		if self_eid != 0 and not guide_on and gel > 1200.0:
			_maybe_guide()
		if _guide_ph == 0 and guide_on and gel > 2500.0:
			_guide_ph = 1
			_shoot_guide("c1_guide_open")
		if _guide_ph == 1 and guide_collapsed and gel > GUIDE_MS + 2000.0:
			_guide_ph = 2
			_shoot_guide("c1_guide_fold")
			print("P6 C12 引导取证完成，退出")
			get_tree().quit(0)
			return
		if gel > float(guide_shot_n):
			_shoot_guide("c1_guide_timeout")
			print("P6 C12 FAIL 引导取证超时 ph=", _guide_ph, " guide_on=", guide_on, " eid=", self_eid)
			get_tree().quit(1)
			return
	# P6 C1-3 设置取证：--setshot=ms 是预算，--setedit=1 才动手改。
	# 两趟跑法才是判据：A 趟改完退出（落盘），B 趟只读回（证明文件真被吃进去了），
	# 单看一趟永远分不清"内存里改了"和"存下来了"。
	if set_shot_n > 0:
		if _set_ms0 < 0.0:
			_set_ms0 = float(Time.get_ticks_msec())
		var sel := float(Time.get_ticks_msec()) - _set_ms0
		if _set_ph == 0 and self_eid != 0 and sel > 1500.0:
			_set_ph = 1
			_panel_show(panel_sys, "sys", _rebuild_sys) # 走玩家那条开屏路径，不是自己拼 visible
			set_open = true
			keys_open = true
			_rebuild_sys()
		if _set_ph == 1 and sel > 2300.0:
			_set_ph = 2
			_shoot_set("c13_set_panel")
			if set_edit:
				_set_edit_run()
			else:
				_set_ph = 3
		if _set_ph == 2 and sel > 3200.0:
			_set_ph = 3
			_rebuild_sys()
		if _set_ph == 3 and sel > 3800.0:
			_set_ph = 4
			_shoot_set("c13_set_after")
			var sc = panel_sys.get_child(2)
			if sc is ScrollContainer:
				# 键位段夹在滑条与账号自助中间：先滚到底拿到真实上限，再回退到键位开头，
				# 直接写一个像素数会在不同字号/缩放下拍到别的内容。
				sc.scroll_vertical = 100000
				sc.scroll_vertical = maxi(int(sc.scroll_vertical) - 500, 0)
		if _set_ph == 4 and sel > 4400.0:
			_set_ph = 5
			_shoot_set("c13_set_keys")
			_dump_settings("P6 C13")
			print("P6 C13 设置取证完成 edit=", set_edit)
			get_tree().quit(0)
			return
		if sel > float(set_shot_n):
			_dump_settings("P6 C13 FAIL 超时 ph=%d" % _set_ph)
			get_tree().quit(1)
			return
	# P6 C1-4 音频取证：--audioshot=ms。判据不是"包里有 wav"，而是"真打起来的时候响了"，
	# 所以这条路走完整个链路：进世界 → GM 召怪 → 锁目标 → 开自动战斗 → 让服务端伤害帧流过来
	# → 数 sfx_played 计数 + 读两条总线的峰值。峰值只在窗口模式有意义（headless 是 Dummy
	# 驱动，声音根本不进混音器），所以这条取证用窗口跑，不用 --headless。
	if audio_shot_ms > 0:
		if _audio_ms0 < 0.0:
			_audio_ms0 = float(Time.get_ticks_msec())
		var ael := float(Time.get_ticks_msec()) - _audio_ms0
		if _audio_ph == 0 and self_eid != 0 and ael > 1500.0:
			_audio_ph = 1
		if _audio_ph == 1 and ael > 2200.0:
			# 锁目标要重试：跳图（--goto）之后 self_eid 会变、布点带里的怪也要走进程里才可见。
			# 固定时刻判一次会把"其实有怪"读成"没怪"，那这条取证就退化成只放了个试听。
			if target_eid == 0:
				_set_target(_nearest_mob())
			if target_eid == 0 and ael > 3400.0 and _audio_try == 0:
				_audio_try = 1
				session.send_gm("spawnmob") # 附近确实没怪时拉一只（仅 -allow-gm 的开发服有效）
			if target_eid != 0 or ael > 5600.0:
				_audio_ph = 2
				if target_eid != 0:
					auto_fight = true
					session.send_action(1, target_eid)
					print("P6 C14 开打 target=", target_eid, " 已进图=", map_label)
				else:
					print("P6 C14 WARN 没锁到怪，只有试听没有实战命中音")
		if _audio_ph == 2 and ael >= float(audio_shot_ms):
			_audio_ph = 3
			# 每条素材真放一次（min_gap=0）：证明 res:// 载得动、总线路由通、时长对
			for k in SFX:
				_sfx(k, -6.0, 0)
			_panel_show(panel_sys, "sys", _rebuild_sys)
			set_open = true
			_rebuild_sys()
		if _audio_ph == 3 and ael >= float(audio_shot_ms) + 300.0:
			_audio_ph = 4
			_shoot_set("c14_audio_f6")
			_dump_settings("P6 C14")
			var pv := ""
			for k in ["music", "sfx"]:
				var idx := int(_bus[k])
				pv += " %s=%s" % [k, ("n/a" if idx < 0 else "%.1fdB" % AudioServer.get_bus_peak_volume_left_db(idx, 0))]
			print("P6 C14 PEAK", pv, " 命中帧=", self_beats, "（峰值刚在试听后 300ms 读，太晚就读不到短音）")
			print("P6 C14 音频取证完成")
			get_tree().quit(0)
			return
		if ael > float(audio_shot_ms) + 4000.0:
			_dump_settings("P6 C14 FAIL 超时 ph=%d" % _audio_ph)
			get_tree().quit(1)
			return
	# P6 C1-2 版本不符横幅取证：横幅由服务端 -strict-digest 那道闸门真拦出来的（不是伪造状态），
	# 上屏后等 500ms 让弹窗/横幅都画完再截——刚 set 的那一帧截到的是空条。
	if upd_shot and upd_shot_at == 0.0 and _banner_kind == "update":
		upd_shot_at = float(Time.get_ticks_msec()) + 500.0
	if upd_shot_at > 0.0 and float(Time.get_ticks_msec()) >= upd_shot_at:
		upd_shot_at = -1.0
		_shoot_banner("c1_net_update")
		print("P6 C12 版本不符横幅取证完成")
		get_tree().quit(0)
		return
	# P6 C1-2 被踢横幅取证：等 400ms 让横幅上屏，截完就走（不拖到退避/超时那套状态机里）。
	if kick_shot_at > 0.0 and float(Time.get_ticks_msec()) >= kick_shot_at:
		kick_shot_at = -1.0
		_shoot_banner("c1_net_kick")
		print("P6 C12 被踢横幅取证完成")
		get_tree().quit(0)
		return
	# P6 C1-2 断线横幅取证：一条状态机拍三张——"正在退避"、"封顶放弃"、"链路回来横幅自己收掉"。
	# 触发用**横幅本身**而不是掐链路的时刻：真实场景是"服务器重启"，横幅出现的时间点由服务端决定，
	# 拿 nel 对齐会在客户端早起步/晚起步时把窗口错开（实测 --netdrop 打活服时横幅只活 1s，第一版就是这么拍空的）。
	# 只有显式挂了取证开关才进这台状态机：recon_hold 是"横幅出现后等多久拍"的等待量（有默认值），
	# 不是开关。早先把它写进判定条件，等于每个正常客户端跑满 90s 都会被"取证超时"自己关掉。
	if net_drop_at > 0.0 or dead_shot:
		if _run_ms0 < 0.0:
			_run_ms0 = float(Time.get_ticks_msec())
		if recon_cap > 0 and session.recon_max_try != recon_cap:
			session.recon_max_try = recon_cap
		if conn_to > 0.0 and session.conn_timeout != conn_to:
			session.conn_timeout = conn_to
		var nel := float(Time.get_ticks_msec()) - _run_ms0
		if net_drop_at > 0.0 and _net_ph == 0 and nel >= net_drop_at:
			session.debug_drop()
			print("P6 C12 取证 掐链路 t=", int(nel), "ms kind=", _banner_kind)
		if _net_ph == 0 and _banner_kind == "recon":
			_net_ph = 1
			_net_t0 = nel
		if _net_ph == 1 and nel - _net_t0 >= recon_hold:
			_net_ph = 2
			# 两种措辞是两条判据，分开存图：跑过世界的叫"掉线"，一次都没连上的叫"连不上"，
			# 共用一个文件名的话后跑的那次会把前一张覆盖掉。
			_shoot_banner("c1_net_recon" if session.ever_up else "c1_net_dead")
			if not dead_shot:
				print("P6 C12 断线横幅取证完成（随后自动重连会自己回来）")
				get_tree().quit(0)
				return
		if dead_shot and _net_ph == 2 and _banner_kind == "gaveup":
			_net_ph = 3
			_shoot_banner("c1_net_gaveup")
			print("P6 C12 放弃横幅取证完成")
			get_tree().quit(0)
			return
		# 另一半判据：链路回来时横幅必须**自己收掉**。只加不说=玩家永远看到"正在重试"，
		# 和没做一样。这条只在 --deadshot=1 时开（配合 --netdrop 打活服，等它自己爬回来）。
		if dead_shot and _net_ph == 2 and _banner_kind == "" and session.connected_once:
			_net_ph = 4
			_shoot_banner("c1_net_back")
			print("P6 C12 链路恢复，横幅已收（重试 %d 次后回来）" % session.recon_try)
			get_tree().quit(0)
			return
		if dead_shot and _net_ph == 1 and _banner_kind == "" and session.connected_once:
			# 服起得快，横幅还没撑到 reconhold 就收了：那也算恢复证据，只是拍不到"已断 Xs"。
			_net_ph = 4
			_shoot_banner("c1_net_back")
			print("P6 C12 链路恢复（横幅只活了 %dms，没到取证窗口）" % int(nel - _net_t0))
			get_tree().quit(0)
			return
		if nel > 90000.0:
			_shoot_banner("c1_net_timeout")
			print("P6 C12 FAIL 断线取证超时 ph=", _net_ph, " kind=", _banner_kind, " tls=", session.tls_state)
			get_tree().quit(1)
			return
	if guide_pending and self_eid != 0:
		_guide_wait -= dt
		if _guide_wait <= 0.0:
			guide_pending = false
			_maybe_guide()
	_guide_tick()
	# P6 B5 旧包取证：闸门在 hello 阶段就断了，self_eid 永远是 0（下面第二行就 return），
	# 所以这条截图路径必须放在最前面——它拍的是"拒绝弹窗画没画出来"，与世界无关。
	if update_shot_n > 0:
		_update_shot_cnt += 1
		if _update_shot_cnt >= update_shot_n:
			var img := get_viewport().get_texture().get_image()
			var nm: String = shot_name if shot_name != "" else "b5_update"
			img.save_png(_shot_dir() + "/" + nm + ".png")
			print("B5 SHOT %s blocked=%s dlg=%s text=%s" % [
				nm, str(session.update_block != ""), str(notice_dlg.visible),
				notice_dlg_lbl.text.replace("\n", " ⏎ ")])
			get_tree().quit(0)
			return
	# P6 C1-5 字库取证：证明"屏上的中文是包里的字体画的"，而不是系统字体回落。
	# 三个数缺一不可：世界层 draw_string 用的字体（UIF.FONT）、Theme 的 default_font、
	# 以及一个 Label 实际取到的字体。第三条才是玩家看到的那条路——只测前两条，
	# "project.godot 引了 Theme 但控件另有覆盖"这种坑就漏了。
	if font_check_n > 0:
		_fc_cnt += 1   # 不用 Engine.get_frames_drawn()：无头模式不推帧，那个数永远是 0（C1-1 的钩子同理用自建计数）
	if font_check_n > 0 and _fc_cnt >= font_check_n:
		print("C15 ", UIF.describe())
		var proj := ThemeDB.get_project_theme()          # = project.godot 的 gui/theme/custom
		var tf: Font = proj.default_font if proj != null else null
		var lf: Font = lbl_status.get_theme_font("font") if is_instance_valid(lbl_status) else null
		print("C15 THEME default=", (tf.resource_path if tf != null else "(null)"),
			" label=", (lf.resource_path if lf != null else "(null)"),
			" size=", (lbl_status.get_theme_font_size("font_size") if is_instance_valid(lbl_status) else -1))
		if shot_name != "":
			var fi := get_viewport().get_texture().get_image()
			var fn: String = shot_name if shot_name.ends_with(".png") else shot_name + ".png"
			fi.save_png(_shot_dir() + "/" + fn)
			print("C15 SHOT ", fn)
		get_tree().quit(0)
		return
	# P6 C1-1 首屏取证：拍"玩家第一眼看到的"，与 --updateshot 同理必须走在 self_eid 那道 return 前面
	# （首屏阶段根本还没连服）。`--launchgo=帧` 到点自动点「进入世界」，用来证明整条路不碰命令行。
	if launch_shot_n > 0 or launch_go_at > 0:
		_launch_cnt += 1
		if launch_notice_at > 0 and _launch_cnt == launch_notice_at:
			_open_notice() # P6 C4 取证：先开面板再拍，判据是"首屏可看"不是"按钮存在"
		if launch_go_at > 0 and _launch_cnt == launch_go_at and launch_on:
			_launch_go(launch_go_act == "quick", launch_go_act == "register")
			# 名字要在 _launch_go 之后读：quick 那条是它现取的随机名。
			var act := "进入世界"
			if launch_go_act == "quick":
				act = "快速开始"
			elif launch_go_act == "register":
				act = "只注册新账号"
			print("P6 C11 取证 自动点「", act, "」 name=", char_name, " class=", class_id, " host=", host, ":", port)
		if launch_shot_n > 0 and _launch_cnt >= launch_shot_n:
			var li := get_viewport().get_texture().get_image()
			var ln: String = shot_name if shot_name != "" else "c1_launch"
			if not ln.ends_with(".png"):
				ln += ".png"
			li.save_png(_shot_dir() + "/" + ln)
			print("P6 C11 SHOT %s launch_on=%s srv=%s:%d name=%s entered=%d" % [
				ln, str(launch_on), host, port, char_name, self_eid])
			get_tree().quit(0)
			return
	# P6 C0-4：这条必须走在 self_eid 那道 return 前面。判据是"旧包启动 10s 内拿到新包链接"，
	# 而 welcome 之后还要注册/登录/进图/建场景——把拉清单挂在"已经能动了"之后，
	# 首次进图慢一点就会把 8s 预算吃光，玩家看到的就是"超时没拿到"而不是"有新版"。
	_tick_update()
	if self_eid == 0:
		return
	var d := _input_dir()
	# P6 试玩批 D1 指针优先：键盘有输入就让键盘说话（清掉点击目标）；键盘没输入时把 move_target
	# 换算成 8 向。到达（<~0.35 格）就地停，下面本地预测若原地不动＝撞阻挡也一并清除，
	# 免得对着墙无限推。触摸在 Godot 里走 touch→mouse 模拟，自然并入同一条左键路径。
	var _mt := false
	if d < 8:
		move_target = Vector2.INF
		_goto_pickup = 0 # C7：键盘接管＝点地/点物的"走过去"意图作废
		_goto_npc = 0
		_goto_portal = 0
		_goto_acc = 0.0
		_goto_age = 0.0
	elif move_target != Vector2.INF:
		var dtm := move_target - self_pos
		if dtm.length_squared() < 0.12:
			move_target = Vector2.INF
		else:
			d = posmod(2 - int(round(rad_to_deg(atan2(dtm.y, dtm.x)) / 45.0)), 8)
			_mt = true
	# ---- C7 按住态兜底：以 is_mouse_button_pressed 每帧为准，不依赖释放事件。
	# Alt-Tab/失焦会吞掉 button_release，纯事件驱动会"永远在走/永远在砍"。
	# 面板打开同样松手：指针已归 GUI（与 _unhandled_input 的接管条件互为闭环）。
	var _gui := _any_panel() or inv_open or npc_open or gm_edit.visible
	var _rb_phys := _sim_no_release or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	var _lb_phys := _sim_no_release or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if _rb_held and (not _rb_phys or _gui or not alive):
		_rb_held = false
	if _lb_held and (not _lb_phys or _gui or not alive):
		_lb_held = false
	if _lw_held and (not _lb_phys or _gui or not alive):
		_lw_held = false
	if d >= 8 and _lw_held and not _gui and alive:
		# C8：左键按住＝朝光标持续走（D2，原右键通道）。14px 死区：光标停在人物身上时原地不转圈。
		var sp0 := Vector2(self_pos.x * TILE, -self_pos.y * TILE)
		var vr := get_global_mouse_position() - sp0
		if vr.length() > 14.0:
			d = posmod(2 - int(round(rad_to_deg(atan2(vr.y, vr.x)) / 45.0)), 8)
	if walk_dir >= 0 and _walk_sent and d == 8:
		d = walk_dir # --walk 证据图：无键盘输入时保持行进方向（本地预测与服务端同向）
	if d != self_dir:
		if d < 8 and auto_fight:
			auto_fight = false
			session.send_action(8) # 移动脱离自动战斗（与服务端一致）
		# 换向合并窗 80ms：贴墙滑动/绕怪时 8 向会在两档之间来回抖，逐帧发=自己撞限流。
		# 本地预测照旧即时换向（手感不卡），只是"告诉服务端"这件事合并一下。
		var _now_ms := Time.get_ticks_msec()
		if _now_ms - _last_move_sent_ms >= 80:
			_last_move_sent_ms = _now_ms
			self_dir = d
			session.send_move(d)
		else:
			self_dir = d # 本地先行，服务端下一拍再对齐（entity_sync 本就允许小纠偏）
	var _pre := self_pos
	if self_dir < 8:
		var step := Vector2(DIR_DX[self_dir], DIR_DY[self_dir]) * PLAYER_SPEED * dt
		var nx := clampf(self_pos.x + step.x, 0.5, map_view.map_size.x - 0.5)
		var ny := clampf(self_pos.y + step.y, 0.5, map_view.map_size.y - 0.5)
		# P5 本地预测 = 服务端 tryStep 同规则：整步 → X 贴墙滑 → Y 贴墙滑 → 原地。
		# 权威仍在服务端（entity_sync 纠偏），此处只消"撞墙still滑动"的手感错觉。
		if map_view.walkable(nx, ny):
			self_pos = Vector2(nx, ny)
		elif step.x != 0.0 and map_view.walkable(nx, self_pos.y):
			self_pos = Vector2(nx, self_pos.y)
		elif step.y != 0.0 and map_view.walkable(self_pos.x, ny):
			self_pos = Vector2(self_pos.x, ny)
		if views.has(self_eid):
			views[self_eid].set_now(self_pos.x, self_pos.y, self_dir)
	# D1 撞墙即停：点击移动这一帧本地预测没挪动 = 正前方被挡，取消目标（键盘不受影响）
	if _mt and self_pos.distance_squared_to(_pre) < 1e-9:
		move_target = Vector2.INF
	# C7「走过去自动交互」到达判定：与点击时同一套服务端半径口径（掉落 2.2 / NPC·传送 3.2 格）。
	# 本地预测跑在服务端权威前面（80ms 方向合并+转向延迟≈1 格），到阈值只发一次会被判"距离过远"——
	# 所以进阈值后继续走、每 0.35s 重发，直到服务端把实体删掉/面板打开＝成功；4s 作废（被抢/被卡）。
	if _goto_pickup != 0:
		if not views.has(_goto_pickup):
			_goto_pickup = 0 # entity_del＝服务端已判拾取成功，意图自然收口
		elif _goto_age > 4.0:
			_goto_pickup = 0
		else:
			_goto_age += dt
			if _tiles_to(views[_goto_pickup].position) <= 2.2:
				_goto_acc += dt
				if _goto_acc >= 0.35:
					_goto_acc = 0.0
					print("C7ev send_pickup ", _goto_pickup, " cnt=", _worldshot_cnt)
					session.send_pickup(_goto_pickup)
			elif move_target == Vector2.INF:
				_goto_pickup = 0 # 墙把路掐了，够不着
	if _goto_npc != 0:
		if npc_open or not views.has(_goto_npc):
			_goto_npc = 0 # 对话面板开了＝成功；实体没了＝作废
		elif _goto_age > 4.0:
			_goto_npc = 0
		else:
			_goto_age += dt
			if _tiles_to(views[_goto_npc].position) <= 3.2:
				_goto_acc += dt
				if _goto_acc >= 0.35:
					_goto_acc = 0.0
					session.send_npc_talk(_goto_npc)
			elif move_target == Vector2.INF:
				_goto_npc = 0
	if _goto_portal != 0:
		if not views.has(_goto_portal):
			_goto_portal = 0 # 跳图成功＝旧图实体被清
		elif _goto_age > 4.0:
			_goto_portal = 0 # 等级不足/未开放：服务端一直拒，4s 后收手
		else:
			_goto_age += dt
			if _tiles_to(views[_goto_portal].position) <= 3.2:
				_goto_acc += dt
				if _goto_acc >= 0.35:
					_goto_acc = 0.0
					session.send_map_jump(_goto_portal)
			elif move_target == Vector2.INF:
				_goto_portal = 0
	_lb_acc += dt
	if _lb_acc >= 0.1: # 100ms 一拍：按住跟随 + 悬停光标形状 + 右键连拍共用，成本可忽略
		_lb_acc = 0.0
		if _rb_held and alive and not _gui and target_eid != 0 and views.has(target_eid):
			# C8：右键按住＝450ms 连拍绑定技能。冷却本地先挡（不白发给服务端打回 err35）。
			_rmb_acc += 0.1
			if _rmb_acc >= 0.45 and _skill_ready(_rmb_skill):
				_rmb_acc = 0.0
				_cast(_rmb_skill)
		if _lb_held and alive and not _gui and target_lock == 0:
			# 左键按住＝目标跟着光标下那只怪走（MU 按住连砍的换目标部分）。
			# 锁定时让位——"锁定"就是这个意思。攻击本身不用重发：act=1 已被挂机环持续持有。
			var gp := get_global_mouse_position()
			var pk := _pick_mobs(gp)
			if pk != 0 and pk != target_eid:
				_set_target(pk)
				session.send_action(1, pk)
		elif not _gui:
			# 悬停光标（MU/D2）：可交互的东西（怪/掉落/NPC/传送口）上手型，空地箭头。
			var gp := get_global_mouse_position()
			Input.set_default_cursor_shape(
				Input.CURSOR_POINTING_HAND
				if (_pick_mobs(gp) != 0 or _pick_drop(gp) != 0 or _pick_talk(gp) != 0)
				else Input.CURSOR_ARROW
			)
	var sp := Vector2(self_pos.x * TILE, -self_pos.y * TILE)
	cam.position = sp
	map_view.cam_tile = self_pos

	_ping_acc += dt
	if _ping_acc >= 2.0 and session.connected_once:
		_ping_acc = 0.0
		session.send_ping()

	if lbl_toast.visible and Time.get_ticks_msec() > _toast_until:
		lbl_toast.visible = false
	_tick_notice() # P6 B4：公告横幅/弹窗过期与维护倒计时的每秒刷新
	_refresh_skill_masks() # P6 B6-2：遮罩随剩余收缩（6 格，逐帧成本可忽略）
	_refresh_buff_chips()  # P6 B6-4：增益条剩余秒数（最多 max_slots 个 Label）

	# P4 挂机环：技能自动循环（~0.8s 一拍一次）+ 死亡 3s 自动复活
	if alive and auto_fight:
		_idle_cast_t += dt
		if _idle_cast_t >= 0.8:
			_idle_cast_t = 0.0
			# P6 B6-2：只放"真转好了"的槽。以前固定放槽 1，冷却生效后每拍都吃一次 err35，
			# 挂机表现为"技能不响"而看不到原因。
			for i in 6:
				if idle_skills[i] and int(st.get("skills", 1)) & (1 << i) != 0 and _skill_ready(i + 1):
					_mark_cast(i + 1)
					session.send_action(2, target_eid, i + 1)
					break
	if not alive and idle_revive and _death_at > 0.0 and Time.get_ticks_msec() - _death_at >= 3000:
		session.send_action(9)
		_death_at = -1.0

	# P4：面板开启时 0.5s 周期刷数值
	_ui_acc += dt
	if _ui_acc >= 0.5:
		_ui_acc = 0.0
		if panel_stack.has("status"):
			_rebuild_status()
		if panel_stack.has("map"):
			_rebuild_map()
		if panel_stack.has("sys"):
			_rebuild_sys()

	# --goto=图名（窗口目验）：进场后自动 GM 跳图，直接看到怪堆与像素形象
	# fight_shot 时跳图交给 D8 取证脚本（先补级再跳），避免同帧 goto 把 GM 路由丢进旧图
	if goto_map != "" and self_eid != 0 and not _goto_done and not fight_shot:
		_goto_done = true
		if gm_cmd != "" and gm_cmd.contains("revive"):
			session.send_action(9) # 先起尸再跳图：复活点跟殒命图，晚发就回不到目标图了
			_revive_done = true
		session.send_gm("goto " + goto_map)

	# P6 B6 取证：GM 串与"点人出手"都要等 self 就位（eid=0 时发出去就是打空气）
	if gm_cmd != "" and self_eid != 0 and not _gm_sent:
		_gm_sent = true
		for one in gm_cmd.split(";"):
			var s := one.strip_edges()
			if s == "revive": # 取证夹具：尸体状态在 savedb 里会跨跑保留，act=9 与按 R 同一出口
				if not _revive_done:
					session.send_action(9)
			elif s != "":
				session.send_gm(s)
	if pk_target != "" and self_eid != 0 and Time.get_ticks_msec() - _pk_last_ms > 700:
		var tid := _view_eid_by_name(pk_target)
		if tid != 0:
			_pk_last_ms = Time.get_ticks_msec()
			pk_sends += 1
			session.send_action(1, tid) # 与鼠标点人同一条出口（act=1 + 明确 target）
			_sfx("swing", -8.0) # 打玩家和打怪得听得出来是在出手，不然像对着空气按键

	# P6 C0-5 账号自助取证（不依赖 --worldshot：注销那一段发完就断连，self_eid 归零会让 worldshot 永不 ready）
	if acct_shot != "":
		_acct_shot_step()

	# P5 世界层自截图：--worldshot=帧数 --shotname=p5_town [--goto=图名]（窗口版）。
	# 只等"进场完成 + 世界层到齐 + 相机落位"，不喂 P4 造号数据 → 看到的就是纯地表摆位手感。
	if worldshot_n > 0:
		_worldshot_cnt += 1
		var layer_ok := map_view.struct_count > 0 and (map_view.cells_authoritative or map_view.cell_count == 0)
		if walk_dir >= 0 and layer_ok and self_eid != 0 and not _walk_sent:
			_walk_sent = true # 世界层到位后持续走（撞墙证据：末帧位置应停在阻挡格前）
			self_dir = walk_dir # 本地预测同向推进（自端位置靠预测，服务端只广播给他人）
			session.send_move(walk_dir)
		# C7 取证：--gm 的 level 发得太早会被服务端丢（进图未就绪 → 第一轮 Lv1 被草原怪打死）。
		# 走 fight 链同款节奏：王都、第 12 帧补级回血，之后 --goto 才把人送走。
		if c7_sim and self_eid != 0 and _worldshot_cnt == 12:
			session.send_gm("level 150")
			session.send_gm("heal")
		# P5 D8 演出取证：--fight=1 → 王都先补级（无跳图竞态，GM 必达）→ 跳目标图 → 召怪 → 锁怪开自动平A。
		# 不补级 Lv1 站桩会被怪打死（死=停拍，取不到挥击帧）；跳图会把角色从旧图 actor 迁走，
		# 与 goto 同帧发的 level 有被丢弃的竞态，所以等级一定在跳图之前、王都安全区里发。
		if fight_shot and self_eid != 0:
			if _fight_stage == 0 and _worldshot_cnt >= 12:
				_fight_stage = 1
				session.send_gm("level 150")
				session.send_gm("heal")
				if fight_fast:
					# 攻速 A/B 取证：+60 力满足 T1 剑需求，穿 spd=40 的快剑 → 面板 301ms（裸装 515ms）
					session.send_stat_alloc(1, 60)
					session.send_gm("give war_sword_t1")
					session.send_gm("wear war_sword_t1")
				print("P5 FIGHT stage1 补级 @frame 12 fast=", fight_fast)
			elif _fight_stage == 1 and _worldshot_cnt >= 60:
				_fight_stage = 2
				_goto_done = true
				if goto_map != "":
					session.send_gm("goto " + goto_map)
				print("P5 FIGHT stage2 跳图 → ", goto_map)
			elif _fight_stage == 2 and _worldshot_cnt >= worldshot_n - 150:
				_fight_stage = 3
				for i in maxi(0, fight_mobs):
					session.send_gm("spawnmob") # 脚边拉一队怪，保证命中帧连续
				print("P5 FIGHT stage3 召怪 @frame ", _worldshot_cnt)
			elif _fight_stage == 3 and _worldshot_cnt >= worldshot_n - 60:
				_fight_stage = 4
				session.send_gm("heal") # 取证窗口内保持存活（怪群围殴会打死，死=停拍）
				var t := _nearest_mob()
				if t != 0:
					_set_target(t)
				auto_fight = true
				session.send_action(1, target_eid)
				print("P5 FIGHT stage4 开打 target=", target_eid, " hp=", int(st["hp"]), "/", int(st["hp_max"]),
					" atk_ms=", int(st.get("atk_ms", 0)))
		# C7 操作批取证链（--c7=1，须与 --worldshot 连用）：召怪 → 合成左键双击（锁目标）
		# → 合成左键按住+warp（持续走）→ 交卷帧打印位移/锁定文本。鼠标事件直接喂给
		# _unhandled_input，判定走玩家同一条路径；窗口失焦问题由 _sim_no_release 兜住。
		if c7_sim and self_eid != 0 and alive and layer_ok:
			var cbase := worldshot_n
			if _c7_stage == 0 and _worldshot_cnt >= cbase - (40 if c7_sim == 2 else (140 if c7_sim == 3 else 150)):
				_c7_stage = 1
				if c7_sim == 3:
					session.send_gm("drop potion_mp_s 0 1") # 只留 GM 这一颗：killnearest 会 roll 第二颗；mp 键避开历次测试在出生点堆的 hp 药残骸（90s TTL 内同格难分）
					print("C7 mode3 落地掉落 @", _worldshot_cnt)
				else:
					session.send_gm("spawnmob")
					session.send_gm("spawnmob")
					print("C7 stage1 召怪 @", _worldshot_cnt)
			elif _c7_stage == 1 and _worldshot_cnt >= (cbase - 12 if c7_sim == 2 else cbase - 90):
				_c7_stage = 2
				session.send_gm("heal") # 召的怪会围殴，先垫一口再演点选
				if c7_sim == 3:
					# 模式3：找掉落实体 → 左键按住走开（拉开 >2.2 格）→ 再点它＝"走过去自动捡"
					for eid3 in views:
						if views[eid3].kind == 4 and eid3 > _c7_drop:
							_c7_drop = eid3 # 取最新 eid：出生点可能还压着上一号账号的过期前残骸
					if _c7_drop == 0:
						print("C7 mode3 WARN 视野里没有掉落实体")
						_c7_stage = 5
					else:
						_sim_no_release = true
						for o3 in [Vector2(0, 3), Vector2(-3, 0), Vector2(0, -3), Vector2(3, 0)]: # 3 格：>2.2 判据即可；y 向优先，避开 x=131/125 的传送口线（C9）
							var t3: Vector2 = self_pos + o3
							if map_view.walkable(t3.x, t3.y):
								var _w3 := Vector2(t3.x * TILE, -t3.y * TILE)
								for _w in 4: # 同帧迭代收敛 warp（相机 LERP 中单次外推会偏 30px+）
									_c7_warp(_w3)
									if (_w3 - get_global_mouse_position()).length() < 6.0:
										break
								_c7_click(MOUSE_BUTTON_LEFT) # C8：走开也走左键通道（空地按住＝持续走）
								print("C7 mode3 走开 → tile", t3, " lw=", str(_lw_held),
									" drop=", views[_c7_drop].position)
								break
				else:
					var kinds := {}
					var dead_n := 0
					for eid in views:
						var kk: int = views[eid].kind
						kinds[kk] = int(kinds.get(kk, 0)) + 1
						if kk == 2 and views[eid].dead:
							dead_n += 1
					print("C7 views 种类分布=", kinds, " 死=", dead_n)
					var cm := _nearest_mob()
					print("C7 nearest_mob=", cm)
					if cm != 0:
						_c7_mob = cm
						_c7_scr = Vector2.INF
						_c7_fr2 = 0
						_c7_try = 0 # C8：首击/双击移到 stage2（同帧 warp 修不掉系统性偏差，跨帧反馈收敛）
						print("C7 warp起点 世界gp=", get_global_mouse_position(), " 怪位=", views[cm].position)
			elif _c7_stage == 2 and _worldshot_cnt >= (cbase - 88 if c7_sim == 1 else cbase - 70):
				if c7_sim == 3:
					_lw_held = false # 到光标处停步，回头点掉落
					# 注意：不能直接改 self_dir=8——steering 靠 d!=self_dir 才会把停步发给
					# 服务端，手改＝服务端小人狂奔出 AOI（掉落/NPC/传送口集体 del）。
					_c7_scr = Vector2.INF
					_c7_stage = 3
					print("C7 mode3 已走开 pos=", self_pos,
						" 距掉落=%.2f格" % (_tiles_to(views[_c7_drop].position) if views.has(_c7_drop) else -1.0))
				else: # C8：模式1/2 点选跨帧反馈收敛（与 mode3 同因：warp 落点系统性偏差，同帧修不掉）
					if _c7_mob == 0 or not views.has(_c7_mob):
						_c7_stage = 3
						print("C7 stage2 WARN 怪没了，跳过点选收敛")
					else:
						var _mp: Vector2 = views[_c7_mob].position
						var _e8 := _mp - get_global_mouse_position()
						if _c7_fr2 != 0: # 首击已落：下一拍同目标第二击 → 双击锁定（<400ms）
							_c7_fr2 = 0
							_c7_stage = 3
							_c7_click(MOUSE_BUTTON_LEFT)
							print("C7 stage3 双击 lock=", target_lock, " 目标条=「", lbl_target.text, "」")
							if c7_sim == 1:
								_c7_click(MOUSE_BUTTON_RIGHT) # C8：光标已在怪上，右键＝选中+施放绑定槽
								print("C7 mode1 右键技能 slot=", _rmb_skill, " target=", target_eid,
									" 冷却遮罩=", skill_cd_until[maxi(_rmb_skill - 1, 0)] > Time.get_ticks_msec())
							if c7_sim == 2:
								_c7_stage = 5 # 模式2 到此为止：不按住走，怪留在光标下等存图
						elif _e8.length() > 6.0 and _c7_try < 8:
							_c7_try += 1
							if _c7_scr == Vector2.INF:
								_c7_warp(_mp) # 首拍：解析式给初值
								_c7_scr = get_viewport().get_mouse_position()
							else:
								_c7_scr += _e8
								Input.warp_mouse(_c7_scr)
						else:
							_c7_click(MOUSE_BUTTON_LEFT)
							_c7_fr2 = maxi(_worldshot_cnt, 1)
							_c7_scr = Vector2.INF
							print("C7 stage2 首击 target=", target_eid, " gp=", get_global_mouse_position(),
								" mob=", _mp, " err=", _e8.length(), " 拍=", _c7_try)
			elif _c7_stage == 3 and _worldshot_cnt >= (cbase - 38 if c7_sim == 3 else cbase - 60): # 模式3 要等走开段落定+相机停LERP 再 warp，否则光标外推会偏
				if c7_sim == 3:
					if not views.has(_c7_drop): # 掉落没了＝被捡（挂机环顺路）或超时消失：交卷口径直接收口
						_c7_stage = 4
						print("C7 mode3 掉落已不在视野（顺路捡/消失）@", _worldshot_cnt)
					else:
						var _still := self_pos.distance_squared_to(_c7_pos0) < 4e-4 # <0.02 格/帧＝人停相机稳
						_c7_pos0 = self_pos
						if not _still and _worldshot_cnt < cbase - 15:
							pass # 还在滑/相机还在跟：本帧不 warp 不点击（warp 外推吃的是上一拍变换，动中必偏）
						elif _c7_drop == 0 or not views.has(_c7_drop):
							_c7_stage = 4 # 没抓到过掉落（出生点残骸都被清）：直接交卷
						else:
							var _wp: Vector2 = views[_c7_drop].position
							var _e7 := _wp - get_global_mouse_position()
							if _e7.length() > 6.0 and _worldshot_cnt < cbase - 15:
								# 跨帧反馈收敛：warp 落点有系统性偏差（DPI/事件延迟），同帧重读只会拿到同一个旧值。
								# 画布恒等缩放（world px == screen px），把上一拍实测落点平移误差量即可。
								if _c7_scr == Vector2.INF:
									_c7_warp(_wp) # 首拍：解析式给初值
									_c7_scr = get_viewport().get_mouse_position()
								else:
									_c7_scr += _e7
									Input.warp_mouse(_c7_scr)
								print("C7 mode3 收敛 @", _worldshot_cnt, " err=", _e7)
							else:
								_c7_click(MOUSE_BUTTON_LEFT) # 远距离点掉落＝_goto_pickup（走近自动捡）
								if _goto_pickup == 0 and bag.size() == 0 and _worldshot_cnt < cbase - 15:
									print("C7 mode3 补点 @", _worldshot_cnt, " warp后gp=", get_global_mouse_position(),
										" 掉落位=", _wp, " 屏=", get_viewport().get_mouse_position(),
										" 变换=", get_viewport().get_canvas_transform())
								else:
									_c7_stage = 4
									print("C7 mode3 点掉落 goto=", _goto_pickup, " 背包=", bag.size())
				else:
					_c7_stage = 4
					_c7_pos0 = self_pos
					var offs := [Vector2(0, 6), Vector2(0, -6), Vector2(-6, 0), Vector2(6, 6)] # C9：6 格——4 格仍会撞进追击怪群 42px 点怪圈；且避开 x=131/125 传送口线
					for o in offs:
						var t2: Vector2 = self_pos + o
						if t2.x > 0.5 and t2.y > 0.5 and t2.x < map_view.map_size.x - 0.5 \
								and t2.y < map_view.map_size.y - 0.5 and map_view.walkable(t2.x, t2.y):
							_sim_no_release = true
							_c7_warp(Vector2(t2.x * TILE, -t2.y * TILE))
							_c7_click(MOUSE_BUTTON_LEFT) # C8：按住走迁到左键通道
							print("C7 stage4 左键按住走 → tile", t2, " lw_held=", str(_lw_held), " from=", self_pos)
							break
			elif _c7_stage == 4 and _worldshot_cnt >= (cbase - 4 if c7_sim == 3 else cbase - 6): # 交卷必须早于存图帧(320)：burst 模式计数到点即停
				_c7_stage = 5
				_lw_held = false # C8：交卷放行键按住走
				if c7_sim == 3:
					var _n4 := 0
					for _k4 in views:
						if views[_k4].kind == 4:
							_n4 += 1
					print("C7 mode3 交卷 pos=", self_pos, " 目标掉落实体=", str(views.has(_c7_drop)),
						" 视野掉落数=", _n4, " goto=", _goto_pickup, " 背包=", bag.size())
				else:
					print("C7 交卷 位移=%.2f格 pos %s → %s 目标条=「%s」" % [
						self_pos.distance_to(_c7_pos0), str(_c7_pos0), str(self_pos), lbl_target.text])
		var ready := self_eid != 0 and layer_ok and (goto_map == "" or _goto_done)
		if fight_shot:
			ready = ready and _fight_stage >= 4 and alive
			if _worldshot_cnt > worldshot_n + 150 and _shot_i < burst_n:
				# 取证脚本兜底：角色中途阵亡（alive=false）会让 ready 永远不成立 → 打印现场并退出非 0，不留窗口挂死
				print("P5 SHOT TIMEOUT stage=%d alive=%s hp=%d/%d beats=%d frame=%d" % [
					_fight_stage, str(alive), int(st["hp"]), int(st["hp_max"]), self_beats, _worldshot_cnt])
				get_tree().quit(1)
				return
		var base := worldshot_n
		# P6 B6 取证：--worldshot 过去只能拍世界层（P5 手感），要看到"状态面板 PK 行 / 红名"
		# 就得改走 --shot，而那条路径会硬塞 Lv150+一二转的造号数据，把 B6 的等级窗证据搅浑。
		# 所以这里补一个"拍前开面板"的钩子：只在传了 --open 时生效，P5 既有截图口径不变。
		# 提前 60 帧（≈1s）而不是存图那一帧开：get_texture().get_image() 取的是**上一帧**的渲染结果，
		# 同帧 visible=true 只会拍到没有面板的图（第一版就拍空了）。NPC 面板还要多算一个
		# npc_talk→菜单帧→建行 的往返（20 帧时翅膀面板连续两张都拍成空景，见 B6-5 取证）。
		if not _ws_panels_open and not _open_list.is_empty() and _worldshot_cnt >= base - 60:
			_ws_panels_open = true
			_open_named_panels()
		# P6 B6-3 取证：--repair=N 在第 N 帧发一键修理（必须晚于 --open=npc 的菜单帧，否则 npc_eid=0）。
		# 存图前 8 帧发：修理回执→bag_delta→char_info→行撤+金币回落都要在快门那一帧之前画完。
		if repair_at > 0 and _worldshot_cnt >= repair_at:
			repair_at = 0
			if npc_eid == 0:
				print("取证 WARN --repair 到点但没有 npc_eid（--open 里没写 npc？），这一张仍是损坏态")
			else:
				session.send_repair_op(npc_eid, 4)
				print("P6 B6-3 取证：一键修理全身 @frame ", _worldshot_cnt, " npc=", npc_eid)
		# P6 B6-4 取证：--buff=N 起跑喝药链。窗口版右键受前台锁（B6-3 教训），所以现场用 GM 造、
		# 出手走真 bag_op(4)：is_heal 分支 → 服务端裁决 → self_update/buff_sync → 面板，全程客户端代码。
		if buff_at > 0 and _buff_stage >= 0 and _worldshot_cnt >= buff_at:
			_p64_buff_step()
		if ready and _worldshot_cnt >= base and _shot_i < burst_n \
				and (_worldshot_cnt - base) % burst_gap == 0:
			_shot_i += 1
			var img := get_viewport().get_texture().get_image()
			var nm: String = shot_name if shot_name != "" else ("p5_" + (goto_map if goto_map != "" else "birth"))
			if burst_n > 1:
				nm += "_%02d" % _shot_i
			var dir := _shot_dir()
			# 与 P4 路径同一套后缀口径：--shotname 带 .png 时别再拼一个（b6_town.png.png 这种双后缀
			# 会让按文档文件名取图的人以为图没生成）。
			if not nm.ends_with(".png"):
				nm += ".png"
			img.save_png(dir + "/" + nm)
			print("P5 SHOT %s structs=%d cells=%d cellsAuth=%s pos=(%.1f,%.1f) fight=%s hp=%d/%d alive=%s atk_ms=%d beats=%d frame=%d views=%d pk_target=%s pk_sends=%d deny34=%d self_pk=%d buff=%d/%d+%d hpslot=%d elslot=%d" % [
				nm, map_view.struct_count, map_view.cell_count, map_view.cells_authoritative,
				self_pos.x, self_pos.y, str(auto_fight), int(st["hp"]), int(st["hp_max"]),
				str(alive), int(st.get("atk_ms", 0)), self_beats, _worldshot_cnt, views.size(),
				pk_target, pk_sends, pvp_deny_n, int(st.get("pk", 0)),
				_buff_stage, int(st.get("atk_min", 0)), int(st.get("atk_max", 0)), _buff_hp_slot, _buff_el_slot])
			if _shot_i >= burst_n:
				get_tree().quit(0)
				return

	# P4 自截图：--shot=N --open=status,inv…（窗口版）。分阶段喂真实数据后开屏存图：
	# 阶段1=GM 造号（Lv150/金币/T3 套/力敏加点/一二转/强化宝石），阶段2=穿装备/读书/强化 t2 剑，阶段3=开面板。
	if shot_n > 0:
		_shot_cnt += 1
		if _shot_stage == 0 and self_eid != 0 and _shot_cnt >= 40:
			_shot_stage = 1
			for c in ["level 150", "gold 5000000",
					"give war_sword_t3", "give helm_t3", "give armor_t3", "give pants_t3", "give gloves_t3", "give boots_t3",
					"give war_sword_t2", "give book_war_2", "give book_war_3", "give gem_bless 0 20",
					# C11 取证：翅膀（第 7 件）+ 羽翼匠的两类合成料，一次拍齐"武器/翅膀独立叠层"
					# 与翅膀面板的图标行；缺料时那个面板只有文字，看不出 C11 的行卡改造。
					"give wing_falcon", "give gem_harmony 0 1", "give falcon_feather 0 2"]:
				session.send_gm(c)
			session.send_stat_alloc(1, 150) # 苍锋巨剑需力110
			session.send_stat_alloc(2, 40) # 需敏30
			session.send_job_op(1, 2) # 接受一转（目标阶段号=2；Lv80 门槛已过）
			session.send_gm("jobkill 200") # 一转试炼满
			session.send_job_op(2, 2) # 交付扣费 30万 → 一转
			session.send_job_op(1, 3) # 接受二转（目标阶段号=3；Lv140 门槛已过，tier≥2 书解锁）
			session.send_gm("jobkill 400") # 二转试炼满
			session.send_job_op(2, 3) # 交付扣费 100万 → 二转
		elif _shot_stage == 1 and _shot_cnt >= 100:
			_shot_stage = 2
			var t2_slot := 0
			for slot in bag:
				var it: Dictionary = ItemsData.ITEMS.get(int(bag[slot]["item_id"]), {})
				if int(it.get("skill", 0)) > 0:
					session.send_bag_op(4, slot) # 读二阶书（stage2 后闸门开）
				elif String(it.get("key", "")).begins_with("war_sword_t2"):
					t2_slot = int(slot)
				elif int(it.get("slot", 0)) >= 1:
					session.send_bag_op(1, slot) # 穿 T3 套
			if t2_slot > 0:
				# C11：先把 npc_eid 落到锻造师（真 npc_talk，菜单帧顺带驱动强化面板），t2 剑的强化
				# 延后一阶段发。旧写法直接拿上一个转职导师的 npc_eid（多半是 0）→ 服务端 npcGuard
				# 正确拒「无此 NPC」，于是每张 P4 证据左上角都挂着这条红字，还拍不到 +1 发光。
				_open_npc_panel(3102, "锻造师（3102）：王都 130,126")
				_shot_t2_slot = t2_slot
		elif _shot_stage == 2 and _shot_cnt >= 140:
			_shot_stage = 3
			if _shot_t2_slot > 0:
				# 必须早于 _open_named_panels：--open=shop/mix 会把 npc_eid 改到杂货商/羽翼匠，
				# 那时再发强化就被 npcGuard 判成「这位不接强化活」。
				session.send_enhance_op(npc_eid, _shot_t2_slot)
			_open_named_panels()
		# C11 取证：stage2 为了让强化过 npcGuard 会 npc_talk 锻造师，菜单帧顺手把强化面板顶了上来。
		# 只有 --open 里真点了 NPC 面板（npc/shop/mix）才该留着它，否则它会盖住背包/穿身主体。
		# 快门那帧拿的是上一帧渲染，所以提前 8 帧（≈0.13s）关，别在同一帧关（关了也拍不到）。
		if _shot_cnt >= shot_n - 8:
			var _want_npc := false
			for nm in _open_list:
				if nm == "npc" or nm == "shop" or nm == "mix":
					_want_npc = true
			if not _want_npc:
				panel_npc.visible = false
		if _shot_cnt >= shot_n:
			var img := get_viewport().get_texture().get_image()
			# 文件名优先取 --shotname（B5 前写死 p4_shot_sys.png，每次自截图都要手工改名，容易覆盖上一批证据）。
			var fpath: String = shot_name if shot_name != "" else "p4_shot" + ("_" + "-".join(_open_list) if not _open_list.is_empty() else "")
			if not fpath.ends_with(".png"):
				fpath += ".png"
			var dir := _shot_dir()
			img.save_png(dir + "/" + fpath)
			print("P4 SHOT -> ", dir, "/", fpath)
			get_tree().quit(0)
			return

	_refresh_hud()


# P6 C0-5 账号自助取证链（只在 --acctshot=旧;新;注销口令 时跑）。两条口径是前面踩过坑学到的：
# ① 出手走**面板同一份出口**（send_passwd / send_close_account），回执行只由 account_state 驱动——
#    本地伪造一句"改密成功"截出来的图，证不了服务端真发了那帧；
# ② 拍照一律延后一截而不是同帧：get_texture().get_image() 取的是**上一帧**渲染结果，
#    重绘与快门同帧必然拍空（B6/B6-5 同一教训）。用毫秒不用帧号：窗口版帧率抖动，往返卡不住。
func _acct_shot_step() -> void:
	var now := Time.get_ticks_msec()
	if _as_stage == 0:
		if self_eid == 0:
			return # 还没进场，面板里没有账号名
		_as_stage = 1
		_as_t0 = now
		var p := acct_shot.split(";")
		acct_open = true
		_panel_show(panel_sys, "sys", _rebuild_sys)
		if p.size() > 1 and p[1] != "":
			acct_old = p[0]
			acct_new = p[1]
			session.send_passwd(acct_old, acct_new)
			acct_note_txt = "已提交，等待服务端回执（account_state）…"
			_rebuild_sys()
			print("P6 C05 取证 stage1 提交改口令 len(旧)=%d len(新)=%d" % [p[0].length(), p[1].length()])
			return
		_as_stage = 3 # 没让改密 → 直接进注销段
	if now - _as_t0 > 12000:
		print("P6 C05 取证 FAIL stage=%d 12s 没等到服务端回执" % _as_stage)
		get_tree().quit(1)
		return
	match _as_stage:
		1:
			if _as_receipt == 1:
				_as_stage = 2
				_as_shot_at = now + 200
		2:
			if now >= _as_shot_at:
				_acct_shot("c05_passwd")
				_as_receipt = 0
				var p := acct_shot.split(";")
				if p.size() > 2 and p[2] != "":
					_as_stage = 3
					_as_t0 = Time.get_ticks_msec()
		3:
			if _as_receipt == 2:
				_as_stage = 4
				_as_shot_at = Time.get_ticks_msec() + 200
			elif acct_pass == "":
				# 注销段自己起跳：确认串必须等于账号名（与面板按钮同一道本地闸，写错就不该发出去）
				var p := acct_shot.split(";")
				if p.size() > 2 and p[2] != "":
					acct_pass = p[2]
					acct_word = session.cred
					session.send_close_account(acct_pass, acct_word)
					acct_note_txt = "已提交注销，等待 kind=2 + err8 + 断连…"
					_rebuild_sys()
					print("P6 C05 取证 stage3 提交注销（确认串=账号名）")
		4:
			if Time.get_ticks_msec() >= _as_shot_at:
				_acct_shot("c05_close")
				acct_shot = ""
				get_tree().quit(0)
				return


# 取证存图（C0-5 专用，与 --worldshot 同一目录口径，但不共用连拍计数器：这条链只有两张且中间会断连）
func _acct_shot(nm: String) -> void:
	var dir := _shot_dir()
	var img := get_viewport().get_texture().get_image()
	var f := dir + "/" + nm + ".png"
	img.save_png(f)
	print("P6 C05 SHOT %s note=「%s」 closed=%s self_eid=%d" % [nm, acct_note_txt, str(acct_closed), self_eid])


# C7 取证鼠标合成：不拿 get_canvas_transform().affine_inverse() 直接反解（实测世界 gp 与
# 屏幕映射带额外缩放，投出去偏了近 2 倍）。改用线性外推：先 warp 到屏幕中心读 gp0，
# 再利用 gp(screen) = gp0 + diag(xform.x.x, xform.y.y) × (screen − scr_c) 解出目标屏幕点。
func _c7_warp(world_gp: Vector2) -> void:
	var vp := get_viewport()
	var scr_c: Vector2 = vp.get_visible_rect().size * 0.5
	Input.warp_mouse(scr_c)
	var gp0 := get_global_mouse_position()
	var bx: float = vp.get_canvas_transform().x.x
	var by: float = vp.get_canvas_transform().y.y
	if absf(bx) < 1e-6 or absf(by) < 1e-6:
		return
	Input.warp_mouse(scr_c + Vector2((world_gp.x - gp0.x) / bx, (world_gp.y - gp0.y) / by))


func _c7_click(btn: int) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = btn
	ev.pressed = true
	ev.global_position = get_viewport().get_mouse_position() # Godot 4 里取鼠标位置走 Viewport，Input 单例没有 get_mouse_position
	_unhandled_input(ev)


# P6 B6-4 消耗品取证链（只在 --buff=N 时跑）：
# 分帧是因为两件事都绕不开服务端节奏——① give 之后要等 bag_delta 落格才知道格号（客户端没有
# "重推整包"这条路），② 红药与增益剂共用 [buff].potion_cd_ms=1200，同一时间窗连点第二件必被挡。
# 窗口版约 10fps，所以按帧给间隔，别按毫秒读。
func _p64_buff_step() -> void:
	var f := Time.get_ticks_msec() - _buff_ms # 用毫秒不用帧号：窗口版 20~30fps 抖动，1.2s 冷却按帧算会漂进冷却窗
	match _buff_stage:
		0:
			_buff_ms = Time.get_ticks_msec()
			session.send_gm("hurt 40") # 造缺口：满血喝红药会被 err37 拒（那是另一条判据，不在这张图里）
			session.send_gm("give potion_hp_s 0 2")
			session.send_gm("give elixir_atk 0 1")
			_buff_stage = 1
		1:
			if f < 400:
				return
			for slot in bag:
				var key := String(ItemsData.ITEMS.get(int(bag[slot]["item_id"]), {}).get("key", ""))
				if key == "potion_hp_s" and _buff_hp_slot == 0:
					_buff_hp_slot = int(slot)
				elif key == "elixir_atk" and _buff_el_slot == 0:
					_buff_el_slot = int(slot)
			if _buff_hp_slot == 0 or _buff_el_slot == 0:
				return # 还没落包（服务端排队），下一拍再找
			session.send_bag_op(4, _buff_hp_slot)
			_buff_stage = 2
			print("P6 B6-4 取证：喝红药 slot=", _buff_hp_slot, " @", f, "ms")
		2:
			if f < 1600:
				return # 红药与增益剂共用 [buff].potion_cd_ms=1200，早发只会吃 err38
			session.send_bag_op(4, _buff_el_slot)
			_buff_stage = 3
			print("P6 B6-4 取证：上狂力药剂 slot=", _buff_el_slot, " @", f, "ms")
		3: # 到期回落的另一半证据：GM 只把 untilMs 挪到过去，收尾仍由服务端 buffTick 产生
			if f < 4500:
				return
			session.send_gm("buff expire")
			_buff_stage = 4
			print("P6 B6-4 取证：置增益到期 @", f, "ms（面板应回落到基线）")
		_:
			_buff_stage = -1 # 链跑完就停（-1 让调用侧的 >=0 判据失效）


# C5 UI：目标信息条。100ms 低频刷新（放在 _process），不用追每个报文处理点——
# 漏挂一条帧（entity_del / mob_hp / 换目标）就会顶栏挂僵尸目标，低频扫比到处补钩子稳。
func _refresh_target() -> void:
	if lbl_target == null:
		return
	if target_eid == 0 or not views.has(target_eid):
		lbl_target.visible = false
		return
	var tv: EntityView = views[target_eid]
	lbl_target.visible = true
	if tv.dead:
		lbl_target.text = "目标已倒下：%s" % tv.label
		lbl_target.modulate = Color(1, 1, 1, 0.55)
		return
	if tv.hp_max > 0 and tv.hp_now >= 0:
		var r := clampf(float(tv.hp_now) / float(maxi(tv.hp_max, 1)), 0.0, 1.0)
		lbl_target.text = "目标 %s　HP %d/%d（%d%%）" % [
			tv.label, maxi(tv.hp_now, 0), tv.hp_max, int(r * 100.0)]
	else:
		lbl_target.text = "目标 %s" % tv.label
	if target_lock == target_eid:
		lbl_target.text = "锁定 · " + lbl_target.text # C7：双击锁定中（再点两下可解）
	lbl_target.modulate = Color(1, 1, 1, 0.95)


# C5 UI：升级庆祝——金色大字从中央撑开放大再淡出。挂服务端 self_update 帧，
# 与升级音效同拍（权威时刻），不做本地经验阈值猜测。
func _levelup_fx(lv: int) -> void:
	if layer == null:
		return
	if _lbl_lvup == null:
		_lbl_lvup = Label.new()
		_lbl_lvup.size = Vector2(1280, 60)
		_lbl_lvup.position = Vector2(0, 150)
		_lbl_lvup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lbl_lvup.add_theme_font_size_override("font_size", 34)
		_lbl_lvup.add_theme_color_override("font_color", Color8(255, 214, 90))
		_lbl_lvup.add_theme_color_override("font_outline_color", Color(0.3, 0.18, 0))
		_lbl_lvup.add_theme_constant_override("outline_size", 6)
		layer.add_child(_lbl_lvup)
	if _lvup_tw != null:
		_lvup_tw.kill() # 连升两级：旧动画就地终止，别叠字
	_lbl_lvup.text = "升级！Lv %d" % lv
	_lbl_lvup.visible = true
	_lbl_lvup.pivot_offset = Vector2(640, 30)
	_lbl_lvup.scale = Vector2(0.65, 0.65)
	_lbl_lvup.modulate = Color(1, 1, 1, 1)
	_lvup_tw = create_tween()
	_lvup_tw.tween_property(_lbl_lvup, "scale", Vector2(1.12, 1.12), 0.28) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_lvup_tw.tween_property(_lbl_lvup, "modulate:a", 0.0, 0.7).set_delay(0.35)
	_lvup_tw.tween_callback(func(): _lbl_lvup.visible = false)


func _refresh_hud() -> void:
	orb_hp.set_v(float(st["hp"]), maxf(1.0, float(st["hp_max"])))
	orb_mp.set_v(float(st["mp"]), maxf(1.0, float(st["mp_max"])))
	orb_hp_lbl.text = "HP %d" % int(st["hp"])
	orb_mp_lbl.text = "MP %d" % int(st["mp"])
	bar_exp.max_value = maxf(1.0, float(st["next_exp"]))
	bar_exp.value = minf(float(st["exp"]), bar_exp.max_value)
	lbl_bars.text = "EXP %d/%d" % [int(st["exp"]), int(st["next_exp"])]
	# P5 攻速读数放在第 2 行（lbl_stats 太长，960 宽窗口下"攻速"会被裁掉；状态面板里也有完整值）
	var as_txt := ""
	if int(st.get("atk_ms", 0)) > 0:
		as_txt = " · 攻速 %d（%.2f 次/秒）" % [
			int(st.get("as_rating", 0)), 1000.0 / float(st["atk_ms"])]
	lbl_info.text = "%s Lv%d %d转 · %s · RTT %dms · 实体 %d · tick %d%s%s%s" % [
		char_name, st["level"], int(st.get("stage", 1)), map_label, rtt, views.size(), last_tick, as_txt,
		" · 自动战斗" if auto_fight else "",
		(" · [E] 交互" if _nearest_npc() != 0 else
			(" · [E] 传送" if _nearest_portal() != 0 else "")) if not npc_open else ""
	]
	# P1：char_info 技能位图灰显未学槽（技能书：书商货架 / 怪掉"skill_book"）
	var bm := int(st.get("skills", 1))
	for i in skill_labels.size():
		skill_labels[i].modulate = Color.WHITE if bm & (1 << i) != 0 else Color(0.45, 0.45, 0.5, 0.75)
	lbl_stats.text = "MP %d/%d · 金 %d · 可用点 %d（Z/X/C/V=力/敏/体/智）· EXP %d/%d · 面板 力%d 敏%d 体%d 智%d" % [
		st["mp"], st["mp_max"], st["gold"], st["free"], st["exp"], st["next_exp"],
		st["str"], st["agi"], st["vit"], st["spi"]
	]
