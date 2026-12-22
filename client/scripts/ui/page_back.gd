extends Control
## 进世界之前那几页（一个人过、联机、配对码、找回、服务器、投胎、一生小结）身后的整屏版面：
## 墨打底，右边一大片专色斜着劈下来，里头印着巨大的一个字，边上一道白、一片网点，人站在最前头。
##   play(look, 字, people)   look："qing" / "mei" 一片专色；"both" 青梅各一半；"split" 整屏从中间劈成青和梅（投胎）；"pause" 底不涂，左边一片 tone（菜单）；"ink" 只有墨和网点
## main.gd → stage_page 摆。换到同一种版面不重新劈一遍。

const P := preload("res://scripts/ui/palette.gd")
const Cut := preload("res://scripts/ui/cut.gd")
const Cutin := preload("res://scripts/ui/cutin.gd")

const IN := 0.24

var look := "ink"
var word := ""
var tone := P.QING  ## "pause" 那一片用谁的颜色
var who: Cutin
var _t := 0.0
var _drawn := -1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	who = Cutin.new()
	add_child(who)
	resized.connect(func(): who.place())


func play(p_look: String, p_word := "", people: Array = []) -> void:
	var again := not visible or p_look != look or p_word != word
	visible = true
	look = p_look
	word = p_word
	if again:
		_t = 0.0
	_drawn = -1.0
	who.play(people if Cutin.ok() else [], again)
	queue_redraw()


func stop() -> void:
	if visible:
		visible = false
		who.clear()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	if _t < IN + 0.1 or _t - _drawn > 0.066:
		_drawn = _t
		queue_redraw()


## 专色那一片从哪儿开始（屏幕底边上的 x）。内容栏照着它收右边
func edge() -> float:
	return size.x * (0.52 if look == "both" else 0.60)


func _draw() -> void:
	var ci := get_canvas_item()
	var w := size.x
	var h := size.y
	if look != "pause":
		draw_rect(Rect2(Vector2.ZERO, size), P.INK)
	var k := 1.0 - pow(1.0 - clampf(_t / IN, 0.0, 1.0), 3.0)
	var drift := fmod(_t * 6.0, 26.0)
	var s := h * 0.24
	if look == "pause":  # 菜单：底下还是河畔里（压暗了），左半边斜着插一片自己的颜色，人站在上头
		var x := w * 0.10 - (1.0 - k) * w
		_slab(ci, x - 60.0, x + w * 0.40 + 40.0, s, h, P.INK)
		_slab(ci, x, x + w * 0.36, s, h, tone)
		_slab(ci, x + w * 0.36 + 14.0, x + w * 0.36 + 28.0, s, h, P.PAPER_HI)
		if word != "":
			_word(ci, word, Vector2(x + w * 0.20 + s * 0.5, h * 0.42), int(h * 0.80), Color(P.INK, 0.16))
		Cut.dots(ci, Rect2(Vector2(x - 20.0 - drift, h * 0.5), Vector2(w * 0.36 + 60.0, h * 0.54)), Color(P.INK, 0.9), 27.0, 1, 0.98)
		return
	Cut.dots(ci, Rect2(Vector2(-40.0 - drift, h * 0.60), Vector2(w + 90.0, h * 0.45)), Color(P.PAPER, 0.05), 30.0, 1, 0.9)
	match look:
		"split":
			# 左青右梅，中间一道墨一道白；两张出生证各压在自己那半边上
			var mid := w * 0.56
			var o := (1.0 - k) * w
			_slab(ci, -o - s, mid - 26.0 - o, s, h, P.QING)
			Cut.dots(ci, Rect2(Vector2(-60.0 - drift, h * 0.55), Vector2(w * 0.75, h * 0.5)), Color(P.INK, 0.8), 28.0, 1, 0.9)
			_slab(ci, mid - 26.0, mid + 27.0 + o, s, h, P.INK)
			_slab(ci, mid + 26.0 + o, w + s + o, s, h, P.MEI)
			_word(ci, "青", Vector2(w * 0.10 - o, h * 0.70), 760, P.QING.darkened(0.16))
			_word(ci, "梅", Vector2(w * 0.90 + o, h * 0.40), 760, P.MEI.darkened(0.16))
			_slab(ci, mid - 7.0, mid + 7.0, s, h, P.PAPER_HI)
			Cut.dots(ci, Rect2(Vector2(w * 0.55 + drift, h * 0.55), Vector2(w * 0.5, h * 0.5)), Color(P.INK, 0.8), 28.0, 1, 0.9)
		"qing", "mei", "both":
			var x := edge() + (1.0 - k) * w * 0.7
			var c := P.MEI if look == "mei" else P.QING
			_slab(ci, x - 46.0, x - 30.0, s, h, P.PAPER_HI)
			_slab(ci, x, w + s + 40.0, s, h, c)
			if look == "both":
				var m := x + (w - x) * 0.52
				_slab(ci, m - 8.0, w + s + 40.0, s, h, P.INK)
				_slab(ci, m + 8.0, w + s + 40.0, s, h, P.MEI)
			if word != "":
				_word(ci, word, Vector2(x + (w - x) * 0.62, h * 0.40), int(h * 0.86), Color(P.INK, 0.16))
			Cut.dots(ci, Rect2(Vector2(x - s * 0.1 - drift, h * 0.50), Vector2(w - x + s + 60.0, h * 0.54)), Color(P.INK, 0.9), 27.0, 1, 0.98)
		_:
			var x := w * 0.80 + (1.0 - k) * w * 0.4
			_slab(ci, x, x + 90.0, s, h, P.QING)
			_slab(ci, x + 104.0, x + 120.0, s, h, P.PAPER_HI)
			_slab(ci, x + 134.0, x + 224.0, s, h, P.MEI)


## 一片斜着的整屏高的纸：x0、x1 是底边，上沿往右挪 s
func _slab(ci: RID, x0: float, x1: float, s: float, h: float, color: Color) -> void:
	if x1 - x0 < 1.0:
		return
	Cut.fill(ci, PackedVector2Array([Vector2(x0 + s, -10), Vector2(x1 + s, -10), Vector2(x1, h + 10), Vector2(x0, h + 10)]), color)


func _word(_ci: RID, text: String, mid: Vector2, fs: int, color: Color) -> void:
	var f := P.black()
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_set_transform(mid, -0.13)
	draw_string(f, Vector2(-tw / 2.0, (f.get_ascent(fs) - f.get_descent(fs)) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
	draw_set_transform(Vector2.ZERO)
