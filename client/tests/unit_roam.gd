extends SceneTree
## 自由走的灰盒子（scripts/walk/，docs/WALK.md）：godot --headless --path client -s res://tests/unit_roam.gd
## 看住的是：路有多长、每一处都走得到、机器人满城走不掉出去、每一处翻得过去也翻得回来、每一处抬头看得见认路的东西、
## 两台手机说的话打包拆包一个样、丢包乱序时画得稳、手指按着各管各的。
const Map := preload("res://scripts/walk/map.gd")
const City := preload("res://scripts/walk/city.gd")
const Walker := preload("res://scripts/walk/walker.gd")
const Pilot := preload("res://scripts/walk/pilot.gd")
const Link := preload("res://scripts/walk/link.gd")
const Hud := preload("res://scripts/walk/hud.gd")
const DT := 1.0 / 30.0
## 死胡同、墙洞两面高墙，得抬头才看得见；院心就在大槐树底下，灯让树冠自己挡着
const BLIND := ["死胡同", "墙洞", "院心"]
var fails := 0


func _no(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func _run() -> void:
	var city: Node3D = City.new()
	root.add_child.call_deferred(city)
	await process_frame
	city.build()
	load("res://scripts/walk/street.gd").lay(city)
	for i in 3:
		await physics_frame
	_no(absf(Map.length() - 489.0) < 2.0, "路长 %.1f 米，城图上是 489" % Map.length())
	_no(Map.houses().size() == 37, "楼 %d 栋，城图上是 37" % Map.houses().size())
	for k: String in Map.P:
		_no(k == "院心" or not city.route(Map.P["院心"], Map.P[k]).is_empty(), "从院心走不到" + k)
	await _bots(city, 40)
	await _climbs()
	await _work()
	_landmarks(city)
	_packets()
	_weak()
	_fingers()
	print("✓ 灰盒子：路 %.0f 米，处处走得到、翻得过；两台手机说的话对得上" % Map.length() if fails == 0 else "✗ %d 处不对" % fails)
	quit(1 if fails > 0 else 0)


func _body(stage: String, at: Vector2) -> CharacterBody3D:
	var w := Walker.new()
	w.bare = true
	root.add_child(w)
	w.setup("qing", stage, Map.to3(at))
	w.collision_layer = 0
	return w


## 站定了干活：摇杆不动就一直做，推一下就停手、报一声
func _work() -> void:
	var w := Walker.new()
	root.add_child(w)
	w.setup("qing", "young", Map.to3(Map.P["院心"]))
	var said := [0]
	w.rested.connect(func() -> void: said[0] += 1)
	w.work("read", Map.to3(Map.P["院门"]), 1.0)
	for i in 20:
		await process_frame
		w.go(Vector2.ZERO, DT)
	_no(w.fig.loop == "read" and absf(w.fig.face - 1.0) < 0.01 and Map.flat(w.position).distance_to(Map.P["院门"]) < 0.01, "站定了没在做")
	w.go(Vector2(0, 1), DT)
	_no(w.fig.loop == "" and w.working.is_empty() and said[0] == 1, "推了摇杆没停手")
	w.rest()
	_no(said[0] == 1, "没在做也报停手")
	w.free()


func _bots(city: Node3D, trips: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var spots: Array = Map.P.values()
	var bots := []
	for i in 10:
		bots.append([_body(["childhood", "young", "old"][i % 3], city.near(spots[rng.randi() % spots.size()])), Pilot.new(city), 0.0])
	var done := 0
	var late := 0
	while done < trips:
		await process_frame
		for b: Array in bots:
			var w: CharacterBody3D = b[0]
			if not b[1].busy():
				done += 1
				b[2] = 0.0
				_no(b[1].set_off(w.position, spots[rng.randi() % spots.size()]), "有一趟没有路")
			b[2] = float(b[2]) + DT
			if float(b[2]) > 240.0:       # 最远三百多米，老人一秒两米也该到了
				late += 1
				b[1].stop()
			w.go(b[1].steer(w, DT), DT)
			_no(w.position.y < 1.0, "有人上了天")
	for b: Array in bots:
		_no(b[0].fell == 0, "有人从地里漏出去了")
		b[0].free()
	_no(late == 0, "%d 趟没走到" % late)


func _climbs() -> void:
	for c: Dictionary in Map.CLIMBS:
		for fwd: bool in ([true, false] if c.back else [true]):
			var from: Vector3 = Walker.spot(c.a if fwd else c.b)
			var to: Vector3 = Walker.spot(c.b if fwd else c.a)
			var w := _body("childhood", Vector2.ZERO)
			w.jump(from)
			_no(not Walker.reach(from).is_empty(), "站在%s跟前认不出来" % c.id)
			w.start_climb(c, fwd)
			for i in 100:
				w.go(Vector2.ZERO, DT)
			await process_frame
			for i in 10:
				w.go(Vector2.ZERO, DT)
			_no(w.position.distance_to(to) < 0.4, "%s（%s）翻完站在 %s，该在 %s" % [c.id, "过去" if fwd else "回来", w.position, to])
			w.free()


## 六岁的眼睛（跟随镜头那么高），每一处转一圈至少看得见一样高处的东西；树冠和桥架子也算挡
func _landmarks(city: Node3D) -> void:
	var space := city.get_world_3d().direct_space_state
	for k: String in Map.P:
		if k in BLIND:
			continue
		var eye := Map.to3(city.near(Map.P[k]), 1.3)
		var seen := 0
		for t: Array in Map.tall():
			var top := Map.to3(t[1], float(t[2]) - 1.0)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, top, City.HIT | City.SIGHT))
			if hit.is_empty() or (hit.position as Vector3).distance_to(top) < 3.2:
				seen += 1
		_no(seen > 0, k + "抬头一样都看不见")


func _packets() -> void:
	var a := Link.new()
	a.me = {"role": "mei", "pos": Vector3(-57.31, 9.3, 44.02), "yaw": 2.0, "moving": true, "call_n": 7, "climb_n": 3, "climb": 5, "fwd": false}
	a.put("held", 2)
	a.put("stage", 1)
	var q: Dictionary = Link.read(a._pack())
	_no(q.role == "mei" and q.pos.distance_to(a.me.pos) < 0.02 and absf(angle_difference(q.yaw, 2.0)) < 0.02 and q.moving and not q.fwd, "打包拆包对不上")
	_no(q.call_n == 7 and q.climb_n == 3 and q.climb == 5 and q.shared.held == 2 and q.shared.stage == 1, "共用的几样对不上")
	_no(Link.read("乱七八糟".to_utf8_buffer()).is_empty(), "别人的包也收了")
	# 两边同时改同一样：最后得是一个样
	var b := Link.new()
	a.id = 5
	b.id = 9
	a.put("light", 1)
	b.put("light", 2)
	b._hear(a._pack(), "10.0.0.2", 1)
	a._hear(b._pack(), "10.0.0.3", 1)
	_no(a.shared == b.shared, "两边共用的不一样：%s %s" % [a.shared, b.shared])


## 对面匀速走，路上晚 60 到 160 毫秒、丢一成、偶尔乱序：我这边画出来的不许一下窜出去
func _weak() -> void:
	var a := Link.new()
	var b := Link.new()
	a.id = 5
	b.id = 9
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var wire := []
	var t := 0.0
	var next := 0.0
	var was := Vector3.INF
	var worst := 0.0
	var behind := 0.0
	while t < 20.0:
		t += DT
		a._now = t
		b._now = t
		next -= DT
		if next <= 0.0:
			next += 1.0 / Link.RATE
			a.me = {"role": "qing", "pos": Vector3(3.6 * t, 0, 0), "yaw": PI / 2, "moving": true}
			var pk: PackedByteArray = a._pack()
			if rng.randf() > 0.1:
				wire.append([t + rng.randf_range(0.06, 0.16), pk])
		for i in range(wire.size() - 1, -1, -1):
			if float(wire[i][0]) <= t:
				b._hear(wire[i][1], "10.0.0.2", 1)
				wire.remove_at(i)
		var q: Dictionary = b.where()
		if t < 2.0 or q.is_empty():
			continue
		if was.is_finite():
			worst = maxf(worst, was.distance_to(q.pos) / DT)
		was = q.pos
		behind = maxf(behind, 3.6 * t - q.pos.x)
	_no(worst < 11.0, "弱网下一帧窜得太快：一秒 %.1f 米" % worst)
	_no(behind < 2.4, "弱网下落在后头 %.1f 米" % behind)


## 左手推着摇杆，右手转镜头，再点一下喊：各管各的
func _fingers() -> void:
	var h: Control = Hud.new()
	root.add_child(h)
	h.set_anchors_preset(Control.PRESET_TOP_LEFT)
	h.size = Vector2(1920, 1080)
	var got := []
	h.pressed.connect(func(id: String) -> void: got.append(id))
	h.dragged.connect(func(by: Vector2) -> void: got.append(by))
	h.tapped.connect(func(_at: Vector2) -> void: got.append("tap"))
	var touch := func(i: int, at: Vector2, down: bool) -> void:
		var e := InputEventScreenTouch.new()
		e.index = i
		e.position = at
		e.pressed = down
		h._input(e)
	var drag := func(i: int, at: Vector2) -> void:
		var e := InputEventScreenDrag.new()
		e.index = i
		e.position = at
		h._input(e)
	touch.call(0, Vector2(300, 800), true)
	drag.call(0, Vector2(300, 640))
	_no(h.stick.distance_to(Vector2(0, -1)) < 0.01, "摇杆推到头是 %s" % h.stick)
	touch.call(1, Vector2(1200, 400), true)
	drag.call(1, Vector2(1260, 400))
	_no(got.size() == 1 and got[0] is Vector2 and h.turning, "转镜头那根手指没管上")
	touch.call(2, h.buttons()[1][1], true)
	touch.call(2, h.buttons()[1][1], false)
	_no("call" in got and not "tap" in got, "第三根手指按不着喊")
	_no(h.stick.y < -0.9, "按别处的时候摇杆松了")
	touch.call(0, Vector2(300, 640), false)
	touch.call(1, Vector2(1260, 400), false)
	_no(h.stick == Vector2.ZERO and not h.turning and not "tap" in got, "松手以后还在走")
	touch.call(0, Vector2(900, 500), true)
	touch.call(0, Vector2(904, 500), false)
	_no("tap" in got, "点一下地没认出来")
	h.free()
