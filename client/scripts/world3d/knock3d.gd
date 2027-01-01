extends SubViewport
## 定暗号那一场的画（duet/knock_stage.gd 贴它）：一块门板立在当中，左边是青，右边是梅，三岁，各在各的那一面。
## 当场搭，穿街上同一身：夏天短袖、冬天棉袄、家里紧巴的旧衣裳。从前是三张烘好的图，永远是默认那身。
## 不一直画：手抬起来、落下去、听见了拢耳朵的时候才画一帧，别的时候就是一张贴图。

const Look := preload("res://scripts/world3d/look3d.gd")
const SIDE := 0.285   ## 人离门板多远
const SHADE := Color(0.44, 0.42, 0.58)
const SUN := Color(0.56, 0.50, 0.36)

var _kids := {}       ## { qing: [站着听的, 手敲上去的], mei: [...] }
var _now := {"qing": "", "mei": ""}


class Kid extends "res://scripts/world3d/figure3d.gd":
	var ear := false     ## 听见了：朝外那只手拢在耳朵后头

	func _target_pose() -> Dictionary:
		var p := super()
		if ear:
			var sg := 1.0 if role == "mei" else -1.0
			_hand(p, sg, _on_head(Vector3(sg * 1.12, -0.22, -0.10)), Vector3(-sg * 0.10, 0.95, 0.25), Vector3(-sg * 0.45, 0.0, 0.90), Vector3(sg, -0.9, 0.25), "palm", "flat")
			_bend(p, 0.10, 0.0, 0.0, 0.3)
			p.smile = 0.55
			p.brow_up = 0.5
		return p


class Door extends "res://scripts/world3d/place3d.gd":
	func put() -> void:
		_base_mats()
		_begin()
		b(-5, 0, -0.03, 0.0, -1.6, 3, Color("#6d6660"))
		b(0, 5, -0.03, 0.0, -1.6, 3, Color("#8a5f43"))
		for i in 7:
			f(0.1 + i * 0.7, 0.115 + i * 0.7, 0.0, 0.002, -1.6, Color("#6b4630"))
		# 左边楼道：半截绿墙，码着蜂窝煤
		b(-5, 0, 0.0, 0.82, -1.7, -1.6, Color("#4f8a78"))
		b(-5, 0, 0.82, 0.85, -1.7, -1.585, Color("#2f5d53"))
		b(-5, 0, 0.85, 3.2, -1.7, -1.6, Color("#cfc7b4"))
		for r in 5:
			for c in 5 - (r % 2):
				var x := -2.35 + c * 0.17 + (0.085 if r % 2 else 0.0)
				ell(Vector3(x, 0.07 + r * 0.115, -1.3), Vector3(0.082, 0.056, 0.082), Color("#2c2a30"), 14, 6)
		b(-1.22, -0.98, 0.0, 0.3, -1.45, -1.2, Color("#7a4a2c"))
		ell(Vector3(-1.1, 0.42, -1.32), Vector3(0.13, 0.13, 0.13), Color("#5d8f4a"), 14, 8)
		# 右边屋里：花墙围子、一盏灯、暖瓶、小板凳
		b(0, 5, 0.0, 0.82, -1.7, -1.6, Color("#c98a7c"))
		b(0, 5, 0.82, 0.85, -1.7, -1.585, Color("#8e4a44"))
		b(0, 5, 0.85, 3.2, -1.7, -1.6, Color("#efdcbc"))
		b(0.95, 2.3, 0.0, 0.56, -1.55, -1.05, Color("#8a4f2c"))
		b(0.9, 2.35, 0.56, 0.6, -1.58, -1.0, Color("#b0703f"))
		thermos(Vector3(1.12, 0.6, -1.3), Color("#c8443c"))
		# 马蹄表
		ell(Vector3(1.5, 0.74, -1.3), Vector3(0.12, 0.12, 0.05), Color("#2f7f70"), 24, 10)
		ell(Vector3(1.5, 0.74, -1.262), Vector3(0.095, 0.095, 0.03), Color("#fbf7ea"), 24, 10)
		b(1.494, 1.506, 0.74, 0.81, -1.235, -1.225, Color("#2b2a33"))
		b(1.5, 1.55, 0.735, 0.747, -1.235, -1.225, Color("#2b2a33"))
		for x in [1.44, 1.56]:
			ell(Vector3(x, 0.875, -1.3), Vector3(0.045, 0.035, 0.04), Color("#d8b25c"), 12, 8)
		picture(0.98, 1.36, 0.4, 0.5, -1.59, Color("#7a4a2c"), [Color("#f3e3c2"), Color("#d9546a"), Color("#2f9a89")])
		# 门板：侧着看就是一道厚厚的边，两面漆的颜色不一样
		b(-0.045, 0.0, 0.0, 2.6, -1.6, 0.42, Color("#2f7f70"))
		b(0.0, 0.045, 0.0, 2.6, -1.6, 0.42, Color("#a83a3c"))
		b(-0.045, 0.045, 0.0, 2.6, 0.42, 0.44, Color("#c79a62"))
		for y in [0.34, 1.02]:
			b(-0.06, 0.06, y, y + 0.05, 0.3, 0.445, Color("#8f6a3e"))
		part("door")


## wear：两个人各穿哪身（stage3d.gd 的 clothes_season），没给就是默认那身
func _init(wear: Dictionary) -> void:
	size = Vector2i(1920, 1080)
	own_world_3d = true
	handle_input_locally = false
	gui_disable_input = true
	msaa_3d = Viewport.MSAA_2X if OS.has_feature("mobile") else Viewport.MSAA_4X
	render_target_update_mode = UPDATE_ONCE
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#16203a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = SHADE
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var cam := Camera3D.new()
	cam.fov = 22.5
	cam.environment = env
	add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 0.95, 3.5), Vector3(0.0, 0.7, 0.0))
	cam.current = true
	var sun := DirectionalLight3D.new()
	sun.light_color = SUN
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 6.0
	add_child(sun)
	sun.look_at_from_position(Vector3(0.9, 3.0, 3.6), Vector3(0, 0.5, 0))
	var d := Door.new()
	add_child(d)
	d.put()
	for r: String in _now:
		_kids[r] = [_kid(r, str(wear.get(r, "")), false), _kid(r, str(wear.get(r, "")), true)]


func _kid(role: String, season: String, knocking: bool) -> Kid:
	var left := role == "qing"
	var f := Kid.new()
	add_child(f)
	f.build(role, "childhood", {"season": season} if season != "" else {})
	f.process_mode = Node.PROCESS_MODE_DISABLED   # set_process 不管用：进场的时候引擎又给打开了
	f.sunlit(Look.sun_skin(SUN, SHADE, Color(SUN.r + SHADE.r, SUN.g + SHADE.g, SUN.b + SHADE.b), 720.0, 0.0))
	f.position = Vector3(-SIDE if left else SIDE, 0, 0)
	f.dir = 1 if left else -1
	if knocking:
		f.loop = "chalk"
	f.phase = 0.2
	f._blink_t = 99.0
	for n in 30 if knocking else 4:  # 站着的只走几步，别等到伸懒腰、挠头那些小动作
		f.animate(0.05)
	f.rotation.y = -f._yaw + deg_to_rad(66.0 if left else -66.0)
	f.animate(0.0001)
	if knocking and f.bag != null:   # 干活的时候书包算搁下了，这儿手就抬一下，包还挎着
		f.loop = ""
		f.bag.place(0.0001, f._face_dir())
	f.visible = not knocking
	return f


## 各在干什么：knock 手敲在门板上、ear 听见了拢着耳朵、"" 站着
func pose(qing: String, mei: String) -> void:
	for it in [["qing", qing], ["mei", mei]]:
		var r: String = it[0]
		var what: String = it[1]
		if _now[r] == what:
			continue
		_now[r] = what
		var idle: Kid = _kids[r][0]
		idle.visible = what != "knock"
		_kids[r][1].visible = what == "knock"
		if what != "knock" and idle.ear != (what == "ear"):
			idle.ear = what == "ear"
			idle._blink_t = 99.0
			for n in 8:      # 手举上去要走一小段，一口气走完，只画停住的那一下
				idle.animate(0.08)
		render_target_update_mode = UPDATE_ONCE
