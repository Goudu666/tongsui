extends SceneTree
## 「小洋楼」那一块（docs/TOWN3D.md）：铺上画好的街以后，每个点、每处地点、每样能做事的东西还走得到跟前，
## 翻墙落脚的地方空着，后院那条近路踩得过去，街坊没站进东西里。路宽、灯、四季、镜头归 unit_town.gd。
##   godot --headless --path client -s res://tests/unit_yangfang.gd

const Map := preload("res://scripts/walk/map.gd")
const City := preload("res://scripts/walk/city.gd")
const Street := preload("res://scripts/walk/street.gd")
const Folk := preload("res://scripts/town3d/town_folk.gd")
const ID := "yangfang"
const REACH := 2.2                      ## 能做事的东西，走得到这么近

var failed := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		print("✗ ", what)


func _initialize() -> void:
	await process_frame
	Map.area = ID
	check(ID in Map.LAID and Map.dressed(Vector2(-41.5, -59.3)) and Map.dressed(Vector2(-23.0, -21.0)), "map.gd 的 LAID、DRESSED 里没有这一块")
	var city: Node3D = City.new()
	root.add_child(city)
	city.build()
	var town: Node3D = Street.lay(city)

	var first: Vector2 = Map.P["小码头"]
	var reach := func(p: Vector2, room: float, what: String) -> void:
		var n: Vector2 = city.near(p)
		check(n.is_finite() and n.distance_to(p) <= room and (n.distance_to(first) < 1.0 or not city.route(first, n).is_empty()), "「%s」走不到跟前（最近 %.1f 米）" % [what, n.distance_to(p)])
	for k: String in Map.points():
		reach.call(Map.P[k], 1.0, k)
	for q: Dictionary in Map.plan["地点"]:
		if q["块"] == ID and q["里外"] == "外":
			reach.call(Vector2(q.x, q.y), float(q["圈"]), q["名"])
	for m: Dictionary in Map.MOUTHS:
		if not m.shut:
			reach.call(m.mid + m.out * 1.2, 0.8, "去%s的口子" % m.name)
	var things: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))["town"]["things"]
	var n_things := 0
	for q: Dictionary in (things if things is Array else (things as Dictionary).values()):
		var p := Vector2(q["at"][0], q["at"][1])
		if Map.area_at(p) == ID and Map.BOUNDS.grow(1.5).has_point(p) and float(q.get("h", 0.0)) < 1.0:
			n_things += 1
			reach.call(p, REACH, q["name"])
	check(n_things >= 20, "这一块能做事的东西只认出 %d 样" % n_things)
	for c: Dictionary in Map.CLIMBS:
		for e: Vector3 in [c.a, c.b]:
			var p := Vector2(e.x, e.z)
			if Map.BOUNDS.has_point(p):
				check(not _taken(town, Map.to3(p)), "「%s」落脚的地方摆了东西" % c.id)

	# 后院那条近路：两道矮墙当中踩得过去
	for i in 18:
		var p := Vector2(-48.3, -24.9).lerp(Vector2(-48.2, -33.8), i / 17.0)
		check(not _taken(town, Map.to3(p)), "后院那条近路在 %s 堵着" % p)

	var crowd := Folk.new()
	root.add_child(crowd)
	crowd.settle("winter", ID)
	var who: Array = Folk.who(ID)
	check(who.size() >= 10 and crowd.people.size() == who.size(), "街坊没到齐")
	check(Folk.who("没有这一块").is_empty(), "没写名单的块该空着")
	for w: Array in who:
		var place: Dictionary = w[6]
		if str(w[5]) != "cook" and not place.has("seat"):      # 坐着的、灶台后头的本来就挨着东西
			check(not _taken(town, Map.to3(Vector2(w[3][0], w[3][1]))), "%s（%s）站进东西里了" % [w[0], w[5]])
	crowd.free()
	if failed == 0:
		print("✓ 小洋楼那一块：%d 样东西都走得到，近路翻得过，街坊各就各位" % n_things)
	quit(1 if failed else 0)


func _taken(town: Node3D, p: Vector3) -> bool:
	for s: Array in town.solids:
		var v: Vector3 = Basis(Vector3.UP, s[2]).inverse() * (p - (s[0] as Vector3))
		if absf(v.x) < (s[1] as Vector2).x and absf(v.z) < (s[1] as Vector2).y:
			return true
	return false
