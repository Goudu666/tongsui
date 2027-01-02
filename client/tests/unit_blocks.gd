extends SceneTree
## 铺好的块（docs/TOWN3D.md），一块一块过：换上画好的街以后，每个点、每处地点、每样能做事的东西还走得到跟前，
## 翻墙落脚的地方空着，街坊没站进东西里。路宽、灯、四季、镜头归 unit_town.gd。
##   godot --headless --path client -s res://tests/unit_blocks.gd

const Map := preload("res://scripts/walk/map.gd")
const City := preload("res://scripts/walk/city.gd")
const Street := preload("res://scripts/walk/street.gd")
const Folk := preload("res://scripts/town3d/town_folk.gd")
const REACH := 2.2                      ## 能做事的东西，走得到这么近
## 哪一块：从哪个点走起、画好的地方里随便两处、一条要踩得过去的近路、一条点地面就该穿过去的窄道
const BLOCKS := {
	"yangfang": {"first": "小码头", "drawn": [Vector2(-41.5, -59.3), Vector2(-23.0, -21.0)], "short": [Vector2(-48.3, -24.9), Vector2(-48.2, -33.8)]},
	"zaoshi": {"first": "菜摊", "drawn": [Vector2(-111.0, 60.0), Vector2(-50.0, 11.4), Vector2(-86.5, 52.0)], "short": [Vector2(-101.2, 41.0), Vector2(-109.1, 60.6)],
		"eras": ["old", "now"]},      # 现在多了个二号线地铁口，路得重走一遍
	"gongyuan": {"first": "公园门口", "drawn": [Vector2(-94.0, -58.0), Vector2(-106.6, -35.0), Vector2(-116.0, -18.5)], "short": [Vector2(-95.0, -26.5), Vector2(-95.0, -19.5)],
		"pass": [Vector2(-86.6, -38.0), Vector2(-86.6, -47.5)]},
}

const ACTS := ["", "brush", "busy", "chalk", "chess", "cook", "eat", "fish", "fix", "gaze", "hop", "kite", "knit", "read", "sing", "sit", "talk", "wash"]      ## motion3d.gd 认得的动作；写个不认得的，人就干站着

var failed := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		print("✗ ", what)


func _initialize() -> void:
	await process_frame
	for id: String in BLOCKS:
		for era: String in BLOCKS[id].get("eras", ["old"]):
			_block(id, BLOCKS[id], era)
	quit(1 if failed else 0)


func _block(id: String, spec: Dictionary, era: String) -> void:
	var before := failed
	Map.area = id
	Map.whole = not (id in Map.LAID)      # 街先铺好、事还没写的块，口子没开，也照样过一遍
	for p: Vector2 in spec["drawn"]:
		check(Map.dressed(p), "map.gd 的 DRESSED 里没有 %s 的 %s" % [id, p])
	var city: Node3D = City.new()
	root.add_child(city)
	city.build()
	var town: Node3D = Street.lay(city, era)

	var first: Vector2 = Map.P[spec["first"]]
	var reach := func(p: Vector2, room: float, what: String) -> void:
		var n: Vector2 = city.near(p)
		check(n.is_finite() and n.distance_to(p) <= room and (n.distance_to(first) < 1.0 or not city.route(first, n).is_empty()), "「%s」走不到跟前（最近 %.1f 米）" % [what, n.distance_to(p)])
	for k: String in Map.points():
		reach.call(Map.P[k], 1.0, k)
	for q: Dictionary in Map.plan["地点"]:
		if q["块"] == id and q["里外"] == "外":
			reach.call(Vector2(q.x, q.y), float(q["圈"]), q["名"])
	for m: Dictionary in Map.MOUTHS:
		if not m.shut:
			reach.call(m.mid + m.out * 1.2, 0.8, "去%s的口子" % m.name)
	if spec.has("pass"):      # 窄道：点地面走，要从这儿穿过去，不许绕大圈
		var run: PackedVector2Array = city.route(city.near(spec["pass"][0]), city.near(spec["pass"][1]))
		var far := 0.0
		for i in run.size() - 1:
			far += run[i].distance_to(run[i + 1])
		check(run.size() > 0 and far < 1.4 * (spec["pass"][0] as Vector2).distance_to(spec["pass"][1]), "%s 的窄道 %s 走不通，绕了 %.0f 米" % [id, spec["pass"], far])
	var things: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))["town"]["things"]
	var n_things := 0
	for q: Dictionary in (things if things is Array else (things as Dictionary).values()):
		var p := Vector2(q["at"][0], q["at"][1])
		if Map.area_at(p) == id and Map.BOUNDS.grow(1.5).has_point(p) and float(q.get("h", 0.0)) < 1.0:
			n_things += 1
			reach.call(p, REACH, q["name"])
	check(n_things >= 15 or not (id in Map.LAID), "%s 能做事的东西只认出 %d 样" % [id, n_things])
	for c: Dictionary in Map.CLIMBS:
		for e: Vector3 in [c.a, c.b]:
			var p := Vector2(e.x, e.z)
			if Map.BOUNDS.has_point(p):
				check(not _taken(town, Map.to3(p)), "「%s」落脚的地方摆了东西" % c.id)
	for i in 18:
		var p: Vector2 = (spec["short"][0] as Vector2).lerp(spec["short"][1], i / 17.0)
		check(not _taken(town, Map.to3(p)), "%s 的近路在 %s 堵着" % [id, p])

	var crowd := Folk.new()
	root.add_child(crowd)
	crowd.settle("winter", id, era)
	var who: Array = Folk.who(id)
	check(who.size() >= 10 and crowd.people.size() == who.size(), "%s 的街坊没到齐" % id)
	check(Folk.who("没有这一块").is_empty(), "没写名单的块该空着")
	for w: Array in who:
		var place: Dictionary = w[6]
		check(str(w[5]) in ACTS or str(w[5]) in Folk.LIVE, "%s 的 %s 没有这个动作" % [w[0], w[5]])
		if str(w[5]) != "cook" and not place.has("seat") and not place.has("up"):      # 坐着的、灶台后头的本来就挨着东西，台上的不在地上
			check(not _taken(town, Map.to3(Vector2(w[3][0], w[3][1]))), "%s（%s %s）站进东西里了" % [w[0], w[5], w[3]])
	crowd.free()
	city.free()
	if era == "old":
		_eras(id)
	if failed == before:
		print("✓ %s%s：%d 样东西都走得到，近路通，街坊各就各位" % [id, "（现在）" if era == "now" else "", n_things])


## 三套街景只换皮：挡人的盒子一个不多、一个不挪。两样除外：地铁口那块地（公园的归 unit_metro.gd，戏台的上头按「现在」又走了一遍）、墙根摆着的零碎（现在收走了，只会更好走）
func _eras(id: String) -> void:
	var was := {}
	for era: String in ["old", "mil", "now"]:
		var town := preload("res://scripts/town3d/town3d.gd").new()
		root.add_child(town)
		town.area = id
		town.era = era
		town.build_town("summer")
		var mine := {}
		for q: Array in town.solids:
			var at_: Vector3 = q[0]
			if id == "gongyuan" and at_.distance_to(town.pt(town.MOUTH_AT)) < 7.5 or id == "zaoshi" and at_.distance_to(town.pt(town.STAGE_MOUTH)) < 4.5:
				continue
			mine["%.2f %.2f %.2f %.2f" % [at_.x, at_.z, q[1].x, q[1].y]] = true
		if era == "old":
			was = mine
		for k: String in was:
			check(mine.has(k) or k.ends_with(" 0.65 0.30"), "%s 的 %s 少了一只挡人的盒子：%s" % [id, era, k])
		for k: String in mine:
			check(was.has(k), "%s 的 %s 多了一只挡人的盒子：%s" % [id, era, k])
		town.free()


func _taken(town: Node3D, p: Vector3) -> bool:
	for s: Array in town.solids:
		var v: Vector3 = Basis(Vector3.UP, s[2]).inverse() * (p - (s[0] as Vector3))
		if absf(v.x) < (s[1] as Vector2).x and absf(v.z) < (s[1] as Vector2).y:
			return true
	return false
