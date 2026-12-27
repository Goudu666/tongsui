extends SceneTree
## 两个人各住各的单测（不需要服务器）：godot --headless --path client -s res://tests/unit_near.gd
## 查 ui/near.gd：真对门一个字不改；不住一处的，没人认识的人家不画门、别人家的点位不摆、醒在自己床边、「对门」一个不剩。

const Near := preload("res://scripts/ui/near.gd")
const Scroll := preload("res://scripts/ui/life_scroll.gd")

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	# 各处人家的图还没进内容时，照老楼搭一张假的
	for t in base.birth.tiers:
		if not base.map.scenes.any(func(s): return s.id == t.home):
			_fake(base.map, str(t.home))
	var before := JSON.stringify(base)

	# 真对门
	for abode in [null, {"qing": "building", "mei": "building"}]:
		var same := Near.fit(base, abode)
		check(Near.next_door(abode), "都在老楼是真对门")
		check(JSON.stringify(same.events) == JSON.stringify(base.events), "真对门：文案不动")
		check(same.map.spots.any(func(s): return s.id == "bed_mei"), "真对门：对门家照样进得去")
		check(same.map.exits.any(func(e): return e.to == "villa") == (abode == null), "真对门：没人认识的小洋楼不画门；没投胎随便逛的哪儿都去得了")
		check(Near.where_line(base, abode) == "河畔里 · 住对门", "卷首照旧")

	# 一个住大杂院，一个住小洋楼
	var abode := {"qing": "yard", "mei": "villa"}
	var fit := Near.fit(base, abode)
	check(JSON.stringify(base) == before, "改的是副本，原样还在")
	check(not Near.next_door(abode), "不住一处")
	check(not JSON.stringify(fit).replace("住对门", "").replace("门对门", "").replace("三楼对门", "").replace("住在对门", "").contains("对门"), "除了约好的「住对门」，文案里一个「对门」都不剩")
	check(fit.version == base.version and fit.events.size() == base.events.size(), "条目一条不少")
	var tos: Array = fit.map.exits.map(func(e): return str(e.to))
	check(tos.has("yard") and tos.has("villa"), "自己家、TA 家的门都在")
	check(not tos.has("tongzi") and not tos.has("compound"), "没人认识的人家不画门")
	var signs := {}
	for e in Near.fit(base, abode, "qing").map.exits:
		signs[str(e.to)] = str(e.label)
	check(signs.yard == "回家" and signs.villa == "去 TA 家", "路牌写谁的家：%s / %s" % [signs.yard, signs.villa])
	var stairs := {}
	for e in Near.fit(base, {"qing": "building", "mei": "villa"}, "qing").map.exits:
		stairs[str(e.id)] = str(e.label)
	check(stairs["street.upstairs"] == "回家" and stairs["building.hall_up"] == "上楼顶" and stairs["building.roof_down"] == "下楼道", "只有我住 3 号楼：楼里的楼梯还写去哪儿，不写回家")
	# 搬过家的：今天门对门，卷首写的还是生的那一处
	var moved := {"abode": {"qing": "building", "mei": "building"}, "persons": {"qing": {"flags": ["tier0", "born_yard"]}, "mei": {"flags": []}}}
	check(Near.born_in(moved) == {"qing": "yard", "mei": "building"}, "生的那一处看 born_ 标记")
	var lets := {"abode": {"qing": "building", "mei": "building"}, "persons": {"qing": {"flags": ["home_rent"]}, "mei": {"flags": []}}}
	check(Near.moved_out(lets, 33) == ["qing"] and Near.moved_out(lets, 29).is_empty(), "三十岁起租了房的，老屋写老屋")
	lets.persons.qing.flags.append("p_married")
	lets.persons.mei.flags.append("p_married")
	check(Near.moved_out(lets, 33) == ["qing", "mei"], "成了一家的跟着一起搬")
	var fresh := {"abode": {"qing": "yard", "mei": "villa"}, "persons": {"qing": {"flags": ["p_apart"]}, "mei": {"flags": ["p_apart"]}}}
	check(not Near.known(fresh) and Near.known({}) and Near.known(moved), "隔着半座城的一开头不认识，真对门和老存档都认识")
	Near.meet(fresh)
	check(Near.known(fresh), "碰上了就认识")
	var wed := {"abode": abode, "persons": {"qing": {"flags": ["p_apart", "p_married"]}, "mei": {"flags": ["p_apart", "p_married"]}}}
	check(Near.one_roof(wed, 33) and not Near.one_roof(wed, 29) and not Near.one_roof(fresh, 33), "成了一家、三十岁起才算住一块儿")
	check(Near.moved_out(wed, 33) == ["qing", "mei"] and Near.moved_out(wed, 29).is_empty() and Near.moved_out(fresh, 33).is_empty(), "三十岁起搬出去的有谁")
	signs.clear()
	for e in Near.fit(base, abode, "qing", ["qing", "mei"]).map.exits:
		signs[str(e.to)] = str(e.label)
	check(signs.yard == "回老屋" and signs.villa == "去 TA 家老屋", "搬出去以后，路牌写老屋：%s / %s" % [signs.yard, signs.villa])
	check(Near.born_in({}) == {"qing": "building", "mei": "building"}, "什么都没有的老存档：老楼")
	var owners := {}
	for z in fit.map.zones:
		if z.get("owner") is String:
			owners["%s/%s" % [z.scene, z.owner]] = true
	check(owners.has("yard/qing") and owners.has("villa/mei"), "各住各的")
	check(not owners.has("yard/mei") and not owners.has("villa/qing") and not owners.has("building/qing"), "另一户是别人家")
	var ids := {}
	for s in fit.map.spots:
		ids[str(s.id)] = str(s.scene)
	for r in ["qing", "mei"]:
		var sp: Array = fit.map.spawn[r]
		var stride := float(fit.map.stride)
		var at := ""
		for s in fit.map.scenes:
			if int(s.index) == int(floor(float(sp[1]) / stride)):
				at = str(s.id)
		check(at == abode[r], "%s 醒在自己家（得 %s）" % [r, at])
	for z in fit.map.zones:
		if z.scene == "yard" and z.name == Near.STRANGER:
			check(not fit.map.spots.any(func(s): return s.zone == z.id), "别人家的点位不摆")
	check(Near.where_line(base, abode) == "大杂院 · 小洋楼", "卷首写两处：%s" % Near.where_line(base, abode))

	# 服务器发来的字
	check(Near.say("对门这回也掏不起了", abode) == "TA 这回也掏不起了", "提示里的对门")
	check(Near.say("对门这回也掏不起了", null) == "对门这回也掏不起了", "真对门不换")
	for t in [
		["去对门借一本小人书", "去找 TA 借一本小人书"],
		["端一盘饺子去敲对门", "端一盘饺子去敲 TA 家的门"],
		["对门家的大人接过盘子", "TA 家的大人接过盘子"],
		["对门的说：「他们会回来挖的吧。」", "TA 说：「他们会回来挖的吧。」"],
		["在楼道里听对门的门响", "在楼道里听 TA 家的门响"],
		["先找对门的名字", "先找 TA 的名字"],
		["长大了住对门", "长大了住对门"],
		["备用钥匙只配了一把，挂在对门。", "备用钥匙只配了一把，挂在 TA 家。"],
		["说你「天天跟对门那个混在一块儿」", "说你「天天跟 TA 混在一块儿」"],
		["切一大块端到对门", "切一大块端到 TA 家"],
		["叫对门下楼一块儿看", "叫 TA 出来一块儿看"],
		["去对门蹭一碗", "去 TA 家蹭一碗"],
		["「你对门那位，回来没？」", "「你那个同岁的，回来没？」"],
		["对门妈接过盐", "TA 妈接过盐"],
		["对门屋里不漏雨", "TA 屋里不漏雨"],
	]:
		check(Near.plain(t[0]) == t[1], "「%s」换成「%s」，应该是「%s」" % [t[0], Near.plain(t[0]), t[1]])
	# 住大杂院的没有楼；外头的事（学校的楼道）不动
	var tales := {"events": [{"kind": "solo", "where": null, "text": "你下了楼，楼道里黑。"}, {"kind": "solo", "where": "school", "text": "楼道里贴着榜。"}]}
	check(Near.fit(tales, abode, "qing").events.map(func(e): return e.text) == ["你出了门，院里黑。", "楼道里贴着榜。"], "大杂院：%s" % str(Near.fit(tales, abode, "qing").events))
	check(Near.fit(tales, abode, "mei").events[0].text == "你下了楼，楼道里黑。", "住小洋楼的不换")
	var logs := Near.say_all([{"kind": "home", "turn": 3, "text": "对门家添了电视。"}], abode)
	check(logs[0].text == "TA 家添了电视。" and int(logs[0].turn) == 3, "日志里的对门：%s" % str(logs[0].text))

	# 内容里自己写了 apart 的，整段换
	var own := Near.fit({"endings": {"pair": [{"id": "e", "title": "对门", "text": "旧", "apart": {"title": "半座城", "text": "新"}}]}}, abode)
	check(own.endings.pair[0].title == "半座城" and own.endings.pair[0].text == "新" and not own.endings.pair[0].has("apart"), "apart 整段换")

	# 长卷卷首
	var born: Dictionary = Scroll.build({"abode": abode}, base).born
	check(born.qing.place == "大杂院" and born.mei.name == "富贵", "长卷卷首写各生在什么人家")
	check((Scroll.build({}, base).born as Dictionary).is_empty(), "老存档的长卷还是对门")

	if fails > 0:
		print("失败 %d 条" % fails)
		quit(1)
		return
	print("✓ 各住各的：真对门不动，不住一处的门、床、文案都换过")
	quit(0)


## 照老楼搭一张人家的图：两户、床和饭桌，街上一个进来的门
func _fake(map: Dictionary, id: String) -> void:
	var index: int = map.scenes.size()
	var dy: float = index * float(map.stride)
	var sc: Dictionary = map.scenes.filter(func(s): return s.id == "building")[0].duplicate(true)
	sc.id = id
	sc.index = index
	sc.home = true
	map.scenes.append(sc)
	var move := func(item: Dictionary) -> Dictionary:
		var c: Dictionary = item.duplicate(true)
		c.id = id + "_" + str(item.id)
		c.scene = id
		if c.has("rect"):
			c.rect[1] += dy
		if c.has("at"):
			c.at[1] += dy
		if c.has("zone"):
			c.zone = id + "_" + str(item.zone)
		return c
	for key in ["zones", "spots"]:
		for item in map[key].filter(func(x): return x.scene == "building"):
			map[key].append(move.call(item))
	map.exits.append({"id": "street.to_" + id, "scene": "street", "at": [100, 2760], "to": id, "arrive": [1500, 720 + dy], "label": sc.id, "ride": 0})
