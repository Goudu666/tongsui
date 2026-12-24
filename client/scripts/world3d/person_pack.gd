extends RefCounted
## 人物网格的那一包（import/person.gd 导入时打的）怎么摊开。
## 主角有两份：far 台上的整份存，near 近看的只存 far 里没有的那些点，摊开时接回来。
## 引擎自己存场景是四千字节一块地压，形态键一份份差不多的点压不下去；这里整张网格一口气压（zstd），小一大半。

const KEY := &"pack"
const SPARE := 0xC0007FFF   ## 没人用的切线统一写这个数（朝前）
const REACH := &"reach"     ## 摊开的网格上记着：{形态键名: 推满了最远的点挪几米}


## strands：头发的切线是发丝走向，着色器要用，留着
static func squeeze(mesh: ArrayMesh, strands := false) -> Array:
	var s: Dictionary = (mesh.get("_surfaces") as Array)[0]
	_calm(s, mesh.get_blend_shape_count(), strands)
	var raw := var_to_bytes(s)
	return [raw.size(), raw.compress(FileAccess.COMPRESSION_ZSTD)]


## 压之前把看不出来的零头抹平，不然全是压不动的乱数。
## 法线收到十位一格（差不到十分之一度）。切线引擎一定要占四个字节，不给它就自己照法线编一份；除了头发没人用，全写成一个数
static func _calm(s: Dictionary, shapes: int, strands: bool) -> void:
	var n := int(s.vertex_count)
	for k: String in ["vertex_data", "blend_shapes"]:
		if not s.has(k):
			continue
		var b: PackedByteArray = s[k]
		var rows := _rows(k, s, shapes)
		var i := 0
		for r in rows.size():
			var w := rows[r]
			if r % 2 == 1 and w >= 4:
				for v in n:
					var at := i + v * w
					b.encode_u16(at, mini(65535, (b.decode_u16(at) + 32) & 0xFFC0))
					b.encode_u16(at + 2, mini(65535, (b.decode_u16(at + 2) + 32) & 0xFFC0))
					if w >= 8 and not strands:
						b.encode_u32(at + 4, SPARE)
			i += n * w
		s[k] = b


## 近看的那份只存台上那份里没有的：点已经排好队，台上那份是它的开头一截（pack_person.gd 的 _far_first）；
## 从 start 往上的几级减面也和台上那份一字不差
static func squeeze_rest(mesh: ArrayMesh, far: Array, start: float) -> Array:
	var shapes := mesh.get_blend_shape_count()
	var s: Dictionary = (mesh.get("_surfaces") as Array)[0]
	_calm(s, shapes, false)
	var f: Dictionary = _unpack(far)
	for k: String in ["vertex_data", "blend_shapes", "attribute_data", "skin_data"]:
		if s.has(k):
			s[k] = _tail(s[k], _rows(k, s, shapes), int(s.vertex_count), int(f.vertex_count))
	var less: Array = []
	for i in range(0, s.lods.size(), 2):
		if float(s.lods[i]) < start:
			less.append_array([s.lods[i], s.lods[i + 1]])
	s.lods = less
	s.far_from = start
	var raw := var_to_bytes(s)
	return [raw.size(), raw.compress(FileAccess.COMPRESSION_ZSTD)]


## which：near 近看的 / far 台上的。只有一份的就给那一份
static func open(pack: Dictionary, which := "near") -> ArrayMesh:
	var s := _unpack(pack[which] if pack.has(which) else pack.get("near", pack.get("far")))
	if s.has("far_from"):
		var f := _unpack(pack.far)
		var shapes: int = pack.keys.size()
		for k: String in ["vertex_data", "blend_shapes", "attribute_data", "skin_data"]:
			if s.has(k):
				s[k] = _join(f[k], s[k], _rows(k, s, shapes), int(f.vertex_count), int(s.vertex_count) - int(f.vertex_count))
		s.lods = s.lods + [s.far_from, f.index_data] + f.get("lods", [])
		s.erase("far_from")
	var m := ArrayMesh.new()
	m.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for k: String in pack.keys:
		m.add_blend_shape(k)
	m.set("_surfaces", [s])
	var reach := {}
	for i in (pack.get("reach", []) as PackedFloat32Array).size():
		reach[pack.keys[i]] = pack.reach[i]
	m.set_meta(REACH, reach)
	return m


static func _unpack(box: Array) -> Dictionary:
	return bytes_to_var((box[1] as PackedByteArray).decompress(int(box[0]), FileAccess.COMPRESSION_ZSTD))


## 这一块数据一段一段怎么排，每段里一个点占几个字节：点和法线是先排完所有的点、再排所有的法线，表情键一个接一个照这样排
static func _rows(k: String, s: Dictionary, shapes: int) -> Array[int]:
	var n := int(s.vertex_count)
	var fmt := int(s.format)
	match k:
		"attribute_data":
			return [RenderingServer.mesh_surface_get_format_attribute_stride(fmt, n)]
		"skin_data":
			return [RenderingServer.mesh_surface_get_format_skin_stride(fmt, n)]
	var at := RenderingServer.mesh_surface_get_format_vertex_stride(fmt, n)
	var turn := RenderingServer.mesh_surface_get_format_normal_tangent_stride(fmt, n)
	var out: Array[int] = []
	for i in (shapes if k == "blend_shapes" else 1):
		out.append_array([at, turn])
	return out


static func _tail(all: PackedByteArray, rows: Array[int], n: int, head: int) -> PackedByteArray:
	var out := PackedByteArray()
	var at := 0
	for w in rows:
		out.append_array(all.slice(at + head * w, at + n * w))
		at += n * w
	return out


static func _join(head: PackedByteArray, tail: PackedByteArray, rows: Array[int], a: int, b: int) -> PackedByteArray:
	var out := PackedByteArray()
	var i := 0
	var j := 0
	for w in rows:
		out.append_array(head.slice(i, i + a * w))
		out.append_array(tail.slice(j, j + b * w))
		i += a * w
		j += b * w
	return out
