extends RefCounted
## 消遣的家什：一副真在走的象棋、照相机、暗房的台子（leisure3d.gd 用）。
## 暖壶、灯泡、药水瓶是 Poly Haven 的 CC0 模型减面来的（tools/art/build_ware.py play），其余照 ware3d.gd 的规矩搭、照它的 _fuse 焊。
## 数都是「身高的几分之几」。棋盘的原点在盘面正中，-Z 那头是红的；照相机的原点在机身正中，镜头朝 +Z；暗房台子的原点在地上
const Kit := preload("res://scripts/world3d/kit3d.gd")
const Ware := preload("res://scripts/world3d/ware3d.gd")
const Works := preload("res://scripts/world3d/works3d.gd")
const Gear := preload("res://scripts/world3d/gear3d.gd")
const PANEL := 0.150           ## 跳舞毯一格多大，也是箭头离正中多远（身高的几分之几）
const OWN := ["own_chess", "own_dark", "own_pad"]
const KINDS := ["own_chess", "own_dark", "own_pad", "man", "slr", "tongs", "print", "rag"]

# ---- 象棋
const CELL := 0.0186                                ## 一格多大
const MAN := Vector2(0.0083, 0.0074)                ## 棋子半径、厚
const SLAB := Vector3(0.246, 0.0130, 0.192)         ## 棋盘：两边各留一条放吃下来的子
## 三盘棋：前八步照中炮对屏风马的走法，往后是 tools/art/xiangqi.py 那个小引擎走的，每一步都合规则、末了将死（走法 unit_leisure.gd 再验一遍）。
## 一步四个数：从第几行第几路到第几行第几路；行从红的底线往上数，路从红的左手数起
const GAMES := [
	"2724 9776 0726 9897 0807 9172 3242 6656 0122 5646 3646 7717 4656 9737 2161 3735 0717 9080 1777 8083 0020 8313 0514 9274 7776 6252 4252 6858 5262 7284 7686 8492 6272 7170 6162 7456 6292 9384 2464 5674 8696 5848 3848 1333 9295 3515 9535",
	"2724 9776 0726 9897 0807 9172 3242 6656 0122 5646 3646 7657 0757 7161 4656 6131 3444 9070 4454 6252 4252 3132 5464 9674 6474 7264 2191 3202 0002 7072 7473 6452 7372 6050 2634 9584 3453 8475 2234 7584 0252 5040 3040 9795 5777 9525 7797 2595 3446 8473 4654 7384 5466 8473 6674 7384 7486",
	"2724 9776 0726 9897 0807 9172 3242 6656 0120 5646 3646 7657 0757 7131 4656 3138 2638 9080 2151 8070 5155 6454 2454 6858 5575 7280 7574",
]
const BACK := "RNBAKABNR"

# ---- 暗房
const DARK := Vector3(0.560, 0.470, 0.190)
const TRAY := Vector3(0.150, 0.020, 0.118)
const TRAYS := [0.168, 0.0, -0.168]                 ## 显影、停影、定影：从人的左手到右手
const PAPER := Vector2(0.078, 0.060)
const LINE := Vector2(1.100, 0.040)                 ## 晾照片的绳：多高、离台子正中多远
const PEGS := [0.180, 0.060, -0.060, -0.180]


static func build(f: Node3D, kind: String, n: Node3D) -> void:
	var H: float = f.height
	match kind:
		"own_chess":
			_chess(f, n, H)
		"own_dark":
			_dark(f, n, H)
		"own_pad":
			_pad(f, n, H)
		"man":
			# 手里捏着转的一颗子
			f._mesh(n, _disc(H), f._toon(Color("#ECD49C")))
			Ware._bare(f._mesh(n, _face(H), f._toon(Color("#33323B"))))
			_fuse(f, n)
		"slr":
			_slr(f, n, H)
		"tongs":
			# 竹夹子：手捏在上头，尖朝 -Y
			for sg: float in [-1.0, 1.0]:
				f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, 0.030, 0) * H, Vector3(sg * 0.0075, -0.010, 0) * H, Vector3(sg * 0.0022, -0.076, 0) * H]), 0.0030 * H, 5), f._toon(Color("#D9B06A")))
			for sg: float in [-1.0, 1.0]:
				f._mesh(n, Kit.box(Vector3(0.0040, 0.012, 0.0090) * H), f._toon(Color("#D9485F")), Vector3(sg * 0.0026, -0.074, 0) * H)
			_fuse(f, n)
		"print":
			# 夹着的那张：夹子咬着上沿，往 -Y 垂
			_photo(f, n, H, "pic", Vector3(0, -PAPER.x * 0.5 + 0.006, 0), true)
		"rag":
			f._mesh(n, Kit.ellipsoid(Vector3(0.020, 0.0050, 0.017) * H, 9, 5), f._toon(Color("#E9C46A")))


static func _fuse(f: Node3D, n: Node3D, keep := []) -> void:
	Ware._fuse(f, n, keep)


# ----------------------------------------------------------------------
# 象棋
# ----------------------------------------------------------------------

static func _disc(H: float) -> ArrayMesh:
	var r := MAN.x * H
	var h := MAN.y * H
	return Kit.loft([[0.0, r * 0.88, r * 0.88], [h * 0.30, r, r], [h * 0.72, r, r], [h, r * 0.90, r * 0.90]], 12)


## 子上头的字：一个圈、当中几笔，远看就是红的黑的字
static func _face(H: float) -> ArrayMesh:
	var st := Gear._st()
	var y := MAN.y * H + 0.0002 * H
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		Kit.box_into(st, Vector3(0.0034, 0.0004, 0.0009) * H, Transform3D(Basis(Vector3.UP, -a + PI * 0.5), Vector3(cos(a) * 0.0062 * H, y, sin(a) * 0.0062 * H)))
	for z: float in [-0.0022, 0.0004, 0.0028]:
		Kit.box_into(st, Vector3(0.0064, 0.0004, 0.0009) * H, Transform3D(Basis.IDENTITY, Vector3(0, y, z * H)))
	Kit.box_into(st, Vector3(0.0009, 0.0004, 0.0078) * H, Transform3D(Basis.IDENTITY, Vector3(0, y, 0)))
	return st.commit()


## 第几行第几路在盘面上哪儿（红的在 -Z 那头，路从红的左手数）
static func spot(r: float, c: float) -> Vector3:
	return Vector3((4.0 - c) * CELL, 0.0, (r - 4.5) * CELL)


## 第 k 颗吃下来的摆在哪：吃的那边右手（红的在 -X），四颗一溜
static func pile(red: bool, k: int) -> Vector3:
	var s := 1.0 if red else -1.0
	return Vector3(-s * (0.0915 + 0.0178 * float(k / 7 % 2)), 0.0078 * float(k / 14), s * (-0.066 + 0.0178 * float(k % 7)))


static var _start: Array = []
static var _seen := {}

## 三十二颗子开局在哪：[行, 路]，前十六颗红
static func opening() -> Array:
	if _start.is_empty():
		for side in 2:
			for c in 9:
				_start.append([0 if side == 0 else 9, c])
			for c in [1, 7]:
				_start.append([2 if side == 0 else 7, c])
			for c in [0, 2, 4, 6, 8]:
				_start.append([3 if side == 0 else 6, c])
	return _start


static func plies(game: int) -> int:
	return (GAMES[game] as String).get_slice_count(" ")


## 走完 k 步：{at 每颗子在盘上哪儿（被吃了的在边上那堆里）, who 刚走的是第几颗, took 刚吃了第几颗（没吃是 -1）, from 从哪走的, lost 两边各丢了几颗, last 红的、黑的最近吃下来的是第几颗}
static func after(game: int, k: int) -> Dictionary:
	var key := game * 1000 + k
	if _seen.has(key):
		return _seen[key]
	var out: Dictionary
	if k == 0:
		out = {"at": opening().map(func(q: Array) -> Vector3: return spot(q[0], q[1])), "rc": opening().duplicate(true), "who": -1, "took": -1, "from": Vector3.ZERO, "lost": [0, 0], "last": [-1, -1]}
	else:
		var was := after(game, k - 1)
		out = was.duplicate(true)
		var m := (GAMES[game] as String).get_slice(" ", k - 1)
		var a := [int(m[0]), int(m[1])]
		var b := [int(m[2]), int(m[3])]
		out.who = (was.rc as Array).find(a)
		out.took = (was.rc as Array).find(b)
		out.from = was.at[out.who]
		if out.took >= 0:
			var side := 0 if int(out.took) < 16 else 1
			out.rc[out.took] = []
			out.at[out.took] = pile(side == 1, out.lost[side])
			out.lost[side] += 1
			out.last[1 - side] = out.took
		out.rc[out.who] = b
		out.at[out.who] = spot(b[0], b[1])
	if _seen.size() > 400:
		_seen.clear()
	_seen[key] = out
	return out


static func _chess(f: Node3D, n: Node3D, H: float) -> void:
	var s := SLAB
	# 没有现成棋桌的：四条腿的小方桌（台子有现成的就藏起来）
	var legs := _part(n, "legs")
	f._mesh(legs, Kit.box(Vector3(s.x + 0.030, 0.014, s.z + 0.020) * H), f._toon(Color("#A5743F")), Vector3(0, -s.y - 0.007, 0) * H)
	var under := Gear._st()
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			Kit.box_into(under, Vector3(0.017 * H, 1.0, 0.017 * H), Transform3D(Basis.IDENTITY, Vector3(x * (s.x * 0.5 - 0.004) * H, -0.5, z * (s.z * 0.5 - 0.008) * H)))
	var post: MeshInstance3D = f._mesh(n, under.commit(), f._toon(Color("#7D5730")))
	post.name = "post"
	_fuse(f, legs)
	# 棋盘：一块对折的厚木板，线是印上去的，当中一条河
	var top := _part(n, "top")
	f._mesh(top, Kit.box(s * H), f._toon(Color("#C8955C")), Vector3(0, -s.y * 0.5, 0) * H)
	Ware._bare(f._mesh(top, Kit.box(Vector3(CELL * 9.1, 0.0010, CELL * 10.1) * H), f._toon(Color("#EBCF95")), Vector3(0, 0.0002, 0) * H))
	var ink := Gear._st()
	for i in 10:
		Kit.box_into(ink, Vector3(CELL * 8.0, 0.0004, 0.0008) * H, Transform3D(Basis.IDENTITY, Vector3(0, 0.0009, (i - 4.5) * CELL) * H))
	for i in 9:
		for sg: float in [-1.0, 1.0]:
			Kit.box_into(ink, Vector3(0.0008, 0.0004, CELL * 4.0) * H, Transform3D(Basis.IDENTITY, Vector3((i - 4.0) * CELL, 0.0009, sg * CELL * 2.5) * H))
	for sg: float in [-1.0, 1.0]:
		Kit.box_into(ink, Vector3(0.0008, 0.0004, CELL) * H, Transform3D(Basis.IDENTITY, Vector3(sg * 4.0 * CELL, 0.0009, 0) * H))
		for x: float in [-1.0, 1.0]:
			Kit.box_into(ink, Vector3(0.0008, 0.0004, CELL * 2.828) * H, Transform3D(Basis(Vector3.UP, x * PI * 0.25), Vector3(0, 0.0009, sg * 3.5 * CELL) * H))
	Ware._bare(f._mesh(top, ink.commit(), f._toon(Color("#5A4632"))))
	_fuse(f, top)
	# 三十二颗子一笔画完，字红的一笔、黑的一笔
	var at := []
	at.resize(32)
	at.fill(Vector3.ZERO)
	var wood: ShaderMaterial = f._toon(Color("#E3BE7C"))
	Works._many(f, n, "men", _disc(H), wood, at)
	for side in 2:
		var tone: ShaderMaterial = f._toon(Color("#D0342C" if side == 0 else "#2B2A33"))
		tone.next_pass = null
		Ware._quiet_all(Works._many(f, n, "red" if side == 0 else "black", _face(H), tone, at.slice(0, 16)))
	n.set_meta("shown", "")


## 照这一刻的棋摆：job.put 每颗子在盘上哪儿（身高的几分之几），job.tag 变了才重摆
static func _run_chess(n: Node3D, job: Dictionary, H: float) -> void:
	n.transform = Transform3D(Basis(Vector3.UP, float(job.turn)), job.at)
	var own: bool = job.own
	(n.get_node("legs") as Node3D).visible = own
	var post: Node3D = n.get_node("post")
	post.visible = own
	if own:
		post.scale.y = maxf((job.at as Vector3).y - (SLAB.y + 0.014) * H, 0.1)
		post.position.y = -(SLAB.y + 0.014) * H
	if n.get_meta("shown") == job.tag:
		return
	n.set_meta("shown", job.tag)
	var put: Array = job.put
	var men: MultiMesh = (n.get_node("men") as MultiMeshInstance3D).multimesh
	var ink := [(n.get_node("red") as MultiMeshInstance3D).multimesh, (n.get_node("black") as MultiMeshInstance3D).multimesh]
	for i in 32:
		var one := Transform3D(Basis.IDENTITY if i < 16 else Basis(Vector3.UP, PI), (put[i] as Vector3) * H)
		men.set_instance_transform(i, one)
		(ink[i / 16] as MultiMesh).set_instance_transform(i % 16, one)


# ----------------------------------------------------------------------
# 照相机：过片扳手、镜头圈单独能转，脖子上一根带子
# ----------------------------------------------------------------------

static func _slr(f: Node3D, n: Node3D, H: float) -> void:
	var dark: ShaderMaterial = f._toon(Color("#33323B"))
	var chrome: ShaderMaterial = f._toon(Color("#D5DAE0"))
	f._mesh(n, Kit.box(Vector3(0.080, 0.032, 0.024) * H), dark, Vector3(0, -0.006, 0) * H)
	f._mesh(n, Kit.box(Vector3(0.0805, 0.0125, 0.0235) * H), chrome, Vector3(0, 0.0160, 0) * H)
	f._mesh(n, Kit.box(Vector3(0.0800, 0.0050, 0.0235) * H), chrome, Vector3(0, -0.0240, 0) * H)
	f._mesh(n, Kit.loft([[0.022 * H, 0.015 * H, 0.0130 * H], [0.030 * H, 0.0130 * H, 0.0115 * H], [0.0345 * H, 0.0075 * H, 0.0070 * H]], 8), chrome)
	f._mesh(n, Kit.box(Vector3(0.016, 0.012, 0.004) * H), dark, Vector3(0, 0.0255, -0.0125) * H)
	for q: Array in [[0.028, 0.0062, 0.0075], [-0.016, 0.0052, 0.0060], [-0.0275, 0.0030, 0.0095]]:
		f._mesh(n, Kit.tube(PackedVector3Array([Vector3(q[0], 0.022, 0) * H, Vector3(q[0], 0.022 + q[2], 0) * H]), q[1] * H, 10), chrome)
	var glass := Vector3(0, -0.003, 0)
	for q: Array in [[0.011, 0.020, 0.0178, "#8B929C"], [0.020, 0.036, 0.0165, "#33323B"], [0.036, 0.041, 0.0172, "#D5DAE0"]]:
		f._mesh(n, Kit.tube(PackedVector3Array([(glass + Vector3(0, 0, q[0])) * H, (glass + Vector3(0, 0, q[1])) * H]), q[2] * H, 14), f._toon(Color(q[3])))
	f._mesh(n, Kit.tube(PackedVector3Array([(glass + Vector3(0, 0, 0.0405)) * H, (glass + Vector3(0, 0, 0.0416)) * H]), 0.0130 * H, 12), f._toon(Color("#3E63B8")))
	f._mesh(n, Kit.tube(PackedVector3Array([(glass + Vector3(-0.004, 0.004, 0.0414)) * H, (glass + Vector3(-0.004, 0.004, 0.0420)) * H]), 0.0038 * H, 8), f._toon(Color("#BFE3F2")))
	_fuse(f, n)
	var ring := _part(n, "ring", (glass + Vector3(0, 0, 0.028)) * H)
	var teeth := Gear._st()
	for i in 12:
		var a := TAU * i / 12.0
		Kit.box_into(teeth, Vector3(0.0040, 0.0020, 0.0100) * H, Transform3D(Basis(Vector3.BACK, a + PI * 0.5), Vector3(cos(a), sin(a), 0) * 0.0170 * H))
	Ware._bare(f._mesh(ring, teeth.commit(), f._toon(Color("#6E7580"))))
	var lever := _part(n, "lever", Vector3(-0.0275, 0.0265, 0.0) * H)
	f._mesh(lever, Kit.box(Vector3(0.024, 0.0030, 0.0060) * H), chrome, Vector3(-0.010, 0.0018, -0.003) * H)
	f._mesh(lever, Kit.box(Vector3(0.006, 0.0050, 0.0066) * H), dark, Vector3(-0.0215, 0.0018, -0.0040) * H)
	_fuse(f, lever)
	for sg in 2:
		var strap := _part(n, "strap%d" % sg)
		f._mesh(strap, Kit.box(Vector3(0.0070 * H, 0.0014 * H, 1.0)), f._toon(Color("#8A5A3A")), Vector3(0, 0, 0.5))


## 过片扳手扳了几成、对焦的圈转了多少；带子从机身两头拴到脖子上（neck：左右两边搭在哪，人的坐标）
static func wind(n: Node3D, lever: float, ring: float, neck: Array, H: float) -> void:
	for sg in 2:
		var strap: Node3D = n.get_node("strap%d" % sg)
		var lug := Vector3((1.0 if sg == 0 else -1.0) * 0.0405, 0.012, 0.0) * H
		var way := n.transform.affine_inverse() * (neck[sg] as Vector3) - lug
		var far := maxf(way.length(), 0.001)
		strap.transform = Transform3D(Basis.looking_at(-way / far, Vector3(0.03, 0.0, 1.0)).scaled_local(Vector3(1, 1, far)), lug)
	(n.get_node("lever") as Node3D).rotation = Vector3(0, 1.9 * lever, 0)
	(n.get_node("ring") as Node3D).rotation = Vector3(0, 0, ring)


# ----------------------------------------------------------------------
# 暗房：三只盘子、一盏红灯、一根晾照片的绳
# ----------------------------------------------------------------------

static func _part(n: Node3D, name: String, at := Vector3.ZERO) -> Node3D:
	return Ware._part(n, name, at)


static func _dark(f: Node3D, n: Node3D, H: float) -> void:
	var b := DARK
	var base := _part(n, "base")
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			f._mesh(base, Kit.box(Vector3(0.024, b.y - 0.016, 0.024) * H), f._toon(Color("#7D5730")), Vector3(x * (b.x * 0.5 - 0.018), (b.y - 0.016) * 0.5, z * (b.z * 0.5 - 0.018)) * H)
	f._mesh(base, Kit.box(Vector3(b.x, 0.016, b.z) * H), f._toon(Color("#A5743F")), Vector3(0, b.y - 0.008, 0) * H)
	f._mesh(base, Kit.box(Vector3(b.x - 0.050, 0.010, b.z - 0.040) * H), f._toon(Color("#7D5730")), Vector3(0, 0.130, 0) * H)
	# 两根杆挑着绳子，灯挂在正中
	for x: float in [-1.0, 1.0]:
		f._mesh(base, Kit.tube(PackedVector3Array([Vector3(x * (b.x * 0.5 - 0.010), b.y - 0.010, LINE.y) * H, Vector3(x * (b.x * 0.5 - 0.010), LINE.x + 0.012, LINE.y) * H]), 0.0052 * H, 6), f._toon(Color("#7D5730")))
	f._mesh(base, Kit.tube(PackedVector3Array([Vector3(-b.x * 0.5 + 0.010, LINE.x, LINE.y) * H, Vector3(0, LINE.x - 0.008, LINE.y) * H, Vector3(b.x * 0.5 - 0.010, LINE.x, LINE.y) * H]), 0.0014 * H, 4), f._toon(Color("#FFF8E6")))
	Ware.scan(f, base, "jug", Vector3(0.226, 0.135, 0.0), 0.62, Vector3(0, 0.4, 0), H, "play")
	Ware.scan(f, base, "jug", Vector3(0.150, 0.135, 0.018), 0.62, Vector3(0, -0.6, 0), H, "play")
	Ware.scan(f, base, "thermos", Vector3(-0.200, 0.135, 0.0), 0.72, Vector3(0, 0.4, 0), H, "play")
	f._mesh(base, Kit.box(Vector3(0.110, 0.026, 0.085) * H), f._toon(Color("#E0A24A")), Vector3(-0.030, 0.148, 0.0) * H)
	_fuse(f, base)
	# 盘子：显影那只能端起一个角晃
	var tones := ["#D9485F", "#F4EEE1", "#5F7D8A"]
	for i in 3:
		var tray := _part(n, "tray%d" % i, Vector3(TRAYS[i], b.y, -0.024) * H)
		var t := TRAY
		var shell := Gear._st()
		Kit.box_into(shell, Vector3(t.x, 0.0030, t.z) * H, Transform3D(Basis.IDENTITY, Vector3(0, 0.0015, 0) * H))
		for sg: float in [-1.0, 1.0]:
			Kit.box_into(shell, Vector3(0.0040, t.y, t.z) * H, Transform3D(Basis(Vector3.BACK, -sg * 0.20), Vector3(sg * t.x * 0.5, t.y * 0.5, 0) * H))
			Kit.box_into(shell, Vector3(t.x, t.y, 0.0040) * H, Transform3D(Basis(Vector3.RIGHT, sg * 0.20), Vector3(0, t.y * 0.5, sg * t.z * 0.5) * H))
		f._mesh(tray, shell.commit(), f._toon(Color(tones[i])))
		Ware._bare(f._mesh(tray, Kit.box(Vector3(t.x - 0.006, 0.0010, t.z - 0.006) * H), f._toon(Color(["#B98A6A", "#A9C2CC", "#8FA7B8"][i])), Vector3(0, 0.0110, 0) * H))
		_fuse(f, tray)
	_photo(f, n, H, "sheet", Vector3.ZERO, false)
	for i in PEGS.size():
		var peg := _part(n, "peg%d" % i, Vector3(PEGS[i], LINE.x - 0.004, LINE.y - 0.0025) * H)
		_photo(f, peg, H, "pic", Vector3(0, -PAPER.x * 0.5, 0), true)
		f._mesh(peg, Kit.box(Vector3(0.0065, 0.022, 0.0090) * H), f._toon(Color("#D9B06A")), Vector3(0, 0.004, 0) * H)
	# 红灯泡自己亮，不另点一盏灯：手机省着点
	f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0, LINE.x - 0.008, LINE.y) * H, Vector3(0, LINE.x - 0.034, LINE.y) * H]), 0.0045 * H, 6), f._toon(Color("#33323B")))
	var bulb: MeshInstance3D = Ware.scan(f, n, "bulb", Vector3(0, LINE.x - 0.030, LINE.y), 1.05, Vector3(PI, 0, 0), H, "play")
	bulb.material_override = Ware._glow(Color("#FF5A48"))
	var halo := QuadMesh.new()
	halo.size = Vector2(0.24, 0.24) * H
	var m: StandardMaterial3D = Ware._glow(Color(1.0, 0.25, 0.18, 0.38))
	m.albedo_texture = Ware._soft()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	Ware._quiet(f._mesh(n, halo, m, Vector3(0, LINE.x - 0.055, LINE.y) * H))


## 一张照片：白边、当中的画儿，上头盖一层白纸（veil），影子一点一点显出来就是白纸化掉。
## up 是竖着挂的；不然平躺在盘子里，画儿朝上
static func _photo(f: Node3D, n: Node3D, H: float, name: String, at: Vector3, up: bool) -> void:
	var hold := _part(n, name, at * H)
	var q := QuadMesh.new()
	q.size = Vector2(PAPER.x, PAPER.y) * H
	for k in 2:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if k == 0:
			m.albedo_texture = shot(0)
		else:
			m.albedo_color = Color("#F4EEE1")
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var mi: MeshInstance3D = Ware._quiet(f._mesh(hold, q, m, Vector3(0, 0, -0.0006 * k) * H if up else Vector3(0, 0.0006 * k, 0) * H))
		mi.name = "pic" if k == 0 else "veil"
		mi.rotation = Vector3(0, PI, PI * 0.5) if up else Vector3(-PI * 0.5, PI, 0)
		mi.visible = k == 0


## 哪张画儿、显出来几成
static func show_photo(hold: Node3D, which: int, seen: float) -> void:
	var pic: MeshInstance3D = hold.get_node("pic")
	(pic.material_override as StandardMaterial3D).albedo_texture = shot(which)
	pic.visible = seen > 0.02      # 还是白纸：正反都是白的
	var veil: MeshInstance3D = hold.get_node("veil")
	veil.visible = seen < 0.99
	if veil.visible:
		(veil.material_override as StandardMaterial3D).albedo_color.a = 1.0 - seen


static var _shots: Array = []

## 四张黑白小照片，照位置算的：河上的桥、楼和电线杆、一个戴帽子的人、窗台上的猫
static func shot(which: int) -> ImageTexture:
	if _shots.is_empty():
		for k in 4:
			var img := Image.create(78, 60, false, Image.FORMAT_L8)
			for y in 60:
				for x in 78:
					var u := (x + 0.5) / 78.0
					var v := (y + 0.5) / 60.0
					var g := 0.94
					if u > 0.05 and u < 0.95 and v > 0.065 and v < 0.935:
						g = _scene(k, (u - 0.05) / 0.90, (v - 0.065) / 0.87)
						g *= 1.0 - 0.22 * Vector2(u - 0.5, v - 0.5).length()
					img.set_pixel(x, y, Color(g, g, g))
			img.generate_mipmaps()
			_shots.append(ImageTexture.create_from_image(img))
	return _shots[posmod(which, 4)]


static func _scene(k: int, u: float, v: float) -> float:
	match k:
		0:
			var g := lerpf(0.86, 0.62, v / 0.55) if v < 0.55 else lerpf(0.42, 0.24, (v - 0.55) / 0.45) + 0.10 * maxf(0.0, sin(v * 95.0 + 3.0 * sin(u * 14.0)))
			var arch := absf(v - (0.50 - 0.16 * sin(u * PI)))
			if arch < 0.022 or (v > 0.50 - 0.16 * sin(u * PI) and v < 0.55 and fmod(u * 9.0, 1.0) < 0.14):
				g = 0.12
			if Vector2((u - 0.76) * 1.3, v - 0.20).length() < 0.075:
				g = 0.98
			return g
		1:
			var g := lerpf(0.90, 0.70, v)
			for q: Array in [[0.04, 0.30, 0.34, 0.30], [0.36, 0.62, 0.20, 0.42], [0.66, 0.97, 0.42, 0.24]]:
				if u > q[0] and u < q[1] and v > q[2]:
					g = q[3]
					if fmod((u - q[0]) * 13.0, 1.0) > 0.45 and fmod((v - q[2]) * 9.0, 1.0) > 0.50:
						g = 0.88 if int(u * 13.0) * 7 % 3 != int(v * 9.0) % 3 else 0.18
			if absf(u - 0.33) < 0.010 or absf(v - 0.13 - 0.05 * sin(u * PI)) < 0.007:
				g = 0.10
			return g
		2:
			var g := lerpf(0.78, 0.55, absf(u - 0.5) * 1.6)
			var head := Vector2((u - 0.5) * 1.30, v - 0.42).length()
			if head < 0.165:
				g = 0.86 - 0.35 * smoothstep(0.02, 0.14, u - 0.52)
			if Vector2((u - 0.5) * 0.62, (v - 0.29) * 2.4).length() < 0.17 or Vector2((u - 0.5) * 1.35, v - 0.22).length() < 0.135:
				g = 0.20
			if v > 0.62 and absf(u - 0.5) < 0.16 + 0.55 * (v - 0.62):
				g = 0.32 if fmod(u * 22.0, 1.0) > 0.3 else 0.46
			return g
		_:
			var g := 0.88 if absf(fmod(u * 2.0, 1.0) - 0.5) < 0.42 and absf(fmod(v * 1.35, 1.0) - 0.5) < 0.44 else 0.40
			if v > 0.80:
				g = 0.52
			var cat := Vector2((u - 0.40) * 1.0, (v - 0.68) * 1.25).length() < 0.17 or Vector2((u - 0.55) * 1.2, v - 0.47).length() < 0.105
			for sx: float in [0.50, 0.60]:
				cat = cat or (v > 0.31 and v < 0.44 and absf(u - sx) < (v - 0.31) * 0.42)
			cat = cat or absf(Vector2((u - 0.22) * 1.0, v - 0.66).length() - 0.11) < 0.022 and u < 0.24
			return 0.10 if cat else g


## job：rock 显影盘晃了多少（弧度），in_tray 纸在哪只盘子里（-1 不在盘子里），slide 纸漂了多少，which 哪张，seen 显出几成，pegs 绳上每个夹子夹着哪张（-1 空着）
static func _run_dark(n: Node3D, job: Dictionary, H: float) -> void:
	n.position = Vector3(0.0, 0.0, float(job.at))
	for i in 3:
		(n.get_node("tray%d" % i) as Node3D).rotation = Vector3(0.0, 0.0, float(job.rock) if i == int(job.busy) else 0.0)
	var sheet: Node3D = n.get_node("sheet")
	var k: int = job.in_tray
	sheet.visible = k >= 0
	if k >= 0:
		sheet.transform = (n.get_node("tray%d" % k) as Node3D).transform * Transform3D(Basis(Vector3.UP, float(job.slide) * 6.0), Vector3(float(job.slide), 0.0122, 0.0) * H)
		show_photo(sheet, job.which, job.seen)
	for i in PEGS.size():
		var pic: Node3D = (n.get_node("peg%d" % i) as Node3D).get_node("pic")
		var one: int = job.pegs[i]
		pic.visible = one >= 0
		if one >= 0:
			show_photo(pic, one, 1.0)
			pic.rotation.x = 0.05 * sin(float(job.t) * 1.3 + i)


# ----------------------------------------------------------------------

# ----------------------------------------------------------------------
# 跳舞毯：九宫格，左右蓝、前后粉，白箭头朝外；踩着的格子亮
# ----------------------------------------------------------------------

const ARROWS := ["l", "r", "u", "d"]

static func _side(i: int) -> Vector3:
	return [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][i]


static func _pad(f: Node3D, n: Node3D, H: float) -> void:
	var cell := PANEL * 0.92
	Ware._bare(f._mesh(n, Kit.box(Vector3(PANEL * 3.16, 0.005, PANEL * 3.16) * H), f._toon(Color("#33323B")), Vector3(0, 0.0025, 0) * H))      # 描边会把薄薄一层格子盖黑
	for i in 4:
		Ware._bare(f._mesh(n, Kit.box(Vector3(cell, 0.0012, cell) * H), f._toon(Color("#7FB7D6") if i < 2 else Color("#E58AA6")), _side(i) * PANEL * H + Vector3(0, 0.0054, 0) * H))
		var out := _side(i)
		var wide := Vector3(out.z, 0, -out.x)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		for tri: Array in [[[0.36, 0.0], [-0.02, -0.34], [-0.02, 0.34]], [[-0.02, 0.13], [-0.02, -0.13], [-0.34, 0.13]], [[-0.02, -0.13], [-0.34, -0.13], [-0.34, 0.13]]]:
			for v: Array in tri:
				st.add_vertex((out * float(v[0]) + wide * float(v[1])) * cell * H)
		var arrow: MeshInstance3D = Ware._bare(f._mesh(n, st.commit(), f._toon(Color("#F6F1E6")), out * PANEL * H + Vector3(0, 0.0072, 0) * H))
		Ware._quiet_all(arrow)
	_fuse(f, n)
	var glow := Ware._glow(Color(1.0, 0.95, 0.70, 0.75))
	glow.vertex_color_use_as_albedo = false
	var mi := Works._many(f, n, "glow", Kit.box(Vector3(cell, 0.0008, cell) * H), glow, [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
	Ware._quiet_all(mi)


static func _run_pad(n: Node3D, job: Dictionary, H: float) -> void:
	var mm: MultiMesh = (n.get_node("glow") as MultiMeshInstance3D).multimesh
	var k := 0
	for i in 4:
		var on := float((job.lit as Dictionary).get(ARROWS[i], 0.0))
		if on > 0.02:
			mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(0.55 + 0.45 * on, 1.0, 0.55 + 0.45 * on)), _side(i) * PANEL * H + Vector3(0, 0.0064, 0) * H))
			k += 1
	mm.visible_instance_count = k


static func run(n: Node3D, job: Dictionary, H: float) -> void:
	if job.kind == "own_chess":
		_run_chess(n, job, H)
	elif job.kind == "own_pad":
		_run_pad(n, job, H)
	else:
		_run_dark(n, job, H)
