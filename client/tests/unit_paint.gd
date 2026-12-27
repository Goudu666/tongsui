extends SceneTree
## 画画的成品（scripts/pursuit/paint_art.gd）里不用显卡就能查的那几条：每件东西落在什么画材上、手艺怎么算、画的是谁、
## 内容里写的 tag 和坐着的人都认得、没有显卡时安安静静给空。画出来好不好看用 tools/shots/paint.gd 看。
const Art := preload("res://scripts/pursuit/paint_art.gd")
const Ink := preload("res://scripts/ui/ink_art.gd")
const Keepsake := preload("res://scripts/pursuit/keepsake.gd")
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
var bad := 0


class FakeMain extends Node:
	var life := {"life": 2}


func _initialize() -> void:
	_run()


func ok(yes: bool, what: String) -> void:
	if not yes:
		bad += 1
		printerr("✗ ", what)


func _run() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	var paint: Dictionary = (raw.pursuits.list as Array).filter(func(k: Dictionary) -> bool: return k.id == "paint")[0]
	var n := 0
	for way: Dictionary in paint.ways:
		for m: Dictionary in way.makes:
			n += 1
			ok(Art.MEDIUM.has(str(m.get("tag", ""))), "%s 的 tag「%s」不认得，会按水彩画" % [m.id, m.get("tag", "")])
			var who := Art.sitter_of({"id": n, "m": m.id})
			ok(who in ["", "ta", "me"] or Stage3D.FOLK_LOOK.has(who), "%s 画的「%s」没有这个街坊" % [m.id, who])
	# 照的相（过日子那条线的拍照）：tag 都是相纸，坐着的人都认得，照人的竖着
	var photo: Dictionary = (raw.pursuits.list as Array).filter(func(k: Dictionary) -> bool: return k.id == "photo")[0]
	var ids := {}
	for way: Dictionary in photo.ways:
		for m: Dictionary in way.makes:
			ids[m.id] = true
			if m.get("keep", true) == false:
				continue
			n += 1
			var w := {"id": n, "m": m.id, "tag": m.get("tag", "")}
			ok(Art.is_photo(w), "照片 %s 的 tag「%s」不是相纸" % [m.id, m.get("tag", "")])
			var who := Art.sitter_of(w)
			ok(who in ["", "ta", "me"] or Stage3D.FOLK_LOOK.has(who), "%s 照的「%s」没有这个街坊" % [m.id, who])
	for k: String in Art.POSED:
		ok(ids.has(k), "坐着照的「%s」内容里没有了" % k)
	ok(not Art.is_photo({"m": "ta", "tag": "portrait"}), "画的像不是照片")
	# 写的字（ui/ink_art.gd）：进作品单子的每一张都知道写什么、写在什么上头；三种毛笔字里都有这些字；春联上下联一样长
	var ink: Dictionary = (raw.pursuits.list as Array).filter(func(k: Dictionary) -> bool: return k.id == "ink")[0]
	var faces: Array = ["kai", "xing", "cao"].map(func(f: String) -> Font: return load(Ink.FACES % f))
	for way: Dictionary in ink.ways:
		for m: Dictionary in way.makes:
			if m.get("keep", true) == false:
				continue
			ok(Ink.SIZE.has(str(m.get("tag", ""))), "%s 写在「%s」上头，不认得" % [m.id, m.get("tag", "")])
			ok(Art.size_of({"p": "ink", "tag": m.tag}) == Ink.SIZE[m.tag], "%s 的卡跟纸一样大" % m.id)
			for i in m.ink.size():
				var say: String = Ink.text_of(raw, {"id": i, "p": "ink", "m": m.id})
				ok(say == str(m.ink[i]), "%s 第 %d 张写的是「%s」" % [m.id, i, m.ink[i]])
				if m.tag == "couplet":
					var bits := say.split("|")
					ok(bits.size() == 3 and bits[0].length() == bits[1].length(), "%s 上下联不一样长" % say)
				for ch in say.replace("|", ""):
					for f: Font in faces:
						ok(f.has_char(ch.unicode_at(0)), "毛笔字里没有「%s」" % ch)
	# 隔几年回同一个地方照的：和头一张并排，只认自己照的、同一处的
	var spot := func(id: int, m: String, by: String, age: int) -> Dictionary: return {"id": id, "p": "photo", "m": m, "by": by, "age": age, "tag": "photo"}
	var roll := [spot.call(1, "place", "mei", 18), spot.call(2, "place", "qing", 20), spot.call(3, "placeone", "qing", 21), spot.call(4, "roll", "qing", 12)]
	ok(int(Art.before(roll, spot.call(5, "placefive", "qing", 25)).get("id", 0)) == 2, "五年那张和自己头一张并排")
	ok(Art.before(roll, spot.call(2, "place", "qing", 20)).is_empty() and Art.before(roll, spot.call(6, "roll", "qing", 30)).is_empty(), "头一张、别处照的不并排")
	for id: String in Art.SAME_SPOT:
		ok((photo.ways as Array).any(func(k: Dictionary) -> bool: return (k.makes as Array).any(func(x: Dictionary) -> bool: return x.id == id)), "SAME_SPOT 里的 %s 内容里没有" % id)
	ok(Art.skill_of({"q": 20}) == 0.0 and Art.skill_of({"q": 95}) == 1.0, "手艺在 0 到 1 之间")
	ok(Art.skill_of({"q": 40}) < Art.skill_of({"q": 70}), "分数高的手更稳")
	ok(Art.size_of({"m": "ta"}) == Art.TALL and Art.size_of({"m": "dusk"}) == Art.WIDE, "画人竖着，画景横着")
	for age in [5, 15, 25, 45, 75]:
		ok(Art._stock({"age": age}) != null, "%d 岁有现成的底子" % age)
	# 回来找人的那件（keepsake.gd）：书画得出书皮，越老越旧；画没有照片也不空着
	var read: Dictionary = (raw.pursuits.list as Array).filter(func(k: Dictionary) -> bool: return k.id == "read")[0]
	var books := 0
	for way: Dictionary in read.ways:
		for m: Dictionary in way.makes:
			var c := Keepsake.cover({"id": 7, "p": "read", "m": m.id, "tag": m.get("tag", ""), "title": m.title, "age": 10}, 60)
			ok(c != null and c.custom_minimum_size.x > 100, "%s 画不出样子" % m.id)
			if c.is_book():
				books += 1
				var fresh := Keepsake.cover({"id": 7, "p": "read", "tag": m.tag, "title": m.title, "age": 10}, 12)
				ok(c.worn() > fresh.worn(), "《%s》五十年后还是新的" % m.title)
				fresh.free()
			c.free()
	ok(books >= 20, "认得出是书的只有 %d 本" % books)
	# 老对手那一页账、自己写的条子（server/src/sport_back.ts）：是一页纸，不是书，回数多得画不下也不出错
	for p: Dictionary in [{"p": "pingpong", "tag": "foe", "title": "小葵", "age": 9, "won": [140, 0]}, {"p": "run", "tag": "cup", "title": "头一个马拉松", "age": 20}]:
		var slip := Keepsake.cover(p, 60)
		ok(slip != null and not slip.is_book() and slip.custom_minimum_size.x > 100, "%s 画不出样子" % p.title)
		root.add_child(slip)
		await process_frame
		slip.free()
	# 上辈子的：书是旧的；画认的是那一世存下的那张，没记是哪一张的老存档不去找
	var old := Keepsake.cover({"id": 7, "p": "read", "m": "across", "tag": "mybook", "title": "《河对岸》", "age": 40, "life": 1}, 10)
	ok(old.worn() == 1.0 and old._title() == "河对岸", "上辈子的书该是旧的，书皮上不印书名号")
	old.free()
	var fake := FakeMain.new()
	root.add_child(fake)
	var was: String = Art.DayAlbum.line
	Art.DayAlbum.line = "x"
	ok(Art.path_of(fake, {"id": 5, "life": 1}).ends_with("x_1/5.jpg") and Art.path_of(fake, {"id": 5}).ends_with("x_2/5.jpg") and Art.path_of(fake, {"life": 1}) == "", "上辈子的画到上一世那格里找")
	Art.DayAlbum.line = was
	fake.free()
	var box := VBoxContainer.new()
	root.add_child(box)
	Keepsake.beside(box, "自己那张", 40, "正文", {"id": 3, "p": "paint", "m": "dusk", "tag": "water", "title": "天擦黑", "age": 12}, 45)
	ok(box.get_child_count() == 1 and box.get_combined_minimum_size().x < 1400, "画和正文并排放得下")
	box.free()
	var host := Node.new()
	root.add_child(host)
	await process_frame
	ok(await Art.make(host, {"id": 1, "m": "dusk", "tag": "water"}) == null, "没有显卡给空，不报错")
	if bad == 0:
		print("✓ 画出来的画：%d 样东西的画材和坐着的人都认得" % n)
	quit(1 if bad else 0)
