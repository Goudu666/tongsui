extends Node
## 一直做一件事的声音（docs/PURSUITS.md；动作在 world3d/pursuit3d.gd）：看着 3D 小人的手脚出声，不是自己放自己的。
##   看书   翻页那一下纸响                      画画   起稿是铅笔，上色是画笔，抬手蘸颜料就停
##   弹吉他、弹琴   真弹：手生磕磕绊绊，会了，手熟了，三段都是游戏的主题；弹错、调弦的时候轻下去
##   拉二胡、唱歌、带合唱   一样是真拉真唱，分三段；写歌是铅笔响，哼一遍的时候真哼
##   乒乓球   碰拍、碰墙、落台，照 pursuit3d.gd 的球走
##   跑步   原地颠着的脚步，歇下来喘两口        颠球、拍球   球碰着脚、碰着地的那一下
## 观察者（main_observer.gd）每帧喂 watch()。素材：sfx/work_*.ogg（真录音）、sfx/play_*.ogg（tools/audio/songs/practice.py，唱的是真人的嗓子）。
## 两个人都在弹的时候只放一个人的（自己的先），两段同一支曲子速度不同，叠着听是乱的。

const SFX_DIR := "res://audio/sfx/"
## 这几样自己出声，观察者就不再放行动音了（借来的动作带着借来的声音：练吉他会响二胡）
const OWN := ["pore", "strum", "keys", "draw", "laps", "juggle", "dribble", "rally", "sing", "lead", "score", "huqin"]
const PLAYS := {"strum": "guitar", "keys": "piano", "huqin": "huqin", "sing": "sing", "lead": "choir", "score": "sing"}
## 几分功夫算「会了」、算「手熟」
const LEVELS := [["good", 0.65], ["mid", 0.3], ["raw", 0.0]]
const PLAY_DB := -3.0
const LOOP_DB := {"work_pencil": -12.0, "work_brush": -12.0}
const HUSH := {"strum": ["flub", "tune"], "keys": ["flub", "page"], "draw": ["measure", "lean", "dip", "smudge"],
	"sing": ["crack", "learn", "bow"], "lead": ["cutoff"], "huqin": ["flub", "train"], "score": ["hum", "strike", "count", "aha"]}   ## 演到这几出，手不在弦上、纸上
const THEIRS_DB := -6.0

var audio: Node                       ## 声音导演
var playing := 0.0                    ## 琴声多响（0~1）：配乐照它让开

var _was := {}                        ## 角色 → 上一帧：{what, t, …}
var _tune: AudioStreamPlayer
var _tune_id := ""
var _tune_by := ""
var _loops := {}                      ## 角色 → 铅笔、画笔那条循环的播放器


func _ready() -> void:
	_tune = AudioStreamPlayer.new()
	_tune.volume_db = -60.0
	add_child(_tune)


## 这个人手上的事是不是这儿出声
func owns(fig: Object) -> bool:
	return fig != null and is_instance_valid(fig) and str(fig.get("live")) in OWN and not bool(fig.get("walking")) or fig != null and is_instance_valid(fig) and bool(fig.get("jogging"))


## 每帧一回。figs：角色 → 3D 小人（没有 3D 就是空的）；gain：角色 → 离听的人多近（0~1，自己是 1）
func watch(figs: Dictionary, me: String, where: Dictionary, gain: Dictionary, delta: float, acts := {}) -> void:
	var by := ""
	for r: String in where:
		var fig: Variant = figs.get(r)
		var g := float(gain.get(r, 0.0))
		var ok: bool = fig is Object and owns(fig) and g > 0.05
		var what := str(fig.get("live")) if ok else ""
		var st: Dictionary = _was.get(r, {})
		if st.get("what", "") != what:
			st = {"what": what}
		var scratch := ""
		if what != "":
			var t := float(fig.get("loop_t"))
			var skill := clampf(float(fig.get("skill")), 0.0, 1.0)
			var trick := _trick(fig, what, t)
			match what:
				"pore":
					_pore(r, r == me, g, t, skill, trick, st)
				"draw":
					if not trick in HUSH.draw:
						scratch = "work_pencil" if _drawn(t, skill) < 0.27 else "work_brush"
				"laps":
					_laps(r, r == me, g, fig, t, trick, st, where[r])
				"dribble":
					_dribble(r == me, g, fig, t, skill, trick, st)
				"juggle":
					_juggle(r == me, g, fig, t, st)
				"rally":
					_rally(r == me, g, fig, t, skill, trick, st)
				"strum", "keys", "sing", "lead", "huqin":
					if trick != str(st.get("trick", "")):
						if trick == "train":
							_hit("work_train", r == me, g, -8.0)
						elif trick == "bow" and str(acts.get(r, "")) == "perform":      # 台上唱完鞠躬，底下拍手
							_hit("act_claps", r == me, g, -8.0)
					st.trick = trick
					if by == "" or r == me:
						by = r
						_pick_tune(what, _voice(r, fig) if what == "sing" else str(PLAYS[what]), skill, trick, r == me, g, delta)
				"score":
					if trick == "hum" and (by == "" or r == me):
						by = r
						_pick_tune(what, _voice(r, fig), minf(skill, 0.6), "", r == me, g * 0.6, delta)
					elif not trick in HUSH.score:
						scratch = "work_pencil"
			st.t = t
		_was[r] = st
		_scratch(r, scratch, r == me, g, delta)
	if by == "":
		_fade_tune(-60.0, delta)
	playing = clampf((_tune.volume_db + 40.0) / 34.0, 0.0, 1.0) if _tune.playing else 0.0


## 页面走了、断线了：都停
func stop() -> void:
	_was.clear()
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
	if st.has("k") and k != int(st.k) and not trick in ["spin", "wipe", "slip"]:
		_hit("work_ball_" + ["a", "b", "c"][randi() % 3], mine, g, -9.0 - (3.0 if trick == "low" else 0.0))
	st.k = k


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


func _pick_tune(what: String, kind: String, skill: float, trick: String, mine: bool, g: float, delta: float) -> void:
	var id := "play_%s_%s" % [kind, level_of(skill, _tune_id.get_slice("_", _tune_id.get_slice_count("_") - 1) if _tune_id.begins_with("play_" + kind) else "")]
	if id != _tune_id:
		if _tune.playing and _tune.volume_db > -45.0:       # 先把上一段收下去
			_fade_tune(-60.0, delta)
			return
		var s := _loop_stream(id)
		if s == null:
			return
		_tune_id = id
		_tune.stream = s
		_tune.volume_db = -45.0
		_tune.play()
	elif not _tune.playing:
		_tune.play()
	_tune.bus = "Steps" if mine else "Theirs"
	_fade_tune(PLAY_DB + (0.0 if mine else THEIRS_DB) + linear_to_db(g) - (20.0 if trick in HUSH[what] else 0.0), delta)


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


func _scratch(r: String, id: String, mine: bool, g: float, delta: float) -> void:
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
	var to := -60.0 if id == "" else float(LOOP_DB[id]) + (0.0 if mine else THEIRS_DB) + linear_to_db(g)
	p.volume_db = move_toward(p.volume_db, to, delta * (120.0 if to < p.volume_db else 160.0))
	if p.playing and p.volume_db <= -59.0:
		p.stop()
