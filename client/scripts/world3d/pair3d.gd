extends RefCounted
## 两个人合着做成的东西，一样一样夹在屋里的一根绳子上（规则在 server/src/part_pair.ts，说明见 docs/PAIR.md）。
## stage3d.strung 把 WORLD.part_pair.line 递进来：{ ids 近来做成的十样（合做的 id，新的在后头）, at 两个人今晚各睡在哪张图、床在第几米 }。
## 绳子贴着后墙、高过人头。每样只看个大概：本子、谱子、唱片、奖牌、画框。摆的没变就什么都不做。
## 搭伙（lv）到 3、6、10 级，绳子上亮起一串小灯，一回比一回多：灯泡自己发亮，不占 OmniLight。
## 添一件能合做的：LOOK 里写它长什么样，没写的当一张纸。

## 左头 x、多高、离墙多远（z）、拉多长（米）。照左边那户写，右边那户 x 翻过来；w 是整张图多宽，solo 一张图只一户
const LINE := {
	"yard": {"w": 32.2, "at": [2.6, 2.36, -1.95, 4.6]},
	"tongzi": {"w": 34.0, "at": [0.7, 2.9, -2.1, 4.4]},
	"building": {"w": 32.0, "at": [2.4, 3.3, -2.2, 4.6]},
	"compound": {"w": 46.0, "at": [2.6, 3.1, -2.4, 4.6]},
	"villa": {"w": 51.0, "at": [5.0, 3.75, -2.8, 4.6]},
	"nook": {"w": 25.6, "at": [2.4, 2.6, -2.0, 4.4]},
	"newhome": {"w": 28.0, "solo": true, "at": [3.6, 3.3, -2.3, 4.6]},
	"rental": {"w": 19.2, "solo": true, "at": [4.2, 3.2, -2.25, 4.6]},
}
const MOST := 10
const LIT := [3, 6, 10]   ## 搭伙到这几级，绳子上的小灯多一档
const PAPER := Color("#f4eee1")
const INK := Color("#3a3a44")
const TEAL := Color("#2e8b7a")
const PLUM := Color("#d9485f")
const GOLD := Color("#e0ad3e")
const WOOD := Color("#8a5a38")
const SKY := Color("#7fb0c8")
const CLIP := Color("#c0935c")

## 长什么样，封面什么色
const LOOK := {
	"kite": ["kite", PLUM], "boxtv": ["frame", SKY], "map": ["sheet", GOLD], "radio": ["score", TEAL], "chalk": ["frame", TEAL],
	"errbook": ["book", TEAL], "song": ["score", PLUM], "drill": ["medal", TEAL], "poster": ["sheet", PLUM], "comic": ["book", PLUM],
	"board": ["frame", INK], "tape": ["disc", TEAL], "far": ["sheet", SKY], "shelf": ["book", GOLD], "duet": ["score", TEAL],
	"relay": ["medal", PLUM], "album": ["disc", PLUM], "picbook": ["book", SKY], "show": ["frame", GOLD], "band": ["disc", GOLD],
	"wholeway": ["medal", GOLD], "songbook": ["book", TEAL], "river": ["sheet", TEAL], "memoir": ["book", WOOD], "evening": ["sheet", GOLD],
	"recipe": ["book", GOLD], "balcony": ["frame", PLUM], "feast": ["frame", GOLD], "photobook": ["book", INK], "gardensong": ["score", GOLD],
	"stand": ["sheet", INK], "match": ["medal", PLUM], "kitchen": ["sheet", PLUM], "endgame": ["sheet", WOOD],
}

var s: Node3D
var o := Vector3.ZERO


static func lit(part: Dictionary) -> int:
	return LIT.filter(func(n: int) -> bool: return int(part.get("lv", 1)) >= n).size()


## 返回这会儿眼前的绳子上夹着哪几样；眼前没有绳子是空的
static func put(set3d: Node3D, id: String, part: Dictionary) -> Array:
	if set3d == null:
		return []
	var ids: Array = (part.get("ids", []) as Array).slice(-MOST)
	var rows: Array = []   # 眼前这张图上拉几根：右边那户翻不翻
	if LINE.has(id) and not ids.is_empty():
		for at: Array in (part.get("at", {}) as Dictionary).values():
			var flip := not bool(LINE[id].get("solo", false)) and float(at[1]) > float(LINE[id].w) / 2.0
			if str(at[0]) == id and not flip in rows:
				rows.append(flip)
	var key := "%s %s %d" % [ids, rows, lit(part)] if not rows.is_empty() else ""
	if str(set3d.get_meta("strung", "")) == key:
		return ids if key != "" else []
	set3d.set_meta("strung", key)
	var old := set3d.get_node_or_null("strung")
	if old != null:
		set3d.remove_child(old)
		old.queue_free()
	if rows.is_empty():
		return []
	var root := Node3D.new()
	root.name = "strung"
	set3d.add_child(root)
	var one = new()
	one.s = set3d
	set3d._begin()
	for flip: bool in rows:
		one._row(LINE[id], flip, ids, lit(part))
	set3d._commit(root, true)
	return ids


func _row(line: Dictionary, flip: bool, ids: Array, lamps: int) -> void:
	var at: Array = line.at
	var x0 := float(at[0])
	var long := float(at[3])
	var a := Vector3(float(line.w) - x0 - long if flip else x0, at[1], at[2])
	s._wire(a, a + Vector3(long, 0, 0), 0.05)
	for e: Vector3 in [a, a + Vector3(long, 0, 0)]:   # 两头钉在墙上
		s.bc("goods", e + Vector3(0, 0.02, -0.02), Vector3(0.05, 0.07, 0.05), 0.0, 0.0, WOOD)
	for i in ids.size():
		var t := (i + 0.5) / float(MOST)   # 从左往右挂，往后还有地方
		o = a + Vector3(long * t, -0.05 * 4.0 * t * (1.0 - t), 0.03)
		box(0.0, 0.0, 0.035, 0.07, 0.03, CLIP)
		var look: Array = LOOK.get(str(ids[i]), ["sheet", TEAL])
		call("_" + str(look[0]), look[1] as Color, i)
	if lamps > 0:
		_bulbs(a, long, 0.05, 5 if lamps == 1 else 10, 0.0)
	if lamps > 2:   # 十级：上头再垂一道，两道当中一颗心，一半青一半梅
		var up := a + Vector3(0, 0.27, 0)
		for k in 4:
			var from := up + Vector3(long * k / 4.0, 0, 0)
			s._wire(from, from + Vector3(long / 4.0, 0, 0), 0.12)
			_bulbs(from, long / 4.0, 0.12, 4, 0.5)
		o = a + Vector3(long / 2.0, 0.02, 0.05)
		for k in 2:
			var side := k * 2.0 - 1.0
			for j in 9:
				var t := j / 8.0
				var w := 0.13 * (sqrt(maxf(0.0, 1.0 - pow(1.0 - t / 0.3, 2.0) * 0.6)) if t < 0.3 else 1.0 - (t - 0.3) / 0.7)
				box(side * w / 2.0, 0.026 * j, maxf(w, 0.006), 0.028, 0.03, TEAL if k == 0 else PLUM)


## 一串小灯：夹子和夹子当中一颗，灯头一青一梅
func _bulbs(a: Vector3, long: float, sag: float, n: int, off: float) -> void:
	for i in n + (1 if off == 0.0 else 0):
		var t := clampf((i + off) / n, 0.01, 0.99)
		var at := a + Vector3(long * t, -sag * 4.0 * t * (1.0 - t), 0.02)
		s.bc("goods", at - Vector3(0, 0.03, 0), Vector3(0.034, 0.045, 0.034), 0.0, 0.0, TEAL if i % 2 == 0 else PLUM)
		s.bc("lamp", at - Vector3(0, 0.085, 0), Vector3(0.05, 0.07, 0.05), 0.0, 0.0, Color("#fff0cc"))


## 从夹子往下量：正中 x、顶在下头多深、多宽多高多厚
func box(x: float, down: float, w: float, h: float, d: float, col: Color, front := 0.0) -> void:
	s.bc("goods", o + Vector3(x, -down - h / 2.0, front), Vector3(w, h, d), 0.0, 0.0, col)


## 圆的（round）、菱形的：一条一条横着拼，条够细就看不出棱
func blob(down: float, wide: float, high: float, d: float, col: Color, front := 0.0, circle := true, n := 14) -> void:
	for i in n:
		var t := (i + 0.5) / n * 2.0 - 1.0
		box(0.0, down + high * i / n, wide * (sqrt(1.0 - t * t) if circle else 1.0 - absf(t)), high / n + 0.002, d, col, front)


func _sheet(col: Color, i: int) -> void:
	box(0.0, 0.04, 0.27, 0.34, 0.012, PAPER)
	box(0.0, 0.07, 0.21, 0.15, 0.012, col, 0.006)
	for k in 3:
		box(-0.02 * ((k + i) % 2), 0.25 + 0.035 * k, 0.17 - 0.03 * ((k + i) % 3), 0.012, 0.012, INK, 0.006)


func _score(col: Color, i: int) -> void:
	box(0.0, 0.04, 0.26, 0.34, 0.012, PAPER)
	for k in 4:
		box(0.0, 0.11 + 0.06 * k, 0.2, 0.007, 0.012, INK, 0.005)
		var x := -0.07 + 0.045 * ((k * 2 + i) % 4)
		box(x, 0.1 + 0.06 * k, 0.03, 0.026, 0.012, col, 0.01)
		box(x + 0.013, 0.07 + 0.06 * k, 0.007, 0.05, 0.012, col, 0.01)


func _book(col: Color, _i: int) -> void:
	box(0.0, 0.04, 0.23, 0.31, 0.02, col, 0.03)
	box(0.008, 0.05, 0.215, 0.29, 0.035, PAPER, 0.005)
	box(0.0, 0.04, 0.23, 0.31, 0.012, col, -0.02)
	box(0.01, 0.1, 0.13, 0.07, 0.012, PAPER, 0.037)
	box(-0.095, 0.04, 0.025, 0.31, 0.012, INK, 0.037)


func _frame(col: Color, i: int) -> void:
	box(0.0, 0.04, 0.35, 0.28, 0.03, WOOD)
	box(0.0, 0.065, 0.3, 0.23, 0.012, col.lerp(PAPER, 0.45), 0.013)
	box(-0.06 + 0.05 * (i % 3), 0.17, 0.13, 0.125, 0.012, col, 0.018)
	box(0.08 - 0.03 * (i % 3), 0.1, 0.05, 0.05, 0.012, GOLD if col != GOLD else PLUM, 0.018)


func _disc(col: Color, _i: int) -> void:
	box(0.0, 0.04, 0.32, 0.32, 0.014, col)
	blob(0.07, 0.26, 0.26, 0.012, INK, 0.007, true, 20)
	blob(0.155, 0.09, 0.09, 0.012, PAPER, 0.012, true, 9)


func _medal(col: Color, _i: int) -> void:
	box(-0.03, 0.03, 0.05, 0.17, 0.01, PLUM if col != PLUM else TEAL)
	box(0.03, 0.03, 0.05, 0.17, 0.01, PAPER, 0.003)
	blob(0.17, 0.19, 0.19, 0.025, GOLD, 0.008, true, 16)
	blob(0.225, 0.08, 0.08, 0.012, col, 0.022, true, 8)


func _kite(col: Color, _i: int) -> void:
	blob(0.04, 0.36, 0.36, 0.012, col, 0.0, false, 22)
	box(0.0, 0.04, 0.014, 0.34, 0.012, PAPER, 0.006)
	box(0.0, 0.18, 0.3, 0.014, 0.012, PAPER, 0.006)
	for k in 3:
		box(0.02 * (1 if k % 2 else -1), 0.41 + 0.05 * k, 0.06, 0.02, 0.01, GOLD)
