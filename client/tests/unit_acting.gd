extends SceneTree
## 两位主角青年时的表演（acting3d.gd）：每一出都演得完，脚不陷地、不悬空，手碰得到该碰的地方，
## 停住了还在动，左右镜像，眼睛比头先到。
##   godot --headless --path client -s res://tests/unit_acting.gd
const Figure := preload("res://scripts/world3d/figure3d.gd")
const Acting := preload("res://scripts/world3d/acting3d.gd")
const DT := 1.0 / 60.0
var bad := 0


func _need(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("✗ ", what)


func _build(role: String, what: String, dir := 1) -> Node3D:
	var f: Node3D = Figure.new()
	root.add_child(f)
	f.build(role, "young")
	f.set_process(false)
	f.dir = dir
	if what == "talk":
		f.loop = what
	elif what != "idle":
		f.emote = what
	return f


## 鞋底离地多少米（脚踝减去脚踝高）
func _sole(f: Node3D, n: String) -> float:
	return f._rel(f.j["an_" + n]).origin.y - float(f._spec.ankle)


func _initialize() -> void:
	await process_frame
	Figure.humans = true
	for key: String in Acting.PLAYS:
		var role := key.get_slice("_", 0)
		var what := key.get_slice("_", 1)
		var f := _build(role, what)
		var other := _build(role, what, -1)
		var low := INF
		var high := 0.0
		var miss := 0.0
		var still := 0.0
		var skew := 0.0
		var before := Vector3.ZERO
		for i in int((16.5 if what == "idle" else (8.5 if what == "talk" else 2.4)) / DT):
			f.animate(DT)
			other.animate(DT)
			var t := (i + 1) * DT
			low = minf(low, minf(_sole(f, "l"), _sole(f, "r")))
			if t > 1.2:
				high = maxf(high, minf(_sole(f, "l"), _sole(f, "r")))
			for n: String in ["l", "r"]:
				if float(f._pose.get("w_" + n, 0.0)) > 0.98 and (f._vel.get("ik_at_" + n, Vector3.ZERO) as Vector3).length() < 0.05:
					var got: Vector3 = f._rel(f.j["hand_" + n]) * (f._pose["ik_of_" + n] as Vector3)
					miss = maxf(miss, got.distance_to(f._pose["ik_at_" + n]))
			var head: Vector3 = f._rel(f.j.head) * Vector3(0, 0.1, 0.1)
			if t > 1.6 and t < 2.4:
				still += head.distance_to(before)
			before = head
			if absf(t - 1.5) < DT * 0.6:
				var a: Vector3 = f._rel(f.j.hand_r).origin
				var b: Vector3 = other._rel(other.j.hand_l).origin
				skew = a.distance_to(Vector3(-b.x, b.y, b.z))
		_need(low > -0.012, "%s：脚陷进地里 %.0f 毫米" % [key, -low * 1000.0])
		_need(high < 0.035, "%s：站定了两只脚还都离地 %.0f 毫米" % [key, high * 1000.0])
		_need(miss < 0.020, "%s：手离该碰的地方差 %.0f 毫米" % [key, miss * 1000.0])
		_need(still > 0.0008, "%s：停住以后像照片，头只动了 %.2f 毫米" % [key, still * 1000.0])
		_need(skew < 0.03, "%s：朝左朝右不是镜像，手差 %.0f 毫米" % [key, skew * 1000.0])
		f.free()
		other.free()
	# 眼睛先到，头后到：望街那头那一下，眼神走到一半时头还没走到一半
	var q := _build("qing", "idle")
	var eye := -1.0
	var head_at := -1.0
	for i in int(12.0 / DT):
		q.animate(DT)
		if q._since < 10.0:
			continue
		if eye < 0.0 and q._look.x > 0.04:
			eye = q._since
		if head_at < 0.0 and (q._pose.head as Vector3).y > 0.06:
			head_at = q._since
	_need(eye > 0.0 and head_at > eye, "转头时头不该抢在眼睛前头（眼 %.2f 秒，头 %.2f 秒）" % [eye, head_at])
	# 原地转身：身子转过去的半秒里，两只脚都提起来过
	var m := _build("mei", "idle")
	for i in 90:
		m.animate(DT)
	m.dir = -1
	var up := {"l": 0.0, "r": 0.0}
	for i in 45:
		m.animate(DT)
		for n: String in up:
			up[n] = maxf(up[n], _sole(m, n))
	_need(m._yaw < -0.35, "转身没转过去")
	_need(up.l > 0.015 and up.r > 0.015, "转身时脚在地上拖（左 %.0f、右 %.0f 毫米）" % [up.l * 1000.0, up.r * 1000.0])
	print("✓ 表演" if bad == 0 else "✗ 表演：%d 处" % bad)
	quit(1 if bad else 0)
