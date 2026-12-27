extends RefCounted
## 毛笔字的家什（ink3d.gd 用）：几个字的笔画、写到第几笔笔尖在哪；一张书案（毡子、砚台、水盂、笔搁、纸），地书的长杆笔、水桶和地上的水迹。
## 一个字是一串墨点子（MultiMesh，一笔画完只画一次），写到哪露到哪。
const Kit := preload("res://scripts/world3d/kit3d.gd")
const Ware := preload("res://scripts/world3d/ware3d.gd")
const Works := preload("res://scripts/world3d/works3d.gd")
const OWN := ["own_desk_ink", "own_ground"]
const KINDS := ["own_desk_ink", "own_ground", "hair_pen", "mop_pen"]

## 笔画的骨架，自己照楷书的走法点的：字框 1×1，x 从左往右、y 从上往下。
## 头一个字母是哪种笔：h 横竖（两头重）、p 撇（越走越细）、n 捺（末了一顿再出锋）、d 点
const GLYPHS := {
	"大": [["h", .14, .40, .50, .37, .86, .36], ["p", .50, .10, .48, .42, .34, .70, .12, .90], ["n", .49, .40, .64, .66, .92, .88]],
	"天": [["h", .24, .22, .76, .20], ["h", .12, .46, .88, .44], ["p", .50, .22, .47, .50, .34, .74, .12, .92], ["n", .49, .47, .66, .72, .93, .90]],
	"山": [["h", .50, .12, .50, .80], ["h", .20, .42, .20, .82, .80, .80], ["h", .80, .40, .80, .85]],
	"中": [["h", .24, .30, .27, .62], ["h", .24, .31, .76, .29, .73, .60], ["h", .28, .59, .73, .57], ["h", .50, .08, .50, .94]],
	"上": [["h", .50, .14, .50, .82], ["h", .50, .46, .76, .44], ["h", .12, .84, .88, .82]],
	"永": [["d", .45, .07, .56, .17], ["h", .33, .29, .54, .27, .53, .86, .43, .79], ["p", .15, .46, .38, .44, .28, .66, .11, .80], ["p", .82, .31, .70, .42, .56, .50], ["n", .55, .47, .68, .68, .92, .85]],
	"月": [["p", .31, .14, .30, .56, .15, .91], ["h", .31, .15, .72, .14, .72, .87, .62, .81], ["h", .32, .38, .70, .37], ["h", .31, .60, .70, .59]],
	"平": [["h", .22, .20, .78, .18], ["d", .31, .29, .39, .42], ["p", .69, .27, .60, .42], ["h", .10, .54, .90, .52], ["h", .50, .20, .50, .95]],
	"安": [["d", .48, .04, .54, .14], ["d", .19, .20, .15, .34], ["h", .19, .23, .84, .21, .76, .33], ["p", .47, .31, .34, .60, .68, .92], ["p", .67, .50, .50, .74, .20, .93], ["h", .11, .55, .89, .53]],
	"春": [["h", .26, .16, .74, .15], ["h", .30, .29, .70, .28], ["h", .13, .43, .87, .41], ["p", .50, .05, .42, .44, .09, .70], ["n", .54, .42, .72, .58, .94, .69], ["h", .36, .60, .36, .93], ["h", .36, .61, .66, .60, .65, .92], ["h", .37, .75, .64, .74], ["h", .37, .90, .65, .89]],
}
const FAT := 0.047           ## 一笔半宽，占字框的几分之几
const LIFT := 0.34           ## 两笔当中提笔挪过去几秒
const MOST := 200            ## 一个字最多几个墨点子

# ---- 书案：宽、高、深；人站着写
const DESK := Vector3(0.420, 0.470, 0.250)
const CELL := 0.082          ## 纸上一个字多大
const PAPER := Vector2(0.096, 0.186)
const STONE := Vector3(-0.142, 0.012, -0.010)       ## 砚台在右手边：离案面正中
# ---- 地书
const BIG := 0.205           ## 地上一个字多大
const POLE := 0.560          ## 手到笔尖多长
const PAIL := Vector3(-0.330, 0.0, 0.130)

static var _book := {}


## 一个字怎么写：{dabs: [[x, y, 半宽, 第几秒]], T 几秒, moves: [[起笔那秒, 收笔那秒, 起点, 终点]]}
static func glyph(ch: String) -> Dictionary:
	if _book.has(ch):
		return _book[ch]
	var dabs := []
	var moves := []
	var t := 0.0
	for s: Array in GLYPHS[ch]:
		var c := Curve2D.new()
		var n := (s.size() - 1) / 2
		for i in n:
			var at := Vector2(s[1 + i * 2], s[2 + i * 2])
			var bend := Vector2.ZERO
			if i > 0 and i < n - 1 and s[0] != "h":      # 撇捺是弯的，横折、竖钩拐硬弯
				bend = (Vector2(s[3 + i * 2], s[4 + i * 2]) - Vector2(s[i * 2 - 1], s[i * 2])) * 0.20
			c.add_point(at, -bend, bend)
		var long := c.get_baked_length()
		var dur := 0.28 + long * 0.95
		var k := maxi(int(ceilf(long / 0.036)), 4)
		for i in k + 1:
			var u := float(i) / k
			var fat := 1.0
			match str(s[0]):
				"h": fat = 0.78 + 0.34 * (smoothstep(0.16, 0.0, u) + smoothstep(0.86, 1.0, u))
				"p": fat = lerpf(1.18, 0.22, pow(u, 1.5))
				"n": fat = lerpf(0.42, 1.55, smoothstep(0.0, 0.80, u)) * (1.0 - 0.80 * smoothstep(0.82, 1.0, u))
				"d": fat = lerpf(0.45, 1.35, smoothstep(0.0, 0.8, u))
			var at := c.sample_baked(long * u)
			dabs.append([at.x, at.y, FAT * fat, t + dur * smoothstep(-0.12, 1.12, u)])
		moves.append([t, t + dur, c, long])
		t += dur + LIFT
	_book[ch] = {"dabs": dabs, "T": t - LIFT, "moves": moves}
	return _book[ch]


## 写到第 t 秒：{at 笔尖在字框哪儿, up 提起来几成, n 露几个墨点子}
static func tip(ch: String, t: float) -> Dictionary:
	var g := glyph(ch)
	var n := 0
	for d: Array in g.dabs:
		n += int(d[3] <= t)
	var moves: Array = g.moves
	for i in moves.size():
		var m: Array = moves[i]
		if t < m[0]:       # 提着笔往下一笔去
			var to: Vector2 = (m[2] as Curve2D).sample_baked(0.0)
			var from: Vector2 = to if i == 0 else (moves[i - 1][2] as Curve2D).sample_baked(moves[i - 1][3])
			var u := clampf((t - (float(m[0]) - LIFT)) / LIFT, 0.0, 1.0)
			return {"at": from.lerp(to, smoothstep(0.0, 1.0, u)), "up": sin(PI * u) if i > 0 else 1.0 - u, "n": n}
		if t <= m[1]:
			var u := inverse_lerp(-0.12, 1.12, 0.5)
			var v := clampf((t - float(m[0])) / (float(m[1]) - float(m[0])), 0.0, 1.0)
			# smoothstep 反过来：笔尖和墨点子一个钟
			u = 0.5 - sin(asin(1.0 - 2.0 * v) / 3.0)
			return {"at": (m[2] as Curve2D).sample_baked(float(m[3]) * clampf(lerpf(-0.12, 1.12, u), 0.0, 1.0)), "up": 0.0, "n": n}
	return {"at": (moves[-1][2] as Curve2D).sample_baked(moves[-1][3]), "up": clampf((t - float(g.T)) / 0.4, 0.0, 1.0), "n": n}


## 字框里的一点 → 平放着的一张（人在 -Z 那头看，字的左边是人的左手边 +X，字头朝前 +Z）
static func flat(at: Vector2, size: float) -> Vector3:
	return Vector3((0.5 - at.x) * size, 0.0, (0.5 - at.y) * size)


# ----------------------------------------------------------------------

static func build(f: Node3D, kind: String, n: Node3D) -> void:
	var H: float = f.height
	match kind:
		"own_desk_ink":
			_desk(f, n, H)
		"own_ground":
			_ground(f, n, H)
		"hair_pen":
			# 毛笔：手捏着的地方是原点，笔尖朝 -Y
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, 0.074, 0) * H, Vector3(0, -0.030, 0) * H]), 0.0036 * H, 8), f._toon(Color("#A5743F")))
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, -0.026, 0) * H, Vector3(0, -0.033, 0) * H]), 0.0046 * H, 8), f._toon(Color("#F4EEE1")))
			f._mesh(n, Kit.loft(_cone([[-0.033, 0.0044], [-0.040, 0.0054], [-0.048, 0.0036], [-0.056, 0.0006]], H)), f._toon(Color("#2B2A33")))
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, 0.074, 0) * H, Vector3(0, 0.079, 0) * H]), 0.0022 * H, 6), f._toon(Color("#D9485F")))
			Ware._fuse(f, n)
		"mop_pen":
			# 地书的长杆笔：一根竹竿，头上绑一截海绵
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, 0.150, 0) * H, Vector3(0, -POLE + 0.060, 0) * H]), 0.0062 * H, 8), f._toon(Color("#D9B06A")))
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, -POLE + 0.072, 0) * H, Vector3(0, -POLE + 0.048, 0) * H]), 0.0090 * H, 8), f._toon(Color("#2E8B7A")))
			f._mesh(n, Kit.loft(_cone([[-POLE + 0.050, 0.012], [-POLE + 0.036, 0.019], [-POLE + 0.016, 0.013], [-POLE, 0.0015]], H)), f._toon(Color("#F4EEE1")))
			Ware._fuse(f, n)


## 一圈一圈的圆：[[多高, 半径], …]
static func _cone(rows: Array, H: float) -> Array:
	if float(rows[0][0]) > float(rows[-1][0]):      # 放样从下往上，反着来面就朝里了
		rows = rows.duplicate()
		rows.reverse()
	return rows.map(func(r: Array) -> Array: return [float(r[0]) * H, float(r[1]) * H, float(r[1]) * H])


## 圆圆的一片墨
static func _drop() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in 10:
		for v: Vector3 in [Vector3.ZERO, Vector3(cos(TAU * i / 10.0), 0, sin(TAU * i / 10.0)), Vector3(cos(TAU * (i + 1) / 10.0), 0, sin(TAU * (i + 1) / 10.0))]:
			st.add_vertex(v)
	return st.commit()


static func _word(f: Node3D, n: Node3D, name: String, at: Vector3, c: Color) -> MultiMeshInstance3D:
	var all := []
	all.resize(MOST)
	all.fill(Transform3D.IDENTITY)
	var m := Ware._glow(c)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := Works._many(f, n, name, _drop(), m, all)
	mi.position = at
	Ware._quiet_all(mi)
	mi.multimesh.visible_instance_count = 0
	return mi


## 换一个字：墨点子各就各位；写到第几点只改露几个
static func ink(mi: MultiMeshInstance3D, ch: String, count: int, size: float) -> void:
	if str(mi.get_meta("ch", "")) != ch:
		mi.set_meta("ch", ch)
		var dabs: Array = glyph(ch).dabs
		for i in mini(dabs.size(), MOST):
			var d: Array = dabs[i]
			mi.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * float(d[2]) * size), flat(Vector2(d[0], d[1]), size) + Vector3(0, i * size * 0.00004, 0)))
	mi.multimesh.visible_instance_count = mini(count, mini((glyph(ch).dabs as Array).size(), MOST))


# ----------------------------------------------------------------------
# 书案
# ----------------------------------------------------------------------

static func _desk(f: Node3D, n: Node3D, H: float) -> void:
	var b := DESK
	var base := Ware._part(n, "base")
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			f._mesh(base, Kit.box(Vector3(0.022, b.y - 0.016, 0.022) * H), f._toon(Color("#7D3B2A")), Vector3(x * (b.x * 0.5 - 0.030), (b.y - 0.016) * 0.5, z * (b.z * 0.5 - 0.020)) * H)
		f._mesh(base, Kit.box(Vector3(0.014, 0.014, b.z - 0.050) * H), f._toon(Color("#7D3B2A")), Vector3(x * (b.x * 0.5 - 0.030), 0.110, 0) * H)
		# 案头翘起来一点
		f._mesh(base, Kit.box(Vector3(0.014, 0.020, b.z) * H), f._toon(Color("#A5502F")), Vector3(x * (b.x * 0.5 - 0.002), b.y - 0.003, 0) * H)
	f._mesh(base, Kit.box(Vector3(b.x, 0.016, b.z) * H), f._toon(Color("#A5502F")), Vector3(0, b.y - 0.008, 0) * H)
	f._mesh(base, Kit.box(Vector3(b.x - 0.060, 0.020, 0.010) * H), f._toon(Color("#7D3B2A")), Vector3(0, b.y - 0.030, -b.z * 0.5 + 0.018) * H)
	# 砚台、水盂、笔搁上搭着一支、镇纸
	f._mesh(base, Kit.box(Vector3(0.058, 0.012, 0.076) * H), f._toon(Color("#4A4B55")), Vector3(STONE.x, b.y + 0.006, STONE.z) * H)
	Ware._bare(f._mesh(base, Kit.ellipsoid(Vector3(0.021, 0.0012, 0.026) * H, 12, 4), f._toon(Color("#17161C")), Vector3(STONE.x, b.y + 0.0122, STONE.z - 0.004) * H))
	f._mesh(base, Kit.ellipsoid(Vector3(0.016, 0.012, 0.016) * H, 12, 8), f._toon(Color("#8FB8C4")), Vector3(STONE.x, b.y + 0.010, 0.066) * H)
	f._mesh(base, Kit.box(Vector3(0.010, 0.012, 0.044) * H), f._toon(Color("#8FB8C4")), Vector3(0.166, b.y + 0.006, 0.030) * H)
	f._mesh(base, Kit.tube(PackedVector3Array([Vector3(0.125, b.y + 0.014, 0.036) * H, Vector3(0.196, b.y + 0.010, 0.020) * H]), 0.0036 * H, 7), f._toon(Color("#E0A24A")))
	Ware._bare(f._mesh(base, Kit.box(Vector3(0.190, 0.0016, 0.214) * H), f._toon(Color("#5F6E5A")), Vector3(0, b.y + 0.0008, 0) * H))      # 毡子
	Ware._fuse(f, base)
	for i in 2:
		var sheet := Ware._part(n, "sheet%d" % i, Vector3(0, b.y + 0.0022, 0) * H)
		var red: bool = i == 0
		Ware._quiet(Ware._bare(f._mesh(sheet, Kit.box(Vector3(PAPER.x, 0.0008, PAPER.y) * H), f._toon(Color("#C8322B") if red else Color("#F8F2E2")))))
		for k in 2:
			_word(f, sheet, "word%d" % k, Vector3(0, 0.0009, _row(k)) * H, Color("#1B181E"))


## 一张纸两个字，第几个字在纸上多靠前
static func _row(k: int) -> float:
	return (0.5 - k) * CELL * 1.06


static func _run_desk(n: Node3D, job: Dictionary, H: float) -> void:
	n.position = Vector3(0, 0, float(job.at))
	for i in 2:
		var sheet: Node3D = n.get_node("sheet%d" % i)
		sheet.visible = i == int(job.sheet)
		if sheet.visible:
			sheet.position = Vector3(float(job.slide.x), (DESK.y + 0.0022) * H + float(job.slide.y), float(job.slide.z))
			for k in 2:
				ink(sheet.get_node("word%d" % k), job.word[k], job.count[k], CELL * H)


# ----------------------------------------------------------------------
# 地上的水迹：三个字，写完一个退一步；先写的先干
# ----------------------------------------------------------------------

static func _ground(f: Node3D, n: Node3D, H: float) -> void:
	for k in 3:
		_word(f, n, "word%d" % k, Vector3.ZERO, Color(0.10, 0.13, 0.20, 0.55))
	var pail := Ware._part(n, "pail")
	f._mesh(pail, Kit.loft(_cone([[0.0, 0.046], [0.030, 0.050], [0.092, 0.058]], H)), f._toon(Color("#D9485F")))
	f._mesh(pail, Kit.tube(PackedVector3Array([Vector3(-0.058, 0.090, 0) * H, Vector3(-0.044, 0.124, 0) * H, Vector3(0, 0.138, 0) * H, Vector3(0.044, 0.124, 0) * H, Vector3(0.058, 0.090, 0) * H]), 0.0022 * H, 5), f._toon(Color("#33323B")))
	Ware._bare(f._mesh(pail, Kit.ellipsoid(Vector3(0.053, 0.0010, 0.053) * H, 14, 4), f._toon(Color("#8FC4D4")), Vector3(0, 0.088, 0) * H))
	Ware._fuse(f, pail)


static func _run_ground(n: Node3D, job: Dictionary, H: float) -> void:
	n.transform = job.xf
	(n.get_node("pail") as Node3D).position = job.pail
	for k in 3:
		var mi: MultiMeshInstance3D = n.get_node("word%d" % k)
		mi.position = job.at[k]
		mi.visible = float(job.wet[k]) > 0.01
		ink(mi, job.word[k], job.count[k], BIG * H)
		(mi.material_override as StandardMaterial3D).albedo_color.a = 0.55 * float(job.wet[k])


static func run(n: Node3D, job: Dictionary, H: float) -> void:
	if job.kind == "own_ground":
		_run_ground(n, job, H)
	else:
		_run_desk(n, job, H)
