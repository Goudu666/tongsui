extends RefCounted
## 三下暗号印出来的样子：三个圆点，两段空照着敲的快慢（docs/KNOCK.md）。
## 起头的人的专色、两色叠印、另一个人的专色。按钮上、长卷上、定下来的那一刻，画的都是这个。

const P := preload("res://scripts/ui/palette.gd")
const ROLES := ["qing", "mei"]


static func other(role: String) -> String:
	return "mei" if role == "qing" else "qing"


## 两段空读出来；不成样子就是空的
static func gaps_of(v: Variant) -> Array:
	if v is Dictionary:
		v = v.get("gaps")
	if v is Array and v.size() == 2 and float(v[0]) > 0.0 and float(v[1]) > 0.0:
		return [float(v[0]), float(v[1])]
	return []


## 三个点的横坐标（0 到 1）。中间那个再偏也不和两头的叠上
static func places(gaps: Array) -> Array:
	if gaps.size() != 2:
		return [0.0, 0.5, 1.0]
	return [0.0, clampf(float(gaps[0]) / (float(gaps[0]) + float(gaps[1])), 0.24, 0.76), 1.0]


static func colors(by: String, hot := false) -> Array:
	var a := P.hot(by) if hot else P.role_color(by)
	var b := P.hot(other(by)) if hot else P.role_color(other(by))
	return [a, a.lerp(b, 0.5).lerp(P.OVERLAP, 0.45 if hot else 0.8), b]


## 画在 at 为中心、宽 w 的一条上
static func draw(c: CanvasItem, at: Vector2, w: float, r: float, gaps: Array, tones: Array, alpha := 1.0) -> void:
	var xs := places(gaps)
	for i in 3:
		c.draw_circle(at + Vector2((float(xs[i]) - 0.5) * w, 0), r, Color(tones[i], tones[i].a * alpha), true, -1.0, true)
