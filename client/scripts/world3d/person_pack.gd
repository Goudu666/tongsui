extends RefCounted
## 人物网格的那一包（import/person.gd 导入时打的）怎么摊开。
## 主角有两份：far 台上的整份存，near 近看的只存 far 里没有的那些点，摊开时接回来。
##
## 怎么压：同一样东西收到一起（所有点的横坐标的高字节排一行，低字节排一行……），每一行存跟左边、或跟上一行差多少，
## 差得都很小，整包再压一遍 zstd。比原样压小四成，点和面一个数都不差。
## 怎么摊得快：脚本里一个数一个数往回加太慢，所以这些行写成一张黑白 PNG（PNG 本来就是一行一行存差值的），
## 交给引擎的 PNG 解码器去加；一行变回一列用贴图（blit_rect）。一张衣服网格几毫秒。

const KEY := &"pack"
const SPARE := 0xC0007FFF   ## 没人用的切线统一写这个数（朝前）
const REACH := &"reach"     ## 摊开的网格上记着：{形态键名: 推满了最远的点挪几米}
const BULK: Array[String] = ["vertex_data", "blend_shapes", "attribute_data", "skin_data", "index_data"]


## strands：头发的切线是发丝走向，着色器要用，留着
static func squeeze(mesh: ArrayMesh, strands := false) -> Array:
	var s: Dictionary = (mesh.get("_surfaces") as Array)[0]
	_calm(s, mesh.get_blend_shape_count(), strands)
	return _press(s, mesh.get_blend_shape_count(), int(s.vertex_count))


## 压之前把看不出来的零头抹平，不然全是压不动的乱数。
## 法线、骨头的权重收到十位一格（法线差不到十分之一度，点差不到两根头发丝）。切线引擎一定要占四个字节，不给它就自己照法线编一份；除了头发没人用，全写成一个数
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
	if s.has("skin_data"):
		var b: PackedByteArray = s.skin_data
		var w := _rows("skin_data", s, shapes)[0]
		for v in n:
			var most := 0
			var at := 0
			var sum := 0
			for i in range(v * w + w / 2, v * w + w, 2):
				var x := (b.decode_u16(i) + 32) >> 6
				b.encode_u16(i, x << 6)
				sum += x
				if x > most:
					most = x
					at = i
			b.encode_u16(at, mini(65535, (most + 1024 - sum) << 6))      # 凑不满的都给最重的那根，加起来还是一
		s.skin_data = b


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
	_first_come(s, int(f.vertex_count))
	return _press(s, shapes, int(s.vertex_count) - int(f.vertex_count))


## which：near 近看的 / far 台上的。只有一份的就给那一份。
## from：轮廓最多许挪多少米。街坊的点是从最粗的一级排起的，截到许得了的那一级为止，再细的不要（0 就是全要）
static func open(pack: Dictionary, which := "near", from := 0.0) -> ArrayMesh:
	var s := _unpack(pack[which] if pack.has(which) else pack.get("near", pack.get("far")))
	if from > 0.0 and pack.has("steps"):
		_only(s, pack.steps, from, pack.keys.size())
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


## 从许得了的最粗那一级起头，前头那一截点够用了，后头的扔掉
static func _only(s: Dictionary, steps: Dictionary, from: float, shapes: int) -> void:
	var lods: Array = s.get("lods", [])
	var at := -1
	for i in range(0, lods.size(), 2):
		if float(lods[i]) <= from:
			at = i
	if at < 0:
		return
	var many := int(s.vertex_count)
	var n := many
	for d: float in steps:                   # 引擎把这个数存成单精度，差一丁点也认
		if is_equal_approx(d, float(lods[at])):
			n = int(steps[d])
	for k: String in ["vertex_data", "blend_shapes", "attribute_data", "skin_data"]:
		if s.has(k):
			s[k] = _head(s[k], _rows(k, s, shapes), many, n)
	s.index_data = lods[at + 1]
	s.index_count = (s.index_data as PackedByteArray).size() / _wide(s)
	s.vertex_count = n
	s.lods = lods.slice(at + 2)


## 摊回一整份数据，和压之前一字不差
static func _unpack(box: Array) -> Dictionary:
	var s: Dictionary = bytes_to_var((box[1] as PackedByteArray).decompress(int(box[0]), FileAccess.COMPRESSION_ZSTD))
	for k in BULK:
		if s.has(k):
			s[k] = _unsheet(s[k])
	var lods: Array = s.get("lods", [])
	for i in range(1, lods.size(), 2):
		lods[i] = _unsheet(lods[i])
	if s.has("came"):
		_real_names(s)
	return s


## 大块的数据一样一样换成一张图（_sheet），剩下的零碎照旧。n 是这一份自己存了多少个点
static func _press(s: Dictionary, shapes: int, n: int) -> Array:
	var wide := _wide(s)
	for k in BULK:
		if not s.has(k):
			continue
		var b: PackedByteArray = s[k]
		var rows := [wide] if k == "index_data" else _rows(k, s, shapes)
		match k:
			"index_data":
				s[k] = _sheet([[b, wide, 1, 0]])
			"attribute_data":                    # 颜色、两套贴图坐标，一个点的挨着放
				var w: int = rows[0]
				var parts := []
				var c := 0
				while c < w:
					var some := 4 if c == 0 and w % 8 == 4 else 8
					parts.append([_cut(b, w, c, some), some, 1, 2 if some == 8 else 0])
					c += some
				s[k] = _sheet(parts, true)
			_:                                   # 点、法线，几个形态键就几份
				var times := rows.size() / 2 if rows.size() > 1 else 1
				var parts := []
				for q in rows.size() / times:
					var all := PackedByteArray()
					var i := 0
					for r in rows.size():
						if r % (rows.size() / times) == q:
							all.append_array(b.slice(i, i + n * rows[r]))
						i += n * rows[r]
					parts.append([all, rows[q], times, 3 if q == 0 and rows[q] == 12 else 0])
				s[k] = _sheet(parts)
	var lods: Array = s.get("lods", [])
	for i in range(1, lods.size(), 2):
		lods[i] = _sheet([[lods[i], wide, 1, 0]])
	var raw := var_to_bytes(s)
	return [raw.size(), raw.compress(FileAccess.COMPRESSION_ZSTD)]


## 三角的号一个占几个字节：点多过六万五就得四个
static func _wide(s: Dictionary) -> int:
	return 4 if int(s.vertex_count) > 65535 else 2


## 每 w 个字节里取从 c 起的 some 个
static func _cut(b: PackedByteArray, w: int, c: int, some: int) -> PackedByteArray:
	var n := b.size() / w
	var from := Image.create_from_data(w, n, false, Image.FORMAT_L8, b)
	return from.get_region(Rect2i(c, 0, some, n)).get_data()


## 几段数据收成一张图。一段是 [数据, 一个数几个字节, 几份, 是几维的小数（不是小数就 0）]，side 是摊开时挨着放、不是接着放。
## 先排每一份的第 0 个字节，再排第 1 个……这样每一行跟左边、跟上一行都最像。返回 [PNG, side, 每段 [几个字节, 几份, 挪了多少]]
static func _sheet(parts: Array, side := false) -> Array:
	var lines: Array[PackedByteArray] = []
	var notes := []
	for part: Array in parts:
		var b: PackedByteArray = part[0]
		var w: int = part[1]
		var times: int = part[2]
		var shift: Variant = _lift(b, part[3]) if part[3] > 0 else null
		notes.append([w, times, shift])
		var n := b.size() / (w * times)
		for c in w:
			var line := _cut(b, w, c, 1)
			for t in times:
				lines.append(line.slice(t * n, t * n + n))
	return [_png(lines), side, notes]


static func _unsheet(box: Array) -> PackedByteArray:
	var im := Image.new()
	im.load_png_from_buffer(box[0])
	var n := im.get_width()
	var all := im.get_data()
	var row := 0
	var parts: Array[PackedByteArray] = []
	for note: Array in box[2]:
		var w: int = note[0]
		var many: int = n * note[1]
		var woven := Image.create_empty(w, many, false, Image.FORMAT_L8)
		for c in w:
			var line := Image.create_from_data(1, many, false, Image.FORMAT_L8, all.slice(row * n, row * n + many))
			woven.blit_rect(line, Rect2i(0, 0, 1, many), Vector2i(c, 0))
			row += note[1]
		var b := woven.get_data()
		if note[2] is Vector3:
			b = (Transform3D(Basis.IDENTITY, -note[2]) * b.to_vector3_array()).to_byte_array()
		elif note[2] is Vector2:
			b = (Transform2D(0.0, -note[2]) * b.to_vector2_array()).to_byte_array()
		parts.append(b)
	if parts.size() == 1:
		return parts[0]
	if box[1]:
		var w := 0
		for note: Array in box[2]:
			w += note[0]
		var woven := Image.create_empty(w, n, false, Image.FORMAT_L8)
		var c := 0
		for q in parts.size():
			var one: int = box[2][q][0]
			woven.blit_rect(Image.create_from_data(one, n, false, Image.FORMAT_L8, parts[q]), Rect2i(0, 0, one, n), Vector2i(c, 0))
			c += one
		return woven.get_data()
	var out := PackedByteArray()
	for t: int in box[2][0][1]:
		for q in parts.size():
			var one: int = n * int(box[2][q][0])
			out.append_array(parts[q].slice(t * one, t * one + one))
	return out


## 小数的指数一变，字节就全乱了：每一维挪到两个相邻的二的整次方中间去，指数就不变了，剩下的跟整数一样整齐。
## 点都收在格子上，挪过去再挪回来一位不差；哪一维做不到就不挪
static func _lift(b: PackedByteArray, dims: int) -> Variant:
	var shift := [0.0, 0.0, 0.0]
	var n := b.size() / 4
	for d in dims:
		var lo := INF
		var hi := -INF
		for i in range(d, n, dims):
			var x := b.decode_float(i * 4)
			lo = minf(lo, x)
			hi = maxf(hi, x)
		var room := 1.0
		while room <= hi - lo:
			room *= 2.0
		var by := PackedFloat32Array([room - lo])[0]
		var moved := b.duplicate()
		var same := true
		for i in range(d, n, dims):
			moved.encode_float(i * 4, b.decode_float(i * 4) + by)
			if moved.decode_float(i * 4) - by != b.decode_float(i * 4):
				same = false
				break
		if same:
			shift[d] = by
			for i in range(d, n, dims):
				b.encode_float(i * 4, moved.decode_float(i * 4))
	return Vector3(shift[0], shift[1], shift[2]) if dims == 3 else Vector2(shift[0], shift[1])


## 一行一行的字节写成黑白 PNG。每行挑最好压的那种存法：原样、跟左边差多少、跟上一行差多少。
## PNG 自己不压（外头整包一起压 zstd，比它压得小）；校验数借引擎压 gzip、deflate 时算的那份，脚本自己算太慢
static func _png(lines: Array[PackedByteArray]) -> PackedByteArray:
	var n := lines[0].size()
	var raw := PackedByteArray()
	for y in lines.size():
		var best := PackedByteArray()
		var least := 1 << 60
		for how in (3 if y > 0 else 2):
			var line := lines[y].duplicate()
			if how == 1:
				for x in range(n - 1, 0, -1):
					line[x] = (line[x] - line[x - 1]) & 255
			elif how == 2:
				for x in n:
					line[x] = (line[x] - lines[y - 1][x]) & 255
			var size := line.compress(FileAccess.COMPRESSION_DEFLATE).size()       # 只为比大小：zstd 起步慢，一行一行试要多等二十分钟
			if size < least:
				least = size
				best = PackedByteArray([how]) + line
		raw.append_array(best)
	var z := PackedByteArray([0x78, 0x01])
	for i in range(0, raw.size(), 65535):
		var some := mini(65535, raw.size() - i)
		z.append(1 if i + some == raw.size() else 0)
		z.append_array([some & 255, some >> 8, ~some & 255, (~some >> 8) & 255])
		z.append_array(raw.slice(i, i + some))
	z.append_array(raw.compress(FileAccess.COMPRESSION_DEFLATE).slice(-4))
	var size := PackedByteArray()
	size.resize(8)
	size.encode_u32(0, n)
	size.encode_u32(4, lines.size())
	var head := size.slice(0, 4)
	head.reverse()
	var tall := size.slice(4, 8)
	tall.reverse()
	return PackedByteArray([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) \
		+ _chunk("IHDR", head + tall + PackedByteArray([8, 0, 0, 0, 0])) + _chunk("IDAT", z) + _chunk("IEND", PackedByteArray())


static func _chunk(kind: String, body: PackedByteArray) -> PackedByteArray:
	var size := PackedByteArray()
	size.resize(4)
	size.encode_u32(0, body.size())
	size.reverse()
	var b := kind.to_ascii_buffer() + body
	var sum := b.compress(FileAccess.COMPRESSION_GZIP).slice(-8, -4)
	sum.reverse()
	return size + b + sum


## 近看那份的三角改成照「头一回露面的先后」编号，挨着的三角号就挨着，好压得多。
## 台上那份里已有的点（号小于 far）是第几个露面的、本来几号另记一笔（came）；剩下的点导入时就照这个先后排的（pack_person.gd 的 _far_first）
static func _first_come(s: Dictionary, far: int) -> void:
	var wide := _wide(s)
	var idx := _numbers(s.index_data, wide)
	var to := PackedInt32Array()
	to.resize(int(s.vertex_count))
	to.fill(-1)
	var next := 0
	var rest := far
	var turn := PackedByteArray()
	var names := PackedInt32Array()
	for i in idx + PackedInt32Array(range(to.size())):       # 没有三角用的点排最后
		if to[i] >= 0:
			continue
		if i < far:
			names.append(i)
		elif i == rest:
			rest += 1
		else:
			push_error("近看那份的点没照露面的先后排")
			return
		turn.append(1 if i < far else 0)
		to[i] = next
		next += 1
	s.came = [turn, _sheet([[names.to_byte_array(), 4, 1, 0]])]
	s.index_data = _bytes(idx, to, wide)
	for i in range(1, s.lods.size(), 2):
		s.lods[i] = _bytes(_numbers(s.lods[i], wide), to, wide)


static func _real_names(s: Dictionary) -> void:
	var turn: PackedByteArray = s.came[0]
	var names := _unsheet(s.came[1]).to_int32_array()
	var wide := _wide(s)
	var real := PackedInt32Array()
	real.resize(turn.size())
	var a := 0
	var b := names.size()
	for i in turn.size():
		if turn[i]:
			real[i] = names[a]
			a += 1
		else:
			real[i] = b
			b += 1
	s.index_data = _bytes(_numbers(s.index_data, wide), real, wide)
	for i in range(1, s.lods.size(), 2):
		s.lods[i] = _bytes(_numbers(s.lods[i], wide), real, wide)
	s.erase("came")


## 三角的号读成一串整数
static func _numbers(b: PackedByteArray, wide: int) -> PackedInt32Array:
	if wide == 4:
		return b.to_int32_array()
	var n := b.size() / 2
	var full := Image.create_empty(4, n, false, Image.FORMAT_L8)
	full.blit_rect(Image.create_from_data(2, n, false, Image.FORMAT_L8, b), Rect2i(0, 0, 2, n), Vector2i.ZERO)
	return full.get_data().to_int32_array()


## 换一套号，再写回字节
static func _bytes(idx: PackedInt32Array, to: PackedInt32Array, wide: int) -> PackedByteArray:
	for i in idx.size():
		idx[i] = to[idx[i]]
	return idx.to_byte_array() if wide == 4 else _cut(idx.to_byte_array(), 4, 0, 2)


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


static func _head(all: PackedByteArray, rows: Array[int], n: int, head: int) -> PackedByteArray:
	var out := PackedByteArray()
	var at := 0
	for w in rows:
		out.append_array(all.slice(at, at + head * w))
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
