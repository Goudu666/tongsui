extends "res://scripts/duet/duo_set.gd"
## 「骑车过桥」背后的那座铁桥（river3d.gd 右头那一段，桁架两米六一格，一直搭到画外）。
## 车和两个人绑在一个架子上（rig），歪的时候一起歪；上桥从侧面跟着拍，换人停在桥当中，下桥切到车前头看脸。
## 桥只有二十来米能走，骑到头就趁换机位从头接着（桁架一格格一样，看不出来）。

const S := 1.2                 ## 车放大多少（人是按 FIG_SCALE 放大的）
const X0 := 31.5
const X1 := 44.5
const Z := -0.15
const SADDLE := Vector2(-0.17, 0.945)   ## 车上的几处（道具自己的尺寸，前后、高）
const RACK := Vector2(-0.56, 0.745)
const GRIP := Vector2(0.10, 1.03)
const CRANK := Vector2(-0.05, 0.32)
const CRANK_R := 0.15
const SLOPE := 0.085           ## 桥拱起来多少（弧度）：机位往一边歪一点，看着就是坡

var riding := "me"             ## 这会儿谁蹬车
var phase := "up"
var speed := 0.0
var tilt := 0.0                ## -1 ~ 1
var lean := 0.0                ## 后座上的往哪边使劲
var off := false               ## 后座上的下来推着
var dab := 0.0                 ## 脚点着地：正往右、负往左
var yell := {"me": false, "ta": false}
var brake := false
var down_t := -1.0             ## 摔了多久
var pushed := 0.0              ## 刚推了一把
var blink := 0.0
var _hop := 0.0                ## 离地还剩多久
var _hop_all := 1.0
var _jolt := false

var _rig: Node3D
var _bike: Node3D
var _wheels: Array = []
var _x := X0
var _roll := 0.0               ## 轮子转到哪儿
var _turn := 0.0               ## 脚蹬子转到哪儿
var _turn_to := 0.0
var _tilt := 0.0
var _lean := 0.0
var _off_k := 0.0
var _cut := 0.0                ## 这个机位拍了多久


func _init(p_me := "qing", p_ta := "mei", p_season := "") -> void:
	var here := Vector3(X0, 1.2, Z)
	shot = {
		"set": "res://scripts/world3d/river3d.gd", "look": "teen", "season": p_season if p_season != "" else "autumn", "minute": 1170.0, "night": 0.75,
		"figs": [
			{"name": "me", "role": p_me, "stage": "teen", "season": p_season, "at": here, "yaw": PI / 2.0},
			{"name": "ta", "role": p_ta, "stage": "teen", "season": p_season, "at": here, "yaw": PI / 2.0},
		],
		"cam_from": [here + Vector3(0, 0, 6), here], "cam_to": [here + Vector3(0, 0, 6), here],
		"fov": 34.0, "sun": Vector3(0.5, 0.12, -0.85), "key": Vector3(0.45, -0.55, -0.7), "lift": 0.1,
	}


func _build_set() -> void:
	super._build_set()
	_rig = Node3D.new()
	root3d.add_child(_rig)
	_bike = Node3D.new()
	_rig.add_child(_bike)
	set3d._begin()
	set3d.prop("bicycle", Vector3.ZERO, 0.0, S)
	set3d._commit(_bike)
	var lamp := OmniLight3D.new()   # 桥灯只点到画边上那几盏，再往前是黑的：跟着车走的一盏
	lamp.light_color = Color("#FFD2A0")
	lamp.omni_range = 7.0
	lamp.omni_attenuation = 0.8
	lamp.light_energy = 1.3
	lamp.position = Vector3(1.0, 3.0, 0.9)
	_rig.add_child(lamp)
	for x: float in [-0.52, 0.52]:
		_wheels.append(_spokes(Vector3(x, 0.34, 0.0) * S))
	for n: String in ["me", "ta"]:
		var f: Person = who[n]
		f.reparent(_rig, false)
		f.pose_fn = _pose
	seat(riding)


## 转起来看得见的几根辐条（道具上那一圈是死的）
func _spokes(at: Vector3) -> Node3D:
	var w := Node3D.new()
	w.position = at
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		Kit3.box_into(st, Vector3(0.60 * S, 0.012, 0.012), Transform3D(Basis(Vector3.BACK, PI * i / 5.0), Vector3.ZERO))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#C9CED2")
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	w.add_child(mi)
	_bike.add_child(w)
	return w


## 谁在前头
func seat(p_riding: String) -> void:
	riding = p_riding


func cut() -> void:
	blink = 1.0
	_cut = 0.0
	_x = X0


## 踩了一脚
func step() -> void:
	_turn_to += PI


## 过坎：secs 是离地多久；0 是没飞起来，哐当一下
func bump(secs: float) -> void:
	_hop_all = secs if secs > 0.0 else 0.22
	_hop = _hop_all
	_jolt = secs <= 0.0
	shake = 1.0 if _jolt else 0.0


func _process(delta: float) -> void:
	_cut += delta
	if _hop > 0.0:
		_hop = maxf(0.0, _hop - delta)
		if _hop == 0.0 and not _jolt:
			shake = 0.7   # 落下来
	blink = maxf(0.0, blink - delta * 3.0)
	pushed = maxf(0.0, pushed - delta * 3.0)
	if down_t >= 0.0:
		down_t += delta
	_x += speed * delta
	if _x > X1:
		cut()
	_roll -= speed * delta / (0.34 * S)
	for w: Node3D in _wheels:
		w.rotation.z = _roll
	if phase == "up":
		_turn = lerpf(_turn, _turn_to, 1.0 - exp(-9.0 * delta))
	_tilt = lerpf(_tilt, dab * 0.30 if dab != 0.0 else tilt * 0.36, 1.0 - exp(-12.0 * delta))
	_lean = lerpf(_lean, lean, 1.0 - exp(-10.0 * delta))
	_off_k = move_toward(_off_k, 1.0 if off else 0.0, delta * 4.0)
	var fly := 1.0 - _hop / _hop_all if _hop > 0.0 else 0.0
	_rig.position = Vector3(_x, (0.08 if _jolt else 0.62) * sin(PI * fly), Z)
	_rig.rotation.z = (0.05 if _jolt else 0.20) * sin(TAU * fly)   # 车头先扬起来，再往下扎
	_rig.rotation.x = 0.0 if down_t >= 0.0 else _tilt
	_bike.rotation.x = 1.38 if down_t >= 0.0 else 0.0
	_bike.position = Vector3(0.55, 0.06, -0.75) if down_t >= 0.0 else Vector3.ZERO
	for n: String in ["me", "ta"]:
		var f: Person = who[n]
		var front := n == riding
		if down_t >= 0.0:
			f.position = Vector3(-0.1 if front else -0.95, 0.0, 0.35 if front else 0.1)
			f.aim = 0.95 if front else 1.15
		elif front:
			f.position = Vector3(SADDLE.x * S, 0.0, 0.0)
			f.aim = PI / 2.0
		else:
			f.position = Vector3(lerpf(RACK.x, -1.22, _off_k) * S, 0.0, 0.0)
			f.aim = PI / 2.0
	_faces()
	super._process(delta)


func _faces() -> void:
	for n: String in ["me", "ta"]:
		var f: Person = who[n]
		var front := n == riding
		if down_t >= 0.0:
			var late := down_t > 1.1
			f.feel = {"smile": 1.0, "happy": 1.0, "open": 0.6} if late else {"smile": 0.0, "brow_up": 1.0, "wide": 0.8, "open": 0.3}
			f.head_to = Vector3(-0.05, (0.7 if front else -0.6) if late else 0.0, 0.0)
		elif _hop > 0.0 and not _jolt:
			f.feel = {"smile": 1.0, "open": 1.0, "wide": 0.8, "brow_up": 1.0}
			f.head_to = Vector3(-0.28, 0.0, 0.0)
		elif yell[n]:
			f.feel = {"smile": 1.0, "open": 1.0, "happy": 0.6}
			f.head_to = Vector3(-0.22, 0.0, 0.0)
		elif absf(tilt) > 0.55 or dab != 0.0:
			f.feel = {"smile": 0.1, "brow_up": 1.0, "wide": 0.7, "open": 0.4}
			f.head_to = Vector3(0.1, 0.0, 0.0)
		elif front and phase == "up":
			f.feel = {"smile": 0.2, "brow_knit": 0.7, "open": 0.15}
			f.head_to = Vector3(-0.05, 0.0, 0.0)
		else:
			f.feel = {"smile": 0.8, "happy": 0.2}
			f.head_to = Vector3(-0.05, -0.35 if not front else 0.0, 0.0)


## 手、脚、屁股放哪儿。坐标是人自己的（+Z 往前，左边是 +X），车上的尺寸换算过来乘 k
func _pose(f: Person, p: Dictionary) -> void:
	var k := S / f.scale.x
	var front: bool = f == who[riding]
	var s: Dictionary = f._spec
	var hh: float = s.hip_half
	p.x = 0.0
	p.z = 0.0
	if down_t >= 0.0:
		_pose_down(f, p, s, front)
		return
	if front:
		var o := SADDLE.x
		var push := 0.10 * sin(_turn) if phase == "up" else 0.0
		p.hips = Vector3(0.12, 0.0, push * 0.4)
		p.y = SADDLE.y * k + float(s.leg_r) * 0.9 - f._hip_y
		p.spine = Vector3(0.24, 0.0, -push * 0.5)
		p.chest = Vector3(0.14, 0.0, -push * 0.4)
		p.neck = Vector3(-0.28, 0.0, 0.0)
		for sg: float in [1.0, -1.0]:
			var n := "l" if sg > 0.0 else "r"
			f._hand(p, sg, Vector3(sg * 0.26 * k, (GRIP.y + 0.01) * k, (GRIP.x - o) * k), Vector3(-sg * 0.25, -0.35, 1.0), Vector3(0, -1, 0.1), Vector3(sg, -0.5, -0.4), "palm", "hold", 1.0)
			var a := _turn + (0.0 if sg > 0.0 else PI)
			var foot := Vector3(sg * maxf(hh * 0.9, 0.10 * k), (CRANK.y + CRANK_R * cos(a)) * k + float(s.ankle), (CRANK.x - o + CRANK_R * sin(a)) * k - 0.04)
			if dab != 0.0 and sg * dab < 0.0:   # 车往右歪（+），右脚（sg = -1）点地
				foot = Vector3(sg * 0.34, float(s.ankle) + 0.02, 0.06)
			f._leg_ik(p, n, sg, foot, 0.05, 0.12)
		return
	# 后头那个
	if _off_k > 0.5:
		var shove := 0.06 * pushed
		var stride := sin(_roll * 1.1) * 0.20
		p.hips = Vector3(0.25, 0.0, 0.0)
		p.y = -0.05
		p.spine = Vector3(0.38 + shove, 0.0, 0.0)
		p.chest = Vector3(0.10, 0.0, 0.0)
		p.neck = Vector3(-0.45, 0.0, 0.0)
		for sg: float in [1.0, -1.0]:
			var n := "l" if sg > 0.0 else "r"
			f._hand(p, sg, Vector3(sg * 0.10, 0.80 * k, (1.22 - 0.80) * k), Vector3(0, 0.3, 1), Vector3(0, -0.4, 1), Vector3(sg, -0.4, -0.5), "palm", "flat", 1.0)
			f._leg_ik(p, n, sg, Vector3(sg * hh, float(s.ankle) + maxf(0.0, stride * sg) * 0.35, stride * sg - 0.14), -0.2 if stride * sg < 0.0 else 0.0, 0.06)
		return
	var sway := _lean * 0.42
	p.hips = Vector3(-0.05, 0.0, 0.0)
	p.y = RACK.y * k + float(s.leg_r) * 0.95 - f._hip_y
	p.spine = Vector3(0.05, 0.0, -sway * 0.6)
	p.chest = Vector3(0.04, 0.0, -sway * 0.5)
	p.neck = Vector3(-0.05, 0.0, sway * 0.5)
	var up: bool = yell["me" if f == who.me else "ta"]
	var reach := (SADDLE.x - RACK.x) * k
	for sg: float in [1.0, -1.0]:
		var n := "l" if sg > 0.0 else "r"
		if up:  # 张开胳膊喊
			f._hand(p, sg, Vector3(sg * 0.62, SADDLE.y * k + 0.52 + 0.03 * sin(t * 9.0 + sg), 0.02), Vector3(sg, 0.35, 0.1), Vector3(0, -0.2, 1), Vector3(0, -1, -0.4), "palm", "flat", 1.0)
		else:   # 揪着前头那个的衣裳
			f._hand(p, sg, Vector3(sg * (hh + 0.045), SADDLE.y * k + 0.20, reach - 0.02), Vector3(-sg * 0.35, -0.1, 1), Vector3(-sg, 0, 0), Vector3(sg, -0.7, -0.3), "palm", "hold", 1.0)
		var swing := 0.03 * sin(t * 3.0 + sg)
		f._leg_ik(p, n, sg, Vector3(sg * 0.21, 0.24 * k, 0.14 + swing), 0.35, 0.3)


## 摔了：两个人坐在桥面上，手撑着地
func _pose_down(f: Person, p: Dictionary, s: Dictionary, front: bool) -> void:
	p.hips = Vector3(-0.18, 0.0, 0.0)
	p.y = float(s.leg_r) * 1.15 - f._hip_y
	var laugh := 0.03 * sin(down_t * 14.0) if down_t > 1.1 else 0.0
	p.spine = Vector3(0.10 + laugh, 0.0, 0.0)
	p.chest = Vector3(0.12, 0.0, 0.0)
	p.neck = Vector3(-0.05, 0.0, 0.0)
	for sg: float in [1.0, -1.0]:
		var n := "l" if sg > 0.0 else "r"
		f._hand(p, sg, Vector3(sg * 0.30, 0.03, -0.24), Vector3(sg * 0.4, 0, -1), Vector3(0, -1, 0), Vector3(sg, 0.2, -1), "palm", "flat", 1.0)
		var bent := (sg > 0.0) == front
		f._leg_ik(p, n, sg, Vector3(sg * 0.05, float(s.ankle), 0.50 if bent else 0.64), 0.0, -0.05)


func _place_camera(_u: float) -> void:
	var at := Vector3(_x, 1.15, Z)
	var from: Vector3
	var look: Vector3
	var bank := 0.0
	cam.fov = 34.0
	if down_t >= 0.0:
		from = at + Vector3(0.1, 1.35, 3.9)
		look = at + Vector3(-0.25, -0.62, 0.0)
	elif phase == "up":
		var k := minf(_cut * 0.05, 0.5)
		from = at + Vector3(1.5 - k, 0.35, 5.6)
		look = at + Vector3(-0.15, 0.12, 0.0)
		bank = -SLOPE
	elif phase == "swap":
		from = at + Vector3(0.4, 0.6, 5.4)
		look = at + Vector3(-0.1, 0.42, 0.0)
	else:
		# 车前头，低一点：两张脸、后头一溜桥灯
		var fast := clampf(speed / 3.4, 0.0, 1.0)
		from = at + Vector3(3.0 - 0.2 * fast, 0.95, 2.45)
		look = at + Vector3(-0.35, 0.22, 0.0)
		cam.fov = 34.0 + 8.0 * fast
		from += Vector3(0, sin(t * 23.0), cos(t * 19.0)) * 0.012 * fast
		bank = SLOPE * 0.7
	from += Vector3(0.0, sin(t * 1.6) * 0.012, 0.0)
	cam.look_at_from_position(from, look, Vector3.UP)
	cam.rotate_object_local(Vector3.BACK, bank)
	if shake > 0.0:
		cam.rotate_object_local(Vector3.RIGHT, sin(t * 83.0) * 0.02 * shake)
		shake = maxf(0.0, shake - get_process_delta_time() * 2.4)
