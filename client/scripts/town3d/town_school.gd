extends "res://scripts/town3d/town_garden.gd"
## 第 2 块「学校街」的北半边（docs/TOWN3D.md）：街北一溜朝南的小铺子，文具店、小人书铺、冷饮店，放学了都挤在这儿；
## 街南是小学，铁门开着，进去是操场、滑梯、水泥球台，外廊的二层教学楼；学校后墙一条窄道，通到车铺后头的小院。

const SCHOOL_GREEN := Color("#4a8a72")
const SCHOOL_RED := Color("#b5483c")
const CHALK := Color("#f0ead8")

static func _mid(w: Dictionary) -> Vector2:
	return Vector2(float(w["从"][0]) + float(w["到"][0]), float(w["从"][1]) + float(w["到"][1])) * 0.5

static func in_school(w: Dictionary) -> bool:
	var m := _mid(w)
	return Rect2(19.0, 29.0, 9.0, 23.0).has_point(m) or Rect2(27.0, 30.6, 36.5, 24.0).has_point(m)


func school() -> void:
	_teahouse()
	_primary()
	_primary_yard()
	_primary_gate()
	_primary_walls()
	_stationery()
	_comics()
	_ices()
	_flats(lot_of("家属楼", 0), "redbrick", [-3.0], 3, ["green", "wash", "glass", "stuff"])
	_flats(lot_of("家属楼", 1), "lime", [-4.8, 4.8], 5, ["wash", "green", "stuff", "glass"])
	_school_lane()
	_nook()
	_school_road()


# ---------------------------------------------------------------- 开在街面上的小铺子，样子都从这儿来

## 顺着檐口挑出来的条纹布篷
func _awning(x0: float, x1: float, y: float, z: float, deep: float, one: Color, two: Color) -> void:
	var n := maxi(4, int((x1 - x0) / 0.42))
	for i in n:
		var a := lerpf(x0, x1, float(i) / n)
		var c := lerpf(x0, x1, float(i + 1) / n)
		var col := one if i % 2 == 0 else two
		quad("c", Vector3(a, y - 0.42, z + deep), Vector3(c, y - 0.42, z + deep), Vector3(c, y, z), Vector3(a, y, z), Vector3(0, 0.9, 0.4), col)
		quad("c", Vector3(a, y - 0.43, z + deep), Vector3(c, y - 0.43, z + deep), Vector3(c, y - 0.01, z), Vector3(a, y - 0.01, z), Vector3(0, -0.9, -0.4), col.darkened(0.22))
		prism([Vector2(a, y - 0.42), Vector2(a, y - 0.56), Vector2((a + c) * 0.5, y - 0.64), Vector2(c, y - 0.56), Vector2(c, y - 0.42)], z + deep - 0.006, z + deep, col.darkened(0.05))
	for x: float in [x0 + 0.04, x1 - 0.04]:
		rod([Vector3(x, y - 0.95, z + 0.02), Vector3(x, y - 0.44, z + deep - 0.04)], 0.014, IRON, 4)


## 一间铺面：cfg 里 col 木框、dado 墙裙、door [正中, 宽]、bay [左, 右] 敞开的那一截、sign 招牌、paper 招牌底、ink 字、flip 正脸朝北、awn 布篷两色
func _shop(nm: String, cfg: Dictionary, inner: Callable) -> void:
	var o := lot_of(nm)
	var F: float = o.deep * 0.5
	var col: Color = cfg.col
	at(o.at, float(o.yaw) + (PI if cfg.get("flip", false) else 0.0), func() -> void:
		var bay: Array = cfg.bay
		var d0: float = cfg.door[0] - cfg.door[1] * 0.5
		var d1: float = cfg.door[0] + cfg.door[1] * 0.5
		var top: float = minf(2.68, float(o.h) - 0.42)
		var panes: Array = []
		if d0 - float(bay[0]) > 0.4:
			panes.append([bay[0], d0 - 0.12])
		if float(bay[1]) - d1 > 0.4:
			panes.append([d1 + 0.12, bay[1]])
		var front: Array = [["gap", d0, 0.0, d1 - d0, top]] + cfg.get("more", [])
		for e: Array in panes:
			front.append(["gap", e[0], 0.78, float(e[1]) - float(e[0]), top - 0.78])
		var deep: float = cfg.get("deep", 2.0)
		house(o.long, o.deep, o.h, {"seed": cfg.seed, "key": cfg.get("key", "oldbrick"), "keys": [cfg.get("front", "lime"), cfg.get("key", "oldbrick"), cfg.get("key", "oldbrick"), cfg.get("key", "oldbrick")], "deep": deep,
			"rise": cfg.get("rise", 1.0), "eave": 0.34, "stacks": cfg.get("stacks", []), "tv": cfg.get("tv", []), "faces": [front, cfg.get("right", [["high", 0.0, 2.0, 0.9, 0.55]]), cfg.get("back", [["win", -1.2, 1.1, 1.1, 1.25, GREEN], ["high", 1.2, 2.0, 0.9, 0.5]]), cfg.get("left", [["high", 0.0, 2.0, 0.9, 0.55]])]})
		_inside(float(bay[0]) - 0.04, float(bay[1]) + 0.04, F, deep, top + 0.04, cfg.dado)
		for e: Array in panes:
			_shopfront(e[0], e[1], 0.78, top, F, col, maxi(1, int((float(e[1]) - float(e[0])) / 0.95)), cfg.get("pane", true))
			bx("enamel", e[0], e[1], 0.10, 0.78, F, F + 0.05, col)
			bx("wood", float(e[0]) - 0.04, float(e[1]) + 0.04, 0.72, 0.79, F - 0.26, F + 0.16)
			var n := maxi(1, int((float(e[1]) - float(e[0])) / 0.8))
			for k in n:
				var x := lerpf(e[0], e[1], (k + 0.5) / n)
				bx("enamel", x - 0.30, x + 0.30, 0.20, 0.64, F + 0.05, F + 0.062, col.darkened(0.2))
		for x: float in [float(bay[0]) - 0.07, d0 - 0.06, d1 + 0.06, float(bay[1]) + 0.07]:
			bx("enamel", x - 0.06, x + 0.06, 0.0, top + 0.14, F, F + 0.09, col.darkened(0.25))
		bx("stone", d0 - 0.1, d1 + 0.1, 0.0, 0.08, F - 0.28, F + 0.36)
		if cfg.has("awn"):
			_awning(float(bay[0]) - 0.16, float(bay[1]) + 0.16, top + 0.10, F + 0.05, 1.05, cfg.awn[0], cfg.awn[1])
		if cfg.has("sign"):
			var w: float = cfg.get("wide", minf(float(o.long) - 1.0, 4.0))
			board(cfg.sign, cfg.get("sign_x", 0.0), float(o.h) - 0.16, w, 0.56, F + 0.38, cfg.paper, cfg.ink, cfg.get("px", 0.0094), col.darkened(0.25))
			for x: float in [-w * 0.32, w * 0.32]:
				rod([Vector3(float(cfg.get("sign_x", 0.0)) + x, float(o.h) - 0.46, F + 0.05), Vector3(float(cfg.get("sign_x", 0.0)) + x, float(o.h) - 0.34, F + 0.40)], 0.016, IRON, 4)
		inner.call(F, o))


# ---------------------------------------------------------------- 小学

const P_F := 3.75      ## 教学楼半深
const P_IN := 1.75     ## 外廊多宽

## 二层外廊：绿门绿窗、白柱子、一溜栏杆花盆，正中一座钟，顶上八个红字
func _primary() -> void:
	var o := lot_of("小学教学楼")
	var l: float = o.long
	at(o.at, PI, func() -> void:
		var back := P_F - P_IN
		for i: int in [1, 2, 3]:
			side(l, P_F * 2.0, i, func(w: float) -> void:
				var it: Array = []
				var n := int(w / 3.0)
				for f in 2:
					for k in n:
						if i == 2 or k != 1:
							it.append(["win", (k + 0.5 - n * 0.5) * 3.0 - (1.2 if i == 3 else 0.0) + (1.2 if i == 1 else 0.0), 1.05 + f * 3.3, 1.4, 1.5, GREEN])
				if i == 2:
					it.append_array([["pipe", -7.5], ["pipe", 7.5], ["ivy", 12.6, 2.4, 1.6, 2.4, 120]])
				face(w, o.h, "redbrick", it, true, false)
				bx("stone", -w * 0.5, w * 0.5, 3.16, 3.30, 0.0, 0.06))
		bx("cellar", -l * 0.5 + 0.26, l * 0.5 - 0.26, 0.0, 6.55, -P_F + 0.26, back - 0.30)
		# 两层教室的墙：一间一扇门两扇窗
		for f in 2:
			at(Vector3(0, f * 3.3, back), 0.0, func() -> void:
				var it: Array = []
				for k in 5:
					var c := (k - 2) * 5.9
					if k == 2 and f == 0:
						it.append(["double", 0.0, 1.9, 2.55, SCHOOL_GREEN])
						continue
					it.append(["door", c - 1.95, 0.95, 2.45, SCHOOL_GREEN])
					for s: float in [-0.25, 1.6]:
						it.append(["win", c + s, 1.05, 1.45, 1.45, SCHOOL_GREEN])
				face(l - 0.56, 3.2, "yang", it, f == 0, false)
				for k in 5:
					var c := (k - 2) * 5.9
					if k == 2 and f == 0:
						continue
					bx("c", c - 1.36, c + 2.72, 0.36 if f == 0 else 0.0, 0.92, 0.0, 0.014, Color("#7fb39a"))
					bx("enamel", c - 2.30, c - 1.60, 2.66, 2.88, 0.0, 0.03, Color("#f4f1e6"))
					words(["一.1", "一.2", "", "二.1", "二.2", "三.1", "三.2", "音 乐", "四.1", "四.2"][k + f * 5], Vector3(c - 1.95, 2.77, 0.036), 0.0034, SCHOOL_RED, 26.0))
		for s: float in [-1.0, 1.0]:      # 外廊两头的山墙
			bx("redbrick", s * l * 0.5 - (0.28 if s > 0.0 else 0.0), s * l * 0.5 + (0.0 if s > 0.0 else 0.28), 0.0, 6.6, back, P_F)
		# 楼板、柱子、栏杆
		bx("concrete", -l * 0.5, l * 0.5, 0.0, 0.10, back, P_F + 0.20)
		bx("lime", -l * 0.5 + 0.02, l * 0.5 - 0.02, 3.08, 3.30, back, P_F + 0.06)
		bx("lime", -l * 0.5 + 0.02, l * 0.5 - 0.02, 6.30, 6.60, back, P_F + 0.06)
		bx("c", -l * 0.5 + 0.02, l * 0.5 - 0.02, 3.10, 3.28, P_F + 0.06, P_F + 0.07, Color("#7fb39a"))
		for k in 11:
			var x := -14.75 + k * 2.95
			for f in 2:
				bx("lime", x - 0.14, x + 0.14, f * 3.3 + (0.10 if f == 0 else 0.0), f * 3.3 + 3.1, P_F - 0.28, P_F)
			bx("c", x - 0.15, x + 0.15, 0.10, 0.95, P_F - 0.29, P_F + 0.01, Color("#7fb39a"))
		for k in 10:
			var x := -14.75 + k * 2.95
			bx("c", x + 0.14, x + 2.81, 3.30, 3.66, P_F - 0.20, P_F - 0.10, CHALK)
			for q in 9:
				var u := x + 0.28 + q * 0.30
				bx("enamel", u - 0.016, u + 0.016, 3.66, 4.28, P_F - 0.166, P_F - 0.134, SCHOOL_GREEN)
			bx("wood", x + 0.14, x + 2.81, 4.28, 4.35, P_F - 0.20, P_F - 0.10)
			if k % 3 != 1:
				at(Vector3(x + 1.5, 4.35, P_F - 0.42), 0.0, func() -> void: _pots(0.0, 1.5))
		# 楼顶一道女儿墙，当中高起来，钟和八个红字
		for i in 4:
			side(l, P_F * 2.0, i, func(w: float) -> void:
				bx("redbrick", -w * 0.5, w * 0.5, 6.6, 7.25, -0.24, 0.0)
				bx("stone", -w * 0.5 - 0.05, w * 0.5 + 0.05, 7.25, 7.34, -0.29, 0.06))
		bx("felt", -l * 0.5 + 0.2, l * 0.5 - 0.2, 6.56, 6.62, -P_F + 0.2, P_F - 0.2)
		prism([Vector2(-2.3, 6.6), Vector2(2.3, 6.6), Vector2(2.3, 8.1), Vector2(1.2, 8.75), Vector2(-1.2, 8.75), Vector2(-2.3, 8.1)], P_F - 0.30, P_F + 0.05, Color.WHITE, Transform3D.IDENTITY, "redbrick")
		prism([Vector2(-2.4, 8.1), Vector2(-1.25, 8.78), Vector2(1.25, 8.78), Vector2(2.4, 8.1), Vector2(2.4, 8.22), Vector2(1.28, 8.90), Vector2(-1.28, 8.90), Vector2(-2.4, 8.22)], P_F - 0.36, P_F + 0.12, Color("#e6dcc4"))
		_clock_face(Vector3(0, 7.62, P_F + 0.06), 0.62, 7.0, 40.0)
		var say := "好好学习天天向上"
		for k in 8:
			var x := (k - 3.5) * 1.55 + (-1.9 if k < 4 else 1.9)
			bx("enamel", x - 0.46, x + 0.46, 6.36, 7.22, P_F + 0.07, P_F + 0.10, Color("#f2ead4"))
			words(say[k], Vector3(x, 6.79, P_F + 0.11), 0.0125, SCHOOL_RED, 90.0)
		# 大门：门厅里的灯、两边的喜报
		for s: float in [-1.0, 1.0]:
			bx("c", s * 1.75 - 0.42, s * 1.75 + 0.42, 1.1, 2.3, back, back + 0.02, Color("#c9473c"))
			bx("flat", s * 1.75 - 0.36, s * 1.75 + 0.36, 1.18, 2.02, back + 0.02, back + 0.024, Color("#f3dca0"))
			words("喜报", Vector3(s * 1.75, 2.15, back + 0.03), 0.0040, Color("#f6e6a6"), 30.0)
			bx("concrete", s * 1.55 - 0.35, s * 1.55 + 0.35, 0.10, 0.55, P_F + 0.20, P_F + 0.9)
			at(Vector3(s * 1.55, 0.50, P_F + 0.34), 0.0, func() -> void: _pots(0.0, 0.7))
			solid(s * 1.55 - 0.36, s * 1.55 + 0.36, P_F + 0.2, P_F + 0.9, 0.9)
		for x: float in [-8.0, 0.0, 8.0]:
			for f in 2:
				cyl("enamel", Vector3(x, 2.86 + f * 3.3, back + 0.8), 0.14, 0.20, 0.10, 10, Color("#eef0ea"))
				ell(Vector3(x, 2.84 + f * 3.3, back + 0.8), Vector3(0.07, 0.05, 0.07), Color("#ffe6b0"), 8, 5, "lamp")
			_add_lamp(Vector3(x, 2.5, back + 1.3), Color(1.0, 0.80, 0.52), 9.0, 1.1, 0.25)
			halo(Vector3(x, 2.84, back + 0.8), 0.6, Color(1.0, 0.76, 0.44), 0.7)
		for x: float in [-12.0, 11.0]:      # 大喇叭
			_horn(Vector3(x, 6.0, P_F + 0.08), 0.0))


func _clock_face(p: Vector3, rad: float, hour: float, minute: float) -> void:
	at(p, 0.0, func() -> void:
		_disc("c", Vector3.ZERO, rad * 1.12, Color("#5f4a3a"), 24)
		_disc("clock", Vector3(0, 0, 0.02), rad, Color.WHITE, 24)
		for k in 12:
			var a := TAU * k / 12.0
			r(Vector3(sin(a) * rad * 0.84, cos(a) * rad * 0.84, 0.03), Vector3(0.05 if k % 3 == 0 else 0.03, rad * 0.16, 0.01), 0.0, 0.0, -a, Color("#2b2a33"), "flat")
		for h: Array in [[(hour + minute / 60.0) / 12.0, 0.50, 0.07], [minute / 60.0, 0.76, 0.045]]:
			var a := TAU * float(h[0])
			r(Vector3(sin(a), cos(a), 0) * rad * float(h[1]) * 0.45 + Vector3(0, 0, 0.045), Vector3(rad * float(h[2]) * 1.4, rad * float(h[1]), 0.012), 0.0, 0.0, -a, Color("#2b2a33"), "flat"))


func _horn(p: Vector3, yaw: float) -> void:
	at(p, yaw, func() -> void:
		rod([Vector3(0, 0, 0), Vector3(0, 0.1, 0.22)], 0.02, IRON, 5)
		for s: float in [-0.5, 0.5]:
			at(Vector3(0, 0.12, 0.2), s, func() -> void:
				for k in 10:
					var a := TAU * k / 10.0
					var e := TAU * (k + 1) / 10.0
					quad("enamel", Vector3(cos(a) * 0.05, sin(a) * 0.05, 0.05), Vector3(cos(e) * 0.05, sin(e) * 0.05, 0.05), Vector3(cos(e) * 0.24, sin(e) * 0.24, 0.5), Vector3(cos(a) * 0.24, sin(a) * 0.24, 0.5), Vector3(cos(a), sin(a), -0.4).normalized(), Color("#b9bfb8"))
					tri("c", Vector3(cos(a) * 0.23, sin(a) * 0.23, 0.49), Vector3(cos(e) * 0.23, sin(e) * 0.23, 0.49), Vector3(0, 0, 0.12), Vector3.BACK, Color("#6f7a78"))))


## 旗杆：白杆、三级台、飘着的红旗
func _flag(p: Vector3, h: float) -> void:
	at(p, 0.0, func() -> void:
		for k in 3:
			bx("stone", -1.1 + k * 0.25, 1.1 - k * 0.25, k * 0.16, (k + 1) * 0.16, -1.1 + k * 0.25, 1.1 - k * 0.25)
		pole(Vector3(0, 0.48, 0), 0.06, h, Color("#eceae0"), 0.04, 8)
		ell(Vector3(0, h + 0.54, 0), Vector3.ONE * 0.10, BRASS, 8, 6, "shiny")
		cloth(Vector3(0.92, h + 0.36, 0), 1.7, 1.12, Color("#d8352c"), 0, "sheet")
		solid(-1.1, 1.1, -1.1, 1.1, 1.0))


## 一串三角彩旗，从 a 拉到 c（引擎坐标，带高）
func _bunting(a: Vector3, c: Vector3, sag := 0.5) -> void:
	if era == "now" and area != "xuexiao":      # 大街上头如今干干净净，就学校还挂
		return
	_wire(a, c, sag)
	var run := a.distance_to(c)
	var n := int(run / 0.44)
	var side_ := Vector3(c.x - a.x, 0, c.z - a.z).normalized()
	var out := Vector3(-side_.z, 0, side_.x)
	for k in n:
		var u := (k + 0.5) / n
		var p := a.lerp(c, u) - Vector3(0, sag * 4.0 * u * (1.0 - u), 0)
		var col: Color = [Color("#d9485f"), Color("#f0b93a"), Color("#2E8B7A"), Color("#4c8fc0"), Color("#f4eee1")][k % 5]
		var tip := p + Vector3(0, -0.34, 0) + out * (0.07 if k % 2 else -0.05)
		tri("flat", p - side_ * 0.15, p + side_ * 0.15, tip, out, col)
		tri("flat", p + side_ * 0.15, p - side_ * 0.15, tip, -out, col)


## 水泥球台：砖头当网
func _ping_pong(p: Vector3, yaw: float) -> void:
	at(p, yaw, func() -> void:
		for s: float in [-0.85, 0.85]:
			bx("redbrick", s - 0.14, s + 0.14, 0.0, 0.70, -0.5, 0.5)
		bx("concrete", -1.37, 1.37, 0.70, 0.79, -0.76, 0.76)
		bx("flat", -1.37, 1.37, 0.79, 0.793, -0.02, 0.02, CHALK)
		for k in 6:
			bx("redbrick", -0.045, 0.045, 0.79, 0.86, -0.72 + k * 0.25, -0.52 + k * 0.25)
		r(Vector3(0.7, 0.81, 0.3), Vector3(0.17, 0.015, 0.15), 0.5, 0.0, 0.0, Color("#c9473c"))
		b(0.50, 0.60, 0.79, 0.815, 0.33, 0.37, WOOD_L)
		ell(Vector3(0.9, 0.82, -0.2), Vector3.ONE * 0.025, Color("#f6f2e8"), 6, 4)
		solid(-1.4, 1.4, -0.78, 0.78, 0.85))


## 篮球架：角铁架子、刷白的木板、红框
func _hoop(p: Vector3, yaw: float) -> void:
	at(p, yaw, func() -> void:      # 篮板朝 +Z
		for s: float in [-0.35, 0.35]:
			rod([Vector3(s, 0, -1.5), Vector3(s, 2.7, -0.9), Vector3(s, 3.35, 0.0)], 0.05, Color("#4f7f86"), 6)
			rod([Vector3(s, 0, -2.3), Vector3(s, 2.7, -0.9)], 0.035, Color("#4f7f86"), 5)
		b(-0.5, 0.5, 0.0, 0.16, -2.5, -1.2, Color("#8f8a80"))
		b(-0.9, 0.9, 2.95, 4.0, 0.0, 0.06, Color("#f2ede0"))
		for e: Array in [[-0.9, 0.9, 2.95, 3.01], [-0.9, 0.9, 3.94, 4.0], [-0.9, -0.84, 2.95, 4.0], [0.84, 0.9, 2.95, 4.0], [-0.3, 0.3, 3.16, 3.20], [-0.3, 0.3, 3.56, 3.60], [-0.3, -0.26, 3.16, 3.6], [0.26, 0.3, 3.16, 3.6]]:
			bx("flat", e[0], e[1], e[2], e[3], 0.06, 0.066, SCHOOL_RED)
		var ring: Array = []
		for k in 13:
			ring.append(Vector3(cos(TAU * k / 12.0) * 0.225, 3.05, 0.34 + sin(TAU * k / 12.0) * 0.225))
		rod(ring, 0.014, Color("#e0662e"), 4)
		for k in 8:
			var a := TAU * k / 8.0
			rod([Vector3(cos(a) * 0.22, 3.05, 0.34 + sin(a) * 0.22), Vector3(cos(a + 0.3) * 0.13, 2.68, 0.34 + sin(a + 0.3) * 0.13)], 0.006, Color("#f2ede0"), 3)
		solid(-0.55, 0.55, -2.5, -1.2, 2.5))


func _primary_yard() -> void:
	# 地：土操场，当中一条砖路通到楼门口，楼前一溜水泥
	slab("yard_ground", PackedVector2Array([Vector2(28.0, 39.0), Vector2(62.0, 39.0), Vector2(62.0, 42.0), Vector2(28.0, 42.0)]), 0.004)
	slab("walk", PackedVector2Array([Vector2(43.2, 41.8), Vector2(46.8, 41.8), Vector2(46.8, 54.6), Vector2(43.2, 54.6)]), 0.006)
	_flag(pt([50.2, 44.0]), 8.6)
	_ping_pong(pt([55.2, 49.4]), 0.0)
	_ping_pong(pt([59.3, 49.4]), 0.0)
	_hoop(pt([60.9, 44.2]), -PI * 0.5)
	# 西半边：大象滑梯、跷跷板、单杠、沙坑
	at(pt([33.0, 46.6]), PI * 0.5, func() -> void:
		prop("elephant_stone", Vector3.ZERO, 0.0, 1.5)
		solid(-1.3, 1.3, -1.9, 1.9, 1.8))
	at(pt([38.6, 48.9]), 0.25, func() -> void:
		cyl("enamel", Vector3(0, 0, 0), 0.10, 0.10, 0.44, 8, Color("#3f6f9a"))
		r(Vector3(0, 0.50, 0), Vector3(2.9, 0.07, 0.24), 0.0, 0.0, 0.14, Color("#d9a23c"))
		for s: float in [-1.0, 1.0]:
			rod([Vector3(s * 1.05, 0.5 + s * 0.15, -0.14), Vector3(s * 1.05, 0.82 + s * 0.15, -0.14), Vector3(s * 1.05, 0.82 + s * 0.15, 0.14), Vector3(s * 1.05, 0.5 + s * 0.15, 0.14)], 0.018, SCHOOL_RED, 5)
		solid(-1.5, 1.5, -0.2, 0.2, 0.8))
	at(pt([30.4, 42.9]), PI * 0.5, func() -> void:      # 单杠，高的矮的
		for q: Array in [[-1.9, 1.5], [-0.3, 1.9], [1.3, 1.9]]:
			pole(Vector3(q[0], 0, 0), 0.04, q[1], Color("#4c7391"), 0.04, 6)
		pole(Vector3(-1.9 + 1.6, 0, 0.02), 0.03, 1.5, Color("#4c7391"), 0.03, 6)
		rod([Vector3(-1.9, 1.48, 0), Vector3(-0.3, 1.48, 0)], 0.022, Color("#b9bfc2"), 6)
		rod([Vector3(-0.3, 1.88, 0), Vector3(1.3, 1.88, 0)], 0.022, Color("#b9bfc2"), 6)
		solid(-2.0, 1.4, -0.08, 0.08, 1.9))
	for q: Array in [[[31.0, 39.3], 6.0, [42.4, 52.4], 3.1], [[41.5, 39.3], 6.2, [42.4, 52.4], 3.2], [[48.5, 39.3], 6.2, [47.6, 52.4], 3.2], [[59.0, 39.3], 6.0, [47.6, 52.4], 3.1]]:
		_bunting(pt(q[0], q[1]), pt(q[2], q[3]), 0.55)
	at(pt([33.0, 41.9]), 0.0, func() -> void:      # 单杠边上的沙坑，插着一把小铲
		for e: Array in [[-1.5, 1.5, -0.95, -0.80], [-1.5, 1.5, 0.80, 0.95], [-1.5, -1.35, -0.95, 0.95], [1.35, 1.5, -0.95, 0.95]]:
			bx("stone", e[0], e[1], 0.0, 0.12, e[2], e[3])
		bx("flat", -1.35, 1.35, 0.0, 0.05, -0.80, 0.80, Color("#dcc08a"))
		for q: Array in [[-0.7, 0.2, 0.34], [0.5, -0.3, 0.42], [0.9, 0.3, 0.22]]:
			ell(Vector3(q[0], 0.04, q[1]), Vector3(q[2], 0.13, float(q[2]) * 0.8), Color("#e2c892"), 10, 5)
		rod([Vector3(0.5, 0.1, -0.3), Vector3(0.58, 0.46, -0.26)], 0.014, SCHOOL_RED, 4))
	small(func() -> void:
		# 地上的粉笔：跑道线、跳房子、丢手绢的圈
		at(pt([38.0, 44.2]), 0.0, func() -> void:
			for k in 22:
				var a := TAU * k / 22.0
				bc("chalk", Vector3(cos(a) * 1.5, 0.012, sin(a) * 1.5), Vector3(0.34, 0.004, 0.05), -a + PI * 0.5, 0.0, CHALK))
		at(pt([41.5, 50.5]), 0.3, func() -> void:
			for k in 8:
				var g := [[0, 0], [1, 0], [2, -0.5], [2, 0.5], [3, 0], [4, -0.5], [4, 0.5], [5, 0]][k] as Array
				_square(Vector3(0, 0.0, float(g[0]) * 0.5) + Vector3(float(g[1]) * 0.5, 0, 0), 0.24, CHALK))
		for y: float in [43.6, 47.6]:
			at(pt([55.5, y]), 0.0, func() -> void: bx("chalk", -5.6, 4.6, 0.0, 0.012, -0.03, 0.03, CHALK))
		prop("football_old", pt([41.0, 46.2]), 0.0, 1.0)
		prop("basket_flat", pt([56.6, 47.9]), 0.4, 0.9))
	tree(pt([29.6, 50.2]), 3.2, 8.0, 2.7, "huai", 0.9)
	tree(pt([39.8, 51.7]), 3.3, 8.6, 2.9, "huai", 0.9)
	tree(pt([52.0, 51.6]), 3.3, 8.2, 2.7, "huai", 0.9)
	tree(pt([61.3, 51.2]), 3.0, 7.4, 2.2, "huai", 0.7)


## 校门：两根方柱、铁艺的拱、四个铁皮字；两扇铁栅栏门往里敞着
func _primary_gate() -> void:
	at(pt([45.0, 52.5]), PI, func() -> void:      # +Z 朝街（北）
		for s: float in [-1.0, 1.0]:
			bx("redbrick", s * 2.8 - 0.32, s * 2.8 + 0.32, 0.0, 3.0, -0.32, 0.32)
			bx("stone", s * 2.8 - 0.38, s * 2.8 + 0.38, 0.0, 0.5, -0.38, 0.38)
			bx("stone", s * 2.8 - 0.40, s * 2.8 + 0.40, 3.0, 3.16, -0.40, 0.40)
			ell(Vector3(s * 2.8, 3.36, 0), Vector3.ONE * 0.19, Color("#fff0cc"), 12, 8, "lamp")
			halo(Vector3(s * 2.8, 3.36, 0), 0.9, Color(1.0, 0.78, 0.46), 0.8)
			solid(s * 2.8 - 0.35, s * 2.8 + 0.35, -0.35, 0.35, 3.0)
			at(Vector3(s * 2.44, 0, -0.1), PI * 0.5 + s * (PI * 0.5 - 1.25), func() -> void:      # 门扇
				for y: float in [0.16, 1.0, 1.9]:
					rod([Vector3(0, y, 0), Vector3(2.0, y, 0)], 0.022, SCHOOL_GREEN, 5)
				for k in 11:
					rod([Vector3(k * 0.2, 0.1, 0), Vector3(k * 0.2, 2.0 + 0.22 * sin(PI * k / 10.0), 0)], 0.013, SCHOOL_GREEN, 4)
				solid(0.0, 2.0, -0.06, 0.06, 2.0))
		for h: float in [3.3, 3.95]:      # 拱
			var arch_: Array = []
			for k in 11:
				arch_.append(Vector3(-2.7 + 0.54 * k, h + sin(PI * k / 10.0) * 0.62, 0))
			rod(arch_, 0.035, SCHOOL_GREEN, 6)
		for k in 9:
			var x := -2.16 + 0.54 * k
			rod([Vector3(x, 3.3 + sin(PI * (k + 1) / 10.0) * 0.62, 0), Vector3(x, 3.95 + sin(PI * (k + 1) / 10.0) * 0.62, 0)], 0.014, SCHOOL_GREEN, 4)
		for side_: float in [1.0, -1.0]:
			at(Vector3.ZERO, 0.0 if side_ > 0.0 else PI, func() -> void:
				for k in 4:
					var x := -1.5 + k * 1.0
					var y := 3.64 + sin(PI * (x + 2.7) / 5.4) * 0.62
					bx("enamel", x - 0.34, x + 0.34, y - 0.34, y + 0.34, 0.05, 0.08, SCHOOL_RED)
					words("河畔小学"[k], Vector3(x, y, 0.09), 0.0092, Color("#fbeecb"), 70.0))
		era_only(["now"], func() -> void: _led(Vector3(0, 3.02, 0.10), 4.8, 0.40, "欢迎小朋友　上课了慢慢走　红领巾戴好了吗", 0.0066))
		prism([Vector2(0, 0.42), Vector2(-0.12, 0.14), Vector2(-0.42, 0.13), Vector2(-0.18, -0.06), Vector2(-0.26, -0.36), Vector2(0, -0.18), Vector2(0.26, -0.36), Vector2(0.18, -0.06), Vector2(0.42, 0.13), Vector2(0.12, 0.14)], -0.05, 0.05, Color("#e0382e"), Transform3D(Basis(), Vector3(0, 4.98, 0)))
		_add_lamp(Vector3(0, 3.0, 1.0), Color(1.0, 0.76, 0.46), 9.0, 1.3)
		bx("enamel", 2.52, 3.08, 0.8, 2.7, 0.32, 0.35, Color("#f4f1e6"))      # 竖牌
		words("河\n畔\n小\n学", Vector3(2.8, 1.75, 0.36), 0.0068, Color("#2b2a33"), 50.0))


## 操场这边的围墙：西墙一大块黑板报，北墙里头画着画，南边楼后头一条窄道
func _primary_walls() -> void:
	# 临街那一面，背阴：画一长条颜色跳的画
	# 从老街过来的头一眼：街南那道背阴的墙，一墙纸飞机往学校飞；再过去是校训
	by([12.36, 49.68], [23.69, 51.42], 9.0, [20, 54], func() -> void: _painted(3))
	by([27.35, 51.5], [34.45, 52.62], 3.6, [31, 56], func() -> void: _say(0.0, "好 好 学 习", SCHOOL_RED, 4.2))
	by([33.25, 52.5], [42.5, 52.5], 4.6, [38, 48], func() -> void: _kids_wall(7.6, 0))
	by([47.5, 52.5], [62.5, 52.5], 5.0, [55, 48], func() -> void: _kids_wall(7.0, 1))
	by([47.5, 52.5], [62.5, 52.5], 11.6, [55, 48], func() -> void:
		_climb(Vector3(0.0, 1.7, 0.08), 1.6, 0.7, 110)
		_climb(Vector3(0.2, 2.25, -0.02), 1.9, 0.2, 60))
	by([27.5, 51.5], [27.5, 31.0], 6.2, [33, 46], func() -> void: _big_board())
	by([27.5, 51.5], [27.5, 31.0], 10.3, [33, 46], func() -> void:
		_climb(Vector3(0.0, 1.5, 0.08), 0.9, 0.9, 80))
	by([62.5, 31.0], [62.5, 52.5], 12.2, [55, 44], func() -> void:
		_say(0.0, "锻炼身体", SCHOOL_RED, 3.2))
	by([62.5, 31.0], [62.5, 52.5], 18.0, [55, 44], func() -> void:
		_climb(Vector3(0.0, 1.4, 0.08), 1.2, 1.0, 100)
		_bench_long(Vector3(-2.6, 0, 0.45), 1.8))
	# 学校街上走着看见的那几段
	by([34.39, 52.61], [45.25, 54.35], 2.2, [38, 58], func() -> void:
		_climb(Vector3(0.0, 2.3, 0.10), 1.5, 0.6, 100)
		_climb(Vector3(0.2, 2.9, -0.02), 1.7, 0.24, 60))
	by([34.39, 52.61], [45.25, 54.35], 5.4, [38, 58], func() -> void: _news_board())
	by([45.09, 54.34], [62.58, 53.42], 15.4, [60, 58], func() -> void: _kids_wall(3.6, 0))
	by([45.09, 54.34], [62.58, 53.42], 4.9, [52, 58], func() -> void:
		_say(0.0, "天天向上", Color("#3f7463"))
		prop("bicycle", Vector3(-0.3, 0, 0.45), 0.04, 0.95)
		solid(-1.2, 0.8, 0.0, 0.7, 1.0))
	by([45.09, 54.34], [62.58, 53.42], 8.2, [52, 58], func() -> void:
		_climb(Vector3(0.0, 2.2, 0.10), 1.4, 0.7, 110)
		_climb(Vector3(0.2, 2.9, -0.02), 1.6, 0.24, 60))
	by([45.09, 54.34], [62.58, 53.42], 12.6, [56, 58], func() -> void: _bus_stop("学校街", "4 路", "早市  学校街  老厂  火车站"))


func _bench_long(p: Vector3, long: float) -> void:
	at(p, 0.0, func() -> void:
		for s: float in [-0.4, 0.4]:
			bx("concrete", s * long - 0.08, s * long + 0.08, 0.0, 0.40, -0.16, 0.16)
		bx("wood", -long * 0.5, long * 0.5, 0.40, 0.46, -0.19, 0.19)
		solid(-long * 0.5, long * 0.5, -0.2, 0.2, 0.46))


## 孩子画在墙上的：天、山坡、太阳、小房子、气球、手拉手的小人
func _kids_wall(w: float, kind: int) -> void:
	var z := 0.02
	bx("lime", -w * 0.5 - 0.1, w * 0.5 + 0.1, 0.40, 2.04, 0.0, z)
	bx("flat", -w * 0.5, w * 0.5, 0.48, 1.96, z, z + 0.003, [Color("#a9d2dc"), Color("#f0d79a")][kind])
	var dot := func(x: float, y: float, rx: float, ry: float, col: Color, lift: float) -> void:
		prism(arc(x, y, rx, ry, 14, 0.0, TAU - 0.42), z + lift, z + lift + 0.002, col, Transform3D.IDENTITY, "flat")
	for k in 4:
		var x0 := -w * 0.5 + k * w * 0.22
		var poly: Array = [Vector2(x0, 0.48)]
		for q in 9:
			poly.append(Vector2(x0 + w * 0.34 * q / 8.0, 0.48 + (0.34 + 0.12 * (k % 2)) * sin(PI * q / 8.0)))
		poly.append(Vector2(x0 + w * 0.34, 0.48))
		prism(poly, z + 0.003 + 0.001 * k, z + 0.005 + 0.001 * k, [Color("#8fbf8a"), Color("#6fae8c"), Color("#a7c983"), Color("#5f9f86")][(k + kind) % 4], Transform3D.IDENTITY, "flat")
	if kind == 0:
		dot.call(w * 0.5 - 0.7, 1.6, 0.24, 0.24, Color("#f2a33e"), 0.004)
		for k in 9:
			var a := TAU * k / 9.0
			r(Vector3(w * 0.5 - 0.7 + cos(a) * 0.34, 1.6 + sin(a) * 0.34, z + 0.006), Vector3(0.12, 0.035, 0.002), 0.0, 0.0, a, Color("#f2a33e"), "flat")
		for k in 3:      # 火箭、飞机、气球
			var x := -w * 0.5 + 0.8 + k * 0.62
			dot.call(x, 1.52 + 0.12 * (k % 2), 0.16, 0.20, [Color("#d9485f"), Color("#f0c048"), Color("#2E8B7A")][k], 0.005)
			bx("flat", x - 0.006, x + 0.006, 0.95, 1.33 + 0.12 * (k % 2), z + 0.006, z + 0.007, Color("#5f5a55"))
	else:
		for k in 5:      # 一列小火车
			var x := -1.9 + k * 0.72
			bx("flat", x - 0.30, x + 0.30, 1.0, 1.42, z + 0.010, z + 0.012, [Color("#d9485f"), Color("#3f7fa6"), Color("#e9a23c"), Color("#2E8B7A"), Color("#8b5f9e")][k])
			bx("flat", x - 0.16, x + 0.16, 1.16, 1.34, z + 0.012, z + 0.014, Color("#f6f2e6"))
			for s: float in [-0.16, 0.16]:
				dot.call(x + s, 0.98, 0.075, 0.075, Color("#33292c"), 0.012)
		for k in 3:
			dot.call(-2.3 - k * 0.20, 1.60 + k * 0.07, 0.10 + 0.03 * k, 0.09 + 0.02 * k, Color("#f6f2e6"), 0.006)
	for k in 5:      # 手拉手
		var x := (0.1 if kind == 0 else 2.0) + k * 0.36 - 0.6
		var col: Color = [Color("#2E8B7A"), Color("#D9485F"), Color("#e9a23c"), Color("#4c7391"), Color("#b0608a")][k]
		prism([Vector2(x - 0.05, 1.02), Vector2(x + 0.05, 1.02), Vector2(x + 0.11, 0.72), Vector2(x - 0.11, 0.72)], z + 0.012, z + 0.014, col, Transform3D.IDENTITY, "flat")
		dot.call(x, 1.10, 0.075, 0.08, Color("#f0c9a4"), 0.012)
		prism(arc(x, 1.12, 0.08, 0.07, 8, 0.0, PI), z + 0.015, z + 0.016, Color("#3a2a28"), Transform3D.IDENTITY, "flat")
		if k < 4:
			bx("flat", x + 0.05, x + 0.31, 0.90, 0.925, z + 0.011, z + 0.0125, Color("#f0c9a4"))


## 操场边上的大黑板报：花边、报头、两栏字、一幅粉笔画
func _big_board() -> void:
	bx("wood", -2.3, 2.3, 0.62, 2.06, 0.0, 0.06)
	bx("chalkboard", -2.22, 2.22, 0.70, 1.98, 0.06, 0.072)
	bx("rooftile", -2.45, 2.45, 2.06, 2.14, -0.02, 0.34)
	words("学 习 园 地", Vector3(0, 1.80, 0.08), 0.0058, Color("#f6e6a6"), 34.0)
	small(func() -> void:
		for k in 24:
			bx("chalk", -2.16 + k * 0.18, -2.06 + k * 0.18, 0.73, 0.755, 0.072, 0.074, [Color("#e88f9a"), Color("#f2cf5e"), Color("#8fc9b0")][k % 3])
			bx("chalk", -2.16 + k * 0.18, -2.06 + k * 0.18, 1.925, 1.95, 0.072, 0.074, [Color("#8fc9b0"), Color("#e88f9a"), Color("#f2cf5e")][k % 3])
		for col in 2:
			for line in 9:
				var x := -2.05 + col * 0.98
				bx("chalk", x, x + 0.84 - 0.12 * float((line * 5 + col * 2) % 4), 1.60 - line * 0.085, 1.617 - line * 0.085, 0.072, 0.074, Color("#d9ddd2"))
		for k in 12:
			var a := TAU * k / 12.0
			bc("chalk", Vector3(1.45 + cos(a) * 0.30, 1.32 + sin(a) * 0.30, 0.074), Vector3(0.14, 0.03, 0.003), 0.0, 0.0, Color("#f2cf5e") if k % 2 else Color("#e88f9a"))
		for k in 5:
			bx("chalk", 0.4 + k * 0.42, 0.52 + k * 0.42, 0.84, 0.98 + 0.05 * (k % 2), 0.072, 0.074, Color("#8fc9b0")))


# ---------------------------------------------------------------- 街北三家铺子

func _stationery() -> void:
	_shop("文具店", {"seed": 61, "col": Color("#3f7fa0"), "dado": Color("#8fb8c4"), "door": [0.55, 1.15], "bay": [-2.2, 2.25], "sign": "向 阳 文 具", "paper": Color("#f3e6c0"), "ink": Color("#2f5f8f"), "wide": 3.3, "sign_x": -0.5,
		"awn": [Color("#e9b23c"), Color("#f4eee1")], "tv": [[1.6, -0.5]]}, func(F: float, _o: Dictionary) -> void:
		_shelf(-2.1, 2.15, 0.95, 2.40, F - 1.98, 0.36, 0.28)
		bx("wood", -2.05, -0.2, 0.0, 0.86, F - 1.25, F - 0.75)      # 玻璃柜台
		bx("glass", -2.0, -0.25, 0.86, 0.90, F - 1.22, F - 0.78, Color(0.5, 0.3, 0.4))
		for k in 9:      # 橱窗里：铅笔盒、本子、小皮球
			bx("flat", -2.05 + k * 0.23, -1.88 + k * 0.23, 0.80, 0.98 + 0.07 * (k % 3), F - 0.24, F - 0.10, GOODS[(k * 3) % GOODS.size()])
		for k in 4:      # 挂着的书包
			at(Vector3(1.38 + k * 0.25, 1.95, F - 0.28), 0.0, func() -> void:
				b(-0.11, 0.11, -0.20, 0.10, -0.05, 0.05, [Color("#3f7463"), Color("#c9473c"), Color("#3f5f8f"), Color("#d9a23c")][k])
				b(-0.11, 0.11, -0.06, 0.11, 0.05, 0.062, [Color("#2f5a4c"), Color("#a5382f"), Color("#2f4a73"), Color("#b5832c")][k]))
		_tube_light(-0.4, 2.56, F - 0.9, 5.4, 1.2, 0.55)
		# 一支大铅笔横在檐口上：老远就知道卖什么
		at(Vector3(0.2, 4.28, F - 0.35), 0.0, func() -> void:
			var hex: Array = []
			for k in 6:
				hex.append(Vector2(cos(TAU * k / 6.0), sin(TAU * k / 6.0)) * 0.27)
			var turn := Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, PI / 6.0), Vector3(-1.9, 0, 0))
			prism(hex, 0.0, 3.2, Color("#f0b93a"), turn)
			prism(hex.map(func(v: Vector2) -> Vector2: return v * 1.06), -0.16, 0.0, Color("#b9bfc2"), turn)
			prism(hex.map(func(v: Vector2) -> Vector2: return v * 1.0), -0.48, -0.16, Color("#e0788a"), turn)
			for k in 6:
				var a := TAU * (k / 6.0) + PI / 6.0
				var e := TAU * ((k + 1) / 6.0) + PI / 6.0
				var u := Vector3(1.3, sin(a) * 0.27, cos(a) * 0.27)
				var v := Vector3(1.3, sin(e) * 0.27, cos(e) * 0.27)
				var tip := Vector3(2.1, 0, 0)
				var n := Vector3(0.4, sin((a + e) * 0.5), cos((a + e) * 0.5)).normalized()
				tri("c", u, v, tip, n, Color("#e9c79a"))
				tri("c", u.lerp(tip, 0.66) + n * 0.01, v.lerp(tip, 0.66) + n * 0.01, tip + Vector3(0.03, 0, 0), n, Color("#3a3438"))
			for x: float in [-1.2, 0.8]:
				rod([Vector3(x, -0.9, 0.1), Vector3(x, -0.2, 0.0)], 0.03, IRON, 5))
		# 门口一架子风车、一盆小皮球
		at(Vector3(-1.5, 0, F + 1.25), 0.0, func() -> void:
			rod([Vector3(0, 0, 0), Vector3(0, 1.75, 0)], 0.022, WOOD_L, 5)
			cyl("c", Vector3.ZERO, 0.2, 0.16, 0.10, 8, Color("#8a5f3e"))
			for y: float in [1.0, 1.4, 1.74]:
				rod([Vector3(-0.5, y, 0), Vector3(0.5, y, 0)], 0.014, WOOD_L, 4)
				for k in 4:
					_pinwheel(Vector3(-0.45 + k * 0.30, y + 0.12, 0.05), 0.13, k + int(y * 5.0))
			solid(-0.5, 0.5, -0.2, 0.2, 1.7))
		at(Vector3(2.0, 0, F + 0.75), 0.0, func() -> void:
			_basin(Vector3(0, 0.30, 0), 0.36, Color("#6f9fb0"))
			legs(-0.24, 0.24, -0.24, 0.24, 0.32, 0.014, WOOD_L)
			for k in 7:
				ell(Vector3(cos(k * 0.9) * 0.18 * (k % 3) * 0.6, 0.46 + 0.07 * (k % 2), sin(k * 0.9) * 0.18), Vector3.ONE * 0.10, GOODS[(k * 2) % GOODS.size()], 8, 6)
			solid(-0.36, 0.36, -0.36, 0.36, 0.6)))


func _pinwheel(p: Vector3, s: float, k: int) -> void:
	for q in 4:
		var a := TAU * q / 4.0 + k * 0.5
		var u := Vector3(cos(a), sin(a), 0) * s
		var v := Vector3(cos(a + 0.8), sin(a + 0.8), 0.25) * s * 0.9
		tri("flat", p, p + u, p + v, Vector3.BACK, [Color("#d9485f"), Color("#f0c048"), Color("#2E8B7A"), Color("#4c7fae")][(q + k) % 4])
		tri("flat", p, p + v, p + u, Vector3.FORWARD, [Color("#d9485f"), Color("#f0c048"), Color("#2E8B7A"), Color("#4c7fae")][(q + k) % 4])


## 小人书铺：门脸敞着，一绳一绳夹着小人书，地上几条矮凳
func _comics() -> void:
	_shop("小人书铺", {"seed": 62, "col": Color("#a8503c"), "dado": Color("#c99a6a"), "door": [0.0, 3.6], "bay": [-1.8, 1.8], "front": "oldbrick", "sign": "小 人 书", "paper": Color("#c9473c"), "ink": Color("#fbeecb"), "wide": 3.0}, func(F: float, _o: Dictionary) -> void:
		for row in 4:      # 里墙一架一架的书
			bx("wood", -1.75, 1.75, 0.62 + row * 0.46, 0.65 + row * 0.46, F - 1.96, F - 1.70)
			for k in 15:
				_book_face(Vector3(-1.62 + k * 0.23, 0.65 + row * 0.46, F - 1.78), 0.18, 0.27, k * 3 + row * 7)
		for s: float in [-1.0, 1.0]:      # 两边门板上也是
			at(Vector3(s * 1.78, 0, F - 0.85), -s * PI * 0.5, func() -> void:
				for row in 3:
					bx("wood", -0.55, 0.55, 0.72 + row * 0.5, 0.75 + row * 0.5, 0.0, 0.10)
					for k in 4:
						_book_face(Vector3(-0.40 + k * 0.27, 0.75 + row * 0.5, 0.05), 0.20, 0.29, k * 5 + row * 3))
		for y: float in [2.12, 2.46]:      # 门口两道绳
			rod([Vector3(-1.75, y, F + 0.10), Vector3(1.75, y, F + 0.10)], 0.006, Color("#8a7a5c"), 3)
			for k in 12:
				_book_face(Vector3(-1.58 + k * 0.287, y - 0.27, F + 0.10), 0.19, 0.27, k * 2 + int(y * 10.0))
		_tube_light(0.0, 2.56, F - 1.0, 5.4, 1.2, 0.6)
		for q: Array in [[-1.25, 0.95, 0.1], [0.15, 1.25, -0.08], [1.35, 0.85, 0.25]]:
			bench_at(Vector3(q[0], 0, F + float(q[1])), q[2], 0.95, 0.30, Color("#a87a50"))
		small(func() -> void:
			for q: Array in [[-1.0, 0.95, 0.31], [0.4, 1.26, 0.31], [0.75, 0.9, 0.0]]:
				r(Vector3(q[0], float(q[2]) + 0.012, F + float(q[1])), Vector3(0.30, 0.012, 0.19), 0.6 * float(q[0]), 0.0, 0.0, Color("#f1ead8"))))


## 一本小人书立着：封面一块色、一个圆脑袋
func _book_face(p: Vector3, w: float, h: float, k: int) -> void:
	bx("flat", p.x - w * 0.5, p.x + w * 0.5, p.y, p.y + h, p.z, p.z + 0.012, GOODS[k % GOODS.size()].lerp(Color("#f1ead8"), 0.12))
	bx("flat", p.x - w * 0.42, p.x + w * 0.42, p.y + h * 0.76, p.y + h * 0.92, p.z + 0.012, p.z + 0.014, Color("#f6efdc"))
	bx("flat", p.x - w * 0.22, p.x + w * (0.1 + 0.05 * (k % 4)), p.y + h * 0.12, p.y + h * (0.48 + 0.05 * (k % 3)), p.z + 0.012, p.z + 0.014, GOODS[(k * 3 + 4) % GOODS.size()])


## 冷饮店：蓝白条布篷、冰棍箱子、汽水，屋顶上立着个大甜筒
func _ices() -> void:
	_shop("冷饮店", {"seed": 63, "col": Color("#4f9a9e"), "dado": Color("#bfe0dc"), "door": [1.35, 1.15], "bay": [-2.3, 2.25], "sign": "冷 饮", "paper": Color("#f6f2e6"), "ink": Color("#2f7fa0"), "wide": 2.2, "sign_x": -1.2, "px": 0.0105,
		"awn": [Color("#4f9fc0"), Color("#f6f2e8")]}, func(F: float, _o: Dictionary) -> void:
		_shelf(-2.1, 2.1, 1.05, 2.35, F - 1.98, 0.44, 0.28)
		bx("enamel", -2.2, 0.4, 0.0, 0.94, F - 1.30, F - 0.72, Color("#eef3ee"))      # 冰柜
		bx("enamel", -2.2, 0.4, 0.60, 0.78, F - 0.72, F - 0.71, Color("#4f9fc0"))
		bx("glass", -2.1, 0.3, 0.94, 0.97, F - 1.25, F - 0.77, Color(0.8, 0.2, 0.5))
		_tube_light(-0.6, 2.56, F - 0.9, 6.0, 1.4, 0.6, Color(0.86, 0.95, 1.0))
		for k in 8:
			cyl("enamel", Vector3(-2.1 + k * 0.33, 0.80, F - 0.17), 0.045, 0.036, 0.24, 7, [Color("#e08a3a"), Color("#5f9a6a"), Color("#c9605c")][k % 3])
		at(Vector3(0.5, 3.9, F - 0.9), 0.10, func() -> void:      # 大甜筒
			pole(Vector3(0, -0.6, 0), 0.05, 0.8, IRON, 0.05, 6)
			lathe(Vector3(0, 0.1, 0), [[0.05, 0.0], [0.42, 1.15], [0.50, 1.18], [0.50, 1.30], [0.0, 1.30]], Color("#dca45c"), 12)
			for k in 3:
				lathe(Vector3(0.03 * (k % 2), 1.38 + k * 0.30, 0), [[0.0, 0.0], [0.46 - 0.13 * k, 0.04], [0.52 - 0.14 * k, 0.18], [0.36 - 0.13 * k, 0.34], [0.0, 0.36]], [Color("#f7efe0"), Color("#f2b9c0"), Color("#f7efe0")][k], 14)
			ell(Vector3(0.02, 2.36, 0), Vector3(0.11, 0.13, 0.11), Color("#d8352c"), 8, 6))
		at(Vector3(-1.5, 0, F + 1.35), 0.12, func() -> void:      # 冰棍箱：白漆木箱、棉被、轮子
			b(-0.42, 0.42, 0.34, 0.92, -0.28, 0.28, Color("#f3efe2"))
			b(-0.44, 0.44, 0.90, 0.98, -0.30, 0.30, Color("#8fb8c9"))
			r(Vector3(0.05, 1.0, 0.05), Vector3(0.66, 0.07, 0.5), 0.1, 0.0, 0.04, Color("#c9605c"))
			words("冰棍", Vector3(0, 0.63, 0.29), 0.0074, Color("#2f7fa0"), 36.0)
			for s: float in [-0.44, 0.44]:
				r(Vector3(s, 0.17, 0), Vector3(0.05, 0.30, 0.30), 0.0, PI * 0.25, 0.0, Color("#2f2b2e"))
			solid(-0.46, 0.46, -0.32, 0.32, 1.0))
		_umbrella(Vector3(-0.15, 0, F + 1.75), 2.35, 1.05, [Color("#d9605c"), Color("#f4eee1")])
		solid(-0.3, 0.0, F + 1.6, F + 1.9, 1.2)
		at(Vector3(2.35, 0, F + 0.55), 0.0, func() -> void:
			_crate(Color("#3f7fa0"))
			at(Vector3(0.03, 0.30, 0), 0.06, func() -> void: _crate(Color("#c9573c")))
			solid(-0.28, 0.28, -0.2, 0.2, 0.7)))


# ---------------------------------------------------------------- 家属楼

## 三层的家属楼：doors 单元门在哪几处，what 阳台轮着来
func _flats(o: Dictionary, key: String, doors: Array, no: int, what: Array) -> void:
	var l: float = o.long
	var d: float = o.deep
	var h: float = o.h
	at(o.at, o.yaw, func() -> void:
		var n := int(l / 3.0)
		var bays: Array = []
		for k in n:
			var x := (k + 0.5 - n * 0.5) * (l - 0.6) / n
			if not doors.any(func(q: float) -> bool: return absf(q - x) < 1.6):
				bays.append(x)
		side(l, d, 0, func(w: float) -> void:
			var it: Array = []
			for x: float in bays:
				for f in 3:
					it.append(["win", x, 1.05 + f * 3.1, 1.5, 1.5, FRAMES[(f + no) % 4]])
			for q: float in doors:
				it.append(["double", q, 1.5, 2.5, GREEN])
				for f in 2:
					it.append(["win", q, 4.0 + f * 3.1, 0.9, 1.5, GREEN])
				it.append(["pipe", q + 1.15])
			face(w, h, key, it, true, false)
			for y: float in [3.0, 6.1]:
				bx("stone", -w * 0.5, w * 0.5, y, y + 0.13, 0.0, 0.05)
			for k in bays.size():
				for f in 2:
					if (k + f + no) % 3 != 2:
						_balcony(bays[k], 3.1 + f * 3.1, 2.4, what[(k * 2 + f) % 4])
			for i in doors.size():
				var q: float = doors[i]
				bx("concrete", q - 1.15, q + 1.15, 2.80, 2.93, 0.0, 1.0)
				bx("enamel", q + 0.95, q + 1.5, 2.1, 2.45, 0.0, 0.03, Color("#2f5f9e"))
				words("%d 门" % (i + 1), Vector3(q + 1.22, 2.27, 0.04), 0.0040, Color("#f4f1e6"), 36.0)
				ell(Vector3(q, 2.74, 0.5), Vector3(0.09, 0.05, 0.09), Color("#ffe6b0"), 8, 5, "lamp")
				_add_lamp(Vector3(q, 2.4, 0.9), Color(1.0, 0.74, 0.44), 7.0, 1.3)
				halo(Vector3(q, 2.7, 0.5), 0.7, Color(1.0, 0.72, 0.40), 0.8)
			_climb(Vector3(-w * 0.5 + 0.9, 2.2, 0.08), 0.7, 2.0, 120)
			_climb(Vector3(-w * 0.5 + 0.7, 5.2, 0.08), 0.5, 1.4, 50))
		for i: int in [1, 2, 3]:
			side(l, d, i, func(w: float) -> void:
				var it: Array = [["pipe", w * 0.5 - 0.5]]
				var m := int(w / 3.0)
				for f in 3:
					for k in m:
						if i == 2 or k == 1:
							it.append(["win", (k + 0.5 - m * 0.5) * 2.9, 1.1 + f * 3.1, 1.05, 1.25, FRAMES[(f + k) % 4]])
				if i != 2:
					it.append(["ivy", -w * 0.25, 2.2, 1.1, 2.1, 130])
				face(w, h, key, it, true, false)
				for y: float in [3.0, 6.1]:
					bx("stone", -w * 0.5, w * 0.5, y, y + 0.13, 0.0, 0.05))
		bx("cellar", -l * 0.5 + 0.26, l * 0.5 - 0.26, 0.0, h - 0.04, -d * 0.5 + 0.26, d * 0.5 - 0.30)
		bx("felt", -l * 0.5 + 0.2, l * 0.5 - 0.2, h - 0.04, h + 0.02, -d * 0.5 + 0.2, d * 0.5 - 0.2)
		for i in 4:
			side(l, d, i, func(w: float) -> void:
				bx(key, -w * 0.5, w * 0.5, h - 0.01, h + 0.7, -0.24, 0.0)
				bx("stone", -w * 0.5 - 0.05, w * 0.5 + 0.05, h + 0.7, h + 0.79, -0.29, 0.06))
		antenna(Vector3(l * 0.28, h, 0.6), 3.2, 1.1)
		antenna(Vector3(-l * 0.30, h, -1.0), 2.6, 0.9, 1.1)
		bx("concrete", -1.2, 1.6, h, h + 1.9, -2.8, -1.0)
		for x: float in [-l * 0.38, -l * 0.08]:
			pole(Vector3(x, h, 2.4), 0.03, 2.2, Color("#8f8a80"), 0.03, 5)
		clothesline(Vector3(-l * 0.38, h + 2.1, 2.4), Vector3(-l * 0.08, h + 2.1, 2.4), [[0.9, 1.3, 1.5, Color("#efe8da"), 3, "sheet"], [2.6, 1.3, 1.4, [Color("#a9cbd0"), Color("#e9b7ae")][no % 2], 2, "sheet"]], 0.05)
		at(Vector3(0, 0, d * 0.5), 0.0, func() -> void:      # 楼根底下
			var x := l * 0.5 - 1.6
			if no == 3:      # 楼底下的公用电话和小窗口
				x = 3.4
				prop("payphone", Vector3(x, 0, 0.30), 0.0, 1.0)
				solid(x - 0.35, x + 0.35, 0.0, 0.5, 1.6)
				_blade(x + 0.7, 2.35, "电话", Color("#e9b23c"), Color("#2b2a33"), 0.62, 0.44)
				_flower_steps(5.9, 1.5)
			else:
				_bike_plain(Vector3(x - 0.5, 0, 0.55), 0.06, Color("#2f6f66"))
				_bike_plain(Vector3(x - 0.9, 0, 0.95), -0.05, Color("#a8384a"))
				solid(x - 1.8, x + 0.5, 0.2, 1.2, 1.0)
				prop("planter_long", Vector3(-0.2, 0, 0.42), 0.0, 1.0)
				solid(-1.0, 0.6, 0.1, 0.75, 0.6)))


# ---------------------------------------------------------------- 学校后墙、车铺后头的小院

func _school_lane() -> void:
	# 两头的头一眼：街上看得见一道铁拱，进去右手一墙向日葵；从学校街拐进来是月亮底下的猫
	at(pt([29.1, 26.9]), deg_to_rad(50.0), func() -> void: _lane_arch("学校后巷", 2.5, Color("#a8443c"), 2.9))
	by([27.25, 31.9], [27.25, 51.35], 2.25, [26, 34], func() -> void: _painted(1, 0.74))
	by([27.25, 31.9], [27.25, 51.35], 17.3, [26, 48], func() -> void: _painted(2, 0.74))
	by([24.75, 33.15], [24.75, 50.85], 3.0, [26, 42], func() -> void:
		_climb(Vector3(0.0, 2.1, 0.09), 1.5, 0.75, 120)
		_climb(Vector3(0.2, 2.9, -0.02), 1.7, 0.24, 60))
	by([24.75, 33.15], [24.75, 50.85], 8.0, [26, 42], func() -> void: _say(0.0, "爱护校园", Color("#3f7463")))
	by([24.75, 33.15], [24.75, 50.85], 12.6, [26, 42], func() -> void:
		_climb(Vector3(0.0, 1.9, 0.09), 1.3, 0.9, 110))
	by([24.75, 33.15], [24.75, 50.85], 5.6, [26, 42], func() -> void:
		bx("redbrick", -0.6, 0.5, 0.5, 1.5, -0.01, 0.01)
		bx("lime", 0.3, 1.1, 1.4, 2.2, -0.01, 0.012))
	by([27.25, 31.9], [27.25, 51.35], 6.9, [26, 42], func() -> void: _say(0.0, "勤奋好学", SCHOOL_RED))
	by([27.25, 31.9], [27.25, 51.35], 12.1, [26, 42], func() -> void:
		bx("redbrick", -0.5, 0.7, 0.4, 1.3, -0.01, 0.01)
		_climb(Vector3(0.1, 0.55, 0.05), 0.9, 0.5, 60))
	by([24.75, 33.15], [24.75, 50.85], 15.8, [26, 42], func() -> void:
		_name_plate(0.0, "学校后墙")
		_lamp_shade(Vector3(-0.9, 2.45, 0), 0.0))
	by([27.25, 31.9], [27.25, 51.35], 4.6, [26, 42], func() -> void:      # 小孩画的身高线、心、火柴人
		for k in 7:
			bx("chalk", -0.5, -0.5 + (0.30 if k % 2 else 0.18), 0.70 + k * 0.14, 0.715 + k * 0.14, 0.0, 0.004, CHALK)
		for q: Array in [[0.6, 1.2, Color("#D9485F")], [0.95, 1.32, Color("#2E8B7A")]]:
			for s: float in [-1.0, 1.0]:
				prism(arc(float(q[0]) + s * 0.07, float(q[1]), 0.085, 0.085, 8, 0.0, TAU - 0.7), 0.0, 0.004 + 0.001 * s, q[2], Transform3D.IDENTITY, "flat")
			prism([Vector2(float(q[0]) - 0.145, float(q[1]) - 0.04), Vector2(float(q[0]), float(q[1]) - 0.24), Vector2(float(q[0]) + 0.145, float(q[1]) - 0.04)], 0.0, 0.006, q[2], Transform3D.IDENTITY, "flat"))
	by([27.25, 31.9], [27.25, 51.35], 9.4, [26, 42], func() -> void:
		_climb(Vector3(0.0, 2.3, 0.10), 1.6, 0.6, 110)
		_climb(Vector3(-0.2, 2.9, -0.02), 1.8, 0.24, 60))
	by([27.25, 31.9], [27.25, 51.35], 14.4, [26, 42], func() -> void:
		_lamp_shade(Vector3(0, 2.45, 0), 0.0)
		small(func() -> void: prop("pots_row", Vector3(0.9, 0, 0.26), 0.0, 0.8)))
	_across([24.75, 38.4], [27.25, 38.2], 2.95, [[0.5, 0.46, 0.60, Color("#e9e2d2"), 0, "shirt"], [1.1, 0.46, 0.66, Color("#D9485F"), 1, "shirt"], [1.7, 0.42, 0.62, Color("#2E8B7A"), 2, "pants"]])


## 车铺后头的小院：门开着，一棵石榴、一架葡萄，两把挨着的椅子。正房两间，一左一右两扇门
func _nook() -> void:
	var o := lot_of("小院正房")
	at(o.at, 0.0, func() -> void:
		house(o.long, o.deep, o.h, {"seed": 71, "key": "oldbrick", "keys": ["lime", "oldbrick", "oldbrick", "oldbrick"], "rise": 0.8, "eave": 0.5, "stacks": [[1.2, -1.5]], "faces": [
			[["door", -1.0, 0.95, 2.2, Color("#2E8B7A")], ["door", 1.0, 0.95, 2.2, Color("#D9485F")]], [["win", 0.5, 1.1, 1.1, 1.25, GREEN], ["ivy", -2.2, 1.6, 1.0, 1.4, 80]], [["high", 0.0, 2.0, 0.9, 0.5]], [["win", 0.0, 1.1, 1.1, 1.25, GREEN]]]})
		_hood(-1.0, 1.4, 2.66, Color("#5f8a80"))
		_hood(1.0, 1.4, 2.66, Color("#b0707a"))
		at(Vector3(0, 0, float(o.deep) * 0.5), 0.0, func() -> void:
			_lamp_shade(Vector3(0.0, 2.35, 0), 0.0)
			_pots(-1.75, 0.5)
			_pots(1.75, 0.5)))
	trellis(20.0, 21.9, -36.9, -34.6, 2.35)
	at(pt([20.9, 35.6]), 0.0, func() -> void:
		lounger(Vector3(-0.35, 0, 0.0), 0.35)
		prop("stool", Vector3(0.55, 0, 0.3), 0.2, 0.9))
	by([24.5, 32.5], [24.5, 46.5], 1.1, [22, 38], func() -> void: _tap())
	by([24.5, 32.5], [24.5, 46.5], 4.0, [22, 38], func() -> void:      # 墙上画的一扇窗：外头有河、有桥
		bx("wood", -0.95, 0.95, 0.95, 2.05, 0.0, 0.04)
		bx("flat", -0.87, 0.87, 1.03, 1.97, 0.04, 0.045, Color("#a9d2dc"))
		bx("flat", -0.87, 0.87, 1.03, 1.34, 0.045, 0.048, Color("#4f9fb0"))
		rod([Vector3(-0.8, 1.40, 0.05), Vector3(0.0, 1.72, 0.05), Vector3(0.8, 1.40, 0.05)], 0.018, GREEN, 4)
		bx("flat", -0.87, 0.87, 1.36, 1.41, 0.048, 0.052, GREEN)
		bx("wood", -0.02, 0.02, 1.03, 1.97, 0.05, 0.07)
		_climb(Vector3(1.5, 2.1, 0.08), 0.8, 0.6, 60)
		_climb(Vector3(-0.2, 2.62, -0.02), 2.2, 0.22, 70))
	small(func() -> void:
		prop("cat_sit", pt([23.7, 36.9]), -0.6)
		prop("watering_can", pt([22.4, 36.9]), 0.5, 1.0)
		at(pt([24.15, 34.4]), -PI * 0.5, func() -> void: _pots(0.0, 1.5)))
	tree(pt([20.2, 33.0]), 1.9, 4.6, 1.5, "huai", 0.5)


# ---------------------------------------------------------------- 路面、杆子

func _curb(list: Array, half: float) -> void:
	for e: Array in list:
		var a := pt(e[0])
		var c := pt(e[1])
		at(a, atan2(-(c - a).z, (c - a).x), func() -> void:
			var run := a.distance_to(c)
			for s: float in [-half, half]:
				var x := 0.4
				while x < run - 0.6:
					bx("stone", x, x + 0.92, 0.0, 0.022, s - 0.10, s + 0.10)
					x += 0.98)


func _road_patch(q: Array, yaw: float, w: float, d: float) -> void:
	at(pt(q), yaw, func() -> void:
		bx("flat", -w * 0.5 - 0.05, w * 0.5 + 0.05, 0.0, 0.012, -d * 0.5 - 0.05, d * 0.5 + 0.05, Color("#4a464e"))
		bx("tarmac", -w * 0.5, w * 0.5, 0.0, 0.016, -d * 0.5, d * 0.5, Color(0.86, 0.85, 0.88)))


func _manhole(q: Array) -> void:
	at(pt(q), 0.0, func() -> void:
		cyl("c", Vector3.ZERO, 0.38, 0.38, 0.016, 20, Color("#8d8890"))
		cyl("c", Vector3(0, 0.004, 0), 0.32, 0.32, 0.016, 20, Color("#57535a"))
		for i in range(-2, 3):
			var hf := 0.26 - absi(i) * 0.036
			bx("flat", -hf, hf, 0.02, 0.026, i * 0.095 - 0.012, i * 0.095 + 0.012, Color("#8a858c")))


## 一溜杆子：电线、路灯。spots 每根在哪，lit 灯往哪边挑（度）
func _poles(spots: Array, aim: Array, lit: Array) -> void:
	for i in spots.size():
		var p := pt(spots[i])
		pylon(p, 7.6, deg_to_rad(float(aim[i]) + 90.0))
		solid(p.x - 0.16, p.x + 0.16, p.z - 0.16, p.z + 0.16, 7.0)
		street_light(p, deg_to_rad(float(lit[i])), 5.0)
	for i in spots.size() - 1:
		wires(pt(spots[i], 7.14), pt(spots[i + 1], 7.14), 4, 0.5)


func _school_road() -> void:
	_curb([[[25.0, 54.3], [45.0, 57.5]], [[45.0, 57.5], [64.0, 56.5]]], 2.86)
	_road_patch([31.5, 55.6], 0.16, 2.2, 1.4)
	_road_patch([52.5, 57.4], -0.05, 2.8, 1.3)
	_manhole([40.2, 56.4])
	_manhole([58.6, 57.0])
	_poles([[24.0, 52.0], [43.9, 59.8], [63.6, 58.9]], [9.0, 0.0, -3.0], [180.0, 0.0, 0.0])
	_bunting(pt([36.1, 59.0], 3.5), pt([37.6, 53.3], 3.0), 0.3)
	_bunting(pt([30.6, 58.1], 3.5), pt([35.2, 52.9], 3.0), 0.35)
	# 校门前的斑马线
	at(pt([45.0, 57.45]), 0.03, func() -> void:
		for k in 8:
			bx("flat", -1.75 + k * 0.48, -1.49 + k * 0.48, 0.008, 0.014, -2.5, 2.5, Color("#e6e0d0")))
	small(func() -> void:
		at(pt([34.0, 56.1]), 0.16, func() -> void:
			for k in 7:
				_square(Vector3(k * 0.5, 0.0, 0.5 * (k % 2)), 0.24, CHALK))
		for q: Array in [[29.0, 54.6], [48.5, 58.6], [60.5, 55.6]]:
			stain(pt(q), 0.8, 0.45, Color("#66616b"))
		for k in 22:
			var c: Array = [[39.8, 54.9], [52.0, 54.9]][k % 2]
			stain(pt(c) + Vector3(_deco.randf_range(-2.4, 2.4), 0.004, _deco.randf_range(-1.6, 0.4)), 0.055, 0.035, [Color("#a8a050"), Color("#c99a48")][k % 2]))
	# 校门口的糖葫芦、三轮车
	at(pt([48.9, 54.9]), PI, func() -> void:
		prop("tanghulu_pole", Vector3.ZERO, 0.0, 1.0)
		solid(-0.2, 0.2, -0.2, 0.2, 1.6))
	# 学校街东头、家属楼外墙跟前的长凳：接孩子的老奶奶坐着
	at(pt([65.95, 59.14]), 0.05, func() -> void:
		bench(-0.7, 0.7, 0.0, 0.42, Color("#8a5f3e"), 0.12)
		solid(-0.72, 0.72, -0.15, 0.15, 0.45))
	tree(pt([44.3, 62.6]), 3.3, 9.0, 3.0, "huai", 0.9)
	tree(pt([63.4, 62.4]), 3.3, 8.6, 2.6, "huai", 0.7)
