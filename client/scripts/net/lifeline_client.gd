extends Node
## 联机封装：设备登录 → 配对 RPC → 加入权威房间 → 收发消息；另外负责「掉了自己连回来」。
## 依赖 nakama-godot 插件（client/addons/com.heroiclabs.nakama），插件以 autoload「Nakama」注册。
## 这里故意不写插件的类型名，插件缺失时这个脚本仍能被解析，只是不能用。
##
## 连接的一生：
##   connect_server() 登录（会话存在 user://session.cfg，7 天内重开 App 不用重新登录）→ 开 socket
##   open_lifeline(id) 拿 matchId → 进房间（记住 id，断线后自动回到这条人生线）
##   断线（socket closed / 8 秒没收到任何东西 / App 从后台回来发现连接死了）
##     → 退避重连 1s 2s 4s 8s 10s… → 重新 open_lifeline（房间可能已关闭重开）→ 服务器重发快照
##
## 单机（网页版）：页面里的 window.TongsuiLocal（web/local.js）跑着同一份服务器规则和对门的电脑，
##   use_local() 以后 RPC、进房、收发消息都走它，不连 Nakama；其余流程一模一样。
##
## 版本：服务器和安装包是分开更新的。每次 open_lifeline 双方互报协议版本（protocol.gd 的 VERSION）和内容指纹：
##   协议对不上 → 提示更新，不进房间；内容不一样 → 从服务器下载这一版内容（content_store.gd），再进房间。

signal status(text: String)
signal failed(text: String)
signal created(code: String, lifeline_id: String)
signal opened(info: Dictionary)
signal lifelines(items: Array)
signal partner_joined(lifeline_id: String, partner_name: String)
signal recovered(ok: bool, text: String)  ## 用找回码登录的结果
signal connection_changed(online: bool)  ## false = 断了，正在重连；true = 回来了
signal content_updated(content: Dictionary)  ## 服务器的剧情内容和手里的不一样，已经换成服务器这一版
signal snapshot(data: Dictionary)
signal roll_state(data: Dictionary)
signal world_state(data: Dictionary)
signal event_started(data: Dictionary)
signal log_entries(data: Dictionary)
signal presence(data: Dictionary)
signal again_state(data: Dictionary)  ## 再来一世：{again: {qing, mei}} 谁点了
signal photo_film(data: Dictionary)      ## 合影：对门按了快门，底片到了
signal gate_pushed(data: Dictionary)  ## 投胎推门：TA 按着门还是松手了
signal emote_received(data: Dictionary)  ## 街上打招呼。自己和对门都等服务器把人和地点一道传来
signal aside_beat(data: Dictionary)  ## 插一手：对方正看着、指了一项、抢了话
signal talk_state(data: Dictionary)  ## 商量着来：我这一头看得见的那一份（duet/talk_ui.gd）
signal walk_beat(data: Dictionary)   ## 牵上了、被拉去做什么、松开了（duet/walk_ui.gd）
signal side_heard(data: Dictionary)  ## 拼一片天：对门的话，或服务器自己的一句（带 srv）
signal pursuit_heard(data: Dictionary)  ## 爱好：TA 叫我一起做
signal duo_beat(data: Dictionary)  ## 双人戏里的一下（服务器马上转过来的）
signal tandem_beat(data: Dictionary)  ## 要两个人同时动手的事：谁攥住了哪头 / 谁点了第几下 / 这一回没齐（服务器马上转过来的）
signal knock_heard(data: Dictionary)  ## 敲三下：对门的一下，或者三下敲完算什么
signal tell_changed(data: Dictionary)    ## 亲口告诉 TA：谁说了、谁接了、都说完了
signal nature_changed(data: Dictionary)  ## 性子：该说说 TA 了、谁说过了、都说了翻开
signal nick_changed(data: Dictionary)  ## 起外号：该谁说了、叫什么了（duet/nick_ui.gd）
signal back_beat(data: Dictionary)     ## 背后贴条：我那张怎么样了、街坊那半句（duet/back_ui.gd）
signal keep_changed(data: Dictionary)  ## 留一天：章末摆出来了几天、谁留过了
signal sealed_state(data: Dictionary)  ## 封着的一行字：几张纸各到哪一步、谁正对着纸（拆开了才有字）
signal past_life(life_no: int, page: Variant)  ## 住户本：某一世那一页（lifeline_past 给的）；读不到是 null
signal _fetched  ## 手上那份剧情取完了（成没成都发）：等着它的接着往下走

const Config := preload("res://scripts/net/config.gd")
const Op := preload("res://scripts/net/protocol.gd")
const ServerClock := preload("res://scripts/net/server_clock.gd")
const ContentStore := preload("res://scripts/net/content_store.gd")
const SafeFile := preload("res://scripts/net/safe_file.gd")
const RulesBox := preload("res://scripts/net/rules_box.gd")
const RulesLan := preload("res://scripts/net/rules_lan.gd")

const SESSION_PATH := "user://session.cfg"
const RECOVERY_PATH := "user://recovery.cfg"
const RECOVERY_PREFIX := "tongsui-recover-"
const CODE_ABC := "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"  ## 去掉容易看错的 0/O/1/I，和配对码一样
const SESSION_SCRIPT := "res://addons/com.heroiclabs.nakama/api/NakamaSession.gd"
const LOG_ERROR := 1  ## NakamaLogger.LOG_LEVEL.ERROR；默认 DEBUG 会把每个请求都打出来
const LAST_PATH := "user://lifeline.cfg"
const PING_INTERVAL := 2.0
const WATCHDOG_SECONDS := 8.0     ## 在房间里这么久没收到任何消息（WORLD 是 5Hz），认为连接已死
const HOST_BUSY_SECONDS := 20.0   ## 城开在 TA 手机上时等得久些：那台正铺街的几秒里说不出话
const RESUME_STALE_SECONDS := 3.0 ## 从后台回来时，超过这么久没消息就直接重连
const JOIN_SECONDS := 8.0         ## 进房发出去这么久没回音，当这条连接死了
const CONNECT_SECONDS := 8        ## 建连接最多等多久。插件默认 3 秒，信号差的地方光握手就要两三秒，回回都差一口气
const BACKOFF := [1.0, 2.0, 4.0, 8.0, 10.0]
const JITTER := 0.2               ## 每回等的时间上下差两成：服务器重启时大家别踩着同一个点一起涌回来
const WAIT_POLL_SECONDS := 5.0    ## 等 TA 输配对码时，通知万一丢了，也定时问一下服务器

var client
var session
var socket
var match_id := ""
var lifeline_id := ""        ## 想待在哪条人生线里（断线后要回去的地方）
var waiting_lifeline := ""   ## 正在等 TA 输配对码的人生线
var clock := ServerClock.new()
var rtt_ms := -1.0
var connected := false
var server_protocol := 0      ## 服务器的协议版本（lifeline_open 的回复里带的）
var content_version := ""    ## 界面现在用的是哪一版内容（main.gd 载入内容后告诉我们）

var _want_online := false
var _reconnecting := false
var _reconnect_said := ""  # 这一轮重连已经说过的那句错
const RECONNECT_REFUSED_SAY := 4  # 连上了却打不开几回以后说一句「先回大厅」
var _opening := false  ## 正在等 socket.connect_async：这时候来的切回前台不另起炉灶
var _last_rx := 0.0
var _joining := 0.0      ## 进房的请求是什么时候发出去的（local_now），0 是没在等
var _hurry := false      ## 切回前台了：别等退避，马上试
var _slept_at := 0.0     ## 什么时候切到后台的（墙上的钟：手机睡着以后 local_now 不走）
var _world: Dictionary = {}  ## 手里那份完整的 WORLD：服务器只发变了的那几栏（带 dl）时并在它上面
var _ping_timer := 0.0
var _wait_timer := 0.0
var _fetching := false   ## 正在取服务器那一版内容：同时只取一份
var _move_seq := 0
## 刚进房、快照还没到。这会儿本地的位置不作数：断线的时候人还在自己往前走，那是服务器没见过的一段路。
## 这时上报，服务器把它当成一大步截短，回来的校正差得太远，客户端直接把人摆回去并撤掉手上的这一趟：
## 重连以后人往前蹿一截、站住不走了（net_e2e 十回里出一回；手机上进房来回越慢越容易碰上）。所以等快照把人摆好了再报。
var _await_snapshot := false
var _move_history := {}      ## seq -> Vector2，服务器回 seq 时拿来对照
var lan := false             ## 规则在手边，可过的是两个人的（同一个 Wi‑Fi）
var local: Variant = null    ## 单机：页面里的 TongsuiLocal（JavaScriptObject），或者安装包里自带的规则（rules_box.gd 的座位）；联机时是 null


## 手边就有规则吗：网页版页面里带着单机服务器（web/local.js），或者安装包里装了规则机
static func local_available() -> bool:
	return RulesBox.available() or OS.has_feature("web") and JavaScriptBridge.get_interface("TongsuiLocal") != null


## 改走单机：之后的 RPC、房间都在页面里跑，对门是电脑
func use_local() -> bool:
	if not local_available():
		return false
	local = RulesBox.the().seat() if RulesBox.available() else JavaScriptBridge.get_interface("TongsuiLocal")
	return true


## 两个人过、规则在手机里（rules_lan.gd）。guest 是空的：城开在这台手机上，附近的人进得来；不空就是坐进别人的城
func use_lan(guest: Variant = null) -> bool:
	if not RulesBox.available():
		return false
	lan = true
	if guest == null:
		local = RulesBox.the().seat()
	else:
		local = guest
	return true


## 开城：从这会儿起附近的那台找得着、进得来
func _open_gates() -> void:
	if lan and not is_guest() and not RulesLan.the().host():
		failed.emit("附近的手机进不来：这台的门开不了，关掉游戏重开一回再试")


## 在别人手机上的城里做客
func is_guest() -> bool:
	return local is RulesLan.Guest


## 一台设备上自己过（网页单机，或者一个人过）
func is_local() -> bool:
	return local != null and not lan


static func addon_available() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	return tree != null and tree.root.get_node_or_null("Nakama") != null


func _nakama():
	return get_tree().root.get_node("Nakama")


func server_address() -> String:
	return "这台设备上（单机）" if local != null else Config.url()


# ======================================================================
# 登录与会话
# ======================================================================

func _device_id() -> String:
	# 同一台电脑开两个窗口测试时：godot -- --device=b
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			return "tongsui-device-" + arg.trim_prefix("--device=")  # Nakama 要求 10~128 个字符
	var path := "user://device_id"
	if FileAccess.file_exists(path):
		var saved := FileAccess.get_file_as_string(path).strip_edges()
		if saved.length() >= 10:
			return saved
	# 安卓上 get_unique_id 是 ANDROID_ID：卸载重装也不变，人生线不会丢
	var uid := "" if OS.has_feature("web") else OS.get_unique_id()  # 网页上没有设备号，调了会报错
	var id := ("tongsui-" + uid) if uid.length() >= 4 else "tongsui-%d-%d" % [Time.get_unix_time_from_system(), randi()]
	SafeFile.store(path, id)
	return id


func _session_key() -> String:
	# 不同服务器、不同测试设备的会话分开存
	return "%s|%s" % [Config.url(), _device_id()]


func _load_session():
	var f := ConfigFile.new()
	if f.load(SESSION_PATH) != OK:
		return null
	var key := _session_key()
	var token := str(f.get_value(key, "token", ""))
	if token.is_empty():
		return null
	var refresh := str(f.get_value(key, "refresh", ""))
	var s = load(SESSION_SCRIPT).new(token, false, refresh if refresh != "" else null)
	if s == null or s.is_exception() or not s.is_valid():
		return null
	return s


func _save_session() -> void:
	if session == null or session.is_exception():
		return
	var f := ConfigFile.new()
	f.load(SESSION_PATH)
	f.set_value(_session_key(), "token", session.token)
	f.set_value(_session_key(), "refresh", session.refresh_token)
	SafeFile.save(f, SESSION_PATH)


## 保证手里有一个还能用一会儿的会话：先用存下来的，快过期就刷新，刷新不了就重新设备登录
func _ensure_session() -> bool:
	if local != null:
		return true
	if client == null:
		client = _nakama().create_client(Config.SERVER_KEY, Config.HOST, Config.PORT, Config.SCHEME, 8, LOG_ERROR)
		session = _load_session()
	if session != null and not session.is_exception() and not session.would_expire_in(300):
		return true
	if session != null and not session.is_exception() and session.refresh_token != "" and not session.is_refresh_expired():
		var refreshed = await client.session_refresh_async(session)
		if not refreshed.is_exception():
			session = refreshed
			_save_session()
			return true
	var s
	var rc := _saved_recovery()
	if rc != "":
		# 这台手机用找回码登过：以后都用找回码这个身份
		s = await client.authenticate_custom_async(RECOVERY_PREFIX + rc, null, false)
	else:
		s = await client.authenticate_device_async(_device_id())
	if s.is_exception():
		failed.emit(_told("登录失败", s.get_exception()))
		return false
	session = s
	_save_session()
	return true


const OFFLINE := "连不上服务器。看看网，过一会儿再试"


## 「登录失败：……」。压根没连上的只说没连上，前头不再套一层
func _told(what: String, ex) -> String:
	var why := _err_text(ex)
	return why if why == OFFLINE else "%s：%s" % [what, why]


func _err_text(ex) -> String:
	var msg := str(ex.message) if ex != null else ""
	if msg.is_empty() or "connect" in msg.to_lower() or "timeout" in msg.to_lower():
		return OFFLINE
	return err_clean(msg)


## 服务器抛的错到这儿会带上 JS 运行时加的「Error: 」和「 at rpcX (index.js:…)」调用栈，玩家看不懂，去掉。
## 只剩英文的（程序自己的毛病）换一句人话；原文在服务器日志里
static func err_clean(msg: String) -> String:
	var frames := RegEx.create_from_string("\\s+at [^\\s(]+ \\([^)]*\\)+")
	var out := frames.sub(msg, "", true).strip_edges()
	while out.begins_with("Error: "):
		out = out.trim_prefix("Error: ").strip_edges()
	var han := RegEx.create_from_string("[\\x{4e00}-\\x{9fff}]")
	if han.search(out) == null:
		return "服务器出了点小毛病，过一会儿再试"
	return out


# ======================================================================
# 找回码：换手机、卸载重装后找回自己的人生线
# 第一次看找回码时生成一个 10 位码，作为 Nakama 的 custom id 绑到当前账号上；
# 新手机上输入它，用 authenticate_custom 登回同一个账号（同一个 user_id，人生线都在）。
# ======================================================================

func _recovery_section() -> String:
	# 按「服务器 + 设备」分开存：同一台电脑用 --device= 开两个窗口测试时互不影响
	return _session_key()


func _saved_recovery() -> String:
	var f := ConfigFile.new()
	if f.load(RECOVERY_PATH) != OK:
		return ""
	return str(f.get_value(_recovery_section(), "code", ""))


func _save_recovery(code: String) -> void:
	var f := ConfigFile.new()
	f.load(RECOVERY_PATH)
	f.set_value(_recovery_section(), "code", code)
	SafeFile.save(f, RECOVERY_PATH)


static func _new_code() -> String:
	var s := ""
	for i in 10:
		s += CODE_ABC[randi() % CODE_ABC.length()]
	return s


## 我的找回码（没有就生成并绑定）。失败返回 ""
func recovery_code() -> String:
	var saved := _saved_recovery()
	if saved != "":
		return saved
	if not await _ensure_session():
		return ""
	var code := _new_code()
	var r = await client.link_custom_async(session, RECOVERY_PREFIX + code)
	if r.is_exception():
		failed.emit(_told("生成找回码失败", r.get_exception()))
		return ""
	_save_recovery(code)
	return code


## 新手机上输入旧手机的找回码
func recover(code: String) -> void:
	var c := code.strip_edges().to_upper().replace(" ", "")
	if c.length() != 10:
		recovered.emit(false, "找回码是 10 位")
		return
	if client == null and not await _ensure_session():
		recovered.emit(false, "连不上服务器")
		return
	var s = await client.authenticate_custom_async(RECOVERY_PREFIX + c, null, false)
	if s.is_exception():
		recovered.emit(false, _told("找回码不对", s.get_exception()))
		return
	session = s
	_save_session()
	_save_recovery(c)
	# 换了身份：socket 要用新会话重连
	if _want_online:
		_drop_socket()
		await _open_socket()
	recovered.emit(true, "找回来了")


# ======================================================================
# Socket
# ======================================================================

func connect_server() -> bool:
	_want_online = true
	status.emit("正在连接服务器……")
	var ok := await _open_socket()
	if ok:
		status.emit("已连接")
	return ok


func _open_socket() -> bool:
	if local != null:
		connected = not is_guest() or await local.reopen()
		_last_rx = ServerClock.local_now()
		if not connected and not _reconnecting:
			failed.emit("没连上那台手机。看看两台是不是在同一个 Wi‑Fi 里")
		return connected
	if not await _ensure_session():
		return false
	_drop_socket()
	socket = _nakama().create_socket_from(client)
	socket.received_match_state.connect(_on_match_state)
	socket.received_notification.connect(_on_notification)
	socket.closed.connect(_on_socket_closed)
	var mine = socket
	_opening = true
	var conn = await socket.connect_async(session, false, CONNECT_SECONDS)
	_opening = false
	if socket != mine:
		return connected  # 等的这会儿已经换了一条新连接（切后台回来、重连），以那条为准
	if not conn is Object or conn.is_exception():
		# 连到一半被打断时插件回的不是结果对象而是错误码（原来直接 conn.is_exception() 报错，大厅卡在「正在连接」）
		if not conn is Object:
			failed.emit("连接失败，再试一次")
			_drop_socket()
			return false
		failed.emit(_told("连接失败", conn.get_exception()))
		_drop_socket()
		return false
	connected = true
	_last_rx = ServerClock.local_now()
	return true


func _drop_socket() -> void:
	if local != null and match_id != "":
		local.leaveMatch()
	connected = false
	match_id = ""
	_joining = 0.0
	if socket == null:
		return
	var old = socket
	socket = null
	for pair in [["received_match_state", _on_match_state], ["received_notification", _on_notification], ["closed", _on_socket_closed]]:
		if old.is_connected(pair[0], pair[1]):
			old.disconnect(pair[0], pair[1])
	old.close()
	# 还在等这条连接回话的（进房、发消息）当场放掉。不放的话，网断得没声没响时回话永远不来，
	# 重连就停在「等进房」那一步，牌子上一直写着正在重连，再也回不去
	if old.has_method("_clear_requests"):
		old._clear_requests()


func _on_socket_closed() -> void:
	connected = false
	match_id = ""
	if _want_online:
		_reconnect()


func is_online() -> bool:
	if local != null:
		return connected
	return connected and socket != null and socket.is_connected_to_host()


## 断线重连：退避重试，直到连上或者玩家退出联机
func _reconnect() -> void:
	if _reconnecting or not _want_online:
		return
	_reconnecting = true
	_reconnect_said = ""
	_hurry = false
	connection_changed.emit(false)
	var attempt := 0
	var refused := 0
	while _want_online:
		var wait: float = BACKOFF[mini(attempt, BACKOFF.size() - 1)]
		attempt += 1
		var until := ServerClock.local_now() + wait * randf_range(1.0 - JITTER, 1.0 + JITTER)
		while _want_online and not _hurry and ServerClock.local_now() < until:
			await get_tree().process_frame
		if _hurry:  # 刚切回前台：马上试，试不成再从头一档等起
			_hurry = false
			attempt = 0
		if not _want_online:
			break
		if await _open_socket():
			var back := true
			if lifeline_id != "":
				back = await open_lifeline(lifeline_id, true)
			if back:
				_reconnecting = false
				connection_changed.emit(true)
				return
			# 连得上服务器、这条线却打不开（服务器那边出了毛病）：说一回能做什么，接着慢慢试
			refused += 1
			if refused == RECONNECT_REFUSED_SAY:
				failed.emit("这条人生线一时打不开，可以先回大厅，过一会儿再进")
	_reconnecting = false


## 退出联机（回到标题）：不再重连
func go_offline() -> void:
	_want_online = false
	lifeline_id = ""
	waiting_lifeline = ""
	_drop_socket()
	if is_guest():
		local.close()


func _process(delta: float) -> void:
	if _joining > 0.0 and ServerClock.local_now() - _joining > JOIN_SECONDS:
		# 连接看着还开着，进房却没有回音（刚连上又没信号了）：这条不要了，重来
		_joining = 0.0
		_drop_socket()
		_reconnect()
		return
	if not _want_online or _reconnecting:
		return
	if local != null:
		_drain_local()
		if is_guest() and connected:
			_guest_tick(delta)
		if lan and waiting_lifeline != "" and match_id == "" and connected and not _fetching:
			_wait_timer += delta
			if _wait_timer >= 1.0:
				_wait_timer = 0.0
				_poll_waiting()
		return
	if match_id != "" and connected:
		_ping_timer += delta
		if _ping_timer >= PING_INTERVAL:
			_ping_timer = 0.0
			_send(Op.PING, {"t": Time.get_ticks_msec()})
		if ServerClock.local_now() - _last_rx > WATCHDOG_SECONDS:
			# 手机切网络、进电梯时 socket 不一定会报 closed，看门狗兜底
			_drop_socket()
			_reconnect()
			return
	if waiting_lifeline != "" and match_id == "" and connected and not _fetching:
		_wait_timer += delta
		if _wait_timer >= WAIT_POLL_SECONDS:
			_wait_timer = 0.0
			_poll_waiting()


## 坐在别人城里：隔一会儿量一下来回，那台手机没声了就照断线办
func _guest_tick(delta: float) -> void:
	_ping_timer += delta
	if _ping_timer >= PING_INTERVAL and match_id != "":
		_ping_timer = 0.0
		_send(Op.PING, {"t": Time.get_ticks_msec()})
	if not local.alive() or match_id != "" and ServerClock.local_now() - _last_rx > HOST_BUSY_SECONDS:
		local.close()
		_on_socket_closed()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_slept_at = Time.get_unix_time_from_system()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		var slept := Time.get_unix_time_from_system() - _slept_at if _slept_at > 0.0 else 0.0
		_slept_at = 0.0
		if _reconnecting and slept > RESUME_STALE_SECONDS:
			_hurry = true
			if _joining > 0.0:
				_drop_socket()  # 睡前发出去的那一回，回话多半丢了
			return
		if not _want_online or _reconnecting or _opening or socket == null:
			return  # 刚开窗口 / 刚装好那一下常会连着来一个 FOCUS_IN，正在连就别把它掐了重来
		# 睡着的时候钟不走，光看「多久没收到消息」会以为刚收到过：拿墙上的钟再对一遍
		var stale := match_id != "" and maxf(slept, ServerClock.local_now() - _last_rx) > RESUME_STALE_SECONDS
		if stale or not socket.is_connected_to_host():
			_drop_socket()
			_reconnect()


# ======================================================================
# RPC：配对、打开、列表
# ======================================================================

func _rpc(id: String, payload: Dictionary) -> Variant:
	if local != null:
		var r: Variant = JSON.parse_string(str(await local.rpcCall(id, JSON.stringify(payload))))
		if r is Dictionary and r.has("__error"):
			failed.emit(str(r.__error))
			return null
		return r
	if not await _ensure_session():
		return null
	var res = await client.rpc_async(session, id, JSON.stringify(payload))
	if res.is_exception():
		var text := _err_text(res.get_exception())
		# 重连时每回重试都失败，同一句只说一回（原来每 10 秒弹一次，一直盖在地图上）
		if not _reconnecting or text != _reconnect_said:
			_reconnect_said = text if _reconnecting else ""
			failed.emit(text)
		return null
	return JSON.parse_string(res.payload)


## solo：一个人过，对门由电脑陪着（服务器上的 pal.ts；网页版是页面里的 web/local.js）。partner 是给对门起的名字，
## role 是一个人过时你当谁（"mei" 是当梅；旧服务器不认，照旧给青，以快照里的 you 为准）
func create_lifeline(player_name: String, solo := false, partner := "", role := "qing") -> void:
	var payload := {"name": player_name}
	if solo and role == "mei":
		payload["role"] = role
	if solo and (local == null or RulesBox.available()):
		payload["solo"] = true
		if partner != "":
			payload["partner"] = partner
		if OS.get_environment("TONGSUI_PILOT") == "1":
			payload["pilot"] = true  # 真机自动试玩（只有开了 TONGSUI_DEBUG 的服务器认）
	var r = await _rpc("lifeline_create", payload)
	if r != null and (is_local() or r.get("solo") == true):
		# 单机 / 一个人过：对门已经在屋里了，直接进屋投胎
		_remember(str(r.lifelineId))
		await open_lifeline(str(r.lifelineId))
		return
	if r != null:
		if lan:
			_open_gates()
			RulesLan.the().waiting_code = str(r.code)
		waiting_lifeline = str(r.lifelineId)
		_remember(waiting_lifeline)
		created.emit(r.code, r.lifelineId)
		if solo and local == null:
			# 服务器还是旧的，不认「一个人过」：开出来的是一条等人的线，照联机那样给配对码
			failed.emit("服务器还没更新到能一个人过的版本，这条线先等 TA 输配对码")


func join_lifeline(code: String, player_name: String) -> void:
	if code.length() != 6:
		failed.emit("配对码是 6 位")
		return
	var r = await _rpc("lifeline_join", {"code": code.to_upper(), "name": player_name})
	if r != null:
		await open_lifeline(r.lifelineId)


func list_lifelines() -> void:
	var r = await _rpc("lifeline_list", {})
	if r != null:
		lifelines.emit(r.get("lifelines", []))


## 打开一条人生线并进入它的房间。quiet = 重连时用，不发 opened（界面不用跳）
func open_lifeline(id: String, quiet := false) -> bool:
	_open_gates()
	var r = await _rpc("lifeline_open", {"lifelineId": id, "protocol": Op.VERSION})
	if r == null:
		return false
	if not await _check_versions(r):
		return false
	_remember(id)
	if r.get("matchId") == null:
		waiting_lifeline = id
		_wait_timer = 0.0
		if not quiet:
			opened.emit(r)
		status.emit("等 TA 输入配对码……")
		return true
	waiting_lifeline = ""
	# 配对通知和大厅轮询可能先后进同一间房，慢的那回在玩家走出几十步后才回来。
	# Nakama 不会再调 matchJoin。服务器还记着上次的 MOVE 序号，客户端也得接着数，
	# 否则新脚步全被当成旧包扔掉。换房或断线（match_id 已清空）才重置。
	if match_id != "" and str(r.matchId) == match_id:
		return true
	if not quiet:
		opened.emit(r)
	if socket == null and local == null:
		return false
	# 先把房间记下来再进：服务器的进房快照可能比 join 的回执先到，
	# 界面收到快照马上要发消息（比如确认投胎），这时 match_id 必须已经有了
	lifeline_id = id
	_world = {}
	_await_snapshot = true
	match_id = str(r.matchId)
	_last_rx = ServerClock.local_now()
	_ping_timer = PING_INTERVAL  # 进房立刻测一次延迟
	_move_seq = 0
	_move_history.clear()
	clock.reset()
	# 进房时报上安装包的协议版本：服务器据此知道哪些新消息能发给这个连接，也告诉对门
	if local != null:
		if not bool(await local.joinMatch(match_id, JSON.stringify({"protocol": str(Op.VERSION)}))):
			match_id = ""
			failed.emit("进入房间失败")
			return false
		return true
	var mine = socket
	_joining = ServerClock.local_now()
	var m = await socket.join_match_async(r.matchId, {"protocol": str(Op.VERSION)})
	if socket != mine:
		return false  # 等的这会儿这条连接已经不要了，谁换的谁接着进房
	_joining = 0.0
	if m.is_exception():
		match_id = ""
		failed.emit(_told("进入房间失败", m.get_exception()))
		return false
	return true


## 进房间前对版本：协议太旧的服务器不进；内容和手里的不一样就换成服务器这一版
func _check_versions(r: Dictionary) -> bool:
	server_protocol = int(r.get("protocol", 0))
	if server_protocol < Op.MIN_SERVER:
		failed.emit("服务器的版本太旧了，和这个安装包对不上，需要先更新服务器")
		return false
	var want := str(r.get("content", ""))
	if want == "" or want == content_version:
		return true
	# 已经有一份在取：等它取完再对一遍，别再起一份。等配对的时候通知和每 5 秒一问都会走到这里，
	# 几份六十来块的下载抢一台服务器，越取越慢，进不了房间
	if _fetching:
		await _fetched
		return await _check_versions(r)
	var c := ContentStore.load_cached(want)
	if c.is_empty():
		status.emit("正在更新剧情……")
		_fetching = true
		c = await _download_content(want)
		_fetching = false
		_fetched.emit.call_deferred()
	if c.is_empty():
		failed.emit("剧情更新没下载下来，等一会儿再试")
		return false
	content_version = want
	content_updated.emit(c)
	return true


## 分块取服务器的内容，拼完整、版本对得上才算数
func _download_content(want: String) -> Dictionary:
	var text := ""
	for i in 200:  # 一块约 4.8 万字符，整份内容几块就取完；上限只是防服务器乱回
		var part = await _rpc("content_get", {"offset": text.length()})
		if not part is Dictionary or str(part.get("version", "")) != want:
			return {}  # 取到一半服务器又换了内容：下次重连再来
		var chunk := str(part.get("chunk", ""))
		text += chunk
		if bool(part.get("done", false)):
			break
		if chunk.is_empty():
			return {}
	var c := ContentStore.parse(text, want)
	if not c.is_empty():
		ContentStore.save_cache(text)
	return c


func _poll_waiting() -> void:
	var id := waiting_lifeline
	var r = await _rpc("lifeline_open", {"lifelineId": id, "protocol": Op.VERSION})
	if r != null and r.get("matchId") != null and waiting_lifeline == id:
		if lan:
			RulesLan.the().waiting_code = ""
		partner_joined.emit(id, "")
		await open_lifeline(id)


func _on_notification(n) -> void:
	var content: Variant = JSON.parse_string(str(n.content))
	if not content is Dictionary:
		return
	var id := str(content.get("lifelineId", ""))
	if int(n.code) == Op.NOTIFY_PARTNER_JOINED and id == waiting_lifeline and match_id == "":
		# TA 输入了配对码：直接进房间开始投胎
		partner_joined.emit(id, str(content.get("name", "")))
		await open_lifeline(id)


func _remember(id: String) -> void:
	var f := ConfigFile.new()
	f.load(LAST_PATH)
	f.set_value(_session_key(), "last", id)
	SafeFile.save(f, LAST_PATH)


## 上次玩的人生线（大厅里放在最上面）
func last_lifeline() -> String:
	var f := ConfigFile.new()
	if f.load(LAST_PATH) != OK:
		return ""
	return str(f.get_value(_session_key(), "last", ""))


# ======================================================================
# 房间消息
# ======================================================================

func _send(op: int, body: Dictionary) -> void:
	if local != null:
		if match_id != "":
			local.sendMsg(op, JSON.stringify(body))
		return
	if match_id != "" and socket != null and connected:
		socket.send_match_state_async(match_id, op, JSON.stringify(body))


func reroll() -> void:
	_send(Op.ROLL, {"reroll": true})


func confirm_roll() -> void:
	_send(Op.ROLL, {"confirm": true})


## 上报自己的位置，带递增序号；服务器在 WORLD 里回「处理到第几条」，用来校正
func move(pos: Vector2) -> void:
	if match_id == "" or not connected or _await_snapshot:
		return
	_move_seq += 1
	var p := Vector2(snappedf(pos.x, 1.0), snappedf(pos.y, 1.0))
	_move_history[_move_seq] = p
	if _move_history.size() > 64:
		var drop := []
		for k in _move_history:
			if int(k) <= _move_seq - 64:
				drop.append(k)
		for k in drop:
			_move_history.erase(k)
	_send(Op.MOVE, {"x": p.x, "y": p.y, "seq": _move_seq})


## 走着玩的报城图上的位置（server/src/city.ts）：往东、往北、离地几米，朝哪。横版的 x、y 不带，服务器就不动它
## 都是 [往东, 往北, 离地, 朝哪]，后头跟着在哪一块；ta 是电脑陪着的那个走到哪儿了（一个人过才带，别的时候空着）
func send_city(me: Array, area: String, sky: String, ta := [], ta_area := "", under := [], own := false) -> void:
	if _await_snapshot:
		return
	_move_seq += 1
	var body := {"c": me, "b": area, "sky": sky, "seq": _move_seq}
	if not ta.is_empty():
		body["t"] = ta
		body["tb"] = ta_area
	if not under.is_empty():
		body["u"] = under
	if own:
		body["o"] = true
	_send(Op.MOVE, body)


func last_move_seq() -> int:
	return _move_seq


## 服务器处理第 seq 条 MOVE 时，我本地上报的位置（没有就返回 null）
func sent_position(seq: int) -> Variant:
	var p: Variant = _move_history.get(seq)
	for k in _move_history.keys():
		if int(k) < seq:
			_move_history.erase(k)
	return p


## once：做一回、当场结算（协议 7）；false 是「做到点」，把这一段剩下的时间整段押上
func act(spot_id: String, once := false, action := "") -> void:
	var body := {"spot": spot_id}
	if once:
		body["once"] = true
	if action != "":
		body["action"] = action
	_send(Op.ACT, body)


func choose(option_id: String) -> void:
	_send(Op.CHOOSE, {"optionId": option_id})


## 回话：补答影子替我选过的那件事（turn 是那天的序号）。option_id 留空是「不提了」
func echo(turn: int, option_id := "") -> void:
	_send(Op.ECHO, {"turn": turn, "optionId": option_id if option_id != "" else null})


## 这一段歇着：不做正经事，等这一段过去
func pass_slot() -> void:
	_send(Op.PASS, {})


## 走出口（门、楼梯、街口）。带上最后一条 MOVE 的序号：路上还没到的旧 MOVE 是上一张图里的横坐标，服务器不再拿来挪人
func exit(exit_id: String) -> void:
	_send(Op.EXIT, {"exit": exit_id, "seq": _move_seq})


## 改主意：撤回这一段定下的事（还没开始过的）
func cancel_slot() -> void:
	_send(Op.CANCEL, {})


## 投胎时挑一件老物件带上；留空是放下不带
func pick_heirloom(heirloom_id := "") -> void:
	_send(Op.ROLL, {"heirloom": heirloom_id if heirloom_id != "" else null})


## 一世走完以后：再来一世（yes 为 false 是收回）。两个人都点了，服务器会发来新一世的快照
func again(yes := true) -> void:
	_send(Op.AGAIN, {"yes": yes})


func can_emote() -> bool:
	return server_protocol >= Op.EMOTE_SINCE


func send_emote(kind: String) -> void:
	if can_emote():
		_send(Op.EMOTE, {"kind": kind})


## 伸手拉钩（服务器 promise.ts）：id 是伸哪一个，留空是把手收回去。摆着钩（WORLD 的 promise.offer）的时候才发
func send_promise(promise_id := "") -> void:
	_send(Op.PROMISE, {"id": promise_id if promise_id != "" else null})


## 封着的一行字（服务器 sealed.ts）：写上，封死
func seal_line(kind: String, text: String) -> void:
	_send(Op.SEALED, {"k": kind, "text": text})


## 拆开对方写的那张；n 是哪一世写的
func read_line(kind: String, n: int) -> void:
	_send(Op.SEALED, {"k": kind, "n": n, "read": true})


## 有张纸摊在眼前（写字、拆信）：日子停着等
func hold_line(on: bool) -> void:
	_send(Op.SEALED, {"hold": on})


## 投胎推门：我按着、松手了（快照的 home.gate 为真才发）
func send_gate(on: bool) -> void:
	_send(Op.GATE, {"on": on})


## 过了一道坎，挑一个习惯（服务器 habit.ts）。摆着（WORLD 的 habits.offer）的时候才发
func send_habit(habit_id: String) -> void:
	_send(Op.HABIT, {"id": habit_id})


## 合影（服务器 photo.ts）：叫 TA 一起 {ask 姿势}、点头摇头 {yes}、按了快门 {film}
func send_photo(body: Dictionary) -> void:
	_send(Op.PHOTO, body)


## 心思（服务器 focus.ts）：定一个 {id}、开关 {on}、这一段归我 {mine}、过去找 TA {join}、先别走 {hold}
func send_focus(body: Dictionary) -> void:
	_send(Op.FOCUS, body)


## 要两个人同时动手的事：攥住一头（0 / 1），-1 是松手
func tandem_grip(end: int) -> void:
	_send(Op.TANDEM, {"grip": end if end >= 0 else null})


## 两个人一起走（duet/walk_ui.gd）。WORLD 里有 walk 的时候才发
func walk(body: Dictionary) -> void:
	if body.has("go"):
		body["seq"] = last_move_seq()   # 走之前路上那几条 MOVE 别把人又拽回来（同出口）
	_send(Op.WALK, body)


## 插一手（duet/aside_ui.gd）。事件里带着 aside 的时候才发
func aside(body: Dictionary) -> void:
	_send(Op.ASIDE, body)


## 商量着来（duet/talk_ui.gd）：{ready} 我认得 | {point} 指一项 | {give} 听你的 | {fist} 猜拳 | {say} 半句话递过去 | {hold, sly} 出什么 | {cry} 赖皮。WORLD 里有 talk 才发
func talk(body: Dictionary) -> void:
	_send(Op.TALK, body)


## 拼一片天（duet/side_ui.gd）：点开了才发
func side(body: Dictionary) -> void:
	_send(Op.SIDE, body)


## 爱好（pursuit/free_ui.gd）：{do, way, duo?} 开始做、换一样 | {stop} | {go: true|false} 接着往前过、算了 | {stay} 再待三天 | {spd} 快慢。WORLD 里有 free 才发
func pursuit(body: Dictionary) -> void:
	_send(Op.PURSUIT, body)


## 双人戏里手上的一下（duet/duo_ui.gd）。事件里带着 duo 的时候才发
func duo(body: Dictionary) -> void:
	_send(Op.DUO, body)


## 点一下。带上这一下的时刻（估的房间钟，秒）：服务器按它比两个人的第三下，不被每秒十跳量成 100 毫秒一格
func tandem_tap() -> void:
	var body := {"tap": true}
	if clock.is_ready():
		body["t"] = clock.server_now()
	_send(Op.TANDEM, body)


## 敲三下（服务器 knock.ts）：第几下（0 到 2）、离头一下多少毫秒。节奏由手机量，路上慢一点不走样
func knock(i: int, offset_ms: int) -> void:
	_send(Op.KNOCK, {"i": i, "o": offset_ms})


## 定暗号的台子摆出来了：告诉对门，也让电脑那一位知道该 TA 听着了
func knock_ready() -> void:
	_send(Op.KNOCK, {"ready": true})


## 留一天（服务器 keep.ts）：第几章，留的是第几个日子
func keep_day(ch: int, turn: int) -> void:
	_send(Op.KEEP, {"ch": ch, "turn": turn})


## 性子（服务器 nature.ts）：几岁那一回，说 TA 是哪一样
func say_nature(at: int, word: String) -> void:
	_send(Op.NATURE, {"at": at, "word": word})


## 起外号（服务器 nick.ts）：{n} 起一个 | {n: null} 先不起、还这么叫 | {yes} 点头、不许叫
func nick(body: Dictionary) -> void:
	_send(Op.NICK, body)


## 背后贴条（服务器 back.ts）：{ink} 贴上去 | {feel: true} 摸摸后背
func back(body: Dictionary) -> void:
	_send(Op.BACK, body)


## 亲口告诉 TA（服务器 tell.ts）：{hi: true} 我这台懂 | {how} 怎么说 | {take} 怎么接
func tell(body: Dictionary) -> void:
	_send(Op.TELL, body)


## 住户本：读这条人生线上走完的某一世（服务器挑过的那几样）。
## 读不到就发 null，不弹错：老服务器没有这个接口，界面照着快照里的小传画就行
func fetch_past(life_no: int) -> void:
	var page: Variant = null
	if local != null and lifeline_id != "":
		var lr: Variant = JSON.parse_string(str(await local.rpcCall("lifeline_past", JSON.stringify({"lifelineId": lifeline_id, "life": life_no}))))
		if lr is Dictionary and lr.get("past") is Dictionary:
			page = lr.past
	elif lifeline_id != "" and client != null and await _ensure_session():
		var res = await client.rpc_async(session, "lifeline_past", JSON.stringify({"lifelineId": lifeline_id, "life": life_no}))
		if not res.is_exception():
			var r: Variant = JSON.parse_string(res.payload)
			if r is Dictionary and r.get("past") is Dictionary:
				page = r.past
	past_life.emit(life_no, page)


## 服务器懂不懂传承（老物件、再来一世）。连着旧服务器时界面不给按钮，而不是点了报错
func server_has_legacy() -> bool:
	return server_protocol >= Op.LEGACY_SINCE


## 服务器认不认点位菜单（ACT 带 action）。旧服务器只做菜单头一件，界面就不摆别的选项
func server_has_menu() -> bool:
	return server_protocol >= Op.MENU_SINCE


## 把收到的 WORLD 补成完整的一份。协议 9 起服务器只发和上一回不一样的那几栏（带 dl），并到手里那份上；
## 不带 dl 的是整份（旧服务器回回都是；新服务器在进房头一回、每五秒、有人重连时发），直接换掉手里那份。
## 交出去的是拷贝：收的人怎么改都碰不到手里这份。空的表示这一条不往外交
func _world_whole(data: Dictionary) -> Dictionary:
	if not data.has("dl"):
		_world = data
	else:
		if _world.is_empty():
			return {}  # 还没见过整份（不该有：进门以后服务器头一回一定发整份）。缺栏的一份交出去会被当成「事件没了」，不交，五秒内会来整份
		data.erase("dl")
		_world.merge(data, true)
	return _world.duplicate(true)


func _on_match_state(state) -> void:
	_on_message(int(state.op_code), str(state.data))


## 单机：把页面里攒下的消息取过来，照联机收到的一样处理
func _drain_local() -> void:
	var text := str(local.drain())
	if text == "" or text == "<null>":
		return
	var batch: Variant = JSON.parse_string(text)
	if not batch is Array:
		return
	for m in batch:
		if m is Dictionary:
			_on_message(int(m.get("op", 0)), str(m.get("data", "")))


func _on_message(op: int, text: String) -> void:
	_last_rx = ServerClock.local_now()
	var data: Variant = JSON.parse_string(text)
	if not data is Dictionary:
		return
	if op == Op.WORLD:
		if data.has("tick"):
			clock.observe(int(data.tick))
		var whole := _world_whole(data)
		if not whole.is_empty():
			_await_snapshot = false  # 服务器总是先发快照再发 WORLD；万一没等到快照，也别一直不报位置
			world_state.emit(whole)
	elif op == Op.PONG:
		rtt_ms = float(Time.get_ticks_msec() - int(data.get("t", 0)))
		if data.has("tick"):
			clock.observe(int(data.tick))
	elif op == Op.SNAPSHOT:
		if data.has("tick"):
			clock.observe(int(data.tick))
		_await_snapshot = false
		snapshot.emit(data)
	elif op == Op.ROLL_STATE:
		roll_state.emit(data)
	elif op == Op.EVENT:
		event_started.emit(data)
	elif op == Op.LOG:
		log_entries.emit(data)
	elif op == Op.PRESENCE:
		presence.emit(data)
	elif op == Op.AGAIN:
		again_state.emit(data)
	elif op == Op.EMOTE:
		emote_received.emit(data)
	elif op == Op.PHOTO:
		photo_film.emit(data)
	elif op == Op.GATE:
		gate_pushed.emit(data)
	elif op == Op.TANDEM:
		tandem_beat.emit(data)
	elif op == Op.KNOCK:
		knock_heard.emit(data)
	elif op == Op.NATURE:
		nature_changed.emit(data)
	elif op == Op.NICK:
		nick_changed.emit(data)
	elif op == Op.BACK:
		back_beat.emit(data)
	elif op == Op.TELL:
		tell_changed.emit(data)
	elif op == Op.KEEP:
		keep_changed.emit(data)
	elif op == Op.SEALED:
		sealed_state.emit(data)
	elif op == Op.DUO:
		duo_beat.emit(data)
	elif op == Op.ASIDE:
		aside_beat.emit(data)
	elif op == Op.TALK:
		talk_state.emit(data)
	elif op == Op.SIDE:
		side_heard.emit(data)
	elif op == Op.PURSUIT:
		pursuit_heard.emit(data)
	elif op == Op.WALK:
		walk_beat.emit(data)
	elif op == Op.ERROR:
		failed.emit(str(data.get("message", "")))
