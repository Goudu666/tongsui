extends SceneTree
## 两个人之间的事（不需要服务器）：godot --headless --path client -s res://tests/unit_pair.gd
## 「两个人」那一页四个签各摆什么、点了发什么；落下来的话一句一句来、刚进来不重放；顶上小签写什么；名字怎么拆成两半；挂牌子。


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent := []
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body])


const T := preload("res://scripts/pursuit/free_text.gd")
const Bits := preload("res://scripts/pursuit/free_bits.gd")
const Pair := preload("res://scripts/pursuit/pair_bits.gd")
const Part := preload("res://scripts/pursuit/parts/pair.gd")
const OP := preload("res://scripts/net/protocol.gd")

const BASE := {"news": [{"n": 3, "k": "joint", "t": "进来以前的话"}], "serve": {"qing": 0, "mei": 1}, "win": {"qing": 0, "mei": 0}, "made": 0, "last": "", "hush": {}, "box": {}, "rest": {}, "need": {}, "menu": ["song", "relay", "far"]}

var fails := 0
var main: Node
var ui: Control
var q: Part


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func world(over := {}, free := {}) -> void:
	var w: Dictionary = main.last_world.duplicate(true)
	var p := BASE.duplicate(true)
	p.merge(over, true)
	var f := {"day": 2, "min": 800, "night": false, "spd": 3, "who": {
		"qing": {"id": "guitar", "way": "mu_gt_chord", "st": "do", "m": 12, "n": 1, "k": 1, "spark": 0, "last": null},
		"mei": {"id": "read", "way": "rd_page", "st": "do", "m": 12, "n": 1, "k": 1, "spark": 0, "last": null}}}
	f.merge(free, true)
	for k in ["free", "part_pair"]:
		w.erase(k)
	w.merge({"tick": int(w.get("tick", 0)) + 2, "event": null, "minute": 500, "slot": 0, "playing": false, "free": f, "part_pair": p, "needs": {"qing": {"hunger": 80, "energy": 80, "mood": 80}}, "pursuit": {"qing": {"guitar": [3, 10, 0]}, "mei": {"read": [2, 0, 0]}},
		"actors": {"qing": {"x": 600, "y": main.world.me().position.y}, "mei": {"x": 900, "y": main.world.me().position.y}}}, true)
	main._on_world_state(w)


## 整屏的卡收掉
func calm() -> void:
	while main.fx.is_busy():
		main.fx._era_tap_at = 0.0
		main.fx.dismiss()
		await create_timer(0.3).timeout


func sent(what: Dictionary) -> int:
	return main.net.sent.filter(func(s): return s == [OP.PURSUIT, what]).size()


func page(tab: String, over := {}) -> Array:
	main._close_modal()
	world(over)
	q._tab = tab
	ui.open("pair")
	await process_frame
	await process_frame
	check(main.modal_card.size.y <= main.ui.size.y, "%s：一页摆得下（%d）" % [tab, main.modal_card.size.y])
	return main.modal_body.find_children("*", "", true, false)


func press(all: Array, title: String) -> void:
	for b in all:
		if (b is Pair.Card and b.title == title) or (b is Button and b.text == title):
			b.pressed.emit()
			return
	check(false, "没有「%s」这一样" % title)


func _run() -> void:
	load("res://scripts/pursuit/free_first.gd").seen_all = true  # 不是来看怎么露面的：全摆着
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._start_preview()
	await process_frame
	main.net = FakeNet.new()
	main.my_role = "qing"
	main.names = {"qing": "小满", "mei": "阿蘅"}
	main.offline_preview = false
	main.life = {"turn": 60, "persons": {"qing": {"flags": []}, "mei": {"flags": []}}}
	main._stage_shown = str(load("res://scripts/ui/life_time.gd").at(60).stage)
	main.world.age = 25
	main.modal.visible = false
	ui = main.hobby
	q = ui.part("pair")
	var X: Dictionary = main.content.pursuits.pair
	check(q.tab().is_empty(), "没停下来，不摆这个签")
	world()
	await calm()
	check(q.tab().name == "和阿蘅", "签上写 TA 的名字")
	check(q._line.is_empty() and q._seen == 3, "进来以前说过的，不再落一遍")
	# 合做一件
	var all: Array = await page("joint")
	check(all.filter(func(b): return b is Pair.Card).size() == 3, "三件可挑")
	press(all, "一首歌")
	check(sent({"part": "pair", "joint": "song"}) == 1 and not main.modal.visible, "点一下就去叫 TA，页自己合上")
	all = await page("joint", {"offer": {"by": "qing", "kind": "joint", "id": "song"}})
	check(all.filter(func(b): return b is Pair.Card).is_empty(), "等回话的时候不重复问")
	var joint := {"id": "song", "parts": [5, 2], "need": [7, 7], "who": {"qing": 2, "mei": 5}}
	all = await page("joint", {"joint": joint, "menu": []})
	var sheet: Array = all.filter(func(b): return b is Pair.Joint)
	check(sheet.size() == 1 and sheet[0].who == [2, 5] and sheet[0].need == 14, "各添了多少")
	check(str(sheet[0].parts[0][3]) == "阿蘅正添着" and str(sheet[0].parts[1][3]) == "你正添着", "谁正往哪样里添：%s" % str(sheet[0].parts))
	press(all, "去添「词」")
	check(sent({"part": "pair", "go": 0}) == 1, "换一样活去添")
	check(q.note().pct == 50 and str(q.note().title).contains("一首歌"), "顶上小签：做到几成")
	# 打赌
	all = await page("bet")
	press(all, "谁先坐不住")
	await process_frame
	await process_frame
	press(main.modal_body.find_children("*", "", true, false), "端茶倒水一天")
	check(sent({"part": "pair", "bet": "stay", "stake": "serve"}) == 1, "挑赌什么、输的怎么着")
	all = await page("bet", {"bet": {"kind": "xp", "stake": "sign", "have": {"qing": 48.2, "mei": 63}, "left": 2}})
	check(all.any(func(b): return b is Pair.Versus and b.have == [48, 63]), "两个数对着摆")
	check(str(q.note().title).contains("48 比 63"), "小签上写几比几")
	# 搭把手
	all = await page("serve")
	check(not all.any(func(b): return b is Button and b.text == "端点吃的过去"), "TA 不缺什么，没有按钮")
	all = await page("serve", {"need": {"mei": "hungry"}})
	press(all, "端点吃的过去")
	check(sent({"part": "pair", "serve": true}) == 1, "过去一趟")
	# 偷偷做
	var guitar := T.hobby(main.content, "guitar")
	var list: Array = Part.gifts(X, guitar, 25, [], "qing")
	check(list.size() >= 4 and not list.any(func(g): return str(g.id) == "face"), "手上弹着琴，画画的那几样不摆")
	check(not Part.gifts(X, guitar, 25, [{"id": str(list[0].id), "by": "qing"}], "qing").any(func(g): return g.id == list[0].id), "送过的不重")
	all = await page("gift")
	press(all, str(list[0].name))
	check(sent({"part": "pair", "gift": str(list[0].id)}) == 1, "说好了，偷偷做")
	all = await page("gift", {"hush": {"qing": 40, "mei": 10}})
	check(all.any(func(b): return b is Pair.Plain and b.title == str(list[0].name) and b.pct == 40), "自己这边看得见做的是什么")
	press(all, "凑过去瞄一眼阿蘅在忙什么")
	check(sent({"part": "pair", "peek": true}) == 1, "瞄一眼")
	# 做成过的翻得着：新的在前头，后头是还没做过的，翻得到末一页
	var past: Array = X.joints.slice(0, 5).map(func(x): return {"id": x.id, "title": str(x.heads[0]) + str(x.tails[0]), "age": 20, "who": {"qing": 30, "mei": 10}})
	q.on_sight({"done": past})
	q._leaf = 0
	all = await page("past", {"made": 5})
	var kept: Array = all.filter(func(b): return b is Pair.Done)
	check(kept.size() == Part.PAST and kept[0].title.contains(str(X.joints[4].heads[0])) and kept[4].title != "" and kept[5].title == "", "做成过的那一页：新的在前，没做过的接在后头")
	var total: int = 5 + X.joints.slice(5).filter(func(x): return int(x.ages[1]) >= ui._age()).size()
	var turns: int = ceili(total / float(Part.PAST))
	for i in turns - 1:
		press(all, "再翻一页（%d/%d）" % [i + 1, turns])
		await process_frame
		await process_frame
		all = main.modal_body.find_children("*", "", true, false)
	check(all.filter(func(b): return b is Pair.Done).size() == total - (turns - 1) * Part.PAST, "翻得到末一页")
	q.on_sight({})
	# 做成的夹在屋里的绳子上：每一件都有自己的样子，八处家都拉得起来
	var Strung: GDScript = load("res://scripts/world3d/pair3d.gd")
	for one in X.joints:
		check(Strung.LOOK.has(str(one.id)) and Strung.new().has_method("_" + str(Strung.LOOK[str(one.id)][0])), "pair3d.gd 的 LOOK 里没有「%s」" % one.name)
	for id in Strung.LINE:
		check(main.world.scenes.has(id) and float(Strung.LINE[id].at[0]) + float(Strung.LINE[id].at[3]) < float(Strung.LINE[id].w) / (1.0 if Strung.LINE[id].get("solo", false) else 2.0), "%s 的绳子拉出了屋" % id)
	check([1, 3, 6, 10].map(func(n): return Strung.lit({"lv": n})) == [0, 1, 2, 3] and Strung.lit({}) == 0, "搭伙到 3、6、10 级，绳子上的灯多一档")
	# 早上没顾上拆的，那一页随时拆
	var gift: Dictionary = X.gifts[0]
	q.mine = {"box": str(gift.id)}
	all = await page("gift", {"box": {"qing": true}})
	press(all, str(X.keep[1].label))
	check(sent({"part": "pair", "open": 1}) == 1 and str(q.mine.box) == "", "枕头边那样，挑一样处置")
	q.mine = {}
	# 跟 TA 点一样：TA 什么也不缺的时候在搭把手那一格
	all = await page("serve", {"order": {"qing": [["music", 1], ["music", 2], ["paint", 0]]}})
	press(all, str(X.orders.music[2][0]))
	check(sent({"part": "pair", "want": ["music", 2]}) == 1, "点哪样发哪样")
	all = await page("serve", {"want": {"qing": {"line": "paint", "i": 0}, "mei": {"line": "music", "i": 0}}})
	check(all.any(func(x): return x is Pair.Plain and x.title.contains(str(X.orders.paint[0][0]))), "点了的写着等")
	check(str(q.note().title).contains(str(X.orders.music[0][0])), "TA 点的，顶上挂着")
	# 挨着做
	all = await page("joint")
	press(all, "✓ 挨着做")
	check(sent({"part": "pair", "side": false}) == 1, "不想挨着就各做各的")
	check(q.place({}, {"anywhere": true}) == "挨着阿蘅" and q.place({}, {"spots": ["a"]}) == "", "票上写去哪儿做")
	all = await page("joint", {"apart": {"qing": true}})
	press(all, "各做各的")
	check(sent({"part": "pair", "side": true}) == 1 and q.place({}, {"anywhere": true}) == "", "再点一下又挨着")
	# 落下来的话
	main._close_modal()
	q._line = []
	q._next = 0.0
	world({"news": [{"n": 3, "k": "joint", "t": "旧的"}, {"n": 4, "k": "bet", "t": "赌上了"}, {"n": 5, "k": "serve", "t": "给 TA 的", "to": "mei"}, {"n": 6, "k": "win", "t": "你赢了"}, {"n": 7, "k": "cheer", "t": "行啊你", "by": "mei"}]})
	check(q._line.map(func(x): return x[0]) == ["赌上了", "你赢了"], "新的才说，写给 TA 的不说")
	check(str(ui._say.mei.text) == "行啊你", "TA 头上冒一句")
	q.tick(0.1)
	check(main.toast_label.text == "赌上了" and q._line.size() == 1, "一句一句来")
	q.tick(3.0)
	check(main.toast_label.text == "你赢了", "再落下一句")
	# 名字揭开
	ui._queue = []
	ui._shown = null
	var j: Dictionary = X.joints.filter(func(x): return x.id == "song")[0]
	world({"news": [{"n": 9, "k": "named", "t": "%s%s|%s|mei" % [j.heads[1], j.tails[2], j.name]}]})
	await calm()
	ui._drop_next()
	check(ui._shown is Pair.Named and ui._shown.head == j.heads[1] and ui._shown.tail == j.tails[2], "两个半截拆得对")
	var bar: Rect2 = ui._shown.get_rect()
	check(bar.end.x < ui.swap_key.position.x or ui.swap_key.position.x == 0.0, "不压右边的按钮")
	main._toast("说好了，两个人合做：一百盘的输赢账")
	main._toast_place(0.0)
	check(main._toast_at == "corner" and not main.toast.get_global_rect().intersects(Rect2(ui._low_mid(bar.size), bar.size)), "小纸条不压着横幅")
	ui._shown.free()
	main._toast_place(0.0)
	check(main.toast.offset_bottom < 0.0, "横幅收走了，小纸条照样落得下")
	# 点的那样送到了：一张票升上来，写着点的是什么；最长的那句也摆得下
	ui._queue = []
	world({"want": {main.my_role: {"line": "read", "i": 3, "day": 1}}})
	world({"news": [{"n": 11, "k": "give", "t": "阿蘅把《玻璃球历险记》从头讲了一遍，小满问了三回后来呢", "by": "mei" if main.my_role == "qing" else "qing"}]})
	await calm()
	ui._drop_next()
	check(ui._shown is Pair.Gift and ui._shown.seal == "给你的" and ui._shown.wish.ends_with(str(X.orders.read[3][0])), "送来的那张票写着点的是什么")
	ui._shown.free()
	var wide: Array = []
	for line in X.orders:
		for one in X.orders[line]:
			var g := Pair.Gift.new("你点的 · " + str(one[0]), str(one[1]).replace("{a}", "阿蘅").replace("{b}", "小满").replace("{w}", "没说出口的那一页纸"), "给你的", Color.RED)
			if g.size.x > 1000.0 or g.rows.size() > 3:
				wide.append(str(one[1]))
			g.free()
	for one in X.joints:
		for h in one.heads:
			for t in one.tails:
				var c := Pair.Named.new(str(h), str(t), "", Color.RED, Color.RED, 1000.0)
				if c.size.x > 1000.0:
					wide.append(str(h) + str(t))
				c.free()
	check(wide.is_empty(), "名字太长摆不下：%s" % str(wide))
	# 天黑那几秒的小条：一夜一张；两个人之间什么也没有的那天不念叨
	var today := func() -> int: return ui.get_children().filter(func(x): return x is Pair.Today and not x.is_queued_for_deletion()).size()
	world({"today": [0.0, 0, 0, 0, 0, "", "搭伙 2 级"]})
	check(today.call() == 0, "各忙各的那天没有小条")
	world({})
	world({"today": [12.5, 6, 0, 7, 1, "小梅端来一碗面，底下卧着个鸡蛋", "再添 4 笔，一首歌就做成了"]})
	world({"today": [12.5, 6, 0, 7, 1, "小梅端来一碗面，底下卧着个鸡蛋", "再添 4 笔，一首歌就做成了"]})
	check(today.call() == 1, "一夜一张")
	main.hush_toast()
	main.toast_label.text = ""
	ui.on_entry({"kind": "pursuit", "text": "长卷里那一句", "quiet": true})
	check(main.toast_label.text == "", "横幅演过了，不再弹一张小纸条")
	# 换世、离开都收干净
	main._leave_world()
	check(not ui.on(), "离开都收掉")
	if fails == 0:
		print("✓ unit_pair：合做、打赌、搭把手、偷偷做一样，点了发得对，话落得对")
	main.net.free()
	main.net = null
	quit(1 if fails > 0 else 0)
