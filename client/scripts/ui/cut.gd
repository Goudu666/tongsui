extends RefCounted
## 剪纸：这一版界面的全部形状都从这儿出（docs/UI.md「剪纸」）。
##   quad / slab   四条边都不平行的一片纸：上沿往右斜（LEAN），四个角再各挪一点，像剪刀铰的
##   sheet         三层叠一片：错开的专色 → 黑边（或白边）→ 纸面
##   ransom        标题一个字一张纸片，黑白青梅轮着来，大小、歪斜各不相同
##   burst         炸开的多角星
##   dots          网点，从一头往另一头变大
## 自绘控件（CanvasItem._draw）传 self.get_canvas_item()，StyleBox 传它拿到的 RID，画出来一模一样。

const P := preload("res://scripts/ui/palette.gd")

const LEAN := 0.16  ## 斜切：每高 1 像素，上沿往右挪多少（约 9 度，和得意黑的字一个斜度）
const LEAN_MAX := 26.0  ## 高的纸片别斜得太狠


static func lean_of(h: float) -> float:
	return minf(h * LEAN, LEAN_MAX)


## 实心多边形，边上补一圈抗锯齿（canvas 的多边形自己没有）
static func fill(ci: RID, pts: PackedVector2Array, color: Color) -> void:
	if color.a <= 0.0 or pts.size() < 3:
		return
	RenderingServer.canvas_item_add_polygon(ci, pts, PackedColorArray([color]))
	if color.a >= 0.99:
		var ring := pts.duplicate()
		ring.append(pts[0])
		RenderingServer.canvas_item_add_polyline(ci, ring, PackedColorArray([color]), 1.4, true)


static func _rnd(seed: float, i: int) -> float:
	return fposmod(sin(seed * 12.9898 + i * 78.233) * 43758.5453, 1.0) * 2.0 - 1.0


## 一片纸的四个角（左上、右上、右下、左下）。lean 是上沿往右挪的像素，rough 是每个角再乱挪多少；
## 同样大小、同样 seed 的纸片每回剪得一样，不会一帧一个样
static func quad(r: Rect2, lean: float, rough := 0.0, seed := 0.0) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	var k := seed + r.size.x * 0.013 + r.size.y * 0.029
	var j := func(i: int) -> Vector2: return Vector2(_rnd(k, i), _rnd(k, i + 7)) * rough
	return PackedVector2Array([
		Vector2(a.x + lean * 0.5, a.y) + j.call(0), Vector2(b.x + lean * 0.5, a.y) + j.call(1),
		Vector2(b.x - lean * 0.5, b.y) + j.call(2), Vector2(a.x - lean * 0.5, b.y) + j.call(3)])


static func slab(ci: RID, r: Rect2, color: Color, lean := -1.0, rough := 0.0, seed := 0.0) -> void:
	fill(ci, quad(r, lean_of(r.size.y) if lean < 0.0 else lean, rough, seed), color)


## 三层叠的一片纸。edge 是边的颜色，w 是边最窄处多宽（四个角各自再宽出去一点，不匀才像剪的）
static func sheet(ci: RID, r: Rect2, face: Color, edge: Color, block: Color, offset := Vector2(8, 8), w := 4.0, lean := -1.0, seed := 0.0) -> void:
	var l := lean_of(r.size.y) if lean < 0.0 else lean
	if block.a > 0.0 and offset != Vector2.ZERO:
		fill(ci, quad(Rect2(r.position + offset, r.size).grow(w * 0.6), l, w * 0.9, seed + 3.0), block)
	if edge.a > 0.0 and w > 0.0:
		fill(ci, quad(r.grow(w * 1.25), l, w * 0.75, seed + 1.0), edge)
	fill(ci, quad(r, l, w * 0.3, seed), face)


## 多角星：outer / inner 两个半径轮着来，每个尖儿长短不齐
static func burst(ci: RID, at: Vector2, outer: float, inner: float, points: int, color: Color, turn := 0.0, seed := 0.0, squash := 1.0) -> void:
	var pts := PackedVector2Array()
	for i in points * 2:
		var rr := (outer * (1.0 + 0.16 * _rnd(seed, i))) if i % 2 == 0 else inner
		var d := Vector2.from_angle(turn + TAU * i / (points * 2.0)) * rr
		pts.append(at + Vector2(d.x, d.y * squash))
	fill(ci, pts, color)


## 网点：在 r 里斜着排，从 from 那头（0 左 1 右 2 上 3 下）的大点收到另一头没有
static func dots(ci: RID, r: Rect2, color: Color, pitch := 16.0, from := 0, big := 0.62) -> void:
	var rows := int(r.size.y / (pitch * 0.5)) + 1
	var cols := int(r.size.x / pitch) + 1
	for y in rows:
		for x in cols:
			var p := Vector2((x + (0.5 if y % 2 == 1 else 0.0)) * pitch, y * pitch * 0.5)
			if p.x > r.size.x or p.y > r.size.y:
				continue
			var k := p.x / maxf(1.0, r.size.x) if from < 2 else p.y / maxf(1.0, r.size.y)
			if from % 2 == 0:
				k = 1.0 - k
			var rad := pitch * 0.5 * big * k
			if rad > 0.7:
				RenderingServer.canvas_item_add_circle(ci, r.position + p, rad, color)


# ---------------------------------------------------------------- 剪字 ----

## 一个字的长相：[字号倍数, 转角, 上下挪, 底色, 字色, 用哪套字]。同一句话每回一个样
static func _glyph_look(i: int, seed: float, accent: Color, on_dark: bool) -> Array:
	var kind := (i * 5 + int(absf(seed) * 7.0)) % 7
	var size := 1.0 + 0.13 * _rnd(seed, i)
	var turn := 0.075 * _rnd(seed, i + 31)
	var dy := 0.06 * _rnd(seed, i + 57)
	var bg := P.INK
	var fg := P.PAPER_HI
	match kind:
		1, 4:
			bg = P.PAPER_HI
			fg = P.INK
		2:
			bg = accent
			size += 0.1
		5:
			bg = P.PAPER_HI
			fg = accent
	if on_dark and bg == P.INK:
		bg = Color(0, 0, 0, 0) if kind == 0 else P.PAPER_HI
		fg = P.PAPER_HI if kind == 0 else P.INK
	return [size, turn, dy, bg, fg, P.display() if kind == 3 or kind == 6 else P.black()]


static func _pad(fs: float) -> float:
	return fs * 0.09


static func ransom_width(text: String, fs: int, seed := 1.0) -> float:
	var w := 0.0
	for i in text.length():
		var look := _glyph_look(i, seed, P.MEI, false)
		var f: Font = look[5]
		w += f.get_string_size(text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * look[0])).x + _pad(fs) * (2.0 if text[i] != " " else 0.0)
	return w


## 剪字标题。at 是左端、竖直正中；pop 是每个字到了没有（0 没贴上 ~ 1 贴好），传 [] 就是都贴好了。返回宽
static func ransom(c: CanvasItem, at: Vector2, text: String, fs: int, accent: Color, on_dark := false, seed := 1.0, pop: Array = []) -> float:
	var ci := c.get_canvas_item()
	var x := at.x
	for i in text.length():
		var ch := text[i]
		var look := _glyph_look(i, seed, accent, on_dark)
		var f: Font = look[5]
		var s := int(fs * look[0])
		var gw := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
		var pad := _pad(fs) if ch != " " else 0.0
		var k: float = pop[i] if i < pop.size() else 1.0
		var mid := Vector2(x + pad + gw / 2.0, at.y + fs * float(look[2]))
		x += gw + pad * 2.0
		if k <= 0.0 or ch == " ":
			continue
		var over := 1.0 + (1.0 - k) * 0.9
		c.draw_set_transform(mid, float(look[1]) + (1.0 - k) * 0.5 * _rnd(seed, i), Vector2(over, over))
		var punct := ch in "，。、；：！？·…—「」『』,.!?-~"
		var bg: Color = look[3]
		if bg.a > 0.0 and not punct:
			var box := Rect2(-gw / 2.0 - pad * 0.9, -s * 0.56, gw + pad * 1.8, s * 1.12)
			fill(ci, quad(Rect2(box.position + Vector2(4, 5), box.size), 0.0, 3.0, i + seed), Color(P.INK, 0.55 * k))
			if bg == P.INK or on_dark:
				fill(ci, quad(box.grow(1.0), s * 0.05, s * 0.05, i * 3.1 + seed), Color(bg, k))
			else:
				fill(ci, quad(box.grow(2.5), s * 0.05, s * 0.05, i * 3.1 + seed), Color(P.INK, k))
				fill(ci, quad(box.grow(-1.5), s * 0.05, s * 0.05, i * 3.1 + seed), Color(bg, k))
		var fg: Color = look[4]
		if punct:
			fg = P.PAPER_HI if on_dark else P.INK
		c.draw_string(f, Vector2(-gw / 2.0, (f.get_ascent(s) - f.get_descent(s)) / 2.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(fg, k))
	c.draw_set_transform(Vector2.ZERO)
	return x - at.x


## 放进容器里的剪字标题：一进来一个字一个字拍上去。放不下就缩字号，再放不下折成两行
class Ransom extends Control:
	const P := preload("res://scripts/ui/palette.gd")
	const Cut := preload("res://scripts/ui/cut.gd")
	var text := ""
	var fs := 72
	var accent := P.MEI
	var on_dark := false
	var center := false
	var _t := 0.0
	const EACH := 0.045
	const LAND := 0.16

	func _init(p_text: String, p_fs := 72, p_accent := P.MEI, p_on_dark := false) -> void:
		text = p_text
		fs = p_fs
		accent = p_accent
		on_dark = p_on_dark
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, fs * 1.36)

	func _ready() -> void:
		resized.connect(_fit)
		_fit()

	func _seed() -> float:
		return float(text.hash() % 97) * 0.31 + 1.0

	func _lines() -> Array:
		if size.x <= 0.0 or Cut.ransom_width(text, _size_fit(), _seed()) <= size.x:
			return [text]
		var half := int(ceil(text.length() / 2.0))
		for d in 4:  # 尽量在标点后头断
			for h in [half + d, half - d]:
				if h > 1 and h < text.length() and text[h - 1] in "，、。！？ ·":
					return [text.left(h).strip_edges(), text.substr(h).strip_edges()]
		return [text.left(half), text.substr(half)]

	func _size_fit() -> int:
		var s := fs
		while s > fs * 0.72 and size.x > 0.0 and Cut.ransom_width(text, s, _seed()) > size.x:
			s -= 2
		return s

	func _fit() -> void:
		var want := _size_fit() * 1.36 * _lines().size()
		if absf(custom_minimum_size.y - want) > 1.0:
			custom_minimum_size.y = want
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t > text.length() * EACH + LAND + 0.1:
			set_process(false)

	func _draw() -> void:
		var s := _size_fit()
		var n := 0
		var y := s * 0.68
		for line in _lines():
			var pop: Array = []
			for i in line.length():
				var k := clampf((_t - (n + i) * EACH) / LAND, 0.0, 1.0)
				pop.append(k * k * (3.0 - 2.0 * k))
			var x := (size.x - Cut.ransom_width(line, s, _seed() + n)) / 2.0 if center else 2.0
			Cut.ransom(self, Vector2(x, y), line, s, accent, on_dark, _seed() + n, pop)
			n += line.length()
			y += s * 1.36
