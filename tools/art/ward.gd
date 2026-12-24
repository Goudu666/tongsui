extends SceneTree
## 产房那一夜（ui/birth_ward.gd 的底图）：两张铁架小床挨着，一窗月光。用 place3d 那套画法现搭现拍，游戏里只带拍好的图。
##   xvfb-run -a godot --path client --rendering-driver opengl3 --resolution 1920x1080 -s ../tools/art/ward.gd -- --out=/tmp/ward
## 出三张 raw_*.jpg，再过 `python3 tools/art/ward.py <目录> client/art/keyart` 加月光：ward_rest（都躺着）、ward_qing / ward_mei（左边 / 右边那只小拳头举起来了）。界面上左右各半张，照着敲的拍子换。

const LX := -0.82   ## 左边那张床的当中（青）
const RX := 0.82    ## 右边那张（梅）


class Ward extends "res://scripts/world3d/place3d.gd":
	var up := ""   ## 谁的手举着

	func put() -> void:
		_base_mats()
		_begin()
		_room_shell()
		for side in [[LX, "qing", Color("#2f9a89"), Color("#bfe3da")], [RX, "mei", Color("#d9546a"), Color("#f4cfd2")]]:
			_crib(side[0])
			_baby(side[0], side[1], side[2], side[3])
		_night_table()
		part("ward")

	func _room_shell() -> void:
		b(-6, 6, -0.02, 0.0, -2.2, 4, Color("#7d8f97"))
		for i in 13:   # 水磨石地的分格
			f(-6 + i, -5.985 + i, 0.0, 0.002, -2.0, Color("#5f7079"))
		b(-6, 6, 0.0, 1.15, -2.3, -2.2, Color("#6fa394"))        # 半截绿墙
		b(-6, 6, 1.15, 1.19, -2.3, -2.185, Color("#3f6f66"))
		b(-6, -1.25, 1.19, 3.6, -2.3, -2.2, Color("#d9dcd4"))
		b(1.25, 6, 1.19, 3.6, -2.3, -2.2, Color("#d9dcd4"))
		b(-1.25, 1.25, 1.19, 1.42, -2.3, -2.2, Color("#d9dcd4"))
		b(-1.25, 1.25, 2.98, 3.6, -2.3, -2.2, Color("#d9dcd4"))
		# 窗：外头是夜里的城，一个月亮
		b(-6, 6, 0.6, 4.4, -5.2, -5.1, Color("#2a3f66"))
		ell(Vector3(0.52, 2.5, -5.0), Vector3(0.24, 0.24, 0.02), Color("#fff3cf"), 28, 14, "glow")
		for h in [[-2.2, 0.7, 1.72], [-1.45, 0.62, 1.98], [-0.8, 0.5, 1.66], [-0.2, 0.42, 1.86], [0.42, 0.7, 1.6], [1.2, 0.56, 2.02], [1.86, 0.8, 1.76]]:
			b(h[0], h[0] + h[1], 0.6, h[2], -4.9, -4.7, Color("#1c2b4a"))
			for k in 5:
				var wx: float = h[0] + 0.08 + fmod(k * 0.23 + h[2], h[1] - 0.16)
				var wy: float = h[2] - 0.1 - 0.13 * (k % 3)
				if (k + int(h[2] * 50)) % 2 == 0:
					bx("glow", wx, wx + 0.05, wy - 0.06, wy, -4.69, -4.68, Color("#ffcf7a"))
		for x in [-1.25, -0.02, 1.2]:
			b(x, x + 0.05, 1.42, 2.98, -2.26, -2.2, Color("#e9ebe2"))
		for y in [1.42, 2.42, 2.93]:
			b(-1.25, 1.25, y, y + 0.05, -2.26, -2.2, Color("#e9ebe2"))
		b(-1.4, 1.4, 1.36, 1.42, -2.2, -1.98, Color("#e9ebe2"))
		drape(-1.75, -1.08, 1.0, 3.12, -2.05, Color("#cfe0df"), 6)
		drape(1.08, 1.75, 1.0, 3.12, -2.05, Color("#cfe0df"), 6)
		rod([Vector3(-1.95, 3.12, -2.05), Vector3(1.95, 3.12, -2.05)], 0.02, Color("#8b8f8c"))
		# 墙上：钟、「母婴同室」的老牌子换成一张圆脸娃娃的画
		ell(Vector3(-2.5, 2.5, -2.17), Vector3(0.24, 0.24, 0.03), Color("#f4f1e6"), 24, 10)
		b(-2.51, -2.49, 2.5, 2.66, -2.13, -2.12, Color("#2b2a33"))
		b(-2.5, -2.39, 2.49, 2.51, -2.13, -2.12, Color("#2b2a33"))
		picture(2.55, 2.3, 0.62, 0.78, -2.18, Color("#b98d5a"), [Color("#f3e3c2"), Color("#d9546a"), Color("#2f9a89")])
		# 暖气片
		for i in 9:
			b(-0.62 + i * 0.14, -0.53 + i * 0.14, 0.24, 0.92, -2.12, -2.0, Color("#dfe2da"))
		rod([Vector3(-0.8, 0.3, -2.06), Vector3(-6, 0.3, -2.06)], 0.03, Color("#cfd3cb"))

	## 白漆铁架小床：栏杆朝着这边的一面看得见里头
	func _crib(cx: float) -> void:
		var w := Color("#f1f1ea")
		var x0 := cx - 0.7
		var x1 := cx + 0.7
		for z in [0.0, 0.86]:
			for x in [x0, x1]:
				rod([Vector3(x, 0.05, z), Vector3(x, 1.24, z)], 0.026, w, 8)
				ell(Vector3(x, 1.27, z), Vector3(0.042, 0.042, 0.042), Color("#d8b25c"), 10, 6)
				ell(Vector3(x, 0.05, z), Vector3(0.05, 0.05, 0.05), Color("#3b3a42"), 10, 6)
			var top: float = 1.16 if z == 0.0 else 0.84
			rod([Vector3(x0, top, z), Vector3(x1, top, z)], 0.022, w, 8)
			rod([Vector3(x0, 0.56, z), Vector3(x1, 0.56, z)], 0.02, w, 8)
			for i in range(1, 9):
				var x := x0 + 1.4 * i / 9.0
				rod([Vector3(x, 0.56, z), Vector3(x, top, z)], 0.0105, w, 6)
		for x in [x0, x1]:
			rod([Vector3(x, 1.16, 0.0), Vector3(x, 0.84, 0.86)], 0.022, w, 8)
			rod([Vector3(x, 0.56, 0.0), Vector3(x, 0.56, 0.86)], 0.02, w, 8)
			for i in range(1, 5):
				var z := 0.86 * i / 5.0
				rod([Vector3(x, 0.56, z), Vector3(x, 1.16 - 0.32 * i / 5.0, z)], 0.0105, w, 6)
		b(x0 + 0.03, x1 - 0.03, 0.58, 0.68, 0.03, 0.83, Color("#f6f3e8"))

	## 襁褓里的孩子：头冲外，脸朝着当中那条缝
	func _baby(cx: float, who: String, col: Color, pale: Color) -> void:
		var inn := 1.0 if cx < 0.0 else -1.0   # 往当中是哪边
		var skin := Color("#ffd2b4")
		var o := Vector3(cx, 0.0, 0.44)
		# 枕头
		ell(o + Vector3(inn * 0.27, 0.72, -0.02), Vector3(0.27, 0.07, 0.24), Color("#ffffff"), 18, 10)
		# 裹着的身子和叠过来的一道边
		ell(o + Vector3(-inn * 0.2, 0.79, 0.0), Vector3(0.4, 0.16, 0.24), col, 24, 14)
		ell(o + Vector3(inn * 0.04, 0.815, 0.01), Vector3(0.15, 0.165, 0.235), pale, 20, 12)
		for i in 3:   # 棉袄面上的碎花
			for j in 3:
				ell(o + Vector3(-inn * (0.16 + 0.13 * i), 0.9 - 0.012 * i * i - 0.035 * j * j, 0.09 + 0.07 * j), Vector3(0.017, 0.017, 0.017), pale, 6, 4)
		# 头
		var h := o + Vector3(inn * 0.3, 0.87, 0.05)
		ell(h, Vector3(0.165, 0.158, 0.16), skin, 26, 18)
		ell(h + Vector3(-inn * 0.012, 0.03, -0.022), Vector3(0.168, 0.155, 0.158), Color("#33282b"), 26, 18)
		ell(h + Vector3(inn * 0.02, 0.165, 0.03), Vector3(0.03, 0.05, 0.03), Color("#33282b"), 8, 6)   # 一撮毛
		ell(h + Vector3(inn * 0.03, -0.012, 0.022), Vector3(0.158, 0.142, 0.158), skin, 26, 18)
		# 五官在脸上靠镜头、靠当中的那一面
		var f0 := h + Vector3(inn * 0.045, 0.006, 0.026)
		for e in [-1.0, 1.0]:
			var a: float = e * 0.42 + inn * 0.42
			var at := f0 + Vector3(sin(a) * 0.15, 0.012, cos(a) * 0.15)
			var awake := who == up
			if awake:
				ell(at, Vector3(0.022, 0.027, 0.016), Color("#2b2430"), 12, 8)
				ell(at + Vector3(0.006, 0.011, 0.014), Vector3(0.006, 0.007, 0.004), Color.WHITE, 6, 4)
			else:   # 闭着，一道弯
				var pts := []
				for k in 7:
					var t := -1.0 + k / 3.0
					pts.append(at + Vector3(cos(a) * t * 0.024, -0.012 * (1.0 - t * t), -sin(a) * t * 0.024 + 0.006))
				rod(pts, 0.0045, Color("#4a3038"), 6)
			ell(at + Vector3(0, -0.045, -0.004), Vector3(0.026, 0.015, 0.012), Color("#f2a097"), 10, 6)
		var ma: float = inn * 0.42
		ell(f0 + Vector3(sin(ma) * 0.158, -0.026, cos(ma) * 0.158), Vector3(0.011, 0.009, 0.01), Color("#f0b79c"), 8, 6)
		ell(f0 + Vector3(sin(ma) * 0.148, -0.066, cos(ma) * 0.148), Vector3(0.02 if who != up else 0.016, 0.007 if who != up else 0.016, 0.01), Color("#c9625f"), 10, 6)
		# 小拳头：搭在当中这一侧的栏杆上，敲的时候抬起来
		var fist := Vector3(cx + inn * (0.64 if who != up else 0.56), 0.98 if who != up else 1.17, 0.3)
		var elbow := o + Vector3(inn * 0.16, 0.86, -0.12)
		rod([elbow, elbow.lerp(fist, 0.5) + Vector3(0, 0.02, 0), fist], 0.046, pale, 10)
		ell(fist, Vector3(0.056, 0.05, 0.052), skin, 14, 10)
		for k in 3:
			ell(fist + Vector3(inn * 0.03, 0.022 - 0.022 * k, 0.03), Vector3(0.022, 0.014, 0.022), skin.lightened(0.12), 8, 6)

	func _night_table() -> void:
		# 两张床底下的热水瓶、床头卡
		thermos(Vector3(-2.05, 0.0, -0.4), Color("#c8443c"))
		for s in [[LX, Color("#2f9a89")], [RX, Color("#d9546a")]]:
			b(s[0] - 0.17, s[0] + 0.17, 0.6, 0.78, 0.885, 0.895, Color("#fbf7ea"))
			b(s[0] - 0.17, s[0] + 0.17, 0.735, 0.78, 0.895, 0.9, s[1])
			for i in 2:
				b(s[0] - 0.12, s[0] + 0.12 - 0.07 * i, 0.69 - 0.04 * i, 0.7 - 0.04 * i, 0.895, 0.9, Color("#8d8a92"))


func _initialize() -> void:
	var out := "art/keyart"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	_run(out)


func _run(out: String) -> void:
	RenderingServer.set_default_clear_color(Color("#0f1626"))
	root.msaa_3d = Viewport.MSAA_4X
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	RenderingServer.global_shader_parameter_set("g_night", 1.0)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#16203a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#6f86c4")
	env.ambient_light_energy = 0.34
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var moon := SpotLight3D.new()   # 月光从窗户斜着进来，落在两张床当中
	moon.position = Vector3(0.9, 4.6, -4.4)
	moon.light_color = Color("#bcd2ff")
	moon.light_energy = 26.0
	moon.spot_range = 14.0
	moon.spot_angle = 34.0
	moon.shadow_enabled = true
	moon.shadow_blur = 1.6
	root.add_child(moon)
	moon.look_at(Vector3(0.0, 0.7, 0.6))
	moon.visible = false   # 这套着色器的点光只当灯用，不出光柱；光柱在 ward.py 里加
	var soft := DirectionalLight3D.new()  # 镜头这边一点冷光，脸看得清
	soft.light_color = Color("#a8b8e8")
	soft.light_energy = 0.62
	soft.shadow_enabled = true
	soft.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	soft.directional_shadow_max_distance = 14.0
	root.add_child(soft)
	soft.look_at_from_position(Vector3(2.4, 4.2, 3.4), Vector3(0, 0.8, 0))
	var lamp := OmniLight3D.new()   # 走廊那头漏进来的一点黄
	lamp.position = Vector3(-3.6, 2.2, 2.2)
	lamp.light_color = Color("#ffc27a")
	lamp.light_energy = 1.5
	lamp.omni_range = 5.5
	root.add_child(lamp)
	var cam := Camera3D.new()
	cam.fov = 30.0
	root.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 2.2, 4.6), Vector3(0.0, 1.24, 0.0))
	for who in ["rest", "qing", "mei"]:
		var w := Ward.new()
		w.up = who
		root.add_child(w)
		w.put()
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_jpg("%s/raw_%s.jpg" % [out, who], 0.95)
		print("✓ ward_", who)
		w.queue_free()
		await process_frame
	quit()
