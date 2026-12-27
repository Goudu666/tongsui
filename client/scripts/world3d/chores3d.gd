extends RefCounted
## 过日子的活：炒菜（切、下锅、颠勺、尝咸淡、装盘）、和面擀面条、守着一锅汤、养花（浇水、松土、剪枝、端详）。
## 花样在 pursuit3d.gd 的 DECK 里发牌，家什在 ware3d.gd，这里只管怎么摆（docs/MOTION.md「一直做一件事」）
##
## 灶台和花架子跟着人转（和滴定台一样），场景里有现成的灶台、饭桌（place.table）就不带柜子，东西摆在那上头
const Ware := preload("res://scripts/world3d/ware3d.gd")
const ALL := ["wok", "dough", "soup", "garden", "prune", "repot"]
const ROOM := 1.46       ## 两个人各做各的，隔开多远台子才不叠（米，场景里的尺寸）

var f: Node3D
var pursuit: RefCounted
var last := {}               ## 单测看：刀刃离菜多远、手离锅把多远……
var _done := {}              ## 哪件事 → [上一帧第几秒, 真干了几秒]


func _init(figure: Node3D, owner: RefCounted) -> void:
	f = figure
	pursuit = owner


func play(p: Dictionary, what: String, t: float, dir: int) -> void:
	if what in ["garden", "prune", "repot"]:
		_tend(p, what, t, dir)
	else:
		call("_" + what, p, t, dir)
	pursuit._stoop(p, t)              # 腿长的够不着台面，身子放低一点


static func _beat(u: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, u) * (1.0 - smoothstep(c, d, u))


func _add(p: Dictionary, k: String, v: Vector3) -> void:
	f._add(p, k, v)


func _to(p: Dictionary, sg: float, e: float, at: Vector3, fingers: Vector3, palm: Vector3, pole: Vector3, point := "palm", grip := "relax") -> void:
	pursuit._to(p, sg, e, at, fingers, palm, pole, point, grip)


## 干了几秒活：演花样的时候手停着，菜不会自己往下切
func _worked(what: String, t: float, busy: bool) -> float:
	var was: Array = _done.get(what, [t, t])
	var d := t - float(was[0])
	if d < 0.0 or d > 1.0:
		was = [t, t]
		d = 0.0
	_done[what] = [t, float(was[1]) + (0.0 if busy else d)]
	return _done[what][1]


## 来回的快动作（剁、颠）过了弹簧会变小：先放大这么多，出来正好（弹簧跟紧的时候 34 弧度每秒、阻尼 0.95，见 motion3d.gd 的 _tune）
static func _gain(hz: float) -> float:
	var r := TAU * hz / 34.0
	return sqrt(pow(1.0 - r * r, 2.0) + pow(2.0 * 0.95 * r, 2.0))


# ======================================================================
# 灶台前
# ======================================================================

## 台面多高、台子正中离人多远；有现成桌子的照桌子
func _counter(p: Dictionary, dir: int, turn := 24.0) -> Vector3:
	var H: float = f.height
	p.yaw = f._facing(float(dir) * deg_to_rad(turn))
	if f.place.has("table"):
		var k := maxf(f.scale.x, 0.01)
		return Vector3(0.0, float(f.place.table) / k, float(f.place.get("edge", 0.2)) / k + 0.085 * H)
	return Vector3(0.0, Ware.COUNTER.y * H, 0.252 * H)


## 切：刀起刀落，左手指头扣着往后退；cut 是切到哪儿（x，身高的几分之几），hz 一秒几刀，live 几分在动
func _knife(p: Dictionary, c: Vector3, cut: float, beat: float, hz: float, live: float, base: float) -> void:
	var H: float = f.height
	var lift := 0.5 - 0.5 * _gain(hz) * cos(TAU * beat)
	lift = lerpf(0.9, lift, live) * lerpf(0.030, 0.017, f.skill)
	var on := c + Vector3(cut, base, Ware.BOARD.y) * H
	# 刀尖不离板，把儿一抬一落地铡
	var hold := on + Vector3(-0.003, Ware.BLADE + 0.004 + lift, -0.078) * H
	var way := Vector3(0.02, -0.05 - lift * 7.0, 1.0)
	f._hand(p, -1.0, hold, Vector3(0.42, -0.40, 0.80), Vector3(0.78, -0.45, -0.15), Vector3(-1.0, -0.6, -0.3), "grip", "hold")
	p.tool = "cleaver"
	p.stick_at = hold
	p.stick_tip = hold + way * 0.1 * H
	last.blade = lift - 0.0
	# 猫爪：指尖往里扣着按住菜，指节挨着刀面
	f._hand(p, 1.0, on + Vector3(0.026, 0.024, -0.006) * H, Vector3(-0.62, -0.62, 0.42), Vector3(-0.45, -0.80, -0.30), Vector3(1.0, -0.35, -0.5), "tips", "tap")


## 刀剁到哪了：切一阵停一停、挪挪菜。返回 [第几刀, 在不在动]
func _chops(w: float, hz: float) -> Array:
	var T := 3.4
	var go := 2.6
	var n := floorf(w / T)
	var v := w - n * T
	var one := roundf(go * hz)
	return [n * one + minf(v * hz, one), 1.0 - smoothstep(go - 0.05, go + 0.15, v) + smoothstep(T - 0.15, T, v), T, one]


const FEAST := 47.0

func _wok(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var now: Dictionary = pursuit._now("wok", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	var T := FEAST * lerpf(1.18, 0.88, f.skill)
	var w := _worked("wok", t, e > 0.02 and not last.get("turning", false)) + (0.0 if dir > 0 else T * 0.40)      # 两个人一块儿做，一个切一个炒。手正从这样换到那样的时候不停表，不然就半道上悬着
	var n := int(floorf(w / T))
	var s := fmod(w, T)
	var q := s / T
	var c := _counter(p, dir)
	# 一轮：切菜、拿刀铲着下锅、翻炒、尝一口、再炒两下、装盘
	var sweep := _beat(q, 0.33, 0.355, 0.40, 0.42)
	var fry := smoothstep(0.415, 0.44, q) * (1.0 - smoothstep(0.985, 1.0, q))
	var taste := _beat(q, 0.66, 0.68, 0.745, 0.765)
	var serve := _beat(q, 0.82, 0.85, 0.94, 0.965)
	var chop := 1.0 - fry
	last.turning = absf(sweep - 0.5) < 0.497 or absf(fry - 0.5) < 0.497 or absf(taste - 0.5) < 0.497 or absf(serve - 0.5) < 0.497
	f._stand(p, 0.40 * chop - 0.45 * fry * (1.0 - taste) + 0.10 * sin(t * 0.7), -float(dir), 1.15)
	# ---- 切
	var hz := lerpf(1.5, 3.6, f.skill)
	var row := _chops(s, hz)
	var part := clampf(floorf(float(row[0])) / maxf(1.0, floorf(0.325 * T / float(row[2]) * float(row[3]))), 0.0, 1.0)
	var veg := (1.0 - part) * (1.0 - smoothstep(0.30, 0.33, q)) if q < 0.34 else smoothstep(0.985, 1.0, q)
	var cut := lerpf(Ware.BOARD.x - 0.026, Ware.BOARD.x + 0.072, part if q < 0.5 else 0.0)
	_knife(p, c, cut, float(row[0]), hz, float(row[1]) * (1.0 - e) * (1.0 - smoothstep(0.32, 0.335, q)) if q < 0.5 else 0.0, Ware.THICK)
	# ---- 下锅：刀面铲起来，左手拢着，端到锅沿一斜
	var W0 := c + Vector3(Ware.STOVE.x, Ware.BURNER, Ware.STOVE.y) * H
	var heap := c + Vector3(Ware.BOARD.x - 0.038, Ware.THICK, Ware.BOARD.y - 0.004) * H
	var go := smoothstep(0.355, 0.382, q)
	var tip := smoothstep(0.383, 0.398, q)
	var scoop := heap.lerp(W0 + Vector3(-0.050, 0.075, 0.010) * H, go) + Vector3(0, 0.035 * sin(go * PI), 0) * H
	if sweep > 0.004 and q < 0.5:
		_to(p, -1.0, sweep, scoop + Vector3(-0.062, 0.020 + 0.030 * tip, -0.020) * H, Vector3(0.80, -0.30 - 0.5 * tip, 0.45), Vector3(0.10, -0.70, 0.65), Vector3(-1.0, -0.6, -0.3), "grip", "hold")
		p.stick_tip = (p.stick_at as Vector3).lerp(p.ik_at_r, sweep) + ((p.stick_tip as Vector3) - (p.stick_at as Vector3)).lerp(Vector3(0.95, -0.10 - 0.55 * tip, 0.25) * 0.1 * H, sweep)
		p.stick_at = (p.stick_at as Vector3).lerp(p.ik_at_r, sweep)
		_to(p, 1.0, sweep, scoop + Vector3(0.046, 0.024, -0.010) * H, Vector3(-0.72, -0.35, 0.40), Vector3(-0.75, -0.35, 0.10), Vector3(1.0, -0.5, -0.4), "palm", "cup")
	var pile := clampf(part * 1.1, 0.0, 1.0) if q < 0.34 else 1.0 - smoothstep(0.388, 0.402, q)
	# ---- 炒：左手攥着锅把，右手铲子翻；熟手隔几秒颠一阵，生手只敢晃一晃。
	# 颠勺照真厨子量的数：往前送和往下斜错开一拍，锅底一直蹭着灶眼（docs/MOTION.md「数从哪来」）
	var food := smoothstep(0.392, 0.41, q) * (1.0 - smoothstep(0.885, 0.925, q))
	var hop_t := fmod(s, 5.6)
	var shake := _beat(hop_t, 2.3, 2.7, 4.3, 4.7) * fry * (1.0 - taste) * (1.0 - serve) * (1.0 - e)
	var able := smoothstep(0.30, 0.60, f.skill)
	var rate := lerpf(1.5, 2.3, able)
	var hop := s * rate
	var big := 0.0
	if what == "show" and q > 0.42 and q < 0.82:
		# 大颠：攒足了劲往上一扬，菜飞起老高，眼睛跟着，稳稳接住
		big = _beat(u, 0.7, 1.0, 2.1, 2.4)
		hop = (u - 1.0) * 0.9 + 0.18
		shake = big
	var g := _gain(rate) if big == 0.0 else 1.0
	var push := shake * lerpf(0.010, 0.024, able) * g * sin(TAU * hop)
	var pitch := shake * lerpf(0.05, 0.22, able) * g * sin(TAU * hop + 1.0)
	var W := W0 + Vector3(0.0, 0.006 * absf(pitch) / 0.2 + 0.020 * big, push) * H
	var turn := Vector3(pitch, 0.0, 0.0)
	# 装盘：锅端起来往盘子上一斜，铲子往下拨
	var plate := c + Vector3(Ware.PLATE.x, 0.0, Ware.PLATE.y) * H
	W = W.lerp(plate + Vector3(0.105, 0.085, -0.002) * H, serve) + Vector3(0, 0.030 * sin(serve * PI), 0) * H
	turn.z += 0.92 * _beat(q, 0.855, 0.875, 0.93, 0.945) * serve
	p.prop = "wok"
	p.prop_at = W
	p.prop_rot = turn
	p.pan = {"food": food, "fly": shake * lerpf(0.10, 0.75, able) + 1.6 * big, "hop": hop, "spin": 0.6 * sin(t * 2.6) * fry}
	var ear := W + Basis.from_euler(turn) * (Ware.EAR * H)
	_to(p, 1.0, fry, ear, Vector3(-0.35, -0.10, 0.90), Vector3(-0.30, -1.0, 0.0), Vector3(1.0, -0.4, -0.7), "grip", "hold")
	if fry > 0.5:
		last.ear = ear
	var stir := t * lerpf(4.0, 6.4, f.skill)
	var bed := W + Vector3(0.026 * cos(stir), 0.012, 0.030 * sin(stir)) * H
	bed += Vector3(-0.050, 0.060, -0.020) * H * shake      # 颠的时候铲子让开
	var lever := Vector3(-0.045, 0.100, -0.050)
	if fry > 0.004:
		var hand := bed + lever * H
		_to(p, -1.0, fry, hand, Vector3(0.45, -0.45, 0.75), Vector3(0.70, -0.40, -0.20), Vector3(-1.0, -0.6, -0.3), "grip", "hold")
		var tip_at := bed
		if taste > 0.004:
			# 尝咸淡：铲尖上挑一点，吹两下，抿一口
			var lips: Vector3 = pursuit._lips()
			_to(p, -1.0, taste, lips + Vector3(-0.075, -0.030, 0.062) * H, Vector3(0.80, 0.10, -0.35), Vector3(0.20, -0.75, -0.50), Vector3(-1.0, -0.8, 0.2), "grip", "hold")
			tip_at = tip_at.lerp(lips + Vector3(0.0, 0.002, 0.020) * H, taste)
			# 左手松开锅把，在底下接着，别滴在身上（够着锅把的时候身子是探过去的，不松开嘴就凑不到铲子上）
			_to(p, 1.0, taste, lips + Vector3(0.018, -0.085, 0.050) * H, Vector3(-0.85, 0.10, 0.45), Vector3(-0.05, 1.0, 0.05), Vector3(1.0, -0.9, 0.0), "palm", "cup")
		if fry > 0.5:
			p.tool = "spatula"
			p.stick_at = p.ik_at_r
			p.stick_tip = tip_at
		else:
			p.stick_tip = (p.stick_tip as Vector3) - (p.stick_at as Vector3) + (p.ik_at_r as Vector3)
			p.stick_at = p.ik_at_r
	var ready := _beat(q, 0.90, 0.93, 1.0, 1.01) + (1.0 - smoothstep(0.02, 0.36, q))
	p.own_range = {"mode": "wok", "top": c.y, "at": c.z, "base": not f.place.has("table"), "t": t, "hue": n % 3, "veg": veg, "cut": cut, "pile": pile * (1.0 - smoothstep(0.96, 1.0, q)),
		"pile_at": heap.lerp(scoop, sweep) - c + Vector3(0, 0.001, 0) * H, "dish": clampf(ready, 0.0, 1.0), "rest": fry > 0.5,
		"fire": smoothstep(0.34, 0.37, q) * (1.0 - smoothstep(0.83, 0.86, q)), "steam": 0.9 * food * (1.0 - serve)}
	# ---- 身子和脸
	var look := Vector2(-0.10, -0.62) * chop + Vector2(0.16, -0.60) * fry
	var leggy := clampf((float(f._hip_y) / H - 0.51) / 0.05, 0.0, 1.0) * fry * (1.0 - taste)      # 腿长胳膊短的，锅把就远：多弯一点、沉一点
	f._dip(p, 0.020 * leggy * H)
	f._bend(p, 0.13 + 0.09 * leggy - 0.05 * shake - 0.10 * taste + 0.05 * serve, -0.06 * chop + 0.10 * fry - 0.16 * serve - 0.34 * sweep * (1.0 - go) * float(q < 0.5), 0.0, 0.7)
	_add(p, "neck", Vector3(0.05 * chop - 0.06 * taste, -0.08 * chop + 0.10 * fry * (1.0 - taste), 0.0))
	p.smile = 0.16 + 0.20 * fry * f.skill
	p.press = 0.28 * chop * (1.0 - f.skill * 0.6)
	p.brow_knit = 0.22 * chop * (1.0 - f.skill)
	p.squint = 0.22 * food * (1.0 - serve)
	if taste > 0.0:
		var k := (q - 0.66) / 0.105
		var blow := _beat(k, 0.18, 0.26, 0.42, 0.48)
		var sip := _beat(k, 0.50, 0.56, 0.66, 0.72)
		var judge := _beat(k, 0.66, 0.74, 0.98, 1.1)
		var good: bool = n % 3 != 1 or f.skill > 0.6      # 生手三回里有一回咸了
		look = look.lerp(Vector2(0.0, -0.45), taste)
		p.round = 0.85 * blow
		p.open = 0.10 * blow + 0.26 * sip
		p.press = 0.45 * judge
		p.blink = 0.85 * judge if good else 0.0
		p.squint = 0.0 if good else 0.65 * judge
		p.smile = lerpf(float(p.smile), 0.65 if good else -0.35, judge)
		p.brow_up = 0.35 * maxf(blow, judge)
		p.brow_knit = 0.0 if good else 0.55 * judge
		_add(p, "neck", Vector3(0.10 * judge * absf(sin(t * 5.0)) if good else 0.0, 0.0 if good else 0.12 * judge * sin(t * 9.0), 0.0))
	if serve > 0.0:
		look = look.lerp(Vector2(-0.40, -0.60), serve)
		_add(p, "neck", Vector3(0.0, -0.22 * serve, 0.0))
		p.smile = lerpf(float(p.smile), 0.45, serve)
	p.look = look
	_kitchen_trick(p, what, u, e, chop > 0.5 and sweep < 0.01, W0, c, big)


## 灶台前的小动作，切菜、炒菜、和面、炖汤都用得上：手正忙哪样就照哪样演
func _kitchen_trick(p: Dictionary, what: String, u: float, e: float, cutting: bool, pot: Vector3, c: Vector3, big := 0.0) -> void:
	if what == "":
		return
	var H: float = f.height
	match what:
		"show":
			if cutting:
				# 露一手：眼睛抬起来不看刀，笃笃笃一溜儿剁得飞快
				var go := _beat(u, 0.4, 0.8, 2.6, 3.0)
				var quick := absf(sin(u * 17.0)) * go
				p.ik_at_r = (p.ik_at_r as Vector3) + Vector3(0.0, 0.014 * quick - 0.010 * go, 0.0) * H
				p.stick_at = p.ik_at_r
				p.stick_tip = (p.ik_at_r as Vector3) + Vector3(0.02, -0.10 - 0.12 * quick, 1.0) * 0.1 * H
				_add(p, "neck", Vector3(-0.26 * go, 0.16 * go, 0.05 * go * sin(u * 5.0)))
				p.look = (p.look as Vector2).lerp(Vector2(0.1, 0.0), go)
			else:
				p.look = (p.look as Vector2).lerp(Vector2(0.15, 0.30 * _beat(u, 1.0, 1.4, 1.8, 2.3) - 0.45), e)
				_add(p, "neck", Vector3(-0.24 * _beat(u, 1.0, 1.4, 1.8, 2.3), 0.0, 0.0))
				p.open = 0.30 * big
				p.own_range.flare = 0.8 * _beat(u, 1.0, 1.2, 2.2, 2.7)
			p.smile = lerpf(float(p.smile), 0.85, e)
			p.brow_up = 0.55 * e
			p.happy = 0.5 * _beat(u, 2.2, 2.6, 3.4, 3.9)
			p.smirk = 0.4 * e
		"hurt":
			# 烫着、切着了：嘶一声缩手，甩两下，捏住耳垂
			var jerk := _beat(u, 0.15, 0.30, 0.8, 1.1)
			var shake := _beat(u, 0.7, 0.9, 1.5, 1.8)
			var lobe := _beat(u, 1.6, 2.0, 3.3, 3.8)
			_to(p, 1.0, maxf(jerk, shake), f._on_chest(Vector3(0.150, -0.020 + 0.030 * sin(u * 24.0) * shake, 0.170) * H), Vector3(-0.15, 0.35 + 0.6 * sin(u * 24.0) * shake, 0.80), Vector3(-0.35, -0.85, 0.10), Vector3(1.0, -0.8, 0.0), "palm", "soft")
			_to(p, 1.0, lobe, f._on_head(Vector3(0.98, -0.48, 0.14)), Vector3(-0.35, 0.90, -0.25), Vector3(-0.85, 0.05, 0.30), Vector3(1.0, -0.8, 0.3), "pinch", "pinch")
			f._bend(p, -0.10 * jerk, 0.0, 0.0, 0.5)
			_add(p, "neck", Vector3(-0.08 * jerk, 0.10 * lobe, 0.14 * lobe))
			p.wide = 0.8 * jerk
			p.blink = 0.92 * _beat(u, 0.55, 0.70, 1.3, 1.6)
			p.open = 0.38 * jerk
			p.press = 0.4 * lobe
			p.brow_up = 0.7 * maxf(jerk, 0.6 * lobe)
			p.brow_knit = 0.55 * e
			p.smile = lerpf(float(p.smile), -0.30, e) + 0.45 * _beat(u, 2.8, 3.2, 3.7, 4.1)
			p.look = (p.look as Vector2).lerp(Vector2(0.45, -0.30), maxf(jerk, shake))
		"sting":
			# 葱辣着眼、油烟呛着：脸往旁边一扭，拿手背抹眼睛，吸吸鼻子
			var wipe := _beat(u, 0.7, 1.2, 2.7, 3.2)
			_to(p, 1.0, wipe, f._on_head(Vector3(0.42 + 0.10 * sin(u * 8.0), 0.08, 1.14)), Vector3(-0.85, 0.35, -0.10), Vector3(-0.05, 0.15, 1.0), Vector3(0.9, -0.6, 0.45), "wrist", "relax")
			_add(p, "neck", Vector3(-0.10 * e, 0.30 * e, 0.10 * e))
			f._bend(p, -0.05 * e, 0.10 * e, 0.0, 0.2)
			p.squint = 0.75 * e
			p.blink = maxf(0.95 * wipe, 0.9 * absf(sin(u * 7.0)) * _beat(u, 0.2, 0.4, 0.8, 1.0))
			p.brow_knit = 0.60 * e
			p.brow_up = 0.35 * e
			p.press = 0.45 * e
			p.tear = 0.8 * _beat(u, 0.5, 1.0, 3.0, 3.8)
			p.smile = lerpf(float(p.smile), -0.12, e)
		"salt":
			# 捏一撮盐，手举得高高的往下捻
			var get := _beat(u, 0.3, 0.7, 0.9, 1.3)
			var high := _beat(u, 1.0, 1.6, 3.1, 3.7)
			_to(p, 1.0, get, c + Vector3(0.026, 0.044, 0.040) * H, Vector3(-0.30, -0.80, 0.45), Vector3(-0.35, -0.55, -0.70), Vector3(1.0, -0.5, -0.4), "pinch", "pinch")
			var rub := 0.004 * sin(u * 22.0) * high
			_to(p, 1.0, high, pot + Vector3(0.020 + rub, lerpf(0.120, 0.160, f.skill), 0.0) * H, Vector3(-0.25, -0.85, 0.40), Vector3(-0.60, -0.35, -0.60), Vector3(1.0, 0.1, -0.3), "pinch", "pinch")
			_add(p, "neck", Vector3(0.0, 0.08 * high, -0.10 * high * f.skill))
			p.smile = lerpf(float(p.smile), 0.40, e)
			p.squint = 0.30 * high
			p.brow_up = 0.35 * high
			p.look = (p.look as Vector2).lerp(Vector2(0.25, -0.40), e)
		"wipe":
			# 手上占着，抬起手腕蹭一把脑门的汗
			var swipe := smoothstep(0.7, 1.7, u)
			_to(p, 1.0, _beat(u, 0.1, 0.7, 1.9, 2.6), f._on_head(Vector3(lerpf(-0.45, 0.65, swipe), 0.46, 1.16)), Vector3(-0.88, 0.25, -0.1), Vector3(-0.05, 0.10, 1.0), Vector3(0.9, -0.5, 0.45), "wrist", "relax")
			p.blink = 0.7 * _beat(u, 0.7, 0.9, 1.5, 1.8)
			p.open = 0.18 * _beat(u, 1.6, 1.9, 2.3, 2.7)
			_add(p, "neck", Vector3(-0.10 * e, 0, 0))


# ======================================================================
# 和面、擀开、叠起来切面条
# ======================================================================

const NOODLE := 46.0

func _dough(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var now: Dictionary = pursuit._now("dough", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	var T := NOODLE * lerpf(1.15, 0.90, f.skill)
	var w := _worked("dough", t, e > 0.02) + (0.0 if dir > 0 else T * 0.45)
	var s := fmod(w, T)
	var q := s / T
	var c := _counter(p, dir)
	var knead := 1.0 - smoothstep(0.40, 0.43, q) + smoothstep(0.985, 1.0, q)
	var roll := _beat(q, 0.40, 0.43, 0.74, 0.77)
	var slice := _beat(q, 0.76, 0.79, 0.965, 0.99)
	var z0 := Ware.BOARD.y
	# ---- 揉：掌根往前推，往回一叠，转半个圈，再推
	var one := lerpf(1.9, 1.35, f.skill)
	var v := fmod(w, one) / one
	var k := floorf(w / one)
	var push := smoothstep(0.06, 0.42, v) * (1.0 - smoothstep(0.50, 0.74, v))
	var turn := smoothstep(0.72, 0.98, v)
	var press := _beat(v, 0.04, 0.20, 0.40, 0.52)
	var o := c + Vector3(0.0, 0.024 - 0.008 * press, z0 - 0.012 + 0.030 * push) * H
	var squash := Vector3(1.0 + 0.10 * press, 1.0 - 0.30 * press, 1.0 + 0.32 * push)
	var spin := (k + turn) * PI * 0.5
	f._stand(p, 0.15 * sin(t * 0.6), -float(dir), 1.2)
	var grow := smoothstep(0.42, 0.72, q)
	var gone := smoothstep(0.41, 0.45, q) if q < 0.98 else 0.0
	p.own_range = {"mode": "dough", "top": c.y, "at": c.z, "base": not f.place.has("table"), "t": t, "hue": 3, "spin": 0.0, "roll": 0.0, "pin": Vector3(0.0, 0.0125, z0 + 0.088) * H}
	var run: Dictionary = p.own_range
	if gone < 0.99:
		run.dough = Transform3D(Basis.from_scale(squash * Vector3(1.0 + 0.5 * gone, 1.0 - 0.85 * gone, 1.0 + 0.5 * gone)) * Basis(Vector3.UP, spin), o - c)
	for sg: float in [1.0, -1.0]:
		f._hand(p, sg, o + Vector3(sg * 0.020, 0.030 - 0.010 * press, -0.022 + 0.014 * push) * H, Vector3(-sg * 0.30, -0.10 + 0.25 * press, 0.92), Vector3(sg * 0.05, -1.0, 0.10), Vector3(sg, -0.15, -0.45), "palm", "drape" if press < 0.5 else "flat")
	# 转面：两手一前一后拧着
	var twist := sin(turn * PI)
	p.ik_at_l = (p.ik_at_l as Vector3) + Vector3(0.022, -0.006, 0.018) * H * twist
	p.ik_at_r = (p.ik_at_r as Vector3) + Vector3(-0.022, -0.006, -0.014) * H * twist
	# ---- 擀：两手按着杖子，往前推、往回带，每三下把面转一转
	var beat := s * lerpf(0.65, 1.0, f.skill)
	var z := z0 + 0.040 * sin(TAU * beat) * lerpf(0.6, 1.0, grow)
	var pin := Vector3(0.0, 0.0125 + 0.006, z)
	if roll > 0.0 or (q > 0.4 and q < 0.79):
		run.pin = (run.pin as Vector3).lerp(pin * H, roll)
		run.roll = -z * roll / 0.0125 * 1.0
		run.skew = 0.10 * sin(floorf(beat / 3.0) * 2.0) * roll
	var fold := smoothstep(0.745, 0.785, q)
	run.sheet = lerpf(0.045, 0.094, grow) * smoothstep(0.42, 0.45, q) * (1.0 - smoothstep(0.775, 0.79, q))
	run.fold = lerpf(1.0, 0.34, fold)
	run.spin = floorf(beat / 3.0) * 0.9 + 0.9 * smoothstep(0.80, 1.0, fposmod(beat / 3.0, 1.0))
	for sg: float in [1.0, -1.0]:
		_to(p, sg, roll, c + (pin + Vector3(sg * 0.082, 0.010, -0.006)) * H, Vector3(-sg * 0.25, -0.10, 0.95), Vector3(0.0, -1.0, 0.12), Vector3(sg, -0.2, -0.45), "palm", "flat")
	# ---- 切：叠好的面片一刀一刀切下去，抖开
	if slice > 0.004:
		var hz := lerpf(1.6, 3.2, f.skill)
		var at := maxf(s - 0.79 * T, 0.0)
		var row := _chops(at, hz)
		var part := clampf(float(row[0]) / (0.165 * T / float(row[2]) * float(row[3])), 0.0, 1.0)
		var cut := lerpf(-0.055, 0.050, part)
		var was := {}
		for key: String in ["at", "fd", "pn", "pl", "of"]:
			for h: String in ["l", "r"]:
				was[key + h] = p["ik_%s_%s" % [key, h]]
		_knife(p, c, cut, float(row[0]), hz, float(row[1]) * (1.0 - e), 0.002)
		for key: String in ["at", "fd", "pn", "pl", "of"]:
			for h: String in ["l", "r"]:
				var id := "ik_%s_%s" % [key, h]
				p[id] = (was[key + h] as Vector3).slerp(p[id], slice) if key in ["fd", "pn", "pl"] else (was[key + h] as Vector3).lerp(p[id], slice)
		var way := (p.stick_tip as Vector3) - (p.stick_at as Vector3)
		p.stick_at = p.ik_at_r
		p.stick_tip = (p.ik_at_r as Vector3) + way
		if slice < 0.5:
			p.erase("stick_at")
			p.erase("stick_tip")
		run.veg = (1.0 - part) * smoothstep(0.775, 0.79, q) * (1.0 - smoothstep(0.965, 0.98, q))
		run.cut = cut
		run.pile = part * (1.0 - smoothstep(0.975, 0.995, q))
		run.pile_at = Vector3(-0.095, 0.002, z0) * H
	# ---- 身子：推的时候整个上身压上去
	var heave := press * knead
	var ride := roll * (0.5 + 0.5 * sin(TAU * beat))
	f._bend(p, 0.17 + 0.09 * heave + 0.07 * ride, 0.05 * sin(k * PI) * knead, 0.0, 0.5)
	p.z = float(p.get("z", 0.0)) + (0.012 * heave + 0.010 * ride) * H
	_add(p, "neck", Vector3(0.05, 0.0, 0.04 * sin(t * 0.9)))
	p.look = Vector2(0.0, -0.64)
	p.press = 0.40 * heave + 0.15 * ride
	p.brow_knit = 0.20 * heave
	p.smile = 0.16 + 0.12 * slice
	if what == "slap" and knead < 0.5:      # 面都擀开了，没得摔
		what = "poke"
	match what:
		"poke":
			# 拿指头戳一下面，看它弹回来，满意地点点头
			var on := _beat(u, 0.4, 0.9, 1.5, 1.9)
			var dab := _beat(u, 0.9, 1.1, 1.15, 1.4)
			var spot := c + Vector3(0.012, (0.056 if knead > 0.5 else 0.016) - 0.012 * dab, z0 - 0.010) * H
			_to(p, -1.0, on, spot, Vector3(0.35, -0.75, 0.55), Vector3(0.40, -0.55, -0.60), Vector3(-1.0, -0.4, -0.3), "tips", "point")
			_to(p, 1.0, e, f._on_hips(Vector3(float(f._spec.hip_half) * 1.45, 0.050 * H, -0.020 * H)), Vector3(-0.55, -0.45, 0.65), Vector3(-0.90, -0.20, -0.15), Vector3(1.0, 0.0, -0.5), "palm", "drape")
			_add(p, "neck", Vector3(0.10 * _beat(u, 2.2, 2.4, 2.5, 2.8) + 0.08 * _beat(u, 2.8, 3.0, 3.1, 3.4), 0.0, 0.12 * _beat(u, 1.3, 1.6, 2.4, 2.8)))
			p.brow_up = 0.5 * _beat(u, 1.2, 1.5, 2.6, 3.0)
			p.smile = lerpf(0.16, 0.60, _beat(u, 1.8, 2.2, 3.2, 3.6))
		"slap":
			# 抡起来往案上一摔，啪
			var up := _beat(u, 0.3, 0.9, 1.15, 1.32) + _beat(u, 1.7, 2.2, 2.45, 2.62)
			var hit := maxf(_beat(u, 1.25, 1.33, 1.38, 1.7), _beat(u, 2.55, 2.63, 2.68, 3.0))
			for sg: float in [1.0, -1.0]:
				_to(p, sg, e, c + Vector3(sg * 0.030, 0.034 + 0.20 * up, z0 - 0.030 - 0.03 * up) * H, Vector3(-sg * 0.45, 0.10 + 0.4 * up, 0.75), Vector3(-sg * 0.75, -0.30, 0.10), Vector3(sg, -0.5, -0.3), "palm", "cup")
			if run.has("dough"):
				run.dough = Transform3D(Basis.from_scale(Vector3(1.0 + 0.22 * hit, 1.0 - 0.38 * hit, 1.0 + 0.22 * hit)), Vector3(0.0, 0.024 - 0.008 * hit + 0.20 * up * e, z0 - 0.012 - 0.030 * up * e) * H)
			f._bend(p, -0.16 * up + 0.10 * hit, 0.0, 0.0, 0.4)
			p.press = 0.6 * up
			p.open = 0.30 * hit
			p.brow_up = 0.5 * up
			p.smile = lerpf(0.16, 0.65, _beat(u, 2.5, 2.8, 3.4, 3.8))
		"flour":
			# 鼻子痒，拿手一蹭，蹭了一鼻子白，自己斗鸡眼往下瞅
			var rub := _beat(u, 0.3, 0.8, 1.6, 2.1)
			_to(p, -1.0, rub, f._on_head(Vector3(-0.06, -0.22 + 0.05 * sin(u * 14.0), 1.30)), Vector3(0.75, 0.55, -0.15), Vector3(0.20, 0.10, 0.95), Vector3(-0.9, -0.8, 0.3), "tips", "point")
			p.squint = 0.5 * rub
			p.look = (p.look as Vector2).lerp(Vector2(0.0, -0.85), _beat(u, 2.0, 2.3, 3.0, 3.3))
			_add(p, "neck", Vector3(-0.14 * e, 0.0, 0.10 * _beat(u, 2.0, 2.4, 3.2, 3.7)))
			p.smile = lerpf(0.16, 0.75, _beat(u, 2.9, 3.2, 3.8, 4.2))
			p.happy = 0.6 * _beat(u, 3.0, 3.3, 3.7, 4.1)
			p.flush = 0.3 * e
		"sticky":
			# 水放多了，面糊在手上，甩不掉
			var stick := _beat(u, 0.3, 0.8, 3.2, 3.8)
			var pull := sin(u * 6.5) * stick
			for sg: float in [1.0, -1.0]:
				_to(p, sg, stick, f._on_chest(Vector3(sg * (0.052 + 0.024 * maxf(0.0, sg * pull)), -0.080 + 0.020 * absf(pull), 0.190) * H), Vector3(-sg * 0.25, 0.50, 0.75), Vector3(-sg * 0.90, 0.10, -0.10), Vector3(sg, -0.9, 0.0), "palm", "open")
			p.brow_knit = 0.55 * stick
			p.brow_up = 0.35 * stick
			p.press = 0.35 * stick
			p.smile = lerpf(0.16, -0.28, e)
			_add(p, "neck", Vector3(-0.04 * e, 0.10 * pull, 0.0))
			p.look = Vector2(0.15 * sin(u * 3.0), -0.50)
		"wipe":
			_kitchen_trick(p, what, u, e, true, c, c)


# ======================================================================
# 守着一锅汤：慢慢搅，舀一勺吹吹尝尝，盖上盖等着，掀开闻一闻
# ======================================================================

const SIMMER := 38.0

func _soup(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var fd := float(dir)
	var now: Dictionary = pursuit._now("soup", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	var w := _worked("soup", t, e > 0.02) + (0.0 if dir > 0 else SIMMER * 0.5)
	var n := int(floorf(w / SIMMER))
	var q := fmod(w, SIMMER) / SIMMER
	var c := _counter(p, dir, 28.0)
	var wait := _beat(q, 0.56, 0.59, 0.84, 0.87)      # 盖着盖等
	var taste := _beat(q, 0.30, 0.33, 0.45, 0.48)
	var sniff := _beat(q, 0.88, 0.90, 0.95, 0.97)
	var pot := c + Vector3(Ware.STOVE.x - 0.055, Ware.BURNER - 0.003, Ware.STOVE.y) * H
	f._stand(p, -0.45 * wait * fd + 0.18 * sin(t * 0.5), -fd, lerpf(1.1, 1.0, wait))
	# 右手长勺
	var stir := t * lerpf(1.8, 2.6, f.skill)
	var bowl := pot + Vector3(0.026 * cos(stir), 0.048, 0.022 * sin(stir)) * H
	var hand := bowl + Vector3(-0.038 + 0.006 * cos(stir), 0.108, -0.046) * H
	f._hand(p, -1.0, hand, Vector3(0.45, -0.50, 0.72), Vector3(0.72, -0.40, -0.25), Vector3(-1.0, -0.6, -0.3), "grip", "hold")
	var tip_at := bowl
	if taste > 0.004:
		var lips: Vector3 = pursuit._lips()
		_to(p, -1.0, taste, lips + Vector3(-0.088, -0.026, 0.062) * H, Vector3(0.80, 0.05, -0.35), Vector3(0.20, -0.80, -0.45), Vector3(-1.0, -0.8, 0.2), "grip", "hold")
		tip_at = tip_at.lerp(lips + Vector3(0.0, -0.016, 0.028) * H, taste)
	# 盖上盖：长勺搁手里垂着
	var low: Vector3 = f._on_chest(Vector3(-0.145, -0.110, 0.150) * H)
	_to(p, -1.0, wait, low, Vector3(0.30, 0.10, 0.88), Vector3(0.90, -0.10, 0.0), Vector3(-1.0, -0.6, -0.3), "grip", "hold")
	tip_at = tip_at.lerp(low + Vector3(0.055, 0.060, 0.080) * H, wait)
	p.tool = "ladle"
	p.stick_at = p.ik_at_r
	p.stick_tip = tip_at
	# 左手：平常叉着腰；盖盖、掀盖是它
	f._hand(p, 1.0, f._on_hips(Vector3(float(f._spec.hip_half) * 1.45, 0.050 * H, -0.020 * H)), Vector3(-0.55, -0.45, 0.65), Vector3(-0.90, -0.20, -0.15), Vector3(1.0, 0.0, -0.5), "palm", "drape")
	var aside := c + Vector3(0.190, 0.002, 0.010) * H
	var on := pot + Vector3(0, Ware.POT * 0.985, 0) * H
	var there := smoothstep(0.525, 0.565, q) * (1.0 - smoothstep(0.865, 0.905, q))
	var carry := _beat(q, 0.505, 0.525, 0.565, 0.585) + _beat(q, 0.845, 0.865, 0.905, 0.925)
	var lid := aside.lerp(on, there) + Vector3(0, 0.075 * sin(there * PI), 0) * H
	var peek := 0.0
	if what == "sniff" and there > 0.99:
		peek = _beat(u, 0.4, 0.9, 2.6, 3.1)      # 盖着的时候掀条缝
	var tilt := 0.5 * sin(there * PI) + 0.45 * peek
	var held := maxf(carry, peek)
	_to(p, 1.0, held, lid + Vector3(0.0, 0.034 + 0.012 * peek, -0.004) * H, Vector3(-0.55, -0.45, 0.60), Vector3(-0.35, -0.85, -0.20), Vector3(1.0, -0.2, -0.4), "pinch", "pinch")
	last.lid = lid
	p.own_range = {"mode": "soup", "top": c.y, "at": c.z, "base": not f.place.has("table"), "t": t, "spin": -t * 0.5 * (1.0 - wait), "fire": lerpf(1.0, 0.5, wait),
		"steam": maxf(1.0 - there, 0.25 + 0.75 * peek), "lid": Transform3D(Basis(Vector3.BACK, -tilt), lid - c)}
	f._bend(p, lerpf(0.09, 0.0, wait) + 0.10 * sniff - 0.04 * taste, 0.0, 0.0, 0.6)
	_add(p, "neck", Vector3(0.04 + 0.10 * sniff, 0.06 - 0.24 * wait * fd * sin(t * 0.45), 0.05 * sin(t * 0.6)))
	p.look = Vector2(0.06, -0.62).lerp(Vector2(-fd * 0.35 * sin(t * 0.45), 0.02), wait)
	p.smile = 0.26
	p.blink = 0.9 * _beat(q, 0.90, 0.91, 0.94, 0.95)
	p.brow_up = 0.35 * sniff
	p.smile = float(p.smile) + 0.35 * sniff
	if taste > 0.0:
		var k := (q - 0.30) / 0.18
		var blow := _beat(k, 0.20, 0.27, 0.44, 0.50)
		var sip := _beat(k, 0.52, 0.58, 0.68, 0.74)
		var judge := _beat(k, 0.68, 0.76, 0.95, 1.05)
		var good: bool = n % 3 != 1 or f.skill > 0.6
		p.look = Vector2(0.0, -0.45).lerp(Vector2(fd * 0.2, 0.25), judge)
		p.round = 0.85 * blow
		p.open = 0.10 * blow + 0.26 * sip
		p.press = 0.4 * judge
		p.brow_up = 0.35 * maxf(blow, judge)
		p.brow_knit = 0.0 if good else 0.5 * judge
		p.squint = 0.0 if good else 0.55 * judge
		p.smile = lerpf(0.26, 0.70 if good else -0.30, judge)
		p.happy = 0.5 * judge if good else 0.0
	match what:
		"sniff":
			# 拿手把热气往鼻子跟前扇
			if peek <= 0.0 and there < 0.5:
				var fan := _beat(u, 0.3, 0.8, 2.4, 2.9)
				_to(p, 1.0, fan, pot + Vector3(0.050 + 0.020 * sin(u * 9.0), 0.150 + 0.020 * cos(u * 9.0), -0.020) * H, Vector3(-0.70, 0.35, 0.35), Vector3(-0.25, 0.35, -0.85), Vector3(1.0, -0.6, -0.2), "palm", "soft")
			f._bend(p, 0.12 * e, 0.0, 0.0, 0.5)
			p.blink = 0.95 * _beat(u, 1.2, 1.5, 2.6, 3.0)
			p.brow_up = 0.5 * e
			p.smile = lerpf(0.26, 0.80, _beat(u, 1.4, 2.0, 3.4, 3.9))
			_add(p, "neck", Vector3(-0.08 * _beat(u, 1.4, 1.9, 2.5, 3.0), 0.0, 0.0))
			p.look = (p.look as Vector2).lerp(Vector2(0.05, -0.55), e)
		"yawn":
			# 等困了，打个哈欠，拿手背捂着
			var big := _beat(u, 0.6, 1.2, 2.4, 3.0)
			_to(p, 1.0, _beat(u, 0.4, 1.0, 2.7, 3.3), pursuit._lips() + Vector3(0.010, -0.004, 0.030) * H, Vector3(-0.85, 0.45, 0.0), Vector3(-0.10, 0.10, 1.0), Vector3(0.9, -0.9, 0.2), "palm", "soft")
			f._bend(p, -0.12 * big, 0, 0, 0.8)
			p.open = 0.80 * big
			p.blink = 0.95 * _beat(u, 0.8, 1.2, 2.5, 3.1)
			p.brow_up = 0.5 * big
			p.tear = 0.3 * _beat(u, 2.0, 2.4, 3.4, 3.9)
		_:
			_kitchen_trick(p, what, u, e, false, pot + Vector3(0, 0.02, -0.02) * H, c)


# ======================================================================
# 养花：浇水、松土、剪枝、退半步端详。养花这件事三样都做，剪枝、换盆各有偏重
# ======================================================================

## 每样做法：浇水、松土、剪枝、端详各占几成
const TEND := {"garden": [0.36, 0.26, 0.24, 0.14], "prune": [0.14, 0.10, 0.60, 0.16], "repot": [0.24, 0.60, 0.02, 0.14]}
const DAY := 50.0
const SIDLE := 0.80         ## 花盆在旁边多远，人就跟过去几成

func _tend(p: Dictionary, what_: String, t: float, dir: int) -> void:
	var H: float = f.height
	var fd := float(dir)
	var now: Dictionary = pursuit._now(what_, t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	var T := DAY * lerpf(1.1, 0.92, f.skill)
	var w: float = pursuit.study._worked(what_, t, e > 0.02) + (0.0 if dir > 0 else T * 0.5)      # 步子迈到半道上的先迈完再演花样
	var s := fmod(w, T)
	var share: Array = TEND[what_]
	var a := float(share[0]) * T
	var b := a + float(share[1]) * T
	var d := b + float(share[2]) * T
	p.yaw = f._facing(fd * deg_to_rad(20.0))
	var rack := Vector3(0.0, 0.0, 0.262 * H)
	var water := (1.0 - smoothstep(a - 0.6, a, s)) + smoothstep(T - 0.5, T, s)
	var dig := _beat(s, a - 0.1, a + 0.5, b - 0.6, b)
	var trim := _beat(s, b - 0.1, b + 0.5, d - 0.6, d) if float(share[2]) > 0.05 else 0.0
	var see := _beat(s, d - 0.1, d + 0.7, T - 1.1, T - 0.4)
	# 这会儿伺候哪一盆：浇水从头到尾，松土再从尾到头走回来，人跟着一步一步挪
	var span := [0.0, a, b]
	var len_ := [a, b - a, d - b]
	var m := 0 if s < a else (1 if s < b or float(len_[2]) < 2.0 else 2)      # 不剪枝的那种，松完土人就停在最后一盆
	var v := clampf((s - float(span[m])) / float(len_[m]), 0.0, 0.9999) * 3.0 if s < d else 2.99
	var i := int(v)
	var pf := v - i
	var way_ := func(m_: int, k: int) -> int: return 2 - k if m_ == 1 else k
	var falls := []
	for q: int in 3:
		if float(len_[q]) < 2.0:
			continue
		for k in 3:
			var from: int = way_.call(q, k - 1) if k > 0 else -1
			var to: int = way_.call(q, k)
			if from < 0 and q > 0 and to == int(way_.call(q - 1, 2)):
				continue
			var x_: float = Ware.POTS[to] * SIDLE
			var lead := 1.0 if (from < to if from >= 0 else q == 1) else -1.0
			var when := fposmod(float(span[q]) + float(len_[q]) / 3.0 * k - (0.75 if from >= 0 or q == 0 else 0.0), T)
			falls += [[when, lead, x_, 0.0], [fposmod(when + 0.36, T), -lead, x_, 0.0]]
	falls += [[d + 0.10, -1.0, 0.0, -0.045], [d + 0.46, 1.0, 0.0, -0.045]]
	falls.sort_custom(func(q: Array, r: Array) -> bool: return float(q[0]) < float(r[0]))
	var face := Basis(Vector3.UP, float(p.yaw))
	for q: Array in falls:
		var g := face * Vector3(q[2], 0.0, q[3])
		q[2] = g.x
		q[3] = g.z
		q.append(float(p.yaw))
	pursuit.study._tread(p, falls, s, T)
	var each := float(len_[m]) / 3.0                       # 一盆几秒
	var hop := smoothstep(1.0 - 0.7 / each, 1.0, pf) if i < 2 else 0.0      # 手挪到下一盆
	var j_: int = way_.call(m, mini(i + 1, 2))
	i = way_.call(m, i)
	var x := lerpf(Ware.POTS[i], Ware.POTS[j_], hop)
	if s > T - 1.1:           # 端详完了走回头一盆，手也得先挪过去：还惦着最后一盆就够不着了
		i = 0
		x = Ware.POTS[0]
	elif see > 0.99:          # 人站在当中端详，这会儿的小动作冲着当中那盆做
		i = 1
		x = Ware.POTS[1]
	var at := rack + Vector3(x, Ware.RACK + Ware.RIM, 0.0) * H
	var busy := 1.0 - smoothstep(0.0, 0.5, hop) - (1.0 - smoothstep(0.0, 0.6 / each, pf))
	busy = clampf(busy, 0.0, 1.0)
	var lean := [Vector2(0.03 * sin(t * 1.1), 0), Vector2(0.03 * sin(t * 1.3 + 1.0), 0), Vector2(0.03 * sin(t * 1.2 + 2.0), 0)]
	var run := {"at": rack, "lean": lean}
	p.own_rack = run
	# 左手闲着就扶着盆沿
	f._hand(p, 1.0, at + Vector3(0.060, 0.004, -0.024) * H, Vector3(-0.45, -0.30, 0.80), Vector3(-0.50, -0.85, 0.0), Vector3(1.0, -0.2, -0.5), "palm", "drape")
	var look := Vector2(2.4 * x, -0.66)
	# ---- 浇水：壶嘴凑到土面上，手腕一沉，绕着花根走一圈
	var stream := 0.0
	if water > 0.004:
		var yaw := 0.95
		var pour := busy * (1.0 - e) * water
		var tilt := lerpf(-0.10, 0.52, pour)
		var turn := Basis.from_euler(Vector3(tilt, yaw, 0))
		var ring := t * 1.3
		var nose := at + Vector3(-0.020 + 0.014 * cos(ring), 0.100 + 0.040 * (1.0 - pour), -0.018 + 0.012 * sin(ring)) * H
		var hold := nose - turn * (Ware.ROSE * H)
		var way := turn * Vector3(0, -0.30, 0.95)
		f._hand(p, -1.0, hold, way, turn * Vector3(0.95, -0.15, 0.0), Vector3(-1.0, 0.05, -0.55), "grip", "hold", 1.0)
		if water > 0.5:
			p.prop = "can"
			p.prop_at = hold
			p.prop_rot = Vector3(tilt, yaw, 0)
			stream = smoothstep(0.75, 1.0, pour)
			p.pour = [stream, at.y - 0.006 * H]
		lean[i] = (lean[i] as Vector2) + Vector2(0.05 * sin(t * 7.0), 0.05) * stream
	else:
		f._hand(p, -1.0, f._on_chest(Vector3(-0.110, -0.120, 0.160) * H), Vector3(0.30, 0.10, 0.88), Vector3(0.80, -0.40, 0.0), Vector3(-1.0, -0.6, -0.3), "grip", "hold")
	# ---- 松土：小铲子一下一下扎进去撬一撬，左手扶着盆
	if dig > 0.004:
		var hz := lerpf(1.0, 1.5, f.skill)
		var k := fposmod(s * hz, 1.0)
		var stab := _beat(k, 0.10, 0.34, 0.60, 0.92) * busy * (1.0 - e)
		var pry := _beat(k, 0.36, 0.52, 0.60, 0.84) * busy * (1.0 - e)
		var ang := floorf(s * hz) * 1.9
		var spot := at + Vector3(-0.022 + 0.010 * cos(ang), 0.030 - 0.048 * stab, -0.026 + 0.008 * sin(ang)) * H
		var lever := Vector3(-0.062 - 0.030 * pry, 0.104, -0.050 - 0.016 * pry)
		_to(p, -1.0, dig, spot + lever * H, Vector3(0.45, -0.60, 0.62), Vector3(0.72, -0.35, -0.30), Vector3(-1.0, -0.4, -0.3), "grip", "hold")
		if dig > 0.5:
			p.tool = "trowel"
			p.stick_at = p.ik_at_r
			p.stick_tip = (p.ik_at_r as Vector3) - lever * H
		_to(p, 1.0, dig, at + Vector3(0.058, -0.030, -0.020) * H, Vector3(-0.35, -0.45, 0.80), Vector3(-0.95, 0.0, -0.20), Vector3(1.0, -0.3, -0.4), "palm", "cup")
		lean[i] = (lean[i] as Vector2) + Vector2(0.05 * pry, 0.0)
	# ---- 剪枝：左手把枝子轻轻拢过来，右手剪子对准了，咔嚓，叶子掉下来
	if trim > 0.004:
		var one := each / maxf(1.0, roundf(each / 2.4))
		var k := fposmod(s - b, one) / one
		var j := int((s - b) / one)
		var shut := _beat(k, 0.44, 0.52, 0.56, 0.68)
		var side := 1.0 if j % 2 == 0 else -1.0
		var stem := at + Vector3(0.018 * side, 0.070 + 0.022 * float(j % 3), -0.030) * H
		var near := _beat(k, 0.10, 0.34, 0.60, 0.86) * busy * (1.0 - e)
		var blade := stem + Vector3(-0.024, 0.026, -0.030) * H * (1.0 - near)
		var lever := Vector3(-0.050, 0.030, -0.046)
		_to(p, -1.0, trim, blade + lever * H, Vector3(0.55, -0.10, 0.80), Vector3(0.65, -0.55, -0.35), Vector3(-1.0, -0.5, -0.3), "pinch", "pinch")
		if trim > 0.5:
			p.tool = "snips"
			p.stick_at = p.ik_at_r
			p.stick_tip = (p.ik_at_r as Vector3) - lever * H
			p.snip = (1.0 - shut) * near + 0.25 * (1.0 - near)
		_to(p, 1.0, trim, stem + Vector3(0.028, 0.010, 0.0) * H, Vector3(-0.72, 0.10, 0.60), Vector3(-0.35, -0.55, -0.65), Vector3(1.0, -0.4, -0.3), "pinch", "pinch")
		lean[i] = (lean[i] as Vector2) + Vector2(-0.10 * side * near + 0.12 * _beat(k, 0.50, 0.53, 0.55, 0.75), 0.0)
		var drop := (k - 0.50) * one
		if drop > 0.0 and drop < 0.85 and busy > 0.5:
			var far := minf(0.5 * 1.9 * drop * drop, stem.y / H - 0.006 - 0.0)
			run.fall = Transform3D(Basis.from_euler(Vector3(drop * 4.0, drop * 2.5, 0.6 * sin(drop * 9.0))), stem + Vector3(-0.030 + 0.020 * sin(drop * 7.0), -far, -0.040) * H)
	# ---- 端详：退半步，歪着头左右看，伸手碰碰花
	if see > 0.004:
		var touch := _beat(s, d + 1.6, d + 2.4, T - 2.4, T - 1.6)
		var bloom := rack + Vector3(0.010, Ware.RACK + Ware.RIM + 0.095, -0.030) * H
		_to(p, -1.0, see, f._on_hips(Vector3(-0.150, 0.030, 0.030) * H), Vector3(0.10, -0.80, 0.50), Vector3(0.90, -0.10, 0.0), Vector3(-1.0, 0.0, -0.6), "palm", "soft")
		_to(p, 1.0, see * (1.0 - touch), f._on_hips(Vector3(float(f._spec.hip_half) * 1.45, 0.050 * H, -0.020 * H)), Vector3(-0.55, -0.45, 0.65), Vector3(-0.90, -0.20, -0.15), Vector3(1.0, 0.0, -0.5), "palm", "drape")
		_to(p, 1.0, touch, bloom + Vector3(0.030, 0.0, 0.0) * H, Vector3(-0.70, 0.20, 0.65), Vector3(-0.30, -0.40, -0.80), Vector3(1.0, -0.5, -0.2), "tips", "soft")
		lean[1] = (lean[1] as Vector2) + Vector2(0.06 * sin(t * 3.0) * touch, 0.0)
		look = look.lerp(Vector2(0.45 * sin((s - d) * 0.9), -0.45), see)
		_add(p, "neck", Vector3(-0.06 * see, 0.0, 0.15 * see * sin((s - d) * 0.75)))
	var works := 1.0 - see
	f._bend(p, 0.20 * works + 0.05 * trim, -0.35 * x * works, 0.0, 0.4)
	f._dip(p, 0.030 * H * works)
	_add(p, "neck", Vector3(0.12 * works, 1.0 * x * works, 0.04 * sin(t * 0.7)))
	p.look = look
	p.smile = 0.24 + 0.10 * water + 0.36 * see
	p.happy = 0.55 * see
	p.press = 0.25 * trim * busy
	p.squint = 0.22 * trim
	p.brow_knit = 0.12 * trim
	p.brow_up = 0.30 * see
	if stream > 0.0:
		p.round = 0.35 * _beat(fmod(t, 7.0), 2.0, 2.4, 5.0, 5.5)      # 浇着水吹口哨
	match what:
		"smell":
			# 凑过去闻一闻，闭着眼
			var near := _beat(u, 0.3, 1.0, 2.7, 3.4)
			f._bend(p, 0.22 * near, 0.0, 0.0, -0.3)
			f._dip(p, 0.030 * H * near)
			p.blink = 0.95 * _beat(u, 1.0, 1.4, 2.6, 3.0)
			p.brow_up = 0.45 * near
			p.smile = lerpf(float(p.smile), 0.80, _beat(u, 1.3, 1.9, 3.3, 3.8))
			p.flush = 0.25 * near
			_add(p, "neck", Vector3(-0.10 * _beat(u, 1.3, 1.8, 2.4, 2.9), 0, 0))
		"bug":
			# 叶子底下有虫：往后一缩，定睛一看，拿指头弹开
			var back := _beat(u, 0.3, 0.5, 1.1, 1.7)
			var flick := _beat(u, 1.8, 2.3, 2.9, 3.4)
			f._bend(p, -0.24 * back, 0.0, 0.0, 0.3)
			_to(p, 1.0, back, f._on_chest(Vector3(0.120, 0.010, 0.170) * H), Vector3(-0.25, 0.75, 0.55), Vector3(-0.25, -0.35, 0.90), Vector3(1.0, -0.9, 0.0), "palm", "open")
			_to(p, 1.0, flick, at + Vector3(0.050, 0.075, -0.040) * H, Vector3(-0.75, 0.05, 0.60), Vector3(-0.30, -0.70, -0.55), Vector3(1.0, -0.4, -0.3), "tips", "point" if u > 2.5 else "pinch")
			lean[i] = (lean[i] as Vector2) + Vector2(0.16 * _beat(u, 2.48, 2.54, 2.6, 3.0) * sin(u * 30.0), 0.0)
			p.wide = 0.9 * back
			p.open = 0.35 * back
			p.brow_up = 0.85 * back
			p.brow_knit = 0.40 * flick
			p.squint = 0.4 * flick
			p.smile = lerpf(float(p.smile), -0.2 + 0.7 * smoothstep(2.6, 3.1, u), e)
		"droop":
			# 有一枝蔫了：拿手托起来，心疼，叹口气
			var lift := _beat(u, 0.4, 1.0, 3.2, 3.9)
			_to(p, 1.0, lift, at + Vector3(0.045, 0.052 + 0.014 * _beat(u, 1.2, 1.8, 2.8, 3.4), -0.030) * H, Vector3(-0.80, 0.05, 0.55), Vector3(-0.10, 1.0, 0.05), Vector3(1.0, -0.7, -0.2), "palm", "cup")
			lean[i] = (lean[i] as Vector2) + Vector2(-0.12 * lift, 0.06 * lift)
			_add(p, "neck", Vector3(0.04 * lift, 0.0, 0.16 * lift))
			p.brow_up = 0.65 * lift
			p.brow_knit = 0.45 * lift
			p.smile = lerpf(float(p.smile), -0.38, e)
			p.open = 0.14 * _beat(u, 2.0, 2.3, 2.9, 3.3)
			p.blink = 0.8 * _beat(u, 2.0, 2.3, 2.8, 3.1)
		"chat":
			# 跟花说话：点着它嘱咐两句，自己乐了
			var say := _beat(u, 0.4, 0.8, 3.0, 3.4)
			var dab := absf(sin(u * 3.6)) * say
			_to(p, 1.0, say, at + Vector3(0.075, 0.110 + 0.020 * dab, -0.060) * H, Vector3(-0.55, 0.25 - 0.35 * dab, 0.70), Vector3(-0.60, -0.70, 0.0), Vector3(1.0, -0.6, -0.2), "tips", "point")
			p.open = say * (0.08 + 0.30 * absf(sin(u * 9.1)))
			p.round = 0.4 * say * maxf(0.0, sin(u * 5.3))
			p.brow_up = 0.45 * say
			_add(p, "neck", Vector3(0.05 * dab, 0.0, 0.14 * say))
			p.smile = lerpf(float(p.smile), 0.75, e)
			p.happy = 0.7 * _beat(u, 2.9, 3.3, 3.9, 4.3)
		"smear":
			# 抬手一抹脸，抹上一道泥
			var swipe := smoothstep(0.7, 1.6, u)
			_to(p, 1.0, _beat(u, 0.2, 0.7, 1.7, 2.4), f._on_head(Vector3(lerpf(0.20, 0.85, swipe), lerpf(0.10, -0.30, swipe), 1.10)), Vector3(-0.75, 0.55, 0.0), Vector3(-0.05, 0.10, 1.0), Vector3(0.9, -0.7, 0.4), "wrist", "relax")
			p.squint = 0.4 * _beat(u, 0.6, 0.8, 1.6, 1.9)
			p.brow_up = 0.3 * e
			_add(p, "neck", Vector3(-0.10 * e, 0.0, 0.0))
