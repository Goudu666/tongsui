extends RefCounted
## 人物网格的那一包（import/person.gd 导入时打的）怎么摊开。
## 引擎自己存场景是四千字节一块地压，形态键一份份差不多的点压不下去；这里整张网格一口气压（zstd），小一大半。

const KEY := &"pack"


static func squeeze(mesh: ArrayMesh) -> Array:
	var raw := var_to_bytes((mesh.get("_surfaces") as Array)[0])
	return [raw.size(), raw.compress(FileAccess.COMPRESSION_ZSTD)]


## which：near 近看的 / far 台上的。只有一份的就给那一份
static func open(pack: Dictionary, which := "near") -> ArrayMesh:
	var box: Array = pack[which] if pack.has(which) else pack.get("near", pack.get("far"))
	var m := ArrayMesh.new()
	m.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for k: String in pack.keys:
		m.add_blend_shape(k)
	m.set("_surfaces", [bytes_to_var((box[1] as PackedByteArray).decompress(int(box[0]), FileAccess.COMPRESSION_ZSTD))])
	return m
