extends SceneTree
## 导入好的贴图再压紧一遍，一个像素都不变：
##   godot --headless --path client -s "$PWD/tools/ci/squeeze_textures.gd"
## Basis 贴图（compress/mode=4）里头每一级都裹着一层 zstd，引擎导入时用的是最省事的那一档；这里拆开用 19 档重压，小百分之六。
## 出安装包、网页版之前跑。压过的在旁边记一笔（.squeezed），下回不再压；引擎认货的 .md5 一起改，不然它以为坏了要重导。

const HOME := "res://.godot/imported/"
const KTX := [0xAB, 0x4B, 0x54, 0x58, 0x20, 0x32, 0x30, 0xBB]
const ZSTD := 2

var _files: PackedStringArray = []
var _saved: Array[int] = []


func _initialize() -> void:
	for f in DirAccess.get_files_at(HOME):
		if f.ends_with(".ctex"):
			_files.append(f)
	_saved.resize(_files.size())
	_saved.fill(-1)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_one, _files.size()))
	var sum := 0
	var many := 0
	for n in _saved:
		if n >= 0:
			many += 1
			sum += n
	print("✓ 贴图重压：%d 张，省下 %.1f MB" % [many, sum / 1e6])
	quit()


func _one(i: int) -> void:
	var path := HOME + _files[i]
	var mark := path.get_basename() + ".squeezed"
	if FileAccess.file_exists(mark) and FileAccess.get_file_as_string(mark) == FileAccess.get_md5(path):
		return
	var b := FileAccess.get_file_as_bytes(path)
	var tight := squeeze(b)
	if tight.is_empty():
		return
	if tight.size() < b.size():
		var was := FileAccess.get_md5(path)
		FileAccess.open(path, FileAccess.WRITE).store_buffer(tight)
		var note := path.get_basename() + ".md5"
		var text := FileAccess.get_file_as_string(note)
		FileAccess.open(note, FileAccess.WRITE).store_string(text.replace(was, FileAccess.get_md5(path)))
	FileAccess.open(mark, FileAccess.WRITE).store_string(FileAccess.get_md5(path))
	_saved[i] = maxi(0, b.size() - tight.size())


## 不是这种贴图就返回空的。文件：56 字节的头（第 52 字节起记着后头多长），4 字节格式，再一整个 KTX2
static func squeeze(b: PackedByteArray) -> PackedByteArray:
	var at := 60
	if b.size() < at + 104 or b.slice(0, 4).get_string_from_ascii() != "GST2" or Array(b.slice(at, at + 8)) != KTX:
		return PackedByteArray()
	var levels := maxi(1, b.decode_u32(at + 40))
	if b.decode_u32(at + 44) != ZSTD:
		return PackedByteArray()
	var first := b.size() - at
	var rows: Array = []
	for i in levels:
		var row := at + 80 + i * 24
		rows.append([b.decode_u64(row), b.decode_u64(row + 8), b.decode_u64(row + 16)])
		first = mini(first, rows[i][0])
	var out := b.slice(0, at + first)
	for i in range(levels - 1, -1, -1):                 # KTX2 规定小的在前
		var body := b.slice(at + rows[i][0], at + rows[i][0] + rows[i][1])
		var raw := body.decompress(rows[i][2], FileAccess.COMPRESSION_ZSTD)
		if raw.size() != rows[i][2]:
			return PackedByteArray()
		var again := raw.compress(FileAccess.COMPRESSION_ZSTD)
		if again.size() < body.size():
			body = again
		var row := at + 80 + i * 24
		out.encode_u64(row, out.size() - at)
		out.encode_u64(row + 8, body.size())
		out.append_array(body)
	out.encode_u32(52, out.size() - 56)
	return out
