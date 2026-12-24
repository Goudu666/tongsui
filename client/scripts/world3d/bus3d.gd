extends "res://scripts/world3d/place3d.gd"
## 8 路公交车（content/maps/bus.yaml，宽 20 米）：两节车厢当中一道折棚、一块会转的圆盘。谁都挤这一趟。
## 车头在左边（往左开，车门这一侧正好是后墙，外头就是便道）。车上的东西都不动，动的是窗外那座城：
##   _city  一个街区 BLOCK 米，三份接着排，往右流；远近的快慢由透视自己出来
## 镜头也在车上（eye）：贴近了平着看，近处是地板、车顶和一根扶手，看不见车外头，像坐在对面那排座上看他们。
##   _halt  站牌和等车的人，一趟 LEG 米来一回；到站慢下来、停住、开门、关门、再走（_dist 算走到哪儿了）
## 流动的东西只用没有花纹的料（花纹按世界坐标贴，一动就爬）。

const W := 20.0
const ZF := 1.0
const ZN := 2.9         ## 地板和车顶往镜头这边铺到哪儿：过了这儿就出画了
const X0 := 0.5
const X1 := 19.6
const ZW := -2.3        ## 靠便道那面车帮
const ROOF := 3.5
const JOINT := [9.4, 10.7]   ## 折棚
const DOORS := [5.6, 14.4]
const ROAD := -0.82
const REDB := Color("#b5402f")
const CREAMB := Color("#f0e4c6")
const FLOOR := Color("#7f6a56")
const NEAR_LAYER := 4
const GREENV := Color("#3f7562")
const RAIL := Color("#d9b04c")
const SILL := 0.96
const HEAD := 2.74
const WATER := preload("res://shaders/3d/river_water.gdshader")
const Glow := preload("res://scripts/world3d/glow3d.gd")
const WATER_Y := -1.75   ## 河面（车地板是 0）
const BANK_Z := -58.0    ## 对岸

const BLOCK := 48.0      ## 窗外一段多长：一段街、一段桥，轮着来
const LEG := BLOCK * 2.0
const V := 6.0          ## 开起来一秒几米
const T_STOP := 7.0
const T_UP := 3.0
const T_DOWN := 4.0
const T_RUN := LEG / V - (T_UP + T_DOWN) * 0.5

var _city: Node3D
var _halt: Node3D
var _near: Array = []     ## 镜头这一侧的杆子和椅子：[Node3D, x, z, 离人多近算挡着（米）, 让开了几成]
var _seen := 0.0          ## 这张图亮出来多久了
var _leaves: Array = []   ## [Node3D, 往哪边折]
var parked := false        ## 烘 2D 底图时停住：一片一片拍，街不能在两片当中往前走
var _bt := T_STOP + T_UP + 2.4   ## 一进来正开着
var _sweep: Array = []    ## 路边的灯，从人脸上一盏一盏扫过去：[灯在 lamps 里排第几, 差多少米]
var _water: ShaderMaterial


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 808
	look = p_look
	_base_mats()
	open_dry.append(_dry_lo.size())
	_dry(Vector3(X0, -0.05, ZW - 0.1), Vector3(X1, ROOF, ZN + 0.2))
	eye = {"lift": -0.1, "dist": 0.9}
	sun_to = {"day": Vector3(0.50, -0.42, -0.80), "dusk": Vector3(-0.62, -0.34, -0.74)}
	heroes = [Vector3(7.0, 3.1, 0.35), Vector3(12.3, 3.1, 0.35)]
	_begin()
	_body()
	part("body")
	_begin()
	_seats()
	part("seats")
	_begin()
	_front()
	part("front")
	_begin()
	_riders()
	part("riders")
	_straps()
	_door_leaves()
	_near_side()
	_begin()
	b(-14.0, W + 14.0, ROAD - 0.5, ROAD, -4.2, ZW - 0.3, Color("#5d5c61"))
	part("road")
	_street()
	_stop()
	_lights()
	set_look(look)
	set_season(season)
	_roll(0.0)


# ---------------------------------------------------------------- 车

func _body() -> void:
	for e in [[X0, JOINT[0]], [JOINT[1], X1]]:
		var x0: float = e[0]
		var x1: float = e[1]
		b(x0, x1, -0.12, 0.0, ZW, ZN, FLOOR)
		for i in int((x1 - x0) / 0.36):   # 木条地板的缝
			f3(x0 + 0.2 + i * 0.36, x0 + 0.215 + i * 0.36, ZW, ZN, FLOOR.darkened(0.3), 0.001)
		# 走道当中一条磨亮的
		f3(x0 + 0.1, x1 - 0.1, -0.5, 0.42, FLOOR.lightened(0.10), 0.0006)
		_side(x0, x1)
		# 扶手杆：顶上一根通到头，隔几步一根立着的
		rod([Vector3(x0 + 0.4, 2.72, -1.05), Vector3(x1 - 0.4, 2.72, -1.05)], 0.028, RAIL, 7)
	for x in [3.7, 6.5, 8.9, 11.2, 13.75, 17.9]:
		pole(Vector3(x, 0.0, -1.05), 0.028, ROOF, RAIL, 0.028, 7)
	# 两头
	bx(ns("c"), X0 - 0.12, X0, -0.5, 1.02, ZW, ZN, REDB)
	bx(ns("c"), X0 - 0.12, X0, 2.72, ROOF + 0.16, ZW, ZN, CREAMB)
	bx(ns("c"), X1, X1 + 0.12, -0.5, 1.2, ZW, ZN, REDB)
	bx(ns("c"), X1, X1 + 0.12, 2.6, ROOF + 0.16, ZW, ZN, CREAMB)
	for z in [ZW, -0.7, 0.9, 2.6]:
		bx(ns("c"), X1, X1 + 0.12, 1.2, 2.6, z, z + 0.1, CREAMB)
		bx(ns("c"), X0 - 0.12, X0, 1.02, 2.72, z, z + 0.08, CREAMB)
	_joint()


## 车顶单放一层，不投影子：太阳从这边敞着的一面照进来
func _ceiling() -> void:
	for e in [[X0, JOINT[0]], [JOINT[1], X1]]:
		var x0: float = e[0]
		var x1: float = e[1]
		b(x0, x1, ROOF, ROOF + 0.12, ZW - 0.05, ZN, CREAMB)
		for i in int((x1 - x0) / 1.5):   # 一道道顶梁
			b(x0 + 0.7 + i * 1.5, x0 + 0.78 + i * 1.5, ROOF - 0.07, ROOF, ZW, ZN, CREAMB.darkened(0.2))
		# 两道顺着车走的风道
		for z in [-1.75, 1.55]:
			b(x0, x1, ROOF - 0.12, ROOF, z - 0.12, z + 0.12, CREAMB.darkened(0.14))
	for e: Array in [[2.9, false], [7.0, true], [12.3, true], [17.2, false]]:   # 顶灯：夜里只开两盏
		b(float(e[0]) - 0.56, float(e[0]) + 0.56, ROOF - 0.1, ROOF, -0.35, -0.05, TIN)
		if e[1]:
			bx("glow", float(e[0]) - 0.5, float(e[0]) + 0.5, ROOF - 0.125, ROOF - 0.1, -0.3, -0.1, Color("#ffe7b4"))
		else:
			b(float(e[0]) - 0.5, float(e[0]) + 0.5, ROOF - 0.125, ROOF - 0.1, -0.3, -0.1, Color("#8f8f88"))


## 一面车帮：下半截漆皮，上半截一扇扇大推拉窗；有门的地方空着
func _side(x0: float, x1: float) -> void:
	var door := float(DOORS[0]) if x0 < 5.0 else float(DOORS[1])
	var z0 := ZW - 0.09
	for e in [[x0, door - 0.62], [door + 0.62, x1]]:
		var a: float = e[0]
		var c: float = e[1]
		b(a, c, -0.52, 0.5, z0, ZW, CREAMB)
		b(a, c, 0.5, SILL - 0.04, z0, ZW + 0.02, GREENV)
		b(a, c, SILL - 0.05, SILL + 0.02, z0, ZW + 0.08, CREAMB)
		b(a, c, HEAD, ROOF, z0, ZW, CREAMB)
		b(a, c, HEAD - 0.02, HEAD + 0.04, z0, ZW + 0.05, GREENV)
		var n := maxi(int(round((c - a) / 1.75)), 1)
		var w := (c - a) / n
		for i in n + 1:
			var x := clampf(a + i * w, a + 0.04, c - 0.04)
			b(x - 0.04, x + 0.04, SILL, HEAD, z0, ZW + 0.02, CREAMB)
		for i in n:
			var x := a + i * w
			b(x + 0.04, x + w - 0.04, 2.27, 2.3, ZW - 0.07, ZW - 0.02, Color("#b9bdbd"))
			if w > 1.3:
				b(x + w * 0.5 - 0.016, x + w * 0.5 + 0.016, 2.3, HEAD, ZW - 0.07, ZW - 0.02, Color("#b9bdbd"))
			if i % 2 == 0:   # 拉到一边的蓝布帘
				drape(x + 0.06, x + 0.24, SILL + 0.04, HEAD - 0.06, ZW + 0.03, Color("#6d93a4"), 3, 0.8, 0.0, 0.04)
	b(door - 0.7, door - 0.62, -0.5, ROOF, z0, ZW + 0.05, CREAMB.darkened(0.12))
	b(door + 0.62, door + 0.7, -0.5, ROOF, z0, ZW + 0.05, CREAMB.darkened(0.12))
	b(door - 0.7, door + 0.7, HEAD, ROOF, z0, ZW + 0.05, GREENV)
	b(door - 0.62, door + 0.62, -0.42, -0.3, ZW - 0.3, ZW + 0.02, Color("#8f9496"))
	# 路线图、票价、几句规矩
	f(door - 0.6, door + 0.6, 2.98, 3.32, ZW + 0.052, CREAMB)


## 折棚：一折一折的灰帆布，当中一块圆盘，拐弯的时候自己转
func _joint() -> void:
	var x0: float = JOINT[0]
	var x1: float = JOINT[1]
	var grey := Color("#5f6468")
	for i in 7:
		var x := lerpf(x0, x1, (i + 0.5) / 7.0)
		var w := (x1 - x0) / 14.0
		var c := grey if i % 2 else grey.lightened(0.14)
		b(x - w, x + w, -0.3, ROOF + 0.04, ZW - 0.1 + 0.09 * (i % 2), ZW + 0.02 + 0.09 * (i % 2), c)
	b(x0, x1, -0.14, -0.03, ZW, ZN, Color("#4d4a4b"))
	cyl("c", Vector3((x0 + x1) * 0.5, -0.03, -0.62), 1.22, 1.22, 0.035, 34, Color("#8d9194"))
	cyl("c", Vector3((x0 + x1) * 0.5, 0.005, -0.62), 1.1, 1.1, 0.006, 34, Color("#767a7e"))
	for i in 7:
		f3((x0 + x1) * 0.5 - 0.9 + i * 0.3 - 0.02, (x0 + x1) * 0.5 - 0.9 + i * 0.3 + 0.02, -0.62 - 0.55, -0.62 + 0.55, Color("#a4a8aa"), 0.013)
	# 两根弯扶手，小孩抓着站圆盘
	for x in [x0 - 0.08, x1 + 0.08]:
		pole(Vector3(x, 0.0, ZW + 0.35), 0.03, ROOF, RAIL, 0.03, 7)
	rod([Vector3(x0 + 0.06, 1.1, ZW + 0.2), Vector3(x1 - 0.06, 1.1, ZW + 0.2)], 0.03, RAIL, 7)


## 折棚的顶，和车顶一层
func _joint_top() -> void:
	var x0: float = JOINT[0]
	var x1: float = JOINT[1]
	for i in 7:
		var x := lerpf(x0, x1, (i + 0.5) / 7.0)
		var w := (x1 - x0) / 14.0
		var up := 0.06 * (i % 2)
		b(x - w, x + w, ROOF - 0.04 + up, ROOF + 0.08 + up, ZW, ZN, Color("#5f6468") if i % 2 else Color("#767b80"))


func f3(x0: float, x1: float, z0: float, z1: float, col: Color, y: float) -> void:
	bx("flat", x0, x1, y, y + 0.004, z0, z1, col)


const ROWS := [4.3, 8.15, 11.75, 12.7, 16.0, 17.0]

## 座：脸朝车头（往左）。两人一排，木条面、铁架子
func _seats() -> void:
	for x in ROWS:
		_seat(float(x))
	# 末排：一条长座，横在车尾，脸也朝前
	b(18.7, 19.3, 0.36, 0.48, ZW + 0.05, -0.75, GREENV)
	b(19.28, 19.45, 0.4, 1.25, ZW + 0.05, -0.75, GREENV)
	b(18.8, 19.4, 0.0, 0.36, ZW + 0.05, -0.8, Color("#8a8276"))
	# 售票员的高座和小桌：票夹、零钱盒、一块擦玻璃的布
	b(6.55, 7.3, 0.86, 0.92, ZW + 0.05, -1.5, WOOD_L)
	b(6.55, 6.61, 0.0, 0.88, ZW + 0.05, -1.5, REDB)
	b(6.55, 7.3, 0.55, 0.88, -1.54, -1.5, REDB)
	b(6.7, 6.95, 0.92, 1.0, -1.95, -1.72, TIN)
	for i in 3:
		b(7.02 + i * 0.075, 7.08 + i * 0.075, 0.92, 1.07, -1.9, -1.78, [Color("#e0a0a8"), Color("#e6d58a"), Color("#9cc3a8")][i])
	b(7.5, 7.75, 0.5, 0.56, -2.1, -1.65, GREENV)
	legs(7.52, 7.73, -2.08, -1.67, 0.5, 0.025, IRON)
	# 门边的牌子
	_labels["fare"] = _label("票价 五角", Vector3(5.6, 3.15, ZW + 0.07), 0.005, REDB)
	_labels["route"] = _label("火车站 － 动物园", Vector3(14.4, 3.15, ZW + 0.07), 0.0034, REDB)
	f(11.35, 13.1, 2.94, 3.32, ZW + 0.012, Color("#f6efdc"))
	_label("老 幼 病 残 孕 专 座", Vector3(12.22, 3.13, ZW + 0.03), 0.0042, REDB)
	f(15.6, 17.4, 2.94, 3.32, ZW + 0.012, Color("#f6efdc"))
	_label("请勿将头手伸出窗外", Vector3(16.5, 3.13, ZW + 0.03), 0.0042, GREENV)


func _seat(x: float, rows := [-1.98, -1.52], wood := WOOD_L) -> void:
	var near: float = float(rows[1]) + 0.18
	for z: float in rows:
		for i in 4:
			b(x - 0.22 + i * 0.11, x - 0.13 + i * 0.11, 0.42, 0.46, z - 0.2, z + 0.2, wood)
		for i in 4:
			b(x + 0.22, x + 0.26, 0.58 + i * 0.15, 0.7 + i * 0.15, z - 0.2, z + 0.2, wood)
	rod([Vector3(x - 0.2, 0.0, near), Vector3(x - 0.2, 0.42, near), Vector3(x + 0.23, 0.42, near), Vector3(x + 0.28, 1.2, near), Vector3(x + 0.28, 1.2, float(rows[0]) - 0.18)], 0.022, IRON, 6)
	pole(Vector3(x + 0.2, 0.0, near), 0.022, 0.42, IRON, 0.022, 6)


## 车头：方向盘、仪表、挡位杆，发动机盖上盖着一床花棉被，谁都愿意坐那儿，热乎
func _front() -> void:
	b(X0, 1.0, 0.0, 0.98, ZW, -0.5, Color("#3b4a4a"))
	b(X0, 1.12, 0.96, 1.04, ZW, -0.5, Color("#26302f"))
	for i in 3:
		ell(Vector3(1.02, 1.12, -2.0 + i * 0.3), Vector3(0.03, 0.09, 0.09), CREAMB, 12, 6)
	var hub := Vector3(1.42, 1.12, -1.5)
	var tilt := Basis(Vector3.BACK, 0.6)
	var ring: Array = []
	for i in 21:
		var a := TAU * i / 20.0
		ring.append(hub + tilt * Vector3(0.0, sin(a) * 0.32, cos(a) * 0.32))
	rod(ring, 0.026, Color("#26262b"), 6)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		rod([hub, hub + tilt * Vector3(0.0, sin(a) * 0.32, cos(a) * 0.32)], 0.018, Color("#26262b"), 5)
	rod([hub, Vector3(1.02, 0.72, -1.5)], 0.03, IRON, 6)
	# 司机座
	b(1.95, 2.4, 0.42, 0.54, -1.75, -1.25, GREENV)
	b(2.36, 2.48, 0.5, 1.35, -1.75, -1.25, GREENV)
	b(2.0, 2.36, 0.0, 0.42, -1.7, -1.3, IRON)
	# 发动机盖
	b(2.65, 3.45, 0.0, 0.5, -2.2, -1.2, Color("#8a8276"))
	b(2.6, 3.5, 0.5, 0.58, -2.22, -1.16, Color("#c25a58"))
	for i in 5:
		for j in 3:
			ell(Vector3(2.72 + i * 0.17, 0.585, -2.05 + j * 0.34 + 0.12 * (i % 2)), Vector3(0.05, 0.008, 0.05), [CREAMB, Color("#e8b8bc"), Color("#7fa58c")][(i + j) % 3], 8, 4, "flat")
	rod([Vector3(2.6, 0.5, -1.05), Vector3(2.45, 0.95, -1.0)], 0.02, IRON, 6)
	ell(Vector3(2.45, 0.99, -1.0), Vector3.ONE * 0.05, REDB, 8, 6)
	# 后视镜、挂着的平安符、遮阳板
	b(X0 + 0.02, X0 + 0.1, 2.35, 2.6, -1.9, -1.0, Color("#aeb8ba"))
	thermos(Vector3(0.78, 1.04, -0.75), Color("#c8483c"))


func _riders() -> void:
	person("ride", Vector3(2.12, 0.08, -1.5), 1.66, Color("#46576e"), 0.0, -1)                 # 司机
	b(1.98, 2.3, 1.5, 1.56, -1.62, -1.36, Color("#33445c"))
	person("ride_old", Vector3(4.3, 0.0, -1.98), 1.66, Color("#9b7a4e"), 0.0, -1)
	person("ride", Vector3(8.15, 0.0, -1.98), 1.66, Color("#54705f"), 0.0, -1)
	person("ride", Vector3(12.7, 0.0, -1.98), 1.66, Color("#a05a56"), 0.0, -1)
	person("ride_old", Vector3(11.75, 0.0, -1.52), 1.66, Color("#6f7d92"), 0.0, -1)
	# 脚边的家伙什：一篮子鸡蛋、一捆葱、一只编织袋
	lathe(Vector3(3.9, 0.0, -1.1), [[0.18, 0.0], [0.24, 0.22], [0.25, 0.24]], WOOD_L, 12)
	for i in 6:
		var a := i * 1.05
		ell(Vector3(3.9 + cos(a) * 0.12, 0.25, -1.1 + sin(a) * 0.12), Vector3(0.05, 0.06, 0.05), Color("#e9c7a4"), 8, 6)
	b(15.2, 15.62, 0.0, 0.52, -2.15, -1.75, Color("#c9563f"))
	for i in 3:
		b(15.19, 15.63, 0.1 + i * 0.16, 0.14 + i * 0.16, -2.16, -1.74, Color("#e8dcc0"))


## 拉手：一溜白环，跟着车晃
func _straps() -> void:
	for i in 26:
		var x := 1.4 + i * 0.7
		if x > 9.0 and x < 11.1:
			continue
		_strap(Vector3(x, 2.7, -1.05), i * 0.55)


func _strap(at: Vector3, phase: float) -> void:
	_begin()
	b(-0.018, 0.018, -0.26, 0.0, -0.006, 0.006, Color("#4a4d52"))
	var pts: Array = []
	for k in 11:
		var a := TAU * k / 10.0
		pts.append(Vector3(sin(a) * 0.075, -0.34 + cos(a) * 0.08, 0.0))
	rod(pts, 0.014, Color("#f3efe4"), 5)
	hang(at, phase, 0.13)


## 两道折叠门，一道两扇；到站往里折
func _door_leaves() -> void:
	for d in DOORS:
		for s in [-1.0, 1.0]:
			var n := Node3D.new()
			n.position = Vector3(float(d) + s * 0.6, 0.0, ZW - 0.03)
			add_child(n)
			_begin()
			for e in [[0.0, 0.07], [0.5, 0.57]]:
				var a: float = -s * float(e[0])
				var c: float = -s * float(e[1])
				b(minf(a, c), maxf(a, c), -0.3, 2.6, -0.025, 0.025, REDB)
			for y in [[-0.3, 0.1], [1.0, 1.1], [2.5, 2.6]]:
				b(minf(0.0, -s * 0.57), maxf(0.0, -s * 0.57), y[0], y[1], -0.024, 0.024, REDB)
			_commit(n, true)
			_leaves.append([n, s])


## 镜头这一侧：一根扶手和一溜拉手，几把椅子背。人在当中，前头后头都有东西，才像挤在车里
func _near_side() -> void:
	_begin()
	for e in [[X0 + 0.4, float(JOINT[0]) - 0.2], [float(JOINT[1]) + 0.2, X1 - 0.4]]:
		rod([Vector3(e[0], 3.06, 1.3), Vector3(e[1], 3.06, 1.3)], 0.026, RAIL, 7)
	_ceiling()
	_joint_top()
	_near_layer(part("near", false))
	for x: float in [1.7, 8.7, 11.35, 18.6]:
		_begin()
		pole(Vector3(0.0, 0.0, 1.3), 0.026, ROOF, RAIL, 0.026, 7)
		_near.append([_near_layer(part("near_pole", false, Vector3(x, 0.0, 0.0))), x, 1.3, 0.62, 0.0])
	for x: float in [1.2, 4.3, 8.95, 14.7, 18.3]:
		_begin()
		_seat(0.0, [1.95, 2.4], WOOD)
		_near.append([_near_layer(part("near_seat", false, Vector3(x, 0.0, 0.0))), x, 2.2, 0.85, 0.0])
	var i := 0
	for x: float in [1.9, 3.9, 7.35, 8.55, 11.3, 13.35, 15.35, 17.85]:   # 躲开后头墙上的字
		i += 1
		_strap(Vector3(x, 3.04, 1.3), i * 0.7 + 0.3)


## 扫过去的路灯不照这一层：车顶忽明忽暗太抢
func _near_layer(n: Node3D) -> Node3D:
	for c in n.get_children():
		(c as VisualInstance3D).layers = NEAR_LAYER
	return n


## 走过去的时候杆子、椅背从人前头扫过是对的；站定了还挡着脸、挡着腿就不对。
## 停下来的人要是正好在它后头，杆子收细收没、椅子往下沉出画，人一走再回来
func _clear_view(delta: float, cam_x: float) -> void:
	if stage == null or stage.world == null or stage.cam == null:
		return
	var dist: float = stage.cam.global_position.z
	_seen += delta
	for e: Array in _near:
		var sx := cam_x + (float(e[1]) - cam_x) * dist / maxf(dist - float(e[2]), 0.5)   # 在人站的那条线上看，它落在哪儿
		var over := false
		for a in stage.world.actors.values():
			over = over or (a.visible and not a.walking and absf(stage.to3d(a.position).x - sx) < float(e[3]))
		e[4] = move_toward(float(e[4]), 1.0 if over else 0.0, 1.0 if _seen < 0.5 else delta * 3.2)   # 一上车人就在那儿：当场让好
		var k := smoothstep(0.0, 1.0, float(e[4]))
		var n := e[0] as Node3D
		n.visible = k < 0.995
		if float(e[2]) < 2.0:
			n.scale.x = maxf(1.0 - k, 0.01)
		else:
			n.position.y = -1.5 * k


# ---------------------------------------------------------------- 窗外

func _street() -> void:
	_city = Node3D.new()
	_city.name = "city"
	add_child(_city)
	var town := _stretch(_block)
	for e in [["leaf_green", [Color("#5f8a56"), Color("#6f9a5c"), Color("#527a50")]], ["leaf_gold", [Color("#c9983e"), Color("#d8ad4c"), Color("#b98236")]]]:
		var leaf := Node3D.new()
		leaf.name = str(e[0])
		town.add_child(leaf)
		_begin()
		_crowns(e[1])
		_commit(leaf, false)
	town.add_child(_town_lights())
	var river := _stretch(_bridge)
	river.add_child(_river_lights())
	# 街、桥、街、桥：站牌在头一段街上
	river.position.x = -BLOCK
	for e: Array in [[town, -2.0], [river, -3.0], [river, 1.0]]:
		var c: Node3D = (e[0] as Node3D).duplicate()
		c.position.x = float(e[1]) * BLOCK
		_city.add_child(c)
	for c in _city.get_children():
		if c.has_node("leaf_green"):
			_season_nodes.append([c.get_node("leaf_green"), ["spring", "summer"]])
			_season_nodes.append([c.get_node("leaf_gold"), ["autumn"]])
	# 河面不跟着走（水纹是按世界坐标算的），岸在动就够了
	_water = ShaderMaterial.new()
	_water.shader = WATER
	_water.set_shader_parameter("far_z", BANK_Z)
	_water.set_shader_parameter("refl", 0.9)
	var pm := PlaneMesh.new()
	pm.size = Vector2(150.0, -BANK_Z - 6.0)
	var mi := MeshInstance3D.new()
	mi.name = "water"
	mi.mesh = pm
	mi.material_override = _water
	mi.position = Vector3(W * 0.5, WATER_Y, (BANK_Z - 6.0) * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _stretch(make: Callable) -> Node3D:
	var n := Node3D.new()
	_city.add_child(n)
	_begin()
	make.call()
	_commit(n, false)
	return n


## 一家一家铺面：墙、招牌、多宽；空的是两家当中露出来的天
const SHOPS := [["#a3473c", "#e9dcc0", 6.2], ["#d8c8a4", "#3f7562", 5.0], ["", "", 4.4], ["#c49a6c", "#2f5d73", 5.4], ["#b8b0a0", "#8f2430", 6.6], ["#8c6a54", "#d8a94e", 5.2], ["", "", 5.6], ["#cbb894", "#3d6a86", 9.6]]

## 一段街：便道、行道树、路灯、自行车；铺面一家挨一家，隔几家露出一截天；后头是楼，再后头是远处的楼影
func _block() -> void:
	b(0.0, BLOCK, ROAD - 0.4, ROAD + 0.12, -9.0, -4.2, Color("#a79f92"))
	b(0.0, BLOCK, ROAD - 0.4, ROAD + 0.16, -4.32, -4.18, Color("#c9c2b4"))
	b(0.0, BLOCK, WATER_Y - 0.6, ROAD - 0.1, BANK_Z, -9.0, Color("#8d877c"))
	for i in 60:   # 楼脚下一溜树，挡住地到头的那条线
		ell(Vector3(0.4 + i * 0.8, 0.35 + 0.95 * _rng.randf(), -26.5 - 0.3 * (i % 3)), Vector3(0.85, 0.66, 0.6), [Color("#5f7a4c"), Color("#7f8a48"), Color("#4f6e50")][i % 3], 8, 5)
	var x := 0.0
	for i in SHOPS.size():
		var w: float = SHOPS[i][2]
		if str(SHOPS[i][0]) == "":
			_yard_gap(x, x + w)
			x += w
			continue
		var wall_c := Color(str(SHOPS[i][0]))
		var trim := Color(str(SHOPS[i][1]))
		var h := 5.2 + 1.7 * ((i * 3) % 4)
		b(x, x + w, ROAD, h, -12.0, -9.0, wall_c)
		b(x, x + w, h, h + 0.25, -12.0, -8.8, wall_c.darkened(0.2))
		# 铺面：招牌、橱窗、门、遮阳布。招牌夜里自己亮
		b(x + 0.2, x + w - 0.2, 2.0, 2.75, -9.0, -8.84, trim)
		for k in 4:
			f(x + w * 0.5 - 1.1 + k * 0.58, x + w * 0.5 - 0.72 + k * 0.58, 2.18, 2.58, -8.82, Color("#f6ecd2"))
		b(x + 0.4, x + w - 1.7, ROAD + 0.6, 1.8, -8.995, -8.99, Color("#d9b98a"))
		for k in int((w - 2.4) / 0.62):   # 橱窗里的货：高高低低的一排影子
			var gx := x + 0.62 + k * 0.62
			b(gx, gx + 0.4, ROAD + 0.6, 0.3 + 0.75 * _rng.randf(), -8.96, -8.93, [Color("#7a4a40"), Color("#4b6a66"), Color("#b0803a"), Color("#5a4f6c")][(k + i) % 4])
		b(x + w - 1.45, x + w - 0.45, ROAD, 1.8, -8.99, -8.92, trim.darkened(0.25))
		if i % 2 == 0:
			prism([Vector2(0.0, 0.0), Vector2(0.0, 0.5), Vector2(1.0, 0.1), Vector2(1.0, 0.0)], 0.0, w - 0.5, trim.lightened(0.12), Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x + w - 0.25, 1.55, -9.0)))
		for j in int(w / 1.7):
			bx("glass_far", x + 0.5 + j * 1.7, x + 1.45 + j * 1.7, 3.2, 4.35, -8.99, -8.93, Color(_rng.randf(), _rng.randf(), _rng.randf()))
		x += w
	# 行道树、路灯
	for i in 6:
		var tx := 3.6 + i * 8.0
		if i == 3:
			continue
		_street_tree(Vector3(tx, ROAD + 0.1, -5.4), 0.9 + 0.12 * (i % 3))
	for i in 3:
		_road_lamp(7.4 + i * 16.0)
	# 路上的人，骑车的
	for e in [[5.8, -6.8, "#5f7484", "#3a3f4c", false], [14.6, -7.4, "#c2664e", "#c2664e", true], [15.4, -7.4, "#d8c27a", "#4d443c", false], [29.5, -6.6, "#54705f", "#45536a", false], [38.2, -7.2, "#b59d78", "#3a3f4c", false], [45.0, -6.9, "#8a5f7a", "#8a5f7a", true]]:
		bystander(Vector3(e[0], ROAD + 0.12, e[1]), 2.05, Color(str(e[2])), Color(str(e[3])), Color("#2c2629"), e[4])
	# 远处
	for i in 7:
		var fx := 0.6 + i * 6.8
		var h := 5.0 + 2.6 * ((i * 5) % 4)
		bx("plaster_far", fx, fx + 5.4, 0.0, h, -34.0, -28.0)
		for j in 4:
			for k in mini(int(h / 2.6), 2):
				bx("glass_far", fx + 0.5 + j * 1.2, fx + 1.2 + j * 1.2, 1.2 + k * 2.6, 2.5 + k * 2.6, -28.0, -27.95, Color(_rng.randf(), _rng.randf(), _rng.randf()))


## 两家铺子当中空一截：矮墙、墙头探出来的石榴树、晾着的床单，看得见后头的天
func _yard_gap(x0: float, x1: float) -> void:
	b(x0, x1, ROAD, 0.75, -9.3, -9.0, Color("#b06a55"))
	b(x0, x1, 0.75, 0.86, -9.36, -8.94, Color("#d8c9ae"))
	rod([Vector3(x0, 2.5, -11.5), Vector3(x1, 2.45, -11.5)], 0.02, IRON, 4)
	for i in 3:
		b(x0 + 0.5 + i * 1.25, x0 + 1.4 + i * 1.25, 1.2, 2.47, -11.52, -11.5, [Color("#efe6d2"), Color("#a9c0c4"), Color("#d99a92")][i])


func _road_lamp(x: float) -> void:
	var dark := GREENV.darkened(0.2)
	pole(Vector3(x, ROAD, -4.7), 0.06, 4.1, dark, 0.045, 7)
	rod([Vector3(x, ROAD + 4.1, -4.7), Vector3(x + 0.2, ROAD + 4.4, -4.6), Vector3(x + 0.7, ROAD + 4.4, -4.4)], 0.04, dark, 6)
	ell(Vector3(x + 0.75, ROAD + 4.3, -4.4), Vector3(0.24, 0.09, 0.12), Color("#fff0c4"), 10, 6, "glow")


## 街上的灯虚成的光斑：近处两盏路灯，再后头是铺面和远楼
func _town_lights() -> MeshInstance3D:
	var g := Glow.new()
	for i in 3:
		g.soft(Vector3(8.15 + i * 16.0, ROAD + 4.3, -4.3), 1.5, Color(1.0, 0.72, 0.36), 0.75)
	var x := 0.0
	for i in SHOPS.size():
		var w: float = SHOPS[i][2]
		if str(SHOPS[i][0]) != "":
			var trim := Color(str(SHOPS[i][1]))
			g.panel(x + 0.26, x + w - 0.26, 2.04, 2.71, -8.80, trim, 0.62)
			g.panel(x + 0.4, x + w - 1.7, ROAD + 0.6, 1.8, -8.98, Color(0.86, 0.52, 0.24) if i % 2 else Color(0.80, 0.60, 0.36), 0.62)
			g.soft(Vector3(x + w * 0.5 - 0.6, 1.2, -8.6), 2.2, Color(1.0, 0.62, 0.30), 0.20)
		x += w
	var warm := [Color(1.0, 0.66, 0.30), Color(1.0, 0.80, 0.52), Color(0.95, 0.42, 0.30), Color(1.0, 0.72, 0.36), Color(0.40, 0.78, 0.74)]
	for i in 26:
		var z := -7.6 if i % 3 == 0 else -26.0
		var r := _rng.randf_range(0.16, 0.34) * (1.0 if z > -10.0 else 2.6)
		g.disc(Vector3((i + _rng.randf()) * BLOCK / 26.0, _rng.randf_range(0.7, 2.9) if z > -10.0 else _rng.randf_range(1.0, 6.0), z), r, warm[i % 5], 0.34)
	return g.mesh()


## 一段桥：过海河。钢桁架一格一格从窗外闪过去，底下是水，对岸是半座城，那个大转轮就在河上
func _bridge() -> void:
	var steel := Color("#5b7f86")
	b(0.0, BLOCK, ROAD - 0.35, ROAD + 0.1, -5.3, -4.2, Color("#9a948a"))
	b(0.0, BLOCK, ROAD - 0.95, ROAD - 0.3, -5.5, -5.2, steel.darkened(0.25))
	# 栏杆：细，不挡水
	b(0.0, BLOCK, ROAD + 1.0, ROAD + 1.07, -5.2, -5.12, steel)
	for i in 48:
		b(i + 0.0, i + 0.045, ROAD + 0.1, ROAD + 1.0, -5.18, -5.14, steel)
	# 桁架：一道大拱，竖杆密、斜杆交叉
	for i in 7:
		var x := i * 8.0
		b(x - 0.13, x + 0.13, ROAD, 5.2, -5.62, -5.36, steel)
		if i < 6:
			rod([Vector3(x, ROAD + 0.4, -5.5), Vector3(x + 4.0, 5.0, -5.5), Vector3(x + 8.0, ROAD + 0.4, -5.5)], 0.07, steel, 6)
	for x: float in [12.0, 28.0, 44.0]:
		_road_lamp(x)
	# 对岸：河堤、树、一层层的楼
	b(0.0, BLOCK, WATER_Y - 0.5, WATER_Y + 0.9, BANK_Z - 3.0, BANK_Z, Color("#b9ad98"))
	b(0.0, BLOCK, WATER_Y + 0.9, WATER_Y + 1.05, BANK_Z - 3.0, BANK_Z + 0.1, Color("#d8ccb4"))
	for i in 24:
		ell(Vector3(1.0 + i * 2.0, WATER_Y + 1.7 + 0.25 * (i % 3), BANK_Z - 1.4), Vector3(1.25, 0.95, 0.8), [Color("#6b7d55"), Color("#8a8a50"), Color("#5c7258")][i % 3], 9, 6)
	for i in 13:
		var x := 0.3 + i * 3.7
		var h := [3.6, 5.4, 4.4, 8.2, 5.0, 2.2, 1.7, 2.6, 2.0, 7.6, 4.2, 9.0, 4.6][i] as float   # 大转轮背后矮下去，露出天
		b(x, x + 3.0, WATER_Y, h, BANK_Z - 9.0, BANK_Z - 5.0, [Color("#d9a27c"), Color("#e8d3a8"), Color("#b98a80"), Color("#e2b98c")][i % 4])
		b(x - 0.1, x + 3.1, h, h + 0.3, BANK_Z - 9.0, BANK_Z - 4.9, [Color("#8c4a42"), Color("#5f7f86")][i % 2])
		for j in 3:
			for k in int((h - 0.4) / 1.15):
				bx("glass_far", x + 0.3 + j * 0.9, x + 0.85 + j * 0.9, 0.5 + k * 1.15, 1.2 + k * 1.15, BANK_Z - 5.0, BANK_Z - 4.95, Color(_rng.randf(), _rng.randf(), _rng.randf()))
	# 河上的大转轮：架在桥上，人字腿跨着河
	var c := Vector3(26.0, 3.9, BANK_Z + 4.0)
	var rim := Color("#f4ede0")
	for r: float in [3.7, 3.4]:
		var ring: Array = []
		for k in 41:
			ring.append(c + Vector3(cos(TAU * k / 40.0), sin(TAU * k / 40.0), 0.0) * r)
		rod(ring, 0.06, rim, 5)
	for k in 16:
		var d := Vector3(cos(TAU * k / 16.0), sin(TAU * k / 16.0), 0.0)
		rod([c, c + d * 3.5], 0.025, rim, 4)
		ell(c + d * 3.95, Vector3(0.24, 0.2, 0.2), Color("#d9dfe0"), 8, 5)
	for sx: float in [-1.0, 1.0]:
		rod([c, Vector3(c.x + sx * 2.6, WATER_Y, c.z)], 0.13, rim, 6)
	b(c.x - 7.0, c.x + 7.0, WATER_Y + 1.1, WATER_Y + 1.5, c.z - 0.6, c.z + 0.6, Color("#cfc4ae"))
	for sx: float in [-6.4, -3.2, 3.2, 6.4]:
		b(c.x + sx - 0.25, c.x + sx + 0.25, WATER_Y - 0.4, WATER_Y + 1.1, c.z - 0.5, c.z + 0.5, Color("#b9ad98"))


## 河上的灯：大转轮一圈青光、对岸一溜堤灯，都拖长了落在水里
func _river_lights() -> MeshInstance3D:
	var g := Glow.new()
	for i in 3:
		g.soft(Vector3(12.75 + i * 16.0, ROAD + 4.3, -4.3), 1.5, Color(1.0, 0.72, 0.36), 0.75)
	var c := Vector3(26.0, 3.9, BANK_Z + 4.3)
	for k in 32:
		var d := Vector3(cos(TAU * k / 32.0), sin(TAU * k / 32.0), 0.0)
		g.soft(c + d * 3.6, 0.62, Color(0.30, 0.86, 0.90), 0.9)
	g.soft(c, 6.4, Color(0.16, 0.42, 0.50), 0.7)
	g.beam(Vector3(c.x, WATER_Y + 1.0, BANK_Z + 5.0), 2.6, 2.4, 3.4, Color(0.24, 0.72, 0.78), 0.8)
	for i in 24:
		var x := 1.0 + i * 2.0
		var col: Color = [Color(1.0, 0.70, 0.34), Color(1.0, 0.82, 0.54), Color(1.0, 0.55, 0.32)][i % 3]
		g.soft(Vector3(x, WATER_Y + 1.5, BANK_Z + 0.4), 0.7, col, 0.9)
		g.beam(Vector3(x, WATER_Y + 0.5, BANK_Z + 5.0), 0.22, 2.2 + 0.7 * (i % 3), 0.34, col, 0.7)
	return g.mesh()


func _street_tree(at: Vector3, s: float) -> void:
	pole(at, 0.13 * s, 3.0 * s, WOOD, 0.09 * s, 7)
	b(at.x - 0.15, at.x + 0.15, at.y, at.y + 0.9, at.z - 0.15, at.z + 0.15, Color("#efece2"))
	for i in 3:
		rod([at + Vector3(0, 2.6 * s, 0), at + Vector3((i - 1) * 0.5 * s, 3.4 * s, 0.1), at + Vector3((i - 1) * 0.95 * s, 4.1 * s, 0.0)], 0.045 * s, WOOD, 5)


## 树冠单放一层：春夏绿、秋天黄、冬天光着
func _crowns(cols: Array) -> void:
	for t in 6:
		if t == 3:
			continue
		var at := Vector3(3.6 + t * 8.0, ROAD + 0.1, -5.4)
		var s := 0.9 + 0.12 * (t % 3)
		for i in 7:
			var a := i * 0.9 + t
			ell(at + Vector3(cos(a) * 0.95 * s, (3.3 + 0.42 * (i % 3)) * s, sin(a) * 0.6 * s), Vector3(0.85, 0.66, 0.8) * s, cols[i % 3] as Color, 9, 6)


## 站牌和等车的人
func _stop() -> void:
	_halt = Node3D.new()
	_halt.name = "halt"
	add_child(_halt)
	_begin()
	var y := ROAD + 0.12
	for x in [7.6, 12.6]:
		pole(Vector3(x, y, -5.0), 0.06, 3.3, GREENV, 0.06, 8)
	b(7.2, 13.0, y + 3.3, y + 3.45, -5.7, -4.4, GREENV)
	b(8.0, 12.2, y + 0.9, y + 2.7, -5.6, -5.5, CREAMB)
	b(8.1, 12.1, y + 1.0, y + 2.6, -5.5, -5.48, Color("#c9503f"))
	for i in 3:
		ell(Vector3(9.0 + i * 1.1, y + 1.8, -5.47), Vector3(0.42, 0.42, 0.01), Color("#f0cf86") if i % 2 else CREAMB, 16, 8, "flat")
	pole(Vector3(6.4, y, -4.7), 0.05, 3.2, IRON, 0.05, 8)
	b(6.0, 6.8, y + 2.0, y + 3.1, -4.74, -4.66, CREAMB)
	b(6.0, 6.8, y + 2.78, y + 3.1, -4.65, -4.63, REDB)
	b(8.4, 11.8, y + 0.42, y + 0.5, -5.3, -4.95, WOOD_L)
	for e in [[4.9, -4.9, "#9b4a44", "#4d443c", false, 2.0], [5.5, -5.0, "#5f7484", "#3a3f4c", false, 2.15], [14.0, -4.9, "#c8a24e", "#45536a", false, 1.4], [14.55, -4.95, "#7a6a8c", "#7a6a8c", true, 2.0], [15.2, -5.1, "#54705f", "#3a3f4c", false, 2.1]]:
		bystander(Vector3(e[0], y, e[1]), e[5], Color(str(e[2])), Color(str(e[3])), Color("#2c2629"), e[4])
	_commit(_halt, false)
	_label_in(_halt, "8 路", Vector3(6.4, y + 2.94, -4.61), 0.0062, CREAMB)
	_label_in(_halt, "下\n一\n站", Vector3(6.4, y + 2.38, -4.65), 0.0044, REDB)


func _label_in(root: Node3D, t: String, at: Vector3, px: float, col: Color) -> void:
	var l := _label(t, at, px, col)
	l.get_parent().remove_child(l)
	root.add_child(l)


## 一趟走到第几秒 → 开出去多少米（头 T_STOP 秒停着）
static func ride_at(t: float) -> float:
	var u := fposmod(t, T_STOP + T_UP + T_RUN + T_DOWN) - T_STOP
	if u <= 0.0:
		return 0.0
	if u < T_UP:
		return 0.5 * V * u * u / T_UP
	u -= T_UP
	if u < T_RUN:
		return V * (T_UP * 0.5 + u)
	u = T_DOWN - (u - T_RUN)
	return LEG - 0.5 * V * u * u / T_DOWN


## 路边扫进来的灯不让着主灯
func lamp_share(at: Vector3) -> float:
	return 1.0 if at.z > 2.0 or absf(at.x - 10.05) < 0.1 else super.lamp_share(at)


func _roll(delta: float) -> void:
	_bt = fposmod(_bt + delta, T_STOP + T_UP + T_RUN + T_DOWN)
	var d := ride_at(_bt)
	_city.position.x = d
	_halt.position.x = d if d < LEG * 0.5 else d - LEG
	_halt.visible = absf(_halt.position.x) < 34.0
	for e: Array in _sweep:   # 每 16 米一盏，跟着街往后走
		var l: Array = lamps[int(e[0])]
		var x := fposmod(d + float(e[1]), 32.0) - 6.0
		(l[0] as Node3D).position.x = x
	# 停稳了开门，走之前关上
	var open := smoothstep(0.4, 1.3, _bt) * (1.0 - smoothstep(T_STOP - 1.4, T_STOP - 0.5, _bt)) if _bt < T_STOP else 0.0
	for e in _leaves:
		(e[0] as Node3D).rotation.y = -float(e[1]) * 1.42 * open


## 车里的光自己定（stage3d 最后叫它）：暗面往暖里偏，奶油漆的车帮才不发灰。
## 夜里只留两盏顶灯和路边扫进来的灯
func air(st: Node) -> void:
	var night: float = st.night
	var shade: Color = st.env.ambient_light_color
	var full: Color = shade + st.sun.light_color
	var deep := shade.lerp(Color(0.70, 0.58, 0.50), 0.55 * (1.0 - night))   # 白天的暗面偏暖
	st.env.ambient_light_color = deep
	st.sun.light_color = Color(maxf(full.r - deep.r, 0.0), maxf(full.g - deep.g, 0.0), maxf(full.b - deep.b, 0.0))
	if _water != null:
		_water.set_shader_parameter("sky_hor", st.sky.get_shader_parameter("horizon"))
		_water.set_shader_parameter("sky_top", st.sky.get_shader_parameter("mid"))
		_water.set_shader_parameter("sun_dir", st.sky.get_shader_parameter("sun_dir"))


func tick(delta: float, cam_x: float) -> void:
	super.tick(delta, cam_x)
	_clear_view(delta, cam_x)
	if _city != null and not parked:
		_roll(delta)


func set_look(p_look: String) -> void:
	super.set_look(p_look)
	if _labels.has("fare"):
		(_labels.fare as Label3D).text = {"childhood": "票价 五角", "teen": "票价 五角", "middle": "票价 两元", "old": "上车刷卡"}.get(p_look, "票价 一元")


## 夜里：售票台和后门各一盏暖的是主灯，圆盘上头一盏小的接着，车头车尾压暗；路灯一盏一盏扫过去
func _lights() -> void:
	_add_lamp(Vector3(7.0, 3.1, 0.35), Color(1.0, 0.80, 0.50), 5.4, 2.0)
	_add_lamp(Vector3(12.3, 3.1, 0.35), Color(1.0, 0.80, 0.50), 5.4, 2.0)
	# 两盏当中是折棚，照不到，人站在圆盘上半张画面全黑：圆盘上头再挂一盏小的，暗一档
	_add_lamp(Vector3(10.05, 2.9, 0.3), Color(0.86, 0.66, 0.42), 4.6, 1.5)
	_add_lamp(Vector3(1.3, 1.5, -1.2), Color(0.20, 0.42, 0.40), 2.6, 1.2)
	_add_lamp(Vector3(17.4, 2.8, 0.2), Color(0.46, 0.36, 0.30), 4.6, 1.6)
	for i in 2:
		_sweep.append([lamps.size(), i * 16.0])
		_add_lamp(Vector3(0.0, 2.5, 2.4), Color(1.0, 0.60, 0.28), 4.4, 2.2)
		(lamps[-1][0] as OmniLight3D).light_cull_mask = ~NEAR_LAYER
	(_mat("glass_far") as ShaderMaterial).set_shader_parameter("lit_chance", 0.62)


