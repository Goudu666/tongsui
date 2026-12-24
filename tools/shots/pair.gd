extends SceneTree
## 合影（ui/day_snap.gd）：两个人一起碰上的事，结果卡摆出来那一刻照的那张。五个年纪、五处地方各一张，另存一张当时的整屏。
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path client --rendering-driver opengl3 --resolution 1920x1080 --script <仓库>/tools/shots/pair.gd -- --out=<目录> [--only=1,3] [--list=<json，和 SAMPLE 一个样>]

const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const SAMPLE := [
	["childhood", "street", 0.45, 1080, "summer", 2, "res", "戏台底下"],
	["teen", "river", 0.4, 1080, "autumn", 32, "res", "河边"],
	["young", "station", 0.4, 1260, "winter", 50, "miss", "站台"],
	["middle", "market", 0.5, 480, "spring", 62, "res", "菜摊"],
	["old", "park", 0.5, 960, "autumn", 72, "res", "公园"],
]
var out := "/tmp/pair"
var only: Array = []
var shots: Array = SAMPLE
var main: Node


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			only = a.trim_prefix("--only=").split(",")
		elif a.begins_with("--list="):
			shots = JSON.parse_string(FileAccess.get_file_as_string(a.trim_prefix("--list=")))
	DirAccess.make_dir_recursive_absolute(out)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	Stage3D.Cine.steady = true
	Stage3D.set_mode("on", false)  # 出图：软件渲染很慢，别让自动模式退回 2D
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(3)
	main = current_scene
	main._start_preview()
	main.names = {"qing": "小满", "mei": "阿蘅"}
	var w: Node = main.world
	await _frames(2)
	for i in shots.size():
		if not only.is_empty() and not str(i) in only:
			continue
		var s: Array = shots[i]
		var sc: Dictionary = w.scenes[s[1]]
		var x := float(sc.width) * float(s[2])
		for r in ["qing", "mei"]:
			var a: Node2D = w.actors[r]
			a.visible = true
			a.position = Vector2(x + (0.0 if r == "qing" else 130.0), float(sc.floors[-1]))
			a.walk_target = a.position
			a.net_target = a.position
		w._enter_scene(sc)
		w.set_stage(str(s[0]))
		main._stage_shown = str(s[0])
		w.set_season(str(s[4]), int(s[5]))
		main._preview_minute = float(s[3])
		w._frame_camera(sc)
		await _frames(6)
		main.snaps._next_day()
		var box: VBoxContainer = main.cards.open_pair(s[6], null, str(s[8]) if s.size() > 8 else ("yes" if s[6] == "res" else "miss"))
		main._label(box, "两个人一起碰上的那件事。", 44)
		while main.snaps._pair_at >= 0.0:
			await process_frame
		await _frames(2)
		await RenderingServer.frame_post_draw
		main.snaps._vp.get_texture().get_image().save_png("%s/p%02d_%s.png" % [out, i, s[0]])
		root.get_texture().get_image().save_png("%s/s%02d_%s.png" % [out, i, s[0]])
		print("shot %d %s" % [i, s[7]])
		main._close_modal()
		await _frames(2)
	quit()
