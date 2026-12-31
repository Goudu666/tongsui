extends "res://scripts/town3d/town_street.gd"
## 胡同和拐角（docs/TOWN3D.md）：出了院门往南，到胡同口拐弯往东，半道上一个死胡同，东口拐下来就是早点铺。
## 路只有两米八宽，两边的东西一律贴墙：门洞、窗、煤垛、花架子。by() 站到一堵墙跟前搭，+Z 朝路。

const LANE_WALLS := Rect2(-59.0, 23.0, 34.0, 32.0)      ## 这一块里的墙自己细搭，不走 _wall_life（平面图坐标）

static func in_lane(w: Dictionary) -> bool:
	return float(w["高"]) > 1.5 and LANE_WALLS.has_point(Vector2(w["从"][0], w["从"][1])) and LANE_WALLS.has_point(Vector2(w["到"][0], w["到"][1])) and float(w["从"][0]) < -25.0


## 站到 a、c 那堵墙跟前：离 a 有 u 米，墙皮在 z = 0，+Z 朝着 road 那一点
func by(a: Array, c: Array, u: float, road: Array, build_it: Callable) -> void:
	var d := (pt(c) - pt(a)).normalized()
	var p := pt(a) + d * u
	var n := Vector3(-d.z, 0, d.x)
	if n.dot(pt(road) - p) < 0.0:
		n = -n
	at(p + n * 0.12, atan2(n.x, n.z), build_it)


func lane() -> void:
	_lane_west()
	_lane_mouth()
	_lane_dead_end()
	_lane_east()
	_corner()
	_bridge()
	_lane_poles()
	tree(pt([-54.5, 38.9]), 3.2, 7.6, 2.2, "huai", 0.8)          # 胡同口拐角墙后头
	tree(pt([-36.2, 40.6]), 3.0, 7.2, 2.4, "huai", 0.8)          # 东半截，墙后头小院里
	tree(pt([-42.4, 54.4]), 3.4, 9.2, 3.2, "huai", 1.0)          # 死胡同尽头


# ---------------------------------------------------------------- 贴着墙的几样

## 一户人家的小院门：两根砖垛、一顶小瓦檐、两扇漆门、门牌、灯
func _yard_door(no: String, col: Color, red := true, open_ := false) -> void:
	for s: float in [-1.0, 1.0]:
		bx("oldbrick", minf(s * 0.60, s * 0.92), maxf(s * 0.60, s * 0.92), 0.0, 2.72, -0.10, 0.20)
		bx("stone", minf(s * 0.58, s * 0.95), maxf(s * 0.58, s * 0.95), 0.0, 0.42, -0.10, 0.24)
		bx("wood", minf(s * 0.52, s * 0.60), maxf(s * 0.52, s * 0.60), 0.0, 2.26, -0.02, 0.10)
		var x0 := 0.008 if s > 0.0 else -0.52
		var skin := Color(col.r, col.g, col.b)
		if open_ and s > 0.0:      # 开着半扇：里头是影壁和一点绿
			bx("c", 0.0, 0.52, 0.05, 2.20, -0.02, 0.0, Color("#4f4a52"))
			bx("lime", 0.06, 0.52, 0.30, 1.70, 0.0, 0.006)
			bx("flat", 0.16, 0.44, 0.75, 1.30, 0.006, 0.010, Color("#c2473c"))
			bx("enamel", 0.47, 0.52, 0.08, 2.20, 0.0, 0.42, skin)
		else:
			bx("enamel", x0, x0 + 0.512, 0.08, 2.20, 0.02, 0.06, skin)
			for y: float in [0.22, 1.02]:
				bx("enamel", x0 + 0.08, x0 + 0.43, y, y + (0.62 if y < 1.0 else 1.0), 0.06, 0.072, skin.darkened(0.16))
			cyl("c", Vector3(s * 0.09, 1.08, 0.075), 0.035, 0.035, 0.015, 8, BRASS)
		if red:
			bx("c", s * 0.76 - 0.10, s * 0.76 + 0.10, 0.90, 2.18, 0.20, 0.208, Color("#c2473c"))
			for k in 5:
				bx("flat", s * 0.76 - 0.05, s * 0.76 + 0.05, 0.98 + k * 0.235, 1.16 + k * 0.235, 0.208, 0.213, Color("#3a2a28"))
	bx("wood", -0.60, 0.60, 2.20, 2.32, -0.02, 0.12)
	bx("oldbrick", -0.92, 0.92, 2.32, 2.74, -0.10, 0.17)
	bx("stone", -0.60, 0.60, 0.0, 0.08, -0.02, 0.30)
	if red:
		bx("c", -0.34, 0.34, 2.40, 2.62, 0.17, 0.18, Color("#c2473c"))
	for k in 2:
		cyl("enamel", Vector3(-0.2 + k * 0.4, 2.26, 0.13), 0.045, 0.045, 0.05, 6, Color("#3f7463"))
	bx("enamel", 0.62, 0.90, 2.40, 2.56, 0.17, 0.188, Color("#2f5f9e"))
	words(no, Vector3(0.76, 2.48, 0.194), 0.0022, Color("#f4f1e6"), 24.0)
	prism([Vector2(-0.30, 2.70), Vector2(0.30, 2.70), Vector2(0.0, 3.12)], -0.90, 0.90, Color.WHITE, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0, 0.02)), "oldbrick")      # 山尖填实
	prism([Vector2(-0.40, 2.50), Vector2(0.0, 3.04), Vector2(0.40, 2.50), Vector2(0.47, 2.50), Vector2(0.0, 3.13), Vector2(-0.47, 2.50)], -1.14, 1.14, Color("#5f5048"), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0, 0.02)))      # 瓦底下的望板：从底下看上去不露天
	at(Vector3(0, 0, 0.02), 0.0, func() -> void:
		pitched(2.1, 0.62, 2.74, 0.42, "oldbrick", 0.17))


## 厨房的窗：铁栏杆、窗台上两盆葱、油烟管子往上冒汽
func _kitchen(x: float, col: Color, smoke := true) -> void:
	bx("wood", x - 0.62, x + 0.62, 1.12, 2.10, 0.0, 0.05)
	bx("glass", x - 0.55, x + 0.55, 1.19, 2.03, 0.05, 0.055, Color(0.35, 0.3, 0.1))
	for s: float in [-0.55, 0.0, 0.55]:
		bx("enamel", x + s - 0.03, x + s + 0.03, 1.15, 2.07, 0.05, 0.075, col)
	bx("stone", x - 0.72, x + 0.72, 1.02, 1.12, 0.0, 0.20)
	for k in 7:
		rod([Vector3(x - 0.54 + k * 0.18, 1.12, 0.13), Vector3(x - 0.54 + k * 0.18, 2.10, 0.13)], 0.009, IRON, 4)
	bx("c", x - 0.60, x + 0.60, 1.60, 1.625, 0.12, 0.14, IRON)
	for k in 2:
		var c := Vector3(x - 0.3 + k * 0.52, 1.12, 0.07)
		lathe(c, [[0.05, 0.0], [0.075, 0.11], [0.06, 0.11]], [Color("#a8583f"), Color("#d8d2c0")][k], 8)
		for q in 5:
			rod([c + Vector3(0, 0.1, 0), c + Vector3(0.05 * cos(q * 1.3), 0.30 + 0.03 * (q % 2), 0.05 * sin(q * 1.3))], 0.007, Color("#5f9a55"), 4)
	bx("c", x - 0.74, x + 0.74, 2.14, 2.20, 0.0, 0.30, Color("#8f9698"))
	_flue(x + 0.98, 2.05)
	if smoke:
		steam(Vector3(x + 0.98, 2.5, 0.42), 0.8, 3)


## 花架子：三层木条，摆满盆
func _flower_steps(x: float, w: float) -> void:
	small(func() -> void:
		for k in 3:
			var y := 0.22 + k * 0.30
			bx("wood", x - w * 0.5, x + w * 0.5, y - 0.03, y, 0.34 - k * 0.15, 0.50 - k * 0.15)
			for i in int(w / 0.27):
				var c := Vector3(x - w * 0.5 + 0.14 + i * 0.27, y, 0.42 - k * 0.15)
				lathe(c, [[0.05, 0.0], [0.08, 0.12], [0.07, 0.12]], [Color("#a8583f"), Color("#8f9ea0"), Color("#c8a06a")][(i + k) % 3], 8)
				var st := _leaf_tool()
				for q in 4:
					var a := TAU * q / 4.0 + i
					_card(st, c + Vector3(cos(a) * 0.05, 0.19, sin(a) * 0.05), Vector3(cos(a), 0.8, sin(a)).normalized(), 0.12, a)
				if (i + k) % 2 == 0:
					for q in 3:
						ell(c + Vector3(0.05 * cos(q * 2.1), 0.27, 0.05 * sin(q * 2.1)), Vector3.ONE * 0.03, [Color("#d9556a"), Color("#e7b14a"), Color("#efe6d8")][(i + k * 2) % 3], 6, 4)
		for s: float in [-0.5, 0.5]:
			rod([Vector3(x + s * w, 0.0, 0.50), Vector3(x + s * w, 0.90, 0.04)], 0.02, OLDWOOD, 4))
	solid(x - w * 0.5, x + w * 0.5, 0.0, 0.52, 0.9)


## 煤垛：码齐的蜂窝煤，上头盖块油毡压两块砖
func _coal(x: float, n := 6) -> void:
	briquettes(x - n * 0.085 + 0.085, 0.14, n, 6)
	b(x - n * 0.085 - 0.06, x + n * 0.085 + 0.06, 0.72, 0.745, 0.0, 0.30, Color("#3c3a3e"))
	for k in 2:
		bc("c", Vector3(x - 0.25 + k * 0.5, 0.78, 0.15), Vector3(0.24, 0.07, 0.12), 0.3 * k, 0.0, Color("#9c5546"))
	solid(x - n * 0.09, x + n * 0.09, 0.0, 0.3, 0.75)


## 白灰底子的标语
func _say(x: float, text: String, col := Color("#b3483c"), w := 3.0) -> void:
	bx("lime", x - w * 0.5, x + w * 0.5, 0.95, 1.85, 0.0, 0.012)
	words(text, Vector3(x, 1.40, 0.02), 0.0092, col, 45.0)


## 蓝搪瓷的胡同牌子
func _name_plate(x: float) -> void:
	bx("enamel", x - 0.52, x + 0.52, 1.72, 2.02, 0.0, 0.025, Color("#2f5f9e"))
	bx("flat", x - 0.49, x + 0.49, 1.75, 1.99, 0.025, 0.028, Color("#f4f1e6"))
	bx("flat", x - 0.475, x + 0.475, 1.765, 1.975, 0.028, 0.031, Color("#2f5f9e"))
	words("槐荫胡同", Vector3(x, 1.87, 0.036), 0.0038, Color("#f4f1e6"), 45.0)


## 横过胡同的一根晾衣绳：两头的竹竿绑在墙头上
func _across(a: Array, c: Array, h: float, wear: Array) -> void:
	for p: Array in [a, c]:
		rod([pt(p, 2.0), pt(p, h + 0.15)], 0.028, Color("#b89a5c"), 6)
	clothesline(pt(a, h), pt(c, h), wear, 0.10)


# ---------------------------------------------------------------- 一截一截

## 院门到胡同口：西墙高、东墙矮
func _lane_west() -> void:
	var W := [[-58.55, 46.4], [-58.55, 35.4]]
	var E := [[-55.45, 46.4], [-55.45, 36.9]]
	var road := [-57, 41]
	by(W[0], W[1], 2.3, road, func() -> void:
		_yard_door("5 号", GREEN)
		prop("stool", Vector3(1.35, 0, 0.3), 0.2, 0.9))
	by(W[0], W[1], 5.3, road, func() -> void:
		_kitchen(0.0, BLUE)
		prop("bicycle", Vector3(1.9, 0, 0.40), 0.04, 0.95)
		solid(1.0, 2.8, 0.0, 0.62, 1.0))
	by(W[0], W[1], 9.1, road, func() -> void:
		_say(0.0, "天天向上")
		_climb(Vector3(1.6, 2.4, 0.08), 0.8, 0.5, 50))
	by(E[0], E[1], 2.6, road, func() -> void:
		_climb(Vector3(0.0, 1.75, 0.10), 1.7, 0.5, 90)
		_climb(Vector3(0.4, 2.12, -0.05), 1.6, 0.22, 60)
		_climb(Vector3(-0.6, 1.0, 0.06), 0.7, 0.7, 40))
	by(E[0], E[1], 5.4, road, func() -> void:
		_flower_steps(0.0, 1.5))
	by(E[0], E[1], 8.0, road, func() -> void:      # 小孩拿粉笔在墙根画的
		for q: Array in [[-0.5, 0.75, 0.22, "#f3efe2"], [0.35, 0.62, 0.15, "#f0c45a"]]:
			_ring("chalk", Vector3(q[0], q[1], 0.012), q[2], 0.012)
		for k in 8:
			var a := TAU * k / 8.0
			r(Vector3(0.35 + cos(a) * 0.24, 0.62 + sin(a) * 0.24, 0.010), Vector3(0.09, 0.018, 0.004), 0.0, 0.0, a, Color("#f0c45a"), "flat")
		for k in 2:
			bx("flat", -0.58 + k * 0.13, -0.55 + k * 0.13, 0.78, 0.82, 0.0, 0.006, Color("#f3efe2"))
		words("小满到此一游", Vector3(0.0, 1.10, 0.012), 0.0032, Color("#efe9da"), 16.0))
	_across([-58.45, 43.0], [-55.5, 42.7], 3.45, [[0.62, 0.62, 0.62, Color("#e8e0d0"), 0, "shirt"], [1.42, 0.62, 0.62, Color("#7fa6b8"), 0, "shirt"], [2.25, 0.60, 0.70, Color("#c9605c"), 0, "sheet"]])


## 胡同口拐弯到死胡同岔口
func _lane_mouth() -> void:
	var road := [-50, 36]
	by([-58.07, 33.21], [-49.98, 34.82], 1.5, [-57, 35], func() -> void:
		_name_plate(0.0)
		_mailbox(1.05))
	by([-58.07, 33.21], [-49.98, 34.82], 4.4, road, func() -> void:
		_yard_door("9 号", PLUM, true, true)
		bench_at(Vector3(1.75, 0, 0.26), 0.0, 1.0, 0.36)
		solid(1.2, 2.3, 0.0, 0.42, 0.4)
		prop("cat_sleep", Vector3(2.05, 0.36, 0.26), 0.2))
	by([-49.98, 34.82], [-42.13, 36.39], 1.1, road, func() -> void:
		_kitchen(0.0, GREEN)
		_coal(2.2))
	by([-49.98, 34.82], [-42.13, 36.39], 5.7, road, func() -> void:
		_say(0.0, "计划用水", Color("#3f7463"))
		_downpipe(1.75, 2.7))
	var N := [[-54.75, 37.03], [-43.72, 39.24]]
	by(N[0], N[1], 1.5, road, func() -> void:
		_climb(Vector3(-0.4, 2.35, 0.08), 0.9, 0.5, 60)
		bx("redbrick", 0.7, 1.7, 0.45, 1.15, -0.01, 0.008)
		_meter(2.2, 1.35))
	by(N[0], N[1], 5.0, road, func() -> void:
		_yard_door("6 号", BLUE)
		_pots(1.75, 1.3))
	by(N[0], N[1], 8.9, road, func() -> void:
		_flower_steps(-0.6, 1.3)
		bx("lime", 0.55, 1.35, 1.25, 2.05, 0.0, 0.010)
		for q in 3:
			bx("flat", 0.62 + q * 0.22, 0.80 + q * 0.22, 1.42 + 0.1 * (q % 2), 1.68 + 0.1 * (q % 2), 0.010, 0.014, [Color("#efe6d2"), Color("#e6c06a"), Color("#d9847a")][q]))
	_across([-49.7, 34.95], [-50.4, 37.85], 3.55, [[0.75, 0.9, 0.85, Color("#dfe6e2"), 2, "sheet"], [1.75, 0.60, 0.62, Color("#e3b65a"), 0, "shirt"], [2.45, 0.5, 0.6, Color("#5d86a0"), 0, "shirt"]])


## 绿邮筒
func _mailbox(x: float) -> void:
	at(Vector3(x, 0, 0.32), 0.0, func() -> void:
		cyl("enamel", Vector3.ZERO, 0.21, 0.21, 0.12, 14, Color("#2c4a40"))
		cyl("enamel", Vector3(0, 0.12, 0), 0.18, 0.18, 0.95, 14, Color("#2f7a5b"))
		lathe(Vector3(0, 1.07, 0), [[0.22, 0.0], [0.22, 0.05], [0.14, 0.13], [0.0, 0.16]], Color("#2f7a5b"), 14, "enamel")
		bx("flat", -0.09, 0.09, 0.90, 0.93, 0.176, 0.186, Color("#1c2b26"))
		bx("flat", -0.10, 0.10, 0.52, 0.74, 0.178, 0.188, Color("#f0ead8"))
		words("邮政", Vector3(0, 0.63, 0.194), 0.0026, Color("#2f7a5b"), 24.0)
		solid(-0.2, 0.2, -0.2, 0.2, 1.2))


## 死胡同：小孩的地盘。尽头墙上画着球门，东墙根码着箱子，靠着一架断了档的梯子
func _lane_dead_end() -> void:
	var W := [[-43.55, 39.35], [-43.55, 51.35]]
	var E := [[-40.45, 39.35], [-40.45, 51.35]]
	var road := [-42, 45]
	by(W[0], W[1], 2.6, road, func() -> void:
		_yard_door("11 号", Color("#7d5a3c")))
	by(W[0], W[1], 5.6, road, func() -> void:
		_kitchen(0.0, PLUM, false)
		_pots(-0.1, 1.2))
	by(W[0], W[1], 9.6, road, func() -> void:
		_climb(Vector3(0.0, 1.9, 0.08), 1.6, 0.8, 100)
		_climb(Vector3(0.6, 0.8, 0.06), 0.8, 0.6, 40))
	by(E[0], E[1], 2.4, road, func() -> void:
		_say(0.0, "安全用电", Color("#b3483c"))
		_meter(2.1, 1.35))
	by(E[0], E[1], 6.4, road, func() -> void:
		prop("bicycle", Vector3(0.0, 0, 0.38), -0.04, 0.95)
		solid(-0.9, 0.9, 0.0, 0.62, 1.0)
		bx("redbrick", -1.1, 0.0, 1.25, 1.95, -0.01, 0.008))
	by(E[0], E[1], 10.1, road, func() -> void:      # 上房的旧梯子
		prop("crates", Vector3(-1.15, 0, 0.30), 0.05, 0.9)
		solid(-1.6, -0.7, 0.0, 0.6, 0.9)
		for s: float in [-0.2, 0.2]:
			rod([Vector3(s, 0.0, 0.72), Vector3(s, 3.15, 0.02)], 0.028, Color("#a47a4e"), 6)
		for k: int in [0, 1, 6, 8]:      # 当中断了四根档，一个人上不去，得两个人搭人梯（walk/map.gd 的「高墙」）
			var u := (k + 0.7) / 9.6
			rod([Vector3(-0.2, 3.15 * u, lerpf(0.72, 0.02, u)), Vector3(0.2, 3.15 * u, lerpf(0.72, 0.02, u))], 0.018, Color("#8a5f3e"), 5))
	by([-43.5, 51.6], [-40.5, 51.6], 1.5, road, func() -> void:      # 粉笔球门，记着比分
		for q: Array in [[-1.0, -0.96, 0.05, 1.72], [0.96, 1.0, 0.05, 1.72], [-1.0, 1.0, 1.68, 1.72]]:
			bx("chalk", q[0], q[1], q[2], q[3], 0.002, 0.010, Color("#f3efe2"))
		for k in 6:
			bx("chalk", -0.98 + k * 0.33, -0.965 + k * 0.33, 0.05, 1.68, 0.002, 0.006, Color("#cfcabd"))
		for k in 4:
			bx("chalk", -0.98, 0.98, 0.35 + k * 0.34, 0.362 + k * 0.34, 0.002, 0.006, Color("#cfcabd"))
		words("3 : 2", Vector3(0.0, 2.10, 0.015), 0.0066, Color("#f3efe2"), 30.0)
		prop("tyre", Vector3(-1.2, 0, 0.30), 0.4)
		_climb(Vector3(1.2, 2.5, 0.05), 0.6, 0.4, 40))
	prop("football_old", pt([-41.7, 47.2]), 0.5)
	_across([-43.45, 44.2], [-40.55, 44.5], 3.5, [[0.8, 1.05, 0.95, Color("#e6b7a8"), 1, "sheet"], [2.1, 1.0, 0.9, Color("#a9c9c4"), 2, "sheet"]])
	_lamp_shade(Vector3(-40.6, 2.55, -46.6), -PI * 0.5)


## 墙上伸出来的一盏搪瓷罩子灯
func _lamp_shade(p: Vector3, yaw: float) -> void:
	at(p, yaw, func() -> void:
		rod([Vector3(0, 0, 0), Vector3(0, 0.16, 0.25), Vector3(0, 0.12, 0.45)], 0.016, IRON, 5)
		lathe(Vector3(0, -0.06, 0.45), [[0.19, 0.0], [0.15, 0.07], [0.05, 0.14], [0.03, 0.18]], Color("#4f6b60"), 12, "enamel")
		ell(Vector3(0, -0.06, 0.45), Vector3.ONE * 0.05, Color("#ffe6b0"), 8, 6, "lamp")
		_add_lamp(Vector3(0, -0.25, 0.55), Color(1.0, 0.74, 0.44), 7.0, 1.4)
		halo(Vector3(0, -0.05, 0.45), 0.6, Color(1.0, 0.72, 0.40), 0.8))


## 岔口到东口
func _lane_east() -> void:
	var road := [-36, 36.6]
	var S := [[-42.04, 36.41], [-32.82, 34.11]]
	var N := [[-40.31, 39.18], [-31.83, 37.05]]
	by(S[0], S[1], 2.0, road, func() -> void:
		_yard_door("13 号", GREEN, true)
		prop("chair_plastic", Vector3(-1.45, 0, 0.38), 0.3, 0.9))
	by(S[0], S[1], 5.2, road, func() -> void:
		_kitchen(0.0, BLUE)
		_coal(-1.55, 5))
	by(S[0], S[1], 8.1, road, func() -> void:
		_climb(Vector3(0.0, 2.2, 0.08), 0.9, 0.6, 60)
		_pots(0.0, 1.3))
	by(N[0], N[1], 1.7, road, func() -> void:
		_say(0.0, "团结友爱"))
	by(N[0], N[1], 4.7, road, func() -> void:
		_yard_door("10 号", PLUM)
		prop("bucket_wood", Vector3(1.3, 0, 0.32), 0.0))
	by(N[0], N[1], 7.4, road, func() -> void:
		_flower_steps(0.0, 1.2)
		_climb(Vector3(0.3, 2.4, 0.08), 0.8, 0.4, 50))
	_across([-36.2, 35.1], [-35.6, 37.9], 3.5, [[0.7, 0.62, 0.62, Color("#d9a0a4"), 0, "shirt"], [1.5, 0.62, 0.62, Color("#eee6d4"), 0, "shirt"], [2.3, 0.55, 0.75, Color("#4f6f8c"), 0, "pants"]])


## 东口拐下来那段：路宽四米，摆得下摊子
func _corner() -> void:
	var W := [[-31.95, 33.82], [-29.69, 23.3]]
	var road := [-28.6, 29]
	by(W[0], W[1], 1.3, road, func() -> void:
		_name_plate(0.0)
		_downpipe(-0.75, 2.7))
	by(W[0], W[1], 3.6, road, func() -> void:
		prop("notice_board", Vector3(0, 1.0, 0.06), 0.0, 0.95))
	by(W[0], W[1], 6.6, road, func() -> void: _popcorn())
	by(W[0], W[1], 9.4, road, func() -> void:
		_climb(Vector3(0.0, 2.1, 0.08), 1.0, 0.6, 70)
		_pots(0.0, 1.4))
	by([-27.79, 34.96], [-26.9, 30.81], 2.1, road, func() -> void:      # 矮墙后头探过来的向日葵
		season_only(["summer", "autumn"], func() -> void:
			for k in 6:
				var c := Vector3(-1.5 + k * 0.6, 1.85 + 0.30 * ((k * 3) % 4) / 3.0, -0.35 - 0.12 * (k % 2))
				rod([Vector3(c.x, 0.4, c.z), c], 0.018, Color("#5f8a4a"), 5)
				at(c, 0.25 * sin(k * 1.7), func() -> void:
					cyl("c", Vector3(0, 0, 0.0), 0.075, 0.075, 0.03, 10, Color("#5a3b26"))
					prism(arc(0, 0, 0.17, 0.17, 12, 0.0, TAU - 0.5), 0.0, 0.012, Color("#eab63c"))
					prism(arc(0, 0, 0.085, 0.085, 10, 0.0, TAU - 0.6), 0.012, 0.03, Color("#5a3b26"))))
		_climb(Vector3(0.0, 1.35, 0.06), 1.5, 0.25, 50))
	by([-27.8, 35.12], [-27.01, 39.55], 2.2, [-30, 37], func() -> void:
		_flower_steps(0.0, 1.5))
	by([-27.01, 39.55], [-25.23, 49.64], 2.0, [-29.4, 42], func() -> void:
		_yard_door("2 号", GREEN))
	by([-27.01, 39.55], [-25.23, 49.64], 8.2, [-28, 48], func() -> void:
		_say(0.0, "尊老爱幼"))
	by([-31.81, 37.1], [-30.86, 42.51], 2.7, [-29.5, 40], func() -> void:
		_kitchen(-0.5, PLUM)
		_climb(Vector3(1.9, 2.3, 0.08), 0.8, 0.5, 50))
	by([-30.42, 44.98], [-29.38, 50.88], 3.4, [-28, 48], func() -> void:
		prop("bicycle", Vector3(0, 0, 0.4), 0.05, 0.95)
		solid(-0.9, 0.9, 0.0, 0.62, 1.0))


## 爆米花的摊子：黑葫芦似的转炉、小炭炉、长布口袋、一筐刚崩好的
func _popcorn() -> void:
	at(Vector3(0, 0, 0.62), 0.0, func() -> void:
		var black := Color("#33302f")
		cyl("c", Vector3(0, 0, 0), 0.22, 0.25, 0.34, 12, Color("#8a5a40"))
		cyl("ember", Vector3(0, 0.34, 0), 0.17, 0.17, 0.02, 12)
		for s: float in [-0.42, 0.42]:
			rod([Vector3(s - 0.10, 0, 0.12), Vector3(s, 0.58, 0), Vector3(s + 0.10, 0, -0.12)], 0.02, IRON, 5)
		var belly: Array = []
		for q: Array in [[-0.36, 0.06], [-0.24, 0.15], [0.0, 0.19], [0.22, 0.14], [0.36, 0.05]]:
			belly.append([Vector3(q[0], 0.58, 0), Vector3(0, q[1], 0), Vector3(0, 0, q[1])])
		loft(belly, black, Transform3D.IDENTITY, 12)
		rod([Vector3(0.36, 0.58, 0), Vector3(0.62, 0.58, 0), Vector3(0.62, 0.74, 0), Vector3(0.74, 0.74, 0)], 0.016, IRON, 5)
		_ring("metal", Vector3(-0.52, 0.58, 0.0), 0.10, 0.012)
		solid(-0.6, 0.75, -0.3, 0.3, 0.8))
	at(Vector3(-1.05, 0, 0.62), 0.0, func() -> void:
		lathe(Vector3.ZERO, [[0.24, 0.0], [0.30, 0.30], [0.27, 0.30]], Color("#b58a52"), 12)
		for k in 22:
			var a := k * 2.4
			ell(Vector3(cos(a) * 0.045 * sqrt(k), 0.31 + 0.05 * (1.0 - k / 22.0), sin(a) * 0.045 * sqrt(k)), Vector3(0.05, 0.04, 0.05), Color("#f7ecd0") if k % 3 else Color("#efd691"), 6, 4)
		solid(-0.3, 0.3, -0.3, 0.3, 0.4))
	at(Vector3(-2.0, 0, 0.42), 0.12, func() -> void:
		loft([[Vector3(-0.60, 0.10, 0), Vector3(0, 0.10, 0), Vector3(0, 0, 0.10)], [Vector3(-0.30, 0.15, 0), Vector3(0, 0.14, 0), Vector3(0, 0, 0.17)], [Vector3(0.25, 0.14, 0), Vector3(0, 0.13, 0), Vector3(0, 0, 0.19)], [Vector3(0.55, 0.12, 0), Vector3(0, 0.12, 0), Vector3(0, 0, 0.12)]], Color("#a89a7c")))
	stool(Vector3(1.25, 0, 0.62), 0.27, 0.15, Color("#8a5f3e"))
	board("爆米花", 0.0, 1.75, 1.0, 0.36, 0.03, Color("#d9a441"), Color("#5a2f26"), 0.0062)
	steam(Vector3(0.0, 0.8, 0.62), 0.8, 3)


## 过街的天桥：两边房顶连起来的一块水泥板，底下净高三米
func _bridge() -> void:
	at(pt([-27.6, 45.0]), 0.0, func() -> void:
		var L := 3.6
		var under := 3.0
		bx("concrete", -L, L, under, under + 0.22, -1.4, 1.4)
		for z: float in [-1.4, 1.22]:
			bx("concrete", -L, L, under - 0.16, under, z, z + 0.18)
			bx("lime", -L, L, under + 0.22, under + 0.42, z + 0.03, z + 0.15)
		for s: float in [-1.0, 1.0]:
			for i in 10:
				var x := -L + 0.1 + i * (L * 2.0 - 0.2) / 9.0
				rod([Vector3(x, under + 0.42, s * 1.31), Vector3(x, under + 1.12, s * 1.31)], 0.022, GREEN, 5)
			for y: float in [0.78, 1.12]:
				rod([Vector3(-L, under + y, s * 1.31), Vector3(L, under + y, s * 1.31)], 0.026, GREEN, 6)
		_climb(Vector3(-1.6, under + 0.45, 1.46), 1.3, 0.45, 80)
		_climb(Vector3(2.0, under + 0.5, -1.46), 1.1, 0.4, 60)
		small(func() -> void:
			for k in 5:
				var c := Vector3(0.6 + k * 0.42, under + 0.42, 1.31)
				bx("c", c.x - 0.15, c.x + 0.15, c.y, c.y + 0.14, c.z + 0.03, c.z + 0.22, Color("#a8583f"))
				var st := _leaf_tool()
				for q in 5:
					_card(st, c + Vector3(-0.12 + q * 0.06, 0.20, 0.13), Vector3(0.2 * (q - 2), 0.8, 0.5).normalized(), 0.13, q * 1.3)
				for q in 3:
					ell(c + Vector3(-0.08 + q * 0.08, 0.26, 0.17), Vector3.ONE * 0.035, [Color("#d9556a"), Color("#e7b14a")][k % 2], 6, 4))
		words("当心碰头", Vector3(0.0, under + 0.02, 1.415), 0.0042, Color("#b3483c"), 30.0)
		_lamp_shade(Vector3(1.9, under - 0.10, 0.0), 0.0))


func _lane_poles() -> void:
	var spots := [[-58.25, 34.0], [-43.35, 38.95], [-31.55, 36.75]]
	var toward := [[-56.6, 35.4], [-42.6, 37.6], [-30.2, 35.2]]
	for i in 3:
		var p := pt(spots[i])
		var d := pt(toward[i]) - p
		pylon(p, 7.2, atan2(-d.z, d.x))
		solid(p.x - 0.15, p.x + 0.15, p.z - 0.15, p.z + 0.15, 7.0)
		street_light(p, atan2(d.x, d.z), 4.8)
	for i in 2:
		wires(pt(spots[i], 6.74), pt(spots[i + 1], 6.74), 4, 0.5)
	wires(pt(spots[2], 6.74), pt([-28.6, 22.9], 7.14), 4, 0.5)
	wires(pt(spots[0], 6.74), pt([-57.8, 48.6], 4.6), 2, 0.4)
	for q: Array in [[spots[1], [-43.6, 44.0], 3.4], [spots[1], [-47.0, 40.6], 3.3], [spots[2], [-33.0, 43.2], 3.3], [spots[2], [-26.0, 39.8], 5.6], [spots[0], [-59.3, 41.0], 3.3]]:
		for k in 2:
			_wire(pt(q[0], 6.1 - k * 0.12), pt(q[1], float(q[2]) - k * 0.15), 0.3 + 0.1 * k)
