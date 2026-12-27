extends SceneTree
## 联机小零件的单测（不需要服务器）：godot --headless --path client -s res://tests/unit_net.gd

const SnapshotBuffer := preload("res://scripts/net/snapshot_buffer.gd")
const ServerClock := preload("res://scripts/net/server_clock.gd")
const Config := preload("res://scripts/net/config.gd")
const LifelineClient := preload("res://scripts/net/lifeline_client.gd")

class LocalRoom:
	var sent: Array = []

	func sendMsg(op: int, body: String) -> void:
		sent.append([op, JSON.parse_string(body)])


## 取剧情要好几帧的：数一共起了几份
class SlowContent extends LifelineClient:
	var asked := 0
	var broken := 0   ## 头几份取不下来

	func _download_content(want: String) -> Dictionary:
		asked += 1
		for i in 5:
			await get_tree().process_frame
		if asked <= broken:
			return {}
		return {"version": want}


var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	# 插值：两帧之间匀速
	var b = SnapshotBuffer.new()
	b.push(1.0, Vector2(0, 0))
	b.push(1.2, Vector2(60, 0))
	b.push(1.4, Vector2(120, 0))
	check(b.sample(1.1).is_equal_approx(Vector2(30, 0)), "两帧中间取中点")
	check(b.sample(1.3).is_equal_approx(Vector2(90, 0)), "第二段中点")
	check(b.sample(0.5).is_equal_approx(Vector2(0, 0)), "早于第一帧取第一帧")
	# 外推最多 0.25 秒
	check(b.sample(1.5).is_equal_approx(Vector2(150, 0)), "晚到时按速度外推")
	check(b.sample(9.0).is_equal_approx(Vector2(195, 0)), "外推有上限")
	# 乱序旧帧丢掉
	b.push(1.3, Vector2(999, 0))
	check(b.sample(1.3).is_equal_approx(Vector2(90, 0)), "乱序帧不进缓冲")
	# 瞬移不插值
	b.push(1.6, Vector2(2000, 0))
	check(b.sample(1.5).is_equal_approx(Vector2(2000, 0)), "跳太远直接到位")

	# 时钟：跟随 tick，抖动不跳
	var c = ServerClock.new()
	c.observe(100, 50.0)            # 服务器 10 秒，本地 50 秒
	check(absf(c.server_now(50.0) - 10.0) < 0.001, "第一次直接对齐")
	c.observe(102, 50.25)           # 晚到 0.05 秒的包
	check(absf(c.server_now(50.25) - 10.25) < 0.05, "小抖动平滑")
	c.observe(500, 51.0)            # 服务器重启之类的大跳
	check(absf(c.server_now(51.0) - 50.0) < 0.001, "大偏差直接跳")

	# 服务器地址解析
	var d: Dictionary = Config.parse_address("192.168.1.5")
	check(d.host == "192.168.1.5" and d.port == 7350 and d.scheme == "http", "只填 IP")
	d = Config.parse_address("https://tongsui.example.com/")
	check(d.port == 443 and d.scheme == "https", "填域名")
	check(Config.parse_address("10.0.0.2:9000").port == 9000, "IP:端口")

	# 服务器的错给玩家看之前去掉 JS 的前缀和调用栈（11-28 真机：整段英文和 index.js 行号盖在地图上）
	var raw := "Error: 这条人生线暂时打不开：存档版本 99 比服务器支持的 12 新 at rpcLifelineOpen (index.js:71881:11(188))"
	check(LifelineClient.err_clean(raw) == "这条人生线暂时打不开：存档版本 99 比服务器支持的 12 新", "去掉 Error: 和调用栈：%s" % LifelineClient.err_clean(raw))
	check(LifelineClient.err_clean("Error: 人生线不存在 at rpcLifelineOpen (index.js:1:2(3))") == "人生线不存在", "中文原因留着")
	check(LifelineClient.err_clean("TypeError: Cannot read property 'x' of undefined at f (index.js:1:2(3))") == "服务器出了点小毛病，过一会儿再试", "只剩英文换人话")

	# WORLD 的增量（协议 9）：带 dl 的并到手里那份上，不带的是整份；交出去的是拷贝
	var lc = LifelineClient.new()
	var got: Array = []
	lc.world_state.connect(func(d: Dictionary) -> void: got.append(d))
	var Op = load("res://scripts/net/protocol.gd")
	lc._on_message(Op.WORLD, JSON.stringify({"tick": 10, "minute": 480, "actors": {"qing": {"x": 100}}, "goals": {"qing": {"id": "g1", "lines": [1, 2]}}, "event": null}))
	check(got.size() == 1 and int(got[0].tick) == 10 and str(got[0].goals.qing.id) == "g1", "整份照原样交出去")
	got[0].goals.qing.id = "改坏了"
	got[0].erase("actors")
	lc._on_message(Op.WORLD, JSON.stringify({"dl": 1, "tick": 12, "actors": {"qing": {"x": 130}}}))
	check(got.size() == 2 and int(got[1].tick) == 12 and int(got[1].actors.qing.x) == 130, "增量：变了的那几栏换上")
	check(str(got[1].goals.qing.id) == "g1" and int(got[1].minute) == 480 and got[1].has("event") and got[1].event == null, "增量：没带的栏还是上一份的，收的人改过也不串")
	check(not got[1].has("dl"), "dl 不往外交")
	lc._on_message(Op.WORLD, JSON.stringify({"dl": 1, "tick": 14, "event": {"eventId": "e1"}, "goals": {"qing": null}}))
	check(str(got[2].event.eventId) == "e1" and got[2].goals.qing == null and int(got[2].actors.qing.x) == 130, "增量：整栏换掉（包括换成空）")
	lc._on_message(Op.WORLD, JSON.stringify({"tick": 16, "minute": 481}))
	check(got.size() == 4 and not got[3].has("actors") and int(got[3].minute) == 481, "不带 dl 的是整份：手里那份整个换掉")
	lc._world = {}
	lc._on_message(Op.WORLD, JSON.stringify({"dl": 1, "tick": 18, "minute": 482}))
	check(got.size() == 4 and lc._world.is_empty(), "还没见过整份就来了增量：不往外交（缺栏的一份会被当成事件没了），也不当成整份记下")
	lc._on_message(Op.WORLD, JSON.stringify({"tick": 20, "minute": 483}))
	check(got.size() == 5 and int(got[4].minute) == 483, "整份来了接着交")
	# 街上打招呼：旧服不发；自己和对门都由服务器点名，不把手势当成 WORLD 存起来
	lc.local = LocalRoom.new()
	lc.match_id = "local-room"
	var gestures: Array = []
	lc.emote_received.connect(func(d: Dictionary) -> void: gestures.append(d))
	lc.server_protocol = Op.EMOTE_SINCE - 1
	lc.send_emote("wave")
	check(not lc.can_emote() and lc.local.sent.is_empty(), "旧服不发招手")
	lc.server_protocol = Op.VERSION
	lc.send_emote("beckon")
	check(lc.can_emote() and lc.local.sent == [[Op.EMOTE, {"kind": "beckon"}]], "只报手势")
	check(gestures.is_empty(), "等服务器回话才招手")
	lc._on_message(Op.EMOTE, JSON.stringify({"role": "mei", "kind": "beckon", "map": "street", "x": 130, "tick": 22}))
	check(gestures.size() == 1 and gestures[0].role == "mei" and gestures[0].map == "street", "招呼转交给场景")
	check(got.size() == 5 and int(lc._world.tick) == 20, "手势不混进 WORLD")
	lc.free()

	# 刚进房、快照还没到：不上报位置（断线时本地自己走出来的那一段，服务器没见过）
	lc = LifelineClient.new()
	lc.match_id = "m1"
	lc.connected = true
	lc.move(Vector2(100, 720))
	check(lc.last_move_seq() == 1, "平常：上报一回序号加一")
	lc._await_snapshot = true
	lc.move(Vector2(133, 720))
	lc.move(Vector2(166, 720))
	check(lc.last_move_seq() == 1 and lc.sent_position(2) == null, "进房以后快照没到：不上报")
	lc._on_message(Op.SNAPSHOT, JSON.stringify({"tick": 30, "you": "qing"}))
	lc.move(Vector2(199, 720))
	check(lc.last_move_seq() == 2 and lc.sent_position(2) == Vector2(199, 720), "快照到了接着报，报的是快照以后的位置")
	lc.free()

	_later.call_deferred()


## 要等几帧的
func _later() -> void:
	await process_frame
	await _lost_before_first_look()
	await _one_download()
	print("✓ 联机零件单测通过" if fails == 0 else "✗ %d 项失败" % fails)
	quit(1 if fails > 0 else 0)


## 重连刚发起就切了后台，回来头一眼看见的就是「已经断了」：也得有个回话。没有的话重连永远停在「等连上」那一步，
## 牌子上一直写着正在重连，再也回不去（12-24 两个模拟客户端撞上的）
func _lost_before_first_look() -> void:
	var tcp := TCPServer.new()
	tcp.listen(0, "127.0.0.1")
	var ad := NakamaSocketAdapter.new()
	ad.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(ad)
	var sock := NakamaSocket.new(ad, "127.0.0.1", tcp.get_local_port(), "ws")
	var said: Array = []
	var ask := func() -> void: said.append(await sock.connect_async(NakamaSession.new("a.e30.c"), false, 60))
	ask.call()
	for i in 20:
		await create_timer(0.02).timeout
		if tcp.is_connection_available():
			tcp.take_connection().disconnect_from_host()
	tcp.stop()
	await create_timer(0.1).timeout
	ad.process_mode = Node.PROCESS_MODE_INHERIT
	await create_timer(1.0).timeout
	check(said.size() == 1 and said[0].is_exception(), "连接在头一眼以前就断了：照样回话，不挂着")
	ad.queue_free()


## 等配对的时候，通知和每 5 秒一问会先后去开同一间房。剧情没更新完就只等那一份，别一人起一份抢着下
## （12-28 联机检查：起了八份，一分钟都没取完，超时）
func _one_download() -> void:
	var lc := SlowContent.new()
	root.add_child(lc)
	var updated: Array = []
	var said: Array = []
	lc.content_updated.connect(func(c: Dictionary) -> void: updated.append(c.version))
	var room := {"protocol": load("res://scripts/net/protocol.gd").VERSION, "content": "unit-net-none"}
	var ask := func() -> void: said.append(await lc._check_versions(room))
	for i in 3:
		ask.call()
		await process_frame
	for i in 20:
		await process_frame
	check(lc.asked == 1, "三回一起问，剧情只取一份（取了 %d 份）" % lc.asked)
	check(said == [true, true, true] and updated == ["unit-net-none"], "取完三回都放行，界面只换一回：%s %s" % [said, updated])

	lc.content_version = ""
	lc.asked = 0
	lc.broken = 1
	said.clear()
	for i in 2:
		ask.call()
		await process_frame
	for i in 30:
		await process_frame
	check(lc.asked == 2 and said == [false, true], "头一份没取下来，等着的那回接着取：%d %s" % [lc.asked, said])
	lc.free()
