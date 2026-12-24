extends SceneTree
## 脸上的肌肉（muscles3d.gd）：联动、先后、不齐，还有别把眼皮、嘴唇推穿。
##   godot --headless --path client -s res://tests/unit_muscles.gd

const Muscles := preload("res://scripts/world3d/muscles3d.gd")
var failed := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		print("✗ ", what)


func _hold(p: Dictionary, look := Vector2.ZERO, blink := 0.0, secs := 2.0) -> Dictionary:
	var m := Muscles.new()
	m._lean = 0.1
	m.step(0.0, {}, Vector2.ZERO, 0.0)
	for i in int(secs * 60.0):
		m.step(1.0 / 60.0, p, look, blink)
	return m.out


## 一张带两个键的小网格；reach：推满了各挪几米
func _patch(reach: Dictionary) -> MeshInstance3D:
	var m := ArrayMesh.new()
	for k: String in reach:
		m.add_blend_shape(k)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	var key := []
	key.resize(3)
	key[0] = a[Mesh.ARRAY_VERTEX]
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [key, key])
	m.set_meta(Muscles.Pack.REACH, reach)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	return mi


## 眼裂还剩几成（1 = 平常睁着）：各个键占掉多少，见 muscles3d.gd 的 LID
func _slit(o: Dictionary) -> float:
	var l: Dictionary = Muscles.LID
	return (1.0 - l.down * float(o.eyeLookDownLeft) - l.squint * float(o.eyeSquintLeft) - l.cheek * float(o.cheekSquintLeft)
		- l.up * float(o.eyeLookUpLeft) + l.wide * float(o.eyeWideLeft) - float(o.eyeBlinkLeft) / float(l.shut))


func _initialize() -> void:
	var calm := _hold({})
	for k: String in calm:
		check(float(calm[k]) < (0.24 if k.begins_with("mouthSmile") else 0.12), "没表情时 %s 该是松的：%.2f" % [k, calm[k]])
	# 真笑带脸颊和下眼皮，浅浅一笑不带
	var grin := _hold({"smile": 1.0})
	check(float(grin.cheekSquintLeft) > 0.6 and float(grin.eyeSquintLeft) > 0.2, "笑开了脸颊和下眼皮得跟上")
	check(float(_hold({"smile": 0.25}).cheekSquintLeft) < 0.05, "浅浅一笑只动嘴角")
	check(absf(float(grin.mouthSmileLeft) - float(grin.mouthSmileRight)) > 0.03, "左右嘴角不该一样高")
	# 难过抬眉头、不抬眉梢
	var sad := _hold({"smile": -1.0, "brow_up": 0.6})
	check(float(sad.browInnerUp) > 0.6 and float(sad.browOuterUpLeft) < 0.2, "难过时只抬眉头")
	# 眼皮跟着眼珠
	check(_slit(_hold({}, Vector2(0, -1))) < 0.7, "往下看上眼皮要跟着垂")
	check(float(_hold({}, Vector2(0, 1)).eyeLookUpLeft) > 0.9, "往上看眼皮要跟着抬")
	# 眼裂：醒着怎么挤都留一条缝；眨到底正好合上，上下眼皮不叠
	for p: Dictionary in [{"smile": 1.0, "squint": 1.0}, {"happy": 1.0}, {"wide": 1.0}, {"brow_knit": 1.0, "squint": 1.0}]:
		for b in [0.0, 0.5, 1.0]:
			var o := _hold(p, Vector2(0.3, -0.6), b)
			var slit := _slit(o)
			check(slit > -0.03, "%s 眨到 %.1f 眼皮穿了：%.2f" % [p, b, slit])
			check(b > 0.0 or slit > 0.2, "%s 醒着却闭了眼：%.2f" % [p, slit])
			check(b < 1.0 or slit < 0.03, "%s 眨到底没合上：%.2f" % [p, slit])
			for k: String in o:
				check(float(o[k]) >= 0.0 and float(o[k]) <= 1.0, "%s 出了界：%.2f" % [k, o[k]])
	# 眨眼：合得快、睁得慢，九到十一帧（三十帧一秒）
	var top := 0.0
	var at := 0.0
	var shut_at := -1.0
	while Muscles.blink_curve(at) >= 0.0:
		var b := Muscles.blink_curve(at)
		if b >= 0.999 and shut_at < 0.0:
			shut_at = at
		top = maxf(top, b)
		at += 0.002
	check(top >= 0.999 and shut_at < at * 0.4 and at > 0.27 and at < 0.38, "眨眼 %.2f 秒，%.2f 秒合上" % [at, shut_at])
	# 先后：眉眼先到，嘴慢半拍
	var m := Muscles.new()
	m.step(0.0, {}, Vector2.ZERO, 0.0)
	for i in 6:
		m.step(1.0 / 60.0, {"smile": 1.0, "brow_up": 1.0}, Vector2.ZERO, 0.0)
	check(float(m._au.au2) > float(m._au.au12) + 0.15, "眉毛该比嘴角先到")
	# 盯着一处：眼珠隔一两秒小跳一下，跳得小、跳得快；两只眼看向同一处，近的收得多
	var g := Muscles.new()
	var was := Vector2.ZERO
	var jumps := 0
	var widest := 0.0
	for i in 600:
		g.step(1.0 / 60.0, {}, Vector2.ZERO, 0.0)
		jumps += 1 if g.eyes.distance_to(was) > 0.006 else 0
		widest = maxf(widest, g.eyes.length())
		was = g.eyes
	check(jumps >= 4 and jumps <= 24 and widest < 0.03, "十秒里眼珠跳了 %d 下，最远 %.1f 度" % [jumps, rad_to_deg(widest)])
	var far: float = g.eye_turn(-1.0).y - g.eye_turn(1.0).y
	for i in 60:
		g.step(1.0 / 60.0, {}, Vector2(0.0, -1.0), 0.0)
	var near: float = g.eye_turn(-1.0).y - g.eye_turn(1.0).y
	check(far > 0.02 and near > far * 2.0, "两眼没往中间收：远 %.3f 近 %.3f" % [far, near])
	# 一个键显卡要把整张网格多算一遍：嘴角在脸上挪一厘米，在眼白上只挪一丝，眼白那张就不写；走近了再补上
	var face := _patch({"eyeBlinkLeft": 0.015, "mouthSmileLeft": 0.013})
	var white := _patch({"eyeBlinkLeft": 0.015, "mouthSmileLeft": 0.0009})
	var q := Muscles.find([face, white])
	for on: bool in [false, true]:
		q.fine = on
		for i in 60:
			q.step(1.0 / 60.0, {"smile": 1.0}, Vector2.ZERO, 0.0)
		check(face.get_blend_shape_value(1) > 0.5, "脸上的嘴角该动")
		check((white.get_blend_shape_value(1) > 0.5) == on, "眼白上的嘴角键，%s" % ("近了该写" if on else "远了不该写"))
	face.free()
	white.free()
	print("unit_muscles ", "全过" if failed == 0 else "%d 处不对" % failed)
	quit(1 if failed > 0 else 0)
