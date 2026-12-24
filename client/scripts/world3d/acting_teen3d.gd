extends "res://scripts/world3d/acting3d.gd"
## 少年时的表演。同样几出戏、同样的时间表，只换关键姿势：身子没长开、坐不住，高兴不高兴都摆在脸上。
## 青年小满插着兜装没事，少年小满挺着胸、手抱在脑后；青年阿蘅叉着腰，少年阿蘅背着手、脚尖点着地。
## 没有改写的姿势都接着用青年的，只是从少年的站姿上长出来（_from）。


# ======================================================================
# 小满：运动服，两只手插在上衣兜里，肚子往前挺，下巴抬着，脚分得开
# ======================================================================

## 小满：一只手插兜，一只手拽着书包带，人往后靠，一条腿撑着，另一条老远地伸出去
func _qing_slouch() -> Dictionary:
	return {
		"hips": Vector3(-0.12, 0.10, -0.17), "spine": Vector3(-0.08, -0.02, 0.05), "chest": Vector3(0.05, -0.12, 0.02), "neck": Vector3(0.05, -0.08, 0.02), "head": Vector3(0.02, -0.14, 0.05),
		"x": -0.030, "z": 0.046, "ft_r": [0.30, 0.0, -0.015, 0.0, 0.24], "ft_l": [2.10, 0.0, 0.060, 0.0, 0.62],
		"cl_l": Vector3(0, -0.02, 0.16), "cl_r": Vector3(0, -0.04, 0.02), "arm_l": _strap(), "arm_r": _pocket(),
		"face": {"smile": 0.30, "smirk": 0.20, "brow_up": 0.20}, "look": Vector2(-0.22, 0.06)}


## 左手拽着左肩窝前头那截书包带，胳膊肘支出去（带子跟着手绷起来：carry3d.gd 的 GRIP）。没背书包就两手都插兜
func _strap() -> Dictionary:
	if f.bag == null or not f.bag.out():
		return _pocket()
	var hip: float = f._spec.hip_half
	return {"on": "chest", "at": Vector3(hip * 0.84, float(f._spec.torso) * 0.05, hip * 1.00), "fd": Vector3(-0.80, 0.58, 0.15), "pn": Vector3(-0.45, 0.0, -0.90), "pl": Vector3(1.0, -0.75, -0.10), "point": "grip", "grip": "fist"}


## 待机头一段：两手往脑后一抱，仰着头看天，身子往后抻
func _qing_fringe() -> Dictionary:
	return _from("slouch", {
		"hips": Vector3(-0.08, 0.08, -0.11), "spine": Vector3(-0.10, -0.02, 0.10), "chest": Vector3(-0.06, -0.10, 0.09), "neck": Vector3(0.00, -0.06, -0.02), "head": Vector3(-0.08, -0.10, -0.06),
		"cl_l": Vector3(0, 0.10, 0.22), "cl_r": Vector3(0, 0.10, 0.22), "arm_l": _nape(0.0), "arm_r": _nape(0.030),
		"face": {"smile": 0.25, "brow_up": 0.45, "squint": 0.15, "round": 0.25}, "look": Vector2(-0.10, 0.60)})


func _nape(up: float) -> Dictionary:
	return {"on": "head", "at": Vector3(0.26, 0.02 + up * 4.0, -1.02 - up), "fd": Vector3(-0.90, 0.34, -0.10), "pn": Vector3(-0.1, 0.0, 1.0), "pl": Vector3(1.0, 0.30, -0.15), "point": "palm", "grip": "drape"}


## 第二段：往街那头瞧，前脚的脚尖在地上磕两下
func _qing_street() -> Dictionary:
	return _from("slouch", {
		"hips": Vector3(-0.05, -0.04, 0.09), "spine": Vector3(-0.06, 0.06, -0.07), "chest": Vector3(0.06, 0.10, -0.07), "neck": Vector3(-0.03, 0.20, 0.03), "head": Vector3(-0.04, 0.24, 0.05),
		"x": 0.022, "z": 0.040, "ft_r": [0.95, 0.0, -0.070, 0.85, 0.10], "ft_l": [0.50, 0.0, 0.0, 0.0, 0.26],
		"face": {"smile": 0.15, "brow_up": 0.45, "wide": 0.15}, "look": Vector2(0.35, 0.10)})


## 打招呼：老远就举起胳膊使劲摇，人都踮起来了
func _qing_yo_down() -> Dictionary:
	return _from("slouch", {
		"drop": 0.050, "chest": Vector3(0.16, -0.12, 0.06), "head": Vector3(0.02, -0.12, 0.0),
		"arm_r": {"sh": Vector3(0.15, 0.10, 0.35), "el": Vector3(-1.30, 0, 0.05), "hand": Vector3(0, 0.3, 0), "grip": "relax"},
		"face": {"smile": 0.4, "brow_up": 0.7, "wide": 0.4}, "look": Vector2(-0.26, 0.06)})


func _qing_yo() -> Dictionary:
	return _from("slouch", {
		"hips": Vector3(-0.04, 0.10, 0.08), "spine": Vector3(-0.08, -0.04, 0.10), "chest": Vector3(-0.06, -0.12, 0.11), "neck": Vector3(-0.02, -0.10, -0.04), "head": Vector3(-0.06, -0.14, -0.14),
		"x": 0.012, "z": 0.030, "ft_r": [0.80, 0.0, -0.020, 0.42, 0.20], "ft_l": [0.90, 0.0, 0.015, 0.36, 0.24], "cl_r": Vector3(0, 0.0, 0.24),
		"arm_r": {"sh": Vector3(-0.25, 0.20, 2.55), "el": Vector3(-0.30, 0, 0.25), "hand": Vector3(0, 1.25, 0), "grip": "open"},
		"face": {"smile": 1.0, "open": 0.65, "happy": 0.30, "brow_up": 0.7}, "look": Vector2(-0.26, 0.04)})


func _qing_yo_flick() -> Dictionary:
	return _key("yo")


## 高兴：蹲一下，蹦起来，拳头往天上捅
func _qing_yes_down() -> Dictionary:
	var fist := {"sh": Vector3(0.50, 0.0, 0.25), "el": Vector3(-0.90, 0, 0), "hand": Vector3.ZERO, "grip": "fist"}
	return _from("slouch", {
		"drop": 0.16, "hips": Vector3(0.12, 0.08, 0.0), "spine": Vector3(0.10, 0.0, 0.0), "chest": Vector3(0.12, -0.06, 0.0), "neck": Vector3(-0.10, -0.10, 0), "head": Vector3(-0.12, -0.12, 0),
		"x": 0.0, "z": 0.02, "ft_r": [0.75, 0.0, -0.01, 0.0, 0.15], "ft_l": [0.75, 0.0, 0.01, 0.0, 0.15], "arm_l": fist, "arm_r": fist.duplicate(),
		"face": {"smile": 0.5, "brow_up": 0.8, "wide": 0.5}, "look": Vector2(-0.24, 0.06)})


func _qing_yes() -> Dictionary:
	return _from("yes_down", {
		"drop": 0.0, "hips": Vector3(-0.06, 0.12, -0.06), "spine": Vector3(-0.10, -0.06, 0.08), "chest": Vector3(-0.08, -0.14, 0.10), "neck": Vector3(-0.02, -0.08, -0.02), "head": Vector3(-0.08, -0.10, -0.08),
		"ft_r": [0.55, 0.0, -0.045, 0.55, 0.10], "ft_l": [0.95, 0.0, 0.050, 0.10, 0.30], "cl_r": Vector3(0, 0, 0.26),
		"arm_r": {"sh": Vector3(-0.20, 0.15, 2.70), "el": Vector3(-0.35, 0, 0.1), "hand": Vector3(0.1, 0.6, 0), "grip": "fist"},
		"arm_l": {"on": "chest", "at": Vector3(0.195, 0.020, 0.16), "fd": Vector3(-0.15, 0.95, 0.20), "pn": Vector3(-0.55, 0.1, -0.85), "pl": Vector3(0.6, -1.0, -0.4), "point": "grip", "grip": "fist"},
		"face": {"smile": 1.0, "open": 0.80, "happy": 0.55, "brow_up": 0.8}, "look": Vector2(-0.26, 0.10)})


## 笑：不捂嘴，抱着肚子弯下去，脸仰着
func _qing_ha() -> Dictionary:
	var hip: float = f._spec.hip_half
	return _from("slouch", {
		"hips": Vector3(0.16, 0.10, -0.08), "spine": Vector3(0.20, -0.04, 0.08), "chest": Vector3(0.20, -0.06, 0.08), "neck": Vector3(-0.12, -0.08, 0.0), "head": Vector3(-0.16, -0.10, -0.10), "drop": 0.06, "z": -0.005,
		"cl_l": Vector3(0, -0.10, 0.10), "cl_r": Vector3(0, -0.10, 0.10),
		"arm_l": {"on": "hips", "at": Vector3(-0.010, 0.135 * f.height, hip + 0.055), "fd": Vector3(-0.92, 0.10, 0.10), "pn": Vector3(0.0, 0.0, -1.0), "pl": Vector3(1.0, -0.5, -0.1), "point": "palm", "grip": "drape"},
		"arm_r": {"on": "hips", "at": Vector3(0.030, 0.105 * f.height, hip + 0.080), "fd": Vector3(-0.92, 0.05, 0.10), "pn": Vector3(0.0, 0.0, -1.0), "pl": Vector3(1.0, -0.5, -0.1), "point": "palm", "grip": "drape"},
		"face": {"smile": 1.0, "open": 0.90, "happy": 1.0, "brow_up": 0.5}, "look": Vector2(-0.2, 0.0)})


## 生气：胳膊一抱，脸扭到一边，嘴噘着
func _qing_mad() -> Dictionary:
	var hip: float = f._spec.hip_half
	var tor: float = f._spec.torso
	return _from("slouch", {
		"hips": Vector3(-0.04, 0.18, -0.09), "spine": Vector3(-0.06, 0.10, 0.08), "chest": Vector3(0.02, 0.08, 0.06), "neck": Vector3(0.0, 0.06, 0.02), "head": Vector3(-0.04, 0.10, 0.08),
		"cl_l": Vector3(0, -0.06, 0.14), "cl_r": Vector3(0, -0.06, 0.14),
		"arm_r": {"on": "chest", "at": Vector3(-hip * 0.72, tor * 0.00, hip * 1.00), "fd": Vector3(-0.90, 0.32, -0.25), "pn": Vector3(-0.2, -0.1, -1.0), "pl": Vector3(1.0, -0.9, 0.35), "point": "palm", "grip": "drape"},
		"arm_l": {"on": "chest", "at": Vector3(-hip * 0.62, tor * 0.03, hip * 0.70), "fd": Vector3(-0.95, 0.15, -0.35), "pn": Vector3(0.0, 0.1, -1.0), "pl": Vector3(1.0, -0.9, 0.35), "point": "palm", "grip": "flat"},
		"face": {"smile": -0.6, "brow_knit": 0.95, "puff": 0.6}, "look": Vector2(-0.55, 0.05)})


# ======================================================================
# 阿蘅：马尾，背着手，一条腿站着，另一只脚的脚尖点在后头
# ======================================================================

## 阿蘅：两手背在后头，上身从腰往前探着，下巴抬起来看人；重心在前脚，后脚尖点地
func _mei_pop() -> Dictionary:
	var back := _clasp_back()
	return {
		"hips": Vector3(0.13, 0.12, -0.17), "spine": Vector3(0.01, -0.04, 0.05), "chest": Vector3(0.00, -0.12, 0.02), "neck": Vector3(-0.13, -0.10, 0.02), "head": Vector3(-0.06, -0.14, 0.02),
		"x": -0.030, "z": 0.018, "ft_r": [0.28, 0.0, 0.020, 0.0, 0.10], "ft_l": [0.95, 0.0, -0.050, 0.62, 0.30],
		"cl_l": Vector3(0, 0.14, 0.02), "cl_r": Vector3(0, 0.14, 0.02), "arm_l": back, "arm_r": back.duplicate(),
		"face": {"smile": 0.65, "brow_up": 0.35}, "look": Vector2(-0.24, 0.05)}


func _clasp_back() -> Dictionary:
	var hip: float = f._spec.hip_half
	var H: float = f.height
	return {"on": "hips", "at": Vector3(0.010 * H, 0.000 * H, -(hip + 0.034 * H)), "fd": Vector3(-0.45, -0.85, 0.05), "pn": Vector3(-0.3, 0.1, -1.0), "pl": Vector3(0.8, 0.0, -0.8), "point": "palm", "grip": "hold"}


## 待机头一段：两只手绕到脑后，把马尾紧一紧
func _mei_tuck() -> Dictionary:
	var hold := {"on": "head", "at": Vector3(0.20, 0.45, -1.20), "fd": Vector3(-0.55, 0.45, -0.70), "pn": Vector3(-0.85, 0.0, 0.5), "pl": Vector3(1.0, 0.10, 0.10), "point": "tips", "grip": "pinch"}
	return _from("pop", {
		"spine": Vector3(-0.08, -0.03, 0.11), "chest": Vector3(-0.06, -0.08, 0.07), "neck": Vector3(0.06, -0.06, 0.0), "head": Vector3(0.10, -0.08, 0.05),
		"cl_l": Vector3(0, 0.05, 0.22), "cl_r": Vector3(0, 0.05, 0.22), "arm_l": hold, "arm_r": hold.duplicate(),
		"face": {"smile": 0.20, "brow_up": 0.20, "round": 0.2}, "look": Vector2(0.05, -0.30)})


## 打招呼：两只手举在脸边上，小幅度地摆，脚跟踮着
func _mei_hi_down() -> Dictionary:
	return _from("pop", {
		"drop": 0.045, "hips": Vector3(0.06, 0.10, -0.06), "spine": Vector3(0.05, -0.02, 0.05), "chest": Vector3(0.08, -0.10, 0.03), "head": Vector3(-0.02, -0.12, 0.02),
		"ft_l": [0.45, 0.0, 0.0, 0.0, 0.05], "face": {"smile": 0.6, "brow_up": 0.8, "wide": 0.5}, "look": Vector2(-0.26, 0.06)})


func _mei_hi() -> Dictionary:
	var palm := {"on": "head", "at": Vector3(1.55, -0.75, 0.95), "fd": Vector3(0.15, 0.98, 0.10), "pn": Vector3(-0.15, 0.0, 1.0), "pl": Vector3(0.55, -1.0, 0.0), "point": "palm", "grip": "open"}
	return _from("pop", {
		"hips": Vector3(0.02, 0.12, -0.09), "spine": Vector3(-0.04, -0.04, 0.10), "chest": Vector3(-0.02, -0.12, 0.08), "neck": Vector3(0.0, -0.10, -0.04), "head": Vector3(-0.03, -0.12, -0.16),
		"ft_r": [0.40, 0.0, 0.010, 0.36, 0.05], "ft_l": [0.45, 0.0, -0.010, 0.40, 0.05], "cl_l": Vector3(0, 0, 0.12), "cl_r": Vector3(0, 0, 0.12), "arm_l": palm, "arm_r": palm.duplicate(),
		"face": {"smile": 1.0, "open": 0.45, "happy": 0.75, "brow_up": 0.6}, "look": Vector2(-0.24, 0.05)})


## 赌气：两只拳头直直地杵在身子两边，身子往前顶，腮帮子鼓得老高
func _mei_mad() -> Dictionary:
	var fist := {"sh": Vector3(0.30, 0.0, 0.26), "el": Vector3(-0.10, 0, 0), "hand": Vector3(0.12, -0.2, 0), "grip": "fist"}
	return _from("pop", {
		"hips": Vector3(0.10, 0.10, -0.03), "spine": Vector3(0.06, -0.02, 0.03), "chest": Vector3(-0.02, -0.08, 0.02), "neck": Vector3(-0.04, -0.10, 0.0), "head": Vector3(-0.04, -0.14, 0.05),
		"x": 0.0, "z": 0.0, "ft_r": [0.65, 0.0, -0.01, 0.0, -0.10], "ft_l": [0.70, 0.0, 0.020, 0.0, -0.12],
		"cl_l": Vector3(0, 0, 0.20), "cl_r": Vector3(0, 0, 0.20), "arm_l": fist, "arm_r": fist.duplicate(),
		"face": {"smile": -0.5, "brow_knit": 0.95, "puff": 1.0, "flush": 0.35}, "look": Vector2(-0.24, 0.02)})


# ======================================================================
# 停住时还在动的那一层
# ======================================================================

func _live_idle(p: Dictionary, t: float, dir: int) -> void:
	var s := sin(f._t * 1.2 + f._seed)
	f._add(p, "hips", Vector3(0, 0, 0.012 * s))
	f._add(p, "spine", Vector3(0, 0.014 * s, -0.014 * s))
	f._add(p, "head", Vector3(0.012 * sin(f._t * 0.8), 0.020 * sin(f._t * 0.55 + 1.0), 0))
	if f.role == "qing" and t > 11.2 and t < 14.0:
		# 脚尖磕地，两下一停
		var u := fmod(t - 11.2, 1.4)
		p.kn_r = p.get("kn_r", Vector3.ZERO)
		var n := _side("r", dir)
		var knock := (absf(sin(u * 9.0)) if u < 0.7 else 0.0) * 0.10
		p["kn_" + n] = (p["kn_" + n] as Vector3) + Vector3(knock, 0, 0)
	if f.role == "mei" and t > 9.8 and t < 13.2:
		p.y = float(p.y) + 0.008 * f.height * maxf(0.0, sin((t - 9.8) * 4.2))


func _live_wave(p: Dictionary, t: float, dir: int) -> void:
	var on := smoothstep(0.26, 0.40, t) * (1.0 - 0.4 * smoothstep(0.9, 1.7, t))
	if f.role == "qing":
		# 整条胳膊从肩膀上抡，身子跟着晃
		var n := _side("r", dir)
		var sg := 1.0 if n == "l" else -1.0
		p["sh_" + n] += Vector3(0, 0, sg * 0.24 * on * sin((t - 0.30) * 11.5))
		p["el_" + n] += Vector3(0, 0, sg * 0.30 * on * sin((t - 0.30) * 11.5 - 0.7))
		p["hand_" + n] += Vector3(0, 0, -sg * 0.35 * on * sin((t - 0.30) * 11.5 - 1.5))
		f._add(p, "chest", Vector3(0, 0, 0.035 * dir * on * sin((t - 0.30) * 11.5 + 0.4)))
		return
	for n: String in ["l", "r"]:
		var sg := 1.0 if n == "l" else -1.0
		if p.has("ik_fd_" + n):
			var w := on * sin((t - 0.30) * 16.0)
			p["ik_fd_" + n] = ((p["ik_fd_" + n] as Vector3) + Vector3(sg * 0.42 * w, 0, 0)).normalized()
			p["ik_at_" + n] += Vector3(sg * 0.010 * f.height * w, 0, 0)
	f._add(p, "head", Vector3(0, 0, 0.04 * dir * on * sin((t - 0.30) * 8.0)))


func _live_mad(p: Dictionary, t: float, dir: int) -> void:
	if f.role == "mei":
		# 气得一跺脚，肩膀跟着一颤
		var stomp := _span(t, 0.62, 0.72, 0.76, 0.82)
		var n := _side("l", dir)
		p["th_" + n] = (p.get("th_" + n, Vector3.ZERO) as Vector3) + Vector3(-0.40 * stomp, 0, 0)
		p["kn_" + n] = (p.get("kn_" + n, Vector3.ZERO) as Vector3) + Vector3(0.62 * stomp, 0, 0)
		f._add(p, "head", Vector3(0.05 * _span(t, 0.80, 0.84, 0.86, 1.05), 0, 0))
