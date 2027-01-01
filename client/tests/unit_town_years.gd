extends "res://tests/unit_town.gd"
## 千禧、现在两套街景：和九十年代那套量一样的东西（路走得通、灯不超八盏、料单装得下、镜头不进墙），再加一条，面数不许比九十年代多出百分之五。
##   godot --headless --path client -s res://tests/unit_town_years.gd


func _initialize() -> void:
	await process_frame
	for id: String in Town.MINE:
		var was := 0
		for era: String in ["old", "mil", "now"]:
			if era != "old":
				_area(id, era)
			var town := Town.new()
			town.area = id
			town.era = era
			root.add_child(town)
			town.build_town("summer")
			if era == "old":
				was = town.tris
			check(town.tris <= was * 1.05, "%s %s 这一套 %d 面，九十年代才 %d" % [id, era, town.tris, was])
			town.free()
	if failed == 0:
		print("✓ 街按年代换：三套都搭得起来，路都走得通，面数没多")
	quit(1 if failed else 0)
