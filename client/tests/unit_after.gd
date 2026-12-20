extends SceneTree
## 结果卡的单测（不需要服务器）：godot --headless --path client -s res://tests/unit_after.gd
## 查「变了什么」那排小签：先后、正负号、属性带不带小数、没变的不出、认不得的键不出、一行字的写法。
## 卡片长什么样靠网页单机版实际看（docs/AFTER.md）。

const AfterCard := preload("res://scripts/ui/after_card.gd")
const Money := preload("res://scripts/ui/money.gd")

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _initialize() -> void:
	# 先后：三项在前，状态居中，钱和两个人之间在后；属性带一位小数，别的是整数
	var tags := AfterCard.tags({"close": 1, "mood": -3, "body": 1.2, "money": -2.0})
	check(tags.size() == 4, "四项都出")
	check(str(tags[0].text) == "体魄 +1.2" and bool(tags[0].up), "体魄在最前，带一位小数：%s" % str(tags[0]))
	check(str(tags[1].text) == "心情 −3" and not bool(tags[1].up), "掉的写减号、up 是假：%s" % str(tags[1]))
	check(str(tags[2].text) == "钱 −2 块", "钱带单位（小时候论块）：%s" % str(tags[2]))
	check(str(tags[3].text) == "亲近 +1", "亲近在最后：%s" % str(tags[3]))
	# 成年以后钱按年写（ui/money.gd）：规则里的 −2 是一年六百，零头也留着
	Money.set_age(30)
	check(str(AfterCard.tags({"money": -2.0})[0].text) == "钱 −600 块", "成年以后按年写：%s" % str(AfterCard.tags({"money": -2.0})))
	check(str(AfterCard.tags({"money": 0.5})[0].text) == "钱 +150 块", "半块是一百五：%s" % str(AfterCard.tags({"money": 0.5})))
	Money.set_age(8)
	check(AfterCard.tags({"money": 0.4}).is_empty(), "小时候不到一块的不出")
	# 属性正好是整数时不拖一个 .0
	check(str(AfterCard.tags({"mind": 2.0})[0].text) == "心智 +2", "整数分不写小数")
	# 没变的、认不得的、不是数的都不出
	check(AfterCard.tags({"mood": 0, "nope": 5, "energy": "x"}).is_empty(), "没变的和认不得的不出")
	check(AfterCard.tags(null).is_empty() and AfterCard.tags([]).is_empty(), "不是字典就是空的")
	# 一行字（没有下文的事用它带过）
	check(AfterCard.line({"mood": 2, "close": 1}) == "心情 +2 · 亲近 +1", "一行字：%s" % AfterCard.line({"mood": 2, "close": 1}))
	check(AfterCard.line({}) == "", "什么都没变就是空串")
	# 日志条目里只取自己那份
	var e := {"got": {"qing": {"mood": 2}}}
	check(AfterCard.mine(e, "qing") is Dictionary and AfterCard.mine(e, "mei") == null and AfterCard.mine({}, "qing") == null, "只取自己那份")
	# 摆得出来：页眉、选的那一项、下文、小签
	var box := VBoxContainer.new()
	root.add_child(box)
	AfterCard.build(box, {"label": "3 岁 · 立春", "text": "对门也穿着。", "got": {"qing": {"mood": 2, "close": 1}}}, "qing", "棉裤", "先去对门看TA穿没穿")
	var texts: Array = []
	_collect(box, texts)
	check("棉裤" in texts and "3 岁 · 立春" in texts and "先去对门看TA穿没穿" in texts and "对门也穿着。" in texts and "心情 +2" in texts and "亲近 +1" in texts, "卡上的字齐了：%s" % str(texts))
	if fails == 0:
		print("✓ unit_after：小签的先后和正负 / 整数不拖小数 / 没变的不出 / 一行字 / 卡上的字齐")
	quit(1 if fails > 0 else 0)


func _collect(n: Node, out: Array) -> void:
	if n is Label:
		out.append((n as Label).text)
	for c in n.get_children():
		_collect(c, out)
