extends SceneTree
## 人多的镜头（校门口早上到校、放学接孩子、中学门口、楼道里的街坊、街上的摊子）：拍一张、量一遍 3D 的开销。
##   xvfb-run -a godot --path client --rendering-driver opengl3 --resolution 1920x1080 -s ../tools/shots/crowd3d.gd -- \
##     --shots=../tools/shots/crowd3d.json --out=/tmp/crowd [--only=a,b] [--perf] [--lod=ab|on|off] [--frames=8] [--rounds=10]
## 跟 scene3d.gd 一样摆两个主角、钟点、岁数，多两样：路人摆在固定的地方（"walkers": [{"x":900,"kind":"kid","back":true,"dir":1}]，
## 量的时候钉在原地走，A/B 两遍看见的是同一群人），随机数定死（不随机冒新路人）。
## --lod：on / off 只量街坊远近分档（stage3d.folk_lod）开着 / 关着；ab（默认）两种轮流量：一段 --frames 帧、轮 --rounds 轮、
##   每轮换先后（别的线程抢 CPU，一小段一小段交替着量才比得出来），RATIO 行是每轮 低模/手办 比的中位数。
##   截图在量之前、时间停住拍：<名字>_full.png / <名字>_lod.png 只差在分档上。
## 每张图一个 "scene"；llvmpipe 只看相对值和 draw call。render3d_cpu_ms 是 3D 视口渲染那一段（不含 2D、脚本）。
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const Folks := preload("res://scripts/world/folks.gd")
var out := "/tmp/crowd"
var shots_path := ""
var only: Array = []
var perf := false
var lod := "ab"
var frames := 8
var rounds := 10
var main: Node


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		elif a.begins_with("--shots="): shots_path = a.trim_prefix("--shots=")
		elif a.begins_with("--only="): only = a.trim_prefix("--only=").split(",")
		elif a.begins_with("--lod="): lod = a.trim_prefix("--lod=")
		elif a.begins_with("--frames="): frames = int(a.trim_prefix("--frames="))
		elif a.begins_with("--rounds="): rounds = int(a.trim_prefix("--rounds="))
		elif a == "--perf": perf = true
	DirAccess.make_dir_recursive_absolute(out)
	seed(20261128)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## 街坊远近换低模的总开关（老版本没有这个开关就不管）
func _set_lod(on: bool) -> void:
	var st: Node = main.world.stage3d
	if "folk_lod" in st:
		st.folk_lod = on


func _run() -> void:
	Stage3D.set_mode("on", false)
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(3)
	main = current_scene
	main._start_preview()
	main.names = {"qing": "小满", "mei": "阿蘅"}
	var w: Node = main.world
	for r in ["qing", "mei"]:
		w.actors[r].display_name = main.names[r]
	await _frames(2)
	var shots: Array = JSON.parse_string(FileAccess.get_file_as_string(shots_path))
	for s in shots:
		if not only.is_empty() and not str(s.name) in only:
			continue
		var sc: Dictionary = w.scenes.get(str(s.scene), {})
		var floors: Array = sc.floors
		var y := float(floors[int(s.get("floor", floors.size() - 1))])
		var me: Node2D = w.me()
		var other: Node2D = w.actors.mei
		me.position = Vector2(float(s.x), y)
		me.walk_target = me.position
		other.visible = true
		other.position = Vector2(float(s.x) + float(s.get("gap", 130)), y)
		other.net_target = other.position
		other.walk_target = other.position
		w._enter_scene(sc)
		w.set_stage(str(s.get("stage", "childhood")))
		w.set_season(str(s.get("season", "spring")), int(s.get("turn", 0)))
		main._preview_minute = float(s.get("minute", 600))
		var street: Node = w.street
		main.hud.visible = false
		for n in ["toast", "action_btn", "slot_btn", "goal_panel", "fill_btn", "menu_box"]:
			var c = main.get(n)
			if c is CanvasItem:
				c.visible = false
		await _frames(2)
		# 路人：清掉随机冒的，按 shots 摆好，量的时候每帧钉回原处（腿照样走）
		for wk in street._walkers:
			wk.queue_free()
		street._walkers.clear()
		street._spawn_wait = 1e9
		var pins: Array = []
		var kinds: Array = street._index.get("walkers", [])
		for spec in s.get("walkers", []):
			var row := maxi(0, kinds.find(str(spec.get("kind", "student"))))
			var wk := Folks.Walker.new()
			var back := bool(spec.get("back", false))
			wk.speed = 80.0 * float(spec.get("dir", 1))
			wk.stride = 74.0 if kinds[row] == "kid" else 108.0
			wk.position = Vector2(float(spec.x), float(floors[-1]) + (-6.0 if back else 3.0))
			street.add_child(wk)
			wk.setup(street._walk_tex, row, kinds.size(), float(street._index.scale), Vector2(street._index.foot[0], street._index.foot[1]))
			wk._next_pause = 1e9
			if back:
				wk.scale = Vector2.ONE * 0.9
			street._walkers.append(wk)
			pins.append([wk, wk.position])
		w.camera.reset_smoothing()
		var modes: Array = [true] if lod == "on" else ([false] if lod == "off" else [false, true])
		for i in 10:
			main._preview_minute = float(s.get("minute", 600))
			_pin(pins)
			await process_frame
		# 截图：时间停住（人的姿势、落叶都不动），只换开关，两张只差在街坊的远近分档上
		Engine.time_scale = 0.0
		var tiers := [0, 0, 0]  # 分档开着时：手办 / 低模 / 藏起来
		for on in modes:
			_set_lod(on)
			for i in 3:
				_pin(pins)
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, s.name, "lod" if on else "full"])
			if on:
				for f in w.stage3d.folk_figs.values():
					tiers[2 if not f.visible else (1 if bool(f.get("lite")) else 0)] += 1
				print("TIERS %s full %d / lite %d / hidden %d" % [s.name, tiers[0], tiers[1], tiers[2]])
		Engine.time_scale = 1.0
		if not perf:
			continue
		# 量：两种轮流、一小段一小段地量（--rounds 轮、每段 --frames 帧，每轮换先后），别的线程忽忙忽闲也是两边一起受；
		# 每轮算一个 低模/手办 的比，取中位数
		var rid: RID = w.stage3d.vp.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(rid, true)
		var res := {}
		for rnd in rounds:
			var row := {}
			for on in modes:
				_set_lod(on)
				for i in 2:
					main._preview_minute = float(s.get("minute", 600))
					_pin(pins)
					await process_frame
				var acc := [0.0, 0.0, 0.0, 0.0]  # 帧时间、3D 渲染 CPU、draw call、图元
				var t0 := Time.get_ticks_usec()
				for i in frames:
					main._preview_minute = float(s.get("minute", 600))
					_pin(pins)
					await process_frame
					acc[1] += RenderingServer.viewport_get_measured_render_time_cpu(rid)
					acc[2] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
					acc[3] += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
				acc[0] = (Time.get_ticks_usec() - t0) / 1000.0
				for k in 4:
					acc[k] /= frames
				var key := "lod" if on else "full"
				row[key] = acc
				if not res.has(key):
					res[key] = []
				res[key].append(acc)
			modes.reverse()  # 下一轮反过来先量另一种
			if row.size() == 2:
				if not res.has("ratio"):
					res["ratio"] = []
				res["ratio"].append([row.lod[0] / row.full[0], row.lod[1] / row.full[1]])
		for key in ["full", "lod"]:
			if not res.has(key):
				continue
			var a: Array = res[key]
			var m := [0.0, 0.0, 0.0, 0.0]
			for r in a:
				for k in 4:
					m[k] += float(r[k]) / a.size()
			print("SUMMARY %s %s frame_ms=%.1f render3d_cpu_ms=%.1f draw_calls=%.0f prims=%.0f" % [s.name, key, m[0], m[1], m[2], m[3]])
		if res.has("ratio"):
			var fr: Array = []
			var rr: Array = []
			for r in res.ratio:
				fr.append(r[0])
				rr.append(r[1])
			fr.sort()
			rr.sort()
			print("RATIO %s lod/full median frame=%.3f render3d=%.3f  (folks: full %d / lite %d / hidden %d; per-round frame %s)" % [s.name, fr[fr.size() / 2], rr[rr.size() / 2], tiers[0], tiers[1], tiers[2], str(fr.map(func(x): return snappedf(x, 0.001)))])
	quit()


func _pin(pins: Array) -> void:
	for p in pins:
		if is_instance_valid(p[0]):
			(p[0] as Node2D).position = p[1]
