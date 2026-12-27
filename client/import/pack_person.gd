@tool
extends RefCounted
## 人物模型（art3d/humans/*.glb）导入时过这一道：网格收成压得很紧的一包，进游戏再摊开（scripts/world3d/person_pack.gd）。
## 每个人两份网格：
##   near  近看的（拍照、相册、定妆），点和面一个不少；用到了才摊开
##   far   台上用的，从自动减面的某一级起头，只留用得着的点。显卡每帧给衣服、脸蒙皮是按整张网格的点数算的，
##         引擎换到省面的那一级也省不掉，所以光减面不够，点也得真减
## 街坊只存 far，点从最粗的一级排起：手机上隔着老远画的是更粗的一级，摊开时截到那一级为止（Pack.open 的 from），多的点不蒙皮。
## 主角两份都要：点先排好队，far 正好是 near 的开头一截，near 那份只存 far 里没有的（一个点不丢，安装包少十几 MB）。
## 顺手扔掉没人用的：切线（除了头发，着色器都不读）、投影子用的副本（着色器改了顶点，引擎用不上它）、
## 不动的表情形态键。新加的 .glb 在 .import 里写上 import_script/path="res://import/person.gd"。
## 只在编辑器里跑，不进安装包。

const Pack := preload("res://scripts/world3d/person_pack.gd")
const Hem := preload("res://scripts/world3d/hem3d.gd")
const Mellow := preload("res://import/mellow.gd")
const ThinHair := preload("res://import/thin_hair.gd")
## far 从多粗的那一级起头：省下来的轮廓最多挪这么多（米）。脸留得细，衣服大头朝下。头发的几级另算（thin_hair.gd），
## 这儿写的是它的第二级：发片挪不到两毫米
const FAR := {"cloth": 0.0100, "hair": 0.0120, "": 0.0045}
## 日漫脸不写的形态键（muscles3d.gd 的 _write_flat）
const IDLE_KEYS := ["mouthLowerDownLeft", "mouthLowerDownRight", "mouthStretchLeft", "mouthStretchRight", "mouthUpperUpLeft", "mouthUpperUpRight"]
const STILL := 0.00005      ## 一个形态键最多只挪这么多（米），在这张网格上就当它不动
const GRID := 1.0 / 32768.0 ## 点的位置收到这么细的格子上（0.03 毫米），看不出来，压得下去。皮不能再粗：_hide.json 照这一格认点
const WIDE_GRID := 1.0 / 8192.0 ## 衣服、头发点最多，收到 0.12 毫米


static func pack(mesh: ArrayMesh, name: String, folk := false) -> Dictionary:
	var kind := name.rstrip("0123456789").trim_suffix("_")
	var arrays := mesh.surface_get_arrays(0)
	if kind != "hair":
		arrays[Mesh.ARRAY_TANGENT] = null
	var grid := WIDE_GRID if kind in ["cloth", "hair"] else GRID
	arrays[Mesh.ARRAY_VERTEX] = _snap(arrays[Mesh.ARRAY_VERTEX], grid)
	for k in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		var uv: PackedVector2Array = arrays[k]
		for i in uv.size():
			uv[i] = uv[i].snapped(Vector2.ONE * GRID)
		arrays[k] = uv
	var keys: Array[String] = []
	var reach := PackedFloat32Array()        # 每个键推满了，这张网格上挪得最远的点挪几米
	var blends: Array[Array] = []
	var all := mesh.surface_get_blend_shape_arrays(0)
	for i in mesh.get_blend_shape_count():
		var key := str(mesh.get_blend_shape_name(i))
		var b: Array = all[i]
		if key in IDLE_KEYS:
			continue
		var far := _reach(arrays[Mesh.ARRAY_VERTEX], b[Mesh.ARRAY_VERTEX])
		if far <= STILL:
			continue
		for k in b.size():
			if k != Mesh.ARRAY_VERTEX and k != Mesh.ARRAY_NORMAL:
				b[k] = null
		b[Mesh.ARRAY_VERTEX] = _snap(b[Mesh.ARRAY_VERTEX], grid)
		keys.append(key)
		reach.append(far)
		blends.append(b)
	var lods := ThinHair.levels(arrays) if kind == "hair" else _lods(mesh)
	var wide := mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	if kind == "cloth" and not folk:         # 街坊没有近看那份，磨了也没人看
		Mellow.round_off(arrays, mesh.get_aabb().end.y * 0.70)      # 胸口往上
		arrays[Mesh.ARRAY_VERTEX] = _snap(arrays[Mesh.ARRAY_VERTEX], grid)
	var out := {"keys": keys, "reach": reach}
	var from := float(FAR.get(kind, FAR[""]))
	var start := -1.0
	for d: float in lods:
		if d <= from:
			start = maxf(start, d)
	if start > 0.0 and folk:                 # 街坊不近看，只留台上那份
		var used := _coarse_first(lods, start)
		out.far = Pack.squeeze(_thin(arrays, blends, keys, lods, start, wide, used[0]), kind == "hair")
		out.steps = used[1]
	elif start > 0.0 and kind != "hair":     # 头发不蒙皮，没用到的点本来就不算；主角的只存一份
		_far_first(arrays, blends, lods, start)
		out.far = Pack.squeeze(_thin(arrays, blends, keys, lods, start, wide))
		out.near = Pack.squeeze_rest(_mesh(arrays, blends, keys, lods, wide), out.far, start)
	else:
		_far_first(arrays, blends, lods, INF)
		out.near = Pack.squeeze(_mesh(arrays, blends, keys, lods, wide), kind == "hair")
	if kind == "cloth" and Hem.is_skirt(mesh):
		out.skirt = Hem.skirt_length(mesh)
	return out


static func _snap(v: PackedVector3Array, grid: float) -> PackedVector3Array:
	for i in v.size():
		v[i] = v[i].snapped(Vector3.ONE * grid)
	return v


static func _reach(a: PackedVector3Array, b: PackedVector3Array) -> float:
	var far := 0.0
	for i in a.size():
		far = maxf(far, a[i].distance_squared_to(b[i]))
	return sqrt(far)


## 引擎导入时算好的几级减面：{挪多远: 三角的号}
static func _lods(mesh: ArrayMesh) -> Dictionary:
	var out := {}
	var s: Dictionary = (mesh.get("_surfaces") as Array)[0]
	var raw: Array = s.get("lods", [])
	var wide := mesh.surface_get_array_len(0) > 65535
	for i in range(0, raw.size(), 2):
		var bytes: PackedByteArray = raw[i + 1]
		var idx := PackedInt32Array()
		if wide:
			idx = bytes.to_int32_array()
		else:
			idx.resize(bytes.size() / 2)
			for k in idx.size():
				idx[k] = bytes.decode_u16(k * 2)
		out[float(raw[i])] = idx
	return out


static func _mesh(arrays: Array, blends: Array[Array], keys: Array[String], lods: Dictionary, flags: int) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for k in keys:
		m.add_blend_shape(k)
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, blends, lods, flags)
	return m


## 点重新排队：从 start 那一级起头用得着的点排在最前头。这样台上那份正好是近看那份的开头一截，近看的只用存剩下的。
## 剩下的照三角头一回用到的先后排：挨着的点存在一起，压得小
static func _far_first(arrays: Array, blends: Array[Array], lods: Dictionary, start: float) -> void:
	var order := _used(lods, start)
	var to := PackedInt32Array()
	to.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	to.fill(-1)
	for i in order.size():
		to[order[i]] = i
	for i in (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array) + PackedInt32Array(range(to.size())):
		if to[i] < 0:
			to[i] = order.size()
			order.append(i)
	var picked := _pick(arrays, order)
	picked[Mesh.ARRAY_INDEX] = _renumber(arrays[Mesh.ARRAY_INDEX], to)
	for k in arrays.size():
		arrays[k] = picked[k]
	for i in blends.size():
		blends[i].assign(_pick(blends[i], order))
	for d: float in lods:
		lods[d] = _renumber(lods[d], to)


## 从 start 那一级起头用到哪些点，照用到的先后
static func _used(lods: Dictionary, start: float) -> PackedInt32Array:
	var sorted := lods.keys()
	sorted.sort()
	var seen := {}
	var used := PackedInt32Array()
	for d: float in sorted:
		if d < start:
			continue
		for i: int in lods[d]:
			if not seen.has(i):
				seen[i] = true
				used.append(i)
	return used


## 从 start 那一级起头用到哪些点，最粗的一级用的排最前，一级一级往后添。这样要哪一级起头，点就从头截到哪儿（Pack.open 的 from）。
## 返回 [点的先后, {挪多远: 这一级和更粗的几级一共用几个点}]
static func _coarse_first(lods: Dictionary, start: float) -> Array:
	var sorted := lods.keys()
	sorted.sort()
	sorted.reverse()
	var seen := {}
	var used := PackedInt32Array()
	var steps := {}
	for d: float in sorted:
		if d < start:
			break
		for i: int in lods[d]:
			if not seen.has(i):
				seen[i] = true
				used.append(i)
		steps[d] = used.size()
	return [used, steps]


## 换一套点的号。数组是传引用的，另起一份，不动原来的：动过一回，离远一点两只手之间扯出一大片皮
static func _renumber(idx: PackedInt32Array, to: PackedInt32Array) -> PackedInt32Array:
	var out := idx.duplicate()
	for k in out.size():
		out[k] = to[out[k]]
	return out


## 从 start 那一级起头，只留它用到的点；更粗的几级接着当它的减面
static func _thin(arrays: Array, blends: Array[Array], keys: Array[String], lods: Dictionary, start: float, flags: int, order := PackedInt32Array()) -> ArrayMesh:
	var used := _used(lods, start) if order.is_empty() else order
	var to := PackedInt32Array()
	to.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	for i in used.size():
		to[used[i]] = i
	var less := {}
	for d: float in lods:
		if d > start:
			less[d] = _renumber(lods[d], to)
	var thin: Array = _pick(arrays, used)
	thin[Mesh.ARRAY_INDEX] = _renumber(lods[start], to)
	var bs: Array[Array] = []
	for b in blends:
		bs.append(_pick(b, used))
	return _mesh(thin, bs, keys, less, flags)


static func _pick(arrays: Array, used: PackedInt32Array) -> Array:
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	var n: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for k in arrays.size():
		if arrays[k] == null or k == Mesh.ARRAY_INDEX:
			continue
		var per: int = arrays[k].size() / n
		var a: Variant = arrays[k].duplicate()
		a.resize(used.size() * per)
		for i in used.size():
			for q in per:
				a[i * per + q] = arrays[k][used[i] * per + q]
		out[k] = a
	return out
