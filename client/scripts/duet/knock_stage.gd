extends Control
## 定暗号的那一场（docs/KNOCK.md 第三节）：上下压黑边，一块门板立在当中，两个三岁的孩子各在一面。
## 一个人敲三下，门板那边响三下；另一个照着敲回去。两行点对上了就叠印成一行，那是两个人的暗号。
## 点哪儿都行。这里只管画和收手指头：敲、发、响在 knock_ui.gd，像不像由服务器说了算（server/src/knock.ts）。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Mark := preload("res://scripts/duet/knock_mark.gd")

signal struck            ## 敲了一下
signal replay            ## 再听一遍
signal left              ## 先不敲了，或者看完了

const BAR := 112.0       ## 底下的黑边多高
const BAR_TOP := 138.0
const LANE := 620.0      ## 点落在多宽的一条上
const STRETCH := 900.0   ## 毫秒换成横坐标：前头宽后头窄，敲得再慢也落在条上
const BUMP := 0.16       ## 手在门板上停多久
const LISTEN := 1.6      ## 听见了，手拢着耳朵这么久
## 底图（tools/art/knock.gd）：都在听、左边的手敲上去了、右边的手敲上去了
## 三张整屏的底图，摆出来才读、收了就还：写成 preload 的话，从开游戏到关游戏一直占着二十来兆显存
var pics := {
	"rest": load("res://art/keyart/knock_rest.jpg") as Texture2D,
	"qing": load("res://art/keyart/knock_qing.jpg") as Texture2D,
	"mei": load("res://art/keyart/knock_mei.jpg") as Texture2D,
}
const FUSE := 0.7        ## 两行叠成一行
const CODE_HOLD := 7.0   ## 定下来以后不点也会自己收

var me := "qing"
var names: Dictionary = {}
var way := "board"       ## door 对门的门板 / board 头一回碰上那家早点铺的门板
var step := "open"       ## open 还没人起头 / mine 我起了头等 TA / learn 该我照着敲 / code 定下了
var gaps: Array = []     ## 起头的那段，定下来以后就是暗号
var by := ""             ## 谁起的头
var again := false       ## 和上一世那段一样
var same := true         ## 学得像不像
var away := false        ## TA 这会儿不在

var _t := 0.0
var _since := 0.0        ## 这一步过了多久
var _marks := {"qing": [], "mei": []}  ## 各人这一回敲在哪几毫秒上
var _hit := {"qing": -9.0, "mei": -9.0}
var _miss := false
var _off: Array = []       ## 没敲像的那一回：淡淡地留着，看得见差在哪一下
var _shade := GradientTexture2D.new()  ## 底下那行点后头垫的暗
var _buttons: HBoxContainer
var _again_btn: Button
var _leave_btn: Button


func _init(p_me: String, p_names: Dictionary, p_way: String) -> void:
	me = p_me
	names = p_names
	way = p_way
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	set_meta("ground", "ink")
	theme = Kit.theme()
	var g := Gradient.new()
	g.set_color(0, Color(P.INK, 0.0))
	g.set_color(1, Color(P.INK, 0.86))
	_shade.gradient = g
	_shade.fill_to = Vector2(0, 1)
	_buttons = HBoxContainer.new()
	_buttons.add_theme_constant_override("separation", P.SP_M)
	_buttons.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_buttons.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_buttons.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_buttons)
	_again_btn = Kit.button(_buttons, "再听一遍", func(): replay.emit())
	_leave_btn = Kit.button(_buttons, "先不敲", func(): left.emit())
	for b in [_again_btn, _leave_btn]:
		Kit.make_quiet(b)
		b.focus_mode = Control.FOCUS_NONE
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
	_again_btn.visible = false


func _ready() -> void:
	var side := Kit.safe_sides(self)
	_buttons.offset_right = -P.SP_L - side.y
	_buttons.offset_bottom = -P.SP_M


func _other() -> String:
	return Mark.other(me)


func _their() -> String:
	return str(names.get(_other(), "TA"))


func go(next: String) -> void:
	step = next
	_since = 0.0
	_again_btn.visible = step == "learn"
	_leave_btn.text = "记住了" if step == "code" else ("先这样" if step == "mine" and away else "先不敲")


## 起头的那段有了：我起的就等 TA，TA 起的就该我照着敲
func set_lead(role: String, p_gaps: Array) -> void:
	by = role
	gaps = p_gaps
	_miss = false
	if role == me:
		go("mine")
	else:
		go("learn")


func set_miss(role: String) -> void:
	_miss = true
	_since = 0.0
	_off = _marks[role]
	_marks[role] = []


func set_code(p_by: String, p_gaps: Array, p_same: bool, p_again: bool) -> void:
	by = p_by
	gaps = p_gaps
	same = p_same
	again = p_again
	go("code")


## 谁敲了第几下（我的手一落就画，TA 的响起来才画）
func beat(role: String, i: int, offset_ms: float) -> void:
	if i == 0:
		_marks[role] = []
	_marks[role].append(offset_ms)
	_hit[role] = _t


func clear(role: String) -> void:
	_marks[role] = []


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if step == "code":
			if _since > 1.2:
				left.emit()
		else:
			struck.emit()


func _process(delta: float) -> void:
	_t += delta
	_since += delta
	if step == "code" and _since > CODE_HOLD:
		left.emit()
	queue_redraw()


func headline() -> String:
	match step:
		"code":
			return "三下暗号"
		"learn":
			return "不大像，再来一回。" if _miss else "%s敲了三下。" % _their()
		"mine":
			return "TA 没敲对，再听听。" if _miss else "听听那边。"
	return ("门板那边是%s。" if way == "door" else "早点铺的门板后头，是%s。") % _their()


func note() -> String:
	match step:
		"code":
			if again:
				return "这段，好像在哪儿敲过。"
			return "没跟第三个人说过。往后隔着门，隔着墙，这么敲的，就是 TA。" if same else "敲得不大一样，也算。往后隔着门，隔着墙，这么敲的，就是 TA。"
		"learn":
			return "照着 TA 的快慢，敲回去。点哪儿都行。"
		"mine":
			return "%s这会儿不在。TA 回来，头一样听见的就是这三下。" % _their() if away else "%s正学着呢。想换个快慢，就再敲三下。" % _their()
	return "敲三下，快慢随你。TA 会照着敲回来，那就是你们俩的暗号。"


func _x(ms: float) -> float:
	return (1.0 - exp(-ms / STRETCH)) * LANE - LANE / 2.0


func _draw() -> void:
	var inn := clampf(_t / 0.35, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(P.INK, inn))
	_picture(inn)
	var top := BAR_TOP * ease(inn, 0.4)
	draw_rect(Rect2(0, 0, size.x, top), P.INK)
	draw_rect(Rect2(0, size.y - BAR, size.x, BAR), P.INK)
	draw_texture_rect(_shade, Rect2(0, size.y - BAR - 300.0, size.x, 300.0), false, Color(1, 1, 1, inn))
	var mid := size.x / 2.0
	_line(Vector2(mid, 96), headline(), P.serif(), P.FS_HERO + (14 if step == "code" else 0), P.PAPER_HI, inn)
	_line(Vector2(mid, size.y - BAR + 70.0), note(), P.font(), P.FS_BODY, P.PAPER, inn)
	_waves(inn)
	_lanes(Vector2(mid, size.y - BAR - 84.0), inn)


func _line(at: Vector2, s: String, f: Font, fs: int, col: Color, a: float) -> void:
	draw_string(f, Vector2(at.x - size.x / 2.0, at.y), s, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color(col, col.a * a))


## 门板两边的两个孩子：左半张、右半张各换各的。谁敲，谁的手就上去一下；右边那个听见了拿手拢着耳朵
func _picture(a: float) -> void:
	var tex: Vector2 = pics.rest.get_size()
	var k := maxf(size.x / tex.x, size.y / tex.y)
	var full := tex * k
	var at := (size - full) / 2.0
	var heard := _t - float(_hit.qing) < LISTEN and _t - float(_hit.mei) > LISTEN
	var left_pic: Texture2D = pics.qing if _t - float(_hit.qing) < BUMP else pics.rest
	var right_pic: Texture2D = pics.mei if _t - float(_hit.mei) < BUMP else (pics.qing if heard else pics.rest)
	for h in [[left_pic, 0.0], [right_pic, 0.5]]:
		draw_texture_rect_region(h[0], Rect2(at + Vector2(full.x * h[1], 0), full * Vector2(0.5, 1.0)),
			Rect2(tex.x * h[1], 0, tex.x * 0.5, tex.y), Color(1, 1, 1, a))


## 每一下从门板上荡开几圈，穿到那一边去
func _waves(a: float) -> void:
	for role in Mark.ROLES:
		var age := _t - float(_hit[role])
		for n in 3:
			var w := age - n * 0.09
			if w > 0.0 and w < 0.7:
				draw_arc(Vector2(size.x / 2.0 + (-34.0 if role == "qing" else 34.0), size.y * 0.36), 20.0 + w * 520.0, 0, TAU, 72,
					Color(P.hot(role), (1.0 - w / 0.7) * 0.9 * a), 7.0 - n * 1.6, true)


## 底下两行点：上头是起头的那个人，下头是照着敲的那个人。定下来以后两行合成一行
func _lanes(at: Vector2, a: float) -> void:
	var first := by if by != "" else me
	if step == "code":
		var k := ease(clampf(_since / FUSE, 0.0, 1.0), 0.35)
		var gap := 30.0 * (1.0 - k)
		var solo := Mark.colors(by, true)
		if k < 1.0:
			for role in Mark.ROLES:
				Mark.draw(self, at + Vector2(0, -gap if role == by else gap), 300.0, 24.0, gaps, [P.hot(role), P.hot(role), P.hot(role)], a * 0.85)
		else:
			var ring := clampf((_since - FUSE) / 0.6, 0.0, 1.0)
			for i in 3:
				var c := at + Vector2((float(Mark.places(gaps)[i]) - 0.5) * 300.0, 0)
				draw_arc(c, 28.0 + ring * 46.0, 0, TAU, 48, Color(P.LAMP, (1.0 - ring) * a), 5.0, true)
			Mark.draw(self, at, 300.0, 28.0, gaps, solo, a)
		return
	for role in [first, Mark.other(first)]:
		var y := at.y + (-26.0 if role == first else 26.0)
		draw_line(Vector2(at.x - LANE / 2.0 - 30.0, y), Vector2(at.x + LANE / 2.0, y), Color(P.PAPER, 0.28 * a), 2.0)
		var marks: Array = _marks[role]
		if marks.is_empty() and role == by and gaps.size() == 2:
			for ms in [0.0, gaps[0], gaps[0] + gaps[1]]:  # 起头的那段一直留着，照着敲的时候看得见
				draw_arc(Vector2(at.x + _x(ms), y), 17.0, 0, TAU, 40, Color(P.hot(role), 0.75 * a), 4.0, true)
		if marks.is_empty() and role != by and _miss:
			for ms in _off:
				draw_circle(Vector2(at.x + _x(float(ms)), y), 15.0, Color(P.hot(role), 0.38 * a), true, -1.0, true)
		for ms in marks:
			draw_circle(Vector2(at.x + _x(float(ms)), y), 19.0, Color(P.hot(role), a), true, -1.0, true)
