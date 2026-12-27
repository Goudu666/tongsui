extends RefCounted
## 两个人站在一块儿、谁都没事的时候：拍手歌、石头剪刀布、咬耳朵、拿肩膀撞一下、理领子、牵手、挽胳膊、拉钩。
## 一出戏两个人照同一个钟演（f.duet_t，stage3d 喂），一动一应：先动手的那个先起，另一个慢半拍才有反应（acting and reacting）。
## 手碰手、手碰衣裳的地方都按对方身上那一点现算（f._on_mate），个子不一样也碰得上。
## 只是看着热闹：不走服务器，不影响数值，谁一迈步就散

## at 哪几个岁数；gap 两人站多近（几分之几个身高，也可以一个岁数一个数：年轻人瘦，得挨得更近才挽得上）；look 站法：face 面对面、side 肩并肩；len 多长；close 默契里的「亲近」到多少才有；w 多常见
const SHOW := {
	"clap": {"at": ["childhood"], "gap": 0.50, "look": "face", "len": 7.6, "w": 1.4},
	"rps": {"at": ["childhood", "teen", "young"], "gap": 0.62, "look": "face", "len": 5.4, "w": 1.0},
	"whisper": {"at": ["childhood", "teen", "young"], "gap": {"childhood": 0.275, "teen": 0.31, "young": 0.205}, "look": "side", "len": 6.4, "w": 1.0, "close": 25},
	"bump": {"at": ["teen", "young"], "gap": 0.33, "look": "side", "len": 5.2, "w": 1.1, "close": 25},
	"collar": {"at": ["young", "middle", "old"], "gap": 0.30, "look": "face", "len": 5.6, "w": 1.0, "close": 45},
	"hands": {"at": ["young", "middle", "old"], "gap": 0.36, "look": "side", "len": 7.5, "w": 0.9, "close": 60},
	"arm": {"at": ["young", "middle", "old"], "gap": {"young": 0.158, "middle": 0.205, "old": 0.215}, "look": "side", "len": 7.5, "w": 1.2, "close": 55},
	"pinky": {"at": [], "gap": {"childhood": 0.40, "old": 0.47, "middle": 0.42, "teen": 0.38, "young": 0.38}, "look": "face", "len": 5.0, "w": 0.0},   # 只在真拉上钩的时候演
	"hug": {"at": [], "gap": {"childhood": 0.19, "teen": 0.165, "young": 0.155, "middle": 0.19, "old": 0.20}, "look": "face", "len": 7.0, "w": 0.0},   # 只在亲口告诉 TA、一把抱住的时候演（duet/tell_ui.gd）
}

var a: RefCounted
var f: Node3D


func _init(actor: RefCounted) -> void:
	a = actor
	f = a.f


## 第 n 回演哪一出：不和上一出重样
static func pick(stage: String, close: float, last: String, roll: float) -> String:
	var pool: Array = []
	var sum := 0.0
	for k: String in SHOW:
		var d: Dictionary = SHOW[k]
		if stage in d.at and k != last and close >= float(d.get("close", 0)):
			sum += float(d.w)
			pool.append([k, sum])
	for q: Array in pool:
		if roll * sum <= q[1]:
			return q[0]
	return ""


static func gap(what: String, stage: String) -> float:
	var g: Variant = SHOW[what].gap
	return float((g as Dictionary).get(stage, (g as Dictionary).values()[0])) if g is Dictionary else float(g)


func play(p: Dictionary, what: String, t: float, _dir: int) -> void:
	# 对方在哪边，就往哪边演：dir = 1 他在右手（镜头里的右边）
	var dir := 1 if (f.mate - f.position).x > 0.0 else -1
	call("_" + what, p, t, dir)


func _base() -> String:
	return "slouch" if f.role == "qing" else "pop"


## 这一回是不是我先动手
func _first() -> bool:
	return (f.duet_n % 2 == 0) == (f.role == "mei")


## 朝着对方站，但不站成正侧面：镜头要看得见脸。阿蘅两鬓的头发长，再少转一点
func _side(p: Dictionary, dir: int, deg: float) -> void:
	p.yaw = dir * deg_to_rad(deg * (0.76 if f.role == "mei" and deg > 30.0 else 1.0))


## 照一张表摆身子，再叠上喘气
func _body(p: Dictionary, rows: Array, t: float, dir: int) -> void:
	a.perform(p, [[0.0, 0.0, _base(), "ease"]] + rows, t, dir)
	a._live_idle(p, 0.0, dir)


## 看着对方：头转过去，眼睛先到。k 几成
func _look(p: Dictionary, dir: int, k: float, down := 0.0) -> void:
	var turn := 0.4 if f.role == "mei" else 1.0          # 她多半靠眼睛看，头少转
	if absf(float(p.yaw)) < 0.4:
		turn = lerpf(turn, 1.0, 0.6)
	f._add(p, "neck", Vector3(0.0, 0.34 * dir * k * turn, 0.0))
	f._add(p, "head", Vector3(down * 0.5, 0.26 * dir * k * turn, 0.0))
	p.look = (p.get("look", Vector2.ZERO) as Vector2).lerp(Vector2(0.55 * dir, -down), k)


func _mid(p: Dictionary, high: float) -> Vector3:
	var to: Vector3 = f._here(p, (f.mate - f.position) * 0.5)
	return Vector3(to.x, high * _tall(), to.z)


## 两个人里矮的那个多高（自己的坐标）：手碰手照矮的来
func _tall() -> float:
	return minf(f.height, f.partner.height)


## 世界里的一个方向 → 我的 root 坐标
func _dir(p: Dictionary, v: Vector3) -> Vector3:
	return Basis(Vector3.UP, -float(p.yaw)) * v


# ======================================================================
# 拍手歌：你拍一，我拍一。自己拍一下，右手对右手；自己拍一下，左手对左手；自己拍一下，两只手一起推出去
# ======================================================================

const BEAT := 0.40

func _clap(p: Dictionary, t: float, dir: int) -> void:
	_side(p, dir, 62.0)
	_body(p, [[0.0, 0.3, "@shift", "ease"]], t, dir)
	var g := t - 0.6
	var end := 6.4
	var i := int(floor(g / BEAT))
	var u := fmod(maxf(g, 0.0), BEAT) / BEAT
	var on := smoothstep(0.1, 0.5, t) * (1.0 - smoothstep(end, end + 0.35, t))
	if on <= 0.0:
		_giggle(p, t - end, dir)
		return
	var hit := smoothstep(0.0, 0.42, u)     # 前四成走到，后六成贴着
	var bounce: float = 0.012 * f.height * sin(PI * clampf((u - 0.42) / 0.58, 0.0, 1.0))
	for sg: float in [1.0, -1.0]:
		var from := _palm(p, i - 1, sg)
		var to := _palm(p, i, sg)
		var at: Vector3 = (from.at as Vector3).lerp(to.at, hit)
		at -= (to.fwd as Vector3) * bounce
		var pn: Vector3 = (from.pn as Vector3).lerp(to.pn, hit).normalized()
		f._hand(p, sg, at, Vector3(0, 1, 0.12), pn, Vector3(sg, -0.8, -0.1), "palm", "flat", on)
	var pop := sin(PI * clampf(u / 0.7, 0.0, 1.0))
	f._dip(p, 0.012 * f.height * (1.0 - pop) * on)
	f._add(p, "chest", Vector3(0.03 * pop, 0, 0))
	f._add(p, "head", Vector3(0.05 * (1.0 - pop), 0, 0.10 * (1.0 if i % 2 == 0 else -1.0) * dir * on))
	_look(p, dir, 0.35)
	p.smile = 0.95
	p.happy = 0.25
	p.brow_up = 0.45
	p.open = 0.18 + 0.30 * absf(sin(g / BEAT * PI))   # 嘴里念着


## 第 i 拍这只手在哪、手心朝哪、往哪推
func _palm(p: Dictionary, i: int, sg: float) -> Dictionary:
	var fwd := _dir(p, Vector3(signf((f.mate - f.position).x), 0, 0))
	var own: Vector3 = f._on_chest(Vector3(sg * 0.012, 0.03 * f.height, 0.115 * f.height + 0.05))
	var rest := {"at": own, "pn": Vector3(-sg, 0, 0), "fwd": Vector3.ZERO}
	var k := posmod(i, 6)
	if i < 0 or k in [0, 2, 4]:
		return rest
	var mid := _mid(p, 0.72)
	var out := _dir(p, Vector3(0, 0, 1))
	if k == 5:
		# 两只手一起：各拍各对面那只
		var z: float = 0.075 * f.height * (-1.0 if fwd.cross(Vector3.UP).dot(out) * sg > 0.0 else 1.0)
		return {"at": mid + out * z, "pn": fwd, "fwd": fwd}
	if (k == 1) == (sg < 0.0):
		return {"at": mid, "pn": fwd, "fwd": fwd}
	return {"at": own + Vector3(sg * 0.05 * f.height, -0.02 * f.height, -0.02 * f.height), "pn": Vector3(-sg, 0, 0.3), "fwd": Vector3.ZERO}


func _giggle(p: Dictionary, t: float, dir: int) -> void:
	_look(p, dir, 0.3)
	p.smile = 1.0
	p.happy = 0.9
	p.open = 0.45
	p.brow_up = 0.5
	a._shake(p, t, 0.6)


# ======================================================================
# 石头剪刀布
# ======================================================================

const HAND := ["fist", "two", "flat"]

func _rps(p: Dictionary, t: float, dir: int) -> void:
	var qing: bool = f.role == "qing"
	var hq := posmod(f.duet_n * 5 + 1, 3)
	var win_q: bool = posmod(f.duet_n * 7, 5) < 2
	var hm := posmod(hq + (1 if win_q else 2), 3)        # 石头赢剪刀、剪刀赢布、布赢石头
	var mine: int = hq if qing else hm
	var won: bool = win_q == qing
	_side(p, dir, 56.0)
	_body(p, (_cheer(2.75) if won else [[2.75, 0.14, _loss_in(), "in"], [2.90, 0.18, _loss(), "back"]]) if t > 2.75 else [], t, dir)
	var on := smoothstep(0.05, 0.35, t) * (1.0 - smoothstep(2.70, 2.90, t))
	var n := "r" if dir > 0 else "l"
	var sg := 1.0 if n == "l" else -1.0
	if on > 0.0:
		# 石头、剪刀、布：拳头上下砸三下，第三下亮出来，停住
		var g := (t - 0.45) / 0.45
		var up := 0.0
		if g < 0.0:
			up = smoothstep(-0.8, 0.0, g)
		elif g < 3.0:
			var u := fmod(g, 1.0)
			up = 1.0 - smoothstep(0.0, 0.30, u) + smoothstep(0.45, 1.0, u) * (1.0 if g < 2.0 else 0.0)
		var at: Vector3 = f._on_chest(Vector3(sg * 0.055 * f.height, (-0.075 + 0.105 * up) * f.height, (0.165 + 0.02 * (1.0 - up)) * f.height))
		var show := g >= 2.05
		var fd := Vector3(0, 0.15 + 0.75 * up, 1.0)
		f._hand(p, sg, at, fd, Vector3(-sg * (0.15 if show and mine == 2 else 1.0), -1.0 if show and mine == 2 else 0.0, 0.0), Vector3(sg, -1.0, -0.4), "palm", HAND[mine] if show else "fist", on)
		f._dip(p, 0.014 * f.height * (1.0 - up) * on)
		f._add(p, "chest", Vector3(0.07 * (1.0 - up) * on, 0, 0))
		p.brow_up = 0.6
		p.smile = 0.55
		p.open = 0.35 * (1.0 - up) if g < 3.0 else 0.30
		p.wide = 0.5 * smoothstep(2.0, 2.3, g)
		_look(p, dir, 0.45, 0.25)
		return
	_look(p, dir, 0.35)
	if won:
		a._shake(p, t, 0.4 * (1.0 - smoothstep(4.0, 5.0, t)))


## 赢了：照平时高兴的那一出从头演（小孩要蹦起来再落地，光摆蹦到顶的那张人就挂在半空了）
func _cheer(at: float) -> Array:
	return a._plays(f.role + "_joy").slice(1).map(func(r: Array) -> Array: return [at + float(r[0]), r[1], r[2], r[3]])


func _loss_in() -> String:
	return "@reach_in" if f.role == "qing" else "mad_in"


func _loss() -> String:
	# 输了：缩一下脖子，两条胳膊一耷拉，自己先乐了。不挠头，挠头的胳膊会挡住脸
	return "@reach_drop" if f.role == "qing" else "mad"


# ======================================================================
# 咬耳朵：一个踮起脚，手拢在嘴边凑过去；另一个把耳朵递过来，听着听着眼睛瞪圆了，两个人一块儿笑
# ======================================================================

func _whisper(p: Dictionary, t: float, dir: int) -> void:
	var on := smoothstep(0.2, 0.7, t) * (1.0 - smoothstep(3.5, 3.8, t))
	var haha := smoothstep(3.75, 4.0, t)
	var teller := _first()
	var H: float = f.height
	if teller:
		_side(p, dir, lerpf(20.0, 74.0, on))
	else:
		_side(p, dir, 14.0)
	_body(p, [[3.7, 0.16, "ha_in", "in"], [3.88, 0.22, "ha", "back"]] if t > 3.7 else [], t, dir)
	if on > 0.0:
		var gap: float = f.partner.height - H
		if teller:
			f._add(p, "spine", Vector3(0.16, 0, 0) * on)
			f._add(p, "chest", Vector3(0.10, 0, 0) * on)
			f._add(p, "neck", Vector3(-0.12, 0.10 * dir, 0) * on)
			f._add(p, "head", Vector3(clampf(-gap * 1.2, -0.25, 0.2), 0.05 * dir, 0) * on)
			# 够不着耳朵就踮一点：人起来多少，脚跟就抬多少，脚尖还踩着地
			var rise := clampf(gap * 0.35, 0.0, 0.03) * on
			var tip := asin(clampf(rise / (float(f._spec.foot) * 0.45), 0.0, 0.6))
			p.y = float(p.y) + rise
			for k: String in ["l", "r"]:
				f._add(p, "an_" + k, Vector3(tip, 0, 0))
				f._add(p, "ft_" + k, Vector3(-tip, 0, 0))
			var n := "r" if dir > 0 else "l"
			var sg := 1.0 if n == "l" else -1.0
			# 靠镜头那只手拢在嘴边：看得见手，看不见嘴
			f._hand(p, sg, f._on_head(Vector3(sg * 0.62, -1.27, 1.38)), Vector3(-sg * 0.05, 0.86, 0.50), Vector3(-sg, 0.0, -0.30), Vector3(sg, -1.0, 0.1), "palm", "flat", on)
			var syl := absf(sin(t * 10.5)) * on
			p.open = 0.30 * syl
			p.smile = 0.45
			p.squint = 0.25 * on
			p.brow_up = 0.45
			p.look = Vector2(0.50 * dir, 0.0)
		else:
			# 听的人：身子歪过去，耳朵凑近；听到第二秒，眼睛慢慢瞪大，斜着看过来
			var got := smoothstep(2.1, 2.4, t)
			f._add(p, "spine", Vector3(0.04, 0, -0.05 * dir) * on)
			f._add(p, "chest", Vector3(0.03, 0, -0.08 * dir) * on)
			f._add(p, "neck", Vector3(0.02, -0.12 * dir, -0.12 * dir) * on)
			f._add(p, "head", Vector3(clampf(-gap, 0.0, 0.3) * 0.5 - 0.06, -0.14 * dir, -0.08 * dir) * on)
			p.look = Vector2(lerpf(-0.10, 0.65, got) * dir, lerpf(0.10, 0.0, got))
			p.wide = 0.75 * got
			p.brow_up = lerpf(0.25, 0.95, got)
			p.open = 0.30 * got
			p.smile = lerpf(0.20, 0.55, got)
			p.flush = 0.35 * on
		return
	if haha > 0.0:
		_look(p, dir, 0.45 * haha)
		a._shake(p, t, haha * (1.0 - 0.6 * smoothstep(5.2, 6.4, t)))


# ======================================================================
# 拿肩膀撞一下：先装没事，撞一下；那个晃出去半步，回头瞪一眼，加倍撞回来
# ======================================================================

func _bump(p: Dictionary, t: float, dir: int) -> void:
	_side(p, dir, 10.0)
	_body(p, [], t, dir)
	var me := _first()
	# 第一下在 0.9 秒，还手在 2.5 秒
	var out := _hit(t, 0.90) * (1.0 if me else 0.0) + _hit(t, 2.50) * (0.0 if me else 1.35)
	var back := _sway(t, 0.98) * (0.0 if me else 1.0) + _sway(t, 2.58) * (1.7 if me else 0.0)
	var lean := (out - back) * dir          # 正：往对方那边倒
	var H: float = f.height
	p.x = float(p.x) + 0.050 * H * lean
	f._add(p, "hips", Vector3(0, 0, 0.05 * lean))
	f._add(p, "spine", Vector3(0, 0, -0.13 * lean))
	f._add(p, "chest", Vector3(0, 0, -0.10 * lean))
	f._add(p, "head", Vector3(0, 0, 0.16 * lean - 0.10 * back * dir))
	# 挨撞的那个，外头那只脚得挪一下才站得住
	var n := "r" if dir > 0 else "l"
	p["th_" + n] = (p.get("th_" + n, Vector3.ZERO) as Vector3) + Vector3(-0.30 * back, 0, (1.0 if n == "l" else -1.0) * 0.16 * back)
	p["kn_" + n] = (p.get("kn_" + n, Vector3.ZERO) as Vector3) + Vector3(0.50 * back, 0, 0)
	var seen: float = a._span(t, 1.25, 1.45, 4.6, 5.0) if not me else a._span(t, 0.35, 0.45, 0.62, 0.72) * 0.6 + a._span(t, 1.5, 1.8, 2.3, 2.5) * 0.7 + a._span(t, 3.0, 3.2, 4.6, 5.0)
	_look(p, dir, 0.75 * seen)
	var grin := smoothstep(3.1, 3.4, t)
	p.smile = maxf(float(p.smile), 0.95 * grin)
	p.happy = 0.9 * grin * (1.0 if f.role == "mei" else 0.7)
	p.open = 0.35 * grin
	p.brow_up = maxf(float(p.brow_up), 0.7 * back + 0.3 * grin)
	p.wide = 0.6 * minf(back, 1.0)
	if me:
		p.smirk = 0.5 * dir * (1.0 - grin) * smoothstep(0.3, 0.6, t)       # 坏笑藏不住
	else:
		p.squint = 0.4 * a._span(t, 1.6, 1.8, 2.4, 2.6)
		p.smirk = 0.4 * dir * a._span(t, 1.9, 2.1, 2.9, 3.2)
	a._shake(p, t, 0.5 * grin * (1.0 - smoothstep(4.2, 5.2, t)))


## 撞出去：先往外让一点蓄着劲，0.1 秒撞过去，慢慢收回来
func _hit(t: float, at: float) -> float:
	var u := t - at
	return -0.35 * a._span(u, -0.30, -0.14, -0.10, -0.02) + a._span(u, -0.08, 0.04, 0.10, 0.60)


func _sway(t: float, at: float) -> float:
	var u := maxf(0.0, t - at)
	return smoothstep(0.0, 0.10, u) * exp(-u * 2.6) * cos(u * 5.0)


# ======================================================================
# 理领子：她伸手把他的领子翻好，拍两下胸口；他仰着下巴不敢动，眼睛往天上看，最后低头瞅她一眼
# ======================================================================

func _collar(p: Dictionary, t: float, dir: int) -> void:
	_side(p, dir, 60.0)
	_body(p, [], t, dir)
	var on := smoothstep(0.35, 0.75, t) * (1.0 - smoothstep(4.0, 4.4, t))
	if f.role == "mei":
		var pat := smoothstep(2.6, 2.85, t)
		var tug: float = a._span(t, 1.10, 1.22, 1.30, 1.50) + a._span(t, 1.80, 1.92, 2.0, 2.2)
		for sg: float in [1.0, -1.0]:
			# 我的左手对着他的右边
			var neck: Vector3 = f._on_mate("chest", Vector3(-sg * 0.062, f.partner._spec.torso * 0.300, 0.085))
			var bib: Vector3 = f._on_mate("chest", Vector3(-sg * 0.050, f.partner._spec.torso * 0.06, 0.135))
			var at := neck.lerp(bib, pat) + Vector3(0, -0.018 * f.height * tug, 0)
			if sg * dir > 0.0:
				at += Vector3(0, 0, -0.030 * f.height) * pat * (absf(sin((t - 2.9) * 8.0)) if t < 3.7 else 0.0)
			else:
				at = at.lerp(f._on_chest(Vector3(sg * 0.10, -0.02, 0.16)), pat)
			# 靠自己这边的那只手离肩膀只有一拃，胳膊折得紧：手指朝里、朝上，手腕才折得过去
			var tight := 1.0 if sg * dir > 0.0 else 0.0
			f._hand(p, sg, at, Vector3(-sg * lerpf(0.30, 0.45, tight * (1.0 - pat)), lerpf(0.75, 0.92, pat), lerpf(0.55, -0.35, tight * (1.0 - pat))), Vector3(-sg * 0.35, 0.0, 0.9).lerp(Vector3(0, 0, 1), pat), Vector3(sg, -1.0, 0.0), "tips" if pat < 0.5 else "palm", "pinch" if pat < 0.5 else "flat", on)
		f._add(p, "spine", Vector3(0.05, 0, 0) * on)
		f._add(p, "head", Vector3(-0.10 * pat, 0, 0.05 * dir * tug))
		p.look = Vector2(0.10 * dir, lerpf(0.05, 0.35, pat))
		p.smile = lerpf(0.30, 0.90, pat)
		p.happy = 0.5 * smoothstep(3.0, 3.4, t)
		p.brow_up = 0.35 + 0.2 * pat
		return
	var peek: float = a._span(t, 2.75, 3.05, 5.0, 5.5)
	f._add(p, "spine", Vector3(-0.05, 0, 0) * on)
	f._add(p, "neck", Vector3(-0.06, 0, 0) * on * (1.0 - peek))
	f._add(p, "head", Vector3(lerpf(-0.12, 0.12, peek), -0.12 * dir * (1.0 - peek), 0.04 * dir * peek) * on)
	f._add(p, "cl_l", Vector3(0, 0, 0.12 * on * (1.0 - peek)))
	f._add(p, "cl_r", Vector3(0, 0, -0.12 * on * (1.0 - peek)))
	p.look = Vector2(-0.25 * dir, 0.50).lerp(Vector2(0.05 * dir, -0.40), peek) if on > 0.0 else p.look
	p.flush = (0.9 if f.stage == "young" else 0.35) * on
	p.brow_up = maxf(float(p.brow_up), (0.9 if f.stage == "young" else 0.4) * on * (1.0 - 0.5 * peek))
	p.smile = lerpf(0.05, 0.65, peek)


# ======================================================================
# 抱住：小满的胳膊从上头圈过去，下巴搁在她肩上；阿蘅的胳膊从底下绕到他背后，脸埋进去。抱实了左右晃一下
# ======================================================================

func _hug(p: Dictionary, t: float, dir: int) -> void:
	var on := smoothstep(0.0, 0.42, t) * (1.0 - smoothstep(6.3, 6.9, t))
	var tight := smoothstep(0.35, 0.80, t)
	var girl: bool = f.role == "mei"
	_side(p, dir, 74.0)
	_body(p, [], t, dir)
	var torso: float = f.partner._spec.torso
	var sway := sin(t * 1.9) * 0.022 * tight
	for sg: float in [1.0, -1.0]:
		# 两只手在背后错开一点，一上一下；抱紧的那一下往里收
		var up := (0.02 if girl else 0.27) + (0.10 if sg > 0.0 else 0.0)
		var at: Vector3 = f._on_mate("chest", Vector3(sg * lerpf(0.10, 0.045, tight), torso * up, -lerpf(0.17, 0.118, tight)))
		f._hand(p, sg, at, Vector3(-sg * 0.92, 0.30 if girl else -0.12, 0.05), Vector3(0.0, 0.0, -1.0), Vector3(sg, -0.55 if girl else 0.10, 0.10), "palm", "flat", on)
	f._add(p, "spine", Vector3(0.07 * on, 0.0, sway * dir))
	f._add(p, "chest", Vector3(0.05 * on, 0.0, 0.0))
	f._add(p, "neck", Vector3((0.16 if girl else 0.10) * on, 0.10 * dir * on, 0.0))
	f._add(p, "head", Vector3((0.10 if girl else -0.06) * on, 0.0, (0.16 if girl else -0.12) * dir * on))
	p.look = (p.get("look", Vector2.ZERO) as Vector2).lerp(Vector2(0.2 * dir, 0.35), on)
	p.happy = maxf(float(p.get("happy", 0.0)), 0.95 * tight * on)
	p.smile = lerpf(float(p.get("smile", 0.0)), 0.55, on)
	p.flush = 0.5 * tight * on


# ======================================================================
# 牵手：手背先碰一下，再牵住；两只手一块儿前后荡
# ======================================================================

func _hands(p: Dictionary, t: float, dir: int) -> void:
	_side(p, dir, 6.0)
	_body(p, [], t, dir)
	var sg := float(dir)                     # 他在右边 = 靠他那只是左手
	var touch := smoothstep(0.4, 0.8, t)
	var hold := smoothstep(1.35, 1.7, t)
	var off := smoothstep(6.8, 7.3, t)
	var swing := sin((t - 1.7) * 2.4) * hold * (1.0 - off)
	var at := _mid(p, 0.455)
	at += Vector3(-sg * (0.012 + 0.018 * (1.0 - hold)) * f.height, 0.012 * f.height * absf(swing), 0.035 * f.height + 0.055 * f.height * swing)
	f._hand(p, sg, at, Vector3(sg * 0.10, -1.0, 0.10 + 0.25 * swing), Vector3(sg, 0, 0.25), Vector3(sg * 0.6, 0.1, -1.0), "palm", "hold" if hold > 0.5 else "relax", touch * (1.0 - off))
	var see: float = a._span(t, 0.7, 0.9, 1.6, 2.0) if f.role == "qing" else a._span(t, 1.5, 1.8, 3.4, 3.9)
	var both: float = a._span(t, 4.2, 4.6, 6.0, 6.5)
	_look(p, dir, 0.55 * see + 0.65 * both, 0.10 * see)
	# 她往他那边一靠
	if f.role == "mei":
		var lean: float = a._span(t, 2.4, 3.2, 6.4, 7.0)
		f._add(p, "chest", Vector3(0, 0, -0.05 * dir * lean))
		f._add(p, "head", Vector3(0, 0, -0.16 * dir * lean))
	p.flush = (0.75 if f.stage == "young" else 0.3) * touch * (1.0 - 0.5 * smoothstep(3.0, 4.0, t))
	p.smile = lerpf(float(p.smile), 0.9, hold)
	p.happy = 0.7 * both
	p.brow_up = maxf(float(p.brow_up), 0.45 * see)


# ======================================================================
# 挽胳膊：她两只手搂着他的胳膊，头往他肩上一歪；他弯着胳膊让她挽，另一只手拍拍她的手背
# ======================================================================

func _arm(p: Dictionary, t: float, dir: int) -> void:
	_side(p, dir, 5.0)
	_body(p, [], t, dir)
	var on := smoothstep(0.3, 0.9, t) * (1.0 - smoothstep(6.8, 7.3, t))
	var sg := float(dir)
	var sway := 0.020 * sin(t * 1.7)
	f._add(p, "spine", Vector3(0, 0, sway))
	f._add(p, "head", Vector3(0, 0, -sway))
	var H: float = f.height
	if f.role == "qing":
		# 里头那条胳膊弯着横在肚子前头，肘往外支一点，给她留出穿过去的空
		var hip: float = f._spec.hip_half
		f._hand(p, sg, f._on_hips(Vector3(sg * hip * 0.10, 0.135 * H, hip + 0.050 * H)), Vector3(-sg * 0.95, 0.10, 0.15), Vector3(0, -0.15, -1.0), Vector3(sg, -0.75, -0.55), "palm", "hold", on)
		var pat: float = a._span(t, 2.4, 2.8, 5.6, 6.1)
		var tap: float = absf(sin((t - 2.9) * 4.6)) * a._span(t, 2.9, 3.0, 4.6, 4.9)
		if pat > 0.0:
			var there: Vector3 = _crook(f, sg) + Vector3(-sg * 0.018, 0.034 + 0.018 * tap, 0.040) * H
			f._hand(p, -sg, there, Vector3(sg * 0.90, 0.05, 0.05), Vector3(0, -0.70, -0.70), Vector3(-sg, -0.9, 0.0), "palm", "flat", pat)
		var see: float = a._span(t, 2.2, 2.6, 5.2, 5.8)
		_look(p, dir, 0.60 * see, 0.15)
		p.smile = lerpf(float(p.smile), 0.9, see)
		p.happy = 0.45 * see
		return
	# 里头那只手从他胳膊和身子当中穿出来，搭在他前臂上；外头那只扶着他的上臂
	var mate: Node3D = f.partner
	var crook := _to_me(_crook(mate, -sg))
	var side := "l" if sg < 0.0 else "r"
	var up: Vector3 = _to_me((mate._rel(mate.j["sh_" + side]).origin as Vector3).lerp(mate._rel(mate.j["el_" + side]).origin, 0.72))
	f._hand(p, sg, crook + Vector3(0, 0.024, 0.012) * H, Vector3(sg * 0.45, -0.30, 0.85), Vector3(0.0, -0.90, -0.40), Vector3(-sg * 0.2, -0.6, -1.0), "palm", "drape", on)
	f._hand(p, -sg, up + Vector3(-sg * 0.012, 0.012, 0.050) * H, Vector3(sg * 0.88, 0.42, 0.0), Vector3(0.0, 0.0, -1.0), Vector3(-sg, -0.45, 0.75), "palm", "drape", on)
	var lean: float = a._span(t, 1.3, 2.1, 6.3, 6.9) * (1.5 if f.stage == "young" else 1.0)
	f._add(p, "spine", Vector3(0, 0, -0.05 * dir * lean))
	f._add(p, "chest", Vector3(0, 0, -0.05 * dir * lean))
	f._add(p, "neck", Vector3(0, 0, -0.08 * dir * lean))
	f._add(p, "head", Vector3(0.02, 0, -0.14 * dir * lean))
	p.smile = lerpf(float(p.smile), 0.95, lean)
	p.happy = 0.85 * a._span(t, 3.0, 3.4, 5.6, 6.2)
	p.brow_up = 0.35


## 这个人这条前臂上、靠近胳膊弯的那一点（他自己的 root 坐标）
func _crook(who: Node3D, sg: float) -> Vector3:
	var n := "l" if sg > 0.0 else "r"
	return (who._rel(who.j["el_" + n]).origin as Vector3).lerp(who._rel(who.j["hand_" + n]).origin, 0.42)


## 对方 root 坐标里的一点 → 我的 root 坐标
func _to_me(at: Vector3) -> Vector3:
	return (f.j.root as Node3D).global_transform.affine_inverse() * ((f.partner.j.root as Node3D).global_transform * at)


# ======================================================================
# 拉钩：小拇指勾小拇指，上下晃三下，大拇指再一盖。一百年不许变
# ======================================================================

func _pinky(p: Dictionary, t: float, dir: int) -> void:
	# 身子侧够了再伸手：侧得少，靠镜头的胳膊要从胸前横过去，上臂扎进身子里，看着像断了一截。脸再转回来一点给人看
	p.yaw = dir * deg_to_rad(64.0)
	_body(p, [], t, dir)
	var sg := -float(dir)
	var out := smoothstep(0.25, 0.60, t) * (1.0 - smoothstep(4.3, 4.7, t))
	var hook := smoothstep(0.75, 0.95, t)
	var shake: float = sin((t - 1.1) * TAU / 0.62) * a._span(t, 1.10, 1.25, 2.75, 2.96)
	var stamp: float = a._span(t, 3.05, 3.20, 4.2, 4.4)
	var fwd := _dir(p, Vector3(dir, 0, 0))
	var at: Vector3 = _mid(p, 0.73) + Vector3(0, (0.030 * shake + (0.003 if f.role == "qing" else -0.003)) * f.height, 0) - fwd * (0.0275 + 0.05 * (1.0 - hook)) * f.height
	f._hand(p, sg, at, (fwd * 0.92 + Vector3(0, 0.22 + 0.16 * stamp, 0)).normalized(), Vector3(-sg, 0, 0.05), Vector3(sg, -1.0, -0.2), "palm", "pinky", out)
	f._add(p, "spine", Vector3(0.06, 0, 0) * out)
	f._add(p, "chest", Vector3(0.03 - 0.03 * shake, 0, 0) * out)
	f._add(p, "head", Vector3(0.05 * shake, 0, -0.06 * dir * out))
	f._add(p, "neck", Vector3(0, -0.24 * dir, 0) * out)
	_look(p, dir, 0.20, (0.35 if f.role == "qing" else 0.12) * (1.0 - stamp) * out)
	p.smile = lerpf(0.45, 0.95, stamp)
	p.happy = 0.75 * stamp
	p.brow_up = 0.45
	p.open = 0.22 * absf(sin(t * 7.0)) * a._span(t, 1.0, 1.2, 2.8, 3.0)
