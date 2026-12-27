extends "res://scripts/world3d/place3d.gd"
## 庙会（content/maps/fair.yaml，宽 40 米）：谁家的孩子都来的地方，穷的富的头一回碰上多半在这儿。
##   0..10 口子上（牌楼、糖葫芦、气球）、10..25 摊子（糖画、套圈、风车、面人）、25..40 戏台（台底下有缝，小孩钻得进去）。
## 后头一道庙墙、大殿的飞檐、一座塔；天上拉满灯串，天一黑全亮。

const W := 40.0
const ZF := 1.0
const GOLD := Color("#d8a548")
const PILLAR := Color("#a8322c")
const EAVE_G := Color("#3f7a66")
const STAGE_H := 1.0


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 815
	look = p_look
	_base_mats()
	extra_mats.merge({
		"slab": [2, "#cdb68f", "#9c8763", Vector2(0.7, 0.7), 0.9, 0.8, 0.4, 0.12, 0.0],
		"redwall": [6, "#a5473c", "#000000", Vector2.ONE, 0.92, 0.5, 0.35, 0.08, 0.0],
		"glazed": [11, "#4f8570", "#000000", Vector2(0.2, 0.28), 0.6, 1.2, 0.2, 0.12, 0.0],
		"goldtile": [11, "#c08a3c", "#000000", Vector2(0.2, 0.28), 0.6, 1.2, 0.2, 0.12, 0.0],
	})
	open_dry.append(_dry_lo.size())
	_dry(Vector3(27.2, STAGE_H - 0.05, -4.2), Vector3(36.0, 5.0, -1.2))
	_begin()
	_ground()
	_gate()
	part("gate")
	_begin()
	_stalls()
	part("stalls")
	_begin()
	_opera()
	part("opera")
	_players()
	_begin()
	_temple()
	part("temple")
	_begin()
	_far()
	part("far", false)
	_begin()
	crowd(5.6, 10.6, -3.6, 7)
	# 人往摊子跟前扎堆，堆和堆之间露出一段红墙，眼睛才有地方歇（docs/SCENE_CRAFT.md「扎堆」）
	crowd(11.2, 13.2, -4.3, 4, 0.8)
	crowd(18.6, 21.2, -4.0, 5, 0.9)
	crowd(24.2, 25.8, -4.5, 3, 0.6)
	crowd(37.0, 40.0, -3.0, 4)
	part("crowd", false)
	_strings()
	_season()
	_lights()
	set_look(look)
	_props_in(["winter"], [["snow_heap", Vector3(8.0, 0, -1.6), 0.0, 0.8], ["snow_bank", Vector3(26.3, 0, -1.6), 0.0, 0.8]], [[2.0, 7.6, 0.7], [20.0, 26.0, 0.75]])
	set_season(season)


func _ground() -> void:
	bx("slab", -6.0, W + 6.0, -0.06, 0.0, -9.2, ZF)
	kerb_road(-6.0, W + 6.0, ZF)
	# 地上的竹签子、糖纸、瓜子皮
	for i in 24:
		var x: float = [9.2, 12.4, 23.8, 28.6][i % 4] + _rng.randf_range(-0.9, 0.9)
		var z := _rng.randf_range(-1.0, 0.8)
		bc("flat", Vector3(x, 0.004, z), Vector3(0.07, 0.004, 0.05) if i % 3 else Vector3(0.18, 0.006, 0.012), _rng.randf() * TAU, 0.0,
			[Color("#d3574a"), Color("#e6c96a"), Color("#efe6d2"), Color("#8fb3a4")][i % 4])


# ---------------------------------------------------------------- 口子上

## 飞檐：一道屋檐，两头翘起来。cx 中心，w 宽，y 檐口高，h 屋顶多高
func _eaves(cx: float, w: float, y: float, h: float, z0: float, z1: float, tile: Color, ridge: Color) -> void:
	var p: Array = []
	var n := 12
	for i in n + 1:
		var u := float(i) / n * 2.0 - 1.0
		p.append(Vector2(cx + u * w * 0.5, y + 0.36 * h * pow(absf(u), 4.0)))
	for i in n + 1:
		var u := 1.0 - float(i) / n * 2.0
		p.append(Vector2(cx + u * w * 0.36, y + h * (0.86 + 0.14 * pow(absf(u), 3.0))))
	prism(p, z0, z1, tile)
	# 瓦垄
	var far := z1 < -8.0
	var k := int(w / (0.62 if far else 0.24))      # 远处的大殿瓦垄疏一点、淡一点：一整片屋顶是一块颜色
	for i in k:
		var u := (i + 0.5) / k * 2.0 - 1.0
		var yb := y + 0.36 * h * pow(absf(u), 4.0)
		var tip := Vector3(cx + u * w * 0.5, yb + 0.03, z1 + 0.03)
		rod([tip, Vector3(cx + u * w * 0.37, y + h * 0.84, z1 + 0.012)], 0.03, tile.darkened(0.06 if far else 0.14), 5)
		if not far:
			cyl("c", tip - Vector3(0, 0.03, 0), 0.045, 0.045, 0.05, 6, GOLD)
	# 正脊、两头的兽
	b(cx - w * 0.37, cx + w * 0.37, y + h * 0.88, y + h * 1.04, z0 - 0.02, z1 + 0.05, ridge)
	for s in [-1.0, 1.0]:
		prism([Vector2(cx + s * w * 0.37, y + h), Vector2(cx + s * w * 0.31, y + h), Vector2(cx + s * w * 0.35, y + h * 1.45), Vector2(cx + s * w * 0.4, y + h * 1.32)], z1 - 0.1, z1 + 0.06, ridge)
		rod([Vector3(cx + s * w * 0.46, y + 0.27 * h, z1), Vector3(cx + s * w * 0.52, y + 0.46 * h, z1 + 0.04), Vector3(cx + s * w * 0.535, y + 0.72 * h, z1 + 0.05)], 0.05, ridge, 6)


## 斗拱和彩画的额枋：一道横梁，青绿底描金
func _beam(x0: float, x1: float, y0: float, y1: float, z: float) -> void:
	b(x0, x1, y0, y1, z - 0.12, z + 0.12, Color("#2f6f7a"))
	f(x0 + 0.05, x1 - 0.05, y0 + 0.03, y0 + 0.055, z + 0.12, GOLD)
	f(x0 + 0.05, x1 - 0.05, y1 - 0.055, y1 - 0.03, z + 0.12, GOLD)
	var n := maxi(1, int((x1 - x0) / 0.62))
	for i in n if z > -8.0 else 0:      # 大殿上的远了，只留两道金线
		var x := lerpf(x0, x1, (i + 0.5) / n)
		var c := (y0 + y1) * 0.5
		var hh := (y1 - y0) * 0.3
		prism([Vector2(x - 0.17, c), Vector2(x, c + hh), Vector2(x + 0.17, c), Vector2(x, c - hh)], z + 0.12, z + 0.128, Color("#c4483c") if i % 2 else Color("#4f9a7c"), Transform3D.IDENTITY, "flat")
		prism([Vector2(x - 0.07, c), Vector2(x, c + hh * 0.42), Vector2(x + 0.07, c), Vector2(x, c - hh * 0.42)], z + 0.128, z + 0.134, GOLD, Transform3D.IDENTITY, "flat")


func _gate() -> void:
	# 四柱三间的牌楼
	var z := -2.5
	for x in [2.5, 3.9, 6.9, 8.3]:
		var hh := 3.35 if x > 3.0 and x < 8.0 else 2.75
		b(x - 0.3, x + 0.3, 0.0, 0.55, z - 0.36, z + 0.36, Color("#cfc7b5"))
		b(x - 0.24, x + 0.24, 0.55, 0.66, z - 0.3, z + 0.3, Color("#b8b09e"))
		pole(Vector3(x, 0.66, z), 0.15, hh - 0.66, PILLAR, 0.14, 12)
		for k in 2:
			cyl("c", Vector3(x, 0.72 + k * (hh - 1.0), z), 0.162, 0.162, 0.06, 12, GOLD)
	_beam(3.9, 6.9, 2.72, 3.1, z)
	_beam(2.5, 3.9, 2.25, 2.55, z)
	_beam(6.9, 8.3, 2.25, 2.55, z)
	b(4.35, 6.45, 3.14, 3.72, z - 0.06, z + 0.1, Color("#27424c"))
	for e in [[4.35, 6.45, 3.14, 3.19], [4.35, 6.45, 3.67, 3.72], [4.35, 4.41, 3.14, 3.72], [6.39, 6.45, 3.14, 3.72]]:
		f(e[0], e[1], e[2], e[3], z + 0.11, GOLD)
	_label("河 口 庙 会", Vector3(5.4, 3.43, z + 0.13), 0.0088, Color("#f3cf7a"))
	for i in 7:
		var x := 3.95 + i * 0.483
		b(x - 0.09, x + 0.09, 3.74, 3.84, z - 0.2, z + 0.22, EAVE_G)
		b(x - 0.05, x + 0.05, 3.84, 3.95, z - 0.2, z + 0.32, GOLD)
	_eaves(5.4, 4.3, 3.95, 0.8, z - 0.6, z + 0.5, Color("#4f8570"), Color("#c08a3c"))
	for s in [3.2, 7.6]:
		_eaves(s, 2.1, 2.62, 0.55, z - 0.5, z + 0.42, Color("#4f8570"), Color("#c08a3c"))
	# 对联牌子
	for p in [[3.9, "天南地北都是客"], [6.9, "春去秋来又一年"]]:
		b(p[0] - 0.12, p[0] + 0.12, 0.95, 2.5, z + 0.15, z + 0.19, Color("#27424c"))
		var t := ""
		for ch in str(p[1]):
			t += ch + "\n"
		_label(t.strip_edges(), Vector3(p[0], 1.73, z + 0.2), 0.0046, Color("#f3cf7a"))
	# 糖葫芦：草靶子插满了，一辆旧自行车驮着
	prop("bicycle", Vector3(9.35, 0.0, -1.7), 0.0)
	_haws(Vector3(8.95, 0.55, -1.45))
	# 气球：一大把，拴在车把上
	_balloons(Vector3(1.55, 1.0, -1.5))
	# 石狮子蹲在左边
	_lion(Vector3(2.0, 0.0, -1.95), 1.0)
	_lion(Vector3(8.75, 0.0, -2.35), -1.0)


func _haws(at: Vector3) -> void:
	pole(at, 0.02, 1.2, WOOD_L, 0.02, 6)
	lathe(at + Vector3(0, 0.62, 0), [[0.09, 0.0], [0.13, 0.08], [0.13, 0.6], [0.07, 0.7]], Color("#d2b06a"), 10)
	for i in 22:
		var a := i * 2.4
		var y := 0.72 + 0.5 * float(i) / 22.0
		var d := Vector3(cos(a), 0.45, sin(a)).normalized()
		var p := at + Vector3(0, y, 0) + d * 0.1
		rod([p, p + d * 0.34], 0.006, WOOD_L, 4)
		for k in 4:
			ell(p + d * (0.1 + k * 0.068), Vector3.ONE * 0.036, Color("#d43a2e"), 7, 5)


## 一大把气球，单独一个节点，风一吹晃
func _balloons(at: Vector3) -> void:
	var cols := ["#d9485f", "#2e8b7a", "#e6b84a", "#5a86b8", "#e98a5c", "#efe6d2", "#9a74a8"]
	rod([Vector3(at.x, 0.0, at.z), Vector3(at.x, at.y + 0.3, at.z)], 0.02, WOOD, 5)
	b(at.x - 0.16, at.x + 0.16, 0.0, 0.1, at.z - 0.16, at.z + 0.16, Color("#77726a"))
	nested(func() -> void:
		for i in 15:
			var a := i * 2.399
			var rr := 0.16 * sqrt(float(i))
			var p := Vector3(cos(a) * rr, 1.35 + sin(a) * rr * 0.8, 0.14 * sin(i * 1.7))
			rod([Vector3(0, 0.3, 0), p + Vector3(0, -0.2, 0)], 0.004, Color("#8a8070"), 3)
			ell(p, Vector3(0.16, 0.2, 0.16), Color(cols[i % cols.size()]), 12, 8)
			ell(p + Vector3(-0.05, 0.08, 0.13), Vector3(0.028, 0.045, 0.02), Color("#ffffff"), 6, 4, "flat")
		hang(at, 0.4, 0.07))


func _lion(at: Vector3, dir: float) -> void:
	var c := Color("#bfb6a4")
	b(at.x - 0.36, at.x + 0.36, 0.0, 0.42, at.z - 0.3, at.z + 0.3, c.darkened(0.12))
	b(at.x - 0.4, at.x + 0.4, 0.42, 0.5, at.z - 0.34, at.z + 0.34, c)
	ell(at + Vector3(-dir * 0.1, 0.78, 0), Vector3(0.22, 0.3, 0.2), c, 12, 8)
	ell(at + Vector3(dir * 0.1, 1.16, 0), Vector3(0.23, 0.23, 0.22), c, 12, 8)
	for i in 7:
		var a := TAU * i / 7.0
		ell(at + Vector3(dir * 0.02 + cos(a) * 0.2, 1.18 + sin(a) * 0.2, 0.08), Vector3.ONE * 0.075, c.darkened(0.08), 8, 5)
	ell(at + Vector3(dir * 0.27, 1.08, 0), Vector3(0.12, 0.1, 0.14), c, 9, 6)
	for s in [0.0, 0.16]:
		b(at.x + dir * 0.12 - 0.055 + s * dir * 0.3, at.x + dir * 0.12 + 0.055 + s * dir * 0.3, 0.5, 0.86, at.z + 0.02 + s * 0.4, at.z + 0.13 + s * 0.4, c)


# ---------------------------------------------------------------- 摊子

func _stalls() -> void:
	# 糖画：炭炉、铜勺、大理石板，边上一只转盘（谁转着龙谁得龙）
	stall(10.6, 12.9, -1.5, [Color("#b8483e"), PAPER_C], Color("#7d3a36"))
	b(10.85, 11.75, 0.8, 0.84, -2.1, -1.6, Color("#e9e4d8"))
	for i in 5:
		_sugar(Vector3(10.95 + i * 0.44, 1.52, -1.56), i)
	b(10.75, 12.75, 1.28, 1.33, -1.66, -1.52, Color("#d2b06a"))
	lathe(Vector3(12.05, 0.8, -1.9), [[0.12, 0.0], [0.14, 0.12], [0.1, 0.12]], Color("#8a6a3a"), 12)
	_wheel(Vector3(12.42, 1.02, -1.42))
	b(12.38, 12.46, 0.8, 1.0, -1.5, -1.46, WOOD)
	_banner("糖 画", Vector3(11.75, 2.72, -1.2), 1.15)

	prop("drum_stool", Vector3(13.25, 0.0, -1.35), 0.3, 0.72)

	# 风车、面具、泼浪鼓：一面架子
	stall(13.7, 16.1, -1.6, [Color("#3f7a66"), PAPER_C], Color("#2f5a4c"))
	for i in 3:
		b(13.8, 16.0, 1.08 + i * 0.44, 1.1 + i * 0.44, -2.42, -2.4, WOOD_L)
	for i in 5:
		_mask(Vector3(14.05 + i * 0.44, 1.98, -2.36), i)
	for i in 5:
		var x := 14.0 + i * 0.44
		rod([Vector3(x, 0.8, -1.75), Vector3(x + 0.02, 1.36 + 0.1 * (i % 2), -1.7)], 0.008, WOOD_L, 4)
	for i in 3:      # 泼浪鼓、皮球堆在一头，另一头的台面空着
		ell(Vector3(15.3 + i * 0.24, 0.89, -1.72 + 0.1 * (i % 2)), Vector3(0.10, 0.09, 0.09), [Color("#d9485f"), Color("#e6b84a"), Color("#5a86b8")][i % 3], 10, 6)

	# 套圈：红布铺了一地，摆着瓷兔子、暖壶、搪瓷盆；前头一道绳
	bx("flat", 17.0, 21.6, 0.0, 0.012, -2.9, -1.15, Color("#a83a38"))
	bx("flat", 17.08, 21.52, 0.012, 0.016, -2.82, -1.23, Color("#c04a44"))
	for x in [17.0, 19.3, 21.6]:
		pole(Vector3(x, 0.0, -0.95), 0.022, 0.42, WOOD_L, 0.022, 6)
	_wire(Vector3(17.0, 0.38, -0.95), Vector3(19.3, 0.38, -0.95), 0.03)
	_wire(Vector3(19.3, 0.38, -0.95), Vector3(21.6, 0.38, -0.95), 0.03)
	# 摆法是三堆：兔子一排在前头，暖壶一堆，最里头一只大瓷瓶（谁都想套、谁都套不着）。以前二十四件匀着摆，远看是一地点子
	for i in 4:
		_rabbit(Vector3(17.45 + i * 0.40, 0.016, -1.45 - 0.10 * (i % 2)), Color("#f4efe4") if i % 2 else Color("#f0d9c4"))
	for i in 3:
		thermos(Vector3(19.55 + i * 0.30, 0.016, -2.10 + 0.22 * (i % 2)), Color("#3f8a78"))
	_pig(Vector3(20.75, 0.016, -1.45))
	_pig(Vector3(21.15, 0.016, -1.62))
	for i in 3:   # 一排小黄鸭，套圈摊上最招小孩
		prop("duck_toy", Vector3(19.55 + i * 0.36, 0.016, -1.42), 0.5 - 0.35 * i, 0.95)
	bowl(Vector3(18.55, 0.016, -2.35), 0.17, 0.11, Color("#e8e2d2"), Color("#d98a6a"))
	prop("vase_old", Vector3(20.95, 0.016, -2.45), 0.0, 1.25)
	for p in [[17.85, -1.55], [19.10, -1.75], [20.75, -1.45]]:
		_ring_flat(Vector3(p[0], 0.03, p[1]), 0.17, Color("#d2b06a"))
	b(21.85, 22.35, 0.0, 0.5, -2.0, -1.5, Color("#a5855a"))
	for i in 6:
		_ring_flat(Vector3(22.1, 0.52 + i * 0.022, -1.75), 0.17, Color("#d2b06a") if i % 2 else Color("#b8483e"))
	b(18.35, 20.25, 1.75, 2.3, -3.02, -2.98, Color("#efe6d2"))
	for x in [18.4, 20.2]:
		pole(Vector3(x, 0.0, -3.0), 0.025, 2.35, WOOD_L, 0.025, 6)
	_tag(["套圈  一毛五个", "套圈  一块五个", "套圈  十块十个", "套圈  二十一把", "套  圈"], Vector3(19.3, 2.03, -2.97), 0.0062, Color("#a83a38"))

	# 面人、吹糖人：一只挑子
	stall(22.7, 24.6, -1.6, [Color("#c98f3e"), PAPER_C], Color("#7a5a2e"))
	for i in 6:
		_dough(Vector3(22.95 + i * 0.28, 0.8, -1.75 + 0.08 * (i % 2)), i)
	_banner("面 人", Vector3(23.65, 2.72, -1.3), 1.05)


func _banner(t: String, at: Vector3, w: float) -> void:
	b(at.x - w * 0.5, at.x + w * 0.5, at.y - 0.17, at.y + 0.17, at.z - 0.02, at.z + 0.02, Color("#8c2f2b"))
	f(at.x - w * 0.5 + 0.03, at.x + w * 0.5 - 0.03, at.y - 0.15, at.y - 0.135, at.z + 0.02, GOLD)
	f(at.x - w * 0.5 + 0.03, at.x + w * 0.5 - 0.03, at.y + 0.135, at.y + 0.15, at.z + 0.02, GOLD)
	_label(t, at + Vector3(0, 0, 0.035), 0.0062, Color("#f3cf7a"))


## 糖画：插在草把上，薄薄一片琥珀色：鱼、兔子、蝴蝶、龙、花
func _sugar(at: Vector3, kind: int) -> void:
	var c := Color("#d98e2c")
	rod([at + Vector3(0, -0.22, 0), at + Vector3(0, 0.1, 0)], 0.007, WOOD_L, 4)
	var shapes := [
		[Vector2(-0.16, 0.1), Vector2(-0.06, 0.2), Vector2(0.06, 0.18), Vector2(0.12, 0.12), Vector2(0.2, 0.2), Vector2(0.2, 0.02), Vector2(0.12, 0.09), Vector2(0.04, 0.02), Vector2(-0.08, 0.02)],
		[Vector2(-0.1, 0.0), Vector2(0.1, 0.0), Vector2(0.13, 0.12), Vector2(0.08, 0.2), Vector2(0.09, 0.34), Vector2(0.03, 0.22), Vector2(-0.01, 0.35), Vector2(-0.03, 0.21), Vector2(-0.12, 0.13)],
		[Vector2(0, 0.06), Vector2(0.16, 0.0), Vector2(0.12, 0.12), Vector2(0.2, 0.26), Vector2(0.02, 0.18), Vector2(-0.02, 0.18), Vector2(-0.2, 0.26), Vector2(-0.12, 0.12), Vector2(-0.16, 0.0)],
		[Vector2(-0.18, 0.02), Vector2(-0.08, 0.12), Vector2(0.02, 0.04), Vector2(0.12, 0.14), Vector2(0.2, 0.3), Vector2(0.1, 0.26), Vector2(0.0, 0.16), Vector2(-0.1, 0.24), Vector2(-0.2, 0.14)],
	]
	prism(shapes[kind % 4], at.z, at.z + 0.012, c, Transform3D(Basis(), Vector3(at.x, at.y, 0)))
	f(at.x - 0.05, at.x - 0.02, at.y + 0.1, at.y + 0.13, at.z + 0.012, Color("#f3c772"))


## 转盘：竖着一只，画着八格，竹针自己慢慢转
func _wheel(at: Vector3) -> void:
	cyl("c", at, 0.26, 0.26, 0.03, 18, Color("#efe6d2"))
	for i in 8:
		var a := TAU * i / 8.0
		bc("flat", at + Vector3(cos(a) * 0.15, 0.033, sin(a) * 0.15), Vector3(0.09, 0.004, 0.07), -a, 0.0, [Color("#d9485f"), Color("#2e8b7a"), Color("#e6b84a"), Color("#5a86b8")][i % 4])
	nested(func() -> void:
		b(-0.2, 0.2, 0.0, 0.015, -0.012, 0.012, Color("#7a4a2c"))
		_spins.append([part("needle", false, at + Vector3(0, 0.05, 0)), Vector3.UP, 1.4]))


func _mask(at: Vector3, i: int) -> void:
	var c: Color = [Color("#c8382e"), Color("#efe6d2"), Color("#e6b84a"), Color("#2f6f7a"), Color("#e8a08a")][i % 5]
	ell(at, Vector3(0.14, 0.18, 0.05), c, 12, 8)
	for s in [-1.0, 1.0]:
		ell(at + Vector3(s * 0.055, 0.03, 0.045), Vector3(0.028, 0.02, 0.01), Color("#1f1b20"), 8, 5, "flat")
		r(at + Vector3(s * 0.06, 0.085, 0.045), Vector3(0.07, 0.018, 0.008), 0.0, 0.0, s * 0.45, Color("#1f1b20"), "flat")
	f(at.x - 0.04, at.x + 0.04, at.y - 0.09, at.y - 0.07, at.z + 0.045, Color("#7d1f22"))


func _rabbit(at: Vector3, c: Color) -> void:
	ell(at + Vector3(0, 0.09, 0), Vector3(0.075, 0.09, 0.075), c, 10, 7)
	ell(at + Vector3(0, 0.21, 0.01), Vector3(0.06, 0.055, 0.055), c, 10, 7)
	for s in [-1.0, 1.0]:
		ell(at + Vector3(s * 0.028, 0.31, 0), Vector3(0.017, 0.065, 0.014), c, 7, 6)
		f(at.x + s * 0.028 - 0.006, at.x + s * 0.028 + 0.006, 0.27 + at.y, 0.35 + at.y, at.z + 0.013, Color("#e59a96"))
		ell(at + Vector3(s * 0.025, 0.22, 0.058), Vector3(0.008, 0.01, 0.006), Color("#8a2430"), 5, 4, "flat")
	f(at.x - 0.05, at.x + 0.05, at.y + 0.145, at.y + 0.17, at.z + 0.062, RED)


func _pig(at: Vector3) -> void:
	var c := Color("#d9685c")
	ell(at + Vector3(0, 0.1, 0), Vector3(0.13, 0.1, 0.1), c, 11, 7)
	ell(at + Vector3(0.0, 0.1, 0.1), Vector3(0.035, 0.028, 0.02), c.darkened(0.2), 8, 5)
	b(at.x - 0.03, at.x + 0.03, at.y + 0.195, at.y + 0.2, at.z - 0.01, at.z + 0.01, Color("#1f1b20"))
	for s in [-1.0, 1.0]:
		ell(at + Vector3(s * 0.06, 0.19, 0.02), Vector3(0.025, 0.035, 0.015), c.darkened(0.1), 6, 5)
		f(at.x + s * 0.05 - 0.008, at.x + s * 0.05 + 0.008, at.y + 0.13, at.y + 0.15, at.z + 0.09, Color("#1f1b20"))


func _ring_flat(at: Vector3, rad: float, col: Color) -> void:
	var pts: Array = []
	for i in 15:
		var a := TAU * i / 14.0
		pts.append(at + Vector3(cos(a) * rad, 0, sin(a) * rad))
	rod(pts, 0.012, col, 4)


func _dough(at: Vector3, i: int) -> void:
	var c: Color = [Color("#d9485f"), Color("#2e8b7a"), Color("#e6b84a"), Color("#5a86b8"), Color("#9a74a8")][i % 5]
	rod([at, at + Vector3(0, 0.24, 0)], 0.006, WOOD_L, 4)
	lathe(at + Vector3(0, 0.2, 0), [[0.07, 0.0], [0.04, 0.13], [0.02, 0.15]], c, 8)
	ell(at + Vector3(0, 0.39, 0), Vector3(0.042, 0.045, 0.04), Color("#f3d6bd"), 8, 6)
	ell(at + Vector3(0, 0.41, -0.008), Vector3(0.045, 0.042, 0.042), Color("#1f1b20"), 8, 5)
	ell(at + Vector3(0, 0.46, 0), Vector3(0.03, 0.02, 0.02), GOLD, 6, 4)


# ---------------------------------------------------------------- 戏台

func _opera() -> void:
	var x0 := 27.2
	var x1 := 36.0
	var zf := -1.5
	var zb := -4.4
	# 台子：木板铺在架子上，前脸围着红布，围到一半缺了一块，钻得进去
	b(x0, x1, STAGE_H - 0.09, STAGE_H, zb, zf, Color("#9b7048"))
	for i in 22:
		f(x0 + i * 0.4, x0 + i * 0.4 + 0.012, STAGE_H - 0.085, STAGE_H - 0.005, zf, WOOD)
	for i in 9:
		var x := x0 + 0.1 + i * 1.075
		b(x - 0.06, x + 0.06, 0.0, STAGE_H - 0.09, zf - 0.2, zf - 0.08, WOOD)
		b(x - 0.05, x + 0.05, 0.0, STAGE_H - 0.09, zb + 0.4, zb + 0.5, WOOD_D)
	for i in 4:
		rod([Vector3(x0 + 0.1 + i * 2.15, 0.1, zf - 0.22), Vector3(x0 + 1.2 + i * 2.15, STAGE_H - 0.15, zf - 0.22)], 0.03, WOOD, 5)
	bx("flat", x0, x1, 0.0, STAGE_H - 0.1, zb + 0.1, zb + 0.12, Color("#1d171c"))
	drape(x0 + 0.02, 29.5, 0.03, STAGE_H - 0.08, zf + 0.02, Color("#a8322c"), 11, 1.0, 0.0, 0.03)
	drape(30.75, x1 - 0.02, 0.03, STAGE_H - 0.08, zf + 0.02, Color("#a8322c"), 24, 1.0, 0.0, 0.03)
	drape(30.5, 30.95, 0.03, STAGE_H - 0.08, zf + 0.05, Color("#8c2a26"), 3, 0.45, 1.0, 0.03)
	b(x0 - 0.02, x1 + 0.02, STAGE_H - 0.1, STAGE_H - 0.02, zf, zf + 0.05, GOLD.darkened(0.15))
	# 台底下漏出来的东西：一只鞋、半串糖葫芦
	b(29.75, 29.95, 0.0, 0.07, zf - 0.5, zf - 0.4, Color("#4a4d5e"))
	# 柱子、栏杆、后幕
	for x in [x0 + 0.25, x1 - 0.25]:
		pole(Vector3(x, STAGE_H, zf - 0.2), 0.13, 2.45, PILLAR, 0.12, 12)
		cyl("c", Vector3(x, STAGE_H, zf - 0.2), 0.19, 0.17, 0.12, 12, Color("#cfc7b5"))
		pole(Vector3(x, STAGE_H, zb + 0.2), 0.12, 2.45, PILLAR, 0.12, 10)
	for i in 2:
		var a: float = [x0 + 0.38, x1 - 1.7][i]
		for y in [STAGE_H + 0.16, STAGE_H + 0.5]:
			b(a, a + 1.32, y, y + 0.05, zf - 0.22, zf - 0.17, PILLAR)
		for k in 6:
			b(a + 0.06 + k * 0.24, a + 0.1 + k * 0.24, STAGE_H, STAGE_H + 0.5, zf - 0.215, zf - 0.175, PILLAR)
	bx(ns("redwall"), x0, x1, STAGE_H, STAGE_H + 2.5, zb - 0.1, zb)
	b(x0 + 2.0, x1 - 2.0, STAGE_H + 0.05, STAGE_H + 2.35, zb, zb + 0.04, Color("#e3c56e"))
	f(x0 + 2.1, x1 - 2.1, STAGE_H + 0.15, STAGE_H + 2.25, zb + 0.04, Color("#2f6f7a"))
	_backdrop((x0 + x1) * 0.5, STAGE_H + 1.2, zb + 0.05)
	for p in [[x0 + 1.12, "出將"], [x1 - 1.12, "入相"]]:
		drape(p[0] - 0.6, p[0] + 0.6, STAGE_H, STAGE_H + 1.75, zb + 0.08, Color("#c8903a"), 6, 1.0, 0.0, 0.04)
		b(p[0] - 0.42, p[0] + 0.42, STAGE_H + 1.86, STAGE_H + 2.2, zb + 0.05, zb + 0.1, Color("#27424c"))
		_label(p[1], Vector3(p[0], STAGE_H + 2.03, zb + 0.115), 0.0056, Color("#f3cf7a"))
	# 一桌二椅，红桌围绣着团花
	b(31.15, 32.05, STAGE_H, STAGE_H + 0.72, -3.75, -3.2, Color("#b8322e"))
	f(31.15, 32.05, STAGE_H + 0.05, STAGE_H + 0.1, -3.2, GOLD)
	f(31.15, 32.05, STAGE_H + 0.6, STAGE_H + 0.64, -3.2, GOLD)
	prism(arc(31.6, STAGE_H + 0.35, 0.2, 0.2, 14, 0.0, TAU - 0.45), -3.2, -3.19, GOLD, Transform3D.IDENTITY, "flat")
	prism(arc(31.6, STAGE_H + 0.35, 0.13, 0.13, 12, 0.0, TAU - 0.5), -3.19, -3.18, Color("#2f6f7a"), Transform3D.IDENTITY, "flat")
	# 檐下的横眉子、大飞檐
	_beam(x0 + 0.1, x1 - 0.1, STAGE_H + 2.3, STAGE_H + 2.68, zf - 0.2)
	for i in 12:
		var x := x0 + 0.5 + i * 0.71
		b(x - 0.08, x + 0.08, STAGE_H + 2.68, STAGE_H + 2.8, zf - 0.4, zf + 0.05, EAVE_G)
	drape(x0 + 0.38, x1 - 0.38, STAGE_H + 1.98, STAGE_H + 2.3, zf - 0.22, Color("#d8a548"), 22, 1.0, 0.0, 0.025)
	_eaves((x0 + x1) * 0.5, x1 - x0 + 1.5, STAGE_H + 2.8, 1.15, zb - 0.4, zf + 0.35, Color("#56524f"), Color("#7d7468"))
	# 台前：条凳、马扎；锣鼓家伙在台侧
	for i in 3:
		bench(26.3 - i * 0.12, 27.0, -1.0 - i * 0.55, 0.4, Color("#8a5f3e"), 0.1)
	bench(33.2, 35.0, -0.92, 0.38, Color("#8a5f3e"), 0.11)
	bench(36.3, 37.6, -1.2, 0.38, Color("#7c5a3e"), 0.11)
	prop("armchair_old", Vector3(30.55, STAGE_H, -3.55), 0.45, 0.86)
	prop("armchair_old", Vector3(32.65, STAGE_H, -3.55), -0.45, 0.86)
	# 两条凳子当中一张茶几，搁着两碗大碗茶
	prop("tea_table_old", Vector3(35.65, 0.0, -1.35), 0.0, 0.8)
	bowl(Vector3(35.5, 0.40, -1.3), 0.07, 0.05, Color("#e8e2d2"), Color("#b5763c"))
	bowl(Vector3(35.8, 0.40, -1.4), 0.07, 0.05, Color("#e8e2d2"), Color("#b5763c"))
	lathe(Vector3(34.6, STAGE_H + 0.45, -3.5), [[0.2, 0.0], [0.28, 0.12], [0.28, 0.3], [0.2, 0.42]], Color("#b8322e"), 14)
	cyl("c", Vector3(34.6, STAGE_H + 0.87, -3.5), 0.21, 0.21, 0.015, 14, Color("#efe0be"))
	legs(34.35, 34.85, -3.7, -3.3, STAGE_H, 0.02, WOOD)
	# 戏码牌：竖在台口
	b(37.95, 38.75, 0.5, 1.75, -1.72, -1.66, Color("#8c2f2b"))
	f(38.0, 38.7, 0.55, 1.7, -1.66, Color("#efe6d2"))
	_label("今日\n闹天宫", Vector3(38.35, 1.16, -1.64), 0.0062, Color("#8c2f2b"))
	legs(38.0, 38.7, -1.76, -1.62, 0.5, 0.025, WOOD)


## 后幕：祥云、一轮日头、海水江崖
func _backdrop(cx: float, cy: float, z: float) -> void:
	ell(Vector3(cx, cy + 0.42, z), Vector3(0.42, 0.42, 0.01), Color("#d9583e"), 20, 6, "flat")
	for i in 5:
		var x := cx - 1.7 + i * 0.85
		for k in 3:
			prism(arc(x, cy - 1.05, 0.5 - k * 0.14, 0.62 - k * 0.17, 10), z + 0.01 + k * 0.004 + (i % 2) * 0.002, z + 0.012 + k * 0.004 + (i % 2) * 0.002, [Color("#e9e0c8"), Color("#3f8f86"), Color("#27566a")][k], Transform3D.IDENTITY, "flat")
	for p in [[-1.35, 0.55, 1.0], [1.3, 0.3, 1.1], [-0.7, 0.0, 0.7], [1.5, 0.8, 0.6]]:
		for k in 3:
			ell(Vector3(cx + p[0] + (k - 1) * 0.22 * p[2], cy + p[1] + (0.07 if k == 1 else 0.0), z + 0.02), Vector3(0.2, 0.12, 0.01) * float(p[2]), Color("#efe0be"), 10, 5, "flat")


## 台上两个角儿：一个花脸武生（背着靠旗），一个青衣甩着水袖；都会晃
func _players() -> void:
	_begin()
	lathe(Vector3.ZERO, [[0.3, 0.0], [0.27, 0.4], [0.2, 0.8], [0.23, 1.15], [0.12, 1.28]], Color("#d9583e"), 12)
	for i in 6:
		f(-0.2 + i * 0.075, -0.16 + i * 0.075, 0.1, 0.7, 0.262 - 0.03 * absf(i - 2.5), GOLD)
	b(-0.24, 0.24, 0.76, 0.86, -0.2, 0.24, Color("#2f6f7a"))
	for s in [-1.0, 1.0]:
		rod([Vector3(s * 0.2, 1.16, 0), Vector3(s * 0.48, 1.2, 0.08), Vector3(s * 0.5, 1.52, 0.12)], 0.075, Color("#d9583e"), 8)
		ell(Vector3(s * 0.5, 1.6, 0.12), Vector3(0.05, 0.06, 0.05), Color("#f0cfb2"), 7, 5)
		for k in 2:
			var bx0 := Vector3(s * 0.1, 1.2, -0.14)
			var tp := Vector3(s * (0.35 + k * 0.32), 2.0 - k * 0.2, -0.2)
			rod([bx0, tp], 0.012, GOLD, 4)
			prism([Vector2(tp.x, tp.y), Vector2(tp.x - s * 0.1, tp.y - 0.34), Vector2(tp.x + s * 0.26, tp.y - 0.26)], -0.21, -0.2, Color("#2f8a78") if k == 0 else GOLD)
	ell(Vector3(0, 1.45, 0.02), Vector3(0.14, 0.16, 0.13), Color("#f2e8da"), 12, 8)
	for s in [-1.0, 1.0]:
		r(Vector3(s * 0.055, 1.47, 0.145), Vector3(0.07, 0.05, 0.01), 0.0, 0.0, s * 0.6, Color("#1f1b20"), "flat")
	r(Vector3(0, 1.46, 0.152), Vector3(0.035, 0.18, 0.01), 0.0, 0.0, 0.0, RED, "flat")
	lathe(Vector3(0, 1.56, 0), [[0.17, 0.0], [0.19, 0.06], [0.12, 0.16], [0.06, 0.24]], GOLD, 12)
	for i in 5:
		ell(Vector3(-0.16 + i * 0.08, 1.7 + 0.04 * (2 - absf(i - 2)), 0.09), Vector3.ONE * 0.035, Color("#d9485f") if i % 2 else Color("#7fc0c4"), 7, 5)
	for s in [-1.0, 1.0]:
		rod([Vector3(s * 0.07, 1.75, -0.02), Vector3(s * 0.2, 2.15, -0.05), Vector3(s * 0.5, 2.36, -0.02), Vector3(s * 0.75, 2.2, 0.02)], 0.018, Color("#8a5a2c"), 5)
	rod([Vector3(0.5, 0.7, 0.2), Vector3(0.5, 2.35, 0.1)], 0.018, Color("#c4483c"), 6)
	hang(Vector3(30.3, STAGE_H, -2.6), 0.3, 0.045)

	_begin()
	lathe(Vector3.ZERO, [[0.32, 0.0], [0.24, 0.5], [0.15, 0.86], [0.18, 1.12], [0.09, 1.24]], Color("#8fc0b4"), 12)
	lathe(Vector3.ZERO, [[0.33, 0.0], [0.31, 0.09]], Color("#efe6d2"), 12)
	b(-0.06, 0.06, 0.3, 0.84, 0.17, 0.25, Color("#d9485f"))
	rod([Vector3(-0.14, 1.12, 0), Vector3(-0.4, 1.0, 0.1), Vector3(-0.52, 1.28, 0.14)], 0.055, Color("#8fc0b4"), 8)
	rod([Vector3(-0.52, 1.28, 0.14), Vector3(-0.72, 1.55, 0.12), Vector3(-0.98, 1.45, 0.1), Vector3(-1.12, 1.1, 0.1), Vector3(-1.02, 0.75, 0.1)], 0.05, Color("#fbf6ea"), 7)
	rod([Vector3(0.14, 1.12, 0), Vector3(0.36, 0.95, 0.12), Vector3(0.6, 1.02, 0.16)], 0.055, Color("#8fc0b4"), 8)
	rod([Vector3(0.6, 1.02, 0.16), Vector3(0.85, 0.92, 0.14), Vector3(0.92, 0.6, 0.12), Vector3(0.78, 0.3, 0.12)], 0.05, Color("#fbf6ea"), 7)
	ell(Vector3(0, 1.38, 0.02), Vector3(0.115, 0.14, 0.11), Color("#f8e3d2"), 12, 8)
	for s in [-1.0, 1.0]:
		ell(Vector3(s * 0.05, 1.37, 0.115), Vector3(0.035, 0.04, 0.012), Color("#e88a86"), 8, 5, "flat")
		r(Vector3(s * 0.048, 1.415, 0.125), Vector3(0.055, 0.014, 0.008), 0.0, 0.0, s * 0.35, Color("#1f1b20"), "flat")
	ell(Vector3(0, 1.46, -0.03), Vector3(0.15, 0.14, 0.13), Color("#1f1b20"), 12, 8)
	for i in 7:
		ell(Vector3(-0.15 + i * 0.05, 1.53 + 0.035 * (3 - absf(i - 3)), 0.07), Vector3.ONE * 0.03, [Color("#7fc0c4"), Color("#f3cf7a"), Color("#d9485f")][i % 3], 7, 5)
	hang(Vector3(33.2, STAGE_H, -2.5), 2.1, 0.05)


# ---------------------------------------------------------------- 庙、远处

func _temple() -> void:
	# 一道红庙墙，墙头是绿琉璃瓦；大殿在后头，两层飞檐
	bx("redwall", -4.0, W + 4.0, 0.0, 2.7, -9.6, -9.2)
	bc("glazed", Vector3(W * 0.5, 2.88, -9.1), Vector3(W + 8.0, 0.1, 0.7), 0.0, 0.5)
	b(-4.0, W + 4.0, 2.62, 2.76, -9.25, -9.05, GOLD.darkened(0.15))
	for x in [13.0, 17.6, 22.2]:
		prism(arch(x, 1.7, 0.0, 1.5), -9.2, -9.16, Color("#d9cdb0"))
		prism(arch(x, 1.35, 0.0, 1.45), -9.16, -9.14, Color("#4a2420"))
	bx("redwall", 12.2, 23.0, 0.0, 5.6, -16.0, -13.0)
	for i in 7:
		pole(Vector3(12.6 + i * 1.67, 0.0, -12.7), 0.2, 5.4, PILLAR, 0.2, 10)
	_beam(12.2, 23.0, 5.0, 5.6, -12.7)
	_eaves(17.6, 14.0, 5.6, 1.6, -17.0, -12.0, Color("#c08a3c"), Color("#4f8570"))
	bx("redwall", 13.8, 21.4, 7.1, 8.0, -16.0, -13.4)
	_beam(13.8, 21.4, 7.5, 8.0, -13.2)
	_eaves(17.6, 10.4, 8.0, 1.9, -16.6, -12.4, Color("#c08a3c"), Color("#4f8570"))
	for x in [9.6, 25.2]:
		_tree(Vector3(x, 0.0, -7.6), 1.6, "huai")
	_tree(Vector3(38.9, 0.0, -5.6), 1.55, "huai")
	# 香炉冒着烟
	lathe(Vector3(17.6, 0.0, -7.4), [[0.5, 0.0], [0.5, 0.1], [0.3, 0.3], [0.62, 0.7], [0.7, 1.15], [0.6, 1.2], [0.62, 1.1]], Color("#54665a"), 16)
	for i in 5:
		rod([Vector3(17.3 + i * 0.15, 1.1, -7.4), Vector3(17.28 + i * 0.16, 1.55, -7.4)], 0.015, RED, 4)


func _far() -> void:
	bx("slab", -10.0, W + 10.0, -0.5, -0.1, -70.0, -9.0)
	# 塔
	var y := 0.0
	for i in 7:
		var rr := 3.0 - i * 0.28
		bx("c", 31.5 - rr, 31.5 + rr, y, y + 2.0, -46.0 - rr, -46.0 + rr, Color("#b98a68"))
		for k in 3:
			bx("glow", 31.5 - rr * 0.6 + k * rr * 0.6 - 0.22, 31.5 - rr * 0.6 + k * rr * 0.6 + 0.22, y + 0.5, y + 1.4, -46.0 + rr, -45.95 + rr, Color("#6a4038"))
		prism([Vector2(31.5 - rr - 0.9, y + 2.2), Vector2(31.5 - rr, y + 2.0), Vector2(31.5 + rr, y + 2.0), Vector2(31.5 + rr + 0.9, y + 2.2), Vector2(31.5 + rr - 0.2, y + 2.6), Vector2(31.5 - rr + 0.2, y + 2.6)], -46.0 - rr, -45.6 + rr, Color("#56524f"))
		y += 2.5
	rod([Vector3(31.5, y, -46.0), Vector3(31.5, y + 2.6, -46.0)], 0.12, GOLD, 6)
	for i in 8:
		var x := -5.0 + i * 6.6
		var h := 5.0 + 2.2 * ((i * 5) % 3)
		bx("plaster_far", x, x + 5.0, 0.0, h, -56.0, -50.0)
		for j in 4:
			for k in int(h / 2.4):
				bx("glass_far", x + 0.5 + j * 1.1, x + 1.1 + j * 1.1, 0.9 + k * 2.4, 2.1 + k * 2.4, -50.0, -49.95, Color(_rng.randf(), _rng.randf(), _rng.randf()))


# ---------------------------------------------------------------- 灯

func _strings() -> void:
	# 立几根杆子，灯笼和小旗子拉成网
	_begin()
	for x in [0.4, 10.1, 16.6, 25.5, 39.4]:
		pole(Vector3(x, 0.0, -3.1), 0.045, 4.2, WOOD_D, 0.04, 7)
	# 灯笼和灯串挂在一根线上：两根线上下错着走，天上就是一团乱麻
	light_string(Vector3(10.1, 4.1, -3.1), Vector3(16.6, 4.1, -3.1), 0.08, 13, ["#ffd98a", "#ffb46a", "#fff0c4"])
	light_string(Vector3(16.6, 4.1, -3.1), Vector3(25.5, 4.1, -3.1), 0.10, 18, ["#ffd98a", "#ff9a7a", "#fff0c4", "#a8e0cc"])
	light_string(Vector3(36.6, 3.6, -1.9), Vector3(39.4, 3.75, -3.0), 0.2, 8, ["#ffd98a", "#fff0c4"])
	# 三角小旗
	for i in 26:
		var t := (i + 0.5) / 26.0
		var x := lerpf(0.4, 10.1, t)
		var y := 4.05 - 0.25 * 4.0 * t * (1.0 - t)
		prism([Vector2(x - 0.12, y), Vector2(x + 0.12, y), Vector2(x, y - 0.26)], -3.12, -3.11, [Color("#d9485f"), Color("#2e8b7a"), Color("#e6b84a"), Color("#efe6d2")][i % 4], Transform3D.IDENTITY, "flat")
	_wire(Vector3(0.4, 4.05, -3.1), Vector3(10.1, 4.05, -3.1), 0.25)
	part("strings", false)
	for i in 4:
		lantern(Vector3(11.5 + i * 1.3, 4.0 - 0.08 * (i % 2), -3.1), 1.0)
	for i in 5:
		lantern(Vector3(18.0 + i * 1.55, 3.95 - 0.12 * (2 - absf(i - 2)), -3.1), 1.0, Color("#c8302a") if i % 2 == 0 else Color("#e0953a"))
	for x in [27.0, 28.6, 34.6, 36.2]:
		lantern(Vector3(x, STAGE_H + 2.72, -1.35), 1.15)
	for x in [4.5, 6.3]:
		lantern(Vector3(x, 2.72, -2.3), 1.1)
	# 风车：插在摊子上，自己转
	var cols := ["#d9485f", "#2e8b7a", "#e6b84a", "#5a86b8"]
	for i in 5:
		_begin()
		for k in 4:
			var a := TAU * k / 4.0
			var d := Vector2(cos(a), sin(a))
			var e := Vector2(-d.y, d.x)
			prism([Vector2.ZERO, d * 0.19, d * 0.14 + e * 0.115], 0.0, 0.008, Color(cols[(k + i) % 4]))
		cyl("c", Vector3(0, -0.012, 0.01), 0.014, 0.014, 0.02, 6, Color("#efe6d2"))
		var n := part("pinwheel", false, Vector3(14.02 + i * 0.44, 1.38 + 0.1 * (i % 2), -1.68))
		_spins.append([n, Vector3.BACK, 2.2 + 0.7 * (i % 3)])
	puff(Vector3(17.6, 1.6, -7.3), 6, 2.6, 0.32, Color("#dcd6cf"), 0.4, 6.0)
	puff(Vector3(12.05, 1.0, -1.9), 3, 0.6, 0.08)


func _season() -> void:
	_begin()
	for i in 6:
		prop("bloom_pink" if i % 2 else "bloom_gold", Vector3(25.0 + (i % 3) * 0.32, 0.0, -2.0 - 0.3 * (i / 3)), 0.4 * i, 1.0)
	_season_nodes.append([part("flowers"), ["spring", "summer"]])


func _lights() -> void:
	_add_lamp(Vector3(5.4, 2.4, -1.6), Color(1.0, 0.62, 0.36), 4.6, 1.4)
	_add_lamp(Vector3(9.4, 2.6, -1.8), Color(1.0, 0.8, 0.52), 3.6, 1.1)
	_add_lamp(Vector3(11.75, 1.95, -1.1), Color(1.0, 0.8, 0.5), 3.4, 1.4)
	_add_lamp(Vector3(14.9, 1.95, -1.2), Color(1.0, 0.82, 0.54), 3.6, 1.4)
	_add_lamp(Vector3(18.4, 2.1, -1.3), Color(1.0, 0.78, 0.48), 4.4, 1.5)
	_add_lamp(Vector3(20.6, 2.1, -1.3), Color(1.0, 0.78, 0.48), 4.4, 1.5)
	_add_lamp(Vector3(23.9, 1.95, -1.2), Color(1.0, 0.8, 0.5), 3.2, 1.4)
	_flood(Vector3(17.6, 3.6, -6.0), Color(1.0, 0.66, 0.4), 8.8, 1.3)
	_add_lamp(Vector3(29.6, 3.2, -2.2), Color(1.0, 0.82, 0.54), 4.6, 1.6, 0.75)
	_add_lamp(Vector3(33.6, 3.2, -2.2), Color(1.0, 0.82, 0.54), 4.6, 1.6, 0.75)
	_add_lamp(Vector3(31.6, 1.7, 0.2), Color(1.0, 0.78, 0.5), 3.4, 1.0)
	_flood(Vector3(38.0, 2.9, -1.4), Color(1.0, 0.8, 0.52), 5.4, 1.2)
	for x in [2.2, 7.4, 13.3, 16.6, 22.2, 26.4, 36.0]:  # 摊子和摊子当中，人走过去别掉进黑里
		_flood(Vector3(x, 3.4, 0.2), Color(1.0, 0.8, 0.54), 5.6, 1.1)
	(_mat("glass_far") as ShaderMaterial).set_shader_parameter("lit_chance", 0.6)
