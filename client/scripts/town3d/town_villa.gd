extends "res://scripts/town3d/town_bank.gd"
## 「小洋楼」那一块（plan.json 的 yangfang）的房子和梧桐路（docs/TOWN3D.md）。花园、河沿、背街在 town_garden.gd。
## 每栋都有个认得出的样子，四面都搭：挂白帘子的洋房、大书店、爬山虎那栋、有灯的洋房、疙瘩砖那栋、汽车房、小洋楼。
## 街上的东西站在哪，照 content/town.yaml 里的 at，做事的时候人才对得上。

const PLASTERED := ["cream", "chalkwall", "rosewall"]      ## 抹灰的墙：线脚、窗楣、托座都上；砖墙只上拱心石
const TRIM_T := Color(1.02, 1.0, 0.95)                     ## 石膏花乘的颜色，和 TRIM 一个调子
const Sheet := preload("res://scripts/town3d/town_trim.gd")      ## 花饰总图：彩画、石膏花、铁花、花，都从那儿剪
const VILLA_MATS := {
	"cream": [6, "#e3cf9f", "#000000", Vector2.ONE, 0.92, 0.5, 0.25, 0.06, 0.0],                 # 奶黄灰泥
	"chalkwall": [6, "#dcd6c6", "#000000", Vector2.ONE, 0.92, 0.5, 0.3, 0.06, 0.0],              # 白灰泥，旧了
	"rosewall": [6, "#cf9f86", "#000000", Vector2.ONE, 0.92, 0.5, 0.3, 0.08, 0.0],               # 豆沙粉
	"liugang": [1, "#70453a", "#a28d78", Vector2(0.24, 0.065), 0.88, 1.2, 0.5, 0.22, 0.0],       # 硫缸砖，烧过了头，深浅不一
	"slate": [11, "#5d6a74", "#000000", Vector2(0.28, 0.24), 0.8, 1.2, 0.2, 0.12, 0.0],
	"lawn": [6, "#7f9a55", "#000000", Vector2.ONE, 0.95, 0.6, 0.0, 0.14, 0.0],
	"flagstone": [2, "#c6b9a0", "#8f836f", Vector2(0.6, 0.6), 0.85, 0.8, 0.15, 0.12, 0.0],
	"setts": [2, "#8d857c", "#5f5850", Vector2(0.22, 0.16), 0.92, 1.0, 0.4, 0.2, 0.0],            # 背街的小方石
	"ballroom": [0, "#b88a50", "#000000", Vector2.ONE, 0.9, 0.0, 0.0, 0.0, 0.0],                  # 有灯的那几扇窗
}
const VILLA_GLOW := {"ballroom": [0.9, "#ffc874"]}
const TRIM := Color("#ece3cf")
const SHUT := Color("#4d7a68")
const GATE_IRON := Color("#2b3a37")
const BARK: Array[Color] = [Color("#a89e80"), Color("#a89e80"), Color("#8f8a6e"), Color("#cfc8a8"), Color("#9a9d7e")]


func _house_mats() -> void:
	super._house_mats()
	extra_mats.merge(VILLA_MATS)
	extra_glow.merge(VILLA_GLOW)


## 平面图上一点，+Z 朝着图上的 (dx, dy)
func stand(x: float, y: float, dx: float, dy: float, build_it: Callable) -> void:
	at(pt([x, y]), atan2(dx, -dy), build_it)


## 这一块里第 nth 栋叫 nm 的
func villa_lot(nm: String, nth := 0) -> Dictionary:
	for one: Dictionary in P0["楼"]:
		if str(one["名"]) == nm and str(one["块"]) == "yangfang":
			if nth == 0:
				return lot(one)
			nth -= 1
	return {}


func villas() -> void:
	_plane_road()
	_clinic()
	_bookshop()
	_ivy_house()
	_ballroom()
	_brick_house()
	_garage()
	_mansion()


# ---------------------------------------------------------------- 「现在」那一套的零件

## 扫码的方块：白底，三个角，几粒点。p 是正中，朝 +Z
func scan(p: Vector3, s := 0.17) -> void:
	var ink := Color("#2b2a33")
	var sq := func(x: float, y: float, half: float, lift: float, col: Color) -> void:
		var o := p + Vector3(x, y, lift) * Vector3(s, s, 1.0)
		quad("flat", o + Vector3(-half, half, 0) * s, o + Vector3(half, half, 0) * s, o + Vector3(half, -half, 0) * s, o + Vector3(-half, -half, 0) * s, Vector3.BACK, col)
	sq.call(0.0, 0.0, 0.62, 0.002, Color("#fbfaf5"))
	for q: Array in [[-0.30, 0.30], [0.30, 0.30], [-0.30, -0.30]]:
		sq.call(q[0], q[1], 0.17, 0.004, ink)
		sq.call(q[0], q[1], 0.08, 0.006, Color("#fbfaf5"))
	for q: Array in [[0.0, 0.34], [0.02, 0.10], [-0.14, -0.02], [0.16, -0.04], [0.34, 0.02], [0.06, -0.24], [0.26, -0.24], [0.38, -0.38], [0.14, -0.40]]:
		sq.call(q[0], q[1], 0.065, 0.004, ink)


## 大玻璃窗：细黑框，一格一格，人看得见里头
func big_pane(x0: float, x1: float, y0: float, y1: float, z: float, n: int) -> void:
	bx("vitrine", x0, x1, y0, y1, z - 0.02, z)
	for i in n + 1:
		var x := lerpf(x0, x1, float(i) / n)
		bx("c", x - 0.03, x + 0.03, y0, y1, z - 0.05, z + 0.03, Color("#33363b"))
	for y: float in [y0, y1]:
		bx("c", x0, x1, y - 0.03, y + 0.03, z - 0.05, z + 0.03, Color("#33363b"))


## 老房子的铭牌：铜底、深字，钉在临街那面墙上
func plaque(x: float, y: float, z := 0.06) -> void:
	era_only(["now"], func() -> void:
		bx("c", x - 0.40, x + 0.40, y - 0.27, y + 0.27, z, z + 0.03, Color("#6b4a2c"))
		bx("enamel", x - 0.36, x + 0.36, y - 0.23, y + 0.23, z + 0.03, z + 0.04, Color("#c79a4e"))
		words("历史风貌建筑", Vector3(x, y + 0.09, z + 0.046), 0.0017, Color("#3a2618"), 16.0)
		for k in 3:
			bx("flat", x - 0.28, x + (0.28 if k < 2 else 0.05), y - 0.03 - k * 0.06, y - 0.015 - k * 0.06, z + 0.04, z + 0.043, Color("#6b4a2c")))


# ---------------------------------------------------------------- 洋房的零件

## 一面洋房的墙。items：
##   ["v", 中心x, 台高, 宽, 高, 样子]   窗。样子里带 arch 圆顶、shut 两扇百叶、box 窗台花箱、curt 白帘子、warm 灯一直亮着
##   ["d", 中心x, 宽, 高, 颜色, 样子]   门，arch 圆顶
##   ["gap", 左, 底, 宽, 高]            只留洞
##   ["iron", 中心x, 台高, 宽]          铁栏杆小阳台，挑出去八十厘米
##   ["ivy", x, y, 半宽, 半高, 多少片]  ["pipe", x]
var _openings: Array = []        # 刚搭的这面墙哪儿是门窗：往墙上添零碎的绕开它

func front(w: float, h: float, key: String, items: Array, band := 3.05, foot := "stone") -> void:
	var holes: Array = []
	_openings = holes
	for it: Array in items:
		match str(it[0]):
			"v": holes.append(Rect2(float(it[1]) - float(it[3]) * 0.5, it[2], it[3], it[4]))
			"d": holes.append(Rect2(float(it[1]) - float(it[2]) * 0.5, -0.1, it[2], float(it[3]) + 0.1))
			"gap": holes.append(Rect2(it[1], it[2], it[3], it[4]))
	wall(key, -w * 0.5, w * 0.5, 0.0, h, 0.0, 0.26, holes)
	var doors := items.filter(func(it: Array) -> bool: return it[0] == "d" or it[0] == "gap" and float(it[2]) < 0.4).map(func(it: Array) -> Array: return [float(it[1]) - float(it[2]) * 0.5, float(it[1]) + float(it[2]) * 0.5] if it[0] == "d" else [float(it[1]), float(it[1]) + float(it[3])])
	doors.sort()
	var x := -w * 0.5
	for g: Array in doors + [[w * 0.5, w * 0.5]]:      # 石头墙脚，门口断开
		if float(g[0]) - x > 0.05:
			bx(foot, x, g[0], 0.0, 0.55, 0.0, 0.05)
			bx("c", x, g[0], 0.55, 0.62, 0.0, 0.07, TRIM)
		x = maxf(x, g[1])
	if band > 0.0 and band < h - 0.4:
		bx("c", -w * 0.5, w * 0.5, band, band + 0.14, 0.0, 0.08, TRIM)
		if key in PLASTERED:      # 抹灰的洋房：腰线底下再挂一道石膏线脚
			Sheet.strip(self, "cornice", Vector3(-w * 0.5, band - 0.17, 0.05), Vector3(w * 0.5, band - 0.17, 0.05), 0.20, TRIM_T, 0.0, 0.0, 0.03)
	for it: Array in items:
		match str(it[0]):
			"v": _sash(it[1], it[2], it[3], it[4], str(it[5]) if it.size() > 5 else "", key)
			"d": _villa_door(it[1], it[2], it[3], it[4], str(it[5]) if it.size() > 5 else "", key)
			"iron": _iron_balcony(it[1], it[2], it[3])
			"pipe": _downpipe(it[1], h)
			"ivy": _ivy_wall(it[1], it[2], it[3], it[4], it[5])


## 圆顶：方洞上头两个角填实，外头一圈石头边
func _arch_top(cx: float, w: float, y1: float, key: String, rim := true) -> void:
	var r_ := w * 0.5
	var spring := y1 - r_
	for s: float in [-1.0, 1.0]:
		var poly: Array = [Vector2(cx + s * r_, y1), Vector2(cx, y1)]
		for k in 6:
			var a := PI * 0.5 * (1.0 - (k + 1) / 6.0)
			poly.append(Vector2(cx + s * cos(a) * r_, spring + sin(a) * r_))
		prism(poly, -0.26, 0.0, Color.WHITE, Transform3D.IDENTITY, key)
	if rim:
		prism(arc(cx, spring, r_ + 0.13, r_ + 0.13, 12) + arc(cx, spring, r_, r_, 12, PI, 0.0), -0.02, 0.06, TRIM)
		prism(arc(cx, spring, r_ + 0.18, r_ + 0.18, 12) + arc(cx, spring, r_ + 0.13, r_ + 0.13, 12, PI, 0.0), -0.02, 0.10, TRIM.lightened(0.10))
		bc("c", Vector3(cx, y1 + 0.10, 0.05), Vector3(0.21, 0.36, 0.14), 0.0, 0.0, TRIM)
		Sheet.card(self, "keystone", Vector3(cx, y1 + 0.10, 0.124), 0.30, 0.40, 0.0, TRIM_T)


func _sash(cx: float, y: float, w: float, h: float, how: String, key: String) -> void:
	var x := cx - w * 0.5
	var z := -0.14
	var warm := "warm" in how
	bx("ballroom" if warm else "glass", x, x + w, y, y + h, z - 0.05, z - 0.04, Color.WHITE if warm else Color(_rng.randf(), _rng.randf(), _rng.randf()))
	if "curt" in how:      # 两片白帘子，拉开一半
		for s: float in [-1.0, 1.0]:
			bx("flat", cx + s * w * 0.5, cx + s * w * 0.20, y + 0.05, y + h - 0.05, z - 0.035, z - 0.03, Color("#f3efe4"))
			bx("flat", cx + s * w * 0.36, cx + s * w * 0.33, y + 0.05, y + h - 0.05, z - 0.03, z - 0.026, Color("#d9d5cc"))
	var bar := y + h * 0.66
	for e: Array in [[x, x + w, y, y + 0.06], [x, x + w, y + h - 0.06, y + h], [x, x + 0.06, y, y + h], [x + w - 0.06, x + w, y, y + h], [cx - 0.035, cx + 0.035, y, y + h], [x, x + w, bar - 0.03, bar + 0.03]]:
		bx("enamel", e[0], e[1], e[2], e[3], z - 0.03, z + 0.04, TRIM)
	if w > 1.0:
		for s: float in [-0.25, 0.25]:
			bx("enamel", cx + s * w - 0.014, cx + s * w + 0.014, y, y + h, z - 0.03, z + 0.01, TRIM)
	if "stain" in how:      # 彩色玻璃
		Sheet.card(self, "glass", Vector3(cx, y + h * 0.5, z - 0.034), w - 0.08, h - 0.08, 0.0, Color.WHITE, 0.75)
	bx("c", x - 0.12, x + w + 0.12, y - 0.11, y, -0.05, 0.12, TRIM)
	if key in PLASTERED:      # 窗台底下两只小托
		for s: float in [-1.0, 1.0]:
			bx("c", cx + s * (w * 0.5 - 0.02) - 0.06, cx + s * (w * 0.5 - 0.02) + 0.06, y - 0.30, y - 0.11, 0.0, 0.07, TRIM)
			Sheet.card(self, "keystone", Vector3(cx + s * (w * 0.5 - 0.02), y - 0.215, 0.073), 0.15, 0.21, 0.0, TRIM_T)
	if "arch" in how:
		_arch_top(cx, w, y + h, key)
	else:
		bx("c", x - 0.10, x + w + 0.10, y + h, y + h + 0.18, -0.02, 0.06, TRIM)
		bx("c", x - 0.16, x + w + 0.16, y + h + 0.18, y + h + 0.24, -0.02, 0.11, TRIM)
		if key in PLASTERED and w > 0.8:      # 窗楣上一朵石膏花
			Sheet.card(self, "pediment", Vector3(cx, y + h + 0.24 + w * 0.145, 0.06), w * 1.16, w * 0.29, 0.0, TRIM_T)
		else:
			Sheet.card(self, "keystone", Vector3(cx, y + h + 0.10, 0.064), 0.20, 0.25, 0.0, TRIM_T)
	if "shut" in how:
		for s: float in [-1.0, 1.0]:
			var a := cx + s * (w * 0.5 + 0.06)
			var e := a + s * w * 0.46
			bx("enamel", a, e, y, y + h, 0.03, 0.08, SHUT)
			Sheet.card(self, "louver", Vector3((a + e) * 0.5, y + h * 0.5, 0.084), absf(e - a), h, 0.0, SHUT.lightened(0.16), 0.0, s < 0.0)
	if "box" in how:
		bx("c", x - 0.02, x + w + 0.02, y - 0.10, y + 0.14, 0.12, 0.38, Color("#8a5f3e"))
		small(func() -> void:
			_bloom_patch(x + 0.05, x + w - 0.05, 0.16, 0.34, y + 0.14, 0.20, [Color("#d9485f"), Color("#f2e6d8"), Color("#e7a0ae")], 3.5))


func _villa_door(cx: float, w: float, h: float, col: Color, how: String, key: String) -> void:
	var x := cx - w * 0.5
	var z := -0.16
	var top := h - (w * 0.5 if "arch" in how else 0.5)
	if "arch" in how:      # 门上半圆的彩色玻璃，晚上门厅的灯透出来
		Sheet.card(self, "fan", Vector3(cx, top + w * 0.25, z - 0.02), w, w * 0.5, 0.0, Color.WHITE, 0.8)
	else:
		bx("glass", x, x + w, top, h, z - 0.04, z - 0.03, Color(_rng.randf(), 0.6, 0.3))
		Sheet.card(self, "fan", Vector3(cx, (top + h) * 0.5 + 0.02, z - 0.02), w - 0.06, h - top - 0.06, 0.0, Color.WHITE, 0.8)
	for s: float in [-1.0, 1.0]:
		var a := minf(cx, cx + s * (w * 0.5 - 0.05)) + 0.006
		var e := maxf(cx, cx + s * (w * 0.5 - 0.05)) - 0.006
		bx("enamel", a, e, 0.05, top, z - 0.06, z, col)
		Sheet.card(self, "door_a", Vector3((a + e) * 0.5, (top + 0.05) * 0.5, z + 0.004), e - a, top - 0.05, 0.0, col.lightened(0.28), 0.0, s > 0.0)
		bx("enamel", cx + s * (w * 0.5 - 0.06) , cx + s * w * 0.5, 0.0, top, z - 0.05, z + 0.05, TRIM)
	bx("enamel", x, x + w, top - 0.04, top + 0.05, z - 0.05, z + 0.06, TRIM)
	if "arch" in how:
		_arch_top(cx, w, h, key)
	else:
		bx("c", x - 0.16, x + w + 0.16, h, h + 0.20, -0.02, 0.10, TRIM)
	for s: float in [-1.0, 1.0]:
		bx("c", cx + s * (w * 0.5 + 0.02), cx + s * (w * 0.5 + 0.18), 0.0, top, -0.02, 0.07, TRIM)
		bx("c", cx + s * (w * 0.5), cx + s * (w * 0.5 + 0.20), 0.0, 0.34, -0.02, 0.10, TRIM)
		Sheet.card(self, "capital", Vector3(cx + s * (w * 0.5 + 0.10), top - 0.11, 0.076), 0.30, 0.22, 0.0, TRIM_T)
	bx("stone", x - 0.15, x + w + 0.15, 0.0, 0.09, z, 0.34)


func _iron_balcony(cx: float, y: float, w: float, out := 0.85, col := GATE_IRON) -> void:
	bx("c", cx - w * 0.5, cx + w * 0.5, y - 0.14, y, 0.0, out, TRIM)
	Sheet.strip(self, "cornice", Vector3(cx - w * 0.5, y - 0.145, out + 0.004), Vector3(cx + w * 0.5, y - 0.145, out + 0.004), 0.15, TRIM_T)
	for s: float in [-1.0, 1.0]:      # 托着的两只石牛腿
		prism([Vector2(0.0, y - 0.14), Vector2(out * 0.75, y - 0.14), Vector2(0.0, y - 0.62)], -0.08, 0.08, TRIM, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(cx + s * (w * 0.5 - 0.22), 0.0, 0.0)))
	railing(Vector3(cx - w * 0.5 + 0.05, y, out - 0.06), Vector3(cx + w * 0.5 - 0.05, y, out - 0.06), 0.95, col)
	for s: float in [-1.0, 1.0]:
		railing(Vector3(cx + s * (w * 0.5 - 0.05), y, 0.02), Vector3(cx + s * (w * 0.5 - 0.05), y, out - 0.06), 0.95, col)


## 一段铁栏杆：上下两道横杆，当中一根根竖的，隔几根一个圈
func railing(a: Vector3, c: Vector3, h: float, col := GATE_IRON, step := 0.17, tip := false) -> void:
	var up := Vector3(0, h, 0)
	rod([a + up, c + up], 0.026, col, 5)
	rod([a + Vector3(0, 0.08, 0), c + Vector3(0, 0.08, 0)], 0.018, col, 4)
	if not tip and h > 0.6:      # 铁花栏板：一格一朵，总图上剪的
		Sheet.strip(self, "iron", a + Vector3(0, 0.04, 0), c + Vector3(0, 0.04, 0), h - 0.04, col.lightened(0.75))
		return
	rod([a + up * 0.78, c + up * 0.78], 0.014, col, 4)
	var n := maxi(1, int(a.distance_to(c) / step))
	for i in n + 1:
		var p := a.lerp(c, float(i) / n)
		rod([p, p + Vector3(0, h + (0.14 if tip else 0.0), 0)], 0.011, col, 3)
	if tip:
		small(func() -> void:
			for i in n + 1:
				ell(a.lerp(c, float(i) / n) + Vector3(0, h + 0.16, 0), Vector3(0.022, 0.055, 0.022), Color("#b9934a"), 4, 3, "flat"))


## 爬山虎：一大片，底下密、边上疏。秋天红
func _ivy_wall(cx: float, cy: float, rx: float, ry: float, n: int) -> void:
	var keep := _leaf_kind
	_leaf_kind = "ivy"
	_climb(Vector3(cx, cy, 0.07), rx, ry, n)
	_leaf_kind = keep


## 一片花：叶子垫底，花一朵一朵插在上头（总图上剪的），走近了才画
func _bloom_patch(x0: float, x1: float, z0: float, z1: float, y: float, h: float, cols: Array, per := 5.0) -> void:
	var st := _leaf_tool()
	var n := int(maxf(2.0, (x1 - x0) * per))
	var heads: Array = []
	for i in n:
		var x := lerpf(x0, x1, (i + 0.5) / n)
		var z := _deco.randf_range(z0, z1)
		for k in 2:
			_card(st, Vector3(x, y + h * 0.35, z), Vector3(_deco.randf_range(-0.6, 0.6), 0.8, _deco.randf_range(-0.6, 0.6)).normalized(), h * 0.62, _deco.randf() * TAU)
		heads.append(Vector3(x, y, z))
	season_only(["spring", "summer", "autumn"], func() -> void:      # 冬天只剩枝叶
		for i in heads.size():
			for k in 3:
				var o := Vector3(_deco.randf_range(-0.11, 0.11), h * _deco.randf_range(0.65, 1.08), _deco.randf_range(-0.09, 0.09))
				Sheet.bloom(self, heads[i] + o, 0.085 * (0.7 + h), cols[(i + k) % cols.size()], Vector3(o.x * 5.0, 1.0, o.z * 5.0 + 0.5).normalized()))


## 修成方的矮树篱。a、c 是自己坐标里的两头
func box_hedge(a: Vector3, c: Vector3, h: float, wide := 0.5) -> void:
	var keep := _leaf_kind
	_leaf_kind = "hedge"
	var run := a.distance_to(c)
	at((a + c) * 0.5, atan2(-(c - a).z, (c - a).x), func() -> void:
		var st := _leaf_tool()
		var n := maxi(1, int(run / 0.85))
		for i in n:
			var x := (float(i) + 0.5) * run / n - run * 0.5
			_core(st, Vector3(run / n * 0.62, h * 0.52, wide * 0.56), frame * Transform3D(Basis(), Vector3(x, h * 0.48, 0)), 6, 5)
			for k in 15:
				var up := k % 5 == 0
				var s := 1.0 if k % 2 else -1.0
				var p := Vector3(x + _deco.randf_range(-0.5, 0.5) * run / n, h * 0.97 if up else h * _deco.randf_range(0.12, 0.92), 0.0 if up else s * wide * 0.5)
				_card(st, p, Vector3(_deco.randf_range(-0.3, 0.3), 1.0 if up else 0.25, 0.0 if up else s).normalized(), 0.21, _deco.randf() * TAU)
		solid(-run * 0.5, run * 0.5, -wide * 0.5, wide * 0.5, h))
	_leaf_kind = keep


## 矮灌木球
func bush(p: Vector3, r_: float, kind := "hedge") -> void:
	var keep := _leaf_kind
	_leaf_kind = kind
	puffball(_leaf_tool(), p + Vector3(0, r_ * 0.7, 0), Vector3(r_, r_ * 0.85, r_), int(24 + r_ * 16), r_ * 0.55)
	_leaf_kind = keep


# ---------------------------------------------------------------- 洋房的顶

## 四面坡，檐口一圈白线脚。dorm：老虎窗 [[x, 哪一面 0 前 2 后], …]，stacks：烟囱 [[x, z], …]
func villa_roof(l: float, d: float, h: float, rise: float, tile := "redroof", o := 0.5, dorm: Array = [], stacks: Array = []) -> void:
	var a := l * 0.5 + o
	var c := d * 0.5 + o
	var top := maxf(0.3, a - c)
	var tk := along(tile)
	bx("c", -a + 0.14, a - 0.14, h - 0.30, h - 0.06, -c + 0.14, c - 0.14, TRIM)
	Sheet.ring(self, "cornice", (a - 0.14) * 2.0 + 0.008, (c - 0.14) * 2.0 + 0.008, h - 0.31, 0.25, TRIM_T, [0, 1, 2, 3], 0.05)
	bx("c", -a, a, h - 0.06, h + 0.05, -c, c, TRIM.darkened(0.08))
	for s: float in [1.0, -1.0]:
		quad(tk, Vector3(-a, h + 0.05, s * c), Vector3(a, h + 0.05, s * c), Vector3(top, h + rise, 0), Vector3(-top, h + rise, 0), Vector3(0, c, s * rise).normalized())
		tri(tk, Vector3(s * a, h + 0.05, c), Vector3(s * a, h + 0.05, -c), Vector3(s * top, h + rise, 0), Vector3(s * rise, a - top, 0).normalized())
		for e: float in [1.0, -1.0]:      # 斜脊
			rod([Vector3(s * a, h + 0.06, e * c), Vector3(s * top, h + rise + 0.03, 0)], 0.07, Color("#8a4a38") if tile == "redroof" else Color("#4b565f"), 5)
	rod([Vector3(-top, h + rise + 0.04, 0), Vector3(top, h + rise + 0.04, 0)], 0.09, Color("#8a4a38") if tile == "redroof" else Color("#4b565f"), 6)
	for q: Array in dorm:
		var s := 1.0 if int(q[1]) == 0 else -1.0
		var z := c * 0.62
		at(Vector3(q[0], h + 0.05 + rise * 0.38 - 0.12, s * z), 0.0 if s > 0.0 else PI, func() -> void: _dormer(c * 0.72, tile))
	for q: Array in stacks:
		villa_stack(q[0], q[1], h + rise * 0.3, h + rise + 0.9)


## 老虎窗：小山墙、白窗、两片瓦
func _dormer(deep: float, tile: String) -> void:
	bx("chalkwall", -0.55, 0.55, -0.4, 1.02, -deep, 0.0)
	prism([Vector2(-0.62, 1.02), Vector2(0.62, 1.02), Vector2(0.0, 1.62)], -0.1, 0.0, TRIM)
	Sheet.card(self, "rosette", Vector3(0, 1.20, 0.005), 0.26, 0.33, 0.0, TRIM_T)
	bx("glass", -0.36, 0.36, 0.14, 0.94, 0.0, 0.01, Color(_rng.randf(), _rng.randf(), _rng.randf()))
	for e: Array in [[-0.42, 0.42, 0.08, 0.16], [-0.42, 0.42, 0.90, 0.98], [-0.42, -0.34, 0.08, 0.98], [0.34, 0.42, 0.08, 0.98], [-0.03, 0.03, 0.1, 0.95]]:
		bx("enamel", e[0], e[1], e[2], e[3], 0.0, 0.05, TRIM)
	for s: float in [-1.0, 1.0]:
		quad(along(tile), Vector3(s * 0.74, 0.94, 0.16), Vector3(s * 0.74, 0.94, -deep), Vector3(0, 1.72, -deep), Vector3(0, 1.72, 0.16), Vector3(s * 0.78, 0.74, 0).normalized())
		quad("c", Vector3(s * 0.74, 0.94, 0.16), Vector3(0, 1.72, 0.16), Vector3(0, 1.60, 0.16), Vector3(s * 0.74, 0.82, 0.16), Vector3.BACK, TRIM)


func villa_stack(x: float, z: float, y0: float, y1: float) -> void:
	bx("liugang", x - 0.34, x + 0.34, y0, y1, z - 0.26, z + 0.26)
	bx("c", x - 0.42, x + 0.42, y1, y1 + 0.12, z - 0.34, z + 0.34, TRIM)
	at(Vector3(x, 0, z), 0.0, func() -> void: Sheet.ring(self, "cornice", 0.70, 0.54, y1 - 0.20, 0.20, TRIM_T, [0, 1, 2, 3], 0.05))
	for s: float in [-0.16, 0.16]:
		cyl("c", Vector3(x + s, y1 + 0.12, z), 0.10, 0.08, 0.32, 8, Color("#9a5a44"))


## 里头填实，哪个窗洞都看不穿
func _solid_core(l: float, d: float, h: float) -> void:
	bx("cellar", -l * 0.5 + 0.24, l * 0.5 - 0.24, 0.0, h - 0.02, -d * 0.5 + 0.24, d * 0.5 - 0.24)


## 墙角一块块错开的石头
func quoins(w: float, h: float) -> void:
	for s: float in [-1.0, 1.0]:
		for k in int(h / 0.56):
			var long := 0.42 if k % 2 == 0 else 0.26
			bx("c", s * w * 0.5, s * (w * 0.5 - long), k * 0.56 + 0.64, k * 0.56 + 1.12, 0.0, 0.05, TRIM)


# ---------------------------------------------------------------- 梧桐

## 斑驳的树身：身子是圆的，皮一片片剥落，都画在总图的 bark 上，绕一圈正好接上
func _bark(pts: PackedVector3Array, r0: float, r1: float, seg := 9, patch := 0.30) -> void:
	Sheet._ready_mat(self)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var far := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		far.append(far[i - 1] + pts[i].distance_to(pts[i - 1]))
	var total := far[far.size() - 1]
	seg = maxi(seg, 7)
	var m := maxi(pts.size() - 1, int(total / maxf(patch, 0.42)))
	var cut_ := Sheet.cut("bark")
	var rows: Array = []
	var seg_at := 0
	for i in m + 1:
		var d := total * i / m
		while seg_at < pts.size() - 2 and d > far[seg_at + 1]:
			seg_at += 1
		var way := (pts[seg_at + 1] - pts[seg_at]).normalized()
		var side_ := way.cross(Vector3.RIGHT if absf(way.x) < 0.8 else Vector3.BACK).normalized()
		if not rows.is_empty():      # 顺着上一圈转，别拧
			side_ = ((rows[-1][1] as Vector3) - way * way.dot(rows[-1][1])).normalized()
		rows.append([pts[seg_at].lerp(pts[seg_at + 1], (d - far[seg_at]) / maxf(0.001, far[seg_at + 1] - far[seg_at])), side_, side_.cross(way), lerpf(r0, r1, float(i) / m)])
	# 图上从上到下分四截轮着用，竖着也接得上
	var spin := _deco.randi() % 4
	for i in m:
		var v0 := 1.0 - ((i + spin) % 4) / 4.0
		for k in seg:
			for c: Array in [[i, k], [i, k + 1], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i + 1, k]]:
				var row: Array = rows[c[0]]
				var a := TAU * float(c[1]) / seg
				var v: Vector3 = (row[1] as Vector3) * cos(a) + (row[2] as Vector3) * sin(a)
				st.set_color(Color.WHITE)
				st.set_normal(v)
				st.set_uv((cut_.position + Vector2(lerpf(1.0, cut_.size.x - 1.0, float(c[1]) / seg), cut_.size.y * (v0 - 0.25 * (int(c[0]) - i)))) / Sheet.SIZE)
				st.add_vertex((row[0] as Vector3) + v * float(row[3]))
	var mesh := st.commit_to_arrays()
	_shade(mesh)
	_pour("trim", mesh, 0)


var _plane_shade: SurfaceTool      ## 梧桐的影：一片片撒着的六角，漏得下太阳。叶子自己不投影，省一半

func _dapple(c: Vector3, wide: float) -> void:
	if _plane_shade == null:
		_plane_shade = SurfaceTool.new()
		_plane_shade.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 25:
		var a := i * 2.39996
		var d := wide * 0.98 * sqrt((i + 0.5) / 25.0)
		var p := frame * (c + Vector3(cos(a) * d, _deco.randf_range(-0.8, 0.8), sin(a) * d))
		var r_ := wide * _deco.randf_range(0.11, 0.20)
		var t := _deco.randf() * TAU
		for k in range(1, 5):
			for e: int in [0, k, k + 1]:
				_plane_shade.set_normal(Vector3.UP)
				_plane_shade.add_vertex(p + Vector3(cos(t + TAU * e / 6.0) * r_, 0, sin(t + TAU * e / 6.0) * r_ * 0.8))


func flush_leaves() -> void:
	super.flush_leaves()
	if _plane_shade == null:
		return
	for f: Array in _foliage:
		if str(f[2]) == "plane":
			(f[0] as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = _plane_shade.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	mi.name = "plane_shade"
	add_child(mi)
	_by_season.append([mi, ["spring", "summer", "autumn"]])
	_plane_shade = null


## 一棵梧桐：树身斑驳，四米不到分成三四根大杈，往外张开，冠在路当中搭上。low 的那棵两米就分杈，爬得上去
func plane_tree(p: Vector3, fork_h: float, top: float, wide: float, lean := Vector3.ZERO, rich := 1.0) -> void:
	var keep := _leaf_kind
	_leaf_kind = "plane"
	at(p, 0.0, func() -> void:
		var thick := 0.16 + wide * 0.042
		var fork := Vector3(0, fork_h, 0) + lean * 0.35
		var trunk := PackedVector3Array()
		for k in 9:
			var u := k / 8.0
			trunk.append(Vector3(0, -0.05, 0).lerp(fork, u) + Vector3(0.05 * sin(u * 5.0), 0, 0.04 * cos(u * 4.0) - 0.04))
		_bark(trunk, thick, thick * 0.78, 10)
		for k in 5:
			var a := TAU * k / 5.0 + 0.4
			_bark(PackedVector3Array([Vector3(0, 0.30, 0), Vector3(cos(a) * thick * 1.2, 0.08, sin(a) * thick * 1.2), Vector3(cos(a) * thick * 2.2, -0.05, sin(a) * thick * 2.2)]), thick * 0.4, thick * 0.1, 5)
		var st := _leaf_tool()
		var n := 4
		var high := top - fork_h
		var limbs: Array = []
		for i in n:
			var a := TAU * i / n + 0.5 + _deco.randf_range(-0.2, 0.2)
			var out := Vector3(cos(a), 0, sin(a))
			var tip := fork + out * wide * 0.62 + lean * 0.5 + Vector3(0, high * _deco.randf_range(0.50, 0.62), 0)
			var mid := fork.lerp(tip, 0.45) + out * wide * 0.05 + Vector3(0, high * 0.02, 0)
			_bark(PackedVector3Array([fork - Vector3(0, 0.1, 0), fork.lerp(mid, 0.5), mid, mid.lerp(tip, 0.5), tip]), thick * 0.56, thick * 0.16, 6, 0.55)
			limbs.append([PackedVector3Array([fork, mid, tip]), thick * 0.56, thick * 0.16])
			for j in 2:
				var b0 := mid.lerp(tip, 0.1 + 0.45 * j)
				tube("trunk", PackedVector3Array([b0, b0 + out.rotated(Vector3.UP, 0.9 if j else -0.9) * wide * 0.38 + Vector3(0, high * 0.16, 0)]), thick * 0.22, 5, thick * 0.06)
		var size := clampf(wide * 0.30, 0.55, 1.10)
		for g: Array in [[0.30, 0.95, 8], [0.56, 0.84, 7], [0.80, 0.50, 5], [0.95, 0.08, 1]]:
			var m := int(g[2])
			for i in m:
				var a := TAU * (i + 0.4 * (m % 2)) / m + _deco.randf_range(-0.2, 0.2)
				var rr := wide * float(g[1]) * _deco.randf_range(0.66, 0.86)
				var q := wide * _deco.randf_range(0.29, 0.39)
				puffball(st, fork + lean * 0.5 + Vector3(cos(a) * rr, high * (float(g[0]) + _deco.randf_range(-0.06, 0.06)), sin(a) * rr), Vector3(q * 1.15, q * 0.70, q * 1.15), int(clampf(q * 22.0, 15.0, 34.0) * rich), size, 6)
		_dapple(fork + lean * 0.5 + Vector3(0, high * 0.45, 0), wide)
		_twig_jobs.append([_leaf_kind, p, limbs, wide * 0.42])
		solid(-thick * 1.1, thick * 1.1, -thick * 1.1, thick * 1.1, 3.0))
	_leaf_kind = keep


## 沿路量出来的一点（平面图坐标）：从 a 往 c 走 u 米，往左手偏 off 米
func beside(a: Array, c: Array, u: float, off: float) -> Vector2:
	var p := Vector2(a[0], a[1])
	var w := (Vector2(c[0], c[1]) - p).normalized()
	return p + w * u + Vector2(-w.y, w.x) * off


func _plane_road() -> void:
	var pts: Dictionary = P0["点"]
	var c0: Array = pts["梧桐路口"]
	var c1: Array = pts["梧桐路"]
	var c2: Array = pts["背街"]
	var c3: Array = pts["梧桐路西"]
	# 两边的石板便道，高出来一指，路牙子一条
	for run: Array in [[c0, c1], [c1, c2], [c2, c3]]:
		var long := pt(run[0]).distance_to(pt(run[1]))
		for s: float in [-1.0, 1.0]:
			var q := PackedVector2Array()
			for e: Array in [[-0.3, 3.55], [long + 0.3, 3.55], [long + 0.3, 2.35], [-0.3, 2.35]]:
				q.append(beside(run[0], run[1], e[0], s * float(e[1])))
			slab("flagstone", q, 0.016)
			var k0 := beside(run[0], run[1], -0.3, s * 2.35)
			var k1 := beside(run[0], run[1], long + 0.3, s * 2.35)
			at((pt([k0.x, k0.y]) + pt([k1.x, k1.y])) * 0.5, atan2(-(pt([k1.x, k1.y]) - pt([k0.x, k0.y])).z, (pt([k1.x, k1.y]) - pt([k0.x, k0.y])).x), func() -> void:
				bx("curb", -long * 0.5 - 0.3, long * 0.5 + 0.3, -0.05, 0.03, -0.09, 0.09))
	# 梧桐：两边错开种，冠在头顶搭成一道拱。往路当中歪一点
	for q: Array in [[c0, c1, 2.6, 2.75], [c0, c1, 9.0, 2.75], [c0, c1, 13.6, -2.75], [c0, c1, 20.6, -2.75], [c0, c1, 21.5, 2.75], [c1, c2, 2.8, 2.75], [c1, c2, 6.6, -2.75], [c1, c2, 12.5, 2.75], [c1, c2, 17.2, 2.75], [c1, c2, 17.6, -2.75], [c2, c3, 4.0, 2.75], [c2, c3, 8.0, -2.75]]:
		var p := beside(q[0], q[1], q[2], q[3])
		var in_ := beside(q[0], q[1], q[2], 0.0) - p
		plane_tree(pt([p.x, p.y]), 3.5 + 0.3 * (int(q[2]) % 2), 9.4 + 0.5 * (int(q[2]) % 3), 4.1, Vector3(in_.x, 0, -in_.y).normalized() * 0.9)
		_tree_pit(pt([p.x, p.y]))
	# 爬得上去的那棵：矮杈，粗
	plane_tree(pt([-47.4, -37.6]), 2.3, 8.8, 4.3, Vector3(0.3, 0, 0.5), 1.1)
	_tree_pit(pt([-47.4, -37.6]))
	# 铸铁路灯
	for q: Array in [[-38.0, -34.6], [-26.2, -38.9], [-60.2, -40.8]]:
		iron_lamp(pt(q))
	_villa_stop()
	# 扫成一堆的叶子；秋天一地都是
	_leaf_heap(pt([-51.0, -40.9]))
	season_only(["autumn"], func() -> void:
		for run: Array in [[c0, c1], [c1, c2]]:
			for i in 190:
				var p := beside(run[0], run[1], _deco.randf() * pt(run[0]).distance_to(pt(run[1])), _deco.randf_range(-3.3, 3.3))
				_fallen(pt([p.x, p.y]), _deco.randf_range(0.10, 0.19)))
	season_only(["summer", "spring"], func() -> void:
		for i in 46:
			var p := beside(c0, c2, _deco.randf() * 45.0, _deco.randf_range(-3.2, 3.2))
			_fallen(pt([p.x, p.y]), _deco.randf_range(0.07, 0.13), [Color("#8fa552"), Color("#b5a04e"), Color("#6f8a48")]))
	# 长椅、邮筒、自行车
	for q: Array in [[-31.4, -39.55, 0.16, 1.0], [-60.3, -34.40, 0.096, -1.0]]:
		stand(q[0], q[1], q[2], q[3], func() -> void:
			prop("bench_park", Vector3.ZERO, 0.0, 1.35)
			solid(-0.8, 0.8, -0.35, 0.35, 0.9))
	stand(-39.9, -34.75, 0.1, -1.0, _pillar_box)
	stand(-31.9, -33.75, -1.0, -0.16, func() -> void:
		prop("bicycle", Vector3.ZERO, 0.0, 1.25)
		solid(-1.1, 1.1, -0.3, 0.3, 1.0))


func _tree_pit(p: Vector3) -> void:
	at(p, 0.0, func() -> void:
		for i in 4:
			side(1.3, 1.3, i, func(w: float) -> void: bx("curb", -w * 0.5, w * 0.5, 0.0, 0.05, -0.08, 0.0))
		bx("earth", -0.58, 0.58, 0.0, 0.03, -0.58, 0.58)
		small(func() -> void: _tufts(-0.5, 0.5, -0.5, 0.5, 9, 0.14, 0.02)))


func _fallen(p: Vector3, s: float, cols: Array = [Color("#d6963f"), Color("#b8683a"), Color("#c9a94a"), Color("#a5532f")]) -> void:
	var st := _tool("flat")
	var a := _deco.randf() * TAU
	var col: Color = cols[_deco.randi() % cols.size()]
	var y := 0.032 + _deco.randf() * 0.012
	var v: Array = []
	for k in 5:      # 五个尖的一片：当中鼓一点
		var r_ := s * (1.0 if k % 2 == 0 else 0.62)
		v.append(p + Vector3(cos(a + TAU * k / 5.0) * r_, y, sin(a + TAU * k / 5.0) * r_))
	for k in 3:
		_face3(st, v[0], v[k + 1], v[k + 2], Vector3.UP, col)


func _leaf_heap(p: Vector3) -> void:
	season_only(["autumn"], func() -> void:
		at(p, 0.3, func() -> void:
			ell(Vector3(0, 0.02, 0), Vector3(1.05, 0.44, 0.72), Color("#b8783a"), 12, 6)
			for i in 90:
				var a := _deco.randf() * TAU
				var u := sqrt(_deco.randf())
				_fallen(Vector3(cos(a) * 1.15 * u, 0.44 * sqrt(maxf(0.0, 1.0 - u * u)) + 0.01, sin(a) * 0.82 * u), 0.15)))
	season_only(["spring", "summer", "winter"], func() -> void:
		at(p, 0.3, func() -> void:
			for i in 26:
				var a := _deco.randf() * TAU
				var u := _deco.randf()
				_fallen(Vector3(cos(a) * 0.55 * u, 0.02 + 0.10 * (1.0 - u), sin(a) * 0.45 * u), 0.13, [Color("#a98a4a"), Color("#8c8a4c"), Color("#9a6a3c")])))
	stand(-49.9, -41.2, 0.2, 1.0, func() -> void:      # 靠着墙的大扫帚
		rod([Vector3(0, 0.0, 0.10), Vector3(0.12, 1.9, -0.22)], 0.022, Color("#a9875f"), 5)
		for k in 9:
			rod([Vector3(0.02, 0.5, 0.0), Vector3(-0.24 + k * 0.06, 0.02, 0.14)], 0.014, Color("#8a7a4a"), 3))


## 铸铁路灯：一朵奶白的玉兰灯罩，四片铁叶子托着，杆上有花
func iron_lamp(p: Vector3, h := 3.9) -> void:
	at(p, 0.0, func() -> void:
		lathe(Vector3.ZERO, [[0.24, 0.0], [0.24, 0.10], [0.17, 0.18], [0.15, 0.62], [0.18, 0.68], [0.09, 0.80], [0.065, 1.1], [0.05, h - 0.3], [0.09, h - 0.22], [0.05, h - 0.12], [0.11, h]], GATE_IRON, 10)
		for s: float in [-1.0, 1.0]:
			rod([Vector3(0, h - 0.62, 0), Vector3(s * 0.20, h - 0.50, 0), Vector3(s * 0.26, h - 0.30, 0), Vector3(s * 0.12, h - 0.24, 0)], 0.016, GATE_IRON, 4)
		lathe(Vector3(0, h, 0), [[0.08, 0.0], [0.165, 0.045], [0.225, 0.12], [0.255, 0.21], [0.255, 0.30], [0.225, 0.39], [0.165, 0.47], [0.085, 0.525], [0.0, 0.54]], Color("#fff1cf"), 16, "glow")
		lathe(Vector3(0, h + 0.50, 0), [[0.11, 0.0], [0.10, 0.05], [0.035, 0.09], [0.05, 0.14], [0.03, 0.18], [0.0, 0.25]], GATE_IRON, 8)
		for k in 4:
			var a := TAU * k / 4.0 + PI / 4.0
			var d := Vector3(cos(a), 0, sin(a))
			rod([d * 0.07 + Vector3(0, h - 0.04, 0), d * 0.20 + Vector3(0, h + 0.05, 0), d * 0.275 + Vector3(0, h + 0.20, 0), d * 0.31 + Vector3(0, h + 0.25, 0)], 0.014, GATE_IRON, 4)
		_add_lamp(Vector3(0, h - 0.1, 0), Color(1.0, 0.78, 0.50), 9.5, 1.6, 0.0, HIGH_LAMP)
		halo(Vector3(0, h + 0.3, 0), 1.0, Color(1.0, 0.76, 0.46), 0.7)
		solid(-0.2, 0.2, -0.2, 0.2, 1.0))


func _pillar_box() -> void:
	lathe(Vector3.ZERO, [[0.30, 0.0], [0.30, 0.14], [0.25, 0.18], [0.25, 1.30], [0.31, 1.36], [0.27, 1.48], [0.0, 1.58]], Color("#3f7a5c"), 14, "enamel")
	bx("c", -0.14, 0.14, 1.10, 1.15, 0.22, 0.262, INK_LINE)
	bx("flat", -0.13, 0.13, 0.62, 0.92, 0.24, 0.258, TRIM)
	words("邮政", Vector3(0, 1.245, 0.27), 0.0030, Color("#f2d26a"), 20.0)
	solid(-0.3, 0.3, -0.3, 0.3, 1.4)

const INK_LINE := Color("#1c2a24")


func _villa_stop() -> void:
	stand(-54.0, -41.4, 0.1, 1.0, func() -> void: stop_pole("梧桐路"))


## 一根杆的公交站牌，+Z 朝路
func stop_pole(name_: String) -> void:
	pole(Vector3.ZERO, 0.05, 3.1, Color("#8f9698"), 0.045, 8)
	cyl("c", Vector3.ZERO, 0.22, 0.20, 0.08, 10, Color("#8f8b84"))
	bx("enamel", -0.42, 0.42, 2.10, 2.98, 0.05, 0.09, Color("#f2ecdd"))
	bx("enamel", -0.42, 0.42, 2.68, 2.98, 0.09, 0.096, Color("#2E8B7A"))
	words(name_, Vector3(0, 2.83, 0.11), 0.0050, Color("#f7f1e2"), 40.0)
	for k in 4:
		bx("flat", -0.34, 0.34, 2.56 - k * 0.11, 2.60 - k * 0.11, 0.09, 0.094, Color("#6b6a68"))
	bx("enamel", -0.34, 0.34, 1.30, 1.90, 0.05, 0.08, Color("#f2ecdd"))
	for k in 5:
		bx("flat", -0.27, 0.27, 1.76 - k * 0.09, 1.79 - k * 0.09, 0.08, 0.084, Color("#8a8884"))
	solid(-0.2, 0.2, -0.2, 0.2, 1.0)


# ---------------------------------------------------------------- 挂白帘子的洋房：河沿东头的诊所

func _clinic() -> void:
	var o := villa_lot("洋房", 0)
	at(o.at, o.yaw, func() -> void:
		var h: float = o.h
		side(o.long, o.deep, 0, func(w: float) -> void:      # 朝河
			# 门在东头：平面图 x=-5.5
			var it: Array = [["d", -2.3, 1.3, 2.75, Color("#dfe5df")], ["pipe", w * 0.5 - 0.25]]
			for x: float in [-4.7, 0.3, 2.6, 4.7]:
				it.append(["v", x, 1.15, 1.15, 1.55, "curt shut box"])
			for x: float in [-4.7, -2.3, 0.3, 2.6, 4.7]:
				it.append(["v", x, 4.0, 1.05, 1.5, "curt arch box"])
			front(w, h, "chalkwall", it)
			quoins(w, h - 0.5)
			_blade(-3.55, 3.55, "诊\n所", Color("#2f7a5b"), Color("#f5f1e6"), 1.15, 0.5)      # 从铁桥那头过来老远就看见
			# 门上的小雨搭、白灯罩、牌子、红十字
			bx("c", -3.2, -1.4, 2.98, 3.10, 0.0, 0.95, TRIM)
			for s: float in [-0.75, 0.75]:
				rod([Vector3(-2.3 + s, 3.0, 0.85), Vector3(-2.3 + s, 2.5, 0.05)], 0.022, GATE_IRON, 5)
			ell(Vector3(-2.3, 2.84, 0.5), Vector3(0.16, 0.14, 0.16), Color("#fff6de"), 10, 6, "glow")
			_add_lamp(Vector3(-2.3, 2.5, 1.0), Color(1.0, 0.90, 0.72), 6.0, 1.2)
			bx("enamel", -1.32, -0.92, 1.35, 2.35, 0.06, 0.10, Color("#f5f1e6"))
			words("河\n沿\n诊\n所", Vector3(-1.12, 1.72, 0.112), 0.0031, Color("#2b5f58"), 40.0)
			for e: Array in [[0.045, 0.14], [0.14, 0.045]]:
				bx("flat", -1.12 - float(e[0]), -1.12 + float(e[0]), 2.22 - float(e[1]) * 0.6, 2.22 + float(e[1]) * 0.6, 0.10, 0.106, Color("#c9372f"))
			small(func() -> void:
				for x: float in [-3.35, -1.25]:
					lathe(Vector3(x, 0, 0.30), [[0.14, 0.0], [0.20, 0.26], [0.18, 0.26]], Color("#b56a4c"), 10)
					_bloom_patch(x - 0.12, x + 0.12, 0.2, 0.4, 0.26, 0.34, [Color("#f2e6d8"), Color("#e7a0ae")], 9.0))
			plaque(-3.42, 1.72)
			for x: float in [-3.35, -1.25]:
				solid(x - 0.2, x + 0.2, 0.1, 0.5, 0.6)
			# 窗底下一台老磅秤，谁都能站上去称称
			bx("enamel", -0.05, 0.55, 0.0, 0.10, 0.18, 0.68, Color("#7f9a8c"))
			bx("metal", 0.0, 0.5, 0.10, 0.115, 0.26, 0.64)
			bx("enamel", 0.19, 0.31, 0.1, 1.30, 0.14, 0.24, Color("#7f9a8c"))
			bx("enamel", -0.02, 0.52, 1.30, 1.40, 0.13, 0.25, Color("#e9e4d6"))
			for k in 9:
				bx("flat", 0.03 + k * 0.055, 0.04 + k * 0.055, 1.33, 1.37, 0.25, 0.253, INK_LINE)
			bx("metal", 0.34, 0.40, 1.27, 1.43, 0.24, 0.28)
			solid(-0.05, 0.55, 0.1, 0.7, 1.3))
		for i in [1, 2, 3]:
			side(o.long, o.deep, i, func(w: float) -> void: front(w, h, "chalkwall", _rows(w, h, "curt", i * 3 + 1) + ([["ivy", w * 0.2, 1.6, 1.7, 1.7, 110]] if i == 2 else [])))
		_solid_core(o.long, o.deep, h)
		villa_roof(o.long, o.deep, h, 2.0, "redroof", 0.5, [[-3.0, 0], [3.0, 0]], [[1.0, -0.6]]))


## 两层规规矩矩的窗：没什么可说的那几面也得像个人家
func _rows(w: float, h: float, how: String, turn: int) -> Array:
	var it: Array = []
	var n := maxi(1, int(w / 2.5))
	for f in int(h / 3.05):
		for j in n:
			if (j + f + turn) % 7 == 3:
				continue
			it.append(["v", (float(j) + 0.5 - n * 0.5) * w / n, 1.15 + f * 3.0, 0.95, 1.45, how])
	it.append(["pipe", w * 0.5 - 0.2])
	return it


# ---------------------------------------------------------------- 大书店

func _bookshop() -> void:
	var o := villa_lot("书店")
	at(o.at, o.yaw, func() -> void:
		var h: float = o.h
		side(o.long, o.deep, 2, func(w: float) -> void:      # 朝梧桐路。门在平面图 x=-27.5
			front(w, h, "redbrick", [["gap", -4.1, 0.5, 2.9, 2.15], ["d", 0.0, 1.25, 2.65, Color("#2f6a5b")], ["gap", 1.05, 0.5, 2.9, 2.15],
				["v", -3.2, 4.0, 1.2, 1.5, "box"], ["v", -1.1, 4.0, 1.2, 1.5, ""], ["v", 1.1, 4.0, 1.2, 1.5, ""], ["v", 3.2, 4.0, 1.2, 1.5, "box"]], 3.35)
			quoins(w, h - 0.5)
			for c: float in [-2.65, 2.5]:
				small(func() -> void: _book_rows(c, 2.9))
				_book_window(c, 2.9)
			# 招牌：一长条深绿底金字，上头一排小灯
			era_only(["now"], func() -> void: _fascia("梧 桐 大 书 店", 0.0, 3.01, 8.3, 0.58, 0.11, Color("#2b5a4e"), Color("#f0cf7c"), 0.0105))
			era_only(["mil"], func() -> void: _light_box("梧 桐 大 书 店", 0.0, 3.01, 8.4, 0.58, 0.06, Color("#2b5a4e"), Color("#f0cf7c"), 0.0105))
			era_only(["old"], func() -> void:
				bx("enamel", -4.25, 4.25, 2.72, 3.30, 0.05, 0.14, Color("#2b5a4e"))
				words("梧 桐 大 书 店", Vector3(0, 3.01, 0.16), 0.0105, Color("#f0cf7c"), 55.0))
			plaque(0.95, 1.75)
			bx("c", -4.32, 4.32, 3.30, 3.36, 0.0, 0.22, TRIM)
			for x: float in [-3.2, 0.0, 3.2]:
				rod([Vector3(x, 3.36, 0.1), Vector3(x, 3.62, 0.35), Vector3(x, 3.50, 0.48)], 0.014, GATE_IRON, 4)
				lathe(Vector3(x, 3.38, 0.48), [[0.11, 0.0], [0.05, 0.10], [0.03, 0.13]], Color("#2b5a4e"), 8)
			_add_lamp(Vector3(0, 2.5, 1.1), Color(1.0, 0.82, 0.55), 7.5, 1.4, 0.25)
			# 门边挂一串铜管风铃，声音表里响的就是它
			rod([Vector3(0.80, 2.72, 0.05), Vector3(0.80, 2.74, 0.42)], 0.014, GATE_IRON, 4)
			small(func() -> void:
				lathe(Vector3(0.80, 2.62, 0.42), [[0.085, 0.0], [0.085, 0.02], [0.0, 0.05]], Color("#7a4a34"), 8)
				for i in 5:
					var a := TAU * i / 5.0
					var c := Vector3(0.80 + cos(a) * 0.065, 2.60, 0.42 + sin(a) * 0.065)
					rod([c, c - Vector3(0, 0.22 + 0.035 * i, 0)], 0.011, Color("#e0b04c"), 4)
				bx("c", 0.765, 0.835, 2.12, 2.24, 0.415, 0.425, Color("#D9485F")))
			# 竖着挑出来的旗招
			rod([Vector3(4.2, 4.9, 0.0), Vector3(4.2, 4.9, 0.85)], 0.02, GATE_IRON, 5)
			bx("c", 4.18, 4.22, 3.75, 4.88, 0.15, 0.80, Color("#a63f4e"))
			for s: float in [-1.0, 1.0]:
				at(Vector3(4.2 + s * 0.026, 4.32, 0.48), s * PI * 0.5, func() -> void: words("书", Vector3.ZERO, 0.0150, Color("#f5e7c8"), 45.0))
			awning(-4.2, -1.1, 2.52, 0.1, 1.05, 0.30, ["#2E8B7A", "#f0e7d3"])
			awning(1.0, 4.1, 2.52, 0.1, 1.05, 0.30, ["#2E8B7A", "#f0e7d3"]))
		side(o.long, o.deep, 0, func(w: float) -> void: front(w, h, "redbrick", _rows(w, h, "", 2)))
		side(o.long, o.deep, 1, func(w: float) -> void: front(w, h, "redbrick", [["v", 0.0, 4.0, 1.0, 1.4, "arch"], ["ivy", 0.1, 2.2, 1.3, 2.2, 150]]))
		side(o.long, o.deep, 3, func(w: float) -> void: front(w, h, "redbrick", [["v", 0.0, 4.0, 1.0, 1.4, "arch"], ["v", 0.0, 1.2, 1.0, 1.4, ""], ["pipe", 1.2]]))
		_solid_core(o.long, o.deep - 1.0, h)
		villa_roof(o.long, o.deep, h, 1.7, "slate", 0.45, [[-2.6, 2], [0.0, 2], [2.6, 2]], [[3.2, 0.3]]))
	_book_cart()


## 橱窗里的书：三排书脊（总图上的 spine），三本大的立着
func _book_rows(c: float, w: float) -> void:
	var z := -0.62
	for k in 3:
		var y := 0.62 + k * 0.62
		if k > 0:
			bx("wood", c - w * 0.5, c + w * 0.5, y - 0.05, y, z, z + 0.26)
		bx("flat", c - w * 0.5 + 0.03, c + w * 0.5 - 0.03, y, y + 0.33, z + 0.03, z + 0.19, Color("#cfc2a4"))      # 书口
		var r_ := Sheet.cut("spine")
		Sheet.quad(self, Rect2(r_.position + Vector2(620.0 * k + c * 130.0, 0), Vector2(r_.size.y * (w - 0.06) / 0.44, r_.size.y)), Vector3(c - w * 0.5 + 0.03, y, z + 0.20), Vector3(c + w * 0.5 - 0.03, y, z + 0.20), Vector3(c + w * 0.5 - 0.03, y + 0.44, z + 0.20), Vector3(c - w * 0.5 + 0.03, y + 0.44, z + 0.20), Color.WHITE, 0.25)
	for q: Array in [[-0.8, Color("#a63f4e")], [0.0, Color("#3f6a9a")], [0.8, Color("#d8b04a")]]:
		bc("c", Vector3(c + float(q[0]), 0.84, -0.20), Vector3(0.42, 0.56, 0.05), 0.0, -0.22, q[1])
		bc("flat", Vector3(c + float(q[0]), 0.90, -0.165), Vector3(0.28, 0.14, 0.01), 0.0, -0.22, TRIM)


## 橱窗：灯亮着
func _book_window(c: float, w: float) -> void:
	var z := -0.62
	bx("shop_wall", c - w * 0.5, c + w * 0.5, 0.5, 2.65, z - 0.04, z)
	bx("wood", c - w * 0.5, c + w * 0.5, 0.44, 0.56, z, 0.02)
	for s: float in [-1.0, 1.0]:
		bx("shop_wall", c + s * w * 0.5, c + s * (w * 0.5 + 0.03), 0.5, 2.65, z, -0.05)
	for e: float in [-0.5, -0.167, 0.167, 0.5]:
		bx("enamel", c + e * w - 0.035, c + e * w + 0.035, 0.5, 2.65, -0.06, 0.03, Color("#2f6a5b"))
	bx("enamel", c - w * 0.5, c + w * 0.5, 2.10, 2.16, -0.05, 0.02, Color("#2f6a5b"))
	bx("enamel", c - w * 0.5 - 0.06, c + w * 0.5 + 0.06, 0.40, 0.52, -0.05, 0.08, Color("#2f6a5b"))


## 门口的旧书车
func _book_cart() -> void:
	stand(-25.3, -33.9, 0.16, -1.0, func() -> void:
		bx("wood", -0.75, 0.75, 0.55, 0.62, -0.34, 0.34)
		for s: float in [-0.75, 0.75]:
			bx("wood", s - 0.025, s + 0.025, 0.55, 1.05, -0.34, 0.34)
		bx("wood", -0.75, 0.75, 0.86, 0.90, -0.30, 0.02)
		for x: float in [-0.55, 0.55]:
			_ring("rubber", Vector3(x, 0.28, 0.36), 0.26, 0.03)
			_ring("rubber", Vector3(x, 0.28, -0.36), 0.26, 0.03)
			rod([Vector3(x, 0.28, -0.36), Vector3(x, 0.28, 0.36)], 0.02, IRON, 4)
			rod([Vector3(x, 0.28, 0.0), Vector3(x, 0.58, 0.0)], 0.02, IRON, 4)
		for row: Array in [[0.62, 0.20, 300.0], [0.90, -0.14, 1100.0]]:
			var y: float = row[0]
			bx("flat", -0.70, 0.70, y, y + 0.20, float(row[1]) - 0.10, float(row[1]) + 0.09, Color("#cfc2a4"))
			for s: float in [1.0, -1.0]:
				var r_ := Sheet.cut("spine")
				var zz := float(row[1]) + s * 0.105
				Sheet.quad(self, Rect2(r_.position + Vector2(row[2], 0), Vector2(r_.size.y * 1.40 / 0.27, r_.size.y)), Vector3(-0.70 * s, y, zz), Vector3(0.70 * s, y, zz), Vector3(0.70 * s, y + 0.27, zz), Vector3(-0.70 * s, y + 0.27, zz))
		bx("c", -0.30, 0.30, 1.06, 1.34, -0.32, -0.29, Color("#f2ecdd"))
		words(pick({"old": "旧书 一毛", "mil": "旧书 一元", "now": "旧书 五元"}), Vector3(0, 1.20, -0.28), 0.0036, Color("#a63f4e"), 25.0)
		era_only(["now"], func() -> void: scan(Vector3(0.44, 1.20, -0.29)))
		solid(-0.8, 0.8, -0.42, 0.42, 1.0))


# ---------------------------------------------------------------- 爬山虎那栋：尖山墙、半截木头架子

func _ivy_house() -> void:
	var o := villa_lot("洋房", 1)
	at(o.at, o.yaw, func() -> void:
		var h: float = o.h
		side(o.long, o.deep, 2, func(w: float) -> void:
			front(w, h, "rosewall", [["d", 2.6, 1.2, 2.6, Color("#70402f"), "arch"], ["v", -2.5, 1.1, 1.5, 1.6, ""], ["v", 0.3, 1.1, 1.0, 1.6, "stain"], ["v", -2.5, 4.0, 1.3, 1.45, "shut"], ["v", 2.6, 4.0, 1.0, 1.45, "shut"], ["v", 0.3, 4.0, 0.9, 1.4, ""],
				["ivy", -3.5, 2.6, 0.8, 2.7, 210], ["ivy", -0.9, 3.1, 1.5, 0.6, 150], ["ivy", 3.7, 4.6, 0.6, 1.5, 90]])
			bx("liugang", -w * 0.5, 1.9, 0.0, 0.95, 0.0, 0.06)
			_wall_lamp(3.6, 2.3)
			bx("enamel", 1.33, 1.63, 1.78, 1.98, 0.06, 0.08, Color("#2f4f8a"))
			words("十二号", Vector3(1.48, 1.88, 0.086), 0.0030, Color("#f7f1e2"), 20.0)
			plaque(1.36, 1.40))
		for i in [0, 1, 3]:
			side(o.long, o.deep, i, func(w: float) -> void: front(w, h, "rosewall", _rows(w, h, "", i) + [["ivy", -w * 0.2, 2.8, w * 0.3, 2.8, int(w * 34.0)]]))
		_solid_core(o.long, o.deep, h)
		villa_roof(o.long, o.deep, h, 1.5, "slate", 0.4, [], [[-3.1, 0.2]])
		# 朝路一道尖山墙，木头架子露在外头
		for q: Array in [[-2.5, 3.2], [2.6, 2.6]]:
			at(Vector3(q[0], 0, -o.deep * 0.5), PI, func() -> void:
				var half: float = float(q[1]) * 0.5
				var up := half * 1.15
				prism([Vector2(-half, h - 0.3), Vector2(half, h - 0.3), Vector2(0, h - 0.3 + up)], -0.2, 0.10, Color.WHITE, Transform3D.IDENTITY, "chalkwall")
				var beam_ := Color("#5b3b2b")
				bx("c", -half, half, h - 0.34, h - 0.18, 0.08, 0.16, beam_)
				bx("c", -0.07, 0.07, h - 0.3, h + up - 0.5, 0.10, 0.15, beam_)
				for s: float in [-1.0, 1.0]:
					r(Vector3(s * half * 0.42, h - 0.02, 0.12), Vector3(0.10, half * 0.9, 0.05), 0.0, 0.0, s * 0.7, beam_)
					var n := Vector3(s * up, half, 0).normalized()
					quad(along("slate"), Vector3(s * (half + 0.25), h - 0.45, 0.35), Vector3(s * (half + 0.25), h - 0.45, -1.9), Vector3(0, h + up - 0.18, -1.9), Vector3(0, h + up - 0.18, 0.35), n)
					quad("c", Vector3(s * (half + 0.25), h - 0.45, 0.36), Vector3(0, h + up - 0.18, 0.36), Vector3(0, h + up - 0.38, 0.36), Vector3(s * (half + 0.25), h - 0.65, 0.36), Vector3.BACK, beam_)
					quad("c", Vector3(s * (half + 0.25), h - 0.47, 0.35), Vector3(s * (half + 0.25), h - 0.47, 0.0), Vector3(0, h + up - 0.20, 0.0), Vector3(0, h + up - 0.20, 0.35), -n, beam_)))


func _wall_lamp(x: float, y: float) -> void:
	rod([Vector3(x, y - 0.1, 0.02), Vector3(x, y - 0.14, 0.22), Vector3(x, y + 0.02, 0.26)], 0.016, GATE_IRON, 4)
	lathe(Vector3(x, y + 0.02, 0.26), [[0.045, 0.0], [0.085, 0.04], [0.11, 0.11], [0.11, 0.18], [0.085, 0.26], [0.05, 0.31], [0.0, 0.33]], Color("#fff1cf"), 12, "glow")
	lathe(Vector3(x, y - 0.03, 0.26), [[0.0, 0.0], [0.06, 0.03], [0.07, 0.06]], GATE_IRON, 8)
	_add_lamp(Vector3(x, y, 0.8), Color(1.0, 0.80, 0.54), 4.6, 1.1)


# ---------------------------------------------------------------- 有灯的洋房：里头在跳舞

func _ballroom() -> void:
	var o := villa_lot("洋房", 2)
	at(o.at, o.yaw, func() -> void:
		var h: float = o.h
		side(o.long, o.deep, 0, func(w: float) -> void:      # 朝梧桐路
			var it: Array = [["d", 3.9, 1.3, 2.75, Color("#7d3a34"), "arch"]]
			for x: float in [-4.0, -1.9, 0.2]:
				it.append(["v", x, 0.95, 1.55, 2.15, "arch warm"])
			for x: float in [-4.0, -1.9, 0.2, 3.9]:
				it.append(["v", x, 4.05, 1.1, 1.5, "shut"])
			front(w, h, "cream", it, 3.3)
			# 窗里头转着圈的两对：剪影，走近了看得清
			for q: Array in [[-4.0, 0.0], [-1.9, 0.6], [0.2, -0.3]]:
				_dancers(float(q[0]), 0.98, -0.175, float(q[1]))
			_iron_balcony(-1.9, 3.95, 4.2)
			Sheet.strip(self, "garland", Vector3(-w * 0.5, 6.15, 0.012), Vector3(w * 0.5, 6.15, 0.012), 0.44, TRIM_T)
			Sheet.card(self, "cartouche", Vector3(3.9, 3.62, 0.09), 1.05, 0.79, 0.0, TRIM_T)
			_wall_lamp(2.7, 2.5)
			plaque(2.32, 1.55)
			_wall_lamp(5.0, 2.5)
			_add_lamp(Vector3(-1.9, 2.0, 1.3), Color(1.0, 0.80, 0.50), 7.0, 1.5)
			small(func() -> void:
				for x: float in [-3.5, -1.9, -0.4]:
					lathe(Vector3(x, 3.95, 0.55), [[0.10, 0.0], [0.15, 0.22], [0.14, 0.22]], Color("#b56a4c"), 8)
					_bloom_patch(x - 0.14, x + 0.14, 0.42, 0.68, 4.17, 0.32, [Color("#d9485f"), Color("#e7a0ae")], 9.0)))
		side(o.long, o.deep, 1, func(w: float) -> void: front(w, h, "cream", [["v", -1.0, 1.1, 1.0, 1.6, "shut"], ["v", 1.1, 1.1, 0.9, 1.6, "arch"], ["v", -1.0, 4.05, 1.0, 1.5, ""], ["v", 1.1, 4.05, 0.9, 1.5, ""]], 3.3))
		side(o.long, o.deep, 2, func(w: float) -> void: front(w, h, "cream", _rows(w, h, "shut", 4) + [["ivy", -2.0, 1.5, 2.2, 1.5, 160]], 3.3))
		side(o.long, o.deep, 3, func(w: float) -> void: front(w, h, "cream", _rows(w, h, "", 1) + [["ivy", 0.6, 3.0, 1.2, 3.0, 170]], 3.3))
		_solid_core(o.long, o.deep, h)
		villa_roof(o.long, o.deep, h, 1.9, "redroof", 0.55, [[-3.4, 0], [3.2, 0]], [[0.6, 0.5], [-4.2, -0.4]]))


func _dancers(cx: float, y: float, z: float, lean: float) -> void:
	var col := Color("#6a4440")
	for s: float in [-1.0, 1.0]:
		var x := cx + s * 0.20
		var skirt := s > 0.0
		prism([Vector2(x - (0.24 if skirt else 0.10), y), Vector2(x + (0.30 if skirt else 0.10), y), Vector2(x + 0.10, y + 0.78), Vector2(x + 0.12, y + 1.18), Vector2(x - 0.12, y + 1.18), Vector2(x - 0.09, y + 0.78)], z, z + 0.004, col, Transform3D.IDENTITY, "flat")
		prism(arc(x - s * 0.03, y + 1.33, 0.10, 0.12, 10, 0.0, TAU - 0.5), z, z + 0.004, col, Transform3D.IDENTITY, "flat")
	r(Vector3(cx, y + 1.06, z + 0.002), Vector3(0.34, 0.07, 0.004), 0.0, 0.0, 0.1 + lean * 0.2, col, "flat")
	r(Vector3(cx + 0.38, y + 1.22, z + 0.002), Vector3(0.42, 0.055, 0.004), 0.0, 0.0, 0.35 + lean * 0.3, col, "flat")


# ---------------------------------------------------------------- 疙瘩砖那栋：门廊、八角窗

func _brick_house() -> void:
	var o := villa_lot("洋房", 3)
	at(o.at, o.yaw, func() -> void:
		var h: float = o.h
		side(o.long, o.deep, 0, func(w: float) -> void:      # 朝梧桐路
			front(w, h, "liugang", [["d", 0.3, 1.4, 2.8, Color("#3f5f4f"), "arch"], ["v", 2.9, 1.1, 1.2, 1.7, "arch"], ["v", 0.3, 4.0, 1.5, 1.55, "arch"], ["v", 2.9, 4.0, 1.2, 1.5, ""], ["gap", -4.0, 0.0, 2.2, 5.6]])
			quoins(w, h - 0.5)
			_bump_bricks(w, h)
			_bay(-2.9, 2.2, 5.6, "liugang")
			for s: float in [-1.0, 1.0]:      # 门边两根扭着劲的柱子
				var x := 0.3 + s * 0.98
				lathe(Vector3(x, 0, 0.20), [[0.17, 0.0], [0.17, 0.16], [0.10, 0.24], [0.12, 0.8], [0.09, 1.4], [0.12, 2.0], [0.10, 2.6], [0.17, 2.72], [0.17, 2.9]], TRIM, 10)
			bx("c", -0.95, 1.55, 2.90, 3.10, 0.0, 0.42, TRIM)
			_wall_lamp(1.75, 2.3)
			plaque(1.90, 1.50, 0.09))
		side(o.long, o.deep, 1, func(w: float) -> void:
			front(w, h, "liugang", _rows(w, h, "arch", 0) + [["iron", 0.0, 3.1, 2.0]])
			quoins(w, h - 0.5)
			_bump_bricks(w, h))
		side(o.long, o.deep, 2, func(w: float) -> void:
			front(w, h, "liugang", _rows(w, h, "", 5) + [["ivy", 1.5, 2.5, 2.2, 2.5, 260]])
			quoins(w, h - 0.5))
		side(o.long, o.deep, 3, func(w: float) -> void:
			front(w, h, "liugang", _rows(w, h, "", 3))
			quoins(w, h - 0.5)
			_bump_bricks(w, h))
		_solid_core(o.long, o.deep, h)
		villa_roof(o.long, o.deep, h, 2.6, "slate", 0.5, [[0.3, 0], [0.0, 2]], [[3.2, 1.0], [-3.4, -1.4]]))


## 墙上一块块鼓出来的砖疙瘩
func _bump_bricks(w: float, h: float) -> void:
	for i in int(w * h * 0.55):
		var x := _deco.randf_range(-0.47, 0.47) * w
		var y := 0.8 + 0.13 * _deco.randi_range(0, int((h - 1.5) / 0.13))
		if _openings.any(func(o: Rect2) -> bool: return o.grow_individual(0.34, 0.24, 0.34, 0.30).has_point(Vector2(x, y))):
			continue      # 别贴到门扇、玻璃上去
		bx("c", x - 0.11, x + 0.11, y, y + 0.062, 0.0, 0.035, [Color("#8a5a48"), Color("#5c382f"), Color("#a06a50")][i % 3])


## 鼓出来的八角窗，两层通着，顶上一个小尖帽
func _bay(cx: float, w: float, h: float, key: String) -> void:
	var out := 0.48
	var half := w * 0.5
	var inn := half - 0.42
	bx("cellar", cx - half + 0.1, cx + half - 0.1, 0.0, h, -0.5, 0.0)
	for e: Array in [[Vector2(-inn, out), Vector2(inn, out)], [Vector2(inn, out), Vector2(half, 0.0)], [Vector2(-half, 0.0), Vector2(-inn, out)]]:
		var a: Vector2 = e[0]
		var c: Vector2 = e[1]
		var long := a.distance_to(c)
		at(Vector3(cx + (a.x + c.x) * 0.5, 0, (a.y + c.y) * 0.5), atan2(-(c - a).y, (c - a).x), func() -> void:
			var ww := long - 0.22
			wall(key, -long * 0.5, long * 0.5, 0.0, h, 0.0, 0.08, [Rect2(-ww * 0.5, 0.95, ww, 1.75), Rect2(-ww * 0.5, 3.75, ww, 1.55)])
			for y: Array in [[0.95, 1.75], [3.75, 1.55]]:
				bx("glass", -ww * 0.5, ww * 0.5, y[0], float(y[0]) + float(y[1]), -0.07, -0.06, Color(_rng.randf(), _rng.randf(), _rng.randf()))
				for q: Array in [[-ww * 0.5, ww * 0.5, 0.0, 0.07], [-ww * 0.5, ww * 0.5, float(y[1]) - 0.07, float(y[1])], [-ww * 0.5, -ww * 0.5 + 0.06, 0.0, y[1]], [ww * 0.5 - 0.06, ww * 0.5, 0.0, y[1]], [-ww * 0.5, ww * 0.5, float(y[1]) * 0.66, float(y[1]) * 0.66 + 0.05]]:
					bx("enamel", q[0], q[1], float(y[0]) + float(q[2]), float(y[0]) + float(q[3]), -0.05, 0.03, TRIM)
				if ww > 0.9:
					bx("enamel", -0.03, 0.03, y[0], float(y[0]) + float(y[1]), -0.05, 0.03, TRIM)
			for y: float in [0.86, 2.74, 3.62, h - 0.06]:
				bx("c", -long * 0.5, long * 0.5, y, y + 0.10, 0.0, 0.07, TRIM))
	var tip := Vector3(cx, h + 0.95, -0.05)
	for e: Array in [[Vector3(cx - half - 0.1, h + 0.04, 0), Vector3(cx - inn - 0.05, h + 0.04, out + 0.1)], [Vector3(cx - inn - 0.05, h + 0.04, out + 0.1), Vector3(cx + inn + 0.05, h + 0.04, out + 0.1)], [Vector3(cx + inn + 0.05, h + 0.04, out + 0.1), Vector3(cx + half + 0.1, h + 0.04, 0)]]:
		var n := ((e[1] as Vector3) - (e[0] as Vector3)).cross(tip - (e[0] as Vector3)).normalized()
		tri("c", e[0], e[1], tip, n if n.y > 0.0 else -n, Color("#5f8a78"))


# ---------------------------------------------------------------- 汽车房

func _garage() -> void:
	var o := villa_lot("汽车房")
	at(o.at, o.yaw, func() -> void:
		var h: float = o.h
		side(o.long, o.deep, 0, func(w: float) -> void:      # 朝梧桐路：两个车门，东边那个开着
			front(w, h, "redbrick", [["gap", -3.1, 0.0, 2.8, 2.5], ["gap", 0.3, 0.0, 2.8, 2.5]], 0.0)
			bx("c", -3.3, 3.3, 2.5, 2.72, 0.0, 0.10, TRIM)
			# 关着的：四扇板，上头一排玻璃
			for k in 4:
				var x := 0.3 + k * 0.7
				bx("enamel", x + 0.01, x + 0.69, 0.04, 2.46, -0.16, -0.10, SHUT)
				bx("glass", x + 0.10, x + 0.60, 1.62, 2.28, -0.10, -0.095, Color(_rng.randf(), 0.4, 0.5))
				bx("enamel", x + 0.33, x + 0.37, 1.62, 2.28, -0.10, -0.085, SHUT)
				for y: float in [0.24, 0.92]:
					bx("enamel", x + 0.10, x + 0.60, y, y + 0.54, -0.10, -0.09, SHUT.darkened(0.16))
			# 开着的那间：墙上挂着轮胎、架子上油桶，里头一盏灯
			_inside(-3.06, -0.34, 0.0, 2.9, 2.5, Color("#6a7f78"))
			_shelf(-2.9, -1.9, 0.9, 2.2, -2.86)
			for q: Array in [[-1.0, 1.75], [-0.75, 1.15]]:
				_ring("rubber", Vector3(q[0], q[1], -2.80), 0.30, 0.09)
			prop("bin_metal", Vector3(-0.75, 0, -2.4), 0.0, 1.1)
			_tube_light(-1.7, 2.36, -1.3, 5.5, 1.3, 0.6)
			for s: float in [-1.0, 1.0]:      # 两扇大门往外敞着，贴着墙
				var hx := -1.7 + s * 1.40
				at(Vector3(hx, 0, 0.02), s * 1.95 if s > 0.0 else -1.95 + PI, func() -> void:
					var a0 := 0.0 if s > 0.0 else -1.36
					bx("enamel", a0, a0 + 1.36, 0.04, 2.46, -0.03, 0.03, SHUT)
					for z: float in [0.031, -0.037]:
						bx("glass", a0 + 0.12, a0 + 1.24, 1.62, 2.28, z, z + 0.006, Color(0.4, 0.4, 0.5))
						bx("enamel", a0 + 0.12, a0 + 1.24, 0.24, 1.46, z, z + 0.006, SHUT.darkened(0.16)))
			bx("enamel", -0.55, 0.55, 2.78, 3.04, 0.04, 0.09, TRIM)
			words("汽 车 房", Vector3(0, 2.91, 0.10), 0.0052, Color("#3a3034"), 40.0)
			_wall_lamp(3.3, 2.2))
		side(o.long, o.deep, 1, func(w: float) -> void: front(w, h, "redbrick", [["v", 0.0, 1.2, 1.2, 1.2, ""], ["pipe", 1.5]], 0.0))
		side(o.long, o.deep, 2, func(w: float) -> void: front(w, h, "redbrick", [["v", -1.8, 1.2, 1.2, 1.2, ""], ["v", 1.6, 1.2, 1.2, 1.2, ""], ["ivy", 0.0, 1.6, 2.6, 1.5, 190]], 0.0))
		side(o.long, o.deep, 3, func(w: float) -> void: front(w, h, "redbrick", [["v", 0.3, 1.2, 1.2, 1.2, ""], ["ivy", -0.8, 1.8, 0.9, 1.3, 100]], 0.0))
		bx("cellar", -0.10, o.long * 0.5 - 0.24, 0.0, h - 0.05, -o.deep * 0.5 + 0.24, o.deep * 0.5 - 0.24)
		# 平顶当露台：矮栏杆、花盆、晾着的床单
		bx("felt", -o.long * 0.5, o.long * 0.5, h - 0.04, h + 0.02, -o.deep * 0.5, o.deep * 0.5)
		for i in 4:
			side(o.long, o.deep, i, func(w: float) -> void:
				bx("c", -w * 0.5 - 0.06, w * 0.5 + 0.06, h - 0.02, h + 0.14, -0.20, 0.10, TRIM)
				railing(Vector3(-w * 0.5 + 0.1, h + 0.14, -0.05), Vector3(w * 0.5 - 0.1, h + 0.14, -0.05), 0.75))
		clothesline(Vector3(-2.8, h + 1.9, -0.6), Vector3(2.8, h + 1.9, -0.6), [[1.2, 1.5, 1.3, Color("#f4efe2"), 0], [2.9, 1.3, 1.3, Color("#8fb8c4"), 1], [4.4, 1.1, 1.3, Color("#e7b9b0"), 2]])
		for x: float in [-2.8, 2.8]:
			pole(Vector3(x, h, -0.6), 0.03, 2.0, Color("#8a7a5a"), 0.03, 5)
		prop("pots_row", Vector3(-2.2, h + 0.02, 1.3), 0.0, 1.1))
	# 停在门口的黑车：车头朝西，挨着便道
	stand(-36.7, -40.0, 0.166, 1.0, func() -> void:
		at(Vector3.ZERO, 0.0, func() -> void:
			sedan(Vector3.ZERO, Color("#2b2c36"), 1.0))
		solid(-2.5, 2.5, -0.9, 0.9, 1.5)
		small(func() -> void:
			bucket(Vector3(-2.9, 0, 0.3), Color("#7f9aa2"), true)))


# ---------------------------------------------------------------- 小洋楼

func _mansion() -> void:
	var o := villa_lot("小洋楼")
	at(o.at, o.yaw, func() -> void:
		var h: float = o.h
		side(o.long, o.deep, 2, func(w: float) -> void:      # 朝花园：正门在当中
			var it: Array = [["d", 0.0, 1.9, 3.3, Color("#6d3b2c"), "arch"], ["v", 0.0, 4.55, 1.6, 2.7, "arch warm"]]
			for x: float in [-5.3, -2.85, 2.85, 5.3]:
				it.append(["v", x, 0.75, 1.35, 2.75, "arch warm" if absf(x) < 3.0 else "arch curt"])
				it.append(["v", x, 4.75, 1.25, 1.95, "box" if absf(x) < 3.0 else ""])
			front(w, h, "cream", it, 4.05)
			quoins(w, h - 0.9)
			bx("c", -w * 0.5, w * 0.5, 7.55, 7.68, 0.0, 0.08, TRIM)
			Sheet.strip(self, "garland", Vector3(-w * 0.5, 7.10, 0.012), Vector3(w * 0.5, 7.10, 0.012), 0.45, TRIM_T)
			for k in int(w / 0.55):      # 檐下一排小牛腿
				var x := -w * 0.5 + 0.3 + k * 0.55
				bx("c", x - 0.07, x + 0.07, h - 0.62, h - 0.26, 0.0, 0.30, TRIM)
			_portico())
		for i in [0, 1, 3]:
			side(o.long, o.deep, i, func(w: float) -> void:
				var it: Array = []
				var n := int(w / 2.6)
				for j in n:
					var x := (float(j) + 0.5 - n * 0.5) * w / n
					it.append(["v", x, 0.95, 1.2, 2.3, "arch" if j % 2 == 0 else "shut"])
					it.append(["v", x, 4.75, 1.2, 1.9, "shut"])
				it.append(["pipe", w * 0.5 - 0.3])
				if i != 0:
					it.append(["ivy", -w * 0.28, 2.6, 1.8, 2.7, 260])
				front(w, h, "cream", it, 4.05)
				quoins(w, h - 0.9)
				bx("c", -w * 0.5, w * 0.5, 7.55, 7.68, 0.0, 0.08, TRIM)
				Sheet.strip(self, "garland", Vector3(-w * 0.5, 7.10, 0.012), Vector3(w * 0.5, 7.10, 0.012), 0.45, TRIM_T)
				if i == 1 or i == 3:
					_iron_balcony(0.0, 4.6, 2.4))
		_solid_core(o.long, o.deep, h)
		villa_roof(o.long, o.deep, h, 3.4, "redroof", 0.65, [[-3.4, 2], [0.0, 2], [3.4, 2], [-3.0, 0], [3.0, 0]], [[-5.2, 1.0], [5.0, 1.2], [1.6, -0.6]])
		_turret(Vector3(-o.long * 0.5 + 0.2, 0, -o.deep * 0.5 + 0.2)))


func _portico() -> void:
	# 四根柱子托着二楼的大阳台
	var out := 2.0
	bx("flagstone", -2.9, 2.9, 0.0, 0.05, 0.0, out + 0.35)
	for x: float in [-2.55, -1.55, 1.55, 2.55]:
		lathe(Vector3(x, 0.05, out - 0.05), [[0.27, 0.0], [0.27, 0.16], [0.20, 0.24], [0.19, 0.9], [0.165, 3.35], [0.24, 3.48], [0.27, 3.62], [0.27, 3.72]], TRIM, 14)
		solid(x - 0.24, x + 0.24, out - 0.28, out + 0.2, 3.0)
	bx("c", -2.95, 2.95, 3.77, 4.05, 0.0, out + 0.30, TRIM)
	bx("c", -3.05, 3.05, 4.05, 4.14, 0.0, out + 0.40, TRIM.darkened(0.06))
	Sheet.lay(self, "floor_a", -2.9, 2.9, 0.02, out + 0.33, 0.054, 0.78)      # 廊下铺的花砖
	for q: Array in [[Vector3(-2.95, 3.77, out + 0.304), Vector3(2.95, 3.77, out + 0.304)], [Vector3(2.954, 3.77, out + 0.30), Vector3(2.954, 3.77, 0.02)], [Vector3(-2.954, 3.77, 0.02), Vector3(-2.954, 3.77, out + 0.30)]]:
		Sheet.strip(self, "garland", q[0], q[1], 0.28, TRIM_T)
	Sheet.card(self, "cartouche", Vector3(0, 3.98, out + 0.43), 1.15, 0.86, 0.0, TRIM_T)
	for x: float in [-2.55, -1.55, 1.55, 2.55]:      # 柱头四面各一片叶子
		for k in 4:
			var t := PI * 0.5 * k
			Sheet.card(self, "capital", Vector3(x + sin(t) * 0.235, 3.55, out - 0.05 + cos(t) * 0.235), 0.62, 0.40, t, TRIM_T)
	# 石头栏杆：一只只花瓶柱
	for i in 17:
		var x := lerpf(-2.85, 2.85, i / 16.0)
		lathe(Vector3(x, 4.14, out + 0.22), [[0.05, 0.0], [0.08, 0.20], [0.04, 0.48], [0.07, 0.62]], TRIM, 6)
	for s: float in [-1.0, 1.0]:
		for i in 5:
			lathe(Vector3(s * 2.85, 4.14, 0.25 + i * 0.42), [[0.05, 0.0], [0.08, 0.20], [0.04, 0.48], [0.07, 0.62]], TRIM, 6)
		bx("c", s * 2.85 - 0.11, s * 2.85 + 0.11, 4.76, 4.88, 0.0, out + 0.34, TRIM)
		lathe(Vector3(s * 2.85, 4.88, out + 0.22), [[0.13, 0.0], [0.08, 0.08], [0.22, 0.34], [0.24, 0.38]], TRIM, 10)
		small(func() -> void: _bloom_patch(s * 2.85 - 0.18, s * 2.85 + 0.18, out + 0.05, out + 0.40, 5.24, 0.34, [Color("#d9485f"), Color("#f2e6d8")], 9.0))
	bx("c", -2.96, 2.96, 4.76, 4.88, out + 0.10, out + 0.34, TRIM)
	# 廊下的灯、门口两盆修成球的
	rod([Vector3(0, 3.77, 1.0), Vector3(0, 3.35, 1.0)], 0.015, GATE_IRON, 4)
	lathe(Vector3(0, 2.95, 1.0), [[0.08, 0.0], [0.18, 0.12], [0.18, 0.30], [0.06, 0.42]], Color("#fff1cf"), 8, "glow")
	_add_lamp(Vector3(0, 2.8, 1.5), Color(1.0, 0.82, 0.56), 7.5, 1.5)
	for s: float in [-1.0, 1.0]:
		var x := s * 3.55
		lathe(Vector3(x, 0, 0.75), [[0.26, 0.0], [0.26, 0.10], [0.15, 0.18], [0.13, 0.34], [0.32, 0.56], [0.36, 0.72], [0.30, 0.72]], TRIM, 12)
		bush(Vector3(x, 0.62, 0.75), 0.42)
		solid(x - 0.34, x + 0.34, 0.4, 1.1, 1.4)


## 西北角的圆楼：八面，绿铜尖顶，远远就认得
func _turret(p: Vector3) -> void:
	at(p, 0.0, func() -> void:
		var apo := 1.55
		var w := 2.0 * apo * tan(PI / 8.0)
		var h := 10.2
		for k in 8:
			at(Vector3(sin(TAU * k / 8.0), 0, cos(TAU * k / 8.0)) * apo, TAU * k / 8.0, func() -> void:
				var inner: bool = k in [0, 1, 2]      # 里头挨着正房的三面不开窗
				var it: Array = [] if inner else [["v", 0.0, 1.0, 0.72, 2.3, "arch stain"], ["v", 0.0, 4.75, 0.72, 1.95, "arch stain"], ["v", 0.0, 8.15, 0.66, 1.1, ""]]
				front(w, h, "cream", it, 4.05)
				bx("c", -w * 0.5, w * 0.5, 7.55, 7.68, 0.0, 0.09, TRIM)
				bx("c", -w * 0.5 - 0.06, w * 0.5 + 0.06, h - 0.1, h + 0.08, -0.1, 0.24, TRIM)
				var e := w * 0.5 + 0.13
				tri("c", Vector3(-e, h + 0.08, 0.28), Vector3(e, h + 0.08, 0.28), Vector3(0, h + 3.3, -apo), Vector3(0, apo, 3.2).normalized(), Color("#5f8f7c") if k % 2 else Color("#6b9c88")))
		cyl("cellar", Vector3.ZERO, apo - 0.2, apo - 0.2, h, 8)
		rod([Vector3(0, h + 3.1, 0), Vector3(0, h + 4.3, 0)], 0.03, Color("#c9a24a"), 5)
		ell(Vector3(0, h + 3.5, 0), Vector3.ONE * 0.13, Color("#c9a24a"), 8, 6)
		solid(-apo, apo, -apo, apo, 9.0))


## 墙上贴的小广告：正中 x、高 y，从第 from 张起贴 n 张，高高低低
func _bills(x: float, y: float, z: float, n: int, from := 0) -> void:
	small(func() -> void:
		for i in n:
			Sheet.part(self, "flyers", from + i, 10, Vector3(x + (i - (n - 1) * 0.5) * 0.34, y + 0.07 * sin(i * 2.3 + from), z), 0.30, 0.50))


## 路上的井盖
func manhole(x: float, y: float, key := "hatch_a") -> void:
	at(pt([x, y]), 0.4 * sin(x * 3.0 + y), func() -> void:
		Sheet.lay(self, key, -0.36, 0.36, -0.36, 0.36, 0.024, 0.72))
