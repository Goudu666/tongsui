extends "res://scripts/town3d/town_kit.gd"
## 街上的零件：四面都是正脸的平房、院墙、老槐树、电线杆、各种门窗。样子写在单子里，一面墙一张单子（face 的 items）。

const HOUSE_MATS := {
	"enamel": [0, "#ffffff", "#000000", Vector2.ONE, 0.5, 0.1, 0.0, 0.0, 0.0],      # 漆面、搪瓷：没花纹的漆活都并到这儿（town_kit._plain）
	"shiny": [0, "#ffffff", "#000000", Vector2.ONE, 0.3, 0.0, 0.0, 0.0, 0.2],
	"oldbrick": [1, "#827a70", "#aca08e", Vector2(0.24, 0.065), 0.9, 1.0, 0.6, 0.2, 0.0],      # 青砖
	"redbrick": [1, "#96503f", "#b9a790", Vector2(0.24, 0.065), 0.88, 1.0, 0.5, 0.16, 0.0],     # 七十年代的红砖楼
	"lime": [6, "#d9cdb4", "#000000", Vector2.ONE, 0.92, 0.7, 0.6, 0.1, 0.0],                    # 白灰墙，旧了
	"mudwall": [6, "#b7a585", "#000000", Vector2.ONE, 0.95, 0.5, 0.7, 0.1, 0.0],                 # 麦秸泥
	"dado": [6, "#a59c8c", "#000000", Vector2.ONE, 0.92, 0.8, 0.5, 0.08, 0.0],                   # 水刷石
	"rooftile": [11, "#66625f", "#000000", Vector2(0.27, 0.24), 0.8, 1.2, 0.3, 0.12, 0.0],
	"felt": [9, "#4a4747", "#000000", Vector2(1.0, 0.9), 0.95, 1.0, 0.2, 0.1, 0.0],               # 油毡
	"yard_ground": [2, "#a09078", "#75685a", Vector2(0.3, 0.15), 0.95, 0.8, 0.5, 0.18, 0.0],      # 院里的砖地
	"lane_ground": [2, "#968c7e", "#6b6258", Vector2(0.24, 0.12), 0.95, 0.8, 0.5, 0.16, 0.0],     # 胡同的砖地
	"earth": [6, "#9a8a70", "#000000", Vector2.ONE, 0.96, 0.6, 0.5, 0.12, 0.0],                  # 土地
	"tarmac": [3, "#77727a", "#000000", Vector2.ONE, 0.92, 0.6, 0.0, 0.1, 0.0],                   # 旧柏油，晒白了
	"walk": [2, "#aba092", "#77706a", Vector2(0.4, 0.4), 0.9, 1.0, 0.4, 0.12, 0.0],
	"yang": [6, "#d8bf98", "#000000", Vector2.ONE, 0.92, 0.6, 0.45, 0.1, 0.0],                    # 洋房的疙瘩墙
	"redroof": [11, "#a4553f", "#000000", Vector2(0.3, 0.3), 0.8, 1.2, 0.3, 0.14, 0.0],
	"chalk": [0, "#ffffff", "#000000", Vector2.ONE, 0.95, 0.0, 0.0, 0.0, 0.0],
	"chalkboard": [0, "#2a463c", "#000000", Vector2.ONE, 0.9, 0.2, 0.3, 0.0, 0.0],
	"hall_up": [0, "#ead9b2", "#000000", Vector2.ONE, 0.92, 0.2, 0.25, 0.0, 0.0],
	"shop_wall": [0, "#b39a78", "#000000", Vector2.ONE, 0.92, 0.2, 0.25, 0.0, 0.0],               # 店里头的墙：比外头暗一档，货才跳得出来
	"hall_low": [0, "#5f8f74", "#000000", Vector2.ONE, 0.7, 0.2, 0.25, 0.0, 0.0],
	"clock": [0, "#f3e9cf", "#000000", Vector2.ONE, 0.4, 0.0, 0.0, 0.0, 0.0],
	"ochre": [6, "#e0b364", "#000000", Vector2.ONE, 0.92, 0.5, 0.4, 0.1, 0.0],                    # 火车站的黄墙
	"bank_grass": [6, "#8ba35c", "#000000", Vector2.ONE, 0.95, 0.5, 0.4, 0.1, 0.0],               # 铁路边的草坡
	"sand": [6, "#d9bf88", "#000000", Vector2.ONE, 0.96, 0.5, 0.3, 0.06, 0.0],                    # 沙坑
	"rosewall": [6, "#b9505f", "#000000", Vector2.ONE, 0.92, 0.5, 0.4, 0.12, 0.0],                # 影院的梅红墙
	"ivory": [6, "#e6d6b4", "#000000", Vector2.ONE, 0.9, 0.5, 0.35, 0.08, 0.0],                   # 百货、饭店的奶油色水刷石
	"palestone": [2, "#d8ccb2", "#b3a68c", Vector2(0.9, 0.45), 0.9, 0.5, 0.3, 0.06, 0.0],        # 图书馆的大块石头
	"patina": [0, "#5f9a86", "#000000", Vector2.ONE, 0.7, 0.3, 0.35, 0.18, 0.0],                  # 铜顶的绿锈
	"repaint": [6, "#c98a68", "#000000", Vector2.ONE, 0.9, 0.3, 0.12, 0.05, 0.0],                # 老红砖楼外头新做的一层：暖橘色
	"fresh_grey": [6, "#c3c6c0", "#000000", Vector2.ONE, 0.92, 0.3, 0.12, 0.04, 0.0],             # 河南边新刷的墙
	"fresh_ochre": [6, "#dca658", "#000000", Vector2.ONE, 0.9, 0.3, 0.1, 0.04, 0.0],             # 站房、大院楼重刷过的黄
	"fresh": [6, "#d3c7ae", "#000000", Vector2.ONE, 0.92, 0.3, 0.12, 0.04, 0.0],                  # 新刷的墙：干净，没掉皮
	"fresh_lit": [6, "#d3c7ae", "#000000", Vector2(3.3, 2.5), 0.92, 0.3, 0.12, 0.04, 0.0],        # 新刷的院墙，墙脚一排埋地灯：隔 3.3 米一盏、往上打 2.5 米
	"grey_lit": [6, "#c3c6c0", "#000000", Vector2(3.3, 2.5), 0.92, 0.3, 0.12, 0.04, 0.0],         # 河南边的院墙，一样的灯
	"backlit": [0, "#ffffff", "#000000", Vector2.ONE, 0.9, 0.1, 0.0, 0.0, 0.0],                   # 灯箱的面：白天是颜色，夜里自己透亮
	"far_wall": [6, "#b3a596", "#000000", Vector2.ONE, 0.95, 0.3, 0.3, 0.1, 0.0],
}
const HOUSE_GLOW := {"hall_up": [0.44, "#d8883e"], "shop_wall": [0.34, "#c8843e"], "hall_low": [0.30, "#7a7a34"], "clock": [1.0, "#ffdc96"],
	"fresh_lit": [-1.15, "#ffbd74"], "grey_lit": [-1.15, "#ffbd74"], "backlit": [-0.95, "#ffffff"]}      # 负数：光从料子自己的颜色里来（surface_body.gdshaderinc）

const SAID := ["团结友爱", "安全用电", "计划用水", "尊老爱幼", "植树造林", "天天向上", "勤俭持家", "门前三包"]
const GREEN := Color("#3f7463")     ## 老绿漆
const PLUM := Color("#a63f4e")      ## 门上的旧红
const BLUE := Color("#4c7391")
const OLDWOOD := Color("#6b4f3a")
const FRAMES: Array[Color] = [GREEN, Color("#70503a"), BLUE, GREEN]


func _house_mats() -> void:
	_base_mats()
	extra_mats.merge(HOUSE_MATS)
	extra_glow.merge(HOUSE_GLOW)


# ---------------------------------------------------------------- 一面墙

## 一面墙，宽 w 高 h，料 key，items 是墙上有什么：
##   ["win", 中心x, 台高, 宽, 高, 框的颜色]            两扇木窗，外头几根铁条
##   ["high", 中心x, 台高, 宽, 高]                     后墙上头的小高窗
##   ["door", 中心x, 宽, 高, 颜色]                     单扇板门，上头一块玻璃
##   ["double", 中心x, 宽, 高, 颜色]                   两扇
##   ["gap", 左, 底, 宽, 高]                           只留洞，里头自己搭
##   ["blind", 中心x, 台高, 宽, 高]                    堵上的老窗
##   ["patch", 中心x, 中心y, 宽, 高, 料]               补过的一块
##   ["pipe", x] 落水管   ["flue", x, y] 伸出来的烟筒   ["meter", x, y] 电表箱
##   ["say", x, y, 字] 墙上刷的字
##   ["couplet", 门中心x, 门宽, 门高] 春联   ["ivy", x, y, 半宽, 半高, 多少片]   ["pots", x, 宽] 窗台花盆
func face(w: float, h: float, key: String, items: Array, plinth := true, eave := true) -> void:
	var holes: Array = []
	var feet: Array = []     # 墙基在门口断开
	for it: Array in items:
		match str(it[0]):
			"win", "high":
				holes.append(Rect2(float(it[1]) - float(it[3]) * 0.5, it[2], it[3], it[4]))
			"door", "double":
				holes.append(Rect2(float(it[1]) - float(it[2]) * 0.5, -0.1, it[2], float(it[3]) + 0.1))
				feet.append([float(it[1]) - float(it[2]) * 0.5 - 0.1, float(it[1]) + float(it[2]) * 0.5 + 0.1])
			"gap":
				holes.append(Rect2(it[1], it[2], it[3], it[4]))
				if float(it[2]) < 0.4:
					feet.append([float(it[1]) - 0.02, float(it[1]) + float(it[3]) + 0.02])
	wall(key, -w * 0.5, w * 0.5, 0.0, h, 0.0, 0.28, holes)
	if plinth:      # 墙基：两层条石
		feet.sort()
		var x := -w * 0.5
		for g: Array in feet + [[w * 0.5, w * 0.5]]:
			if float(g[0]) - x > 0.05:
				bx("stone", x, g[0], 0.0, 0.34, 0.0, 0.035)
			x = maxf(x, g[1])
	if eave:        # 檐下两道出挑的砖
		bx(key, -w * 0.5, w * 0.5, h - 0.26, h - 0.19, 0.0, 0.05)
		bx(key, -w * 0.5, w * 0.5, h - 0.12, h, 0.0, 0.09)
	for it: Array in items:
		match str(it[0]):
			"win": _casement(it[1], it[2], it[3], it[4], it[5] if it.size() > 5 else GREEN)
			"high": _highlight(it[1], it[2], it[3], it[4])
			"door": _leaf(it[1], it[2], it[3], it[4], false)
			"double": _leaf(it[1], it[2], it[3], it[4], true)
			"blind": _blind(it[1], it[2], it[3], it[4], key)
			"patch": bx(it[5], float(it[1]) - float(it[3]) * 0.5, float(it[1]) + float(it[3]) * 0.5, float(it[2]) - float(it[4]) * 0.5, float(it[2]) + float(it[4]) * 0.5, -0.01, 0.012)
			"pipe": _downpipe(it[1], h)
			"flue": _flue(it[1], it[2])
			"meter": _meter(it[1], it[2])
			"couplet": _couplet(it[1], it[2], it[3])
			"ivy": _climb(Vector3(it[1], it[2], 0.07), it[3], it[4], it[5])
			"pots": _pots(it[1], it[2])
			"say":
				bx("lime", float(it[1]) - 1.55, float(it[1]) + 1.55, float(it[2]) - 0.48, float(it[2]) + 0.48, 0.0, 0.012)
				words(it[3], Vector3(it[1], it[2], 0.02), 0.0092, Color("#b3483c"), 45.0)


func _casement(cx: float, y: float, w: float, h: float, col: Color) -> void:
	var x := cx - w * 0.5
	var z := -0.10
	bx("glass", x, x + w, y, y + h, z - 0.05, z - 0.04, Color(_rng.randf(), _rng.randf(), _rng.randf()))
	var t := 0.05
	for e: Array in [[x, x + w, y, y + t], [x, x + w, y + h - t, y + h], [x, x + t, y, y + h], [x + w - t, x + w, y, y + h], [cx - 0.035, cx + 0.035, y, y + h]]:
		bx("enamel", e[0], e[1], e[2], e[3], z - 0.04, z + 0.03, col)
	for k in 2:      # 横棂子
		var yy := y + h * (0.36 + 0.34 * k)
		bx("enamel", x, x + w, yy, yy + 0.028, z - 0.04, z + 0.012, col)
	bx("stone", x - 0.08, x + w + 0.08, y - 0.09, y, -0.12, 0.07)
	bx("stone", x - 0.10, x + w + 0.10, y + h, y + h + 0.13, -0.05, 0.03)
	if _rng.randf() < 0.55 and y < 2.0:      # 几根铁条
		var n := maxi(4, int(w / 0.17))
		for k in n + 1:
			var bx0 := x + 0.02 + (w - 0.04) * k / n
			bx("metal", bx0 - 0.007, bx0 + 0.007, y, y + h, 0.0, 0.014)
		for yy: float in [y + 0.22, y + h - 0.22]:
			bx("metal", x, x + w, yy, yy + 0.02, 0.0, 0.018)


func _highlight(cx: float, y: float, w: float, h: float) -> void:
	var x := cx - w * 0.5
	bx("glass", x, x + w, y, y + h, -0.15, -0.14, Color(_rng.randf(), _rng.randf(), _rng.randf()))
	for e: Array in [[x, x + w, y, y + 0.04], [x, x + w, y + h - 0.04, y + h], [x, x + 0.04, y, y + h], [x + w - 0.04, x + w, y, y + h], [cx - 0.02, cx + 0.02, y, y + h]]:
		bx("c", e[0], e[1], e[2], e[3], -0.14, -0.08, OLDWOOD)
	bx("stone", x - 0.06, x + w + 0.06, y - 0.07, y, -0.05, 0.05)


func _leaf(cx: float, w: float, h: float, col: Color, two: bool) -> void:
	var x := cx - w * 0.5
	var z := -0.13
	bx("c", x, x + w, 0.0, h, z - 0.10, z - 0.06, Color("#3a2f2c"))
	var leaves := [[x + 0.07, cx - 0.008], [cx + 0.008, x + w - 0.07]] if two else [[x + 0.07, x + w - 0.07]]
	for l: Array in leaves:
		var a: float = l[0]
		var e: float = l[1]
		bx("enamel", a, e, 0.05, h - 0.42, z - 0.05, z, col)
		for p: Array in [[0.14, h * 0.36], [h * 0.40, h - 0.52]]:   # 两块凹下去的门心板，上头那块是玻璃
			if p[1] > h * 0.5:
				bx("glass", a + 0.09, e - 0.09, p[0], p[1], z, z + 0.006, Color(_rng.randf(), 0.2, 0.4))
				bx("enamel", a + 0.09, e - 0.09, (p[0] + p[1]) * 0.5 - 0.015, (p[0] + p[1]) * 0.5 + 0.015, z, z + 0.014, col)
			else:
				bx("enamel", a + 0.09, e - 0.09, p[0], p[1], z, z + 0.01, col.darkened(0.16))
	bx("glass", x + 0.09, x + w - 0.09, h - 0.34, h - 0.08, z - 0.04, z - 0.03, Color(_rng.randf(), 0.7, 0.2))    # 亮子
	for e: Array in [[x, x + 0.08, 0.0, h], [x + w - 0.08, x + w, 0.0, h], [x, x + w, h - 0.08, h], [x, x + w, h - 0.42, h - 0.34]]:
		bx("enamel", e[0], e[1], e[2], e[3], z - 0.06, z + 0.06, col.darkened(0.12))
	bx("metal", cx + (0.05 if two else w * 0.5 - 0.22), cx + (0.09 if two else w * 0.5 - 0.17), 1.02, 1.18, z, z + 0.04)
	bx("stone", x - 0.12, x + w + 0.12, h, h + 0.16, -0.05, 0.03)
	bx("stone", x - 0.06, x + w + 0.06, 0.0, 0.10, z - 0.05, 0.30)      # 门槛石


## 堵上的老窗：砖的颜色不一样，窗台还在
func _blind(cx: float, y: float, w: float, h: float, key: String) -> void:
	bx("redbrick" if key == "oldbrick" else "oldbrick", cx - w * 0.5, cx + w * 0.5, y, y + h, -0.02, 0.008)
	bx("stone", cx - w * 0.5 - 0.06, cx + w * 0.5 + 0.06, y - 0.07, y, -0.02, 0.05)
	bx("stone", cx - w * 0.5 - 0.10, cx + w * 0.5 + 0.10, y + h, y + h + 0.12, -0.02, 0.03)


func _downpipe(x: float, h: float) -> void:
	cyl("iron", Vector3(x, 0.18, 0.10), 0.055, 0.055, h - 0.2, 8)
	bx("iron", x - 0.10, x + 0.10, h - 0.12, h + 0.04, 0.02, 0.20)
	for y: float in [0.6, h * 0.55, h - 0.5]:
		cyl("metal", Vector3(x, y, 0.10), 0.064, 0.064, 0.04, 8)
	bc("flat", Vector3(x, 0.09, 0.02), Vector3(0.30, 0.18, 0.004), 0.0, 0.0, Color("#6c6a58"))


## 冬天生炉子的烟筒：从窗上角伸出来，拐弯朝上，口上吊一只接油的小罐，墙上一道黄印子
func _flue(x: float, y: float) -> void:
	rod([Vector3(x, y, -0.1), Vector3(x, y, 0.42)], 0.055, Color("#6d6660"), 8)
	rod([Vector3(x, y - 0.02, 0.42), Vector3(x, y + 0.42, 0.42)], 0.058, Color("#5c5652"), 8)
	cyl("enamel", Vector3(x, y - 0.24, 0.38), 0.05, 0.055, 0.11, 8, Color("#c9b98a"))
	rod([Vector3(x, y - 0.05, 0.38), Vector3(x, y - 0.13, 0.38)], 0.006, IRON, 4)
	bx("flat", x - 0.05, x + 0.04, y - 0.9, y - 0.08, 0.0, 0.006, Color("#6e5a40"))


func _meter(x: float, y: float) -> void:
	bx("c", x - 0.20, x + 0.20, y, y + 0.46, 0.0, 0.14, Color("#6f5a44"))
	bx("glass", x - 0.14, x + 0.14, y + 0.12, y + 0.38, 0.14, 0.145, Color(0.1, 0.1, 0.1))
	for k in 3:
		rod([Vector3(x - 0.1 + k * 0.1, y + 0.46, 0.06), Vector3(x - 0.1 + k * 0.1, y + 0.95 + 0.1 * k, 0.03)], 0.010, IRON, 4)


func _couplet(cx: float, w: float, h: float) -> void:
	for s: float in [-1.0, 1.0]:
		bx("c", cx + s * (w * 0.5 + 0.15) - 0.09, cx + s * (w * 0.5 + 0.15) + 0.09, h * 0.36, h * 0.92, 0.0, 0.008, Color("#c2473c"))
		for k in 5:
			bx("flat", cx + s * (w * 0.5 + 0.15) - 0.045, cx + s * (w * 0.5 + 0.15) + 0.045, h * (0.40 + 0.1 * k), h * (0.40 + 0.1 * k) + 0.09, 0.008, 0.012, Color("#3a2a28"))
	bx("c", cx - w * 0.32, cx + w * 0.32, h + 0.17, h + 0.36, 0.0, 0.02, Color("#c2473c"))


## 爬山虎：一片片贴着墙
func _climb(c: Vector3, rx: float, ry: float, n: int) -> void:
	var st := _leaf_tool()
	for i in n:
		var u := _deco.randf_range(-1.0, 1.0)
		var v := _deco.randf_range(-1.0, 1.0)
		if u * u + v * v > 1.05:
			continue
		_card(st, c + Vector3(u * rx, v * ry, _deco.randf_range(0.0, 0.09)), Vector3(u * 0.35, 0.25 + v * 0.2, 1.0).normalized(), _deco.randf_range(0.15, 0.25), PI + _deco.randf_range(-0.7, 0.7))


func _pots(x: float, w: float) -> void:
	var n := maxi(2, int(w / 0.34))
	for i in n:
		var c := Vector3(x + (float(i) + 0.5 - n * 0.5) * 0.34, 0.0, 0.26 + 0.06 * (i % 2))
		var k := _deco.randf_range(0.8, 1.2)
		lathe(c, [[0.09 * k, 0.0], [0.135 * k, 0.2 * k], [0.15 * k, 0.2 * k], [0.13 * k, 0.18 * k]], [Color("#a8583f"), Color("#8f9ea0"), Color("#d8d2c0"), Color("#a8583f")][i % 4], 9)
		var st := _leaf_tool()
		for q in 6:
			var a := TAU * q / 6.0
			_card(st, c + Vector3(cos(a) * 0.09, 0.30 * k + 0.05 * (q % 2), sin(a) * 0.09), Vector3(cos(a), 0.8, sin(a)).normalized(), 0.16 * k, _deco.randf() * TAU)
		if i % 2 == 0:
			for q in 4:
				ell(c + Vector3(0.10 * cos(q * 1.9), 0.42 * k + 0.03 * (q % 2), 0.10 * sin(q * 1.9)), Vector3.ONE * 0.035, [Color("#d9556a"), Color("#e7b14a"), Color("#e8e0d2")][(i / 2) % 3], 6, 4)


# ---------------------------------------------------------------- 顶

## 两面坡的瓦顶，屋脊顺着 X。o：檐子出多少
func pitched(length: float, depth: float, h: float, rise: float, key := "oldbrick", o := 0.42, tile := "rooftile", ribs := true) -> void:
	var half := depth * 0.5
	var slope := rise / half
	var x0 := -length * 0.5 - 0.10
	var x1 := length * 0.5 + 0.10
	var tk := along(tile)
	var ye := h + 0.03 - o * slope
	var ze := half + o
	var up := Vector3(0, half, rise).normalized()
	for s: float in [1.0, -1.0]:
		var n := Vector3(0, up.y, s * up.z)
		var e0 := Vector3(x0, ye, s * ze)
		var r0 := Vector3(x0, h + rise + 0.03, 0.0)
		var wide := Vector3(x1 - x0, 0, 0)
		quad(tk, e0, e0 + wide, r0 + wide, r0, n)
		quad("wood", e0 - n * 0.09, e0 + wide - n * 0.09, Vector3(x1, h - 0.05, s * half * 0.98), Vector3(x0, h - 0.05, s * half * 0.98), -n)
		quad("c", e0, e0 + wide, e0 + wide - n * 0.09, e0 - n * 0.09, Vector3(0, 0, s), Color("#5a5350"))
		for x: float in [x0, x1]:      # 山墙头上那道瓦边
			quad("c", Vector3(x, ye, s * ze), Vector3(x, h + rise + 0.03, 0), Vector3(x, h + rise - 0.10, 0), Vector3(x, ye - 0.12, s * ze), Vector3(signf(x), 0, 0), Color("#6b6560"))
		if ribs:
			var rk := tk + "~"      # 瓦垄贴着瓦面，自己不投影
			var cnt := int((x1 - x0) / 0.27)
			var dx := (x1 - x0) / cnt
			for i in cnt + 1:
				var x := x0 + dx * i
				var a := Vector3(x, ye, s * (ze + 0.02))
				var t := Vector3(x, h + rise + 0.03, 0.0)
				var w := Vector3(0.062, 0, 0)
				var v := Vector3(0.03, 0, 0)
				var l := n * 0.058
				quad(rk, a - w, a - v + l, t - v + l, t - w, Vector3(-0.8, n.y * 0.6, n.z * 0.6).normalized())
				quad(rk, a - v + l, a + v + l, t + v + l, t - v + l, n)
				quad(rk, a + w, a + v + l, t + v + l, t + w, Vector3(0.8, n.y * 0.6, n.z * 0.6).normalized())
				quad("c", a - w - n * 0.05, a + w - n * 0.05, a + v + l, a - v + l, Vector3(0, 0, s), Color("#7b7570"))
		var k := x0 + 0.2      # 檐椽
		while k < x1:
			bc("c", Vector3(k, h - 0.02 - o * 0.5 * slope - 0.07, s * (half + o * 0.5)), Vector3(0.06, 0.07, o), 0.0, atan(slope) * s, Color("#5b4434"))
			k += 0.42
	bx("stone", x0, x1, h + rise - 0.02, h + rise + 0.15, -0.10, 0.10)
	for x: float in [x0 + 0.12, x1 - 0.12]:
		bc("stone", Vector3(x, h + rise + 0.20, 0.0), Vector3(0.24, 0.24, 0.16), 0.0, 0.0)
	for i in [1, 3]:      # 山尖
		side(length, depth, i, func(w: float) -> void:
			tri(key, Vector3(-w * 0.5, h, -0.01), Vector3(w * 0.5, h, -0.01), Vector3(0, h + rise - 0.03, -0.01), Vector3.BACK))


## 瓦缝里长的草、压着砖头的油毡：房顶也要有人住过的样子
func roof_life(length: float, depth: float, h: float, rise: float, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var half := depth * 0.5
	var pitch := atan2(rise, half)
	var on := func(x: float, u: float, s: float, lift: float) -> Vector3:      # u：0 檐 1 脊
		return Vector3(x, h + 0.03 + rise * u + lift, s * half * (1.0 - u))
	for k in int(length * 0.8):
		var s := 1.0 if rng.randf() < 0.5 else -1.0
		var p: Vector3 = on.call(rng.randf_range(-0.48, 0.48) * length, rng.randf_range(-0.05, 0.95), s, 0.02)
		for j in 3:
			rod([p, p + Vector3((j - 1) * 0.06, rng.randf_range(0.12, 0.30), 0.02)], 0.010, Color("#8a8a55"), 3)
	for k in 1 + int(length / 9.0):
		var s := 1.0 if rng.randf() < 0.6 else -1.0
		var u := rng.randf_range(0.35, 0.65)
		var x := rng.randf_range(-0.36, 0.36) * length
		var w := rng.randf_range(1.1, 2.0)
		bc("felt", on.call(x, u, s, 0.075), Vector3(w, 0.02, half * 0.5), 0.0, s * pitch)
		for q in 4:
			bc("c", on.call(x + (q % 2 - 0.5) * w * 0.8, u + (q / 2 - 0.5) * 0.3, s, 0.13), Vector3(0.24, 0.07, 0.12), rng.randf() * 0.8, s * pitch, Color("#9c5546"))


## 砖烟囱
func stack(x: float, z: float, y0: float, y1: float) -> void:
	bx("oldbrick", x - 0.22, x + 0.22, y0, y1, z - 0.20, z + 0.20)
	bx("stone", x - 0.27, x + 0.27, y1, y1 + 0.07, z - 0.25, z + 0.25)
	cyl("c", Vector3(x, y1 + 0.07, z), 0.10, 0.08, 0.22, 8, Color("#8a5848"))


## 电视天线：竹竿绑着的鱼骨
func antenna(at_: Vector3, h: float, k := 1.0, yaw := 0.3) -> void:
	pole(at_, 0.028 * k, h, Color("#8f8a80"), 0.018 * k, 6)
	var d := Vector3(cos(yaw), 0, -sin(yaw))
	var e := Vector3(sin(yaw), 0, cos(yaw))
	var c := at_ + Vector3(0, h - 0.1 * k, 0)
	rod([c - d * 0.75 * k, c + d * 0.75 * k], 0.016 * k, Color("#a9a59c"), 5)
	for i in 6:
		var m := c + d * (-0.7 + 0.28 * i) * k
		var half := (0.50 - 0.05 * i) * k
		rod([m - e * half, m + e * half], 0.012 * k, Color("#b9b5ab"), 4)


# ---------------------------------------------------------------- 一间平房

## spec: key 墙料, faces [正, 右, 后, 左] 四张单子, rise 屋脊再高多少, deep 正脸里头掏空多深（敞着的铺面）, seed, stacks [[x, z], …], tv [[x, z], …]
func house(length: float, depth: float, h: float, spec: Dictionary) -> void:
	var key := str(spec.get("key", "oldbrick"))
	var keys: Array = spec.get("keys", [key, key, key, key])
	var faces: Array = spec.get("faces", [[], [], [], []])
	var deep := float(spec.get("deep", 0.0))
	var rise := float(spec.get("rise", 1.1))
	for i in 4:
		side(length, depth, i, func(w: float) -> void: face(w, h, keys[i], faces[i]))
	# 里头是实的：从哪个窗洞都看不穿
	bx("cellar", -length * 0.5 + 0.26, length * 0.5 - 0.26, 0.0, h - 0.02, -depth * 0.5 + 0.26, depth * 0.5 - 0.26 - deep)
	if deep > 0.0:
		bx("cellar", -length * 0.5 + 0.26, length * 0.5 - 0.26, h - 0.06, h, depth * 0.5 - 0.26 - deep, depth * 0.5 - 0.26)
	pitched(length, depth, h, rise, key, float(spec.get("eave", 0.42)))
	roof_life(length, depth, h, rise, int(spec.get("seed", 1)))
	for s: Array in spec.get("stacks", []):
		stack(s[0], s[1], h + 0.2, h + rise + 0.75)
	for s: Array in spec.get("tv", []):
		antenna(Vector3(s[0], h + rise * (1.0 - absf(float(s[1])) / (depth * 0.5)) - 0.1, s[1]), 2.6, 1.0, float(s[0]) * 0.7)


func _villa_block(l: float, d: float, h: float, k: int) -> void:
	var key: String = ["yang", "redbrick", "yang"][k % 3]
	for i in 4:
		side(l, d, i, func(w: float) -> void:
			var it: Array = []
			var n := maxi(2, int(w / 2.6))
			for f in int(h / 3.05):
				for j in n:
					it.append(["win", (float(j) + 0.5 - n * 0.5) * w / n, 1.0 + f * 3.1, 1.0, 1.55, Color("#e4dcc6")])
			face(w, h, key, it))
	bx("cellar", -l * 0.5 + 0.26, l * 0.5 - 0.26, 0.0, h, -d * 0.5 + 0.26, d * 0.5 - 0.26)
	hipped(l, d, h, 2.4)
	stack(l * 0.3, 0.6, h + 0.6, h + 2.9)


## 四面坡的红瓦顶
func hipped(l: float, d: float, h: float, rise: float) -> void:
	var o := 0.45
	var a := l * 0.5 + o
	var c := d * 0.5 + o
	var top := maxf(0.4, a - c)
	var y := h - 0.05
	for s: float in [1.0, -1.0]:
		quad(along("redroof"), Vector3(-a, y, s * c), Vector3(a, y, s * c), Vector3(top, h + rise, 0), Vector3(-top, h + rise, 0), Vector3(0, c, s * rise).normalized())
		tri(along("redroof"), Vector3(s * a, y, c), Vector3(s * a, y, -c), Vector3(s * top, h + rise, 0), Vector3(s * rise, a - top, 0).normalized())
	bx("wood", -a, a, y - 0.12, y, -c, c)
	bx("stone", -top, top, h + rise - 0.04, h + rise + 0.10, -0.1, 0.1)


func _two_storey(l: float, d: float, h: float, k: int) -> void:
	for i in 4:
		side(l, d, i, func(w: float) -> void:
			var it: Array = []
			var n := maxi(1, int(w / 2.5))
			for f in 2:
				for j in n:
					it.append(["win", (float(j) + 0.5 - n * 0.5) * w / n, 1.05 + f * 3.1, 1.15, 1.45, FRAMES[(k + f) % 4]])
			face(w, h, "redbrick" if k % 2 else "lime", it)
			bx("stone", -w * 0.5, w * 0.5, 3.0, 3.12, 0.0, 0.07)
			bx("oldbrick", -w * 0.5, w * 0.5, h, h + 0.95, -0.24, 0.0)
			bx("stone", -w * 0.5 - 0.04, w * 0.5 + 0.04, h + 0.95, h + 1.03, -0.29, 0.05))
	bx("cellar", -l * 0.5 + 0.26, l * 0.5 - 0.26, 0.0, h - 0.03, -d * 0.5 + 0.26, d * 0.5 - 0.26)
	bx("felt", -l * 0.5, l * 0.5, h - 0.03, h + 0.02, -d * 0.5, d * 0.5)
	antenna(Vector3(l * 0.3, h, 0), 3.4, 1.2)


## 一段院墙：a、b2 是平面图上的两点。cap 墙帽：tile 瓦的、flat 水泥抹的
func fence(a: Array, b2: Array, h: float, key := "oldbrick", cap := "tile", extra := Callable()) -> void:
	var p := pt(a)
	var q := pt(b2)
	var run := p.distance_to(q)
	if run < 0.05:
		return
	at((p + q) * 0.5, atan2(-(q - p).z, (q - p).x), func() -> void:
		var w := run * 0.5 + 0.10
		bx(key, -w, w, 0.0, h - 0.10, -0.12, 0.12)
		bx("stone", -w, w, 0.0, 0.30, -0.15, 0.15)
		if cap == "tile" and run > 0.8:
			for s: float in [1.0, -1.0]:
				quad(along("rooftile"), Vector3(-w, h - 0.12, s * 0.24), Vector3(w, h - 0.12, s * 0.24), Vector3(w, h + 0.02, 0), Vector3(-w, h + 0.02, 0), Vector3(0, 0.86, s * 0.5))
				quad("c", Vector3(-w, h - 0.12, s * 0.24), Vector3(w, h - 0.12, s * 0.24), Vector3(w, h - 0.17, s * 0.20), Vector3(-w, h - 0.17, s * 0.20), Vector3(0, 0, s), Color("#5f5955"))
				quad("c", Vector3(-w, h - 0.17, s * 0.20), Vector3(w, h - 0.17, s * 0.20), Vector3(w, h - 0.13, 0), Vector3(-w, h - 0.13, 0), Vector3(0, -1, 0), Color("#4e4946"))
			cyl("stone", Vector3(-w, h, 0), 0.05, 0.05, 0.01, 6)
			bx("stone", -w, w, h, h + 0.07, -0.05, 0.05)
		else:
			bx("stone", -w, w, h - 0.10, h, -0.17, 0.17)
		if extra.is_valid():
			extra.call(run))


# ---------------------------------------------------------------- 树

var _leaf_st := {}      ## 哪种树 -> SurfaceTool（世界坐标，flush_leaves 出网格）
var _leaf_kind := "huai"
const TREE_CELL := 12.0

func _leaf_tool() -> SurfaceTool:
	var c := frame.origin
	var id := [_leaf_kind, floori(c.x / TREE_CELL), floori(c.z / TREE_CELL)]
	if not _leaf_st.has(id):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_leaf_st[id] = st
	return _leaf_st[id]


## 一片叶：c 在自己的坐标里，n 朝哪，size 半宽，spin 叶尖往哪转
func _card(st: SurfaceTool, c: Vector3, n: Vector3, size: float, spin: float) -> void:
	var up := (Vector3.UP - n * n.y)
	up = up.normalized() if up.length_squared() > 0.02 else Vector3.RIGHT.cross(n).normalized()
	up = up.rotated(n, spin)
	var right := up.cross(n)
	var tint := Color(_deco.randf(), 0, 0)
	var p := [c - right * size - up * size, c + right * size - up * size, c + right * size + up * size, c - right * size + up * size]
	var uv := [Vector2(2, 0), Vector2(3, 0), Vector2(3, 1), Vector2(2, 1)]
	var nn := frame.basis * n
	for k in [0, 2, 1, 0, 3, 2]:
		st.set_color(tint)
		st.set_normal(nn)
		st.set_uv(uv[k])
		st.add_vertex(frame * (p[k] as Vector3))


## 一团叶子，四面都有。片子不全贴着球面：歪开三四十度，从哪边看，轮廓上都有片子冲着你
func puffball(st: SurfaceTool, c: Vector3, r: Vector3, cards: int, size: float, plump := 8) -> void:      # plump：里头那个团子几个棱，叶子密的树 6 个就够
	_core(st, r * 0.84, frame * Transform3D(Basis(), c), plump, 6 if plump > 6 else 4)
	for i in cards:
		var y := 1.0 - 2.0 * (float(i) + 0.5) / cards
		var a := float(i) * 2.39996 + _deco.randf_range(-0.3, 0.3)
		var e := sqrt(maxf(0.0, 1.0 - y * y))
		var v := Vector3(cos(a) * e, y, sin(a) * e)
		var n := (v / r).normalized()
		var tip := Vector3(_deco.randf_range(-1, 1), _deco.randf_range(-1, 1), _deco.randf_range(-1, 1))
		var lean := (n + tip * 0.75).normalized()
		var s := size * _deco.randf_range(0.42, 0.62)
		var up := (v + Vector3(0, 0.12, 0) - lean * lean.dot(v)).normalized()
		var right := up.cross(lean).normalized()
		var at_ := c + Vector3(v.x * r.x, v.y * r.y, v.z * r.z) * _deco.randf_range(0.88, 1.10)
		var tint := Color(_deco.randf(), 0, 0)
		var p := [at_ - right * s - up * s, at_ + right * s - up * s, at_ + right * s + up * s, at_ - right * s + up * s]
		var uv := [Vector2(2, 0), Vector2(3, 0), Vector2(3, 1), Vector2(2, 1)]
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_color(tint)
			st.set_normal(frame.basis * n)
			st.set_uv(uv[k])
			st.add_vertex(frame * (p[k] as Vector3))


## 一棵树：trunk_h 分杈多高，top 顶多高，wide 树冠半径。四面都长。gap：冠上留的窟窿 [方向角, 高低 0..1]，天从那儿漏下来
func tree(at_: Vector3, trunk_h: float, top: float, wide: float, kind := "huai", rich := 1.0) -> void:
	var keep := _leaf_kind
	_leaf_kind = kind
	at(at_, 0.0, func() -> void:
		var thick := 0.10 + wide * 0.055
		var lean := Vector3(_deco.randf_range(-0.25, 0.25), 0, _deco.randf_range(-0.25, 0.25))
		var fork := Vector3(0, trunk_h, 0) + lean
		tube("trunk", PackedVector3Array([Vector3(0, -0.1, 0), Vector3(0.04, trunk_h * 0.25, 0.02) + lean * 0.1, Vector3(-0.05, trunk_h * 0.6, 0.0) + lean * 0.6, fork]), thick, 9, thick * 0.72)
		for k in 5:      # 树根拱出来
			var a := TAU * k / 5.0 + 0.4
			tube("trunk", PackedVector3Array([Vector3(0, 0.35, 0), Vector3(cos(a) * thick * 1.3, 0.10, sin(a) * thick * 1.3), Vector3(cos(a) * thick * 2.6, -0.05, sin(a) * thick * 2.6)]), thick * 0.42, 6, thick * 0.12)
		var st := _leaf_tool()
		var limbs: Array = []
		var n := 6 if wide > 3.0 else 5
		var crown_h := top - trunk_h
		for i in n:
			var a := TAU * i / n + _deco.randf_range(-0.25, 0.25)
			var out := Vector3(cos(a), 0, sin(a))
			var tip := fork + out * wide * 0.66 + Vector3(0, crown_h * _deco.randf_range(0.42, 0.62), 0)
			var limb := PackedVector3Array([fork, fork.lerp(tip, 0.4) + Vector3(0, crown_h * 0.05, 0) + out * wide * 0.06, tip])
			tube("trunk", limb, thick * 0.55, 6, thick * 0.12)
			limbs.append([limb, thick * 0.55, thick * 0.12])
			for j in 2:
				var b0 := limb[1].lerp(limb[2], 0.2 + 0.4 * j)
				var tw := b0 + out.rotated(Vector3.UP, 0.8 if j else -0.8) * wide * 0.36 + Vector3(0, crown_h * 0.18, 0)
				tube("trunk", PackedVector3Array([b0, tw]), thick * 0.20, 5, thick * 0.06)
		var size := clampf(wide * 0.30, 0.55, 1.05)
		var rings := [[0.20, 0.98, 9], [0.45, 0.86, 8], [0.72, 0.56, 6], [0.92, 0.18, 2]] if wide > 3.0 else [[0.28, 0.80, 6], [0.60, 0.62, 5], [0.90, 0.12, 1]]
		for g: Array in rings:
			var m := int(g[2])
			for i in m:
				var a := TAU * (i + 0.5 * (rings.find(g) % 2)) / m + _deco.randf_range(-0.22, 0.22)
				var rr := wide * float(g[1]) * _deco.randf_range(0.62, 0.86)
				var c := fork + Vector3(cos(a) * rr, crown_h * (float(g[0]) + _deco.randf_range(-0.07, 0.07)), sin(a) * rr)
				var q := wide * _deco.randf_range(0.30, 0.42)
				puffball(st, c, Vector3(q * 1.12, q * 0.74, q * 1.12), int(clampf(q * 34.0, 22.0, 56.0) * rich), size)
		_twig_jobs.append([kind, at_, limbs, wide * 0.42]))
	_leaf_kind = keep


var _twig_jobs: Array = []

## 树冠出网格：一种树、一块地一张
func flush_leaves() -> void:
	for id: Array in _leaf_st:
		var kind := str(id[0])
		var key := "leaf_" + kind
		if not _mats.has(key):
			var m := ShaderMaterial.new()
			m.shader = FOLIAGE
			m.set_shader_parameter("sway", 0.5 if kind != "ivy" else 0.15)
			_mats[key] = m
		var mi := MeshInstance3D.new()
		var st: SurfaceTool = _leaf_st[id]
		var thin := _thin_leaves(st)
		st.index()
		mi.mesh = st.commit()
		tris += (mi.mesh as ArrayMesh).surface_get_array_index_len(0) / 3
		mi.name = "leaves_%s_%d_%d" % [kind, id[1], id[2]]
		mi.material_override = _mats[key]
		add_child(mi)
		_foliage.append([mi, _mats[key], kind])
		if thin == null:
			continue
		mi.visibility_range_end = THIN_FROM
		var far := MeshInstance3D.new()
		far.mesh = thin
		far.name = str(mi.name) + "_far"
		far.material_override = _mats[key]
		far.visibility_range_begin = THIN_FROM
		add_child(far)
		_foliage.append([far, _mats[key], kind])
	_leaf_st = {}


const THIN_FROM := 32.0      ## 树冠离镜头多远换成省的那份

## 远处用的树冠：叶片隔一片留一片，留下的放大，轮廓还是那么满，面数少将近一半
func _thin_leaves(st: SurfaceTool) -> ArrayMesh:
	var a := st.commit_to_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	if uv.size() != v.size() or c.size() != v.size():
		return null
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var i := 0
	var cards := 0
	while i < v.size():
		var card := uv[i].x > 1.5      # 一片叶六个点；芯是一个一个三角
		var run := 6 if card else 3
		cards += 1 if card else 0
		if not card or cards % 2 == 0:
			var mid := (v[i] + v[i + 1]) * 0.5 if card else Vector3.ZERO      # 头两个点是对角
			for k in range(i, i + run):
				out.set_color(c[k])
				out.set_normal(n[k])
				out.set_uv(uv[k])
				out.add_vertex(mid + (v[k] - mid) * 1.36 if card else v[k])
		i += run
	out.index()
	return out.commit()


# ---------------------------------------------------------------- 街上的

## 水泥电线杆，横担顺着 yaw 的左右伸
func pylon(p: Vector3, h := 7.4, yaw := 0.0) -> void:
	_pylons.append(frame * p)
	at(p, yaw, func() -> void:
		cyl("concrete", Vector3.ZERO, 0.13, 0.085, h, 10)
		for y: float in [0.44, 1.9, 3.6]:
			cyl("metal", Vector3(0, y, 0), 0.128 - y * 0.006, 0.128 - y * 0.006, 0.04, 10)
		bx("paper", -0.07, 0.07, 1.3, 1.5, 0.11, 0.122)
		bx("paper", -0.13, -0.122, 1.45, 1.62, -0.06, 0.06)
		bx("metal", -0.8, 0.8, h - 0.5, h - 0.42, -0.04, 0.04)
		bx("metal", -0.5, 0.5, h - 1.1, h - 1.03, -0.04, 0.04)
		for k in 4:
			cyl("enamel", Vector3(-0.7 + k * 0.467, h - 0.42, 0), 0.035, 0.03, 0.10, 6, Color("#e2ded2"))
		bx("enamel", -0.22, 0.22, h - 2.0, h - 1.5, 0.06, 0.34, Color("#7d8384")))


var _pylons: Array = []      ## 电线杆立在哪儿

## 这儿有没有电线杆可挂
func hung(p: Vector3) -> bool:
	var here := frame * p
	return _pylons.any(func(q: Vector3) -> bool: return q.distance_to(here) < 0.3)


## 杆上挑出来的路灯：白搪瓷罩子。灯照着路当中。那儿没有电线杆就自己立一根，不然灯悬在半空
func street_light(p: Vector3, yaw: float, h := 4.6, on_pole := true) -> void:
	var post := not on_pole or not hung(p)
	at(p, yaw, func() -> void:
		if post:
			cyl("metal", Vector3.ZERO, 0.06, 0.045, h + 0.2, 8)
		if post and on_pole:
			solid(-0.09, 0.09, -0.09, 0.09, 4.0)
		rod([Vector3(0, h - 0.3, 0.05), Vector3(0, h + 0.1, 0.5), Vector3(0, h + 0.16, 1.2)], 0.028, IRON, 6)
		lathe(Vector3(0, h - 0.02, 1.2), [[0.24, 0.0], [0.20, 0.08], [0.07, 0.17], [0.05, 0.22]], Color("#dcd8ca"), 12, "enamel")
		cyl("lamp", Vector3(0, h - 0.10, 1.2), 0.05, 0.07, 0.12, 8)
		_add_lamp(Vector3(0, h - 0.35, 1.25), Color(1.0, 0.74, 0.44), 9.5, 1.7, 0.0, HIGH_LAMP)
		halo(Vector3(0, h - 0.05, 1.2), 0.9, Color(1.0, 0.72, 0.40), 0.75))


## 灯边上散开的一团光：四面看都冲着你（town_glow.gdshader），一整条街画一次
func halo(p: Vector3, r_: float, col: Color, k := 0.7) -> void:
	halos.append([frame * p, r_, col, k])


var halos: Array = []

## 横着的一捆电线
func wires(a: Vector3, b2: Vector3, n := 3, sag := 0.5) -> void:
	var d := (b2 - a).cross(Vector3.UP).normalized()
	for k in n:
		var o := d * (float(k) - (n - 1) * 0.5) * 0.46
		_wire(a + o, b2 + o, sag + 0.07 * k)
