extends RefCounted
## 干活：砌墙（挑灰、铺灰、抹砖头、搁砖、敲实、刮缝）、钳工台（锉、吹铁屑、拿角尺靠、敲样冲）、站柜台（打算盘、记账、包东西捆绳）、
## 只算账、大夫查房（写病历、对着光看片子、甩体温计）。
## 花样在 pursuit3d.gd 的 DECK 里发牌，家什在 works3d.gd，这里只管怎么摆（docs/MOTION.md「一直做一件事」）。要领的出处也记在那儿
const Works := preload("res://scripts/world3d/works3d.gd")
const Ware := preload("res://scripts/world3d/ware3d.gd")
const ALL := ["mason", "filing", "till", "books", "ward"]
const WIDE := ["mason", "filing", "till", "books"]       ## 自己带着台子、墙的：两个人各干各的要隔开（stage3d.gd）
const OWN := ["mason", "filing", "till"]                 ## 只用自己带的台子，不去坐场景里现成的桌椅
const ROOM := 1.80                                       ## 隔多远（米，场景里的尺寸）

var f: Node3D
var pursuit: RefCounted
var last := {}               ## 单测看：砖离墙多远、锤子落在哪……


func _init(figure: Node3D, owner: RefCounted) -> void:
	f = figure
	pursuit = owner


func play(p: Dictionary, what: String, t: float, dir: int) -> void:
	if what == "books" and f.place.has("seat"):
		pursuit.study.play(p, "pen", t, dir)          # 有自己的办公桌就坐着算
	elif what in ["till", "books"]:
		_counter(p, what, t, dir)
		pursuit._stoop(p, t)          # 腿长的够不着台面，身子放低一点
	else:
		call("_" + what, p, t, dir)
	last.job = p.get("own_job", {})


static func _beat(u: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, u) * (1.0 - smoothstep(c, d, u))


func _add(p: Dictionary, k: String, v: Vector3) -> void:
	f._add(p, k, v)


func _to(p: Dictionary, sg: float, e: float, at: Vector3, fingers: Vector3, palm: Vector3, pole: Vector3, point := "palm", grip := "relax") -> void:
	pursuit._to(p, sg, e, at, fingers, palm, pole, point, grip)


func _worked(what: String, t: float, busy: bool) -> float:
	return pursuit.chores._worked(what, t, busy)


func _gain(hz: float) -> float:
	return pursuit.chores._gain(hz)


## 手里攥着的长东西：从手往 way 那头伸出去。换手里的家什、挪地方都走这儿，朝向和手一块儿渐变
func _wield(p: Dictionary, tool: String, at: Vector3, way: Vector3) -> void:
	p.tool = tool
	p.stick_at = at
	p.stick_tip = at + way.normalized() * 0.1 * float(f.height)


## 直起身，两手撑着后腰往后仰一仰：哪样活都用得上
func _ease_back(p: Dictionary, u: float) -> void:
	var on := _beat(u, 0.3, 1.0, 3.0, 3.8)
	for sg: float in [1.0, -1.0]:
		_to(p, sg, on, f._on_hips(Vector3(sg * float(f._spec.hip_half) * 0.90, 0.075 * f.height, -0.062 * f.height)), Vector3(-sg * 0.55, -0.70, -0.30), Vector3(-sg * 0.25, 0.0, 0.97), Vector3(sg, 0.0, -0.9), "palm", "drape")
	f._bend(p, -0.30 * on, 0.10 * on * sin(u * 2.6), 0.0, 0.3)
	_add(p, "neck", Vector3(-0.12 * on, 0.0, 0.10 * on * sin(u * 2.6)))
	p.blink = 0.92 * _beat(u, 1.0, 1.4, 2.5, 3.0)
	p.open = 0.22 * _beat(u, 1.2, 1.6, 2.3, 2.8)
	p.brow_knit = 0.35 * _beat(u, 0.6, 1.0, 1.8, 2.4)
	p.brow_up = 0.30 * on


## 胳膊抬起来拿袖子蹭一把脑门的汗；手里攥着的东西跟着走
func _mop(p: Dictionary, sg: float, u: float) -> void:
	var swipe := smoothstep(0.7, 1.7, u)
	var on := _beat(u, 0.1, 0.7, 1.9, 2.6)
	_to(p, sg, on, f._on_head(Vector3(sg * lerpf(-0.40, 0.60, swipe), 0.46, 1.18)), Vector3(-sg * 0.88, 0.25, -0.10), Vector3(-sg * 0.05, 0.10, 1.0), Vector3(sg * 0.9, -0.5, 0.45), "wrist", "relax")
	p.blink = 0.7 * _beat(u, 0.7, 0.9, 1.5, 1.8)
	p.open = 0.18 * _beat(u, 1.6, 1.9, 2.3, 2.7)
	_add(p, "neck", Vector3(-0.10 * on, 0.0, 0.0))


## 砸着、烫着了：嘶一声缩手，甩两下，塞到胳肢窝底下夹着
func _ouch(p: Dictionary, sg: float, u: float, e: float) -> void:
	var H: float = f.height
	var jerk := _beat(u, 0.12, 0.26, 1.5, 1.9)
	var shake := _beat(u, 0.6, 0.8, 1.5, 1.8)
	var nurse := _beat(u, 1.7, 2.1, 3.2, 3.8)
	_to(p, sg, jerk, f._on_chest(Vector3(sg * 0.140, -0.010 + 0.028 * sin(u * 25.0) * shake, 0.180) * H), Vector3(-sg * 0.15, 0.40 + 0.6 * sin(u * 25.0) * shake, 0.75), Vector3(-sg * 0.35, -0.85, 0.10), Vector3(sg, -0.8, 0.0), "palm", "soft")
	_to(p, sg, nurse, pursuit._lips() + Vector3(sg * 0.012, -0.030, 0.052) * H, Vector3(-sg * 0.70, 0.55, -0.30), Vector3(-sg * 0.15, -0.35, -0.90), Vector3(sg, -0.8, 0.2), "palm", "soft")
	f._bend(p, -0.10 * jerk + 0.06 * nurse, 0.0, 0.0, 0.5)
	p.wide = 0.85 * _beat(u, 0.1, 0.2, 0.5, 0.7)
	p.blink = 0.92 * _beat(u, 0.55, 0.70, 1.3, 1.6)
	p.open = 0.36 * _beat(u, 0.12, 0.26, 0.9, 1.3)
	p.round = 0.8 * _beat(u, 2.1, 2.4, 3.1, 3.4)
	p.brow_up = 0.7 * jerk + 0.4 * nurse
	p.brow_knit = 0.55 * e
	p.smile = lerpf(float(p.smile), -0.30, e)
	p.look = (p.look as Vector2).lerp(Vector2(sg * 0.25, -0.40), e)


# ======================================================================
# 砌墙：一块砖八九秒，十五块砖砌五层；砌满了退半步端详，再上一层架子接着砌
# ======================================================================

const WALL := 0.250          ## 墙正中离人多远

func _mason(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var fd := float(dir)
	var now: Dictionary = pursuit._now("mason", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	var one := lerpf(10.6, 7.0, f.skill)
	var all: int = Works.ROWS * Works.ACROSS
	var rest := 5.0
	var T := one * all + rest
	var w := _worked("mason", t, e > 0.02) + (0.0 if dir > 0 else T * 0.43)
	var s := fmod(w, T)
	var k := mini(int(s / one), all)
	var v := fmod(s, one) / one if k < all else 0.0
	var view := smoothstep(0.0, 0.5, s - one * all) * (1.0 - smoothstep(rest - 0.9, rest - 0.2, s - one * all)) if k >= all else 0.0
	var sink := smoothstep(1.6, rest - 0.9, s - one * all) * float(Works.ROWS) if k >= all else 0.0
	p.yaw = f._facing(fd * deg_to_rad(20.0))
	var wall := Vector3(0.0, 0.0, WALL) * H
	var spot := wall + Works.brick_at(mini(k, all - 1)) * H
	var bed_y := spot.y - (Works.BRICK.y * 0.5 + Works.JOINT * 0.5) * H
	var end := spot.x - Works.PITCH.x * 0.5 * H          # 挨着上一块砖的那头
	var tub := wall + Works.TUB * H
	var pile := wall + (Works.STACK + Vector3(0, Works.STACKED * (Works.BRICK.y + 0.0004), 0)) * H
	# ---- 右手：瓦刀。挑灰 → 铺开 → 回头划一道沟 → 给砖头抹灰 → 倒过把来敲实 → 刮掉挤出来的灰 → 甩回灰板
	var scoop := _beat(v, 0.0, 0.055, 0.12, 0.17)
	var spread := _beat(v, 0.13, 0.17, 0.345, 0.375)
	var butter := _beat(v, 0.37, 0.41, 0.52, 0.55)
	var tap := _beat(v, 0.655, 0.69, 0.785, 0.81)
	var strike := _beat(v, 0.79, 0.825, 0.92, 0.96)
	# 灰板上一铲：贴着板往里一插，一掂
	var dig := smoothstep(0.05, 0.085, v)
	var at := tub + Vector3(0.052 - 0.030 * dig, 0.058 - 0.022 * dig + 0.030 * smoothstep(0.095, 0.13, v), -0.092 + 0.022 * dig) * H
	var way := Vector3(-0.30, -0.52 + 0.45 * smoothstep(0.09, 0.12, v), 0.86)
	var wield := Vector3(0.10, -0.35, 0.90)
	# 铺灰：刀背一抖，从这头抹到那头；再拿刀尖一颠一颠划回来
	var lay := smoothstep(0.17, 0.265, v)
	var back := smoothstep(0.275, 0.35, v)
	var x := end + (Works.PITCH.x * (lay - back) + 0.004) * H
	var over := Vector3(x, bed_y + (0.006 + 0.007 * absf(sin(v * 160.0)) * back * (1.0 - back) * 4.0) * H, spot.z)
	var spread_way := Vector3(0.34, -0.26, 0.90).normalized()
	at = at.lerp(over - spread_way * 0.118 * H + Vector3(0, 0.012, 0) * H, spread)
	way = way.lerp(spread_way, spread)
	# 砖头抹灰：砖在胸前端着，瓦刀在它右头刮两下
	var hold: Vector3 = f._on_chest(Vector3(0.052, -0.135, 0.196) * H)
	var swipe := sin(clampf((v - 0.41) / 0.105, 0.0, 1.0) * TAU * 1.5)
	var butter_way := Vector3(0.52, 0.10, 0.85).normalized()
	at = at.lerp(hold + Vector3(-Works.BRICK.x * 0.5 - 0.010, 0.010 * swipe, 0.012 * swipe) * H - butter_way * 0.105 * H, butter)
	way = way.lerp(butter_way, butter)
	# 敲实：把儿朝下，咚咚咚
	var hz := 3.0
	var knock := maxf(0.0, sin((v - 0.69) * one * TAU * hz)) if v > 0.69 and v < 0.79 else 0.0
	var top := spot + Vector3(-0.024, Works.BRICK.y * 0.5, 0.0) * H
	at = at.lerp(top + Vector3(0.0, 0.040 + 0.028 * knock * _gain(hz), 0.0) * H, tap)
	way = way.lerp(Vector3(0.22, 0.95, 0.20), tap)
	last.knock = (at.y - top.y) / H - 0.040 if tap > 0.99 else 1.0
	# 刮缝：刀刃贴着墙面从左划到右
	var run := smoothstep(0.825, 0.915, v)
	var face := Vector3(spot.x + lerpf(0.060, -0.075, run) * H, bed_y, spot.z - (Works.BRICK.z * 0.5 + 0.004) * H)
	var strike_way := Vector3(0.80, 0.02, 0.50).normalized()
	at = at.lerp(face - strike_way * 0.105 * H, strike)
	way = way.lerp(strike_way, strike)
	var home := tub + Vector3(0.080, 0.075, -0.080) * H
	at = at.lerp(home, view)
	way = way.lerp(wield, view)
	f._hand(p, -1.0, at, way * 0.75 + Vector3(0.10, -0.45, 0.0), Vector3(0.25, -0.95, -0.10), Vector3(-0.6, -0.4, -1.0), "grip", "hold")
	_wield(p, "laying", at, way)
	p.mud = maxf(smoothstep(0.075, 0.10, v) * (1.0 - smoothstep(0.18, 0.25, v)), 0.45 * _beat(v, 0.84, 0.90, 0.955, 0.97))
	# ---- 左手：从垛上拿砖、端着、搁上去挤一挤、扶一下线
	var grab := smoothstep(0.17, 0.225, v)
	var lift := smoothstep(0.245, 0.36, v)
	var go := smoothstep(0.525, 0.60, v)
	var press := smoothstep(0.60, 0.645, v)
	var free := smoothstep(0.735, 0.785, v)
	var from := pile + Vector3(0.0, Works.BRICK.y * 0.5 + 0.0, 0.0) * H
	var held := from.lerp(hold, lift) + Vector3(0, 0.045 * sin(lift * PI), 0) * H
	held = held.lerp(spot + Vector3(0.016, 0.020, 0.0) * H, go) + Vector3(0, 0.020 * sin(go * PI), 0) * H
	held = held.lerp(spot, press)
	var in_hand := v > 0.232 and v < 0.76 and k < all
	var turn := Basis(Vector3.UP, 0.30 * lift * (1.0 - go)) * Basis(Vector3.BACK, 0.16 * lift * (1.0 - go))
	var lean_on := Vector3(clampf(spot.x + 0.135 * H, 0.02 * H, 0.150 * H), bed_y + 0.024 * H, spot.z - 0.004 * H) if k < all else wall + Vector3(0.09, 0.56, 0) * H
	var reach := lean_on.lerp(from + Vector3(0, 0.040 * (1.0 - smoothstep(0.205, 0.235, v)), 0) * H, grab)
	reach = held if v >= 0.235 else reach
	reach = reach.lerp(lean_on, free) + Vector3(0, 0.030 * sin(free * PI), 0) * H
	f._hand(p, 1.0, reach + Vector3(0.0, Works.BRICK.y * 0.5 + 0.004, -0.012) * H, Vector3(-0.12, -0.34, 0.93), Vector3(-0.10, -0.95, -0.30), Vector3(1.0, -0.45, -0.40), "palm", "hold" if in_hand else "drape")
	if in_hand:
		p.prop = "brick"
		p.prop_at = held
		p.prop_way = turn
		if press > 0.99:
			last.brick = held.distance_to(spot) / H
	p.own_job = {"kind": "own_wall", "at": WALL * H, "n": k if v < 0.76 else k + 1, "bed": lay if v < 0.76 and k < all else 0.0, "sink": sink}
	if k < all and v >= 0.76:
		p.own_job.n = mini(k + 1, all)
	# ---- 身子：弯腰够灰板、够砖垛，搁砖的时候往下沉
	var side := 0.40 * scoop - 0.30 * grab * (1.0 - lift) * float(v < 0.36)
	f._stand(p, clampf(-0.55 * scoop + 0.65 * grab * (1.0 - lift) - 1.2 * (spot.x / H) * (press - free), -0.8, 0.8), -fd, 1.25)
	var there := clampf(spot.x / H * 2.2, -0.4, 0.4) * maxf(spread, maxf(tap, strike))      # 够左手边的砖，腰就往左拧
	var leggy := clampf((float(f._hip_y) / H - 0.51) / 0.05, 0.0, 1.0) * (1.0 - view)       # 腿长的，墙对他就矮：多弯一点、多蹲一点
	f._bend(p, 0.27 + 0.13 * leggy + 0.08 * maxf(scoop, press * (1.0 - free)) + 0.10 * strike - 0.13 * lift * (1.0 - go) - 0.36 * view, there - side * 0.8, 0.0, 0.4)
	f._dip(p, (0.024 + 0.034 * leggy + 0.020 * maxf(maxf(scoop, strike), press * (1.0 - free))) * H * (1.0 - view))
	_add(p, "neck", Vector3(0.10 * (1.0 - view), -side * 0.5, 0.10 * view * sin(t * 0.8)))
	var look := Vector2(-0.30, -0.62) * scoop + Vector2(0.0, -0.62) * (1.0 - scoop)
	look = look.lerp(Vector2(0.35, -0.55), grab * (1.0 - lift) * float(v < 0.36))
	p.look = look.lerp(Vector2(0.35 * sin(t * 0.9), -0.38), view)
	p.smile = 0.14 + 0.50 * view
	p.happy = 0.40 * view
	p.press = 0.30 * maxf(press * (1.0 - free), tap)
	p.squint = 0.20 * strike + 0.25 * view
	p.brow_knit = 0.18 * (press * (1.0 - free) + strike) * (1.0 - view)
	match what:
		"sight":
			# 猫下腰，闭一只眼，顺着准线瞄一瞄平不平
			var on := _beat(u, 0.4, 1.1, 3.2, 3.9)
			f._bend(p, 0.10 * on, 0.0, 0.26 * on, 0.2)
			f._dip(p, 0.045 * H * on)
			_add(p, "neck", Vector3(-0.22 * on, 0.10 * on, 0.16 * on))
			p.wink = 0.95 * _beat(u, 1.1, 1.3, 3.0, 3.2)
			p.squint = 0.5 * on
			p.look = (p.look as Vector2).lerp(Vector2(0.0, -0.10), on)
			_to(p, 1.0, _beat(u, 1.8, 2.2, 2.9, 3.4), Vector3(maxf(spot.x + 0.05 * H, 0.030 * H), spot.y + 0.030 * H, spot.z - 0.06 * H), Vector3(-0.35, 0.10, 0.92), Vector3(-0.1, -0.95, 0.1), Vector3(1.0, -0.5, -0.3), "tips", "point")
			p.smile = lerpf(float(p.smile), 0.35, _beat(u, 2.8, 3.2, 3.8, 4.2))
		"flip":
			# 露一手：砖往上一抛，翻个身，单手接住
			var hand := pile.lerp(f._on_chest(Vector3(0.120, -0.070, 0.225) * H), smoothstep(0.5, 1.0, u) * (1.0 - smoothstep(3.0, 3.6, u)))
			var fly := clampf((u - 1.30) / 0.62, 0.0, 1.0)
			var up := 4.0 * fly * (1.0 - fly)
			var dip := 0.030 * (_beat(u, 1.02, 1.20, 1.24, 1.34) + _beat(u, 1.88, 1.98, 2.02, 2.30))
			_to(p, 1.0, _beat(u, 0.1, 0.45, 3.5, 3.9), hand + Vector3(0, -dip - 0.004, 0) * H, Vector3(-0.55, 0.05, 0.83), Vector3(-0.05, 1.0, 0.05), Vector3(1.0, -0.8, -0.2), "palm", "cup")
			if u > 0.45 and u < 3.55:
				p.prop = "brick"
				p.prop_at = hand + Vector3(0.0, Works.BRICK.y * 0.5 + 0.016 - dip + 0.170 * up, 0.0) * H
				p.prop_way = Basis(Vector3.RIGHT, TAU * fly) * Basis(Vector3.UP, 0.5)
			elif p.get("prop", "") == "brick":
				p.erase("prop_way")
				p.prop = ""
			p.look = (p.look as Vector2).lerp(Vector2(0.25, -0.25 + 0.60 * up), e)
			_add(p, "neck", Vector3(-0.22 * e - 0.10 * up, 0.18 * e, 0.0))
			p.brow_up = 0.55 * _beat(u, 1.1, 1.3, 1.9, 2.3)
			p.smirk = 0.6 * _beat(u, 2.0, 2.3, 3.2, 3.8)
			p.smile = lerpf(float(p.smile), 0.65, _beat(u, 1.9, 2.3, 3.3, 3.9))
		"plop":
			# 灰没挑稳，啪嗒掉脚面上：低头一看，跺一跺
			var gape := _beat(u, 0.2, 0.4, 1.2, 1.6)
			var stamp := _beat(u, 1.4, 1.6, 2.6, 2.9)
			f._bend(p, 0.12 * e, -0.10 * e, 0.0, 0.8)
			f._dip(p, 0.010 * H * absf(sin(u * 11.0)) * stamp)
			_add(p, "neck", Vector3(0.26 * gape, 0.14 * _beat(u, 2.4, 2.7, 3.4, 3.8) * sin(u * 8.0), 0.0))
			p.mud = 0.0
			p.look = (p.look as Vector2).lerp(Vector2(-0.1, -0.95), e)
			p.wide = 0.7 * gape
			p.open = 0.30 * gape
			p.brow_up = 0.6 * gape
			p.brow_knit = 0.6 * stamp
			p.press = 0.5 * stamp
			p.smile = lerpf(float(p.smile), -0.30, e)
		"wipe":
			_mop(p, -1.0, u)
			_wield(p, "laying", p.ik_at_r, way.lerp(Vector3(-0.35, 0.75, 0.45), _beat(u, 0.1, 0.7, 1.9, 2.6)))
		"back":
			_ease_back(p, u)
			_wield(p, "laying", p.ik_at_r, way.lerp(Vector3(-0.50, -0.70, -0.50), _beat(u, 0.3, 1.0, 3.0, 3.8)))
	if what == "sight" or what == "plop":
		_wield(p, "laying", p.ik_at_r, way)
	pursuit._stoop(p, t)


# ======================================================================
# 钳工台：钳口和胳膊肘一般高；推出去使劲、拉回来虚着。锉一阵、吹铁屑、拿角尺靠一靠、敲两下样冲
# ======================================================================

const BENCH := 0.290         ## 台子正中离人多远
const FITTER := 40.0

func _filing(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var fd := float(dir)
	var now: Dictionary = pursuit._now("filing", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	var T := FITTER * lerpf(1.18, 0.92, f.skill)
	var w := _worked("filing", t, e > 0.02) + (0.0 if dir > 0 else T * 0.46)
	var s := fmod(w, T)
	var q := s / T
	p.yaw = f._facing(fd * deg_to_rad(24.0))
	var jaw := Vector3(Works.JAW.x, Works.BENCH.y + Works.JAW.y + Works.WORK, BENCH + Works.JAW.z) * H
	var on := 1.0 - smoothstep(0.50, 0.53, q) + smoothstep(0.975, 1.0, q)      # 在锉
	var blow := _beat(q, 0.515, 0.54, 0.585, 0.605)
	var check := _beat(q, 0.605, 0.64, 0.735, 0.76)
	var hit := _beat(q, 0.755, 0.79, 0.95, 0.98)
	# ---- 锉：推的工夫长，拉的工夫短，来回一趟一秒半到两秒半（二十到四十趟一分钟）
	var hz := lerpf(24.0, 40.0, f.skill) / 60.0
	var c := fposmod(s * hz, 1.0)
	var live := on * (1.0 - e)
	var push := smoothstep(0.0, 0.60, c) * (1.0 - smoothstep(0.62, 1.0, c))
	var lifted := _beat(c, 0.60, 0.68, 0.90, 1.0)
	var slant := Vector3(0.20, 0.0, 0.98).normalized()           # 锉刀斜着推，锉纹才交叉
	var drift := 0.010 * sin(s * 0.55)
	var z0 := lerpf(0.128, 0.052, push * live + 0.4 * (1.0 - live))   # 手离活儿多远
	var grip := jaw - slant * z0 * H + Vector3(drift, 0.0030 + 0.0035 * lifted * live, 0.0) * H
	var way := slant + Vector3(0, lerpf(0.0, 0.05, 1.0 - f.skill) * sin(c * TAU) * live, 0)     # 生手两手劲儿不匀，锉刀一翘一翘的
	var tip := grip + way.normalized() * (Works.FILE[1] - 0.012) * H
	f._hand(p, -1.0, grip, Vector3(0.36, -0.12, 0.92), Vector3(0.80, -0.58, -0.05), Vector3(-1.0, -0.30, -0.75), "grip", "hold")
	f._hand(p, 1.0, tip + Vector3(0.0, 0.0085, -0.004) * H, Vector3(-0.72, -0.22, 0.62), Vector3(-0.10, -0.98, -0.12), Vector3(1.0, -0.20, -0.45), "palm", "drape")
	_wield(p, "file", grip, way)
	var held := "file" if q < 0.775 or q > 0.965 else "hammer"
	last.file = lifted if on > 0.99 and e < 0.01 else 1.0
	# ---- 歇手：锉刀提到身边，凑过去一吹，左手扫扫
	var idle := maxf(blow, check)
	if idle > 0.004:
		var side := Vector3(-0.150, 0.560, 0.120) * H
		_to(p, -1.0, idle * (1.0 - check), side, Vector3(0.10, -0.50, 0.85), Vector3(0.85, -0.10, -0.10), Vector3(-1.0, -0.4, -0.6), "grip", "hold")
		_to(p, 1.0, blow, jaw + Vector3(0.046 + 0.030 * sin(s * 11.0) * smoothstep(0.56, 0.57, q), 0.012, -0.012) * H, Vector3(-0.80, -0.20, 0.50), Vector3(-0.35, -0.90, 0.0), Vector3(1.0, -0.3, -0.4), "tips", "soft")
		_wield(p, "file", p.ik_at_r, way.lerp(Vector3(0.05, -0.30, 0.95), blow))
	if check > 0.004:
		# 角尺往活儿上一靠，猫下腰看缝里透不透光
		_to(p, -1.0, check, jaw + Vector3(-0.030, 0.056, -0.006) * H, Vector3(0.62, -0.45, 0.60), Vector3(0.55, -0.45, -0.60), Vector3(-1.0, -0.35, -0.5), "pinch", "pinch")
		_to(p, 1.0, check, jaw + Vector3(0.075, -0.036, 0.0) * H, Vector3(-0.55, -0.25, 0.80), Vector3(-0.75, -0.60, 0.0), Vector3(1.0, -0.35, -0.5), "palm", "drape")
		if q > 0.618 and q < 0.750:
			_wield(p, "square", p.ik_at_r, Vector3(0.0, -1.0, 0.0))
			held = ""
		else:
			p.stick_at = p.ik_at_r
			p.stick_tip = (p.ik_at_r as Vector3) + Vector3(0.05, -0.30, 0.95) * 0.1 * H
	# ---- 敲：左手扶着样冲，右手锤子从肩膀跟前往下砸，三下一停
	var rate := lerpf(1.4, 2.1, f.skill)
	var m := s * rate
	var beat := fposmod(m, 1.0)
	var pause := smoothstep(2.0, 2.2, fposmod(m, 4.0)) * (1.0 - smoothstep(3.6, 4.0, fposmod(m, 4.0)))
	var swing := (0.5 - 0.5 * cos(beat * TAU)) * (1.0 - pause) + 0.25 * pause
	if hit > 0.004:
		var punch := jaw + Vector3(0.012, 0.045, 0.0) * H
		var raise := swing * lerpf(0.40, 0.95, f.skill)
		var head := punch + Vector3(0.0, 0.006, 0.0) * H                 # 锤头落在这儿
		var lever := Vector3(0.52, lerpf(-0.10, 0.80, raise), 0.80).normalized()
		var fist := head - Vector3(0.52, -0.10, 0.80).normalized() * 0.128 * H + Vector3(0.006, 0.0075, 0.0) * H + Vector3(-0.010, 0.050, -0.020) * raise * H
		_to(p, -1.0, hit, fist, lever + Vector3(0.1, -0.2, 0.0), Vector3(0.72, -0.62, -0.20), Vector3(-1.0, -0.45, -0.40), "grip", "hold")
		_to(p, 1.0, hit, jaw + Vector3(0.018, 0.026, -0.004) * H, Vector3(-0.80, -0.35, 0.45), Vector3(-0.45, -0.20, -0.85), Vector3(1.0, -0.40, -0.35), "pinch", "pinch")
		if held == "hammer":
			_wield(p, "hammer", p.ik_at_r, Vector3(0.1, -0.4, 0.9).lerp(lever, hit))
			if hit > 0.99 and e < 0.01:
				last.hit = swing
	if q > 0.79 and q < 0.955:
		p.prop = "punch"
		p.prop_at = jaw + Vector3(0.012, 0.0, 0.0) * H
	p.own_job = {"kind": "own_vise", "at": BENCH * H, "held": held, "dust": smoothstep(0.03, 0.50, q) * (1.0 - smoothstep(0.555, 0.590, q)) if q < 0.9 else 0.0}
	# ---- 身子跟着锉刀往前送：起手前倾十度，推到头十八度，拉回来再起来
	var follow := push * live
	f._stand(p, lerpf(-0.35, 0.30, follow) * on + 0.25 * check - 0.20 * hit, -fd, 1.35)
	f._bend(p, 0.17 + 0.13 * follow + 0.16 * blow + 0.22 * check - 0.02 * hit, 0.10 * on - 0.10 * follow, 0.0, 0.35)
	f._dip(p, (0.012 + 0.030 * check + 0.010 * blow) * H)
	_add(p, "neck", Vector3(0.10 - 0.16 * check, 0.0, 0.12 * check))
	p.look = Vector2(0.0, -0.62).lerp(Vector2(0.0, -0.40), check)
	p.smile = 0.10
	p.press = 0.35 * follow + 0.25 * hit * (1.0 - pause)
	p.round = 0.95 * _beat(q, 0.535, 0.545, 0.565, 0.575)
	p.squint = 0.25 * on + 0.60 * check
	p.wink = 0.90 * _beat(q, 0.65, 0.66, 0.715, 0.725)
	p.brow_knit = 0.25 * on * (1.0 - f.skill) + 0.20 * check
	p.blink = 0.9 * _beat(beat, 0.92, 0.98, 1.0, 1.02) * hit * (1.0 - f.skill) * (1.0 - pause)      # 生手锤子一落就眨眼
	p.smile = lerpf(float(p.smile), 0.42 if f.skill > 0.4 else -0.15, _beat(q, 0.72, 0.74, 0.78, 0.80))
	match what:
		"wipe":
			_mop(p, 1.0, u)
		"back":
			_ease_back(p, u)
			p.stick_at = p.ik_at_r
			p.stick_tip = (p.ik_at_r as Vector3) + Vector3(-0.35, -0.85, -0.35) * 0.1 * H
		"hurt":
			_ouch(p, 1.0, u, e)
		"show":
			# 做好的齿轮捏起来，对着光转着看，吹一口，乐了
			var up := _beat(u, 0.4, 1.0, 3.2, 3.8)
			var eye: Vector3 = f._on_head(Vector3(0.85, -0.55, 2.30))
			_to(p, 1.0, up, eye, Vector3(-0.30, 0.90, 0.10), Vector3(-0.65, 0.05, -0.75), Vector3(1.0, -0.8, 0.0), "pinch", "pinch")
			if u > 0.55 and u < 3.6:
				p.prop = "cog"
				p.prop_at = (p.ik_at_l as Vector3) + Vector3(0, 0.030, 0) * H
				p.prop_way = Basis(Vector3.UP, 0.5 + 1.6 * smoothstep(1.0, 3.0, u)) * Basis(Vector3.BACK, PI)
			_add(p, "neck", Vector3(-0.16 * up, 0.16 * up, 0.10 * up))
			f._bend(p, -0.16 * up, 0, 0, 0.4)
			p.look = (p.look as Vector2).lerp(Vector2(0.30, -0.12), up)
			p.squint = 0.45 * up
			p.round = 0.8 * _beat(u, 1.7, 1.9, 2.3, 2.5)
			p.smile = lerpf(float(p.smile), 0.70, _beat(u, 2.4, 2.8, 3.6, 4.0))
			p.happy = 0.5 * _beat(u, 2.4, 2.8, 3.6, 4.0)
		"sore":
			# 胳膊酸了：左手捏着右肩膀，抡两圈
			var hold := _beat(u, 0.3, 0.9, 2.8, 3.4)
			_to(p, 1.0, hold, f._on_chest(Vector3(-0.092, 0.066, 0.030) * H), Vector3(-0.85, 0.20, -0.30), Vector3(-0.15, -0.85, -0.45), Vector3(0.7, -0.9, 0.5), "palm", "hold")
			_add(p, "cl_r", Vector3(0.10 * sin(u * 5.0), 0.0, 0.16 * cos(u * 5.0)) * hold)
			_add(p, "neck", Vector3(0.0, 0.0, 0.22 * hold))
			f._bend(p, -0.12 * hold, 0, 0, 0.4)
			p.blink = 0.85 * _beat(u, 1.0, 1.3, 2.4, 2.8)
			p.brow_knit = 0.45 * hold
			p.open = 0.15 * hold
	if what in ["wipe", "hurt", "show", "sore"]:
		p.stick_at = p.ik_at_r


# ======================================================================
# 柜台：算盘噼里啪啦，记一笔，扯张纸包东西，十字捆绳，往边上一摞。books 是只管算账的
# ======================================================================

const SELL := 48.0

func _counter(p: Dictionary, kind: String, t: float, dir: int) -> void:
	var H: float = f.height
	var fd := float(dir)
	var now: Dictionary = pursuit._now(kind, t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	var pack: bool = kind == "till"
	var T := SELL * (1.0 if pack else 0.62) * lerpf(1.18, 0.90, f.skill)
	var w := _worked(kind, t, e > 0.02) + (0.0 if dir > 0 else T * 0.47)
	var s := fmod(w, T)
	var n := int(floorf(w / T))
	var q := s / T if pack else s / T * 0.50         # 算账、记账占前一半，包东西占后一半
	p.yaw = f._facing(fd * deg_to_rad(22.0))
	var c := Vector3(0.0, Works.TILL.y, 0.248) * H
	# ---- 算盘：哗一声清盘，一笔一笔往上加
	var clear := _beat(q, 0.004, 0.020, 0.040, 0.052)
	var tally := _beat(q, 0.045, 0.060, 0.355, 0.370)
	var note := _beat(q, 0.365, 0.390, 0.465, 0.485)
	var line := lerpf(3.3, 1.9, f.skill)                      # 加一笔几秒
	var sum := _sums(n, clampf((q - 0.060) * T * (1.0 if pack else 2.0) / line, 0.0, 40.0), 1.0 if q < 0.36 else 0.0)
	var desk := c + Works.ABACUS * H
	var col: float = sum.col
	var tick: float = sum.tick
	var flick := sin(tick * PI)
	var bead := desk + Vector3(Works.rod_x(0) + (Works.rod_x(12) - Works.rod_x(0)) * col / 12.0, 0.0165 + 0.010 * (1.0 - flick) * (1.0 - float(sum.wait)) + 0.014 * float(sum.wait), Works.BEAM - 0.012 + 0.010 * flick) * H
	if clear > 0.0:
		var sweep := smoothstep(0.018, 0.040, q)
		bead = bead.lerp(desk + Vector3(lerpf(Works.rod_x(0), Works.rod_x(12), sweep), 0.0150, Works.BEAM) * H, clear)
	f._hand(p, -1.0, bead, Vector3(0.36, -0.72, 0.60), Vector3(0.42, -0.80, -0.42), Vector3(-1.0, -0.45, -0.35), "tips", "tap")
	last.bead = (bead.y - desk.y) / H if tally > 0.99 and float(sum.wait) < 0.01 and flick > 0.98 else 0.0165
	# 左手指头比着账本，一行一行往下挪
	var row := float(int(sum.line) % 7)
	var ledger := c + (Works.LEDGER + Vector3(0.012, 0.0105, 0.038 - 0.0125 * row)) * H
	f._hand(p, 1.0, ledger, Vector3(-0.34, -0.42, 0.84), Vector3(-0.15, -0.92, -0.35), Vector3(1.0, -0.40, -0.35), "tips", "point")
	# ---- 记账：右手拿起笔，挪到账本上写
	if note > 0.004:
		var pen := fposmod(s * 0.62, 1.0)
		var write := smoothstep(0.0, 0.85, pen) - smoothstep(0.88, 1.0, pen)
		_to(p, -1.0, note, c + (Works.LEDGER + Vector3(0.056 - 0.050 * write + 0.002 * sin(s * 27.0), 0.0290 + 0.0025 * sin(s * 31.0) + 0.012 * smoothstep(0.86, 0.92, pen), 0.020 - 0.0125 * floorf(fposmod(s * 0.62, 3.0)))) * H, Vector3(0.55, -0.46, 0.66), Vector3(0.70, -0.55, -0.25), Vector3(-1.0, -0.6, -0.35), "pinch", "pinch")
		_to(p, 1.0, note, c + (Works.LEDGER + Vector3(0.080, 0.012, -0.034)) * H, Vector3(-0.45, -0.25, 0.85), Vector3(-0.1, -0.98, -0.1), Vector3(1.0, -0.4, -0.4), "palm", "drape")
		if note > 0.45:
			p.pen_kind = "biro"
			p.pen_at = p.ik_at_r
	# ---- 包东西：货搁在纸上，左一折右一折，绳子绕两道，一勒，打个扣，摞到边上
	var job := {"kind": "own_till", "top": c.y, "at": c.z, "digits": sum.digits, "stack": n % 4 if pack else 2}
	var wrap := _beat(q, 0.485, 0.510, 0.965, 0.990) if pack else 0.0
	var P := c + Works.WRAP * H
	if wrap > 0.0:
		var v := (q - 0.50) / 0.47
		var put := smoothstep(0.02, 0.14, v)
		var fl := smoothstep(0.20, 0.31, v)
		var fr := smoothstep(0.33, 0.44, v)
		var fold := 0.5 * fl + 0.5 * fr
		var wind := _beat(v, 0.46, 0.50, 0.66, 0.68)
		var tug := _beat(v, 0.67, 0.71, 0.79, 0.82)
		var send := smoothstep(0.85, 0.95, v)
		job.fold = fold
		if v > 0.02 and v < 0.985:
			job.goods = P - c + Vector3(0.0, 0.002 + 0.050 * (1.0 - put), -0.055 * (1.0 - put)) * H
			var gone := P.lerp(c + (Works.PILE + Vector3(0, Works.PACK.y * (n % 4), 0)) * H, send) + Vector3(0, 0.050 * sin(send * PI), 0) * H
			if fold > 0.42:
				job.pack = gone - c
				job.tied = v > 0.62
			for sg: float in [1.0, -1.0]:
				var mine := fl if sg > 0.0 else fr
				var half := Works.PACK.x * 0.5 + 0.010
				# 折：从纸边掀起来，往中间一压，顺手抹平
				var edge := P + Vector3(sg * lerpf(0.074, 0.018, mine), 0.012 + 0.052 * sin(mine * PI) + 0.024 * mine, 0.004) * H
				edge = edge.lerp(P + Vector3(sg * half, 0.024, 0.0) * H, smoothstep(0.44, 0.49, v))
				if v < 0.20:
					edge = P + Vector3(sg * 0.042, 0.030 + 0.050 * (1.0 - put), -0.055 * (1.0 - put)) * H
				# 绕绳：右手捏着绳头画圈，左手按着
				if sg < 0.0:
					var loop := (v - 0.48) / 0.18 * TAU * 2.0
					edge = edge.lerp(P + Vector3(0.012 + 0.052 * cos(loop), 0.052 + 0.016 * sin(loop * 0.5), 0.040 * sin(loop)) * H, wind)
				else:
					edge = edge.lerp(P + Vector3(0.010, Works.PACK.y + 0.008, 0.0) * H, wind)
				edge = edge.lerp(P + Vector3(sg * (0.030 + 0.050 * smoothstep(0.71, 0.76, v)), Works.PACK.y + 0.016 + 0.010 * smoothstep(0.71, 0.76, v), 0.0) * H, tug)
				if v > 0.82:
					edge = edge.lerp(gone + Vector3(sg * half, 0.020, 0.0) * H, smoothstep(0.82, 0.86, v))
				var pinch := wind > 0.4 and sg < 0.0 or tug > 0.3
				_to(p, sg, wrap, edge, Vector3(-sg * 0.42, -0.38, 0.82), Vector3(-sg * 0.80, -0.55, -0.10), Vector3(sg, -0.40, -0.40), "pinch" if pinch else "tips", "pinch" if pinch else "soft")
	p.own_job = job
	# ---- 身子、眼睛
	f._stand(p, 0.18 * sin(t * 0.55) + 0.40 * note - 0.45 * wrap, -fd, 1.1)
	f._bend(p, 0.12 + 0.05 * note + 0.05 * wrap, 0.04 + 0.32 * note - 0.24 * wrap, 0.0, 0.5)
	var read := float(sum.wait) * tally
	_add(p, "neck", Vector3(0.10, 0.10 + 0.20 * maxf(read, note) - 0.16 * wrap, 0.03 * sin(t * 0.7)))
	p.look = Vector2(-0.02, -0.62).lerp(Vector2(0.45, -0.58), maxf(read, note)).lerp(Vector2(-0.30, -0.62), wrap)
	p.smile = 0.18 + 0.16 * wrap
	p.press = 0.15 * tally
	p.open = 0.10 * tally * (1.0 - read) * absf(sin(t * 5.3))            # 嘴里念着数
	p.brow_knit = 0.20 * tally * (1.0 - f.skill)
	match what:
		"lost":
			# 算岔了：手停在半道，挠头，回头再对一遍
			var stop := _beat(u, 0.1, 0.4, 3.6, 4.2)
			var rub := _beat(u, 0.6, 1.1, 2.6, 3.2)
			_to(p, -1.0, rub, f._on_head(Vector3(-0.62 + 0.05 * sin(u * 11.0), 0.92, 0.42)), Vector3(0.45, 0.72, -0.40), Vector3(0.55, -0.70, -0.30), Vector3(-1.0, -0.2, 0.3), "tips", "soft")
			_add(p, "neck", Vector3(0.0, 0.20 * stop, -0.12 * rub))
			p.look = (p.look as Vector2).lerp(Vector2(0.45, -0.55), stop)
			p.brow_knit = 0.65 * stop
			p.brow_up = 0.35 * rub
			p.press = 0.4 * rub
			p.open = 0.0
			p.smile = lerpf(float(p.smile), -0.25, e)
		"fast":
			# 眼睛不看盘，手指头自己跑，噼里啪啦
			var go := _beat(u, 0.3, 0.6, 3.3, 3.8)
			var run := fposmod(u * 1.1, 1.0)
			_to(p, -1.0, go, desk + Vector3(lerpf(0.060, -0.065, run), 0.0165 + 0.009 * absf(sin(u * 21.0)), Works.BEAM - 0.010 + 0.008 * sin(u * 21.0)) * H, Vector3(0.36, -0.72, 0.60), Vector3(0.42, -0.80, -0.42), Vector3(-1.0, -0.45, -0.35), "tips", "tap")
			_add(p, "neck", Vector3(-0.26 * go, 0.12 * go * sin(u * 1.6), 0.05 * go))
			p.look = (p.look as Vector2).lerp(Vector2(0.25 * sin(u * 1.6), 0.02), go)
			p.smile = lerpf(float(p.smile), 0.60, go)
			p.smirk = 0.45 * go
			p.brow_up = 0.35 * go
			p.open = 0.0
		"count":
			# 数钱：左手攥着一沓，右手拇指一张一张捻
			var up := _beat(u, 0.3, 0.9, 4.0, 4.7)
			var hold: Vector3 = f._on_chest(Vector3(0.036, -0.105, 0.205) * H)
			_to(p, 1.0, up, hold, Vector3(-0.42, 0.34, 0.84), Vector3(-0.35, 0.55, -0.75), Vector3(1.0, -0.8, -0.2), "pinch", "pinch")
			var one := fposmod(u * lerpf(2.2, 4.6, f.skill), 1.0)
			_to(p, -1.0, up, hold + Vector3(-0.030 - 0.018 * one, 0.048 - 0.020 * one, 0.012 + 0.010 * sin(one * PI)) * H, Vector3(0.68, 0.10, 0.70), Vector3(0.55, -0.35, -0.70), Vector3(-1.0, -0.8, -0.2), "pinch", "pinch")
			if u > 0.55 and u < 4.45:
				p.prop = "notes"
				p.prop_at = p.ik_at_l
				p.prop_way = Basis(Vector3.UP, 0.25) * Basis(Vector3.RIGHT, 2.35)
				p.flick = one
			p.look = (p.look as Vector2).lerp(Vector2(0.02, -0.50), up)
			_add(p, "neck", Vector3(-0.04 * up, -0.10 * up, 0.0))
			p.open = 0.13 * up * absf(sin(u * 9.0))
			p.smile = lerpf(float(p.smile), 0.45, _beat(u, 3.4, 3.8, 4.4, 4.8))
			p.brow_up = 0.2 * up
		"dust":
			# 手一胡噜，把台面抹干净，拍拍手
			var wipe := _beat(u, 0.3, 0.7, 1.9, 2.3)
			_to(p, 1.0, wipe, c + Vector3(0.02 + 0.10 * sin(u * 4.4), 0.010, -0.066) * H, Vector3(-0.55, -0.15, 0.82), Vector3(0, -1, 0), Vector3(1.0, -0.4, -0.4), "palm", "flat")
			var clap := _beat(u, 2.1, 2.5, 3.2, 3.6)
			var gap := 0.010 + 0.030 * absf(sin(u * 10.0))
			for sg: float in [1.0, -1.0]:
				_to(p, sg, clap, f._on_chest(Vector3(sg * gap, -0.060 + sg * 0.010, 0.200) * H), Vector3(-sg * 0.15, 0.45, 0.85), Vector3(-sg, 0, 0), Vector3(sg, -0.8, -0.1), "palm", "flat")
			p.smile = lerpf(float(p.smile), 0.40, clap)
		"tired":
			_ease_back(p, u)


## 算盘上这会儿是多少：每笔加一个数，从高位拨到低位，一位一下。返回 {digits 十三位, col 手在第几档, tick 这一拨走了几成, wait 几分在看账本, line 第几笔}
func _sums(n: int, at: float, live: float) -> Dictionary:
	var k := int(at)
	var v := at - k
	var total := 0
	var add := 0
	for i in k + 1:
		add = 100 + (hash("%s%d,%d" % [f.role, n, i]) & 0x7fffffff) % 89900
		if i < k:
			total += add
	var figure := str(add)
	var places := figure.length()
	var wait := 1.0 - smoothstep(0.24, 0.32, v) + smoothstep(0.92, 1.0, v)       # 先瞅一眼账本
	var step := clampf((v - 0.30) / 0.62, 0.0, 0.9999) * places
	var done := int(step)
	var tick := step - done
	var part := 0
	for i in done + (1 if tick > 0.5 and v > 0.30 else 0):
		part += int(figure[i]) * int(pow(10, places - 1 - i))
	var text := str(total + part) if live > 0.5 or at > 0.0 else "0"
	return {"digits": text.lpad(Works.RODS, "0"), "col": float(Works.RODS - places + done), "tick": tick if v > 0.30 and v < 0.92 else 0.0, "wait": wait, "line": k}


# ======================================================================
# 大夫查房：站着写病历，抽出片子对着光看，体温计甩三下，横过来读
# ======================================================================

const ROUNDS := 42.0

func _ward(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var fd := float(dir)
	var now: Dictionary = pursuit._now("ward", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	var T := ROUNDS * lerpf(1.12, 0.94, f.skill)
	var w := _worked("ward", t, e > 0.02) + (0.0 if dir > 0 else T * 0.5)
	var s := fmod(w, T)
	var q := s / T
	p.yaw = f._facing(fd * deg_to_rad(28.0))
	var film := _beat(q, 0.415, 0.455, 0.655, 0.690)
	var glass := _beat(q, 0.700, 0.735, 0.950, 0.985)
	var chart := 1.0 - maxf(film, glass)
	if chart < 0.95 and what in ["neck", "yawn"]:
		what = "kind"          # 手里举着片子就别去揉脖子了，拿着它冲病人比划两句
	var seat: bool = f.place.has("seat")
	if seat:
		pursuit._seated(p)
	else:
		f._stand(p, clampf(1.5 * sin(t * 0.33), -0.80, 0.80), -fd)
	# ---- 病历夹：左小臂托着，右手写，写两行抬头想一想
	var pad: Vector3 = f._on_chest(Vector3(0.034, -0.150, 0.158) * H)
	var way := Basis(Vector3.UP, PI - 0.14) * Basis(Vector3.RIGHT, -1.00)      # 纸面冲着自己，夹子朝外
	# 看片子、量体温的时候夹子放低，垂在身边
	var low := Vector3(0.128, 0.500, 0.075) * H if not seat else Vector3(0.060 * H, pursuit._lap(p) + 0.075 * H, 0.160 * H)
	var down := maxf(film, glass)
	var at := pad.lerp(low, down)
	var turn := way.get_rotation_quaternion().slerp((Basis(Vector3.UP, 1.45) * Basis(Vector3.BACK, PI)).get_rotation_quaternion(), down)
	p.prop = "clipboard"
	p.prop_at = at
	p.prop_way = Basis(turn)
	var under := at + Basis(turn) * (Vector3(lerpf(-0.046, 0.0, down), lerpf(0.026, -0.026, down), -0.007) * H)
	f._hand(p, 1.0, under, Vector3(-0.62, 0.22, 0.75).lerp(Vector3(-0.10, -0.95, 0.20), down), (Basis(turn) * Vector3(0, 0, 1)), Vector3(1.0, -0.95, -0.35), "palm", "hold")
	var think := _beat(q, 0.150, 0.175, 0.215, 0.235) + _beat(q, 0.330, 0.350, 0.385, 0.400)
	var pen := fposmod(s * 0.52, 1.0)
	var across := smoothstep(0.0, 0.86, pen) - smoothstep(0.90, 1.0, pen)
	var row := fposmod(floorf(s * 0.52), 6.0)
	var dot := pad + way * (Vector3(-0.034 + 0.066 * across + 0.0022 * sin(s * 26.0), 0.072 - 0.0135 * row + 0.0022 * sin(s * 33.0), 0.0165 + 0.010 * smoothstep(0.87, 0.93, pen)) * H)
	f._hand(p, -1.0, dot, Vector3(0.52, 0.10, 0.80), Vector3(0.62, -0.72, -0.30), Vector3(-1.0, -0.85, -0.25), "pinch", "pinch")
	last.pen = (way.inverse() * (dot - pad)).z / H
	# 想：笔杆点着下巴
	_to(p, -1.0, think * chart, f._on_head(Vector3(-0.16, -1.02, 1.12 + 0.05 * sin(s * 6.0))), Vector3(0.30, 0.86, -0.30), Vector3(0.50, 0.10, -0.85), Vector3(-0.7, -1.0, 0.3), "pinch", "pinch")
	if chart > 0.45:
		p.pen_kind = "biro"
		p.pen_at = p.ik_at_r
	# ---- 片子：从夹子后头抽出来，举高了冲着亮处，脑袋一歪一歪地看
	if film > 0.004:
		var high: Vector3 = f._on_head(Vector3(-1.75 + 0.10 * sin(s * 0.9), -0.45, 2.45))
		_to(p, -1.0, film, high, Vector3(0.30, 0.80, 0.50), Vector3(0.60, 0.10, -0.75), Vector3(-1.0, -0.8, -0.1), "pinch", "pinch")
		if film > 0.35:
			p.tool = "film"
			p.stick_at = p.ik_at_r
			p.stick_tip = (p.ik_at_r as Vector3) + Vector3(0.0, 1.0, 0.0) * 0.1 * H
			p.stick_way = Basis(Vector3.UP, 0.22 + 0.10 * sin(s * 0.9)) * Basis(Vector3.RIGHT, 0.12) * Basis(Vector3.BACK, PI)
	# ---- 体温计：胸前口袋里抽出来，手腕甩三下，横在眼前慢慢转着找那条水银线
	if glass > 0.004:
		var v := (q - 0.72) / 0.24
		var shake := _beat(v, 0.14, 0.20, 0.44, 0.50)
		var read := _beat(v, 0.50, 0.60, 0.92, 1.0)
		var snap := sin((v - 0.17) * T * 0.24 * TAU * 2.1)
		var grab: Vector3 = f._on_chest(Vector3(-0.060, 0.010, 0.100) * H)
		var out: Vector3 = f._on_chest(Vector3(-0.150, 0.010 + 0.034 * snap, 0.205) * H)
		var eye: Vector3 = f._on_head(Vector3(-0.42, 0.02, 2.05))
		_to(p, -1.0, glass, grab.lerp(out, shake).lerp(eye, read), Vector3(0.45, 0.45, 0.50).lerp(Vector3(0.10, 0.10 + 0.85 * snap, 0.90), shake).lerp(Vector3(0.62, 0.70, 0.10), read), Vector3(0.55, 0.05, -0.80).lerp(Vector3(0.80, -0.50, 0.0), shake).lerp(Vector3(0.40, 0.0, -0.90), read), Vector3(-1.0, -0.8, -0.2), "pinch", "pinch")
		if glass > 0.45:
			p.tool = "mercury"
			p.stick_at = p.ik_at_r
			p.stick_tip = (p.ik_at_r as Vector3) + Vector3(0.0, -1.0, 0.1).lerp(Vector3(0.15, 0.1 + 0.9 * snap, 0.9), shake).lerp(Vector3(1.0, 0.05, 0.0), read) * 0.1 * H
		p.squint = 0.55 * read
		p.press = 0.30 * shake
		var fine: bool = int(floorf(w / T)) % 3 != 1
		p.smile = lerpf(0.14, 0.50 if fine else -0.20, _beat(v, 0.76, 0.84, 1.0, 1.1))
		p.brow_knit = 0.0 if fine else 0.45 * _beat(v, 0.74, 0.82, 1.0, 1.1)
		_add(p, "neck", Vector3(0.12 * _beat(v, 0.80, 0.84, 0.95, 1.0) * absf(sin(s * 4.0)) if fine else 0.0, 0.0, 0.10 * read))
		p.look = Vector2(-0.10, -0.40).lerp(Vector2(-0.12, 0.0), read)
	else:
		p.smile = 0.14
		p.look = Vector2(0.05, -0.58).lerp(Vector2(-fd * 0.30, 0.22), think).lerp(Vector2(-0.10, 0.30), film)
		p.brow_knit = 0.22 * think + 0.30 * film
		p.squint = 0.40 * film
		p.brow_up = 0.25 * think
	f._bend(p, 0.07 * chart - 0.05 * film, 0.04 * chart - 0.08 * film, 0.0, 0.3)
	_add(p, "neck", Vector3(0.17 * chart * (1.0 - think) - 0.16 * film, 0.05 - 0.10 * film, 0.05 * sin(t * 0.5) + 0.13 * film * sin(s * 0.9)))
	match what:
		"watch":
			# 抬手腕看一眼表：该去下一床了
			var up := _beat(u, 0.3, 0.8, 2.0, 2.6)
			_to(p, -1.0, up, f._on_chest(Vector3(-0.010, -0.020, 0.200) * H), Vector3(0.95, 0.15, 0.10), Vector3(0.0, -0.45, -0.88), Vector3(-1.0, -0.6, 0.1), "wrist", "fist")
			p.look = (p.look as Vector2).lerp(Vector2(-0.05, -0.50), up)
			_add(p, "neck", Vector3(0.05 * up, 0.0, 0.0))
			p.brow_up = 0.45 * _beat(u, 1.0, 1.3, 2.4, 2.9)
			p.wide = 0.35 * _beat(u, 1.0, 1.3, 1.9, 2.4)
			p.open = 0.14 * _beat(u, 1.0, 1.3, 1.9, 2.4)
		"neck":
			# 值了一宿班，揉揉后脖颈，脑袋绕一圈
			var on := _beat(u, 0.3, 0.9, 3.0, 3.7)
			_to(p, -1.0, on, f._on_head(Vector3(-0.42, -0.95 + 0.06 * sin(u * 7.0), -0.72)), Vector3(0.70, 0.45, -0.55), Vector3(0.20, -0.20, 0.95), Vector3(-1.0, 0.4, 0.4), "palm", "drape")
			_add(p, "neck", Vector3(0.12 * on * cos(u * 2.6), 0.0, 0.20 * on * sin(u * 2.6)))
			p.blink = 0.92 * _beat(u, 0.9, 1.3, 2.8, 3.2)
			p.brow_knit = 0.30 * on
			p.open = 0.10 * on
		"yawn":
			# 打个哈欠，拿手背挡着
			var big := _beat(u, 0.6, 1.2, 2.4, 3.0)
			_to(p, -1.0, _beat(u, 0.4, 1.0, 2.7, 3.3), pursuit._lips() + Vector3(-0.010, -0.004, 0.030) * H, Vector3(0.85, 0.45, 0.0), Vector3(0.10, 0.10, 1.0), Vector3(-0.9, -0.9, 0.2), "palm", "soft")
			f._bend(p, -0.10 * big, 0, 0, 0.8)
			p.open = 0.80 * big
			p.blink = 0.95 * _beat(u, 0.8, 1.2, 2.5, 3.1)
			p.brow_up = 0.5 * big
			p.tear = 0.3 * _beat(u, 2.0, 2.4, 3.4, 3.9)
		"kind":
			# 冲着病床上那位笑一笑，点点头：没事儿，养两天就好
			var turn_ := _beat(u, 0.3, 0.8, 3.0, 3.6)
			var hand := _beat(u, 0.7, 1.2, 2.6, 3.2)
			_to(p, -1.0, hand, f._on_chest(Vector3(-0.130, -0.060 + 0.022 * sin(u * 6.0), 0.190) * H), Vector3(0.05, 0.10, 0.99), Vector3(0.15, -0.98, 0.0), Vector3(-1.0, -0.8, -0.1), "palm", "open")
			_add(p, "neck", Vector3(-0.12 * turn_ + 0.10 * _beat(u, 1.2, 1.5, 2.6, 2.9) * absf(sin(u * 4.2)), fd * 0.22 * turn_, 0.08 * turn_))
			p.look = (p.look as Vector2).lerp(Vector2(fd * 0.35, -0.15), turn_)
			p.open = hand * (0.06 + 0.24 * absf(sin(u * 8.3)))
			p.round = 0.35 * hand * maxf(0.0, sin(u * 5.1))
			p.smile = lerpf(float(p.smile), 0.65, turn_)
			p.happy = 0.45 * turn_
			p.brow_up = 0.35 * turn_
	if what != "" and p.has("pen_at"):
		p.pen_at = p.ik_at_r
	if what != "" and p.has("stick_at"):
		p.stick_at = p.ik_at_r
