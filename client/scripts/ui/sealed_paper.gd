extends Control
## 封着的一行字，画在纸上的样子（docs/SEALED.md）。只管画，不管什么时候写、什么时候拆（sealed_ui.gd）。
##   box   作业本上撕下来的一页田字格，两排、一排十个；铅笔写的，一格一个字。折成四折压在铁皮盒子底
##   note  抄着数学题答案的横格纸，最底下空着一行；铅笔写完又拿钢笔涂掉。五十来年以后钢笔水褪了，铅笔字还在
## 字用霞鹜文楷，一个字歪一点、高低差一点：小时候写的歪得多，大了歪得少。横格、田字格印的是写字那个人的颜色。

const P := preload("res://scripts/ui/palette.gd")

const W := 1040.0
const H := 380.0
const COLS := 10
const ROWS := 2
const CELL := 92.0
const NOTE_LINE := 296.0      ## 纸条最底下那行字的底线
const STROKES := 150          ## 涂掉那一行用了多少笔
const GRAPHITE := Color("#3B3A40")
const BLUE_BLACK := Color("#1B2450")
const OLD_PAPER := Color("#E6D3A8")
const SOLVED := [["1.", "x = 3"], ["2.", "(2, -1)"], ["3.", "60°"], ["4.", "y = 2x + 1"], ["5.", "全等，边角边"], ["6.", "12"]]

var kind := "box"
var from := "qing"
var to_name := ""
var text := "":
	set(v):
		text = v
		_glyphs.clear()
		for i in v.length():
			_glyphs.append(v.substr(i, 1))
		queue_redraw()
var shown := 999.0      ## 写出来几个字（拆开的时候一个一个显）
var old := 0.0          ## 放了多少年：0 新纸，1 发黄、有折痕和锈印
var fold := 0.0         ## 0 摊平，1 折成四折
var caret := false      ## 正在写：下一格闪一道
var inked := 0.0        ## 钢笔涂到哪儿了（0 ~ 1，封纸条的时候从左往右）
var _ink := PackedFloat32Array()   ## 每一笔还剩多浓
var _glyphs: Array[String] = []
var _films: Array[SubViewport] = []
var _t := 0.0


func _init(p_kind := "box", p_from := "qing", p_to := "") -> void:
	kind = p_kind
	from = p_from
	to_name = p_to
	custom_minimum_size = Vector2(W, H)
	size = custom_minimum_size
	pivot_offset = size / 2.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink.resize(STROKES)
	_ink.fill(1.0)


func _process(delta: float) -> void:
	if caret:
		_t += delta
		queue_redraw()


static func _rnd(a: int, b: int) -> float:
	var v := sin(float(a) * 12.9898 + float(b) * 78.233) * 43758.5453
	return (v - floorf(v)) * 2.0 - 1.0


## 岁数、年数写成汉字：8 → 八，57 → 五十七
static func years(n: int) -> String:
	const D := "零一二三四五六七八九"
	n = clampi(n, 0, 199)
	if n < 10:
		return D[n]
	if n >= 100:
		return "一百" + ("" if n == 100 else ("零" if n < 110 else "一" if n < 120 else "") + years(n - 100))
	return ("" if n < 20 else D[n / 10]) + "十" + ("" if n % 10 == 0 else D[n % 10])


## 折着的时候那一小方的大小
static func slip_size() -> Vector2:
	return Vector2(W / 2.0, H / 2.0)


# ---------------------------------------------------------------- 钢笔水 ----

func _stroke_x(i: int) -> float:
	return 58.0 + (W - 116.0) * (float(i) / STROKES)


## 手指头抹过 at（这张纸自己的坐标）：附近的钢笔水淡下去。返回这一下抹掉了多少
func rub(at: Vector2, amount := 0.34) -> float:
	if absf(at.y - (NOTE_LINE - 20.0)) > 120.0:
		return 0.0
	var took := 0.0
	for i in STROKES:
		var d := absf(_stroke_x(i) - at.x)
		if d < 84.0:
			var was := _ink[i]
			_ink[i] = maxf(0.0, was - amount * (1.0 - d / 84.0))
			took += was - _ink[i]
	if took > 0.0:
		queue_redraw()
	return took


## 字上头的钢笔水还剩几成
func ink_left() -> float:
	var sum := 0.0
	for v in _ink:
		sum += v
	return sum / STROKES


## 抹开大半了，剩下的自己褪
func fade_ink(k: float) -> void:
	for i in STROKES:
		_ink[i] = minf(_ink[i], k)
	queue_redraw()


# ---------------------------------------------------------------- 画 ----

func _draw() -> void:
	if fold >= 0.999:
		_draw_slip()
		return
	if fold > 0.0:
		_draw_folding()
		return
	_draw_sheet(Rect2(Vector2.ZERO, Vector2(W, H)))
	if kind == "box":
		_draw_grid()
	else:
		_draw_note()


func _face() -> Color:
	return P.PAPER_HI.lerp(OLD_PAPER, old * 0.9)


## 纸：上沿是从本子上撕下来的毛边，底下一层影子
func _torn(r: Rect2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 46
	for i in n + 1:
		pts.append(Vector2(r.position.x + r.size.x * i / n, r.position.y + 3.0 + _rnd(i, 7) * (5.0 if i % 3 else 2.0)))
	pts.append(r.end)
	pts.append(Vector2(r.position.x, r.end.y))
	return pts


func _draw_sheet(r: Rect2) -> void:
	var pts := _torn(r)
	draw_set_transform(Vector2(9, 12))
	draw_colored_polygon(pts, Color(0, 0, 0, 0.34))
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(pts, _face())
	if old > 0.0:
		_draw_years(r)
	pts.append(pts[0])
	draw_polyline(pts, Color(P.INK, 0.55), 1.6, true)


## 年头：四边深一圈、折过四折的印子、铁皮盒子的锈
func _draw_years(r: Rect2) -> void:
	var brown := Color(0.45, 0.29, 0.12)
	for i in 10:
		var a := 0.030 * old * (1.0 - i / 10.0)
		var g := r.grow(-i * 5.0 - 1.0)
		draw_rect(Rect2(g.position + Vector2(0, 5), g.size - Vector2(0, 5)), Color(brown, a), false, 11.0)
	var c := r.get_center()
	for x in ([c.x] if kind == "box" else [c.x, r.position.x + r.size.x * 0.25, r.position.x + r.size.x * 0.75]):
		draw_line(Vector2(x - 1.5, r.position.y + 8), Vector2(x - 1.5, r.end.y - 2), Color(brown, 0.30 * old), 2.0)
		draw_line(Vector2(x + 1.0, r.position.y + 8), Vector2(x + 1.0, r.end.y - 2), Color(1, 1, 1, 0.5 * old), 1.5)
	draw_line(Vector2(r.position.x + 2, c.y - 1.5), Vector2(r.end.x - 2, c.y - 1.5), Color(brown, 0.30 * old), 2.0)
	draw_line(Vector2(r.position.x + 2, c.y + 1.0), Vector2(r.end.x - 2, c.y + 1.0), Color(1, 1, 1, 0.5 * old), 1.5)
	if kind == "box":
		var at := Vector2(r.end.x - 74.0, r.position.y + 52.0)
		for i in 5:
			draw_arc(at, 58.0 + i * 1.6, 0.5 + i * 0.13, 3.7 - i * 0.1, 40, Color(0.62, 0.30, 0.10, 0.10 * old), 5.0 - i * 0.7, true)
		for i in 26:
			draw_circle(at + Vector2(_rnd(i, 3) * 88.0, _rnd(i, 5) * 60.0 + 26.0), 1.2 + absf(_rnd(i, 9)) * 1.8, Color(0.62, 0.30, 0.10, 0.24 * old), true, -1.0, true)


func _ruled() -> Color:
	return Color(P.role_color(from), lerpf(0.55, 0.38, old))


func cell_rect(i: int) -> Rect2:
	var left := (W - COLS * CELL) / 2.0
	var top := (H - ROWS * CELL - 30.0) / 2.0 + 6.0
	return Rect2(left + (i % COLS) * CELL, top + floorf(float(i) / COLS) * (CELL + 30.0), CELL, CELL)


func _draw_grid() -> void:
	var line := _ruled()
	for row in ROWS:
		var a := cell_rect(row * COLS)
		var r := Rect2(a.position, Vector2(COLS * CELL, CELL))
		draw_rect(r, line, false, 2.6)
		for i in range(1, COLS):
			draw_line(r.position + Vector2(i * CELL, 0), r.position + Vector2(i * CELL, CELL), line, 1.8)
		draw_dashed_line(r.position + Vector2(0, CELL / 2.0), r.position + Vector2(r.size.x, CELL / 2.0), Color(line, line.a * 0.6), 1.2, 6.0)
		for i in COLS:
			var x := r.position.x + (i + 0.5) * CELL
			draw_dashed_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(line, line.a * 0.6), 1.2, 6.0)
	for i in mini(_glyphs.size(), COLS * ROWS):
		_glyph(i, cell_rect(i).get_center(), 74, 0.09)
	if caret and _glyphs.size() < COLS * ROWS and fmod(_t, 1.0) < 0.55:
		var c := cell_rect(_glyphs.size())
		draw_line(c.position + Vector2(18, 20), c.position + Vector2(18, CELL - 18), P.role_color(from), 4.0, true)


func _draw_note() -> void:
	var f := P.hand()
	var line := _ruled()
	var y := 62.0
	while y < H - 40.0:
		draw_line(Vector2(36, y), Vector2(W - 36, y), Color(line, line.a * (1.0 if y > NOTE_LINE - 30.0 else 0.75)), 2.2, true)
		y += 58.5
	for i in SOLVED.size():
		var at := Vector2(74.0 + (i % 3) * 318.0, 110.0 + floorf(i / 3.0) * 58.5)
		for k in 2:
			draw_string(f, at + Vector2(k * 46.0, _rnd(i, k) * 2.0), SOLVED[i][k], HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(BLUE_BLACK, lerpf(0.86, 0.42, old)))
	var step := minf(46.0, (W - 130.0) / maxf(1.0, _glyphs.size()))
	for i in _glyphs.size():
		_glyph(i, Vector2(82.0 + i * step, NOTE_LINE - 21.0), 42, 0.045)
	if caret and fmod(_t, 1.0) < 0.55:
		var x := 82.0 + _glyphs.size() * step - 20.0
		draw_line(Vector2(x, NOTE_LINE - 42), Vector2(x, NOTE_LINE - 4), P.role_color(from), 3.0, true)
	_draw_ink()


## 一个字：格子里歪一点，重描一道，像铅笔使劲写的
func _glyph(i: int, c: Vector2, fs: int, tilt: float) -> void:
	var k := clampf(shown - i, 0.0, 1.0)
	if k <= 0.0:
		return
	var f := P.hand()
	var s := _glyphs[i]
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var code := s.unicode_at(0)
	draw_set_transform(c + Vector2(_rnd(i, code), _rnd(code, i)) * fs * 0.05, _rnd(i + 3, code) * tilt, Vector2.ONE * (1.0 + _rnd(code, i + 5) * tilt * 0.8))
	var at := Vector2(-w / 2.0, (f.get_ascent(fs) - f.get_descent(fs)) / 2.0)
	var col := Color(GRAPHITE, k * lerpf(0.95, 0.88, old))
	draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	draw_string(f, at + Vector2(1.1, 0.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col, col.a * 0.45))
	draw_set_transform(Vector2.ZERO)


## 拿钢笔涂掉的那一片：一笔挨一笔的来回道子，涂了好几遍，底下的字一点也认不出
func _draw_ink() -> void:
	var till := inked * STROKES
	if till <= 0.0:
		return
	var step := (W - 116.0) / STROKES
	for i in STROKES:
		var a := _ink[i] * clampf(till - i, 0.0, 1.0)
		if a <= 0.004:
			continue
		var x := _stroke_x(i)
		var tone := BLUE_BLACK.lerp(Color("#6B5A3A"), old * (1.0 - a) * 0.7)
		draw_rect(Rect2(x - 1.0, NOTE_LINE - 45.0 + _rnd(i, 1) * 4.0, step + 2.0, 50.0 + _rnd(i, 2) * 4.0), Color(tone, a * 0.93))
		for k in 3:
			var up := Vector2(x + _rnd(i, k) * 7.0 + 9.0, NOTE_LINE - 50.0 + _rnd(k, i) * 7.0)
			var down := Vector2(x + _rnd(i, k + 4) * 7.0 - 9.0, NOTE_LINE + 6.0 + _rnd(k + 2, i) * 7.0)
			draw_line(up, down, Color(tone, a * 0.8), 4.4, true)


# ---------------------------------------------------------------- 折起来 ----

## 折好的一小方：给谁的
func _draw_slip() -> void:
	var s := slip_size()
	var r := Rect2((size - s) / 2.0, s)
	draw_rect(Rect2(r.position + Vector2(8, 11), s), Color(0, 0, 0, 0.36))
	draw_rect(Rect2(r.position + Vector2(3, 4), s), _face().darkened(0.16))
	draw_rect(r, _face())
	if old > 0.0:
		for i in 8:
			draw_rect(r.grow(-i * 4.0), Color(0.45, 0.29, 0.12, 0.034 * old * (1.0 - i / 8.0)), false, 9.0)
	draw_line(r.position + Vector2(0, 3), Vector2(r.end.x, r.position.y + 3), Color(1, 1, 1, 0.6), 2.0)
	draw_polyline(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]), Color(P.INK, 0.5), 2.2, true)
	var c := P.role_color(from)
	draw_colored_polygon(PackedVector2Array([Vector2(r.end.x - 46, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.position.y + 46)]), Color(c, 0.85))
	var f := P.hand()
	var fs := 62
	var name := "给 " + to_name
	while fs > 34 and f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > s.x - 70.0:
		fs -= 2
	var w := f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_set_transform(r.get_center(), -0.02)
	draw_string(f, Vector2(-w / 2.0, fs * 0.36), name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(GRAPHITE, 0.94))
	draw_set_transform(Vector2.ZERO)


## 折的时候纸上得有字：先把摊平的样子、折好的样子各拍一张，翻着的那几片贴着它画
func film() -> void:
	for f in _films:
		f.queue_free()
	_films.clear()
	for folded in [false, true]:
		var vp := SubViewport.new()
		vp.size = Vector2i(int(W * 1.5), int(H * 1.5))
		vp.size_2d_override = Vector2i(int(W), int(H))
		vp.size_2d_override_stretch = true
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		var copy: Control = (get_script() as Script).new(kind, from, to_name)
		copy.text = text
		copy.shown = shown
		copy.old = old
		copy.inked = inked
		copy._ink = _ink.duplicate()
		copy.fold = 1.0 if folded else 0.0
		vp.add_child(copy)
		add_child(vp)
		_films.append(vp)


## 展开的半道上：先往右翻开半张，再往下翻开半张。翻着的那一片按转过去的角度压窄，背面暗一点
func _draw_folding() -> void:
	var half := slip_size()
	var o := 1.0 - fold
	var right := clampf(o * 2.0, 0.0, 1.0)
	var low := clampf(o * 2.0 - 1.0, 0.0, 1.0)
	# 折着的一小方在正中，摊平的整张也在正中：左上角一路挪过去
	var at := Vector2(half.x * 0.5 * (1.0 - right), half.y * 0.5 * (1.0 - low))
	var w := half.x + (half.x * maxf(0.0, -cos(right * PI)) if right > 0.5 else 0.0)
	var face := _face()
	var flat: Texture2D = _films[0].get_texture() if _films.size() == 2 else null
	var slip: Texture2D = _films[1].get_texture() if _films.size() == 2 else null
	draw_rect(Rect2(at + Vector2(8, 11), Vector2(w, half.y)), Color(0, 0, 0, 0.32))
	draw_rect(Rect2(at, half), face)
	if low <= 0.0:
		_flap(at + Vector2(half.x, 0), at + half, Vector2(-cos(right * PI) * half.x, 0), right, face,
			slip if right < 0.5 else null, [Vector2(0.75, 0.25), Vector2(0.75, 0.75), Vector2(0.25, 0.75), Vector2(0.25, 0.25)])
		return
	draw_rect(Rect2(at + Vector2(half.x, 0), half), face)
	if flat != null:
		draw_texture_rect_region(flat, Rect2(at, Vector2(W, half.y)), Rect2(0, 0, flat.get_width(), flat.get_height() / 2.0))
	_flap(at + Vector2(0, half.y), at + Vector2(W, half.y), Vector2(0, -cos(low * PI) * half.y), low, face,
		flat if low > 0.5 else null, [Vector2(0, 0.5), Vector2(1, 0.5), Vector2(1, 1), Vector2(0, 1)])


## 翻着的一片：a、b 是折线的两头，reach 是另一边甩到哪儿
func _flap(a: Vector2, b: Vector2, reach: Vector2, k: float, face: Color, tex: Texture2D, uv: Array) -> void:
	if reach.length() <= 1.0:
		return
	var lift := Vector2(-absf(reach.y), -absf(reach.x)).normalized() * sin(k * PI) * 26.0
	var c := face.darkened(0.18 * sin(k * PI) + (0.08 if k < 0.5 else 0.0))
	var pts := PackedVector2Array([a, b, b + reach + lift, a + reach + lift])
	draw_colored_polygon(pts, c)
	if tex != null:
		var dim := Color.WHITE.darkened(0.18 * sin(k * PI))
		draw_polygon(pts, PackedColorArray([dim, dim, dim, dim]), PackedVector2Array(uv), tex)
	# 折线那儿一道暗
	draw_line(a, b, Color(P.INK, 0.28), 3.0, true)
	pts.append(pts[0])
	draw_polyline(pts, Color(P.INK, 0.35), 1.4, true)
