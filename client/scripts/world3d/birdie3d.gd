extends RefCounted
## 打羽毛球：一个人往天上颠、两个人对打（中间不拉网，街坊院里就这么打）。pursuit3d.gd 的 "birdie" 走这儿。
## 先排好一张「谁、什么时候、拿哪一下把球打出去」的单子（_shots），再照单子摆两样：球在哪、人在哪一拍的哪一格。
## 两个人看的是同一张单子（左边那位排，右边那位照着来），所以球拍和球在同一刻碰上。
## 挥拍的先后照高手的录像量（docs/MOTION.md「数从哪来」）：身子先转，胳膊肘先到，拍头拖在后头，碰球前最后几十毫秒才甩过来。

const Gear := preload("res://scripts/world3d/gear3d.gd")
const LAG := 0.055        ## 手和东西过弹簧慢这么多（秒）；拍子的朝向不过弹簧，得等它们一下
const FAR := 1.95         ## 对打的时候各离正当中多远（米）
const SEE := 0.62         ## 两次击球挨得近，前后两张谱子叠着过

## 一下怎么挥：[离碰球几秒, 握把正中（肩膀算起，一条胳膊长是 1；x 正的是拿拍那边）, 拍杆朝哪, 拍子绕哪根轴抡]
const REST := [Vector3(0.10, -0.42, 0.62), Vector3(-0.16, 0.78, 0.60), Vector3(0, 0, 1)]
const TAP_REST := [Vector3(0.16, -0.60, 0.58), Vector3(-0.12, 0.16, 0.98), Vector3(-1, 0, 0)]
const SWING := {
	# 头顶这一下：架拍 → 拍头垂到背后 → 肘先往前顶，拍头还拖着 → 甩过来，在头顶前一点碰球 → 收到另一边腰上
	"over": [
		[-0.62, Vector3(0.10, -0.42, 0.62), Vector3(-0.16, 0.78, 0.60), Vector3(0, 0, 1)],
		[-0.34, Vector3(0.46, 0.06, -0.26), Vector3(0.10, 0.86, -0.50), Vector3(1, 0, 0)],
		[-0.17, Vector3(0.24, 0.40, -0.26), Vector3(-0.20, -0.45, -0.86), Vector3(1, 0, 0)],
		[-0.07, Vector3(0.24, 0.80, 0.04), Vector3(0.24, 0.02, -0.97), Vector3(1, 0, 0)],
		[0.0, Vector3(0.10, 0.99, 0.26), Vector3(-0.06, 0.96, 0.26), Vector3(1, 0, 0)],
		[0.07, Vector3(-0.04, 0.84, 0.62), Vector3(-0.16, 0.02, 0.98), Vector3(1, 0, 0)],
		[0.22, Vector3(-0.44, -0.32, 0.52), Vector3(-0.55, -0.72, 0.40), Vector3(1, 0, 0.3)],
		[0.62, Vector3(0.10, -0.42, 0.62), Vector3(-0.16, 0.78, 0.60), Vector3(0, 0, 1)]],
	# 正手从底下挑：拍头拖在身后，跨出去一步，往前往上兜
	"lift": [
		[-0.55, Vector3(0.10, -0.42, 0.62), Vector3(-0.16, 0.78, 0.60), Vector3(0, 0, 1)],
		[-0.22, Vector3(0.56, -0.38, -0.22), Vector3(0.36, 0.34, -0.86), Vector3(-1, 0, 0)],
		[-0.07, Vector3(0.40, -0.80, 0.14), Vector3(0.24, -0.62, -0.74), Vector3(-1, 0, 0)],
		[0.0, Vector3(0.28, -0.74, 0.48), Vector3(0.18, -0.52, 0.84), Vector3(-1, 0, 0)],
		[0.09, Vector3(0.06, -0.16, 0.86), Vector3(-0.06, 0.72, 0.69), Vector3(-1, 0, 0)],
		[0.24, Vector3(-0.38, 0.28, 0.58), Vector3(-0.46, 0.86, -0.10), Vector3(-1, 0, 0)],
		[0.62, Vector3(0.10, -0.42, 0.62), Vector3(-0.16, 0.78, 0.60), Vector3(0, 0, 1)]],
	# 反手从底下挑：拍子横到另一边腋下，肘先往前，再甩
	"back": [
		[-0.55, Vector3(0.10, -0.42, 0.62), Vector3(-0.16, 0.78, 0.60), Vector3(0, 0, 1)],
		[-0.22, Vector3(-0.50, -0.32, 0.38), Vector3(-0.72, 0.36, -0.58), Vector3(-1, 0.3, 0)],
		[-0.07, Vector3(-0.28, -0.62, 0.50), Vector3(-0.78, -0.58, 0.10), Vector3(-1, 0.3, 0)],
		[0.0, Vector3(-0.02, -0.62, 0.66), Vector3(-0.16, -0.46, 0.88), Vector3(-1, 0, 0)],
		[0.09, Vector3(0.26, -0.10, 0.76), Vector3(0.24, 0.72, 0.64), Vector3(-1, 0, 0)],
		[0.24, Vector3(0.50, 0.28, 0.46), Vector3(0.42, 0.90, 0.02), Vector3(-1, 0, 0)],
		[0.62, Vector3(0.10, -0.42, 0.62), Vector3(-0.16, 0.78, 0.60), Vector3(0, 0, 1)]],
	# 平着抽
	"drive": [
		[-0.50, Vector3(0.10, -0.42, 0.62), Vector3(-0.16, 0.78, 0.60), Vector3(0, 0, 1)],
		[-0.20, Vector3(0.62, 0.02, -0.28), Vector3(0.20, 0.52, -0.82), Vector3(0, -1, 0)],
		[-0.07, Vector3(0.62, -0.02, 0.12), Vector3(0.76, 0.12, -0.64), Vector3(0, -1, 0)],
		[0.0, Vector3(0.44, 0.0, 0.54), Vector3(0.60, 0.12, 0.79), Vector3(0, -1, 0)],
		[0.09, Vector3(0.04, 0.0, 0.84), Vector3(-0.36, 0.14, 0.92), Vector3(0, -1, 0)],
		[0.24, Vector3(-0.44, 0.02, 0.52), Vector3(-0.90, 0.24, 0.30), Vector3(0, -1, 0)],
		[0.60, Vector3(0.10, -0.42, 0.62), Vector3(-0.16, 0.78, 0.60), Vector3(0, 0, 1)]],
	# 一个人颠：拍面朝天轻轻一托；tapb 是翻过来拿反手托
	"tap": [
		[-0.34, Vector3(0.16, -0.60, 0.58), Vector3(-0.12, 0.16, 0.98), Vector3(-1, 0, 0)],
		[-0.13, Vector3(0.18, -0.74, 0.50), Vector3(-0.10, -0.06, 0.99), Vector3(-1, 0, 0)],
		[0.0, Vector3(0.18, -0.58, 0.60), Vector3(-0.10, 0.08, 0.99), Vector3(-1, 0, 0)],
		[0.12, Vector3(0.17, -0.44, 0.60), Vector3(-0.10, 0.34, 0.93), Vector3(-1, 0, 0)],
		[0.40, Vector3(0.16, -0.60, 0.58), Vector3(-0.12, 0.16, 0.98), Vector3(-1, 0, 0)]],
	"tapb": [
		[-0.36, Vector3(0.16, -0.60, 0.58), Vector3(-0.12, 0.16, 0.98), Vector3(-1, 0, 0)],
		[-0.13, Vector3(-0.02, -0.68, 0.56), Vector3(-0.34, -0.04, 0.94), Vector3(1, 0, 0)],
		[0.0, Vector3(0.0, -0.52, 0.64), Vector3(-0.30, 0.08, 0.95), Vector3(1, 0, 0)],
		[0.12, Vector3(0.02, -0.40, 0.64), Vector3(-0.26, 0.32, 0.91), Vector3(1, 0, 0)],
		[0.44, Vector3(0.16, -0.60, 0.58), Vector3(-0.12, 0.16, 0.98), Vector3(-1, 0, 0)]],
	# 一个人往高里打：身子沉下去，兜起来
	"high": [
		[-0.55, Vector3(0.16, -0.60, 0.58), Vector3(-0.12, 0.16, 0.98), Vector3(-1, 0, 0)],
		[-0.20, Vector3(0.44, -0.62, -0.06), Vector3(0.26, -0.30, -0.92), Vector3(-1, 0, 0)],
		[-0.06, Vector3(0.32, -0.80, 0.30), Vector3(0.14, -0.66, 0.74), Vector3(-1, 0, 0)],
		[0.0, Vector3(0.22, -0.62, 0.56), Vector3(0.02, -0.06, 0.99), Vector3(-1, 0, 0)],
		[0.10, Vector3(0.06, 0.06, 0.78), Vector3(-0.10, 0.93, 0.36), Vector3(-1, 0, 0)],
		[0.26, Vector3(-0.10, 0.46, 0.52), Vector3(-0.30, 0.90, -0.30), Vector3(-1, 0, 0)],
		[0.75, Vector3(0.16, -0.60, 0.58), Vector3(-0.12, 0.16, 0.98), Vector3(-1, 0, 0)]],
}
## 打出去的球：[飞几秒, 比两头高出多少（身高的几成）]
const FLY := {"clear": [1.62, 0.92], "lift": [1.66, 1.05], "serve": [1.55, 0.88], "drop": [1.00, 0.20], "drive": [0.82, 0.13], "smash": [0.56, 0.0]}
## 哪一下、碰球前后，两只脚站哪：[几秒, 胯, 拿拍那只脚, 另一只脚]（往前是正，身高的几成）。头顶球是一记剪刀步：拿拍那只脚从后头换到前头
const STEPS := {
	"over": [[-0.62, 0.0, -0.02, 0.02], [-0.30, -0.045, -0.155, 0.075], [0.0, 0.015, -0.060, 0.010], [0.16, 0.050, 0.125, -0.085], [0.62, 0.0, -0.02, 0.02]],
	"lift": [[-0.55, 0.0, -0.02, 0.02], [-0.10, 0.085, 0.215, -0.105], [0.20, 0.090, 0.215, -0.105], [0.70, 0.0, -0.02, 0.02]],
	"drive": [[-0.50, 0.0, -0.02, 0.02], [-0.10, 0.02, 0.085, -0.060], [0.18, 0.03, 0.085, -0.060], [0.60, 0.0, -0.02, 0.02]],
}

static var _mets := {}

var f: Node3D
var _dice := RandomNumberGenerator.new()
var _shots: Array = []        ## {t, by 0 自己（或左边那位）1 对面, how 哪一下, kind 打出去什么球, fly, top, x 和 z 人挪到哪去接（身高的几成）, miss 没接着}
var _duo := false


func _init(figure: Node3D) -> void:
	f = figure


static func _beat(u: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, u) * (1.0 - smoothstep(c, d, u))


# ======================================================================
# 单子：下一下谁打、怎么打
# ======================================================================

func _plan(t: float, two: bool, good: float) -> void:
	if two != _duo or not _shots.is_empty() and (t < float(_shots[0].t) - 0.01 or t > float(_shots[-1].t) + 20.0):
		_shots.clear()
	_duo = two
	if _shots.is_empty():
		_dice.seed = hash("%s%s%.2f%s" % [f.role, f.stage, f._seed, two])
		_shots.append({"t": t - 0.6, "by": 0, "how": "pick", "n": 0, "x": 0.0, "z": 0.0})
	while float(_shots[-1].t) < t + 4.0:
		_shots.append(_after(_shots[-1], good))
		if _shots.size() > 16:
			_shots.pop_front()


func _after(was: Dictionary, good: float) -> Dictionary:
	var old: bool = f.stage == "old"
	if was.how == "pick":               # 捡起来了：两个人对着打的马上发，一个人的先歇口气
		var idle := _dice.randf_range(1.7, 2.3) if _duo else _dice.randf_range(1.6, 3.4)
		var by: int = was.by
		return _send({"t": float(was.t) + idle, "by": by, "how": "lift" if _duo else "tap", "n": 0, "x": was.x, "z": was.z, "serve": true}, "serve" if _duo else "tap", good)
	if was.get("miss", false):
		return {"t": float(was.t) + _dice.randf_range(1.7, 2.2), "by": was.by, "how": "pick", "n": 0, "x": was.x, "z": was.z}
	var t := float(was.t) + float(was.fly)
	var n := int(was.n) + 1
	var most := int(lerpf(2.0 if _duo else 3.0, 14.0, good) + _dice.randf() * lerpf(4.0, 12.0, good))      # 自己颠的生手也得颠上三个，不然净弯腰捡球
	var lost := n > most
	var c := _dice.randf()
	if not _duo:
		var how := "tap" if c < 0.62 or good < 0.15 else "tapb"
		var next := {"t": t, "by": 0, "how": how, "n": n, "x": _dice.randf_range(-0.075, 0.075), "z": _dice.randf_range(-0.06, 0.08)}
		if lost:
			next.miss = true
			return next
		if was.how != "high" and _dice.randf() < lerpf(0.05, 0.24, good) and n > 2:
			next.how = "high"
			return _send(next, "high", good)
		return _send(next, "tap", good)
	var to: Dictionary = {"t": t, "by": 1 - int(was.by), "n": n}
	var how := "lift"
	if was.kind in ["clear", "lift", "serve"] and c < lerpf(0.55, 0.92, good):
		how = "over"
	elif was.kind == "drive" and c < lerpf(0.3, 0.7, good):
		how = "drive"
	elif c > 0.72:
		how = "back"
	to.how = how
	to.x = _dice.randf_range(-0.05, 0.05)
	to.z = {"clear": -0.10, "drop": 0.13, "smash": 0.02}.get(was.kind, 0.0) * (0.5 if old else 1.0) + _dice.randf_range(-0.03, 0.03)
	if lost:
		to.miss = true
		return to
	var d := _dice.randf()
	var kind := "lift"
	if how == "over":
		kind = "smash" if d < 0.34 * good and not old else ("drop" if d > 0.80 else ("drive" if d > 0.70 else "clear"))
	elif how == "drive":
		kind = "drive" if d < 0.7 else "lift"
	elif d > 0.88:
		kind = "drive"
	return _send(to, kind, good)


func _send(one: Dictionary, kind: String, good: float) -> Dictionary:
	one.kind = kind
	if _duo:
		var row: Array = FLY[kind]
		one.fly = float(row[0]) * lerpf(1.10, 0.98, good) * _dice.randf_range(0.96, 1.05)
		one.top = float(row[1]) * _dice.randf_range(0.92, 1.05)
	elif kind == "high":
		one.fly = _dice.randf_range(1.75, 2.0)
		one.top = 1.28
	else:
		one.fly = _dice.randf_range(0.92, 1.12) * lerpf(1.08, 0.94, good)
		one.top = 0.95 * float(one.fly) * float(one.fly) / 1.7 * 1.05
	return one


# ======================================================================
# 拍子
# ======================================================================

## 站直了肩膀在哪（root 坐标，米）：姿势怎么弯都从这儿算，两个人才算得出对方的拍子在哪
func _shoulder(near: float) -> Vector3:
	var n: Node3D = f.j["sh_l"]
	var up := Vector3.ZERO
	while n != f.j.hips and n != null:
		up += n.position
		n = n.get_parent()
	return Vector3(near * absf(up.x), float(f._hip_y) + up.y - 0.012 * float(f.height), 0.0)


## 照谱子取一格：[握把（肩膀算起，胳膊长是 1）, 拍杆, 轴]
static func _at(how: String, u: float) -> Array:
	var keys: Array = SWING[how]
	if u <= float(keys[0][0]):
		return keys[0].slice(1)
	for i in range(1, keys.size()):
		if u < float(keys[i][0]):
			var a: Array = keys[i - 1]
			var b: Array = keys[i]
			var q := (u - float(a[0])) / (float(b[0]) - float(a[0]))
			# 碰球前那两段一路加速，不在每个关键姿势上停；头尾软着陆
			var k := q
			if i == 1:
				k = q * q * (3.0 - 2.0 * q)
			elif float(b[0]) == 0.0:
				k = lerpf(q, q * q, 0.5)
			elif i == keys.size() - 1:
				k = smoothstep(0.0, 1.0, q)
			elif float(b[0]) > 0.0:
				k = 1.0 - (1.0 - q) * (1.0 - q) if i == keys.size() - 2 else q
			return [(a[1] as Vector3).lerp(b[1], k), (a[2] as Vector3).normalized().slerp((b[2] as Vector3).normalized(), k), (a[3] as Vector3).lerp(b[3], k)]
	return keys[-1].slice(1)


func _reach() -> float:
	return float(f._spec.upper) + float(f._spec.fore)


## 拍面正中在哪（root 坐标）：碰球那一刻的
func contact(one: Dictionary, near: float) -> Vector3:
	var at := [_met(one.how), _at(one.how, 0.0)[1]]
	var row: Array = _row(one) if f.vs != null else []
	return _head(at, near) + _to(one) + Vector3(0, 0, _foot(row, 0.0, 1) * _stride()) * float(f.height)


## 碰球前后踩哪几步
static func _row(one: Dictionary) -> Array:
	return STEPS["over" if one.how == "over" else ("lift" if one.how in ["lift", "back"] and not one.get("serve", false) else "drive")]


static func _foot(row: Array, u: float, k: int) -> float:
	for i in range(1, row.size()):
		if u <= float(row[i][0]):
			return lerpf(row[i - 1][k], row[i][k], smoothstep(float(row[i - 1][0]), float(row[i][0]), u))
	return 0.0


## 步子迈多大：老人小，穿裙子收着
func _stride() -> float:
	return (0.5 if f.stage == "old" else 1.0) * (0.62 if f.hem != null and float(f.hem.thick) > 0.0 else 1.0)


## 人挪到哪去接这一下
func _to(one: Dictionary) -> Vector3:
	return Vector3(float(one.get("x", 0.0)), 0, float(one.get("z", 0.0))) * float(f.height)


## 碰球那一刻手真到了哪：手过一道弹簧，抡得急的那几下够不到谱子上那一点，照弹簧的脾气（每秒三十四弧度、不来回荡）把前头两百毫秒叠起来算
static func _met(how: String) -> Vector3:
	if not _mets.has(how):
		var sum := Vector3.ZERO
		var all := 0.0
		for i in 60:
			var s := (i + 0.5) / 240.0
			var w := s * exp(-34.0 * s)
			sum += (_at(how, LAG - s)[0] as Vector3) * w
			all += w
		_mets[how] = sum / all
	return _mets[how]


func _head(at: Array, near: float) -> Vector3:
	var flip := Vector3(near, 1, 1)
	return _shoulder(near) + ((at[0] as Vector3) * _reach() + (at[1] as Vector3).normalized() * Gear.SWEET * float(f.height)) * flip


## 我的上一下和下一下
func _mine(t: float, who: int) -> Array:
	var a := {}
	var b := {}
	for one: Dictionary in _shots:
		if int(one.by) != who:
			continue
		if float(one.t) <= t:
			a = one
		elif b.is_empty():
			b = one
	return [a, b]


## 这会儿拍子在哪一格：上一下的随挥和下一下的引拍叠着过
func _racket(t: float, a: Dictionary, b: Dictionary, solo: bool) -> Array:
	var rest: Array = TAP_REST if solo else REST
	var from: Array = rest
	var to: Array = rest
	if not a.is_empty() and a.how != "pick":
		from = _at(a.how, t - float(a.t))
	if not b.is_empty() and b.how != "pick":
		to = _at(b.how, t - float(b.t))
	if a.is_empty() or b.is_empty():
		return to if a.is_empty() else from
	var gap := float(b.t) - float(a.t)
	var mid := float(a.t) + gap * 0.5
	var w := minf(gap * 0.22, 0.25)
	var k := smoothstep(mid - w, mid + w, t)
	return [(from[0] as Vector3).lerp(to[0], k), (from[1] as Vector3).normalized().slerp((to[1] as Vector3).normalized(), k), (from[2] as Vector3).lerp(to[2], k)]


# ======================================================================
# 球：头重尾巴兜风。打出去蹿得快、马上慢下来，到顶以后几乎直着往下掉；球托永远朝着飞的方向
# ======================================================================

static func _path(a: Vector3, b: Vector3, top: float, drag: float, q: float) -> Vector3:
	var s := (1.0 - exp(-drag * q)) / (1.0 - exp(-drag))
	var at := a.lerp(b, s)
	var w := pow(q, 0.80)
	at.y = lerpf(a.y, b.y, q) + top * 4.0 * w * (1.0 - w)
	return at


## 球在哪、朝哪飞（我的 root 坐标）。mate 是把对面的坐标折过来的那个变换
func _birdie(t: float, near: float, other: RefCounted, across: Transform3D) -> Array:
	var H: float = f.height
	var i := 0
	while i < _shots.size() - 2 and float(_shots[i + 1].t) <= t:
		i += 1
	var a: Dictionary = _shots[i]
	var b: Dictionary = _shots[i + 1]
	var spot := func(one: Dictionary) -> Vector3:
		return contact(one, near) if int(one.by) == 0 or other == null else across * (other.contact(one, -near) as Vector3)
	var ground := func(one: Dictionary) -> Vector3:
		if int(one.by) == 0 or other == null:
			return _lie(near) + _to(one)
		return across * (other._lie(-near) + other._to(one) as Vector3)
	if a.how == "pick" or a.get("miss", false):
		var hand: Vector3 = _off_hand(near) + _to(a) if int(a.by) == 0 or other == null else across * (other._off_hand(-near) + other._to(a) as Vector3)
		if a.get("miss", false):
			# 落地：弹一小下，歪在地上，等人来捡
			var u := t - float(a.t)
			var lie: Vector3 = ground.call(a)
			var up := smoothstep(float(b.t) - 0.02, float(b.t) + 0.02, t)
			var hop := maxf(0.0, sin(clampf((u - 0.12) / 0.24, 0.0, 1.0) * PI)) * 0.05 * H
			return [lie.lerp(hand, up) + Vector3(0, hop, 0), Vector3(near * 0.9, -0.30, 0.3)]
		var drop := float(b.t) - 0.30           # 发球：手一松，掉到拍面上
		var to: Vector3 = spot.call(b)
		var q := clampf((t - drop) / 0.30, 0.0, 1.0)
		var toss := _path(hand, to, 0.02 * H if _duo else 0.10 * H, 0.2, q)
		return [toss, Vector3(0, -1, 0.05)]
	var from: Vector3 = spot.call(a)
	var end: Vector3 = ground.call(b) if b.get("miss", false) else spot.call(b)
	var fly := float(b.t) - float(a.t) + (0.12 if b.get("miss", false) else 0.0)
	var q := clampf((t - float(a.t)) / fly, 0.0, 1.0)
	var top := float(a.top) * H
	var drag: float = {"clear": 1.5, "lift": 1.5, "serve": 1.3, "drop": 1.7, "drive": 1.0, "smash": 0.8}.get(a.kind, 0.3)
	var at := _path(from, end, top, drag, q)
	var on := clampf(q, 0.015, 0.985)
	var way := _path(from, end, top, drag, on + 0.015) - _path(from, end, top, drag, on - 0.015)
	return [at, way]


## 没接着，球掉在哪
func _lie(near: float) -> Vector3:
	return Vector3(near * 0.10, Gear.SKIRT * 0.45, 0.40) * float(f.height)


## 捡球、发球前球捏在哪：不拿拍那只手，伸在身前
func _off_hand(near: float) -> Vector3:
	return _shoulder(-near) + Vector3(near * 0.24, -0.36, 0.92) * _reach()


# ======================================================================
# 人
# ======================================================================

func play(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var s: Dictionary = f._spec
	var hh: float = s.hip_half
	var L: float = s.thigh + s.shin
	var near := -float(dir)                 # 拿拍的手在靠镜头这边，身子不挡球
	var pair: bool = f.vs != null and is_instance_valid(f.vs) and f.vs.live == "birdie"
	var lead := not pair or dir > 0
	var who := 0 if lead else 1
	var other: RefCounted = f.vs._everyday().pursuit.birdie if pair else null
	var across := Transform3D.IDENTITY
	if pair:
		t = f.vs_t
		across = (f.j.root as Node3D).global_transform.affine_inverse() * (f.vs.j.root as Node3D).global_transform
	var book: RefCounted = self if lead else other
	book._plan(t, pair, (f.skill + f.vs.skill) * 0.5 if pair else f.skill)
	var two: Array = book._mine(t, who)
	var a: Dictionary = two[0]
	var b: Dictionary = two[1]
	var solo := not pair
	var at := _racket(t, a, b, solo)
	var turn := _racket(t - LAG, a, b, solo)            # 朝向不过弹簧，晚一点取
	var old: bool = f.stage == "old"
	var skirt: bool = f.hem != null and float(f.hem.thick) > 0.0
	# 离哪一下近就演哪一下：one 是那一下，u 是离碰球几秒
	var one := {}
	var u := 9.0
	for q: Dictionary in [a, b]:
		if not q.is_empty() and q.how != "pick" and absf(t - float(q.t)) < absf(u):
			one = q
			u = t - float(q.t)
	var how := str(one.get("how", ""))
	var lifts := how in ["lift", "back"]
	var smash: bool = one.get("kind", "") == "smash"
	var calm := 0.5 if old else 1.0
	# 脚：碰球前踩到位，打完回到中间
	var row: Array = _row(one) if pair and not one.is_empty() else []
	var feet := [0.0, -0.02, 0.02]
	var hop := 0.0
	var air := [0.0, 0.0]
	# 挪过去接：打完等一小会儿，球落下来之前走到；两只脚一先一后，不平着滑
	var from: Vector3 = _to(a)
	var to: Vector3 = _to(b) if not b.is_empty() else from
	var t0 := float(a.get("t", t)) + 0.22
	var t1 := maxf(float(b.get("t", t + 1.0)) - 0.16, t0 + 0.30)
	var go := clampf((t - t0) / (t1 - t0), 0.0, 1.0)
	var shift := from.lerp(to, smoothstep(0.0, 1.0, go))
	var first := 0 if (to - from).dot(Vector3(near, 0, -0.3)) > 0.0 else 1
	var tread: Array[Vector3] = [from, from]
	var moved := from.distance_to(to) / H
	if not row.is_empty() and absf(u) < 1.0:
		var i := 1
		while i < row.size() - 1 and u > float(row[i][0]):
			i += 1
		var q := clampf((u - float(row[i - 1][0])) / (float(row[i][0]) - float(row[i - 1][0])), 0.0, 1.0)
		var g := _stride()
		feet[0] = lerpf(row[i - 1][1], row[i][1], smoothstep(0.0, 1.0, q)) * g
		for k in 2:                         # 两只脚一先一后，不一起平着滑
			var w := smoothstep(0.0, 0.75, q) if k == (0 if u < 0.2 else 1) else smoothstep(0.25, 1.0, q)
			var x0: float = row[i - 1][2 + k]
			var x1: float = row[i][2 + k]
			feet[1 + k] = lerpf(x0, x1, w) * g
			air[k] = sin(w * PI) * minf(absf(x1 - x0) * 0.60, 0.060) * g
		if how == "over" and not old:
			hop = (0.062 if smash else 0.030) * sin(clampf((u + 0.16) / 0.30, 0.0, 1.0) * PI) * lerpf(0.5, 1.0, f.skill)
	for k in 2:
		var w := smoothstep(0.0, 0.55, go) if k == first else smoothstep(0.45, 1.0, go)
		tread[k] = from.lerp(to, w)
		air[k] += sin(w * PI) * minf(moved * 0.9, 0.05)
	# 等球的时候脚底下颠着，球从对面打过来那一刻轻轻一跳（分腿垫步）
	var busy := _beat(absf(u), -1.0, -0.9, 0.35, 0.70)
	var idle := maxf(1.0 - busy, 0.0 if pair else 0.45) * (0.45 if old else 1.0)
	var sway := sin(t * 3.8 + float(f._seed))
	var bob := idle * (0.5 + 0.5 * sin(t * 7.6)) * 0.014
	for k in 2:                              # 两只脚轮着点地
		air[k] += idle * 0.018 * maxf(0.0, sway * (1.0 if k == 0 else -1.0) - 0.15)
	var pick := {}
	for q: Dictionary in [a, b]:
		if not q.is_empty() and q.how == "pick":
			pick = q
	var bow := 0.0
	var hold := 0.0
	if not pick.is_empty():
		bow = _beat(t - float(pick.t), -0.62, -0.10, 0.06, 0.62)
		hold = smoothstep(-0.05, 0.10, t - float(pick.t)) * (1.0 - smoothstep(float(b.t) - 0.34, float(b.t) - 0.26, t) if not b.is_empty() and b.how != "pick" else 1.0)
	var rest := hold * (1.0 - bow)
	var z := float(feet[0]) * H + shift.z
	p.yaw = dir * deg_to_rad(84.0) if pair else f._facing(dir * deg_to_rad(40.0))
	var wind := 0.0
	var send := 0.0
	if how == "over":
		wind = _beat(u, -0.62, -0.32, -0.22, -0.03)
		send = _beat(u, -0.10, 0.10, 0.20, 0.60)
	elif lifts or how in ["drive", "high"]:
		wind = _beat(u, -0.50, -0.22, -0.14, 0.0) * (-0.8 if how == "back" else 0.8)
		send = _beat(u, -0.08, 0.10, 0.20, 0.60) * (-0.6 if how == "back" else 0.8)
	wind *= calm
	send *= calm
	p.hips = Vector3(0.05 + 0.34 * bow, near * (0.42 * wind - 0.20 * send), 0.0)
	p.z = z - 0.05 * H * bow
	p.x = shift.x + near * hh * (0.24 * wind - 0.14 * send - 0.26 * idle * sway)
	var low := 0.018 + 0.034 * (1.0 - rest) + 0.030 * _beat(u, -0.42, -0.24, -0.16, -0.02)
	if lifts and pair:
		low += 0.060 * _beat(u, -0.35, -0.06, 0.14, 0.50) * calm
	elif how == "high":
		low += 0.055 * _beat(u, -0.45, -0.16, -0.08, 0.06)
	elif how in ["tap", "tapb"]:
		low += 0.022 * _beat(u, -0.26, -0.10, -0.04, 0.12)
	low = (low * (1.0 if pair else 0.60) + 0.20 * bow * calm) * (0.65 if skirt else 1.0) - bob
	var wide := 1.10 if skirt else (1.55 if pair else 1.18)
	var up := (hop + (0.012 * _beat(u, -0.02, 0.04, 0.08, 0.16) if how == "high" else 0.0)) * H
	f._plant(p, [[near, tread[0] + Vector3(near * hh * wide * 0.78, float(air[0]) * H + up, float(feet[1]) * H), 0.22 * hop / 0.06 + 0.10 * maxf(send, 0.0), 0.30],
		[-near, tread[1] + Vector3(-near * hh * wide * 0.78, float(air[1]) * H + up, float(feet[2]) * H), 0.22 * hop / 0.06 + 0.16 * bow, 0.22]], 0.985, maxf(low, 0.004) * L)
	var arch := _beat(u, -0.40, -0.20, -0.14, -0.02) if how == "over" else 0.0
	f._bend(p, (0.12 if pair else 0.05) * (1.0 - rest) - 0.24 * arch * calm + 0.26 * maxf(send, 0.0) * (1.0 if how == "over" else 0.3) + (0.20 * _beat(u, -0.35, -0.06, 0.14, 0.50) if lifts and pair else 0.0) + 0.85 * bow,
		near * (0.62 * wind - 0.46 * send), near * (0.10 * wind - (0.12 if how == "over" else 0.0) * _beat(u, -0.10, 0.0, 0.05, 0.2)), -0.30)
	# 球：左边这位（或者一个人的时候自己）管着画
	var late := t - LAG             # 球不过弹簧，和慢了半拍的手对同一个钟
	var got: Array = _birdie(late, near, other, across) if lead else other._birdie(late, -near, self, across.affine_inverse())
	var ball: Vector3 = got[0]
	var way: Vector3 = got[1]
	if not lead:
		ball = across * ball
		way = across.basis * way
	# 拍子
	var flip := Vector3(near, 1, 1)
	var body := _shoulder(near) + Vector3(shift.x, 0, z)
	var twirl := 0.0
	if solo and how == "high" and f.skill > 0.5 and u > 0.0:      # 球在天上，拍子在手里转一圈
		twirl = TAU * smoothstep(0.62, 1.12, u)
	var shaft := ((turn[1] as Vector3) * flip).normalized()
	if pair:                            # 等球的时候拍头不停地晃
		shaft = shaft.rotated(Vector3(0, 0, 1), 0.16 * idle * (1.0 - rest) * sin(t * 2.9 + float(f._seed)) * near).rotated(Vector3(1, 0, 0), 0.12 * idle * (1.0 - rest) * sin(t * 4.3))
	var axis := ((turn[2] as Vector3) * Vector3(1, near, near)).normalized()      # 轴照镜子：转的方向反过来
	var n := (axis.cross(shaft)).normalized()
	if not n.is_finite() or n.length_squared() < 0.5:
		n = Vector3(-near, 0, 0)
	if twirl > 0.0:
		shaft = shaft.rotated(n, twirl)
	var grip := body + (at[0] as Vector3) * _reach() * flip
	if bow > 0.0:
		grip = grip.lerp(f._on_hips(Vector3(near * hh * 1.9, 0.02 * H, 0.10 * H)), bow)
	# 没接着：拍子垂下来，愣一下再去捡
	var drop := _beat(t - float(a.t), 0.45, 0.85, float(b.get("t", t + 9.0)) - float(a.t) - 0.70, float(b.get("t", t + 9.0)) - float(a.t) - 0.40) if a.get("miss", false) else 0.0
	if rest > 0.0:                      # 捏着球歇口气，拍子垂着
		var hang := _beat(t - float(pick.t), 0.2, 0.8, float(b.get("t", t + 9.0)) - float(pick.t) - 0.95, float(b.get("t", t + 9.0)) - float(pick.t) - 0.55)
		drop = maxf(drop, hang)
	if drop > 0.0:
		grip = grip.lerp(body + Vector3(near * 0.22, -0.90, 0.16) * _reach(), drop)
		shaft = shaft.slerp(Vector3(near * 0.12, -0.62, 0.78).normalized(), drop)
		n = (n - shaft * n.dot(shaft)).normalized()
	var out := shaft.cross(n) * near
	var pole := Vector3(near * 0.9, -0.9, -0.35).lerp(Vector3(near * 0.9, 0.25, -0.35), _beat(u, -0.50, -0.32, 0.0, 0.10) if how == "over" else 0.0) if pair else Vector3(near * 0.35, -1.0, -0.35)
	f._hand(p, near, grip, (out * 0.85 + shaft * 0.45).normalized(), n, pole, "grip", "fist")
	p.prop = "racket"
	p.prop_at = grip
	p.prop_way = Basis(shaft.cross(n), shaft, n)
	# 不拿拍的手：等着的时候抬在身前；头顶球引拍的时候举起来指着球，打的时候收回肚子前头，身子才转得快
	var free: Vector3 = f._on_chest(Vector3(-near * 0.125 * H, -0.085 * H, 0.150 * H))
	var palm := Vector3(near * 0.4, -0.75, 0.2)
	var tips := Vector3(near * 0.30, 0.20, 0.90)
	var point := _beat(u, -0.55, -0.30, -0.20, -0.02) if how == "over" else 0.0
	if point > 0.0:
		free = free.lerp(_shoulder(-near) + Vector3(-near * 0.10, 0.62, 0.62) * _reach() + Vector3(shift.x, 0, z), point)
		tips = tips.lerp(Vector3(0, 0.80, 0.55), point)
		palm = palm.lerp(Vector3(near * 0.8, 0.0, 0.3), point)
	var reach_down := smoothstep(-0.55, -0.05, t - float(pick.t)) if not pick.is_empty() else 0.0
	var pinch := maxf(hold, bow * reach_down)
	if pinch > 0.0:
		var hand := _off_hand(near) + shift
		if bow > 0.0:
			var lie := _lie(near) + shift
			hand = hand.lerp(lie, bow)
		free = free.lerp(hand + Vector3(0, Gear.SKIRT * 0.75 * H, 0), pinch)
		tips = tips.lerp(Vector3(near * 0.35, -0.55, 0.75), pinch)
		palm = palm.lerp(Vector3(near * 0.5, -0.80, -0.3), pinch)
	f._hand(p, -near, free, tips, palm, Vector3(-near * 1.0, -0.7, -0.3), "pinch" if pinch > 0.5 else "palm", "pinch" if pinch > 0.5 else "soft")
	# 球归左边那位画，右边那位捏在手里的时候归右边
	var held: bool = book._holding(late, who)
	if held:
		ball = _off_hand(near).lerp(_lie(near), bow) + shift
		way = Vector3(0, -1, 0.05)
	if held or lead and not book._holding(late, 1 - who):
		p.pen_kind = "shuttle"
		p.pen_at = ball
		p.pen_way = Gear.along(way)
	# 眼睛追着球，仰头看高球
	var see: Vector3 = ball - f._on_head(Vector3(0, 0, 0.8))
	var high := clampf(atan2(see.y, maxf(Vector2(see.x, see.z).length(), 0.12 * H)), -0.9, 1.15)
	_neck(p, Vector3((-0.36 if pair else -0.55) * high, clampf(see.x / H, -0.5, 0.5) * 0.5 - (float(dir) * 0.42 if pair else 0.0), 0.0))
	p.look = Vector2(clampf(see.x * 1.2 / H, -0.45, 0.45), clampf(high * 0.7, -0.6, 0.5))
	# 脸
	var lost := 0.0
	var won := 0.0
	for q: Dictionary in book._shots:
		if q.get("miss", false):
			var v := t - float(q.t)
			if v > -0.1 and v < 3.0:
				if int(q.by) == who:
					lost = _beat(v, 0.0, 0.12, 0.7, 1.1)
					p.smile = 0.0
				else:
					won = _beat(v, 0.15, 0.4, 1.4, 1.9)
	p.smile = 0.28 + 0.22 * f.skill + 0.5 * won - 0.7 * lost
	p.open = 0.12 + 0.45 * lost + 0.35 * won + (0.35 * _beat(u, -0.06, 0.0, 0.10, 0.3) if how == "over" else 0.0)
	p.wide = 0.6 * lost
	p.happy = 0.7 * won
	p.brow_up = 0.5 * lost + 0.35 * maxf(high, 0.0)
	p.brow_knit = 0.45 * _beat(u, -0.30, -0.12, 0.0, 0.12) * (1.0 if how == "over" else 0.5)
	p.flush = 0.35
	if won > 0.0:                       # 对面没接着：攥着拳头往下一顿
		f._hand_over(p, -near, f._on_chest(Vector3(-near * 0.13 * H, (0.02 - 0.05 * _beat(fmod(t, 0.5), 0.0, 0.12, 0.2, 0.4)) * H, 0.13 * H)), Vector3(near * 0.2, 0.9, 0.2), Vector3(near * 0.6, 0.0, -0.8), Vector3(-near, -0.9, 0), "palm", "fist", won)


## who 这会儿手里捏着球
func _holding(t: float, who: int) -> bool:
	for i in _shots.size() - 1:
		var q: Dictionary = _shots[i]
		if q.how == "pick" and int(q.by) == who and t >= float(q.t) and t < float(_shots[i + 1].t) - 0.30:
			return true
	return false


func _neck(p: Dictionary, v: Vector3) -> void:
	f._add(p, "neck", v * 0.6)
	f._add(p, "head", v * 0.4)
