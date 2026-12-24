extends Control
## 双人戏的台子：满屏的一场，压在弹窗上头。这里是每一场都有的几样：开场的字（看完点一下，两个人都点了才开演）、
## 顶上那条「现在该谁干什么」、收发手上的每一下。一场一个文件（duo_note.gd……），规则都在服务端（server/src/duo*.ts）。
##
## 一场自己写：_full（换幕时服务器给的整份）、_msg（对方的一下）、_scene_draw、_press / _drag / _release（手指头）。
## 状态由 duo_ui.gd 喂进来；自己动的那一下先画上，不等回音。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const DuoSet := preload("res://scripts/duet/duo_set.gd")

signal said(body: Dictionary)          ## 要发给服务器的一下
signal cue(cue_name: String, db: float, pitch: float)
signal buzz(ms: int)
signal covered(on: bool)               ## 背后的实景搭好了（把街上的画面整个盖住了）/ 撤了

const INTRO_IN := 0.35
const FINISH_HOLD := 1.1               ## 演完了台子上再停多久才翻结算卡

var my_role := "qing"
var names: Dictionary = {}
var head := ""                         ## 事件的标题和那段字（开场那张纸上）
var text := ""
var season := ""                       ## 这会儿穿哪个季节的衣服（街上什么样这儿什么样）
var hint := ""                         ## 上一世演过的：开场那张纸底下多的一句，这回哪儿不一样（content/duo.yaml 的 again）
var again := false                     ## 上一世演过这一场（server/src/again.ts）
var solo := false                      ## 一个人过：对面是电脑，不是影子

var opened := false                    ## 开场的字看完了
var ready_by := {"qing": false, "mei": false}
var auto := {"qing": false, "mei": false}
var lead := "qing"
var got := false                       ## 收到过整份了
var ending := ""                       ## 怎么成的（服务器说演完了）
var over_t := -1.0

var _t := 0.0
var _open_t := -1.0
var _down := false
var back: DuoSet                       ## 背后的实景（还没搭好、机器扛不住时是空的，画平的）
var _set_todo: DuoSet


func _init(p_role: String, p_names: Dictionary, p_title: String, p_text: String) -> void:
	my_role = p_role
	names = p_names
	head = p_title
	text = p_text
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL


func other() -> String:
	return "mei" if my_role == "qing" else "qing"


func who(role: String) -> String:
	return str(names.get(role, P.ROLE_NAME.get(role, "TA")))


func _ready() -> void:
	if DuoSet.ok():
		_set_todo = _make_set()


func _exit_tree() -> void:
	if _set_todo != null:
		_set_todo.free()
		_set_todo = null


## 实景：人都在后台读齐了再搭。搭在自己后头，纸和字照旧画在上面
func _raise_set() -> void:
	if not DuoSet.ready_figs(_set_todo.shot.get("figs", [])):
		return
	back = _set_todo
	_set_todo = null
	back.show_behind_parent = true
	add_child(back)
	back.gave_up.connect(func() -> void:
		back.queue_free()
		back = null
		covered.emit(false))
	_set_up()
	covered.emit(true)


func _process(delta: float) -> void:
	if _set_todo != null:
		_raise_set()
	_t += delta
	if over_t >= 0.0:
		over_t += delta
	if opened:
		_scene_tick(delta)
	queue_redraw()


## 截图和测试：开场的字直接翻过去
func skip_intro() -> void:
	if not opened:
		_begin()


func _begin() -> void:
	opened = true
	_open_t = _t
	ready_by[my_role] = true
	said.emit({"hi": true})
	cue.emit("page", -4.0, 1.0)


# ----------------------------------------------------------------------
# 服务器来的
# ----------------------------------------------------------------------

func on_msg(d: Dictionary) -> void:
	if d.get("full") is Dictionary:
		var f: Dictionary = d.full
		lead = str(f.get("lead", lead))
		again = bool(f.get("again", again))
		for r in ["qing", "mei"]:
			ready_by[r] = bool(_dict(f.get("ready")).get(r, false))
			auto[r] = bool(_dict(f.get("auto")).get(r, false))
		got = true
		_full(f)
		return
	if d.has("hi"):
		ready_by[str(d.hi)] = true
		cue.emit("tap", -6.0, 1.1)
		return
	if d.has("over"):
		ending = str(d.over)
		over_t = 0.0
		_over(ending)
		return
	_msg(d)


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


## 两个人都看完开场的字了
func both_ready() -> bool:
	return opened and ready_by.qing and ready_by.mei


# ---- 一场自己写的几样 ----
## 背后的实景，没有就返回空
func _make_set() -> DuoSet:
	return null


## 实景搭好了：照眼下演到哪儿摆人
func _set_up() -> void:
	pass


func _full(_f: Dictionary) -> void:
	pass


func _msg(_d: Dictionary) -> void:
	pass


func _over(_how: String) -> void:
	pass


func _scene_tick(_delta: float) -> void:
	pass


func _scene_draw() -> void:
	pass


## 实景画不了的时候，平着画的那一份
func _draw_flat() -> void:
	pass


## 实景还没立起来：开场那张纸底下先是一片墨，别闪一下平面图又换成实景。纸都翻过去了还没好，就先照平的演
func _draw_wait() -> void:
	if _set_todo != null and not opened:
		draw_rect(Rect2(Vector2.ZERO, size), P.INK)
	else:
		_draw_flat()


func _press(_at: Vector2) -> void:
	pass


func _drag(_at: Vector2) -> void:
	pass


func _release(_at: Vector2) -> void:
	pass


# ----------------------------------------------------------------------
# 手指头：鼠标和触屏走同一条路（触屏自带模拟鼠标）
# ----------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			if not opened:
				_begin()
				return
			_down = true
			if both_ready() and ending == "":
				_press(event.position)
		elif _down:
			_down = false
			_release(event.position)
	elif event is InputEventMouseMotion and _down and ending == "":
		accept_event()
		_drag(event.position)


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not opened and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		_begin()


# ----------------------------------------------------------------------
# 画
# ----------------------------------------------------------------------

func _draw() -> void:
	_scene_draw()
	if not opened:
		_draw_intro(1.0)
	elif _t - _open_t < INTRO_IN:
		_draw_intro(1.0 - (_t - _open_t) / INTRO_IN)
	elif not both_ready():
		_banner("等%s看完……" % who(other()), P.INK, 0.5)


## 开场：台子压暗，当中一张纸，写着这是什么事；点一下往上抽走
func _draw_intro(k: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(P.INK, 0.55 * k))
	var born := ease(clampf(_t / INTRO_IN, 0.0, 1.0), 0.3)
	var w := minf(1120.0, size.x - 160.0)
	var f := P.font()
	var body := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, w - 128.0, P.FS_H).y
	var more := 0.0 if hint == "" else f.get_multiline_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, w - 128.0, P.FS_H).y + 34.0
	var h := 250.0 + body + more
	var rest := (size.y - h) / 2.0
	var at := Vector2((size.x - w) / 2.0, lerpf(size.y + 40.0, rest, born) - (1.0 - ease(k, 0.35)) * (rest + h + 60.0))
	Paper.sheet(get_canvas_item(), Rect2(at, Vector2(w, h)), P.PAPER_HI, P.INK, P.role_color(my_role), Vector2(9, 10), 4.0)
	draw_string(P.serif(), at + Vector2(64, 118), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 84, P.INK)
	draw_multiline_string(f, at + Vector2(64, 176 + f.get_ascent(P.FS_H) - 12.0), text, HORIZONTAL_ALIGNMENT_LEFT, w - 128.0, P.FS_H, -1, P.INK_MID)
	if hint != "":
		var y := at.y + 176.0 + body + 8.0
		draw_line(Vector2(at.x + 64.0, y), Vector2(at.x + 124.0, y), P.OVERLAP, 5.0)
		draw_multiline_string(f, Vector2(at.x + 64.0, y + 26.0 + f.get_ascent(P.FS_H) - 12.0), hint, HORIZONTAL_ALIGNMENT_LEFT, w - 128.0, P.FS_H, -1, P.OVERLAP)
	if not opened:
		var pulse := 0.55 + 0.45 * sin(_t * 3.4)
		Kit.text(self, at + Vector2(w - 64, h - 34), "点一下，开始", P.FS_LABEL, Color(P.role_color(my_role), pulse), true)


## 当中一条横幅
func _banner(s: String, bg: Color, y := 0.5, fs := P.FS_H) -> void:
	var f := P.display()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 90.0
	var r := Rect2(Vector2((size.x - w) / 2.0, size.y * y - 46.0), Vector2(w, 92.0))
	Paper.slab(get_canvas_item(), r, bg)
	draw_string(f, Vector2(r.position.x + 45.0, r.get_center().y + fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P.PAPER_HI)


## 一枚横印：转一点、砸下来。k 是砸了多久（秒）
func _seal(at: Vector2, s: String, color: Color, k: float, fs := 96, tilt := -0.09) -> void:
	if k < 0.0:
		return
	var z := 1.0 + 1.4 * pow(1.0 - clampf(k / 0.16, 0.0, 1.0), 2.0)
	var f := P.serif()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_set_transform(at, tilt, Vector2(z, z))
	var r := Rect2(Vector2(-w / 2.0 - 34.0, -fs * 0.72), Vector2(w + 68.0, fs * 1.36))
	Paper.fill(get_canvas_item(), Paper.outline(r, 6.0), Color(P.PAPER_HI, 0.94))
	Paper.stroke(get_canvas_item(), Paper.outline(r.grow(-5.0), 5.0), color, 7.0, true, 5.0)
	draw_string(f, Vector2(-w / 2.0, fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
	draw_set_transform(Vector2.ZERO)
