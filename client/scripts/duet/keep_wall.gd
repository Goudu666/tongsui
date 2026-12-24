extends Control
## 「留一天」的最后那一墙（docs/KEEP.md）：这辈子走完了，一章一列，上头一排是我留的，底下一排是 TA 留的。
## TA 那一排先背面朝上，一张一张翻开；留的是同一天的，两张往当中走，并成一张。翻完了点哪张就放大看哪张。
## 没留的那格能补（TA 留的哪天，自己也留了才看得见）。一样样由外头喂：show_list()，TA 后来补的也从这儿进来。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Print := preload("res://scripts/duet/keep_print.gd")

signal fill(ch: int)       ## 点了自己空着的那一格
signal cue(name: String, db: float)

const TOP := 256.0         ## 章名那一行
const ROWS := [0.385, 0.73]  ## 两排的中线，占屏高几成
const MOST := 300.0        ## 一张最宽
const SHAPE := 0.78        ## 一章一列，窄：相片裁成近方的，人大些
const FIRST := 1.5         ## 摆好以后等这么久翻头一张
const STEP := 1.15         ## 隔多久翻一张
const FLIP := 0.42
const JOIN := 0.6          ## 同一天的那两张往当中走多久
const TILTS := [-1.8, 1.2, -0.9, 1.7, -1.4, 0.8, -1.1]

var me := "qing"
var them := "TA"
var titles: Array = []     ## 每一章的名字
var photo := Callable()    ## (day) → 那天的相片，没有是 null
var art := Callable()      ## (ch) → 那一章的画
var cols: Array = []       ## [{ ch, k, mine: Print, ta: Print, at 从什么时候翻 }]
var _t := 0.0
var _next := FIRST
var _big: Control = null


func _init(p_me: String, p_them: String) -> void:
	me = p_me
	them = p_them
	theme = Kit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	resized.connect(_fit)
	_fit()


static func _day(k: Dictionary, turn: Variant) -> Dictionary:
	if turn != null:
		for d: Dictionary in k.days:
			if int(d.turn) == int(turn):
				return d
	return {}


## 服务器给我看的那一份。头一回整墙摆；后来再来的，只换变了的那几格
func show_list(list: Array) -> void:
	for i in list.size():
		var k: Dictionary = list[i]
		var c: Dictionary
		if i < cols.size():
			c = cols[i]
		else:
			c = {"ch": int(k.ch), "k": {}, "mine": null, "ta": null, "at": -1.0, "born": _t + 0.12 * i}
			cols.append(c)
		var old: Dictionary = c.k
		c.k = k
		if k.get("mine") != null and c.mine == null:
			c.mine = _print(k, k.mine, i, P.role_color(me), true)
		var theirs: Variant = k.get("theirs")
		if theirs != null and c.ta == null:
			c.ta = _print(k, theirs, i, P.role_color("mei" if me == "qing" else "qing"), false)
			_next = maxf(_next, _t + (FIRST if old.is_empty() else 0.6))
			c.at = _next
			_next += STEP
	_fit()


func _print(k: Dictionary, turn: Variant, i: int, color: Color, face: bool) -> Print:
	var pr := Print.new()
	var d := _day(k, turn)
	pr.set_day(d, photo.call(d) if photo.is_valid() else null, art.call(int(k.ch)) if art.is_valid() else null, i)
	pr.words = false
	pr.ratio = SHAPE
	pr.band = color
	pr.back = "%s留的" % them
	pr.turn = 1.0 if face else 0.0
	pr.tilt = TILTS[i % TILTS.size()] * (1.0 if face else -1.0)
	pr.modulate.a = 0.0
	pr.pressed.connect(_tap.bind(pr))
	add_child(pr)
	return pr


func _wide() -> float:
	var sides := Kit.safe_sides(self)
	return (size.x - sides.x - sides.y - 120.0) / maxf(4.0, cols.size())


func _x(i: int) -> float:
	var sides := Kit.safe_sides(self)
	var all := _wide() * cols.size()
	return sides.x + (size.x - sides.x - sides.y - all) / 2.0 + _wide() * (i + 0.5)


func _card() -> Vector2:
	var w := minf(MOST, _wide() - 14.0)
	return Vector2(w, 14.0 + (w - 28.0) * SHAPE + 50.0)


func _fit() -> void:
	for c: Dictionary in cols:
		for pr: Variant in [c.mine, c.ta]:
			if pr != null:
				pr.size = _card()
				pr.queue_redraw()
	_place()


func _mid() -> float:
	return size.y * (ROWS[0] + ROWS[1]) / 2.0


## 这一格翻到第几步：0 还没翻，1 翻开了，2 并到当中了
func _phase(c: Dictionary) -> float:
	if float(c.at) < 0.0 or _t < float(c.at):
		return 0.0
	var a := clampf((_t - float(c.at)) / FLIP, 0.0, 1.0)
	return a if not _same(c) else a + clampf((_t - float(c.at) - FLIP - 0.15) / JOIN, 0.0, 1.0)


static func _same(c: Dictionary) -> bool:
	return c.k.get("same") == true


func _place() -> void:
	for i in cols.size():
		var c: Dictionary = cols[i]
		var ph := _phase(c)
		var j := clampf(ph - 1.0, 0.0, 1.0)
		j = j * j * (3.0 - 2.0 * j)
		var born := clampf((_t - float(c.born)) / 0.3, 0.0, 1.0)
		for row in 2:
			var pr: Variant = c.mine if row == 0 else c.ta
			if pr == null:
				continue
			var y := lerpf(size.y * ROWS[row], _mid(), j) - (1.0 - born) * 40.0
			pr.scale = Vector2.ONE * (1.0 + 0.16 * j)
			pr.position = Vector2(_x(i), y) - pr.size * pr.scale / 2.0
			pr.modulate.a = born
			if row == 1:
				if pr.turn != clampf(ph, 0.0, 1.0):
					pr.turn = clampf(ph, 0.0, 1.0)
					pr.queue_redraw()
				pr.visible = j < 1.0
			elif j >= 1.0 and not pr.both:
				pr.both = true
				pr.queue_redraw()


func _process(delta: float) -> void:
	var was := _t
	_t += delta
	for c: Dictionary in cols:
		var at: float = c.at
		if at < 0.0:
			continue
		if was < at and _t >= at:
			cue.emit("page", -4.0)
		if _same(c) and was < at + FLIP + JOIN and _t >= at + FLIP + JOIN:
			cue.emit("seal", -2.0)
	_place()
	queue_redraw()


## 都翻完了
func done() -> bool:
	return _t > _next - STEP + FLIP + JOIN + 0.4


func same_count() -> int:
	return cols.filter(_same).size()


## 底下那句：两个人留的，有几天是同一天
func words() -> String:
	var both := cols.filter(func(c: Dictionary) -> bool: return c.k.get("same") != null)
	if both.is_empty():
		return "%s一天也没留。" % them if cols.all(func(c: Dictionary) -> bool: return not c.k.get("ta", false)) else ""
	var n := same_count()
	if n == both.size() and n > 1:
		return "%s章，回回都是同一天。" % _num(n)
	return "%s章里，有%s天，你们留的是同一天。" % [_num(both.size()), _num(n)] if n > 0 else "%s章，没有一天是一样的。你记得的，和%s记得的，拼起来才是这辈子。" % [_num(both.size()), them]


static func _num(n: int) -> String:
	return ["零", "一", "两", "三", "四", "五", "六", "七"][clampi(n, 0, 7)]


func _tap(pr: Print) -> void:
	if not done():
		hurry()
		return
	_enlarge(pr)


## 不等了：剩下的一起翻开
func hurry() -> void:
	for c: Dictionary in cols:
		if float(c.at) > _t:
			c.at = _t
	_next = _t + STEP


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	accept_event()
	if not done():
		hurry()
		return
	for i in cols.size():
		if cols[i].k.get("mine") == null and Rect2(Vector2(_x(i), size.y * ROWS[0]) - _card() / 2.0, _card()).has_point(event.position):
			fill.emit(int(cols[i].ch))


func _enlarge(pr: Print) -> void:
	shut_big()
	var veil := Control.new()
	_big = veil
	_big.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_big.mouse_filter = Control.MOUSE_FILTER_STOP
	_big.draw.connect(func() -> void: veil.draw_rect(Rect2(Vector2.ZERO, veil.size), Color(P.INK, 0.72)))
	_big.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			shut_big.call_deferred())
	add_child(_big)
	var one := Print.new()
	one.set_day(pr.day, pr.tex, pr.art, pr.nth)
	one.band = pr.band
	one.both = pr.both
	one.size = Vector2(840, 640)
	one.position = (size - one.size) / 2.0 - Vector2(0, 40)
	one.pressed.connect(func() -> void: shut_big.call_deferred())
	_big.add_child(one)


func shut_big() -> void:
	if _big != null:
		_big.queue_free()
		_big = null


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), P.PAPER)
	var sides := Kit.safe_sides(self)
	var x := sides.x + 74.0
	draw_string(P.serif(), Vector2(x, 118), "各自留下的那几天", HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_HERO, P.INK)
	draw_string(P.font(), Vector2(x, 168), "上头一排是你留的，底下一排是%s留的。" % them, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, P.INK_MID)
	if cols.is_empty():
		return
	_lines()
	var f := P.display()
	for i in cols.size():
		var c: Dictionary = cols[i]
		var name := str(titles[int(c.ch) - 1]) if int(c.ch) <= titles.size() else ""
		draw_string(f, Vector2(_x(i) - _wide() / 2.0, TOP - 24.0), name, HORIZONTAL_ALIGNMENT_CENTER, _wide(), P.FS_LABEL, P.INK)
		if c.mine == null:
			_hole(Vector2(_x(i), size.y * ROWS[0]), "没留。点一下补上")
		if c.ta == null:
			_hole(Vector2(_x(i), size.y * ROWS[1]), "你留了才翻得开" if bool(c.k.get("ta", false)) else "%s没留" % them)


func _hole(at: Vector2, text: String) -> void:
	var r := Rect2(at - _card() / 2.0, _card())
	draw_rect(r, Color(P.INK, 0.05))
	draw_rect(r, Color(P.INK, 0.25), false, 2.0)
	draw_string(P.font(), Vector2(r.position.x, at.y + 8.0), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, P.FS_CAPTION, P.INK_MID)


## 两排中间，青的一条、梅的一条：到了同一天的那一章并成一条，过了又分开
func _lines() -> void:
	var from := _x(0) - _wide() / 2.0
	var to := _x(cols.size() - 1) + _wide() / 2.0
	var mine := PackedVector2Array()
	var theirs := PackedVector2Array()
	var n := 160
	for s in n + 1:
		var px := lerpf(from, to, float(s) / n)
		var near := 0.0
		for i in cols.size():
			if _same(cols[i]):
				var j := clampf(_phase(cols[i]) - 1.0, 0.0, 1.0)
				near = maxf(near, j * (1.0 - smoothstep(0.42, 0.98, absf(px - _x(i)) / _wide())))
		var gap := 17.0 * (1.0 - near)
		mine.append(Vector2(px, _mid() - gap))
		theirs.append(Vector2(px, _mid() + gap))
	draw_polyline(mine, P.role_color(me), 7.0, true)
	draw_polyline(theirs, P.role_color("mei" if me == "qing" else "qing"), 7.0, true)
