# net/session.gd — TCP 会话：连接、握手、帧分发（CONNECTED→AUTH→IN_WORLD 镜像服务端状态机）
class_name NetSession
extends Node

signal welcomed(session_id: int, digest: String, srv_build: String)
signal entered(map_id: int, tick: int)
signal map_info(info: Dictionary)
signal char_info(info: Dictionary)
signal entity_self(eid: int, x: int, y: int)
signal entity_added(info: Dictionary)
signal entity_synced(eid: int, x: int, y: int, dir: int)
signal entity_deleted(eid: int)
signal damage_event(info: Dictionary)
signal self_update(info: Dictionary)
signal death_notice(eid: int, killer: int)
signal mob_hp(eid: int, hp: int, max_hp: int)
signal bag_delta(info: Dictionary)
signal ponged(t: int, srv_tick: int)
signal server_error(code: int, msg: String)
signal npc_menu(info: Dictionary)        # {npc_eid, mode, count}，随后逐个 shop_entry
signal shop_entry(info: Dictionary)      # {item_id, price}
signal enhance_result(info: Dictionary)  # {bag_slot, new_plus, event} 1成功2降级3未变
signal repair_result(info: Dictionary)   # P6 B6-3 {count, gold, restored} 铁匠修理回执（真实扣款）
signal mix_result(info: Dictionary)      # P6 B6-5 {gen, event, item_id, plus, rate, text} 翅膀合成回执
signal job_dialog(info: Dictionary)      # P2 {stage,state,count,goal,text}
signal chat_pack(info: Dictionary)       # P3 {channel, src_eid, src_name, text}
signal party_state(info: Dictionary)     # P3 {event, leader, size, name, text}
signal party_member(info: Dictionary)    # P3 {name, level, hp, maxhp, cls, map_id, self}
signal projectile(info: Dictionary)      # P3 {src, dst, model, skill, flight_ms}
signal skill_area(info: Dictionary)      # P3 {src, skill, xq, yq, rq, kind} 1/4 格量化
signal equip_sync(eid: int, equip: String) # P4 外观同步：槽1..6 items.id 逗号串
signal map_struct(info: Dictionary)      # P5 建筑外观 {id,kind,key,x,y,w,h,height,flags}
signal pk_state(eid: int, red: int, pk: int) # P6 B6 红名状态变更（1=红名 0=洗白）
signal skill_cd(slot: int, cd_ms: int, remain_ms: int) # P6 B6-2 逐技能冷却（只发给自己）
signal buff_sync(src: int, kind: int, val: int, dur_ms: int, remain_ms: int) # P6 B6-4 增益（同 src 覆盖，remain=0 即到期）
signal map_cells(info: Dictionary)       # P5 逐格阻挡 run {y,x,run,kind}（可走性权威）
signal auth_ok(info: Dictionary)         # P6 B1 {name, token, token_ver, is_new}
signal auth_ready(mode: int)             # P6 B1 welcome.auth_mode（0=开发放行 1=账号表）
signal auth_note(text: String)           # P6 B1 口令本机生成时的一次性提示（含明文，勿入日志）
signal kicked(reason: int, text: String) # P6 B1 1=顶号 2=维护 3=封禁
signal notice(style: int, secs: int, text: String) # P6 B4 1=toast 2=横幅 3=弹窗 4=维护倒计时
signal quest_synced(q: Dictionary) # C2-2 任务链同步（id/type/prog/need/title/text/done）
signal update_needed(reason: int, url: String, detail: String) # P6 B5 1=proto 2=digest 3=asset 4=服务端指定
signal account_state(kind: int, token: String, ver: int, text: String) # P6 C0-5 1=改密成功 2=已注销
signal auth_failed(code: int, text: String) # P6 C0-5 进场前的认证失败（27 无此账号 / 28 口令错）→ 登录面板
signal status(text: String)
signal disconnected
signal reconnect_state(try_n: int, next_in: float, down_s: float) # P6 C1-2 断线横幅：第几次 / 几秒后再试 / 已断多久
signal reconnect_gave_up(try_n: int, down_s: float) # P6 C1-2 封顶停手：横幅要给人话和出口，不是继续转圈

const M := preload("res://gen/messages_gen.gd")
const BI := preload("res://gen/build_info.gd")
const TOKEN_PATH := "user://reliquia_token.json"

var srv_build := "" # P6 B0：welcome.build_ver（F6 系统屏显示，旧包排查）
var srv_asset := "" # P6 B5：welcome.asset_ver（空=服务端未声明资源版本）
var srv_addr := "" # P6 C0-2：welcome.srv_addr（服务器公告的对外地址）。只显示，不改连接目标：
                   # 内网机器可能解析不了公网域名，"服务器说连这个"≠"我能连这个"
var update_block := "" # P6 B5：非空 = 版本不符的文案，进场一律拦住（别让玩家在错数值上练级）
# P6 C0-4：welcome.update_url / 0x8005.manifest_url（更新指引地址）。服务端 -update-url 给的是
# "去哪儿拿新包"，我们据此推 manifest.json 的址（UpdateCheck.manifest_url 三种写法都吃）。
var update_url := ""


# 版本比对（纯函数：net_smoke 直接喂假值验分支，不用起两个包）。
# 口径：任一侧为空即跳过——开发包（build_info 未烘焙）和老端不能被自己锁死。
static func version_block(cli_digest: String, srv_digest: String, cli_asset: String, srv_asset: String) -> String:
	var c := cli_digest.strip_edges().to_lower()
	var s := srv_digest.strip_edges().to_lower()
	if c != "" and s != "" and c != s:
		return "数值表版本不符（服务器 %s / 客户端 %s），请更新客户端" % [s, c]
	var ca := cli_asset.strip_edges()
	var sa := srv_asset.strip_edges()
	if ca != "" and sa != "" and ca != sa:
		return "资源包版本不符（服务器 %s / 客户端 %s），请更新客户端" % [sa, ca]
	return ""

var tcp := StreamPeerTCP.new()
var stream := FrameStream.new()
var host := "127.0.0.1"
var port := 7777
# P6 C0-1 传输安全：TLS 叠在 tcp 之上（Godot 4.4 的 TLS 不在 StreamPeerTCP 上，
# 是独立类 StreamPeerTLS + TLSOptions；4.0 时代那种 connect_to_host(host, port, true)
# 已经不存在，别照老笔记写）。默认关：本机开发与冒烟仍走明文，固件轨本来就是 HMAC。
var use_tls := false
var tls_ca_path := "" # 钉扎的 CA（PEM）。空 = 用引擎内置信任库（正式域名证书）
var tls_insecure := false # 自签开发链：client_unsafe，只保证加密、不保证对方是谁
var tls_sni := "" # 按证书里的名字校验（连 IP/走反代时用），空 = 用 connect_to_stream 的 host
var tls := StreamPeerTLS.new()
var tls_state := "" # "" / handshake / ok / unsafe / mismatch / error: …（改值只走 set_tls_state）
var _tls_started := false # 本轮连接是否已发起握手（每帧都调 connect_to_stream 会把引擎刷爆）
var _tls_fails := 0 # 连续握手失败次数：4.4 分不清"不受信"和"主机名不符"（实测都是 -0x2700），靠连败停手
var cred := "pc"
var platform := 0
var tier := 0
var connected_once := false
var skills := 0 # P1：char_info 技能位图（bit i=槽 i+1），客户端置灰未学技能
var _seq := 0
# P6 B1 账号模式：welcome.auth_mode=1 时先 login/register，拿到 auth_ok 才 char_enter。
# 口令来源：--pass > 本机持久化 > 首次随机生成（B7 登录屏取代这套命令行方案）。
var auth_pass := ""
var auth_mode := 0
var force_register := false # P6 C1-1 登录屏：玩家勾了"新建账号"，welcome 后直接发 register（见 _enter_world）
var _auth_wait := 0 # 0=无 1=等 login 结果 2=等 register 结果
# P6 B2：登录自愈也要有闸门。原先 err28 每次都立刻重发 login，口令真不一致时
# 就是每 RTT 一条（实测 4/s、服务端日志 30s 刷 162 行）且永不停手。
# 现口径：token 失效→退口令（1 次）；仍失败→断线交给重连退避，本机连续失败封顶 3 次。
var _auth_fail := 0
var _auth_by_token := false
# P6 C0-5：改口令是异步回执（account_state kind=1 才算数）。先把新口令暂存在这儿，
# 回执到了再落盘——失败的回执不该把本机凭证改成一个服务端不认的口令。
var _pending_new_pass := ""
# P2 自动重连：断线 1→2→4→8→16s 退避，重连后 hello(token) + 自动 char_enter
var auto_reconnect := true
var char_name := ""
var char_class := 0
var _recon_at := -1.0
var _recon_delay := 1.0
# P6 C1-2 断线横幅要回答的三个问题：第几次了、断了多久、还要不要试下去。
# 封顶线是"人在等服务器回来"和"人在猜是不是自己坏了"的分界：服务器重启通常 10s 内完事，
# 退避到 16s 再撞 8 次就是 2 分钟——到点继续转圈只会让人去重启电脑，所以停手并给出口。
var recon_try := 0
var recon_down := 0.0
var recon_gave_up := false
var _down := false # 只在"确实断过"这段窗口计时，首连（还没上去过）不算断线
var _conn_tried := false # 真的发起过 connect 才允许判"连不上"（否则启动第一帧的 STATUS_NONE 会误报）
var _conn_failed := false # 这一轮首连已报过一次，别每帧刷
var _conn_pending := false # 这一次 connect 还悬着：只有它才允许判"连不上"，掉线后停在 NONE 不算连接失败
var _none_frames := 0 # 连续读到 NONE/ERROR 的帧数：刚 new 的 socket 也会是 NONE，不数帧就会误报"端口不通"
var _conn_wait := 0.0 # 本轮 connect 已经等了多久（CONNECTING 不报错时靠它封顶）
const CONN_TIMEOUT := 12.0
var conn_timeout := CONN_TIMEOUT # 做成实例值：取证要跑到"放弃"那一屏，12s×N 轮太慢（--conn-timeout=）
var ever_up := false # 这条链路曾经进到过世界：横幅用它区分"掉线"和"根本没连上"
const RECON_MAX_TRY := 8
const RECON_MAX_DOWN := 150.0
# 上面两个封顶做成"常量 + 实例值"：判据要能在取证里跑到"放弃"那一屏，
# 而真等 2 分钟不现实。生产路径没人改这两个值，只有 --recon-cap 会。
var recon_max_try := RECON_MAX_TRY
var recon_max_down := RECON_MAX_DOWN


func connect_server(p_host: String, p_port: int) -> void:
	host = p_host
	port = p_port
	update_block = "" # P6 B5：手动重连=换服/换包重试的意图，闸门按这次握手结果重新判
	auto_reconnect = true
	# 这是一次**新的连接意图**（首次进服 / 玩家按了重试 / 换服），断线计数从这儿清零。
	recon_try = 0
	recon_down = 0.0
	recon_gave_up = false
	_down = false
	_recon_delay = 1.0
	_conn_tried = true
	_conn_failed = false
	_conn_pending = true
	_conn_wait = 0.0
	_none_frames = 0
	_tls_fails = 0 # 手动点"重连"就是把 TLS 连败封顶也清掉（换证书/换参数后要有新机会）
	_reset_link()
	status.emit("连接 %s:%d%s…" % [host, port, "（TLS）" if use_tls else ""])
	var err := tcp.connect_to_host(host, port)
	if err != OK:
		_conn_pending = false # 当场就被拒（没有 socket 悬着）：别再让 12s 那道口事后误报一次"没回应"
		status.emit("连接失败 %s" % error_string(err))
		_schedule_reconnect()


# F6「断开并立即重连」。为什么单独一个函数：原先按钮直接写 session.tcp.close()，
# 而 Godot 4 的 StreamPeerTCP 没有 close()（叫 disconnect_from_host）——一点就 SCRIPT ERROR，
# 而"手动重连"恰恰是换机部署时玩家最可能按的那颗。重连一律回到 connect_server，
# 让 TLS 层、连败封顶、闸门文案这些状态一起重置，别只换个 socket。
func reconnect_now() -> void:
	tcp.disconnect_from_host()
	if use_tls:
		tls.disconnect_from_stream()
	connect_server(host, port)


# P6 C1-2 取证：主动掐一次链路（等价于拔网线），让"断线横幅 + 退避 + 封顶停手"在 CI 里可复现，
# 而不是只能靠我手工杀服务端再截屏。生产路径不调它。
func debug_drop() -> void:
	if use_tls:
		tls.disconnect_from_stream()
	tcp.disconnect_from_host()


# ---------- P6 C0-1 TLS ----------

# 下行读写走哪一个 peer：开了 TLS 就用 TLS 层（握手没完时它自己返回 0 字节）。
func _peer() -> StreamPeer:
	return tls if use_tls else tcp


func _link_up() -> bool:
	if not use_tls:
		return tcp.get_status() == StreamPeerTCP.STATUS_CONNECTED
	return tls.get_status() == StreamPeerTLS.STATUS_CONNECTED


# 断线/重连时把 TLS 层整个换掉：StreamPeerTLS 复用一次失败的握手会停在
# STATUS_ERROR 不动（TCP 重连成功但握手状态是脏的），表现为"永远连不上"。
func _reset_link() -> void:
	tls = StreamPeerTLS.new()
	_tls_started = false
	if tls_state != "" and not tls_state.begins_with("error:"):
		tls_state = ""


# 握手失败/被拒时把两层一起收干净。只关 TLS 层的话 tcp 仍是 STATUS_CONNECT，
# 客户端会卡在"握手中"，而且同一句错误每帧重复报。
# 关掉 TLS 层并交回重连节奏。give_up=连续失败封顶后不再重试（配置错靠重试治不好）。
func _close_tls_link(why: String = "", give_up: bool = false) -> void:
	_tls_started = false
	tls.disconnect_from_stream()
	tcp.disconnect_from_host()
	var was := connected_once
	connected_once = false
	_auth_wait = 0
	if give_up:
		auto_reconnect = false
	if was or give_up:
		disconnected.emit()
	# 原因放在 disconnected 之后：让 main.gd 那句"自动重连中"（它只在没有更好解释时说）
	# 压在下面这句可操作的文案上，而不是反过来盖住它。
	if not give_up:
		_schedule_reconnect()
	if why != "":
		status.emit(why)


# TLS 握手失败统一走这里。为什么不是"停手等人"一句话：mbedTLS 在这条路径上把
# 「CA 不受信」和「主机名不符」都报成 -0x2700（实测），引擎层分不开，
# 所以只能：① 文案把两种原因和两个开关都给出来 ② 连败 3 次封顶，别拿 16s 退避磨到天亮。
func _tls_handshake_failed(prefix: String) -> void:
	_tls_fails += 1
	tls_state = "error: %s" % prefix
	if _tls_fails >= 3:
		tls_state += "（连续 %d 次，已停止重连）" % _tls_fails
		_close_tls_link(tls_state + "　请核对 --tls-ca= 是否为服务器那份 ca.crt；用 IP 连再加 --tls-host=<证书里的名字>", true)
	else:
		_close_tls_link(tls_state + "　详见 F6；引擎日志里有具体原因")


# 握手选项。三种口径要分清楚，别在 F6 上混成一句"已加密"：
#   client(ca)         加密 + 验链 + 验主机名（正式部署/已钉 CA）
#   client(null)       加密 + 用引擎内置信任库验（公网域名证书走这条）
#   client_unsafe(...) 只加密，不校验对方身份（自签开发链；中间人仍然能冒充）
func _tls_options() -> TLSOptions:
	var ca: X509Certificate = null
	if tls_ca_path != "":
		ca = X509Certificate.new()
		var e := ca.load(tls_ca_path)
		if e != OK:
			tls_state = "error: CA 读取失败 %s（%s）" % [error_string(e), tls_ca_path]
			return null
	if tls_insecure:
		return TLSOptions.client_unsafe(ca)
	return TLSOptions.client(ca, tls_sni)


func _tls_state_text() -> String:
	match tls_state:
		"":
			# 明文不是"没配"，是"口令在网络层透明"——F6 上必须这么写，别用"未启用"糊过去
			return "明文（未加密）：本机开发/固件口可用，公网请连 TLS 口" if not use_tls else "等待 TCP"
		"handshake":
			return "握手中"
		"ok":
			return "已加密并校验证书"
		"unsafe":
			return "已加密，但未校验证书（tls_insecure）"
		"mismatch":
			return "证书主机名不符（可能被中间人，已停止重连）"
		_:
			return tls_state


# ---------- P2 自动重连 + P6 B1 token 免密 ----------

func _schedule_reconnect() -> void:
	if not auto_reconnect or char_name == "":
		return
	if not _down:
		_down = true # 断线计时从第一次排程起算；首连失败不算"掉线"
		recon_down = 0.0
	recon_try += 1
	if recon_try >= recon_max_try or recon_down > recon_max_down:
		# 停手要有声音：光把 auto_reconnect 关掉，玩家看到的是"横幅停在第 8 次然后什么都不发生"。
		auto_reconnect = false
		_recon_at = -1.0
		_down = false
		recon_gave_up = true
		status.emit("重连 %d 次未成功（已断 %.0fs），停止重试" % [recon_try, recon_down])
		reconnect_gave_up.emit(recon_try, recon_down)
		return
	_recon_at = _recon_delay
	_recon_delay = minf(_recon_delay * 2.0, 16.0)
	status.emit("%.0fs 后自动重连…" % _recon_at)
	reconnect_state.emit(recon_try, _recon_at, recon_down)


func _do_reconnect() -> void:
	tcp = StreamPeerTCP.new()
	_reset_link()
	stream = FrameStream.new()
	_seq = 0
	_auth_wait = 0
	_conn_tried = true
	_conn_failed = false # 这一轮失败要再报一次，否则横幅停在第一次
	_conn_pending = true
	_conn_wait = 0.0
	_none_frames = 0
	status.emit("重连中…")
	if tcp.connect_to_host(host, port) != OK:
		_schedule_reconnect()


# P6 B1：一台机多个角色/多个服共用同一个 json，键 = host:port:账号名。
# 值兼容两代格式：旧 "hex"（当 token）、新 {"token":…,"pass":…}。
func _auth_key() -> String:
	return "%s:%d:%s" % [host, port, cred.to_lower()]


func _load_auth() -> Dictionary:
	if not FileAccess.file_exists(TOKEN_PATH):
		return {}
	var f := FileAccess.open(TOKEN_PATH, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	return data if typeof(data) == TYPE_DICTIONARY else {}


# P6 C1-1 首屏判据：本机有没有存过"这个号在这台服上"的凭证（token 或口令）。
# 存过 = 老玩家，双击直接进（B1 免密登录的全部意义）；没存过 = 首跑，必须先看见登录屏。
func saved_identity(h: String, p: int, c: String) -> bool:
	var v = _load_auth().get("%s:%d:%s" % [h, p, c.to_lower()], {})
	if typeof(v) == TYPE_STRING:
		return v != "" # 旧格式：值就是 token 串
	if typeof(v) != TYPE_DICTIONARY:
		return false
	return String(v.get("token", "")) != "" or String(v.get("pass", "")) != ""


func _entry() -> Dictionary:
	var v = _load_auth().get(_auth_key(), {})
	if typeof(v) == TYPE_STRING:
		return {"token": v} # 旧版纯 token 串
	return v if typeof(v) == TYPE_DICTIONARY else {}


func _saved_token() -> String:
	return String(_entry().get("token", ""))


func _saved_pass() -> String:
	return String(_entry().get("pass", ""))


func _set_entry(patch: Dictionary) -> void:
	var all := _load_auth()
	var cur := _entry()
	for k in patch:
		cur[k] = patch[k]
	all[_auth_key()] = cur
	var f := FileAccess.open(TOKEN_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(all, "  "))


# P6：服务端 reject（err8）后清掉本机作废凭证，下一次自动重连按首连走。口令留着可复注。
func clear_token() -> void:
	var e := _entry()
	if not e.has("token"):
		return
	e.erase("token")
	_set_entry({"token": ""})


func _save_token(token: String) -> void:
	if token == "":
		return
	if _saved_token() == token:
		return
	_set_entry({"token": token})


# P6 B1：账号模式下本机首次见到的口令要持久化，否则重连换随机口令=新账号（丢档观感）。
func _ensure_pass() -> String:
	if auth_pass != "":
		_set_entry({"pass": auth_pass})
		return auth_pass
	auth_pass = _saved_pass()
	if auth_pass != "":
		return auth_pass
	var c := Crypto.new()
	auth_pass = c.generate_random_bytes(9).hex_encode() # 18 hex，满足 6~64 位规则
	_set_entry({"pass": auth_pass})
	auth_note.emit("本机已为账号 %s 生成登录口令：%s（存 %s，换设备需此口令找回）" % [cred, auth_pass, TOKEN_PATH])
	return auth_pass


func _reject_mismatch() -> void:
	# 主机名不符 = 我们宁可断也不连（连上可能就是假的服务器）。这里停掉自动重连并主动断开，
	# 横幅与"去 F6 看原因"由 main.gd 在 status/disconnected 信号里做。
	tls_state = "mismatch"
	auto_reconnect = false
	_tls_started = false
	tls.disconnect_from_stream()
	tcp.disconnect_from_host()
	connected_once = false
	_auth_wait = 0
	disconnected.emit()
	status.emit("证书校验不通过，已停止重连")


func _process(delta: float) -> void:
	if _down and auto_reconnect:
		recon_down += delta # 横幅上"已断 Xs"的 X 在这儿长出来（main.gd 每秒刷一次文案）。
		# 带上 auto_reconnect：那五条"停手"路径（版本闸门 / TLS 封顶 / 注销 / 顶号 / 主机名不符）
		# 都把自动重连关了，此时计时该**冻住**而不是继续涨——否则横幅会显示"已断 300s"却根本没在重连。
	if _conn_pending:
		_conn_wait += delta
		if _conn_wait > conn_timeout:
			# 实测坑：连一个"包被静默丢掉"的地址（写错的公网 IP、被防火墙挡的口），
			# Godot 的 peer 可以一直在 CONNECTING，既不报错也不超时——于是退避停在第 2 次、
			# 横幅永远挂着"1s 后再试"，比没有横幅更让人以为程序死了。这里自己掐表。
			_conn_pending = false
			_conn_wait = 0.0
			tcp.disconnect_from_host()
			_conn_failed = true
			disconnected.emit()
			status.emit("连不上 %s:%d（等了 %.0fs 没回应：地址不通或被防火墙挡了）" % [host, port, conn_timeout])
			_schedule_reconnect()
	if _recon_at >= 0.0:
		_recon_at -= delta
		if _recon_at < 0.0:
			_do_reconnect()
	tcp.poll()
	match tcp.get_status():
		StreamPeerTCP.STATUS_CONNECTING:
			_none_frames = 0
		StreamPeerTCP.STATUS_CONNECTED:
			_none_frames = 0
			_conn_pending = false # 管子通了，"连不上"这句话本轮不再有机会说
			# P6 C0-1：TCP 通了只是"管子通了"。开了 TLS 就先发起握手，hello 留到握手完成那一帧
			if use_tls and not _tls_started:
				var opts := _tls_options()
				if opts == null:
					# CA 都读不到＝配置错，重试治不好；状态文案由 _tls_options 写好
					_tls_fails += 1
					_close_tls_link(tls_state, true)
				else:
					_tls_started = true
					var e := tls.connect_to_stream(tcp, host, opts)
					if e == OK:
						tls_state = "handshake"
					else:
						tls_state = "error: 握手启动失败 %s" % error_string(e)
						_close_tls_link(tls_state, true)
			elif not use_tls and not connected_once:
				connected_once = true
				status.emit("已连接，发送 hello")
				send_hello()
		StreamPeerTCP.STATUS_NONE, StreamPeerTCP.STATUS_ERROR:
			# 到这里缓冲区已经拿不出来了（见下面读帧那段：实测已判死的 peer 读不出收尾帧），
			# 所以"为什么断线"只能靠服务端在 FIN 之前把那句话单独发一轮——口径见服务端 gracefulFIN。
			# 管子断了要先摘掉 TLS 层：_tls_started 还挂着 true 的话，下面那块会拿着一个
			# 已经 ERROR 的 StreamPeerTLS 每帧 poll，引擎刷
			# "status != STATUS_CONNECTED && status != STATUS_HANDSHAKING"（实测杀进程/断网每帧一条）。
			if _tls_started:
				_tls_started = false
				tls.disconnect_from_stream()
			_none_frames += 1 # 刚 new 出来的 socket 在这一帧本来就可能读到 NONE，见下面那两道判断
			if connected_once:
				connected_once = false
				_auth_wait = 0
				disconnected.emit()
				status.emit("连接断开")
				_schedule_reconnect()
			elif _conn_pending and not _conn_failed and _none_frames >= 3:
				# P6 C1-2：从没连上过也得有人说话。原先这条路径什么都不做——玩家点「进入世界」
				# 去连一个不存在的端口，看到的就是横幅永远停在"正在连接…"，C1-1 那句
				# "连不上 …，换一台再试"根本不会被触发，而退避循环也因为没人排程而断掉。
				# 3 帧（≈50ms）这道门槛是实测加上的：重连那一次 new 出来的 peer 在同一帧里
				# 会先读到一次 NONE，把"刚掉线"误报成"端口根本不通"，还多推一轮退避。
				_conn_failed = true
				_auth_wait = 0
				disconnected.emit()
				# 4.4.1 的 StreamPeerTCP 没有 get_last_error()（和上面 TLS 那段同一条坑），
				# 所以这里只能给"三类原因"的人话，拿不到 socket 级错误码。
				status.emit("连不上 %s:%d（端口不通、地址写错或服务没起）" % [host, port])
				_schedule_reconnect()
	if use_tls and _tls_started:
		tls.poll()
		match tls.get_status():
			StreamPeerTLS.STATUS_CONNECTED:
				# 口径分开写：不安全模式/没钉 CA 时只敢说"已加密"，不能说"已校验"
				_tls_fails = 0
				tls_state = "unsafe" if (tls_insecure or tls_ca_path == "") else "ok"
				if not connected_once:
					connected_once = true
					status.emit("已连接（%s），发送 hello" % _tls_state_text())
					send_hello()
			StreamPeerTLS.STATUS_ERROR:
				# 4.4 的 StreamPeerTLS 没有 get_last_error()（整个 API 里都没这方法），
				# 真实原因只能看引擎 stderr（实测是 "TLS handshake error: -9984 / -0x2700"）。
				if tls_state != "mismatch":
					_tls_handshake_failed("TLS 握手失败（证书不受信 / 主机名不符 / 已过期 / 对端不是 TLS 口）")
			StreamPeerTLS.STATUS_ERROR_HOSTNAME_MISMATCH:
				_reject_mismatch()
			_:
				pass
	# P6：断线瞬间 tcp 已关闭，这里不判状态会刷满 "!is_open()" 引擎错误（strict-auth 拒绝后每帧十条）。
	# 别指望"断了再补读一次缓冲"能把收尾那帧捞回来——实测捞不到：Godot 4.4.1 对已判死的
	# StreamPeerTCP，get_available_bytes 返回 -1（并刷 !is_open）、get_partial_data 直接 FAILED，
	# 内部缓冲等于随 socket 一起没了（C0-5 注销的 err8 就是这么丢的）。所以那帧必须在**链路还通时**
	# 读到，服务端为此把"最后一帧 → FIN"错开了一个 finGrace 窗口（见 server/internal/agent 的 gracefulFIN）。
	var avail := _peer().get_available_bytes() if _link_up() else 0
	if avail > 0:
		var res := _peer().get_data(avail)
		if res[0] == OK:
			stream.feed(res[1])
			var fr := stream.try_next()
			while fr.size() > 0:
				_dispatch(fr[0])
				fr = stream.try_next()


func next_seq() -> int:
	_seq = (_seq + 1) & 0xFFFF
	return _seq


func _send(msg_id: int, body: PackedByteArray) -> void:
	if not _link_up():
		return
	_peer().put_data(TLVFrame.pack(msg_id, 0, next_seq(), body))


# ---------- 客户端消息 ----------

func send_hello() -> void:
	var h := M.Hello.new()
	h.proto_ver = M.PROTO_VER
	h.platform = platform
	h.tier = tier
	h.cred = cred
	h.token = _saved_token() # P2 免密雏形
	h.ver = BI.CLIENT_VER    # P6 B0：服务端日志留痕，旧包连新服一眼可查
	h.asset_ver = BI.ASSET_VER       # P6 B5：空=开发包，服务端不校验
	h.spec_digest = BI.SPEC_DIGEST   # P6 B5：同上（-strict-digest 打开时服务端拿它比对）
	_send(M.MSG_HELLO, h.encode_body())


func send_char_enter(char_name_: String, class_id: int) -> void:
	if update_block != "":
		status.emit("版本不符，已阻止进入世界（见更新指引）")
		return # P6 B5：唯一进场出口，welcome/auth_ok 两条路径都收口在这里
	char_name = char_name_
	char_class = class_id
	var ce := M.CharEnter.new()
	ce.name = char_name_
	ce.class_ = class_id
	_send(M.MSG_CHAR_ENTER, ce.encode_body())


# ---------- P6 B1 账号模式 ----------

var auth_invite := ""  # P6 C4：内测邀请码（服务端 -invite-codes 非空时注册必填）


func send_register(pass_str: String = "") -> void:
	var r := M.Register.new()
	r.name = cred
	r.pass_ = pass_str if pass_str != "" else auth_pass
	r.invite = auth_invite
	_auth_wait = 2
	_send(M.MSG_REGISTER, r.encode_body())


func send_login(pass_str: String = "", token: String = "") -> void:
	var l := M.Login.new()
	l.name = cred
	l.pass_ = pass_str
	l.token = token if token != "" else _saved_token()
	_auth_wait = 1
	_send(M.MSG_LOGIN, l.encode_body())


# P6 C0-5 登录面板：手输账号名+口令。三条路都要能走通，因为点"登录"那一刻我们无法假定链路状态
# （err28 之后我们自己断开了线，而重连后 welcome 会再走一遍 _enter_world）。
# 口径：先把 auth_pass 换成人家给的口令（_ensure_pass 见到非空就不再随机生成），链路通则直发 login，
# 链路不通则 reconnect_now 让 welcome 用它登录。手输前 B2 的失败计数必须清零，否则一次没对上就吃光额度。
func login_with(name_: String, pass_str: String, register_it := false) -> void:
	set_identity(name_)
	auth_pass = pass_str
	_auth_fail = 0
	_auth_by_token = false
	if not _link_up():
		auto_reconnect = true
		reconnect_now()
		status.emit("正在重连，用你输入的口令%s…" % ("注册" if register_it else "登录"))
		return
	if register_it:
		send_register(pass_str)
	else:
		send_login(pass_str, "")


# cred 与角色名同源（B1 口径），换名等于换凭证文件的键。
# 顺序要求：先改 cred 再发任何东西，否则手输的口令会存到原来那个名字下面。
func set_identity(name_: String) -> void:
	if name_ == "" or name_ == cred:
		return
	cred = name_
	char_name = name_
	_auth_wait = 0
	_auth_fail = 0
	_auth_by_token = false


# P6 C0-5 改口令：旧口令必填（token 免密的会话服务端也要验），成功后服务端轮换 token
# 并从 account_state(kind=1) 下发。本机顺手把新口令写回凭证文件，否则下次自动登录还是旧口令。
func send_passwd(old_p: String, new_p: String) -> void:
	_pending_new_pass = new_p
	var p := M.Passwd.new()
	p.old = old_p
	p.new = new_p
	_send(M.MSG_PASSWD, p.encode_body())


# P6 C0-5 注销：word 必须原样打一遍账号名（服务端按 NormName 比，大小写/首尾空格不敏感）。
# 这是删数据的口，成功即 kind=2 + err8 + 断连，客户端收到就停自动重连。
func send_close_account(pass_str: String, word: String) -> void:
	var c := M.CloseAccount.new()
	c.pass_ = pass_str
	c.word = word
	_send(M.MSG_CLOSE_ACCOUNT, c.encode_body())


# welcome 后统一走这里：开发模式（auth_mode=0）保留旧的直连进场；
# 账号模式先免密 login（无 token 则口令 login），拿 auth_ok 才 char_enter。
func _enter_world() -> void:
	if char_name == "":
		return
	if update_block != "":
		return # P6 B5：版本不符就不进场（auth_ok 那条路径也走这里，拦住一处等于拦住全部）
	if auth_mode == 0:
		send_char_enter(char_name, char_class)
		return
	# P6 C1-1：玩家明确要"创角"时别再拿 token 试——token 存在就意味着这号建过，
	# 免密登录会得到"进的是老角色"而不是新号。一次性生效，用完即清（重连不该再注册）。
	if force_register:
		force_register = false
		_auth_by_token = false
		send_register(_ensure_pass())
		status.emit("账号模式：注册新账号 %s…" % cred)
		return
	var tok := _saved_token()
	if tok != "":
		_auth_by_token = true
		send_login("", tok)
		status.emit("账号模式：token 免密登录 %s…" % cred)
		return
	_auth_by_token = false
	send_login(_ensure_pass(), "")
	status.emit("账号模式：口令登录 %s…" % cred)


func send_move(dir: int) -> void:
	var mv := M.MoveIntent.new()
	mv.dir = dir
	mv.seq = next_seq()
	mv.t = Time.get_ticks_msec()
	_send(M.MSG_MOVE_INTENT, mv.encode_body())


func send_ping() -> void:
	var p := M.Ping.new()
	p.t = Time.get_ticks_msec()
	_send(M.MSG_PING, p.encode_body())


func send_action(act: int, target: int = 0, skill: int = 0) -> void:
	var a := M.Action.new()
	a.act = act
	a.target = target
	a.seq = next_seq()
	a.skill = skill
	_send(M.MSG_ACTION, a.encode_body())


func send_stat_alloc(axis: int, points: int) -> void:
	var sa := M.StatAlloc.new()
	sa.axis = axis
	sa.points = points
	_send(M.MSG_STAT_ALLOC, sa.encode_body())


func send_gm(cmd_str: String) -> void:
	var g := M.GmCmd.new()
	g.cmd = cmd_str
	_send(M.MSG_GM_CMD, g.encode_body())


func send_bag_op(op: int, bag_slot: int = 0, equip_slot: int = 0) -> void:
	var bo := M.BagOp.new()
	bo.op = op
	bo.bag_slot = bag_slot
	bo.equip_slot = equip_slot
	_send(M.MSG_BAG_OP, bo.encode_body())


# ---------- P1 NPC/商店/强化 ----------

func send_npc_talk(eid: int) -> void:
	var nt := M.NpcTalk.new()
	nt.eid = eid
	_send(M.MSG_NPC_TALK, nt.encode_body())


func send_shop_buy(item_id: int, qty: int = 1) -> void:
	var sb := M.ShopBuy.new()
	sb.item_id = item_id
	sb.qty = qty
	_send(M.MSG_SHOP_BUY, sb.encode_body())


func send_shop_sell(bag_slot: int) -> void:
	var ss := M.ShopSell.new()
	ss.bag_slot = bag_slot
	_send(M.MSG_SHOP_SELL, ss.encode_body())


func send_enhance_op(npc_eid: int, bag_slot: int) -> void:
	var en := M.EnhanceOp.new()
	en.npc_eid = npc_eid
	en.bag_slot = bag_slot
	_send(M.MSG_ENHANCE_OP, en.encode_body())


# P6 B6-3 铁匠修理：scope 1=指定格(zone+slot) 2=装备全部 3=背包全部 4=角色全部（=2+3）。
# zone 0=背包 1=装备（仅 scope=1 用）。服务端复核 NPC 职能/距离并真实扣款，回执走 repair_result。
func send_repair_op(npc_eid: int, scope: int, zone: int = 0, slot: int = 0) -> void:
	var ro := M.RepairOp.new()
	ro.npc_eid = npc_eid
	ro.scope = scope
	ro.zone = zone
	ro.slot = slot
	_send(M.MSG_REPAIR_OP, ro.encode_body())


# P6 B6-5 翅膀合成：只说"合第几代 + 关键件在哪格"（key_slot=0 = 让服务端自己挑最优件）。
# 材料够不够、吞哪件、成不成一律服务端裁决；回执 mix_result，逐格变化走 bag_delta。
func send_mix_op(npc_eid: int, gen: int, key_slot: int = 0) -> void:
	var mo := M.MixOp.new()
	mo.npc_eid = npc_eid
	mo.gen = gen
	mo.key_slot = key_slot
	_send(M.MSG_MIX_OP, mo.encode_body())


func send_pickup(drop_eid: int) -> void:
	send_action(10, drop_eid)


# ---------- P2 跳图 / 转职 ----------

func send_map_jump(portal_eid: int) -> void:
	var mj := M.MapJump.new()
	mj.portal_eid = portal_eid
	_send(M.MSG_MAP_JUMP, mj.encode_body())


func send_job_op(op: int, stage: int = 0) -> void:
	var jo := M.JobOp.new()
	jo.op = op
	jo.stage = stage
	_send(M.MSG_JOB_OP, jo.encode_body())


# ---------- P3 聊天 / 组队 ----------

func send_chat(channel: int, text: String) -> void:
	var ct := M.Chat.new()
	ct.channel = channel
	ct.text = text
	_send(M.MSG_CHAT, ct.encode_body())


func send_party_op(op: int, target: String = "") -> void:
	var po := M.PartyOp.new()
	po.op = op
	po.target = target
	_send(M.MSG_PARTY_OP, po.encode_body())


# ---------- 分发 ----------

func _dispatch(fr: Dictionary) -> void:
	var body: PackedByteArray = fr["body"]
	match fr["id"]:
		M.MSG_WELCOME:
			var w := M.Welcome.decode(body)
			auth_mode = w.auth_mode
			_save_token(w.token)
			srv_build = w.build_ver
			srv_asset = w.asset_ver
			srv_addr = w.srv_addr.strip_edges()
			update_url = w.update_url.strip_edges() # P6 C0-4：主菜单/系统屏据此拉 manifest
			# 本地烘焙的 digest/资源指纹对不上 = 这个包比服务端旧。
			# 先弹窗再说别的：卡在"建号/进场"是最容易被误报成"连不上"的形态。
			update_block = version_block(BI.SPEC_DIGEST, w.spec_digest, BI.ASSET_VER, w.asset_ver)
			_down = false # 握手成了：断线计时到此为止，横幅该收了（进图那道再清计数）
			ever_up = true
			welcomed.emit(w.session, w.spec_digest, w.build_ver)
			auth_ready.emit(auth_mode)
			status.emit("welcome sess=%d digest=%s 服=%s 客=%s 账号=%d" % [
				w.session, w.spec_digest, w.build_ver, BI.CLIENT_VER, auth_mode])
			if update_block != "":
				auto_reconnect = false # 每次重连都撞同一堵墙，退避只会变成无限重连
				_recon_at = -1.0
				update_needed.emit(2, w.update_url, update_block)
				return
			_enter_world() # 重连接管：开发直连进场，账号模式先登录（避免双发触发 E2）
		M.MSG_REDIRECT_UPDATE:
			# 服务端在 hello 阶段就把话说死了（随后 err+FIN，我们不会进世界）。
			# reason 由服务端给，别拿它猜文案：detail 才是人能读的那句。
			var ru := M.RedirectUpdate.decode(body)
			update_block = ru.detail
			if ru.manifest_url.strip_edges() != "":
				update_url = ru.manifest_url.strip_edges() # 被拦时更要给出处：弹窗里那条链接就靠它
			auto_reconnect = false
			_recon_at = -1.0
			status.emit("版本过旧，已停止重连")
			update_needed.emit(ru.reason, ru.manifest_url, ru.detail)
		M.MSG_AUTH_OK:
			var ao := M.AuthOk.decode(body)
			_auth_wait = 0
			_auth_fail = 0
			_auth_by_token = false
			_save_token(ao.token)
			if ao.is_new == 1:
				status.emit("已注册新账号 %s（token_ver=%d）" % [ao.name, ao.token_ver])
			else:
				status.emit("登录成功 %s（token_ver=%d）" % [ao.name, ao.token_ver])
			auth_ok.emit({
				"name": ao.name, "token": ao.token,
				"token_ver": ao.token_ver, "is_new": ao.is_new,
			})
			send_char_enter(char_name, char_class)
		M.MSG_ACCOUNT_STATE:
			# P6 C0-5 自助回执。kind=1 改密成功（带轮换后的新 token）；kind=2 已注销（随后 err8 + 断连）。
			# 不复用 auth_ok 是有原因的：那条在会话层意味着"可以进场"，改密时重发会把人传回出生点。
			var ast := M.AccountState.decode(body)
			if ast.kind == 1:
				_save_token(ast.token)
				if _pending_new_pass != "":
					auth_pass = _pending_new_pass
					_set_entry({"pass": auth_pass})
				_pending_new_pass = ""
				status.emit("口令已更新（token_ver=%d）" % ast.token_ver)
			elif ast.kind == 2:
				_pending_new_pass = ""
				auth_pass = ""
				_set_entry({"token": "", "pass": ""}) # 注销后人没了，本机凭证留着只会每次重连都吃 err27
				auto_reconnect = false
				_recon_at = -1.0
				status.emit("账号已注销")
			else:
				_pending_new_pass = ""
			account_state.emit(ast.kind, ast.token, ast.token_ver, ast.text)
		M.MSG_KICK:
			var k := M.Kick.decode(body)
			kicked.emit(k.reason, k.text)
			if k.reason == 1: # 顶号：再连会被新端踢，停掉自动重连才是正确行为
				auto_reconnect = false
				_recon_at = -1.0
				status.emit("被顶号：%s" % k.text)
		M.MSG_NOTICE:
			var nt := M.Notice.decode(body)
			notice.emit(nt.style, nt.secs, nt.text)
		M.MSG_QUEST_SYNC: # C2-2：任务链权威同步（客户端只显示，逻辑全在服务端）
			var qs := M.QuestSync.decode(body)
			quest_synced.emit({"id": qs.id, "type": qs.type, "prog": qs.prog, "need": qs.need,
				"title": qs.title, "text": qs.text, "done": qs.done})
		M.MSG_ENTER_SCENE:
			var es := M.EnterScene.decode(body)
			_recon_at = -1.0
			_recon_delay = 1.0
			# 真回到世界里了才算一次完整的"恢复"：横幅上的第几次/已断多久清零，
			# 否则老玩家掉线恢复一次之后，下次断线会从"第 9 次"开始直接判放弃。
			recon_try = 0
			recon_down = 0.0
			recon_gave_up = false
			_down = false
			entered.emit(es.map_id, es.tick)
		M.MSG_ENTITY_SELF:
			var s := M.EntitySelf.decode(body)
			entity_self.emit(s.eid, s.x, s.y)
		M.MSG_ENTITY_ADD:
			var a := M.EntityAdd.decode(body)
			entity_added.emit({
				"eid": a.eid, "kind": a.kind, "x": a.x, "y": a.y,
				"dir": a.dir, "model": a.model, "name": a.name, "equip": a.equip,
				"pk": a.pk, # P6 B6：1=红名（进视野时的名字颜色）
			})
		M.MSG_PK_STATE:
			var ps := M.PkState.decode(body)
			pk_state.emit(ps.eid, ps.red, ps.pk)
		M.MSG_SKILL_CD:
			# P6 B6-2：服务端权威冷却（进场/跳图/被挡时都会重推），HUD 遮罩照它画。
			var sc := M.SkillCd.decode(body)
			skill_cd.emit(sc.slot, sc.cd_ms, sc.remain_ms)
		M.MSG_BUFF_SYNC:
			# P6 B6-4：服务端权威增益（进场/跳图/接管会补发在生效的几条，到期推 remain=0 收尾）。
			# 一条增益一帧，同 src 再到即覆盖——本地倒计时只做视觉，判定权在服务端。
			var bf := M.BuffSync.decode(body)
			buff_sync.emit(bf.src, bf.kind, bf.val, bf.dur_ms, bf.remain_ms)
		M.MSG_ENTITY_SYNC:
			var s2 := M.EntitySync.decode(body)
			entity_synced.emit(s2.eid, s2.x, s2.y, s2.dir)
		M.MSG_ENTITY_DEL:
			var d := M.EntityDel.decode(body)
			entity_deleted.emit(d.eid)
		M.MSG_MAP_INFO:
			var mi := M.MapInfo.decode(body)
			map_info.emit({
				"map_id": mi.map_id, "w": mi.w, "h": mi.h,
				"biome": mi.biome, "safe": mi.safe,
				"n_struct": mi.n_struct, "n_cell": mi.n_cell, # P5 世界层哨兵
			})
		M.MSG_MAP_STRUCT:
			var ms := M.MapStruct.decode(body)
			map_struct.emit({
				"id": ms.id, "kind": ms.kind, "key": ms.key,
				"x": ms.x, "y": ms.y, "w": ms.w, "h": ms.h,
				"height": ms.height, "flags": ms.flags,
			})
		M.MSG_MAP_CELLS:
			var mc := M.MapCells.decode(body)
			map_cells.emit({"y": mc.y, "x": mc.x, "run": mc.run, "kind": mc.kind})
		M.MSG_CHAR_INFO:
			var ci := M.CharInfo.decode(body)
			skills = ci.skills
			char_info.emit({
				"level": ci.level, "exp": ci.exp, "next_exp": ci.next_exp,
				"hp": ci.hp, "hp_max": ci.hp_max, "mp": ci.mp, "mp_max": ci.mp_max,
				"str": ci.str, "agi": ci.agi, "vit": ci.vit, "spi": ci.spi,
				"free": ci.free, "gold": ci.gold,
				"atk_min": ci.atk_min, "atk_max": ci.atk_max, "def": ci.def,
				"skills": ci.skills, "stage": ci.stage,
				"atk_ms": ci.atk_ms, "as_rating": ci.as_rating,
				"pk": ci.pk, # P6 B6：PK 值（≥阈值即红名，F1 面板显示）
				"absorb": ci.absorb, # P6 B6-5：翅膀伤害吸收%（只有穿上翼才有值）
			})
		M.MSG_DAMAGE_EVENT:
			var de := M.DamageEvent.decode(body)
			damage_event.emit({
				"src": de.src, "dst": de.dst, "dmg": de.dmg,
				"flags": de.flags, "skill": de.skill, "kdir": de.kdir,
			})
		M.MSG_SELF_UPDATE:
			var su := M.SelfUpdate.decode(body)
			self_update.emit({
				"hp": su.hp, "mp": su.mp, "exp": su.exp, "next_exp": su.next_exp,
				"level": su.level, "free": su.free, "gold": su.gold,
				"atk_ms": su.atk_ms, # P5：0=无变化（面板保留旧值）
				"pk": su.pk, # P6 B6：本消息各字段本就全量下发，直接覆盖
			})
		M.MSG_DEATH_NOTICE:
			var dn := M.DeathNotice.decode(body)
			death_notice.emit(dn.eid, dn.killer)
		M.MSG_MOB_HP:
			var mh := M.MobHp.decode(body)
			mob_hp.emit(mh.eid, mh.hp, mh.max)
		M.MSG_BAG_DELTA:
			var bd := M.BagDelta.decode(body)
			# dur = **已损耗点数**（服务端与 0.97k iDurability 同义），上限客户端用 ItemsData.dur_max 复现。
			# 缺键（旧服务端）时 decode 给 0 = 完好，正好是"没有耐久信息"的安全显示。
			bag_delta.emit({
				"zone": bd.zone, "slot": bd.slot, "item_id": bd.item_id,
				"plus": bd.plus, "qty": bd.qty, "dur": bd.dur,
			})
		M.MSG_NPC_MENU:
			var nm := M.NpcMenu.decode(body)
			npc_menu.emit({"npc_eid": nm.npc_eid, "mode": nm.mode, "count": nm.count,
				"wing_mask": nm.wing_mask}) # P6 B6-5 仅 mode=5 有值：bit i = 第 i+1 代翅膀可合
		M.MSG_SHOP_ENTRY:
			var se := M.ShopEntry.decode(body)
			shop_entry.emit({"item_id": se.item_id, "price": se.price})
		M.MSG_ENHANCE_RESULT:
			var er := M.EnhanceResult.decode(body)
			enhance_result.emit({"bag_slot": er.bag_slot, "new_plus": er.new_plus, "event": er.event})
		M.MSG_REPAIR_RESULT:
			var rr := M.RepairResult.decode(body)
			repair_result.emit({"count": rr.count, "gold": rr.gold, "restored": rr.restored})
		M.MSG_MIX_RESULT:
			# P6 B6-5 翅膀合成：逐格增减仍走 bag_delta，本帧只给结论与账单文案（服务端写好，客户端不再拼）。
			var mx := M.MixResult.decode(body)
			mix_result.emit({
				"gen": mx.gen, "event": mx.event, "item_id": mx.item_id,
				"plus": mx.plus, "rate": mx.rate, "text": mx.text,
			})
		M.MSG_JOB_DIALOG:
			var jd := M.JobDialog.decode(body)
			job_dialog.emit({
				"stage": jd.stage, "state": jd.state, "count": jd.count,
				"goal": jd.goal, "text": jd.text,
			})
		M.MSG_CHAT_PACK:
			var cp := M.ChatPack.decode(body)
			chat_pack.emit({
				"channel": cp.channel, "src_eid": cp.src_eid,
				"src_name": cp.src_name, "text": cp.text,
			})
		M.MSG_PARTY_STATE:
			var ps := M.PartyState.decode(body)
			party_state.emit({
				"event": ps.event, "leader": ps.leader,
				"size": ps.size, "name": ps.name, "text": ps.text,
			})
		M.MSG_PARTY_MEMBER:
			var pm := M.PartyMember.decode(body)
			party_member.emit({
				"name": pm.name, "level": pm.level, "hp": pm.hp, "maxhp": pm.maxhp,
				"cls": pm.cls, "map_id": pm.map_id, "self": pm.self_,
			})
		M.MSG_PROJECTILE_EVENT:
			var pj := M.ProjectileEvent.decode(body)
			projectile.emit({
				"src": pj.src, "dst": pj.dst, "model": pj.model,
				"skill": pj.skill, "flight_ms": pj.flight,
			})
		M.MSG_SKILL_AREA:
			var sa := M.SkillArea.decode(body)
			skill_area.emit({
				"src": sa.src, "skill": sa.skill, "xq": sa.x, "yq": sa.y,
				"rq": sa.radius, "kind": sa.kind,
			})
		M.MSG_EQUIP_SYNC:
			var eq := M.EquipSync.decode(body)
			equip_sync.emit(eq.eid, eq.equip)
		M.MSG_PONG:
			var p := M.Pong.decode(body)
			ponged.emit(p.t, p.srv_tick)
		M.MSG_ERROR:
			var e := M.Error_.decode(body)
			server_error.emit(e.code, e.message)
			status.emit("E%d %s" % [e.code, e.message])
			# P6 B1 登录链路自愈：未知账号转注册；token 失效退回口令登录
			if _auth_wait == 1 and e.code == 27 and _auth_fail < 3:
				_auth_fail += 1
				_auth_wait = 0
				send_register(_ensure_pass())
				status.emit("账号 %s 不存在，已用本机口令注册（本机第 %d 次认证尝试）" % [cred, _auth_fail])
			elif _auth_wait == 1 and e.code == 28:
				_auth_wait = 0
				if _auth_by_token and _saved_token() != "" and _auth_fail < 1:
					# token 被服务端轮换（改密/顶号）：退回口令登录，只给这一次
					_auth_fail += 1
					_auth_by_token = false
					send_login(_ensure_pass(), "")
					status.emit("token 已失效，退回口令登录")
				else:
					# P6 B2：口令也不对——立即重发只会按 RTT 频率刷服务端（实测 4/s 永不停）。
					# 断线交给自动重连退避（1→2→4→8→16s）。
					# P6 C0-5：这条是"没有我们插手"的分水岭——本机生成的口令在别人机器上必然对不上，
					# 光退避等于告诉玩家"你的账号丢了"。所以把失败原样抛给 main.gd 弹登录面板手输口令。
					_auth_fail += 1
					if _auth_fail >= 3:
						status.emit("登录连续失败 %d 次：本机凭证与服务端不符，退避重连" % _auth_fail)
						_auth_fail = 0
					else:
						status.emit("口令不正确（第 %d 次），断开退避重试" % _auth_fail)
					auth_failed.emit(e.code, e.message)
					tcp.disconnect_from_host()
			elif _auth_wait != 0 and (e.code == 43 or e.code == 44):
				# P6 C4：白名单拒绝（43）与封禁（44）重试都自愈不了——补救动作在人这边（填码/申诉），
				# 只有抛 auth_failed 让 main.gd 把人送回首屏/登录面板才够得着邀请码那一格。
				# 留在线上空转只会让首跑的人对着黑屏以为卡死了。
				_auth_wait = 0
				auth_failed.emit(e.code, e.message)
				tcp.disconnect_from_host()
		_:
			status.emit("未知消息 0x%04x（忽略，前向兼容）" % fr["id"])
