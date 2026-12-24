extends SceneTree
## 剧情镜头一张张拍出来看：改 world3d/shots3d.gd、director3d.gd 以后用它。
##   xvfb-run -a godot --path client --audio-driver Dummy --rendering-driver opengl3 --resolution 960x540 -s ../tools/shots/cine.gd -- \
##     --out=/tmp/c --shots=cine.json [--only=a,b]
## cine.json：[{"name":"pk", "scene":"park", "x":900, "gap":85, "minute":1080, "stage":"young", "season":"autumn", "turn":0, "weather":"",
##   "cast":{"qing":{"emote":"warm"}, "mei":{"emote":"hear"}}, "t":2.0, "cuts":[["two"], ["over","mei"], ["close","qing",{"yaw":10}, 1.5]]}]
##   cuts 一项一张图：[镜头, 对着谁, 临时改几个数, 切过来几秒]。cast 里不写 dir 就是两个人脸对脸；gap 写 null 只有一个人
##
## 录短片：加 --film 和引擎自己的 --fixed-fps 24，一帧一张 jpg，照音乐的小节切：
##   {"name":"dig", …同上…, "bar":3.0, "drama":"s7_dig", "part":"after", "lines":[{"t":"…", "v":"mei", "bars":2}], "tail":1}   真的重场戏，字和黑边都在
##   {"name":"pk", …同上…, "bar":3.0, "note":"pinky", "duet":"pinky", "bars":3}                                            大事过后的那一套
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const Director := preload("res://scripts/world3d/director3d.gd")
var out := "/tmp/c"
var path := ""
var only: Array = []
var shot_n := 0
var film := false
const FPS := 24.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		elif a.begins_with("--shots="): path = a.trim_prefix("--shots=")
		elif a.begins_with("--only="): only = a.trim_prefix("--only=").split(",")
		elif a == "--film": film = true
	DirAccess.make_dir_recursive_absolute(out)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	Stage3D.set_mode("on", false)
	Stage3D.Cine.steady = true
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(3)
	var main: Node = current_scene
	main._start_preview()
	var w: Node = main.world
	await _frames(2)
	var st: Node = w.stage3d
	if film:
		main.names = {"qing": "小满", "mei": "阿蘅"}
	else:
		st.layer = 100
		main.hud.visible = false
	var cine: Node = null
	for s: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(path)):
		if not only.is_empty() and not str(s.name) in only:
			continue
		if cine != null:
			cine.stop(true)
			cine.free()
		var sc: Dictionary = w.scenes[str(s.scene)]
		var y := float(sc.floors[int(s.get("floor", sc.floors.size() - 1))])
		var me: Node2D = w.me()
		var other: Node2D = w.actors.mei
		me.position = Vector2(float(s.x), y)
		me.walk_target = me.position
		me.visible = true
		var gap: Variant = s.get("gap", 85)
		other.visible = gap != null
		other.position = Vector2(float(s.x) + (float(gap) if gap != null else 4000.0), y)
		other.net_target = other.position
		other.walk_target = other.position
		w._enter_scene(sc)
		w.set_stage(str(s.get("stage", "young")))
		w.set_season(str(s.get("season", "spring")), int(s.get("turn", 0)))
		var m := float(s.get("minute", 600))
		main._preview_minute = clampf(m, 390.0, 1320.0)
		w._frame_camera(sc)
		w.camera.reset_smoothing()
		st.borrow_air({})
		await _frames(3)
		if film:
			await _film(main, s)
			continue
		st.borrow_air({"minute": m, "night": st.night_at(m), "weather": str(s.get("weather", ""))})
		var parts := {}
		shot_n += 1
		for r: String in ["qing", "mei"]:
			var p: Dictionary = ((s.get("cast", {}) as Dictionary).get(r, {}) as Dictionary).duplicate()
			p.n = shot_n
			if not p.has("dir"):
				p.dir = 1 if r == "qing" else -1
			if p.has("turn"):
				p.turn = deg_to_rad(float(p.turn))
			parts[r] = p
		st.cast = parts
		st.hush = not bool(s.get("folks", false))
		for i in int((float(s.get("t", 1.0)) + 1.4) * 20.0):
			st._sync_actors(0.05)
			for r: String in ["qing", "mei"]:
				st.figures[r].animate(0.05)
		cine = Director.new(st)
		cine.world = w
		w.add_child(cine)
		cine.hold(true)
		for i in (s.cuts as Array).size():
			var c: Array = s.cuts[i]
			cine.cut(str(c[0]), str(c[1]) if c.size() > 1 else "", c[2] if c.size() > 2 else {})
			cine._t = float(c[3]) if c.size() > 3 else 0.0
			cine._solve()
			for k in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%02d_%s.png" % [out, s.name, i, c[0]])
			var f: Dictionary = cine._now
			print("%s %s：偏 %.0f 俯 %.0f 远 %.1f 焦段 %.0f 眼 %s" % [s.name, c[0], f.yaw, f.pitch, f.dist, f.mm, f.eye])
	quit()


func _film(main: Node, s: Dictionary) -> void:
	var w: Node = main.world
	var st: Node = w.stage3d
	var cine: Node = main.cinema.cine
	main.offline_preview = false      # 钟别自己走
	w.set_minute(clampf(float(s.get("minute", 600)), 390.0, 1320.0))
	w.set_process_unhandled_input(false)
	var bar := float(s.get("bar", 3.0))
	var clock := [0.0]
	cine.beat = func() -> Dictionary: return {"bar": bar, "left": bar - fmod(clock[0] + 0.001, bar)}
	for a: Node2D in w.actors.values():
		a.walking = false
	await _frames(12)
	for i in 200:                     # 头一回进来的章节页、过场卡，翻过去
		if not main.fx.is_busy():
			break
		main.fx.dismiss()
		await process_frame
	await _frames(20)
	var swaps: Array = []             # 第几秒换下一句
	var total := 0.0
	if s.has("drama"):
		for l: Dictionary in s.lines:
			total += float(l.get("bars", 1)) * bar
			swaps.append(total)
		total += float(s.get("tail", 0)) * bar
		main.drama.play(str(s.drama), str(s.part), s.lines, ["qing", "mei"], Callable())
	else:
		total = float(s.bars) * bar
		cine.stop(true)               # 换了图会欠一个「头一回到」的大全景，录别的先不要
		main.cinema._owe = ""
		cine._since = 999.0
		if s.has("duet"):
			st.ask_duet(str(s.duet))
			st._duet_wait = 0.0
			for i in int(float(s.get("lead", 1.0)) * 20.0):
				st._sync_actors(0.05)
		for r: String in s.get("feel", {}):
			w.actors[r].feel(str(s.feel[r]))
		cine.note(str(s.note))
	for i in int(round(total * FPS)):
		clock[0] = i / FPS
		if not swaps.is_empty() and clock[0] >= swaps[0] - 0.001:
			swaps.pop_front()
			main.drama._t = 99.0
			main.drama.tap()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s_%04d.jpg" % [out, s.name, i], 0.93)
	cine.stop(true)
	main.drama.stop()
	main._close_modal()
	main.offline_preview = true
	print("%s：%.1f 秒" % [s.name, total])
