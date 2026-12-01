extends "res://scripts/world3d/set3d.gd"
## 早市（content/maps/market.yaml，宽 32 米）的实时 3D。天刚亮的一条棚子街，从左到右：
## 胡同口（砖门洞、豆浆摊：一口大锅、折叠桌、摞着的碗）、菜摊（帆布棚一个挨一个、案子上码成堆的菜、竹筐、杆秤）、
## 批发的棚子（铁皮顶、倒进来的卡车、纸箱码到棚顶；中年起多一辆叉车）、收废品的（纸壳和瓶子的山、一杆大秤；老了换电子秤，老秤靠墙）。
## 一根电线挂一串灯泡从胡同口拉到批发棚子，天亮了也没人关（早上也亮着一点）。后头是一溜平房，再后头是楼。
## 冬天菜摊上码的是大白菜（set_season 换一批）。地是湿的，菜叶子。
## 坐标同 street3d：X = 2D 的 x / 100，地面 Y = 0，人走的线 Z = 0，棚子在后头（Z < 0），镜头在前头。

const BZ := -0.35     ## 棚子前沿（人走的线后头一点，人不钻棚子）
const HZ := -4.2      ## 后头那溜平房的前脸

var _warm: Node3D      ## 春夏秋：西红柿黄瓜茄子土豆
var _cabbage: Node3D   ## 冬天：一垛垛大白菜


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
	_commit(self)
	_produce_sets()
	_scale_eras()
	_forklift()
	set_look(look)
	set_season(season)


# ======================================================================
# 地面：碎水泥地、湿的一块块、排水沟、菜叶子；前头一道马路牙子
# ======================================================================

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
	Kit.box_into(_tool("iron"), Vector3(x1 - x0 + 0.6, 0.05, 7.8), Transform3D(Basis(Vector3.RIGHT, deg_to_rad(4.5)), Vector3((x0 + x1) / 2.0, top + 0.3, -3.8)))
	bx("metal", x0 - 0.3, x1 + 0.3, top - 0.12, top, BZ - 0.16, BZ - 0.04)
	# 横梁上挂的牌子
	bx("sign_red", (x0 + x1) / 2.0 - 1.1, (x0 + x1) / 2.0 + 1.1, top - 0.62, top - 0.15, BZ - 0.12, BZ - 0.08)
	_label("蔬 菜 批 发", Vector3((x0 + x1) / 2.0, top - 0.385, BZ - 0.075), 0.0075, Color("#f3d98a"))
	bx("concrete", x0, x1, -0.01, 0.01, -7.6, BZ)
	open_dry.append(_dry_lo.size())  # 敞着前脸：2D 的雪片也别画进棚子底下
	_dry(Vector3(x0, -0.05, -7.6), Vector3(x1, top - 0.2, BZ - 0.2))
	# 卡车：倒着进来，车厢门开着，车头在后头
	var tx := x0 + 4.2
	bx("truck", tx - 1.2, tx + 1.2, 0.75, 3.1, -6.6, -2.4)
	bx("metal", tx - 1.15, tx + 1.15, 0.45, 0.75, -6.6, -2.4)
	bx("truck", tx - 1.1, tx + 1.1, 0.75, 2.6, -8.7, -6.7)
	bx("glass", tx - 1.0, tx + 1.0, 1.75, 2.45, -6.72, -6.68)
	for wz in [-3.0, -5.8, -7.9]:
		for wx in [tx - 1.15, tx + 1.15]:
			_ring_b("rubber", Vector3(wx, 0.45, wz), 0.42, 0.13, Basis(Vector3.UP, PI / 2.0))
	# 车厢里码的箱子（门开着看得见）
	for kx in 4:
		for ky in 4:
			bx("cardboard", tx - 1.05 + kx * 0.52, tx - 0.57 + kx * 0.52, 0.78 + ky * 0.52, 1.26 + ky * 0.52, -2.95, -2.45, Color(1.0, 1.0, 1.0).darkened(_rng.randf() * 0.15))
	# 棚子两头纸箱码到顶、一溜塑料筐
	for side in [[x0 + 0.4, x0 + 2.4], [x1 - 2.4, x1 - 0.4]]:
		var a: float = side[0]
		var cx := a
		while cx < float(side[1]) - 0.3:
			var hh := _rng.randi_range(4, 7)
			for ky in hh:
				bx("cardboard", cx, cx + 0.5, ky * 0.45, ky * 0.45 + 0.43, -3.4, -2.2, Color.WHITE.darkened(_rng.randf() * 0.18))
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
		_add_lamp(Vector3(lx, 2.2, z), Color(1.0, 0.78, 0.5), 5.5, 1.4, 0.3)


func set_season(p_season: String) -> void:
	super.set_season(p_season)
	if _warm != null:
		_warm.visible = p_season != "winter"
	if _cabbage != null:
		_cabbage.visible = p_season == "winter"
