extends SceneTree
## 两个人各住各的单测（不需要服务器）：godot --headless --path client -s res://tests/unit_near.gd
## 查 world/near.gd：真对门一个字不改；不住一处的，没人认识的人家不画门、别人家的点位不摆、醒在自己床边、「对门」一个不剩。

const Near := preload("res://scripts/world/near.gd")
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
		check(not same.map.exits.any(func(e): return e.to == "villa"), "真对门：没人认识的小洋楼不画门")
		check(Near.where_line(base, abode) == "河畔里 · 住对门", "卷首照旧")

	# 一个住大杂院，一个住小洋楼
	var abode := {"qing": "yard", "mei": "villa"}
	var fit := Near.fit(base, abode)
	check(JSON.stringify(base) == before, "改的是副本，原样还在")
	check(not Near.next_door(abode), "不住一处")
	check(not JSON.stringify(fit).replace("住对门", "").replace("门对门", "").contains("对门"), "除了约好的「住对门」，文案里一个「对门」都不剩")
	check(fit.version == base.version and fit.events.size() == base.events.size(), "条目一条不少")
	var tos: Array = fit.map.exits.map(func(e): return str(e.to))
	check(tos.has("yard") and tos.has("villa"), "自己家、TA 家的门都在")
	check(not tos.has("tongzi") and not tos.has("compound"), "没人认识的人家不画门")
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
	check(Near.say("对门这回也掏不起了", abode) == "TA这回也掏不起了", "提示里的对门")
	check(Near.say("对门这回也掏不起了", null) == "对门这回也掏不起了", "真对门不换")
	check(Near.plain("长大了也住对门。") == "长大了也住对门。", "约好的「住对门」不换")
	check(Near.plain("去对门借小人书。") == "去找TA借小人书。", "去对门：%s" % Near.plain("去对门借小人书。"))
	var logs := Near.say_all([{"kind": "home", "turn": 3, "text": "对门家添了电视。"}], abode)
	check(logs[0].text == "TA家添了电视。" and int(logs[0].turn) == 3, "日志里的对门：%s" % str(logs[0].text))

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
