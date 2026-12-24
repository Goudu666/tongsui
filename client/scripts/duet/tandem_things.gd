extends RefCounted
## 「一二三」第二批的十一样东西（第一批六样画在 tandem_stage.gd 里）。
## 坐标和那边一样：原点在地面往上 floor_y，hl / hr 是两只手。go 是齐了以后走到几成（0~1，落定时会过一点头），t 是台子的钟。
## 不全是往上抬：拔河往后坐，推车往前走，拧被罩拧紧，摇绳抡起来。MOVE 是两只手跟着挪多少，别的动静各画各的。

const P := preload("res://scripts/ui/palette.gd")
const HAND_R := 50.0
const WOOD := Color("#B98A5A")

## 齐了以后两只手挪到哪儿。没登记的往上抬
const UP := Vector2(0, -46)
const MOVE := {
	"rope": Vector2(-64, 0), "swing": Vector2.ZERO, "cart": Vector2(0, -26), "car": Vector2(0, -16), "round": Vector2(0, -30), "tree": Vector2(0, -34),
	"banner": Vector2(0, -34), "twist": Vector2.ZERO,
}


static func move(thing: String) -> Vector2:
	return MOVE.get(thing, UP)


static func has(thing: String) -> bool:
	return thing in ["rope", "bucket", "swing", "cart", "banner", "mat", "twist", "car", "tree", "round", "hands"]


static func _block() -> Color:
	return Color(P.QING, 0.55).lerp(Color(P.MEI, 0.55), 0.5)


## 一块纸：错开的色块、亮纸、墨线
static func _poly(c: Control, pts: PackedVector2Array, face := P.PAPER_HI, line := 3.0, off := 7.0, block := Color(0, 0, 0, 0)) -> void:
	var sh := PackedVector2Array()
	for p in pts:
		sh.append(p + Vector2(off, off))
	if off > 0.0:
		c.draw_colored_polygon(sh, _block() if block.a <= 0.0 else block)
	c.draw_colored_polygon(pts, face)
	var ring := PackedVector2Array(pts)
	ring.append(pts[0])
	c.draw_polyline(ring, P.INK, line, true)


static func _rect(c: Control, r: Rect2, face := P.PAPER_HI, off := 7.0) -> void:
	_poly(c, PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]), face, 3.0, off)


static func _ellipse(at: Vector2, rx: float, ry: float, tilt := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 48:
		out.append(at + Vector2(cos(TAU * i / 48.0) * rx, sin(TAU * i / 48.0) * ry).rotated(tilt))
	return out


## 一根绳：墨线包着麻绳，上头一道道斜纹
static func _cord(c: Control, pts: PackedVector2Array, w := 13.0) -> void:
	c.draw_polyline(pts, P.INK, w, true)
	c.draw_polyline(pts, WOOD, w - 6.0, true)
	for i in range(1, pts.size() - 1):
		var d := (pts[i + 1] - pts[i - 1]).normalized()
		var n := d.orthogonal() * (w * 0.5 - 2.0)
		c.draw_line(pts[i] - n - d * 3.0, pts[i] + n + d * 3.0, Color(P.INK, 0.55), 1.5, true)


## 两点之间一条往下坠的线
static func _hang(a: Vector2, b: Vector2, sag: float, n := 24) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n + 1:
		var k := float(i) / n
		pts.append(a.lerp(b, k) + Vector2(0, sag * (1.0 - pow(2.0 * k - 1.0, 2.0))))
	return pts


static func _dust(c: Control, at: Vector2, go: float, side := -1.0) -> void:
	if go <= 0.0:
		return
	var a := clampf(1.3 - go, 0.0, 1.0) * 0.6 + 0.2
	for i in 4:
		c.draw_arc(at + Vector2(side * (10.0 + i * 20.0) * go, -7.0 - (i % 2) * 7.0), 7.0 + i * 2.5, 0, TAU, 20, Color(P.INK, a), 2.0, true)


static func draw(c: Control, thing: String, hl: Vector2, hr: Vector2, floor_y: float, go: float, t: float) -> void:
	var il := hl + Vector2(HAND_R * 0.7, 0)  # 手朝里的那一侧
	var ir := hr - Vector2(HAND_R * 0.7, 0)
	match thing:
		"rope":
			# 拔河：两个人都在这一头，绳子从右边出去，对面在画外。红布条要过地上那道白线
			var tail := hl + Vector2(-92, 74)
			c.draw_line(Vector2(hr.x + 96 - move(thing).x * go, floor_y - 2), Vector2(hr.x + 74 - move(thing).x * go, floor_y + 16), P.INK, 9.0, true)
			c.draw_line(Vector2(hr.x + 96 - move(thing).x * go, floor_y - 2), Vector2(hr.x + 74 - move(thing).x * go, floor_y + 16), P.PAPER_HI, 5.0, true)
			var pts := PackedVector2Array([tail, hl + Vector2(-56, 26)])
			var far := hr + Vector2(230 + 64.0 * go, 0)
			var shiver := sin(t * 21.0) * 1.6
			for i in 25:
				pts.append(hl.lerp(far, i / 24.0) + Vector2(0, shiver * (1.0 if i % 2 else -1.0)))
			_cord(c, pts)
			var knot := hr + Vector2(122, 0)
			var wave := sin(t * 5.0) * 5.0
			_poly(c, PackedVector2Array([knot + Vector2(-9, 4), knot + Vector2(9, 4), knot + Vector2(20 + wave, 62), knot + Vector2(3 + wave, 50), knot + Vector2(-13 + wave, 64)]), P.MEI, 2.5, 0.0)
			c.draw_circle(knot, 11.0, P.MEI, true, -1.0, true)
			c.draw_arc(knot, 11.0, 0, TAU, 20, P.INK, 2.5, true)
			for h in [hl, hr]:  # 脚蹬在地上的两道印
				c.draw_line(Vector2(h.x + 34, floor_y), Vector2(h.x + 34 + 58.0 * go + 12.0, floor_y), Color(P.INK, 0.6), 5.0, true)
				_dust(c, Vector2(h.x + 40, floor_y), go, 1.0)
		"bucket":
			# 一根棍子穿过桶梁，水平着桶沿
			var stick := _hang(il, ir, 12.0)
			var mid := stick[12]
			var top := floor_y - 78.0
			var hoop := PackedVector2Array()  # 桶梁：套在棍子上
			for i in 25:
				var ha := PI + PI * i / 24.0
				hoop.append(Vector2(cos(ha) * 72.0, top + 2.0 + sin(ha) * (top - mid.y + 9.0)))
			_poly(c, PackedVector2Array([Vector2(-76, top), Vector2(76, top), Vector2(56, floor_y), Vector2(-56, floor_y)]))
			for k in [0.3, 0.76]:
				var hx := lerpf(76, 56, k)
				c.draw_line(Vector2(-hx, lerpf(top, floor_y, k)), Vector2(hx, lerpf(top, floor_y, k)), Color(P.INK, 0.55), 2.5, true)
			var slosh := sin(t * 3.2) * (0.03 + 0.04 * go)
			_poly(c, _ellipse(Vector2(0, top), 76, 17), P.PAPER_HI, 3.0, 0.0)
			_poly(c, _ellipse(Vector2(0, top + 1), 67, 12, slosh), Color(P.QING, 0.75).lerp(P.PAPER_HI, 0.2), 2.0, 0.0)
			c.draw_arc(Vector2(-12, top + 1), 24.0, PI * 1.1, PI * 1.7, 12, P.PAPER_HI, 2.5, true)
			c.draw_polyline(stick, P.INK, 12.0, true)
			c.draw_polyline(stick, WOOD, 6.0, true)
			c.draw_polyline(hoop, P.INK, 4.5, true)
		"swing":
			# 大绳：没数齐的时候拖在地上，齐了抡起来，一圈一圈
			var turn := t * 7.5
			var sag := lerpf(118.0 + 4.0 * sin(t * 2.0), 118.0 * cos(turn), clampf(go, 0.0, 1.0))
			if go > 0.0:  # 抡过去的影子
				for i in 4:
					var ghost := 118.0 * cos(turn - 0.3 * (i + 1))
					c.draw_polyline(_hang(il, ir, ghost * clampf(go, 0.0, 1.0)), Color(P.QING if i % 2 else P.MEI, 0.5 - i * 0.1), 5.0, true)
			else:
				for x in [-90.0, 90.0]:
					c.draw_arc(Vector2(x, floor_y + 4), 24.0, PI * 1.15, PI * 1.85, 10, Color(P.INK, 0.35), 2.0, true)
			_cord(c, _hang(il, ir, sag), 11.0)
			# 地上一双脚印：该跳进来的地方
			for x in [-17.0, 17.0]:
				_poly(c, _ellipse(Vector2(x, floor_y + 13), 11, 5), Color(P.INK, 0.25), 1.5, 0.0)
		"cart":
			# 收废品的三轮，从后头看：两个轱辘、车斗、码得比人高的纸壳。齐了往坡上走，越走越小
			var k := 1.0 - 0.13 * go
			var at := Vector2(0, floor_y - 18.0 * go)
			var B := func(x: float, up: float) -> Vector2: return at + Vector2(x, -up) * k
			for x in [-112.0, 112.0]:
				_poly(c, _ellipse(B.call(x, 34), 13 * k, 34 * k), P.INK_MID, 3.0, 0.0)
				c.draw_line(B.call(x, 58), B.call(x, 10), Color(P.PAPER_HI, 0.8), 2.0, true)
			c.draw_line(B.call(-112, 34), B.call(112, 34), P.INK, 6.0, true)
			var wob := sin(t * 2.6) * 1.5
			for i in 5:  # 纸壳一摞一摞，绳子捆着
				var w2: float = [96.0, 104.0, 90.0, 99.0, 82.0][i]
				var x0: float = [-3.0, 4.0, -5.0, 3.0, -2.0][i] + wob * i * 0.6
				var y0 := 88.0 + i * 19.0
				_poly(c, PackedVector2Array([B.call(x0 - w2, y0 + 18), B.call(x0 + w2, y0 + 18), B.call(x0 + w2, y0), B.call(x0 - w2, y0)]), P.PAPER_HI if i % 2 else P.PAPER_DARK, 2.5, 5.0)
				for j in 7:
					var fx := x0 - w2 + 16.0 + j * (w2 * 2.0 - 32.0) / 6.0
					c.draw_line(B.call(fx, y0 + 4), B.call(fx + 6, y0 + 14), Color(P.INK, 0.28), 1.5, true)
			for x in [-46.0, 46.0]:
				c.draw_line(B.call(x, 182), B.call(x, 88), P.MEI, 3.5, true)
			_poly(c, PackedVector2Array([B.call(-124, 90), B.call(124, 90), B.call(116, 48), B.call(-116, 48)]), WOOD.lerp(P.PAPER_HI, 0.45))
			c.draw_line(B.call(-120, 69), B.call(120, 69), Color(P.INK, 0.5), 2.0, true)
			_push(c, hl, hr, B.call(-122, 72), B.call(122, 72))
			_dust(c, at + Vector2(-112, 0), go)
			_dust(c, at + Vector2(112, 0), go, 1.0)
		"car":
			# 一辆面包车的屁股：后窗、车灯、牌子，车顶上搁着两个包。着了就冒一股烟
			var k2 := 0.84 - 0.12 * go
			var shake := sin(t * 34.0) * 1.6 * clampf(go, 0.0, 1.0)
			var at2 := Vector2(shake, floor_y - 10.0 * go)
			var C := func(x: float, up: float) -> Vector2: return at2 + Vector2(x, -up) * k2
			for x in [-94.0, 94.0]:
				_poly(c, PackedVector2Array([C.call(x - 17, 36), C.call(x + 17, 36), C.call(x + 17, 0), C.call(x - 17, 0)]), P.INK_MID, 3.0, 0.0)
			_poly(c, PackedVector2Array([C.call(-126, 24), C.call(-128, 100), C.call(-104, 174), C.call(-88, 184), C.call(88, 184), C.call(104, 174), C.call(128, 100), C.call(126, 24)]))
			_poly(c, PackedVector2Array([C.call(-92, 166), C.call(92, 166), C.call(106, 112), C.call(-106, 112)]), Color(P.QING, 0.55).lerp(P.PAPER_HI, 0.35), 2.5, 0.0)
			c.draw_line(C.call(-52, 158), C.call(-74, 118), Color(P.PAPER_HI, 0.9), 5.0, true)
			for x in [-112.0, 112.0]:
				_poly(c, PackedVector2Array([C.call(x - 9, 94), C.call(x + 9, 94), C.call(x + 9, 62), C.call(x - 9, 62)]), P.MEI, 2.5, 0.0)
			_poly(c, PackedVector2Array([C.call(-34, 72), C.call(34, 72), C.call(34, 50), C.call(-34, 50)]), P.PAPER_DARK, 2.0, 0.0)
			c.draw_line(C.call(-122, 38), C.call(122, 38), P.INK, 4.0, true)
			# 车顶上的两个包：一青一梅
			for i in 2:
				var bx := -40.0 + i * 74.0
				var face := P.QING if i == 0 else P.MEI
				c.draw_arc(C.call(bx, 212), 12.0, PI, TAU, 14, P.INK, 3.5, true)
				_poly(c, PackedVector2Array([C.call(bx - 25, 210), C.call(bx + 25, 210), C.call(bx + 29, 184), C.call(bx - 29, 184)]), face, 2.5, 0.0)
			_push(c, hl, hr, C.call(-127, 86), C.call(127, 86))
			if go > 0.0:
				for i in 4:
					var puff := fmod(t * 0.9 + i * 0.25, 1.0)
					c.draw_arc(C.call(74, 18) + Vector2(26 + puff * 74, 4 - puff * 34), 6.0 + puff * 17.0, 0, TAU, 24, Color(P.INK, 0.7 * (1.0 - puff)), 3.0, true)
		"banner":
			# 一条红布横幅：绳子松着就耷拉，一块儿拉就绷平
			var g := clampf(go, 0.0, 1.0)
			var a0 := il + Vector2(46, 0)
			var a1 := ir - Vector2(46, 0)
			var up := PackedVector2Array()
			var down := PackedVector2Array()
			for i in 33:
				var k3 := i / 32.0
				var bow := (1.0 - pow(2.0 * k3 - 1.0, 2.0)) * lerpf(46.0, 3.0, g)
				var flap := sin(t * 3.0 + k3 * 13.0) * lerpf(5.0, 2.0, g)
				var p := a0.lerp(a1, k3) + Vector2(0, bow - 34.0 + flap)
				up.append(p)
				down.append(p + Vector2(0, 74.0))
			var cloth := PackedVector2Array(up)
			for i in range(down.size() - 1, -1, -1):
				cloth.append(down[i])
			_poly(c, cloth, P.MEI, 3.0, 7.0, Color(P.INK, 0.25))
			for e in [[il, up[0], down[0]], [ir, up[32], down[32]]]:
				c.draw_line(e[0], e[1], P.INK, 4.0, true)
				c.draw_line(e[0], e[2], P.INK, 4.0, true)
			var f := P.font()
			var words := "友谊第一"
			for i in 4:
				var ix := 5 + i * 7
				var wp: Vector2 = (up[ix] + down[ix]) / 2.0
				var ang := (up[ix + 1] - up[ix - 1]).angle()
				c.draw_set_transform_matrix(c.get_meta("tandem_base", Transform2D()) * Transform2D(ang, wp))
				var ww := f.get_string_size(words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
				c.draw_string(f, Vector2(-ww / 2.0, 17), words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 46, P.PAPER_HI)
			c.draw_set_transform_matrix(c.get_meta("tandem_base", Transform2D()))
		"mat":
			# 跳高的大垫子：厚，当中塌下去
			var a2 := il + Vector2(4, -34)
			var a3 := ir + Vector2(-4, -34)
			var topl := _hang(a2, a3, 40.0 - 8.0 * go)
			var body := PackedVector2Array(topl)
			for i in range(topl.size() - 1, -1, -1):
				body.append(topl[i] + Vector2(0, 84))
			_poly(c, body, Color(P.QING, 1.0).lerp(P.PAPER_HI, 0.35))
			var seam := PackedVector2Array()
			for p2 in topl:
				seam.append(p2 + Vector2(0, 22))
			c.draw_polyline(seam, P.INK, 2.5, true)
			for i in [4, 9, 15, 20]:  # 提手和压出来的褶
				c.draw_arc(topl[i] + Vector2(0, 50), 14.0, PI * 0.1, PI * 0.9, 12, P.INK, 3.0, true)
			for i in 3:
				c.draw_line(topl[11 + i] + Vector2(-2, 4), topl[11 + i] + Vector2(-2, 17), Color(P.INK, 0.4), 2.0, true)
		"twist":
			# 一床湿被罩拧成麻花：越拧越细，水往下淌
			var g2 := clampf(go, 0.0, 1.0)
			var thick := lerpf(31.0, 20.0, g2)
			var line := _hang(il, ir, lerpf(38.0, 5.0, g2), 48)
			var phase := g2 * 7.0
			var turns := lerpf(3.0, 6.5, g2)
			var ribbon := PackedVector2Array()
			var under := PackedVector2Array()
			for i in 49:
				var k4 := i / 48.0
				var fat := thick * (0.72 + 0.28 * absf(sin(k4 * TAU * turns * 0.5 + phase))) * (0.55 + 0.45 * sin(PI * clampf(k4, 0.08, 0.92)))
				ribbon.append(line[i] + Vector2(0, -fat))
				under.append(line[i] + Vector2(0, fat))
			var wrung := PackedVector2Array(ribbon)
			for i in range(48, -1, -1):
				wrung.append(under[i])
			_poly(c, wrung)
			var marks := int(turns * 3.0)
			for i in marks:
				var ix2 := clampi(int((i + 0.5) / marks * 48.0), 2, 45)
				c.draw_line(under[ix2 - 1] + Vector2(-4, -3), ribbon[ix2 + 2] + Vector2(4, 3), P.QING if i % 2 else P.MEI, 5.0, true)
				c.draw_line(under[ix2 - 1] + Vector2(1, -3), ribbon[ix2 + 2] + Vector2(9, 3), Color(P.INK, 0.6), 2.0, true)
			var drops := 5 if g2 <= 0.0 else 17
			for i in drops:
				var fall := fmod(t * (0.7 if g2 <= 0.0 else 1.5) + i * 0.37, 1.0)
				var ix3 := 6 + (i * 11) % 37
				var from: Vector2 = under[ix3]
				var dp := Vector2(from.x, lerpf(from.y + 4.0, floor_y - 4.0, fall * fall))
				c.draw_line(dp, dp + Vector2(0, -9.0 - 9.0 * g2), P.QING, 5.0, true)
			_poly(c, _ellipse(Vector2(0, floor_y + 2), 74.0 + 74.0 * g2, 7), Color(P.QING, 0.8).lerp(P.PAPER, 0.35), 2.0, 0.0)
		"tree":
			# 断下来的槐树杈：粗头带着茬口，细头是枝叶
			var butt := il + Vector2(16, 2)
			var tip := ir + Vector2(-6, 2)
			for i in 9:  # 枝叶先画，树干压在上头
				var k5: float = 0.42 + i * 0.062
				var root := butt.lerp(tip, k5)
				var side := -1.0 if i % 2 else 1.0
				var sway := sin(t * 1.7 + i) * 3.0
				var end := root + Vector2(34 + i * 2.0, side * (44.0 + (i % 3) * 9.0) + sway)
				c.draw_line(root, end, P.INK, 5.0, true)
				for j in 4:
					var lp := root.lerp(end, 0.45 + j * 0.2) + Vector2(0, 13.0 if j % 2 else -13.0)
					_poly(c, _ellipse(lp, 19, 10, side * 0.6 + j * 0.5), Color(P.QING, 1.0).lerp(P.PAPER_HI, 0.12 + 0.1 * (j % 3)), 2.0, 0.0)
			var trunk := PackedVector2Array([butt + Vector2(0, -34), butt.lerp(tip, 0.2) + Vector2(0, -21), butt.lerp(tip, 0.33) + Vector2(0, -27), butt.lerp(tip, 0.45) + Vector2(0, -14), butt.lerp(tip, 0.72) + Vector2(0, -15), tip + Vector2(0, -6), tip + Vector2(0, 6), butt.lerp(tip, 0.7) + Vector2(0, 5), butt.lerp(tip, 0.45) + Vector2(0, 19), butt.lerp(tip, 0.2) + Vector2(0, 21), butt + Vector2(0, 32), butt + Vector2(-15, 13), butt + Vector2(3, 3), butt + Vector2(-17, -11)])
			_poly(c, trunk, WOOD.lerp(P.PAPER_HI, 0.3))
			for i in 6:
				var bark := butt.lerp(tip, 0.08 + i * 0.12) + Vector2(0, -9.0 + (i % 3) * 9.0)
				c.draw_line(bark, bark + Vector2(28, 0), Color(P.INK, 0.5), 2.0, true)
			# 卡在叶子里的那只羽毛球
			var cock := butt.lerp(tip, 0.66) + Vector2(4, -36)
			_poly(c, PackedVector2Array([cock, cock + Vector2(-13, -24), cock + Vector2(13, -24)]), P.PAPER_HI, 2.0, 0.0)
			c.draw_circle(cock, 6.0, P.MEI, true, -1.0, true)
		"round":
			# 坐十个人的圆桌面：立着，一人把一边
			var r := 94.0
			var o := Vector2(0, floor_y - r)
			_poly(c, _ellipse(o, r, r), WOOD.lerp(P.PAPER_HI, 0.5), 3.5, 8.0)
			c.draw_arc(o, r - 13.0, 0, TAU, 64, P.INK, 2.0, true)
			for i in 5:  # 拼板的缝和木纹
				var x5 := -60.0 + i * 30.0
				var h5 := sqrt(maxf(0.0, pow(r - 15.0, 2.0) - x5 * x5))
				c.draw_line(o + Vector2(x5, -h5), o + Vector2(x5, h5), Color(P.INK, 0.4), 2.0, true)
				c.draw_arc(o + Vector2(x5 + 16.0, (i % 3 - 1) * 34.0), 9.0, -PI * 0.5, PI * 0.5, 10, Color(P.INK, 0.3), 1.5, true)
			c.draw_line(il, Vector2(-r + 6.0, hl.y), P.INK, 5.0, true)
			c.draw_line(ir, Vector2(r - 6.0, hr.y), P.INK, 5.0, true)
			_rect(c, Rect2(-r - 8.0, hl.y - 17.0, 18, 34), P.QING, 0.0)
			_rect(c, Rect2(r - 10.0, hr.y - 17.0, 18, 34), P.QING, 0.0)
		"hands":
			# 两个矮石墩，中间两只手攥在一处
			for x in [hl.x, hr.x]:
				var sx := signf(x) * (absf(x) - 6.0)
				var sy := floor_y  # 人起来了，石墩还在地上
				_poly(c, PackedVector2Array([Vector2(sx - 46, sy - 36 - move(thing).y * go), Vector2(sx + 46, sy - 36 - move(thing).y * go), Vector2(sx + 38, sy - move(thing).y * go), Vector2(sx - 38, sy - move(thing).y * go)]), P.PAPER_DARK)
			var tug := sin(t * 4.0) * 3.0 * (1.0 - clampf(go, 0.0, 1.0))
			var m := (hl + hr) / 2.0 + Vector2(tug, lerpf(16.0, -4.0, clampf(go, 0.0, 1.0)))
			for e2 in [[il, -1.0, P.QING], [ir, 1.0, P.MEI]]:
				var from2: Vector2 = e2[0]
				var s2: float = e2[1]
				var wrist := m + Vector2(s2 * 30.0, 0)
				var n2 := (wrist - from2).normalized().orthogonal() * 23.0
				var sleeve := wrist + Vector2(s2 * 24.0, 0)
				_poly(c, PackedVector2Array([from2 - n2, sleeve - n2 * 0.86, sleeve + n2 * 0.86, from2 + n2]), Color(e2[2], 1.0).lerp(P.PAPER_HI, 0.18), 3.0, 0.0)
				_poly(c, PackedVector2Array([sleeve + Vector2(0, -15), m + Vector2(s2 * 10, -20), m + Vector2(s2 * 10, 20), sleeve + Vector2(0, 15)]), P.PAPER_HI, 3.0, 0.0)
			_poly(c, _ellipse(m, 37, 25), P.PAPER_HI, 3.0, 5.0)
			for i in 4:  # 扣在外头的四根手指
				var fx2 := -21.0 + i * 13.0
				_poly(c, _ellipse(m + Vector2(fx2, -3), 7.5, 17, 0.18), P.PAPER_HI, 2.5, 0.0)
			_poly(c, _ellipse(m + Vector2(10, -23), 19, 8, -0.25), P.PAPER_HI, 2.5, 0.0)


## 两只手顶在车屁股两边
static func _push(c: Control, hl: Vector2, hr: Vector2, l: Vector2, r: Vector2) -> void:
	c.draw_line(hl + (l - hl).normalized() * HAND_R * 0.8, l, P.INK, 6.0, true)
	c.draw_line(hr + (r - hr).normalized() * HAND_R * 0.8, r, P.INK, 6.0, true)
