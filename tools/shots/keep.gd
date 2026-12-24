extends SceneTree
## 「留一天」（docs/KEEP.md）的截图：摆相片、挑一张、装信封、是不是同一天、走到最后那一墙。
##   godot --path client --rendering-driver opengl3 --resolution 1920x1080 --script <仓库>/tools/shots/keep.gd -- --out=<目录> [--photos=<放相片的目录>]
## 不联网：喂和服务器一样结构的数据（keep_sample.json 是拿通关机器人过完的一辈子算出来的）。相片按文件名的先后贴，没给就垫那一章的画。

class FakeNet extends "res://scripts/net/lifeline_client.gd":
	func _send(_op: int, _body: Dictionary) -> void:
		pass


var out_dir := "user://shots_keep"
var photo_dir := ""
var main: Node


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--photos="):
			photo_dir = a.trim_prefix("--photos=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("shot ", name)


## 把给的相片存进这一世的相册，一个日子一张
func _fill_album(list: Array) -> void:
	main.keeps.DayAlbum.line = "shots-keep"
	if photo_dir == "":
		return
	var files := Array(DirAccess.get_files_at(photo_dir)).filter(func(f: String) -> bool: return f.get_extension() in ["jpg", "png"])
	files.sort()
	var n := 0
	for k: Dictionary in list:
		for d: Dictionary in k.days:
			if n >= files.size():
				return
			main.keeps.DayAlbum.keep(main.life, Image.load_from_file(photo_dir.path_join(files[n])), int(k.ch), int(d.turn), 3, "%d 岁" % int(d.age))
			n += 1


func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(0.6)
	main = current_scene
	await _wait(0.8)
	main._start_preview()
	main.names = {"qing": "小满", "mei": "阿蘅"}
	await _wait(1.6)
	main.offline_preview = false
	main.guide.process_mode = Node.PROCESS_MODE_DISABLED
	var person := {"alive": true, "flags": [], "needs": {}}
	main.life = {"phase": "life", "life": 1, "turn": 12, "log": [], "persons": {"qing": person, "mei": person}}
	main.my_role = "qing"
	while main.fx.is_busy():
		await _wait(0.2)
	main.net = FakeNet.new()
	main.toast.visible = false
	var ui = main.keeps
	var done: Array = JSON.parse_string(FileAccess.get_file_as_string(str(get_script().resource_path).get_base_dir().path_join("keep_sample.json")))
	ui.on_life({"keep": done})
	_fill_album(done)

	# 1. 第一章过完：摆开、挑、装、不是同一天
	var fresh: Dictionary = done[1].duplicate(true)
	fresh.merge({"mine": null, "same": null, "theirs": null}, true)
	ui.on_life({"keep": [fresh]})
	ui.take_turn(Callable())
	await _wait(1.6)
	await _snap("p1_table")
	ui.page._choose(ui.page.prints[2])
	await _wait(0.7)
	await _snap("p2_pick")
	ui.page._keep()
	await _wait(0.5)
	await _snap("p3_pocket")
	fresh.merge({"mine": fresh.days[2].turn, "same": false}, true)
	ui.on_keep({"list": [fresh]})
	await _wait(2.6)
	await _snap("p4_apart")
	ui.page._done()
	await _wait(0.2)
	# 2. 同一天
	fresh.merge({"mine": null, "same": null, "ta": false}, true)
	ui.reset()
	ui.on_life({"keep": [fresh]})
	ui.take_turn(Callable())
	await _wait(1.0)
	ui.page._choose(ui.page.prints[1])
	ui.page._keep()
	await _wait(1.6)
	await _snap("p5_wait")
	fresh.merge({"mine": fresh.days[1].turn, "same": true, "ta": true}, true)
	ui.on_keep({"list": [fresh]})
	await _wait(1.6)
	await _snap("p6_same")
	ui.page._done()
	await _wait(0.2)

	# 3. 走到最后
	main.life.phase = "ended"
	main.life.keep = done
	main.ending.show_keeps()
	await _wait(1.3)
	await _snap("w1_back")
	await _wait(2.6)
	await _snap("w2_turning")
	await _wait(8.0)
	await _snap("w3_all")
	ui.wall._tap(ui.wall.cols[1].ta)
	await _wait(0.3)
	await _snap("w4_big")
	quit()
