extends RefCounted
## 念书那一路里站着的、写着的几样：踱着步背书、黑板前讲题、给人讲书、滴定记数、伏案写、站着画大画。坐着看书在 pursuit3d.gd。
## 花样也在 pursuit3d.gd 的 DECK 里发牌，这里只管怎么摆（docs/MOTION.md「一直做一件事」）
##
## 黑板和大画布钉在地上，不跟着人转：人侧着身写、转过来讲、退半步看，脚是一步一步倒过去的（_tread）。
## 有凳子的地方站不开，讲题、做课题就换成伏案写，画大的换成支画架画
const Gear := preload("res://scripts/world3d/gear3d.gd")
const Rank := preload("res://scripts/world3d/rank3d.gd")
const ALL := ["recite", "chalk", "tell", "lab", "pen", "mural"]

var f: Node3D
var pursuit: RefCounted      ## pursuit3d.gd，发牌的在那边
var last_rows := 0.0         ## 黑板上写到第几行、正在讲几分、这一行写了几成（单测量粉笔头落得准不准）
var last_talk := 0.0
var last_ink := 0.0
var _done := {}              ## 哪件事 → [上一帧第几秒, 真干了几秒]


func _init(figure: Node3D, owner: RefCounted) -> void:
	f = figure
	pursuit = owner


func play(p: Dictionary, what: String, t: float, dir: int) -> void:
	call("_" + what, p, t, dir)
	if what == "lab":
		pursuit._stoop(p, t)          # 腿长的够不着台面，身子放低一点


static func _beat(u: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, u) * (1.0 - smoothstep(c, d, u))


func _add(p: Dictionary, k: String, v: Vector3) -> void:
	f._add(p, k, v)


var _stepping := false       ## 脚正倒到半道上

## 干了几秒活：演花样的时候手停着，黑板上的字、滴下去的水也停着；步子迈到半道上的先迈完，不劈着腿停在那儿
func _worked(what: String, t: float, busy: bool) -> float:
	var was: Array = _done.get(what, [t, t])
	var d := t - float(was[0])
	if d < 0.0 or d > 1.0:
		was = [t, t]
		d = 0.0
	_done[what] = [t, float(was[1]) + (0.0 if busy and not _stepping else d)]
	return _done[what][1]


# ======================================================================
# 脚下：一步一步倒
# ======================================================================

const STEP := 0.46       ## 一步几秒

## 钉在地上的一点、一个方向（x 朝镜头的右边，z 朝镜头，米），换到小人自己的坐标
func _fixed(v: Vector3) -> Vector3:
	return Basis(Vector3.UP, -float(f._yaw)) * v


## 照脚印走：falls 是 [[第几秒起步, 哪只脚（1 左 -1 右）, x, z, 朝哪], …]，x、z 单位是身高，说的是迈完这步身子该在哪；一圈 L 秒，头尾接得上。
## long 是一步几秒。胯在两只脚当中、往踩着的那只脚上靠，身子朝哪也由两只脚定
func _tread(p: Dictionary, falls: Array, u: float, L: float, long := STEP) -> void:
	var H: float = f.height
	var hh: float = f._spec.hip_half
	var now := {}
	_stepping = falls.any(func(q: Array) -> bool: return absf(wrapf(u - float(q[0]) - 0.15, -L * 0.5, L * 0.5)) < 0.36)
	for sg: float in [1.0, -1.0]:
		var mine := falls.filter(func(q: Array) -> bool: return float(q[1]) == sg)
		var i := mine.size() - 1
		var past := u + L
		for k in mine.size():
			if float(mine[k][0]) <= u:
				i = k
				past = u
		var to: Array = mine[i]
		var from: Array = mine[posmod(i - 1, mine.size())]
		var v := clampf((past - float(to[0])) / long, 0.0, 1.0)
		var go := smoothstep(0.0, 1.0, v)
		var far := Vector2(float(to[2]) - float(from[2]), float(to[3]) - float(from[3])).length() + absf(angle_difference(from[4], to[4])) * 0.10
		var yaw := lerp_angle(float(from[4]), float(to[4]), go)
		var c := Vector3(lerpf(from[2], to[2], go), 0.0, lerpf(from[3], to[3], go)) * H
		now[sg] = [c, yaw, sin(PI * v) * minf(far / 0.10, 1.0)]
	var turn := lerp_angle(float(now[1.0][1]), float(now[-1.0][1]), 0.5)
	p.yaw = turn
	var lean: float = (float(now[-1.0][2]) - float(now[1.0][2])) * hh * 0.45      # 抬哪只脚，胯就靠到另一边
	var hip := _fixed(((now[1.0][0] as Vector3) + (now[-1.0][0] as Vector3)) * 0.5)
	p.x = float(p.get("x", 0.0)) + hip.x + lean
	p.z = float(p.get("z", 0.0)) + hip.z + float({"childhood": 0.022, "old": 0.0}.get(f.stage, 0.026)) * H
	var feet := []
	for sg: float in [1.0, -1.0]:
		var at: Vector3 = _fixed((now[sg][0] as Vector3) + Basis(Vector3.UP, float(now[sg][1])) * Vector3(sg * hh * 0.82, 0.0, (0.010 - 0.012 * sg) * H))
		var up: float = now[sg][2]
		at.y = 0.030 * H * up
		feet.append([sg, at, 0.26 * up, 0.20 + sg * angle_difference(f._yaw, now[sg][1])])
	f._plant(p, feet, 0.972 if f.stage == "old" else 0.988)


## 讲话的嘴：一句话两三秒，字有大有小，句子当中喘口气
func _talk(p: Dictionary, t: float, e: float) -> float:
	var say := _beat(fmod(t, 3.3), 0.05, 0.25, 2.5, 2.8) * e
	var word := absf(sin(t * 9.1)) * (0.62 + 0.38 * sin(t * 3.7 + 1.0))
	p.open = maxf(float(p.get("open", 0.0)), say * (0.08 + 0.40 * word))
	p.round = maxf(float(p.get("round", 0.0)), 0.40 * say * maxf(0.0, sin(t * 5.3)))
	return say


## 看 TA 那边：-1 左边 1 右边，隔着远近都算；TA 不在跟前就看着镜头这头（底下坐着的人）
func _crowd(t: float, dir: int) -> float:
	var sweep := 0.45 * sin(t * 0.7) + 0.20 * sin(t * 1.9)
	return lerpf(sweep, float(dir) * 0.45, 0.6) if (f.mate as Vector3).is_finite() else sweep


# ======================================================================
# 踱着步背书：看一眼，抬起头来念，念不下去再低头看一眼。背得熟的眼睛闭着、书放下了还在往下念
# ======================================================================

const PACE := 21.0
## 往那头走三步，站住念一阵，掉头走回来，再站住
const TRAIL := [
	[0.0, -1.0, -0.06, 0.0, 1.05], [0.62, 1.0, 0.04, 0.0, 1.05], [1.24, -1.0, 0.14, 0.0, 0.95], [1.86, 1.0, 0.14, 0.01, 0.42], [2.5, -1.0, 0.14, 0.01, 0.42],
	[10.0, -1.0, 0.12, 0.01, -0.50], [10.5, 1.0, 0.06, 0.0, -1.05], [11.12, -1.0, -0.04, 0.0, -1.05], [11.74, 1.0, -0.14, 0.0, -0.95], [12.36, -1.0, -0.14, 0.01, -0.42], [13.0, 1.0, -0.14, 0.01, -0.42],
	[20.4, 1.0, -0.13, 0.01, 0.50]]

func _recite(p: Dictionary, t: float, dir: int) -> void:
	if f.place.has("seat"):
		pursuit._pore(p, t, dir)
		return
	var H: float = f.height
	var fd := float(dir)
	var now: Dictionary = pursuit._now("recite", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	var w := _worked("recite", t, e > 0.02)
	_tread(p, TRAIL, fposmod(w * (0.82 if f.stage == "old" else 1.0) + (0.0 if dir > 0 else PACE * 0.5), PACE), PACE)
	# 一段：低头看几眼，抬头念一长句。生手看得多念得少
	var T := 8.4
	var v := fmod(t, T)
	var read := lerpf(0.52, 0.22, f.skill) * T
	var eyes := (1.0 - smoothstep(read - 0.4, read, v)) + smoothstep(T - 0.4, T, v)      # 1 眼睛在书上
	if e > 0.0 and what in ["fluent", "stuck", "count"]:
		eyes *= 1.0 - e
	var say := 1.0 - eyes
	f._bend(p, 0.05 * eyes - 0.04 * say, 0.03 * sin(t * 0.8), 0.030 * sin(t * 1.05) * say, 0.2)
	_add(p, "neck", Vector3(0.22 * eyes - 0.13 * say, 0.10 * eyes - fd * 0.08 * say, 0.07 * sin(t * 1.05) * say))
	# 左手捧着书：看的时候端起来，念的时候搁低，胳膊还弯着
	var book: Vector3 = f._on_chest(Vector3(0.040, lerpf(-0.125, -0.050, eyes), lerpf(0.150, 0.190, eyes)) * H)
	f._hand(p, 1.0, book + Vector3(0.022, -0.026, 0.014) * H, Vector3(-0.66, 0.35, 0.62), Vector3(-0.20, 0.85, -0.45), Vector3(1.0, -1.0, 0.0), "palm", "cup")
	p.prop = "book"
	p.prop_at = book
	p.prop_rot = Vector3(lerpf(1.18, 0.86, eyes), -0.10, 0.0)
	p.leaf = -1.0
	# 右手：看的时候扶着书边，念的时候跟着字一下一下地点
	var tap := absf(sin(t * 3.4))
	f._hand(p, -1.0, book + Vector3(-0.072, -0.018, -0.004) * H, Vector3(0.45, 0.45, 0.75), Vector3(0.35, 0.75, -0.50), Vector3(-0.8, -1.0, 0.0), "palm", "drape")
	pursuit._to(p, -1.0, say, f._on_chest(Vector3(-0.115, -0.085 + 0.030 * tap, 0.185) * H), Vector3(0.15, 0.10 + 0.25 * tap, 0.92), Vector3(0.55, -0.70, 0.0), Vector3(-1.0, -0.9, 0.0), "palm", "soft")
	_talk(p, t, say)
	p.open = float(p.get("open", 0.0)) + 0.07 * eyes * maxf(0.0, sin(t * 8.0))
	p.look = Vector2(0.20 - 0.40 * fmod(t * 0.55, 1.0), -0.62).lerp(Vector2(fd * 0.22, 0.34), say)      # 想词儿的时候眼睛往上、往旁边走
	p.blink = 0.92 * _beat(v, read + 0.8, read + 1.3, T - 1.8, T - 1.1) * smoothstep(0.35, 0.75, f.skill)
	p.brow_up = 0.30 * say
	p.brow_knit = 0.16 * eyes
	p.smile = 0.16
	match what:
		"stuck":
			# 卡住了：仰着脸使劲想，拳头敲两下脑门，偷偷瞄一眼书，哦——
			var think := _beat(u, 0.2, 0.7, 2.7, 3.0)
			var peek := _beat(u, 2.7, 3.0, 3.5, 3.8)
			var oh := _beat(u, 3.6, 3.8, 4.7, 5.1)
			var knock := _beat(u, 0.8, 1.2, 2.4, 2.8)
			pursuit._to(p, -1.0, knock, f._on_head(Vector3(-0.55, 0.62 + 0.10 * absf(sin(u * 8.0)), 1.02)), Vector3(0.50, 0.75, -0.30), Vector3(0.30, -0.30, -0.90), Vector3(-1.0, -0.6, 0.3), "palm", "fist")
			_add(p, "neck", Vector3(-0.10 * think + 0.30 * peek + 0.10 * _beat(u, 3.9, 4.05, 4.15, 4.4), 0.0, fd * 0.10 * think))
			p.look = (p.look as Vector2).lerp(Vector2(-fd * 0.40, 0.55), think).lerp(Vector2(0.10, -0.70), peek)
			p.open = lerpf(float(p.open), 0.30 * oh, e)
			p.round = lerpf(float(p.round), 0.8 * oh, e)
			p.press = 0.55 * think
			p.squint = 0.45 * think
			p.brow_knit = 0.55 * think
			p.brow_up = lerpf(0.30, 0.85, oh)
			p.blink = 0.0
			p.smile = lerpf(0.0, 0.50, oh)
		"fluent":
			# 背溜了：书往身后一背，闭着眼摇头晃脑
			var go := e
			f._hand(p, 1.0, f._on_hips(Vector3(0.028, 0.060, -0.105) * H), Vector3(-0.80, -0.45, 0.10), Vector3(0.0, 0.15, -1.0), Vector3(0.9, 0.0, -0.6), "palm", "cup", 1.0)
			var back: Vector3 = p.ik_at_l
			var from := book + Vector3(0.022, -0.026, 0.014) * H
			p.ik_at_l = from.lerp(back, go) + Vector3(0.13 * H, 0.0, 0.0) * sin(go * PI)
			p.prop_at = book.lerp(back + Vector3(-0.045, -0.012, -0.030) * H, go) + Vector3(0.14 * H, 0.0, 0.0) * sin(go * PI)
			p.prop_rot = Vector3(lerpf(1.18, 0.10, go), lerpf(-0.10, 0.0, go), 0.35 * go)
			var ring := u * 2.2
			f._bend(p, 0.0, 0.0, 0.05 * go * sin(ring), 0.0)
			_add(p, "neck", Vector3(0.05 * go * cos(ring), 0.05 * go * sin(ring), 0.13 * go * sin(ring)))
			pursuit._to(p, -1.0, go, f._on_chest(Vector3(-0.130 + 0.035 * cos(ring), -0.030 + 0.040 * sin(ring * 2.0), 0.200) * H), Vector3(0.10, 0.45, 0.80), Vector3(0.60, -0.55, 0.0), Vector3(-1.0, -0.8, 0.0), "palm", "two")
			p.blink = 0.94 * _beat(u, 0.7, 1.1, 4.4, 4.9)
			p.smile = lerpf(0.16, 0.55, go)
			p.brow_up = 0.45 * go
		"count":
			# 掰着指头数要点：一、二、三
			var k := int(clampf(floorf((u - 0.7) / 1.15), 0.0, 2.0))
			var hit := exp(-6.0 * fposmod(u - 0.7, 1.15)) if u > 0.7 else 0.0
			pursuit._to(p, -1.0, e, f._on_chest(Vector3(-0.128, 0.050 - 0.022 * hit, 0.190) * H), Vector3(0.05, 0.96, 0.12), Vector3(0.25, 0.05, 0.95), Vector3(-0.9, -1.0, 0.0), "palm", ["point", "two", "open"][k])
			_add(p, "neck", Vector3(0.07 * hit, -0.12 * e, 0.0))
			p.look = (p.look as Vector2).lerp(Vector2(-0.30, 0.02), e)
			p.brow_up = 0.45 * e
		"air":
			# 早上的空气好：书搁低，胸口一挺，深吸一口，肩膀落下来
			var in_ := _beat(u, 0.5, 1.7, 2.3, 3.4)
			f._bend(p, -0.13 * in_, 0.0, 0.0, 0.7)
			_add(p, "cl_l", Vector3(0, 0, 0.09 * in_))
			_add(p, "cl_r", Vector3(0, 0, -0.09 * in_))
			pursuit._to(p, -1.0, e, f._on_hips(Vector3(-0.165 - 0.045 * in_, 0.0 + 0.030 * in_, 0.0) * H), Vector3(-0.35, -0.90, 0.10), Vector3(0.35, 0.10, 0.90), Vector3(-1.0, 0.0, -0.4), "palm", "open")
			p.look = (p.look as Vector2).lerp(Vector2(fd * 0.1, 0.25), e)
			p.blink = 0.95 * _beat(u, 0.6, 1.1, 2.3, 2.9)
			p.open = lerpf(float(p.open), 0.22 * _beat(u, 2.4, 2.7, 3.2, 3.7), e)
			p.smile = lerpf(0.16, 0.50, e)


# ======================================================================
# 黑板前讲题：侧着身写，胳膊伸出去，不拿后背挡着人；写完两行转过来讲，讲完再写三行，再讲，擦掉，下一题
# ======================================================================

const LESSON := 44.0
const SIDE := -1.38                          ## 写字的时候朝哪：侧脸对着人
const HERE := Vector2(0.062, 0.006)           ## 写字站哪
const FRONT := Vector2(0.105, 0.045)         ## 讲的时候往外让半步，把字露出来

func _chalk(p: Dictionary, t: float, dir: int) -> void:
	if f.place.has("seat"):
		_pen(p, t, dir)
		return
	var H: float = f.height
	var now: Dictionary = pursuit._now("chalk", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	var T := LESSON * lerpf(1.15, 0.85, f.skill)
	var w := _worked("chalk", t, e > 0.02)
	var n := int(floorf(w / T))
	var q := fmod(w, T)
	var out := 0.24 if dir > 0 else -0.16      # 讲的时候脸朝哪头偏
	var a := 0.24 * T
	var b := 0.47 * T
	var c := 0.76 * T
	var d := 0.90 * T
	_tread(p, [[a, 1.0, 0.07, 0.03, -0.85], [a + 0.36, -1.0, FRONT.x, FRONT.y, out], [a + 0.72, 1.0, FRONT.x, FRONT.y, out],
		[b, -1.0, 0.07, 0.03, -0.85], [b + 0.36, 1.0, HERE.x, HERE.y, SIDE], [b + 0.72, -1.0, HERE.x, HERE.y, SIDE],
		[c, 1.0, 0.07, 0.03, -0.85], [c + 0.36, -1.0, FRONT.x, FRONT.y, out], [c + 0.72, 1.0, FRONT.x, FRONT.y, out],
		[d, -1.0, 0.07, 0.03, -0.85], [d + 0.36, 1.0, HERE.x, HERE.y, SIDE], [d + 0.72, -1.0, HERE.x, HERE.y, SIDE]], q, T)
	var talk := maxf(_beat(q, a + 0.2, a + 0.9, b - 0.1, b + 0.4), _beat(q, c + 0.2, c + 0.9, d - 0.1, d + 0.4))
	var from := a if q < b + 0.5 else c
	# 写到哪了：五行，一行写八成半的工夫，剩下的抬手回到下一行起头
	var rows := 2.0 * clampf((q - 0.7) / (a - 0.9), 0.0, 1.0) + 3.0 * clampf((q - b - 1.3) / (c - b - 1.5), 0.0, 1.0)
	var wipe := clampf((q - d - 1.2) / (T - d - 1.6), 0.0, 1.0)
	var row := minf(floorf(rows), 4.0)
	var s := rows - row
	var along := minf(s / 0.86, 1.0)
	var back := smoothstep(0.86, 1.0, s) if rows < 4.999 else 0.0
	var spot := _on_board(lerpf(along, 0.0, back), row + back)
	var dab := Vector3(0.0050 * sin(t * 13.0), 0.0085 * sin(t * 17.0) + 0.004 * sin(t * 7.1), 0.0) * H * (1.0 - back)
	var lift := (0.014 * sin(back * PI) + 0.004 * maxf(0.0, sin(t * 6.3))) * H
	if wipe > 0.0:
		spot = _on_board(wipe, 2.0 + 2.4 * sin(wipe * TAU * 2.5))
		dab = Vector3.ZERO
		lift = 0.0
	var tip := _fixed(spot + dab + Vector3(0, 0, lift))
	last_rows = minf(row + along, 5.0)
	last_talk = talk
	last_ink = s
	_slate(p, last_rows, wipe if q > d else 0.0, n)
	_reach(p, tip, wipe > 0.0)
	# 写的那半：人往写字的地方探，眼睛跟着手；熟手隔一阵回头看一眼底下
	var writes := 1.0 - talk
	var over := _beat(fmod(q, 5.2), 3.4, 3.8, 4.5, 4.9) * smoothstep(0.3, 0.7, f.skill) * writes
	f._bend(p, (0.03 + 0.09 * (1.0 - s)) * writes, -0.05 * writes + 0.20 * over, 0.0, 0.0)
	_add(p, "neck", Vector3(-0.04 * writes, -0.12 * writes + 0.75 * over, 0.04 * writes))
	p.look = Vector2(-0.35, 0.05).lerp(Vector2(0.65, 0.0), over)
	p.brow_knit = 0.20 * writes
	p.smile = 0.12 + 0.18 * over
	_explain(p, t, dir, talk, q - from, 1.0 if q > c else 0.0, _on_board(0.2, 0.7 if q < b + 0.5 else 3.2), "chalk")
	match what:
		"ask":
			# 听懂了没有：侧过耳朵、手搁在耳朵后头，听见了点点头
			var ear := _beat(u, 0.3, 0.8, 2.6, 3.1)
			pursuit._to(p, 1.0, ear, f._on_head(Vector3(1.05, 0.05, 0.05)), Vector3(0.10, 0.90, -0.30), Vector3(-0.35, 0.05, 0.95), Vector3(1.0, -0.7, 0.3), "palm", "cup")
			f._bend(p, 0.08 * ear, (0.35 * writes + 0.10) * e, 0.0, 0.2)
			_add(p, "neck", Vector3(0.10 * _beat(u, 3.2, 3.4, 3.5, 3.8) + 0.10 * _beat(u, 3.8, 4.0, 4.1, 4.4), 0.70 * writes * e, -0.12 * ear))
			p.look = (p.look as Vector2).lerp(Vector2(0.30 + 0.30 * writes, 0.0), e)
			p.open = lerpf(float(p.get("open", 0.0)), 0.20 * _beat(u, 0.2, 0.4, 0.7, 0.9), e)
			p.brow_up = lerpf(float(p.get("brow_up", 0.0)), 0.65, e)
			p.smile = lerpf(float(p.smile), 0.70, _beat(u, 2.9, 3.4, 4.6, 5.0))
		"dust":
			# 拍拍手上的粉笔灰，呛着了，扭过头去咳一下
			var clap := _beat(u, 0.3, 0.7, 1.7, 2.1)
			var gap := 0.010 + 0.035 * absf(sin(u * 8.5))
			for sg: float in [1.0, -1.0]:
				pursuit._to(p, sg, clap, f._on_chest(Vector3(sg * gap, -0.070, 0.190) * H), Vector3(-sg * 0.10, 0.55, 0.80), Vector3(-sg, 0.0, 0.0), Vector3(sg, -1.0, 0.0), "palm", "flat")
			var hem := _beat(u, 2.0, 2.4, 3.1, 3.5)
			var cough := hem * maxf(0.0, sin(u * 12.0))
			pursuit._to(p, 1.0, hem, pursuit._lips() + Vector3(0.012, -0.010, 0.026) * H, Vector3(-0.80, 0.50, -0.10), Vector3(-0.10, 0.10, -1.0), Vector3(0.9, -0.9, 0.1), "palm", "fist")
			f._bend(p, 0.07 * cough, 0, 0, 0.4)
			_add(p, "neck", Vector3(0.10 * hem, 0.28 * hem, 0.0))
			p.squint = 0.6 * maxf(hem, 0.5 * clap)
			p.blink = 0.8 * cough
			p.open = lerpf(float(p.get("open", 0.0)), 0.25 * cough, e)
		"stuck":
			# 写着写着不对了：退着看，拿粉笔头蹭蹭脑门，噢，少了个数
			var rub := _beat(u, 0.5, 1.0, 2.7, 3.2)
			var oh := _beat(u, 3.1, 3.3, 4.2, 4.7)
			pursuit._to(p, -1.0, rub, f._on_head(Vector3(-0.86, 0.66 + 0.06 * sin(u * 9.0), 0.52)), Vector3(0.42, 0.75, -0.45), Vector3(0.75, -0.10, -0.55), Vector3(-1.0, -0.4, 0.3), "pinch", "pinch")
			f._bend(p, -0.08 * rub, 0, 0, 0.3)
			_add(p, "neck", Vector3(0.0, -0.25 * talk * e, 0.13 * rub))
			p.look = (p.look as Vector2).lerp(Vector2(-0.55, 0.10), e)
			p.brow_knit = 0.70 * rub
			p.press = 0.5 * rub
			p.open = lerpf(float(p.get("open", 0.0)), 0.35 * oh, e)
			p.brow_up = 0.8 * oh
			p.smile = lerpf(float(p.smile), lerpf(-0.10, 0.60, oh), e)
			p.flush = 0.35 * oh
		"knock":
			# 看这儿：指节在黑板上敲两下，回头看着人，眉毛一挑
			var go := _beat(u, 0.2, 0.7, 2.3, 2.9)
			var rap := maxf(_beat(u, 0.9, 1.0, 1.02, 1.12), _beat(u, 1.25, 1.35, 1.37, 1.47))
			var at := _on_board(0.95, 1.0) + Vector3(0.0, 0.0, 0.040 * (1.0 - rap)) * H
			pursuit._to(p, -1.0, go, _fixed(at), _fixed(Vector3(-0.35, 0.30, -0.88)), _fixed(Vector3(-0.30, -0.90, -0.20)), _fixed(Vector3(0.1, -1.0, 0.6)), "palm", "fist")
			_add(p, "neck", Vector3(0.0, 0.75 * writes * e, 0.0))
			p.look = (p.look as Vector2).lerp(Vector2(0.45 * writes, 0.0), e)
			p.brow_up = lerpf(float(p.get("brow_up", 0.0)), 0.75, e)
			p.smile = lerpf(float(p.smile), 0.40, e)
		"flip":
			# 得意：粉笔往上一抛，翻两个跟头，接住
			var palm_at: Vector3 = f._on_chest(Vector3(-0.115, -0.060, 0.185) * H)
			var air := clampf((u - 1.0) / 0.70, 0.0, 1.0)
			var dip := 0.022 * _beat(u, 0.7, 0.92, 0.94, 1.05) + 0.016 * _beat(u, 1.66, 1.74, 1.78, 2.0)
			pursuit._to(p, -1.0, e, palm_at - Vector3(0, dip, 0) * H, Vector3(0.20, 0.10, 0.92), Vector3(0.10, 1.0, 0.0), Vector3(-1.0, -0.9, 0.0), "palm", "cup" if air < 0.9 else "fist")
			if e > 0.6:
				var up: float = 0.60 * H * air * (1.0 - air)
				p.stick_at = (p.ik_at_r as Vector3) + Vector3(0.0, up + 0.012 * H, 0.0)
				p.stick_tip = p.stick_at + Vector3(sin(air * TAU * 2.0), -cos(air * TAU * 2.0), 0.0) * 0.03 * H
			_add(p, "neck", Vector3(-0.10 * _beat(u, 1.0, 1.25, 1.4, 1.7), -0.10 * e, 0.0))
			p.look = (p.look as Vector2).lerp(Vector2(-0.25, 0.30 * sin(air * PI) - 0.15), e)
			p.smile = lerpf(float(p.smile), 0.75, smoothstep(1.6, 2.0, u) * e)
			p.happy = 0.5 * _beat(u, 1.7, 2.0, 2.8, 3.2)
	if what in ["dust", "stuck", "knock"]:      # 粉笔在手里，手去哪它去哪
		p.stick_tip = (p.stick_tip as Vector3) - (p.stick_at as Vector3) + (p.ik_at_r as Vector3)
		p.stick_at = p.ik_at_r


## 黑板上写字的地方：x 从 0 到 1 是一行的头尾，y 是第几行。钉在地上的坐标（米）
func _on_board(x: float, y: float) -> Vector3:
	return (Gear.SLATE_AT + Vector3(lerpf(Gear.LINES.x, Gear.LINES.y, x), Gear.ROW.x - Gear.ROW.y * y, 0.014)) * f.height


func _slate(p: Dictionary, rows: float, wipe: float, n: int) -> void:
	p.own_slate = {"kind": "own_slate", "at": Gear.SLATE_AT * float(f.height), "put": {"rows": rows, "wipe": wipe, "page": float(n % 7), "neat": f.skill, "subject": 1 if f.role == "mei" else 0}}


## 右手捏着粉笔（擦的时候是板擦）够到黑板上那一点；左手叉腰，生手抱着书
func _reach(p: Dictionary, tip: Vector3, rub: bool) -> void:
	var H: float = f.height
	if rub:
		f._hand(p, -1.0, tip + _fixed(Vector3(0.004, 0.0, 0.030)) * H, _fixed(Vector3(-0.45, 0.80, -0.15)), _fixed(Vector3(0.0, 0.05, -1.0)), _fixed(Vector3(0.5, -1.0, 0.5)), "palm", "flat")
		p.tool = "wiper"
		p.stick_at = tip
		p.stick_tip = tip + _fixed(Vector3(0, 0, -0.01))
	else:
		var hold := tip + _fixed(Vector3(0.012, -0.012, 0.024)) * H
		f._hand(p, -1.0, hold, _fixed(Vector3(-0.42, 0.50, -0.74)), _fixed(Vector3(-0.20, -0.82, -0.50)), _fixed(Vector3(0.45, -1.0, 0.45)), "pinch", "pinch")
		p.tool = "chalk"
		p.stick_at = hold
		p.stick_tip = tip
	if f.skill < 0.35:
		_notes(p, 1.0)
	else:
		f._hand(p, 1.0, f._on_hips(Vector3(float(f._spec.hip_half) * 1.45, 0.050 * H, -0.020 * H)), Vector3(-0.55, -0.45, 0.65), Vector3(-0.90, -0.20, -0.15), Vector3(1.0, 0.0, -0.5), "palm", "drape")


## 左手托着讲义，拢在腰前头
func _notes(p: Dictionary, up: float) -> void:
	var H: float = f.height
	var at: Vector3 = f._on_chest(Vector3(0.062, lerpf(-0.150, -0.075, up), 0.150) * H)
	f._hand(p, 1.0, at + Vector3(0.020, -0.026, 0.012) * H, Vector3(-0.66, 0.35, 0.62), Vector3(-0.20, 0.85, -0.45), Vector3(1.0, -1.0, 0.0), "palm", "cup")
	p.leaf = -1.0
	p.prop = "book"
	p.prop_at = at
	p.prop_rot = Vector3(lerpf(1.15, 0.90, up), -0.15, 0.0)


## 转过来讲 e 分：先指着那一行，再摊开手一句一句说，说到要紧处点一点。at 是指着哪（没有就不指），u 是讲了几秒
func _explain(p: Dictionary, t: float, dir: int, e: float, u: float, seed_: float, at: Variant = null, tool := "") -> void:
	if e < 0.004:
		return
	var H: float = f.height
	var raw: bool = f.skill < 0.35
	var b := t * 1.15
	var line := int(floorf(b / 4.0)) + int(seed_)
	var g := sin(PI * clampf(fposmod(b, 4.0) / 3.7, 0.0, 1.0))
	var sg := -1.0 if raw else (1.0 if line % 2 == 0 else -1.0)
	var way: String = ["offer", "beat", "both", "beat", "offer"][posmod(line, 5)]
	if raw and way == "both":
		way = "beat"
	var was := {}
	for k: String in ["at", "fd", "pn", "pl", "of"]:
		for s: String in ["l", "r"]:
			var key := "ik_%s_%s" % [k, s]
			if p.has(key):
				was[key] = p[key]
	# 没轮着的那只手搁在身前
	for s: float in [1.0, -1.0]:
		f._hand(p, s, f._on_chest(Vector3(s * 0.075, -0.125, 0.140) * H), Vector3(-s * 0.70, 0.10, 0.55), Vector3(-s * 0.3, -0.55, -0.75), Vector3(s, -0.8, -0.1), "palm", "soft")
	pursuit.music._arms(p, way, g, g, sg, t, b)
	if raw:
		_notes(p, 0.35 + 0.65 * _beat(fmod(t, 6.0), 3.8, 4.3, 5.4, 5.8))
	if at != null:
		var show := _beat(u, 0.3, 0.9, 3.0, 3.6)
		var to := _fixed(at)
		var from: Vector3 = f._rel(f.j.sh_r).origin
		var far := minf(from.distance_to(to), 0.93 * (float(f._spec.upper) + float(f._spec.fore)))
		pursuit._to(p, -1.0, show, from + (to - from).normalized() * far, (to - from).normalized(), _fixed(Vector3(0.0, -0.3, 1.0)), Vector3(-0.6, -1.0, -0.2), "palm", "point")
		_add(p, "neck", Vector3(0.0, -0.50 * _beat(u, 0.6, 1.0, 1.7, 2.2) * e, 0.0))
	for key: String in was:
		p[key] = (was[key] as Vector3).slerp(p[key], e) if key.substr(3, 2) in ["fd", "pn", "pl"] else (was[key] as Vector3).lerp(p[key], e)
	if tool != "":
		p.tool = tool
		p.stick_at = p.ik_at_r
		p.stick_tip = (p.ik_at_r as Vector3) + _fixed(Vector3(-0.4, 0.5, -0.6)) * 0.02 * H if e < 0.5 else (p.ik_at_r as Vector3) + (p.ik_fd_r as Vector3) * 0.02 * H
	var say := _talk(p, t, e)
	var crowd := _crowd(t, dir)
	_add(p, "neck", Vector3((0.05 * absf(sin(t * 3.1)) * say - 0.02) * e, crowd * 0.45 * e, 0.05 * sin(t * 1.3) * e))
	f._bend(p, 0.05 * g * e, 0.08 * crowd * e, 0.0, 0.2)
	p.look = (p.get("look", Vector2.ZERO) as Vector2).lerp(Vector2(crowd * 0.5, 0.0), e)
	if raw:
		p.look = (p.look as Vector2).lerp(Vector2(0.25, -0.60), e * _beat(fmod(t, 6.0), 3.9, 4.3, 5.3, 5.7))
	p.brow_up = lerpf(float(p.get("brow_up", 0.0)), 0.20 + 0.40 * g, e)
	p.brow_knit = lerpf(float(p.get("brow_knit", 0.0)), 0.0, e)
	p.smile = lerpf(float(p.get("smile", 0.0)), 0.42 if not raw else 0.22, e)


# ======================================================================
# 给人讲书：没有黑板，站着（坐着）讲，手比画着，说到紧要处压低了嗓子
# ======================================================================

func _tell(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var fd := float(dir)
	var now: Dictionary = pursuit._now("tell", t)
	var e: float = now.e
	var u: float = now.u
	if f.place.has("seat"):
		pursuit._seated(p)
	else:
		f._stand(p, 0.7 * sin(t * 0.42), -fd, 1.1)
	p.yaw = f._facing(fd * deg_to_rad(24.0))
	_explain(p, t, dir, 1.0, t, 0.0)
	match str(now.name):
		"hush":
			# 压低了嗓子：身子往前凑，手指头竖在嘴边，眼珠左右一转
			var sh := _beat(u, 0.9, 1.3, 2.5, 3.0)
			f._bend(p, 0.20 * e, 0.0, 0.0, -0.4)
			pursuit._to(p, -1.0, sh, f._on_head(Vector3(-0.06, -0.86, 1.30)), Vector3(0.20, 0.95, -0.05), Vector3(0.9, 0.0, -0.2), Vector3(-0.8, -1.0, 0.1), "tips", "point")
			p.look = Vector2(0.55 * sin(u * 2.6), 0.0)
			p.open = lerpf(float(p.open), 0.12 * absf(sin(u * 7.0)), e)
			p.round = lerpf(float(p.round), 0.6 * sh, e)
			p.squint = 0.35 * e
			p.brow_up = 0.65 * e
		"bang":
			# 说到要紧处一拍巴掌：众人一惊，自己也绷不住笑
			var hit := smoothstep(0.95, 1.05, u)
			var wide := 0.150 * _beat(u, 0.3, 0.8, 0.85, 1.05) + 0.006 + 0.10 * smoothstep(1.5, 2.3, u)
			for sg: float in [1.0, -1.0]:
				pursuit._to(p, sg, e, f._on_chest(Vector3(sg * wide, -0.015, 0.200) * H), Vector3(-sg * 0.10, 0.45, 0.88), Vector3(-sg, 0.15, 0.0), Vector3(sg, -1.0, 0.0), "palm", "flat")
			f._bend(p, -0.08 * _beat(u, 0.3, 0.8, 0.9, 1.05) + 0.07 * _beat(u, 1.0, 1.08, 1.3, 1.8), 0, 0, 0.4)
			p.wide = 0.8 * _beat(u, 0.9, 1.05, 1.7, 2.2)
			p.open = lerpf(float(p.open), 0.55 * _beat(u, 0.95, 1.05, 1.5, 2.0), e)
			p.brow_up = lerpf(0.3, 0.95, e * hit)
			p.smile = lerpf(float(p.smile), 0.85, _beat(u, 1.7, 2.2, 3.4, 3.8))
			p.happy = 0.6 * _beat(u, 2.0, 2.4, 3.3, 3.7)
		"stroke":
			# 卖个关子：不说了，托着下巴，笑眯眯地看着人
			pursuit._to_chin(p, -1.0, e)
			pursuit._to(p, 1.0, e, f._on_chest(Vector3(-0.040, -0.120, 0.120) * H), Vector3(-0.90, 0.05, 0.25), Vector3(0, 0.3, -1.0), Vector3(1.0, -0.7, 0.0), "palm", "drape")
			p.open = lerpf(float(p.open), 0.0, e)
			p.look = Vector2(0.4 * sin(u * 1.5), 0.05)
			p.smile = lerpf(float(p.smile), 0.70, e)
			p.smirk = 0.4 * e
			p.brow_up = lerpf(float(p.brow_up), 0.55, e)


# ======================================================================
# 做课题：滴定。左手管活塞，右手一圈一圈摇瓶子，眼睛盯着瓶里的颜色；变色了，关上，平着看刻度，记下来
# ======================================================================

const RUN := 32.0
const BENCH_Z := 0.252      ## 台子正中离人多远（身高的几分之几）

func _lab(p: Dictionary, t: float, dir: int) -> void:
	if f.place.has("seat"):
		_pen(p, t, dir)
		return
	var H: float = f.height
	var fd := float(dir)
	var now: Dictionary = pursuit._now("lab", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	var T := RUN * lerpf(1.10, 0.90, f.skill)
	var w := _worked("lab", t, e > 0.02)
	var q := fmod(w, T) / T
	f._stand(p, 0.45 * sin(t * 0.36), -fd, 1.12)
	p.yaw = f._facing(fd * deg_to_rad(28.0))
	var top := Gear.BENCH.y
	var drip := _beat(q, 0.02, 0.05, 0.42, 0.45)           # 滴着
	var show := _beat(q, 0.45, 0.49, 0.56, 0.60)           # 举起来对着光看
	var level := _beat(q, 0.60, 0.64, 0.70, 0.74)          # 平着看刻度
	var note := _beat(q, 0.73, 0.77, 0.93, 0.97)           # 记
	var pink := smoothstep(0.425, 0.445, q) * (1.0 - smoothstep(0.965, 0.995, q)) + 0.55 * _beat(fmod(w, 1.7), 0.2, 0.3, 0.35, 0.9) * smoothstep(0.28, 0.40, q) * drip
	var left := 1.0 - 0.75 * clampf((q - 0.03) / 0.41, 0.0, 1.0) * (1.0 - smoothstep(0.96, 0.995, q))      # 管子里还剩几成
	if what == "over":
		pink = maxf(pink, _beat(u, 0.2, 0.5, 3.4, 4.2) * 1.6)
	p.own_bench = {"kind": "own_bench", "at": Vector3(0.0, 0.0, BENCH_Z * H), "left": left, "drop": fmod(w * lerpf(3.0, 1.2, smoothstep(0.2, 0.42, q)), 1.0) if drip > 0.5 and e < 0.05 else -1.0}
	# 瓶子：贴着台面画小圈，摇匀
	var ring := t * 8.5
	var spin := maxf(drip, 0.6 * show)
	var tap := Vector3(Gear.BURETTE.x, top, BENCH_Z + Gear.BURETTE.y)
	var flask: Vector3 = (tap + Vector3(0.0065 * cos(ring) * spin, 0.006 + 0.004 * spin, 0.0065 * sin(ring) * spin)) * H
	var face: Vector3 = f._on_head(Vector3(-0.95, -0.95, 2.30)) + Vector3(0.004 * cos(ring) * show, 0.0, 0.0) * H
	flask = flask.lerp(face, show)
	p.prop = "flask"
	p.prop_at = flask
	p.prop_rot = Vector3(0.10 * cos(ring) * spin, 0.0, 0.10 * sin(ring) * spin)
	p.tint = clampf(pink, 0.0, 1.0)
	var busy := maxf(note, level)
	f._hand(p, -1.0, flask + Vector3(-0.012, 0.060, -0.010) * H, Vector3(0.62, -0.38, 0.66), Vector3(0.62, 0.05, 0.40), Vector3(-1.0, -0.7, -0.1), "grip", "cup")
	f._hand(p, 1.0, (tap + Vector3(0.010, 0.128, -0.010)) * H, Vector3(-0.60, 0.15, 0.72), Vector3(-0.75, -0.15, -0.30), Vector3(1.0, -0.6, 0.0), "pinch", "pinch")
	# 本子摊在右手边
	var pad := Vector3(-0.150, top + 0.007, BENCH_Z - 0.030) * H
	var x := fposmod(t * 0.42, 1.0)
	x = smoothstep(0.0, 0.86, x) - smoothstep(0.90, 1.0, x)
	var nib := pad + Vector3(lerpf(0.028, -0.034, 1.0 - x) + 0.004 * sin(t * 15.0), 0.0, 0.010 + 0.005 * cos(t * 19.0)) * H
	var pen := nib + Vector3(-0.012, 0.034, -0.026) * H
	pursuit._to(p, -1.0, note, pen, Vector3(0.45, -0.50, 0.72), Vector3(0.70, -0.55, -0.25), Vector3(-1.0, -0.5, -0.4), "pinch", "pinch")
	if note > 0.5:
		p.pen_at = p.ik_at_r
	pursuit._to(p, -1.0, level, Vector3(-0.100, top + 0.010, BENCH_Z - 0.060) * H, Vector3(0.10, -0.15, 0.98), Vector3(0, -1, 0), Vector3(-1.0, -0.2, -0.5), "palm", "flat")
	pursuit._to(p, 1.0, level, (tap + Vector3(0.030, 0.215, -0.022)) * H, Vector3(-0.55, 0.30, 0.75), Vector3(-0.40, -0.85, 0.0), Vector3(1.0, -0.8, 0.0), "tips", "point")
	pursuit._to(p, 1.0, maxf(note, show), Vector3(0.085, top + 0.010, BENCH_Z - 0.070) * H, Vector3(-0.45, -0.12, 0.85), Vector3(0, -1, 0), Vector3(1.0, -0.2, -0.5), "palm", "flat")
	# 身子：滴的时候往前探着，看刻度的时候腿一弯，眼睛跟液面一般高
	f._bend(p, 0.07 + 0.04 * drip - 0.11 * show + 0.12 * level + 0.17 * note, 0.0, 0.05 * drip - 0.05 * note, 0.0)
	f._dip(p, 0.045 * H * level)
	_add(p, "neck", Vector3(0.20 * drip + 0.04 * level + 0.18 * note - 0.04 * show, 0.10 * (drip + level) - 0.22 * (note + show), 0.05 * drip))
	p.look = Vector2(0.10, -0.60) * drip + Vector2(-0.30, 0.0) * show + Vector2(0.12, -0.12) * level + Vector2(-0.30, -0.66) * note
	p.squint = 0.35 * level + 0.15 * drip
	p.press = 0.30 * drip
	p.brow_knit = 0.25 * drip + 0.15 * level
	p.brow_up = 0.45 * show
	p.smile = 0.08 + 0.45 * show
	p.happy = 0.35 * show
	match what:
		"over":
			# 滴过头了：一下红透，张着嘴愣住，肩膀塌下来，叹口气
			var gasp := _beat(u, 0.3, 0.5, 1.3, 1.8)
			var sag := _beat(u, 1.5, 2.1, 3.4, 4.0)
			f._bend(p, -0.10 * gasp + 0.12 * sag, 0, 0, 0.6)
			_add(p, "neck", Vector3(0.05 * sag, 0.14 * sag * sin(u * 5.0), 0.0))
			p.wide = 0.8 * gasp
			p.open = 0.45 * gasp + 0.18 * _beat(u, 2.0, 2.3, 2.9, 3.4)
			p.blink = 0.85 * _beat(u, 1.7, 2.0, 2.8, 3.2)
			p.brow_up = 0.8 * maxf(gasp, 0.6 * sag)
			p.brow_knit = 0.5 * sag
			p.smile = lerpf(0.08, -0.45, e)
			p.look = Vector2(0.10, -0.60)
		"bright":
			# 对上了：眼睛一亮，攥着拳头小小地一使劲
			var yes := _beat(u, 0.5, 1.1, 2.6, 3.3)
			var pull := _beat(u, 0.9, 1.5, 1.7, 2.3)
			pursuit._to(p, 1.0, yes, f._on_chest(Vector3(0.120, 0.020 - 0.035 * pull, 0.165) * H), Vector3(-0.35, 0.62, 0.70), Vector3(-0.85, 0.0, -0.40), Vector3(1.0, -0.8, 0.0), "palm", "fist")
			f._bend(p, -0.01 * yes, 0, 0, 4.0)
			p.wide = 0.6 * _beat(u, 0.3, 0.6, 1.2, 1.7)
			p.open = 0.30 * yes
			p.smile = lerpf(0.1, 0.95, yes)
			p.happy = 0.8 * _beat(u, 1.4, 1.8, 2.8, 3.3)
			p.brow_up = 0.7 * e
			p.look = (p.look as Vector2).lerp(Vector2(fd * 0.1, -0.1), yes)
		"wipe":
			# 手上占着，抬起手腕蹭蹭脑门
			var swipe := smoothstep(0.7, 1.7, u)
			pursuit._to(p, 1.0, _beat(u, 0.1, 0.7, 1.9, 2.6), f._on_head(Vector3(lerpf(-0.45, 0.65, swipe), 0.46, 1.16)), Vector3(-0.88, 0.25, -0.1), Vector3(-0.05, 0.10, 1.0), Vector3(0.9, -0.5, 0.45), "wrist", "relax")
			p.blink = 0.7 * _beat(u, 0.7, 0.9, 1.5, 1.8)
			_add(p, "neck", Vector3(-0.08 * e, 0, 0))
		"peer":
			# 猫下腰，从瓶底往上看，歪过头再看一眼
			var low := _beat(u, 0.3, 1.0, 3.2, 4.0)
			f._bend(p, 0.26 * low, 0.0, 0.10 * low * sin(u * 1.6), -0.55)
			f._dip(p, 0.040 * H * low)
			_add(p, "neck", Vector3(0, 0, 0.20 * low * sin(u * 1.6)))
			p.look = (p.look as Vector2).lerp(Vector2(0.15, -0.20), low)
			p.squint = 0.5 * low
			p.round = 0.3 * low


# ======================================================================
# 伏案写：做功课、抄题、写论文、写书。写一阵想一阵，划掉、查书、揉眼睛；讲给 TA 听的，隔一会儿抬头拿笔点着说
# ======================================================================

func _pen(p: Dictionary, t: float, dir: int) -> void:
	var fd := float(dir)
	var H: float = f.height
	var kind := "pen" if str(f.live) == "pen" else str(f.live)
	var now: Dictionary = pursuit._now("pen", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	f._pose_write(p, t if what == "" else t - fmod(t + 2.0, 11.0), dir)      # 演花样的时候别又去咬笔杆
	var pad: Vector3 = p.prop_at
	var way := Basis.from_euler(p.prop_rot)
	var lap: Vector3 = pad + way * (Vector3(-0.050, 0.030, -0.040) * H)
	p.press = 0.25 * _beat(fmod(t, 7.0), 2.0, 2.4, 4.5, 5.0)
	if kind == "chalk" and what == "":
		# 坐着讲给 TA 听：笔尖点着纸，抬头看着 TA 说，说两句低头写两笔
		var v := fmod(t, 9.0)
		var tell := _beat(v, 2.4, 3.0, 7.4, 8.0)
		var dab := absf(sin(t * 4.2))
		pursuit._to(p, -1.0, tell, lap + Vector3(-0.004, 0.006 + 0.022 * dab, -0.010) * H, Vector3(0.50, -0.30, 0.80), Vector3(0.70, -0.60, -0.1), Vector3(-1.0, -0.7, -0.4), "pinch", "pinch")
		p.pen_at = p.ik_at_r
		var up := _beat(v, 3.4, 3.9, 5.0, 5.4) + _beat(v, 6.0, 6.4, 7.4, 7.9)
		f._bend(p, -0.08 * up, fd * 0.10 * up, 0.0, 0.4)
		_add(p, "neck", Vector3(-0.10 * up, fd * 0.35 * up, 0.0))
		_talk(p, t, tell)
		p.look = (p.look as Vector2).lerp(Vector2(fd * 0.45, 0.02), up)
		p.brow_up = 0.45 * up
		p.brow_knit = float(p.brow_knit) * (1.0 - tell)
		p.smile = 0.12 + 0.35 * up
	match what:
		"flow":
			# 顺了：笔走得飞快，嘴角翘着
			var line := fposmod(u * 0.95, 1.0)
			var x := smoothstep(0.0, 0.86, line) - smoothstep(0.90, 1.0, line)
			pursuit._to(p, -1.0, e, lap + way * (Vector3(0.048 - 0.076 * x + 0.004 * sin(u * 29.0), 0.004 * sin(u * 35.0), 0.0) * H), Vector3(0.55, -0.40, 0.68), Vector3(0.70, -0.55, -0.25), Vector3(-1.0, -0.7, -0.4), "pinch", "pinch")
			p.pen_at = p.ik_at_r
			f._bend(p, 0.05 * e, 0, 0, 0.2)
			p.brow_up = 0.30 * e
			p.smile = lerpf(0.05, 0.45, e)
		"strike":
			# 写错了：一道一道划掉，啧一声
			var cut := _beat(u, 0.3, 0.6, 1.8, 2.2)
			pursuit._to(p, -1.0, cut, lap + way * (Vector3(0.028 * sin(u * 17.0), 0.0, 0.0) * H), Vector3(0.55, -0.40, 0.68), Vector3(0.70, -0.55, -0.25), Vector3(-1.0, -0.7, -0.4), "pinch", "pinch")
			p.pen_at = p.ik_at_r
			_add(p, "neck", Vector3(0.0, 0.16 * _beat(u, 2.1, 2.4, 3.0, 3.5) * sin(u * 8.0), 0.0))
			p.brow_knit = 0.70 * e
			p.press = 0.55 * cut
			p.smile = lerpf(0.05, -0.32, e)
			p.blink = 0.8 * _beat(u, 2.2, 2.4, 2.9, 3.2)
		"rub":
			# 眼睛酸了：笔一停，捏捏眉心，使劲眨两下
			var on := _beat(u, 0.3, 0.9, 2.6, 3.2)
			pursuit._to(p, 1.0, on, f._on_head(Vector3(0.02, 0.05 + 0.05 * sin(u * 7.0), 1.22)), Vector3(-0.30, 0.85, -0.10), Vector3(-0.4, 0.0, -0.9), Vector3(0.8, -1.0, 0.2), "pinch", "pinch")
			_add(p, "neck", Vector3(0.08 * on, 0, 0))
			p.blink = maxf(0.95 * on, 0.9 * absf(sin(u * 5.0)) * _beat(u, 3.0, 3.2, 3.8, 4.1))
			p.brow_knit = 0.35 * on
		"stretch":
			# 腰坐酸了：笔还攥着，两只胳膊往上一举，拧一下腰
			var top := _beat(u, 0.4, 1.2, 2.6, 3.5)
			for sg: float in [1.0, -1.0]:
				pursuit._to(p, sg, top, f._on_head(Vector3(sg * 1.05, 1.75, 0.0)), Vector3(-sg * 0.45, 0.88, -0.10), Vector3(-sg * 0.1, 0.1, 1.0), Vector3(sg, -0.2, 0.5), "palm", "fist")
			p.pen_at = p.ik_at_r
			f._bend(p, -0.26 * top, 0.16 * top * sin(u * 2.4), 0.0, 0.25)
			p.open = 0.70 * _beat(u, 0.9, 1.3, 2.0, 2.6)
			p.blink = 0.92 * _beat(u, 0.9, 1.3, 2.3, 2.9)
			p.brow_up = 0.4 * top
			p.look = (p.look as Vector2).lerp(Vector2.ZERO, e)
		"refer":
			# 对一对原文：左手指头顺着字往下找，找着了，抄过来
			var find := _beat(u, 0.3, 0.8, 2.9, 3.4)
			var y := fposmod(u, 1.0)
			pursuit._to(p, 1.0, find, pad + Vector3(0.112 + 0.030 * y, 0.016, 0.030 - 0.014 * floorf(u)) * H, Vector3(-0.20, -0.25, 0.94), Vector3(-0.1, -0.95, -0.2), Vector3(1.0, -0.3, -0.4), "tips", "point")
			_add(p, "neck", Vector3(0.02, 0.26 * find, 0.0))
			p.look = (p.look as Vector2).lerp(Vector2(0.45 - 0.2 * y, -0.62), find)
			p.open = 0.08 * find * absf(sin(u * 9.0))
			p.brow_knit = 0.30 * find


# ======================================================================
# 站着画大画：侧着身子，胳膊抡开了刷；一块一块往右挪着画，画完一块蘸一蘸，全画完退两步歪着头看
# ======================================================================

const MURAL := 58.0

func _mural(p: Dictionary, t: float, dir: int) -> void:
	if f.place.has("seat"):
		pursuit._draw(p, t, dir)
		return
	var H: float = f.height
	var now: Dictionary = pursuit._now("mural", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	var T := MURAL * lerpf(1.15, 0.88, f.skill)
	var w := _worked("mural", t, e > 0.02)
	var n := int(floorf(w / T))
	var q := fmod(w, T)
	var part := T * 0.27                              # 一块画多久，三块画完剩下的工夫退开看
	var k := clampi(int(q / part), 0, 2)
	var see := _beat(q, part * 3.0 + 0.7, part * 3.0 + 1.6, T - 1.4, T - 0.6)
	var falls := []
	for i in 3:
		var x := _column(i) + 0.215
		falls += [[part * i + (0.72 if i == 0 else 0.0), 1.0 if i == 0 else -1.0, x, 0.0, SIDE], [part * i + (1.08 if i == 0 else 0.40), -1.0 if i == 0 else 1.0, x, 0.0, SIDE]]
	falls += [[part * 3.0, -1.0, 0.27, 0.09, -1.75], [part * 3.0 + 0.40, 1.0, 0.29, 0.13, -2.0], [part * 3.0 + 0.80, -1.0, 0.29, 0.13, -2.0], [T - 0.55, 1.0, 0.10, 0.06, -1.7], [T - 0.12, -1.0, -0.02, 0.02, SIDE]]
	falls.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	_tread(p, falls, q, T)
	var prog := clampf(q / (part * 3.0), 0.0, 1.0)
	p.own_slate = {"kind": "own_canvas", "at": Gear.CANVAS_AT * H, "put": {"prog": Rank.shown(f.skill, prog), "hand": f.skill, "pick": Rank.subject(f.skill, n + (0 if f.role == "qing" else 1), false)}}
	# 一笔 1.7 秒：从上一处抡到下一处，抬一下再落；每五笔回去蘸一回
	var beat := 1.7 * lerpf(1.2, 0.9, f.skill)
	var m := int(floorf(q / beat))
	var v := fmod(q, beat) / beat
	var a := _spot(k, m - 1 + n * 40)
	var b := _spot(k, m + n * 40)
	var go := smoothstep(0.12, 0.88, v)
	var spot := a.lerp(b, go)
	spot.y += 0.020 * H * sin(go * PI * 3.0)
	var off := 0.020 * (1.0 - smoothstep(0.0, 0.14, v)) + 0.020 * smoothstep(0.88, 1.0, v)
	var tip := _fixed(spot + Vector3(0, 0, off * H))
	var dip := _beat(v, 0.05, 0.30, 0.70, 0.95) if m % 5 == 4 else 0.0
	var works := 1.0 - see
	# 左手端着调色板，搁在腰前头
	var plate: Vector3 = f._on_hips(Vector3(0.100, 0.095, 0.150) * H)
	f._hand(p, 1.0, plate + Vector3(0.030, -0.010, -0.020) * H, Vector3(-0.55, 0.10, 0.85), Vector3(-0.10, 1.0, 0.05), Vector3(1.0, -1.0, -0.2), "palm", "cup")
	p.prop = "palette"
	p.prop_at = plate
	p.prop_rot = Vector3(PI * 0.5 - 0.20, 0.25, 0)
	var hold := tip + _fixed(Vector3(0.030, -0.030, 0.052)) * H
	f._hand(p, -1.0, hold, _fixed(Vector3(-0.46, 0.42, -0.72)), _fixed(Vector3(-0.15, -0.88, -0.42)), _fixed(Vector3(0.5, -1.0, 0.5)), "pinch", "pinch")
	var well := plate + Vector3(-0.030 + 0.010 * cos(t * 9.0), 0.012, 0.010 * sin(t * 9.0)) * H
	var h2 := well + Vector3(-0.045, 0.058, -0.020) * H
	pursuit._to(p, -1.0, dip * works, h2, Vector3(0.55, -0.60, 0.45), Vector3(0.60, -0.55, -0.35), Vector3(-1.0, -0.4, -0.2), "pinch", "pinch")
	hold = hold.lerp(h2, dip * works)
	tip = tip.lerp(well, dip * works)
	var rest: Vector3 = f._on_chest(Vector3(-0.100, -0.110, 0.150) * H)
	pursuit._to(p, -1.0, see, rest, Vector3(0.35, 0.35, 0.80), Vector3(0.65, -0.60, 0.0), Vector3(-1.0, -0.9, 0.0), "pinch", "pinch")
	hold = hold.lerp(rest, see)
	tip = tip.lerp(rest + Vector3(0.030, 0.070, 0.035) * H, see)
	# 够高处挺着身子，画低处弯下腰
	var high := clampf((spot.y / H - Gear.CANVAS_AT.y) / 0.14, -1.0, 1.0) * works
	f._bend(p, 0.05 + 0.13 * maxf(0.0, -high) - 0.05 * maxf(0.0, high), -0.10 * works, 0.0, -0.2)
	f._dip(p, 0.030 * H * maxf(0.0, -high))
	var tilt := sin(1.0 + floorf(q / 1.6) * PI) * see
	_add(p, "neck", Vector3(-0.10 * high + 0.20 * dip * works, (-0.12 * (1.0 - dip) + 0.15 * dip) * works, 0.16 * tilt))
	p.look = (Vector2(-0.35, 0.25 * high).lerp(Vector2(0.10, -0.68), dip) * works) + Vector2(-0.10, 0.05) * see
	p.brow_knit = 0.18 * works
	p.press = 0.20 * works * smoothstep(0.80, 0.86, prog)
	p.smile = 0.14 + 0.55 * see
	p.brow_up = 0.35 * see
	p.happy = 0.45 * see
	match what:
		"lean":
			# 往后一仰，眯起一只眼看大样
			var back := _beat(u, 0.2, 0.8, 3.4, 4.1)
			f._bend(p, -0.17 * back, 0.0, 0.0, 0.2)
			var low: Vector3 = f._on_hips(Vector3(-0.150, 0.010, 0.060) * H)
			pursuit._to(p, -1.0, back, low, Vector3(0.10, -0.60, 0.75), Vector3(0.90, -0.20, 0.0), Vector3(-1.0, -0.2, -0.6), "pinch", "pinch")
			hold = hold.lerp(low, back)
			tip = tip.lerp(low + Vector3(0.012, -0.060, 0.075) * H, back)
			_add(p, "neck", Vector3(-0.03 * back, 0.0, 0.17 * back * sin(1.0 + floorf(u / 1.7) * PI)))
			p.squint = 0.55 * back
			p.smile = lerpf(float(p.smile), 0.45, back)
		"measure":
			# 伸直胳膊竖起笔，闭一只眼比一比
			var out := _beat(u, 0.3, 0.9, 3.0, 3.7)
			var far: Vector3 = f._on_chest(Vector3(-0.040, 0.085, 0.330) * H)
			pursuit._to(p, -1.0, out, far, Vector3(0.10, 0.75, 0.55), Vector3(0.95, 0.05, 0.10), Vector3(-0.8, -1.0, 0.0), "pinch", "pinch")
			hold = hold.lerp(far, out)
			tip = tip.lerp(far + Vector3(0, 0.09, 0) * H, out)
			p.wink = out
			p.press = 0.35 * out
			_add(p, "neck", Vector3(0.0, 0.10 * out, 0.10 * out))
		"smudge":
			# 拿手背蹭了把脑门的汗，蹭上一道颜色
			var swipe := smoothstep(0.7, 1.7, u)
			var rub := _beat(u, 0.2, 0.7, 1.8, 2.5)
			var brow: Vector3 = f._on_head(Vector3(lerpf(0.45, -0.65, swipe), 0.46, 1.18))
			pursuit._to(p, -1.0, rub, brow, Vector3(0.88, 0.25, -0.1), Vector3(0.05, 0.10, 1.0), Vector3(-0.9, 0.1, 0.45), "wrist", "pinch")
			hold = hold.lerp(brow + Vector3(0.05, 0.02, 0.02) * H, rub)
			tip = tip.lerp(brow + Vector3(0.10, 0.09, 0.03) * H, rub)
			p.blink = 0.8 * _beat(u, 0.7, 0.9, 1.6, 1.9)
			p.smile = 0.25
	p.tool = "brush"
	p.stick_at = hold
	p.stick_tip = tip


## 画布上第几块的正中（钉在地上的 x，身高的几分之几）
func _column(k: int) -> float:
	return Gear.CANVAS_AT.x + (k - 1) * Gear.CANVAS.x * 0.31


## 第 m 笔落在哪：一笔高一笔低，左右换着
func _spot(k: int, m: int) -> Vector3:
	var x := _column(k) + 0.062 * sin(m * 2.4)
	var y := Gear.CANVAS_AT.y + Gear.CANVAS.y * 0.36 * cos(m * 2.6 + 0.5)
	return Vector3(x, y, Gear.CANVAS_AT.z + 0.014) * f.height
