extends RefCounted
## 脸怎么活过来：两个人互相看着变脸，一个人待着时脸上也有事。stage3d 每帧 tick 一次，motion3d 把 f.regard 盖到姿势上。
##   两个人：对视、偷看叫人逮着、憋笑传染、吵完谁也不理谁又忍不住瞟一眼、一个难受另一个看着他
##   有来有往：他挥手、他乐了、他发火了，隔零点几秒另一个人脸上才有反应（自主反应再快也要三四百毫秒）
##   一个人：隔几秒走一下神，心情好坏、累不累各有一叠脸
## 脸和走向都在 faces3d.gd。只在自己这台上演着看，不走服务器，不影响数值

const Faces := preload("res://scripts/world3d/faces3d.gd")

## 两个人站着没事时演的：a 先起头的那个，b 另一个，各走哪段走向；w 五个岁数各有多常见
const PLAYS := {
	"gaze": {"a": "gaze", "b": "gaze", "late": 0.45, "w": {"childhood": 0.2, "teen": 1.0, "young": 2.2, "middle": 1.2, "old": 2.2}},
	"caught": {"a": "caught", "b": "notice", "late": 0.0, "w": {"childhood": 0.7, "teen": 2.6, "young": 1.4, "middle": 0.6, "old": 0.6}},
	"laugh": {"a": "hold_laugh", "b": "catch", "late": 0.0, "w": {"childhood": 2.6, "teen": 1.6, "young": 1.2, "middle": 0.7, "old": 0.7}},
	"cold": {"a": "cold", "b": "cold_too", "late": 0.0},
	"comfort": {"a": "comforted", "b": "comfort", "late": 0.5},
}
## 他演了这个动作，我脸上走哪一段
const ANSWER := {
	"wave": "greet", "joy": "share", "laugh": "share", "five": "share", "win": "share", "yes": "share", "good": "greet", "glad": "greet", "relief": "greet",
	"shy": "tease", "warm": "gaze", "mad": "scolded", "sad": "comfort", "bad": "comfort", "fail": "comfort", "miss": "comfort", "grief": "comfort", "worry": "comfort",
}
const THAW := ["wave", "joy", "laugh", "five", "shy", "warm"]      ## 闹着别扭的时候，这几样算给台阶下
const COLD := 26.0         ## 一场别扭最多闹多久（秒）

## 一个人待着：[脸, 多常见]；只在有的岁数才有的写在后头
const SOLO := {
	"good": [["soft", 2.0], ["smile", 2.0], ["beam", 1.2], ["giggle", 1.0], ["smug", 0.7], ["bright", 0.8]],
	"even": [["think", 1.6], ["wonder", 1.4], ["soft", 1.6], ["bored", 1.0, ["teen", "young", "middle"]], ["doubt", 0.5], ["miss_you", 1.6, ["middle", "old"]], ["pout", 0.7, ["childhood"]], ["wink", 0.4, ["childhood", "teen", "young"]], ["firm", 0.5]],
	"low": [["sad", 1.6], ["worry", 1.0], ["hurt", 1.0], ["hold_tears", 0.8], ["tired", 1.0]],
	"tired": [["sleepy", 2.0], ["tired", 2.0], ["bored", 0.8]],
}
const MOUTHY := ["eat", "talk", "sing", "zzz"]     ## 嘴正忙着的活，别去抢

var play := ""             ## 两个人这会儿演的那一出
var cold := 0.0            ## 别扭还剩几秒
var _t := 0.0
var _lead := "qing"        ## 谁先起头
var _wait := 2.5
var _last := ""
var _who := {}             ## role -> 这个人自己的一摊：{arc, t, w, wait, n, late}
var _rng := RandomNumberGenerator.new()


func _init(seed_ := 0) -> void:
	if seed_ != 0:
		_rng.seed = seed_
	else:
		_rng.randomize()


## 点名演一出（出片、测试用）
func ask(name: String, lead: String) -> void:
	play = name
	_lead = lead
	_t = 0.0
	if name == "cold":
		cold = COLD


func _mine(r: String) -> Dictionary:
	if not _who.has(r):
		_who[r] = {"arc": "", "face": "", "t": 0.0, "w": 0.0, "wait": _rng.randf_range(1.5, 5.0), "late": 0.0, "n": -1, "long": 0.0, "pair": false}
	return _who[r]


## near 两个人在跟前、都看得见；busy 正演着对手戏（那边自己有脸）
func tick(delta: float, q: Node3D, m: Node3D, near: bool, busy := false) -> void:
	var both := {"qing": q, "mei": m}
	cold = maxf(0.0, cold - delta) if near else 0.0
	for r: String in both:
		_hear(both[r], both["mei" if r == "qing" else "qing"], near)
	_pair(delta, q, m, near and not busy)
	for r: String in both:
		_one(delta, both[r], both["mei" if r == "qing" else "qing"], near, busy)


## 他刚起了一个动作：隔一小会儿，我这边脸上接
func _hear(f: Node3D, o: Node3D, near: bool) -> void:
	var me := _mine(f.role)
	if me.n == f.emote_n:
		return
	var first: bool = int(me.n) < 0
	me.n = f.emote_n
	if first or f.emote == "" or not near:
		return
	if f.emote == "mad":
		cold = COLD
		play = ""
		_wait = 4.5
	if not ANSWER.has(f.emote) or not _free(o):
		return
	var arc: String = ANSWER[f.emote]
	if cold > 0.0 and f.emote in THAW:
		arc = "thaw"
		cold = 0.0
	play = ""
	_wait = maxf(_wait, 6.0)
	_start(_mine(o.role), arc, o.stage, _rng.randf_range(0.30, 0.50) * float(Faces.AGE.get(o.stage, Faces.AGE.young).slow), true)


func _free(f: Node3D) -> bool:
	return f.visible and not f.asleep and f.emote == "" and f.muscles != null


func _start(me: Dictionary, arc: String, stage: String, late: float, pair: bool) -> void:
	me.arc = arc if Faces.ARCS.has(arc) else ""
	me.face = "" if Faces.ARCS.has(arc) else arc
	me.t = -late
	me.pair = pair
	me.long = Faces.length(arc, stage) + 0.8 if me.arc != "" else _rng.randf_range(1.8, 3.4) * float(Faces.AGE.get(stage, Faces.AGE.young).slow)


func _pair(delta: float, q: Node3D, m: Node3D, ok: bool) -> void:
	if not ok or not _free(q) or not _free(m) or q._runs or m._runs:
		if play != "":
			for r in ["qing", "mei"]:
				_mine(r).long = 0.0
		play = ""
		_wait = maxf(_wait, 1.6)
		return
	if play != "":
		if _t == 0.0:
			var d: Dictionary = PLAYS[play]
			for f: Node3D in [q, m]:
				var a: bool = f.role == _lead
				_start(_mine(f.role), d.a if a else d.b, f.stage, 0.0 if a else float(d.late), true)
		_t += delta
		if _t > maxf(float(_mine("qing").long), float(_mine("mei").long)):
			_last = play
			play = ""
			_wait = _rng.randf_range(0.4, 1.2) if cold > 0.0 else _rng.randf_range(4.0, 9.0)
		return
	if _mine("qing").pair or _mine("mei").pair:
		return      # 还在接刚才那个动作
	_wait -= delta
	if _wait > 0.0 or q.duo_t >= 0.0:
		return      # 都忙着手上的活：acting3d.gd 的 _glance 另有一出
	for f: Node3D in [q, m]:
		if f.loop == "" and not f.walking and not f._actor().resting:
			return      # 等手上的小动作做完
	_t = 0.0
	_lead = "qing" if _rng.randf() < 0.5 else "mei"
	if cold > 0.0:
		play = "cold"
		return
	for f: Node3D in [q, m]:
		if f.felt < -0.35:
			var o := m if f == q else q
			if o.felt > f.felt + 0.15:
				play = "comfort"
				_lead = f.role
				return
	play = _roll(PLAYS.keys().filter(func(k: String) -> bool: return PLAYS[k].has("w") and k != _last).map(func(k: String) -> Array: return [k, PLAYS[k].w.get(q.stage, 1.0)]), q.stage)


func _roll(pool: Array, stage: String) -> String:
	var sum := 0.0
	var fit: Array = []
	for e: Array in pool:
		if e.size() < 3 or stage in e[2]:
			sum += float(e[1])
			fit.append([e[0], sum])
	var at := _rng.randf() * sum
	for e: Array in fit:
		if at <= float(e[1]):
			return e[0]
	return ""


func _one(delta: float, f: Node3D, o: Node3D, near: bool, busy: bool) -> void:
	var me := _mine(f.role)
	var ok: bool = _free(f) and not busy and not f._runs and not f.loop in MOUTHY
	if me.arc == "" and me.face == "" and ok and play == "":
		me.wait -= delta
		if me.wait <= 0.0:
			var pool := "tired" if f.tired > 0.45 else ("good" if f.felt > 0.30 else ("low" if f.felt < -0.30 else "even"))
			_start(me, _roll(SOLO[pool], f.stage), f.stage, 0.0, false)
	me.t += delta
	var live: bool = ok and (me.arc != "" or me.face != "") and me.t >= 0.0 and me.t < me.long
	me.w = move_toward(float(me.w), 1.0 if live else 0.0, delta / (0.12 if live and me.pair else (0.28 if ok else 0.12)))
	if (me.arc != "" or me.face != "") and (not ok or me.t >= me.long) and me.w <= 0.0:
		me.arc = ""
		me.face = ""
		me.pair = false
		me.wait = _rng.randf_range(2.5, 6.5)
	if me.w <= 0.0 or me.arc == "" and me.face == "":
		f.regard = {}
		return
	var mix: Dictionary = Faces.at(me.arc, me.t, f.stage, f.role) if me.arc != "" else Faces.blend([[me.face, 1.0]], f.stage, f.role)
	var dir := 1
	if near:
		dir = 1 if o.position.x > f.position.x else -1
	elif int(f.position.x * 10.0) % 2 != 0:
		dir = -1
	var hands: bool = f.loop != ""
	f.regard = {"mix": mix, "w": smoothstep(0.0, 1.0, me.w), "dir": dir, "body": 0.35 if hands or f.walking else 1.0, "eyes": (1.0 if me.pair else 0.0) if hands else 1.0, "turn": 0.34 if me.pair else 0.12, "pair": me.pair}
