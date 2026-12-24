extends "res://scripts/duet/duo_set.gd"
## 「头一回牵手」背后的夜路：河边那条步道（river3d.gd）。机位跟在两个人身后往前走，手伸得越近凑得越近；
## 牵上以后切到前头，从侧面慢慢绕到正面看脸。自己总在左边，伸右手；对门在右边，伸左手。

const GAP := 0.70              ## 两个人站开多远（米）
const PACE := 0.46             ## 一秒走多远
const X0 := 3.4                ## 从哪儿走起（后头是回楼下的石阶）
const X1 := 22.0               ## 走到这儿就黑一下、从头接着走（桥头前）
const Z := 0.2
const HAND_Y := 1.16           ## 手碰到手的高度

var walked := 0.0
var lit := false               ## 走在亮的灯底下
var reach := {"me": 0.0, "ta": 0.0}
var dying := false             ## 灯要坏不坏，一闪一闪的
var held := false
var held_t := 0.0
var pulse := 0.0               ## 捏一下：两只手往里收一收
var blink := 0.0               ## 换机位的那一下黑（台子照着画）
var _lit_k := 0.0
var _pool: OmniLight3D
var _me: Person
var _ta: Person


func _init(p_me := "qing", p_ta := "mei", p_season := "") -> void:
	var here := Vector3(X0, 1.2, Z)
	shot = {
		"set": "res://scripts/world3d/river3d.gd", "look": "young", "season": p_season if p_season != "" else "autumn", "minute": 1320.0, "night": 1.0,
		"figs": [
			{"name": "me", "role": p_me, "stage": "young", "season": p_season, "at": Vector3(X0, 0.0, Z - GAP / 2.0), "yaw": PI / 2.0},
			{"name": "ta", "role": p_ta, "stage": "young", "season": p_season, "at": Vector3(X0, 0.0, Z + GAP / 2.0), "yaw": PI / 2.0},
		],
		"cam_from": [here - Vector3(3, 0, 0), here], "cam_to": [here - Vector3(3, 0, 0), here],
		"fov": 34.0, "sun": Vector3(0.9, 0.25, -0.4), "key": Vector3(0.6, -0.6, -0.5), "lift": 0.0,
	}


func _build_set() -> void:
	super._build_set()
	_me = who.me
	_ta = who.ta
	for f: Person in [_me, _ta]:
		f.bag = null   # 吉他、布袋正挂在两只手中间，牵没牵上都看不见：这一路不带
		f.walking = true
		f.heading = 0.0
		f.speed = PACE / f.scale.x
	_ta.phase = 0.5
	_me.hand_side = -1.0
	_ta.hand_side = 1.0
	_pool = OmniLight3D.new()
	_pool.light_color = Color("#FFD9A0")
	_pool.omni_range = 5.5
	_pool.omni_attenuation = 0.8
	root3d.add_child(_pool)
	mood("walk")


## 两个人脸上：walk 各看各的路、shy 叫灯照见了、touch 蹭着了、hold 刚牵上谁也不看谁、glance 偷看一眼、door 到楼门口了
func mood(what: String, whose := "") -> void:
	# 头往对方那边是：自己往右（负），对门往左（正）
	for f: Person in [_me, _ta]:
		if whose != "" and f != who[whose]:
			continue
		var to := -1.0 if f == _me else 1.0
		match what:
			"walk":
				f.head_to = Vector3(0.05, -to * 0.12, 0.0)
				f.feel = {"smile": 0.35}
				f.gaze = null
			"shy":
				f.head_to = Vector3(0.12, -to * 0.6, 0.0)
				f.feel = {"smile": 0.2, "brow_up": 0.8, "flush": 0.8}
			"touch":
				f.head_to = Vector3(0.1, -to * 0.45, 0.0)
				f.feel = {"smile": 0.3, "brow_up": 1.0, "wide": 0.5, "flush": 1.0}
			"hold":
				f.head_to = Vector3(0.12, -to * 0.30, 0.0)
				f.feel = {"smile": 0.55, "brow_up": 0.5, "flush": 1.0}
				f.gaze = Vector2(-to * 0.5, -0.3)
			"glance":
				f.head_to = Vector3(0.02, to * 0.42, to * 0.05)
				f.feel = {"smile": 0.9, "happy": 0.35, "flush": 1.0}
				f.gaze = Vector2(to * 0.5, 0.0)


## 要坏的灯这会儿有几成亮
static func flicker(at: float) -> float:
	var k := sin(at * 23.0) + sin(at * 37.0 + 1.3) + sin(at * 7.1)
	return 0.25 if k > 1.2 else (0.6 if k > 0.55 else 1.0)


## 灯灭了：一下子全黑，不是慢慢暗下去
func pop() -> void:
	lit = false
	_lit_k = 0.0
	mood("touch")


## 牵上了：切到前头
func take() -> void:
	held = true
	held_t = 0.0
	blink = 1.0
	walked = 0.0
	mood("hold")


## 两只手碰上的那一点
func meet() -> Vector3:
	return Vector3(X0 + walked + 0.03, HAND_Y + (0.014 * sin(t * 4.0) if held else 0.0) - 0.02 * pulse, Z)


func _process(delta: float) -> void:
	walked += PACE * delta
	if X0 + walked > X1:
		walked = 0.0
		blink = 1.0
	blink = maxf(0.0, blink - delta * 2.2)
	pulse = maxf(0.0, pulse - delta * 3.0)
	if held:
		held_t += delta
	_lit_k = move_toward(_lit_k, 1.0 if lit or held else 0.0, delta * 2.6)
	_pool.light_energy = 2.2 * _lit_k * (0.6 if held else (flicker(t) if dying else 1.0))
	_pool.position = Vector3(X0 + walked + 0.5, 3.1, Z - 0.5)
	var m := meet()
	for f: Person in [_me, _ta]:
		var mine := f == _me
		f.position.x = X0 + walked
		f.phase = fmod(f.phase + PACE * delta / (f._stride_len() * f.scale.x), 1.0)
		var r: float = 1.0 if held else (reach.me if mine else reach.ta)
		var side := -1.0 if mine else 1.0
		# 0 垂在自己腿边，1 到两个人正当中，再多伸过去
		f.hand_to = m + Vector3(0.0, -0.06 * (1.0 - minf(r, 1.0)), side * lerpf(GAP * 0.5 - 0.12, 0.02, r))
		f.hand_w = lerpf(f.hand_w, 1.0 if held else smoothstep(0.05, 0.35, r), 1.0 - exp(-10.0 * delta))
		f.hand_grip = "hold" if held else ("relax" if r < 0.6 else "drape")
	super._process(delta)


func _place_camera(_u: float) -> void:
	var x := X0 + walked
	var from: Vector3
	var look: Vector3
	if held:
		# 前头：从 TA 那边的侧面慢慢绕到正面
		var k := smoothstep(0.0, 9.0, held_t)
		var a := lerpf(0.72, 0.12, k)
		var far := lerpf(3.1, 3.0, k)
		from = Vector3(x + cos(a) * far, lerpf(1.25, 1.62, k), Z + sin(a) * far)
		look = Vector3(x, lerpf(1.62, 1.68, k), Z)
		cam.fov = 36.0
	else:
		# 身后：手伸得越近，镜头越往两只手上凑
		var near := clampf((float(reach.me) + float(reach.ta)) / 2.0, 0.0, 1.0)
		near = near * near
		from = Vector3(x - lerpf(3.4, 2.1, near), lerpf(1.62, 1.35, near), Z + 0.12)
		look = Vector3(x + 0.6, lerpf(1.42, 1.14, near), Z)
		cam.fov = 36.0
	from += Vector3(0.0, sin(t * 1.8) * 0.010, sin(t * 0.9) * 0.014)
	cam.look_at_from_position(from, look, Vector3.UP)
