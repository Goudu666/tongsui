extends RefCounted
## 这一世攒下来的相片：收工的卡上贴过的（day_snap.gd）存进 user://album/<人生线>_<第几世>/，人生长卷（life_scroll.gd）照着贴回去。
## 一章最多留 PER 张，留要紧的（在一起的 > 做事的 > 站着的）；一台设备最多留 LIVES 世，再多就丢最早的那一世。
## 只在这台设备上，不上传。换了设备、跑平面画面的没有相片，长卷照旧贴每章那一张画。
##   index.json：[{ f 文件名, ch 第几章, turn 第几个日子, worth 要紧几分, label 「11 岁 · 立秋」 }]

const ROOT := "user://album"
const PER := 3            ## 正过着的这一章先都留着：章末要摆几天出来挑（duet/keep_ui.gd），过完了再收成这么几张
const MOST := 24          ## 一章最长也就这么多个日子
const LIVES := 6
const SIZE := Vector2i(800, 450)

static var line := ""        ## 现在在哪条人生线里（main.gd 收到快照时写）
static var held: Dictionary = {}  ## 「留一天」摆出来过的那些日子（turn → 是不是我留的那天）：不丢，走到最后要翻开对着看
static var _tex: Dictionary = {}  ## 读过的相片。要攥在手里：画完之前放掉，画出来是一块白


static func dir(life: Dictionary) -> String:
	return _dir(line, int(life.get("life", 1)))


static func _dir(on: String, nth: int) -> String:
	return "%s/%s_%d" % [ROOT, on.validate_filename(), nth] if on != "" else ""


static func list(life: Dictionary) -> Array:
	return _list(dir(life))


static func _list(at: String) -> Array:
	if at == "" or not FileAccess.file_exists(at + "/index.json"):
		return []
	var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(at + "/index.json"))
	return got.filter(func(p: Variant) -> bool: return p is Dictionary and p.has("f") and p.has("ch")) if got is Array else []


## 存一张。同一个日子再来（重连、重放）换掉旧的
static func keep(life: Dictionary, img: Image, ch: int, turn: int, worth: int, label: String) -> void:
	var at := dir(life)
	if at == "" or img == null or img.is_empty():
		return
	if not DirAccess.dir_exists_absolute(at):
		_make_room()
		DirAccess.make_dir_recursive_absolute(at)
	if img.get_size() != SIZE:
		img.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	var name := "t%04d.jpg" % turn
	if img.save_jpg(at + "/" + name, 0.84) != OK:
		return
	_tex.erase(at + "/" + name)
	var all := list(life).filter(func(p: Dictionary) -> bool: return str(p.f) != name)
	all.append({"f": name, "ch": ch, "turn": turn, "worth": worth, "label": label})
	for p in over(all):
		all.erase(p)
		DirAccess.remove_absolute(at + "/" + str(p.f))
	var f := FileAccess.open(at + "/index.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(all))


## 一章里多出来的那几张：先丢不要紧的；一样要紧，丢挨得最近的（留下来的在这一章里散得开）
static func over(all: Array) -> Array:
	var out: Array = []
	var chapters := {}
	for p in all:
		chapters.get_or_add(int(p.ch), []).append(p)
	var now: int = chapters.keys().max() if not chapters.is_empty() else 0
	for ch in chapters:
		var mine: Array = chapters[ch]
		mine.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.turn) < int(b.turn))
		while mine.size() > (MOST if ch == now else PER) and mine.any(func(p: Dictionary) -> bool: return not held.has(int(p.turn))):
			var least := INF
			var drop := 0
			for i in mine.size():
				if held.has(int(mine[i].turn)):
					continue
				var gap := 1000.0
				if i > 0:
					gap = minf(gap, float(mine[i].turn) - float(mine[i - 1].turn))
				if i < mine.size() - 1:
					gap = minf(gap, float(mine[i + 1].turn) - float(mine[i].turn))
				var score := float(mine[i].worth) * 10000.0 + gap
				if score < least:
					least = score
					drop = i
			out.append(mine.pop_at(drop))
	return out


## 随便哪条线（还没进去的也行）最近一天的那张；没有就是 null
static func latest(on: String, nth: int) -> Texture2D:
	var all := _list(_dir(on, nth))
	if all.is_empty():
		return null
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("turn", 0)) > int(b.get("turn", 0)))
	return _load(_dir(on, nth) + "/" + str(all[0].f))


static func texture(life: Dictionary, p: Dictionary) -> Texture2D:
	return _load(dir(life) + "/" + str(p.f))


static func _load(path: String) -> Texture2D:
	if not _tex.has(path):
		var img := Image.load_from_file(path) if FileAccess.file_exists(path) else null
		if img != null:
			img.generate_mipmaps()
		_tex[path] = ImageTexture.create_from_image(img) if img != null else null
	return _tex[path]


## 给新的一世腾地方：最久没动过的那一世整个拿掉
static func _make_room() -> void:
	if not DirAccess.dir_exists_absolute(ROOT):
		return
	var lives: Array = []
	for d in DirAccess.get_directories_at(ROOT):
		lives.append([FileAccess.get_modified_time("%s/%s/index.json" % [ROOT, d]), d])
	lives.sort()
	while lives.size() >= LIVES:
		var old := "%s/%s" % [ROOT, lives.pop_front()[1]]
		for f in DirAccess.get_files_at(old):
			DirAccess.remove_absolute(old + "/" + f)
		DirAccess.remove_absolute(old)
