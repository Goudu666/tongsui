extends RefCounted
## 手绢包里的东西：TA 走后头一个早上打开的那一包（content/drama.yaml 的 ls_morning*）。话说到哪一样，手绢上就摆哪一样。
## 照孔版的画法：一层色、一层墨，色比墨线错开一点。都画在原点四周，边长三百来，摆在哪、多大由叫的人定（drama_ui.gd）。
const P := preload("res://scripts/ui/palette.gd")

const OFF := Vector2(4, 5)      ## 色和墨线错开多少
const LINE := 4.0
const HALF := 292.0             ## 手绢半边多长
## 句子里有这几个字，就是这一样。从上往下找头一条；对不上的不画
const KINDS := [["绿漆", "wood"], ["桌板", "plank"], ["门开着一条缝", "photo_door"], ["裤腿后头", "photo_legs"], ["三轮车", "photo_carts"], ["糖纸", "wrapper"],
	["铁皮青蛙", "frog_tin"], ["纸青蛙", "frog_paper"], ["你换过去的那只", "frog_tin"], ["手套", "gloves"], ["手表", "watch"], ["毛衣", "sweater"], ["贺卡", "card"], ["相片", "snap"],
	["车次", "letter_train"], ["一封信", "letter"], ["电话本", "phone"], ["菜单", "menu"], ["炮仗皮", "cracker"], ["化验单", "slip"], ["箭头", "slip"], ["一张纸条", "note"], ["涂掉的那行", "note"]]


static func kind_of(text: String) -> String:
	for row in KINDS:
		if text.contains(row[0]):
			return row[1]
	return ""


## 一整样：手绢摊开（open 0 到 1），东西落上去（k 0 到 1）。whose 是谁的手绢
static func draw(on: CanvasItem, what: String, whose: String, open: float, k: float, at: Vector2, big: float) -> void:
	var s := big * lerpf(0.72, 1.0, open)
	on.draw_set_transform(at, deg_to_rad(-7.0), Vector2(s, s))
	_cloth(on, whose, open)
	var drop := 1.0 - k
	on.draw_set_transform(at + Vector2(0, -46.0 * drop) * big, deg_to_rad(3.0 + 5.0 * drop), Vector2.ONE * big * (1.0 + 0.06 * drop))
	var pen := Pen.new(on, whose, k)
	pen.call("_" + what)
	on.draw_set_transform(Vector2.ZERO)


## 手绢：格子布，四个角还记着打过的结，往里卷着一点
static func _cloth(on: CanvasItem, whose: String, open: float) -> void:
	var tint := P.role_color(whose)
	var edge := PackedVector2Array()
	for side in 4:
		for i in 12:
			var u := i / 12.0
			var bend := 16.0 * sin(u * PI) + 4.0 * sin(u * 21.0 + side * 2.0)   # 边往里收一点，不是尺子裁的
			edge.append(Vector2(lerpf(-HALF, HALF, u), -HALF + bend).rotated(side * PI / 2.0))
	var under := PackedVector2Array()
	for p in edge:
		under.append(p + Vector2(12, 18))
	on.draw_colored_polygon(under, Color(0, 0, 0, 0.34 * open))
	on.draw_colored_polygon(edge, Color(P.PAPER_HI, open))
	var inside := HALF - 26.0
	for i in 7:
		var x := lerpf(-inside, inside, (i + 0.5) / 7.0)
		var wide := 34.0 if i % 2 == 0 else 12.0
		on.draw_line(Vector2(x, -inside), Vector2(x, inside), Color(tint, 0.20 * open), wide)
		on.draw_line(Vector2(-inside, x), Vector2(inside, x), Color(tint, 0.20 * open), wide)
	on.draw_rect(Rect2(-inside, -inside, inside * 2.0, inside * 2.0), Color(tint, 0.75 * open), false, 5.0)
	for i in 2:                              # 叠过的印子
		var a := i * PI / 2.0
		on.draw_line(Vector2(0, -HALF + 14).rotated(a), Vector2(0, HALF - 14).rotated(a), Color(P.INK, 0.13 * open), 3.0)
	for i in 4:                              # 系过结的四个角，翻回来一点
		var a := i * PI / 2.0
		var fold := PackedVector2Array([Vector2(-HALF + 3, -HALF + 74).rotated(a), Vector2(-HALF + 74, -HALF + 3).rotated(a), Vector2(-HALF + 62, -HALF + 66).rotated(a)])
		on.draw_colored_polygon(fold, Color(P.PAPER.lerp(tint, 0.30), open))
		fold.append(fold[0])
		on.draw_polyline(fold, Color(P.INK, 0.45 * open), 2.5, true)
	edge.append(edge[0])
	on.draw_polyline(edge, Color(P.INK, 0.75 * open), 3.5, true)


## 画东西的那支笔
class Pen extends RefCounted:
	var c: CanvasItem
	var a: float               ## 显出来几分
	var mine: Color            ## 走的那个人的颜色
	var yours: Color           ## 留下的那个人的颜色

	func _init(on: CanvasItem, whose: String, k: float) -> void:
		c = on
		a = k
		mine = P.role_color(whose)
		yours = P.role_color("mei" if whose == "qing" else "qing")

	func box(x: float, y: float, w: float, h: float) -> PackedVector2Array:
		return PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)])

	func pts(flat: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in range(0, flat.size(), 2):
			out.append(Vector2(flat[i], flat[i + 1]))
		return out

	func oval(at: Vector2, rx: float, ry: float, n := 28) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in n:
			out.append(at + Vector2(cos(TAU * i / n) * rx, sin(TAU * i / n) * ry))
		return out

	## 圆一点的边：每两个点当中再插三个
	func soft(p: PackedVector2Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		var n := p.size()
		for i in n:
			for j in 5:
				out.append(p[i].cubic_interpolate(p[(i + 1) % n], p[(i - 1 + n) % n], p[(i + 2) % n], j / 5.0))
		return out

	func shape(p: PackedVector2Array, fill: Color, ink := true, off := OFF) -> void:
		var q := PackedVector2Array()
		for v in p:
			q.append(v + off)
		c.draw_colored_polygon(q, Color(fill, fill.a * a))
		if ink:
			var r := p.duplicate()
			r.append(p[0])
			c.draw_polyline(r, Color(P.INK, a), LINE, true)

	func shade(p: PackedVector2Array) -> void:
		var q := PackedVector2Array()
		for v in p:
			q.append(v + Vector2(9, 13))
		c.draw_colored_polygon(q, Color(0, 0, 0, 0.26 * a))

	func line(flat: Array, w := LINE, tint := P.INK, k := 1.0) -> void:
		c.draw_polyline(pts(flat), Color(tint, a * k), w, true)

	func dot(at: Vector2, r: float, tint := P.INK) -> void:
		c.draw_circle(at, r, Color(tint, a), true, -1.0, true)

	func word(text: String, at: Vector2, fs: int, tint: Color) -> void:
		var f: Font = load(P.FONT_PATH) if ResourceLoader.exists(P.FONT_PATH) else P.font()
		c.draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(tint, a))

	## 看不清写的什么的一行字：一截一截的
	func scrawl(x: float, y: float, w: float, tint: Color, seed_at := 0) -> void:
		var u := x
		var i := seed_at
		while u < x + w:
			var n := 13.0 + 9.0 * float((i * 7) % 4)
			line([u, y + (i % 3) - 1.0, minf(u + n, x + w), y - (i % 2) * 2.0], 6.0, tint, 0.72)
			u += n + 9.0
			i += 1

	## 一张旧相片：白边，里头发黄
	func photo(w := 340.0, h := 246.0) -> void:
		var r := box(-w / 2, -h / 2, w, h)
		shade(r)
		shape(r, P.PAPER_HI)
		shape(box(-w / 2 + 18, -h / 2 + 18, w - 36, h - 36), Color("#D9C6A0"), false, Vector2.ZERO)

	func rim(w := 340.0, h := 246.0) -> void:
		var r := box(-w / 2 + 18, -h / 2 + 18, w - 36, h - 36)
		r.append(r[0])
		c.draw_polyline(r, Color(P.INK, 0.8 * a), 3.0, true)
		line([w / 2 - 46, -h / 2, w / 2, -h / 2 + 40], 2.5, P.INK, 0.35)          # 折过一个角

	## 相片里的孩子：脑袋和身子，看不清脸
	func kid(at: Vector2, s: float, tint: Color) -> void:
		shape(soft(pts([at.x - 20 * s, at.y + 60 * s, at.x - 17 * s, at.y + 20 * s, at.x + 17 * s, at.y + 20 * s, at.x + 20 * s, at.y + 60 * s])), tint)
		shape(oval(at, 21 * s, 22 * s), Color("#F0D9BC"))
		shape(soft(pts([at.x - 22 * s, at.y - 1 * s, at.x - 17 * s, at.y - 23 * s, at.x + 6 * s, at.y - 27 * s, at.x + 23 * s, at.y - 10 * s, at.x + 20 * s, at.y - 2 * s, at.x, at.y - 9 * s])), P.INK, false, Vector2.ZERO)

	func _wood() -> void:
		var r := pts([-150, -46, 132, -62, 150, -40, 152, 58, 128, 70, -146, 62, -156, 40, -138, 12])
		shade(r)
		shape(r, Color("#B98A5C"))
		for y in [-28.0, 6.0, 34.0]:
			line([-132, y + 6, -40, y, 60, y + 4, 136, y - 4], 2.5, Color("#7A5233"), 0.8)
		for q in [[-128, -40, -40, -52, -22, -20, -60, 2, -30, 24, -118, 30], [20, -56, 128, -56, 138, -10, 92, 4, 60, -24], [60, 40, 128, 32, 122, 60, 74, 62]]:
			shape(pts(q), Color("#5E8A6A"), false)
		line([-90, -18, -84, 8, -92, 24], 3.0, P.INK, 0.6)
		line([152, -10, 118, -6, 104, 4], 3.0, P.INK, 0.6)

	func _plank() -> void:
		var r := pts([-160, -58, 148, -66, 160, 48, 120, 62, 92, 50, 40, 66, -152, 60])
		shade(r)
		shape(r, Color("#8E5E3C"))
		for y in [-34.0, -4.0, 28.0]:
			line([-146, y, -30, y + 5, 60, y - 3, 146, y + 2], 2.5, Color("#5B3A26"), 0.9)
		for o in [[-78.0, -18.0, 40.0, 30.0], [44.0, 14.0, 52.0, 34.0]]:                    # 碗底留下的圈，油渗进去了
			var ring := oval(Vector2(o[0], o[1]), o[2], o[3])
			shape(ring, Color(P.INK, 0.16), false, Vector2.ZERO)
			ring.append(ring[0])
			c.draw_polyline(ring, Color("#4B2E1E", 0.8 * a), 5.0, true)
		dot(Vector2(124, -44), 6.0)

	func _photo_door() -> void:
		photo()
		shape(box(-60, -92, 120, 188), Color("#6E8F74"), true, Vector2.ZERO)            # 门框里
		shape(box(-30, -92, 40, 188), Color("#3A3630"), false, Vector2.ZERO)             # 那条缝
		shape(pts([10, -6, -2, -8, -14, 0, -19, 18, -16, 36, -4, 48, 10, 50]), Color("#F0D9BC"), false, Vector2.ZERO)     # 半张脸
		shape(pts([10, -10, -4, -13, -18, -3, -20, 14, -8, 4, 10, 6]), P.INK, false, Vector2.ZERO)
		dot(Vector2(-3, 21), 4.0)
		shape(pts([10, 52, -12, 54, -18, 96, 10, 96]), yours, false, Vector2.ZERO)
		line([-30, -92, -30, 96], 3.0)
		line([10, -92, 10, 96], 3.0)
		dot(Vector2(24, 10), 5.0)
		line([-152, 96, 152, 96], 3.0)
		shape(box(92, 46, 40, 50), yours, true, Vector2(2, 2))
		rim()

	func _photo_legs() -> void:
		photo()
		for x in [-112.0, -48.0, 74.0]:
			shape(pts([x, -104, x + 46, -104, x + 40, 92, x + 6, 92]), Color("#5C6470") if x < 0 else Color("#7B6A55"), true, Vector2(2, 2))
		kid(Vector2(22, 26), 1.05, yours)
		shape(pts([-48, -104, -2, -104, -8, 92, -42, 92]), Color("#5C6470"), true, Vector2(2, 2))
		line([-152, 92, 152, 92], 3.0)
		rim()

	func _photo_carts() -> void:
		photo()
		line([-152, 82, 152, 82], 3.0)
		shape(soft(pts([-134, 58, -128, 28, -98, 22, -84, 0, -44, 2, -32, 28, -14, 34, -16, 60])), mine, true, Vector2(2, 2))
		for x in [-106.0, -40.0]:
			dot(Vector2(x, 66), 15.0)
			dot(Vector2(x, 66), 6.0, P.PAPER_HI)
		kid(Vector2(-66, -26), 0.86, yours)
		line([28, 64, 66, 26, 112, 30, 124, 64], 5.0)
		line([112, 30, 120, 2, 104, 0], 5.0)
		for x in [30.0, 58.0, 124.0]:
			c.draw_arc(Vector2(x, 66), 15.0, 0, TAU, 24, Color(P.INK, a), 4.5, true)
		kid(Vector2(72, -30), 0.86, mine)
		rim()

	func _wrapper() -> void:
		var r := pts([-168, -56, -140, -70, -112, -46, -84, -60, 84, -62, 112, -44, 142, -70, 170, -52, 158, 0, 170, 54, 140, 68, 112, 46, 84, 60, -84, 62, -112, 44, -142, 70, -170, 50, -156, 0])
		shade(r)
		shape(r, Color("#E8C15A"))
		shape(box(-84, -58, 168, 116), Color("#D9485F"), false)
		shape(oval(Vector2.ZERO, 52, 40), P.PAPER_HI, true, Vector2(2, 2))
		shape(oval(Vector2(0, 2), 22, 20), Color("#D9485F"), false, Vector2.ZERO)
		for v in [Vector2(-9, -16), Vector2(9, -16)]:                              # 两片叶子一颗山楂
			line([0, -16, v.x * 2.0, v.y - 8], 5.0, Color("#2E8B7A"))
		for x in [-126.0, 126.0]:
			line([x, -46, x * 0.95, 0, x, 46], 2.5, P.INK, 0.5)
		for x in [-54.0, 40.0]:
			line([x, -58, x + 8, 0, x - 4, 58], 2.0, P.PAPER_HI, 0.7)

	func _frog_tin() -> void:
		var body := soft(pts([-104, 40, -112, -8, -70, -52, -8, -66, 58, -50, 104, -10, 108, 34, 60, 60, -52, 62]))
		shade(body)
		for s in [-1.0, 1.0]:                                                       # 四条腿
			shape(soft(pts([s * 84, 8, s * 146, -6, s * 156, 44, s * 116, 74, s * 92, 58])), Color("#6D9A5E"))
			shape(soft(pts([s * 58, 40, s * 96, 70, s * 80, 92, s * 40, 72])), Color("#6D9A5E"))
		shape(body, Color("#7FAE68"))
		shape(soft(pts([-54, 34, -20, 8, 30, 8, 60, 34, 20, 56, -30, 56])), Color("#E6D9A8"), false)
		for q in [[-80, -22, -52, -40, -44, -20, -70, -4], [22, -50, 52, -42, 40, -22], [74, 8, 96, 6, 92, 28, 72, 26]]:   # 漆掉了，露着铁
			shape(pts(q), Color("#A9A79C"), false, Vector2.ZERO)
		for x in [-42.0, 36.0]:
			shape(oval(Vector2(x, -64), 24, 24), Color("#E8C15A"))
			dot(Vector2(x + 3, -62), 10.0)
		line([-30, 2, 0, 12, 34, 0], 4.0)
		line([108, 8, 150, -34], 6.0)                                              # 发条钥匙
		shape(oval(Vector2(164, -48), 21, 14), Color("#C9A25A"))
		shape(oval(Vector2(140, -58), 17, 12), Color("#C9A25A"))

	func _frog_paper() -> void:
		var r := pts([0, -104, 64, -34, 142, -58, 104, 10, 146, 82, 58, 60, 0, 88, -58, 60, -146, 82, -104, 10, -142, -58, -64, -34])
		shade(r)
		shape(r, P.PAPER_HI)
		shape(pts([0, -104, 64, -34, 0, 0, -64, -34]), Color(yours, 0.32), false, Vector2.ZERO)
		shape(pts([0, 0, 58, 60, 0, 88, -58, 60]), Color(P.INK, 0.10), false, Vector2.ZERO)
		for q in [[0, -104, 0, 88], [-64, -34, 58, 60], [64, -34, -58, 60], [-104, 10, 104, 10]]:
			line(q, 2.5, P.INK, 0.55)
		for x in [-26.0, 26.0]:
			dot(Vector2(x, -56), 6.0)
		for y in [-10.0, 26.0]:                                                      # 作业本的格子
			line([-88, y, 88, y], 1.5, yours, 0.5)

	func _gloves() -> void:
		for s in [-1.0, 1.0]:
			var hand := soft(pts([s * 22, 108, s * 18, 26, s * 10, -40, s * 24, -98, s * 44, -100, s * 50, -44, s * 56, -112, s * 78, -114, s * 80, -44, s * 92, -104, s * 112, -100, s * 108, -32, s * 122, -76, s * 140, -68, s * 132, 4, s * 116, 34, s * 108, 108]))
			shade(hand)
			shape(hand, yours.lerp(P.PAPER, 0.12))
			shape(box(minf(s * 18, s * 112), 74, 94, 38), yours.darkened(0.22), true)
			for i in 6:
				line([s * (28 + i * 14), 78, s * (28 + i * 14), 108], 2.5, P.INK, 0.55)
			for i in 5:                                                                # 一针一针的
				for j in 5:
					var x: float = s * (34.0 + i * 17.0)
					line([x - 5, -26 + j * 20, x, -20 + j * 20, x + 5, -26 + j * 20], 2.5, P.PAPER_HI, 0.45)
		for i in 3:                                                                  # 食指补过三回，三种线
			var tint: Color = [P.PAPER_HI, Color("#E8C15A"), mine][i]
			shape(pts([25, -92 + i * 20, 46, -93 + i * 20, 47, -78 + i * 20, 24, -77 + i * 20]), tint, true, Vector2(1, 1))

	func _watch() -> void:
		for s in [-1.0, 1.0]:
			var strap := pts([-32, s * 60, 32, s * 60, 26, s * 168, -26, s * 168])
			shade(strap)
			shape(strap, Color("#7A4B30"))
			line([-14, s * 74, -12, s * 158], 6.0, Color("#C99668"), 0.8)                # 磨亮的地方
			line([-23, s * 72, -19, s * 160], 2.0, P.PAPER_HI, 0.5)
			line([23, s * 72, 19, s * 160], 2.0, P.PAPER_HI, 0.5)
		for y in [104.0, 126.0, 146.0]:
			dot(Vector2(0, y), 4.5)
		shape(oval(Vector2(82, 0), 11, 13), Color("#C9A25A"))
		shape(oval(Vector2.ZERO, 78, 78, 40), Color("#C9A25A"))
		shape(oval(Vector2.ZERO, 62, 62, 40), P.PAPER_HI, true, Vector2.ZERO)
		for i in 12:
			var d := Vector2.UP.rotated(TAU * i / 12.0)
			c.draw_line(d * 50.0, d * (40.0 if i % 3 == 0 else 45.0), Color(P.INK, a), 4.0, true)
		c.draw_line(Vector2.ZERO, Vector2.UP.rotated(TAU * 8.2 / 12.0) * 28.0, Color(P.INK, a), 6.0, true)
		c.draw_line(Vector2.ZERO, Vector2.UP.rotated(TAU * 0.2) * 41.0, Color(P.INK, a), 4.0, true)
		dot(Vector2.ZERO, 5.0)
		line([-34, -34, -8, -16, -14, 4], 2.0, P.INK, 0.4)                             # 玻璃裂了一道

	func _sweater() -> void:
		var body := pts([-150, 104, -146, -36, -118, -72, -46, -92, 46, -92, 118, -72, 146, -36, 150, 104])
		shade(body)
		shape(body, yours.lerp(P.PAPER, 0.18))
		for i in 8:
			for j in 7:
				var x := -112.0 + i * 32.0
				var y := -42.0 + j * 20.0
				if absf(x) < 118 - maxf(0.0, -y) * 0.4:
					line([x - 9, y, x, y + 8, x + 9, y], 3.0, P.PAPER_HI, 0.40)
		shape(soft(pts([-52, -94, -30, -66, 30, -66, 52, -94, 26, -106, -26, -106])), yours.darkened(0.30))
		for s in [-1.0, 1.0]:                                                        # 两只袖子叠在前头；接的那截是另一种线
			shape(pts([s * 146, -36, s * 118, -66, s * 96, -30, s * 14, 56, s * 38, 84]), yours.lerp(P.PAPER, 0.06))
			shape(pts([s * 14, 56, s * 38, 84, s * 4, 104, s * -16, 78]), mine.lerp(P.PAPER, 0.15))
		line([-150, 88, 150, 88], 3.0, P.INK, 0.5)

	func sheet(w: float, h: float, tint := P.PAPER_HI, folds := 2) -> void:
		var r := box(-w / 2, -h / 2, w, h)
		shade(r)
		shape(r, tint)
		for i in folds:
			var y := lerpf(-h / 2, h / 2, (i + 1.0) / (folds + 1.0))
			line([-w / 2, y, w / 2, y], 5.0, Color("#CDBB95"), 0.7)
			line([-w / 2, y + 3, w / 2, y + 3], 1.5, P.INK, 0.3)

	func _letter() -> void:
		sheet(300, 330)
		for i in 7:
			scrawl(-122, -118 + i * 38, 244 if i < 6 else 90, yours, i * 3)

	func _letter_train() -> void:
		sheet(300, 330)
		for i in 5:
			scrawl(-122, -122 + i * 34, 244, yours, i * 3)
		word("1487 次", Vector2(-72, 98), 42, yours)
		for i in 3:                                                                  # 拿铅笔圈了三道
			var ring := oval(Vector2(-2, 84), 100 + i * 7, 35 + i * 5, 36)
			ring.append(ring[0])
			c.draw_polyline(ring, Color(P.INK, 0.55 * a), 3.0, true)

	func _snap() -> void:
		photo(330, 230)
		shape(box(-165, -115, 330, 230), Color("#EFE3C6"), true, Vector2.ZERO)            # 背面朝上
		scrawl(-60, 20, 150, mine, 2)
		scrawl(-10, 58, 100, mine, 5)
		for v in [Vector2(-150, -100), Vector2(150, -100), Vector2(-150, 100), Vector2(150, 100)]:
			dot(v, 4.0, Color("#B79A66"))

	func _card() -> void:
		var r := box(-140, -170, 280, 340)
		shade(r)
		shape(r, Color("#C8394B"))
		shape(box(-118, -148, 236, 200), Color("#E8C15A"), false, Vector2(2, 2))
		for i in 8:                                                                   # 印好的那朵花
			shape(oval(Vector2(0, -48) + Vector2(44, 0).rotated(TAU * i / 8.0), 27, 27), Color("#D9485F"), true, Vector2(2, 2))
		dot(Vector2(0, -48), 24.0, P.PAPER_HI)
		for i in 2:
			line([-92, 86 + i * 26, 60, 86 + i * 26], 7.0, Color("#E8C15A"), 0.9)
		scrawl(56, 146, 64, P.PAPER_HI, 1)

	func _phone() -> void:
		var r := pts([-124, -168, 128, -164, 130, 166, 90, 156, 60, 170, 14, 154, -30, 168, -80, 156, -126, 166])
		shade(r)
		shape(r, P.PAPER_HI)
		for i in 8:
			line([-112, -120 + i * 36, 116, -120 + i * 36], 1.5, yours, 0.6)
		line([-20, -160, -20, 150], 1.5, yours, 0.6)
		for i in 6:
			if i != 2:
				scrawl(-108, -130 + i * 36, 60, Color(P.INK, 0.45), i)
				scrawl(-6, -130 + i * 36, 104, Color(P.INK, 0.45), i + 4)
		word("27 65 13", Vector2(-10, -46), 27, yours)                                    # 那串歪歪扭扭的
		scrawl(-108, -58, 64, yours, 3)
		line([-6, -36, 40, -32, 108, -38], 4.0, mine)

	func _menu() -> void:
		sheet(280, 344, Color("#F1E3C0"), 1)
		line([-122, -154, 122, -154, 122, 154, -122, 154, -122, -154], 2.5, Color("#B0623A"), 0.7)
		word("欠一顿", Vector2(-93, 26), 62, yours)
		shape(oval(Vector2(76, 108), 40, 32), Color("#C98A3A", 0.30), false, Vector2.ZERO)     # 油点子
		shape(oval(Vector2(28, 134), 13, 10), Color("#C98A3A", 0.30), false, Vector2.ZERO)

	func _cracker() -> void:
		var r := box(-130, -160, 260, 320)
		shade(r)
		shape(r, P.PAPER_HI)
		shape(box(-130, -160, 260, 54), Color("#C8394B"), true, Vector2(2, 2))
		for y in 4:
			for x in 6:
				dot(Vector2(-102 + x * 41, -74 + y * 60), 5.0, Color("#B9AE98"))
		var skin := pts([-86, -20, -52, -48, -30, -34, 8, -56, 46, -30, 88, -36, 74, 4, 94, 34, 42, 42, 12, 66, -22, 44, -70, 54, -64, 18])
		shape(skin, Color("#D0303F"))
		line([-62, 18, -10, -6, 60, -14], 3.0, Color("#7E1722"), 0.9)
		line([-34, 36, 14, 22, 58, 24], 3.0, Color("#7E1722"), 0.9)
		line([-40, -24, -6, -28], 4.0, Color("#E8C15A"), 0.9)

	func _note() -> void:
		sheet(320, 250, P.PAPER_HI, 1)
		line([0, -125, 0, 125], 5.0, Color("#CDBB95"), 0.7)
		for i in 3:
			scrawl(-134, -82 + i * 44, 268 if i < 2 else 150, yours, i * 3)
		scrawl(-134, 88, 190, yours, 7)                                                 # 底下涂掉的那行
		for i in 9:
			line([-140 + i * 22, 74, -118 + i * 22, 100, -128 + i * 22, 76], 4.5, yours, 0.75)

	func _slip() -> void:
		sheet(250, 340, Color("#F3EFE4"), 2)
		line([-108, -112, 108, -112], 4.0)
		scrawl(-70, -138, 140, P.INK, 1)
		for i in 6:
			scrawl(-108, -82 + i * 38, 76, Color(P.INK, 0.6), i)
			scrawl(4, -82 + i * 38, 40, Color(P.INK, 0.6), i + 3)
		line([84, 44, 84, 4, 72, 20], 7.0, Color("#C8394B"))                               # 那个箭头
		line([84, 4, 96, 20], 7.0, Color("#C8394B"))
