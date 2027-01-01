extends RefCounted
## 消遣：下棋（棋盘上真有一局在走：想、捏着子、够过去、落子、吃子、将死、重摆）、照相（站着、蹲下、踮脚、竖着拿，按完过片）、暗房洗照片（三只盘子、夹到绳上晾）。
## 花样在 pursuit3d.gd 的 DECK 里发牌，家什在 toys3d.gd，这里只管怎么摆（docs/MOTION.md「一直做一件事」）。要领的出处也记在那儿
const Toys := preload("res://scripts/world3d/toys3d.gd")
const ALL := ["board", "lens", "tray"]
const WIDE := ["tray"]        ## 自己带着台子的：两个人各干各的要隔开（stage3d.gd）
const OWN := ["lens", "tray"] ## 站着干、只用自己带的，不去坐场景里现成的桌椅

var f: Node3D
var pursuit: RefCounted
var last := {}                ## 单测看：手离棋子多远、照相机离眼睛多远……


func _init(figure: Node3D, owner: RefCounted) -> void:
	f = figure
	pursuit = owner


func play(p: Dictionary, what: String, t: float, dir: int) -> void:
	last = {}
	call("_" + what, p, t, dir)


static func _beat(u: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, u) * (1.0 - smoothstep(c, d, u))


func _add(p: Dictionary, k: String, v: Vector3) -> void:
	f._add(p, k, v)


func _to(p: Dictionary, sg: float, e: float, at: Vector3, fingers: Vector3, palm: Vector3, pole: Vector3, point := "palm", grip := "relax") -> void:
	pursuit._to(p, sg, e, at, fingers, palm, pole, point, grip)


static func _chance(k: int, salt: float) -> float:
	return fposmod(sin(float(k) * 12.9898 + salt * 78.233) * 43758.5453, 1.0)


# ======================================================================
# 下棋：一个人左右手互搏，两个人就对着下。走哪步、什么时候走只看钟，两边各算各的也对得上
# ======================================================================

const ACT := 3.6              ## 伸手到收手多久
const TAP := 1.75             ## 伸手以后多久落子
const LAG := 0.028            ## 手过弹簧慢这么多，棋子跟着手慢
const INTRO := 1.6
const OUTRO := 5.0            ## 将死了：赢的得意，输的挠头
const RESET := 8.0            ## 两只手把子都归回去

static var _bells := {}

## 第 game 盘每一步几秒开始想：开局快、中盘慢，生手想得久
static func _bell(game: int, pace: int) -> Array:
	var key := game * 100 + pace
	if not _bells.has(key):
		var at := [INTRO]
		for k in Toys.plies(game):
			var think := lerpf(2.6, 7.0, _chance(k, game + 0.3)) * lerpf(0.55, 1.0, smoothstep(2.0, 12.0, k)) * lerpf(1.25, 0.70, pace / 10.0)
			at.append(float(at[-1]) + think + ACT)
		_bells[key] = at
	return _bells[key]


## 这会儿下到哪了：{game 第几盘, k 走完几步, u 这一步过了几秒, long 这一步多长, over 将死以后几秒（没完是 -1）, round 一共第几盘}
static func _now(t: float, pace: int) -> Dictionary:
	var n := Toys.GAMES.size()
	var whole := 0.0
	for g in n:
		whole += float(_bell(g, pace)[-1]) + OUTRO + RESET
	var turn := int(floorf(t / whole))
	var s := t - turn * whole
	for g in n:
		var bell := _bell(g, pace)
		var long := float(bell[-1]) + OUTRO + RESET
		if s >= long and g < n - 1:
			s -= long
			continue
		if s >= float(bell[-1]):
			return {"game": g, "k": Toys.plies(g), "u": 0.0, "long": 9.0, "over": s - float(bell[-1]), "round": turn * n + g}
		var k := maxi(bell.bsearch(s, false) - 1, 0)
		return {"game": g, "k": k, "u": s - float(bell[k]), "long": float(bell[k + 1]) - float(bell[k]), "over": -1.0, "round": turn * n + g}
	return {}


func _board(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var fd := float(dir)
	var trick: Dictionary = pursuit._now("board", t)
	var e: float = trick.e
	var v: float = trick.u
	pursuit._seated(p)
	p.yaw = f._facing(fd * deg_to_rad(76.0))
	# ---- 棋盘在哪、谁坐哪边
	var size := maxf(f.scale.x, 0.01)
	var mate: Node3D = f.place.get("mate")
	if mate == null or not is_instance_valid(mate) or mate.live != "board":
		mate = null
	var left := fd > 0.0
	var c := Vector3(0.0, 0.430, 0.318) * H
	var own := true
	if f.place.has("board"):
		c = f._here(p, f.place.board) + Vector3(0, Toys.SLAB.y * H + (0.010 / size if not f.place.has("crate") else 0.0), 0)
		own = f.place.has("crate")
	elif f.place.has("table"):
		c = Vector3(0.0, float(f.place.table) / size + Toys.SLAB.y * H, float(f.place.get("edge", 0.2)) / size + (Toys.SLAB.z * 0.5 + 0.004) * H)
		own = false
	var turn := wrapf(fd * PI * 0.5 - float(p.yaw), -PI, PI) if f.place.has("board") else 0.0
	var clock := t if mate == null or left else float(mate.loop_t)
	var skill: float = f.skill if mate == null else (f.skill + mate.skill) * 0.5
	var pace := int(roundf(skill * 10.0))
	var now := _now(clock, pace)
	var red: bool = (int(now.round) % 2 == 0) == left if mate != null else int(now.round) % 2 == 0
	var B: float = H if mate == null or left else mate.height * mate.scale.x / size      # 棋盘照带棋盘来的那位的身量
	var on := Transform3D(Basis(Vector3.UP, turn + (0.0 if red else PI)), c)      # 盘上的坐标 → 人的坐标
	var k: int = now.k
	var state := Toys.after(now.game, k)
	var over: float = now.over
	var going: bool = over < 0.0
	var next := Toys.after(now.game, k + 1) if going else state
	var mine: bool = going and (mate == null or (k % 2 == 0) == red)
	var a := float(now.u) - (float(now.long) - ACT)      # 伸手以后几秒
	# ---- 手里这颗子这会儿在哪
	var from: Vector3 = next.from if going else Vector3.ZERO
	var dest: Vector3 = next.at[next.who] if going else Vector3.ZERO
	var bold := lerpf(0.7, 1.3, skill)
	var hop := smoothstep(0.98, TAP - 0.12, a)
	var held := func(b: float) -> Vector3:
		var q := smoothstep(0.98, TAP - 0.12, b)
		var up := (0.030 + 0.16 * from.distance_to(dest)) * bold * (smoothstep(0.90, 1.25, b) - pow(clampf((b - TAP + 0.22) / 0.22, 0.0, 1.0), 2.0))
		return from.lerp(dest, q) + Vector3(0, maxf(up, 0.0), 0)
	var near := -1.0 if fd > 0.0 or f.place.is_empty() and mate == null else 1.0      # 走子用靠镜头这边的手，脸不挡
	var took: bool = going and int(next.took) >= 0
	var away: Vector3 = next.at[next.took] if took else Vector3.ZERO
	# ---- 身子
	var short := maxf(0.0, Vector2(c.x, c.z).length() - 0.31 * H)
	p.z = float(p.z) + minf(short * 0.35, 0.07 * H)
	var act := _beat(a, 0.0, 0.75, 2.85 if took else 2.25, ACT) if mine else 0.0
	e *= 1.0 - smoothstep(0.0, 0.25, act)
	var far := clampf(((on * (dest * B)).z - c.z) / (0.084 * B), -1.0, 1.0) * act
	var leggy := clampf((float(f._hip_y) / H - 0.51) / 0.05, 0.0, 1.0)
	f._bend(p, 0.24 + (0.15 + 0.11 * far + 0.10 * leggy * maxf(far, 0.0)) * act, near * 0.05 * act, 0.0, -0.10)
	# 琢磨的时候身子不是钉着的：凑过去看一处，坐直了再看全盘，隔几秒换一换；刚走完一步往后让一让
	var muse := (1.0 - act) * (1.0 - e)
	var relax := _beat(float(now.u), 0.1, 0.9, 2.2, 3.4) if going and not mine and mate != null and k > 0 else 0.0
	f._bend(p, muse * (0.085 * f._now_and_then(3.4, 3.0) - 0.07 * relax), muse * 0.10 * f._now_and_then(4.3, 5.0), muse * 0.055 * f._now_and_then(3.9, 7.0), 0.0)
	_add(p, "neck", Vector3(0.16 - 0.05 * act, 0.0, 0.0))
	var cell: Vector3 = on * ((dest if mine and a > 0.6 else (next.at[next.who] if going and a > TAP else Vector3.ZERO)) * B)
	p.look = Vector2(clampf((cell.x - c.x) / (0.30 * H), -0.4, 0.4), -0.60)
	# ---- 闲着的那只手、等着的时候
	var thigh := float(f._hip_y) + float(p.y) + float(f._spec.leg_r) * 1.18
	var lap := Vector3(near * float(f._spec.hip_half) * 0.9, thigh, float(f._spec.thigh) * 0.70)
	var edge: Vector3 = c + Vector3(-near * 0.070, 0.002, -Toys.SLAB.z * 0.5 - 0.006) * H
	var habit := int(_chance(k / 2 + int(now.round) * 31, 0.7) * 3.0)
	var chin: Vector3 = f._on_head(Vector3(-near * 0.42, -0.98, 0.62))
	f._hand(p, -near, edge, Vector3(near * 0.80, -0.05, 0.60), Vector3(0, -1, 0), Vector3(-near, -0.6, -0.2), "palm", "drape")
	if habit != 1:
		_to(p, -near, 1.0 - act * float(habit == 0), chin, Vector3(near * 0.10, 0.95, 0.10), Vector3(near * 0.55, 0.35, -0.75), Vector3(-near * 0.55, -1.0, 0.45), "palm", "drape")
	f._hand(p, near, lap, Vector3(-near * 0.22, -0.25, 0.95), Vector3(0, -1, -0.15), Vector3(near, 0.0, -0.5), "palm", "drape")
	# 吃下来的子捏在手里转着玩，转两圈还放回去
	var spare: int = state.last[0 if red else 1]
	var fid := 0.0
	if spare >= 0 and not (took and mine and a > TAP - 0.1) and going:
		fid = smoothstep(0.2, 0.9, float(now.u)) * (1.0 - smoothstep(-0.75, -0.15, a) if mine else 1.0 - smoothstep(float(now.long) - 0.9, float(now.long) - 0.2, float(now.u))) * float(_chance(k, 1.7) < 0.62) * (1.0 - e)
	var roll: Vector3 = edge + Vector3(near * 0.118, 0.040 + 0.004 * sin(t * 5.0), 0.012) * H
	if fid > 0.004:
		var home: Vector3 = on * (((state.at[spare] as Vector3) + Vector3(0, Toys.MAN.y, 0)) * B)
		_to(p, near, fid, home.lerp(roll, smoothstep(0.45, 1.0, fid)), Vector3(-near * 0.35, -0.35, 0.80), Vector3(-near * 0.65, -0.70, -0.10), Vector3(near, -0.6, -0.4), "pinch", "pinch")
	# 生手手伸出去又缩回来
	var shy := _beat(a, -2.1, -1.5, -1.1, -0.55) * float(mine and skill < 0.65 and _chance(k, 2.9) < 0.55) * (1.0 - e)
	if shy > 0.004:
		_to(p, near, shy, on * ((from + Vector3(0, 0.030, 0)) * B), Vector3(-near * 0.30, -0.55, 0.80), Vector3(-near * 0.45, -0.85, 0.0), Vector3(near * 0.8, -0.6, -0.3), "pinch", "point")
	# ---- 走子：够过去、捏起来、落下去；吃子就把底下那颗带回来搁到一边
	if act > 0.004:
		var where: Vector3 = held.call(a)
		if took and a > TAP + 0.10:
			var back := smoothstep(TAP + 0.25, TAP + 0.95, a)
			where = dest.lerp(away, back) + Vector3(0, 0.030 * sin(back * PI) + 0.010 * _beat(a, TAP + 0.1, TAP + 0.2, TAP + 0.4, TAP + 0.8), 0)
		var touch: Vector3 = on * ((where + Vector3(0, Toys.MAN.y * 0.9, 0)) * B)
		_to(p, near, act, touch, Vector3(-near * 0.30, -0.62, 0.75), Vector3(-near * 0.45, -0.90, -0.05), Vector3(near * 0.85, -0.6, -0.3), "pinch", "pinch")
		last.touch = touch
		last.near = near
		last.grip = a > 1.0 and a < TAP
	# ---- 盘上每颗子在哪。手过弹簧慢 LAG 秒，子也慢
	var b := a - LAG
	var put: Array = state.at
	var tag := "%d %d" % [now.game, k]
	var gone := -1
	if going and b > 0.90:
		put = (state.at as Array).duplicate()
		var down := b >= TAP
		put[next.who] = dest if down else held.call(b)
		if took and b > TAP + 0.10:
			var back := smoothstep(TAP + 0.25, TAP + 0.95, b)
			put[next.took] = dest.lerp(away, back) + Vector3(0, 0.030 * sin(back * PI) + 0.010 * _beat(b, TAP + 0.1, TAP + 0.2, TAP + 0.4, TAP + 0.8), 0)
		tag = "%d %d %s" % [now.game, k, "done" if b > ACT - 0.9 else "%.3f" % b]
		# 啪的一声：落得重，别的子跟着跳一下
		var hit := clampf((b - TAP) / 0.16, 0.0, 1.0)
		if skill > 0.55 and hit > 0.0 and hit < 1.0:
			for i in 32:
				if i != int(next.who):
					put[i] = (put[i] as Vector3) + Vector3(0, 0.0032 * sin(hit * PI) * _chance(i, 0.2), 0)
		last.man = on * ((put[next.who] as Vector3) * B)
	elif fid > 0.45:
		gone = spare
	var tidy := clampf((over - OUTRO) / (RESET - 1.2), 0.0, 1.0) if not going else 0.0
	if tidy > 0.0:
		put = (state.at as Array).duplicate()
		for i in 32:
			var w := smoothstep(0.0, 0.16, tidy - 0.80 * _slot(i))
			put[i] = (state.at[i] as Vector3).lerp(Toys.after(now.game, 0).at[i], w) + Vector3(0, 0.020 * sin(w * PI), 0)
		tag = "%d back %.3f" % [now.game, tidy]
	if gone >= 0:
		put = put.duplicate()
		put[gone] = Vector3(0, -0.012, 0)      # 拿在手里，盘上就藏到板子里头去
		tag += " less"
		p.prop = "man"
		p.prop_at = p["ik_at_l" if near > 0.0 else "ik_at_r"]
		p.prop_rot = Vector3(1.2 + 0.25 * sin(t * 1.7), t * 2.6, 0.9 * sin(t * 2.6))
	if mate == null or left:
		p.own_job = {"kind": "own_chess", "at": c, "turn": turn + (0.0 if red else PI), "own": own, "put": put, "tag": tag}
	last.put = put
	last.on = on
	last.unit = B
	# ---- 脸：轮到自己拧着眉，走完抬眼看看对门；吃了人家的得意，叫人吃了心疼
	var fresh := (1.0 - smoothstep(1.2, 2.4, float(now.u))) if k > 0 and going else 0.0
	var ate: bool = k > 0 and int(state.took) >= 0
	var by_me: bool = mate != null and ((k - 1) % 2 == 0) == red
	p.brow_knit = 0.42 * smoothstep(-3.5, -2.0, a) * (1.0 - act) * float(mine)
	p.press = 0.30 * smoothstep(-3.0, -1.5, a) * float(mine) * (1.0 - act)
	p.smile = 0.14
	if mate != null and fresh > 0.0:
		p.look = (p.look as Vector2).lerp(Vector2(0.0, 0.05), fresh * float(by_me))
		_add(p, "neck", Vector3(-0.16 * fresh * float(by_me), 0.0, 0.0))
		p.smile = lerpf(0.14, (0.75 if ate else 0.35) if by_me else (-0.30 if ate else 0.05), fresh)
		p.brow_up = fresh * (0.45 if by_me else (0.65 if ate else 0.25))
		p.wide = 0.6 * fresh * float(ate and not by_me)
		p.round = 0.45 * fresh * float(ate and not by_me)
	if not going:
		_mated(p, over, red or mate == null, near, c, t, tidy)
	_idle(p, trick.name, v, e, near, c, t)
	pursuit._stoop(p, t, true)


## 归子的时候先归哪颗：一排一排来
static func _slot(i: int) -> float:
	return fposmod(i * 0.381966, 1.0)


## 将死了：赢的往后一靠，拳头一攥；输的抓抓后脑勺。歇口气，两只手把子归回去
func _mated(p: Dictionary, over: float, won: bool, near: float, c: Vector3, t: float, tidy: float) -> void:
	var H: float = f.height
	var glad := _beat(over, 0.3, 0.8, 3.8, 4.8)
	if won:
		var pump := absf(sin(over * 5.5)) * _beat(over, 0.6, 0.9, 1.9, 2.3)
		_to(p, near, glad, f._on_chest(Vector3(near * 0.150, 0.020 + 0.045 * pump, 0.140) * H), Vector3(-near * 0.25, 0.92, 0.10), Vector3(-near * 0.90, 0.10, -0.30), Vector3(near * 0.9, -1.0, -0.2), "wrist", "fist")
		f._bend(p, -0.16 * glad, 0.0, 0.0, 0.6)
		p.smile = 0.14 + 0.80 * glad
		p.happy = 0.60 * glad
		p.open = 0.28 * _beat(over, 0.5, 0.8, 1.8, 2.3)
	else:
		_to(p, near, glad, f._on_head(Vector3(near * 0.62, 0.52 + 0.06 * sin(over * 9.0), -0.62)), Vector3(-near * 0.50, 0.60, -0.55), Vector3(-near * 0.60, -0.20, 0.70), Vector3(near, 0.25, 0.1), "tips", "relax")
		p.smile = 0.14 + 0.20 * glad
		p.brow_up = 0.60 * glad
		p.squint = 0.35 * glad
		_add(p, "neck", Vector3(0.05, 0.0, near * 0.14) * glad)
	p.look = Vector2(0.0, -0.05).lerp(Vector2(0.0, -0.60), smoothstep(4.0, 5.0, over))
	var busy := smoothstep(0.0, 0.10, tidy) * (1.0 - smoothstep(0.93, 1.0, tidy))
	if busy > 0.004:
		for sg: float in [1.0, -1.0]:
			var w := over * 1.35 + (0.5 if sg > 0.0 else 0.0)
			var lift := absf(sin(w * PI))
			var spot := c + Vector3(sg * (0.030 + 0.045 * _chance(int(floorf(w)), 0.4)), 0.012 + 0.028 * lift, -0.055 + 0.075 * _chance(int(floorf(w)), 0.9)) * H
			_to(p, sg, busy, spot, Vector3(-sg * 0.35, -0.60, 0.72), Vector3(-sg * 0.35, -0.90, 0.0), Vector3(sg, -0.5, -0.3), "pinch", "pinch")
		f._bend(p, 0.10 * busy, 0.05 * busy * sin(over * 1.35 * PI), 0.0, 0.0)


## 等着的时候的小动作
func _idle(p: Dictionary, what: String, u: float, e: float, near: float, c: Vector3, t: float) -> void:
	if what == "" or e < 0.004:
		return
	var H: float = f.height
	match what:
		"sip":
			# 端起茶缸子抿一口，热，吹两下
			var up := _beat(u, 0.5, 1.2, 3.2, 4.0)
			var blow := _beat(u, 1.2, 1.4, 1.9, 2.1)
			var drink := _beat(u, 2.1, 2.5, 3.0, 3.3)
			var rest: Vector3 = c + Vector3(-near * 0.128, 0.030, -0.070) * H
			var cup := rest.lerp(pursuit._lips() + Vector3(0.0, -0.022 + 0.008 * drink, 0.040 - 0.012 * drink) * H, up)
			_to(p, -near, e, cup + Vector3(-near * 0.024, 0.0, -0.004) * H, Vector3(near * 0.60, 0.25, 0.75), Vector3(near * 0.95, 0.10, -0.15), Vector3(-near, -0.9, 0.0), "palm", "cup")
			if e > 0.5:
				p.prop = "cup"
				p.prop_at = cup
				p.prop_rot = Vector3(-0.62 * drink, 0.0, 0.0)
			_add(p, "neck", Vector3(-0.14 * drink, 0.0, 0.0))
			p.round = 0.85 * blow
			p.blink = 0.80 * drink
			p.smile = lerpf(float(p.smile), 0.45, _beat(u, 3.2, 3.5, 4.0, 4.4))
		"scratch":
			_to(p, near, e, f._on_head(Vector3(near * 0.55, 0.72 + 0.07 * sin(u * 10.0), -0.35)), Vector3(-near * 0.60, 0.55, -0.45), Vector3(-near * 0.40, -0.55, 0.60), Vector3(near, 0.25, 0.1), "tips", "relax")
			p.brow_knit = 0.55 * e
			p.press = 0.4 * e
			_add(p, "neck", Vector3(0.0, 0.0, near * 0.12 * e))
		"drum":
			# 手指头在棋盘边上轮着敲
			var tap := maxf(0.0, sin(t * 11.0))
			_to(p, near, e, c + Vector3(near * 0.086, 0.004 + 0.006 * tap, -Toys.SLAB.z * 0.5 + 0.004) * H, Vector3(-near * 0.35, -0.20 - 0.12 * tap, 0.90), Vector3(0, -1, 0), Vector3(near, -0.4, -0.4), "palm", "drape")
			p.smirk = 0.4 * e
			p.brow_up = 0.3 * e
		"lean":
			# 坐久了，往后一仰，揉揉腰，又凑回来看
			f._bend(p, -0.34 * e, 0.10 * sin(u * 2.4) * e, 0.0, 0.3)
			_to(p, near, e, f._on_hips(Vector3(near * float(f._spec.hip_half) * 0.92, 0.080 * H, -0.060 * H)), Vector3(-near * 0.55, -0.70, -0.30), Vector3(-near * 0.25, 0.0, 0.97), Vector3(near, 0.0, -0.9), "palm", "drape")
			p.blink = 0.9 * _beat(u, 0.8, 1.2, 2.0, 2.5)
			p.open = 0.18 * _beat(u, 0.9, 1.3, 1.9, 2.4)
		"count":
			# 心里头替两边走：手指在盘子上头一格一格点过去，嘴里嘀咕
			var step := floorf(u * 1.6)
			var glide := smoothstep(0.0, 0.5, fmod(u * 1.6, 1.0))
			var spot := Vector3(near * lerpf(0.035, -0.045, (step + glide) / 7.0), 0.028 + 0.008 * absf(sin(u * 1.6 * PI)), -0.040 + 0.030 * sin(step + glide)) * H
			_to(p, near, e, c + spot, Vector3(-near * 0.25, -0.60, 0.80), Vector3(-near * 0.40, -0.90, 0.0), Vector3(near * 0.9, -0.6, -0.3), "tips", "point")
			p.open = 0.16 * maxf(0.0, sin(u * 9.0)) * e
			p.brow_knit = 0.35 * e


# ======================================================================
# 照相：找景、站稳、对焦、屏住气按、过片。站着、蹲下、踮起脚举过头顶、竖过来，四样轮着
# ======================================================================

const SHOT := 10.5

func _lens(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var fd := float(dir)
	var now: Dictionary = pursuit._now("lens", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	var T := SHOT * lerpf(1.15, 0.85, f.skill)
	# 端着相机、蹲着的时候不演花样，等这一张照完；花样演着的时候也不去端相机
	e *= 1.0 - free_lens
	var w: float = pursuit.chores._worked("lens", t, e > 0.02)
	var n := int(floorf(w / T))
	var q := fmod(w, T) / T
	var how := int(_chance(n, f._seed) * 4.0)
	if how == int(_chance(n - 1, f._seed) * 4.0):
		how = (how + 1) % 4
	p.yaw = f._facing(fd * deg_to_rad(40.0 + 16.0 * (_chance(n, 0.6) - 0.5)))
	# ---- 一张：看景 → 端起来、摆好架势 → 对焦 → 屏住气 → 按 → 放下来过片
	var up := _beat(q, 0.24, 0.33, 0.70, 0.78)
	var pose := _beat(q, 0.20, 0.32, 0.74, 0.86)
	var focus := _beat(q, 0.36, 0.40, 0.50, 0.53)
	var hush := _beat(q, 0.50, 0.54, 0.62, 0.66)
	var snap := _beat(q, 0.600, 0.608, 0.622, 0.640)
	var wind := _beat(q, 0.84, 0.875, 0.895, 0.930)
	free_lens = smoothstep(0.0, 0.25, maxf(pose, maxf(up, wind)))
	var low := pose * float(how == 1)
	var high := pose * float(how == 2)
	var tall := up * float(how == 3)
	var old: bool = f.stage == "old"
	if how == 1 and low > 0.02:
		f._crouch(p, low * (0.72 if old else 0.96))
	elif high > 0.02:
		# 两只脚跟都踮起来，胳膊举直了
		var hh: float = f._spec.hip_half
		var lift := (0.42 if old else 0.66) * high
		f._plant(p, [[1.0, Vector3(hh * 0.80, 0, 0.012 * H), lift, 0.10], [-1.0, Vector3(-hh * 0.80, 0, -0.014 * H), lift * 0.92, 0.10]], 0.992)
		p.z = float(p.z) + 0.030 * H * high
	else:
		f._stand(p, lerpf(clampf(1.4 * sin(t * 0.42), -0.8, 0.8), -fd * 0.25, pose), -fd, 1.15 + 0.20 * pose)
	f._bend(p, 0.04 + 0.07 * up * (1.0 - high) - 0.10 * high + 0.14 * low, 0.0, 0.0, 0.3)
	# ---- 照相机在哪：平常捧在胸口，端起来贴着眼
	var carry: Vector3 = f._on_chest(Vector3(0.0, -0.070, 0.165) * H)
	var eye: Vector3 = f._on_head(Vector3(0.10 * tall, 0.02, 1.52))
	if how == 2:
		# 胳膊多长举多高
		eye = ((f._rel(f.j.sh_l) as Transform3D).origin + (f._rel(f.j.sh_r) as Transform3D).origin) * 0.5 + Vector3(0.0, 0.90, 0.43).normalized() * (float(f._spec.upper) + float(f._spec.fore)) * 0.96
	var at := carry.lerp(eye, up)
	at.y += 0.0016 * H * sin(t * 1.9) * (1.0 - hush) * up
	var tip := lerpf(0.42, (-0.02 if how != 1 else -0.14) if how != 2 else 0.16, up) + 0.03 * snap - 0.10 * wind
	var way := Basis(Vector3.RIGHT, tip) * Basis(Vector3.BACK, 1.50 * tall)
	p.prop = "slr"
	p.prop_at = at
	p.prop_way = way
	p.slr = [wind, 0.9 * sin(t * 5.0) * focus]
	last.eye = at.distance_to(f._on_head(Vector3(0.0, 0.02, 1.0))) if how != 2 and up > 0.98 else -1.0
	# ---- 右手攥着机身，食指按快门，大拇指扳过片；左手从底下托着镜头
	var elbow := -1.0 + 0.9 * high
	var gr := at + way * (Vector3(-0.0430, -0.004, 0.002) * H)
	f._hand(p, -1.0, gr, way * Vector3(0.46, 0.50, 0.62), way * Vector3(0.92, 0.0, -0.30), Vector3(-0.55, elbow, 0.05), "pinch", "hold")
	var gl := at + way * (Vector3(0.010 + 0.006 * sin(t * 5.0) * focus, -0.0225, 0.024) * H)
	f._hand(p, 1.0, gl, (way * Vector3(-0.62, 0.12, 0.62)).lerp(Vector3(-0.45, 0.35, 0.75), tall), (way * Vector3(0.10, 1.0, -0.10)).lerp(Vector3(-0.90, 0.35, -0.10), tall), Vector3(0.40, elbow, -0.05), "palm", "cup")
	# ---- 脸：闭一只眼，屏住气；没端起来的时候东看看西看看
	var hunt := (1.0 - up) * (1.0 - wind)
	var gaze := Vector2(0.55 * sin(t * 0.7 + n), 0.10 + 0.16 * sin(t * 0.43))
	p.look = Vector2(0.0, 0.55 * high).lerp(gaze, hunt).lerp(Vector2(-0.10, -0.55), wind)
	_add(p, "neck", Vector3(0.06 * up - 0.30 * high + 0.10 * wind, 0.30 * sin(t * 0.7 + n) * hunt, -0.10 * tall))
	p.squint = 0.55 * up * (1.0 - high)
	p.press = 0.45 * hush
	p.brow_knit = 0.25 * focus
	p.smile = 0.20 + 0.45 * _beat(q, 0.66, 0.72, 0.84, 0.95) * float(_chance(n, 1.3) < 0.7)
	p.brow_up = 0.30 * hunt
	_shutter(p, what, u, e, t, n, carry)


func _shutter(p: Dictionary, what: String, u: float, e: float, t: float, n: int, carry: Vector3) -> void:
	if what == "" or e < 0.004:
		return
	var H: float = f.height
	match what:
		"frame":
			# 两只手比个框，眯一只眼往里瞧，往前推一推又拉回来
			var push := 0.045 * sin(u * 2.2)
			var mid: Vector3 = f._on_chest(Vector3(0.0, 0.070, 0.0) * H) + Vector3(0.0, 0.0, 0.225 + push) * H
			for sg: float in [1.0, -1.0]:
				_to(p, sg, e, mid + Vector3(sg * 0.044, -sg * 0.014, 0.0) * H, Vector3(-sg * 0.10, sg * 0.98, 0.10), Vector3(0.0, 0.0, -1.0 if sg > 0.0 else 1.0), Vector3(sg, -0.7, 0.0), "pinch", "point")
			p.prop_at = f._on_chest(Vector3(0.0, -0.105, 0.105) * H)
			p.prop_way = Basis(Vector3.RIGHT, 0.55)
			p.look = Vector2(0.0, -0.30)
			p.squint = 0.5 * e
			_add(p, "neck", Vector3(0.0, 0.0, 0.08 * sin(u * 1.6) * e))
		"clean":
			# 冲镜头哈口气，拿块布转着圈擦
			var huff := _beat(u, 0.5, 0.8, 1.3, 1.5)
			var rub := _beat(u, 1.6, 1.9, 3.7, 4.1)
			var face := Vector3(0.0, -0.075 * huff, 0.0)
			var at: Vector3 = f._on_chest(Vector3(0.010, 0.020, 0.190) * H) + Vector3(0, 0.030 * huff, -0.010 * huff) * H
			var way := Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.75)
			p.prop_at = carry.lerp(at, e)
			p.prop_way = Basis(Basis(Vector3.RIGHT, 0.42).get_rotation_quaternion().slerp(way.get_rotation_quaternion(), e))
			var cam: Vector3 = p.prop_at
			var turn: Basis = p.prop_way
			_to(p, 1.0, e, cam + turn * (Vector3(-0.036, -0.006, 0.0) * H), Vector3(-0.50, 0.50, 0.60), Vector3(-0.90, 0.15, 0.10), Vector3(0.6, -1.0, 0.0), "palm", "hold")
			var ring := Vector3(cos(u * 9.0), sin(u * 9.0), 0.0) * 0.008
			var dab := cam + turn * ((Vector3(0, -0.003, 0.046) + ring) * H)
			_to(p, -1.0, rub, dab, Vector3(0.45, -0.10, 0.70), (turn * Vector3(0, 0, -1)), Vector3(-1.0, -0.8, -0.1), "tips", "pinch")
			if rub > 0.5:
				p.tool = "rag"
				p.stick_at = p.ik_at_r
				p.stick_tip = (p.ik_at_r as Vector3) + turn * Vector3(0, 0, -0.1) * H
			p.open = 0.45 * huff
			p.look = Vector2(0.0, -0.55) + Vector2(0, face.y)
			_add(p, "neck", Vector3(0.16 * e, 0.0, 0.0))
		"sun":
			# 等光：手搭凉棚看看太阳，瞅一眼表，再看看天
			var watch := _beat(u, 1.7, 2.1, 3.3, 3.7)
			_to(p, -1.0, e * (1.0 - watch), f._on_head(Vector3(-0.42, 1.02, 0.86)), Vector3(0.80, 0.02, 0.60), Vector3(0.0, -0.90, 0.35), Vector3(-1.0, -0.2, 0.1), "palm", "flat")
			p.look = Vector2(0.25, 0.55).lerp(Vector2(0.15, -0.50), watch)
			_add(p, "neck", Vector3(-0.20 * (1.0 - watch) + 0.12 * watch, 0.0, 0.0) * e)
			p.squint = 0.65 * e * (1.0 - watch)
			p.press = 0.3 * watch
		"wave":
			# 冲被照的人摆手：往左点，再往左点，笑一个
			var side := sin(u * 5.0) * _beat(u, 0.6, 0.9, 2.4, 2.8)
			_to(p, 1.0, e, f._on_chest(Vector3(0.200 + 0.035 * side, 0.075, 0.165) * H), Vector3(0.20 + 0.35 * side, 0.85, 0.40), Vector3(-0.30, 0.10, 1.0), Vector3(1.0, -0.8, -0.2), "palm", "flat")
			p.look = Vector2(0.0, 0.05)
			p.smile = lerpf(float(p.smile), 0.85, e)
			p.happy = 0.45 * _beat(u, 2.6, 3.0, 3.8, 4.2)
			p.open = (0.10 + 0.22 * absf(sin(u * 8.0))) * _beat(u, 0.6, 0.9, 2.6, 3.0)
			p.brow_up = 0.4 * e


# ======================================================================
# 暗房：一张纸走三只盘子，影子一点一点显出来，对着灯看看，夹到绳上
# ======================================================================

const DESK := 0.270
const WASH := 44.0

func _tray(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var fd := float(dir)
	var now: Dictionary = pursuit._now("tray", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	var T := WASH * lerpf(1.10, 0.92, f.skill)
	var w: float = pursuit.chores._worked("tray", t, e > 0.02 and not last_busy) + (0.0 if dir > 0 else T * 0.45)
	var n := int(floorf(w / T))
	var q := fmod(w, T) / T
	p.yaw = f._facing(fd * deg_to_rad(18.0))
	var Z := DESK * H
	var top: float = Toys.DARK.y * H
	var pan := func(i: int) -> Vector3: return Vector3(Toys.TRAYS[i] * H, top + 0.0122 * H, Z - 0.024 * H)
	# 纸在哪：放进显影、晃着等它显出来、夹到停影、再夹到定影、举起来看、夹上绳子
	var beats := [[0.045, 0.430, 0], [0.500, 0.590, 1], [0.660, 0.760, 2]]
	var inside := -1
	var wet := 0.0
	for b: Array in beats:
		if q >= b[0] and q < b[1]:
			inside = b[2]
			wet = _beat(q, b[0], b[0] + 0.015, b[1] - 0.020, b[1])
	var seen := smoothstep(0.10, 0.34, q)
	var hz := lerpf(0.55, 0.42, f.skill)
	var rock := sin(w * TAU * hz)
	var over := Vector3.ZERO
	if inside < 0:
		if q < 0.045:
			over = pan.call(0) + Vector3(0.02, 0.095 * (1.0 - smoothstep(0.015, 0.045, q)), -0.01) * H
		elif q < 0.500:
			over = (pan.call(0) as Vector3).lerp(pan.call(1), smoothstep(0.465, 0.488, q)) + Vector3(0, 0.105 * _beat(q, 0.430, 0.448, 0.482, 0.500), 0) * H
		elif q < 0.660:
			over = (pan.call(1) as Vector3).lerp(pan.call(2), smoothstep(0.625, 0.648, q)) + Vector3(0, 0.105 * _beat(q, 0.590, 0.608, 0.642, 0.660), 0) * H
	var look_up := _beat(q, 0.785, 0.810, 0.865, 0.885)
	var hang := _beat(q, 0.865, 0.895, 0.955, 0.985)
	var which := n % 4
	var peg := Vector3(Toys.PEGS[3 - which], Toys.LINE.x - 0.022, Toys.LINE.y) * H + Vector3(0, 0, Z)
	if q >= 0.760:
		var view: Vector3 = f._on_head(Vector3(-0.55, 0.05, 2.35))
		over = (pan.call(2) as Vector3).lerp(view, smoothstep(0.765, 0.805, q)).lerp(peg, smoothstep(0.870, 0.905, q)) + Vector3(0, 0.05 * _beat(q, 0.760, 0.775, 0.790, 0.815), 0) * H
		over = over.lerp((pan.call(0) as Vector3) + Vector3(0.02, 0.095, -0.01) * H, smoothstep(0.957, 0.985, q))      # 夹好了，手回到头一只盘子上头
	last_busy = q > 0.42 and q < 0.51 or q > 0.58 and q < 0.67 or q > 0.75
	# ---- 身子：趴着看盘子，看片子的时候直起来，上绳的时候往上够
	# 夹照片得走到那只夹子底下去：站在当中够，胳膊短一截
	var face := Basis(Vector3.UP, float(p.yaw))
	var under := face * Vector3(peg.x / H * 1.0, 0.0, 0.080)
	var first := 1.0 if peg.x > 0.0 else -1.0
	var falls := []
	for step: Array in [[0.852 * T, first, under], [0.852 * T + 0.40, -first, under], [0.962 * T, -first, Vector3.ZERO], [0.962 * T + 0.40, first, Vector3.ZERO]]:
		falls.append([step[0], step[1], (step[2] as Vector3).x, (step[2] as Vector3).z, float(p.yaw)])
	p.x = (0.010 * sin(t * 0.36) - 0.008 * (inside - 1.0 if inside >= 0 else 0.0)) * H
	pursuit.study._tread(p, falls, q * T, T)
	var leggy := clampf((float(f._hip_y) / H - 0.51) / 0.05, 0.0, 1.0) * (1.0 - maxf(look_up, hang))
	f._dip(p, 0.040 * leggy * H)
	f._bend(p, 0.15 + 0.10 * leggy - 0.13 * maxf(look_up, hang), 0.03 * rock * wet, 0.0, 0.6)
	# ---- 左手端着盘子一个角，一抬一放；影子要出来了凑近了看
	var at_tray := inside if inside >= 0 else (0 if q < 0.05 or q > 0.957 else (1 if q < 0.63 else 2))
	var tilt := 0.050 * (0.5 + 0.5 * rock) * (1.0 - smoothstep(0.7, 1.0, float(inside < 0)))
	var corner: Vector3 = (pan.call(at_tray) as Vector3) + Vector3(Toys.TRAY.x * 0.36, 0.004 + Toys.TRAY.x * 0.36 * sin(tilt), -Toys.TRAY.z * 0.5 - 0.002) * H
	if at_tray == 2:
		corner = (pan.call(2) as Vector3) + Vector3(0.030, 0.006, -Toys.TRAY.z * 0.5 - 0.002) * H
	f._hand(p, 1.0, corner, Vector3(-0.35, -0.35, 0.85), Vector3(-0.80, -0.50, 0.10), Vector3(1.0, -0.5, -0.4), "pinch", "pinch")
	# ---- 右手竹夹子：拨着纸，夹住一角拎出来沥一沥
	var paper: Vector3 = (pan.call(at_tray) as Vector3) + Vector3(-0.030 + 0.010 * rock, 0.004, -0.012 + 0.006 * sin(w * 1.7)) * H
	var bite := paper if inside >= 0 else over
	var upright := maxf(1.0 - wet, 0.0) if inside < 0 else 0.0
	var stick := Vector3(0.34, -0.82, 0.46).lerp(Vector3(0.10, -0.55, 0.82), upright).normalized()
	if hang > 0.0 or look_up > 0.0:
		stick = Vector3(0.10, 0.28, 0.95).normalized()
	var grip := bite - stick * 0.074 * H
	f._hand(p, -1.0, grip, Vector3(0.36, -0.55, 0.72).lerp(Vector3(0.30, 0.45, 0.80), maxf(look_up, hang)), Vector3(0.72, -0.50, -0.30), Vector3(-1.0, -0.6, -0.3), "pinch", "pinch")
	p.tool = "tongs"
	p.stick_at = p.ik_at_r
	p.stick_tip = (p.ik_at_r as Vector3) + stick * 0.1 * H
	last.bite = bite
	last.dip = inside
	if inside < 0 and q < 0.955:
		p.prop = "print"
		p.prop_at = over
		p.prop_way = Basis(Vector3.UP, 0.10 * sin(t * 1.4)) * Basis(Vector3.RIGHT, 0.12 * sin(t * 2.3) * (1.0 - hang))
		p.photo = [which, 0.0 if q < 0.05 else 1.0]
	# 上绳：左手去捏那只夹子
	_to(p, 1.0, hang, peg + Vector3(0.006, 0.020, -0.004) * H, Vector3(-0.35, 0.65, 0.55), Vector3(-0.75, -0.15, 0.50), Vector3(1.0, -0.6, -0.1), "pinch", "pinch")
	_to(p, 1.0, look_up * (1.0 - hang), over + Vector3(0.028, -0.066, -0.002) * H, Vector3(-0.45, 0.45, 0.65), Vector3(-0.85, 0.0, 0.35), Vector3(1.0, -0.8, -0.1), "pinch", "pinch")
	var pegs := []
	for i in 4:
		var one := 3 - i
		var hung := one < which or one == which and q >= 0.955
		pegs.append(one if hung or n > 3 and one > which else -1)
	p.own_job = {"kind": "own_dark", "at": Z, "t": t, "rock": tilt if at_tray != 2 else tilt * 0.6, "busy": at_tray, "in_tray": inside, "slide": 0.010 * rock, "which": which, "seen": seen, "pegs": pegs}
	last.job = p.own_job
	# ---- 脸：白纸上慢慢出影子，越凑越近，出来了一乐
	var wait := _beat(q, 0.08, 0.14, 0.26, 0.32)
	var joy := _beat(q, 0.30, 0.34, 0.40, 0.44)
	p.look = Vector2(clampf(-(pan.call(at_tray) as Vector3).x / (0.30 * H), -0.5, 0.5) * -1.0, -0.62).lerp(Vector2(-0.12, 0.05), look_up).lerp(Vector2(clampf(peg.x / (0.25 * H), -0.5, 0.5), 0.32), hang)
	f._bend(p, 0.07 * wait, 0.0, 0.0, 0.5)
	p.squint = 0.35 * wait + 0.25 * look_up
	p.press = 0.25 * wait
	p.smile = 0.12 + 0.60 * joy + 0.35 * look_up * float(_chance(n, 0.8) < 0.7)
	p.brow_up = 0.45 * joy
	p.brow_knit = 0.25 * look_up * float(_chance(n, 0.8) >= 0.7)
	_add(p, "neck", Vector3(-0.16 * hang, 0.0, 0.10 * sin(t * 1.1) * look_up))
	match what:
		"nose":
			# 药水味儿冲：扭过脸，拿手背蹭蹭鼻子
			_to(p, 1.0, _beat(u, 0.3, 0.9, 2.3, 3.0), f._on_head(Vector3(0.10 + 0.05 * sin(u * 9.0), -0.42, 1.24)), Vector3(-0.85, 0.35, -0.10), Vector3(-0.05, 0.15, 1.0), Vector3(0.9, -0.6, 0.45), "wrist", "relax")
			_add(p, "neck", Vector3(-0.08, 0.22, 0.06) * e)
			p.squint = 0.6 * e
			p.brow_knit = 0.5 * e
			p.press = 0.4 * e
		"count":
			# 数着秒：手指头一下一下点着空气，嘴里念
			var tick := absf(sin(u * PI))
			# 手得抬到胸口以上：低了胳膊肘在手腕上头，手指头朝不了上，手腕来回跳
			_to(p, 1.0, e, f._on_chest(Vector3(0.130, 0.045 + 0.020 * tick, 0.200) * H), Vector3(-0.10, 0.50, 0.80), Vector3(-0.85, 0.20, -0.20), Vector3(1.0, -0.9, -0.1), "palm", "point")
			p.open = (0.08 + 0.20 * tick) * e
			p.look = Vector2(0.15, 0.10)
		"back":
			pursuit.trades._ease_back(p, u)
			p.tool = ""


var last_busy := false      ## 上一帧纸正从这只盘子挪到那只：手上占着，不停表
var free_lens := 0.0         ## 上一帧相机端起来几成
