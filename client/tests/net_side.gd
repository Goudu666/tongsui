extends "res://tests/two_lives.gd"
## 「拼一片天」在两个真客户端、真服务器上走一遍（docs/SIDE.md）：先照 two_lives 开线、落地，头一天没事的时候
## 一个从菜单里上楼顶，一个点「TA 在楼顶等你看天」跟上来，碰指尖、你来我往地甩、连风筝、一人留半张，再下来。
## 同一台机器上跑两个进程，墙上的钟是同一个，所以量得出两边以为的「同一刻」真差多少。一般用 tools/net_side.sh 一起启动。

const SkyUI := preload("res://scripts/duet/side_sky.gd")

var _up := false
var _sampling := false


func _finish(ok: bool, why: String) -> void:
	if not ok or _up:
		if _done:
			return
		super._finish(ok, why)
		return
	_up = true
	_climb()


func _process(delta: float) -> void:
	super._process(delta)
	if _sampling and _st() != null and _st().phase == "sky":
		var s := _st()
		_say("side_now", {"wall": Time.get_unix_time_from_system(), "now": s.now()})


func _st() -> SkyUI:
	return m.skies.stage as SkyUI if m.skies.is_open() and m.skies.real else null


func _wait_for(what: Callable, secs: float, name: String) -> bool:
	var t := _now()
	while not what.call():
		if _now() - t > secs or _busy_fault and _st() == null:
			super._finish(false, "拼一片天：等不到「%s」" % name)
			return false
		await get_tree().process_frame
	return true


func _rest(secs: float) -> void:
	await get_tree().create_timer(secs).timeout


func _swipe(a: Vector2, b: Vector2, secs: float) -> void:
	var s := _st()
	s.press(0, s.table.to_px(a))
	var t0_s := Time.get_ticks_msec()
	while true:
		await get_tree().process_frame
		var u := minf((Time.get_ticks_msec() - t0_s) / 1000.0 / secs, 1.0)
		s.drag(0, s.table.to_px(a.lerp(b, u)))
		if u >= 1.0:
			break
	s.release(0, s.table.to_px(b))


func _climb() -> void:
	var first := bot == "qing"
	m.net.side_heard.connect(func(d: Dictionary) -> void:
		if d.has("fling") and _st() != null:
			_say("side_lag", {"ms": (_st().now() - float(d.at)) * 1000.0}))
	# 眼前有卡就先照常办掉，没卡了再上去
	while _st() == null:
		_busy_fault = not m.modal.visible and not m.drama.on and not m.fx.is_busy()
		if _busy_fault and m.skies.can_open():
			if first and not m.sysmenu.is_open():
				m.sysmenu.open()
				await _rest(0.4)
				m.sysmenu._sky_tag.pressed.emit()
			elif not first and m.skies.call_btn.visible:
				m.skies.call_btn.pressed.emit()
		await get_tree().process_frame
	_busy_fault = true
	_log("上楼顶了")
	if not await _wait_for(func() -> bool: return _st() != null and _st().phase == "seam", 40.0, "两个人都上来"):
		return
	var s := _st()
	var minute := int(m.last_world.get("minute", 0))
	await _rest(1.0 if first else 1.8)
	var e := Vector2(s.size.x - 3.0 if first else 3.0, s.size.y * 0.5)
	s.press(0, e)
	if not await _wait_for(func() -> bool: return s.phase == "sky" and s._since_join() > 0.0, 10.0, "碰指尖"):
		return
	_say("side_join", {"wall": Time.get_unix_time_from_system()})
	_log("接上了，钟差 %.3f 秒" % s.clock.offset)
	_sampling = true
	s.release(0, e)
	await _rest(1.5)
	if first:
		s._tap("lined")
		await _rest(0.4)
		await _swipe(Vector2(-80, 44), Vector2(-52, 48), 0.14)
	for i in 3:
		if first == (i % 2 == 1):
			if not await _wait_for(func() -> bool: return s.fallen.any(func(f: Dictionary) -> bool: return f.by != bot and s.now() - float(f.at) > 0.7), 10.0, "TA 甩来的"):
				return
			var at: Vector2 = s._where(s.fallen.filter(func(f: Dictionary) -> bool: return f.by != bot)[0])
			await _swipe(at, at + Vector2(-30.0 if at.x > 0.0 else 30.0, 1.0), 0.16)
	if not await _wait_for(func() -> bool: return s.kite_on > 0.0 and s.now() > s.kite_on and s.trips >= 3, 14.0, "三个来回"):
		return
	_shot("side_kite")
	var st: Array = SkyUI.STARS
	for pts: Array in ([[st[0], st[3]], [st[3], st[4]], [st[4], st[5]], [st[5], st[6]]] if first else [[st[1], st[2]], [st[2], st[7]], [st[7], st[8]], [st[8], st[9]]]):
		await _swipe(pts[0], pts[1], 0.35)
	# 四条跨缝的：谁递谁接，轮着来
	for w: Array in [["qing", st[0], Vector2(-3.4, 56.4), st[1]], ["mei", st[2], Vector2(3.4, 37.0), st[3]], ["qing", st[0], Vector2(-3.4, 49.0), st[2]], ["mei", st[1], Vector2(3.4, 49.0), st[3]]]:
		var had := s.linked.size()
		if w[0] == bot:
			await _rest(0.3)
			await _swipe(w[1], w[2], 0.35)
			if not await _wait_for(func() -> bool: return s.linked.size() > had, 10.0, "TA 接着连（%d 条）" % had):
				return
		else:
			if not await _wait_for(func() -> bool: return s.sparks.any(func(x: Dictionary) -> bool: return x.by != bot), 10.0, "TA 递过来"):
				return
			await _swipe(Vector2(-w[2].x * 1.3, w[2].y), w[3], 0.35)
	if not await _wait_for(func() -> bool: return s.kite_at > 0.0 and s.now() > s.kite_at + 3.5, 14.0, "风筝起来"):
		return
	_say("side_kite", {"at": s.kite_at, "stars": s.settled.map(func(a: Array) -> Array: return [a[0].x, a[0].y])})
	_shot("side_fly")
	if first:
		s._tap("snap")
	if not await _wait_for(func() -> bool: return s.snap_at > 0.0 and s.now() > s.snap_at + 1.0, 6.0, "留下这一晚"):
		return
	_sampling = false
	var trips := s.trips
	if absi(int(m.last_world.get("minute", 0)) - minute) > 2:
		super._finish(false, "两个人都在楼顶，日子却在走")
		return
	await _rest(0.5 if first else 2.0)
	if first:
		m.skies.dismiss()
	elif not await _wait_for(func() -> bool: return not s.here, 6.0, "TA 下去了"):
		return
	else:
		m.skies.dismiss()
	await _rest(1.0)
	super._finish(not m.skies.is_open(), "拼一片天走完了，%d 个来回，十二条线" % trips)
