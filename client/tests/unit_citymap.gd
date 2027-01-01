extends SceneTree
## 走着玩的城那张地图（walk/city_map.gd）：哪一年有哪条线、去过的才点得到、坐车到得了哪儿、牌子不互相压。
##   godot --headless --path client -s res://tests/unit_citymap.gd
const CityMap := preload("res://scripts/walk/city_map.gd")
const Map := preload("res://scripts/walk/map.gd")
var bad := 0


func _no(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("✗ ", what)


func _initialize() -> void:
	await process_frame
	var n := func(y: int) -> int: return CityMap.lines(y).size()
	_no([n.call(1980), n.call(1990), n.call(2004), n.call(2009), n.call(2015)] == [0, 1, 0, 1, 2], "地铁哪年开着不对")
	for s: Dictionary in Map.plan["车站"]:
		_no(Map.AREAS.has(s["块"]), "%s 不在哪一块里" % s["名"])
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
	root.size = Vector2i(1920, 1080)
	root.add_child(page)
	for i in 3:
		await process_frame
	for i in page.plates.size():
		for j in i:
			_no(not (page.plates[i][1] as Rect2).intersects(page.plates[j][1]), "%s 和 %s 的牌子压在一起" % [page.plates[i][0], page.plates[j][0]])
	var went := []
	page.go.connect(func(id: String, _s: Dictionary) -> void: went.append(id))
	for id: String in bare:
		page.tap(id)
	_no(went.is_empty(), "没铺的也出发了")
	print("✓ 城里的地图：车站照年份开，去过的点得到，没铺的到不了" if bad == 0 else "✗ %d 处不对" % bad)
	quit(1 if bad > 0 else 0)
