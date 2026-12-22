extends Control
## 弹窗后头的那一片：压暗的画面上，一道专色斜着劈过去，一条黑、一条白跟着，角上一片网点。
## 开弹窗时从左下甩进来（IN 秒），之后极慢地往前挪；连着弹（结果卡接着选项卡）不重来。
## look："slash" 普通弹窗；"solo" 左边让给人像；"both" 两边各一个人（左我右 TA）。main.gd → _open_modal 设。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Cut := preload("res://scripts/ui/cut.gd")

const IN := 0.2

var look := "slash"
var mine := P.QING
var theirs := P.MEI
var _t := 0.0
var _drawn := -1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func play(p_look: String, p_mine: Color, p_theirs: Color, again: bool) -> void:
	if again or p_look != look:
		_t = 0.0
	look = p_look
	mine = p_mine
	theirs = p_theirs
	_drawn = -1.0


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	# 甩进来那几帧每帧画；停稳以后一秒画十五回就够慢慢挪了
	if _t < IN + 0.1 or _t - _drawn > 0.066:
		_drawn = _t
		queue_redraw()


func _draw() -> void:
	var k := clampf(_t / IN, 0.0, 1.0)
	k = 1.0 - pow(1.0 - k, 3.0)
	var drift := fmod(_t * 6.0, 26.0)
	var ci := get_canvas_item()
	var w := size.x
	var h := size.y
	match look:
		"solo":
			_column(ci, -80.0, 620.0, mine, k, 1.0)
		"both":
			_column(ci, -80.0, 560.0, mine, k, 1.0)
			_column(ci, w - 480.0, 560.0, theirs, k, -1.0)
		_:
			# 一道专色从左下到右上，两边夹着黑和白
			var x := lerpf(-w, 0.0, k)
			_stripe(ci, x + w * 0.05, w * 0.50, P.INK)
			_stripe(ci, x + w * 0.12, w * 0.34, mine)
			_stripe(ci, x + w * 0.49, 16.0, P.PAPER_HI)
	Cut.dots(ci, Rect2(Vector2(w - 620.0 - drift, h - 300.0), Vector2(640.0 + drift, 320.0)), Color(P.INK, 0.8 * k), 26.0, 1, 0.9)


## 斜度和纸片不一样：整屏的这一道要更陡，才有劈下来的劲
func _stripe(ci: RID, x: float, wide: float, color: Color) -> void:
	var s := size.y * 0.42
	Cut.fill(ci, PackedVector2Array([Vector2(x + s, -10), Vector2(x + s + wide, -10), Vector2(x + wide, size.y + 10), Vector2(x, size.y + 10)]), color)


## 人像背后的一根柱子：黑边、专色、网点，从屏幕外头插进来
func _column(ci: RID, x: float, wide: float, color: Color, k: float, side: float) -> void:
	var off := (1.0 - k) * -side * (wide + 200.0)
	var s := 150.0
	var pts := func(a: float, b: float) -> PackedVector2Array:
		return PackedVector2Array([Vector2(off + a + s, -10), Vector2(off + b + s, -10), Vector2(off + b, size.y + 10), Vector2(off + a, size.y + 10)])
	Cut.fill(ci, pts.call(x - 26.0, x + wide + 26.0), P.INK)
	Cut.fill(ci, pts.call(x, x + wide), color)
	Cut.fill(ci, pts.call(x + (wide + 38.0 if side > 0.0 else -52.0), x + (wide + 52.0 if side > 0.0 else -38.0)), P.PAPER_HI)
	Cut.dots(ci, Rect2(Vector2(off + x + 40.0, size.y * 0.42), Vector2(wide - 10.0, size.y * 0.6)), Color(P.INK, 0.85), 24.0, 3, 0.95)
