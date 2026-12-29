# extends RefCounted — P6 C0-4 更新闭环的客户端这一半：把"你旧了"变成"新版在这儿，点一下就到"。
#
# B5 只做到 0x8005{reason, manifest_url} + 弹窗，玩家看完地址还是得自己想办法；
# 这一条补齐"消费方"：拉 manifest.json → 比版本 → 给下载链接（并让 F6 与更新弹窗说得出版本号）。
#
# 分工刻意切开：
#   decide()/manifest_url()/cmp_ver() 是纯函数——冒烟门（net_smoke PASS18）不吃网络就能验，
#   版本比较这种"错一次就永远提示不到正确版本"的逻辑不该靠运气。
#   Fetch 才是网络：HTTPClient 手搓而不是 HTTPRequest 节点，因为无头冒烟脚本里没有场景树可挂，
#   而两处都要用同一份取数逻辑（含超时与 TLS）。
#
# 信任边界：更新通道走**引擎信任库**，不吃 --tls-ca 那份游戏服自签 CA。
# 理由：那是"我自己那台服"的锚，分发站通常是另一个域名/CDN；把两者绑死会导致
# 换 CDN 就连不上更新，而更新通道一旦只能靠钉锚，等于逼玩家去下微信传包。
class_name UpdateCheck
extends RefCounted

const SCHEMA := 1
const TIMEOUT_MS := 8000 # 判据是"启动 10s 内拿到新包链接"，留 2s 给 UI 与 DNS


# ---------- 纯函数（冒烟锚） ----------

# 服务端 -update-url 可能给目录（https://dl/x/reliquia/）、给页面（…/index.html）
# 也可能直接给 manifest.json。三种都要能用，且都不许拼出 //manifest.json。
static func manifest_url(base: String) -> String:
	var u := base.strip_edges()
	if u == "":
		return ""
	if u.ends_with(".json"):
		return u
	if u.ends_with(".html"):
		return u.get_base_dir().path_join("manifest.json")
	if not u.ends_with("/"):
		u += "/"
	return u + "manifest.json"


# 版本比较要同时吃 "1.0.0"、"v0.5-p5-4-g8f8f3fb"、"0.6.0-b1"：
# 取里面所有数字段逐段比（纯字符串比会把 v0.5-p5-4 判成比 v0.5-p5-20 大）。
# 与 tools/release/manifest.mjs 的 cmpVer 同口径，两边不一致就会出现"页面说最新、客户端说有新版"。
static func cmp_ver(a: String, b: String) -> int:
	var na := _nums(a)
	var nb := _nums(b)
	for i in range(max(na.size(), nb.size())):
		var x := int(na[i]) if i < na.size() else 0
		var y := int(nb[i]) if i < nb.size() else 0
		if x != y:
			return -1 if x < y else 1
	return 0 if a == b else (-1 if a < b else 1)


# 抽出字符串里所有数字段（"v0.5-p5-20-g31ffba4" → [0,5,5,20,31,4]）。
# 手写扫描而不用 split_floats：那个 API 需要一个分隔符，喂空串只会拿到一个空结果，
# 于是 cmp_ver 退化成字符串比——"v0.5-p5-4 比 v0.5-p5-20 新"这种错就是这么来的（冒烟 p18 抓到）。
static func _nums(v: String) -> Array:
	var out: Array = []
	var cur := ""
	for i in range(v.length()):
		var c := v[i]
		if c >= "0" and c <= "9":
			cur += c
		elif cur != "":
			out.append(int(cur))
			cur = ""
	if cur != "":
		out.append(int(cur))
	return out


# decide 是这条链的结论处：给定本机版本 + manifest，要不要催、催去哪。
# 返回 {state, latest, note, url, files, blocked}
#   state: "current" 已最新 / "update" 有新版 / "behind" 低于 min_ver（会被服务端拦，提前说清）
#          / "empty" 没有可用清单 / "dev" 本机是 dev 包（仓库里跑的，不催）
static func decide(cur_ver: String, man: Dictionary) -> Dictionary:
	var out := {"state": "empty", "latest": "", "note": "", "url": "", "files": [], "blocked": false}
	if man.is_empty() or String(man.get("ver", "")) == "":
		out.note = "没有拿到版本清单"
		return out
	var latest := String(man.get("ver", ""))
	out.latest = latest
	out.files = man.get("files", [])
	out.url = String(man.get("notes_url", ""))
	if cur_ver == "" or cur_ver == "dev":
		# dev 包没有可比性（仓库里跑的 CLIENT_VER 就是 "dev"）；如实说，不假装"已最新"
		out.state = "dev"
		out.note = "本机是开发包（未烘焙版本号），不做版本比对"
		return out
	var min_ver := String(man.get("min_ver", ""))
	if min_ver != "" and cmp_ver(cur_ver, min_ver) < 0:
		out.state = "behind"
		out.blocked = true
		out.note = "本机 %s 低于最低可玩版本 %s，必须更新" % [cur_ver, min_ver]
	elif cmp_ver(cur_ver, latest) < 0:
		out.state = "update"
		out.note = "有新版 %s（本机 %s）" % [latest, cur_ver]
	else:
		out.state = "current"
		out.note = "已是最新（%s）" % cur_ver
	return out


# pick_file 给"打开下载链接"挑一个本平台能装的包；找不到本平台就退回清单页。
static func pick_file(files: Array, os_name: String) -> String:
	var want := ""
	if os_name.find("Windows") >= 0:
		want = "windows"
	elif os_name.find("Linux") >= 0 or os_name.find("BSD") >= 0:
		want = "linux"
	elif os_name.find("macOS") >= 0 or os_name.find("OSX") >= 0:
		want = "macos"
	for f in files:
		if want != "" and String(f.get("os", "")) == want:
			return _url_of(f)
	for f in files: # 平台对不上（只发了一个包）也要有链接可点
		var u := _url_of(f)
		if u != "":
			return u
	return ""


static func _url_of(f) -> String:
	var u := String(f.get("url", ""))
	return u if u != "" else String(f.get("name", ""))


# resolve 把清单里的相对链接变成"能直接点开"的绝对链接。
# 为什么需要：manifest.mjs 不配 --base-url 时 url 就是 "/xxx.zip" 甚至 "xxx.zip"（同目录托管是常态），
# 而 OS.shell_open("/xxx.zip") 打不开任何东西——玩家点「打开下载页」没反应，比没有按钮更糟。
# 基准取清单地址（目录/页面/清单三种写法都先归一到 manifest.json，再取其所在目录）。
static func resolve(u: String, base: String) -> String:
	var s := u.strip_edges()
	if s == "" or s.begins_with("http://") or s.begins_with("https://"):
		return s
	var b := split_url(manifest_url(base))
	if b.is_empty():
		return s
	var root := "%s://%s" % [String(b.scheme), String(b.host)]
	var p := int(b.port)
	if (String(b.scheme) == "https" and p != 443) or (String(b.scheme) == "http" and p != 80):
		root += ":%d" % p
	if s.begins_with("/"):
		return root + s
	var dir := String(b.path).get_base_dir()
	if dir == "/" or dir == "":
		return root + "/" + s
	return root + dir + "/" + s


# sha_hint 把"这个包对不对"这件事说人话：玩家侧能自己验的只有 sha256。
static func sha_hint(files: Array) -> String:
	var parts: Array[String] = []
	for f in files:
		var s := String(f.get("sha256", ""))
		if s.length() == 64:
			parts.append("%s %s…" % [String(f.get("name", "?")), s.substr(0, 12)])
	return " | ".join(parts)


# ---------- 网络（HTTPClient 手搓，可在无头脚本里 poll） ----------

# Godot 4.4.1 的 GDScript 里没有 URL 类（HTTPClient 也不帮你拆），所以自己拆。
# 只吃 http/https，带 IPv6 中括号与端口；拆不出来返回空字典（调用方按"配置错"处理）。
static func split_url(url: String) -> Dictionary:
	var rest := url.strip_edges()
	var scheme := ""
	if rest.begins_with("https://"):
		scheme = "https"
		rest = rest.substr(8)
	elif rest.begins_with("http://"):
		scheme = "http"
		rest = rest.substr(7)
	else:
		return {}
	var slash := rest.find("/")
	var authority := rest if slash < 0 else rest.substr(0, slash)
	var tail := "" if slash < 0 else rest.substr(slash)
	if authority == "":
		return {}
	var host := authority
	var port := 0
	if authority.begins_with("["): # [::1]:8099
		var rb := authority.find("]")
		if rb < 0:
			return {}
		host = authority.substr(1, rb - 1)
		if rb + 1 < authority.length() and authority[rb + 1] == ":":
			port = authority.substr(rb + 2).to_int()
	elif authority.count(":") == 1:
		var seg: Array = authority.split(":", false, 1)
		host = String(seg[0])
		port = String(seg[1]).to_int()
	var path := tail
	var query := ""
	var q := tail.find("?")
	if q >= 0:
		path = tail.substr(0, q)
		query = tail.substr(q + 1)
	if path == "":
		path = "/"
	if port <= 0: # 缺省端口在这里补齐，调用方就不用再记一遍 scheme→端口
		port = 443 if scheme == "https" else 80
	return {"scheme": scheme, "host": host, "port": port, "path": path, "query": query}


class Fetch extends RefCounted:
	const IDLE := 0
	const CONNECTING := 1
	const SENDING := 2
	const BODY := 3
	const DONE := 4
	const FAILED := 5

	var state := IDLE
	var err := ""
	var body := ""
	var status := 0

	var _c := HTTPClient.new()
	var _host := ""
	var _deadline := 0
	var _sent := false
	var _pending_path := "/"

	func start(url: String, timeout_ms: int = TIMEOUT_MS) -> void:
		body = ""
		status = 0
		err = ""
		_sent = false
		state = IDLE
		var u := UpdateCheck.split_url(url)
		if u.is_empty():
			_fail("地址不对（要 http/https 开头）：%s" % url)
			return
		var tls: bool = String(u.scheme) == "https"
		var port: int = int(u.port) if int(u.port) > 0 else (443 if tls else 80)
		_host = String(u.host)
		_deadline = Time.get_ticks_msec() + timeout_ms
		_pending_path = String(u.path)
		if String(u.query) != "":
			_pending_path += "?" + String(u.query)
		# 更新通道走引擎/系统信任库，不接游戏服那份自签 ca.crt：分发站通常是另一个域名或 CDN，
		# 把两者绑死等于"换 CDN 就断更"，而更新通道一旦只能靠钉锚，玩家就会去微信传包。
		var e := _c.connect_to_host(_host, port, TLSOptions.client() if tls else null)
		if e != OK:
			_fail("连接失败：%s（%s）" % [error_string(e), url])
			return
		state = CONNECTING

	# poll 每帧调一次（无头脚本里用循环 + 小睡）。返回 true 表示结束了（DONE 或 FAILED）。
	func poll() -> bool:
		if state == DONE or state == FAILED:
			return true
		if Time.get_ticks_msec() > _deadline:
			_fail("超时没拿到：%s" % _host)
			return true
		_c.poll()
		match _c.get_status():
			HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING:
				state = CONNECTING
			HTTPClient.STATUS_CONNECTED:
				if not _sent: # 刚连上：把排好的 GET 发出去
					_send()
				elif state == BODY: # body 读完会回到 CONNECTED，这就是"收完了"
					_settle()
			HTTPClient.STATUS_REQUESTING:
				state = SENDING
			HTTPClient.STATUS_BODY:
				state = BODY
				var chunk := _c.read_response_body_chunk()
				if chunk.size() > 0:
					body += chunk.get_string_from_utf8()
					if body.length() > 262144: # 清单不该有 256KB，超了就是拿错了东西
						_fail("响应过大（>256KB），不像版本清单")
			HTTPClient.STATUS_CANT_CONNECT:
				_fail("连不上 %s（域名/端口/防火墙）" % _host)
			HTTPClient.STATUS_CANT_RESOLVE:
				_fail("域名解析不了：%s" % _host)
			HTTPClient.STATUS_CONNECTION_ERROR:
				_fail("连接中断（%s）" % _host)
			HTTPClient.STATUS_TLS_HANDSHAKE_ERROR:
				_fail("TLS 握手失败（%s；更新通道走系统信任库，不吃游戏服那份 ca.crt）" % _host)
			_:
				pass
		return state == DONE or state == FAILED

	# result 拿到就返回 manifest 字典，否则空。失败原因看 err。
	func result() -> Dictionary:
		if state != DONE:
			return {}
		var j = JSON.parse_string(body)
		return j if typeof(j) == TYPE_DICTIONARY else {}

	func _send() -> void:
		_sent = true
		state = SENDING
		var e := _c.request(HTTPClient.METHOD_GET, _pending_path,
			PackedStringArray(["Accept: application/json"]))
		if e != OK:
			_fail("请求发不出去：%s" % error_string(e))

	func _settle() -> void:
		status = _c.get_response_code()
		if status < 200 or status >= 300:
			_fail("HTTP %d（%s）" % [status, _host])
			return
		var j = JSON.parse_string(body)
		if typeof(j) != TYPE_DICTIONARY:
			_fail("返回不是 JSON 对象（多半下到了 HTML 页面）")
			return
		state = DONE

	func _fail(m: String) -> void:
		err = m
		state = FAILED
		_c.close()


static func fetch(url: String, timeout_ms: int = TIMEOUT_MS) -> Dictionary:
	# 阻塞式取一次（给无头冒烟/工具脚本用）。游戏里别调这个，用 Fetch + 每帧 poll。
	var f := Fetch.new()
	f.start(url, timeout_ms)
	var guard := 0
	while not f.poll() and guard < 4000:
		guard += 1
		OS.delay_msec(5)
	if f.state == f.FAILED:
		return {"_err": f.err}
	if f.state == f.DONE:
		return f.result()
	return {"_err": "没拿到内容（%s）" % url}
