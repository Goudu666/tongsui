extends "res://scripts/world3d/acting3d.gd"
## 中年时的表演。身子沉了，动作收着：高兴了拍手不蹦，招呼打一半就放下，腰酸了要往后仰一仰。
## 小满一手插兜站着；阿蘅一只手搭着另一条胳膊。没有改写的姿势接着用青年的，从中年的站姿上长出来（_from）。

const MINE := {
	"mei_joy": [[0.0, 0.0, "pop", "ease"], [0.0, 0.18, "hop_down", "in"], [0.20, 0.24, "hop_end", "back"]],
	"qing_joy": [[0.0, 0.0, "slouch", "ease"], [0.0, 0.18, "yes_down", "in"], [0.20, 0.20, "yes", "back"]],
}


func _init(figure: Node3D) -> void:
	super(figure)
	pace = 0.86


func _plays(key: String) -> Array:
	return MINE.get(key, PLAYS[key])


# ======================================================================
# 小满：重心往后坐，一只手插裤兜，另一只手垂着；肩膀放平了，不再歪着站
# ======================================================================

## 小满：两脚一般宽地站着，腰杆是直的，肚子微微往前；近处那只手垂着（出门拎着包），另一只手揣兜里
func _qing_slouch() -> Dictionary:
	return {
		"hips": Vector3(-0.08, 0.06, 0.10), "spine": Vector3(-0.08, -0.02, -0.09), "chest": Vector3(0.02, -0.08, -0.07), "neck": Vector3(0.02, -0.08, 0.02), "head": Vector3(0.00, -0.12, 0.05),
		"x": 0.020, "z": 0.046, "ft_r": [0.72, 0.0, -0.012, 0.0, 0.26], "ft_l": [0.80, 0.0, 0.055, 0.0, 0.34],
		"cl_l": Vector3(0, -0.02, 0.06), "cl_r": Vector3(0, -0.02, 0.0), "arm_l": _pocket(), "arm_r": {"sh": Vector3(0.04, 0.10, 0.25), "el": Vector3(-0.18, 0, -0.05), "hand": Vector3(-0.10, -0.25, -0.05), "grip": "hold"},
		"face": {"smile": 0.38, "brow_up": 0.15}, "look": Vector2(-0.22, 0.04)}


## 待机头一段：腰酸，两只手撑着后腰往后仰一仰，眼睛眯上
func _qing_fringe() -> Dictionary:
	var prop_ := _on_waist()
	return _from("slouch", {
		"hips": Vector3(-0.16, 0.06, -0.02), "spine": Vector3(-0.16, -0.01, 0.02), "chest": Vector3(-0.10, -0.06, 0.01), "neck": Vector3(-0.02, -0.05, 0.0), "head": Vector3(-0.06, -0.06, 0.0),
		"x": 0.0, "z": 0.055, "ft_r": [1.00, 0.0, 0.0, 0.0, 0.30], "ft_l": [1.05, 0.0, 0.010, 0.0, 0.34],
		"cl_l": Vector3(0, 0.10, 0.10), "cl_r": Vector3(0, 0.10, 0.10), "arm_l": prop_, "arm_r": prop_.duplicate(),
		"face": {"smile": -0.05, "brow_knit": 0.25, "brow_up": 0.35, "blink": 0.85, "round": 0.4, "open": 0.12}, "look": Vector2(0.0, 0.10)})


func _on_waist() -> Dictionary:
	var hip: float = f._spec.hip_half
	return {"on": "hips", "at": Vector3(hip * 0.75, 0.050 * f.height, -(hip * 0.72 + 0.014 * f.height)), "fd": Vector3(-0.50, -0.80, -0.25), "pn": Vector3(-0.15, 0.1, 1.0), "pl": Vector3(1.0, 0.10, -0.55), "point": "palm", "grip": "drape"}


## 第二段：手搭凉棚，往街那头望一眼谁来了
func _qing_street() -> Dictionary:
	return _from("slouch", {
		"hips": Vector3(-0.02, -0.02, 0.06), "spine": Vector3(-0.02, 0.05, -0.05), "chest": Vector3(0.04, 0.08, -0.04), "neck": Vector3(0.04, 0.16, 0.02), "head": Vector3(-0.02, 0.18, 0.02), "x": 0.016, "z": 0.022,
		"cl_l": Vector3(0, -0.02, 0.18), "arm_l": _shade(), "face": {"smile": 0.10, "squint": 0.55, "brow_knit": 0.20, "brow_up": 0.1}, "look": Vector2(0.35, 0.05)})


func _shade() -> Dictionary:
	return {"on": "head", "at": Vector3(0.62, 0.42, 1.10), "fd": Vector3(-0.88, 0.28, 0.12), "pn": Vector3(0.05, -0.90, -0.35), "pl": Vector3(1.0, -0.55, 0.25), "point": "palm", "grip": "flat"}


## 打招呼：手举到耳朵边上就停住，掌心朝外晃两下，头跟着点
func _qing_yo_down() -> Dictionary:
	return _from("slouch", {
		"drop": 0.015, "chest": Vector3(0.10, -0.10, 0.05), "head": Vector3(0.02, -0.12, 0.0),
		"arm_r": {"sh": Vector3(0.0, 0.10, 0.30), "el": Vector3(-1.10, 0, 0.05), "hand": Vector3(0, 0.3, 0), "grip": "relax"}, "face": {"smile": 0.4, "brow_up": 0.6, "wide": 0.2}})


func _qing_yo() -> Dictionary:
	return _from("slouch", {
		"spine": Vector3(-0.05, -0.02, 0.07), "chest": Vector3(0.02, -0.12, 0.06), "neck": Vector3(0.02, -0.10, -0.03), "head": Vector3(0.03, -0.14, -0.08), "cl_r": Vector3(0, 0, 0.12),
		"arm_r": {"sh": Vector3(-0.30, 0.10, 1.15), "el": Vector3(-1.45, 0, 0.35), "hand": Vector3(-0.05, 1.10, 0), "grip": "open"},
		"face": {"smile": 0.85, "open": 0.30, "happy": 0.35, "brow_up": 0.5}, "look": Vector2(-0.25, 0.04)})


## 高兴：两手一分，「啪」地拍在一块，接着拍
func _qing_yes_down() -> Dictionary:
	var wide := _clap(0.13)
	return _from("slouch", {"drop": 0.030, "hips": Vector3(0.02, 0.08, 0.0), "chest": Vector3(-0.02, -0.08, 0.0), "head": Vector3(-0.04, -0.12, 0.0), "arm_l": wide, "arm_r": wide.duplicate(),
		"face": {"smile": 0.6, "brow_up": 0.8, "wide": 0.4, "open": 0.25}})


func _qing_yes() -> Dictionary:
	var shut := _clap(0.0)
	return _from("slouch", {
		"hips": Vector3(-0.08, 0.10, -0.06), "spine": Vector3(-0.08, -0.04, 0.07), "chest": Vector3(-0.02, -0.12, 0.06), "neck": Vector3(0.0, -0.08, -0.02), "head": Vector3(-0.05, -0.12, -0.08), "arm_l": shut, "arm_r": shut.duplicate(),
		"cl_l": Vector3(0, -0.06, 0.08), "cl_r": Vector3(0, -0.06, 0.08), "face": {"smile": 1.0, "open": 0.60, "happy": 0.75, "brow_up": 0.6}, "look": Vector2(-0.24, 0.05)})


## 拍手的手：apart 是掌心离正中多远（米）
func _clap(apart: float) -> Dictionary:
	return {"on": "chest", "at": Vector3(0.012 + apart, -0.030, 0.265), "fd": Vector3(-0.12, 0.70, 0.70), "pn": Vector3(-1.0, 0.05, 0.05), "pl": Vector3(0.9, -1.0, -0.3), "point": "palm", "grip": "flat"}


## 笑：不弯腰，往后一仰，一只手拍着肚子
func _qing_ha() -> Dictionary:
	return _from("slouch", {
		"hips": Vector3(-0.12, 0.08, -0.05), "spine": Vector3(-0.12, -0.02, 0.06), "chest": Vector3(-0.06, -0.10, 0.05), "neck": Vector3(-0.04, -0.08, -0.02), "head": Vector3(-0.12, -0.10, -0.06), "z": 0.050,
		"cl_r": Vector3(0, -0.08, 0.10), "arm_r": _on_belly(0.040),
		"face": {"smile": 1.0, "open": 0.85, "happy": 1.0, "brow_up": 0.5}, "look": Vector2(-0.2, 0.0)})


func _on_belly(up: float) -> Dictionary:
	var hip: float = f._spec.hip_half
	return {"on": "hips", "at": Vector3(0.030, (0.075 + up) * f.height, hip + 0.040 * f.height), "fd": Vector3(-0.92, 0.10, 0.10), "pn": Vector3(0.0, 0.0, -1.0), "pl": Vector3(1.0, -0.5, -0.1), "point": "palm", "grip": "drape"}


## 生气：两只手往腰上一叉，下巴顶出去
func _qing_mad() -> Dictionary:
	var akimbo := _hip_hand()
	return _from("slouch", {
		"hips": Vector3(-0.02, 0.10, -0.03), "spine": Vector3(-0.04, 0.0, 0.03), "chest": Vector3(0.10, -0.06, 0.02), "neck": Vector3(0.10, -0.08, 0.0), "head": Vector3(-0.02, -0.12, 0.04),
		"x": 0.0, "ft_r": [1.05, 0.0, -0.01, 0.0, 0.30], "ft_l": [1.10, 0.0, 0.020, 0.0, 0.36], "arm_l": akimbo, "arm_r": akimbo.duplicate(), "cl_l": Vector3(0, 0, 0.12), "cl_r": Vector3(0, 0, 0.12),
		"face": {"smile": -0.65, "brow_knit": 1.0, "squint": 0.25}, "look": Vector2(-0.26, 0.04)})


## 难过：手掌抹着脑门，肩膀塌着
func _qing_sad() -> Dictionary:
	return _from("slouch", {
		"spine": Vector3(0.02, 0.02, 0.05), "chest": Vector3(0.26, 0.02, 0.04), "neck": Vector3(0.12, 0.00, 0.04), "head": Vector3(0.12, 0.00, 0.08), "z": 0.024, "drop": 0.012, "cl_l": Vector3(0, -0.16, 0.04), "cl_r": Vector3(0, -0.18, -0.06),
		"arm_l": {"on": "head", "at": Vector3(0.18, 0.46, 1.16), "fd": Vector3(-0.80, 0.55, -0.05), "pn": Vector3(-0.05, 0.0, -1.0), "pl": Vector3(0.8, -1.0, 0.25), "point": "palm", "grip": "drape"},
		"face": {"smile": -0.70, "brow_up": 0.6, "brow_knit": 0.35, "blink": 0.80}, "look": Vector2(0.05, -0.50)})


func _qing_say_far() -> Dictionary:
	return _from("say_open", {
		"hips": Vector3(-0.04, -0.02, 0.06), "head": Vector3(-0.02, 0.02, 0.05),
		"arm_l": {"on": "chest", "at": Vector3(0.290, 0.030, 0.170), "fd": Vector3(0.70, 0.60, 0.30), "pn": Vector3(0.10, 0.40, 0.90), "pl": Vector3(0.50, -1.0, -0.35), "point": "palm", "grip": "relax"},
		"face": {"smile": 0.20, "brow_up": 0.50}, "look": Vector2(0.05, 0.10)})


# ======================================================================
# 阿蘅：站得还是挺，一只手搭在另一条胳膊肘上；胯不顶那么开
# ======================================================================

## 阿蘅：包挎在臂弯里，小臂平端着，另一只手搭在胯上；胯往挎包那边歪，头往回找，另一条腿伸出去
func _mei_pop() -> Dictionary:
	var hip: float = f._spec.hip_half
	return {
		"hips": Vector3(0.00, 0.12, -0.17), "spine": Vector3(-0.06, -0.03, 0.14), "chest": Vector3(-0.02, -0.12, 0.10), "neck": Vector3(0.03, -0.10, -0.03), "head": Vector3(-0.01, -0.14, -0.11),
		"x": -0.030, "z": 0.030, "ft_r": [0.32, 0.0, -0.010, 0.0, 0.14], "ft_l": [1.45, 0.0, 0.060, 0.0, 0.50],
		"cl_l": Vector3(0, -0.02, 0.0), "cl_r": Vector3(0, -0.04, 0.08),
		"arm_l": {"sh": Vector3(0.00, 0.10, 0.13), "el": Vector3(-0.30, 0, -0.02), "hand": Vector3(-0.15, -0.35, 0.10), "grip": "soft"},
		"arm_r": {"on": "chest", "at": Vector3(hip * 1.55, -float(f._spec.torso) * 0.02, hip * 0.95 + 0.075), "fd": Vector3(0.15, 0.45, 0.88), "pn": Vector3(-0.95, 0.2, 0.0), "pl": Vector3(0.75, -1.0, -0.35), "point": "wrist", "grip": "soft"},
		"face": {"smile": 0.55, "brow_up": 0.20}, "look": Vector2(-0.24, 0.04)}


## 第二段：捶腰，头往后仰着松一口气
func _mei_peek() -> Dictionary:
	var fist := _on_waist()
	fist.grip = "fist"
	return _from("pop", {
		"hips": Vector3(-0.10, 0.08, -0.04), "spine": Vector3(-0.12, -0.02, 0.05), "chest": Vector3(-0.06, -0.08, 0.04), "neck": Vector3(-0.01, -0.08, 0.0), "head": Vector3(-0.03, -0.10, 0.04), "x": -0.010, "z": 0.045,
		"cl_r": Vector3(0, 0.12, 0.10), "arm_r": fist, "arm_l": HANG,
		"face": {"smile": 0.10, "brow_up": 0.45, "blink": 0.55, "round": 0.35, "open": 0.10}, "look": Vector2(-0.05, 0.12)})


func _mei_hear() -> Dictionary:
	return _from("pop", {"chest": Vector3(0.03, -0.10, 0.07), "head": Vector3(0.02, -0.08, -0.16), "face": {"smile": 0.60, "brow_up": 0.45}})


## 打招呼：手举到肩膀那么高，往自己这边招两下，「过来过来」
func _mei_hi_down() -> Dictionary:
	return _from("pop", {"drop": 0.015, "chest": Vector3(0.05, -0.10, 0.05), "head": Vector3(0.0, -0.14, 0.0), "arm_r": {"sh": Vector3(0.0, 0.10, 0.25), "el": Vector3(-1.10, 0, 0.05), "hand": Vector3(0, 0.3, 0), "grip": "relax"},
		"face": {"smile": 0.6, "brow_up": 0.7, "wide": 0.25}})


func _mei_hi() -> Dictionary:
	return _from("pop", {
		"chest": Vector3(-0.02, -0.14, 0.09), "neck": Vector3(0.02, -0.11, -0.04), "head": Vector3(-0.01, -0.15, -0.14), "cl_r": Vector3(0, 0, 0.10), "arm_l": HANG,
		"arm_r": {"sh": Vector3(-0.40, 0.10, 0.95), "el": Vector3(-1.45, 0, 0.35), "hand": Vector3(0.0, 1.00, 0), "grip": "open"},
		"face": {"smile": 0.95, "open": 0.35, "happy": 0.55, "brow_up": 0.5}, "look": Vector2(-0.25, 0.04)})


## 高兴：两只手在胸前一合，攥住了，肩膀提着
func _mei_hop_down() -> Dictionary:
	var wide := _clap(0.10)
	return _from("pop", {"drop": 0.030, "chest": Vector3(0.03, -0.10, 0.04), "head": Vector3(-0.02, -0.14, 0.0), "arm_l": wide, "arm_r": wide.duplicate(), "face": {"smile": 0.6, "brow_up": 0.9, "wide": 0.5, "open": 0.25}})


func _mei_hop_end() -> Dictionary:
	var held := {"on": "chest", "at": Vector3(0.008, 0.010, 0.205), "fd": Vector3(-0.62, 0.78, 0.10), "pn": Vector3(-0.80, -0.2, -0.45), "pl": Vector3(0.9, -1.0, -0.1), "point": "palm", "grip": "hold"}
	return _from("pop", {
		"hips": Vector3(0.0, 0.10, -0.10), "spine": Vector3(-0.07, -0.04, 0.10), "chest": Vector3(-0.03, -0.12, 0.08), "neck": Vector3(0.0, -0.10, -0.04), "head": Vector3(-0.03, -0.13, -0.15), "ft_r": [0.40, 0.0, -0.005, 0.12, 0.08], "ft_l": [0.55, 0.0, 0.020, 0.20, 0.10],
		"cl_l": Vector3(0, -0.04, 0.12), "cl_r": Vector3(0, -0.04, 0.12), "arm_l": held, "arm_r": held.duplicate(), "face": {"smile": 1.0, "open": 0.40, "happy": 0.90, "brow_up": 0.6}, "look": Vector2(-0.24, 0.05)})


func _mei_ha() -> Dictionary:
	return _from("pop", {
		"hips": Vector3(0.06, 0.10, -0.10), "spine": Vector3(0.06, -0.04, 0.09), "chest": Vector3(0.10, -0.10, 0.08), "neck": Vector3(-0.03, -0.09, -0.02), "head": Vector3(-0.03, -0.12, -0.12), "cl_l": Vector3(0, -0.06, 0.06), "cl_r": Vector3(0, -0.08, 0.10), "arm_l": _on_belly(0.030),
		"arm_r": {"on": "head", "at": Vector3(0.12, -1.00, 1.46), "fd": Vector3(-0.70, 0.70, 0.02), "pn": Vector3(-0.1, 0.1, -1.0), "pl": Vector3(0.7, -1.0, 0.1), "point": "palm", "grip": "drape"},
		"face": {"smile": 1.0, "open": 0.55, "happy": 1.0, "brow_up": 0.5}, "look": Vector2(-0.2, 0.0)})


## 生气：两手叉腰，头一偏，盯着你
func _mei_mad() -> Dictionary:
	var akimbo := _hip_hand()
	return _from("pop", {
		"hips": Vector3(0.0, 0.14, -0.13), "spine": Vector3(-0.05, -0.02, 0.11), "chest": Vector3(0.03, -0.12, 0.08), "neck": Vector3(0.07, -0.10, -0.02), "head": Vector3(-0.01, -0.15, -0.09), "arm_l": akimbo, "arm_r": akimbo.duplicate(), "cl_l": Vector3(0, 0, 0.12), "cl_r": Vector3(0, 0, 0.12),
		"ft_l": [1.05, 0.0, 0.070, 0.0, 0.45], "face": {"smile": -0.60, "brow_knit": 1.0, "squint": 0.20}, "look": Vector2(-0.26, 0.02)})


## 不好意思：手背贴着腮帮子，「哎呀说这个干吗」
func _mei_shy() -> Dictionary:
	return _from("pop", {
		"spine": Vector3(-0.04, 0.02, 0.10), "chest": Vector3(0.03, 0.02, 0.07), "neck": Vector3(0.05, -0.04, 0.02), "head": Vector3(0.05, -0.04, 0.12), "cl_l": Vector3(0, -0.04, 0.12),
		"arm_l": {"on": "head", "at": Vector3(0.80, -0.62, 0.62), "fd": Vector3(-0.10, 0.98, -0.12), "pn": Vector3(-0.95, 0.0, -0.25), "pl": Vector3(0.8, -1.0, 0.15), "point": "palm", "grip": "drape"},
		"face": {"smile": 0.75, "brow_up": 0.6, "flush": 0.75, "happy": 0.25}, "look": Vector2(-0.40, 0.10)})


# ======================================================================
# 停住时还在动的那一层
# ======================================================================

func _live_idle(p: Dictionary, t: float, dir: int) -> void:
	var s := sin(f._t * 0.8 + f._seed)
	f._add(p, "hips", Vector3(0, 0, 0.008 * s))
	f._add(p, "spine", Vector3(0, 0.010 * s, -0.010 * s))
	f._add(p, "head", Vector3(0.010 * sin(f._t * 0.5), 0.015 * sin(f._t * 0.37 + 1.0), 0))
	var n := _side("r", dir)
	if f.role == "mei" and t > 9.9 and t < 12.9 and p.has("ik_at_" + n):
		# 捶：离开半掌，落回去，两下一停
		var u := fmod(t - 9.9, 1.0)
		var off := absf(sin(u * TAU)) if u < 0.75 else 0.0
		p["ik_at_" + n] += Vector3(0, 0, -0.030 * f.height * off)


func _live_wave(p: Dictionary, t: float, dir: int) -> void:
	var n := _side("r", dir)
	var sg := 1.0 if n == "l" else -1.0
	var on := smoothstep(0.26, 0.40, t) * (1.0 - smoothstep(1.2, 1.6, t))
	if f.role == "mei":
		# 招：手指往回扒拉
		p["hand_" + n] += Vector3(0.55 * on * (0.5 + 0.5 * sin((t - 0.3) * 9.5)), 0, 0)
		f._add(p, "head", Vector3(0.05 * on * maxf(0.0, sin((t - 0.3) * 9.5)), 0, 0))
		return
	p["el_" + n] += Vector3(0, 0, sg * 0.20 * on * sin((t - 0.30) * 10.0))
	p["hand_" + n] += Vector3(0, 0, -sg * 0.30 * on * sin((t - 0.30) * 10.0 - 1.0))
	f._add(p, "head", Vector3(0.07 * on * maxf(0.0, sin((t - 0.35) * 6.5)), 0, 0))


## 高兴：小满拍手，一下一下拍实了；阿蘅攥着手颠两下
func _live_joy(p: Dictionary, t: float, dir: int) -> void:
	super(p, t, dir)
	if f.role == "qing":
		var gap := absf(sin((t - 0.40) * 9.0)) * smoothstep(0.42, 0.50, t)
		for n: String in ["l", "r"]:
			if p.has("ik_at_" + n):
				p["ik_at_" + n] += Vector3((1.0 if n == "l" else -1.0) * 0.060 * f.height * gap, 0, 0)
	else:
		p.y = float(p.get("y", 0.0)) + 0.006 * f.height * absf(sin(t * 8.0)) * exp(-maxf(0.0, t - 0.5) * 1.2)


## 生气：摇头，叹气
func _live_mad(p: Dictionary, t: float, dir: int) -> void:
	super(p, t, dir)
	f._add(p, "head", Vector3(0, 0.09 * sin((t - 0.7) * 7.0) * _span(t, 0.7, 0.8, 1.5, 1.8), 0))


## 手上有活时：活干熟了，身子稳；隔一阵转转脖子
func _rhythm(p: Dictionary, t: float, dir: int, on: float) -> void:
	var u := fmod(t, 9.0)
	var roll := _span(u, 6.2, 6.6, 7.9, 8.4)
	f._add(p, "neck", Vector3(0.06 * roll, 0, 0.13 * roll * sin((u - 6.2) * 3.2)))
	f._add(p, "head", Vector3(0, 0, (-0.03 if f.role == "qing" else -0.06) * dir))
	f._add(p, "chest", Vector3(0, 0, 0.012 * sin(t * 2.2) * on))
	f._add(p, "head", Vector3(0, 0, 0.035 * sin(t * 2.2 - 0.7) * on))


func _rhythm_face(p: Dictionary, _t: float, on: float) -> void:
	p.smile = clampf(maxf(float(p.smile), 0.20) + 0.10 * on, 0.0, 1.0)
	p.brow_up = maxf(float(p.get("brow_up", 0.0)), 0.20)
	p.brow_knit = float(p.get("brow_knit", 0.0)) * 0.6


## 过了半辈子，叫人逮着看也不躲了，眼睛挪开一下，还是笑
func _glance() -> Dictionary:
	var g := super()
	g.warm = maxf(float(g.warm), float(g.shy) * 0.8)
	g.shy = float(g.shy) * 0.25
	return g
