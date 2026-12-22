extends SceneTree
## 走路像不像真人走：转一整圈步子，量大腿、膝盖、躯干的角度和身子上下颠多少，跟步态资料上的范围对。
##   godot --headless --path client -s res://tests/unit_gait.gd -- --say
## 资料上青壮年：膝盖摆动时最多弯六十度上下，着地前后只弯几度；髋往前三十度、往后十五度起；全身重心上下五厘米。
## 小孩、老人没有找到同样细的数，只查大方向（老人步子碎、膝盖打不直、上身往前探）。

const Figure := preload("res://scripts/world3d/figure3d.gd")
var failed := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		print("✗ ", what)


func _initialize() -> void:
	var say := "--say" in OS.get_cmdline_user_args()
	var got := {}
	for role in ["qing", "mei"]:
		for st in ["childhood", "teen", "young", "middle", "old"]:
			var f := Figure.new()
			root.add_child(f)
			f.build(role, st)
			f.walking = true
			var m := {}
			for i in 150:
				f.phase = fmod(i / 33.0, 1.0)
				f.animate(1.0 / 30.0)
				if i < 80:
					continue
				var at := func(n: String) -> Vector3: return f._rel(f.j[n]).origin
				var th: Vector3 = at.call("kn_r") - at.call("th_r")
				var sk: Vector3 = at.call("an_r") - at.call("kn_r")
				var up: Vector3 = at.call("neck") - at.call("hips")
				var arm: Vector3 = at.call("el_r") - at.call("sh_r")
				var v := {"thigh": rad_to_deg(atan2(th.z, -th.y)), "knee": rad_to_deg(th.angle_to(sk)), "arm": rad_to_deg(atan2(arm.z, -arm.y)),
					"lean": rad_to_deg(atan2(up.z, up.y)), "bob": (at.call("hips") as Vector3).y * 1000.0}
				for k: String in v:
					var q: Vector2 = m.get(k, Vector2(INF, -INF))
					m[k] = Vector2(minf(q.x, v[k]), maxf(q.y, v[k]))
			var name := "%s_%s" % [role, st]
			got[name] = m
			if say:
				print("%-15s 大腿 %3.0f..%2.0f  膝 %2.0f..%2.0f  上臂 %3.0f..%2.0f  上身 %2.0f..%2.0f 度  颠 %2.0f 毫米  步长 %.2f 米" % [name, m.thigh.x, m.thigh.y, m.knee.x, m.knee.y, m.arm.x, m.arm.y, m.lean.x, m.lean.y, m.bob.y - m.bob.x, f._stride_len() * 0.5])
			if st in ["young", "middle"]:
				check(m.thigh.x < -10.0 and m.thigh.y < 40.0, "%s 大腿该往后伸得开：%.0f 到 %.0f 度" % [name, m.thigh.x, m.thigh.y])
				check(m.knee.x < 12.0 and m.knee.y > 48.0 and m.knee.y < 70.0, "%s 膝盖 %.0f 到 %.0f 度" % [name, m.knee.x, m.knee.y])
				check(m.bob.y - m.bob.x < 62.0 and m.bob.y - m.bob.x > 25.0, "%s 上下颠了 %.0f 毫米" % [name, m.bob.y - m.bob.x])
				check(m.lean.x > -2.5 and m.lean.y < 9.0, "%s 上身往后仰着走：%.0f 到 %.0f 度" % [name, m.lean.x, m.lean.y])
			f.free()
	check(got.qing_old.lean.x > got.qing_young.lean.y and got.qing_old.knee.x > got.qing_young.knee.x, "老人该往前探、膝盖打不直")
	print("unit_gait ", "全过" if failed == 0 else "%d 处不对" % failed)
	quit(1 if failed > 0 else 0)
