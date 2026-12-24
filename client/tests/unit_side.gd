extends SceneTree
## 拼一片天（样机，docs/SIDE.md；不需要服务器）：godot --headless --path client -s res://tests/unit_side.gd
## 查这几样：两块不一样大的屏，同一点落在桌上同一处 / 对线拖一下就对上，另一根不动 / 两台钟差半分多钟，隔着一秒十回的服务器也能对到十五毫秒以内 /
## 流星两边算出来在同一处、赶在过缝之前到得了 / 碰指尖、甩、接住、递线、连成风筝、一人半张，整段走得通 / 不在一块儿也走得通 / 菜单里那扇门什么时候开什么时候收。


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent := []
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body])


const Table := preload("res://scripts/duet/side_table.gd")
const SkyUI := preload("res://scripts/duet/side_sky.gd")
const Pair := preload("res://scripts/duet/side_pair.gd")

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://scripts/world3d/stage3d.gd").mode = "off"
	_tables()
	_lines()
	_clocks()
	_meteors()
	await _whole()
	await _other_way()
	await _far()
	await _door()
	if fails == 0:
		print("✓ 拼一片天：两块不一样大的屏对得上、对线只动一根、钟对到 15 毫秒以内、流星两边在一处、整段走得通、不在一块儿也行、门开合")
	quit(1 if fails > 0 else 0)


## 两台手机：一台 6.1 寸一台 6.7 寸，像素也不一样，放得一高一低
func _two() -> Array:
	var a := Table.new()
	a.side = -1
	a.size = Vector2(2340, 1080)
	a.ppm = 1080.0 / 64.9
	a.touch_mm = 40.0
	var b := Table.new()
	b.side = 1
	b.size = Vector2(2778, 1284)
	b.ppm = 1284.0 / 71.2
	b.touch_mm = 31.0
	a.ta_mm = b.mm()
	a.ta_touch = b.touch_mm
	b.ta_mm = a.mm()
	b.ta_touch = a.touch_mm
	a.fit()
	b.fit()
	return [a, b]


## 真的桌面上，这个像素在哪儿（毫米；缝中间是零，高从碰指尖那一点量）
func _real(t: Table, px: Vector2) -> Vector2:
	var x := (px.x - t.size.x) / t.ppm - Table.GAP_MM / 2.0 if t.side < 0 else px.x / t.ppm + Table.GAP_MM / 2.0
	return Vector2(x, (t.size.y - px.y) / t.ppm - t.touch_mm)


func _tables() -> void:
	var ab := _two()
	var a: Table = ab[0]
	var b: Table = ab[1]
	check(absf(a.unit - b.unit) < 0.0001, "两边一格一样大 %.4f %.4f" % [a.unit, b.unit])
	for u: Vector2 in [Vector2(0, 0), Vector2(0, 33), Vector2(-40, 50), Vector2(70, 66)]:
		check(_real(a, a.to_px(u)).distance_to(_real(b, b.to_px(u))) < 0.001, "桌面上同一点 %s" % u)
		check(a.to_table(a.to_px(u)).distance_to(u) < 0.001, "换过去换得回来")
	for t: Table in ab:   # 共同的那一段两边都看得见
		check(t.to_px(Vector2(0, 0)).y <= t.size.y + 0.01 and t.to_px(Vector2(0, Table.TALL)).y >= -0.01, "上下都在屏里")
	a.touch_mm = 3.0      # 碰的地方差得离谱：当下沿对齐
	a.ta_touch = 68.0
	a.fit()
	check(a.to_px(Vector2(0, 0)).y <= a.size.y + 0.01, "离谱的时候不飞出去")


## 系统把一台的毫米数报错了 4%、碰的点又差了 2 毫米：两根线各拖一下就对上
func _lines() -> void:
	var ab := _two()
	var a: Table = ab[0]
	var b: Table = ab[1]
	var true_ppm: float = b.ppm
	b.ppm *= 1.04
	b.touch_mm += 2.0
	b.fit()
	var real := func(t: Table, y: float) -> float:       # 那条线画在桌上多高
		return (t.size.y - t.to_px(Vector2(0, y)).y) / (true_ppm if t == b else a.ppm) - (31.0 if t == b else 40.0)
	check(absf(real.call(a, 54.0) - real.call(b, 54.0)) > 1.0, "没对的时候是断的")
	for i in 6:
		for y: float in [14.0, 54.0]:
			var held := 54.0 if y == 14.0 else 14.0
			var before := b.to_px(Vector2(0, held)).y
			var want: float = b.size.y - (real.call(a, y) + 31.0) * true_ppm
			b.drag_line(y, held, want)
			check(absf(b.to_px(Vector2(0, held)).y - before) < 0.6, "拖一根，另一根不动")
	for y: float in [14.0, 34.0, 54.0]:
		check(absf(real.call(a, y) - real.call(b, y)) < 0.1, "对上了：%.2f 毫米" % (real.call(a, y) - real.call(b, y)))


## 路上走多久：二十毫秒打底，多半快，偶尔慢到一百多
func _road(rng: RandomNumberGenerator) -> float:
	return 0.02 + 0.1 * pow(rng.randf(), 3.0)


func _clocks() -> void:
	var rng := RandomNumberGenerator.new()
	var worst := 0.0
	for round_i in 40:
		rng.seed = 100 + round_i
		var qing := Table.Clock.new()
		var mei := Table.Clock.new()
		var skew := rng.randf_range(-60.0, 60.0)              # 梅的钟 = 真的时刻 + skew
		var post: Array = []
		var t := 0.0
		var next := {"q": 0.0, "m": 0.05}
		while t < 6.0:
			t += 0.005
			for who: String in ["q", "m"]:
				if t >= next[who]:
					next[who] = t + SkyUI.QUICK
					var c: Table.Clock = qing if who == "q" else mei
					var arrive := ceilf((t + _road(rng)) * 10.0) / 10.0 + _road(rng)
					post.append([arrive, who, t + (skew if who == "m" else 0.0), c.best if c.best < INF else null])
			for m: Array in post.duplicate():
				if t >= m[0]:
					post.erase(m)
					if m[1] == "q": mei.hear(m[2], t + skew, m[3])
					else: qing.hear(m[2], t, m[3])
		check(mei.good, "六秒里对上了")
		worst = maxf(worst, absf(mei.offset + skew))
	check(worst < 0.015, "钟差 %.1f 毫秒" % (worst * 1000.0))


func _meteors() -> void:
	for at: Vector2 in [Vector2(-30, 45), Vector2(-120, 50), Vector2(-8, 60)]:
		for vel: Vector2 in [Vector2(600, 20), Vector2(120, -60), Vector2(70, 90)]:
			var v := Table.throw(at, vel)
			var stop := Table.fly(at, v, 99.0)
			check(stop.y >= Table.SKY_LOW - 0.01 and stop.y <= Table.SKY_TOP + 0.01 and absf(stop.x) <= 140.01, "停在天上 %s" % stop)
			var t := 0.0
			while Table.fly(at, v, t).x < 0.0 and t < 3.0:
				t += 0.005
			check(t > 0.095 or t >= 3.0, "过缝以前消息到得了 %.3f %s %s" % [t, at, vel])


func _pair(skew := 41.7) -> Pair:
	var p := Pair.new()
	p.skews = {"qing": 0.0, "mei": skew}
	p.hand = 100.0
	root.add_child(p)
	p.set_process(false)
	return p


func _run_for(p: Pair, secs: float) -> void:
	for i in int(secs * 60.0):
		p.tick(1.0 / 60.0)


## 在哪台上、从哪儿到哪儿，走 secs 秒
func _move(p: Pair, who: String, a: Vector2, b: Vector2, secs: float) -> void:
	var s: SkyUI = p.sky[who]
	s.press(1, s.table.to_px(a))
	var n := maxi(int(secs * 60.0), 2)
	for i in n:
		p.tick(1.0 / 60.0)
		s.drag(1, s.table.to_px(a.lerp(b, float(i + 1) / n)))
	s.release(1, s.table.to_px(b))


func _join(p: Pair) -> void:
	_run_for(p, 1.5)
	var q: SkyUI = p.sky.qing
	var m: SkyUI = p.sky.mei
	check(q.phase == "seam" and m.phase == "seam", "两边都进来了")
	check(not q.is_processing() and not m.is_processing(), "一台上看两半：钟只走一遍")
	q.press(0, Vector2(q.size.x - 3.0, 500.0))
	_run_for(p, 0.4)
	check(m.theirs.e == 1, "看得见 TA 按着")
	m.press(0, Vector2(3.0, 500.0))
	_run_for(p, 1.2)
	check(q.phase == "sky" and m.phase == "sky" and q.left_role == "qing" and m.left_role == "qing", "碰上了，谁左谁右认得")
	check(absf(q.now() - m.now()) < 0.03, "两边的钟差 %.0f 毫秒" % (absf(q.now() - m.now()) * 1000.0))
	q.release(0, Vector2(q.size.x - 3.0, 500.0))
	m.release(0, Vector2(3.0, 500.0))
	_run_for(p, 1.0)
	q._tap("lined")
	_run_for(p, 0.5)
	check(not q.lining and not m.lining, "一边说对上了，两边都收")


func _whole() -> void:
	var p := _pair()
	await process_frame
	var q: SkyUI = p.sky.qing
	var m: SkyUI = p.sky.mei
	_join(p)
	_move(p, "qing", Vector2(-80, 44), Vector2(-50, 48), 0.12)
	check(q.fallen.size() == 1, "甩出去一颗")
	_run_for(p, 0.7)
	check(m.fallen.size() == 1, "到了 TA 那边")
	if m.fallen.size() == 1 and q.fallen.size() == 1:
		var gap: float = q._where(q.fallen[0]).distance_to(m._where(m.fallen[0]))
		check(gap < 2.0, "两边看着是同一颗：差 %.2f 格" % gap)
	# 接住，甩回去，来回三趟
	for i in 3:
		var who: String = "mei" if i % 2 == 0 else "qing"
		var s: SkyUI = p.sky[who]
		check(s.fallen.size() == 1, "第 %d 回有得接" % (i + 1))
		if s.fallen.is_empty():
			break
		var at: Vector2 = s._where(s.fallen[0])
		_move(p, who, at, at + Vector2(-32.0 if who == "mei" else 32.0, 1.0), 0.14)
		_run_for(p, 0.7)
	check(q.trips == 3 and m.trips == 3, "三个来回 %d %d" % [q.trips, m.trips])
	_run_for(p, 4.0)
	check(q.fallen.is_empty() and q.settled.size() == 1 and m.settled.size() == 1, "没接的留在天上当星")
	check((q.settled[0][0] as Vector2).distance_to(m.settled[0][0]) < 0.05, "留在同一处")
	check(q.kite_on > 0.0 and absf(q.kite_on - m.kite_on) < 0.01, "风筝的星亮了")
	var st: Array = SkyUI.STARS
	for pts: Array in [["qing", st[0], st[3]], ["qing", st[3], st[4]], ["qing", st[4], st[5]], ["qing", st[5], st[6]],
			["mei", st[1], st[2]], ["mei", st[2], st[7]], ["mei", st[7], st[8]], ["mei", st[8], st[9]]]:
		_move(p, pts[0], pts[1], pts[2], 0.25)
	_run_for(p, 0.4)
	check(q.linked.size() == 8 and m.linked.size() == 8, "各连各的一半 %d %d" % [q.linked.size(), m.linked.size()])
	# 拿起来又放下：还在原地，不算丢
	_move(p, "qing", st[0], Vector2(-3.4, 56.4), 0.3)
	_run_for(p, 0.4)
	check(m.sparks.size() == 1, "递过去了")
	_move(p, "mei", Vector2(4.0, 56.4), Vector2(5.0, 56.4), 0.1)
	check(m.sparks.size() == 1, "碰一下又松手，还在边上")
	_move(p, "mei", Vector2(4.6, 56.6), st[1], 0.3)
	for w: Array in [["mei", st[2], Vector2(3.4, 37), "qing", Vector2(-4.6, 36.6), st[3]], ["qing", st[0], Vector2(-3.4, 49), "mei", Vector2(4.6, 48.6), st[2]], ["mei", st[1], Vector2(3.4, 49), "qing", Vector2(-4.6, 47.6), st[3]]]:
		_run_for(p, 0.3)
		_move(p, w[0], w[1], w[2], 0.3)
		_run_for(p, 0.4)
		_move(p, w[3], w[4], w[5], 0.3)
	_run_for(p, 0.5)
	check(q.linked.size() == 12 and m.linked.size() == 12, "十二条都连上 %d %d" % [q.linked.size(), m.linked.size()])
	check(q.kite_at > 0.0 and absf(q.kite_at - m.kite_at) < 0.01, "两边一起飞起来")
	_run_for(p, 5.0)
	check(q.kite_pose(q.now()).origin.distance_to(m.kite_pose(m.now()).origin) < 0.6, "风筝在同一处")
	q._tap("snap")
	_run_for(p, 0.7)
	check(q.snap_at > 0.0 and absf(q.snap_at - m.snap_at) < 0.001, "同一刻按的快门")
	m._tap("back")
	_run_for(p, 0.4)
	check(not q.here and q.hint().contains("走开"), "TA 走了看得见")
	p.queue_free()
	await process_frame


## 阿蘅的手机摆在左边：谁按哪条边就知道了
func _other_way() -> void:
	var p := _pair(3.0)
	p.left_one = "mei"
	await process_frame
	p._lay()
	_run_for(p, 1.5)
	p.press(0, p.size / 2.0)          # 一台上看的时候，一根手指按在缝上当两个人的
	_run_for(p, 1.2)
	p.release(0, p.size / 2.0)
	for r: String in p.sky:
		check(p.sky[r].phase == "sky" and p.sky[r].left_role == "mei" and p.sky[r].table.side == (-1 if r == "mei" else 1), "%s 知道阿蘅在左边" % r)
	_run_for(p, 1.0)
	p.sky.mei._tap("lined")
	_run_for(p, 0.4)
	_move(p, "mei", Vector2(-80, 44), Vector2(-50, 48), 0.12)
	_run_for(p, 0.6)
	check(p.sky.qing.fallen.size() == 1 and p.sky.qing._where(p.sky.qing.fallen[0]).x > -60.0, "往右边的小满那儿飞")
	p.queue_free()
	await process_frame


func _far() -> void:
	var p := _pair(-12.0)
	await process_frame
	_run_for(p, 1.5)
	p.sky.mei._tap("apart")
	_run_for(p, 0.4)
	check(p.sky.qing.phase == "seam" and p.sky.qing.hint().contains("不在一块儿"), "要两个人都说")
	p.sky.qing._tap("apart")
	_run_for(p, 1.0)
	for r: String in p.sky:
		check(p.sky[r].phase == "sky" and p.sky[r].apart and not p.sky[r].lining and p.sky[r].table.gap == Table.APART, "%s 不拼也进得去" % r)
	_run_for(p, 0.8)
	_move(p, "mei", Vector2(80, 44), Vector2(50, 48), 0.12)
	_run_for(p, 0.6)
	check(p.sky.qing.fallen.size() == 1, "不在一块儿，流星照样过得来")
	p.queue_free()
	await process_frame


func _door() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	var main: Node = current_scene
	main.guide.process_mode = Node.PROCESS_MODE_DISABLED
	main._start_preview()
	await process_frame
	var net := FakeNet.new()
	root.add_child(net)
	net.connected = true
	main.net = net
	main.offline_preview = false
	main.names = {"qing": "小满", "mei": "阿蘅"}
	main._close_modal()
	main._partner_online = false
	main.skies.haptics = false
	main.skies.open()
	check(main.skies.is_open() and main.skies.stage is Pair, "TA 不在：一台上看两半")
	check(main.skies.dismiss() and net.sent.is_empty(), "返回键收得掉，没往外说话")
	main._partner_online = true
	main.skies.open()
	await process_frame
	check(main.skies.stage is SkyUI and net.sent.size() > 0 and net.sent[0][0] == 50 and net.sent[0][1].has("hi"), "TA 在：真的那一份")
	main.skies.on_msg({"srv": "wait"})
	check(not main.skies.stage.here, "服务器的话不当成 TA 的")
	main.skies.on_msg({"hi": 1, "t": 3.0, "mm": [140.0, 65.0]})
	check(main.skies.stage.here and main.skies.stage.phase == "seam", "TA 也上来了")
	var tap := InputEventScreenTouch.new()     # 真的一根手指，从屏上一路走到台子
	tap.pressed = true
	tap.position = Vector2(root.get_visible_rect().size.x - 3.0, 500.0)
	root.push_input(tap, true)
	check(main.skies.stage.mine.e == 1, "手指按在右边那条边上，台子收得到")
	tap = tap.duplicate()
	tap.pressed = false
	root.push_input(tap, true)
	check(main.skies.stage.mine.e == 0, "抬起来也收得到")
	main.modal.visible = true
	await process_frame
	await process_frame
	check(not main.skies.is_open() and net.sent[-1][1].has("bye"), "眼前来了事就让开，跟 TA 说一声")
	main.modal.visible = false
	main.skies.on_msg({"srv": "call"})
	check(main.skies.call_btn.visible and main.skies.call_btn.text.contains("阿蘅"), "TA 在楼顶等，看得见")
	main.skies.call_btn.pressed.emit()
	check(main.skies.stage is SkyUI and not main.skies.call_btn.visible, "点一下就上去")
	main.skies._t += 9.0
	await process_frame
	await process_frame
	check(main.skies.stage is Pair, "服务器不认得：换成一台上看的")
	main.skies.close()
	net.queue_free()
