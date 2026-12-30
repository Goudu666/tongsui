extends Node
## 一直做一件事的声音（docs/PURSUITS.md；动作在 world3d/pursuit3d.gd）：看着 3D 小人的手脚出声，不是自己放自己的。
##   看书   翻页那一下纸响                      画画   起稿是铅笔，上色是画笔，抬手蘸颜料就停
##   弹吉他、弹琴   真弹：手生磕磕绊绊，会了，手熟了，三段都是游戏的主题；弹错、调弦的时候轻下去
##   拉二胡、唱歌、带合唱   一样是真拉真唱，分三段；写歌是铅笔响，哼一遍的时候真哼
##          自己写过的歌（人生里 works 那张单子，tag 是 song）各有各的曲子（sfx/made_<哪首>.ogg，tools/audio/songs/made.py）：
##          刚写成的那一下从头响一遍；练一阵琴弹一首；台上专弹自己的；头上冒出「《哪首》」就换成哪首
##   乒乓球   碰拍、碰墙、落台，照 pursuit3d.gd 的球走
##   羽毛球 碰拍那一下照 birdie3d.gd 的单子：杀球最响最脆，吊球、往上颠的最轻；头顶球拍子先呼一声；没接着的落地
##   下水游泳   蹦进去、手入水、打水、蹬水、扎猛子、泼水、歇着踩水，照 swim3d.gd 溅起来的水走；呛了一口会咳
##   手上的活（motion3d.gd 的那几套循环，_hands 里一样一段）：炒菜的铲子和颠锅、扳子、搓衣服、写字的笔、键盘、粉笔、毛笔、棋子、
##          搬箱子、鱼咬钩、按快门、浇花剪枝、铲土，都是手到了那一下才响，不再隔十秒放同一小段
##   过日子的活（做饭、和面、炖汤、养花）在 chore_sound.gd；干活挣钱的（砌墙、锉活、站柜台、管账、查房）在 trade_sound.gd；
##          消遣（下棋、照相、暗房、写毛笔字、地书、搂着跳、上台跳完谢幕）在 leisure_sound.gd
##   跑步   原地颠着的脚步，歇下来喘两口        颠球、拍球   球碰着脚、碰着地的那一下
## 观察者（main_observer.gd）每帧喂 watch()。素材：sfx/work_*.ogg（真录音）、sfx/play_*.ogg（tools/audio/songs/practice.py，唱的是真人的嗓子）。
## 两个人都在弹的时候只放一个人的（自己的先），两段同一支曲子速度不同，叠着听是乱的。

const Chores := preload("res://scripts/audio/chore_sound.gd")
const Trades := preload("res://scripts/audio/trade_sound.gd")
const Leisure := preload("res://scripts/audio/leisure_sound.gd")
const SFX_DIR := "res://audio/sfx/"
## 这几样自己出声，观察者就不再放行动音了（借来的动作带着借来的声音：练吉他会响二胡）
const OWN := ["pore", "strum", "keys", "draw", "laps", "juggle", "dribble", "rally", "birdie", "swim", "sing", "lead", "score", "huqin",
	"recite", "chalk", "tell", "lab", "pen", "mural",
	"wok", "dough", "soup", "garden", "prune", "repot",
	"mason", "filing", "till", "books", "ward",
	"board", "lens", "tray", "ink", "water", "waltz", "sway", "dance", "pad", "show"]
## 手上的活：哪套动作 → 原来放哪几条行动音的才归这儿管（一套动作借给好多件事：买东西也是「抱着」，不该响箱子）；空的是都管
const HANDS := {"cook": [], "chalk": [], "camera": [], "wash": ["act_wash"], "fix": ["act_work"], "write": ["act_study"], "type": ["act_typing", "act_stamp"],
	"brush": ["act_brush"], "chess": ["act_chess"], "carry": ["act_heave", "act_sweep"], "fish": ["act_fish", "act_wade"], "busy": ["act_water"], "dig": ["act_water", "act_sand"]}
const PLAYS := {"strum": "guitar", "keys": "piano", "huqin": "huqin", "sing": "sing", "lead": "choir", "score": "sing"}
## 几分功夫算「会了」、算「手熟」
const LEVELS := [["good", 0.65], ["mid", 0.3], ["raw", 0.0]]
const PLAY_DB := -3.0
const LOOP_DB := {"work_pencil": -12.0, "work_brush": -12.0, "work_tread": -15.0, "work_sizzle": -17.0, "work_type": -9.0, "work_bubble": -14.0, "work_stage_clap": -10.0}
const EBB := {"work_stage_clap": 20.0}   ## 掌声是慢慢起、慢慢落的，一秒几分贝；别的一抬手就停
## 羽毛球打出去的是哪种球：[响的是什么, 多响]。录音棚里量过，杀球比吊球响二十分贝（docs/AUDIO_STUDY.md），游戏里收成八分贝，轻的也听得见
const SHOTS := {"smash": ["work_smash_", -5.0], "clear": ["work_clear_", -8.0], "lift": ["work_clear_", -9.5], "serve": ["work_clear_", -10.0], "drive": ["work_clear_", -7.5],
	"high": ["work_clear_", -9.0], "drop": ["work_tap_", -12.0], "tap": ["work_tap_", -13.0]}
const SHOOT_FROM := 0.45               ## 投篮：头一个球第几秒起手，一个球几秒，第几秒出手、第几秒接回来（pursuit3d.gd 的 _shot）
const SHOOT := 2.35
const LET := 0.92
const CAUGHT := 1.70
const LATE := 0.055                   ## 画出来的球拍比单子上慢这么多（birdie3d.gd 的 LAG）
const HUSH := {"strum": ["flub", "tune"], "keys": ["flub", "page"], "draw": ["measure", "lean", "dip", "smudge"],
	"sing": ["crack", "learn", "bow"], "lead": ["cutoff"], "huqin": ["flub", "train"], "score": ["hum", "strike", "count", "aha"]}   ## 演到这几出，手不在弦上、纸上
const THEIRS_DB := -6.0
const DRILL := 26.0                   ## 练这么多秒，弹一首自己的
## 歌名当场起的那几首（vary.yaml，id 是 v_ 开头）一首一个名字，谱不过来：照歌名借一首同一样乐器的，同一个名字总是同一首
const LEND := {
	"guitar": ["again", "wide", "sleep", "sack", "names", "tin", "roof", "umbrella", "lamp", "stairs", "scrap", "half", "beat", "ahead"],
	"piano": ["hush", "pigeon", "snow", "chair", "steps", "sketch", "onion", "dodge", "deaf"],
	"huqin": ["unload", "kite", "sun", "cabbage", "horn", "bit", "river", "stone"],
}
const FANFARE := 4.0                  ## 写成一首，收尾那几个音（made_song）先响完，再从头弹
const ASK_LIVES := 20.0               ## 点了一首，这么多秒里手上腾不出来就算了

## 念书那几样（study3d.gd）站不开的地方坐着做，手上换成哪一样
const SEATED := {"recite": "pore", "chalk": "pen", "lab": "pen", "mural": "draw"}
## 踱步、讲题、画大画的步子第几秒迈（一圈多少秒的几分之几另算），迈出去 0.42 秒落地。和 study3d.gd 的 TRAIL、_chalk、_mural 是同一份数
const TREAD := [0.0, 0.62, 1.24, 1.86, 2.5, 10.0, 10.5, 11.12, 11.74, 12.36, 13.0, 20.4]
const PACE := 21.0
const LESSON := 44.0
const RUN := 32.0
const MURAL := 58.0
const LAND := 0.42

var audio: Node                       ## 声音导演
var ways := {}                        ## 角色 → 爱好里的哪种做法（gr_water 浇水……），观察者每帧递来
var playing := 0.0                    ## 琴声多响（0~1）：配乐照它让开

var _chores := Chores.new(self)        ## 做饭养花
var _trades := Trades.new(self)        ## 干活挣钱的
var _leisure := Leisure.new(self)      ## 消遣的
var _was := {}                        ## 角色 → 上一帧：{what, t, …}
var _tune: AudioStreamPlayer
var _tune_id := ""
var _tune_by := ""
var _songs := {}                      ## 歌名 → {id 哪首, p 哪样乐器}：写过的歌，TA 写的也弹
var _shelf := []                      ## 作品单子上回看见时 [几件, 末一件的号]；空的是还没看过
var _asked := {}                      ## 角色 → [哪首, 还等几秒]：刚写成的、有人点的
var _drilled := 0.0                   ## 练了几秒了
var _turn := 0                        ## 弹到第几首了
var _last := {}                       ## 哪一下 → 上一回用的是哪条
var _loops := {}                      ## 角色 → 铅笔、画笔那条循环的播放器


func _ready() -> void:
	_tune = AudioStreamPlayer.new()
	_tune.volume_db = -60.0
	add_child(_tune)


## 这个人手上的事是不是这儿出声
func owns(fig: Object, act := "") -> bool:
	if fig == null or not is_instance_valid(fig):
		return false
	var live := str(fig.get("live"))
	if live in Leisure.DUO and not Leisure.embraced(fig):
		return false
	if live == "dance" and not Leisure.trots(fig, str(ways.get(str(fig.get("role")), ""))):
		return false
	return bool(fig.get("jogging")) or not bool(fig.get("walking")) and (str(fig.get("live")) in OWN or _craft(fig, act) != "")


## 手上是哪样活（HANDS 里的名字），"" 是没有
func _craft(fig: Object, act: String) -> String:
	var live := str(fig.get("live"))
	var lp := live if live != "" else str(fig.get("loop"))
	if act == "" or not HANDS.has(lp):
		return ""
	return lp if HANDS[lp].is_empty() or audio.act_cue(act, "young") in HANDS[lp] else ""


## 每帧一回。figs：角色 → 3D 小人（没有 3D 就是空的）；gain：角色 → 离听的人多近（0~1，自己是 1）
func watch(figs: Dictionary, me: String, where: Dictionary, gain: Dictionary, delta: float, acts := {}) -> void:
	var by := ""
	for r: String in where:
		var fig: Variant = figs.get(r)
		var g := float(gain.get(r, 0.0))
		var act := str(acts.get(r, "")) if acts.get(r) != null else ""
		var ok: bool = fig is Object and owns(fig, act) and g > 0.05
		var what := str(fig.get("live")) if ok else ""
		if ok and not what in OWN and not bool(fig.get("jogging")):
			what = _craft(fig, act)
		var st: Dictionary = _was.get(r, {})
		var live := what != "" and str(fig.get("live")) == what
		if live and SEATED.has(what) and (fig.get("place") as Dictionary).has("seat"):
			what = SEATED[what]
		if st.get("what", "") != what:
			st = {"what": what}
		var scratch := ""
		var lift := 0.0
		if what != "":
			var t := float(fig.get("loop_t"))
			var skill := clampf(float(fig.get("skill")), 0.0, 1.0)
			var trick := _trick(fig, what, t)
			if HANDS.has(what) and not (live and what in OWN):
				t = _clock(fig, what)
				scratch = _hands(what, r == me, g, t, float(st.get("t", t)), str(ways.get(r, "")))
			match what:
				"pore":
					_pore(r, r == me, g, t, skill, trick, st)
				"draw":
					if not trick in HUSH.draw:
						scratch = "work_pencil" if _drawn(t, skill) < 0.27 else "work_brush"
				"recite", "chalk", "tell", "lab", "pen", "mural":
					if live:
						scratch = _study(r, what, r == me, g, fig, t, skill, trick, st, where[r])
				"wok", "dough", "soup", "garden", "prune", "repot":
					scratch = _chores.play(r, what, r == me, g, fig, t, skill, trick, st, where[r])
				"mason", "filing", "till", "books", "ward":
					scratch = _trades.play(what, r == me, g, fig, t, skill, trick, st)
				"board", "lens", "tray", "ink", "water":
					_leisure.play(r, what, r == me, g, fig, t, skill, trick, st, where[r], str(ways.get(r, "")))
				"waltz", "sway", "dance", "pad", "show":
					var at := _leisure.dance(r, what, r == me, g, fig, st, where[r])
					if by == "" or r == me:
						by = r
						_dance_tune(at, r == me, g, delta)
						_tune_by = r
					if what == "show" and (r == me or not Leisure.paired(fig, what)):      # 两个人一块儿谢幕，底下只有一拨人
						lift = _leisure.crowd(fig, r == me, g, skill, st)
						scratch = "work_stage_clap" if lift > -59.0 else ""
				"laps":
					_laps(r, r == me, g, fig, t, trick, st, where[r])
				"dribble":
					_dribble(r == me, g, fig, t, skill, trick, st)
				"juggle":
					_juggle(r == me, g, fig, t, st)
				"rally":
					_rally(r == me, g, fig, t, skill, trick, st)
				"birdie":
					_birdie(r == me, g, fig, t, st)
				"swim":
					scratch = _swim(r, r == me, g, fig, delta, st, _was.has(r))
				"strum", "keys", "sing", "lead", "huqin":
					if trick != str(st.get("trick", "")):
						if trick == "train":
							_hit("work_train", r == me, g, -8.0)
						elif trick == "bow" and act == "perform":      # 台上唱完鞠躬，底下拍手
							_hit("act_claps", r == me, g, -8.0)
					st.trick = trick
					if by == "" or r == me:
						by = r
						_pick_tune(what, _voice(r, fig) if what == "sing" else str(PLAYS[what]), skill, trick, r == me, g, delta, _next_song(r, what, act == "perform", _voice(r, fig)))
						_tune_by = r
				"score":
					var fresh := _next_song(r, what, false, "") if by == "" or r == me else ""
					if fresh != "":                                                 # 写成了：放下笔，从头弹一遍
						by = r
						_pick_tune(what, "", skill, "", r == me, g, delta, fresh)
						_tune_by = r
					elif trick == "hum" and (by == "" or r == me):
						by = r
						_pick_tune(what, _voice(r, fig), minf(skill, 0.6), "", r == me, g * 0.6, delta)
					elif not trick in HUSH.score:
						scratch = "work_pencil"
			st.t = t
		if _asked.has(r):
			_asked[r][1] -= delta
			if _asked[r][1] <= 0.0:
				_asked.erase(r)
		_was[r] = st
		_scratch(r, scratch, r == me, g, delta, lift)
	if by == "":
		_fade_tune(-60.0, delta)
	playing = clampf((_tune.volume_db + 40.0) / 34.0, 0.0, 1.0) if _tune.playing else 0.0


## 页面走了、断线了：都停
func stop() -> void:
	_was.clear()
	_asked.clear()
	_tune.stop()
	_tune_id = ""
	playing = 0.0
	for r in _loops:
		(_loops[r] as AudioStreamPlayer).stop()


# ---------------------------------------------------------------- 一样一样 ----

func _trick(fig: Object, what: String, t: float) -> String:
	if what == "juggle":
		return ""
	var plan: Dictionary = fig.call("_everyday").pursuit.get("_plan")
	for q: Array in plan.get(what, []):
		if t >= float(q[0]) and t < float(q[0]) + float(q[1]):
			return str(q[2])
	return ""


## 一页看多久、什么时候翻，和 pursuit3d.gd 的 _pore 是同一个数
static func page_at(t: float, skill: float) -> float:
	var long := lerpf(8.6, 5.6, skill)
	return fmod(t, long) + 0.7 * sin(floorf(t / long) * 2.4) - (long - 1.35)


func _pore(r: String, mine: bool, g: float, t: float, skill: float, trick: String, st: Dictionary) -> void:
	var now := page_at(t, skill)
	if float(st.get("page", 1.0)) < 0.0 and now >= 0.0 and not trick in ["stretch", "doze", "hug", "sip"]:
		_hit("work_page_" + ["a", "b"][randi() % 2], mine, g, -13.0)
	st.page = now


## 这张画画到几成（_draw 的 prog）
static func _drawn(t: float, skill: float) -> float:
	var long := 150.0 * lerpf(1.25, 0.8, skill)
	return clampf((fmod(t, long) - 1.5) / (long - 12.0), 0.0, 1.0)


func _laps(r: String, mine: bool, g: float, fig: Object, t: float, trick: String, st: Dictionary, pos: Vector2) -> void:
	var rest := float(fig.call("_everyday").pursuit.get("_breath"))
	if rest >= 0.0 and float(st.get("rest", -1.0)) < 0.0 or trick == "pant" and st.get("trick", "") != "pant":
		_hit("work_pant", mine, g, -12.0, 1.12 if r == "mei" else 1.0)
	st.rest = rest
	st.trick = trick
	if not bool(fig.get("jogging")) and trick == "":        # 原地颠着：脚步照它的相位；真跑出去的由观察者数脚
		var half := int(t * (1.6 if str(fig.get("stage")) == "childhood" else 1.35) * 2.0)
		if st.has("half") and half != int(st.half):
			audio.footfall(r, pos, mine, g * 0.7, true)
		st.half = half


func _dribble(mine: bool, g: float, fig: Object, t: float, skill: float, trick: String, st: Dictionary) -> void:
	var long := lerpf(0.78, 0.62, skill) * (1.25 if str(fig.get("stage")) == "old" else 1.0)
	var k := int(floorf(t / long + 0.5))                    # 半拍上落地
	if st.has("k") and k != int(st.k) and not trick in ["spin", "wipe", "slip", "shoot"]:
		_hit("work_ball_" + ["a", "b", "c"][randi() % 3], mine, g, -9.0 - (3.0 if trick == "low" else 0.0))
	st.k = k
	var u := _since(fig, "dribble", t)
	var was := float(st.get("u", u))
	if trick == "shoot" and u > was and u - was < 0.5:      # 连投两个：手指头把球拨上去，球落回两只手里
		for from: float in [SHOOT_FROM, SHOOT_FROM + SHOOT]:
			if was < from + LET and u >= from + LET:
				_hit("work_whoosh", mine, g, -25.0, 1.3)
			elif was < from + CAUGHT and u >= from + CAUGHT:
				_hit("work_slap", mine, g, -19.0, 0.8)
	st.u = u


func _juggle(mine: bool, g: float, fig: Object, t: float, st: Dictionary) -> void:
	var was := float(st.get("t", t))
	for h: Dictionary in fig.call("_everyday").pursuit.get("_hits"):
		var at := float(h.t)
		if at <= was or at > t:
			continue
		match str(h.by):
			"ground":
				_hit("work_ball_" + ["a", "b", "c"][randi() % 3], mine, g, -12.0 - 3.0 * float(h.get("bounce", 0)), 1.1)
			"trap":
				_hit("work_kick_a", mine, g, -16.0, 0.9)
			"head":
				_hit("work_kick_b", mine, g, -10.0, 1.2)
			_:
				_hit("work_kick_" + ["a", "b", "c"][randi() % 3], mine, g, -9.0 if h.by == "foot" else -12.0)


## 球走到哪儿和 pursuit3d.gd 的 _rally 是同一个数：0 碰拍，自己练是 0.26 碰墙、0.62 落台；两个人对打，一去一回各落一次台
func _rally(mine: bool, g: float, fig: Object, t: float, skill: float, trick: String, st: Dictionary) -> void:
	var old := 1.15 if str(fig.get("stage")) == "old" else 1.0
	var mate: Variant = fig.get("vs")
	var pair := mate is Object and is_instance_valid(mate) and str(mate.get("live")) == "rally"
	var long := lerpf(1.18, 0.86, skill) * (1.2 if old > 1.0 else 1.0)
	if pair:
		long = lerpf(1.55, 1.15, (skill + float(mate.get("skill"))) * 0.5) * old
		t = float(fig.get("vs_t")) + (0.0 if float(fig.get("dir")) > 0.0 else long * 0.5)
	var now := t / long
	var was := float(st.get("beat", now))
	st.beat = now
	if now <= was or now - was > 0.5 or trick in ["serve", "bounce", "wipe", "miss"]:
		return
	for h: Array in ([[0.0, "work_paddle_", -10.0], [0.30, "work_table_", -12.0]] if pair else [[0.0, "work_paddle_", -10.0], [0.26, "work_table_", -13.0], [0.62, "work_table_", -11.0]]):
		if floorf(now - float(h[0])) > floorf(was - float(h[0])):
			_hit(str(h[1]) + ["a", "b"][randi() % 2], mine, g, float(h[2]))


## 两个人看的是同一张单子（左边那位的），by 是谁打的：0 左边那位或者一个人的时候自己
func _birdie(mine: bool, g: float, fig: Object, t: float, st: Dictionary) -> void:
	var mate: Variant = fig.get("vs")
	var pair := mate is Object and is_instance_valid(mate) and str(mate.get("live")) == "birdie"
	var lead := not pair or float(fig.get("dir")) > 0.0
	if pair:
		t = float(fig.get("vs_t"))
	t -= LATE
	var was := float(st.get("beat", t))
	st.beat = t
	if t <= was or t - was > 0.5:
		return
	var book: Object = (fig if lead else mate).call("_everyday").pursuit.birdie
	for q: Dictionary in book.get("_shots"):
		if int(q.by) != (0 if lead else 1) or q.how == "pick":
			continue
		var at := float(q.t)
		var kind := str(q.get("kind", ""))
		if q.get("miss", false):
			if was < at + 0.12 and t >= at + 0.12:
				_hit("work_shuttle", mine, g, -12.0)
			continue
		if q.how == "over" and was < at - 0.10 and t >= at - 0.10:
			_hit("work_whoosh", mine, g, -12.0 if kind == "smash" else -18.0, 1.0 if kind == "smash" else 0.85)
		if was < at and t >= at and SHOTS.has(kind):
			_hit(str(SHOTS[kind][0]) + ["a", "b", "c"][randi() % 3], mine, g, float(SHOTS[kind][1]))


## 念书那几样：背书踱步、黑板讲题、给人讲书、滴定、伏案写、站着画大画。演花样的时候手停着，所以照 study3d.gd 记的「真干了几秒」走。
## 回来的是该铺着哪条循环
func _study(r: String, what: String, mine: bool, g: float, fig: Object, t: float, skill: float, trick: String, st: Dictionary, pos: Vector2) -> String:
	var study: Object = fig.call("_everyday").pursuit.get("study")
	var done: Array = (study.get("_done") as Dictionary).get(what, [t, t])
	var w := float(done[1])
	var was := float(st.get("w", w))
	st.w = w
	var u := _since(fig, what, t)
	var u0 := float(st.get("u", u)) if trick != "" and trick == str(st.get("trick", "")) else 0.0
	st.u = u
	st.trick = trick
	var now := func(at: float) -> bool: return u0 < at and u >= at      # 这出花样演到第几秒
	var step := func(at: float, long: float) -> void:
		if _at(w, was, long, at + LAND):
			audio.footfall(r, pos, mine, g * 0.6, false, true)
	match what:
		"recite":
			var slow := 0.82 if str(fig.get("stage")) == "old" else 1.0
			var off := 0.0 if float(fig.get("dir")) > 0.0 else PACE * 0.5
			for at: float in TREAD:
				if _at(w * slow + off, was * slow + off, PACE, at + LAND * slow):
					audio.footfall(r, pos, mine, g * 0.6, false, true)
		"chalk":
			var T := LESSON * lerpf(1.15, 0.85, skill)
			for part: float in [0.24, 0.47, 0.76, 0.90]:
				for k in 3:
					step.call(part * T + 0.36 * k, T)
			var rub := clampf((fmod(w, T) - 0.90 * T - 1.2) / (0.10 * T - 1.6), 0.0, 1.0)
			if rub > 0.0:                                   # 擦掉：板擦来回抡五下
				var k := int(rub * 5.0)
				if k < 5 and k != int(st.get("rub", -1)):
					_hit(_one("work_wiper_", "ab"), mine, g, -12.0)
				st.rub = k
			else:
				st.rub = -1
				if trick == "" and float(study.get("last_talk")) < 0.05 and float(study.get("last_ink")) < 0.86 and float(study.get("last_rows")) < 5.0 and fmod(w, T) > 0.7 \
						and _at(w, was, 0.29, 0.1) and randf() < 0.85:
					_hit(_one("work_chalk_", "abcd"), mine, g, -16.0)
			match trick:
				"knock":
					if now.call(1.01) or now.call(1.36):
						_hit("work_knock", mine, g, -11.0)
				"dust":                                     # 拍拍手上的灰，呛着了
					if u < 1.9 and _at(u, u0, PI / 8.5, 0.0) and u > 0.5:
						_hit("work_clap", mine, g, -21.0, 1.25)
					elif now.call(2.45):
						_hit("work_cough", mine, g, -13.0, _throat(r, fig))
		"tell":
			if trick == "bang" and now.call(1.0):
				_hit("work_clap", mine, g, -7.0)
		"lab":
			var q := fmod(w, RUN * lerpf(1.10, 0.90, skill)) / (RUN * lerpf(1.10, 0.90, skill))
			var drop := fmod(w * lerpf(3.0, 1.2, smoothstep(0.2, 0.42, q)), 1.0)
			if trick == "" and q > 0.04 and q < 0.43 and drop < float(st.get("drop", 0.0)) - 0.5:
				_hit(_one("work_drip_", "abc"), mine, g, -19.0)
			st.drop = drop
			if q >= 0.59 and float(st.get("q", 1.0)) < 0.59:        # 看完颜色，瓶子搁回台上
				_hit("work_glass", mine, g, -17.0)
			st.q = q
			return "work_pencil" if trick == "" and q > 0.77 and q < 0.93 else ""
		"pen":
			match trick:
				"":
					if str(fig.get("live")) == "chalk":     # 坐着讲给 TA 听：说一阵，低头写两笔
						return "" if fmod(t, 9.0) > 2.4 and fmod(t, 9.0) < 8.0 else "work_pencil"
					var think := fmod(t + 2.0, 11.0)
					return "work_pencil" if fmod(t, 3.2) < 2.75 and (think < 8.2 or think > 10.8) else ""
				"flow":
					return "work_pencil"
				"strike":
					return "work_pencil" if u > 0.5 and u < 1.9 else ""
				"refer":
					if now.call(0.5):
						_hit(_one("work_page_", "ab"), mine, g, -14.0)
		"mural":
			var T := MURAL * lerpf(1.15, 0.88, skill)
			var part := T * 0.27
			for at: float in [0.72, 1.08, part, part + 0.40, part * 2.0, part * 2.0 + 0.40, part * 3.0, part * 3.0 + 0.40, part * 3.0 + 0.80, T - 0.55, T - 0.12]:
				step.call(at, T)
			var beat := 1.7 * lerpf(1.2, 0.9, skill)
			var q := fmod(w, T)
			if trick == "" and q < part * 3.0:              # 五笔里有一笔是回去蘸颜色
				if int(q / beat) % 5 == 4:
					if _at(q, q - (w - was), beat, beat * 0.30):
						_hit(_one("work_ink_", "ab"), mine, g, -17.0)
				elif _at(q, q - (w - was), beat, beat * 0.16) or _at(q, q - (w - was), beat, beat * 0.52):
					_hit(_one("work_bristle_", "ab"), mine, g, -13.0)
	return ""


## 眼前这出花样演了几秒，没在演是 0
func _since(fig: Object, what: String, t: float) -> float:
	for q: Array in (fig.call("_everyday").pursuit.get("_plan") as Dictionary).get(what, []):
		if t >= float(q[0]) and t < float(q[0]) + float(q[1]):
			return t - float(q[0])
	return 0.0


## 咳一声的嗓子：梅高一点，小时候再高一点
static func _throat(r: String, fig: Object) -> float:
	return (1.25 if r == "mei" else 1.0) * (1.2 if str(fig.get("stage")) == "childhood" else 1.0)


## 这套动作自己的钟走到第几秒：下棋两个人错开半盘（motion3d.gd 的 _pose_chess），别的照 _beat_t
func _clock(fig: Object, what: String) -> float:
	if what == "chess":
		return float(fig.get("_t")) + (4.0 if str(fig.get("role")) == "mei" else 0.0)
	return float(fig.get("loop_t")) if what == "dig" else float(fig.call("_beat_t"))


## 每 long 秒一回，这一帧是不是刚走过第 at 秒
static func _at(t: float, was: float, long: float, at: float) -> bool:
	return t > was and t - was < 0.5 and floorf((t - at) / long) > floorf((was - at) / long)


## 手上的活。几秒一圈、第几秒手到，和 motion3d.gd 里同名那一段是同一个数。回来的是该铺着哪条循环
func _hands(what: String, mine: bool, g: float, t: float, was: float, way: String) -> String:
	match what:
		"cook":
			if _at(t, was, 5.0, 4.05):                      # 颠一下锅，油跟着炸开
				_hit("work_toss", mine, g, -12.0)
			elif _at(t, was, TAU / 4.6, 0.3) and fmod(t, 5.0) < 3.9 and randf() < 0.75:
				_hit(_one("work_scrape_", "abc"), mine, g, -19.0)
			return "work_sizzle"
		"fix":
			if _at(t, was, 1.5, 0.12):
				_hit(_one("work_wrench_", "abc"), mine, g, -15.0)
			elif _at(t, was, 1.5, 1.38) and randf() < 0.4:
				_hit("work_clink", mine, g, -22.0)
		"wash":
			if _at(t, was, PI / 5.2, 0.0):
				_hit(_one("work_rub_", "abc"), mine, g, -16.0)
		"write":                                            # 一行写到头挪回来，想不出来的时候停笔
			var think := fmod(t + 2.0, 11.0)
			return "work_pencil" if fmod(t, 3.2) < 2.75 and (think < 8.2 or think > 10.8) else ""
		"type":                                             # 低头找键的时候手慢下来
			return "work_type" if sin(t * 0.8) > -0.6 else ""
		"chalk":
			if fmod(t, 7.0) < 5.3 and _at(t, was, TAU / 8.0, 0.2):
				_hit(_one("work_chalk_", "abcd"), mine, g, -15.0)
		"brush":
			if _at(t, was, 2.6, 0.3):
				_hit(_one("work_ink_", "ab"), mine, g, -17.0)
		"chess":
			if _at(t, was, 8.0, 2.42):
				_hit(_one("work_stone_", "abc"), mine, g, -11.0)
		"carry":
			if _at(t, was, 4.2, 3.55):
				_hit(_one("work_box_", "ab"), mine, g, -17.0)
		"fish":
			if _at(t, was, 8.0, 6.25):
				_hit("work_reel", mine, g, -19.0)
			elif _at(t, was, 8.0, 6.75) and randf() < 0.6:
				_hit("work_dunk", mine, g, -20.0, 1.2)
		"camera":
			if _at(t, was, 6.0, 2.53):
				_hit(_one("work_shutter_", "ab"), mine, g, -12.0)
			elif _at(t, was, 6.0, 4.3) and randf() < 0.6:   # 放下来，过一格胶卷
				_hit("work_wind", mine, g, -19.0)
		"dig":
			if fmod(t, 5.6) < 4.0 and _at(t, was, 5.6, floorf(fmod(t, 5.6) / 1.33) * 1.33 + 0.32):
				_hit(_one("work_soil_", "abc"), mine, g, -15.0)
		"busy":                                             # 伺候花草：浇一遍，剪两下，松松土
			var step := int(floorf(t / 2.4)) % 5
			if _at(t, was, 2.4, 0.2):
				var tool := "snip" if way == "gr_prune" else "pour" if way == "gr_water" or step < 2 else "snip" if step < 4 else "soil"
				_hit(_one("work_%s_" % tool, "abc" if tool == "soil" else "ab"), mine, g, -13.0 if tool == "snip" else -17.0)
			elif way == "gr_prune" and _at(t, was, 2.4, 1.1):
				_hit(_one("work_snip_", "ab"), mine, g, -14.0)
	return ""


## 同一下有几条录音，随便挑一条，别连着两回一样
func _one(stem: String, takes: String) -> String:
	var k := randi() % takes.length()
	if takes[k] == _last.get(stem, ""):
		k = (k + 1) % takes.length()
	_last[stem] = takes[k]
	return stem + takes[k]


## 水里的声音跟着溅起来的水走（swim3d.gd 的 splashes，pool3d.gd 每帧收走一回，所以一朵水花只听见一回）。回来的是该铺着哪条循环
func _swim(r: String, mine: bool, g: float, fig: Object, delta: float, st: Dictionary, seen: bool) -> String:
	var pool: Object = fig.call("_everyday").pool()
	var spot: Dictionary = pool.get("spot")
	if spot.get("st", "") != "in":                          # 岸上比划、正蹦着：没有水声
		return ""
	var wet := float(pool.get("wet"))
	if not st.get("in", false):
		st["in"] = true
		if seen and wet < 0.6:
			_hit("work_dive", mine, g, -4.0)
	st.gap = float(st.get("gap", 0.0)) - delta
	var go := float(pool.get("go"))
	var rest := float(pool.get("rest"))
	var trick := str(pool.get("trick")) if rest > 0.0 else ""
	for one: Array in pool.get("splashes"):
		var big := float(one[1])
		if big >= 0.8:
			_hit("work_fling_" + ["a", "b"][randi() % 2], mine, g, -7.0)
		elif big >= 0.4:
			if st.gap <= 0.0:
				_hit("work_dunk", mine, g, -9.0)
				st.gap = 0.5
		elif big >= 0.3:
			_hit("work_stroke_" + ["a", "b", "c"][randi() % 3], mine, g, -12.0, 1.0 if big < 0.32 else 1.15)
		elif big >= 0.1 and st.gap <= 0.0:                  # 打水、甩头发：碎，挑着响
			_hit("work_stroke_" + ["a", "b"][randi() % 2], mine, g, -21.0, 1.35)
			st.gap = 0.14
	# 蛙泳没有水花：蹬那一下水从身边涌过去。水里走：一脚一脚蹚
	var kind := str(pool.call("stroke"))
	var push := float(pool.get("pushed"))
	var pull := kind == "frog" and push > 0.30 and float(st.get("push", 1.0)) <= 0.30
	var foot := int(float(pool.get("clock")) * 3.3 / PI)
	if kind == "wade":
		pull = st.has("foot") and foot != int(st.foot)
	if pull and go > 0.5:
		_hit("work_pull_" + ["a", "b"][randi() % 2], mine, g, -12.0, 0.9)
	st.push = push
	st.foot = foot
	if rest > 0.0 and float(st.get("rest", rest)) <= 0.0:   # 游回来了：喘一口
		_hit("work_pant", mine, g, -15.0, 1.12 if r == "mei" else 1.0)
	st.rest = rest
	var u := float(pool.get("long")) - rest
	if trick == "gulp" and u >= 0.4 and float(st.get("u", 9.0)) < 0.4:
		_hit("work_cough", mine, g, -10.0, _throat(r, fig))
	st.u = u
	return "work_tread" if wet > 0.8 and go < 0.6 else ""


func _hit(cue: String, mine: bool, g: float, db: float, pitch := 1.0) -> void:
	audio.cue(cue, db + 6.0 + (0.0 if mine else THEIRS_DB) + linear_to_db(g) + randf_range(-1.5, 1.0), pitch * randf_range(0.96, 1.04), "Steps" if mine else "Theirs")


# ---------------------------------------------------------------- 琴 ----

## 手上几分功夫放哪一段。换段隔着一点余地，免得刚好卡在线上来回跳
static func level_of(skill: float, now := "") -> String:
	for q: Array in LEVELS:
		if skill >= float(q[1]) - (0.03 if q[0] == now else 0.0):
			return q[0]
	return "raw"


## 谁的嗓子：小时候都是细的，长大了青是男声
static func _voice(r: String, fig: Object) -> String:
	return "sing_m" if r == "qing" and str(fig.get("stage")) != "childhood" else "sing_f"


## 观察者每帧递来这辈子的作品单子（LifeState.works）。多出来一首歌，就是刚写成的
func written(works: Array) -> void:
	var now := [works.size(), int(works[-1].get("id", 0)) if not works.is_empty() and works[-1] is Dictionary else 0]
	if now == _shelf:
		return
	var known := int(_shelf[1]) if not _shelf.is_empty() else 1 << 30
	_shelf = now
	_songs.clear()
	for w: Variant in works:
		if not w is Dictionary or str(w.get("tag", "")) != "song":
			continue
		_songs[str(w.get("title", ""))] = {"id": tune_of(w), "p": str(w.get("p", ""))}
		if int(w.get("id", 0)) > known:
			_asked[str(w.get("by", ""))] = [tune_of(w), ASK_LIVES + FANFARE]


## 这一件是哪首曲子
static func tune_of(w: Dictionary) -> String:
	var id := str(w.get("m", ""))
	if not id.begins_with("v_") or not LEND.has(str(w.get("p", ""))):
		return id
	var lend: Array = LEND[str(w.p)]
	return str(lend[str(w.get("title", "")).hash() % lend.size()])


## 头上冒出一首歌的名字：手上就换成那一首
func named(r: String, say: String) -> void:
	var title := say.get_slice("《", 1).get_slice("》", 0) if say.contains("《") else ""
	if _songs.has(title):
		_asked[r] = [str(_songs[title].id), ASK_LIVES]


## 接下来弹哪一首自己写的；"" 是接着练琴。正弹着的那首弹完为止，除非又点了别的
func _next_song(r: String, what: String, stage: bool, voice: String) -> String:
	var on := _tune_id if _tune_id.begins_with("made_") and _tune.playing and _tune_by == r else ""
	if not _asked.has(r) and on == "" and what != "score" and (stage or _drilled >= DRILL):
		var mine: Array = []
		for title: String in _songs:
			if _songs[title].p == str(PLAYS[what]) and _file_of(_songs[title].id, voice) != "":
				mine.append(_songs[title].id)
		if not mine.is_empty():
			_turn += 1
			_asked[r] = [mine[_turn % mine.size()], ASK_LIVES]
	if _asked.has(r) and float(_asked[r][1]) <= ASK_LIVES:
		var want := _file_of(str(_asked[r][0]), voice)
		if want != "" and want != on:
			return want
		_asked.erase(r)
	return on


## 那首歌的录音。唱的分男声女声
func _file_of(id: String, voice: String) -> String:
	for f: String in ["made_" + id, "made_%s_%s" % [id, "m" if voice == "sing_m" else "f"]]:
		if ResourceLoader.exists(SFX_DIR + f + ".ogg"):
			return f
	return ""


func _pick_tune(what: String, kind: String, skill: float, trick: String, mine: bool, g: float, delta: float, song := "") -> void:
	var id := song if song != "" else "play_%s_%s" % [kind, level_of(skill, _tune_id.get_slice("_", _tune_id.get_slice_count("_") - 1) if _tune_id.begins_with("play_" + kind) else "")]
	if id != _tune_id:
		if _tune.playing and _tune.volume_db > -45.0:       # 先把上一段收下去
			_fade_tune(-60.0, delta)
			return
		var s := _loop_stream(id) if song == "" else audio._load(id) as AudioStream
		if s == null:
			return
		_tune_id = id
		_tune.pitch_scale = 1.0
		_drilled = 0.0
		_tune.stream = s
		_tune.volume_db = -45.0 if song == "" else PLAY_DB - 12.0
		_tune.play()
	elif not _tune.playing:
		_tune.play()
	_drilled += delta
	_tune.bus = "Steps" if mine else "Theirs"
	_fade_tune(PLAY_DB + (0.0 if mine else THEIRS_DB) + linear_to_db(g) - (20.0 if trick in HUSH[what] else 0.0), delta)


## 搂着跳的那支：at 是 [哪条, 该放到第几秒, 放多快]（leisure_sound.gd），空的是还没起步。半道上撞见的从半道放起；末了一个长音自己散掉
func _dance_tune(at: Array, mine: bool, g: float, delta: float) -> void:
	var dancing: bool = _tune_id.get_slice("_", 0) in ["waltz", "sway", "radio", "pad", "stage"]
	var scape: Variant = audio.get("scape")
	if scape != null and float(scape.get("music_near")) > 0.4:           # 广场上喇叭正放着：跳人家那支，不抢
		_fade_tune(-60.0, delta)
		return
	if at.is_empty():
		if not dancing:
			_fade_tune(-60.0, delta)
		return
	if not dancing and _tune.playing and _tune.volume_db > -45.0:       # 先把琴声收下去
		_fade_tune(-60.0, delta)
		return
	if at[0] != _tune_id or not _tune.playing:
		var s := audio._load(at[0]) as AudioStream
		if s == null or float(at[1]) > s.get_length() - 1.0:
			return
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = at[0] in [Leisure.FOX, Leisure.JIVE] or Leisure.PAD.has(at[0])
		_tune_id = at[0]
		_tune.stream = s
		_tune.volume_db = -20.0 if float(at[1]) > 0.5 else Leisure.TUNE_DB
		_tune.play(at[1])
	elif _far(_tune.get_playback_position(), at[1], _tune.stream.get_length()):      # 卡了一下、切出去又回来：跟回步子上
		_tune.seek(at[1])
	_tune.pitch_scale = at[2]
	_tune.bus = "Steps" if mine else "Theirs"
	_fade_tune(Leisure.TUNE_DB + (0.0 if mine else THEIRS_DB) + linear_to_db(g), delta)


static func _far(a: float, b: float, long: float) -> bool:
	var d := absf(a - b)
	return minf(d, long - d) > 0.35


func _fade_tune(to: float, delta: float) -> void:
	if not _tune.playing:
		return
	_tune.volume_db = move_toward(_tune.volume_db, to, delta * 60.0)
	if _tune.volume_db <= -59.0:
		_tune.stop()
		_tune_id = ""


func _loop_stream(id: String) -> AudioStream:
	var s: AudioStream = audio._load(id)
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	return s


func _scratch(r: String, id: String, mine: bool, g: float, delta: float, lift := 0.0) -> void:
	var p: AudioStreamPlayer = _loops.get(r)
	if p == null:
		if id == "":
			return
		p = AudioStreamPlayer.new()
		p.volume_db = -60.0
		add_child(p)
		_loops[r] = p
	if id != "" and (not p.playing or p.get_meta("id", "") != id):
		var s := _loop_stream(id)
		if s == null:
			return
		p.stream = s
		p.set_meta("id", id)
		p.bus = "Steps" if mine else "Theirs"
		p.play(randf() * s.get_length())
	var to := -60.0 if id == "" else float(LOOP_DB[id]) + lift + (0.0 if mine else THEIRS_DB) + linear_to_db(g)
	if p.volume_db < -45.0 and to > p.volume_db and EBB.has(p.get_meta("id", "")):
		p.volume_db = -45.0      # 四十五分贝以下反正听不见，不在那儿耗时间
	p.volume_db = move_toward(p.volume_db, to, delta * float(EBB.get(p.get_meta("id", ""), 120.0 if to < p.volume_db else 160.0)))
	if p.playing and p.volume_db <= -59.0:
		p.stop()
