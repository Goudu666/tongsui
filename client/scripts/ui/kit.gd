extends RefCounted
## 界面小部件：主题、按钮、标签、纸卡片，还有到处都用的"两个圆"。
## 纸是正的，边是手画的墨线（paper.gd；按钮、卡片套的是 riso_box.gd）。黑白为主，颜色只说谁、选中、高低。
## accent 是当前玩家自己的颜色：知道自己是青还是梅以后，选中的那条、HUD 都跟着换。

const P := preload("res://scripts/ui/palette.gd")
const RisoBox := preload("res://scripts/ui/riso_box.gd")
const Paper := preload("res://scripts/ui/paper.gd")

static var accent := P.QING
static var _accent_boxes: Array = []  ## 换 accent 时要跟着变的框（只有主题里那三个，不会涨）

## 设计稿是横屏 1920×1080：高固定 1080，手机越长越宽（20:9 是 2400）。贴左右边的东西用锚点，别写死宽度。
const BASE := Vector2(1920, 1080)
static var safe_override: Variant = null  ## 截图和测试用：假装有刘海，Vector2(左, 右)


## 横屏时刘海和圆角在左右两边：返回 (左, 右) 要让开的宽度，单位是界面坐标。电脑上是 0。
## 真机上两边一样宽（见 even_sides）
static func safe_sides(c: CanvasItem) -> Vector2:
	if safe_override is Vector2:
		return safe_override
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var win := Vector2(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	if win.x <= 0.0 or safe.size.x <= 0:
		return Vector2.ZERO
	var k := c.get_viewport_rect().size.x / win.x
	return even_sides(safe.position.x * k, (win.x - safe.end.x) * k)


## 左右都取两边里大的那个。方向锁的是 sensor_landscape：手机翻 180 度时窗口大小不变，界面不会重排，
## 刘海却换了边。两边让得一样宽，翻过来也不会被挡，版面还是对称的
static func even_sides(left: float, right: float) -> Vector2:
	var side := clampf(maxf(left, right), 0.0, 160.0)
	return Vector2(side, side)


static func set_accent(c: Color) -> void:
	if c == accent:
		return
	accent = c
	for b in _accent_boxes:
		b.block = c
		b.emit_changed()


static func _box(margin_h := 40.0, margin_v := 24.0, offset := 5.0, follow_accent := true) -> StyleBox:
	var b := RisoBox.make(accent, offset)
	b.fill = P.PAPER_HI
	b.line = 3.4
	b.content_margin_left = margin_h
	b.content_margin_right = margin_h
	b.content_margin_top = margin_v
	b.content_margin_bottom = margin_v
	if follow_accent:
		_accent_boxes.append(b)
	return b


static func theme() -> Theme:
	_accent_boxes.clear()
	var th := Theme.new()
	th.default_font = P.font()
	th.default_font_size = 40
	# 按钮：白纸墨线，底下露一线专色；选中的那一条整条变成专色；按下去压到底
	var normal := _box()
	var hover := _box()
	hover.invert = true
	hover.block_offset = Vector2(6, 7)
	var pressed := _box()
	pressed.invert = true
	pressed.shift = Vector2(4, 4)
	pressed.block_offset = Vector2(4, 4)
	var disabled := _box(40.0, 24.0, 4.0, false)
	disabled.fill = P.PAPER_DARK
	disabled.ink = P.INK_SOFT
	disabled.block = Color(P.INK_SOFT, 0.5)
	disabled.hatch = true
	th.set_stylebox("normal", "Button", normal)
	th.set_stylebox("hover", "Button", hover)
	th.set_stylebox("pressed", "Button", pressed)
	th.set_stylebox("hover_pressed", "Button", pressed)
	th.set_stylebox("disabled", "Button", disabled)
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c in ["font_color", "font_focus_color"]:
		th.set_color(c, "Button", P.INK)
	for c in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		th.set_color(c, "Button", P.PAPER_HI)
	th.set_color("font_disabled_color", "Button", P.INK_SOFT)
	th.set_font("font", "Button", P.display())
	th.set_font_size("font_size", "Button", P.FS_H)
	# 输入框：一条亮纸；点进去底下那线专色露得更多
	var edit := _box(30.0, 24.0, 4.0, false)
	edit.fill = P.PAPER_HI
	var focus := _box(30.0, 24.0, 9.0)
	focus.fill = P.PAPER_HI
	th.set_stylebox("normal", "LineEdit", edit)
	th.set_stylebox("focus", "LineEdit", focus)
	th.set_font("font", "LineEdit", P.font())
	th.set_font_size("font_size", "LineEdit", P.FS_BODY + 2)
	th.set_color("font_color", "LineEdit", P.INK)
	th.set_color("font_placeholder_color", "LineEdit", P.INK_SOFT)
	th.set_color("caret_color", "LineEdit", accent)
	th.set_color("font_color", "Label", P.INK)
	return th


## 主要按钮：整块自己的颜色、白字、墨线。一页只有一个
## 这里的框不登记进 _accent_boxes：页面每次都重建，登记了只会越攒越多
static func make_primary(b: Button) -> void:
	var normal := _box(28.0, 24.0, 5.0, false)
	normal.invert = true
	var hover := _box(28.0, 24.0, 8.0, false)
	hover.invert = true
	hover.line = 5.0
	var pressed := _box(28.0, 24.0, 4.0, false)
	pressed.invert = true
	pressed.shift = Vector2(4, 4)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, P.PAPER_HI)
	b.add_theme_font_size_override("font_size", P.FS_H)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER


## 把一个按钮的色块钉成某个颜色，不再跟着 accent 走（大厅里"我是青 / 我是梅"、各条人生线）
static func tint(b: Button, color: Color) -> void:
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		var sb: StyleBox = b.get_theme_stylebox(st).duplicate()
		sb.block = color
		b.add_theme_stylebox_override(st, sb)


## 次要按钮：平时只有字；手指停上去，外头描一圈（返回、取消）
static func make_quiet(b: Button) -> void:
	var dark := on_ink(b)
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb: StyleBox = StyleBoxEmpty.new()
		if s in ["hover", "pressed", "hover_pressed"]:
			sb = RisoBox.make(Color(0, 0, 0, 0), 0.0)
			sb.fill = Color(0, 0, 0, 0)
			sb.ink = P.PAPER_HI if dark else P.INK
			sb.line = 3.0
		sb.content_margin_left = 26
		sb.content_margin_right = 26
		sb.content_margin_top = 14
		sb.content_margin_bottom = 14
		b.add_theme_stylebox_override(s, sb)
	b.add_theme_font_size_override("font_size", P.FS_BODY + 2)
	for c in ["font_color", "font_focus_color"]:
		b.add_theme_color_override(c, P.PAPER if dark else P.INK_MID)
	for c in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, P.PAPER_HI if dark else P.INK)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER


## 选中、按下时整个控件跟着动：停上去变大一点点、往前挪一点，按下去缩回来。
## 用 offset_transform（只动画面，不动排版和点击范围），放在容器里也不会被排版拽回去
static func lively(b: Control, grow := 1.02, push := 6.0) -> void:
	b.offset_transform_enabled = true
	b.offset_transform_visual_only = true
	b.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	var go := func(scale: float, x: float, turn: float, sec: float):
		if b.has_meta("lively"):
			var old: Variant = b.get_meta("lively")
			if old is Tween and old.is_valid():
				old.kill()
		if not b.is_inside_tree():
			return
		var tw := b.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "offset_transform_scale", Vector2.ONE * scale, sec)
		tw.tween_property(b, "offset_transform_position", Vector2(x, 0), sec)
		tw.tween_property(b, "offset_transform_rotation", turn, sec)
		b.set_meta("lively", tw)
	var off := func() -> bool: return b is BaseButton and (b as BaseButton).disabled
	b.mouse_entered.connect(func():
		if not off.call():
			go.call(grow, push, 0.0, 0.14))
	b.mouse_exited.connect(func(): go.call(1.0, 0.0, 0.0, 0.14))
	if b is BaseButton:
		b.button_down.connect(func(): go.call(0.98, push * 0.4, 0.0, 0.07))
		b.button_up.connect(func(): go.call(grow if (b as BaseButton).is_hovered() else 1.0, push if (b as BaseButton).is_hovered() else 0.0, 0.0, 0.16))


## 纸卡片（弹窗、抽卡的家庭卡）。block 传透明就没有色块
static func card(block: Color, margin := 48.0, hatch := false, offset := 7.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_meta("ground", "paper")
	var sb := RisoBox.make(block, offset, margin)
	sb.hatch = hatch
	sb.fill = P.PAPER_HI
	sb.line = 4.2 if margin >= 40.0 else 3.2
	sb.radius = 10.0 if margin >= 40.0 else 7.0
	p.add_theme_stylebox_override("panel", sb)
	return p


## 这一处的底是墨还是纸：往上找，头一个写着 ground 的说了算（page 的内容栏写 "ink"，Kit.card 写 "paper"），都没有就是纸。
## 字、细线、次要按钮照着它换深浅，页面里照旧写 P.INK、P.INK_SOFT 就行
static func on_ink(node: Node) -> bool:
	while node != null:
		if node.has_meta("ground"):
			return str(node.get_meta("ground")) == "ink"
		node = node.get_parent()
	return false


static func on_ground(parent: Node, color: Color) -> Color:
	if not on_ink(parent):
		return color
	if color.is_equal_approx(P.OVERLAP):
		return P.PAPER_HI
	if color.is_equal_approx(P.QING):
		return P.QING_HOT
	if color.is_equal_approx(P.MEI):
		return P.MEI_HOT
	if color.is_equal_approx(P.INK_SOFT) or color.is_equal_approx(P.INK_MID):
		return P.PAPER.darkened(0.12)
	if is_equal_approx(color.r, P.INK.r) and is_equal_approx(color.g, P.INK.g):
		return Color(P.PAPER_HI, color.a)
	return color


static func label(parent: Node, text: String, font_size := 40, color := P.INK, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	color = on_ground(parent, color)
	l.text = text
	l.add_theme_font_override("font", P.face(font_size))
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", int(font_size * (0.36 if font_size <= P.FS_BODY else 0.22)))
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## 大标题：粗宋体，底下一笔专色跟着字画过去（ui/paper.gd → Headline）
static func title(parent: Node, text: String, font_size := P.FS_TITLE + 14, color := Color(0, 0, 0, 0)) -> Control:
	var r := Paper.Headline.new(text, font_size, color if color.a > 0.0 else accent)
	parent.add_child(r)
	return r


## 反白的小标签：色底、白字（"默契时刻"、角色名、季节）
static func chip(parent: Node, text: String, bg: Color, font_size := 28) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", P.display())
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", P.PAPER_HI)
	l.add_theme_stylebox_override("normal", chip_box(bg, font_size))
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


static func chip_box(bg: Color, font_size := 28) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(4)
	sb.anti_aliasing = true
	sb.content_margin_left = font_size * 0.7
	sb.content_margin_right = font_size * 0.7
	sb.content_margin_top = font_size * 0.16
	sb.content_margin_bottom = font_size * 0.2
	return sb


static func button(parent: Node, text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(on_press)
	lively(b)
	parent.add_child(b)
	return b


static func gap(parent: Node, h := 40) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


## 一条墨线分隔，两头不顶格
static func rule(parent: Node, color := P.INK, width := 2.0) -> Control:
	var r := _Rule.new()
	r.color = on_ground(parent, color)
	r.width = width
	r.custom_minimum_size = Vector2(0, 8)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


class _Rule extends Control:
	const Paper := preload("res://scripts/ui/paper.gd")
	var color := Color.BLACK
	var width := 2.0

	## 粗的手画一笔，细的（分区用）是一条直线
	func _draw() -> void:
		var y := size.y / 2.0
		if color.a < 0.6:
			draw_line(Vector2(0, y), Vector2(size.x, y), color, width, true)
			return
		Paper.stroke(get_canvas_item(), PackedVector2Array([Vector2(0, y), Vector2(size.x, y)]), color, maxf(width, 3.0), false, size.x)


# ----------------------------------------------------------------------
# 两个圆：青和梅各一个，叠在一起的地方是第三种颜色。
# 这是整个游戏的标志：标题、默契、共鸣、结局都是它。
# gap 是两个圆心的距离（0 = 完全重合，>= 2r = 分开）
# ----------------------------------------------------------------------

static func draw_pair(c: CanvasItem, center: Vector2, r: float, gap_px: float, alpha := 1.0, outline := 0.0, tilt := 0.0) -> void:
	var half := Vector2(gap_px / 2.0, 0.0).rotated(tilt)
	var a := center - half
	var b := center + half
	c.draw_circle(a, r, Color(P.QING, alpha), true, -1.0, true)
	c.draw_circle(b, r, Color(P.MEI, alpha), true, -1.0, true)
	if gap_px < 2.0 * r - 3.0:
		if gap_px < 1.0:
			c.draw_circle(center, r, Color(P.OVERLAP, alpha), true, -1.0, true)
		else:
			var th := acos(clampf(gap_px / (2.0 * r), 0.0, 1.0))
			var pts := PackedVector2Array()
			var n := 20
			for i in n + 1:
				var ang := -th + 2.0 * th * i / n + tilt
				pts.append(a + Vector2(cos(ang), sin(ang)) * r)
			for i in range(1, n):  # 两头的交点上一段弧已经有了，不能重复
				var ang := PI - th + 2.0 * th * i / n + tilt
				pts.append(b + Vector2(cos(ang), sin(ang)) * r)
			c.draw_colored_polygon(pts, Color(P.OVERLAP, alpha))
	if outline > 0.0:
		# 墨线版故意印歪一点
		var slip := Vector2(-r * 0.03, r * 0.02)
		c.draw_arc(a + slip, r, 0, TAU, 64, Color(P.INK, alpha), outline, true)
		c.draw_arc(b + slip, r, 0, TAU, 64, Color(P.INK, alpha), outline, true)


## 属性：十个圆点，印了几个算几分
class StatDots extends Control:
	const P := preload("res://scripts/ui/palette.gd")
	const Paper := preload("res://scripts/ui/paper.gd")
	var stats: Dictionary = {}
	var color := P.QING
	var compact := false
	var _t := 0.0

	func _init(p_stats: Dictionary, p_color: Color, p_compact := false) -> void:
		stats = p_stats
		color = p_color
		compact = p_compact
		custom_minimum_size = Vector2(0, 2 * _row())
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _row() -> float:
		return 72.0 if compact else 96.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t > 0.9:
			set_process(false)

	## 四项摆成两行两列：大数字压着一排格子，格子一格一格顶起来
	func _draw() -> void:
		var f := P.display()
		var nf := P.num()
		var fs := 30 if compact else 38
		var ns := 58 if compact else 82
		var cw := size.x / 2.0
		var i := 0
		for k in ["body", "mind", "charm", "luck"]:
			var v := int(stats.get(k, 0))
			var at := Vector2((i % 2) * cw, (i / 2) * _row())
			var mid := at.y + _row() * 0.5
			var strong := v >= 7
			draw_string(nf, Vector2(at.x, mid + ns * 0.40), str(v), HORIZONTAL_ALIGNMENT_LEFT, -1, ns, color if strong else P.INK)
			var x := at.x + ns * (0.98 if v > 9 else 0.62) + 12.0
			draw_string(f, Vector2(x, mid - 4.0), str(P.STAT_NAME[k]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P.INK)
			var room := cw - (x - at.x) - 26.0
			var h := 13.0 if compact else 18.0
			var step := room / 10.0
			var shown := clampf((_t - 0.12 - i * 0.07) / 0.35, 0.0, 1.0) * v
			for j in 10:
				var r := Rect2(x + j * step, mid + 10.0, step - 4.0, h)
				Paper.slab(get_canvas_item(), r, color if j < shown else Color(P.PAPER_DARK, 1.0))
			i += 1


# ----------------------------------------------------------------------
# 自绘控件（HUD、纸带、成长账、日结卡）用的纸片：和 riso_box 同一个画法，
# 这样自己画的和 StyleBox 画的放在一块儿看不出两样。
# ----------------------------------------------------------------------

## 一张纸片：错开的色块（透明就垫一层影子）+ 墨线 + 白纸
static func draw_sheet(c: CanvasItem, r: Rect2, block := Color(0, 0, 0, 0), offset := 5.0, face := P.PAPER_HI, line := 3.2) -> void:
	Paper.sheet(c.get_canvas_item(), r, face, P.INK, block if block.a > 0.0 else P.SHADE, Vector2(offset, offset), line)


## 搪瓷门牌：白底（选中的是专色底），离边一点又描一圈细线，四角四颗钉（出口、去处）
static func draw_plate(c: CanvasItem, r: Rect2, s: String, fs := 28, hot := Color(0, 0, 0, 0), left := 0.0, dim := false) -> void:
	var ci := c.get_canvas_item()
	var on := hot.a > 0.0
	var ink := P.PAPER_HI if on else (P.INK_MID if dim else P.INK)
	Paper.sheet(ci, r, hot if on else (P.PAPER.darkened(0.14) if dim else P.PAPER_HI), P.INK, P.SHADE, Vector2(3, 5), 3.0, 9.0)
	Paper.stroke(ci, Paper.outline(r.grow(-6.0), 5.0), Color(ink, 0.75), 1.6, true, r.size.x)
	for x in [r.position.x + 13.0, r.end.x - 13.0]:
		c.draw_circle(Vector2(x, r.get_center().y), 2.6, Color(ink, 0.75), true, -1.0, true)
	var f := P.display()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	c.draw_string(f, Vector2(r.position.x + (r.size.x - w + left) / 2.0, r.get_center().y + (f.get_ascent(fs) - f.get_descent(fs)) / 2.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)


## 只描四条边（明信片、台子的框）
static func ink_frame(c: CanvasItem, r: Rect2, line := P.LINE, ink := P.INK, _e := 5.0) -> void:
	Paper.stroke(c.get_canvas_item(), Paper.outline(r, 3.0), ink, line, true, r.size.x)


## 纸片里分区的细线
static func hair(c: CanvasItem, from: Vector2, to: Vector2) -> void:
	c.draw_line(from, to, P.HAIR, P.LINE_HAIR, true)


## 纸片顶上的色条（对门的牌、日结卡）
static func draw_band(c: CanvasItem, r: Rect2, color: Color, h := 48.0) -> void:
	Paper.fill(c.get_canvas_item(), Paper.outline(Rect2(r.position, Vector2(r.size.x, h)), Paper.ROUND), color)
	c.draw_rect(Rect2(r.position + Vector2(0, h - Paper.ROUND), Vector2(r.size.x, Paper.ROUND)), color)


## 画一行字，返回字宽。右对齐时 at.x 是右边沿。大字自动换宋体（P.face），要指定哪套字就传 f
static func text(c: CanvasItem, at: Vector2, s: String, fs: int, color := P.INK, right := false, max_w := -1.0, f: Font = null) -> float:
	if f == null:
		f = P.face(fs)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if max_w > 0.0:
		w = minf(w, max_w)
	c.draw_string(f, Vector2(at.x - w if right else at.x, at.y), s, HORIZONTAL_ALIGNMENT_LEFT, max_w, fs, color)
	return w


## 一条选项：白纸墨线，停上去整条变专色；锁着的是灰纸
static func make_option(b: Button) -> void:
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb := _box(32.0, 18.0, 4.0, false)
		if st == "normal":
			sb.block = P.SHADE
		match st:
			"hover":
				sb.invert = true
			"pressed", "hover_pressed":
				sb.invert = true
				sb.shift = Vector2(4, 4)
			"disabled":
				sb.fill = P.PAPER_DARK
				sb.ink = P.INK_SOFT
				sb.block = Color(0, 0, 0, 0)
				sb.line = 2.4
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_font_size_override("font_size", P.FS_BODY + 4)
	b.add_theme_constant_override("line_spacing", 4)
	for c in ["font_color", "font_focus_color"]:
		b.add_theme_color_override(c, P.INK)
	for c in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, P.PAPER_HI)
	b.add_theme_color_override("font_disabled_color", P.INK_MID)


## 选项底下那几句小字（线是几分、对门走不走得了、要花多少）：头一行是这条路，照旧大；后头的小一号、淡一档。
## 按钮自己的字留着（声音、单测、排版都认它），只是不画，换成两层 Label
static func option_lines(b: Button) -> void:
	var cut := b.text.find("\n")
	if cut < 0:
		return
	b.add_theme_font_size_override("font_size", P.FS_LABEL)
	var col := VBoxContainer.new()
	col.name = "Lines"
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 104.0
	col.offset_right = -20.0
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	var big := label(col, b.text.left(cut), P.FS_LABEL + 4)
	big.add_theme_font_override("font", P.display())
	big.add_theme_constant_override("line_spacing", 0)
	big.resized.connect(func():  # 差一两个字放不下的，小一号，别折成两行压到底下的尺子
		var fs := P.FS_LABEL + 4
		var w := P.display().get_string_size(big.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if w > big.size.x and w * 26.0 / fs <= big.size.x:
			fs = maxi(26, int(fs * big.size.x / w) - 1)
		if big.get_theme_font_size("font_size") != fs:
			big.add_theme_font_size_override("font_size", fs))
	var small := label(col, b.text.substr(cut + 1), P.FS_CAPTION)
	small.add_theme_constant_override("line_spacing", 0)
	var paint := func():
		var hot := not b.disabled and (b.is_hovered() or b.button_pressed)
		big.modulate = P.PAPER_HI if hot else (P.INK_MID if b.disabled else P.INK)
		small.modulate = P.PAPER_HI if hot else P.INK_MID
	for l in [big, small]:
		l.add_theme_color_override("font_color", Color.WHITE)
	paint.call()
	b.draw.connect(paint)
	for c in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(c, Color(0, 0, 0, 0))


## 一根描了边的尺子（日结、揭晓）：浅底、墨边，里头涂到几成由调用的人画
static func trough(c: CanvasItem, r: Rect2) -> void:
	Paper.slab(c.get_canvas_item(), r, P.PAPER_DARK, 4.0)


static func trough_edge(c: CanvasItem, r: Rect2) -> void:
	Paper.stroke(c.get_canvas_item(), Paper.outline(r, 4.0), P.INK, 2.6, true, r.size.x)


const SEALS := ["甲", "乙", "丙", "丁", "戊", "己", "庚", "辛", "壬"]


## 选项左头的「甲乙丙丁」：手画一个圈，圈里一个字，像卷子上勾选择题。字往右让开
static func option_seal(b: Button, i: int) -> void:
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb: StyleBox = b.get_theme_stylebox(st)
		if sb != null:
			sb.content_margin_left = 104.0
	var mark := Control.new()
	mark.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	mark.offset_right = 100.0
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(mark)
	b.draw.connect(mark.queue_redraw)
	mark.draw.connect(func():
		var hot := not b.disabled and (b.is_hovered() or b.button_pressed)
		var ink := P.INK_SOFT if b.disabled else (P.PAPER_HI if hot else P.INK)
		var at := Vector2(58.0, mark.size.y / 2.0)
		Paper.ring(mark.get_canvas_item(), at, 26.0, ink, 3.0, i + 1.0)
		var f := P.serif()
		var ch: String = SEALS[clampi(i, 0, SEALS.size() - 1)]
		var w := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
		mark.draw_string(f, at + Vector2(-w / 2.0, (f.get_ascent(32) - f.get_descent(32)) / 2.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, ink))
