extends RefCounted
## 自己按快门拍下的相片，存在 user://snaps/，跟收工那张（day_album.gd）分开：不会被挤掉，哪一世、闲逛时拍的都在一起。
## 每张连底片（photo_rig3d 的 frame() 加上地点、钟点、天气、姿势）一起记，往后还洗得出大图。
##   index.json：[{ f 文件名, map 图, season, minute, weather, stage, ch 第几章, turn, line 哪条人生线, life 第几世, cap 题字, label 「11 岁 · 立秋」, vista 取景点, film 底片 }]
## 只在这台设备上，不上传。

const ROOT := "user://snaps"
const MOST := 160        ## 最多留几张，再多先丢最早的
const SIZE := Vector2i(1600, 900)
const SEASONS := ["spring", "summer", "autumn", "winter"]

static var root := ROOT               ## 单测换个地方存
static var _tex: Dictionary = {}
static var _all: Array = []
static var _read := false


static func all() -> Array:
	if not _read:
		_read = true
		var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(root + "/index.json")) if FileAccess.file_exists(root + "/index.json") else null
		_all = got.filter(func(p: Variant) -> bool: return p is Dictionary and p.has("f") and p.has("map")) if got is Array else []
	return _all


## 这一世自己拍的
static func of_life(line: String, nth: int) -> Array:
	return all().filter(func(p: Dictionary) -> bool: return line != "" and str(p.get("line", "")) == line and int(p.get("life", 0)) == nth)


## 某个地方某个季节最近的一张；没有是空的
static func latest(map: String, season: String) -> Dictionary:
	var a := all()
	for i in range(a.size() - 1, -1, -1):
		if str(a[i].map) == map and str(a[i].get("season", "")) == season:
			return a[i]
	return {}


## 存一张，还回那条记录；没存成是空的
static func keep(img: Image, what: Dictionary) -> Dictionary:
	if img == null or img.is_empty():
		return {}
	DirAccess.make_dir_recursive_absolute(root)
	var small := img
	if img.get_size() != SIZE:
		small = img.duplicate()
		small.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	var name := "s%d_%03d.jpg" % [int(Time.get_unix_time_from_system()), Time.get_ticks_msec() % 1000]
	if small.save_jpg(root + "/" + name, 0.88) != OK:
		return {}
	var p := what.duplicate(true)
	p.f = name
	all().append(p)
	while _all.size() > MOST:
		_erase(_all.pop_front())
	_write()
	return p


static func drop(p: Dictionary) -> void:
	for i in all().size():
		if _all[i].f == p.get("f"):
			_erase(_all.pop_at(i))
			_write()
			return


static func texture(p: Dictionary) -> Texture2D:
	var path := root + "/" + str(p.f)
	if not _tex.has(path):
		var img := Image.load_from_file(path) if FileAccess.file_exists(path) else null
		if img != null:
			img.generate_mipmaps()
		_tex[path] = ImageTexture.create_from_image(img) if img != null else null
	return _tex[path]


static func _erase(p: Dictionary) -> void:
	_tex.erase(root + "/" + str(p.f))
	DirAccess.remove_absolute(root + "/" + str(p.f))


static func _write() -> void:
	var f := FileAccess.open(root + "/index.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_all))


static func forget() -> void:
	_all = []
	_tex.clear()
	_read = false
