extends RefCounted
## 干活的家什：砌到一半的砖墙、钳工台、柜台上的算盘和纸包、大夫手里的片子和体温计（trades3d.gd 用）。
## 台虎钳、锤子、病历夹、水桶、机油壶是 Poly Haven 的 CC0 模型减面来的（tools/art/build_ware.py trade），其余照 ware3d.gd 的规矩搭、照它的 _fuse 焊。
## 数都是「身高的几分之几」。台子、墙的原点在地上、东西正中；手里拿的，原点是攥着的地方。
const Kit := preload("res://scripts/world3d/kit3d.gd")
const Ware := preload("res://scripts/world3d/ware3d.gd")
const Gear := preload("res://scripts/world3d/gear3d.gd")
const OWN := ["own_wall", "own_vise", "own_till"]
const KINDS := ["own_wall", "own_vise", "own_till", "brick", "laying", "file", "hammer", "punch", "square", "cog", "clipboard", "film", "mercury", "notes", "biro"]

# ---- 砖墙。照真砖（240×115×53 毫米、灰缝 10 毫米）和一米七的人算的
const BRICK := Vector3(0.1412, 0.0312, 0.0676)
const PITCH := Vector2(0.1471, 0.0371)              ## 一块砖连灰缝：多长、多高
const JOINT := 0.0059                               ## 灰缝多厚
const FIXED := 11                                   ## 来的时候已经砌好几层
const ROWS := 5                                     ## 接着往上砌几层
const ACROSS := 3                                   ## 一层砌几块
const STACK := Vector3(0.246, 0.0, -0.114)          ## 左手边那垛砖（离墙正中）
const STACKED := 13                                 ## 砖垛几层
const TUB := Vector3(-0.246, 0.4240, -0.114)         ## 右手边的灰板：板面正中

# ---- 钳工台。钳口和胳膊肘一般高
const BENCH := Vector3(0.560, 0.452, 0.200)
const JAW := Vector3(0.0, 0.1675, -0.055)           ## 钳口离台面上台虎钳的脚
const WORK := 0.0125                                ## 活儿露出钳口多高
const FILE := [0.046, 0.200]                        ## 锉刀：锉面从离手多远到多远

# ---- 柜台
const TILL := Vector3(0.620, 0.500, 0.180)
const ABACUS := Vector3(0.010, 0.0, -0.018)         ## 算盘摆在台面哪儿
const RODS := 13
const ROD := 0.0145                                 ## 两根档隔多远
const HALF := 0.0420                                ## 算盘半个框多深
const BEAM := 0.0140                                ## 横梁离正中多远
const BEAD := 0.0084                                ## 珠子多厚
const LEDGER := Vector3(0.196, 0.0, -0.022)
const WRAP := Vector3(-0.180, 0.0, -0.024)          ## 包东西的地方
const PILE := Vector3(-0.204, 0.0, 0.056)           ## 包好的摞在哪儿
const PACK := Vector3(0.080, 0.034, 0.056)          ## 一包多大


static func build(f: Node3D, kind: String, n: Node3D) -> void:
	var H: float = f.height
	match kind:
		"own_wall":
			_wall(f, n, H)
		"own_vise":
			_vise(f, n, H)
		"own_till":
			_till(f, n, H)
		"brick":
			f._mesh(n, Kit.box(BRICK * H), f._toon(Color("#B4583F")))
		"laying":
			# 瓦刀（砌砖的桃形铲）：手在把上，尖朝 -Y，铲面朝 ±Z
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, 0.040, 0) * H, Vector3(0, -0.034, 0) * H]), 0.0082 * H, 7, 0.0070 * H), f._toon(Color("#A5743F")))
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, -0.034, 0) * H, Vector3(0, -0.050, 0.010) * H, Vector3(0, -0.060, 0.002) * H]), 0.0032 * H, 5), f._toon(Color("#8B929C")))
			var leaf := _st()
			Gear._slab(leaf, PackedVector2Array([Vector2(-0.012, -0.056), Vector2(-0.031, -0.076), Vector2(-0.026, -0.108), Vector2(0.0, -0.150), Vector2(0.026, -0.108), Vector2(0.031, -0.076), Vector2(0.012, -0.056)]), 0.0024, 0.0, H)
			f._mesh(n, leaf.commit(), f._toon(Color("#C6CCD4")))
			_fuse(f, n)
			# 铲子上挑着的那坨灰
			var dab: MeshInstance3D = Ware._quiet(f._mesh(n, Kit.ellipsoid(Vector3(0.021, 0.030, 0.0085) * H, 10, 6), f._toon(Color("#D8D2C6")), Vector3(0, -0.092, 0.006) * H))
			dab.name = "dab"
		"file":
			f._mesh(n, Kit.loft([[0.030 * H, 0.0070 * H, 0.0070 * H], [0.018 * H, 0.0098 * H, 0.0098 * H], [-0.022 * H, 0.0086 * H, 0.0086 * H], [-0.032 * H, 0.0060 * H, 0.0060 * H]], 9), f._toon(Color("#C98A4B")))
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, -0.030, 0) * H, Vector3(0, -FILE[0], 0) * H]), 0.0036 * H, 5), f._toon(Color("#8B929C")))
			f._mesh(n, Kit.box(Vector3(0.0170, FILE[1] - FILE[0], 0.0046) * H), f._toon(Color("#8B929C")), Vector3(0, -(FILE[0] + FILE[1]) * 0.5, 0) * H)
			f._mesh(n, Kit.box(Vector3(0.0138, FILE[1] - FILE[0] - 0.012, 0.0056) * H), f._toon(Color("#6E7580")), Vector3(0, -(FILE[0] + FILE[1]) * 0.5, 0) * H)
			_fuse(f, n)
		"hammer":
			# 锤子：手在把尾，锤头在 -Y 那头，砸的那面朝 -X
			Ware.scan(f, n, "hammer", Vector3(0, 0.030, 0), 0.92, Vector3(0, 0, PI), H, "trade")
		"punch":
			# 样冲：尖扎在原点上，帽儿朝上
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, 0.0, 0) * H, Vector3(0, 0.010, 0) * H, Vector3(0, 0.0101, 0) * H, Vector3(0, 0.045, 0) * H]), 0.0008 * H, 6, 0.0046 * H), f._toon(Color("#8B929C")))
		"square":
			# 直角尺：手攥着厚的那条，薄的那条朝 -Y
			f._mesh(n, Kit.box(Vector3(0.056, 0.0120, 0.0066) * H), f._toon(Color("#4A4E57")), Vector3(0.018, 0, 0) * H)
			f._mesh(n, Kit.box(Vector3(0.0120, 0.074, 0.0020) * H), f._toon(Color("#D5DAE0")), Vector3(-0.004, -0.037, 0) * H)
			_fuse(f, n)
		"cog":
			_cog(f, n, H)
		"clipboard":
			_clip(f, n, H)
		"film":
			_film(f, n, H)
		"mercury":
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, 0.026, 0) * H, Vector3(0, -0.036, 0) * H]), 0.0034 * H, 6), f._toon(Color("#EAF2F5")))
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, -0.034, 0) * H, Vector3(0, -0.046, 0) * H]), 0.0030 * H, 6, 0.0018 * H), f._toon(Color("#B9C2CC")))
			f._mesh(n, Kit.box(Vector3(0.0012, 0.034, 0.0072) * H), f._toon(Color("#D9485F")), Vector3(0, -0.014, 0) * H)
			_fuse(f, n)
		"biro":
			# 圆珠笔：攥着的地方往下一寸是笔尖
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, 0.062, 0) * H, Vector3(0, -0.006, 0) * H]), 0.0036 * H, 6), f._toon(Color("#3E63B8")))
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, -0.006, 0) * H, Vector3(0, -0.020, 0) * H]), 0.0034 * H, 6, 0.0008 * H), f._toon(Color("#D5DAE0")))
			_fuse(f, n)
		"notes":
			# 一沓钱：攥着一头，另一头朝 -Y；上头那张单独掀
			var tone := ["#D98A8A", "#E6B7A0"]
			for i in 2:
				f._mesh(n, Kit.box(Vector3(0.040, 0.086, 0.0028) * H), f._toon(Color(tone[i])), Vector3(0.0, -0.030, -0.0030 * i) * H)
			_fuse(f, n)
			var top := _part(n, "top", Vector3(0, 0.006, 0.0022) * H)
			f._mesh(top, Kit.box(Vector3(0.040, 0.080, 0.0008) * H), f._toon(Color("#E99A94")), Vector3(0, -0.036, 0) * H)


static func _st() -> SurfaceTool:
	return Gear._st()


static func _part(n: Node3D, name: String, at := Vector3.ZERO) -> Node3D:
	return Ware._part(n, name, at)


static func _fuse(f: Node3D, n: Node3D, keep := []) -> void:
	Ware._fuse(f, n, keep)


## 一样的东西好多个：一笔画完，摆几个随时改
static func _many(f: Node3D, n: Node3D, name: String, mesh: Mesh, mat: Material, at: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i] if at[i] is Transform3D else Transform3D(Basis.IDENTITY, at[i]))
	var mi := MultiMeshInstance3D.new()
	mi.name = name
	mi.multimesh = mm
	mi.material_override = mat
	n.add_child(mi)
	return mi


# ----------------------------------------------------------------------
# 砖墙：底下十一层砌好了，两头留着茬；上头五层一块一块往上长
# ----------------------------------------------------------------------

## 第几块砖（不算砌好的）摆在哪：离墙正中
static func brick_at(k: int) -> Vector3:
	var r := FIXED + k / ACROSS
	return Vector3((k % ACROSS - (ACROSS - 1) * 0.5) * PITCH.x + (0.25 if r % 2 == 1 else -0.25) * PITCH.x, r * PITCH.y + BRICK.y * 0.5 + JOINT, 0.0)


static func _wall(f: Node3D, n: Node3D, H: float) -> void:
	var at := []
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	# 砖垛两摞：左手边一垛等着用，右手边一垛托着灰板
	for q: Array in [[STACK, STACKED], [TUB, STACKED]]:
		for r in int(q[1]):
			for k in 2:
				var turn := Basis(Vector3.UP, (PI * 0.5 if r % 2 == 1 else 0.0) + dice.randf_range(-0.05, 0.05))
				at.append(Transform3D(turn, (Vector3(q[0].x, 0.0006 + (r + 0.5) * (BRICK.y + 0.0004), q[0].z) + turn * Vector3(0, 0, (k - 0.5) * (BRICK.z + 0.004))) * H))
	var lie := []
	for r in FIXED:
		var wide := 5 if r < 4 else (4 if r < 8 else 3)
		for k in wide:
			at.append(Transform3D(Basis.IDENTITY, Vector3((k - (wide - 1) * 0.5) * PITCH.x + (0.25 if r % 2 == 1 else -0.25) * PITCH.x, r * PITCH.y + BRICK.y * 0.5 + JOINT, 0.0) * H))
			lie.append((at[-1] as Transform3D).origin)
	n.set_meta("still", at.size())
	n.set_meta("laid", lie.size())
	for k in ROWS * ACROSS:
		at.append(Transform3D(Basis.IDENTITY, brick_at(k) * H))
		lie.append((at[-1] as Transform3D).origin)
	var red: ShaderMaterial = f._toon(Color("#B4583F"))
	_many(f, n, "bricks", Kit.box(BRICK * H), red, at)
	# 灰缝：每块砖底下一条、右边一条，比砖面缩进去一点
	var mud := _st()
	Kit.box_into(mud, Vector3(PITCH.x, JOINT * 1.3, BRICK.z - 0.0060) * H, Transform3D(Basis.IDENTITY, Vector3(-JOINT * 0.5, -(BRICK.y + JOINT) * 0.5, 0) * H))
	Kit.box_into(mud, Vector3(JOINT * 1.2, BRICK.y, BRICK.z - 0.0060) * H, Transform3D(Basis.IDENTITY, Vector3(-PITCH.x * 0.5, 0, 0) * H))
	var pale: ShaderMaterial = f._toon(Color("#D8D2C6"))
	pale.next_pass = null
	Ware._quiet_all(_many(f, n, "mud", mud.commit(), pale, lie))
	# 刚铺上去的灰
	var bed := _st()
	Kit.box_into(bed, Vector3(1.0, JOINT * 1.5 * H, (BRICK.z - 0.004) * H), Transform3D(Basis.IDENTITY, Vector3(0.5, 0, 0)))
	var wet: MeshInstance3D = Ware._bare(Ware._quiet(f._mesh(n, bed.commit(), f._toon(Color("#C9C2B4")))))
	wet.name = "bed"
	# 灰板、一堆灰、脚边的水桶
	var tub := _part(n, "tub", TUB * H)
	f._mesh(tub, Kit.box(Vector3(0.176, 0.012, 0.150) * H), f._toon(Color("#C8955C")), Vector3(0, -0.006, 0) * H)
	f._mesh(tub, Kit.ellipsoid(Vector3(0.062, 0.030, 0.048) * H, 14, 8), f._toon(Color("#D8D2C6")), Vector3(0.0, 0.004, 0) * H)
	f._mesh(tub, Kit.ellipsoid(Vector3(0.026, 0.014, 0.030) * H, 10, 6), f._toon(Color("#D8D2C6")), Vector3(0.056, 0.002, -0.020) * H)
	Ware.scan(f, tub, "bucket", Vector3(-0.020, -TUB.y + 0.0022, 0.190), 0.62, Vector3(0, 0.5, 0), H, "trade")
	_fuse(f, tub)
	# 准线：两头拴在砖上，一层一层往上挪
	var line := _part(n, "line")
	Ware._quiet(f._mesh(line, Kit.tube(PackedVector3Array([Vector3(-0.262, 0, 0) * H, Vector3(0.262, 0, 0) * H]), 0.0011 * H, 4), Ware._glow(Color("#D9485F"))))


## run：n 砌了几块，bed 灰铺了几成，from 从哪头铺，sink 沉下去几层（站到新脚手架上，墙看着就矮了）
static func _run_wall(n: Node3D, run: Dictionary, H: float) -> void:
	var k: int = run.n
	var down := float(run.get("sink", 0.0)) * PITCH.y * H
	var bricks: MultiMeshInstance3D = n.get_node("bricks")
	var mud: MultiMeshInstance3D = n.get_node("mud")
	bricks.multimesh.visible_instance_count = int(n.get_meta("still")) + k
	mud.multimesh.visible_instance_count = int(n.get_meta("laid")) + k
	var wet: Node3D = n.get_node("bed")
	var bed := float(run.get("bed", 0.0))
	wet.visible = bed > 0.02
	if wet.visible:
		var at := brick_at(k)
		wet.position = Vector3(at.x - PITCH.x * 0.5, at.y - (BRICK.y + JOINT) * 0.5 + 0.001, 0.0) * H
		wet.scale = Vector3(bed * PITCH.x * H, 1.0, 1.0)
	(n.get_node("line") as Node3D).position = Vector3(0.0, brick_at(mini(k, ROWS * ACROSS - 1)).y + BRICK.y * 0.5, -BRICK.z * 0.5 - 0.004) * H
	for q: Node3D in [bricks, mud, n.get_node("line")]:
		q.position.y = (0.0 if q is MultiMeshInstance3D else q.position.y) - down


# ----------------------------------------------------------------------
# 钳工台：一张铁皮台面的木头桌，当中一台虎钳咬着活儿
# ----------------------------------------------------------------------

static func _vise(f: Node3D, n: Node3D, H: float) -> void:
	var b := BENCH
	var wood := _st()
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			Kit.box_into(wood, Vector3(0.030, b.y - 0.020, 0.030) * H, Transform3D(Basis.IDENTITY, Vector3(x * (b.x * 0.5 - 0.022), (b.y - 0.020) * 0.5, z * (b.z * 0.5 - 0.022)) * H))
	Kit.box_into(wood, Vector3(b.x - 0.050, 0.012, b.z - 0.040) * H, Transform3D(Basis.IDENTITY, Vector3(0, 0.110, 0) * H))
	Kit.box_into(wood, Vector3(b.x - 0.040, 0.060, 0.012) * H, Transform3D(Basis.IDENTITY, Vector3(0, b.y - 0.052, -b.z * 0.5 + 0.018) * H))
	f._mesh(n, wood.commit(), f._toon(Color("#8F6A46")))
	f._mesh(n, Kit.box(Vector3(b.x, 0.020, b.z) * H), f._toon(Color("#A9B0B8")), Vector3(0, b.y - 0.010, 0) * H)
	f._mesh(n, Kit.box(Vector3(0.036, 0.008, 0.010) * H), f._toon(Color("#4A4E57")), Vector3(0.150, b.y - 0.052, -b.z * 0.5 + 0.009) * H)
	# 工具箱、机油壶、码着的齿轮毛坯
	f._mesh(n, Kit.box(Vector3(0.110, 0.046, 0.066) * H), f._toon(Color("#D9485F")), Vector3(0.205, b.y + 0.023, 0.040) * H)
	f._mesh(n, Kit.box(Vector3(0.050, 0.008, 0.012) * H), f._toon(Color("#4A4E57")), Vector3(0.205, b.y + 0.052, 0.040) * H)
	Ware.scan(f, n, "oil", Vector3(-0.232, b.y, 0.052), 0.62, Vector3(0, 0.5, 0), H, "trade")
	for i in 3:
		f._mesh(n, Kit.tube(PackedVector3Array([Vector3(-0.160, b.y + 0.0135 * i, 0.058) * H, Vector3(-0.160, b.y + 0.0135 * i + 0.0115, 0.058) * H]), (0.030 - 0.004 * i) * H, 12), f._toon(Color("#C6CCD4" if i % 2 == 0 else "#8B929C")))
	Ware.scan(f, n, "vice", Vector3(0, b.y, 0), 1.0, Vector3(0, PI, 0), H, "trade")
	# 夹着的活儿：一块铁，上头锉得发亮
	f._mesh(n, Kit.box(Vector3(0.050, 0.036, 0.0086) * H), f._toon(Color("#7D8590")), Vector3(JAW.x, b.y + JAW.y + WORK - 0.018, JAW.z) * H)
	f._mesh(n, Kit.box(Vector3(0.050, 0.0024, 0.0088) * H), f._toon(Color("#EEF2F5")), Vector3(JAW.x, b.y + JAW.y + WORK - 0.0010, JAW.z) * H)
	_fuse(f, n)
	# 锉下来的铁屑，越攒越多
	var dust := _st()
	var dice := RandomNumberGenerator.new()
	dice.seed = 4
	for i in 26:
		var a := dice.randf() * TAU
		var far := sqrt(dice.randf()) * 0.034
		Kit.box_into(dust, Vector3(0.0050, 0.0016, 0.0026) * H, Transform3D(Basis.from_euler(Vector3(0, a * 3.0, dice.randf_range(-0.4, 0.4))), Vector3(cos(a) * far, 0.0012 + 0.004 * (1.0 - far / 0.034), sin(a) * far * 0.7) * H))
	var heap: MeshInstance3D = Ware._bare(Ware._quiet(f._mesh(n, dust.commit(), f._toon(Color("#DDE3E8")), Vector3(0.052, b.y, -0.066) * H)))
	heap.name = "dust"
	# 搁在台上的锉刀、锤子：手里拿着哪样，台上就少哪样
	var file := _part(n, "file", Vector3(0.150, b.y + 0.006, -0.050) * H)
	file.rotation = Vector3(PI * 0.5, 1.35, 0)
	build(f, "file", file)
	var ham := _part(n, "hammer", Vector3(-0.090, b.y + 0.0075, -0.074) * H)
	ham.rotation = Vector3(PI * 0.5, -1.25, 0)
	build(f, "hammer", ham)


static func _run_vise(n: Node3D, run: Dictionary, _H: float) -> void:
	(n.get_node("file") as Node3D).visible = run.get("held", "") != "file"
	(n.get_node("hammer") as Node3D).visible = run.get("held", "") != "hammer"
	var k := float(run.get("dust", 0.0))
	var heap: Node3D = n.get_node("dust")
	heap.visible = k > 0.03
	heap.position.x = absf(heap.position.x)
	heap.scale = Vector3.ONE * lerpf(0.35, 1.0, k)


## 刚做好的一个齿轮
static func _cog(f: Node3D, n: Node3D, H: float) -> void:
	var ring := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		var r := 0.026 if (i / 2) % 2 == 0 else 0.0205
		ring.append(Vector2(cos(a), sin(a)) * r)
	var st := _st()
	Gear._slab(st, ring, 0.0110, 0.0, H)
	f._mesh(n, st.commit(), f._toon(Color("#D5DAE0")), Vector3(0, -0.026, 0) * H)
	f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, -0.026, -0.0075) * H, Vector3(0, -0.026, 0.0075) * H]), 0.0100 * H, 10), f._toon(Color("#8B929C")))
	f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, -0.026, -0.0082) * H, Vector3(0, -0.026, 0.0082) * H]), 0.0050 * H, 8), f._toon(Color("#33323B")))
	_fuse(f, n)


# ----------------------------------------------------------------------
# 柜台：算盘、账本、糖罐子、包东西的纸和绳
# ----------------------------------------------------------------------

static func _till(f: Node3D, n: Node3D, H: float) -> void:
	var c := TILL
	var base := _part(n, "base")
	f._mesh(base, Kit.box(Vector3(c.x - 0.024, c.y - 0.056, c.z - 0.024) * H), f._toon(Color("#A5743F")), Vector3(0, -(c.y - 0.056) * 0.5 - 0.016, 0) * H)
	var panel := _st()
	for x: float in [-0.195, 0.0, 0.195]:
		for z: float in [-1.0, 1.0]:
			Kit.box_into(panel, Vector3(0.170, c.y - 0.150, 0.006) * H, Transform3D(Basis.IDENTITY, Vector3(x, -c.y * 0.5 + 0.004, z * (c.z * 0.5 - 0.011)) * H))
	f._mesh(base, panel.commit(), f._toon(Color("#C8955C")))
	f._mesh(base, Kit.box(Vector3(c.x - 0.040, 0.044, c.z - 0.040) * H), f._toon(Color("#4A4E57")), Vector3(0, -c.y + 0.022, 0) * H)
	f._mesh(base, Kit.box(Vector3(c.x, 0.018, c.z) * H), f._toon(Color("#7D5730")), Vector3(0, -0.009, 0) * H)
	# 两只糖罐子、一轴纸绳
	for q: Array in [[0.280, 0.058, "#F3D272", "#E86A62"], [-0.282, 0.054, "#BFE0A0", "#E8823A"]]:
		var at := Vector3(q[0], 0, q[1])
		f._mesh(base, Ware._round([[0.0, 0.022], [0.004, 0.026], [0.034, 0.026]], H, 12), f._toon(Color(q[2])), at * H)
		f._mesh(base, Ware._round([[0.034, 0.0262], [0.050, 0.0262], [0.057, 0.018]], H, 12, false), f._toon(Color("#DDEBEC")), at * H)
		f._mesh(base, Ware._round([[0.057, 0.0205], [0.066, 0.0205], [0.068, 0.006], [0.074, 0.006], [0.0745, 0.0]], H, 12), f._toon(Color(q[3])), at * H)
	f._mesh(base, Ware._round([[0.0, 0.019], [0.003, 0.019], [0.0035, 0.012], [0.030, 0.012], [0.0305, 0.019], [0.0335, 0.019], [0.034, 0.0]], H, 12), f._toon(Color("#E7D3A8")), Vector3(-0.122, 0, 0.064) * H)
	# 账本：摊开两页，画着格
	var book := _part(base, "book", LEDGER * H)
	f._mesh(book, Kit.box(Vector3(0.150, 0.004, 0.106) * H), f._toon(Color("#2E8B7A")), Vector3(0, 0.002, 0) * H)
	for sg: float in [-1.0, 1.0]:
		f._mesh(book, Kit.box(Vector3(0.070, 0.004, 0.098) * H), f._toon(Color("#F6F3EA")), Vector3(sg * 0.0355, 0.0055, 0) * H, Vector3(0, 0, sg * 0.03))
	var rule := _st()
	for i in 7:
		for sg: float in [-1.0, 1.0]:
			Kit.box_into(rule, Vector3(0.060, 0.0006, 0.0012) * H, Transform3D(Basis(Vector3.BACK, sg * 0.03), Vector3(sg * 0.0355, 0.0080, 0.038 - 0.0125 * i) * H))
	Ware._bare(Ware._quiet(f._mesh(book, rule.commit(), f._toon(Color("#D9A0A0")))))
	# 算盘架子
	var rack := _part(base, "abacus", ABACUS * H)
	var wide := ROD * RODS + 0.010
	var frame := _st()
	for z: float in [-HALF, HALF]:
		Kit.box_into(frame, Vector3(wide + 0.012, 0.0145, 0.0062) * H, Transform3D(Basis.IDENTITY, Vector3(0, 0.0078, z) * H))
	for x: float in [-1.0, 1.0]:
		Kit.box_into(frame, Vector3(0.0062, 0.0145, HALF * 2.0) * H, Transform3D(Basis.IDENTITY, Vector3(x * (wide * 0.5 + 0.003), 0.0078, 0) * H))
	f._mesh(rack, frame.commit(), f._toon(Color("#5A3A2A")))
	var rods := _st()
	Kit.box_into(rods, Vector3(wide, 0.0090, 0.0034) * H, Transform3D(Basis.IDENTITY, Vector3(0, 0.0078, BEAM) * H))
	for i in RODS:
		Kit.box_into(rods, Vector3(0.0016, 0.0016, HALF * 2.0) * H, Transform3D(Basis.IDENTITY, Vector3(rod_x(i), 0.0078, 0) * H))
	Ware._bare(f._mesh(rack, rods.commit(), f._toon(Color("#8A5A3A"))))
	_fuse(f, book)
	_fuse(f, base)
	# 九十一颗珠子，一笔画完
	var bead := _st()
	Kit.loft_into(bead, [[-BEAD * 0.48 * H, 0.0024 * H, 0.0024 * H], [0.0, 0.0066 * H, 0.0062 * H], [BEAD * 0.48 * H, 0.0024 * H, 0.0024 * H]], 6, true, true, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	var dark: ShaderMaterial = f._toon(Color("#33232A"))
	dark.next_pass = null
	var at := []
	at.resize(RODS * 7)
	at.fill(Vector3.ZERO)
	Ware._quiet_all(_many(f, n, "beads", bead.commit(), dark, at)).position = ABACUS * H
	n.set_meta("shown", "")
	# 包东西：纸、要包的东西、包好的
	var sheet: MeshInstance3D = Ware._bare(Ware._quiet(f._mesh(n, Kit.box(Vector3(0.140, 0.0012, 0.120) * H), f._toon(Color("#D9B88A")))))
	sheet.name = "sheet"
	var goods := _part(n, "goods")
	f._mesh(goods, Kit.box(Vector3(0.060, 0.026, 0.040) * H), f._toon(Color("#F4EEE1")), Vector3(0, 0.013, 0) * H)
	f._mesh(goods, Kit.box(Vector3(0.0605, 0.0100, 0.0405) * H), f._toon(Color("#D9485F")), Vector3(0, 0.013, 0) * H)
	_fuse(f, goods)
	for i in 4:
		var pack := _part(n, "pack%d" % i)
		f._mesh(pack, Kit.box(PACK * H), f._toon(Color("#D9B88A")), Vector3(0, PACK.y * 0.5, 0) * H)
		Ware._bare(f._mesh(pack, Kit.box(Vector3(0.034, 0.0012, 0.030) * H), f._toon(Color("#D9485F")), Vector3(0.016, PACK.y + 0.0004, 0.010) * H))
		if i < 3:
			_twine(f, pack, H)
			_fuse(f, pack)
		else:
			_fuse(f, pack)
			var tie := _part(pack, "twine")
			_twine(f, tie, H)
			_fuse(f, tie)


## 十字捆一道绳，上头打个蝴蝶扣
static func _twine(f: Node3D, n: Node3D, H: float) -> void:
	var st := _st()
	Kit.box_into(st, Vector3(PACK.x + 0.0030, PACK.y + 0.0030, 0.0026) * H, Transform3D(Basis.IDENTITY, Vector3(0, PACK.y * 0.5, 0) * H))
	Kit.box_into(st, Vector3(0.0026, PACK.y + 0.0030, PACK.z + 0.0030) * H, Transform3D(Basis.IDENTITY, Vector3(0, PACK.y * 0.5, 0) * H))
	for sg: float in [-1.0, 1.0]:
		Kit.tube_into(st, PackedVector3Array([Vector3(0, PACK.y + 0.002, 0) * H, Vector3(sg * 0.012, PACK.y + 0.012, 0.006) * H, Vector3(sg * 0.019, PACK.y + 0.006, 0.0) * H, Vector3(0, PACK.y + 0.003, 0) * H]), 0.0014 * H, 4)
	Ware._bare(f._mesh(n, st.commit(), f._toon(Color("#FFF8E6"))))


## 第几根档（从人的左手边数，个位在右手边）在哪
static func rod_x(i: int) -> float:
	return ((RODS - 1) * 0.5 - i) * ROD


static func _run_till(n: Node3D, run: Dictionary, H: float) -> void:
	n.position = Vector3(0.0, float(run.top), float(run.at))
	(n.get_node("base") as Node3D).position = Vector3.ZERO
	var digits: String = run.digits
	if n.get_meta("shown") != digits:
		n.set_meta("shown", digits)
		var mm: MultiMesh = (n.get_node("beads") as MultiMeshInstance3D).multimesh
		for i in RODS:
			var d := digits.unicode_at(i) - 48
			for k in 7:
				var z := 0.0
				if k < 5:
					z = BEAM - 0.0026 - BEAD * (k + 0.5) if k < d % 5 else -HALF + 0.0038 + BEAD * (4 - k + 0.5)
				else:
					z = BEAM + 0.0026 + BEAD * (k - 5 + 0.5) if k == 5 and d >= 5 else HALF - 0.0038 - BEAD * (6 - k + 0.5)
				mm.set_instance_transform(i * 7 + k, Transform3D(Basis.IDENTITY, Vector3(rod_x(i), 0.0078, z) * H))
	var fold := float(run.get("fold", 0.0))
	var sheet: Node3D = n.get_node("sheet")
	sheet.visible = run.has("fold") and fold < 0.98
	sheet.position = (WRAP + Vector3(0, 0.0010, 0)) * H
	sheet.scale = Vector3(lerpf(1.0, 0.56, fold), 1.0, lerpf(1.0, 0.50, fold))
	var goods: Node3D = n.get_node("goods")
	goods.visible = run.has("goods") and fold < 0.60
	if goods.visible:
		goods.position = run.goods
	var live: Node3D = n.get_node("pack3")
	live.visible = run.has("pack")
	if live.visible:
		live.position = run.pack
		live.scale = Vector3(1.0, lerpf(0.75, 1.0, smoothstep(0.3, 1.0, fold)), 1.0) * lerpf(0.90, 1.0, fold)
		(live.get_node("twine") as Node3D).visible = bool(run.get("tied", false))
	for i in 3:
		var one: Node3D = n.get_node("pack%d" % i)
		one.visible = int(run.get("stack", 0)) > i
		one.position = (PILE + Vector3(0.003 * (i % 2), PACK.y * i, 0)) * H
		one.rotation.y = 0.08 * (1 - i)


# ----------------------------------------------------------------------
# 大夫手里的
# ----------------------------------------------------------------------

## 病历夹：左手托着底，纸面朝 +Z，夹子在 +Y 那头
static func _clip(f: Node3D, n: Node3D, H: float) -> void:
	Ware.scan(f, n, "clip", Vector3(0, 0.048, 0.0), 0.86, Vector3(PI * 0.5, 0, 0) + Vector3(0, 0, PI), H, "trade")
	f._mesh(n, Kit.box(Vector3(0.098, 0.138, 0.0016) * H), f._toon(Color("#F6F3EA")), Vector3(0, 0.040, 0.0046) * H)
	var rule := _st()
	for i in 8:
		Kit.box_into(rule, Vector3(0.076 if i % 3 != 2 else 0.044, 0.0016, 0.0006) * H, Transform3D(Basis.IDENTITY, Vector3(0.0 if i % 3 != 2 else 0.016, 0.086 - 0.0135 * i, 0.0058) * H))
	Kit.box_into(rule, Vector3(0.018, 0.0060, 0.0006) * H, Transform3D(Basis.IDENTITY, Vector3(0.028, 0.099, 0.0058) * H))
	Ware._bare(Ware._quiet(f._mesh(n, rule.commit(), f._toon(Color("#7FA0C8")))))
	_fuse(f, n)


## X 光片：右手捏着右下角，往 -Y 那头长出去；半透明，一副肋骨
static func _film(f: Node3D, n: Node3D, H: float) -> void:
	var size := Vector2(0.150, 0.180)
	var pane := QuadMesh.new()
	pane.size = size * H
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = _xray()
	var mi: MeshInstance3D = Ware._quiet(f._mesh(n, pane, m, Vector3(size.x * 0.5 - 0.012, -size.y * 0.5 + 0.012, 0) * H))
	mi.rotation.z = PI


static var _ray: ImageTexture = null

## 胸片：脊梁骨、两边各八根肋骨、锁骨、心影，照位置算出来的一张 96×112 小图
static func _xray() -> ImageTexture:
	if _ray != null:
		return _ray
	var img := Image.create(96, 112, false, Image.FORMAT_RGBA8)
	for y in 112:
		for x in 96:
			var u := (x + 0.5) / 96.0 * 2.0 - 1.0
			var v := (y + 0.5) / 112.0
			var side := absf(u)
			var lung := smoothstep(0.10, 0.22, side) * (1.0 - smoothstep(0.62, 0.78, side + 0.25 * maxf(0.0, 0.35 - v))) * smoothstep(0.12, 0.24, v) * (1.0 - smoothstep(0.74, 0.86, v + 0.12 * side))
			var bone := 0.55 * (1.0 - smoothstep(0.05, 0.11, side)) * (0.75 + 0.25 * sin(v * 70.0))
			for k in 8:
				var line := 0.16 + 0.085 * k + 0.13 * side * side + 0.02 * k * side
				bone = maxf(bone, 0.46 * (1.0 - smoothstep(0.008, 0.018, absf(v - line))) * smoothstep(0.08, 0.16, side) * (1.0 - smoothstep(0.70, 0.80, side)))
			bone = maxf(bone, 0.60 * (1.0 - smoothstep(0.010, 0.022, absf(v - 0.13 + 0.05 * side))) * smoothstep(0.10, 0.18, side) * (1.0 - smoothstep(0.74, 0.86, side)))
			var heart := 0.42 * (1.0 - smoothstep(0.75, 1.10, Vector2((u - 0.14) / 0.30, (v - 0.62) / 0.17).length()))
			var body := 0.34 * (1.0 - smoothstep(0.80, 0.96, side)) * smoothstep(0.02, 0.10, v)
			var glow := clampf(body * (1.0 - 0.75 * lung) + bone + heart, 0.0, 1.0)
			var tone := Color(0.10, 0.17, 0.26).lerp(Color(0.86, 0.96, 1.0), glow)
			tone.a = lerpf(0.90, 0.78, glow)
			img.set_pixel(x, y, tone)
	img.generate_mipmaps()
	_ray = ImageTexture.create_from_image(img)
	return _ray


# ----------------------------------------------------------------------

static func run(n: Node3D, job: Dictionary, H: float) -> void:
	match job.kind:
		"own_wall":
			n.position = Vector3(0.0, 0.0, float(job.at))
			_run_wall(n, job, H)
		"own_vise":
			n.position = Vector3(0.0, 0.0, float(job.at))
			_run_vise(n, job, H)
		"own_till":
			_run_till(n, job, H)


## 一沓钱上头那张：拇指一捻掀过去
static func flick(n: Node3D, k: float) -> void:
	(n.get_node("top") as Node3D).rotation = Vector3(-2.6 * k, 0, 0)


## 瓦刀上挑着灰没有
static func load_up(n: Node3D, k: float) -> void:
	var dab: Node3D = n.get_node("dab")
	dab.visible = k > 0.05
	dab.scale = Vector3.ONE * lerpf(0.4, 1.0, k)
