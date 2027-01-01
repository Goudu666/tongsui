extends Node
## 观察者：看着主场景（scripts/main.gd）和联机信号，把「发生了什么」翻译成声音导演的接口。
##
## 所有对主场景内部结构的依赖都关在这一个文件里，而且全部是「看」，不改任何东西：
##   - 读 main 的属性（READS），main.world 的人和天气（WORLD_READS、WEATHER_READS）
##   - 监听 net 的信号（SIGNALS）
##   - 场景树里新出现的按钮和输入框，自动接上按键音
## 主场景以后要是拆了，这个文件跟着改（或者删掉，由新代码直接调导演的接口）。
## 读属性一律用 get() 加默认值：对不上就不出声，不报错。
## 「不报错」的代价是改名之后声音会悄悄哑掉，所以依赖都列在下面几张表里，
## tests/unit_audio.gd 会对着源码查：表里的名字不在了，CI 就红。

const LifeTime := preload("res://scripts/ui/life_time.gd")
const Era := preload("res://scripts/ui/era.gd")
const Outcome := preload("res://scripts/ui/outcome.gd")

## 从主场景（scripts/main.gd）读的属性
const READS := ["world", "net", "life", "last_world", "my_role", "content", "events_by_id", "ui", "screen",
	"modal", "modal_body", "toast", "offline_preview", "_preview_minute", "_page_id", "scroll_replay"]
## 从 main.scroll_replay（scripts/ui/life_replay.gd，一生回放）读写的属性：music_serial 变了就把结局曲从头放，music_pos 每帧写回去
const REPLAY_PROPS := ["music_pos", "music_serial"]
## 从 main.world（scripts/world/world_view.gd）读的属性
const WORLD_READS := ["actors", "weather", "stage3d", "free_walk"]
## 从 main.world.stage3d（scripts/world3d/stage3d.gd）读的：3D 小人在哪张表里
const STAGE3D_READS := ["figures"]
## 一直做一件事（audio/work_sound.gd）另外从小人身上读的：演哪一出、演到第几秒、几分功夫、是不是在跑圈；从 pursuit3d.gd 读的：排好的花样、球的一脚一脚、歇了几秒
const WORK_READS := ["live", "loop", "role", "_t", "loop_t", "skill", "stage", "jogging", "vs", "vs_t", "duo_t", "place", "dir"]
const PURSUIT_READS := ["_plan", "_hits", "_breath", "birdie", "study", "chores", "leisure", "ink", "ballroom", "pad", "curtain"]
const STUDY_READS := ["_done", "last_rows", "last_talk", "last_ink"]      ## 念书那几样（study3d.gd）：真干了几秒、黑板写到哪
const CHORE_READS := ["_done"]           ## 做饭和面炖汤、干活的（chores3d.gd，trades3d.gd 也记在这儿）：真干了几秒
## 羽毛球（birdie3d.gd）的单子；水里（swim3d.gd）在哪儿、下水几秒、这一帧溅起来的水
const BIRDIE_READS := ["_shots"]
const POOL_READS := ["spot", "wet", "go", "rest", "trick", "long", "clock", "pushed", "splashes"]
## 从 3D 小人（scripts/world3d/motion3d.gd）读的：一整步走到哪儿（0 左脚落地、0.5 右脚落地）、走没走、跑没跑
const FIGURE_READS := ["phase", "walking", "_runs"]
const CLOSE_STEP := 0.2  ## 站住以后，拖在后头那只脚并过去要这么久（motion3d.gd 的 _momentum）
## 从 main.world.weather（scripts/world/weather.gd）读的属性：现在下的是什么
const WEATHER_READS := ["kind"]
## 监听的联机信号（scripts/net/lifeline_client.gd）
const SIGNALS := ["snapshot", "world_state", "event_started", "log_entries", "presence", "failed"]
## 页面名（main._page_id）→ 配乐的场景。没列出来的页面都算 title
const PAGE_SCENE := {"roll": "roll", "scroll": "ending", "keeps": "ending", "ending": "ending"}
## 按钮的音效种类。优先读按钮的 meta "sfx"（tap / back / shake / birth / option / none）；
## 没有 meta 的按下面这几个字认，认不出来就是普通的 tap
const TEXT_KINDS := [["重新投胎", "shake"], ["出生吧", "birth"], ["返回", "back"], ["回大厅", "back"]]
## 日志里的关口揭晓来了，等这么久看尺子有没有数起来（reveal.gd 的 delay 是 0.45）
const MILESTONE_WAIT := 2.6  ## 尺子 0.45 秒后开始数，最多数 1.7 秒，结果音在那之后才来
## 人生阶段的先后：只有往后走才算长大（离线逛逛拨回合、重新投胎都不算）
const STAGE_ORDER := ["childhood", "teen", "young", "middle", "old"]

var main: Node
var audio: Node

var _net: Object = null
var _scene := ""
var _page := ""
var _toast_alpha := 0.0
var _acts := {}
var _dids := {}  ## role -> 看过的最后一条 did 的序号（一回一回做的事）
var _rounds := {}  ## role -> 爱好做到第几轮了（WORLD 的 pursuit.who[谁].k）
var _money := -1
var _other_chosen := false
var _paired := false  ## 这会儿两人正搭伴做同一件事（world_state 里 actors[我].tg）
var _partner_live := true
var _last_pos := {}
var _feet := {}    ## 角色 -> {half, on, close}：这半步是哪只脚、上一帧在不在走、并脚还差几秒
var _fresh := {}   ## 角色 -> 这件事刚开始，头一声还没响
var _figs := {}    ## 这一帧的 3D 小人
var _again := {}   ## 角色 -> 手上这件事隔几秒再响一声
var _page_cool := 0.0
var _life_stage := ""     ## 河畔里看到的人生阶段（LifeTime 的名字）。变了就是长大了
var _milestone_wait := -1.0  ## 日志里来了关口揭晓：等一会儿看揭晓的尺子接没接管
var _milestone_sting := ""
var _replay_seen := ""     ## 上一帧看到的回放（哪一个、第几回要从头放）：变了就把结局曲从头放


func attach(p_main: Node, p_audio: Node) -> void:
	main = p_main
	audio = p_audio
	get_tree().node_added.connect(_on_node_added)


func _other(role: String) -> String:
	return "mei" if role == "qing" else "qing"


func _role() -> String:
	return str(main.get("my_role")) if main.get("my_role") != null else "qing"


func _dict(key: String) -> Dictionary:
	var v: Variant = main.get(key)
	return v if v is Dictionary else {}


func _ctl(key: String) -> Control:
	var v: Variant = main.get(key)
	return v if is_instance_valid(v) and v is Control else null  # 先问还在不在：放掉了的东西连「是不是」都问不得


# ---------------------------------------------------------------- 按钮 ----

func _on_node_added(n: Node) -> void:
	if n is LineEdit:
		n.text_changed.connect(func(_t): audio.cue("type", 0.0, randf_range(0.92, 1.08)))
	elif n is BaseButton and not n.has_meta("heard"):  # 挪过窝的按钮（main.gd 的 _pin）会再进一次树，别连两遍
		n.set_meta("heard", true)
		n.pressed.connect(_on_pressed.bind(n))


## 按下的那一刻再认它是哪种按钮（那时候 meta 和文字都已经设好了）
func _kind(b: BaseButton) -> String:
	if b.has_meta("sfx"):
		return str(b.get_meta("sfx"))
	var modal_body := _ctl("modal_body")
	var modal := _ctl("modal")
	if modal_body != null and modal != null and modal_body.is_ancestor_of(b) and modal.has_meta("waiting_event"):
		var events: Variant = main.get("events_by_id")
		var ev: Dictionary = events.get(modal.get_meta("waiting_event"), {}) if events is Dictionary else {}
		return "option_mirror" if str(ev.get("kind", "")) == "mirror" else "option"
	var text: String = b.text if b is Button else ""
	for pair in TEXT_KINDS:
		if text.contains(pair[0]):
			return pair[1]
	return "tap"


func _on_pressed(b: BaseButton) -> void:
	match _kind(b):
		"none":
			pass
		"option_mirror":  # 默契事件：我先把我这半句说出去
			audio.cue("stamp")
			audio.sting("call_" + _role())
		"option":
			audio.cue("stamp")
		"shake":
			audio.cue("shake")
		"birth":
			audio.cue("birth")
		"back":
			audio.cue("tap", -2.0, 0.84)
		_:
			audio.cue("tap", 0.0, randf_range(0.96, 1.04))


# ---------------------------------------------------------------- 联机信号 ----

func _watch_net() -> void:
	var net: Variant = main.get("net")
	if net == _net or (net != null and not is_instance_valid(net)):
		return
	_net = net
	if net == null:
		return
	for sig in SIGNALS:
		var handler := Callable(self, "_on_" + sig)
		if net.has_signal(sig) and not net.is_connected(sig, handler):
			net.connect(sig, handler)


func _on_failed(_text: String) -> void:
	audio.cue("error")


func _on_snapshot(data: Dictionary) -> void:
	var online: Variant = data.get("online")
	if online is Dictionary:
		_partner_live = bool(online.get(_other(str(data.get("you", "qing"))), true))
	_acts.clear()
	_paired = false
	_money = -1


func _on_presence(data: Dictionary) -> void:
	var online: Variant = data.get("online")
	if not online is Dictionary:
		return
	var live := bool(online.get(_other(_role()), true))
	if live != _partner_live and _scene in ["life", "town"]:
		audio.cue("door_open" if live else "door_close")
	_partner_live = live


func _on_event_started(data: Dictionary) -> void:
	var pe: Variant = data.get("event")
	if not pe is Dictionary:
		return
	_other_chosen = false
	if str(pe.get("kind", "")) == "milestone":
		audio.hush(30.0)  # 关口（升学、找工作、安家）：不拍醒木，把音乐收住，越静越重
	elif (pe.get("roles", []) as Array).has(_role()):
		audio.cue("xingmu")  # 醒木一拍，开说


func _on_world_state(data: Dictionary) -> void:
	var me := _role()
	var other := _other(me)
	var actors: Variant = data.get("actors")
	if actors is Dictionary:
		for r in [me, other]:
			var a: Variant = actors.get(r)
			var act: Variant = a.get("act") if a is Dictionary else null
			if act != null and _acts.get(r) != act and _acts.has(r):
				_fresh[r] = not _figs.is_empty()   # 等小人摆好架势，看手上的事是不是自己出声（work_sound.gd）
				if not _fresh[r]:
					audio.act(str(act), r == me, _near())
			if act != _acts.get(r):
				_again[r] = 0.15 if _fresh.get(r, false) else randf_range(audio.ACT_AGAIN.x, audio.ACT_AGAIN.y)
			_acts[r] = act
			# 一回一回当场做完的（did 的序号变了，不是对门补上的那一份）：也响一声那件事
			var did: Variant = a.get("did") if a is Dictionary else null
			if did is Dictionary:
				var n := int(did.get("n", 0))
				if _dids.has(r) and int(_dids[r]) != n and not bool(did.get("j", false)):
					audio.act(str(did.get("a", "")), r == me, _near())
				_dids[r] = n
		var mine: Variant = actors.get(me)
		_paired = mine is Dictionary and bool(mine.get("tg", false))
	var money: Variant = data.get("money")
	if money is Dictionary:
		var m := int(money.get(me, 0))
		if _money >= 0 and m > _money:
			audio.cue("coin")
		_money = m
	# 练着练着头上冒出一首歌的名字：手上就弹那一首
	var hobby: Variant = data.get("pursuit")
	if hobby is Dictionary and hobby.get("who") is Dictionary:
		for r: String in hobby.who:
			var one: Dictionary = hobby.who[r]
			var k := int(one.get("k", 0))
			if _rounds.has(r) and int(_rounds[r]) != k and one.get("last") is Dictionary:
				audio.work.named(r, str(one.last.get("say", "")))
			_rounds[r] = k
	# 默契事件里对方选好了：听得见 TA 开了口，听不出 TA 说的是什么
	var ev: Variant = data.get("event")
	if ev is Dictionary and str(ev.get("kind", "")) == "mirror" and ev.get("chosen") is Dictionary:
		var chosen := bool(ev.chosen.get(other, false))
		if chosen and not _other_chosen and (ev.get("roles", []) as Array).has(me):
			audio.sting("call_" + other, -7.0)
		_other_chosen = chosen
	elif ev == null:
		_other_chosen = false


func _on_log_entries(data: Dictionary) -> void:
	for e in data.get("entries", []):
		match str(e.get("kind", "")):
			"together":
				audio.cue("bell_duet")
			"mirror":
				var evs: Variant = main.get("events_by_id")
				var ev: Variant = evs.get(e.events.get("qing")) if evs is Dictionary and e.get("events") is Dictionary else null
				var well: bool = e.get("resonance") == true and not (ev is Dictionary and Outcome.broke(e, ev))  # 一块儿吵翻了，不放那句圆满的
				audio.sting("resonance" if well else "mismatch", 0.0)
			"milestone":  # 关口揭晓：同路是合上的那一句；分开走，只剩我这半句，没人接
				# 我这把尺子要是数起来了，揭晓的高光（rise / pass / miss）就接管了，这句不再叠。
				# 尺子在弹窗出来 0.45 秒后才开始数，所以先等一等再定（_watch_milestone）
				_milestone_sting = "resonance" if e.get("resonance") == true else "call_" + _role()
				_milestone_wait = MILESTONE_WAIT
			"day":
				audio.hush(7.0)
				audio.cue("day_end")
			"death":
				audio.hush(600.0)
				audio.cue("death")


# ---------------------------------------------------------------- 每帧 ----

func _near() -> float:
	var world: Variant = main.get("world")
	if world == null or not is_instance_valid(world):
		return 0.0
	var actors: Dictionary = world.get("actors") if world.get("actors") is Dictionary else {}
	var a: Variant = actors.get(_role())
	var b: Variant = actors.get(_other(_role()))
	if a == null or b == null or not b.visible:
		return 0.0
	return 1.0 - smoothstep(260.0, 1300.0, a.position.distance_to(b.position))


func _process(delta: float) -> void:
	if main == null or not is_instance_valid(main):
		return
	_watch_net()
	var world: Variant = main.get("world")
	var screen := _ctl("screen")
	var modal := _ctl("modal")
	var life := _dict("life")
	var in_world: bool = world != null and is_instance_valid(world) and (screen == null or not screen.visible)

	# 现在是哪一场
	var page := str(main.get("_page_id")) if main.get("_page_id") != null else ""
	# 走着玩的城自己带着街上的声音、歌、脚步（walk.gd 的 ears）：横版的配乐和声景在那儿都收着，按键、做事的声音照响
	var town: bool = in_world and world.get("free_walk") == true
	var scene: String = ("town" if town else "life") if in_world else PAGE_SCENE.get(page, "title")
	if scene != _scene:
		_scene = scene
		audio.set_scene(scene)
		_last_pos.clear()
		_feet.clear()
		_life_stage = ""  # 刚进河畔里不算长大
	_watch_replay()
	_watch_milestone(delta)

	_watch_pages(delta, page, in_world)
	_watch_toast()

	if not in_world:
		if scene == "title":  # 标题页的天跟着标题曲亮（world3d/title3d.gd）
			get_tree().call_group("hears_title", "hear", audio.music.title_time())
		audio.idle()
		audio.work.stop()
		return
	var me := _role()
	var actors: Dictionary = world.get("actors") if world.get("actors") is Dictionary else {}
	var a: Variant = actors.get(me)
	if a == null:
		return
	var b: Variant = actors.get(_other(me))
	var preview := bool(main.get("offline_preview"))
	var last := _dict("last_world")
	var turn := int(life.get("turn", 0))
	var minute := float(main.get("_preview_minute")) if preview else float(last.get("minute", 390.0))
	var bond: Variant = last.get("bond", life.get("bond", {}))
	var sync := float(bond.get("sync", 0.0)) if bond is Dictionary else 0.0
	var other_pos: Variant = b.position if b != null and b.visible else null
	# 上学日：老字段 schoolDay；新字段 rest 的意思反过来（true 是休息日）
	var school_day := bool(last.get("schoolDay", false)) if last.has("schoolDay") else (last.has("rest") and not bool(last.get("rest")))
	if preview:
		sync = 30.0
	elif _paired:
		sync = 100.0  # 搭伴的时候「合」一直浮着，不用等默契攒起来
	var stage := str(LifeTime.at(turn).stage)
	_watch_grow(stage)
	audio.set_life(_dict("content").get("map", {}), me, a.position, other_pos, _partner_live or preview, turn,
		stage, LifeTime.season_of(turn), minute, school_day,
		sync, modal != null and modal.visible, _weather(world), Era.look_for("", Era.era_of(last, life)))

	# 副歌进来，画面跟着亮一点
	var stage3d: Variant = world.get("stage3d")
	if stage3d != null:
		stage3d.swell = audio.music.swell()

	_watch_acts(delta)

	# 脚步：有 3D 小人就跟着他们的脚；没有就按走了多远数
	var figures := _figures(world)
	_figs = figures
	var spots := {}
	var near := {}
	for r in actors:
		var actor: Variant = actors[r]
		var pos: Vector2 = actor.position
		var moved: float = pos.distance_to(_last_pos.get(r, pos))
		_last_pos[r] = pos
		var gain := 1.0 if r == me else 1.0 - smoothstep(150.0, 900.0, pos.distance_to(a.position))
		var fig: Variant = figures.get(r)
		var way: Variant = actor.get("way")
		audio.work.ways[str(r)] = way if way is String else ""
		spots[str(r)] = pos
		near[str(r)] = gain if actor.visible else 0.0
		if town:
			pass
		elif fig is Object and is_instance_valid(fig):
			_watch_feet(str(r), fig, pos, r == me, gain if actor.visible else 0.0, delta)
		elif moved > 0.0 and moved < 80.0 and bool(actor.get("walking")) and actor.visible:
			audio.step(str(r), pos, moved, r == me, gain)
	var part: Variant = life.get("part_work")
	audio.scape.keep_shops(part if part is Dictionary else {})
	var works: Variant = life.get("works")
	audio.work.written(works if works is Array else [])
	audio.work.watch(figures, me, spots, near, delta, _acts)


## 3D 正在画的话，两个小人；不然是空的
func _figures(world: Object) -> Dictionary:
	var s: Variant = world.get("stage3d")
	if not (s is Object and is_instance_valid(s) and s.has_method("active") and s.active()):
		return {}
	var f: Variant = s.get("figures")
	return f if f is Dictionary else {}


## 脚真落地的那一帧响一下：左脚在相位 0、右脚在 0.5。起步时相位会跳一下，不算；站住后并脚轻轻一声
func _watch_feet(r: String, fig: Object, pos: Vector2, mine: bool, gain: float, delta: float) -> void:
	var on := bool(fig.get("walking"))
	var half := int(float(fig.get("phase")) * 2.0) % 2
	var st: Dictionary = _feet.get(r, {"half": half, "on": false, "close": -1.0})
	if on:
		if st.on and half != st.half:
			audio.footfall(r, pos, mine, gain, bool(fig.get("_runs")))
		st.close = -1.0
	elif st.on:
		st.close = CLOSE_STEP
	elif st.close > 0.0:
		st.close -= delta
		if st.close <= 0.0:
			audio.footfall(r, pos, mine, gain, false, true)
	st.half = half
	st.on = on
	_feet[r] = st


## 手上的事还没做完：隔几秒再轻轻响一声
func _watch_acts(delta: float) -> void:
	for r in _acts:
		var act: Variant = _acts[r]
		if act == null or str(act) in audio.ACT_ONCE:
			continue
		_again[r] = float(_again.get(r, audio.ACT_AGAIN.y)) - delta
		if _again[r] <= 0.0:
			var first: bool = _fresh.get(r, false)
			_fresh[r] = false
			_again[r] = randf_range(audio.ACT_AGAIN.x, audio.ACT_AGAIN.y)
			if audio.work.owns(_figs.get(r), str(act)):
				continue
			audio.act(str(act), r == _role(), _near(), not first)


## 现在下的是什么：rain / snow / catkin / leaf / ""（屋里的图、读不到都是 ""）
func _weather(world: Object) -> String:
	var w: Variant = world.get("weather")
	if not (w is Object and is_instance_valid(w)):
		return ""
	# 今天下不下（不看图）：屋里的图画面上不下，但人在家也该听见窗外的雨，屋里屋外交给声景表的 in / out 分量
	if w.has_method("today"):
		return str(w.today())
	var k: Variant = w.get("kind")
	return str(k) if k != null else ""


## 在河畔里人生阶段往后走了一步（不是刚进来）：长大的那段音乐，配合 fx.stage_card 那张墨卡
func _watch_grow(stage: String) -> void:
	if _life_stage != "" and stage != _life_stage and STAGE_ORDER.find(stage) > STAGE_ORDER.find(_life_stage):
		audio.grow(stage)
	_life_stage = stage


## 日志里的关口揭晓：尺子数起来、揭晓的高光真响了（导演的 reveal_active）就不出这一句；
## 没有尺子（一个人的关、没有线）、老素材没有高光文件，照旧
func _watch_milestone(delta: float) -> void:
	if _milestone_wait < 0.0:
		return
	_milestone_wait -= delta
	if _milestone_wait >= 0.0:
		return
	_milestone_wait = -1.0
	if not (audio.has_method("reveal_active") and audio.reveal_active()):
		if audio.has_method("end_reveal"):
			audio.end_reveal()
		audio.sting(_milestone_sting)


## 一生回放（main.scroll_replay）：它要从头放，就把结局曲从头放；每帧告诉它曲子放到第几秒，它的钟跟着走。
## 回放不认识声音这边，只留了 REPLAY_PROPS 这两个属性
func _watch_replay() -> void:
	var rp := _ctl("scroll_replay")
	if rp == null:
		_replay_seen = ""
		return
	var seen := "%d:%d" % [rp.get_instance_id(), int(rp.get("music_serial")) if rp.get("music_serial") != null else 0]
	if seen != _replay_seen:
		_replay_seen = seen
		audio.ending_restart()
	rp.set("music_pos", audio.ending_time())


## 整页换了（标题 → 大厅 → 投胎……）：抽一张纸的声音。进出河畔里有自己的转场，不抽
func _watch_pages(delta: float, page: String, in_world: bool) -> void:
	_page_cool = maxf(0.0, _page_cool - delta)
	if page == _page:
		return
	if _page != "" and not in_world and _page_cool <= 0.0:
		audio.cue("page")
		_page_cool = 0.35
	_page = page


func _watch_toast() -> void:
	var toast := _ctl("toast")
	if toast == null:
		return
	var a := toast.modulate.a
	if a > 0.99 and _toast_alpha < 0.99:
		audio.cue("toast")
	_toast_alpha = a
