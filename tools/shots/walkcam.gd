extends SceneTree
## 平时那台镜头跟着人走的样子，录成一格一格：走着、跑起来、对门走开又走回来、挨着站定、歇久了退开。
##   xvfb-run -a godot --path client --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 24 -s ../tools/shots/walkcam.gd -- \
##     --out=/tmp/walk --play=play.json [--from=0 --to=240]
## play.json：{"scene":"street", "x":1200, "gap":110, "stage":"young", "season":"autumn", "minute":1080, "secs":12, "run":1.0,
##             "cues":[{"t":1, "who":"qing", "to":1700}, {"t":4, "who":"mei", "to":2300}]}
##   to 走到哪（横坐标），照游戏里的挡走，"run" 当成点在画面边上。
## 几个进程分着录同一条：各给一段 --from / --to（没轮到的格子照样走，不存）。
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const Director := preload("res://scripts/world3d/director3d.gd")
const FPS := 24
var out := "/tmp/walk"
var from := 0
var to := 1 << 30
var play := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		elif a.begins_with("--play="): play = JSON.parse_string(FileAccess.get_file_as_string(a.trim_prefix("--play=")))
		elif a.begins_with("--from="): from = int(a.trim_prefix("--from="))
		elif a.begins_with("--to="): to = int(a.trim_prefix("--to="))
	DirAccess.make_dir_recursive_absolute(out)
	_run()


func _run() -> void:
	Director.on = false
	Director._read = true
	Stage3D.set_mode("on", false)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 3:
		await process_frame
	var main: Node = current_scene
	main._start_preview()
	main.names = {"qing": "小满", "mei": "阿蘅"}
	var w: Node = main.world
	for i in 2:
		await process_frame
	main.hud.visible = false
	for n in ["toast", "action_btn", "slot_btn", "goal_panel", "fill_btn", "menu_box", "guide"]:
		var c = main.get(n)
		if c is CanvasItem:
			c.visible = false
	main.ui.visible = false
	var sc: Dictionary = w.scenes[play.scene]
	var y := float(sc.floors[int(play.get("floor", (sc.floors as Array).size() - 1))])
	var me: Node2D = w.me()
	var ta: Node2D = w.actors.mei
	ta.is_local = true
	ta.visible = true
	for p in [[me, 0.0], [ta, float(play.get("gap", 110))]]:
		p[0].position = Vector2(float(play.x) + p[1], y)
		p[0].walk_target = p[0].position
	w.stage3d.cine._been[play.scene] = true
	w._enter_scene(sc)
	w.set_stage(str(play.get("stage", "young")))
	w.set_season(str(play.get("season", "autumn")), int(play.get("turn", 0)))
	w._frame_camera(sc)
	w.stage3d.layer = 100
	for i in 30:
		main._preview_minute = float(play.minute)
		await process_frame
	w._still = 0.0
	w._still_ta = 0.0
	var cues: Array = play.get("cues", [])
	for i in int(float(play.secs) * FPS):
		var t := float(i) / FPS
		for c: Dictionary in cues:
			if t >= float(c.t) and t - 1.0 / FPS < float(c.t):
				var a: Node2D = w.actors[c.who]
				a.far_k = 2.0 if bool(c.get("run", false)) else 1.0
				a.walk_target = Vector2(float(c.to), y)
				a.far_k = 1.0
		main._preview_minute = float(play.minute)
		RenderingServer.render_loop_enabled = i >= from - 2 and i < to   # 别的进程录的那几段，不用画
		await process_frame
		if i >= from and i < to:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [out, i], 0.92)
		if i % FPS == 0:
			print("%.0f 秒：近 %.2f 倍，隔 %.0f，镜头 %.0f" % [t, w.closeness(), absf(ta.position.x - me.position.x), w.camera.get_screen_center_position().x])
		if i >= to:
			break
	quit()
