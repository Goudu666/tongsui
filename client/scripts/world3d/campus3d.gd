extends "res://scripts/world3d/shore3d.gd"
## 大学校园（content/maps/campus.yaml，宽 35 米）：过了桥、大学那道门里头。左半边是一条银杏道，右半边是老教学楼剖开的两间屋。
##   0..5 门里的草坪（石像、停着的自行车），5..11 银杏道（正对着走道往里去，尽头是带钟楼的主楼），11..14.6 长椅和石头，
##   14.8..23.8 阶梯教室（黑板在左，座位一级一级往右边高上去），24.2..32 研究所的实验室，32..35 楼头爬着藤的墙。
## 银杏四季：春天嫩绿，夏天浓绿，秋天满树满地的金黄，冬天只剩枝子压着雪。树用 MultiMesh 摆（shore3d.grove）。
## 两间屋的后墙开着大窗，窗外站着银杏：秋天坐在教室里也看得见一窗的黄。

const LANE := 8.0                ## 银杏道当中
const HALL_L := 14.8             ## 阶梯教室左墙
const HALL_R := 23.8
const LAB_R := 32.0
const BACK_Z := -4.7             ## 两间屋的后墙
const CEIL := 4.15
const STONE := Color("#cfc6b4")
const STONE_D := Color("#a89d8a")
const OAK := Color("#8a5c3a")
const OAK_D := Color("#54382a")
const SEAT := Color("#b98652")
const BOARD := Color("#2c5348")
const COPPER := Color("#6fa394")
const LEAVES := {
	"spring": ["#5b8a3c", "#b6cf5a"], "summer": ["#2c6a3e", "#7cab48"],
	"autumn": ["#de9616", "#ffdc44"], "winter": ["#4c4a48", "#7c776a"],
}
const FALLEN := ["#ffd84a", "#f4b92c", "#e09a1e", "#ffe588"]
## 银杏叶：一把小扇子，一米大
const FAN := [Vector3(0, 0, 0.5), Vector3(-0.5, 0, -0.12), Vector3(-0.08, 0, -0.42), Vector3(0, 0, 0.5), Vector3(0.08, 0, -0.42), Vector3(0.5, 0, -0.12)]

var _leaf: ShaderMaterial
var _groves: Array = []
var _litter: Array = []
var _drift: CPUParticles3D


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 1919
	look = p_look
	_base_mats()
	extra_mats.merge({
		"flag": [2, "#b7ab98", "#8a7f70", Vector2(0.8, 0.5), 0.9, 1.0, 0.45, 0.14, 0.0],
		"lane": [2, "#b3a792", "#857a6b", Vector2(0.42, 0.42), 0.9, 1.0, 0.35, 0.12, 0.0],
		"lawn": [6, "#7da04e", "#000000", Vector2.ONE, 0.98, 1.0, 0.0, 0.22, 0.0],
		"ashlar": [2, "#c9bfac", "#9c917e", Vector2(0.9, 0.42), 0.9, 0.7, 0.4, 0.1, 0.0],
		"cream": [6, "#e9e1cc", "#000000", Vector2.ONE, 0.9, 0.2, 0.1, 0.03, 0.0],
		"wain": [6, "#6f9484", "#000000", Vector2.ONE, 0.8, 0.2, 0.1, 0.03, 0.0],
		"boards": [10, "#a3714a", "#7c5334", Vector2(0.16, 1.0), 0.5, 0.5, 0.05, 0.12, 0.0],
		"tile_lab": [2, "#d8d6c8", "#a9a89c", Vector2(0.4, 0.4), 0.5, 0.6, 0.1, 0.05, 0.0],
	})
	for room: Array in [[HALL_L, HALL_R], [HALL_R, LAB_R]]:
		open_dry.append(_dry_lo.size())
		_dry(Vector3(room[0], -0.05, BACK_Z - 0.4), Vector3(room[1], CEIL, 1.0))
	_begin()
	_ground()
	part("ground")
	_begin()
	_main_building(-41.0)
	_wing(-11.0, -31.0)
	part("far", false)
	_trees()
	_fallen()
	_begin()
	_lawn_things()
	part("lawn")
	_begin()
	_shell()
	part("shell")
	_begin()
	_hall()
	part("hall")
	_begin()
	_lab()
	part("lab")
	_ivy(HALL_L - 0.3, -1.0, [[-1.4, 3.9, 0.5, 0.55], [-2.0, 3.5, 0.6, 0.6], [-2.7, 3.7, 0.6, 0.7], [-3.5, 3.2, 0.6, 0.7], [-4.3, 3.6, 0.6, 0.9], [-4.5, 2.3, 0.45, 0.8], [-4.6, 1.2, 0.4, 0.8]])
	_ivy(LAB_R + 0.5, 1.0, [[-2.9, 3.9, 0.5, 0.6], [-3.5, 3.3, 0.6, 0.8], [-4.3, 2.8, 0.6, 1.0], [-4.5, 1.4, 0.5, 1.0], [-3.6, 4.4, 0.8, 0.5]])
	_begin()
	_east()
	part("east")
	_lights()
	sparrows(Vector3(3.8, 0.0, -1.4), 5, 0.9)
	pigeons(Vector3(LANE, 7.0, -26.0), 8, 7.0)
	set_look(look)
	_props_in(["winter"], [["snow_heap", Vector3(4.6, 0, -1.8), 0.0, 0.7], ["snowman", Vector3(1.9, 0, -3.1), 0.2, 0.95], ["snow_bank", Vector3(13.6, 0, -2.4), 0.0, 0.6]], [[2.0, 10.4, 0.4]])
	set_season(season)


func _ground() -> void:
	bx("flag", -14.0, HALL_L, -0.12, 0.0, -2.1, 1.2)
	bx("flag", LAB_R, 50.0, -0.12, 0.0, -2.1, 1.2)
	kerb_road(-14.0, HALL_L, 1.2)
	kerb_road(LAB_R, 50.0, 1.2)
	bx("lawn", -60.0, 90.0, -0.4, -0.02, -60.0, -2.1)
	bx("lane", LANE - 1.7, LANE + 1.7, -0.3, 0.0, -33.0, -2.1)
	bx("flag", LANE - 9.0, LANE + 9.0, -0.3, 0.004, -41.5, -33.0)
	for s: float in [-1.0, 1.0]:
		b(LANE + s * 1.78 - 0.08, LANE + s * 1.78 + 0.08, -0.1, 0.09, -33.0, -2.15, STONE)
	# 横着的一条小路，往教学楼后头绕
	bx("lane", -20.0, LANE - 1.7, -0.3, -0.005, -9.4, -8.2)
	bx("lane", LANE + 1.7, HALL_L + 1.0, -0.3, -0.005, -9.4, -8.2)
	_tufts(-1.0, 5.9, -2.6, -2.2, 26, 0.13)
	_tufts(10.0, 14.4, -2.6, -2.2, 18, 0.13)
	_tufts(-6.0, 4.6, -7.6, -2.8, 40, 0.15)


# ---------------------------------------------------------------- 银杏

## 一棵银杏：一根直的主干，枝子斜着往上长，一层比一层短，收成个尖塔。whorls 几层，leafy 叶子多密
func _ginkgo(salt: int, whorls: int, leafy: float, far: bool) -> Dictionary:
	_rng.seed = salt
	var bark := Color("#6a5748")
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.tube_into(wood, PackedVector3Array([Vector3.ZERO, Vector3(0.03, 1.6, 0.02), Vector3(-0.04, 3.8, 0.0), Vector3(0.02, 6.4, 0.0)]), 0.18, 8 if not far else 6, 0.03, bark)
	var puffs: Array = []
	var limbs: Array = [[PackedVector3Array([Vector3(-0.04, 3.8, 0.0), Vector3(0.02, 6.4, 0.0)]), 0.09, 0.03]]
	for j in whorls:
		var t := float(j) / (whorls - 1)
		var y := lerpf(2.15, 5.4, t)
		var reach := lerpf(1.75, 0.75, pow(t, 1.3)) * (0.86 if j == 0 else 1.0)
		var n := 5 if j < 2 else 4
		for i in n:
			var a := TAU * i / n + j * 0.7 + _rng.randf_range(-0.25, 0.25)
			var d := Vector3(cos(a), 0, sin(a) * 0.86)
			var root := Vector3(0, y, 0)
			var tip := root + d * reach * _rng.randf_range(0.88, 1.1) + Vector3(0, reach * _rng.randf_range(0.42, 0.66), 0)
			Kit.tube_into(wood, PackedVector3Array([root, root.lerp(tip, 0.5) - Vector3(0, 0.08, 0), tip]), lerpf(0.06, 0.035, t), 5 if not far else 4, 0.012, bark)
			limbs.append([PackedVector3Array([root.lerp(tip, 0.25), root.lerp(tip, 0.5) - Vector3(0, 0.08, 0), tip]), lerpf(0.05, 0.03, t), 0.014])
			puffs.append([tip, lerpf(0.62, 0.46, t)])
			if not far or j % 2 == 0:
				puffs.append([root.lerp(tip, 0.58) + Vector3(0, 0.22, 0), lerpf(0.58, 0.44, t)])
	puffs.append([Vector3(0, 6.15, 0), 0.52])
	puffs.append([Vector3(0.05, 6.75, 0), 0.34])
	var crown := SurfaceTool.new()
	crown.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shade: SurfaceTool = null
	if not far:
		shade = SurfaceTool.new()
		shade.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Array in puffs:
		var rr: float = p[1] * _rng.randf_range(0.92, 1.12)
		_crown(crown, p[0], Vector3(rr * 1.1, rr * 0.8, rr), int(27 * leafy), 0.60 if not far else 0.76, shade, far, 0.62 if not far else 0.8)
	return {"wood": wood.commit(), "crown": crown.commit(), "shade": shade.commit() if shade != null else null, "limbs": limbs}


func _trees() -> void:
	_leaf = ShaderMaterial.new()
	_leaf.shader = FOLIAGE
	var near_kits := [_ginkgo(5, 5, 1.0, false), _ginkgo(12, 5, 1.0, false)]
	var far_kits := [_ginkgo(31, 4, 0.55, true), _ginkgo(47, 4, 0.55, true)]
	var near: Array = []
	var deep: Array = []
	for i in 8:
		var z := -3.5 - i * 3.9
		for s: float in [-1.0, 1.0]:
			var at := Vector3(LANE + s * (3.3 + _rng.randf_range(-0.12, 0.12)), 0, z + _rng.randf_range(-0.2, 0.2))
			(near if i < 3 else deep).append([at, _rng.randf_range(0.94, 1.1), _rng.randf() * TAU, i % 2])
	near.append([Vector3(0.6, 0, -4.4), 0.95, 1.0, 1])
	near.append([Vector3(33.9, 0, -3.6), 0.9, 2.0, 0])
	# 教学楼窗外的一排、草坪深处零零星星的几棵
	for k: Array in [[16.6, -9.6, 0.95], [20.2, -8.6, 1.05], [23.6, -10.2, 1.0], [27.4, -8.8, 1.0], [30.8, -9.8, 0.95],
			[-4.2, -9.6, 1.0], [-9.0, -14.0, 1.1], [-3.2, -20.0, 1.15], [36.6, -10.5, 1.05], [40.6, -14.0, 1.1]]:
		deep.append([Vector3(k[0], 0, k[1]), k[2], _rng.randf() * TAU, int(k[1]) % 2 + 1 if int(k[1]) % 2 < 0 else 0])
	for set_of: Array in [["ginkgo", near, near_kits, true], ["ginkgo_deep", deep, far_kits, false]]:
		var pieces := [["wood", "wood", _mat("c")], ["leaf", "crown", _leaf]]
		if set_of[3]:
			pieces.append(["leaf", "shade", _leaf])
		_groves.append(grove(set_of[0], set_of[1], set_of[2], pieces, set_of[3]))
		var bare: Array = []        # 冬天的细枝：照每一棵摆好的样子长，整排并成一个网格
		for t: Array in set_of[1]:
			if (t[0] as Vector3).z < -15.0:
				continue
			var xf := Transform3D(Basis(Vector3.UP, float(t[2]) * 0.35).scaled(Vector3.ONE * float(t[1])), t[0])      # 和 grove 里摆树的转法一样
			for l: Array in (set_of[2] as Array)[t[3]].limbs:
				bare.append([xf * (l[0] as PackedVector3Array), l[1], l[2]])
		Twigs.grow(self, bare, 0.8, "ginkgo")


## 落了一地：树底下先铺一整片黄（大块的色），上头再撒一层一片一片的
func _fallen() -> void:
	var gold := Node3D.new()
	gold.name = "gold"
	add_child(gold)
	_begin()
	for i in 12:
		for s: float in [-1.0, 1.0]:
			_patch(Vector3(LANE + s * 3.6, 0.004 + 0.0006 * (i % 5), -3.5 - i * 3.0), 2.5, 2.1, Color("#eeb22e") if i % 2 else Color("#f6c23a"), 18, 0.16)
	for i in 9:        # 道两边扫不过来的，往当中漫
		_patch(Vector3(LANE + (1.25 if i % 2 else -1.25), 0.0105, -3.4 - i * 3.3), 0.85, 1.7, Color("#f3bd36"), 18, 0.24)
	for k: Array in [[0.7, -4.0, 2.1, 1.3], [12.7, -3.1, 1.7, 0.7], [33.9, -3.3, 1.6, 1.0], [16.6, -9.2, 2.4, 1.8], [20.2, -8.4, 2.4, 1.8], [27.4, -8.6, 2.6, 1.8], [-4.2, -9.6, 2.4, 2.0]]:
		_patch(Vector3(k[0], 0.004, k[1]), k[2], k[3], Color("#f2ba34"), 18, 0.18)
	part_in(gold, "patches")
	_season_nodes.append([gold, ["autumn"]])
	var spots: Array = []
	for i in 900:      # 道当中：两边多，中间踩出一条来
		var side := _rng.randf_range(-1.0, 1.0)
		spots.append(Vector3(LANE + signf(side) * pow(absf(side), 0.45) * 1.75, 0.013, -2.0 - pow(_rng.randf(), 1.5) * 24.0))
	for i in 420:      # 走道靠里的那一条，归成几片
		var at := Vector2([1.2, 4.9, 11.2, 13.0, 34.0][i % 5], [-1.75, -1.6, -1.6, -1.75, -1.7][i % 5])
		spots.append(Vector3(at.x + _rng.randfn(0.0, 0.85), 0.013, clampf(at.y + _rng.randfn(0.0, 0.36), -2.1, 1.1)))
	for i in 110:       # 椅子上、石头上也有
		spots.append(Vector3(_rng.randf_range(-1.0, 14.0), 0.013, _rng.randf_range(-1.2, 1.3)))
	_litter = litter(spots, FAN, 0.085, 0.145)
	_drift = drift(Vector3(7.0, 5.0, -3.4), Vector3(8.5, 0.8, 4.6), 60, Vector2(0.085, 0.065))


# ---------------------------------------------------------------- 主楼

## 银杏道尽头的主楼：三层红砖，当中一座门廊、四根白柱子，顶上一截钟楼，铜绿的尖顶
func _main_building(z: float) -> void:
	var c := LANE
	var brick := "brick"
	bx(brick, c - 17.0, c + 17.0, 0.0, 10.6, z - 10.0, z)
	b(c - 17.2, c + 17.2, 0.0, 1.1, z - 0.2, z + 0.25, STONE_D)
	for y: float in [3.95, 7.3]:
		b(c - 17.05, c + 17.05, y, y + 0.26, z - 0.1, z + 0.16, STONE)
	b(c - 17.4, c + 17.4, 10.6, 11.05, z - 10.2, z + 0.45, STONE)
	# 坡顶
	prism([Vector2(c - 17.6, 11.05), Vector2(c - 14.6, 13.9), Vector2(c + 14.6, 13.9), Vector2(c + 17.6, 11.05)], z - 9.0, z + 0.2, Color("#4d6f68"))
	for i in 11:
		var x := c - 15.0 + i * 3.0
		if absf(x - c) < 3.4:
			continue
		for y: float in [1.55, 4.75, 8.0]:
			b(x - 0.72, x + 0.72, y - 0.14, y + 2.1, z, z + 0.07, STONE)
			bx("hearth", x - 0.55, x + 0.55, y, y + 1.95, z + 0.07, z + 0.09)
			f(x - 0.04, x + 0.04, y, y + 1.95, z + 0.10, STONE)
			f(x - 0.55, x + 0.55, y + 1.2, y + 1.28, z + 0.10, STONE)
		if i % 2 == 0 and i > 0 and i < 10:     # 老虎窗
			prism([Vector2(x - 0.8, 11.6), Vector2(x + 0.8, 11.6), Vector2(x + 0.8, 12.6), Vector2(x, 13.3), Vector2(x - 0.8, 12.6)], z - 1.5, z + 0.5, STONE)
			bx("hearth", x - 0.45, x + 0.45, 11.8, 12.6, z + 0.5, z + 0.52)
	# 当中凸出来的一截
	bx(brick, c - 4.4, c + 4.4, 0.0, 12.2, z, z + 1.4)
	for x: float in [c - 4.4, c + 4.0]:
		b(x, x + 0.4, 0.0, 12.2, z + 1.4, z + 1.55, STONE)
	prism([Vector2(c - 4.9, 12.2), Vector2(c + 4.9, 12.2), Vector2(c, 14.9)], z - 2.0, z + 1.8, STONE)
	prism([Vector2(c - 3.9, 12.5), Vector2(c + 3.9, 12.5), Vector2(c, 14.5)], z + 1.8, z + 1.84, Color("#a8483c"), Transform3D.IDENTITY, "flat")
	for x: float in [c - 2.6, c, c + 2.6]:
		for y: float in [5.1, 8.5]:
			b(x - 0.85, x + 0.85, y - 0.15, y + 2.4, z + 1.4, z + 1.48, STONE)
			bx("hearth", x - 0.66, x + 0.66, y, y + 2.2, z + 1.48, z + 1.5)
			f(x - 0.04, x + 0.04, y, y + 2.2, z + 1.51, STONE)
	# 门廊
	b(c - 4.2, c + 4.2, 3.9, 4.6, z + 1.4, z + 4.0, STONE)
	for k in 5:
		b(c - 4.3 - k * 0.22, c + 4.3 + k * 0.22, 0.0, 0.9 - k * 0.18, z + 1.4, z + 4.2 + k * 0.4, STONE.darkened(0.03 * k))
	for x: float in [c - 3.6, c - 1.4, c + 1.4, c + 3.6]:
		cyl("c", Vector3(x, 0.9, z + 3.5), 0.33, 0.27, 3.0, 12, Color("#ece4d2"))
	bx("hearth", c - 0.95, c + 0.95, 0.9, 3.5, z + 1.41, z + 1.44)
	# 钟楼
	bx(brick, c - 1.75, c + 1.75, 12.0, 16.6, z - 3.4, z + 0.2)
	b(c - 1.95, c + 1.95, 16.6, 17.0, z - 3.6, z + 0.4, STONE)
	cyl("c", Vector3(c, 15.0, z + 0.22), 1.18, 1.18, 0.02, 20, STONE)
	prism(arc(c, 15.0, 1.2, 1.2, 24, 0.0, TAU - 0.26), z + 0.2, z + 0.34, STONE)
	prism(arc(c, 15.0, 1.0, 1.0, 24, 0.0, TAU - 0.26), z + 0.34, z + 0.38, Color("#fbf3dc"), Transform3D.IDENTITY, "glow")
	r(Vector3(c, 15.36, z + 0.41), Vector3(0.12, 0.76, 0.02), 0.0, 0.0, 0.0, OAK_D, "flat")
	r(Vector3(c + 0.26, 14.88, z + 0.41), Vector3(0.62, 0.12, 0.02), 0.0, 0.0, -0.45, OAK_D, "flat")
	lathe(Vector3(c, 17.0, z - 1.6), [[2.5, 0.0], [2.2, 0.35], [1.1, 1.6], [0.35, 3.0], [0.06, 4.4]], COPPER, 4)


## 草坪左头深处的一排老楼，只看得见上半截
func _wing(x1: float, z: float) -> void:
	bx("brick", x1 - 16.0, x1, 0.0, 7.4, z - 8.0, z)
	b(x1 - 16.2, x1 + 0.2, 7.4, 7.8, z - 8.2, z + 0.3, STONE)
	prism([Vector2(x1 - 16.4, 7.8), Vector2(x1 - 14.0, 9.9), Vector2(x1 - 2.4, 9.9), Vector2(x1 + 0.4, 7.8)], z - 7.0, z + 0.2, Color("#4d6f68"))
	for i in 6:
		for y: float in [1.2, 4.5]:
			var x := x1 - 1.6 - i * 2.5
			bx("hearth", x - 0.5, x + 0.5, y, y + 1.8, z + 0.02, z + 0.05)
			b(x - 0.65, x + 0.65, y - 0.14, y, z, z + 0.12, STONE)


# ---------------------------------------------------------------- 草坪边上

func _lawn_things() -> void:
	# 进来的那道门：两根石头柱子，一块校牌
	for p: Array in [[-1.5, -2.35], [0.15, -2.35]]:
		b(p[0] - 0.34, p[0] + 0.34, 0.0, 0.3, p[1] - 0.34, p[1] + 0.34, STONE_D)
		bx("ashlar", p[0] - 0.28, p[0] + 0.28, 0.3, 2.9, p[1] - 0.28, p[1] + 0.28)
		b(p[0] - 0.36, p[0] + 0.36, 2.9, 3.04, p[1] - 0.36, p[1] + 0.36, STONE)
		ell(Vector3(p[0], 3.26, p[1]), Vector3.ONE * 0.19, Color("#fff1cf"), 12, 8, "glow")
	f(-0.02, 0.32, 0.72, 2.62, -2.066, Color("#f4eee0"))
	_label("滨\n河\n大\n学", Vector3(0.15, 1.67, -2.055), 0.0082, Color("#8a2a20"))
	# 一溜停着的自行车
	for i in 4:
		_bike(Vector3(1.75 + i * 0.42, 0.0, -2.5 - 0.05 * (i % 2)), 1.15 + 0.06 * sin(i * 2.0), false, ["sign_green", "metal", "sign_red", "metal"][i])
	# 石像：一块方座子，上头半身像
	b(3.98, 4.82, 0.0, 0.16, -3.42, -2.58, STONE_D)
	bx("ashlar", 4.1, 4.7, 0.16, 1.32, -3.3, -2.7)
	b(4.04, 4.76, 1.32, 1.42, -3.36, -2.64, STONE)
	prop("bust", Vector3(4.4, 1.42, -3.0), 0.12, 1.5)
	f(4.2, 4.6, 0.62, 0.96, -2.694, BRASS)
	# 银杏底下的长椅、一摞书
	_bench(Vector3(12.5, 0, -1.9))
	book_pile(Vector3(13.2, 0.475, -1.86), ["#8c3f3a", "#2f6b62", "#d8cba8"], 0.24, 0.17)
	# 刻着字的石头
	_boulder(Vector3(10.05, 0.0, -2.5), Vector3(0.62, 0.42, 0.3), Color("#b9b2a4"), Color("#cdc6b8"), Color("#8d8578"))
	# 海报栏：讲座、招新、舞会
	for x: float in [13.7, 14.55]:
		pole(Vector3(x, 0, -2.45), 0.035, 1.95, IRON, 0.035, 6)
	b(13.62, 14.63, 0.95, 1.85, -2.48, -2.43, OAK)
	b(13.56, 14.69, 1.85, 1.92, -2.6, -2.32, OAK_D)
	var cols := ["#d9485f", "#f0d9a0", "#2e8b7a", "#f4eee1", "#e6a23c"]
	for i in 5:
		var x := 13.7 + (i % 3) * 0.31
		var y := 1.03 if i < 3 else 1.45
		f(x, x + 0.25, y, y + (0.36 if i % 2 else 0.31), -2.425 + 0.002 * i, Color(cols[i]))


func _bench(at: Vector3) -> void:
	for s: float in [-0.72, 0.72]:
		b(at.x + s - 0.05, at.x + s + 0.05, 0.0, 0.44, at.z - 0.24, at.z + 0.2, IRON)
		b(at.x + s - 0.04, at.x + s + 0.04, 0.44, 0.92, at.z - 0.28, at.z - 0.22, IRON)
	for i in 4:
		b(at.x - 0.9, at.x + 0.9, 0.44, 0.475, at.z - 0.20 + i * 0.105, at.z - 0.115 + i * 0.105, SEAT)
	for i in 3:
		b(at.x - 0.9, at.x + 0.9, 0.58 + i * 0.13, 0.67 + i * 0.13, at.z - 0.22, at.z - 0.19, SEAT)


# ---------------------------------------------------------------- 老教学楼的壳子

func _shell() -> void:
	# 二楼的外墙压在两间屋顶上；一楼敞着
	upper_floors("brick", HALL_L - 0.3, LAB_R + 0.3, CEIL + 0.25, 1, -1.05, BACK_Z - 0.2, 1.3, 2.2, 0.55, CEIL + 0.25)
	b(HALL_L - 0.4, LAB_R + 0.4, CEIL, CEIL + 0.27, -1.1, -0.9, STONE)
	bx("cream", HALL_L, LAB_R, CEIL - 0.02, CEIL + 0.02, BACK_Z, -1.05)
	bx("boards", HALL_L, HALL_R, -0.05, 0.0, BACK_Z, 1.2)
	bx("tile_lab", HALL_R, LAB_R, -0.05, 0.0, BACK_Z, 1.2)
	slab_cut(HALL_L, LAB_R, 1.2)
	bx("cellar", HALL_L - 0.02, LAB_R + 0.02, -2.2, -0.23, -1.9, 1.46)   # 和外头的马路接上，不然接缝里漏天
	# 后墙：阶梯教室三扇拱窗，实验室两扇宽窗
	var holes: Array = [Rect2(19.7, 1.75, 1.05, 1.9), Rect2(21.2, 1.95, 1.05, 1.7), Rect2(22.55, 2.1, 0.85, 1.55),
		Rect2(26.35, 1.2, 1.7, 2.2), Rect2(28.5, 1.2, 1.7, 2.2)]
	wall("cream", HALL_L, LAB_R, 0.0, CEIL, BACK_Z, 0.32, holes)
	for h: Rect2 in holes:
		var x0 := h.position.x
		var x1 := h.end.x
		var za := BACK_Z - 0.12
		for k in 4:
			var x := lerpf(x0, x1, k / 3.0)
			b(x - 0.022, x + 0.022, h.position.y, h.end.y, za - 0.05, za, OAK)
		for y: float in [h.position.y, h.position.y + h.size.y * 0.42, h.position.y + h.size.y * 0.78, h.end.y]:
			b(x0, x1, y - 0.02, y + 0.02, za - 0.05, za, OAK)
		b(x0 - 0.1, x1 + 0.1, h.position.y - 0.08, h.position.y, BACK_Z, BACK_Z + 0.2, STONE)
	# 西墙朝着银杏道：两扇石头框的窗，夜里亮着
	for z: float in [-3.6, -2.0]:
		b(HALL_L - 0.36, HALL_L - 0.28, 1.0, 2.7, z - 0.52, z + 0.52, STONE)
		bx("hearth", HALL_L - 0.38, HALL_L - 0.35, 1.1, 2.6, z - 0.42, z + 0.42)
		b(HALL_L - 0.40, HALL_L - 0.36, 1.1, 2.6, z - 0.02, z + 0.02, STONE)
		b(HALL_L - 0.40, HALL_L - 0.36, 2.06, 2.10, z - 0.42, z + 0.42, STONE)
	# 横头三道墙：人走的那一截留着门洞，过梁只到人身后
	for w: Array in [[HALL_L - 0.3, HALL_L, "brick", "cream"], [HALL_R - 0.1, HALL_R + 0.1, "cream", "cream"], [LAB_R, LAB_R + 0.3, "cream", "brick"]]:
		bx(ns(w[2]), w[0], (w[0] + w[1]) * 0.5, 0.0, CEIL, BACK_Z - 0.3, -1.0)
		bx(ns(w[3]), (w[0] + w[1]) * 0.5, w[1], 0.0, CEIL, BACK_Z - 0.3, -1.0)
		b(w[0] - 0.05, w[1] + 0.05, 0.0, 2.72, -1.06, -0.94, OAK_D)
	for seg: Array in [[HALL_L, 19.4], [HALL_R + 0.1, LAB_R]]:
		bx("wain", seg[0], seg[1], 0.0, 1.0, BACK_Z, BACK_Z + 0.015)
		b(seg[0], seg[1], 1.0, 1.05, BACK_Z, BACK_Z + 0.03, OAK)


# ---------------------------------------------------------------- 阶梯教室

func _hall() -> void:
	# 讲台、上下两块推拉黑板
	b(15.0, 19.0, 0.0, 0.16, BACK_Z, BACK_Z + 1.35, OAK)
	for p: Array in [[15.25, 18.65, 1.0, 2.3, 0.03], [15.45, 18.85, 2.42, 3.62, 0.09]]:
		b(p[0] - 0.05, p[1] + 0.05, p[2] - 0.05, p[3] + 0.05, BACK_Z, BACK_Z + p[4], OAK_D)
		f(p[0], p[1], p[2], p[3], BACK_Z + p[4], BOARD)
	b(15.2, 18.7, 0.9, 0.95, BACK_Z, BACK_Z + 0.14, OAK)
	_chalk(15.4, 1.12, BACK_Z + 0.042)
	_label("银杏纲，银杏目\n一亿七千万年", Vector3(16.95, 3.05, BACK_Z + 0.1), 0.0068, Color("#e9efe4"))
	# 黑板上画的一片叶子
	var at := Vector2(18.42, 3.0)
	prism([at + Vector2(0, -0.3), at + Vector2(0.36, 0.12), at + Vector2(0.2, 0.32), at + Vector2(0.03, 0.2), at + Vector2(-0.03, 0.2), at + Vector2(-0.2, 0.32), at + Vector2(-0.36, 0.12)], BACK_Z + 0.098, BACK_Z + 0.1, Color("#f3cf5a"), Transform3D.IDENTITY, "flat")
	# 讲桌：书、搪瓷缸子
	bx("c", 16.5, 17.7, 0.16, 1.08, BACK_Z + 0.75, BACK_Z + 1.25, OAK)
	b(16.42, 17.78, 1.08, 1.13, BACK_Z + 0.68, BACK_Z + 1.32, OAK_D)
	f(16.62, 17.58, 0.3, 0.96, BACK_Z + 1.25, OAK.lightened(0.10))
	book_pile(Vector3(16.75, 1.13, BACK_Z + 0.95), ["#8c3f3a", "#3c4f73", "#d8cba8"])
	lathe(Vector3(17.5, 1.13, BACK_Z + 0.95), [[0.045, 0.0], [0.05, 0.1]], Color("#f2efe6"), 10)
	prop("board_stand", Vector3(15.25, 0.0, -2.75), 0.7, 0.95)
	_clock(19.25, 3.3)
	# 一级一级高上去：头两排在平地上，后三排各抬一截
	for i in 5:
		var x := 19.55 + i * 0.84
		var y := maxf(0.0, (i - 1) * 0.24)
		if y > 0.0:
			b(x - 0.36, HALL_R - 0.1, 0.0, y, BACK_Z, -1.6, OAK.darkened(0.06 * (i % 2)))
			b(x - 0.38, x - 0.33, y - 0.03, y + 0.012, BACK_Z, -1.58, OAK_D)
		_row(x, y)
	# 过道扶手
	rod([Vector3(20.95, 0.24, -1.62), Vector3(20.95, 1.05, -1.62), Vector3(23.5, 1.85, -1.62), Vector3(23.5, 0.8, -1.62)], 0.024, IRON, 6)
	rod([Vector3(22.2, 0.5, -1.62), Vector3(22.2, 1.44, -1.62)], 0.018, IRON, 5)
	# 后头坐着几个听课的
	for k: Array in [[21.4, 0.24, -3.5, "#5f7484"], [22.24, 0.48, -2.7, "#8c5f4c"], [23.08, 0.72, -3.6, "#54705f"]]:
		person("ride", Vector3(k[0] + 0.12, k[1], k[2]), 1.72, Color(str(k[3])), 0.0, -1)
	# 吊灯
	for x: float in [16.4, 18.6, 20.8, 22.8]:
		bulb(x, 3.25, CEIL, -2.4, Color("#3f6f62"))


## 一排连着的桌子和翻板椅，人脸朝左（朝黑板）
func _row(x: float, y: float) -> void:
	var z0 := BACK_Z + 0.15
	var z1 := -1.72
	b(x - 0.33, x - 0.29, y, y + 0.72, z0, z1, OAK)                       # 桌子的前挡板
	b(x - 0.35, x + 0.01, y + 0.735, y + 0.77, z0, z1, SEAT)
	b(x + 0.12, x + 0.44, y + 0.42, y + 0.46, z0, z1, SEAT)
	b(x + 0.44, x + 0.48, y + 0.44, y + 0.86, z0, z1, OAK)
	for z: float in [z0 + 0.03, (z0 + z1) * 0.5, z1 - 0.03]:
		b(x + 0.24, x + 0.3, y, y + 0.42, z - 0.03, z + 0.03, IRON)
		b(x - 0.29, x - 0.02, y + 0.68, y + 0.72, z - 0.02, z + 0.02, IRON)
	for k in 2:     # 摊着的本子
		r(Vector3(x - 0.17, y + 0.777, lerpf(z0, z1, 0.32 + 0.36 * k)), Vector3(0.2, 0.012, 0.28), 0.1 * k, 0.0, 0.0, PAPER_C, "flat")


## 一黑板的算式：一行一行的粉笔道，当中画着一条曲线
func _chalk(x: float, y: float, z: float) -> void:
	var pale := Color("#dfe8dc")
	var top := y + 1.02
	for k in 4:
		var w := [0.95, 0.72, 1.1, 0.55][k] as float
		var at := x
		while at < x + w:
			var n := 0.05 + 0.05 * float((k * 5 + int(at * 40.0)) % 3)
			f(at, at + n, top - k * 0.24, top - k * 0.24 + 0.05, z, pale)
			at += n + 0.035
	rod([Vector3(x + 1.5, y + 0.05, z), Vector3(x + 1.5, y + 1.05, z)], 0.008, pale, 4)
	rod([Vector3(x + 1.42, y + 0.14, z), Vector3(x + 3.0, y + 0.14, z)], 0.008, pale, 4)
	var wave: Array = []
	for i in 15:
		var t := i / 14.0
		wave.append(Vector3(x + 1.5 + t * 1.4, y + 0.18 + 0.72 * exp(-pow((t - 0.5) * 4.2, 2.0)), z))
	rod(wave, 0.011, Color("#f3cf5a"), 4)
	rod([Vector3(x + 2.2, y + 0.14, z), Vector3(x + 2.2, y + 0.9, z)], 0.006, Color("#ee9aa6"), 4)


func _clock(x: float, y: float) -> void:
	prism(arc(x, y, 0.23, 0.23, 18, 0.0, TAU - 0.35), BACK_Z, BACK_Z + 0.07, OAK_D)
	prism(arc(x, y, 0.19, 0.19, 18, 0.0, TAU - 0.35), BACK_Z + 0.07, BACK_Z + 0.08, Color("#f7f1e2"), Transform3D.IDENTITY, "flat")
	r(Vector3(x, y + 0.06, BACK_Z + 0.09), Vector3(0.018, 0.12, 0.004), 0.0, 0.0, 0.0, OAK_D, "flat")
	r(Vector3(x + 0.05, y - 0.02, BACK_Z + 0.09), Vector3(0.11, 0.016, 0.004), 0.0, 0.0, -0.3, OAK_D, "flat")


# ---------------------------------------------------------------- 研究所的实验室

func _lab() -> void:
	# 靠墙：药品柜、元素周期表、水池
	b(24.15, 26.05, 0.0, 0.88, BACK_Z, BACK_Z + 0.55, Color("#5d8f7e"))
	b(24.1, 26.1, 0.88, 0.93, BACK_Z, BACK_Z + 0.6, Color("#39424a"))
	for x: float in [24.2, 25.15]:
		f(x, x + 0.86, 0.1, 0.8, BACK_Z + 0.55, Color("#6fa392"))
		ell(Vector3(x + 0.76, 0.5, BACK_Z + 0.58), Vector3.ONE * 0.025, BRASS, 6, 4)
	b(24.15, 26.05, 1.35, 3.35, BACK_Z, BACK_Z + 0.06, OAK_D)
	for y: float in [1.35, 1.98, 2.62, 3.3]:
		b(24.15, 26.05, y, y + 0.05, BACK_Z, BACK_Z + 0.34, OAK)
	for x: float in [24.15, 25.08, 26.0]:
		b(x, x + 0.05, 1.35, 3.35, BACK_Z, BACK_Z + 0.34, OAK)
	var inks := ["#7a4a2c", "#4a7f8c", "#8a5a34", "#5d8f5a", "#6d4038", "#c9a24a"]
	for row in 3:
		for i in 9:
			var x := 24.32 + i * 0.195
			if absf(x - 25.1) < 0.07:
				continue
			_bottle(Vector3(x, 1.40 + row * 0.635, BACK_Z + 0.2), 0.055 + 0.012 * ((i * 5 + row) % 3), 0.24 + 0.05 * ((i * 3 + row) % 3), Color(inks[(i / 2 + row * 2) % 6]))
	_periodic(30.45, 1.55)
	# 两扇窗底下一溜台面：显微镜、天平、种在烧杯里的小银杏
	b(26.2, 31.9, 0.0, 0.82, BACK_Z, BACK_Z + 0.5, Color("#e4dfd0"))
	b(26.15, 31.9, 0.82, 0.87, BACK_Z, BACK_Z + 0.56, Color("#39424a"))
	for i in 6:
		f(26.3 + i * 0.94, 27.1 + i * 0.94, 0.1, 0.74, BACK_Z + 0.5, Color("#f1ecde"))
	prop("microscope", Vector3(26.75, 0.87, BACK_Z + 0.3), 0.6, 1.25)
	prop("microscope", Vector3(27.65, 0.87, BACK_Z + 0.3), 0.4, 1.25)
	for x: float in [28.75, 29.3, 29.85]:
		lathe(Vector3(x, 0.87, BACK_Z + 0.3), [[0.075, 0.0], [0.08, 0.16]], Color("#bcd8d8"), 10)
		rod([Vector3(x, 0.98, BACK_Z + 0.3), Vector3(x + 0.02, 1.36, BACK_Z + 0.3)], 0.008, Color("#7a5a3c"), 4)
		for k in 5:
			var a := k * 2.4
			ell(Vector3(x + cos(a) * 0.08, 1.24 + k * 0.05, BACK_Z + 0.3 + sin(a) * 0.05), Vector3(0.05, 0.035, 0.03), Color("#a9c94e") if k % 2 else Color("#7fae48"), 7, 4)
	# 当中一张长台子：玻璃器皿朝镜头这边，人坐在后头
	b(25.7, 30.3, 0.0, 0.84, -2.02, -1.42, Color("#e4dfd0"))
	b(25.6, 30.4, 0.84, 0.90, -2.12, -1.32, Color("#39424a"))
	for i in 4:
		f(25.85 + i * 1.12, 26.8 + i * 1.12, 0.12, 0.74, -1.42, Color("#5d8f7e"))
		ell(Vector3(26.32 + i * 1.12, 0.62, -1.40), Vector3(0.09, 0.018, 0.018), BRASS, 8, 4)
	_distill(Vector3(25.95, 0.90, -1.72))
	for i in 3:
		_flask(Vector3(29.35 + i * 0.3, 0.90, -1.66 - 0.12 * (i % 2)), 0.11, 0.26, Color(["#38a08c", "#e2566c", "#f0b83a"][i]))
	_tubes(Vector3(28.05, 0.90, -1.52))
	for x: float in [27.05, 28.75]:
		stool(Vector3(x, 0, -2.5), 0.60, 0.17, OAK)
	r(Vector3(27.05, 0.905, -1.86), Vector3(0.34, 0.012, 0.24), 0.05, 0.0, 0.0, PAPER_C, "flat")
	r(Vector3(28.75, 0.905, -1.86), Vector3(0.34, 0.012, 0.24), -0.08, 0.0, 0.0, PAPER_C, "flat")
	for x: float in [25.4, 27.9, 30.4]:
		bulb(x, 3.15, CEIL, -2.0, Color("#e9e4d6"))


func _bottle(at: Vector3, rad: float, h: float, col: Color) -> void:
	lathe(at, [[rad, 0.0], [rad, h * 0.62], [rad * 0.42, h * 0.78], [rad * 0.42, h * 0.92], [rad * 0.55, h * 0.93], [rad * 0.5, h], [0.0, h]], col, 8)
	f(at.x - rad * 0.7, at.x + rad * 0.7, at.y + h * 0.18, at.y + h * 0.46, at.z + rad, PAPER_C)


## 锥形瓶：玻璃是一层浅的青，底下一截装着颜色
func _flask(at: Vector3, rad: float, h: float, ink: Color) -> void:
	lathe(at, [[rad * 0.92, 0.0], [rad, h * 0.08], [rad * 0.62, h * 0.42]], ink, 12)
	lathe(at + Vector3(0, h * 0.42, 0), [[rad * 0.62, 0.0], [rad * 0.27, h * 0.34], [rad * 0.27, h * 0.54], [rad * 0.36, h * 0.58]], Color("#cfe6e4"), 12)


func _tubes(at: Vector3) -> void:
	for y: float in [0.05, 0.17]:
		b(at.x - 0.24, at.x + 0.24, at.y + y, at.y + y + 0.018, at.z - 0.045, at.z + 0.045, SEAT)
	for s: float in [-0.24, 0.22]:
		b(at.x + s, at.x + s + 0.02, at.y, at.y + 0.19, at.z - 0.045, at.z + 0.045, SEAT)
	for i in 5:
		var x := at.x - 0.17 + i * 0.085
		cyl("c", Vector3(x, at.y + 0.02, at.z), 0.018, 0.018, 0.12, 7, Color(["#e2566c", "#38a08c", "#f0b83a", "#5a7fc0", "#a06ab0"][i]))
		cyl("c", Vector3(x, at.y + 0.14, at.z), 0.018, 0.018, 0.12, 7, Color("#cfe6e4"))


## 蒸馏：铁架台、酒精灯上坐着圆底烧瓶、一根斜的冷凝管、底下接着
func _distill(at: Vector3) -> void:
	b(at.x - 0.12, at.x + 0.12, at.y, at.y + 0.02, at.z - 0.1, at.z + 0.1, IRON)
	rod([at, at + Vector3(0, 0.74, 0)], 0.011, TIN, 5)
	rod([at + Vector3(0, 0.36, 0), at + Vector3(0.2, 0.36, 0)], 0.009, TIN, 5)
	lathe(at + Vector3(0.2, 0.0, 0), [[0.06, 0.0], [0.07, 0.05], [0.025, 0.09], [0.022, 0.11]], Color("#8fb4d8"), 10)
	ell(at + Vector3(0.2, 0.145, 0), Vector3(0.018, 0.04, 0.018), Color("#ff9a3c"), 7, 5, "glow")
	ell(at + Vector3(0.2, 0.32, 0), Vector3(0.12, 0.115, 0.12), Color("#e2566c"), 12, 8)
	rod([at + Vector3(0.2, 0.40, 0), at + Vector3(0.2, 0.62, 0), at + Vector3(0.28, 0.66, 0)], 0.026, Color("#cfe6e4"), 7)
	rod([at + Vector3(0.28, 0.66, 0), at + Vector3(0.92, 0.36, 0)], 0.042, Color("#cfe6e4"), 8)
	rod([at + Vector3(0.24, 0.68, 0), at + Vector3(0.98, 0.33, 0), at + Vector3(1.0, 0.24, 0)], 0.016, Color("#f7fbf8"), 6)
	rod([at + Vector3(0.62, 0.0, 0), at + Vector3(0.62, 0.5, 0)], 0.011, TIN, 5)
	_flask(at + Vector3(1.0, 0.0, 0), 0.09, 0.22, Color("#f6c8cf"))


## 元素周期表：缺着角的一格一格
func _periodic(x: float, y: float) -> void:
	b(x - 0.05, x + 1.42, y - 0.06, y + 1.16, BACK_Z, BACK_Z + 0.02, Color("#f4eee1"))
	var fam := ["#d9485f", "#e6a23c", "#5a9ab0", "#5a9ab0", "#5a9ab0", "#5a9ab0", "#5a9ab0", "#8fb45c", "#8fb45c", "#2e8b7a", "#2e8b7a", "#8a6ab0"]
	for row in 6:
		for c in 12:
			if (row == 0 and c > 0 and c < 11) or (row in [1, 2] and c > 1 and c < 7):
				continue
			f(x + c * 0.114, x + c * 0.114 + 0.1, y + 0.86 - row * 0.142, y + 0.86 - row * 0.142 + 0.124, BACK_Z + 0.02, Color(fam[c]).lightened(0.12))
	f(x + 0.36, x + 1.02, y + 1.02, y + 1.1, BACK_Z + 0.02, Color("#4a3546"))


# ---------------------------------------------------------------- 楼头

## 楼的东头：一墙爬山虎，墙根一盏灯、一只石花盆
func _east() -> void:
	bx("brick", LAB_R + 0.3, LAB_R + 0.5, 0.0, 7.6, BACK_Z - 0.3, -2.6)
	bx("brick", LAB_R + 0.4, 46.0, 0.0, 1.5, -5.4, -5.1)
	b(LAB_R + 0.4, 46.0, 1.5, 1.62, -5.5, -5.0, STONE)
	for x: float in [35.2, 38.0, 41.0]:
		b(x - 0.2, x + 0.2, 0.0, 1.9, -5.45, -5.05, STONE)
	lathe(Vector3(32.95, 0.0, -2.0), [[0.24, 0.0], [0.24, 0.1], [0.14, 0.18], [0.3, 0.55], [0.36, 0.6], [0.3, 0.6]], STONE, 14)
	prop("snake_plant", Vector3(32.95, 0.52, -2.0), 0.3, 0.9)


## 爬山虎：贴着墙长的一片叶子，秋天红。side：贴在朝左（-1）还是朝右（1）的墙上；list = [[z, y, 多宽, 多高], …]
func _ivy(x: float, side: float, list: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: Array in list:
		_crown(st, Vector3(x + side * 0.03, k[1], k[0]), Vector3(0.13, k[3], k[2]), 24, 0.42)
	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE
	var mi := _leaf_mesh(st, mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	mi.name = "ivy%d" % int(x)
	add_child(mi)
	_foliage.append([mi, mat, "maple"])


# ---------------------------------------------------------------- 灯

func _lights() -> void:
	_begin()
	for z: float in [-2.75, -14.0, -26.0]:
		for s: float in [-1.0, 1.0]:
			_lane_lamp(Vector3(LANE + s * 2.05, 0, z))
	_lane_lamp(Vector3(35.0, 0, -2.4))
	part("lamps")
	for k: Array in [[1.6, 2.7, 1.2], [LANE, 2.9, 1.5], [12.6, 2.7, 1.2], [34.4, 2.7, 1.3]]:
		_flood(Vector3(k[0], k[1], 0.5), Color(1.0, 0.80, 0.55), 6.8, k[2])
	# 树底下往上打的光：叶子一团团亮起来，一直亮到主楼
	for k: Array in [[LANE, 1.6, -7.0, 8.0, 1.0], [LANE, 1.9, -18.0, 12.0, 0.9], [LANE, 4.5, -39.0, 16.0, 1.0]]:
		_add_lamp(Vector3(k[0], k[1], k[2]), Color(1.0, 0.76, 0.48), k[3], k[4])
		(lamps[-1][0] as OmniLight3D).omni_attenuation = 0.55
	for k: Array in [[17.4, 1.5], [21.6, 1.5], [26.6, 1.5], [29.8, 1.5]]:
		_add_lamp(Vector3(k[0], 2.95, -0.75), Color(1.0, 0.86, 0.62), 6.4, k[1], 0.25, 0.7)
	for k: Array in [[20.2, 3.4, 18.7], [21.7, 3.4, 20.2], [27.2, 3.2, 25.9], [29.35, 3.2, 28.1]]:
		beam(Vector3(k[0], k[1], BACK_Z + 0.1), Vector3(k[2], 0.1, -2.2), 1.0, "day", 0.5, 1.5)
		beam(Vector3(k[0], k[1], BACK_Z + 0.1), Vector3(k[2] - 0.5, 0.1, -1.9), 1.0, "dusk", 0.8, 1.5)


## 路边一盏矮的铸铁灯，灯罩是一只方灯笼
func _lane_lamp(at: Vector3) -> void:
	lathe(at, [[0.13, 0.0], [0.13, 0.1], [0.06, 0.18], [0.04, 0.5], [0.034, 2.35]], Color("#2a3432"), 8)
	bx("glow", at.x - 0.11, at.x + 0.11, at.y + 2.4, at.y + 2.72, at.z - 0.11, at.z + 0.11, Color("#fff0c8"))
	for s: float in [-1.0, 1.0]:
		b(at.x + s * 0.125 - 0.012, at.x + s * 0.125 + 0.012, at.y + 2.36, at.y + 2.74, at.z + 0.1, at.z + 0.125, Color("#2a3432"))
	b(at.x - 0.14, at.x + 0.14, at.y + 2.35, at.y + 2.4, at.z - 0.14, at.z + 0.14, Color("#2a3432"))
	lathe(at + Vector3(0, 2.72, 0), [[0.21, 0.0], [0.06, 0.12], [0.02, 0.2]], Color("#2a3432"), 4)


# ---------------------------------------------------------------- 四季

func set_season(season: String) -> void:
	super.set_season(season)
	var c: Array = LEAVES[season]
	_leaf.set_shader_parameter("leaf", Color(str(c[0])))
	_leaf.set_shader_parameter("leaf2", Color(str(c[1])))
	for g: Node3D in _groves:
		for n in g.get_children():
			(n as Node3D).visible = season != "winter" or str(n.get_meta("piece")) == "wood"
	(_litter[0] as Node3D).visible = season == "autumn"
	_drift.visible = season == "autumn"
	_drift.emitting = _drift.visible
	_drift.color = Color("#ffd03c")
	var mm: MultiMesh = _litter[1]
	for i in mm.instance_count:
		mm.set_instance_color(i, Color(str(FALLEN[(i * 7) % FALLEN.size()])))
