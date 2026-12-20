extends SceneTree
## godot --headless --path client -s res://tests/unit_photo_story.gd

const Story := preload("res://scripts/ui/photo_story.gd")
const PAIR := ["周小满", "顾春生"]
var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _initialize() -> void:
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	var building: Dictionary = content.map.scenes.filter(func(s): return s.id == "building")[0]
	var upstairs := Vector2(1740, building.floors[0])
	var home := Vector2(1740, building.floors[1])
	var life := {"turn": 17.0, "cohort": {"id": "c92"}}
	var both := Story.describe(building, life, content, PAIR, false, upstairs)
	check(both.place == "河畔里 · 楼顶" and both.date == "1999 年 · 夏 · 7 岁", "七岁夏天的楼顶，和回放同一年")
	check(both.names == "周小满  ×  顾春生", "只印相框里的人名，保持青梅顺序")
	var one := Story.describe(building, life, content, ["顾春生"], false, upstairs)
	check(one.names == "顾春生" and one.caption != both.caption, "独照换一句")
	var hall := Story.describe(building, life, content, PAIR, false, home)
	check(hall.place == "河畔里 · 三楼" and hall.caption != both.caption, "同一张图，楼下和楼顶的字不同")
	var spot: Dictionary = content.map.spots.filter(func(s): return s.id == "roof_stage")[0]
	var show := Story.describe(building, life, content, PAIR, false, Vector2(spot.at[0], spot.at[1]))
	check(show.place == "楼顶影戏班" and show.caption != both.caption, "走到戏台前，照片上换一行字")
	var teen := Story.describe(building, {"turn": 36}, content, PAIR)
	check(teen.date == "秋 · 12 岁", "老存档没出生年代，上学期按画面写秋天")
	var old := Story.describe(building, {"turn": 71}, content, PAIR)
	check(old.date == "冬 · 65 岁" and old.caption != teen.caption, "到了老年还是这栋楼")
	var visit := Story.describe(building, life, content, ["青", "梅"], true)
	check(visit.names == "河畔里" and visit.date == "随手留影", "逛逛不印临时的名字、岁数")

	# 表里有坏的条目，别把 null、乱的年份或回合数印到纸上。
	var bad := {"eras": {"cohorts": ["", null, {}, {"id": "c92", "born": null}]}}
	var partial := Story.describe({"id": [], "name": "桥\n头"}, life, bad, [null, "  ", " 顾春生 "])
	check(partial.place == "桥头" and partial.names == "顾春生" and partial.date == "夏 · 7 岁", "坏字段和换行")
	for turn in [null, -1, 3.5, "1", [], {}, INF, NAN]:
		var empty := Story.describe({}, {"turn": turn}, {}, [])
		check(empty.date == "随手留影" and empty.caption != "", "坏回合不影响印相片")
	var fallback := Story.describe({}, {}, {}, PAIR)
	for scene in content.map.scenes:
		var postcard := Story.describe(scene, life, content, PAIR)
		check(postcard.caption != fallback.caption, "有专门的题字：" + str(scene.name))
	for rows in [Story.LINES] + Story.SEASONAL.values():
		for lines in rows.values():
			check(lines.size() == 2 and lines[0] != lines[1], "有两种不同的题字")
			for line in lines:
				check(line.length() > 0 and line.length() <= 18, "一行写得下：" + line)
	if fails == 0:
		print("✓ 照相馆题字：独照、合影、楼顶、四季、旧档、逛逛、坏字段、各图字数")
	quit(1 if fails > 0 else 0)
