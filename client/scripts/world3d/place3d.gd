extends "res://scripts/world3d/set3d.gd"
## 12-22 起新画的图共用的底子（各档的家 yard3d / villa3d…，公共场景 fair3d…）：在 set3d 上添一套不用登记材质的画法。
##   c / m   素料：颜色直接写在顶点色里，一张图所有没花纹的东西并成一批，用不着给每样东西起一个材质名。
##   prism   一个平面形状拉出厚度（琴盖、拱窗、车身、屋顶侧面）；lathe 一圈圈转出来的（花瓶、灯罩、柱子、喷泉）；
##   drape   带褶的布（窗帘、门帘、帐子）；cloth_on_line 晾在绳上会摆的；puff 冒的热气和烟。
## 灯：一件东西最多吃八盏，tick 只开离镜头最近的八盏。

const MAX_LAMPS := 8
const SOFT := ["flat", "glow", "ember", "neon_a", "neon_b"]  ## 薄片和自己发光的：不描边、不投影

var _t := 0.0
var _sways: Array = []     ## [Node3D, 相位, 幅度]：绳上晾的、挂的灯笼、幌子
var _spins: Array = []     ## [Node3D, 轴, 每秒转多少弧度]
var _season_nodes: Array = []  ## [Node3D, 哪几季有]
var _night_nodes: Array = []   ## 天黑了才亮的（灯串、投在地上的光）：Node3D
var _items: Array = []         ## [Node3D, "qing" / "mei", 物件 id]：家里有这样东西才摆（content/home.yaml）
var _items_key := ""


func _base_mats() -> void:
	extra_mats["c"] = [0, "#ffffff", "#000000", Vector2.ONE, 0.85, 0.0, 0.0, 0.0, 0.0]
	extra_mats["flat"] = [0, "#ffffff", "#000000", Vector2.ONE, 0.85, 0.0, 0.0, 0.0, 0.0]   # 同 c，贴墙的薄片：不描边、不投影
	extra_mats["glow"] = [0, "#ffffff", "#000000", Vector2.ONE, 0.4, 0.0, 0.0, 0.0, 0.0]
	extra_glow["glow"] = [1.0, "#ffd08a"]
	extra_mats["ember"] = extra_mats["glow"]   # 灯笼、霓虹：夜里亮自己的红，不发白
	extra_glow["ember"] = [0.9, "#e0301c"]
	extra_mats["neon_a"] = extra_mats["glow"]   # 霓虹管：青、梅两种
	extra_glow["neon_a"] = [1.2, "#38d6b4"]
	extra_mats["neon_b"] = extra_mats["glow"]
	extra_glow["neon_b"] = [1.2, "#ff4f86"]


func part(nm: String, shadows := true, at := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	n.position = at
	add_child(n)
	_commit(n, shadows)
	for c in n.get_children():
		if str(c.name) in SOFT:
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## 同 part，挂到 root 底下（两家的屋子：梅家那份整个翻过来）
func part_in(root: Node3D, nm: String) -> void:
	var n := part(nm)
	remove_child(n)
	root.add_child(n)


## 贴墙的薄片、细得描不出边的：不描边
func _hull_ok(key: String, z_front: float, size: Vector3) -> bool:
	return key not in SOFT and super._hull_ok(key, z_front, size)


# ---------------------------------------------------------------- 素料

func b(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, col: Color) -> void:
	bx("c", x0, x1, y0, y1, z0, z1, col)


func f(x0: float, x1: float, y0: float, y1: float, z: float, col: Color) -> void:
	bx("flat", x0, x1, y0, y1, z, z + 0.006, col)


func r(c: Vector3, size: Vector3, yaw: float, pitch: float, roll: float, col: Color, key := "c") -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll), c)
	Kit.box_into(_tool(key), size, xf, col)
	_hull_box(key, size, xf)


func rod(pts: Array, rad: float, col: Color, seg := 6) -> void:
	var p := PackedVector3Array(pts)
	Kit.tube_into(_tool("c"), p, rad, seg, -1.0, col)
	if rad > 0.011 and _hull_ok("c", p[0].z + rad, Vector3(rad * 2.0, 0.5, rad * 2.0)):
		Kit.tube_into(_hull_tool(), p, rad + HULL_W * 0.8, seg)


## 霓虹管：key = neon_a（青）/ neon_b（梅）/ glow（暖黄）
func neon(pts: Array, key: String, col: Color, rad := 0.022) -> void:
	Kit.tube_into(_tool(key), PackedVector3Array(pts), rad, 6, -1.0, col)


func pole(base: Vector3, rad: float, h: float, col: Color, r1 := -1.0, seg := 10) -> void:
	cyl("c", base, rad, rad if r1 < 0.0 else r1, h, seg, col)


## 四条腿
func legs(x0: float, x1: float, z0: float, z1: float, h: float, t: float, col: Color) -> void:
	for x in [x0 + t, x1 - t]:
		for z in [z0 + t, z1 - t]:
			b(x - t, x + t, 0.0, h, z - t, z + t, col)


func ell(c: Vector3, rr: Vector3, col: Color, seg := 12, rings := 8, key := "c") -> void:
	_ell_into(_tool(key), c, rr, col, seg, rings)
	if _hull_ok(key, c.z + rr.z, rr * 2.0):
		_ell_into(_hull_tool(), c, rr + Vector3.ONE * HULL_W, col, seg, rings)


func _ell_into(st: SurfaceTool, c: Vector3, rr: Vector3, col: Color, seg: int, rings: int) -> void:
	for j in rings:
		var t0 := PI * float(j) / float(rings)
		var t1 := PI * float(j + 1) / float(rings)
		for i in seg:
			var p0 := TAU * float(i) / float(seg)
			var p1 := TAU * float(i + 1) / float(seg)
			var q := [Vector3(sin(t0) * cos(p0), cos(t0), sin(t0) * sin(p0)), Vector3(sin(t0) * cos(p1), cos(t0), sin(t0) * sin(p1)),
				Vector3(sin(t1) * cos(p1), cos(t1), sin(t1) * sin(p1)), Vector3(sin(t1) * cos(p0), cos(t1), sin(t1) * sin(p0))]
			for idx in [0, 2, 1, 0, 3, 2]:
				var u: Vector3 = q[idx]
				st.set_color(col)
				st.set_normal(Vector3(u.x / rr.x, u.y / rr.y, u.z / rr.z).normalized())
				st.set_uv(Vector2.ZERO)
				st.add_vertex(c + u * rr)


## 一个平面形状（XY，点按一圈给，顺逆都行）往 Z 拉出厚度 z0..z1，再按 xf 摆
func prism(poly: Array, z0: float, z1: float, col: Color, xf := Transform3D.IDENTITY, key := "c") -> void:
	var p := PackedVector2Array(poly)
	if Geometry2D.is_polygon_clockwise(p):
		p.reverse()
	_prism_into(_tool(key), p, z0, z1, col, xf)
	if _hull_ok(key, (xf * Vector3(0, 0, maxf(z0, z1))).z, Vector3(0.5, 0.5, 0.2)):
		var big := Geometry2D.offset_polygon(p, HULL_W)
		if not big.is_empty():
			var q: PackedVector2Array = big[0]
			if Geometry2D.is_polygon_clockwise(q):
				q.reverse()
			_prism_into(_hull_tool(), q, minf(z0, z1) - HULL_W, maxf(z0, z1) + HULL_W, Color.WHITE, xf)


func _prism_into(st: SurfaceTool, p: PackedVector2Array, z0: float, z1: float, col: Color, xf: Transform3D) -> void:
	var zf := maxf(z0, z1)
	var zb := minf(z0, z1)
	var tri := Geometry2D.triangulate_polygon(p)
	st.set_uv(Vector2.ZERO)
	for i in range(0, tri.size(), 3):
		var a := p[tri[i]]
		var c := p[tri[i + 1]]
		var d := p[tri[i + 2]]
		if (c - a).cross(d - a) > 0.0:
			var t := c
			c = d
			d = t
		for q: Vector2 in [a, c, d]:
			st.set_color(col)
			st.set_normal(xf.basis * Vector3.BACK)
			st.add_vertex(xf * Vector3(q.x, q.y, zf))
		for q: Vector2 in [a, d, c]:
			st.set_color(col)
			st.set_normal(xf.basis * Vector3.FORWARD)
			st.add_vertex(xf * Vector3(q.x, q.y, zb))
	for i in p.size():
		var a := p[i]
		var c := p[(i + 1) % p.size()]
		var e := c - a
		var n := xf.basis * Vector3(e.y, -e.x, 0).normalized()
		var v := [Vector3(a.x, a.y, zf), Vector3(a.x, a.y, zb), Vector3(c.x, c.y, zb), Vector3(c.x, c.y, zf)]
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_color(col)
			st.set_normal(n)
			st.add_vertex(xf * (v[k] as Vector3))


## 转出来的：prof = [[半径, 高], …] 从下往上
func lathe(base: Vector3, prof: Array, col: Color, seg := 14, key := "c") -> void:
	_lathe_into(_tool(key), base, prof, col, seg, 0.0)
	if _hull_ok(key, base.z, Vector3(0.3, 0.3, 0.3)):
		_lathe_into(_hull_tool(), base, prof, col, seg, HULL_W)


func _lathe_into(st: SurfaceTool, base: Vector3, prof: Array, col: Color, seg: int, grow: float) -> void:
	st.set_uv(Vector2.ZERO)
	for k in prof.size() - 1:
		var r0 := float(prof[k][0]) + grow
		var r1 := float(prof[k + 1][0]) + grow
		var y0 := float(prof[k][1])
		var y1 := float(prof[k + 1][1])
		var slope := Vector2(y1 - y0, r0 - r1).normalized()
		for i in seg:
			var a0 := TAU * float(i) / float(seg)
			var a1 := TAU * float(i + 1) / float(seg)
			var d0 := Vector3(sin(a0), 0, cos(a0))
			var d1 := Vector3(sin(a1), 0, cos(a1))
			var n0 := (d0 * slope.x + Vector3.UP * slope.y).normalized()
			var n1 := (d1 * slope.x + Vector3.UP * slope.y).normalized()
			var v := [[base + d0 * r0 + Vector3.UP * y0, n0], [base + d1 * r0 + Vector3.UP * y0, n1], [base + d1 * r1 + Vector3.UP * y1, n1], [base + d0 * r1 + Vector3.UP * y1, n0]]
			for q in [0, 2, 1, 0, 3, 2]:
				st.set_color(col)
				st.set_normal(v[q][1])
				st.add_vertex(v[q][0])


## 放样：一串椭圆首尾连起来（牲口的身子、脖子、腿）。rings = [[圆心, 半轴一, 半轴二], …]，都写在自己的坐标里，再按 xf 摆
func loft(rings: Array, col: Color, xf := Transform3D.IDENTITY, seg := 10, key := "c") -> void:
	_loft_into(_tool(key), rings, col, xf, seg, 0.0)
	var c: Vector3 = xf * (rings[0][0] as Vector3)
	if _hull_ok(key, c.z, Vector3(0.4, 0.4, 0.4)):
		_loft_into(_hull_tool(), rings, col, xf, seg, HULL_W)


func _loft_into(st: SurfaceTool, rings: Array, col: Color, xf: Transform3D, seg: int, grow: float) -> void:
	st.set_uv(Vector2.ZERO)
	var pts: Array = []
	for g: Array in rings:
		var u: Vector3 = g[1]
		var v: Vector3 = g[2]
		var row: Array = []
		for i in seg:
			var a := TAU * i / seg
			var out := (u.normalized() * cos(a) / maxf(u.length(), 0.001) + v.normalized() * sin(a) / maxf(v.length(), 0.001)).normalized()
			row.append([xf * ((g[0] as Vector3) + u * cos(a) + v * sin(a) + out * grow), (xf.basis * out).normalized()])
		pts.append(row)
	var put := func(a: Array, b2: Array, c: Array) -> void:
		var face: Vector3 = ((b2[0] as Vector3) - a[0]).cross((c[0] as Vector3) - a[0])
		var order := [a, b2, c] if face.dot((a[1] as Vector3) + b2[1] + c[1]) < 0.0 else [a, c, b2]
		for q: Array in order:
			st.set_color(col)
			st.set_normal(q[1])
			st.add_vertex(q[0])
	for k in pts.size() - 1:
		for i in seg:
			var n := (i + 1) % seg
			put.call(pts[k][i], pts[k][n], pts[k + 1][n])
			put.call(pts[k][i], pts[k + 1][n], pts[k + 1][i])
	for e: Array in [[0, 1], [pts.size() - 1, pts.size() - 2]]:   # 两头封上
		var c: Vector3 = xf * (rings[e[0]][0] as Vector3)
		var out: Vector3 = (c - xf * (rings[e[1]][0] as Vector3)).normalized()
		for i in seg:
			put.call([c, out], [pts[e[0]][i][0], out], [pts[e[0]][(i + 1) % seg][0], out])


## 圆弧上的点（拱门、拱窗的上半截）：从右到左
static func arc(cx: float, cy: float, rx: float, ry: float, n := 10, a0 := 0.0, a1 := PI) -> Array:
	var out: Array = []
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / float(n))
		out.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
	return out


## 拱窗、拱门的外形：底 y0，直边到 y1，上头半圆
static func arch(cx: float, w: float, y0: float, y1: float, rise := -1.0) -> Array:
	var out: Array = [Vector2(cx - w / 2.0, y0), Vector2(cx + w / 2.0, y0)]
	out.append_array(arc(cx, y1, w / 2.0, w / 2.0 if rise < 0.0 else rise))
	return out


## 带褶的布：x0..x1 宽、y0..y1 高。pinch：腰上束起来，束到剩几成；to：往哪边收（-1 左、0 中间、1 右）
func drape(x0: float, x1: float, y0: float, y1: float, z: float, col: Color, folds := 7, pinch := 1.0, to := 0.0, depth := 0.05) -> void:
	var st := _tool("c")
	var cols := folds * 4
	var rows := 1 if pinch >= 0.999 else 8
	var pt := func(u: float, v: float) -> Vector3:
		var k := 1.0
		if rows > 1:
			# 上头是满的，束腰在下三分之一，底下又散开一点
			k = lerpf(1.0, pinch, smoothstep(1.0, 0.36, v)) if v > 0.36 else lerpf(pinch, lerpf(pinch, 1.0, 0.45), (0.36 - v) / 0.36)
		var c := (x0 + x1) * 0.5 + to * (x1 - x0) * 0.5
		var x := c + (lerpf(x0, x1, u) - c) * k
		return Vector3(x, lerpf(y0, y1, v), z + sin(u * float(folds) * TAU) * depth)
	st.set_uv(Vector2.ZERO)
	for j in rows:
		for i in cols:
			var u0 := float(i) / cols
			var u1 := float(i + 1) / cols
			var v0 := float(j) / rows
			var v1 := float(j + 1) / rows
			var a: Vector3 = pt.call(u0, v0)
			var bb: Vector3 = pt.call(u1, v0)
			var c: Vector3 = pt.call(u1, v1)
			var d: Vector3 = pt.call(u0, v1)
			var n := (bb - a).cross(d - a).normalized()
			var shade := 1.0 if cos((u0 + u1) * 0.5 * float(folds) * TAU) < 0.2 else 0.78
			var cc := Color(col.r * shade, col.g * shade, col.b * shade)
			for v in [a, c, bb, a, d, c]:
				st.set_color(cc)
				st.set_normal(n)
				st.add_vertex(v)


# ---------------------------------------------------------------- 会动的

## 单独一个节点，里头用这一批的画法搭（先 _begin 再搭，最后 hang）
func hang(at: Vector3, phase: float, amp: float, parent: Node3D = null) -> Node3D:
	var n := Node3D.new()
	n.position = at
	(self if parent == null else parent).add_child(n)
	_commit(n, true)
	_sways.append([n, phase, amp])
	return n


## 搭一批东西搭到一半，插进去搭一件单独的（会动的），搭完接着原来那批
func nested(f_build: Callable) -> void:
	var keep := [_st, _hull, _prop_st, _prop_line, _prop_lump, _prop_box]
	_begin()
	f_build.call()
	_st = keep[0]
	_hull = keep[1]
	_prop_st = keep[2]
	_prop_line = keep[3]
	_prop_lump = keep[4]
	_prop_box = keep[5]


## 绳上晾的一件：kind = shirt / pants / sheet / towel / sock。坐标以夹子那点为 0
func laundry(at: Vector3, kind: String, col: Color, col2 := Color("#f0e8d6")) -> void:
	_begin()
	match kind:
		"shirt":
			prism([Vector2(-0.24, 0), Vector2(-0.46, -0.3), Vector2(-0.34, -0.38), Vector2(-0.22, -0.24), Vector2(-0.23, -0.68), Vector2(0.23, -0.68), Vector2(0.22, -0.24), Vector2(0.34, -0.38), Vector2(0.46, -0.3), Vector2(0.24, 0), Vector2(0.08, -0.05), Vector2(-0.08, -0.05)], -0.012, 0.012, col)
			f(-0.01, 0.01, -0.66, -0.06, 0.012, col.darkened(0.3))
			f(0.06, 0.16, -0.32, -0.22, 0.012, col.darkened(0.12))
		"pants":
			prism([Vector2(-0.2, 0), Vector2(-0.24, -0.86), Vector2(-0.05, -0.86), Vector2(0, -0.3), Vector2(0.05, -0.86), Vector2(0.24, -0.86), Vector2(0.2, 0)], -0.012, 0.012, col)
			b(-0.1, 0.02, -0.52, -0.4, 0.0, 0.016, col2)
		"sheet":
			b(-0.75, 0.75, -1.15, 0.0, -0.008, 0.008, col)
			for i in 5:
				f(-0.7 + i * 0.3, -0.6 + i * 0.3, -1.14, 0.0, 0.009, col2)
		"towel":
			b(-0.17, 0.17, -0.56, 0.0, -0.008, 0.008, col)
			f(-0.17, 0.17, -0.5, -0.44, 0.009, col2)
			f(-0.17, 0.17, -0.12, -0.06, 0.009, col2)
		_:
			prism([Vector2(-0.05, 0), Vector2(-0.05, -0.2), Vector2(-0.16, -0.27), Vector2(-0.13, -0.33), Vector2(0.04, -0.28), Vector2(0.05, 0)], -0.01, 0.01, col)
	for x in ([-0.6, 0.6] if kind == "sheet" else [-0.12, 0.12]):
		f(x - 0.012, x + 0.012, -0.05, 0.03, 0.013, Color("#b08655"))
	hang(at, _rng.randf() * TAU, 0.07)


## 冒气：从 at 往上升 rise 米，size 是一团多大
func puff(at: Vector3, _n: int, rise: float, size: float, col := Color(0.97, 0.95, 0.92), dense := 0.34, period := 3.0) -> void:
	vapor(at, maxf(size * 4.5, rise * 0.5), rise * 1.3, col, minf(dense * 2.2, 0.95), rise / period)


## 家里有这样东西才摆：先 _begin、搭好，再 item("tv", "qing", 家那个节点)
func item(id: String, role: String, home: Node3D) -> void:
	var n := Node3D.new()
	n.name = "item_" + id
	n.visible = false
	home.add_child(n)
	_commit(n, true)
	_items.append([n, role, id])


func _sync_items() -> void:
	if _items.is_empty() or stage == null or not ("world" in stage) or stage.world == null:
		return
	var hm: Variant = stage.world.get("home")
	if hm == null:
		return
	var have: Dictionary = hm.items
	var key := str(have)
	if key == _items_key:
		return
	_items_key = key
	for it in _items:
		var mine: Variant = have.get(it[1], [])
		var on := false
		if mine is Array:
			for x in mine:
				on = on or str(x) == it[2] or (x is Dictionary and str((x as Dictionary).get("id", "")) == it[2])
		(it[0] as Node3D).visible = on


func set_season(season: String) -> void:
	super.set_season(season)
	for s in _season_nodes:
		(s[0] as Node3D).visible = season in (s[1] as Array)


func tick(delta: float, cam_x: float) -> void:
	super.tick(delta, cam_x)
	_t += delta
	var near: Array = []
	for l in lamps:
		if float(l[1]) > 0.0:
			near.append(l)
	if near.size() > MAX_LAMPS:
		near.sort_custom(func(p: Array, q: Array) -> bool:
			return absf((p[0] as Node3D).position.x - cam_x) < absf((q[0] as Node3D).position.x - cam_x))
		for i in range(MAX_LAMPS, near.size()):
			near[i][1] = 0.0
	for s in _sways:
		var n: Node3D = s[0]
		var ph: float = s[1]
		n.rotation.x = sin(_t * 1.25 + ph) * float(s[2]) + sin(_t * 2.3 + ph * 0.6) * float(s[2]) * 0.25
		n.rotation.z = sin(_t * 0.82 + ph) * float(s[2]) * 0.45
	for s in _spins:
		(s[0] as Node3D).rotate_object_local(s[1], float(s[2]) * delta)
	var on := 0.0
	if stage != null:
		on = float(stage.get("_lamp_on"))
	for n in _night_nodes:
		(n as Node3D).visible = on > 0.3
	_sync_items()


# ======================================================================
# 小零件：几张图都用得上
# ======================================================================

const WOOD := Color("#6b4a33")
const WOOD_L := Color("#a8845a")
const WOOD_D := Color("#3e2a20")
const IRON := Color("#34363c")
const TIN := Color("#c3c7ca")
const PAPER_C := Color("#efe6d2")
const RED := Color("#b23a34")
const JADE := Color("#5d8f7e")
const BRASS := Color("#c79a48")


## 搪瓷盆、碗
func bowl(at: Vector3, rad: float, h: float, col: Color, inner := Color("#f2ede0")) -> void:
	lathe(at, [[rad * 0.55, 0.0], [rad * 0.8, h * 0.45], [rad, h], [rad * 1.06, h], [rad * 0.96, h * 0.96], [rad * 0.6, h * 0.35], [0.0, h * 0.3]], col, 14)
	cyl("flat", at + Vector3(0, h * 0.8, 0), rad * 0.86, rad * 0.86, 0.004, 14, inner)


## 暖壶
func thermos(at: Vector3, col: Color) -> void:
	lathe(at, [[0.075, 0.0], [0.085, 0.02], [0.085, 0.26], [0.05, 0.33], [0.042, 0.36]], col, 12)
	lathe(at + Vector3(0, 0.36, 0), [[0.045, 0.0], [0.045, 0.05], [0.0, 0.06]], TIN, 10)
	rod([at + Vector3(0.08, 0.28, 0), at + Vector3(0.15, 0.24, 0), at + Vector3(0.15, 0.1, 0), at + Vector3(0.085, 0.07, 0)], 0.009, TIN, 5)


## 板凳：一条长凳面、四条撇出去的腿
func bench(x0: float, x1: float, z: float, h: float, col: Color, w := 0.13) -> void:
	b(x0, x1, h - 0.04, h, z - w, z + w, col)
	for x in [x0 + 0.1, x1 - 0.1]:
		for s in [-1.0, 1.0]:
			rod([Vector3(x, h - 0.04, z + s * w * 0.5), Vector3(x + (0.05 if x > (x0 + x1) * 0.5 else -0.05), 0.0, z + s * (w + 0.05))], 0.02, col.darkened(0.2), 5)


func stool(at: Vector3, h: float, rad: float, col: Color) -> void:
	cyl("c", at + Vector3(0, h - 0.035, 0), rad, rad, 0.035, 12, col)
	for i in 4:
		var a := TAU * i / 4.0 + 0.6
		rod([at + Vector3(cos(a) * rad * 0.6, h - 0.035, sin(a) * rad * 0.6), at + Vector3(cos(a) * rad * 0.95, 0.0, sin(a) * rad * 0.95)], 0.014, col.darkened(0.25), 5)


## 蜂窝煤：一摞，cols 列 rows 层，圆脸朝镜头
func briquettes(x: float, z: float, cols: int, rows: int, y := 0.0) -> void:
	for i in cols:
		for j in rows:
			var c := Color("#2c2a2e") if (i * 7 + j * 3) % 4 > 0 else Color("#3a3638")
			cyl("c", Vector3(x + i * 0.17, y + j * 0.12, z), 0.078, 0.078, 0.11, 10, c)
			for k in 3:
				f(x + i * 0.17 - 0.045 + k * 0.035, x + i * 0.17 - 0.025 + k * 0.035, y + j * 0.12 + 0.04, y + j * 0.12 + 0.06, z + 0.076, Color("#151318"))


## 蜂窝煤炉子，烟筒往上拐进墙
func stove(at: Vector3, pipe_to: Vector3) -> void:
	lathe(at, [[0.2, 0.0], [0.22, 0.03], [0.22, 0.46], [0.25, 0.48], [0.25, 0.53], [0.0, 0.53]], Color("#4a4440"), 14)
	f(at.x - 0.08, at.x + 0.08, 0.08, 0.17, at.z + 0.215, Color("#1c1719"))
	f(at.x - 0.06, at.x + 0.06, 0.09, 0.13, at.z + 0.222, Color("#e8662e"))
	rod([at + Vector3(0.0, 0.42, -0.2), at + Vector3(0.0, 0.42, -0.36), Vector3(at.x, pipe_to.y - 0.15, at.z - 0.36), Vector3(at.x, pipe_to.y, at.z - 0.36), pipe_to], 0.055, Color("#8c8a86"), 8)
	# 坐着一把铝壶
	lathe(at + Vector3(0, 0.53, 0), [[0.13, 0.0], [0.155, 0.05], [0.14, 0.15], [0.06, 0.2], [0.02, 0.22], [0.02, 0.24], [0.0, 0.24]], TIN, 12)
	rod([at + Vector3(0.13, 0.61, 0), at + Vector3(0.22, 0.68, 0), at + Vector3(0.24, 0.73, 0)], 0.018, TIN, 6)
	rod([at + Vector3(-0.11, 0.68, 0), at + Vector3(-0.09, 0.84, 0), at + Vector3(0.09, 0.84, 0), at + Vector3(0.11, 0.68, 0)], 0.01, WOOD_D, 5)


## 摞着的书
func book_pile(at: Vector3, cols: Array, w := 0.24, d := 0.17) -> void:
	var y := at.y
	for i in cols.size():
		var h := 0.03 + 0.012 * float((i * 5) % 3)
		r(Vector3(at.x, y + h / 2.0, at.z), Vector3(w - 0.02 * (i % 3), h, d), 0.14 * sin(i * 2.3), 0.0, 0.0, Color(cols[i]))
		y += h


## 一排竖着的书：x0..x1 摆满，坐在 y 上
func book_row(x0: float, x1: float, y: float, z: float, h: float, cols: Array, d := 0.16) -> void:
	var x := x0
	var i := 0
	if z < -2.4:
		# 靠后墙的书架：一本一本各画各的颜色，远看是一墙的麻点。五六本并成一段，一段一个颜色，都往木头色里收（各是各的艳色就成了彩格子），隔几段空一小截
		while x < x1 - 0.03:
			var run := 0.16 + 0.05 * float((i * 5 + int(x0 * 3.0)) % 4)
			var tall := h * (0.84 + 0.12 * float((i * 3 + 1) % 3) / 2.0)
			bx("flat", x, minf(x + run, x1), y, y + tall, z, z + d, Color(cols[(i * 3 + int(x0 * 7.0) + int(y * 4.0)) % cols.size()]).lerp(Color("#7d5a46"), 0.62))
			x += run + (0.09 if i % 4 == 3 else 0.006)
			i += 1
		return
	while x < x1 - 0.03:
		var w := 0.03 + 0.022 * float((i * 7 + 3) % 4) / 3.0
		var hh := h * (0.78 + 0.22 * float((i * 5 + 1) % 6) / 5.0)
		bx("flat", x, minf(x + w, x1), y, y + hh, z, z + d, Color(cols[(i * 3 + int(x0 * 7.0)) % cols.size()]))
		x += w + 0.004
		i += 1


## 相框 / 画：外框、衬纸、里头几块颜色（一张风景）
func picture(x: float, y: float, w: float, h: float, z: float, frame: Color, cols: Array) -> void:
	b(x - w / 2.0, x + w / 2.0, y - h / 2.0, y + h / 2.0, z, z + 0.03, frame)
	var t := minf(w, h) * 0.1
	f(x - w / 2.0 + t, x + w / 2.0 - t, y - h / 2.0 + t, y + h / 2.0 - t, z + 0.03, Color(cols[0]))
	for i in range(1, cols.size()):
		var top := lerpf(h / 2.0 - t, -h / 2.0 + t, float(i) / float(cols.size()))
		f(x - w / 2.0 + t, x + w / 2.0 - t, y - h / 2.0 + t, y + top, z + 0.032 + i * 0.002, Color(cols[i]))


## 挂着的光灯泡 / 带罩的灯：从 top 垂到 y
func bulb(x: float, y: float, top: float, z: float, shade := Color.TRANSPARENT) -> void:
	rod([Vector3(x, top, z), Vector3(x, y + 0.1, z)], 0.008, IRON, 4)
	if shade.a > 0.0:
		lathe(Vector3(x, y, z), [[0.24, 0.0], [0.1, 0.1], [0.03, 0.14]], shade, 14)
	ell(Vector3(x, y - 0.02, z), Vector3(0.05, 0.065, 0.05), Color("#ffe9b8"), 10, 6, "glow")


## 灯笼，会摆
func lantern(at: Vector3, s := 1.0, col := Color("#c8302a")) -> void:
	_begin()
	rod([Vector3.ZERO, Vector3(0, -0.14 * s, 0)], 0.006, IRON, 4)
	cyl("c", Vector3(0, -0.2 * s, 0), 0.07 * s, 0.07 * s, 0.05 * s, 10, BRASS)
	ell(Vector3(0, -0.38 * s, 0), Vector3(0.23, 0.2, 0.23) * s, col, 14, 8, "ember")
	cyl("c", Vector3(0, -0.6 * s, 0), 0.07 * s, 0.07 * s, 0.05 * s, 10, BRASS)
	for i in 3:
		rod([Vector3((i - 1) * 0.02 * s, -0.6 * s, 0), Vector3((i - 1) * 0.03 * s, -0.82 * s, 0)], 0.006, Color("#e2b04a"), 4)
	hang(at, at.x * 1.7, 0.09)


## 一串小灯泡，两头高中间垂
func light_string(p0: Vector3, p1: Vector3, sag: float, n: int, cols: Array) -> void:
	_wire(p0, p1, sag)
	for i in n:
		var t := (i + 0.5) / n
		var p := p0.lerp(p1, t)
		p.y -= sag * 4.0 * t * (1.0 - t) + 0.05
		ell(p, Vector3(0.035, 0.05, 0.035), Color(cols[i % cols.size()]), 8, 5, "glow")


## 小轿车，侧着停：车头朝 dir（1 右 -1 左）
func sedan(at: Vector3, col: Color, dir := 1.0) -> void:
	var xf := Transform3D(Basis().scaled(Vector3(dir, 1, 1)), at) if dir > 0.0 else Transform3D(Basis(Vector3.UP, PI), at)
	var body := [Vector2(-2.3, 0.32), Vector2(-2.34, 0.78), Vector2(-2.2, 0.95), Vector2(-1.3, 1.0), Vector2(1.05, 1.0), Vector2(2.1, 0.9), Vector2(2.32, 0.74), Vector2(2.34, 0.32)]
	prism(body, -0.82, 0.82, col, xf)
	var top := [Vector2(-1.55, 0.99), Vector2(-1.05, 1.5), Vector2(-0.75, 1.56), Vector2(0.25, 1.56), Vector2(0.45, 1.5), Vector2(1.1, 0.99)]
	prism(top, -0.72, 0.72, col, xf)
	for s in [1.0, -1.0]:
		prism([Vector2(-1.36, 1.02), Vector2(-0.98, 1.45), Vector2(-0.38, 1.49), Vector2(-0.38, 1.02)], s * 0.722, s * 0.73, Color("#9fc2cf"), xf, "flat")
		prism([Vector2(-0.3, 1.02), Vector2(-0.3, 1.49), Vector2(0.22, 1.49), Vector2(0.4, 1.43), Vector2(0.92, 1.02)], s * 0.722, s * 0.73, Color("#9fc2cf"), xf, "flat")
		prism([Vector2(-2.3, 0.62), Vector2(-2.3, 0.66), Vector2(2.3, 0.66), Vector2(2.3, 0.62)], s * 0.822, s * 0.835, TIN, xf, "flat")
		prism([Vector2(-0.35, 0.36), Vector2(-0.35, 0.98), Vector2(-0.33, 0.98), Vector2(-0.33, 0.36)], s * 0.822, s * 0.83, col.darkened(0.45), xf, "flat")
		prism([Vector2(-0.22, 0.8), Vector2(-0.22, 0.83), Vector2(-0.02, 0.83), Vector2(-0.02, 0.8)], s * 0.822, s * 0.84, TIN, xf, "flat")
		for wx in [-1.45, 1.4]:
			prism(arc(wx, 0.32, 0.43, 0.43, 14, 0.0, TAU - 0.4), s * 0.8, s * 0.828, Color("#17151a"), xf, "flat")
			prism(arc(wx, 0.32, 0.33, 0.33, 16, 0.0, TAU - 0.38), s * 0.62, s * 0.86, Color("#232126"), xf)
			prism(arc(wx, 0.32, 0.19, 0.19, 14, 0.0, TAU - 0.4), s * 0.86, s * 0.875, TIN, xf, "flat")
			prism(arc(wx, 0.32, 0.07, 0.07, 8, 0.0, TAU - 0.7), s * 0.875, s * 0.885, col.darkened(0.2), xf, "flat")
	prism([Vector2(2.3, 0.3), Vector2(2.3, 0.44), Vector2(2.46, 0.44), Vector2(2.46, 0.3)], -0.86, 0.86, TIN, xf)
	prism([Vector2(-2.46, 0.3), Vector2(-2.46, 0.44), Vector2(-2.3, 0.44), Vector2(-2.3, 0.3)], -0.86, 0.86, TIN, xf)
	prism([Vector2(2.2, 0.6), Vector2(2.2, 0.8), Vector2(2.35, 0.8), Vector2(2.35, 0.6)], 0.52, 0.8, Color("#fff0c8"), xf)
	prism([Vector2(-2.38, 0.62), Vector2(-2.38, 0.8), Vector2(-2.2, 0.8), Vector2(-2.2, 0.62)], 0.56, 0.8, Color("#c8322c"), xf)


## 挂得高、管一片地的灯。灯光在 0.30 切硬边，默认的衰减到 4 米就断了，人站在圈外头整个是黑的；这种灯衰减得慢，照得到走道
func _flood(at: Vector3, col: Color, rng: float, energy: float, day := 0.0) -> void:
	_add_lamp(at, col, rng, energy, day)
	(lamps[-1][0] as OmniLight3D).omni_attenuation = 0.62


## 公用路灯：铸铁杆，上头两盏奶白的球（小洋楼、游乐场、电影院门口）
func globe_lamp(at: Vector3, h := 3.3) -> void:
	lathe(at, [[0.16, 0.0], [0.16, 0.12], [0.09, 0.2], [0.07, 0.5], [0.045, 0.6], [0.04, h]], Color("#2a3432"), 10)
	rod([at + Vector3(-0.42, h - 0.02, 0), at + Vector3(-0.25, h - 0.2, 0), at + Vector3(0, h - 0.12, 0), at + Vector3(0.25, h - 0.2, 0), at + Vector3(0.42, h - 0.02, 0)], 0.022, Color("#2a3432"), 6)
	for s in [-0.42, 0.42]:
		ell(at + Vector3(s, h + 0.13, 0), Vector3.ONE * 0.14, Color("#fff1cf"), 12, 8, "glow")
	_flood(Vector3(at.x, at.y + h, maxf(at.z + 0.6, 0.5)), Color(1.0, 0.82, 0.56), 7.6, 1.4)  # 灯心往走道上挪：照得到人的正脸


# ======================================================================
# 公共场合：棚子、摊子、远处的人堆
# ======================================================================

## 一条条颜色相间的棚布，前低后高，前沿一溜半圆的边。x0..x1 宽，z0（后）..z1（前），y 是前沿多高，up 是后头高出多少
func awning(x0: float, x1: float, y: float, z0: float, z1: float, up: float, cols: Array, wide := 0.3) -> void:
	var n := maxi(2, int(round((x1 - x0) / wide)))
	var w := (x1 - x0) / n
	var run := z1 - z0
	var tilt := atan2(up, run)
	for i in n:
		var cx := x0 + (i + 0.5) * w
		var col := Color(cols[i % cols.size()])
		bc("c", Vector3(cx, y + up * 0.5, (z0 + z1) * 0.5), Vector3(w, 0.03, sqrt(run * run + up * up)), 0.0, tilt, col)
		var lip: Array = [Vector2(cx - w * 0.5, y + 0.01), Vector2(cx + w * 0.5, y + 0.01)]
		lip.append_array(arc(cx, y - 0.1, w * 0.5, 0.09, 6, TAU, PI))
		prism(lip, z1 - 0.01, z1 + 0.01, col.darkened(0.06), Transform3D.IDENTITY, "flat")


## 一个摊：四根杆子、棚布、一张蒙着布的台子
func stall(x0: float, x1: float, z: float, cols: Array, skirt: Color, h := 2.35, deep := 1.3) -> void:
	for x in [x0 + 0.05, x1 - 0.05]:
		pole(Vector3(x, 0.0, z - 0.05), 0.025, h, WOOD_L, 0.025, 6)
		pole(Vector3(x, 0.0, z - deep), 0.025, h + 0.35, WOOD_L, 0.025, 6)
	awning(x0 - 0.12, x1 + 0.12, h, z - deep - 0.05, z + 0.22, 0.4, cols)
	b(x0 + 0.1, x1 - 0.1, 0.74, 0.8, z - 0.75, z - 0.02, WOOD_L)
	drape(x0 + 0.1, x1 - 0.1, 0.02, 0.76, z - 0.03, skirt, maxi(3, int((x1 - x0) * 3.0)), 1.0, 0.0, 0.02)


## 人群图（art3d/crowd/crowd.png，tools/shots/crowd_atlas.gd 拍的，8×4 格）里哪几格是谁。第三排是背影，第四排是坐着的
const CROWD := {"man": [0, 1, 2, 3, 16, 17], "woman": [8, 9, 10, 11, 20, 21], "old": [4, 5, 6, 7, 18, 19], "kid": [12, 13, 14, 15, 22, 23],
	"sit_man": [24], "sit_woman": [25, 27], "sit_old": [26], "ride": [28], "ride_old": [29], "sit_back": [30], "sit_back_kid": [31]}
const CROWD_GRID := Vector2(8.0, 4.0)
var _last_face := -1


## 远处站着的一个人：一张贴片，吃场景的光。top 只拿来让两件一样的衣服差开一点颜色；头发浅的是老人，矮的是小孩，dress 是女的
func bystander(at: Vector3, h: float, top: Color, _bottom: Color, hair := Color("#2c2629"), dress := false) -> void:
	person("kid" if h < 1.45 else ("old" if hair.get_luminance() > 0.5 else ("woman" if dress else "man")), at, h, top)


## 人群图里的一个人。at 是脚底，h 是站直了多高；from 是只要这么高往上的那一截（窗户里、椅背后头露出来的）；
## turn 是 0 随便、1 照原样、-1 照镜子（ride 那两格原样朝右坐）；face 是非要哪一格不可（得脸朝着镜头的时候）
func person(kind: String, at: Vector3, h: float, top := Color.WHITE, from := 0.0, turn := 0, face := -1) -> void:
	var pick: Array = CROWD[kind] if face < 0 else [face]
	var n := int(absf(at.x * 7.3 + at.z * 13.1 + h * 5.0))
	if face < 0 and int(pick[n % pick.size()]) == _last_face:
		n += 1  # 挨着的两个别是同一张
	var cell: int = pick[n % pick.size()]
	_last_face = cell
	if kind.begins_with("ride"):
		at.x += 0.11 * h * (-1.0 if turn < 0 else 1.0)  # 侧着坐的那两格，人不在格子正中（crowd_atlas.gd）
	var k := h / 488.0
	var cut := (from / k + 8.0) / 512.0 if from > 0.0 else 0.0
	var x0 := at.x - 128.0 * k
	var x1 := at.x + 128.0 * k
	var y0 := at.y - 8.0 * k + cut * 512.0 * k
	var y1 := at.y + 504.0 * k
	var u := Vector2(cell % 8, cell / 8) / CROWD_GRID
	var u1 := u + Vector2(1.0, 1.0 - cut) / CROWD_GRID
	if turn < 0 or (turn == 0 and n % 2 == 1):  # 一半的人照镜子
		var t := u.x
		u.x = u1.x
		u1.x = t
	var tint := Color.WHITE.lerp(top.lightened(0.35), 0.28)
	var st := _tool("crowdcard")
	for q: Array in [[x0, y0, u.x, u1.y], [x1, y1, u1.x, u.y], [x1, y0, u1.x, u1.y], [x0, y0, u.x, u1.y], [x0, y1, u.x, u.y], [x1, y1, u1.x, u.y]]:
		st.set_color(tint)
		st.set_normal(Vector3.BACK)
		st.set_uv(Vector2(q[2], q[3]))
		st.add_vertex(Vector3(q[0], q[1], at.z))
	if from <= 0.0:
		_touch.append([at.x - 0.13, at.x + 0.13, at.z - 0.06, at.z + 0.06, at.y, 0.2, 0.9])


## 一堆人：x0..x1 里站 n 个，大人小孩掺着，都是过日子的旧颜色
func crowd(x0: float, x1: float, z: float, n: int, deep := 0.6) -> void:
	var tops := ["#5f7484", "#8c5f4c", "#54705f", "#b59d78", "#74586c", "#c2b194", "#7d8060", "#9b4a44", "#46576e"]
	var bots := ["#3a3f4c", "#4d443c", "#45536a", "#5c544a"]
	for i in n:
		var kid := i % 5 == 3
		var x := lerpf(x0, x1, (i + 0.5 + _rng.randf_range(-0.3, 0.3)) / n)
		bystander(Vector3(x, 0.0, z - _rng.randf() * deep), _rng.randf_range(1.05, 1.3) if kid else _rng.randf_range(1.75, 2.05),
			Color(tops[_rng.randi() % tops.size()]), Color(bots[_rng.randi() % bots.size()]), Color("#d8d3cc") if i % 7 == 5 else Color("#2c2629"), i % 4 == 1)
