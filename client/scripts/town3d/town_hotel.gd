extends "res://scripts/town3d/town_store.gd"
## 第 4 块「市中心」靠河的北边和最南头（docs/TOWN3D.md）：河口饭店、拐角洋行、洋房、南河沿、饭店夹缝、洋房夹道、影院后街。

static func in_hotel(w: Dictionary) -> bool:
	var m := _mid(w)
	return Rect2(-12.5, -35.0, 55.6, 14.0).has_point(m) or Rect2(-1.5, -69.0, 36.0, 6.0).has_point(m)


func hotel() -> void:
	_grand_hotel()
	_trade_house()
	_corner_villa()
	_south_bank()
	_kitchen_gap()
	_villa_gap()
	_back_street()


# ---------------------------------------------------------------- 河口饭店

## 靠河的老饭店：奶油墙、砖红的角、绿铜坡顶上一排老虎窗；门口红毯铺到街上，一块竖灯牌倒在水里
func _grand_hotel() -> void:
	var o := own_lot("河口饭店")
	var h: float = o.h
	var W := 16.5
	var D := 10.4
	at(pt([25.25, -29.2]), 0.0, func() -> void:
		for i: int in [0, 1, 3]:
			side(W, D, i, func(w: float) -> void:
				var n := 5 if i == 0 else 3
				var it: Array = [["pipe", -w * 0.5 + 0.9], ["pipe", w * 0.5 - 0.9]]
				for f in 3:
					it += _sash_holes(-w * 0.5 + 1.0, w * 0.5 - 1.0, n, 4.4 + f * 2.75, 1.15, 1.75)
				if i == 3:
					it += _sash_holes(-w * 0.5 + 1.0, w * 0.5 - 1.0, n, 1.1, 1.15, 1.9)
				face(w, h, "ivory", it, true, false)
				for f in 3:
					_sash_row(-w * 0.5 + 1.0, w * 0.5 - 1.0, n, 4.4 + f * 2.75, 1.15, 1.75, Color("#4f7a6c"), true, f == 2)
				if i == 3:
					_sash_row(-w * 0.5 + 1.0, w * 0.5 - 1.0, n, 1.1, 1.15, 1.9, Color("#4f7a6c"))
				_hotel_trim(w, h)
				if i == 0:      # 背着河那面：铁栏杆小阳台、晾着的床单
					for k in n:
						_zx_balcony(lerpf(-w * 0.5 + 1.0, w * 0.5 - 1.0, (k + 0.5) / n), 7.15, 1.7))
		bx("cellar", -W * 0.5 + 0.28, W * 0.5 - 0.28, 3.7, h, -D * 0.5 + 0.5, D * 0.5 - 0.28)
		bx("cellar", -W * 0.5 + 0.28, W * 0.5 - 0.28, 0.0, 3.7, -D * 0.5 + 3.2, D * 0.5 - 0.28)
		_mansard(W, D, h)
		at(Vector3(0, 0, -D * 0.5), PI, func() -> void: _hotel_front(W, h))
		# 顶上的灯牌，朝着影院街
		for k in 4:
			var x := -4.5 + k * 3.0
			for s: float in [-0.7, 0.7]:
				rod([Vector3(x + s, h + 1.4, D * 0.5 - 1.1), Vector3(x + s, h + 4.9, D * 0.5 - 1.1)], 0.035, IRON, 4)
			words("河口饭店"[k], Vector3(x, h + 3.9, D * 0.5 - 1.0), 0.0200, Color("#9ff0d8"), 170.0).shaded = false
			at(Vector3(x, h + 3.9, D * 0.5 - 1.2), PI, func() -> void: words("河口饭店"[k], Vector3.ZERO, 0.0200, Color("#3f6f66"), 110.0))
		halo(Vector3(0, h + 3.8, D * 0.5 - 0.5), 4.4, Color(0.45, 0.95, 0.82), 0.4))


## 角上一块块凸出来的砖、腰线、檐口
func _hotel_trim(w: float, h: float) -> void:
	for s: float in [-1.0, 1.0]:
		for k in int(h / 0.62):
			var ww := 0.62 if k % 2 == 0 else 0.42
			bx("redbrick", s * (w * 0.5 - ww * 0.5) - ww * 0.5, s * (w * 0.5 - ww * 0.5) + ww * 0.5, k * 0.62 + 0.03, k * 0.62 + 0.59, 0.0, 0.07)
	for y: float in [3.72, 6.5, 9.25]:
		bx("stone", -w * 0.5 - 0.06, w * 0.5 + 0.06, y, y + 0.16, 0.0, 0.14)
	bx("stone", -w * 0.5 - 0.3, w * 0.5 + 0.3, h - 0.28, h, 0.0, 0.45)
	bit("stone", -w * 0.5 - 0.1, w * 0.5 + 0.1, h - 0.72, h - 0.28, 0.0, 0.20, FF | RR | LL | DD)
	Trim.strip(self, "cornice", Vector3(-w * 0.5 - 0.1, h - 0.72, 0.206), Vector3(w * 0.5 + 0.1, h - 0.72, 0.206), 0.44, PLASTER)
	Trim.strip(self, "garland", Vector3(-w * 0.5 + 0.65, 8.74, 0.012), Vector3(w * 0.5 - 0.65, 8.74, 0.012), 0.50, PLASTER)


func _zx_balcony(x: float, y: float, w: float) -> void:
	bx("stone", x - w * 0.5, x + w * 0.5, y - 0.14, y, 0.0, 0.62)
	Trim.strip(self, "iron", Vector3(x - w * 0.5 + 0.03, y, 0.57), Vector3(x + w * 0.5 - 0.03, y, 0.57), 0.86)
	for s: float in [-1.0, 1.0]:
		Trim.strip(self, "iron", Vector3(x + s * (w * 0.5 - 0.04), y, 0.0), Vector3(x + s * (w * 0.5 - 0.04), y, 0.57), 0.86)
	bit("iron", x - w * 0.5, x + w * 0.5, y + 0.85, y + 0.89, 0.54, 0.60, ALL, IRON, true)
	for k in 3:
		ell(Vector3(x - 0.45 + k * 0.45, y + 0.22, 0.38), Vector3(0.20, 0.18, 0.14), Color("#5f9a4a"), 7, 5, "enamel")
		ell(Vector3(x - 0.38 + k * 0.42, y + 0.36, 0.44), Vector3.ONE * 0.06, [Color("#e0566a"), Color("#f4eee1"), Color("#f0b93a")][k], 6, 4, "enamel")


const PLASTER := Color(1.0, 0.95, 0.86)      ## 石膏花刷成墙的奶油色

## 两折的绿铜坡顶，四面老虎窗
func _mansard(w: float, d: float, h: float) -> void:
	var o := 0.1
	var inn := 1.25
	var up := 2.5
	for i in 4:
		side(w, d, i, func(ww: float) -> void:
			quad("patina", Vector3(-ww * 0.5 - o, h, o), Vector3(ww * 0.5 + o, h, o), Vector3(ww * 0.5 - inn, h + up, -inn), Vector3(-ww * 0.5 + inn, h + up, -inn), Vector3(0, inn, up).normalized())
			for k in int(ww / 0.8):
				var x := -ww * 0.5 + 0.4 + k * 0.8
				var t := clampf(absf(x) - (ww * 0.5 - inn), 0.0, inn) / inn
				if t < 0.9:
					rod([Vector3(x, h + 0.02 + up * 0.0, o + 0.01), Vector3(x, h + up * (1.0 - t), o - (inn + o) * (1.0 - t) + 0.01)], 0.022, Color("#7fb8a2"), 3)
			var n := 4 if ww > 12.0 else 2
			for k in n:
				var x := lerpf(-ww * 0.5 + 1.2, ww * 0.5 - 1.2, (k + 0.5) / n)
				bx("ivory", x - 0.62, x + 0.62, h + 0.35, h + 1.75, -1.1, 0.02)
				bx("glass", x - 0.40, x + 0.40, h + 0.55, h + 1.55, 0.02, 0.03, Color(0.2 * k, 0.3, 0.95))
				for e: Array in [[-0.44, 0.44, 0.50, 0.57], [-0.44, 0.44, 1.52, 1.60], [-0.44, -0.37, 0.5, 1.6], [0.37, 0.44, 0.5, 1.6], [-0.03, 0.03, 0.5, 1.6]]:
					bx("enamel", x + e[0], x + e[1], h + e[2], h + e[3], 0.02, 0.06, Color("#f0e2c4"))
				prism([Vector2(x - 0.78, h + 1.72), Vector2(x + 0.78, h + 1.72), Vector2(x, h + 2.30)], -1.2, 0.14, Color("#5f9a86"), Transform3D.IDENTITY, "patina"))
	bx("felt", -w * 0.5 + inn, w * 0.5 - inn, h + up - 0.05, h + up + 0.03, -d * 0.5 + inn, d * 0.5 - inn)
	for x: float in [-4.6, 4.6]:
		stack(x, 0.0, h + up - 0.1, h + up + 1.5)


func _hotel_front(w: float, h: float) -> void:
	var holes: Array = [Rect2(-0.35, -0.1, 3.2, 3.15)]
	var bays := [-6.7, -4.35, -2.0, 4.5, 6.85]
	for x: float in bays:
		holes.append(Rect2(x - 0.72, 0.75, 1.44, 2.0))
	for f in 3:
		for q: Array in _sash_holes(-w * 0.5 + 0.9, w * 0.5 - 0.9, 7, 4.4 + f * 2.75, 1.05, 1.75):
			holes.append(Rect2(q[1], q[2], q[3], q[4]))
	wall("ivory", -w * 0.5, w * 0.5, 0.0, h, 0.0, 0.3, holes)
	for f in 3:
		_sash_row(-w * 0.5 + 0.9, w * 0.5 - 0.9, 7, 4.4 + f * 2.75, 1.05, 1.75, Color("#4f7a6c"), true, f == 2)
	for k in [1, 3, 5]:
		_zx_balcony(lerpf(-w * 0.5 + 0.9, w * 0.5 - 0.9, (k + 0.5) / 7.0), 7.15, 1.7)
	_hotel_trim(w, h)
	bx("stone", -w * 0.5, -0.6, 0.0, 0.6, 0.0, 0.10)
	bx("stone", 3.1, w * 0.5, 0.0, 0.6, 0.0, 0.10)
	# 餐厅的窗：拱顶、绿雨棚，里头白桌布、台灯
	for x: float in bays:
		bx("hall_up", x - 0.72, x + 0.72, 0.75, 2.75, -1.5, -1.45)
		bx("flat", x - 0.72, x + 0.72, 0.75, 1.5, -1.44, -1.43, Color("#8a3f46"))
		for s: float in [-1.0, 1.0]:
			bx("flat", x + s * 0.55 - 0.17, x + s * 0.55 + 0.17, 0.75, 2.75, -0.30, -0.26, Color("#c9565f"))
		cyl("enamel", Vector3(x, 0.55, -0.8), 0.42, 0.38, 0.5, 12, Color("#f6f1e6"))
		cyl("lamp", Vector3(x, 1.18, -0.8), 0.16, 0.09, 0.18, 10, Color("#ffd98a"))
		cyl("shiny", Vector3(x, 1.05, -0.8), 0.03, 0.02, 0.14, 6, GOLD)
		for e: Array in [[-0.76, 0.76, 0.70, 0.80], [-0.76, -0.68, 0.7, 2.75], [0.68, 0.76, 0.7, 2.75], [-0.03, 0.03, 0.8, 2.75], [-0.72, 0.72, 2.10, 2.16]]:
			bx("enamel", x + e[0], x + e[1], e[2], e[3], -0.14, -0.04, Color("#3f6f62"))
		_awning(x - 0.88, x + 0.88, 3.10, 0.05, 0.75, Color("#2f7a62"), Color("#f4eee1"))
		prop("planter_long", Vector3(x, 0.0, 0.36), 0.0, 0.75)
	for x: float in [-5.5, 5.7]:
		_add_lamp(Vector3(x, 2.3, 0.7), Color(1.0, 0.78, 0.48), 6.5, 1.4, 0.6)
	solid(-w * 0.5, -0.9, 0.0, 0.62, 0.6)
	solid(3.4, w * 0.5, 0.0, 0.62, 0.6)
	# 大门：金框转门、铜雨搭、红毯
	var cx := 1.25
	bx("hall_up", -0.35, 2.85, 0.0, 3.05, -2.6, -2.55)
	for x: float in [-0.35, 2.85]:
		bx("hall_up", x - 0.03, x + 0.03, 0.0, 3.05, -2.6, -0.2)
	bx("flat", -0.35, 2.85, 0.0, 0.10, -2.6, 0.1, Color("#8a5a48"))
	at(Vector3(cx, 0.10, -0.75), 0.4, func() -> void:
		cyl("shiny", Vector3(0, 2.5, 0), 1.05, 1.05, 0.25, 18, GOLD)
		for k in 4:
			at(Vector3.ZERO, PI * 0.5 * k, func() -> void:
				for e: Array in [[0.0, 0.05, 0.0, 2.5], [0.92, 1.0, 0.0, 2.5], [0.0, 1.0, 0.0, 0.30], [0.0, 1.0, 2.4, 2.5]]:
					bx("shiny", e[0], e[1], e[2], e[3], -0.025, 0.025, Color("#c99a4a"))))
	ell(Vector3(cx, 2.6, -2.0), Vector3(0.5, 0.28, 0.4), Color("#ffe9b0"), 12, 7, "lamp")
	for s: float in [-1.0, 1.0]:
		bx("shiny", cx + s * 1.56 - 0.06, cx + s * 1.56 + 0.06, 0.0, 3.05, -0.1, 0.12, GOLD)
		at(Vector3(cx + s * 2.05, 2.35, 0.12), 0.0, func() -> void:
			rod([Vector3(0, -0.2, 0), Vector3(0, -0.1, 0.18), Vector3(0, 0.05, 0.18)], 0.02, GOLD, 5)
			ell(Vector3(0, 0.22, 0.18), Vector3(0.14, 0.20, 0.14), Color("#fff0cc"), 10, 7, "lamp"))
	bx("patina", cx - 2.5, cx + 2.5, 3.28, 3.42, 0.0, 2.1)
	bx("shiny", cx - 2.56, cx + 2.56, 3.20, 3.50, 2.06, 2.16, GOLD)
	for s: float in [-1.0, 1.0]:
		bx("shiny", cx + s * 2.52 - 0.05, cx + s * 2.52 + 0.05, 3.20, 3.50, 0.0, 2.1, GOLD)
		rod([Vector3(cx + s * 2.1, 3.42, 1.9), Vector3(cx + s * 2.1, 5.3, 0.1)], 0.03, IRON, 5)
	_bulbs(Vector3(cx - 2.4, 3.16, 1.9), Vector3(cx + 2.4, 3.16, 1.9), 0.4)
	_bulbs(Vector3(cx - 2.4, 3.16, 0.9), Vector3(cx + 2.4, 3.16, 0.9), 0.8)
	words("河 口 饭 店", Vector3(cx, 3.90, 2.0), 0.0118, Color("#ffd978"), 110.0).shaded = false
	halo(Vector3(cx, 3.5, 2.2), 2.4, Color(1.0, 0.78, 0.46), 0.55)
	_add_lamp(Vector3(cx, 2.8, 1.0), Color(1.0, 0.80, 0.50), 8.0, 1.9, 0.8)
	bx("stone", cx - 2.0, cx + 2.0, 0.0, 0.10, 0.0, 1.0)
	bx("flat", cx - 0.85, cx + 0.85, 0.10, 0.112, -0.2, 1.0, Color("#b8323c"))
	bx("flat", cx - 0.85, cx + 0.85, 0.0, 0.028, 1.0, 3.1, Color("#b8323c"))
	for s: float in [-1.0, 1.0]:      # 两盆修圆了的树、挡绳的铜柱
		at(Vector3(cx + s * 1.75, 0.10, 0.55), 0.0, func() -> void:
			lathe(Vector3.ZERO, [[0.20, 0.0], [0.30, 0.42], [0.33, 0.48]], Color("#b5654a"), 12, "enamel")
			rod([Vector3(0, 0.4, 0), Vector3(0, 1.0, 0)], 0.035, WOOD_L, 5)
			ell(Vector3(0, 1.30, 0), Vector3.ONE * 0.42, Color("#4f8a46"), 10, 8, "enamel")
			ell(Vector3(0, 1.85, 0), Vector3.ONE * 0.27, Color("#5f9a50"), 9, 7, "enamel")
			solid(-0.3, 0.3, -0.3, 0.3, 1.2))
		for z: float in [1.4, 2.7]:
			cyl("shiny", Vector3(cx + s * 1.1, 0, z), 0.10, 0.10, 0.03, 10, GOLD)
			cyl("shiny", Vector3(cx + s * 1.1, 0, z), 0.025, 0.025, 0.9, 7, GOLD)
			ell(Vector3(cx + s * 1.1, 0.93, z), Vector3.ONE * 0.05, GOLD, 8, 6, "shiny")
		rod([Vector3(cx + s * 1.1, 0.84, 1.4), Vector3(cx + s * 1.1, 0.66, 2.05), Vector3(cx + s * 1.1, 0.84, 2.7)], 0.028, Color("#a83038"), 5)
	# 三面小旗、竖灯牌
	for k in 3:
		rod([Vector3(cx - 1.4 + k * 1.4, 5.6, 0.1), Vector3(cx - 1.4 + k * 1.4, 7.0, 1.5)], 0.025, Color("#e9e4d8"), 5)
		cloth(Vector3(cx - 1.4 + k * 1.4, 6.95, 1.35), 0.9, 0.7, [Color("#D9485F"), Color("#f4eee1"), Color("#2E8B7A")][k], 0, "sheet")
	_tall_sign(Vector3(7.75, 4.1, 0.08), "河口饭店", 7.2, 1.15, Color("#1f3a3a"), Color("#6ff0d0"), Color("#fff3d0"))


# ---------------------------------------------------------------- 拐角洋行、洋房

## 洋行改的铺面：朝广场三个大拱，卖磁带唱片的、冷饮咖啡、照相器材；楼上一溜木百叶窗
func _trade_house() -> void:
	var o := own_lot("拐角洋行")
	var W := 14.8
	var D := 10.6
	var h: float = o.h
	at(pt([6.6, -27.7]), 0.0, func() -> void:
		for i: int in [1, 2, 3]:
			side(W, D, i, func(w: float) -> void:
				var n := int(w / 2.6)
				var it: Array = [["pipe", -w * 0.5 + 0.5], ["pipe", w * 0.5 - 0.5]] + _sash_holes(-w * 0.5 + 0.4, w * 0.5 - 0.4, n, 3.95, 1.1, 1.5) + _sash_holes(-w * 0.5 + 0.4, w * 0.5 - 0.4, n, 0.95, 1.1, 1.7)
				if i == 3:
					it.append(["ivy", 1.2, 2.6, 2.6, 2.4, 230])
				face(w, h, "yang", it)
				_sash_row(-w * 0.5 + 0.4, w * 0.5 - 0.4, n, 3.95, 1.1, 1.5, Color("#e4dcc6"))
				_sash_row(-w * 0.5 + 0.4, w * 0.5 - 0.4, n, 0.95, 1.1, 1.7, Color("#e4dcc6"))
				_shutters(-w * 0.5 + 0.4, w * 0.5 - 0.4, n, 3.95, 1.1, 1.5, Color("#4f7f8a"))
				bx("stone", -w * 0.5, w * 0.5, 3.15, 3.35, 0.0, 0.10))
		bx("cellar", -W * 0.5 + 0.26, W * 0.5 - 0.26, 3.2, h, -D * 0.5 + 0.26, D * 0.5 - 0.5)
		bx("cellar", -W * 0.5 + 0.26, W * 0.5 - 0.26, 0.0, 3.2, -D * 0.5 + 0.26, D * 0.5 - 2.3)
		hipped(W, D, h, 2.6)
		stack(4.4, 0.6, h + 0.8, h + 3.2)
		stack(-4.4, -0.4, h + 0.8, h + 3.0)
		at(Vector3(0, 0, D * 0.5), 0.0, func() -> void: _trade_front(W, h))
		at(Vector3(0, 0, -D * 0.5), PI, func() -> void:      # 靠河那面的门斗，绿邮筒
			_yard_door("河沿 7", Color("#3f6f62"), false)
			bx("stone", -1.0, 1.0, 0.0, 0.12, 0.0, 0.6)))


func _shutters(x0: float, x1: float, n: int, y: float, w: float, h: float, col: Color) -> void:
	for k in n:
		var x := lerpf(x0, x1, (k + 0.5) / n)
		for s: float in [-1.0, 1.0]:
			var a := x + s * (w * 0.5 + 0.30)
			bx("enamel", a - 0.25, a + 0.25, y - 0.02, y + h + 0.02, 0.0, 0.05, col)
			Trim.card(self, "louver", Vector3(a, y + h * 0.5, 0.054), 0.50, h + 0.04, 0.0, col.lightened(0.22), 0.0, s < 0.0)


func _trade_front(w: float, h: float) -> void:
	var bays := [-4.75, 0.0, 4.75]
	var holes: Array = []
	for x: float in bays:
		holes.append(Rect2(x - 1.9, -0.1, 3.8, 2.95))
	for q: Array in _sash_holes(-w * 0.5 + 0.3, w * 0.5 - 0.3, 6, 3.95, 1.1, 1.5):
		holes.append(Rect2(q[1], q[2], q[3], q[4]))
	wall("yang", -w * 0.5, w * 0.5, 0.0, h, 0.0, 0.3, holes)
	_sash_row(-w * 0.5 + 0.3, w * 0.5 - 0.3, 6, 3.95, 1.1, 1.5, Color("#e4dcc6"), true, true)
	_shutters(-w * 0.5 + 0.3, w * 0.5 - 0.3, 6, 3.95, 1.1, 1.5, Color("#4f7f8a"))
	bx("stone", -w * 0.5, w * 0.5, 3.45, 3.62, 0.0, 0.16)
	bx("yang", -w * 0.5, w * 0.5, h - 0.12, h, 0.0, 0.14)
	var cols := [Color("#3f4f8a"), Color("#2f7a62"), Color("#a8404e")]
	var names := ["音 像 世 界", "冷 饮 咖 啡", "照 相 器 材"]
	for k in 3:
		at(Vector3(bays[k], 0, 0), 0.0, func() -> void:
			var c: Color = cols[k]
			_inside(-1.9, 1.9, 0.0, 2.0, 2.85, c.lerp(Color("#f4eee1"), 0.35))
			for x: float in [-1.85, -0.62, 0.62, 1.85]:
				bx("enamel", x - 0.05, x + 0.05, 0.0, 2.85, -0.16, 0.06, c)
			bx("enamel", -1.9, 1.9, 2.55, 2.63, -0.16, 0.04, c)
			for s: float in [-1.0, 1.0]:
				bx("enamel", s * 1.23 - 0.58, s * 1.23 + 0.58, 0.0, 0.62, -0.10, 0.04, c)
				bx("wood", s * 1.23 - 0.62, s * 1.23 + 0.62, 0.62, 0.68, -0.4, 0.10)
			bx(panel(), -2.0, 2.0, 2.86, 3.40, 0.04, 0.16, c)
			if now():
				halo(Vector3(0, 3.13, 0.4), 1.3, c.lightened(0.3), 0.3)
			words(names[k], Vector3(0, 3.13, 0.18), 0.0098, Color("#fff3d0"), 75.0)
			bx("stone", -0.62, 0.62, 0.0, 0.07, -0.2, 0.3)
			_tube_light(0.0, 2.5, -0.8, 6.0, 1.3, 0.6)
			_trade_goods(k))
	bx("walk", -w * 0.5, w * 0.5, 0.0, 0.02, 0.0, 1.9)

## 三间铺子里外摆的：磁带音箱、咖啡小桌、相机和大胶卷
func _trade_goods(k: int) -> void:
	match k:
		0:      # 磁带一排排、两只大音箱、歌星海报
			for row in 4:
				bx("wood", -1.8, 1.8, 0.72 + row * 0.46, 0.75 + row * 0.46, -1.95, -1.74)
				for q in 22:
					bx("flat", -1.76 + q * 0.16, -1.63 + q * 0.16, 0.75 + row * 0.46, 1.03 + row * 0.46, -1.92, -1.76, GOODS[(q * 5 + row * 3) % GOODS.size()])
			for s: float in [-1.0, 1.0]:
				at(Vector3(s * 1.25, 0.0, 0.34), 0.0, func() -> void:
					b(-0.24, 0.24, 0.0, 0.95, -0.18, 0.18, Color("#2b2730"))
					for q: Array in [[0.28, 0.17], [0.68, 0.12]]:
						prism(arc(0, q[0], q[1], q[1], 14, 0.0, TAU - 0.4), 0.18, 0.20, Color("#6a6470"))
						prism(arc(0, q[0], float(q[1]) * 0.4, float(q[1]) * 0.4, 10, 0.0, TAU - 0.6), 0.20, 0.22, Color("#c9ced0"))
					solid(-0.25, 0.25, -0.2, 0.2, 1.0))
			_portrait(-1.25, 1.55, 0.72, 1.0, -0.14, "bob", Color("#f0b93a"))
			_portrait(1.25, 1.55, 0.72, 1.0, -0.14, "couple", Color("#8fa9c8"))
		1:      # 咖啡、冰激凌：伞底下两张小桌
			_shelf(-1.7, 1.7, 1.1, 2.3, -1.95, 0.4, 0.24)
			b(-1.6, 1.6, 0.0, 0.95, -1.2, -0.9, Color("#8a5f3e"))
			for s: float in [-1.0, 1.0]:
				at(Vector3(s * 1.35, 0, 1.25), 0.3 * s, func() -> void:
					cyl("enamel", Vector3.ZERO, 0.24, 0.22, 0.04, 12, Color("#e9e4d8"))
					cyl("enamel", Vector3.ZERO, 0.03, 0.03, 0.7, 6, Color("#e9e4d8"))
					cyl("enamel", Vector3(0, 0.7, 0), 0.40, 0.40, 0.035, 16, Color("#f6f1e6"))
					cyl("enamel", Vector3(0.1, 0.735, 0), 0.05, 0.07, 0.14, 8, Color("#f7c0cc"))
					solid(-0.4, 0.4, -0.4, 0.4, 0.8))
				stool(Vector3(s * 1.95, 0, 1.35), 0.45, 0.17, Color("#2f7a62"))
				stool(Vector3(s * 0.85, 0, 1.55), 0.45, 0.17, Color("#2f7a62"))
			_umbrella(Vector3(-1.35, 0, 1.25), 2.5, 1.15, [Color("#2f7a62"), Color("#f4eee1")])
		2:      # 相机橱、大胶卷
			_shelf(-1.7, 1.7, 0.8, 2.4, -1.95, 0.5, 0.24)
			for s: float in [-1.0, 1.0]:
				for q in 2:
					at(Vector3(s * (0.98 + q * 0.5), 0.68, -0.15), 0.1 * s, func() -> void:
						b(-0.14, 0.14, 0.0, 0.18, -0.06, 0.06, Color("#2b2730"))
						b(-0.05, 0.05, 0.18, 0.23, -0.05, 0.05, Color("#9a9ea2"))
						cyl("shiny", Vector3(0, 0.09, 0.05), 0.055, 0.055, 0.02, 10, Color("#c9ced0")))
			at(Vector3(1.55, 0, 0.5), 0.0, func() -> void:      # 门口立着的大胶卷
				cyl("enamel", Vector3.ZERO, 0.30, 0.30, 1.15, 16, Color("#f0b93a"))
				cyl("enamel", Vector3(0, 1.15, 0), 0.32, 0.32, 0.06, 16, Color("#3a3f4a"))
				cyl("enamel", Vector3(0, 1.21, 0), 0.10, 0.10, 0.14, 10, Color("#3a3f4a"))
				words("彩\n卷", Vector3(0, 0.62, 0.31), 0.0062, Color("#a82a34"), 35.0)
				solid(-0.32, 0.32, -0.32, 0.32, 1.3))


## 夹道口那栋洋房：对着广场的东墙开了花店和修表铺，楼上一个带栏杆的木阳台
func _corner_villa() -> void:
	var o := own_lot("洋房")
	var W := 9.6
	var D := 14.4
	var h: float = o.h
	at(pt([-12.8, -41.8]), 0.0, func() -> void:
		for i in 4:
			side(W, D, i, func(w: float) -> void:
				var n := int(w / 2.6)
				var it: Array = [["pipe", -w * 0.5 + 0.4]] + _sash_holes(-w * 0.5 + 0.6, w * 0.5 - 0.3, n, 3.95, 1.1, 1.5)
				if i != 1:
					it += _sash_holes(-w * 0.5 + 0.6, w * 0.5 - 0.3, n, 0.95, 1.1, 1.7)
				face(w, h, "redbrick", it)
				_sash_row(-w * 0.5 + 0.6, w * 0.5 - 0.3, n, 3.95, 1.1, 1.5, Color("#f0e2c4"), true, true)
				if i != 1:
					_sash_row(-w * 0.5 + 0.6, w * 0.5 - 0.3, n, 0.95, 1.1, 1.7, Color("#f0e2c4"))
				bx("stone", -w * 0.5, w * 0.5, 3.2, 3.42, 0.0, 0.12)
				if i == 1:
					_villa_shops(w))
		bx("cellar", -W * 0.5 + 0.3, W * 0.5 - 0.3, 0.0, h, -D * 0.5 + 0.3, D * 0.5 - 0.3)
		hipped(W, D, h, 2.6)
		stack(1.6, 3.4, h + 0.8, h + 3.2))


func _villa_shops(w: float) -> void:
	for q: Array in [[-3.4, Color("#a8506a"), "鲜 花"], [0.0, Color("#3f6f62"), "钟 表"], [3.4, Color("#3f5f8a"), "邮 政"]]:
		at(Vector3(q[0], 0, 0), 0.0, func() -> void:
			var c: Color = q[1]
			bx("enamel", -1.5, 1.5, 0.0, 3.0, 0.0, 0.10, c)
			bx("hall_up", -1.36, 0.30, 0.72, 2.5, 0.10, 0.12)
			bx("hall_up", 0.46, 1.34, 0.10, 2.5, 0.10, 0.12)
			bx("enamel", 0.46, 1.34, 0.10, 1.0, 0.12, 0.16, c.darkened(0.15))
			for e: Array in [[0.44, 0.52], [1.28, 1.36]]:
				bx("enamel", e[0], e[1], 0.1, 2.5, 0.12, 0.18, c.darkened(0.15))
			bx("lamp", -1.3, 0.24, 2.36, 2.44, 0.12, 0.18, Color("#fff0cc"))
			bx("wood", -1.44, 0.38, 0.64, 0.72, 0.10, 0.34)
			bx(panel(), -1.5, 1.5, 2.58, 3.05, 0.10, 0.22, c.darkened(0.2))
			words(q[2], Vector3(0, 2.82, 0.24), 0.0092, Color("#fff3d0"), 70.0)
			_awning(-1.55, 1.55, 3.10, 0.10, 0.85, c.lightened(0.1), Color("#f4eee1"))
			_add_lamp(Vector3(0, 2.2, 0.9), Color(1.0, 0.82, 0.55), 5.5, 1.2, 0.4)
			_villa_goods(q[2]))

## 花桶、满墙的钟、绿邮筒
func _villa_goods(what: String) -> void:
	match what:
		"鲜 花":
			for k in 6:
				at(Vector3(-1.2 + k * 0.5, 0.0, 0.62 + 0.16 * (k % 2)), 0.0, func() -> void:
					cyl("enamel", Vector3.ZERO, 0.13, 0.17, 0.34, 10, [Color("#6f9fb0"), Color("#d9cdb4"), Color("#b5654a")][k % 3])
					for j in 7:
						var a := j * 2.4
						ell(Vector3(sin(a) * 0.12, 0.50 + 0.03 * (j % 3), cos(a) * 0.12), Vector3.ONE * 0.065, [Color("#e0566a"), Color("#f4eee1"), Color("#f0b93a"), Color("#a86fc0")][(k + j / 3) % 4], 6, 4, "enamel")
					ell(Vector3(0, 0.40, 0), Vector3(0.16, 0.08, 0.16), Color("#5f9a4a"), 7, 4, "enamel"))
			solid(-1.45, 1.45, 0.3, 1.0, 0.6)
			for k in 4:
				ell(Vector3(-1.15 + k * 0.4, 1.35 + 0.3 * (k % 2), 0.14), Vector3(0.16, 0.16, 0.03), [Color("#e0566a"), Color("#f0b93a"), Color("#f7c0cc"), Color("#f4eee1")][k], 8, 5, "enamel")
		"钟 表":
			for k in 5:
				at(Vector3(-1.14 + (k % 3) * 0.55, 1.15 + 0.62 * (k / 3) + 0.15 * (k % 2), 0.13), 0.0, func() -> void:
					prism(arc(0, 0, 0.21, 0.21, 16, 0.0, TAU - 0.35), 0.0, 0.03, [Color("#8a5f3e"), Color("#c9a24a"), Color("#3a3f4a")][k % 3], Transform3D.IDENTITY, "enamel")
					prism(arc(0, 0, 0.16, 0.16, 14, 0.0, TAU - 0.4), 0.03, 0.035, Color("#f6f1e6"), Transform3D.IDENTITY, "flat")
					r(Vector3(0.03, 0.03, 0.04), Vector3(0.012, 0.10, 0.006), 0.0, 0.0, -0.8 - k, Color("#23202a"))
					r(Vector3(-0.02, 0.05, 0.04), Vector3(0.010, 0.13, 0.006), 0.0, 0.0, 0.3 + k, Color("#23202a")))
		"邮 政":
			at(Vector3(-0.55, 0, 0.55), 0.0, func() -> void:
				cyl("enamel", Vector3.ZERO, 0.25, 0.25, 0.12, 14, Color("#23322c"))
				cyl("enamel", Vector3(0, 0.12, 0), 0.22, 0.22, 1.05, 14, Color("#2f7a4f"))
				lathe(Vector3(0, 1.17, 0), [[0.27, 0.0], [0.24, 0.08], [0.06, 0.20], [0.0, 0.22]], Color("#2f7a4f"), 14, "enamel")
				b(-0.12, 0.12, 0.96, 1.01, 0.19, 0.235, Color("#16201c"))
				words("邮 筒", Vector3(0, 0.72, 0.235), 0.0036, Color("#ffe08a"), 22.0)
				solid(-0.28, 0.28, -0.28, 0.28, 1.3))


# ---------------------------------------------------------------- 南河沿

func _south_bank() -> void:
	# 石墩子：一溜七个，高高低低
	at(pt([32.0, -18.75]), 0.075, func() -> void:
		for k in 7:
			var h := 0.42 + 0.10 * ((k * 2) % 3)
			lathe(Vector3(-3.0 + k * 1.0, 0, 0), [[0.25, 0.0], [0.27, h * 0.5], [0.24, h], [0.12, h + 0.07], [0.0, h + 0.08]], Color("#c9bda6"), 12, "stone")
		solid(-3.3, 3.3, -0.28, 0.28, 0.6))
	willow(pt([13.4, -18.1]), 1.0, Vector3.ZERO, 2.3)
	willow(pt([24.0, -18.6]), 0.9, Vector3.ZERO, 2.3)
	willow(pt([41.4, -20.4]), 1.0, Vector3.ZERO, 2.3)
	for q: Array in [[9.6, -17.9], [19.0, -18.5], [28.0, -18.9], [37.6, -19.8]]:
		_pearl_lamp(pt(q))
	for q: Array in [[16.2, -18.2], [21.6, -18.6], [39.4, -20.0]]:
		at(pt(q), 0.07, func() -> void: _bench_long(Vector3(0, 0, 0.1), 1.8))
	# 泊着的两条画舫：一条挂着灯笼
	for q: Array in [[[16.0, -12.2], 0.06, Color("#8a3f3a")], [[33.0, -13.6], 0.10, Color("#3f6f62")]]:
		at(pt(q[0], -1.55), q[1], func() -> void: _pleasure_boat(q[2]))
	# 河沿尽头：一堵矮墙，画着一条大鲤鱼，墙后头几棵树
	by([43.0, -24.6], [43.0, -19.1], 2.75, [38, -21], func() -> void:
		bx("lime", -2.3, 2.3, 0.35, 1.85, 0.0, 0.012)
		bx("flat", -2.2, 2.2, 0.42, 1.78, 0.012, 0.016, Color("#8fc9cf"))
		prism([Vector2(-0.9, 1.1), Vector2(-0.3, 1.45), Vector2(0.6, 1.38), Vector2(1.15, 1.1), Vector2(0.6, 0.82), Vector2(-0.3, 0.75)], 0.016, 0.022, Color("#e0662e"), Transform3D.IDENTITY, "flat")
		prism([Vector2(-0.85, 1.1), Vector2(-1.55, 1.5), Vector2(-1.35, 1.1), Vector2(-1.55, 0.7)], 0.016, 0.022, Color("#d9485f"), Transform3D.IDENTITY, "flat")
		prism(arc(0.78, 1.18, 0.07, 0.07, 10, 0.0, TAU - 0.6), 0.022, 0.026, Color("#23202a"), Transform3D.IDENTITY, "flat")
		for k in 4:
			rod([Vector3(-2.1 + k * 1.1, 0.55 + 0.03 * k, 0.02), Vector3(-1.7 + k * 1.1, 0.62, 0.02), Vector3(-1.3 + k * 1.1, 0.55, 0.02)], 0.016, Color("#f4eee1"), 3))
	tree(pt([46.0, -22.0]), 3.3, 8.2, 2.6, "huai", 0.8)
	by([37.82, -23.74], [42.06, -24.06], 2.1, [40, -20], func() -> void:
		_climb(Vector3(0.0, 2.2, 0.10), 1.7, 0.7, 110)
		_climb(Vector3(0.1, 2.9, -0.02), 1.9, 0.24, 70)
		small(func() -> void: prop("pots_row", Vector3(-1.0, 0, 0.26), 0.0, 0.85)))
	by([3.1, -21.66], [7.85, -21.94], 3.6, [5, -19], func() -> void:
		_climb(Vector3(0.0, 2.2, 0.10), 0.9, 0.6, 70)
		small(func() -> void: prop("pots_row", Vector3(0.0, 0, 0.26), 0.0, 0.85)))
	_bunting(pt([28.0, -18.9], 4.0), pt([19.0, -18.5], 4.0), 0.5)
	_bunting(pt([28.0, -18.9], 4.0), pt([37.6, -19.8], 4.0), 0.5)
	# 一辆等客的三轮、一辆红轿车
	at(pt([20.2, -22.6]), 0.0, func() -> void:
		_bike_plain(Vector3(0, 0, 0), 0.1, Color("#2b2f38"), true)
		solid(-0.9, 0.9, -0.3, 0.3, 1.0))


## 画舫：平底船，四根柱子撑着翘角的顶，檐下一排红灯笼
func _pleasure_boat(col: Color) -> void:
	prism([Vector2(-3.4, 0.55), Vector2(-2.7, 0.0), Vector2(2.7, 0.0), Vector2(3.4, 0.55), Vector2(2.9, 0.50), Vector2(-2.9, 0.50)], -0.95, 0.95, col, Transform3D.IDENTITY, "enamel")
	bx("wood", -2.9, 2.9, 0.44, 0.52, -0.95, 0.95)
	for x: float in [-1.8, 0.0, 1.8]:
		for z: float in [-0.8, 0.8]:
			rod([Vector3(x, 0.5, z), Vector3(x, 2.1, z)], 0.045, Color("#a8383a"), 5)
	for s: float in [1.0, -1.0]:
		quad("patina", Vector3(-2.5, 2.05, s * 1.15), Vector3(2.5, 2.05, s * 1.15), Vector3(2.1, 2.72, 0), Vector3(-2.1, 2.72, 0), Vector3(0, 0.86, s * 0.5))
		quad("patina", Vector3(-2.1, 2.70, 0), Vector3(2.1, 2.70, 0), Vector3(2.5, 2.03, s * 1.15), Vector3(-2.5, 2.03, s * 1.15), Vector3(0, -0.86, -s * 0.5))
		for k in 5:
			ell(Vector3(-2.0 + k * 1.0, 1.80, s * 1.02), Vector3(0.14, 0.17, 0.14), Color("#ff7a4a"), 8, 6, "lamp")
	rod([Vector3(-2.2, 2.74, 0), Vector3(2.2, 2.74, 0)], 0.06, GOLD, 5)
	bx("wood", -1.6, 1.6, 0.52, 0.95, -0.75, -0.55)
	bx("wood", -0.6, 0.6, 1.0, 1.05, -0.3, 0.3)
	_add_lamp(Vector3(0, 1.7, 0), Color(1.0, 0.66, 0.40), 6.0, 1.3, 0.3)


# ---------------------------------------------------------------- 两条夹缝

func _kitchen_gap() -> void:
	# 西边是饭店后厨：冒汽的窗、排风扇、菜筐、冰块
	at(pt([33.5, -29.0]), PI * 0.5, func() -> void:
		bx("redbrick", -1.2, 1.2, 0.95, 2.5, 0.0, 0.05)
		bx("hall_up", -0.9, 0.9, 1.15, 2.25, 0.05, 0.06)
		for k in 5:
			rod([Vector3(-0.72 + k * 0.34, 2.12, 0.09), Vector3(-0.72 + k * 0.34, 1.86 - 0.05 * (k % 2), 0.09)], 0.012, Color("#8a8f92"), 3)
			ell(Vector3(-0.72 + k * 0.34, 1.74 - 0.05 * (k % 2), 0.10), Vector3(0.10, 0.09, 0.02), Color("#9a9ea2"), 8, 4, "shiny")
		for e: Array in [[-0.96, 0.96, 1.08, 1.17], [-0.96, 0.96, 2.23, 2.32], [-0.96, -0.88, 1.08, 2.32], [0.88, 0.96, 1.08, 2.32]]:
			bx("enamel", e[0], e[1], e[2], e[3], 0.05, 0.16, Color("#3f6f62"))
		bx("stone", -1.0, 1.0, 1.0, 1.08, 0.0, 0.32)
		_hood(0.0, 2.3, 2.62)
		steam(Vector3(0.0, 2.1, 0.5), 1.2, 6)
		_add_lamp(Vector3(0, 1.9, 0.7), Color(1.0, 0.78, 0.46), 5.5, 1.7, 0.7)
		prism(arc(2.1, 2.6, 0.38, 0.38, 16, 0.0, TAU - 0.4), 0.0, 0.14, Color("#6a7278"), Transform3D.IDENTITY, "enamel")
		for k in 5:
			r(Vector3(2.1, 2.6, 0.16), Vector3(0.62, 0.10, 0.02), 0.0, 0.0, PI * k / 5.0, Color("#3a3f4a"))
		for k in 3:
			at(Vector3(-2.4, k * 0.34, 0.36), 0.06 * k, func() -> void: _crate([Color("#2f7a5b"), Color("#c9473c"), Color("#d9a23c")][k]))
		for k in 2:      # 送来的冰块
			bx("glass_far", 1.5 + k * 0.55, 2.0 + k * 0.55, 0.0, 0.34, 0.14, 0.62, Color(0.9, 0.95, 1.0))
		prop("cabbage_pile", Vector3(-1.1, 0, 0.34), 0.0, 0.7)
		solid(-2.9, -0.5, 0.05, 0.66, 1.0)
		solid(1.45, 2.65, 0.05, 0.66, 0.5))
	at(pt([33.5, -32.2]), PI * 0.5, func() -> void:
		_leaf(0.0, 1.0, 2.3, Color("#3f6f62"), false)
		bx("enamel", -0.55, 0.55, 2.5, 2.9, 0.0, 0.05, Color("#f4eee1"))
		words("后厨重地", Vector3(0, 2.7, 0.06), 0.0040, Color("#a8323c"), 25.0))
	at(pt([33.5, -25.6]), PI * 0.5, func() -> void:
		_climb(Vector3(0, 2.4, 0.08), 0.8, 1.4, 90)
		_lamp_shade(Vector3(0.9, 3.0, 0), 0.0))
	# 东边是商场的侧墙：空调外机、落水管、一张张小广告
	at(pt([37.0, -30.2]), -PI * 0.5, func() -> void:
		for q: Array in (pick({"old": [], "mil": [[-2.8, 2.7], [0.2, 3.1], [2.9, 2.5]]}) as Array):      # 九十年代那边还是荒地的木板墙
			b(float(q[0]) - 0.42, float(q[0]) + 0.42, q[1], float(q[1]) + 0.62, 0.06, 0.42, Color("#dfe3de"))
			prism(arc(float(q[0]) - 0.08, float(q[1]) + 0.31, 0.24, 0.24, 14, 0.0, TAU - 0.4), 0.42, 0.44, Color("#8a9096"))
			rod([Vector3(float(q[0]) + 0.3, q[1], 0.1), Vector3(float(q[0]) + 0.3, 0.2, 0.1)], 0.025, Color("#c9ced0"), 4)
		for k in 7:
			bx("flat", -2.0 + k * 0.55, -1.62 + k * 0.55, 1.1 + 0.18 * (k % 3), 1.6 + 0.18 * (k % 3), 0.05, 0.06, [Color("#f0c65a"), Color("#e9a0a8"), Color("#f4eee1"), Color("#a9d2c4")][k % 4])
		bx("flat", -3.9, -2.6, 0.9, 2.1, 0.05, 0.06, Color("#3f9a9e"))
		words("肩 并 肩\n才 走 得 过", Vector3(-3.25, 1.5, 0.07), 0.0036, Color("#fff3d0"), 25.0))
	# 夹缝南口那两截墙：西边一张大电影海报，东边一排寻物、家教、搬家的纸条和一只奶箱
	by([33.8, -36.8], [33.8, -35.04], 0.9, [35.25, -36], func() -> void:
		_big_poster(0.0, 1.55, 1.15, 1.62, 0.07, 3)
		bx("enamel", -0.68, 0.68, 2.42, 2.50, 0.0, 0.16, Color("#3f6f62")))
	by([36.72, -36.04], [36.7, -35.04], 0.35, [35.25, -36], func() -> void:
		bx("wood", -0.72, 0.72, 0.95, 2.15, 0.05, 0.10)
		for k in 8:
			var x := -0.62 + (k % 4) * 0.32
			var y := 1.04 + (k / 4) * 0.55 + 0.05 * (k % 3)
			bx("flat", x, x + 0.25, y, y + 0.40, 0.10, 0.11, [Color("#f4eee1"), Color("#f0c65a"), Color("#e9a0a8"), Color("#a9d2c4"), Color("#f4eee1")][k % 5])
			bx("flat", x + 0.03, x + 0.20, y + 0.29, y + 0.33, 0.11, 0.113, Color("#4a3546"))
			bx("flat", x + 0.03, x + 0.16, y + 0.20, y + 0.22, 0.11, 0.113, Color("#8a7f86"))
		bx("enamel", -0.78, 0.78, 2.15, 2.27, 0.0, 0.18, Color("#a8323c")))
	# 头顶上横着的灯笼
	for y: float in [-27.0, -30.6, -33.6]:
		_wire(pt([33.5, y], 4.3), pt([37.0, y], 4.3), 0.15)
		for k in 3:
			ell(pt([34.2 + k * 1.05, y], 3.95), Vector3(0.19, 0.23, 0.19), Color("#ff6a4a"), 9, 7, "lamp")
	_add_lamp(pt([35.2, -33.0], 3.4), Color(1.0, 0.58, 0.38), 6.0, 1.4, 0.3)


func _villa_gap() -> void:
	# 从小洋楼过来的夹道：两边藤，一盏灯，拐过来豁然看见影院
	by([-12.32, -29.95], [-6.07, -30.03], 3.0, [-9, -33], func() -> void:
		_climb(Vector3(0.0, 2.2, 0.10), 2.0, 0.7, 130)
		_climb(Vector3(0.1, 2.9, -0.02), 2.3, 0.24, 80))
	by([-2.24, -29.42], [-1.69, -34.43], 2.5, [-5, -32], func() -> void:
		bx("lime", -1.3, 1.3, 1.0, 2.1, 0.0, 0.012)
		words("影院由此向南", Vector3(0, 1.72, 0.02), 0.0070, Color("#a8323c"), 45.0)
		prism([Vector2(0.9, 1.15), Vector2(0.9, 1.45), Vector2(-0.4, 1.45), Vector2(-0.4, 1.55), Vector2(-0.9, 1.30), Vector2(-0.4, 1.05), Vector2(-0.4, 1.15)], 0.012, 0.016, Color("#a8323c"), Transform3D.IDENTITY, "flat")
		_lamp_shade(Vector3(0, 2.5, 0), 0.0))
	tree(pt([-4.6, -28.2]), 3.2, 7.8, 2.2, "huai", 0.7)


# ---------------------------------------------------------------- 影院后街

func _back_street() -> void:
	var north := [[-0.75, -63.85], [18.75, -63.85]]
	var south := [[-0.75, -68.15], [20.0, -68.15]]
	var south2 := [[18.8, -68.35], [33.72, -68.35]]
	# 馄饨挑子：一头火、一头柜，扁担横着，锅开着；两张矮桌，一块油布棚
	by(south[0], south[1], 4.3, [4, -66], func() -> void:
		at(Vector3(0, 0, 0.62), 0.0, func() -> void:
			bx("wood", -1.25, -0.55, 0.05, 0.85, -0.3, 0.3)
			cyl("metal", Vector3(-0.9, 0.85, 0), 0.30, 0.33, 0.24, 16)
			cyl("flat", Vector3(-0.9, 1.06, 0), 0.29, 0.29, 0.01, 14, Color("#f0e2c0"))
			for k in 5:
				ell(Vector3(-0.9 + 0.16 * sin(k * 2.4), 1.08, 0.16 * cos(k * 2.4)), Vector3(0.06, 0.03, 0.05), Color("#fff6e6"), 6, 4, "enamel")
			bx("lamp", -1.05, -0.75, 0.18, 0.40, 0.30, 0.31, Color("#ff8a3a"))
			bx("wood", 0.55, 1.25, 0.05, 1.0, -0.3, 0.3)
			for k in 3:
				bx("enamel", 0.60, 1.20, 0.14 + k * 0.28, 0.36 + k * 0.28, 0.30, 0.32, Color("#8a5f3e"))
			for k in 4:
				cyl("enamel", Vector3(0.68 + k * 0.15, 1.0, 0.1), 0.05, 0.085, 0.07, 10, Color("#4c7391"))
			for s: float in [-1.0, 1.0]:
				rod([Vector3(s * 0.9, 0.9, -0.28), Vector3(s * 0.8, 1.85, -0.1)], 0.02, WOOD_L, 4)
			rod([Vector3(-1.5, 1.80, -0.1), Vector3(0, 1.92, -0.1), Vector3(1.5, 1.80, -0.1)], 0.035, WOOD_L, 6)
			lantern(Vector3(1.45, 1.55, -0.1), 0.8, Color("#e8a04a"))
			steam(Vector3(-0.9, 1.15, 0), 1.3, 7)
			_add_lamp(Vector3(-0.2, 1.7, 0.6), Color(1.0, 0.68, 0.36), 6.5, 2.0, 0.6)
			halo(Vector3(-0.9, 1.1, 0.3), 1.0, Color(1.0, 0.66, 0.36), 0.5)
			solid(-1.35, 1.35, -0.35, 0.35, 1.0))
		for x: float in [-2.3, 2.3]:
			rod([Vector3(x, 0, 1.15), Vector3(x, 2.5, 1.15)], 0.03, WOOD_L, 5)
		r(Vector3(0, 2.66, 0.66), Vector3(5.0, 0.04, 1.42), 0.0, 0.30, 0.0, Color("#5f86a0"))
		for k in 9:
			tri("flat", Vector3(-2.45 + k * 0.545, 2.46, 1.35), Vector3(-1.95 + k * 0.545, 2.46, 1.35), Vector3(-2.2 + k * 0.545, 2.24, 1.35), Vector3.BACK, [Color("#f4eee1"), Color("#5f86a0")][k % 2])
		words("馄 饨", Vector3(0, 2.12, 0.02), 0.0100, Color("#c9352c"), 45.0))
	for x: float in [7.4, 9.0]:
		at(pt([x, -67.35]), 0.0, func() -> void:
			_table(Vector3.ZERO, 0.0)
			solid(-0.4, 0.4, -0.4, 0.4, 0.7))
	by(south[0], south[1], 10.2, [10, -66], func() -> void: _say(0.0, "小心火烛", Color("#b3483c"), 2.6))
	by(south[0], south[1], 14.0, [14, -66], func() -> void:
		_climb(Vector3(0.0, 2.2, 0.10), 1.8, 0.7, 120)
		_climb(Vector3(0.1, 2.9, -0.02), 2.0, 0.24, 80))
	by(south[0], south[1], 17.6, [17, -66], func() -> void: _film_posters())
	by(south2[0], south2[1], 4.4, [23, -66], func() -> void:
		_yard_door("后街 12", Color("#3f6f62"), true))
	by(south2[0], south2[1], 7.6, [26, -66], func() -> void:
		_climb(Vector3(0.0, 2.2, 0.10), 1.3, 0.7, 90)
		_climb(Vector3(0.1, 2.9, -0.02), 1.5, 0.24, 60)
		small(func() -> void: prop("pots_row", Vector3(0.0, 0, 0.26), 0.0, 0.85)))
	# 影院那面墙
	by(north[0], north[1], 3.4, [3, -66], func() -> void:
		_climb(Vector3(0.0, 2.1, 0.10), 1.8, 0.8, 130)
		_climb(Vector3(0.1, 2.9, -0.02), 2.0, 0.24, 80))
	by(north[0], north[1], 7.2, [7, -66], func() -> void: _big_poster(0.0, 1.6, 2.4, 1.7, 0.12, 3))
	by(north[0], north[1], 16.6, [16, -66], func() -> void:
		_lamp_shade(Vector3(0, 2.5, 0), 0.0)
		small(func() -> void: prop("trash_bins", Vector3(0.6, 0, 0.42), 0.0, 0.95))
		solid(-0.1, 1.3, 0.1, 0.8, 1.1))
	# 百货后身的收货口
	at(pt([26.0, -63.2]), 0.0, func() -> void:
		bx("enamel", -1.5, 1.5, 0.0, 2.9, 0.0, 0.08, Color("#6f8a94"))
		for k in 11:
			bx("enamel", -1.44, 1.44, 0.10 + k * 0.25, 0.30 + k * 0.25, 0.08, 0.11, Color("#8fa9b0"))
		bx("enamel", -1.0, 1.0, 3.05, 3.5, 0.0, 0.06, Color("#2f5f5a"))
		words("收 货 处", Vector3(0, 3.27, 0.07), 0.0070, Color("#fff3d0"), 45.0)
		_lamp_shade(Vector3(1.9, 3.1, 0), 0.0)
		for k in 5:
			at(Vector3(-1.9 + (k % 2) * 0.1 - 0.5 * float(k / 3), (k % 3) * 0.42, 0.45), 0.08 * k, func() -> void: b(-0.30, 0.30, 0.0, 0.40, -0.25, 0.25, Color("#c9a06a")))
		solid(-2.9, -1.5, 0.1, 0.8, 1.2)
		small(func() -> void: prop("hand_truck", Vector3(1.9, 0, 0.4), 0.3, 1.0)))
	# 墙外头探进来的树、横着的一串灯笼
	for q: Array in [[9.0, -71.6, 8.8], [17.0, -72.0, 8.2], [25.4, -71.4, 8.6]]:
		tree(pt([q[0], q[1]]), 3.5, q[2], 2.8, "huai", 0.8)
	for x: float in [1.0, 6.6, 20.0]:
		_wire(pt([x, -63.85], 3.3), pt([x, -68.15], 3.3), 0.2)
		for k in 4:
			ell(pt([x, -64.5 - k * 1.02], 2.95), Vector3(0.18, 0.22, 0.18), Color("#ff7a4a"), 9, 7, "lamp")
