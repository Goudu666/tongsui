extends "res://scripts/town3d/town_compound.gd"
## 第 7 块的东半边（docs/TOWN3D.md）：十字口、邮局、医院和前院、写字楼、夜市。白天是看病寄信的正经路口，天一黑，夜市那一角的灯和烟就都起来了。

const HOSP_GREEN := Color("#5f9a84")
const POST_GREEN := Color("#2f7a5b")
const TOWER_BLUE := Color("#4c7fa8")

static func in_cross(w: Dictionary) -> bool:
	return Rect2(66.0, -58.5, 33.5, 29.0).has_point(_mid(w))


func cross() -> void:
	Mouth._mats(self)      # 灯箱要自己亮又不能亮成一片白，借地铁口那样料
	_hospital()
	_hosp_yard()
	_post_office()
	_office_tower()
	_night_market()
	_cross_road()
	_cross_walls()


# ---------------------------------------------------------------- 医院

const HOSP_F := 7.25

## 四层的门诊楼：米白的墙、一道道绿腰线，当中往前凸，顶上一个红十字；平顶门廊宽得能停救护车
func _hospital() -> void:
	var o := lot_of("医院")
	var l: float = o.long
	var h: float = o.h
	at(o.at, PI, func() -> void:      # 这里头 +Z 朝北，冲着街；X 反着：本地 x = 82 - 平面图 x
		side(l, HOSP_F * 2.0, 0, func(w: float) -> void:
			var it: Array = [["gap", -3.3, 0.0, 6.6, 3.1], ["pipe", -4.2], ["pipe", 4.2], ["ivy", 11.0, 2.4, 0.9, 2.4, 110]]
			it += _hosp_holes()
			face(w, h, "ivory", it, true, false)
			_hosp_windows(0)
			_hosp_bands(w, h)
			# 当中凸出来的一跨
			for s: float in [-1.0, 1.0]:
				bx("palestone", s * 3.75 - 0.35, s * 3.75 + 0.35, 0.0, h + 1.3, 0.0, 0.42)
			bx("ivory", -4.1, 4.1, h, h + 1.3, -0.3, 0.30)
			bx("stone", -4.25, 4.25, h + 1.3, h + 1.48, -0.34, 0.48)
			_disc("lime", Vector3(0, h + 0.05, 0.36), 0.98, Color.WHITE, 30)
			_disc("enamel", Vector3(0, h + 0.05, 0.33), 1.08, HOSP_GREEN, 30)
			bx("metro_lit", -0.20, 0.20, h - 0.62, h + 0.72, 0.38, 0.42, Color("#e0443a"))
			bx("metro_lit", -0.67, 0.67, h - 0.15, h + 0.25, 0.38, 0.42, Color("#e0443a"))
			halo(Vector3(0, h + 0.05, 0.9), 1.7, Color(1.0, 0.40, 0.34), 0.5))
		at(Vector3(0, 0, HOSP_F), 0.0, _hosp_porch)
		side(l, HOSP_F * 2.0, 2, func(w: float) -> void:
			face(w, h, "ivory", _hosp_holes() + [["pipe", 0.0]], true, false)
			_hosp_windows(3)
			_hosp_bands(w, h))
		for i: int in [1, 3]:
			side(l, HOSP_F * 2.0, i, func(w: float) -> void:
				var it: Array = [["ivy", 5.4 if i == 1 else -5.4, 3.2, 1.5, 3.2, 200]]
				for f in 4:
					it += _sash_holes(-w * 0.5, w * 0.5, 5, 1.1 + f * 3.1, 1.25, 1.55)
				face(w, h, "ivory", it, true, false)
				for f in 4:
					_sash_row(-w * 0.5, w * 0.5, 5, 1.1 + f * 3.1, 1.25, 1.55, Color("#eef0ea"))
				_hosp_bands(w, h))
		var b0 := -l * 0.5 + 0.28
		var b1 := l * 0.5 - 0.28
		bx("cellar", b0, -4.4, 0.0, h, -HOSP_F + 0.3, HOSP_F - 0.31)
		bx("cellar", 4.4, b1, 0.0, h, -HOSP_F + 0.3, HOSP_F - 0.31)
		bx("cellar", -4.4, 4.4, 0.0, h, -HOSP_F + 0.3, HOSP_F - 4.7)
		bx("cellar", -4.4, 4.4, 3.45, h, HOSP_F - 4.7, HOSP_F - 0.31)
		_hosp_roof(l, h))


func _hosp_holes() -> Array:
	var out: Array = []
	for f in 4:
		for k in 8:
			var x := (k - 3.5) * 2.8
			if f == 0 and absf(x) < 4.5:
				continue
			out.append(["gap", x - 0.78, 1.1 + f * 3.1, 1.56, 1.6])
	return out


## 病房的窗：白框、白纱帘，有的窗台上搁着花和网兜水果
func _hosp_windows(shift: int) -> void:
	for f in 4:
		for k in 8:
			var x := (k - 3.5) * 2.8
			if f == 0 and absf(x) < 4.5:
				continue
			var y := 1.1 + f * 3.1
			var i := k * 3 + f * 5 + shift
			_zx_sash(x, y, 1.56, 1.6, Color("#eef0ea"), 2 if i % 4 == 1 else 0)
			weathered("stone", x - 0.88, x + 0.88, y, -0.17, 0.15, 0.03, 0.08)
			bit("ivory", x - 0.90, x + 0.90, y + 1.6, y + 1.76, 0.0, 0.055, SHELF, Color.WHITE, true)
			if i % 3 != 0:
				for s: float in [-1.0, 1.0]:
					bx("flat", x + s * 0.56 - 0.17, x + s * 0.56 + 0.17, y + 0.06, y + 1.5, -0.155, -0.15, Color("#f6f4ea"))
			if i % 6 == 2:
				lathe(Vector3(x - 0.3, y, 0.04), [[0.06, 0.0], [0.08, 0.10], [0.04, 0.20]], Color("#9fc3cc"), 8, "enamel")
				for q in 3:
					ell(Vector3(x - 0.36 + q * 0.07, y + 0.30 + 0.04 * (q % 2), 0.05), Vector3.ONE * 0.055, [Color("#d9485f"), Color("#f0c24a"), Color("#f6f2e6")][q], 6, 4)
			elif i % 6 == 5:
				ell(Vector3(x + 0.35, y + 0.10, 0.05), Vector3(0.10, 0.10, 0.08), Color("#e8a23e"), 7, 5)


func _hosp_bands(w: float, h: float) -> void:
	bx("dado", -w * 0.5, w * 0.5, 0.34, 0.95, 0.0, 0.045)
	for k in 3:
		bx("enamel", -w * 0.5, w * 0.5, 2.95 + k * 3.1, 3.13 + k * 3.1, 0.0, 0.05, HOSP_GREEN)
	bx("stone", -w * 0.5 - 0.15, w * 0.5 + 0.15, h - 0.2, h, 0.0, 0.34)
	Trim.strip(self, "cornice", Vector3(-w * 0.5, h - 0.62, 0.02), Vector3(w * 0.5, h - 0.62, 0.02), 0.42, PLASTER)
	bx("ivory", -w * 0.5, w * 0.5, h, h + 0.75, -0.28, 0.0)
	bx("stone", -w * 0.5 - 0.04, w * 0.5 + 0.04, h + 0.75, h + 0.83, -0.32, 0.05)


## 门廊和门里的挂号大厅
func _hosp_porch() -> void:
	bx("stone", -5.2, 5.2, 0.0, 0.05, 0.0, 1.35)
	bx("concrete", -5.6, 5.6, 3.34, 3.62, 0.0, 2.9)
	bx("enamel", -5.65, 5.65, 3.28, 3.72, 2.9, 2.98, HOSP_GREEN)
	bx("metro_lit", -2.75, 2.75, 3.72, 4.72, 2.58, 2.66, pick({"old": Color("#efe6d2"), "now": Color("#d8352c")}))      # 现在是一整条红灯箱
	bx("enamel", -2.85, 2.85, 4.72, 4.80, 2.54, 2.72, HOSP_GREEN)
	words("河 口 医 院", Vector3(0, 4.20, 2.68), 0.0200, pick({"old": Color("#c9352c"), "now": Color("#fffaf0")}), 120.0).shaded = era != "now"
	for x: float in [-5.0, -3.7, 3.7, 5.0]:
		bx("palestone", x - 0.22, x + 0.22, 0.0, 3.34, 2.36, 2.80)
		bx("stone", x - 0.28, x + 0.28, 0.0, 0.35, 2.30, 2.86)
		solid(x - 0.24, x + 0.24, 2.34, 2.82, 3.3)
	for k in 5:
		bx("lamp", -4.3 + k * 2.0, -3.7 + k * 2.0, 3.30, 3.335, 1.2, 1.6, Color("#f4f6ea"))
	_add_lamp(Vector3(-2.4, 3.0, 1.7), Color(0.94, 0.96, 0.84), 7.5, 1.6, 0.2)
	_add_lamp(Vector3(2.4, 3.0, 1.7), Color(0.94, 0.96, 0.84), 7.5, 1.6, 0.2)
	# 大玻璃门：两边固定，中间两扇推开
	for e: Array in [[-3.3, 3.3, 3.0, 3.1], [-3.3, -3.18, 0.0, 3.1], [3.18, 3.3, 0.0, 3.1], [-3.3, 3.3, 2.28, 2.36], [-1.16, -1.06, 0.0, 3.0], [1.06, 1.16, 0.0, 3.0]]:
		bx("enamel", e[0], e[1], e[2], e[3], -0.20, -0.10, Color("#eef0ea"))
	for s: float in [-1.0, 1.0]:
		bx("enamel", minf(s * 1.1, s * 3.2), maxf(s * 1.1, s * 3.2), 0.0, 0.5, -0.19, -0.11, HOSP_GREEN)
		at(Vector3(s * 1.06, 0, -0.15), -s * 1.9, func() -> void:
			var x0 := minf(0.0, s * 0.98)
			for e: Array in [[x0, x0 + 0.98, 0.05, 0.5], [x0, x0 + 0.98, 2.16, 2.26], [x0, x0 + 0.08, 0.05, 2.26], [x0 + 0.90, x0 + 0.98, 0.05, 2.26]]:
				bx("enamel", e[0], e[1], e[2], e[3], -0.025, 0.025, Color("#eef0ea"))
			bx("shiny", x0 + 0.06, x0 + 0.92, 1.0, 1.06, -0.05, 0.05, STEEL))
	# 大厅
	var bk := -4.5
	bx("hall_low", -4.3, 4.3, 0.0, 1.35, bk - 0.1, bk)
	bx("hall_up", -4.3, 4.3, 1.35, 3.4, bk - 0.1, bk - 0.01)
	for s: float in [-4.35, 4.27]:
		bx("hall_low", s, s + 0.08, 0.0, 1.35, bk, -0.3)
		bx("hall_up", s, s + 0.07, 1.35, 3.4, bk, -0.3)
	bx("hall_up", -4.3, 4.3, 3.38, 3.46, bk, -0.3)
	bx("walk", -4.3, 4.3, 0.0, 0.04, bk, 0.0)
	for k in 3:      # 挂号、收费、取药
		var x := -2.5 + k * 2.5
		bx("lamp", x - 0.62, x + 0.62, 1.1, 2.1, bk, bk + 0.02, Color("#fbf3d8"))
		_head(x, 1.50, bk + 0.03, 0.14, ["bob", "cap", "bob"][k], Color("#f4f6f2"))
		bx("stone", x - 0.75, x + 0.75, 0.98, 1.10, bk, bk + 0.30)
		bx("enamel", x - 0.60, x + 0.60, 2.25, 2.62, bk + 0.01, bk + 0.05, HOSP_GREEN)
		words(["挂 号", "收 费", "取 药"][k], Vector3(x, 2.44, bk + 0.06), 0.0078, Color("#f8f6ea"), 46.0)
	for s: float in [-1.0, 1.0]:
		bench_at(Vector3(s * 3.1, 0.04, -2.1), PI * 0.5, 1.7, 0.44, Color("#d9c9a0"))
	_clock_face(Vector3(0, 3.02, bk + 0.03), 0.22, 9.0, 40.0)
	_add_lamp(Vector3(0, 2.9, -2.4), Color(0.96, 0.97, 0.86), 7.0, 1.7, 0.7)
	# 门边：轮椅一排（平面图 x 88.5，本地 -6.5），输液架靠着
	for k in 3:
		prop("wheelchair", Vector3(-6.0 - k * 0.85, 0.0, 0.62), 0.15, 1.0)
	solid(-8.3, -5.6, 0.05, 1.05, 1.0)
	prop("iv_stand", Vector3(-8.7, 0, 0.45), 0.0)
	bx("enamel", -7.6, -6.2, 2.0, 2.4, 0.03, 0.07, Color("#2f5f9e"))
	words("轮椅借用处", Vector3(-6.9, 2.2, 0.08), 0.0052, Color("#f4f6f2"), 30.0)
	# 另一头：健康宣传栏
	at(Vector3(7.4, 0.9, 0.06), 0.0, func() -> void:
		prop("health_posters", Vector3.ZERO, 0.0, 1.35))
	# 急诊的红灯箱
	rod([Vector3(5.65, 2.62, 1.4), Vector3(6.5, 2.62, 1.4)], 0.025, IRON, 4)
	for s: float in [0.0, PI]:
		at(Vector3(6.35, 2.3, 1.4), s, func() -> void:
			bx("metro_lit", -0.5, 0.5, -0.22, 0.22, 0.0, 0.07, Color("#d8352c"))
			words("急 诊", Vector3(0, 0, 0.08), 0.0074, Color("#fff3d0"), 46.0).shaded = false)
	halo(Vector3(6.35, 2.3, 1.7), 0.8, Color(1.0, 0.34, 0.28), 0.7)


func _hosp_roof(l: float, h: float) -> void:
	bx("felt", -l * 0.5 + 0.2, l * 0.5 - 0.2, h - 0.03, h + 0.05, -HOSP_F + 0.2, HOSP_F - 0.2)
	bx("concrete", -8.2, -4.6, h, h + 2.5, -3.0, 1.0)
	at(Vector3(6.6, h, 1.4), 0.0, func() -> void:      # 楼顶晒着的床单：一排白的
		for x: float in [-2.6, 2.6]:
			rod([Vector3(x, 0, 0), Vector3(x, 2.3, 0)], 0.03, IRON, 4)
		clothesline(Vector3(-2.6, 2.2, 0), Vector3(2.6, 2.2, 0), [[0.9, 1.4, 1.3, Color("#f8f6ee"), 0], [2.6, 1.4, 1.35, Color("#f2f4f0"), 0], [4.3, 1.4, 1.3, Color("#f8f6ee"), 0]], 0.06))
	cyl("iron", Vector3(-10.0, h, 3.0), 0.9, 0.9, 1.5, 14, Color("#8fa39c"))


# ---------------------------------------------------------------- 医院前院

func _hosp_yard() -> void:
	slab("walk", PackedVector2Array([Vector2(70.1, 48.7), Vector2(97.9, 48.7), Vector2(97.9, 57.4), Vector2(70.1, 57.4)]), 0.010)
	# 两块花坛，矮冬青围着
	_hosp_bed([75.6, -50.4, 8.0, 1.9])
	# 东边那块占的是二号线地铁口的地方：通车以前是花坛
	era_only(["old", "mil"], func() -> void:
		_hosp_bed([94.1, -52.5, 6.6, 3.6])
		_cedar(pt([94.1, -52.5], 0.2), 5.8)
		at(pt([94.1, -52.5]), 0.0, func() -> void: solid(-1.4, 1.4, -0.95, 0.95, 5.5)))
	era_only(["now"], func() -> void:
		Mouth.build(self, pt([91.0, -52.5]), -PI * 0.5, {"名": "医院", "字": "D", "色": "#0FA594", "深": 6.6}))
	_cedar(pt([75.6, -50.4], 0.2), 5.4)
	at(pt([75.6, -50.4]), 0.0, func() -> void: solid(-1.4, 1.4, -0.95, 0.95, 5.5))      # 树裙宽，镜头别钻进去
	# 长椅朝北
	for x: float in [75.5, 72.2]:
		at(pt([x, -55.15]), PI, func() -> void:
			_bench_long(Vector3.ZERO, 2.0)
			bx("wood", -1.0, 1.0, 0.62, 0.92, -0.22, -0.17)
			for s: float in [-0.75, 0.75]:
				rod([Vector3(s, 0.4, -0.16), Vector3(s, 0.95, -0.21)], 0.022, IRON, 4))
	tree(pt([73.8, -56.3]), 3.6, 8.2, 2.3, "huai", 0.8)
	tree(pt([95.9, -55.6]), 3.6, 8.6, 2.2, "huai", 0.8)
	_pearl_lamp(pt([78.4, -52.4]))
	_pearl_lamp(pt([87.9, -50.4]))
	at(pt([92.3, -56.2]), PI, _ambulance)
	prop("wheelchair", pt([86.4, -54.2]), -PI * 0.5, 1.0)


## 一块花坛，矮冬青围着。q：[x, y, 宽, 深]（平面图坐标）
func _hosp_bed(q: Array) -> void:
	at(pt([q[0], q[1]]), 0.0, func() -> void:
		var w: float = q[2]
		var d: float = q[3]
		bx("stone", -w * 0.5, w * 0.5, 0.0, 0.22, -d * 0.5, d * 0.5)
		bx("earth", -w * 0.5 + 0.12, w * 0.5 - 0.12, 0.2, 0.25, -d * 0.5 + 0.12, d * 0.5 - 0.12)
		for s: float in [-1.0, 1.0]:
			bx("bank_grass", -w * 0.5 + 0.15, w * 0.5 - 0.15, 0.2, 0.62, s * (d * 0.5 - 0.30) - 0.16, s * (d * 0.5 - 0.30) + 0.16)
			bx("bank_grass", s * (w * 0.5 - 0.30) - 0.16, s * (w * 0.5 - 0.30) + 0.16, 0.2, 0.62, -d * 0.5 + 0.15, d * 0.5 - 0.15)
		_da_flowers(Vector3(-w * 0.22, 0.24, 0.0), w * 0.42, d * 0.3, 9)
		_da_flowers(Vector3(w * 0.22, 0.24, 0.0), w * 0.42, d * 0.3, 9)
		solid(-w * 0.5, w * 0.5, -d * 0.5, d * 0.5, 0.65))


## 救护车：白面包车一道红，顶上一只蓝灯。长 4.4 米，头朝 +X
func _ambulance() -> void:
	var x := 2.2
	var w := Color("#f6f4ec")
	bx("enamel", -x, x, 0.34, 1.10, -0.88, 0.88, w)
	bx("enamel", -x + 0.04, x - 0.55, 1.10, 1.98, -0.84, 0.84, w)
	prism([Vector2(x - 0.56, 1.10), Vector2(x - 0.02, 1.10), Vector2(x - 0.42, 1.98), Vector2(x - 0.56, 1.98)], -0.84, 0.84, w, Transform3D.IDENTITY, "enamel")
	quad("glass", Vector3(x - 0.06, 1.16, 0.74), Vector3(x - 0.06, 1.16, -0.74), Vector3(x - 0.38, 1.88, -0.74), Vector3(x - 0.38, 1.88, 0.74), Vector3(0.9, 0.4, 0), Color(0.4, 0.5, 0.95))
	for s: float in [-1.0, 1.0]:
		var z := s * 0.88
		bx("flat", -x, x, 0.72, 0.90, minf(z, z + s * 0.012), maxf(z, z + s * 0.012), Color("#d8352c"))
		for q: Array in [[0.55, 1.45], [-0.45, 0.45], [-1.95, -0.60]]:
			bx("glass", q[0], q[1], 1.24, 1.80, minf(s * 0.84, s * 0.855), maxf(s * 0.84, s * 0.855), Color(0.3, 0.6, 0.9))
		at(Vector3(-1.0, 1.0, z + s * 0.02), 0.0 if s > 0.0 else PI, func() -> void:
			bx("flat", -0.07, 0.07, -0.20, 0.20, 0.0, 0.015, Color("#d8352c"))
			bx("flat", -0.20, 0.20, -0.07, 0.07, 0.0, 0.016, Color("#d8352c"))
			words("救 护", Vector3(1.0 * s, 0.0, 0.02), 0.0052, Color("#d8352c"), 30.0))
		for u: float in [-1.35, 1.35]:
			at(Vector3(u, 0.32, s * 0.80), 0.0 if s > 0.0 else PI, func() -> void:
				prism(arc(0, 0, 0.32, 0.32, 14, 0.0, TAU - 0.4), -0.08, 0.09, Color("#26252a"))
				prism(arc(0, 0, 0.16, 0.16, 12, 0.0, TAU - 0.4), 0.09, 0.11, Color("#b9bfc2")))
		ell(Vector3(x + 0.01, 0.78, s * 0.60), Vector3(0.05, 0.12, 0.12), Color("#fff2cf"), 9, 6, "lamp")
	bx("c", x - 0.02, x + 0.10, 0.36, 0.50, -0.86, 0.86, Color("#8f9698"))
	cyl("c", Vector3(0.9, 1.98, 0), 0.20, 0.20, 0.05, 12, Color("#8f9698"))
	lathe(Vector3(0.9, 2.03, 0), [[0.15, 0.0], [0.15, 0.14], [0.0, 0.20]], Color("#4c9ae0"), 12, "lamp")
	solid(-x, x, -0.9, 0.9, 2.1)


# ---------------------------------------------------------------- 邮局

## 三层的老邮电局：绿窗框、米黄墙，顶上四个大字；底下一层顶到街墙，柜台的窗开着
func _post_office() -> void:
	var o := lot_of("邮局")
	var l: float = o.long
	var d: float = o.deep
	var h: float = o.h
	at(o.at, 0.0, func() -> void:
		for i in 4:
			side(l, d, i, func(w: float) -> void:
				var n := int(w / 2.6)
				var it: Array = [["pipe", w * 0.5 - 0.35]]
				if i == 0:
					it.append(["gap", -w * 0.5 + 0.3, 0.0, w - 0.6, 3.3])
				else:
					it += _sash_holes(-w * 0.5, w * 0.5, n, 1.1, 1.3, 1.7)
				for f in 2:
					it += _sash_holes(-w * 0.5, w * 0.5, n, 4.1 + f * 2.75, 1.3, 1.6)
				face(w, h, "ivory", it, i != 0, false)
				if i != 0:
					_sash_row(-w * 0.5, w * 0.5, n, 1.1, 1.3, 1.7, POST_GREEN)
				for f in 2:
					_sash_row(-w * 0.5, w * 0.5, n, 4.1 + f * 2.75, 1.3, 1.6, POST_GREEN)
				bx("enamel", -w * 0.5, w * 0.5, 3.35, 3.62, 0.0, 0.07, POST_GREEN)
				bx("stone", -w * 0.5 - 0.12, w * 0.5 + 0.12, h - 0.25, h, 0.0, 0.34)
				bx("ivory", -w * 0.5, w * 0.5, h, h + 0.8, -0.28, 0.0)
				bx("stone", -w * 0.5 - 0.04, w * 0.5 + 0.04, h + 0.8, h + 0.9, -0.32, 0.06)
				for k in n + 1:      # 窗当中的壁柱
					var x := clampf(lerpf(-w * 0.5, w * 0.5, float(k) / n), -w * 0.5 + 0.2, w * 0.5 - 0.2)
					bx("ivory", x - 0.18, x + 0.18, 3.62, h - 0.25, 0.0, 0.12)
				# 朝街口的两面立着大字
				if i == 1 or i == 2:
					var t := "河口邮电局"
					for k in 5:
						words(t[k], Vector3((k - 2) * minf(1.7, w / 5.6), h + 1.55, 0.05), 0.0165, POST_GREEN, 130.0)
					rod([Vector3(-w * 0.42, h + 0.92, 0.0), Vector3(w * 0.42, h + 0.92, 0.0)], 0.03, IRON, 4))
		bx("cellar", -l * 0.5 + 0.28, l * 0.5 - 0.28, 3.45, h, -d * 0.5 + 0.28, d * 0.5 - 0.3)
		bx("cellar", -l * 0.5 + 0.28, l * 0.5 - 0.28, 0.0, 3.45, -d * 0.5 + 0.28, d * 0.5 - 3.4)
		bx("felt", -l * 0.5 + 0.2, l * 0.5 - 0.2, h - 0.03, h + 0.05, -d * 0.5 + 0.2, d * 0.5 - 0.2)
		at(Vector3(0, 0, d * 0.5 + 0.84), 0.0, _post_counter)
		# 楼顶：发报的铁架子
		at(Vector3(1.0, h, -2.0), 0.0, func() -> void:
			for s: Array in [[-0.9, -0.9], [0.9, -0.9], [0.9, 0.9], [-0.9, 0.9]]:
				rod([Vector3(s[0], 0, s[1]), Vector3(float(s[0]) * 0.12, 8.0, float(s[1]) * 0.12)], 0.05, Color("#c9473c"), 4)
			for k in 6:
				var t := 0.9 * (1.0 - k / 6.0 * 0.88)
				var y := k * 1.33
				for s: Array in [[-1, -1, 1, -1], [1, -1, 1, 1], [1, 1, -1, 1], [-1, 1, -1, -1]]:
					rod([Vector3(s[0] * t, y, s[1] * t), Vector3(s[2] * t, y, s[3] * t)], 0.022, Color("#f4eee1") if k % 2 else Color("#c9473c"), 4)
			rod([Vector3(0, 8.0, 0), Vector3(0, 10.2, 0)], 0.03, IRON, 4)
			ell(Vector3(0, 10.25, 0), Vector3.ONE * 0.10, Color("#ff5a4a"), 8, 6, "lamp")))


## 临街的柜台：一长条窗，三个窗口，里头的人、信架子、磅秤都看得见；外头一只大绿邮筒
func _post_counter() -> void:
	# 立面：z = 0 就是街墙的墙皮
	var x0 := -4.75
	var x1 := 4.75
	wall("lime", x0, x1, 0.0, 3.5, 0.0, 0.26, [Rect2(-2.05, 1.02, 4.3, 1.6), Rect2(-4.2, -0.1, 1.3, 2.6)])
	bx("enamel", x0, -4.25, 0.0, 0.98, 0.0, 0.04, POST_GREEN)
	bx("enamel", -2.85, x1, 0.0, 0.98, 0.0, 0.04, POST_GREEN)
	bx("concrete", x0 - 0.15, x1 + 0.15, 3.42, 3.62, -0.9, 0.75)
	bx("enamel", x0 - 0.15, x1 + 0.15, 3.36, 3.68, 0.75, 0.81, POST_GREEN)
	bx(panel(), -2.0, 2.2, 2.78, 3.28, 0.02, 0.08, POST_GREEN)
	words("河 口 邮 局", Vector3(0.1, 3.03, 0.09), 0.0120, Color("#ffe9a8"), 70.0)
	for s: float in [x0 + 0.13, x1 - 0.13]:      # 两头和老楼接上
		bx("lime", s - 0.13, s + 0.13, 0.0, 3.45, -0.85, -0.24)
	# 柜台窗
	bx("stone", -2.2, 2.4, 0.92, 1.04, -0.35, 0.34)
	for e: Array in [[-2.05, 2.25, 2.54, 2.62], [-2.05, -1.97, 1.04, 2.62], [2.17, 2.25, 1.04, 2.62], [-0.66, -0.58, 1.04, 2.62], [0.78, 0.86, 1.04, 2.62]]:
		bx("enamel", e[0], e[1], e[2], e[3], -0.16, -0.06, POST_GREEN)
	for k in 3:
		var x := -1.30 + k * 1.42
		bx("enamel", x - 0.45, x + 0.45, 2.24, 2.50, -0.06, -0.03, Color("#f8f4e8"))
		words(["信件", "包裹", "汇款"][k], Vector3(x, 2.37, -0.02), 0.0050, POST_GREEN, 26.0)
		_head(x + 0.12, 1.50, -1.6, 0.20, ["bob", "cap", "braids"][k], POST_GREEN)
	# 里头
	var bk := -3.6
	bx("hall_up", -4.4, 4.4, 1.3, 3.4, bk, bk + 0.05)
	bx("hall_low", -4.4, 4.4, 0.0, 1.3, bk, bk + 0.07)
	bx("hall_up", -4.4, 4.4, 3.36, 3.42, bk, -0.26)
	bx("concrete", -4.4, 4.4, 0.0, 0.04, bk, 0.1)
	for i in 9:      # 分信的格子
		for j in 4:
			var x := -1.9 + i * 0.46
			var y := 1.35 + j * 0.36
			bx("wood", x - 0.22, x + 0.22, y - 0.17, y - 0.15, bk + 0.05, bk + 0.34)
			bx("wood", x - 0.23, x - 0.21, y - 0.16, y + 0.20, bk + 0.05, bk + 0.34)
			if (i + j * 2) % 3 != 0:
				bx("flat", x - 0.15, x + 0.15, y - 0.15, y + 0.06 + 0.03 * (i % 3), bk + 0.20, bk + 0.28, [Color("#f4eee1"), Color("#e8c07a"), Color("#a9d2dc")][(i + j) % 3])
	_add_lamp(Vector3(0.1, 2.9, -1.4), Color(1.0, 0.86, 0.60), 6.5, 1.7, 0.6)
	bx("lamp", -1.4, 1.6, 3.28, 3.34, -1.6, -1.3, Color("#fff6dc"))
	# 门口：敞着的绿门，门里一张填单子的高桌
	for e: Array in [[-4.2, -2.9, 2.42, 2.5], [-4.2, -4.12, 0.0, 2.5], [-2.98, -2.9, 0.0, 2.5]]:
		bx("enamel", e[0], e[1], e[2], e[3], -0.20, -0.06, POST_GREEN)
	at(Vector3(-4.12, 0, -0.2), 1.2, func() -> void:
		bx("enamel", 0.0, 1.1, 0.05, 2.4, -0.03, 0.03, POST_GREEN)
		bx("glass", 0.15, 0.95, 1.1, 2.2, 0.03, 0.035, Color(0.5, 0.4, 0.9)))
	bx("wood", -3.95, -3.15, 1.0, 1.06, -2.6, -2.1)
	bx("wood", -3.9, -3.2, 0.0, 1.0, -2.55, -2.5)
	# 窗台上的零碎：浆糊、毛笔、一摞明信片、磅秤
	small(func() -> void:
		lathe(Vector3(-1.9, 1.04, 0.14), [[0.05, 0.0], [0.05, 0.10], [0.06, 0.11]], Color("#f4eee1"), 9, "enamel")
		rod([Vector3(-1.9, 1.10, 0.14), Vector3(-1.84, 1.30, 0.14)], 0.008, WOOD_L, 4)
		for k in 4:
			r(Vector3(0.05, 1.05 + k * 0.008, 0.12), Vector3(0.24, 0.007, 0.16), 0.1 * k, 0.0, 0.0, [Color("#f4eee1"), Color("#e9a0a8"), Color("#a9d2dc"), Color("#f0c65a")][k], "flat")
		bx("enamel", 1.45, 1.80, 1.04, 1.12, -0.05, 0.24, POST_GREEN)
		cyl("enamel", Vector3(1.62, 1.12, 0.10), 0.13, 0.15, 0.03, 12, Color("#d9dde0")))
	# 墙上：邮票大样、投信口
	for k in 2:
		at(Vector3(2.95 + k * 0.82, 1.72, 0.03), 0.0, func() -> void:
			bx("flat", -0.34, 0.34, -0.42, 0.42, 0.0, 0.01, Color("#f8f4e8"))
			bx("flat", -0.29, 0.29, -0.37, 0.37, 0.01, 0.014, [Color("#d9626f"), Color("#4f9a90")][k])
			if k == 0:
				_disc("flat", Vector3(0, 0.05, 0.016), 0.18, Color("#f6e6b8"), 14)
			else:
				prism([Vector2(-0.2, -0.1), Vector2(0.2, -0.1), Vector2(0.0, 0.24)], 0.014, 0.017, Color("#f6e6b8"), Transform3D.IDENTITY, "flat")
			words("8 分", Vector3(0.15, -0.28, 0.02), 0.0032, Color("#f8f4e8"), 14.0))
	at(Vector3(2.55, 0, 0.1), 0.0, func() -> void: _mailbox(0.0))
	# 邮递员的绿车，后座两只帆布口袋
	at(Vector3(3.75, 0, 0.55), 0.10, func() -> void:
		_bike_plain(Vector3.ZERO, 0.0, POST_GREEN, false)
		for s: float in [-1.0, 1.0]:
			bx("c", -0.86, -0.30, 0.36, 0.74, minf(s * 0.08, s * 0.25), maxf(s * 0.08, s * 0.25), POST_GREEN.darkened(0.1))
			at(Vector3(-0.58, 0.56, s * 0.255), 0.0 if s > 0.0 else PI, func() -> void: words("邮政", Vector3(0, 0, 0.005), 0.0036, Color("#ffe9a8"), 16.0))
		bx("flat", -0.72, -0.44, 0.74, 0.86, -0.12, 0.12, Color("#f4eee1"))
		solid(-0.95, 0.95, -0.28, 0.28, 1.0))


# ---------------------------------------------------------------- 写字楼

## 六层的玻璃楼，这条街上最新的一栋：蓝玻璃、白框子，底下一扇转门，门前两尊石球
func _office_tower() -> void:
	var o := lot_of("写字楼")
	var l: float = o.long
	var d: float = o.deep
	var h: float = o.h
	at(o.at, 0.0, func() -> void:
		for i in 4:
			side(l, d, i, func(w: float) -> void:
				var lo := 4.0 if i == 0 else 0.0
				bx("far_wall" if false else "ivory", -w * 0.5, -w * 0.5 + 0.9, 0.0, h, -0.3, 0.06)
				bx("ivory", w * 0.5 - 0.9, w * 0.5, 0.0, h, -0.3, 0.06)
				bx("glass_far", -w * 0.5 + 0.9, w * 0.5 - 0.9, lo, h, -0.10, -0.06, Color(0.5, 0.5, 0.55))
				var n := maxi(1, int((w - 1.8) / 1.25))
				for k in n + 1:
					var x := lerpf(-w * 0.5 + 0.9, w * 0.5 - 0.9, float(k) / n)
					bx("enamel", x - 0.045, x + 0.045, lo, h, -0.06, 0.04, Color("#e9eef0"))
				for f in 6:
					var y := 4.0 + f * 2.45
					if y < lo - 0.1:
						continue
					bx("enamel", -w * 0.5 + 0.9, w * 0.5 - 0.9, y, y + 0.62, -0.06, 0.02, TOWER_BLUE)
					for k in n:      # 亮着灯加班的几格
						if (k * 7 + f * 5 + i * 3) % 9 in [1, 4]:
							var a := lerpf(-w * 0.5 + 0.9, w * 0.5 - 0.9, float(k) / n)
							bx("glass", a + 0.05, a + (w - 1.8) / n - 0.05, y + 0.64, y + 2.43, -0.058, -0.05, Color(0.5, 0.6, 0.95))
				bx("ivory", -w * 0.5 - 0.1, w * 0.5 + 0.1, h, h + 0.9, -0.3, 0.16)
				bx("stone", -w * 0.5 - 0.15, w * 0.5 + 0.15, h + 0.9, h + 1.0, -0.35, 0.22))
		bx("cellar", -l * 0.5 + 0.28, l * 0.5 - 0.28, 4.0, h, -d * 0.5 + 0.28, d * 0.5 - 0.3)
		bx("cellar", -l * 0.5 + 0.28, l * 0.5 - 0.28, 0.0, 4.0, -d * 0.5 + 0.28, d * 0.5 - 3.3)
		bx("felt", -l * 0.5 + 0.2, l * 0.5 - 0.2, h - 0.03, h + 0.05, -d * 0.5 + 0.2, d * 0.5 - 0.2)
		at(Vector3(0, 0, d * 0.5), 0.0, _tower_lobby)
		# 楼顶的灯箱字，两面
		for s: float in [0.0, PI]:
			at(Vector3(0, h + 1.0, 0), s, func() -> void:
				for k in 4:
					var x := -4.2 + k * 2.8
					bx("metro_lit", x - 0.98, x + 0.98, 0.35, 2.25, d * 0.5 - 0.7, d * 0.5 - 0.55, Color("#d8433a"))
					words("河口大厦"[k], Vector3(x, 1.30, d * 0.5 - 0.53), 0.0260, Color("#fff3d0"), 170.0).shaded = false
				rod([Vector3(-5.6, 0.25, d * 0.5 - 0.6), Vector3(5.6, 0.25, d * 0.5 - 0.6)], 0.05, IRON, 4)
				halo(Vector3(0, 1.3, d * 0.5 - 0.1), 3.2, Color(1.0, 0.42, 0.32), 0.35)))


func _tower_lobby() -> void:
	var w := 14.5
	# 石头门框、雨篷
	for s: float in [-1.0, 1.0]:
		bx("palestone", minf(s * 6.35, s * 7.25), maxf(s * 6.35, s * 7.25), 0.0, 4.0, -0.3, 0.14)
	bx("palestone", -7.25, 7.25, 3.45, 4.1, -0.3, 0.16)
	bx("enamel", -3.0, 2.5, 3.0, 3.16, 0.0, 1.5, Color("#c9ced0"))
	for x: float in [-2.7, 2.2]:
		rod([Vector3(x, 3.9, 0.16), Vector3(x, 3.16, 1.35)], 0.02, STEEL, 4)
	words("河 口 大 厦", Vector3(4.4, 3.76, 0.18), 0.0088, GOLD.darkened(0.25), 50.0)
	# 落地玻璃：竖着的白框
	for k in 9:
		var x := -6.35 + k * 1.5875
		if x > -2.2 and x < 1.7:
			continue
		bx("enamel", x - 0.05, x + 0.05, 0.0, 3.45, -0.16, -0.06, Color("#e9eef0"))
	for q: Array in [[-6.35, -1.75], [1.25, 6.35]]:
		bx("enamel", q[0], q[1], 0.0, 0.16, -0.18, 0.0, Color("#c9ced0"))
		bx("enamel", q[0], q[1], 2.5, 2.56, -0.16, -0.08, Color("#e9eef0"))
		quad("shiny", Vector3(float(q[0]) + 0.6, 0.3, -0.10), Vector3(float(q[0]) + 0.9, 0.3, -0.10), Vector3(float(q[0]) + 1.7, 2.4, -0.10), Vector3(float(q[0]) + 1.4, 2.4, -0.10), Vector3.BACK, Color("#dfeeee"))
	# 转门：一个圆筒，里头四扇
	at(Vector3(-0.25, 0, -0.35), 0.0, func() -> void:
		cyl("enamel", Vector3(0, 2.5, 0), 1.45, 1.45, 0.5, 26, Color("#c9ced0"))
		cyl("stone", Vector3.ZERO, 1.45, 1.45, 0.04, 26)
		for s: float in [0.0, PI]:
			for k in 6:
				var a := s - 0.62 + k * 0.248
				bx("enamel", cos(a) * 1.42 - 0.025, cos(a) * 1.42 + 0.025, 0.04, 2.5, sin(a) * 1.42 - 0.025, sin(a) * 1.42 + 0.025, Color("#e9eef0"))
		for k in 4:
			at(Vector3.ZERO, k * PI * 0.5 + 0.45, func() -> void:
				for e: Array in [[0.05, 1.32, 0.08, 0.20], [0.05, 1.32, 2.38, 2.48], [1.26, 1.32, 0.08, 2.48], [0.05, 1.32, 1.0, 1.06]]:
					bx("enamel", e[0], e[1], e[2], e[3], -0.02, 0.02, Color("#d9dde0"))
				quad("shiny", Vector3(0.3, 0.3, 0.021), Vector3(0.5, 0.3, 0.021), Vector3(0.95, 2.2, 0.021), Vector3(0.75, 2.2, 0.021), Vector3.BACK, Color("#dfeeee")))
		rod([Vector3(0, 0.04, 0), Vector3(0, 2.5, 0)], 0.05, STEEL, 8)
		solid(-1.3, 1.3, -1.2, 1.1, 3.0))
	# 大堂：大理石地、前台、一盆绿、三部电梯
	var bk := -3.05
	bx("palestone", -6.9, 6.9, 0.0, 3.5, bk - 0.1, bk)
	bx("lime", -6.9, 6.9, 3.42, 3.5, bk, -0.3)
	bx("walk", -6.9, 6.9, 0.0, 0.04, bk, 0.0)
	for k in 3:
		var x := 2.6 + k * 1.5
		bx("enamel", x - 0.55, x + 0.55, 0.04, 2.3, bk, bk + 0.03, Color("#b9bfc2"))
		bx("c", x - 0.01, x + 0.01, 0.04, 2.3, bk + 0.03, bk + 0.035, Color("#6a6f74"))
		bx("lamp", x - 0.16, x + 0.16, 2.45, 2.62, bk, bk + 0.02, Color("#ffb060"))
	at(Vector3(-4.4, 0.04, bk + 1.0), 0.0, func() -> void:
		bx("wood", -1.3, 1.3, 0.0, 1.05, -0.25, 0.25)
		bx("stone", -1.4, 1.4, 1.05, 1.12, -0.32, 0.32)
		_head(0.0, 1.45, -0.3, 0.17, "bob", Color("#3a4a66")))
	words("欢 迎 光 临", Vector3(-4.4, 2.5, bk + 0.02), 0.0100, GOLD.darkened(0.2), 40.0)
	prop("monstera", Vector3(-6.1, 0.04, -0.9), 0.3, 0.9)
	_add_lamp(Vector3(-3.5, 3.0, -1.2), Color(1.0, 0.92, 0.74), 7.5, 1.8, 0.6)
	_add_lamp(Vector3(3.8, 3.0, -1.2), Color(1.0, 0.92, 0.74), 7.5, 1.8, 0.6)
	for k in 6:
		_disc("lamp", Vector3(-5.5 + k * 2.2, 3.415, -1.6), 0.01, Color("#fff6dc"), 8)
		bx("lamp", -5.7 + k * 2.2, -5.3 + k * 2.2, 3.40, 3.42, -1.8, -1.4, Color("#fff6dc"))
	# 门前：石球、长条花池
	for x: float in [-3.6, 3.1]:
		bx("stone", x - 0.42, x + 0.42, 0.0, 0.34, 1.9, 2.74)
		ell(Vector3(x, 0.72, 2.32), Vector3.ONE * 0.42, Color("#c9c2b2"), 18, 12)
		solid(x - 0.45, x + 0.45, 1.87, 2.77, 1.1)
	for q: Array in [[-5.4, 2.4], [5.2, 2.6]]:
		var x: float = q[0]
		var ww: float = q[1]
		bx("palestone", x - ww * 0.5, x + ww * 0.5, 0.0, 0.45, 0.6, 1.3)
		_da_flowers(Vector3(x, 0.43, 0.95), ww - 0.3, 0.3, 9)
		solid(x - ww * 0.5, x + ww * 0.5, 0.6, 1.3, 0.5)


# ---------------------------------------------------------------- 夜市

## 夜市：一排四档，彩布棚底下亮着灯箱；烤串的烟、炒面的锅气，院里几张折叠桌，头顶拉满灯泡
func _night_market() -> void:
	var o := lot_of("夜市排档")
	var l: float = o.long
	var d: float = o.deep
	var h: float = o.h
	at(o.at, 0.0, func() -> void:
		for i: int in [1, 2, 3]:
			side(l, d, i, func(w: float) -> void:
				face(w, h, "redbrick", [["pipe", w * 0.5 - 0.4], ["ivy", -w * 0.3, 2.4, 1.0, 2.4, 110]] + _sash_holes(-w * 0.5, w * 0.5, int(w / 3.0), 3.6, 1.2, 1.3), true, false)
				_sash_row(-w * 0.5, w * 0.5, int(w / 3.0), 3.6, 1.2, 1.3, WORKS_GREEN))
		bx("cellar", -l * 0.5 + 0.28, l * 0.5 - 0.28, 0.0, h - 0.1, -d * 0.5 + 0.28, -0.1)
		bx("cellar", -l * 0.5 + 0.28, l * 0.5 - 0.28, 3.1, h - 0.1, -0.1, d * 0.5 - 0.3)
		quad(along("rooftile"), Vector3(-l * 0.5 - 0.2, h - 0.1, d * 0.5 + 0.35), Vector3(l * 0.5 + 0.2, h - 0.1, d * 0.5 + 0.35), Vector3(l * 0.5 + 0.2, h + 1.0, -d * 0.5 - 0.1), Vector3(-l * 0.5 - 0.2, h + 1.0, -d * 0.5 - 0.1), Vector3(0, 0.98, 0.17))
		at(Vector3(0, 0, d * 0.5), 0.0, func() -> void: _market_face(l, h)))
	# 院里的桌子
	_table(pt([93.35, -41.1]), 0.3)
	_table(pt([90.2, -40.95]), -0.2)
	small(func() -> void:
		for q: Array in [[93.9, -39.9, 2.2], [89.3, -41.4, 0.4]]:
			prop("chair_plastic_red", pt([q[0], q[1]]), q[2], 0.9))
	for k in 3:      # 墙根码着的啤酒箱
		at(pt([94.0, -38.9 - k * 0.0]), PI * 0.5, func() -> void:
			for j in 2:
				bx("c", -0.9 + k * 0.62, -0.34 + k * 0.62, j * 0.32, 0.30 + j * 0.32, -0.20, 0.20, [Color("#3f8f6e"), Color("#d9a23c"), Color("#c9473c")][(k + j) % 3]))
	solids.append([pt([94.0, -38.9]), Vector2(0.25, 0.95), 0.0, 0.7])
	# 头顶的灯串，从檐口拉到对面墙头
	for q: Array in [[85.2, 87.0], [88.2, 90.0], [91.2, 92.6], [94.0, 94.2]]:
		var a := pt([q[0], -37.7], 4.3)
		var c := pt([q[1], -42.0], 3.7)
		_wire(a, c, 0.35)
		for k in 9:
			var t := (k + 0.5) / 9.0
			ell(a.lerp(c, t) + Vector3(0, -0.35 * 4.0 * t * (1.0 - t) - 0.06, 0), Vector3.ONE * 0.065, [Color("#ffe2a0"), Color("#ffc27a"), Color("#ffe2a0"), Color("#ff9f7a")][k % 4], 7, 5, "lamp")
	for x: float in [87.0, 90.0, 92.6, 94.2]:
		rod([pt([x, -42.0], 2.5), pt([x, -42.0], 3.75)], 0.025, IRON, 4)
	_add_lamp(pt([88.0, -40.6], 3.2), Color(1.0, 0.72, 0.42), 7.5, 1.7)
	_add_lamp(pt([92.4, -40.6], 3.2), Color(1.0, 0.72, 0.42), 7.5, 1.7)
	# 口子上立着的灯牌
	at(pt([89.75, -42.95]), 0.0, func() -> void:
		bx("c", -0.10, 0.10, 0.0, 3.4, -0.10, 0.10, IRON)
		for s: float in [0.0, PI]:
			at(Vector3(0, 2.75, 0), s, func() -> void:
				bx("metro_lit", -0.55, 0.55, -0.75, 0.75, 0.10, 0.14, Color("#d8433a"))
				words("夜\n市", Vector3(0, 0, 0.15), 0.0150, Color("#fff3c0"), 90.0).shaded = false)
		halo(Vector3(0, 2.75, 0.4), 1.2, Color(1.0, 0.40, 0.26), 0.35)
		solid(-0.15, 0.15, -0.15, 0.15, 3.2))


func _market_face(l: float, h: float) -> void:
	var w := l / 4.0
	var tint := [Color("#d8433a"), Color("#f0a03a"), Color("#3f8f86"), Color("#d9608a")]
	var names := ["老周烤串", "大锅炒面", "砂锅馄饨", "糖水冰粉"]
	for x: float in [-l * 0.5, l * 0.5 - 0.3]:
		bx("redbrick", x, x + 0.3, 0.0, h - 0.1, -0.3, 0.0)
	bx("redbrick", -l * 0.5, l * 0.5, 3.95, h - 0.1, -0.3, 0.0)
	# 大招牌：一圈跑马灯
	bx("enamel", -3.6, 3.6, 4.25, 5.55, 0.0, 0.14, Color("#a8323c"))
	_bulbs(Vector3(-3.5, 5.46, 0.18), Vector3(3.5, 5.46, 0.18), 0.30, [Color("#ffe2a0"), Color("#ffb070")])
	_bulbs(Vector3(-3.5, 4.34, 0.18), Vector3(3.5, 4.34, 0.18), 0.30, [Color("#ffb070"), Color("#ffe2a0")])
	for k in 5:
		words("河口小吃街"[k], Vector3(-2.6 + k * 1.3, 4.9, 0.17), 0.0155, Color("#fff0b8"), 100.0).shaded = false
	halo(Vector3(0, 4.9, 0.6), 2.6, Color(1.0, 0.52, 0.32), 0.45)
	for k in 4:
		var x := -l * 0.5 + (k + 0.5) * w
		var c: Color = tint[k]
		bx("redbrick", x + w * 0.5 - 0.10, x + w * 0.5 + 0.10, 0.0, 3.95, -2.6, 0.0)
		bx("metro_lit", x - w * 0.5 + 0.12, x + w * 0.5 - 0.12, 3.25, 3.90, 0.0, 0.10, c)
		words(names[k], Vector3(x, 3.57, 0.12), 0.0108, Color("#fff6dc"), 70.0).shaded = false
		_awning(x - w * 0.5 + 0.06, x + w * 0.5 - 0.06, 3.16, 0.06, 1.15, c, Color("#f6ecd6"))
		# 里头：灯、墙上的价目、调料架
		bx("hall_up", x - w * 0.5 + 0.1, x + w * 0.5 - 0.1, 0.0, 3.2, -2.6, -2.55)
		bx("lamp", x - 0.5, x + 0.5, 3.02, 3.08, -1.5, -1.3, Color("#fff0cc"))
		bx("wood", x - 0.95, x + 0.95, 1.55, 1.60, -2.55, -2.28)
		for q in 6:
			cyl("enamel", Vector3(x - 0.8 + q * 0.32, 1.60, -2.42), 0.07, 0.07, 0.20 + 0.06 * (q % 3), 8, [Color("#c9473c"), Color("#e2b33c"), Color("#3f7d68"), Color("#e9e1cf")][(q + k) % 4])
		bx("flat", x - 0.7, x + 0.7, 2.05, 2.75, -2.55, -2.53, c.darkened(0.25))
		words(["羊肉 一块\n板筋 五毛\n馒头片 三毛", "炒面 三块\n加蛋 五毛\n炒饼 三块", "砂锅 四块\n馄饨 两块\n烧饼 五毛", "冰粉 一块\n红豆 一块五\n酸梅汤 一块"][k], Vector3(x, 2.40, -2.52), 0.0046, Color("#fff3c0"), 24.0)
		if k != 0 and k != 1:
			bx("enamel", x - 1.05, x + 1.05, 0.0, 0.92, -0.62, -0.10, Color("#d9dde0"))
			bx("flat", x - 1.05, x + 1.05, 0.30, 0.62, -0.10, -0.095, c)
		solid(x - w * 0.5, x + w * 0.5, -0.9, -0.02, 1.2)
	_add_lamp(Vector3(-2.5, 2.7, -0.6), Color(1.0, 0.78, 0.48), 6.5, 1.8, 0.2)
	_add_lamp(Vector3(2.5, 2.7, -0.6), Color(1.0, 0.78, 0.48), 6.5, 1.8, 0.2)
	_grill(Vector3(-2.8, 0, 0.42))
	_wok(Vector3(0.9, 0, 0.30))
	# 砂锅：灶眼上一排小砂锅
	small(func() -> void:
		for k in 4:
			var p := Vector3(1.75 + k * 0.42 - 0.35, 0.92, -0.36)
			lathe(p, [[0.10, 0.0], [0.16, 0.06], [0.17, 0.12], [0.15, 0.13], [0.0, 0.10]], Color("#8a5f44"), 12)
			ell(p + Vector3(0, 0.12, 0), Vector3(0.13, 0.03, 0.13), Color("#e8c98a"), 8, 4)
		for k in 3:      # 糖水：三只玻璃缸
			var p := Vector3(3.2 + k * 0.50, 0.92, -0.36)
			cyl("c", p, 0.18, 0.18, 0.28, 14, [Color("#a8323c"), Color("#f0d9a0"), Color("#7a4a5f")][k])
			cyl("shiny", p + Vector3(0, 0.28, 0), 0.19, 0.19, 0.03, 14, Color("#d9dde0")))
	steam(Vector3(1.9, 1.1, -0.3), 0.8, 4)


## 烤串的长槽炉子：炭火通红，一排签子滋滋冒烟
func _grill(p: Vector3) -> void:
	at(p, 0.0, func() -> void:
		for x: float in [-0.8, 0.8]:
			for z: float in [-0.14, 0.14]:
				rod([Vector3(x, 0, z), Vector3(x, 0.78, z)], 0.022, IRON, 4)
		bx("c", -0.95, 0.95, 0.74, 0.80, -0.19, 0.19, Color("#4a4f52"))
		for z: float in [-0.19, 0.17]:
			bx("c", -0.95, 0.95, 0.80, 0.94, z, z + 0.02, Color("#5f6468"))
		for x: float in [-0.95, 0.93]:
			bx("c", x, x + 0.02, 0.80, 0.94, -0.19, 0.19, Color("#5f6468"))
		bx("ember", -0.92, 0.92, 0.80, 0.84, -0.16, 0.16, Color("#ff7a3a"))
		for k in 14:
			var x := -0.86 + k * 0.132
			rod([Vector3(x, 0.96, -0.16), Vector3(x, 0.96, 0.38)], 0.006, WOOD_L, 3)
			for q in 4:
				ell(Vector3(x, 0.965, -0.12 + q * 0.075), Vector3(0.028, 0.022, 0.034), [Color("#8a4a30"), Color("#b5683a"), Color("#6f7f3a")][(k + q) % 3], 5, 4)
		_add_lamp(Vector3(0, 1.1, 0.5), Color(1.0, 0.50, 0.24), 3.6, 1.6, 0.15)
		halo(Vector3(0, 0.95, 0.2), 1.0, Color(1.0, 0.46, 0.22), 0.7)
		steam(Vector3(-0.4, 1.0, 0), 1.7, 6)
		steam(Vector3(0.5, 1.0, 0), 1.5, 5)
		solid(-1.0, 1.0, -0.25, 0.30, 1.0))


## 炒面大锅：半人高的灶，锅比脸盆大三圈，锅铲插在面里，火苗从锅底舔出来
func _wok(p: Vector3) -> void:
	at(p, 0.0, func() -> void:
		cyl("redbrick", Vector3.ZERO, 0.52, 0.50, 0.72, 16)
		cyl("c", Vector3(0, 0.72, 0), 0.54, 0.54, 0.05, 16, Color("#5f6468"))
		for k in 9:
			var a := TAU * k / 9.0
			ell(Vector3(cos(a) * 0.44, 0.83, sin(a) * 0.44), Vector3(0.05, 0.10, 0.05), Color("#ffb04a") if k % 2 else Color("#ff7a36"), 5, 4, "metro_lit")
		lathe(Vector3(0, 0.78, 0), [[0.18, 0.0], [0.42, 0.10], [0.60, 0.26], [0.63, 0.27], [0.58, 0.22], [0.40, 0.08], [0.0, 0.03]], Color("#3a3d42"), 22)
		ell(Vector3(0.02, 0.92, 0.0), Vector3(0.43, 0.09, 0.43), Color("#d9a04a"), 14, 6)
		small(func() -> void:
			for k in 34:
				var a := k * 2.39996
				var q := 0.38 * sqrt(float(k) / 34.0)
				r(Vector3(cos(a) * q, 1.005 - q * q * 0.35, sin(a) * q), Vector3(0.17, 0.014, 0.018), a * 1.7, 0.1, 0.0, [Color("#e8b860"), Color("#c98a3a"), Color("#f0cc7a"), Color("#6fa04a"), Color("#d9583a")][k % 5]))
		rod([Vector3(0.20, 0.98, 0.10), Vector3(0.72, 1.40, 0.40)], 0.018, WOOD_L, 5)
		bx("shiny", 0.08, 0.26, 0.96, 0.98, 0.02, 0.16, STEEL)
		_add_lamp(Vector3(0, 1.2, 0.7), Color(1.0, 0.55, 0.26), 3.8, 1.5, 0.15)
		halo(Vector3(0, 0.95, 0.3), 1.0, Color(1.0, 0.50, 0.24), 0.6)
		steam(Vector3(0, 1.15, 0), 1.8, 7)
		solid(-0.62, 0.62, -0.62, 0.62, 1.1))


# ---------------------------------------------------------------- 街口

func _cross_road() -> void:
	# 斑马线：十字口往北一道、往东一道
	small(func() -> void:
		for k in 7:
			bx("flat", 63.6 + k * 0.72, 64.05 + k * 0.72, 0.012, 0.018, 47.0, 49.0, Color("#eee8d8"))
			bx("flat", 70.4, 72.4, 0.012, 0.018, 39.9 + k * 0.72, 40.35 + k * 0.72, Color("#eee8d8"))
		for k in 7:
			bx("flat", 74.0 + k * 1.9, 75.0 + k * 1.9, 0.012, 0.016, 43.10, 43.24, Color("#e2c04a")))
	# 水果摊：靠着医院的矮墙，探病的人在这儿买一篮
	by([68.62, -47.38], [81.36, -48.45], 11.4, [78, -44], _fruit_stall)
	# 公交站
	by([68.62, -47.38], [81.36, -48.45], 5.9, [74, -44], func() -> void: _bus_stop("医院", "6 路  8 路", "市中心  火车站  公园"))
	# 街树、街灯
	for q: Array in [[71.0, -46.4, 8.6, 2.5], [87.9, -47.7, 8.2, 1.9], [64.2, -38.9, 8.0, 2.0], [64.2, -56.6, 8.4, 1.9]]:
		tree(pt([q[0], q[1]]), 4.0, q[2], q[3], "huai", 0.8)
	for q: Array in [[69.4, -39.6, 0.0], [83.7, -41.0, 0.0], [67.6, -58.6, -PI * 0.5], [56.0, -67.0, 0.0]]:
		street_light(pt([q[0], q[1]]), q[2], 5.2)
	drop_wire(pt([69.4, -39.6], 5.0), pt([83.7, -41.0], 5.0), 0.5)
	# 路口的指路牌
	at(pt([69.2, -45.6]), 0.4, func() -> void:
		pole(Vector3.ZERO, 0.045, 3.1, Color("#d9dde0"), 0.045, 8)
		for q: Array in [["医院路", 2.85, 0.0], ["大院北街", 2.50, PI * 0.5]]:
			at(Vector3(0, q[1], 0), q[2], func() -> void:
				for s: float in [0.0, PI]:
					at(Vector3.ZERO, s, func() -> void:
						bx("enamel", -0.62, 0.62, -0.14, 0.14, 0.04, 0.06, Color("#2f5f9e"))
						words(q[0], Vector3(0, 0, 0.07), 0.0052, Color("#f4f1e6"), 40.0)))
		solid(-0.08, 0.08, -0.08, 0.08, 3.0))


## 果篮摊：斜着的木架子上一筐一筐，篮子扎着彩纸；旁边还搭着卖花
func _fruit_stall() -> void:
	at(Vector3(0, 0, 0.55), 0.0, func() -> void:
		for s: float in [-1.35, 1.35]:
			bx("wood", s - 0.04, s + 0.04, 0.0, 0.95, -0.4, 0.45)
		for j in 2:
			bx("wood", -1.4, 1.4, 0.42 + j * 0.40, 0.46 + j * 0.40, 0.10 - j * 0.45, 0.50 - j * 0.45)
		small(func() -> void:
			for k in 6:      # 底下一排散装的
				for q in 7:
					ell(Vector3(-1.18 + k * 0.47 + (q % 3 - 1) * 0.10, 0.53 + 0.09 * float(q / 5), 0.22 + 0.13 * float((q / 3) % 2)), Vector3.ONE * 0.065, [Color("#d9483a"), Color("#f0a03a"), Color("#8fb04a"), Color("#e9c24a"), Color("#a8323c"), Color("#f0b060")][k], 7, 5)
			for k in 4:      # 上头四只扎好的果篮
				var p := Vector3(-1.02 + k * 0.68, 0.86, -0.15)
				lathe(p, [[0.15, 0.0], [0.20, 0.14], [0.21, 0.16], [0.17, 0.12]], Color("#c9a05a"), 12)
				for q in 6:
					ell(p + Vector3(cos(q * 1.05) * 0.10, 0.19 + 0.05 * (q % 2), sin(q * 1.05) * 0.10), Vector3.ONE * 0.065, [Color("#d9483a"), Color("#f0a03a"), Color("#e9c24a")][(q + k) % 3], 7, 5)
				var ring: Array = []
				for q in 9:
					ring.append(p + Vector3(cos(PI * q / 8.0) * 0.20, 0.14 + sin(PI * q / 8.0) * 0.38, 0))
				rod(ring, 0.014, Color("#c9a05a"), 4)
				ell(p + Vector3(0, 0.52, 0), Vector3(0.09, 0.05, 0.05), [Color("#d9485f"), Color("#e9a0a8"), Color("#d9485f"), Color("#f0c65a")][k], 7, 4))
		for x: float in [-1.45, 1.45]:
			rod([Vector3(x, 0, -0.42), Vector3(x, 2.35, -0.42)], 0.028, WOOD_L, 5)
			rod([Vector3(x, 0.9, 0.45), Vector3(x, 2.05, 0.75)], 0.022, WOOD_L, 5)
		_awning(-1.55, 1.55, 2.38, -0.45, 1.35, Color("#d9583a"), Color("#f6ecd6"))
		ell(Vector3(0, 2.0, 0.1), Vector3.ONE * 0.07, Color("#ffe6b0"), 7, 5, "lamp")
		_add_lamp(Vector3(0, 1.9, 0.5), Color(1.0, 0.76, 0.46), 5.5, 1.4)
		bx("wood", -0.55, 0.55, 1.35, 1.72, -0.50, -0.46)
		words("水果 果篮", Vector3(0, 1.535, -0.45), 0.0058, Color("#f6e6a6"), 30.0)
		solid(-1.75, 1.75, -0.6, 1.1, 2.9))      # 棚子也算，镜头别钻进去
	small(func() -> void:      # 边上一桶一桶的花
		for k in 3:
			var p := Vector3(1.95 + 0.40 * k, 0.0, 0.55 - 0.12 * (k % 2))
			cyl("enamel", p, 0.13, 0.16, 0.30, 10, Color("#8fa39c"))
			for q in 8:
				ell(p + Vector3(cos(q * 2.4) * 0.11, 0.46 + 0.05 * (q % 3), sin(q * 2.4) * 0.11), Vector3.ONE * 0.05, [Color("#d9485f"), Color("#f6f2e6"), Color("#f0c24a")][k], 5, 4)
				rod([p + Vector3(0, 0.28, 0), p + Vector3(cos(q * 2.4) * 0.10, 0.46, sin(q * 2.4) * 0.10)], 0.008, Color("#4f8f5c"), 3))


func _cross_walls() -> void:
	# 医院的矮花墙：砖座、铁花、石头压顶
	for q: Array in [[[98.0, -57.2], [98.0, -48.6]], [[98.0, -48.6], [86.75, -48.6]], [[81.25, -48.6], [70.0, -48.6]], [[94.5, -57.2], [98.0, -57.2]]]:
		var a := pt(q[0])
		var c := pt(q[1])
		var w := a.distance_to(c)
		at((a + c) * 0.5, atan2(-(c - a).z, (c - a).x), func() -> void:
			bx("palestone", -w * 0.5, w * 0.5, 0.0, 0.55, -0.15, 0.15)
			bx("stone", -w * 0.5, w * 0.5, 0.55, 0.64, -0.20, 0.20)
			var n := maxi(1, int(round(w / 2.6)))
			for k in n + 1:
				var x := lerpf(-w * 0.5 + 0.2, w * 0.5 - 0.2, float(k) / n)
				bx("palestone", x - 0.19, x + 0.19, 0.64, 1.32, -0.19, 0.19)
				bx("stone", x - 0.25, x + 0.25, 1.32, 1.42, -0.25, 0.25)
			for v: float in [0.78, 1.16]:
				rod([Vector3(-w * 0.5, v, 0), Vector3(w * 0.5, v, 0)], 0.02, HOSP_GREEN, 4)
			for k in int(w / 0.24):
				var x := -w * 0.5 + 0.12 + k * 0.24
				rod([Vector3(x, 0.64, 0), Vector3(x, 1.26, 0)], 0.011, HOSP_GREEN, 3))
	# 两只门垛，挂着牌子
	for q: Array in [[81.1, "河口医院"], [86.9, "门诊急诊"]]:
		at(pt([q[0], -48.6]), PI, func() -> void:
			bx("palestone", -0.36, 0.36, 0.0, 2.5, -0.36, 0.36)
			bx("stone", -0.44, 0.44, 2.5, 2.64, -0.44, 0.44)
			ell(Vector3(0, 2.9, 0), Vector3.ONE * 0.25, Color("#fff0cc"), 12, 8, "lamp")
			halo(Vector3(0, 2.9, 0.2), 0.9, Color(1.0, 0.82, 0.54), 0.7)
			bx("flat", -0.20, 0.20, 0.65, 2.25, 0.36, 0.39, Color("#f8f4e8"))
			for k in 4:
				words(str(q[1])[k], Vector3(0, 2.04 - k * 0.37, 0.40), 0.0062, Color("#c9352c") if q[0] < 84.0 else Color("#23202a"), 40.0)
			solid(-0.4, 0.4, -0.4, 0.4, 2.6))
	# 大院北街：两边的长墙
	var ea := [68.05, -68.1]
	var eb := [68.57, -55.11]
	by(ea, eb, 2.6, [66, -62], func() -> void: _yard_door("大院北街 9 号", PLUM))
	by(ea, eb, 6.8, [66, -62], func() -> void:
		_climb(Vector3(0.0, 1.9, 0.08), 2.4, 0.8, 160)
		_climb(Vector3(0.1, 2.75, -0.02), 2.6, 0.24, 90))
	by(ea, eb, 11.2, [66, -57], func() -> void: _say(0.0, "讲 卫 生", Color("#3f7463"), 2.6))
	var wa := [62.94, -63.14]
	var wb := [63.39, -51.9]
	by(wa, wb, 2.4, [66, -60], func() -> void: _posters_row())
	by(wa, wb, 7.0, [66, -56], func() -> void:
		_climb(Vector3(0.0, 1.9, 0.08), 2.0, 0.8, 140)
		_climb(Vector3(0.1, 2.75, -0.02), 2.2, 0.24, 80))
	# 医院西北角那一小截墙：三张卫生画，墙头垂着藤
	by([68.65, -50.75], [68.65, -47.5], 1.6, [66, -49], func() -> void:
		for k in 3:
			var x := -0.95 + k * 0.95
			bx("flat", x - 0.40, x + 0.40, 1.0, 2.15, 0.0, 0.02, Color("#f4eee1"))
			bx("flat", x - 0.35, x + 0.35, 1.32, 2.10, 0.02, 0.023, [Color("#4f8fa8"), Color("#e0a03a"), Color("#4f8f6c")][k])
			_disc("flat", Vector3(x, 1.72, 0.026), 0.24, Color("#f6e6b8"), 14)
			for e: float in [-1.0, 1.0]:
				_disc("flat", Vector3(x + e * 0.08, 1.76, 0.029), 0.025, Color("#3a2a28"), 8)
			bx("flat", x - 0.07, x + 0.07, 1.61, 1.63, 0.026, 0.029, Color("#c9473c"))
			words(["勤洗手", "多开窗", "早睡觉"][k], Vector3(x, 1.16, 0.03), 0.0050, Color("#3a2a28"), 24.0))
	by([68.65, -50.75], [70.0, -50.75], 0.55, [69, -53], func() -> void:
		_climb(Vector3(0.0, 1.9, 0.08), 0.6, 0.8, 60)
		_climb(Vector3(0.0, 2.75, -0.02), 0.7, 0.24, 40))
	# 影院街北边、南边的墙
	by([54.71, -44.7], [63.25, -46.64], 3.0, [58, -41], func() -> void: _say(0.0, "寄信写邮编", POST_GREEN, 3.4))
	by([54.71, -44.7], [63.25, -46.64], 6.6, [58, -41], func() -> void: prop("notice_board", Vector3(0, 0, 0.30), 0.0, 1.05))
	by([59.21, -36.19], [67.02, -37.96], 2.6, [62, -41], func() -> void:
		_climb(Vector3(0.0, 1.9, 0.08), 2.0, 0.8, 140)
		_climb(Vector3(0.1, 2.75, -0.02), 2.2, 0.24, 80))
	by([59.21, -36.19], [67.02, -37.96], 5.8, [62, -41], func() -> void: _kids_wall(3.2, 1))
	# 夜市的三面墙：彩灯、画、手写的招贴
	by([88.1, -42.0], [94.6, -42.0], 3.4, [91, -40], func() -> void: _say(0.0, "吃 好 喝 好", Color("#c9473c"), 3.4))
	by([88.1, -42.0], [94.6, -42.0], 3.2, [91, -46], func() -> void:
		_climb(Vector3(-1.6, 1.9, 0.08), 1.2, 0.8, 90)
		_say(1.2, "小 吃 街", Color("#c9473c"), 2.8))


## 一溜电影海报
func _posters_row() -> void:
	bx("wood", -1.9, 1.9, 0.95, 2.25, 0.0, 0.04)
	for k in 4:
		var x := -1.38 + k * 0.92
		var c: Color = [Color("#d9626f"), Color("#4f8fa8"), Color("#f0b93a"), Color("#4f7f63")][k]
		bx("flat", x - 0.40, x + 0.40, 1.02, 2.18, 0.04, 0.045, Color("#f4eee1"))
		bx("flat", x - 0.36, x + 0.36, 1.30, 2.14, 0.045, 0.048, c)
		_disc("flat", Vector3(x + 0.08, 1.86, 0.050), 0.16, Color("#f6e6b8"), 14)
		prism([Vector2(x - 0.36, 1.30), Vector2(x + 0.36, 1.30), Vector2(x + 0.10, 1.72), Vector2(x - 0.10, 1.52)], 0.048, 0.051, c.darkened(0.35), Transform3D.IDENTITY, "flat")
		words(["山 那 边", "远 航", "麦 子 黄", "青 梅"][k], Vector3(x, 1.16, 0.05), 0.0052, Color("#3a2a28"), 24.0)
