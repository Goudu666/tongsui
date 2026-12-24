extends SceneTree
## 「性子」的几张卡（docs/NATURE.md）：说 TA 是个什么样的人、等 TA、翻开。
##   xvfb-run -a -s "-screen 0 2600x1300x24" godot --path client --rendering-driver opengl3 --resolution 1920x1080 \
##     --script res://../tools/shots/nature.gd -- --out=<目录> [--notch=96]

const TRUTH := {"at": 10, "age": 10, "mine": "gentle", "ta": true, "open": {
	"you": {"said": "gentle", "is": "adventure", "off": 15, "got": 11, "proof": [
		{"age": 4, "title": "头一回", "text": "脱了鞋往水里跑"}, {"age": 6, "title": "门岗", "text": "领着从后墙的洞钻"}, {"age": 9, "title": "下雨天", "text": "穿上雨靴去踩水坑"}]},
	"me": {"said": "responsible", "is": "responsible", "off": 10, "got": 7, "proof": [
		{"age": 5, "title": "两张票", "text": "说你们去，我看家"}, {"age": 7, "title": "地头的瓜", "text": "在地头放风"}, {"age": 9, "title": "二十四色", "text": "一毛一毛攒够一半"}]}}}

var out_dir := "user://shots"
var main: Node


func _initialize() -> void:
	load("res://scripts/world3d/stage3d.gd").mode = "off"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--notch="):
			var n := float(a.trim_prefix("--notch="))
			load("res://scripts/ui/kit.gd").safe_override = Vector2(n, n)
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


func _snap(name: String) -> void:
	await create_timer(3.2).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("shot ", name)


func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await create_timer(1.0).timeout
	main = current_scene
	main.guide.process_mode = Node.PROCESS_MODE_DISABLED
	main._start_preview()
	main.names = {"qing": "小满", "mei": "阿蘅"}
	main.net = load("res://../tools/shots/fake_net.gd").new()
	await create_timer(1.0).timeout
	main.natures.ask({"at": 10, "age": 10, "mine": null, "ta": false, "open": null})
	await _snap("n1_ask")
	main.natures._said("gentle")
	await _snap("n2_wait")
	main.natures.open_truth(TRUTH)
	await _snap("n3_truth")
	quit()
