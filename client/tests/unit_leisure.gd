extends "res://tests/unit_pursuit.gd"
## 消遣（leisure3d.gd）：下棋、照相、暗房洗照片，每样的每出小动作都演一遍；
## 棋一步一步照规则查；手真捏着那颗子；对着下的两个人看见的是同一盘；照相机贴着眼、两手没离开机身；夹子尖夹着照片
##   godot --headless --path client -s res://tests/unit_leisure.gd -- --say
const Toys := preload("res://scripts/world3d/toys3d.gd")
const Leisure := preload("res://scripts/world3d/leisure3d.gd")
const STEP := 1.0 / 30.0


func _which() -> Array:
	return Pursuit.Leisure.ALL


func _rest() -> void:
	_rules()
	_touch()
	_together()


## 三盘棋每一步都合走法：将士不出九宫、象不过河不塞眼、马不别腿、车炮不隔子（炮吃子正好隔一颗）、兵不后退
func _rules() -> void:
	for g in Toys.GAMES.size():
		var men := {}
		for i in 32:
			var q: Array = Toys.opening()[i]
			men[q[0] * 9 + q[1]] = [i / 16, Toys.BACK[q[1]] if q[0] in [0, 9] else ("C" if q[0] in [2, 7] else "P")]
		for k in Toys.plies(g):
			var m := (Toys.GAMES[g] as String).get_slice(" ", k)
			var a := Vector2i(int(m[1]), int(m[0]))
			var b := Vector2i(int(m[3]), int(m[2]))
			var one: Variant = men.get(a.y * 9 + a.x)
			var hit: Variant = men.get(b.y * 9 + b.x)
			var ok: bool = one != null and one[0] == k % 2 and (hit == null or hit[0] != one[0]) and _legal(men, one[1], one[0], a, b, hit != null)
			_need(ok, "第 %d 盘第 %d 步 %s 不合规则" % [g + 1, k + 1, m])
			if not ok:
				break
			var now := Toys.after(g, k + 1)
			_need((int(now.took) >= 0) == (hit != null) and (now.at[now.who] as Vector3).is_equal_approx(Toys.spot(b.y, b.x)), "第 %d 盘第 %d 步摆得不对" % [g + 1, k + 1])
			men.erase(a.y * 9 + a.x)
			men[b.y * 9 + b.x] = one


func _between(men: Dictionary, a: Vector2i, b: Vector2i) -> int:
	var way := (b - a).sign()
	var n := 0
	var q := a + way
	while q != b:
		n += int(men.has(q.y * 9 + q.x))
		q += way
	return n


func _legal(men: Dictionary, kind: String, side: int, a: Vector2i, b: Vector2i, eats: bool) -> bool:
	var d := b - a
	var w := d.abs()
	var y := b.y if side == 0 else 9 - b.y
	var ahead := d.y if side == 0 else -d.y
	match kind:
		"K":
			return w.x + w.y == 1 and y <= 2 and b.x in [3, 4, 5]
		"A":
			return w == Vector2i(1, 1) and y <= 2 and b.x in [3, 4, 5]
		"B":
			return w == Vector2i(2, 2) and y <= 4 and not men.has((a.y + d.y / 2) * 9 + a.x + d.x / 2)
		"N":
			var leg := Vector2i(a.x + d.x / 2, a.y) if w.x == 2 else Vector2i(a.x, a.y + d.y / 2)
			return (w == Vector2i(1, 2) or w == Vector2i(2, 1)) and not men.has(leg.y * 9 + leg.x)
		"R":
			return (w.x == 0) != (w.y == 0) and _between(men, a, b) == 0
		"C":
			return (w.x == 0) != (w.y == 0) and _between(men, a, b) == int(eats)
	var crossed := (a.y if side == 0 else 9 - a.y) >= 5
	return ahead == 1 and w.x == 0 or crossed and w == Vector2i(1, 0)


func _touch() -> void:
	for who: Array in [["qing", "young", 0.9], ["mei", "young", 0.2], ["mei", "childhood", 0.5], ["qing", "old", 0.7]]:
		var f := _build(who[0], who[1])
		f.skill = who[2]
		var H: float = f.height
		for what: String in ["board", "lens", "tray"]:
			_start(f, what)
			var off := {}
			var how: RefCounted = f._everyday().pursuit.leisure
			for i in int({"board": 70.0, "lens": 60.0, "tray": 56.0}[what] / STEP):
				f.animate(STEP)
				if i < 40 or f._everyday().pursuit._now(what, f.loop_t).name != "":
					continue
				var hand := func(n: String) -> Vector3: return f._rel(f.j["hand_" + n]) * (f._pose["ik_of_" + n] as Vector3)
				match what:
					"board":
						if how.last.get("grip", false) and how.last.has("man"):
							var tip: Vector3 = hand.call("l" if how.last.near > 0.0 else "r")
							_note(off, "手离棋子", tip.distance_to((how.last.man as Vector3) + Vector3(0, Toys.MAN.y * 0.9 * H, 0)))
					"lens":
						var cam: Node3D = f.props.slr
						for n: String in ["l", "r"]:
							if float(f._pose["w_" + n]) > 0.98:
								var at: Vector3 = cam.transform.affine_inverse() * (hand.call(n) as Vector3)
								_note(off, "手离机身", maxf(0.0, maxf(absf(at.x) - 0.040 * H, maxf(absf(at.y) - 0.024 * H, absf(at.z) - 0.036 * H))))
						if float(how.last.eye) >= 0.0:
							_note(off, "相机离眼睛", maxf(0.0, float(how.last.eye) - 0.040 * H))
					"tray":
						var stick: Node3D = f.props.get("tongs")
						if stick != null and stick.visible:
							# 纸提在半空挪的时候，纸和夹子一块儿跟着姿势过渡，比刚算出来的地方晚一两帧：和画出来的那张纸比
							var paper: Vector3 = f._pose.prop_at if how.last.dip < 0 and f.props.has("print") and (f.props.print as Node3D).visible else how.last.bite
							_note(off, "夹子尖离照片", (stick.transform * (Vector3(0, -0.076, 0) * H)).distance_to(paper))
			for k: String in off:
				var list: Array = off[k]
				list.sort()
				var v: float = list[list.size() * 9 / 10] * 1000.0
				var most: float = {"手离棋子": 12.0, "手离机身": 14.0, "相机离眼睛": 30.0, "夹子尖离照片": 14.0}[k]
				_need(v < most and list.size() > 20, "%s %s %s：%s %.0f 毫米（%d 帧）" % [who[0], who[1], what, k, v, list.size()])
				if say:
					print("%s %s %s：%s %.1f 毫米（%d 帧）" % [who[0], who[1], what, k, v, list.size()])
			_need(not off.is_empty(), "%s %s %s：一帧都没量着" % [who[0], who[1], what])
		f.free()


func _note(off: Dictionary, k: String, v: float) -> void:
	if not off.has(k):
		off[k] = []
	(off[k] as Array).append(v)


## 对着下的两个人：棋盘上每颗子在世界里是同一个地方，一人一步，谁也不替谁走
func _together() -> void:
	var a := _build("qing", "young", 1)
	var b := _build("mei", "middle", -1)
	var gap := 0.66
	for f: Node3D in [a, b]:
		var side := -1.0 if f == a else 1.0
		f.position.x = side * gap
		f.place = {"yaw": -side * deg_to_rad(80.0), "seat": 0.38, "own": true, "table": 0.56, "edge": gap - 0.26, "board": Vector3(-side * gap, 0.572, 0.03), "crate": side < 0.0, "mate": b if f == a else a}
		_start(f, "board")
	b.loop_t += 7.3      # 后来的那位，钟不一样
	var worst := 0.0
	var both := 0
	var turns := {}
	for i in int(80.0 / STEP):
		a.animate(STEP)
		b.animate(STEP)
		if i < 60:
			continue
		var x: Dictionary = a._everyday().pursuit.leisure.last
		var y: Dictionary = b._everyday().pursuit.leisure.last
		for n in [0, 9, 20, 31]:
			var p: Vector3 = (a.j.root as Node3D).global_transform * ((x.on as Transform3D) * ((x.put[n] as Vector3) * float(x.unit)))
			var q: Vector3 = (b.j.root as Node3D).global_transform * ((y.on as Transform3D) * ((y.put[n] as Vector3) * float(y.unit)))
			worst = maxf(worst, p.distance_to(q))
		both += int(x.has("grip") and y.has("grip"))
		for r: Dictionary in [x, y]:
			if r.get("grip", false):
				turns["a" if r == x else "b"] = true
	_need(worst < 0.030, "两个人看见的不是同一盘棋：差 %.0f 毫米" % (worst * 1000.0))
	_need(both == 0, "两个人一块儿伸手 %d 帧" % both)
	_need(turns.size() == 2, "只有 %s 在走" % [turns.keys()])
	if say:
		print("对着下：同一颗子两边差 %.1f 毫米" % (worst * 1000.0))
	a.free()
	b.free()
