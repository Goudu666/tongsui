extends "res://scripts/duet/duo_set.gd"
## 「下楼」背后的楼梯间：镜头在两个人前头、低一点，跟着往下走。扶着的先下一级、站住了回头等，靠着的搭着胳膊跟下来。
## 三跑楼梯是同一跑换着用（stairs_steps.gd 的 floor_up）；灯灭了只剩花格窗漏进来的一点天光。

const Steps := preload("res://scripts/duet/stairs_steps.gd")
const SIDE := 0.30             ## 两个人一前一后隔着：靠着的在外头（挨着扶手），扶着的在里头
const STEP_T := 0.62           ## 迈一级多久

var me := "qing"
var arm := "qing"              ## 扶着的那个
var n := {"qing": 0, "mei": 0}
var on := {"qing": false, "mei": false}
var light := 1.0
var ache := 0.0                ## 看得出来的那种疼
var sit := false
var rub := 0.0                 ## 刚捶了一下
var yank := 0.0                ## 刚拽了一下
var outside := false
var flight := 6
var up := 0                    ## 眼下演的是第几跑

var _at := {"qing": 0.0, "mei": 0.0}    ## 走到第几级（连着的数）
var _lamp: OmniLight3D
var _dim: OmniLight3D
var _sun_in: SpotLight3D
var _sit := 0.0
var _hold := 0.0
var _rail := 0.0
var _lit := 1.0
var _out := 0.0
var _look := Vector3.ZERO
var _base := Color.BLACK


func _init(p_me := "qing", p_season := "") -> void:
	me = p_me
	var here := Vector3(0, 1.2, 0)
	shot = {
		"set": "res://scripts/duet/stairs_steps.gd", "look": "old", "season": p_season if p_season != "" else "autumn", "minute": 960.0, "night": 0.0,
		"figs": [
			{"name": "qing", "role": "qing", "stage": "old", "season": p_season, "at": Vector3.ZERO, "yaw": 1.1},
			{"name": "mei", "role": "mei", "stage": "old", "season": p_season, "at": Vector3.ZERO, "yaw": 1.1},
		],
		"cam_from": [here + Vector3(3, 1, 5), here], "cam_to": [here + Vector3(3, 1, 5), here],
		"fov": 31.0, "sun": Vector3(0.8, 0.3, 0.4), "key": Vector3(-0.55, -0.55, -0.62), "lift": 0.0,
	}


func _build_set() -> void:
	super._build_set()
	for r: String in ["qing", "mei"]:
		var f: Person = who[r]
		f.pose_fn = _pose
	_lamp = _omni(Color("#FFDCA0"), 6.5, Steps.lamp_at() + Vector3(0, -0.15, 0.4))
	_dim = _omni(Color("#FFE6C8"), 7.0, Vector3(1.0, 1.4, 2.6))   # 跟着人走的一盏，照着脸：灯亮着是暖的，灭了是窗户漏进来的蓝
	_sun_in = SpotLight3D.new()
	_sun_in.light_color = Color("#FFD48A")
	_sun_in.spot_range = 12.0
	_sun_in.spot_angle = 38.0
	_sun_in.light_energy = 0.0
	root3d.add_child(_sun_in)
	var dx := Steps.low_x() + Steps.LOW_R
	_sun_in.look_at_from_position(Vector3(dx + 2.2, Steps.low_y() + 2.9, 1.6), Vector3(Steps.low_x() + 0.4, Steps.low_y() + 0.8, 0.0), Vector3.UP)


func _omni(c: Color, far: float, at: Vector3) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.light_color = c
	o.omni_range = far
	o.omni_attenuation = 0.8
	o.light_energy = 0.0
	o.position = at
	root3d.add_child(o)
	return o


func _apply_light() -> void:
	super._apply_light()
	_base = env.ambient_light_color
	sun.light_color = Color("#FFE2BC")   # 不是太阳：从镜头这边打过去的一道，脸要看得清
	sun.light_energy = 0.0


func other_of(r: String) -> String:
	return "mei" if r == "qing" else "qing"


## 演到第几跑：都站在缓台上的时候还算上一跑，头一个往下迈了才换
func _which() -> int:
	return clampi((maxi(int(n.qing), int(n.mei)) - 1) / flight, 0, 2)


## 换一跑：两个人直接站到这一跑的缓台上
func snap() -> void:
	up = _which()
	(set3d as Steps).floor_up(up)
	for r: String in ["qing", "mei"]:
		_at[r] = float(int(n[r]) - up * flight)


func _spot(r: String) -> Vector3:
	var p := Steps.foot(_at[r])
	var z := SIDE if r != arm else -SIDE
	# 迈的那一下：先往前探，再落下去
	var k := fposmod(float(_at[r]), 1.0)
	if k > 0.0 and float(_at[r]) > 0.0:
		var a := Steps.foot(floorf(_at[r]))
		var b := Steps.foot(ceilf(_at[r]))
		p.x = lerpf(a.x, b.x, smoothstep(0.0, 0.75, k))
		p.y = lerpf(a.y, b.y, smoothstep(0.35, 1.0, k))
	elif float(_at[r]) >= flight and r == arm:
		p.x += 0.42    # 到了缓台，两个人并排站着，别叠在一起
	p.z = z
	return p


func _process(delta: float) -> void:
	yank = maxf(0.0, yank - delta * 1.8)
	rub = maxf(0.0, rub - delta * 2.6)
	if _which() != up:
		up = _which()
		(set3d as Steps).floor_up(up)
		for r: String in ["qing", "mei"]:
			_at[r] = float(int(n[r]) - up * flight) - (1.0 if int(n[r]) > up * flight else 0.0)
	_sit = move_toward(_sit, 1.0 if sit else 0.0, delta * 1.6)
	_hold = move_toward(_hold, 1.0 if on.qing and on.mei and not sit else 0.0, delta * 4.0)
	_rail = move_toward(_rail, 1.0 if not on[other_of(arm)] and not sit else 0.0, delta * 3.0)
	_out = move_toward(_out, 1.0 if outside else 0.0, delta * 0.5)
	_lit = move_toward(_lit, 1.0 if light > 0.02 else 0.0, delta * (9.0 if light > 0.02 else 1.8))
	var flick := 1.0 if light > 0.14 or light <= 0.02 else (0.65 + 0.35 * signf(sin(t * 31.0)))
	_lamp.light_energy = 0.95 * _lit * flick
	sun.light_energy = lerpf(0.06, 0.26, maxf(_lit * flick, _out))
	_dim.position = middle() + Vector3(2.6, 1.7, 2.9)
	_dim.light_energy = lerpf(0.45, 0.42, maxf(_lit * flick, _out))
	_dim.light_color = Color("#8FA8E0").lerp(Color("#FFE6C8"), maxf(_lit, _out))
	env.ambient_light_color = (_base * 0.30).lerp(_base * 0.62, _lit).lerp(_base * 0.95, _out)
	_sun_in.light_energy = (1.1 if up == 2 else 0.0) + 1.2 * _out
	for r: String in ["qing", "mei"]:
		_walk(r, delta)
	_faces()
	super._process(delta)


func _walk(r: String, delta: float) -> void:
	var f: Person = who[r]
	var to := float(int(n[r]) - up * flight)
	var was: float = _at[r]
	_at[r] = move_toward(was, to, delta / STEP_T)
	var going := not is_equal_approx(_at[r], to)
	f.walking = going
	f.heading = 0.0
	f.speed = 0.62 / f.scale.x
	if going:
		f.phase = fmod(f.phase + delta / (STEP_T * 2.0), 1.0)
	f._since = minf(f._since, 1.2)
	var p := _spot(r)
	f.aim = 1.12 if r != arm else 1.02
	if _sit > 0.0:
		var k := smoothstep(0.0, 1.0, _sit)
		var c := Steps.chair()
		p = p.lerp(c + (Vector3(0.0, 0.0, 0.02) if r != arm else Vector3(-0.78, 0.0, 0.34)), k)
		f.aim = lerpf(f.aim, 0.0 if r != arm else 1.0, k)
	var seated := r != arm and _sit > 0.55
	f.loop = "sit" if seated else ""
	f.place = {"seat": 0.575} if seated else {}
	if outside:   # 出了楼门：两个人都往亮处看
		p.x += 1.0 * smoothstep(0.0, 1.0, _out)
		f.walking = _out < 0.98
	f.position = p


func _faces() -> void:
	var a: Person = who[arm]
	var b: Person = who[other_of(arm)]
	var ahead := float(_at[arm]) - float(_at[other_of(arm)])
	# 扶着的下了一级就回头看：脖子往左（往后）转
	a.head_to = Vector3(0.10, 0.10, 0.0) if ahead < 0.5 else Vector3(-0.05, 0.52, 0.0)
	a.feel = {"smile": 0.30, "brow_up": 0.25}
	b.head_to = Vector3(0.30, -0.05, 0.0)
	b.feel = {"smile": 0.18} if ache < 0.3 else {"smile": 0.0, "brow_knit": 0.75 * ache, "squint": 0.3 * ache}
	if _sit > 0.5:
		a.head_to = Vector3(0.28, -0.10, 0.0)
		a.feel = {"smile": 0.45}
		b.head_to = Vector3(0.04, 0.34, 0.0)
		b.feel = {"smile": 0.55, "open": 0.18 * (0.5 + 0.5 * sin(t * 7.0)) if fmod(t, 5.0) < 3.2 else 0.0}
	if yank > 0.0:
		b.feel = {"brow_up": 0.8, "open": 0.35 * yank}
	if _out > 0.0:
		a.head_to = Vector3(-0.10, 0.20, 0.0)
		b.head_to = Vector3(-0.12, -0.25, 0.0)
		a.feel = {"smile": 0.6, "squint": 0.3}
		b.feel = {"smile": 0.7, "squint": 0.35}


## 两个人的手落在世界里同一个点上：扶着的小臂横出来，靠着的攥着袖子
func _pose(f: Person, p: Dictionary) -> void:
	var a: Person = who[arm]
	var b: Person = who[other_of(arm)]
	var inv := (f.j.root as Node3D).global_transform.affine_inverse()
	var grip := (a.position + b.position) * 0.5
	grip.y = minf(a.position.y + 1.28, b.position.y + 1.22)
	grip += Vector3(0.20, 0.0, -0.02)
	if f == a:
		if on[arm] and _sit < 0.4:
			f._hand(p, -1.0, inv * (grip + Vector3(0.12, 0.0, 0.0)), Vector3(0.5, 0.0, 0.8), Vector3(0, 1, 0), Vector3(-0.8, -0.8, -0.2), "palm", "relax", 1.0 if _hold > 0.0 else 0.85)
			f._add(p, "spine", Vector3(0.05, -0.12, 0.0))
		if _sit > 0.5:      # 弯下腰给 TA 捶腿
			var k := smoothstep(0.5, 1.0, _sit)
			f._add(p, "hips", Vector3(0.20, 0, 0) * k)
			f._add(p, "spine", Vector3(0.34, 0, 0) * k)
			f._add(p, "chest", Vector3(0.20, 0, 0) * k)
			var knee := Steps.chair() + Vector3(-0.10, 0.74 + 0.10 * sin(minf(rub, 1.0) * PI), 0.50)
			f._hand(p, -1.0, inv * knee, Vector3(0.6, -0.5, 0.4), Vector3(0, -1, 0), Vector3(-0.6, 0.2, -0.8), "palm", "fist", k)
		return
	if _hold > 0.0:
		f._hand(p, 1.0, inv * (grip + Vector3(0.0, 0.05, 0.0)), Vector3(0.6, -0.2, 0.6), Vector3(0, -1, 0), Vector3(0.35, -1.0, -0.5), "palm", "cup", _hold)
		f._add(p, "spine", Vector3(0.06, 0.05, 0.05) * _hold)
	elif _rail > 0.0 and _sit < 0.3:      # 自己抓着扶手
		var rail := Vector3(b.position.x + 0.30, b.position.y + 1.02, Steps.ZF - 0.06)
		f._hand(p, -1.0, inv * rail, Vector3(0.2, -0.3, 1.0), Vector3(0, -1, 0), Vector3(-0.9, -0.4, -0.3), "palm", "cup", _rail)
		f._add(p, "spine", Vector3(0.10, -0.05, -0.05) * _rail)
	if yank > 0.0:
		f._add(p, "spine", Vector3(0.22, 0, 0) * sin(yank * PI))
		f._add(p, "chest", Vector3(0.10, 0, 0) * sin(yank * PI))
	if ache > 0.6 and _sit < 0.3:         # 空着的那只手撑一下腿
		f._add(p, "spine", Vector3(0.10, 0, 0))


## 两个人正当中
func middle() -> Vector3:
	return ((who.qing as Person).position + (who.mei as Person).position) * 0.5


func _place_camera(_u: float) -> void:
	if who.is_empty():
		return
	var m := middle()
	if _look == Vector3.ZERO or absf(_look.x - m.x) > 1.6:
		_look = m
	_look = _look.lerp(m, 0.06)
	var s := smoothstep(0.0, 1.0, _sit)
	var o := smoothstep(0.0, 1.0, _out)
	cam.fov = lerpf(lerpf(31.0, 27.0, s), 30.0, o)
	var from := _look + Vector3(3.9 - 2.6 * s - 1.4 * o, 1.30 + 0.1 * s, 4.4 + 0.5 * s)
	from += Vector3(sin(t * 0.23) * 0.05, sin(t * 0.31) * 0.03, 0.0)
	cam.look_at_from_position(from, _look + Vector3(0.10, 1.02 - 0.12 * s, 0.0), Vector3.UP)
