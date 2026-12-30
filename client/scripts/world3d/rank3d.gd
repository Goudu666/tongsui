extends RefCounted
## 手艺几级，定住一张图也看得出来（任务板 T-VIS-48）。三样：架势、手里的家伙、做出来的东西。
## skill 是 0 到 1（级数除以十）。0.5 是「一般」：没级数的事、街坊朋友都落在这儿，样子和从前一模一样。
## 架势是连着变的（raw 生、sure 熟）；家伙和成品分三档（tier），换档才重搭。
const Kit := preload("res://scripts/world3d/kit3d.gd")
const Ware := preload("res://scripts/world3d/ware3d.gd")
const Gear := preload("res://scripts/world3d/gear3d.gd")
const WORKS := ["res://art/paintings/blossom.jpg", "res://art/paintings/river.jpg"]      ## 高手画的（tools/art/paintings/make.py）

## 分三档的家伙。原点、朝哪、多大都和一般那件一样，手照原来的地方够
const RANKED := ["guitar", "book", "pad", "pen", "paddle", "palette", "brush", "own_pile_pen", "own_pile_read", "own_done", "own_pile_ball"]
const OWN := ["own_pile_pen", "own_pile_read", "own_done", "own_pile_ball", "own_strap", "own_bands"]


static func tier(skill: float) -> int:
	return 0 if skill < 0.35 else (2 if skill >= 0.75 else 1)


## 有多生：两级以下是 1，五级起是 0
static func raw(skill: float) -> float:
	return 1.0 - smoothstep(0.2, 0.5, skill)


## 有多熟：五级以下是 0，八级起是 1
static func sure(skill: float) -> float:
	return smoothstep(0.5, 0.8, skill)


## 手里这件是不是上一档的
static func stale(f: Node3D, kind: String) -> bool:
	return kind in RANKED and int((f.props[kind] as Node3D).get_meta("tier", 1)) != tier(f.skill)


## 上身的架势：生手缩着，肩膀端到耳朵边，脖子往前探；熟手腰背立着，肩膀沉下去打开
static func bearing(f: Node3D, p: Dictionary, k := 1.0) -> void:
	var a := raw(f.skill) * k
	var b := sure(f.skill) * k
	if a + b < 0.01:
		return
	f._bend(p, 0.15 * a - 0.09 * b, 0.0, 0.0, 0.0)
	f._add(p, "neck", Vector3(0.16 * a - 0.02 * b, 0.0, 0.0))
	for sg: float in [1.0, -1.0]:
		f._add(p, "cl_l" if sg > 0.0 else "cl_r", Vector3(0.0, -sg * (0.12 * a - 0.08 * b), sg * (0.17 * a - 0.04 * b)))


# ----------------------------------------------------------------------
# 画：生手画太阳和小房子，一般的画桥画树，高手是一张油画
# ----------------------------------------------------------------------

static func subject(skill: float, n: int, kid: bool) -> int:
	match tier(skill):
		0: return 2
		2: return 3 + n % 2
	return 2 if kid else n % 2


## 画到几成给着色器看。生手的线稿一上来就勾好了，不留一张白纸让人猜
static func shown(skill: float, prog: float) -> float:
	return lerpf([0.42, 0.26, 0.0][tier(skill)], 1.0, prog)


static func hang(m: ShaderMaterial, pick: int) -> void:
	if int(m.get_meta("pick", -1)) == pick:
		return
	m.set_meta("pick", pick)
	m.set_shader_parameter("subject", mini(pick, 3))
	if pick >= 3:
		m.set_shader_parameter("work", load(WORKS[(pick - 3) % WORKS.size()]))


# ----------------------------------------------------------------------
# 家伙。返回 false 的照原样搭（figure3d._build_prop、gear3d.gd）
# ----------------------------------------------------------------------

static func build(f: Node3D, kind: String, n: Node3D) -> bool:
	var t := tier(f.skill)
	n.set_meta("tier", t)
	var H: float = f.height
	match kind:
		"own_strap":
			_strap(f, n, H)
			return true
		"own_bands":
			_bands(f, n, H)
			return true
		"own_pile_pen", "own_pile_read":
			_pile(f, n, H, kind == "own_pile_pen", t)
			return true
		"own_done":
			_done(f, n, H, t)
			return true
		"own_pile_ball":
			_prize(f, n, H, t)
			return true
	if t == 1 or not kind in RANKED:
		return false
	match kind:
		"guitar":
			_guitar(f, n, H, t)
		"book":
			_book(f, n, t)
		"pad":
			_pad(f, n, H, t)
		"pen":
			_pen(f, n, H, t)
		"paddle":
			_paddle(f, n, H, t)
		"palette":
			_palette(f, n, H, t)
		"brush":
			_brush(f, n, H, t)
	return true


static func _box(st: SurfaceTool, size: Vector3, at: Vector3, H: float, turn := Basis.IDENTITY) -> void:
	Kit.box_into(st, size * H, Transform3D(turn, at * H))


static func _put(f: Node3D, n: Node3D, st: SurfaceTool, c: String, lined := true) -> MeshInstance3D:
	var mi: MeshInstance3D = f._mesh(n, st.commit(), f._toon(Color(c)))
	return mi if lined else Ware._quiet(Ware._bare(mi))


## 生手的琴：最便宜的那种浅色胶合板，磕掉一块贴着胶布，断了两根弦，琴颈上贴着记音的彩纸条。
## 高手的琴：渐变的深色面板，一圈白边，护板边上磨秃一块，指板上嵌着贝壳，金弦钮
static func _guitar(f: Node3D, n: Node3D, H: float, t: int) -> void:
	var ring: PackedVector2Array = Gear._outline(Gear.BODY)
	var fine := t == 2
	var F: float = Gear.FACE
	var shrink := func(k: Vector2) -> PackedVector2Array:
		var out := PackedVector2Array()
		for q in ring:
			out.append(q * k)
		return out
	var side: SurfaceTool = Gear._st()
	Gear._slab(side, ring, F, 0.0, H)
	_put(f, n, side, "#4A1E1A" if fine else "#B79A6A")
	# 面板一圈套一圈，越靠里越亮
	var rings := [["#F6EBD0", Vector2(0.985, 0.990)], ["#3A1512", Vector2(0.945, 0.965)], ["#7C2A18", Vector2(0.86, 0.90)], ["#C4581F", Vector2(0.72, 0.78)], ["#EE9A35", Vector2(0.54, 0.60)]] if fine else [["#EBD9AE", Vector2(0.955, 0.972)]]
	for i in rings.size():
		var top: SurfaceTool = Gear._st()
		Gear._slab(top, shrink.call(rings[i][1]), 0.0006, F + 0.0004 + 0.0005 * i, H, i == 0)
		_put(f, n, top, rings[i][0], i == 0)
	var dark: SurfaceTool = Gear._st()
	Gear._slab(dark, Gear._shift(Gear._oval(0.0255, 0.0255), Vector2(0, Gear.HOLE)), 0.0006, F + 0.0036, H, false)
	if fine:
		Gear._slab(dark, PackedVector2Array([Vector2(0.024, 0.030), Vector2(0.046, 0.018), Vector2(0.058, -0.012), Vector2(0.044, -0.030), Vector2(0.028, -0.004)]), 0.0005, F + 0.0032, H, false)
	_box(dark, Vector3(0.070, 0.013, 0.006), Vector3(0, -0.064, F + 0.004), H)
	_box(dark, Vector3(0.0290, Gear.NUT - Gear.HOLE - 0.022, 0.0050), Vector3(0, (Gear.NUT + Gear.HOLE + 0.022) * 0.5, F + 0.0040), H)
	_box(dark, Vector3(0.040, 0.088, 0.010), Vector3(0, Gear.NUT + 0.045, F - 0.010), H, Basis(Vector3.RIGHT, -0.20))
	_put(f, n, dark, "#1E1618" if fine else "#8C6A45")
	var neck: SurfaceTool = Gear._st()
	_box(neck, Vector3(0.0260, Gear.NUT - Gear.JOINT + 0.03, 0.014), Vector3(0, (Gear.NUT + Gear.JOINT - 0.03) * 0.5, F - 0.0055), H)
	_put(f, n, neck, "#5E2A1E" if fine else "#C9A97A")
	var pale: SurfaceTool = Gear._st()
	for i in 6:
		var x := lerpf(-0.0095, 0.0095, i / 5.0)
		if fine or not i in [1, 4]:
			_box(pale, Vector3(0.0010, Gear.NUT + 0.064, 0.0010), Vector3(x, (Gear.NUT - 0.064) * 0.5, F + 0.0085), H)
	for i in 7:
		_box(pale, Vector3(0.0285, 0.0012, 0.0010), Vector3(0, Gear.NUT - 0.024 * i * (1.0 - 0.035 * i), F + 0.0070), H)
	_put(f, n, pale, "#F3E8CC", false)
	var knob: SurfaceTool = Gear._st()
	for i in 6:
		_box(knob, Vector3(0.016 if fine else 0.012, 0.0095, 0.007), Vector3((1.0 if i < 3 else -1.0) * 0.0270, Gear.NUT + 0.020 + 0.024 * (i % 3), F - 0.012), H)
	_put(f, n, knob, "#F2C14A" if fine else "#D8D4C8")
	if fine:
		var shell: SurfaceTool = Gear._st()
		for i in 5:
			var y: float = Gear.NUT - 0.024 * (i + 0.5) * (1.0 - 0.035 * i)
			_box(shell, Vector3(0.0085, 0.0085, 0.0004), Vector3(0, y, F + 0.0068), H, Basis(Vector3.BACK, PI * 0.25))
		var rose := PackedVector3Array()
		for i in 21:
			rose.append(Vector3(cos(TAU * i / 20.0) * 0.0300, Gear.HOLE + sin(TAU * i / 20.0) * 0.0300, F + 0.0036) * H)
		Kit.tube_into(shell, rose, 0.0018 * H, 4)
		_put(f, n, shell, "#BFE6DC", false)
		var worn: SurfaceTool = Gear._st()      # 拨弦的手天天蹭，漆磨掉一块
		Gear._slab(worn, Gear._shift(Gear._oval(0.013, 0.020, 9), Vector2(-0.036, 0.020)), 0.0004, F + 0.0032, H, false)
		_put(f, n, worn, "#E9CF9C", false)
	else:
		var tape: SurfaceTool = Gear._st()
		_box(tape, Vector3(0.060, 0.017, 0.0010), Vector3(0.050, -0.092, F + 0.0024), H, Basis(Vector3.BACK, 0.62))
		_box(tape, Vector3(0.060, 0.017, 0.0010), Vector3(0.050, -0.092, F + 0.0030), H, Basis(Vector3.BACK, -0.75))
		_box(tape, Vector3(0.034, 0.016, 0.017), Vector3(0, Gear.NUT - 0.150, F - 0.004), H)
		_put(f, n, tape, "#F7F4EA", false)
		var hues := ["#D9485F", "#2E8B7A", "#3D6FA8", "#F0C24B"]
		for i in 4:
			var dot: SurfaceTool = Gear._st()
			_box(dot, Vector3(0.0250, 0.0100, 0.0006), Vector3(0, Gear.NUT - 0.024 * (i + 0.5), F + 0.0072), H)
			_put(f, n, dot, hues[i], false)
	Ware._fuse(f, n)


## 生手的书：薄薄一本大开本图画书，花封面。高手的书：厚厚一本硬皮的，烫金，夹满了彩色的签
static func _book(f: Node3D, n: Node3D, t: int) -> void:
	var k: float = f._spec.hr / 0.13
	var fine := t == 2
	var w := 0.108 if fine else 0.118
	var h := 0.160 if fine else 0.168
	var d := 0.034 if fine else 0.004       # 书页多厚
	for sg: float in [1.0, -1.0]:
		var leaf := Basis(Vector3.UP, sg * 0.24)
		var at := func(v: Vector3) -> Vector3: return leaf * v * k
		var turn := Vector3(0, sg * 0.24, 0)
		f._mesh(n, Kit.box(Vector3(w, h, 0.007 if fine else 0.003) * k), f._toon(Color("#24304F" if fine else ("#F0C24B" if sg > 0.0 else "#3FA7C4"))), at.call(Vector3(sg * w * 0.5, 0, d - 0.002)), turn)
		f._mesh(n, Kit.box(Vector3(w - 0.008, h - 0.008, d) * k), f._toon(Color("#EFE3C6" if fine else "#FFFDF4")), at.call(Vector3(sg * (w * 0.5 - 0.003), 0, d * 0.5 - 0.006)), turn)
		if fine:
			for y: float in [0.052, -0.052]:      # 封皮上两道金
				f._mesh(n, Kit.box(Vector3(w + 0.001, 0.007, 0.0076) * k), f._toon(Color("#D9A93F")), at.call(Vector3(sg * w * 0.5, y, d - 0.002)), turn)
			var hues := ["#D9485F", "#F0C24B", "#2E8B7A", "#3D8FD0"]
			for i in 5:
				Ware._bare(f._mesh(n, Kit.box(Vector3(0.011, 0.020, 0.0016) * k), f._toon(Color(hues[(i + int(sg > 0.0)) % 4])), at.call(Vector3(sg * (0.012 + 0.019 * i), h * 0.5 + 0.006, d * (0.15 + 0.15 * i) - 0.004)), turn))
		else:
			# 书页上一半是画，封皮上一颗大星星
			Ware._bare(f._mesh(n, Kit.box(Vector3(w - 0.028, 0.080, 0.0010) * k), f._toon(Color("#8FD0E8" if sg > 0.0 else "#A9D67C")), at.call(Vector3(sg * w * 0.5, 0.030, -0.0066)), turn))
			Ware._bare(f._mesh(n, Kit.ellipsoid(Vector3(0.017, 0.017, 0.0012) * k, 10, 6), f._toon(Color("#F0803C" if sg > 0.0 else "#D9485F")), at.call(Vector3(sg * w * 0.62, 0.038, -0.0074)), turn))
			for i in 2:
				Ware._bare(f._mesh(n, Kit.box(Vector3(w - 0.040, 0.007, 0.0010) * k), f._toon(Color("#4A4E57")), at.call(Vector3(sg * w * 0.5, -0.032 - 0.018 * i, -0.0066)), turn))
			var star: SurfaceTool = Gear._st()
			var pts := PackedVector2Array()
			for i in 10:
				var r := 0.038 if i % 2 == 0 else 0.016
				pts.append(Vector2(-sin(TAU * i / 10.0), cos(TAU * i / 10.0)) * r)
			Gear._slab(star, pts, 0.0014, 0.0, k, false)
			Ware._bare(f._mesh(n, star.commit(), f._toon(Color("#D9485F" if sg > 0.0 else "#FFFDF4")), at.call(Vector3(sg * w * 0.5, 0.010, d + 0.0005)), turn))
	Ware._fuse(f, n)
	var page := Node3D.new()
	page.name = "leaf"
	page.position.z = (-0.008 if fine else -0.007) * k
	page.visible = false
	n.add_child(page)
	f._mesh(page, Kit.box(Vector3(w - 0.010, h - 0.012, 0.0012) * k), f._toon(Color("#FBF6EA")), Vector3(-0.050, 0, 0) * k)


## 生手的本子：撕下来的一张，红叉。高手的：厚本子，贴着签，写得整整齐齐
static func _pad(f: Node3D, n: Node3D, H: float, t: int) -> void:
	if t == 0:
		f._mesh(n, Kit.box(Vector3(0.120, 0.158, 0.003) * H), f._toon(Color("#FBF8EE")))
		var ink: SurfaceTool = Gear._st()
		for i in 4:      # 歪歪扭扭几行，高高低低
			_box(ink, Vector3(0.070 - 0.012 * (i % 3), 0.006, 0.0006), Vector3(0.006 * (i % 2), 0.055 - 0.018 * i, -0.0018), H, Basis(Vector3.BACK, 0.10 * (1 - i % 3)))
		_put(f, n, ink, "#5A6A9A", false)
		var red: SurfaceTool = Gear._st()
		for s: float in [1.0, -1.0]:
			_box(red, Vector3(0.072, 0.0085, 0.0006), Vector3(0.018, -0.045, -0.0020), H, Basis(Vector3.BACK, s * 0.80))
		for s: float in [1.0, -1.0]:      # 背面也透出来：拿着写的时候人家看见的是背面
			_box(red, Vector3(0.060, 0.0080, 0.0006), Vector3(0.0, 0.0, 0.0020), H, Basis(Vector3.BACK, s * 0.80))
		_put(f, n, red, "#D9485F", false)
	else:
		f._mesh(n, Kit.box(Vector3(0.124, 0.164, 0.012) * H), f._toon(Color("#24304F")), Vector3(0, 0, 0.004) * H)
		f._mesh(n, Kit.box(Vector3(0.114, 0.154, 0.012) * H), f._toon(Color("#FBF6EA")))
		var ink: SurfaceTool = Gear._st()
		for i in 9:
			_box(ink, Vector3(0.088 if i % 4 != 3 else 0.050, 0.0032, 0.0006), Vector3(0.0 if i % 4 != 3 else 0.019, 0.064 - 0.0145 * i, -0.0063), H)
		_put(f, n, ink, "#3A3F5C", false)
		Ware._bare(f._mesh(n, Kit.box(Vector3(0.070, 0.044, 0.002) * H), f._toon(Color("#F6EBD0")), Vector3(0, 0.030, 0.0104) * H))      # 封皮上的签条、两道金
		for y: float in [-0.050, -0.062]:
			Ware._bare(f._mesh(n, Kit.box(Vector3(0.1245, 0.005, 0.0125) * H), f._toon(Color("#D9A93F")), Vector3(0, y, 0.0044) * H))
		var hues := ["#D9485F", "#F0C24B", "#2E8B7A"]
		for i in 3:
			Ware._bare(f._mesh(n, Kit.box(Vector3(0.018, 0.014, 0.002) * H), f._toon(Color(hues[i])), Vector3(-0.064, 0.050 - 0.030 * i, 0.0) * H))
	Ware._fuse(f, n)


## 生手攥着个铅笔头，高手一支黑杆金夹的钢笔
static func _pen(f: Node3D, n: Node3D, H: float, t: int) -> void:
	var rows := [[-0.050, -0.042, 0.0010, 0.0042, "#3A2A28"], [-0.042, 0.014, 0.0050, 0.0050, "#F0C24B"], [0.014, 0.021, 0.0053, 0.0053, "#C9CCD2"], [0.021, 0.031, 0.0050, 0.0046, "#E98A94"]] if t == 0 \
		else [[-0.050, -0.036, 0.0008, 0.0034, "#F2C14A"], [-0.036, 0.012, 0.0050, 0.0062, "#1E2230"], [0.012, 0.017, 0.0068, 0.0068, "#F2C14A"], [0.017, 0.066, 0.0064, 0.0050, "#1E2230"]]
	for q: Array in rows:
		f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, q[0], 0) * H, Vector3(0, q[1], 0) * H]), float(q[2]) * H, 7, float(q[3]) * H), f._toon(Color(q[4])))
	if t == 2:
		f._mesh(n, Kit.box(Vector3(0.0022, 0.034, 0.0030) * H), f._toon(Color("#F2C14A")), Vector3(0, 0.040, 0.0070) * H)
	Ware._fuse(f, n)


## 生手的拍子：一块光板子，胶皮都没有，柄上缠着白胶布。高手的：两面胶皮，护边，柄上三道颜色
static func _paddle(f: Node3D, n: Node3D, H: float, t: int) -> void:
	var up := Vector2(0, Gear.BLADE)
	if t == 0:
		var wood: SurfaceTool = Gear._st()
		Gear._slab(wood, Gear._shift(Gear._oval(0.0468, 0.0508), up), 0.0034, 0.0, H)
		_box(wood, Vector3(0.0150, 0.066, 0.0125), Vector3(0, -0.004, 0), H)
		_put(f, n, wood, "#E6C48C")
		var grain: SurfaceTool = Gear._st()
		for i in 5:      # 木纹
			var x := -0.028 + 0.014 * i
			for s: float in [1.0, -1.0]:
				_box(grain, Vector3(0.0018, 1.7 * sqrt(0.0508 * 0.0508 - x * x), 0.0004), Vector3(x, Gear.BLADE, s * 0.0036), H)
		_put(f, n, grain, "#B98C58", false)
		var tape: SurfaceTool = Gear._st()
		_box(tape, Vector3(0.0172, 0.030, 0.0145), Vector3(0, -0.014, 0), H)
		_put(f, n, tape, "#F7F4EA")
	else:
		for s: float in [1.0, -1.0]:
			var skin: SurfaceTool = Gear._st()
			Gear._slab(skin, Gear._shift(Gear._oval(0.0478, 0.0520), up), 0.0020, s * 0.0034, H, false)
			_put(f, n, skin, "#E5263F" if s > 0.0 else "#23222B", false)
		var edge := PackedVector3Array()
		for i in 25:
			edge.append(Vector3(sin(TAU * i / 24.0) * 0.0482, Gear.BLADE + cos(TAU * i / 24.0) * 0.0524, 0) * H)
		f._mesh(n, Kit.tube(edge, 0.0046 * H, 5), f._toon(Color("#F4F1E8")))
		for q: Array in [[0.0150, 0.0105, "#1E2230"], [0.0062, 0.0135, "#F2C14A"], [-0.0062, 0.0135, "#D9485F"], [-0.0150, 0.0105, "#1E2230"]]:
			var strip: SurfaceTool = Gear._st()
			_box(strip, Vector3(0.0062, 0.074, float(q[1])), Vector3(float(q[0]) * 0.55, -0.006, 0), H)
			_put(f, n, strip, q[2])
	Ware._fuse(f, n)


## 生手的水彩盒：小铁盒六格。高手的调色板：大一号，挤满了颜料，抹得一片一片
static func _palette(f: Node3D, n: Node3D, H: float, t: int) -> void:
	if t == 0:
		f._mesh(n, Kit.box(Vector3(0.108, 0.064, 0.010) * H), f._toon(Color("#F4F1E8")))
		for i in 6:
			Ware._bare(f._mesh(n, Kit.box(Vector3(0.026, 0.022, 0.002) * H), f._toon(Color(["#D9485F", "#F0C24B", "#2E8B7A", "#3D6FA8", "#8E5B3A", "#2B2A33"][i])), Vector3(-0.034 + 0.034 * (i % 3), 0.015 - 0.030 * floorf(i / 3.0), -0.0056) * H))
	else:
		var wood: SurfaceTool = Gear._st()
		Gear._slab(wood, Gear._oval(0.092, 0.066), 0.0035, 0.0, H)
		_put(f, n, wood, "#6B3F26")
		var dabs := ["#F6F1E6", "#F0C24B", "#F0803C", "#D9485F", "#8E2F5C", "#3D6FA8", "#2E8B7A", "#7FB04A"]
		for i in dabs.size():
			var a := -0.75 + i * 0.52
			f._mesh(n, Kit.ellipsoid(Vector3(0.0130, 0.0105, 0.0070) * H, 8, 5), f._toon(Color(dabs[i])), Vector3(cos(a) * 0.070, sin(a) * 0.048, -0.005) * H)
		for i in 5:
			var smear: SurfaceTool = Gear._st()
			Gear._slab(smear, Gear._shift(Gear._oval(0.022, 0.011, 9), Vector2(-0.022 + 0.018 * (i % 3), -0.014 + 0.020 * (i % 2))), 0.0004, -0.0040 - 0.0004 * i, H, false)
			_put(f, n, smear, ["#E9A25B", "#8FB7C9", "#C97A86", "#A9B87A", "#D9C9A0"][i], false)
	Ware._fuse(f, n)


## 笔尖朝 -Y。生手一截短铅笔，攥在笔头跟前；高手一支长杆的油画笔，捏在后半截（GRIP 是手到笔尖多远）
const GRIP := [0.60, 1.0, 1.70]

static func _brush(f: Node3D, n: Node3D, H: float, t: int) -> void:
	var rows := [[-0.042, -0.032, 0.0008, 0.0046, "#3A2A28"], [-0.032, 0.026, 0.0056, 0.0056, "#D9485F"], [0.026, 0.036, 0.0058, 0.0054, "#F6F1E6"]] if t == 0 \
		else [[0.070, -0.082, 0.0020, 0.0050, "#1E2230"], [-0.080, -0.100, 0.0062, 0.0066, "#F2C14A"], [-0.100, -0.128, 0.0076, 0.0022, "#C4581F"]]
	for q: Array in rows:
		f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, q[0], 0) * H, Vector3(0, q[1], 0) * H]), float(q[2]) * H, 7, float(q[3]) * H), f._toon(Color(q[4])))
	Ware._fuse(f, n)


# ----------------------------------------------------------------------
# 做出来的东西
# ----------------------------------------------------------------------

## 桌上那摞。原点在桌面上。写字的：生手是一地揉了的纸团，一般的两三本，高手一高摞写满的本子，顶上立着奖状。
## 看书的：生手一本图画书，高手一摞啃完的大部头
static func _pile(f: Node3D, n: Node3D, H: float, pen: bool, t: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	if t == 0 and pen:
		for q: Array in [[0.0, 0.0, 0.024], [0.060, 0.030, 0.020], [-0.052, 0.036, 0.022], [0.020, 0.062, 0.018], [0.004, 0.022, 0.021, 0.034]]:
			var ball: MeshInstance3D = f._mesh(n, _crumple(float(q[2]) * H, dice), f._toon(Color("#FBF8EE")), Vector3(q[0], (float(q[3]) if q.size() > 3 else 0.0) + float(q[2]) * 0.86, q[1]) * H)
			ball.rotation = Vector3(dice.randf() * TAU, dice.randf() * TAU, 0)
		Ware._fuse(f, n)
		return
	var hues: Array = ["#24304F", "#7C2A2E", "#2F5B4F", "#8A6A2E", "#40344F", "#24304F", "#7C2A2E"]
	if t == 0:
		hues = ["#3FA7C4"]
	elif t == 1:
		hues = ["#2E8B7A", "#C98A3A"]
	var y := 0.0
	for i in hues.size():
		var thick: float = 0.008 if t == 0 else (0.013 if t == 1 else (0.018 if pen else 0.030) + 0.006 * dice.randf())
		var wide := 0.112 + 0.012 * dice.randf()
		var turn := Vector3(0, dice.randf_range(-0.22, 0.22), 0)
		var at := Vector3(dice.randf_range(-0.006, 0.006), y + thick * 0.5, dice.randf_range(-0.005, 0.005))
		f._mesh(n, Kit.box(Vector3(wide, thick, 0.150) * H), f._toon(Color(hues[i])), at * H, turn)
		f._mesh(n, Kit.box(Vector3(wide - 0.004, thick * 0.66, 0.153) * H), f._toon(Color("#F2EBDC")), at * H + Basis.from_euler(turn) * Vector3(0.004, 0, 0) * H, turn)
		if t == 2:
			for m in 3:      # 夹着的彩签从书口露出来
				Ware._bare(f._mesh(n, Kit.box(Vector3(0.010, 0.0022, 0.018) * H), f._toon(Color(["#D9485F", "#F0C24B", "#3FA7C4"][(i + m) % 3])), at * H + Basis.from_euler(turn) * Vector3(-0.034 + 0.030 * m, 0.003 * (m - 1), 0.084) * H, turn))
		y += thick
	if t == 2 and pen:
		# 奖状：靠着立在那摞本子上头，红边、金星
		var tilt := Vector3(-0.16, 0.10, 0)
		var at := Vector3(0, y + 0.052, -0.020) * H
		f._mesh(n, Kit.box(Vector3(0.140, 0.104, 0.006) * H), f._toon(Color("#D9485F")), at, tilt)
		Ware._bare(f._mesh(n, Kit.box(Vector3(0.122, 0.086, 0.007) * H), f._toon(Color("#FFF3C9")), at + Vector3(0, 0, 0.0006) * H, tilt))
		Ware._bare(f._mesh(n, Kit.ellipsoid(Vector3(0.011, 0.011, 0.003) * H, 10, 6), f._toon(Color("#D9485F")), at + Vector3(0, 0.026, 0.0080) * H, tilt))
		for i in 3:
			Ware._bare(f._mesh(n, Kit.box(Vector3(0.074 - 0.018 * i, 0.0055, 0.0080) * H), f._toon(Color("#4A3546")), at + Vector3(0, 0.004 - 0.014 * i, 0.0010) * H, tilt))
	Ware._fuse(f, n)


## 揉成一团的纸：低面数的球，每个尖往里外乱戳
static func _crumple(r: float, dice: RandomNumberGenerator) -> ArrayMesh:
	var st: SurfaceTool = Gear._st()
	var pts := []
	for i in 5:
		var row := []
		for k in 8:
			var a := PI * i / 4.0
			var b := TAU * k / 7.0
			row.append(Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b)) * r * dice.randf_range(0.74, 1.12))
		row[7] = row[0]
		if i in [0, 4]:
			for k in 8:
				row[k] = row[0]
		pts.append(row)
	for i in 4:
		for k in 7:
			for q: Array in [[pts[i][k], pts[i][k + 1], pts[i + 1][k]], [pts[i][k + 1], pts[i + 1][k + 1], pts[i + 1][k]]]:
				var nn: Vector3 = ((q[1] as Vector3) - q[0]).cross((q[2] as Vector3) - q[0])
				if nn.length_squared() < 1e-14:
					continue
				var out: bool = nn.dot(q[0] + q[1] + q[2]) > 0.0
				st.set_normal((nn if out else -nn).normalized())
				for v: Vector3 in ([q[0], q[2], q[1]] if out else q):
					st.add_vertex(v)
	return st.commit()


## 画架脚边靠着的：高手画完的两张，生手揉掉的几张
static func _done(f: Node3D, n: Node3D, H: float, t: int) -> void:
	if t == 0:
		var dice := RandomNumberGenerator.new()
		dice.seed = 9
		for q: Array in [[0.0, 0.0], [0.085, 0.040], [-0.070, 0.055], [0.030, 0.100]]:
			f._mesh(n, _crumple(0.026 * H, dice), f._toon(Color("#FBF8EE")), Vector3(q[0], 0.022, q[1]) * H)
		Ware._fuse(f, n)
		return
	for i in 2:
		var size: Vector2 = Gear.PAPER * (0.94 if i == 0 else 0.76)
		var stand := Node3D.new()
		stand.name = "work%d" % i
		stand.transform = Transform3D(Basis(Vector3.UP, 0.16 - 0.30 * i) * Basis(Vector3.RIGHT, -0.22), Vector3(-0.030 + 0.115 * i, size.y * 0.5 + 0.008, 0.045 * i) * H)
		n.add_child(stand)
		f._mesh(stand, Kit.box(Vector3(size.x + 0.016, size.y + 0.016, 0.012) * H), f._toon(Color("#8A5A32")), Vector3(0, 0, -0.0066) * H)
		var m := ShaderMaterial.new()
		m.shader = Gear.SKETCH
		m.set_shader_parameter("prog", 1.0)
		m.set_shader_parameter("hand", 1.0)
		hang(m, 3 + i)
		Ware._quiet(f._mesh(stand, Gear._face(size * H), m))


## 乒乓球：生手漏掉的球滚了一地，高手的奖杯搁在台子角上。原点生手在地上、高手在台面上
static func _prize(f: Node3D, n: Node3D, H: float, t: int) -> void:
	if t == 0:
		for q: Vector2 in [Vector2(0.0, 0.0), Vector2(0.075, 0.050), Vector2(-0.060, 0.090), Vector2(0.030, 0.150), Vector2(-0.110, 0.010)]:
			f._mesh(n, Kit.ellipsoid(Vector3.ONE * Gear.PING * H, 10, 7), f._toon(Color("#FFF6DC")), Vector3(q.x, Gear.PING, q.y) * H)
	else:
		var sized := func(q: Array) -> Array: return [q[0] * H, q[1] * H, q[1] * H]
		f._mesh(n, Kit.box(Vector3(0.050, 0.026, 0.050) * H), f._toon(Color("#5A2E22")), Vector3(0, 0.013, 0) * H)
		f._mesh(n, Kit.loft([[0.026, 0.020], [0.034, 0.008], [0.052, 0.007], [0.062, 0.018], [0.084, 0.031], [0.112, 0.035], [0.116, 0.037]].map(sized), 14, true, true), f._toon(Color("#F2B62E")))
		for sg: float in [1.0, -1.0]:
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(sg * 0.032, 0.106, 0) * H, Vector3(sg * 0.054, 0.104, 0) * H, Vector3(sg * 0.052, 0.082, 0) * H, Vector3(sg * 0.026, 0.074, 0) * H]), 0.0040 * H, 6), f._toon(Color("#F2B62E")))
		for sg: float in [1.0, -1.0]:      # 系着的红绸子
			Ware._bare(f._mesh(n, Kit.box(Vector3(0.008, 0.044, 0.003) * H), f._toon(Color("#D9485F")), Vector3(sg * 0.007, 0.038, 0.018) * H, Vector3(0.10, 0, sg * 0.22)))
	Ware._fuse(f, n)


## 琴带：从左肩膀上头下来，拴在琴颈根上；背后那截贴着身子。每帧由 run_strap 拉到位
const STRAP := 0.021
static func _strap(f: Node3D, n: Node3D, H: float) -> void:
	var front: MeshInstance3D = f._mesh(n, Kit.box(Vector3(STRAP * H, 1.0, 0.0032 * H)), f._toon(Color("#8E2F3C")))
	front.name = "front"
	var mark: MeshInstance3D = f._mesh(front, Kit.box(Vector3(0.0055 * H, 1.0, 0.0044 * H)), f._toon(Color("#F2C14A")))
	Ware._bare(mark)
	var back := Node3D.new()
	back.name = "back"
	n.add_child(back)


static func run_strap(n: Node3D, a: Vector3, b: Vector3, out: Vector3) -> void:
	var up := a - b
	var x := up.cross(out).normalized()
	var y := up.normalized()
	(n.get_node("front") as Node3D).transform = Transform3D(Basis(x, y * up.length(), x.cross(y)), (a + b) * 0.5)


## 护腕：两只手腕各一圈，白的，中间一道红
static func _bands(f: Node3D, n: Node3D, H: float) -> void:
	for side: String in ["l", "r"]:
		var one := Node3D.new()
		one.name = side
		n.add_child(one)
		var r := 0.0240
		f._mesh(one, Kit.loft([[-0.017, r * 0.96, r * 0.96], [-0.013, r * 1.06, r * 1.06], [0.013, r * 1.08, r * 1.08], [0.017, r, r]].map(func(q: Array) -> Array: return [q[0] * H, q[1] * H, q[2] * H]), 14, true, true), f._toon(Color("#F7F4EA")))
		Ware._bare(f._mesh(one, Kit.loft([[-0.0045, r * 1.10, r * 1.10], [0.0045, r * 1.10, r * 1.10]].map(func(q: Array) -> Array: return [q[0] * H, q[1] * H, q[2] * H]), 14, false, false), f._toon(Color("#D9485F"))))


## at：两只手腕、两只胳膊肘在哪（左右左右）
static func run_bands(n: Node3D, at: Array, H: float) -> void:
	for i in 2:
		var up: Vector3 = ((at[i + 2] as Vector3) - at[i]).normalized()
		(n.get_child(i) as Node3D).transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), (at[i] as Vector3) + up * 0.026 * H)
