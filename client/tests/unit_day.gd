extends SceneTree
## 一天的行动循环（客户端这一半）：
##   - 行动按钮的小字：花多久、累多少、长什么；剩的时间不够一整回写「只够做一截」
##   - 一天收工的小结卡：时间条、长了多少、离下一道关、照这样还要几个日子（来得及 / 得再加把劲 / 明天就是那一天）
## 跑：godot --headless --path client -s res://tests/unit_day.gd

const Main := preload("res://scripts/main.gd")
const DayCard := preload("res://scripts/ui/day_card.gd")
const GoalPanel := preload("res://scripts/ui/goal_panel.gd")
const WorldView := preload("res://scripts/world/world_view.gd")
const P := preload("res://scripts/ui/palette.gd")
const ActionText := preload("res://scripts/ui/action_text.gd")
const ActionDock := preload("res://scripts/action_dock.gd")
const EventCards := preload("res://scripts/ui/event_cards.gd")
const InfoCards := preload("res://scripts/ui/info_cards.gd")

var _failed := 0


func _init() -> void:
	_cost()
	_card()
	_missed()
	_menu()
	if _failed == 0:
		print("✓ 一天的行动：按钮写清花多久、累多少、长什么 / 只够做一截 / 小字摆不下先拿掉精力、留住尾巴 / 孩子的关口不写爹妈的路 / 小结卡的时间条和「照这样还要几个日子」/ 点位菜单的牌子和「几点才有」/ 上课的学费和回数、纸带和收工页上的本事")
	quit(1 if _failed > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("✗ ", what)


func _cost() -> void:
	var study := {"id": "study", "label": "写作业", "minutes": 90, "needs": {"energy": -10, "mood": -6}, "stats": {"mind": 0.4}}
	var c: Array = ActionText.act_cost(study, 240.0, 0.56)
	_check(c[0] == "一个半钟头", "时长：%s" % c[0])
	_check(c.has("精力 -6"), "精力按摊到一回的算：%s" % str(c))
	_check(c.has("长心智"), "长什么：%s" % str(c))
	var short: Array = ActionText.act_cost(study, 30.0, 0.56)
	_check(str(short[0]).begins_with("30 分钟") and str(short[0]).contains("一截"), "剩半个钟头：%s" % short[0])
	var roof := {"id": "play_roof", "minutes": 60, "needs": {"mood": 12, "energy": -4}, "stats": {}}
	var r: Array = ActionText.act_cost(roof, 240.0, 1.0)
	_check(r.has("心情好"), "不长属性的写心情：%s" % str(r))
	var work := {"id": "work", "minutes": 120, "money": 2, "needs": {"energy": -12}, "stats": {"body": 0.15, "mind": 0.1}}
	_check(ActionText.act_cost(work, 240.0).has("挣 2 块"), "挣钱的写挣多少")
	# 上班那天的三种过法（服务器 shift.ts 发来的 ways）：牌子排在最前头，代价写在按钮上；老服务器只写几点
	_check(ActionText.duty_cost({"until": 720, "money": 9.1, "energy": -8.4}) == ["到 12:00", "挣 9 块", "精力 -8"], "半天假写几点、挣多少、多累")
	_check(ActionText.duty_cost({"until": 1110}) == ["到 18:30"], "老服务器不发钱和累，只写几点")
	_check(ActionDock.head_off({}) and ActionDock.head_off({"id": "chess", "_late": true}) and not ActionDock.head_off({"id": "duty", "duty": true}), "头一件是上班，大按钮就写上班")
	# 顺手的事一段只做一回：做过了、饱着，大按钮先摆别的，那块小牌子灰着
	var bun := {"id": "breakfast", "quick": true, "needs": {"hunger": 30}}
	var fed := {"quick": ["qing:breakfast", "mei:wash"], "needs": {"qing": {"hunger": 40}, "mei": {"hunger": 95}}}
	_check(ActionDock.quick_off(fed, "qing", bun) and ActionDock.quick_off(fed, "mei", bun), "做过了、饱着：让给菜单上别的")
	_check(not ActionDock.quick_off({}, "qing", bun) and not ActionDock.quick_off(fed, "mei", {"id": "feast", "needs": {"hunger": 30}}), "没做过、不是顺手的事：照旧能按")
	var plain_menu := [{"id": "duty", "duty": true}, {"id": "tutor", "_late": true}, {"id": "eat_out"}]
	_check(ActionDock.menu_picks(plain_menu).map(func(a): return a.id) == ["tutor", "eat_out"], "上学那天牌子照旧，上学不摆")
	var ways := [{"id": "duty", "duty": true}, {"id": "duty:push", "duty": true, "menu": true}, {"id": "duty:half", "duty": true, "menu": true}, {"id": "tutor", "_late": true}, {"id": "eat_out"}]
	_check(ActionDock.menu_picks(ways).map(func(a): return a.id) == ["duty", "duty:push", "duty:half", "eat_out"], "上班那天三种过法排在前头，不在钟点上的让开")
	# 来早了：上班那张灰着、写几点开始，三种过法先不摆；大按钮让给这会儿做得了的事
	var early := [{"id": "duty", "duty": true, "_late": true, "_from": 480}, {"id": "duty:half", "duty": true, "menu": true, "_late": true, "_from": 480}, {"id": "eat_out"}]
	_check(ActionDock.menu_picks(early).map(func(a): return a.id) == ["duty", "eat_out"], "没到点的上班只留一张灰的")
	_check(ActionDock.head_off(early[0]) and ActionText.late_text(early[0]) == "还没到点，08:00 开始", "没到点按之前就写着：%s" % ActionText.late_text(early[0]))
	var v := WorldView.new()
	v.my_role = "qing"
	v.actions = {"duty": {"id": "duty", "label": "上班", "duty": true}, "eat_out": {"id": "eat_out", "label": "吃一套"}}
	v.duties = {"qing": {"open": true, "spot": "shop", "label": "看店", "slots": [2, 3], "until": 1080}}
	var shop := {"id": "shop", "actions": ["duty", "eat_out"]}
	v.slot = 1
	_check(str(v.action_of(shop).id) == "eat_out" and str(v.head_of(shop).id) == "duty", "来早了：先摆做得了的，点它要说清点的是哪件（服务器头一件还是上班）")
	_check(bool(v.actions_of(shop)[0].get("_late", false)) and str(v.action_of({"id": "shop", "actions": ["duty"]}).label) == "看店", "只有上班这一件：照样摆着，是灰的")
	v.slot = 2
	_check(str(v.action_of(shop).id) == "duty" and not v.actions_of(shop)[0].has("_late"), "到点了：大按钮就是上班")
	v.free()
	_check(ActionText.duration_text(60) == "一个钟头" and ActionText.duration_text(120) == "两个钟头" and ActionText.duration_text(45) == "45 分钟", "时长的说法")
	# 那行小字摆不下：不截尾巴（尾巴上是「和 TA 搭伴」「冲关口」），先拿掉精力，再拿掉心情好、要多久
	var f := P.font()
	var room := Main.ACTION_SIZE.x - 36.0 - 112.0 - 4.0
	var fits := func(t: String) -> bool: return f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x <= room
	var long_parts := ["一个钟头", "精力 -4", "长体魄、魅力", "和 TA 搭伴"]
	_check(not fits.call(" · ".join(long_parts)), "这一行本来摆不下（不然这个测试没在测东西）")
	var fitted := ActionText.fit_parts(f, long_parts, P.FS_CAPTION, room)
	_check(fitted == "一个钟头 · 长体魄、魅力 · 和 TA 搭伴", "先拿掉精力：%s" % fitted)
	_check(fits.call(fitted), "拿掉以后摆得下")
	var short_parts := ["一个钟头", "精力 -4", "长心智"]
	_check(ActionText.fit_parts(f, short_parts, P.FS_CAPTION, room) == "一个钟头 · 精力 -4 · 长心智", "摆得下的一截不少")
	var adult := ActionText.fit_parts(f, ["两个钟头", "精力 -12", "长体魄、心智", "一年挣 7200", "冲关口"], P.FS_CAPTION, room)
	_check(adult.ends_with("冲关口") and adult.contains("一年挣 7200") and fits.call(adult), "成年按年写的钱长一截也留得住尾巴：%s" % adult)
	var learn := ActionText.fit_parts(f, ["学费 600 · 第 2 / 6 回", "学成「找个正经事由」低 5 分", "两个钟头", "精力 -8", "长心智", "冲关口"], P.FS_CAPTION, room)
	_check(learn.begins_with("学费 600") and fits.call(learn), "上课的：学费那一截留在最前头：%s" % learn)
	_check(ActionText.fit_parts(f, ["这一句自己就比按钮宽得多得多得多得多得多得多得多得多得多得多得多得多"], P.FS_CAPTION, room) != "", "只剩一截摆不下：原样给出去，交给省略号")
	# 关口结果卡最底下那行：孩子的关口不写爹妈的路
	_check(EventCards.gate_track_line(false, "念重点初中") == "从今天起：念重点初中。", "自己的关口写今天起走哪条路")
	_check(EventCards.gate_track_line(true, "做买卖") == "", "孩子的关口不写（那是爹妈自己的路）")
	_check(EventCards.gate_track_line(false, "") == "", "认不出是哪条路就不写")
	_check(EventCards.gate_track_line(false, "坐办公室 · 组长", true) == "", "这一关没换路（成家、安家）不写")


func _card() -> void:
	var g := {"title": "小升初", "turns": 4, "line": "去重点班", "unit": "分", "have0": 62, "have": 65, "need": 74, "ok": false, "pace": 3}
	_check(DayCard.pace_text(g).contains("来得及"), "三个日子够得上、还剩四个：来得及")
	g.pace = 6
	_check(DayCard.pace_text(g).contains("加把劲"), "要六个、只剩四个：加把劲")
	# 要的日子比剩下的两倍还多：不说加把劲，照实说够不着，指一条近一点的（服务器的 alt）
	g.pace = 20
	var far := DayCard.pace_text(g)
	_check(not far.contains("加把劲") and far.contains("够不着") and far.contains("纸带"), "要二十个、只剩四个：够不着，没有 alt 让人看纸带：%s" % far)
	g.alt = {"line": "普通班", "unit": "分", "have": 65, "need": 68, "ok": false}
	_check(DayCard.pace_text(g).contains("近一点的是「普通班」，还差 3 分"), "指那条近一点的：%s" % DayCard.pace_text(g))
	g.alt = {"line": "普通班", "unit": "分", "have": 70, "need": 68, "ok": true}
	_check(DayCard.pace_text(g).contains("「普通班」已经够着了"), "近的那条已经够着了：守住它")
	g.erase("alt")
	g.pace = 2
	g.turns = 0
	_check(DayCard.pace_text(g).contains("明天就是") and not DayCard.pace_text(g).contains("加把劲"), "明天开考、今天挪过：不说加把劲")
	g.turns = 4
	g.erase("pace")
	_check(DayCard.pace_text(g).contains("没往上挪"), "今天没挪")
	g.turns = 0
	_check(DayCard.pace_text(g).contains("明天就是"), "明天开考")
	_check(DayCard.countdown(0) == "明天就是那一天" and DayCard.countdown(3) == "还剩 3 个日子", "倒计时")
	_check(DayCard.goal_line({"title": "中考", "line": "重点高中", "unit": "分", "have0": 70, "have": 72, "need": 76, "ok": false}).contains("今天 +2"), "TA 那一行写今天挪了几分")
	# 摆得出来：有时间条、有进度条
	var box := VBoxContainer.new()
	var e := {
		"gains": {"qing": {"mind": 0.4}},
		"spent": {"qing": [{"a": "study", "l": "写作业", "f": 930, "t": 1110}, {"a": "play_roof", "l": "楼顶放鸽子", "f": 1110, "t": 1170, "tg": true}], "mei": [{"a": "study", "l": "写作业", "f": 1110, "t": 1320}]},
		"goal": {"qing": {"title": "小升初", "turns": 4, "line": "去重点班", "unit": "分", "have0": 62, "have": 65, "need": 74, "ok": false, "pace": 3, "crossed": []}},
	}
	DayCard.build(box, e, "qing", "mei", {"mei": "梅"})
	var strips := 0
	var bars := 0
	var text := ""
	for c in box.get_children():
		if c is DayCard.DayStrip:
			strips += 1
		elif c is DayCard.GoalBar:
			bars += 1
		elif c is DayCard.Grew:
			text += c.words()
		elif c is Label:
			text += (c as Label).text
	_check(strips == 1, "有一条今天的时间")
	_check(text.contains("4 个钟头") and text.contains("和 TA 一起 1 个钟头"), "写今天花了多久、和 TA 一起多久：%s" % text)
	_check(text.contains("心智 +4"), "长了多少：%s" % text)
	box.free()
	# 旧服务器：没有 spent / goal，只写长了什么
	var old := VBoxContainer.new()
	DayCard.build(old, {"gains": {"qing": {}}}, "qing", "mei", {})
	_check(old.get_child_count() == 1, "旧服务器的那一条照样摆得出来")
	old.free()
	# 兜里净多了多少（服务器的 money）：上了一天班什么也没长，进账顶替「没长什么」；长了东西就跟在后面；攒钱的线上写过了不说第二遍
	var was_grown: bool = DayCard.Money.grown
	DayCard.Money.set_age(25)
	var said := func(e2: Dictionary) -> Array:
		var b2 := VBoxContainer.new()
		DayCard.build(b2, e2, "qing", "mei", {})
		var lines: Array = []
		for c in b2.get_children():
			if c is Label:
				lines.append((c as Label).text)
			elif c is DayCard.Grew:
				lines.append(c.words())
		b2.free()
		return lines
	var work: Array = said.call({"gains": {"qing": {}}, "money": {"qing": 24}})
	_check(work == ["这一年攒下 7200 块。"], "上了一天班：只写进账，不写没长什么：%s" % str(work))
	var both: Array = said.call({"gains": {"qing": {"mind": 0.4}}, "money": {"qing": 24, "mei": 3}})
	_check(both == ["心智 +4", "这一年攒下 7200 块。"], "长了东西：进账跟在后面，对门的钱不写：%s" % str(both))
	var out: Array = said.call({"gains": {"qing": {}}, "money": {"qing": -2}})
	_check(out == ["这一天没长什么，日子照样过去。", "这一年往外花了 600 块。"], "只花没挣：%s" % str(out))
	var bar_e := {"gains": {"qing": {}}, "money": {"qing": 24}, "goal": {"qing": {"title": "安家", "turns": 2, "line": "攒够首付", "unit": "块", "have0": 126, "have": 150, "need": 200, "ok": false, "pace": 3}}}
	var on_bar: Array = said.call(bar_e)
	_check(not "".join(on_bar).contains("攒下") and on_bar[0].begins_with("这一天没长什么"), "攒钱的线上已经写着今天 +7200 块：不说第二遍：%s" % str(on_bar))
	bar_e.goal.qing.unit = "分"
	_check("".join(said.call(bar_e)).contains("这一年攒下 7200 块。"), "下一道关不是攒钱：照说")
	DayCard.Money.grown = was_grown


## 点位菜单：菜单按 spots[].actions 的顺序列出这个人现在看得见的几件；不在钟点上的也列着、带 _late；默认是头一件现在就能做的
## 没碰上的那天：今天怎么错过的一句、亲近淡了多少；没有这一项（老服务器、见过面的那天）就不摆
func _missed() -> void:
	var texts := func(e: Dictionary, me: String) -> Array:
		var box := VBoxContainer.new()
		DayCard.build(box, e, me, "mei" if me == "qing" else "qing", {"qing": "小满", "mei": "阿蘅"})
		var out: Array = box.find_children("*", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text)
		box.free()
		return out
	var e := {"kind": "day", "missed": {"qing": {"t": "对门的灯已经黑了。", "v": 2.4}, "mei": {"t": "楼道里响起脚步声。", "v": 2.4}}}
	var q: Array = texts.call(e, "qing")
	_check(q.has("对门的灯已经黑了。") and q.has("没走动，亲近淡了 2。") and not q.has("楼道里响起脚步声。"), "没碰上的那天，各看各的一句：%s" % str(q))
	_check((texts.call(e, "mei") as Array).has("楼道里响起脚步声。"), "另一块屏幕是另一句")
	_check(not (texts.call({"kind": "day"}, "qing") as Array).any(func(t: String) -> bool: return t.contains("亲近")), "见过面的那天不提")


func _menu() -> void:
	const WV := preload("res://scripts/world/world_view.gd")
	var w = WV.new()
	w.actions = {
		"listen": {"id": "listen", "label": "喝茶听一段", "minutes": 40, "requires": {"minAge": 6, "hours": [540, 1260]}},
		"tea_box": {"id": "tea_box", "label": "在茶社包个座", "minutes": 90, "requires": {"minAge": 6, "flags": ["fam_rich"], "hours": [780, 1260]}},
		"tea_runner": {"id": "tea_runner", "label": "在茶社跑堂", "minutes": 120, "requires": {"minAge": 15, "maxAge": 29, "hours": [540, 1260]}},
		"cards": {"id": "cards", "label": "跟街坊打扑克", "minutes": 60, "requires": {"minAge": 18, "hours": [1110, 1320]}},
	}
	w.my_role = "qing"
	w.unlocks = {"qing": []}
	w.age = 17
	w.slot = 2
	var sp := {"id": "tea_seat", "actions": ["listen", "tea_box", "tea_runner", "cards"]}
	var ids: Array = []
	for a in w.actions_of(sp):
		ids.append(str(a.id))
	_check(ids == ["listen", "tea_runner"], "十七岁、没有家底：听一段、跑堂（包座要殷实人家，打扑克要成年）：%s" % [ids])
	_check(str(w.action_of(sp).get("id")) == "listen", "不点就是头一件")
	_check(str(w.action_of(sp, "tea_runner").get("id")) == "tea_runner", "点了跑堂就是跑堂")
	w.unlocks = {"qing": ["tea_box"]}
	w.slot = 0
	var early: Array = w.actions_of(sp)
	_check(early.size() == 3 and bool(early[0].get("_late", false)), "一早茶社没开：几件都列着，带着几点才有")
	_check(ActionText.late_text(early[0]) == "09:00–21:00 才有", "按钮上写几点才有：%s" % ActionText.late_text(early[0]))
	# 后添的事（menu）只在点到时做：头一件不在钟点上，不点还是头一件，不会掉到后添的那件上（和服务器一样）
	w.actions["boat"] = {"id": "boat", "label": "划船", "minutes": 60, "menu": true, "requires": {"minAge": 45, "hours": [540, 1080]}}
	w.actions["morning_walk"] = {"id": "morning_walk", "label": "遛弯", "minutes": 60, "requires": {"hours": [360, 540]}}
	w.age = 70
	w.slot = 2
	var lake := {"id": "lake_walk", "actions": ["morning_walk", "boat"]}
	_check(str(w.action_of(lake).get("id")) == "morning_walk", "下午不点：还是遛弯（不是时候），不去划船")
	_check(str(w.action_of(lake, "boat").get("id")) == "boat", "点了划船才划船")
	var chip := ActionText.menu_chip("在茶社跑堂", true, false)
	_check(chip.text == "在茶社跑堂", "牌子上写着那件事")
	chip.free()
	# 上课（content/skills.yaml）：服务器 WORLD.skills.open 里有才摆；按钮和牌子上写学费、上到第几回
	w.actions["learn_drive"] = {"id": "learn_drive", "label": "去驾校学车", "minutes": 120, "menu": true, "learns": "license", "requires": {"minAge": 18}}
	w.actions["night_cab"] = {"id": "night_cab", "label": "开夜班出租", "minutes": 120, "requires": {"minAge": 22, "flags": ["sk_license"]}}
	w.age = 30
	w.slot = 3
	var yard := {"id": "drive_yard", "actions": ["night_cab", "learn_drive"]}
	_check(w.actions_of(yard).is_empty(), "老服务器不发 skills：上课的不摆")
	w.skills = {"qing": {"got": [], "open": {"learn_drive": [0, 4, 25]}}}
	var drive: Array = w.actions_of(yard)
	_check(drive.size() == 1 and str(drive[0].id) == "learn_drive" and drive[0]._learn == [0, 4, 25], "报得了名：摆着，带着回数和学费：%s" % [drive])
	# 没驾照的人「开夜班出租」做不了：点位照样用得上，摆的是菜单上的「去驾校学车」；服务器不点菜单不会做它，所以 head_of 是空的（按下去要带上点的是哪件）
	_check(str(w.action_of(yard).get("id", "")) == "learn_drive", "驾校摆得出来：%s" % [w.action_of(yard)])
	_check(w.head_of(yard).is_empty(), "不点菜单服务器没有可做的：按下去带上 learn_drive")
	_check(WorldView.learn_text([0, 4, 25], 30.0) == "学费 25 块 4 回", "没报名：%s" % WorldView.learn_text([0, 4, 25], 30.0))
	_check(WorldView.learn_text([0, 4, 25], 10.0).ends_with("（钱不够）"), "交不起学费要说")
	_check(WorldView.learn_text([2, 4, 0], 0.0) == "上了 2/4 回", "报了名：%s" % WorldView.learn_text([2, 4, 0], 0.0))
	_check(WorldView.learn_text([1.5, 4, 0], 0.0) == "上了 1.5/4 回", "半回：%s" % WorldView.learn_text([1.5, 4, 0], 0.0))
	_check(WorldView.learn_text([0, 5, 0], 0.0) == "上 5 回", "不要钱的：%s" % WorldView.learn_text([0, 5, 0], 0.0))
	_check(WorldView.learn_chip([0, 4, 25]) == " 25 块" and WorldView.learn_chip([2, 4, 0]) == " 2/4" and WorldView.learn_chip([0, 5, 0]) == "", "牌子后面那一截")
	w.skills = {"qing": {"got": ["license"], "open": {}}}
	w.unlocks = {"qing": ["night_cab"]}
	var cab: Array = w.actions_of(yard)
	_check(cab.size() == 1 and str(cab[0].id) == "night_cab", "学会了：课不摆了，开出租摆出来")
	# 不在菜单上的课（夜校）：学会了、服务器不再发它，照常摆着，只是不写回数
	w.actions["night_class"] = {"id": "night_class", "label": "下了班去夜校", "minutes": 120, "learns": "diploma", "requires": {"minAge": 18}}
	var night: Array = w.actions_of({"id": "uni_night", "actions": ["night_class"]})
	_check(night.size() == 1 and not night[0].has("_learn"), "文凭到手：夜校照常去")
	w.skills = {"qing": {"got": [], "open": {"night_class": [2, 5, 0]}}}
	night = w.actions_of({"id": "uni_night", "actions": ["night_class"]})
	_check(night.size() == 1 and night[0].get("_learn") == [2, 5, 0], "没到手：写着上到第几回")
	w.skills = {"qing": {"got": ["license"], "open": {}}}
	# 纸带上的提示：哪样本事挪得动这条线
	var line := {"id": "jump", "unit": "分", "have": 60, "need": 64, "ok": false, "sk": [{"id": "license", "name": "驾照", "can": "有驾照", "d": -4, "n": 2, "times": 4}, {"id": "english", "name": "外语", "can": "会外语", "d": -5, "n": 0, "times": 5}]}
	_check(GoalPanel.skill_text(line) == "有驾照的低 4 分 · 你上了 2/4 回", "上到一半的先说：%s" % GoalPanel.skill_text(line))
	_check(GoalPanel.skill_drop(line) == -4.0, "尺上的空心旗画在低 4 分的地方")
	line.sk[0].n = 0
	_check(GoalPanel.skill_text(line) == "会外语的低 5 分", "都没上：说挪得多的：%s" % GoalPanel.skill_text(line))
	_check(GoalPanel.skill_text({"id": "x", "unit": "分"}) == "", "没有本事挪得动：不说")
	# 对门走了：纸带右边不再留 TA 那一头（实机 12-20：七十岁对门已经空了，纸带上还写着「不走这条 · 阿蘅」）
	_check(GoalPanel.shows_both(false, 1000.0), "两个人都在、够宽：两头都写")
	_check(not GoalPanel.shows_both(false, 700.0), "太窄：只写我的")
	_check(not GoalPanel.shows_both(true, 1000.0), "对门走了：只写我的")
	var Main = load("res://scripts/main.gd")
	_check(Main.partner_gone({"qing": {"x": 1}, "mei": null}, "qing", "mei"), "WORLD 里 TA 那一格是空的：走了")
	_check(not Main.partner_gone({"qing": {"x": 1}, "mei": {"x": 2}}, "qing", "mei"), "两个人都在")
	_check(not Main.partner_gone({}, "qing", "mei"), "WORLD 还没到：不算走了")
	_check(not Main.partner_gone({"qing": {"x": 1}}, "qing", "mei"), "没带 TA 那一格（旧服务器、离线逛逛）：不算走了")
	var goal := {"id": "m_rise", "title": "站住脚", "lines": [line], "also": {"id": "mk", "title": "孩子上学", "lines": []}}
	_check(ActionText.learn_gain(goal, "license") == "学成「站住脚」低 4 分", "按钮上：%s" % ActionText.learn_gain(goal, "license"))
	_check(ActionText.learn_gain(goal, "taiji") == "", "挪不动眼前这道关的不说")
	_check(ActionText.learn_gain(goal, "taiji", {"taiji": ["七十", -6, "分"]}) == "学成「七十」低 6 分", "往后看：眼前用不上的写后头最近用得着的那道关")
	_check(ActionText.learn_gain(goal, "license", {"license": ["挑大梁", -10, "分"]}) == "学成「挑大梁」低 10 分", "服务器往后看出来的说了算")
	_check(ActionText.learn_gain(goal, "cook", {"cook": ["成家", 0, "分"]}) == "", "挪不动的不说")
	# 一件事里上的课（暑假班报了书法）：结这件事的时候说一声
	_check(EventCards.learn_note([{"id": "brush", "l": "练字", "n": 3.0, "t": 5.0}]) == "练字 3/5 · 算报了名，剩下的自己去上", "事件里上的课：%s" % EventCards.learn_note([{"id": "brush", "l": "练字", "n": 3.0, "t": 5.0}]))
	_check(EventCards.learn_note([{"l": "练字", "n": 3.0, "t": 5.0}, {"l": "学算盘", "n": 2.0, "t": 4.0}]) == "练字 3/5　学算盘 2/4 · 算报了名，剩下的自己去上", "两样一起")
	_check(EventCards.learn_note(null) == "" and EventCards.learn_note([]) == "", "没有就不说")
	# 菜单里「本事」那一页：学到手的 / 眼下学得了的（挑花得最少的那处）/ 再大一些的
	var sk_content := {
		"skills": {"list": [
			{"id": "swim", "name": "游泳", "can": "会水"}, {"id": "music", "name": "一样乐器", "can": "会一样乐器"},
			{"id": "brush", "name": "一笔好字", "can": "写得一笔好字"}, {"id": "license", "name": "驾照", "can": "有驾照"},
			{"id": "run", "name": "长跑", "can": "练过长跑"}]},
		"map": {
			"zones": [{"id": "palace", "name": "少年宫"}, {"id": "tea", "name": "河畔茶社"}, {"id": "home", "name": "青家", "owner": "qing"}, {"id": "yard", "name": "驾校"}],
			"spots": [{"id": "p", "zone": "palace", "actions": ["piano", "learn_music"]}, {"id": "t", "zone": "tea", "actions": ["learn_music_tea"]},
				{"id": "d", "zone": "home", "actions": ["learn_brush"]}, {"id": "y", "zone": "yard", "actions": ["learn_drive"]}],
			"actions": [
				{"id": "piano", "label": "去少年宫学琴", "learns": "music", "money": -2, "requires": {"minAge": 6}},
				{"id": "learn_music", "label": "上少年宫的器乐班", "learns": "music", "requires": {"minAge": 6}},
				{"id": "learn_music_tea", "label": "跟茶馆的弦师学", "learns": "music", "requires": {"minAge": 9}},
				{"id": "learn_brush", "label": "铺开报纸练大字", "learns": "brush", "requires": {"minAge": 7}},
				{"id": "learn_drive", "label": "去驾校学车", "learns": "license", "requires": {"minAge": 18}},
				{"id": "learn_run", "label": "跟校队练长跑", "learns": "run", "requires": {"minAge": 8}}]}}
	var sk_view := {"got": ["swim"], "open": {"piano": [2.0, 6.0, 0.0], "learn_music": [2.0, 6.0, 0.0], "learn_music_tea": [2.0, 6.0, 0.0], "learn_brush": [0.0, 5.0, 2.0]},
		"use": {"brush": ["小升初", -2, "分"], "music": ["高考", 0, "分"]}}
	var pg := InfoCards.skills_page(sk_content, sk_view, 11)
	_check(pg.got.size() == 1 and str(pg.got[0].name) == "游泳" and str(pg.got[0].can) == "会水", "学到手的：%s" % str(pg.got))
	_check(pg.open.size() == 2 and str(pg.open[0].id) == "music" and str(pg.open[1].id) == "brush", "在学的排前头：%s" % str(pg.open))
	_check(str(pg.open[0].label) == "上少年宫的器乐班" and float(pg.open[0].per) == 0.0, "几处都教，挑学完花得最少的（琴房一回两块）：%s" % str(pg.open[0]))
	_check(int(pg.open[1].use_at) == 0 and int(pg.open[0].use_at) == -1, "挪的那道关排第几近：%s" % str(pg.open))
	_check(str(pg.open[1].where) == "家里" and str(pg.open[1].use) == "「小升初」低 2 分" and str(pg.open[0].use) == "", "自己家写家里 / 学成了哪道关低几分：%s" % str(pg.open[1]))
	_check(pg.later.size() == 1 and str(pg.later[0].name) == "驾照" and int(pg.later[0].age) == 18 and str(pg.later[0].where) == "驾校", "再大一些：%s（没处摆的长跑不列）" % str(pg.later))
	_check(Main.skills_how({"n": 0.0, "times": 5, "fee": 2.0, "per": 0.0}, 1.0) == "5 回 · 学费 2 块（钱不够）", Main.skills_how({"n": 0.0, "times": 5, "fee": 2.0, "per": 0.0}, 1.0))
	_check(Main.skills_how({"n": 2.0, "times": 6, "fee": 0.0, "per": 2.0}, 9.0) == "上了 2/6 回 · 一回 2 块", Main.skills_how({"n": 2.0, "times": 6, "fee": 0.0, "per": 2.0}, 9.0))
	_check(Main.skills_how({"n": 0.0, "times": 3, "fee": 0.0, "per": 0.0}, 0.0) == "3 回 · 不要钱", "不要钱的写明")
	# 今天该去的地方怎么走（WorldView.route_exits）：从床边到办公桌要过三张图，每一层只亮下一步该走的那个出口
	var ex := [
		{"id": "building.hall_down", "scene": "building", "at": [1500, 720], "to": "street", "arrive": [1700, 2760]},
		{"id": "building.hall_up", "scene": "building", "at": [1740, 720], "to": "building", "arrive": [1740, 260]},
		{"id": "building.roof_down", "scene": "building", "at": [1740, 260], "to": "building", "arrive": [1740, 720]},
		{"id": "street.upstairs", "scene": "street", "at": [1700, 2760], "to": "building", "arrive": [1500, 720]},
		{"id": "street.to_primary", "scene": "street", "at": [300, 2760], "to": "primary", "arrive": [100, 6760]},
		{"id": "street.to_river", "scene": "street", "at": [3000, 2760], "to": "river", "arrive": [100, 4760]},
		{"id": "river.to_street", "scene": "river", "at": [100, 4760], "to": "street", "arrive": [3000, 2760]},
		{"id": "river.to_across", "scene": "river", "at": [3560, 4760], "to": "across", "arrive": [60, 10760]},
		{"id": "across.to_river", "scene": "across", "at": [60, 10760], "to": "river", "arrive": [3560, 4760]},
		{"id": "village.to_street", "scene": "village", "at": [60, 30760], "to": "street", "arrive": [300, 2760]}]
	_check(WorldView.route_exits(ex, "building", 720.0, "across", 10760.0) == ["building.hall_down"], "家里：先下楼 %s" % str(WorldView.route_exits(ex, "building", 720.0, "across", 10760.0)))
	_check(WorldView.route_exits(ex, "building", 260.0, "across", 10760.0) == ["building.roof_down"], "在楼顶：先下楼道")
	_check(WorldView.route_exits(ex, "street", 2760.0, "across", 10760.0) == ["street.to_river"], "街上：往河边，不是往小学")
	_check(WorldView.route_exits(ex, "river", 4760.0, "across", 10760.0) == ["river.to_across"], "河边：过桥")
	_check(WorldView.route_exits(ex, "across", 10760.0, "across", 10760.0).is_empty(), "到了那一层：点位自己有波纹，出口不亮")
	_check(WorldView.route_exits(ex, "building", 720.0, "building", 260.0) == ["building.hall_up"], "要去的地方在楼顶：上楼顶")
	_check(WorldView.route_exits(ex, "street", 2760.0, "primary", 6760.0) == ["street.to_primary"], "上学：街上往小学")
	_check(WorldView.route_exits(ex, "street", 2760.0, "village", 30760.0).is_empty() and WorldView.route_exits(ex, "building", 720.0, "", 0.0).is_empty(), "走不到的、没有要去的地方：都不亮")
	# 今天别的图上有事：该走的那个出口底下挂上那句提示（WorldView.hint_exits）
	var hm := {"exits": ex, "scenes": [{"id": "river", "floors": [4760]}, {"id": "building", "floors": [260, 720]}], "zones": [{"id": "ice", "scene": "river", "floor": 0}, {"id": "roof", "scene": "building", "floor": 0}]}
	var ht := [{"zone": "ice", "text": "河边有人喊", "when": [930, 1110]}, {"zone": "roof", "text": "楼顶掉了毛", "role": "mei"}]
	_check(WorldView.hint_exits(hm, ht, "qing", "street", 2760.0, 0) == {"street.to_river": "傍晚：河边有人喊"}, "没到钟点写上是哪一段；只轮得到 TA 的不替我指：%s" % str(WorldView.hint_exits(hm, ht, "qing", "street", 2760.0, 0)))
	_check(WorldView.hint_exits(hm, ht, "mei", "building", 720.0, 3) == {"building.hall_down": "河边有人喊", "building.hall_up": "楼顶掉了毛"}, "正当时不写哪一段；隔两张图先下楼：%s" % str(WorldView.hint_exits(hm, ht, "mei", "building", 720.0, 3)))
	_check(WorldView.hint_exits(hm, ht, "qing", "street", 2760.0, 4).is_empty() and WorldView.hint_exits(hm, ht, "qing", "river", 4760.0, 3).is_empty(), "过了钟点、人已经在那张图上：不挂")
	var real: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	var desk: Dictionary = {}
	for real_sp in real.map.spots:
		if str(real_sp.id) == "office_desk":
			desk = real_sp
	_check(WorldView.route_exits(real.map.exits, "building", 720.0, str(desk.scene), float(desk.at[1])) == ["building.hall_down"], "真地图：从三楼去办公室先下楼")
	# 这会儿该奔哪儿（WorldView.aim）：有日程是日程；晚上人醒着、手上没事是回去睡觉；点一下贴边的箭头就走过去（walk_to_aim）
	var wv = WorldView.new()
	var Act = load("res://scripts/world/actor.gd")
	var man = Act.new()
	wv.map = real.map
	wv.my_role = "qing"
	wv.actors = {"qing": man}
	for z in real.map.zones:
		if z.has("owner") and z.owner != null:
			wv._zone_owner[str(z.id)] = str(z.owner)
	var scene_of := func(id: String) -> Dictionary:
		for sc in real.map.scenes:
			if str(sc.id) == id:
				return sc
		return {}
	wv.scene = scene_of.call("across")
	man.position = Vector2(5100, float(desk.at[1]))
	wv.duties = {"qing": {"label": "过桥上班", "spot": "office_desk", "open": true}}
	wv.beds = {"qing": "bed_qing"}
	wv.slot = 1
	_check(str((wv.aim().get("spot", {}) as Dictionary).get("id", "")) == "office_desk" and str(wv.aim().label) == "过桥上班", "有日程：奔日程 %s" % str(wv.aim().get("label", "")))
	wv.duties = {"qing": {"label": "过桥上班", "spot": "office_desk", "open": false}}
	_check(wv.aim().is_empty(), "下了班、天还没黑：不指")
	wv.slot = 4
	_check(str((wv.aim().get("spot", {}) as Dictionary).get("id", "")) == "bed_qing" and str(wv.aim().label) == "回家睡觉", "晚上：回家睡觉 %s" % str(wv.aim()))
	_check(wv.aim_route() == ["across.to_river"], "河对岸回家：先过桥回去 %s" % str(wv.aim_route()))
	var mark: Dictionary = wv.aim_mark()
	_check(is_equal_approx(float(mark.get("x", -1.0)), 60.0) and str(mark.get("label", "")) == "回家睡觉", "贴边的箭头指着过桥的出口 %s" % str(mark))
	_check(wv.walk_to_aim() and is_equal_approx(man.walk_target.x, 60.0), "点一下箭头：走到那个出口跟前 %s" % str(man.walk_target))
	man.doing = "overtime"
	_check(wv.aim().is_empty(), "手上有事（加班）：不催")
	man.doing = ""
	man.asleep = true
	_check(wv.aim().is_empty(), "睡下了：不指")
	man.asleep = false
	wv.beds = {}
	_check(wv.aim().is_empty() and not wv.walk_to_aim(), "老服务器不报床：不指")
	# 出门在外、出租屋：这张图上就有谁都能睡的床，睡这儿，不往家赶
	wv.beds = {"qing": "bed_qing"}
	wv.scene = scene_of.call("seaside")
	_check(str((wv.aim().get("spot", {}) as Dictionary).get("id", "")) == "inn_bed" and str(wv.aim().label) == "睡觉", "海边的晚上：睡招待所 %s" % str(wv.aim()))
	# 楼里对门那张床是人家的：不认，回自己那张
	wv.scene = scene_of.call("building")
	man.position = Vector2(2000, 720)
	_check(str((wv.aim().get("spot", {}) as Dictionary).get("id", "")) == "bed_qing", "楼里：回自己那张床")
	_check(wv.aim_route().is_empty() and is_equal_approx(float(wv.aim_mark().get("x", -1.0)), 180.0), "已经在自己那一层：箭头指着床 %s" % str(wv.aim_mark()))
	man.free()
	wv.free()
	# 往后用得着（GoalPanel.soon_list，SKILLS.md「提前说」）：十八岁起才说 / 没写挪哪道关的不说 / 眼前这道关认的不重复
	_check(GoalPanel.soon_list(pg, "", 11).is_empty(), "不到十八不说")
	var soon := GoalPanel.soon_list(pg, "", 20)
	_check(soon.size() == 1 and str(soon[0].id) == "brush", "往后用得着：%s" % str(soon))
	_check(GoalPanel.soon_list(pg, "小升初", 20).is_empty(), "眼前这道关认的本事写在它的线底下，这里不重复")
	_check(GoalPanel.soon_line(soon[0]) == "往后：学成一笔好字，「小升初」低 2 分。家里能学，要上 5 回。", GoalPanel.soon_line(soon[0]))
	_check(GoalPanel.soon_times({"n": 2.0, "times": 6}) == "上了 2/6 回" and GoalPanel.soon_times({"n": 1.5, "times": 4}) == "上了 1.5/4 回", "上到第几回")
	var soon3 := GoalPanel.soon_list({"open": [{"id": "a", "use": "「甲」低 1 分", "use_at": 3}, {"id": "b", "use": "「乙」低 1 分", "use_at": 0}, {"id": "c", "use": "「丙」低 1 分", "use_at": 1},
		{"id": "d", "use": "「丁」低 1 分", "use_at": 2, "n": 1.0}]}, "乙", 30)
	_check(soon3.size() == 2 and str(soon3[0].id) == "d" and str(soon3[1].id) == "c", "最多两样：上到一半的先说，再按关口的远近：%s" % str(soon3))
	var soon_box := VBoxContainer.new()
	root.add_child(soon_box)
	GoalPanel.build_soon(soon_box, [], P.QING)
	_check(soon_box.get_child_count() == 0, "没有就什么都不摆")
	GoalPanel.build_soon(soon_box, soon, P.QING)
	_check(soon_box.get_child_count() == 2, "一个小标题、一样一行：%d" % soon_box.get_child_count())
	for l in soon_box.get_child(1).get_children():
		if l is Label and l.text == "一笔好字":
			_check(l.autowrap_mode == TextServer.AUTOWRAP_OFF, "名字不折行")
	soon_box.queue_free()
	Main.Money.set_age(18)
	_check(Main.skills_how({"times": 4, "fee": 25, "per": 1}, 24) == "4 回 · 学费 7500 块（钱不够） · 一回 300 块", "成年课表和行动按钮都显示年费用")
	Main.Money.set_age(3)
	# 收工页那一句
	_check(DayCard.skill_line({"unit": "分", "have": 60, "need": 60, "need0": 64, "ok": true}) == "今天学到手一样本事，这条线低了 4 分。", "今天到手：%s" % DayCard.skill_line({"unit": "分", "have": 60, "need": 60, "need0": 64, "ok": true}))
	_check(DayCard.skill_line({"unit": "分", "have": 60, "need": 64, "ok": false, "sk": line.sk}) == "这条线，会外语的低 5 分。", "还没到手：%s" % DayCard.skill_line({"unit": "分", "have": 60, "need": 64, "ok": false, "sk": line.sk}))
	_check(DayCard.skill_line({"unit": "分", "have": 60, "need": 64, "ok": false}) == "", "老服务器：不说")
	w.free()
