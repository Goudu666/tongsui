extends "res://scripts/town3d/town_tongzi.gd"
## 第 6 块的南头（docs/TOWN3D.md）：火车站、站前广场、站台。黄墙红顶的老站房，当中一只大钟；绿皮车停在站台边上，车窗里有人。

const ST_Y := 20.25        ## 站房正中（平面图 y）
const ST_F := 5.0          ## 半深
const ST_L := 21.5
const TRACK := 147.0       ## 车帮子在哪（平面图 x）
const ST_WALL := "ochre"
const TRAIN_GREEN := Color("#2f6b4c")
const TRAIN_YELLOW := Color("#f0c24a")

static func in_station(w: Dictionary) -> bool:
	var m := _mid(w)
	return (m.x > 142.0 and m.y < 31.0) or (Rect2(111.0, 7.5, 21.5, 24.0).has_point(m) and m.y > 0.0 and float(w["高"]) < 2.5)


func station() -> void:
	_station_house()
	_platform()
	_train()
	_square_walls6()
	_square_front()


# ---------------------------------------------------------------- 站房

func _station_house() -> void:
	var h := 7.8
	at(pt([137.0, ST_Y]), 0.0, func() -> void:
		at(Vector3(-ST_F, 0, 0), -PI * 0.5, func() -> void: _station_face(h))
		at(Vector3(ST_F, 0, 0), PI * 0.5, func() -> void: _station_back(h))
		for s: float in [0.0, PI]:
			at(Vector3(0, 0, 0), s, func() -> void:
				at(Vector3(0, 0, ST_L * 0.5), 0.0, func() -> void:
					var it: Array = [["pipe", -4.5], ["ivy", 3.2, 2.2, 1.4, 2.2, 140]]
					it += _sash_holes(-4.6, 4.6, 3, 1.2, 1.3, 2.0) + _sash_holes(-4.6, 4.6, 3, 4.7, 1.3, 1.8)
					face(ST_F * 2.0, h, ST_WALL, it, true, false)
					_sash_row(-4.6, 4.6, 3, 1.2, 1.3, 2.0, WORKS_RED)
					_sash_row(-4.6, 4.6, 3, 4.7, 1.3, 1.8, WORKS_RED)
					_station_trim(ST_F * 2.0, h)))
		bx("cellar", -0.6, ST_F - 0.31, 0.0, h, -ST_L * 0.5 + 0.3, ST_L * 0.5 - 0.3)
		for s: float in [-1.0, 1.0]:
			bx("cellar", -ST_F + 0.31, -0.6, 0.0, h, minf(s * 4.9, s * (ST_L * 0.5 - 0.3)), maxf(s * 4.9, s * (ST_L * 0.5 - 0.3)))
		bx("cellar", -ST_F + 0.31, -0.6, 4.6, h, -4.9, 4.9)
		# 红瓦大顶，中间高起来的一座小楼
		at(Vector3.ZERO, 0.0, func() -> void: hipped(ST_F * 2.0, ST_L, h, 2.6)))


func _station_trim(w: float, h: float) -> void:
	bx("dado", -w * 0.5, w * 0.5, 0.0, 0.9, 0.0, 0.05)
	bx("stone", -w * 0.5, w * 0.5, 0.9, 0.98, 0.0, 0.09)
	bx("ivory", -w * 0.5, w * 0.5, 3.95, 4.2, 0.0, 0.12)
	bx("ivory", -w * 0.5 - 0.15, w * 0.5 + 0.15, h - 0.42, h - 0.1, 0.0, 0.26)
	bx("ivory", -w * 0.5 - 0.25, w * 0.5 + 0.25, h - 0.1, h + 0.06, 0.0, 0.42)


## 朝广场的正脸：当中五间往上拔高，圆拱大窗、一只大钟；底下三扇门开着，看得见候车厅。门左边车次牌，右边售票窗口
func _station_face(h: float) -> void:
	var l := ST_L
	var holes: Array = [Rect2(-1.45, -0.1, 2.9, 3.3)]
	for x: float in [2.25, 3.75]:
		holes.append(Rect2(x - 0.55, 1.15, 1.1, 1.25))
	for s: float in [-1.0, 1.0]:
		for k in 2:
			holes.append(Rect2(s * (6.4 + k * 2.6) - 0.7, 1.2, 1.4, 2.1))
			holes.append(Rect2(s * (6.4 + k * 2.6) - 0.7, 4.7, 1.4, 1.9))
	for k in 5:
		holes.append(Rect2(-3.2 + k * 1.6 - 0.55, 4.75, 1.1, 2.3))
	wall(ST_WALL, -l * 0.5, l * 0.5, 0.0, h, 0.0, 0.30, holes)
	for s: float in [-1.0, 1.0]:
		for k in 2:
			for q: Array in [[1.2, 2.1], [4.7, 1.9]]:
				_zx_sash(s * (6.4 + k * 2.6), q[0], 1.4, q[1], WORKS_RED, 2 if k == 1 else 0)
				bx("ivory", s * (6.4 + k * 2.6) - 0.85, s * (6.4 + k * 2.6) + 0.85, float(q[0]) - 0.12, q[0], -0.02, 0.14)
				bx("ivory", s * (6.4 + k * 2.6) - 0.82, s * (6.4 + k * 2.6) + 0.82, float(q[0]) + float(q[1]), float(q[0]) + float(q[1]) + 0.16, -0.02, 0.08)
	for sg: Array in [[-l * 0.5, -1.6], [1.6, l * 0.5]]:
		bx("dado", sg[0], sg[1], 0.0, 0.9, 0.0, 0.05)
		bx("stone", sg[0], sg[1], 0.9, 0.98, 0.0, 0.09)
	bx("ivory", -l * 0.5 - 0.25, l * 0.5 + 0.25, h - 0.1, h + 0.06, 0.0, 0.42)
	# 当中拔高的一块：壁柱、长窗、三角山花、大钟
	for k in 6:
		var x := -4.0 + k * 1.6
		bx("ivory", x - 0.17, x + 0.17, 3.95, 7.55, 0.0, 0.20)
		bx("ivory", x - 0.24, x + 0.24, 7.4, 7.6, 0.0, 0.28)
	for k in 5:
		var x := -3.2 + k * 1.6
		_zx_sash(x, 4.75, 1.1, 2.3, WORKS_RED, 2 if k % 2 == 0 else 0)
		prism(arc(x, 7.05, 0.66, 0.34, 10), 0.0, 0.10, Color.WHITE, Transform3D.IDENTITY, "ivory")
	bx(ST_WALL, -4.4, 4.4, h, 9.1, -0.30, 0.06)
	bx("ivory", -4.6, 4.6, 7.6, 7.95, 0.0, 0.34)
	bx("ivory", -4.6, 4.6, 9.1, 9.28, -0.34, 0.30)
	prism([Vector2(-4.5, 9.28), Vector2(4.5, 9.28), Vector2(1.7, 10.9), Vector2(-1.7, 10.9)], -0.30, 0.06, Color.WHITE, Transform3D.IDENTITY, ST_WALL)
	for q: Array in [[Vector3(-4.6, 9.3, 0), Vector3(-1.7, 11.0, 0)], [Vector3(-1.75, 11.0, 0), Vector3(1.75, 11.0, 0)], [Vector3(1.7, 11.0, 0), Vector3(4.6, 9.3, 0)]]:
		var c: Vector3 = (q[0] + q[1]) * 0.5
		var d: Vector3 = q[1] - q[0]
		r(c, Vector3(d.length() + 0.1, 0.16, 0.55), 0.0, 0.0, atan2(d.y, d.x), Color.WHITE, "ivory")
	_disc("ivory", Vector3(0, 9.95, 0.10), 0.98, Color.WHITE, 30)
	_clock_face(Vector3(0, 9.95, 0.14), 0.78, 10.0, 10.0)
	halo(Vector3(0, 9.95, 0.4), 1.5, Color(1.0, 0.84, 0.56), 0.5)
	# 站名：三个大红字立在檐口上头，夜里亮
	for k in 3:
		var x := -2.3 + k * 2.3
		if era == "now":      # 现在一个字一只红灯箱，字是白的
			_lit_mats()
			bx("shiny", x - 0.74, x + 0.74, 7.94, 9.06, 0.06, 0.22, Color("#b4babd"))
			bx("metro_lit", x - 0.68, x + 0.68, 8.0, 9.0, 0.22, 0.23, Color("#d8352c"))
			halo(Vector3(x, 8.5, 0.6), 1.2, Color(1.0, 0.36, 0.30), 0.4)
			words("河口站"[k], Vector3(x, 8.5, 0.26), 0.0170, Color("#fffaf0"), 140.0).shaded = false
		else:
			bx("enamel", x - 0.66, x + 0.66, 7.98, 9.0, 0.06, 0.10, Color("#f4e7c6"))
			words("河口站"[k], Vector3(x, 8.5, 0.13), 0.0170, Color("#c9352c"), 120.0)
	_station_hall()
	# 挑出来的大雨棚，底下一溜灯
	bx("concrete", -5.2, 5.2, 3.42, 3.62, 0.0, 2.5)
	bx("enamel", -5.25, 5.25, 3.36, 3.72, 2.5, 2.58, WORKS_RED)
	if era == "now":
		_led(Vector3(0, 3.54, 2.68), 9.6, 0.34, "团结　文明　平安到家　进站请提前准备好车票和身份证　", 0.0056, Color("#ff6a4a"))
	else:
		words("团 结 · 文 明 · 平 安 到 家", Vector3(0, 3.54, 2.60), 0.0052, Color("#ffe9b0"), 50.0)
	for x: float in [-4.9, -1.9, 1.9, 4.9]:
		lathe(Vector3(x, 0.0, 2.2), [[0.19, 0.0], [0.19, 0.18], [0.12, 0.26], [0.10, 3.15], [0.18, 3.42]], Color("#4f7a6c"), 12, "enamel")
		solid(x - 0.18, x + 0.18, 2.02, 2.38, 3.4)
	for k in 6:
		ell(Vector3(-4.2 + k * 1.68, 3.38, 1.2), Vector3(0.16, 0.07, 0.16), Color("#fff0cc"), 10, 5, "lamp")
	_add_lamp(Vector3(-3.0, 3.1, 1.5), Color(1.0, 0.82, 0.54), 7.5, 1.6, 0.2)
	_add_lamp(Vector3(3.0, 3.1, 1.5), Color(1.0, 0.82, 0.54), 7.5, 1.6, 0.2)
	_board_trains()
	_ticket_windows()


## 门里头的候车厅：长条椅、剪票口的铁栏杆、尽头亮着的窗
func _station_hall() -> void:
	var bk := -4.2
	for s: float in [-1.0, 1.0]:
		bx("hall_low", s * 4.9 - 0.05, s * 4.9 + 0.05, 0.0, 1.3, bk, -0.3)
		bx("hall_up", s * 4.9 - 0.04, s * 4.9 + 0.04, 1.3, 4.5, bk, -0.3)
	bx("hall_low", -4.9, 4.9, 0.0, 1.3, bk - 0.1, bk)
	bx("hall_up", -4.9, 4.9, 1.3, 4.5, bk - 0.1, bk - 0.01)
	bx("hall_up", -4.9, 4.9, 4.45, 4.55, bk, -0.3)
	bx("concrete", -4.9, 4.9, 0.0, 0.05, bk, 0.0)
	for x: float in [-1.1, 1.1]:
		bx("lamp", x - 0.75, x + 0.75, 1.5, 3.2, bk, bk + 0.02, Color("#e6f2ec"))
		for k in 4:
			bx("enamel", x - 0.77 + k * 0.5, x - 0.73 + k * 0.5, 1.5, 3.2, bk + 0.02, bk + 0.05, WORKS_RED)
	bx("enamel", -1.5, 1.5, 3.4, 3.85, bk + 0.02, bk + 0.06, Color("#2f6b4c"))
	words("检 票 口", Vector3(0, 3.62, bk + 0.08), 0.0080, Color("#ffe9a8"), 40.0)
	for x: float in [-0.9, 0.9]:
		for k in 3:
			rod([Vector3(x, 0.05, bk + 0.5 + k * 0.5), Vector3(x, 1.0, bk + 0.5 + k * 0.5)], 0.02, STEEL, 4)
		rod([Vector3(x, 1.0, bk + 0.3), Vector3(x, 1.0, bk + 1.6)], 0.025, STEEL, 5)
	for s: float in [-1.0, 1.0]:
		bench_at(Vector3(s * 2.6, 0.05, bk + 1.5), 0.0, 2.2, 0.44, Color("#4f7f6e"))
		bx("wood", s * 2.6 - 1.1, s * 2.6 + 1.1, 0.5, 0.95, bk + 1.26, bk + 1.30)
	_add_lamp(Vector3(0, 3.4, bk + 2.2), Color(1.0, 0.86, 0.60), 7.0, 1.6, 0.6)
	# 门框、三扇弹簧门，中间那扇大敞着
	for e: Array in [[-1.45, 1.45, 3.1, 3.2], [-1.45, -1.35, 0.0, 3.2], [1.35, 1.45, 0.0, 3.2], [-1.45, 1.45, 2.35, 2.45]]:
		bx("enamel", e[0], e[1], e[2], e[3], -0.22, -0.10, WORKS_RED)
	bx("glass", -1.35, 1.35, 2.45, 3.1, -0.17, -0.16, Color(0.4, 0.6, 0.95))
	for s: float in [-1.0, 1.0]:
		at(Vector3(s * 1.35, 0, -0.18), s * 1.25, func() -> void:
			var x0 := minf(0.0, -s * 0.9)
			for e: Array in [[x0, x0 + 0.9, 0.05, 0.6], [x0, x0 + 0.9, 2.25, 2.35], [x0, x0 + 0.1, 0.05, 2.35], [x0 + 0.8, x0 + 0.9, 0.05, 2.35], [x0, x0 + 0.9, 1.1, 1.18]]:
				bx("enamel", e[0], e[1], e[2], e[3], -0.025, 0.025, WORKS_RED)
			bx("shiny", x0 + 0.05, x0 + 0.85, 0.98, 1.05, -0.05, 0.05, GOLD))


## 车次牌：一排排翻牌子，红字是晚点
func _board_trains() -> void:
	at(Vector3(-3.35, 0, 0.06), 0.0, func() -> void:
		if era == "now":
			_board_lit()
			return
		bx("wood", -1.45, 1.45, 1.15, 3.20, 0.0, 0.10)
		bx("enamel", -1.38, 1.38, 2.84, 3.13, 0.10, 0.13, Color("#2f6b4c"))
		words("旅 客 列 车 到 开 时 刻", Vector3(0, 2.985, 0.14), 0.0042, Color("#ffe9a8"), 30.0)
		var rows := [["车次", "开往", "开点", "站台"], ["116", "北京", "7:42", "1"], ["371", "山海关", "9:05", "1"], ["528", "海边", "10:18", "1"], ["45", "上海", "13:30", "1"], ["K27", "北方", "16:20", "晚点"], ["283", "老家", "19:55", "1"]]
		for k in 7:
			var y := 2.66 - k * 0.225
			for j in 4:
				var x: float = [-1.05, -0.32, 0.45, 1.05][j]
				var w: float = [0.56, 0.84, 0.64, 0.50][j]
				bx("flat", x - w * 0.5, x + w * 0.5, y - 0.095, y + 0.095, 0.10, 0.106, Color("#23262c") if k > 0 else Color("#4f7a6c"))
				if k > 0:
					bx("flat", x - w * 0.5, x + w * 0.5, y - 0.004, y + 0.004, 0.106, 0.108, Color("#4a4f58"))
				words(rows[k][j], Vector3(x, y, 0.112), 0.0034, Color("#f0554a") if rows[k][j] == "晚点" else (Color("#ffd66a") if k > 0 else Color("#f4eee1")), 16.0)
		bx("lamp", -1.3, 1.3, 3.22, 3.26, 0.06, 0.16, Color("#fff0cc")))


## 现在的车次屏：一整块黑屏，绿字红字自己亮
func _board_lit() -> void:
	_lit_mats()
	bx("c", -1.50, 1.50, 1.12, 3.24, 0.0, 0.10, Color("#2f343a"))
	bx("metro_lit", -1.42, 1.42, 1.20, 3.16, 0.10, 0.105, Color("#0d1416"))
	bx("metro_lit", -1.42, 1.42, 2.86, 3.16, 0.105, 0.108, Color("#1f5f9a"))
	words("出 发", Vector3(0, 3.01, 0.13), 0.0050, Color("#fffaf0"), 34.0).shaded = false
	var rows := [["G16", "北京", "7:42", "检票"], ["D371", "山海关", "9:05", "正点"], ["C528", "海边", "10:18", "正点"], ["G45", "上海", "13:30", "正点"], ["K27", "北方", "16:20", "晚点"], ["D283", "老家", "19:55", "正点"]]
	for k in 6:
		var y := 2.66 - k * 0.255
		if k % 2 == 0:
			bx("metro_lit", -1.42, 1.42, y - 0.125, y + 0.125, 0.105, 0.107, Color("#17262a"))
		for j in 4:
			words(rows[k][j], Vector3([-1.05, -0.32, 0.45, 1.05][j], y, 0.12), 0.0036, Color("#ff5f4a") if rows[k][3] == "晚点" and j == 3 else (Color("#7fe08a") if j == 3 else Color("#ffc46a")), 24.0).shaded = false


## 售票窗口：两扇小拱窗，里头亮着灯，铁栏杆，外头一道扶手把队伍隔开
func _ticket_windows() -> void:
	for q: Array in [[2.25, "售 票"], [3.75, "问 讯"]]:
		var x: float = q[0]
		bx("lamp", x - 0.55, x + 0.55, 1.15, 2.4, -0.28, -0.26, Color("#ffe2a8"))
		_head(x, 1.66, -0.25, 0.15, ["cap", "bob"][0 if x < 3.0 else 1], Color("#3f5f8f"))
		bx("stone", x - 0.70, x + 0.70, 1.03, 1.15, -0.10, 0.34)
		for k in 6:
			rod([Vector3(x - 0.46 + k * 0.184, 1.42, -0.06), Vector3(x - 0.46 + k * 0.184, 2.4, -0.06)], 0.012, BRASS, 4)
		bx("wood", x - 0.55, x + 0.55, 1.38, 1.43, -0.10, -0.02)
		for e: float in [-0.62, 0.55]:
			bx("wood", x + e, x + e + 0.07, 1.10, 2.45, -0.02, 0.06)
		bx("enamel", x - 0.62, x + 0.62, 2.48, 2.82, 0.0, 0.05, Color("#2f6b4c") if x < 3.0 else Color("#2f5f9e"))
		words(q[1], Vector3(x, 2.65, 0.06), 0.0062, Color("#ffe9a8"), 36.0)
		lathe(Vector3(x + 0.35, 1.15, 0.12), [[0.05, 0.0], [0.06, 0.12], [0.05, 0.13]], Color("#f4eee1"), 9, "enamel")
	for x: float in [1.55, 3.0]:
		for z: float in [0.55, 1.55]:
			rod([Vector3(x, 0, z), Vector3(x, 0.95, z)], 0.025, STEEL, 5)
		rod([Vector3(x, 0.95, 0.30), Vector3(x, 0.95, 1.6)], 0.028, STEEL, 6)
		solid(x - 0.04, x + 0.04, 0.3, 1.6, 0.9)


## 朝站台那面：出站口、候车室的门、行李房
func _station_back(h: float) -> void:
	var it: Array = [["double", -3.2, 2.0, 2.6, WORKS_RED], ["double", 3.2, 2.0, 2.6, WORKS_RED], ["pipe", -9.9], ["pipe", 9.9]]
	it += _sash_holes(-9.6, -5.2, 2, 1.2, 1.4, 1.9) + _sash_holes(5.2, 9.6, 2, 1.2, 1.4, 1.9) + _sash_holes(-9.6, 9.6, 7, 5.0, 1.3, 1.7)
	it.append(["gap", -0.8, 1.2, 1.6, 1.9])
	face(ST_L, h, ST_WALL, it, true, false)
	_sash_row(-9.6, -5.2, 2, 1.2, 1.4, 1.9, WORKS_RED)
	_sash_row(5.2, 9.6, 2, 1.2, 1.4, 1.9, WORKS_RED)
	_sash_row(-9.6, 9.6, 7, 5.0, 1.3, 1.7, WORKS_RED)
	_zx_sash(0.0, 1.2, 1.6, 1.9, WORKS_RED, 2)
	for sg: Array in [[-ST_L * 0.5, -4.3], [-2.1, 2.1], [4.3, ST_L * 0.5]]:
		bx("dado", sg[0], sg[1], 0.0, 0.9, 0.0, 0.05)
		bx("stone", sg[0], sg[1], 0.9, 0.98, 0.0, 0.09)
	bx("ivory", -ST_L * 0.5 - 0.25, ST_L * 0.5 + 0.25, h - 0.1, h + 0.06, 0.0, 0.42)
	for q: Array in [[-3.2, "出 站 口"], [3.2, "候 车 室"]]:
		bx("enamel", float(q[0]) - 0.9, float(q[0]) + 0.9, 2.82, 3.20, 0.02, 0.07, Color("#2f6b4c"))
		words(q[1], Vector3(q[0], 3.01, 0.08), 0.0066, Color("#ffe9a8"), 36.0)
	# 挑檐：铸铁的花牛腿托着，檐口一排木头花边
	var y := 3.75
	quad(along("rooftile"), Vector3(-10.6, y, 2.5), Vector3(10.6, y, 2.5), Vector3(10.6, y + 0.55, 0.0), Vector3(-10.6, y + 0.55, 0.0), Vector3(0, 0.97, 0.22))
	quad("wood", Vector3(-10.6, y + 0.50, 0.0), Vector3(10.6, y + 0.50, 0.0), Vector3(10.6, y - 0.05, 2.5), Vector3(-10.6, y - 0.05, 2.5), Vector3(0, -0.97, -0.22))
	bx("enamel", -10.6, 10.6, y - 0.08, y + 0.04, 2.44, 2.52, WORKS_GREEN)
	for k in 53:
		var x := -10.4 + k * 0.4
		prism([Vector2(x - 0.18, y - 0.08), Vector2(x + 0.18, y - 0.08), Vector2(x + 0.18, y - 0.22), Vector2(x, y - 0.36), Vector2(x - 0.18, y - 0.22)], 2.46, 2.49, Color("#f0e6cc"))
	for k in 6:
		var x := -10.2 + k * 4.08
		rod([Vector3(x, 2.4, 0.05), Vector3(x, 2.75, 0.75), Vector3(x, 3.35, 1.5), Vector3(x, y - 0.05, 2.4)], 0.05, WORKS_GREEN, 6)
		rod([Vector3(x, y + 0.28, 0.05), Vector3(x, y, 2.4)], 0.045, WORKS_GREEN, 5)
		var ring: Array = []
		for q in 13:
			ring.append(Vector3(x, 3.45 + sin(TAU * q / 12.0) * 0.27, 0.62 + cos(TAU * q / 12.0) * 0.27))
		rod(ring, 0.022, WORKS_GREEN, 4)
	for x: float in [-6.2, 0.0, 6.2]:
		rod([Vector3(x, y + 0.2, 1.4), Vector3(x, y - 0.3, 1.4)], 0.010, IRON, 3)
		lathe(Vector3(x, y - 0.44, 1.4), [[0.22, 0.0], [0.16, 0.08], [0.04, 0.16]], Color("#4f6b60"), 12, "enamel")
		ell(Vector3(x, y - 0.43, 1.4), Vector3.ONE * 0.06, Color("#ffe6b0"), 7, 5, "lamp")
		_add_lamp(Vector3(x, y - 0.6, 1.6), Color(1.0, 0.80, 0.50), 7.0, 1.4)
		halo(Vector3(x, y - 0.43, 1.4), 0.7, Color(1.0, 0.74, 0.42), 0.8)
	# 双面的站台钟
	rod([Vector3(0.0, 4.9, 0.0), Vector3(0.0, 4.9, 1.0)], 0.03, IRON, 5)


# ---------------------------------------------------------------- 站台

func _platform() -> void:
	slab("walk", PackedVector2Array([Vector2(142.1, -33.0), Vector2(TRACK - 0.1, -33.0), Vector2(TRACK - 0.1, -1.5), Vector2(142.1, -1.5)]), 0.008)
	bx("stone", TRACK - 0.45, TRACK - 0.05, 0.0, 0.03, -33.0, -1.5)
	bx("flat", 144.30, 144.44, 0.010, 0.016, -31.4, -3.2, Color("#f8f4e8"))      # 白线
	small(func() -> void:
		for k in 24:      # 盲道那么宽的一条黄砖
			bx("flat", 144.50, 144.86, 0.010, 0.015, -31.2 + k * 1.17, -30.15 + k * 1.17, Color("#dcae4c")))
	for y: float in [7.0, 16.0, 27.0]:
		at(pt([143.5, y], 0.02), 0.0, func() -> void:
			var t := words("请站在白线以内", Vector3.ZERO, 0.0044, Color("#f8f4e8"), 14.0)
			t.rotation = Vector3(-PI * 0.5, PI * 0.5, 0))
	# 站名牌：两根水泥腿，当中本站，两头上一站、下一站
	at(pt([146.35, 24.0]), -PI * 0.5, func() -> void:
		for s: float in [-1.15, 1.15]:
			bx("concrete", s - 0.10, s + 0.10, 0.0, 2.35, -0.09, 0.09)
		for s: float in [0.0, PI]:
			at(Vector3.ZERO, s, func() -> void:
				bx("enamel", -1.55, 1.55, 1.05, 2.15, 0.09, 0.13, Color("#f8f4e8"))
				bx("enamel", -1.55, 1.55, 1.05, 1.36, 0.13, 0.135, Color("#2f5f9e"))
				words("河 口", Vector3(0, 1.78, 0.14), 0.0150, Color("#23202a"), 60.0)
				words("老 厂", Vector3(-1.02, 1.205, 0.14), 0.0054, Color("#f8f4e8"), 30.0)
				words("北 边", Vector3(1.02, 1.205, 0.14), 0.0054, Color("#f8f4e8"), 30.0)
				words("HEKOU", Vector3(0, 1.205, 0.14), 0.0044, Color("#ffe9a8"), 26.0))
		solid(-1.6, 1.6, -0.15, 0.15, 2.2))
	# 长椅、暖壶、等车的行李、小推车
	for y: float in [12.4, 19.0]:
		at(pt([142.75, y]), PI * 0.5, func() -> void:
			_bench_long(Vector3.ZERO, 2.0)
			bx("wood", -1.0, 1.0, 0.62, 0.90, -0.20, -0.15))
	small(func() -> void:
		prop("suitcase", pt([143.3, 11.0]), 0.6)
		prop("suitcase_old", pt([142.85, 20.6]), -0.4))
	at(pt([146.0, 9.0]), -PI * 0.5, _snack_cart)
	# 两头的灯、信号机、一块「前方到站」
	for y: float in [5.2, 30.2]:
		_pearl_lamp(pt([145.6, y]))
	at(pt([146.3, 3.9]), 0.0, func() -> void:
		pole(Vector3.ZERO, 0.07, 4.6, Color("#f4eee1"), 0.07, 8)
		for s: float in [0.0, PI]:
			at(Vector3.ZERO, s, func() -> void:
				bx("c", -0.24, 0.24, 3.6, 4.9, 0.05, 0.16, Color("#23202a"))
				ell(Vector3(0, 4.60, 0.17), Vector3(0.14, 0.14, 0.04), Color("#3fe08a"), 10, 6, "lamp")
				ell(Vector3(0, 3.95, 0.17), Vector3(0.14, 0.14, 0.04), Color("#5a2a2a"), 10, 6))
		solid(-0.1, 0.1, -0.1, 0.1, 4.5))
	# 站台两头的矮墙、木栅栏
	for y: float in [3.0, 31.5]:
		at(pt([144.7, y]), 0.0, func() -> void:
			bx("redbrick", -2.3, 2.2, 0.0, 1.0, -0.12, 0.12)
			bx("stone", -2.35, 2.25, 1.0, 1.1, -0.17, 0.17)
			for k in 15:
				var x := -2.15 + k * 0.30
				prism([Vector2(x - 0.07, 1.1), Vector2(x + 0.07, 1.1), Vector2(x + 0.07, 1.92), Vector2(x, 2.04), Vector2(x - 0.07, 1.92)], -0.02, 0.02, Color("#f4eee1"))
			for v: float in [1.3, 1.7]:
				bx("c", -2.25, 2.2, v, v + 0.07, -0.05, -0.02, Color("#e0d6c0")))
	# 站房南北两头接着的木栅栏
	for q: Array in [[6.25, 6.5], [31.25, 0.5]]:
		at(pt([142.4, q[0]]), PI * 0.5, func() -> void:
			var w: float = q[1]
			bx("redbrick", -w * 0.5, w * 0.5, 0.0, 1.0, -0.12, 0.12)
			bx("stone", -w * 0.5, w * 0.5, 1.0, 1.1, -0.17, 0.17)
			for k in int(w / 0.30):
				var x := -w * 0.5 + 0.15 + k * 0.30
				prism([Vector2(x - 0.07, 1.1), Vector2(x + 0.07, 1.1), Vector2(x + 0.07, 1.92), Vector2(x, 2.04), Vector2(x - 0.07, 1.92)], -0.02, 0.02, Color("#f4eee1"))
			for v: float in [1.3, 1.7]:
				bx("c", -w * 0.5, w * 0.5, v, v + 0.07, -0.05, -0.02, Color("#e0d6c0")))
	_rail_side()


## 站台上推来推去的小车：烧鸡、汽水、茶叶蛋，一顶小布棚
func _snack_cart() -> void:
	bx("enamel", -0.75, 0.75, 0.42, 0.98, -0.36, 0.36, Color("#f4eee1"))
	bx("enamel", -0.75, 0.75, 0.52, 0.88, 0.36, 0.37, Color("#c9352c"))
	words("站 台 食 品", Vector3(0, 0.70, 0.38), 0.0054, Color("#ffe9a8"), 24.0)
	for x: float in [-0.5, 0.5]:
		at(Vector3(x, 0.20, 0.30), 0.0, func() -> void: prism(arc(0, 0, 0.20, 0.20, 12, 0.0, TAU - 0.4), 0.0, 0.05, IRON))
	for q: Array in [[-0.70, -0.3], [0.70, -0.3], [-0.70, 0.3], [0.70, 0.3]]:
		rod([Vector3(q[0], 0.98, q[1]), Vector3(q[0], 2.0, q[1])], 0.018, STEEL, 4)
	for k in 6:
		bx("flat", -0.84 + k * 0.28, -0.56 + k * 0.28, 2.0, 2.05, -0.48, 0.48, Color("#c9352c") if k % 2 else Color("#f4eee1"))
		bx("flat", -0.84 + k * 0.28, -0.56 + k * 0.28, 1.84, 2.0, 0.46, 0.48, Color("#c9352c") if k % 2 else Color("#f4eee1"))
	small(func() -> void:
		for k in 5:
			lathe(Vector3(-0.55 + k * 0.13, 0.98, 0.18), [[0.035, 0.0], [0.035, 0.14], [0.014, 0.20], [0.016, 0.24]], [Color("#e8862e"), Color("#7fb89a")][k % 2], 7, "shiny")
		for k in 3:
			ell(Vector3(0.20 + k * 0.17, 1.03, 0.05), Vector3(0.09, 0.055, 0.07), Color("#b5683a"), 8, 5))
	solid(-0.8, 0.8, -0.4, 0.45, 1.9)


## 铁道那边：碎石道床、一排电线杆顺着铁路走远、坡上的草和树
func _rail_side() -> void:
	slab("earth", PackedVector2Array([Vector2(TRACK - 0.05, -100.0), Vector2(153.2, -100.0), Vector2(153.2, 6.0), Vector2(TRACK - 0.05, 6.0)]), -0.02, Color("#8f8478"))
	quad("bank_grass", Vector3(152.6, 0.0, 6.0), Vector3(152.6, 0.0, -100.0), Vector3(158.5, 4.2, -100.0), Vector3(158.5, 4.2, 6.0), Vector3(-0.6, 0.8, 0))
	for s: float in [-0.72, 0.72]:
		bx("shiny", 148.5 + s - 0.04, 148.5 + s + 0.04, 0.0, 0.10, -100.0, -33.4, STEEL)
	small(func() -> void:
		for k in 60:
			bx("wood", 147.4, 149.6, 0.0, 0.05, -34.0 - k * 1.1, -33.72 - k * 1.1))
	var was := Vector3.ZERO
	for k in 7:
		var p := pt([152.4, 2.0 + k * 15.5])
		pole(p, 0.10, 7.4, Color("#6b5a48"), 0.07, 7)
		for y: float in [6.6, 7.05]:
			bx("wood", p.x - 0.75, p.x + 0.75, y, y + 0.09, p.z - 0.05, p.z + 0.05)
			for s: float in [-0.65, -0.3, 0.3, 0.65]:
				cyl("enamel", p + Vector3(s, y + 0.09, 0), 0.035, 0.025, 0.10, 6, Color("#e9f0ec"))
		if k > 0:
			for s: float in [-0.65, 0.65]:
				_wire(was + Vector3(s, 7.2, 0), p + Vector3(s, 7.2, 0), 0.35)
		was = p
	for q: Array in [[155.0, 4.0], [156.0, 13.0], [155.2, 24.5], [156.4, 36.0], [155.0, 49.0], [156.0, 62.0], [155.4, 77.0], [156.2, 90.0]]:
		tree(pt([q[0], q[1]]), 3.2, 8.0 + 0.5 * (int(q[1]) % 3), 2.6, "huai", 0.55)


# ---------------------------------------------------------------- 绿皮车

func _train() -> void:
	at(pt([TRACK, 17.3]), -PI * 0.5, func() -> void:
		_coach6(-14.6, -0.55, "海 边")
		_coach6(0.0, 14.05, "北 京")
		bx("c", -0.55, 0.0, 0.1, 3.0, -2.5, -0.4, Color("#26282a")))
	solids.append([pt([TRACK + 1.5, 17.0]), Vector2(1.5, 15.0), 0.0, 3.6])


## 一节硬座：墨绿的身子两道黄线，窗子半开，里头的人探头看站台
func _coach6(x0: float, x1: float, to: String) -> void:
	var g := TRAIN_GREEN
	bx("enamel", x0, x1, 0.18, 3.05, -2.9, 0.0, g)
	# 圆顶
	var cap: Array = []
	for k in 9:
		var a := PI * k / 8.0
		cap.append(Vector3(0, 3.05 + sin(a) * 0.55, -1.45 + cos(a) * 1.45))
	for k in 8:
		quad("enamel", Vector3(x0, cap[k].y, cap[k].z), Vector3(x1, cap[k].y, cap[k].z), Vector3(x1, cap[k + 1].y, cap[k + 1].z), Vector3(x0, cap[k + 1].y, cap[k + 1].z), Vector3(0, sin(PI * (k + 0.5) / 8.0), cos(PI * (k + 0.5) / 8.0)), Color("#6a7270"))
	for x: float in [x0, x1]:
		var poly: Array = []
		for k in 9:
			poly.append(Vector3(x, cap[k].y, cap[k].z))
		for k in range(1, 8):
			tri("enamel", poly[0], poly[k], poly[k + 1], Vector3(signf(x - (x0 + x1) * 0.5), 0, 0), g)
	for k in 4:
		cyl("c", Vector3(x0 + 2.2 + k * 3.3, 3.55, -1.45), 0.20, 0.16, 0.16, 9, Color("#5a6260"))
	for q: Array in [[1.02, 1.09], [1.18, 1.22], [2.42, 2.47]]:
		bx("flat", x0, x1, q[0], q[1], 0.0, 0.012, TRAIN_YELLOW)
	bx("c", x0 + 0.2, x1 - 0.2, -0.05, 0.18, -2.6, -0.25, Color("#26282a"))
	# 车门：上车的踏板放下来了
	for s: float in [x0 + 0.85, x1 - 0.85]:
		var open_ := s < (x0 + x1) * 0.5
		bx("flat", s - 0.42, s + 0.42, 0.30, 2.62, 0.0, 0.015, Color("#3a3440") if open_ else g.darkened(0.22))
		if open_:
			bx("lamp", s - 0.34, s + 0.34, 1.0, 2.5, 0.015, 0.02, Color("#f4d79a"))
			bx("enamel", s - 0.42, s - 0.36, 0.30, 2.62, 0.0, 0.5, g.darkened(0.12))
			bx("c", s - 0.40, s + 0.40, 0.16, 0.22, 0.0, 0.34, IRON)
		else:
			bx("glass", s - 0.24, s + 0.24, 1.45, 2.35, 0.015, 0.02, Color(0.3, 0.5, 0.8))
		for e: float in [-0.48, 0.48]:
			rod([Vector3(s + e, 0.85, 0.06), Vector3(s + e, 2.1, 0.06)], 0.018, TRAIN_YELLOW, 5)
	# 窗
	var n := 8
	var a0 := x0 + 1.75
	var step := (x1 - x0 - 3.5) / n
	for k in n:
		var x := a0 + (k + 0.5) * step
		var w := step * 0.5 - 0.14
		bx("enamel", x - w - 0.05, x + w + 0.05, 1.34, 2.34, 0.0, 0.03, g.darkened(0.25))
		bx("lamp", x - w, x + w, 1.40, 2.28, 0.030, 0.034, Color("#f2dcae"))
		if k % 5 != 3:
			_head(x - w * 0.42, 1.66, 0.036, 0.13, ["cap", "bob", "short", "braids"][(k + int(x0 > -1.0)) % 4], [Color("#3f7d68"), Color("#d9626f"), Color("#4c7391"), Color("#e7c96a")][k % 4])
		if k % 3 != 1:
			_head(x + w * 0.45, 1.62, 0.046, 0.12, ["braids", "short", "cap", "bob"][(k * 3) % 4], [Color("#e7c96a"), Color("#51617c"), Color("#d9626f")][k % 3])
		if k % 3 == 1:      # 窗子推上去半截
			bx("glass", x - w, x + w, 1.86, 2.28, 0.062, 0.066, Color(0.3, 0.6, 0.95))
		else:
			bx("enamel", x - w, x + w, 1.84, 1.88, 0.060, 0.072, Color("#c9cec8"))
		for s: float in [-1.0, 1.0]:      # 白窗帘拢在两边
			bx("flat", x + s * (w - 0.05) - 0.05, x + s * (w - 0.05) + 0.05, 1.42, 2.26, 0.056, 0.060, Color("#f6f1e2"))
	# 去向牌
	var c := (x0 + x1) * 0.5
	bx("enamel", c - 0.85, c + 0.85, 2.55, 2.90, 0.0, 0.04, Color("#f8f4e8"))
	words("河 口 —— " + to, Vector3(c, 2.725, 0.05), 0.0052, Color("#b3362c"), 36.0)
	# 轮子
	for s: float in [x0 + 2.0, x0 + 3.4, x1 - 3.4, x1 - 2.0]:
		at(Vector3(s, 0.08, -0.35), 0.0, func() -> void: prism(arc(0, 0, 0.30, 0.30, 12, 0.0, TAU - 0.4), 0.0, 0.10, Color("#3a3c3e")))


# ---------------------------------------------------------------- 广场

func _square_front() -> void:
	slab("walk", PackedVector2Array([Vector2(112.2, -30.8), Vector2(131.9, -30.8), Vector2(131.9, -8.2), Vector2(112.2, -8.2)]), 0.008)
	# 地铁口：从广场南墙根起来，朝北
	Mouth.build(self, pt([115.6, 12.5]), PI, {"名": "火车站", "字": "C", "色": "#E5264A", "深": 4.0})
	# 茶叶蛋炉子
	at(pt([116.9, 16.7]), 0.0, _egg_stove)
	# 行李堆
	at(pt([128.2, 12.4]), -0.5, _luggage)
	# 铁路图
	at(pt([121.0, 8.35]), PI, _rail_map)
	# 长椅朝南；旁边一棵树
	at(pt([121.0, 26.9]), 0.0, func() -> void:
		_bench_long(Vector3.ZERO, 2.4)
		bx("wood", -1.2, 1.2, 0.62, 0.92, -0.22, -0.17)
		for s: float in [-0.9, 0.9]:
			rod([Vector3(s, 0.4, -0.16), Vector3(s, 0.95, -0.21)], 0.022, IRON, 4))
	# 趴活的三轮
	at(pt([116.0, 29.6]), 0.9, func() -> void:
		prop("trike", Vector3.ZERO, 0.0, 1.0)
		solid(-0.7, 0.7, -1.2, 1.2, 1.5))
	# 进口左手那段墙：一列穿过田野的火车，还没看见车站就先知道到哪了
	by([106.35, 24.13], [111.84, 23.62], 2.75, [108, 21], func() -> void: _painted(4))
	# 公交站、长途汽车
	at(pt([113.0, 27.0]), PI * 0.5, func() -> void: _bus_stop("火车站", "4 路  8 路", "学校街  百货大楼  河沿"))
	_coach_stop()
	# 当中的花坛、花灯
	at(pt([126.9, 24.4]), 0.0, _ring_bed)
	for q: Array in [[118.6, 23.6], [126.4, 16.6]]:
		_pearl_lamp(pt(q))
	_bunting(pt([118.6, 23.6], 4.3), pt([132.0, 27.0], 6.6), 0.5)
	_bunting(pt([126.4, 16.6], 4.3), pt([132.0, 12.0], 6.6), 0.4)
	for q: Array in [[130.2, 9.4, 7.8, 2.2], [113.4, 24.6, 7.4, 1.9]]:
		tree(pt([q[0], q[1]]), 3.5, q[2], q[3], "huai", 0.8)


## 圆花坛：石头沿，当中一根旗杆似的路标，指着各处多远
func _ring_bed() -> void:
	cyl("stone", Vector3.ZERO, 1.55, 1.55, 0.42, 24)
	cyl("earth", Vector3(0, 0.40, 0), 1.36, 1.36, 0.05, 20, Color("#6b5648"))
	small(func() -> void:
		for k in 26:
			var a := k * 2.39996
			var q := 0.25 + 1.02 * sqrt(float(k) / 26.0)
			var p := Vector3(cos(a) * q, 0.44, sin(a) * q)
			ell(p + Vector3(0, 0.10, 0), Vector3(0.17, 0.15, 0.17), Color("#4f8f5c") if k % 2 else Color("#3f7a5c"), 6, 4)
			for s in 3:
				ell(p + Vector3(cos(s * 2.1 + k) * 0.10, 0.25 + 0.03 * s, sin(s * 2.1 + k) * 0.10), Vector3.ONE * 0.05, [Color("#d9485f"), Color("#f0c24a"), Color("#f6f2e6"), Color("#e9808a")][k % 4], 5, 4))
	pole(Vector3(0, 0.4, 0), 0.06, 3.5, Color("#f4eee1"), 0.05, 8)
	ell(Vector3(0, 3.98, 0), Vector3.ONE * 0.11, GOLD, 10, 7, "shiny")
	for q: Array in [["海 边  38 公里", 3.5, 0.3, Color("#2f6fae")], ["北 京  120 公里", 3.1, 2.0, Color("#c9473c")], ["老 家  600 公里", 2.7, -1.1, Color("#2f7a5b")]]:
		at(Vector3(0, q[1], 0), q[2], func() -> void:
			for s: float in [0.0, PI]:
				at(Vector3.ZERO, s, func() -> void:
					var k := 1.0 if s == 0.0 else -1.0
					prism([Vector2(k * 0.06, -0.14), Vector2(k * 1.15, -0.14), Vector2(k * 1.34, 0.0), Vector2(k * 1.15, 0.14), Vector2(k * 0.06, 0.14)] if k > 0.0 else [Vector2(-0.06, 0.14), Vector2(-1.15, 0.14), Vector2(-1.34, 0.0), Vector2(-1.15, -0.14), Vector2(-0.06, -0.14)], 0.0, 0.02, q[3], Transform3D.IDENTITY, "enamel")
					words(q[0], Vector3(k * 0.62, 0, 0.03), 0.0040, Color("#f8f4e8"), 26.0)))
	solid(-1.45, 1.45, -1.45, 1.45, 0.5)
	solid(-0.1, 0.1, -0.1, 0.1, 3.8)


## 茶叶蛋炉子：一口大铝锅咕嘟着，旁边立着纸牌子
func _egg_stove() -> void:
	cyl("c", Vector3.ZERO, 0.26, 0.28, 0.52, 14, Color("#8f8a84"))
	bx("ember", -0.08, 0.08, 0.10, 0.18, 0.27, 0.29, Color("#e8662e"))
	lathe(Vector3(0, 0.52, 0), [[0.27, 0.0], [0.31, 0.06], [0.31, 0.26], [0.34, 0.28], [0.31, 0.27], [0.30, 0.22], [0.0, 0.22]], Color("#b9bfc2"), 18, "shiny")
	small(func() -> void:
		cyl("flat", Vector3(0, 0.74, 0), 0.29, 0.29, 0.005, 16, Color("#5a3424"))
		for k in 11:
			var a := k * 2.39996
			var q := 0.24 * sqrt(float(k) / 11.0)
			ell(Vector3(cos(a) * q, 0.755, sin(a) * q), Vector3(0.05, 0.036, 0.042), [Color("#c98a54"), Color("#b5764a"), Color("#d9a06a")][k % 3], 7, 5)
		rod([Vector3(0.12, 0.76, 0.1), Vector3(0.38, 1.02, 0.2)], 0.012, STEEL, 4))
	steam(Vector3(0, 0.95, 0), 1.0, 5)
	at(Vector3(0.66, 0, 0.1), 0.0, func() -> void:
		bx("wood", -0.02, 0.02, 0.0, 1.0, -0.02, 0.02)
		bx("c", -0.28, 0.28, 0.72, 1.22, 0.02, 0.04, Color("#c9a46a"))
		words("五香\n茶叶蛋", Vector3(0, 0.98, 0.05), 0.0050, Color("#7a2a20"), 24.0))
	prop("stool", Vector3(-0.62, 0, -0.1), 0.4)
	small(func() -> void: _basin(Vector3(-0.60, 0.42, -0.1), 0.17, Color("#f4eee1")))
	_umbrella(Vector3(-0.1, 0, -0.55), 2.3, 1.15, [Color("#3f8f86"), Color("#f4eee1")])
	solid(-0.9, 0.95, -0.6, 0.35, 1.3)


## 行李堆：编织袋、老皮箱、网兜脸盆、一卷铺盖
func _luggage() -> void:
	var bag := func(p: Vector3, s: Vector3, yaw: float, a: Color, c: Color) -> void:
		at(p, yaw, func() -> void:
			bx("c", -s.x * 0.5, s.x * 0.5, 0.0, s.y, -s.z * 0.5, s.z * 0.5, a)
			for k in 4:
				var x := lerpf(-s.x * 0.5, s.x * 0.5, (k + 0.3) / 4.0)
				bx("flat", x, x + s.x * 0.08, 0.0, s.y + 0.003, -s.z * 0.5 - 0.003, s.z * 0.5 + 0.003, c)
			for k in 3:
				var y := s.y * (k + 0.4) / 3.0
				bx("flat", -s.x * 0.5 - 0.002, s.x * 0.5 + 0.002, y, y + s.y * 0.07, -s.z * 0.5 - 0.004, s.z * 0.5 + 0.004, c.lightened(0.2))
			rod([Vector3(-0.14, s.y, 0), Vector3(-0.10, s.y + 0.12, 0), Vector3(0.10, s.y + 0.12, 0), Vector3(0.14, s.y, 0)], 0.016, c, 4))
	bag.call(Vector3(0, 0, 0), Vector3(0.95, 0.56, 0.5), 0.1, Color("#f0ead8"), Color("#c9473c"))
	bag.call(Vector3(0.85, 0, 0.3), Vector3(0.8, 0.5, 0.45), -0.5, Color("#e9eef0"), Color("#2f6fae"))
	bag.call(Vector3(0.1, 0.56, 0.0), Vector3(0.78, 0.42, 0.44), -0.15, Color("#f0ead8"), Color("#2f7a5b"))
	at(Vector3(-0.95, 0, 0.2), 0.4, func() -> void:      # 老皮箱
		for k in 2:
			bx("c", -0.42 + k * 0.05, 0.42 - k * 0.05, k * 0.25, 0.24 + k * 0.22, -0.26, 0.26, [Color("#7a4a30"), Color("#a8763f")][k])
			for s: float in [-0.25, 0.25]:
				bx("flat", s - 0.025, s + 0.025, k * 0.25, 0.245 + k * 0.22, -0.263, 0.263, Color("#4a2f22"))
			bx("shiny", -0.05, 0.05, 0.12 + k * 0.24, 0.17 + k * 0.24, 0.26, 0.275, BRASS))
	at(Vector3(0.25, 0.98, 0.02), 0.2, func() -> void:      # 一卷铺盖
		at(Vector3(-0.38, 0.17, 0), PI * 0.5, func() -> void:
			prism(arc(0, 0, 0.18, 0.17, 14, 0.0, TAU - 0.4), 0.0, 0.76, Color("#d9626f")))
		for s: float in [-0.2, 0.2]:
			at(Vector3(s - 0.02, 0.17, 0), PI * 0.5, func() -> void: prism(arc(0, 0, 0.19, 0.18, 14, 0.0, TAU - 0.4), 0.0, 0.04, Color("#f0e2c4"))))
	small(func() -> void:
		at(Vector3(-0.15, 0.0, 0.62), 0.0, func() -> void:      # 网兜里的脸盆暖瓶
			_basin(Vector3(0, 0.02, 0), 0.24, Color("#f4eee1"))
			lathe(Vector3(0.05, 0.10, 0), [[0.08, 0.0], [0.085, 0.24], [0.05, 0.32], [0.04, 0.38]], Color("#c9352c"), 10, "enamel")))
	solid(-1.4, 1.3, -0.35, 0.8, 1.2)


## 全国铁路图：一面大铁牌，弯弯的线把点连起来，红圈是这儿
func _rail_map() -> void:
	for s: float in [-1.75, 1.75]:
		bx("wood", s - 0.08, s + 0.08, 0.0, 2.85, 0.0, 0.14)
	quad(along("rooftile"), Vector3(-2.1, 2.80, 0.55), Vector3(2.1, 2.80, 0.55), Vector3(2.1, 3.12, -0.1), Vector3(-2.1, 3.12, -0.1), Vector3(0, 0.9, 0.44))
	bx("enamel", -1.67, 1.67, 0.72, 2.72, 0.04, 0.10, Color("#dcebe4"))
	bx("enamel", -1.67, 1.67, 2.42, 2.72, 0.10, 0.11, Color("#2f6b4c"))
	words("铁 路 旅 客 乘 车 图", Vector3(0, 2.57, 0.12), 0.0052, Color("#ffe9a8"), 36.0)
	# 海
	prism([Vector2(0.95, 0.74), Vector2(1.66, 0.74), Vector2(1.66, 2.1), Vector2(1.25, 1.95), Vector2(1.05, 1.6), Vector2(1.2, 1.3), Vector2(0.9, 1.0)], 0.10, 0.104, Color("#9fcbd8"), Transform3D.IDENTITY, "flat")
	var dots := [Vector2(-1.4, 1.9), Vector2(-0.9, 1.6), Vector2(-0.4, 1.85), Vector2(0.1, 2.15), Vector2(0.62, 2.25), Vector2(0.55, 1.75), Vector2(0.95, 1.72), Vector2(0.5, 1.25), Vector2(0.75, 0.95), Vector2(-0.1, 1.2), Vector2(-0.75, 1.05), Vector2(-1.35, 1.2), Vector2(0.0, 0.85)]
	for q: Array in [[0, 1], [1, 2], [2, 3], [3, 4], [3, 5], [5, 6], [5, 7], [7, 8], [7, 9], [9, 10], [10, 11], [1, 10], [9, 12], [2, 5], [4, 6]]:
		rod([Vector3(dots[q[0]].x, dots[q[0]].y, 0.112), Vector3(dots[q[1]].x, dots[q[1]].y, 0.112)], 0.011, Color("#b3483c") if int(q[0]) % 2 else Color("#3a3f4a"), 3)
	for k in dots.size():
		_disc("flat", Vector3(dots[k].x, dots[k].y, 0.126), 0.035, Color("#f8f4e8") if k != 6 else Color("#e5264a"), 10)
	_disc("flat", Vector3(0.95, 1.72, 0.125), 0.075, Color("#f8f4e8"), 14)
	words("您在这儿", Vector3(1.28, 1.74, 0.13), 0.0036, Color("#e5264a"), 18.0)
	solid(-1.85, 1.85, 0.0, 0.2, 2.8)


## 长途汽车：一块站牌，靠北墙停着一辆大客车
func _coach_stop() -> void:
	at(pt([130.45, 28.3]), -PI * 0.5, _mini_coach)
	at(pt([128.1, 31.0]), -0.5, func() -> void:
		pole(Vector3.ZERO, 0.045, 2.9, Color("#c9473c"), 0.045, 8)
		for s: float in [0.0, PI]:
			at(Vector3.ZERO, s, func() -> void:
				bx("enamel", -0.55, 0.55, 1.75, 2.75, 0.05, 0.08, Color("#f8f4e8"))
				bx("enamel", -0.55, 0.55, 2.38, 2.75, 0.08, 0.085, Color("#c9473c"))
				words("长途汽车", Vector3(0, 2.56, 0.09), 0.0056, Color("#f8f4e8"), 36.0)
				words("海边  老家\n北边  乡下", Vector3(0, 2.06, 0.085), 0.0044, Color("#3a3440"), 20.0))
		solid(-0.1, 0.1, -0.1, 0.1, 2.7))


## 跑乡下的中巴：奶白身子两道红，车顶架子上捆着行李。车门朝广场
func _mini_coach() -> void:
	var x := 2.75
	var body: Color = pick({"old": Color("#f2ead6"), "now": Color("#f4f6f5")})
	var line: Color = pick({"old": Color("#c9473c"), "now": Color("#2f7fb8")})      # 现在是白身子两道蓝，行李搁肚子底下
	bx("enamel", -x, x, 0.36, 1.15, -1.95, 0.0, body)
	bx("enamel", -x + 0.05, x - 0.18, 1.15, 2.15, -1.90, -0.05, body)
	bx("enamel", -x - 0.02, x - 0.10, 2.15, 2.34, -1.95, 0.0, body)
	bx("flat", -x, x, 0.62, 0.86, 0.0, 0.012, line)
	bx("flat", -x, x, 0.92, 0.97, 0.0, 0.012, line)
	for s: float in [-x - 0.005, x + 0.005]:
		bx("flat", s - 0.006, s + 0.006, 0.62, 0.86, -1.95, 0.0, line)
	for k in 5:
		if k == 3:
			continue
		var u := -2.1 + k * 0.96
		bx("glass", u - 0.42, u + 0.42, 1.22, 2.05, -0.05, -0.04, Color(0.2 * k, 0.5, 0.3 if k % 2 else 0.95))
		bx("enamel", u - 0.42, u + 0.42, 1.62, 1.65, -0.04, -0.02, Color("#8f9698"))
	# 车门敞着
	bx("c", 0.42, 1.16, 0.38, 2.10, -0.02, 0.014, Color("#3a3440"))
	bx("lamp", 0.50, 1.08, 1.2, 2.02, 0.014, 0.018, Color("#f2dcae"))
	bx("enamel", 1.16, 1.20, 0.40, 2.10, 0.0, 0.62, Color("#e9e0ca"))
	bx("c", 0.42, 1.16, 0.28, 0.34, 0.0, 0.26, IRON)
	# 前脸、后脸
	bx("glass", x - 0.18, x - 0.17, 1.22, 2.08, -1.78, -0.17, Color(0.4, 0.5, 0.95))
	bx("glass", -x + 0.03, -x + 0.04, 1.30, 2.05, -1.70, -0.25, Color(0.4, 0.5, 0.3))
	for z: float in [-1.65, -0.30]:
		ell(Vector3(x + 0.01, 0.78, z), Vector3(0.05, 0.13, 0.13), Color("#fff2cf"), 10, 6, "lamp")
		bx("c", -x - 0.02, -x, 0.66, 0.90, z - 0.10, z + 0.10, Color("#c9352c"))
	bx("c", x - 0.02, x + 0.10, 0.34, 0.50, -1.9, -0.05, Color("#8f9698"))
	bx("enamel", x - 0.16, x - 0.13, 2.16, 2.34, -1.5, -0.45, line)
	at(Vector3(x - 0.12, 2.25, -0.975), PI * 0.5, func() -> void: words("河口 — 老家", Vector3.ZERO, 0.0036, Color("#fff3d0"), 26.0))
	words("招手即停", Vector3(-1.1, 0.74, 0.02), 0.0044, Color("#f8f4e8"), 26.0)
	for u: float in [-1.85, 1.75]:
		for z: float in [-1.90, -0.06]:
			at(Vector3(u, 0.34, z), 0.0, func() -> void:
				prism(arc(0, 0, 0.34, 0.34, 14, 0.0, TAU - 0.4), -0.08, 0.08, Color("#26252a"))
				prism(arc(0, 0, 0.17, 0.17, 12, 0.0, TAU - 0.4), 0.08, 0.10, Color("#b9bfc2")))
	if era == "now":      # 车顶上只有一只空调
		bx("enamel", -1.3, 0.5, 2.34, 2.52, -1.5, -0.45, body.darkened(0.08))
		solid(-x - 0.05, x + 0.1, -2.0, 0.05, 2.8)
		return
	# 车顶行李
	for z: float in [-1.7, -0.25]:
		rod([Vector3(-2.3, 2.52, z), Vector3(1.9, 2.52, z)], 0.02, IRON, 4)
	for k in 5:
		rod([Vector3(-2.3 + k * 1.05, 2.34, -1.7), Vector3(-2.3 + k * 1.05, 2.52, -1.7), Vector3(-2.3 + k * 1.05, 2.52, -0.25), Vector3(-2.3 + k * 1.05, 2.34, -0.25)], 0.016, IRON, 4)
	for q: Array in [[-1.7, 0.95, 0.42, Color("#c9473c"), 0.1], [-0.6, 0.8, 0.5, Color("#4c7391"), -0.2], [0.4, 0.9, 0.36, Color("#e2c49a"), 0.15], [1.25, 0.6, 0.55, Color("#3f7d68"), 0.0]]:
		at(Vector3(q[0], 2.53, -0.95), q[4], func() -> void:
			bx("c", -float(q[1]) * 0.5, float(q[1]) * 0.5, 0.0, q[2], -0.45, 0.45, q[3])
			bx("flat", -0.03, 0.03, 0.0, float(q[2]) + 0.004, -0.453, 0.453, Color("#f0e2c4")))
	solid(-x - 0.05, x + 0.1, -2.0, 0.05, 2.8)


# ---------------------------------------------------------------- 广场的墙：矮石墙加铁栏杆，看得见外头的树

func _square_walls6() -> void:
	for q: Array in [[[112.0, 8.0], [132.1, 8.0], 0], [[131.6, 31.0], [127.83, 31.0], 1], [[122.3, 31.0], [112.0, 31.0], 2], [[112.0, 31.0], [112.0, 23.75], 3], [[112.0, 16.25], [112.0, 8.0], 4]]:
		var a := pt(q[0])
		var c := pt(q[1])
		var w := a.distance_to(c)
		at((a + c) * 0.5, atan2(-(c - a).z, (c - a).x), func() -> void:
			bx("redbrick", -w * 0.5, w * 0.5, 0.0, 0.85, -0.14, 0.14)
			bx("stone", -w * 0.5 - 0.03, w * 0.5 + 0.03, 0.85, 0.97, -0.20, 0.20)
			var n := maxi(1, int(round(w / 3.3)))
			for k in n + 1:
				var x := lerpf(-w * 0.5 + 0.2, w * 0.5 - 0.2, float(k) / n)
				bx("redbrick", x - 0.20, x + 0.20, 0.97, 2.18, -0.20, 0.20)
				bx("stone", x - 0.26, x + 0.26, 2.18, 2.32, -0.26, 0.26)
				ell(Vector3(x, 2.42, 0), Vector3.ONE * 0.13, Color("#d9cfb8"), 9, 6)
				if k == n:
					continue
				var x1 := lerpf(-w * 0.5 + 0.2, w * 0.5 - 0.2, float(k + 1) / n)
				for v: float in [1.08, 2.0]:
					rod([Vector3(x + 0.2, v, 0), Vector3(x1 - 0.2, v, 0)], 0.022, WORKS_GREEN, 4)
				var m := int((x1 - x - 0.4) / 0.20)
				for j in range(1, m):
					var u := lerpf(x + 0.2, x1 - 0.2, float(j) / m)
					rod([Vector3(u, 0.97, 0), Vector3(u, 2.16 if j % 2 else 2.06, 0)], 0.011, WORKS_GREEN, 3))
	# 墙根一溜花、两辆存着的车
	small(func() -> void:
		for q: Array in [[124.6, 8.6], [118.8, 30.5]]:
			at(pt(q), 0.0, func() -> void: prop("pots_row", Vector3.ZERO, 0.0, 1.0)))
