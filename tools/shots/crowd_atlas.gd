extends SceneTree
## 远处站着的人（place3d.bystander）用的一张图：把九个街坊的模型各摆几个姿势拍下来，抠掉背景，8×4 格，一格 256×512。
##   xvfb-run -a godot --path client --rendering-driver opengl3 -s res://../tools/shots/crowd_atlas.gd -- --humans
## 街坊的模型、衣服改了就重拍一遍；只补后头几格：再加 --from=24（前头的留着旧图）。写到 client/art3d/crowd/crowd.png（--season=summer、winter 是夏天冬天的，写到 crowd_summer.png、crowd_winter.png，三张都要拍），每格里人的脚在底边往上 8 像素，头顶到格子高的 KIDS / 1 倍。
const Figure := preload("res://scripts/world3d/figure3d.gd")
const CELL := Vector2i(256, 512)
const COLS := 8
## [模型, 岁数, 动作, 转多少度]。次序和 place3d.gd 的 CROWD 对着
const WHO := [
	["folk_man", "middle", "", 14], ["folk_man", "middle", "read", 25], ["folk_worker", "middle", "", -16], ["folk_worker", "middle", "gaze", 32],
	["folk_uncle", "old", "", 20], ["folk_grandpa", "old", "", -18], ["folk_grandpa", "old", "gaze", 40], ["folk_granny", "old", "", 16],
	["folk_woman", "young", "", -14], ["folk_woman", "young", "talk", 34], ["folk_aunt", "middle", "", 12], ["folk_aunt", "middle", "talk", -34],
	["folk_boy", "childhood", "", 15], ["folk_boy", "childhood", "gaze", -30], ["folk_girl", "childhood", "", -15], ["folk_girl", "childhood", "gaze", 28],
	["folk_man", "middle", "", 160], ["folk_worker", "middle", "", 200], ["folk_grandpa", "old", "", 168], ["folk_granny", "old", "", 196],
	["folk_woman", "young", "", 158], ["folk_aunt", "middle", "", 202], ["folk_boy", "childhood", "", 170], ["folk_girl", "childhood", "", 192],
	# 坐着的：凳子高 SEAT，桌子不画，手搭在桌面那么高的地方；末一个数是镜头往右挪身高的几成（侧着坐，腿伸在一边）
	["folk_man", "middle", "read", 8, 0.76], ["folk_aunt", "middle", "eat", -10, 0.76], ["folk_grandpa", "old", "eat", 12, 0.76], ["folk_woman", "young", "read", -8, 0.76],
	["folk_man", "middle", "sit", 82, 0.0, 0.11], ["folk_granny", "old", "sit", 78, 0.0, 0.11], ["folk_worker", "middle", "sit", 176, 0.9], ["folk_boy", "childhood", "sit", 186, 0.9],
]
const SEAT := 0.46


func _initialize() -> void:
	_run()


func _run() -> void:
	var vp := SubViewport.new()
	vp.size = CELL * 2
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	# 贴到场景里还要再乘一遍那边的光，这里只留衣褶的深浅：影色亮、主光白
	var shade := Color(0.66, 0.64, 0.70)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = shade
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, -38, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	sun.light_color = Color(1.0 - shade.r, 1.0 - shade.g, 1.0 - shade.b)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	cam.make_current()
	var rows := int(ceil(WHO.size() / float(COLS)))
	var sheet := Image.create(CELL.x * COLS, CELL.y * rows, false, Image.FORMAT_RGBA8)
	var from := 0
	var season := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--from="):
			from = int(a.trim_prefix("--from="))
		if a.begins_with("--season="):
			season = a.trim_prefix("--season=")
	var path := "res://art3d/crowd/crowd%s.png" % ("_" + season if season != "" else "")
	if from > 0:
		var old := Image.load_from_file(path)
		old.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(old, Rect2i(Vector2i.ZERO, old.get_size()), Vector2i.ZERO)
	for i in range(from, WHO.size()):
		var w: Array = WHO[i].duplicate()
		if w[0] == "folk_uncle" and season != "summer":
			w[0] = "folk_grandpa"  # 背心短裤只在夏天穿，和街坊一样（stage3d.gd 的 _folk_look）
		var f := Figure.new()
		vp.add_child(f)
		var girl: bool = str(w[0]) in ["folk_woman", "folk_girl", "folk_granny", "folk_aunt"]
		f.build("folk", w[1], {"model": w[0], "girl": girl, "season": season})
		f.set_process(false)
		f.dir = 1
		if w[2] != "":
			f.loop = w[2]
		f.phase = 0.13 * i
		if w.size() > 4:
			var k: float = f.height / (1.2 if w[1] == "childhood" else 1.66)
			f.place = {"seat": SEAT * k}
			if float(w[4]) > 0.0:
				f.place["table"] = float(w[4]) * k
		f._blink_t = 99.0
		for n in 24:
			f.animate(0.05)
		f.rotation.y = -f._yaw + deg_to_rad(float(w[3]))
		f.animate(0.0001)
		var tall: float = f.height
		cam.size = tall * 512.0 / 488.0
		cam.position = Vector3(tall * float(w[5]) if w.size() > 5 else 0.0, tall * 0.5 + cam.size * (0.5 - 8.0 / 512.0) - tall * 0.5, 10.0)
		for n in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		im.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
		_bleed(im)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, CELL), Vector2i(i % COLS, i / COLS) * CELL)
		print(i, " ", w[0])
		f.queue_free()
		await process_frame
	sheet.save_png(path)
	print("saved ", path)
	quit()


## 边上一圈透明的像素补上旁边的颜色：缩小、取样的时候不渗黑边
func _bleed(im: Image) -> void:
	for pass_i in 3:
		var src := im.duplicate() as Image
		for y in im.get_height():
			for x in im.get_width():
				if src.get_pixel(x, y).a > 0.02:
					continue
				var sum := Vector3.ZERO
				var n := 0
				for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var p := Vector2i(x, y) + o
					if p.x < 0 or p.y < 0 or p.x >= im.get_width() or p.y >= im.get_height():
						continue
					var c := src.get_pixelv(p)
					if c.a > 0.02 or (pass_i > 0 and c.r + c.g + c.b > 0.0):
						sum += Vector3(c.r, c.g, c.b)
						n += 1
				if n > 0:
					im.set_pixel(x, y, Color(sum.x / n, sum.y / n, sum.z / n, 0.0))
