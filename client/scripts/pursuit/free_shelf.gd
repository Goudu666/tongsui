extends RefCounted
## 「想做点什么」的头一页：一样一张，点一下就开始，会的几种做法自己换着来（docs/PURSUITS.md 6）。
## 练过的排前头，底下画着练到哪儿；想挑做法的，点右边那一条进去挑。
## 新来的先看见八样，一条线一样，「还有几样」再摆全。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Ink := preload("res://scripts/pursuit/free_ink.gd")
const Marks := preload("res://scripts/pursuit/free_marks.gd")
const Seals := preload("res://scripts/ui/habit_sheet.gd")
const T := preload("res://scripts/pursuit/free_text.gd")
const FIRST := 8
const COLS := 4
const WIDE_COLS := 5
const GAP := 10.0
## 没碰过的照这个先后摆：头八样一条线一样，看着就想点的在前头。没写的照内容里的先后跟在后头
const LURE := ["guitar", "work", "paint", "basketball", "cook", "read", "visit", "study", "dance", "ink", "sing", "photo", "football", "grow", "run", "piano", "chess", "swim", "badminton", "pingpong", "huqin"]


## 摆哪几张：[爱好, 几级那一行, 点了是不是翻页]。工作十三行收成一张，写着自己干的那行
static func cards(ui: Control) -> Array:
	var out: Array = []
	var pages := {}
	for h in ui._hobbies():
		var line := T.line(ui.m.content, str(h.line))
		if str(line.get("page", "")) == "":
			out.append([h, T.row(ui.mine, str(h.id)), not T.ways(h, T.level(ui.mine, str(h.id)), ui._age(), ui._flags()).any(func(w): return w[1] == "")])
		elif not pages.has(line.id):
			pages[line.id] = true
			out.append(_page_card(ui, line, h))
	var now := str(ui._me().get("id", ""))
	var rank := func(c: Array) -> float:
		if str(c[0].id) == now:
			return -1000.0
		var done := float(c[1][0]) + float(c[1][1]) / 100.0
		var at := LURE.find(str(c[0].get("mark", c[0].id)))
		return -done if done > 0.0 else 100.0 + (at if at >= 0 else LURE.size())
	var i := 0
	for c in out:  # 排序不稳：一样大的照原来的先后
		c.append(rank.call(c) + i * 0.0001)
		i += 1
	out.sort_custom(func(a, b): return a[3] < b[3])
	return out


## 工作、街坊：有自己一页的那条线。有活干的点一下就去上班，没活干的翻到找工作；串门点一下就出门，找谁翻进去挑
static func _page_card(ui: Control, line: Dictionary, any: Dictionary) -> Array:
	if str(line.id) != "work":
		var door := any.duplicate()
		door["more"] = "找谁"
		return [door, T.row(ui.mine, str(any.id)), false]
	var part: RefCounted = ui.part("work")
	var id := str(part.mine().get("id", ""))
	if id == "" or T.hobby(ui.m.content, id).is_empty():
		return [{"id": "work", "mark": "work", "line": "work", "name": str(line.name), "sub": part.line_sub()}, [0, 0, 0], true]
	var h := T.hobby(ui.m.content, id).duplicate()
	h.merge({"mark": "work", "name": "上班", "sub": str(h.name)}, true)
	return [h, T.row(ui.mine, id), false]


static func fill(ui: Control, box: VBoxContainer) -> void:
	var list := cards(ui)
	var known := list.filter(func(c): return float(c[1][0]) + float(c[1][1]) > 0.0).size()
	var few := ceili(maxf(FIRST, known) / float(COLS)) * COLS
	var all: bool = ui._all or list.size() <= few + 1
	var shown := list if all else list.slice(0, few)
	var grid := GridContainer.new()
	grid.columns = COLS if shown.size() <= COLS * 3 else WIDE_COLS
	grid.add_theme_constant_override("h_separation", int(GAP))
	grid.add_theme_constant_override("v_separation", int(GAP) - 4)
	box.add_child(grid)
	var tall := 212.0 if shown.size() <= COLS * 2 else 160.0 if grid.columns == COLS else 146.0 if shown.size() <= WIDE_COLS * 4 else 130.0  # 摆到五行就矮一点，底下那排键还得在页里
	var c: Color = ui._color()
	var i := 0
	for it in shown:
		var h: Dictionary = it[0]
		var id := str(h.id)
		var card := Card.new(h, T.line(ui.m.content, str(h.line)), it[1], c, str(ui._me().get("id", "")) == id, _sub(ui, it), tall)
		card.pressed.connect(func():
			if it[2]:
				ui.look(str(h.line), id)
			else:
				ui._choose(id, T.MIX))
		grid.add_child(card)
		if card.more and not it[2]:
			var b := More.new(c, str(h.get("more", "做法")))
			b.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
			b.offset_left = -card.strip_w()
			b.pressed.connect(func(): ui.look(str(h.line), id))
			card.add_child(b)
		card.modulate.a = 0.0
		card.create_tween().tween_property(card, "modulate:a", 1.0, 0.12).set_delay(0.02 + i * 0.02)
		i += 1
	while i < COLS:  # 只有一两样的时候也按四格宽摆
		var pad := Control.new()
		pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(pad)
		i += 1
	ui.foot(box, "" if all else "还有 %d 样" % (list.size() - shown.size()))


## 名字底下那行小字：练过的写叫法；没碰过的写头一种做法，看得见要去干什么
static func _sub(ui: Control, it: Array) -> String:
	var h: Dictionary = it[0]
	var lv := int(it[1][0])
	if h.has("sub"):
		return str(h.sub) if lv == 0 else "%s · %s" % [str(h.sub), ui._rank(h, lv)]
	if lv > 0:
		return ui._rank(h, lv)
	for w in T.ways(h, 0, ui._age(), ui._flags()):
		if w[1] == "":
			return str(w[0].name)
	return ""


class Card extends BaseButton:
	var id := ""
	var mark := ""
	var seal := ""
	var title := ""
	var sub := ""
	var row: Array = []
	var color := P.QING
	var now := false
	var more := false      ## 右边留一条「做法」

	func _init(h: Dictionary, line: Dictionary, r: Array, c: Color, doing: bool, small: String, tall: float) -> void:
		id = str(h.id)
		mark = str(h.get("mark", id))
		seal = str(line.get("mark", ""))
		title = str(h.name)
		sub = small
		row = r
		color = c
		now = doing
		more = int(r[0]) > 0 or h.has("more")
		custom_minimum_size = Vector2(0, tall)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_NONE
		accessibility_name = "%s，%s" % [title, ("%d 级" % int(r[0]) if int(r[0]) > 0 else sub)]
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)

	## 右边那一条多宽：摆全了的小张上窄一点，名字才写得大
	func strip_w() -> float:
		return 92.0 if custom_minimum_size.y > 180.0 else 76.0

	func _draw() -> void:
		var hot := is_hovered()
		var r := Rect2(Vector2(3, 8 if button_pressed else 3), size - Vector2(11, 12))
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, color if hot or now else P.SHADE, Vector2(2, 2) if button_pressed else Vector2(6, 7), 3.0)
		var tall := size.y > 180.0
		var low_row := size.y < 140.0   # 摆到五行的矮张：画往上提，给底下那行字让地方
		var room := r.size.x - (strip_w() if more else 0.0)
		var rad := 46.0 if tall else 28.0 if more else 29.0 if low_row else 34.0
		var at := Vector2(r.position.x + (22.0 if tall else 16.0) + rad, r.position.y + (76.0 if tall else 43.0 if low_row else 56.0))
		if mark in Marks.Kinds:
			Marks.draw(self, mark, at, rad, color.lerp(P.PAPER_HI, 0.35))
		else:
			Seals.draw_seal(self, at, rad * 0.8, seal, color)
		var x := at.x + rad + (20.0 if tall else 14.0)
		var w := r.position.x + room - x - (18.0 if tall else 8.0)
		var fs := 44 if tall else 36
		while fs > P.FS_CAPTION and Ink.width(P.serif(), title, fs) > w:
			fs -= 2
		Kit.text(self, Vector2(x, at.y + fs * 0.36), title, fs, P.INK, false, -1.0, P.serif())
		var low := r.end.y - (24.0 if tall else 13.0 if low_row else 18.0)
		var left := r.position.x + 22.0
		var wide := room - 36.0
		if int(row[0]) == 0 and float(row[1]) <= 0.0:
			Kit.text(self, Vector2(left, low), sub, P.FS_CAPTION, P.INK_MID, false, wide)
			return
		if tall:  # 小张上写不下叫法，印和条就够看了
			Kit.text(self, Vector2(left, low - 24.0), "正做着" if now else sub, P.FS_CAPTION, color.darkened(0.12) if now else P.INK_MID, false, wide, P.display() if now else null)
		if int(row[0]) > 0:
			Ink.draw_level(self, at + Vector2(rad, -rad) * 0.72, 21.0 if tall else 17.0, int(row[0]), color.darkened(0.12))
		Ink.draw_bar(self, Rect2(left, low - 14.0, wide, 14.0), 1.0 if int(row[2]) == 1 else float(row[1]) / 100.0, color)


## 卡片右边那一条：翻到这样爱好的几种做法
class More extends BaseButton:
	var color := P.QING
	var title := ""

	func _init(c: Color, s: String) -> void:
		color = c
		title = s
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		accessibility_name = s
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var top := 16.0
		var end := size.y - 24.0
		Kit.hair(self, Vector2(2.0, top), Vector2(2.0, end))
		var mid := Vector2(size.x / 2.0 - 5.0, (top + end) / 2.0)
		var ink := color.darkened(0.12) if is_hovered() else P.INK_MID
		Kit.text(self, mid + Vector2(-24.0, 2.0), title, P.FS_CAPTION, ink, false, -1.0, P.display())
		draw_polyline(PackedVector2Array([mid + Vector2(-6, 18), mid + Vector2(4, 28), mid + Vector2(-6, 38)]), ink, 4.0, true)
