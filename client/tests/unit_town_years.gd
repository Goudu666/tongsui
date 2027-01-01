extends "res://tests/unit_town.gd"
## 千禧、现在两套街景：和九十年代那套量一样的东西（路走得通、灯不超八盏、料单装得下、镜头不进墙），再加一条，面数不许比九十年代多出百分之五。
##   godot --headless --path client -s res://tests/unit_town_years.gd


func _initialize() -> void:
	await process_frame
	for id: String in Town.MINE:
		var town := Town.new()      # 九十年代那套 unit_town 量过了，这里只要它的面数
		town.area = id
		root.add_child(town)
		town.build_town("summer")
		var was: int = town.tris
		town.free()
		for era: String in ["mil", "now"]:      # 一套只搭一遍：搭两遍，检查的机器慢一点就过两分钟
			var tris := _area(id, era)
			check(tris <= was * 1.05, "%s %s 这一套 %d 面，九十年代才 %d" % [id, era, tris, was])
	if failed == 0:
		print("✓ 街按年代换：三套都搭得起来，路都走得通，面数没多")
	quit(1 if failed else 0)
