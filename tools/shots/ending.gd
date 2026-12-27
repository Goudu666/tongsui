extends SceneTree
## 结局页（「一生」那一页）的截图：读一份结局时的 life，翻到那一页，拍一屏、拍拉到底的一屏；
## 再假装联着能「再来一世」的服务器拍一遍（多出来的街坊记住了、头一回走到、差一点、两个圆）。
##   godot --path client --rendering-driver opengl3 --resolution 1920x1080 --script res://../tools/shots/ending.gd -- --out=DIR [--life=样张.json] [--tag=前缀]
## --life 默认 tools/shots/life_sample.json（老样张，没有属性和钱）；新样张用 tools/shots/ending_dump.mjs 出。
## 只调 main.ending.show_ending_page()，main 分支和新分支都能跑，拿来做前后对比。

var main: Node
var out := "user://shots"
var life_path := ""
var tag := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--life="):
			life_path = a.trim_prefix("--life=")
		elif a.begins_with("--tag="):
			tag = a.trim_prefix("--tag=")
		elif a.begins_with("--notch=") and float(a.trim_prefix("--notch=")) > 0.0:
			var n := float(a.trim_prefix("--notch="))
			load("res://scripts/ui/kit.gd").safe_override = Vector2(n, n)
	if life_path == "":
		life_path = ProjectSettings.globalize_path("res://").path_join("../tools/shots/life_sample.json")
	DirAccess.make_dir_recursive_absolute(out)
	_run()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _snap(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("%s/%s%s.png" % [out, tag, name])
	print("shot ", tag, name, " ", img.get_size())


func _scroll_to(px: int) -> void:
	if main.body == null:
		return
	var sc := main.body.get_parent().get_parent() as ScrollContainer
	if sc != null:
		sc.scroll_vertical = px


func _run() -> void:
	var sample: Variant = JSON.parse_string(FileAccess.get_file_as_string(life_path))
	if not sample is Dictionary:
		printerr("读不到样张 ", life_path)
		quit(1)
		return
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(0.6)
	main = current_scene
	await _wait(1.0)
	var names := {}
	for r in ["qing", "mei"]:
		var ps: Variant = sample.get("persons")
		var person: Variant = ps.get(r) if ps is Dictionary else null
		names[r] = str(person.get("name", r)) if person is Dictionary else str(r)
	main.names = names
	main._set_role("qing")
	main.life = sample.duplicate(true)
	main.ending.show_ending_page()
	await _wait(1.6)
	await _snap("ending_top")
	# 那张纸的下半截（共同回忆一串、街坊的话）
	var paper: Control = main.body.get_node_or_null("LifeSummary") if main.body != null else null
	if paper != null:
		_scroll_to(int(paper.size.y) - 760)
		await _wait(0.5)
		await _snap("ending_foot")
		# 存成一张图（整张，2 倍）
		var err: Error = await paper.save_png("%s/%spaper.png" % [out, tag])
		print("paper ", tag, " ", error_string(err))
	var bye: Control = main.body.get_node_or_null("FolkFarewell") if main.body != null else null
	if bye != null:
		_scroll_to(int(bye.position.y) - 60)
		await _wait(0.5)
		await _snap("ending_folk")
	_scroll_to(100000)
	await _wait(0.5)
	await _snap("ending_bottom")

	# 联着懂传承的服务器：再来一世（TA 先点了头）
	if main.get("legacy") != null:
		var fake: Node = load((get_script() as Script).resource_path.get_base_dir().path_join("fake_net.gd")).new()
		main.add_child(fake)
		fake.server_protocol = 3
		main.net = fake
		main.life = sample.duplicate(true)
		if not main.life.has("life"):
			main.life["life"] = 1
		if not main.life.get("left") is Dictionary:
			main.life["left"] = {"qing": "h_whistle", "mei": "h_erhu"}
		main.life["again"] = {"qing": false, "mei": true}
		main.legacy.on_protocols({"qing": 3, "mei": 3})
		main.ending.show_ending_page()
		await _wait(1.6)
		await _snap("legacy_top")
		_scroll_to(100000)
		await _wait(0.5)
		await _snap("legacy_bottom")
		main.net = null
		fake.queue_free()
	quit()
