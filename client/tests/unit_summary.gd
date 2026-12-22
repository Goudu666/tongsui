extends SceneTree
## 结局页「一生」那张纸的单测（不需要服务器）：godot --headless --path client -s res://tests/unit_summary.gd
## 查的是从 life 整理出来的东西对不对：一路走过的路怎么并、名次盖在哪、四项的生来/最高/最后、钱、孩子、街坊那句话、
## 半截日志不乱写数、老存档和键在值为 null 的快照不报错、中文折行的规矩。好不好看靠 tools/shots/ending.gd 出图。

const LifeSummary := preload("res://scripts/ui/life_summary.gd")
const P := preload("res://scripts/ui/palette.gd")

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _gate(turn: int, age: int, ev: Dictionary, tracks: Dictionary, grades: Dictionary = {}) -> Dictionary:
	var results := {}
	var events := {}
	for r in ["qing", "mei"]:
		if tracks.has(r):
			results[r] = {"score": 70, "unit": "分", "grade": grades.get(r), "option": tracks[r], "track": tracks[r]}
			events[r] = ev.get(r)
		else:
			events[r] = null
	return {"turn": turn, "age": age, "kind": "milestone", "minute": 630, "events": events, "choices": {}, "shadow": [], "text": "", "results": results}


func _initialize() -> void:
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	var pair_end: Dictionary = content.endings.pair[0]
	var last_line := str(content.duet.epitaph.last[0].text)
	var entries: Array = []
	for t in 40:
		var day := {"turn": t, "age": t, "kind": "day", "minute": null, "text": "", "gains": {"qing": {"mind": 0.5}, "mei": {"body": 0.1}}}
		if t == 30:
			day.gains = {"qing": {"mind": -6.0}}  # 后来往下掉了：最高到过的比最后的高
		if t == 20:
			day.track = {"mei": "army"}  # 关口以外换的路：服务器在那天收工时记下的
		if t == 37:
			day.track = {"qing": "dropout"}
		entries.append(day)
	for t in [2, 3, 9]:
		entries.append({"turn": t, "age": 5, "kind": "together", "minute": 700, "text": ""})
	entries.append({"turn": 4, "age": 6, "kind": "mirror", "minute": 700, "resonance": true, "text": ""})
	entries.append({"turn": 5, "age": 6, "kind": "mirror", "minute": 700, "resonance": false, "text": ""})
	entries.append({"turn": 6, "age": 6, "kind": "mirror", "minute": 700, "resonance": true, "text": ""})
	entries.append(_gate(1, 3, {}, {"qing": "preschool", "mei": "preschool"}))
	entries.append(_gate(8, 6, {}, {"qing": "primary_study", "mei": "primary"}))
	entries.append(_gate(12, 12, {"qing": "m_junior", "mei": "m_junior"}, {"qing": "junior_key", "mei": "junior"}, {"qing": "考进年级前三", "mei": ""}))
	entries.append(_gate(18, 18, {"qing": "m_gaokao", "mei": "m_gaokao"}, {"qing": "uni_away", "mei": "first_job"}, {"qing": "过了本科线", "mei": "没过线"}))
	entries.append(_gate(22, 22, {}, {"mei": "job_away"}))
	entries.append(_gate(30, 30, {}, {"mei": "job_away_r1"}))
	entries.append(_gate(36, 36, {}, {"mei": "job_away_r2"}))
	entries.append({"turn": 39, "age": 70, "kind": "end", "minute": 900, "text": "服务器写的那段结局。"})
	# 日志按先后排（同一个日子里，那一天的小结在最后）
	entries.sort_custom(func(a, b): return int(a.turn) < int(b.turn) or (int(a.turn) == int(b.turn) and str(a.kind) != "day" and str(b.kind) == "day"))
	var life := {
		"log": entries, "logTotal": entries.size(), "life": 2,
		"bond": {"close": 64.4, "sync": 31.6},
		"cohort": {"name": "八〇后"},
		"memories": [
			{"title": "后来的", "turn": 30, "vivid": 2},
			{"title": "最早的", "turn": 2, "vivid": 0},
			{"title": "", "turn": 3, "vivid": 1},
			{"title": "中间的", "turn": 12, "vivid": 1},
			{"title": "又走到一块儿", "turn": 20, "vivid": 0},
			{"title": "又走到一块儿", "turn": 14, "vivid": 1},
		],
		"persons": {
			"qing": {"name": "青青", "alive": false, "diedAtAge": 81, "familyId": "chen", "talentId": "memory", "money": 1234.6,
				"stats": {"body": 5.0, "mind": 8.85, "charm": 3.0, "luck": 2.0}, "born": {"body": 5.0, "mind": 1.0, "charm": 3.0, "luck": 2.0}},
			"mei": {"name": "梅梅", "alive": true, "familyId": "xu", "talentId": "none", "money": 0,
				"stats": {"body": 7.0, "mind": 4.0, "charm": 5.0, "luck": 6.0}, "born": {"body": 2.0, "mind": 4.0, "charm": 5.0, "luck": 6.0}},
		},
		"ending": {"pair": str(pair_end.id), "lives": {"qing": str(content.endings.lives[0].id), "mei": str(content.endings.lives[1].id)}},
		"kids": [{"name": "果果", "of": ["qing", "mei"]}, {"name": "小麦", "of": ["mei"]}, {"name": "", "of": ["qing"]}],
		"duet": {"epitaph": ["小满猜中阿蘅 3 回。", last_line, ""]},
	}
	var names := {"qing": "小满", "mei": "阿蘅"}
	var m: Dictionary = LifeSummary.build(life, content, names)
	check(str(m.pair.title) == str(pair_end.title), "结局的标题来自内容表")
	check(str(m.end_text) == "服务器写的那段结局。" and int(m.life_no) == 2 and str(m.cohort) == "八〇后", "结局那段字、第几世、年代")
	var q: Dictionary = m.people.qing
	var mm: Dictionary = m.people.mei
	check(str(q.name) == "小满" and str(mm.name) == "阿蘅", "名字用这一局的名字，不用存档里的")
	check(str(q.title) != "" and str(q.text).find("{name}") < 0, "称号和小结，名字填好了")
	check(q.died == 81 and mm.died == null, "活到几岁：走了的写，还在的不写")
	check(str(q.origin) == "陈家 · 自行车铺 · 小康 · 过目不忘", "出身：家、家境、天赋：" + str(q.origin))
	check(str(mm.origin).find("殷实") >= 0 or str(mm.origin).find("富贵") >= 0, "殷实人家：" + str(mm.origin))
	var moved := life.duplicate(true)
	moved.ending.later = {"qing": 3}
	var mv: Dictionary = LifeSummary.build(moved, content, names).people.qing
	check(str(mv.climb.get("text")) == "生来小康，走时殷实" and int(mv.climb.from) == 2 and int(mv.climb.to) == 3, "走了多远画成台阶：" + str(mv.climb))
	check(str(mv.origin) == "陈家 · 自行车铺 · 过目不忘", "有台阶了，出身那行不再写一遍家境：" + str(mv.origin))
	# 一路
	var qs: Array = q.stops
	check(qs.size() == 4 and str(qs[0].label) == "上小学 · 学习委员" and int(qs[0].age) == 6, "「还没上学」不算一站，从上小学起：%s" % str(qs))
	check(str(qs[3].label) == "不念了，打零工" and int(qs[3].age) == 37, "关口以外换的路（那天收工记下的）也是一站")
	check(str(qs[1].rank) == "考进年级前三" and str(qs[2].rank) == "过了本科线", "考进名次的那站盖章（本科线也算，没过线不算）")
	check(str(qs[0].rank) == "", "没名次的站不盖章")
	var ms: Array = mm.stops
	check(ms.size() == 5 and str(ms[3].label) == "在部队" and int(ms[3].age) == 20, "两道关中间换的路记在换的那一年：%s" % str(ms))
	check(str(ms[-1].label) == "在外地 · 带一摊事" and int(ms[-1].age) == 22 and int(ms[-1].top) == 36, "同一条路往上升并成一站，写最后那一档、从哪年走上、哪年升上去：%s" % str(ms[-1]))
	check(int(ms[0].top) == int(ms[0].age), "没升过的站，升上去那年就是走上那年")
	check(str(ms[2].rank) == "", "没过线不盖章")
	check(not ms[0].has("group"), "分组只在整理时用，不带出来")
	# 四项
	var qm: Dictionary = q.stats.mind
	check(int(qm.born) == 10 and int(qm.final) == 88 and int(qm.peak) == 100, "心智：生来 10，最后 88，最高到过的封顶 100：%s" % str(qm))
	check(int(q.stats.body.peak) == int(q.stats.body.final), "没变过的最高就是最后")
	var mb: Dictionary = mm.stats.body
	check(int(mb.born) == 20 and int(mb.final) == 70 and int(mb.peak) == 70, "最后比加出来的高（日志之外也长）就取最后：%s" % str(mb))
	check(q.money == 1235 and mm.money == 0, "钱四舍五入成整数，0 也写")
	check(str(q.origin_short) == "陈家 · 自行车铺 · 过目不忘", "放不下时省掉家境：" + str(q.origin_short))
	var drift := life.duplicate(true)
	drift.persons.qing.stats.charm = 2.99  # 加回去是 3.0（30），最后 29：差一分是存日志时四舍五入出来的，不算往下掉过
	drift.persons.qing.born.charm = 2.95
	for e in drift.log:
		if str(e.kind) == "day" and int(e.turn) == 1:
			e.gains = {"qing": {"charm": 0.05}}
	var dq: Dictionary = LifeSummary.build(drift, content, names).people.qing.stats.charm
	check(int(dq.peak) == int(dq.final), "差一分不画往下掉过：%s" % str(dq))
	# 两个人之间
	var b: Dictionary = m.between
	check(bool(b.whole) and int(b.together) == 3 and int(b.same) == 1 and int(b.apart) == 3, "搭伴几回、同路几关：%d / %d" % [int(b.same), int(b.apart)])
	check(int(b.mirrors) == 3 and int(b.hits) == 2 and int(b.rate) == 67, "默契时刻想到一块儿的比例")
	check(int(b.memories) == 5, "空名字的回忆不算，同名的照数")
	check(absf(float(b.close) - 64.4) < 0.01 and absf(float(b.sync) - 31.6) < 0.01, "亲近、默契")
	check(b.kids.size() == 2 and str(b.kids[0].name) == "果果" and b.kids[1].of == ["mei"], "孩子：没名字的不写，一个人的记是谁的")
	check(str(b.quote) == last_line and b.notes == ["小满猜中阿蘅 3 回。"], "街坊那句话放最底下，数的那几句跟着")
	var titles: Array = m.memories.map(func(x): return str(x.title))
	check(titles == ["最早的", "中间的", "又走到一块儿", "后来的"], "共同回忆按发生的先后，同名的并成一颗、排在头一回：" + str(titles))
	check(int(m.memories[2].n) == 2 and bool(m.memories[2].vivid) and int(m.memories[0].n) == 1, "并了几回；有一回记得清就算记得清")
	check(not bool(m.memories[0].vivid) and bool(m.memories[1].vivid), "记得清不清")

	# 半截日志（快照的 logTotal 比手里的多）：从日志里数的不写
	var half := life.duplicate(true)
	half.logTotal = entries.size() + 500
	var hm: Dictionary = LifeSummary.build(half, content, names)
	check(not bool(hm.between.whole) and hm.people.qing.stops.is_empty() and int(hm.between.rate) == -1, "半截日志不画一路、不算默契率")
	check(int(hm.people.qing.stats.mind.peak) == int(hm.people.qing.stats.mind.final), "半截日志不往上加最高")
	check(int(hm.between.memories) == 5, "回忆不在日志里，照写")

	# 太多站：留第一站和后面的，并掉早的
	var long_log: Array = []
	var ids := ["primary", "junior", "senior", "uni_near", "first_job", "job_away", "army", "dropout", "vocational", "zhongzhuan"]
	for i in ids.size():
		long_log.append(_gate(i * 4, 6 + i * 4, {}, {"qing": ids[i]}))
	var lm: Dictionary = LifeSummary.build({"log": long_log}, content, names)
	var ls: Array = lm.people.qing.stops
	check(ls.size() == LifeSummary.MAX_STOPS and str(ls[0].label) == "上小学" and int(ls[-1].age) == 6 + 9 * 4, "站多了省掉中间的，第一站和最后几站都在")
	# 盖了章的站不省，先省没盖章的；省过的地方记着
	long_log[3] = _gate(12, 18, {"qing": "m_gaokao"}, {"qing": ids[3]}, {"qing": "过了本科线"})
	var ls2: Array = LifeSummary.build({"log": long_log}, content, names).people.qing.stops
	var stamped := false
	var gaps := 0
	for st in ls2:
		stamped = stamped or str(st.rank) == "过了本科线"
		gaps += 1 if bool(st.gap) else 0
	check(ls2.size() == LifeSummary.MAX_STOPS and stamped and gaps > 0 and not bool(ls2[0].gap), "盖了章的站留着，省过的地方有记号：%s" % str(ls2))

	# 同一段路上换个说法不算升（不上奥数班了，露出来本来就当着的学习委员）；升了一档（_r1）才记哪年升的
	var swap: Array = [_gate(8, 6, {}, {"qing": "primary_class_book"})]
	swap.append({"turn": 20, "age": 10, "kind": "day", "track": {"qing": "primary_study"}})
	swap.append(_gate(40, 22, {}, {"qing": "job_trade"}))
	# 同一个日子里关口上升了一档、当天收工又换了路：后来的那条算，升的那档不留
	swap.append(_gate(50, 26, {}, {"qing": "job_trade_r1"}))
	swap.append({"turn": 50, "age": 26, "kind": "day", "track": {"qing": "job_away_r1"}})
	swap.append(_gate(60, 36, {}, {"qing": "job_away_r2"}))
	var ss: Array = LifeSummary.build({"log": swap}, content, names).people.qing.stops
	check(ss.size() == 3 and str(ss[0].label) == "上小学 · 学习委员" and int(ss[0].top) == 6, "换个说法不记升：%s" % str(ss))
	check(str(ss[1].label) == "做买卖" and int(ss[1].top) == 22, "当天就换走了的那一档不算：%s" % str(ss[1]))
	check(int(ss[2].age) == 26 and int(ss[2].top) == 36 and str(ss[2].label).begins_with("在外地"), "后来的那条从那天算起，升了一档记哪年：%s" % str(ss[2]))

	# 老存档：没有属性、钱、出身；结局对不上内容表
	var old := {"log": [{"turn": 0, "age": 70, "kind": "end", "text": "老结局。"}], "persons": {"qing": {"name": "青"}, "mei": {"name": "梅"}}, "ending": {"pair": "nope", "lives": {}}}
	var om: Dictionary = LifeSummary.build(old, content, {})
	check(om.pair.is_empty() and str(om.end_text) == "老结局。", "结局对不上就用日志里那段")
	check(om.people.qing.stats.is_empty() and om.people.qing.money == null and str(om.people.qing.origin) == "", "老存档没有的不写")
	check(str(om.people.qing.name) == "青", "没给名字就用存档里的")
	# 结局对不上内容表，但日志里有服务器写的那段（lifeEndingText 的格式）：拆成大字、称号和那段字
	var pe := {"log": [{"turn": 9, "age": 70, "kind": "end", "text": "「白头」楼道里的灯坏了又修。\n青 ·「读书人」青 读了很多书。\n梅 ·「又支起来了」梅 支了个摊。\n你们一起过了 74 个被记住的日子，同框 3 次。"}],
		"persons": {"qing": {"name": "青"}, "mei": {"name": "梅"}}, "ending": {"pair": "nope", "lives": {"qing": "nope", "mei": "nope"}}}
	var pm: Dictionary = LifeSummary.build(pe, content, {"qing": "小满", "mei": "阿蘅"})
	check(str(pm.pair.title) == "白头" and str(pm.pair.text) == "楼道里的灯坏了又修。", "拆出结局的大字和那段字：%s" % str(pm.pair))
	check(str(pm.people.qing.title) == "读书人" and str(pm.people.qing.text) == "青 读了很多书。" and str(pm.people.mei.title) == "又支起来了", "按存档里的名字认出是谁，拆出称号")
	check(int(om.between.memories) == -1 and int(om.between.rate) == -1, "没有回忆表、没有默契时刻：不写数")
	# 键在、值是 null
	var holes: Dictionary = LifeSummary.build({"log": null, "memories": null, "persons": null, "bond": null, "ending": null, "kids": null, "duet": null, "cohort": null, "logTotal": null}, {"events": null, "endings": null, "tracks": null, "families": null, "duet": null}, {})
	check(holes.people.qing.stops.is_empty() and holes.between.close == null and str(holes.people.mei.name) == "梅", "值是 null 的也整理得出来")
	var empty: Dictionary = LifeSummary.build({}, content, names)
	check(empty.memories.is_empty() and empty.between.kids.is_empty(), "空的也整理得出来")

	# 排字
	var fs := P.FS_LABEL
	var text := "她把那本书还回去的时候，封皮上写着「第四十七颗星」，借书卡上是2008年的日期，后面还跟着一长串没人认得的名字。"
	for w in [200.0, 260.0, 333.0, 420.0]:
		var lines := LifeSummary.wrap_text(text, w, fs)
		var ok := "".join(lines) == text
		var f := P.font()
		for i in lines.size():
			var ln: String = lines[i]
			if i > 0 and LifeSummary.NO_HEAD.contains(ln[0]):
				ok = false
			if i < lines.size() - 1 and LifeSummary.NO_TAIL.contains(ln[ln.length() - 1]):
				ok = false
			if ln.contains("200") and not ln.contains("2008"):
				ok = false
			# 只许行尾挂出去的标点（不在行首的那几个）超出宽度；字体不同（CI 上没装字，用的是方块）也一样
			var core := ln
			while core.length() > 1 and LifeSummary.NO_HEAD.contains(core[core.length() - 1]):
				core = core.substr(0, core.length() - 1)
			if i < lines.size() - 1 and f.get_string_size(core, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w + 1.0:
				ok = false
		check(ok, "折行 %d：标点不在行首、「不在行尾、数字不拆、不丢字：%s" % [int(w), str(lines)])
	var bal := LifeSummary.balanced(text, 900.0, fs)
	var wide := LifeSummary.wrap_text(text, 900.0, fs, true)
	check(bal.size() == wide.size() and "".join(bal) == text, "匀开的几行行数不变、不丢字")
	check(LifeSummary.wrap_text("", 300.0, fs).size() == 1, "空字也不报错")
	var spaced := "说起 小满 ，楼里的老人都说 小满 是个实在孩子，说起 小满 就笑。"
	var sp_ok := true
	for w in [150.0, 180.0, 210.0, 240.0, 270.0]:
		for ln in LifeSummary.wrap_text(spaced, w, fs):
			if ln.begins_with(" ") or ln.ends_with(" "):
				sp_ok = false
	check(sp_ok, "名字两边的空格不留在行首行尾")
	check(LifeSummary.card_lines("", 300.0, fs).is_empty(), "没有那段字就不占一行")
	var widow_ok := true
	for w in range(300, 520, 7):
		var cl := LifeSummary.card_lines(text, float(w), fs)
		var plain := LifeSummary.wrap_text(text, float(w), fs)
		if cl.size() != plain.size() or "".join(cl) != text:
			widow_ok = false
		if plain[-1].length() <= 2 and cl[-1].length() <= 2:
			# 收窄了也躲不开的就算了，但要是有能躲开的宽度，得躲开
			for k in range(1, 4):
				var nw := LifeSummary.wrap_text(text, float(w) - fs * k, fs)
				if nw.size() == plain.size() and nw[-1].length() > 2:
					widow_ok = false
	check(widow_ok, "人卡那段字不剩一两个字单独一行（行数不变、不丢字）")

	# 放进树里画一遍：老存档、半截、完整的都不报错，高度跟着内容
	var heights := []
	for one in [life, half, old, {}]:
		var paper: Control = LifeSummary.new()
		paper.setup(one, content, names, 1560.0)
		root.add_child(paper)
		await process_frame
		heights.append(paper.custom_minimum_size.y)
		check(paper.custom_minimum_size.x == 1560.0 and paper.custom_minimum_size.y > 300.0, "量好了尺寸")
		paper.queue_free()
	check(float(heights[0]) > float(heights[2]), "东西多的纸更高")
	# 回忆多了：最多三行，每行（连末尾的「还有几段」）都不宽过那几段字的宽度
	var many := life.duplicate(true)
	var lots: Array = []
	for i in 30:
		lots.append({"title": "第%d件一起做过的事情" % i, "turn": i, "vivid": i % 3})
	many.memories = lots
	var mp: Control = LifeSummary.new()
	mp.setup(many, content, names, 1560.0)
	var rows: Array = mp._layout.beads
	var fit := rows.size() <= LifeSummary.MEM_LINES
	var has_more := false
	for row in rows:
		var total: float = LifeSummary.BEAD_GAP * (row.size() - 1)
		for it in row:
			total += LifeSummary._bead_w(it)
			has_more = has_more or it.get("more", false)
		fit = fit and total <= float(mp._layout.tw) + 0.5
	check(fit and has_more, "回忆多了排得下，「还有几段」也量进去")
	mp.free()
	# 称号两边一个字号：一边是最长的称号，两边一起缩到放得下
	var longest: Dictionary = content.endings.lives[0]
	for l in content.endings.lives:
		if str(l.title).length() > str(longest.title).length():
			longest = l
	var tl := life.duplicate(true)
	tl.ending.lives.mei = str(longest.id)
	tl.persons.mei.alive = false
	tl.persons.mei.diedAtAge = 88
	var tp: Control = LifeSummary.new()
	tp.setup(tl, content, names, 1488.0)
	var tfs := int(tp._layout.title_fs)
	var title_ok := true
	var shrunk_for := ""  # 缩了字号，就得有一边在原来的字号下放不下（多宽算放不下看装的是哪个字体）
	for r in ["qing", "mei"]:
		var person: Dictionary = tp.model.people[r]
		var room := float(tp._layout.card_w) - 56.0 - LifeSummary._age_w(person)
		var t := "「%s」" % str(person.title)
		title_ok = title_ok and LifeSummary._sw(t, tfs) <= room
		if LifeSummary._sw(t, tfs + 2) > room:
			shrunk_for = r
	title_ok = title_ok and (tfs == P.FS_TITLE or shrunk_for != "")
	check(title_ok, "称号两边一个字号、都放得下（%d）" % tfs)
	tp.free()
	var narrow: Control = LifeSummary.new()
	narrow.setup(life, content, names, 600.0)
	check(narrow.custom_minimum_size.x == LifeSummary.MIN_W, "再窄也不窄过最小宽")
	narrow.free()

	# 一路上升过档的那站放不下「（N 岁起）」：要么一起缩字写全，要么写起步时那条路；不能拿起步的岁数配最高那一档
	var promo := {"age": 22, "top": 36, "label": "托关系进的单位 · 副手", "first": "托关系进的单位", "rank": "", "gap": false}
	var promo_ok := true
	var saw_first := false
	var saw_later := false
	for room in range(120, 560, 6):
		var said := LifeSummary.stop_text(promo, float(room))
		if str(said.later) != "":
			saw_later = true
			promo_ok = promo_ok and str(said.later) == "（36 岁起）" and int(said.fs) >= P.FS_CAPTION and str(said.text) == str(promo.label)
			promo_ok = promo_ok and LifeSummary._sw(str(said.text), int(said.fs)) + 4.0 + LifeSummary._sw(str(said.later), P.FS_CAPTION) <= float(room)
		else:
			saw_first = true
			promo_ok = promo_ok and not str(said.text).contains("副手")
	check(promo_ok and saw_first and saw_later, "升过档的站：放得下写「岁起」，放不下写起步那条路，不把起步岁数配最高那档")
	var flat := LifeSummary.stop_text({"age": 6, "top": 6, "label": "上小学，放了学帮家里", "first": "上小学，放了学帮家里"}, 120.0)
	check(str(flat.later) == "" and str(flat.text) == "上小学", "没升过档的站照旧先省逗号后面的：%s" % str(flat))
	check(str(ms[-1].first) == "在外地工作" and str(ms[-1].label) == "在外地 · 带一摊事", "并成一站的记着起步那一档：%s" % str(ms[-1]))
	check(str(ss[0].first) == str(ss[0].label), "换个说法（没升档）起步那一档跟着换：%s" % str(ss[0]))
	# 名字不拆到两行（默认名、存档名、两个名字挨着都一样）
	var named := "每年腊月 小满 都去车站接 阿蘅 ，小满阿蘅两个人站在风口里，一站就是一下午。"
	var keep := ["小满", "阿蘅"]
	var name_ok := true
	for w in range(120, 520, 5):
		for lines in [LifeSummary.wrap_text(named, float(w), fs, false, keep), LifeSummary.card_lines(named, float(w), fs, keep), LifeSummary.balanced(named, float(w), fs, keep)]:
			var joined := ""
			for i in lines.size():
				var ln: String = lines[i]
				if i < lines.size() - 1:
					var tail := ln.substr(maxi(0, ln.length() - 1))
					var head := str(lines[i + 1]).substr(0, 1)
					if (tail == "小" and head == "满") or (tail == "阿" and head == "蘅"):
						name_ok = false
				joined += ln
			name_ok = name_ok and joined.replace(" ", "") == named.replace(" ", "")
	check(name_ok, "名字不从中间断开，也不丢字")
	check(m.keep.has("小满") and m.keep.has("青青") and m.keep.has("梅梅"), "不拆的名字有界面上的也有存档里的：%s" % str(m.keep))
	# 页脚的闲话一句一句折：哪一行都不跨两句
	var chatty := life.duplicate(true)
	chatty.duet.epitaph = ["小满在默契时刻里被猜了 12 回，有 9 回选得跟本人一样。", "阿蘅的影子像她自己，十回里有八回。", "街坊说这俩孩子从小就形影不离，谁也离不开谁。", last_line]
	var cp: Control = LifeSummary.new()
	cp.setup(chatty, content, names, 1488.0)
	var note_lines: PackedStringArray = cp._layout.note_lines
	var notes_ok := "".join(note_lines) == "".join(cp.model.between.notes) and note_lines.size() >= 3
	var at := 0
	var ends := []
	for n in cp.model.between.notes:
		at += str(n).length()
		ends.append(at)
	var pos := 0
	for ln in note_lines:
		var from := pos
		pos += ln.length()
		for e in ends:
			if int(e) > from and int(e) < pos:
				notes_ok = false  # 一句的末尾落在一行中间：两句拼在一行里了
	check(notes_ok, "闲话一句一句地折：%s" % str(note_lines))
	cp.free()
	# 两个人同名、结局对不上内容表：按行的先后分称号，不对调
	var twin := {"log": [{"turn": 9, "age": 70, "kind": "end", "text": "「白头」灯。\n小满 ·「读书人」读书。\n小满 ·「又支起来了」摆摊。"}],
		"persons": {"qing": {"name": "小满"}, "mei": {"name": "小满"}}, "ending": {"pair": "nope", "lives": {"qing": "nope", "mei": "nope"}}}
	var tm: Dictionary = LifeSummary.build(twin, content, {"qing": "小满", "mei": "小满"})
	check(str(tm.people.qing.title) == "读书人" and str(tm.people.mei.title) == "又支起来了", "两个人同名，称号按先青后梅分")
	# 封顶的那项一天天加回去差个零点零几：算到过顶
	var cap := life.duplicate(true)
	cap.persons.qing.born.mind = 9.0
	cap.persons.qing.stats.mind = 8.0
	for e in cap.log:
		if str(e.kind) == "day":
			e.gains = {"qing": {"mind": 0.0}}
			if int(e.turn) == 1:
				e.gains = {"qing": {"mind": 0.97}}
			if int(e.turn) == 2:
				e.gains = {"qing": {"mind": -1.97}}
	var cm: Dictionary = LifeSummary.build(cap, content, names).people.qing.stats.mind
	check(int(cm.peak) == 100 and int(cm.final) == 80, "离 10 不到 0.05 就算到过顶：%s" % str(cm))
	# 服务器记着最高（persons.peak）：用它，半截日志也照用；老存档没有才从日志加回去
	var kept := life.duplicate(true)
	kept.persons.qing.peak = {"body": 6.3, "mind": 9.42, "charm": 3.0, "luck": 2.0}
	kept.logTotal = entries.size() + 500
	var kq: Dictionary = LifeSummary.build(kept, content, names).people.qing.stats
	check(int(kq.mind.peak) == 94 and int(kq.body.peak) == 63 and int(kq.body.final) == 50, "服务器记的最高是准数，半截日志也用：%s" % str(kq))
	kept.persons.qing.peak = {"body": 4.0}
	check(int(LifeSummary.build(kept, content, names).people.qing.stats.body.peak) == 50, "记的最高比现在还低：取现在的")
	# 部署那天还在过的一辈子：服务器从那天才开始记（心智记的 8.9），日志加回去前半辈子到过 10：信日志的
	var mid := life.duplicate(true)
	mid.persons.qing.peak = {"body": 5.0, "mind": 8.9, "charm": 3.0, "luck": 2.0}
	var mq: Dictionary = LifeSummary.build(mid, content, names).people.qing.stats
	check(int(mq.mind.peak) == 100, "半路才开始记的：日志里加回去更高就用加回去的：%s" % str(mq.mind))
	var drift_kept := drift.duplicate(true)
	drift_kept.persons.qing.peak = {"body": 5.0, "mind": 10.0, "charm": 2.99, "luck": 2.0}
	var dk: Dictionary = LifeSummary.build(drift_kept, content, names).people.qing.stats.charm
	check(int(dk.peak) == int(dk.final), "加回去的只多零头：用记的：%s" % str(dk))

	# 两条线：按日子记那天几岁、有没有一块儿做事；最后一回一块儿做事那年；各自画到几岁
	var tl2: Dictionary = m.lines
	check(tl2.ages.size() == 40 and int(tl2.last) == 5 and tl2.with.count(true) == 3, "两条线：一个日子一个点，搭伴的那几天：%s" % str(tl2.last))
	check(int(tl2.end.qing) == 81 and bool(tl2.gone.qing) and not bool(tl2.gone.mei) and int(tl2.end.mei) == 39, "走了的画到走的那年，还在的画到最后一个日子")
	check(hm.lines.is_empty() and LifeSummary.build({"log": [{"turn": 1, "age": 3, "kind": "day"}]}, content, names).lines.is_empty(), "半截日志、日子太少不画两条线")
	var cl := LifeSummary.closeness_by_age([5, 5, 6, 7, 20, 26], [true, true, true, false, false, false], 30)
	var cl_ok := cl.size() == 31 and float(cl[0].y) > 0.8 and float(cl[5].y) > float(cl[25].y) and float(cl[25].y) < 0.05
	for v in cl:
		cl_ok = cl_ok and float(v.y) >= 0.0 and float(v.y) <= 1.0
	check(cl_ok, "每一岁挨得多近：小时候挨着、后来分开，都在 0~1：%s" % str(cl.slice(0, 8)))
	# 结局图鉴：一格一个结局，这一回的、见过的、藏着的；头一回走到的；组合数
	var at_life := life.duplicate(true)
	var hid := str(content.atlas.hidden[0])
	at_life.legacy = {"seen": {"pair": {str(pair_end.id): 2, "e_nod": 1}, "lives": {str(content.endings.lives[0].id): 2, str(content.endings.lives[1].id): 1}},
		"past": [{"life": 1, "pair": "e_nod", "persons": {"qing": {"ending": "x"}, "mei": {"ending": "y"}}}, {"life": 1, "pair": "e_nod", "persons": {"qing": {"ending": "x"}, "mei": {"ending": "y"}}}]}
	var am: Dictionary = LifeSummary.build(at_life, content, names).atlas
	var states := {}
	for c in am.cells:
		states[str(c.id)] = str(c.state)
	check(am.cells.size() == content.endings.pair.size() and states[str(pair_end.id)] == "this" and states["e_nod"] == "seen" and (states[hid] == "hidden" or not states.has(hid)), "图鉴的格：这一回、见过、藏着：%s" % str(states))
	check(int(am.have) == 2 and int(am.lives_have) == 2 and int(am.combos) == 2, "见过几种、一生几种、组合（小传里重复的算一种，这一世补上）：%d %d %d" % [int(am.have), int(am.lives_have), int(am.combos)])
	check(am.fresh == [str(pair_end.title), str(content.endings.lives[0].title)], "头一回走到的：这一世的结局和这一世头一回的一生：%s" % str(am.fresh))
	var at_text := LifeSummary.atlas_text(am)
	check(at_text.contains("2 / %d" % content.endings.pair.size()) and at_text.contains("还有 %d 种没见过" % (content.endings.pair.size() - 2)) and at_text.contains("走过 2 种组合"), "图鉴那行字：" + at_text)
	check(at_text.contains("最近 2 世走过"), "服务器没记跨世组合：只说最近几世：" + at_text)
	var at_kept := at_life.duplicate(true)
	at_kept.legacy.seen.combos = {"e_nod|x|y": 1, "e_old|a|b": 1, "e_older|c|d": 2}
	var ak: Dictionary = LifeSummary.build(at_kept, content, names).atlas
	check(int(ak.combos) == 4 and not LifeSummary.atlas_text(ak).contains("最近"), "服务器记着的组合并进来（小传里的不重算）：%d %s" % [int(ak.combos), LifeSummary.atlas_text(ak)])
	check(LifeSummary.combo_key("e_nod", null, "y") == "e_nod||y", "组合的名字：null 算空的，和服务器一样")
	check(m.atlas.is_empty(), "没有图鉴（老服务器）就不画")
	var ap: Control = LifeSummary.new()
	ap.setup(at_life, content, names, 1488.0)
	var plain: Control = LifeSummary.new()
	plain.setup(life, content, names, 1488.0)
	check(int(ap._layout.atlas_rows) >= 1 and ap.custom_minimum_size.y > plain.custom_minimum_size.y, "有图鉴的纸更高，格子排得下")
	check(int(ap._layout.atlas_per) * (LifeSummary.CELL + LifeSummary.CELL_GAP) - LifeSummary.CELL_GAP <= float(ap._layout.tw) + 0.5, "一行的格子不宽过那几段字")
	ap.free()
	plain.free()

	# 积蓄两边一个字号
	var rich := life.duplicate(true)
	rich.persons.qing.money = 98765432
	rich.persons.mei.money = 12
	var rp: Control = LifeSummary.new()
	rp.setup(rich, content, names, 1488.0)
	var mfs := int(rp._layout.money_fs)
	var cw := LifeSummary._cell_w(rp.model.people.qing, float(rp._layout.card_w) - 56.0)
	var fits := LifeSummary._sw("98765432", mfs) + 4.0 + LifeSummary._sw("块", P.FS_CAPTION) <= cw - 8.0
	check(mfs < P.FS_H and (fits or mfs == P.FS_CAPTION), "积蓄两边一个字号，长的也放得下（%d）" % mfs)
	rp.free()
	# 存下来的图多大：长边不过纹理上限，宽高比不变（无头跑的时候 save_png 拿不到图，尺寸单独查）
	var big := LifeSummary.save_size(Vector2(1560, 5200))
	var small := LifeSummary.save_size(Vector2(1560, 1400))
	check(maxi(big.x, big.y) <= LifeSummary.MAX_TEXTURE and small.x == int(floor((1560 + LifeSummary.SAVE_MARGIN * 2.0) * 2.0)), "存图尺寸：%s / %s" % [str(big), str(small)])
	check(absf(float(big.x) / float(big.y) - (1560.0 + 80.0) / (5200.0 + 80.0)) < 0.002, "超高的纸整体缩，不变形")
	# 服务器真出的结局（tools/shots/ending_dump.mjs 存的）：day.track 那几站画得出来，格式对不上就在这儿抓到
	var sample_path := ProjectSettings.globalize_path("res://").path_join("../tools/shots/ending_sample.json").simplify_path()
	if FileAccess.file_exists(sample_path):
		var sample: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(sample_path))
		var sm: Dictionary = LifeSummary.build(sample, content, {})
		var labels: Array = sm.people.mei.stops.map(func(x): return "%d %s" % [int(x.age), str(x.label)])
		check(labels.has("17 不念了，打零工"), "服务器记的 day.track 成了一站：%s" % str(labels))
		check(str(sm.pair.title) != "" and not sm.people.qing.stats.is_empty() and int(sm.between.memories) > 0, "样张整理得出结局、四项、回忆")
	else:
		print("  （没找到 tools/shots/ending_sample.json，跳过样张那两条：只在仓库里跑才有）")

	# 存图：不在树里要报错；在树里存完把临时画布收走
	var saver: Control = LifeSummary.new()
	saver.setup(life, content, names)
	check(await saver.save_png("user://unit_summary_save.png") != OK, "不在场景树里存图要报错")
	root.add_child(saver)
	await process_frame
	var before := saver.get_child_count()
	var out := "user://unit_summary_save.png"
	var err: Error = await saver.save_png(out)
	await process_frame
	check(err == OK or not FileAccess.file_exists(out), "存图没成不说成了")
	if err == OK:
		var img := Image.load_from_file(ProjectSettings.globalize_path(out))
		check(img != null and img.get_width() <= LifeSummary.MAX_TEXTURE and img.get_width() > 1000, "存下来的图不超过纹理上限")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(out))
	check(saver.get_child_count() == before, "存完把临时画布收走")
	saver.queue_free()

	if fails == 0:
		print("✓ 一生：一路 / 名次 / 四项 / 钱 / 出身 / 孩子 / 街坊那句话 / 回忆先后 / 半截日志 / 老存档 / 折行 / 画 / 存图")
	quit(1 if fails > 0 else 0)
