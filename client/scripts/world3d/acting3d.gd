extends RefCounted
## 表演：两位主角青年时的招牌站姿、待机、打招呼、高兴、笑、赌气、难过（别的岁数换一套姿势：童年 acting_child3d.gd，少年 acting_teen3d.gd，中年 acting_middle3d.gd，老年 acting_old3d.gd）。先摆关键姿势，再定什么时候到、怎么到。
##   关键姿势（key pose）  每个姿势一眼认得出是谁、在干什么；一身只有一条动作线
##   先后（overlap）      眼睛先到，头、胯、胸、肩、肘、手腕依次跟上（LAG）；没有哪一下是全身一起到的
##   停顿（moving hold）  到位以后还慢慢往前送那么一点（CREEP），停住了也是活的
## 姿势全按「脸朝右」写，朝左整个镜像。胳膊、脚的坐标以自己那边为准：x 正数永远是往外，左右手能互换着写。
## 怎么来的、看过哪些资料：docs/MOTION.md「表演」

## 每一处比胯晚多少秒动。负的是抢在前头
const LAG := {"look": -0.09, "face": -0.03, "head": 0.03, "neck": 0.02, "hips": 0.0, "feet": 0.0, "spine": 0.03, "chest": 0.06, "cl": 0.07, "arm": 0.08, "grip": 0.10, "wrist": 0.15}
const SACCADE := 0.26      ## 眼珠是一下扫过去的：头要转八成秒，它也只用这么久（扫视，saccade）
const CREEP := 0.07        ## 到位以后还剩这么一成不到，用一秒多慢慢送完
const DRIFT := 0.11        ## 到位以后脊柱和头顺着原来的方向再多走这么一截
const FACE := ["smile", "open", "happy", "brow_up", "brow_knit", "wide", "squint", "round", "blink", "flush", "smirk", "puff", "ache", "press", "shake", "wink"]
const MID := ["hips", "spine", "chest", "neck", "head"]

## 胳膊的常用摆法（x 往外、y 往上、z 往前）
const HANG := {"sh": Vector3(0.06, 0.10, 0.13), "el": Vector3(-0.38, 0, -0.05), "hand": Vector3(-0.10, -0.25, -0.05), "grip": "relax"}


## 一出戏：[[第几秒开始, 花多久, 姿势名, 缓动], …]，第一行是起手的姿势。
## 缓动：snap 一下就到、慢慢停；back 冲过头再回来；ease 慢起慢停；in 越来越快（预备往下沉用）
const PLAYS := {
	"qing_idle": [], "mei_idle": [],   # 待机一轮一轮现发（fidgets3d.gd）
	"qing_wave": [[0.0, 0.0, "slouch", "ease"], [0.0, 0.13, "yo_down", "in"], [0.13, 0.17, "yo", "back"], [0.62, 0.12, "yo_flick", "snap"]],
	"mei_wave": [[0.0, 0.0, "pop", "ease"], [0.0, 0.15, "hi_down", "in"], [0.15, 0.20, "hi", "back"]],
	"qing_joy": [[0.0, 0.0, "slouch", "ease"], [0.0, 0.16, "yes_down", "in"], [0.18, 0.13, "yes", "back"]],
	"mei_joy": [[0.0, 0.0, "pop", "ease"], [0.0, 0.16, "hop_down", "in"], [0.17, 0.14, "hop", "snap"], [0.46, 0.10, "hop_land", "snap"], [0.58, 0.22, "hop_end", "back"]],
	"qing_laugh": [[0.0, 0.0, "slouch", "ease"], [0.0, 0.14, "ha_in", "in"], [0.15, 0.22, "ha", "back"]],
	"mei_laugh": [[0.0, 0.0, "pop", "ease"], [0.0, 0.16, "ha_in", "in"], [0.17, 0.22, "ha", "back"]],
	"qing_mad": [[0.0, 0.0, "slouch", "ease"], [0.0, 0.16, "mad_in", "in"], [0.18, 0.16, "mad", "snap"]],
	"mei_mad": [[0.0, 0.0, "pop", "ease"], [0.0, 0.18, "mad_in", "in"], [0.20, 0.20, "mad", "back"]],
	"qing_sad": [[0.0, 0.0, "slouch", "ease"], [0.0, 0.22, "sigh", "ease"], [0.22, 0.55, "sad", "ease"]],
	"mei_sad": [[0.0, 0.0, "pop", "ease"], [0.0, 0.22, "sigh", "ease"], [0.22, 0.55, "sad", "ease"]],
	"qing_shy": [[0.0, 0.0, "slouch", "ease"], [0.0, 0.12, "shy_in", "in"], [0.13, 0.26, "shy", "back"]],
	"mei_shy": [[0.0, 0.0, "pop", "ease"], [0.0, 0.12, "shy_in", "in"], [0.13, 0.26, "shy", "back"]],
	# 聊天：前半截自己说，后半截听。对门的钟错开半圈，两个人一递一句
	"qing_talk": [[0.0, 0.0, "slouch", "ease"], [0.15, 0.30, "say_open", "back"], [1.35, 0.30, "say_far", "back"], [2.45, 0.24, "shrug", "back"], [3.45, 0.40, "slouch", "ease"], [5.0, 0.40, "hear", "ease"], [7.2, 0.45, "slouch", "ease"]],
	"mei_talk": [[0.0, 0.0, "pop", "ease"], [0.10, 0.28, "say_two", "back"], [1.60, 0.26, "say_point", "back"], [2.9, 0.30, "say_two", "ease"], [3.8, 0.40, "hear", "ease"], [6.9, 0.45, "pop", "ease"]],
}
const LONG := {"qing_talk": 8.0, "mei_talk": 8.0}

var f: Node3D
var pace := 1.0            ## 演得多快：岁数大了，同一张时间表慢着走
var deck: RefCounted       ## 待机小动作
var duo: RefCounted        ## 两个人站在一块儿时的互动
var show: RefCounted       ## 关键时刻的表演
var resting := true        ## 待机这一轮还稳稳站着，小动作没开始
var _slip := 0.0           ## 待机的钟停过多久
var _was_t := 0.0
var _keys: Dictionary = {}
var _ways: Dictionary = {}  ## 哪只手从哪个姿势到哪个，要给多久

const Faces := preload("res://scripts/world3d/faces3d.gd")
const Fidgets := preload("res://scripts/world3d/fidgets3d.gd")
const Duo := preload("res://scripts/world3d/duo3d.gd")
const Drama := preload("res://scripts/world3d/drama3d.gd")


static func knows(role: String, stage: String, what: String) -> bool:
	return stage != "" and role != "folk" and (PLAYS.has("%s_%s" % [role, what]) or Drama.has(what))


func _init(figure: Node3D) -> void:
	f = figure
	deck = Fidgets.new(self)
	form = FORM.get("%s_%s" % [f.role, f.stage], {})
	duo = Duo.new(self)
	show = Drama.new(self)


## 这一出的时间表。别的岁数有几出不照着青年的来（中年人高兴了不蹦），在这儿换
func _plays(key: String) -> Array:
	return PLAYS[key]


## 把 what 演到第 t 秒，写进姿势 p
func play(p: Dictionary, what: String, t: float, dir: int) -> void:
	if what == "idle":
		_idle(p, t * pace, dir)
		return
	if Drama.has(what):
		show.play(p, what, t * pace, dir)
		return
	var play_: Array = _plays("%s_%s" % [f.role, what])
	t *= pace
	if LONG.has("%s_%s" % [f.role, what]):
		t = fmod(t, float(LONG["%s_%s" % [f.role, what]]))
	perform(p, play_, t, dir)
	call("_live_" + what, p, t, dir)


## 没事站着：一轮里先站稳，再来一出小动作
func _idle(p: Dictionary, t: float, dir: int) -> void:
	# 两个人正互相看着变脸（regard3d.gd）：手先别去捋头发、伸懒腰，这一轮的钟停一停
	if bool(f.regard.get("pair", false)) and resting and t > _was_t:
		_slip += t - _was_t
	elif t < _was_t:
		_slip = 0.0
	_was_t = t
	var u: float = deck.tick(t - _slip)
	resting = u < deck.start - 0.05
	_sway(p, _busy_with(u - deck.start))
	_shape(p, dir, 1.0 - _own_body(u - deck.start))
	perform(p, deck.rows, u, dir)
	_sink = 0.0
	_apart = 1.0
	var since: float = u - deck.start
	_peer(p, since, dir)
	_live_idle(p, float(deck.WAS[deck.now]) + since if deck.now in deck.WAS and since > 0.0 else 0.0, dir)
	deck.live(p, since, dir)


## 各人的身形：换哪种站法、演哪一出小动作，这一层都垫在底下。站法再多，底子一样，涂黑了还是同一个人。
## yaw 朝镜头转开几度（平常 28；别小于 18，再小转身就凑不够倒脚的角度，两只脚会在地上滑，见 motion3d.gd 的 _step_turn）；hips、spine、chest、neck、head 往哪边弯；sink 膝盖常弯着几分（腿长的几分之几）；z 重心前后；apart 两脚站多开（站法里写的几倍）。
## 改之前先看 docs/MOTION.md「涂黑了也认得出」：十个人要一起算，单改一个常常撞上另一个
const FORM := {
	"qing_childhood": {"yaw": 18.0, "hips": Vector3(0, 0, -0.10), "spine": Vector3(0, 0, 0.12), "chest": Vector3(0, 0, 0.06), "x": -0.016, "z": 0.010, "apart": 1.4},          # 叉着腿站，小孩的神气
	"mei_childhood": {"yaw": 28.0, "hips": Vector3(0, 0, -0.10), "spine": Vector3(0, 0, 0.12), "chest": Vector3(0, 0, 0.06), "x": -0.022},          # 身子往一边歪着，站不直
	"qing_teen": {"yaw": 48.0, "hips": Vector3(0, 0, -0.10), "spine": Vector3(0, 0, 0.12), "chest": Vector3(0, 0, 0.06), "x": -0.012, "z": -0.008, "apart": 1.6},          # 侧着身叉开脚，重心靠在镜头这边的腿上，上身懒懒地歪过去
	"mei_teen": {"yaw": 50.0, "hips": Vector3(0, 0, 0.12), "spine": Vector3(0, 0, -0.14), "chest": Vector3(0, 0, -0.08), "head": Vector3(0, 0, 0.10), "x": 0.026},          # 侧着身站，胯往后头那条腿上一送
	"qing_young": {"yaw": 18.0, "hips": Vector3(0, 0, 0.14), "spine": Vector3(0, 0, -0.17), "chest": Vector3(0, 0, -0.09), "head": Vector3(0, 0, 0.09), "x": 0.010, "z": -0.015, "apart": 2.0},        # 正对着人，歪着胯，肩膀往回找
	"mei_young": {"yaw": 34.0, "hips": Vector3(0, 0, -0.08), "spine": Vector3(0, 0, 0.10), "chest": Vector3(0, 0, 0.06), "x": -0.020, "apart": 2.2},          # 正对着人，站得大大方方
	"qing_middle": {"yaw": 18.0, "hips": Vector3(0.04, 0, 0.11), "spine": Vector3(0.05, 0, -0.13), "chest": Vector3(0.10, 0, -0.075), "head": Vector3(-0.10, 0, 0.07), "x": 0.028, "sink": 0.030, "z": -0.002, "apart": 1.24},   # 坐了半辈子办公桌：肩往前扣，脖子往前伸；重心实实在在坐在一条腿上，另一条松着
	"mei_middle": {"yaw": 46.0, "hips": Vector3(-0.05, 0, 0), "spine": Vector3(-0.08, 0, 0), "chest": Vector3(-0.10, 0, 0), "neck": Vector3(0.04, 0, 0), "head": Vector3(0.09, 0, 0), "z": 0.013},   # 侧着身，腰背是直的
	"qing_old": {"yaw": 48.0, "hips": Vector3(0.05, 0, 0), "spine": Vector3(0.10, 0, 0), "chest": Vector3(0.18, 0, 0), "neck": Vector3(0.02, 0, 0), "head": Vector3(-0.18, 0, 0), "sink": 0.028, "z": -0.012},   # 驼了，膝盖伸不直，脸抬着看人
	"mei_old": {"yaw": 24.0, "hips": Vector3(-0.04, 0, -0.09), "spine": Vector3(-0.06, 0, 0.09), "chest": Vector3(-0.07, 0, 0.05), "neck": Vector3(0.04, 0, 0), "head": Vector3(0.03, 0, -0.04), "x": -0.026, "sink": 0.016, "z": 0.008, "apart": 1.0},   # 一辈子腰板挺着，正对着人
}
var form: Dictionary = {}
var _sink := 0.0
var _apart := 1.0      ## 两脚站多开：站法里写的几倍

## 蹲下去、伸懒腰自己管整个身子：这两出演着的时候身形让开
func _own_body(since: float) -> float:
	if deck.now != "crouch" and deck.now != "stretch":
		return 0.0
	var secs := float(deck.DECK[deck.now].len)
	return _span(since, -0.1, 0.35, secs - 0.2, secs + 0.5)


## 小动作演着的时候，身子自己的动静让开几成：手要够得准，大动作自己管整个身子
func _busy_with(since: float) -> float:
	var on := _span(since, -0.3, 0.2, float(deck.DECK[deck.now].len) - 0.2, float(deck.DECK[deck.now].len) + 0.6)
	var calm := 0.55 if deck.stand == "stoop" else 1.0       # 猫着腰拎口袋，胳膊已经伸到头了，身子再晃手就够不着
	return calm - calm * on * (1.0 if deck.now in ["crouch", "stretch", "pant", "stamp", "hum"] else 0.55)


## k 身形露几成
func _shape(p: Dictionary, dir: int, k := 1.0) -> void:
	if form.is_empty():
		return
	var turned := deg_to_rad(float(form.yaw) - 28.0) * k
	p.yaw = lerpf(float(p.get("yaw", 0.0)), dir * deg_to_rad(float(form.yaw)), k)
	f._add(p, "neck", Vector3(0, -dir * turned * 0.40, 0))      # 身子多转开的，脖子和头各找回来四成，脸还朝着镜头
	f._add(p, "head", Vector3(0, -dir * turned * 0.40, 0))
	for n: String in MID:
		if form.has(n):
			var v: Vector3 = form[n]
			f._add(p, n, Vector3(v.x, v.y * dir, v.z * dir) * k)
	p.x = float(p.get("x", 0.0)) + dir * f.height * float(form.get("x", 0.0)) * k
	p.z = float(p.get("z", 0.0)) + f.height * float(form.get("z", 0.0)) * k
	_sink = float(form.get("sink", 0.0)) * k
	_apart = lerpf(1.0, float(form.get("apart", 1.0)), k)


## 站着的人从来没停过：胯在脚底下慢慢漂，胸往回找，头再晚一点。照真人等车、等人时的动静走（life3d.gd）；喘气看得出胸口和肩膀起落
const SWAY := {"childhood": [1.20, 0.20, 0.040, 0.62], "teen": [1.55, 0.26, 0.036, 0.60], "young": [1.85, 0.85, 0.046, 0.50], "middle": [1.55, 0.40, 0.044, 0.60], "old": [1.55, 0.50, 0.050, 0.60]}   ## [身子歪几成, 头几成, 喘气多深, 胯挪几成]

func _sway(p: Dictionary, some := 1.0) -> void:
	var k: Array = SWAY[f.stage]
	var by: Array = f.Life.STAND.get("%s_%s" % [f.role, f.stage], ["old", "wait2"] if f.stage == "old" else ["wait2", "wait"])
	f._undertone(p, by[0], by[1], float(k[0]) * some, float(k[1]) * some, false, float(k[3]) / float(k[0]))      # 身形本来就把重心搁在一条腿上，胯再挪多了就站到脚外头去了
	if f.stage != "childhood" and f.stage != "teen":      # 小孩、半大孩子本来就站不住
		f._resettle(p, 6.5 if f.stage == "old" else 4.0, some * float({"young": 1.5, "middle": 1.2}.get(f.stage, 1.0)))
	var rate := 2.3 if f.stage == "childhood" else (1.55 if f.stage == "old" else 1.8)
	var br := sin(f._t * rate + f._seed)
	f._add(p, "chest", Vector3(-float(k[2]) * 0.6 * br, 0, 0))
	f._add(p, "neck", Vector3(float(k[2]) * 0.4 * br, 0, 0))
	var up: float = float(k[2]) * (0.5 + 0.5 * sin(f._t * rate + f._seed - 0.5))
	f._add(p, "cl_l", Vector3(0, 0, up))
	f._add(p, "cl_r", Vector3(0, 0, -up))


## 站着的工夫往街上瞟两眼：眼睛先到，头跟上，肩膀带一点。要动手了、两个人正对着看，就收回来
const GLANCE := {"childhood": 1.5, "teen": 1.9, "young": 2.1, "middle": 2.2, "old": 2.5}   ## 多久换一处看

func _peer(p: Dictionary, since: float, dir: int) -> void:
	var k := smoothstep(-0.2, 0.5, -since)
	if k <= 0.0 or f.posed or deck.glum or bool(f.regard.get("pair", false)):
		return
	var every: float = GLANCE[f.stage]
	var eye := _spot(f._t, every, 0.16)
	var turn := _spot(f._t - 0.09, every, 0.42)
	p.look = (p.get("look", Vector2.ZERO) as Vector2) + Vector2(eye.x * dir * 0.55, eye.y * 0.35) * k
	f._add(p, "head", Vector3(-eye.y * 0.05, turn.x * dir * 0.20, 0) * k)
	f._add(p, "neck", Vector3(-turn.y * 0.05, turn.x * dir * 0.12, 0) * k)
	f._add(p, "chest", Vector3(0, _spot(f._t - 0.20, every, 0.60).x * dir * 0.07, 0) * k)


## 第 t 秒看着哪儿：一段一处，三回里有一回回到正前头。x 往前是正
func _spot(t: float, every: float, took: float) -> Vector2:
	var q: float = t / every + f._seed * 3.7
	var i: float = floorf(q)
	return _pick_spot(i - 1.0).lerp(_pick_spot(i), smoothstep(0.0, took, (q - i) * every))


func _pick_spot(i: float) -> Vector2:
	var r: float = fposmod(sin(i * 12.9898 + f._seed * 78.233) * 43758.5453, 1.0)
	if r < 0.33:
		return Vector2.ZERO
	var s := fposmod(r * 91.7, 1.0)
	return Vector2((0.45 + 0.55 * s) * (1.0 if r > 0.62 else -1.0), s - 0.4)


## 照一张时间表摆到第 t 秒
func perform(p: Dictionary, play_: Array, t: float, dir: int) -> void:
	var used: Array = []
	var from: Array = []
	for row: Array in play_:
		# 更早的姿势早就走完了，从最近还没走完的那一个接着算
		if row[0] <= t + 0.1 and t - float(row[0]) - float(row[1]) > 2.6:
			from = used.slice(-1)      # 前一个给身子留着：脊柱是从它那儿飘过来的，扔了就少飘的那一截
			used.clear()
		used.append([row[0], row[1], _key(row[2]), row[3], row[2]])
	_mid(p, from + used, t, dir)
	_feet(p, used, t, dir)
	for n: String in ["l", "r"]:
		_arm(p, used, t, dir, n)
	_face(p, used, t, dir)
	var squat := _mix(used, _shares(used, t, 0.0), "squat")
	if squat > 0.01:
		p.squat = squat


## 走到几成了
static func _ease(kind: String, since: float, dur: float) -> float:
	if since <= 0.0:
		return 0.0
	var u := clampf(since / maxf(dur, 0.001), 0.0, 1.0)
	match kind:
		"in":
			return u * u * (2.0 - u)
		"back":
			var q := u - 1.0
			u = 1.0 + 2.5 * q * q * q + 1.5 * q * q
		"snap":
			u = 1.0 - pow(1.0 - u, 3.0)
		_:
			u = u * u * (3.0 - 2.0 * u)
	return u * (1.0 - CREEP) + CREEP * (1.0 - exp(-maxf(0.0, since - dur * 0.6) / 0.8))


## 活的停顿（moving hold）：身子到了位，顺着刚才那股劲再飘一截，两三秒才飘完。飘的是脊柱和头，脚踩着、手搭着的地方不飘
static func _glide(kind: String, since: float, dur: float) -> float:
	return _ease(kind, since, dur) + DRIFT * (1.0 - exp(-maxf(0.0, since - dur * 0.7) / 1.5))


## 胳膊的走法。身子可以一上来就冲（back、snap 起头就是最快），胳膊是一长串，得先跟着动起来再甩开、再收住：
## 照身子那样走，手梢头一格就跑到每秒八九米，看着是闪过去的
static func _swing(kind: String, since: float, dur: float) -> float:
	if since <= 0.0 or not kind in ["back", "snap"]:
		return _ease(kind, since, dur)
	dur = maxf(dur, 0.22)
	var u := clampf(since / dur, 0.0, 1.0)
	u = smoothstep(0.0, 0.72, u) * 1.09 - 0.09 * smoothstep(0.66, 1.0, u) if kind == "back" else smoothstep(0.0, 0.80, u)
	return u * (1.0 - CREEP) + CREEP * (1.0 - exp(-maxf(0.0, since - dur * 0.6) / 0.8))


## 从头到尾一个姿势接一个姿势地走过去，这一刻各占几成。late：比胯晚多少。同一个 late 的几处合用一份，不用一处一处重走
static func _shares(used: Array, t: float, late: float, by := _ease) -> PackedFloat64Array:
	var out := PackedFloat64Array([1.0])
	for i in range(1, used.size()):
		var e: float = by.call(used[i][3], t - late - float(used[i][0]), used[i][1])
		if e == 0.0:
			break
		for q in i:
			out[q] *= 1.0 - e
		out.append(e)
	return out


static func _mix3(used: Array, share: PackedFloat64Array, key: String) -> Vector3:
	var v := Vector3.ZERO
	for i in share.size():
		v += (used[i][2].get(key, Vector3.ZERO) as Vector3) * share[i]
	return v


static func _mix(used: Array, share: PackedFloat64Array, key: String, none := 0.0) -> float:
	var v := 0.0
	for i in share.size():
		v += float(used[i][2].get(key, none)) * share[i]
	return v


func _mid(p: Dictionary, used: Array, t: float, dir: int) -> void:
	for k: String in MID:
		var v := _mix3(used, _shares(used, t, LAG[k], _glide), k)
		f._add(p, k, Vector3(v.x, v.y * dir, v.z * dir))
	var share := _shares(used, t, 0.0)
	# 蹲着的时候胯不左右晃：膝盖折得紧，胯偏出三厘米，大腿就得横着甩出去才够得着脚
	p.x = float(p.get("x", 0.0)) * (1.0 - _mix(used, share, "squat")) + dir * f.height * _mix(used, share, "x")
	p.z = float(p.get("z", 0.0)) + f.height * _mix(used, share, "z", 0.03)


## 脚：挪窝要先提起来再放下，不在地上拖
func _feet(p: Dictionary, used: Array, t: float, dir: int) -> void:
	var feet: Array = []
	var hh: float = f._spec.hip_half
	var H: float = f.height
	for n: String in ["l", "r"]:
		var side := 1.0 if n == "l" else -1.0
		var from: Array = _foot(used[0][2], n, dir)
		for i in range(1, used.size()):
			var to: Array = _foot(used[i][2], n, dir)
			var was: Dictionary = used[i - 1][2]
			var dur := float(used[i][1])
			var since := t - float(used[i][0])
			if not _aloft(was) and not _aloft(used[i][2]):
				# 两只脚都要挪：没压着重量的那只先走，踩实了另一只才提；一起提就成了蹦
				var free := "l" if float(was.get("x", 0.0)) <= 0.0 else "r"
				dur = maxf(dur, 0.16) * 0.62
				if _side(n, dir) != free:
					since -= dur
			var rest: bool = float(from[1]) < 0.005 and float(to[1]) < 0.005      # 这只脚一直踩着，另一只抬着：等那只落稳了再挪
			var lone: bool = rest and (_aloft(was) or _aloft(used[i][2]))
			if lone and _aloft(was) and not _aloft(used[i][2]):
				since -= dur * 0.7
			var e := _ease(used[i][3], since, dur)
			if e == 0.0:
				break
			var gap := Vector2(float(to[0]) - float(from[0]), float(to[2]) - float(from[2])).length()
			var u := clampf(since / maxf(dur, 0.001), 0.0, 1.0)
			var now: Array = []
			for c in 5:
				now.append(lerpf(from[c], to[c], e))
			if maxf(from[1], to[1]) < 0.005:
				now[1] += 4.0 * u * (1.0 - u) * clampf(gap * 0.30, 0.0, 0.010 if lone and _aloft(used[i][2]) else 0.035)
			from = now
		var out: float = maxf(from[0], minf(from[0] * _apart, 1.5))      # 本来就叉得很开的站法不再往外加；别着脚站的（负数）不动
		feet.append([side, Vector3(side * out * hh, from[1] * H, from[2] * H), from[3], from[4]])
	var drop := _mix(used, _shares(used, t, 0.0), "drop")
	if f._turn_u >= 0.0:
		# 原地转身：身子先沉一下，两只脚一前一后倒过去
		drop += 0.035 * sin(PI * f._turn_u)
		for i in 2:
			var u := clampf(f._turn_u * 1.7 - (0.0 if (i == 0) == (dir > 0) else 0.7), 0.0, 1.0)
			feet[i][1].y += 4.0 * u * (1.0 - u) * 0.040 * H
			feet[i][2] += 4.0 * u * (1.0 - u) * 0.35
	drop += _sink * maxf(0.0, 1.0 - drop * 4.0)      # 已经蹲下去的不再往下加
	f._plant(p, feet, 0.996, maxf(0.0, drop) * (f._spec.thigh + f._spec.shin))


## 这个姿势有没有脚是离地的（蹦起来、翘着后脚）
static func _aloft(q: Dictionary) -> bool:
	return maxf(q.ft_l[1], q.ft_r[1]) > 0.005


## [往外几个半胯宽, 离地, 往前（身高的几分之几）, 脚跟抬几弧度, 脚尖撇几弧度]
func _foot(q: Dictionary, n: String, dir: int) -> Array:
	return q["ft_" + _side(n, dir)]


## 镜像以后，左边演的是右边的戏
static func _side(n: String, dir: int) -> String:
	return n if dir > 0 else ("r" if n == "l" else "l")


## 手走得远就走得久（Fitts 定律的意思）：时间表上写的是身子多快到，胳膊要抡大半圈的那几下，照它走就太急
func _by_reach(used: Array, a: String) -> Array:
	if used.size() < 2:
		return used
	var out := [used[0]]
	for i in range(1, used.size()):
		var row: Array = used[i]
		if row[3] != "in":
			var way: String = used[i - 1][4] + ">" + row[4] + a
			if not _ways.has(way):
				_ways[way] = 0.10 + 0.15 * minf(_way(_arm_of(used[i - 1][2], a), _arm_of(row[2], a)), 2.4)
			if _ways[way] > row[1]:
				row = [row[0], _ways[way], row[2], row[3]]
		out.append(row)
	return out


## 这只手从一个姿势到另一个要抡多远，折成弧度上下的一个数
func _way(was: Dictionary, to: Dictionary) -> float:
	if was.has("at") != to.has("at") or was.get("on", "") != to.get("on", ""):
		return 2.0
	if to.has("at"):
		return (was.at as Vector3).distance_to(to.at) * (1.0 if to.on == "head" else 3.0 / f.height)
	return (was.get("sh", HANG.sh) as Vector3).distance_to(to.get("sh", HANG.sh))


func _arm(p: Dictionary, used: Array, t: float, dir: int, n: String) -> void:
	var sg := 1.0 if n == "l" else -1.0
	var a := _side(n, dir)
	var late: float = LAG.arm
	used = _by_reach(used, a)
	var flip := Vector3(1, sg, sg)
	var arms: Array = used.map(func(row: Array) -> Dictionary: return _arm_of(row[2], a))
	for k: Array in [["sh_", "sh", late], ["el_", "el", late + 0.03], ["hand_", "hand", LAG.wrist]]:
		var share := _shares(used, t, k[2], _swing)
		var v := Vector3.ZERO
		for i in share.size():
			v += (arms[i].get(k[1], HANG[k[1]]) as Vector3) * share[i]
		p[k[0] + n] = v * flip
	f._add(p, "cl_" + n, _mix3(used, _shares(used, t, LAG.cl, _swing), "cl_" + a) * flip)
	# 要够东西的手：两头都是够，就在两点之间走一条弧；一头是垂着，就把够的劲慢慢加上、退掉
	var now := {}
	var w := 0.0
	for i in used.size():
		var arm: Dictionary = arms[i]
		var since := t - late - float(used[i][0])
		var e := 1.0 if i == 0 else _swing(used[i][3], since, used[i][1])
		if e == 0.0:
			break
		if not arm.has("at"):
			w = lerpf(w, 0.0, clampf(e, 0.0, 1.0))
			continue
		var to := _reach(arm, sg)
		if w < 0.02 or now.is_empty():
			now = to
		else:
			var u := clampf(since / maxf(float(used[i][1]), 0.001), 0.0, 1.0)
			var gap: float = (to.at as Vector3).distance_to(now.at)
			for k: String in to:
				# 朝向要转着过去：直着插值，走到两头相反的正当中会一下翻个面，手腕跟着甩一鞭子
				now[k] = (now[k] as Vector3).slerp(to[k], e) if k in ["fd", "pn", "pl"] else (now[k] as Vector3).lerp(to[k], e)
			now.at += Vector3(sg * 0.6, 0.0, 0.8) * 4.0 * u * (1.0 - u) * minf(gap * 0.22, 0.09)
		w = lerpf(w, 1.0, clampf(e, 0.0, 1.0))
	if w > 0.001 and not now.is_empty():
		for k: String in now:
			p["ik_%s_%s" % [k, n]] = now[k]
		p["w_" + n] = w
	for i in range(used.size() - 1, -1, -1):
		if i == 0 or _ease(used[i][3], t - float(LAG.grip) - float(used[i][0]), used[i][1]) > 0.35:
			p["grip_" + n] = arms[i].get("grip", "relax")
			break


## 这个姿势里这只胳膊怎么放。拎着包的那只手不跟着演，一直是平常那样
func _arm_of(q: Dictionary, a: String) -> Dictionary:
	if f.bag != null and f.bag.holding() and f.bag.arm() == a:
		return _key(deck.home())["arm_" + a]
	return q["arm_" + a]


func _reach(arm: Dictionary, sg: float) -> Dictionary:
	var m := Vector3(sg, 1, 1)
	var at: Vector3 = f._on_knee("l" if sg > 0.0 else "r", (arm.at as Vector3) * m) if str(arm.on) == "knee" else f.call("_on_" + str(arm.on), (arm.at as Vector3) * m)
	var of: Vector3 = f.hand_at(arm.get("point", "palm"))
	return {"at": at, "fd": ((arm.fd as Vector3) * m).normalized(), "pn": ((arm.pn as Vector3) * m).normalized(), "pl": ((arm.pl as Vector3) * m).normalized(),
		"of": Vector3(of.x * -sg, of.y, of.z) * float(f._spec.hand)}


func _face(p: Dictionary, used: Array, t: float, dir: int) -> void:
	var brow := _shares(used, t, LAG.face)
	var rest := _shares(used, t, LAG.face + 0.05)
	for k: String in FACE:
		var share := brow if k.begins_with("brow") else rest
		var v := 0.0
		for i in share.size():
			v += float(used[i][2].face.get(k, 0.0)) * share[i]
		p[k] = v
	p.smirk = float(p.smirk) * dir
	# 眼珠不跟着头慢慢挪。正瞟着反方向时，挪得一样慢就会被头追平
	var quick := used.map(func(row: Array) -> Array: return [row[0], minf(row[1], SACCADE), row[2], row[3]])
	var glance := _shares(quick, t, LAG.look)
	var l := Vector2.ZERO
	for i in glance.size():
		l += (quick[i][2].get("look", Vector2.ZERO) as Vector2) * glance[i]
	p.look = Vector2(l.x * dir, l.y)


# ======================================================================
# 停住时还在动的那一层
# ======================================================================

func _live_idle(p: Dictionary, t: float, dir: int) -> void:
	var s := sin(f._t * 0.9 + f._seed)
	f._add(p, "hips", Vector3(0, 0, 0.010 * s))
	f._add(p, "spine", Vector3(0, 0.012 * s, -0.012 * s))
	f._add(p, "head", Vector3(0.010 * sin(f._t * 0.6), 0.015 * sin(f._t * 0.43 + 1.0), 0))
	var n := _side("r", dir)
	if f.role == "qing" and t > 4.9 and t < 6.6 and p.has("ik_at_" + n):
		# 往后捋：手贴着头发从额前慢慢推到头顶
		var rake := smoothstep(4.9, 6.3, t)
		p["ik_at_" + n] += Vector3(0, 0.010 * sin(rake * PI), -0.052 * rake) * float(f.height)
		f._add(p, "head", Vector3(-0.07 * rake, 0, 0))
	if f.role == "mei" and t > 9.8 and t < 13.2:
		# 背着手，脚跟踮两下
		p.y = float(p.y) + 0.006 * f.height * maxf(0.0, sin((t - 9.8) * 3.7))


func _live_wave(p: Dictionary, t: float, dir: int) -> void:
	var n := _side("r", dir)
	var sg := 1.0 if n == "l" else -1.0
	if f.role == "mei":
		# 前臂从肘上甩，手腕慢半拍；越甩越小
		var on := smoothstep(0.34, 0.58, t) * (1.0 - 0.5 * smoothstep(0.8, 1.6, t))
		p["el_" + n] += Vector3(0, 0, sg * 0.34 * on * sin((t - 0.30) * 14.0))
		p["hand_" + n] += Vector3(0, 0, -sg * 0.42 * on * sin((t - 0.30) * 14.0 - 1.0))
		f._add(p, "head", Vector3(0, 0, 0.03 * dir * on * sin((t - 0.30) * 14.0 - 0.6)))


func _live_joy(p: Dictionary, t: float, _dir: int) -> void:
	# 笑出声：肩膀和胸口一抖一抖，越抖越轻
	var on := smoothstep(0.45, 0.7, t) * exp(-maxf(0.0, t - 0.7) * 0.7)
	_shake(p, t, on * 0.7)


func _live_laugh(p: Dictionary, t: float, _dir: int) -> void:
	_shake(p, t, smoothstep(0.25, 0.4, t) * (1.0 - 0.6 * smoothstep(1.2, 2.4, t)))


func _live_mad(p: Dictionary, t: float, dir: int) -> void:
	if f.role == "mei":
		# 脚尖点地，不耐烦
		var tap := maxf(0.0, sin((t - 0.6) * 11.0)) * smoothstep(0.6, 0.7, t)
		p["ft_" + _side("l", dir)] = (p.get("ft_" + _side("l", dir), Vector3.ZERO) as Vector3) + Vector3(-0.30 * tap, 0, 0)


func _live_sad(_p: Dictionary, _t: float, _dir: int) -> void:
	pass


func _live_shy(p: Dictionary, t: float, dir: int) -> void:
	# 脸别开了，眼睛还是忍不住溜回去瞟一眼
	var peek := smoothstep(0.95, 1.02, t) * (1.0 - smoothstep(1.45, 1.55, t))
	p.look = (p.look as Vector2).lerp(Vector2(0.75 * dir, 0.05), peek)
	f._add(p, "head", Vector3(0, 0.05 * dir * peek, 0))
	var n := _side("r", dir)
	if f.role == "qing" and p.has("ik_at_" + n):
		p["ik_at_" + n] += Vector3(0, 0.008 * f.height * sin(t * 13.0) * smoothstep(0.35, 0.5, t), 0)   # 搓后脖颈


## 说话：手和头跟着字的轻重点下去，嘴一个字一个字地动；听着就偶尔点点头
func _live_talk(p: Dictionary, t: float, dir: int) -> void:
	var mine := smoothstep(0.1, 0.25, t) * (1.0 - smoothstep(3.3, 3.6, t))
	var beat := pow(maxf(0.0, sin(t * 5.2)), 2.0) * mine
	# 看着说话的人，不是看着镜头；想词儿的时候眼睛才挪开
	f._add(p, "neck", Vector3(0, 0.14 * dir, 0))
	f._add(p, "head", Vector3(0, 0.12 * dir, 0))
	p.look = Vector2(p.look.x + 0.42 * dir, p.look.y)
	f._add(p, "head", Vector3(0.055 * beat, 0, 0.02 * dir * sin(t * 1.9) * mine))
	f._add(p, "chest", Vector3(0.022 * beat, 0, 0))
	for n: String in ["l", "r"]:
		if p.has("ik_at_" + n) and str(p.get("grip_" + n, "")) in ["cup", "point"]:
			p["ik_at_" + n] += Vector3(0, -0.018 * f.height * beat, 0.010 * f.height * beat)
	var nod := (smoothstep(4.6, 4.7, t) - smoothstep(5.2, 5.3, t)) * absf(sin((t - 4.6) * 9.0))
	f._add(p, "head", Vector3(0.10 * nod, 0, 0))
	var syl := absf(sin(f._t * 9.2)) * (0.45 + 0.55 * absf(sin(f._t * 2.7 + 0.6)))
	p.open = maxf(float(p.open), 0.45 * syl * mine)
	p.round = 0.55 * smoothstep(0.55, 0.9, sin(f._t * 3.9)) * mine
	p.brow_up = clampf(float(p.brow_up) + 0.45 * beat + 0.3 * nod, 0.0, 1.0)


func _shake(p: Dictionary, t: float, k: float) -> void:
	var s := sin(t * 25.0)
	f._add(p, "chest", Vector3(0.030 * k * s, 0, 0))
	f._add(p, "head", Vector3(-0.022 * k * sin(t * 25.0 - 0.9), 0, 0))
	f._add(p, "cl_l", Vector3(0, 0, 0.055 * k * s))
	f._add(p, "cl_r", Vector3(0, 0, -0.055 * k * s))
	p.open = clampf(float(p.open) + 0.16 * k * s, 0.0, 1.0)


# ======================================================================
# 手上有活的时候：性格叠在活上
# ======================================================================

## 手里有活，两个人也不该一个样。小满脖子上挂着耳机，干活时跟着拍子点头，肩膀松着；阿蘅哼歌，头和腰左右轻轻晃，吃到好吃的眯起眼。
## 都是一阵一阵的：BUSY_ON 秒里有，接着歇一会儿，不然就成了上了发条
const HUM := ["busy", "cook", "wash", "fix", "brush", "sweep", "chalk", "carry", "gaze", "sit", "type", "knit"]   ## 手上不用动脑子的活
const BUSY_ON := 7.0
const BUSY_ALL := 11.5

func _mood(lp: String, t: float) -> float:
	if not lp in HUM:
		return 0.0
	var u := fmod(t + 3.0 * f._seed, BUSY_ALL)
	return smoothstep(0.0, 0.8, u) * (1.0 - smoothstep(BUSY_ON - 0.8, BUSY_ON, u))


## 身子这一半：要在摆手之前加，手是照着胸口和脸找地方的
func manner(p: Dictionary, lp: String, t: float, dir: int) -> void:
	var on := _mood(lp, t)
	var away := wrapf(f._yaw, -PI, PI)
	var g := _glance()
	var turn: float = g.turn * _mate_at()
	if f.role == "mei" and absf(away) > 0.9:
		turn = 0.0                          # 面对面坐着，她的脸已经朝着他了，再转就只剩头发
	f._add(p, "chest", Vector3(0, turn * 0.12, 0))
	f._add(p, "neck", Vector3(-0.16 * absf(turn), turn * 0.46, 0))
	f._add(p, "head", Vector3(-0.05 * absf(turn), turn * 0.42, 0.10 * float(g.warm) * _mate_side()))
	if g.shy > 0.0:                         # 叫人逮着了：脖子一缩，脸往外一别
		f._add(p, "neck", Vector3(0.03, -0.20 * float(g.shy) * _mate_side(), 0))
		f._add(p, "head", Vector3(-0.04, -0.16 * float(g.shy) * _mate_side(), 0))
	f._add(p, "cl_l", Vector3(0, 0, 0.12 * float(g.shy) + 0.07 * float(g.warm)))
	f._add(p, "cl_r", Vector3(0, 0, -0.12 * float(g.shy) - 0.07 * float(g.warm)))
	if absf(away) > 0.9:
		# 面对面坐着，两张脸全是侧的：头往镜头这边偏一点
		f._add(p, "neck", Vector3(0, -signf(away) * 0.40, 0))
		f._add(p, "head", Vector3(0, -signf(away) * 0.34, 0))
	_rhythm(p, t, dir, on)
	if lp == "eat":
		var yum := _yum(t)
		f._add(p, "cl_l", Vector3(0, 0, 0.14 * yum))
		f._add(p, "cl_r", Vector3(0, 0, -0.14 * yum))
		f._add(p, "head", Vector3(0, 0, 0.07 * sin(t * 11.0) * yum))


## 手上有活时身子跟着什么走：小满跟着耳机里的拍子点头，阿蘅哼着歌晃
func _rhythm(p: Dictionary, t: float, dir: int, on: float) -> void:
	if f.role == "qing":
		f._add(p, "spine", Vector3(-0.04, 0, 0.03 * dir))
		f._add(p, "chest", Vector3(0.09, 0, 0.04 * dir))
		f._add(p, "neck", Vector3(-0.02, 0, -0.02 * dir))
		f._add(p, "head", Vector3(0.02, 0, -0.08 * dir))
		# 点头：往下砸得快，抬得慢；肩膀隔一拍跟一下
		var beat := pow(1.0 - fmod(t * 1.75, 1.0), 2.2)
		var off := pow(1.0 - fmod(t * 0.875 + 0.5, 1.0), 2.2)
		f._add(p, "neck", Vector3(0.055 * beat * on, 0, 0))
		f._add(p, "head", Vector3(0.045 * beat * on, 0, 0.03 * dir * sin(t * 1.75 * PI) * on))
		f._add(p, "cl_l", Vector3(0, 0, 0.05 * off * on))
		f._add(p, "cl_r", Vector3(0, 0, -0.05 * off * on))
	else:
		var sway := sin(t * 2.9) * on
		f._add(p, "chest", Vector3(-0.03, 0, 0.03 * dir - 0.030 * sway))
		f._add(p, "spine", Vector3(0, 0, 0.022 * sway))
		f._add(p, "head", Vector3(-0.02, 0, -0.07 * dir + 0.085 * sin(t * 2.9 - 0.7) * on))


## 两个人挨着各忙各的，隔一阵有一出小戏，两边照同一个钟（f.duo_t）走：
##   2.0 秒 小满偷看阿蘅一眼；3.4 秒阿蘅觉出来了，转过去；对上眼，小满赶紧别开脸，耳根红了；阿蘅笑一笑接着忙。
##   7.6 秒 换阿蘅看他；8.8 秒他也转过来，挑一下眉；两个人都笑了。
## 返回 {turn: 头转过去几分, eye: 眼睛转过去几分（总比头早一点）, shy: 叫人逮着了, warm: 笑}
const DUO := 13.0

func _glance() -> Dictionary:
	var out := {"turn": 0.0, "eye": 0.0, "shy": 0.0, "warm": 0.0}
	if f.duo_t < 0.0 or not f.mate.is_finite():
		return out
	var u := fmod(f.duo_t, DUO)
	if f.role == "qing":
		out.turn = _span(u, 2.00, 2.35, 3.95, 4.12) * 0.85 + _span(u, 8.75, 9.10, 10.7, 11.2)
		out.eye = _span(u, 1.88, 2.00, 3.88, 3.96) + _span(u, 8.62, 8.74, 10.6, 10.8)
		out.shy = _span(u, 3.95, 4.12, 5.0, 5.9)
		out.warm = _span(u, 9.35, 9.60, 10.9, 11.5)
	else:
		out.turn = _span(u, 3.35, 3.70, 5.30, 5.80) + _span(u, 7.60, 8.00, 10.3, 10.8)
		out.eye = _span(u, 3.22, 3.34, 5.20, 5.40) + _span(u, 7.46, 7.60, 10.2, 10.4)
		out.warm = _span(u, 4.05, 4.35, 5.6, 6.4) + _span(u, 9.45, 9.75, 10.9, 11.6)
	return out


static func _span(u: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, u) * (1.0 - smoothstep(c, d, u))


## 对方在我正前方的哪一边（弧度，正 = 左手边）。人就在旁边，头也只转到四分之三，剩下的交给眼睛，不然镜头里只剩后脑勺
func _mate_at() -> float:
	if not f.mate.is_finite():
		return 0.0
	var to: Vector3 = (f.transform.affine_inverse() * f.mate).rotated(Vector3.UP, -f._yaw)
	var most := 0.70 if f.role == "qing" else 0.48      # 阿蘅两鬓的头发长，再转就把脸挡没了
	return clampf(atan2(to.x, to.z), -most, most)


## 对方算在我哪一边。面对面坐着时正前方分不出左右，脸又往镜头偏着，那就算镜头里头那一边：眼睛往那边看，躲的时候往镜头这边躲
func _mate_side() -> float:
	var at := _mate_at()
	return signf(at) if absf(at) > 0.3 else signf(wrapf(f._yaw, -PI, PI))


## 好吃：隔一口来一回，咽下去之前肩膀一缩、眼睛一眯
func _yum(t: float) -> float:
	if f.role != "mei":
		return 0.0
	var u := fmod(t, 5.2)
	return smoothstep(1.28, 1.42, u) * (1.0 - smoothstep(2.05, 2.25, u))


## 脸这一半：要在动作写完表情之后加
func manner_face(p: Dictionary, lp: String, t: float) -> void:
	var on := _mood(lp, t)
	_rhythm_face(p, t, on)
	var g := _glance()
	var side := _mate_side()
	if p.has("look") or g.eye > 0.0 or g.shy > 0.0:
		p.look = (p.get("look", Vector2.ZERO) as Vector2).lerp(Vector2(0.62 * side, 0.10), g.eye).lerp(Vector2(-0.55 * side, 0.18), g.shy)
	p.flush = maxf(float(p.get("flush", 0.0)), 0.9 * float(g.shy) + 0.35 * float(g.warm))
	p.brow_up = maxf(float(p.brow_up), 0.85 * float(g.shy) + 0.6 * float(g.eye))
	p.smile = lerpf(float(p.smile), 0.95 if f.role == "mei" else 0.60, g.warm)
	p.smile = lerpf(float(p.smile), -0.45, g.shy)            # 抿着嘴，眉头往上吊：慌了，不是瞪人
	p.brow_knit = float(p.brow_knit) * (1.0 - float(g.shy))
	p.wide = maxf(float(p.get("wide", 0.0)), 0.45 * float(g.shy))
	p.happy = maxf(float(p.get("happy", 0.0)), float(g.warm) * (0.95 if f.role == "mei" else 0.0))
	p.smirk = float(p.get("smirk", 0.0)) * (1.0 - float(g.shy)) + (0.35 * float(g.warm) if f.role == "qing" else 0.0)
	p.open = float(p.get("open", 0.0)) * (1.0 - 0.8 * float(g.eye))
	if lp == "eat":
		var yum := _yum(t)
		p.happy = maxf(float(p.get("happy", 0.0)), yum)
		p.smile = lerpf(float(p.smile), 0.9, yum)
		if f.role == "qing":
			p.look = (p.look as Vector2) + Vector2(0.0, 0.10)


func _rhythm_face(p: Dictionary, t: float, on: float) -> void:
	if f.role == "qing":
		p.smirk = float(p.get("smirk", 0.0)) + 0.22
		p.smile = lerpf(float(p.smile), 0.30, 0.5)
		var flat: bool = f.muscles != null and f.stage in ["middle", "old"]   # 中年往后眉画平了，再抬就是一脸愁
		p.brow_up = maxf(float(p.get("brow_up", 0.0)), 0.04 if flat else 0.42 + 0.12 * on)   # 他的眉毛生得压眼，不抬一点看着像在生气
		p.brow_knit = float(p.get("brow_knit", 0.0)) * 0.3
	else:
		p.smile = clampf(float(p.smile) + 0.15 + 0.15 * on, 0.0, 1.0)
		p.brow_up = clampf(float(p.get("brow_up", 0.0)) + 0.15 + 0.15 * on, 0.0, 1.0)
		p.brow_knit = float(p.get("brow_knit", 0.0)) * 0.3
		# 哼歌：嘴撮着一开一合，跟着头晃
		p.open = maxf(float(p.get("open", 0.0)), 0.20 * on * absf(sin(t * 2.9)))
		p.round = maxf(float(p.get("round", 0.0)), 0.7 * on)


# ======================================================================
# 关键姿势
# ======================================================================

func _key(name: String) -> Dictionary:
	if not _keys.has(name):
		if name.begins_with("@"):
			_keys[name] = deck.key(name.substr(1))
		elif name.begins_with("%"):
			_keys[name] = show.key(name.substr(1))
		else:
			_keys[name] = call("_%s_%s" % [f.role, name])
		var mien := Faces.pose(name, f.role)
		if mien != "":
			_keys[name].face = Faces.of(mien, f.stage, f.role)     # 脸照表情册来
	return _keys[name]


## 在另一个姿势上改几处
func _from(name: String, change: Dictionary) -> Dictionary:
	var q := _key(name).duplicate(true)
	q.merge(change, true)
	return q


## 手插兜。兜里的手是攥着的：指头伸着会从敞着的前襟、短外套的下摆底下露出来
func _pocket() -> Dictionary:
	var hip: float = f._spec.hip_half
	return {"on": "hips", "at": Vector3(hip * 0.88, 0.012 * f.height, hip * 0.24), "fd": Vector3(-0.28, -1.0, -0.02), "pn": Vector3(-1, 0, -0.1), "pl": Vector3(0.85, -0.1, -1.0), "point": "wrist", "grip": "hold"}


func _hip_hand() -> Dictionary:
	var hip: float = f._spec.hip_half
	return {"on": "hips", "at": Vector3(hip * 1.06 + 0.004, 0.080 * f.height, hip * 0.05), "fd": Vector3(-0.35, -0.42, 0.85), "pn": Vector3(-1, -0.25, -0.2), "pl": Vector3(1, 0.05, -0.55), "point": "palm", "grip": "drape"}


## 小满：两手插兜，胯往前送，背松着弯，头低一点、歪一点，眼睛从刘海底下看人。一条反 C 线，底下两只脚别着，前头那只脚尖点地
func _qing_slouch() -> Dictionary:
	return {
		"hips": Vector3(-0.09, 0.10, -0.16), "spine": Vector3(-0.09, -0.02, 0.13), "chest": Vector3(0.17, -0.12, 0.13), "neck": Vector3(0.06, -0.10, -0.05), "head": Vector3(0.07, -0.14, -0.13),
		"x": -0.030, "z": 0.042, "ft_r": [0.20, 0.0, -0.012, 0.0, 0.16], "ft_l": [-0.75, 0.0, 0.085, 0.45, 0.05],
		"cl_l": Vector3(0, -0.10, 0.14), "cl_r": Vector3(0, -0.10, 0.05), "arm_l": _pocket(), "arm_r": _pocket(),
		"face": {"smile": 0.10, "smirk": 0.25, "brow_up": 0.05, "squint": 0.12}, "look": Vector2(-0.22, 0.12)}


## 捋刘海：近处那只手从兜里抽出来，插进额前的头发往后捋；胳膊肘往外架，别横在脸前头；眼睛往上瞟自己的头发
func _qing_fringe() -> Dictionary:
	return _from("slouch", {
		"chest": Vector3(0.10, -0.06, 0.13), "neck": Vector3(0.04, -0.06, -0.08), "head": Vector3(0.10, -0.06, -0.15),
		"cl_r": Vector3(0, -0.12, 0.16), "arm_r": {"on": "head", "at": Vector3(0.50, 1.00, 0.95), "fd": Vector3(-0.62, 0.55, -0.50), "pn": Vector3(-0.35, -0.60, -0.72), "pl": Vector3(1.0, -0.12, -0.10), "point": "palm", "grip": "drape"},
		"face": {"smile": 0.05, "brow_up": 0.35, "squint": 0.0, "smirk": 0.1}, "look": Vector2(-0.12, 0.55)})


## 望街那头：重心倒到另一条腿，头转过去，下巴抬起来
func _qing_street() -> Dictionary:
	return _from("slouch", {
		"hips": Vector3(-0.05, -0.02, 0.09), "spine": Vector3(-0.07, 0.06, -0.08), "chest": Vector3(0.10, 0.10, -0.08), "neck": Vector3(-0.02, 0.22, 0.03), "head": Vector3(-0.05, 0.26, 0.07),
		"x": 0.020, "z": 0.045, "ft_r": [1.05, 0.0, 0.030, 0.06, 0.42], "ft_l": [0.62, 0.0, 0.0, 0.0, 0.26],
		"face": {"smile": 0.05, "brow_up": 0.15, "squint": 0.30}, "look": Vector2(0.30, 0.10)})


## 打招呼：先沉一下，手从兜里抽出来，再往上一扬，停在太阳穴边；下巴跟着一挑
func _qing_yo_down() -> Dictionary:
	return _from("slouch", {
		"drop": 0.030, "chest": Vector3(0.24, -0.16, 0.10), "neck": Vector3(0.10, -0.10, 0.0), "head": Vector3(0.12, -0.12, -0.02),
		"arm_r": {"on": "hips", "at": Vector3(0.115, 0.10, 0.10), "fd": Vector3(-0.3, -0.5, 0.8), "pn": Vector3(-1, 0, 0), "pl": Vector3(0.9, -0.2, -1.0), "point": "palm", "grip": "relax"},
		"face": {"smile": 0.15, "brow_up": 0.1}, "look": Vector2(-0.26, 0.10)})


func _qing_yo() -> Dictionary:
	return _from("slouch", {
		"hips": Vector3(-0.08, 0.10, -0.14), "spine": Vector3(-0.09, -0.02, 0.10), "chest": Vector3(0.06, -0.14, 0.11), "neck": Vector3(-0.06, -0.12, -0.06), "head": Vector3(-0.08, -0.16, -0.12),
		"cl_r": Vector3(0, -0.06, 0.20), "arm_r": {"on": "head", "at": Vector3(1.75, 0.10, 0.95), "fd": Vector3(0.12, 0.98, 0.10), "pn": Vector3(-0.35, 0.0, 1.0), "pl": Vector3(0.9, -1.0, 0.0), "point": "palm", "grip": "two"},
		"face": {"smile": 0.55, "smirk": 0.45, "brow_up": 0.65, "open": 0.10}, "look": Vector2(-0.28, 0.02)})


func _qing_yo_flick() -> Dictionary:
	return _from("yo", {
		"head": Vector3(-0.04, -0.16, -0.16),
		"arm_r": {"on": "head", "at": Vector3(2.15, 0.30, 1.15), "fd": Vector3(0.42, 0.86, 0.30), "pn": Vector3(-0.35, -0.2, 1.0), "pl": Vector3(0.9, -1.0, 0.0), "point": "palm", "grip": "two"},
		"face": {"smile": 0.65, "smirk": 0.5, "brow_up": 0.45, "squint": 0.15}})


## 高兴：攥着拳头往下一拽，「成了」
func _qing_yes_down() -> Dictionary:
	return _from("slouch", {
		"drop": 0.05, "spine": Vector3(-0.02, 0.06, 0.05), "chest": Vector3(0.10, 0.16, 0.05), "neck": Vector3(-0.02, -0.12, 0), "head": Vector3(0.0, -0.16, 0),
		"arm_r": {"on": "chest", "at": Vector3(0.19, 0.27, 0.22), "fd": Vector3(-0.1, 1.0, 0.1), "pn": Vector3(-0.3, 0.1, -1.0), "pl": Vector3(0.8, -1.0, 0.1), "point": "grip", "grip": "fist"},
		"face": {"smile": 0.3, "brow_up": 0.6, "wide": 0.5, "open": 0.2}, "look": Vector2(-0.24, 0.05)})


func _qing_yes() -> Dictionary:
	return _from("slouch", {
		"drop": 0.075, "hips": Vector3(0.05, 0.16, -0.10), "spine": Vector3(0.10, -0.08, 0.10), "chest": Vector3(0.12, -0.26, 0.14), "neck": Vector3(-0.06, 0.02, -0.06), "head": Vector3(-0.06, 0.0, -0.10),
		"z": 0.020, "ft_r": [0.75, 0.0, -0.060, 0.12, 0.34], "ft_l": [1.35, 0.0, 0.105, 0.0, 0.40],
		"cl_r": Vector3(0, 0.12, 0.05), "arm_r": {"on": "chest", "at": Vector3(0.205, 0.055, 0.20), "fd": Vector3(-0.10, 0.98, 0.12), "pn": Vector3(-0.55, 0.1, -0.85), "pl": Vector3(0.55, -1.0, -0.2), "point": "grip", "grip": "fist"},
		"face": {"smile": 1.0, "open": 0.55, "happy": 0.40, "brow_up": 0.7}, "look": Vector2(-0.30, 0.05)})


## 笑：偏过头去，手背挡着嘴，肩膀直抖
func _qing_ha_in() -> Dictionary:
	return _from("slouch", {"chest": Vector3(0.04, -0.08, 0.08), "neck": Vector3(-0.04, -0.06, 0), "head": Vector3(-0.06, -0.10, 0.02),
		"face": {"smile": 0.35, "brow_up": 0.5, "wide": 0.3, "open": 0.12}})


func _qing_ha() -> Dictionary:
	return _from("slouch", {
		"spine": Vector3(0.02, 0.04, 0.08), "chest": Vector3(0.22, 0.00, 0.08), "neck": Vector3(0.05, -0.06, 0.04), "head": Vector3(0.03, -0.10, 0.13),
		"cl_r": Vector3(0, -0.14, 0.14), "arm_r": {"on": "head", "at": Vector3(0.22, -1.02, 1.42), "fd": Vector3(-0.66, 0.74, 0.0), "pn": Vector3(-0.15, 0.1, -1.0), "pl": Vector3(0.8, -1.0, 0.15), "point": "palm", "grip": "hold"},
		"face": {"smile": 0.95, "open": 0.40, "happy": 0.95, "brow_up": 0.35}, "look": Vector2(0.05, -0.15)})


## 生气：不吵，把脸别开，下巴收紧，眼睛斜着扫回来
func _qing_mad_in() -> Dictionary:
	return _from("slouch", {"chest": Vector3(0.06, -0.14, 0.08), "neck": Vector3(-0.04, -0.14, 0), "head": Vector3(-0.02, -0.20, -0.02), "cl_l": Vector3(0, -0.04, 0.14), "cl_r": Vector3(0, -0.04, 0.16),
		"face": {"smile": -0.2, "brow_knit": 0.7, "wide": 0.35}})


func _qing_mad() -> Dictionary:
	return _from("slouch", {
		"hips": Vector3(-0.04, 0.16, -0.09), "spine": Vector3(-0.05, 0.10, 0.07), "chest": Vector3(0.12, 0.04, 0.06), "neck": Vector3(0.04, -0.02, 0.02), "head": Vector3(0.10, -0.03, 0.08),
		"ft_r": [0.55, 0.0, -0.02, 0.0, 0.22], "ft_l": [1.20, 0.0, 0.04, 0.0, 0.40], "cl_l": Vector3(0, -0.06, 0.15), "cl_r": Vector3(0, -0.06, 0.15),
		"face": {"smile": -0.45, "brow_knit": 1.0, "squint": 0.40, "smirk": -0.3}, "look": Vector2(-0.62, 0.05)})


## 难过：先提一口气，再从肩膀开始往下塌，手还插着兜；头最后低下去
func _qing_sigh() -> Dictionary:
	return _from("slouch", {"spine": Vector3(-0.12, 0, 0.08), "chest": Vector3(0.02, -0.06, 0.06), "neck": Vector3(-0.02, -0.06, 0), "head": Vector3(-0.04, -0.08, -0.03), "cl_l": Vector3(0, 0, 0.20), "cl_r": Vector3(0, 0, 0.20),
		"face": {"smile": -0.3, "brow_up": 0.4, "brow_knit": 0.2, "open": 0.10}, "look": Vector2(0.05, 0.15)})


func _qing_sad() -> Dictionary:
	return _from("slouch", {
		"spine": Vector3(-0.02, 0.02, 0.07), "chest": Vector3(0.30, 0.02, 0.06), "neck": Vector3(0.08, 0.00, 0.05), "head": Vector3(0.06, 0.00, 0.12), "z": 0.040, "drop": 0.010,
		"cl_l": Vector3(0, -0.20, -0.10), "cl_r": Vector3(0, -0.20, -0.08), "face": {"smile": -0.75, "brow_up": 0.7, "brow_knit": 0.25, "blink": 0.12}, "look": Vector2(0.12, -0.60)})


## 不好意思：手绕到后脖颈搓着，肩膀耸起来，脸扭开，嘴角压不住
func _qing_shy_in() -> Dictionary:
	return _from("slouch", {"drop": 0.02, "head": Vector3(-0.03, -0.16, 0), "cl_l": Vector3(0, 0, 0.16), "cl_r": Vector3(0, 0, 0.16), "face": {"wide": 0.7, "brow_up": 0.8, "open": 0.12, "flush": 0.3}, "look": Vector2(-0.26, 0.05)})


func _qing_shy() -> Dictionary:
	return _from("slouch", {
		"spine": Vector3(-0.07, 0.03, 0.10), "chest": Vector3(0.12, -0.06, 0.12), "neck": Vector3(0.08, -0.12, 0.05), "head": Vector3(0.07, -0.24, 0.15), "cl_l": Vector3(0, -0.06, 0.14), "cl_r": Vector3(0, 0.04, 0.22),
		"arm_r": {"on": "head", "at": Vector3(0.40, -0.55, -0.92), "fd": Vector3(-0.70, 0.40, -0.35), "pn": Vector3(-0.1, 0.0, 1.0), "pl": Vector3(1.0, 0.35, 0.35), "point": "palm", "grip": "drape"},
		"face": {"smile": 0.45, "smirk": 0.25, "brow_up": 1.0, "flush": 1.0}, "look": Vector2(-0.50, -0.10)})


## 说：朝着对方那只手从兜里掏出来，往两人中间一摊，手心朝上；远看也认得出是在说话
func _qing_say_open() -> Dictionary:
	return _from("slouch", {
		"chest": Vector3(0.13, 0.02, 0.12), "neck": Vector3(0.05, -0.02, -0.05), "head": Vector3(0.03, -0.04, -0.12), "cl_l": Vector3(0, -0.14, 0.10),
		"arm_l": {"on": "chest", "at": Vector3(0.265, -0.060, 0.215), "fd": Vector3(0.70, 0.22, 0.68), "pn": Vector3(-0.15, 0.96, -0.2), "pl": Vector3(0.45, -1.0, -0.45), "point": "palm", "grip": "cup"},
		"face": {"smile": 0.35, "smirk": 0.3, "brow_up": 0.25}, "look": Vector2(-0.20, 0.06)})


## 再把手抬高、往外一撇：「就那边」，重心跟着倒过去，下巴也抬起来
func _qing_say_far() -> Dictionary:
	return _from("street", {
		"chest": Vector3(0.08, 0.04, -0.03), "neck": Vector3(0.0, 0.02, 0.0), "head": Vector3(-0.04, 0.0, 0.05), "cl_l": Vector3(0, -0.10, 0.18),
		"arm_l": {"on": "chest", "at": Vector3(0.290, 0.060, 0.150), "fd": Vector3(0.62, 0.75, 0.22), "pn": Vector3(0.10, 0.30, 0.95), "pl": Vector3(0.50, -1.0, -0.35), "point": "palm", "grip": "relax"},
		"face": {"smile": 0.20, "brow_up": 0.50, "squint": 0.10}, "look": Vector2(0.10, 0.12)})


## 耸肩：两手一摊，肩膀提起来，嘴角一歪。说完了，爱信不信
func _qing_shrug() -> Dictionary:
	var hand := {"on": "chest", "at": Vector3(0.300, -0.050, 0.120), "fd": Vector3(0.92, 0.22, 0.32), "pn": Vector3(-0.10, 0.98, 0.05), "pl": Vector3(0.25, -1.0, -0.65), "point": "palm", "grip": "cup"}
	return _from("slouch", {
		"chest": Vector3(0.10, -0.04, 0.08), "neck": Vector3(0.10, -0.02, -0.08), "head": Vector3(0.0, -0.02, -0.16), "cl_l": Vector3(0, 0, 0.24), "cl_r": Vector3(0, 0, 0.24), "arm_l": hand, "arm_r": hand.duplicate(),
		"face": {"smile": 0.45, "smirk": 0.55, "brow_up": 0.6}, "look": Vector2(-0.22, 0.05)})


## 听：头往说话的人那边一歪，眼睛带笑
func _qing_hear() -> Dictionary:
	return _from("slouch", {"chest": Vector3(0.18, -0.04, 0.08), "neck": Vector3(0.05, -0.02, -0.07), "head": Vector3(0.05, 0.0, -0.17), "face": {"smile": 0.50, "smirk": 0.4, "brow_up": 0.25, "squint": 0.2}})


## 阿蘅：胯顶到一边，前头那条腿搭过来点着脚尖，一只手叉腰，头往另一边歪。一条 S 线
func _mei_pop() -> Dictionary:
	return {
		"hips": Vector3(0.02, 0.14, -0.19), "spine": Vector3(-0.09, -0.04, 0.17), "chest": Vector3(-0.05, -0.16, 0.13), "neck": Vector3(0.03, -0.12, -0.05), "head": Vector3(-0.02, -0.16, -0.13),
		"x": -0.036, "z": 0.030, "ft_r": [0.22, 0.0, -0.012, 0.0, 0.14], "ft_l": [-0.05, 0.0, 0.092, 0.20, 0.30],
		"cl_l": Vector3(0, 0.02, -0.05), "cl_r": Vector3(0, 0.04, 0.10), "arm_r": _hip_hand(),
		"arm_l": {"sh": Vector3(0.16, 0.10, 0.20), "el": Vector3(-0.46, 0, -0.04), "hand": Vector3(-0.22, -0.35, 0.22), "grip": "soft"},
		"face": {"smile": 0.62, "brow_up": 0.20, "smirk": -0.15}, "look": Vector2(-0.24, 0.04)}


## 别头发：远处那只手顺着鬓角往耳后带，头往手那边让，眼睛垂下去
func _mei_tuck() -> Dictionary:
	return _from("pop", {
		"spine": Vector3(-0.05, -0.04, 0.13), "chest": Vector3(-0.02, -0.10, 0.08), "neck": Vector3(0.08, -0.06, 0.02), "head": Vector3(0.09, -0.06, 0.14),
		"cl_l": Vector3(0, -0.02, 0.16), "arm_l": {"on": "head", "at": Vector3(0.92, -0.10, 0.12), "fd": Vector3(-0.30, 0.62, -0.72), "pn": Vector3(-0.9, 0.0, -0.3), "pl": Vector3(0.8, -1.0, 0.35), "point": "tips", "grip": "drape"},
		"face": {"smile": 0.35, "blink": 0.15}, "look": Vector2(0.10, -0.40)})


## 背着手探头：上身往前倾，从下往上看人，笑
func _mei_peek() -> Dictionary:
	var hip: float = f._spec.hip_half
	var H: float = f.height
	var back := {"on": "hips", "at": Vector3(0.010 * H, 0.000 * H, -(hip + 0.034 * H)), "fd": Vector3(-0.45, -0.85, 0.05), "pn": Vector3(-0.3, 0.1, -1.0), "pl": Vector3(0.8, 0.0, -0.8), "point": "palm", "grip": "hold"}
	return {
		"hips": Vector3(0.20, 0.06, 0.10), "spine": Vector3(0.10, -0.04, -0.08), "chest": Vector3(0.02, -0.12, -0.10), "neck": Vector3(-0.12, -0.10, 0.04), "head": Vector3(-0.14, -0.14, 0.17),
		"x": 0.020, "z": -0.010, "ft_r": [0.45, 0.0, 0.055, 0.10, -0.08], "ft_l": [0.30, 0.0, -0.010, 0.0, 0.10],
		"cl_l": Vector3(0, 0.12, 0.02), "cl_r": Vector3(0, 0.12, 0.02), "arm_l": back, "arm_r": back.duplicate(),
		"face": {"smile": 0.75, "brow_up": 0.45, "happy": 0.15}, "look": Vector2(-0.26, 0.10)}


## 打招呼：先缩一下蓄着劲，再整个人往上蹿，胳膊举过头，后脚翘起来
func _mei_hi_down() -> Dictionary:
	return _from("pop", {
		"drop": 0.055, "hips": Vector3(0.05, 0.10, -0.08), "spine": Vector3(0.06, -0.02, 0.05), "chest": Vector3(0.10, -0.10, 0.04), "neck": Vector3(0.02, -0.10, 0), "head": Vector3(-0.02, -0.14, 0.02),
		"ft_l": [0.55, 0.0, 0.030, 0.10, 0.20],
		"arm_r": {"sh": Vector3(0.10, 0.10, 0.30), "el": Vector3(-1.35, 0, 0.05), "hand": Vector3(0, 0.3, 0), "grip": "relax"},
		"face": {"smile": 0.5, "brow_up": 0.8, "wide": 0.5, "open": 0.1}, "look": Vector2(-0.28, 0.06)})


func _mei_hi() -> Dictionary:
	return {
		"hips": Vector3(-0.02, 0.12, 0.10), "spine": Vector3(-0.08, -0.06, 0.12), "chest": Vector3(-0.08, -0.14, 0.12), "neck": Vector3(-0.02, -0.12, -0.05), "head": Vector3(-0.06, -0.14, -0.17),
		"x": 0.025, "z": 0.035, "ft_l": [0.18, 0.0, 0.0, 0.22, 0.12], "ft_r": [0.55, 0.075, -0.115, 1.05, 0.15],
		"cl_l": Vector3(0, 0.05, 0.02), "cl_r": Vector3(0, 0.0, 0.16),
		"arm_r": {"sh": Vector3(-0.30, 0.25, 2.35), "el": Vector3(-0.42, 0, 0.30), "hand": Vector3(0, 1.25, 0), "grip": "open"},
		"arm_l": {"sh": Vector3(0.42, 0.10, 0.42), "el": Vector3(-0.35, 0, 0), "hand": Vector3(-0.15, -0.3, 0.35), "grip": "soft"},
		"face": {"smile": 1.0, "open": 0.55, "happy": 0.55, "brow_up": 0.6}, "look": Vector2(-0.26, 0.04)}


## 高兴：蹲、蹦、落地压一下、站稳了两只拳头还攥在下巴底下
func _mei_hop_down() -> Dictionary:
	return _fists({"drop": 0.16, "hips": Vector3(0.14, 0.08, 0), "spine": Vector3(0.10, -0.04, 0), "chest": Vector3(0.10, -0.08, 0), "neck": Vector3(-0.10, -0.12, 0), "head": Vector3(-0.12, -0.14, 0.02)},
		{"smile": 0.6, "brow_up": 0.8, "wide": 0.5}, {"sh": Vector3(0.55, 0.0, 0.30), "el": Vector3(-0.70, 0, 0), "hand": Vector3.ZERO, "grip": "fist"})


func _mei_hop() -> Dictionary:
	var q := _fists({"hips": Vector3(-0.04, 0.08, -0.06), "spine": Vector3(-0.12, -0.04, 0.05), "chest": Vector3(-0.12, -0.10, 0.06), "neck": Vector3(-0.02, -0.12, 0), "head": Vector3(-0.06, -0.14, -0.10)},
		{"smile": 1.0, "open": 0.75, "happy": 0.8, "brow_up": 0.7}, {"sh": Vector3(-0.45, 0.2, 2.45), "el": Vector3(-0.75, 0, 0.2), "hand": Vector3(0.1, 0.9, 0), "grip": "fist"})
	q.ft_l = [0.45, 0.115, -0.03, 0.75, 0.05]
	q.ft_r = [0.40, 0.215, -0.17, 1.35, 0.0]
	return q


func _mei_hop_land() -> Dictionary:
	return _fists({"drop": 0.13, "hips": Vector3(0.12, 0.08, 0), "spine": Vector3(0.08, -0.04, 0), "chest": Vector3(0.06, -0.10, 0), "neck": Vector3(-0.06, -0.12, 0), "head": Vector3(-0.04, -0.14, 0)},
		{"smile": 1.0, "open": 0.5, "happy": 1.0, "brow_up": 0.4}, _chin_fist())


func _mei_hop_end() -> Dictionary:
	var q := _fists({"hips": Vector3(0.02, 0.10, -0.11), "spine": Vector3(-0.03, -0.04, 0.10), "chest": Vector3(0.03, -0.12, 0.09), "neck": Vector3(0.0, -0.12, -0.05), "head": Vector3(-0.02, -0.14, -0.16)},
		{"smile": 1.0, "open": 0.45, "happy": 0.9, "brow_up": 0.5}, _chin_fist())
	q.x = -0.02
	q.ft_l = [0.35, 0.0, 0.04, 0.30, -0.12]
	return q


func _fists(q: Dictionary, face: Dictionary, arm: Dictionary) -> Dictionary:
	q.merge({"x": 0.0, "z": 0.03, "ft_l": [0.55, 0.0, 0.015, 0.0, 0.05], "ft_r": [0.55, 0.0, -0.015, 0.0, 0.05], "arm_l": arm, "arm_r": arm.duplicate(), "cl_l": Vector3(0, 0, 0.06), "cl_r": Vector3(0, 0, 0.06), "face": face, "look": Vector2(-0.24, 0.05)})
	return q


func _chin_fist() -> Dictionary:
	return {"on": "head", "at": Vector3(0.46, -1.55, 1.10), "fd": Vector3(-0.35, 0.90, -0.05), "pn": Vector3(-0.9, 0.1, -0.3), "pl": Vector3(0.6, -1.0, -0.1), "point": "grip", "grip": "fist"}


## 笑：先吸一口气往后仰，再捂着肚子弯下去
func _mei_ha_in() -> Dictionary:
	return _from("pop", {"spine": Vector3(-0.12, -0.04, 0.10), "chest": Vector3(-0.12, -0.12, 0.08), "neck": Vector3(-0.06, -0.10, 0), "head": Vector3(-0.10, -0.12, -0.04),
		"face": {"smile": 0.6, "brow_up": 0.8, "wide": 0.4, "open": 0.3}})


func _mei_ha() -> Dictionary:
	var hip: float = f._spec.hip_half
	return {
		"hips": Vector3(0.16, 0.10, -0.12), "spine": Vector3(0.18, -0.06, 0.10), "chest": Vector3(0.16, -0.10, 0.10), "neck": Vector3(-0.10, -0.10, -0.03), "head": Vector3(-0.12, -0.12, -0.16),
		"drop": 0.05, "x": -0.02, "z": -0.005, "ft_r": [0.40, 0.0, 0.0, 0.0, 0.10], "ft_l": [0.55, 0.0, 0.055, 0.16, -0.10],
		"cl_l": Vector3(0, -0.08, 0.10), "cl_r": Vector3(0, -0.08, 0.10),
		"arm_l": {"on": "hips", "at": Vector3(-0.015, 0.125 * f.height, hip + 0.050), "fd": Vector3(-0.92, 0.10, 0.10), "pn": Vector3(0.0, 0.0, -1.0), "pl": Vector3(1.0, -0.5, -0.1), "point": "palm", "grip": "drape"},
		"arm_r": {"on": "head", "at": Vector3(0.10, -1.02, 1.50), "fd": Vector3(-0.72, 0.66, 0.05), "pn": Vector3(-0.1, 0.1, -1.0), "pl": Vector3(0.7, -1.0, 0.1), "point": "palm", "grip": "drape"},
		"face": {"smile": 1.0, "open": 0.80, "happy": 1.0, "brow_up": 0.6}, "look": Vector2(-0.2, 0.0)}


## 赌气：抱着胳膊扭过身去，腮帮子鼓着，眼睛还往回瞟
func _mei_mad_in() -> Dictionary:
	return _from("pop", {"drop": 0.02, "spine": Vector3(-0.06, -0.06, 0.08), "chest": Vector3(-0.10, -0.18, 0.05), "neck": Vector3(-0.04, -0.12, 0), "head": Vector3(-0.04, -0.18, 0.02), "cl_l": Vector3(0, 0, 0.18), "cl_r": Vector3(0, 0, 0.18),
		"face": {"smile": -0.3, "brow_knit": 0.8, "wide": 0.6, "open": 0.12}})


func _mei_mad() -> Dictionary:
	var hip: float = f._spec.hip_half
	var tor: float = f._spec.torso
	return {
		"hips": Vector3(0.0, 0.22, -0.15), "spine": Vector3(-0.08, 0.12, 0.13), "chest": Vector3(-0.02, 0.06, 0.10), "neck": Vector3(0.0, -0.10, 0.0), "head": Vector3(-0.06, -0.12, 0.10),
		"x": -0.030, "z": 0.030, "ft_r": [0.30, 0.0, -0.01, 0.0, 0.14], "ft_l": [1.00, 0.0, 0.080, 0.0, 0.48],
		"cl_l": Vector3(0, -0.06, 0.12), "cl_r": Vector3(0, -0.06, 0.12),
		"arm_r": {"on": "chest", "at": Vector3(-hip * 0.72, tor * 0.02, hip * 0.96), "fd": Vector3(-0.90, 0.32, -0.25), "pn": Vector3(-0.2, -0.1, -1.0), "pl": Vector3(1.0, -0.9, 0.35), "point": "palm", "grip": "drape"},
		"arm_l": {"on": "chest", "at": Vector3(-hip * 0.62, tor * 0.05, hip * 0.66), "fd": Vector3(-0.95, 0.15, -0.35), "pn": Vector3(0.0, 0.1, -1.0), "pl": Vector3(1.0, -0.9, 0.35), "point": "palm", "grip": "flat"},
		"face": {"smile": -0.55, "brow_knit": 0.95, "puff": 0.8, "squint": 0.15}, "look": Vector2(-0.34, 0.06)}


## 难过：一只手攥住另一条胳膊，肩膀缩起来，脚尖往里
func _mei_sigh() -> Dictionary:
	return _from("pop", {"spine": Vector3(-0.10, -0.03, 0.10), "chest": Vector3(-0.08, -0.10, 0.08), "head": Vector3(-0.06, -0.10, -0.04), "cl_l": Vector3(0, 0, 0.18), "cl_r": Vector3(0, 0, 0.18),
		"face": {"smile": -0.25, "brow_up": 0.6, "open": 0.12}, "look": Vector2(-0.1, 0.12)})


func _mei_sad() -> Dictionary:
	var hip: float = f._spec.hip_half
	return {
		"hips": Vector3(0.03, 0.06, -0.08), "spine": Vector3(0.02, 0.0, 0.07), "chest": Vector3(0.14, 0.02, 0.06), "neck": Vector3(0.06, -0.02, 0.04), "head": Vector3(0.04, -0.04, 0.15), "x": -0.012, "drop": 0.012,
		"ft_r": [0.42, 0.0, -0.005, 0.0, -0.10], "ft_l": [0.48, 0.0, 0.030, 0.05, -0.22], "cl_l": Vector3(0, -0.20, 0.02), "cl_r": Vector3(0, -0.20, 0.02),
		"arm_l": {"sh": Vector3(-0.05, 0.10, 0.06), "el": Vector3(-0.30, 0, 0), "hand": Vector3(-0.05, -0.3, 0), "grip": "relax"},
		"arm_r": {"on": "chest", "at": Vector3(-hip * 1.10, -float(f._spec.torso) * 0.16, hip * 0.62), "fd": Vector3(-0.95, 0.12, -0.30), "pn": Vector3(-0.25, 0.0, -1.0), "pl": Vector3(1.0, -0.75, 0.1), "point": "palm", "grip": "drape"},
		"face": {"smile": -0.85, "brow_up": 0.85, "brow_knit": 0.2, "blink": 0.12}, "look": Vector2(0.10, -0.55)}


## 不好意思：两只手缠在身前，一个膝盖往里扣，低着头从刘海底下看人
func _mei_shy_in() -> Dictionary:
	return _from("pop", {"drop": 0.02, "head": Vector3(-0.05, -0.14, -0.02), "cl_l": Vector3(0, 0, 0.18), "cl_r": Vector3(0, 0, 0.18), "face": {"wide": 0.7, "brow_up": 0.9, "open": 0.15, "flush": 0.4}})


func _mei_shy() -> Dictionary:
	var hip: float = f._spec.hip_half
	var H: float = f.height
	return {
		"hips": Vector3(0.02, 0.18, -0.12), "spine": Vector3(-0.02, 0.04, 0.12), "chest": Vector3(0.02, 0.06, 0.08), "neck": Vector3(0.05, -0.06, 0.02), "head": Vector3(0.02, -0.08, 0.15), "x": -0.022,
		"ft_r": [0.40, 0.0, -0.005, 0.0, 0.02], "ft_l": [0.62, 0.0, 0.040, 0.32, -0.42], "cl_l": Vector3(0, -0.14, 0.12), "cl_r": Vector3(0, -0.14, 0.12),
		"arm_l": {"on": "hips", "at": Vector3(0.006 * H, 0.022 * H, hip + 0.048 * H), "fd": Vector3(-0.62, -0.78, 0.08), "pn": Vector3(-0.2, 0.1, -1.0), "pl": Vector3(1.0, 0.0, -0.45), "point": "palm", "grip": "drape"},
		"arm_r": {"on": "hips", "at": Vector3(0.006 * H, 0.036 * H, hip + 0.064 * H), "fd": Vector3(-0.62, -0.78, 0.08), "pn": Vector3(-0.2, 0.1, -1.0), "pl": Vector3(1.0, 0.0, -0.45), "point": "palm", "grip": "drape"},
		"face": {"smile": 0.60, "brow_up": 0.7, "flush": 1.0, "squint": 0.10}, "look": Vector2(-0.45, 0.22)}


## 说：两只手比画；一根指头一点，「我跟你讲」
func _mei_say_two() -> Dictionary:
	var hand := {"on": "chest", "at": Vector3(0.165, -0.070, 0.235), "fd": Vector3(0.25, 0.42, 0.85), "pn": Vector3(-0.65, 0.72, 0.0), "pl": Vector3(0.8, -1.0, -0.4), "point": "palm", "grip": "cup"}
	return _from("pop", {
		"hips": Vector3(0.05, 0.12, -0.13), "spine": Vector3(0.0, -0.04, 0.12), "chest": Vector3(0.04, -0.14, 0.10), "head": Vector3(-0.05, -0.12, -0.12), "arm_l": hand, "arm_r": hand.duplicate(), "cl_l": Vector3(0, -0.08, 0.06), "cl_r": Vector3(0, -0.08, 0.06),
		"face": {"smile": 0.65, "brow_up": 0.45}, "look": Vector2(-0.22, 0.06)})


func _mei_say_point() -> Dictionary:
	return _from("pop", {
		"hips": Vector3(0.08, 0.10, -0.15), "spine": Vector3(0.05, -0.04, 0.13), "chest": Vector3(0.05, -0.16, 0.10), "head": Vector3(-0.06, -0.12, -0.17), "arm_l": _key("pop").arm_r,
		"arm_r": {"on": "chest", "at": Vector3(0.175, 0.045, 0.215), "fd": Vector3(0.05, 0.98, 0.18), "pn": Vector3(-0.55, 0.0, 0.8), "pl": Vector3(0.7, -1.0, -0.1), "point": "palm", "grip": "point"},
		"face": {"smile": 0.60, "brow_up": 0.65, "smirk": -0.3}, "look": Vector2(-0.24, 0.05)})


## 听：两手背在身后，身子往前凑
func _mei_hear() -> Dictionary:
	return _from("peek", {"face": {"smile": 0.60, "brow_up": 0.50}})
