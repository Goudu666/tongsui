extends "res://scripts/pursuit/part.gd"
## 盼头（服务器那头是 server/src/part_aims.ts，docs/PURSUITS.md 第 8 节）：
## 停下来的时候左上角牌子底下一直挂着三样想做成的，眼前的、这几年的、这辈子的，各走到几成；点开能换，点一下就去做。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Ink := preload("res://scripts/pursuit/free_ink.gd")
const T := preload("res://scripts/pursuit/free_text.gd")

const SPANS := ["now", "years", "life"]
const SPAN_NAME := {"now": "眼前", "years": "这几年", "life": "这辈子"}
const NEAR := 80          ## 过了八成就算快了
const FLASH := 3.0        ## 「成了」在那一行上停几秒

var board: Board
var pool: Dictionary = {}  ## 能挑的：{ now: [一行, …], … }
var _hit := {}             ## 各人成到第几回了
var _asked := -10.0
var _t := 0.0
var _next := 0.0


func setup() -> void:
	board = Board.new()
	board.visible = false
	ui.add_child(board)
	board.pressed.connect(func(): ui.open("aims"))


func mine() -> Dictionary:
	return T.dict(now.get(str(ui.m.my_role)))


func tab() -> Dictionary:
	return {"mark": "盼", "name": "盼头", "sub": ""} if not mine().is_empty() else {}


func on_state(was: Dictionary) -> void:
	board.put(rows(mine()), ui._color())
	for r in [str(ui.m.my_role), ui._other()]:
		var hit: Variant = T.dict(now.get(r)).get("hit")
		var n := int(hit[0]) if hit is Array else 0
		if n > int(_hit.get(r, 0)) and _hit.has(r) and not was.is_empty():  # 刚进来的时候那一回是老的
			_done(r, hit)
		_hit[r] = n


func _done(r: String, hit: Array) -> void:
	var span := str(hit[1])
	if r != str(ui.m.my_role):
		if span != "now":
			ui.tell("%s%s想做的，成了：%s" % [ui._name(), SPAN_NAME[span], str(hit[2])])
		return
	board.done(SPANS.find(span), str(hit[2]))
	if span == "now":
		ui.m.juice.cue("coin", -10.0)
	else:
		ui.drop(Hit.new(ui._color(), span, str(hit[2]), str(hit[3]), str(hit[4])), 7.0 if span == "life" else 5.0)


## 三行：[哪一格, 叫什么, 几成, 右头写什么, 快了没有]
func rows(got: Dictionary) -> Array:
	var out: Array = []
	for s in SPANS:
		if got.get(s) is Array:
			var r: Array = got[s]
			out.append([s, str(r[1]), int(r[2]), left_text(r), int(r[2]) >= NEAR])
	return out


## 正做着它，写再有几分钟；数得出件数的写件数；别的写几成
func left_text(r: Array) -> String:
	var me: Dictionary = ui._me()
	if str(r[4]) != "":
		return str(r[4])
	var here: bool = r[5] is Array and not me.is_empty() and str(r[5][0]) == str(me.get("id", "")) and (not str(r[0]).begins_with("wip") or str(r[5][1]) == str(me.get("way", "")))
	if here and int(r[3]) > 0:
		var mins := ceili(float(r[3]) / maxf(1.0, float(ui.state.get("spd", 3))))
		if mins <= 1:
			return "快了"
		if mins <= 60:
			return "再 %d 分钟" % mins
	return "%d%%" % int(r[2])


func tick(delta: float) -> void:
	_t += delta
	var m: Node = ui.m
	board.visible = ui.on() and not m.modal.visible and not m.screen.visible and not board.rows.is_empty() and ui.first.open("aims")
	if not board.visible:
		return
	if _t > _next:  # 换了一样做、换了快慢，右头写的跟着变
		_next = _t + 0.25
		board.put(rows(mine()), ui._color())
	var card: Rect2 = m.hud.me_rect()
	board.position = Vector2(card.position.x, m.hud.left_end() + 14.0)
	board.size = Vector2(card.size.x, Board.PAD * 2.0 + Board.ROW * board.rows.size())
	board.step(delta)


# ---------- 点开那一页 ----------

func on_reply(got: Dictionary) -> void:
	pool = got
	if ui.m.modal.visible and ui._page == key:
		ui.refill()


func fill(box: VBoxContainer) -> void:
	if _t - _asked > 1.5:
		_asked = _t
		send({"list": true})
	var got := mine()
	var c: Color = ui._color()
	Kit.label(box, "一直有三样挂着。不管它，会自己照脾气挑；想换哪一格，点底下的", P.FS_LABEL, P.INK_MID)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 22)
	box.add_child(cols)
	for s in SPANS:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 4)
		cols.add_child(col)
		Kit.label(col, SPAN_NAME[s], P.FS_H, P.INK)
		if got.get(s) is Array:
			var r: Array = got[s]
			var top := Ticket.new(r, left_text(r), c, true, _going(r))
			top.pressed.connect(_go.bind(r))
			col.add_child(top)
		var hung := str(got[s][0]) if got.get(s) is Array else ""
		for r in T.list(pool.get(s)):
			if str(r[0]) == hung:  # 头上那张就是它，底下不再列一遍
				continue
			var t := Ticket.new(r, left_text(r), c, false, "")
			t.pressed.connect(func():
				send({"span": s, "id": str(r[0])})
				ui.m.juice.cue("page", -8.0))
			col.add_child(t)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 20)
	box.add_child(foot)
	var ta := T.dict(now.get(ui._other()))
	if ta.get("life") is Array:
		var l := Kit.label(foot, "%s这辈子想%s，%d%%" % [ui._name(), str(ta.life[1]), int(ta.life[2])], P.FS_LABEL, P.INK_MID)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.size_flags_stretch_ratio = 2.4
	ui.m._quiet(foot, "接着手上的", ui.m._close_modal)


## 点了现在挂着的这样，会怎么样
func _going(r: Array) -> String:
	if not r[5] is Array:
		return ""
	var me: Dictionary = ui._me()
	if str(me.get("id", "")) == str(r[5][0]) and str(me.get("way", "")) == str(r[5][1]):
		return "正做着"
	return "这就去" + str(T.way(T.hobby(ui.m.content, str(r[5][0])), str(r[5][1])).get("name", ""))


func _go(r: Array) -> void:
	if r[5] is Array:
		ui.m._close_modal()
		if _going(r) != "正做着":
			var me: Dictionary = ui._me()
			ui.send({"do": str(r[5][0]), "way": str(r[5][1]), "mix": bool(me.get("mix", false)) and str(me.get("id", "")) == str(r[5][0])})


## 左上角牌子底下那张：一行一样，点一下摊开
class Board extends BaseButton:
	const ROW := 66.0
	const PAD := 8.0
	var rows: Array = []
	var color := P.QING
	var _flash := -1      ## 哪一行刚成了
	var _said := ""
	var _left := 0.0
	var _k: Array = [0.0, 0.0, 0.0]  ## 条画到哪，慢慢爬过去
	var _t := 0.0

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func put(r: Array, c: Color) -> void:
		for i in mini(r.size(), 3):
			if rows.size() <= i or rows[i][1] != r[i][1]:
				_k[i] = 0.0
		rows = r
		color = c
		accessibility_name = "盼头：" + "，".join(PackedStringArray(r.map(func(x): return "%s %d%%" % [x[1], x[2]])))
		queue_redraw()

	func done(i: int, what: String) -> void:
		_flash = i
		_said = what
		_left = FLASH
		queue_redraw()

	func step(delta: float) -> void:
		_t += delta
		_left = maxf(0.0, _left - delta)
		for i in mini(rows.size(), 3):
			_k[i] = lerpf(_k[i], int(rows[i][2]) / 100.0, 1.0 - exp(-delta * 4.0))
		queue_redraw()

	func _draw() -> void:
		Paper.sheet(get_canvas_item(), Rect2(Vector2.ZERO, size), P.PAPER_HI, P.INK, P.SHADE, Vector2(3, 5), 2.6)
		for i in rows.size():
			var r: Array = rows[i]
			var y := PAD + i * ROW
			if i > 0:
				Kit.hair(self, Vector2(14.0, y), Vector2(size.x - 14.0, y))
			var wide := size.x - 32.0
			if i == _flash and _left > 0.0:
				draw_rect(Rect2(4.0, y + 2.0, size.x - 8.0, ROW - 4.0), Color(P.LAMP, minf(1.0, _left * 1.5)))
				Kit.text(self, Vector2(16.0, y + 29.0), _said, P.FS_CAPTION, P.INK, false, wide, P.display())
				Kit.text(self, Vector2(16.0, y + 57.0), "成了", P.FS_CAPTION, P.INK, false, -1.0, P.serif())
				continue
			var near: bool = r[4]
			Kit.text(self, Vector2(16.0, y + 29.0), str(r[1]), P.FS_CAPTION, P.INK, false, wide, P.display())
			Kit.text(self, Vector2(16.0, y + 57.0), SPAN_NAME[r[0]], P.FS_CAPTION, P.INK_MID)
			var tw := Ink.width(P.display(), str(r[3]), P.FS_CAPTION)
			Kit.text(self, Vector2(size.x - 16.0, y + 57.0), str(r[3]), P.FS_CAPTION, P.INK, true, -1.0, P.display())
			var bar := Rect2(98.0, y + 41.0, maxf(40.0, size.x - 98.0 - 16.0 - tw - 12.0), 13.0)
			Ink.draw_bar(self, bar, _k[i], color, 0.0)
			if near:  # 快了：条的那头一闪一闪
				draw_circle(Vector2(bar.position.x + bar.size.x * _k[i], bar.get_center().y), 9.0 + 2.5 * sin(_t * 5.0), P.LAMP)
				draw_arc(Vector2(bar.position.x + bar.size.x * _k[i], bar.get_center().y), 9.0 + 2.5 * sin(_t * 5.0), 0.0, TAU, 24, P.INK, 2.0, true)


## 那一页上的一张：现在挂着的大一点、深底，能挑的小一点
class Ticket extends BaseButton:
	var row: Array
	var left := ""
	var color := P.QING
	var on := false
	var go := ""

	func _init(r: Array, l: String, c: Color, picked: bool, going: String) -> void:
		row = r
		left = l
		color = c
		on = picked
		go = going
		custom_minimum_size = Vector2(0, 126 if on else 84)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_NONE
		accessibility_name = "%s，%s" % [str(r[1]), l]
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var r := Rect2(Vector2(2, 4), size - Vector2(8, 12))
		Paper.sheet(get_canvas_item(), r, P.INK if on else P.PAPER_HI, P.INK, color if on or is_hovered() else P.SHADE, Vector2(4, 5), 2.6)
		var x := r.position.x + 18.0
		var ink := P.PAPER_HI if on else P.INK
		var name := str(row[1])
		var fs := P.FS_LABEL
		while fs > P.FS_CAPTION and Ink.width(P.display(), name, fs) > r.size.x - 36.0:
			fs -= 1
		Kit.text(self, Vector2(x, r.position.y + 32.0), name, fs, ink, false, r.size.x - 36.0, P.display())
		var tw := Ink.width(P.display(), left, P.FS_CAPTION)
		Kit.text(self, Vector2(r.end.x - 18.0, r.position.y + 60.0), left, P.FS_CAPTION, ink, true, -1.0, P.display())
		Ink.draw_bar(self, Rect2(x, r.position.y + 44.0, r.size.x - 36.0 - tw - 14.0, 13.0), int(row[2]) / 100.0, color)
		if on:
			Kit.text(self, Vector2(x, r.position.y + 97.0), go if go != "" else "挂着", P.FS_CAPTION, P.PAPER_DARK)


## 这几年的、这辈子的成了：升上来一张
class Hit extends Control:
	const W := 760.0
	var color := P.QING
	var span := ""
	var title := ""
	var text := ""
	var next := ""

	func _init(c: Color, s: String, name: String, done: String, then: String) -> void:
		color = c
		span = s
		title = name
		text = done
		next = then
		size = Vector2(W, 218.0 if s == "life" else 186.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var life := span == "life"
		Paper.sheet(get_canvas_item(), Rect2(Vector2.ZERO, size), P.PAPER_HI, P.INK, P.LAMP if life else color, Vector2(7, 9), 4.0)
		draw_rect(Rect2(4, 4, size.x - 8.0, 22 if life else 10), P.LAMP)
		Paper.tape(self, Vector2(size.x / 2.0, 0.0), 150.0)
		var y := 34.0 if life else 14.0
		Kit.text(self, Vector2(32.0, y + 34.0), SPAN_NAME[span] + "想做的，成了", P.FS_CAPTION, color, false, -1.0, P.display())
		var fs := P.FS_TITLE
		while fs > P.FS_BODY and Ink.width(P.serif(), title, fs) > W - 64.0:
			fs -= 2
		Kit.text(self, Vector2(32.0, y + 90.0), title, fs, P.INK, false, W - 64.0, P.serif())
		Kit.text(self, Vector2(32.0, y + 126.0), text, P.FS_CAPTION, P.INK_MID, false, W - 64.0)
		if next != "":
			Kit.text(self, Vector2(32.0, y + 160.0), "往后想着：" + next, P.FS_LABEL, P.INK, false, W - 64.0, P.display())
