extends RefCounted
## 每样爱好一个小图：挑的那页上不识字、不看字也认得出是哪样。画法和 ui/icons.gd 一样，墨线底下错开半格印一块专色。
## at 是圆心，r 是半径。没画过的退回一个字的印（那条线的 mark）

const P := preload("res://scripts/ui/palette.gd")
const Kinds := ["study", "work", "read", "guitar", "piano", "sing", "huqin", "paint", "pingpong", "badminton", "run", "basketball", "football", "swim", "cook", "grow", "chess", "photo", "visit", "ink", "dance"]


static func draw(c: CanvasItem, id: String, at: Vector2, r: float, color: Color, ink := P.INK) -> void:
	var w := maxf(2.0, r * 0.085)
	var k := w / r
	var pen := Pen.new(c, at, r)
	var slip := Vector2(0.12, 0.13)
	match id:
		"study":  # 本子和铅笔
			pen.fill([[-0.7, -0.75], [0.35, -0.75], [0.35, 0.8], [-0.7, 0.8]], slip, color)
			pen.line([[-0.7, -0.75], [0.35, -0.75], [0.35, 0.8], [-0.7, 0.8], [-0.7, -0.75]], ink, k)
			for y in [-0.4, -0.08, 0.24]:
				pen.line([[-0.45, y], [0.1, y]], ink, k * 0.8)
			pen.line([[0.92, -0.6], [0.22, 0.42], [0.12, 0.72], [0.4, 0.54], [1.0, -0.42], [0.92, -0.6]], ink, k)
		"work":  # 公文包
			pen.fill([[-0.85, -0.35], [0.85, -0.35], [0.85, 0.7], [-0.85, 0.7]], slip, color)
			pen.line([[-0.85, -0.35], [0.85, -0.35], [0.85, 0.7], [-0.85, 0.7], [-0.85, -0.35]], ink, k)
			pen.line([[-0.32, -0.35], [-0.32, -0.7], [0.32, -0.7], [0.32, -0.35]], ink, k)
			pen.line([[-0.85, 0.12], [-0.14, 0.2], [0.14, 0.2], [0.85, 0.12]], ink, k)
			pen.line([[0.0, 0.06], [0.0, 0.34]], ink, k * 1.8)
		"read":  # 摊开的书
			pen.fill([[0.0, -0.45], [0.45, -0.62], [0.92, -0.5], [0.92, 0.5], [0.45, 0.4], [0.0, 0.6]], slip, color)
			for s in [-1.0, 1.0]:
				pen.line([[0.0, -0.45], [0.45 * s, -0.62], [0.92 * s, -0.5], [0.92 * s, 0.5], [0.45 * s, 0.4], [0.0, 0.6]], ink, k)
				pen.line([[0.22 * s, -0.22], [0.7 * s, -0.28]], ink, k * 0.8)
				pen.line([[0.22 * s, 0.08], [0.7 * s, 0.02]], ink, k * 0.8)
			pen.line([[0.0, -0.45], [0.0, 0.6]], ink, k)
		"guitar":
			pen.disc(Vector2(-0.38, 0.42), 0.46, slip, color)
			pen.disc(Vector2(-0.02, 0.02), 0.32, slip, color)
			pen.arc(Vector2(-0.38, 0.42), 0.46, 0.1, 5.0, ink, k)
			pen.arc(Vector2(-0.02, 0.02), 0.32, -2.65, 1.1, ink, k)
			pen.arc(Vector2(-0.26, 0.28), 0.14, 0, TAU, ink, k * 0.9)
			pen.line([[-0.18, 0.2], [0.72, -0.72]], ink, k * 2.0)
			pen.line([[0.62, -0.88], [0.9, -0.6]], ink, k * 1.8)
			pen.line([[-0.62, 0.48], [-0.42, 0.68]], ink, k * 1.3)
		"piano":  # 琴键
			pen.fill([[-0.85, -0.6], [0.85, -0.6], [0.85, 0.65], [-0.85, 0.65]], slip, color)
			pen.fill([[-0.85, -0.6], [0.85, -0.6], [0.85, 0.65], [-0.85, 0.65]], Vector2.ZERO, P.PAPER_HI)
			pen.line([[-0.85, -0.6], [0.85, -0.6], [0.85, 0.65], [-0.85, 0.65], [-0.85, -0.6]], ink, k)
			for i in 3:
				var x := -0.425 + i * 0.425
				pen.line([[x, 0.1], [x, 0.65]], ink, k)
				pen.fill([[x - 0.13, -0.6], [x + 0.13, -0.6], [x + 0.13, 0.16], [x - 0.13, 0.16]], Vector2.ZERO, ink)
		"sing":  # 张嘴，飘出两个音符
			pen.disc(Vector2(-0.35, 0.18), 0.55, slip, color)
			pen.arc(Vector2(-0.35, 0.18), 0.55, 0, TAU, ink, k)
			pen.dot(Vector2(-0.12, 0.38), 0.15, ink)
			pen.line([[-0.58, 0.02], [-0.48, -0.05], [-0.38, 0.02]], ink, k)
			pen.line([[-0.14, 0.02], [-0.05, -0.05], [0.04, 0.02]], ink, k)
			pen.note(Vector2(0.5, -0.1), 0.62, ink, k)
			pen.note(Vector2(0.14, -0.55), 0.4, ink, k)
		"huqin":
			pen.fill([[-0.5, 0.35], [0.02, 0.35], [0.02, 0.82], [-0.5, 0.82]], slip, color)
			pen.line([[-0.5, 0.35], [0.02, 0.35], [0.02, 0.82], [-0.5, 0.82], [-0.5, 0.35]], ink, k)
			pen.line([[-0.24, 0.35], [-0.24, -0.9], [-0.4, -0.96]], ink, k * 1.3)
			pen.line([[-0.5, -0.62], [-0.06, -0.62]], ink, k * 1.2)
			pen.line([[-0.5, -0.38], [-0.06, -0.38]], ink, k * 1.2)
			pen.line([[-0.6, 0.12], [0.2, 0.02], [0.92, -0.26]], ink, k)
			pen.line([[-0.6, 0.24], [0.4, 0.14], [0.92, -0.26]], ink, k * 0.7)
		"paint":  # 调色板和笔
			pen.oval(Vector2(-0.1, 0.15), Vector2(0.78, 0.6), slip, color)
			pen.ring(Vector2(-0.1, 0.15), Vector2(0.78, 0.6), ink, k)
			pen.dot(Vector2(0.24, 0.42), 0.12, P.PAPER_HI)
			pen.arc(Vector2(0.24, 0.42), 0.12, 0, TAU, ink, k * 0.8)
			for d in [Vector2(-0.55, 0.14), Vector2(-0.34, -0.16), Vector2(-0.38, 0.46)]:
				pen.dot(d, 0.1, ink)
			pen.line([[-0.02, 0.1], [0.82, -0.86]], ink, k * 1.8)
			pen.line([[-0.12, 0.22], [0.12, -0.06]], P.PAPER_HI, k * 1.4)
		"pingpong":
			pen.disc(Vector2(-0.14, -0.22), 0.58, slip, color)
			pen.arc(Vector2(-0.14, -0.22), 0.58, 0, TAU, ink, k)
			pen.line([[-0.02, 0.35], [0.24, 0.84], [0.44, 0.74], [0.24, 0.22]], ink, k)
			pen.line([[-0.66, 0.02], [0.3, 0.14]], ink, k)
			pen.arc(Vector2(0.72, 0.18), 0.17, 0, TAU, ink, k)
		"badminton":
			pen.disc(Vector2(-0.3, 0.5), 0.26, slip, color)
			pen.arc(Vector2(-0.3, 0.5), 0.26, 0.0, TAU, ink, k)
			pen.line([[-0.52, 0.34], [-0.42, -0.72], [-0.02, -0.5], [0.3, -0.58], [0.4, -0.2], [0.78, -0.02], [-0.08, 0.62]], ink, k)
			pen.line([[-0.38, 0.26], [-0.02, -0.5]], ink, k * 0.8)
			pen.line([[-0.2, 0.34], [0.4, -0.2]], ink, k * 0.8)
		"run":  # 跑着的人
			pen.disc(Vector2(0.28, -0.7), 0.19, slip, color)
			pen.arc(Vector2(0.28, -0.7), 0.19, 0, TAU, ink, k)
			pen.line([[0.16, -0.42], [-0.12, 0.14], [0.28, 0.42], [0.12, 0.88]], ink, k * 1.7)
			pen.line([[-0.12, 0.14], [-0.34, 0.5], [-0.78, 0.44]], ink, k * 1.7)
			pen.line([[-0.52, -0.02], [-0.32, -0.36], [0.14, -0.38], [0.36, -0.06], [0.7, -0.14]], ink, k * 1.5)
			for y in [-0.6, -0.2]:
				pen.line([[-0.98, y], [-0.62, y]], color, k * 1.4)
		"basketball":
			pen.disc(Vector2.ZERO, 0.8, slip, color)
			pen.arc(Vector2.ZERO, 0.8, 0, TAU, ink, k)
			pen.line([[-0.8, 0.0], [0.8, 0.0]], ink, k)
			pen.line([[0.0, -0.8], [0.0, 0.8]], ink, k)
			pen.arc(Vector2(-1.05, 0.0), 0.72, -0.82, 0.82, ink, k)
			pen.arc(Vector2(1.05, 0.0), 0.72, PI - 0.82, PI + 0.82, ink, k)
		"football":
			pen.disc(Vector2.ZERO, 0.8, slip, color)
			pen.arc(Vector2.ZERO, 0.8, 0, TAU, ink, k)
			var five := []
			for i in 5:
				var d := Vector2.from_angle(-PI / 2.0 + TAU * i / 5.0)
				five.append([d.x * 0.3, d.y * 0.3])
				pen.line([[d.x * 0.3, d.y * 0.3], [d.x * 0.56, d.y * 0.56]], ink, k)
				for s in [-0.34, 0.34]:
					var e := d.rotated(s) * 0.8
					pen.line([[d.x * 0.56, d.y * 0.56], [e.x, e.y]], ink, k)
			pen.fill(five, Vector2.ZERO, ink)
		"swim":
			pen.disc(Vector2(0.44, -0.4), 0.2, slip, color)
			pen.arc(Vector2(0.44, -0.4), 0.2, 0, TAU, ink, k)
			pen.line([[-0.72, 0.1], [0.08, -0.12], [-0.2, -0.5], [0.18, -0.7]], ink, k * 1.6)
			for row in 2:
				var wave := []
				for i in 25:
					wave.append([-0.9 + i * 0.075, 0.36 + row * 0.34 + sin(i * 0.8 + row) * 0.08])
				pen.line(wave, ink if row == 0 else color, k * 1.2)
		"cook":  # 炒勺和热气
			pen.fill([[-0.85, 0.12], [0.4, 0.12], [0.2, 0.6], [-0.65, 0.6]], slip, color)
			pen.line([[-0.85, 0.12], [0.4, 0.12], [0.2, 0.6], [-0.65, 0.6], [-0.85, 0.12]], ink, k)
			pen.line([[0.36, 0.2], [0.95, -0.02]], ink, k * 1.8)
			for x in [-0.55, -0.2, 0.15]:
				pen.line([[x, -0.12], [x + 0.1, -0.32], [x - 0.04, -0.5], [x + 0.06, -0.72]], ink, k)
		"grow":  # 花盆
			pen.fill([[-0.42, 0.3], [0.42, 0.3], [0.3, 0.85], [-0.3, 0.85]], slip, color)
			pen.line([[-0.42, 0.3], [0.42, 0.3], [0.3, 0.85], [-0.3, 0.85], [-0.42, 0.3]], ink, k)
			pen.line([[0.0, 0.3], [0.0, -0.32]], ink, k)
			pen.line([[0.0, 0.1], [0.36, -0.12], [0.44, 0.08], [0.0, 0.16]], ink, k)
			pen.line([[0.0, 0.0], [-0.34, -0.2], [-0.44, 0.0], [0.0, 0.08]], ink, k)
			for i in 5:
				var d := Vector2(0, -0.56) + Vector2.from_angle(-PI / 2.0 + TAU * i / 5.0) * 0.22
				pen.dot(d + slip * 0.5, 0.16, color)
				pen.arc(d, 0.16, 0, TAU, ink, k * 0.8)
			pen.dot(Vector2(0, -0.56), 0.1, ink)
		"chess":  # 两颗棋子
			pen.disc(Vector2(-0.26, 0.2), 0.56, slip, color)
			pen.arc(Vector2(-0.26, 0.2), 0.56, 0, TAU, ink, k)
			pen.arc(Vector2(-0.26, 0.2), 0.42, 0, TAU, ink, k * 0.7)
			pen.line([[-0.26, -0.1], [-0.26, 0.5]], ink, k * 1.2)
			pen.line([[-0.48, 0.02], [-0.04, 0.02], [-0.04, 0.24], [-0.48, 0.24], [-0.48, 0.02]], ink, k * 1.1)
			pen.dot(Vector2(0.5, -0.42), 0.36, P.PAPER_HI)
			pen.arc(Vector2(0.5, -0.42), 0.36, 0, TAU, ink, k)
			pen.arc(Vector2(0.5, -0.42), 0.24, 0, TAU, ink, k * 0.7)
		"photo":
			pen.fill([[-0.85, -0.38], [0.85, -0.38], [0.85, 0.65], [-0.85, 0.65]], slip, color)
			pen.line([[-0.85, -0.38], [-0.4, -0.38], [-0.26, -0.66], [0.26, -0.66], [0.4, -0.38], [0.85, -0.38], [0.85, 0.65], [-0.85, 0.65], [-0.85, -0.38]], ink, k)
			pen.dot(Vector2(0, 0.12), 0.36, P.PAPER_HI)
			pen.arc(Vector2(0, 0.12), 0.36, 0, TAU, ink, k)
			pen.dot(Vector2(0, 0.12), 0.14, ink)
		"visit":  # 门口两个人
			for s in [-1.0, 1.0]:
				if s > 0.0:
					pen.disc(Vector2(0.42, -0.4), 0.26, slip, color)
				pen.arc(Vector2(0.42 * s, -0.4), 0.26, 0, TAU, ink, k)
				pen.arc(Vector2(0.42 * s, 0.7), 0.46, PI, TAU, ink, k)
			pen.line([[-0.95, 0.7], [0.95, 0.7]], ink, k)
			pen.line([[-0.1, -0.85], [0.0, -0.68], [0.1, -0.85]], ink, k)
		"ink":  # 红纸条上一个写了一半的字，和一管毛笔
			pen.fill([[-0.8, -0.8], [0.16, -0.8], [0.16, 0.85], [-0.8, 0.85]], slip, color)
			pen.line([[-0.8, -0.8], [0.16, -0.8], [0.16, 0.85], [-0.8, 0.85], [-0.8, -0.8]], ink, k)
			pen.line([[-0.58, -0.3], [-0.06, -0.38]], ink, k * 2.4)
			pen.line([[-0.32, -0.62], [-0.34, 0.0], [-0.62, 0.46]], ink, k * 2.4)
			pen.line([[-0.32, 0.0], [-0.12, 0.3]], ink, k * 2.4)
			pen.line([[0.92, -0.92], [0.34, 0.08]], ink, k * 2.2)
			pen.fill([[0.22, 0.02], [0.44, 0.16], [0.2, 0.46], [-0.02, 0.66], [0.08, 0.32]], Vector2.ZERO, ink)
		"dance":  # 拉着手转的两个人，裙子甩开
			pen.fill([[0.36, -0.2], [0.62, -0.2], [0.98, 0.42], [0.16, 0.42]], slip, color)
			pen.arc(Vector2(-0.46, -0.66), 0.18, 0, TAU, ink, k)
			pen.arc(Vector2(0.48, -0.56), 0.18, 0, TAU, ink, k)
			pen.line([[-0.46, -0.4], [-0.42, 0.18], [-0.14, 0.5], [-0.3, 0.9]], ink, k * 1.7)
			pen.line([[-0.42, 0.18], [-0.66, 0.52], [-0.92, 0.84]], ink, k * 1.7)
			pen.line([[-0.46, -0.3], [-0.1, -0.72], [0.02, -0.92], [0.16, -0.7], [0.48, -0.26]], ink, k * 1.4)
			pen.line([[0.36, -0.26], [0.62, -0.26], [0.98, 0.42], [0.16, 0.42], [0.36, -0.26]], ink, k)
			pen.line([[0.42, 0.42], [0.34, 0.9]], ink, k * 1.6)
			pen.line([[0.7, 0.42], [0.92, 0.8]], ink, k * 1.6)


## 图都照圆心是原点、半径是 1 来写，落笔的时候换算过去。不用画布的缩放：抗锯齿那圈毛边会跟着放大，糊成一团
class Pen:
	var c: CanvasItem
	var at: Vector2
	var r: float

	func _init(on: CanvasItem, centre: Vector2, radius: float) -> void:
		c = on
		at = centre
		r = radius

	func _pts(list: Array) -> PackedVector2Array:
		return PackedVector2Array(list.map(func(p): return at + Vector2(p[0], p[1]) * r))

	func line(list: Array, ink: Color, k: float) -> void:
		c.draw_polyline(_pts(list), ink, k * r, true)

	func fill(list: Array, by: Vector2, color: Color) -> void:
		c.draw_colored_polygon(Transform2D(0.0, by * r) * _pts(list), color)

	func dot(p: Vector2, size: float, color: Color) -> void:
		c.draw_circle(at + p * r, size * r, color, true, -1.0, true)

	func disc(p: Vector2, size: float, by: Vector2, color: Color) -> void:
		dot(p + by, size, color)

	func arc(p: Vector2, size: float, from: float, to: float, ink: Color, k: float) -> void:
		c.draw_arc(at + p * r, size * r, from, to, 44, ink, k * r, true)

	func _round(p: Vector2, half: Vector2) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in 41:
			out.append(at + (p + Vector2.from_angle(TAU * i / 40.0) * half) * r)
		return out

	func oval(p: Vector2, half: Vector2, by: Vector2, color: Color) -> void:
		c.draw_colored_polygon(_round(p + by, half).slice(0, 40), color)

	func ring(p: Vector2, half: Vector2, ink: Color, k: float) -> void:
		c.draw_polyline(_round(p, half), ink, k * r, true)

	func note(p: Vector2, h: float, ink: Color, k: float) -> void:
		dot(p, h * 0.2, ink)
		line([[p.x + h * 0.17, p.y], [p.x + h * 0.17, p.y - h], [p.x + h * 0.55, p.y - h * 0.72]], ink, k)
