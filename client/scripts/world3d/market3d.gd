extends "res://scripts/world3d/set3d.gd"
## 早市（content/maps/market.yaml，宽 32 米）的实时 3D。天刚亮的一条棚子街，从左到右：
## 胡同口（砖门洞、豆浆摊：一口大锅、折叠桌、摞着的碗）、菜摊（帆布棚一个挨一个、案子上码成堆的菜、竹筐、杆秤）、
## 批发的棚子（铁皮顶、倒进来的卡车、纸箱码到棚顶；中年起多一辆叉车）、收废品的（纸壳和瓶子的山、一杆大秤；老了换电子秤，老秤靠墙）。
## 一根电线挂一串灯泡从胡同口拉到批发棚子，天亮了也没人关（早上也亮着一点）。后头是一溜平房，再后头是楼。
## 冬天菜摊上码的是大白菜（set_season 换一批）。地是湿的，菜叶子。
## 坐标同 street3d：X = 2D 的 x / 100，地面 Y = 0，人走的线 Z = 0，棚子在后头（Z < 0），镜头在前头。

const BZ := -0.35     ## 棚子前沿（人走的线后头一点，人不钻棚子）
const HZ := -4.2      ## 后头那溜平房的前脸

var _warm: Node3D                   ## 春夏秋：西红柿黄瓜茄子土豆
var _cabbage: Node3D                ## 冬天：一垛垛大白菜
var _season := "autumn"
var _t := 0.0
var _season_nodes: Dictionary = {}
var _steam: Array = []              ## [MeshInstance3D, base_pos, phase, rise_h, scale_k]
var _hangers: Array = []            ## [Node3D, phase, amp]
var _brazier_mat: StandardMaterial3D


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 20261202
	look = p_look
	extra_mats = {
		# 帆布棚：本色白，顶点色染成蓝、绿、橙（各家的棚子颜色不一样）
		"tarp": [0, "#e8e2d4", "#000000", Vector2.ONE, 0.95, 0.4, 0.35, 0.12, 0.0],
		"cardboard": [0, "#b08a5c", "#000000", Vector2.ONE, 0.95, 0.3, 0.35, 0.15, 0.0],
		"crate": [0, "#ffffff", "#000000", Vector2.ONE, 0.6, 0.2, 0.2, 0.0, 0.0],
		"wet": [6, "#6d6a64", "#000000", Vector2(2.0, 2.0), 0.35, 0.6, 0.5, 0.18, 0.0],
		"produce": [0, "#ffffff", "#000000", Vector2.ONE, 0.55, 0.0, 0.0, 0.0, 0.0],
		"bottle": [0, "#ffffff", "#000000", Vector2.ONE, 0.15, 0.0, 0.0, 0.0, 0.2],
		"truck": [0, "#3f6e8c", "#000000", Vector2.ONE, 0.5, 0.2, 0.45, 0.05, 0.3],
		"fork": [0, "#d9a531", "#000000", Vector2.ONE, 0.5, 0.2, 0.45, 0.0, 0.3],
	}
	_begin()
	_ground()
	_houses()
	_mouth(0.0, 5.6)
	_veg_row(5.6, 15.0)
	_wholesale(15.0, 23.0)
	_scrap(23.0, 32.0)
	_bulbs()
	_background()
	_props()
	_commit(self)
	_produce_sets()
	_scale_eras()
	_forklift()
	_dynamic_parts()
	set_look(look)
	set_season(season)


# ======================================================================
# 地面：碎水泥地、湿的一块块、排水沟、菜叶子；前头一道马路牙子
# ======================================================================

## Blender 做的街上小件（set3d.prop）
func _props() -> void:
	prop("scooter", Vector3(1.4, 0, -0.9))
	prop("crates", Vector3(4.9, 0, -0.7))
	prop("cat_sit", Vector3(9.9, 0, -0.25), 0.3)
	prop("trike", Vector3(15.4, 0, -0.8))
	prop("boxes", Vector3(20.6, 0, -1.0))
	prop("bicycle", Vector3(24.2, 0, -0.9))
	prop("fridge_old", Vector3(28.6, 0, -1.6), -0.2)
	prop("tv_old", Vector3(27.6, 0, -1.3), 0.2)
	prop("washer", Vector3(29.4, 0, -1.5), 0.25)
	# 会动的小东西（critters3d.gd）
	sparrows(Vector3(13.2, 0.0, 0.55), 5, 1.0)
	sparrows(Vector3(26.4, 0.0, 0.5), 4)


func _ground() -> void:
	bx("concrete", -14.0, 46.0, -0.25, 0.0, -40.0, 1.6)
	bx("curb", -14.0, 46.0, -0.2, 0.02, 1.6, 1.85)
	bx("asphalt", -14.0, 46.0, -0.4, -0.16, 1.85, 30.0)
	# 湿的地：一摊一摊（比地高一点点，亮面）
	for i in 26:
		var x := _rng.randf_range(-2.0, 33.0)
		var w := _rng.randf_range(0.6, 2.2)
		var z := _rng.randf_range(-2.4, 1.4)
		bx("wet", x, x + w, 0.0, 0.004, z, z + _rng.randf_range(0.3, 0.9))
	# 排水沟：棚子前沿底下一道铁箅子
	bx("iron", -2.0, 34.0, -0.02, 0.006, BZ + 0.05, BZ + 0.22)
	# 菜叶子：绿的、黄的小片
	for i in 90:
		var x := _rng.randf_range(4.5, 24.0)
		var z := _rng.randf_range(-0.6, 1.3)
		var c: Color = [Color("#6f9a4a"), Color("#a7b85c"), Color("#c9b35a"), Color("#557d3c")][_rng.randi() % 4]
		bc("produce", Vector3(x, 0.006, z), Vector3(_rng.randf_range(0.05, 0.12), 0.006, _rng.randf_range(0.03, 0.07)), _rng.randf() * TAU, 0.0, c)


## 后头一溜平房：红砖墙、灰瓦坡顶、木门、小窗；有的门口堆着蜂窝煤
func _houses() -> void:
	var x := -6.0
	while x < 38.0:
		var w := _rng.randf_range(3.2, 5.0)
		# 胡同口门洞后头让出一条胡同（回楼下的路），不贴着砖墙
		if x < 1.9 and x + w > -0.9:
			if -0.95 - x >= 1.6:
				w = -0.95 - x
			else:
				x = 1.95
				continue
		var h := _rng.randf_range(2.7, 3.1)
		bx("brick" if _rng.randf() < 0.7 else "brick_grey", x, x + w, 0.0, h, HZ - 4.5, HZ)
		# 坡顶（瓦）：前坡朝镜头
		Kit.box_into(_tool("tiles"), Vector3(w + 0.2, 0.08, 2.9), Transform3D(Basis(Vector3.RIGHT, deg_to_rad(28.0)), Vector3(x + w / 2.0, h + 0.62, HZ - 1.15)))
		Kit.box_into(_tool("tiles"), Vector3(w + 0.2, 0.08, 2.9), Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-28.0)), Vector3(x + w / 2.0, h + 0.62, HZ - 3.4)))
		bx("concrete", x - 0.1, x + w + 0.1, h + 1.25, h + 1.36, HZ - 2.35, HZ - 2.15)
		var dx := x + _rng.randf_range(0.5, w - 1.5)
		bx("wood_red" if _rng.randf() < 0.5 else "wood_green", dx, dx + 0.9, 0.0, 2.05, HZ - 0.06, HZ + 0.02)
		window(dx + 1.2 if dx + 2.1 < x + w else dx - 1.1, 1.05, 0.8, 0.9, HZ)
		x += w + 0.05


# ======================================================================
# 胡同口：砖门洞、豆浆摊
# ======================================================================

func _mouth(x0: float, x1: float) -> void:
	# 门洞：两边砖垛、上头一道砖过梁（回楼下的路从这儿出去）
	for gx in [x0 - 0.9, x0 + 1.4]:
		bx("brick_dark", gx, gx + 0.5, 0.0, 3.0, HZ + 0.2, HZ + 0.8)
	bx("brick_dark", x0 - 0.9, x0 + 1.9, 3.0, 3.5, HZ + 0.2, HZ + 0.8)
	bx("concrete", x0 - 0.4, x0 + 1.4, -0.01, 0.003, HZ - 3.0, HZ + 0.2)
	# 豆浆摊：蓝棚子、一口大锅坐在煤炉子上、案子上摞着碗；两张折叠桌、小板凳
	_canopy(x0 + 1.9, x1 - 0.2, Color("#5f8fb8"))
	var px := x0 + 2.4
	cyl("metal", Vector3(px, 0.0, -1.7), 0.32, 0.3, 0.62, 14)
	cyl("chrome", Vector3(px, 0.62, -1.7), 0.42, 0.36, 0.42, 18)
	cyl("water", Vector3(px, 1.02, -1.7), 0.38, 0.38, 0.015, 18, Color(1.6, 1.5, 1.3))
	bx("wood_light", px + 0.6, px + 2.2, 0.0, 0.8, -2.1, -1.4)
	for i in 4:
		for k in 6:
			cyl("metal_white", Vector3(px + 0.85 + i * 0.36, 0.8 + k * 0.045, -1.75), 0.08, 0.06, 0.04, 10)
	_folding_table(Vector3(x0 + 3.3, 0.0, -1.0), true)
	_folding_table(Vector3(x1 - 0.9, 0.0, -1.3), false)
	# 招牌：硬纸板上写的「豆浆 油条」，挂在棚子前沿
	bx("paper", x0 + 2.6, x0 + 4.2, 1.92, 2.2, BZ - 0.02, BZ)
	_label("豆浆  油条", Vector3(x0 + 3.4, 2.06, BZ + 0.005), 0.0048, Color("#b53a30"))
	_add_lamp(Vector3(x0 + 3.4, 2.1, -1.2), Color(1.0, 0.8, 0.55), 5.0, 1.3, 0.25)


## 一架帆布棚：四根杆、斜着的顶（后高前低）、前沿垂下一溜边
func _canopy(x0: float, x1: float, tint: Color) -> void:
	for px in [x0 + 0.05, x1 - 0.05]:
		for pz in [BZ - 0.05, -2.9]:
			cyl("metal", Vector3(px, 0.0, pz), 0.025, 0.025, 2.35 if pz > -1.0 else 2.6, 5)
	# 棚子底下不积雪、不淋湿（案子、地面）
	_dry(Vector3(x0, -0.05, -2.9), Vector3(x1, 2.3, BZ - 0.08))
	var mid := Vector3((x0 + x1) / 2.0, 2.48, (BZ - 2.9) / 2.0)
	Kit.box_into(_tool("tarp"), Vector3(x1 - x0 + 0.1, 0.03, 2.7), Transform3D(Basis(Vector3.RIGHT, deg_to_rad(5.5)), mid), tint)
	bx("tarp", x0 - 0.05, x1 + 0.05, 2.08, 2.36, BZ - 0.06, BZ - 0.03, tint.darkened(0.08))


# ======================================================================
# 菜摊：一家挨一家的棚子、案子、竹筐；看摊那家（veg_stall，9 米）挂一杆秤
# ======================================================================

func _veg_row(x0: float, x1: float) -> void:
	var tints := [Color("#3f7f5f"), Color("#d18a3a"), Color("#5f8fb8"), Color("#c9c2b0"), Color("#9a4a3a")]
	var x := x0 + 0.1
	var i := 0
	while x < x1 - 1.0:
		var w := minf(2.3, x1 - x - 0.1)
		_canopy(x, x + w, tints[i % tints.size()])
		# 案子：两条木凳架一块板
		bx("wood_light", x + 0.2, x + w - 0.2, 0.68, 0.74, -1.75, -0.85)
		for lx in [x + 0.35, x + w - 0.45]:
			bx("wood", lx, lx + 0.1, 0.0, 0.68, -1.65, -0.95)
		# 竹筐：案子前头地上一两个
		for k in 2:
			if _rng.randf() < 0.75:
				cyl("bamboo", Vector3(x + 0.5 + k * (w - 1.0), 0.0, -0.62), 0.2, 0.24, 0.3, 12)
		x += w + 0.05
		i += 1
	# 看摊那家：一杆秤挂在棚子前沿横杆上、秤砣
	var sx := 9.6
	tube("wood", PackedVector3Array([Vector3(sx - 0.45, 1.55, BZ - 0.25), Vector3(sx + 0.45, 1.6, BZ - 0.25)]), 0.012, 5)
	tube("metal", PackedVector3Array([Vector3(sx - 0.2, 2.3, BZ - 0.25), Vector3(sx - 0.2, 1.6, BZ - 0.25)]), 0.004, 3)
	bx("metal", sx + 0.25, sx + 0.33, 1.46, 1.56, BZ - 0.29, BZ - 0.21)
	cyl("metal", Vector3(sx - 0.38, 1.3, BZ - 0.25), 0.14, 0.14, 0.02, 12)
	# 一辆平板三轮停在菜摊尽头，车斗里码着筐
	_tricycle(Vector3(13.4, 0.0, -2.2), [Color("#c9473c"), Color("#3f6b9a")], "crate")


## 平板三轮：前头一个轮子、车把、车座，后头平板车斗、两个轮子；斗里码几个筐（或纸壳）
func _tricycle(at: Vector3, cols: Array, load_key: String) -> void:
	var r := 0.3
	_ring_b("rubber", at + Vector3(-0.9, r, 0.0), r, 0.025, Basis())
	_ring_b("rubber", at + Vector3(0.5, r, -0.45), r, 0.025, Basis())
	_ring_b("rubber", at + Vector3(0.5, r, 0.45), r, 0.025, Basis())
	tube("metal", PackedVector3Array([at + Vector3(-0.9, r, 0), at + Vector3(-0.75, 0.95, 0), at + Vector3(-0.2, 0.75, 0), at + Vector3(0.0, 0.55, 0)]), 0.022, 5)
	tube("metal", PackedVector3Array([at + Vector3(-0.8, 1.05, -0.28), at + Vector3(-0.78, 1.0, 0), at + Vector3(-0.8, 1.05, 0.28)]), 0.015, 5)
	bx("rubber", at.x - 0.45, at.x - 0.2, 0.88, 0.94, at.z - 0.09, at.z + 0.09)
	bx("wood", at.x - 0.05, at.x + 1.05, 0.55, 0.6, at.z - 0.55, at.z + 0.55)
	for k in cols.size():
		var c: Color = cols[k]
		var cx := at.x + 0.25 + k * 0.5
		bx(load_key, cx - 0.22, cx + 0.22, 0.6, 0.92, at.z - 0.3, at.z + 0.3, c)


## 摊上的货：春夏秋一批、冬天一批（白菜）；set_season 换
func _produce_sets() -> void:
	_warm = Node3D.new()
	add_child(_warm)
	_begin()
	var veg := [
		[Color("#c8392f"), Color("#a92e27")],   # 西红柿
		[Color("#4f7a33"), Color("#3c6328")],   # 黄瓜
		[Color("#5a3a66"), Color("#43294f")],   # 茄子
		[Color("#b08a52"), Color("#9a7746")],   # 土豆
		[Color("#d9a531"), Color("#c48f28")],   # 玉米、柿子椒
	]
	var x := 5.8
	while x < 14.6:
		for side in 2:
			var v: Array = veg[_rng.randi() % veg.size()]
			var cx := x + 0.55 + side * 0.95
			# 码成一堆：中间高、四边低
			for k in 40:
				var p := Vector3(cx + _rng.randf_range(-0.38, 0.38), 0.77, _rng.randf_range(-1.6, -0.95))
				var s := _rng.randf_range(0.06, 0.1)
				var mound := (1.0 - absf(p.x - cx) / 0.42) * (1.0 - absf(p.z + 1.27) / 0.36)
				p.y += _rng.randf_range(0.3, 1.0) * 0.2 * maxf(mound, 0.0)
				bc("produce", p, Vector3(s, s * 0.85, s * (2.2 if v == veg[1] or v == veg[2] else 1.0)), _rng.randf() * TAU, 0.0, v[_rng.randi() % 2])
		x += 2.35
	_commit(_warm)
	_cabbage = Node3D.new()
	add_child(_cabbage)
	_begin()
	# 冬储大白菜：案子上码一层，案子前头地上码成垛（一棵棵横着，绿梢朝外）
	x = 5.8
	while x < 14.6:
		for k in 8:
			var p := Vector3(x + 0.4 + k * 0.2, 0.86, -1.3 + _rng.randf_range(-0.2, 0.2))
			bc("produce", p, Vector3(0.18, 0.2, 0.42), 0.0, 0.0, Color("#e9ecd2"))
			bc("produce", p + Vector3(0, 0.02, 0.24), Vector3(0.17, 0.19, 0.08), 0.0, 0.0, Color("#86a85c"))
		x += 2.35
	for st in [[6.2, 6], [14.0, 4]]:  # 让开看摊的（9 米）、卖菜的（11.2 米）、转转的（13 米）
		var sx: float = st[0]
		for row in int(st[1]):
			for k in int(st[1]) - row:
				var p := Vector3(sx + k * 0.22 + row * 0.11, 0.1 + row * 0.19, -0.5)
				bc("produce", p, Vector3(0.18, 0.18, 0.4), 0.0, 0.0, Color("#e4e8cc"))
				bc("produce", p + Vector3(0, 0.0, 0.22), Vector3(0.17, 0.17, 0.06), 0.0, 0.0, Color("#7e9f55"))
	_commit(_cabbage)


# ======================================================================
# 批发的棚子：铁管架子、铁皮顶、倒进来的卡车、纸箱码到棚顶；门口一溜塑料筐
# ======================================================================

func _wholesale(x0: float, x1: float) -> void:
	var top := 4.0
	for px in [x0 + 0.2, x1 - 0.2]:  # 中间不立柱子：卸货的人（haul_dock 19 米）就站在那儿
		for pz in [BZ - 0.1, -7.5]:
			cyl("metal", Vector3(px, 0.0, pz), 0.06, 0.06, top + (0.0 if pz > -1.0 else 0.6), 8)
	# 棚顶不投影：不然整个棚子底下是一块黑
	Kit.box_into(_tool(ns("iron")), Vector3(x1 - x0 + 0.6, 0.05, 7.8), Transform3D(Basis(Vector3.RIGHT, deg_to_rad(4.5)), Vector3((x0 + x1) / 2.0, top + 0.3, -3.8)))
	bx("metal", x0 - 0.3, x1 + 0.3, top - 0.12, top, BZ - 0.16, BZ - 0.04)
	# 横梁上挂的牌子
	bx("sign_red", (x0 + x1) / 2.0 - 1.1, (x0 + x1) / 2.0 + 1.1, top - 0.62, top - 0.15, BZ - 0.12, BZ - 0.08)
	_label("蔬 菜 批 发", Vector3((x0 + x1) / 2.0, top - 0.385, BZ - 0.075), 0.0075, Color("#f3d98a"))
	bx("concrete", x0, x1, -0.01, 0.01, -7.6, BZ)
	open_dry.append(_dry_lo.size())  # 敞着前脸：2D 的雪片也别画进棚子底下
	_dry(Vector3(x0, -0.05, -7.6), Vector3(x1, top - 0.2, BZ - 0.2))
	# 卡车：倒着进来，车厢门开着，车头在后头
	var tx := x0 + 4.2
	bx("truck", tx - 1.2, tx - 1.14, 0.75, 3.1, -6.6, -2.4)
	bx("truck", tx + 1.14, tx + 1.2, 0.75, 3.1, -6.6, -2.4)
	bx("truck", tx - 1.2, tx + 1.2, 3.04, 3.1, -6.6, -2.4)
	bx("wood", tx - 1.14, tx + 1.14, 0.75, 0.8, -6.6, -2.4)
	bx("metal", tx - 1.14, tx + 1.14, 0.8, 3.04, -3.7, -3.66)
	# 两扇厢门往外敞着，门上两根锁杆
	for sd in [-1.0, 1.0]:
		var dx: float = tx + sd * 1.72
		bx("truck", dx - 0.52, dx + 0.52, 0.78, 3.06, -2.42, -2.37)
		for rod in [-0.2, 0.2]:
			bx("chrome", dx + rod - 0.018, dx + rod + 0.018, 0.82, 3.02, -2.37, -2.34)
	bx("metal", tx - 1.15, tx + 1.15, 0.45, 0.75, -6.6, -2.4)
	bx("truck", tx - 1.1, tx + 1.1, 0.75, 2.6, -8.7, -6.7)
	bx("glass", tx - 1.0, tx + 1.0, 1.75, 2.45, -6.72, -6.68)
	for wz in [-3.0, -5.8, -7.9]:
		for wx in [tx - 1.15, tx + 1.15]:
			_ring_b("rubber", Vector3(wx, 0.45, wz), 0.42, 0.13, Basis(Vector3.UP, PI / 2.0))
	# 车厢里码的箱子（门开着看得见）
	for kx in 4:
		for ky in [4, 3, 4, 2][kx]:
			_carton(tx - 1.05 + kx * 0.52, tx - 0.57 + kx * 0.52, 0.8 + ky * 0.52, 1.28 + ky * 0.52, -3.2, -2.7, Color(1.0, 1.0, 1.0).darkened(_rng.randf() * 0.15))
	# 棚子两头纸箱码到顶、一溜塑料筐
	for side in [[x0 + 0.4, x0 + 2.4], [x1 - 2.4, x1 - 0.4]]:
		var a: float = side[0]
		var cx := a
		while cx < float(side[1]) - 0.3:
			var hh := _rng.randi_range(4, 7)
			for ky in hh:
				_carton(cx, cx + 0.5, ky * 0.45, ky * 0.45 + 0.43, -3.4, -2.2, Color.WHITE.darkened(_rng.randf() * 0.18))
			cx += 0.52
	var crx := x0 + 0.6
	while crx < x1 - 0.6:
		if absf(crx - 19.0) > 1.0 and absf(crx + 0.27 - 21.4) > 1.0:  # 让开卸货的人、叉车
			var c: Color = [Color("#c9473c"), Color("#3f6b9a"), Color("#3f8a5a")][_rng.randi() % 3]
			for ky in _rng.randi_range(1, 3):
				bx("crate", crx, crx + 0.55, ky * 0.3, ky * 0.3 + 0.28, -1.35, -0.85, c)
		crx += 0.6
	# 推车：卸货用的两轮小车
	tube("metal", PackedVector3Array([Vector3(x1 - 3.2, 0.12, -1.6), Vector3(x1 - 3.3, 1.2, -1.75)]), 0.02, 5)
	tube("metal", PackedVector3Array([Vector3(x1 - 2.8, 0.12, -1.6), Vector3(x1 - 2.9, 1.2, -1.75)]), 0.02, 5)
	bx("metal", x1 - 3.25, x1 - 2.75, 0.0, 0.04, -1.6, -1.35)
	_ring_b("rubber", Vector3(x1 - 3.25, 0.12, -1.65), 0.12, 0.03, Basis(Vector3.UP, PI / 2.0))
	_ring_b("rubber", Vector3(x1 - 2.75, 0.12, -1.65), 0.12, 0.03, Basis(Vector3.UP, PI / 2.0))
	_add_lamp(Vector3((x0 + x1) / 2.0, top - 0.4, -2.5), Color(0.95, 0.95, 1.0), 8.0, 1.6, 0.2)


## 一只纸箱：正面一道封箱胶带、一块印的字条
func _carton(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, col: Color) -> void:
	bx("cardboard", x0, x1, y0, y1, z0, z1, col)
	var cx := (x0 + x1) * 0.5
	bx("tarp", cx - 0.03, cx + 0.03, y0, y1, z1, z1 + 0.004, Color("#d9b978"))
	if _rng.randf() < 0.6:
		bx("tarp", x0 + 0.05, x0 + 0.17, y0 + 0.08, y0 + 0.2, z1 + 0.001, z1 + 0.005, [Color("#c9473c"), Color("#3f8a5a"), Color("#3f6b9a")][_rng.randi() % 3])


## 叉车：中年起有（批发棚子的老板：「现在卸货有叉车了」）
func _forklift() -> void:
	var n := Node3D.new()
	add_child(n)
	_begin()
	var fx := 21.4
	bx("fork", fx - 0.5, fx + 0.5, 0.3, 1.1, -2.05, -0.85)
	bx("metal", fx - 0.45, fx + 0.45, 1.1, 1.18, -1.95, -0.95)
	for px in [fx - 0.42, fx + 0.42]:
		bx("metal", px - 0.03, px + 0.03, 1.18, 2.1, -2, -1.9)
		bx("metal", px - 0.03, px + 0.03, 1.18, 2.1, -1, -0.9)
	bx("metal", fx - 0.45, fx + 0.45, 2.1, 2.16, -2, -0.9)
	bx("metal", fx - 0.4, fx + 0.4, 0.3, 1.9, -0.85, -0.77)
	for tx in [fx - 0.25, fx + 0.25]:
		bx("metal", tx - 0.05, tx + 0.05, 0.08, 0.12, -0.77, -0.3)
	for wz in [-1.75, -1.05]:
		for wx in [fx - 0.52, fx + 0.52]:
			_ring_b("rubber", Vector3(wx, 0.25, wz), 0.22, 0.08, Basis(Vector3.UP, PI / 2.0))
	_commit(n)
	_era_nodes.append([n, 3, 4])


# ======================================================================
# 收废品的：矮砖墙围的院子、纸壳山、瓶子堆、三轮；大秤按年代换
# ======================================================================

func _scrap(x0: float, x1: float) -> void:
	# 从左到右：墙上的字和底下捆好的旧报纸、纸壳山、大秤（28.6，_scale_eras）、瓶子堆；互相让开，不埋秤
	bx("brick", x0 + 0.2, x1, 0.0, 1.9, -3.4, -3.1)
	bx("concrete", x0 + 0.1, x1, 1.9, 2.0, -3.45, -3.05)
	bx("paint", x0 + 0.4, x0 + 2.6, 1.12, 1.78, -3.09, -3.08, Color("#efe9dc"))
	_label("收  废  品", Vector3(x0 + 1.5, 1.45, -3.075), 0.0075, Color("#b53a30"))
	# 绳子捆的旧报纸：墙根底下一溜
	for k in 4:
		bx("paper", x0 + 0.5 + k * 0.45, x0 + 0.9 + k * 0.45, 0.0, 0.3, -3.05, -2.6, Color("#d9d2c0"))
	# 纸壳山：压平的纸壳一摞摞歪着码，中间高
	var cx := x0 + 3.2
	for k in 30:
		var p := Vector3(cx + _rng.randf_range(-1.1, 1.1), 0.0, _rng.randf_range(-2.9, -1.7))
		var hh := _rng.randf_range(0.25, 1.35) * (1.0 - absf(p.x - cx) / 1.6)
		bc("cardboard", p + Vector3(0, maxf(hh, 0.08) / 2.0, 0), Vector3(_rng.randf_range(0.5, 0.8), maxf(hh, 0.08), _rng.randf_range(0.5, 0.7)), _rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.1, 0.1), Color.WHITE.darkened(_rng.randf() * 0.2))
	# 瓶子堆：绿的、棕的、白的
	var bxc := x1 - 1.1
	for k in 70:
		var p := Vector3(bxc + _rng.randf_range(-0.7, 0.7), 0.0, _rng.randf_range(-2.7, -1.8))
		var up := 0.25 * (1.0 - absf(p.x - bxc) / 0.8)
		p.y = maxf(up, 0.0) * _rng.randf()
		var c: Color = [Color("#3f7a4a"), Color("#7a4a2a"), Color("#d8e0dc")][_rng.randi() % 3]
		cyl("bottle", p, 0.035, 0.035, 0.24, 6, c)
	# 墙头伸出来一个灯泡
	tube("metal", PackedVector3Array([Vector3(x0 + 1.5, 1.95, -3.1), Vector3(x0 + 1.5, 2.15, -2.85), Vector3(x0 + 1.5, 2.06, -2.6)]), 0.012, 4)
	cyl("lamp", Vector3(x0 + 1.5, 1.94, -2.6), 0.035, 0.04, 0.12, 8)
	_add_lamp(Vector3(x0 + 1.5, 1.8, -2.3), Color(1.0, 0.8, 0.55), 6.0, 1.1, 0.2)


## 大秤：童年到中年是一杆吊在三脚架上的大杆秤、秤砣比人头大；老了换成电子台秤，老秤靠在墙上
func _scale_eras() -> void:
	var sx := 28.6
	var old := Node3D.new()
	add_child(old)
	_begin()
	for a in [Vector3(-0.8, 0, -0.5), Vector3(0.8, 0, -0.5), Vector3(0.0, 0, -2.0)]:
		tube("wood", PackedVector3Array([Vector3(sx, 2.4, -1.2) + Vector3(0, 0, 0), Vector3(sx, 0, -1.2) + a]), 0.04, 6)
	tube("metal", PackedVector3Array([Vector3(sx, 2.4, -1.2), Vector3(sx, 1.95, -1.2)]), 0.008, 4)
	tube("wood", PackedVector3Array([Vector3(sx - 0.6, 1.95, -1.2), Vector3(sx + 1.2, 2.02, -1.2)]), 0.025, 6)
	cyl("metal", Vector3(sx + 0.9, 1.62, -1.2), 0.11, 0.13, 0.26, 12)
	tube("metal", PackedVector3Array([Vector3(sx + 0.9, 1.88, -1.2), Vector3(sx + 0.9, 2.0, -1.2)]), 0.006, 3)
	tube("metal", PackedVector3Array([Vector3(sx - 0.5, 1.95, -1.2), Vector3(sx - 0.5, 1.2, -1.2)]), 0.006, 3)
	cyl("metal", Vector3(sx - 0.5, 1.15, -1.2), 0.3, 0.3, 0.03, 14)
	_commit(old)
	_era_nodes.append([old, 0, 3])
	var neo := Node3D.new()
	add_child(neo)
	_begin()
	# 电子台秤：一块铁板、立杆上一个亮着红数的小盒
	bx("metal_white", sx - 0.5, sx + 0.5, 0.0, 0.1, -1.6, -0.9)
	cyl("metal", Vector3(sx + 0.42, 0.1, -1.55), 0.02, 0.02, 0.9, 6)
	bx("sign_ink", sx + 0.27, sx + 0.57, 1.0, 1.2, -1.6, -1.48)
	bx("lantern", sx + 0.31, sx + 0.53, 1.06, 1.14, -1.48, -1.47)
	# 老秤靠墙：秤杆斜靠在院墙上、秤砣搁地上
	tube("wood", PackedVector3Array([Vector3(sx + 1.2, 0.0, -2.95), Vector3(sx + 1.6, 1.75, -3.05)]), 0.025, 6)
	cyl("metal", Vector3(sx + 1.0, 0.0, -2.8), 0.11, 0.13, 0.26, 12)
	_commit(neo)
	_era_nodes.append([neo, 4, 4])


# ======================================================================
# 一串灯泡：一根电线从胡同口拉到批发棚子，隔一段一个灯泡
# ======================================================================

func _bulbs() -> void:
	var y := 2.62
	var z := BZ + 0.08  # 挂在棚子帘子前头（不然灯泡全让帘子挡了）
	var pts: Array = [-0.5, 4.0, 8.4, 12.8, 15.2]
	for i in pts.size() - 1:
		var a := Vector3(pts[i], y, z)
		var b := Vector3(pts[i + 1], y, z)
		_wire(a, b, 0.22)
		var n := int((pts[i + 1] - pts[i]) / 1.1)
		for k in range(1, n):
			var t := float(k) / float(n)
			var p := a.lerp(b, t)
			p.y -= 0.22 * 4.0 * t * (1.0 - t)
			tube("metal", PackedVector3Array([p, p - Vector3(0, 0.12, 0)]), 0.004, 3)
			cyl("lamp", p - Vector3(0, 0.22, 0), 0.03, 0.035, 0.1, 8)
	# 光：几个灯泡底下各一盏（早上天刚亮也开着一点）
	for lx in [6.2, 10.6]:
		_add_lamp(Vector3(lx, 2.2, z), Color(1.0, 0.78, 0.5), 6.4, 1.6, 0.3)


func _mi(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _dynamic_parts() -> void:
	# 1. 胡同口早点摊蒸笼 + 豆浆锅与包子蒸笼热气
	var bam_mat := Kit.mat(Color("#cca86e"), 0.85)
	var bam_rim := Kit.mat(Color("#a8834b"), 0.88)
	var tier_mesh := CylinderMesh.new()
	tier_mesh.top_radius = 0.115
	tier_mesh.bottom_radius = 0.115
	tier_mesh.height = 0.085
	tier_mesh.radial_segments = 12
	var lid_mesh := CylinderMesh.new()
	lid_mesh.top_radius = 0.120
	lid_mesh.bottom_radius = 0.120
	lid_mesh.height = 0.022
	lid_mesh.radial_segments = 12
	for tier_i: int in 3:
		_mi(tier_mesh, bam_mat, Vector3(3.12, 0.842 + float(tier_i) * 0.088, -1.98), self)
	_mi(lid_mesh, bam_rim, Vector3(3.12, 1.072, -1.98), self)

	var puff_mesh := Kit.ellipsoid(Vector3(0.14, 0.11, 0.14), 10, 7)
	# 豆浆大锅 8 团热气 + 蒸笼 5 团热气
	for i: int in 8:
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		sm.albedo_color = Color(0.96, 0.96, 0.94, 0.0)
		var pm := _mi(puff_mesh, sm, Vector3(2.4, 1.12, -1.7), self)
		_steam.append([pm, Vector3(2.4, 1.08, -1.7), float(i) * 0.85, 1.18, 1.15])
	for i: int in 5:
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		sm.albedo_color = Color(0.97, 0.96, 0.94, 0.0)
		var pm := _mi(puff_mesh, sm, Vector3(3.12, 1.12, -1.98), self)
		_steam.append([pm, Vector3(3.12, 1.10, -1.98), float(i) * 1.15 + 0.4, 0.88, 0.72])

	# 2. 帆布棚下随风晃动的蒜辫、红辣椒串、小红价签（Z=-0.50，避开秤 9.6 与走道 Z=0）
	var twine_mat := Kit.mat(Color("#a88b62"), 0.95)
	var garlic_mat := Kit.mat(Color("#efe6d2"), 0.82)
	var chili_mat := Kit.mat(Color("#c62c24"), 0.42)
	var stem_mat := Kit.mat(Color("#4f7438"), 0.78)
	var tag_mat := Kit.mat(Color("#c93228"), 0.75)
	var tag_in := Kit.mat(Color("#f4ead4"), 0.9)
	var g_mesh := Kit.ellipsoid(Vector3(0.038, 0.034, 0.038), 8, 6)
	var c_mesh := CylinderMesh.new()
	c_mesh.top_radius = 0.005
	c_mesh.bottom_radius = 0.017
	c_mesh.height = 0.11
	c_mesh.radial_segments = 6
	var cord_m := CylinderMesh.new()
	cord_m.top_radius = 0.004
	cord_m.bottom_radius = 0.004
	cord_m.height = 0.44
	cord_m.radial_segments = 4
	var tag_mesh := BoxMesh.new()
	tag_mesh.size = Vector3(0.11, 0.15, 0.012)
	var tag_inner := BoxMesh.new()
	tag_inner.size = Vector3(0.088, 0.125, 0.014)
	var s_cord := CylinderMesh.new()
	s_cord.top_radius = 0.003
	s_cord.bottom_radius = 0.003
	s_cord.height = 0.16
	s_cord.radial_segments = 4

	for gx_var in [6.25, 8.45, 11.45, 13.55]:
		var gx: float = float(gx_var)
		var pv := Node3D.new()
		pv.position = Vector3(gx, 2.28, -0.50)
		add_child(pv)
		_mi(cord_m, twine_mat, Vector3(0.0, -0.22, 0.0), pv)
		for k: int in 6:
			var side_x: float = -0.022 if k % 2 == 0 else 0.022
			_mi(g_mesh, garlic_mat, Vector3(side_x, -0.11 - float(k) * 0.058, 0.012 if k % 2 == 0 else -0.012), pv)
		_hangers.append([pv, gx * 0.7, 0.065])

	for cx_var in [7.15, 10.75, 12.25, 14.35]:
		var cx: float = float(cx_var)
		var pv := Node3D.new()
		pv.position = Vector3(cx, 2.28, -0.50)
		add_child(pv)
		_mi(cord_m, twine_mat, Vector3(0.0, -0.22, 0.0), pv)
		for k: int in 8:
			var side_x: float = -0.028 if k % 2 == 0 else 0.028
			var ch := _mi(c_mesh, chili_mat, Vector3(side_x, -0.09 - float(k) * 0.048, 0.010 if k % 2 == 0 else -0.010), pv)
			ch.rotation.z = 0.42 if k % 2 == 0 else -0.42
			var cap_s := BoxMesh.new()
			cap_s.size = Vector3(0.018, 0.016, 0.018)
			_mi(cap_s, stem_mat, Vector3(side_x * 0.3, -0.065 - float(k) * 0.048, 0.0), pv)
		_hangers.append([pv, cx * 0.9 + 1.2, 0.085])

	for tx_var in [6.65, 7.65, 8.85, 11.10, 11.88, 13.95]:
		var tx: float = float(tx_var)
		var pv := Node3D.new()
		pv.position = Vector3(tx, 2.22, -0.49)
		add_child(pv)
		_mi(s_cord, twine_mat, Vector3(0.0, -0.08, 0.0), pv)
		_mi(tag_mesh, tag_mat, Vector3(0.0, -0.22, 0.0), pv)
		_mi(tag_inner, tag_in, Vector3(0.0, -0.22, 0.0), pv)
		_hangers.append([pv, tx * 1.1 + 0.5, 0.11])

	# 3. 四季菜市风物节点
	for s_key: String in ["spring", "summer", "autumn", "winter"]:
		var grp := Node3D.new()
		grp.name = "season_" + s_key
		add_child(grp)
		_season_nodes[s_key] = grp

	_build_spring(_season_nodes["spring"] as Node3D)
	_build_summer(_season_nodes["summer"] as Node3D)
	_build_autumn(_season_nodes["autumn"] as Node3D)
	_build_winter(_season_nodes["winter"] as Node3D)


func _build_spring(parent: Node3D) -> void:
	# 春笋、鲜绿小葱把、市场口盆花
	var shoot_mat := Kit.mat(Color("#a87b4a"), 0.85)
	var shoot_tip := Kit.mat(Color("#d5b67c"), 0.82)
	var scallion_g := Kit.mat(Color("#4c8f3d"), 0.72)
	var scallion_w := Kit.mat(Color("#ebe9de"), 0.85)
	var tie_red := Kit.mat(Color("#c63a2e"), 0.8)
	var pot_mat := Kit.mat(Color("#a95c3c"), 0.85)
	var fl_cols: Array = [Color("#f28ca8"), Color("#f2c84b"), Color("#e86f51")]

	var shoot_m := CylinderMesh.new()
	shoot_m.top_radius = 0.012
	shoot_m.bottom_radius = 0.042
	shoot_m.height = 0.22
	shoot_m.radial_segments = 8
	for sx: float in [6.05, 6.14, 6.24, 10.65, 10.75, 10.84]:
		var sh := _mi(shoot_m, shoot_mat if int(sx * 10.0) % 2 == 0 else shoot_tip, Vector3(sx, 0.79, -0.94), parent)
		sh.rotation = Vector3(1.22, _rng.randf_range(-0.35, 0.35), 0.15)

	var stalk_m := CylinderMesh.new()
	stalk_m.top_radius = 0.008
	stalk_m.bottom_radius = 0.010
	stalk_m.height = 0.34
	stalk_m.radial_segments = 6
	var root_m := CylinderMesh.new()
	root_m.top_radius = 0.010
	root_m.bottom_radius = 0.009
	root_m.height = 0.09
	root_m.radial_segments = 6
	var band_m := CylinderMesh.new()
	band_m.top_radius = 0.036
	band_m.bottom_radius = 0.036
	band_m.height = 0.018
	band_m.radial_segments = 8
	for bx_s: float in [7.28, 12.15, 5.45]:
		var by_s: float = 0.765 if bx_s > 6.0 else 0.31
		var bz_s: float = -0.96 if bx_s > 6.0 else -0.82
		var bndl := Node3D.new()
		bndl.position = Vector3(bx_s, by_s, bz_s)
		bndl.rotation = Vector3(PI * 0.5, 0.22 if bx_s < 10.0 else -0.18, 0.0)
		parent.add_child(bndl)
		for k: int in 5:
			var a: float = TAU * float(k) / 5.0
			var ox: float = cos(a) * 0.018
			var oz: float = sin(a) * 0.018
			_mi(stalk_m, scallion_g, Vector3(ox, 0.0, oz), bndl)
			_mi(root_m, scallion_w, Vector3(ox, -0.21, oz), bndl)
		_mi(band_m, tie_red, Vector3(0.0, -0.05, 0.0), bndl)
	# 市场口竹筐装春笋
	var bsk_m := CylinderMesh.new()
	bsk_m.top_radius = 0.21
	bsk_m.bottom_radius = 0.17
	bsk_m.height = 0.26
	bsk_m.radial_segments = 12
	_mi(bsk_m, Kit.mat(Color("#c4a064"), 0.85), Vector3(5.45, 0.13, -0.82), parent)
	for k: int in 3:
		var bs := _mi(shoot_m, shoot_mat, Vector3(5.36 + float(k) * 0.08, 0.28, -0.82), parent)
		bs.rotation.z = -0.2 + float(k) * 0.2

	# 拱门两侧与早点摊角盆栽春花
	var pot_m := CylinderMesh.new()
	pot_m.top_radius = 0.15
	pot_m.bottom_radius = 0.11
	pot_m.height = 0.22
	pot_m.radial_segments = 10
	var bush_m := Kit.ellipsoid(Vector3(0.18, 0.14, 0.18), 8, 6)
	var fl_m := Kit.ellipsoid(Vector3(0.045, 0.04, 0.045), 7, 5)
	for pp in [Vector3(-0.62, 0.0, -3.28), Vector3(1.62, 0.0, -3.28), Vector3(1.92, 0.0, -0.68)]:
		var p_pos: Vector3 = pp as Vector3
		_mi(pot_m, pot_mat, p_pos + Vector3(0.0, 0.11, 0.0), parent)
		_mi(bush_m, scallion_g, p_pos + Vector3(0.0, 0.26, 0.0), parent)
		for f: int in 5:
			var fa: float = TAU * float(f) / 5.0
			_mi(fl_m, Kit.mat(fl_cols[f % fl_cols.size()] as Color, 0.72), p_pos + Vector3(cos(fa) * 0.10, 0.34 + float(f % 2) * 0.04, sin(fa) * 0.10), parent)


func _build_summer(parent: Node3D) -> void:
	# 堆成小山的深绿花纹西瓜 + 秤旁竹折扇
	var melon_mat := Kit.mat(Color("#2d6833"), 0.42)
	var melon_str := Kit.mat(Color("#193c1e"), 0.48)
	var tray_mat := Kit.mat(Color("#9e7a4f"), 0.88)
	var melon_m := Kit.ellipsoid(Vector3(0.13, 0.115, 0.13), 12, 8)
	var stripe_m := Kit.ellipsoid(Vector3(0.133, 0.032, 0.133), 12, 6)
	for st_var in [[Vector3(6.25, 0.0, -0.82), 1.0], [Vector3(13.85, 0.0, -0.78), 1.0]]:
		var sc: Vector3 = (st_var as Array)[0] as Vector3
		var tray := BoxMesh.new()
		tray.size = Vector3(0.86, 0.08, 0.56)
		_mi(tray, tray_mat, sc + Vector3(0.0, 0.04, 0.0), parent)
		var offsets: Array = [
			Vector3(-0.24, 0.16, -0.10), Vector3(0.0, 0.16, -0.10), Vector3(0.24, 0.16, -0.10),
			Vector3(-0.14, 0.16, 0.12), Vector3(0.14, 0.16, 0.12),
			Vector3(-0.12, 0.34, 0.0), Vector3(0.12, 0.34, 0.0),
			Vector3(0.0, 0.50, 0.0),
		]
		for off_var in offsets:
			var mp: Vector3 = sc + (off_var as Vector3)
			_mi(melon_m, melon_mat, mp, parent)
			_mi(stripe_m, melon_str, mp, parent)
	# 菜案前一排西瓜
	for mx: float in [7.35, 7.62, 7.86]:
		var mp := Vector3(mx, 0.85, -0.92)
		_mi(melon_m, melon_mat, mp, parent)
		_mi(stripe_m, melon_str, mp, parent)
	# 杆秤下的案子上放一把竹折扇
	var fan_root := Node3D.new()
	fan_root.position = Vector3(9.95, 0.755, -0.98)
	fan_root.rotation.y = -0.35
	parent.add_child(fan_root)
	var fan_paper := Kit.mat(Color("#f2e6c8"), 0.88)
	var fan_rib := Kit.mat(Color("#b88d52"), 0.75)
	var tassel_m := Kit.mat(Color("#c9382e"), 0.85)
	var rib_mesh := BoxMesh.new()
	rib_mesh.size = Vector3(0.014, 0.008, 0.24)
	var leaf_mesh := BoxMesh.new()
	leaf_mesh.size = Vector3(0.045, 0.006, 0.14)
	for k: int in 7:
		var ang: float = lerpf(-0.92, 0.92, float(k) / 6.0)
		var arm := Node3D.new()
		arm.rotation.y = ang
		fan_root.add_child(arm)
		_mi(rib_mesh, fan_rib, Vector3(0.0, 0.004, 0.11), arm)
		_mi(leaf_mesh, fan_paper, Vector3(0.0, 0.008, 0.16), arm)
	var ts := BoxMesh.new()
	ts.size = Vector3(0.022, 0.012, 0.08)
	_mi(ts, tassel_m, Vector3(0.0, 0.006, -0.05), fan_root)


func _build_autumn(parent: Node3D) -> void:
	# 橘红柿子金字塔 + 带壳金黄玉米 + 红薯木箱
	var pers_mat := Kit.mat(Color("#e86c22"), 0.32)
	var calyx_mat := Kit.mat(Color("#546e30"), 0.8)
	var corn_mat := Kit.mat(Color("#e8b832"), 0.62)
	var husk_mat := Kit.mat(Color("#88a654"), 0.85)
	var crate_mat := Kit.mat(Color("#b08652"), 0.88)
	var sp_mats: Array = [Kit.mat(Color("#9e424c"), 0.85), Kit.mat(Color("#b85d50"), 0.85)]

	var pers_m := Kit.ellipsoid(Vector3(0.052, 0.040, 0.052), 10, 7)
	var cal_m := BoxMesh.new()
	cal_m.size = Vector3(0.028, 0.010, 0.028)
	for px_base: float in [7.62, 11.75]:
		var base_p := Vector3(px_base, 0.78, -0.95)
		var layers: Array = [
			[Vector3(-0.11, 0.0, -0.06), Vector3(0.0, 0.0, -0.06), Vector3(0.11, 0.0, -0.06),
			 Vector3(-0.11, 0.0, 0.05), Vector3(0.0, 0.0, 0.05), Vector3(0.11, 0.0, 0.05)],
			[Vector3(-0.055, 0.068, -0.005), Vector3(0.055, 0.068, -0.005)],
			[Vector3(0.0, 0.132, -0.005)],
		]
		for lay in layers:
			for off_v in (lay as Array):
				var p: Vector3 = base_p + (off_v as Vector3)
				_mi(pers_m, pers_mat, p, parent)
				_mi(cal_m, calyx_mat, p + Vector3(0.0, 0.040, 0.0), parent)

	var cob_m := CylinderMesh.new()
	cob_m.top_radius = 0.024
	cob_m.bottom_radius = 0.030
	cob_m.height = 0.22
	cob_m.radial_segments = 8
	var hk_m := BoxMesh.new()
	hk_m.size = Vector3(0.056, 0.014, 0.11)
	for cx_base: float in [6.35, 13.65]:
		for k: int in 6:
			var cp := Vector3(cx_base + float(k % 3) * 0.09, 0.77 + float(k / 3) * 0.045, -0.96 + float(k % 2) * 0.05)
			var cb := _mi(cob_m, corn_mat, cp, parent)
			cb.rotation = Vector3(PI * 0.5, _rng.randf_range(-0.35, 0.35), 0.0)
			var hk := _mi(hk_m, husk_mat, cp + Vector3(0.0, -0.010, -0.05), parent)
			hk.rotation.y = cb.rotation.y

	var cr_wall := BoxMesh.new()
	var sp_m := Kit.ellipsoid(Vector3(0.055, 0.042, 0.095), 8, 6)
	for cr_x: float in [6.15, 14.35]:
		var cr_p := Vector3(cr_x, 0.0, -0.78)
		cr_wall.size = Vector3(0.56, 0.26, 0.42)
		_mi(cr_wall, crate_mat, cr_p + Vector3(0.0, 0.13, 0.0), parent)
		for k: int in 10:
			var sp := _mi(sp_m, sp_mats[k % 2] as Material, cr_p + Vector3(_rng.randf_range(-0.20, 0.20), 0.27 + float(k % 3) * 0.025, _rng.randf_range(-0.13, 0.13)), parent)
			sp.rotation = Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf() * TAU, _rng.randf_range(-0.2, 0.2))


func _build_winter(parent: Node3D) -> void:
	# 鱼盆（碎冰覆盖）+ 白菜垛旁铸铁炭火盆（脉冲红炭，零 OmniLight3D）
	var tub_mat := Kit.mat(Color("#3b6d96"), 0.45, 0.1)
	var water_mat := Kit.mat(Color("#3d5a6c"), 0.08, 0.35)
	var fish_mat := Kit.mat(Color("#adb8c2"), 0.25, 0.65)
	var ice_mat := StandardMaterial3D.new()
	ice_mat.albedo_color = Color(0.84, 0.94, 1.0, 0.78)
	ice_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice_mat.roughness = 0.08
	ice_mat.metallic = 0.05

	var tub_m := CylinderMesh.new()
	tub_m.top_radius = 0.34
	tub_m.bottom_radius = 0.29
	tub_m.height = 0.24
	tub_m.radial_segments = 14
	var wat_m := CylinderMesh.new()
	wat_m.top_radius = 0.315
	wat_m.bottom_radius = 0.315
	wat_m.height = 0.02
	wat_m.radial_segments = 14
	var fish_m := Kit.ellipsoid(Vector3(0.14, 0.030, 0.048), 10, 6)
	var ice_m := BoxMesh.new()
	ice_m.size = Vector3(0.068, 0.036, 0.056)

	for tx: float in [8.05, 10.45]:
		var tp := Vector3(tx, 0.0, -0.78)
		_mi(tub_m, tub_mat, tp + Vector3(0.0, 0.12, 0.0), parent)
		_mi(wat_m, water_mat, tp + Vector3(0.0, 0.228, 0.0), parent)
		for f: int in 3:
			var fm := _mi(fish_m, fish_mat, tp + Vector3(-0.08 + float(f) * 0.08, 0.245, -0.06 + float(f % 2) * 0.10), parent)
			fm.rotation.y = -0.35 + float(f) * 0.5
		for ic: int in 14:
			var a: float = _rng.randf() * TAU
			var r: float = _rng.randf_range(0.04, 0.25)
			var chip := _mi(ice_m, ice_mat, tp + Vector3(cos(a) * r, 0.248 + _rng.randf() * 0.016, sin(a) * r), parent)
			chip.rotation = Vector3(_rng.randf() * 0.6, _rng.randf() * TAU, _rng.randf() * 0.6)
			var s: float = _rng.randf_range(0.65, 1.25)
			chip.scale = Vector3(s, s * 0.7, s)

	# 炭火盆（5.65, 0.0, -0.78，紧邻 6.2 冬储白菜垛）
	var iron_mat := Kit.mat(Color("#2a282c"), 0.72, 0.62)
	var coal_mat := Kit.mat(Color("#1e1c1e"), 0.95)
	_brazier_mat = StandardMaterial3D.new()
	_brazier_mat.albedo_color = Color("#ff5b1f")
	_brazier_mat.emission_enabled = true
	_brazier_mat.emission = Color("#ff4c12")
	_brazier_mat.emission_energy_multiplier = 1.9
	_brazier_mat.roughness = 0.85

	var bp := Vector3(5.65, 0.0, -0.78)
	var leg_m := CylinderMesh.new()
	leg_m.top_radius = 0.015
	leg_m.bottom_radius = 0.018
	leg_m.height = 0.19
	leg_m.radial_segments = 6
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0
		var lg := _mi(leg_m, iron_mat, bp + Vector3(cos(a) * 0.14, 0.095, sin(a) * 0.14), parent)
		lg.rotation = Vector3(sin(a) * 0.22, 0.0, -cos(a) * 0.22)
	var bowl_m := CylinderMesh.new()
	bowl_m.top_radius = 0.24
	bowl_m.bottom_radius = 0.16
	bowl_m.height = 0.14
	bowl_m.radial_segments = 14
	_mi(bowl_m, iron_mat, bp + Vector3(0.0, 0.22, 0.0), parent)
	var bed_m := CylinderMesh.new()
	bed_m.top_radius = 0.205
	bed_m.bottom_radius = 0.19
	bed_m.height = 0.03
	bed_m.radial_segments = 12
	_mi(bed_m, _brazier_mat, bp + Vector3(0.0, 0.285, 0.0), parent)
	var coal_m := Kit.ellipsoid(Vector3(0.042, 0.032, 0.038), 7, 5)
	for k: int in 9:
		var a: float = _rng.randf() * TAU
		var r: float = _rng.randf_range(0.02, 0.15)
		_mi(coal_m, _brazier_mat if k < 4 else coal_mat, bp + Vector3(cos(a) * r, 0.302 + _rng.randf() * 0.018, sin(a) * r), parent)


func set_season(p_season: String) -> void:
	_season = p_season
	super.set_season(p_season)
	if _warm != null:
		_warm.visible = p_season != "winter"
	if _cabbage != null:
		_cabbage.visible = p_season == "winter"
	for k: String in _season_nodes:
		(_season_nodes[k] as Node3D).visible = (k == p_season)


func tick(delta: float, cam_x: float) -> void:
	_t += delta
	super.tick(delta, cam_x)
	# 早点摊大锅与蒸笼热气
	for st_entry in _steam:
		var mi: MeshInstance3D = st_entry[0]
		var bp: Vector3 = st_entry[1]
		var ph: float = float(st_entry[2])
		var rise_h: float = float(st_entry[3])
		var sk: float = float(st_entry[4])
		var u: float = fposmod(_t * 0.34 + ph * 0.21, 1.0)
		mi.position = bp + Vector3(sin(_t * 1.4 + ph) * 0.11 * u + u * 0.08, u * rise_h, cos(_t * 1.1 + ph) * 0.06 * u)
		var sc: float = (0.45 + u * 1.25) * sk
		mi.scale = Vector3(sc, sc * 0.85, sc)
		var sm := mi.material_override as StandardMaterial3D
		if sm != null:
			sm.albedo_color.a = sin(u * PI) * 0.38
	# 棚下蒜辫、红辣椒串、小红价签轻晃
	for hg in _hangers:
		var pv: Node3D = hg[0]
		var ph: float = float(hg[1])
		var amp: float = float(hg[2])
		pv.rotation.z = sin(_t * 1.65 + ph) * amp
		pv.rotation.x = sin(_t * 1.15 + ph * 0.8) * amp * 0.55
	# 冬日炭火盆余烬微明微暗
	if _season == "winter" and _brazier_mat != null:
		var pulse: float = 0.5 + 0.5 * sin(_t * 2.8) + 0.2 * sin(_t * 6.3)
		_brazier_mat.emission_energy_multiplier = 1.25 + 1.05 * clampf(pulse, 0.0, 1.0)
