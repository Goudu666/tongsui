extends RefCounted
## 站里哪儿能走、地有多高、怎么绕过去（docs/METRO3D.md）。站台和站厅在平面上不叠着，所以一张平面格子就够。
## route / near 和 scripts/walk/city.gd 是一样的写法，点击寻路、街坊走路都能直接用。

const Hall := preload("res://scripts/metro3d/metro_hall.gd")
const Car := preload("res://scripts/metro3d/metro_car.gd")
const CELL := 0.4
const X0 := Hall.WEST - 1.0
const X1 := Hall.FAR + 1.0
const ZR := 26.0
const WAIST := 1.0
const SKINNY := 0.30               ## 人多粗

var grid := AStarGrid2D.new()
var docked := 0                    ## 眼下哪一侧停着车、开着门（-1 / 0 / 1）
var _walls: Array = []


## 这一点的地多高；不是地就 NAN
static func ground(x: float, z: float) -> float:
	var s := absf(z)
	if x >= Hall.WEST and x <= Hall.EAST:
		if s <= Hall.EDGE + 0.12:
			return 0.0
		if absf(s - Car.MID) <= Car.HW and x > Hall.WEST + 0.6 and x < Hall.WEST + 0.6 + Hall.CAR * 3.0:
			return 0.0
		return NAN
	if x < Hall.TOP and x > Hall.EAST:
		return Hall.HALL * (x - Hall.EAST) / (Hall.TOP - Hall.EAST) if s < 4.0 else NAN
	if x >= Hall.TOP and x <= Hall.FAR and s <= Hall.WIDE:
		return Hall.HALL
	if x >= Hall.TOP + 8.8 and x <= Hall.TOP + 15.2 and z > 0.0 and z <= Hall.WIDE + 3.0:      # 便利店里
		return Hall.HALL
	if x >= Hall.WAY[0] and x <= Hall.WAY[1]:
		if s <= Hall.WIDE + Hall.OUT:
			return Hall.HALL
		if s <= Hall.WIDE + Hall.OUT + Hall.UP:
			return Hall.HALL + Hall.RISE * (s - Hall.WIDE - Hall.OUT) / Hall.UP
		if s <= Hall.WIDE + Hall.OUT + Hall.UP + 2.1:
			return Hall.HALL + Hall.RISE
	return NAN


func build(hits: Array, train_hits: Array) -> void:
	grid.region = Rect2i(0, 0, int((X1 - X0) / CELL), int(ZR * 2.0 / CELL))
	grid.cell_size = Vector2(CELL, CELL)
	grid.offset = Vector2(X0, -ZR) + Vector2(CELL, CELL) * 0.5
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	var hs := PackedFloat32Array()
	hs.resize(grid.region.size.x * grid.region.size.y)
	for j in grid.region.size.y:
		for i in grid.region.size.x:
			var p := grid.get_point_position(Vector2i(i, j))
			var h := ground(p.x, p.y)
			hs[j * grid.region.size.x + i] = h
			grid.set_point_solid(Vector2i(i, j), is_nan(h))
	for t in 2:
		for q: Array in [hits, train_hits][t]:
			if float(q[3]) != 0.0 or q.size() > 5:      # 斜的：楼梯板、栏板，栏板另算
				if q[4]:
					_stamp(q, hs, true)
				continue
			for s: float in ([1.0, -1.0] if t == 1 else [1.0]):
				_stamp([(q[0] as Vector3) if s > 0.0 else Vector3(Hall.WEST + Hall.EAST - q[0].x, q[0].y, -q[0].z), q[1], q[2], 0.0, q[4]], hs, false)
	dock(0)


func _stamp(q: Array, hs: PackedFloat32Array, slope: bool) -> void:
	var c: Vector3 = q[0]
	var size: Vector3 = q[1]
	var back := Basis(Vector3.UP, -float(q[2]))
	var half := Vector2(size.x, size.z) * 0.5 + Vector2(SKINNY, SKINNY)
	var reach := half.length()
	for j in range(maxi(0, int((c.z - reach + ZR) / CELL)), mini(grid.region.size.y, int((c.z + reach + ZR) / CELL) + 1)):
		for i in range(maxi(0, int((c.x - reach - X0) / CELL)), mini(grid.region.size.x, int((c.x + reach - X0) / CELL) + 1)):
			var h := hs[j * grid.region.size.x + i]
			if is_nan(h):
				continue
			var p := grid.get_point_position(Vector2i(i, j))
			var d := back * Vector3(p.x - c.x, 0, p.y - c.z)
			if absf(d.x) > half.x or absf(d.z) > half.y:
				continue
			if slope or (c.y + size.y * 0.5 > h + 0.35 and c.y - size.y * 0.5 < h + 1.9):
				grid.set_point_solid(Vector2i(i, j), true)


## 车停好开了门，或者关门走了
func dock(s: int) -> void:
	docked = s
	for side_: int in [-1, 1]:
		for i in Hall.DOORS:
			var x := Hall.door_x(i)
			for j in grid.region.size.y:
				var z := -ZR + (j + 0.5) * CELL
				if z * side_ < Hall.EDGE - 0.7 or z * side_ > Hall.EDGE + 0.8:
					continue
				for k in grid.region.size.x:
					var px := X0 + (k + 0.5) * CELL
					if absf(px - x) < 0.44:
						grid.set_point_solid(Vector2i(k, j), s != side_)


func open_at(p: Vector3) -> bool:
	var c := _cell(p)
	return grid.is_in_boundsv(c) and not grid.is_point_solid(c)


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x - X0) / CELL), floori((p.z + ZR) / CELL))


## 离 p 最近、站得住的一格（没有就原样还回去）
func near(p: Vector3, reach := 10) -> Vector3:
	var c := _cell(p)
	for rad in reach + 1:
		var best := Vector2i(-1, -1)
		var far := INF
		for i in range(-rad, rad + 1):
			for j in range(-rad, rad + 1):
				if maxi(absi(i), absi(j)) != rad:
					continue
				var q := c + Vector2i(i, j)
				if grid.is_in_boundsv(q) and not grid.is_point_solid(q):
					var d := grid.get_point_position(q).distance_squared_to(Vector2(p.x, p.z))
					if d < far:
						far = d
						best = q
		if best.x >= 0:
			var w := grid.get_point_position(best)
			return Vector3(w.x, ground(w.x, w.y), w.y)
	return p


## 从 a 走到 b 经过哪些点（带高度）。走不到就空着
func route(a: Vector3, b: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var from := _cell(near(a))
	var to := _cell(near(b))
	if not grid.is_in_boundsv(from) or not grid.is_in_boundsv(to):
		return out
	for p: Vector2 in grid.get_point_path(from, to):
		out.append(Vector3(p.x, ground(p.x, p.y), p.y))
	return out
