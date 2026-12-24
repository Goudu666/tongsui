extends "res://scripts/duet/duo_set.gd"
## 「后半夜」背后的那条走廊（hospital3d.gd 的病房走廊，夜里）：两个人并排坐在长椅上，正对着镜头。
## 小满在画面左，阿蘅在画面右，两台机器上一个样。谁睡着了，身子就歪到对方肩膀上；天亮的光从左边进来。

const BENCH_X := 13.92
const SEAT_Z := -1.30
const GAP := 0.60
const SEAT_Y := 0.47

var me := "qing"
var asleep := {"qing": false, "mei": false}
var tired := {"qing": 0.3, "mei": 0.3}
var night := 0.0               ## 一夜过了几成
var dawn := false
var door := 0.0                ## 病房门开了一条缝
var near := 0.0                ## 镜头凑近多少

var _lean := {"qing": 0.0, "mei": 0.0}
var _nod := {"qing": 0.0, "mei": 0.0}
var _cup := {}                 ## 谁手里捧着水 -> [杯子, 还捧几秒]
var _coat := {}                ## 盖上的那件；醒着坐直了就滑到腿上（_lap）
var _lap := {}
var _covered := {}
var _blanket: Node3D
var _sunup: SpotLight3D
var _gap_light: OmniLight3D
var _dawn := 0.0
const FACE_FILL := 0.52         ## 夜里补在两个人脸上的那一道
var _face: DirectionalLight3D
var _ambient := Color.BLACK
var _day := 1.0


func _init(p_me := "qing", p_season := "") -> void:
	me = p_me
	var here := Vector3(BENCH_X, 1.0, SEAT_Z)
	var figs_def: Array = []
	for r: String in ["qing", "mei"]:
		figs_def.append({"name": r, "role": r, "stage": "middle", "season": p_season, "at": Vector3(BENCH_X + _side(r) * GAP / 2.0, 0.0, SEAT_Z), "yaw": 0.0, "loop": "sit", "place": {"seat": SEAT_Y}, "phase": 0.0 if r == "qing" else 1.7})
	shot = {
		"set": "res://scripts/world3d/hospital3d.gd", "look": "middle", "season": p_season if p_season != "" else "winter", "minute": 1400.0, "night": 1.0,
		"figs": figs_def, "extra": _own_bench,
		"cam_from": [here + Vector3(0, 0.2, 4), here], "cam_to": [here + Vector3(0, 0.2, 4), here],
		"fov": 30.0, "sun": Vector3(-0.6, 0.4, 0.6), "key": Vector3(0.5, -0.5, -0.6), "lift": 0.0,
	}


static func _side(r: String) -> float:   # 小满在左（-X）
	return -1.0 if r == "qing" else 1.0


## 原来那张长椅坐一个人都挤，换一张坐得下两个人的
func _own_bench(s3: Node3D) -> void:
	var x0 := BENCH_X - 0.86
	var x1 := BENCH_X + 0.86
	var z := SEAT_Z - 0.06
	for sx: float in [x0 + 0.12, x1 - 0.12]:
		s3.bx("steel_hosp", sx - 0.03, sx + 0.03, 0.0, 0.44, z - 0.22, z + 0.22)
		s3.bx("steel_hosp", sx - 0.03, sx + 0.03, 0.44, 0.92, z - 0.28, z - 0.22)
	for i in 4:
		s3.bx("wood_bench", x0, x1, SEAT_Y - 0.05, SEAT_Y, z - 0.22 + i * 0.115, z - 0.125 + i * 0.115)
	for y: float in [0.62, 0.78]:
		s3.bx("wood_bench", x0, x1, y, y + 0.12, z - 0.25, z - 0.21)


func _build_set() -> void:
	super._build_set()
	for r: String in ["qing", "mei"]:
		var f: Person = who[r]
		f.pose_fn = _pose
		var giver := Color("#7A4A2C") if r == "mei" else Color("#D9A55C")   # 盖的是对方脱下来的那件
		_coat[r] = _drape(f, 0.25, giver, giver.darkened(0.25))
		_lap[r] = _drape(f, 0.25, giver, giver.darkened(0.25), 3)
		_coat[r].visible = false
		_lap[r].visible = false
		var c := Node3D.new()
		root3d.add_child(c)
		set3d._begin()
		set3d.cyl("goods", Vector3.ZERO, 0.036, 0.046, 0.105, 14, Color("#F3EFE4"))
		set3d.cyl("goods", Vector3(0, 0.052, 0), 0.043, 0.0445, 0.018, 14, P_RED)
		set3d._commit(c)
		set3d.vapor(Vector3(0, 0.20, 0), 0.10, 0.22, Color(0.97, 0.95, 0.92), 0.55, 0.35, c)
		c.visible = false
		_cup[r] = [c, 0.0]
	_blanket = Node3D.new()
	root3d.add_child(_blanket)
	_blanket.position = Vector3(BENCH_X, 0.0, SEAT_Z)
	_blanket.scale = Vector3.ONE * Stage3D.FIG_SCALE
	_drape(_blanket, 0.56, Color("#8FB2C9"), Color("#E9EEF0"))
	_blanket.visible = false
	_sunup = SpotLight3D.new()     # 天亮：走廊那头的窗户，一道斜光
	_sunup.light_color = Color("#FFC88A")
	_sunup.spot_range = 14.0
	_sunup.spot_angle = 20.0
	_sunup.light_energy = 0.0
	root3d.add_child(_sunup)
	_sunup.look_at_from_position(Vector3(BENCH_X - 6.5, 3.4, 2.6), Vector3(BENCH_X, 0.7, SEAT_Z), Vector3.UP)
	_gap_light = OmniLight3D.new()
	_gap_light.light_color = Color("#FFE2B0")
	_gap_light.omni_range = 3.4
	_gap_light.light_energy = 0.0
	_gap_light.position = Vector3(BENCH_X + 1.5, 1.5, SEAT_Z - 0.4)
	root3d.add_child(_gap_light)


const P_RED := Color("#D9485F")


## 搭在坐着的人身上的一块布：从胸口顺着肚子、大腿搭到小腿。坐标是人自己的（没放大的）
func _drape(on: Node3D, half: float, col: Color, trim: Color, skip := 0) -> Node3D:
	var n := Node3D.new()
	on.add_child(n)
	var line := [Vector2(0.87, 0.14), Vector2(0.77, 0.215), Vector2(0.67, 0.25), Vector2(0.605, 0.32), Vector2(0.60, 0.43), Vector2(0.59, 0.54), Vector2(0.535, 0.645), Vector2(0.39, 0.69), Vector2(0.23, 0.675)]
	line = line.slice(skip)
	if skip > 0:   # 滑到腿上：上沿堆着一道
		line.push_front(Vector2(0.60, 0.21))
		line.push_front(Vector2(0.52, 0.18))
	var cols := 22
	var pts: Array = []
	for i in line.size():
		var row: Array = []
		for k in cols + 1:
			var u := float(k) / cols * 2.0 - 1.0
			var fold := 0.012 * sin(u * 13.0 * half / 0.25 + i * 0.7) * (0.4 + 0.12 * i)
			var fall := pow(absf(u), 6.0) * 0.10            # 两边往下耷拉
			row.append(Vector3(u * half * (1.0 + 0.02 * i), line[i].x - fall + 0.006 * sin(u * 9.0 + i), line[i].y + fold - pow(absf(u), 4.0) * 0.05))
		pts.append(row)
	set3d._begin()
	var st: SurfaceTool = set3d._tool("goods")
	for i in line.size() - 1:
		for k in cols:
			var a: Vector3 = pts[i + 1][k]
			var b: Vector3 = pts[i + 1][k + 1]
			var c: Vector3 = pts[i][k + 1]
			var d: Vector3 = pts[i][k]
			var nm := (b - a).cross(d - a).normalized()
			for v: Vector3 in [a, c, b, a, d, c]:
				st.set_color(trim if i == 0 or i == line.size() - 2 else col)
				st.set_normal(nm)
				st.set_uv(Vector2(v.x, v.y))
				st.add_vertex(v)
	set3d._commit(n)
	return n


## 夜里：廊灯隔一盏亮一盏，开水房那头还暖着。天亮靠左边那道斜光
func _apply_light() -> void:
	super._apply_light()
	_ambient = env.ambient_light_color * 0.42
	env.ambient_light_color = _ambient
	_day = maxf(sun.light_energy, 1.0)
	sun.light_energy = 0.0
	for l: Array in set3d.lamps:
		(l[0] as Light3D).visible = false
	for one: Array in [[BENCH_X - 0.2, 2.9, 0.6, Color("#DDE9D6"), 4.6, 1.55], [BENCH_X + 3.7, 2.4, -0.6, Color("#FFC98A"), 4.2, 1.7], [BENCH_X - 5.2, 2.8, 0.0, Color("#CFE4E0"), 4.0, 1.2], [BENCH_X - 0.9, 1.35, 3.0, Color("#DCCFE0"), 5.2, 1.5]]:
		var o := OmniLight3D.new()
		o.light_color = one[3]
		o.omni_range = one[4]
		o.light_energy = one[5]
		o.omni_attenuation = 0.9
		o.position = Vector3(one[0], one[1], SEAT_Z + float(one[2]))
		root3d.add_child(o)
	# 皮肤只吃平行光才白得回来（anime_skin 里灯泡那一份偏黄、还收着亮）：脸上单给一道，只照人，走廊照样黑着
	_face = DirectionalLight3D.new()
	_face.light_color = Color("#EAEFE0")
	_face.light_energy = FACE_FILL
	_face.light_cull_mask = Stage3D.FIG_LAYER
	_face.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	root3d.add_child(_face)
	_face.look_at_from_position(Vector3.ZERO, Vector3(0.45, -0.25, -1.0), Vector3.UP)


func give_cup(to: String) -> void:
	_cup[to][1] = 4.2


func cover(r: String) -> void:
	_covered[r] = true


## 天亮了：睡着的醒过来，身上盖着什么都看得见
func daybreak(p_blanket: bool) -> void:
	dawn = true
	_blanket.visible = p_blanket
	if p_blanket:
		_covered.clear()
		for r: String in _cup:
			_cup[r][1] = 0.0


func _process(delta: float) -> void:
	_dawn = move_toward(_dawn, 1.0 if dawn else clampf((night - 0.86) / 0.14, 0.0, 1.0) * 0.45, delta * 0.4)
	_sunup.light_energy = 0.62 * _dawn
	sun.light_color = Color("#FFB878")
	sun.light_energy = _day * 0.32 * _dawn
	_face.light_energy = FACE_FILL * maxf(0.0, 1.0 - 1.6 * _dawn)   # 天亮有天亮的光，这一道让开，不然脸上发白
	env.ambient_light_color = _ambient.lerp(Color("#B9A6A8"), 0.55 * _dawn)
	door = maxf(0.0, door - delta * 0.35)
	_gap_light.light_energy = 2.6 * minf(1.0, door * 2.0)
	for r: String in _coat:
		_coat[r].visible = _covered.has(r) and float(_lean[r]) > 0.25
		_lap[r].visible = _covered.has(r) and not _coat[r].visible
	for r: String in ["qing", "mei"]:
		var o := "mei" if r == "qing" else "qing"
		_lean[r] = lerpf(_lean[r], 1.0 if asleep[r] else 0.0, 1.0 - exp(-(2.2 if asleep[r] else 7.0) * delta))
		# 犯困：头一点一点往下掉，猛地抬起来
		var want: float = clampf((float(tired[r]) - 0.55) / 0.45, 0.0, 1.0) if not asleep[r] else 0.0
		var beat := fmod(t * 0.42 + (0.5 if r == "mei" else 0.0), 1.0)
		_nod[r] = want * (smoothstep(0.0, 0.8, beat) if beat < 0.88 else 1.0 - (beat - 0.88) / 0.12)
		var f: Person = who[r]
		var to: float = _side(o)              # 对方在哪边：屏幕右是 +X，人朝 +Z，自己的左手边是 +X
		f.aim = 0.0
		if asleep[r]:
			f.feel = {"smile": 0.10, "blink": 1.0}
			f.head_to = Vector3(0.10, 0.0, 0.0)
		elif asleep[o]:
			f.feel = {"smile": 0.45, "brow_up": 0.3}
			f.head_to = Vector3(0.10, to * 0.42, 0.0)
		elif float(_cup[r][1]) > 0.0:
			f.feel = {"smile": 0.5}
			f.head_to = Vector3(0.24, to * 0.12, 0.0)
		else:
			f.feel = {"smile": 0.12, "blink": 0.55 * _nod[r] + 0.25 * want}
			f.head_to = Vector3(0.05 + 0.42 * float(_nod[r]), to * (0.22 if fmod(t, 9.0) > 6.5 and want < 0.3 else 0.03), 0.0)
		_cup[r][1] = maxf(0.0, float(_cup[r][1]) - delta)
		var cup: Node3D = _cup[r][0]
		cup.visible = float(_cup[r][1]) > 0.0 and not asleep[r]
		cup.position = f.position + Vector3(0.0, 0.99, 0.42)
	super._process(delta)


func _pose(f: Person, p: Dictionary) -> void:
	var r := "qing" if f == who.qing else "mei"
	var o := "mei" if r == "qing" else "qing"
	var to: float = _side(o)
	var k: float = smoothstep(0.0, 1.0, float(_lean[r]))
	var hold: float = smoothstep(0.0, 1.0, float(_lean[o])) * (1.0 - k)
	# 靠过去：腰、胸一节一节往那边歪，头枕到肩膀上。两个人都睡着了，头挨着头
	var both: float = minf(float(_lean[r]), float(_lean[o]))
	var amt := k * (1.0 - 0.45 * both) * (1.0 if r == "mei" else 0.72)
	f._add(p, "spine", Vector3(0.05, 0.0, -to * 0.20 * amt))
	f._add(p, "chest", Vector3(0.05, 0.0, -to * 0.20 * amt))
	f._add(p, "neck", Vector3(0.06, 0.0, -to * 0.24 * k))
	f._add(p, "head", Vector3(0.06, 0.0, -to * 0.24 * k))
	if hold > 0.0:   # 撑着的那个坐直了，不敢动
		f._add(p, "spine", Vector3(-0.05, 0.0, to * 0.03) * hold)
	var inv := (f.j.root as Node3D).global_transform.affine_inverse()
	if float(_cup[r][1]) > 0.0 and k < 0.3:
		var c := inv * (f.position + Vector3(0.0, 1.035, 0.42))
		for sg: float in [1.0, -1.0]:
			f._hand(p, sg, c + Vector3(sg * 0.036, 0.0, 0.0), Vector3(-sg * 0.35, 0.1, 1.0), Vector3(-sg, 0.0, 0.0), Vector3(sg * 0.8, -0.8, -0.2), "palm", "cup", clampf(float(_cup[r][1]) * 3.0, 0.0, 1.0))


func _place_camera(_u: float) -> void:
	near = lerpf(near, 1.0 if asleep.qing or asleep.mei or dawn else 0.0, 0.02)
	var k := smoothstep(0.0, 1.0, near)
	cam.fov = lerpf(30.0, 25.0, k)
	var from := Vector3(BENCH_X - 0.9 + 0.5 * k, 1.42, SEAT_Z + 4.4)
	from += Vector3(sin(t * 0.21) * 0.05, sin(t * 0.33) * 0.02, 0.0)
	cam.look_at_from_position(from, Vector3(BENCH_X + 0.15 * (1.0 - k), 0.92 + 0.06 * k, SEAT_Z), Vector3.UP)
