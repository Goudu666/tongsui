@tool
extends RefCounted
## 发片的省面几级。一片头发是一张格子：顺着发丝一行一行，横着几列。引擎自带的减面把每片的边都当轮廓守着，
## 减到一半就减不动了；这里照格子来：哪一行、哪一列抽掉以后，发片挪不到 e 米，就抽掉。
## 只在编辑器里跑（pack_person.gd 导入时叫），不进安装包。

## 每一级最多挪几米
const STEPS := [0.001, 0.002, 0.003, 0.0045]
## 写给引擎的数是挪动的几倍。手机档的减面阈值是 6 个像素（Stage3D.lod_px），乘 6 就是「挪不到一个像素才换」；电脑档是 2，三分之一个像素才换
const CARE := 6.0
## 飞出来的单丝在第几层：离远了着色器就不画它（hair_card.gdshaderinc 的 away），省面的几级里整根不要
const FLY := 0.95
## 发根底下那层头皮不是格子，用引擎的减面，可以比发片粗这么多倍：上头盖着头发，是一整块光滑的壳
const CAP := 1.5


## {写给引擎的数: 三角的号}
static func levels(arrays: Array) -> Dictionary:
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var col: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var out := {}
	for e: float in STEPS:
		out[e * CARE] = []
	for tris: Array in _cards(idx, v.size()):
		var grid := _grid(tris, col, uv)
		if grid.is_empty():
			var less := _cap(arrays, tris)
			for e: float in STEPS:
				var pick: Array = tris
				for d: float in less:
					if d <= e * CAP:
						pick = less[d]
				(out[e * CARE] as Array).append_array(pick)
			continue
		if col[tris[0]].b >= FLY:
			continue
		var across := _flip(grid)
		var turn := _turn(tris, grid)
		for e: float in STEPS:
			var rows := _keep(grid, v, e)
			var cols := _keep(across, v, e)
			var got: Array = out[e * CARE]
			for r in rows.size() - 1:
				for c in cols.size() - 1:
					var a: int = grid[rows[r]][cols[c]]
					var b: int = grid[rows[r]][cols[c + 1]]
					var p: int = grid[rows[r + 1]][cols[c]]
					var q: int = grid[rows[r + 1]][cols[c + 1]]
					got.append_array([a, b, p, b, q, p] if turn > 0 else [a, p, b, b, p, q])
	for d: float in out:
		out[d] = PackedInt32Array(out[d])
	return out


## 不成格子的大块（头皮、盘起来的辫子）：引擎的减面 {挪多远: 三角的号}，从细到粗。小块不值得减，回空的
static func _cap(arrays: Array, tris: Array) -> Dictionary:
	if tris.size() < 300 * 3:
		return {}
	var own := PackedInt32Array()      # 新号 -> 旧号
	var at := {}
	var idx := PackedInt32Array()
	for i: int in tris:
		if not at.has(i):
			at[i] = own.size()
			own.append(i)
		idx.append(at[i])
	var part := []
	part.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for i in own:
		v.append(arrays[Mesh.ARRAY_VERTEX][i])
		n.append(arrays[Mesh.ARRAY_NORMAL][i])
	part[Mesh.ARRAY_VERTEX] = v
	part[Mesh.ARRAY_NORMAL] = n
	part[Mesh.ARRAY_INDEX] = idx
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, part)
	im.generate_lods(60.0, 25.0, [])
	var out := {}
	for k in im.get_surface_lod_count(0):
		var got := []
		for i in im.get_surface_lod_indices(0, k):
			got.append(own[i])
		out[im.get_surface_lod_size(0, k)] = got
	return out


## 一片一片拆开：每片是它那几个三角的号
static func _cards(idx: PackedInt32Array, n: int) -> Array:
	var up := PackedInt32Array()
	up.resize(n)
	for i in n:
		up[i] = i
	for t in range(0, idx.size(), 3):
		var a := _top(up, idx[t])
		for k: int in [1, 2]:
			up[_top(up, idx[t + k])] = a
	var out := {}
	for t in range(0, idx.size(), 3):
		var a := _top(up, idx[t])
		if not out.has(a):
			out[a] = []
		(out[a] as Array).append_array([idx[t], idx[t + 1], idx[t + 2]])
	return out.values()


static func _top(up: PackedInt32Array, i: int) -> int:
	while up[i] != i:
		i = up[i]
	return i


## 排成 [第几行][第几列] = 点的号：离根多远（COLOR.g）是行，贴图上的左右是列。排不成格子的回空的
static func _grid(tris: Array, col: PackedColorArray, uv: PackedVector2Array) -> Array:
	var rows := {}
	var seen := {}
	for i: int in tris:
		if seen.has(i):
			continue
		seen[i] = true
		var g := roundi(col[i].g * 255.0)
		if not rows.has(g):
			rows[g] = []
		(rows[g] as Array).append(i)
	var at := rows.keys()
	at.sort()
	var wide: int = (rows[at[0]] as Array).size()
	if wide < 2 or at.size() < 2 or (wide - 1) * (at.size() - 1) * 6 != tris.size():
		return []
	var out := []
	for g: int in at:
		var r: Array = rows[g]
		if r.size() != wide:
			return []
		r.sort_custom(func(a: int, b: int) -> bool: return uv[a].x < uv[b].x)
		out.append(r)
	return out


static func _flip(grid: Array) -> Array:
	var out := []
	for c in (grid[0] as Array).size():
		out.append(grid.map(func(r: Array) -> int: return r[c]))
	return out


## 留哪几行：头尾都留，当中离两头连线最远的那行超过 e 才留（Douglas-Peucker）
static func _keep(rows: Array, v: PackedVector3Array, e: float) -> Array:
	var keep := {0: true, rows.size() - 1: true}
	var todo := [[0, rows.size() - 1]]
	while not todo.is_empty():
		var span: Array = todo.pop_back()
		var worst := e
		var at := -1
		for r in range(span[0] + 1, span[1]):
			for c in (rows[r] as Array).size():
				var p := v[rows[r][c]]
				var off := p.distance_to(Geometry3D.get_closest_point_to_segment(p, v[rows[span[0]][c]], v[rows[span[1]][c]]))
				if off > worst:
					worst = off
					at = r
		if at > 0:
			keep[at] = true
			todo.append([span[0], at])
			todo.append([at, span[1]])
	var out := keep.keys()
	out.sort()
	return out


## 原来的三角在格子里是往哪边转的（正反面要照旧，着色器认 FRONT_FACING）
static func _turn(tris: Array, grid: Array) -> int:
	var at := {}
	for r in grid.size():
		for c in (grid[r] as Array).size():
			at[grid[r][c]] = Vector2i(c, r)
	var a: Vector2i = at[tris[0]]
	var b: Vector2i = at[tris[1]] - a
	var c: Vector2i = at[tris[2]] - a
	return b.x * c.y - b.y * c.x
