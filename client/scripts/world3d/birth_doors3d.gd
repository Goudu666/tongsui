extends "res://scripts/world3d/place3d.gd"
## 投胎那一夜的两扇门（ui/birth_gate.gd 摆镜头、推门；设计见 docs/BIRTH.md 第九节）。
## 一条夜里的胡同，灰砖墙上并排两座一模一样的门楼，中间一盏路灯。门后头是谁家，看不出来：
## 只有推的时候门缝里漏出来的光说一点。左边是我，右边是 TA。
##
## 坐标照 set3d：X 往右，墙面在 Z = 0，人站在 +Z。门扇是单独的节点（leaves），绕门轴转。

const DOOR_X := [-2.75, 2.75]
const W := 1.72     ## 门洞多宽
const H := 2.72     ## 门洞多高
const DEEP := 0.52  ## 门洞多深
const COUPLET := ["岁岁平安日", "年年好时光"]  ## 上联在右
## 门里的人都得脸朝外：人群图（art3d/crowd）里正脸的那几格
const FRONT := {"man": [0, 1], "woman": [10, 8, 9], "old": [7, 4, 5], "kid": [14, 12, 15, 13]}
const LACQUER := Color("#2a2027")
const STONE := Color("#9a948b")
const STONE_L := Color("#b9b2a6")

var leaves: Array = []   ## 每扇门 [左扇, 右扇]
const FACE_LAMP := 0.45  ## 门里那盏灯就在人背后，照足了脸晒成一片黄，五官都没了

var glows: Array = []    ## 门后头那盏灯（OmniLight3D，带影子）
var backs: Array = []    ## 门后头那面亮的（MeshInstance3D，自己发光，颜色跟着等级走）
var slits: Array = []    ## 门缝里那条亮线


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 713
	look = p_look
	_base_mats()
	extra_mats.merge({
		"lane": [2, "#77727a", "#3c3942", Vector2(0.62, 0.42), 0.85, 1.2, 0.3, 0.2, 0.0],
		"wallb": [1, "#6d6870", "#4a4650", Vector2(0.27, 0.07), 0.9, 1.0, 0.7, 0.16, 0.0],
		"roof": [11, "#46434d", "#000000", Vector2(0.2, 0.26), 0.8, 1.2, 0.2, 0.14, 0.0],
		"plank": [4, "#33262c", "#1c1419", Vector2(0.21, 1.0), 0.5, 1.0, 0.35, 0.08, 0.0],
	})
	_begin()
	bx("lane", -14.0, 14.0, -0.2, 0.0, -0.3, 9.0)
	bx("curb", -14.0, 14.0, 0.0, 0.12, 0.0, 0.34)
	_wall()
	for i in 2:
		_porch(DOOR_X[i])
	_clutter()
	_far()
	part("lane")
	for i in 2:
		_inside(i)
		_leaves(i)
	globe_lamp_mid()
	set_look(look)
	set_season(season)


func _wall() -> void:
	var hole := W / 2.0 + 0.02
	var xs := [-14.0, DOOR_X[0] - hole, DOOR_X[0] + hole, DOOR_X[1] - hole, DOOR_X[1] + hole, 14.0]
	for k in [0, 2, 4]:
		bx("wallb", xs[k], xs[k + 1], 0.0, 4.1, -DEEP, 0.0)
		bx("stone", xs[k], xs[k + 1], 0.0, 0.62, -DEEP, 0.045)
	for x in DOOR_X:
		bx("wallb", x - hole, x + hole, H, 4.1, -DEEP, 0.0)
	# 墙头：两层叠涩、一溜瓦
	bx("wallb", -14.0, 14.0, 4.1, 4.2, -DEEP - 0.05, 0.08)
	bx("wallb", -14.0, 14.0, 4.2, 4.3, -DEEP - 0.1, 0.15)
	bc("roof", Vector3(0, 4.46, 0.02), Vector3(28.0, 0.09, 0.72), 0.0, 0.5)
	for i in 94:
		var x := -14.0 + i * 0.3
		rod([Vector3(x, 4.33, 0.33), Vector3(x, 4.62, -0.24)], 0.045, Color("#4d4a55"), 5)
		cyl("c", Vector3(x, 4.27, 0.335), 0.05, 0.05, 0.05, 8, Color("#5b5762"))


## 一座门楼：石头门框、过梁、两级台阶、一对抱鼓石、两边褪了色的春联、上头一溜檐
func _porch(x: float) -> void:
	var w := W / 2.0
	for s in [-1.0, 1.0]:
		b(x + s * (w + 0.13) - 0.14, x + s * (w + 0.13) + 0.14, 0.0, H + 0.05, -DEEP + 0.05, 0.14, STONE)
		b(x + s * (w + 0.13) - 0.18, x + s * (w + 0.13) + 0.18, 0.0, 0.34, -DEEP + 0.1, 0.2, STONE_L)
		# 抱鼓石
		b(x + s * (w + 0.2) - 0.15, x + s * (w + 0.2) + 0.15, 0.24, 0.5, 0.12, 0.62, STONE_L)
		prism(arc(0.0, 0.0, 0.24, 0.24, 18, 0.0, TAU - 0.35), -0.11, 0.11, STONE, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(x + s * (w + 0.2), 0.74, 0.38)))
		prism(arc(0.0, 0.0, 0.13, 0.13, 14, 0.0, TAU - 0.4), 0.11, 0.13, STONE_L, Transform3D(Basis(Vector3.UP, s * PI / 2.0), Vector3(x + s * (w + 0.2), 0.74, 0.38)), "flat")
		# 春联：去年的，边角卷了
		f(x + s * (w + 0.52) - 0.13, x + s * (w + 0.52) + 0.13, 0.96, 2.42, 0.012, Color("#9c3330"))
		for k in 5:
			_label(COUPLET[0 if s > 0.0 else 1][k], Vector3(x + s * (w + 0.52), 2.24 - k * 0.27, 0.03), 0.0048, Color("#2b1a1c")).font = P.serif()
	b(x - w - 0.34, x + w + 0.34, H, H + 0.26, -DEEP + 0.05, 0.18, STONE)
	b(x - w - 0.42, x + w + 0.42, H + 0.26, H + 0.33, -DEEP + 0.05, 0.26, STONE_L)
	# 门簪：四颗
	for k in 4:
		prism(arc(x - 0.54 + k * 0.36, H + 0.13, 0.075, 0.075, 6, 0.0, TAU - 0.9), 0.18, 0.26, Color("#8e3b36"))
	# 门檐
	bc("roof", Vector3(x, H + 0.72, 0.34), Vector3(W + 1.5, 0.08, 1.05), 0.0, 0.42)
	for k in 11:
		var rx := x - W / 2.0 - 0.7 + k * 0.312
		rod([Vector3(rx, H + 0.55, 0.83), Vector3(rx, H + 0.98, -0.12)], 0.05, Color("#4d4a55"), 6)
		cyl("c", Vector3(rx, H + 0.48, 0.835), 0.055, 0.055, 0.05, 8, Color("#5b5762"))
	b(x - W / 2.0 - 0.7, x + W / 2.0 + 0.7, H + 0.36, H + 0.44, 0.0, 0.6, Color("#3a2a2c"))
	for k in 6:
		b(x - W / 2.0 - 0.6 + k * 0.56, x - W / 2.0 - 0.54 + k * 0.56, H + 0.32, H + 0.4, 0.0, 0.78, Color("#4c3634"))
	# 台阶、门槛
	b(x - w - 0.46, x + w + 0.46, 0.0, 0.12, 0.0, 0.92, STONE_L)
	b(x - w - 0.2, x + w + 0.2, 0.12, 0.24, 0.0, 0.52, STONE)
	b(x - w, x + w, 0.12, 0.36, -0.3, -0.16, Color("#4a342e"))


## 门后头：一小截过道。墙和地是真的，尽头一面亮的
func _inside(i: int) -> void:
	var x: float = DOOR_X[i]
	_begin()
	bx("c", x - 1.9, x + 1.9, 0.0, 0.24, -6.0, -DEEP, Color("#b8a893"))
	bx("c", x - 2.0, x - 1.6, 0.0, 4.0, -6.0, -DEEP, Color("#d8ccb8"))
	bx("c", x + 1.6, x + 2.0, 0.0, 4.0, -6.0, -DEEP, Color("#d8ccb8"))
	part("inside%d" % i, false)
	var back := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.3, 3.9)
	back.mesh = q
	back.position = Vector3(x, 1.95, -5.8)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color.BLACK
	back.material_override = m
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(back)
	backs.append(back)
	var slit := MeshInstance3D.new()
	var sq := BoxMesh.new()
	sq.size = Vector3(0.022, H - 0.4, 0.004)
	slit.mesh = sq
	slit.position = Vector3(x, 0.36 + (H - 0.4) / 2.0, -0.2)
	slit.material_override = m.duplicate()
	slit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(slit)
	slits.append(slit)
	var l := OmniLight3D.new()
	l.position = Vector3(x, 1.75, -2.6)
	l.omni_range = 11.0
	l.omni_attenuation = 0.35
	l.light_energy = 0.0
	l.shadow_enabled = true
	l.shadow_bias = 0.06
	l.visible = false
	add_child(l)
	glows.append(l)


## 两扇黑漆木门：门钉、铜门环，门轴在两边
func _leaves(i: int) -> void:
	var x: float = DOOR_X[i]
	var pair: Array = []
	for s in [-1.0, 1.0]:
		_begin()
		var w := W / 2.0 - 0.006
		var a := 0.0 if s < 0.0 else -w
		bx("plank", a, a + w, 0.0, H - 0.3, -0.05, 0.05)
		for y in [0.18, 1.12, 2.16]:
			b(a + 0.03, a + w - 0.03, y, y + 0.1, 0.05, 0.075, LACQUER.lightened(0.08))
		var side := a + w - 0.2 if s < 0.0 else a + 0.2
		for r_ in 4:
			for c in 4:
				ell(Vector3(a + 0.12 + c * 0.2, 0.42 + r_ * 0.21 + (0.94 if r_ > 1 else 0.0), 0.055), Vector3(0.026, 0.026, 0.02), BRASS, 8, 5)
		# 铜门环：兽面一块圆铜，挂一个圈
		ell(Vector3(side, 1.38, 0.06), Vector3(0.09, 0.1, 0.035), BRASS, 12, 7)
		ell(Vector3(side, 1.36, 0.09), Vector3(0.035, 0.03, 0.03), BRASS.darkened(0.25), 8, 5)
		var ring: Array = []
		for k in 15:
			var t := TAU * k / 14.0
			ring.append(Vector3(side + sin(t) * 0.085, 1.27 + cos(t) * 0.085, 0.1))
		rod(ring, 0.013, BRASS.lightened(0.1), 6)
		var n := part("leaf%d%d" % [i, int(s)], true, Vector3(x + s * W / 2.0, 0.3, -0.2))
		pair.append(n)
	leaves.append(pair)


## 门后头站着谁（推开以前才搭，免得从门缝里先看出来）。穷的那两家是一院子人挤过来看孩子，富的那家是两排人和一盏吊灯
var _met := {}


func _guest(kind: String, at: Vector3, h: float, turn: int, top := Color.WHITE) -> void:
	var n: int = _met.get(kind, 0)
	_met[kind] = n + 1
	person(kind, at, h, top, 0.0, turn, FRONT[kind][n % FRONT[kind].size()])


func dress(i: int, tier: int) -> void:
	var x: float = DOOR_X[i]
	_begin()
	match tier:
		0:
			for p in [["kid", -0.62, -0.95, 1.05], ["kid", 0.5, -0.9, 0.98], ["old", -0.3, -1.45, 1.6], ["woman", 0.24, -1.35, 1.62], ["man", 0.72, -1.8, 1.74], ["woman", -0.78, -1.9, 1.6],
					["man", -0.42, -2.4, 1.76], ["old", 0.36, -2.5, 1.6], ["kid", 0.02, -0.8, 0.86], ["man", 0.9, -2.9, 1.75], ["woman", -0.9, -3.0, 1.62], ["old", 0.02, -3.2, 1.62]]:
				_guest(p[0], Vector3(x + p[1], 0.24, p[2]), p[3], 1 if p[1] < 0.0 else -1)
			for p in [[-0.98, 1.5, -1.3], [0.96, 1.72, -1.5], [-0.1, 2.06, -2.2]]:
				ell(Vector3(x + p[0], p[1], p[2]), Vector3(0.1, 0.13, 0.1), Color("#ffd58c"), 10, 7, "glow")
				rod([Vector3(x + p[0], p[1] + 0.12, p[2]), Vector3(x + p[0], p[1] + 0.3, p[2])], 0.012, WOOD_D, 5)
		1:
			for p in [["woman", -0.45, -1.2, 1.62], ["man", 0.4, -1.5, 1.75], ["kid", 0.02, -0.95, 1.0], ["old", -0.85, -2.4, 1.6], ["woman", 0.85, -2.7, 1.6], ["kid", 0.7, -1.1, 1.12]]:
				_guest(p[0], Vector3(x + p[1], 0.24, p[2]), p[3], 1 if p[1] < 0.0 else -1)
			rod([Vector3(x - 1.6, 2.42, -2.0), Vector3(x + 1.6, 2.42, -2.0)], 0.01, IRON, 5)
			for k in 5:
				f(x - 1.2 + k * 0.5, x - 0.86 + k * 0.5, 1.86 + 0.1 * (k % 2), 2.42, -2.0, [Color("#7f95a5"), Color("#c98a5a"), Color("#e4dcc8"), Color("#6f8b78"), Color("#b5646a")][k])
		2:
			for p in [["man", -0.42, -1.7, 1.75], ["woman", 0.36, -1.6, 1.63], ["old", 0.88, -2.5, 1.6]]:
				_guest(p[0], Vector3(x + p[1], 0.24, p[2]), p[3], 1 if p[1] < 0.0 else -1)
			bulb(x, 2.3, 3.6, -2.0, Color("#4f8f80"))
		3:
			for p in [["man", -0.62, -1.7, 1.77], ["woman", 0.6, -1.7, 1.65], ["old", 0.0, -2.8, 1.64]]:
				_guest(p[0], Vector3(x + p[1], 0.24, p[2]), p[3], 1 if p[1] < 0.0 else -1)
			b(x - 0.5, x + 0.5, 0.24, 0.25, -5.0, -DEEP, Color("#a8433c"))
			for s in [-1.0, 1.0]:
				lathe(Vector3(x + s * 1.2, 0.24, -1.9), [[0.17, 0.0], [0.2, 0.3], [0.17, 0.34]], Color("#d8cbb0"), 12)
				ell(Vector3(x + s * 1.2, 0.98, -1.9), Vector3(0.3, 0.42, 0.24), Color("#4c7a58"), 9, 7)
		_:
			b(x - 0.36, x + 0.36, 0.24, 0.256, -5.6, -DEEP + 0.3, Color("#a5272f"))
			for s in [-1.0, 1.0]:
				b(x + s * 0.34 - 0.025, x + s * 0.34 + 0.025, 0.256, 0.262, -5.6, -DEEP + 0.3, BRASS)
				var kinds := ["woman", "man", "woman", "man"] if s < 0.0 else ["old", "woman", "man", "woman"]
				for k in 4:
					_guest(kinds[k], Vector3(x + s * (0.6 + 0.09 * k), 0.24, -0.95 - k * 0.85), 1.68, 1 if s < 0.0 else -1, Color("#2f3440"))
				lathe(Vector3(x + s * 1.4, 0.24, -5.0), [[0.2, 0.0], [0.2, 0.1], [0.14, 0.18], [0.12, 3.0], [0.2, 3.1]], Color("#efe7d6"), 14)
			# 吊灯
			rod([Vector3(x, 4.0, -2.9), Vector3(x, 2.9, -2.9)], 0.016, BRASS, 6)
			for ring in [[0.62, 2.62, 10], [0.36, 2.86, 7]]:
				for k in int(ring[2]):
					var a: float = TAU * k / float(ring[2])
					var at := Vector3(x + cos(a) * ring[0], ring[1], -2.9 + sin(a) * ring[0] * 0.7)
					rod([Vector3(x, float(ring[1]) + 0.12, -2.9), at], 0.012, BRASS, 5)
					cyl("c", at, 0.018, 0.018, 0.1, 6, PAPER_C)
					ell(at + Vector3(0, 0.15, 0), Vector3(0.032, 0.06, 0.032), Color("#ffe9ae"), 7, 5, "glow")
					ell(at - Vector3(0, 0.08, 0), Vector3(0.022, 0.05, 0.022), Color("#e8f3f4"), 6, 4, "flat")
	part("who%d" % i, false)
	(_mats.crowdcard as ShaderMaterial).set_shader_parameter("lamp_k", FACE_LAMP)


func _clutter() -> void:
	_bike(Vector3(5.75, 0.0, 0.42), 0.12, false, "metal_green")
	for k in 2:
		lathe(Vector3(-5.1 + k * 0.62, 0.0, 0.42), [[0.2, 0.0], [0.27, 0.2], [0.3, 0.42], [0.26, 0.44], [0.0, 0.4]], Color("#7d5a48"), 14)
		ell(Vector3(-5.1 + k * 0.62, 0.62, 0.42), Vector3(0.32, 0.26, 0.28), Color("#3d5a4c"), 9, 6)
	briquettes(6.9, 0.3, 5, 6)


## 墙后头：黑下来的屋顶、几扇远处亮着的窗
func _far() -> void:
	for i in 9:
		var x := -15.0 + i * 3.7
		var h := 5.6 + _rng.randf() * 3.4
		bx("plaster_far", x, x + 3.0, 0.0, h, -16.0, -12.0)
		for k in 4:
			if _rng.randf() < 0.5:
				bx("glow" if _rng.randf() < 0.45 else "flat", x + 0.4 + (k % 2) * 1.2, x + 0.9 + (k % 2) * 1.2, h - 1.3 - (k / 2) * 0.0, h - 0.7, -12.0, -11.98, Color("#3a3f5a"))


func globe_lamp_mid() -> void:
	_begin()
	globe_lamp(Vector3(0.0, 0.0, 0.42), 3.1)
	part("lamp", false)


## 门开到几成（0 关着，1 大敞），jolt 是推的时候抖的那一点
func swing(i: int, open: float, jolt := 0.0) -> void:
	var a := open * deg_to_rad(104.0)
	(leaves[i][0] as Node3D).rotation.y = a + jolt
	(leaves[i][1] as Node3D).rotation.y = -a - jolt * 0.8


## 门后头多亮（0~1）、什么颜色
func shine(i: int, k: float, col: Color, crack := 0.0) -> void:
	var l: OmniLight3D = glows[i]
	l.visible = k > 0.02
	l.light_color = col
	l.light_energy = 3.2 * k
	((backs[i] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = col.lerp(Color.WHITE, 0.2 * k) * (0.86 * k)
	((slits[i] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = col.lerp(Color.WHITE, 0.5) * maxf(k, crack)
	(slits[i] as Node3D).visible = maxf(k, crack) > 0.01 and absf((leaves[i][0] as Node3D).rotation.y) < 0.12
