extends Control
## 投胎的头一屏「推门」（设计见 docs/BIRTH.md 第九节，规则在 server/src/birth.ts）。
## 夜里一条胡同，两扇一模一样的门，一人一扇，按住往里推。越富的门越沉：穷人家的门没锁，一推就开；头等那扇一个人推不动，
## 先开了门的那个人过来一起推。门缝里的光一节一节往上亮，到头等是先黑一下，再从门缝里炸出金的来。
## 两个人永远是低的那家先开，高的那家后开（沉的那扇一个人推不开）；同一等就一块儿开。
## 推开了镜头冲进去，看这家三眼、退出来看整间、盖章（birth_show.gd）；最后两家并排。
##
## 家境是服务器定死的，这一屏只是演出来：推多快推多慢都是那一家，没有快停在头等又滑下去的假动作。
## TA 在线就看得见 TA 真的在推（消息 41）；TA 没动静、或者是电脑，过一会儿替 TA 推。
## 只读快照 rolls[role].home。每一世只放一回；旧服务器不发 home 就不放。

signal closed

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Gate := preload("res://scripts/ui/birth_gate.gd")
const Show := preload("res://scripts/ui/birth_show.gd")

const NEED := [0.55, 1.0, 1.6, 2.4, 3.6]   ## 一等一等的门，按住多少秒推得开
const DARK := 2.35     ## 头等：推到这儿，光全灭
const BLAZE := 2.8     ## 再到这儿，金光炸出来
const HELP_FROM := 1.9 ## 一个人推，最多推到这儿（TA 那扇轻的还没开，就等 TA）
const TA_WAIT := 1.4   ## TA 没动静，我开始推以后过这么久替 TA 推
const IDLE := 9.0      ## 谁都不推，过这么久自己开
const SWING := 0.62    ## 门开到镜头冲进去

const RANKS := Show.RANKS

var rows: Array = []          ## home_strip.gd 的 of()：[{ who, color, home, fam }]，左边是我
var quick := false            ## 不是头一世：门轻一半，三眼只看一眼
var hold := Callable()        ## 还有别的卡盖在上面（头一回的「怎么玩」）：返回 true 就先不动
var gone := Callable()        ## 底下的投胎页已经翻走了（断线、退出）：返回 true 就跟着撤
var sound := Callable()       ## func(cue, db, pitch)
var tell := Callable()        ## func(on)：告诉 TA 我在推（net.gate）
var burst := Callable()       ## func(id, 静几秒) -> bool：头等自己的那句曲子
var _song := false            ## 那句曲子响了：锣鼓往后让 8 分贝（SOFTER）
const SOFTER := ["gate_gold", "gate_open_top", "gate_top"]
var gate: Gate
var show_: Show

var phase := "push"           ## push 推门 / swing 门开了镜头往里冲 / look 看这家 / both 两家并排
var _t := 0.0                 ## 进来多久
var _pt := 0.0                ## 这一段多久
var _held := [false, false]
var _push := [0.0, 0.0]       ## 推了多久
var _open := [false, false]
var _seen := [false, false]
var _step := [-1, -1]         ## 光亮到第几节
var _first := -1.0            ## 我头一回按下去是什么时候
var _ta_real := -99.0         ## TA 上一回真的来消息是什么时候
var _now := 0                 ## 正看着谁家
var _pop := [0.0, 0.0]
var _going := false
var _over: Control
var _moved := false


func setup(p_rows: Array, p_quick := false) -> void:
	rows = p_rows
	quick = p_quick


static func tier_of(home: Dictionary) -> int:
	return Show.tier_of(home)


static func gap_line(mine: Dictionary, theirs: Dictionary) -> String:
	return Show.gap_line(mine, theirs)


func need(i: int) -> float:
	return NEED[tier_of(rows[i].home)] * (0.6 if quick else 1.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	gate = Gate.new()
	add_child(gate)
	show_ = Show.new()
	show_.rows = rows
	show_.quick = quick
	add_child(show_)
	show_.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	show_.load_pics()
	_over = Control.new()
	_over.mouse_filter = MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	add_child(_over)
	_over.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for i in 2:
		gate.tint[i] = Show.TINT[0]


## 两家都看完了，摆在一块儿了
func settled() -> bool:
	return phase == "both" and _pt > 0.9


## TA 那边按住了、松开了（消息 41）
func ta_push(on: bool) -> void:
	_ta_real = _t
	_held[1] = on


func _gui_input(event: InputEvent) -> void:
	var press: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) or event is InputEventScreenTouch
	if not press:
		return
	accept_event()
	if not event.pressed:
		_me(false)
		return
	if _going:
		return
	match phase:
		"push":
			_me(true)
		"look":
			if _pt > 0.35 and show_.tap():
				_look_done()
		"both":
			if settled():
				_leave()
			else:
				_pt = maxf(_pt, 0.92)
				show_.t = maxf(show_.t, 1.6)


func _me(on: bool) -> void:
	if _held[0] == on:
		return
	_held[0] = on
	if on and _first < 0.0:
		_first = _t
	if tell.is_valid() and phase == "push":
		tell.call(on)
	if on and phase == "push":
		_cue("gate_push", -2.0, randf_range(0.94, 1.04))


func _leave() -> void:
	_going = true
	closed.emit()
	var tw := create_tween()
	tw.tween_property(self, "position:y", -size.y, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)


func _cue(name: String, db := 0.0, pitch := 1.0) -> void:
	if sound.is_valid():
		sound.call(name, db - (8.0 if _song and name in SOFTER else 0.0), pitch)


func _process(delta: float) -> void:
	if not _going and gone.is_valid() and gone.call():
		queue_free()
		return
	if hold.is_valid() and hold.call():
		return
	advance(minf(delta, 0.1))


## 往前走一步（单测、出图直接调）
func advance(delta: float) -> void:
	_t += delta
	_pt += delta
	match phase:
		"push":
			_do_push(delta)
		"swing":
			_do_swing(delta)
		"look":
			if _pt >= show_.length(_now):
				_look_done()
	show_.step(delta)
	for c in show_.cues:
		_cue(c[0], c[1], c[2])
	show_.cues.clear()
	if phase in ["push", "swing"]:
		gate.step(delta, 2.2 if phase == "push" else 9.0)
	_over.queue_redraw()


# ---------------------------------------------------------------- 推

func _do_push(delta: float) -> void:
	if _first < 0.0 and _t > IDLE:
		_first = _t
		_held[0] = true
	# TA：真人来过消息就听 TA 的，断了三秒没信、或者是电脑，替 TA 推
	if _first >= 0.0 and _t - _ta_real > 3.0 and _t - _first > TA_WAIT * (0.4 if quick else 1.0):
		_held[1] = true
	var near := -1
	for i in 2:
		if _open[i]:
			continue
		var other: bool = _open[1 - i]
		# 先开了门的那个人过来搭手：谁按住都算
		var on: bool = _held[i] or (other and (_held[0] or _held[1]))
		var most := _most(i)
		if on:
			_push[i] = minf(_push[i] + delta * (1.15 if other else 1.0), most)
			near = i if i == 0 or near < 0 else near
		elif _push[i] < _dark(i):  # 松了手往回弹一点；光灭了就停不住了
			_push[i] = maxf(0.0, _push[i] - delta * 0.7)
		else:
			_push[i] += delta
		_light(i, on, delta)
	for i in 2:
		if not _open[i] and _push[i] >= need(i):
			_open[i] = true
	if (_open[0] and not _seen[0]) or (_open[1] and not _seen[1]):
		_begin_swing()
		return
	var left := 0 if not _open[0] else 1
	if _open[0] or _open[1]:
		near = left  # 只剩一扇：两个人都到那扇跟前
	if near >= 0:
		var k := clampf(_push[near] / need(near), 0.0, 1.0)
		var close: Array = Gate.side(Gate.NEAR, near)
		var u := smoothstep(0.0, 1.0, 0.25 + 0.75 * k) * (1.0 if _open[1 - near] else 0.62)
		gate.cam_to = [Gate.WIDE[0].lerp(close[0], u), Gate.WIDE[1].lerp(close[1], u), lerpf(Gate.WIDE[2], close[2], u)]
	else:
		gate.cam_to = Gate.WIDE


## 一个人最多推到哪儿：我这扇比 TA 的沉，就得等 TA 那扇开了、人过来搭手
func _most(i: int) -> float:
	if _open[1 - i] or tier_of(rows[i].home) <= tier_of(rows[1 - i].home):
		return need(i) + 1.0
	return minf(need(i) * 0.9, HELP_FROM * (0.6 if quick else 1.0))


func _dark(i: int) -> float:
	return DARK * (0.6 if quick else 1.0) if tier_of(rows[i].home) == 4 else 1e9


## 门缝里的光：一节一节往上亮。末等到三等是一样的暗黄；二等推到一半亮一大截；头等先黑一下，再炸出金的来
func _light(i: int, on: bool, delta: float) -> void:
	var tier := tier_of(rows[i].home)
	var p: float = _push[i] / (0.6 if quick else 1.0)
	var s := -1
	if p > 0.12:
		s = 0
	if tier >= 3 and p > 1.0:
		s = 1
	if tier == 4 and p > DARK:
		s = 2
	if tier == 4 and p > BLAZE:
		s = 3
	if s > _step[i]:
		_step[i] = s
		match s:
			0: _cue("gate_glow", -8.0, 1.0)
			1:
				_cue("gate_glow", 0.0, 1.4983)
				_pop[i] = 1.0
			2:
				_cue("gate_hush", 0.0, 1.0)
				# 那句曲子当场掐掉投胎的配乐，黑多久它静多久，和金光一起砸下来
				if burst.is_valid() and not _song:
					_song = burst.call("rich", (BLAZE - DARK) * (0.6 if quick else 1.0) / (1.15 if _open[1 - i] else 1.0))
			3:
				_cue("gate_gold", 0.0, 1.0)
				_pop[i] = 1.0
				gate.shake = 1.0
				gate.flash = 0.55
				gate.flash_col = Show.TINT[4]
				_buzz(120)
	elif s < _step[i]:
		_step[i] = s
	_pop[i] = maxf(0.0, _pop[i] - delta * 2.4)
	gate.flash = maxf(0.0, gate.flash - delta * 1.6)
	var k := [0.0, 0.34, 0.86, 0.0, 1.35][s + 1] as float
	var col: Color = [Show.TINT[1], Show.TINT[1], Show.TINT[3], Show.TINT[3], Show.TINT[4]][s + 1]
	k *= clampf(p * 1.4, 0.3, 1.0) * (0.9 + 0.1 * sin(_t * 13.0 + i))
	gate.crack[i] = lerpf(gate.crack[i], k + _pop[i] * 0.6, 1.0 - exp(-delta * (40.0 if s == 2 else 14.0)))
	gate.glow[i] = 0.0
	gate.tint[i] = col
	# 门扇跟着手抖：推得越久越厉害
	var amp := (0.006 + 0.02 * clampf(_push[i] / need(i), 0.0, 1.0)) if on else 0.0
	if s == 2:
		amp = 0.0
	elif s == 3:
		amp = 0.05
	gate.jolt[i] = lerpf(gate.jolt[i], amp * (1.0 + 0.8 * sin(_t * 31.0)), 0.5)
	if s == 3:
		gate.shake = maxf(gate.shake, 0.55)


func _begin_swing() -> void:
	phase = "swing"
	_pt = 0.0
	_moved = false
	if tell.is_valid() and _held[0]:
		tell.call(false)
	_now = 0 if _open[0] and not _seen[0] else 1
	for i in 2:
		if _open[i] and not _seen[i]:
			gate.dress(i, tier_of(rows[i].home))
			gate.crack[i] = 0.0
	var tier := tier_of(rows[_now].home)
	_cue(["gate_open_yard", "gate_open_yard", "gate_open", "gate_open", "gate_open_top"][tier])
	_buzz(40 if tier < 4 else 200)
	gate.shake = 1.0 if tier == 4 else 0.25


func _do_swing(delta: float) -> void:
	var tier := tier_of(rows[_now].home)
	var stay := (0.75 if tier == 4 else 0.95) * (0.6 if quick else 1.0)  # 门开了先看一眼门后头站着谁，再冲进去
	for i in 2:
		if _open[i] and not _seen[i]:
			var ti := tier_of(rows[i].home)
			var fast := 7.0 if ti == 4 else 3.4
			gate.open[i] = lerpf(gate.open[i], 1.0, 1.0 - exp(-delta * fast))
			gate.jolt[i] = 0.0
			gate.tint[i] = Show.TINT[ti]
			gate.glow[i] = lerpf(gate.glow[i], [0.5, 0.55, 0.6, 0.75, 0.9][ti], 1.0 - exp(-delta * 8.0))
	if _pt < stay:
		gate.cam_to = Gate.side([Vector3(-2.75, 1.35, 5.2), Vector3(-2.75, 1.5, 0.0), 33.0], _now)
		gate.flash = maxf(0.0, gate.flash - delta * 1.6)
	else:
		if not _moved:
			_moved = true
			_cue("gate_rush", -3.0)
		gate.cam_to = Gate.side(Gate.IN, _now)
		gate.flash_col = Show.TINT[tier].lerp(Color.WHITE, 0.3)
		gate.flash = clampf((_pt - stay) / 0.42, 0.0, 1.0)
		if _pt > stay + 0.44:
			phase = "look"
			_pt = 0.0
			show_.look(_now)


func _look_done() -> void:
	_seen[_now] = true
	if _open[1 - _now] and not _seen[1 - _now]:  # 同一等一块儿开的：接着看 TA 家
		_now = 1 - _now
		_pt = 0.0
		show_.look(_now)
		return
	_pt = 0.0
	if _seen[0] and _seen[1]:
		phase = "both"
		show_.both()
		return
	show_.mode = ""
	show_.queue_redraw()
	phase = "push"
	gate.flash = 0.0
	gate.shake = 0.0
	gate.cut(Gate.WIDE)
	_first = _t - TA_WAIT  # 剩下那扇：TA 马上过来推
	if _held[0] and tell.is_valid():
		tell.call(true)


func _buzz(ms: int) -> void:
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)


# ---------------------------------------------------------------- 门上头的名字、底下那句话

func _draw_over() -> void:
	if phase != "push" and phase != "swing":
		return
	var ci := _over.get_canvas_item()
	var df := P.display()
	var a := clampf(_t / 0.4, 0.0, 1.0) * (1.0 if phase == "push" else clampf(1.0 - _pt / 0.2, 0.0, 1.0))
	if a <= 0.0:
		return
	for i in 2:
		var at := gate.lintel(i)
		var who := str(rows[i].who)
		var w := df.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x + 40.0
		var on: bool = _held[i] and not _open[i]
		var r := Rect2(at + Vector2(-w / 2.0, -66.0), Vector2(w, 58.0))
		Paper.sheet(ci, r, Color(rows[i].color, a), Color(P.INK, a), Color(0, 0, 0, 0), Vector2.ZERO, 3.0, i + 1.0)
		_over.draw_string(df, r.position + Vector2(20, 43), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(P.PAPER_HI, a))
		if on and not _open[1 - i]:
			_over.draw_string(df, r.position + Vector2(w + 12.0, 42), "在推", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(P.PAPER, a))
	if phase != "push":
		return
	# 底下一句：现在该干什么
	var line := ""
	var i := 0 if not _open[0] else 1
	if _open[0] != _open[1]:
		var heavy := tier_of(rows[i].home) == 4
		line = ("%s这扇门太沉。按住，两个人一起推" if heavy else "%s这扇还没开。按住，帮着推") % ("你" if i == 0 else str(rows[1].who))
	elif _held[0]:
		line = "推不动，等 TA 来搭把手" if _push[0] >= _most(0) - 0.01 else "用力"
	else:
		line = "两扇一样的门，后头是谁家还不知道。按住，往里推"
	var fs := 40
	var lw := df.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var r2 := Rect2(Vector2((size.x - lw) / 2.0 - 34.0, size.y - 138.0), Vector2(lw + 68.0, 78.0))
	Paper.sheet(ci, r2, Color(P.PAPER_HI, a), Color(P.INK, a), Color(P.INK, 0.3 * a), Vector2(6, 7), 3.0, 5.0)
	_over.draw_string(df, r2.position + Vector2(34, 54), line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(P.INK, a))
	# 按住的时候纸条底边那条线往前走
	var j := i if _open[0] != _open[1] else 0
	var k := clampf(_push[j] / need(j), 0.0, 1.0)
	if k > 0.0 and _step[j] < 2:
		Paper.slab(ci, Rect2(r2.position + Vector2(10, 66), Vector2((r2.size.x - 20.0) * minf(k, 0.94), 7)), Color(rows[j].color, a), 3.0)
