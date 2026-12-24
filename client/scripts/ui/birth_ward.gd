extends Control
## 产房（docs/KNOCK.md 第二节）：这一辈子的头一屏。先是全黑，听见隔壁小床敲了三下；你敲回去，敲一下，屋里亮一点；
## 三下敲完，看见两张小床挨着。然后各家抱走各家的，接着才是投胎那一页的「推门」。
## 没有说明文字，也没有按钮：黑里听见有人敲，人自己就会敲回去。这一下就是整个游戏的规矩。
##
## 只管画和收手指头。敲、发、响在 duet/knock_ui.gd；底图是 tools/art/ward.gd 拍的，左右各取半张，照着敲的拍子换。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Mark := preload("res://scripts/duet/knock_mark.gd")
## 三张整屏的底图，摆出来才读、收了就还：写成 preload 的话，从开游戏到关游戏一直占着二十来兆显存
var pics := {
	"rest": load("res://art/keyart/ward_rest.jpg") as Texture2D,
	"qing": load("res://art/keyart/ward_qing.jpg") as Texture2D,
	"mei": load("res://art/keyart/ward_mei.jpg") as Texture2D,
}

signal struck
signal hear        ## 该放隔壁那三下了
signal closed

const FIRST := 2.4       ## 黑多久才听见头一下
const GLOW := 0.7        ## 敲一下，那半边亮一下
const BUMP := 0.22       ## 小拳头举多久
const LEVELS := [0.17, 0.36, 0.62, 1.0]  ## 我敲了几下，屋里多亮
const IDLE_HINT := 7.0
const NUDGE := 1.8       ## 敲了一两下停住这么久：说一声还差几下
const GIVE_UP := 40.0    ## 一直不敲（手机放下了）：自己亮起来往下走
const LOOK := 5.2        ## 灯亮了看多久
const OUT := 0.9

var me := "qing"
var place := ""          ## 「1986 年，春天，产房」那一行
var echo := false        ## 隔壁敲的是上一世那段
var has_other := true    ## 隔壁有没有人敲

var step := "dark"       ## dark 黑着听 / answer 该我敲 / light 亮了 / out 收
var mine := 0            ## 我敲了几下
var _t := 0.0
var _since := 0.0
var _hit := {"qing": -9.0, "mei": -9.0}
var _level := 0.05
var _called := false
var _skip: Button


func _init(p_me: String, p_place: String) -> void:
	me = p_me
	place = p_place
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_meta("ground", "ink")
	theme = Kit.theme()
	_skip = Kit.button(self, "跳过", func(): _go("out"))
	Kit.make_quiet(_skip)
	_skip.autowrap_mode = TextServer.AUTOWRAP_OFF
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.modulate.a = 0.0


func _ready() -> void:
	_skip.reset_size()
	_skip.position = Vector2(size.x - _skip.size.x - P.SP_M - Kit.safe_sides(self).y, P.SP_M)


func _go(next: String) -> void:
	step = next
	_since = 0.0


## 隔壁那三下放完了（或者隔壁还空着）：该我了
func your_turn() -> void:
	if step == "dark":
		_go("answer")


## 谁的小拳头落了一下。我的每一下，屋里亮一格
func beat(role: String, i: int) -> void:
	_hit[role] = _t
	if role == me:
		mine = maxi(mine, i + 1)
		if step == "dark":
			_go("answer")
		if i == 2:
			_go("light")


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if step == "light" and _since > 1.6:
			_go("out")
		elif step in ["dark", "answer"]:
			struck.emit()


func _process(delta: float) -> void:
	_t += delta
	_since += delta
	_skip.modulate.a = clampf((_t - 3.0) / 0.6, 0.0, 0.75) if step != "out" else 0.0
	_level = lerpf(_level, LEVELS[mine if step in ["dark", "answer"] else 3], 1.0 - exp(-delta * 4.0))
	match step:
		"dark":
			if not _called and _t > FIRST:
				_called = true
				if has_other:
					hear.emit()
				else:
					your_turn()
		"answer":
			if _since > GIVE_UP:
				_go("light")
		"light":
			if _since > LOOK:
				_go("out")
		"out":
			if _since > OUT:
				set_process(false)
				closed.emit()
	queue_redraw()


func words() -> Array:
	match step:
		"answer":
			if not has_other and mine == 0:
				return ["隔壁那张小床，还没动静。", "你先敲三下，TA 一来就听见。"]
			if mine > 0:
				return [["还差两下。", "还差一下。"][mine - 1] if mine < 3 and _t - float(_hit[me]) > NUDGE else "", ""]
			return ["隔壁小床，有人敲了三下。" if not echo else "隔壁敲了三下。这段，好像在哪儿敲过。", "点哪儿都行，敲三下。" if _since > IDLE_HINT else "你也敲三下。"]
		"light":
			return ["同一座城，同一年，同一间产房。", "你们俩头一回说话，就是这三下。"]
	return ["", ""]


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#05060b"))
	var fade := 1.0 - (clampf(_since / OUT, 0.0, 1.0) if step == "out" else 0.0)
	var tex: Vector2 = pics.rest.get_size()
	var k := maxf(size.x / tex.x, size.y / tex.y) * (1.0 + 0.035 * clampf(_t / 24.0, 0.0, 1.0))  # 一直慢慢往里推
	var full := tex * k
	var at := (size - full) / 2.0
	var glow := clampf(1.0 - (_t - maxf(_hit.qing, _hit.mei)) / GLOW, 0.0, 1.0)  # 谁敲都是满屋亮一下：两半张亮得不一样，当中就是一道缝
	for role in Mark.ROLES:
		var off := 0.0 if role == "qing" else 0.5
		var since: float = _t - float(_hit[role])
		var up: bool = since < BUMP or (step == "light" and (role == me or has_other))
		var l := clampf(_level + 0.34 * glow * glow, 0.0, 1.0) * fade
		draw_texture_rect_region(pics[role] if up else pics.rest, Rect2(at + Vector2(full.x * off, 0), full * Vector2(0.5, 1.0)),
			Rect2(tex.x * off, 0, tex.x * 0.5, tex.y), Color(l, l, l))
	# 声音是从哪边来的：黑里荡开的几圈
	for role in Mark.ROLES:
		var age: float = _t - float(_hit[role])
		for n in 3:
			var w := age - n * 0.1
			if w > 0.0 and w < 0.9:
				draw_arc(Vector2(size.x * (0.44 if role == "qing" else 0.56), size.y * 0.55), 16.0 + w * 430.0, 0, TAU, 80,
					Color(P.hot(role), (1.0 - w / 0.9) * 0.75 * fade), 5.0 - n * 1.3, true)
	# 字垫一条暗，月光底下也看得清
	var a := clampf((_since - (0.5 if step == "light" else 0.0)) / 0.7, 0.0, 1.0) * fade
	var w2 := words()
	if step == "answer" and mine > 0:
		a = clampf((_t - float(_hit[me]) - NUDGE) / 0.5, 0.0, 1.0) * fade
	if step == "dark":
		var da := clampf((_t - 0.5) / 0.7, 0.0, 1.0) * clampf((FIRST + 0.5 - _t) / 0.6, 0.0, 1.0)
		_line(size.y * 0.52, place, P.serif(), P.FS_H, Color(P.PAPER, 0.85 * da))
	elif str(w2[0]) != "":
		draw_rect(Rect2(0, size.y - 236.0, size.x, 236.0), Color(0.02, 0.024, 0.043, 0.72 * a))
		_line(size.y - 132.0, str(w2[0]), P.serif(), P.FS_TITLE + 4, Color(P.PAPER_HI, a))
		_line(size.y - 66.0, str(w2[1]), P.font(), P.FS_BODY, Color(P.PAPER, 0.88 * a))


func _line(y: float, s: String, f: Font, fs: int, col: Color) -> void:
	draw_string(f, Vector2(0, y), s, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, col)
