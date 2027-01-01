extends "res://scripts/metro3d/metro_mural.gd"
## 站台这一层：岛式站台、三联拱、两排柱子、半高站台门、两边的铁轨和站名墙（docs/METRO3D.md）。
## 台长四十八米，停三节车；一节三个门，门和门隔 DOOR 米，柱子正好立在两个门当中。

const WEST := -36.0                ## 站台西头
const EAST := 12.0                 ## 站台东头，接楼梯
const EDGE := 4.8                  ## 站台边离中线多远
const BACK := 8.5                  ## 轨道外头那堵墙
const PIT := -1.2                  ## 轨道面
const DOOR := 5.2
const FIRST := WEST + 3.2          ## 头一个门的正中
const DOORS := 9
const POST := 2.75                 ## 柱子离中线
const SPRING := 3.9                ## 拱脚多高
const GATE_H := 1.5                ## 站台门多高：人从上头看得见车里
const GAP := 1.56                  ## 门开多宽
const CAR := DOOR * 3.0
const TUBE := 82.0                 ## 两头的隧道搭多长：车开出去、开进来的时候窗外得有东西

var names: Array = []              ## 站名的字：换站的时候改（metro3d.gd）
var next_signs: Array = []         ## 「下一站」「开往」这些：[Label3D, 哪一样, 哪一侧]
var leaves := {}                   ## 哪一侧 -> [往西拉的那半扇, 往东拉的那半扇]（Node3D）


static func door_x(i: int) -> float:
	return FIRST + DOOR * i


func platform() -> void:
	_deck()
	_roof()
	_posts()
	for s: int in [-1, 1]:
		at(Vector3.ZERO if s > 0 else Vector3(WEST + EAST, 0, 0), 0.0 if s > 0 else PI, func() -> void: _side(s))      # 两侧一样，北边那侧整个转半圈
	_west_end()
	_furniture()


## 台面：水磨石，两边盲道、黄线
func _deck() -> void:
	bx("floor_p", WEST, EAST, -0.06, 0.0, -EDGE, EDGE)
	hit(WEST, EAST, -0.4, 0.0, -EDGE, EDGE)
	for s: float in [-1.0, 1.0]:
		var z := s * (EDGE - 0.92)
		bx("flat", WEST, EAST, 0.0, 0.008, z - 0.19, z + 0.19, WARN)
		for i in int((EAST - WEST) / 0.5):      # 盲道上一道道的棱
			bx("flat", WEST + i * 0.5 + 0.06, WEST + i * 0.5 + 0.44, 0.008, 0.013, z - 0.12, z - 0.09, WARN.darkened(0.16))
			bx("flat", WEST + i * 0.5 + 0.06, WEST + i * 0.5 + 0.44, 0.008, 0.013, z + 0.09, z + 0.12, WARN.darkened(0.16))
		bx("bed", WEST - TUBE, EAST + TUBE, PIT, -0.06, s * EDGE - 0.02 * s, s * (EDGE - 0.06))


## 三联拱：当中一跨高，两边各一跨盖到轨道上头
func _roof() -> void:
	var inner := [-0.9, 0.9, -POST + 0.24, POST - 0.24]
	vault(WEST, EAST, -POST + 0.24, POST - 0.24, SPRING + 0.42, 1.15, inner)
	for s: float in [-1.0, 1.0]:
		var a := s * (POST + 0.24)
		var b2 := s * BACK
		vault(WEST, EAST, minf(a, b2), maxf(a, b2), SPRING + 0.42, 0.85, [a])
		# 柱子顶上的纵梁，两边各藏一条灯
		bx("ceil", WEST, EAST, SPRING, SPRING + 0.40, s * POST - 0.24, s * POST + 0.24, Color("#e9e0d6"))
		bx("line_lit", WEST, EAST, SPRING + 0.05, SPRING + 0.17, s * POST - 0.255, s * POST + 0.255)
		for k: float in [-1.0, 1.0]:
			bx("lit", WEST, EAST, SPRING + 0.40, SPRING + 0.47, s * POST + k * 0.27 - 0.04, s * POST + k * 0.27 + 0.04, LAMPC)
	# 一道道拱肋：跟着柱子走，眼睛顺着进去
	for i in DOORS + 1:
		var x := WEST + 0.6 + DOOR * i
		vault(x - 0.15, x + 0.15, -POST + 0.24, POST - 0.24, SPRING + 0.34, 1.08, inner, 14, 0.90)
		for s: float in [-1.0, 1.0]:
			vault(x - 0.15, x + 0.15, minf(s * (POST + 0.24), s * BACK), maxf(s * (POST + 0.24), s * BACK), SPRING + 0.34, 0.78, [s * (POST + 0.24)], 14, 0.86)
	# 当中一溜吊着的灯管，断成一截一截
	for i in DOORS:
		var x := door_x(i)
		for s: float in [-0.9, 0.9]:
			bx("enamel", x - 1.9, x + 1.9, 4.22, 4.30, s - 0.09, s + 0.09, STEEL)
			bx("lit", x - 1.86, x + 1.86, 4.19, 4.22, s - 0.07, s + 0.07, LAMPC)
			for e: float in [-1.5, 1.5]:
				bx("enamel", x + e - 0.012, x + e + 0.012, 4.30, 5.3, s - 0.012, s + 0.012, STEEL_D)
	hit(WEST, EAST, SPRING + 1.5, SPRING + 1.8, -BACK, BACK)
	for s: float in [-1.0, 1.0]:
		hit(WEST, EAST, SPRING, SPRING + 0.5, s * POST - 0.28, s * POST + 0.28)


func _posts() -> void:
	for i in DOORS + 1:
		var x := WEST + 0.6 + DOOR * i
		for s: float in [-1.0, 1.0]:
			var z := s * POST
			cyl("enamel", Vector3(x, 0.0, z), 0.34, 0.34, SPRING, 20, MILK)
			cyl("shiny", Vector3(x, 0.0, z), 0.365, 0.365, 0.20, 20, STEEL)
			cyl("line", Vector3(x, 2.62, z), 0.352, 0.352, 0.16, 20)
			cyl("enamel", Vector3(x, SPRING - 0.14, z), 0.36, 0.46, 0.14, 20, MILK)
			hit(x - 0.3, x + 0.3, 0.0, SPRING, z - 0.3, z + 0.3)
			if i % 2 == (0 if s > 0 else 1) and i > 0 and i < DOORS:      # 柱子上竖着的站名，朝两头
				for f_: int in 2:
					at(Vector3(x, 0, z), PI * 0.5 + PI * f_, func() -> void:
						bx("c", -0.20, 0.20, 1.20, 2.50, 0.33, 0.37, INK_P)
						bx("line", -0.20, 0.20, 2.42, 2.50, 0.37, 0.375)
						names.append([sign_text("", Vector3(0, 1.80, 0.378), 0.0052, Color("#f6f1e6"), 16.0), "tall"]))


## 一侧：站台门、铁轨、站名墙。写的时候当它在 +Z 那边
func _side(s: int) -> void:
	# 道床、钢轨、第三轨的黄罩子
	bx("bed", WEST - TUBE, EAST + TUBE, PIT - 0.2, PIT, EDGE, BACK)
	for z: float in [5.85, 7.35]:
		bx("shiny", WEST - TUBE, EAST + TUBE, PIT + 0.06, PIT + 0.16, z - 0.04, z + 0.04, Color("#9a9ea2"))
	bx("c", WEST - TUBE, EAST + TUBE, PIT + 0.10, PIT + 0.24, 8.02, 8.16, Color("#c9a13c"))
	for i in 38:
		bx("c", WEST + i * 1.3, WEST + i * 1.3 + 0.3, PIT, PIT + 0.06, 5.5, 7.7, Color("#6a655f"))
	# 外墙：白瓷砖，顶上一条线路色
	bx(ns("tile"), WEST, EAST, PIT, SPRING + 0.46, BACK, BACK + 0.2)
	at(Vector3(0, 0, BACK), PI, func() -> void:
		bx("line", -EAST, -WEST, 3.18, 3.44, 0.0, 0.03)
		bx("c", -EAST, -WEST, -0.10, 0.02, 0.0, 0.10, STEEL_D)
		for i in DOORS:
			var x := -door_x(i)
			match i % 3:
				1:      # 老一号线那种大红字站名
					names.append([sign_text("", Vector3(x, 1.95, 0.02), 0.0185, Color("#c8322c"), 60.0), "wide"])
					names.append([sign_text("", Vector3(x, 0.92, 0.02), 0.0050, Color("#6f6a68"), 24.0), "latin"])
				_:
					lightbox(x, 1.62, 0.0, i + (3 if s > 0 else 0), 3.3, 1.7)
			if i < DOORS - 1:
				bx("c", x - DOOR * 0.5 - 0.03, x - DOOR * 0.5 + 0.03, 0.02, 3.18, 0.0, 0.03, Color("#b9b2a6")))
	hit(WEST, EAST, PIT, SPRING + 2.0, BACK, BACK + 0.4)
	# 两头进了洞的那截只到站厅地板底下：站厅就在东头洞的上面，墙再高就横在厅里，看不见，从街上下来直着走会顶住
	for e: Array in [[WEST - 30.0, WEST], [EAST, EAST + 30.0]]:
		hit(e[0], e[1], PIT, HALL - 0.5, BACK, BACK + 0.4)
	for e: Array in [[WEST - TUBE, WEST], [EAST, EAST + TUBE]]:
		tunnel(e[0], e[1])
	# 两头的洞口：一圈厚边，里头黑下去
	for e: Array in [[WEST, -1.0], [EAST, 1.0]]:
		var x0: float = e[0]
		var d: float = e[1]
		bx("ceil", minf(x0, x0 + d * 0.5), maxf(x0, x0 + d * 0.5), 3.62, SPRING + 1.7, EDGE - 0.1, BACK + 0.2, Color("#8f8594"))
		for z: float in [EDGE - 0.02, BACK - 0.02]:
			bx("c", minf(x0, x0 + d * 0.5), maxf(x0, x0 + d * 0.5), PIT, 3.62, z - 0.14, z + 0.14, Color("#8f8a88"))
	_gates(s)


## 半高站台门：固定的玻璃一段一段，门口两扇往两边拉
func _gates(s: int) -> void:
	var z := EDGE - 0.16
	var half := GAP * 0.5
	var was := WEST
	for i in DOORS + 1:
		var to := door_x(i) - half if i < DOORS else EAST
		_pane_run(was, to, z)
		if i < DOORS:
			was = door_x(i) + half
			var cx := door_x(i)
			for e: float in [-1.0, 1.0]:      # 门柱：上头一颗灯，开门的时候亮
				bx("c", cx + e * (half + 0.09) - 0.09, cx + e * (half + 0.09) + 0.09, 0.0, GATE_H + 0.10, z - 0.11, z + 0.11, STEEL)
				bx("line_lit", cx + e * (half + 0.09) - 0.05, cx + e * (half + 0.09) + 0.05, GATE_H + 0.10, GATE_H + 0.14, z - 0.05, z + 0.05)
			# 地上的脚印和箭头：先下后上
			bx("flat", cx - 0.10, cx + 0.10, 0.0, 0.007, z - 1.62, z - 1.14, Color("#f6f1e6"))
			prism([Vector2(-0.24, 0.0), Vector2(0.24, 0.0), Vector2(0.0, 0.30)], 0.0, 0.007, Color("#f6f1e6"), Transform3D(Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.BACK, PI), Vector3(cx, 0.0, z - 1.64)), "flat")
			for e: float in [-1.0, 1.0]:
				bx("flat", cx + e * 0.95 - 0.06, cx + e * 0.95 + 0.06, 0.0, 0.007, z - 1.75, z - 0.95, Color("#2E8B7A") if e * s > 0 else Color("#D9485F"))


func _pane_run(x0: float, x1: float, z: float) -> void:
	if x1 - x0 < 0.3:
		return
	bx("c", x0, x1, 0.0, 0.16, z - 0.07, z + 0.07, STEEL_D)
	bx("c", x0, x1, GATE_H - 0.10, GATE_H, z - 0.08, z + 0.08, STEEL)
	bx("clear", x0, x1, 0.16, GATE_H - 0.10, z - 0.012, z + 0.012)
	bx("line", x0, x1, 0.92, 0.98, z - 0.016, z + 0.016)
	var n := maxi(1, roundi((x1 - x0) / 1.9))
	for i in n + 1:
		var x := lerpf(x0, x1, float(i) / n)
		bx("c", x - 0.03, x + 0.03, 0.16, GATE_H - 0.10, z - 0.05, z + 0.05, STEEL)
	hit(x0, x1, 0.0, GATE_H, z - 0.1, z + 0.1, true)


## 会动的门扇：一侧的九扇左半并成一件、右半并成一件，开门只挪两个节点
func build_leaves() -> void:
	for s: int in [-1, 1]:
		leaves[s] = []
		for e: int in [-1, 1]:
			var z := (EDGE - 0.16) * s
			_begin()
			for i in DOORS:
				var x0 := door_x(i) + minf(0.0, e * GAP * 0.5)
				var x1 := x0 + GAP * 0.5
				bx("c", x0, x1, 0.02, 0.14, z - 0.045, z + 0.045, STEEL_D)
				bx("c", x0, x1, GATE_H - 0.16, GATE_H - 0.06, z - 0.045, z + 0.045, STEEL)
				bx("clear", x0, x1, 0.14, GATE_H - 0.16, z - 0.01, z + 0.01)
				for x: float in [x0 + 0.03, x1 - 0.03]:
					bx("c", x - 0.03, x + 0.03, 0.14, GATE_H - 0.16, z - 0.04, z + 0.04, STEEL)
				bx("lit", door_x(i) + e * 0.20 - 0.07, door_x(i) + e * 0.20 + 0.07, 0.96, 1.10, z - 0.016, z + 0.016, WARN)
			var n := Node3D.new()
			n.name = "gate_%d_%d" % [s, e]
			add_child(n)
			_commit(n, false)
			leaves[s].append(n)


func _west_end() -> void:
	at(Vector3(WEST, 0, 0), PI * 0.5, func() -> void:
		wall(ns("redtile"), -EDGE, EDGE, 0.0, SPRING + 1.6, 0.0, 0.2, [Rect2(1.3, 0.0, 1.5, 2.9)])
		hit(-EDGE, EDGE, 0.0, 4.0, -0.3, 0.0)
		bx("c", 1.3, 2.8, 0.0, 2.9, -0.12, -0.06, Color("#8fa3a0"))
		bx("shiny", 1.45, 1.52, 1.2, 1.5, -0.06, -0.02, STEEL)
		sign_text("设备区  非请勿入", Vector3(2.05, 2.1, -0.05), 0.0030, INK_P, 14.0)
		prop("wall_clock", Vector3(0.0, 3.1, 0.02), 0.0, 1.5)
		prop("extinguisher", Vector3(-1.1, 0.0, 0.34), 0.3, 1.0)
		prop("extinguisher", Vector3(-1.6, 0.0, 0.34), -0.2, 1.0)
		prop("fire_alarm", Vector3(-1.35, 1.75, 0.02), 0.0, 1.3)
		_vendor(-4.1, 0.02, 0)
		_vendor(-2.95, 0.02, 2)
		hit(-4.7, -2.38, 0.0, 2.4, 0.0, 0.82)
		prop("snake_plant", Vector3(3.9, 0.0, 0.5), 0.4, 1.2)
		hit(-1.9, -0.8, 0.0, 1.0, 0.0, 0.6, true)
		hit(3.5, 4.3, 0.0, 1.2, 0.1, 0.9, true))


## 台面当中：背靠背的长椅、垃圾桶、路线图、玻璃的直梯、售货机
func _furniture() -> void:
	for x: float in [-30.2, -9.4, 1.0]:
		_bench(x)
	for q: Array in [[-25.0, 1], [-4.2, 2]]:
		_info(float(q[0]), int(q[1]))
	_lift(-17.2)
	for x: float in [-32.9, 3.4]:
		prop("trash_bins", Vector3(x, 0, 0.0), PI * 0.5, 1.0)
		hit(x - 0.25, x + 0.25, 0.0, 0.9, -0.5, 0.5, true)
	prop("wet_sign", Vector3(-20.6, 0, 1.5), 0.5, 1.3)
	for q: Array in [[-25.0, 1.0], [1.0, -1.0]]:
		prop("cctv", Vector3(q[0], 3.55, float(q[1]) * 1.9), PI * 0.5 * float(q[1]), 0.8)
	# 吊牌：这一侧往哪开、出口往哪走
	for i: int in [1, 3, 5, 7]:
		var x := door_x(i) + DOOR * 0.5
		at(Vector3.ZERO, 0.0, func() -> void:
			hanging(x, 3.42, 0.0, PI * 0.5, 4.4,      # 朝东的一面：从楼梯下来看见的
				[["1", -1.95, 0.0066, "line"], ["←", -1.45, 0.0072], ["→", 1.45, 0.0072], ["2", 1.95, 0.0066, "line"]],
				[["出口", 0.55, 0.0060, "warn"], ["↑", -0.55, 0.0072]], 5.3)
			for s: int in [-1, 1]:
				at(Vector3(x, 3.42, 0), PI * 0.5, func() -> void:
					next_signs.append([sign_text("", Vector3(s * 0.66, 0.0, 0.082), 0.0034, Color("#f6f1e6"), 22.0), "to", -s])))
	# 门头上的小屏：下一班还有几分钟
	for s: int in [-1, 1]:
		for i: int in [2, 6]:
			at(Vector3(door_x(i), 3.05, s * (POST - 0.55)), 0.0 if s < 0 else PI, func() -> void:
				bx("c", -0.95, 0.95, -0.30, 0.30, -0.06, 0.0, INK_P)
				bx("lit", -0.88, 0.88, -0.24, 0.24, 0.0, 0.006, Color("#1c2a2c"))
				for e: float in [-0.7, 0.7]:
					rod([Vector3(e, 0.30, -0.03), Vector3(e, 0.95, -0.03)], 0.016, STEEL_D, 5)
				next_signs.append([sign_text("", Vector3(0, 0.0, 0.012), 0.0036, Color("#ffcf6a"), 20.0), "wait", s]))


func _bench(x: float) -> void:
	at(Vector3(x, 0, 0), 0.0, func() -> void:
		for s: float in [-1.0, 1.0]:
			bx("line", -1.5, 1.5, 0.46, 0.53, s * 0.08, s * 0.60)
			r(Vector3(0, 0.78, s * 0.07), Vector3(3.0, 0.34, 0.05), 0.0, s * 0.12, 0.0, MILK, "enamel")
			for k: float in [-1.0, 0.0, 1.0]:      # 一个一个座当中的扶手
				bx("c", k * 0.75 - 0.02, k * 0.75 + 0.02, 0.53, 0.74, s * 0.12, s * 0.56, STEEL)
		for e: float in [-1.25, 1.25]:
			bx("c", e - 0.05, e + 0.05, 0.0, 0.46, -0.42, 0.42, STEEL_D)
		hit(-1.5, 1.5, 0.0, 0.95, -0.55, 0.55, true))


## 两面的牌子：一面线路图，一面这附近的图
func _info(x: float, k: int) -> void:
	at(Vector3(x, 0, 0), PI * 0.5, func() -> void:
		for e: float in [-1.15, 1.15]:
			bx("c", e - 0.05, e + 0.05, 0.0, 2.55, -0.07, 0.07, STEEL)
		bx("c", -1.1, 1.1, 0.72, 2.48, -0.06, 0.06, INK_P)
		for i in 2:
			at(Vector3.ZERO, PI * i, func() -> void:
				bx("lit", -1.04, 1.04, 0.78, 2.42, 0.06, 0.066, Color("#f4eee1"))
				if (i + k) % 2 == 0:
					line_map(0.0, 1.55, 0.068, 1.9)
				else:
					area_map(0.0, 1.55, 0.068, 1.9, 1.5))
		hit(-1.2, 1.2, 0.0, 2.55, -0.1, 0.1))


var stops: Array = []      ## 线路图：[点 Label3D, 名 Label3D, 第几站, 当中在哪, 多宽]，站数变了点也跟着挪（metro3d._line_maps）
const STOPS := 7

func line_map(x: float, y: float, z: float, w: float) -> void:
	sign_text("本线车站", Vector3(x - w * 0.30, y + 0.60, z + 0.004), 0.0030, INK_P, 12.0)
	bx("line_lit", x - w * 0.46, x + w * 0.46, y + 0.02, y + 0.09, z, z + 0.002)
	for i in STOPS:
		stops.append([sign_text("●", Vector3(x, y + 0.055, z + 0.005), 0.0030, INK_P, 14.0), sign_text("", Vector3(x, y - 0.32, z + 0.006), 0.0024, INK_P, 10.0), i, x, w, frame])


## 站外头的图：河、两条街、几片房子。只画个意思，走近了看得出是这一带
func area_map(x: float, y: float, z: float, w: float, h: float) -> void:
	bx("lit", x - w * 0.5, x + w * 0.5, y - h * 0.5, y + h * 0.5, z, z + 0.002, Color("#e9e1cd"))
	prism([Vector2(x - w * 0.5, y - h * 0.34), Vector2(x - w * 0.1, y - h * 0.20), Vector2(x + w * 0.5, y - h * 0.38), Vector2(x + w * 0.5, y - h * 0.20), Vector2(x - w * 0.1, y - h * 0.02), Vector2(x - w * 0.5, y - h * 0.16)], z + 0.002, z + 0.004, Color("#a9cfd3"), Transform3D.IDENTITY, "lit")
	for k in 9:
		var px := x - w * 0.46 + w * 0.19 * (k % 5)
		var py := y + h * (0.10 + 0.20 * (k / 5)) + 0.02 * (k % 3)
		bx("lit", px, px + w * 0.15, py, py + h * 0.14, z + 0.002, z + 0.004, [Color("#d6c3a5"), Color("#cfae9c"), Color("#c3cbb2")][k % 3])
	bx("lit", x - w * 0.5, x + w * 0.5, y + h * 0.035, y + h * 0.075, z + 0.003, z + 0.005, Color("#fbf7ec"))
	prism([Vector2(x - 0.07, y + 0.10), Vector2(x + 0.07, y + 0.10), Vector2(x, y + 0.02)], z + 0.006, z + 0.008, Color("#D9485F"), Transform3D.IDENTITY, "lit")
	prism(arc(x, y + 0.14, 0.075, 0.075, 14, 0.0, TAU - 0.4), z + 0.006, z + 0.008, Color("#D9485F"), Transform3D.IDENTITY, "lit")
	sign_text("你在这里", Vector3(x + 0.36, y + 0.14, z + 0.01), 0.0024, INK_P, 9.0)


## 玻璃直梯：一口亮着的玻璃井，站台当中最高的一样东西，从哪头都认得出走到哪了
func _lift(x: float) -> void:
	at(Vector3(x, 0, 0), 0.0, func() -> void:
		var hw := 1.15
		for a: float in [-hw, hw]:
			for c: float in [-hw, hw]:
				bx("c", a - 0.07, a + 0.07, 0.0, 5.3, c - 0.07, c + 0.07, STEEL)
		for y: float in [0.0, 2.7, 4.3]:
			for s: float in [-hw, hw]:
				bx("line", -hw, hw, y, y + 0.16, s - 0.05, s + 0.05)
				bx("line", s - 0.05, s + 0.05, y, y + 0.16, -hw, hw)
		for s: float in [-hw, hw]:
			bx("clear", -hw, hw, 0.16, 5.3, s - 0.01, s + 0.01)
		bx("clear", -hw - 0.01, -hw + 0.01, 0.16, 5.3, -hw, hw)
		# 轿厢停在台面上
		bx("c", -1.0, 1.0, 0.03, 0.10, -1.0, 1.0, STEEL_D)
		bx("lit", -0.95, 0.95, 2.52, 2.58, -0.95, 0.95, LAMPC)
		bx("enamel", -1.0, 1.0, 2.58, 2.66, -1.0, 1.0, MILK)
		bx("enamel", -1.0, -0.95, 0.10, 2.52, -1.0, 1.0, Color("#c9cfcc"))
		rod([Vector3(0, 2.66, 0), Vector3(0, 5.3, 0)], 0.03, INK_P, 6)
		for e: float in [-0.5, 0.5]:      # 两扇门，朝东
			bx("c", hw - 0.04, hw + 0.02, 0.10, 2.56, e - 0.47, e + 0.47, STEEL)
			bx("clear", hw + 0.02, hw + 0.03, 0.5, 2.3, e - 0.28, e + 0.28)
		at(Vector3(hw + 0.08, 0, 0), PI * 0.5, func() -> void:
			bx("c", -0.42, 0.42, 2.78, 3.20, 0.0, 0.05, INK_P)
			sign_text("直梯", Vector3(0, 2.99, 0.056), 0.0046, Color("#f6f1e6"), 22.0))
		hit(-1.2, 1.2, 0.0, 5.3, -1.2, 1.2))


## 一台售货机，脸朝 +Z
func _vendor(x: float, z: float, k: int) -> void:
	var body: Color = [Color("#c8463c"), Color("#2f6f78"), Color("#e4ddcc"), Color("#4A3546")][k % 4]
	bx("enamel", x - 0.56, x + 0.56, 0.06, 2.34, z, z + 0.78, body)
	bx("c", x - 0.52, x + 0.52, 0.0, 0.06, z + 0.04, z + 0.72, INK_P)
	bx("lit", x - 0.48, x + 0.24, 0.78, 2.20, z + 0.78, z + 0.79, Color("#fdf3dc"))
	for j in 4:
		bx("flat", x - 0.48, x + 0.24, 0.80 + j * 0.34, 0.82 + j * 0.34, z + 0.79, z + 0.81, STEEL)
		for i in 5:
			var c: Color = [Color("#d9485f"), Color("#2E8B7A"), Color("#e8b23a"), Color("#4a6aa0"), Color("#8b5a3c")][(i * 2 + j * 3 + k) % 5]
			bx("lit", x - 0.45 + i * 0.137, x - 0.35 + i * 0.137, 0.82 + j * 0.34, 1.05 + j * 0.34, z + 0.79, z + 0.80, c)
			bx("lit", x - 0.43 + i * 0.137, x - 0.37 + i * 0.137, 1.05 + j * 0.34, 1.09 + j * 0.34, z + 0.79, z + 0.80, Color("#f6f1e6"))
	bx("c", x + 0.30, x + 0.50, 1.30, 1.72, z + 0.78, z + 0.80, INK_P)
	bx("lit", x + 0.33, x + 0.47, 1.52, 1.68, z + 0.80, z + 0.804, Color("#8fe0cf"))
	bx("c", x - 0.42, x + 0.20, 0.26, 0.56, z + 0.78, z + 0.79, INK_P)
