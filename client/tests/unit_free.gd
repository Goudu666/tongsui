extends SceneTree
## 爱好（不需要服务器）：godot --headless --path client -s res://tests/unit_free.gd
## 理字理数的函数，加真的主场景配一个只记账的假联机层：入口什么时候摆、挑一样发什么、停着的时候钟和人听谁的、
## 过了一轮飘什么、升级能点着换、停和接着往前过、TA 叫我和 TA 想走。


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent := []
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body])


const T := preload("res://scripts/pursuit/free_text.gd")
const P := preload("res://scripts/ui/palette.gd")
const Bits := preload("res://scripts/pursuit/free_bits.gd")
const OP := preload("res://scripts/net/protocol.gd")
const Shelf := preload("res://scripts/pursuit/free_shelf.gd")
const First := preload("res://scripts/pursuit/free_first.gd")

const DEMO := {"xp": [30, 90, 180], "round": 10, "lines": [{"id": "music", "name": "音乐", "mark": "乐", "corner": "放琴的那个角"}, {"id": "read", "name": "读书", "mark": "书"}], "list": [
	{"id": "zz_flute", "line": "music", "name": "笛子", "ages": [4, 120], "requires": {}, "ranks": ["响了", "成调了", "三", "四", "五", "六", "七", "八", "九", "十"], "ways": [
		{"id": "zz_blow", "name": "吹长音", "lv": 0, "spots": ["corner_qing"], "like": "huqin", "requires": {}, "stats": {"charm": 0.3, "mind": 0.1}, "xp": 1.0, "makes": []},
		{"id": "zz_street", "name": "桥上吹", "lv": 2, "spots": ["corner_qing"], "like": "huqin", "requires": {}, "stats": {"charm": 0.3}, "xp": 1.0, "money": 0.5, "makes": []},
		{"id": "zz_band", "name": "跟乐队", "lv": 2, "spots": ["corner_qing"], "like": "huqin", "requires": {"flags": ["zz_in"]}, "stats": {"charm": 0.3}, "xp": 1.0, "makes": []},
		{"id": "zz_old", "name": "教人吹", "lv": 0, "spots": ["corner_qing"], "like": "huqin", "requires": {"minAge": 95}, "lock": "大了才教得了", "stats": {"charm": 0.3}, "xp": 1.0, "makes": []}]},
	{"id": "zz_tooth", "line": "read", "name": "旧书", "ages": [70, 120], "requires": {}, "ranks": [], "ways": []}]}

var fails := 0
var main: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


## 假的口子：一个签、一张小签、一把锁
class FakePart extends "res://scripts/pursuit/part.gd":
	var states := 0
	func tab() -> Dictionary:
		return {"mark": "试", "name": "试试", "sub": ""}
	func fill(box: VBoxContainer) -> void:
		var l := Label.new()
		l.name = "FakePage"
		box.add_child(l)
	func on_state(_was: Dictionary) -> void:
		states += 1
	func note() -> Dictionary:
		return {"title": "再有 %d 轮" % int(now.get("left", 0)), "pct": 60}
	func lock(_h: Dictionary, w: Dictionary) -> String:
		return "人家没收你" if str(w.id) == "zz_street" else ""


func _aims(ui: Control) -> void:
	var row := {"now": ["lv:zz_flute:3", "再练一级：跟乐队", 62, 6, "", ["zz_flute", "zz_blow"], 0], "years": ["mk:zz_flute:x", "笛子：头一支曲子", 30, 40, "", ["zz_flute", "zz_blow"], 0], "life": ["al_songs", "写够十首自己的歌", 84, 130, "2/10", null, 1]}
	world(doing(), {"zz_flute": [2, 40, 0]}, {"part_aims": {"qing": row, "mei": {}}})
	ui._process(0.1)
	var a: RefCounted = ui.part("aims")
	check(a.board.visible and a.board.rows.map(func(r): return r[3]) == ["再 2 分钟", "再 14 分钟", "2/10"], "盼头：三样都挂着，写还要多久、几样了")
	check(a.board.position.y >= main.hud.left_end() and not a.board.get_rect().intersects(main.hud.strip_rect()), "盼头挂在牌子底下，不压牌子和那条")
	check(not a.board.get_rect().intersects(ui.go_key.get_rect()), "不压「接着往前过」")
	world(doing({"id": "zz_other"}), {"zz_flute": [2, 40, 0]}, {"part_aims": {"qing": row, "mei": {}}})
	ui._process(0.3)
	check(a.board.rows[0][3] == "62%", "手上做的是别的，写几成，不写几分钟")
	a.board.pressed.emit()
	check(main.modal.visible and sent({"part": "aims", "list": true}) == 1, "点开，去要能挑的那几样")
	ui.on_msg({"part": "aims", "reply": {"now": [], "years": [], "life": [["al_wall", "街角有一面自己的墙", 28, 77, "", null, 0]]}})
	ui._fill()
	var cards: Array = main.modal_body.find_children("*", "BaseButton", true, false).filter(func(b): return b.get("row") is Array)
	check(cards.size() == 4 and sent({"part": "aims", "list": true}) == 1, "三样挂着的，一样能换的；翻一页不重复要")
	cards[3].pressed.emit()
	check(sent({"part": "aims", "span": "life", "id": "al_wall"}) == 1, "点一下就换成它")
	main._close_modal()
	ui._queue = []
	world(doing(), {"zz_flute": [2, 40, 0]}, {"part_aims": {"qing": row.merged({"hit": [1, "now", "再练一级：跟乐队", "", ""]}), "mei": {}}})
	check(a.board._flash == 0 and ui._queue.is_empty(), "眼前的成了：在那一行上亮一下，不摆卡")
	world(doing(), {"zz_flute": [2, 40, 0]}, {"part_aims": {"qing": row.merged({"hit": [2, "life", "写够十首自己的歌", "写完了", "画一面墙"]}), "mei": {}}})
	check(ui._queue.size() == 1 and ui._queue[0][0] == "card", "这辈子的成了：升上来一张")
	ui._queue[0][1].free()
	ui._queue = []
	world(doing(), {"zz_flute": [2, 40, 0]}, {"part_aims": {}})
	ui._process(0.1)
	check(not a.board.visible and a.tab().is_empty(), "旧服务器没有这一栏：不摆")


func _bye(ui: Control) -> void:
	world(doing(), {"zz_flute": [2, 40, 0]})
	ui.on_msg({"done": {"days": 3, "rows": [["zz_flute", 9, 2, 0, 2]]}})
	check(ui._queue.is_empty(), "还停着：先不摆")
	world({}, {"zz_flute": [2, 40, 0]})
	check(ui._queue.size() == 1 and ui._queue[0][1].rows == [["笛子", "从头练到 2 级，做成 2 样"]], "接着往前过：摆一张，写停了几天、练到哪儿")
	ui._queue[0][1].free()
	ui._queue = []
	ui.on_msg({"away": {"id": "zz_flute", "n": 30, "lv0": 1, "lv": 2, "hours": 5, "made": ["头一支曲子"], "more": 0}})
	check(ui._queue.size() == 1 and ui._queue[0][1].row == ["笛子", "1 级到 2 级"] and ui._queue[0][1].made == ["头一支曲子"], "关了游戏又回来：手上那样练到哪儿了")
	ui._queue[0][1].free()
	ui._queue = []
	world(doing({"last": {"xp": 1.0, "s": {}, "full": true}}), {"zz_flute": [2, 40, 0]})
	check(ui._ahead() == "本事长满了，往前又能长", "长满了，说一声往前走又有得长")


## 小纸条一张一张来；自己点出来的回话不排队；十级往上顶上挂着叫法
func _tells(ui: Control) -> void:
	world(doing(), {"zz_flute": [10, 40, 0, 4]}, {"part_master": {"qing": {"style": "桥头那一派", "kid": ["小椿", 64]}, "mei": {}}})
	ui._process(0.1)
	check(ui.strip.rank == "桥头那一派，4 层功夫", "叫法挂在几层功夫前头：" + ui.strip.rank)
	check(ui.notes.any(func(n): return n.visible and "小椿" in n.title and n.pct == 64), "跟着学的那位有一张小签")
	ui._tells = []
	ui._sent = -10.0
	ui._tell_at = 0.0
	ui._t += 100.0
	ui.tell("头一句")
	ui.tell("第二句")
	ui._tell_next()
	ui._tell_next()
	check(main.toast_label.text == "头一句" and ui._tells.size() == 1, "一张一张来")
	ui._t += ui.TELL_GAP + 1.0
	ui._tell_next()
	check(main.toast_label.text == "第二句", "歇够了再落下一张")
	ui.tell("过了气的")
	ui._t += ui.TELL_OLD + 1.0
	ui._tell_next()
	check(main.toast_label.text == "第二句" and ui._tells.is_empty(), "等太久的不说了")
	ui.send({"spd": 3})
	ui.tell("点出来的")
	check(main.toast_label.text == "点出来的", "自己点出来的马上说")
	world(doing(), {"zz_flute": [2, 40, 0]}, {"part_master": {"qing": {}, "mei": {}}})


func _parts(ui: Control) -> void:
	var at: int = ui.PARTS.find("folk")
	var real: RefCounted = ui.parts[at]
	var fake := FakePart.new()
	fake.ui = ui
	fake.key = "folk"
	ui.parts[at] = fake
	world(doing(), {"zz_flute": [2, 40, 0]}, {"part_folk": {"left": 3}})
	world(doing(), {"zz_flute": [2, 40, 0]}, {"part_folk": {"left": 3}})
	ui._process(0.1)
	check(fake.states == 1, "口子：换了才叫一回")
	check(ui.notes[0].visible and ui.notes[0].title == "再有 3 轮" and not ui.notes[1].visible, "口子的小签摆在顶上那条底下")
	check(not Rect2(ui.notes[0].position, ui.notes[0].size).intersects(ui.strip.get_rect()), "小签不压那条")
	ui.open()
	var tabs: Array = main.modal_body.find_children("*", "BaseButton", true, false).filter(func(b): return b is Bits.Pick)
	check(tabs.any(func(b): return b.title == "试试"), "页顶上多一个签")
	ui._line = "music"
	ui._pick = "zz_flute"
	ui._fill()
	var shut: Array = main.modal_body.find_children("*", "BaseButton", true, false).filter(func(b): return b is Bits.WayTicket and b.title == "桥上吹")
	check(shut.size() == 1 and shut[0].disabled, "口子说做不了的，票是灰的")
	ui._line = ""
	ui._page = "folk"
	ui._fill()
	check(main.modal_body.find_children("FakePage", "", true, false).size() == 1, "点那个签，换成口子自己的一页")
	fake.send({"yes": true})
	check(sent({"part": "folk", "yes": true}) == 1, "发东西带上自己的名字")
	check(T.doing(main.content, {"st": "err", "err": "把汤端过去"}) == "把汤端过去", "去办件小事的时候写着干什么")
	ui._page = ""
	main._close_modal()
	ui.parts[at] = real
	ui._process(0.1)


func _init() -> void:
	_run()


func all(of: Variant) -> Array:
	return main.modal_body.find_children("*", "BaseButton", true, false).filter(func(b): return is_instance_of(b, of) and not b.is_queued_for_deletion())


## 头一回玩：一样一样露面，数的是练过几轮
func _firsts(ui: Control) -> void:
	First.seen_all = false
	ui.first.n = 0
	world(doing({"k": 90}), {"zz_flute": [0, 40, 0]})
	ui._process(0.1)
	check(ui.stop_key.visible and ui.go_key.visible and not ui.swap_key.visible and not ui.speeds.visible and not ui.part("aims").board.visible, "头一回：只有停下、接着往前过")
	for i in range(1, First.ALL):
		world(doing({"k": 90 + i, "last": {"xp": 10.0, "s": {}}}), {"zz_flute": [1, 40, 0]})
		ui._process(0.1)
		if i == int(First.AT.swap):
			check(ui.swap_key.visible and not ui.speeds.visible, "练了几轮，先露「换一样」")
		if i == int(First.AT.speed):
			check(ui.speeds.visible and not ui.first.open("pages"), "再露快慢")
			break
	ui.first._mark(int(First.AT.pages))
	check(First.new().open("pages"), "记得住：换个人生不重来")
	ui.first._mark(0)
	ui.first.meet({"zz_flute": [First.OLD_LV, 0, 0]}, 1)
	check(ui.first.open("pages") and First.new().n == First.ALL, "练到过四级的不当新手")
	First.seen_all = true


## 在能走的城里：左下角只有一颗「接着过」，停着、走着都是它，按一下日子就真往下走
func _town(ui: Control) -> void:
	var passes := func() -> int: return main.net.sent.filter(func(s: Array) -> bool: return s[0] == OP.PASS).size()
	var turn := int(main.life.turn)
	main.world.free_walk = true
	main.modal.visible = false
	main.screen.visible = false
	main._close_modal()
	var open := {"minute": 560, "slot": 1, "ready": {"qing": false, "mei": false}, "tracks": {"qing": {"duty": null}}}
	world({}, {"zz_flute": [2, 3, 0]}, open)
	ui._process(0.1)
	main.dock.set_slot_btn()
	check(ui.go_key.visible and ui.go_key.title == "接着过" and ui.go_key.sub == "到下午", "走着的时候：%s / %s / %s" % [ui.go_key.visible, ui.go_key.title, ui.go_key.sub])
	check(not main.slot_btn.visible, "右边不再摆一颗「就这么过」")
	check(not ui.entry.visible or not ui.entry.get_rect().intersects(ui.go_key.get_rect()), "「想做点什么」让在旁边")
	var at: Vector2 = ui.go_key.position
	ui.go_key.pressed.emit()
	check(passes.call() == 1, "走着的时候按：这一段就这么过")
	var was := sent({"go": true})
	world({"day": 1, "min": 800, "night": false, "spd": 3, "who": {}}, {"zz_flute": [2, 3, 0]}, open)
	ui._process(0.1)
	check(ui.go_key.visible and ui.go_key.title == "接着过" and ui.go_key.sub == "到傍晚" and ui.go_key.position == at, "停着的时候还是它，还在那儿：%s %s" % [ui.go_key.title, ui.go_key.sub])
	ui.go_key.pressed.emit()
	check(sent({"go": true}) == was + 1 and passes.call() == 1, "停着的时候按：岁数先接上")
	world({}, {"zz_flute": [2, 3, 0]}, open.merged({"minute": 800}, true))
	ui._process(0.1)
	check(passes.call() == 1 and is_equal_approx(main._shown_minute(), 800.0) and main._world_minute(800.0) == 800.0, "上午在街上过完了：钟留在 13:20，等服务器翻到下午")
	world({}, {"zz_flute": [2, 3, 0]}, open.merged({"minute": 800, "slot": 2}, true))
	ui._process(0.1)
	check(passes.call() == 2, "到了下午，这一段也替我定下，不用按第二回")
	ui._process(0.1)
	check(passes.call() == 2, "只定一回")
	# 该上学、还赶得上的：说一声，不替人逃学
	var school := open.merged({"tracks": {"qing": {"duty": {"label": "上学，放了学帮家里", "open": true, "slots": [1, 2]}}}}, true)
	world({"day": 1, "min": 560, "night": false, "spd": 3, "who": {}}, {"zz_flute": [2, 3, 0]}, school)
	ui._process(0.1)
	check(ui.go_key.sub == "上学还赶得上", ui.go_key.sub)
	ui.go_key.pressed.emit()
	world({}, {"zz_flute": [2, 3, 0]}, school)
	ui._process(0.1)
	check(passes.call() == 2 and ui.go_key.sub == "不上学，到下午", "不替人逃学：%s" % ui.go_key.sub)
	# 照着心思过的人按了「我来」停下来：还是这一颗，按了接着照过
	main.focus._view = {"id": "study", "on": true, "auto": false, "due": false}
	main.focus._due = false
	world({}, {"zz_flute": [2, 3, 0]}, open)
	main.focus._view = {"id": "study", "on": true, "auto": false, "due": false}
	ui._process(0.1)
	check(ui.go_key.visible and ui.go_key.sub == "交给它去过", "停下来了：%s %s" % [ui.go_key.visible, ui.go_key.sub])
	ui.go_key.pressed.emit()
	check(main.net.sent.has([OP.FOCUS, {"mine": false}]), "按了就交回去")
	main.focus._view = {}
	main.world.free_walk = false
	main.life.turn = turn


func world(free: Variant, mine := {}, more := {}) -> void:
	var w: Dictionary = main.last_world.duplicate(true)
	w.erase("free")
	w.merge({"actors": {"qing": {"x": 600, "y": main.world.me().position.y}, "mei": {"x": 900, "y": main.world.me().position.y}}, "tick": int(w.get("tick", 0)) + 2, "event": null,
		"minute": 500, "slot": 0, "playing": false, "pursuit": {"qing": mine, "mei": {}}, "needs": {"qing": {"hunger": 80, "energy": 80, "mood": 80}},
		"stats": {"qing": {"mind": 5.0, "body": 4.0, "charm": 3.0}}, "fine": {"qing": {"mind": 50.4, "body": 40.0, "charm": 30.6}}}, true)
	if free != null:
		w["free"] = free
	w.merge(more, true)
	main._on_world_state(w)


func sent(what: Dictionary) -> int:
	return main.net.sent.filter(func(s): return s == [OP.PURSUIT, what]).size()


func doing(over := {}) -> Dictionary:
	var d := {"id": "zz_flute", "way": "zz_blow", "st": "do", "m": 12, "n": 1, "k": 1, "spark": 0, "last": null}
	d.merge(over, true)
	return {"day": 2, "min": 800, "night": false, "spd": 3, "who": {"qing": d}}


func _texts() -> void:
	var c := {"pursuits": DEMO}
	var h := T.hobby(c, "zz_flute")
	check(T.lock(h.ways[1], 1, 20, []) == "2 级" and T.lock(h.ways[1], 2, 20, []) == "", "级数够了才开")
	check(T.lock(h.ways[2], 5, 20, []) == "-" and T.lock(h.ways[2], 5, 20, ["zz_in"]) == "", "没写由头的条件不满足就不摆")
	check(T.lock(h.ways[3], 5, 20, []) == "大了才教得了", "写了由头的摆出来灰着")
	check(T.ways(h, 0, 20, []).map(func(r): return r[0].id) == ["zz_blow", "zz_street", "zz_old"], "能做的在前，不摆的不摆")
	check(T.next_open(h, 0, 20, []) == [2, ["桥上吹"]], "下一回开什么")
	check(T.next_open(h, 2, 20, []).is_empty(), "都开了就不写")
	check(T.gains(h.ways[0]) == "长魅力、心智" and T.gains(h.ways[1]) == "长魅力 · 能挣钱", "长什么：多的在前")
	check(not T.shown(T.hobby(c, "zz_tooth"), 20, []) and T.shown(h, 20, []), "岁数不到的不摆")
	check(is_equal_approx(T.span(c, 1), 60.0), "第 1 级到第 2 级要 60")
	check(is_equal_approx(T.bar(c, [1, 50, 0], 30.0, 12.0), 0.6), "这一轮走过的一半也画上去")
	check(T.bar(c, [1, 50, 1], 0.0, 12.0) == 1.0 and T.pct_text([1, 50, 1]) == "长大了才上得去", "岁数压着：满着，写明白")
	var caps := {"pursuits": {"caps": [[12, 5], [18, 8]]}}
	check(T.grown(caps, 8) == "12 岁才上得去" and T.grown(caps, 12) == "18 岁才上得去", "岁数压着：写明几岁")
	check(T.home_spot("yard_corner_qing", "放琴的那个角") == "家里，放琴的那个角" and T.home_spot("desk_mei") == "家里，书桌跟前" and T.home_spot("river_rail") == "", "家里的点位写成哪儿")
	check(T.pct_text([3, 40, 0]) == "离 4 级还差 60%" and T.pct_text([10, 0, 0]) == "到顶了", "还差多少")
	check(T.floats({"xp": 12.0, "s": {"mind": 0.03, "charm": 0.08}}, {"mind": 50.4, "charm": 30.6}).map(func(r): return r[0]) == ["熟练度", "心智"], "满一分的那项归爽感层飘，这里不重飘")
	var makes := {"makes": [{"id": "a"}, {"id": "b"}, {"id": "c", "again": true}, {"id": "d", "keep": false}]}
	check(T.makes(makes, [{"by": "qing", "p": "zz", "m": "a"}, {"by": "mei", "p": "zz", "m": "b"}], "qing", "zz") == [1, 1], "做成过几样、还有几样：各算各的，一直能做的不算")
	check(T.makes_text([1, 1]) == "做成 1 样，还有 1 样" and T.makes_text([0, 0]) == "", "票上那行字")
	var curve := {"pursuits": {"xp": [30, 90, 180, 310, 480, 710, 1010, 1410, 1940, 2640], "round": 10}}
	check(T.eta(curve, [3, 40, 0], 0.0, 13.0, 3) == "再有 2 分钟" and T.eta(curve, [3, 95, 0], 0.0, 13.0, 3) == "快了" and T.eta(curve, [10, 0, 0], 0.0, 13.0, 3) == "", "离下一级几分钟")
	var row := T.shelf([{"by": "qing", "p": "a", "title": "甲", "q": 40}, {"by": "qing", "p": "a", "title": "甲", "q": 70}, {"by": "mei", "p": "a", "title": "甲", "q": 50}], [{"life": 1, "by": "qing", "p": "a", "title": "甲", "q": 90}])
	check(row.size() == 3 and int(row[1].n) == 2 and int(row[1].work.q) == 70 and int(row[2].work.life) == 1, "攒下的：同一样摆最好的一回，各人的各摆，上辈子的在后头")
	var order := T.order([[{"id": "a", "lv": 0}, ""], [{"id": "b", "lv": 2}, ""], [{"id": "c", "lv": 9}, "9 级"], [{"id": "d", "lv": 4}, "4 级"]], "a").map(func(r): return r[0].id)
	check(order == ["a", "b", "d", "c"], "先摆正做着的、做得了的，再摆快开了的")
	check(T.stars(0) == 1 and T.stars(72) == 4 and T.stars(100) == 5, "几颗星")
	# 真内容：每样每级都有叫法、每种做法都理得出字
	var real: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	check(T.hobbies(real).size() >= 5, "内容里五条线都有")
	for it in T.hobbies(real):
		check(not T.line(real, str(it.line)).is_empty(), "没见过的线：%s" % it.line)
		for lv in range(1, 11):
			check(T.rank(it, lv) != "" and T.rank(it, lv) != "刚开始", "%s %d 级没有叫法" % [it.name, lv])
		check(T.lock(it.ways[0], 0, 40, []) != "" or T.gains(it.ways[0]) != "", "%s 的头一种写不出长什么" % it.name)


func _run() -> void:
	_texts()
	First.seen_all = true  # 不是来看怎么露面的：全摆着
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._start_preview()
	await process_frame
	check(not main.hobby.entry.visible, "离线逛逛不摆爱好")
	main.net = FakeNet.new()
	main.my_role = "qing"
	main.names = {"qing": "小满", "mei": "阿蘅"}
	main.offline_preview = false
	main.content["pursuits"] = DEMO
	main.life = {"turn": 60, "persons": {"qing": {"flags": []}, "mei": {"flags": []}}}
	main._stage_shown = str(load("res://scripts/ui/life_time.gd").at(60).stage)  # 别弹长大的那张卡
	main.world.age = 20
	main.modal.visible = false
	var ui: Control = main.hobby
	world(null)
	ui._process(0.1)
	check(not ui.entry.visible, "旧服务器（没有 free 这一栏）不摆入口")
	world({})
	ui._process(0.1)
	check(not ui.entry.visible, "只有一样可挑、还没碰过：先不摆入口")
	world({}, {"zz_flute": [0, 10, 0]})
	ui._process(0.1)
	check(ui.entry.visible and not ui.strip.visible, "认得 51 的：入口摆出来，顶上那条不摆")
	# 头一世、讲过怎么过日子了、还没练到过一级：小纸条指一下左下角，贴在按钮上头
	main.guide._first_life = true
	main.guide._done = {"goal": true, "auto": true, "walk": true, "need": true, "slot": true, "story": true, "night": true, "together": true, "free": true, "wait": true, "knock": true, "day": true}
	main.guide._tip.visible = false
	main.guide._since_tip = 99.0
	while main.fx.is_busy():
		main.fx._era_tap_at = 0.0
		main.fx.dismiss()
		await create_timer(0.3).timeout
	main.guide._first_times(main.world, main.last_world)
	check(main.guide._tip.visible and main.guide._tip_id == "hobby" and main.guide._tip.position.y + main.guide._tip.size.y < ui.entry.position.y, "头一世：小纸条指着「想做点什么」")
	main.guide._hide_tip()
	# 挑一样
	ui.open()
	check(main.modal.visible and main.modal_body.has_node("FreePick"), "点开是挑的那一页")
	await process_frame
	# 头一页：一样一张，点一下就开始，会的几种自己换着来；练过的右边多一条，翻进去挑做法
	var cards := all(Shelf.Card)
	check(cards.size() == 1 and cards[0].title == "笛子" and cards[0].sub == "吹长音" and not cards[0].more, "没升过级的：写头一种做法，不摆「做法」")
	cards[0].pressed.emit()
	check(sent({"do": "zz_flute", "way": "mix"}) == 1 and not main.modal.visible, "点一下就开始")
	world({}, {"zz_flute": [1, 40, 0]})
	ui.open()
	await process_frame
	check(all(Shelf.Card)[0].more and all(Shelf.More).size() == 1 and all(Bits.WayTicket).is_empty(), "升过级的：右边一条翻进去")
	all(Shelf.More)[0].pressed.emit()
	await process_frame
	await process_frame
	check(ui._line == "music" and all(Shelf.Card).is_empty(), "翻到了这一样的做法")
	var tickets: Array = main.modal_body.find_children("*", "BaseButton", true, false).filter(func(b): return b is Bits.WayTicket)
	check(tickets.size() == 4 and tickets[2].disabled and not tickets[1].disabled, "头一张轮着来，后头三种做法，没开的点不动")
	check(tickets[0].title == "轮着来" and not tickets[0].disabled, "轮着来排头一张")
	tickets[0].pressed.emit()
	check(sent({"do": "zz_flute", "way": "mix"}) == 2, "轮着来发 mix")
	check(T.doing(main.content, {"id": "zz_flute", "way": "zz_blow", "st": "do", "mix": true}) == "吹长音", "顶上写这会儿做的那种")
	ui.open()
	ui.look("music", "zz_flute")
	await process_frame
	await process_frame
	tickets = main.modal_body.find_children("*", "BaseButton", true, false).filter(func(b): return b is Bits.WayTicket and not b.is_queued_for_deletion())
	tickets[1].pressed.emit()
	check(sent({"do": "zz_flute", "way": "zz_blow"}) == 1 and not main.modal.visible, "点一下就开始，页自己合上")
	# 做着
	world(doing(), {"zz_flute": [1, 40, 0]})
	main._process(0.1)
	ui._process(0.1)
	check(ui.on() and ui.strip.visible and ui.stop_key.visible and not ui.entry.visible, "停下来了：顶上那条、右下角的按钮")
	check(not main.action_btn.visible and not main.slot_btn.visible and not main.goal_panel.visible, "平常日子的按钮、关口纸带收着")
	check(main.world.led and main.world.hush, "人由服务器领着，点位不画")
	check(is_equal_approx(main.hud.minute, 800.0) and is_equal_approx(main.world.minute, 800.0), "钟走停下来这边的")
	check(main.world.doing_names == {"qing": "吹长音"}, "头上写做法自己的名字")
	var b0: float = ui._bar
	for i in 20:
		ui._process(0.1)
	check(ui._bar > b0, "两轮中间条也在往前爬")
	while main.fx.is_busy():  # 头一回见面那张整屏的卡
		main.fx._era_tap_at = 0.0
		main.fx.dismiss()
		await create_timer(0.3).timeout
	# 过了一轮
	var pops: int = main.juice.get_child_count()
	world(doing({"m": 0, "k": 2, "last": {"xp": 12.0, "s": {"mind": 0.03}, "money": 0, "say": "这一口气长了", "lv": 2, "rank": "成调了", "open": ["桥上吹"],
		"made": {"title": "一支曲子", "text": "吹完了。", "q": 70, "with": false}}}), {"zz_flute": [2, 3, 0]})
	check(main.juice.get_child_count() >= pops + 2, "飘熟练度和心智")
	check(str(ui._say.qing.text) == "这一口气长了", "头上冒一句")
	ui._process(0.1)
	check(ui._shown is Bits.LevelUp, "先演升级")
	# 升级那张：哪样爱好、哪一级的叫法都写得全，也不宽过两排按钮当中
	var cut := []
	for h in main.content.get("pursuits", {}).get("list", []):
		for i in (h.ranks as Array).size():
			var up := Bits.LevelUp.new(P.QING, str(h.name), i + 1, str(h.ranks[i]), [])
			if up.rank_x() + P.display().get_string_size(up.rank, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_BODY).x > up.size.x - 24.0 or up.size.x > 1000.0:
				cut.append(up.accessibility_name)
			up.free()
	check(cut.is_empty(), "升级那张写不全：%s" % str(cut))
	var bar: Rect2 = ui._shown.get_rect()
	check(bar.position.x > ui.go_key.get_rect().end.x and bar.end.x < ui.swap_key.position.x, "升级那张在两边按钮当中，谁也不压")
	# 头一世的小纸条讲的都是往前过日子：岁数停着的时候让开，也不出新的
	main.guide._tip.visible = true
	main.guide._tip_id = "auto"
	main.guide._process(0.1)
	check(main.guide._tip.modulate.a == 0.0, "停下来做爱好：小纸条让开")
	main.guide._tip.visible = false
	# 性子、外号那两张要我说一句的卡也等一等：别在他正练着的时候盖上来
	main.natures.list = [{"at": 19, "mine": null, "ta": true}]
	main.nicks.view = {"ask": "new", "answer": false, "mine": null, "theirs": null, "list": [], "max": 4}
	for i in 40:
		main.natures._process(0.5)
		main.nicks._process(0.5)
	check(not main.modal.visible, "正练着，不拿卡来问")
	main.natures.reset()
	main.nicks.reset()
	ui._shown.pressed.emit()
	check(sent({"do": "zz_flute", "way": "zz_street"}) == 1, "点升级那张，换成新开的做法")
	world(doing({"k": 2, "last": {"xp": 12.0, "s": {}}}), {"zz_flute": [2, 3, 0]})
	var n: int = ui._queue.size()
	world(doing({"k": 2, "last": {"xp": 12.0, "s": {}, "lv": 2}}), {"zz_flute": [2, 3, 0]})
	check(ui._queue.size() == n, "同一轮不听第二遍")
	for i in 30:
		await process_frame
	main._toast("楼上有人跟着哼了两句")
	await create_timer(0.5).timeout  # 它是从下头升上来的
	check(main.toast.get_global_rect().end.y < ui.go_key.get_global_rect().position.y, "提示条让开「接着往前过」")
	main.hush_toast()
	# 停、接着、往前过
	ui.stop_key.pressed.emit()
	check(sent({"stop": true}) == 1, "停下")
	world({"day": 2, "min": 830, "night": false, "spd": 3, "who": {}}, {"zz_flute": [2, 3, 0]})
	ui._process(0.1)
	check(not main.world.led and ui.on() and ui.stop_key.title == "接着做", "停了手：岁数还停着，人归自己走，按钮是接着做")
	ui.stop_key.pressed.emit()
	check(sent({"do": "zz_flute", "way": "zz_blow"}) == 2, "接着做刚才那样")
	ui.go_key.pressed.emit()
	check(sent({"go": true}) == 1, "接着往前过")
	# 十级往上：条接着走，满一层有横幅
	var high := doing()
	high.who.qing["last"] = {"xp": 10.0, "s": {"charm": 0.04}, "money": 0, "ring": 3}
	high.who.qing["k"] = 77
	var before: int = ui._queue.size()
	world(high, {"zz_flute": [10, 20, 0, 3]})
	ui._process(0.1)
	check(ui.strip.k < 0.6 and ui.strip.rank == "功夫第 3 层" and ui.strip.sub.begins_with("功夫第 4 层"), "到顶以后条还在走：%s，%s" % [ui.strip.rank, ui.strip.sub])
	check(ui._queue.size() > before or ui._shown != null and ui._shown.get("ring") == 3, "满一层有横幅")
	# 坎
	var hard := doing()
	hard.who.qing["wall"] = {"lv": 4, "left": 6, "text": "老是断在同一个地方", "fee": 8}
	world(hard, {"zz_flute": [3, 91, 0]})
	ui._process(0.1)
	check(ui.ask_box.get_child_count() == 4 and ui.strip.sub.contains("6 轮"), "卡住了：三个办法，条上写还要几轮")
	check(str(ui.ask_box.get_child(2).text).contains("花 " + load("res://scripts/ui/money.gd").text(8.0)), "找人教要多少钱写在按钮上")
	(ui.ask_box.get_child(1) as Button).pressed.emit()
	check(sent({"wall": "grind"}) == 1 and ui.ask_box.get_child_count() == 0, "点了就收")
	hard.who.qing.wall["how"] = "grind"
	world(hard, {"zz_flute": [3, 93, 0]})
	check(ui.ask_box.get_child_count() == 0, "挑过了不再问")
	# 有人来问一句：两样挑一样，只问我、答完就收
	var kn := doing()
	kn["knock"] = {"role": "mei", "id": "ak_a", "text": "雨下起来了", "options": ["去收", "随它去"]}
	world(kn, {"zz_flute": [2, 3, 0]})
	check(ui.ask_box.get_child_count() == 0, "问 TA 的，我这边不摆")
	kn.knock.role = "qing"
	world(kn, {"zz_flute": [2, 3, 0]})
	check(ui.ask_box.get_child_count() == 3, "问我的：一句话两个按钮")
	ui._process(0.1)
	check(ui.ask_box.modulate.a == 0.0, "头一帧字还没排版，先不露出来")
	ui._process(0.1)
	check(ui.ask_box.modulate.a == 1.0, "排好了再摆")
	(ui.ask_box.get_child(2) as Button).pressed.emit()
	check(sent({"pick": 1}) == 1 and ui.ask_box.get_child_count() == 0, "点了就收")
	world(kn, {"zz_flute": [2, 3, 0]})
	check(ui.ask_box.get_child_count() == 0, "服务器还没撤，也不再摆一遍")
	check(ui._halve("锉过的那块方铁，曹师傅拿来压图纸了。新机器的图，一块儿看？") == "锉过的那块方铁，曹师傅拿来压图纸了。\n新机器的图，一块儿看？" and ui._halve("尝尝咸淡？") == "尝尝咸淡？", "三个按钮的话长了折成两行")
	# 「听 TA 的」：点了换 TA 看，我这边等着；TA 没顾上，还给我自己定
	kn.knock = {"role": "qing", "id": "ak_c", "text": "尝尝咸淡？", "options": ["淡了", "正好", "听小满的"]}
	world(kn, {"zz_flute": [2, 3, 0]})
	(ui.ask_box.get_child(3) as Button).pressed.emit()
	check(sent({"pick": 2}) == 1, "第三样发出去的是 2")
	kn.knock = {"role": "mei", "from": "qing", "id": "ak_c", "text": "阿蘅问你的主意：\n尝尝咸淡？", "options": ["淡了", "正好"]}
	world(kn, {"zz_flute": [2, 3, 0]})
	check(ui.ask_box.visible and ui.ask_box.get_child_count() == 1, "问了 TA：只摆一句等着，没有按钮")
	kn.knock = {"role": "qing", "id": "ak_c_b", "text": "小满没顾上，你自己定。\n尝尝咸淡？", "options": ["淡了", "正好"]}
	world(kn, {"zz_flute": [2, 3, 0]})
	check(ui.ask_box.get_child_count() == 3, "TA 没顾上，还给我")
	kn.knock = {"role": "qing", "from": "mei", "id": "ak_d", "text": "小满问你的主意：\n尝尝咸淡？", "options": ["淡了", "正好"]}
	world(kn, {"zz_flute": [2, 3, 0]})
	check(ui.ask_box.get_child_count() == 3, "TA 问我的主意：两样给我挑")
	kn.erase("knock")
	kn["visit"] = {"n": 90, "text": "TA 那边的话", "role": "mei"}
	main.hush_toast()
	world(kn, {"zz_flute": [2, 3, 0]})
	check(not main.toast_label.text.contains("TA 那边的话"), "TA 答完的那一句不给我看")
	# TA 想走、TA 叫我
	var f := doing()
	f["ask"] = {"by": "mei", "left": 3, "more": 2}
	world(f, {"zz_flute": [2, 3, 0]})
	check(ui.ask_box.get_child_count() == 3, "TA 想走：再待三天、现在就走")
	# 升级那张已经贴着底边摆出来了，问话才到：往上让，别盖住要点的按钮
	ui._queue = []
	ui.ask_box.visible = false
	ui._show_level({"id": "zz_flute", "lv": 2, "rank": "成调了", "open": []})
	await create_timer(0.5).timeout
	for i in 60:
		ui._process(0.05)
	check(ui.ask_box.visible and ui._shown.get_rect().end.y < ui.ask_box.position.y, "升级那张让开问话的按钮：%s / %s" % [ui._shown.get_rect(), ui.ask_box.get_rect()])
	(ui.ask_box.get_child(1) as Button).pressed.emit()
	check(sent({"stay": true}) == 1, "再待三天")
	world({}, {"zz_flute": [2, 3, 0]})
	check(not ui.on() and main.world.minute < 600.0 and ui.ask_box.get_child_count() == 0, "接着往前过了：钟回到冻着的那一天")
	# 「停了几天」那张摆着的时候，「就这么过」那一排已经回来了：站到它们上头
	if is_instance_valid(ui._shown):
		ui._shown.free()
	ui._queue = []
	ui._sum = {"days": 2, "rows": [["zz_flute", "zz_blow", 1, 2, 3]]}
	ui._bye()
	ui._process(0.05)
	await create_timer(0.5).timeout
	for i in 60:
		ui._process(0.05)
	check(ui._shown is Bits.Bye and ui._shown.get_rect().end.y < main.slot_btn.position.y, "停了几天那张不压底下的按钮：%s / %s" % [ui._shown.get_rect(), main.slot_btn.get_rect()])
	main._toast("「开门喊一声」这一段刚做过，等下一段吧，别急着再按一回")
	for i in 60:
		await process_frame
		ui._process(0.05)
	check(not ui._shown.get_rect().intersects(main.toast.get_rect()), "也不压着左下角的小纸条：%s / %s" % [ui._shown.get_rect(), main.toast.get_rect()])
	main.hush_toast()
	ui._shown.free()
	ui.on_msg({"ask": "duo", "by": "mei", "id": "zz_flute", "way": "zz_blow"})
	check(ui.ask_box.get_child_count() == 3, "TA 叫我一起")
	main._toast("旁边有人说：哟，今儿这身……挺好，挺好。街口那家新开的，回头一块儿去看看。")
	for i in 40:
		await process_frame
	check(ui.ask_box.visible and not main.toast.get_rect().intersects(ui.ask_box.get_rect()), "小纸条不压着问话：%s / %s" % [main.toast.get_rect(), ui.ask_box.get_rect()])
	main.hush_toast()
	(ui.ask_box.get_child(1) as Button).pressed.emit()
	check(sent({"do": "zz_flute", "way": "zz_blow", "duo": true}) == 1, "坐下一起")
	check(T.calling("小满", {"name": "弹给 TA 听", "near": "hear"}) == "小满要弹给你听", "叫我去听")
	check(T.doing({}, {"st": "hear"}) == "坐在旁边听", "听着的那个")
	ui.on_msg({"ask": "near", "by": "mei", "id": "zz_flute", "way": "zz_blow"})
	check(ui.ask_box.visible, "叫我过去")
	ui._go_near()
	check(sent({"near": true}) == 1 and not ui.ask_box.visible, "过去")
	ui._process(0.1)
	check(ui.entry.visible, "入口又回来了")
	# 站着做的，话摆在脸旁边：不盖脸，不压角上的牌子
	var face := Rect2(660, 200, 150, 150)
	var strip := Rect2(404, 28, 1016, 112)
	var room := Rect2(0, 200, 1920, 740)
	for words in ["听", "《敲三下》又弹了一遍", "这一句唱给楼上的，也唱给楼下的，都听听"]:
		for left in [true, false]:
			var need: Vector2 = ui.Speech.size_of(ui.P.font(), words)
			var put: Array = ui.beside(face, need, room, left, strip, 324.0, 284.0)
			var r: Rect2 = ui.Speech.rect_at(put[0], need, put[1], Vector2.LEFT if left else Vector2.RIGHT)
			check(not r.intersects(face), "「%s」没盖住脸" % words)
			check(not r.intersects(Rect2(32, 28, 352, 296)), "「%s」没压着左上角的牌子" % words)
	_aims(ui)
	_tells(ui)
	_bye(ui)
	_parts(ui)
	_firsts(ui)
	_town(ui)
	main._leave_world()
	check(not ui.on() and not ui.entry.visible, "离开河畔里都收掉")
	if fails == 0:
		print("✓ unit_free：挑一样就一直做、条往前爬、升级能换、停和接着往前过、两个人商量")
	main.net.free()
	main.net = null
	quit(1 if fails > 0 else 0)
