# tests/net_smoke.gd — 无头协议冒烟：阶段1 A 入场东移、B 观察 add+sync；
# 阶段2 A 挂 GM（level/spawnmob）后自动战斗，验证 damage_event + mob_hp 下降；
# 阶段3（P0）gm give → bag_delta 落包 → bag_op 穿戴 → char_info 攻击面板上升；
# 阶段4（P1）gm drop → entity_add(kind4) → act=10 拾取入包 → give 剑+命石 → enhance_op → enhance_result(+1)。
# 阶段5（P2）gm goto grassland → enter_scene(map_id=2) 全量重推（多图路由冒烟）。
# 阶段7（P5）gm goto royalia → map_struct/map_cells 条数与 map_info 哨兵一致（逐格世界层），
#          随后 A 东行撞墙（B 观察 entity_sync）：推进 ≥6 格后连续 2s 不再前进 = 阻挡权威生效。
# 阶段8（P6）A 连发两条聊天 → err25 到达 + ui_data.gd::ERRORS 有中文文案（错误可见性防回归）。
# 阶段9（P6 B4）A 发 GM notice → 0x8004 广播到 A/B 两端（style/secs/正文一致 = 公告可达）。
# 阶段10（P6 B5）version_block 五例 + 0x8005 编解码往返 + 错 digest 不误伤（闸门默认关）。
# 阶段11（P6 B6）王都 err34 打不动 → 野外真掉血 → 0x108d 红名两端可达（entity_add.pk tag8 对齐）。
# 阶段12（P6 B6-2）0x108e 逐技能冷却：首次施法进 CD、再点同槽吃 err35 + 权威重推，且本地表与服务端同档。
# 阶段13（P6 B6-3）耐久：GM dur 打坏 → 装备格带 dur 的 bag_delta + 0x8004 出声 + 面板掉 →
#          0x3003 一键修理 → 0x3084 回执（件数/花钱/恢复点）→ 面板回 → 再点吃 err36 且不二次扣款。
# 阶段14（P6 B6-4）消耗品与增益：GM hurt 造缺口 → gm use 喝药 → 血只随 0x1085 self_update 涨 +
#          "使用…"出声 + 背包扣数；同窗再点吃 err38 且不动背包；狂力药剂上栈 → 0x108f + 面板涨；
#          GM buff expire → remain=0 收尾帧 + 面板回落（到期由服务端裁，客户端不自数）。
# 运行：godot --headless --path . --script res://tests/net_smoke.gd -- --port=7777
# 与 Go 端 TestM0TwoClientsSeeMovement / TestElfwoodCombatSlice / TestItemsRoundTrip / TestDropPickupShopEnhance 构成跨语言双向验证。
extends SceneTree

const M := preload("res://gen/messages_gen.gd")
const UPD := preload("res://net/update.gd") # P6 C0-4：更新闭环（阶段18）

var host := "127.0.0.1"
var port := 7777
var a := StreamPeerTCP.new()
var b := StreamPeerTCP.new()
var sa := FrameStream.new()
var sb := FrameStream.new()
var t0 := 0
var a_ready := false
var b_ready := false
var a_eid := 0
var b_self := false
var seen_add := false
var add_x := 0
var digest := ""
var finished := false
var phase := 0 # 0=等双方到 elfwood 汇合
var hits2 := 0
var dealt2 := 0
var seen_hp_drop := false
var mob2 := 0
var last_atk := 0    # P0：A 最近一次 char_info 的攻击下限
var atk_base3 := 0   # 穿戴前基线
var bag_got := false # 1001 已落包
var eq_zone1 := false
var p4stage := 0     # P1：0=等掉落实体 1=等拾取delta 2=等剑落包 3=等 enhance_result
var sword_slot4 := 0
var p4_smith_eid := 0 # C3：强化要走 npcGuard，p4 强化帧得带锻造师(model 3102) eid；C3-187 修竞态后只认 a_ew(到 elfwood)之后的同图 ew_enhance
var a_ew := false    # P2：出生图不定（王都），双方先 goto elfwood 汇合再开测
var b_ew := false
# P3 阶段6：附近聊天回显 + 世界聊天跨图可达 + 组队创建（聊天 500ms 冷却，世界消息延后发）
var t6 := 0
var p6_world_sent := false
var p6_near := false
var p6_world := false
var p6_party := false
# P5 阶段7：世界层哨兵对账 + 撞墙停步
var p7_struct_want := 0
var p7_cell_want := 0
var p7_struct_got := 0
var p7_cell_got := 0
var p7_walking := false
var p7_max_xq := 0 # A 的 east 最大 1/4 格坐标（B 观察）
var p7_start_xq := 0
var p7_moved_ms := 0
var p8_err := 0     # P6：阶段8 收到的错误码（0=还没收到）
var p8_moved_ms := 0
# P6 B4 阶段9：GM notice 广播（0x8004）——A 发指令，A/B 两端都要收到同一条公告。
var p9_seen := {"A": false, "B": false}
var p9_style := -1
var p9_secs := -1
var p9_text := ""
var p9_moved_ms := 0
# P6 B5 阶段10：版本闸门。第三条连接专门验证"闸门默认关时带错 digest 也能进"（开发链路防误伤）。
var p10_c := StreamPeerTCP.new()
var p10_s := FrameStream.new()
var p10_ready := false
var p10_welcomed := false
var p10_moved_ms := 0
var w_asset := ""      # welcome.asset_ver（dev 服不带 -asset-ver = 空串）
var w_update_url := "" # welcome.update_url
# P6 B1：服务端 -accounts 时 welcome.auth_mode=1，必须先 login/register 才许 char_enter。
# 冒烟同时覆盖两种模式（dev 服直连、账号服握手），auth_wait 记录谁还在等 auth_ok。
var smoke_pass := "smoke-pass-42"
var smoke_names := {"A": "Alice", "B": "Bob"}
var auth_wait := {"A": false, "B": false}
var auth_mode_seen := -1
# P6 B6 阶段11：最小 PK 的客户端侧锚。王都 err34（同段位也打不动）→ 草原同段位真掉血 →
# GM 造红名后 A/B 两端都收到 0x108d(red=1)。全程不判阈值语义，只判"帧到没到、文案有没有"。
var p11_stage := 0 # 0=王都等 err34 1=迁草原等重见对手 2=野外等伤害 3=等红名广播
var p11_b_eid := 0 # A 视野里 Bob 的当前 eid（跨图=换实体，必须跟着 entity_add 刷新）
var p11_b_pk := -1 # entity_add.pk（tag8）：新人进视野时红名颜色就该带上，否则要等下一次变更
var p11_err := 0
var p11_msg := ""
var p11_swings := 0
var p11_red := {"A": -1, "B": -1}
var p11_pk := 0
var p11_moved_ms := 0
var p11_retry_ms := 0
# P6 B6-2 阶段12：逐技能冷却。判据是"服务端帧到没到、和本地表对不对得上"，
# 不是本地计时——遮罩归客户端画，但剩余秒数由服务端说死（0x108e）。
var p12_stage := 0 # 0=等首次施法的 skill_cd 1=等被挡后的 err35 + 重推
var p12_cd := {"slot": 0, "cd": 0, "remain": 0}
var p12_resync := false
var p12_err := 0
var p12_msg := ""
var p12_moved_ms := 0
var p12_retry_ms := 0
# P6 B6-3 阶段13：耐久线。这里只判"帧到没到、值对不对得上"——磨损概率、扣款算式在 Go 端
# world/b6_dur_test.go 与 dataspec/durability_test.go 钉死，客户端重复一份算式反而会把权威掩盖掉。
var p13_stage := 0 # 0=等 goto 后的 NPC 视野 1=等打坏 2=等修理回执 3=等修完面板回 4=等 err36
var p13_npc := 0   # 锻造师 entity_add.eid（修理是花钱操作，得拿真 eid 发帧）
var p13_worn := 0  # 装备区收到的"带损耗"格数（>0 = dur 真上线了）
var p13_fixed := -1 # 修完后装备区最后一条 bag_delta 的 dur（期望 0=完好）
var p13_notice := false
var p13_atk_bad := -1 # 打坏后的攻击下限（面板掉的证据）
var p13_atk_back := -1 # 修完后的攻击下限
var p13_rep := {}      # repair_result {count, gold, restored}
var p13_repcnt := 0    # 收到几条修理回执（被拒的那次必须还是 1 条 = 没二次扣款）
var p13_err := 0
var p13_msg := ""
var p13_gold := -1
var p13_moved_ms := 0
var p13_retry_ms := 0
# P6 B6-4 阶段14：消耗品与临时增益。曲线算式与闸门在 Go 端钉死（world/b6_buff_test.go +
# dataspec/buff_test.go），这一段只判"端上看得见的东西"：治疗只随 self_update 回来（盯
# char_info 会永远读成"喝了没反应"）、0x108f 能编解码到端、被拒的那一次不动背包。
var p14_stage := 0 # 0=等满血基线 1=等掉血 2=等落包 3=等喝药生效 4=等连点被拒 5=等增益上栈 6=等到期回落
var p14_hp_full := -1
var p14_hp_low := -1
var p14_hp_back := -1
var p14_slot := 0
var p14_qty := -1 # 该格最新数量（喝掉一瓶必须少一个，否则"效果给了、货没扣"）
var p14_used := false # 第一瓶真喝下去了（血涨）
var p14_blk := 0     # 被冷却挡下之后仍收到的背包增量（必须 0 = 不吞货）
var p14_watch := false
var p14_err := 0
var p14_msg := ""
var p14_use_note := ""
var p14_end_note := ""
var p14_atk0 := -1 # 喝药剂前的攻击下限
var p14_atk1 := -1 # 上栈后
var p14_eslot := 0 # 狂力药剂（7301）的背包格
var p14_buff := {} # 最后一条 buff_sync（同 src 覆盖 = 客户端 UI 的语义）
var p14_bufcnt := 0
var p14_end := false # 收到 remain=0 的收尾帧
var p14_moved_ms := 0
var p14_retry_ms := 0
# P6 B6-5 阶段15：翅膀合成线。概率、吞件顺序、赛季锁都在 Go 端钉死（world/wing.go +
# world/b6_mix_test.go + dataspec/wing_test.go 的跨语言对账），这一段只判"端上看得见的东西"：
# npc_menu mode=5 的开放位图、mix_result 的率与账单、材料真的从背包扣走、翼穿上身面板涨。
var p15_stage := 0 # 0=等羽翼匠入视野 1=等菜单→撞赛季门 2=等 err18 且没吞料 3=等料落包 4=等合成回执 5=取攻击基线→穿翼 6=等槽 7 与 absorb 到位
var p15_npc := 0    # ew_mix（model 3106）的 entity_add.eid
var p15_menu := {}  # 最后一条 npc_menu（mode/wing_mask 从这里读，不硬编码赛季）
var p15_err := 0
var p15_lock := 0 # 阶段2 吃到的赛季锁码（p15_err 在下次合成前清零，结论行要留这一颗）
var p15_msg := ""
var p15_mix := {}   # mix_result 帧
var p15_bag := {}   # 合成期的背包格快照 slot → {item,qty,plus}（材料跨格，只能按格记账再求和）
var p15_gem0 := -1  # 合成前 gem_harmony(5004) 总量
var p15_gem1 := -1  # 合成后
var p15_fta0 := -1  # falcon_feather(5006) 同上
var p15_fta1 := -1
var p15_wing_bag := false # 成功那件翼真的落包（zone0 item 8101）
var p15_rate := -1
var p15_wing_cell := 0 # zone1/slot7 的 bag_delta（穿上的证据）
var p15_atk0 := -1     # 穿翼前攻击下限
var p15_atk1 := -1
var p15_absorb := -1   # char_info.absorb（0x8001 tag22；只有真穿了带吸收的翼才非 0）
var p15_moved_ms := 0
var p15_retry_ms := 0
# ---------- 阶段16（P6 B6-6 刷怪与怪量：世界 Boss 真在场上、能打死、走单独结算） ----------
# 与 server/internal/world/b66_spawn_test.go 的分工：单测把"布点带 + 份额结算"的额度算死
# （零容忍：43 只全可走、全在带内、出生圈 0 只、份额取整误差归尾刀），这里只验协议面三件事：
#   ① 入图那一拍视野里没有 6 格内的怪（band_min ≥ safe_radius 在线上看得见摸得着）；
#   ② GM `boss` 后 model=3006 那条真能进 AOI（世界 Boss 行确实刷成了实体，不是配置注释；
#      布点带在 84~112 格外、AOI 只有 15 格，所以现身必须靠 GM 拉近，这不是"绕过布点"，
#      而是"图上有它"的证明——没刷出来时 `boss` 回 err11，这条帧就不会来）；
#   ③ 击杀走的是单独结算：全服公告 + 盒掉地上（kind=4）+ 经验只涨一级不缩。
var p16_stage := 0 # 0=查出生圈 1=GM boss 拉世界 Boss 2=GM heal 钉经验基线 3=补刀等结算 4=GM spawnmob 证常驻怪
var p16_wb := 0    # entity_add(kind=2, model=3006) 的 eid（世界 Boss 在场证明）
var p16_wbd := -1  # 那条 entity_add 与自己落点的切比雪夫距离（quant 单位，GM 拉近后应 ≤5 格）
var p16_near := 0  # 出生 6 格内的怪数（band_min ≥ safe_radius 的线上体现，>0 就是"新号被围"）
var p16_mobkinds := {} # 本图看到的怪 model 集合（视野外不算，只作截图说明用）
var p16_spawn := 0 # stage3 后 GM `spawnmob` 拉来的常驻怪条数（>0 = 本图真撒了怪）
var p16_drops := 0 # kind=4 掉落实体条数（世界 Boss 不走主池，盒是唯一来源）
var p16_ax := -1 # 自己在 frostvalley 的落点（entity_self 帧给，quant ×4）
var p16_ay := -1
var p16_notice := ""
var p16_exp0 := -1
var p16_exp1 := -1
var p16_moved_ms := 0


# P6 C0-1 阶段17：TLS 口端到端。跑法带 --tls-port=7789 --tls-ca=<ca.crt>；
# 不带就明确 SKIP（跳过不能伪装成通过，否则这条锚等于没写）。
var p17_port := 0
var p17_ca := ""
# P6 C0-4 阶段18：更新闭环。纯逻辑断言（比版本/推地址/结论分支）无条件跑；
# 真拉一次 manifest 要带 --update-manifest=http://127.0.0.1:8099/manifest.json
# （node tools/release/manifest.mjs --serve 起的那台），没带就打 SKIP 不伪装成通过。
var p18_url := ""
var p17_tcp := StreamPeerTCP.new()
var p17_tls := StreamPeerTLS.new()
var p17_s := FrameStream.new()
var p17_stage := 0 # 0=连TCP 1=握手中 2=等welcome
var p17_ms := 0
var p17_digest := ""

func _p17_start(now: int) -> void:
	phase = 17
	p17_stage = 0
	p17_ms = now
	p17_tls = StreamPeerTLS.new()
	var e := p17_tcp.connect_to_host(host, p17_port)
	if e != OK:
		_p17_fail("connect_to_host %s:%d 失败 %s" % [host, p17_port, error_string(e)])

func _p17_fail(msg: String) -> void:
	print("SMOKE FAIL p17: " + msg)
	quit(1)


# P6 C0-4 阶段18：更新闭环。判据是"改一次版本号，旧包启动 10s 内拿到新包链接，且 sha256 对得上"，
# 所以这里两件事都要有证据：纯逻辑（比版本/推地址/结论分支，错了就永远提示不到正确版本）
# 与真拉一次清单（含耗时上限）。纯逻辑无条件跑；网络段没给 --update-manifest= 就打 SKIP。
# 返回 bool：失败路径已经 quit(1)，收尾处不能再拿 quit(0) 覆盖（同一帧里后写的退出码赢）。
func _p18_run() -> bool:
	var bad: Array[String] = []
	# 1) 地址推导：服务端 -update-url 可能给目录、给页面、直接给 json，四种写法都得落到 manifest.json
	var cases := [
		["https://dl.example.com/reli", "https://dl.example.com/reli/manifest.json"],
		["https://dl.example.com/reli/", "https://dl.example.com/reli/manifest.json"],
		["https://dl.example.com/reli/manifest.json", "https://dl.example.com/reli/manifest.json"],
		["https://dl.example.com/reli/index.html", "https://dl.example.com/reli/manifest.json"],
		["", ""],
	]
	for c in cases:
		var got := UPD.manifest_url(String(c[0]))
		if got != String(c[1]):
			bad.append("manifest_url(%s) → %s，期望 %s" % [c[0], got, c[1]])
	# 1b) URL 拆解（Godot 4.4.1 的 GDScript 没有 URL 类，这段是我们自己写的，得有锚）
	var urls := [
		["http://127.0.0.1:8099/manifest.json", "127.0.0.1", 8099, "/manifest.json"],
		["https://dl.example.com/a/b.json", "dl.example.com", 443, "/a/b.json"],
		["http://[::1]:8099/m", "::1", 8099, "/m"],
		["ftp://x/y", "", 0, ""], # 不支持的 scheme 必须拆不出来，而不是连到 x:21
	]
	for c in urls:
		var u := UPD.split_url(String(c[0]))
		if String(c[1]) == "":
			if not u.is_empty():
				bad.append("split_url(%s) 不该成功：%s" % [c[0], u])
		elif String(u.get("host", "")) != String(c[1]) or int(u.get("port", 0)) != int(c[2]) \
				or String(u.get("path", "")) != String(c[3]):
			bad.append("split_url(%s) → %s" % [c[0], u])
	# 1c) 相对链接补齐：manifest.mjs 不配 --base-url 时 url 就是 "/a.zip"，
	#     直接丢给 OS.shell_open 打不开——这条锚锁的是"按钮按下去真有页面"。
	var res := [
		["/a.zip", "http://127.0.0.1:8099/", "http://127.0.0.1:8099/a.zip"],
		["a.zip", "https://dl.example.com/reliquia/index.html", "https://dl.example.com/reliquia/a.zip"],
		["/x/a.zip", "https://dl.example.com:8443/m/manifest.json", "https://dl.example.com:8443/x/a.zip"],
		["https://cdn.other/a.zip", "http://127.0.0.1:8099/", "https://cdn.other/a.zip"], # 已绝对就原样
	]
	for c in res:
		var r := UPD.resolve(String(c[0]), String(c[1]))
		if r != String(c[2]):
			bad.append("resolve(%s, %s) → %s，期望 %s" % [c[0], c[1], r, c[2]])
	# 2) 版本比较：git describe 风格按数字段比（纯字符串比会把 -p4 判成比 -p20 大）
	if UPD.cmp_ver("v0.5-p5-4-g1", "v0.5-p5-20-g2") >= 0:
		bad.append("cmp_ver 把 v0.5-p5-4 判成不比 v0.5-p5-20 旧")
	if UPD.cmp_ver("1.0.10", "1.0.9") <= 0:
		bad.append("cmp_ver 把 1.0.10 判成不比 1.0.9 新")
	if UPD.cmp_ver("1.2.3", "1.2.3") != 0:
		bad.append("cmp_ver 同版本不为 0")
	# 3) decide 的分支：dev 包不催、已最新、有新版、低于 min_ver（blocked）、空清单
	var sha64 := "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
	var man := {
		"ver": "9.9.9", "min_ver": "", "notes_url": "https://dl/notes",
		"files": [{"os": "windows", "name": "a-win.zip", "url": "https://dl/a-win.zip", "sha256": sha64},
			{"os": "linux", "name": "a-linux.zip", "url": "https://dl/a-linux.zip", "sha256": sha64}],
	}
	var d_dev := UPD.decide("dev", man)
	if d_dev.state != "dev":
		bad.append("dev 包应判 dev 不催，实得 %s" % d_dev.state)
	var d_cur := UPD.decide("9.9.9", man)
	if d_cur.state != "current" or d_cur.blocked:
		bad.append("同版本应 current，实得 %s" % d_cur.state)
	var d_up := UPD.decide("1.0.0", man)
	if d_up.state != "update" or d_up.latest != "9.9.9":
		bad.append("旧版本应 update/9.9.9，实得 %s/%s" % [d_up.state, d_up.latest])
	var m_min := man.duplicate(true)
	m_min.min_ver = "5.0.0"
	var d_behind := UPD.decide("1.0.0", m_min)
	if d_behind.state != "behind" or not d_behind.blocked:
		bad.append("低于 min_ver 应 behind+blocked，实得 %s" % d_behind.state)
	if UPD.decide("1.0.0", {}).state != "empty":
		bad.append("空清单应 empty")
	# 4) 挑包：本平台优先，缺本平台也要有链接；sha 提示只在 64 位时出现
	if not UPD.pick_file(man.files, "Windows").ends_with("a-win.zip"):
		bad.append("pick_file(Windows) 没挑到 win 包：%s" % UPD.pick_file(man.files, "Windows"))
	if not UPD.pick_file(man.files, "Linux").ends_with("a-linux.zip"):
		bad.append("pick_file(Linux) 没挑到 linux 包")
	if UPD.pick_file([{"name": "only.zip"}], "Windows") != "only.zip":
		bad.append("pick_file 在 url 缺失时应退回 name")
	if UPD.sha_hint(man.files).length() < 20:
		bad.append("sha_hint 没把指纹带出来：%s" % UPD.sha_hint(man.files))
	if UPD.sha_hint([{"name": "x", "sha256": "abc"}]) != "":
		bad.append("sha_hint 不该把 3 位残串当指纹")
	if bad.size() > 0:
		print("SMOKE FAIL p18: 更新闭环纯逻辑不符 → " + " / ".join(bad))
		quit(1)
		return false
	if p18_url == "":
		print("SMOKE PASS18: 更新闭环逻辑 ok（manifest_url 五例 / cmp_ver 数字段 / decide 五分支 / pick_file 回退）")
		print("SMOKE SKIP p18b: 未带 --update-manifest=（真拉清单这条没跑；发布前跑一次："
			+ "node tools/release/manifest.mjs --serve 后带 --update-manifest=http://127.0.0.1:8099/manifest.json）")
		return true
	# 5) 真拉一次：判据里的"10s 内拿到新包链接"就是这条
	var t := Time.get_ticks_msec()
	var got := UPD.fetch(p18_url)
	var ms := Time.get_ticks_msec() - t
	if got.has("_err"):
		print("SMOKE FAIL p18: 拉不到 %s → %s（分发站没起？node tools/release/manifest.mjs --serve）" % [p18_url, got._err])
		quit(1)
		return false
	var d := UPD.decide("0.0.1-旧包", got) # 拿一个假旧版本喂进去：验的是"旧包能看到新包链接"
	# resolve 一起验：本站清单没配 --base-url，dl 是 "/xxx.zip"，不补成绝对链接玩家点了没反应
	var dl := UPD.resolve(UPD.pick_file(got.get("files", []), OS.get_name()), p18_url)
	if String(got.get("ver", "")) == "" or d.state != "update" or not dl.begins_with("http"):
		print("SMOKE FAIL p18: 清单可用但结论不对 ver=%s state=%s dl=%s" % [got.get("ver"), d.state, dl])
		quit(1)
		return false
	var files: Array = got.get("files", [])
	var oksha := files.size() > 0
	for f in files:
		if String(f.get("sha256", "")).length() != 64:
			oksha = false
	if not oksha:
		print("SMOKE FAIL p18: 清单里有产物没带 64 位 sha256（发布出去的包没法校验）")
		quit(1)
		return false
	if ms > 10000:
		print("SMOKE FAIL p18: 拉清单用了 %dms，超判据 10s" % ms)
		quit(1)
		return false
	# 同一个清单喂"当前版本"必须判成 current：否则玩家每次进图都会被"有新版"骚扰
	if UPD.decide(String(got.get("ver", "")), got).state != "current":
		print("SMOKE FAIL p18: 拿当前版本喂 decide 没判成 current（会天天骚扰玩家）")
		quit(1)
		return false
	print("SMOKE PASS18: 更新闭环 ok（%s → 新版 %s，旧包视角 %dms 拿到下载链接 %s，%d 个产物全带 sha256）" % [
		p18_url, got.get("ver"), ms, dl, files.size()])
	return true


# ---------- 阶段19（P6 C0-5 账号自助面：改口令 / 注销） ----------
# 判据本体："没有我们插手，用户能改口令并重新登录"。Go 侧 account/agent 两层 c05_test.go
# 钉的是服务端，这条锚钉的是客户端真用得上的那半截：四类帧发得出去、account_state 解得回来、
# 注销之后旧凭证再也登不进来。走裸 socket 阻塞等帧（阶段10/17 同法）：主链路上 a/b 两条连接
# 各自占着账号，改密/注销必须自己开新会话，且不能在 _process 的状态机里插一整段异步阶段。
var p19_cred := "Nyxa" # 2~16 位字母数字（account.NormName 的口径）
var p19_p1 := "c05-pass-1"
var p19_p2 := "c05-pass-2"


func _p19_fail(msg: String) -> void:
	print("SMOKE FAIL p19: " + msg)
	quit(1)


# 开一条裸连接到主口并发 hello（不带 token：这儿要的是"从零建号"）。
func _p19_open(cred: String) -> Array:
	var c := StreamPeerTCP.new()
	if c.connect_to_host(host, port) != OK:
		return []
	var t := Time.get_ticks_msec()
	while c.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		if Time.get_ticks_msec() - t > 5000:
			return []
		c.poll()
		OS.delay_msec(5)
	var s := FrameStream.new()
	var h := M.Hello.new()
	h.proto_ver = M.PROTO_VER
	h.cred = cred
	c.put_data(TLVFrame.pack(M.MSG_HELLO, 0, 1, h.encode_body()))
	return [c, s]


# 只挑"自助相关"的帧。会话进了世界后服务端每 tick 都在推 sync/bag，
# "下一帧=回执"这个假设在这里不成立（和 Go 侧 nextAuthFrame 同一个道理）。
# 返回 id：0=超时没等到，-1=连接已结束（注销后那条 EOF 就靠它判）。
func _p19_next(c: StreamPeerTCP, s: FrameStream, ids: Array, ms: int) -> Dictionary:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < ms:
		# 先吃切帧器里**已经到位**的帧，再问 socket。理由：服务端把"回执 + 收尾 error"写进同一次
		# flush，一次 recv 全到（注销就是 kind=2 紧跟 err8），上一轮命中前者就 return 了，
		# 后者还躺在 FrameStream 里；这时先判链路会把"连接断了"当成结论，把已经拿到手的帧当没有。
		# （生产 session.gd 没这问题：它每轮把缓冲里的帧全部派发完才返回。）
		var hit := _p19_take(s, ids)
		if not hit.is_empty():
			return hit
		c.poll()
		var st := c.get_status()
		if st == StreamPeerTCP.STATUS_CONNECTED:
			var n := c.get_available_bytes()
			if n > 0:
				var r := c.get_data(n)
				if r[0] != OK:
					return {"id": -1, "body": PackedByteArray()}
				s.feed(r[1])
				hit = _p19_take(s, ids)
				if not hit.is_empty():
					return hit
		elif st == StreamPeerTCP.STATUS_NONE or st == StreamPeerTCP.STATUS_ERROR:
			# 链路已断：内部缓冲此时取不回来（实测已判死的 StreamPeerTCP 调 get_available_bytes
			# 返回 -1 并刷 "!is_open()"、get_partial_data 直接 FAILED），但**完整帧**若还在我们
			# 手里就交出去，再认输。这条断言真正守的是服务端 gracefulFIN（数据 → finGrace → FIN）。
			hit = _p19_take(s, ids)
			if not hit.is_empty():
				return hit
			return {"id": -1, "body": PackedByteArray()}
		OS.delay_msec(5)
	return {"id": 0, "body": PackedByteArray()}


# 从切帧器里取一条 id 命中的帧（不匹配的帧就地丢掉，和原来口径一致）；没有则返回空字典。
func _p19_take(s: FrameStream, ids: Array) -> Dictionary:
	var fr := s.try_next()
	while fr.size() > 0:
		var f: Dictionary = fr[0]
		if ids.has(f["id"]):
			return f
		fr = s.try_next()
	return {}


func _p19_err(c: StreamPeerTCP, s: FrameStream, want: int, why: String) -> bool:
	var f := _p19_next(c, s, [M.MSG_ERROR], 4000)
	if f["id"] != M.MSG_ERROR:
		_p19_fail("%s：应收到 error %d，实得 id=0x%x" % [why, want, f["id"]])
		return false
	var e := M.Error_.decode(f["body"])
	if e.code != want:
		_p19_fail("%s：错误码应为 %d，实得 %d（%s）" % [why, want, e.code, e.message])
		return false
	return true


func _p19_run() -> bool:
	# 1) 建号并进场：改口令最常见的现场就是"人在世界里按 F6"
	var A := _p19_open(p19_cred)
	if A.is_empty():
		_p19_fail("连不上 %s:%d（服务端没起？）" % [host, port])
		return false
	var f := _p19_next(A[0], A[1], [M.MSG_WELCOME], 6000)
	if f["id"] != M.MSG_WELCOME:
		_p19_fail("没等到 welcome（id=%d）" % f["id"])
		return false
	var w := M.Welcome.decode(f["body"])
	if w.auth_mode != 1:
		print("SMOKE SKIP p19: 服务端 auth_mode=%d（未开账号表），账号自助面无从验证" % w.auth_mode)
		return true
	var rg := M.Register.new()
	rg.name = p19_cred
	rg.pass_ = p19_p1
	_send(A[0], M.MSG_REGISTER, rg.encode_body())
	f = _p19_next(A[0], A[1], [M.MSG_AUTH_OK, M.MSG_ERROR], 6000)
	if f["id"] != M.MSG_AUTH_OK:
		# savedb 复用时账号已在表里（上一轮没清库）：p1 是常量，退回口令登录照样能起场
		var l0 := M.Login.new()
		l0.name = p19_cred
		l0.pass_ = p19_p1
		_send(A[0], M.MSG_LOGIN, l0.encode_body())
		f = _p19_next(A[0], A[1], [M.MSG_AUTH_OK, M.MSG_ERROR], 6000)
		if f["id"] != M.MSG_AUTH_OK:
			_p19_fail("注册与口令登录都没拿到 auth_ok（id=%d）——savedb 里这个号可能被手工改过口令，换个库跑" % f["id"])
			return false
	var tok1 := M.AuthOk.decode(f["body"]).token
	var ver1 := M.AuthOk.decode(f["body"]).token_ver
	if tok1 == "":
		_p19_fail("auth_ok 没带 token")
		return false
	var ce := M.CharEnter.new()
	ce.name = p19_cred
	ce.class_ = 1
	_send(A[0], M.MSG_CHAR_ENTER, ce.encode_body())
	if _p19_next(A[0], A[1], [M.MSG_ENTER_SCENE], 8000)["id"] != M.MSG_ENTER_SCENE:
		_p19_fail("char_enter 后没等到 enter_scene（阶段19 需要一条在场会话）")
		return false
	# 2) 三道拒：旧口令错 / 新旧相同，都必须 err28 且不动任何东西
	var pw := M.Passwd.new()
	pw.old = "guess-me-nope"
	pw.new = p19_p2
	_send(A[0], M.MSG_PASSWD, pw.encode_body())
	if not _p19_err(A[0], A[1], 28, "旧口令不正确时改密"):
		return false
	pw.old = p19_p1
	pw.new = p19_p1
	_send(A[0], M.MSG_PASSWD, pw.encode_body())
	if not _p19_err(A[0], A[1], 28, "新旧口令相同"):
		return false
	# 3) 真改：account_state(kind=1) 带轮换后的新 token
	pw.old = p19_p1
	pw.new = p19_p2
	_send(A[0], M.MSG_PASSWD, pw.encode_body())
	f = _p19_next(A[0], A[1], [M.MSG_ACCOUNT_STATE, M.MSG_ERROR], 6000)
	if f["id"] != M.MSG_ACCOUNT_STATE:
		_p19_fail("改密成功应收到 account_state，实得 id=0x%x" % f["id"])
		return false
	var as1 := M.AccountState.decode(f["body"])
	if as1.kind != 1 or as1.token == "" or as1.token == tok1 or as1.token_ver != ver1 + 1 or as1.text == "":
		_p19_fail("account_state(kind=1) 不对：kind=%d 换token=%s ver=%d（原 %d）text 空=%s" % [
			as1.kind, str(as1.token != tok1), as1.token_ver, ver1, str(as1.text == "")])
		return false
	print("P19a 改口令 ok：kind=1 token 已轮换 ver %d→%d（旧 token 从此登不进来）" % [ver1, as1.token_ver])
	# 4) 关窗口（SUSPENDED 落盘），然后：旧 token 免密必须失效
	A[0].disconnect_from_host()
	var B := _p19_open(p19_cred)
	if B.is_empty():
		_p19_fail("第二条连接没开起来")
		return false
	if _p19_next(B[0], B[1], [M.MSG_WELCOME], 6000)["id"] != M.MSG_WELCOME:
		_p19_fail("第二条连接没等到 welcome")
		return false
	var lb := M.Login.new()
	lb.name = p19_cred
	lb.token = tok1
	_send(B[0], M.MSG_LOGIN, lb.encode_body())
	if not _p19_err(B[0], B[1], 28, "改密后旧 token 免密"):
		return false
	B[0].disconnect_from_host()
	# 5) 判据本体：新口令能重新登录（换端/换机就是这一条）
	var C := _p19_open(p19_cred)
	if C.is_empty():
		_p19_fail("第三条连接没开起来")
		return false
	if _p19_next(C[0], C[1], [M.MSG_WELCOME], 6000)["id"] != M.MSG_WELCOME:
		_p19_fail("第三条连接没等到 welcome")
		return false
	var lc := M.Login.new()
	lc.name = p19_cred
	lc.pass_ = p19_p2
	_send(C[0], M.MSG_LOGIN, lc.encode_body())
	f = _p19_next(C[0], C[1], [M.MSG_AUTH_OK, M.MSG_ERROR], 6000)
	if f["id"] != M.MSG_AUTH_OK:
		_p19_fail("新口令登录没拿到 auth_ok（id=0x%x）——判据本体没过" % f["id"])
		return false
	var ao := M.AuthOk.decode(f["body"])
	print("P19b 重登 ok：新口令 %s 登录拿到 token（ver=%d，免密登录每次再轮换一号）" % [p19_p2, ao.token_ver])
	# 6) 注销两道闸：确认串错 → err42；对了但口令错 → err28；都不该删任何东西
	var ca := M.CloseAccount.new()
	ca.pass_ = p19_p2
	ca.word = "NotMyName"
	_send(C[0], M.MSG_CLOSE_ACCOUNT, ca.encode_body())
	if not _p19_err(C[0], C[1], 42, "确认串不符"):
		return false
	ca.pass_ = "wrong-pass-9"
	ca.word = p19_cred
	_send(C[0], M.MSG_CLOSE_ACCOUNT, ca.encode_body())
	if not _p19_err(C[0], C[1], 28, "口令错"):
		return false
	ca.pass_ = p19_p2
	_send(C[0], M.MSG_CLOSE_ACCOUNT, ca.encode_body())
	f = _p19_next(C[0], C[1], [M.MSG_ACCOUNT_STATE, M.MSG_ERROR], 8000)
	if f["id"] != M.MSG_ACCOUNT_STATE:
		_p19_fail("注销成功应收到 account_state，实得 id=0x%x" % f["id"])
		return false
	var as2 := M.AccountState.decode(f["body"])
	if as2.kind != 2 or as2.token != "":
		_p19_fail("account_state(kind=2) 不对：kind=%d token 非空=%s" % [as2.kind, str(as2.token != "")])
		return false
	if not _p19_err(C[0], C[1], 8, "注销后断连"):
		return false
	if _p19_next(C[0], C[1], [M.MSG_ERROR, M.MSG_KICK], 3000)["id"] != -1:
		_p19_fail("注销后连接应结束（没等到 EOF）")
		return false
	print("P19c 注销 ok：kind=2「%s」+ err8 + 断连" % as2.text)
	# 7) 注销过的昵称：再登要说"没有账号"（27），而不是"口令错"（28）——玩家据此知道号真没了
	var D := _p19_open(p19_cred)
	if D.is_empty():
		_p19_fail("第四条连接没开起来")
		return false
	if _p19_next(D[0], D[1], [M.MSG_WELCOME], 6000)["id"] != M.MSG_WELCOME:
		_p19_fail("第四条连接没等到 welcome")
		return false
	var ld := M.Login.new()
	ld.name = p19_cred
	ld.pass_ = p19_p2
	_send(D[0], M.MSG_LOGIN, ld.encode_body())
	if not _p19_err(D[0], D[1], 27, "注销后重登"):
		return false
	D[0].disconnect_from_host()
	# 括号不能省：`+` 优先级低于 `%`，否则格式化只作用在后半截字面量上（引擎报 not all arguments converted）。
	print(("SMOKE PASS19: 账号自助 ok（改密验旧口令→token 轮换→新口令重登 ver=%d→旧 token 失效；"
		+ "注销要 err42/err28 两道闸→kind=2+err8+断连→再登 err27）") % ao.token_ver)
	return true

# ---------- C2-2 阶段20：任务链三型全链 ----------
# 新号 Cara 把 reach→kill→offer 整链走一遍：进场自动接 q1、跳草原交付、
# 脚边召怪杀满 10 交付、造 5 枚兽牙跟行商对话上供交付。每段只认 quest_sync(0x8006)。
var p20_npc_eid := 0 # 进草原那波 entity_add 里顺路接住的行商 eid（aoi 只推一次）

func _p20_run() -> bool:
	p20_npc_eid = 0
	var A := _p19_open("Cara")
	if A.is_empty():
		print("SMOKE FAIL p20: 连不上 %s:%d" % [host, port])
		return false
	if _p19_next(A[0], A[1], [M.MSG_WELCOME], 6000)["id"] != M.MSG_WELCOME:
		print("SMOKE FAIL p20: 没等到 welcome")
		return false
	var rg := M.Register.new()
	rg.name = "Cara"
	rg.pass_ = p19_p1
	_send(A[0], M.MSG_REGISTER, rg.encode_body())
	var f := _p19_next(A[0], A[1], [M.MSG_AUTH_OK, M.MSG_ERROR], 6000)
	if f["id"] != M.MSG_AUTH_OK:
		var l0 := M.Login.new()
		l0.name = "Cara"
		l0.pass_ = p19_p1
		_send(A[0], M.MSG_LOGIN, l0.encode_body())
		f = _p19_next(A[0], A[1], [M.MSG_AUTH_OK, M.MSG_ERROR], 6000)
		if f["id"] != M.MSG_AUTH_OK:
			print("SMOKE FAIL p20: Cara 注册与口令登录都失败（id=%d）" % f["id"])
			return false
	var ce := M.CharEnter.new()
	ce.name = "Cara"
	ce.class_ = 1
	_send(A[0], M.MSG_CHAR_ENTER, ce.encode_body())
	if _p19_next(A[0], A[1], [M.MSG_ENTER_SCENE], 8000)["id"] != M.MSG_ENTER_SCENE:
		print("SMOKE FAIL p20: 没等到 enter_scene")
		return false
	# 进场全量推 q1（reach 型）
	f = _p19_next(A[0], A[1], [M.MSG_QUEST_SYNC], 6000)
	if f["id"] != M.MSG_QUEST_SYNC:
		print("SMOKE FAIL p20: 进场没推 quest_sync（新号应自动接 q1）")
		return false
	var q := M.QuestSync.decode(f["body"])
	if q.id != 1 or q.type != 1 or q.done != 0:
		print("SMOKE FAIL p20: 首推应是 q1 reach 且 done=0，得 id=%d type=%d done=%d" % [q.id, q.type, q.done])
		return false
	var g := M.GmCmd.new()
	g.cmd = "goto grassland"
	_send(A[0], M.MSG_GM_CMD, g.encode_body())
	if _p20_quest_wait(A, 2, 12000).is_empty():
		print("SMOKE FAIL p20: 进草原 q1 没交付（reach 挂点没生效？）")
		return false
	# q2：脚边召怪再杀，10 轮
	for i in range(10):
		var gs := M.GmCmd.new()
		gs.cmd = "spawnmob"
		_send(A[0], M.MSG_GM_CMD, gs.encode_body())
		var gk := M.GmCmd.new()
		gk.cmd = "killnearest"
		_send(A[0], M.MSG_GM_CMD, gk.encode_body())
	if _p20_quest_wait(A, 3, 12000).is_empty():
		print("SMOKE FAIL p20: 杀满 10 只 q2 没交付（kill 计数挂点没生效？）")
		return false
	# q3：造 5 枚兽牙 → 与行商（出生点旁 2 格）对话上供（npc eid 在 quest_wait 顺路接住）
	var gi := M.GmCmd.new()
	gi.cmd = "give quest_fang 0 5"
	_send(A[0], M.MSG_GM_CMD, gi.encode_body())
	var t0 := Time.get_ticks_msec()
	while p20_npc_eid == 0 and Time.get_ticks_msec() - t0 < 4000:
		var fe := _p19_next(A[0], A[1], [M.MSG_ENTITY_ADD], 1000)
		if fe["id"] == M.MSG_ENTITY_ADD:
			var ea := M.EntityAdd.decode(fe["body"])
			if ea.kind == 3 and String(ea.name).begins_with("草原行商"):
				p20_npc_eid = ea.eid
	if p20_npc_eid == 0:
		print("SMOKE FAIL p20: 视野里等不到 gr_shop 的 entity_add")
		return false
	var nt := M.NpcTalk.new()
	nt.eid = p20_npc_eid
	_send(A[0], M.MSG_NPC_TALK, nt.encode_body())
	if _p20_quest_wait(A, 4, 8000).is_empty():
		print("SMOKE FAIL p20: 上供 5 枚兽牙 q3 没交付（扣物/对话挂点没生效？）")
		return false
	A[0].disconnect_from_host()
	print("SMOKE PASS20: 任务链 ok（q1 reach 进场自动接→草原交付→q2 十杀交付→q3 上供 5 兽牙交付→q4 接手）")
	return true

# C1-4d/C11 纸娃娃命中表（纯逻辑段，同 p18 口径不占网络）：
# entity_view.set_equip 是三职业外观的唯一入口，C11 起拆成两条独立裁决——
# ① 甲套件目录：只看 5 件共用防具（PD_TIER_SHARED）同档才命中；② 武器/翅膀叠层：
# 按 item id 各自查 PD_WPN_KEYS / PD_WING_KEYS，与整套命中无关（武器不再参与判档）。
# 这里直接实例化 EntityView（不入库、不渲染）把正反用例过一遍——表改了图没跟上、
# 或叠层门控写错分支，都会在这里红，而不是等截图发现"法师穿着战士甲"或"手里没剑"。
func _p21_run() -> bool:
	var EV := preload("res://world/entity_view.gd")
	# [model, equip串, 期望dir（""=不命中）, 期望wing位, 期望武器叠层, 期望翅膀叠层文件]
	var cases := [
		[1, "1003,4003,4103,4203,4303,4403", "warrior_t3", false, "wpn_war_sword_t3", ""],
		[1, "1001,4001,4101,4201,4301,4401", "warrior_t1", false, "wpn_war_sword_t1", ""],
		[2, "1103,4003,4103,4203,4303,4403", "mage_t3", false, "wpn_mage_staff_t3", ""],
		[2, "1101,4001,4101,4201,4301,4401", "mage_t1", false, "wpn_mage_staff_t1", ""],
		[3, "1203,4003,4103,4203,4303,4403", "archer_t3", false, "wpn_arch_bow_t3", ""],
		[3, "1201,4001,4101,4201,4301,4401", "archer_t1", false, "wpn_arch_bow_t1", ""],
		# 翅膀位不干扰甲套件命中；非翅膀 item 占位时只翻 pd_wing、不解析出叠层文件
		[1, "1003,4003,4103,4203,4303,4403,7301", "warrior_t3", true, "wpn_war_sword_t3", ""],
		# C11 真翅膀：8102=霜翼 → 平铺叠层文件 wing_frost
		[1, "1003,4003,4103,4203,4303,4403,8102", "warrior_t3", true, "wpn_war_sword_t3", "wing_frost"],
		[2, "1103,4003,4103,4203,4303,4403,8103", "mage_t3", true, "wpn_mage_staff_t3", "wing_balance"],
		[1, "1003,4001,4103,4203,4303,4403", "", false, "wpn_war_sword_t3", ""], # 散件混搭甲不命中（叠层仍解析，渲染由 pd_on 闸）
		[2, "1003,4003,4103,4203,4303,4403", "mage_t3", false, "wpn_war_sword_t3", ""], # C11：法师穿战士甲+拿战士剑→甲照档命中，剑独立叠层
		[1, "1001,4003,4103,4203,4303,4403", "warrior_t3", false, "wpn_war_sword_t1", ""], # C11：T1 剑 + T3 甲→甲取 T3、剑取 T1
		[4, "1003,4003,4103,4203,4303,4403", "", false, "", ""], # 未知 model 不崩不命中（叠层也不越权解析）
		[1, "9999,4003,4103,4203,4303,4403", "warrior_t3", false, "", ""], # 表外武器 id → 无叠层，退回套件自带 weapon 层
	]
	for c in cases:
		var v = EV.new()
		v.kind = 1
		v.model = c[0]
		v.set_equip(c[1])
		if (String(v.pd_dir) != String(c[2]) or bool(v.pd_on) != (String(c[2]) != "")
				or bool(v.pd_wing) != bool(c[3]) or String(v.pd_wpn) != String(c[4])
				or String(v.pd_wing_ovr) != String(c[5])):
			print("SMOKE FAIL p21: model=%d equip=%s → dir=%s on=%s wing=%s wpn=%s wovr=%s，期望 dir=%s wing=%s wpn=%s wovr=%s" % [
				c[0], c[1], v.pd_dir, v.pd_on, v.pd_wing, v.pd_wpn, v.pd_wing_ovr, c[2], c[3], c[4], c[5]])
			v.free()
			return false
		v.free()
	var npc = EV.new()
	npc.kind = 2 # 怪/宠物/NPC 永远不走纸娃娃
	npc.model = 1
	npc.set_equip("1003,4003,4103,4203,4303,4403")
	if npc.pd_on or npc.pd_wpn != "" or npc.pd_wing_ovr != "":
		print("SMOKE FAIL p21: kind=2 也走了纸娃娃（dir=%s wpn=%s wovr=%s，外观表越权）" % [npc.pd_dir, npc.pd_wpn, npc.pd_wing_ovr])
		npc.free()
		return false
	npc.free()
	# 套件目录必须真实在盘（图没入库/改名没同步 → 这里红，而不是引擎静默缺层）
	for dir in ["warrior_t1", "warrior_t3", "mage_t1", "mage_t3", "archer_t1", "archer_t3"]:
		for nm in ["body", "armor", "helm", "glow_front"]:
			if not ResourceLoader.exists("res://assets/pd/%s/%s.png" % [dir, nm]):
				print("SMOKE FAIL p21: 缺层 res://assets/pd/%s/%s.png（跑 tools/godot/mkpd.py）" % [dir, nm])
				return false
	# C11：武器/翅膀平铺叠层同样必须在盘——表里有名、图没入库，换装会静默退回套件自带层
	var flat: Array = []
	for k in EV.PD_WPN_KEYS:
		flat.append(EV.PD_WPN_KEYS[k])
	for k in EV.PD_WING_KEYS:
		flat.append(EV.PD_WING_KEYS[k])
	for nm in flat:
		if not ResourceLoader.exists("res://assets/pd/%s.png" % nm):
			print("SMOKE FAIL p21: 缺叠层 res://assets/pd/%s.png（跑 tools/godot/mkgear.py）" % nm)
			return false
	print("SMOKE PASS21: 纸娃娃裁决表 ok（3 职业 × T1/T3 六套命中 + 武器/翅膀独立叠层 + 混搭/串职业/未知 model/NPC 反例；24 套件层 + %d 平铺叠层在盘）" % flat.size())
	return true
# （进图那波 entity_add 与 quest_sync 同拍到达，这里不接住后面就再也等不到第二波）。
func _p20_quest_wait(A: Array, want: int, ms: int) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		var f := _p19_next(A[0], A[1], [M.MSG_QUEST_SYNC, M.MSG_ENTITY_ADD], 1000)
		if f["id"] == M.MSG_ENTITY_ADD:
			var ea := M.EntityAdd.decode(f["body"])
			if ea.kind == 3 and String(ea.name).begins_with("草原行商"):
				p20_npc_eid = ea.eid
			continue
		if f["id"] == M.MSG_QUEST_SYNC:
			if M.QuestSync.decode(f["body"]).id == want:
				return f
	return {}

func _p17_hello() -> void:
	var h := M.Hello.new()
	h.proto_ver = M.PROTO_VER
	h.cred = "SmokeTLS"
	p17_tls.put_data(TLVFrame.pack(M.MSG_HELLO, 0, 1, h.encode_body()))
	p17_stage = 2
	p17_ms = Time.get_ticks_msec()

func _tick17(now: int) -> void:
	match p17_stage:
		0:
			p17_tcp.poll()
			if p17_tcp.get_status() == StreamPeerTCP.STATUS_CONNECTED:
				var opts: TLSOptions = null
				if p17_ca != "":
					var ca := X509Certificate.new()
					if ca.load(p17_ca) != OK:
						_p17_fail("--tls-ca=%s 读不进来（路径对不对？是不是 PEM 那份 ca.crt）" % p17_ca)
						return
					opts = TLSOptions.client(ca, "")
				else:
					opts = TLSOptions.client()
				if p17_tls.connect_to_stream(p17_tcp, host, opts) != OK:
					_p17_fail("connect_to_stream 启动握手失败")
					return
				p17_stage = 1
				p17_ms = now
			elif now - p17_ms > 6000:
				_p17_fail("TCP 连不上 %s:%d（服务端没开 -tls-listen？）" % [host, p17_port])
		1:
			p17_tls.poll()
			var st := p17_tls.get_status()
			if st == StreamPeerTLS.STATUS_CONNECTED:
				_p17_hello()
			elif st == StreamPeerTLS.STATUS_ERROR or st == StreamPeerTLS.STATUS_ERROR_HOSTNAME_MISMATCH:
				# 4.4.1 实测：主机名不符也走 STATUS_ERROR（mbedTLS -0x2700），分不开，别假装分得开
				_p17_fail("TLS 握手失败（钉扎 CA=%s；引擎 stderr 有具体原因）" % (p17_ca if p17_ca != "" else "引擎信任库"))
			elif now - p17_ms > 8000:
				_p17_fail("TLS 握手超时（8s）")
		2:
			p17_tls.poll()
			var n := p17_tls.get_available_bytes()
			if n > 0:
				var r := p17_tls.get_data(n)
				if r[0] == OK:
					p17_s.feed(r[1])
					var fr := p17_s.try_next()
					while fr.size() > 0:
						var f: Dictionary = fr[0]
						if f["id"] == M.MSG_WELCOME:
							var w17 := M.Welcome.decode(f["body"])
							p17_digest = w17.spec_digest
							# P6 C0-2：welcome.srv_addr（-public-addr 的公告地址）必须能穿过真 TLS 链路解出来。
							# 空=服务端没配公告地址，这条锚就没意义，直接判失败而不是默默放过。
							if w17.srv_addr == "":
								_p17_fail("welcome.srv_addr 为空：服务端没带 -public-addr，C0-2 公告链路没验到")
								return
							var ok17 := "SMOKE PASS17: TLS 口端到端 ok（StreamPeerTLS 握手 + welcome 帧解出 digest=%s，公告地址=%s，钉扎 CA=%s）" % [
								p17_digest, w17.srv_addr, p17_ca if p17_ca != "" else "引擎信任库"]
							print(ok17)
							p17_tls.disconnect_from_stream()
							p17_tcp.disconnect_from_host()
							if not _p18_run(): # P6 C0-4：TLS 之后是更新轨
								return # 失败路径已 quit(1)，收尾的 quit(0) 会把它盖掉
							if not _p19_run(): # P6 C0-5：账号自助面（裸 socket 阻塞段）
								return
							if not _p20_run(): # C2-2 任务链三型全链（新号 Cara，TLS 收口路径同跑）
								return
							if not _p21_run(): # C1-4d 纸娃娃命中表（纯逻辑）
								return
							finished = true
							quit(0)
							return
						fr = p17_s.try_next()
			if now - p17_ms > 8000:
				_p17_fail("握手成了但 8s 内没收到 welcome（TLS 口上的帧链路不通）")


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--port="):
			port = arg.trim_prefix("--port=").to_int()
		if arg.begins_with("--host="):
			host = arg.trim_prefix("--host=")
		if arg.begins_with("--tls-port="):
			p17_port = arg.trim_prefix("--tls-port=").to_int()
		if arg.begins_with("--tls-ca="):
			p17_ca = arg.trim_prefix("--tls-ca=")
		if arg.begins_with("--update-manifest="):
			p18_url = arg.trim_prefix("--update-manifest=")
	t0 = Time.get_ticks_msec()
	a.connect_to_host(host, port)
	b.connect_to_host(host, port)


func _send(c: StreamPeerTCP, id: int, body: PackedByteArray) -> void:
	c.put_data(TLVFrame.pack(id, 0, 1, body))


func _poll(c: StreamPeerTCP, s: FrameStream) -> Array:
	var out: Array = []
	c.poll()
	var n := c.get_available_bytes()
	if n > 0:
		var r := c.get_data(n)
		if r[0] == OK:
			s.feed(r[1])
			var fr := s.try_next()
			while fr.size() > 0:
				out.append(fr[0])
				fr = s.try_next()
	return out


func _process(_dt: float) -> bool:
	if finished:
		return true
	var now := Time.get_ticks_msec()
	if now - t0 > 265000: # 阶段13/14/15 各加一段（goto+打坏+修理 / 喝药+冷却+增益+到期 / 合成+穿翼），140s 会在尾巴上误红；阶段16 再加 ~25s（跳图 + 三次 GM 往返）
		print("SMOKE FAIL timeout: digest=%s add=%s moved=%s phase=%d p4=%d p6 near/world/party=%s/%s/%s p7 %d/%d+%d/%d xq=%d p13 stage=%d npc=%d worn=%d rep=%s p14 stage=%d hp=%d/%d/%d buff=%s p15 stage=%d npc=%d menu=%s mix=%s p16 stage=%d wb=%x near=%d kinds=%d drops=%d exp=%d/%d" % [
			digest, seen_add, add_x, phase, p4stage, p6_near, p6_world, p6_party,
			p7_struct_got, p7_struct_want, p7_cell_got, p7_cell_want, p7_max_xq,
			p13_stage, p13_npc, p13_worn, p13_rep, p14_stage, p14_hp_full, p14_hp_low, p14_hp_back, p14_buff,
			p15_stage, p15_npc, p15_menu, p15_mix,
			p16_stage, p16_wb, p16_near, p16_mobkinds.size(), p16_drops, p16_exp0, p16_exp1])
		quit(1)
		return true
	if a_ready == false and a.get_status() == StreamPeerTCP.STATUS_CONNECTED:
		a_ready = true
		var h := M.Hello.new()
		h.proto_ver = M.PROTO_VER
		h.platform = 0
		h.tier = 0
		h.cred = "Alice" # P6 B1：dev 模式下 cred 与角色名同（-strict-auth 会校验）
		_send(a, M.MSG_HELLO, h.encode_body())
	if b_ready == false and b.get_status() == StreamPeerTCP.STATUS_CONNECTED:
		b_ready = true
		var h2 := M.Hello.new()
		h2.proto_ver = M.PROTO_VER
		h2.cred = "Bob"
		_send(b, M.MSG_HELLO, h2.encode_body())
	for fr in _poll(a, sa):
		_handle(fr, a, "A")
	for fr in _poll(b, sb):
		_handle(fr, b, "B")
	if phase == 6 and not p6_world_sent and now - t6 > 800:
		p6_world_sent = true
		var wc := M.Chat.new()
		wc.channel = 2
		wc.text = "p3-world"
		_send(a, M.MSG_CHAT, wc.encode_body())
	if phase == 7:
		_tick7(now)
	if phase == 8:
		_tick8(now)
	if phase == 9:
		_tick9(now)
	if phase == 10:
		_tick10(now)
	if phase == 11:
		_tick11(now)
	if phase == 12:
		_tick12(now)
	if phase == 13:
		_tick13(now)
	if phase == 14:
		_tick14(now)
	if phase == 15:
		_tick15(now)
	if phase == 16:
		_tick16(now)
	if phase == 17:
		_tick17(now)
	return false


func _char_enter(c: StreamPeerTCP, who: String) -> void:
	var ce := M.CharEnter.new()
	ce.name = smoke_names[who]
	ce.class_ = 1 if who == "A" else 2
	_send(c, M.MSG_CHAR_ENTER, ce.encode_body())


func _handle(fr: Dictionary, c: StreamPeerTCP, who: String) -> void:
	var body: PackedByteArray = fr["body"]
	match fr["id"]:
		M.MSG_WELCOME:
			var w := M.Welcome.decode(body)
			digest = w.spec_digest
			auth_mode_seen = w.auth_mode
			# P6 B5：新字段能解出来（tag 错位时这里必然是空串，下面阶段10 会把它和 dev 服的期望对齐）
			w_asset = w.asset_ver
			w_update_url = w.update_url
			print("%s welcome sess=%d digest=%s auth_mode=%d" % [who, w.session, w.spec_digest, w.auth_mode])
			if w.auth_mode == 1: # P6 B1：账号模式先口令 login（无档 → err27 转 register）
				auth_wait[who] = true
				var lg := M.Login.new()
				lg.name = smoke_names[who]
				lg.pass_ = smoke_pass
				_send(c, M.MSG_LOGIN, lg.encode_body())
			else:
				_char_enter(c, who)
		M.MSG_AUTH_OK:
			var ao := M.AuthOk.decode(body)
			auth_wait[who] = false
			print("%s auth_ok name=%s is_new=%d token=%d hex token_ver=%d" % [
				who, ao.name, ao.is_new, ao.token.length(), ao.token_ver])
			_char_enter(c, who)
		M.MSG_NOTICE: # P6 B4：GM notice 广播（阶段9 判据）
			var nt := M.Notice.decode(body)
			p9_seen[who] = true
			p9_style = nt.style
			p9_secs = nt.secs
			p9_text = nt.text
			print("%s notice style=%d secs=%d text=%s" % [who, nt.style, nt.secs, nt.text])
			if who == "A" and phase == 13 and nt.text.contains("耐久耗尽"):
				p13_notice = true # 归零必须出声：静默掉面板会被读成"服务器吞属性"
			if who == "A" and phase == 14 and nt.text.contains("使用"):
				p14_use_note = nt.text # 喝药要有回执（含效果量），否则玩家只能猜服务器收没收到
			if who == "A" and phase == 14 and nt.text.contains("结束"):
				p14_end_note = nt.text # 到期也要说一声：增益悄悄掉了 = "我攻怎么莫名其妙低了"
			if who == "A" and phase == 16 and nt.text.contains("世界 Boss"):
				p16_notice = nt.text # 结算公告（击杀才发；现身公告在建图时，这阶段收不到）
		M.MSG_ENTITY_SELF:
			var s := M.EntitySelf.decode(body)
			if who == "A":
				a_eid = s.eid
				print("A self eid=%08x at (%d,%d)q" % [s.eid, s.x, s.y])
				if phase == 16: # 带间距按入图落点算（quant ×4），基准取帧给的位置而不是表里的 128
					p16_ax = int(s.x)
					p16_ay = int(s.y)
				if not a_ew: # 跳图重推会二次 entity_self，已就位则不再 goto（防 err23 噪音）
					var g0 := M.GmCmd.new()
					g0.cmd = "goto elfwood"
					_send(a, M.MSG_GM_CMD, g0.encode_body())
			else:
				b_self = true
				if not b_ew:
					var g0b := M.GmCmd.new()
					g0b.cmd = "goto elfwood"
					_send(b, M.MSG_GM_CMD, g0b.encode_body())
		M.MSG_ENTITY_ADD:
			var ad := M.EntityAdd.decode(body)
			if who == "A" and a_ew and ad.kind == 3 and ad.model == 3102 and p4_smith_eid == 0: # C3-187 修竞态：a_ew(到 elfwood)后才捕=同图 ew_enhance；否则出生王都先捕跨图 ry_enhance，强化仅靠坐标接近(130,126≈128,128)过 npcGuard，A 一移动漂出 3.5 格即被拒无回执 → p4=3 卡死
				p4_smith_eid = ad.eid # C3-187：a_ew 后第一个锻造师(3102)=同图 ew_enhance，p4 强化帧用（不再用跨图 ry_enhance）
			if who == "A" and phase == 13 and ad.kind == 3 and ad.model == 3102:
				p13_npc = ad.eid # 锻造师（func=enhance）兼铁匠：修理帧要发给真 eid，前端不信也要给
			if who == "A" and phase == 15 and ad.kind == 3 and ad.model == 3106:
				p15_npc = ad.eid # 羽翼匠（func=mix，elfwood 125,128）：合成同样只认真帧给的 eid
			if who == "A" and phase == 16:
				if ad.kind == 2:
					p16_mobkinds[int(ad.model)] = true
					if p16_stage == 4:
						p16_spawn += 1 # GM spawnmob 把最低级常驻怪拉到脚边（图上有怪的证据）
					if ad.model == 3006:
						p16_wb = ad.eid # 世界 Boss 那条（GM `boss` 拉近后才进得了 AOI）
						if p16_ax >= 0:
							p16_wbd = maxi(absi(int(ad.x) - p16_ax), absi(int(ad.y) - p16_ay))
					elif p16_stage == 0 and p16_ax >= 0 and absi(int(ad.x) - p16_ax) <= 24 \
							and absi(int(ad.y) - p16_ay) <= 24:
						p16_near += 1 # AOI 半径 15 格，首次入视野就在 6 格内 = 出生点被怪盖住
				elif ad.kind == 4:
					p16_drops += 1 # 世界 Boss 的盒是唯一掉落来源（不走主池 roll）
			if who == "A" and ad.name == "Bob": # P6 B6：跨图=换实体，A 只认最新那条的 eid/pk
				p11_b_eid = ad.eid
				p11_b_pk = ad.pk
			if who == "B" and ad.name == "Alice":
				seen_add = true
				add_x = ad.x
				print("B sees Alice add at x=%d" % ad.x)
			elif who == "A" and phase == 4 and p4stage == 0 and ad.kind == 4 and ad.model == 4001: # C3-187：只认 GM helm_t1(model 4001) 那条；phase2 killnearest 的怪战利品(4002 等)会抢跑被误拾，line1167 等 item_id==4001 永不匹配 → p4=1 卡死
				p4stage = 1
				print("A sees drop eid=%08x model=%d" % [ad.eid, ad.model])
				var pu := M.Action.new()
				pu.act = 10
				pu.target = ad.eid
				_send(a, M.MSG_ACTION, pu.encode_body())
		M.MSG_ENTITY_SYNC:
			var sy := M.EntitySync.decode(body)
			if phase == 7 and who == "B" and sy.eid == a_eid and p7_walking:
				if p7_start_xq == 0:
					p7_start_xq = sy.x
				if sy.x > p7_max_xq:
					p7_max_xq = sy.x
					p7_moved_ms = Time.get_ticks_msec()
			if phase == 1 and who == "B" and seen_add and sy.eid == a_eid and b_self and sy.x != add_x:
				print("SMOKE PASS1: B saw Alice sync x %d -> %d dir=%d" % [add_x, sy.x, sy.dir])
				phase = 2
				# 阶段2：A 停步 → 升级 → 拉怪 → 自动战斗（双方已在 elfwood，怪图内必有）
				var stop := M.MoveIntent.new()
				stop.dir = 8
				_send(a, M.MSG_MOVE_INTENT, stop.encode_body())
				var g1 := M.GmCmd.new()
				g1.cmd = "level 60"
				_send(a, M.MSG_GM_CMD, g1.encode_body())
				var g2 := M.GmCmd.new()
				g2.cmd = "spawnmob"
				_send(a, M.MSG_GM_CMD, g2.encode_body())
				var ac := M.Action.new()
				ac.act = 1
				ac.target = 0
				_send(a, M.MSG_ACTION, ac.encode_body())
		M.MSG_ERROR:
			var e := M.Error_.decode(body)
			print("%s SERVER ERROR %d: %s" % [who, e.code, e.message])
			if auth_wait[who] and e.code == 27: # 无账号 → 就地注册（判据：注册后能正常进场）
				var rg := M.Register.new()
				rg.name = smoke_names[who]
				rg.pass_ = smoke_pass
				_send(c, M.MSG_REGISTER, rg.encode_body())
				print("%s → register %s" % [who, smoke_names[who]])
			if phase == 8 and who == "A" and e.code == 25:
				p8_err = 25 # P6：冷却错误码到达，下面 _tick8 校验文案表覆盖
			if phase == 11 and who == "A" and p11_stage == 0 and e.code == 34:
				p11_err = 34
				p11_msg = e.message
			if phase == 12 and who == "A" and p12_stage == 1 and e.code == 35:
				p12_err = 35
				p12_msg = e.message
			if phase == 13 and who == "A" and p13_stage == 4 and e.code == 36:
				p13_err = 36 # 完好件再点：要一句人话，不能静默
				p13_msg = e.message
			if phase == 14 and who == "A" and e.code >= 37 and e.code <= 39:
				p14_err = e.code # 喝药线三种拒用（满血/冷却/位满）都必须出声
				p14_msg = e.message
			if phase == 15 and who == "A" and (p15_stage == 2 or p15_stage == 4) and p15_err == 0:
				p15_err = e.code # 2=撞赛季门（须 18），4=料齐后的拒单（任何码都是两端表漂移的现场证据）
				p15_msg = e.message
		M.MSG_NPC_MENU: # P6 B6-5：mode=5 的 wing_mask 是"当前赛季能合哪几代"的唯一服务端口径
			var nmu := M.NpcMenu.decode(body)
			if who == "A" and phase == 15:
				p15_menu = {"mode": int(nmu.mode), "count": int(nmu.count), "mask": int(nmu.wing_mask)}
		M.MSG_SELF_UPDATE: # P6 B6-4：治疗只走这条（char_info 里没有血蓝增量，盯错帧=永远"喝了没反应"）
			var su := M.SelfUpdate.decode(body)
			if who == "A" and phase == 14:
				if p14_stage == 0:
					if su.hp > p14_hp_full: # 取最大值：heal 之前可能还排着上一阶段的低血帧
						p14_hp_full = su.hp
				elif p14_stage == 1:
					if p14_hp_low < 0 or su.hp < p14_hp_low:
						p14_hp_low = su.hp
				elif p14_stage >= 2 and p14_hp_low > 0 and su.hp > p14_hp_low:
					p14_hp_back = su.hp
			elif who == "A" and phase == 16:
				# 满级号杀怪前 Exp=0（GM level 到顶把经验清空），所以基线不能筛 exp>0，
				# 否则"基线"会漂到击杀那一帧上，增量永远等不到。
				if p16_stage <= 2:
					p16_exp0 = int(su.exp) # 击杀前基线（GM heal 保证这一拍必有一帧，取最后一条）
				elif p16_exp0 >= 0 and int(su.exp) > p16_exp0:
					p16_exp1 = int(su.exp) # 世界 Boss 的经验只经 settleWorldBoss 下发（不走主池那条）
		M.MSG_BUFF_SYNC: # P6 B6-4（0x108f）：一条增益一帧，同 src 覆盖；remain=0 是收尾而不是静默删除
			var bf := M.BuffSync.decode(body)
			if who == "A" and phase == 14:
				p14_bufcnt += 1
				if bf.remain_ms <= 0:
					p14_end = true
				else:
					p14_buff = {"src": bf.src, "kind": bf.kind, "val": bf.val,
						"dur": bf.dur_ms, "remain": bf.remain_ms}
					var bad := bf.src == 0 or bf.kind < 1 or bf.kind > 3 or bf.val == 0
					bad = bad or bf.dur_ms < 1000 or bf.remain_ms > bf.dur_ms
					if bad:
						print("SMOKE FAIL p14: 增益帧内容不对 src=%d kind=%d val=%d dur=%d remain=%d" % [
							bf.src, bf.kind, bf.val, bf.dur_ms, bf.remain_ms])
						quit(1)
						return
		M.MSG_SKILL_CD: # P6 B6-2：逐技能冷却帧（0x108e，只发给自己）
			var cd := M.SkillCd.decode(body)
			if who == "A" and phase == 12:
				if cd.slot != 1 or cd.remain_ms <= 0 or cd.cd_ms < cd.remain_ms:
					print("SMOKE FAIL p12: 冷却帧不对 slot=%d cd=%d remain=%d" % [cd.slot, cd.cd_ms, cd.remain_ms])
					quit(1)
					return
				if p12_stage == 0:
					p12_cd = {"slot": cd.slot, "cd": cd.cd_ms, "remain": cd.remain_ms}
				elif p12_stage == 1:
					p12_resync = true # 被挡时服务端重推剩余，HUD 遮罩据此对齐
		M.MSG_PK_STATE: # P6 B6：红名状态广播（0x108d）
			var ps := M.PkState.decode(body)
			if ps.eid == a_eid:
				p11_red[who] = ps.red
				p11_pk = ps.pk
		M.MSG_DAMAGE_EVENT:
			if who == "A" and phase == 11 and p11_stage == 2:
				var pd := M.DamageEvent.decode(body)
				if pd.dst == p11_b_eid and p11_b_eid != 0:
					p11_swings += 1
			if who == "A" and phase == 2:
				var de := M.DamageEvent.decode(body)
				if de.src == a_eid and de.dst != a_eid:
					if mob2 == 0:
						mob2 = de.dst
					if de.dst == mob2:
						hits2 += 1
						if de.flags & 1 == 0:
							dealt2 += 1
		M.MSG_MOB_HP:
			if who == "A" and phase == 2:
				var mh := M.MobHp.decode(body)
				if mh.eid == mob2 and mob2 != 0 and mh.hp < mh.max:
					seen_hp_drop = true
		M.MSG_CHAR_INFO:
			if who == "A":
				var ci := M.CharInfo.decode(body)
				last_atk = ci.atk_min
				if phase == 15:
					p15_absorb = int(ci.absorb) # 0x8001 tag22：翅膀吸收唯一的下发通道（self_update 里没有）
					if p15_stage >= 4 and p15_atk0 > 0 and ci.atk_min > p15_atk0:
						p15_atk1 = ci.atk_min
				if phase == 14 and p14_stage == 7 and p14_atk0 > 0 and ci.atk_min > p14_atk0:
					p14_atk1 = ci.atk_min # 增益接进了 recalc 的证据（只写进数组、面板不动=白上）
				if phase == 13:
					p13_gold = int(ci.gold) # 修理是花钱操作：金币随这帧回来（面板+余额同步更新）
				if phase == 3 and atk_base3 > 0 and ci.atk_min > atk_base3 and bag_got and eq_zone1:
					print("SMOKE PASS3: items ok (sword landed, equip panel atk %d -> %d)" % [atk_base3, ci.atk_min])
					# 阶段4（P1）：gm drop → entity_add(kind4) → act=10 拾取入包 → 强化 +1
					phase = 4
					var g4 := M.GmCmd.new()
					g4.cmd = "drop helm_t1"
					_send(a, M.MSG_GM_CMD, g4.encode_body())
		M.MSG_BAG_DELTA:
			if who == "A" and phase == 15: # P6 B6-5：吞件与穿翼都只认逐格增量（材料会跨格，必须求和）
				var d15 := M.BagDelta.decode(body)
				if d15.zone == 0:
					if d15.qty <= 0:
						p15_bag[int(d15.slot)] = {}
					else:
						p15_bag[int(d15.slot)] = {"item": int(d15.item_id), "qty": int(d15.qty),
							"plus": int(d15.plus)}
					if d15.item_id == 8101 and d15.qty >= 1:
						p15_wing_bag = true
				elif d15.zone == 1 and d15.slot == 7:
					p15_wing_cell = int(d15.item_id) if d15.qty > 0 else -1
			elif who == "A" and phase == 14: # P6 B6-4：落包格、扣数、以及"被拒却动了包"都只看这条增量
				var d14 := M.BagDelta.decode(body)
				if d14.zone != 0:
					pass
				elif d14.item_id == 7101: # potion_hp_s
					if p14_watch:
						p14_blk += 1 # 冷却挡下的那次：不该有任何背包变化
					elif d14.qty >= 1 and p14_slot == 0:
						p14_slot = d14.slot
					elif p14_slot != 0 and d14.slot == p14_slot:
						p14_qty = int(d14.qty)
				elif d14.item_id == 7301 and d14.qty >= 1: # elixir_atk
					p14_eslot = d14.slot
			elif who == "A" and phase == 13: # P6 B6-3：耐久只随 bag_delta 增量下来（没有"重推整包"这条路）
				var d13 := M.BagDelta.decode(body)
				if d13.zone == 1:
					if int(d13.dur) > 0:
						p13_worn += 1
					if d13.slot == 1:
						p13_fixed = int(d13.dur)
			elif who == "A" and phase == 3:
				var bd := M.BagDelta.decode(body)
				if bd.zone == 0 and bd.item_id == 1001 and bd.qty == 1 and not bag_got:
					bag_got = true
					var bo := M.BagOp.new()
					bo.op = 1
					bo.bag_slot = bd.slot
					_send(a, M.MSG_BAG_OP, bo.encode_body())
				elif bd.zone == 1 and bd.slot == 1 and bd.item_id == 1001:
					eq_zone1 = true
			elif who == "A" and phase == 4:
				var d4 := M.BagDelta.decode(body)
				if p4stage == 1 and d4.zone == 0 and d4.item_id == 4001 and d4.qty == 1:
					p4stage = 2
					print("A picked drop 4001 -> bag slot %d" % d4.slot)
					var g5 := M.GmCmd.new()
					g5.cmd = "give war_sword_t1"
					_send(a, M.MSG_GM_CMD, g5.encode_body())
					var g6 := M.GmCmd.new()
					g6.cmd = "give gem_bless 0 5"
					_send(a, M.MSG_GM_CMD, g6.encode_body())
					var g7 := M.GmCmd.new()
					g7.cmd = "gold 1000000" # 强化 20000/次，防老存档余额不足
					_send(a, M.MSG_GM_CMD, g7.encode_body())
				elif p4stage == 2 and d4.zone == 0 and d4.item_id == 1001 and d4.qty == 1:
					sword_slot4 = d4.slot
					p4stage = 3
					if p4_smith_eid == 0:
						print("SMOKE FAIL p4: 强化前没捞到锻造师 eid（出生王都该在视野里）——enhance_op 会被 npcGuard 拒")
						quit(1)
						return
					var en := M.EnhanceOp.new()
					en.npc_eid = p4_smith_eid # C3：强化台是 NPC 交易，服务端复核锻造师职能/距离
					en.bag_slot = sword_slot4
					_send(a, M.MSG_ENHANCE_OP, en.encode_body())
		M.MSG_ENHANCE_RESULT:
			if who == "A" and phase == 4 and p4stage == 3:
				var er := M.EnhanceResult.decode(body)
				if er.bag_slot == sword_slot4 and er.event == 1 and er.new_plus == 1:
					print("SMOKE PASS4: drop pickup + enhance +1 ok (bag slot %d)" % sword_slot4)
					# 阶段5（P2）：GM goto 跨图 → 统一进场序列 enter_scene(map=2) 到达即路由正确
					phase = 5
					var g8 := M.GmCmd.new()
					g8.cmd = "goto grassland"
					_send(a, M.MSG_GM_CMD, g8.encode_body())
		M.MSG_REPAIR_RESULT: # P6 B6-3（0x3084）：铁匠受理后的汇总回执，真实扣款以这条为准
			if who == "A" and phase == 13:
				var rr := M.RepairResult.decode(body)
				p13_rep = {"count": int(rr.count), "gold": int(rr.gold), "restored": int(rr.restored)}
				p13_repcnt += 1
		M.MSG_MIX_RESULT: # P6 B6-5（0x2085）：合成结论。逐格增减仍看 bag_delta，这里只核对账单与概率回显
			if who == "A" and phase == 15:
				var mx := M.MixResult.decode(body)
				p15_mix = {"gen": int(mx.gen), "event": int(mx.event), "item": int(mx.item_id),
					"plus": int(mx.plus), "rate": int(mx.rate), "text": mx.text}
		M.MSG_ENTER_SCENE:
			var es := M.EnterScene.decode(body)
			if es.map_id == 5:
				if who == "A":
					a_ew = true
				elif who == "B":
					b_ew = true
				if a_ew and b_ew and phase == 0:
					phase = 1 # 双方已在仙踪林：A 东移，B 观察 add+sync
					print("RENDZVOUS ok phase=1")
					var mv := M.MoveIntent.new()
					mv.dir = 2
					mv.seq = 1
					_send(a, M.MSG_MOVE_INTENT, mv.encode_body())
			elif who == "A" and phase == 11 and es.map_id == 2:
				p11_stage = 2 # 草原全量重推已启动，下面 _tick11 等 entity_add(Bob) 刷新 eid
			elif who == "A" and phase == 5 and es.map_id == 2:
				print("SMOKE PASS5: multi-map transfer ok (enter_scene map=2 tick=%d)" % es.tick)
				# 阶段6（P3）：A 在草原、B 留仙踪林。建队（先 leave 清残留）+ 附近发言
				phase = 6
				t6 = Time.get_ticks_msec()
				var po5 := M.PartyOp.new()
				po5.op = 5
				_send(a, M.MSG_PARTY_OP, po5.encode_body())
				var po1 := M.PartyOp.new()
				po1.op = 1
				_send(a, M.MSG_PARTY_OP, po1.encode_body())
				var nc := M.Chat.new()
				nc.channel = 1
				nc.text = "p3-near"
				_send(a, M.MSG_CHAT, nc.encode_body())
		M.MSG_CHAT_PACK:
			var cp := M.ChatPack.decode(body)
			if phase == 6 and who == "A" and cp.channel == 1 and cp.text == "p3-near":
				p6_near = true
				print("P3 near echo: %s -> %s" % [cp.src_name, cp.text])
				_check6()
			elif phase == 6 and who == "B" and cp.channel == 2 and cp.text == "p3-world":
				p6_world = true
				print("P3 world chat crossed maps to B")
				_check6()
		M.MSG_PARTY_STATE:
			if phase == 6 and who == "A":
				var ps := M.PartyState.decode(body)
				if ps.event == 2 and ps.size == 1:
					p6_party = true
					print("P3 party created (event2 size1 leader=%s)" % ps.leader)
					_check6()
		M.MSG_MAP_INFO: # P5 世界层哨兵（阶段7 对账）
			if phase == 7 and who == "A":
				var mi := M.MapInfo.decode(body)
				if mi.map_id == 1:
					p7_struct_want = mi.n_struct
					p7_cell_want = mi.n_cell
					print("A royalia map_info n_struct=%d n_cell=%d" % [mi.n_struct, mi.n_cell])
		M.MSG_MAP_STRUCT:
			if phase == 7 and who == "A":
				if p7_struct_got == 0:
					var ms0 := M.MapStruct.decode(body)
					print("A map_struct[0] id=%d kind=%d key=%s rect=(%d,%d)+%dx%d h=%d flags=%d" % [
						ms0.id, ms0.kind, ms0.key, ms0.x, ms0.y, ms0.w, ms0.h, ms0.height, ms0.flags])
				p7_struct_got += 1
		M.MSG_MAP_CELLS:
			if phase == 7 and who == "A":
				p7_cell_got += 1
	if phase == 2 and hits2 >= 3 and dealt2 >= 1 and seen_hp_drop:
		print("SMOKE PASS2: combat slice ok (hits=%d dealt=%d mob=%08x)" % [hits2, dealt2, mob2])
		phase = 3
		atk_base3 = last_atk
		# C2-4：spawnmob 把 elfwood 最低级怪（bramblefiend，ai 从 ranged 改 fixed 站桩远程弹道）
		# 拉到两个 AFK 客户端脚边。combat 竖切已在 PASS2 验证完毕，接下来的 phase 3 是被动等
		# bag_delta→wear→char_info 的背包阶段——留一只持续弹道输出的活怪在旁边，既会干扰
		# give 的回包时序、又会在客户端静默等待期把它打死（pvp_death killer=怪物），进而
		# 60s idle timeout 判死。这里先清怪 + 回血，把背包阶段与战斗隔离（等价 C2-3 的通过条件）。
		var gk2 := M.GmCmd.new()
		gk2.cmd = "killnearest"
		_send(a, M.MSG_GM_CMD, gk2.encode_body())
		var gh2 := M.GmCmd.new()
		gh2.cmd = "heal"
		_send(a, M.MSG_GM_CMD, gh2.encode_body())
		var g3 := M.GmCmd.new()
		g3.cmd = "give war_sword_t1"
		_send(a, M.MSG_GM_CMD, g3.encode_body())


func _check6() -> void:
	if p6_near and p6_world and p6_party:
		print("SMOKE PASS6: chat near echo + world cross-map + party create ok (P3)")
		_start7()


# ---------- 阶段7（P5 世界层 + 阻挡裁决） ----------

func _start7() -> void:
	phase = 7
	p7_struct_want = 0
	p7_cell_want = 0
	p7_struct_got = 0
	p7_cell_got = 0
	p7_walking = false
	p7_max_xq = 0
	p7_start_xq = 0
	p7_moved_ms = Time.get_ticks_msec()
	# 双方迁王都：同图才进 AOI（B 观察 A 的 sync），且王都有城垣/雕像可撞
	var ga := M.GmCmd.new()
	ga.cmd = "goto royalia"
	_send(a, M.MSG_GM_CMD, ga.encode_body())
	var gb := M.GmCmd.new()
	gb.cmd = "goto royalia"
	_send(b, M.MSG_GM_CMD, gb.encode_body())


func _tick7(now: int) -> void:
	if not p7_walking:
		if now - p7_moved_ms > 12000:
			print("SMOKE FAIL p7 timeout: royalia 世界层未凑齐 struct %d/%d cell %d/%d" % [p7_struct_got, p7_struct_want, p7_cell_got, p7_cell_want])
			quit(1)
			return
		if p7_struct_want <= 0 or p7_cell_want <= 0:
			return
		if p7_struct_got < p7_struct_want or p7_cell_got < p7_cell_want:
			return
		print("P5 layer ok: map_struct %d 帧 + map_cells %d 段（哨兵一致）" % [p7_struct_got, p7_cell_got])
		p7_walking = true
		p7_moved_ms = now
		var mv := M.MoveIntent.new()
		mv.dir = 2 # 正东：雕像 x137 / 东垣 x158 都会拦住
		mv.seq = 7
		_send(a, M.MSG_MOVE_INTENT, mv.encode_body())
		return
	if p7_max_xq <= p7_start_xq:
		return
	var traveled := float(p7_max_xq - p7_start_xq) / 4.0
	if traveled >= 6.0 and now - p7_moved_ms > 1500:
		var stopx := float(p7_max_xq) / 4.0
		print("SMOKE PASS7: world layer + wall stop ok (n_struct=%d n_cell=%d, 东行 %.2f 格后停在 x=%.2f)" % [p7_struct_want, p7_cell_want, traveled, stopx])
		_start8(now)


# ---------- 阶段8（P6 错误可见性） ----------
# 连发两条附近聊天 → 服务端 err25（500ms 冷却）；客户端必须拿到码 + 有中文文案。
# 过去 server_error 有发无接，err21~26 在窗口里完全静默，这条就是防回归。

const UID := preload("res://ui_data.gd")


func _start8(now: int) -> void:
	phase = 8
	p8_err = 0
	p8_moved_ms = now
	for i in 2:
		var c := M.Chat.new()
		c.channel = 1
		c.text = "p8-fast-%d" % i
		_send(a, M.MSG_CHAT, c.encode_body())


func _tick8(now: int) -> void:
	if p8_err == 0:
		if now - p8_moved_ms > 4000:
			print("SMOKE FAIL p8: 未收到 err25（聊天冷却帧丢失？）")
			quit(1)
		return
	var txt := String(UID.ERRORS.get(p8_err, ""))
	if txt == "":
		print("SMOKE FAIL p8: 错误码 %d 无客户端文案（ui_data.gd 未跑 uidata2gd.mjs？）" % p8_err)
		quit(1)
		return
	var full := String(UID.err_text(p8_err, "说太快了"))
	if not full.contains(txt) or not full.contains("说太快了"):
		print("SMOKE FAIL p8: err_text 拼接异常 -> " + full)
		quit(1)
		return
	print("SMOKE PASS8: 错误码可见 ok（err%d -> %s）" % [p8_err, full])
	_start9(now)


# ---------- 阶段9（P6 B4 公告广播） ----------
# A 发 GM notice → 服务端 0x8004 全服广播：两端都要收到同一条（style/secs/正文一致）。
# 判据落在"跨连接可达"而不是"UI 画得好"：UI 由窗口版截图目验，协议层这里管送达。

func _start9(now: int) -> void:
	phase = 9
	p9_seen = {"A": false, "B": false}
	p9_style = -1
	p9_secs = -1
	p9_text = ""
	p9_moved_ms = now
	var g := M.GmCmd.new()
	g.cmd = "notice 2 9 冒烟公告九"
	_send(a, M.MSG_GM_CMD, g.encode_body())


func _tick9(now: int) -> void:
	if not (p9_seen["A"] and p9_seen["B"]):
		if now - p9_moved_ms > 5000:
			print("SMOKE FAIL p9: 公告未达两端 A=%s B=%s" % [p9_seen["A"], p9_seen["B"]])
			quit(1)
		return
	if p9_style != 2 or p9_secs != 9 or not p9_text.contains("冒烟公告九"):
		print("SMOKE FAIL p9: 公告内容不对 style=%d secs=%d text=%s" % [p9_style, p9_secs, p9_text])
		quit(1)
		return
	print("SMOKE PASS9: 公告广播 ok（0x8004 style=%d secs=%d，两端同文）" % [p9_style, p9_secs])
	_start10(now)


# ---------- 阶段10（P6 B5 版本闸门与更新通道） ----------
# 三段判据，全部不需要"再打一个旧包"：
#   1) NetSession.version_block 纯函数：空值放行 / 大小写不敏感 / digest 与 asset 各自出对应文案。
#   2) 0x8005 常量与 RedirectUpdate 编解码往返：三端同一份 proto 生成，tag 错位=字段全空=闸门静默。
#   3) 第三条连接带错 digest 仍能拿到 welcome：闸门默认关，开发链路（robot/冒烟/旧端）不能被自己锁死。
# 服务端侧的"闸门真会拒"由 Go 用例 TestB5* 覆盖（同一条协议，跨语言双向）。

func _start10(now: int) -> void:
	phase = 10
	var S := preload("res://net/session.gd")
	# [客 digest, 服 digest, 客 asset, 服 asset, 期望放行]
	var cases := [
		["", "", "", "", true],                                # 开发包：谁都不校验
		["9fb75016f8777db7", "9fb75016f8777db7", "", "", true], # 同批导出
		["9fb75016f8777db7", "0000000000000000", "", "", false],
		["9FB75016F8777DB7", "9fb75016f8777db7", "", "", true], # 摘要大小写不敏感
		["", "", "a1", "b2", false],                            # 只换过贴图
	]
	for cs in cases:
		var r: String = S.version_block(cs[0], cs[1], cs[2], cs[3])
		var ok := (r == "")
		if ok != bool(cs[4]):
			print("SMOKE FAIL p10: version_block(%s) = %s，期望 %s" % [
				", ".join(cs), "放行" if ok else "拦截", "放行" if bool(cs[4]) else "拦截"])
			quit(1)
			return
		if ok:
			continue
		# 拦截时必须说清"哪边是什么版本"，只写"版本不符"玩家无从反馈
		if not (r.contains("服务器") and r.contains("客户端") and r.contains("请更新")):
			print("SMOKE FAIL p10: 文案缺要素 -> " + r)
			quit(1)
			return
	if M.MSG_REDIRECT_UPDATE != 0x8005:
		print("SMOKE FAIL p10: 0x8005 常量漂移 -> %d" % M.MSG_REDIRECT_UPDATE)
		quit(1)
		return
	var ru := M.RedirectUpdate.new()
	ru.reason = 2
	ru.manifest_url = "http://dl.example.test/beta"
	ru.detail = "数值表版本不符（服务器 aaaa / 客户端 bbbb），请更新客户端"
	var back := M.RedirectUpdate.decode(ru.encode_body())
	if back.reason != 2 or back.manifest_url != ru.manifest_url or back.detail != ru.detail:
		print("SMOKE FAIL p10: RedirectUpdate 往返不一致 -> %d/%s/%s" % [back.reason, back.manifest_url, back.detail])
		quit(1)
		return
	# 第三条连接：错 digest 也应放行（闸门关着），否则说明 dev 链路被自己锁死了
	p10_c.connect_to_host(host, port)
	p10_moved_ms = now


func _tick10(now: int) -> void:
	if p10_welcomed:
		print('SMOKE PASS10: 版本闸门 ok（version_block 5 例 + 0x8005 往返 + 空/错 digest 不误伤；服 asset="%s" url="%s"）' % [
			w_asset, w_update_url])
		_start11(now)
		return
	# 先 poll 再看状态：connect_to_host 是异步的，不 poll 会永远停在 CONNECTING
	for fr in _poll(p10_c, p10_s): # _poll 给的已是帧字典（try_next()[0]），别再套下标
		if fr["id"] == M.MSG_WELCOME:
			p10_welcomed = true
		elif fr["id"] == M.MSG_REDIRECT_UPDATE or fr["id"] == M.MSG_ERROR:
			print("SMOKE FAIL p10: 闸门默认关却拒了旧包（阶段10 会自锁 dev 链路）")
			quit(1)
			return
	if not p10_ready and p10_c.get_status() == StreamPeerTCP.STATUS_CONNECTED:
		p10_ready = true
		var h := M.Hello.new()
		h.proto_ver = M.PROTO_VER
		h.cred = "Zoe"
		h.asset_ver = "oldpack"
		h.spec_digest = "0000000000000000"
		_send(p10_c, M.MSG_HELLO, h.encode_body())
	if now - p10_moved_ms > 5000:
		print("SMOKE FAIL p10: 没等到第三条连接的 welcome（status=%d ready=%s）" % [p10_c.get_status(), p10_ready])
		quit(1)


# ---------- 阶段11（P6 B6 最小 PK） ----------
# 客户端只该做两件事：**渲染服务端给的红名**、**把 err34 说成人话**。
# 所以这里不复制阈值判据（red_threshold 在服务端），只验帧到没到、tag 对不对、文案全不全。
# 规则矩阵（安全区/等级窗/爆装/洗白）由 Go 用例 TestB6* 钉死，跨语言双向。

func _start11(now: int) -> void:
	phase = 11
	p11_stage = 0
	p11_err = 0
	p11_msg = ""
	p11_swings = 0
	p11_red = {"A": -1, "B": -1}
	p11_pk = 0
	# p11_b_eid / p11_b_pk 不清零：A 自阶段7 就在王都，Bob 那条 entity_add 早就到过了，
	# 清零等于要求"再推一次"——活人不会重推，9s 到点就误红（B6-6 复跑就在这翻的车）。
	# 真死了的人才会被下面的 act=9 复活重推，钩子把 eid/pk 一起刷新，陈旧自然被覆盖。
	p11_moved_ms = now
	p11_retry_ms = now
	# ① 常量与编解码先自证：tag 错位时"红名不变色"会被当成玩法 bug 查半天
	if M.MSG_PK_STATE != 0x108D:
		print("SMOKE FAIL p11: 0x108d 常量漂移 -> %d" % M.MSG_PK_STATE)
		quit(1)
		return
	var ps := M.PkState.new()
	ps.eid = 0x11223344
	ps.red = 1
	ps.pk = 4321
	var back := M.PkState.decode(ps.encode_body())
	if back.eid != ps.eid or back.red != 1 or back.pk != 4321:
		print("SMOKE FAIL p11: PkState 往返不一致 -> %08x/%d/%d" % [back.eid, back.red, back.pk])
		quit(1)
		return
	var ea := M.EntityAdd.new()
	ea.eid = 7
	ea.kind = 1
	ea.name = "X"
	ea.pk = 1
	if M.EntityAdd.decode(ea.encode_body()).pk != 1:
		print("SMOKE FAIL p11: entity_add.pk（tag8）解不出来，旧端忽略/新端描红的前提没了")
		quit(1)
		return
	# ② 先把两人摆回"可打"状态：阶段2~5 的怪战可能已经把 Bob 打死，而 aoiTick 对
	#    Dead 实体只单向裁剪——死人看得见别人、别人看不见他（本阶段第一版就栽在这，
	#    攻击打到一个陈年 eid 上，安静无回执）。所以先 act=9 复活，再等视野重连。
	for c in [a, b]:
		var rz := M.Action.new()
		rz.act = 9
		_send(c, M.MSG_ACTION, rz.encode_body())
	# ③ 同段位：让"打不动"只剩安全区一个原因（等级窗若先拦，文案就不是安全区了）
	for c in [a, b]:
		var gl := M.GmCmd.new()
		gl.cmd = "level 20"
		_send(c, M.MSG_GM_CMD, gl.encode_body())
		var gh := M.GmCmd.new()
		gh.cmd = "heal"
		_send(c, M.MSG_GM_CMD, gh.encode_body())


func _p11_attack() -> void:
	if p11_b_eid == 0:
		return
	var ac := M.Action.new()
	ac.act = 1
	ac.target = p11_b_eid
	_send(a, M.MSG_ACTION, ac.encode_body())


func _tick11(now: int) -> void:
	if now - p11_moved_ms > 9000:
		print("SMOKE FAIL p11: stage=%d err=%d msg=%s swings=%d red=%s/%s pk=%d b_eid=%08x add_pk=%d" % [
			p11_stage, p11_err, p11_msg, p11_swings, p11_red["A"], p11_red["B"], p11_pk, p11_b_eid, p11_b_pk])
		quit(1)
		return
	match p11_stage:
		0: # 王都：点名 Bob → err34
			if now - p11_moved_ms < 1500:
				return # 给 act=9 复活"重推 add"留窗口：死了的人会来新的，没死的按已在视野里的 eid 开打
			if p11_b_eid == 0:
				return
			if p11_err == 34:
				var txt := String(UID.ERRORS.get(34, ""))
				if txt == "":
					print("SMOKE FAIL p11: err34 无客户端文案（dataspec 改过没跑 uidata2gd.mjs？）")
					quit(1)
					return
				if not p11_msg.contains("安全区"):
					print("SMOKE FAIL p11: err34 回执不成人话 -> " + p11_msg)
					quit(1)
					return
				print("SMOKE PASS11a: 王都同段位打不动（err34=%s / 客端文案=%s）" % [p11_msg, txt])
				p11_stage = 1
				p11_moved_ms = now
				p11_b_pk = -1 # 草原必须重新拿到 Bob 的 add（跨图=换实体，旧 eid 是空气）
				for c in [a, b]:
					var g := M.GmCmd.new()
					g.cmd = "goto grassland"
					_send(c, M.MSG_GM_CMD, g.encode_body())
				return
			if now - p11_retry_ms > 600:
				p11_retry_ms = now
				_p11_attack()
		1: # 迁图中（enter_scene map=2 由 _handle 推进 stage）
			pass
		2: # 草原：同段位出手 → 对 Bob 的 damage_event
			if p11_b_pk < 0:
				return
			if p11_swings >= 1:
				if p11_b_pk != 0:
					print("SMOKE FAIL p11: 白名进场 entity_add.pk=%d，应为 0" % p11_b_pk)
					quit(1)
					return
				print("SMOKE PASS11b: 野外同段位打到人（对 Bob 伤害帧 %d 条，add_pk=0 对齐）" % p11_swings)
				p11_stage = 3
				p11_moved_ms = now
				var g3 := M.GmCmd.new()
				g3.cmd = "pk 999"
				_send(a, M.MSG_GM_CMD, g3.encode_body())
				return
			if now - p11_retry_ms > 500:
				p11_retry_ms = now
				_p11_attack()
		3: # 红名广播：A 自己与视野内的 B 都要收到 red=1
			if p11_red["A"] == 1 and p11_red["B"] == 1:
				if p11_pk != 999:
					print("SMOKE FAIL p11: pk_state.pk=%d != 999（tag 错位？）" % p11_pk)
					quit(1)
					return
				print("SMOKE PASS11: 最小 PK ok（王都 err34 + 野外掉血 + 0x108d 红名两端可达 pk=%d）" % p11_pk)
				_start12(now)
				return

# ---------- 阶段12（P6 B6-2 逐技能冷却） ----------
# 本地表（ui_data.SKILLS 的 cd/delay）只用来"提前挡一次键"，真值由服务端 0x108e 说死。
# 所以这里验三件：① 编解码/常量对齐（tag 错位=遮罩拿别人的数字画自己的槽）；
# ② 首次施法进 CD，且服务端档与本地表同值（改表没跑 uidata2gd.mjs 会在这里红）；
# ③ CD 中再点同槽 → err35 出声 + 权威剩余重推（"CD 转了没伤害"的静默丢帧是最难查的手感 bug）。

func _start12(now: int) -> void:
	phase = 12
	p12_stage = 0
	p12_cd = {"slot": 0, "cd": 0, "remain": 0}
	p12_resync = false
	p12_err = 0
	p12_msg = ""
	p12_moved_ms = now
	p12_retry_ms = now
	if M.MSG_SKILL_CD != 0x108E:
		print("SMOKE FAIL p12: 0x108e 常量漂移 -> %d" % M.MSG_SKILL_CD)
		quit(1)
		return
	var rt := M.SkillCd.new()
	rt.slot = 3
	rt.cd_ms = 5000
	rt.remain_ms = 1234
	var back := M.SkillCd.decode(rt.encode_body())
	if back.slot != 3 or back.cd_ms != 5000 or back.remain_ms != 1234:
		print("SMOKE FAIL p12: SkillCd 往返不一致 -> %d/%d/%d" % [back.slot, back.cd_ms, back.remain_ms])
		quit(1)
		return
	if String(UID.ERRORS.get(35, "")) == "":
		print("SMOKE FAIL p12: err35 无客户端文案（dataspec 改过没跑 uidata2gd.mjs？）")
		quit(1)
		return
	var rows: Array = UID.SKILLS.get(1, []) # A 是战士
	if rows.size() < 2 or int(rows[0].cd) <= 0 or int(rows[1].cd) <= 0:
		print("SMOKE FAIL p12: ui_data.SKILLS 战士槽缺 cd 字段 -> %s" % rows)
		quit(1)
		return
	if int(rows[0].cd) == int(rows[1].cd):
		print("SMOKE FAIL p12: 两槽 CD 同档（%d），逐技能节奏没落到表里" % rows[0].cd)
		quit(1)
		return
	# 阶段11 把两人拉到 20 级，裂斩要 8 点蓝：拉满并保证 MP 够用，再拉一只脚边怪当靶
	for cmd in ["level 150", "heal", "spawnmob"]:
		var g := M.GmCmd.new()
		g.cmd = cmd
		_send(a, M.MSG_GM_CMD, g.encode_body())
	_p12_cast()


func _p12_cast() -> void:
	var ac := M.Action.new()
	ac.act = 2
	ac.skill = 1
	ac.target = 0
	_send(a, M.MSG_ACTION, ac.encode_body())


func _tick12(now: int) -> void:
	if now - p12_moved_ms > 10000:
		print("SMOKE FAIL p12: stage=%d cd=%s err=%d msg=%s resync=%s" % [
			p12_stage, p12_cd, p12_err, p12_msg, p12_resync])
		quit(1)
		return
	match p12_stage:
		0: # 等首次施法进 CD（脚边怪可能已被阶段11 打死，没目标=技能静默不放，故重试）
			if int(p12_cd.cd) > 0:
				var rows: Array = UID.SKILLS.get(1, [])
				if int(p12_cd.cd) != int(rows[0].cd):
					print("SMOKE FAIL p12: 服务端 cd=%d != 本地表 cd=%d（两张表开始说谎）" % [p12_cd.cd, rows[0].cd])
					quit(1)
					return
				if not (p12_cd.remain > 0 and p12_cd.remain <= p12_cd.cd):
					print("SMOKE FAIL p12: 剩余不在 (0, cd] 区间 -> %s" % p12_cd)
					quit(1)
					return
				print("SMOKE PASS12a: 裂斩冷却可达（0x108e cd=%d remain=%d，与服务端同档）" % [p12_cd.cd, p12_cd.remain])
				p12_stage = 1
				p12_moved_ms = now
				_p12_cast() # 立刻同槽再点：这一刀必须被挡且必须出声
				return
			if now - p12_retry_ms > 700:
				p12_retry_ms = now
				var g := M.GmCmd.new()
				g.cmd = "spawnmob"
				_send(a, M.MSG_GM_CMD, g.encode_body())
				_p12_cast()
		1: # 被挡：err35 + 重推本槽剩余
			if p12_err == 35 and p12_resync:
				if not p12_msg.contains("冷却"):
					print("SMOKE FAIL p12: err35 回执不成人话 -> " + p12_msg)
					quit(1)
					return
				print("SMOKE PASS12: 逐技能冷却 ok（首次进 CD %dms + 冷却中再点 err35=%s + 0x108e 权威重推）" % [
					p12_cd.cd, p12_msg])
				_start13(now)
				return
			if now - p12_retry_ms > 500:
				p12_retry_ms = now
				_p12_cast()

# ---------- 阶段13（P6 B6-3 耐久与修理） ----------
# 磨损概率与扣款算式在 Go 端钉死（world/b6_dur_test.go + dataspec/durability_test.go），
# 这里只判"掌机/PC 看得见的东西有没有到"：
# ① 耐久变化随 bag_delta 增量下发（客户端没有"重推整包"这条路，漏字段=面板永远满）；
# ② 归零同时出声 + 掉面板（静默掉属性会被玩家读成服务器吞数值）；
# ③ 0x3003→0x3084 一键修理真扣钱、真回面板，完好件再点吃 err36 且不产生第二条回执（=不二次扣款）；
# ④ 本地图版认得 dur（改表没跑 items2gd.mjs 时客户端算不出"剩余/上限"，这里当场红）。

func _p13_gm(cmd: String) -> void:
	var g := M.GmCmd.new()
	g.cmd = cmd
	_send(a, M.MSG_GM_CMD, g.encode_body())


func _p13_repair(scope: int, zone: int, slot: int) -> void:
	var ro := M.RepairOp.new()
	ro.npc_eid = p13_npc
	ro.scope = scope
	ro.zone = zone
	ro.slot = slot
	_send(a, M.MSG_REPAIR_OP, ro.encode_body())


func _start13(now: int) -> void:
	phase = 13
	p13_stage = 0
	p13_npc = 0
	p13_worn = 0
	p13_fixed = -1
	p13_notice = false
	p13_atk_bad = -1
	p13_rep = {}
	p13_repcnt = 0
	p13_err = 0
	p13_msg = ""
	p13_gold = -1
	p13_moved_ms = now
	p13_retry_ms = now
	if M.MSG_REPAIR_OP != 0x3003 or M.MSG_REPAIR_RESULT != 0x3084:
		print("SMOKE FAIL p13: 修理协议常量漂移 -> op=%x result=%x" % [M.MSG_REPAIR_OP, M.MSG_REPAIR_RESULT])
		quit(1)
		return
	var probe := M.RepairOp.new()
	probe.npc_eid = 0x11223344
	probe.scope = 4
	probe.zone = 1
	probe.slot = 2
	var pb := M.RepairOp.decode(probe.encode_body())
	if pb.npc_eid != 0x11223344 or pb.scope != 4 or pb.zone != 1 or pb.slot != 2:
		print("SMOKE FAIL p13: RepairOp 往返不一致 -> %08x/%d/%d/%d" % [pb.npc_eid, pb.scope, pb.zone, pb.slot])
		quit(1)
		return
	if String(UID.ERRORS.get(36, "")) == "":
		print("SMOKE FAIL p13: err36 无客户端文案（dataspec 改过没跑 uidata2gd.mjs？）")
		quit(1)
		return
	# 1001=铁脊短剑（阶段3 就穿在身上）：图版里必须带 dur，且本地估价非 0
	if ItemsData.dur_max(1001, 0) <= 0 or ItemsData.repair_cost(1001, 0, 30) <= 0:
		print("SMOKE FAIL p13: items_data.gd 不认耐久 dur_max=%d repair_cost=%d（跑 items2gd.mjs）" % [
			ItemsData.dur_max(1001, 0), ItemsData.repair_cost(1001, 0, 30)])
		quit(1)
		return
	if not eq_zone1:
		print("SMOKE FAIL p13: 阶段3 的武器没在装备区（本阶段的装备格断言没有落点）")
		quit(1)
		return
	# 换到王都并喂钱：goto 会重推整张视野，锻造师 ry_enhance(130,126) 作为 entity_add 到达
	for cmd in ["goto royalia", "gold 200000"]:
		_p13_gm(cmd)


func _tick13(now: int) -> void:
	if now - p13_moved_ms > 20000:
		print("SMOKE FAIL p13: stage=%d npc=%08x worn=%d fixed=%d notice=%s rep=%s err=%d msg=%s" % [
			p13_stage, p13_npc, p13_worn, p13_fixed, p13_notice, p13_rep, p13_err, p13_msg])
		quit(1)
		return
	match p13_stage:
		0: # 等 goto 后视野里的锻造师（修理财在花钱一侧，服务端复核职能与距离，eid 必须是真帧给的）
			if p13_npc != 0:
				p13_stage = 1
				p13_moved_ms = now
				_p13_gm("dur 999") # 造"打了一段时间"的现场：不靠砍上千刀，那会让这条锚又慢又脆
			elif now - p13_retry_ms > 1500:
				p13_retry_ms = now
				_p13_gm("goto royalia")
		1: # 打坏要三样一起到：装备格带损耗 + 出声 + 面板掉
			if p13_worn > 0 and p13_notice and last_atk > 0:
				p13_atk_bad = last_atk
				p13_stage = 2
				p13_moved_ms = now
				_p13_repair(4, 0, 0)
			elif now - p13_retry_ms > 1200:
				p13_retry_ms = now
				_p13_gm("dur 999")
		2: # 回执三格都要有数（全 0 = 空转，等于玩家付了钱什么都没发生）
			if p13_rep.get("count", 0) > 0 and p13_rep.get("gold", 0) > 0 and p13_rep.get("restored", 0) > 0:
				p13_stage = 3
				p13_moved_ms = now
			elif p13_err != 0:
				print("SMOKE FAIL p13: 锻造师没受理修理，直接报错 code=%d" % p13_err)
				quit(1)
				return
		3: # 修完：装备格 dur 归 0 + 面板回到坏之前
			if p13_fixed == 0 and p13_atk_bad > 0 and last_atk > p13_atk_bad:
				p13_stage = 4
				p13_moved_ms = now
				_p13_repair(4, 0, 0) # 面板过期的连点场景：必须出声，且不得再扣一次
		4: # err36 说人话 + 没有第二条回执（回执只在真扣钱时发，条数就是账）
			if p13_err == 36 and p13_repcnt == 1:
				if not p13_msg.contains("没有需要修理"):
					print("SMOKE FAIL p13: err36 回执不成人话 -> " + p13_msg)
					quit(1)
					return
				print("SMOKE PASS13: 耐久与修理 ok（磨损 %d 格可达 + 归零出声掉面板 %d → 修理 %s → 完好再点 err36=%s）" % [
					p13_worn, p13_atk_bad, p13_rep, p13_msg])
				_start14(now)
				return
			if p13_repcnt > 1:
				print("SMOKE FAIL p13: 完好件重复修理仍产生第二条回执（=二次扣款）%s" % p13_rep)
				quit(1)
				return

# ---------- 阶段14（P6 B6-4 消耗品与临时增益） ----------
# 数值曲线（+60/+160/+300、冷却 1200ms、位上限 4）在 Go 端钉死：
# world/b6_buff_test.go 判算式，dataspec/buff_test.go 判表与客户端转写一致。
# 这一段只判端上三件事，它们必须走真连接才成立：
# ① 治疗随 0x1085 self_update 回来（不是 char_info——盯错帧的客户端永远"喝了没反应"）；
# ② 0x108f 能编解码到端，且面板随 char_info 重发（增益只写进数组=玩家看不见也打不高）；
# ③ 拒用（冷却/满血/位满）出声且不动背包，到期由服务端推 remain=0 收尾并让面板回落。
# 造伤口与喝药都走 GM：窗口版右键受前台锁（B6-3 教训），靠怪打出血口又不稳定。

func _p14_gm(cmd: String) -> void:
	var g := M.GmCmd.new()
	g.cmd = cmd
	_send(a, M.MSG_GM_CMD, g.encode_body())


func _p14_use(slot: int) -> void:
	var bo := M.BagOp.new()
	bo.op = 4
	bo.bag_slot = slot
	_send(a, M.MSG_BAG_OP, bo.encode_body())


func _start14(now: int) -> void:
	phase = 14
	p14_stage = 0
	p14_hp_full = -1
	p14_hp_low = -1
	p14_hp_back = -1
	p14_slot = 0
	p14_qty = -1
	p14_used = false
	p14_blk = 0
	p14_watch = false
	p14_err = 0
	p14_msg = ""
	p14_use_note = ""
	p14_end_note = ""
	p14_atk0 = -1
	p14_atk1 = -1
	p14_eslot = 0
	p14_buff = {}
	p14_bufcnt = 0
	p14_end = false
	p14_moved_ms = now
	p14_retry_ms = now
	if M.MSG_BUFF_SYNC != 0x108F:
		print("SMOKE FAIL p14: 增益协议常量漂移 -> %x" % M.MSG_BUFF_SYNC)
		quit(1)
		return
	# 编解码往返（tag 错位时这里就会露馅：src 读到 kind、dur 读到 remain）
	var probe := M.BuffSync.new()
	probe.src = 7301
	probe.kind = 1
	probe.val = 12
	probe.dur_ms = 60000
	probe.remain_ms = 41000
	var pb := M.BuffSync.decode(probe.encode_body())
	if pb.src != 7301 or pb.kind != 1 or pb.val != 12 or pb.dur_ms != 60000 or pb.remain_ms != 41000:
		print("SMOKE FAIL p14: BuffSync 往返不一致 -> %d/%d/%d/%d/%d" % [pb.src, pb.kind, pb.val, pb.dur_ms, pb.remain_ms])
		quit(1)
		return
	for code in [37, 38, 39]: # 三种拒用都要有人话，否则客户端只弹"错误 38"
		if String(UID.ERRORS.get(code, "")) == "":
			print("SMOKE FAIL p14: err%d 无客户端文案（改过 errors 表没跑 uidata2gd.mjs？）" % code)
			quit(1)
			return
	# 本地表要认得这几件：不认得=右键分支与文案都走不到（改表没转表在这里当场红）
	if not ItemsData.is_heal(7101) or not ItemsData.is_heal(7301):
		print("SMOKE FAIL p14: items_data.gd 不认消耗品（跑 items2gd.mjs）")
		quit(1)
		return
	if ItemsData.use_cd(7101) != int(ItemsData.BUFF.potion_cd_ms):
		print("SMOKE FAIL p14: 本地冷却 %d != [buff].potion_cd_ms %d" % [
			ItemsData.use_cd(7101), int(ItemsData.BUFF.potion_cd_ms)])
		quit(1)
		return
	if ItemsData.buff_kind_name(1) != "攻击" or not ItemsData.usable_text(7301).contains("攻击 +12"):
		print("SMOKE FAIL p14: 增益名/效果文案不对 kind=%s text=%s" % [
			ItemsData.buff_kind_name(1), ItemsData.usable_text(7301)])
		quit(1)
		return
	_p14_gm("heal") # 先满血：后面"掉血→涨回来"这条曲线才有干净的起点


func _tick14(now: int) -> void:
	if now - p14_moved_ms > 20000:
		print("SMOKE FAIL p14: stage=%d hp=%d/%d/%d slot=%d qty=%d note=%s buff=%s end=%s atk=%d→%d 现%d err=%d 背包动%d" % [
			p14_stage, p14_hp_full, p14_hp_low, p14_hp_back, p14_slot, p14_qty, p14_use_note,
			p14_buff, p14_end, p14_atk0, p14_atk1, last_atk, p14_err, p14_blk])
		quit(1)
		return
	match p14_stage:
		0: # 满血基线（self_update 到端才算进场就绪）
			if p14_hp_full > 0:
				p14_stage = 1
				p14_moved_ms = now
				_p14_gm("hurt 20")
			elif now - p14_retry_ms > 1500:
				p14_retry_ms = now
				_p14_gm("heal")
		1: # 伤口到位→发药：不靠怪砍，血线必须可复现
			if p14_hp_low > 0 and p14_hp_low < p14_hp_full:
				p14_stage = 2
				p14_moved_ms = now
				_p14_gm("give potion_hp_s 0 2")
		2: # 落包才敢 use：use 的参数是背包格号，格号只由 bag_delta 说
			if p14_slot != 0:
				p14_stage = 3
				p14_moved_ms = now
				_p14_use(p14_slot)
		3: # 喝药三样一起到：血涨（只随 0x1085）+ 出声 + 扣数（2→1）
			if p14_hp_back > p14_hp_low and p14_use_note != "" and p14_qty == 1:
				p14_used = true
				p14_stage = 4
				p14_moved_ms = now
				p14_watch = true # 从这里起的 7101 增量都算"被拒却动了包"
				p14_err = 0
				_p14_use(p14_slot) # 同一时间窗再点一次：必须挡，且不能吞第二瓶
		4: # err38 说人话（文案里带"冷却"才算解释清楚）
			if p14_err == 38:
				# 帧里的话是服务端现算的（"刚喝过，缓 1.2 秒"带剩余秒数），静态释义在客户端文案表：
				# 两处都要——只有码没有话=看不懂，只有话没有码=面板不知道该闪哪条
				if not p14_msg.contains("刚喝过"):
					print("SMOKE FAIL p14: err38 回执不成人话 -> " + p14_msg)
					quit(1)
					return
				if not String(UID.ERRORS.get(38, "")).contains("冷却"):
					print("SMOKE FAIL p14: err38 客户端释义缺\"冷却\" -> " + String(UID.ERRORS.get(38, "")))
					quit(1)
					return
				if p14_blk != 0:
					print("SMOKE FAIL p14: 被冷却挡下仍动了背包 %d 次" % p14_blk)
					quit(1)
					return
				p14_stage = 5
				p14_moved_ms = now
			elif p14_blk != 0:
				print("SMOKE FAIL p14: 连点没被挡（第二瓶被吞了 %d 次增量）" % p14_blk)
				quit(1)
				return
		5: # 等公共冷却过完再上增益剂：否则这条会被上一瓶顺带挡掉，测不到增益本身
			if now - p14_moved_ms < 1600:
				pass
			elif p14_blk != 0:
				print("SMOKE FAIL p14: 冷却窗内多出了 %d 条背包增量（拒用必须不吞货）" % p14_blk)
				quit(1)
				return
			else:
				p14_watch = false
				p14_atk0 = last_atk # 基线在"给"之前取，之后任何面板变化都只可能是增益
				p14_stage = 6
				p14_moved_ms = now
				_p14_gm("give elixir_atk 0 1")
		6: # 药剂落包→喝，等 0x108f 与面板同拍上来
			if p14_eslot != 0:
				p14_stage = 7
				p14_moved_ms = now
				_p14_use(p14_eslot)
		7: # 上栈：帧到端 + 面板真涨（只写数组不改 recalc 在这里就会红）
			if p14_bufcnt > 0 and not p14_buff.is_empty() and p14_atk1 > p14_atk0:
				if int(p14_buff.get("src", 0)) != 7301 or int(p14_buff.get("kind", 0)) != 1:
					print("SMOKE FAIL p14: 增益帧来源/类型不对 %s" % p14_buff)
					quit(1)
					return
				p14_stage = 8
				p14_moved_ms = now
				_p14_gm("buff expire") # 只把 untilMs 挪到过去，收尾仍由服务端 buffTick 产生
		8: # 到期：服务端推 remain=0 + 面板回基线 + 出声（客户端不自数到期，判定权在服务端）
			if p14_end and last_atk == p14_atk0 and p14_end_note != "":
				print("SMOKE PASS14: 消耗品与增益 ok（曲线 %d→%d→%d + 拒用出声 err%d 不动包 + 0x108f 上栈 %s 面板 %d→%d + 到期回 %d）" % [
					p14_hp_full, p14_hp_low, p14_hp_back, p14_err, p14_buff, p14_atk0, p14_atk1, last_atk])
				_start15(now)
				return
			if p14_end and now - p14_moved_ms > 2500:
				# 尾帧（0x108f remain=0）与面板回落（0x8001）是服务端 buffTick 同一 tick 连发的两帧，
				# 拆到两次 TCP 读时客户端会先看见尾帧——留一个读包窗口再判红，别把网络抖动记成数值回归。
				print("SMOKE FAIL p14: 到期收了尾但攻击没回落 %d（基线 %d）" % [last_atk, p14_atk0])
				quit(1)
				return

# ---------- 阶段15（P6 B6-5）：翅膀合成 + 翼级属性 ----------
# 裁决（概率、吞件顺序、赛季锁）在 Go 端钉死：world/wing.go、world/b6_mix_test.go、
# 跨语言对账 dataspec/wing_test.go。这一段只判"端上看得见的四件事"：
#   1. 羽翼匠给的是 mode=5，wing_mask 非空且是**连续前缀**（第 2 代开了第 1 代必开——赛季门的结构不变量）；
#   2. 未开放的代数直接拒单，且 err18 说人话（客户端还得有静态释义）；
#   3. 真合一次：服务端回显的成功率 == 客户端表算出来的那个数（两端同源才叫没骗人），
#      账单成句，宝石/羽毛按格扣走（成功失败都扣，这是 [[wing]] 的 on_fail 语义）；
#   4. 衡光翼穿上身后 0x8001 的 absorb 真有值、攻击下限整涨 attack_base（表→注入→recalc→帧→解码整条链）。
func _p15_gm(cmd: String) -> void:
	var g := M.GmCmd.new()
	g.cmd = cmd
	_send(a, M.MSG_GM_CMD, g.encode_body())


func _p15_count(item_id: int) -> int:
	var n := 0
	for k in p15_bag.keys():
		var c: Dictionary = p15_bag[k]
		if int(c.get("item", 0)) == item_id:
			n += maxi(0, int(c.get("qty", 0)))
	return n


# 背包里满足这条谓词材料的最高强化格。服务端 mixPick 对 rate_plus 件就是取最高那格，
# 客户端复算同一个选择，才拿得去核 rate——不一致时下面直接红，而不是换个率悄悄通过。
func _p15_key_cell(mt: Dictionary) -> int:
	var lo := int(mt.get("need_slot", 0))
	if lo <= 0:
		return 0
	var hi := int(mt.get("need_hi", lo))
	var np := int(mt.get("need_plus", 0))
	var best := 0
	var best_plus := -1
	for k in p15_bag.keys():
		var c: Dictionary = p15_bag[k]
		var it: Dictionary = ItemsData.ITEMS.get(int(c.get("item", 0)), {})
		var sl := int(it.get("slot", 0))
		if sl < lo or sl > hi:
			continue
		var ic := int(it.get("cls", 0))
		if int(mt.get("need_cls", 0)) > 0 and ic != 0 and ic != 1: # A 是战士（_char_enter 里 class_=1）
			continue
		if int(c.get("plus", 0)) < np:
			continue
		if int(c.get("plus", 0)) > best_plus:
			best_plus = int(c.get("plus", 0))
			best = int(k)
	return best


func _p15_mix(gen: int, key_slot: int) -> void:
	var mo := M.MixOp.new()
	mo.npc_eid = p15_npc
	mo.gen = gen
	mo.key_slot = key_slot
	_send(a, M.MSG_MIX_OP, mo.encode_body())


func _start15(now: int) -> void:
	phase = 15
	p15_stage = 0
	p15_npc = 0
	p15_menu = {}
	p15_err = 0
	p15_lock = 0
	p15_msg = ""
	p15_mix = {}
	p15_bag = {}
	p15_gem0 = -1
	p15_gem1 = -1
	p15_fta0 = -1
	p15_fta1 = -1
	p15_wing_bag = false
	p15_rate = -1
	p15_wing_cell = 0
	p15_atk0 = -1
	p15_atk1 = -1
	p15_absorb = -1
	p15_moved_ms = now
	p15_retry_ms = now
	if M.MSG_MIX_OP != 0x2005 or M.MSG_MIX_RESULT != 0x2085:
		print("SMOKE FAIL p15: 合成协议常量漂移 -> op=%x result=%x" % [M.MSG_MIX_OP, M.MSG_MIX_RESULT])
		quit(1)
		return
	var probe := M.MixOp.new()
	probe.npc_eid = 0x55667788
	probe.gen = 3
	probe.key_slot = 12
	var pb := M.MixOp.decode(probe.encode_body())
	if pb.npc_eid != 0x55667788 or pb.gen != 3 or pb.key_slot != 12:
		print("SMOKE FAIL p15: MixOp 往返不一致 -> %08x/%d/%d" % [pb.npc_eid, pb.gen, pb.key_slot])
		quit(1)
		return
	if ItemsData.WINGS.is_empty():
		print("SMOKE FAIL p15: items_data.gd 没有 WINGS（表改了没跑 items2gd.mjs？）")
		quit(1)
		return
	if ItemsData.wing_by_gen(1).is_empty() or ItemsData.wing_by_gen(3).is_empty():
		print("SMOKE FAIL p15: 客户端翅膀表缺 1/3 代（跑 items2gd.mjs）")
		quit(1)
		return
	if int(ItemsData.WING_META.get("attack_base", 0)) <= 0 or int(ItemsData.WING_META.get("defense_base", 0)) <= 0:
		print("SMOKE FAIL p15: WING_META 没有属性帧（面板与 recalc 都靠它）")
		quit(1)
		return
	for code in [11, 18, 19, 40, 41]:
		if String(UID.ERRORS.get(code, "")) == "":
			print("SMOKE FAIL p15: err%d 无客户端释义（跑 uidata2gd.mjs）" % code)
			quit(1)
			return
	_p15_gm("goto elfwood") # 织翼师在风语林 125,128；出生点 128,128 正好在 npcGuard 的 3.5 格内


func _tick15(now: int) -> void:
	if now - p15_moved_ms > 30000:
		print("SMOKE FAIL p15: stage=%d npc=%08x menu=%s err=%d msg=%s mix=%s 料%d/%d→%d/%d 翼格=%d 吸收=%d 攻%d→%d" % [
			p15_stage, p15_npc, p15_menu, p15_err, p15_msg, p15_mix,
			p15_gem0, p15_fta0, _p15_count(5004), _p15_count(5006), p15_wing_cell, p15_absorb,
			p15_atk0, p15_atk1])
		quit(1)
		return
	var w1: Dictionary = ItemsData.wing_by_gen(1)
	var mats: Array = w1.get("mats", [])
	var keyIdx := 0
	for i in mats.size():
		if int(mats[i].get("rate_plus", 0)) > 0:
			keyIdx = i
			break
	match p15_stage:
		0: # 等 goto 后视野里的羽翼匠（合成吞件，eid 只能来自真帧）
			if p15_npc != 0:
				p15_stage = 1
				p15_moved_ms = now
				var nt := M.NpcTalk.new()
				nt.eid = p15_npc
				_send(a, M.MSG_NPC_TALK, nt.encode_body())
			elif now - p15_retry_ms > 1500:
				p15_retry_ms = now
				_p15_gm("goto elfwood")
		1: # 菜单：mode=5 + wing_mask 连续前缀，再拿"未开放的下一代"去撞赛季门
			if p15_menu.is_empty():
				if now - p15_retry_ms > 1500:
					p15_retry_ms = now
					var nt2 := M.NpcTalk.new()
					nt2.eid = p15_npc
					_send(a, M.MSG_NPC_TALK, nt2.encode_body())
			elif int(p15_menu["mode"]) != 5:
				print("SMOKE FAIL p15: 羽翼匠回了 mode=%s（应为 5）" % p15_menu)
				quit(1)
				return
			else:
				var mask := int(p15_menu["mask"])
				if mask & 1 == 0:
					print("SMOKE FAIL p15: wing_mask=%d 连 1 代都没开（config.season 或 [[wing]].season 写歪了）" % mask)
					quit(1)
					return
				if (mask + 1) & mask != 0: # 1/3/7 才是连续前缀：开第 n 代必须先开第 n-1 代
					print("SMOKE FAIL p15: wing_mask=%d 不是连续前缀（赛季门漏了递推）" % mask)
					quit(1)
					return
				var next := 0
				for w in ItemsData.WINGS:
					var gen := int(w.get("gen", 0))
					if gen >= 1 and gen <= 8 and (mask & (1 << (gen - 1))) == 0:
						next = gen
						break
				if next == 0:
					print("SMOKE PASS15: 翅膀线 ok（mode=5 mask=%d；本赛季 %d 代全开，赛季锁例跳过）" % [
						mask, int(p15_menu["count"])])
					finished = true
					quit(0)
					return
				p15_stage = 2
				p15_moved_ms = now
				_p15_mix(next, 0) # 合未开放的代：必须被拒，而且不能先吞料
		2: # err18 出声 + 说人话 + 材料一格没少（"先拦后吞"的现场版）
			if p15_err == 18:
				if not p15_msg.contains("赛季"):
					print("SMOKE FAIL p15: err18 回执不成人话 -> " + p15_msg)
					quit(1)
					return
				if _p15_count(5004) != 0 or _p15_count(5006) != 0:
					print("SMOKE FAIL p15: 赛季锁拒单却已吞料（先拦后吞写丢了）")
					quit(1)
					return
				p15_lock = p15_err
				p15_stage = 3
				p15_moved_ms = now
				for cmd in ["gold 100000", "give gem_harmony 0 2", "give falcon_feather 0 3", "give war_sword_t1 9"]:
					_p15_gm(cmd)
			elif p15_err != 0:
				print("SMOKE FAIL p15: 未开放代数没吃到赛季门，直接报错 code=%d msg=%s" % [p15_err, p15_msg])
				quit(1)
				return
		3: # 料齐才敢真合：和谐宝石 1 + 隼羽 2 + 一把达标的本职业武器（两边都按格数算）
			if _p15_count(5004) < 1 or _p15_count(5006) < 2:
				pass
			else:
				var kc := _p15_key_cell(mats[keyIdx])
				if kc == 0:
					if now - p15_retry_ms > 1500:
						p15_retry_ms = now
						_p15_gm("give war_sword_t1 9")
				else:
					p15_gem0 = _p15_count(5004)
					p15_fta0 = _p15_count(5006)
					p15_err = 0
					p15_stage = 4
					p15_moved_ms = now
					_p15_mix(1, kc)
		4: # 回执：率=表算值、账单成句、宝石-1/羽毛-2（成败都扣）；成功落翼，失败关键件仍是 +9
			if p15_mix.is_empty():
				if p15_err != 0:
					print("SMOKE FAIL p15: 材料齐了仍被拒 code=%d msg=%s" % [p15_err, p15_msg])
					quit(1)
					return
			else:
				var want := ItemsData.wing_rate(w1, 9) # 点名的是 +9 那格，率必须按它算
				p15_rate = int(p15_mix["rate"])
				if int(p15_mix["gen"]) != 1 or p15_rate != want:
					print("SMOKE FAIL p15: 回执 gen=%s rate=%d，客户端表算 %d（两端不同源）" % [
						p15_mix.get("gen"), p15_rate, want])
					quit(1)
					return
				if not String(p15_mix["text"]).contains("成功率 %d%%" % want):
					print("SMOKE FAIL p15: 账单没写成功率 -> " + String(p15_mix["text"]))
					quit(1)
					return
				p15_gem1 = _p15_count(5004)
				p15_fta1 = _p15_count(5006)
				if p15_gem1 != p15_gem0 - 1 or p15_fta1 != p15_fta0 - 2:
					print("SMOKE FAIL p15: 材料没按配方扣（和谐 %d→%d 应-1，隼羽 %d→%d 应-2）" % [
						p15_gem0, p15_gem1, p15_fta0, p15_fta1])
					quit(1)
					return
				var ok := int(p15_mix["event"]) == 1
				if ok:
					if int(p15_mix["item"]) != 8101 or int(p15_mix["plus"]) != 0 or not p15_wing_bag:
						print("SMOKE FAIL p15: 成功却没落一只新翼 item=%s plus=%s 落包=%s" % [
							p15_mix.get("item"), p15_mix.get("plus"), p15_wing_bag])
						quit(1)
						return
				elif int(p15_mix["item"]) != 0 or int(p15_mix["plus"]) != 9:
					# 契约：失败不报到手件（item_id=0）；plus 回显"最该被看见的那件"=保全的 +9 关键件
					print("SMOKE FAIL p15: 失败回执不对 item=%s plus=%s（应 0 / 9）" % [
						p15_mix.get("item"), p15_mix.get("plus")])
					quit(1)
					return
				p15_stage = 5
				p15_moved_ms = now
				p15_retry_ms = now
				for cmd in ["level 200", "give wing_balance 0 1"]: # 衡光翼要 180 级（wear_level 注入到件上）
					_p15_gm(cmd)
		5: # 等级帧落定后现取攻击基线（升级本身也涨攻，基线取早了会把升级算到翅膀头上）
			if now - p15_retry_ms >= 1200:
				p15_atk0 = last_atk
				p15_stage = 6
				p15_moved_ms = now
				_p15_gm("wear wing_balance")
		6: # 穿上翼：zone1/slot7 有货 + absorb=表算值 + 攻击下限整涨 attack_base
			var wantAbs := ItemsData.wing_absorb(ItemsData.wing_by_gen(3), 0)
			if p15_absorb > 0 and p15_absorb != wantAbs:
				print("SMOKE FAIL p15: absorb=%d，表算 %d（注入或 recalc 漂了）" % [p15_absorb, wantAbs])
				quit(1)
				return
			if (p15_wing_cell == 8103 and p15_absorb == wantAbs and p15_atk0 > 0
					and p15_atk1 >= p15_atk0 + int(ItemsData.WING_META.get("attack_base", 0))):
				print("SMOKE PASS15: 翅膀线 ok（mode=5 mask=%s 赛季锁 err%d → 1 代合成 rate=%d 扣料 %d→%d/%d→%d %s → 衡光翼穿上 absorb=%d 攻 %d→%d）" % [
					str(p15_menu), p15_lock, p15_rate, p15_gem0, p15_gem1, p15_fta0, p15_fta1,
					"成功落翼" if int(p15_mix.get("event", 0)) == 1 else "失败保 +9 武器",
					p15_absorb, p15_atk0, p15_atk1])
				_start16() # B6-6 布点带与世界 Boss 结算在协议面的可见性（见 _tick16）
				return


# ---------- 阶段16（B6-6 刷怪与怪量） ----------

func _start16() -> void:
	phase = 16
	p16_stage = 0
	p16_wb = 0
	p16_wbd = -1
	p16_near = 0
	p16_mobkinds = {}
	p16_spawn = 0
	p16_drops = 0
	p16_notice = ""
	p16_exp0 = -1
	p16_exp1 = -1
	p16_ax = -1
	p16_ay = -1
	p16_moved_ms = Time.get_ticks_msec()
	var g := M.GmCmd.new()
	g.cmd = "goto frostvalley"
	_send(a, M.MSG_GM_CMD, g.encode_body())


func _tick16(now: int) -> void:
	if now - p16_moved_ms > 30000:
		print("SMOKE FAIL p16 timeout: stage=%d wb=%08x near=%d kinds=%d spawn=%d drops=%d notice=%s" % [
			p16_stage, p16_wb, p16_near, p16_mobkinds.size(), p16_spawn, p16_drops, p16_notice])
		quit(1)
		return
	match p16_stage:
		0: # 落点稳了先查"新号不被围"：视野里有怪可以（band 从 10 格起），6 格内不行（safe_radius=8）
			if now - p16_moved_ms < 4000:
				return
			if p16_ax < 0:
				print("SMOKE FAIL p16: 跳 frostvalley 后没收到 entity_self，落点无从对齐")
				quit(1)
				return
			if p16_near > 0:
				print("SMOKE FAIL p16: 出生点 6 格内有 %d 只怪——band_min 没挡到落点（判据\"新号不被围\"）" % p16_near)
				quit(1)
				return
			if p16_wb != 0:
				print("SMOKE FAIL p16: 世界 Boss 在出生点就撞见（band_min=84 没生效，2h 社交事件变成门口偶遇）")
				quit(1)
				return
			print("P16a 出生圈 ok：6 格内 0 怪 / 视野内物种 %d（安全圈 8 格 + 布点带从 10 格起，AOI 只 15 格，看不见是设计）" % p16_mobkinds.size())
			p16_stage = 1
			p16_moved_ms = now
			_p15_gm("boss") # 把世界 Boss 拉到脚边（不在场会回 err11 而不是这条 entity_add）
		1: # 世界 Boss 真在场：entity_add(3006) 到得了客户端
			if now - p16_moved_ms < 1200:
				return
			if p16_wb == 0:
				print("SMOKE FAIL p16: GM boss 后没见 model=3006 的 entity_add（frostvalley 没刷出世界 Boss）")
				quit(1)
				return
			if p16_wbd > 20:
				print("SMOKE FAIL p16: 世界 Boss 拉近后还在 %d 格外（quant 单位，应 ≤5 格）" % p16_wbd)
				quit(1)
				return
			print("P16b 世界 Boss 在场 ok：eid=%08x 拉近到 %d(quant) 内" % [p16_wb, p16_wbd])
			p16_stage = 2
			p16_moved_ms = now
			_p15_gm("heal") # 经验基线帧：settleWorldBoss 只发一条 SelfUpdate，不先钉基线就会把它当成"起点"而不是"增量"
		2: # 基线帧到手再补刀（同一连接上的 GM 帧按序处理，顺序即因果）
			if now - p16_moved_ms < 600:
				return
			if p16_exp0 < 0:
				print("SMOKE FAIL p16: heal 之后没收到经验基线帧（exp=%d）" % p16_exp0)
				quit(1)
				return
			p16_stage = 3
			p16_moved_ms = now
			_p15_gm("killnearest") # 脚边这只就是最近的怪，补刀走 settleWorldBoss 而不是普通怪那条
		3: # 结算三件：全服公告、盒掉地上、经验只涨
			if p16_notice == "" or p16_drops == 0 or p16_exp1 < 0:
				if now - p16_moved_ms > 12000:
					print("SMOKE FAIL p16: 世界 Boss 结算不全 notice=%s drops=%d exp=%d/%d" % [
						p16_notice, p16_drops, p16_exp0, p16_exp1])
					quit(1)
					return
				return
			print("P16c 结算 ok：公告 + 盒 %d 件 + 经验 %d→%d" % [p16_drops, p16_exp0, p16_exp1])
			p16_stage = 4
			p16_moved_ms = now
			_p15_gm("spawnmob") # 图上有常驻怪的最直接证明：拉一只到脚边（空图=这条帧不会来）
		4: # 布点带在协议面的最后一块证据：本图确实撒了怪
			if p16_spawn > 0:
				var ok16 := "SMOKE PASS16: 刷怪与怪量 ok（frostvalley 出生圈 0 怪 / 世界 Boss 3006 eid=%08x 经布点在场且拉近 %d 格内 / 击杀公告 + 盒 %d 件 + 经验 %d→%d / 常驻怪入视野 %d 只 %d 物种）" % [
					p16_wb, p16_wbd, p16_drops, p16_exp0, p16_exp1, p16_spawn, p16_mobkinds.size()]
				print(ok16)
				print("  公告: " + p16_notice)
				if p17_port > 0:
					_p17_start(now)
					return
				print("SMOKE SKIP p17: 未带 --tls-port=（C0-1 TLS 锚没跑；部署了 -tls-listen 就要跑，"
					+ "否则这条线等于没有回归保护）")
				if not _p18_run():
					return
				if not _p19_run():
					return
				if not _p20_run():
					return
				if not _p21_run(): # C1-4d 纸娃娃命中表（纯逻辑，不占网络）
					return
				finished = true
				quit(0)
				return
			if now - p16_moved_ms > 6000:
				print("SMOKE FAIL p16: GM spawnmob 后没有任何怪物体（本图常驻怪为 0？）")
				quit(1)
