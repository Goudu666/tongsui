extends "res://scripts/pursuit/part.gd"
## 工作（docs/WORK.md 第 7 节，服务器那头是 server/src/part_work.ts）。「想做点什么」里「工作」那条线整页归这儿画：
##   手上的活   工牌（职位、楼梯、身边三个人、考评）、今天交代的、这一行的几种干法
##   换一行     十三行，收不收、从几级干起
##   履历       十三行各升到哪儿、哪几件大活做成了
##   开店       九种店；TA 有店的，去一起守着
## now 是 { qing: {…}, mei: {…} }：id 哪一行、title 职位、r 三个人各多近、foe 对头几级、rev 离考评几轮、perf 攒了几成、task [做法, 几轮, 要几轮]、shop、done 做成过的大活（"build0"）、great [大活, 做完几步, 这步几轮, 要几轮, 上一步那句]

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const T := preload("res://scripts/pursuit/free_text.gd")
const Bits := preload("res://scripts/pursuit/free_bits.gd")
const Papers := preload("res://scripts/pursuit/work_bits.gd")
const Money := preload("res://scripts/ui/money.gd")
const MARKS := {"office": "文", "teach": "师", "factory": "厂", "craft": "匠", "chef": "厨", "news": "报", "shop": "店", "build": "工", "haul": "车", "stage": "乐", "art": "画", "coach": "练", "med": "医"}
const SHOP_MARKS := {"grocer": "卖", "noodle": "面", "books": "书", "music": "琴", "studio": "画", "repair": "修", "sports": "球", "tutor": "灯", "clinic": "诊"}

var tab_at := ""             ## "" 手上的活 / jobs 换一行 / shops 开店
var sure: Array = []         ## 等着点第二下的那张：["hire", id] / ["open", id] / ["join", ""]


func careers() -> Array:
	return T.list(T.dict(ui.m.content.get("work")).get("careers"))


func shops() -> Array:
	return T.list(T.dict(ui.m.content.get("work")).get("shops"))


func career(id: String) -> Dictionary:
	return _by(careers(), id)


func shop(id: String) -> Dictionary:
	return _by(shops(), id)


func mine() -> Dictionary:
	return T.dict(now.get(str(ui.m.my_role)))


func theirs() -> Dictionary:
	return T.dict(now.get(ui._other()))


## 职位怎么叫：六级那天挑了路的，八级往上各叫各的（服务器那头 career.ts 的 careerTitle）
func rank(id: String, lv: int, d: Dictionary) -> String:
	if lv < 1:
		return "新来的"
	var path := str(d.get("path", ""))
	if lv >= 8 and path != "" and str(d.get("id", "")) == id:
		return str(T.list(T.dict(T.dict(career(id).get("fork")).get(path)).get("ranks"))[lv - 8])
	return T.rank(T.hobby(ui.m.content, id), lv)


## 那排签上「工作」底下写什么
func line_sub() -> String:
	var d := mine()
	if d.has("id"):
		var r := rank(str(d.id), int(d.get("lv", 0)), d)
		if d.has("shop"):  # 签上只写得下四个字：招牌长的写是什么店
			return _trade(d) if _trade(d).length() <= 4 else str(shop(str(d.shop.k)).get("name", "铺子"))
		return _trade(d) if r.length() > 4 else r
	return "做学问去了" if str(d.get("why", "")) == "study" else "还没着落"


func note() -> Dictionary:
	var big := T.list(mine().get("big"))
	if big.size() == 3 and str(ui._me().get("id", "")) == str(mine().get("id", "-")):
		return {"title": "今天" + str(big[0]), "pct": int(100.0 * (8 - int(big[2])) / 8.0)}
	var task := T.list(mine().get("task"))
	if str(ui._me().get("id", "")) != str(mine().get("id", "-")):
		return {}
	if task.size() < 3 or int(task[1]) >= int(task[2]):  # 今天的交了，写手上那件大活
		var great := T.list(mine().get("great"))
		return {"title": "大活：" + str(great[0]), "pct": int(100.0 * (int(great[1]) + float(great[2]) / float(great[3])) / 5.0)} if great.size() == 5 else {}
	var w := T.way(T.hobby(ui.m.content, str(mine().id)), str(task[0]))
	return {"title": "今天要交：" + str(w.get("name", "")), "pct": int(100.0 * int(task[1]) / int(task[2]))}


func lock(hobby: Dictionary, _way: Dictionary) -> String:
	if str(hobby.get("line", "")) != "work":
		return ""
	var d := mine()
	var id := str(d.get("id", ""))
	if id == str(hobby.id) or (id == "shop" and str(shop(str(T.dict(d.get("shop")).get("k", ""))).get("also", "")) == str(hobby.id)):
		return ""
	return {"study": "还在念书做学问", "none": "先找份工作"}.get(str(d.get("why", "")), "你不干这一行")


func on_state(was: Dictionary) -> void:
	var a := str(T.dict(was.get(str(ui.m.my_role))).get("id", ""))
	if a != str(mine().get("id", "")):
		tab_at = ""
		sure = []


func fill_line(box: VBoxContainer) -> void:
	var d := mine()
	if str(d.get("why", "")) == "study":
		_study(box)
		return
	if not d.has("id") and tab_at == "":
		tab_at = "jobs"
	if not sure.is_empty():
		_sure(box)
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	for x in [["", "手上的活"], ["jobs", "换一行" if d.has("id") else "找份工作"], ["shops", "自己开店"], ["past", "履历"]]:
		if (x[0] == "" and not d.has("id")) or (x[0] == "jobs" and d.has("off")):  # 退下来的不换行了
			continue
		var b := Bits.Pick.new(str(x[1]), 0, ui._color(), tab_at == x[0])
		b.pressed.connect(func():
			tab_at = str(x[0])
			ui.refill())
		row.add_child(b)
	match tab_at:
		"jobs": _jobs(box)
		"shops": _shops(box)
		"past": _past(box)
		_: _mine(box)


## 十级了，底下那行写什么：前头还有人、还是人家已经管你叫那个名号了
static func _peak(c: Dictionary, d: Dictionary) -> String:
	var a := T.list(d.get("ahead"))
	return "人家管你叫，" + str(c.get("crown", "")) if a.size() == 5 and int(a[0]) >= T.list(c.get("ahead")).size() else "十级了，前头还有人"


## 前头的人（docs/WORK.md 第 3e 节，服务器那头 career_ahead.ts）：[赶上几位, 走了几成, 说到哪一步, 后头几个, 要几级才听说]
func _ahead(box: VBoxContainer, c: Dictionary, d: Dictionary) -> void:
	var a := T.list(d.get("ahead"))
	var list := T.list(c.get("ahead"))
	if a.size() != 5 or list.is_empty():
		return
	var k := int(a[0])
	var all := k >= list.size()
	var tail := "干着干着就赶上了"
	var line := "过一阵，人家又会说起一位来。"
	if all:
		tail = "后头跟上来 %d 个" % int(a[3]) if int(a[3]) > 0 else "回头看看"
		line = str(T.list(list[-1])[3])
	elif int(a[4]) > 0:
		tail = "%d 级再打听" % int(a[4])
		line = str(T.list(list[k - 1])[3]) if k > 0 else line
	elif int(a[2]) > 0:
		line = str(T.list(list[k])[int(a[2])])
	elif k > 0:
		line = str(T.list(list[k - 1])[3])
	box.add_child(Papers.Ahead.new(ui._color(), {"names": list.map(func(x): return x[0]), "k": k, "pct": int(a[1]), "met": int(a[2]) > 0, "behind": int(a[3]), "tail": tail, "line": line}))


func _mine(box: VBoxContainer) -> void:
	var d := mine()
	var id := str(d.id)
	var c := career(id)
	var lv := int(d.get("lv", 0))
	var row := T.row(ui.mine, id)
	var who := T.dict(c.get("people")).duplicate()
	var old := T.list(who.get("old"))
	if old.size() == 2 and lv >= int(old[0]):  # 跟上司一样大了，改口（服务器那头 career.ts 的 careerCall）
		who.boss = str(old[1])
	var r := T.list(d.get("r"))
	var till := T.dict(d.get("shop"))
	var ta := theirs()
	var people: Array = []
	if r.size() == 3:
		people = [[str(who.boss), r[0], "上司" if id != "shop" else "房东"], [str(who.mate), r[1], "搭档" if id != "shop" else "邻居"], [str(who.foe), r[2], "对头"]]
		if id == "shop":
			people[0][0] = "收房钱的"
	var off := T.list(d.get("off"))  # 六十岁退下来了：没有考评，头一个是接班的
	if off.size() == 2 and people.size() == 3:
		people[0][0] = str(off[0])
		people[0][2] = "接班"
	box.add_child(Papers.Badge.new(ui._color(), {
		"mark": SHOP_MARKS.get(str(till.get("k", "")), MARKS.get(id, "工")), "title": rank(id, lv, d), "trade": _trade(d), "lv": lv, "pct": int(row[1]),
		"next": "再往上是" + rank(id, lv + 1, d) if lv < 10 else _peak(c, d), "foe": int(d.get("foe", 0)), "people": people,
		"hot": bool(d.get("hot", false)), "seat": str(d.get("seat", "")),
		"review": "%s还有 %d 轮" % [str(T.dict(c.get("review")).get("name", "考评")), int(d.get("rev", 0))] if d.has("rev") else ("退下来了，爱来就来" if off.size() == 2 else "干上一轮就认识人了"),
		"perf": int(d.get("perf", 0)) if off.size() < 2 else int(off[1]) * 25, "stars": int(d.get("stars", 0)),
		"ta": "%s：%s · %s" % [ui._name(), _trade(ta), rank(str(ta.id), int(ta.get("lv", 0)), ta)] if ta.has("id") and ui._ta_here() else "",
	}))
	var lines := PackedStringArray()
	var big := T.list(d.get("big"))
	if big.size() >= 2:
		lines.append("今天%s，干得越难越漂亮，再有 %d 轮" % [str(big[0]), int(big[2])] if int(big[1]) == 0 else "再上 %d 天班，%s" % [int(big[1]), str(big[0])])
	if str(d.get("seat", "")) == "open":
		lines.append("%s还空着，谁先到八级归谁" % str(T.list(c.get("seat"))[0]))
	if not lines.is_empty():
		Kit.label(box, "。".join(lines), P.FS_LABEL, P.INK_MID)
	var pupil := T.list(d.get("pupil"))
	if pupil.size() == 2 or int(d.get("taught", 0)) > 0:
		var bits := PackedStringArray()
		if pupil.size() == 2:
			bits.append("%s跟着你学，学了 %d%%" % [str(pupil[0]), int(pupil[1]) * 25])
		if int(d.get("taught", 0)) > 0:
			bits.append("教出来过 %d 个" % int(d.taught))
		Kit.label(box, "。".join(bits), P.FS_LABEL, P.INK_MID)
	var task := T.list(d.get("task"))
	if task.size() >= 3:
		var w := T.way(T.hobby(ui.m.content, id), str(task[0]))
		var doing := str(ui._me().get("way", "")) == str(task[0])
		var t := Papers.Task.new(ui._color(), {"head": str(who.boss) + "交代", "title": str(w.get("name", "")), "n": int(task[1]), "need": int(task[2]), "doing": doing})
		t.pressed.connect(func(): ui._choose(id, str(task[0])))
		box.add_child(t)
	var great := T.list(d.get("great"))
	if great.size() == 5:
		box.add_child(Papers.Great.new(ui._color(), {"title": str(great[0]), "k": int(great[1]), "n": int(great[2]), "need": int(great[3]), "line": str(great[4])}))
	_fork(box, c, d, str(who.foe))
	_ahead(box, c, d)
	if not till.is_empty():
		_front(box, till)
	# 店里还接着老手艺的（面馆里照样颠勺）：两样都摆
	var also := str(shop(str(till.get("k", ""))).get("also", ""))
	if ui._pick != also or also == "":
		ui._pick = id
	if also != "":
		var flow := HBoxContainer.new()
		flow.add_theme_constant_override("separation", 10)
		box.add_child(flow)
		for h in [id, also]:
			var hob := T.hobby(ui.m.content, h)
			var b := Bits.Pick.new(str(hob.name), T.level(ui.mine, h), ui._color(), ui._pick == h)
			b.pressed.connect(func():
				ui._pick = h
				ui.refill())
			flow.add_child(b)
	ui.fill_ways(box)


## 六级那天挑的路：带人的是手底下三个人，磨手艺的是送上门的难题（服务器那头 career_fork.ts）
func _fork(box: VBoxContainer, c: Dictionary, d: Dictionary, foe: String) -> void:
	var crew := T.dict(d.get("crew"))
	if not crew.is_empty():
		var left := T.list(crew.get("at")).any(func(x): return int(x) < 2)
		var say := str(crew.get("say", ""))
		Kit.label(box, "手底下的人%s%s" % ["，再干 %d 轮派一个出去。" % maxi(1, int(crew.get("go", 0))) if left else "，三个都出挑了。", say], P.FS_LABEL, P.INK_MID)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		box.add_child(row)
		var folk := T.list(c.get("crew"))
		for i in mini(folk.size(), T.list(crew.get("at")).size()):
			var h := Papers.Hand.new(ui._color(), {"title": str(folk[i][0]), "at": int(crew.at[i]), "pct": int(crew.pts[i]), "pick": int(crew.get("pick", -1)) == i})
			h.pressed.connect(func(): send({"teach": i}))
			row.add_child(h)
	var hard := T.dict(d.get("hard"))
	if not hard.is_empty():
		var list := T.list(c.get("hard"))
		var at := int(hard.get("i", 0))
		var over := at >= list.size()
		var tail := "四件都从你手上过去了"
		if not over:
			tail = "升到 %d 级，更难的才送得来" % int(hard.lv) if hard.has("lv") else "再干 %d 轮，%s" % [int(hard.get("wait", 1)), "再试一回" if int(hard.get("tries", 0)) > 0 else "下一件就送来"]
		var on := hard.has("odds")
		var b := Papers.Hard.new(ui._color(), {"title": str(list[at][0]) if not over and (on or int(hard.get("tries", 0)) > 0) else ("都做成了" if over else "难题"), "line": str(hard.get("say", "外头还不知道你有这双手。")), "done": at,
			"odds": int(hard.odds) if on else -1, "pct": int(hard.get("pct", 0)), "tail": tail, "foe": foe, "both": bool(hard.get("both", false))})
		b.pressed.connect(func(): send({"both": true}))
		box.add_child(b)


## 自己的店：店面画出来，底下一条是攒钱要添的下一样
func _front(box: VBoxContainer, till: Dictionary) -> void:
	var k := shop(str(till.k))
	var met := T.list(till.get("met"))
	var folk: Array = []
	for i in met.size():
		folk.append([str(T.dict(T.list(k.get("regulars"))[i]).get("who", "")), int(met[i])])
	box.add_child(Papers.Front.new(ui._color(), {"mark": SHOP_MARKS.get(str(till.k), "店"), "sign": str(till.get("sign", "")), "goods": T.list(k.get("goods")).map(func(x): return str(x.title)), "have": int(till.get("goods", 0)),
		"grow": int(till.get("grow", 0)), "regulars": folk, "today": int(till.get("today", 0)), "best": int(till.get("best", 0)), "guests": int(till.get("guests", 0))}))
	var hung := T.list(till.get("hung"))
	if not hung.is_empty():
		Kit.label(box, "店里摆着自己做的：" + "、".join(PackedStringArray(hung)), P.FS_LABEL, P.INK_MID)
	var steps := T.list(k.get("grow"))
	var at := int(till.get("grow", 0))
	if at >= steps.size():
		return
	var g := T.dict(steps[at])
	var b := Papers.Task.new(ui._color(), {"head": "店里想添", "title": str(g.title), "cost": float(g.cost), "have": purse(), "lock": str(till.get("cant", ""))})
	b.pressed.connect(func(): send({"grow": true}))
	box.add_child(b)


func _jobs(box: VBoxContainer) -> void:
	var d := mine()
	Kit.label(box, "换一行，身边的人也换。从前练到的级数留着，哪天回来接着干", P.FS_LABEL, P.INK_MID)
	var grid := _grid(box)
	for c in _near_first(careers()):
		if str(c.id) == str(d.get("id", "")):
			continue
		var hob := T.hobby(ui.m.content, str(c.id))
		var lv := maxi(T.level(ui.mine, str(c.id)), head_start(c, {}))
		var t := Papers.Offer.new(ui._color(), {"mark": MARKS.get(str(c.id), "工"), "title": str(hob.get("name", "")), "line": "从%s到%s" % [T.rank(hob, maxi(1, lv)), T.rank(hob, 10)], "brief": "能干到" + T.rank(hob, 10),
			"note": ("从 %d 级干起" % lv if lv > 0 else "从头干起") + _price(float(T.dict(c.need).get("money", 0))), "lock": why_not(T.dict(c.need), float(T.dict(c.need).get("money", 0)))})
		t.pressed.connect(_ask.bind(["hire", str(c.id)]))
		grid.add_child(t)
	_foot(box)


func _shops(box: VBoxContainer) -> void:
	var till := T.dict(mine().get("shop"))
	var ta_till := T.dict(theirs().get("shop"))
	var bare := bool(mine().get("bare", false))
	Kit.label(box, "「%s」开着呢，先守好这一间" % str(till.get("sign", "")) if not till.is_empty() else "门脸有了，招牌还空着。挑一样卖，不要本钱" if bare else "会什么就开什么店。招牌上写你的名字，卖的东西一样样添出来", P.FS_LABEL, P.INK_MID)
	var grid := _grid(box)
	if till.is_empty() and not ta_till.is_empty() and not bool(ta_till.get("ta", false)):
		var j := Papers.Offer.new(ui._color(), {"mark": SHOP_MARKS.get(str(ta_till.k), "店"), "title": str(ta_till.get("sign", "")), "line": "%s的店" % ui._name(), "note": "去一起守着，招牌写两个人"})
		j.pressed.connect(_ask.bind(["join", str(ta_till.k)]))
		grid.add_child(j)
	for k in _near_first(shops()):
		var cost := 0.0 if bare else float(k.cost)
		var no := why_not(T.dict(k.need), cost)
		if not till.is_empty():
			no = "正开着" if str(till.k) == str(k.id) else "先守好这一间"
		var t := Papers.Offer.new(ui._color(), {"mark": SHOP_MARKS.get(str(k.id), "店"), "title": str(k.name), "line": "招牌货：" + str(k.goods[0].title), "note": "门脸现成" if bare else "本钱 " + Money.text(cost), "lock": no})
		t.pressed.connect(_ask.bind(["open", str(k.id)]))
		grid.add_child(t)
	_foot(box)


## 履历：十三行各升到哪儿、二十六件大活做成了哪几件。点没在干的，去那一行
func _past(box: VBoxContainer) -> void:
	var d := mine()
	var done := T.list(d.get("done"))
	var tried := careers().filter(func(c): return T.level(ui.mine, str(c.id)) > 0).size()
	Kit.label(box, "十三行干过 %d 行，二十六件大活做成 %d 件。%s" % [tried, done.size(), "大活干到七级就有人来问" if done.is_empty() else "做成的都在作品单子上"], P.FS_LABEL, P.INK_MID)
	# 干活碰上的老熟人：各来过几回、上回说到哪儿。来得多的在前头
	var known := T.list(d.get("known")).duplicate()
	known.sort_custom(func(a, b): return int(a[2]) > int(b[2]))
	for x in known.slice(0, 4):
		var who := T.dict(T.list(career(str(x[0])).get("known"))[int(x[1])])
		box.add_child(Papers.Known.new(ui._color(), {"mark": MARKS.get(str(x[0]), "工"), "who": str(who.who), "n": int(x[2]), "say": str(who.says[int(x[2]) - 1])}))
	var grid := _grid(box)
	var order: Array = range(careers().size()).map(func(i): return [-T.level(ui.mine, str(careers()[i].id)), i])  # 干得久的排前头
	order.sort()
	for x in order:
		var c: Dictionary = careers()[x[1]]
		var id := str(c.id)
		var lv := T.level(ui.mine, id)
		var here := id == str(d.get("id", ""))
		var names: Array = []
		for i in T.list(c.get("greats")).size():
			names.append(str(c.greats[i].name) if done.has(id + str(i)) else "")
		var t := Papers.Past.new(ui._color(), {"mark": MARKS.get(id, "工"), "title": str(T.hobby(ui.m.content, id).get("name", "")), "rank": rank(id, lv, d) if lv > 0 else "", "lv": lv, "greats": names, "here": here,
			"disabled": here or why_not(T.dict(c.need), float(T.dict(c.need).get("money", 0))) != ""})
		t.pressed.connect(_ask.bind(["hire", id]))
		grid.add_child(t)
	_foot(box)


func _ask(what: Array) -> void:
	sure = what
	ui.refill()


## 换工作、开店要点第二下：写清楚丢下什么、从哪儿干起
func _sure(box: VBoxContainer) -> void:
	var kind := str(sure[0])
	var id := str(sure[1])
	var d := mine()
	var card := Kit.card(ui._color(), 36.0)
	box.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	card.add_child(v)
	var to := career(id if kind == "hire" else "shop")
	var k := shop(id)
	Kit.title(v, "去%s" % str(T.hobby(ui.m.content, id).get("name", "")) if kind == "hire" else ("去%s店里" % ui._name() if kind == "join" else "开一间" + str(k.name)), 46, ui._color())
	var lines: Array = []
	var stay := kind == "open" and bool(d.get("bare", false)) # 店早就是自己的，只差一块招牌
	if stay:
		lines.append("店还是这间店，人都在，级数接着往上走。")
	elif d.has("id"):
		var old := T.dict(career(str(d.id)).get("people"))
		lines.append("%s、%s就不在身边了。%s的级数替你留着。" % [str(old.mate), str(old.foe), str(T.hobby(ui.m.content, str(d.id)).get("name", ""))])
	var lv := maxi(T.level(ui.mine, str(to.id)), head_start(to, k if kind != "hire" else {}))
	if not stay:
		lines.append(("从 %d 级，%s干起。" % [lv, T.rank(T.hobby(ui.m.content, str(to.id)), lv)]) if lv > 0 else "从头干起。")
	var great := T.list(d.get("great"))
	if great.size() == 5 and not stay:
		lines.append("手上那件「%s」得撂下，做成的那 %d 步不算了。" % [str(great[0]), int(great[1])] if int(great[1]) > 0 else "刚接的「%s」得撂下。" % str(great[0]))
	if kind == "open":
		lines.append(("招牌挂上。" if stay else "本钱付出去，招牌挂上。") + "头一样要琢磨出来的，是%s。" % str(k.goods[0].title))
	elif kind == "join":
		lines.append("招牌重新写，两个人的字挨在一起。账记在一本上。")
	else:
		lines.append("那边的上司是%s，跟你搭伙的是%s。" % [str(to.people.boss), str(to.people.mate)])
	for s in lines:
		Kit.label(v, s, P.FS_BODY, P.INK)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	v.add_child(row)
	ui.m._button(row, "去报到" if kind == "hire" else ("挂招牌" if kind == "open" else "一起守着"), _go)
	ui.m._quiet(row, "再想想", func():
		sure = []
		ui.refill())


## 换过去就接着干头一样：人点一下，别让他再挑一回
func _go() -> void:
	var kind := str(sure[0])
	var id := str(sure[1])
	sure = []
	tab_at = ""
	send({"hire": id} if kind == "hire" else ({"open": id} if kind == "open" else {"join": true}))
	var to := id if kind == "hire" else "shop"
	var hob := T.hobby(ui.m.content, to)
	var lv := maxi(T.level(ui.mine, to), head_start(career(to), shop(id) if kind != "hire" else {}))
	var best := ""
	for w in T.list(hob.get("ways")):
		if int(w.lv) <= lv and str(w.get("who", "")) != "duo":
			best = str(w.id)
	ui._choose(to, best)


func _study(box: VBoxContainer) -> void:
	var card := Kit.card(ui._color(), 36.0)
	box.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	card.add_child(v)
	Kit.title(v, "你的工作就是做学问", 46, ui._color())
	Kit.label(v, "念书、写论文、带学生，都在「学习」那一页里接着往上走。", P.FS_BODY, P.INK)
	ui.m._button(v, "去学习那一页", func():
		ui._line = "study"
		ui._pick = "study"
		ui.refill())


## 旁的本事带过来，起步能高几级（服务器那头 career.ts 的 careerSettle）
func head_start(c: Dictionary, k: Dictionary) -> int:
	var ids: Array = T.list(c.get("kin")).duplicate()
	for f in T.list(T.dict(k.get("need")).get("any")):
		var bits := str(f).split("_")
		if bits[0] == "pu":
			ids.append(bits[1])
		elif bits[0] == "pl":
			for h in T.hobbies(ui.m.content):
				if str(h.line) == bits[1]:
					ids.append(str(h.id))
	var top := 0
	for id in ids:
		top = maxi(top, T.level(ui.mine, str(id)))
	return clampi((top - 2) / 2, 0, 4)


## 收不收我。够了是 ""
func why_not(need: Dictionary, cost: float) -> String:
	var flags: Array = ui._flags()
	var any := T.list(need.get("any"))
	if not any.is_empty() and not any.any(func(f): return flags.has(f)):
		var g := gap(need)
		return "%s再练 %d 级就收" % [str(g[1]), int(g[0])] if int(g[0]) <= 2 else str(need.get("say", "还不够"))
	return "本钱还差一点" if cost > purse() else ""


## 离够格还差几级、是哪一样：[几级, 叫什么]。不是靠练级的给 99
func gap(need: Dictionary) -> Array:
	var out: Array = [99, ""]
	for f in T.list(need.get("any")):
		var bits := str(f).split("_")
		if bits.size() != 3 or not bits[0] in ["pu", "pl"]:
			continue
		for h in T.hobbies(ui.m.content):
			if str(h.id if bits[0] == "pu" else h.line) != bits[1]:
				continue
			var lv := T.level(ui.mine, str(h.id))
			if lv > 0 and int(bits[2]) - lv < int(out[0]):
				out = [maxi(1, int(bits[2]) - lv), str(h.name)]
	return out


## 收我的排前头，再练几级就收的跟着，差得远的在后头。一样的照原来的次序
func _near_first(rows: Array) -> Array:
	var flags: Array = ui._flags()
	var far := func(x) -> int:
		var need := T.dict(x.need)
		var any := T.list(need.get("any"))
		var ok := any.is_empty() or any.any(func(f): return flags.has(f))
		return (0 if float(need.get("money", x.get("cost", 0))) <= purse() else 1) if ok else 1 + int(gap(need)[0])
	var out: Array = range(rows.size()).map(func(i): return [far.call(rows[i]), i])
	out.sort()
	return out.map(func(r): return rows[r[1]])


func purse() -> float:
	return float(T.dict(T.dict(ui.m.life.get("persons")).get(str(ui.m.my_role))).get("money", 0.0)) if ui.m.life is Dictionary else 0.0


func _price(cost: float) -> String:
	return " · 本钱 " + Money.text(cost) if cost > 0.0 else ""


func _trade(d: Dictionary) -> String:
	var sign := str(T.dict(d.get("shop")).get("sign", ""))
	return sign if sign != "" else str(T.hobby(ui.m.content, str(d.get("id", ""))).get("name", ""))


func _grid(box: VBoxContainer) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 2)
	box.add_child(g)
	return g


func _foot(box: VBoxContainer) -> void:
	var foot := HBoxContainer.new()
	box.add_child(foot)
	ui.m._quiet(foot, "先不了" if not ui.on() else "接着手上的", ui.m._close_modal)


func _by(rows: Array, id: String) -> Dictionary:
	for x in rows:
		if str(x.id) == id:
			return x
	return {}
