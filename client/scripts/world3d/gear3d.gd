extends RefCounted
## 一直做一件事（pursuit3d.gd）要用的家什：木吉他、足球、篮球、画架、调色板、画笔、乒乓球拍、对着打的半张球台。
## 照 figure3d._build_prop 的规矩搭：原点是手攥着、或者东西正当中的地方，单位是身高 H；一样颜色并成一张网格，一件东西三四次绘制。
const Kit := preload("res://scripts/world3d/kit3d.gd")
const SKETCH := preload("res://shaders/3d/sketch.gdshader")
const CHALKED := preload("res://shaders/3d/slate.gdshader")
const KINDS := ["guitar", "football", "hoopball", "palette", "brush", "own_easel", "paddle", "pingball", "own_board", "own_table", "racket", "shuttle", "chalk", "wiper", "flask", "own_slate", "own_canvas", "own_bench"]

## 吉他（单位：身高）。+Y 顺着琴颈往琴头，+Z 是琴面，原点在琴身正中。手按哪、扫哪照这几个数
const NUT := 0.330        ## 琴枕
const JOINT := 0.140      ## 琴颈接琴身
const HOLE := 0.042       ## 音孔正中
const FACE := 0.030       ## 琴面离正中多远
const BODY := [[-0.142, 0.030], [-0.137, 0.058], [-0.120, 0.088], [-0.092, 0.107], [-0.060, 0.110], [-0.028, 0.097], [-0.002, 0.079], [0.024, 0.071], [0.052, 0.075], [0.082, 0.083], [0.108, 0.079], [0.128, 0.062], [0.140, 0.030]]


static func build(f: Node3D, kind: String, n: Node3D) -> void:
	var H: float = f.height
	match kind:
		"guitar":
			_guitar(f, n, H)
		"football":
			_football(f, n, H)
		"hoopball":
			_hoopball(f, n, H)
		"palette":
			var wood := _st()
			_slab(wood, _oval(0.072, 0.052), 0.0035, 0.0, H)
			f._mesh(n, wood.commit(), f._toon(Color("#B98C58")))
			var dabs := ["#D9485F", "#F0C24B", "#2E8B7A", "#3D6FA8", "#F6F1E6"]
			for i in dabs.size():
				var a := -0.5 + i * 0.62
				f._mesh(n, Kit.ellipsoid(Vector3(0.0105, 0.0085, 0.0045) * H, 8, 5), f._toon(Color(dabs[i])), Vector3(cos(a) * 0.048, sin(a) * 0.034, -0.005) * H)
		"brush":
			# 长杆画笔：捏在杆子中段往下一点，笔尖朝 -Y
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, 0.085, 0) * H, Vector3(0, -0.050, 0) * H]), 0.0024 * H, 6, 0.0040 * H), f._toon(Color("#8E3A34")))
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, -0.048, 0) * H, Vector3(0, -0.062, 0) * H]), 0.0046 * H, 6), f._toon(Color("#C9CCD2")))
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, -0.062, 0) * H, Vector3(0, -0.082, 0) * H]), 0.0050 * H, 6, 0.0008 * H), f._toon(Color("#3A2A28")))
		"own_easel":
			_easel(f, n, H)
		"paddle":
			# 横拍：原点在拍柄正中，+Y 朝拍头，+Z 是正手那面（红胶皮）
			var face := _shift(_oval(0.046, 0.050), Vector2(0, BLADE))
			var red := _st()
			_slab(red, face, 0.0032, 0.0, H, false)
			f._mesh(n, red.commit(), f._toon(Color("#D9485F")))
			var black := _st()
			_slab(black, _shift(_oval(0.0462, 0.0502), Vector2(0, BLADE)), 0.0034, -0.0012, H, false)
			f._mesh(n, black.commit(), f._toon(Color("#2B2A33")))
			var wood := _st()
			_slab(wood, _shift(_oval(0.0468, 0.0508), Vector2(0, BLADE)), 0.0022, 0.0, H, true, false)
			Kit.box_into(wood, Vector3(0.0150, 0.066, 0.0125) * H, Transform3D(Basis.IDENTITY, Vector3(0, -0.004, 0) * H))
			f._mesh(n, wood.commit(), f._toon(Color("#C99E68")))
		"pingball":
			f._mesh(n, Kit.ellipsoid(Vector3.ONE * PING * H, 12, 8), f._toon(Color("#FFF6DC")))
		"racket":
			_bat(f, n, H)
		"shuttle":
			_shuttle(f, n, H)
		"own_board":
			_board(f, n, H)
		"own_table":
			_table(f, n, H)
		"chalk":
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, 0.010, 0) * H, Vector3(0, -0.026, 0) * H]), 0.0042 * H, 6, 0.0036 * H), f._toon(Color("#FBF8EE")))
		"wiper":
			# 板擦：-Y 是毡子那面，贴着黑板
			f._mesh(n, Kit.box(Vector3(0.034, 0.012, 0.070) * H), f._toon(Color("#B98C58")), Vector3(0, 0.016, 0) * H)
			f._mesh(n, Kit.box(Vector3(0.032, 0.010, 0.068) * H), f._toon(Color("#3A3740")), Vector3(0, 0.005, 0) * H)
		"flask":
			_flask(f, n, H)
		"own_slate":
			_slate(f, n, H)
		"own_canvas":
			_canvas(f, n, H)
		"own_bench":
			_bench(f, n, H)


## 两个人打的整张球台：正当中是网，长一米，隔多远就拉多长（_place_own）
static func _table(f: Node3D, n: Node3D, H: float) -> void:
	var w := TABLE.x * H
	var top := TABLE.y * H
	var green := _st()
	Kit.box_into(green, Vector3(w, 0.014 * H, 1.0), Transform3D(Basis.IDENTITY, Vector3(0, top - 0.007 * H, 0)))
	f._mesh(n, green.commit(), f._toon(Color("#2F6E62")))
	var white := _st()
	for x: float in [-1.0, 0.0, 1.0]:
		Kit.box_into(white, Vector3((0.011 if x != 0.0 else 0.005) * H, 0.002 * H, 1.0), Transform3D(Basis.IDENTITY, Vector3(x * (w * 0.5 - 0.006 * H), top + 0.001 * H, 0)))
	for z: float in [-1.0, 1.0]:
		Kit.box_into(white, Vector3(w, 0.002 * H, 0.016), Transform3D(Basis.IDENTITY, Vector3(0, top + 0.001 * H, z * 0.492)))
	Kit.box_into(white, Vector3(w * 1.08, 0.008 * H, 0.008), Transform3D(Basis.IDENTITY, Vector3(0, top + NET * H, 0)))
	f._mesh(n, white.commit(), f._toon(Color("#F4EEE1"))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dark := _st()
	for x: float in [-1.0, 1.0]:
		Kit.box_into(dark, Vector3(0.008 * H, NET * H + 0.012 * H, 0.012), Transform3D(Basis.IDENTITY, Vector3(x * w * 0.54, top + NET * 0.5 * H, 0)))
		for z: float in [-0.40, 0.40]:
			Kit.box_into(dark, Vector3(0.016 * H, top - 0.012 * H, 0.022), Transform3D(Basis.IDENTITY, Vector3(x * w * 0.40, (top - 0.012 * H) * 0.5, z)))
	for i in 9:      # 网：竖着几道就看得出是网，不用透明贴图
		Kit.box_into(dark, Vector3(0.0022 * H, NET * H, 0.003), Transform3D(Basis.IDENTITY, Vector3((i - 4) * w * 0.118, top + NET * 0.5 * H, 0)))
	for y: float in [0.3, 0.62]:
		Kit.box_into(dark, Vector3(w * 1.06, 0.0022 * H, 0.003), Transform3D(Basis.IDENTITY, Vector3(0, top + NET * y * H, 0)))
	f._mesh(n, dark.commit(), f._toon(Color("#4A4E57")))


## 折起一半的乒乓球台：半张平着，半张立着当墙，一个人对着打。原点在地上、平着那半张靠人的这一头，往 +Z 伸
const BLADE := 0.074       ## 拍面正中离拍柄正中
const PING := 0.0150       ## 球的半径。真球两厘米，照人的头身比放大一点，不然远处看不见
const TABLE := Vector3(0.44, 0.430, 0.52)      ## 宽、台面多高、多深
const NET := 0.075         ## 网多高
const WALL := 0.25         ## 立着的那半张多高

static func _board(f: Node3D, n: Node3D, H: float) -> void:
	var w := TABLE.x
	var top := TABLE.y
	var d := TABLE.z
	var green := _st()
	Kit.box_into(green, Vector3(w, 0.014, d) * H, Transform3D(Basis.IDENTITY, Vector3(0, top - 0.007, d * 0.5) * H))
	Kit.box_into(green, Vector3(w, WALL, 0.014) * H, Transform3D(Basis.IDENTITY, Vector3(0, top + WALL * 0.5 + 0.010, d + 0.010) * H))
	f._mesh(n, green.commit(), f._toon(Color("#2F6E62")))
	var white := _st()
	for x: float in [-1.0, 1.0]:
		Kit.box_into(white, Vector3(0.011, 0.002, d) * H, Transform3D(Basis.IDENTITY, Vector3(x * (w * 0.5 - 0.006), top + 0.001, d * 0.5) * H))
		Kit.box_into(white, Vector3(0.011, WALL, 0.002) * H, Transform3D(Basis.IDENTITY, Vector3(x * (w * 0.5 - 0.006), top + WALL * 0.5 + 0.010, d + 0.002) * H))
	Kit.box_into(white, Vector3(w, 0.002, 0.011) * H, Transform3D(Basis.IDENTITY, Vector3(0, top + 0.001, 0.006) * H))
	Kit.box_into(white, Vector3(w, 0.011, 0.002) * H, Transform3D(Basis.IDENTITY, Vector3(0, top + WALL + 0.004, d + 0.002) * H))
	Kit.box_into(white, Vector3(0.005, 0.002, d) * H, Transform3D(Basis.IDENTITY, Vector3(0, top + 0.001, d * 0.5) * H))
	Kit.box_into(white, Vector3(0.005, WALL, 0.002) * H, Transform3D(Basis.IDENTITY, Vector3(0, top + WALL * 0.5 + 0.010, d + 0.002) * H))
	f._mesh(n, white.commit(), f._toon(Color("#F4EEE1"))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var legs := _st()
	for x: float in [-1.0, 1.0]:
		for z: float in [0.07, d - 0.03]:
			Kit.tube_into(legs, PackedVector3Array([Vector3(x * w * 0.40, top - 0.012, z) * H, Vector3(x * w * 0.40, 0.0, z) * H]), 0.0085 * H, 6)
		Kit.tube_into(legs, PackedVector3Array([Vector3(x * w * 0.40, 0.09, 0.07) * H, Vector3(x * w * 0.40, 0.09, d - 0.03) * H]), 0.0060 * H, 6)
	f._mesh(n, legs.commit(), f._toon(Color("#4A4E57")))


# ----------------------------------------------------------------------
# 黑板、大画布：立在人侧后头，钉在地上，人转身它不动（study3d.gd）。原点在板面正中，板面朝 +Z（朝镜头）
# ----------------------------------------------------------------------

const SLATE := Vector2(0.72, 0.42)                       ## 黑板宽、高（身高的几分之几，下同）
const SLATE_AT := Vector3(-0.200, 0.735, -0.235)         ## 板面正中在哪：人站在原点，脸朝 +Z
const LINES := Vector2(-0.130, 0.085)                    ## 写字的那几行从哪到哪（离板面正中）
const ROW := Vector2(0.135, 0.062)                       ## 头一行多高，一行往下挪多少
const CANVAS := Vector2(0.64, 0.48)
const CANVAS_AT := Vector3(-0.160, 0.700, -0.235)

## 一块竖着的板面，朝 +Z，左上角是 UV 的 (0, 0)
static func _face(size: Vector2) -> ArrayMesh:
	var st := _st()
	var w := size * 0.5
	st.set_normal(Vector3.BACK)
	for q: Array in [[-1, 1, 0, 0], [1, 1, 1, 0], [1, -1, 1, 1], [-1, 1, 0, 0], [1, -1, 1, 1], [-1, -1, 0, 1]]:
		st.set_uv(Vector2(q[2], q[3]))
		st.add_vertex(Vector3(q[0] * w.x, q[1] * w.y, 0.0))
	return st.commit()


static func _sheet(f: Node3D, n: Node3D, size: Vector2, shader: Shader) -> void:
	var m := ShaderMaterial.new()
	m.shader = shader
	var face: MeshInstance3D = f._mesh(n, _face(size), m)
	face.name = "face"
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _slate(f: Node3D, n: Node3D, H: float) -> void:
	_sheet(f, n, SLATE * H, CHALKED)
	var face: ShaderMaterial = (n.get_node("face") as MeshInstance3D).material_override
	face.set_shader_parameter("lines", Vector4(0.5 + LINES.x / SLATE.x, 0.5 + LINES.y / SLATE.x, 0.5 - ROW.x / SLATE.y, ROW.y / SLATE.y))
	var wood := _st()
	var w := SLATE * 0.5
	for sg: float in [1.0, -1.0]:
		Kit.box_into(wood, Vector3(SLATE.x + 0.030, 0.016, 0.020) * H, Transform3D(Basis.IDENTITY, Vector3(0, sg * (w.y + 0.007), -0.004) * H))
		Kit.box_into(wood, Vector3(0.016, SLATE.y, 0.020) * H, Transform3D(Basis.IDENTITY, Vector3(sg * (w.x + 0.007), 0, -0.004) * H))
		var down := -SLATE_AT.y
		Kit.box_into(wood, Vector3(0.016, w.y - down, 0.016) * H, Transform3D(Basis.IDENTITY, Vector3(sg * w.x * 0.86, (w.y + down) * 0.5, -0.024) * H))
		Kit.box_into(wood, Vector3(0.020, 0.018, 0.190) * H, Transform3D(Basis.IDENTITY, Vector3(sg * w.x * 0.86, down + 0.016, -0.024) * H))
	Kit.box_into(wood, Vector3(SLATE.x * 0.86, 0.012, 0.012) * H, Transform3D(Basis.IDENTITY, Vector3(0, -SLATE_AT.y + 0.110, -0.024) * H))
	Kit.box_into(wood, Vector3(SLATE.x * 0.70, 0.007, 0.030) * H, Transform3D(Basis.IDENTITY, Vector3(0, -w.y - 0.012, 0.018) * H))
	Kit.box_into(wood, Vector3(SLATE.x, SLATE.y, 0.006) * H, Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.006) * H))
	f._mesh(n, wood.commit(), f._toon(Color("#9C6B3E")))
	var bits := _st()
	for q: Array in [[-0.20, 0.022], [-0.165, 0.016], [0.11, 0.024]]:
		Kit.box_into(bits, Vector3(q[1], 0.0065, 0.0065) * H, Transform3D(Basis.IDENTITY, Vector3(q[0], -w.y - 0.005, 0.022) * H))
	f._mesh(n, bits.commit(), f._toon(Color("#FBF8EE"))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _canvas(f: Node3D, n: Node3D, H: float) -> void:
	_sheet(f, n, CANVAS * H, SKETCH)
	((n.get_node("face") as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("dim", 0.80)
	var cloth := _st()
	Kit.box_into(cloth, Vector3(CANVAS.x + 0.004, CANVAS.y + 0.004, 0.018) * H, Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.0105) * H))
	f._mesh(n, cloth.commit(), f._toon(Color("#E4DAC4")))
	var wood := _st()
	var w := CANVAS * 0.5
	for sg: float in [1.0, -1.0]:
		Kit.tube_into(wood, PackedVector3Array([Vector3(sg * 0.13, w.y + 0.05, -0.030) * H, Vector3(sg * 0.21, -CANVAS_AT.y, 0.000) * H]), 0.0095 * H, 6)
	Kit.tube_into(wood, PackedVector3Array([Vector3(0, w.y, -0.034) * H, Vector3(0, -CANVAS_AT.y, -0.230) * H]), 0.0085 * H, 6)
	Kit.box_into(wood, Vector3(CANVAS.x * 0.80, 0.016, 0.034) * H, Transform3D(Basis.IDENTITY, Vector3(0, -w.y - 0.010, -0.002) * H))
	Kit.box_into(wood, Vector3(0.30, 0.014, 0.014) * H, Transform3D(Basis.IDENTITY, Vector3(0, w.y + 0.030, -0.030) * H))
	f._mesh(n, wood.commit(), f._toon(Color("#A5743F")))


# ----------------------------------------------------------------------
# 滴定台：台面、铁架子夹着一根滴定管、一排试管、一本摊开的本子；锥形瓶在手里。原点在地上、台子正中
# ----------------------------------------------------------------------

const BENCH := Vector3(0.58, 0.480, 0.210)      ## 宽、台面多高、多深
const BURETTE := Vector2(0.045, 0.004)          ## 管子立在台面哪儿（x、z）
const TUBE := Vector2(0.105, 0.330)             ## 管嘴、管口离台面多高

static func _bench(f: Node3D, n: Node3D, H: float) -> void:
	var top := BENCH.y
	var wood := _st()
	Kit.box_into(wood, Vector3(BENCH.x, 0.018, BENCH.z) * H, Transform3D(Basis.IDENTITY, Vector3(0, top - 0.009, 0) * H))
	f._mesh(n, wood.commit(), f._toon(Color("#5B6670")))
	var white := _st()
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			Kit.box_into(white, Vector3(0.020, top - 0.018, 0.020) * H, Transform3D(Basis.IDENTITY, Vector3(x * (BENCH.x * 0.5 - 0.018), (top - 0.018) * 0.5, z * (BENCH.z * 0.5 - 0.018)) * H))
	Kit.box_into(white, Vector3(BENCH.x - 0.05, 0.075, 0.012) * H, Transform3D(Basis.IDENTITY, Vector3(0, top - 0.058, BENCH.z * 0.5 - 0.018) * H))
	Kit.box_into(white, Vector3(0.150, 0.006, 0.105) * H, Transform3D(Basis.IDENTITY, Vector3(-0.150, top + 0.003, -0.030) * H))
	Kit.tube_into(white, PackedVector3Array([Vector3(BURETTE.x, top + TUBE.x + 0.020, BURETTE.y) * H, Vector3(BURETTE.x, top + TUBE.y, BURETTE.y) * H]), 0.0062 * H, 8)
	Kit.tube_into(white, PackedVector3Array([Vector3(BURETTE.x, top + TUBE.x + 0.022, BURETTE.y) * H, Vector3(BURETTE.x, top + TUBE.x, BURETTE.y) * H]), 0.0046 * H, 6, 0.0016 * H)
	Kit.box_into(white, Vector3(0.115, 0.034, 0.030) * H, Transform3D(Basis.IDENTITY, Vector3(0.200, top + 0.017, 0.045) * H))
	for i in 4:
		Kit.tube_into(white, PackedVector3Array([Vector3(0.158 + i * 0.028, top + 0.036, 0.045) * H, Vector3(0.158 + i * 0.028, top + 0.078, 0.045) * H]), 0.0078 * H, 8)
	f._mesh(n, white.commit(), f._toon(Color("#EEF0EA")))
	var iron := _st()
	var pole := BURETTE + Vector2(0.050, 0.040)
	Kit.box_into(iron, Vector3(0.090, 0.008, 0.070) * H, Transform3D(Basis.IDENTITY, Vector3(pole.x - 0.018, top + 0.004, pole.y - 0.010) * H))
	Kit.tube_into(iron, PackedVector3Array([Vector3(pole.x, top, pole.y) * H, Vector3(pole.x, top + TUBE.y - 0.020, pole.y) * H]), 0.0046 * H, 6)
	Kit.tube_into(iron, PackedVector3Array([Vector3(pole.x, top + 0.225, pole.y) * H, Vector3(BURETTE.x, top + 0.225, BURETTE.y) * H]), 0.0052 * H, 6)
	Kit.tube_into(iron, PackedVector3Array([Vector3(BURETTE.x - 0.012, top + TUBE.x + 0.026, BURETTE.y - 0.003) * H, Vector3(BURETTE.x + 0.016, top + TUBE.x + 0.026, BURETTE.y - 0.003) * H]), 0.0046 * H, 6)
	for i in 5:      # 本子上写好的几行、滴定管上的刻度
		Kit.box_into(iron, Vector3(0.055 - 0.010 * (i % 3), 0.001, 0.0022) * H, Transform3D(Basis.IDENTITY, Vector3(-0.187, top + 0.0066, -0.062 + i * 0.015) * H))
		Kit.box_into(iron, Vector3(0.0070, 0.0014, 0.0020) * H, Transform3D(Basis.IDENTITY, Vector3(BURETTE.x, top + 0.165 + i * 0.030, BURETTE.y - 0.0056) * H))
	f._mesh(n, iron.commit(), f._toon(Color("#4A4E57")))
	var hues := ["#D9485F", "#F0C24B", "#2E8B7A", "#3D6FA8"]
	for i in hues.size():
		f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0.158 + i * 0.028, top + 0.037, 0.045) * H, Vector3(0.158 + i * 0.028, top + 0.058 + 0.006 * (i % 2), 0.045) * H]), 0.0086 * H, 8), f._toon(Color(hues[i]))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 管子里的水：搭的时候一米长，还剩几成就拉多长
	var left: MeshInstance3D = f._mesh(n, Kit.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, 1.0, 0)]), 0.0072 * H, 8), f._toon(Color("#8FC7DA")), Vector3(BURETTE.x, top + TUBE.x + 0.034, BURETTE.y) * H)
	left.name = "left"
	left.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var drop: MeshInstance3D = f._mesh(n, Kit.ellipsoid(Vector3(0.0032, 0.0048, 0.0032) * H, 6, 5), f._toon(Color("#8FC7DA")))
	drop.name = "drop"
	drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 管子里的水退到哪、水滴落到哪：run 是 {at, left 还剩几成, drop 这一滴落了几分（负数是没在滴）}
static func run_bench(n: Node3D, run: Dictionary, H: float) -> void:
	n.position = run.at
	(n.get_node("left") as Node3D).scale.y = 0.180 * H * float(run.left)
	var drop: Node3D = n.get_node("drop")
	var fall := float(run.drop)
	drop.visible = fall >= 0.0
	drop.position = Vector3(BURETTE.x, BENCH.y + lerpf(TUBE.x, FLASK, fall * fall), BURETTE.y) * H


## 锥形瓶：原点在瓶底正中。底下是水（颜色由 tint 定），上头是玻璃
const FLASK := 0.088
static func _flask(f: Node3D, n: Node3D, H: float) -> void:
	var sized := func(q: Array) -> Array: return [q[0] * H, q[1] * H, q[2] * H]
	var juice: MeshInstance3D = f._mesh(n, Kit.loft([[0.0, 0.030, 0.030], [0.004, 0.0325, 0.0325], [0.028, 0.0225, 0.0225]].map(sized), 16, true, true), f._toon(Color("#DCE9EC")))
	juice.name = "juice"
	f._mesh(n, Kit.loft([[0.028, 0.0222, 0.0222], [0.056, 0.0105, 0.0105], [0.082, 0.0100, 0.0100], [FLASK, 0.0128, 0.0128]].map(sized), 16, false, true), f._toon(Color("#EEF4F4")))


const CLEAR := Color("#DCE9EC")
const PINK := Color("#E8608F")

## 瓶里的水染到几分红；一样的颜色不重复喂
static func stain(n: Node3D, k: float) -> void:
	k = snappedf(clampf(k, 0.0, 1.0), 0.04)
	if float(n.get_meta("k", -1.0)) == k:
		return
	n.set_meta("k", k)
	var c := CLEAR.lerp(PINK, k)
	var pal := PackedVector3Array()
	pal.resize(16)
	pal.fill(Vector3(c.r, c.g, c.b))
	((n.get_node("juice") as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("pal", pal)


static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)      # Kit.box_into 带顶点色：头一个顶点就得有，后头才不报格式不一
	st.set_uv(Vector2.ZERO)
	return st


static func _oval(a: float, b: float, seg := 20) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in seg:
		out.append(Vector2(cos(TAU * i / seg) * a, sin(TAU * i / seg) * b))
	return out


## 照轮廓切的一块板：前后两面平的，边是直的（逆时针的一圈点，z 正当中，d 半厚）
static func _slab(st: SurfaceTool, ring: PackedVector2Array, d: float, z: float, H: float, sides := true, faces := true) -> void:
	var mid := Vector2.ZERO
	for q in ring:
		mid += q / ring.size()
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		if faces:
			for s: float in [1.0, -1.0]:
				st.set_normal(Vector3(0, 0, s))
				for q: Vector2 in ([mid, b, a] if s > 0.0 else [mid, a, b]):
					st.add_vertex(Vector3(q.x, q.y, z + s * d) * H)
		if sides:
			var before := ring[(i - 1 + ring.size()) % ring.size()]
			var after := ring[(i + 2) % ring.size()]
			var na := (b - before).normalized()
			var nb := (after - a).normalized()
			var A := Vector3(na.y, -na.x, 0)
			var B := Vector3(nb.y, -nb.x, 0)
			for e: Array in [[a, -d, A], [a, d, A], [b, d, B], [a, -d, A], [b, d, B], [b, -d, B]]:
				st.set_normal(e[2])
				st.add_vertex(Vector3((e[0] as Vector2).x, (e[0] as Vector2).y, z + float(e[1])) * H)


## 半边轮廓 → 整圈，顺着曲线匀开
static func _outline(half: Array, grow := 0.0) -> PackedVector2Array:
	var c := Curve2D.new()
	var n := half.size()
	for i in n:
		var p := Vector2(half[i][1], half[i][0])
		var t := (Vector2(half[mini(i + 1, n - 1)][1], half[mini(i + 1, n - 1)][0]) - Vector2(half[maxi(i - 1, 0)][1], half[maxi(i - 1, 0)][0])) / 6.0
		c.add_point(p, -t, t)
	var out := PackedVector2Array()
	for i in 23:
		out.append(c.sample_baked(c.get_baked_length() * i / 22.0, true) + Vector2(grow, 0.0))
	for i in range(22, -1, -1):
		out.append(out[i] * Vector2(-1, 1))
	return out


static func _guitar(f: Node3D, n: Node3D, H: float) -> void:
	var ring := _outline(BODY)
	var side := _st()
	_slab(side, ring, FACE, 0.0, H)
	f._mesh(n, side.commit(), f._toon(Color("#7A3F22")))
	var top := _st()
	var inner := PackedVector2Array()
	for q in ring:
		inner.append(q * Vector2(0.955, 0.972))
	_slab(top, inner, 0.0012, FACE + 0.0008, H)
	f._mesh(n, top.commit(), f._toon(Color("#D99A52")))
	# 深色的都在一张上：音孔、护板、琴桥、指板、琴头、弦轴
	var dark := _st()
	_slab(dark, _shift(_oval(0.0255, 0.0255), Vector2(0, HOLE)), 0.0006, FACE + 0.0030, H, false)
	_slab(dark, PackedVector2Array([Vector2(0.024, 0.030), Vector2(0.046, 0.018), Vector2(0.058, -0.012), Vector2(0.044, -0.030), Vector2(0.028, -0.004)]), 0.0005, FACE + 0.0026, H, false)
	Kit.box_into(dark, Vector3(0.070, 0.013, 0.006) * H, Transform3D(Basis.IDENTITY, Vector3(0, -0.064, FACE + 0.004) * H))
	Kit.box_into(dark, Vector3(0.0290, NUT - HOLE - 0.022, 0.0050) * H, Transform3D(Basis.IDENTITY, Vector3(0, (NUT + HOLE + 0.022) * 0.5, FACE + 0.0040) * H))
	Kit.box_into(dark, Vector3(0.040, 0.088, 0.010) * H, Transform3D(Basis(Vector3.RIGHT, -0.20), Vector3(0, NUT + 0.045, FACE - 0.010) * H))
	f._mesh(n, dark.commit(), f._toon(Color("#33211E")))
	var neck := _st()
	Kit.box_into(neck, Vector3(0.0260, NUT - JOINT + 0.03, 0.014) * H, Transform3D(Basis.IDENTITY, Vector3(0, (NUT + JOINT - 0.03) * 0.5, FACE - 0.0055) * H))
	f._mesh(n, neck.commit(), f._toon(Color("#A5683A")))
	# 亮的：弦、品丝、弦钮
	var pale := _st()
	for i in 6:
		var x := lerpf(-0.0095, 0.0095, i / 5.0)
		Kit.box_into(pale, Vector3(0.0010, NUT + 0.064, 0.0010) * H, Transform3D(Basis.IDENTITY, Vector3(x, (NUT - 0.064) * 0.5, FACE + 0.0085) * H))
		var s := 1.0 if i < 3 else -1.0
		Kit.box_into(pale, Vector3(0.014, 0.0085, 0.006) * H, Transform3D(Basis.IDENTITY, Vector3(s * 0.0265, NUT + 0.020 + 0.024 * (i % 3), FACE - 0.012) * H))
	for i in 7:
		Kit.box_into(pale, Vector3(0.0285, 0.0012, 0.0010) * H, Transform3D(Basis.IDENTITY, Vector3(0, NUT - 0.024 * i * (1.0 - 0.035 * i), FACE + 0.0070) * H))
	f._mesh(n, pale.commit(), f._toon(Color("#E9DCC0"))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _shift(ring: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in ring:
		out.append(q + by)
	return out


static func ball_r(H: float, kind: String) -> float:
	return (0.066 if kind == "football" else 0.071) * minf(H, 1.5) / 1.0 * (1.0 if H > 1.2 else 1.12)


## 足球：白的，十二块黑五边形照二十面体的十二个尖摆
static func _football(f: Node3D, n: Node3D, H: float) -> void:
	var r := ball_r(H, "football")
	f._mesh(n, Kit.ellipsoid(Vector3.ONE * r, 18, 12), f._toon(Color("#F6F3EC")))
	var st := _st()
	var g := (1.0 + sqrt(5.0)) * 0.5
	for a: float in [1.0, -1.0]:
		for b: float in [g, -g]:
			for v: Vector3 in [Vector3(0, a, b), Vector3(a, b, 0), Vector3(b, 0, a)]:
				var o := v.normalized()
				var u := o.cross(Vector3(0.3, 0.8, 0.5)).normalized()
				var w := o.cross(u)
				var ring := PackedVector3Array()
				for i in 5:
					ring.append(u * cos(TAU * i / 5.0) + w * sin(TAU * i / 5.0))
				for i in 10:
					var p0 := (o + (ring[i / 2] if i % 2 == 0 else (ring[i / 2] + ring[(i / 2 + 1) % 5]) * 0.5) * 0.36).normalized()
					var p1 := (o + ((ring[i / 2] + ring[(i / 2 + 1) % 5]) * 0.5 if i % 2 == 0 else ring[(i / 2 + 1) % 5]) * 0.36).normalized()
					var tri := [o, p1, p0]
					if (p1 - o).cross(p0 - o).dot(o) > 0.0:
						tri = [o, p0, p1]
					for q: Vector3 in tri:
						st.set_normal(q)
						st.add_vertex(q * r * 1.022)
	f._mesh(n, st.commit(), f._toon(Color("#2B2A33"))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _hoopball(f: Node3D, n: Node3D, H: float) -> void:
	var r := ball_r(H, "hoopball")
	f._mesh(n, Kit.ellipsoid(Vector3.ONE * r, 18, 12), f._toon(Color("#D9763A")))
	var st := _st()
	for k in 4:
		var line := PackedVector3Array()
		for i in 25:
			var a := TAU * i / 24.0
			match k:
				0: line.append(Vector3(cos(a), sin(a), 0) * r)
				1: line.append(Vector3(0, sin(a), cos(a)) * r)
				_:
					var s := 1.0 if k == 2 else -1.0
					line.append(Vector3(s * (0.62 + 0.20 * cos(a * 2.0)), sin(a) * 0.80, cos(a) * 0.80).normalized() * r)
		Kit.tube_into(st, line, r * 0.030, 4)
	f._mesh(n, st.commit(), f._toon(Color("#3A2622"))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 画架：三条腿、托板、夹着纸的画板。原点在画纸正中，画纸朝 -Z；画到几成由 pursuit3d 喂给着色器
const PAPER := Vector2(0.250, 0.190)

static func _easel(f: Node3D, n: Node3D, H: float) -> void:
	# 腿搭的时候一米长，画纸离地多高就拉到多长（_place_own）
	var legs := _st()
	for x: float in [-1.0, 1.0]:
		Kit.tube_into(legs, PackedVector3Array([Vector3(x * 0.052 * H, 0.0, 0.014 * H), Vector3(x * 0.150 * H, -1.0, -0.060 * H)]), 0.0072 * H, 6)
	Kit.tube_into(legs, PackedVector3Array([Vector3(0, 0.0, 0.055 * H), Vector3(0, -1.0, 0.230 * H)]), 0.0066 * H, 6)
	(f._mesh(n, legs.commit(), f._toon(Color("#A5743F"))) as Node3D).name = "legs"
	var wood := _st()
	for x: float in [-1.0, 1.0]:
		Kit.tube_into(wood, PackedVector3Array([Vector3(x * 0.028, 0.155, 0.016) * H, Vector3(x * 0.052, 0.0, 0.014) * H]), 0.0072 * H, 6)
	Kit.tube_into(wood, PackedVector3Array([Vector3(0, 0.150, 0.022) * H, Vector3(0, 0.0, 0.055) * H]), 0.0066 * H, 6)
	Kit.box_into(wood, Vector3(0.265, 0.016, 0.040) * H, Transform3D(Basis.IDENTITY, Vector3(0, -0.118, -0.004) * H))
	f._mesh(n, wood.commit(), f._toon(Color("#A5743F")))
	var board := _st()
	Kit.box_into(board, Vector3(PAPER.x + 0.028, PAPER.y + 0.030, 0.008) * H, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.006) * H))
	f._mesh(n, board.commit(), f._toon(Color("#C99E68")))
	var st := _st()
	var w := PAPER * 0.5 * H
	st.set_normal(Vector3.FORWARD)
	for q: Array in [[-1, 1, 1, 0], [1, -1, 0, 1], [1, 1, 0, 0], [-1, 1, 1, 0], [-1, -1, 1, 1], [1, -1, 0, 1]]:
		st.set_uv(Vector2(q[2], q[3]))
		st.add_vertex(Vector3(q[0] * w.x, q[1] * w.y, 0.0))
	var m := ShaderMaterial.new()
	m.shader = SKETCH
	var sheet: MeshInstance3D = f._mesh(n, st.commit(), m)
	sheet.name = "sheet"
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var clip := _st()
	for x: float in [-0.075, 0.075]:
		Kit.box_into(clip, Vector3(0.022, 0.018, 0.012) * H, Transform3D(Basis.IDENTITY, Vector3(x, PAPER.y * 0.5 + 0.004, 0.0) * H))
	f._mesh(n, clip.commit(), f._toon(Color("#5C6470")))


# ----------------------------------------------------------------------
# 羽毛球拍、羽毛球
# ----------------------------------------------------------------------

const SWEET := 0.300      ## 攥着的地方到拍面正中
const HEAD := Vector2(0.0640, 0.0800)      ## 拍头半宽、半高
const SKIRT := 0.052      ## 球多长。真的六厘多，放大了一半，隔着一条街也看得见

## 拍子：原点在握把正中，+Y 朝拍头，+Z 是拍面
static func _bat(f: Node3D, n: Node3D, H: float) -> void:
	var ring := PackedVector3Array()
	for i in 25:
		var a := TAU * i / 24.0
		ring.append(Vector3(sin(a) * HEAD.x * (1.0 - 0.06 * cos(a)), SWEET + cos(a) * HEAD.y, 0) * H)
	var red := Kit.tube(ring, 0.0034 * H, 5)
	f._mesh(n, red, f._toon(Color("#D9485F")))
	f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, 0.050, 0) * H, Vector3(0, SWEET - HEAD.y, 0) * H]), 0.0026 * H, 6), f._toon(Color("#3A3E4C")))
	f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, -0.052, 0) * H, Vector3(0, 0.040, 0) * H, Vector3(0, 0.056, 0) * H]), 0.0088 * H, 8, 0.0040 * H), f._toon(Color("#2E8B7A")))
	var net := _st()
	for i in 9:
		var x := lerpf(-0.84, 0.84, i / 8.0)
		var y := sqrt(1.0 - x * x) * HEAD.y * 1.96
		Kit.box_into(net, Vector3(0.0011, y, 0.0008) * H, Transform3D(Basis.IDENTITY, Vector3(x * HEAD.x, SWEET, 0) * H))
	for i in 11:
		var y := lerpf(-0.86, 0.86, i / 10.0)
		var x := sqrt(1.0 - y * y) * HEAD.x * 1.96
		Kit.box_into(net, Vector3(x, 0.0011, 0.0008) * H, Transform3D(Basis.IDENTITY, Vector3(0, SWEET + y * HEAD.y, 0) * H))
	f._mesh(n, net.commit(), f._toon(Color("#F4EEE1"))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 球：球托朝 -Y，羽毛往 +Y 撒开，边上一圈尖
static func _shuttle(f: Node3D, n: Node3D, H: float) -> void:
	var s := SKIRT
	f._mesh(n, Kit.ellipsoid(Vector3(0.0125, 0.0120, 0.0125) * H, 10, 6), f._toon(Color("#FFFDF4")), Vector3(0, -s * 0.36, 0) * H)
	f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, -s * 0.34, 0) * H, Vector3(0, -s * 0.22, 0) * H]), 0.0132 * H, 10), f._toon(Color("#2E8B7A")))
	var st := _st()
	for i in 12:
		var a := TAU * i / 12.0
		var b := TAU * (i + 1) / 12.0
		var m := (a + b) * 0.5
		var p0 := Vector3(cos(a) * 0.0105, -s * 0.26, sin(a) * 0.0105)
		var p1 := Vector3(cos(b) * 0.0105, -s * 0.26, sin(b) * 0.0105)
		var q0 := Vector3(cos(a) * 0.0250, s * 0.50, sin(a) * 0.0250)
		var q1 := Vector3(cos(b) * 0.0250, s * 0.50, sin(b) * 0.0250)
		var tip := Vector3(cos(m) * 0.0290, s * 0.66, sin(m) * 0.0290)
		var up := Vector3(cos(m), -0.25, sin(m)).normalized()
		for v: Vector3 in [p0, q1, q0, p0, p1, q1, q0, q1, tip]:
			st.set_normal(up)
			st.add_vertex(v * H)
	var plume: ShaderMaterial = f._toon(Color("#FBF8EE"))
	plume.next_pass = null          # 空心的一圈，描边会把里头整个涂黑
	f._mesh(n, st.commit(), plume)


## 球托朝着 way 飞：-Y 对准它
static func along(way: Vector3) -> Basis:
	var d := way.normalized()
	if not d.is_finite() or d.length_squared() < 0.5:
		d = Vector3.DOWN
	return Basis(Quaternion(Vector3.DOWN, d)) if d.y < 0.999 else Basis(Vector3.RIGHT, PI)
