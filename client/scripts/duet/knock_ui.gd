extends Control
## 「敲三下」在手上的那一半（docs/KNOCK.md）：随时能敲的那颗小按钮、对门敲过来时的响和震、定暗号的那一场、走了的人敲的最后一回。
## 规则在服务端（server/src/knock.ts、room_knock.ts）。这里管三样：
##   量    一下几时落由手机量（离头一下多少毫秒），路上快一点慢一点不走样
##   排    对门的每一下带着自己的毫秒数，收到头一下等 LAG 再开始响，后两下照数排队，节奏就不抖（抖动缓冲）
##   响    同一段暗号，隔着什么就是什么声：木头、暖气管、车铃、电话、手机
##
## main.gd 在这几处调进来：_on_world_state → on_world；net.knock_heard → on_knock；_leave_world → reset；busy() 时人不走动。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Menu := preload("res://scripts/ui/system_menu.gd")
const Near := preload("res://scripts/ui/near.gd")
const LifeTime := preload("res://scripts/ui/life_time.gd")
const Mark := preload("res://scripts/duet/knock_mark.gd")
const Stage := preload("res://scripts/duet/knock_stage.gd")
const Pad := preload("res://scripts/duet/knock_pad.gd")
const Ward := preload("res://scripts/ui/birth_ward.gd")
const Night := preload("res://scripts/duet/knock_night.gd")

signal knocked(i: int)  ## 我敲了第几下（0 到 2）

const GAP_MIN := 90      ## 毫秒。和服务器的 KNOCK_GAP 一个数：再短是手抖
const GAP_MAX := 1600    ## 再长就不是一回了，从头敲
const SLOW := 1500       ## 产房和定暗号的时候敲得慢的：当中那一段按这么长算
const LAG := 180         ## 对门头一下到了先等这么久再响
const REST := 700        ## 敲完三下歇一口气，连点不算下一回
const CALM := 0.7        ## 街上安静了这么多秒才摆定暗号的那一场
const HANDLE := Vector2(136.0, 60.0)
const LAST_SIZE := Vector2(296.0, 112.0)
## 最后一回：先静下来，再响三下，再留一会儿
const EVENING := "ls_evening"  ## 最后一个傍晚那几件（content/events/last.yaml）
const HUSH := 2.6
const LINGER := 5.0
const FADE := 1.4

## 隔着什么敲，就是什么声；TA 敲过来的时候写成哪一句
const SOUND := {"here": "knock_wood", "wood": "knock_wood", "pipe": "knock_pipe", "bell": "knock_bell", "ring": "knock_ring", "buzz": "knock_buzz"}
const HEARD := {
	"here": "%s敲了三下。",
	"wood": "门板响了三下。是%s。",
	"pipe": "暖气管里响了三下。是%s。",
	"bell": "窗根底下，车铃响了三下。是%s。",
	"ring": "电话响了三声，挂了。是%s。",
	"buzz": "手机震了三下，一个字没有。是%s。",
}

var m: Node
var handle: BaseButton
var stage: Stage = null
var ward: Ward = null
var night: Night = null      ## 最后一个傍晚，关灯以后
var haptics := true

var supported := false       ## 服务器认不认（WORLD 带 knock 那一栏）
var ask := ""                ## 该定暗号了：door / board，空的是还没到时候
var lead: Dictionary = {}    ## 起了头的那段：{role, gaps}
var code: Dictionary = {}    ## 两个人的暗号：{by, gaps}
var last := ""               ## 走了的那个人敲过最后一回了

var _mine: Array = []        ## 我这一回敲在哪几个时刻（毫秒）
var _shut := 0               ## 到这个时刻以前不收
var _queue: Array = []       ## 排着要响的：[时刻, 第几下, 离头一下多少毫秒, 声音, 分贝]
var _base := 0               ## 对门这一回从哪个时刻开始响
var _later: Array = []       ## 响完以后再办的：[时刻, Callable]
var _lit := {"role": "", "n": 0, "at": -9999}  ## 按钮上亮到第几个点，谁敲的
var _calm := 0.0
var _seen_ask := false       ## 这一趟已经摆过、又收起来了
var _hush_at := 0            ## 最后一回从哪个时刻开始静下来；0 是没有
var _hush_gaps: Array = []
var _hush_words := ""
var _ward_theirs: Array = []  ## 隔壁小床敲的那段
var _ward_life := 0          ## 哪一世的产房摆过了
var _nobody := false         ## 「没有人应」只说一遍
var _night_turn := -1        ## 哪一天的傍晚落了幕，那天我去睡的时候关灯
var _night_done := -1        ## 哪一天关过灯了，一晚上只有一回
var _then := Callable()      ## 关灯那一屏收了以后接着办的（真去睡）


func _init(main: Node) -> void:
	m = main
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	handle = BaseButton.new()
	handle.focus_mode = Control.FOCUS_NONE
	handle.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS  # 手指一碰就算，等松手节奏就不准了
	handle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	handle.accessibility_name = "敲三下（Q）"
	handle.visible = false
	handle.pressed.connect(press)
	handle.draw.connect(_draw_handle)
	add_child(handle)


func reset() -> void:
	supported = false
	ask = ""
	lead = {}
	code = {}
	last = ""
	_mine = []
	_queue.clear()
	_later.clear()
	_seen_ask = false
	_hush_at = 0
	_nobody = false
	_ward_life = 0
	handle.visible = false
	_night_turn = -1
	_night_done = -1
	_close_stage()
	_close_ward()
	_close_night()


## 定暗号的那一场、产房开着：人先别走动，别的都让开
func busy() -> bool:
	return ward != null or night != null or stage != null and stage.visible


func _name() -> String:
	return str(m.names.get(m._other(), "TA"))


func _now() -> int:
	return Time.get_ticks_msec()


func buzz(ms: int) -> void:
	if haptics and DisplayServer.get_name() != "headless":
		Input.vibrate_handheld(ms)


# ----------------------------------------------------------------------
# 隔着什么敲
# ----------------------------------------------------------------------

## together 两个人在一张图上；next_door 都在自己家、又是对门；year 是哪一年（不知道就是 0，照九十年代以后算）
static func medium(together: bool, next_door: bool, age: int, year: int) -> String:
	if together:
		return "here"
	if next_door:
		return "wood" if age < 12 else "pipe"
	if age < 12 or (year > 0 and year < 1992):
		return "bell"
	return "buzz" if year >= 2005 else "ring"


func _medium() -> String:
	if m.world == null:
		return "wood"
	var there := ""
	var srv: Variant = (m.last_world.get("actors", {}) as Dictionary).get(m._other())
	if srv is Dictionary and srv.has("y"):
		there = str(m.world.scene_at(float(srv.y)).get("id", ""))
	var here := str(m.world.scene.get("id", ""))
	var abode: Variant = m.life.get("abode")
	var home: bool = here == Near.home_of(abode, m.my_role) and there == Near.home_of(abode, m._other())
	var age := int(LifeTime.at(int(m.life.get("turn", 0))).age)
	var born := LifeTime.born_year(m.life, m.content)
	return medium(here == there, Near.next_door(abode) and home, age, born + age if born > 0 else 0)


# ----------------------------------------------------------------------
# 我敲
# ----------------------------------------------------------------------

## 产房和定暗号说的是「快慢随你」：一下一下试着敲的也算三下，不从头数。
## 服务器那边隔久了就当没敲过，把前面几下按「慢三下」重报一遍
func _catch_up(now: int, send: bool) -> void:
	var lag := now - SLOW - int(_mine[-1])
	for j in _mine.size():
		_mine[j] = int(_mine[j]) + lag
		if send and m.net != null:
			m.net.knock(j, int(_mine[j]) - int(_mine[0]))
		if stage != null:
			stage.beat(m.my_role, j, int(_mine[j]) - int(_mine[0]))


## 收一下。返回第几下（0 到 2），不算就是 -1。send 为 false 只在自己手上响
func tap(sound: String, send := true) -> int:
	var now := _now()
	if now < _shut:
		return -1
	var late := not _mine.is_empty() and now - int(_mine[-1]) > GAP_MAX
	if late and (ward != null or stage != null):
		_catch_up(now, send)
		_mine.append(now)
	elif late or _mine.is_empty():
		_mine = [now]
	elif now - int(_mine[-1]) < GAP_MIN:
		return -1
	else:
		_mine.append(now)
	var i := _mine.size() - 1
	if send and m.net != null:
		m.net.knock(i, now - int(_mine[0]))
	m.juice.cue(sound, -4.0)
	buzz(22)
	_lit = {"role": m.my_role, "n": i + 1, "at": now}
	if stage != null:
		stage.beat(m.my_role, i, now - int(_mine[0]))
	if ward != null:
		ward.beat(m.my_role, i)
	if night != null:
		night.beat(m.my_role, i)
	if i == 2:
		_mine = []
		_shut = now + REST
	knocked.emit(i)
	return i


## 按钮（或者 Q）：有暗号了直接敲；还没有，先把定暗号的那一场摆出来
func press() -> void:
	if ward != null:
		_ward_tap()
	elif night != null:
		if night.done():
			night.sleep()
		else:
			tap(SOUND[_medium()])
	elif stage != null:
		_strike()
	elif code.is_empty() and not _gone_me():
		_open_stage()
	else:
		tap(SOUND[_medium()])


func _strike() -> void:
	if stage.step != "code":
		tap("knock_wood")


func _gone_me() -> bool:
	return m.after != null and m.after.on


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo) or event.is_command_or_control_pressed() or event.alt_pressed:
		return
	if event.keycode == KEY_Q and (busy() or handle.visible):
		press()
		get_viewport().set_input_as_handled()
	elif ward != null and event.keycode in [KEY_SPACE, KEY_ENTER]:
		_ward_tap()
		get_viewport().set_input_as_handled()
	elif night != null and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
		if event.keycode == KEY_ESCAPE:
			night.sleep()
		else:
			press()
		get_viewport().set_input_as_handled()
	elif stage != null and busy() and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
		if event.keycode == KEY_ESCAPE or stage.step == "code":
			_leave_stage()
		else:
			_strike()
		get_viewport().set_input_as_handled()


# ----------------------------------------------------------------------
# 由头里的「敲三下」：选了就自己敲
# ----------------------------------------------------------------------

## 由头（带 cue 的）里，id 叫 knock 的那一项就是「敲三下」（tools/build-content.mjs 查着字和 id 对得上）
func by_hand(event_id: String, option_id: String) -> bool:
	var ev: Variant = m.events_by_id.get(event_id)
	return option_id == "knock" and ev is Dictionary and (ev.has("cue") or ev.has("chapter"))


## 卡片换成三个圆，敲完了再办 then。按选项的那一下算头一下。
## 有了暗号，这三下也真的传到对门那边去；还没有的时候只在自己手上响，不能就这么把暗号定了
func hand_over(option_text: String, then: Callable) -> void:
	m._clear(m.modal_body)
	m._label(m.modal_body, option_text, P.FS_TITLE, P.INK, HORIZONTAL_ALIGNMENT_CENTER)
	var pad := Pad.new(m.my_role)
	m.modal_body.add_child(pad)
	pad.finished.connect(then)
	pad.struck.connect(_pad_tap.bind(pad))
	_mine = []
	_shut = 0
	_pad_tap(pad)


func _pad_tap(pad: Pad) -> void:
	var i := tap("knock_wood", supported and not code.is_empty())
	if i >= 0:
		pad.beat(pad.n + 1)  # 隔得久了，暗号那边从头数；卡片上说了「快慢随你」，已经敲下的不收回去


# ----------------------------------------------------------------------
# 对门敲
# ----------------------------------------------------------------------

func on_knock(d: Dictionary) -> void:
	var role := str(d.get("role", ""))
	if role not in Mark.ROLES or d.has("ready"):
		return
	if d.has("done"):
		_on_done(role, d)
	elif role != m.my_role and d.has("i"):
		if ward != null and ward.step == "dark":
			return  # 还黑着：等三下齐了，照着整段一起放
		_play_one(int(d.i), int(d.get("o", 0)), "knock_crib" if ward != null else ("knock_wood" if stage != null else SOUND[_medium()]))


func _play_one(i: int, offset_ms: int, sound: String, db := 0.0) -> void:
	if i == 0:
		_base = _now() + LAG
	_queue.append([_base + offset_ms, i, offset_ms, sound, db])


## 整段一起排（再听一遍、最后一回）
func _play(gaps: Array, sound: String, from_ms: int, db := 0.0) -> void:
	_base = _now() + from_ms
	var at := 0
	for i in 3:
		if i > 0:
			at += int(gaps[i - 1])
		_queue.append([_base + at, i, at, sound, db])


## 对门的三下还排着没响完：等响完了再说话、再翻下一步
func _after_sound(what: Callable, more := 260) -> void:
	var at := _now()
	for q in _queue:
		at = maxi(at, int(q[0]))
	_later.append([at + more, what])


## 三下敲完，服务器说这一回算什么
func _on_done(role: String, d: Dictionary) -> void:
	var mine: bool = role == m.my_role
	var gaps := Mark.gaps_of(d.get("gaps"))
	var kind := str(d.get("what", ""))
	match kind:
		"ward":
			if not mine:
				_ward_theirs = gaps
				if ward != null and ward.step == "dark" and not ward._called:
					ward.has_other = true
					ward.echo = d.get("again") == true
		"lead":
			lead = {"role": role, "gaps": gaps}
			_after_sound(func():
				if stage != null:
					stage.set_lead(role, gaps)
				elif not mine:
					_seen_ask = false)  # TA 起了头：台子再摆出来，该我照着敲
		"miss":
			_after_sound(func():
				if stage != null:
					stage.set_miss(role)
					if mine:
						_hear_lead(500))
		"code":
			var got: Dictionary = d.get("code", {}) if d.get("code") is Dictionary else {}
			code = {"by": str(got.get("by", role)), "gaps": Mark.gaps_of(got)}
			_after_sound(func():
				if stage == null:
					_open_stage()
				stage.set_code(code.by, code.gaps, d.get("same") == true, d.get("again") == true)
				m.juice.cue("seal", -3.0)
				buzz(120))
		"hi":
			if d.get("shut") == true:  # 吵翻了：两边都听得见，谁也没开门
				if d.get("answer") == true:
					_after_sound(func(): m._toast("敲回来了。门没开。" if not mine else "敲回去了。门没开。"))
				elif mine:
					_later.append([_now() + 3600, func(): m._toast("那边的动静停了一下。没有敲回来。")])
				else:
					_after_sound(func(): m._toast("%s敲了三下，等了一会儿。" % _name()))
			elif not mine:
				var said: String = ("%s敲回来了。" if d.get("answer") == true else HEARD[_medium()]) % _name()
				_after_sound(func():
					if night == null:  # 关了灯那一屏自己写着
						m._toast(said))
		"alone":
			if mine and not _nobody:
				_nobody = true
				_later.append([_now() + 3200, func(): m._toast("等了一会儿。没有人应。")])
			elif not mine:
				_after_sound(func(): m._toast("%s停了一下，也敲了三下。" % _name()))
		"last":
			last = role
			if not mine:
				_begin_hush(gaps, "哪儿响了三下。你站起来，又坐下了。")
			else:
				m._toast("%s听见了。" % _name())


# ----------------------------------------------------------------------
# 最后一回：四下里静下来，响三下
# ----------------------------------------------------------------------

func _begin_hush(gaps: Array, words: String) -> void:
	_hush_at = _now()
	_hush_gaps = gaps if gaps.size() == 2 else [420.0, 420.0]
	_hush_words = words
	var audio: Node = m.get_node_or_null("Audio")
	if audio != null and audio.has_method("still"):
		audio.still(HUSH + LINGER + 1.5)
	_play(_hush_gaps, SOUND[_last_medium()], int(HUSH * 1000.0), 5.0)


## 走了的人不会打电话，也不会按车铃：敲的是手边的木头和管子
func _last_medium() -> String:
	return "pipe" if m.life.get("abode") == null or Near.next_door(m.life.get("abode")) else "wood"


func _hush_length() -> float:
	return HUSH + (float(_hush_gaps[0]) + float(_hush_gaps[1])) / 1000.0 + LINGER


func hushed() -> bool:
	return _hush_at > 0


# ----------------------------------------------------------------------
# 产房：投胎之前的那一屏
# ----------------------------------------------------------------------

## 投胎页翻开时调（ui/roll_page.gd）。这一世敲过了、服务器不认（旧的）就不摆，返回有没有摆
func open_ward() -> bool:
	var k: Variant = m.life.get("knock")
	if ward != null:
		return true
	if not k is Dictionary or m.net == null:
		return false
	var done: Dictionary = k.get("ward", {}) if k.get("ward") is Dictionary else {}
	if done.has(m.my_role) or _ward_life == int(m.life.get("life", 1)):
		return false
	_ward_life = int(m.life.get("life", 1))
	if done.has(m._other()):
		_ward_theirs = Mark.gaps_of(done[m._other()])
	var born := LifeTime.born_year(m.life, m.content)
	ward = Ward.new(m.my_role, "%s产房" % ("%d 年，" % born if born > 0 else ""))
	ward.has_other = _ward_theirs.size() == 2
	ward.echo = _ward_life > 1 and ward.has_other and _ward_theirs == _past_gaps()
	ward.struck.connect(_ward_tap)
	ward.hear.connect(_ward_hear)
	ward.closed.connect(_close_ward)
	add_child(ward)
	var audio: Node = m.get_node_or_null("Audio")
	if audio != null and audio.has_method("still"):
		audio.still(14.0)
	return true


func _past_gaps() -> Array:
	var legacy: Variant = m.life.get("legacy")
	var past: Variant = legacy.get("past") if legacy is Dictionary else null
	return Mark.gaps_of(past[-1].get("knock")) if past is Array and not past.is_empty() and past[-1] is Dictionary else []


func _ward_tap() -> void:
	if ward.step in ["dark", "answer"]:
		tap("knock_crib")


func _ward_hear() -> void:
	_play(_ward_theirs, "knock_crib", 0, 4.0)
	_after_sound(func():
		if ward != null:
			ward.your_turn(), 700)


func _close_ward() -> void:
	if ward != null:
		ward.queue_free()
		ward = null
	_ward_theirs = []


# ----------------------------------------------------------------------
# 定暗号的那一场
# ----------------------------------------------------------------------

func _open_stage() -> void:
	if stage != null:
		return
	_seen_ask = true
	var wear := {}
	for r: String in Mark.ROLES:
		wear[r] = m.world.stage3d.clothes_season(r)
	stage = Stage.new(m.my_role, m.names, ask if ask != "" else "board", wear)
	stage.away = not m.solo_line and m._partner_online == false
	stage.struck.connect(_strike)
	stage.replay.connect(_hear_lead)
	stage.left.connect(_leave_stage)
	add_child(stage)
	m.juice.cue("page", -4.0)
	if m.net != null and code.is_empty():
		m.net.knock_ready()
	if not lead.is_empty() and code.is_empty():
		stage.set_lead(str(lead.role), lead.gaps)
		if str(lead.role) != m.my_role:
			_hear_lead(900)


## 再听一遍 TA 起的那段
func _hear_lead(from_ms := 200) -> void:
	if lead.is_empty() or stage == null:
		return
	stage.clear(m._other())
	stage.clear(m.my_role)
	_play(lead.gaps, "knock_wood", from_ms)


func _leave_stage() -> void:
	_close_stage()
	m.juice.cue("page", -6.0)


func _close_stage() -> void:
	if stage != null:
		stage.queue_free()
		stage = null


# ----------------------------------------------------------------------
# 最后一个傍晚，关灯以后
# ----------------------------------------------------------------------

## 重场戏演完了一段（ui/drama_ui.gd 的 ended）
func on_drama(event_id: String, part: String) -> void:
	if part == "after" and event_id.begins_with(EVENING) and supported and not code.is_empty():
		_night_turn = int(m.life.get("turn", 0))


## 我要去睡了（action_dock.gd 按了「睡觉」，或者最后一段「就这么过」）。今晚要关灯敲三下的，先摆那一屏，收了再睡：返回 true
func before_sleep(then: Callable) -> bool:
	var turn := int(m.life.get("turn", 0))
	if night != null or _night_done == turn or not supported or code.is_empty() or _gone_me() or not (_night_turn == turn or _evening_logged(turn)):
		return false
	_night_done = turn
	_open_night()
	_then = then
	return true


## 傍晚那场是今天的，可这一趟没看见它演（断线重连、关了又打开）：长卷上记着
func _evening_logged(turn: int) -> bool:
	var log: Variant = m.life.get("log")
	if log is Array:
		for i in range(log.size() - 1, -1, -1):
			var e: Variant = log[i]
			if not e is Dictionary or int(e.get("turn", -1)) != turn:
				break
			if e.get("events") is Dictionary and str(e.events.get(m.my_role, "")).begins_with(EVENING):
				return true
	return false


func _open_night() -> void:
	_mine = []
	night = Night.new(m.my_role, _name(), code.gaps)
	night.struck.connect(press)
	night.closed.connect(func():
		var then := _then
		_close_night()
		then.call())
	add_child(night)
	var audio: Node = m.get_node_or_null("Audio")
	if audio != null and audio.has_method("still"):
		audio.still(9.0)


func _close_night() -> void:
	if night != null:
		night.queue_free()
		night = null
	_then = Callable()


## 写着敲了三下的那几句，响的也是两个人自己的节奏：三下各在第几秒
func beats() -> Array:
	var g: Array = code.get("gaps", [])
	return [0.0, float(g[0]) / 1000.0, (float(g[0]) + float(g[1])) / 1000.0] if g.size() == 2 else [0.0, 0.2, 0.4]


# ----------------------------------------------------------------------

func on_world(data: Dictionary) -> void:
	supported = data.has("knock")
	var k: Variant = data.get("knock")
	if not k is Dictionary:
		return
	ask = str(k.ask) if k.get("ask") is String else ""
	lead = {"role": str(k.lead.role), "gaps": Mark.gaps_of(k.lead)} if k.get("lead") is Dictionary else {}
	if k.get("code") is Dictionary:
		code = {"by": str(k.code.get("by", "qing")), "gaps": Mark.gaps_of(k.code)}
	last = str(k.last) if k.get("last") is String else ""


## 街上什么都没盖着
func _clear_view() -> bool:
	return m.world != null and not m.offline_preview and m.net != null and not m.modal.visible and not m.screen.visible \
		and not m.sysmenu.is_open() and not m.fx.is_busy() and not m.banner.visible \
		and m.sealed.mode == "" and not m.duo.is_open()


func _handle_shown() -> bool:
	if not supported or not _clear_view() or busy() or hushed() or m.life.get("phase") != "life":
		return false
	if _gone_me():
		return last == ""
	return m.hud.visible and not m.gestures.tray.visible and not m.aside.showing() and Near.known(m.life)  # TA 碰上事的那张纸（ui/aside_ui.gd）就摊在这底下


func _process(delta: float) -> void:
	var now := _now()
	for q in _queue.filter(func(x): return int(x[0]) <= now):
		_queue.erase(q)
		_sound_one(q)
	for it in _later.filter(func(x): return int(x[0]) <= now):
		_later.erase(it)
		it[1].call()
	if ward != null and m._page_id != "roll":
		_close_ward()  # 底下的投胎页翻走了（断线、退出去了）
	# 定暗号：头一回碰上那件事的卡收了，街上静了一会儿，自己摆出来；被别的卡盖住就先藏着
	var clear := _clear_view()
	if stage != null:
		stage.visible = clear or stage.step == "code"
	elif supported and code.is_empty() and ask != "" and not _seen_ask and clear and not _gone_me():
		_calm += delta
		if _calm > CALM:
			_open_stage()
	else:
		_calm = 0.0
	# 日子自己过着的（心思，ui/focus_ui.gd）没人按「睡觉」：到了晚上自己关灯。开着的时候 busy()，那边会叫服务器先别走
	if clear and night == null and stage == null and m.world.slot == 4 and m.focus.auto():
		before_sleep(func(): pass)
	if night != null and (m.modal.visible or m.screen.visible or m.world == null):
		_close_night()
	_place_handle()
	if hushed() and (now - _hush_at) / 1000.0 > _hush_length() + FADE:
		_hush_at = 0
	queue_redraw()


func _sound_one(q: Array) -> void:
	m.juice.cue(str(q[3]), float(q[4]))
	buzz(140 if hushed() else 60)
	_lit = {"role": m._other(), "n": int(q[1]) + 1, "at": _now()}
	if stage != null:
		stage.beat(m._other(), int(q[1]), float(q[2]))
	if ward != null:
		ward.beat(m._other(), int(q[1]))
	if night != null:
		night.beat(m._other(), int(q[1]))


func _place_handle() -> void:
	handle.visible = _handle_shown()
	if not handle.visible:
		return
	if _gone_me():  # 看着 TA 过的那几年：字幕右边一颗大一点的，只有一回
		var side := Kit.safe_sides(self)
		handle.size = LAST_SIZE
		handle.position = Vector2(size.x - side.y - P.SP_M - LAST_SIZE.x, size.y - m.after.BOTTOM - LAST_SIZE.y)
	else:
		handle.size = HANDLE
		# 和打招呼、相机、菜单一排（12-24 以前自己占一行，右上角摞成三层）
		handle.position = Vector2(m.hud.right() - 2.0 * (Menu.BUTTON_SIZE.x + P.SP_S) - HANDLE.x, m.hud.right_slot_top())
	handle.queue_redraw()


## 按钮上三个点就是暗号；谁正敲着，谁的专色一个一个亮
func _draw_handle() -> void:
	var big := _gone_me()
	var fresh := _now() - int(_lit.at) < 900
	var down := handle.is_pressed()
	var r := Rect2(Vector2.ONE * (3.0 if down else 0.0), handle.size)
	Kit.draw_sheet(handle, r, Kit.accent, 3 if down else 6, Color.WHITE if handle.is_hovered() else P.PAPER_HI)
	var gaps: Array = code.get("gaps", [])
	var at := Vector2(r.position.x + r.size.x - 47.0, r.get_center().y)
	var wide := 52.0
	if big:
		Kit.text(handle, r.position + Vector2(24, 50), "敲三下", P.FS_H, P.INK)
		Kit.text(handle, r.position + Vector2(24, 88), "只有这一回", P.FS_CAPTION, P.INK_MID)
		at -= Vector2(15.0, 14.0)
		wide = 78.0
	else:
		Kit.text(handle, Vector2(r.position.x + 16, r.get_center().y + 11), "敲", P.FS_LABEL, P.INK, false, -1.0, P.display())
	var tones: Array = Mark.colors(str(code.by)) if not code.is_empty() else [P.HAIR, P.HAIR, P.HAIR]
	if fresh:
		for i in 3:
			tones[i] = P.role_color(str(_lit.role)) if i < int(_lit.n) else P.HAIR
	Mark.draw(handle, at, wide, 9.0 if big else 7.5, gaps, tones)
	if fresh and int(_lit.n) > 0:
		var k := (_now() - int(_lit.at)) / 420.0
		if k < 1.0:
			var x: float = at.x + (float(Mark.places(gaps)[int(_lit.n) - 1]) - 0.5) * wide
			handle.draw_arc(Vector2(x, at.y), 9.0 + 26.0 * k, 0, TAU, 40, Color(P.role_color(str(_lit.role)), 1.0 - k), 4.0, true)


func _draw() -> void:
	if hushed():
		_draw_hush()
		return
	# TA 在哪儿敲的：屏幕边那个圆（或者人在画面里就是人身上）荡开一圈
	if _lit.role != m._other() or stage != null or ward != null or night != null or m.world == null or not m.hud.visible:
		return
	var k := (_now() - int(_lit.at)) / 700.0
	if k >= 1.0:
		return
	var at: Vector2 = m.hud.pointer.at if not m.hud.pointer.is_empty() else m.hud.them_rect().get_center()
	var other: Node2D = m.world.actors.get(m._other())
	if m.hud.pointer.is_empty() and other != null and other.visible:
		at = m.world.on_screen(other, 90.0)
	var col := P.role_color(m._other())
	draw_arc(at, 40.0 + 70.0 * k, 0, TAU, 56, Color(P.PAPER_HI, 1.0 - k), 10.0, true)
	draw_arc(at, 40.0 + 70.0 * k, 0, TAU, 56, Color(col, 1.0 - k), 5.0, true)


func _draw_hush() -> void:
	var t := (_now() - _hush_at) / 1000.0
	var a := clampf(t / FADE, 0.0, 1.0) * clampf((_hush_length() + FADE - t) / FADE, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(P.INK, a))
	var mid := size / 2.0
	var tones := Mark.colors(str(code.get("by", m._other())), true)
	var xs := Mark.places(_hush_gaps)
	var at := HUSH
	for i in 3:
		if i > 0:
			at += float(_hush_gaps[i - 1]) / 1000.0
		var on := t - at
		if on < 0.0:
			continue
		var c := mid + Vector2((float(xs[i]) - 0.5) * 300.0, -40)
		draw_circle(c, 22.0, Color(tones[i], a), true, -1.0, true)
		if on < 1.6:
			draw_arc(c, 22.0 + on * 150.0, 0, TAU, 72, Color(tones[i], (1.0 - on / 1.6) * 0.8 * a), 4.0, true)
	var told := clampf((t - at - 1.2) / 0.8, 0.0, 1.0) * a
	draw_string(P.serif(), Vector2(0, mid.y + 110), _hush_words, HORIZONTAL_ALIGNMENT_CENTER, size.x, 46, Color(P.PAPER_HI, told))
