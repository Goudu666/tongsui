extends SceneTree
## 镜头表（world3d/shots3d.gd）：五个岁数、远近高低各种站法，算出来的机位都得像话。
## 脸够大（说话 ≥120，要紧的一眼 ≥220）、两个人都在画面里、不钻地、不扎进铺子、不越轴。

const S := preload("res://scripts/world3d/shots3d.gd")
var fails := 0


func ok(yes: bool, what: String) -> void:
	if not yes:
		fails += 1
		printerr("✗ ", what)


func _initialize() -> void:
	var n := 0
	for tall: float in [0.98, 1.35, 1.78, 2.05, 1.92]:           # 脑袋正中离地（三岁、小学、少年、青年、老年，乘过 1.3）
		for gap: float in [0.45, 0.8, 1.3, 2.0]:
			for ground: float in [0.0, 3.2]:
				for drop: float in [0.0, 0.18]:
					n += 1
					_check(tall, gap, ground, drop)
	# 推拉都有头：再久也不会推到脸上、拉没了
	for k: String in S.TABLE:
		var p := float(S.TABLE[k].get("push", 0.0))
		var last := 1.0
		for i in 400:
			var z := S.zoom_at(p, i * 0.25)
			ok(z <= 1.0 + S.PUSH_MAX + 0.001 and z >= S.PULL_MIN - 0.001, "%s 推拉过头 %.2f" % [k, z])
			ok(absf(z - last) < 0.12, "%s 推拉有一跳" % k)
			last = z
	# 还镜头：头尾就是两份取景本身
	var a := S.frame("close", [Vector3(0, 1.8, 0)], [30.0], 0.0, 0.0)
	var b := S.frame("wide", [Vector3(0, 1.8, 0)], [30.0], 0.0, 0.0)
	ok(is_equal_approx(S.blend(a, b, 0.0).mm, a.mm) and (S.blend(a, b, 1.0).eye as Vector3).is_equal_approx(b.eye), "blend 头尾不对")
	# 前头有一溜矮花池：仰拍也得从上头看过去，不能一脸叶子
	for tall: float in [0.98, 1.35, 2.05]:
		var h := Vector3(5, tall, 0)
		var fence := [[0.0, 12.0, 2.4, 0.66]]
		var f := S.frame("low", [h, h + Vector3(0.9, 0, 0)], [30.0, -30.0], 0.0, 0.0, {}, fence)
		ok(not S._fenced(f.eye, h + Vector3(0.45, -0.45, 0), fence), "花池挡住了 高%.2f" % tall)
	print("镜头表：%d 个镜头 × %d 种站法，%d 处不对" % [S.TABLE.size(), n, fails])
	quit(1 if fails > 0 else 0)


func _check(tall: float, gap: float, ground: float, drop: float) -> void:
	var l := Vector3(5.0, ground + tall, 0.0)
	var r := Vector3(5.0 + gap, ground + tall - drop, -0.08)
	for k: String in S.TABLE:
		var s: Dictionary = S.TABLE[k]
		var tag := "%s 高%.2f 隔%.2f 地%.1f" % [k, tall, gap, ground]
		var both: bool = str(s.who) == "pair" or s.get("over", false)
		for swap in ([false, true] if not both or s.get("over", false) else [false]):
			var heads := [r, l] if swap else [l, r]
			var faces := [-38.0, 38.0] if swap else [38.0, -38.0]
			for t: float in [0.0, 1.5, 4.0]:
				var f := S.frame(k, heads, faces, ground, t, {"at": l + Vector3(gap * 0.5, -0.5, 0.1)} if s.has("span") else {})
				ok(f.eye.y >= ground + S.FLOOR - 0.001, "%s 镜头钻地 %.2f" % [tag, f.eye.y])
				ok(f.eye.z >= S.Z_NEAR - 0.001, "%s 镜头扎进铺子 %.2f" % [tag, f.eye.z])
				ok(absf(f.yaw) < 80.0, "%s 越轴 %.0f" % [tag, f.yaw])
				ok(f.mm >= 20.0 and f.mm <= 135.0, "%s 焦段 %.0f" % [tag, f.mm])
				if s.has("span") or str(s.who) == "thing":
					continue
				var one := S.seen(f, heads[0])
				ok(absf(one.x) < 0.86 and absf(one.y) < 0.86, "%s 人出画 %s" % [tag, one])
				if t == 0.0 and k in ["close", "face", "over"]:
					ok(one.z >= 215.0, "%s 脸只有 %.0f" % [tag, one.z])
				if t == 0.0 and k == "two" and gap <= 1.3:
					ok(one.z >= 118.0, "%s 脸只有 %.0f" % [tag, one.z])
				if s.get("over", false):
					var two := S.seen(f, heads[1])
					ok(two.x * one.x < 0.0 and absf(two.x) < 1.6, "%s 肩膀不在画面边上 %s / %s" % [tag, one, two])
				elif str(s.who) == "pair":
					var a := S.seen(f, l)
					var b := S.seen(f, r)
					ok(a.x < b.x, "%s 左右反了" % tag)
					ok(maxf(absf(a.x), absf(b.x)) <= S.ROOM + 0.02, "%s 框不下 %.2f %.2f" % [tag, a.x, b.x])
