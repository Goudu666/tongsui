extends RefCounted
## 书法（docs/MOTION.md「一直做一件事」）：站在书案前拿毛笔写（蘸墨、舔笔、一笔一笔写、挪纸、写完端详），
## 公园里拿长杆笔蘸水写在地上（写一个退一步，写完拄着杆看，看着看着就干了）。
## 纸上、地上的字真是一笔一笔出来的：笔尖在哪、墨走到哪归 brushes3d.gd 的 tip。
const Brushes := preload("res://scripts/world3d/brushes3d.gd")
const ALL := ["ink", "water"]
const WIDE := ["ink", "water"]    ## 自己带着书案、占着一块地的：两个人隔开
const OWN := ["ink", "water"]
const WORDS := [["平", "安"], ["春", "山"], ["永", "安"], ["天", "上"], ["大", "山"], ["月", "中"]]
const LINES := [["天", "上", "月"], ["永", "平", "安"], ["春", "山", "中"]]

var f: Node3D
var pursuit: RefCounted
var last := {}               ## 单测看：笔尖离纸、离该写的地方多远
var _hands := false          ## 上一帧手正挪着纸：不停表


func _init(figure: Node3D, owner: RefCounted) -> void:
	f = figure
	pursuit = owner


func play(p: Dictionary, what: String, t: float, dir: int) -> void:
	last = {}
	call("_" + what, p, t, dir)


static func _beat(u: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, u) * (1.0 - smoothstep(c, d, u))


static func _chance(k: int, salt: float) -> float:
	return fposmod(sin(float(k) * 12.9898 + salt * 78.233) * 43758.5453, 1.0)


func _add(p: Dictionary, k: String, v: Vector3) -> void:
	f._add(p, k, v)


func _to(p: Dictionary, sg: float, e: float, at: Vector3, fingers: Vector3, palm: Vector3, pole: Vector3, point := "palm", grip := "relax") -> void:
	pursuit._to(p, sg, e, at, fingers, palm, pole, point, grip)


# ======================================================================
# 书案前头站着写。笔杆竖直，手腕悬着；左手按着纸。生手写得慢、滴墨，熟手屏住气一笔到底
# ======================================================================

const AT := 0.255            ## 案子正中离人多远
const NIB := 0.056           ## 捏笔的地方离笔尖多远
const DIP := 3.0             ## 蘸墨、舔笔
const PULL := 1.3            ## 写完一个，把纸往上推一格
const ADMIRE := 6.4          ## 写完两个：直起腰看，挪开，换一张

func _ink(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var fd := float(dir)
	var now: Dictionary = pursuit._now("ink", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	var slow := lerpf(1.35, 0.95, f.skill)
	# 这一张是哪两个字、到哪一步了。字有长有短，一张一张往后数
	var w: float = pursuit.chores._worked("ink", t, e > 0.02 and not _hands) + (0.0 if dir > 0 else 17.0)
	var n := 0
	var long := 0.0
	var spans := []
	while true:
		var word: Array = WORDS[n % WORDS.size()]
		spans = [Brushes.glyph(word[0]).T * slow, Brushes.glyph(word[1]).T * slow]
		long = DIP * 2.0 + PULL + spans[0] + spans[1] + ADMIRE
		if w < long or n > 4000:
			break
		w -= long
		n += 1
	var word: Array = WORDS[n % WORDS.size()]
	var t1 := DIP
	var t2 := t1 + float(spans[0]) + PULL + DIP
	var t3 := t2 + float(spans[1])
	var k := 0 if w < t1 + float(spans[0]) + PULL * 0.5 else 1
	var tip := Brushes.tip(word[k], (w - (t1 if k == 0 else t2)) / slow)
	var writing := _beat(w, t1 - 0.45, t1 - 0.02, t1 + float(spans[0]), t1 + float(spans[0]) + 0.5) + _beat(w, t2 - 0.45, t2 - 0.02, t3, t3 + 0.5)
	var push := smoothstep(t1 + float(spans[0]) + 0.35, t1 + float(spans[0]) + PULL, w)
	var gone := smoothstep(t3 + 4.3, t3 + 5.2, w)
	var fresh := 1.0 - smoothstep(0.0, 0.7, w)
	_hands = push > 0.0 and push < 1.0 or w > t3 + 3.8 or w < 0.8
	p.yaw = f._facing(fd * deg_to_rad(20.0))
	var Z := AT * H
	var top := Brushes.DESK.y * H
	# 纸：正写着的字老在手底下；写完的往左边抽走，新的从前头铺过来
	var slide := Vector3(0.34 * gone * H, 0.030 * H * sin(PI * gone), (lerpf(-Brushes._row(0), -Brushes._row(1), push) - 0.012 + 0.12 * fresh) * H)
	var sheet := slide + Vector3(0, top + 0.0032 * H, Z)
	# ---- 右手
	var spot: Vector3 = sheet + Vector3(0, 0, Brushes._row(k) * H) + Brushes.flat(tip.at, Brushes.CELL * H)
	var nib: Vector3 = spot + Vector3(0, 0.022 * H * float(tip.up), 0)
	var stone := Vector3(Brushes.STONE.x * H, top + 0.013 * H, Z + Brushes.STONE.z * H)
	var dip := w if w < t1 else w - (t2 - DIP)
	var dab := stone + Vector3(0.010 * sin(dip * 5.0), 0.030 * (1.0 - _beat(dip, 0.55, 0.85, 1.25, 1.5)) + 0.004, 0.012 * cos(dip * 5.0) * _beat(dip, 1.2, 1.5, 2.2, 2.5)) * H
	var hover := Vector3(-0.070 * H, top + 0.070 * H, Z - 0.020 * H)
	nib = hover.lerp(dab, _beat(dip, 0.10, 0.55, 2.2, 2.75) if dip >= 0.0 and dip < DIP else 0.0).lerp(nib, writing)
	var tilt := Vector3(0.10, -1.0, 0.06).normalized()
	tilt = tilt.lerp(Vector3(0.30, -0.95, 0.10).normalized(), 1.0 - writing).normalized()
	var hand := nib - tilt * NIB * H
	f._hand(p, -1.0, hand, Vector3(0.62, -0.22, 0.72), Vector3(0.60, -0.62, -0.42), Vector3(-1.0, -0.42, -0.42), "pinch", "pinch")
	p.tool = "hair_pen"
	p.stick_at = p.ik_at_r
	p.stick_tip = (p.ik_at_r as Vector3) + tilt * 0.1 * H
	last.nib = nib
	last.on = writing > 0.99 and float(tip.up) < 0.02
	last.spot = spot
	# ---- 左手：按着纸角；挪纸、抽纸的时候捏着它走
	var corner := sheet + Vector3(Brushes.PAPER.x * 0.5 - 0.006, 0.006, -0.052) * H
	corner.x = minf(corner.x, 0.215 * H)
	var fresh_at := Vector3(Brushes.PAPER.x * 0.5 - 0.006, 0.0, -0.052) * H + Vector3(0, top + 0.009 * H, Z - Brushes._row(0) * H)
	f._hand(p, 1.0, corner if w > 0.7 else fresh_at + Vector3(0, 0, 0.12 * fresh * H), Vector3(-0.45, -0.22, 0.86), Vector3(0.0, -0.98, -0.15), Vector3(1.0, -0.5, -0.4), "palm", "flat")
	p.own_job = {"kind": "own_desk_ink", "at": Z, "sheet": n % 2, "slide": slide, "word": word, "count": [tip.n if k == 0 else 999, tip.n if k == 1 and w > t2 - 0.02 else 0]}
	# ---- 身子：两脚分开，微微往前探；写完直起腰，歪着头看
	var see := _beat(w, t3 + 0.5, t3 + 1.3, t3 + 3.6, t3 + 4.3)
	var leggy := clampf((float(f._hip_y) / H - 0.51) / 0.05, 0.0, 1.0)
	f._stand(p, 0.35 * sin(t * 0.31), -fd, 1.20)
	f._dip(p, (0.012 + 0.026 * leggy) * H * (1.0 - see))
	f._bend(p, 0.23 + 0.05 * leggy - 0.24 * see + 0.02 * writing * float(tip.at.y), 0.05 * (0.5 - float(tip.at.x)) * writing, 0.0, 0.35)
	_add(p, "neck", Vector3(0.10 * (1.0 - see), 0.0, 0.14 * see * sin(t * 0.9)))
	p.look = Vector2(-0.10, -0.72).lerp(Vector2(-0.35, -0.60), float(dip >= 0.0 and dip < DIP) * (1.0 - writing)).lerp(Vector2(0.0, -0.45), see)
	var proud: bool = _chance(n, 0.7) < lerpf(0.25, 0.9, f.skill)
	p.press = 0.35 * writing
	p.brow_knit = 0.22 * writing + 0.35 * see * float(not proud)
	p.smile = 0.08 + see * (0.60 if proud else -0.20)
	p.happy = 0.45 * see * float(proud)
	p.squint = 0.18 * writing + 0.25 * see
	match what:
		"blot":
			# 滴了一滴墨：手一顿，咧一下嘴，左手指头去蘸
			var gasp := _beat(u, 0.2, 0.45, 1.6, 2.2)
			_to(p, -1.0, e, nib - tilt * NIB * H + Vector3(-0.020, 0.050, -0.020) * H, Vector3(0.62, -0.10, 0.76), Vector3(0.60, -0.62, -0.42), Vector3(-1.0, -0.42, -0.42), "pinch", "pinch")
			_to(p, 1.0, _beat(u, 1.2, 1.7, 2.9, 3.4), sheet + Vector3(0.010 + 0.006 * sin(u * 9.0), 0.006, Brushes._row(k) - 0.020) * H, Vector3(-0.50, -0.45, 0.74), Vector3(-0.2, -0.95, -0.1), Vector3(1.0, -0.5, -0.3), "tips", "point")
			_add(p, "neck", Vector3(0.08, 0.16 * _beat(u, 2.6, 2.9, 3.4, 3.8) * sin(u * 8.0), 0.0) * e)
			p.wide = 0.65 * gasp
			p.open = 0.30 * gasp
			p.brow_up = 0.6 * gasp
			p.brow_knit = 0.6 * _beat(u, 1.6, 2.0, 3.4, 3.9)
			p.smile = lerpf(float(p.smile), -0.30, e)
		"sleeve":
			# 左手把右边的袖口往上捋一捋
			var tug := smoothstep(1.0, 1.9, u)
			var cuff: Vector3 = (f._rel(f.j.el_r) as Transform3D).origin.lerp((f._rel(f.j.hand_r) as Transform3D).origin, lerpf(0.86, 0.52, tug))
			_to(p, -1.0, e, f._on_chest(Vector3(-0.050, -0.085, 0.215) * H), Vector3(0.70, 0.10, 0.70), Vector3(0.55, -0.70, -0.40), Vector3(-1.0, -0.7, -0.2), "pinch", "pinch")
			_to(p, 1.0, _beat(u, 0.4, 0.9, 2.2, 2.8), cuff + Vector3(0.006, 0.014, 0.006) * H, Vector3(-0.85, 0.05, 0.40), Vector3(-0.15, -0.80, -0.55), Vector3(1.0, -0.7, 0.0), "palm", "hold")
			p.look = (p.look as Vector2).lerp(Vector2(-0.12, -0.45), e)
			p.press = 0.35 * e
		"breathe":
			# 熟手：笔提着不落，闭眼吸一口气，慢慢吐出来
			var air := _beat(u, 0.5, 1.6, 2.2, 3.6)
			_to(p, -1.0, e, nib - tilt * NIB * H + Vector3(-0.010, 0.034 + 0.016 * air, -0.024) * H, Vector3(0.62, -0.18, 0.74), Vector3(0.60, -0.62, -0.42), Vector3(-1.0, -0.42, -0.42), "pinch", "pinch")
			f._bend(p, -0.10 * air, 0.0, 0.0, 0.4)
			p.blink = 0.95 * _beat(u, 0.5, 0.9, 3.0, 3.5)
			p.round = 0.30 * _beat(u, 2.2, 2.6, 3.4, 3.9)
			p.smile = lerpf(float(p.smile), 0.22, e)
			p.press = 0.0
		"back":
			pursuit.trades._ease_back(p, u)
			p.stick_at = p.ik_at_r
			p.stick_tip = (p.ik_at_r as Vector3) + tilt.lerp(Vector3(-0.35, -0.85, -0.35), _beat(u, 0.3, 1.0, 3.0, 3.8)).normalized() * 0.1 * H
	if what in ["blot", "sleeve", "breathe"]:
		p.stick_at = p.ik_at_r
		p.stick_tip = (p.ik_at_r as Vector3) + tilt * 0.1 * H
	last.free = e > 0.02
	pursuit._stoop(p, t)


# ======================================================================
# 蘸水写在地上：一只手拄着长杆笔，一只手背在身后；写完一个往后退一步，三个写完拄着杆看，前头的已经干了
# ======================================================================

const FRONT := 0.330         ## 字的正中在人前头多远
const BACK := 0.235          ## 写完一个退多远
const SOAK := 3.4            ## 蘸水
const STEP := 1.5            ## 退一步
const GAZE := 7.0            ## 写完了看一阵
const RETURN := 4.0          ## 走回头一个字那儿

func _water(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var fd := float(dir)
	var now: Dictionary = pursuit._now("water", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	var slow := lerpf(1.45, 1.05, f.skill)
	var w: float = pursuit.chores._worked("water", t, e > 0.02 and not pursuit.study._stepping) + (0.0 if dir > 0 else 21.0)
	var n := 0
	var line: Array = []
	var start := []
	var long := 0.0
	while true:
		line = LINES[n % LINES.size()]
		start = []
		long = SOAK
		for ch: String in line:
			start.append(long)
			long += float(Brushes.glyph(ch).T) * slow + STEP
		start.append(long)
		long += GAZE + RETURN
		if w < long or n > 4000:
			break
		w -= long
		n += 1
	# ---- 脚：写完一个，右脚左脚各退一步；看完了走回去
	var face := fd * deg_to_rad(58.0)
	var falls := []
	var row := func(at: float, sg: float, back: float) -> void:
		var c := Basis(Vector3.UP, face) * Vector3(0, 0, -back)
		falls.append([at, sg, c.x, c.z, face])
	for k in 3:
		row.call(float(start[k + 1]) - STEP + 0.15, -1.0, BACK * (k + 1.0 if k < 2 else 2.35))
		row.call(float(start[k + 1]) - STEP + 0.75, 1.0, BACK * (k + 1.0 if k < 2 else 2.35))
	for k in 4:
		row.call(long - RETURN + 0.3 + k * 0.72, -1.0 if k % 2 == 0 else 1.0, BACK * maxf(2.35 - (k + 1) * 0.80, 0.0))
	pursuit.study._tread(p, falls, w, long, 0.56)
	var world := func(v: Vector3) -> Vector3: return pursuit.study._fixed(Basis(Vector3.UP, face) * v)
	# ---- 笔
	var k := 0
	for i in 3:
		if w > float(start[i + 1]) - STEP * 0.55:
			k = mini(i + 1, 2)
	var tip := Brushes.tip(line[k], (w - float(start[k])) / slow)
	var writing := 0.0
	for i in 3:
		var stop := float(start[i + 1]) - STEP
		writing += _beat(w, float(start[i]) - 0.5, float(start[i]) - 0.02, stop, stop + 0.4)
	var place := Vector3(0, 0, FRONT - BACK * k) * H
	var spot: Vector3 = place + Brushes.flat(tip.at, Brushes.BIG * H)
	var body := Vector3(0, 0, -_back(falls, w, face)) * H
	var pail := Brushes.PAIL * H
	var soak := _beat(w, 0.3, 1.0, 2.4, 3.1)
	var nib: Vector3 = body + Vector3(-0.060, 0.050, 0.300) * H                      # 走着、看着的时候杆提着
	nib = nib.lerp(pail + Vector3(0.012 * sin(w * 4.0), 0.070 + 0.090 * (1.0 - _beat(w, 0.8, 1.2, 2.2, 2.6)), 0.010 * cos(w * 4.0)) * H, soak)
	nib = nib.lerp(spot + Vector3(0, 0.040 * float(tip.up) + 0.002, 0) * H, writing)
	var gaze := _beat(w, float(start[3]) + 0.3, float(start[3]) + 1.2, long - RETURN - 0.7, long - RETURN)
	nib = nib.lerp(body + Vector3(-0.150, 0.004, 0.120) * H, gaze)
	# 手跟着笔尖走一半：胳膊带着杆，手腕不甩。手到笔尖的长短是死的
	var rest: Vector3 = body + Vector3(-0.115, 0.545, 0.135) * H + Vector3(nib.x - body.x, 0, nib.z - body.z - 0.30 * H) * 0.42
	rest = rest.lerp(body + Vector3(-0.150, 0.560, 0.130) * H, gaze).lerp(body + Vector3(-0.235, 0.575, 0.110) * H, soak)
	var hold := nib + (rest - nib).normalized() * Brushes.POLE * H
	var hand: Vector3 = world.call(hold)
	var down: Vector3 = (world.call(nib) as Vector3) - hand
	f._hand(p, -1.0, hand, Vector3(0.55, -0.10, 0.80), Vector3(0.80, -0.20, -0.45).lerp(Vector3(0.45, -0.85, -0.20), soak), Vector3(-0.75, -0.5, -0.9), "grip", "hold")
	p.tool = "mop_pen"
	p.stick_at = p.ik_at_r
	p.stick_tip = (p.ik_at_r as Vector3) + down.normalized() * 0.1 * H
	last.nib = world.call(nib)
	last.spot = world.call(spot)
	last.on = writing > 0.99 and float(tip.up) < 0.02 and e < 0.02
	last.free = e > 0.02
	# ---- 左手背在身后
	f._hand(p, 1.0, f._on_hips(Vector3(0.012, 0.085, -float(f._spec.hip_half) - 0.030) * Vector3(H, H, 1.0)), Vector3(-0.88, -0.10, -0.10), Vector3(0, 0.10, -1.0), Vector3(1.0, -0.2, -0.8), "palm", "relax")
	# ---- 地上的水迹：写完二十来秒慢慢干，先写的先干
	var wet := []
	var count := []
	var at := []
	for i in 3:
		var done := float(start[i + 1]) - STEP
		wet.append(1.0 - smoothstep(9.0, 24.0, w - done) if w < long - 1.0 else 0.0)
		count.append(tip.n if i == k else (999 if i < k else 0))
		at.append(Basis(Vector3.UP, face) * (Vector3(0, 0, FRONT - BACK * i) * H + Vector3(0, 0.004 * H, 0)))
	var turn := Basis(Vector3.UP, face)
	for i in 3:
		at[i] = turn.inverse() * (at[i] as Vector3)
	p.own_job = {"kind": "own_ground", "xf": (f.j.root as Node3D).transform.affine_inverse() * Transform3D(turn, Vector3.ZERO), "at": at, "wet": wet, "count": count, "word": line, "pail": pail}
	# ---- 身子
	f._bend(p, 0.10 + 0.10 * writing * float(tip.at.y) - 0.10 * gaze + 0.14 * soak, 0.10 * writing * (0.5 - float(tip.at.x)) - 0.22 * soak, -0.04 * soak, 0.3)
	_add(p, "neck", Vector3(0.14 * (1.0 - gaze) + 0.06, 0.0, 0.10 * gaze * sin(t * 0.8)))
	p.look = Vector2(-0.05, -0.62).lerp(Vector2(-0.45, -0.60), soak).lerp(Vector2(0.10 * sin(t * 0.7), -0.40), gaze)
	p.press = 0.22 * writing
	p.brow_knit = 0.15 * writing
	p.smile = 0.12 + 0.50 * gaze
	p.happy = 0.35 * gaze
	match what:
		"nod":
			# 冲看热闹的点点头，说两句
			var on := _beat(u, 0.3, 0.8, 3.4, 4.0)
			_add(p, "neck", Vector3(-0.18 + 0.10 * absf(sin(u * 4.0)), -fd * 0.55, 0.0) * on)
			p.look = (p.look as Vector2).lerp(Vector2(-fd * 0.35, 0.05), on)
			p.smile = lerpf(float(p.smile), 0.70, on)
			p.open = 0.25 * absf(sin(u * 8.5)) * _beat(u, 0.8, 1.1, 2.8, 3.3)
			p.brow_up = 0.45 * on
		"shake":
			# 写歪了：摇摇头，咂一下嘴，自己先乐了
			_add(p, "neck", Vector3(0.04, 0.24 * sin(u * 7.0) * _beat(u, 0.3, 0.6, 1.7, 2.2), 0.10 * e))
			p.brow_knit = 0.6 * _beat(u, 0.2, 0.5, 1.8, 2.3)
			p.press = 0.6 * _beat(u, 0.4, 0.6, 1.2, 1.5)
			p.smile = lerpf(float(p.smile), 0.65, _beat(u, 2.0, 2.5, 3.6, 4.0))
			p.happy = 0.5 * _beat(u, 2.0, 2.5, 3.6, 4.0)


## 这会儿退到多远了（身高的几分之几）：两只脚印的当中
func _back(falls: Array, w: float, face: float) -> float:
	var c: Vector3 = Basis(Vector3.UP, float(f._yaw)) * Vector3(float(f._pose.get("x", 0.0)), 0.0, float(f._pose.get("z", 0.0)))
	return -(Basis(Vector3.UP, -face) * c).z / f.height
