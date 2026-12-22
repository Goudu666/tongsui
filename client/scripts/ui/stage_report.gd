extends Control
## 阶段成绩单：一个人生阶段过完（长大的那张卡上），或者点开 HUD 的「成长账」时看的那一张。
##   上面：这一阶段三项各从多少长到多少（灰的是进这一阶段时就有的，彩色是这几年长的；空心圈是 TA 现在在哪）
##   下面：一路过来的长势（三项平均，百分制）：实线是我，细线是 TA；竖线隔开人生阶段，这一阶段垫一层底
##   最底下一行：这一阶段搭伴做了几回事、想到一块儿几回、过了几道关
## 数据来自 juice.gd 记的成长账（每个日子一个点，存在 user://growth/）。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Money := preload("res://scripts/ui/money.gd")
const KEYS := ["body", "mind", "charm"]
const STAGE_NAME := {"childhood": "童年", "teen": "少年", "young": "青年", "middle": "中年", "old": "老年"}
const ORDER := ["childhood", "teen", "young", "middle", "old"]

var pts: Array = []          ## [[turn, age, stage, 我 b, m, c, TA b, m, c], …]（TA 不在了是 -1）
var stage := "childhood"     ## 讲哪一阶段
var done := true             ## 这一阶段过完了（长大的卡上）还是正在过（点开看）
var mine := P.QING
var theirs := P.MEI
var counts: Dictionary = {}  ## { tg 搭伴几回, res 想到一块儿几回, ms 过了几道关, list 每道关一行（juice.gd milestone_row） }
var _t := 0.0
var _fg := P.INK
var _soft := P.INK_SOFT


func setup(p_pts: Array, p_stage: String, p_mine: Color, p_theirs: Color, p_counts: Dictionary, p_done := true, w := 860.0) -> void:
	pts = p_pts
	stage = p_stage
	mine = p_mine
	theirs = p_theirs
	counts = p_counts
	done = p_done
	custom_minimum_size = Vector2(w, 560 + ledger_height(p_counts))
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 这一阶段有没有东西可讲（成长账里至少有一个点）
## 这一章的关口总账占多高：一道关一行，最多 MAX_ROWS 行（多了只留最近的）
const ROW := 52.0
const MAX_ROWS := 4


static func ledger_rows(p_counts: Dictionary) -> Array:
	var list: Array = p_counts.get("list", []) if p_counts.get("list") is Array else []
	return list.slice(maxi(0, list.size() - MAX_ROWS))


static func ledger_height(p_counts: Dictionary) -> float:
	var n := ledger_rows(p_counts).size()
	return 0.0 if n == 0 else n * ROW + 22.0


static func has_stage(p_pts: Array, p_stage: String) -> bool:
	for p in p_pts:
		if str(p[2]) == p_stage:
			return true
	return false


func _process(delta: float) -> void:
	if _t < 3.0:
		_t += delta
		queue_redraw()


func _ease(a: float, b: float) -> float:
	var x := clampf((_t - a) / maxf(0.001, b - a), 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


func _first_last() -> Array:
	var first: Variant = null
	var last: Variant = null
	for p in pts:
		if str(p[2]) != stage:
			continue
		if first == null:
			first = p
		last = p
	return [first, last]


func _draw() -> void:
	var fl := _first_last()
	if fl[0] == null:
		return
	var first: Array = fl[0]
	var last: Array = fl[1]
	var f := P.font()
	var w := size.x
	# 标题
	var title := "%s这些年" % str(STAGE_NAME.get(stage, ""))
	var span := "%d – %d 岁" % [int(first[1]), int(last[1])] if int(first[1]) != int(last[1]) else "%d 岁" % int(first[1])
	var ci := get_canvas_item()
	var tw := P.serif().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	Paper.marker(ci, Rect2(0, 34, tw * _ease(0.0, 0.4), 12), mine, 2.0)
	draw_string(P.serif(), Vector2(0, 42), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, _fg)
	draw_string(f, Vector2(tw + 18, 40), span + ("" if done else " · 还在过"), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, _soft)
	# 三行：从多少到多少
	var top := _ledger(f, w)
	var bar_x := 110.0
	var bar_w := w - bar_x - 230.0
	for i in KEYS.size():
		var y := 96.0 + top + i * 64.0
		var a := float(first[3 + i])
		var b := float(last[3 + i])
		var them := float(last[6 + i])
		var k := _ease(0.25 + i * 0.18, 1.15 + i * 0.18)
		draw_string(P.display(), Vector2(0, y + 10), P.STAT_NAME[KEYS[i]], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, _fg)
		var x0 := bar_x
		var xa := bar_x + bar_w * clampf(a / 100.0, 0.0, 1.0)
		var xb := bar_x + bar_w * clampf(lerpf(a, b, k) / 100.0, 0.0, 1.0)
		# 一根格子：进这一阶段时就有的是墨色，这几年长的是自己的颜色
		var frame := Rect2(x0, y - 11.0, bar_w, 22.0)
		Kit.trough(self, frame)
		Paper.slab(ci, Rect2(x0 + 1.0, y - 10.0, maxf(1.0, xa - x0 - 1.0), 20.0), P.INK_MID)
		if xb > xa:
			Paper.slab(ci, Rect2(xa, y - 10.0, xb - xa, 20.0), mine)
		Kit.trough_edge(self, frame)
		if them >= 0.0:
			var ox := bar_x + bar_w * clampf(them / 100.0, 0.0, 1.0)
			draw_circle(Vector2(ox, y), 11.0, P.PAPER_HI, true, -1.0, true)
			draw_arc(Vector2(ox, y), 9.0, 0, TAU, 24, theirs, 3.5, true)
		var shown_b := int(round(lerpf(a, b, k)))
		var nums := "%d → %d" % [int(a), shown_b]
		draw_string(f, Vector2(bar_x + bar_w + 24, y + 10), nums, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, P.INK_MID)
		var dv := shown_b - int(a)
		if dv != 0:
			var dt := ("+%d" % dv) if dv > 0 else ("−%d" % -dv)
			var dw := P.num().get_string_size(dt, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
			draw_string(P.num(), Vector2(w - dw, y + 15), dt, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, mine if dv > 0 else _soft)
	_curve(f, Rect2(0, 300 + top, w, 190))
	# 最底下一行
	var parts: Array = []
	if int(counts.get("tg", 0)) > 0:
		parts.append("搭伴做了 %d 回事" % int(counts.tg))
	if int(counts.get("res", 0)) > 0:
		parts.append("想到一块儿 %d 回" % int(counts.res))
	if int(counts.get("ms", 0)) > 0 and top <= 0.0:  # 老成长账没记每道关的，只写个数
		parts.append("过了 %d 道关" % int(counts.ms))
	if not parts.is_empty():
		draw_string(f, Vector2(0, 545 + top), "　·　".join(parts), HORIZONTAL_ALIGNMENT_LEFT, w, 26, _soft)


## 这一章的几场冲刺：一道关一行，「12 岁　小升初　→ 普通班　[过]　差 2 分没够上『去重点班』」。返回占了多高
func _ledger(f: Font, w: float) -> float:
	var ci := get_canvas_item()
	var rows := ledger_rows(counts)
	if rows.is_empty():
		return 0.0
	for i in rows.size():
		var row: Dictionary = rows[i]
		var y := 62.0 + i * ROW + 34.0
		var k := _ease(0.15 + i * 0.22, 0.55 + i * 0.22)
		if k <= 0.0:
			continue
		var dx := (1.0 - k) * 24.0
		var x := dx
		draw_string(f, Vector2(x, y), "%d 岁" % int(row.get("a", 0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(_soft, _soft.a * k))
		x += 76.0
		var title := str(row.get("t", ""))
		draw_string(P.display(), Vector2(x, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(_fg, k))
		x += P.display().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 18.0
		var pick := str(row.get("o", ""))
		if pick != "":
			var pt := "→ " + pick
			draw_string(f, Vector2(x, y), pt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(_fg, 0.85 * k))
			x += f.get_string_size(pt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 20.0
		# 印：过了线盖一方自己颜色的（有成绩档写成绩档），没过线的灰框
		if row.has("ok") or row.has("g"):
			var ok := bool(row.get("ok", true))
			var txt := str(row.g) if row.has("g") else ("过线" if ok else "没过线")
			var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			var sk := _ease(0.45 + i * 0.22, 0.6 + i * 0.22)
			var sc := lerpf(1.6, 1.0, sk)
			var box := Rect2(x, y - 30, tw + 22, 40)
			var c := box.get_center()
			draw_set_transform(c, -0.05, Vector2(sc, sc))
			var lb := Rect2(-box.size / 2.0, box.size)
			if ok:
				Paper.slab(ci, lb, Color(mine, sk))
				draw_string(f, lb.position + Vector2(11, 28), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(P.PAPER, sk))
			else:
				draw_rect(lb, Color(_soft, 0.8 * sk), false, 2.0)
				draw_string(f, lb.position + Vector2(11, 28), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(_soft, sk))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			x += box.size.x + 20.0
		if row.has("gap") and int(row.gap) > 0:
			var gt := "差 %s" % Money.amount(int(row.gap), str(row.get("u", "分")), true)  # 论钱的关口都在成年以后
			draw_string(f, Vector2(x, y), gt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(_fg, k))
			x += f.get_string_size(gt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 8.0
			if str(row.get("mt", "")) != "":
				draw_string(f, Vector2(x, y), "没够上「%s」" % str(row.mt), HORIZONTAL_ALIGNMENT_LEFT, maxf(40.0, w - x), 24, Color(_soft, _soft.a * k))
	var bottom := 62.0 + rows.size() * ROW + 6.0
	draw_line(Vector2(0, bottom), Vector2(w, bottom), Color(_fg, 0.2), 1.5)
	return ledger_height(counts)


static func avg(p: Array, off: int) -> float:
	if float(p[off]) < 0.0:
		return -1.0
	return (float(p[off]) + float(p[off + 1]) + float(p[off + 2])) / 3.0


## 一路过来的长势：横轴是年纪，竖轴是三项平均
func _curve(f: Font, r: Rect2) -> void:
	if pts.size() < 2:
		return
	var a0 := float(pts[0][1])
	var a1 := maxf(a0 + 1.0, float(pts[-1][1]))
	var lo := 100.0
	var hi := 0.0
	for p in pts:
		for off in [3, 6]:
			var v := avg(p, off)
			if v >= 0.0:
				lo = minf(lo, v)
				hi = maxf(hi, v)
	lo = maxf(0.0, floor(lo - 3.0))
	hi = minf(100.0, ceil(hi + 3.0))
	var plot := Rect2(r.position + Vector2(0, 8), r.size - Vector2(0, 40))
	var at := func(age: float, v: float) -> Vector2:
		return Vector2(plot.position.x + (age - a0) / (a1 - a0) * plot.size.x, plot.end.y - (v - lo) / maxf(1.0, hi - lo) * plot.size.y)
	# 这一阶段垫一层底；阶段之间一根竖线，底下写阶段名
	var bounds: Dictionary = {}
	for p in pts:
		var st := str(p[2])
		if not bounds.has(st):
			bounds[st] = [float(p[1]), float(p[1])]
		bounds[st][1] = float(p[1])
	for st in ORDER:
		if not bounds.has(st):
			continue
		var x0: float = at.call(bounds[st][0], lo).x
		var x1: float = at.call(bounds[st][1], lo).x
		if st == stage:
			draw_rect(Rect2(x0, plot.position.y, maxf(4.0, x1 - x0), plot.size.y), Color(_fg, 0.08))
		if x0 > plot.position.x + 1.0:
			draw_dashed_line(Vector2(x0, plot.position.y), Vector2(x0, plot.end.y), Color(_fg, 0.3), 1.5, 6.0)
		var nm: String = STAGE_NAME.get(st, "")
		if x0 > plot.end.x - 50.0:
			continue  # 刚进的这一阶段只有一个点，挤在最右头，不写名字
		draw_string(f, Vector2(x0 + 6, plot.end.y + 30), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, _fg if st == stage else _soft)
	draw_line(Vector2(plot.position.x, plot.end.y), plot.end, Color(_fg, 0.35), 2.0)
	# 线一点点画出来
	var k := _ease(0.6, 1.8)
	for who in [[6, theirs, 3.0], [3, mine, 5.0]]:
		var line := PackedVector2Array()
		for p in pts:
			var v := avg(p, who[0])
			if v < 0.0:
				break
			line.append(at.call(float(p[1]), v))
		if line.size() < 2:
			continue
		var cut := plot.position.x + plot.size.x * k
		var shown := PackedVector2Array()
		for q in line:
			if q.x <= cut:
				shown.append(q)
		if shown.size() >= 2:
			if who[0] == 3:
				draw_polyline(shown, P.INK, who[2] + 4.0, true)
			draw_polyline(shown, who[1], who[2], true)
		if k >= 1.0:
			var end: Vector2 = line[-1]
			draw_circle(end, 7.0 if who[0] == 3 else 5.0, who[1], true, -1.0, true)
			var v_end := avg(pts[-1], who[0])
			if v_end >= 0.0:
				var label := str(int(round(v_end)))
				draw_string(P.num(), end + Vector2(12, 30 if who[0] == 3 else -10), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, who[1])
