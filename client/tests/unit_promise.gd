extends SceneTree
## 拉钩在界面上的那几样（不需要服务器）：godot --headless --path client -s res://tests/unit_promise.gd
## 查的是字对不对、卡摆不摆得出来、长卷把拉钩和兑钩接成一根线。画得好不好看靠 tools/shots/scroll.gd 和实机。

const Card := preload("res://scripts/ui/promise_card.gd")
const LifeScroll := preload("res://scripts/ui/life_scroll.gd")
const Op := preload("res://scripts/net/protocol.gd")

var fails := 0
var picked: Array = []


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _offer(q: Variant, m: Variant) -> Dictionary:
	return {"stage": "childhood", "left": 3, "pick": {"qing": q, "mei": m}, "list": [
		{"id": "sea", "title": "去看一回海", "text": "长大了，一块儿去看一回海。", "how": "三十岁以前，两个人都到过海边", "due": 30, "by": true},
		{"id": "door", "title": "一直住对门", "text": "长大了谁也不搬走，还住对门。", "how": "三十岁那年，两个人都还住在楼里", "due": 30, "by": false},
	]}


func _entry(turn: int, age: int, state: String, text: String) -> Dictionary:
	return {"turn": turn, "age": age, "label": "%d 岁" % age, "kind": "promise", "minute": 400, "events": {"qing": null, "mei": null}, "choices": {"qing": null, "mei": null}, "shadow": [], "resonance": null, "text": text,
		"promise": {"id": "sea", "title": "去看一回海", "state": state, "due": 30, "by": true, "made": 8}}


func _labels(n: Node, out: Array) -> Array:
	for ch in n.get_children():
		if ch is Label:
			out.append(str(ch.text))
		_labels(ch, out)
	return out


func _buttons(n: Node, out: Array) -> Array:
	for ch in n.get_children():
		if ch is Button:
			out.append(ch)
		_buttons(ch, out)
	return out


func _initialize() -> void:
	check(Op.PROMISE == 34, "消息号和服务器一个数")
	# 岁数写汉字
	check(Card.age_text(8) == "八" and Card.age_text(18) == "十八" and Card.age_text(24) == "二十四" and Card.age_text(30) == "三十" and Card.age_text(70) == "七十", "岁数写汉字")
	check(Card.due_text(30, true) == "三十岁以前" and Card.due_text(18, false) == "十八岁那年", "什么时候看")
	check(Card.left_text(3) == "还摆 3 个日子" and Card.left_text(1) == "就今天了", "还摆几个日子")
	# WORLD 里没有 promise（旧服务器）、promise 是 null、offer 是 null：都当没有
	check(Card.offer_of({}).is_empty() and Card.offer_of({"promise": null}).is_empty() and Card.offer_of({"promise": {"offer": null, "open": []}}).is_empty(), "没有钩就是空的")
	check(Card.open_of({}).is_empty() and Card.open_of({"promise": {"offer": null, "open": [{"id": "sea"}]}}).size() == 1, "拉上了的钩")
	# 小签上的字、卡底下那一句
	check(Card.tag_text(_offer(null, null), "qing", "mei", "阿蘅") == "拉个钩", "谁也没伸手")
	check(Card.tag_text(_offer("sea", null), "qing", "mei", "阿蘅") == "等阿蘅接", "我伸了手")
	check(Card.tag_text(_offer(null, "door"), "qing", "mei", "阿蘅") == "阿蘅伸了手", "TA 伸了手")
	check(Card.tag_text(_offer("sea", "door"), "qing", "mei", "阿蘅") == "阿蘅伸了手", "伸的不是一个：提醒的是 TA 那个")
	check(Card.state_text(_offer(null, "door"), "qing", "mei", "阿蘅").contains("一直住对门"), "TA 伸的是哪一个写出来")
	check(Card.state_text(_offer("sea", "door"), "qing", "mei", "阿蘅").contains("不是一个"), "伸的不是一个")
	check(Card.asked_text(_offer(null, "sea"), "mei", "阿蘅") == "阿蘅伸出了小拇指：去看一回海", "提示条")
	# 挑钩的卡：一个钩一张票，点哪张发哪个；点自己伸着的那张是收回去
	var box := VBoxContainer.new()
	root.add_child(box)
	Card.build_offer(box, _offer("sea", "door"), "qing", "mei", "阿蘅", func(id: String): picked.append(id), func(): picked.append("close"))
	var bs := _buttons(box, [])
	check(bs.size() == 3, "两个钩两张票，加一个「先这样」")
	bs[0].pressed.emit()
	bs[1].pressed.emit()
	bs[2].pressed.emit()
	check(picked == ["", "door", "close"], "点自己伸着的是收回去，点另一个是改伸那个：%s" % str(picked))
	var words := _labels(box, [])
	check(words.has("你伸了手") and words.has("阿蘅伸了手"), "谁伸了哪个，票上有小签")
	check(words.has("三十岁以前，两个人都到过海边"), "怎么算兑上写在票上")
	check(words.has("「长大了，一块儿去看一回海。」"), "拉钩时说的那句")
	for b in bs:
		check(b.custom_minimum_size.y >= 88.0 or b.text != "", "票够高，手指按得着")
	box.queue_free()
	# 三张卡
	for st in [["made", "拉了钩：去看一回海", "三十岁以前兑上就算数。兑没兑上，长卷上都记一笔。"], ["kept", "兑上了：去看一回海", "八岁那年拉的钩。"], ["missed", "没兑上：去看一回海", "八岁那年拉的钩。"]]:
		var e := _entry(20, 8, str(st[0]), "一句话。")
		check(Card.head_text(e) == st[1], "%s 的抬头" % st[0])
		check(Card.foot_text(e) == st[2], "%s 的落款：%s" % [st[0], Card.foot_text(e)])
		var card := VBoxContainer.new()
		root.add_child(card)
		Card.build(card, e)
		var got := _labels(card, [])
		check(got.has(st[1]) and got.has("「一句话。」" if st[0] == "made" else "一句话。"), "%s 的卡摆得出来" % st[0])
		card.queue_free()
	# 点开纸带：拉上了的钩一个一行
	var open := VBoxContainer.new()
	root.add_child(open)
	Card.build_open(open, [])
	check(open.get_child_count() == 0, "没有就什么都不摆")
	Card.build_open(open, [{"id": "sea", "title": "去看一回海", "how": "三十岁以前，两个人都到过海边", "due": 30, "by": true, "made": 8}])
	check(_labels(open, []).has("去看一回海") and _labels(open, []).has("拉过的钩"), "拉过的钩")
	# 名字那个 Label 在横排里不能折行：折行的字收到最窄，实机上是一个字一行压在说明上
	for row in open.get_children():
		for l in row.get_children():
			if l is Label and l.text == "去看一回海":
				check(l.autowrap_mode == TextServer.AUTOWRAP_OFF, "拉过的钩：名字不折行")
	open.queue_free()
	# 长卷：拉钩那条和兑钩那条接成一根线；没兑上的、还开着的也各是一根
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	var log: Array = []
	for t in 74:
		log.append({"turn": t, "age": 3, "kind": "day", "minute": null, "text": ""})
	log.append(_entry(20, 8, "made", "长大了，一块儿去看一回海。"))
	log.append(_entry(55, 25, "kept", "两双鞋并排搁在沙滩上。"))
	var door_made := _entry(22, 8, "made", "还住对门。")
	door_made.promise.id = "door"
	door_made.promise.title = "一直住对门"
	var door_missed := _entry(60, 30, "missed", "钥匙压在信箱底下。")
	door_missed.promise.id = "door"
	var sash := _entry(40, 14, "made", "红腰带。")
	sash.promise.id = "sash"
	log.append(door_made)
	log.append(door_missed)
	log.append(sash)
	log.append({"turn": 61, "age": 33, "kind": "promise", "text": "半截日志：没有拉钩那条", "promise": {"id": "ghost", "state": "kept"}})
	var life := {"log": log, "bond": {"close": 50.0, "sync": 20.0}, "memories": [],
		"persons": {"qing": {"name": "小满", "alive": true}, "mei": {"name": "阿蘅", "alive": true}},
		"ending": {"pair": str(content.endings.pair[0].id), "lives": {"qing": str(content.endings.lives[0].id), "mei": str(content.endings.lives[1].id)}}}
	var m: Dictionary = LifeScroll.build(life, content)
	var ps: Array = m.promises
	check(ps.size() == 3, "三个钩三根线（找不到拉钩那条的不画）：%d" % ps.size())
	check(int(ps[0].made) == 20 and int(ps[0].turn) == 55 and str(ps[0].state) == "kept" and str(ps[0].note) == "两双鞋并排搁在沙滩上。", "兑上了的：从拉钩那天到兑上那天")
	check(str(ps[1].state) == "missed" and int(ps[1].turn) == 60 and str(ps[1].title) == "一直住对门", "没兑上的")
	check(str(ps[2].state) == "open" and int(ps[2].turn) == -1, "还开着的")
	var scroll: Control = LifeScroll.new()
	scroll.setup(life, content, {"qing": "小满", "mei": "阿蘅"})
	root.add_child(scroll)
	var rows: Array = scroll.promise_rows(preload("res://scripts/ui/palette.gd").font())
	check(rows.size() == 3, "每根线都排了行")
	check(float(rows[0].x1) > float(rows[0].x0) and float(rows[1].y) != float(rows[0].y), "叠着的两根线不在一行")
	check(float(rows[2].y) >= LifeScroll.PROMISE_TOP and float(rows[2].y) <= LifeScroll.PROMISE_TOP + 2.0 * LifeScroll.PROMISE_ROW, "最多三行")
	scroll.queue_free()
	print("unit_promise ✓" if fails == 0 else "unit_promise ✗ %d" % fails)
	quit(1 if fails > 0 else 0)
