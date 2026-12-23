extends SceneTree
## 投胎的头一屏「推门」（ui/birth_page.gd）：godot --headless --path client -s res://tests/unit_birth.gd
## 查：越富的门越沉；低的那家先开、高的后开，同一等一块儿开；头等那扇一个人推不动，要等 TA；
## 家境一直是服务器给的那一等；TA 不在也走得完；手点快了跳不过整间屋那一眼；两家都摆出来了再点才翻走；
## 怎么玩的卡盖着时不动；投胎页翻走了跟着撤；旧服务器不发 home 就没有这一屏。

const BirthPage := preload("res://scripts/ui/birth_page.gd")
const HomeStrip := preload("res://scripts/ui/home_strip.gd")

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _home(tier: int, place: String) -> Dictionary:
	return {"tier": tier, "rank": BirthPage.RANKS[tier], "name": "家", "place": place, "map": ["yard", "tongzi", "building", "compound", "villa"][tier], "line": "一句话。", "shots": ["一", "二", "三"]}


func _press(page: Control, on := true) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = on
	page._gui_input(e)


## 走一整遍：hand(page) 每一步先动手。返回 {order: 先后看了谁家, t, cues, page}
func _play(mine: int, theirs: int, hand: Callable, quick := false) -> Dictionary:
	var rolls := {"qing": {"familyId": "a", "home": _home(mine, "甲")}, "mei": {"familyId": "b", "home": _home(theirs, "乙")}}
	var page := BirthPage.new()
	page.setup(HomeStrip.of(rolls, {"qing": "小满", "mei": "阿蘅"}, "qing", "mei", [{"id": "a", "name": "葛家"}, {"id": "b", "name": "盛家"}]), quick)
	var cues: Array = []
	page.sound = func(cue: String, _db: float, _pitch: float) -> void: cues.append(cue)
	root.add_child(page)
	page.set_process(false)
	var order: Array = []
	var was := ""
	for i in 900:
		hand.call(page)
		page.advance(0.05)
		if page.phase == "look" and (was != "look" or order[-1] != page._now):
			order.append(page._now)
		was = page.phase
		if page.settled():
			break
	return {"order": order, "t": page._t, "cues": cues, "page": page}


func _initialize() -> void:
	var heavier := true
	for i in range(1, BirthPage.NEED.size()):
		heavier = heavier and BirthPage.NEED[i] > BirthPage.NEED[i - 1]
	check(BirthPage.NEED.size() == 5 and heavier, "越富的门越沉")
	check(BirthPage.gap_line(_home(0, "大杂院"), _home(4, "小洋楼")).begins_with("差了四等"), "隔着几等说得对")
	check(BirthPage.gap_line(_home(2, "老楼"), _home(2, "老楼")).contains("门对着门"), "住一栋楼的说门对门")
	check(HomeStrip.of({"qing": {}, "mei": {}}, {}, "qing", "mei").is_empty(), "旧服务器不发 home：没有这一屏")
	_page.call_deferred()


func _page() -> void:
	var hold := func(page: Control) -> void: page._me(true)
	var idle := func(_page: Control) -> void: pass
	for a in 5:
		for b in 5:
			var r := _play(a, b, hold)
			var want: Array = [0, 1] if a <= b else [1, 0]
			check(r.order == want and r.page.settled(), "%d 对 %d：低的先开、两家都看到（%s）" % [a, b, r.order])
			check(r.page.rows[0].home.tier == a and r.page.rows[1].home.tier == b, "%d 对 %d：推门不改家境" % [a, b])
			var top := maxi(a, b) == 4
			check(r.cues.count("gate_top") == int(a == 4) + int(b == 4) and r.cues.has("gate_gold") == top, "%d 对 %d：金光只给头等（%s）" % [a, b, r.cues])
			check(float(r.t) < (24.0 if top else 18.0), "%d 对 %d：%.1f 秒走完" % [a, b, r.t])
			r.page.free()
	# 头等的那句曲子：灭灯那一刻叫，黑多久静多久；只叫一回；响了锣鼓往后让
	for q in [false, true]:
		var songs: Array = []
		var dark := [0.0, 0.0]
		var loud := {}
		var rich := BirthPage.new()
		rich.setup([{"who": "小满", "color": Color.WHITE, "home": _home(4, "甲")}, {"who": "阿蘅", "color": Color.WHITE, "home": _home(1, "乙")}], q)
		rich.burst = func(id: String, hush: float) -> bool:
			songs.append([id, hush])
			dark[0] = rich._t
			return true
		rich.sound = func(cue: String, db: float, _pitch: float) -> void:
			loud[cue] = db
			if cue == "gate_gold":
				dark[1] = rich._t
		root.add_child(rich)
		rich.set_process(false)
		for i in 2000:
			rich._me(true)
			rich.advance(0.01)
			if rich.settled():
				break
		check(songs.size() == 1 and songs[0][0] == "rich", "头等的曲子只叫一回（%s）" % [songs])
		check(songs.size() == 1 and absf(dark[1] - dark[0] - float(songs[0][1])) < 0.03, "曲子和金光一起砸下来（静 %s 秒，黑 %.2f 秒）" % [songs, dark[1] - dark[0]])
		check(float(loud.get("gate_gold", 0.0)) == -8.0 and float(loud.get("gate_push", 0.0)) > -8.0, "曲子响了，锣鼓让一让")
		rich.free()
	# 我一下没碰：自己也开得了，不会卡在这儿
	var still := _play(1, 3, idle)
	check(still.page.settled(), "谁都不按也走得完（%.1f 秒）" % still.t)
	still.page.free()
	# 第二世起快一些
	var again := _play(0, 4, hold, true)
	check(again.page.settled() and float(again.t) < 13.0, "第二世起快一些（%.1f 秒）" % again.t)
	again.page.free()
	# 头等那扇一个人推不动：TA 在线、没松过手也没推，就一直等
	var said: Array = []
	var page := BirthPage.new()
	page.setup([{"who": "小满", "color": Color.WHITE, "home": _home(4, "甲")}, {"who": "阿蘅", "color": Color.WHITE, "home": _home(0, "乙")}])
	page.tell = func(on: bool) -> void: said.append(on)
	root.add_child(page)
	page.set_process(false)
	_press(page)
	for i in 60:
		page.ta_push(false)
		page.advance(0.05)
	check(page.phase == "push" and not page._open[0] and page._push[0] <= BirthPage.HELP_FROM + 0.01, "头等的门一个人推不开，等 TA")
	page.ta_push(true)
	for i in 30:
		page.ta_push(true)
		page.advance(0.05)
	check(page._open[1] and not page._open[0], "TA 一推，TA 那扇先开")
	check(said == [true, false], "我按下、门开了，各告诉 TA 一声（%s）" % [said])
	# 看着这家的时候手点快了：先跳到整间屋，不会一下点没了
	while page.phase != "look":
		page.advance(0.05)
	page.advance(0.4)
	_press(page, false)
	_press(page)
	check(page.phase == "look" and page.show_._cut_at()[0] == page.show_.beats(1).size() - 1, "点一下：直接看整间屋")
	_press(page, false)
	_press(page)
	check(page.phase == "look", "章还没盖稳，再点也不走")
	page.free()
	# 两家摆出来以后点一下翻走；上面还盖着卡不动；投胎页翻走了跟着撤
	var done := _play(2, 2, hold)
	_press(done.page, false)
	_press(done.page)
	check(done.page._going, "两家都摆出来了：点一下翻过去")
	done.page.queue_free()
	var busy := [true]
	var gone := [false]
	var left := BirthPage.new()
	left.setup(done.page.rows)
	left.hold = func() -> bool: return busy[0]
	left.gone = func() -> bool: return gone[0]
	root.add_child(left)
	left._process(0.1)
	check(left._t == 0.0, "上面还盖着卡：不动")
	gone[0] = true
	left._process(0.1)
	check(left.is_queued_for_deletion(), "投胎页翻走了跟着撤")
	await process_frame
	if fails == 0:
		print("✓ 推门：越富越沉，低的先开，头等要两个人推，家境一直是服务器给的那一等，谁都不按也走得完")
	quit(1 if fails > 0 else 0)
