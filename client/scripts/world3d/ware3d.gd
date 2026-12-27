extends RefCounted
## 过日子的家什：灶台、案板、炒锅、菜刀、汤锅、擀面杖、花架子、水壶、剪子（chores3d.gd 用）。
## 形状讲究的几样（水壶、铲子、案板、木勺、搪瓷锅、葱头、花盆、叶子）是 Poly Haven 的 CC0 模型减面来的（tools/art/build_ware.py），其余照 gear3d.gd 的规矩搭。
## 数都是「身高的几分之几」。灶台、花架子的原点在地上、东西正中；手里拿的，原点是攥着的地方。
const Kit := preload("res://scripts/world3d/kit3d.gd")
const Gear := preload("res://scripts/world3d/gear3d.gd")
const PATH := "res://art3d/props/%s.res"        ## ware 是过日子的，trade 是干活的（works3d.gd）
const KINDS := ["own_range", "own_rack", "wok", "cleaver", "ladle", "can", "trowel", "snips"]

const COUNTER := Vector3(0.60, 0.480, 0.200)        ## 台子：宽、多高、多深
const STOVE := Vector2(0.115, 0.004)                ## 灶眼在台面哪儿（x、z，离台子正中，下同）
const BURNER := 0.026                               ## 锅底离台面多高
const BOARD := Vector2(-0.080, 0.000)               ## 案板
const THICK := 0.018                                ## 案板多厚
const PLATE := Vector2(-0.243, 0.004)               ## 盘子
const EAR := Vector3(0.135, 0.0452, -0.045)          ## 炒锅把手攥着的地方，离锅底正中
const BLADE := 0.044                                ## 菜刀背到刀刃
const POT := 0.078                                  ## 汤锅多高
const RACK := 0.405                                 ## 花架子多高
const POTS := [-0.165, 0.0, 0.165]                  ## 三盆花的 x
const ROSE := Vector3(0, 0.038, 0.227)              ## 水壶的莲蓬头离攥着的地方
const RIM := 0.098                                  ## 花盆口离架子面多高

static var _book := {}


static func build(f: Node3D, kind: String, n: Node3D) -> void:
	var H: float = f.height
	match kind:
		"own_range":
			_range(f, n, H)
		"own_rack":
			_rack(f, n, H)
		"wok":
			_wok(f, n, H)
		"cleaver":
			# 菜刀：手在把上，刀尖朝 -Y，刃朝 -Z
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, 0.032, 0) * H, Vector3(0, -0.034, 0) * H]), 0.0072 * H, 7, 0.0060 * H), f._toon(Color("#5A3A2A")))
			f._mesh(n, Kit.box(Vector3(0.0028, 0.094, BLADE + 0.004) * H), f._toon(Color("#C6CCD4")), Vector3(0, -0.082, -BLADE * 0.5 + 0.002) * H)
			f._mesh(n, Kit.box(Vector3(0.0034, 0.094, 0.0075) * H), f._toon(Color("#EEF2F5")), Vector3(0, -0.082, -BLADE + 0.0035) * H)
			_fuse(f, n)
		"ladle":
			# 木勺：勺头朝 -Y，勺心朝 +Z
			scan(f, n, "spoon", Vector3(0, -0.058, -0.010), 1.10, Vector3(PI * 0.5, 0, 0), H)
		"can":
			scan(f, n, "can", Vector3(0, -0.062, 0.111), 0.92, Vector3.ZERO, H)
			var rain := _st()
			for i in 7:
				var a := TAU * i / 7.0
				Kit.tube_into(rain, PackedVector3Array([Vector3(cos(a) * 0.006, 0, sin(a) * 0.006) * H, Vector3(cos(a) * 0.013, -1.0, sin(a) * 0.013)]), 0.0016 * H, 4)
			var water: MeshInstance3D = f._mesh(f.j.root, rain.commit(), _glow(Color(0.62, 0.84, 0.93, 0.80)))
			water.name = "can_rain"
			water.visible = false
			water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.set_meta("rain", water)
		"trowel":
			scan(f, n, "trowel", Vector3(0, -0.052, -0.033), 0.80, Vector3(PI * 0.5, 0, 0), H)
		"snips":
			# 剪子：刀口朝 -Y；开合绕着中间那颗钉（run_snips）
			for sg: float in [1.0, -1.0]:
				var half := Node3D.new()
				half.name = "l" if sg > 0.0 else "r"
				half.position = Vector3(0, -0.022, 0) * H
				n.add_child(half)
				var ring := PackedVector3Array()
				for i in 9:
					ring.append(Vector3(sg * 0.013 + sin(TAU * i / 8.0) * 0.010, 0.034 + cos(TAU * i / 8.0) * 0.017, 0) * H)
				f._mesh(half, Kit.tube(ring, 0.0030 * H, 5), f._toon(Color("#D9485F")))
				f._mesh(half, Kit.tube(PackedVector3Array([Vector3(sg * 0.010, 0.020, 0) * H, Vector3(0, 0, 0)]), 0.0032 * H, 5), f._toon(Color("#D9485F")))
				f._mesh(half, Kit.box(Vector3(0.0070, 0.052, 0.0026) * H), f._toon(Color("#D5DAE0")), Vector3(-sg * 0.0030, -0.024, sg * 0.0013) * H)
				_fuse(f, half)


## 摆一件减面来的模型。原件一个格一种颜色，用人身上那套料，和手、衣服一个打光
static func scan(f: Node3D, n: Node3D, what: String, at: Vector3, size: float, turn: Vector3, H: float, book := "ware") -> MeshInstance3D:
	if not _book.has(book):
		_book[book] = (load(PATH % book) as Resource).get_meta("ware")
	var one: Dictionary = _book[book][what]
	var m: ShaderMaterial = f._toon(Color.WHITE)
	m.set_shader_parameter("pal", one.pal)
	m.set_shader_parameter("prop", 0.0)
	var mi: MeshInstance3D = f._mesh(n, one.mesh, m, at * H, turn)
	mi.scale = Vector3.ONE * size * H
	return mi


static func _st() -> SurfaceTool:
	return Gear._st()


static func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static var _haze: GradientTexture2D = null

## 当中浓、边上化开的一团白
static func _soft() -> GradientTexture2D:
	if _haze == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.38), Color(1, 1, 1, 0)])
		_haze = GradientTexture2D.new()
		_haze.gradient = g
		_haze.width = 64
		_haze.height = 64
		_haze.fill = GradientTexture2D.FILL_RADIAL
		_haze.fill_from = Vector2(0.5, 0.5)
		_haze.fill_to = Vector2(1.0, 0.5)
	return _haze


static func _round(rows: Array, H: float, seg := 18, bottom := true) -> ArrayMesh:
	return Kit.loft(rows.map(func(q: Array) -> Array: return [q[0] * H, q[1] * H, q[1] * H]), seg, bottom, false)


static func _quiet(mi: MeshInstance3D) -> MeshInstance3D:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _quiet_all(mi: GeometryInstance3D) -> GeometryInstance3D:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## 薄片、碎块不描边：一圈黑把里头的颜色全吃了
static func _bare(mi: MeshInstance3D) -> MeshInstance3D:
	(mi.material_override as ShaderMaterial).next_pass = null
	return mi


static func _part(n: Node3D, name: String, at := Vector3.ZERO) -> Node3D:
	var g := Node3D.new()
	g.name = name
	g.position = at
	n.add_child(g)
	return g


## 调色板里先用哪几格：figure.gdshader 把 0 当皮肤、4 和 9 当发亮的，排到最后；12 画条纹，不能用
const SLOTS := [1, 2, 3, 5, 6, 7, 8, 10, 11, 13, 14, 15, 9, 4, 0]

## 把一件东西底下摆着不动的零件焊成一张网格（描边的一张、不描边的一张），颜色收进调色板。
## 十来个零件本来一人画两遍（面和描边），焊完总共画两三遍，手机少发热。keep 是还要单独动的那几件。
static func _fuse(f: Node3D, n: Node3D, keep := []) -> void:
	var piles := [[], []]
	_loose(n, Transform3D.IDENTITY, keep, piles)
	for bare in 2:
		if (piles[bare] as Array).size() < 2:
			continue
		var pal := PackedVector3Array()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var shade := false
		for q: Array in piles[bare]:
			var mi: MeshInstance3D = q[0]
			var xf: Transform3D = q[1]
			var mat := mi.material_override as ShaderMaterial
			var own: PackedVector3Array = mat.get_shader_parameter("pal")
			var whole: bool = float(mat.get_shader_parameter("prop")) > 0.5
			shade = shade or mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var turn := xf.basis.inverse().transposed()
			for k in mi.mesh.get_surface_count():
				var a := mi.mesh.surface_get_arrays(k)
				var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var up: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
				var order := PackedInt32Array(range(at.size())) if a[Mesh.ARRAY_INDEX] == null else a[Mesh.ARRAY_INDEX] as PackedInt32Array
				for i in order:
					var c := own[0] if whole else own[clampi(int((a[Mesh.ARRAY_TEX_UV] as PackedVector2Array)[i].x * 16.0), 0, own.size() - 1)]
					var slot := pal.find(c)
					if slot < 0:
						slot = pal.size()
						pal.append(c)
					st.set_uv(Vector2((SLOTS[mini(slot, 14)] + 0.5) / 16.0, 0.0))
					st.set_uv2(Vector2(1.0, 0.0))
					st.set_normal((turn * up[i]).normalized())
					st.add_vertex(xf * at[i])
			mi.free()
		assert(pal.size() <= SLOTS.size(), "%s 焊在一块颜色超过十五种" % n.name)
		var put := PackedVector3Array()
		put.resize(16)
		for i in mini(pal.size(), SLOTS.size()):
			put[SLOTS[i]] = pal[i]
		st.index()
		var m: ShaderMaterial = f._toon(Color.WHITE)
		m.set_shader_parameter("pal", put)
		m.set_shader_parameter("prop", 0.0)
		var one: MeshInstance3D = f._mesh(n, st.commit(), m)
		if bare == 1:
			_bare(one)
		if not shade:
			_quiet(one)


static func _loose(n: Node3D, xf: Transform3D, keep: Array, piles: Array) -> void:
	for k in n.get_children():
		if not k is Node3D or String(k.name) in keep:
			continue
		var here := xf * (k as Node3D).transform
		if k is MeshInstance3D and (k as MeshInstance3D).material_override is ShaderMaterial:
			piles[0 if (k as MeshInstance3D).material_override.next_pass != null else 1].append([k, here])
		_loose(k, here, keep, piles)


# ----------------------------------------------------------------------
# 灶台：底下是柜子（场景里有现成桌子就不摆），台面上按这会儿做什么摆东西
# ----------------------------------------------------------------------

static func _range(f: Node3D, n: Node3D, H: float) -> void:
	var base := _part(n, "base")
	var c := COUNTER
	var body := _st()
	Kit.box_into(body, Vector3(c.x - 0.030, c.y - 0.060, c.z - 0.030) * H, Transform3D(Basis.IDENTITY, Vector3(0, -(c.y - 0.060) * 0.5 - 0.016, 0) * H))
	f._mesh(base, body.commit(), f._toon(Color("#7FA79A")))
	var trim := _st()
	for x: float in [-0.19, 0.0, 0.19]:
		Kit.box_into(trim, Vector3(0.172, 0.300, 0.006) * H, Transform3D(Basis.IDENTITY, Vector3(x, -0.215, c.z * 0.5 - 0.013) * H))
	f._mesh(base, trim.commit(), f._toon(Color("#93BBAD")))
	var dark := _st()
	Kit.box_into(dark, Vector3(c.x - 0.050, 0.044, c.z - 0.050) * H, Transform3D(Basis.IDENTITY, Vector3(0, -c.y + 0.022, 0) * H))
	for x: float in [-0.125, 0.065, 0.125]:
		Kit.box_into(dark, Vector3(0.007, 0.040, 0.010) * H, Transform3D(Basis.IDENTITY, Vector3(x, -0.120, c.z * 0.5 - 0.008) * H))
	f._mesh(base, dark.commit(), f._toon(Color("#4A4E57")))
	var slab := _st()
	Kit.box_into(slab, Vector3(c.x, 0.018, c.z) * H, Transform3D(Basis.IDENTITY, Vector3(0, -0.009, 0) * H))
	f._mesh(base, slab.commit(), f._toon(Color("#E7E1D3")))
	# 灶头：单眼煤气灶
	var stove := _part(n, "stove", Vector3(STOVE.x, 0, STOVE.y) * H)
	f._mesh(stove, Kit.box(Vector3(0.158, 0.012, 0.150) * H), f._toon(Color("#B9BFC8")), Vector3(0, 0.007, 0) * H)
	var iron := _st()
	for i in 4:
		var a := PI * 0.25 + PI * 0.5 * i
		Kit.tube_into(iron, PackedVector3Array([Vector3(cos(a) * 0.022, 0.0225, sin(a) * 0.022) * H, Vector3(cos(a) * 0.056, 0.0225, sin(a) * 0.056) * H, Vector3(cos(a) * 0.060, 0.010, sin(a) * 0.060) * H]), 0.0030 * H, 5)
	Kit.tube_into(iron, PackedVector3Array([Vector3(0, 0.010, 0) * H, Vector3(0, 0.018, 0) * H]), 0.020 * H, 12)
	Kit.tube_into(iron, PackedVector3Array([Vector3(0.050, 0.008, 0.074) * H, Vector3(0.050, 0.008, 0.083) * H]), 0.0075 * H, 8)
	f._mesh(stove, iron.commit(), f._toon(Color("#33323B")))
	var fire := _st()
	for i in 10:
		var a := TAU * i / 10.0
		Kit.tube_into(fire, PackedVector3Array([Vector3(cos(a) * 0.022, 0.0, sin(a) * 0.022), Vector3(cos(a) * 0.036, 0.55, sin(a) * 0.036), Vector3(cos(a) * 0.046, 1.0, sin(a) * 0.046)]), 0.0056, 5, 0.0004)
	var flame := _quiet(f._mesh(stove, fire.commit(), _glow(Color("#5FA8F0")), Vector3(0, 0.013, 0) * H))
	flame.name = "flame"
	var lick := _quiet(f._mesh(stove, fire.commit(), _glow(Color("#FFB24A")), Vector3(0, 0.014, 0) * H, Vector3(0, 0.31, 0)))
	lick.name = "lick"
	# 案板、切着的菜、切好的一堆、刀搁着
	var board := _part(n, "board", Vector3(BOARD.x, 0, BOARD.y) * H)
	scan(f, board, "board", Vector3.ZERO, 0.76, Vector3.ZERO, H)
	var rest := _part(n, "rest", Vector3(BOARD.x - 0.020, THICK + 0.0025, BOARD.y + 0.052) * H)
	f._mesh(rest, Kit.box(Vector3(0.094, 0.0028, BLADE) * H), f._toon(Color("#C6CCD4")), Vector3(0.0, 0, 0) * H)
	f._mesh(rest, Kit.tube(PackedVector3Array([Vector3(-0.047, 0, -0.010) * H, Vector3(-0.112, 0.002, -0.010) * H]), 0.0068 * H, 7), f._toon(Color("#5A3A2A")))
	for i in HUES.size():
		var veg := _part(n, "veg%d" % i)
		var tone: Array = HUES[i]
		var r: float = tone[2]
		# 一米长躺着，切到哪拉到哪
		if i == 3:
			f._mesh(veg, Kit.box(Vector3(1.0, r * 1.5 * H, r * 3.4 * H)), f._toon(Color(tone[0])), Vector3(0.5, r * 0.75 * H, 0))
		else:
			f._mesh(veg, Kit.tube(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.82, 0, 0), Vector3(0.95, 0, 0), Vector3(1.0, 0, 0)]), r * H, 10, r * 0.55 * H), f._toon(Color(tone[0])), Vector3(0, r * H, 0))
		var pile := _st()
		var dice := RandomNumberGenerator.new()
		dice.seed = 11 + i
		for k in 16:
			var a := dice.randf() * TAU
			var far := sqrt(dice.randf()) * 0.030
			var xf := Transform3D(Basis.from_euler(Vector3(dice.randf_range(-0.5, 0.5), dice.randf() * TAU, dice.randf_range(-0.4, 0.4))), Vector3(cos(a) * far, 0.004 + 0.016 * dice.randf() * (1.0 - far / 0.032), sin(a) * far * 0.9) * H)
			if i == 3:
				Kit.box_into(pile, Vector3(0.042, 0.0034, 0.0034) * H, xf)
			else:
				_coin(pile, r * 0.98 * H, 0.0042 * H, xf)
		var heap := _quiet(f._mesh(_part(n, "pile%d" % i), pile.commit(), f._toon(Color(tone[1]))))
		_bare(heap)
	# 盘子和盘里的菜
	var plate := _part(n, "plate", Vector3(PLATE.x, 0, PLATE.y) * H)
	f._mesh(plate, _round([[0.0, 0.024], [0.004, 0.030], [0.012, 0.046], [0.0135, 0.046], [0.0065, 0.030], [0.006, 0.0]], H, 20), f._toon(Color("#F6F3EA")))
	var dish := _part(plate, "dish", Vector3(0, 0.008, 0) * H)
	_stew(f, dish, H, 0.030)
	# 瓶瓶罐罐：酱油、盐罐、葱头
	var jars := _part(base, "jars", Vector3(0.0, 0, COUNTER.z * 0.5 - 0.024) * H)
	f._mesh(jars, _round([[0.0, 0.0125], [0.044, 0.0125], [0.054, 0.0055], [0.066, 0.0055], [0.0665, 0.0]], H, 10), f._toon(Color("#5B2E22")), Vector3(-0.283, 0, 0.004) * H)
	f._mesh(jars, _round([[0.0, 0.0145], [0.026, 0.0165], [0.028, 0.0120], [0.034, 0.0070], [0.0345, 0.0]], H, 12), f._toon(Color("#F0F2EF")), Vector3(-0.250, 0, 0.006) * H)
	scan(f, jars, "onion", Vector3(0.274, 0, -0.016), 0.80, Vector3(0, 0.6, 0), H)
	scan(f, jars, "onion", Vector3(0.244, 0, 0.004), 0.66, Vector3(0.5, 2.1, 0), H)
	_fuse(f, base)
	_fuse(f, stove, ["flame", "lick"])
	_fuse(f, rest)
	_fuse(f, plate, ["dish"])
	# 和面
	var knead := _part(n, "knead")
	var dust := _st()
	Gear._slab(dust, Gear._oval(0.150, 0.082, 24), 0.0008, 0.0, H, false)
	_bare(_quiet(f._mesh(knead, dust.commit(), f._toon(Color("#FFFDF6")), Vector3(0, 0.0012, 0) * H, Vector3(PI * 0.5, 0, 0))))
	var dough: MeshInstance3D = f._mesh(knead, Kit.ellipsoid(Vector3(0.050, 0.030, 0.044) * H, 16, 10), f._toon(Color("#F1DFB8")))
	dough.name = "dough"
	var sheet := _st()
	Gear._slab(sheet, Gear._oval(1.0, 0.92, 26), 0.0030, 0.0, 1.0)
	var flat: MeshInstance3D = f._mesh(knead, sheet.commit(), f._toon(Color("#F1DFB8")), Vector3(0, 0.0045, 0) * H, Vector3(PI * 0.5, 0, 0))
	flat.name = "sheet"
	var pin := _part(knead, "pin")
	f._mesh(pin, Kit.tube(PackedVector3Array([Vector3(-0.075, 0, 0) * H, Vector3(0.075, 0, 0) * H]), 0.0125 * H, 10), f._toon(Color("#C99E68")))
	f._mesh(pin, Kit.tube(PackedVector3Array([Vector3(-0.108, 0, 0) * H, Vector3(0.108, 0, 0) * H]), 0.0058 * H, 7), f._toon(Color("#A5743F")))
	_fuse(f, pin)
	# 汤锅和锅盖
	var pot := _part(n, "pot", Vector3(STOVE.x - 0.055, BURNER - 0.003, STOVE.y) * H)
	scan(f, pot, "pot", Vector3.ZERO, 1.0, Vector3.ZERO, H)
	_quiet(f._mesh(pot, _round([[0.052, 0.050], [0.053, 0.0]], H, 16, false), f._toon(Color("#E2A65A"))))
	var bits := _st()
	for i in 7:
		var a := i * 2.4
		_coin(bits, 0.0075 * H, 0.004 * H, Transform3D(Basis.from_euler(Vector3(0.2 * sin(i * 3.0), a, 0.0)), Vector3(cos(a) * 0.014 * sqrt(i + 1.0), 0.0545, sin(a) * 0.014 * sqrt(i + 1.0)) * H))
	var swim: MeshInstance3D = _quiet(f._mesh(pot, bits.commit(), f._toon(Color("#7DB46C"))))
	swim.name = "bits"
	_fuse(f, pot, ["bits"])
	var lid := _part(n, "lid")
	scan(f, lid, "lid", Vector3.ZERO, 1.0, Vector3.ZERO, H)
	# 热气：三团，自己往上飘着散
	for i in 3:
		var card := QuadMesh.new()
		card.size = Vector2(0.105, 0.120) * H
		var fog := _glow(Color(1.0, 0.99, 0.96, 0.0))
		fog.albedo_texture = _soft()
		fog.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		fog.billboard_keep_scale = true
		var puff := _quiet(f._mesh(n, card, fog))
		puff.name = "puff%d" % i


## 切着的四样：[皮, 切开的瓤, 半径]。最后一样是叠起来切面条的面片
const HUES := [["#4E9A5B", "#BFE0A0", 0.0125], ["#E8823A", "#F6A75B", 0.0110], ["#D9485F", "#F08A84", 0.0130], ["#F1DFB8", "#F6E8C8", 0.0080]]


static func _coin(st: SurfaceTool, r: float, d: float, xf: Transform3D) -> void:
	var seg := 8
	for i in seg:
		var a := TAU * i / seg
		var b := TAU * (i + 1) / seg
		var A := Vector3(cos(a) * r, 0, sin(a) * r)
		var B := Vector3(cos(b) * r, 0, sin(b) * r)
		var up := Vector3(0, d * 0.5, 0)
		st.set_normal(xf.basis * Vector3.UP)
		for v: Vector3 in [up, A + up, B + up]:
			st.add_vertex(xf * v)
		for q: Array in [[A + up, A], [A - up, A], [B - up, B], [A + up, A], [B - up, B], [B + up, B]]:
			st.set_normal((xf.basis * (q[1] as Vector3)).normalized())
			st.add_vertex(xf * (q[0] as Vector3))


## 锅里、盘里的菜：红黄绿三色混着一堆，分成四拨，颠起来各飞各的
static func _stew(f: Node3D, n: Node3D, H: float, wide: float) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for g in 4:
		var clump := _part(n, "f%d" % g)
		var st := _st()
		for k in 9:
			var a := dice.randf() * TAU
			var far := sqrt(dice.randf()) * wide
			_coin(st, 0.0095 * H, 0.0050 * H, Transform3D(Basis.from_euler(Vector3(dice.randf_range(-0.7, 0.7), a, dice.randf_range(-0.7, 0.7))), Vector3(cos(a) * far, 0.004 + 0.013 * dice.randf() * (1.2 - far / wide), sin(a) * far) * H))
		_bare(_quiet(f._mesh(clump, st.commit(), f._toon(Color(["#BFE0A0", "#F6A75B", "#E86A62", "#F3D272"][g])))))


static func _wok(f: Node3D, n: Node3D, H: float) -> void:
	f._mesh(n, _round([[0.0, 0.020], [0.006, 0.040], [0.020, 0.066], [0.040, 0.084], [0.043, 0.086]], H, 22), f._toon(Color("#3A3A44")))
	_quiet(f._mesh(n, _round([[0.043, 0.0855], [0.038, 0.078], [0.020, 0.060], [0.008, 0.036], [0.004, 0.0]], H, 22, false), f._toon(Color("#565863"))))
	f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0.076, 0.034, -0.025) * H, Vector3(0.112, 0.043, -0.037) * H]), 0.0055 * H, 6), f._toon(Color("#3A3A44")))
	f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0.108, 0.042, -0.036) * H, Vector3(0.192, 0.052, -0.064) * H]), 0.0085 * H, 7, 0.0075 * H), f._toon(Color("#8A5A3A")))
	_stew(f, _part(n, "food", Vector3(0, 0.008, 0) * H), H, 0.036)
	_fuse(f, n, ["food"])


## 锅里：food 几成满，fly 颠起来几分，hop 颠到第几下（圈）
static func run_wok(n: Node3D, run: Dictionary, H: float) -> void:
	var food: Node3D = n.get_node("food")
	var k := float(run.get("food", 0.0))
	food.visible = k > 0.03
	var fly := float(run.get("fly", 0.0))
	var hop := float(run.get("hop", 0.0))
	var spin := float(run.get("spin", 0.0))
	for i in 4:
		var c := food.get_child(i) as Node3D
		# 往前送的时候贴着锅底滑到前沿，往回一带就离了锅，翻个身从后头落下来
		var u := fposmod(hop - 0.055 * i, 1.0)
		var air := clampf((u - 0.18) / 0.62, 0.0, 1.0)
		var up := 4.0 * air * (1.0 - air) * fly * (0.85 + 0.15 * sin(i * 2.0))
		c.position = Vector3(0.004 * sin(i * 2.0) * fly, 0.074 * up, lerpf(0.020, -0.016, air) * fly) * H
		c.rotation = Vector3(-TAU * air * fly if fly > 0.5 else 0.0, spin * (0.8 + 0.15 * i), 0.0)
		c.scale = Vector3.ONE * lerpf(0.35, 1.0, k)


# ----------------------------------------------------------------------
# 台面上这会儿是什么样。run 是 chores3d.gd 每帧写的：mode（wok 炒菜、dough 和面、soup 炖汤）、top 台面多高、at 离人多远、base 要不要柜子……
# ----------------------------------------------------------------------

static func run_range(n: Node3D, run: Dictionary, H: float) -> void:
	n.position = Vector3(float(run.get("x", 0.0)) * H, float(run.top), float(run.at))
	var mode: String = run.mode
	(n.get_node("base") as Node3D).visible = run.base
	(n.get_node("stove") as Node3D).visible = mode != "dough"
	(n.get_node("stove") as Node3D).position.x = (STOVE.x if mode == "wok" else STOVE.x - 0.055) * H
	(n.get_node("board") as Node3D).visible = mode == "wok"
	(n.get_node("plate") as Node3D).visible = mode == "wok"
	(n.get_node("knead") as Node3D).visible = mode == "dough"
	(n.get_node("pot") as Node3D).visible = mode == "soup"
	(n.get_node("rest") as Node3D).visible = mode == "wok" and bool(run.get("rest", false))
	var fire := float(run.get("fire", 0.0))
	var big := float(run.get("flare", 0.0))
	var beat := 0.85 + 0.15 * sin(float(run.t) * 23.0)
	var flame: Node3D = n.get_node("stove/flame")
	flame.visible = fire > 0.02
	flame.scale = Vector3(H, maxf(0.013 * fire * beat, 0.001) * H, H)
	var lick: Node3D = n.get_node("stove/lick")
	lick.visible = big > 0.02
	lick.scale = Vector3((1.0 + 1.1 * big) * H, maxf(0.085 * big * beat, 0.001) * H, (1.0 + 1.1 * big) * H)
	var left := float(run.get("veg", 0.0))
	var heap := float(run.get("pile", 0.0))
	for i in HUES.size():
		var veg: Node3D = n.get_node("veg%d" % i)
		veg.visible = left > 0.02 and int(run.get("hue", 0)) == i
		if veg.visible:
			veg.position = Vector3(float(run.cut), THICK if mode == "wok" else 0.002, BOARD.y) * H
			veg.scale = Vector3(left * LONG * H, 1.0, 1.0)
		var pile: Node3D = n.get_node("pile%d" % i)
		pile.visible = heap > 0.03 and int(run.get("hue", 0)) == i
		if pile.visible:
			pile.position = run.pile_at
			pile.scale = Vector3(lerpf(0.45, 1.0, heap), lerpf(0.30, 1.0, heap), lerpf(0.55, 1.0, heap))
	var dish: Node3D = n.get_node("plate/dish")
	dish.visible = float(run.get("dish", 0.0)) > 0.03
	dish.scale = Vector3.ONE * lerpf(0.4, 1.15, float(run.get("dish", 0.0)))
	if mode == "dough":
		var dough: Node3D = n.get_node("knead/dough")
		dough.visible = run.has("dough")
		if dough.visible:
			dough.transform = run.dough
		var sheet: Node3D = n.get_node("knead/sheet")
		sheet.visible = float(run.get("sheet", 0.0)) > 0.001
		if sheet.visible:
			var r := float(run.sheet) * H
			sheet.transform = Transform3D(Basis(Vector3.UP, float(run.spin)) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(r * float(run.get("fold", 1.0)), r, H)), Vector3(0, 0.0045 * H, BOARD.y * H))
		var pin: Node3D = n.get_node("knead/pin")
		pin.position = run.pin
		pin.rotation = Vector3(float(run.roll), float(run.get("skew", 0.0)), 0)
	var lid: Node3D = n.get_node("lid")
	lid.visible = mode == "soup"
	if mode == "soup":
		lid.transform = run.lid
		(n.get_node("pot/bits") as Node3D).rotation.y = float(run.spin)
	var hot := float(run.get("steam", 0.0))
	for i in 3:
		var puff: MeshInstance3D = n.get_node("puff%d" % i)
		puff.visible = hot > 0.03
		if puff.visible:
			var u := fposmod(float(run.t) * 0.42 + i / 3.0, 1.0)
			puff.position = Vector3((STOVE.x if mode == "wok" else STOVE.x - 0.055) + 0.012 * sin(u * 5.0 + i * 2.0), BURNER + 0.055 + 0.150 * u, STOVE.y) * H
			puff.scale = Vector3.ONE * (0.55 + 1.3 * u)
			(puff.material_override as StandardMaterial3D).albedo_color.a = 0.42 * hot * smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.45, 1.0, u))


const LONG := 0.115        ## 一根菜多长


# ----------------------------------------------------------------------
# 花架子：一条木头架子三盆花，君子兰、大叶子、一盆红的
# ----------------------------------------------------------------------

static func _rack(f: Node3D, n: Node3D, H: float) -> void:
	var wood := _st()
	Kit.box_into(wood, Vector3(0.540, 0.014, 0.150) * H, Transform3D(Basis.IDENTITY, Vector3(0, RACK - 0.007, 0) * H))
	Kit.box_into(wood, Vector3(0.500, 0.012, 0.120) * H, Transform3D(Basis.IDENTITY, Vector3(0, 0.095, 0) * H))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			Kit.box_into(wood, Vector3(0.017, RACK - 0.014, 0.017) * H, Transform3D(Basis.IDENTITY, Vector3(x * 0.250, (RACK - 0.014) * 0.5, z * 0.058) * H))
	f._mesh(n, wood.commit(), f._toon(Color("#A5743F")))
	for i in 3:
		var pot := _part(n, "pot%d" % i, Vector3(POTS[i], RACK, 0) * H)
		scan(f, pot, "clay", Vector3.ZERO, 0.76, Vector3(0, i * 0.7, 0), H)
		_quiet(f._mesh(pot, _round([[0.084, 0.052], [0.090, 0.0]], H, 14, false), f._toon(Color("#5A4034"))))
		var plant := _part(pot, "plant", Vector3(0, 0.086, 0) * H)
		match i:
			0:
				# 君子兰：宽叶子往两边披，当中一柄橙红的花
				_bare(scan(f, plant, "strap", Vector3(0, 0, 0), 1.05, Vector3(0, 0.4, 0), H))
				_bloom(f, plant, H, 0.105, "#F07B3C", 9, 0.026, 0.0125)
			1:
				_bare(scan(f, plant, "leafy", Vector3(0, 0, 0), 0.78, Vector3(0, 0.9, 0), H))
			2:
				# 绣球一样的一盆红花：圆叶子一层，花挤在上头
				var leaf := _st()
				var dice := RandomNumberGenerator.new()
				dice.seed = 3
				for k in 26:
					var a := k * 2.4
					var far := 0.018 + 0.046 * sqrt(k / 26.0)
					_coin(leaf, dice.randf_range(0.013, 0.019) * H, 0.0024 * H, Transform3D(Basis(Vector3(-sin(a), 0, cos(a)), -0.35 - 8.0 * far) * Basis(Vector3.UP, a), Vector3(cos(a) * far, 0.066 - 9.0 * far * far + 0.012 * dice.randf(), sin(a) * far) * H))
				for k in 5:
					Kit.tube_into(leaf, PackedVector3Array([Vector3.ZERO, Vector3(cos(k * 1.3) * 0.030, 0.062, sin(k * 1.3) * 0.030) * H]), 0.0026 * H, 4)
				_bare(f._mesh(plant, leaf.commit(), f._toon(Color("#4E9A5B"))))
				for q: Array in [[0.0, 0.098, 0.004], [0.036, 0.086, 0.012], [-0.034, 0.088, 0.010], [0.006, 0.084, -0.030]]:
					var top := _part(plant, "b", Vector3(q[0], q[1] - 0.095, q[2]) * H)
					_bloom(f, top, H, 0.095, "#D9485F", 8, 0.015, 0.0095)
		_fuse(f, plant)
	_fuse(f, n, ["plant"])
	var fall := _st()
	_coin(fall, 0.015 * H, 0.0024 * H, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.6)), Vector3.ZERO))
	var leaf_: MeshInstance3D = _quiet(f._mesh(n, fall.commit(), f._toon(Color("#B9A24A"))))
	leaf_.name = "fall"
	leaf_.visible = false


## 一柄花：一根杆子，顶上一簇小喇叭挤成个球
static func _bloom(f: Node3D, n: Node3D, H: float, tall: float, hue: String, count: int, r: float, petal: float) -> void:
	_quiet(f._mesh(n, Kit.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, tall, 0) * H]), 0.0034 * H, 5), f._toon(Color("#6BA35A"))))
	var st := _st()
	for k in count:
		var y := 1.0 - 1.35 * (k + 0.5) / count
		var a := k * 2.4
		var way := Vector3(cos(a) * sqrt(maxf(0.0, 1.0 - y * y)), y, sin(a) * sqrt(maxf(0.0, 1.0 - y * y)))
		for m in 5:
			var side := way.cross(Vector3(0.3, 0.2, 0.9)).normalized().rotated(way, TAU * m / 5.0)
			var o := (Vector3(0, tall, 0) + way * r) * H
			var tip := o + (side * petal + way * petal * 0.35) * H
			var wing := way.cross(side) * petal * 0.46 * H
			st.set_normal((way + side * 0.25).normalized())
			var tris := [o, o + (tip - o) * 0.62 + wing, tip, o, tip, o + (tip - o) * 0.62 - wing]
			if wing.cross(tip - o).dot(way) > 0.0:      # 正面朝外（顺时针），不然照着的那面是黑的
				tris.reverse()
			for v: Vector3 in tris:
				st.add_vertex(v)
	_bare(f._mesh(n, st.commit(), f._toon(Color(hue))))


## 花架子这会儿：lean 三盆各歪几分，pick 剪下来的那片叶子掉到哪（Vector3，没有就不画）
static func run_rack(n: Node3D, run: Dictionary, H: float) -> void:
	n.position = run.at
	for i in 3:
		var plant: Node3D = n.get_node("pot%d/plant" % i)
		var to: Vector2 = run.lean[i]
		plant.rotation = Vector3(to.y, 0, to.x)
		plant.scale = Vector3.ONE * float(run.get("grow", 1.0))
	var fall: Node3D = n.get_node("fall")
	fall.visible = run.has("fall")
	if fall.visible:
		fall.transform = run.fall


## 水壶嘴里的水：从 a 落到 b（人自己的坐标），没在浇就收起来
static func pour(n: Node3D, a: Vector3, b: Vector3, on: float) -> void:
	var rain: MeshInstance3D = n.get_meta("rain")
	rain.visible = on > 0.05 and n.visible and a.y > b.y
	if rain.visible:
		rain.position = a
		rain.basis = Basis(Vector3.RIGHT, Vector3.UP * (a.y - b.y), Vector3.BACK) * Basis.IDENTITY
		rain.scale = Vector3(on, a.y - b.y, on)


static func snip(n: Node3D, open: float) -> void:
	(n.get_node("l") as Node3D).rotation.z = 0.36 * open
	(n.get_node("r") as Node3D).rotation.z = -0.36 * open
