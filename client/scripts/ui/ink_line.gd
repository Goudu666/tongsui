extends RefCounted
## 手画的笔画：怎么存（一笔一串字，头一个字母是谁画的，后面四个字一个点）、怎么画。传纸条（duet/note_sheet.gd）和背后贴条（duet/back_page.gd、world3d/note3d.gd）用同一套。

const P := preload("res://scripts/ui/palette.gd")
const PAGE := Vector2(1000, 640)   ## 纸上的格子


static func _b36(v: int) -> String:
	const D := "0123456789abcdefghijklmnopqrstuvwxyz"
	return D[clampi(v, 0, 1295) / 36] + D[clampi(v, 0, 1295) % 36]


static func encode(p: Vector2) -> String:
	return _b36(int(round(p.x))) + _b36(int(round(p.y)))


static func decode(s: String) -> PackedVector2Array:
	const D := "0123456789abcdefghijklmnopqrstuvwxyz"
	var out := PackedVector2Array()
	var i := 0
	while i + 4 <= s.length():
		out.append(Vector2(D.find(s[i]) * 36 + D.find(s[i + 1]), D.find(s[i + 2]) * 36 + D.find(s[i + 3])))
		i += 4
	return out


## 存着的一串串字（头一个字母是谁画的）摊开成 draw_ink 要的样子
static func lines(raw: Array) -> Array:
	return raw.map(func(s: Variant) -> Dictionary: return {"r": "qing" if str(s).begins_with("q") else "mei", "pts": decode(str(s).substr(1))})


## 笔画：同一笔描两道，第二道细一点错开一点，像彩铅
static func draw_ink(c: CanvasItem, ink: Array, r: Rect2, w := 9.0) -> void:
	var k := r.size.x / PAGE.x
	for s in ink:
		var pts: PackedVector2Array = s.pts
		var col := P.role_color(str(s.r))
		if pts.size() == 1:
			c.draw_circle(r.position + pts[0] * k, w * k * 0.8, col, true, -1.0, true)
			continue
		var out := PackedVector2Array()
		for p in pts:
			out.append(r.position + p * k)
		if out.size() < 2:
			continue
		c.draw_polyline(out, col, w * k, true)
		c.draw_circle(out[0], w * k * 0.5, col, true, -1.0, true)
		c.draw_circle(out[out.size() - 1], w * k * 0.5, col, true, -1.0, true)
		for i in out.size():
			out[i] += Vector2(2.0, -2.4) * k
		c.draw_polyline(out, Color(P.PAPER_HI, 0.28), w * k * 0.32, true)
