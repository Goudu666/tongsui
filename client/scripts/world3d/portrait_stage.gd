extends Control
## 人物册的转台。透明背景上只放一个人、一盏硬边主光。
## 复用地图上的 Figure，包括关节动画、衣物、眨眼和辫子的惯性。转的是整个人，不动灯和镜头。

const Figure := preload("res://scripts/world3d/figure3d.gd")
const Look := preload("res://scripts/world3d/look3d.gd")
const Kit := preload("res://scripts/world3d/kit3d.gd")
const Drama := preload("res://scripts/world3d/drama3d.gd")
const POSES := ["idle", "walk", "wave", "read", "kite", "sing", "shy", "joy", "sad", "eat", "exercise", "still"]
## 演戏时的镜头（drama3d.gd 的每一出）：[第几秒开始, 花多久, 画面里装下身高的几成]。愣住的时候凑近，炸开的时候一下子拉远，往下塌的时候慢慢推上去
const SHOTS := {
	"": [[0.0, 0.0, 0.50], [0.4, 7.0, 0.455]],
	"win": [[0.0, 0.0, 0.50], [0.05, 0.8, 0.43], [0.94, 0.20, 0.56], [2.9, 3.0, 0.46]],
	"yes": [[0.0, 0.0, 0.50], [0.02, 0.35, 0.46], [0.44, 0.18, 0.55], [2.0, 2.5, 0.47]],
	"await": [[0.0, 0.0, 0.50], [0.0, 3.5, 0.43]],
	"farewell": [[0.0, 0.0, 0.56], [1.0, 9.0, 0.48]],
	"relief": [[0.0, 0.0, 0.50], [0.05, 0.9, 0.43], [1.0, 1.6, 0.50], [2.9, 3.0, 0.46]],
	"fail": [[0.0, 0.0, 0.50], [0.05, 0.9, 0.44], [1.0, 1.3, 0.50], [2.6, 4.6, 0.385]],
	"grief": [[0.0, 0.0, 0.54], [0.6, 8.0, 0.43]],
	"bad": [[0.0, 0.0, 0.50], [0.0, 0.12, 0.485], [0.9, 5.0, 0.44]],
}
## 演戏时的光：[第几秒开始变, 变多久, 影子的颜色, 亮处的颜色]。高兴是暖的，塌下去的时候天暗一层、往蓝里走
const DAY := [Color("#8A7FA8"), Color("#FFFAF0")]
const GLOW := {
	"yes": [0.4, 0.4, Color("#A07E98"), Color("#FFF6DC")], "good": [0.3, 0.6, Color("#947E9E"), Color("#FFF8E6")], "farewell": [0.0, 2.0, Color("#A8869A"), Color("#FFEFCF")],
	"win": [0.95, 0.5, Color("#A07E98"), Color("#FFF6DC")], "relief": [1.2, 1.4, Color("#947E9E"), Color("#FFF7E2")], "warm": [0.8, 1.2, Color("#A07E98"), Color("#FFF5DE")], "glad": [0.6, 0.6, Color("#947E9E"), Color("#FFF8E6")],
	"fail": [0.7, 2.2, Color("#6A6C96"), Color("#E0DDE6")], "grief": [0.2, 2.6, Color("#666A94"), Color("#D9D8E4")], "bad": [0.3, 1.4, Color("#767AA4"), Color("#E8E8EE")], "miss": [1.0, 1.6, Color("#747AA6"), Color("#E6E7EF")], "worry": [0.5, 1.4, Color("#7C7DA8"), Color("#EFEDF0")],
}

var _view := SubViewport.new()
var _camera := Camera3D.new()
var _person: Figure
var _pose := ""
var _angle := 0.0
var _close := false
var _span_now := 0.5
var _lit := Color.WHITE
var _side := -1            ## 站在卡片哪一边：-1 左边、1 右边。右边的人照镜子演，两个人都朝着中间
var _env: Environment
var _from := [0.5, DAY[0], DAY[1]]   ## 上一出停在哪：镜头、影子、亮处。换一出时从这儿接着走，不跳
var _sun := DirectionalLight3D.new()
var _gaze := Vector2.ZERO
var _shade: MeshInstance3D
var _props := Node3D.new()
var _book: MeshInstance3D
var _kite: MeshInstance3D
var _reel: MeshInstance3D
var _line: MeshInstance3D
var _lead: MeshInstance3D
var dress := {}  ## 街坊用：哪个模子、什么颜色（stage3d.gd 的 FOLK_LOOK 那几样），画像的时候给
var _woke := 0   ## 哪一帧亮出来的
var _image := TextureRect.new()
var _spill := Vector3.ZERO      ## 框外头左、右、上各多画多少（spread）


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.handle_input_locally = false
	_view.gui_disable_input = true
	_view.msaa_3d = Viewport.MSAA_2X if OS.has_feature("mobile") else Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_view)
	var image := _image
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.texture = _view.get_texture()
	add_child(image)
	image.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_view.add_child(_camera)
	_camera.current = true
	_camera.near = 0.03
	_camera.far = 12.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.TRANSPARENT
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env = env
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_camera.environment = env
	var sun := _sun
	_light(DAY[0], DAY[1])
	sun.rotation_degrees = Vector3(-36, -38, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 12.0
	_view.add_child(sun)
	_shade = Kit.blob_shadow(1.0, 0.63, 0.22)
	_view.add_child(_shade)
	_view.add_child(_props)
	resized.connect(_resize)
	visibility_changed.connect(_refresh)


func _ready() -> void:
	get_viewport().size_changed.connect(_resize)
	set_notify_transform(true)
	_refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_resize()


func _refresh() -> void:
	set_process(is_visible_in_tree() and _person != null)
	if is_visible_in_tree():
		_resize()
		# 「看得见才画」是照上一帧算的：藏着的刚亮出来，头一帧还是上回那张旧像（立冬了还闪一下毛衣）。先叫它画，下一帧再放手
		_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_woke = Engine.get_process_frames()


func _resize() -> void:
	if not is_inside_tree() or not size.x or not size.y:
		return
	# 逻辑尺寸乘画布到屏幕的倍率。高分屏上限两千像素，别让透明底也占满显存。
	var px := (get_viewport().get_final_transform() * get_global_transform_with_canvas()).get_scale().abs()
	px *= minf(1.0, 2048.0 / maxf(size.x * px.x, size.y * px.y))
	px *= size + Vector2(_spill.x + _spill.y, _spill.z)
	px *= minf(1.0, 3072.0 / maxf(px.x, px.y))
	_view.size = Vector2i(px.round()).maxi(2)


## 光的约定见 ink.gdshaderinc：环境光 = 影色，太阳 / PI = 主光色 - 影色。只要一盏灯，轮廓光在着色器里
func _light(shade: Color, lit: Color) -> void:
	_lit = lit
	_env.ambient_light_color = shade
	_sun.light_color = Color(lit.r - shade.r, lit.g - shade.g, lit.b - shade.b)
	_skin_light()


func _skin_light() -> void:
	if _person != null:
		_person.sunlit(Look.sun_skin(_sun.light_color, _env.ambient_light_color, _lit, 720.0, 0.0))


## 现在这一帧，透明底。只给框里头的，框外多画的那圈（spread）不算
func picture() -> Texture2D:
	if _spill == Vector3.ZERO:
		return _view.get_texture()
	var k := Vector2(_view.size) / (size + Vector2(_spill.x + _spill.y, _spill.z))
	var cut := AtlasTexture.new()
	cut.atlas = _view.get_texture()
	cut.region = Rect2(Vector2(_spill.x, _spill.z) * k, size * k)
	return cut


## 框外头也接着画：左、右、上各多画多少（和 size 一个单位）。人还是那么大、还站在那儿，
## 叉着腰的胳膊肘、翘着的辫子、头顶的发髻伸到框外头，不再齐着框边一刀切断
func spread(left: float, right: float, up: float) -> void:
	_spill = Vector3(left, right, up).max(Vector3.ZERO)
	_image.offset_left = -_spill.x
	_image.offset_right = _spill.y
	_image.offset_top = -_spill.z
	_resize()
	if _person != null:
		_frame()


## 站哪一边（show_model 之前说）
func cue(side: int) -> void:
	_side = side


## season 是身上该穿哪个季节的衣服，空的穿平常那身（见 figure3d.gd 的 outfit）
func show_model(role: String, stage: String, pose: String, close: bool, season := "") -> void:
	_close = close
	_from = [_span_now, _env.ambient_light_color, _lit] if _person != null and _acts() else []
	var changed := _person == null or role != _person.role or stage != _person.stage or _person.wearing != Figure.outfit("%s_%s" % [role, stage], season)
	if changed:
		if _person != null:
			_person.free()
		_person = Figure.new()
		_view.add_child(_person)
		_person.build(role, stage, {"season": season}.merged(dress))
		_skin_light()
		_gaze = Vector2.ZERO
		# 这里要先走一步，再按动画的朝向修正转台。关掉 Figure 自己的那次更新。
		_person.set_process(false)
		_shade.scale = Vector3.ONE * _person.height
		_shade.position.x = -_person.height * 0.07
		_props.scale = Vector3.ONE * _person.height
	if changed or pose != _pose:
		_pose = pose if pose in POSES or Drama.has(pose) else "idle"
		_angle = deg_to_rad({"idle": 28, "still": 28, "kite": -9, "wave": 38, "walk": 36}.get(_pose, 15))
		_person.calm = _pose == "still"  # 和平常站着一样，只是脸上不带笑
		_person.posed = _close
		_person.walking = _pose == "walk"
		_person.phase = 0.15
		_person.dir = -1 if _side > 0 and _acts() else 1
		_person.emote = _pose if _pose in ["wave", "shy", "joy", "sad"] or _acts() else ""
		_person.emote_t = 0.0
		_person.loop = _pose if _person.emote == "" and _pose not in ["idle", "walk", "still"] else ""
		_person.loop_t = 2.4 if _pose == "sing" else 0.0
		if changed:
			# 第一次亮相就摆好姿势，避免首帧伸直关节。
			for i in 8:
				_person.animate(0.05)
		elif _pose in ["read", "kite"]:
			_person.animate(0.35)
		_set_props()
	if changed or not _acts():
		_from = []
		_light(DAY[0], DAY[1])
	_orient()
	_meet_camera(0.15)
	_frame()
	_refresh()


## 演的是不是关键时刻的那几出
func _acts() -> bool:
	return Drama.has(_pose)



func rotate_by(radians: float) -> void:
	if _person == null:
		return
	_angle = wrapf(_angle + radians, -PI, PI)
	_orient()


func _orient() -> void:
	# Figure 在街上会自己转向走路或说话的方向。查看器里朝向跟着手指。
	_person.rotation.y = _angle - (_person.j.root as Node3D).rotation.y
	if _props.visible and is_inside_tree():
		_props.rotation.y = _angle
		_hold()


func _frame() -> void:
	var h := _person.height
	var span := h * 1.19
	var center := h * 0.5
	var lift := h * 0.24
	if _close:
		var ratio: float = {"wave": 0.65, "kite": 0.58, "read": 0.56}.get(_pose, 0.343)
		span = maxf(h * ratio, float(_person._spec.hr) * 4.4)
		center = h - span * 0.392
		lift = span * 0.244
	elif _pose == "kite":
		span = h * 1.44
		center = h * 0.61
	if _pose == "wave":
		span += h * 0.09
		center += h * 0.05
	if _pose == "joy":
		center += h * 0.045
		span += h * 0.11
	if _acts():
		span = h * _shot()
		center = h - span * 0.40
		lift = span * 0.16
	# 近景拉长焦距，减小眼距和鼻尖在转身时的透视变形。
	_camera.fov = 15.5 if _close else 21.0
	var dist := span * 0.5 / tan(deg_to_rad(_camera.fov * 0.5))
	var shift := -0.035 * h if _close and _pose in ["wave", "kite"] else 0.0
	var target := Vector3(shift, center, 0)
	var eye := target + Vector3(0, lift, dist)
	_camera.position = eye
	_camera.basis = Basis.looking_at(target - eye)
	if _spill == Vector3.ZERO or size.y <= 0.0:
		_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		return
	# 镜头不动，只把取景的框往外撑：框里头的和没撑的时候一个点不差
	var tall := 2.0 * _camera.near * tan(deg_to_rad(_camera.fov * 0.5)) / size.y
	_camera.projection = Camera3D.PROJECTION_FRUSTUM
	_camera.size = tall * (size.y + _spill.z)
	_camera.frustum_offset = Vector2(_spill.y - _spill.x, _spill.z) * 0.5 * tall


func _process(delta: float) -> void:
	if _view.render_target_update_mode == SubViewport.UPDATE_ALWAYS and Engine.get_process_frames() > _woke + 1:
		_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	var dt := minf(delta, 0.06)
	if _person.walking:
		_person.phase = fmod(_person.phase + dt * (0.84 if _person.stage == "old" else 1.05), 1.0)
	if _pose == "joy" and _person.emote_t > 2.6:
		_person.emote_t = 0.0
	_person.animate(dt)
	_orient()
	_meet_camera(dt)
	if _acts():
		_frame()
		var g: Array = GLOW.get(_pose, [0.0, 0.8, DAY[0], DAY[1]])
		var k := smoothstep(float(g[0]), float(g[0]) + float(g[1]), _person.emote_t)
		var shade := (DAY[0] as Color).lerp(g[2], k)
		var lit := (DAY[1] as Color).lerp(g[3], k)
		if not _from.is_empty():
			var on := smoothstep(0.0, 0.5, _person.emote_t)
			shade = (_from[1] as Color).lerp(shade, on)
			lit = (_from[2] as Color).lerp(lit, on)
		_light(shade, lit)


## 这会儿镜头装下身高的几成
func _shot() -> float:
	var rows: Array = SHOTS.get(_pose, SHOTS[""])
	var v: float = rows[0][2]
	for r: Array in rows:
		var u := clampf((_person.emote_t - float(r[0])) / maxf(float(r[1]), 0.001), 0.0, 1.0)
		v = lerpf(v, r[2], u * u * (3.0 - 2.0 * u))
	if not _from.is_empty():
		v = lerpf(float(_from[0]), v, smoothstep(0.0, 0.35, _person.emote_t))
	_span_now = v
	return maxf(v, float(_person._spec.hr) * 4.4 / _person.height)


## 目光停留在镜头附近。转到侧后方时自然看向前方，读书和追风筝时保留原动作的视线。
func _meet_camera(dt: float) -> void:
	if _pose not in ["idle", "wave", "still"] or _person.face_mat == null:
		return
	var fwd: Vector3 = _person.j.head.global_basis.z.normalized()
	var contact := smoothstep(0.19, 0.84, fwd.z)
	var toward := Vector2(-fwd.x * 1.58, 0.06 - fwd.y * 1.25).limit_length(0.83)
	var focus := _person._look.lerp(toward, contact * 0.92)
	_gaze = _gaze.lerp(focus, 1.0 - exp(-dt * 14.0))
	_person.face_mat.set_shader_parameter("look", _gaze)


# 书和风筝按身高为 1 的比例各做一次；换人时随人一起缩放，动画只动关节和整件道具。
func _set_props() -> void:
	_props.visible = _pose in ["read", "kite"]
	if _pose == "read" and _book == null:
		_book = _make_book()
	if _pose == "kite" and _kite == null:
		_kite = _make_kite()
		_reel = _make_reel()
		_line = _thread()
		_lead = _thread()
	if _book != null:
		_book.visible = _pose == "read"
	if _kite != null:
		for part in [_kite, _reel, _line, _lead]:
			part.visible = _pose == "kite"


func _palm(hand: Node3D) -> Vector3:
	return _props.to_local(hand.to_global(Vector3.DOWN * float(_person._spec.hand) * 0.85))


func _hold() -> void:
	var left := _palm(_person.j.hand_l)
	if _pose == "read":
		_person.props.book.visible = false
		# 以不翻页的那只手为准，书脊朝镜头。
		_book.position = Vector3(0, left.y + 0.015, left.z + 0.043)
		_book.scale.x = left.x / 0.12
		return
	var right := _palm(_person.j.hand_r)
	var t := _person.loop_t
	_reel.position = left
	_reel.rotation.z = -0.5 + 0.18 * sin(t * 1.7)
	# 特写时把线放长，让飘带完整飞出取景框。
	_kite.position = Vector3(-0.285 + 0.035 * sin(t * 1.4), 1.104 + 0.02 * sin(t * 1.8), 0.38)
	if _close:
		_kite.position += Vector3(0.1, 0.47, 0.12)
	_kite.rotation = Vector3(0.16 * cos(t), 0.35 + 0.3 * sin(t * 1.3), 0.34 + 0.16 * sin(t * 2.2))
	_stretch(_line, left, right)
	_stretch(_lead, right, _kite.position)


func _thread() -> MeshInstance3D:
	var line := MeshInstance3D.new()
	line.mesh = Kit.tube([Vector3.ZERO, Vector3.FORWARD], 0.0009, 5)
	line.material_override = Kit.mat(Color("#8b684c"))
	_props.add_child(line)
	return line


func _stretch(line: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	line.transform = Transform3D(Basis.looking_at(d, Vector3.RIGHT).scaled_local(Vector3(1, 1, d.length())), a)


func _finish(st: SurfaceTool, paper := false) -> MeshInstance3D:
	var mat := Kit.mat(Color.WHITE, 0.9)
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	if paper:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.backlight_enabled = true
		mat.backlight = Color("#b88165")
	var part := MeshInstance3D.new()
	part.mesh = st.commit()
	part.material_override = mat
	_props.add_child(part)
	return part


func _make_book() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cloth := Color("#296065")
	var foil := Color("#e6bb6b")
	var paper := Color("#f4e9d0")
	Kit.box_into(st, Vector3(0.014, 0.16, 0.015), Transform3D.IDENTITY, cloth.darkened(0.25))
	for side in [-1.0, 1.0]:
		var xf := Transform3D(Basis(Vector3.UP, side * 0.32), Vector3.ZERO)
		var x: float = side * 0.063
		Kit.box_into(st, Vector3(0.126, 0.16, 0.005), xf.translated_local(Vector3(x, 0, 0)), cloth)
		Kit.box_into(st, Vector3(0.12, 0.154, 0.01), xf.translated_local(Vector3(x, 0, -0.007)), paper)
		for y in [-0.069, 0.069]:
			Kit.box_into(st, Vector3(0.107, 0.002, 0.001), xf.translated_local(Vector3(x, y, 0.003)), foil)
		for i in 11:
			var width := 0.066 if i % 4 == 0 else 0.09
			Kit.box_into(st, Vector3(width, 0.0015, 0.001), xf.translated_local(Vector3(x, 0.052 - i * 0.01, -0.012)), Color("#a79583"))
		# 封面烫金的菱形风筝，和校服的胸章一样。
		if side < 0:
			var badge := xf.translated_local(Vector3(x, 0.013, 0.004)).rotated_local(Vector3.FORWARD, PI * 0.25)
			Kit.box_into(st, Vector3(0.04, 0.04, 0.001), badge, foil)
			Kit.box_into(st, Vector3(0.03, 0.03, 0.001), badge.translated_local(Vector3(0, 0, 0.001)), cloth)
			Kit.box_into(st, Vector3(0.019, 0.019, 0.001), badge.translated_local(Vector3(0, 0, 0.002)), paper)
		Kit.box_into(st, Vector3(0.041, 0.004, 0.001), xf.translated_local(Vector3(x, -0.044, 0.003)), foil)
	Kit.box_into(st, Vector3(0.008, 0.03, 0.001), Transform3D(Basis.IDENTITY, Vector3(0.023, -0.089, -0.015)), Color("#be3f3b"))
	var book := _finish(st)
	book.rotation.x = 0.45
	return book


func _make_reel() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood := Color("#a25532")
	var red := Color("#cf3b30")
	Kit.cyl_into(st, Vector3(0, -0.062, 0), 0.007, 0.007, 0.124, 10, wood)
	Kit.cyl_into(st, Vector3(0, -0.026, 0), 0.024, 0.024, 0.052, 14, Color("#dfc492"))
	for side in [-1, 1]:
		Kit.cyl_into(st, Vector3(0, side * 0.028 - 0.004, 0), 0.034, 0.034, 0.008, 14, red)
		Kit.cyl_into(st, Vector3(0, side * 0.018 - 0.002, 0), 0.025, 0.025, 0.004, 14, wood)
	return _finish(st)


func _make_kite() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var red := Color("#cd3837")
	var mint := Color("#3a8987")
	var paper := Color("#ffecc3")
	var colors := [red, paper, mint, Color("#eda745")]
	var corners := [Vector3(0, 0.076, 0), Vector3(0.083, 0.013, -0.01), Vector3(0, -0.11, 0), Vector3(-0.083, 0.013, -0.01)]
	var center := Vector3(0, 0.013, 0.007)
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var n := (b - center).cross(a - center).normalized()
		for v in [center, a, b]:
			st.set_normal(n)
			st.set_color(colors[i])
			st.set_uv(Vector2.ZERO)
			st.add_vertex(v)
		Kit.tube_into(st, [a, b], 0.0015, 4, -1, Color("#8b4932"))
		Kit.tube_into(st, [center, a], 0.0014, 4, -1, paper)
	for side in [-1, 1]:
		var tail := PackedVector3Array()
		for i in 13:
			var t := i / 12.0
			tail.append(Vector3((side * 0.017 + 0.021 * sin(t * 6.0)) * t, -0.11 - t * 0.126, 0.025 * t))
		Kit.tube_into(st, tail, 0.005, 4, 0.002, red if side > 0 else mint)
	return _finish(st, true)
