extends "res://scripts/town3d/town_lake.gd"
## 「公园和花堤」的岸上：大门、地铁口、量身高的长颈鹿、大象滑梯、月亮门、空地（拿水写字、录音机、放风筝）、墙、树、灯（docs/TOWN3D.md）。
## 两个门都对着湖：东门从街上进来，右手是滑梯，左手是地铁口；北门是月亮门，从花堤过来，圆洞里正好框着湖和亭子。

const MOUTH_AT := [-89.7, -40.6]        ## 平面图 m_gongyuan 在 (-90, -40.6)，往东让了三十厘米，立着的牌子才不进水
const WATERED := Color(0.20, 0.19, 0.22)


func park() -> void:
	_park_ground()
	_park_gate()
	_moon_gate()
	at(Vector3.ZERO, 0.0, func() -> void:
		var spec := {"名": "公园", "字": "A", "色": "#E5264A", "立牌": true}
		if era == "mil":
			Mouth.fence(self, pt(MOUTH_AT), PI, spec)
		else:
			Mouth.build(self, pt(MOUTH_AT), PI, spec))
	_elephant()
	_playground()
	_giraffe()
	_floss_cart()
	stand(-80.7, -34.15, 0.0, -1.0, func() -> void: stop_pole("公园门口"))
	_water_writing()
	_boom_corner()
	_kites()
	_park_seats()
	_park_trees()
	_park_lamps()


func _park_ground() -> void:
	at(Vector3.ZERO, 0.0, func() -> void:
		# 门口的小广场，空地
		slab_round("parkstone", PackedVector2Array([Vector2(-83.4, -33.3), Vector2(-83.4, -41.7), Vector2(-87.4, -41.7), Vector2(-92.0, -40.4), Vector2(-92.0, -37.2), Vector2(-89.4, -34.0), Vector2(-86.6, -33.2)]), 0.0185)
		var sq: Array = [[-103.9, -57.0], [-102.6, -55.6], [-86.6, -55.6], [-85.0, -57.2], [-85.0, -63.2], [-86.6, -64.8], [-102.4, -64.8], [-103.9, -63.3]]
		_poly("parkstone", sq, 0.0195)
		for i in sq.size():
			var a := pt(sq[i])
			var c := pt(sq[(i + 1) % sq.size()])
			if i == 1 or i == 0 or i == 2:
				continue
			bc("c", (a + c) * 0.5 + Vector3(0, 0.03, 0), Vector3(a.distance_to(c), 0.10, 0.12), atan2(-(c - a).z, (c - a).x), 0.0, CAP)
		for q: Array in [[3.9, "setts"], [3.6, "flagstone"], [2.5, "setts"], [2.25, "parkstone"], [0.7, "setts"]]:      # 空地当中一朵石头的海棠
			var ring: Array = []
			for k in 40:
				var a := TAU * k / 40.0
				var rr := float(q[0]) * (1.0 if float(q[0]) < 1.0 else 0.90 + 0.10 * absf(cos(a * 2.5)))
				ring.append([-94.4 + cos(a) * rr, -61.0 + sin(a) * rr])
			_poly(q[1], ring, 0.0225 + 0.0015 * (4.0 - float(q[0])))
		# 沙坑
		var pit: Array = []
		for k in 22:
			var a := TAU * k / 22.0
			pit.append([-86.7 + cos(a) * 2.45 * (1.0 + 0.05 * sin(a * 3.0)), -31.3 + sin(a) * 1.95])
		_poly("sand", pit, 0.022)
		for k in 22:
			if k in [15, 16, 17]:      # 朝路的那边开着口
				continue
			var a := pt(pit[k])
			var c := pt(pit[(k + 1) % 22])
			bc("stone", (a + c) * 0.5 + Vector3(0, 0.07, 0), Vector3(a.distance_to(c) * 0.97, 0.20, 0.20), atan2(-(c - a).z, (c - a).x))
		# 月亮门进来的一段、往地铁口的一段
		_poly("setts", [[-96.3, -23.4], [-93.9, -23.4], [-92.6, -27.6], [-94.8, -27.9]], 0.0125))
	small(func() -> void:
		for q: Array in [[-119.0, -113.5, 27.0, 38.0, 90], [-110.0, -98.0, 24.2, 27.0, 90], [-91.0, -84.5, 24.3, 28.5, 60], [-119.0, -114.5, 42.0, 64.0, 130], [-113.0, -105.0, 58.5, 65.0, 90], [-88.0, -84.4, 50.5, 55.0, 30]]:
			_tufts(q[0], q[1], q[2], q[3], q[4], 0.15, 0.0))
	season_only(["spring", "summer"], func() -> void:      # 草里的小野花
		for i in 130:
			var q: Array = [[-118.0, -114.5, -64.0, -28.0], [-112.0, -98.0, -27.0, -24.2], [-112.5, -105.0, -65.0, -59.0]][i % 3]
			bloom(pt([_deco.randf_range(q[0], q[1]), _deco.randf_range(q[2], q[3])], 0.09), 0.042, [Color("#f6f2e6"), Color("#f2c84e"), Color("#b79ad0")][i % 3]))
	season_only(["autumn"], func() -> void:
		for i in 190:
			var q: Array = [[-118.5, -113.5, -64.0, -28.0], [-112.0, -98.0, -27.5, -24.2], [-112.5, -86.0, -65.0, -57.0]][i % 3]
			_fallen(pt([_deco.randf_range(q[0], q[1]), _deco.randf_range(q[2], q[3])]) - Vector3(0, 0.005, 0), _deco.randf_range(0.08, 0.14), [Color("#e8b93e"), Color("#d8982e"), Color("#c9703a")] if i % 4 else [Color("#c04a34")]))


# ---------------------------------------------------------------- 墙、两个门

## 公园的墙：白粉墙、灰瓦帽，隔一段一扇花窗；花堤那面爬着蔷薇
func hang_wall(w: Dictionary, k: int) -> bool:
	if area != "gongyuan" or float(w["从"][0]) > -76.0 or float(w["高"]) < 1.5:
		return super.hang_wall(w, k)
	var a := pt(w["从"])
	var c := pt(w["到"])
	var run := a.distance_to(c)
	if run < 0.05:
		return true
	var h := minf(float(w["高"]), 2.45)
	at((a + c) * 0.5, atan2(-(c - a).z, (c - a).x), func() -> void:
		var x := run * 0.5 + 0.09
		bx("parkwall", -x, x, 0.36, h - 0.10, -0.12, 0.12)
		bx("stone", -x, x, 0.0, 0.36, -0.16, 0.16)
		if run < 0.8:
			bx("c", -x, x, h - 0.10, h + 0.08, -0.16, 0.16, Color("#6a6f6e"))
			return
		for s: float in [1.0, -1.0]:
			quad(along("rooftile"), Vector3(-x, h - 0.12, s * 0.32), Vector3(x, h - 0.12, s * 0.32), Vector3(x, h + 0.10, 0), Vector3(-x, h + 0.10, 0), Vector3(0, 0.82, s * 0.57))
			quad("c", Vector3(-x, h - 0.12, s * 0.32), Vector3(x, h - 0.12, s * 0.32), Vector3(x, h - 0.18, s * 0.28), Vector3(-x, h - 0.18, s * 0.28), Vector3(0, 0, s), Color("#5f6462"))
		bx("c", -x, x, h + 0.08, h + 0.17, -0.06, 0.06, Color("#6a6f6e"))
		if run < 4.0:
			return
		var n := int(run / 4.4)
		for i in n:
			var u := (i + 0.5) / n * run - run * 0.5
			for s: float in [1.0, -1.0]:
				at(Vector3(u, h * 0.60, 0), 0.0 if s > 0.0 else PI, func() -> void: _tracery(i + k))
				if h > 2.0 and (i + k) % 2 == 0:
					at(Vector3(u + run / n * 0.5, 0, s * 0.12), 0.0 if s > 0.0 else PI, func() -> void: _wall_rose(h, run / n * 0.42)))
	return true


## 花窗：框子四样轮着，里头是冰裂、十字、海棠
func _tracery(i: int) -> void:
	var kind := posmod(i, 4)
	var seg: int = [20, 6, 8, 20][kind]
	var ry := 0.40 if kind != 3 else 0.34
	var rx := 0.40 if kind != 3 else 0.54
	var turn := PI / seg if kind == 2 else 0.0
	prism(arc(0, 0, rx + 0.07, ry + 0.07, seg, turn, turn + TAU * (1.0 - 1.0 / (seg + 1))), 0.12, 0.15, Color("#8b8f8c"))
	prism(arc(0, 0, rx, ry, seg, turn, turn + TAU * (1.0 - 1.0 / (seg + 1))), 0.15, 0.156, Color("#3d5a4c"), Transform3D.IDENTITY, "flat")
	Sheet.pane(self, ["grille_c", "grille_b", "grille_a", "grille_d"][kind], Vector3(0, 0, 0.158), rx, ry, seg, turn, CAP)
	prism(arc(0, 0, rx + 0.075, ry + 0.075, seg, turn, turn + TAU * (1.0 - 1.0 / (seg + 1))), 0.118, 0.122, Color("#5f6462"))


func _wall_rose(h: float, half: float) -> void:
	_ivy_wall(0.0, h * 0.62, half, h * 0.44, int(70 * half))
	season_only(["spring", "summer"], func() -> void:
		for i in int(13 * half):      # 三五朵一簇
			var c := Vector3(_deco.randf_range(-half, half), h * (0.30 + 0.78 * sqrt(_deco.randf())), 0.14)
			for k in 3 + i % 3:
				bloom(c + Vector3(_deco.randf_range(-0.13, 0.13), _deco.randf_range(-0.10, 0.10), _deco.randf_range(0.0, 0.05)), 0.056, [Color("#e7808f"), Color("#f6dfe0"), Color("#d9485f")][i % 3].lightened(0.06 * k), Vector3.BACK))


## 东门：三开间的牌坊，当中走人，两边各开一扇窗：一边卖票，一边存车
func _park_gate() -> void:
	stand(-83.6, -37.5, 1.0, 0.0, func() -> void:
		for s: float in [-1.0, 1.0]:
			for x: float in [2.35, 3.75]:
				lathe(Vector3(s * x, 0, 0), [[0.28, 0.0], [0.30, 0.10], [0.22, 0.24], [0.21, 0.28]], PALE_STONE, 12)
				cyl("c", Vector3(s * x, 0.28, 0), 0.155, 0.14, 3.55 if x < 3.0 else 2.65, 12, PILLAR)
				solid(s * x - 0.28, s * x + 0.28, -0.28, 0.28, 3.0)
			# 边上那间：白粉墙、六角窗、小瓦顶
			bx("parkwall", s * 2.5, s * 3.62, 0.0, 2.55, -0.13, 0.13)
			bx("stone", s * 2.5, s * 3.62, 0.0, 0.40, -0.17, 0.17)
			_fair_painted(minf(s * 2.35, s * 3.75), maxf(s * 2.35, s * 3.75), 2.58, 2.84, 0.0, 0.16, false)
			at(Vector3(s * 3.10, 0, 0), 0.0, func() -> void: upturned(1.60, 0.5, 2.98, 0.62, 0.46, 0.28, "glazed"))
			solid(minf(s * 2.5, s * 3.62), maxf(s * 2.5, s * 3.62), -0.18, 0.18, 2.6)
			for f: float in [1.0, -1.0]:
				at(Vector3(s * 3.06, 1.52, 0), 0.0 if f > 0.0 else PI, func() -> void:
					if s > 0.0 and f > 0.0:
						bx("c", -0.36, 0.36, -0.34, 0.36, 0.13, 0.17, GREEN)
						bx("hall_up", -0.30, 0.30, -0.28, 0.30, 0.17, 0.174)
						bx("c", -0.02, 0.02, -0.28, 0.30, 0.174, 0.185, GREEN)
						bx("c", -0.44, 0.44, -0.42, -0.36, 0.13, 0.36, CAP)
						bx("enamel", -0.34, 0.34, 0.44, 0.66, 0.13, 0.15, Color("#f2ecdd"))
						words(pick({"old": "售票 五分", "mil": "售票 一元", "now": "不要门票"}), Vector3(0, 0.55, 0.16), 0.0034, Color("#a63f4e"), 25.0)
					else:
						_tracery(1))
		_fair_painted(-2.35, 2.35, 3.12, 3.42, 0.0, 0.15, false)
		for s: float in [-1.0, 1.0]:
			_queti(Vector3(s * 2.20, 3.12, 0), -s, 0.72, 0.46)
		_fair_painted(-2.35, 2.35, 3.72, 4.02, 0.0, 0.17)
		for x: float in [-1.95, 1.95]:
			bx("c", x - 0.35, x + 0.35, 3.42, 3.72, -0.08, 0.08, BOARD)
		for f: float in [1.0, -1.0]:
			at(Vector3.ZERO, 0.0 if f > 0.0 else PI, func() -> void:
				as_was(func() -> void: board("河 畔 公 园", 0.0, 3.57, 2.30, 0.52, 0.17, BOARD, Color("#f0d690"), 0.0088, FAIR_GOLD)))
		for i in 5:
			_bracket(-2.0 + i * 1.0, 4.02, 0.0, 0.9)
		upturned(4.9, 0.8, 4.34, 1.15, 0.72, 0.50, "glazed")
		for s: float in [-1.0, 1.0]:
			red_lamp(Vector3(s * 1.25, 3.10, 0.0), 1.1)
			# 开着的铁门：往里靠着
			at(Vector3(s * 2.18, 0, -0.12), s * PI * 0.5, func() -> void:
				for k in 9:
					var x := -s * (0.10 + k * 0.22)
					rod([Vector3(x, 0.12, 0), Vector3(x, 2.1 + 0.18 * sin(k / 8.0 * PI), 0)], 0.014, GATE_IRON, 4)
					ell(Vector3(x, 2.16 + 0.18 * sin(k / 8.0 * PI), 0), Vector3(0.026, 0.07, 0.026), FAIR_GOLD, 5, 3)
				for y: float in [0.16, 0.95, 1.9]:
					bx("c", minf(0.0, -s * 1.95), maxf(0.0, -s * 1.95), y, y + 0.05, -0.015, 0.015, GATE_IRON)
				for k in 3:
					hoop(Vector3(-s * (0.42 + k * 0.55), 1.45, 0), 0.20, 0.014, GATE_IRON)
				solid(minf(0.0, -s * 1.95), maxf(0.0, -s * 1.95), -0.06, 0.06, 2.0))
		_add_lamp(Vector3(0, 2.9, 0.9), Color(1.0, 0.74, 0.46), 8.0, 1.6, 0.0, HIGH_LAMP)
		# 门外两大盆花，摆成塔
		for s: float in [-1.0, 1.0]:
			at(Vector3(s * 3.1, 0, 0.72), 0.0, func() -> void:
				for j in 3:
					var n: int = [4, 3, 1][j]
					for k in n:
						var x := (k - (n - 1) * 0.5) * 0.30
						var z := 0.18 - j * 0.14
						lathe(Vector3(x, j * 0.24, z), [[0.085, 0.0], [0.125, 0.20], [0.135, 0.22], [0.0, 0.20]], Color("#b0623f"), 8)
						_posy(Vector3(x, j * 0.24 + 0.22, z), 0.15, [Color("#d9485f"), Color("#f2c84e"), Color("#f4ece0")][(j + k) % 3])
				solid(-0.65, 0.65, -0.3, 0.35, 0.6)))
	mir_lamp(pt([-85.0, -37.5], 3.0), Color("#ff9a58"))


## 一朵花，从花饰总图上剪（town_trim.gd 的 bloom）。col 给大概的颜色，out 朝哪边开
func bloom(p: Vector3, r: float, col: Color, out := Vector3.UP, _key := "flat") -> void:
	Sheet.bloom(self, p, r, col, out)


## 一小团花：三片叶子垫着，几朵朝外（冬天没有花）
func _posy(p: Vector3, rad: float, col: Color) -> void:
	var st := _leaf_tool()
	for k in 4:
		var a := TAU * k / 4.0 + p.x * 9.0
		_card(st, p + Vector3(cos(a) * rad * 0.5, rad * 0.3, sin(a) * rad * 0.5), Vector3(cos(a), 0.8, sin(a)).normalized(), rad * 0.8, a)
	season_only(["spring", "summer", "autumn"], func() -> void:
		for k in 6:
			var a := TAU * k / 5.0 + p.z * 7.0
			var o := Vector3(cos(a), 0, sin(a)) * rad * (0.72 if k < 5 else 0.0) + Vector3(0, rad * (0.72 if k < 5 else 1.05), 0)
			bloom(p + o, rad * 0.44, col.lightened(0.10 * (k % 3)), (o.normalized() + Vector3(0, 0.35, 0)).normalized(), "c"))


## 北门：云头的白墙上开一个圆洞
func _moon_gate() -> void:
	var rad := 1.80
	var cy := 1.25
	at(pt([-95.05, -23.5]), 0.0, func() -> void:
		var x0 := -1.85
		var x1 := 4.25
		var top := func(x: float) -> float: return 3.55 + 0.42 * exp(-pow(x / 1.35, 2.0)) - (0.9 if x > 2.9 else 0.0)
		var cuts: Array = [x0]
		for k in 17:
			var x := -rad * cos(PI * k / 16.0)
			if x > x0 + 0.02:
				cuts.append(x)
		for x: float in [2.2, 2.89, 2.91, x1]:
			cuts.append(x)
		var chord := sqrt(rad * rad - cy * cy)
		for i in cuts.size() - 1:
			var a: float = cuts[i]
			var c: float = cuts[i + 1]
			var mid := (a + c) * 0.5
			var arch := func(x: float, s: float) -> float: return cy + s * sqrt(maxf(0.0, rad * rad - x * x))
			for f: float in [0.16, -0.16]:
				var n := Vector3(0, 0, signf(f))
				if absf(mid) < rad:
					quad("parkwall", Vector3(a, arch.call(a, 1.0), f), Vector3(c, arch.call(c, 1.0), f), Vector3(c, top.call(c), f), Vector3(a, top.call(a), f), n)
					if absf(mid) > chord:
						quad("parkwall", Vector3(a, 0, f), Vector3(c, 0, f), Vector3(c, maxf(0.0, arch.call(c, -1.0)), f), Vector3(a, maxf(0.0, arch.call(a, -1.0)), f), n)
				else:
					quad("parkwall", Vector3(a, 0, f), Vector3(c, 0, f), Vector3(c, top.call(c), f), Vector3(a, top.call(a), f), n)
			# 瓦帽顺着云头走
			for s: float in [1.0, -1.0]:
				quad(along("rooftile"), Vector3(a, float(top.call(a)) - 0.02, s * 0.40), Vector3(c, float(top.call(c)) - 0.02, s * 0.40), Vector3(c, float(top.call(c)) + 0.24, 0), Vector3(a, float(top.call(a)) + 0.24, 0), Vector3(0, 0.82, s * 0.57))
				quad("c", Vector3(a, float(top.call(a)) - 0.02, s * 0.40), Vector3(c, float(top.call(c)) - 0.02, s * 0.40), Vector3(c, float(top.call(c)) - 0.10, s * 0.16), Vector3(a, float(top.call(a)) - 0.10, s * 0.16), Vector3(0, -0.6, s * 0.8), Color("#5f6462"))
			if c - a > 0.05:
				rod([Vector3(a, float(top.call(a)) + 0.27, 0), Vector3(c, float(top.call(c)) + 0.27, 0)], 0.07, Color("#6a6f6e"), 6)
		# 圆洞的石头边
		var a0 := -asin(cy / rad)
		for k in 22:
			var u := lerpf(a0, PI - a0, k / 22.0)
			var v := lerpf(a0, PI - a0, (k + 1) / 22.0)
			var d0 := Vector3(cos(u), sin(u), 0)
			var d1 := Vector3(cos(v), sin(v), 0)
			var o := Vector3(0, cy, 0)
			for f: float in [0.21, -0.21]:
				quad("stone", o + d0 * rad * 0.965 + Vector3(0, 0, f), o + d1 * rad * 0.965 + Vector3(0, 0, f), o + d1 * (rad + 0.15) + Vector3(0, 0, f), o + d0 * (rad + 0.15) + Vector3(0, 0, f), Vector3(0, 0, signf(f)), Color(1.2, 1.18, 1.12))
			quad("stone", o + d0 * rad * 0.965 + Vector3(0, 0, 0.21), o + d1 * rad * 0.965 + Vector3(0, 0, 0.21), o + d1 * rad * 0.965 + Vector3(0, 0, -0.21), o + d0 * rad * 0.965 + Vector3(0, 0, -0.21), -(d0 + d1).normalized(), Color(1.1, 1.08, 1.02))
			quad("stone", o + d0 * (rad + 0.15) + Vector3(0, 0, 0.21), o + d1 * (rad + 0.15) + Vector3(0, 0, 0.21), o + d1 * (rad + 0.15) + Vector3(0, 0, 0.16), o + d0 * (rad + 0.15) + Vector3(0, 0, 0.16), (d0 + d1).normalized(), Color(1.1, 1.08, 1.02))
		bx("stone", -chord, chord, 0.0, 0.024, -0.30, 0.30)
		for f: float in [1.0, -1.0]:
			at(Vector3.ZERO, 0.0 if f > 0.0 else PI, func() -> void:
				bx("c", -0.55, 0.55, 3.18, 3.52, 0.16, 0.20, Color("#5f6462"))
				bx("flat", -0.50, 0.50, 3.22, 3.48, 0.20, 0.204, Color("#f2ecdd"))
				words("听 荷" if f > 0.0 else "花 堤", Vector3(0, 3.35, 0.215), 0.0056, Color("#2f5a4c"), 35.0))
		at(Vector3(3.55, 1.5, 0), 0.0, func() -> void: _tracery(3))
		at(Vector3(3.55, 1.5, 0), PI, func() -> void: _tracery(3))
		solid(x0, -chord + 0.10, -0.2, 0.2, 3.4)
		solid(chord - 0.10, x1, -0.2, 0.2, 3.4)
		at(Vector3(2.4, 0, 0.16), 0.0, func() -> void: _wall_rose(3.3, 0.8))
		at(Vector3(-2.4, 0, -0.16), PI, func() -> void: _wall_rose(3.3, 0.8)))


# ---------------------------------------------------------------- 滑梯这一角

## 水磨石的大象：鼻子就是滑道，伸进沙坑里。背上搭一块蓝毯子，尾巴那头是台阶
func _elephant() -> void:
	stand(-86.7, -27.6, 0.0, -1.0, func() -> void:
		var g := Color("#d9d6ca")
		var gd := Color("#c2beb1")
		for s: float in [-1.0, 1.0]:
			for z: float in [-0.95, 0.95]:
				lathe(Vector3(s * 0.50, 0, z), [[0.36, 0.0], [0.34, 0.12], [0.30, 0.5], [0.36, 1.15]], g, 12)
				for k in 3:      # 脚指甲
					var a := (k - 1) * 0.5
					ell(Vector3(s * 0.50 + sin(a) * 0.34, 0.09, z + cos(a) * 0.34), Vector3(0.07, 0.07, 0.04), Color("#f4f0e4"), 6, 4)
		ell(Vector3(0, 1.42, -0.05), Vector3(0.88, 0.66, 1.62), g, 16, 10)
		ell(Vector3(0, 1.72, 1.62), Vector3(0.66, 0.64, 0.66), g, 14, 10)
		for s: float in [-1.0, 1.0]:
			# 大耳朵，里头粉的
			for f: float in [1.0, -1.0]:
				at(Vector3(s * 0.60, 1.74, 1.42), s * 0.55 + (0.0 if f > 0.0 else PI), func() -> void:
					var cx := s * 0.42 * f
					prism(arc(cx, -0.02, 0.50, 0.62, 16, 0.0, TAU - 0.38), 0.0, 0.05, g)
					if f > 0.0:
						prism(arc(cx, -0.03, 0.34, 0.45, 14, 0.0, TAU - 0.42), 0.05, 0.056, Color("#e9b9ae"), Transform3D.IDENTITY, "flat"))
			ell(Vector3(s * 0.44, 1.98, 2.10), Vector3(0.085, 0.10, 0.06), Color("#2b2a33"), 8, 6)
			ell(Vector3(s * 0.45, 2.02, 2.15), Vector3.ONE * 0.026, Color.WHITE, 5, 3, "flat")
			rod([Vector3(s * 0.42, 1.52, 2.06), Vector3(s * 0.47, 1.36, 2.30), Vector3(s * 0.45, 1.36, 2.52)], 0.055, Color("#f6f2e6"), 6)
			bc("flat", Vector3(s * 0.45, 2.14, 2.06), Vector3(0.20, 0.025, 0.02), s * 0.3, 0.0, gd.darkened(0.3))
		for q: Array in [[-0.95, 0.62], [-1.28, 1.02], [0.86, 0.72]]:      # 肚子上孩子们拿彩瓷片嵌的花
			for s: float in [-1.0, 1.0]:
				var e := 1.0 - pow((float(q[0]) + 0.05) / 1.62, 2.0)
				var y := 1.42 - float(q[1]) * 0.36
				var x := 0.88 * sqrt(maxf(0.02, e - pow((y - 1.42) / 0.66, 2.0)))
				Sheet.bloom(self, Vector3(s * (x + 0.03), y, q[0]), 0.13, [Color("#d9485f"), Color("#3f8fb0"), Color("#e9a13b")][int(absf(float(q[0])) * 10.0) % 3], Vector3(s, -0.1, float(q[0]) * 0.5))
		# 鼻子：从头顶往下的滑道，两边有帮
		var line := PackedVector3Array()
		for k in 11:
			var u := k / 10.0
			line.append(Vector3(0, lerpf(2.14, 0.20, pow(u, 0.82) if u < 0.86 else lerpf(pow(0.86, 0.82), 1.0, (u - 0.86) / 0.14) ), 1.25 + 3.35 * u))
		for k in 10:
			var a := line[k]
			var c := line[k + 1]
			var n := Vector3(0, c.z - a.z, a.y - c.y).normalized()
			var hw := lerpf(0.42, 0.33, k / 10.0)
			quad("c", a + Vector3(-hw, 0, 0), a + Vector3(hw, 0, 0), c + Vector3(hw, 0, 0), c + Vector3(-hw, 0, 0), n, Color("#efece2"))
			quad("c", a + Vector3(-hw, -0.16, 0), a + Vector3(hw, -0.16, 0), c + Vector3(hw, -0.16, 0), c + Vector3(-hw, -0.16, 0), -n, gd)
			for s: float in [-1.0, 1.0]:
				var up := n * 0.20
				var wall_ := Vector3(s * (hw + 0.10), 0, 0)
				var inn := Vector3(s * hw, 0, 0)
				quad("c", a + inn, c + inn, c + inn + up, a + inn + up, Vector3(-s, 0, 0), g)
				quad("c", a + wall_ - n * 0.16, c + wall_ - n * 0.16, c + wall_ + up, a + wall_ + up, Vector3(s, 0, 0), gd if k % 2 else g)
				quad("c", a + inn + up, c + inn + up, c + wall_ + up, a + wall_ + up, n, Color("#f4f0e4"))
		for z: float in [3.0, 3.9]:      # 滑道底下两个墩子
			var y := 0.95 if z < 3.5 else 0.45
			bx("c", -0.16, 0.16, 0.0, y, z - 0.10, z + 0.10, gd)
		# 背上的蓝毯子，红边，穗子
		for s: float in [-1.0, 1.0]:
			for k in 6:
				var z0 := -0.78 + k * 0.26
				var a0 := 0.18
				var pts: Array = []
				var far: Array = []
				for j in 5:
					var e := a0 + j * 0.27
					for zz: float in [z0, z0 + 0.26]:
						var bulge := sqrt(maxf(0.1, 1.0 - pow((zz + 0.05) / 1.62, 2.0))) + 0.02
						(pts if zz == z0 else far).append(Vector3(s * sin(e) * 0.93 * bulge, 1.42 + cos(e) * 0.71 * bulge, zz))
				for j in 4:
					var n := Vector3(s * sin(a0 + j * 0.27 + 0.13), cos(a0 + j * 0.27 + 0.13), 0)
					var col := Color("#3f78b0") if k > 0 and k < 5 and j < 3 else Color("#c9473c")
					if k in [2, 3] and j == 1:
						col = Color("#f2c84e")
					quad("c", pts[j], pts[j + 1], far[j + 1], far[j], n, col)
				rod([pts[4], (pts[4] as Vector3) + Vector3(0, -0.13, 0)], 0.02, FAIR_GOLD, 4)
				if k in [1, 3, 5]:      # 毯子上绣的花
					var at_: Vector3 = ((pts[2] as Vector3) + (pts[3] as Vector3)) * 0.5
					Sheet.bloom(self, at_ + Vector3(s * 0.03, 0.01, 0), 0.11, [Color("#f4e6c4"), Color("#e7a0ae"), Color("#f2c84e")][k / 2], Vector3(s, 0.45, 0))
		bx("c", -0.34, 0.34, 2.06, 2.14, -1.10, 1.30, gd)      # 背上走的一条平台
		for s: float in [-1.0, 1.0]:
			rod([Vector3(s * 0.40, 2.06, -1.15), Vector3(s * 0.42, 2.72, -1.10), Vector3(s * 0.42, 2.72, 0.55), Vector3(s * 0.40, 2.2, 1.1)], 0.028, Color("#d9485f"), 6)
			rod([Vector3(s * 0.42, 2.72, -0.3), Vector3(s * 0.40, 2.08, -0.3)], 0.022, Color("#d9485f"), 5)
			rod([Vector3(s * 0.40, 0.55, -2.95), Vector3(s * 0.42, 2.72, -1.10)], 0.026, Color("#d9485f"), 6)
			rod([Vector3(s * 0.40, 0.0, -2.95), Vector3(s * 0.40, 0.55, -2.95)], 0.026, Color("#d9485f"), 5)
		for k in 7:      # 台阶
			bx("c", -0.34, 0.34, 0.0, 0.30 + k * 0.29, -2.85 + k * 0.26, -2.59 + k * 0.26, g if k % 2 else gd)
		solid(-0.95, 0.95, -3.0, 2.3, 2.2)
		solid(-0.55, 0.55, 2.3, 4.6, 1.0))
	small(func() -> void:      # 沙坑里的小铲子、小桶、沙堡
		at(pt([-88.1, -31.6]), 0.6, func() -> void:
			for k in 4:
				cyl("sand", Vector3((k % 2) * 0.30, 0.0, (k / 2) * 0.30), 0.13, 0.11, 0.22, 9)
				lathe(Vector3((k % 2) * 0.30, 0.22, (k / 2) * 0.30), [[0.12, 0.0], [0.0, 0.14]], Color("#d3b982"), 8)
			bucket(Vector3(0.75, 0, 0.1), Color("#d9485f"))
			rod([Vector3(0.6, 0.03, 0.5), Vector3(0.9, 0.05, 0.62)], 0.014, Color("#2e8b7a"), 4)
			bc("c", Vector3(0.98, 0.04, 0.65), Vector3(0.14, 0.02, 0.11), -0.4, 0.0, Color("#2e8b7a")))
		prop("football_old", pt([-85.0, -32.0], 0.0), 0.3))


func _playground() -> void:
	at(pt([-90.2, -26.4]), 0.5, func() -> void:      # 转椅：铁管焊的，四格四个颜色
		cyl("c", Vector3(0, 0.0, 0), 0.10, 0.10, 0.95, 8, IRON)
		cyl("c", Vector3(0, 0.24, 0), 1.05, 1.05, 0.06, 20, Color("#a5713f"))
		for k in 8:
			var a := TAU * k / 8.0
			var d := Vector3(cos(a), 0, sin(a))
			rod([d * 0.10 + Vector3(0, 0.90, 0), d * 0.95 + Vector3(0, 0.90, 0), d * 1.0 + Vector3(0, 0.30, 0)], 0.022, [Color("#d9485f"), Color("#f2c84e"), Color("#2e8b7a"), Color("#4c7391")][k % 4], 5)
		_ring_flat(Vector3(0, 0.90, 0), 0.95, 0.022, Color("#d9485f"))
		solid(-0.95, 0.95, -0.95, 0.95, 0.9))
	at(pt([-89.2, -24.55]), 0.05, func() -> void:      # 跷跷板
		bx("c", -0.10, 0.10, 0.0, 0.46, -0.22, 0.22, IRON)
		r(Vector3(0, 0.50, 0), Vector3(2.7, 0.06, 0.24), 0.0, 0.0, 0.16, Color("#d9485f"))
		for s: float in [-1.0, 1.0]:
			r(Vector3(s * 1.15, 0.54 + s * 0.185, 0), Vector3(0.34, 0.05, 0.28), 0.0, 0.0, 0.16, Color("#f2c84e"))
			rod([Vector3(s * 0.88, 0.50 + s * 0.14, -0.16), Vector3(s * 0.86, 0.78 + s * 0.14, -0.14), Vector3(s * 0.86, 0.78 + s * 0.14, 0.14), Vector3(s * 0.88, 0.50 + s * 0.14, 0.16)], 0.018, IRON, 4)
		solid(-1.3, 1.3, -0.16, 0.16, 0.7))


func hoop(c: Vector3, rad: float, t: float, col: Color, seg := 14) -> void:
	var pts: Array = []
	for k in seg + 1:
		pts.append(c + Vector3(cos(TAU * k / seg), sin(TAU * k / seg), 0) * rad)
	rod(pts, t, col, 4)


func _ring_flat(c: Vector3, rad: float, t: float, col: Color, seg := 18) -> void:
	var pts: Array = []
	for k in seg + 1:
		pts.append(c + Vector3(cos(TAU * k / seg), 0, sin(TAU * k / seg)) * rad)
	rod(pts, t, col, 4)


## 量身高的长颈鹿：脖子就是尺。旁边一台磅秤
func _giraffe() -> void:
	stand(-87.4, -34.15, 0.75, -0.85, func() -> void:
		var y_ := Color("#f0bf4a")
		bx("c", -0.42, 0.42, 0.0, 0.10, -0.22, 0.30, CAP)
		prism([Vector2(-0.40, 0.10), Vector2(0.32, 0.10), Vector2(0.30, 0.62), Vector2(0.06, 0.86), Vector2(0.02, 2.02), Vector2(-0.24, 2.02), Vector2(-0.26, 0.92), Vector2(-0.44, 0.70)], -0.04, 0.02, y_)
		prism([Vector2(-0.30, 1.96), Vector2(0.20, 1.96), Vector2(0.36, 2.06), Vector2(0.34, 2.18), Vector2(0.06, 2.34), Vector2(-0.24, 2.30)], -0.05, 0.03, y_)
		for s: float in [-0.16, 0.0]:
			rod([Vector3(s, 2.30, 0), Vector3(s, 2.46, 0)], 0.018, Color("#a5713f"), 5)
			ell(Vector3(s, 2.49, 0), Vector3.ONE * 0.04, Color("#7c4a34"), 6, 4)
		for k in 9:      # 脖子后头一排鬃毛
			ell(Vector3(-0.255 - 0.012 * (k % 2), 1.02 + k * 0.125, -0.01), Vector3(0.05, 0.075, 0.03), Color("#8d5631"), 7, 4)
		ell(Vector3(-0.20, 2.30, 0.0), Vector3(0.11, 0.045, 0.03), Color("#e0a93c"), 8, 4)
		ell(Vector3(0.31, 2.13, 0.03), Vector3(0.05, 0.045, 0.02), Color("#f7dc92"), 8, 4)
		Sheet.bloom(self, Vector3(0.40, 2.10, 0.05), 0.07, Color("#d9485f"), Vector3.BACK)
		ell(Vector3(0.05, 2.20, 0.035), Vector3(0.035, 0.045, 0.01), Color("#2b2a33"), 7, 4, "flat")
		r(Vector3(0.26, 2.08, 0.034), Vector3(0.12, 0.016, 0.006), 0.0, 0.0, 0.25, Color("#a63f4e"), "flat")
		for q: Array in [[-0.28, 0.34, 0.09], [-0.04, 0.50, 0.10], [0.18, 0.28, 0.08], [-0.30, 0.64, 0.06], [-0.19, 1.14, 0.055], [-0.20, 1.46, 0.05], [-0.18, 1.76, 0.05]]:
			prism(arc(q[0], q[1], q[2], float(q[2]) * 0.8, 6, 0.0, TAU - 1.05), 0.02, 0.024, Color("#b5713a"), Transform3D.IDENTITY, "flat")
		bx("flat", -0.10, 0.02, 0.86, 2.0, 0.02, 0.025, Color("#fbf6e8"))
		for k in 12:
			bx("flat", -0.10, -0.02 if k % 5 == 0 else -0.06, 0.88 + k * 0.095, 0.892 + k * 0.095, 0.025, 0.028, Color("#2b2a33"))
		bx("flat", -0.10, 0.02, 1.53, 1.56, 0.028, 0.031, Color("#d9485f"))
		for f: Array in [["1.2", 1.55], ["1.0", 1.30], ["1.4", 1.80]]:
			words(f[0], Vector3(0.10, f[1], 0.04), 0.0022, Color("#a63f4e"), 12.0)
		board(pick({"old": "过了红线 要买票", "now": "看看又高了没"}), 0.66, 1.62, 0.74, 0.24, -0.03, Color("#f2ecdd"), Color("#a63f4e"), 0.0019, GREEN)
		pole(Vector3(0.62, 0, -0.03), 0.02, 1.6, GREEN, 0.02, 5)
		# 磅秤
		at(Vector3(-1.05, 0, 0.0), 0.0, func() -> void:
			bx("c", -0.24, 0.24, 0.0, 0.13, -0.30, 0.30, GREEN)
			bx("c", -0.21, 0.21, 0.13, 0.15, -0.12, 0.28, IRON)
			bx("c", -0.05, 0.05, 0.13, 1.25, -0.27, -0.19, GREEN)
			lathe(Vector3(0, 1.22, -0.23), [[0.0, 0.0], [0.09, 0.02], [0.09, 0.08], [0.0, 0.10]], GREEN, 10)
			at(Vector3(0, 1.46, -0.22), 0.0, func() -> void:
				prism(arc(0, 0, 0.24, 0.24, 18, 0.0, TAU - 0.33), -0.05, 0.03, GREEN)
				prism(arc(0, 0, 0.20, 0.20, 18, 0.0, TAU - 0.33), 0.03, 0.034, Color("#fbf6e8"), Transform3D.IDENTITY, "flat")
				for k in 10:
					var a := TAU * k / 10.0
					r(Vector3(sin(a) * 0.165, cos(a) * 0.165, 0.037), Vector3(0.012, 0.04, 0.004), 0.0, 0.0, -a, Color("#2b2a33"), "flat")
				r(Vector3(0.04, 0.05, 0.040), Vector3(0.012, 0.16, 0.004), 0.0, 0.0, -0.7, Color("#d9485f"), "flat"))
			solid(-0.26, 0.26, -0.32, 0.32, 1.5))
		solid(-0.45, 0.45, -0.24, 0.30, 2.2))


## 棉花糖：一辆小车，锅当中转着，竹签上一大团粉的白的
func _floss_cart() -> void:
	stand(-84.75, -42.9, -1.0, 0.15, func() -> void:
		bx("c", -0.72, 0.72, 0.34, 0.86, -0.36, 0.36, Color("#e98fa2"))
		for k in 6:
			bx("flat", -0.72 + k * 0.24, -0.60 + k * 0.24, 0.36, 0.84, 0.36, 0.364, Color("#fbf3ea"))
		bx("c", -0.78, 0.78, 0.86, 0.92, -0.42, 0.42, Color("#fbf3ea"))
		for x: float in [-0.5, 0.5]:
			for z: float in [-0.38, 0.38]:
				_ring("rubber", Vector3(x, 0.22, z), 0.19, 0.035)
		lathe(Vector3(-0.22, 0.92, 0), [[0.34, 0.0], [0.42, 0.20], [0.44, 0.22], [0.40, 0.22], [0.32, 0.04], [0.0, 0.03]], Color("#c7ccce"), 16)
		cyl("c", Vector3(-0.22, 0.95, 0), 0.09, 0.07, 0.14, 9, Color("#8f9698"))
		for x: float in [-0.70, 0.70]:
			pole(Vector3(x, 0.92, -0.34), 0.022, 1.45, Color("#fbf3ea"), 0.022, 5)
			pole(Vector3(x, 0.92, 0.34), 0.022, 1.30, Color("#fbf3ea"), 0.022, 5)
		awning(-0.88, 0.88, 2.20, -0.52, 0.60, 0.28, [Color("#e98fa2"), Color("#fbf3ea")], 0.22)
		board("棉 花 糖", 0.0, 2.02, 0.86, 0.26, 0.36, Color("#fbf3ea"), Color("#d9485f"), 0.0044, Color("#e98fa2"))
		for i in 5:      # 插着的
			var p := Vector3(0.24 + 0.12 * i, 0.92, 0.26 - 0.13 * (i % 2))
			floss(p, [Color("#f7b9c8"), Color("#fdfaf2"), Color("#f7e3a0"), Color("#f7b9c8"), Color("#bfe0dc")][i], 0.34 + 0.07 * (i % 3))
		era_only(["now"], func() -> void: scan(Vector3(0.55, 0.62, 0.367), 0.24))
		_add_lamp(Vector3(0, 2.0, 0.5), pick({"old": Color(1.0, 0.80, 0.62), "now": Color(0.95, 0.95, 0.97)}), 4.5, 1.1, 0.0)
		solid(-0.85, 0.85, -0.46, 0.46, TALL))


func floss(p: Vector3, col: Color, up: float) -> void:
	rod([p, p + Vector3(0, up, 0)], 0.008, Color("#d8c49a"), 3)
	for k in 5:
		var a := TAU * k / 4.0
		ell(p + Vector3(cos(a) * 0.07 if k < 4 else 0.0, up + 0.10 + (0.09 if k == 4 else 0.03 * (k % 2)), sin(a) * 0.07 if k < 4 else 0.0), Vector3(0.115, 0.105, 0.115), col.lightened(0.05 * (k % 2)), 8, 5)


# ---------------------------------------------------------------- 空地

## 拿水写字：青砖地上一行行水印子，先写的已经干淡了
func _water_writing() -> void:
	at(Vector3.ZERO, 0.0, func() -> void:
		_poly("lane_ground", [[-97.0, -57.9], [-91.0, -57.9], [-91.0, -54.9], [-97.0, -54.9]], 0.0238)
		for e: Array in [[-97.08, -90.92, -57.98, -57.9], [-97.08, -90.92, -54.9, -54.82]]:
			bx("stone", e[0], e[1], 0.0, 0.030, -float(e[3]), -float(e[2]))
		var poem := ["接天莲叶", "无穷碧"]
		var line := ["映日荷花", "别样红"]
		var n := 0
		for c: String in "".join(poem) + "".join(line):
			var row := n / 7
			var p := pt([-96.35 + (n % 7) * 0.80, -55.55 - row * 1.15], 0.030)
			var l := words(c, p, 0.0175, WATERED, 26.0)
			l.rotation = Vector3(-PI * 0.5, 0, _deco.randf_range(-0.06, 0.06))
			l.modulate.a = 0.92 - 0.035 * (13 - n) * (1.0 if n < 9 else 0.4)
			l.shaded = false
			n += 1
		# 水桶，地上一摊
		bucket(pt([-91.6, -55.5]), Color("#4c7391"), true)
		stain(pt([-91.8, -55.9], 0.026), 0.30, 0.22, WATERED.lightened(0.15)))
	stand(-90.5, -54.9, -0.6, -0.8, func() -> void:      # 靠着的大笔：拖把杆绑海绵
		rod([Vector3(0, 0.02, 0.35), Vector3(0, 1.35, 0.0)], 0.018, Color("#c8a468"), 5)
		lathe(Vector3(0, 0.0, 0.36), [[0.01, 0.0], [0.06, 0.10], [0.05, 0.20], [0.0, 0.22]], Color("#3a3a40"), 8))


## 录音机、跳舞的人放衣裳的长凳、暖壶
func _boom_corner() -> void:
	stand(-97.6, -60.5, 0.35, 1.0, func() -> void:
		bx("stone", -0.42, 0.42, 0.0, 0.44, -0.20, 0.20)
		era_only(["old", "mil"], func() -> void: prop("boombox", Vector3(0, 0.44, 0), 0.0, 1.15))
		era_only(["old", "mil"], func() -> void:      # 脱下来的外套和水壶搁在马扎上；现在那儿立着音箱，占的地方一样大
			at(Vector3(-0.78, 0, 0.10), 0.12, func() -> void:
				for s: float in [-1.0, 1.0]:
					rod([Vector3(-0.20, 0.0, s * 0.14), Vector3(0.20, 0.40, s * 0.14)], 0.016, Color("#8a5f3e"), 5)
					rod([Vector3(0.20, 0.0, s * 0.12), Vector3(-0.20, 0.40, s * 0.12)], 0.016, Color("#a5713f"), 5)
				bc("c", Vector3(0, 0.41, 0), Vector3(0.46, 0.03, 0.34), 0.0, 0.0, Color("#3f6f8f"))
				bc("c", Vector3(0.05, 0.455, 0), Vector3(0.34, 0.06, 0.28), 0.2, 0.0, Color("#d9485f"))
				bc("c", Vector3(0.05, 0.505, 0.01), Vector3(0.28, 0.04, 0.24), -0.15, 0.0, Color("#f0e6d2"))
				prop("thermos_old", Vector3(-0.17, 0.425, 0.02), 0.3, 0.8)))
		era_only(["now"], _trolley_box)
		at(Vector3(-0.78, 0, 0.10), 0.12, func() -> void: solid(-0.27, 0.27, -0.22, 0.22, 1.1))
		solid(-0.45, 0.45, -0.24, 0.24, 0.9))
	for q: Array in [[-102.9, -58.6, 1.0, 0.0], [-102.9, -61.6, 1.0, 0.0], [-99.4, -64.3, 0.0, 1.0], [-89.0, -64.3, 0.0, 1.0]]:
		stand(q[0], q[1], q[2], q[3], func() -> void:
			prop("bench_park", Vector3.ZERO, 0.0, 1.4)
			solid(-0.85, 0.85, -0.3, 0.3, 0.9))
	small(func() -> void:
		at(pt([-102.85, -58.6], 0.62), PI * 0.5, func() -> void:
			bc("c", Vector3(0.45, 0.02, 0), Vector3(0.36, 0.06, 0.28), 0.3, 0.0, Color("#d9485f"))
			prop("thermos_old", Vector3(-0.5, 0.0, 0.0), 0.3, 0.9)))
	for q: Array in [[-100.9, -62.9, 0.3], [-86.7, -60.2, 1.2]]:      # 棋桌
		at(pt([q[0], q[1]]), q[2], func() -> void:
			prop("chess_table", Vector3.ZERO, 0.0, 1.2)
			solid(-0.5, 0.5, -0.5, 0.5, 0.8))


## 2010 年往后跳舞用的带拉杆的音箱：立在地上，两个喇叭套着彩灯圈，顶上搁着手机，搭着一只话筒
func _trolley_box() -> void:
	at(Vector3(-0.78, 0, 0.10), 0.12, func() -> void:
		bx("enamel", -0.23, 0.23, 0.10, 0.98, -0.19, 0.17, Color("#2f2e38"))
		for s: float in [-1.0, 1.0]:      # 四角包铁、边上两条亮边
			bx("c", s * 0.235 - 0.018, s * 0.235 + 0.018, 0.08, 1.00, 0.13, 0.185, Color("#8f979c"))
			bx("c", s * 0.235 - 0.018, s * 0.235 + 0.018, 0.08, 1.00, -0.205, -0.15, Color("#8f979c"))
			_ring("rubber", Vector3(s * 0.20, 0.085, -0.16), 0.085, 0.035)
			rod([Vector3(s * 0.13, 0.96, -0.16), Vector3(s * 0.13, 1.42, -0.20)], 0.011, Color("#c4cacc"), 6)
		rod([Vector3(-0.14, 1.42, -0.20), Vector3(0.14, 1.42, -0.20)], 0.022, Color("#2b2a33"), 6)
		for q: Array in [[0.36, 0.175, Color("#3fc4b0")], [0.72, 0.125, Color("#e8607a")]]:
			var r0: float = q[1]
			prism(arc(0, q[0], r0, r0, 20, 0.0, TAU - 0.3), 0.17, 0.186, q[2], Transform3D.IDENTITY, "glow")
			prism(arc(0, q[0], r0 * 0.88, r0 * 0.88, 20, 0.0, TAU - 0.3), 0.18, 0.192, Color("#1d1c24"))
			prism(arc(0, q[0], r0 * 0.62, r0 * 0.62, 16, 0.0, TAU - 0.35), 0.186, 0.196, Color("#45444f"))
			ell(Vector3(0, q[0], 0.19), Vector3(r0 * 0.30, r0 * 0.30, 0.03), Color("#8d8f9a"), 10, 6)
		bx("c", -0.15, 0.15, 0.87, 0.95, 0.17, 0.18, Color("#16151c"))
		bx("glow", -0.13, -0.01, 0.885, 0.935, 0.18, 0.183, Color("#ffb25a"))
		for k in 4:
			cyl("c", Vector3(0.03 + k * 0.032, 0.985, 0.10), 0.011, 0.009, 0.018, 6, Color("#c4cacc"))
		bc("c", Vector3(-0.08, 1.02, 0.02), Vector3(0.09, 0.012, 0.17), 0.3, 0.12, Color("#20202a"))      # 手机
		bc("glow", Vector3(-0.08, 1.028, 0.02), Vector3(0.078, 0.004, 0.15), 0.3, 0.12, Color("#9fd4de"))
		rod([Vector3(0.10, 1.01, -0.12), Vector3(0.14, 1.03, 0.06)], 0.016, Color("#2b2a33"), 6)      # 话筒
		ell(Vector3(0.147, 1.035, 0.09), Vector3.ONE * 0.030, Color("#c4cacc"), 8, 6))


## 天上三只风筝：沙燕、老鹰、蜈蚣。线牵到放风筝的人手边
func _kites() -> void:
	_kite(pt([-86.0, -70.0], 15.0), 0, 2.2, PI)
	_kite(pt([-97.0, -76.0], 21.0), 1, 2.4, PI)
	_kite(pt([-80.0, -60.0], 12.5), 0, 1.5, PI * 0.75)
	at(Vector3.ZERO, 0.0, func() -> void:
		for q: Array in [[[-90.0, -62.0], [-86.0, -70.0], 15.0], [[-92.6, -63.3], [-97.0, -76.0], 21.0]]:
			var a := pt(q[0], 1.45)
			var c := pt(q[1], float(q[2]) - 0.2)
			rod([a, a.lerp(c, 0.35) - Vector3(0, 0.9, 0), a.lerp(c, 0.7) - Vector3(0, 0.8, 0), c], 0.006, Color("#efe9dc"), 3))
	# 墙根靠着两只、一把线轴
	stand(-87.2, -64.9, -0.1, 1.0, func() -> void:
		at(Vector3(0, 0.62, 0.0), 0.0, func() -> void: _swallow(0.62, Color("#d9485f")))
		at(Vector3(1.05, 0.58, 0.0), 0.0, func() -> void: _swallow(0.55, Color("#2e8b7a")))
		small(func() -> void:
			cyl("c", Vector3(0.5, 0.10, 0.3), 0.10, 0.10, 0.06, 12, Color("#a5713f"))
			cyl("c", Vector3(0.5, 0.0, 0.3), 0.07, 0.07, 0.10, 10, Color("#efe9dc"))))


func _kite(p: Vector3, kind: int, s: float, yaw: float) -> void:
	nested(func() -> void:
		var keep := frame
		frame = Transform3D.IDENTITY
		if kind == 0:
			_swallow(s, Color("#d9485f") if s > 2.0 else Color("#2e8b7a"))
		else:      # 老鹰
			for f: float in [1.0, -1.0]:
				var n := Vector3(0, 0, f)
				for e: float in [-1.0, 1.0]:
					quad("c", Vector3(0, 0.16, 0) * s, Vector3(e * 0.50, 0.30, 0.04) * s, Vector3(e * 0.46, 0.02, 0.04) * s, Vector3(0, -0.12, 0) * s, n, Color("#7a5238"))
					tri("c", Vector3(e * 0.50, 0.30, 0.04) * s, Vector3(e * 1.0, 0.06, 0.0) * s, Vector3(e * 0.46, 0.02, 0.04) * s, n, Color("#5a3a2a"))
				tri("c", Vector3(0, -0.06, 0) * s, Vector3(-0.20, -0.50, 0) * s, Vector3(0.20, -0.50, 0) * s, n, Color("#8a6240"))
			ell(Vector3(0, 0.22, 0) * s, Vector3(0.09, 0.11, 0.05) * s, Color("#efe6d2"), 8, 5)
		var h := Node3D.new()
		h.name = "kite"
		h.position = p
		h.rotation = Vector3(-0.5, yaw, 0)
		frame = keep
		add_child(h)
		super_commit(h)
		for m: MeshInstance3D in h.find_children("*", "MeshInstance3D", true, false):
			m.visibility_range_end = 90.0
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_floats.append([h, p, Vector2(0.28, 0.28), 0.7]))


## 沙燕：两只眼睛、剪刀尾巴，膀子上画着蝙蝠
func _swallow(s: float, col: Color) -> void:
	for f: float in [1.0, -1.0]:
		var n := Vector3(0, 0, f)
		var z := 0.008 * f
		for e: float in [-1.0, 1.0]:
			quad("c", Vector3(0, 0.34, z) * s, Vector3(e * 0.55, 0.44, z + 0.06) * s, Vector3(e * 0.95, 0.22, z + 0.10) * s, Vector3(e * 0.10, -0.02, z) * s, n, Color("#f4eee0"))
			quad("c", Vector3(e * 0.18, 0.28, z * 2.0 + 0.015) * s, Vector3(e * 0.55, 0.38, z * 2.0 + 0.06) * s, Vector3(e * 0.82, 0.23, z * 2.0 + 0.09) * s, Vector3(e * 0.20, 0.06, z * 2.0 + 0.015) * s, n, col)
			quad("c", Vector3(e * 0.02, -0.16, z) * s, Vector3(e * 0.16, -0.10, z) * s, Vector3(e * 0.44, -0.62, z) * s, Vector3(e * 0.22, -0.66, z) * s, n, Color("#2b2a33"))
		quad("c", Vector3(-0.16, 0.30, z) * s, Vector3(0.16, 0.30, z) * s, Vector3(0.14, -0.18, z) * s, Vector3(-0.14, -0.18, z) * s, n, Color("#f4eee0"))
		quad("c", Vector3(-0.16, 0.50, z) * s, Vector3(0.16, 0.50, z) * s, Vector3(0.18, 0.28, z) * s, Vector3(-0.18, 0.28, z) * s, n, Color("#2b2a33"))
		for e: float in [-1.0, 1.0]:
			quad("c", Vector3(e * 0.03, 0.44, z * 3.0) * s, Vector3(e * 0.13, 0.46, z * 3.0) * s, Vector3(e * 0.14, 0.35, z * 3.0) * s, Vector3(e * 0.04, 0.35, z * 3.0) * s, n, Color("#f4eee0"))
		for k in 3:
			bx("c", -0.10 * s, 0.10 * s, (0.16 - k * 0.11) * s, (0.20 - k * 0.11) * s, z * 2.0 * s - 0.002, z * 2.0 * s + 0.002, col)


# ---------------------------------------------------------------- 座、树、灯

func _park_seats() -> void:
	for q: Array in [[-88.6, -49.3, -1.0, 0.40], [-103.7, -31.95, 0.1, -1.0], [-114.0, -36.9, 1.0, -0.5], [-96.9, -54.65, 0.1, 1.0]]:      # 朝湖的长椅
		stand(q[0], q[1], q[2], q[3], func() -> void:
			prop("bench_park", Vector3.ZERO, 0.0, 1.4)
			solid(-0.85, 0.85, -0.3, 0.3, 0.9))
	# 西北角的太湖石：瘦、皱、有窟窿
	at(Vector3.ZERO, 0.0, func() -> void:
		for q: Array in [[-116.4, -30.2, 1.0, 2.5], [-117.5, -31.4, 0.8, 1.7], [-115.2, -31.0, 0.7, 1.3], [-116.3, -32.0, 0.9, 0.8], [-114.6, -29.7, 0.6, 0.7]]:
			var s := float(q[2])
			var hh := float(q[3])
			for k in maxi(1, int(hh / 0.62)):
				_boulder(pt([float(q[0]) + _deco.randf_range(-0.25, 0.25) * k, float(q[1]) + _deco.randf_range(-0.2, 0.2)], k * 0.58 - 0.08), Vector3(s * (0.72 if k % 2 else 0.95), 0.62, s * (0.85 if k % 2 else 0.60)) * (1.0 - 0.10 * k), Color("#8d918d"), Color("#c3c6bd"), Color("#5f6d62"), 7)
			solid(float(q[0]) - s * 0.7, float(q[0]) + s * 0.7, -float(q[1]) - s * 0.6, -float(q[1]) + s * 0.6, hh))


func _park_trees() -> void:
	_mark = true
	for q: Array in [[-110.8, -26.3, 2.3, 6.4, 2.3, "haitang", 0.7], [-106.2, -25.6, 2.4, 6.9, 2.4, "haitang", 0.7], [-101.0, -26.0, 2.2, 6.2, 2.2, "haitang", 0.7],
			[-117.6, -37.0, 3.0, 11.0, 3.0, "ginkgo", 0.55], [-117.9, -45.0, 3.0, 12.0, 3.2, "ginkgo", 0.55], [-116.6, -52.4, 2.9, 10.5, 2.9, "ginkgo", 0.55]]:
		tree(pt([q[0], q[1]]), q[2], q[3], q[4], q[5], q[6])
		_solid_trunk(q[0], q[1])
	_mark = false
	for q: Array in [[-112.0, -58.6, 2.6, 8.6, 2.1, "pine", 0.7], [-107.0, -62.6, 2.7, 9.2, 2.2, "pine", 0.7], [-116.6, -62.2, 3.2, 10.5, 3.8, "huai", 0.55],
			[-85.0, -53.2, 3.0, 9.6, 3.0, "huai", 0.55], [-97.6, -65.3, 2.8, 8.6, 2.8, "huai", 0.5],
			# 两道墙当中的夹缝里：从花堤那边看，墙头上伸出来
			[-87.0, -22.7, 2.6, 7.2, 2.4, "haitang", 0.6], [-103.0, -22.0, 2.6, 7.4, 2.5, "haitang", 0.6], [-113.0, -21.4, 2.6, 7.0, 2.4, "haitang", 0.6]]:
		tree(pt([q[0], q[1]]), q[2], q[3], q[4], q[5], q[6])
		_solid_trunk(q[0], q[1])
	at(Vector3.ZERO, 0.0, func() -> void:
		for q: Array in [[-118.9, -27.0, 0.8], [-118.6, -34.2, 0.7], [-118.9, -41.2, 0.7], [-118.8, -49.0, 0.8], [-118.4, -57.0, 0.9], [-113.0, -64.9, 0.8], [-109.5, -65.0, 0.7], [-104.8, -65.0, 0.6], [-112.9, -24.6, 0.6], [-98.6, -24.5, 0.6],
				[-84.6, -45.6, 0.5], [-84.5, -47.4, 0.6], [-84.6, -50.6, 0.55], [-91.8, -24.6, 0.55], [-84.5, -24.5, 0.6]]:
			bush(pt([q[0], q[1]]), q[2])
			at(pt([q[0], q[1]]), 0.0, func() -> void: solid(-float(q[2]) * 0.7, float(q[2]) * 0.7, -float(q[2]) * 0.7, float(q[2]) * 0.7, 0.9)))
	season_only(["spring"], func() -> void:      # 海棠落了一地，水边也是
		for i in 170:
			var c: Array = [[-110.8, -26.3], [-106.2, -25.6], [-101.0, -26.0]][i % 3]
			var a := _deco.randf() * TAU
			var u := sqrt(_deco.randf()) * 2.9
			_fallen(pt([float(c[0]) + cos(a) * u, float(c[1]) + sin(a) * u]) - Vector3(0, 0.005, 0), 0.05, [Color("#f2c3cd"), Color("#f7dfe3"), Color("#e59aab")]))


func _park_lamps() -> void:
	for q: Array in [[-91.2, -33.5, 1], [-104.9, -31.95, 1], [-113.9, -44.9, 1], [-104.9, -54.2, 1], [-92.6, -54.2, 1], [-84.8, -33.6, 0], [-99.8, -57.4, 0], [-86.0, -62.4, 0], [-96.9, -25.2, 0], [-112.9, -33.9, 1]]:
		iron_lamp(pt([q[0], q[1]]), 3.2)
		if q[2] == 1:
			mir_lamp(pt([q[0], q[1]], 3.5))
			at(Vector3.ZERO, 0.0, func() -> void: _mir_box(pt([q[0], q[1]], 1.6), Vector3(0.10, 3.2, 0.10), 0.0, GATE_IRON))
