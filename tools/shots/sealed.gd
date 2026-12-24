extends SceneTree
## 封着的一行字，从写到拆一步一张（docs/SEALED.md）。身后是哪张图无所谓，用平面图就够：
##   xvfb-run -a -s "-screen 0 2600x1300x24" godot --path client --rendering-driver opengl3 --resolution 1920x1080 \
##     --script res://../tools/shots/sealed.gd -- --out=<目录> [--only=write,seal,note,open,alone,past,ink,scroll] [--notch=96]

var out_dir := "user://shots"
var only: Array = []
var main: Node
var net: Node


func _initialize() -> void:
	load("res://scripts/world3d/stage3d.gd").mode = "off"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			only = Array(a.trim_prefix("--only=").split(","))
		elif a.begins_with("--notch="):
			var n := float(a.trim_prefix("--notch="))
			load("res://scripts/ui/kit.gd").safe_override = Vector2(n, n)
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


func _wants(id: String) -> bool:
	return only.is_empty() or only.has(id)


func _wait(sec: float) -> void:
	await create_timer(sec).timeout
	await process_frame


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("shot ", name)


## 从头来：清掉上一段的纸
func _fresh(life_n := 1) -> void:
	net.cards = []
	net.words = {}
	net.pen = []
	net.answer = true
	main.life = {"turn": 8, "phase": "life", "life": life_n, "sealed": []}
	main.sealed.reset()
	await _wait(0.2)


func _click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		main.sealed._on_stage_input(e)


func _run() -> void:
	var cfg := ConfigFile.new()
	for k in ["walk", "story", "slot", "wait", "together", "gate", "need", "night", "day", "goal"]:
		cfg.set_value("tips", k, true)
	cfg.save("user://guide.cfg")
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(0.4)
	main = current_scene
	main.guide.process_mode = Node.PROCESS_MODE_DISABLED
	main._start_preview()
	main.names = {"qing": "小满", "mei": "阿蘅"}
	main.toast.visible = false
	await _wait(1.0)
	main.offline_preview = false
	net = load((get_script() as Script).resource_path.get_base_dir().path_join("sealed_net.gd")).new()
	main.add_child(net)
	net.sealed_state.connect(main.sealed.on_state)
	main.net = net
	for id in ["write", "note", "open", "alone", "past", "ink", "scroll"]:
		if _wants(id):
			await call("_shot_" + id)
	quit()


func _shot_write() -> void:
	await _fresh()
	net.put("box", "qing", 1, 8, "open", true)
	net.put("box", "mei", 1, 8, "open", true)
	net.push()
	await _wait(1.8)
	await _snap("write_1_blank")
	net.pen = ["mei"]
	net.push()
	main.sealed._take(main.sealed._picks[0])
	await _wait(0.5)
	await _snap("write_2_typed")
	main.sealed._put_off()
	await _wait(0.4)
	await _snap("write_3_tag")
	main.sealed.open()
	main.sealed._edit.text = "长大了也要住隔壁，不许搬走"
	main.sealed._on_typed(main.sealed._edit.text)
	await _wait(0.4)
	main.sealed._seal()
	await _wait(1.05)
	await _snap("write_4_folding")
	await _wait(2.0)
	await _snap("write_5_away")
	await _wait(2.0)
	await _snap("write_6_sealed")


func _shot_note() -> void:
	await _fresh()
	net.put("note", "qing", 1, 14, "open", true)
	net.put("note", "mei", 1, 14, "sealed")
	net.push()
	await _wait(1.4)
	main.sealed._edit.text = "你转笔的样子，我能看一节课"
	main.sealed._on_typed(main.sealed._edit.text)
	await _wait(0.4)
	await _snap("note_1_typed")
	main.sealed._seal()
	await _wait(0.9)
	await _snap("note_2_inking")
	await _wait(1.15)
	await _snap("note_3_inked")
	await _wait(2.4)
	await _snap("note_4_away")
	await _wait(2.0)
	await _snap("note_5_sealed")


func _dug(k: String, n: int, at: int, theirs: String, mine: String) -> void:
	net.words = {k + ".mei": theirs, k + ".qing": mine}
	net.put(k, "qing", n, at, "dug", false, at)
	net.put(k, "mei", n, at, "dug", false, at)
	net.push()


func _shot_open() -> void:
	await _fresh()
	_dug("box", 1, 8, "等我有钱了，给你买一条街的糖葫芦", "长大了也要住隔壁，不许搬走")
	await _wait(1.6)
	await _snap("open_0_tin")
	await _wait(3.2)
	await _snap("open_1_folded")
	_click(Vector2(960, 500))
	await _wait(0.42)
	await _snap("open_2_unfold")
	await _wait(0.45)
	await _snap("open_3_unfold")
	await _wait(1.6)
	await _snap("open_4_typing")
	await _wait(4.2)
	await _snap("open_5_wait")
	await _wait(5.2)
	await _snap("open_6_both")


func _shot_alone() -> void:
	await _fresh()
	net.answer = false
	main.life.persons = {"qing": {"alive": true}, "mei": {"alive": false}}
	_dug("box", 1, 8, "你要是哭了就吃这块糖", "长大了也要住隔壁")
	await _wait(4.4)
	_click(Vector2(960, 500))
	await _wait(6.4)
	await _snap("alone")


func _shot_past() -> void:
	await _fresh(2)
	_dug("box", 1, 8, "下辈子还找你玩", "")
	await _wait(4.4)
	await _snap("past_1")
	_click(Vector2(960, 500))
	await _wait(11.0)
	await _snap("past_2")


func _shot_ink() -> void:
	await _fresh()
	_dug("note", 1, 14, "我把最后一道题空着，是想等你问我", "你转笔的样子，我能看一节课")
	await _wait(4.4)
	_click(Vector2(960, 500))
	await _wait(2.2)
	await _snap("ink_1_flat")
	var s: Control = main.sealed._mine
	var y: float = s.position.y + 276.0
	for i in 26:
		main.sealed._rub(Vector2(s.position.x + 60.0 + i * 16.0, y), Vector2(s.position.x + 76.0 + i * 16.0, y))
		await process_frame
	await _snap("ink_2_half")
	for n in 3:
		for i in 60:
			main.sealed._rub(Vector2(s.position.x + 60.0 + i * 16.0, y), Vector2(s.position.x + 76.0 + i * 16.0, y))
	await _wait(3.0)
	await _snap("ink_3_clear")
	await _wait(6.5)
	await _snap("ink_4_both")


func _shot_scroll() -> void:
	await _fresh()
	var life: Dictionary = JSON.parse_string(FileAccess.get_file_as_string((get_script() as Script).resource_path.get_base_dir().path_join("life_sample.json")))
	for x in [["box", "mei", "等我有钱了，给你买一条街的糖葫芦", 8, 65], ["box", "qing", "长大了也要住隔壁，不许搬走", 8, 65], ["note", "mei", "我把最后一道题空着，是想等你问我", 14, 66], ["note", "qing", "你转笔的样子，我能看一节课", 14, 66]]:
		life.log.append({"kind": "sealed", "turn": 60, "age": x[4], "text": "", "sealed": {"k": x[0], "from": x[1], "text": x[2], "wrote": x[3]}})
	main.life = life
	main.ending._show_scroll(false)
	await _wait(0.6)
	for c in main.screen.get_children():
		if c is ScrollContainer:
			c.scroll_horizontal = 100000
			await _wait(0.6)
			await _snap("scroll_tail")
			var paper: Control = c.get_meta("scroll")
			paper.with_words = false
			await paper.save_png("%s/scroll_saved_folded.png" % out_dir)
