extends SceneTree
## 走着玩的城那张地图（walk/city_map.gd）：哪一年有哪条线、去过的才点得到、坐车到得了哪儿、牌子不互相压。
##   godot --headless --path client -s res://tests/unit_citymap.gd
const CityMap := preload("res://scripts/walk/city_map.gd")
const Map := preload("res://scripts/walk/map.gd")
const Notes := preload("res://scripts/walk/notes.gd")
var bad := 0


func _no(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("✗ ", what)


func _initialize() -> void:
	await process_frame
	var n := func(y: int) -> int: return CityMap.lines(y).size()
	_no([n.call(1970), n.call(1990), n.call(2000), n.call(2009), n.call(2010), n.call(2040)] == [1, 1, 0, 0, 2, 2], "地铁哪年开着不对")
	_no([1966, 1999, 2000, 2009, 2010, 2044].map(Map.look_of) == ["old", "old", "mil", "mil", "now", "now"], "哪年是哪套街景不对")
	for s: Dictionary in Map.plan["车站"]:
		for y: int in [1985, 2005, 2015]:
			_no(s["方式"] != "地铁" or (Map.stop_in(s, Map.look_of(y)) == "open") == CityMap.runs(s, y), "%s %d 年，街上和地图上两样" % [s["名"], y])
		_no(Map.AREAS.has(s["块"]), "%s 不在哪一块里" % s["名"])
	for id: String in Map.AREAS:
		_no(Map.area_at(CityMap.heart(id)) == id, "点「%s」走着去，走到了 %s" % [Map.AREAS[id]["名"], Map.area_at(CityMap.heart(id))])
	Map.area = "hepan"
	var page := CityMap.new()
	page.year = 1995
	page.been = ["hepan"]
	_no(page.state("hepan")[0] == "here", "自己在的那块没认出来")
	_no(page.state("yangfang")[0] == "walk", "没去过的也点得到：%s" % [page.state("yangfang")])
	page.been.append("yangfang")
	_no(page.state("yangfang")[0] == "go", "去过的点不到")
	var bare := Map.AREAS.keys().filter(func(id: String) -> bool: return not (id in Map.LAID))      # 眼下还没铺的，铺一块少一块
	for id: String in bare:
		_no(page.state(id)[0] == "wait", "没铺的「%s」点得到" % id)
	var bus: Array = CityMap.stations("hepan", 1995).filter(func(s: Dictionary) -> bool: return s["方式"] == "公交")
	_no(not bus.is_empty(), "河畔里没有公交站")
	if not bus.is_empty():
		page.at_station = bus[0]
		page.been = ["hepan"]
		_no(page.state("yangfang")[0] == "go", "没去过的坐公交到不了")
		page.at_station = {}
	# 富贵人家的车：没去过的也送，小点上点哪儿停哪儿；抄近路只到隔壁那块
	page.been = ["hepan"]
	page.lift = "car"
	for id: String in Map.LAID:
		if id != "hepan":
			var s: Array = page.state(id)
			_no(s[0] == "go" and s[2]["方式"] == "车" and Map.area_at(Vector2(s[2].x, s[2].y)) == id, "车送不到「%s」：%s" % [Map.AREAS[id]["名"], s])
	page.lift = "lane"
	var near := Map.LAID.filter(func(id: String) -> bool: return page.state(id)[0] == "go")
	_no(not near.is_empty() and near.size() < Map.LAID.size() - 1 and near.all(func(id: String) -> bool: return Map.toward(id).to == id), "抄近路该只到隔壁：%s" % [near])
	page.lift = ""
	root.size = Vector2i(1920, 1080)
	root.add_child(page)
	for i in 3:
		await process_frame
	for i in page.plates.size():
		for j in i:
			_no(not (page.plates[i][1] as Rect2).intersects(page.plates[j][1]), "%s 和 %s 的牌子压在一起" % [page.plates[i][0], page.plates[j][0]])
	var shop: Dictionary = CityMap.doors().filter(func(q: Dictionary) -> bool: return q["块"] == "gongyuan")[0]
	_no(page.door_at(page.px(Vector2(shop.x, shop.y))).is_empty(), "没有车的也点得到小点")
	page.lift = "car"
	_no(page.door_at(page.px(Vector2(shop.x, shop.y))).get("id") == shop.id and page.door_at(Vector2(5, 5)).is_empty(), "点小点，车停错了地方")
	page.lift = ""
	var went := []
	page.go.connect(func(id: String, _s: Dictionary) -> void: went.append(id))
	for id: String in bare:
		page.tap(id)
	_no(went.is_empty(), "没铺的也出发了")
	# 「这儿有事」：字只在它那一块里显，换了一批旧的收走
	var notes := Notes.new()
	root.add_child(notes)
	notes.show_all([{"at": Map.HOME.qing, "text": "早点铺排着队", "lock": false}, {"at": Map.HOME.mei, "text": "够不着", "lock": true}])
	var seen := notes.get_children().map(func(l: Node) -> bool: return l.visible)
	_no(seen == [Map.area_at(Map.HOME.qing) == "hepan", Map.area_at(Map.HOME.mei) == "hepan"] and seen.any(func(v: bool) -> bool: return v), "这儿有事的字飘错了块：%s" % [seen])
	# 同一处有两三件事：一条摞一条，做得了的在最底下
	notes.show_all([{"at": Map.HOME.qing, "text": "这一条写得长，要折成两行才放得下，底下那条得给它留出地方来", "lock": true}, {"at": Map.HOME.qing, "text": "早点铺排着队", "lock": false}, {"at": Map.HOME.qing, "text": "差一样", "lock": true}])
	var pile := notes.get_children().filter(func(l: Node) -> bool: return not l.is_queued_for_deletion())
	_no(pile[0].text == "早点铺排着队" and pile[0].offset.y == 0.0, "做得了的没在最底下")
	for i in 2:
		_no(pile[i + 1].offset.y >= pile[i].offset.y + Notes.high(pile[i]), "两条字压在一起了")
	_no(Notes.high(pile[1]) > Notes.high(pile[0]) * 1.8, "折了行的没多留地方")
	notes.show_all([])
	await process_frame
	_no(notes.get_child_count() == 0, "事没了字还在")
	print("✓ 城里的地图：车站照年份开，去过的点得到，没铺的到不了" if bad == 0 else "✗ %d 处不对" % bad)
	quit(1 if bad > 0 else 0)
