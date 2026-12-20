extends SceneTree
## 对门说的话那张小纸条的单测（不需要服务器）：godot --headless --path client -s res://tests/unit_speech.gd
## 查 ui/speech.gd：哪一回算新的一句、留多久、长句怎么折（标点不落行首）、纸条不出屏幕。
## 说什么、什么时候说在服务器（server/src/pal.ts，server/test/pal.test.mjs 钉着）。docs/PAL.md。

const Speech := preload("res://scripts/ui/speech.gd")
const P := preload("res://scripts/ui/palette.gd")

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	# 新的一句：序号变了才算；刚进来手里那句不再冒；没字的不算
	check(not Speech.is_new(-1, {"n": 3, "t": "等等我，一块儿。"}), "刚进来：进来以前说的那句不再冒一回")
	check(Speech.is_new(3, {"n": 4, "t": "算我一个。"}), "序号变了是新的一句")
	check(not Speech.is_new(4, {"n": 4, "t": "算我一个。"}), "序号没变不重冒")
	check(Speech.is_new(7, {"n": 1, "t": "走，河边钓鱼。"}), "序号变小了（房间重新拉起来）照新的算")
	check(not Speech.is_new(0, {}), "没说话")
	check(not Speech.is_new(0, {"n": 1, "t": ""}), "没字不算")

	# 留多久：短的也看得完，长的不赖着
	check(Speech.seconds("来了？") >= 3.0, "三个字也留三秒")
	check(Speech.seconds("有桩事搁了好些年：棋摊下盘棋。陪我走一趟？") <= 6.5, "长句最多六秒半")
	check(Speech.seconds("有桩事搁了好些年：棋摊下盘棋。陪我走一趟？") > Speech.seconds("来了？"), "长句留得久些")

	# 折行
	var f := P.font()
	var short := Speech.lines(f, "等等我，一块儿。")
	check(short.size() == 1, "短句一行")
	var long_text := "有桩事搁了好些年：去少年宫学游泳。陪我走一趟？"
	var two := Speech.lines(f, long_text)
	check(two.size() == 2, "长句折成两行（得 %d 行）" % two.size())
	check("".join(two) == long_text, "折了不丢字")
	for l in two:
		check(not Speech.BREAKS.contains(l[0]), "标点不落在行首：「%s」" % l)
		check(f.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, Speech.FS).x <= Speech.MAX_W + 120.0, "每行不太宽：「%s」" % l)
	var plain := Speech.lines(f, "一二三四五六七八九十一二三四五六七八九十一二三四五六")
	check(plain.size() == 2 and absi(plain[0].length() - plain[1].length()) <= 1, "没有标点就对半折")
	# pal.yaml 里的每一句都摆得下（{act} 按最长的行动名算）
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	var longest := ""
	for a in content.map.actions:
		if a.get("together") != null and str(a.label).length() > longest.length():
			longest = str(a.label)
	var n := 0
	for k in content.pal.lines:
		for t in content.pal.lines[k]:
			var text := str(t).replace("{act}", longest)
			var sz := Speech.size_of(f, text)
			check(sz.x <= 760.0, "%s 这一句摆得下（%d 宽）：%s" % [k, int(sz.x), text])
			for l in Speech.lines(f, text):
				check(not Speech.BREAKS.contains(l[0]), "标点不落在行首：「%s」" % l)
			n += 1

	# 摆在哪：头顶上，不出屏幕
	var view := Rect2(0, 0, 1920, 1080)
	var size := Speech.size_of(f, "等等我，一块儿。")
	var r := Speech.rect_at(Vector2(960, 600), size, view)
	check(r.end.y <= 600.0 - Speech.TAIL + 0.5 and absf(r.get_center().x - 960.0) < 1.0, "在头顶正上方")
	var left := Speech.rect_at(Vector2(10, 600), size, view)
	check(left.position.x >= Speech.MARGIN - 0.5, "贴左边时不出屏幕")
	var top := Speech.rect_at(Vector2(960, 20), size, view)
	check(top.position.y >= Speech.MARGIN - 0.5, "贴上边时不出屏幕")
	var right := Speech.rect_at(Vector2(1900, 500), size, view, Vector2.LEFT)
	check(right.end.x <= 1900.0 - Speech.TAIL + 0.5 and right.end.x <= view.end.x - Speech.MARGIN + 0.5, "走出右边：纸条在圆的里侧")

	if fails == 0:
		print("✓ 对门说的话：新的一句才冒、留三到六秒半、长句折两行标点不落行首、pal.yaml 的 %d 句都摆得下、纸条不出屏幕" % n)
	quit(1 if fails > 0 else 0)
