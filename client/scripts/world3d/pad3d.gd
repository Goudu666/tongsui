extends RefCounted
## 踩跳舞毯（docs/MOTION.md「一直做一件事」）：四个箭头，左右脚轮着踩，踩完不回当中，站在箭头上等下一个；熟手夹着双脚一起蹦的。
## 踩哪格、第几拍踩到都在 PHRASES 里，毯子上哪格亮照的是同一张表（toys3d.gd 的 own_pad）。
const Toys := preload("res://scripts/world3d/toys3d.gd")
const ALL := ["pad"]
## 八拍一句，左脚起。l r u d 是左右前后，j 是两只脚一起落在左右两格。挨着的两拍不踩同一格，一句的头尾都站在左右两格上
const PHRASES := ["lrlrlrlr", "lrudlrlr", "ldlrlulr", "ludulrlr", "lrurdrlr", "lujrldjr", "jrlujrlr"]
const EASY := 5              ## 生手只跳前几句
const FLY := 0.62            ## 一步在空中占一拍的几成
const EARLY := 0.07          ## 提前这么多落到位：腿是跟着弹簧走的，晚一点点才到，掐着点落就成了踩下去以后还在滑

var f: Node3D
var pursuit: RefCounted
var last := {}               ## 给测试看：这会儿两只脚该在哪、踩着没有


func _init(figure: Node3D, owner: RefCounted) -> void:
	f = figure
	pursuit = owner


static func _beat(u: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, u) * (1.0 - smoothstep(c, d, u))


## 一拍几秒：生手慢，老人再慢一点
func tempo() -> float:
	return lerpf(0.66, 0.48, f.skill) * (1.25 if f.stage == "old" else 1.0)


func _phrase(n: int) -> String:
	var many := EASY if f.skill < 0.55 or f.stage == "old" else PHRASES.size()
	if n < 0:
		return PHRASES[0]
	return PHRASES[int(fposmod(sin(n * 12.9898 + f._seed * 78.233) * 43758.5453, 1.0) * many)]


## 这只脚（1 左 -1 右）到第 k 拍为止站在哪一格
func _at(k: int, sg: float) -> String:
	var line := _phrase(floori(k / 8.0))
	for i in range(posmod(k, 8), -1, -1):
		if line[i] == "j":
			break
		if (i % 2 == 0) == (sg > 0.0):
			return line[i]
	return "l" if sg > 0.0 else "r"


func _moves(k: int, sg: float) -> bool:
	return _phrase(floori(k / 8.0))[posmod(k, 8)] == "j" or (posmod(k, 2) == 0) == (sg > 0.0)


## 那一格的正中（身高的几分之几）
static func spot(arrow: String) -> Vector3:
	return {"l": Vector3(1, 0, 0), "r": Vector3(-1, 0, 0), "u": Vector3(0, 0, 1), "d": Vector3(0, 0, -1)}[arrow] * Toys.PANEL


func play(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var hh: float = f._spec.hip_half
	var B := tempo()
	var now: Dictionary = pursuit._now("pad", t)
	var e: float = now.e
	var u: float = now.u
	var b := t / B
	var k := floori(b)
	var c := b - k
	var old: bool = f.stage == "old"
	p.yaw = f._facing(dir * deg_to_rad(12.0))
	# ---- 脚：快到点了才抬，点上落下去；落地是前脚掌先着
	var feet := []
	var lit := {}
	var ground := {}
	var mid := Vector3.ZERO
	for sg: float in [1.0, -1.0]:
		var from := spot(_at(k, sg))
		var to := spot(_at(k + 1, sg))
		var go := _moves(k + 1, sg)
		var q := clampf((c - (1.0 - FLY)) / (FLY - EARLY), 0.0, 1.0) if go else 0.0
		var foot := from.lerp(to, q * q * (3.0 - 2.0 * q)) * H
		# 两格挨着正中，脚往自己那边让一点，别踩着另一只
		foot.x += sg * hh * 0.55 * (1.0 - absf(foot.x) / (Toys.PANEL * H))
		foot.y = (0.050 if not old else 0.034) * H * sin(PI * q)
		mid += foot * 0.5
		var press := (1.0 - smoothstep(0.0, 0.22, c)) if _moves(k, sg) else 0.0
		feet.append([sg, foot, 0.10 + 0.22 * sin(PI * q) + 0.10 * press, 0.16])
		ground[sg] = q <= 0.0
		var cell := _at(k, sg)
		if q < 0.35:
			lit[cell] = maxf(float(lit.get(cell, 0.0)), 0.30 + 0.70 * (1.0 - smoothstep(0.0, 0.7, c)) if _moves(k, sg) else 0.30)
	last = {"feet": feet, "ground": ground, "beat": b, "lit": lit}
	p.x = mid.x
	p.z = mid.z - 0.010 * H
	var dip := 0.5 + 0.5 * cos(b * TAU)
	var w := clampf(mid.x / (Toys.PANEL * H * 0.5), -1.0, 1.0)
	p.hips = Vector3(0.0, 0.10 * w, -0.06 * w)
	f._plant(p, feet, 0.985, (0.020 + 0.022 * dip) * H)
	p.own_job = {"kind": "own_pad", "lit": lit}
	# ---- 身子：每拍弹一下，肩膀逆着胯；胳膊松着，跟着点一甩一甩
	var hop := 1.0 if _phrase(floori(k / 8.0))[posmod(k, 8)] == "j" else 0.0
	var step := -1.0 if posmod(k, 2) == 0 else 1.0
	var sway := lerpf(-step, step, smoothstep(0.35, 1.0, c))
	f._bend(p, 0.07 + 0.04 * dip + 0.10 * (1.0 - f.skill), -0.10 * sway, 0.0, 0.3)
	for sg: float in [1.0, -1.0]:
		var n := "l" if sg > 0.0 else "r"
		var fore := sway * sg
		var up := 0.25 * hop * (1.0 - c)
		p["sh_" + n] = Vector3(-0.10 - 0.30 * fore, 0.0, sg * (0.34 + 0.10 * dip + up))
		p["el_" + n] = Vector3(-1.15 - 0.25 * fore - up, 0.0, sg * 0.10)
		p["hand_" + n] = Vector3(-0.12 + 0.20 * dip, sg * 0.3, 0.0)
		p["grip_" + n] = "soft"
	# ---- 眼睛：生手老低头找脚，熟手盯着前头的屏幕
	var peek := (1.0 - smoothstep(0.25, 0.75, f.skill)) * _beat(fposmod(b, 8.0), 1.0, 1.8, 5.0, 6.0)
	p.look = Vector2(-dir * 0.10, 0.02).lerp(Vector2(0.0, -0.75), peek)
	_neck(p, Vector3(0.05 * dip + 0.24 * peek, 0.0, 0.05 * sway))
	p.smile = 0.45 + 0.20 * f.skill
	p.happy = 0.20 + 0.15 * float(f.stage == "childhood")
	p.open = 0.10 + 0.10 * dip
	p.brow_up = 0.15
	p.press = 0.3 * peek
	p.flush = 0.25
	match str(now.name):
		"miss":
			# 踩错了：胳膊抡了半圈才站稳，看一眼脚底下，自己先乐了
			var reel := _beat(u, 0.1, 0.4, 1.2, 1.8)
			for sg: float in [1.0, -1.0]:
				var a := u * 9.0 + (0.0 if sg > 0.0 else PI * 0.6)
				pursuit._to(p, sg, reel, f._on_chest(Vector3(sg * (0.235 + 0.020 * cos(a)), 0.010 + 0.060 * sin(a), 0.050 + 0.030 * cos(a)) * H), Vector3(sg * 0.85, 0.25, 0.45), Vector3(0.0, -0.95, 0.25), Vector3(sg * 0.6, -0.7, -0.5), "palm", "open")
			f._bend(p, 0.16 * reel, 0.0, 0.10 * sin(u * 7.0) * reel, 0.4)
			p.look = (p.look as Vector2).lerp(Vector2(0.0, -0.8), reel)
			p.wide = 0.8 * reel
			p.brow_up = 0.7 * reel
			p.open = 0.45 * reel + 0.30 * _beat(u, 1.6, 2.0, 2.7, 3.2)
			p.smile = lerpf(float(p.smile), 0.95, _beat(u, 1.5, 2.0, 2.8, 3.3))
			p.happy = lerpf(float(p.happy), 0.85, _beat(u, 1.6, 2.1, 2.7, 3.2))
		"combo":
			# 一连串全中：两只拳头跟着点往上顶
			for sg: float in [1.0, -1.0]:
				var pump := absf(sin((b + (0.0 if sg > 0.0 else 0.5)) * PI))
				pursuit._to(p, sg, e, f._on_chest(Vector3(sg * 0.150, 0.075 + 0.085 * pump, 0.090) * H), Vector3(-sg * 0.10, 0.98, 0.10), Vector3(-sg * 0.35, 0.0, -0.90), Vector3(sg * 1.0, -0.8, 0.1), "wrist", "fist")
			p.smile = lerpf(float(p.smile), 0.95, e)
			p.open = lerpf(float(p.open), 0.40, e)
			p.happy = lerpf(float(p.happy), 0.60, e)
		"wipe":
			# 脚底下不停，抽空拿手背蹭一把汗
			var rub := smoothstep(0.9, 1.7, u)
			pursuit._to(p, 1.0, _beat(u, 0.3, 0.8, 1.9, 2.5), f._on_head(Vector3(lerpf(-0.45, 0.55, rub), 0.44, 1.15)), Vector3(-0.88, 0.25, -0.1), Vector3(0.05, 0.10, 1.0), Vector3(0.9, 0.1, 0.45), "wrist", "relax")
			p.blink = 0.7 * _beat(u, 0.9, 1.1, 1.6, 1.9)
			p.open = 0.35 * e
			p.flush = 0.25 + 0.25 * e


func _neck(p: Dictionary, v: Vector3) -> void:
	f._add(p, "neck", v)
