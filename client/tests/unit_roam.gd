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
	_no(Map.houses().size() > 24 and Map.houses().size() < 60, "河畔里连同看得见的楼 %d 栋" % Map.houses().size())
	_shut(city)
	for k: String in Map.points():
		_no(k == "院心" or not city.route(Map.P["院心"], Map.P[k]).is_empty(), "从院心走不到" + k)
	await _bots(city, 40)
	await _climbs()
	await _work()
	await _pole()
	_landmarks(city)
	_packets()
	_weak()
	_fingers()
	await _blocks(city)
	print("✓ 走着玩的城：十二块处处走得到、口子过得去、翻得过；两台手机说的话对得上" if fails == 0 else "✗ %d 处不对" % fails)
	quit(1 if fails > 0 else 0)


func _body(stage: String, at: Vector2) -> CharacterBody3D:
	var w := Walker.new()
	w.bare = true
	root.add_child(w)
	w.setup("qing", stage, Map.to3(at))
	w.collision_layer = 0
	return w


## 这一块堵严了：从头一个点往外灌水，灌不出去
func _shut(city: Node3D) -> void:
	const C := 0.25
	var b := Map.BOUNDS.grow(10.0)
	var w := int(b.size.x / C)
	var h := int(b.size.y / C)
	var full := PackedByteArray()
	full.resize(w * h)
	for q: Array in city._block:
		var half: Vector2 = (q[1] as Vector2) * 0.5 + Vector2(0.2, 0.2)
		var r := Rect2(q[0], Vector2.ZERO).grow(half.length())
		for x in range(maxi(0, int((r.position.x - b.position.x) / C)), mini(w, int((r.end.x - b.position.x) / C) + 1)):
			for y in range(maxi(0, int((r.position.y - b.position.y) / C)), mini(h, int((r.end.y - b.position.y) / C) + 1)):
				var p := b.position + Vector2(x + 0.5, y + 0.5) * C
				var d := (p - (q[0] as Vector2)).rotated(-float(q[2])).abs()
				if d.x < half.x and d.y < half.y:
					full[y * w + x] = 1
	var at := func(p: Vector2) -> int: return int((p.y - b.position.y) / C) * w + int((p.x - b.position.x) / C)
	var todo := PackedInt32Array([at.call(Map.P[Map.points()[0]])])
	full[todo[0]] = 2
	var out := Vector2.INF
	while not todo.is_empty():
		var i := todo[-1]
		todo.resize(todo.size() - 1)
		var x := i % w
		var y := i / w
		if x == 0 or y == 0 or x == w - 1 or y == h - 1:
			out = b.position + Vector2(x, y) * C
			break
		for j: int in [i - 1, i + 1, i - w, i + w]:
			if full[j] == 0:
				full[j] = 2
				todo.append(j)
	_no(not out.is_finite(), "%s 没堵严，从 %s 漏出去了" % [Map.area, out])


## 十二块一块块搭：块里每个点、每处地点、每个车站、每个口子都走得到，灌水灌不出去；过了口子落在隔壁，两头对得上
func _blocks(was: Node3D) -> void:
	was.get_parent().get_children().filter(func(n: Node) -> bool: return n is Node3D).map(func(n: Node) -> void: n.free())
	Map.whole = true
	for id: String in Map.AREAS:
		Map.area = id
		var city: Node3D = City.new()
		root.add_child(city)
		city.build()
		city.settle([])
		for i in 3:
			await physics_frame
		var first: Vector2 = Map.P[Map.points()[0]]
		var ok := func(p: Vector2, room: float, what: String) -> void:
			var n: Vector2 = city.near(p)
			_no(n.is_finite() and n.distance_to(p) <= room and (n.distance_to(first) < 1.0 or not city.route(first, n).is_empty()), "%s：「%s」走不到" % [Map.AREAS[id]["名"], what])
		if id in Map.LAID:            # 没铺的块楼当中还有缝，铺的时候堵
			_shut(city)
		for k: String in Map.points():
			ok.call(Map.P[k], 2.0, k)
			_no(Map.area_at(Map.P[k]) == id, "「%s」该在%s，算成了%s" % [k, id, Map.area_at(Map.P[k])])
		_stands(city, id)
		for q: Dictionary in Map.plan["地点"]:
			if q["块"] == id and q["里外"] == "外":
				ok.call(Vector2(q.x, q.y), float(q["圈"]), q["名"])
		for q: Dictionary in Map.plan["车站"]:
			if q["块"] == id:
				ok.call(Vector2(q.x, q.y), 3.0, q["名"] + q["方式"])
		for m: Dictionary in Map.MOUTHS:
			ok.call(m.mid + m.out * 1.2, 0.8, "去%s的口子" % m.name)
			_no(Map.crossed(m.mid + m.out * 1.2).get("to", "") == m.to and Map.crossed(m.back).is_empty(), "%s 去 %s 的线没画对" % [id, m.to])
			_no(Map.area_at(m.land) == m.to and Map.area_at(m.back) == id, "%s 去 %s，落脚的地方算错了块" % [id, m.to])
			_no(Vector2(sin(m.face), -cos(m.face)).dot(m.out) > 0.7, "从 %s 过去 %s 脸朝反了" % [id, m.to])
		await _bots(city, 4)
		await _mouth(city, id, ok)
		if id == "yangfang":
			await _climbs()
		city.free()
	Map.whole = false
	Map.area = "hepan"
	for id: String in Map.AREAS:
		if not (id in Map.LAID):
			_no(Map.toward(id).is_empty(), "没铺的块「%s」不该指路过去" % id)
	_no(Map.toward("yangfang").get("to") == "yangfang", "铺好的块指不过去")


## 城图上写着「地点」归哪一块，按路算出来的也得是那一块；我在这一块、TA 去随便哪一处，都站得住脚。
## 广播室写在学校街、离老厂的路更近：从前我在老厂的时候 TA 一去广播室，落脚点是无穷远，人从此没了
func _stands(city: Node3D, id: String) -> void:
	var road := Road.new()
	road.city = city
	var view: Node = load("res://scripts/walk/city_view.gd").new()
	view.city = road
	for q: Dictionary in Map.plan["地点"]:
		var p := Vector2(float(q.x), float(q.y))
		view._zone_at[str(q.id)] = p
		view._zone_in[str(q.id)] = str(q["块"])
		if q["块"] == id:
			_no(Map.area_at(p) == id, "「%s」写着在%s，算成了%s" % [q["名"], id, Map.area_at(p)])
	if id in Map.LAID:
		for z: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json")).map.zones:
			for r: String in ["qing", "mei"]:
				var at: Vector2 = view._beside(view.zone_at(str(z.id), str(z.scene)), r)
				_no(at.is_finite(), "我在%s，%s 去「%s」没处站：%s" % [id, r, z.id, at])
	view.free()
	road.free()


## 替 walk.gd 应一声：这一块搭好了，离得最近能站的是哪儿
class Road extends Node3D:
	var on := true
	var city: Node3D
	func near_road(p: Vector2) -> Vector2:
		return city.near(p)


## 地铁口占了地方以后，这一块照样走得通：开着的那几年（old、now）各算一遍。占地照 metro_mouth.gd 的宽，深照图上写的
func _mouth(city: Node3D, id: String, ok: Callable) -> void:
	for q: Dictionary in Map.plan["车站"]:
		if q["块"] != id or not q.has("朝"):
			continue
		_no(["old", "mil", "now"].map(func(l: String) -> String: return Map.stop_in(q, l)) in [["open", "shut", "open"], ["", "", "open"]], "%s 哪几年有口子不对" % q["名"])
		var deep: float = q["深"]
		var yaw := PI - deg_to_rad(float(q["朝"]))
		var at := Map.to3(Vector2(q.x, q.y))
		city.settle([[at + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.02 - deep * 0.5), Vector2(2.25, deep * 0.5), yaw, 3.3]])
		for i in 3:
			await physics_frame
		ok.call(Map.out_of(q)[0], 0.8, q["名"] + "地铁口门前")
		for k: String in Map.points():
			ok.call(Map.P[k], 2.0, "%s（有了地铁口以后）" % k)
		for m: Dictionary in Map.MOUTHS:
			ok.call(m.mid + m.out * 1.2, 0.8, "有了地铁口以后，去%s的口子" % m.name)
		await _bots(city, 4)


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
	# 引擎偶尔给一帧零秒的：脚没沾地的时候赶上，人不能从此没了位置
	w.jump(Map.to3(Map.P["院心"]) + Vector3.UP * 2.0)
	w.go(Vector2(0, 1), 0.0)
	w.go(Vector2(0, 1), DT)
	_no(w.position.is_finite() and w.velocity.is_finite(), "零秒的一帧把人弄没了：%s" % w.position)
	var was := w.position
	w.jump(Vector3.INF)
	_no(w.position == was, "叫人站到无穷远，人就真去了：%s" % w.position)
	w.free()


## 正顶着一根灯杆推摇杆：自己让半步过去，不钉在那儿；正对着一堵墙还是停在墙跟前，不横着溜走
func _pole() -> void:
	var far := Vector3(900, 0, 900)
	var hard := StaticBody3D.new()
	hard.collision_layer = 1
	for q: Array in [[Vector3(20, 1, 20), Vector3(0, -0.5, 0)], [Vector3(0.24, 4, 0.24), Vector3(0, 2, 3)], [Vector3(12, 4, 0.3), Vector3(0, 2, -4)]]:
		var c := CollisionShape3D.new()
		c.shape = BoxShape3D.new()
		c.shape.size = q[0]
		c.position = q[1]
		hard.add_child(c)
	root.add_child(hard)
	hard.position = far
	var w := _body("young", Vector2.ZERO)
	for way: float in [1.0, -1.0]:
		w.jump(far)
		for i in 3:
			await physics_frame
		for i in 90:
			await physics_frame
			w.go(Vector2(0, way), DT)
		var p: Vector3 = w.position - far
		if way > 0.0:
			_no(p.z > 4.0, "顶着灯杆过不去：%s" % p)
		else:
			_no(p.z > -4.2 and absf(p.x) < 0.6, "顶着墙溜开了：%s" % p)
	w.free()
	hard.free()


func _bots(city: Node3D, trips: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var spots: Array = Map.points().map(func(k: String) -> Vector2: return Map.P[k])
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
			if float(b[2]) > (400.0 if Map.whole else 240.0):       # 眼下最远三百多米，全城六百米，老人一秒两米也该到了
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
		if not Map.BOUNDS.has_point(Vector2(c.a.x, c.a.z)):      # a、b 写的是（x, 高, y）
			continue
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
	for k: String in Map.points():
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
	touch.call(2, h.buttons().filter(func(q: Array) -> bool: return q[0] == "call")[0][1], true)
	touch.call(2, h.buttons().filter(func(q: Array) -> bool: return q[0] == "call")[0][1], false)
	_no("call" in got and not "tap" in got, "第三根手指按不着喊")
	_no(h.stick.y < -0.9, "按别处的时候摇杆松了")
	touch.call(0, Vector2(300, 640), false)
	touch.call(1, Vector2(1260, 400), false)
	_no(h.stick == Vector2.ZERO and not h.turning and not "tap" in got, "松手以后还在走")
	touch.call(0, Vector2(900, 500), true)
	touch.call(0, Vector2(904, 500), false)
	_no("tap" in got, "点一下地没认出来")
	h.free()
