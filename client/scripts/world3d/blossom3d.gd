extends "res://scripts/world3d/shore3d.gd"
## 花堤（content/maps/blossom.yaml，宽 32 米）：从河湾再往下走一刻钟。一条往里去的林荫道，一片一垄一垄的花，一架双人秋千，一方荷塘。
##   3..12 林荫道（正对着走道往里去，尽头一座亭子），12..19 花田，19..25 大树底下的秋千，25..32 荷塘和木台子。
## 四季换花：春天满树粉的、地里郁金香；夏天树是绿的、向日葵和荷花；秋天一树金黄、格桑花；冬天下了雪，枝子上开红梅。
## 树两种样子，用 MultiMesh 摆（_grove）；每种树四件：枝干、春天的花、夏秋的叶、冬天的梅。

const BLOSSOM := preload("res://shaders/3d/blossom.gdshader")
const FIELD := preload("res://shaders/3d/flower_field.gdshader")
const LANE := 7.6                ## 林荫道当中
const POND := 25.6               ## 荷塘左岸
const BANK := -2.7               ## 塘的近岸
const STONE_L := Color("#b9b0a0")
## 每季一套：花瓣亮面、暗面，叶子暗、亮，地里种的是哪样和四个颜色，地上落的颜色
const SEASONS := {
	"spring": {"lit": "#ffe3e6", "dark": "#e892a8", "leaf": "#4a7a4e", "leaf2": "#a8c468", "kind": 0, "bands": ["#e2333f", "#ffd043", "#fff4ea", "#f083a6"], "stem": "#4f8a48", "fall": ["#fff0f0", "#f9bcc8", "#ee96ab"], "tall": 0.44},
	"summer": {"lit": "#ffe3e6", "dark": "#e892a8", "leaf": "#25603f", "leaf2": "#74a848", "kind": 1, "bands": ["#ffc21f", "#ffd24a", "#ffb414", "#ffcf38"], "stem": "#3f7f3c", "fall": [], "tall": 0.78},
	"autumn": {"lit": "#ffe3e6", "dark": "#e892a8", "leaf": "#c07a1c", "leaf2": "#f6c63c", "kind": 2, "bands": ["#f3a4c4", "#ffffff", "#c93f7c", "#e86f9e"], "stem": "#6d8a48", "fall": ["#f8cf4a", "#eda92c", "#d98a20"], "tall": 0.56},
	"winter": {"lit": "#e8455a", "dark": "#a81f38", "leaf": "#4c4a48", "leaf2": "#7c776a", "kind": 0, "bands": ["#ffffff", "#ffffff", "#ffffff", "#ffffff"], "stem": "#8a8468", "fall": ["#e8455a", "#c93048", "#f58a98"], "tall": 0.4},
}

var _groves: Array = []          ## 一丛丛树的根节点（连水里那份）
var _bloom: ShaderMaterial
var _plum: ShaderMaterial
var _leaf: ShaderMaterial
var _field: MultiMeshInstance3D
var _litter: Array = []          ## [节点, 料]：地上落的
var _drift: CPUParticles3D
var _lotus_root: Node3D


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 414
	level = -0.34
	look = p_look
	_base_mats()
	extra_mats.merge({
		"flag": [2, "#b1a897", "#80776a", Vector2(0.8, 0.5), 0.9, 1.0, 0.45, 0.14, 0.0],
		"quay": [1, "#8e877b", "#b1a999", Vector2(0.72, 0.30), 0.9, 1.0, 0.5, 0.14, 0.0],
		"lane": [2, "#c3b7a2", "#93887a", Vector2(0.42, 0.42), 0.9, 1.0, 0.35, 0.12, 0.0],
		"lawn": [6, "#6f9a4a", "#000000", Vector2.ONE, 0.98, 1.0, 0.0, 0.24, 0.0],
		"soil": [6, "#8a6a4a", "#000000", Vector2.ONE, 0.98, 1.0, 0.0, 0.2, 0.0],
		"deck": [4, "#a57f58", "#6f523a", Vector2(0.16, 2.0), 0.9, 0.9, 0.3, 0.12, 0.0],
	})
	hills("blossom")
	_begin()
	_ground()
	part("ground")
	_begin()
	_pavilion(Vector3(LANE, 0, -47.0), 1.7)
	part("pavilion")
	_trees()
	_flowers()
	_petals()
	still_water(POND, 95.0, BANK, -13.2)
	_lotus_pond()
	_begin()
	_cart()
	_deck()
	_fence_low()
	_lane_bench(Vector3(11.6, 0, -1.85))
	_sign_board()
	_dry(Vector3(LANE - 2.2, 0.0, -49.2), Vector3(LANE + 2.2, 3.0, -44.8))
	part("things")
	_swing()
	_lights()
	butterflies(Vector3(15.6, 0.9, -2.9), 4, 1.8)
	butterflies(Vector3(6.0, 0.8, -2.4), 3, 1.2)
	dragonflies(Vector3(28.4, 0.4, -3.4), 4, 1.6)
	fireflies(Vector3(15.6, 0.6, -3.6), 14, 3.0)
	fireflies(Vector3(28.0, 0.5, -3.4), 10, 2.4)
	# 冬天：草地、花田上一层雪，不等今天下不下
	var white := Node3D.new()
	white.name = "snow"
	add_child(white)
	_begin()
	var snow := Color("#eef3fa")
	for q: Array in [[-60.0, LANE - 1.6, -52.0, -2.2], [LANE + 1.6, POND - 0.3, -52.0, -2.2], [POND - 0.3, 100.0, -52.0, -13.3]]:
		b(q[0], q[1], -0.1, 0.03, q[2], q[3], snow)
	for i in 16:   # 花垄鼓着一道道
		for x: Array in [[12.6, 19.2], [-9.0, 2.4]]:
			ell(Vector3((x[0] + x[1]) * 0.5, 0.0, -4.2 - i * 1.15), Vector3((x[1] - x[0]) * 0.5, 0.13, 0.42), snow, 16, 6)
	ell(Vector3(11.6, 0.485, -1.87), Vector3(0.82, 0.07, 0.19), snow, 14, 6)
	ell(Vector3(3.6, 0.60, -2.35), Vector3(0.9, 0.05, 0.08), snow, 12, 5)
	part_in(white, "white")
	_season_nodes.append([white, ["winter"]])
	set_look(look)
	_props_in(["winter"], [["snow_heap", Vector3(3.0, 0, -1.7), 0.0, 0.7], ["snowman", Vector3(17.6, 0, -1.75), 0.1, 0.95], ["snow_bank", Vector3(24.3, 0, -1.8), 0.0, 0.7]], [[1.0, 10.6, 0.4], [19.4, 29.0, 0.5]])
	set_season(season)


func _ground() -> void:
	bx("flag", -14.0, 46.0, -0.12, 0.0, -2.15, 1.5)
	bx("quay", -14.0, 46.0, -4.0, -0.12, -2.15, 1.46)
	b(-14.0, 46.0, -0.14, 0.03, 1.38, 1.54, STONE_L)
	bx("lawn", -60.0, POND, -0.4, -0.02, -52.0, -2.15)
	bx("lawn", POND, 100.0, -0.4, -0.02, -52.0, -13.2)
	bx("lane", LANE - 1.55, LANE + 1.55, -0.3, 0.0, -48.0, -2.15)
	for s: float in [-1.0, 1.0]:
		b(LANE + s * 1.62 - 0.08, LANE + s * 1.62 + 0.08, -0.1, 0.07, -48.0, -2.2, STONE_L)
	# 花田：翻过的土
	bx("soil", 12.4, 24.8, -0.3, 0.004, -25.0, -3.2)
	bx("soil", -9.0, 2.6, -0.3, 0.004, -25.0, -3.6)
	# 塘边的条石
	bx("quay", POND, 46.0, -2.0, -0.10, BANK, -2.15)
	b(POND - 0.1, 46.0, -0.12, 0.05, BANK - 0.06, BANK + 0.26, STONE_L)
	bx("quay", POND - 0.3, POND, -2.0, -0.02, -13.4, BANK)
	b(POND - 0.34, POND + 0.04, -0.06, 0.06, -13.4, BANK + 0.2, STONE_L)
	_tufts(-1.0, 5.8, -2.4, -2.1, 22, 0.16)
	_tufts(9.4, 25.2, -2.5, -2.1, 40, 0.16)
	_tufts(9.4, 12.2, -8.0, -2.4, 26, 0.18)


# ---------------------------------------------------------------- 树

func _trees() -> void:
	_bloom = ShaderMaterial.new()
	_bloom.shader = BLOSSOM
	_plum = ShaderMaterial.new()
	_plum.shader = BLOSSOM
	_plum.set_shader_parameter("twig", 1.0)
	_leaf = ShaderMaterial.new()
	_leaf.shader = FOLIAGE
	var kits := [_tree_kit(3, 1.0), _tree_kit(8, 1.0), _tree_kit(21, 0.55)]
	# 林荫道：两边一对一对往里去，枝子在头顶上搭在一块儿
	var near: Array = []
	var deep: Array = []
	for i in 11:
		var z := -3.6 - i * 4.0
		for s: float in [-1.0, 1.0]:
			var at := Vector3(LANE + s * (2.75 + _rng.randf_range(-0.15, 0.15)), 0, z + _rng.randf_range(-0.3, 0.3))
			(near if i < 4 else deep).append([at, _rng.randf_range(0.92, 1.08), (0.0 if s > 0.0 else PI) + _rng.randf_range(-0.4, 0.4), i % 2])
	# 花田后头一排，秋千那棵最大
	near.append([Vector3(20.4, 0, -3.3), 1.42, 0.5, 0])
	near.append([Vector3(-0.6, 0, -2.9), 1.05, 2.0, 1])
	for x: float in [13.6, 17.4, 21.4, -3.0, -6.6]:
		deep.append([Vector3(x, 0, -27.0 + _rng.randf_range(-1.2, 1.2)), _rng.randf_range(1.0, 1.25), _rng.randf() * TAU, 0])
	_grove("grove_near", near, [kits[0], kits[1]], true)
	_grove("grove_deep", deep, [kits[2], kits[2]], false)
	# 荷塘对岸：水里照得见
	var over: Array = []
	for k: Array in [[26.6, -14.6, 1.1], [30.4, -15.2, 1.25], [34.6, -14.4, 1.05], [38.6, -15.4, 1.3], [43.6, -14.8, 1.15], [48.8, -15.6, 1.3]]:
		over.append([Vector3(k[0], 0, k[1]), k[2], _rng.randf() * TAU, 0])
	reflect(_grove("grove_pond", over, [kits[2], kits[2]], false))
	_groves.append(get_node("grove_pond_in_water"))


## 一棵树的四件网格，根在原点。full：枝叶多密（1 近处，远处少画）
func _tree_kit(salt: int, full: float) -> Dictionary:
	_rng.seed = salt
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark := Color("#5b4338")
	var top := Vector3(_rng.randf_range(-0.12, 0.12), 1.75, 0.0)
	Kit.tube_into(wood, PackedVector3Array([Vector3.ZERO, Vector3(0.05, 0.9, 0.02), top]), 0.17, 8, 0.12, bark)
	var puffs: Array = []
	var twigs: Array = []
	for i in 6:
		var a := TAU * i / 6.0 + _rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(a) * _rng.randf_range(1.35, 1.75), _rng.randf_range(1.05, 1.9), sin(a) * _rng.randf_range(1.0, 1.4))
		var mid := top + out * 0.5 + Vector3(0, -0.12, 0)
		var tip := top + out
		Kit.tube_into(wood, PackedVector3Array([top - Vector3(0, 0.1, 0), mid, tip]), 0.082, 6, 0.022, bark)
		twigs.append([mid, tip])
		for j in 3 if full > 0.8 else 2:
			var b2 := a + _rng.randf_range(-1.1, 1.1)
			var from := mid.lerp(tip, 0.2 + 0.35 * j)
			var to := from + Vector3(cos(b2) * 0.75, _rng.randf_range(0.2, 0.75), sin(b2) * 0.6)
			Kit.tube_into(wood, PackedVector3Array([from, from.lerp(to, 0.5) + Vector3(0, 0.06, 0), to]), 0.030, 4, 0.008, bark)
			twigs.append([from, to])
		puffs.append([tip, 0.66])
		puffs.append([mid + Vector3(0, 0.42, 0), 0.58])
	puffs.append([top + Vector3(0, 1.75, 0), 0.78])
	puffs.append([top + Vector3(0.5, 1.35, 0.3), 0.66])
	puffs.append([top + Vector3(-0.55, 1.45, 0.2), 0.66])
	var crown := SurfaceTool.new()
	crown.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shade: SurfaceTool = null      # 投影子的那份粗一档。远处的树影子落在看不见的地方，不投
	if full > 0.8:
		shade = SurfaceTool.new()
		shade.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Array in puffs:
		var rr: float = p[1] * _rng.randf_range(0.92, 1.12)
		_crown(crown, p[0], Vector3(rr * 1.12, rr * 0.78, rr), int(24 * full), 0.60, shade, full < 0.8)
	# 冬天的梅：一朵一片，顺着小枝子长
	var plum := SurfaceTool.new()
	plum.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tw: Array in twigs:
		for i in int(9 * full) + 2:
			var q: Vector3 = (tw[0] as Vector3).lerp(tw[1], _rng.randf_range(0.05, 1.04)) + Vector3(_rng.randf_range(-0.07, 0.07), _rng.randf_range(-0.04, 0.09), _rng.randf_range(0.0, 0.09))
			var h := _rng.randf_range(0.05, 0.085) * (1.0 if full > 0.8 else 1.5)
			var tint := Color(_rng.randf(), 0, 0)
			var u := Vector3(h, 0, 0).rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6))
			var v := Vector3(0, h, 0).rotated(Vector3.RIGHT, _rng.randf_range(-0.5, 0.5))
			var c4 := [q - u - v, q + u - v, q + u + v, q - u + v]
			var uv := [Vector2(2, 0), Vector2(3, 0), Vector2(3, 1), Vector2(2, 1)]
			for k in [0, 2, 1, 0, 3, 2]:
				plum.set_color(tint)
				plum.set_normal(Vector3(0, 0.5, 0.85))
				plum.set_uv(uv[k])
				plum.add_vertex(c4[k])
	return {"wood": wood.commit(), "crown": crown.commit(), "plum": plum.commit(), "shade": shade.commit() if shade != null else null}


## 摆一丛：list = [[位置, 大小, 朝向, 用哪棵], …]
func _grove(nm: String, list: Array, kits: Array, shadows: bool) -> Node3D:
	var root := Node3D.new()
	root.name = nm
	add_child(root)
	for k in 2:
		var mine: Array = list.filter(func(t: Array) -> bool: return int(t[3]) == k)
		if mine.is_empty():
			continue
		var pieces := [["wood", "wood", _mat("c")], ["bloom", "crown", _bloom], ["leaf", "crown", _leaf], ["plum", "plum", _plum]]
		if shadows:
			pieces.append_array([["bloom", "shade", _bloom], ["leaf", "shade", _leaf]])
		for piece: Array in pieces:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = kits[k][piece[1]]
			mm.instance_count = mine.size()
			for i in mine.size():
				mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, mine[i][2] * 0.35).scaled(Vector3.ONE * float(mine[i][1])), mine[i][0]))
			var mi := MultiMeshInstance3D.new()
			mi.name = "%s_%d" % [piece[0], k]
			mi.set_meta("piece", piece[0])
			mi.multimesh = mm
			mi.material_override = piece[2]
			if piece[1] == "shade":
				mi.name += "_shade"
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			elif not shadows or piece[0] != "wood":
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
	_groves.append(root)
	return root


# ---------------------------------------------------------------- 花田、落花

func _flowers() -> void:
	var at: Array = []
	for f_x: Array in [[12.6, 19.3, -3.3], [19.3, 24.6, -5.0], [-9.0, 2.4, -3.8]]:
		var z: float = f_x[2]
		while z > -25.0:
			var row := int(floor((-z - 3.0) / 1.15))
			var gap := lerpf(0.17, 0.42, clampf((-z - 3.0) / 18.0, 0.0, 1.0))
			var x: float = f_x[0]
			while x < f_x[1]:
				at.append([Vector3(x + _rng.randf_range(-0.05, 0.05), 0.0, z + _rng.randf_range(-0.06, 0.06)), (posmod(row, 4) + 0.5) / 4.0])
				x += gap
			z -= lerpf(0.26, 0.62, clampf((-z - 3.0) / 18.0, 0.0, 1.0))
	var q := SurfaceTool.new()
	q.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: Array in [[-0.5, 0.0], [0.5, 1.0], [0.5, 0.0], [-0.5, 0.0], [-0.5, 1.0], [0.5, 1.0]]:
		q.set_uv(Vector2(k[0] + 0.5, 1.0 - k[1]))
		q.set_uv2(Vector2(k[1], 0))
		q.set_normal(Vector3.BACK)
		q.add_vertex(Vector3(k[0], k[1], 0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q.commit()
	mm.instance_count = at.size()
	for i in at.size():
		var s := _rng.randf_range(0.86, 1.14)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.5, 0.5)).scaled(Vector3(s, s, s)), at[i][0]))
		mm.set_instance_custom_data(i, Color(at[i][1], _rng.randf(), _rng.randf(), _rng.randf()))
	var m := ShaderMaterial.new()
	m.shader = FIELD
	_field = MultiMeshInstance3D.new()
	_field.name = "field"
	_field.multimesh = mm
	_field.material_override = m
	_field.custom_aabb = AABB(Vector3(-9.5, -0.1, -25.5), Vector3(35.0, 1.4, 23.0))
	_field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_field)


## 地上落的一层：林荫道、秋千底下、走道边。水面上也漂着些
func _petals() -> void:
	var spots: Array = []
	for i in 400:
		var z := -2.0 - pow(_rng.randf(), 1.4) * 26.0
		var side := _rng.randf_range(-1.0, 1.0)
		spots.append(Vector3(LANE + signf(side) * pow(absf(side), 0.6) * 1.9, 0.012, z))
	for i in 260:      # 花瓣归成几片，落在树底下和路边；路当中留着空地给人站
		var at := Vector2([1.4, 6.8, 13.6, 18.2, 23.4][i % 5], [-1.7, -1.4, -1.8, -1.3, -1.6][i % 5])
		spots.append(Vector3(at.x + _rng.randfn(0.0, 0.95), 0.012, minf(at.y + _rng.randfn(0.0, 0.42), 1.2)))
	for i in 170:
		spots.append(Vector3(20.8 + _rng.randfn(0.0, 1.3), 0.012, -1.9 + _rng.randf_range(-1.0, 1.4)))
	for i in 150:
		spots.append(Vector3(_rng.randf_range(POND + 0.2, 36.0), level + 0.012, BANK - 0.2 - pow(_rng.randf(), 1.5) * 8.0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector3 in [Vector3(-0.5, 0, 0), Vector3(-0.1, 0, -0.34), Vector3(0.5, 0, -0.10), Vector3(-0.5, 0, 0), Vector3(0.5, 0, -0.10), Vector3(0.05, 0, 0.32)]:
		st.set_normal(Vector3.UP)
		st.set_color(Color.WHITE)
		st.add_vertex(p)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = st.commit()
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.055, 0.10)), spots[i]))
	var mi := MultiMeshInstance3D.new()
	mi.name = "litter"
	mi.multimesh = mm
	mi.material_override = _mat("flat")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_litter = [mi, mm]
	# 还在往下飘的
	_drift = CPUParticles3D.new()
	_drift.name = "drift"
	_drift.position = Vector3(13.0, 5.4, -3.6)
	_drift.amount = 90
	_drift.lifetime = 9.0
	_drift.preprocess = 9.0
	_drift.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_drift.emission_box_extents = Vector3(15.0, 0.8, 4.6)
	_drift.direction = Vector3(-0.5, -1, 0.1)
	_drift.spread = 20.0
	_drift.gravity = Vector3.ZERO
	_drift.initial_velocity_min = 0.45
	_drift.initial_velocity_max = 0.8
	_drift.angular_velocity_min = -120.0
	_drift.angular_velocity_max = 120.0
	_drift.tangential_accel_min = -0.12
	_drift.tangential_accel_max = 0.12
	_drift.scale_amount_min = 0.7
	_drift.scale_amount_max = 1.3
	var pm := QuadMesh.new()
	pm.size = Vector2(0.075, 0.05)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.billboard_keep_scale = true
	sm.vertex_color_use_as_albedo = true
	pm.material = sm
	_drift.mesh = pm
	_drift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_drift)


# ---------------------------------------------------------------- 荷塘

func _lotus_pond() -> void:
	_lotus_root = Node3D.new()
	_lotus_root.name = "lotus"
	add_child(_lotus_root)
	_begin()
	var st := _tool("c")
	var spots: Array = []
	for i in 120:
		var u := pow(_rng.randf(), 1.3)
		var x := _rng.randf_range(POND + 0.5, 47.0)
		var z := lerpf(BANK - 0.7, -12.6, u)
		if absf(x - 29.0) < 1.9 and z > -6.2:   # 木台子
			continue
		spots.append(Vector3(x, 0, z))
	for i in spots.size():
		var p: Vector3 = spots[i]
		var stand := 0.0 if _rng.randf() < 0.55 else _rng.randf_range(0.22, 0.62)   # 贴着水的，立起来的
		var rr := _rng.randf_range(0.26, 0.46)
		var c := p + Vector3(0, level + 0.02 + stand, 0)
		var col := Color("#4d8a4c").lerp(Color("#86b85a"), _rng.randf())
		var a0 := _rng.randf() * TAU
		if stand > 0.0:
			rod([p + Vector3(0, level - 0.1, 0), c], 0.012, Color("#4f7a44"), 4)
		for k in 11:
			var a := a0 + 0.22 + (TAU - 0.44) * k / 11.0
			var b2 := a0 + 0.22 + (TAU - 0.44) * (k + 1) / 11.0
			var lift := 0.09 if stand > 0.0 else 0.015
			var e0 := c + Vector3(cos(a) * rr, lift + 0.03 * sin(a * 3.0 + i), sin(a) * rr)
			var e1 := c + Vector3(cos(b2) * rr, lift + 0.03 * sin(b2 * 3.0 + i), sin(b2) * rr)
			_tri(st, c, e0, e1, Vector3.UP, col if k % 2 else col.lightened(0.07))
			if stand > 0.0:
				_tri(st, c, e1, e0, Vector3.DOWN, col.darkened(0.35))
		if i % 4 == 0:   # 一朵荷花
			var h := level + stand + _rng.randf_range(0.28, 0.5)
			var f_at := Vector3(p.x + 0.16, h, p.z + 0.05)
			rod([Vector3(f_at.x, level - 0.1, f_at.z), f_at], 0.013, Color("#5f8a4c"), 4)
			for ring: Array in [[8, 0.20, 0.62, "#f7a9c0"], [6, 0.17, 1.02, "#ffd3de"], [4, 0.12, 1.3, "#fff0f2"]]:
				for k in int(ring[0]):
					var a: float = TAU * k / float(ring[0]) + float(ring[2])
					var d := Vector3(cos(a), 0, sin(a))
					var side := Vector3(-d.z, 0, d.x) * 0.052
					var up: Vector3 = Vector3(0, sin(ring[2]) * ring[1], 0)
					var tip: Vector3 = f_at + d * cos(ring[2]) * ring[1] + up
					var belly: Vector3 = f_at + d * cos(ring[2]) * ring[1] * 0.55 + up * 0.38
					var n := (d + Vector3.UP * 0.6).normalized()
					for t: Array in [[f_at, belly - side, belly + side], [belly - side, tip, belly + side]]:
						_tri(st, t[0], t[1], t[2], n, Color(ring[3]))
						_tri(st, t[0], t[2], t[1], -n, Color(ring[3]).darkened(0.08))
			ell(f_at + Vector3(0, 0.05, 0), Vector3(0.035, 0.03, 0.035), Color("#e8c23c"), 7, 4)
	part_in(_lotus_root, "pads")
	_season_nodes.append([_lotus_root, ["summer"]])
	# 秋冬剩几根枯秆，春天几片新叶
	var old := Node3D.new()
	old.name = "stalks"
	add_child(old)
	_begin()
	for i in 34:
		var p := Vector3(_rng.randf_range(POND + 0.6, 40.0), 0, _rng.randf_range(-11.0, -4.0))
		var tall := _rng.randf_range(0.3, 0.75)
		var lean := _rng.randf_range(-0.2, 0.2)
		rod([p + Vector3(0, level - 0.05, 0), p + Vector3(lean * 0.4, level + tall * 0.8, 0), p + Vector3(lean + 0.12, level + tall * 0.72, 0)], 0.010, Color("#7d6748"), 4)
	part_in(old, "stalks")
	_season_nodes.append([old, ["autumn", "winter"]])


## 伸进塘里的木台子：坐在边上脚能够着水
func _deck() -> void:
	bx("deck", 27.4, 30.6, -0.10, 0.02, -5.6, -2.0)
	for x: float in [27.5, 29.0, 30.5]:
		for z: float in [-3.8, -5.5]:
			pole(Vector3(x, -1.6, z), 0.07, 1.62 if z > -5.0 or x == 29.0 else 2.15, WOOD_D, 0.065, 7)
	for x: float in [27.5, 30.5]:
		rod([Vector3(x, 0.5, -5.5), Vector3(x, 0.42, -3.8), Vector3(x, 0.5, -2.2)], 0.018, Color("#c8b48a"), 5)
		pole(Vector3(x, 0.0, -2.2), 0.06, 0.62, WOOD_D, 0.055, 7)
		pole(Vector3(x, 0.0, -3.8), 0.06, 0.56, WOOD_D, 0.055, 7)
	lantern_post(Vector3(30.5, 0.5, -5.5))


func lantern_post(at: Vector3) -> void:
	b(at.x - 0.10, at.x + 0.10, at.y, at.y + 0.05, at.z - 0.10, at.z + 0.10, WOOD_D)
	bx("glow", at.x - 0.075, at.x + 0.075, at.y + 0.05, at.y + 0.27, at.z - 0.075, at.z + 0.075, Color("#f6dca8"))
	prism([Vector2(-0.14, 0.27), Vector2(0.14, 0.27), Vector2(0.0, 0.38)], -0.13, 0.13, WOOD_D, Transform3D(Basis.IDENTITY, at))


# ---------------------------------------------------------------- 摆设

## 林荫道尽头的亭子：六根柱子，一把大伞似的顶
func _pavilion(at: Vector3, s: float) -> void:
	lathe(at, [[2.1 * s, -0.4], [2.1 * s, 0.22 * s], [1.95 * s, 0.24 * s], [0.0, 0.25 * s]], STONE_L, 6)
	for k in 6:
		var a := TAU * k / 6.0
		pole(at + Vector3(sin(a) * 1.55 * s, 0.24 * s, cos(a) * 1.55 * s), 0.10 * s, 2.3 * s, Color("#b5402f"), 0.09 * s, 8)
	lathe(at, [[2.5 * s, 2.42 * s], [2.45 * s, 2.52 * s], [1.7 * s, 2.85 * s], [0.9 * s, 3.35 * s], [0.25 * s, 4.0 * s], [0.12 * s, 4.1 * s]], Color("#4f7f78"), 6)
	lathe(at, [[0.10 * s, 4.1 * s], [0.18 * s, 4.25 * s], [0.02, 4.5 * s]], Color("#e0b04a"), 8)
	for k in 6:
		var a := TAU * k / 6.0
		ell(at + Vector3(sin(a) * 1.9 * s, 2.2 * s, cos(a) * 1.9 * s), Vector3(0.16, 0.2, 0.16) * s, Color("#e8583a"), 8, 6, "ember")


## 双人秋千：挂在大树横出来的那根枝子上，绳上缠着花
func _swing() -> void:
	_begin()
	var bark := Color("#5b4338")
	Kit.tube_into(_tool("c"), PackedVector3Array([Vector3(20.45, 2.1, -3.3), Vector3(20.9, 2.75, -2.9), Vector3(21.6, 3.12, -2.35), Vector3(22.6, 3.20, -1.99), Vector3(23.6, 3.26, -1.93), Vector3(24.3, 3.52, -1.95), Vector3(24.8, 3.95, -2.0)]), 0.15, 9, 0.018, bark)
	rod([Vector3(23.7, 3.28, -1.93), Vector3(24.2, 3.30, -1.8), Vector3(24.75, 3.44, -1.7)], 0.022, bark, 5)
	rod([Vector3(21.8, 3.14, -2.3), Vector3(22.0, 3.5, -2.3), Vector3(22.35, 3.85, -2.35)], 0.028, bark, 5)
	part("limb")
	_begin()
	for x: float in [-0.78, 0.78]:
		rod([Vector3(x, 0.05, 0), Vector3(x, -2.66, 0)], 0.018, Color("#c8ab78"), 5)
		for i in 9:
			ell(Vector3(x + sin(i * 2.1) * 0.03, -0.25 - i * 0.26, cos(i * 2.1) * 0.03), Vector3.ONE * _rng.randf_range(0.035, 0.06), [Color("#f6a8bc"), Color("#fff0ee"), Color("#79a05a")][i % 3], 7, 5)
	b(-0.88, 0.88, -2.70, -2.64, -0.20, 0.22, WOOD_L)
	b(-0.88, 0.88, -2.72, -2.70, -0.18, 0.20, WOOD_D)
	b(-0.84, 0.84, -2.22, -2.12, -0.22, -0.18, WOOD_L)
	for x: float in [-0.5, 0.0, 0.5]:
		b(x - 0.03, x + 0.03, -2.66, -2.14, -0.215, -0.185, WOOD_L)
	var n := hang(Vector3(22.7, 3.14, -1.95), 0.4, 0.012)
	n.name = "swing"


## 卖花环的小车
func _cart() -> void:
	var x := 3.6
	for w: float in [-0.52, 0.52]:
		var hub := Transform3D(Basis.IDENTITY, Vector3(x + w, 0.27, -1.66))
		var ring := arc(0.0, 0.0, 0.27, 0.27, 18, 0.0, TAU)
		ring.append_array(arc(0.0, 0.0, 0.225, 0.225, 18, TAU, 0.0))
		prism(ring, -0.025, 0.025, WOOD_D, hub)
		for k in 4:
			var a := PI * k / 4.0
			r(hub.origin, Vector3(0.48, 0.022, 0.022), 0.0, 0.0, a, WOOD_L)
	bx("deck", x - 0.95, x + 0.95, 0.42, 0.50, -2.42, -1.72)
	b(x - 0.95, x + 0.95, 0.50, 0.72, -1.76, -1.72, Color("#6fa39a"))
	rod([Vector3(x + 0.95, 0.5, -2.0), Vector3(x + 1.5, 0.82, -2.0)], 0.022, WOOD_D, 5)
	for k in 7:   # 一桶一桶的花
		var c := Vector3(x - 0.78 + k * 0.26, 0.5, -2.2 + 0.2 * (k % 2))
		lathe(c, [[0.085, 0.0], [0.105, 0.24]], Color("#c9ced0"), 10)
		for i in 9:
			var a := i * 2.4
			var rr := 0.045 * sqrt(float(i))
			ell(c + Vector3(cos(a) * rr, 0.36 + 0.07 * cos(i * 1.7), sin(a) * rr), Vector3.ONE * 0.042, Color(["#f07f9c", "#ffd24a", "#fff3ea", "#c86ad0", "#ef4a50", "#ffb0c4", "#8fb4ea"][k]).darkened(0.06 * (i % 3)), 7, 5)
	for s: float in [-0.9, 0.9]:
		pole(Vector3(x + s, 0.5, -2.36), 0.022, 1.65, WOOD_D, 0.02, 6)
	rod([Vector3(x - 0.9, 2.02, -2.36), Vector3(x + 0.9, 2.02, -2.36)], 0.018, WOOD_D, 5)
	for k in 4:   # 挂着的花环
		var c := Vector3(x - 0.62 + k * 0.42, 1.76, -2.33)
		for i in 14:
			var a := TAU * i / 14.0
			ell(c + Vector3(cos(a) * 0.15, sin(a) * 0.15, 0.01 * (i % 2)), Vector3.ONE * (0.036 if i % 2 else 0.028), [Color("#fff3ea"), Color("#7fa85c"), Color(["#f07f9c", "#ffd24a", "#c86ad0", "#ef4a50"][k])][i % 3], 7, 5)


func _lane_bench(at: Vector3) -> void:
	for s: float in [-0.68, 0.68]:
		b(at.x + s - 0.05, at.x + s + 0.05, 0.0, 0.44, at.z - 0.24, at.z + 0.2, IRON)
		b(at.x + s - 0.04, at.x + s + 0.04, 0.44, 0.92, at.z - 0.28, at.z - 0.22, IRON)
	for i in 4:
		b(at.x - 0.85, at.x + 0.85, 0.44, 0.475, at.z - 0.20 + i * 0.105, at.z - 0.115 + i * 0.105, WOOD_L)
	for i in 3:
		b(at.x - 0.85, at.x + 0.85, 0.58 + i * 0.13, 0.67 + i * 0.13, at.z - 0.22, at.z - 0.19, WOOD_L)


## 花田边上一道矮的白木栅
func _fence_low() -> void:
	var white := Color("#efe9dc")
	for seg: Array in [[12.6, 18.9]]:
		var x: float = seg[0]
		while x <= seg[1]:
			prism([Vector2(-0.04, 0.0), Vector2(0.04, 0.0), Vector2(0.04, 0.44), Vector2(0.0, 0.52), Vector2(-0.04, 0.44)], -0.012, 0.012, white, Transform3D(Basis.IDENTITY, Vector3(x, 0, -2.72)))
			x += 0.21
		for y: float in [0.14, 0.34]:
			b(seg[0] - 0.06, seg[1] + 0.06, y, y + 0.045, -2.75, -2.73, white)


func _sign_board() -> void:
	pole(Vector3(1.5, 0, -1.95), 0.05, 1.5, WOOD_D, 0.045, 7)
	bx("deck", 0.85, 2.15, 1.02, 1.52, -1.95, -1.90)
	_label("花堤", Vector3(1.5, 1.33, -1.885), 0.0054, Color("#f6efdf"))
	_label("← 河湾", Vector3(1.5, 1.11, -1.885), 0.0030, Color("#f6efdf"))


# ---------------------------------------------------------------- 灯

func _lights() -> void:
	_begin()
	light_string(Vector3(LANE - 2.6, 3.0, -3.3), Vector3(LANE + 2.6, 3.0, -3.3), 0.4, 14, ["#ffe2b0", "#ffc48a"])
	for i in 5:   # 林荫道两边一盏盏地灯，一直亮到亭子
		for s: float in [-1.0, 1.0]:
			lantern_post(Vector3(LANE + s * 1.95, 0.02, -5.6 - i * 8.0))
	light_string(Vector3(20.6, 3.0, -2.7), Vector3(27.4, 2.7, -2.2), 0.5, 16, ["#ffe2b0", "#ffc48a"])
	pole(Vector3(27.4, 0, -2.2), 0.04, 2.8, WOOD_D, 0.035, 6)
	part("strings")
	globe_lamp(Vector3(12.0, 0, -2.5), 3.1)
	for k: Array in [[3.6, 2.6, 1.25], [LANE, 2.9, 1.5], [16.6, 2.7, 1.3], [22.4, 2.7, 1.5], [29.0, 2.6, 1.35]]:
		_flood(Vector3(k[0], k[1], 0.5), Color(1.0, 0.78, 0.54), 6.8, k[2])
	# 树底下往上打的光：花一团团地亮起来
	for k: Array in [[LANE, 1.5, -7.0, 8.0, 1.1], [LANE, 1.8, -18.0, 12.0, 1.0], [20.4, 1.4, -2.2, 6.0, 1.1]]:
		_add_lamp(Vector3(k[0], k[1], k[2]), Color(1.0, 0.72, 0.52), k[3], k[4])
		(lamps[-1][0] as OmniLight3D).omni_attenuation = 0.55


# ---------------------------------------------------------------- 四季

func set_season(season: String) -> void:
	super.set_season(season)
	var s: Dictionary = SEASONS[season]
	for m: ShaderMaterial in [_bloom, _plum]:
		m.set_shader_parameter("lit_col", Color(str(s.lit)))
		m.set_shader_parameter("dark_col", Color(str(s.dark)))
	_plum.set_shader_parameter("eye", Color("#ffd86a"))
	if season == "autumn":   # 平地是草，不是满山红叶：黄里带绿
		for c: Array in [["leaf_a", "#b3a24c"], ["leaf_b", "#cdb25c"], ["leaf_c", "#86893f"], ["bloom", "#e2a236"]]:
			_land.set_shader_parameter(c[0], Color(c[1]))
	_land.set_shader_parameter("snow_min", 0.8 if season == "winter" else 0.0)
	_leaf.set_shader_parameter("leaf", Color(str(s.leaf)))
	_leaf.set_shader_parameter("leaf2", Color(str(s.leaf2)))
	for g: Node3D in _groves:
		for c in g.get_children():
			var piece := str(c.get_meta("piece"))
			(c as Node3D).visible = piece == "wood" or piece == {"spring": "bloom", "summer": "leaf", "autumn": "leaf", "winter": "plum"}[season]
	_field.visible = season != "winter"
	var fm: ShaderMaterial = _field.material_override
	fm.set_shader_parameter("kind", int(s.kind))
	fm.set_shader_parameter("stem", Color(str(s.stem)))
	for i in 4:
		fm.set_shader_parameter("c%d" % i, Color(str(s.bands[i])))
	fm.set_shader_parameter("tall", float(s.tall))
	var fall: Array = s.fall
	(_litter[0] as Node3D).visible = not fall.is_empty()
	_drift.visible = season in ["spring", "autumn"]
	_drift.emitting = _drift.visible
	if fall.is_empty():
		return
	var mm: MultiMesh = _litter[1]
	mm.visible_instance_count = mm.instance_count if season != "winter" else mm.instance_count / 5
	for i in mm.instance_count:
		mm.set_instance_color(i, Color(str(fall[(i * 7) % fall.size()])))
	_drift.color = Color(str(fall[1]))
