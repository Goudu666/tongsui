extends SceneTree
## 从街上下地铁、坐一站、从另一头出来（walk/below.gd），TA 一路跟着；百货大楼能换线。
##   godot --headless --path client -s res://tests/unit_below.gd
const Map := preload("res://scripts/walk/map.gd")
var w: Node3D
var bad := 0


func _no(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("✗ ", what)


func _initialize() -> void:
	Map.whole = true
	w = load("res://scenes/walk.tscn").instantiate()
	w.quiet = true
	root.add_child(w)
	while not w.on:
		await process_frame
	w.opts.look = 2
	w.set_process(false)          # 自己一步一步喊，跑得多快都一样
	var s: Dictionary = (Map.plan["车站"] as Array).filter(func(q: Dictionary) -> bool: return q.id == "m_xuexiao")[0]
	await w.travel("xuexiao", Vector2(s.x, s.y) + Vector2(1.5, 0), 0.0)
	w.ta.jump(w.me.position + Vector3(1, 0, 0))
	w._ta_in = "xuexiao"
	await _secs(0.5)
	_no(w.hud.act.get("station", {}).get("id", "") == "m_xuexiao", "站在地铁口跟前没有按钮：%s" % [w.hud.act])
	await w.descend(s)
	_no(w.below != null and w.ta_below and w.ta_here(), "没下去，或者 TA 没跟下来")
	_no(w.me_at().distance_to(Vector2(s.x, s.y)) < 0.01, "在站里报的不是这一站的点：%s" % w.me_at())
	var m: Node3D = w.below.metro
	for k in 2:      # 从街上下来一直往前推，得走得进站厅当中（隧道的墙有过一截横在站厅里）
		var d: Vector3 = m.door(k)[0] + Vector3.UP * 0.06
		_no(not w.me.test_move(Transform3D(Basis(), d), Vector3(0, 0, -signf(d.z) * (absf(d.z) - 5.0))), "%s口下来直着走，半路顶住了" % "AB"[k])
	_no(m.line["站"].size() == 4, "一号线该有四站：%d" % m.line["站"].size())
	_no(w._pilot.set_off(w.me.position, Map.flat(m.platform_spot(4))), "走不到站台")
	await _until(func() -> bool: return not w._pilot.busy(), 60.0, "下到站台")
	_no(absf(w.me.position.y) < 0.3, "没在站台上：%s" % w.me.position)
	await _until(func() -> bool: return m.ways.docked != 0, 60.0, "等车")
	var side: int = m.ways.docked
	w._pilot.set_off(w.me.position, Vector2(m.Hall.door_x(4) + 1.2, -side * m.Car.MID))
	await _until(func() -> bool: return not w._pilot.busy(), 11.0, "上车")
	_no(m.inside(w.me.position), "没在车里：%s" % w.me.position)
	await _until(func() -> bool: return Map.area != "xuexiao", 60.0, "坐一站")
	_no(m.inside(w.ta.position), "TA 没在车上：%s" % w.ta.position)
	_no(Map.area in ["laochang", "zhongxin"] and w.ta_area() == Map.area, "到了 %s，TA 在 %s" % [Map.area, w.ta_area()])
	var got := Map.area
	_no(w.walk_to(Map.P[Map.AREAS[got]["点"][0]]), "车门还没开，说了要去哪也该记着")
	await _until(func() -> bool: return w.below == null and not w.crossing(), 90.0, "出站")
	_no(w.below == null and Map.area == got and w.ta_here(), "出来在 %s，TA 在 %s" % [Map.area, w.ta_area()])
	_no(w.city.route(Map.flat(w.me.position), Map.P[Map.AREAS[got]["点"][0]]).size() > 0, "出来以后走不动")
	_no(w.me.fell == 0 and w.ta.fell == 0, "掉出去过 %d、%d 回" % [w.me.fell, w.ta.fell])
	# 换乘
	var z: Dictionary = (Map.plan["车站"] as Array).filter(func(q: Dictionary) -> bool: return q.id == "m_zhongxin")[0]
	await w.travel("zhongxin", Vector2(z.x, z.y), 0.0)
	await w.descend(z)
	_no(w.below.other_line() == "", "九十年代没有二号线")
	# 坐到头也不下车：到了终点站自己被请下来，车不往外头开
	w._pilot.set_off(w.me.position, Map.flat(m.platform_spot(4)))
	await _until(func() -> bool: return m.ways.docked != 0 and not w._pilot.busy(), 90.0, "等车")
	if m.clock > m.SHUT - 5.0:
		await _until(func() -> bool: return m.ways.docked == 0, 20.0, "这趟来不及")
		await _until(func() -> bool: return m.ways.docked != 0, 60.0, "等下一趟")
	w._pilot.set_off(w.me.position, Vector2(m.Hall.door_x(4) + 1.2, -m.ways.docked * m.Car.MID))
	await _until(func() -> bool: return m.state == "ride", 20.0, "开车")
	await _until(func() -> bool: return m.at in [0, 3] and m.state == "out", 120.0, "坐到终点")
	_no(not m.inside(w.me.position) and absf(w.me.position.y) < 0.3, "终点站没下车：%s" % w.me.position)
	await _secs(1.0)
	_no(not m.inside(w.ta.position) or not w.ta_below, "TA 留在车上了")
	w.below.open("m_zhongxin", 2020)
	_no(w.below.other_line() == "二号线", "百货大楼换不了线：%s" % w.below.other_line())
	await w._change_line()
	_no(m.line["名"] == "二号线" and m.stop_now().id == "m_zhongxin", "换了线站不对")
	print("✓ 坐地铁：下站、等车、上车、坐一站、出来，TA 一路跟着" if bad == 0 else "✗ %d 处不对" % bad)
	quit(1 if bad > 0 else 0)


func _secs(t: float) -> void:
	for i in int(t * 30.0):
		await _tick()


func _tick() -> void:
	w._process(1.0 / 30.0)
	await process_frame


func _until(done: Callable, limit: float, what: String) -> void:
	var t := 0.0
	while not done.call():
		await _tick()
		t += 1.0 / 30.0
		if t > limit:
			_no(false, "%s：%d 秒还没好，我在 %s，TA 在 %s" % [what, limit, w.me.position, w.ta.position])
			return
