extends Node
## 信号不好的一局：一个人过（对门是服务器上的电脑），中间隔着一条会使坏的网线（tools/flaky_proxy.mjs），
## 一种一种坏法来一遍，每回都得自己连回来，人生线还是那一条，日子没倒着走。一般用 tools/weak_net.sh 起。
##   godot --headless --path client res://tests/weak_net.tscn -- --server=http://127.0.0.1:7360 --control=127.0.0.1:7361 --device=weak-1

const NetClient := preload("res://scripts/net/lifeline_client.gd")

var net
var control := "127.0.0.1:7361"
var online := true
var snaps := 0
var turn := -1
var minute := -1.0
var line := ""
var t0 := 0.0
signal got_life


func _log(s: String) -> void:
	print("[%5.1fs] %s" % [Time.get_ticks_msec() / 1000.0 - t0, s])


func _fail(s: String) -> void:
	_log("FAIL " + s)
	get_tree().quit(1)


func _mode(m: String) -> void:
	var h := HTTPRequest.new()
	add_child(h)
	h.request("http://%s/?mode=%s" % [control, m])
	await h.request_completed
	h.queue_free()


func _ready() -> void:
	t0 = Time.get_ticks_msec() / 1000.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--control="):
			control = a.trim_prefix("--control=")
	get_tree().create_timer(110.0).timeout.connect(func(): _fail("超时"))
	await _mode("ok")
	net = NetClient.new()
	add_child(net)
	net.failed.connect(func(t): _log("net：" + t))
	net.connection_changed.connect(func(on: bool): online = on)
	net.snapshot.connect(_on_snapshot)
	net.world_state.connect(func(d: Dictionary): minute = float(d.get("minute", minute)))
	if not await net.connect_server():
		return _fail("连不上")
	net.create_lifeline("信号不好的人", true, "电脑")
	await got_life
	await get_tree().create_timer(1.0).timeout
	line = net.lifeline_id
	_log("进了人生，开始使坏")
	# 一：掉进黑洞六秒。看门狗发现，连几回连不上，信号回来就该回来
	await _round("黑洞", "hole", 10.0, 14.0)
	# 二：握手过了就没回音，进房的请求石沉大海
	await _round("进房没回音", "deaf", 22.0, 14.0)
	# 三：当场掐断
	await _round("掐断", "cut", 3.0, 8.0)
	# 四：切后台三分钟，回来时老连接已经死了：不等看门狗，马上换一条
	await _mode("hole")
	net.notification(NOTIFICATION_APPLICATION_PAUSED)
	net._slept_at -= 180.0
	await _mode("ok")
	var had := snaps
	var at := Time.get_ticks_msec()
	net.notification(NOTIFICATION_APPLICATION_RESUMED)
	while snaps == had or not online:
		await get_tree().process_frame
	var took := (Time.get_ticks_msec() - at) / 1000.0
	_log("切回前台 %.1f 秒后回到人生里" % took)
	if took > 3.0:
		return _fail("切回前台太慢")
	# 五：断着的时候切后台又回来：别接着数退避，马上试
	await _mode("cut")
	while online:
		await get_tree().process_frame
	await get_tree().create_timer(9.0).timeout  # 退避已经数到八秒那一档
	net.notification(NOTIFICATION_APPLICATION_PAUSED)
	net._slept_at -= 60.0
	await _mode("ok")
	at = Time.get_ticks_msec()
	net.notification(NOTIFICATION_APPLICATION_RESUMED)
	while not online:
		await get_tree().process_frame
	took = (Time.get_ticks_msec() - at) / 1000.0
	_log("断着的时候切回前台，%.1f 秒连回来" % took)
	if took > 2.5:
		return _fail("切回前台还在数退避")
	_log("PASS")
	net.go_offline()
	get_tree().quit(0)


## 坏 secs 秒，再好起来；好了以后 within 秒里要回到人生里
func _round(what: String, mode: String, secs: float, within: float) -> void:
	var had := snaps
	await _mode(mode)
	await get_tree().create_timer(secs).timeout
	if online:
		return _fail("%s：坏了 %.0f 秒还以为连着" % [what, secs])
	had = snaps
	await _mode("ok")
	var at := Time.get_ticks_msec()
	while snaps == had or not online:
		await get_tree().process_frame
		if Time.get_ticks_msec() - at > within * 1000.0:
			return _fail("%s：信号好了 %.0f 秒还没连回来" % [what, within])
	_log("%s：信号好了 %.1f 秒后回到人生里" % [what, (Time.get_ticks_msec() - at) / 1000.0])
	if net.lifeline_id != line:
		_fail("回到了另一条人生线")
	await get_tree().create_timer(1.0).timeout


func _on_snapshot(d: Dictionary) -> void:
	snaps += 1
	if str(d.life.phase) == "roll":
		net.confirm_roll()
		return
	var now := int(d.life.get("turn", 0))
	if now < turn:
		_fail("日子倒着走了：%d 到 %d" % [turn, now])
	turn = now
	got_life.emit()
