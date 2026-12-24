extends Node
## 无头联机机器人：用游戏里真正的 lifeline_client.gd + world_view.gd 连真 Nakama，两个进程扮演两台手机。
##   青：godot --headless --path client res://tests/net_e2e.tscn -- --device=e2e-q --bot=qing --codefile=/tmp/code
##   梅：godot --headless --path client res://tests/net_e2e.tscn -- --device=e2e-m --bot=mei  --codefile=/tmp/code
## 一般用 tools/net_e2e.sh 一起启动。流程：
##   青开线写配对码 → 梅读码加入 → 青收到通知自动进屋 → 两人投胎 → 同框，各自走到地图上的一个点
##   （一落地先是头一回见面，两边都选了才走得动）
##   → 梅中途把 socket 硬断（模拟切网络），靠自动重连回来 → 两人互相看到对方停在对的位置
##   → 统计对方角色在画面上的移动是否平滑（插值缓冲）

const NetClient := preload("res://scripts/net/lifeline_client.gd")
const WorldView := preload("res://scripts/world/world_view.gd")
const WALK := 1300.0  ## 走这么远要好几秒：断线那一下得断在半路上

var bot := "qing"
var codefile := ""
var net
var world
var content: Dictionary = {}
var phase := "start"
var reconnects := 0
var lost := 0
var t0 := 0.0
var born := {}  ## 两人落地时站在哪儿（头一张进了人生的快照）
var met := false  ## 头一回见面过完了没有（一世的开头，docs/FOCUS.md 第 8 节）：没过完人走不动
var picked := ""  ## 那一回见面的 id：选过了
var landed: Dictionary = {}  ## 落地那张快照：见完面从它接着往下走
var remote_trace: Array = []  ## 对方在我画面上的位置（每帧）


func _arg(name: String, fallback := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.trim_prefix("--%s=" % name)
	return fallback


func _log(s: String) -> void:
	print("[%s %5.1fs] %s" % [bot, Time.get_ticks_msec() / 1000.0 - t0, s])


func _fail(s: String) -> void:
	_log("FAIL " + s)
	get_tree().quit(1)


func _ready() -> void:
	t0 = Time.get_ticks_msec() / 1000.0
	bot = _arg("bot", "qing")
	codefile = _arg("codefile", "/tmp/tongsui-e2e-code")
	content = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	get_tree().create_timer(90.0).timeout.connect(func(): _fail("超时，停在阶段 " + phase))
	net = NetClient.new()
	add_child(net)
	net.failed.connect(func(t): _log("net failed: " + t))
	net.snapshot.connect(_on_snapshot)
	net.world_state.connect(_on_world)
	net.partner_joined.connect(func(_id, n): _log("收到通知：%s 来了" % n))
	net.connection_changed.connect(_on_conn)
	if not await net.connect_server():
		_fail("连不上服务器 " + net.server_address())
		return
	_log("已连接 " + net.server_address())
	if bot == "qing":
		net.created.connect(func(code, _id):
			var f := FileAccess.open(codefile, FileAccess.WRITE)
			f.store_string(code)
			f.close()
			_log("开线，配对码 " + code))
		phase = "waiting"
		net.create_lifeline("机器人青")
	else:
		phase = "reading code"
		var code := ""
		for i in 200:
			if FileAccess.file_exists(codefile):
				code = FileAccess.get_file_as_string(codefile).strip_edges()
				if code.length() == 6:
					break
			await get_tree().create_timer(0.1).timeout
		_log("读到配对码 " + code)
		DirAccess.remove_absolute(codefile)
		net.join_lifeline(code, "机器人梅")


func _on_conn(online: bool) -> void:
	if online:
		reconnects += 1
		_log("自动重连成功")
	else:
		lost += 1
		_log("连接断了，开始重连")


func _on_snapshot(d: Dictionary) -> void:
	var ph := str(d.life.phase)
	_log("快照 phase=%s you=%s online=%s" % [ph, d.you, d.online])
	if ph == "roll":
		phase = "roll"
		net.confirm_roll()
	elif ph == "life":
		if not met:
			phase = "头一回见面"
			landed = d
			return
		if born.is_empty():
			for role in ["qing", "mei"]:
				var a: Dictionary = d.life.world.actors[role]
				born[role] = Vector2(float(a.x), float(a.y))
		if world == null:
			world = WorldView.new()
			add_child(world)
			world.setup(content, str(d.you), d.names)
			world.net = net
			world.move_report.connect(func(p): net.move(p))
			phase = "life"
			_play()
		world.apply_snapshot_actors(d.life.world.actors)
		world.me().walk_target = _target()  # 重连快照会把人放回服务器位置，接着走


func _on_world(d: Dictionary) -> void:
	if not met:
		_meet(d)
		return
	if world != null:
		world.apply_world(d)


## 头一回见面：选头一项。两边都选完、事收了，从这会儿站的地方开始走
func _meet(d: Dictionary) -> void:
	var ev = d.get("event")
	if ev is Dictionary:
		if picked != str(ev.eventId):
			picked = str(ev.eventId)
			for e: Dictionary in content.story.events:
				if str(e.id) == picked:
					net.choose(str(e.options[0].id))
	elif picked != "":
		met = true
		_log("头一回见面过完了：" + picked)
		landed.life.world.actors = d.actors.duplicate(true)
		_on_snapshot(landed)


## 各走到哪儿。投胎分住处：两家都在老楼，就在楼里碰头、各站一边；不在老楼的，在自己家那张图里走一样远。
## 人只左右走，y 就是落地的那一层。图是抽出来的，所以从快照里读，不写死
func _target_of(role: String) -> Vector2:
	var at: Vector2 = born[role]
	var sc := _scene_at(at)
	if str(sc.id) == "building":
		return Vector2(1500.0 if role == "qing" else 1720.0, at.y)
	var right := at.x < float(sc.width) * 0.5
	return Vector2(clampf(at.x + (WALK if right else -WALK), 200.0, float(sc.width) - 200.0), at.y)


func _scene_at(at: Vector2) -> Dictionary:
	var best: Dictionary = content.map.scenes[0]
	for sc: Dictionary in content.map.scenes:
		if float(sc.top) <= at.y and float(sc.top) >= float(best.top):
			best = sc
	return best


func _target() -> Vector2:
	return _target_of(bot)


## 到没到：横着差多少（人只左右走）；竖着只要还在同一层（脚底和地面线差几个像素是画法，不是位置）
func _near(pos: Vector2, target: Vector2, tolerance: float) -> bool:
	return absf(pos.x - target.x) <= tolerance and absf(pos.y - target.y) <= 40.0


func _other() -> String:
	return "mei" if bot == "qing" else "qing"


func _play() -> void:
	world.me().walk_target = _target()
	_log("走向 %s" % _target())
	await get_tree().create_timer(2.0).timeout
	if bot == "qing":
		# 配对通知和轮询都进屋：第二回慢了几秒，青已经在走。移动序号不能倒退。
		var seq := int(net.last_move_seq())
		if not await net.open_lifeline(net.lifeline_id) or seq < 1 or net.last_move_seq() < seq:
			return _fail("同一连接重复进屋，移动序号丢了")
		_log("同一间房再开一回，移动序号接着数")
	else:
		_log("硬断 socket（模拟切网络）")
		net.socket.close()  # 不走 go_offline：要靠 closed 信号自己连回来
	await get_tree().create_timer(14.0).timeout
	_check()


func _process(_delta: float) -> void:
	if world != null and phase == "life":
		var o = world.actors[_other()]
		remote_trace.append(o.position)


func _check() -> void:
	var me = world.me()
	var other = world.actors[_other()]
	var other_target := _target_of(_other())
	_log("我在 %s（目标 %s），画面里 TA 在 %s（TA 的目标 %s）" % [me.position.round(), _target(), other.position.round(), other_target])
	if not _near(me.position, _target(), 12.0):
		return _fail("自己没走到")
	if not _near(other.position, other_target, 30.0):
		return _fail("看到的 TA 不在 TA 该在的地方")
	if bot == "mei" and (lost < 1 or reconnects < 1):
		return _fail("应该断过一次并自动连回来")
	# 平滑度：对方走动时每帧位移的抖动（帧间位移的标准差 / 均值），越小越匀速
	var steps: Array = []
	for i in range(1, remote_trace.size()):
		var d: float = remote_trace[i].distance_to(remote_trace[i - 1])
		if d > 0.05 and d < 100.0:
			steps.append(d)
	var mean := 0.0
	for s in steps:
		mean += s
	mean /= maxf(steps.size(), 1)
	var v := 0.0
	for s in steps:
		v += (s - mean) * (s - mean)
	var cv := sqrt(v / maxf(steps.size(), 1)) / maxf(mean, 0.001)
	_log("对方移动 %d 帧，平均每帧 %.2f px，抖动系数 %.2f；RTT %d ms；断线 %d 次，重连 %d 次" % [steps.size(), mean, cv, int(net.rtt_ms), lost, reconnects])
	_log("PASS")
	# 等对方也检查完再走，别让自己下线影响 TA 的检查
	await get_tree().create_timer(3.0).timeout
	net.go_offline()
	get_tree().quit(0)
