extends SceneTree
## 两台手机坐同一趟地铁（walk/below.gd 的 pair、walk.gd 的 _deep）：两座城各跑各的，位置晚四分之一秒互相报。
## 钉住：牵着的跟下来、车的钟差不过一秒、一块儿上车坐到下一站、一块儿上街；松开手各坐各的，看不见就是看不见。
##   godot --headless --path client -s res://tests/unit_below_two.gd
const Map := preload("res://scripts/walk/map.gd")
const Rules := preload("res://scripts/walk/rules.gd")
const LATE := 8                   ## 晚几帧到（一帧三十分之一秒）
var a: Node3D                     ## 小满，领着的
var b: Node3D
var mail := []
var bad := 0
var n := 0
var drift := 0.0


func _no(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("✗ ", what)


func _phone(role: String) -> Node3D:
	var v := SubViewport.new()
	v.own_world_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(v)
	var w: Node3D = load("res://scenes/walk.tscn").instantiate()
	var r := Rules.new()
	r.role = role
	r.life = {"turn": 60, "persons": {"qing": {"alive": true}, "mei": {"alive": true}}}
	r.world = {"walk": {"lead": "qing"}}
	w.rules = r
	w.quiet = true
	v.add_child(w)
	return w


func _initialize() -> void:
	Map.whole = true
	a = _phone("qing")
	b = _phone("mei")
	while not a.on or not b.on:
		await process_frame
	for w: Node3D in [a, b]:
		w.set_process(false)
	var s: Dictionary = (Map.plan["车站"] as Array).filter(func(q: Dictionary) -> bool: return q.id == "m_zhongxin")[0]
	for w: Node3D in [a, b]:
		await w.travel("zhongxin", Vector2(s.x, s.y) + Vector2(1.5, 0), 0.0)
	await _secs(1.0)
	_no(a.real() and a.ta_here() and b.followed(), "两台没连上")
	await a.descend(s)
	await _until(func() -> bool: return b.below != null and not b.crossing() and a.ta_below and b.ta_below, 8.0, "牵着的跟下来")
	# 前后脚落地的时候两边会先都让着，三秒里定下来（below.gd 的 pair）
	await _until(func() -> bool: return a.below.boss != b.below.boss, 4.0, "定下车听谁的")
	_no(a.below.boss and not b.below.boss, "车听谁的没定下来：%s %s" % [a.below.boss, b.below.boss])
	var m: Node3D = a.below.metro
	var o: Node3D = b.below.metro
	a._pilot.set_off(a.me.position, Map.flat(m.platform_spot(4)))
	await _until(func() -> bool: return not a._pilot.busy(), 60.0, "下到站台")
	_no(b.me.position.distance_to(a.me.position) < 2.0, "没跟在边上：%.1f 米" % b.me.position.distance_to(a.me.position))
	await _until(func() -> bool: return m.ways.docked != 0, 60.0, "等车")
	if m.clock > m.SHUT - 6.0:
		await _until(func() -> bool: return m.ways.docked == 0, 20.0, "这趟来不及")
		await _until(func() -> bool: return m.ways.docked != 0, 60.0, "等下一趟")
	_no(o.side == m.side and o.state == "open", "两台的车不是一趟：%s %d / %s %d" % [m.state, m.side, o.state, o.side])
	a._pilot.set_off(a.me.position, Vector2(m.Hall.door_x(4) + 1.2, -m.ways.docked * m.Car.MID))
	await _until(func() -> bool: return m.state == "ride" and o.state == "ride", 20.0, "两台一块儿开车")
	_no(m.inside(a.me.position) and o.inside(b.me.position), "有一个没在车上")
	await _secs(10.0)
	_no(a.ta_here() and b.ta_here() and absf(m.clock - o.clock) < 1.0, "路上看不见对方，或者钟差了 %.1f 秒" % absf(m.clock - o.clock))
	await _until(func() -> bool: return Map.area != "zhongxin", 30.0, "坐一站")
	await _secs(2.0)
	_no(m.at == o.at and m.state == "open" and o.state == "open" and b.ta_here(), "到的不是一站：%d %d" % [m.at, o.at])
	# 上街：领着的先出去，牵着的跟出来
	a._pilot.set_off(a.me.position, Map.flat(m.door(0)[0] + Vector3(0, 0, -8.0)))
	await _until(func() -> bool: return a.below == null and not a.crossing(), 90.0, "领着的出站")
	await _until(func() -> bool: return b.below == null and not b.crossing(), 10.0, "牵着的跟出来")
	await _secs(1.0)
	_no(a.ta_here() and b.ta_here() and Map.flat(a.me.position).distance_to(Map.flat(b.me.position)) < 4.0, "上了街没在一块儿：%s %s %s %s" % [a.ta_here(), b.ta_here(), a.me.position, b.me.position])
	# 松开手：TA 在站里，我在街上，看不见；我下去了又看得见
	for w: Node3D in [a, b]:
		w.rules.world = {}
	var t: Dictionary = (Map.plan["车站"] as Array).filter(func(q: Dictionary) -> bool: return q.id == "m_" + Map.area)[0]
	await a.descend(t)
	await _secs(3.0)
	_no(b.below == null and not b.ta_here() and not a.ta_here(), "一个在站里一个在街上，不该看得见")
	await b.descend(t)
	await _secs(2.0)
	_no(b.ta_here() and a.ta_here() and not b.below.boss, "在同一站里看不见对方")
	_no(a.me.fell + b.me.fell == 0, "掉出去过")
	_no(drift < 1.2, "两台的车最多差了 %.1f 秒" % drift)
	print("✓ 两台手机坐同一趟地铁：跟着下来、车对得上钟、一块儿坐一站、一块儿上街" if bad == 0 else "✗ %d 处不对" % bad)
	quit(1 if bad > 0 else 0)


func _secs(t: float) -> void:
	for i in int(t * 30.0):
		await _tick()


func _tick() -> void:
	n += 1
	if n % 6 == 0:                # 一秒五回
		for w: Node3D in [a, b]:
			var p: Vector2 = w.me_at()
			var row := {"c": [p.x, p.y, 0.0 if w.below != null else maxf(w.me.position.y, 0.0), w.me.face], "b": Map.area}
			if w.below != null:
				row["u"] = w.below.say()
			mail.append([n + LATE, b if w == a else a, JSON.parse_string(JSON.stringify(row))])
	while not mail.is_empty() and mail[0][0] <= n:
		mail[0][1].hear(mail[0][2])
		mail.pop_front()
	for w: Node3D in [a, b]:
		w._process(1.0 / 30.0)
	if a.below != null and b.below != null and a.ta_below and b.ta_below and b.below._since > 3.0:
		var x: Node3D = a.below.metro
		var y: Node3D = b.below.metro
		if x.state != "empty" and y.state != "empty" and (x.state == "ride") == (y.state == "ride"):
			drift = maxf(drift, absf(x.clock - y.clock))
	await process_frame


func _until(done: Callable, limit: float, what: String) -> void:
	var t := 0.0
	while not done.call():
		await _tick()
		t += 1.0 / 30.0
		if t > limit:
			_no(false, "%s：%d 秒还没好，我在 %s，TA 在 %s，车 %s %s" % [what, limit, a.me.position, b.me.position, a.below.metro.state if a.below != null else "-", b.below.metro.state if b.below != null else "-"])
			return
