extends "res://scripts/duet/duo_set.gd"
## 「认座位」背后的考场：中学那张图的一楼教室（middle3d.gd），停了电，只有一支手电。
## 打手电的站在讲台边上冲着镜头，光往底下的课桌上照；找座位的从左手边的门口往里走。
## 坐下了、叫光晃着了，切到讲台那边看脸。

const COLS := [9.0, 10.9, 12.8, 14.45]   ## 四列、三排课桌（和 middle3d 的 _classroom 一样）
const ROWS := [-1.0, -2.05, -3.1]
const TOP := 0.74                        ## 桌面
const DOOR := Vector3(9.95, 0.0, 0.2)
const STAND := Vector3(12.25, 0.0, -4.05)
const POOL := 0.42                       ## 光圈多大（米）
const FLASH := 1.25

var holder := "me"
var beam := Vector2(1.5, -0.6)           ## 光照在哪儿（列、行）
var on := false
var on_face := 0.0                       ## 光晃在对方脸上，还剩多久
var blink := 0.0
var sat := -1                            ## 坐在哪张桌子上了
var scare := 0.0

var _spot: SpotLight3D
var _glow: OmniLight3D                   ## 光打在桌上，反上来的一点
var _hand_light: OmniLight3D             ## 手电边上漏的一点，照着打手电的脸
var _cone: MeshInstance3D
var _torch: Node3D
var _rear: Node3D                        ## 镜头这边的那堵墙：平时看不见，切过去才摆
var _cat: Node3D
var _cat_from := Vector3.ZERO
var _cat_t := -1.0
var _cat_to := -1              ## 认得他们的那回：跳到哪张桌子上蹲着
var _chairs: Array = []                  ## 撞翻的椅子：[节点, 倒了多久, 往哪边倒]
var _at := Vector3(11.6, TOP, -0.4)      ## 光这会儿落在世界里哪一点（跟着 beam 滑过去）
var _face_cut := false
var _path := PackedVector3Array()
var _path_t := -1.0
var _path_secs := 1.0
var _bump := false
var _tripped := false
var _hand_at := Vector3.ZERO             ## 打手电的那只手在世界里哪儿


func _init(p_me := "qing", p_ta := "mei", p_season := "") -> void:
	var c := Vector3(11.65, 2.75, 3.15)
	shot = {
		"set": "res://scripts/world3d/middle3d.gd", "look": "teen", "season": p_season if p_season != "" else "summer", "minute": 1290.0, "night": 1.0,
		"figs": [
			{"name": "me", "role": p_me, "stage": "teen", "season": p_season, "at": STAND, "yaw": 0.0},
			{"name": "ta", "role": p_ta, "stage": "teen", "season": p_season, "at": DOOR, "yaw": PI / 2.0},
		],
		"cam_from": [c, Vector3(11.65, 0.72, -2.5)], "cam_to": [c + Vector3(0.1, 0.0, -0.1), Vector3(11.65, 0.72, -2.5)],
		"fov": 45.0, "period": 24.0, "sun": Vector3(0.4, 0.3, -0.8), "key": Vector3(0.5, -0.6, -0.6), "lift": 0.0,
	}


func _build_set() -> void:
	super._build_set()
	_spot = SpotLight3D.new()
	_spot.light_color = Color("#FFF1C8")
	_spot.spot_range = 9.0
	_spot.spot_attenuation = 0.35
	_spot.spot_angle_attenuation = 0.5
	_spot.light_energy = 3.2
	_spot.shadow_enabled = not Stage3D.phone() and not OS.has_feature("web")
	_spot.shadow_blur = 0.6
	root3d.add_child(_spot)
	_glow = _omni(Color("#FFE3A8"), 2.6)
	_hand_light = _omni(Color("#FFE3A8"), 1.7)
	_torch = Node3D.new()
	root3d.add_child(_torch)
	_torch.add_child(_tube(0.026, 0.026, 0.17, Vector3(0, 0, 0.0), Color("#8E979C")))
	_torch.add_child(_tube(0.026, 0.044, 0.05, Vector3(0, 0, 0.11), Color("#B9C2C6")))
	_torch.add_child(_tube(0.040, 0.040, 0.006, Vector3(0, 0, 0.138), Color("#FFF7DC")))
	_cone = MeshInstance3D.new()
	_cone.mesh = _cone_mesh()
	_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color("#FFE9B0")
	_cone.material_override = m
	root3d.add_child(_cone)
	_cat = _node(func() -> void: set3d.prop("cat_sit", Vector3.ZERO, 0.0))
	_cat.visible = false
	for x: float in [-0.035, 0.035]:  # 两点绿光
		var e := MeshInstance3D.new()
		e.mesh = Kit3.ellipsoid(Vector3(0.014, 0.014, 0.014), 8, 6)
		var em := StandardMaterial3D.new()
		em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		em.albedo_color = Color("#B8FF7A")
		e.material_override = em
		e.position = Vector3(x, 0.33, 0.12)
		_cat.add_child(e)
	for n: String in ["me", "ta"]:
		(who[n] as Person).pose_fn = _pose
	_rear = _node(_rear_wall)
	_rear.visible = false
	place(holder)


## 停了电：整栋楼的灯都是黑的，只剩窗户外头那点月光
func _apply_light() -> void:
	super._apply_light()
	env.ambient_light_color = env.ambient_light_color * 0.85
	sun.light_color = sun.light_color * 0.5
	for l: Array in set3d.lamps:
		(l[0] as Light3D).visible = false
	RenderingServer.global_shader_parameter_set("g_night", 0.0)


func _omni(c: Color, r: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = r
	l.omni_attenuation = 0.8
	root3d.add_child(l)
	return l


## 单独能挪的一件（道具库的件要自己提交一份，不然和整张图焊在一块）
func _node(put: Callable) -> Node3D:
	var n := Node3D.new()
	root3d.add_child(n)
	set3d._begin()
	put.call()
	set3d._commit(n)
	return n


func _tube(r0: float, r1: float, h: float, at: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.bottom_radius = r0
	cm.top_radius = r1
	cm.height = h
	cm.radial_segments = 16
	mi.mesh = cm
	mi.rotation.x = PI / 2.0
	mi.position = at
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	mi.material_override = m
	return mi


## 光柱：从手电口到落点，越远越淡。长 1、口上半径 1（用的时候再拉）
func _cone_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 28
	for ring in 4:
		var u0 := ring / 4.0
		var u1 := (ring + 1) / 4.0
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var q := []
			for k: Array in [[a0, u0], [a1, u0], [a1, u1], [a0, u1]]:
				var r := lerpf(0.06, 1.0, k[1])
				q.append([Vector3(cos(k[0]) * r, sin(k[0]) * r, k[1]), Color(1, 1, 1, 0.16 * pow(1.0 - float(k[1]), 1.4))])
			for v: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(q[v][1])
				st.add_vertex(q[v][0])
	return st.commit()


func _rear_wall() -> void:
	set3d.bx("wall_white", 7.9, 15.4, 0.0, 3.0, 0.75, 0.9)
	set3d.bx("wain", 7.9, 15.4, 0.0, 1.05, 0.72, 0.75)
	for x: float in [9.3, 11.7, 14.1]:   # 窗户：外头是月亮地
		set3d.bx("goods", x - 0.75, x + 0.75, 1.15, 2.5, 0.72, 0.745, Color("#5C6FB0"))
		for b: float in [-0.75, 0.0, 0.75]:
			set3d.bx("goods", x + b - 0.03, x + b + 0.03, 1.12, 2.53, 0.68, 0.72, Color("#E8E2D4"))
		for y: float in [1.12, 2.0, 2.5]:
			set3d.bx("goods", x - 0.78, x + 0.78, y, y + 0.05, 0.68, 0.72, Color("#E8E2D4"))


## 一把椅子（椅子腿落在原点上）
func _chair() -> void:
	set3d.bx("desk", -0.19, 0.19, 0.42, 0.45, -0.17, 0.17)
	set3d.bx("desk", -0.19, 0.19, 0.62, 0.82, 0.15, 0.17)
	for dx: float in [-0.17, 0.15]:
		for dz: float in [-0.15, 0.13]:
			set3d.bx("frame_blue", dx, dx + 0.025, 0.0, 0.42 if dz < 0.0 else 0.82, dz, dz + 0.025)


# ----------------------------------------------------------------------
# 桌子和屏幕
# ----------------------------------------------------------------------

static func desk(i: int) -> Vector3:
	return Vector3(COLS[i % 4], TOP, ROWS[i / 4])


## 列、行（带小数）落在世界里哪儿
static func spot_at(b: Vector2) -> Vector3:
	var c := clampf(b.x, -0.8, 3.8)
	var i := clampi(floori(c), 0, 2)
	return Vector3(lerpf(COLS[i], COLS[i + 1], c - i), TOP if b.y > -0.4 else 0.0, ROWS[0] - 1.05 * b.y)


## 手指头点在屏幕上哪儿，光就落在桌面那么高的哪儿
func beam_from(at: Vector2) -> Vector2:
	var px := at * Vector2(vp.size) / size
	var o := cam.project_ray_origin(px)
	var d := cam.project_ray_normal(px)
	if d.y > -0.02:
		return Vector2(beam.x, 3.0)
	var p := o + d * ((TOP - o.y) / d.y)
	var i := 0 if p.x < COLS[1] else (1 if p.x < COLS[2] else 2)
	return Vector2(clampf(i + (p.x - COLS[i]) / (COLS[i + 1] - COLS[i]), -0.8, 3.8), clampf((ROWS[0] - p.z) / 1.05, -1.2, 3.0))


func walker() -> String:
	return "ta" if holder == "me" else "me"


# ----------------------------------------------------------------------
# 演
# ----------------------------------------------------------------------

## 谁打手电；另一个从门口开始走
func place(p_holder: String) -> void:
	holder = p_holder
	sat = -1
	blink = 1.0
	_path_t = -1.0
	on_face = 0.0
	for c: Array in _chairs:
		(c[0] as Node3D).queue_free()
	_chairs.clear()
	var h: Person = who[holder]
	h.position = STAND
	h.aim = 0.0
	h.rotation.y = 0.0
	h.loop = ""
	h.place = {}
	var w: Person = who[walker()]
	w.position = DOOR
	w.aim = PI / 2.0
	w.rotation.y = w.aim
	w.loop = ""
	w.place = {}


static func beside(i: int) -> Vector3:
	return DOOR if i < 0 else Vector3(COLS[i % 4] - 0.80, 0.0, ROWS[i / 4] + 0.12)


## 往第 i 张桌子走，secs 秒以后到；bump 是半道撞翻一把椅子
func go(i: int, secs: float, bump: bool, from: int) -> void:
	var a := beside(from)
	var b := beside(i)
	var lane: float = ROWS[i / 4] + 0.72   # 椅背和后一排桌子之间的那条缝
	_path = PackedVector3Array([a, Vector3(a.x, 0, lane), Vector3(b.x, 0, lane), b])
	_path_t = 0.0
	_path_secs = maxf(secs, 0.3)
	_bump = bump
	_tripped = false


func put(i: int) -> void:
	_path_t = -1.0
	var w: Person = who[walker()]
	w.position = beside(i)
	w.walking = false
	if i >= 0:
		w.aim = PI * 0.62


## 找着了：坐下，打手电的凑过来照着桌角的号
func sit(i: int) -> void:
	sat = i
	blink = 1.0
	_path_t = -1.0
	on_face = 0.0
	scare = 0.0
	var d := desk(i)
	var w: Person = who[walker()]
	w.walking = false
	w.position = Vector3(d.x - 0.27, 0.0, d.z + 0.40)
	w.aim = PI
	w.rotation.y = PI
	w.place = {"seat": 0.45, "table": 0.73, "edge": 0.2}
	w.loop = "sit"
	var h: Person = who[holder]
	h.position = Vector3(d.x + 0.42, 0.0, d.z + 0.62)
	h.aim = PI + 0.35
	h.rotation.y = h.aim


## 光晃到走的那个人脸上。头两回切过去看脸，往后就在原地晃
func flash(cut_in: bool) -> void:
	on_face = FLASH
	_face_cut = cut_in
	if cut_in:
		blink = 0.5


## 照见猫了。to 是上一世来过的那回：它不跑，跳到那张桌子上去
func cat(i: int, p_to := -1) -> void:
	_cat_to = p_to
	_cat_from = desk(i) + Vector3(0.1, 0.0, 0.0)
	_cat.position = _cat_from
	_cat.rotation.y = 0.2
	_cat.visible = true
	_cat_t = 0.0
	if p_to >= 0:
		if p_to == i:   # 它先到了，不用跳
			cat_at(i)
		return
	scare = 1.6
	shake = 0.8


## 猫已经蹲在那张桌子上了（断线回来、换了手）；-1 是没有
func cat_at(i: int) -> void:
	_cat_t = -1.0
	_cat_to = i
	_cat.visible = i >= 0
	if i >= 0:
		_cat.position = desk(i) + Vector3(0.1, 0.0, 0.0)
		_cat.rotation.y = 0.2


func _process(delta: float) -> void:
	blink = maxf(0.0, blink - delta * 3.0)
	on_face = maxf(0.0, on_face - delta)
	scare = maxf(0.0, scare - delta)
	_walk(delta)
	_cat_run(delta)
	for c: Array in _chairs:
		c[1] += delta
		(c[0] as Node3D).rotation.z = float(c[2]) * PI / 2.0 * minf(1.0, pow(float(c[1]) / 0.28, 2.0))
	_light(delta)
	_faces()
	super._process(delta)


func _walk(delta: float) -> void:
	var w: Person = who[walker()]
	if _path_t < 0.0:
		w.walking = false
		return
	_path_t += delta
	var trip := 1.3 if _bump else 0.0
	var move := maxf(_path_secs - trip, 0.3)
	var tt := _path_t
	if _bump and tt > move * 0.5:
		if not _tripped:
			_tripped = true
			_knock(w)
		tt = maxf(move * 0.5, tt - trip)
	var u := clampf(tt / move, 0.0, 1.0)
	var total := 0.0
	for i in 3:
		total += _path[i].distance_to(_path[i + 1])
	var left := total * u
	for i in 3:
		var l := _path[i].distance_to(_path[i + 1])
		if left <= l or i == 2:
			var dir := _path[i + 1] - _path[i]
			w.position = _path[i].lerp(_path[i + 1], clampf(left / maxf(l, 0.01), 0.0, 1.0))
			if dir.length() > 0.05:
				w.aim = atan2(dir.x, dir.z)
			break
		left -= l
	w.walking = not (_bump and _path_t > move * 0.5 and _path_t < move * 0.5 + trip)
	w.heading = 0.0
	w.speed = total / move / w.scale.x
	w.phase = fmod(w.phase + total / move * delta / (w._stride_len() * w.scale.x), 1.0)
	if u >= 1.0:
		_path_t = -1.0
		w.aim = PI * 0.62


## 黑地里撞翻一把椅子
func _knock(w: Person) -> void:
	var n := _node(_chair)
	var ahead := Vector3(sin(w.aim), 0.0, cos(w.aim))
	n.position = w.position + ahead * 0.42 + Vector3(0.0, 0.0, 0.05)
	n.rotation.y = w.aim - PI / 2.0
	_chairs.append([n, 0.0, -1.0])
	shake = 0.7


func _cat_run(delta: float) -> void:
	if _cat_t < 0.0:
		return
	_cat_t += delta
	if _cat_to >= 0:   # 先瞅他们一眼，再蹿过去，落下来接着蹲
		var to := desk(_cat_to) + Vector3(0.1, 0.0, 0.0)
		var k := clampf((_cat_t - 0.7) / 0.55, 0.0, 1.0)
		_cat.position = _cat_from.lerp(to, k) + Vector3(0, 0.8 * sin(PI * k), 0)
		if k > 0.0 and k < 1.0:
			_cat.rotation.y = atan2(to.x - _cat_from.x, to.z - _cat_from.z)
		if k >= 1.0:
			cat_at(_cat_to)
		return
	var u := clampf((_cat_t - 0.55) / 0.7, 0.0, 1.0)   # 愣半秒，蹿下桌子往门口跑
	_cat.position = _cat_from.lerp(Vector3(7.4, 0.0, 0.6), u) + Vector3(0, sin(PI * minf(1.0, u * 2.0)) * 0.45, 0)
	if u > 0.0:
		_cat.rotation.y = -PI / 2.0
	if u >= 1.0:
		_cat.visible = false
		_cat_t = -1.0


func _light(delta: float) -> void:
	var h: Person = who[holder]
	var w: Person = who[walker()]
	var to := spot_at(beam)
	if sat >= 0:
		to = desk(sat) + Vector3(-0.1, 0.0, -0.05)
	elif on_face > 0.0:
		to = w.position + Vector3(0.0, 1.45 * w.scale.y, 0.0)
	_at = _at.lerp(to, 1.0 - exp(-(22.0 if on_face > 0.0 else 16.0) * delta))
	var shoulder := h.position + Vector3(0.0, 1.30, 0.0)
	var d := (_at - shoulder).normalized()
	var flat := Vector3(d.x, 0.0, d.z).normalized()
	if sat < 0:
		h.aim = atan2(flat.x, flat.z) * 0.75
	var side := Vector3(-flat.z, 0.0, flat.x)
	var grip := shoulder + flat * 0.34 + side * 0.16 + Vector3(0.0, 0.06 + 0.10 * d.y, 0.0)
	_hand_at = grip
	var dir := (_at - grip).normalized()
	_torch.look_at_from_position(grip + dir * 0.03, grip - dir, Vector3.UP)
	var far := grip.distance_to(_at)
	var shine: bool = on or sat >= 0 or on_face > 0.0
	_spot.visible = shine
	_cone.visible = shine and sat < 0
	_glow.visible = shine
	_hand_light.visible = shine
	var r := 0.50 if sat >= 0 else (0.42 if on_face > 0.0 else POOL)
	_spot.look_at_from_position(grip + dir * 0.17, _at, Vector3.UP)
	_spot.spot_angle = rad_to_deg(atan(r * 1.25 / far))
	_cone.transform = Transform3D(Basis.looking_at(-dir, Vector3.UP).scaled_local(Vector3(r, r, far)), grip + dir * 0.17)
	_glow.position = _at + Vector3(0.0, 0.55, 0.0) - dir * 0.2
	_glow.light_energy = 0.8
	_hand_light.position = grip + dir * 0.30 + Vector3(0.0, 0.05, 0.0)
	_hand_light.light_energy = 0.9


func _faces() -> void:
	var h: Person = who[holder]
	var w: Person = who[walker()]
	if sat >= 0:
		h.feel = {"smile": 1.0, "happy": 0.4, "open": 0.2}
		h.head_to = Vector3(0.18, 0.35, 0.05)
		w.feel = {"smile": 1.0, "happy": 0.3}
		w.head_to = Vector3(0.05, -0.30, -0.05)
		return
	if scare > 0.0:
		for f: Person in [h, w]:
			f.feel = {"open": 1.0, "brow_up": 1.0, "wide": 1.0, "smile": 0.0}
			f.head_to = Vector3(-0.15, 0.0, 0.0)
		return
	h.head_to = Vector3(0.12, 0.0, 0.0)
	h.feel = {"smile": 1.0, "happy": 0.8, "open": 0.35} if on_face > 0.0 else {"smile": 0.45}
	w.head_to = Vector3(0.10, 0.0, 0.0)
	w.feel = {"brow_up": 0.4, "smile": 0.1}
	if on_face > 0.0:
		var d: Vector3 = h.position - w.position
		w.aim = atan2(d.x, d.z)
		w.head_to = Vector3(0.05, 0.25, 0.1)
		w.feel = {"happy": 1.0, "brow_knit": 1.0, "open": 0.4, "smile": 0.3}
	elif _bump and _tripped and _path_t >= 0.0 and not w.walking:
		w.feel = {"open": 0.8, "brow_up": 1.0, "wide": 0.8}
		w.head_to = Vector3(0.35, 0.0, 0.0)


## 手：打手电的右手举着手电、左手垂着；叫光晃着了抬手挡眼睛；吓一跳两只手往上缩
func _pose(f: Person, p: Dictionary) -> void:
	var s: Dictionary = f._spec
	var eye: float = s.eye_y if s.has("eye_y") else 1.30
	if f == who[holder]:
		var at: Vector3 = (f.j.root as Node3D).global_transform.affine_inverse() * _hand_at
		f._hand(p, -1.0, at, Vector3(0.7, 0.1, 0.7), Vector3(0.3, -0.7, 0.3), Vector3(-0.8, -0.6, -0.3), "palm", "hold", 1.0)
		if scare <= 0.0:
			f._hand(p, 1.0, Vector3(0.24, 0.70, 0.04), Vector3(0.05, -1.0, 0.1), Vector3(-1, 0, 0.1), Vector3(0.6, 0.1, -1.0), "palm", "relax", 1.0)
			return
	if scare > 0.0:
		for sg: float in ([1.0] if f == who[holder] else [1.0, -1.0]):
			f._hand(p, sg, Vector3(sg * 0.17, eye - 0.22, 0.20), Vector3(0, 1, 0.1), Vector3(0, 0, 1), Vector3(sg, -0.9, -0.1), "palm", "flat", 1.0)
	elif on_face > 0.0 and sat < 0:
		f._hand(p, 1.0, Vector3(0.03, eye + 0.03, 0.27), Vector3(-1, 0.45, 0), Vector3(0, 0.1, 1), Vector3(0.8, -0.8, 0.2), "palm", "flat", 1.0)


func _place_camera(u: float) -> void:
	var close := sat >= 0 or on_face > 0.0 and _face_cut
	_rear.visible = close
	if not close:
		super._place_camera(u)
		return
	var from: Vector3
	var look: Vector3
	if sat >= 0:
		var d := desk(sat)
		from = d + Vector3(-0.45, 0.85, -1.95)
		look = d + Vector3(0.06, 0.60, 0.45)
		cam.fov = 40.0
	else:
		var w: Person = who[walker()]
		var f := Vector3(sin(w.aim), 0.0, cos(w.aim))
		from = w.position + f * 1.7 + Vector3(0.25, 1.62, 0.0)
		look = w.position + Vector3(0.0, 1.50, 0.0)
		cam.fov = 38.0
	from += Vector3(sin(t * 0.8) * 0.012, sin(t * 1.3) * 0.010, 0.0)
	cam.look_at_from_position(from, look, Vector3.UP)
