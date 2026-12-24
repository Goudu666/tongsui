extends SceneTree
## 爽感层的单测（不需要服务器）：godot --headless --path client -s res://tests/unit_juice.gd
## 查的是「数对不对、该不该飘」：分数按百分制往下取整（和关口纸带一个口径）、开着弹窗不飘、
## 成长账按日子记点、换了一世从头记、长大时成绩单讲的是刚过完的那一段、揭晓的过线判定、成长账那条的数等飘字落下才拨。
## 画得好不好看、手感对不对靠 tools/shots/juice.gd 出图录屏。

const Juice := preload("res://scripts/ui/juice.gd")
const P := preload("res://scripts/ui/palette.gd")
const StatStrip := preload("res://scripts/ui/stat_strip.gd")
const Reveal := preload("res://scripts/ui/reveal.gd")
const Report := preload("res://scripts/ui/stage_report.gd")

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


## 只有 juice.gd 读的那几样
class FakeMain extends Node:
	var my_role := "qing"
	var modal: Control = null
	var fx = null
	var world = null
	var hud = null
	var ui: Control = null
	var life: Dictionary = {"turn": 0}
	var stat_strip = null
	var events_by_id := {"m_junior": {"title": "小升初", "grades": [{"min": 8.6, "label": "考进年级前十"}, {"min": 0, "label": ""}], "options": [{"id": "key", "text": "去重点班", "min": 7.4}, {"id": "normal", "text": "普通班"}]},
		"m_school": {"title": "上小学", "options": [{"id": "go", "text": "背上书包"}]}}


func _world(stats: Dictionary, money := 10, close := 40) -> Dictionary:
	return {"stats": stats, "money": {"qing": money, "mei": 5}, "bond": {"close": close, "sync": 20}, "actors": {"qing": {"act": null}, "mei": {"act": null}}}


func _tags(j: Node) -> int:
	var n := 0
	for c in j.get_children():
		if c is Juice.Tag:
			n += 1
	return n


func _initialize() -> void:
	check(Juice.points(5.79) == 57 and Juice.points(5.8) == 58 and Juice.points(6.0) == 60, "百分制往下取整（57.9 不能显示成 58）")
	var same := true
	for n in 1001:
		for dv in [0.0, -1e-6, -5e-5, -9e-5, -2e-4, 1e-6, 0.004]:
			var v: float = n / 100.0 + float(dv)
			if int(floor(Juice.fine_of(v) + 1e-6)) != Juice.points(v):
				same = false
	check(same, "带一位小数的整数部分恒等于 points（边上不差 1）")

	var m := FakeMain.new()
	m.ui = Control.new()
	m.ui.size = Vector2(1920, 1080)
	m.modal = Control.new()
	m.modal.visible = false
	root.add_child(m)
	var j := Juice.new()
	j.main = m
	root.add_child(j)

	# 飘字：头一帧只记底数；涨了才飘；只涨了 0.04（不到 1 分）不飘；开着弹窗不飘
	j.on_world(_world({"qing": {"body": 4.0, "mind": 5.0, "charm": 3.0}, "mei": {"body": 4.0, "mind": 4.0, "charm": 4.0}}))
	check(_tags(j) == 0, "头一帧不飘")
	j.on_world(_world({"qing": {"body": 4.04, "mind": 5.0, "charm": 3.0}, "mei": {"body": 4.0, "mind": 4.0, "charm": 4.0}}))
	check(_tags(j) == 0, "不到 1 分不飘")
	j.on_world(_world({"qing": {"body": 4.04, "mind": 5.35, "charm": 3.0}, "mei": {"body": 4.0, "mind": 4.0, "charm": 4.0}}, 18, 42))
	check(_tags(j) == 3, "心智 +3、钱 +8、亲近 +2 各一张（实际 %d）" % _tags(j))
	m.modal.visible = true
	var before := _tags(j)
	j.on_world(_world({"qing": {"body": 4.5, "mind": 5.35, "charm": 3.0}, "mei": {"body": 4.0, "mind": 4.0, "charm": 4.0}}, 18, 42))
	check(_tags(j) == before, "开着弹窗不飘（关口、当天小结里另有交代）")
	j._process(0.016)
	check(j.get_children().all(func(c): return not c is CanvasItem or not c.visible), "已经飘出来的，弹窗一开就藏起来，不盖着卡上的字")
	m.modal.visible = false
	j._process(0.016)
	check(j.get_children().all(func(c): return not c is CanvasItem or c.visible), "弹窗关了接着飞")
	j.on_world(_world({"qing": {"body": 4.5, "mind": 5.35, "charm": 3.0}, "mei": {"body": 4.0, "mind": 4.0, "charm": 4.0}}, 18, 42))
	check(_tags(j) == before, "弹窗关了也不补飘（底数跟着走了）")

	# 零点几分（服务器 fine）：刚做完一件（did 换了号）才飘「+0.3」，小一号；没做事（需求自己掉、影子）不飘；跨过整分照常飘整数
	var st := {"qing": {"body": 4.5, "mind": 5.35, "charm": 3.0}, "mei": {"body": 4.0, "mind": 4.0, "charm": 4.0}}
	var w0 := _world(st, 18, 42)
	w0["fine"] = {"qing": {"body": 45.0, "mind": 53.5, "charm": 30.0}, "mei": {"body": 40.0, "mind": 40.0, "charm": 40.0}}
	j.on_world(w0)
	before = _tags(j)
	var w1 := _world(st, 18, 42)
	w1["fine"] = {"qing": {"body": 45.0, "mind": 53.5, "charm": 30.3}, "mei": {"body": 40.0, "mind": 40.0, "charm": 40.0}}
	j.on_world(w1)
	check(_tags(j) == before, "没做完一件事（没有新的 did）：零点几分不飘")
	var w2 := _world(st, 18, 42)
	w2["fine"] = {"qing": {"body": 45.0, "mind": 53.5, "charm": 30.5}, "mei": {"body": 40.0, "mind": 40.0, "charm": 40.0}}
	w2.actors.qing["did"] = {"n": 7, "a": "play_alley", "tg": false}
	j.on_world(w2)
	var bits: Array = []
	for c in j.get_children():
		if c is Juice.Tag and c.bit:
			bits.append(c.text_big)
	check(bits == ["+0.2"], "刚做完一件、只长了 0.2 分：飘一张小号的「+0.2」（实际 %s）" % [bits])
	var w3 := _world(st, 18, 42)
	w3["fine"] = {"qing": {"body": 45.0, "mind": 53.5, "charm": 31.1}, "mei": {"body": 40.0, "mind": 40.0, "charm": 40.0}}
	w3.actors.qing["did"] = {"n": 8, "a": "play_alley", "tg": false}
	before = _tags(j)
	j.on_world(w3)
	var last: Juice.Tag = null
	for c in j.get_children():
		if c is Juice.Tag:
			last = c
	check(_tags(j) == before + 1 and last != null and not last.bit and last.text_big == "+1", "30.5 → 31.1 跨过一分：飘整数「+1」")

	# 人际圈子：did 带 tie（认下门路）飘一张墨色的「门路 · 老师记住你了」；带 tp（还在攒）飘小字「帮老师 3/6」；旧服务器不发就没有
	check(Juice.circle_tags({"n": 1}).is_empty(), "did 上没有 tie / tp：不飘门路")
	check(Juice.circle_tags({"tie": {"f": "tie_teacher", "l": "老师记住你了"}}) == [["门路 ·", "老师记住你了", "tie"]], "tie → 门路 · 老师记住你了")
	check(Juice.circle_tags({"tp": [3, 6, "帮老师"]}) == [["帮老师", "3/6", "tp"]], "tp → 帮老师 3/6")
	check(Juice.circle_tags({"tie": {"f": "sk_license", "l": "驾照到手了", "k": "本事"}}) == [["本事 ·", "驾照到手了", "tie"]], "本事到手：本事 · 驾照到手了")
	var w4 := _world(st, 18, 42)
	w4["fine"] = w3.fine
	w4.actors.qing["did"] = {"n": 9, "a": "class_help", "tg": false, "tie": {"f": "tie_teacher", "l": "老师记住你了"}}
	j.on_world(w4)
	var ties: Array = []
	for c in j.get_children():
		if c is Juice.Tag and c.tie:
			ties.append(c.text_small + " " + c.text_big)
	check(ties == ["门路 · 老师记住你了"], "做完一回认下门路：人头上一张门路（实际 %s）" % [ties])
	var w5 := _world(st, 18, 42)
	w5["fine"] = w3.fine
	w5.actors.qing["did"] = {"n": 9, "a": "class_help", "tg": false, "tie": {"f": "tie_teacher", "l": "老师记住你了"}}
	before = _tags(j)
	j.on_world(w5)
	check(_tags(j) == before, "同一个 did（n 没变）不再飘门路")

	# 成长账：一个日子一个点，同一天只改不加；回到更早的日子（再来一世）从头记
	j.journal = {"pts": [], "stages": {}}
	for turn in [0, 0, 1, 2, 35, 36]:
		m.life = {"turn": turn}
		j._record(turn, {"qing": {"body": 3.0 + turn * 0.05, "mind": 3.0, "charm": 3.0}, "mei": {"body": 3.0, "mind": 3.0, "charm": 3.0}})
	check(j.journal.pts.size() == 5, "同一天只留一个点（实际 %d）" % j.journal.pts.size())
	check(str(j.journal.pts[-1][2]) == "teen" and str(j.journal.pts[-2][2]) == "childhood", "36 回合是少年、35 还是童年")
	var rep: Control = j.stage_report()
	check(rep != null and rep.stage == "childhood", "长大那一刻讲的是刚过完的童年")
	if rep != null:
		var fl: Array = rep._first_last()
		check(int(fl[1][3]) == Juice.points(3.0 + 36 * 0.05), "童年的「到」是长大那一刻的数")
		rep.free()
	j.on_log([{"kind": "together", "age": 8}, {"kind": "together", "age": 8}, {"kind": "mirror", "age": 9, "resonance": true}, {"kind": "mirror", "age": 9, "resonance": false},
		{"kind": "milestone", "age": 12, "results": {"qing": {}}}, {"kind": "milestone", "age": 12, "results": {"mei": {}}}])
	check(j.journal.stages.get("childhood", {}).get("tg", 0) == 2 and j.journal.stages.childhood.get("res", 0) == 1, "搭伴两回、想到一块儿一回")
	check(j.journal.stages.get("teen", {}).get("ms", 0) == 1, "12 岁的关算进少年；对门一个人过的关不算我的")
	# 成绩单上的关口总账：走了哪条路、过没过线、离没走成的那条差几分；只有一条路的关不记
	j.on_log([{"kind": "milestone", "age": 12, "events": {"qing": "m_junior"}, "results": {"qing": {"score": 72, "scored": true, "unit": "分", "option": "normal", "grade": null,
		"near": {"option": "key", "need": 74, "have": 72, "unit": "分", "label": "心智"}}}},
		{"kind": "milestone", "age": 13, "events": {"qing": "m_junior"}, "results": {"qing": {"score": 80, "scored": true, "unit": "分", "option": "key", "line": 74, "grade": "考进年级前十"}}},
		{"kind": "milestone", "age": 6, "events": {"qing": "m_school"}, "results": {"qing": {"score": 0, "scored": false, "option": "go"}}}])
	var rows: Array = j.journal.stages.get("teen", {}).get("list", [])
	check(rows.size() == 2, "两道有路可挑的关进了总账，上小学不进（实际 %d）" % rows.size())
	if rows.size() == 2:
		check(rows[0].o == "普通班" and not rows[0].has("ok") and int(rows[0].gap) == 2 and rows[0].mt == "去重点班", "普通班没有线不盖印，差 2 分没够上「去重点班」：%s" % str(rows[0]))
		check(rows[1].ok and rows[1].g == "考进年级前十" and not rows[1].has("gap"), "够着了：盖名次档")
		check(Juice.rank_of({"grades": [{"min": 9.3, "label": "考进全市前一百"}, {"min": 6.8, "label": "过了本科线"}, {"min": 0, "label": "没过线"}]}, "没过线") == "" and Juice.rank_of({"grades": [{"min": 9.3, "label": "考进全市前一百"}, {"min": 0, "label": "没过线"}]}, "考进全市前一百") == "考进全市前一百", "兜底那档不算名次")
		check(Report.ledger_height(j.journal.stages.teen) > 0.0 and Report.ledger_height({}) == 0.0, "有总账才多占地方")
	check(int(j.journal.stages.get("childhood", {}).get("ms", 0)) == 1 and not j.journal.stages.childhood.has("list"), "只有一条路的关只算个数")
	j._record(3, {"qing": {"body": 3.0, "mind": 3.0, "charm": 3.0}})
	check(j.journal.pts.size() == 1 and j.journal.stages.is_empty(), "回到更早的日子：换了一世，从头记")
	check(j.stage_report() == null, "只有一个点：没有成绩单")

	# 两个人中间那方印：自己做出来的写「搭伴」，对门后来赶上补给你的写「TA 来了」
	check(Juice.stamp_words(1.6, false) == ["搭伴", "×1.6"] and Juice.stamp_words(0.0, false) == ["搭伴", "长得快"], "搭伴的印：有倍率写倍率")
	check(Juice.stamp_words(1.7, true) == ["TA 来了", "×1.7"] and Juice.stamp_words(1.0, true)[1] == "长得快", "对门后来赶上的那一份单写「TA 来了」")
	check(P.font().get_string_size("TA 来了", HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x <= Juice.CAME_WIDTH - 32.0 - 20.0, "「TA 来了」四个字在加宽的印框里放得下")

	var s := StatStrip.new()
	root.add_child(s)
	s.stats = {"body": 4.0, "mind": 5.0, "charm": 3.0}
	s._process(0.016)
	s.stats = {"body": 4.0, "mind": 5.4, "charm": 3.0}
	s.hold("mind", 1.0)
	for i in 30:
		s._process(0.016)
	check(int(round(s._shown.mind)) == 50, "飘字还在路上：心智还是 50")
	s.land("mind", 4)
	for i in 60:
		s._process(0.016)
	check(int(round(s._shown.mind)) == 54, "落下来以后拨到 54（实际 %s）" % str(s._shown.mind))
	check(s.cell_rect("mind").position.x > s.cell_rect("body").position.x, "三格从左到右：体魄、心智、魅力")

	# 揭晓：过线看走的这条路的线
	var r := Reveal.new()
	r.score = 70
	r.line = 68
	check(r.passed(), "70 分过 68 的线")
	r.line = 74
	check(not r.passed(), "70 分不过 74")
	r.line = -1
	check(not r.passed(), "不看分的路不盖「过线」")
	r.free()
	# 揭晓：差一点的那条和走的这条不是一个单位（走的看积蓄、差的看体魄），不往这把尺上画，底下那句用它自己的单位说
	var near_body := {"option": "walk", "have": 74, "need": 78, "unit": "分", "label": "体魄", "text": "每天自己下楼走一圈"}
	check(not Reveal.miss_on_ruler(near_body, "块"), "看体魄的线不画在积蓄的尺上")
	check(Reveal.miss_tail(near_body, "块") == "够不着「每天自己下楼走一圈」：体魄差 4 分", "用它自己的单位说：%s" % Reveal.miss_tail(near_body, "块"))
	check(Reveal.miss_on_ruler(near_body, "分") and Reveal.miss_tail(near_body, "分") == "够不着「每天自己下楼走一圈」", "同一把尺上的照旧：灰旗子上写差多少")
	var near_cash := {"option": "study", "have": 70, "need": 80, "unit": "块", "label": "积蓄", "text": "脱产去念个文凭"}
	check(not Reveal.miss_on_ruler(near_cash, "分") and Reveal.miss_tail(near_cash, "分") == "够不着「脱产去念个文凭」：积蓄差 %s" % Reveal.Money.text(10), "反过来也一样：%s" % Reveal.miss_tail(near_cash, "分"))
	check(Reveal.miss_on_ruler({"need": 78, "have": 74, "text": "x"}, "分"), "旧服务器的 near 不带单位：当同一把尺")
	check(not Reveal.miss_on_ruler({}, "分") and Reveal.miss_tail({}, "分") == "", "没有差一点的：不画不说")
	var rm := Reveal.new()
	rm.score = 207
	rm.unit = "块"
	rm.line = 125
	rm.miss = near_body
	rm._ready()
	check(absf(rm._hi - 207.0 * 1.12) < 0.01, "尺子的长短不被另一个单位的数带着走（%s）" % str(rm._hi))
	rm.free()
	check(Report.has_stage([[0, 3, "childhood", 1, 1, 1, 1, 1, 1]], "childhood") and not Report.has_stage([], "teen"), "成长账里有没有这一段")

	# 需求格子：一口气补上一截才亮，一点点挪、往下掉、头一回拿到都不亮；亮完自己灭
	var gauges: Control = load("res://scripts/ui/hud.gd").new()
	gauges.needs = {"hunger": 30.0, "energy": 80.0, "mood": 50.0}
	gauges._process(0.1)
	check(gauges._need_lit.is_empty(), "头一回拿到数不亮")
	gauges.needs = {"hunger": 96.0, "energy": 60.0, "mood": 53.0}
	gauges._process(0.1)
	check(gauges._need_lit.keys() == ["hunger"] and is_equal_approx(gauges._need_lit.hunger[1], 30.0), "吃了顿饭，只有「饱」那格从三十亮起：%s" % str(gauges._need_lit))
	for i in 12:
		gauges._process(0.1)
	check(gauges._need_lit.is_empty() and gauges._shown.hunger > 90.0, "亮完灭掉，数也追上了")
	gauges.free()

	if fails == 0:
		print("✓ 爽感层：百分制取整 / 不到 1 分不飘、做完一件才飘零点几分 / 开着弹窗不飘 / 成长账一天一点、换一世从头记 / 成绩单讲刚过完的那段 / 门路 tie·tp / 搭伴和关口计数 / 数等飘字落下才拨 / 过线判定 / 补上一截的那格亮一下")
	quit(1 if fails > 0 else 0)
