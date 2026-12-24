extends "res://scripts/world3d/acting_middle3d.gd"
## 老年时的表演。背弯了、步子碎了，什么都慢半拍，手举不过头；高兴了笑成一条缝。
## 小满背着手；阿蘅两只手叠在肚子上。没有改写的姿势接着用中年的，从老年的站姿上长出来（_from）。


func _init(figure: Node3D) -> void:
	super(figure)
	pace = 0.70


# ======================================================================
# 小满：背着手站着，膝盖打一点弯，脸往前探着看人
# ======================================================================

## 小满：背着手，腰往前弓，下巴探出去，膝盖松着弯一点，肘往两边支
func _qing_slouch() -> Dictionary:
	var back := _clasp_back()
	return {
		"hips": Vector3(0.08, 0.05, -0.04), "spine": Vector3(0.11, -0.02, 0.03), "chest": Vector3(0.13, -0.06, 0.03), "neck": Vector3(-0.10, -0.08, 0.0), "head": Vector3(-0.13, -0.10, -0.04),
		"x": -0.006, "z": 0.004, "drop": 0.035, "ft_r": [1.05, 0.0, -0.008, 0.0, 0.42], "ft_l": [1.30, 0.0, 0.022, 0.0, 0.52],
		"cl_l": Vector3(0, 0.12, 0.02), "cl_r": Vector3(0, 0.12, 0.02), "arm_l": back, "arm_r": back.duplicate(),
		"face": {"smile": 0.45, "brow_up": 0.25, "squint": 0.15}, "look": Vector2(-0.22, 0.04)}


func _clasp_back() -> Dictionary:
	var hip: float = f._spec.hip_half
	var H: float = f.height
	return {"on": "hips", "at": Vector3(0.010 * H, 0.012 * H, -(hip + 0.040 * H)), "fd": Vector3(-0.45, -0.85, 0.05), "pn": Vector3(-0.3, 0.1, -1.0), "pl": Vector3(0.8, 0.0, -0.8), "point": "palm", "grip": "hold"}


## 待机头一段：摸着下巴琢磨
func _qing_fringe() -> Dictionary:
	return _from("slouch", {
		"neck": Vector3(0.02, -0.06, 0.02), "head": Vector3(-0.02, -0.04, 0.07), "cl_r": Vector3(0, 0.0, 0.10),
		"arm_r": {"on": "head", "at": Vector3(0.10, -1.42, 1.02), "fd": Vector3(-0.45, 0.88, 0.05), "pn": Vector3(-0.35, 0.1, -0.95), "pl": Vector3(0.6, -1.0, 0.1), "point": "tips", "grip": "cup"},
		"face": {"smile": 0.15, "brow_up": 0.40, "squint": 0.35, "round": 0.2}, "look": Vector2(0.12, 0.22)})


func _qing_yo() -> Dictionary:
	return _from("slouch", {
		"spine": Vector3(0.02, -0.02, 0.05), "head": Vector3(-0.05, -0.12, -0.08), "cl_r": Vector3(0, 0, 0.08),
		"arm_r": {"sh": Vector3(-0.55, 0.10, 0.70), "el": Vector3(-1.55, 0, 0.30), "hand": Vector3(-0.05, 1.00, 0), "grip": "cup"},
		"face": {"smile": 0.95, "open": 0.35, "happy": 0.70, "brow_up": 0.5}, "look": Vector2(-0.25, 0.04)})


func _qing_ha() -> Dictionary:
	return _from("slouch", {
		"spine": Vector3(0.02, -0.02, 0.04), "chest": Vector3(0.04, -0.08, 0.04), "neck": Vector3(-0.04, -0.08, 0.0), "head": Vector3(-0.10, -0.10, -0.06), "cl_r": Vector3(0, -0.04, 0.10), "arm_r": _on_belly(0.040),
		"face": {"smile": 1.0, "open": 0.70, "happy": 1.0, "brow_up": 0.5}, "look": Vector2(-0.2, 0.0)})


## 生气：一只手还背着，另一只手伸出指头点着，「你呀你」
func _qing_mad() -> Dictionary:
	return _from("slouch", {"neck": Vector3(0.04, -0.08, 0.0), "head": Vector3(-0.02, -0.12, 0.04), "cl_r": Vector3(0, 0, 0.12), "arm_r": _wag(), "face": {"smile": -0.60, "brow_knit": 0.95, "squint": 0.25}, "look": Vector2(-0.26, 0.04)})


func _wag() -> Dictionary:
	return {"on": "chest", "at": Vector3(0.165, 0.010, 0.255), "fd": Vector3(-0.10, 0.72, 0.68), "pn": Vector3(-0.75, 0.0, 0.5), "pl": Vector3(0.7, -1.0, -0.2), "point": "palm", "grip": "point"}


func _qing_sad() -> Dictionary:
	return _from("slouch", {
		"spine": Vector3(0.08, 0.0, 0.03), "chest": Vector3(0.16, 0.0, 0.03), "neck": Vector3(0.06, 0.0, 0.02), "head": Vector3(0.10, 0.02, 0.06), "drop": 0.030, "face": {"smile": -0.65, "brow_up": 0.7, "brow_knit": 0.25, "blink": 0.35}, "look": Vector2(0.10, -0.55)})


# ======================================================================
# 阿蘅：两只手叠在肚子上，脚并着，头微微歪着听人说话
# ======================================================================

## 阿蘅：一只手托着后腰，另一只手垂着（出门拎着布兜）；后背拱着，肚子往前送，重心压在拎东西那边，膝盖松着
func _mei_pop() -> Dictionary:
	var hip: float = f._spec.hip_half
	return {
		"hips": Vector3(-0.07, 0.06, 0.13), "spine": Vector3(0.06, -0.02, -0.12), "chest": Vector3(0.17, -0.06, -0.11), "neck": Vector3(-0.03, -0.08, 0.02), "head": Vector3(-0.10, -0.10, 0.04),
		"x": 0.018, "z": 0.026, "drop": 0.028, "ft_r": [1.00, 0.0, 0.030, 0.0, 0.34], "ft_l": [0.60, 0.0, -0.010, 0.0, 0.22],
		"cl_l": Vector3(0, -0.04, -0.02), "cl_r": Vector3(0, 0.12, 0.05),
		"arm_l": {"sh": Vector3(-0.10, 0.10, 0.27), "el": Vector3(-0.20, 0, -0.05), "hand": Vector3(-0.10, -0.25, -0.05), "grip": "hold"},
		"arm_r": {"on": "hips", "at": Vector3(hip * 0.78, 0.070 * f.height, -(hip * 0.92 + 0.012 * f.height)), "fd": Vector3(-0.55, -0.80, 0.0), "pn": Vector3(0.0, 0.1, 1.0), "pl": Vector3(1.0, 0.1, -0.35), "point": "palm", "grip": "flat"},
		"face": {"smile": 0.65, "brow_up": 0.25, "happy": 0.10}, "look": Vector2(-0.24, 0.04)}


func _mei_hi() -> Dictionary:
	return _from("pop", {
		"head": Vector3(-0.04, -0.12, -0.13), "cl_r": Vector3(0, 0, 0.08), "arm_r": {"sh": Vector3(-0.60, 0.10, 0.62), "el": Vector3(-1.60, 0, 0.30), "hand": Vector3(0.0, 0.95, 0), "grip": "cup"},
		"face": {"smile": 1.0, "open": 0.35, "happy": 0.85, "brow_up": 0.5}, "look": Vector2(-0.25, 0.04)})


## 生气：手指头点着，另一只手还捂在肚子上
func _mei_mad() -> Dictionary:
	return _from("pop", {"neck": Vector3(0.05, -0.08, 0.0), "head": Vector3(0.0, -0.12, 0.05), "cl_r": Vector3(0, 0, 0.12), "arm_r": _wag(), "face": {"smile": -0.55, "brow_knit": 0.90, "squint": 0.20, "puff": 0.25}, "look": Vector2(-0.26, 0.02)})


## 难过：指头抹着眼角
func _mei_sad() -> Dictionary:
	return _from("pop", {
		"spine": Vector3(0.06, 0.0, 0.04), "chest": Vector3(0.14, 0.0, 0.03), "neck": Vector3(0.06, 0.0, 0.02), "head": Vector3(0.08, 0.02, 0.10), "drop": 0.026, "cl_r": Vector3(0, -0.06, 0.06),
		"arm_r": {"on": "head", "at": Vector3(0.40, 0.02, 1.12), "fd": Vector3(-0.50, 0.86, -0.05), "pn": Vector3(-0.30, 0.0, -0.95), "pl": Vector3(0.7, -1.0, 0.1), "point": "tips", "grip": "drape"},
		"face": {"smile": -0.70, "brow_up": 0.85, "brow_knit": 0.2, "blink": 0.55}, "look": Vector2(0.05, -0.50)})


# ======================================================================
# 停住时还在动的那一层
# ======================================================================

func _live_idle(p: Dictionary, t: float, dir: int) -> void:
	super(p, t, dir)
	# 站久了，头轻轻地点；摸下巴的手往下捋
	f._add(p, "head", Vector3(0.012 * sin(f._t * 2.1 + f._seed), 0, 0))
	var n := _side("r", dir)
	if f.role == "qing" and t > 4.7 and t < 6.6 and p.has("ik_at_" + n):
		p["ik_at_" + n] += Vector3(0, -0.012 * f.height * (0.5 - 0.5 * cos((t - 4.7) * 6.6)), 0)


## 指头一下一下点
func _live_mad(p: Dictionary, t: float, dir: int) -> void:
	var n := _side("r", dir)
	var on := smoothstep(0.45, 0.6, t) * (1.0 - smoothstep(1.7, 2.1, t))
	var tap := pow(absf(sin((t - 0.5) * 6.0)), 2.0) * on
	if p.has("ik_at_" + n):
		p["ik_at_" + n] += Vector3(0, -0.020 * f.height * tap, 0.018 * f.height * tap)
		p["ik_fd_" + n] = ((p["ik_fd_" + n] as Vector3) + Vector3(0, -0.45, 0.35) * tap).normalized()
	f._add(p, "head", Vector3(0.05 * tap, 0, 0))


## 手上有活时：头跟着慢慢点，嘴里念叨着
func _rhythm(p: Dictionary, t: float, dir: int, on: float) -> void:
	f._add(p, "head", Vector3(0.022 * sin(t * 1.7), 0, -0.04 * dir + 0.025 * sin(t * 1.1) * on))
	f._add(p, "chest", Vector3(0.010 * sin(t * 1.7 - 0.6), 0, 0))


func _rhythm_face(p: Dictionary, t: float, on: float) -> void:
	super(p, t, on)
	p.squint = maxf(float(p.get("squint", 0.0)), 0.18)
	p.open = maxf(float(p.get("open", 0.0)), 0.14 * on * absf(sin(t * 3.1)))


## 老两口：看就看了，不躲，两个人都笑
func _glance() -> Dictionary:
	var g := super()
	g.shy = 0.0
	return g
