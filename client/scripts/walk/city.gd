extends Node3D
## 把总平面图（map.gd）搭成灰盒子：地、河、桥、楼、房顶、栏杆、翻的墙、高处的六样，连同碰撞、挡视线的盒子和寻路的格子。
## 每 24 米见方并成一张网格，一种料一次绘制；挡住的不画靠 OccluderInstance3D（安卓包里有，网页版没有）。
## heavy(true)：楼外头再贴一层又细又密的砖墙，凑到真街那么重（一屏 35 万面、三四百次绘制），拿来在手机上量账，不是给人看的。

const Map := preload("res://scripts/walk/map.gd")
const BOX := preload("res://shaders/3d/greybox.gdshader")
const P := preload("res://scripts/ui/palette.gd")
const CHUNK := 24.0
const CELL := 0.5             ## 寻路一格多大
const FAT := 0.42             ## 离墙留多少（米）
const ROOM := 0.95            ## 走得开就离墙这么远：贴着墙角拐，镜头没地方待
const RAIL_H := 1.0
const THICK := 0.3            ## 墙多厚
const HIT := 1                ## 撞得着的
const SIGHT := 8              ## 只挡眼睛的（树冠、桥架子）：量「抬头看得见什么」用

const GROUND := Color("#cfc6b4")
const ROOFTOP := Color("#c9b8a4")
const WATER := Color("#86b3b0")
const STONE := Color("#b9b2a6")
const IRON := Color("#8d4a41")
const WOOD := Color("#a5825f")
const LEAF := Color("#7f9a72")
const LANE := Color("#b9b0a6")     ## 胡同的灰墙
const TILE := Color("#8d8a88")
const SOUTH := [Color("#d8cfc6"), Color("#cba693"), Color("#cdc8bc"), Color("#bfc3bb")]
const TOWN := [Color("#d9cdb6"), Color("#cbb9a4"), Color("#d3c6bd"), Color("#c2b7ae")]

var mats: Array[ShaderMaterial] = []
var thin: Array = []              ## 细杆子：[节点, 脚下, 多高]，挡在镜头和人当中就先不画
var windows: MeshInstance3D
var _tools := {}                  ## 块 -> SurfaceTool
var _body: StaticBody3D
var _veil: StaticBody3D
var _grid := AStarGrid2D.new()
var _heavy: Node3D = null
var _block: Array = []            ## 地面上占着地方的：[中心, 宽深, 转多少, 高]
var _t := 0.0


func build() -> void:
	_body = StaticBody3D.new()
	_body.collision_layer = HIT
	add_child(_body)
	_veil = StaticBody3D.new()
	_veil.collision_layer = SIGHT
	_veil.collision_mask = 0
	add_child(_veil)
	_ground()
	var glass := SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	for h: Dictionary in Map.houses():
		_house(h, glass)
	_roofs()
	_bridge()
	_walls()
	_rails()
	_things()
	_tall()
	_far()
	_commit()
	windows = MeshInstance3D.new()
	windows.mesh = glass.commit()
	windows.material_override = _mat(0.0)
	(windows.material_override as ShaderMaterial).set_shader_parameter("glow_col", Color("#ffc46b"))
	windows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(windows)
	_routes()


func _mat(grid := 0.10) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = BOX
	m.set_shader_parameter("grid", grid)
	mats.append(m)
	return m


# ---------- 搭 ----------

func _tool(at: Vector3) -> SurfaceTool:
	var key := Vector2i(floori(at.x / CHUNK), floori(at.z / CHUNK))
	if not _tools.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[key] = st
	return _tools[key]


## 一个方盒子：中心、大小、颜色，转多少（图上逆时针，绕竖轴正好一样）。hit 撞不撞得上，hide 挡不挡视线
func box(at: Vector3, size: Vector3, col: Color, hit := true, hide := false, yaw := 0.0, st: SurfaceTool = null) -> void:
	_cube(st if st != null else _tool(at), Transform3D(Basis(Vector3.UP, yaw), at), size, col)
	if hit:
		wall(at, size, yaw)
	if hide:
		var o := OccluderInstance3D.new()
		var b := BoxOccluder3D.new()
		b.size = size - Vector3.ONE * 0.1
		o.occluder = b
		o.position = at
		o.rotation.y = yaw
		add_child(o)


func wall(at: Vector3, size: Vector3, yaw := 0.0, body: StaticBody3D = null) -> void:
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	c.position = at
	c.rotation.y = yaw
	(body if body != null else _body).add_child(c)


static func _cube(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	for n: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		var u := Vector3(n.y, n.z, n.x).abs()
		var v := n.cross(u)
		var q := [-u - v, u - v, u + v, -u + v]
		st.set_normal((xf.basis * n).normalized())
		st.set_color(col)
		for i: int in [0, 2, 1, 0, 3, 2]:
			st.add_vertex(xf * ((n + q[i]) * h))


## 坡顶：长边是檐，中间起脊
static func _gable(st: SurfaceTool, xf: Transform3D, w: float, rise: float, d: float, col: Color) -> void:
	var a := [Vector3(-w, 0, d), Vector3(w, 0, d), Vector3(w, 0, -d), Vector3(-w, 0, -d)]
	var r := [Vector3(-w, rise, 0), Vector3(w, rise, 0)]
	for f: Array in [[a[0], a[1], r[1], r[0]], [a[2], a[3], r[0], r[1]], [a[1], a[2], r[1]], [a[3], a[0], r[0]]]:
		var n := ((f[1] - f[0]) as Vector3).cross(f[2] - f[0]).normalized()
		st.set_normal((xf.basis * n).normalized())
		st.set_color(col if f.size() == 4 else col.lightened(0.3))
		for i: int in ([0, 2, 1, 0, 3, 2] if f.size() == 4 else [0, 2, 1]):
			st.add_vertex(xf * (f[i] as Vector3))


## 地上那一块矩形（图上的坐标），顶面在 y
func _slab(r: Rect2, y: float, thick: float, col: Color, hit := true) -> void:
	box(Map.to3(r.get_center(), y - thick * 0.5), Vector3(r.size.x, thick, r.size.y), col, hit)


## 从 a 到 b 立一道墙
func _line(a: Vector2, b: Vector2, y: float, h: float, thick: float, col: Color, hit := true, hide := false) -> void:
	box(Map.to3((a + b) * 0.5, y + h * 0.5), Vector3(a.distance_to(b), h, thick), col, hit, hide, (b - a).angle())


func _ground() -> void:
	# 两岸各一大片，河在当中低一截。线是着色器按米画的，两片就够，不用切块
	var rv := Map.RIVER
	for r: Rect2 in [Rect2(rv.position.x, rv.end.y, rv.size.x, 220.0), Rect2(rv.position.x, rv.position.y - 220.0, rv.size.x, 220.0)]:
		wall(Map.to3(r.get_center(), -0.5), Vector3(r.size.x, 1.0, r.size.y))
		_sheet(Map.to3(r.get_center(), -1.5), Vector3(r.size.x, 3.0, r.size.y), GROUND, 1.0)
	_sheet(Map.to3(rv.get_center(), Map.WATER_Y - 0.5), Vector3(rv.size.x, 1.0, rv.size.y), WATER, 4.0)


func _sheet(at: Vector3, size: Vector3, col: Color, cell: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cube(st, Transform3D(Basis.IDENTITY, at), size, col)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := _mat(0.10 if cell == 1.0 else 0.06)
	m.set_shader_parameter("cell", cell)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _house(q: Dictionary, glass: SurfaceTool) -> void:
	var c: Vector2 = q.at
	var sz: Vector2 = q.size
	var yaw: float = q.yaw
	var h: float = q.h
	if q.name == "钟楼":
		_block.append([c, sz, yaw, h])
		wall(Map.to3(c, h * 0.5), Vector3(sz.x, h, sz.y), yaw)
		return          # 样子在 _tall() 里
	var dice := float(absi(hash(Vector2i(c * 10.0))) % 1000) / 1000.0
	var col: Color = LANE.lightened(0.10 * dice) if c.x < -30.0 and c.y > 8.0 else (TOWN if c.y > 8.0 else SOUTH)[int(dice * 97.0) % 4]
	if q.name == "小洋楼":
		col = Color("#cf9f8a")
	box(Map.to3(c, h * 0.5), Vector3(sz.x, h, sz.y), col, true, true, yaw)
	_block.append([c, sz, yaw, h])
	var walkable: bool = Map.ROOFS.values().any(func(r: Array) -> bool: return (r[0] as Rect2).grow(-0.5).has_point(c))
	var lie := sz.x < sz.y            # 脊顺着长边走
	var xf := Transform3D(Basis(Vector3.UP, yaw + (PI * 0.5 if lie else 0.0)), Map.to3(c, h))
	if not walkable and q.roof != "楼":
		var rise := 1.1 if q.roof == "平" else 2.4
		_gable(_tool(xf.origin), xf, maxf(sz.x, sz.y) * 0.5 + 0.2, rise, minf(sz.x, sz.y) * 0.5 + 0.35, TILE if q.roof == "平" else Color("#a8604f"))
		box(Map.to3(c, h + 0.03), Vector3(sz.x + (0.7 if not lie else 0.4), 0.07, sz.y + (0.7 if lie else 0.4)), col.darkened(0.3), false, false, yaw)
	elif q.roof == "楼" and not walkable:
		box(Map.to3(c, h + 0.45), Vector3(sz.x + 0.2, 0.9, sz.y + 0.2), col.darkened(0.12), false, false, yaw)
	# 门窗几块：没有它们就看不出一座楼有多大。门照放大的人来：铺子 1.5×2.6，楼门 1.8×2.8
	for side in 4:
		var along := Vector2.from_angle(yaw + side * PI * 0.5)
		var out := Vector2(along.y, -along.x)
		var wide := sz.x if side % 2 == 0 else sz.y
		var mid := c + out * ((sz.y if side % 2 == 0 else sz.x) * 0.5 + 0.02)
		var street := Map.on_ground(mid + out * 1.3)
		if not street and h < 6.0:
			continue
		var n := maxi(1, int(wide / 2.9))
		for k in maxi(1, int(h / 3.05)):
			for i in n:
				var p := mid + along * ((float(i) + 0.5) / n - 0.5) * wide
				var door: bool = k == 0 and street and (i == n / 2 if q.name != "三号楼" else p.distance_to(Vector2(3.0, 28.6)) < 1.6)
				var big := h > 6.0
				var size := (Vector2(1.8, 2.8) if big else Vector2(1.5, 2.6)) if door else Vector2(1.25, 1.3)
				var dark := Color("#6b5648") if door else Color("#6f7f86")
				dark.a = 0.0 if door or fmod(dice * 57.0 + i * 0.37 + k * 0.61, 1.0) < 0.45 else 1.0
				_cube(glass, Transform3D(Basis(Vector3.UP, along.angle()), Map.to3(p, size.y * 0.5 if door else 1.75 + 3.05 * k)), Vector3(size.x, size.y, 0.08), dark)


func _roofs() -> void:
	for k: String in Map.ROOFS:
		var r: Rect2 = Map.ROOFS[k][0]
		var y: float = Map.ROOFS[k][1]
		_slab(r.grow(0.0 if k == "天桥" else 0.10), y + 0.02, 0.12, WOOD if k == "天桥" else ROOFTOP)
	var a: Rect2 = Map.ROOFS["平房顶"][0]
	var pk: Rect2 = Map.ROOFS["天桥"][0]
	var b: Rect2 = Map.ROOFS["小楼顶"][0]
	var t: Rect2 = Map.ROOFS["楼顶"][0]
	var corner := func(r: Rect2) -> Array: return [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	# 每片房顶四面一道矮沿；上下的口子留着。看不见的那半截更高，不翻不会掉下去
	var edge := func(p: Vector2, q: Vector2, y: float, h: float, col: Color) -> void:
		_line(p, q, y, h, 0.16, col, false)
		wall(Map.to3((p + q) * 0.5, y + 1.0), Vector3(p.distance_to(q), 2.0, 0.16), (q - p).angle())
	var gap := func(p: Vector2, q: Vector2, y: float, h: float, col: Color, from: float, to: float) -> void:
		var u := (q - p).normalized()
		edge.call(p, p + u * from, y, h, col)
		edge.call(p + u * to, q, y, h, col)
		_line(p + u * from, p + u * to, y, 0.06, 0.16, IRON, false)
	var ca: Array = corner.call(a)
	edge.call(ca[0], ca[1], 3.1, 0.35, LANE)
	gap.call(ca[1], ca[2], 3.1, 0.35, LANE, pk.position.y - a.position.y, pk.end.y - a.position.y)
	edge.call(ca[2], ca[3], 3.1, 0.35, LANE)
	edge.call(ca[0], ca[3], 3.1, 0.12, LANE)
	for y: float in [pk.position.y, pk.end.y]:
		rail(Vector2(pk.position.x, y), Vector2(pk.end.x, y), 3.1, 1.0, 0.8, IRON)
	var cb: Array = corner.call(b)
	for i: int in 4:
		if i == 3:
			gap.call(cb[0], cb[3], 6.2, 0.6, STONE, 4.9, 5.9)
			wall(Map.to3(Vector2(b.position.x, 45.0), 7.2), Vector3(0.16, 2.0, 1.2))
		else:
			edge.call(cb[i], cb[(i + 1) % 4], 6.2, 0.6, STONE)
	wall(Map.to3(Vector2(-24.35, 45.0), 4.6), Vector3(0.1, 3.0, 2.2))
	var ct: Array = corner.call(t)
	for i: int in 4:
		if i == 2:
			gap.call(ct[3], ct[2], 9.3, 0.6, STONE, 0.3, 1.3)
			wall(Map.to3(Vector2(-10.2, t.end.y), 10.3), Vector3(1.2, 2.0, 0.16))
		else:
			edge.call(ct[i], ct[(i + 1) % 4], 9.3, 0.6, STONE)
			_line(ct[i], ct[(i + 1) % 4], 10.36, 0.05, 0.05, IRON, false)
	_ladder(Vector2(-24.42, 45.0), PI * 0.5, 3.1, 7.0)
	_ladder(Vector2(-10.2, 39.74), 0.0, 6.2, 10.1)


func _ladder(at: Vector2, yaw: float, from: float, to: float) -> void:
	var u := Vector2.from_angle(yaw)
	for sg: float in [-0.32, 0.32]:
		box(Map.to3(at + u * sg, (from + to) * 0.5), Vector3(0.08, to - from, 0.08), IRON.darkened(0.2), false)
	for i in int((to - from) / 0.36):
		box(Map.to3(at, from + 0.25 + 0.36 * i), Vector3(0.64, 0.06, 0.06), IRON.darkened(0.2), false, false, yaw)


func _bridge() -> void:
	var r := Map.BRIDGE
	_slab(r, 0.0, 0.5, STONE)
	# 铁桥的架子：两边一格一格的斜撑，头顶几根横梁
	var n := 8
	var gap := r.size.y / n
	var beam := func(at: Vector3, size: Vector3) -> void:
		box(at, size, IRON, false)
		wall(at, size, 0.0, _veil)
	for x: float in [r.position.x - 0.12, r.end.x + 0.12]:
		beam.call(Map.to3(Vector2(x, r.get_center().y), 6.35), Vector3(0.26, 0.30, r.size.y))
		for i in n + 1:
			beam.call(Map.to3(Vector2(x, r.position.y + gap * i), 3.2), Vector3(0.2, 6.4, 0.2))
			if i < n:
				var up := 1.0 if (i < n / 2) else -1.0
				var xf := Transform3D(Basis(Vector3.RIGHT, up * atan2(6.2, gap)), Map.to3(Vector2(x, r.position.y + gap * (i + 0.5)), 3.2))
				_cube(_tool(xf.origin), xf, Vector3(0.12, 0.12, Vector2(6.2, gap).length()), IRON)
	for i in range(0, n + 1, 2):
		beam.call(Map.to3(Vector2(r.get_center().x, r.position.y + gap * i), 6.35), Vector3(r.size.x, 0.22, 0.22))
	# 小码头拴着的船
	box(Map.to3(Vector2(-58.0, -14.4), Map.WATER_Y + 0.35), Vector3(4.2, 0.7, 1.7), WOOD.darkened(0.2), false)


func _walls() -> void:
	for w: Array in Map.walls():
		var a: Vector2 = w[0]
		var b: Vector2 = w[1]
		var h: float = w[2]
		var col := (LANE if a.y > 8.0 else SOUTH[0]).darkened(0.08)
		var run := a.distance_to(b)
		_line(a, b, 0.0, h, THICK, col, true, run > 3.0 and h > 2.0)
		_line(a, b, h, 0.10, THICK + 0.14, col.darkened(0.22), false)
		_block.append([(a + b) * 0.5, Vector2(run, THICK), (b - a).angle(), h])
	# 狗洞上头那一截墙；洞口走不过去，得按「钻过去」
	var hole := Vector2(-62.0, -56.85)
	box(Map.to3(hole, 1.5), Vector3(THICK, 1.0, 0.9), SOUTH[0].darkened(0.08), false)
	wall(Map.to3(hole, 1.0), Vector3(THICK, 2.0, 0.9))
	_block.append([hole, Vector2(THICK, 0.9), 0.0, 2.0])
	# 花园的铁栅大门：两根墩子，门敞着
	for x: float in [-46.6, -43.4]:
		box(Map.to3(Vector2(x, -47.0), 1.5), Vector3(0.5, 3.0, 0.5), STONE)


## 一段栏杆：竖条一根根隔开，看得见后头。碰撞是一整块
func rail(a: Vector2, b: Vector2, y := 0.0, h := RAIL_H, gap := 0.45, col := IRON) -> void:
	var run := a.distance_to(b)
	if run < 0.2:
		return
	_line(a, b, y + h - 0.05, 0.09, 0.09, col, false)
	_line(a, b, y + 0.15, 0.06, 0.06, col, false)
	var n := maxi(1, int(run / gap))
	for i in n + 1:
		var w := 0.05 if i % 6 else 0.12
		box(Map.to3(a.lerp(b, float(i) / n), y + h * 0.5), Vector3(w, h, w), col, false, false, (b - a).angle())
	wall(Map.to3((a + b) * 0.5, y + 1.0), Vector3(run, 2.0, 0.14), (b - a).angle())


func _rails() -> void:
	for e: Array in Map.rails():
		rail(e[0], e[1])
	var f := Map.FENCE
	rail(f.from, f.to, 0.0, 2.1, 0.26, Color("#4f5a5c"))     # 竖条隔二十六厘米一根，人从后头走
	_block.append([((f.from as Vector2) + f.to) * 0.5, Vector2((f.from as Vector2).distance_to(f.to), 0.1), 0.0, 2.1])


func _things() -> void:
	for q: Array in Map.THINGS:
		var sz: Vector3 = q[1]
		box(Map.to3(q[0], float(q[3]) + sz.y * 0.5), sz, Color(q[2]))
		if float(q[3]) == 0.0:
			_block.append([q[0], Vector2(sz.x, sz.z), 0.0, sz.y])
	for i in Map.SHEETS.size():           # 晾着的床单：挡一下视线，走得过去
		var s: Array = Map.SHEETS[i]
		box(Map.to3(Vector2(s[0], s[1]), 9.3 + 1.5), Vector3(2.0, 1.7, 0.05), P.PAPER_HI if i % 3 else Color("#e6c9c4"), false)
	for y: float in [34.7, 33.0, 31.3]:
		box(Map.to3(Vector2(-2.9, y), 9.3 + 2.4), Vector3(7.4, 0.03, 0.03), IRON, false)
		for x: float in [-6.6, 0.8]:
			box(Map.to3(Vector2(x, y), 9.3 + 1.2), Vector3(0.08, 2.4, 0.08), IRON, false)
	for q: Array in Map.TREES:
		_tree(Map.beside(q), 1.0)
	_tree(Vector2(-60.5, 61.5), 2.2)
	for q: Array in Map.LAMPS:
		var l := Map.beside(q)
		_pole(l, 4.6, 0.14, Color("#59615f"))
		box(Map.to3(l, 4.7), Vector3(0.5, 0.3, 0.5), Color("#e9d9a8"), false)


func _tree(t: Vector2, big: float) -> void:
	_pole(t, 3.4 * big, 0.42 * sqrt(big), WOOD.darkened(0.3))
	for k in 3:
		var at := Map.to3(t + Vector2(0.4 * (k - 1), 0.3 * ((k * 7) % 3 - 1)) * big, (4.2 + 0.8 * k) * big)
		var sz := Vector3(2.9 - 0.6 * k, 1.1, 2.7 - 0.6 * k) * big
		box(at, sz, LEAF.lightened(0.06 * k), false)
		wall(at, sz, 0.0, _veil)


## 细杆子单独一个节点：挡住人的时候能先不画
func _pole(at: Vector2, h: float, w: float, col: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cube(st, Transform3D.IDENTITY, Vector3(w, h, w), col)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat(0.0)
	mi.position = Map.to3(at, h * 0.5)
	add_child(mi)
	wall(mi.position, Vector3(w, h, w))
	thin.append([mi, Map.to3(at), h])
	_block.append([at, Vector2(w, w), 0.0, h])


func _tall() -> void:
	for q: Array in Map.tall():
		var at: Vector2 = q[1]
		var h: float = q[2]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var put := func(y: float, size: Vector3, col: Color) -> void:
			_cube(st, Transform3D(Basis.IDENTITY, Map.to3(at, y)), size, col)
		var glow := Color("#f3dc9a")          # alpha 1：夜里自己亮
		match str(q[0]):
			"老厂烟囱":
				put.call(h * 0.5, Vector3(4.6, h, 4.6), _dull("#a9685a"))
				put.call(h * 0.86, Vector3(4.9, 3.0, 4.9), _dull("#f4eee1"))
				put.call(h + 0.5, Vector3(1.2, 1.0, 1.2), Color("#e2574c"))
			"水塔":
				put.call(h * 0.38, Vector3(2.4, h * 0.76, 2.4), _dull("#b9b2a6"))
				put.call(h * 0.87, Vector3(8.5, h * 0.24, 8.5), _dull("#6f93a6"))
				put.call(h * 0.76, Vector3(8.8, 0.4, 8.8), Color("#f4f0e4"))
			"钟楼":
				put.call(10.0, Vector3(4.0, 20.0, 4.0), _dull("#c9b79c"))
				put.call(17.6, Vector3(4.3, 2.8, 4.3), glow)
				_gable(st, Transform3D(Basis.IDENTITY, Map.to3(at, 20.0)), 2.3, h - 20.0, 2.3, _dull("#4f7d74"))
			"三号楼天线":
				put.call((9.3 + h) * 0.5, Vector3(0.22, h - 9.3, 0.22), _dull("#8d4a41"))
				for i in 4:
					put.call(h - 0.4 - 1.1 * i, Vector3(1.6 + 0.7 * i, 0.2, 0.2), _dull("#8d4a41"))
				put.call(h - 5.2, Vector3(1.9, 0.5, 0.06), _dull("#d9485f"))
			"大槐树的灯":
				put.call(h - 1.4, Vector3(0.16, 2.8, 0.16), _dull("#59615f"))
				put.call(h - 0.3, Vector3(0.9, 0.9, 0.9), glow)
			_:
				continue
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var m := _mat(0.0)
		m.set_shader_parameter("haze", 0.30)       # 天边那几样留得清楚一点：抬头认路靠它们
		m.set_meta("beacon", true)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.ignore_occlusion_culling = true
		add_child(mi)


static func _dull(c: String) -> Color:
	return Color(Color(c), 0.0)


## 图外头一圈矮房子，只有个影子，走不过去：不然房顶上一看城就到头了
func _far() -> void:
	var b := Map.BOUNDS
	for i in 44:
		var u := fmod(i * 0.61803, 1.0)
		var d := fmod(i * 0.377, 1.0)
		var at := [Vector2(lerpf(-110, 90, u), b.end.y + 14 + 34 * d), Vector2(lerpf(-110, 90, u), b.position.y - 14 - 34 * d), Vector2(b.position.x - 14 - 34 * d, lerpf(-90, 90, u)), Vector2(b.end.x + 12 + 30 * d, lerpf(-90, 90, u))][i % 4] as Vector2
		if Map.RIVER.grow(9.0).has_point(at) or at.distance_to(Vector2(45, -72)) < 9.0:
			continue
		var h := 3.5 + 5.0 * fmod(i * 0.271, 1.0)
		box(Map.to3(at, h * 0.5), Vector3(9.0 + 8.0 * d, h, 8.0 + 6.0 * u), TOWN[i % 4], false)


func _commit() -> void:
	var m := _mat()
	for k: Vector2i in _tools:
		var mi := MeshInstance3D.new()
		mi.mesh = (_tools[k] as SurfaceTool).commit()
		mi.material_override = m
		add_child(mi)
	_tools.clear()


# ---------- 光 ----------

func air(haze: Color, night: float) -> void:
	for m in mats:
		m.set_shader_parameter("haze_col", haze)
		if m.has_meta("beacon"):
			m.set_shader_parameter("glow", 1.2 * night)
	(windows.material_override as ShaderMaterial).set_shader_parameter("glow", 0.85 * night)


# ---------- 凑到真街那么重 ----------

## 楼面再贴一层又细又密的砖墙，一座楼拆成几块料：面数、绘制次数、料子都照真街的分量来
func heavy(on: bool) -> void:
	if not on:
		if _heavy != null:
			_heavy.queue_free()
			_heavy = null
		return
	if _heavy != null:
		return
	_heavy = Node3D.new()
	add_child(_heavy)
	var surf: Shader = load("res://shaders/3d/surface.gdshader")
	surf.set_default_texture_parameter("grain", load("res://art3d/grain/grain.png"))
	var kinds: Array[ShaderMaterial] = []
	for i in 6:
		var m := ShaderMaterial.new()
		m.shader = surf
		m.set_shader_parameter("pattern", [1, 6, 1, 10, 6, 5][i])
		m.set_shader_parameter("col_a", [Color("#a8584a"), Color("#d8cbb4"), Color("#9a9a98"), Color("#a5825f"), Color("#c9bba6"), Color("#8fa0a0")][i])
		m.set_shader_parameter("col_b", Color("#cfc6b8"))
		kinds.append(m)
	var n := 0
	for q: Dictionary in Map.houses():
		for k in 4:          # 一座楼横着切四段，每段一种料
			var b := BoxMesh.new()
			b.size = Vector3(q.size.x + 0.06, q.h / 4.0, q.size.y + 0.06)
			b.subdivide_width = 17
			b.subdivide_height = 7
			b.subdivide_depth = 17
			var mi := MeshInstance3D.new()
			mi.mesh = b
			mi.material_override = kinds[(n + k * 5) % 6]
			mi.position = Map.to3(q.at, float(q.h) * (k + 0.5) / 4.0)
			mi.rotation.y = q.yaw
			_heavy.add_child(mi)
		n += 1


# ---------- 寻路 ----------

func _routes() -> void:
	var b := Map.BOUNDS
	_grid.region = Rect2i(Vector2i.ZERO, Vector2i((b.size / CELL).ceil()))
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.offset = b.position + Vector2(CELL, CELL) * 0.5
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	_grid.fill_solid_region(_grid.region, true)
	# 先把路和院子铺开，再把墙、楼、摆着的东西连同旁边一圈抠掉
	for r: Array in Map.ROADS:
		var box2 := Rect2(Map.P[r[0]], Vector2.ZERO).expand(Map.P[r[1]]).grow(float(r[2]) * 0.5)
		_each(box2, func(id: Vector2i, p: Vector2) -> void:
			if Map.off_road(p, r) < -0.2:
				_grid.set_point_solid(id, false))
	for o: Rect2 in Map.OPEN.values():
		_each(o, func(id: Vector2i, _p: Vector2) -> void: _grid.set_point_solid(id, false))
	for e: Array in Map.rails():
		_block.append([((e[0] as Vector2) + e[1]) * 0.5, Vector2((e[0] as Vector2).distance_to(e[1]), 0.1), ((e[1] as Vector2) - e[0]).angle(), 1.0])
	for q: Array in _block:
		var half: Vector2 = (q[1] as Vector2) * 0.5
		var yaw: float = q[2]
		var far := half.length() + ROOM
		_each(Rect2(q[0], Vector2.ZERO).grow(far), func(id: Vector2i, p: Vector2) -> void:
			var d := (p - (q[0] as Vector2)).rotated(-yaw).abs() - half
			var off := d.max(Vector2.ZERO).length()
			if off < FAT:
				_grid.set_point_solid(id, true)
			if off < ROOM:
				_grid.set_point_weight_scale(id, 4.0))


func _each(r: Rect2, f: Callable) -> void:
	var a := Vector2i(((r.position - Map.BOUNDS.position) / CELL).floor()).max(Vector2i.ZERO)
	var z := Vector2i(((r.end - Map.BOUNDS.position) / CELL).ceil()).min(_grid.region.size)
	for x in range(a.x, z.x):
		for y in range(a.y, z.y):
			f.call(Vector2i(x, y), _grid.get_point_position(Vector2i(x, y)))


func _id(p: Vector2) -> Vector2i:
	return Vector2i(((p - Map.BOUNDS.position) / CELL).floor()).clamp(Vector2i.ZERO, _grid.region.size - Vector2i.ONE)


## 离 p 最近、站得住的那一格
func near(p: Vector2, reach := 16) -> Vector2:
	var id := _id(p)
	if not _grid.is_point_solid(id):
		return p
	var best := Vector2.INF
	for k in range(1, reach):
		for x in range(-k, k + 1):
			for y in range(-k, k + 1):
				if maxi(absi(x), absi(y)) != k:
					continue
				var q := id + Vector2i(x, y)
				if _grid.is_in_boundsv(q) and not _grid.is_point_solid(q):
					var at := _grid.get_point_position(q)
					if not best.is_finite() or at.distance_squared_to(p) < best.distance_squared_to(p):
						best = at
		if best.is_finite():
			return best
	return best


## 从 a 走到 b（图上坐标）的折线，不含起点；走不到是空的
func route(a: Vector2, b: Vector2) -> PackedVector2Array:
	var from := near(a)
	var to := near(b)
	if not from.is_finite() or not to.is_finite():
		return PackedVector2Array()
	var ids := _grid.get_id_path(_id(from), _id(to), true)
	if ids.is_empty():
		return PackedVector2Array()
	# 拉直：看得见的就直着走，不一格一格拐
	var out := PackedVector2Array()
	var at := 0
	var here := a
	while at < ids.size() - 1:
		var k := ids.size() - 1
		while k > at + 1 and not clear(here, _grid.get_point_position(ids[k])):
			k = at + maxi(1, (k - at) * 3 / 4) if k - at > 6 else k - 1
		here = _grid.get_point_position(ids[k])
		out.append(here)
		at = k
	if ids[-1] == _id(to) and out.size() > 0:
		out[-1] = to
	elif out.is_empty():
		out.append(to)
	return out


## 两点当中一路都站得住
func clear(a: Vector2, b: Vector2) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / (CELL * 0.5)))
	var tight := _grid.get_point_weight_scale(_id(a)) > 1.0 or _grid.get_point_weight_scale(_id(b)) > 1.0
	for i in range(1, n + 1):
		var id := _id(a.lerp(b, float(i) / n))
		if _grid.is_point_solid(id) or not tight and _grid.get_point_weight_scale(id) > 1.0:
			return false
	return true
