extends Control
## 一生回放：结局时把人生长卷从头放一遍，和结局曲一样长（一分钟出头），点一下就跳过。
##
## 三样东西各管各的：
##   - 纸（ui/life_scroll.gd）：只知道「笔尖走到哪儿了」，自己决定哪些印上去了、刚印上去那一下怎么弹；
##   - 时间表（ui/life_replay_timeline.gd）：第几秒笔尖在哪儿，照着结局曲的五段和拍子排，纯计算；
##   - 这里（放映）：拿着钟，推镜头，在纸外面的黑边上写年份和刚亮起来的共同回忆，最后拉远成一张片尾。
## 钟跟着结局曲走：声音那边（audio/main_observer.gd）每帧把曲子放到第几秒写进 music_pos，
## 这里只往它那儿靠；没有声音（静音、单测、出图）就自己走。两边互相不认识，只认这两个属性。

signal closed(at: float)  ## 放完了被点掉，或者中途跳过。at：下面那张能拖的长卷该停在哪儿（横向，像素）

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const LifeScroll := preload("res://scripts/ui/life_scroll.gd")
const LifeTime := preload("res://scripts/ui/life_time.gd")
const Timeline := preload("res://scripts/ui/life_replay_timeline.gd")

enum { WAIT, PLAY, DONE }

const BAND_TOP := -500.0    ## 纸的上沿在屏幕竖向正中往上多少（和 main.gd 长卷页摆的一样，放完换过去不跳）
const FOLLOW := 0.62        ## 笔尖停在屏幕横向的这个位置：走过的路露得多，前面留一截白
const CAM_RATE := 5.0       ## 镜头追笔尖有多紧（越大越紧）
const WAIT_MUSIC := 2.0     ## 等结局曲起头最多等这么久（上一首要先淡出去，一秒多），等不到就自己走
const SIDE := 80.0          ## 黑边上的字离屏幕左右多远（再加刘海）
const RIBBON_MAX := 0.4     ## 片尾那条长卷最多缩到这么大（短的人生不用缩那么小）
const ERA_HOLD := 2.8       ## 一件年代大事在黑边上留多久
const TRAIL := 3            ## 黑边上同时留几段共同回忆（新的在右，旧的往左淡出去）

var scroll: Control           ## 正在放的那张纸
var timeline: RefCounted      ## 时间表
var t := 0.0                  ## 放到第几秒
var state := WAIT
var music_pos := -1.0         ## 声音那边写：结局曲放到第几秒，没在放是负数
var music_serial := 0         ## 加一 = 请声音那边把结局曲从头放（进场时加）

var _over: Control            ## 盖在纸上面的那一层：黑边上的字、片尾
var _cam := 0.0
var _wait := 0.0
var _done_for := 0.0
var _closing := false
var _full_drawn := false      ## 拉远以后整张纸画过一遍了（之后只挪不重画）
var _events: Array = []       ## [{ t, kind: "memory" | "era", text, vivid }]，按 t 排
var _decades: Array = []      ## 内容表里的年代：[{ from, name }]
var _born := 0                ## 出生那一年；0 = 不知道，黑边上只写岁数
var _final_age := 0
var _names := {}
var _sides := Vector2.ZERO


## 跟相片上印的同一年。老存档没有就是 0
static func born_year(life: Dictionary, content: Dictionary) -> int:
	return LifeTime.born_year(life, content)


## 第 turn 个日子（带小数）是几岁：两个日子之间匀着长，老年五年一天也是一岁一岁地跳
static func age_at(turn: float) -> int:
	var i := int(floor(maxf(turn, 0.0)))
	var a := float(LifeTime.at(i).age)
	var b := float(LifeTime.at(i + 1).age)
	return int(floor(lerpf(a, b, turn - float(i)) + 0.0001))


func setup(life: Dictionary, content: Dictionary, p_names: Dictionary, sides := Vector2.ZERO) -> void:
	_names = p_names
	_sides = sides
	scroll = LifeScroll.new()
	scroll.setup(life, content, p_names)
	timeline = Timeline.make(scroll.anchors(), scroll.custom_minimum_size.x)
	scroll.clock = timeline.time_at
	scroll.tail_at = timeline.tail
	scroll.pen = timeline.x_at(0.0)
	_born = born_year(life, content)
	var eras: Variant = content.get("eras")
	_decades = eras.decades if eras is Dictionary and eras.get("decades") is Array else []
	# 走到几岁为止：两个人都走了就是后走的那个，不然是最后一个日子
	var model: Dictionary = scroll.model
	_final_age = int(LifeTime.at(int(model.last)).age)
	if model.deaths.size() == 2:
		_final_age = maxi(int(model.deaths.qing.age), int(model.deaths.mei.age))
	_events = events(scroll, timeline)


## 黑边上要写的事，按时间排：共同回忆（纸上的小点、同路那一站留下的）和年代大事
static func events(p_scroll: Control, p_timeline: RefCounted) -> Array:
	var out: Array = []
	var model: Dictionary = p_scroll.model
	for m in model.memories:
		out.append({"t": p_timeline.time_at(p_scroll.x_of(float(m.turn) + 0.5)) + 0.3, "kind": "memory", "text": str(m.title), "vivid": bool(m.vivid)})
	var marks: Array = p_scroll.anchors()
	for i in model.stations.size():
		var st: Dictionary = model.stations[i]
		if str(st.memory) != "":
			out.append({"t": p_timeline.time_at(float(marks[i + 1].x)) + 0.45, "kind": "memory", "text": str(st.memory), "vivid": bool(st.vivid)})
	for it in model.get("eras", []):
		out.append({"t": p_timeline.time_at(p_scroll.x_of(float(it.turn) + 0.5)), "kind": "era", "text": str(it.line).trim_prefix("年代 · "), "vivid": true})
	out.sort_custom(func(a, b): return float(a.t) < float(b.t))
	return out


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var clip := Control.new()
	clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clip)
	if scroll != null:
		clip.add_child(scroll)
	_over = Control.new()
	_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	add_child(_over)
	music_serial += 1
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.4)
	resized.connect(func(): show_at(t))
	show_at(0.0)


## 不等结局曲，自己从头走（出图、没有声音的地方）
func free_run() -> void:
	state = PLAY
	t = 0.0


func _process(delta: float) -> void:
	if scroll == null or _closing:
		return
	match state:
		WAIT:
			# 结局曲刚起头就跟上；它迟迟不来（静音了、没有声音设备）就自己走
			_wait += delta
			if music_pos >= 0.0 and music_pos < 2.0:
				t = music_pos
				state = PLAY
			elif _wait >= WAIT_MUSIC:
				state = PLAY
			_apply(true, delta)
		PLAY:
			t += delta
			if music_pos >= 0.0:
				var err := music_pos - t
				# 差得不多就慢慢靠过去；差远了（切到后台回来）直接对上
				t = music_pos if absf(err) > 0.5 else t + err * minf(1.0, delta * 4.0)
			if t >= Timeline.LENGTH:
				t = Timeline.LENGTH
				state = DONE
			_apply(false, delta)
		DONE:
			if _done_for < 4.0:
				_done_for += delta
				_over.queue_redraw()


## 直接摆到第 sec 秒的样子（出图、单测；镜头不追，直接到位）
func show_at(sec: float) -> void:
	t = clampf(sec, 0.0, Timeline.LENGTH)
	if scroll != null and is_inside_tree():
		_apply(true, 0.0)


func _gui_input(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed):
		accept_event()
		close()


## 收起来：告诉外面长卷该停在哪儿，自己淡掉
func close() -> void:
	if _closing:
		return
	_closing = true
	var far := maxf(0.0, scroll.custom_minimum_size.x - size.x)
	closed.emit(far if state == DONE or Timeline.pull_at(t) > 0.0 else clampf(_cam, 0.0, far))
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.35)
	tw.tween_callback(queue_free)


# ----------------------------------------------------------------------
# 镜头
# ----------------------------------------------------------------------

## 片尾那条长卷缩到多大
func _ribbon_scale() -> float:
	var total: float = scroll.custom_minimum_size.x
	return minf(RIBBON_MAX, (size.x - 2.0 * (SIDE + maxf(_sides.x, _sides.y))) / maxf(1.0, total))


## 片尾那条长卷摆在哪儿：横竖都居中
func _ribbon_rect() -> Rect2:
	var k := _ribbon_scale()
	var sz := Vector2(scroll.custom_minimum_size.x, LifeScroll.HEIGHT) * k
	return Rect2((size - sz) * 0.5, sz)


func _apply(snap_cam: bool, delta: float) -> void:
	var w := size.x
	var total: float = scroll.custom_minimum_size.x
	var pen: float = timeline.x_at(t)
	scroll.pen = pen
	scroll.now = t
	scroll.pulse = Timeline.pulse_at(t) if t < Timeline.BODY else 0.0
	var target := clampf(pen - w * FOLLOW, 0.0, maxf(0.0, total - w))
	_cam = target if snap_cam else lerpf(_cam, target, 1.0 - exp(-delta * CAM_RATE))
	var near := Vector2(-_cam, size.y * 0.5 + BAND_TOP)
	var e := Timeline.pull_at(t)
	if e <= 0.0:
		scroll.scale = Vector2.ONE
		scroll.position = near
		scroll.window = Vector2(_cam, _cam + w)
		scroll.queue_redraw()
		_full_drawn = false
	else:
		# 按倍数匀着缩（不是按大小匀着缩），看着才是一口气拉远的
		var k_end := _ribbon_scale()
		var k := pow(k_end, e)
		var u := (k - 1.0) / (k_end - 1.0) if k_end < 0.999 else e
		scroll.scale = Vector2(k, k)
		scroll.position = near.lerp(_ribbon_rect().position, u)
		# 拉远以后纸上不再变了：整张画一遍，后面只挪不重画
		if not _full_drawn or snap_cam:
			scroll.window = Vector2(-INF, INF)
			scroll.queue_redraw()
			_full_drawn = true
	queue_redraw()
	_over.queue_redraw()


# ----------------------------------------------------------------------
# 画：底下一层墨，纸外面黑边上的字，片尾
# ----------------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), P.INK)


func _text(f: Font, pos: Vector2, text: String, fs: int, color: Color, align := -1) -> float:
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x := pos.x - (tw * 0.5 if align == 0 else (tw if align > 0 else 0.0))
	_over.draw_string(f, Vector2(x, pos.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
	return tw


func _draw_over() -> void:
	if scroll == null:
		return
	var f := P.font()
	var strip := 1.0 - LifeScroll.fade(t, 0.6, Timeline.PULL.x - 0.8)
	if strip > 0.0:
		_draw_strip(f, strip)
	var card := LifeScroll.fade(t, 1.2, Timeline.PULL.y - 0.6)
	if card > 0.0:
		_draw_card(f, card)
	# 头几秒告诉人能跳过；放完了告诉人点一下接着看（留一会儿再出来，片尾先干干净净停一下）
	var skip := (1.0 - LifeScroll.fade(t, 1.0, 4.0)) * 0.4
	if state != DONE and skip > 0.0:
		_text(f, Vector2(size.x - _sides.y - SIDE, size.y * 0.5 + BAND_TOP - 10.0), "点一下跳过", 22, Color(P.PAPER, skip), 1)
	if state == DONE:
		_text(f, Vector2(size.x * 0.5, size.y - 44.0), "点一下，接着看", 24, Color(P.PAPER, 0.45 * LifeScroll.fade(_done_for, 0.8, 1.5)), 0)


## 这一年叫什么年代（内容表的 eras.decades：最后一个不晚于这一年的）
func _decade(year: int) -> String:
	var out := ""
	for d in _decades:
		if d is Dictionary and int(d.get("from", 0)) <= year:
			out = str(d.get("name", ""))
	return out


## 纸下面那条黑边：左边是哪一年、几岁、什么年代（刚出的年代大事跟在后面），右边是刚亮起来的共同回忆
func _draw_strip(f: Font, alpha: float) -> void:
	var band_bottom := size.y * 0.5 + BAND_TOP + LifeScroll.HEIGHT
	var base := (band_bottom + size.y) * 0.5 + 24.0
	var x := _sides.x + SIDE
	var age := mini(age_at(scroll.turn_of(maxf(scroll.pen, LifeScroll.LEFT))), _final_age)
	if _born > 0:
		x += _text(P.num(), Vector2(x, base), str(_born + age), 84, Color(P.PAPER, alpha)) + 26.0
	x += _text(P.serif(), Vector2(x, base), "%d 岁" % age, 72 if _born <= 0 else 36, Color(P.PAPER, (1.0 if _born <= 0 else 0.8) * alpha)) + 22.0
	var decade := _decade(_born + age) if _born > 0 else ""
	if decade != "":
		x += _text(f, Vector2(x, base), "· " + decade, 30, Color(P.PAPER, 0.5 * alpha)) + 18.0
	# 年代大事：最近的那一件，留 ERA_HOLD 秒
	for i in range(_events.size() - 1, -1, -1):
		var ev: Dictionary = _events[i]
		if str(ev.kind) != "era" or float(ev.t) > t:
			continue
		var a := LifeScroll.fade(t - float(ev.t), 0.3) * (1.0 - LifeScroll.fade(t - float(ev.t), 0.5, ERA_HOLD))
		if a > 0.0:
			_text(f, Vector2(x + (1.0 - a) * 10.0, base), "· " + str(ev.text), 30, Color(P.PAPER, 0.95 * a * alpha))
		break
	# 共同回忆：新的从右边进来，旧的往左让，越旧越淡
	var shown: Array = []
	for i in range(_events.size() - 1, -1, -1):
		var ev: Dictionary = _events[i]
		if str(ev.kind) == "memory" and float(ev.t) <= t:
			shown.append(ev)
			if shown.size() > TRAIL:
				break
	if shown.is_empty():
		return
	var enter := LifeScroll.fade(t - float(shown[0].t), 0.4)
	enter = 1.0 - pow(1.0 - enter, 3.0)
	var right := size.x - _sides.y - SIDE
	var gap := 34.0
	f = P.serif()
	var first_w := f.get_string_size("「%s」" % str(shown[0].text), HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	var cursor := right + (1.0 - enter) * (first_w + gap)
	for k in shown.size():
		var label := "「%s」" % str(shown[k].text)
		var rank := float(k) - (1.0 - enter) if k > 0 else 0.0  # 新的还没进完，旧的就还没让到位
		var a := enter if k == 0 else clampf(lerpf(0.5, 0.0, (rank - 1.0) / float(TRAIL - 1)) if rank >= 1.0 else lerpf(1.0, 0.5, rank), 0.0, 1.0)
		if not bool(shown[k].vivid):
			a *= 0.6  # 褪了色的回忆，字也淡一点
		var tw := _text(f, Vector2(cursor, base - 8.0), label, 40, Color(P.PAPER, a * alpha), 1)
		cursor -= tw + gap
		if cursor < x + 40.0:
			break  # 别压到左边的年份上


## 片尾：整张长卷缩成一条，上面是这一生叫什么、谁和谁，下面是从哪年到哪年
func _draw_card(f: Font, alpha: float) -> void:
	var r := _ribbon_rect()
	var cx := size.x * 0.5
	var model: Dictionary = scroll.model
	var title := str(model.pair.title) if not model.pair.is_empty() else "人生长卷"
	var half := P.serif().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 128).x * 0.5
	Paper.marker(_over.get_canvas_item(), Rect2(cx - half, r.position.y - 166.0, half * alpha, 26.0), Color(P.QING, alpha), 1.0)
	Paper.marker(_over.get_canvas_item(), Rect2(cx, r.position.y - 166.0, half * alpha, 26.0), Color(P.MEI, alpha), 4.0)
	_text(P.serif(), Vector2(cx, r.position.y - 150.0), title, 128, Color(P.PAPER, alpha), 0)
	# 两个人的名字：各自的颜色（在墨底上提亮一点）
	var nq := str(_names.get("qing", P.ROLE_NAME.qing))
	var nm := str(_names.get("mei", P.ROLE_NAME.mei))
	var wq := f.get_string_size(nq, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	var wa := f.get_string_size("和", HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	var wm := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	var nx := cx - (wq + wa + wm + 36.0) * 0.5
	var ny := r.position.y - 56.0
	_text(f, Vector2(nx, ny), nq, 44, Color(P.QING.lightened(0.25), alpha))
	_text(f, Vector2(nx + wq + 18.0, ny), "和", 34, Color(P.PAPER, 0.6 * alpha))
	_text(f, Vector2(nx + wq + wa + 36.0, ny), nm, 44, Color(P.MEI.lightened(0.2), alpha))
	var span := "%d — %d" % [_born, _born + _final_age] if _born > 0 else "3 岁 — %d 岁" % _final_age
	_text(P.display(), Vector2(cx, r.end.y + 112.0), span, 64, Color(P.PAPER, alpha), 0)
	var c: Dictionary = model.counts
	_text(f, Vector2(cx, r.end.y + 170.0), "%d 个被记住的日子 · 搭伴 %d 回 · %d 段共同回忆" % [int(c.days), int(c.together), int(c.memories)], 28, Color(P.PAPER, 0.6 * alpha), 0)
	_text(f, Vector2(_sides.x + SIDE, size.y - 44.0), "同岁 · 河畔里", 26, Color(P.PAPER, 0.45 * alpha))
