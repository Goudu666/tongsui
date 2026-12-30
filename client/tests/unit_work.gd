extends SceneTree
## 工作那一页（不需要服务器）：godot --headless --path client -s res://tests/unit_work.gd
## 真内容配一个只记账的假联机层：没着落的先摆十三行、点两下才换、换过去就接着干；有工作的看得见工牌和交代的活；
## 开店、去 TA 店里一起守着；做学问的指到学习那一页；每张票上的字都写得下。


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent := []
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body])


const T := preload("res://scripts/pursuit/free_text.gd")
const P := preload("res://scripts/ui/palette.gd")
const Ink := preload("res://scripts/pursuit/free_ink.gd")
const Papers := preload("res://scripts/pursuit/work_bits.gd")
const Bits := preload("res://scripts/pursuit/free_bits.gd")

var fails := 0
var main: Node
var ui: Control
var page: RefCounted


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func world(part: Dictionary, mine := {}, flags := [], money := 60.0) -> void:
	main.life.persons.qing = {"flags": flags, "money": money}
	var w: Dictionary = main.last_world.duplicate(true)
	w.merge({"actors": {"qing": {"x": 600, "y": main.world.me().position.y}, "mei": {"x": 900, "y": main.world.me().position.y}}, "tick": int(w.get("tick", 0)) + 2, "event": null,
		"minute": 500, "slot": 0, "playing": false, "pursuit": {"qing": mine, "mei": {}}, "needs": {"qing": {"hunger": 80, "energy": 80, "mood": 80}},
		"stats": {"qing": {"mind": 5.0, "body": 4.0, "charm": 3.0}}, "fine": {"qing": {"mind": 50.4, "body": 40.0, "charm": 30.6}}, "free": {}, "part_work": part}, true)
	main._on_world_state(w)
	ui._process(0.1)
	ui._line = "work"
	ui.open()
	ui._line = "work"
	ui._fill()
	await process_frame


func all(of: Variant) -> Array:
	return main.modal_body.find_children("*", "BaseButton", true, false).filter(func(b): return is_instance_of(b, of) and not b.is_queued_for_deletion())


## 不能点的那几张纸
func sheet(of: Variant) -> Control:
	return main.modal_body.find_children("*", "Control", true, false).filter(func(b): return is_instance_of(b, of) and not b.is_queued_for_deletion())[0]


func tab(title: String) -> void:
	for b in all(Bits.Pick):
		if b.title == title:
			b.pressed.emit()
			await process_frame
			await process_frame
			return
	check(false, "没有「%s」这个签" % title)


func offer(title: String) -> BaseButton:
	for b in all(Papers.Offer):
		if b.title == title:
			return b
	check(false, "没有「%s」这张票" % title)
	return null


func press(text: String) -> void:
	for b in main.modal_body.find_children("*", "BaseButton", true, false):
		if not b.is_queued_for_deletion() and (str(b.get("text")) == text or str(b.accessibility_name) == text):
			b.pressed.emit()
			await process_frame
			await process_frame
			return
	check(false, "没有「%s」这个按钮" % text)


func sent(what: Dictionary) -> int:
	return main.net.sent.filter(func(s): return s[1] == what).size()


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
	main.world.age = 30
	main.modal.visible = false
	ui = main.hobby
	page = ui.part("work")

	# 没着落的：直接摆十三行
	await world({"qing": {"why": "none"}}, {"read": [6, 0, 0]}, ["pu_read_4"])
	check(page.line_sub() == "还没着落" and page.tab_at == "jobs", "没工作的，先摆十三行")
	check(all(Papers.Offer).size() == page.careers().size() and page.careers().size() >= 13, "十三行都在")
	check(offer("医院").disabled and offer("医院").lock.contains("医科"), "不够条件的灰着，写明白差什么")
	check(not offer("报馆").disabled and offer("报馆").note == "从 2 级干起", "读书的底子，报馆收，起步高两级")
	await process_frame
	await process_frame
	for b in all(Papers.Offer):
		_fits(b)
	# 点两下
	offer("后厨").pressed.emit()
	await process_frame
	await process_frame
	check(page.sure == ["hire", "chef"] and sent({"part": "work", "hire": "chef"}) == 0, "头一下只问，不换")
	await press("再想想")
	check(page.sure.is_empty() and all(Papers.Offer).size() >= 13, "再想想，回到十三行")
	offer("后厨").pressed.emit()
	await process_frame
	await process_frame
	await press("去报到")
	check(sent({"part": "work", "hire": "chef"}) == 1, "第二下去报到")
	check(main.net.sent.any(func(s): return str(s[1].get("do", "")) == "chef"), "报到完接着就干上")
	check(not main.modal.visible, "页自己合上")

	# 有工作的：工牌、交代的活
	var job := {"id": "office", "lv": 8, "title": "科长", "path": "hand", "r": [6, 8, 3], "foe": 7, "rev": 12, "perf": 74, "stars": 2, "task": ["wk_of_draft", 1, 3]}
	await world({"qing": job, "mei": {"id": "chef", "lv": 4}}, {"office": [8, 45, 0]}, ["job_desk"])
	check(page.tab_at == "" and main.modal_body.find_children("*", "Control", true, false).any(func(c): return is_instance_of(c, Papers.Badge)), "有工作的头一眼是工牌")
	check(page.rank("office", 8, job) == str(page.career("office").fork.hand.ranks[0]) and page.line_sub() == "坐办公室", "挑了钻手艺的，八级叫另一套名字")
	check(all(Papers.Task).size() == 1, "交代的活摆出来")
	check(all(Bits.WayTicket).size() >= 6, "这一行的干法都在底下")
	all(Papers.Task)[0].pressed.emit()
	check(sent({"do": "office", "way": "wk_of_draft"}) == 1, "点交代的那张，直接去干")
	check(page.lock({"id": "chef", "line": "work"}, {}) == "你不干这一行" and page.lock({"id": "guitar", "line": "music"}, {}) == "", "别的行当做不了，爱好照旧")

	# 大活：做到第几步；换行那页写明要撂下
	job["great"] = ["不收票的公园", 3, 9, 14, "树苗到了，来领树的排到了桥上。"]
	await world({"qing": job, "mei": {"id": "chef", "lv": 4}}, {"office": [8, 45, 0]}, ["job_desk"])
	check(main.modal_body.find_children("*", "Control", true, false).any(func(b): return is_instance_of(b, Papers.Great) and b.k == 3 and b.title == "不收票的公园"), "手上的大活画在工牌底下")
	var due: Array = job.task
	job.task = ["wk_of_draft", 3, 3]
	await world({"qing": job, "mei": {"id": "chef", "lv": 4}}, {"office": [8, 45, 0]}, ["job_desk"])
	main.hobby.state = {"who": {"qing": {"id": "office", "way": "wk_of_draft"}}}
	check(page.note().get("title", "") == "大活：不收票的公园" and int(page.note().pct) == 72, "今天的交了，顶上写大活")
	job.task = due
	await world({"qing": job, "mei": {"id": "chef", "lv": 4}}, {"office": [8, 45, 0]}, ["job_desk"])
	page.sure = ["hire", "chef"]
	main.hobby.refill()
	await process_frame
	await process_frame
	check(main.modal_body.find_children("*", "Label", true, false).any(func(l): return l.text.contains("「不收票的公园」得撂下")), "换行之前说清楚")
	page.sure = []
	job["done"] = ["office1", "build0"]
	job["known"] = [["office", 0, 2], ["build", 1, 5]]
	page.tab_at = "past"
	await world({"qing": job, "mei": {"id": "chef", "lv": 4}}, {"office": [8, 45, 0], "build": [7, 10, 0]}, ["job_desk"])
	page.tab_at = "past"
	main.hobby.refill()
	await process_frame
	await process_frame
	var past := all(Papers.Past)
	check(past.size() == 13 and past.filter(func(b): return b.lv > 0).size() == 2, "履历十三行，干过的两行")
	check(past.filter(func(b): return b.title == "工地")[0].greats == ["一座走人的桥", ""], "做成的写名字，没做成的空着")
	var known: Array = main.modal_body.find_children("*", "Control", true, false).filter(func(b): return is_instance_of(b, Papers.Known) and not b.is_queued_for_deletion())
	check(known.size() == 2 and known[0].who == "送凉茶的老人" and known[0].n == 5 and known[1].say.begins_with("名字想好了"), "老熟人来过几回、上回说到哪儿")
	page.tab_at = ""
	job.erase("great")
	job.erase("done")
	job.erase("known")

	# 大日子：几天前就写着，到了那天顶上也写
	var big_job: Dictionary = job.duplicate(true)
	big_job["big"] = ["年底交总结", 2]
	await world({"qing": big_job}, {"office": [6, 45, 0]}, ["job_desk"])
	check(main.modal_body.find_children("*", "Label", true, false).any(func(l): return l.text.contains("再上 2 天班，年底交总结")), "写着还有几天")
	# 差两级就收的写明白，排在差得远的前头
	await world({"qing": job}, {"office": [6, 45, 0], "read": [4, 0, 0]}, ["job_desk"])
	await tab("换一行")
	var row: Array = all(Papers.Offer).map(func(b): return b.lock)
	check(row.any(func(l): return l == "读书再练 1 级就收" or l == "读书再练 2 级就收"), "写着读书再练几级就收：%s" % [row])
	var shut: int = row.find_custom(func(l): return l != "")
	check(row.slice(shut).all(func(l): return l != "") and row[shut].contains("再练"), "收的在前，快收的跟着")
	for b in all(Papers.Offer):
		_fits(b)
	# 六级那天挑的路：带人的点一个多教教，出挑了的点不动；磨手艺的手上有难题才点得动
	var hands := {"id": "build", "lv": 8, "path": "lead", "r": [6, 8, 3], "foe": 7, "rev": 12, "perf": 74, "stars": 2, "crew": {"at": [2, 1, 0], "pts": [100, 60, 30], "go": 4, "pick": 1, "say": "大牛砌了一堵墙，线一量，直的。自己绕着看了三圈。"}}
	await world({"qing": hands}, {"build": [8, 45, 0]}, ["job_labor"])
	var trio := all(Papers.Hand)
	check(trio.map(func(b): return b.title) == page.career("build").crew.map(func(x): return x[0]), "三个人都站着：%s" % [trio.map(func(b): return b.title)])
	check(trio[0].disabled and trio[1].pick and not trio[2].disabled, "出挑了的不用教")
	trio[2].pressed.emit()
	check(sent({"part": "work", "teach": 2}) == 1, "点一下，多教教")
	var tough := {"id": "craft", "lv": 8, "path": "hand", "r": [6, 8, 3], "foe": 7, "rev": 12, "perf": 74, "stars": 2, "hard": {"i": 2, "tries": 1, "pct": 55, "odds": 7, "say": "x"}}
	await world({"qing": tough}, {"craft": [8, 45, 0]}, ["job_craft"])
	var q: Control = all(Papers.Hard)[0]
	check(q.title == str(page.career("craft").hard[2][0]) and q.done == 2 and not q.disabled, "手上这件难题")
	q.pressed.emit()
	check(sent({"part": "work", "both": true}) == 1, "点一下，拉上对头")
	tough.hard = {"i": 4, "tries": 0, "say": "x"}
	await world({"qing": tough}, {"craft": [8, 45, 0]}, ["job_craft"])
	check(all(Papers.Hard)[0].disabled and all(Papers.Hard)[0].done == 4, "四件都做成了")
	# 六十岁退下来：头一个是接班的，没有换一行
	await world({"qing": {"id": "craft", "lv": 9, "path": "hand", "r": [6, 8, 3], "stars": 2, "off": ["小豆", 2]}}, {"craft": [9, 45, 0]}, ["job_craft"])
	var badge: Control = sheet(Papers.Badge)
	check(badge.people[0][0] == "小豆" and badge.review == "退下来了，爱来就来", "接班的写在头一个")
	check(not all(Bits.Pick).any(func(b): return b.title == "换一行"), "退下来的不换行了")
	for c in page.careers():
		for x in c.known:
			for say in x.says:
				check(Ink.width(P.face(P.FS_CAPTION), str(say), P.FS_CAPTION) < 1180.0, "老熟人的话一行写得下：" + str(say))
		check(c.ahead.size() == 5 and str(c.crown) != "", "前头有五位：" + str(c.id))
		for x in c.ahead:
			for say in x.slice(1):
				check(Ink.width(P.face(P.FS_LABEL), str(say), P.FS_LABEL) <= 1560.0, "前头的人，话一行写得下：" + str(say))
	# 前头的人：没听说的不露名字，赶上一位添一位，都赶上了数后头的
	for x in [[8, [0, 0, 0, 0, 0], "前头还有 5 位", false], [10, [2, 60, 2, 0, 0], "前头还有 3 位", true], [8, [1, 0, 0, 0, 9], "前头还有 4 位", false], [10, [5, 40, 0, 7, 0], "前头没人了", false]]:
		await world({"qing": {"id": "med", "lv": x[0], "r": [6, 8, 3], "foe": 7, "rev": 12, "perf": 74, "ahead": x[1]}}, {"med": [x[0], 45, 0]}, ["job_med"])
		var ah: Control = sheet(Papers.Ahead)
		check(ah.head() == x[2] and ah.met == x[3] and ah.line != "", "前头的人：" + x[2])
		if x[1][0] == 5:
			check(ah.tail == "后头跟上来 7 个", "后头跟上来几个")
			var tag: Control = sheet(Papers.Badge)
			check(tag.next.contains(str(page.career("med").crown)), "名号写在工牌上")
	for id in ["build", "craft", "office", "med"]:  # 哪一行的长话都写得下
		for x in page.career(id).hard:
			check(Ink.width(P.face(P.FS_LABEL), str(x[3]), P.FS_LABEL) <= 1560.0, "难题的话写得下：%s" % x[3])
	# 开店
	await world({"qing": job}, {"office": [8, 45, 0], "read": [5, 0, 0]}, ["job_desk", "pu_read_5"], 0.0)
	await tab("自己开店")
	check(all(Papers.Offer).size() == page.shops().size() and page.shops().size() >= 9, "九种店")
	check(all(Papers.Offer).all(func(b): return b.disabled), "兜里没钱，一间也开不了")
	await process_frame
	await process_frame
	for b in all(Papers.Offer):
		_fits(b)
	await world({"qing": job}, {"office": [8, 45, 0], "read": [5, 0, 0]}, ["job_desk", "pu_read_5"], 90.0)
	await tab("自己开店")
	offer("书店").pressed.emit()
	await process_frame
	await process_frame
	await press("挂招牌")
	check(sent({"part": "work", "open": "books"}) == 1, "开店也是两下")
	# 主线里开的店：门脸有了，挂招牌不要钱，也不说人不在身边
	await world({"qing": {"id": "shop", "lv": 3, "r": [4, 5, 6], "rev": 5, "perf": 40, "bare": true}}, {"shop": [3, 10, 0]}, ["own_shop"], 0.0)
	await tab("自己开店")
	check(not offer("小卖部").disabled, "门脸现成的，兜里没钱也挂得了招牌")
	for b in all(Papers.Offer):
		_fits(b)
	offer("小卖部").pressed.emit()
	await process_frame
	await process_frame
	var said: Array = main.modal_body.find_children("*", "Label", true, false).filter(func(l): return not l.is_queued_for_deletion()).map(func(l): return l.text)
	check(not said.any(func(l): return l.contains("不在身边") or l.contains("本钱")), "没换行当，不写丢下谁、花多少：%s" % [said])
	await press("挂招牌")
	check(sent({"part": "work", "open": "grocer"}) == 1, "招牌挂上")
	# TA 有店
	await world({"qing": job, "mei": {"id": "shop", "lv": 5, "shop": {"k": "noodle", "sign": "蘅记面馆", "goods": 1, "guests": 9, "ta": false}}}, {"office": [8, 45, 0]}, ["job_desk"])
	await tab("自己开店")
	offer("蘅记面馆").pressed.emit()
	await process_frame
	await process_frame
	await press("一起守着")
	check(sent({"part": "work", "join": true}) == 1, "去 TA 店里一起守着")
	# 自己的店：老手艺还能接着练
	await world({"qing": {"id": "shop", "lv": 5, "r": [4, 9, 6], "rev": 5, "perf": 100, "stars": 4, "shop": {"k": "noodle", "sign": "满蘅记面馆", "goods": 2, "guests": 1184, "ta": false}}}, {"shop": [5, 1, 0], "chef": [6, 1, 0]}, ["own_shop"])
	check(page.line_sub() == "面馆" and all(Bits.Pick).any(func(b): return b.title == "后厨"), "开着面馆，后厨照样能练")
	# 店面：一条攒钱要添的，够了点一下就办
	var big := {"k": "noodle", "sign": "满蘅记面馆", "goods": 5, "guests": 12184, "grow": 1, "today": 312, "best": 473, "met": [3, 1], "cant": "钱还差一点", "ta": false}
	await world({"qing": {"id": "shop", "lv": 8, "r": [4, 9, 6], "rev": 5, "perf": 100, "stars": 4, "shop": big}}, {"shop": [8, 1, 0], "chef": [6, 1, 0]}, ["own_shop"], 20.0)
	check(main.modal_body.find_children("*", "Control", true, false).any(func(b): return is_instance_of(b, Papers.Front) and b.grow == 1) and all(Papers.Task).any(func(b): return b.cost > 0.0 and b.disabled and b.title == "楼上的雅座"), "钱不够，添不了")
	big.cant = ""
	await world({"qing": {"id": "shop", "lv": 8, "r": [4, 9, 6], "rev": 5, "perf": 100, "stars": 4, "shop": big}}, {"shop": [8, 1, 0], "chef": [6, 1, 0]}, ["own_shop"], 90.0)
	all(Papers.Task).filter(func(b): return b.cost > 0.0)[0].pressed.emit()
	check(sent({"part": "work", "grow": true}) == 1, "够了点一下就办")
	big.grow = 3
	await world({"qing": {"id": "shop", "lv": 8, "r": [4, 9, 6], "rev": 5, "perf": 100, "stars": 4, "shop": big}}, {"shop": [8, 1, 0], "chef": [6, 1, 0]}, ["own_shop"], 90.0)
	check(not all(Papers.Task).any(func(b): return b.cost > 0.0), "做到头了，不再摆那条")
	check(page.lock({"id": "chef", "line": "work"}, {}) == "" and page.lock({"id": "med", "line": "work"}, {}) != "", "只接着那一样")

	# 做学问的
	await world({"qing": {"why": "study"}}, {"study": [8, 0, 0]}, ["phd"])
	await press("去学习那一页")
	check(ui._line == "study", "做学问的指到学习那一页")
	if fails == 0:
		print("✓ 工作那一页：十三行、九种店、工牌、交代的活、点两下、字都写得下")
	quit(1 if fails else 0)


func _fits(b: BaseButton) -> void:
	var w: float = b.size.x - 12.0 - 36.0
	check(w > 200.0, "票有宽度")
	check(minf(Ink.width(P.serif(), b.line, P.FS_CAPTION), Ink.width(P.serif(), b.brief, P.FS_CAPTION) if b.brief != "" else INF) <= w, "%s：「%s」写不下" % [b.title, b.brief if b.brief != "" else b.line])
	if b.lock == "":
		check(Ink.width(P.display(), b.note, P.FS_CAPTION) <= w, "%s：「%s」写不下" % [b.title, b.note])
	else:
		for s in (b.lock.split("，") if Ink.width(P.display(), b.lock, P.FS_CAPTION) > w - 36.0 else [b.lock]):
			check(Ink.width(P.display(), s, P.FS_CAPTION) <= w - 36.0, "%s：「%s」写不下" % [b.title, s])
