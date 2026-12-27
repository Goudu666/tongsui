extends "res://scripts/world3d/vista3d.gd"
## 长城（content/maps/greatwall.yaml，宽 34 米）：站在城墙顶上，外头是云海和一层层的山，城墙自己盘到天边去。
##   0..12 上来那一段（卖纪念章的、望远镜），12.5..20.5 敌楼（三个箭窗正对着云海），21..34 往高处去那一段（石碑、歇脚的石凳）。
## 走道 z -2.1..1.5；朝外（-z）是垛墙，镜头这边切开。远山烘在 art3d/vista/greatwall.res。

const W := 34.0
const Z_OUT := -2.1      ## 垛墙里皮
const Z_IN := 1.5
const T0 := 12.5         ## 敌楼左右
const T1 := 20.5
const LIME := Color("#d8cdb6")
const STONE := Color("#b7ab95")


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 1368
	look = p_look
	_base_mats()
	extra_mats.merge({
		"wbrick": [1, "#8b9396", "#a3aaaa", Vector2(0.42, 0.13), 0.9, 0.7, 0.4, 0.09, 0.0],
		"wfloor": [2, "#bdb49f", "#8b8472", Vector2(0.44, 0.44), 0.9, 1.0, 0.45, 0.14, 0.0],
		"wstone": [2, "#a7aba6", "#7f8482", Vector2(0.9, 0.34), 0.88, 1.0, 0.4, 0.12, 0.0],
	})
	open_dry.append(_dry_lo.size())
	_dry(Vector3(T0, -0.05, -3.4), Vector3(T1, 3.5, 1.0))
	hills("greatwall")
	cloud_sea(-3.4, -150.0, 190.0, -7.0, -225.0, 150, 90)
	_begin()
	_walk()
	part("walk")
	_begin()
	_tower()
	part("tower")
	_begin()
	_stand()
	_scope(9.4)
	_stele(24.6)
	_bench(28.2)
	part("things")
	_begin()
	_pine(Vector3(5.9, -1.9, -4.0), 1.0, 1.0)
	_pine(Vector3(31.6, -2.0, -4.3), 1.25, -1.0)
	part("pines")
	# 墙外两棵黄栌，秋天红得像着了火：青砖灰、天蓝，就等这一笔
	_begin()
	_tree(Vector3(27.3, -2.4, -4.8), 1.15, "maple")
	_tree(Vector3(8.2, -2.6, -5.0), 1.1, "maple")
	part("maples")
	_flags()
	_lights()
	pigeons(Vector3(22.0, 5.4, -26.0), 7, 9.0)
	night_wall = 0.85
	set_look(look)
	_props_in(["winter"], [["snow_heap", Vector3(2.0, 0, -1.5), 0.0, 0.7], ["snow_bank", Vector3(30.4, 0, -1.55), 0.0, 0.7]], [[1.0, 11.6, 0.4], [21.4, 33.0, 0.5]])
	set_season(season)


# ---------------------------------------------------------------- 城墙

func _walk() -> void:
	bx("wfloor", -14.0, 48.0, -0.12, 0.0, -2.6, Z_IN)
	bx("wstone", -14.0, 48.0, -0.34, -0.12, -2.6, Z_IN + 0.06)      # 青石压边
	bx("wbrick", -14.0, 48.0, -7.0, -0.34, -2.9, Z_IN)
	# 墙根一道排水的石槽
	bx("wstone", -14.0, T0, 0.0, 0.05, Z_OUT + 0.02, Z_OUT + 0.18)
	bx("wstone", T1, 48.0, 0.0, 0.05, Z_OUT + 0.02, Z_OUT + 0.18)
	_battlement(-14.0, T0 - 0.35)
	_battlement(T1 + 0.35, 48.0)
	# 砖缝里的草
	_tufts(0.5, 12.0, Z_OUT + 0.1, Z_OUT + 0.35, 16, 0.13)
	_tufts(21.0, 33.5, Z_OUT + 0.1, Z_OUT + 0.35, 16, 0.13)
	_tufts(0.5, 33.5, 1.3, 1.48, 18, 0.10)


## 垛墙：一道矮墙，上头一个垛子一个豁口。豁口里看得见云
func _battlement(x0: float, x1: float) -> void:
	var low := 0.58
	var pitch := 2.3
	bx("wbrick", x0, x1, 0.0, low, Z_OUT - 0.42, Z_OUT)
	bx("wstone", x0, x1, low, low + 0.05, Z_OUT - 0.45, Z_OUT + 0.03)
	var n := int((x1 - x0) / pitch)
	var off := (x1 - x0 - n * pitch) * 0.5
	for i in n:
		var a := x0 + off + i * pitch + 0.42
		var c := a + 1.2
		bx("wbrick", a, c, low + 0.05, 1.28, Z_OUT - 0.42, Z_OUT)
		# 顶上两坡的压砖
		prism([Vector2(a - 0.05, 1.28), Vector2(c + 0.05, 1.28), Vector2(c - 0.02, 1.35), Vector2(a + 0.02, 1.35)], Z_OUT - 0.46, Z_OUT + 0.04, STONE)
		prism([Vector2(a + 0.02, 1.35), Vector2(c - 0.02, 1.35), Vector2(c - 0.10, 1.40), Vector2(a + 0.10, 1.40)], Z_OUT - 0.36, Z_OUT - 0.06, STONE.lightened(0.08))
		# 瞭望孔：斜着的石框，里头黑
		var m := (a + c) * 0.5
		f(m - 0.17, m + 0.17, 0.78, 1.06, Z_OUT + 0.004, LIME.darkened(0.1))
		f(m - 0.11, m + 0.11, 0.82, 1.02, Z_OUT + 0.010, Color("#39332d"))


# ---------------------------------------------------------------- 敌楼

func _tower() -> void:
	var zb := -3.2
	var top := 3.05
	# 后墙：三个拱窗，望出去全是云
	var wins := [T0 + 1.75, (T0 + T1) * 0.5, T1 - 1.75]
	var x := T0
	for w: float in wins:
		bx("wbrick", x, w - 0.62, 0.0, top + 0.3, zb - 0.55, zb)
		bx("wbrick", w - 0.62, w + 0.62, 0.0, 0.62, zb - 0.55, zb)
		bx("wstone", w - 0.70, w + 0.70, 0.62, 0.70, zb - 0.60, zb + 0.10)
		_arch(w, 0.62, 1.62, top + 0.3, zb - 0.55, zb)
		x = w + 0.62
	bx("wbrick", x, T1, 0.0, top + 0.3, zb - 0.55, zb)
	# 走道往里接到后墙
	bx("wfloor", T0, T1, -0.12, 0.0, zb, -2.6)
	bx("wbrick", T0 - 0.3, T1 + 0.3, -7.0, -0.12, zb - 0.7, -2.6)
	# 两头的门：石头拱门，人从里头穿过去
	for s in [[T0 - 0.35, T0 + 0.35], [T1 - 0.35, T1 + 0.35]]:
		bx("wbrick", s[0], s[1], 0.0, top + 0.3, zb - 0.55, -1.35)
		bx("wbrick", s[0], s[1], 2.55, top + 0.3, -1.35, 1.0)
		bx("wstone", s[0] - 0.05, s[1] + 0.05, 2.40, 2.58, -1.45, 1.02)
		bx("wstone", s[0] - 0.04, s[1] + 0.04, 0.0, 0.55, -1.45, -1.30)
	# 顶上：叠涩出檐、女墙
	bx("wstone", T0 - 0.55, T1 + 0.55, top + 0.3, top + 0.42, zb - 0.8, 1.12)
	bx("wbrick", T0 - 0.45, T1 + 0.45, top + 0.42, top + 0.62, zb - 0.7, 1.04)
	for i in 6:
		var a := T0 - 0.42 + i * 1.56
		bx("wbrick", a, a + 0.92, top + 0.62, top + 1.35, 0.72, 1.04)
		bx("wbrick", a, a + 0.92, top + 0.62, top + 1.35, zb - 0.7, zb - 0.38)
	# 里头：两根砖柱撑着，柱间发券的影子；墙上一盏马灯，地上一溜条石
	for px in [T0 + 2.85, T1 - 2.85]:
		bx("wbrick", px - 0.28, px + 0.28, 0.0, top + 0.3, zb, zb + 0.42)
		bx("wstone", px - 0.33, px + 0.33, 0.0, 0.28, zb, zb + 0.47)
		bx("wstone", px - 0.33, px + 0.33, 2.05, 2.20, zb, zb + 0.47)
	bx("wstone", T0 + 3.3, T1 - 3.3, 0.0, 0.40, zb + 0.02, zb + 0.52)     # 窗底下的条石，坐得下两个人
	_label("敌 楼", Vector3((T0 + T1) * 0.5, 2.98, zb + 0.02), 0.0062, Color("#6a5c48"))
	for s2 in [T0 + 0.9, T1 - 0.9]:
		rod([Vector3(s2, 2.3, zb), Vector3(s2, 2.42, zb + 0.22), Vector3(s2, 2.30, zb + 0.30)], 0.018, IRON, 5)
		b(s2 - 0.09, s2 + 0.09, 1.98, 2.26, zb + 0.21, zb + 0.39, IRON)
		bx("glow", s2 - 0.07, s2 + 0.07, 2.0, 2.22, zb + 0.23, zb + 0.40, Color("#ffd9a0"))


## 一个拱洞上头那块砖：中间让出半圆，拱边一圈竖砖
func _arch(cx: float, r0: float, y: float, top: float, z0: float, z1: float) -> void:
	var p: Array = [Vector2(cx - r0, y), Vector2(cx - r0, top), Vector2(cx + r0, top), Vector2(cx + r0, y)]
	p.append_array(arc(cx, y, r0, r0, 12, 0.0, PI))
	prism(p, z0, z1, Color("#b3a68e"))
	for i in 13:
		var a := PI * (i + 0.5) / 13.0
		r(Vector3(cx + cos(a) * (r0 + 0.10), y + sin(a) * (r0 + 0.10), z1 + 0.01), Vector3(0.20, 0.115, 0.05), 0.0, 0.0, a, Color("#cfc2a8") if i % 2 else Color("#a99b81"))


# ---------------------------------------------------------------- 上头的东西

## 卖纪念章、矿泉水的小摊：一把红伞，一块绒布上别满了章
func _stand() -> void:
	b(3.0, 5.0, 0.66, 0.72, -1.75, -0.95, WOOD_L)
	drape(3.0, 5.0, 0.03, 0.68, -0.94, Color("#a83a36"), 7, 1.0, 0.0, 0.02)
	r(Vector3(4.0, 0.92, -1.62), Vector3(1.8, 0.46, 0.03), 0.0, -0.35, 0.0, Color("#2c3f5c"))
	for i in 24:
		var c := Vector3(3.22 + (i % 8) * 0.22, 0.78 + (i / 8) * 0.12, -1.545 - (i / 8) * 0.045)
		ell(c, Vector3(0.042, 0.042, 0.014), [BRASS, Color("#c8483e"), TIN][(i * 7) % 3], 8, 4, "flat")
	for i in 5:
		cyl("c", Vector3(3.18 + i * 0.13, 0.72, -1.08), 0.033, 0.033, 0.19, 7, Color("#cfe6ee"))
		cyl("c", Vector3(3.18 + i * 0.13, 0.91, -1.08), 0.016, 0.016, 0.04, 6, Color("#3d8fbf"))
	pole(Vector3(4.95, 0.0, -1.5), 0.024, 2.45, WOOD, 0.024, 7)
	var n := 12
	for i in n:
		var a := TAU * i / n
		var g := TAU * (i + 1) / n
		var col := Color("#c8453c") if i % 2 else Color("#f0e6d2")
		var o := Vector3(4.6, 2.62, -1.4)
		_tri(_tool("c"), o, o + Vector3(cos(g) * 1.25, -0.38, sin(g) * 0.95), o + Vector3(cos(a) * 1.25, -0.38, sin(a) * 0.95), Vector3.UP, col)
		_tri(_tool("c"), o, o + Vector3(cos(a) * 1.25, -0.38, sin(a) * 0.95), o + Vector3(cos(g) * 1.25, -0.38, sin(g) * 0.95), Vector3.DOWN, col.darkened(0.18))
	b(2.25, 2.85, 0.55, 1.25, -1.72, -1.66, Color("#f0e8d6"))
	_label("登城\n留念", Vector3(2.55, 0.92, -1.65), 0.0042, Color("#a83a36"))
	pole(Vector3(2.35, 0.0, -1.70), 0.018, 0.58, WOOD, 0.018, 5)
	pole(Vector3(2.75, 0.0, -1.70), 0.018, 0.58, WOOD, 0.018, 5)
	prop("stool", Vector3(5.5, 0, -1.3))


## 投币望远镜：架在豁口上，两个眼睛朝着山
func _scope(x: float) -> void:
	lathe(Vector3(x, 0.0, -1.55), [[0.20, 0.0], [0.20, 0.06], [0.07, 0.12], [0.055, 0.98], [0.09, 1.0], [0.09, 1.06]], Color("#3f6f78"), 12)
	r(Vector3(x, 1.24, -1.60), Vector3(0.30, 0.24, 0.44), 0.0, 0.10, 0.0, Color("#4f8a94"))
	for s in [-0.075, 0.075]:
		ell(Vector3(x + s, 1.28, -1.36), Vector3(0.05, 0.05, 0.05), Color("#22262c"), 8, 6)
		ell(Vector3(x + s, 1.22, -1.84), Vector3(0.065, 0.065, 0.04), Color("#22262c"), 8, 6)
	b(x - 0.05, x + 0.05, 1.05, 1.13, -1.42, -1.37, BRASS)


## 石碑：三个大字，描红
func _stele(x: float) -> void:
	b(x - 0.85, x + 0.85, 0.0, 0.22, -1.95, -1.15, Color("#9d917c"))
	b(x - 0.70, x + 0.70, 0.22, 0.40, -1.85, -1.25, Color("#aca089"))
	var p: Array = [Vector2(x + 0.52, 0.40), Vector2(x + 0.52, 1.98)]
	p.append_array(arc(x, 1.98, 0.52, 0.22, 10, 0.0, PI))
	p.append(Vector2(x - 0.52, 0.40))
	prism(p, -1.68, -1.44, Color("#c4b9a2"))
	_label("黄\n崖\n关", Vector3(x, 1.26, -1.43), 0.0088, Color("#b0352c"))


func _bench(x: float) -> void:
	for s in [-0.62, 0.62]:
		b(x + s - 0.13, x + s + 0.13, 0.0, 0.38, -1.62, -1.22, Color("#9d917c"))
	b(x - 0.95, x + 0.95, 0.38, 0.47, -1.68, -1.16, Color("#c0b49d"))


## 山松：斜着探出来，一层层平着长，四季都是绿的
func _pine(at: Vector3, s: float, side: float) -> void:
	var pts: Array = []
	for i in 7:
		var u := i / 6.0
		pts.append(at + Vector3(side * (sin(u * 2.4) * 0.75 + u * 0.35), u * 4.6, sin(u * 5.0) * 0.2) * s)
	for i in 6:
		rod([pts[i], pts[i + 1]], lerpf(0.17, 0.05, i / 5.0) * s, Color("#6a4d3a"), 7)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: Array in [[2, 1.1, 1.0], [3, -1.0, 0.9], [4, 0.9, 0.95], [4, -0.5, 0.7], [5, -0.6, 0.8], [5, 0.7, 0.7], [6, 0.1, 0.8]]:
		var c: Vector3 = pts[k[0]] + Vector3(side * float(k[1]) * s, 0.10, 0.0)
		rod([pts[k[0]], pts[k[0]].lerp(c, 0.5) + Vector3(0, 0.12, 0), c - Vector3(0, 0.06, 0)], 0.04 * s, Color("#6a4d3a"), 5)
		var w: float = float(k[2]) * s
		for j in 3:
			# 松针不画成阔叶：一层一层平着的云片，边上略毛，和国画里的松一个样子
			_crown(st, c + Vector3((j - 1) * w * 0.55, 0.06 * (1 - absi(j - 1)), 0.0), Vector3(w * 0.60, 0.22 * s, w * 0.5), 9, 0.24 * s)
	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE
	mat.set_shader_parameter("sway", 0.4)
	mat.set_shader_parameter("distant", true)
	var mi := MeshInstance3D.new()
	mi.name = "needles"
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)
	_foliage.append([mi, mat, "hedge"])


## 旌旗：红的黄的，插在垛子上，风一直吹
func _flags() -> void:
	for i in 7:
		var x: float = [1.35, 7.95, 11.6, 21.9, 26.4, 30.7, 34.8][i]
		var col: Color = [Color("#ff5a48"), Color("#ffc23e")][i % 2]
		_begin()
		pole(Vector3(x, 0.72, Z_OUT - 0.2), 0.022, 2.35, WOOD_D, 0.016, 6)
		ell(Vector3(x, 3.12, Z_OUT - 0.2), Vector3(0.035, 0.07, 0.035), BRASS, 7, 5)
		part("flagpole%d" % i)
		_begin()
		var st := _tool("flat")
		var cols := 8
		for k in cols:
			var u0 := float(k) / cols
			var u1 := float(k + 1) / cols
			var za := sin(u0 * 7.0 + i) * 0.09 * u0
			var zb := sin(u1 * 7.0 + i) * 0.09 * u1
			var h0 := 0.80 - 0.40 * u0
			var h1 := 0.80 - 0.40 * u1
			var a := Vector3(u0 * 0.95, -u0 * 0.10, za)
			var b2 := Vector3(u1 * 0.95, -u1 * 0.10, zb)
			var c := Vector3(u1 * 0.95, -h1 - u1 * 0.02, zb)
			var d := Vector3(u0 * 0.95, -h0 - u0 * 0.02, za)
			var tone := col.lightened(0.10 * sin(u0 * 7.0 + i))
			for q: Array in [[a, b2, c], [a, c, d]]:
				_tri(st, q[0], q[2], q[1], Vector3(-0.25, 0.5, 0.75), tone)   # 薄布透光，朝着天算亮暗
				_tri(st, q[0], q[1], q[2], Vector3(-0.25, 0.5, -0.75), tone)
		hang(Vector3(x + 0.02, 2.98, Z_OUT - 0.2), i * 1.7, 0.10)


func _lights() -> void:
	# 垛墙底下一盏盏矮灯，敌楼里两盏马灯。人的脸靠走道前头那几盏
	_begin()
	for x in [0.6, 6.9, 22.6, 27.0, 32.4]:
		pole(Vector3(x, 0.0, -1.95), 0.03, 2.25, IRON, 0.026, 6)
		b(x - 0.11, x + 0.11, 2.22, 2.52, -2.06, -1.84, IRON)
		bx("glow", x - 0.085, x + 0.085, 2.25, 2.48, -2.03, -1.83, Color("#ffdca6"))
		prism([Vector2(x - 0.17, 2.52), Vector2(x + 0.17, 2.52), Vector2(x, 2.66)], -2.12, -1.78, IRON)
		_flood(Vector3(x, 2.5, 0.35), Color(1.0, 0.80, 0.54), 7.0, 1.35)
	part("lampposts")
	for x in [T0 + 1.6, T1 - 1.6]:
		_add_lamp(Vector3(x, 2.35, -1.2), Color(1.0, 0.78, 0.50), 6.0, 1.3, 0.12)

