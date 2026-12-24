extends SceneTree
## 把一条走完的人生画成长卷，存成一张 PNG（整张，不只是一屏）。
##   godot --path client --rendering-driver opengl3 --script ../tools/shots/scroll.gd -- --life=<life.json> --out=<长卷.png>
##   --album=<目录>  假装这一世留下了这些相片（<第几个日子>.jpg，按顺序贴），看相片贴在长卷上什么样
##   --words  连拆开的那几行字、外号一起印上（存图的时候那颗钮按下去的样子）
## life.json 是结局时服务器给客户端的那份 life（log / memories / persons / ending）。没有显示器的机器套一层 xvfb-run。

const LifeScroll := preload("res://scripts/ui/life_scroll.gd")


func _initialize() -> void:
	var life_path := ""
	var out := "scroll.png"
	var album := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--life="):
			life_path = a.substr(7)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--album="):
			album = a.substr(8)
	var life: Variant = JSON.parse_string(FileAccess.get_file_as_string(life_path))
	var content: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	if not (life is Dictionary) or not (content is Dictionary):
		printerr("读不到 life 或内容表")
		quit(1)
		return
	var names := {}
	for r in ["qing", "mei"]:
		names[r] = str(life.get("persons", {}).get(r, {}).get("name", r))
	if album != "":
		LifeScroll.DayAlbum.line = "shots"
		var chapters: Array = content.story.chapters
		for f in DirAccess.get_files_at(album):
			var turn := f.get_basename().to_int()
			var t: Dictionary = LifeScroll.LifeTime.at(turn)
			var ch := chapters.filter(func(c: Dictionary) -> bool: return int(c.ages[0]) <= int(t.age)).size()
			LifeScroll.DayAlbum.keep(life, Image.load_from_file(album + "/" + f), ch, turn, 2, "%d 岁" % int(t.age))
	var scroll: Control = LifeScroll.new()
	scroll.setup(life, content, names)
	scroll.with_words = "--words" in OS.get_cmdline_user_args()
	root.add_child(scroll)
	await process_frame
	var err: Error = await scroll.save_png(out)
	print("✓ " if err == OK else "✗ ", out, " ", scroll.custom_minimum_size)
	quit(0 if err == OK else 1)
