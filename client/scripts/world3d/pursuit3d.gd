extends RefCounted
## 一直做一件事：点一下就一直看书、弹琴、画画、跑圈、颠球，看上好几分钟也不腻（docs/MOTION.md「一直做一件事」）。
## 每一件都是两层：底下一层活不停（弹琴的手、翻书的手），上头隔几秒来一出花样（托腮、伸懒腰、弹错了甩甩手），花样按本事发牌：
## 生手慢、老看着手、常出错；熟手快、敢闭着眼、花样多。f.skill 是手上几分功夫（0 到 1），stage3d 喂。
## 名字挂在 daily3d.gd 的 LIVE 上，和别的日常走同一条路；家什在 gear3d.gd。
const Gear := preload("res://scripts/world3d/gear3d.gd")
const Rank := preload("res://scripts/world3d/rank3d.gd")
const Music := preload("res://scripts/world3d/music3d.gd")
const Birdie := preload("res://scripts/world3d/birdie3d.gd")
const Study := preload("res://scripts/world3d/study3d.gd")
const Chores := preload("res://scripts/world3d/chores3d.gd")
const Trades := preload("res://scripts/world3d/trades3d.gd")
const Leisure := preload("res://scripts/world3d/leisure3d.gd")
const Ink := preload("res://scripts/world3d/ink3d.gd")
const Ballroom := preload("res://scripts/world3d/ballroom3d.gd")
const Pad := preload("res://scripts/world3d/pad3d.gd")
const Curtain := preload("res://scripts/world3d/curtain3d.gd")
const ALL := ["pore", "strum", "keys", "draw", "laps", "juggle", "dribble", "rally", "birdie", "sing", "lead", "score", "huqin", "recite", "chalk", "tell", "lab", "pen", "mural", "wok", "dough", "soup", "garden", "prune", "repot", "mason", "filing", "till", "books", "ward", "board", "lens", "tray", "waltz", "sway", "ink", "water", "pad", "show"]

## 花样：名字 → [几秒, 生手多常来, 熟手多常来]。加一出：这儿写一行，再在那件事里写 `"名字":` 怎么摆
const DECK := {
	"pore": {"chin": [5.4, 1.0, 1.2], "laugh": [3.8, 0.7, 1.0], "finger": [5.0, 1.6, 0.2], "stretch": [4.8, 0.9, 0.7], "doze": [7.0, 1.0, 0.1], "hug": [4.6, 0.4, 0.9], "sip": [4.6, 0.7, 0.9]},
	"strum": {"flub": [3.6, 2.0, 0.1], "tune": [5.2, 1.0, 0.6], "solo": [6.4, 0.0, 1.6], "sing": [7.0, 0.5, 1.6], "peek": [4.2, 0.4, 1.0]},
	"keys": {"flub": [3.4, 2.0, 0.1], "run": [4.4, 0.4, 1.6], "page": [2.8, 1.0, 0.8], "drift": [5.6, 0.0, 1.5], "peek": [3.8, 0.5, 0.9]},
	"draw": {"measure": [4.6, 0.8, 1.3], "lean": [4.8, 1.0, 1.0], "dip": [3.4, 1.4, 1.6], "smudge": [3.2, 1.2, 0.5]},
	"laps": {"pant": [5.6, 1.6, 0.5], "calf": [5.4, 0.8, 1.2], "wipe": [3.8, 1.0, 1.0], "arms": [4.6, 0.6, 1.2]},
	"juggle": {},
	"birdie": {},
	"waltz": {},
	"sway": {},
	"show": {},
	"pad": {"miss": [3.4, 1.8, 0.2], "combo": [3.6, 0.1, 1.7], "wipe": [2.8, 0.9, 0.8]},
	"dribble": {"cross": [5.0, 0.4, 1.6], "low": [4.4, 0.5, 1.3], "spin": [5.6, 0.1, 1.2], "wipe": [4.2, 1.4, 0.6], "slip": [3.2, 1.6, 0.1], "shoot": [5.7, 0.7, 1.9]},
	"rally": {"serve": [3.0, 1.0, 1.2], "bounce": [4.6, 1.2, 0.9], "wipe": [3.6, 0.8, 0.8], "miss": [3.8, 2.0, 0.1], "smash": [2.6, 0.0, 1.6]},
	"sing": {"crack": [3.4, 1.8, 0.1], "learn": [3.8, 1.4, 0.4], "ear": [4.6, 1.0, 0.7], "high": [5.2, 0.0, 1.6], "bow": [4.0, 0.2, 0.8]},
	"lead": {"hush": [4.0, 1.0, 1.0], "swell": [4.2, 1.0, 1.2], "cutoff": [3.8, 1.0, 1.0]},
	"score": {"hum": [5.4, 1.0, 1.3], "strike": [4.4, 1.6, 0.6], "count": [4.0, 1.0, 0.9], "aha": [5.2, 0.4, 1.4]},
	"huqin": {"flub": [3.4, 2.0, 0.1], "train": [5.2, 0.0, 1.0], "deep": [6.0, 0.0, 1.6]},
	"recite": {"stuck": [5.2, 2.0, 0.2], "fluent": [5.6, 0.0, 1.6], "count": [4.4, 0.8, 1.0], "air": [4.4, 0.8, 0.8]},
	"chalk": {"ask": [5.0, 0.8, 1.3], "dust": [4.0, 1.0, 0.8], "stuck": [4.8, 1.8, 0.2], "knock": [3.2, 0.6, 1.2], "flip": [3.4, 0.0, 1.2]},
	"tell": {"hush": [4.2, 0.8, 1.3], "bang": [4.0, 0.4, 1.3], "stroke": [4.0, 0.6, 1.0]},
	"lab": {"over": [4.6, 1.8, 0.1], "bright": [4.0, 0.4, 1.4], "wipe": [3.2, 1.0, 0.8], "peer": [4.4, 0.9, 1.0]},
	"pen": {"flow": [5.2, 0.3, 1.5], "strike": [4.0, 1.8, 0.5], "rub": [4.4, 0.9, 0.8], "stretch": [4.4, 0.8, 0.8], "refer": [4.0, 1.4, 0.7]},
	"mural": {"lean": [4.6, 1.0, 1.0], "measure": [4.2, 0.6, 1.3], "smudge": [3.2, 1.3, 0.6]},
	"wok": {"show": [4.0, 0.0, 1.8], "hurt": [4.4, 1.8, 0.1], "sting": [4.2, 1.3, 0.6], "salt": [4.0, 0.7, 1.2], "wipe": [3.2, 0.9, 0.9]},
	"dough": {"poke": [3.8, 0.8, 1.2], "slap": [4.0, 0.1, 1.5], "flour": [4.4, 1.3, 0.7], "sticky": [4.2, 1.8, 0.0], "wipe": [3.2, 0.9, 0.8]},
	"soup": {"sniff": [4.2, 1.0, 1.3], "hurt": [4.4, 1.6, 0.1], "salt": [4.0, 0.8, 1.2], "yawn": [4.0, 1.0, 0.7]},
	"garden": {"smell": [4.2, 1.0, 1.1], "bug": [4.2, 1.4, 0.5], "droop": [4.4, 1.2, 0.5], "chat": [4.6, 0.5, 1.4], "smear": [3.0, 1.2, 0.7]},
	"prune": {"smell": [4.2, 1.0, 1.1], "bug": [4.2, 1.2, 0.6], "chat": [4.6, 0.6, 1.3], "smear": [3.0, 1.0, 0.7]},
	"repot": {"bug": [4.2, 1.2, 0.8], "droop": [4.4, 1.3, 0.6], "chat": [4.6, 0.6, 1.3], "smear": [3.0, 1.4, 0.9]},
	"mason": {"sight": [4.6, 0.8, 1.3], "flip": [4.2, 0.0, 1.6], "plop": [4.0, 1.8, 0.1], "wipe": [3.2, 1.0, 0.8], "back": [4.2, 0.9, 0.9]},
	"filing": {"show": [4.4, 0.3, 1.5], "hurt": [4.2, 1.7, 0.1], "sore": [4.0, 1.2, 0.7], "wipe": [3.2, 0.9, 0.8], "back": [4.2, 0.8, 0.8]},
	"till": {"lost": [4.6, 1.8, 0.1], "fast": [4.2, 0.0, 1.7], "count": [5.0, 0.8, 1.3], "dust": [3.8, 1.0, 0.8], "tired": [4.2, 0.8, 0.6]},
	"books": {"lost": [4.6, 1.8, 0.2], "fast": [4.2, 0.0, 1.7], "dust": [3.8, 0.8, 0.7], "tired": [4.2, 1.0, 0.8]},
	"ward": {"watch": [3.2, 0.9, 1.0], "neck": [4.2, 1.0, 1.0], "yawn": [4.0, 1.2, 0.7], "kind": [4.2, 0.6, 1.5]},
	"board": {"sip": [4.6, 0.9, 1.1], "scratch": [3.4, 1.6, 0.3], "drum": [3.6, 0.4, 1.3], "lean": [3.4, 0.9, 0.8], "count": [4.4, 0.8, 1.3]},
	"lens": {"frame": [4.6, 0.9, 1.2], "clean": [4.6, 0.8, 1.1], "sun": [4.4, 0.8, 1.2], "wave": [4.6, 1.0, 1.0]},
	"ink": {"blot": [4.2, 1.7, 0.1], "sleeve": [3.4, 0.9, 1.0], "breathe": [4.4, 0.1, 1.6], "back": [4.2, 0.9, 0.7]},
	"water": {"nod": [4.4, 0.6, 1.4], "shake": [4.2, 1.5, 0.4]},
	"tray": {"nose": [3.4, 1.5, 0.6], "count": [4.4, 1.1, 1.0], "back": [4.2, 0.8, 0.8]},
}
## 两出花样中间踏实干几秒：[最短, 最长]
const WORK := {"pore": [6.0, 11.0], "strum": [6.0, 11.0], "keys": [6.0, 10.0], "draw": [5.0, 10.0], "laps": [9.0, 15.0], "dribble": [4.0, 7.5], "rally": [5.0, 9.0],
	"sing": [9.0, 16.0], "lead": [9.0, 15.0], "score": [5.0, 9.0], "huqin": [8.0, 14.0],
	"recite": [6.0, 11.0], "chalk": [8.0, 14.0], "tell": [7.0, 12.0], "lab": [8.0, 14.0], "pen": [7.0, 12.0], "mural": [8.0, 14.0],
	"wok": [7.0, 12.0], "dough": [7.0, 12.0], "soup": [7.0, 12.0], "garden": [7.0, 13.0], "prune": [7.0, 13.0], "repot": [7.0, 13.0],
	"mason": [9.0, 15.0], "filing": [8.0, 13.0], "till": [8.0, 13.0], "books": [8.0, 13.0], "ward": [8.0, 14.0],
	"board": [6.0, 11.0], "lens": [9.0, 16.0], "tray": [9.0, 15.0], "ink": [9.0, 15.0], "water": [10.0, 17.0], "pad": [6.0, 11.0]}

var f: Node3D
var music: Music
var birdie: Birdie
var study: Study
var chores: Chores
var trades: Trades
var leisure: Leisure
var ballroom: Ballroom
var pad: Pad
var curtain: Curtain
var ink: Ink
var _plan := {}          ## 哪件事 → 排好的花样 [[从第几秒, 几秒, 名字], …]，只留眼前这几出
var _dice := RandomNumberGenerator.new()
var _bag := {}           ## 哪件事 → 刚演过的两出
var _hits: Array = []    ## 颠球：一脚一脚排好的 {t, sg, by, at, len}


func _init(figure: Node3D) -> void:
	f = figure
	music = Music.new(figure, self)
	birdie = Birdie.new(figure)
	study = Study.new(figure, self)
	chores = Chores.new(figure, self)
	trades = Trades.new(figure, self)
	leisure = Leisure.new(figure, self)
	ballroom = Ballroom.new(figure, self)
	pad = Pad.new(figure, self)
	curtain = Curtain.new(figure, self)
	ink = Ink.new(figure, self)


func play(p: Dictionary, what: String, t: float, dir: int) -> void:
	if what in Music.ALL:
		music.play(p, what, t, dir)
		return
	if what in Study.ALL:
		study.play(p, what, t, dir)
		return
	if what in Chores.ALL:
		chores.play(p, what, t, dir)
		return
	if what in Trades.ALL:
		trades.play(p, what, t, dir)
		return
	if what in Leisure.ALL:
		leisure.play(p, what, t, dir)
		return
	if what in Ink.ALL:
		ink.play(p, what, t, dir)
		return
	if what in Ballroom.ALL:
		ballroom.play(p, what, t, dir)
		return
	if what in Pad.ALL:
		pad.play(p, t, dir)
		return
	if what in Curtain.ALL:
		curtain.play(p, t, dir)
		return
	if what == "birdie":
		birdie.play(p, t, dir)
		return
	call("_" + what, p, t, dir)


static func _beat(u: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, u) * (1.0 - smoothstep(c, d, u))


func _girl() -> bool:
	return f.role == "mei" or bool(f.look.get("girl", false))


func _kid() -> bool:
	return f.stage == "childhood"


func _old() -> bool:
	return f.stage == "old"


func _add(p: Dictionary, k: String, v: Vector3) -> void:
	f._add(p, k, v)


## 只看一出（单测、出图用）：从这会儿起就演它
func only(what: String, trick: String) -> void:
	_plan[what] = [[f.loop_t, float(DECK[what][trick][0]), trick]]


## 这会儿轮到哪一出：{name, u 演到第几秒, len, e 几分（起手和收手各六成秒）}；没轮到就是空名字
func _now(what: String, t: float) -> Dictionary:
	var list: Array = _plan.get(what, [])
	if list.is_empty() or t < float(list[0][0]) - 60.0 or t > float(list[-1][0]) + 120.0:
		_dice.seed = hash("%s%s%s%.2f" % [f.role, f.stage, what, f._seed])
		_bag.erase(what)
		list = [[t + 1.5 + _dice.randf() * 3.0] + _deal(what)] if t > 1.0 else [[3.0 + _dice.randf() * 3.0] + _deal(what)]
		_plan[what] = list
	while float(list[-1][0]) + float(list[-1][1]) < t:
		var gap: Array = WORK[what] if not _aims(what) else [0.9, 2.2]
		list.append([float(list[-1][0]) + float(list[-1][1]) + _dice.randf_range(gap[0], gap[1])] + _deal(what))
		if list.size() > 3:
			list.pop_front()
	for q: Array in list:
		var u := t - float(q[0])
		if u >= 0.0 and u < float(q[1]):
			return {"name": q[2], "u": u, "len": q[1], "e": smoothstep(0.0, 0.60, u) * (1.0 - smoothstep(float(q[1]) - 0.65, float(q[1]), u))}
	return {"name": "", "u": 0.0, "len": 1.0, "e": 0.0}


## 发一张：按本事加权抽，刚演过的两出不抽。以前是一轮里每出都发一遍再洗，生手和熟手演的花样就差不多了
func _deal(what: String) -> Array:
	if _aims(what) and _dice.randf() < 0.8:
		return [float(DECK[what].shoot[0]), "shoot"]
	var deck: Dictionary = DECK[what]
	var can: Array = deck.keys().filter(func(n: String) -> bool: return _suits(what, n) and _odds(deck[n]) > 0.05)
	var last: Array = _bag.get(what, [])
	last = last.slice(maxi(0, last.size() - mini(2, can.size() - 1)))
	var left: Array = can.filter(func(n: String) -> bool: return not n in last)
	var sum := 0.0
	for n: String in left:
		sum += _odds(deck[n])
	var at := _dice.randf() * sum
	var got: String = left[-1]
	for n: String in left:
		at -= _odds(deck[n])
		if at <= 0.0:
			got = n
			break
	_bag[what] = last + [got]
	return [float(deck[got][0]), got]


## 来练投篮的（做法 id 在 content/pursuits/sport.yaml）：拍一两下就投，五回里投四回；站着投的两只脚不离地
const AIM := ["sp_bk_shoot", "sp_bk_old"]

func _aims(what: String) -> bool:
	return what == "dribble" and str(f.way) in AIM


func _odds(row: Array) -> float:
	return lerpf(float(row[1]), float(row[2]), clampf(f.skill, 0.0, 1.0))


func _suits(what: String, n: String) -> bool:
	if what == "huqin":
		return n != "deep" or not _kid()
	match n:
		"hug":
			return _girl() and not _old()
		"sip":
			return f.place.has("seat") and not _kid()
		"finger":
			return _kid() or f.stage in ["teen", "old"]
		"spin":
			return f.stage in ["teen", "young"]
		"cross", "low":
			return not _old()
		"shoot":
			return str(f.way) != "sp_bk_drib"       # 来练拍球的，不投
		"calf":
			return not (f.hem != null and float(f.hem.thick) > 0.0)
	return what != ""


## 手从正干着的活上挪到 at，挪 e 分
func _to(p: Dictionary, sg: float, e: float, at: Vector3, fingers: Vector3, palm: Vector3, pole: Vector3, point := "palm", grip := "relax") -> void:
	if e > 0.004:
		f._hand_over(p, sg, at, fingers, palm, pole, point, grip, e)


## 够不着就把身子放低：上一帧手离该碰的地方还差多少，就慢慢多蹲（坐着是多弯腰）一点，够着了再慢慢起来。
## 家什摆多高是照一般人的胳膊定的，胳膊短的、腿长的靠这个补上。动作函数收尾时叫一声，t 用这件事自己的秒数
var _sag := {"t": 0.0, "low": 0.0}

func _stoop(p: Dictionary, t: float, sit := false) -> void:
	var H: float = f.height
	var dt := t - float(_sag.t)
	_sag.t = t
	if dt < 0.0 or dt > 0.5:
		_sag.low = 0.0
		return
	var miss := 0.0
	for n: String in ["l", "r"]:
		if float(f._pose.get("w_" + n, 0.0)) > 0.9 and f._pose.has("ik_at_" + n):
			var hand: Transform3D = f._rel(f.j["hand_" + n])
			if hand.origin.distance_to(f._rel(f.j["sh_" + n]).origin) > 0.965 * (float(f._spec.upper) + float(f._spec.fore)):      # 胳膊伸直了还差的才算，手腕别着的不算
				miss = maxf(miss, (hand * (f._pose["ik_of_" + n] as Vector3)).distance_to(f._pose["ik_at_" + n]) / H)
	var go := (miss - 0.004) * 7.0 if miss > 0.004 else -0.012
	_sag.low = clampf(float(_sag.low) + go * dt, 0.0, 0.085)
	if sit:
		f._bend(p, 2.6 * float(_sag.low), 0.0, 0.0, -0.3)
	else:
		f._dip(p, float(_sag.low) * H)


func _lap(p: Dictionary) -> float:
	return float(p.y) + float(f._hip_y) + float(f._spec.leg_r) * 1.08


func _seated(p: Dictionary) -> void:
	f._pose_sit(p, false)


func _lips() -> Vector3:
	return f._on_head(Vector3(0, -0.98 if f._fit.get("flat", false) else -0.86, 1.36))


func _to_chin(p: Dictionary, sg: float, e: float) -> void:
	_to(p, sg, e, f._on_head(Vector3(sg * 0.40, -1.00, 0.66)), Vector3(-sg * 0.10, 0.95, 0.10), Vector3(-sg * 0.55, 0.35, -0.75), Vector3(sg * 0.55, -1.0, 0.45), "palm", "drape")


# ======================================================================
# 看书：两手捧着，眼睛一行行扫，隔几秒翻一页（那一页真的翻过去）
# ======================================================================

func _pore(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var s: Dictionary = f._spec
	var fd := float(dir)
	var now := _now("pore", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	var desk: bool = f.place.has("seat") and f.place.has("table")
	if f.place.has("seat"):
		_seated(p)
	else:
		# 站久了倒腿：八九秒慢慢换一条
		var w := sin(t * 0.36)
		f._stand(p, clampf(w * 1.7, -0.85, 0.85), -fd)
	p.yaw = f._facing(dir * deg_to_rad(30.0))
	var breath := sin(t * 1.45)
	f._bend(p, (0.20 if desk else 0.13) + 0.010 * breath, 0.025 * sin(t * 0.31), 0.022 * sin(t * 0.23 + 1.0), 0.0)
	_add(p, "neck", Vector3(0.24 + 0.03 * sin(t * 0.52), -fd * 0.05, 0.035 * sin(t * 0.41)))
	var raw := Rank.raw(f.skill)
	var sure := Rank.sure(f.skill)
	Rank.bearing(f, p, 1.0 + (0.0 if desk else 0.45) * raw)
	var wd: float = float(s.hr) * (0.86 + 0.06 * raw)
	var far := (lerpf(0.25, 0.215, sure) if _old() else 0.215)        # 老花眼，书端得远
	var at: Vector3 = f._on_chest(Vector3(0, -float(s.torso) * 0.10, far * H))
	at += Vector3(0.022 * sure, 0.050 * raw - 0.012 * sure, -0.045 * raw - 0.030 * sure) * H * (0.0 if desk else 1.0)      # 生手把书举到鼻子跟前
	var tilt := 0.80 - 0.45 * raw
	if desk:
		var k := maxf(f.scale.x, 0.01)
		at = Vector3(0, float(f.place.table) / k + 0.058 * H, maxf(float(f.place.get("edge", 0.2)) / k + 0.060 * H, 0.20 * H))
		tilt = 0.72 - 0.30 * raw
		p.own_pile_read = Transform3D(Basis(Vector3.UP, 0.25), Vector3(-0.225 * H, float(f.place.table) / k + 0.002, at.z + 0.060 * H))
	# 翻页：读得快的五秒多，生手八九秒。每一页长短不一样
	var T := lerpf(8.6, 5.6, f.skill)
	var page := int(floorf(t / T))
	var v := fmod(t, T) + 0.7 * sin(page * 2.4)
	var busy := 1.0 if e > 0.02 else 0.0
	var lift := _beat(v, T - 2.0, T - 1.55, T - 0.95, T - 0.55) * (1.0 - busy)
	var over := smoothstep(T - 1.50, T - 0.98, v)
	var hug := e if what == "hug" else 0.0
	var low := 0.0
	if what == "stretch":
		low = e
	elif what in ["chin", "sip"]:
		low = 0.35 * e
	if not desk:
		at += Vector3(0, -0.055 * low, -0.035 * low) * H
	at = at.lerp(f._on_chest(Vector3(0, 0.012 * H, 0.112 * H)), hug)
	var rot := Vector3(lerpf(tilt, 0.05, hug), 0, 0)
	for sg: float in [1.0, -1.0]:
		f._hand(p, sg, at + Vector3(sg * wd, -0.028 * H, 0.0), Vector3(-sg * 0.45, 0.55, 0.70), Vector3(-sg * 0.35, 0.80, -0.50), Vector3(sg * 0.8, -1.0, -0.1), "palm", "cup")
	if not desk and sure > 0.02:
		# 高手一只手托着就看，另一只手插在兜里，翻页才拿出来
		f._hand(p, 1.0, at + Vector3(0.012 * H, -0.050 * H, 0.012 * H), Vector3(-0.75, 0.35, 0.55), Vector3(0.0, 0.85, -0.50), Vector3(0.8, -1.0, -0.1), "palm", "cup")
		if e < 0.02 and lift < 0.02:
			f._pocket(p, -1.0)
	if lift > 0.01:
		_to(p, -1.0, lift, at + Vector3(lerpf(-wd, wd * 0.55, over), 0.02 * H + 0.05 * H * sin(over * PI), -0.02 * H), Vector3(0.45, 0.35, 0.80), Vector3(0.35, -0.75, 0.2), Vector3(-0.8, -1.0, -0.1), "pinch", "pinch")
	p.leaf = over if lift > 0.35 and over > 0.01 and over < 0.99 else -1.0
	p.prop = "book"
	p.prop_at = at
	p.prop_rot = rot
	p.look = Vector2(0.22 - 0.44 * fmod(t * lerpf(0.40, 0.62, f.skill), 1.0), -0.62)
	p.smile = 0.30
	p.brow_up = 0.16
	# 念出声：小孩和生手嘴里嘟囔
	var mutter := (1.0 if _kid() else 0.45) * smoothstep(0.55, 0.2, f.skill) * _beat(fmod(t, 9.0), 1.0, 1.4, 5.0, 5.6)
	p.open = 0.22 * mutter * maxf(0.0, sin(t * 9.0) + 0.3 * sin(t * 14.3))
	p.brow_knit = -0.10 + 0.24 * _beat(fmod(t, 13.0), 7.0, 7.8, 10.5, 11.5) * (1.0 - f.skill * 0.6)
	match what:
		"chin":
			# 看到要紧处停下来想：托着腮，眼睛从书上抬起来望着远处，一下想通了点点头
			_to_chin(p, -1.0, e)
			var up := _beat(u, 0.9, 1.7, 3.5, 4.2)
			_add(p, "neck", Vector3(-0.26 * up, fd * 0.24 * up, fd * 0.06 * up))
			_add(p, "neck", Vector3(0.09 * _beat(u, 3.7, 3.9, 4.0, 4.3), 0, 0))
			p.look = (p.look as Vector2).lerp(Vector2(fd * 0.35, 0.34), up)
			p.brow_up = 0.35 * up
			p.brow_knit = 0.25 * _beat(u, 1.2, 1.8, 2.8, 3.3)
			p.smile = 0.18 + 0.30 * _beat(u, 3.5, 3.8, 4.6, 5.2)
		"laugh":
			# 看乐了：先憋着，肩膀一抖一抖，憋不住笑出来
			var ha := _beat(u, 1.0, 1.35, 2.7, 3.3)
			var shake := sin(t * 21.0) * _beat(u, 0.7, 1.1, 2.6, 3.1)
			f._bend(p, 0.10 * ha + 0.018 * shake, 0.0, 0.0, 0.3)
			_add(p, "cl_l", Vector3(0, 0, 0.05 * maxf(0.0, shake)))
			_add(p, "cl_r", Vector3(0, 0, -0.05 * maxf(0.0, shake)))
			_add(p, "neck", Vector3(-0.14 * ha, 0.0, fd * 0.08 * ha))
			if _girl():
				_to(p, -1.0, ha, _lips() + Vector3(-0.012, -0.004, 0.022) * H, Vector3(0.80, 0.45, 0.05), Vector3(0.10, 0.05, -1.0), Vector3(-0.8, -1.0, 0.1), "palm", "soft")
			p.smile = lerpf(0.20, 1.0, maxf(ha, 0.5 * e))
			p.happy = 0.95 * ha
			p.open = 0.55 * ha * (0.6 + 0.4 * absf(shake))
			p.press = 0.6 * _beat(u, 0.2, 0.5, 0.9, 1.1)
		"finger":
			# 拿指头点着字，一行行往下念
			var row := fmod(u, 1.5) / 1.5
			var x := smoothstep(0.0, 0.80, row) - smoothstep(0.84, 1.0, row)
			var y := 0.045 - 0.018 * floorf(u / 1.5)
			_to(p, -1.0, e, at + Basis.from_euler(rot) * Vector3(lerpf(wd * 0.75, -wd * 0.55, x), y * H, -0.012 * H), Vector3(0.30, -0.05, 0.95), Vector3(0.10, -0.95, 0.1), Vector3(-1.0, -0.7, -0.2), "tips", "point")
			p.look = Vector2(0.22 - 0.44 * x, -0.66)
			p.open = maxf(float(p.open), 0.20 * e * maxf(0.0, sin(t * 10.0)))
		"stretch":
			# 看久了：书搁低，一只胳膊举过头顶抻一抻，打个哈欠，再揉揉脖子
			var top := _beat(u, 0.5, 1.3, 2.6, 3.3)
			var rub := _beat(u, 2.7, 3.3, 4.0, 4.7)
			_to(p, -1.0, top, f._on_head(Vector3(-1.15, 1.55, 0.05)), Vector3(0.35, 0.92, -0.10), Vector3(0.1, 0.1, 1.0), Vector3(-1.0, -0.2, 0.6), "palm", "fist")
			_to(p, -1.0, rub, f._on_head(Vector3(-0.80, -0.95, -0.30)), Vector3(0.70, 0.25, -0.55), Vector3(0.45, 0.0, 0.85), Vector3(-0.75, -0.75, 0.75), "palm", "drape")
			f._bend(p, -0.30 * top - 0.06 * rub, 0.0, -0.10 * top, 0.2)
			_add(p, "neck", Vector3(-0.20 * top, 0.0, 0.22 * rub + 0.08 * rub * sin(u * 6.0)))
			p.open = 0.85 * _beat(u, 0.9, 1.4, 2.2, 2.8)
			p.blink = 0.95 * _beat(u, 1.0, 1.4, 2.4, 3.0)
			p.brow_up = 0.4 * top
			p.look = (p.look as Vector2).lerp(Vector2(0, 0.05), e)
		"doze":
			# 看困了：头一点一点往下掉，猛地惊醒，甩甩头，偷偷看看四下
			var c := smoothstep(0.4, 1.6, u) * 0.12 + smoothstep(1.8, 2.8, u) * 0.12 + smoothstep(3.0, 4.2, u) * 0.18
			var jolt := smoothstep(4.25, 4.40, u)
			c *= 1.0 - jolt
			var shake := _beat(u, 4.9, 5.1, 5.6, 5.9) * sin(u * 26.0)
			_add(p, "neck", Vector3(c - 0.30 * _beat(u, 4.25, 4.4, 4.9, 5.4), 0.16 * shake + fd * 0.30 * _beat(u, 5.8, 6.1, 6.3, 6.7), 0.10 * c))
			f._bend(p, 0.35 * c - 0.05 * _beat(u, 4.25, 4.4, 4.9, 5.4), 0, 0, 0.0)
			p.blink = maxf(smoothstep(0.6, 2.6, u) * (1.0 - jolt), 0.0)
			p.wide = 0.8 * _beat(u, 4.25, 4.35, 4.9, 5.3)
			p.open = 0.18 * smoothstep(2.0, 3.6, u) * (1.0 - jolt)
			p.brow_up = 0.6 * _beat(u, 4.25, 4.4, 5.0, 5.6)
			p.flush = 0.5 * _beat(u, 5.4, 5.9, 6.4, 7.0)
			p.look = Vector2(0.0, -0.60).lerp(Vector2(fd * 0.6, 0.0), _beat(u, 5.7, 5.9, 6.3, 6.6))
		"hug":
			# 看到心坎里去了：把书搂在胸口，望着天笑
			for sg: float in [1.0, -1.0]:
				_to(p, sg, e, at + Vector3(-sg * 0.018, 0.018 * sg - 0.004, 0.018) * H, Vector3(-sg * 0.92, 0.30, 0.15), Vector3(0, 0.05, -1.0), Vector3(sg * 0.9, -1.0, 0.1), "palm", "drape")
			_add(p, "neck", Vector3(-0.38 * e, fd * 0.14 * e, 0.16 * e * sin(u * 1.4)))
			f._bend(p, -0.10 * e, 0, 0.05 * e * sin(u * 1.4), 0.3)
			p.look = (p.look as Vector2).lerp(Vector2(fd * 0.10, 0.45), e)
			p.smile = lerpf(0.2, 0.85, e)
			p.happy = 0.8 * _beat(u, 1.6, 2.0, 3.0, 3.5)
			p.flush = 0.55 * e
		"sip":
			_sip(p, u, float(now.len), Vector3(-1.4 * float(s.hip_half) * 1.25, (at.y - 0.02 * H) if desk else _lap(p), 0.21 * H))


## 端起杯子喝一口再放下。at 是杯子平常搁哪
func _sip(p: Dictionary, u: float, n: float, at: Vector3) -> void:
	var H: float = f.height
	var reach := smoothstep(0.0, 0.7, u) * (1.0 - smoothstep(n - 0.7, n, u))
	var up := _beat(u, 0.7, 1.35, 2.7, 3.4)
	var tip := _beat(u, 1.3, 1.6, 2.4, 2.75)
	var cup := at.lerp(_lips() + Vector3(0, -0.020, 0.012) * H, up)
	_to(p, -1.0, reach, cup + Vector3(-0.026, 0.0, 0.0) * H, Vector3(0.45, 0.35, 0.80), Vector3(0.95, 0.10, -0.1), Vector3(-1.0, -1.0, 0.0), "palm", "cup")
	if u > 0.62 and u < n - 0.62:
		p.tool = "cup"
		p.stick_at = cup
		p.stick_tip = cup + Vector3(0, -1, 0).rotated(Vector3.RIGHT, -0.55 * tip) * 0.1
	_add(p, "neck", Vector3(-0.16 * up - 0.08 * tip, 0, 0))
	p.blink = 0.85 * tip
	p.look = (p.look as Vector2).lerp(Vector2(0, -0.2), up)
	p.smile = 0.2 + 0.45 * _beat(u, 2.7, 3.1, n - 0.8, n)


# ======================================================================
# 弹吉他：琴搁在右腿上，右手一上一下扫弦，左手换和弦，脚底下打着拍子
# ======================================================================

const CHORDS := [0.86, 0.62, 0.78, 0.45, 0.86, 0.70, 0.52, 0.62]     ## 左手按在琴颈哪一处（0 靠琴身，1 靠琴枕）

func _strum(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var fd := float(dir)
	var now := _now("strum", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	_seated(p)
	p.yaw = f._facing(dir * deg_to_rad(24.0))
	var bps := lerpf(1.15, 1.62, f.skill) * (0.82 if _old() else 1.0)
	var b := t * bps
	var bar := int(floorf(b / 4.0))
	var in_bar := fposmod(b, 4.0)
	var pulse := exp(-3.2 * fposmod(b, 1.0))
	var groove := lerpf(0.35, 1.0, f.skill)
	var quiet := maxf(e if what in ["flub", "tune"] else 0.0, 0.0)
	var raw := Rank.raw(f.skill)
	var sure := Rank.sure(f.skill)
	f._bend(p, 0.13 + 0.030 * pulse * groove, -0.05 + 0.035 * sin(b * PI * 0.5) * groove, 0.030 * sin(b * PI * 0.5) * groove, 0.0)
	Rank.bearing(f, p, 1.0)
	# 琴：腰卡在右腿上，琴颈往左上挑、往前让一点，琴面略朝上
	var at := Vector3(-0.040 * H, _lap(p) + 0.098 * H, 0.150 * H)
	# 生手把琴放平了、往上翻着，好看见左手按哪；熟手琴颈挑得高，琴面立着
	at += Vector3(0.0, -0.006 * raw + 0.012 * sure, 0.012 * raw) * H
	var rot := Vector3(-0.14 - 0.24 * raw + 0.06 * sure, -0.30, -1.16 - 0.20 * raw * (1.0 - (e if what == "tune" else 0.0)) + 0.22 * sure + 0.02 * sin(b * PI * 0.5) * groove)
	var g := Basis.from_euler(rot)
	p.prop = "guitar"
	p.prop_at = at
	p.prop_rot = rot
	if sure > 0.5:
		var top: Vector3 = f._on_chest(f.j.sh_l.position + f.j.cl_l.position + Vector3(-0.034, 0.026, 0.004) * H)
		p.own_strap = [top, at + g * (Vector3(0.016, Gear.JOINT - 0.004, 0.0) * H), Vector3(0.25, 0.25, 1.0)]
	# 右手：正拍往下，反拍往上；哪几下是空扫，一小节一个花样
	var sweep := cos(b * TAU)
	var ghost: float = [1.0, 0.35, 1.0, 1.0, 0.35, 1.0, 1.0, 1.0][int(floorf(b * 2.0)) % 8]
	var pick := at + g * (Vector3(0.0 - 0.036 * sweep * lerpf(0.75, 1.0, f.skill), Gear.HOLE - 0.030, Gear.FACE + lerpf(0.028, 0.014, ghost)) * H)
	f._hand(p, -1.0, pick, Vector3(0.72, -0.52, 0.10 + 0.10 * sweep), Vector3(0.10, -0.10, -1.0), Vector3(-1.0, 0.05, 0.10), "tips", "tap")
	# 左手：换和弦那一下快快挪过去；拇指在琴颈后头，四根手指从前头按下来
	var a: float = CHORDS[(bar * 2 + int(in_bar >= 2.0)) % 8]
	var nxt: float = CHORDS[(bar * 2 + int(in_bar >= 2.0) + 1) % 8]
	var shift := smoothstep(lerpf(0.55, 0.80, f.skill), 1.0, fposmod(b, 2.0) - 1.0)
	var pos := lerpf(a, nxt, shift)
	var solo := e if what == "solo" else 0.0
	pos = lerpf(pos, 0.30 + 0.22 * sin(u * 2.3) + 0.06 * signf(sin(u * 5.1)), solo)
	var fret := _fret(at, g, pos)
	f._hand(p, 1.0, fret + g * Vector3(0, 0, 0.012 * H * sin(shift * PI)), Vector3(-0.30, 0.88, 0.30), Vector3(-0.25, 0.10, -0.95), Vector3(1.0, -0.75, 0.05), "grip", "cup")
	var k := int(floorf(b * 2.0))
	p.tap_l = Vector2(-0.30 * (0.5 + 0.5 * sin(k * 2.7 + solo * u * 17.0)), -0.30 * (0.5 + 0.5 * sin(k * 4.1 + solo * u * 13.0)))
	# 脚尖打拍子
	_add(p, "ft_r", Vector3(-0.34 * (1.0 - pulse) * groove * (1.0 - quiet), 0, 0))
	# 生手盯着左手，熟手看着远处，点着头
	var watch := lerpf(0.95, 0.12, f.skill)
	if f.skill > 0.4:
		watch = maxf(watch, 0.8 * _beat(fmod(t, 7.0), 4.4, 4.9, 5.8, 6.3))
	_add(p, "neck", Vector3(0.13 * watch + 0.06 * pulse * groove, 0.38 * watch - fd * 0.06, 0.06 * watch + 0.05 * sin(b * PI * 0.5) * groove))
	p.look = Vector2(-fd * 0.10, -0.05).lerp(Vector2(0.55, -0.45), watch)
	p.smile = lerpf(0.10, 0.42, f.skill)
	p.brow_knit = 0.30 * (1.0 - f.skill)
	p.brow_up = 0.15 * f.skill
	match what:
		"flub":
			# 按错了：手一停，龇牙咧嘴，甩甩左手，吹一口，再来
			var ouch := _beat(u, 0.05, 0.25, 0.9, 1.3)
			var shake := _beat(u, 0.7, 1.1, 1.9, 2.3)
			_to(p, 1.0, shake, at + g * (Vector3(0.03, 0.22, 0.14) * H) + Vector3(0.05, 0.02 + 0.020 * sin(u * 27.0), 0.02) * H, Vector3(0.35, 0.25 + 0.6 * sin(u * 27.0), 0.8), Vector3(-0.1, -0.9, 0.4), Vector3(1.0, -0.8, 0.0), "palm", "relax")
			_to(p, -1.0, e, at + g * (Vector3(-0.052, 0.01, Gear.FACE + 0.010) * H), Vector3(0.80, -0.35, 0.05), Vector3(0, 0, -1.0), Vector3(-1.0, 0.0, 0.0), "palm", "drape")
			_add(p, "neck", Vector3(0.10 * ouch - 0.10 * shake, 0.10 * ouch, 0.14 * ouch))
			_add(p, "cl_l", Vector3(0, 0, 0.16 * ouch))
			_add(p, "cl_r", Vector3(0, 0, -0.16 * ouch))
			p.squint = 0.8 * ouch
			p.brow_knit = maxf(float(p.brow_knit), 0.8 * ouch)
			p.smile = lerpf(float(p.smile), -0.35, ouch) + 0.55 * _beat(u, 1.7, 2.1, 3.0, 3.6)
			p.round = 0.7 * _beat(u, 1.3, 1.5, 1.9, 2.1)
		"tune":
			# 调弦：左手去拧弦钮，右手一根一根拨，耳朵贴过去听
			var turn := sin(u * 3.4)
			_to(p, 1.0, e, at + g * (Vector3(0.026, Gear.NUT + 0.045, Gear.FACE - 0.012) * H), Vector3(-0.10, 0.80, 0.55), Vector3(-0.25, 0.10, -0.95), Vector3(1.0, -0.6 + 0.2 * turn, 0.0), "pinch", "pinch")
			_to(p, -1.0, e, at + g * (Vector3(0.012 * floorf(sin(u * 1.7) * 2.0) * 0.5, Gear.HOLE - 0.03, Gear.FACE + 0.010 + 0.014 * maxf(0.0, sin(u * 5.0))) * H), Vector3(0.70, -0.58, 0.05), Vector3(0.10, -0.05, -1.0), Vector3(-1.0, 0.05, 0.1), "tips", "tap")
			_add(p, "neck", Vector3(-0.14 * e, 0.16 * e, -0.20 * e))
			f._bend(p, -0.10 * e, 0.04 * e, -0.03 * e, 0.0)
			p.look = (p.look as Vector2).lerp(Vector2(0.30, -0.55), e)
			p.blink = 0.7 * _beat(u, 1.4, 1.8, 3.2, 3.6)
			p.brow_knit = 0.25 * e
			p.brow_up = 0.35 * _beat(u, 3.4, 3.8, 4.6, 5.0)
		"solo":
			# 来一段：手跑到高把位，身子往后仰，闭着眼
			f._bend(p, -0.16 * e, 0.06 * e * sin(u * 1.6), 0.05 * e * sin(u * 1.6), 0.4)
			_add(p, "neck", Vector3(-0.16 * e, 0.10 * e, 0.10 * e * sin(u * 1.6)))
			p.blink = 0.95 * _beat(u, 1.0, 1.4, 4.8, 5.3)
			p.brow_knit = 0.30 * e
			p.brow_up = 0.45 * e
			p.smile = 0.42 + 0.25 * e
		"sing":
			# 边弹边唱：抬起头，嘴跟着拍子一张一合，句尾拖长了眯起眼
			var word := maxf(0.0, sin(b * TAU * 0.5 + 0.6)) * (0.7 + 0.3 * sin(b * 3.3))
			var hold := _beat(fmod(u, 3.4), 2.1, 2.4, 3.0, 3.3)
			_add(p, "neck", Vector3(-0.20 * e * (1.0 - watch), -fd * 0.05 * e, 0.07 * e * sin(b * PI * 0.5)))
			p.open = e * maxf(0.50 * word, 0.62 * hold)
			p.round = 0.35 * e * hold
			p.look = (p.look as Vector2).lerp(Vector2(-fd * 0.05, 0.12), e)
			p.blink = 0.85 * hold * e
			p.brow_up = 0.45 * e
			p.smile = 0.45
		"peek":
			# 抬头看看听的人，得意地笑一下
			var look := _beat(u, 0.2, 0.6, 2.9, 3.5)
			_add(p, "neck", Vector3(-0.14 * look, -0.38 * watch * look - fd * 0.12 * look, -fd * 0.10 * look))
			p.look = (p.look as Vector2).lerp(Vector2(-fd * 0.25, 0.05), look)
			p.smile = lerpf(float(p.smile), 0.85, look)
			p.happy = 0.7 * _beat(u, 1.4, 1.7, 2.6, 3.0)
			p.brow_up = 0.4 * look


static func _fret_y(pos: float) -> float:
	return lerpf(Gear.JOINT + 0.050, Gear.NUT - 0.018, pos)


func _fret(at: Vector3, g: Basis, pos: float) -> Vector3:
	return at + g * (Vector3(0.006, _fret_y(pos), Gear.FACE + 0.004) * float(f.height))


# ======================================================================
# 弹琴：左手打着低音，右手走旋律；翻谱、跑一串、弹错了挠头
# ======================================================================

func _keys(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var fd := float(dir)
	var k_ := maxf(f.scale.x, 0.01)
	var now := _now("keys", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	_seated(p)
	var top: float = float(f._hip_y) + float(p.y) + float(f._spec.torso) * 0.34
	if f.place.has("table"):
		top = float(f.place.table) / k_ + 0.012 * H
	# 琴的面板得让过膝盖，不然腿从板子里戳出来
	var far := maxf(float(f.place.get("edge", 0.0)) / k_ + 0.055 * H, float(f._spec.thigh) + float(f._spec.leg_r) * 1.5 - 0.135)
	if f.place.has("keys"):      # 场景里现成的钢琴
		far = float(f.place.edge) / k_ + 0.055 * H
	else:
		p.own_desk = Vector3(0.0, top, far)
		p.own_desk_kind = "organ"
	p.yaw = f._facing(dir * deg_to_rad(46.0))
	var bps := lerpf(0.95, 1.55, f.skill) * (0.85 if _old() else 1.0)
	var b := t * bps
	var phrase := sin(b * TAU / 8.0)
	var pulse := exp(-3.0 * fposmod(b, 1.0))
	var feel := lerpf(0.25, 1.0, f.skill)
	f._bend(p, 0.17 + 0.05 * phrase * feel + 0.02 * pulse * feel, 0.07 * phrase * feel, 0.04 * phrase * feel, 0.35)
	var run := e if what == "run" else 0.0
	var mel: Array = [0.05, 0.11, 0.16, 0.11, 0.20, 0.16, 0.08, 0.13]
	for sg: float in [1.0, -1.0]:
		var n := "l" if sg > 0.0 else "r"
		var beat := b * (0.5 if sg > 0.0 else 1.0)
		var i := int(floorf(beat))
		var q := beat - floorf(beat)
		var x0: float = (0.11 + 0.05 * float((i * 3) % 4) / 3.0) if sg > 0.0 else float(mel[i % 8])
		var x1: float = (0.11 + 0.05 * float(((i + 1) * 3) % 4) / 3.0) if sg > 0.0 else float(mel[(i + 1) % 8])
		var go := smoothstep(0.45, 0.95, q)
		var x := lerpf(x0, x1, go)
		var hop := sin(go * PI) * (0.022 if sg > 0.0 else 0.012)
		if sg < 0.0:      # 跑一串：右手从中间一路跑到高音那头再滑回来
			x = lerpf(x, 0.02 + 0.25 * (0.5 - 0.5 * cos(u * 2.9)), run)
			hop *= 1.0 - run
		f._hand(p, sg, Vector3(sg * x * H, top + (0.004 + hop) * H, far + 0.004 * H), Vector3(-sg * 0.12, -0.24, 1.0), Vector3(-sg * 0.10, -1.0, 0.0), Vector3(sg * 0.75, -1.0, -0.4), "tips", "tap")
		var fast := b * TAU * (1.0 if sg > 0.0 else lerpf(2.0, 4.0, run))
		p["tap_" + n] = Vector2(-0.34 * maxf(0.0, sin(fast)), -0.34 * maxf(0.0, sin(fast + 2.1)))
	_add(p, "ft_r", Vector3(-0.22 * (1.0 - pulse) * feel, 0, 0))
	# 生手的眼睛在手和谱子当中来回跑
	var down := lerpf(0.9, 0.25, f.skill) * _beat(fmod(t, 4.2), 0.2, 0.5, 2.6, 2.9)
	_add(p, "neck", Vector3(0.14 * down, -fd * (0.26 - 0.10 * down), 0.0))
	p.look = Vector2(fd * 0.10 + 0.2 * sin(t * 0.9), lerpf(0.02, -0.62, down))
	p.smile = lerpf(0.05, 0.42, f.skill)
	p.brow_knit = 0.32 * (1.0 - f.skill)
	p.brow_up = 0.35 * maxf(0.0, phrase) * feel
	match what:
		"flub":
			# 弹错了：两手一缩，吐吐舌头似的一笑，挠挠头，找准了再下手
			var ouch := _beat(u, 0.0, 0.16, 0.7, 1.0)
			var scratch := _beat(u, 0.7, 1.2, 2.2, 2.7)
			for sg: float in [1.0, -1.0]:
				_to(p, sg, maxf(ouch, e * float(sg > 0.0)), Vector3(sg * 0.09 * H, top + 0.045 * H, far - 0.05 * H), Vector3(-sg * 0.2, 0.25, 0.9), Vector3(0, -1.0, 0.2), Vector3(sg, -0.9, -0.3), "palm", "soft")
			_to(p, -1.0, scratch, f._on_head(Vector3(-0.72, 0.42, -0.42)) + Vector3(0, 0.008 * sin(u * 19.0), 0) * H, Vector3(0.55, 0.60, -0.45), Vector3(0.70, -0.10, 0.45), Vector3(-1.0, 0.15, 0.25), "tips", "cup")
			_add(p, "neck", Vector3(0.05 * scratch, 0.0, 0.16 * scratch))
			_add(p, "cl_l", Vector3(0, 0, 0.18 * ouch))
			_add(p, "cl_r", Vector3(0, 0, -0.18 * ouch))
			p.squint = 0.85 * ouch
			p.smile = lerpf(float(p.smile), 0.55, scratch)
			p.flush = 0.6 * e
			p.look = (p.look as Vector2).lerp(Vector2(0.0, -0.5), e)
		"run":
			_add(p, "neck", Vector3(0.03 * e, -0.20 * e * sin(u * 2.9 - 0.6), 0.0))
			f._bend(p, 0.05 * e, -0.10 * e * (0.5 - 0.5 * cos(u * 2.9)), 0.0, 0.2)
			p.look = Vector2(-0.45 * (0.5 - 0.5 * cos(u * 2.9)), -0.50)
			p.smile = maxf(float(p.smile), 0.55 * e)
			p.brow_up = 0.4 * e
		"page":
			# 翻谱：左手飞快地过去一带，眼睛先到
			var go := smoothstep(0.55, 1.35, u)
			_to(p, 1.0, e, Vector3(lerpf(-0.055, 0.080, go) * H, top + (0.085 + 0.025 * sin(go * PI)) * H, far + 0.055 * H), Vector3(-0.25, 0.45, 0.85), Vector3(-0.55, -0.35, 0.55), Vector3(1.0, -0.8, -0.2), "pinch", "pinch")
			_add(p, "neck", Vector3(-0.08 * e, 0.10 * e * (go - 0.5), 0.0))
			p.look = Vector2(lerpf(-0.25, 0.25, go), 0.02)
		"drift":
			# 弹进去了：闭上眼，身子跟着一句一句地晃
			f._bend(p, -0.10 * e + 0.05 * e * sin(u * 2.0), 0.0, 0.09 * e * sin(u * 1.3), 0.5)
			_add(p, "neck", Vector3(-0.14 * e, 0.0, 0.12 * e * sin(u * 1.3)))
			p.blink = e
			p.smile = 0.42 + 0.2 * e
			p.brow_up = 0.5 * e
		"peek":
			var look := _beat(u, 0.2, 0.6, 2.6, 3.2)
			_add(p, "neck", Vector3(-0.06 * look, -fd * 0.52 * look, -fd * 0.08 * look))
			p.look = (p.look as Vector2).lerp(Vector2(-fd * 0.35, 0.05), look)
			p.smile = lerpf(float(p.smile), 0.9, look)
			p.happy = 0.7 * _beat(u, 1.2, 1.5, 2.3, 2.7)


# ======================================================================
# 画画：支着画架，左手托调色板，右手一笔一笔往上抹，纸上的画真的一点点出来
# ======================================================================

const SHEET := 150.0      ## 一张画画多久（熟手快四成）

func _draw(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var fd := float(dir)
	var now := _now("draw", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	_seated(p)
	p.yaw = dir * deg_to_rad(34.0)
	# 画架支在斜前头，纸朝着人也朝着镜头：两边都看得见
	var side := fd
	var T := SHEET * lerpf(1.25, 0.8, f.skill)
	var n := int(floorf(t / T))
	var v := fmod(t, T)
	var prog := clampf((v - 1.5) / (T - 12.0), 0.0, 1.0)
	var fresh := _beat(v, 0.0, 0.3, 0.9, 1.5) if n > 0 else 0.0
	var raw := Rank.raw(f.skill)
	var sure := Rank.sure(f.skill)
	var eye_y: float = f._on_head(Vector3.ZERO).y
	# 画架在左边的时候右手要横过身子去够，挪近两指
	var easel := Vector3(side * 0.290 * H, eye_y - 0.085 * H, 0.255 * H) if side < 0.0 else Vector3(0.268 * H, eye_y - 0.090 * H, 0.236 * H)
	var turn := side * 1.45
	p.own_easel = easel
	p.easel_turn = turn
	prog = Rank.shown(f.skill, prog)
	p.easel_prog = prog * (1.0 - fresh)
	p.easel_pick = Rank.subject(f.skill, n + (0 if f.role == "qing" else 1), _kid())
	if absf(f.skill - 0.5) > 0.1:
		p.own_done = Transform3D(Basis(Vector3.UP, side * 0.35), Vector3(side * 0.500 * H, 0.0, 0.330 * H))
	var g := Basis(Vector3.UP, turn)
	# 笔落在哪：先走铅笔稿（满纸找线），再一层层铺色（左右来回抹），最后点细处
	var lay := smoothstep(0.24, 0.30, prog)
	var fine := smoothstep(0.80, 0.86, prog)
	var stroke := t * lerpf(2.6, 4.2, lay) * lerpf(0.8, 1.15, f.skill)
	var area := Vector2(sin(floorf(t * 0.42) * 2.4), cos(floorf(t * 0.42) * 1.7))
	var before := Vector2(sin((floorf(t * 0.42) - 1.0) * 2.4), cos((floorf(t * 0.42) - 1.0) * 1.7))
	var hop := smoothstep(0.0, 0.28, fposmod(t * 0.42, 1.0))
	var spot := before.lerp(area, hop) * Vector2(0.075, 0.055)
	spot.x += sin(stroke) * lerpf(0.016, 0.034, lay) * lerpf(1.0, 0.3, fine)
	spot.y += sin(stroke * 1.31 + 0.8) * lerpf(0.012, 0.006, lay)
	var off := sin(hop * PI) * 0.030
	var nib := easel + g * (Vector3(spot.x, spot.y, -0.004 - off) * H)
	var done := smoothstep(0.985, 1.0, prog)
	f._bend(p, 0.10 + 0.012 * sin(t * 1.4), side * 0.20 + 0.05 * spot.x * side, 0.02 * sin(t * 0.33), 0.0)
	# 身子跟着笔走：画到哪边往哪边倾；铺大色退开一点，抠细处凑上去，隔几秒挪一回
	f._bend(p, 0.045 * fine - 0.030 * lay * (1.0 - fine) + 0.060 * f._now_and_then(3.6, 3.0) - 0.35 * spot.y, 0.055 * f._now_and_then(4.4, 5.0), 0.045 * f._now_and_then(4.0, 7.0) - 0.40 * spot.x, 0.0)
	# 生手凑到纸跟前，捏着笔头描；熟手坐得直，捏着笔杆后半截，拿胳膊画
	Rank.bearing(f, p, 1.0 - 0.35 * sure)
	f._bend(p, 0.20 * raw - 0.03 * sure, side * 0.06 * raw, 0.0, 0.2)
	var hold := nib + (g * Vector3(-side * 0.020, -0.026, -0.052) * lerpf(lerpf(1.0, Rank.GRIP[0], raw), Rank.GRIP[2], sure) + Vector3(0, 0, -0.004)) * H
	f._hand(p, -1.0, hold, Vector3(side * 0.42, 0.30, 0.85), Vector3(0.55, -0.70, -0.10), Vector3(-1.0, -1.0, 0.0), "pinch", "pinch")
	# 调色板：搁在左胳膊弯前头，端平
	var plate := Vector3(0.105 * H, _lap(p) + 0.080 * H, 0.150 * H) if side < 0.0 else Vector3(0.070 * H, _lap(p) + 0.062 * H, 0.165 * H)
	f._hand(p, 1.0, plate + Vector3(0.030, -0.010, -0.020) * H, Vector3(-0.55, 0.10, 0.85), Vector3(-0.10, 1.0, 0.05), Vector3(1.0, -0.75, -0.6), "palm", "cup")
	p.prop = "palette"
	p.prop_at = plate
	p.prop_rot = Vector3(PI * 0.5 - 0.28, 0.25, 0)
	var tip := nib
	# 看纸，隔一阵抬头看一眼景
	var scene := _beat(fmod(t, 6.4), 4.4, 4.8, 5.7, 6.1)
	_add(p, "neck", Vector3(0.05 - 0.05 * scene, side * (0.22 - 0.44 * scene), side * 0.05))
	p.look = Vector2(side * 0.50 + spot.x * 1.5, -0.12 + spot.y * 1.5).lerp(Vector2(-side * 0.18, 0.12), scene)
	p.smile = 0.16
	p.brow_knit = 0.18 * (1.0 - scene)
	p.squint = 0.25 * scene
	match what:
		"measure":
			# 伸直胳膊竖起笔，闭一只眼量一量
			var out := _beat(u, 0.3, 0.9, 3.4, 4.1)
			var far: Vector3 = f._on_chest(Vector3(-0.030 * H - side * 0.045 * H, 0.085 * H, 0.345 * H))
			_to(p, -1.0, out, far, Vector3(0.10, 0.75, 0.55), Vector3(0.95, 0.05, 0.10), Vector3(-0.8, -1.0, 0.0), "pinch", "pinch")
			hold = hold.lerp(far, out)
			tip = tip.lerp(far + Vector3(0, 0.09, 0) * H, out)
			_add(p, "neck", Vector3(-0.03 * out, -side * 0.42 * out, side * 0.14 * out))
			p.look = (p.look as Vector2).lerp(Vector2(-side * 0.05, 0.05), out)
			p.wink = out
			p.squint = 0.4 * out
			p.press = 0.35 * out
		"lean":
			# 往后一仰，歪着头端详，满意了笑，不满意撇撇嘴
			var back := _beat(u, 0.2, 0.8, 3.8, 4.5)
			f._bend(p, -0.24 * back, 0.0, 0.0, 0.2)
			var rest: Vector3 = Vector3(-float(f._spec.hip_half) * 1.1, _lap(p) + 0.03 * H, 0.17 * H)
			_to(p, -1.0, back, rest, Vector3(0.35, 0.0, 0.9), Vector3(0.45, -0.85, 0.0), Vector3(-1.0, -0.6, -0.4), "pinch", "pinch")
			hold = hold.lerp(rest, back)
			tip = tip.lerp(rest + Vector3(0.02, 0.055, 0.075) * H, back)
			_add(p, "neck", Vector3(-0.02, 0, 0.20 * back * sin(1.0 + floorf(u / 1.7) * PI)))
			var good: bool = f.skill > 0.35 or n % 2 == 0
			p.smile = lerpf(0.16, 0.65 if good else -0.35, back)
			p.brow_knit = 0.0 if good else 0.45 * back
			p.brow_up = 0.35 * back
		"dip":
			# 到调色板上蘸一蘸，搅两圈
			var go := _beat(u, 0.2, 0.75, 2.3, 2.9)
			var well := plate + Vector3(-0.030 + 0.012 * cos(u * 9.0), 0.012, 0.004 + 0.010 * sin(u * 9.0)) * H
			var h2 := well + (Vector3(-0.060, 0.040, 0.0) if _kid() else Vector3(-0.045, 0.058, -0.020)) * H
			_to(p, -1.0, go, h2, Vector3(0.55, -0.60, 0.45), Vector3(0.60, -0.55, -0.35), Vector3(-1.0, -0.4, -0.2), "pinch", "pinch")
			hold = hold.lerp(h2, go) + Vector3(0, 0, 0.03 * H * sin(go * PI))
			tip = tip.lerp(well, go)
			_add(p, "neck", Vector3((0.12 if _kid() else 0.22) * go, -side * 0.30 * go + 0.10 * go, 0))      # 小孩头大脖子短，低得一样多就埋到手后头去了
			p.look = (p.look as Vector2).lerp(Vector2(0.10, -0.68), go)
		"smudge":
			# 拿手背蹭了蹭脸颊，蹭上一道颜色还不知道
			var rub := _beat(u, 0.3, 0.8, 1.6, 2.2)
			var nose: Vector3 = _lips() + Vector3(-0.058 + 0.008 * sin(u * 11.0), 0.030, -0.006) * H
			_to(p, -1.0, rub, nose, Vector3(0.70, 0.55, 0.10), Vector3(0.10, -0.10, 1.0), Vector3(-1.0, -0.6, 0.2), "palm", "pinch")
			hold = hold.lerp(nose + Vector3(-0.01, 0.02, 0.02) * H, rub)
			tip = tip.lerp(nose + Vector3(-0.055, 0.075, 0.04) * H, rub)
			p.squint = 0.6 * rub
			p.blink = 0.4 * rub
			p.smile = 0.2
	if done > 0.0 and what != "lean":
		_add(p, "neck", Vector3(0, 0, 0.16 * done))
		p.smile = 0.16 + 0.7 * done
		p.happy = 0.8 * done
	p.tool = "brush"
	p.stick_at = hold
	p.stick_tip = tip


# ======================================================================
# 跑步：台上真的绕着圈跑（stage3d 问 roam），跑几圈停下来喘、压腿、擦汗。没地方跑就原地颠着
# ======================================================================

const TRACK := Vector2(1.75, 0.34)     ## 操场跑道的样子，两条直道两个半圆：左右跑出去多远、半圆多大（米）
var _lap_s := 0.0         ## 这一趟跑了多远
var _lap_v := 0.0
var _laps_left := 0
var _breath := -1.0       ## 歇了几秒；负数是在跑
var _breather := ["pant", 5.6]
var _turned := 1.0

## 这一帧人离站的地方多远、朝哪、多快、使多大劲。off 是地上的米；歇着的时候 v 是 0；out 离开起跑的地方几分。reach 左右最多跑出去几米
func roam(delta: float, dir: int, reach := TRACK.x) -> Dictionary:
	var R := TRACK.y
	var half := maxf(minf(reach, TRACK.x), R + 0.2) - R      # 半条直道
	var bend := PI * R
	var around := 4.0 * half + 2.0 * bend
	if _laps_left <= 0 and _breath < 0.0:
		_laps_left = 2 + int(round(2.0 * f.skill))
		_turned = float(dir)
	var was := _lap_v
	if _breath >= 0.0:
		_breath += delta
		_lap_v = 0.0
		if _breath > float(_breather[1]):
			_breath = -1.0
			_laps_left = 0
	else:
		var pace: float = {"childhood": 2.5, "teen": 3.0, "young": 3.0, "middle": 2.5, "old": 1.30}.get(f.stage, 2.6) * lerpf(0.86, 1.08, f.skill)
		var slow := minf(pace, sqrt(4.6 * R))                  # 弯道上压得住的快慢
		var here := fposmod(_lap_s, around * 0.5)              # 半圈一样：半条直道、一个弯、半条直道
		var most := slow if here > half and here < half + bend else sqrt(slow * slow + 6.0 * (fposmod(half - here, around * 0.5)))
		var left := _laps_left * around - _lap_s
		_lap_v = move_toward(_lap_v, minf(minf(pace, most), sqrt(4.4 * maxf(left, 0.0004))), delta * 3.4)
		_lap_s += _lap_v * delta
		if left < 0.003:
			_lap_s = 0.0
			_lap_v = 0.0
			_breath = 0.0
			if not _plan.has("laps"):
				_dice.seed = hash("%s%s%.2f" % [f.role, f.stage, f._seed])
				_plan.laps = []
			var got := _deal("laps")
			_breather = [got[1], got[0]]
	var q := fposmod(_lap_s, around)
	var off := Vector3(q, 0, 0)
	var turn := 0.0               # 从起跑的方向转过了多少
	if q > 3.0 * half + 2.0 * bend:
		off = Vector3(q - around, 0, 0)
	elif q > 3.0 * half + bend:
		turn = PI + (q - 3.0 * half - bend) / R
		off = Vector3(-half + sin(turn) * R, 0, R - R * cos(turn))
	elif q > half + bend:
		turn = PI
		off = Vector3(half - (q - half - bend), 0, 2.0 * R)
	elif q > half:
		turn = (q - half) / R
		off = Vector3(half + sin(turn) * R, 0, R - R * cos(turn))
	off.x *= _turned
	var out := smoothstep(0.0, half, _lap_s) * smoothstep(0.0, half, _laps_left * around - _lap_s) if _breath < 0.0 else 0.0
	return {"off": off, "out": out, "v": _lap_v, "a": (_lap_v - was) / maxf(delta, 0.001), "heading": atan2(_turned * cos(turn), sin(turn))}


## 不跑了：下回从头来
func rest() -> void:
	_lap_s = 0.0
	_lap_v = 0.0
	_breath = -1.0
	_laps_left = 0


func _laps(p: Dictionary, t: float, dir: int) -> void:
	var fd := float(dir)
	var H: float = f.height
	var now := _now("laps", t) if _breath < 0.0 else {"name": _breather[0], "u": _breath, "len": _breather[1], "e": smoothstep(0.0, 0.5, _breath) * (1.0 - smoothstep(float(_breather[1]) - 0.55, float(_breather[1]), _breath))}
	var e: float = now.e
	var u: float = now.u
	if now.name == "":
		var was: Array = [f.speed, f._runs, f.phase, f.heading]
		f.speed = 0.55
		f._runs = true
		f.phase = fmod(t * (1.35 if not _kid() else 1.6), 1.0)
		f._pose_run(p, dir)
		p.y = float(p.y) + 0.005 * H      # 原地颠着没有往前冲的劲，落脚轻一点
		f.speed = was[0]
		f._runs = was[1]
		f.phase = was[2]
		p.yaw = dir * deg_to_rad(46.0)
		return
	p.yaw = dir * deg_to_rad(30.0)
	var puff := 0.5 + 0.5 * sin(u * 6.6)
	p.open = 0.30 * puff
	p.smile = 0.20
	p.flush = 0.55
	match str(now.name):
		"pant":
			# 撑着膝盖大口喘
			f._stand(p, 0.0, -fd, 1.45)
			f._bend(p, (0.82 + 0.05 * puff) * e, 0.0, 0.0, -0.35)
			f._dip(p, 0.030 * H * e)
			for sg: float in [1.0, -1.0]:
				_to(p, sg, maxf(e, 0.01), Vector3(sg * float(f._spec.hip_half) * 1.15, float(f._spec.shin) + float(f._spec.ankle) + 0.070 * H, 0.080 * H), Vector3(-sg * 0.15, -0.75, 0.55), Vector3(-sg * 0.1, -0.55, -0.75), Vector3(sg * 1.0, 0.3, -0.5), "palm", "drape")
			_add(p, "neck", Vector3(-0.30 * _beat(u, 2.8, 3.3, 4.6, 5.1), 0, 0))
			p.open = 0.55 * puff
			p.squint = 0.4 * e
			p.look = Vector2(0, -0.4 + 0.5 * _beat(u, 2.8, 3.3, 4.6, 5.1))
		"calf":
			# 弓步压腿，左右各一下
			var half := float(now.len) * 0.5
			var leg := 1.0 if u < half else -1.0
			var w := fmod(u, half)
			var d := _beat(w, 0.1, 0.7, half - 0.5, half - 0.02)
			var bob := 0.12 * sin(w * 7.0) * d
			f._plant(p, [[leg, Vector3(leg * float(f._spec.hip_half) * 0.8, 0, 0.17 * H * d), 0.0, 0.05], [-leg, Vector3(-leg * float(f._spec.hip_half) * 0.8, 0, -0.17 * H * d), 0.55 * d, 0.05]], 0.99, (0.13 + bob * 0.25) * d * float(f._spec.thigh + f._spec.shin))
			f._bend(p, 0.30 * d, 0.0, 0.0, 0.0)
			for sg: float in [1.0, -1.0]:
				_to(p, sg, maxf(d, 0.01), f._on_knee("l" if leg > 0.0 else "r", Vector3(sg * 0.012 * H, 0.105 * H, float(f._spec.leg_r) * 1.20)), Vector3(-sg * 0.6, -0.35, 0.65), Vector3(-sg * 0.1, -0.85, -0.45), Vector3(sg, 0.1, -0.4), "palm", "drape")
			p.brow_knit = 0.2 * d
		"wipe":
			# 抬胳膊拿袖子抹一把汗，叉着腰看前头
			f._stand(p, 0.6 * fd, -fd, 1.15)
			var swipe := smoothstep(0.7, 1.6, u)
			_to(p, -1.0, maxf(0.01, _beat(u, 0.1, 0.6, 1.7, 2.2)), f._on_head(Vector3(lerpf(0.55, -0.70, swipe), 0.42, 1.16)), Vector3(0.88, 0.25, -0.1), Vector3(0.05, 0.10, 1.0), Vector3(-0.9, 0.1, 0.45), "wrist", "relax")
			_to(p, 1.0, maxf(e, 0.01), f._on_hips(Vector3(float(f._spec.hip_half) * 1.72, 0.055 * H, 0.012 * H)), Vector3(-0.35, -0.55, 0.75), Vector3(-0.85, -0.25, 0.0), Vector3(1.0, 0.0, -0.45), "palm", "drape")
			f._bend(p, -0.06 * e, 0, 0, 0.4)
			p.open = 0.45 * puff
			p.blink = 0.7 * _beat(u, 0.7, 0.9, 1.4, 1.7)
			p.look = Vector2(fd * 0.3, 0.1)
		_:
			# 抡胳膊：两条胳膊一前一后画大圈
			f._stand(p, 0.0, -fd, 1.25)
			var q := u * 3.6
			for sg: float in [1.0, -1.0]:
				var a := q + (0.0 if sg > 0.0 else PI)
				p["sh_l" if sg > 0.0 else "sh_r"] = Vector3(-0.9 + 0.95 * sin(a), 0, sg * (0.50 + 0.45 * cos(a))) * e + Vector3(0, 0, sg * 0.09) * (1.0 - e)
				p["el_l" if sg > 0.0 else "el_r"] = Vector3(-0.35, 0, 0)
			f._bend(p, 0.0, 0.14 * sin(q) * e, 0.0, 0.5)
			p.smile = 0.45


# ======================================================================
# 颠球：脚背、膝盖一下一下接着颠，球照重力走。生手颠三五个就掉，踩住、挑起来再来；熟手颠得久，还拿头顶一下
# ======================================================================

const G := 9.8

func _by(k: String, sg: float) -> Vector3:
	var H: float = f.height
	var hh: float = f._spec.hip_half
	var r := Gear.ball_r(H, "football")
	var low := 0.45 if f.hem != null and float(f.hem.thick) > 0.0 else 1.0
	match k:
		"foot":
			return Vector3(sg * hh * 0.62, 0.060 * H + 0.135 * H * low + r, 0.225 * H + 0.03 * H * (1.0 - low))
		"knee":
			return Vector3(sg * hh * 0.80, float(f._hip_y) - 0.012 * H + r, 0.205 * H)
		"head":
			return Vector3(0.0, f._on_head(Vector3(0, 0.92, 0.55)).y + r * 0.9, 0.085 * H)
	return Vector3(sg * hh * 0.7, r, 0.235 * H)        # 踩在脚底下


## 排下一脚：接着上一脚的球往哪飞、几时到
func _next_hit() -> void:
	var good := clampf(f.skill, 0.0, 1.0)
	if _hits.is_empty():
		_dice.seed = hash("%s%s%.2f" % [f.role, f.stage, f._seed])
		_hits.append({"t": 0.0, "sg": -1.0, "by": "trap", "n": 0, "stay": 1.0})
		return
	var was: Dictionary = _hits[-1]
	var n: int = int(was.n) + 1
	var by := "foot"
	var sg := -1.0 if _dice.randf() < 0.62 else 1.0
	var fly := _dice.randf_range(0.56, 0.68)
	if was.by == "trap":
		sg = float(was.sg)
		fly = 0.52
		n = 1
	elif was.by == "ground":
		by = "ground" if int(was.bounce) < 2 else "trap"
		sg = was.sg
		fly = [0.42, 0.28, 0.18][int(was.bounce)]
	elif n > int(lerpf(3.0, 16.0, good) + _dice.randf() * lerpf(3.0, 10.0, good)):
		by = "ground"          # 没接住
		fly = 0.50
	else:
		var skirt: bool = f.hem != null and float(f.hem.thick) > 0.0
		var c: float = _dice.randf()
		if c < lerpf(0.08, 0.34, good) and not skirt and was.by != "knee":
			by = "knee"
			fly = _dice.randf_range(0.60, 0.74)
		elif c > lerpf(1.0, 0.90, good) and was.by != "head" and not _old():
			by = "head"
			fly = 0.80
	var next := {"t": float(was.t) + float(was.get("stay", 0.0)) + fly, "sg": sg, "by": by, "n": n}
	if by == "ground":
		next.bounce = int(was.get("bounce", -1)) + 1
	if by == "trap":
		next.stay = _dice.randf_range(1.6, 2.8)
	_hits.append(next)


func _juggle(p: Dictionary, t: float, dir: int) -> void:
	var s: Dictionary = f._spec
	var H: float = f.height
	var hh: float = s.hip_half
	var L: float = s.thigh + s.shin
	if not _hits.is_empty() and t < float(_hits[0].t) or _hits.size() > 1 and t > float(_hits[-1].t) + 30.0:
		_hits.clear()
	while _hits.is_empty() or float(_hits[-1].t) < t + 1.2:
		_next_hit()
		if _hits.size() > 14:
			_hits.pop_front()
	var i := 0
	while i < _hits.size() - 1 and float(_hits[i + 1].t) <= t:
		i += 1
	var a: Dictionary = _hits[i]
	var b: Dictionary = _hits[i + 1]
	var from := _by(a.by, a.sg)
	var to := _by(b.by, b.sg)
	var stay := float(a.get("stay", 0.0))
	var u := t - float(a.t)
	var fly := float(b.t) - float(a.t) - stay
	# 球：两脚当中是一条抛物线；踩着的时候停在脚底下，挑起来前往回一搓
	var roll := smoothstep(stay - 0.30, stay, u) if stay > 0.0 else 0.0
	var w := clampf((u - stay) / fly, 0.0, 1.0)
	var ball := from.lerp(to, w) + Vector3(0, 0.5 * G * w * (1.0 - w) * fly * fly, 0)
	if a.by == "ground" and b.by == "ground" or a.by == "ground" and b.by == "trap":
		ball.z += 0.0
	if u < stay:
		ball = from + Vector3(0, 0, -0.030 * H * sin(roll * PI) + 0.012 * H * sin(u * 2.4) * (1.0 - roll))
	p.prop = "football"
	p.prop_at = ball
	p.prop_rot = Vector3(-t * 5.0, 0, 0.3 * sin(t * 0.7)) if u >= stay else Vector3(-(float(a.t)) * 5.0 + 4.0 * sin(roll * PI) * 0.4, 0, 0)
	# 腿：哪一脚快到了哪条腿先起来，碰完再放下
	var act := {"l": Vector3.ZERO, "r": Vector3.ZERO}
	var lift := {"l": 0.0, "r": 0.0}
	var nod := 0.0
	var trap := 0.0
	for q: Dictionary in [a, b]:
		var d := t - float(q.t) - (float(q.get("stay", 0.0)) if q.by == "trap" else 0.0)
		var on := smoothstep(-0.26, -0.02, d) * (1.0 - smoothstep(0.04, 0.30, d))
		var leg := "l" if float(q.sg) > 0.0 else "r"
		match str(q.by):
			"foot", "knee":
				if on > float(lift[leg]):
					lift[leg] = on
					act[leg] = _by(q.by, q.sg)
			"head":
				nod = maxf(nod, on)
			"trap":
				var hold := smoothstep(float(q.t) - 0.16, float(q.t) + 0.02, t) * (1.0 - smoothstep(float(q.t) + float(q.stay) + 0.02, float(q.t) + float(q.stay) + 0.30, t))
				if hold > float(lift[leg]):
					lift[leg] = hold
					act[leg] = Vector3.INF
					trap = hold
	var up: float = maxf(lift.l, lift.r)
	var lean := float(lift.l) - float(lift.r)       # 正的是左腿抬着，身子往右腿上靠
	p.yaw = f._facing(dir * deg_to_rad(38.0))
	p.x = -lean * hh * 0.42
	p.hips = Vector3(-0.10 * up * (1.0 - trap), 0, -lean * 0.10)
	var r := Gear.ball_r(H, "football")
	var stand: Array = []
	for n: String in ["l", "r"]:
		var sg := 1.0 if n == "l" else -1.0
		if float(lift[n]) < 0.02 or (up > float(lift[n]) + 0.001):
			stand.append([sg, Vector3(sg * hh * 0.72, 0, 0), 0.0, 0.20])
	if stand.is_empty():
		stand.append([1.0, Vector3(hh * 0.72, 0, 0), 0.0, 0.20])
	f._plant(p, stand, 0.985, (0.012 + 0.030 * nod + 0.012 * (1.0 - up)) * L)
	for n: String in ["l", "r"]:
		var k: float = lift[n]
		if k < 0.02 or (up > k + 0.001):
			continue
		var sg := 1.0 if n == "l" else -1.0
		var at: Vector3 = act[n]
		var home := Vector3(sg * hh * 0.72, float(s.ankle), 0)
		var goal: Vector3
		var pitch := 0.0
		if at == Vector3.INF:
			var c := _by("trap", sg)
			goal = Vector3(c.x, r * 2.0 + float(s.ankle) * 0.95, ball.z - 0.030 * H - 0.02 * H * roll)
			pitch = -0.18
		elif at.y > float(f._hip_y) * 0.8:
			goal = Vector3(at.x, float(f._hip_y) - float(s.shin) * 0.93, at.z * 0.86)
			pitch = 0.35
		else:
			goal = Vector3(at.x, at.y - r - 0.012 * H, at.z - 0.055 * H)
			pitch = 0.16
		f._leg_ik(p, n, sg, home.lerp(goal, k) + Vector3(0, 0.0, 0.02 * H * sin(k * PI)), pitch * k, 0.12)
		p["ft_" + n] = Vector3(-0.10 * k, 0, 0)
	# 上身：两条胳膊张着找平衡，抬哪条腿，对面那条胳膊往前
	f._bend(p, 0.13 - 0.10 * up * (1.0 - trap) - 0.10 * nod, lean * 0.16 * (1.0 - trap), lean * 0.07, 0.5)
	var wide := lerpf(0.72, 0.42, f.skill) * (1.0 - 0.6 * trap)
	p.sh_l = Vector3(-0.12 - 0.40 * float(lift.r) * (1.0 - trap), 0, wide + 0.16 * up)
	p.sh_r = Vector3(-0.12 - 0.40 * float(lift.l) * (1.0 - trap), 0, -wide - 0.16 * up)
	p.el_l = Vector3(-0.60, 0, 0)
	p.el_r = Vector3(-0.60, 0, 0)
	p.hand_l = Vector3(0.0, 0.4, 0.25)
	p.hand_r = Vector3(0.0, -0.4, -0.25)
	if trap > 0.3 and stay > 1.0:
		# 踩着球歇一口气：叉腰，抬头看看，再低头找球
		var e := _beat(u, 0.25, 0.75, stay - 0.85, stay - 0.35)
		_to(p, -float(a.sg), maxf(e, 0.01), f._on_hips(Vector3(-float(a.sg) * hh * 1.72, 0.055 * H, 0.012 * H)), Vector3(float(a.sg) * 0.35, -0.55, 0.75), Vector3(float(a.sg) * 0.85, -0.25, 0.0), Vector3(-float(a.sg), 0.0, -0.45), "palm", "drape")
	# 眼睛跟着球，头跟一半
	var eye: Vector3 = f._on_head(Vector3(0, 0, 0.8))
	var gaze := clampf((ball.y - eye.y) / (0.45 * H), -1.0, 0.6)
	_add(p, "neck", Vector3(-0.20 * gaze - 0.05 + 0.26 * nod * smoothstep(-0.02, 0.10, t - (float(a.t) if a.by == "head" else float(b.t))), clampf(ball.x / H, -0.1, 0.1) * 1.6, 0))
	p.look = Vector2(clampf(ball.x * 2.0 / H, -0.4, 0.4), clampf(gaze * 0.9, -0.66, 0.5))
	var lost := _beat(t - float(a.t), 0.0, 0.1, 0.5, 0.8) if a.by == "ground" else 0.0
	p.smile = 0.40 + 0.25 * f.skill - 0.55 * lost
	p.open = 0.16 + 0.35 * lost
	p.brow_up = 0.3 * maxf(0.0, gaze) + 0.5 * lost
	p.wide = 0.5 * lost
	if stay > 1.0 and u < stay:
		p.look = (p.look as Vector2).lerp(Vector2(float(dir) * 0.15, 0.05), _beat(u, 0.35, 0.7, stay - 0.9, stay - 0.5))
		_add(p, "neck", Vector3(-0.16 * _beat(u, 0.35, 0.7, stay - 0.9, stay - 0.5), 0, 0))


# ======================================================================
# 拍篮球：沉着身子，手粘着球往下按；换手、低运球，熟手拿指头顶着转
# ======================================================================

func _dribble(p: Dictionary, t: float, dir: int) -> void:
	var s: Dictionary = f._spec
	var H: float = f.height
	var hh: float = s.hip_half
	var fd := float(dir)
	var now := _now("dribble", t)
	var e: float = now.e
	var u: float = now.u
	var what: String = now.name
	var r := Gear.ball_r(H, "hoopball")
	var near := -fd                        # 靠镜头这边的手拍，球不挡人
	var T := lerpf(0.78, 0.62, f.skill) * (1.25 if _old() else 1.0)
	var low := e if what in ["low", "cross"] else 0.0
	# 花样里拍得快：相位照快慢累着走，不跳（u 是这一出演到几秒）
	var beat := t / T
	var k := int(floorf(beat))
	var c := beat - floorf(beat)
	var held := e if what in ["spin", "wipe", "slip", "shoot"] else 0.0
	p.yaw = f._facing(dir * deg_to_rad(34.0))
	var skirt: bool = f.hem != null and float(f.hem.thick) > 0.0
	var crouch := (0.050 + 0.055 * low + 0.012 * (1.0 - cos(beat * TAU)) * (1.0 - held)) * (0.6 if skirt else 1.0) * (1.0 - 0.7 * held)
	var wide := 1.0 if skirt else 1.55
	p.x = near * hh * 0.18
	var shot := _shot(u, near) if what == "shoot" else {}
	var up: float = shot.get("up", 0.0) * H
	var toe: float = shot.get("toe", 0.0)
	crouch += float(shot.get("low", 0.0)) * (0.7 if skirt else 1.0)
	f._plant(p, [[near, Vector3(near * hh * wide * 0.8, up, -0.045 * H), toe, 0.22], [-near, Vector3(-near * hh * wide * 0.8, up, 0.055 * H), toe, 0.22]], 0.99, crouch * float(s.thigh + s.shin))
	f._bend(p, (0.20 + 0.14 * low) * (1.0 - 0.6 * held) + 0.55 * float(shot.get("low", 0.0)), near * 0.12 * (1.0 - held), 0.0, -0.3)
	# 球从手底下出去、落地、再回到手里：手按着它走 0 到 .16 和 .84 到 1，中间归重力
	var top := lerpf(float(f._hip_y) + 0.020 * H, float(f._hip_y) * (0.74 if skirt else 0.62), low)
	var y: float
	if c < 0.16:
		y = top - 0.055 * H * pow(c / 0.16, 2.0)
	elif c < 0.5:
		y = lerpf(top - 0.055 * H, r, pow((c - 0.16) / 0.34, 1.25))
	elif c < 0.84:
		y = lerpf(r, top - 0.055 * H, 1.0 - pow(1.0 - (c - 0.5) / 0.34, 1.35))
	else:
		y = top - 0.055 * H * pow((1.0 - c) / 0.16, 2.0)
	var side := near
	var swap := 0.0
	if what == "cross":        # 一下左一下右，球从身前斜着弹过去
		var way := 1.0 if (k % 2) == 0 else -1.0
		swap = e
		side = near * lerpf(way, -way, smoothstep(0.16, 0.84, c))
	var home := near * 0.172
	var ball := Vector3(lerpf(home, side * 0.115, swap) * H, y, 0.200 * H)
	var palm_y := maxf(y, top - 0.055 * H) + r + 0.004
	var tend := 1.0 - smoothstep(0.16, 0.30, c) + smoothstep(0.70, 0.84, c)
	for sg: float in [1.0, -1.0]:
		var mine := 1.0 if sg == near else 0.0
		if swap > 0.0:
			var way := 1.0 if (k % 2) == 0 else -1.0
			mine = lerpf(mine, float(sg == near * (way if c < 0.5 else -way)), swap)
		var hover := Vector3(sg * 0.150 * H, top + r + 0.012 * H, 0.200 * H)
		var on := Vector3(ball.x, palm_y, ball.z)
		if mine > 0.5:
			f._hand(p, sg, hover.lerp(on, tend), Vector3(-sg * 0.15, -0.15 - 0.25 * (1.0 - tend), 0.95), Vector3(0, -1.0, 0.0), Vector3(sg * 0.55, -0.5, -1.0), "palm", "open")
		else:                   # 闲着的手：抬着护球
			f._hand(p, sg, f._on_chest(Vector3(sg * 0.140 * H, -0.060 * H, 0.130 * H)).lerp(hover, swap), Vector3(-sg * 0.35, 0.25, 0.85), Vector3(-sg * 0.35, -0.80, 0.2), Vector3(sg * 1.0, -0.6, -0.3), "palm", "soft")
	var spin := Vector3(-beat * 2.2, 0, 0)
	p.look = Vector2(near * 0.18, -0.55).lerp(Vector2(fd * 0.15, 0.0), smoothstep(0.35, 0.8, f.skill))
	_add(p, "neck", Vector3(0.10 * (1.0 - f.skill), 0, 0))
	p.smile = 0.35 + 0.2 * f.skill
	p.brow_knit = 0.25 * (1.0 - f.skill) + 0.15 * low
	if held > 0.0:
		var grab := smoothstep(0.0, 0.35, u) * (1.0 - smoothstep(float(now.len) - 0.40, float(now.len) - 0.05, u))
		match what:
			"spin":
				# 单指转球：端到脸旁边，手一拧，拿食指顶着
				var tipat: Vector3 = f._on_chest(Vector3(near * 0.265 * H, 0.085 * H, 0.120 * H))
				ball = ball.lerp(tipat + Vector3(0, r, 0), grab)
				_to(p, near, grab, ball - Vector3(0, r + 0.002, 0), Vector3(0, 1.0, 0.05), Vector3(-near * 0.2, 0.1, -1.0), Vector3(near * 1.0, -1.0, 0.0), "tips", "point")
				# 另一只手拧一把就撤，转慢了再拍一下
				_to(p, -near, maxf(_beat(u, 0.0, 0.35, 0.8, 1.3), _beat(u, 2.3, 2.7, 2.85, 3.3)), ball + Vector3(-near * r * 1.02, 0.01 * H, 0.02 * H), Vector3(near * 0.2, 0.85, 0.35), Vector3(near * 1.0, 0.0, 0.0), Vector3(-near, -1.0, 0.0), "palm", "open")
				spin = Vector3(0, -u * 17.0 * smoothstep(0.5, 0.9, u), 0.20)
				p.look = (p.look as Vector2).lerp(Vector2(near * 0.45, 0.12), grab)
				_add(p, "neck", Vector3(-0.10 * grab, near * 0.26 * grab, 0))
				p.smile = 0.6 + 0.3 * grab
				p.happy = 0.6 * _beat(u, 2.2, 2.6, 4.2, 4.8)
			"wipe":
				# 球夹在胯边，拿袖子抹一把汗，喘口气
				ball = ball.lerp(f._on_hips(Vector3(near * (hh * 1.45 + r), 0.055 * H, 0.030 * H)), grab)
				_to(p, near, grab, ball + Vector3(near * (r + 0.002), -0.012 * H, 0.030 * H), Vector3(0.0, -0.75, 0.65), Vector3(-near, 0.0, 0.0), Vector3(near * 1.0, -0.2, -0.7), "palm", "open")
				var swipe := smoothstep(1.0, 1.9, u)
				_to(p, -near, _beat(u, 0.4, 0.9, 2.0, 2.6), f._on_head(Vector3(near * lerpf(0.55, -0.70, swipe), 0.42, 1.16)), Vector3(near * 0.88, 0.25, -0.1), Vector3(0.05, 0.10, 1.0), Vector3(-near * 0.9, 0.1, 0.45), "wrist", "relax")
				p.open = 0.40 * (0.5 + 0.5 * sin(u * 6.4)) * grab
				p.blink = 0.7 * _beat(u, 1.0, 1.2, 1.7, 2.0)
				p.flush = 0.5 * grab
				p.look = (p.look as Vector2).lerp(Vector2(-near * 0.2, 0.08), grab)
			"slip":
				# 拍脱了手：球蹦高了，两只手忙着去捂，抱在怀里不好意思地笑
				var hug: Vector3 = f._on_chest(Vector3(0, -0.045 * H, 0.125 * H + r * 0.4))
				ball = ball.lerp(hug + Vector3(near * 0.10 * H, 0.10 * H, 0.04 * H) * (1.0 - smoothstep(0.3, 0.8, u)), grab)
				for sg: float in [1.0, -1.0]:
					_to(p, sg, grab, ball + Vector3(sg * r * 0.96, -0.10 * r, 0.0), Vector3(-sg * 0.25, 0.35, 0.85), Vector3(-sg * 1.0, 0.0, 0.0), Vector3(sg * 1.0, -0.8, 0.0), "palm", "open")
				p.wide = 0.8 * _beat(u, 0.05, 0.2, 0.7, 1.0)
				p.open = 0.5 * _beat(u, 0.05, 0.2, 0.7, 1.0)
				p.smile = lerpf(float(p.smile), 0.8, smoothstep(1.0, 1.5, u))
				p.flush = 0.7 * _beat(u, 0.8, 1.3, 2.6, 3.2)
				p.look = Vector2(-near * 0.25, -0.05)
			"shoot":
				# 对着天练投篮：托着球沉下去，蹬直了起跳，指头把球拨上去，手腕留在上头；球倒着转，落回两只手里
				ball = ball.lerp(shot.ball, grab)
				var cock: float = shot.cock
				# 投的那只手托在球后下方，出手以后手指头冲下留着；另一只手扶在边上，球一走就松开
				var under := Vector3(near * 0.10, lerpf(0.10, -0.62, cock), lerpf(-0.10, -0.62, cock)).normalized()
				var side_at := Vector3(near * r * 0.98, 0, 0)
				var hold := Vector3(ball.x, minf(ball.y, (0.965 + float(shot.up) - 0.55 * float(shot.low)) * H) if float(shot.gaze) > 0.0 and cock < 1.0 else ball.y, ball.z)      # 球还在上头，手先举着等
				var mine := (hold + side_at.lerp(under * r, smoothstep(0.0, 0.7, cock)).normalized() * r * 0.98).lerp(shot.wrist, shot.free)
				var fing := Vector3(-near * 0.25, 0.35, 0.85).lerp(Vector3(0.0, 0.85, -0.35), cock).lerp(Vector3(0.0, -0.45, 0.85), shot.snap)
				var face := Vector3(-near, 0.0, 0.0).lerp(Vector3(0.0, 0.55, 0.80), cock).lerp(Vector3(0.0, -0.85, -0.45), shot.snap)
				_to(p, near, grab, mine, fing, face, Vector3(near * 0.55, -0.9, 0.35), "palm", "open")
				_to(p, -near, grab, (hold - side_at).lerp(shot.wrist + Vector3(-near * 0.27 * H, -0.12 * H, 0.03 * H), shot.free), Vector3(near * 0.15, 0.80, 0.55), Vector3(near * 1.0, 0.0, 0.1), Vector3(-near * 0.8, -0.9, 0.1), "palm", "open")
				spin = Vector3(-float(shot.turn), 0, 0)
				p.look = (p.look as Vector2).lerp(Vector2(near * 0.05, lerpf(0.10, 0.62, shot.gaze)), grab)
				_add(p, "neck", Vector3(-0.30 * float(shot.gaze) * grab, 0, 0))
				p.smile = 0.35 + 0.35 * f.skill * smoothstep(3.9, 4.6, u)
				p.open = 0.18 * float(shot.gaze)
				p.brow_knit = 0.25 * (1.0 - float(shot.gaze))
	p.prop = "hoopball"
	p.prop_at = ball
	p.prop_rot = spin


const SHOT := 2.35           ## 投一个球几秒，连投两个
const LET := 0.92            ## 一个球里第几秒出手

## 投篮的第 u 秒：{ball 球在哪, low 蹲多深, up 离地多高（身高的几分之几）, toe 脚跟抬几弧度, cock 手腕翻到球底下几成,
## snap 出手以后手腕压下去几成, free 手离开球几成, wrist 手留在哪, turn 球倒着转了多少, gaze 抬头几成}。
## 蹲多深、球举多高、脚跟离地多高是照量来的数（docs/MOTION.md「数从哪来」）
func _shot(u: float, near: float) -> Dictionary:
	var H: float = f.height
	var s := fposmod(maxf(u - 0.45, 0.0), SHOT) if u < 0.45 + SHOT * 2.0 else SHOT
	var leap: float = {"childhood": 0.040, "old": 0.0}.get(f.stage, 0.075 if str(f.way) != "sp_bk_old" else 0.0) * lerpf(0.6, 1.0, f.skill)
	var hang := sqrt(2.0 * leap * H / 9.8)
	var up := leap * maxf(0.0, 1.0 - pow((s - LET) / hang, 2.0)) if hang > 0.01 else 0.0
	var off := LET - hang                  # 脚离地那一刻
	var rest := Vector3(0.0, 0.660 * H, 0.175 * H)
	var brow := Vector3(near * 0.085 * H, 0.965 * H, 0.140 * H)
	var crook: float = (1.0 - f.skill) * 0.030 * H * (1.0 if u < 0.45 + SHOT else -1.0)     # 生手投不直
	var peak := Vector3(near * 0.070 * H, ((1.045 if _old() else 1.090) + leap) * H, 0.190 * H)
	var got := Vector3(crook, 0.860 * H, 0.190 * H)
	var high := 0.30 * H                   # 出手以后球再往上走多高
	var v := sqrt(2.0 * 9.8 * high)
	var fly := v / 9.8 + sqrt(2.0 * (high + peak.y - got.y) / 9.8)
	var push := 0.36
	var ball := rest.lerp(brow, smoothstep(0.12, LET - push, s))
	if s >= LET - push and s < LET:        # 越推越快，出手那一刻正好是飞出去的快慢
		var q := (s - LET + push) / push
		ball = brow.lerp(peak, q)
		ball.y = brow.y + (peak.y - brow.y) * pow(q, maxf(1.0, v * push / (peak.y - brow.y)))
	elif s >= LET:
		var w := s - LET
		var q := minf(w / fly, 1.0)
		ball = peak.lerp(got, q)
		ball.y = peak.y + v * w - 4.9 * w * w
		if w > fly:
			ball = got.lerp(rest, smoothstep(0.0, SHOT - LET - fly, w - fly))
	var back := smoothstep(fly - 0.34, fly - 0.06, s - LET)     # 手去接
	var gone := smoothstep(0.0, 0.07, s - LET) * (1.0 - back)
	# 蹲下去蹬起来；落地缓一下；接着球再缓一下
	var low := 0.17 * smoothstep(0.08, 0.45, s) * (1.0 - smoothstep(LET - push - 0.04, off + 0.02, s)) + 0.07 * _beat(s, LET + hang - 0.02, LET + hang + 0.10, LET + hang + 0.14, LET + hang + 0.42) + 0.04 * _beat(s, LET + fly - 0.05, LET + fly + 0.12, LET + fly + 0.15, SHOT)
	return {
		"ball": ball, "up": up,
		"low": low,
		"toe": 0.50 * smoothstep(off - 0.14, off + 0.02, s) * (1.0 - smoothstep(LET + hang - 0.06, LET + hang + 0.08, s)) if leap > 0.0 else 0.22 * _beat(s, LET - 0.20, LET, LET + 0.15, LET + 0.45),
		"cock": smoothstep(0.26, 0.58, s) * (1.0 - back), "snap": smoothstep(LET - 0.03, LET + 0.13, s) * (1.0 - back),
		"free": gone, "wrist": Vector3(near * 0.135 * H, ((0.985 if _old() else 1.010) + up - 0.55 * low) * H, 0.140 * H),
		"turn": 15.0 * clampf(s - LET, 0.0, fly), "gaze": smoothstep(LET - 0.10, LET + 0.20, s) * (1.0 - smoothstep(LET + fly - 0.15, LET + fly + 0.15, s)),
	}


# ======================================================================
# 乒乓球：对着立起来的半张台子打，球真的打出去、碰墙、落台、回来；正手反手看球挑着用
# ======================================================================
# 一拍的节奏照高手正手的录像量（docs/MOTION.md「数从哪来」）：引拍四成，挥出去连随挥六成；引拍到头膝盖弯得最深，胯先转，胸跟着，手最后到

const BOARD_Z := 0.335      ## 台子靠人的那头离人多远（身高的几分之几）

## 这一拍是正手还是反手。同样的几拍里正手多一点
func _fore(k: int) -> bool:
	return fposmod(sin(float(k) * 12.9898 + f._seed * 7.0) * 43758.5453, 1.0) < 0.62


## 拍面正中在哪、拍头朝哪、红的那面朝哪：how 是 ready、back、hit、over。x 正数是拿拍那边
func _swing(fore: bool, how: String) -> Array:
	match [fore, how]:
		[true, "back"]: return [Vector3(0.245, 0.505, 0.030), Vector3(0.80, -0.35, 0.10), Vector3(0.30, -0.10, 0.95)]
		[true, "hit"]: return [Vector3(0.185, 0.585, 0.265), Vector3(0.88, 0.10, 0.30), Vector3(-0.15, -0.12, 0.98)]
		[true, "over"]: return [Vector3(-0.030, 0.750, 0.270), Vector3(0.25, 0.80, 0.40), Vector3(-0.75, -0.35, 0.50)]
		[false, "back"]: return [Vector3(-0.060, 0.530, 0.150), Vector3(-0.80, -0.05, 0.35), Vector3(-0.20, 0.10, -0.95)]
		[false, "hit"]: return [Vector3(-0.020, 0.585, 0.285), Vector3(-0.72, 0.40, 0.45), Vector3(-0.30, 0.15, -0.94)]
		[false, "over"]: return [Vector3(0.090, 0.660, 0.330), Vector3(-0.10, 0.75, 0.60), Vector3(-0.60, 0.45, -0.60)]
	return [Vector3(0.060, 0.545, 0.215), Vector3(-0.10, 0.45, 0.85), Vector3(-0.98, 0.0, -0.10)]


static func _blend(a: Array, b: Array, k: float) -> Array:
	return [(a[0] as Vector3).lerp(b[0], k), (a[1] as Vector3).lerp(b[1], k), (a[2] as Vector3).lerp(b[2], k)]


func _rally(p: Dictionary, t: float, dir: int) -> void:
	var s: Dictionary = f._spec
	var H: float = f.height
	var hh: float = s.hip_half
	var L: float = s.thigh + s.shin
	var pair: bool = f.vs != null and is_instance_valid(f.vs) and f.vs.live == "rally"
	var now := _now("rally", t) if not pair else {"name": "", "u": 0.0, "len": 1.0, "e": 0.0}      # 两个人对着打就一直打，不各玩各的
	var u: float = now.u
	var what: String = now.name
	var near := -float(dir)                       # 拿拍的手在靠镜头这边，身子不挡球
	var held := smoothstep(0.0, 0.40, u) * (1.0 - smoothstep(float(now.len) - 0.45, float(now.len), u)) if what in ["serve", "bounce", "wipe", "miss"] else 0.0
	var big := float(now.e) if what == "smash" else 0.0
	var T := lerpf(1.18, 0.86, f.skill) * (1.2 if _old() else 1.0)
	var lead := pair and dir > 0                  # 左边这位管着球和台子
	if pair:
		T = lerpf(1.55, 1.15, (f.skill + f.vs.skill) * 0.5) * (1.15 if _old() else 1.0)
		t = f.vs_t + (0.0 if lead else T * 0.5)
	var beat := t / T
	var k := int(floorf(beat))
	var c := beat - floorf(beat)                  # 0 是碰球那一下
	var fore := _fore(k)
	var next := _fore(k + 1)
	var ready := _swing(true, "ready")
	# 拍子：碰球 → 随挥 → 回到中间等着 → 引拍 → 碰球
	var at: Array
	if c < 0.20:
		at = _blend(_swing(fore, "hit"), _swing(fore, "over"), 1.0 - pow(1.0 - c / 0.20, 2.0))
	elif c < 0.46:
		at = _blend(_swing(fore, "over"), ready, smoothstep(0.20, 0.46, c))
	elif c < 0.82:
		at = _blend(ready, _swing(next, "back"), smoothstep(0.48, 0.80, c))
	else:
		at = _blend(_swing(next, "back"), _swing(next, "hit"), pow((c - 0.82) / 0.18, 1.6))
	# 身子：引拍转过去（胯早一点），打出去转回来；重心从后脚送到前脚
	var wind := _beat(c, 0.46, 0.76, 0.80, 0.97) * (1.0 if next else -0.35)
	var hips := _beat(c, 0.42, 0.70, 0.76, 0.92) * (1.0 if next else -0.35)
	var send := maxf(1.0 - smoothstep(0.02, 0.42, c), smoothstep(0.90, 1.0, c)) * (1.0 if (fore if c < 0.5 else next) else -0.3)
	var live := 1.0 - held
	var deep := _beat(c, 0.50, 0.80, 0.84, 1.0)
	var skirt: bool = f.hem != null and float(f.hem.thick) > 0.0
	# 生手直挺挺站着，两脚并着，胳膊夹着；高手扎得低、站得开，身子往前压
	var raw := Rank.raw(f.skill)
	var sure := Rank.sure(f.skill)
	var wide := (1.15 if skirt else 1.75) * (1.0 - 0.45 * raw + 0.22 * sure)
	p.yaw = dir * deg_to_rad(84.0) if pair else f._facing(dir * deg_to_rad(76.0))      # 几乎侧着：台子横在画面里，挡不住人
	p.hips = Vector3(0.05, near * (0.24 * hips - 0.10 * send) * live * (1.0 + 0.4 * big), 0.0)
	p.x = near * hh * (0.30 * hips - 0.22 * send) * live
	var crouch := (0.052 + 0.024 * deep * live + 0.030 * big) * (0.65 if skirt else 1.0) * (1.0 - (0.6 - 0.35 * sure) * held) * (0.6 if _old() else 1.0) * (1.0 - 0.85 * raw + 1.1 * sure)
	f._plant(p, [[near, Vector3(near * hh * wide * 0.80, 0, -0.050 * H), 0.10 * maxf(send, 0.0) * live, 0.30], [-near, Vector3(-near * hh * wide * 0.80, 0, 0.040 * H), 0.0, 0.20]], 0.985, crouch * L)
	f._bend(p, (0.25 - 0.20 * raw + 0.18 * sure) * (1.0 - (0.7 - 0.35 * sure) * held) + 0.05 * deep, near * (0.42 * wind - 0.30 * send) * live * (1.0 + 0.4 * big), near * 0.05 * wind * live, -0.35)
	_add(p, "neck", Vector3(0.0, -near * (0.40 * wind - 0.24 * send) * live - float(dir) * 0.52, 0.0))      # 身子转，眼睛和头还对着球；脸往镜头让一点
	# 球：碰拍 → 碰墙 → 落台 → 回到拍上
	var r := Gear.PING * H
	var from := _racket(_swing(fore, "hit"), near) + Vector3(0, 0, r)
	var to := _racket(_swing(next, "hit"), near) + Vector3(0, 0, r)
	var top := Gear.TABLE.y * H + r
	var wall := Vector3(near * 0.05 * H, top + 0.170 * H, (BOARD_Z + Gear.TABLE.z) * H - r)
	var hop := Vector3(lerpf(wall.x, to.x, 0.55), top, (BOARD_Z + 0.20) * H)
	var ball: Vector3
	if c < 0.26:
		var w := c / 0.26
		ball = from.lerp(wall, w) + Vector3(0, 0.030 * H * 4.0 * w * (1.0 - w), 0)
	elif c < 0.62:
		var w := (c - 0.26) / 0.36
		ball = wall.lerp(hop, w)
		ball.y = lerpf(wall.y, hop.y, w * w)
	else:
		var w := (c - 0.62) / 0.38
		ball = hop.lerp(to, w)
		ball.y = hop.y + (to.y - hop.y) * w + 0.050 * H * 4.0 * w * (1.0 - w)
	var across := Transform3D.IDENTITY
	if pair:
		# 球在两个人的拍子当中来回：过网，落在接球那边的台面上，再弹起来
		across = (f.j.root as Node3D).global_transform.affine_inverse() * (f.vs.j.root as Node3D).global_transform
		var mate: RefCounted = f.vs._everyday().pursuit
		var there: Vector3 = across * (mate._racket(_swing(mate._fore(k + 1 if lead else k), "hit"), -near) + Vector3(0, 0, r))
		var w := fposmod(c * 2.0, 1.0)
		var a0 := from if c < 0.5 else there
		var b0 := there if c < 0.5 else to
		var land := a0.lerp(b0, 0.74)
		land.y = top
		if w < 0.60:
			var q := w / 0.60
			ball = a0.lerp(land, q)
			ball.y += 0.085 * H * 4.0 * q * (1.0 - q)
		else:
			var q := (w - 0.60) / 0.40
			ball = land.lerp(b0, q)
			ball.y += 0.035 * H * 4.0 * q * (1.0 - q)
	var off: Vector3 = f._on_chest(Vector3(-near * 0.115 * H, -0.075 * H, (0.150 + 0.030 * wind) * H))      # 不拿拍的手抬在身前，跟着转
	var off_way := [Vector3(near * 0.30, 0.15, 0.90), Vector3(near * 0.35, -0.80, 0.2)]
	if raw > 0.02:
		off = off.lerp(f._on_hips(Vector3(-near * hh * 1.55, -0.040 * H, 0.030 * H)), raw)      # 空着的手不知道往哪搁，垂着
		off_way = [Vector3(near * 0.30, 0.15, 0.90).lerp(Vector3(-near * 0.10, -1.0, 0.15), raw), Vector3(near * 0.35, -0.80, 0.2).lerp(Vector3(near * 1.0, 0.0, 0.0), raw)]
		for sg: float in [1.0, -1.0]:
			_add(p, "cl_l" if sg > 0.0 else "cl_r", Vector3(0, 0, sg * 0.15 * raw))
	if sure > 0.5:
		p.own_bands = true
	var eye := ball
	p.smile = 0.25 + 0.30 * f.skill
	p.brow_knit = 0.22 * (1.0 - f.skill) + 0.2 * deep * live
	if held > 0.0:
		match what:
			"serve":
				# 手心托着球停一停，抛起来，眼睛跟上去，落下来一拍削出去
				var palm: Vector3 = Vector3(-near * 0.050 * H, 0.560 * H, 0.250 * H)
				var up := clampf((u - 1.15) / 0.72, 0.0, 1.0)
				ball = ball.lerp(palm + Vector3(near * 0.04 * H * up, 0.022 * H + 0.92 * H * up * (1.0 - up), 0.0), held)
				at = _blend(at, _blend(_swing(true, "back"), _swing(true, "hit"), smoothstep(1.62, 1.86, u)), held)
				off = off.lerp(palm + Vector3(0, 0.055 * H * _beat(u, 1.0, 1.18, 1.3, 1.7), 0), held)
				off_way = [Vector3(near * 0.35, 0.05, 0.92), Vector3(0.0, 1.0, 0.0)]
				_add(p, "neck", Vector3(-0.22 * _beat(u, 1.15, 1.45, 1.55, 1.85), 0, 0))
				p.press = 0.4 * _beat(u, 0.4, 0.7, 1.7, 1.9)
			"bounce":
				# 拍面朝上端平，一下一下颠；熟手翻个面接着颠
				var q := u / 0.46
				var w := q - floorf(q)
				var flip := smoothstep(0.35, 0.65, w) if f.skill > 0.45 and int(floorf(q)) % 4 == 2 else 0.0
				var flat := [Vector3(0.050, 0.600 + 0.014 * cos(w * TAU), 0.215), Vector3(-0.35, 0.05, 0.92), Vector3(0.0, 1.0, 0.0).rotated(Vector3(0, 0, 1), 0.5 * sin(flip * PI))]
				at = _blend(at, flat, held)
				ball = ball.lerp(_racket(flat, near) + Vector3(0, r + 0.32 * H * w * (1.0 - w) * (1.35 - 0.35 * f.skill), 0), held)
				_add(p, "neck", Vector3(0.10 * held, 0, 0))
				p.open = 0.15 * held
			"wipe":
				# 球攥在手里，手背抹一把脑门
				var rub := _beat(u, 0.5, 1.0, 1.9, 2.5)
				var sweep := smoothstep(1.0, 1.8, u)
				var rest: Vector3 = f._on_hips(Vector3(-near * (hh * 1.25), 0.060 * H, 0.10 * H))
				off = off.lerp(rest, held).lerp(f._on_head(Vector3(near * lerpf(0.45, -0.62, sweep), 0.44, 1.18)), rub)
				off_way = [Vector3(near * 0.88, 0.25, -0.1), Vector3(0.05, 0.10, 1.0)] if rub > 0.5 else [Vector3(near * 0.2, -0.6, 0.75), Vector3(near * 0.9, -0.2, 0.0)]
				at = _blend(at, [Vector3(0.150, 0.470, 0.120), Vector3(0.20, -0.75, 0.60), Vector3(-0.95, 0.0, 0.25)], held)
				ball = ball.lerp(Vector3(0, -1.0, 0) * H, held)      # 攥着呢，看不见
				p.blink = 0.7 * _beat(u, 1.0, 1.2, 1.7, 2.0)
				p.open = 0.35 * held * (0.5 + 0.5 * sin(u * 6.0))
				p.flush = 0.4 * held
			"miss":
				# 挥空了：球从拍子底下溜过去，扭头看它滚远，不好意思地笑，掏出一个新的
				var by := smoothstep(0.0, 0.55, u)
				var gone := Vector3(near * 0.30 * H, r + 0.18 * H * absf(cos(by * 7.0)) * (1.0 - by), lerpf(0.25, -0.75, by) * H)
				ball = ball.lerp(gone, smoothstep(0.0, 0.12, u))
				if u > 0.9:
					ball = ball.lerp(off + Vector3(0, 0.025 * H, 0.03 * H), smoothstep(2.3, 2.6, u)) if u > 2.3 else Vector3(0, -1.0, 0) * H
				at = _blend(at, _blend(_swing(true, "over"), [Vector3(0.150, 0.470, 0.120), Vector3(0.20, -0.75, 0.60), Vector3(-0.95, 0.0, 0.25)], smoothstep(0.6, 1.2, u)), held)
				var look := _beat(u, 0.25, 0.60, 1.4, 1.9)
				_add(p, "neck", Vector3(0.08, near * 0.75 * look, 0))
				_add(p, "chest", Vector3(0, near * 0.22 * look, 0))
				p.wide = 0.7 * _beat(u, 0.05, 0.2, 0.8, 1.2)
				p.open = 0.45 * _beat(u, 0.05, 0.2, 0.8, 1.2)
				p.smile = lerpf(-0.1, 0.75, smoothstep(1.3, 1.9, u))
				p.flush = 0.6 * _beat(u, 1.0, 1.5, 2.8, 3.4)
				eye = Vector3(near * 0.4, 0.2, 0.3) * H
	if big > 0.0:
		p.brow_knit = 0.4 * big * (1.0 - send)
		p.open = 0.4 * big * maxf(send, 0.0)
		p.smile = lerpf(float(p.smile), 0.85, smoothstep(1.5, 2.1, u))
	# 拍子和两只手
	var a := (at[1] as Vector3).normalized() * Vector3(near, 1, 1)
	var n := (at[2] as Vector3) * Vector3(near, 1, 1)
	n = (n - a * n.dot(a)).normalized()
	var grip := (at[0] as Vector3) * Vector3(near, 1, 1) * H - a * Gear.BLADE * H
	var out := a.cross(n) * near                  # 攥着柄，手指横在柄上：垂直于拍柄，偏着往拍头那边搭
	f._hand(p, near, grip, (out * 0.85 + a * 0.45).normalized(), n, Vector3(near * 0.9, -0.9, -0.35), "grip", "fist")
	f._hand(p, -near, off, off_way[0], off_way[1], Vector3(-near * 1.0, -0.7, -0.3), "palm", "soft")
	p.prop = "paddle"
	p.prop_at = grip
	p.prop_way = Basis(a.cross(n), a, n)
	if not pair:
		p.own_board = Vector3(0, 0, BOARD_Z * H)
		if raw > 0.5:
			p.own_pile_ball = Transform3D(Basis.IDENTITY, Vector3(-near * 0.230, 0.0, 0.020) * H)
		elif sure > 0.5:
			p.own_pile_ball = Transform3D(Basis(Vector3.UP, near * PI * 0.5), Vector3(-near * 0.165, Gear.TABLE.y, BOARD_Z + 0.075) * H)
	elif lead:
		var v := across.origin * Vector3(1, 0, 1)
		p.own_table = Transform3D(Basis(Vector3.UP, atan2(v.x, v.z)) * Basis.from_scale(Vector3(1, 1, maxf(v.length() - 2.0 * BOARD_Z * H, 0.3))), v * 0.5)
	if lead or not pair:
		p.pen_kind = "pingball"
		p.pen_at = ball
	var see: Vector3 = eye - f._on_head(Vector3(0, 0, 0.8))
	if what != "miss" or held < 0.5:
		p.look = Vector2(clampf(see.x * 1.6 / H, -0.5, 0.5), clampf(see.y * 1.1 / H, -0.55, 0.40))


## 拍面正中（root 坐标，米）
func _racket(at: Array, near: float) -> Vector3:
	return (at[0] as Vector3) * Vector3(near, 1, 1) * float(f.height)
