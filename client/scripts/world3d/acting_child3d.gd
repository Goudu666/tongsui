extends "res://scripts/world3d/acting_teen3d.gd"
## 童年时的表演。头大胳膊短，挺着肚子，站不住；高兴了整个人往上蹿，难过了揉着眼睛哭。
## 小满拽着书包带，拿袖子抹鼻子；阿蘅背着手晃。没有改写的姿势接着用少年的，从童年的站姿上长出来（_from）。

const MINE := {
	"qing_wave": [[0.0, 0.0, "slouch", "ease"], [0.0, 0.14, "yo_down", "in"], [0.15, 0.14, "yo", "back"], [0.44, 0.10, "yo_flick", "snap"], [0.62, 0.14, "yo", "back"]],
	"qing_joy": [[0.0, 0.0, "slouch", "ease"], [0.0, 0.14, "yes_down", "in"], [0.15, 0.13, "yes", "snap"], [0.42, 0.10, "yes_down", "snap"], [0.56, 0.13, "yes", "snap"], [0.82, 0.12, "yes_land", "snap"], [0.98, 0.25, "yes_end", "back"]],
}


func _init(figure: Node3D) -> void:
	super(figure)
	pace = 1.10


func _plays(key: String) -> Array:
	return MINE.get(key, PLAYS[key])


# ======================================================================
# 小满：肚子挺在前头，两脚撇着，一只手拽着书包带
# ======================================================================

## 小满：两条腿叉得开开的，肚子往前顶，一手揪着书包带，一手叉在腰上。涂黑了是个「大」字
func _qing_slouch() -> Dictionary:
	var hip: float = f._spec.hip_half
	return {
		"hips": Vector3(-0.16, 0.08, 0.05), "spine": Vector3(-0.12, -0.02, -0.03), "chest": Vector3(0.02, -0.08, -0.03), "neck": Vector3(0.04, -0.08, 0.0), "head": Vector3(-0.04, -0.12, -0.10),
		"x": 0.008, "z": 0.040, "ft_r": [1.75, 0.0, 0.020, 0.0, 0.50], "ft_l": [1.35, 0.0, -0.010, 0.0, 0.36],
		"cl_l": Vector3(0, -0.06, 0.08), "cl_r": Vector3(0, 0.0, 0.08), "arm_l": _strap(),
		"arm_r": {"on": "hips", "at": Vector3(hip * 1.06 + 0.004, 0.075 * f.height, hip * 0.10), "fd": Vector3(-0.35, -0.42, 0.85), "pn": Vector3(-1, -0.25, -0.2), "pl": Vector3(1.0, 0.0, -0.45), "point": "palm", "grip": "drape"},
		"face": {"smile": 0.55, "brow_up": 0.15}, "look": Vector2(-0.24, 0.10)}


## 书包带从左肩斜到右胯，左手就攥在胸口那一段
func _strap() -> Dictionary:
	var hip: float = f._spec.hip_half
	return {"on": "chest", "at": Vector3(hip * -0.17, 0.022 * f.height, hip * 0.98), "fd": Vector3(-0.55, 0.80, 0.05), "pn": Vector3(-0.35, -0.2, -0.95), "pl": Vector3(0.8, -1.0, 0.1), "point": "grip", "grip": "fist"}


## 待机头一段：抬起胳膊，拿袖子横着抹一把鼻子
func _qing_fringe() -> Dictionary:
	return _from("slouch", {
		"neck": Vector3(0.06, -0.06, 0.02), "head": Vector3(0.04, -0.06, 0.06), "cl_r": Vector3(0, -0.10, 0.20),
		"arm_r": {"on": "head", "at": Vector3(-0.10, -0.62, 1.16), "fd": Vector3(-0.97, 0.18, 0.02), "pn": Vector3(0.0, -0.3, 0.9), "pl": Vector3(0.8, -0.35, 0.35), "point": "wrist", "grip": "relax"},
		"face": {"smile": 0.05, "squint": 0.55, "brow_knit": 0.25, "round": 0.3}, "look": Vector2(-0.10, 0.05)})


## 第二段：天上有东西！胳膊伸直了往上指，嘴张着
func _qing_street() -> Dictionary:
	return _from("slouch", {
		"hips": Vector3(-0.10, 0.02, 0.05), "spine": Vector3(-0.12, 0.05, -0.05), "chest": Vector3(-0.06, 0.06, -0.05), "neck": Vector3(-0.10, 0.12, 0.0), "head": Vector3(-0.20, 0.14, 0.04), "x": 0.015,
		"ft_r": [0.60, 0.0, -0.030, 0.35, 0.20], "ft_l": [0.80, 0.0, 0.020, 0.22, 0.30], "cl_l": Vector3(0, 0, 0.22),
		"arm_l": {"sh": Vector3(-0.90, 0.30, 1.75), "el": Vector3(-0.12, 0, 0.0), "hand": Vector3(0.0, 0.2, 0), "grip": "point"},
		"face": {"smile": 0.60, "open": 0.45, "brow_up": 0.95, "wide": 0.55}, "look": Vector2(0.30, 0.45)})


## 打招呼：两只胳膊一块儿举起来乱摇
func _qing_yo_down() -> Dictionary:
	var low := {"sh": Vector3(0.35, 0.0, 0.40), "el": Vector3(-0.50, 0, 0), "hand": Vector3.ZERO, "grip": "relax"}
	return _from("slouch", {"drop": 0.12, "hips": Vector3(0.06, 0.08, 0.0), "chest": Vector3(0.10, -0.06, 0.0), "head": Vector3(-0.08, -0.10, 0.0), "arm_l": low, "arm_r": low.duplicate(), "face": {"smile": 0.6, "brow_up": 0.9, "wide": 0.5}})


func _qing_yo() -> Dictionary:
	var high := {"sh": Vector3(-0.35, 0.20, 2.35), "el": Vector3(-0.25, 0, 0.15), "hand": Vector3(0, 1.1, 0), "grip": "open"}
	return _from("slouch", {
		"hips": Vector3(-0.08, 0.08, 0.03), "spine": Vector3(-0.08, -0.03, 0.04), "chest": Vector3(-0.05, -0.08, 0.03), "head": Vector3(-0.08, -0.12, -0.10), "ft_r": [0.75, 0.0, -0.010, 0.42, 0.20], "ft_l": [0.80, 0.0, 0.010, 0.38, 0.22],
		"cl_l": Vector3(0, 0, 0.20), "cl_r": Vector3(0, 0, 0.20), "arm_l": high, "arm_r": high.duplicate(),
		"face": {"smile": 1.0, "open": 0.75, "happy": 0.40, "brow_up": 0.8}, "look": Vector2(-0.26, 0.06)})


func _qing_yo_flick() -> Dictionary:
	return _from("yo", {"drop": 0.06, "chest": Vector3(0.02, -0.08, -0.04), "ft_r": [0.80, 0.0, -0.010, 0.0, 0.24], "ft_l": [0.90, 0.0, 0.010, 0.0, 0.28]})


## 高兴：连蹦两下，落稳了还攥着两只拳头
func _qing_yes_down() -> Dictionary:
	var fist := {"sh": Vector3(0.55, 0.0, 0.30), "el": Vector3(-0.90, 0, 0), "hand": Vector3.ZERO, "grip": "fist"}
	return _from("slouch", {
		"drop": 0.20, "hips": Vector3(0.14, 0.06, 0.0), "spine": Vector3(0.08, 0.0, 0.0), "chest": Vector3(0.10, -0.06, 0.0), "neck": Vector3(-0.10, -0.08, 0), "head": Vector3(-0.12, -0.10, 0), "x": 0.0, "z": 0.02,
		"ft_r": [0.80, 0.0, -0.01, 0.0, 0.20], "ft_l": [0.80, 0.0, 0.01, 0.0, 0.20], "arm_l": fist, "arm_r": fist.duplicate(), "face": {"smile": 0.9, "open": 0.4, "brow_up": 0.9, "wide": 0.4}, "look": Vector2(-0.24, 0.06)})


func _qing_yes() -> Dictionary:
	var up := {"sh": Vector3(-0.30, 0.15, 2.30), "el": Vector3(-0.55, 0, 0.1), "hand": Vector3(0.1, 0.6, 0), "grip": "fist"}
	return _from("yes_down", {
		"drop": 0.0, "hips": Vector3(-0.08, 0.08, -0.03), "spine": Vector3(-0.12, -0.03, 0.04), "chest": Vector3(-0.08, -0.08, 0.04), "head": Vector3(-0.10, -0.10, -0.08),
		"ft_r": [0.70, 0.130, -0.10, 1.10, 0.10], "ft_l": [0.75, 0.115, -0.05, 0.85, 0.15], "cl_l": Vector3(0, 0, 0.20), "cl_r": Vector3(0, 0, 0.20), "arm_l": up, "arm_r": up.duplicate(), "face": {"smile": 1.0, "open": 0.95, "happy": 0.80, "brow_up": 0.8}})


func _qing_yes_land() -> Dictionary:
	return _from("yes_down", {"drop": 0.15, "face": {"smile": 1.0, "open": 0.7, "happy": 1.0, "brow_up": 0.5}})


func _qing_yes_end() -> Dictionary:
	var held := {"on": "chest", "at": Vector3(float(f._spec.hip_half) * 1.05, 0.010 * f.height, float(f._spec.hip_half) * 1.75), "fd": Vector3(-0.20, 0.95, 0.10), "pn": Vector3(-0.8, 0.1, -0.5), "pl": Vector3(0.8, -1.0, -0.3), "point": "grip", "grip": "fist"}
	return _from("slouch", {"chest": Vector3(-0.02, -0.08, 0.06), "head": Vector3(-0.06, -0.12, -0.14), "cl_l": Vector3(0, -0.06, 0.14), "cl_r": Vector3(0, -0.06, 0.14), "arm_l": held, "arm_r": held.duplicate(), "face": {"smile": 1.0, "open": 0.55, "happy": 0.95, "brow_up": 0.6}})


## 难过：两只手背揉着眼睛，哇地哭出来
func _rub() -> Dictionary:
	return {"on": "head", "at": Vector3(0.42, -0.18, 1.16), "fd": Vector3(-0.35, 0.92, -0.10), "pn": Vector3(-0.55, 0.1, -0.85), "pl": Vector3(0.9, -0.9, 0.1), "point": "grip", "grip": "fist"}


func _qing_sad() -> Dictionary:
	var rub := _rub()
	return _from("slouch", {
		"hips": Vector3(-0.04, 0.04, -0.03), "spine": Vector3(0.0, 0.0, 0.03), "chest": Vector3(0.12, 0.0, 0.03), "neck": Vector3(0.08, -0.02, 0.0), "head": Vector3(0.04, -0.04, 0.05), "z": 0.028, "drop": 0.02,
		"ft_r": [0.70, 0.0, -0.005, 0.0, -0.12], "ft_l": [0.75, 0.0, 0.010, 0.0, -0.10], "cl_l": Vector3(0, -0.10, 0.18), "cl_r": Vector3(0, -0.10, 0.18), "arm_l": rub, "arm_r": rub.duplicate(),
		"face": {"smile": -0.9, "open": 0.60, "brow_up": 1.0, "blink": 1.0, "flush": 0.5}, "look": Vector2(0.0, -0.3)})


# ======================================================================
# 阿蘅：背着手，肚子往前送，身子左一下右一下地晃
# ======================================================================

## 阿蘅：两只手往外翘着像个小企鹅，脚尖往里扣，头歪着，肚子往前挺
func _mei_pop() -> Dictionary:
	var wing := {"sh": Vector3(0.10, 0.10, 0.62), "el": Vector3(-0.16, 0, -0.04), "hand": Vector3(-0.10, -0.30, 0.95), "grip": "flat"}
	return {
		"hips": Vector3(-0.10, 0.10, -0.08), "spine": Vector3(-0.10, -0.03, 0.08), "chest": Vector3(-0.02, -0.10, 0.06), "neck": Vector3(0.05, -0.08, -0.02), "head": Vector3(-0.04, -0.12, -0.16),
		"x": -0.018, "z": 0.044, "ft_r": [0.55, 0.0, 0.0, 0.0, -0.06], "ft_l": [0.75, 0.0, 0.040, 0.0, -0.20],
		"cl_l": Vector3(0, 0.04, 0.08), "cl_r": Vector3(0, 0.04, 0.12), "arm_l": wing, "arm_r": wing.duplicate(),
		"face": {"smile": 0.75, "brow_up": 0.20}, "look": Vector2(-0.24, 0.10)}


## 待机头一段：两只手摸摸两边的小辫子，还在
func _mei_tuck() -> Dictionary:
	var hold := {"on": "head", "at": Vector3(1.42, -0.30, -0.05), "fd": Vector3(-0.15, 0.95, -0.15), "pn": Vector3(-0.95, 0.0, 0.0), "pl": Vector3(0.9, -0.8, 0.0), "point": "palm", "grip": "cup"}
	return _from("pop", {
		"head": Vector3(0.02, -0.08, 0.08), "cl_l": Vector3(0, 0, 0.18), "cl_r": Vector3(0, 0, 0.18), "arm_l": hold, "arm_r": hold.duplicate(),
		"face": {"smile": 0.55, "brow_up": 0.6, "round": 0.2}, "look": Vector2(0.20, 0.25)})


func _mei_sad() -> Dictionary:
	var rub := _rub()
	return _from("pop", {
		"hips": Vector3(0.0, 0.04, -0.04), "spine": Vector3(0.0, 0.0, 0.04), "chest": Vector3(0.12, 0.0, 0.03), "neck": Vector3(0.08, -0.02, 0.0), "head": Vector3(0.04, -0.04, 0.08), "z": 0.026, "drop": 0.02,
		"ft_r": [0.55, 0.0, -0.005, 0.0, -0.18], "ft_l": [0.60, 0.0, 0.010, 0.0, -0.20], "cl_l": Vector3(0, -0.10, 0.18), "cl_r": Vector3(0, -0.10, 0.18), "arm_l": rub, "arm_r": rub.duplicate(),
		"face": {"smile": -0.9, "open": 0.55, "brow_up": 1.0, "blink": 1.0, "flush": 0.5}, "look": Vector2(0.0, -0.3)})


# ======================================================================
# 停住时还在动的那一层
# ======================================================================

func _live_idle(p: Dictionary, t: float, dir: int) -> void:
	var s := dir * sin(f._t * 1.9 + f._seed)   # 扭来扭去也跟着朝向翻过来
	f._add(p, "hips", Vector3(0, 0.03 * s, 0.020 * s))
	f._add(p, "spine", Vector3(0, 0.05 * s, -0.018 * s))
	f._add(p, "chest", Vector3(0, 0.05 * s, 0))
	f._add(p, "head", Vector3(0.012 * sin(f._t * 1.3), -0.05 * s, 0.015 * s))
	var n := _side("r", dir)
	var sg := 1.0 if n == "l" else -1.0
	if f.role == "qing" and t > 4.6 and t < 6.6 and p.has("ik_at_" + n):
		# 袖子从鼻子底下横着蹭两个来回
		p["ik_at_" + n] += Vector3(-sg * 0.022 * f.height * sin((t - 4.6) * 7.0), 0, 0)
	if f.role == "mei" and t > 9.8 and t < 13.2:
		p.y = float(p.y) + 0.014 * f.height * maxf(0.0, sin((t - 9.8) * 5.0))


func _live_wave(p: Dictionary, t: float, dir: int) -> void:
	if f.role == "mei":
		super(p, t, dir)
		return
	var on := smoothstep(0.26, 0.36, t)
	for n: String in ["l", "r"]:
		var sg := 1.0 if n == "l" else -1.0
		p["sh_" + n] += Vector3(0, 0, sg * 0.30 * on * sin((t - 0.28) * 15.0))
		p["hand_" + n] += Vector3(0, 0, -sg * 0.35 * on * sin((t - 0.28) * 15.0 - 0.9))


## 哭：肩膀一抽一抽，拳头在眼睛上来回揉
func _live_sad(p: Dictionary, t: float, _dir: int) -> void:
	var on := smoothstep(0.6, 0.9, t)
	var sob := pow(maxf(0.0, sin(t * 7.5)), 3.0) * on
	f._add(p, "cl_l", Vector3(0, 0, 0.12 * sob))
	f._add(p, "cl_r", Vector3(0, 0, -0.12 * sob))
	f._add(p, "chest", Vector3(-0.05 * sob, 0, 0))
	f._add(p, "head", Vector3(-0.04 * sob, 0, 0))
	for n: String in ["l", "r"]:
		if p.has("ik_at_" + n):
			p["ik_at_" + n] += Vector3(0.008 * f.height * sin(t * 9.0), 0.006 * f.height * cos(t * 9.0), 0) * on
	p.open = clampf(float(p.open) + 0.25 * sob, 0.0, 1.0)
