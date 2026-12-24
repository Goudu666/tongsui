extends RefCounted
## 待机小动作：站着没事的时候，隔几秒来一出（idle break）。一出一个关键姿势，两三秒，做完回到这个人自己的站姿。
## 挑哪一出看岁数、季节天气、累不累、饿不饿；洗过牌再发，刚演过的不接着来。
## 姿势都从本人的站姿上长出来（acting3d 的 _from），所以同一出「伸懒腰」，五个岁数、两个人摆出来都不一样。
## 坐标、镜像的规矩和 acting3d.gd 一样：按脸朝右写，x 正数是往外，arm_r 是靠镜头那只手

## who 谁会做；at 哪几个岁数；when 什么时候才做（空 = 随时）；w 多常见；len 多长；rows 从这一出开头算的时间表，名字前头带 @ 的是这里的姿势
const Stands := preload("res://scripts/world3d/stands3d.gd")
const ALL := ["childhood", "teen", "young", "middle", "old"]
const DECK := {
	# 每个人自己的两出（姿势在 acting*.gd 里）
	"fringe": {"who": "qing", "at": ALL, "w": 1.0, "len": 2.4, "rows": [[0.0, 0.55, "fringe", "ease"]]},
	"street": {"who": "qing", "at": ALL, "w": 1.0, "len": 3.5, "rows": [[0.0, 0.8, "street", "ease"]]},
	"tuck": {"who": "mei", "at": ALL, "w": 1.0, "len": 2.2, "rows": [[0.0, 0.50, "tuck", "ease"]]},
	"peek": {"who": "mei", "at": ALL, "w": 1.0, "len": 4.0, "rows": [[0.0, 0.65, "peek", "back"]]},
	# 谁都会的
	"stretch": {"at": ["childhood", "teen", "young", "middle"], "w": 1.0, "len": 4.0,
		"rows": [[0.0, 0.30, "@reach_in", "in"], [0.30, 0.55, "@reach", "ease"], [1.60, 0.45, "@reach_side", "ease"], [2.70, 0.40, "@reach_drop", "snap"]]},
	"shade": {"at": ["teen", "young", "old"], "when": "day", "w": 0.8, "len": 3.2, "rows": [[0.0, 0.35, "@shade", "back"], [1.5, 0.60, "@shade_far", "ease"]]},
	"watch": {"at": ["young", "middle"], "w": 0.9, "len": 2.8, "rows": [[0.0, 0.32, "@watch", "back"], [1.5, 0.35, "@watch_up", "ease"]]},
	"yawn": {"at": ALL, "when": "tired", "w": 4.0, "len": 3.4, "rows": [[0.0, 0.70, "@yawn", "ease"], [2.2, 0.22, "@yawn_end", "snap"]]},
	"belly": {"at": ALL, "when": "hungry", "w": 4.0, "len": 3.2, "rows": [[0.0, 0.45, "@belly", "ease"]]},
	"breath": {"at": ALL, "when": "cold", "w": 3.0, "len": 4.4, "rows": [[0.0, 0.35, "@breath", "ease"], [2.0, 0.30, "@rub", "back"]]},
	"fan": {"at": ALL, "when": "hot", "w": 3.0, "len": 3.6, "rows": [[0.0, 0.40, "@wipe", "ease"], [1.3, 0.35, "@fan", "ease"]]},
	"catch": {"at": ALL, "when": "wet", "w": 4.0, "len": 4.0, "rows": [[0.0, 0.55, "@catch", "ease"], [2.4, 0.40, "@catch_look", "ease"]]},
	"stamp": {"at": ALL, "when": "cold", "w": 3.0, "len": 3.4, "rows": [[0.0, 0.40, "@stamp", "ease"]]},
	# 等人：踮着脚往街那头望，没有，落下来；再换一边望
	"tiptoe": {"at": ["childhood", "teen", "young", "middle"], "w": 1.1, "len": 3.6, "rows": [[0.0, 0.18, "@tiptoe_in", "in"], [0.18, 0.40, "@tiptoe", "back"], [1.55, 0.25, "@tiptoe_down", "snap"], [2.05, 0.45, "@tiptoe_back", "ease"]]},
	# 跑久了停下来：两手撑着膝盖喘，直起腰，长出一口气。不进牌堆，_deal 看 winded 点名要
	"pant": {"at": ALL, "w": 0.0, "len": 4.2, "rows": [[0.0, 0.50, "@pant", "ease"], [2.6, 0.95, "@pant_up", "ease"]]},
	# 小孩：站不住
	"spin": {"who": "mei", "at": ["childhood", "teen"], "w": 1.3, "len": 2.6, "rows": [[0.0, 0.22, "@wind", "in"], [0.22, 0.20, "@spin", "snap"], [1.05, 0.14, "@spin_land", "snap"], [1.25, 0.25, "@spin_end", "back"]]},
	"ants": {"at": ["childhood"], "when": "dry", "w": 1.3, "len": 5.4, "rows": [[0.0, 0.42, "@ants", "ease"], [4.6, 0.30, "@ants_up", "snap"]]},
	"plane": {"who": "qing", "at": ["childhood"], "w": 1.2, "len": 3.8, "rows": [[0.0, 0.18, "@wind", "in"], [0.18, 0.28, "@plane", "back"]]},
	"hop": {"at": ["childhood"], "w": 1.0, "len": 2.6, "rows": [[0.0, 0.16, "@hop_in", "in"], [0.16, 0.18, "@hop", "back"]]},
	# 少年、青年
	"pebble": {"who": "qing", "at": ["childhood", "teen", "young"], "w": 1.1, "len": 2.8, "rows": [[0.0, 0.30, "@kick_back", "in"], [0.32, 0.10, "@kick", "snap"], [0.85, 0.40, "@kick_see", "ease"]]},
	"nape": {"who": "qing", "at": ["childhood", "young"], "w": 1.2, "len": 4.2, "rows": [[0.0, 0.42, "@nape", "back"], [2.2, 0.50, "@nape_sky", "ease"]]},
	"hum": {"who": "mei", "at": ["teen", "young", "middle"], "w": 1.2, "len": 4.6, "rows": [[0.0, 0.35, "@hum", "ease"]]},
	"skirt": {"who": "mei", "at": ["teen", "young"], "w": 0.9, "len": 2.8, "rows": [[0.0, 0.32, "@skirt", "ease"], [1.6, 0.35, "@skirt_see", "back"]]},
	"heel": {"who": "mei", "at": ["childhood", "teen"], "w": 1.0, "len": 4.0, "rows": [[0.0, 0.35, "@heel", "ease"]]},
	"circle": {"who": "mei", "at": ["teen", "young"], "w": 1.1, "len": 4.2, "rows": [[0.0, 0.45, "@circle", "ease"]]},
	"crouch": {"who": "qing", "at": ["teen", "young", "middle"], "when": "dry", "w": 0.8, "len": 7.0, "rows": [[0.0, 0.50, "@crouch_in", "ease"], [0.42, 0.75, "@crouch", "ease"], [5.4, 0.95, "@crouch_up", "ease"]]},
	# 心情：低落的叹口气、拿脚尖蹭地、抬头望一望远处；高兴的踮着脚颠两下、自己偷着乐
	"sigh": {"at": ALL, "when": "low", "w": 6.0, "len": 3.8, "rows": [[0.0, 0.75, "@sigh_in", "ease"], [0.95, 0.40, "@sigh_out", "ease"]]},
	"scuff": {"at": ["childhood", "teen", "young"], "when": "low", "w": 4.0, "len": 4.4, "rows": [[0.0, 0.45, "@scuff", "ease"]]},
	"far": {"at": ALL, "when": "low", "w": 4.0, "len": 4.6, "rows": [[0.0, 0.80, "@far", "ease"]]},
	"bob": {"at": ALL, "when": "high", "w": 3.0, "len": 2.6, "rows": [[0.0, 0.25, "@bob", "back"]]},
	"giggle": {"at": ALL, "when": "high", "w": 3.0, "len": 3.0, "rows": [[0.0, 0.35, "@giggle", "ease"]]},
	# 中年、老年：身上的零件要动一动
	"neck": {"who": "qing", "at": ["young", "middle"], "w": 1.1, "len": 3.8, "rows": [[0.0, 0.40, "@neck", "ease"]]},
	"collar": {"at": ["middle"], "w": 1.0, "len": 2.8, "rows": [[0.0, 0.32, "@collar", "back"], [1.7, 0.30, "@collar_end", "back"]]},
	"thump": {"at": ["old"], "w": 1.4, "len": 4.0, "rows": [[0.0, 0.50, "@thump", "ease"]]},
	"swing": {"at": ["old"], "w": 1.2, "len": 5.2, "rows": [[0.0, 0.40, "@swing", "ease"]]},
	# 上了岁数的动作慢，可是整个身子都跟着：扭过身去看一眼来路、原地倒两步、摸兜找钥匙、捶肩膀、抻抻前襟、脚跟脚尖来回倒
	"round": {"at": ["middle", "old"], "w": 1.3, "len": 5.0, "rows": [[0.0, 0.95, "@round", "ease"], [2.3, 1.10, "@round_back", "ease"]]},
	"pace": {"at": ["middle", "old"], "w": 1.3, "len": 5.4, "rows": [[0.0, 0.80, "@pace_a", "ease"], [1.8, 0.90, "@pace_b", "ease"], [3.6, 0.80, "@pace_a", "ease"]]},
	"keys": {"who": "qing", "at": ["middle"], "w": 1.4, "len": 5.2, "rows": [[0.0, 0.45, "@keys_side", "ease"], [1.5, 0.55, "@keys_chest", "ease"], [3.2, 0.40, "@keys_got", "back"]]},
	"rock": {"who": "qing", "at": ["old"], "w": 1.4, "len": 5.6, "rows": [[0.0, 0.70, "@rock", "ease"]]},
	"shoulder": {"who": "mei", "at": ["middle", "old"], "w": 1.4, "len": 4.8, "rows": [[0.0, 0.65, "@shoulder", "ease"], [3.4, 0.60, "@shoulder_end", "ease"]]},
	"smooth": {"who": "mei", "at": ["middle", "old"], "w": 1.3, "len": 4.2, "rows": [[0.0, 0.60, "@smooth", "ease"], [1.0, 1.10, "@smooth_down", "ease"], [2.7, 0.55, "@smooth_see", "ease"]]},
}
## 心里难受的时候没心思做的
const PLAYFUL := ["circle", "street", "peek", "spin", "plane", "hop", "pebble", "hum", "skirt", "heel", "swing", "stretch", "ants"]
## 动静大的：蹲下去、转起来、满地走。半身人像里（f.posed）不做，不然人就掉出画外了
const BIG := ["ants", "spin", "plane", "hop", "pebble", "swing", "stretch", "heel", "skirt", "crouch", "pant", "circle", "stamp"]
## 换一次重心、换一种站法：[多大的机会, 走多久, 歇多久]。岁数越大走得越慢，歇得越久
const SHIFT := {"childhood": [0.35, 0.65, 2.0], "teen": [0.35, 0.65, 2.0], "young": [0.35, 0.70, 2.1], "middle": [0.50, 0.95, 2.3], "old": [0.50, 1.25, 2.8]}
## acting*.gd 的 _live_idle 是照老时间表写的：这四出各自从第几秒开始
const WAS := {"fringe": 4.2, "street": 10.5, "tuck": 3.8, "peek": 9.2}

var a: RefCounted   ## 演员（acting3d.gd 或它的子类）
var f: Node3D
var now := ""       ## 这会儿在演哪一出
var start := 0.0    ## 从这一轮的第几秒开始演
var rows: Array = []
var span := 0.0
var stand := ""     ## 这会儿用哪种站法（stands3d.gd）；"" 是平常那一种
var stands: RefCounted
var glum := false   ## 这一轮是不是耷拉着站
var left := INF     ## 还有几秒开始演下一出；负的是已经在演了
var _t0 := 0.0
var _last: Array = []
var _calm := false
var _was_base := ""
var _rng := RandomNumberGenerator.new()


func _init(actor: RefCounted) -> void:
	a = actor
	f = a.f
	stands = Stands.new(actor)
	_rng.seed = hash(f.role + f.stage) + int(f._seed * 1000.0)


## 站了 t 秒了：轮到哪一段，返回这一段走了多久。站着的一段里先稳稳站住，换一次重心，再演一出
func tick(t: float) -> float:
	if f.calm != _calm:  # 忽然静下来（或者不用静了）：手上那出不演完，就地站住
		_calm = f.calm
		_t0 = t
		_deal(true)
	if rows.is_empty() or t < _t0:
		_t0 = 0.0
		_deal(true)
	while t - _t0 >= span:
		_t0 += span
		_deal(false)
	left = start - (t - _t0)
	return t - _t0


## 旁边那位正好也要在这一下动手：让他先，自己晚一点。两个人一起动像提线木偶
func _give_way(hold: float) -> float:
	var o: Node3D = f.partner if is_instance_valid(f.partner) else null
	if o == null or o.muscles == null or not f.mate.is_finite():
		return 0.0
	var gap: float = hold - float(o._actor().deck.left)
	return 0.9 - gap if absf(gap) < 0.9 else 0.0


func _deal(first: bool) -> void:
	glum = f.felt < (-0.30 if glum else -0.42)
	if not first:
		stand = "" if glum or _calm else stands.next(stand, _rng)
	now = pick()
	if first and f.winded > 2.5 and f.stage != "old" and _hand_free(DECK.pant):
		now = "pant"
		f.winded = 0.0
	_last.append(now)
	if _last.size() > 4:
		_last.pop_front()
	var home := base()
	var hold := _rng.randf_range(1.4, 2.2) if first else _rng.randf_range(1.6, 2.8)
	var turn: Array = SHIFT[f.stage]
	# 上一轮收在哪副站相，就从哪副接着走过来。少了头一行，换站法那一格手会直接闪到新地方
	rows = [[0.0, 0.0, home if first or _was_base == "" else _was_base, "ease"]]
	if not first:
		rows.append([0.0, turn[1], home, "ease"])
	_was_base = home
	if not first and stand == "" and _rng.randf() < turn[0]:
		rows.append([hold, turn[1], "@glum_shift" if glum else "@shift", "ease"])     # 重心倒到另一条腿上，歇一会儿再倒回来
		hold += _rng.randf_range(turn[2], turn[2] + 1.2)
		rows.append([hold, turn[1] * 0.92, home, "ease"])
		hold += turn[1] + 0.35
	if now == "pant":
		hold = 0.35
	elif not first:
		hold += _give_way(hold)
	start = hold
	if _calm:  # 只站着，倒倒重心
		span = hold
		return
	for r: Array in DECK[now].rows:
		rows.append([start + float(r[0]), r[1], r[2], r[3]])
	var end := start + float(DECK[now].len)
	rows.append([end, turn[1] * 0.75, home, "ease"])
	span = end + turn[1] * 0.75 + 0.35


## 只演这一出（看图、量数用），name = "" 就一直站着。at 是演员这会儿的钟
func only(name: String, at := 0.0) -> void:
	now = name if name != "" else ("fringe" if f.role == "qing" else "tuck")
	_t0 = at
	glum = f.felt < -0.42
	span = 1e6
	start = 0.5 if name != "" else span
	rows = [[0.0, 0.0, base(), "ease"]]
	if name != "":
		for r: Array in DECK[name].rows:
			rows.append([start + float(r[0]), r[1], r[2], r[3]])
		rows.append([start + float(DECK[name].len), 0.45, base(), "ease"])


## 发牌。对得上时候的几出（冷、热、累、饿、下雨）比别的重得多
func pick() -> String:
	var pool: Array = []
	var sum := 0.0
	for k: String in DECK:
		var d: Dictionary = DECK[k]
		if not f.stage in d.at or d.get("who", f.role) != f.role or k in _last or (f.posed and k in BIG) or not _when(str(d.get("when", ""))):
			continue
		if f.felt < -0.25 and k in PLAYFUL or k == _partner_now() or not _hand_free(d) or f.bag != null and f.bag.clashes(k):
			continue
		sum += float(d.w)
		pool.append([k, sum])
	var x := _rng.randf() * sum
	for q: Array in pool:
		if x <= q[1]:
			return q[0]
	return "fringe" if f.role == "qing" else "tuck"


## 手里拎着包的时候，要用到那只手的不演
func _hand_free(d: Dictionary) -> bool:
	if f.bag == null or not f.bag.holding():
		return true
	var n: String = "arm_" + f.bag.arm()
	var own: Dictionary = a._key(home())[n]
	for r: Array in d.rows:
		if a._key(r[2])[n] != own:
			return false
	return true


## 旁边那位正在演的那一出：自己不跟着演同一出，不然像两个人对着照镜子
func _partner_now() -> String:
	var o: Node3D = f.partner if is_instance_valid(f.partner) else null
	return str(o._actor().deck.now) if o != null and o.muscles != null and o._actor() != null else ""


func _when(what: String) -> bool:
	var air: Dictionary = f.air
	match what:
		"":
			return true
		"day":
			return not bool(air.get("night", false)) and str(air.get("weather", "")) == ""
		"dry":
			return str(air.get("weather", "")) == ""
		"cold":
			return str(air.get("season", "")) == "winter" and not bool(air.get("inside", false))
		"hot":
			return str(air.get("season", "")) == "summer" and str(air.get("weather", "")) == ""
		"wet":
			return str(air.get("weather", "")) in ["rain", "snow"] and not bool(air.get("inside", false))
		"tired":
			return float(air.get("energy", 60.0)) < 32.0
		"low":
			return f.felt < -0.35
		"high":
			return f.felt > 0.45
		"hungry":
			return float(air.get("hunger", 60.0)) < 32.0
	return false


func home() -> String:
	return "slouch" if f.role == "qing" else "pop"


## 这会儿怎么站着：心里难受的时候换一副站相，过去了再换回来
func base() -> String:
	if glum:
		return "@glum"
	if _calm:
		return "@still" if _girl() else home()
	return "@stand_" + stand if stand != "" else home()


func key(name: String) -> Dictionary:
	return stands.key(name.substr(6)) if name.begins_with("stand_") else call("_" + name)


func _of(change: Dictionary) -> Dictionary:
	return a._from(home(), change)


## 停住时还在动的那一层。t 从这一出开头算起
func live(p: Dictionary, t: float, dir: int) -> void:
	if t > 0.0 and has_method("_do_" + now):
		call("_do_" + now, p, t, dir)


# ======================================================================
# 摆手的几个常用地方
# ======================================================================

func _arm(on: String, at: Vector3, fd: Vector3, pn: Vector3, pl: Vector3, point := "palm", grip := "relax") -> Dictionary:
	return {"on": on, "at": at, "fd": fd, "pn": pn, "pl": pl, "point": point, "grip": grip}


## 吊着的胳膊：肩、肘、手腕三个角
func _hang(sh: Vector3, el: Vector3, hand := Vector3(-0.08, -0.25, -0.05), grip := "relax") -> Dictionary:
	return {"sh": sh, "el": el, "hand": hand, "grip": grip}


func _girl() -> bool:
	return f.role == "mei"


# ======================================================================
# 关键姿势
# ======================================================================

## 换重心：胯、胸、头三道斜线一起翻过来
func _shift() -> Dictionary:
	var q: Dictionary = a._key(home())
	var flip := func(v: Vector3, k: float) -> Vector3: return Vector3(v.x, v.y, -v.z * k)
	return _of({"hips": flip.call(q.hips, 0.75), "spine": flip.call(q.spine, 0.75), "chest": flip.call(q.chest, 0.7), "head": flip.call(q.head, 0.6), "x": -float(q.x) * 0.7,
		"look": Vector2(0.12, 0.05)})


## 难受时的站相。小满：手插得更深，背弯下去，头垂着，拿脚边的地看；阿蘅：两只脚并着，一只手攥着另一条胳膊，整个人往里收
func _glum() -> Dictionary:
	if _girl():
		return _of({"hips": Vector3(0.02, 0.04, -0.07), "spine": Vector3(0.02, 0.0, 0.06), "chest": Vector3(0.16, -0.06, 0.05), "neck": Vector3(0.08, -0.04, 0.02), "head": Vector3(0.10, -0.08, 0.10), "x": -0.014, "z": 0.030,
			"ft_r": [0.45, 0.0, -0.004, 0.0, 0.02], "ft_l": [0.42, 0.0, 0.035, 0.0, -0.04], "cl_l": Vector3(0, -0.18, -0.06), "cl_r": Vector3(0, -0.18, 0.0),
			"arm_l": _hang(Vector3(0.0, 0.10, 0.07), Vector3(-0.14, 0, 0)), "arm_r": a.show._to_arm(),
			"face": {"smile": -0.45, "ache": 0.7, "brow_up": 0.5, "blink": 0.12}, "look": Vector2(-0.05, -0.50)})
	return _of({"hips": Vector3(-0.03, 0.06, -0.07), "spine": Vector3(0.02, 0.0, 0.06), "chest": Vector3(0.30, -0.06, 0.06), "neck": Vector3(0.12, -0.04, 0.0), "head": Vector3(0.12, -0.06, 0.06), "x": -0.012,
		"ft_l": [0.72, 0.0, 0.020, 0.0, 0.16], "cl_l": Vector3(0, -0.22, 0.0), "cl_r": Vector3(0, -0.22, 0.04),
		"face": {"smile": -0.40, "smirk": 0.0, "ache": 0.6, "brow_up": 0.4, "blink": 0.14}, "look": Vector2(0.05, -0.55)})


## 静静站着（送别、一个人的早上）：不叉腰、不歪胯，一只手搭着另一条胳膊。平时那副俏皮的站相，这时候看着像不当回事
func _still() -> Dictionary:
	return _of({"hips": Vector3(0.0, 0.03, -0.03), "spine": Vector3(0.0, 0.0, 0.025), "chest": Vector3(0.04, -0.04, 0.02), "head": Vector3(0.02, -0.04, 0.03), "x": -0.006,
		"arm_l": _hang(Vector3(0.0, 0.10, 0.07), Vector3(-0.14, 0, 0)), "arm_r": a.show._to_arm()})


func _on_glum(change: Dictionary) -> Dictionary:
	return a._from("@glum", change)


func _glum_shift() -> Dictionary:
	return _on_glum({"hips": Vector3(0.0, 0.0, 0.06), "spine": Vector3(0.03, 0.0, -0.05), "head": Vector3(0.10, 0.06, -0.06), "x": 0.014, "look": Vector2(0.15, -0.50)})


## 叹气：肩膀跟着一口气提到耳朵边，停一下，一下子放掉
func _sigh_in() -> Dictionary:
	return _on_glum({"spine": Vector3(-0.07, 0.0, 0.05), "chest": Vector3(-0.02, -0.04, 0.05), "neck": Vector3(0.0, -0.04, 0.0), "head": Vector3(-0.02, -0.06, 0.06), "cl_l": Vector3(0, -0.04, 0.24), "cl_r": Vector3(0, -0.04, 0.24),
		"face": {"smile": -0.25, "ache": 0.7, "brow_up": 0.6, "blink": 0.55}, "look": Vector2(0.0, -0.10)})


func _sigh_out() -> Dictionary:
	return _on_glum({"drop": 0.018, "cl_l": Vector3(0, -0.24, -0.16), "cl_r": Vector3(0, -0.24, -0.14), "face": {"smile": -0.40, "ache": 0.8, "round": 0.45, "open": 0.16, "blink": 0.35}, "look": Vector2(0.10, -0.60)})


func _scuff() -> Dictionary:
	return _on_glum({"x": -0.024, "ft_l": [0.80, 0.0, 0.085, 0.10, 0.05], "look": Vector2(0.12, -0.65)})


## 抬头望一眼远处，没看见什么，又垂下来
func _far() -> Dictionary:
	return _on_glum({"spine": Vector3(-0.05, 0.02, 0.05), "chest": Vector3(0.08, 0.08, 0.05), "neck": Vector3(-0.02, 0.10, 0.0), "head": Vector3(-0.06, 0.14, 0.04), "face": {"smile": -0.20, "ache": 0.8, "brow_up": 0.6}, "look": Vector2(0.35, 0.28)})


## 高兴得站不住：踮着脚颠两下
func _bob() -> Dictionary:
	return _of({"spine": Vector3(-0.09, 0.0, 0.03), "chest": Vector3(-0.05, -0.06, 0.03), "neck": Vector3(0.0, -0.06, 0.0), "head": Vector3(-0.03, -0.10, -0.12), "x": 0.0, "z": 0.036, "cl_l": Vector3(0, 0.04, 0.10), "cl_r": Vector3(0, 0.04, 0.10),
		"ft_r": [0.50, 0.0, 0.0, 0.0, 0.10], "ft_l": [0.55, 0.0, 0.015, 0.0, 0.12], "face": {"smile": 1.0, "happy": 0.40, "brow_up": 0.50, "open": 0.15}, "look": Vector2(-0.22, 0.08)})


## 想起什么来，自己偷着乐：手背挡着嘴，肩膀一抖一抖
func _giggle() -> Dictionary:
	return _of({"spine": Vector3(0.0, 0.0, 0.04), "chest": Vector3(0.10, -0.06, 0.04), "neck": Vector3(0.03, -0.06, 0.0), "head": Vector3(0.04, -0.10, -0.12), "cl_r": Vector3(0, -0.08, 0.16), "arm_r": a.show._to_mouth(),
		"face": {"smile": 0.95, "happy": 0.80, "brow_up": 0.35, "flush": 0.30}, "look": Vector2(-0.15, -0.15)})


## 伸懒腰：先缩一下，两只手扣在头顶往上抻，脚跟都踮起来了；再往一边弯；一松劲，胳膊掉下来
func _up_arm() -> Dictionary:
	# 胳膊有多长就抻多高：小孩胳膊短、头大，两只手只够到头顶上一点
	var y: float = {"childhood": 1.75, "teen": 2.75}.get(f.stage, 2.95 if not _girl() else 2.65)
	# 这个高度是拿头当尺子量的。画出来的头放大了，胳膊可没跟着长，得按原来的尺子算回去
	var low := float(f._spec.head_c[1]) / (float(f._spec.hr) * 1.15) - 0.087
	y = (y + low) / float(f._spec.get("big", 1.0)) - low
	return _arm("head", Vector3(0.10, y, -0.05), Vector3(-0.70, 0.70, 0.0), Vector3(0.0, 1.0, 0.1), Vector3(1.0, 0.1, 0.25), "palm", "flat")


## 起头：手从兜里出来，攥着松拳头提到肩膀两边，肘往外张着，脖子一缩。
## 走两边不走身前：从身前举上去，手指头先悬在肚子前头，再整个从脸上划过去
func _reach_in() -> Dictionary:
	var h := _arm("chest", Vector3(f._spec.hip_half * 1.55, float(f._spec.torso) * 0.52, 0.045 * f.height), Vector3(-0.25, 1.0, 0.15), Vector3(-0.35, 0.0, -1.0), Vector3(1.0, -0.75, -0.25), "wrist", "fist")
	return _of({"drop": 0.03, "spine": Vector3(0.08, 0, 0), "chest": Vector3(0.10, 0, 0), "head": Vector3(0.08, -0.06, 0), "cl_l": Vector3(0, 0, 0.14), "cl_r": Vector3(0, 0, 0.14), "arm_l": h, "arm_r": h.duplicate(),
		"face": {"smile": 0.1, "blink": 0.5}, "look": Vector2(0, -0.2)})


func _reach() -> Dictionary:
	return _of({
		"hips": Vector3(-0.10, 0.06, 0.0), "spine": Vector3(-0.12, 0, 0.02), "chest": Vector3(-0.14, -0.04, 0.02), "neck": Vector3(-0.04, -0.06, 0.0), "head": Vector3(-0.10, -0.08, -0.04), "x": 0.0, "z": 0.045,
		"ft_r": [0.60, 0.0, -0.01, 0.45, 0.10], "ft_l": [0.70, 0.0, 0.01, 0.42, 0.14], "cl_l": Vector3(0, 0, 0.32), "cl_r": Vector3(0, 0, 0.32), "arm_l": _up_arm(), "arm_r": _up_arm(),
		"face": {"smile": 0.15, "open": 0.55, "blink": 1.0, "brow_up": 0.7}, "look": Vector2(0, 0.3)})


func _reach_side() -> Dictionary:
	var q := _reach()
	q.merge({"hips": Vector3(-0.06, 0.06, -0.14), "spine": Vector3(-0.08, 0, 0.16), "chest": Vector3(-0.08, -0.04, 0.22), "head": Vector3(-0.04, -0.08, 0.06), "x": -0.02,
		"ft_r": [0.55, 0.0, -0.01, 0.0, 0.12], "ft_l": [0.90, 0.0, 0.01, 0.15, 0.20], "face": {"smile": 0.35, "open": 0.10, "blink": 1.0, "brow_up": 0.5}}, true)
	return q


func _reach_drop() -> Dictionary:
	var arm := _hang(Vector3(0.10, 0.0, 0.30), Vector3(-0.20, 0, 0), Vector3(0.10, -0.2, 0.1), "open")
	return _of({"drop": 0.045, "spine": Vector3(0.05, 0, 0.02), "chest": Vector3(0.16, -0.05, 0.02), "neck": Vector3(0.04, -0.06, 0), "head": Vector3(0.02, -0.10, -0.06), "cl_l": Vector3(0, -0.06, -0.06), "cl_r": Vector3(0, -0.06, -0.06),
		"arm_l": arm, "arm_r": arm.duplicate(), "face": {"smile": 0.70, "open": 0.15, "happy": 0.45, "brow_up": 0.3}, "look": Vector2(-0.22, 0.05)})


## 搭凉棚：手横在眉毛上头往街那边望，看不清，再探出去一点
func _shade() -> Dictionary:
	return _of({"neck": Vector3(-0.02, 0.02, 0), "head": Vector3(-0.04, 0.02, -0.03), "cl_r": Vector3(0, 0, 0.20),
		"arm_r": _arm("head", Vector3(0.62, 0.30, 1.22), Vector3(-0.90, 0.16, 0.10), Vector3(0.05, -0.90, -0.35), Vector3(1.0, -0.55, 0.25), "palm", "flat"),
		"face": {"squint": 0.45, "smile": 0.10, "brow_up": 0.15}, "look": Vector2(0.25, 0.10)})


func _shade_far() -> Dictionary:
	var q := _shade()
	q.merge({"hips": Vector3(0.05, 0.0, 0.06), "spine": Vector3(0.06, 0.04, -0.05), "chest": Vector3(0.08, 0.12, -0.05), "neck": Vector3(-0.08, 0.06, 0), "head": Vector3(-0.06, 0.06, 0.05), "x": 0.022,
		"ft_r": [0.75, 0.0, 0.035, 0.0, 0.20], "ft_l": [0.70, 0.0, -0.045, 0.35, 0.20], "face": {"squint": 0.20, "brow_up": 0.55, "open": 0.10, "smile": 0.15}, "look": Vector2(0.35, 0.08)}, true)
	return q


## 看表：胳膊一抬，袖口往后一抖，低头看；再抬头望一眼路口
func _watch() -> Dictionary:
	return _of({"chest": Vector3(0.10, -0.06, 0.04), "neck": Vector3(0.08, -0.04, 0.0), "head": Vector3(0.12, -0.02, 0.05), "cl_l": Vector3(0, -0.10, 0.12),
		"arm_l": _arm("chest", Vector3(0.020, -0.020, 0.250), Vector3(-0.96, 0.16, 0.05), Vector3(0.0, -0.75, -0.65), Vector3(1.0, -0.30, 0.10), "wrist", "drape"),
		"face": {"smile": 0.0, "brow_up": 0.10, "brow_knit": 0.15}, "look": Vector2(0.12, -0.45)})


func _watch_up() -> Dictionary:
	var q := _watch()
	q.merge({"chest": Vector3(0.04, 0.10, -0.03), "neck": Vector3(-0.04, 0.20, 0.0), "head": Vector3(-0.05, 0.22, 0.03),
		"arm_l": _arm("chest", Vector3(0.060, -0.085, 0.220), Vector3(-0.92, -0.10, 0.20), Vector3(0.0, -0.75, -0.65), Vector3(1.0, -0.50, 0.0), "wrist", "drape"),
		"face": {"smile": 0.05, "brow_up": 0.35, "squint": 0.15}, "look": Vector2(0.35, 0.08)}, true)
	return q


## 打哈欠：手背挡着嘴，眼睛全闭上，肩膀提到耳朵边；完了甩一下头
func _yawn() -> Dictionary:
	return _of({"spine": Vector3(-0.10, 0, 0.03), "chest": Vector3(-0.06, -0.06, 0.03), "neck": Vector3(-0.04, -0.06, 0), "head": Vector3(-0.10, -0.08, 0.10), "cl_l": Vector3(0, 0, 0.16), "cl_r": Vector3(0, -0.06, 0.22),
		"arm_r": _arm("head", Vector3(0.20, -0.98, 1.42), Vector3(-0.72, 0.68, 0.0), Vector3(0.1, 0.0, 1.0), Vector3(0.8, -1.0, 0.1), "palm", "drape"),
		"face": {"open": 0.95, "round": 0.4, "blink": 1.0, "brow_up": 0.9}, "look": Vector2(0, 0.1)})


func _yawn_end() -> Dictionary:
	return _of({"drop": 0.015, "head": Vector3(0.06, -0.06, 0.02), "cl_l": Vector3(0, -0.1, -0.05), "cl_r": Vector3(0, -0.1, -0.05), "face": {"smile": 0.0, "blink": 0.45, "brow_up": 0.35, "brow_knit": 0.1}, "look": Vector2(-0.1, -0.2)})


## 饿了：手捂着肚子，低头看看它
func _belly() -> Dictionary:
	var hip: float = f._spec.hip_half
	return _of({"hips": Vector3(0.03, 0.06, -0.05), "spine": Vector3(0.06, 0, 0.04), "chest": Vector3(0.12, -0.04, 0.04), "neck": Vector3(0.08, -0.04, 0), "head": Vector3(0.10, -0.04, 0.10), "cl_r": Vector3(0, -0.10, 0.0),
		"arm_r": _arm("hips", Vector3(-0.004, 0.115 * f.height, hip + 0.055), Vector3(-0.92, 0.12, 0.10), Vector3(0, 0, -1), Vector3(1.0, -0.5, -0.1), "palm", "drape"),
		"face": {"smile": -0.35, "brow_up": 0.75, "round": 0.2}, "look": Vector2(0.05, -0.50)})


## 天冷：两只手拢在嘴边哈气，再搓一搓
func _breath() -> Dictionary:
	var h := _arm("head", Vector3(0.26, -1.10, 1.46), Vector3(-0.42, 0.88, 0.02), Vector3(-0.72, 0.05, -0.68), Vector3(0.75, -1.0, 0.0), "palm", "cup")
	return _of({"spine": Vector3(0.05, 0, 0.02), "chest": Vector3(0.10, -0.06, 0.02), "neck": Vector3(0.06, -0.06, 0), "head": Vector3(0.08, -0.06, 0.03), "cl_l": Vector3(0, -0.06, 0.24), "cl_r": Vector3(0, -0.06, 0.24), "arm_l": h, "arm_r": h.duplicate(),
		"ft_r": [0.45, 0.0, 0.0, 0.0, 0.02], "ft_l": [0.50, 0.0, 0.01, 0.0, 0.02], "face": {"round": 0.9, "open": 0.25, "blink": 0.20, "brow_up": 0.4, "flush": 0.35}, "look": Vector2(0, -0.35)})


func _rub() -> Dictionary:
	var h := _arm("chest", Vector3(0.012, 0.010, 0.215), Vector3(-0.10, 0.92, 0.30), Vector3(-1.0, 0.0, -0.05), Vector3(0.95, -0.75, 0.0), "palm", "flat")
	return _of({"drop": 0.015, "chest": Vector3(0.08, -0.06, 0.02), "head": Vector3(-0.02, -0.10, -0.06), "cl_l": Vector3(0, -0.06, 0.26), "cl_r": Vector3(0, -0.06, 0.26), "arm_l": h, "arm_r": h.duplicate(),
		"ft_r": [0.45, 0.0, 0.0, 0.0, 0.02], "ft_l": [0.50, 0.0, 0.01, 0.0, 0.02], "face": {"smile": 0.55, "happy": 0.35, "brow_up": 0.3, "flush": 0.40}, "look": Vector2(-0.22, 0.05)})


## 天热：手背抹一把额头，再拿手当扇子扇
func _wipe() -> Dictionary:
	return _of({"neck": Vector3(-0.02, -0.04, 0), "head": Vector3(-0.08, -0.04, 0.10), "cl_r": Vector3(0, 0, 0.18),
		"arm_r": _arm("head", Vector3(0.22, 0.72, 1.12), Vector3(-0.95, 0.15, 0.0), Vector3(0.0, 0.25, 0.95), Vector3(1.0, -0.35, 0.2), "palm", "drape"),
		"face": {"squint": 0.5, "open": 0.18, "brow_knit": 0.15, "flush": 0.3}, "look": Vector2(0, 0.15)})


func _fan() -> Dictionary:
	return _of({"spine": Vector3(-0.08, 0, 0.04), "chest": Vector3(-0.02, -0.06, 0.05), "head": Vector3(-0.12, -0.10, -0.10), "cl_r": Vector3(0, 0, 0.10),
		"arm_r": _arm("head", Vector3(1.75, -1.05, 1.10), Vector3(-0.10, 0.98, 0.10), Vector3(-0.85, 0.0, -0.50), Vector3(0.7, -1.0, 0.0), "palm", "flat"),
		"face": {"squint": 0.30, "open": 0.22, "smile": 0.15, "flush": 0.3}, "look": Vector2(-0.10, 0.20)})


## 伸手接雨、接雪：手心朝上探出去，仰头看天；再低头看手心
func _catch() -> Dictionary:
	return _of({"hips": Vector3(-0.02, 0.06, -0.06), "chest": Vector3(-0.04, 0.04, 0.05), "neck": Vector3(-0.08, 0.04, 0), "head": Vector3(-0.14, 0.04, -0.05), "cl_r": Vector3(0, -0.10, 0.10),
		"arm_r": _arm("chest", Vector3(0.200, 0.060, 0.430), Vector3(0.10, 0.18, 0.95), Vector3(-0.1, 0.97, -0.1), Vector3(0.6, -1.0, -0.2), "palm", "open"),
		"face": {"smile": 0.45, "brow_up": 0.75, "open": 0.15}, "look": Vector2(0.10, 0.55)})


func _catch_look() -> Dictionary:
	var q := _catch()
	q.merge({"chest": Vector3(0.04, -0.02, 0.05), "neck": Vector3(0.06, -0.06, 0), "head": Vector3(0.08, -0.10, -0.10), "face": {"smile": 0.70, "brow_up": 0.4}, "look": Vector2(-0.18, -0.40),
		"arm_r": _arm("chest", Vector3(0.150, 0.040, 0.340), Vector3(-0.10, 0.25, 0.92), Vector3(-0.1, 0.97, -0.2), Vector3(0.6, -1.0, -0.2), "palm", "cup")}, true)
	return q


## 转圈：先往反方向拧紧，胳膊张开转出去，裙子飘起来；落稳了往前一探头
func _wind() -> Dictionary:
	return _of({"drop": 0.06, "hips": Vector3(0.05, -0.10, 0), "spine": Vector3(0.05, -0.20, 0), "chest": Vector3(0.06, -0.30, 0), "neck": Vector3(-0.04, 0.10, 0), "head": Vector3(-0.04, 0.10, 0), "x": 0.0,
		"ft_r": [0.6, 0.0, 0.0, 0.1, 0.1], "ft_l": [0.6, 0.0, 0.01, 0.1, 0.1], "arm_l": _hang(Vector3(-0.3, 0.2, 0.35), Vector3(-0.7, 0, 0)), "arm_r": _hang(Vector3(0.3, 0.0, 0.35), Vector3(-0.7, 0, 0)),
		"face": {"smile": 0.6, "brow_up": 0.7}})


func _spin() -> Dictionary:
	var out := _hang(Vector3(-0.10, 0.1, 1.28), Vector3(-0.22, 0, 0), Vector3(0.10, 0.6, 0.25), "open")
	return _of({"hips": Vector3(-0.03, 0, 0), "spine": Vector3(-0.08, 0, 0.03), "chest": Vector3(-0.06, 0, 0.03), "neck": Vector3(0, 0, 0), "head": Vector3(-0.08, 0, 0.10), "x": 0.0, "z": 0.012,
		"ft_r": [0.30, 0.0, 0.0, 0.75, 0.0], "ft_l": [0.35, 0.060, -0.08, 0.95, 0.05], "arm_l": out, "arm_r": out.duplicate(), "face": {"smile": 1.0, "open": 0.55, "happy": 0.85, "brow_up": 0.6}, "look": Vector2.ZERO})


func _spin_land() -> Dictionary:
	var out := _hang(Vector3(0.10, 0.1, 0.75), Vector3(-0.35, 0, 0), Vector3(0.10, 0.3, 0.35), "open")
	return _of({"drop": 0.07, "hips": Vector3(0.06, 0.06, 0), "chest": Vector3(0.04, -0.06, 0), "head": Vector3(-0.06, -0.10, -0.04), "x": 0.0, "ft_r": [0.75, 0.0, -0.01, 0.0, 0.1], "ft_l": [0.80, 0.0, 0.02, 0.0, 0.1],
		"arm_l": out, "arm_r": out.duplicate(), "face": {"smile": 1.0, "open": 0.5, "happy": 0.6, "brow_up": 0.6}})


func _spin_end() -> Dictionary:
	var out := _hang(Vector3(0.30, 0.1, 0.42), Vector3(-0.20, 0, 0), Vector3(0.10, 0.2, 0.55), "flat")
	return _of({"hips": Vector3(0.10, 0.08, -0.08), "chest": Vector3(0.02, -0.10, 0.06), "head": Vector3(-0.08, -0.14, -0.18), "arm_l": out, "arm_r": out.duplicate(), "face": {"smile": 1.0, "open": 0.35, "happy": 0.4, "brow_up": 0.5}})


## 蹲下看蚂蚁：屁股快挨着地了，一只手抱着膝盖，一根指头去拨
func _ants() -> Dictionary:
	var q := _of({"drop": 0.50, "squat": 1.0, "hips": Vector3(0.12, 0.05, 0), "spine": Vector3(0.18, -0.04, 0.03), "chest": Vector3(0.20, -0.06, 0.03), "neck": Vector3(0.02, -0.06, 0), "head": Vector3(0.08, -0.08, 0.10), "x": 0.0, "z": -0.045,
		"ft_r": [0.95, 0.0, -0.02, 0.60, 0.25], "ft_l": [1.0, 0.0, 0.05, 0.0, 0.30], "face": {"smile": 0.35, "brow_up": 0.75, "round": 0.35, "wide": 0.25}, "look": Vector2(-0.10, -0.60)})
	if _girl():
		# 穿裙子的手放不下去（会戳穿裙摆）：两只手托着腮帮子看
		var cup := _arm("head", Vector3(0.66, -0.98, 0.80), Vector3(0.10, 0.95, -0.10), Vector3(-0.85, 0.15, 0.10), Vector3(0.5, -1.0, 0.3), "palm", "drape")
		q.merge({"cl_l": Vector3(0, -0.1, 0.10), "cl_r": Vector3(0, -0.1, 0.10), "arm_l": cup, "arm_r": cup.duplicate(), "head": Vector3(-0.02, -0.08, 0.10)}, true)
	else:
		q.merge({"arm_l": _arm("hips", Vector3(0.05, 0.075 * f.height, 0.24 * f.height), Vector3(-0.9, 0.0, 0.2), Vector3(0, -0.9, -0.3), Vector3(1, 0.2, 0.0), "palm", "drape"),
			"arm_r": _arm("hips", Vector3(0.030, -0.145 * f.height, 0.30 * f.height), Vector3(0.0, -0.90, 0.40), Vector3(-0.3, -0.2, -0.9), Vector3(1.0, 0.1, 0.0), "tips", "point")}, true)
	return q


func _ants_up() -> Dictionary:
	return _of({"drop": 0.06, "chest": Vector3(0.10, -0.06, 0), "face": {"smile": 0.9, "open": 0.3, "brow_up": 0.6}})


## 张着胳膊当飞机
func _plane() -> Dictionary:
	var wing := _hang(Vector3(-0.05, 0.0, 1.42), Vector3(-0.08, 0, 0), Vector3(0.0, 0.2, 0.05), "flat")
	return _of({"hips": Vector3(0.14, 0.05, 0), "spine": Vector3(0.08, 0, 0), "chest": Vector3(0.02, 0, 0), "neck": Vector3(-0.12, -0.05, 0), "head": Vector3(-0.12, -0.10, 0), "x": 0.0, "z": 0.0, "drop": 0.02,
		"ft_r": [0.7, 0.0, 0.03, 0.0, 0.1], "ft_l": [0.8, 0.0, -0.04, 0.30, 0.1], "arm_l": wing, "arm_r": wing.duplicate(), "face": {"smile": 0.8, "open": 0.2, "round": 0.55, "brow_up": 0.6}, "look": Vector2(0, 0.1)})


## 单脚蹦：一条腿勾在后头，胳膊架着找平衡
func _hop_in() -> Dictionary:
	return _of({"drop": 0.10, "hips": Vector3(0.10, 0.05, 0), "chest": Vector3(0.08, 0, 0), "x": -0.02, "ft_r": [0.15, 0.0, 0.0, 0.0, 0.05], "ft_l": [0.5, 0.0, -0.03, 0.4, 0.05], "face": {"smile": 0.6, "brow_up": 0.6}})


func _hop() -> Dictionary:
	var out := _hang(Vector3(-0.10, 0.0, 0.95), Vector3(-0.55, 0, 0), Vector3(0.05, 0.3, 0.2), "open")
	return _of({"hips": Vector3(0.03, 0.05, -0.08), "spine": Vector3(-0.02, 0, 0.06), "chest": Vector3(0.0, 0, 0.05), "head": Vector3(-0.04, -0.10, -0.06), "x": -0.035,
		"ft_r": [0.10, 0.006, 0.0, 0.0, 0.05], "ft_l": [0.45, 0.16, -0.12, 1.35, 0.05], "arm_l": out, "arm_r": out.duplicate(), "face": {"smile": 0.95, "open": 0.45, "happy": 0.3, "brow_up": 0.5}, "look": Vector2(-0.2, 0.0)})


## 踢石子：脚往后撤，一下甩出去，手还插着兜；眼睛跟着石子滚远
func _kick_back() -> Dictionary:
	return _of({"drop": 0.02, "hips": Vector3(0.06, -0.10, -0.03), "chest": Vector3(0.12, 0.04, 0.05), "neck": Vector3(0.10, 0.0, 0), "head": Vector3(0.12, 0.0, 0.03), "x": -0.015,
		"ft_l": [0.35, 0.0, 0.0, 0.0, 0.20], "ft_r": [0.35, 0.045, -0.165, 0.95, 0.05], "face": {"smile": 0.05, "squint": 0.1}, "look": Vector2(0.05, -0.55)})


func _kick() -> Dictionary:
	return _of({"hips": Vector3(-0.16, 0.16, -0.03), "spine": Vector3(0.02, -0.06, 0.05), "chest": Vector3(0.14, -0.12, 0.05), "neck": Vector3(0.06, 0.02, 0), "head": Vector3(0.06, 0.04, 0.0), "x": -0.015, "z": 0.02,
		"ft_l": [0.35, 0.0, 0.0, 0.10, 0.20], "ft_r": [0.30, 0.075, 0.215, -0.10, 0.05], "face": {"smile": 0.15, "smirk": 0.3}, "look": Vector2(0.15, -0.35)})


func _kick_see() -> Dictionary:
	return _of({"neck": Vector3(-0.02, 0.18, 0.02), "head": Vector3(0.0, 0.20, 0.05), "chest": Vector3(0.10, 0.06, 0.02), "face": {"smile": 0.20, "brow_up": 0.25, "smirk": 0.2}, "look": Vector2(0.35, -0.10)})


## 两只手往脑后一抱，胳膊肘张开，身子往后仰着；再抬头看天
func _nape_arm(up: float) -> Dictionary:
	return _arm("head", Vector3(0.26, 0.02 + up * 4.0, -1.02 - up), Vector3(-0.90, 0.34, -0.10), Vector3(-0.1, 0.0, 1.0), Vector3(1.0, 0.30, -0.15), "palm", "drape")


func _nape() -> Dictionary:
	return _of({"hips": Vector3(-0.08, 0.08, -0.12), "spine": Vector3(-0.09, -0.02, 0.11), "chest": Vector3(-0.04, -0.10, 0.09), "neck": Vector3(0.02, -0.08, -0.02), "head": Vector3(-0.02, -0.14, -0.10),
		"cl_l": Vector3(0, 0.10, 0.22), "cl_r": Vector3(0, 0.10, 0.22), "arm_l": _nape_arm(0.0), "arm_r": _nape_arm(0.030), "face": {"smile": 0.35, "smirk": 0.4, "brow_up": 0.30}, "look": Vector2(-0.24, 0.05)})


func _nape_sky() -> Dictionary:
	var q := _nape()
	q.merge({"hips": Vector3(-0.08, 0.04, 0.08), "spine": Vector3(-0.10, 0.0, -0.07), "chest": Vector3(-0.08, 0.02, -0.06), "head": Vector3(-0.10, 0.04, 0.05), "x": 0.015, "face": {"smile": 0.10, "round": 0.5, "brow_up": 0.35}, "look": Vector2(0.12, 0.65)}, true)
	return q


## 哼着歌左右晃，手指头打着拍子
func _hum() -> Dictionary:
	return _of({"hips": Vector3(0.0, 0.10, -0.10), "chest": Vector3(-0.02, -0.08, 0.07), "head": Vector3(-0.02, -0.10, -0.06), "x": 0.0, "ft_r": [0.50, 0.0, 0.0, 0.0, 0.10], "ft_l": [0.60, 0.0, 0.03, 0.12, 0.16],
		"arm_l": _hang(Vector3(-0.15, 0.1, 0.24), Vector3(-1.10, 0, 0.1), Vector3(0.05, -0.2, 0.1), "pinch"), "arm_r": _hang(Vector3(-0.15, 0.1, 0.24), Vector3(-1.10, 0, 0.1), Vector3(0.05, -0.2, 0.1), "pinch"),
		"face": {"smile": 0.65, "happy": 0.55, "brow_up": 0.4}, "look": Vector2(-0.1, 0.1)})


## 理裙摆：两只手从腰往下抹平，低头看看前头，再侧过去看看后头
func _skirt() -> Dictionary:
	var hip: float = f._spec.hip_half
	var h := _arm("hips", Vector3(hip * 0.80, -0.022 * f.height, hip * 0.82), Vector3(-0.10, -0.98, 0.15), Vector3(-0.35, 0.0, -0.95), Vector3(1.0, 0.1, -0.5), "palm", "flat")
	return _of({"hips": Vector3(0.06, 0.06, -0.08), "spine": Vector3(0.05, 0, 0.06), "chest": Vector3(0.12, -0.04, 0.05), "neck": Vector3(0.10, -0.04, 0), "head": Vector3(0.12, -0.04, 0.06), "arm_l": h, "arm_r": h.duplicate(),
		"face": {"smile": 0.25, "brow_up": 0.2}, "look": Vector2(0.0, -0.55)})


func _skirt_see() -> Dictionary:
	var hip: float = f._spec.hip_half
	var h := _arm("hips", Vector3(hip * 1.35, -0.050 * f.height, hip * 0.10), Vector3(0.10, -0.95, 0.10), Vector3(-0.95, 0.0, 0.1), Vector3(0.9, 0.1, -0.7), "palm", "pinch")
	return _of({"hips": Vector3(0.0, 0.22, -0.14), "spine": Vector3(-0.04, -0.14, 0.12), "chest": Vector3(-0.02, -0.26, 0.10), "neck": Vector3(0.06, -0.22, 0), "head": Vector3(0.06, -0.20, -0.10), "arm_l": h, "arm_r": h.duplicate(),
		"ft_l": [0.35, 0.0, 0.05, 0.30, 0.10], "face": {"smile": 0.6, "brow_up": 0.4}, "look": Vector2(-0.35, -0.35)})


## 背着手，脚跟、脚尖来回倒
func _heel() -> Dictionary:
	var back: Dictionary = a.call("_clasp_back")
	return _of({"hips": Vector3(-0.04, 0.08, 0), "chest": Vector3(-0.05, -0.06, 0.02), "head": Vector3(-0.05, -0.12, -0.12), "x": 0.0, "ft_r": [0.40, 0.0, 0.0, 0.0, 0.02], "ft_l": [0.45, 0.0, 0.0, 0.0, 0.02], "arm_l": back, "arm_r": back.duplicate(),
		"face": {"smile": 0.6, "round": 0.25, "brow_up": 0.4}, "look": Vector2(0.10, 0.25)})


## 揉脖子：一只手捏着后脖颈，头慢慢转一圈
func _neck() -> Dictionary:
	return _of({"chest": Vector3(0.10, -0.04, 0.05), "neck": Vector3(0.06, -0.04, 0), "head": Vector3(0.05, -0.06, 0.08), "cl_r": Vector3(0, 0.06, 0.18),
		"arm_r": _arm("head", Vector3(0.36, -0.62, -0.92), Vector3(-0.70, 0.40, -0.35), Vector3(-0.1, 0.0, 1.0), Vector3(1.0, 0.30, 0.35), "palm", "drape"),
		"face": {"smile": -0.05, "squint": 0.55, "brow_knit": 0.20, "blink": 0.35}, "look": Vector2(0, -0.2)})


## 理领子：两只手捏着领口一抻，下巴往上抬，抖一下肩膀
func _collar() -> Dictionary:
	var h := _arm("chest", Vector3(0.070, 0.100, 0.150), Vector3(-0.35, 0.85, 0.05), Vector3(-0.45, 0.1, -0.9), Vector3(0.9, -0.8, 0.0), "palm", "pinch")
	return _of({"spine": Vector3(-0.08, 0, 0.02), "chest": Vector3(-0.08, -0.08, 0.02), "neck": Vector3(-0.04, -0.06, 0), "head": Vector3(-0.08, -0.10, 0.06), "cl_l": Vector3(0, 0, 0.12), "cl_r": Vector3(0, 0, 0.12), "arm_l": h, "arm_r": h.duplicate(),
		"face": {"smile": 0.05, "brow_up": 0.25, "squint": 0.15}, "look": Vector2(0.1, -0.15)})


func _collar_end() -> Dictionary:
	return _of({"spine": Vector3(-0.08, 0, 0.04), "chest": Vector3(-0.08, -0.10, 0.04), "head": Vector3(-0.06, -0.14, -0.06), "cl_l": Vector3(0, 0.05, -0.04), "cl_r": Vector3(0, 0.05, -0.04), "face": {"smile": 0.45, "brow_up": 0.3}, "look": Vector2(-0.24, 0.05)})


## 捶腰：一只手撑着，另一只攥着拳头在后腰上捶
func _thump() -> Dictionary:
	var hip: float = f._spec.hip_half
	return _of({"hips": Vector3(-0.08, 0.05, -0.03), "spine": Vector3(-0.08, 0, 0.03), "chest": Vector3(-0.02, -0.06, 0.03), "neck": Vector3(0.0, -0.06, 0), "head": Vector3(-0.06, -0.08, 0.05), "z": 0.030, "cl_r": Vector3(0, 0.12, 0.06),
		"arm_r": _arm("hips", Vector3(hip * 0.75, 0.075 * f.height, -(hip * 0.95 + 0.030)), Vector3(-0.75, -0.55, -0.2), Vector3(-0.2, 0.0, 1.0), Vector3(1.0, 0.1, -0.7), "palm", "fist"),
		"arm_l": _arm("hips", Vector3(hip * 1.10, 0.075 * f.height, hip * 0.05), Vector3(-0.35, -0.42, 0.85), Vector3(-1, -0.25, -0.2), Vector3(1, 0.05, -0.55), "palm", "drape"),
		"face": {"smile": 0.05, "squint": 0.55, "brow_knit": 0.2, "open": 0.12}, "look": Vector2(0, 0.1)})


## 甩手：两条胳膊一块儿前后甩，膝盖跟着一沉一沉。公园里一早上能甩一千下
func _swing() -> Dictionary:
	var arm := _hang(Vector3(0.05, 0.0, 0.16), Vector3(-0.15, 0, 0), Vector3(-0.05, -0.2, 0.0), "flat")
	return _of({"drop": 0.030, "x": 0.0, "ft_r": [1.05, 0.0, 0.0, 0.0, 0.08], "ft_l": [1.05, 0.0, 0.0, 0.0, 0.08], "arm_l": arm, "arm_r": arm.duplicate(), "face": {"smile": 0.4, "round": 0.2}, "look": Vector2(0.1, 0.05)})


## 扭过身去看一眼来路：眼睛、头、胸、胯一节一节带过去，脚不动；看完了再转到另一头看看
func _round() -> Dictionary:
	return _of({"hips": Vector3(-0.02, 0.20, 0.05), "spine": Vector3(-0.02, 0.14, -0.03), "chest": Vector3(0.04, 0.24, -0.04), "neck": Vector3(0.0, 0.20, 0.0), "head": Vector3(-0.02, 0.24, 0.04), "x": 0.022, "face": {"squint": 0.25, "brow_up": 0.25, "smile": 0.10}, "look": Vector2(0.45, 0.10)})


func _round_back() -> Dictionary:
	return _of({"hips": Vector3(-0.02, -0.08, -0.05), "spine": Vector3(-0.02, -0.10, 0.03), "chest": Vector3(0.05, -0.20, 0.04), "neck": Vector3(0.0, -0.16, 0.0), "head": Vector3(0.0, -0.20, -0.04), "x": -0.020, "face": {"smile": 0.30, "brow_up": 0.15}, "look": Vector2(-0.40, 0.04)})


## 站久了原地倒两步：一只脚挪开、站实，另一只再跟过来
func _pace_a() -> Dictionary:
	return _of({"hips": Vector3(-0.02, 0.06, 0.13), "spine": Vector3(-0.02, 0.0, -0.10), "chest": Vector3(0.05, -0.05, -0.07), "head": Vector3(0.03, -0.06, 0.05), "x": 0.050, "z": 0.030,
		"ft_r": [1.20, 0.0, 0.085, 0.0, 0.36], "ft_l": [0.55, 0.0, 0.030, 0.0, 0.18], "look": Vector2(0.10, -0.25)})


func _pace_b() -> Dictionary:
	return _of({"hips": Vector3(-0.02, 0.02, -0.13), "spine": Vector3(-0.02, 0.0, 0.10), "chest": Vector3(0.04, -0.03, 0.07), "head": Vector3(-0.02, -0.04, -0.05), "x": -0.050, "z": 0.024,
		"ft_r": [0.50, 0.0, -0.020, 0.0, 0.18], "ft_l": [1.30, 0.0, -0.030, 0.0, 0.40], "look": Vector2(0.20, 0.08)})


## 摸兜找钥匙：先拍裤兜，没有；再摸胸口，低头想一想；想起来了，还是在裤兜里
func _keys_side() -> Dictionary:
	var hip: float = f._spec.hip_half
	return _of({"hips": Vector3(0.0, 0.05, 0.05), "spine": Vector3(0.02, 0.0, -0.04), "chest": Vector3(0.10, 0.06, -0.05), "neck": Vector3(0.08, 0.04, 0.0), "head": Vector3(0.12, 0.05, 0.05), "x": 0.014,
		"arm_" + _spare(): _arm("hips", Vector3(hip * 1.22, -0.010 * f.height, hip * 0.35), Vector3(-0.10, -0.97, 0.20), Vector3(-0.95, 0.0, -0.20), Vector3(1.0, 0.1, -0.7), "palm", "flat"), "face": {"brow_knit": 0.15, "smile": -0.05}, "look": Vector2(0.15, -0.55)})


func _keys_chest() -> Dictionary:
	return _of({"hips": Vector3(0.0, 0.05, -0.05), "spine": Vector3(-0.02, 0.0, 0.05), "chest": Vector3(0.05, -0.08, 0.05), "neck": Vector3(0.04, -0.06, 0.0), "head": Vector3(0.02, -0.10, -0.05), "x": -0.016, "cl_" + _spare(): Vector3(0, -0.08, 0.08),
		"arm_" + _spare(): _arm("chest", Vector3(-0.030, 0.020, 0.150), Vector3(-0.88, 0.42, -0.05), Vector3(0.0, 0.0, -1.0), Vector3(1.0, -0.8, 0.1), "palm", "flat"), "face": {"brow_up": 0.35, "brow_knit": 0.10, "round": 0.2}, "look": Vector2(0.20, 0.30)})


func _keys_got() -> Dictionary:
	var q := _keys_side()
	q.merge({"chest": Vector3(0.0, -0.08, 0.02), "neck": Vector3(0.0, -0.06, 0.0), "head": Vector3(-0.05, -0.12, -0.05), "face": {"smile": 0.55, "brow_up": 0.45}, "look": Vector2(-0.20, 0.05)}, true)
	return q


## 背着手，脚跟脚尖来回倒，腰跟着一挺一收
func _rock() -> Dictionary:
	return _of({"spine": Vector3(0.02, 0, 0), "chest": Vector3(0.06, -0.04, 0), "neck": Vector3(-0.06, -0.06, 0), "head": Vector3(-0.10, -0.06, 0.03), "x": 0.0, "z": 0.012, "drop": 0.012, "ft_r": [0.75, 0.0, 0.0, 0.0, 0.20], "ft_l": [0.80, 0.0, 0.010, 0.0, 0.22],
		"face": {"smile": 0.45, "round": 0.15, "brow_up": 0.25}, "look": Vector2(0.10, 0.18)})


## 捶肩膀：手攥成拳头搭到对面肩上，一下一下捶，脖子往那边歪过去；完了肩膀转一圈
func _shoulder() -> Dictionary:
	var hip: float = f._spec.hip_half
	return _of({"chest": Vector3(0.10, 0.05, 0.05), "neck": Vector3(0.05, 0.0, 0.05), "head": Vector3(0.04, -0.06, 0.16), "cl_l": Vector3(0, 0, 0.05), "cl_r": Vector3(0, -0.14, 0.14),
		"arm_r": _arm("chest", Vector3(-hip * 0.92, float(f._spec.torso) * 0.36, hip * 0.62), Vector3(-0.80, 0.45, -0.40), Vector3(-0.10, -0.75, -0.65), Vector3(1.0, -0.45, 0.35), "palm", "fist"),
		"face": {"squint": 0.45, "brow_knit": 0.12, "blink": 0.25, "smile": 0.10}, "look": Vector2(-0.05, -0.20)})


func _shoulder_end() -> Dictionary:
	return _of({"spine": Vector3(-0.04, 0, 0.02), "chest": Vector3(-0.02, -0.06, 0.02), "neck": Vector3(-0.02, -0.06, 0), "head": Vector3(-0.05, -0.10, -0.08), "cl_l": Vector3(0, 0.10, 0.10), "cl_r": Vector3(0, 0.10, 0.10), "face": {"smile": 0.60, "brow_up": 0.30}, "look": Vector2(-0.20, 0.06)})


## 抻抻前襟：手从胸口往下抹平，低头看着，再抬头
func _front(y: float) -> Dictionary:
	var hip: float = f._spec.hip_half
	return _arm("hips", Vector3(hip * 0.30, y * f.height, hip + 0.050), Vector3(-0.55, -0.80, 0.05), Vector3(-0.10, 0.0, -1.0), Vector3(1.0, -0.2, -0.3), "palm", "flat")


func _smooth() -> Dictionary:
	return _of({"spine": Vector3(0.03, 0, 0), "chest": Vector3(0.12, -0.03, 0), "neck": Vector3(0.10, -0.04, 0), "head": Vector3(0.14, -0.04, 0.04), "cl_" + _spare(): Vector3(0, -0.06, 0.06), "arm_" + _spare(): _front(0.175), "face": {"smile": 0.20, "brow_up": 0.15}, "look": Vector2(0.0, -0.60)})


func _smooth_down() -> Dictionary:
	var q := _smooth()
	q.merge({"spine": Vector3(0.06, 0, 0), "chest": Vector3(0.18, -0.03, 0), "arm_" + _spare(): _front(0.020)}, true)
	return q


func _smooth_see() -> Dictionary:
	return _of({"spine": Vector3(-0.05, 0, 0.03), "chest": Vector3(-0.03, -0.08, 0.03), "head": Vector3(-0.04, -0.12, -0.10), "face": {"smile": 0.70, "brow_up": 0.35}, "look": Vector2(-0.22, 0.05)})


## 照相用的：剪刀手贴着脸、敬个礼
func _vee() -> Dictionary:
	return _of({"head": Vector3(-0.03, -0.06, -0.14), "cl_r": Vector3(0, 0, 0.12),
		"arm_r": _arm("head", Vector3(1.28, -0.30, 0.95), Vector3(0.10, 0.98, 0.05), Vector3(-0.10, 0.0, 1.0), Vector3(0.8, -1.0, 0.0), "palm", "vee"),
		"face": {"smile": 0.95, "happy": 0.35 if _girl() else 0.0, "open": 0.25, "brow_up": 0.5}, "look": Vector2(-0.1, 0.05)})


func _salute() -> Dictionary:
	return _of({"hips": Vector3(-0.05, 0.08, -0.06), "spine": Vector3(-0.06, 0, 0.05), "chest": Vector3(-0.06, -0.08, 0.05), "head": Vector3(-0.05, -0.10, -0.06), "cl_r": Vector3(0, 0, 0.16), "ft_r": [0.40, 0.0, 0.0, 0.0, 0.10], "ft_l": [0.45, 0.0, 0.0, 0.0, 0.14],
		"arm_r": _arm("head", Vector3(0.98, 0.42, 0.72), Vector3(-0.72, 0.62, 0.10), Vector3(-0.25, -0.35, 0.85), Vector3(1.0, -0.45, 0.0), "tips", "flat"), "face": {"smile": 0.75, "smirk": 0.2, "brow_up": 0.5}, "look": Vector2(-0.1, 0.05)})


## 踮脚望：先沉一下，脚跟一抬，脖子伸长；没看见，落下来，再扭头看看另一边
func _tiptoe_in() -> Dictionary:
	var apart := 1.0 if f.stage == "middle" else 0.55
	return _of({"drop": 0.022, "chest": Vector3(0.10, 0.04, 0.0), "neck": Vector3(0.05, 0.06, 0), "head": Vector3(0.02, 0.10, 0.0), "x": 0.0, "z": 0.036, "ft_r": [apart, 0.0, 0.0, 0.0, 0.12], "ft_l": [apart + 0.05, 0.0, 0.015, 0.0, 0.12], "look": Vector2(0.30, 0.0)})


func _tiptoe() -> Dictionary:
	var apart := 1.0 if f.stage == "middle" else 0.55
	return _of({"hips": Vector3(-0.02, 0.02, 0.0), "spine": Vector3(-0.08, 0.04, 0.0), "chest": Vector3(-0.02, 0.12, 0.0), "neck": Vector3(-0.02, 0.18, 0), "head": Vector3(-0.04, 0.22, 0.04), "x": 0.0, "z": 0.052, "cl_l": Vector3(0, 0, 0.06), "cl_r": Vector3(0, 0, 0.06),
		"ft_r": [apart, 0.0, 0.0, 0.52, 0.12], "ft_l": [apart + 0.05, 0.0, 0.015, 0.50, 0.12], "face": {"brow_up": 0.65, "round": 0.25, "wide": 0.25, "smile": 0.15}, "look": Vector2(0.35, 0.10)})


func _tiptoe_down() -> Dictionary:
	var apart := 1.0 if f.stage == "middle" else 0.55
	return _of({"drop": 0.020, "chest": Vector3(0.10, 0.06, 0.0), "neck": Vector3(0.05, 0.10, 0), "head": Vector3(0.06, 0.12, 0.05), "x": 0.0, "z": 0.034, "ft_r": [apart, 0.0, 0.0, 0.0, 0.12], "ft_l": [apart + 0.05, 0.0, 0.015, 0.0, 0.12], "face": {"brow_up": 0.25, "smile": -0.10}, "look": Vector2(0.25, -0.15)})


func _tiptoe_back() -> Dictionary:
	var apart := 1.0 if f.stage == "middle" else 0.55
	return _of({"chest": Vector3(0.04, -0.14, 0.0), "neck": Vector3(0.0, -0.20, 0), "head": Vector3(-0.02, -0.26, -0.05), "x": 0.0, "ft_r": [apart, 0.0, 0.0, 0.0, 0.12], "ft_l": [apart + 0.05, 0.0, 0.015, 0.0, 0.12], "face": {"brow_up": 0.40, "smile": 0.05}, "look": Vector2(-0.35, 0.05)})


## 脚尖画圈：等他、不好意思。手背在后头，重心全在后腿，前脚尖点着地慢慢画
func _circle() -> Dictionary:
	var held: Dictionary = stands._held()
	return _of({"hips": Vector3(-0.02, 0.10, 0.12), "spine": Vector3(-0.04, -0.03, -0.10), "chest": Vector3(0.04, -0.10, -0.07), "neck": Vector3(0.06, -0.06, 0), "head": Vector3(0.10, -0.06, 0.14), "x": 0.024, "z": 0.020, "cl_l": Vector3(0, 0.12, 0.04), "cl_r": Vector3(0, 0.12, 0.04),
		"arm_l": held, "arm_r": held.duplicate(), "ft_l": [0.35, 0.0, -0.010, 0.0, 0.16], "ft_r": [0.45, 0.0, 0.030, 0.34, 0.10], "face": {"smile": 0.45, "flush": 0.35, "brow_up": 0.35, "blink": 0.15}, "look": Vector2(0.05, -0.50)})


## 冷：耸着肩，两只手搓着胳膊，两只脚来回倒
func _stamp() -> Dictionary:
	# 一条胳膊在外头、一条在里头，手指顺着对面的上臂往后包。两只手给同一个位置的话，两条小臂正好对穿，袖子越厚越显
	var hip: float = f._spec.hip_half
	var tor: float = f._spec.torso
	var out := _arm("chest", Vector3(-hip * 0.86, tor * 0.20, hip * 1.02), Vector3(-0.72, 0.30, -0.62), Vector3(-0.55, 0.0, -0.83), Vector3(1.0, -0.6, 0.35), "palm", "drape")
	var inner := _arm("chest", Vector3(-hip * 0.80, -tor * 0.17, hip * 0.55), Vector3(-0.80, 0.10, -0.60), Vector3(-0.45, 0.0, -0.88), Vector3(1.0, -1.0, 0.15), "palm", "drape")
	return _of({"drop": 0.012, "hips": Vector3(0.0, 0.05, 0.0), "spine": Vector3(0.05, 0, 0), "chest": Vector3(0.16, -0.08, 0), "neck": Vector3(0.06, -0.06, 0), "head": Vector3(0.0, -0.08, 0.04), "x": 0.0, "z": 0.030, "cl_l": Vector3(0, -0.12, 0.24), "cl_r": Vector3(0, -0.12, 0.24), "arm_l": inner, "arm_r": out,
		"ft_r": [0.50, 0.0, 0.0, 0.0, 0.10], "ft_l": [0.50, 0.0, 0.0, 0.0, 0.10], "face": {"smile": 0.0, "squint": 0.45, "brow_up": 0.35, "round": 0.4, "open": 0.10, "flush": 0.35}, "look": Vector2(0.10, 0.0)})


## 撑着膝盖喘：两脚叉开，上身折下去，头还抬着看人
func _pant() -> Dictionary:
	if _girl():
		# 穿着裙子不弯那么低：一只手按着心口，一只手撑着胯，肩膀一起一伏
		return _of({"drop": 0.014, "hips": Vector3(0.06, 0.06, -0.10), "spine": Vector3(0.10, -0.02, 0.09), "chest": Vector3(0.16, -0.08, 0.07), "neck": Vector3(-0.04, -0.08, 0), "head": Vector3(-0.06, -0.10, -0.06), "cl_l": Vector3(0, -0.05, 0.12), "cl_r": Vector3(0, 0, 0.12), "arm_r": stands._on_hip(),
			"arm_l": _arm("chest", Vector3(0.010, 0.030, 0.135), Vector3(-0.80, 0.55, 0.0), Vector3(0.0, 0.0, -1.0), Vector3(1.0, -0.7, 0.1), "palm", "flat"),
			"face": {"open": 0.45, "round": 0.2, "smile": 0.25, "squint": 0.30, "brow_up": 0.6, "flush": 0.55}, "look": Vector2(-0.15, 0.10)})
	var knee := _arm("knee", Vector3(0.0, 0.045 * f.height, 0.050 * f.height), Vector3(-0.35, -0.85, 0.35), Vector3(0.0, -0.3, -1.0), Vector3(1.0, 0.0, -0.6), "palm", "drape")
	return _of({"drop": 0.060, "hips": Vector3(0.40, 0.05, 0), "spine": Vector3(0.24, 0, 0), "chest": Vector3(0.20, -0.04, 0), "neck": Vector3(-0.24, -0.06, 0), "head": Vector3(-0.30, -0.08, 0.04), "x": 0.0, "z": -0.045, "cl_l": Vector3(0, -0.05, 0.16), "cl_r": Vector3(0, -0.05, 0.16), "arm_l": knee, "arm_r": knee.duplicate(),
		"ft_r": [1.10, 0.0, 0.0, 0.0, 0.24], "ft_l": [1.15, 0.0, 0.020, 0.0, 0.26], "face": {"open": 0.45, "round": 0.2, "smile": 0.20, "squint": 0.35, "brow_up": 0.5, "flush": 0.55}, "look": Vector2(-0.10, 0.20)})


func _pant_up() -> Dictionary:
	return _of({"spine": Vector3(-0.10, 0, 0.02), "chest": Vector3(-0.04, -0.06, 0.02), "neck": Vector3(-0.02, -0.04, 0), "head": Vector3(-0.08, -0.06, 0.06), "x": 0.0, "arm_r": stands._on_hip(), "cl_r": Vector3(0, 0, 0.10), "arm_l": stands._loose(), "face": {"open": 0.25, "round": 0.7, "blink": 0.55, "brow_up": 0.5, "flush": 0.45, "smile": 0.10}, "look": Vector2(0.10, 0.15)})


## 蹲在路边：屁股坐到脚后跟上，一只脚踩平在前、一只脚跟踮着在后，膝盖朝前收着，胳膊架在膝盖上，手垂着，看街。
## 两脚一边一只平着叉开、大腿端平的是扎马步，没有人那样歇着
func _crouch() -> Dictionary:
	var H: float = f.height
	var over := _arm("knee", Vector3(-0.045 * H, 0.060 * H, 0.060 * H), Vector3(-0.55, -0.65, 0.50), Vector3(-0.3, 0.0, -0.9), Vector3(1.0, 0.0, -0.2), "wrist", "drape")
	return _of({"drop": 0.67, "squat": 1.0, "hips": Vector3(0.14, 0.02, 0), "spine": Vector3(0.24, -0.02, 0.02), "chest": Vector3(0.20, -0.04, 0.02), "neck": Vector3(-0.10, -0.10, 0), "head": Vector3(-0.22, -0.12, 0.05), "x": 0.0, "z": -0.050, "cl_l": Vector3(0, -0.16, 0.06), "cl_r": Vector3(0, -0.16, 0.06), "arm_l": over, "arm_r": over.duplicate(),
		"ft_r": [0.78, 0.0, -0.075, 0.85, 0.16], "ft_l": [0.82, 0.0, 0.070, 0.0, 0.18], "face": {"smile": 0.10, "squint": 0.20, "brow_up": 0.15}, "look": Vector2(0.30, 0.05)})


## 往下蹲之前先把脚收到要蹲的地方，身子往前一探；叉着腿直接往下坐，半道上就是扎马步
func _crouch_in() -> Dictionary:
	return _of({"drop": 0.045, "squat": 0.20, "hips": Vector3(0.16, 0.02, 0), "spine": Vector3(0.12, -0.02, 0.01), "chest": Vector3(0.10, -0.04, 0.01), "neck": Vector3(0.0, -0.06, 0), "head": Vector3(0.10, -0.08, 0.03), "x": 0.0, "z": -0.020, "arm_l": stands._loose(0.10), "arm_r": stands._loose(0.10),
		"ft_r": [0.78, 0.0, -0.075, 0.25, 0.16], "ft_l": [0.82, 0.0, 0.070, 0.0, 0.18], "look": Vector2(0.10, -0.25)})


## 起来的时候手按着膝盖借一把劲
func _crouch_up() -> Dictionary:
	var knee := _arm("knee", Vector3(0.0, 0.045 * f.height, 0.050 * f.height), Vector3(-0.35, -0.85, 0.35), Vector3(0.0, -0.3, -1.0), Vector3(1.0, 0.0, -0.6), "palm", "drape")
	return _of({"drop": 0.16, "hips": Vector3(0.40, 0.05, 0), "spine": Vector3(0.20, 0, 0), "chest": Vector3(0.16, -0.04, 0), "neck": Vector3(-0.14, -0.06, 0), "head": Vector3(-0.12, -0.08, 0.04), "x": 0.0, "z": -0.030, "arm_l": knee, "arm_r": knee.duplicate(), "ft_r": [1.15, 0.0, -0.01, 0.0, 0.30], "ft_l": [1.20, 0.0, 0.03, 0.0, 0.32], "face": {"squint": 0.35, "smile": 0.0}, "look": Vector2(0.0, -0.10)})


# ======================================================================
# 停住时还在动的那一层
# ======================================================================

func _nudge(p: Dictionary, n: String, v: Vector3) -> void:
	if p.has("ik_at_" + n):
		p["ik_at_" + n] += v * float(f.height)


## 空着的那只手：拎着包就换另一只来做。"r" 是靠镜头那只
func _spare() -> String:
	return "l" if f.bag != null and f.bag.arm() == "r" else "r"


func _near(dir: int) -> String:
	return "r" if dir > 0 else "l"


func _do_circle(p: Dictionary, t: float, dir: int) -> void:
	var on: float = a._span(t, 0.4, 0.7, 3.6, 4.0)
	var n := _near(dir)
	f._add(p, "th_" + n, Vector3(-0.045 * sin(t * 3.4), 0.10 * cos(t * 3.4), 0.0) * on)
	f._add(p, "kn_" + n, Vector3(0.045 * sin(t * 3.4) * on, 0, 0))
	f._add(p, "hips", Vector3(0, 0.05 * sin(t * 1.7) * on, 0))


## 两脚来回倒，落下去那一下快；胳膊上下搓
func _do_stamp(p: Dictionary, t: float, dir: int) -> void:
	var on: float = a._span(t, 0.35, 0.6, 2.9, 3.3)
	for n: String in ["l", "r"]:
		var turn := 0.0 if n == _near(dir) else PI
		var up := pow(maxf(0.0, sin(t * 7.5 + turn)), 1.5) * on
		f._add(p, "th_" + n, Vector3(-0.30 * up, 0, 0))
		f._add(p, "kn_" + n, Vector3(0.60 * up, 0, 0))
		f._add(p, "an_" + n, Vector3(-0.18 * up, 0, 0))
		_nudge(p, n, Vector3(0, 0.014 * sin(t * 15.0 + turn) * on, 0))
	p.x = float(p.x) + 0.012 * f.height * sin(t * 7.5) * on * dir


## 蹲下去的时候身子转开一点：正对着镜头蹲，两条腿只看得见两个膝盖
func _do_crouch(p: Dictionary, _t: float, dir: int) -> void:
	p.yaw = lerpf(float(p.get("yaw", 0.0)), dir * 0.50, float(p.get("squat", 0.0)))


func _do_pant(p: Dictionary, t: float, _dir: int) -> void:
	var rate := lerpf(8.5, 5.0, clampf(t / 2.7, 0.0, 1.0))
	var on: float = a._span(t, 0.2, 0.5, 2.4, 2.8)
	var br := sin(t * rate)
	f._add(p, "chest", Vector3(-0.055 * br * on, 0, 0))
	f._add(p, "neck", Vector3(0.030 * br * on, 0, 0))
	for n: String in ["cl_l", "cl_r"]:
		f._add(p, n, Vector3(0, 0, (1.0 if n == "cl_l" else -1.0) * 0.06 * br * on))
	p.open = clampf(float(p.open) + 0.18 * br * on, 0.0, 1.0)


func _do_shoulder(p: Dictionary, t: float, dir: int) -> void:
	# 一下一下捶：抬起来慢，落下去快
	var on: float = a._span(t, 0.7, 0.9, 3.0, 3.4)
	var u := fmod(t * 1.9, 1.0)
	_nudge(p, _near(dir), Vector3(0, 0.022 * (sin(PI * u / 0.7) if u < 0.7 else 0.0) * on, 0))
	# 完了肩膀往后转一圈
	var roll := clampf((t - 3.5) / 1.1, 0.0, 1.0)
	if roll > 0.0 and roll < 1.0:
		for n: String in ["cl_l", "cl_r"]:
			var sg := 1.0 if n == "cl_l" else -1.0
			f._add(p, n, Vector3(0, -sg * 0.10 * cos(roll * TAU) * sin(PI * roll), sg * 0.10 * sin(roll * TAU) * sin(PI * roll)))


func _do_keys(p: Dictionary, t: float, dir: int) -> void:
	# 拍两下
	var on: float = a._span(t, 0.45, 0.55, 1.2, 1.4) + a._span(t, 2.0, 2.1, 2.9, 3.1)
	_nudge(p, a._side(_spare(), dir), Vector3(0, 0, 0.010 * maxf(0.0, sin(t * 11.0)) * on))


func _do_scuff(p: Dictionary, t: float, _dir: int) -> void:
	# 脚尖在地上来回画
	var on := smoothstep(0.4, 0.7, t) * (1.0 - smoothstep(3.7, 4.1, t))
	f._add(p, "th_l", Vector3(-0.07 * sin(t * 4.6) * on, 0.0, 0.0))
	f._add(p, "kn_l", Vector3(0.07 * sin(t * 4.6) * on, 0.0, 0.0))


func _do_bob(p: Dictionary, t: float, _dir: int) -> void:
	var u := clampf((t - 0.2) / 1.7, 0.0, 1.0)
	f._dip(p, 0.020 * f.height * (0.5 - 0.5 * cos(u * TAU * 4.0)) * (1.0 if u < 1.0 else 0.0))
	f._add(p, "head", Vector3(0.05 * sin(u * TAU * 4.0), 0.0, 0.0))


func _do_giggle(p: Dictionary, t: float, _dir: int) -> void:
	var on := smoothstep(0.35, 0.6, t) * (1.0 - smoothstep(2.0, 2.7, t))
	for n: String in ["cl_l", "cl_r"]:
		f._add(p, n, Vector3(0.0, 0.0, (1.0 if n == "cl_l" else -1.0) * 0.05 * on * maxf(0.0, sin(t * 21.0))))
	f._add(p, "chest", Vector3(0.022 * on * sin(t * 21.0), 0.0, 0.0))


func _do_stretch(p: Dictionary, t: float, _dir: int) -> void:
	# 抻到头的时候整个人在使劲，微微发抖
	var on: float = a._span(t, 0.8, 1.0, 1.4, 1.6)
	f._add(p, "chest", Vector3(0.010 * sin(t * 40.0) * on, 0, 0))


func _do_watch(p: Dictionary, t: float, dir: int) -> void:
	# 脚尖点着地：怎么还不来
	var tap := maxf(0.0, sin((t - 1.6) * 12.0)) * smoothstep(1.6, 1.8, t) * (1.0 - smoothstep(2.6, 2.8, t))
	var n := _near(-dir)
	p["ft_" + n] = (p.get("ft_" + n, Vector3.ZERO) as Vector3) + Vector3(-0.28 * tap, 0, 0)


func _do_yawn(p: Dictionary, t: float, _dir: int) -> void:
	var shake := exp(-maxf(0.0, t - 2.4) * 4.0) * smoothstep(2.35, 2.45, t)
	f._add(p, "head", Vector3(0, 0.22 * sin((t - 2.4) * 16.0) * shake, 0))


func _do_belly(p: Dictionary, t: float, dir: int) -> void:
	_nudge(p, _near(dir), Vector3(0.012 * cos(t * 5.0), 0.010 * sin(t * 5.0), 0) * smoothstep(0.5, 0.8, t))


func _do_breath(p: Dictionary, t: float, _dir: int) -> void:
	var puff := pow(maxf(0.0, sin(t * 4.2)), 2.0) * (1.0 - smoothstep(1.8, 2.0, t))
	f._add(p, "chest", Vector3(0.04 * puff, 0, 0))
	p.open = float(p.open) + 0.2 * puff
	var on: float = a._span(t, 2.25, 2.4, 4.1, 4.4)
	var s := sin(t * 17.0) * on
	_nudge(p, "l", Vector3(0, 0.016 * s, 0))
	_nudge(p, "r", Vector3(0, -0.016 * s, 0))


func _do_fan(p: Dictionary, t: float, dir: int) -> void:
	var n := _near(dir)
	var sg := 1.0 if n == "l" else -1.0
	var on: float = a._span(t, 1.5, 1.7, 3.3, 3.6)
	var s := sin(t * 15.0) * on
	if p.has("ik_fd_" + n):
		p["ik_fd_" + n] = ((p["ik_fd_" + n] as Vector3) + Vector3(-sg * 0.45 * s, 0, -0.35 * s)).normalized()
	_nudge(p, n, Vector3(-sg * 0.008 * s, 0, 0))
	# 抹汗：手背从额头这边横着蹭到那边
	var w: float = a._span(t, 0.4, 0.5, 1.2, 1.3)
	_nudge(p, n, Vector3(sg * 0.030 * smoothstep(0.45, 1.1, t) * w, 0, 0))


## 转一圈：角度走 ease in-out，头最后甩过来（芭蕾里叫留头 spotting）
func _do_spin(p: Dictionary, t: float, dir: int) -> void:
	var u := clampf((t - 0.20) / 0.92, 0.0, 1.0)
	var e := u * u * (3.0 - 2.0 * u)
	p.spin = dir * TAU * e if u < 1.0 else 0.0
	var late := clampf((u - 0.12) / 0.88, 0.0, 1.0)
	f._add(p, "neck", Vector3(0, clampf(dir * TAU * (late * late * (3.0 - 2.0 * late) - e), -0.7, 0.7) if u < 1.0 else 0.0, 0))


func _do_ants(p: Dictionary, t: float, dir: int) -> void:
	# 拨一拨蚂蚁；托着腮的就只歪头
	var on: float = a._span(t, 0.6, 0.8, 4.3, 4.6)
	var n := _near(dir)
	if not _girl():
		_nudge(p, n, Vector3(0.022 * sin(t * 3.1), 0.008 * absf(sin(t * 7.0)), 0.014 * sin(t * 4.3)) * on)
	f._add(p, "head", Vector3(0, 0.10 * sin(t * 1.6) * on, 0.05 * sin(t * 1.1) * on))


func _do_plane(p: Dictionary, t: float, dir: int) -> void:
	var on: float = a._span(t, 0.3, 0.6, 3.4, 3.8)
	var bank := sin(t * 2.9) * on * dir
	f._add(p, "hips", Vector3(0, 0.10 * bank, 0.05 * bank))
	f._add(p, "chest", Vector3(0, 0, 0.26 * bank))
	f._add(p, "head", Vector3(0, 0, -0.12 * bank))
	p.x = float(p.x) + 0.02 * f.height * bank


func _do_hop(p: Dictionary, t: float, _dir: int) -> void:
	var on: float = a._span(t, 0.30, 0.38, 2.1, 2.4)
	var u := fmod(maxf(0.0, t - 0.34), 0.44) / 0.44
	var up := 4.0 * u * (1.0 - u) * on
	f._dip(p, 0.018 * f.height * (1.0 - smoothstep(0.0, 0.25, u)) * on)
	p.y = float(p.y) + 0.055 * f.height * up
	for n: String in ["l", "r"]:
		f._add(p, "sh_" + n, Vector3(0, 0, (1.0 if n == "l" else -1.0) * 0.30 * up))
	p.hop = up


func _do_hum(p: Dictionary, t: float, dir: int) -> void:
	var on: float = a._span(t, 0.3, 0.7, 4.0, 4.5)
	var s := sin(t * 4.4) * on * dir
	f._add(p, "hips", Vector3(0, 0, 0.11 * s))
	f._add(p, "spine", Vector3(0, 0, -0.07 * s))
	f._add(p, "chest", Vector3(0, 0.05 * s, -0.05 * s))
	f._add(p, "head", Vector3(0.03 * absf(s), 0, 0.10 * sin(t * 4.4 - 0.7) * on * dir))
	p.x = float(p.x) - 0.022 * f.height * s
	for n: String in ["l", "r"]:
		var sg := 1.0 if n == "l" else -1.0
		p["el_" + n] = (p["el_" + n] as Vector3) + Vector3(-0.22 * sin(t * 8.8 + sg * 0.5) * on, 0, 0)
	p.open = maxf(float(p.open), 0.22 * absf(sin(t * 4.4)) * on)
	p.round = maxf(float(p.round), 0.7 * on)


func _do_skirt(p: Dictionary, t: float, _dir: int) -> void:
	var u := smoothstep(0.40, 1.30, t) * (1.0 - smoothstep(1.55, 1.7, t))
	for n: String in ["l", "r"]:
		_nudge(p, n, Vector3(0, -0.026 * u, 0))


func _do_heel(p: Dictionary, t: float, _dir: int) -> void:
	_heels(p, sin(t * 3.6) * float(a._span(t, 0.4, 0.7, 3.5, 3.9)), 1.0)


func _do_rock(p: Dictionary, t: float, _dir: int) -> void:
	var s: float = sin((t - 0.6) * 2.3) * float(a._span(t, 0.6, 1.2, 4.4, 5.3))
	_heels(p, s, 0.62)
	f._add(p, "chest", Vector3(-0.04 * s, 0, 0))


## 脚跟、脚尖来回倒：s 正数踮起脚跟往前，负数翘起脚尖往后。k 幅度多大
func _heels(p: Dictionary, s: float, k: float) -> void:
	var toe := maxf(0.0, s) * k
	p.y = float(p.y) + 0.016 * f.height * toe
	p.z = float(p.z) + 0.016 * f.height * s * k
	for n: String in ["l", "r"]:
		p["an_" + n] = (p.get("an_" + n, Vector3.ZERO) as Vector3) + Vector3(0.36 * toe - 0.20 * maxf(0.0, -s) * k, 0, 0)
		p["ft_" + n] = (p.get("ft_" + n, Vector3.ZERO) as Vector3) + Vector3(-0.36 * toe, 0, 0)


func _do_neck(p: Dictionary, t: float, dir: int) -> void:
	var on: float = a._span(t, 0.5, 0.9, 3.2, 3.7)
	var w := (t - 0.6) * 2.5
	f._add(p, "head", Vector3(0.10 * cos(w), 0, 0.17 * sin(w) * dir) * on)
	f._add(p, "neck", Vector3(0.05 * cos(w), 0, 0.09 * sin(w) * dir) * on)
	_nudge(p, _near(dir), Vector3(0, 0.006 * sin(t * 11.0), 0) * on)


func _do_collar(p: Dictionary, t: float, _dir: int) -> void:
	var tug: float = a._span(t, 0.45, 0.55, 0.65, 0.85) + a._span(t, 1.05, 1.15, 1.25, 1.45)
	_nudge(p, "l", Vector3(0, -0.012, 0.010) * tug)
	_nudge(p, "r", Vector3(0, -0.012, 0.010) * tug)
	f._add(p, "head", Vector3(-0.05 * tug, 0.05 * sin(t * 6.0) * tug, 0))


func _do_thump(p: Dictionary, t: float, dir: int) -> void:
	var on: float = a._span(t, 0.6, 0.8, 3.4, 3.8)
	var hit := pow(1.0 - fmod(t * 2.6, 1.0), 2.5) * on    # 落下去快、抬起来慢
	_nudge(p, _near(dir), Vector3(0, 0, -0.030) * (on - hit))
	f._add(p, "spine", Vector3(-0.030 * hit, 0, 0))
	f._add(p, "head", Vector3(0.030 * hit, 0, 0))


func _do_swing(p: Dictionary, t: float, _dir: int) -> void:
	var on: float = a._span(t, 0.3, 0.8, 4.6, 5.1)
	var s := sin(t * 4.0)
	for n: String in ["l", "r"]:
		f._add(p, "sh_" + n, Vector3((-0.45 - 0.55 * s) * on, 0, 0))
		p["el_" + n] = (p["el_" + n] as Vector3) + Vector3(-0.18 * maxf(0.0, sin(t * 4.0 - 0.5)) * on, 0, 0)
	f._dip(p, 0.012 * f.height * absf(cos(t * 4.0)) * on)
	f._add(p, "chest", Vector3(0.05 * s * on, 0, 0))
