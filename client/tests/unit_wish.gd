extends SceneTree
## 心愿的单测（不需要服务器）：godot --headless --path client -s res://tests/unit_wish.gd
## 查 ui/wish_card.gd：几桩的写法、纸带上「了了几桩」、收工页那两句、一生小结那一行、两张卡上摆了哪些字。
## 规则在服务器（server/src/wish.ts，server/test/wish.test.mjs 钉着）。docs/WISH.md。

const Wish := preload("res://scripts/ui/wish_card.gd")
const DayCard := preload("res://scripts/ui/day_card.gd")
const GoalRow := preload("res://scripts/ui/goal_row.gd")

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func eq(got: String, want: String, what: String) -> void:
	check(got == want, "%s：要「%s」，得「%s」" % [what, want, got])


## 卡上所有的字，按摆的先后
func texts(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		if c is Label and c.text != "":
			out.append(c.text)
		out.append_array(texts(c))
	return out


func _initialize() -> void:
	# 几桩：十以内写汉字，两不写二
	eq(Wish.count(1), "一桩", "一桩")
	eq(Wish.count(2), "两桩", "两桩不写二桩")
	eq(Wish.count(5), "五桩", "五桩")
	eq(Wish.count(12), "12桩", "十以上写数字")

	# 纸带：了了几桩
	var tape := {"id": "wish", "wish": true, "done": 1, "lines": [{"id": "a", "ok": true}, {"id": "b"}, {"id": "c"}]}
	eq(Wish.tally(tape), "了了 1 / 3 桩", "纸带色条上那一行")
	tape.done = 3
	eq(Wish.tally(tape), "3 桩都了了", "都了了")
	eq(Wish.tally(null), "", "没有就是空的")
	# 对门那头：TA 的纸带就是心愿，或者挂在 TA 那道关上
	check(Wish.of(tape) == tape, "纸带摆的就是心愿")
	check(Wish.of({"id": "m_evening", "wishes": tape}) == tape, "挂在关口上的")
	check(Wish.of({"id": "m_evening"}).is_empty() and Wish.of(null).is_empty(), "没有心愿是空的")

	# 收工页：没有期限，不说来不来得及
	var g := {"title": "心愿", "wish": true, "line": "跟合唱队唱一回整的", "unit": "回", "have0": 0, "have": 1, "need": 2, "ok": false, "turns": 0}
	eq(DayCard.pace_text(g), "今天去了一回，还差 1 回。", "今天去了")
	eq(DayCard.goal_line(g), "心愿「跟合唱队唱一回整的」还差 1 回", "对门那一行")
	g.have0 = 1
	eq(DayCard.pace_text(g), "还差 1 回。今天没顾上。", "今天没去")
	g["crossed"] = ["把那本书看完"]
	eq(DayCard.pace_text(g), "接下来是这一桩，还差 1 回。", "今天了了别的：不说没顾上")
	eq(DayCard.crossed_text(g), "今天了了：把那本书看完。", "心愿叫了了")
	eq(DayCard.crossed_text({"crossed": ["攒够首付"]}), "今天够上了：攒够首付。", "关口照旧叫够上")
	g.erase("crossed")
	g.have = 2
	g.ok = true
	eq(DayCard.pace_text(g), "这一桩了了。", "了了")
	eq(DayCard.goal_line(g), "心愿「跟合唱队唱一回整的」了了", "对门那一行：了了")
	check(not DayCard.pace_text(g).contains("日子"), "心愿不数日子")

	# 一生小结那两行
	var defs := [
		{"id": "tea", "title": "跟对门去茶社听一回整的", "pair": true, "left": "茶社那一场，没听到散"},
		{"id": "book", "title": "把那本书看完", "left": "那本书，书签还夹在中间"},
		{"id": "lake", "title": "绕着湖走一整圈", "left": "那个湖，到了也没走圆"},
	]
	var sum := Wish.summary([{"id": "lake", "n": 3, "done": 71}, {"id": "book", "n": 1}, {"id": "tea", "n": 0}, {"id": "gone", "n": 0}], defs)
	check(sum.done == ["绕着湖走一整圈"] and sum.left == ["把那本书看完", "跟对门去茶社听一回整的"], "了了的、没了的各归各；内容里删掉的不算：%s" % str(sum))
	eq(Wish.summary_text(sum), "三桩，了了一桩", "小结头一行")
	eq(Wish.summary_note(sum), "茶社那一场，没听到散", "第二行先挑和对门的那桩")
	var one := Wish.summary([{"id": "lake", "n": 0}, {"id": "book", "n": 1}], defs)
	eq(Wish.summary_text(one), "两桩，都没来得及", "一桩都没了")
	eq(Wish.summary_note(one), "那个湖，到了也没走圆", "没有和对门的就是头一桩")
	var all := Wish.summary([{"id": "lake", "n": 3, "done": 66}], defs)
	eq(Wish.summary_text(all), "一桩都了了", "都了了")
	eq(Wish.summary_note(all), "", "都了了就没有第二行")
	eq(Wish.summary_text(Wish.summary(null, defs)), "", "没活到那个岁数：空的")
	eq(Wish.summary_text(Wish.summary([], null)), "", "旧内容：空的")

	# 发心愿的那张卡
	var fresh := [
		{"id": "tea", "title": "跟对门去茶社听一回整的", "from": "回回听到一半，不是你有事就是对门有事。"},
		{"id": "book", "title": "把那本书看完", "from": "有本书，书签在中间夹了二十年。"},
		{"id": "lake", "title": "绕着湖走一整圈", "from": "那个湖，你从来只走到一半。"},
	]
	var draw := {"kind": "wish", "age": 60, "label": "60 岁", "text": "青心里还搁着三桩事。", "wish": {"role": "qing", "new": fresh, "count": [0, 3]}}
	check(Wish.mine(draw, "qing") and not Wish.mine(draw, "mei"), "这一条是谁的")
	check(not Wish.is_done(draw), "头一回发的不是「了了」")
	var box := VBoxContainer.new()
	Wish.build(box, draw, "qing")
	var t := texts(box)
	check(t.has("六十了。心里还搁着三桩事。"), "头一句：%s" % str(t))
	for it in fresh:
		check(t.has(it.title) and t.has(it.from), "卡上写着这一桩和它从哪儿来：%s" % it.title)
	check(t.find(fresh[0].title) < t.find(fresh[0].from) and t.find(fresh[0].from) < t.find(fresh[1].title), "一桩一桩排下来")
	box.free()
	eq(Wish.draw_text(65, 3), "心里还搁着三桩事。", "旧存档补发的不写「六十了」")

	# 了了一桩的那张卡
	var done := {"kind": "wish", "age": 66, "label": "66 岁", "text": "那本书翻到最后一页。书签拿出来，搁在窗台上。", "wish": {"role": "qing", "id": "book", "title": "把那本书看完", "count": [1, 4], "new": [fresh[2]]}}
	check(Wish.is_done(done), "这一条是了了一桩")
	var box2 := VBoxContainer.new()
	Wish.build(box2, done, "qing")
	var t2 := texts(box2)
	check(t2.has("了了一桩：把那本书看完") and t2.has(str(done.text)), "哪一桩、那一句：%s" % str(t2))
	check(t2.has("心里的事，了了 1 / 4 桩。"), "了了几桩")
	check(t2.has("心里又冒出一桩。") and t2.has("绕着湖走一整圈"), "新冒出来的那桩")
	check(not t2.has("六十了。心里还搁着一桩事。"), "不是发心愿的那张")
	box2.free()
	# 满了以后了了的：不写「又冒出一桩」
	var last := {"kind": "wish", "age": 78, "text": "x", "wish": {"role": "qing", "id": "book", "title": "把那本书看完", "count": [5, 5]}}
	var box3 := VBoxContainer.new()
	Wish.build(box3, last, "qing")
	check(not texts(box3).has("心里又冒出一桩。"), "满了就不再冒")
	box3.free()

	# 点开纸带的那一行：小字是去哪儿做，不带「看」；了了写「了了」
	var row := {"id": "tea", "text": "跟对门去茶社听一回整的", "by": "和对门 · 茶社", "unit": "回", "have": 1, "need": 2, "ok": false, "from": "x"}
	eq(GoalRow.by_text(row), "和对门 · 茶社", "心愿的线：去哪儿做")
	row.ok = true
	eq(GoalRow.by_text(row), "和对门 · 茶社  了了", "了了")

	if fails == 0:
		print("✓ 心愿：几桩的写法 / 纸带上了了几桩 / 收工页不数日子 / 一生小结那一行 / 发心愿和了了一桩两张卡")
	quit(1 if fails > 0 else 0)
