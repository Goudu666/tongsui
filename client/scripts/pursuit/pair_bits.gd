extends RefCounted
## 两个人之间的事，界面上的几样小部件（docs/PAIR.md）。只画，字和数是 parts/pair.gd 理好的：
##   Card    一张能点的票：合做哪一件、赌什么、偷偷做哪样
##   Joint   合着做的那件：几样活各到几成；底下一根条，两个人的颜色从两头往中间涂
##   Versus  打着的赌：两个数对着摆
##   Plain   一张只有字的纸
##   Board   赌输了挂在胸前的牌子
##   Named   名字揭开那一下：两个半截从两头滑过来，对上
##   Mark    搭伙的记号：青、梅两个圆叠着，当中写几级
##   Bond    那一页顶上：几级、下一级多出来什么
##   Grow    搭伙升了一级
##   Today   天黑那几秒：今天两个人一块儿过了什么

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Ink := preload("res://scripts/pursuit/free_ink.gd")
const Summary := preload("res://scripts/ui/life_summary.gd")


class Card extends BaseButton:
	var title := ""
	var line := ""
	var foot := ""
	var color := P.QING
	var on := false

	func _init(head: String, mid: String, low: String, c: Color, picked := false, h := 172.0) -> void:
		title = head
		line = mid
		foot = low
		color = c
		on = picked
		custom_minimum_size = Vector2(0, h)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_NONE
		accessibility_name = "，".join(PackedStringArray([head, mid, low].filter(func(x): return x != "")))
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var lift := 6.0 if is_hovered() and not button_pressed else 0.0
		var r := Rect2(Vector2(3, 9.0 - lift), size - Vector2(12, 20))
		Paper.sheet(get_canvas_item(), r, P.INK if on else P.PAPER_HI, P.INK, color if on or is_hovered() else P.SHADE, Vector2(6, 7), 3.0)
		var ink := P.PAPER_HI if on else P.INK
		var x := r.position.x + 22.0
		var w := r.size.x - 44.0
		var fs := P.FS_H
		while fs > P.FS_LABEL and Ink.width(P.serif(), title, fs) > w:
			fs -= 2
		Kit.text(self, Vector2(x, r.position.y + 58.0), title, fs, ink, false, w, P.serif())
		if line != "":
			Kit.text(self, Vector2(x, r.position.y + 98.0), line, P.FS_CAPTION, Color(ink, 0.85) if on else P.INK_MID, false, w)
		if foot != "":
			Kit.text(self, Vector2(x, r.end.y - 18.0), foot, P.FS_CAPTION, color.lightened(0.35) if on else color.darkened(0.12), false, w, P.display())


class Joint extends Control:
	var title := ""
	var parts: Array = []     ## [名字, 几轮, 一共几轮, 谁正添着]
	var who: Array = [0, 0]   ## 我添了几轮、TA 添了几轮
	var names: Array = ["", ""]
	var colors: Array = [P.QING, P.MEI]
	var need := 1

	func _init(head: String, rows: Array, by: Array, called: Array, ink: Array, all: int) -> void:
		title = head
		parts = rows
		who = by
		names = called
		colors = ink
		need = maxi(1, all)
		custom_minimum_size = Vector2(0, 178.0 + 58.0 * rows.size())
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2(3, 6), size - Vector2(12, 18))
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, P.OVERLAP, Vector2(6, 7), 3.2)
		var x := r.position.x + 28.0
		Kit.text(self, Vector2(x, r.position.y + 54.0), title, P.FS_H, P.INK, false, -1.0, P.serif())
		var right := r.end.x - 28.0
		Kit.text(self, Vector2(right, r.position.y + 50.0), "做成了，一人起半个名字", P.FS_CAPTION, P.INK_MID, true)
		var y := r.position.y + 78.0
		for p in parts:
			var full: bool = int(p[1]) >= int(p[2])
			Kit.text(self, Vector2(x, y + 33.0), str(p[0]), P.FS_LABEL, P.INK, false, 190.0, P.display())
			Ink.draw_bar(self, Rect2(x + 200.0, y + 13.0, r.size.x * 0.44, 20.0), float(p[1]) / float(p[2]), P.OVERLAP)
			Kit.text(self, Vector2(x + 218.0 + r.size.x * 0.44, y + 33.0), "齐了" if full else "%d / %d" % [int(p[1]), int(p[2])], P.FS_CAPTION, P.INK, false, -1.0, P.display())
			if str(p[3]) != "":
				Kit.text(self, Vector2(right, y + 33.0), str(p[3]), P.FS_CAPTION, P.INK_MID, true)
			y += 58.0
		# 两个人的颜色从两头往中间涂，碰上就成了
		var b := Rect2(x, r.end.y - 34.0, r.size.x - 56.0, 18.0)
		var ci := get_canvas_item()
		Paper.slab(ci, b, P.PAPER_DARK)
		var a := b.size.x * clampf(float(who[0]) / need, 0.0, 1.0)
		var c := b.size.x * clampf(float(who[1]) / need, 0.0, 1.0)
		if a > 1.0:
			Paper.slab(ci, Rect2(b.position, Vector2(a, b.size.y)), colors[0])
		if c > 1.0:
			Paper.slab(ci, Rect2(b.end.x - c, b.position.y, c, b.size.y), colors[1])
		Paper.stroke(ci, Paper.outline(b, 3.0), P.INK, 2.2, true, b.size.x)
		Kit.text(self, Vector2(b.position.x, b.position.y - 10.0), "%s添了 %d" % [names[0], int(who[0])], P.FS_CAPTION, colors[0].darkened(0.1), false, -1.0, P.display())
		Kit.text(self, Vector2(b.end.x, b.position.y - 10.0), "%s添了 %d" % [names[1], int(who[1])], P.FS_CAPTION, colors[1].darkened(0.1), true, -1.0, P.display())


class Versus extends Control:
	var title := ""
	var low := ""
	var have: Array = [0, 0]
	var names: Array = ["", ""]
	var colors: Array = [P.QING, P.MEI]
	var words := false   ## 不数数的赌（谁先坐不住）：当中写「都没动」

	func _init(head: String, foot: String, n: Array, called: Array, ink: Array, say: bool) -> void:
		title = head
		low = foot
		have = n
		names = called
		colors = ink
		words = say
		custom_minimum_size = Vector2(0, 262)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2(3, 6), size - Vector2(12, 18))
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, P.LAMP, Vector2(6, 7), 3.2)
		var mid := r.get_center().x
		var tw := Ink.width(P.serif(), title, P.FS_H)
		Kit.text(self, Vector2(mid - tw / 2.0, r.position.y + 58.0), title, P.FS_H, P.INK, false, -1.0, P.serif())
		for i in 2:
			var at := Vector2(mid + (-300.0 if i == 0 else 300.0), r.position.y + 150.0)
			var s := "还坐着" if words else str(int(have[i]))
			var f := P.display() if words else P.num()
			var fs := P.FS_H if words else 76
			Kit.text(self, Vector2(at.x - Ink.width(f, s, fs) / 2.0, at.y + (0.0 if words else 14.0)), s, fs, colors[i], false, -1.0, f)
			Kit.text(self, Vector2(at.x - Ink.width(P.display(), str(names[i]), P.FS_LABEL) / 2.0, at.y + 58.0), str(names[i]), P.FS_LABEL, P.INK, false, -1.0, P.display())
		Kit.text(self, Vector2(mid - Ink.width(P.serif(), "比", P.FS_TITLE) / 2.0, r.position.y + 156.0), "比", P.FS_TITLE, P.INK_SOFT, false, -1.0, P.serif())
		Kit.text(self, Vector2(mid - Ink.width(P.font(), low, P.FS_CAPTION) / 2.0, r.end.y - 16.0), low, P.FS_CAPTION, P.INK_MID)


class Plain extends Control:
	var title := ""
	var line := ""
	var pct := -1
	var color := P.QING

	func _init(head: String, say: String, c: Color, k := -1) -> void:
		title = head
		line = say
		color = c
		pct = k
		custom_minimum_size = Vector2(0, 150 if k < 0 else 190)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2(3, 6), size - Vector2(12, 18))
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, color, Vector2(6, 7), 3.2)
		Kit.text(self, Vector2(r.position.x + 28.0, r.position.y + 58.0), title, P.FS_H, P.INK, false, r.size.x - 56.0, P.serif())
		Kit.text(self, Vector2(r.position.x + 28.0, r.position.y + 100.0), line, P.FS_LABEL, P.INK_MID, false, r.size.x - 56.0)
		if pct >= 0:
			Ink.draw_bar(self, Rect2(r.position.x + 28.0, r.end.y - 40.0, r.size.x - 150.0, 20.0), pct / 100.0, color)
			Kit.text(self, Vector2(r.end.x - 28.0, r.end.y - 21.0), "%d%%" % pct, P.FS_LABEL, P.INK, true, -1.0, P.num())


## 一根绳两个角，牌子跟着人晃
class Board extends Control:
	var text := ""
	var color := P.MEI
	var neck := Vector2.ZERO
	var wide := 40.0      ## 脸多宽：绳子从脖子两边下来

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func put(s: String, c: Color, face: Rect2) -> void:
		text = s
		color = c
		neck = Vector2(face.get_center().x, face.end.y)
		wide = face.size.x
		accessibility_name = s
		queue_redraw()

	func _draw() -> void:
		var w := Ink.width(P.serif(), text, P.FS_BODY) + 40.0
		var top := neck.y + wide * 0.62
		var tilt := sin(Time.get_ticks_msec() / 700.0) * 0.03
		draw_set_transform(neck, tilt)
		var r := Rect2(-w / 2.0, top - neck.y, w, 60.0)
		for side in [-1.0, 1.0]:
			draw_line(Vector2(side * wide * 0.3, 0), Vector2(side * (w / 2.0 - 16.0), r.position.y + 8.0), P.INK, 3.0, true)
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, color, Vector2(4, 5), 3.0)
		Kit.text(self, Vector2(-w / 2.0 + 20.0, r.position.y + 43.0), text, P.FS_BODY, P.INK, false, -1.0, P.serif())
		draw_set_transform(Vector2.ZERO)


## 起名字的时候谁也看不见谁挑的，这一下才对上
class Named extends Control:
	const H := 210.0
	var head := ""
	var tail := ""
	var low := ""
	var colors: Array = [P.QING, P.MEI]
	var k := 0.0     ## 滑到哪了，1 是对上
	var fs := 60

	func _init(a: String, b: String, foot: String, ca: Color, cb: Color, most: float) -> void:
		head = a
		tail = b
		low = foot
		colors = [ca, cb]
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		while fs > P.FS_H and _wide() > most:
			fs -= 2
		size = Vector2(maxf(700.0, _wide()), H)
		pivot_offset = size / 2.0
		accessibility_name = "《%s%s》，%s" % [a, b, foot]

	func _wide() -> float:
		return Ink.width(P.serif(), head + tail, fs) + 120.0

	func _draw() -> void:
		var ci := get_canvas_item()
		var wa := Ink.width(P.serif(), head, fs)
		var wb := Ink.width(P.serif(), tail, fs)
		var x := (size.x - wa - wb) / 2.0
		var gap := (1.0 - k) * 340.0
		var y := 18.0
		var h := 112.0
		var a := clampf(k * 1.6, 0.0, 1.0)
		var left := Rect2(x - 40.0 - gap, y, wa + 40.0, h)
		var right := Rect2(x + wa + gap, y, wb + 40.0, h)
		modulate.a = minf(modulate.a, 1.0)
		Paper.sheet(ci, right, Color(colors[1], a), Color(P.INK, a), P.SHADE, Vector2(6, 8), 3.4)
		Paper.sheet(ci, left, Color(colors[0], a), Color(P.INK, a), P.SHADE, Vector2(6, 8), 3.4)
		Kit.text(self, Vector2(left.position.x + 40.0, y + h / 2.0 + fs * 0.36), head, fs, Color(P.PAPER_HI, a), false, -1.0, P.serif())
		Kit.text(self, Vector2(right.position.x, y + h / 2.0 + fs * 0.36), tail, fs, Color(P.PAPER_HI, a), false, -1.0, P.serif())
		if k >= 1.0:
			var w := Ink.width(P.display(), low, P.FS_LABEL) + 48.0
			var r := Rect2((size.x - w) / 2.0, y + h + 14.0, w, 50.0)
			Paper.sheet(ci, r, P.PAPER_HI, P.INK, P.LAMP, Vector2(4, 5), 2.6)
			Kit.text(self, Vector2(r.position.x + 24.0, r.position.y + 35.0), low, P.FS_LABEL, P.INK, false, -1.0, P.display())


## 搭伙几级的那个印：两个圆叠着，一人一个颜色，当中写几级
class Mark extends RefCounted:
	static func draw_bond(c: CanvasItem, at: Vector2, r: float, lv: int, ca: Color, cb: Color, a := 1.0) -> void:
		c.draw_circle(at + Vector2(-r * 0.5, 0), r, Color(ca, a), true, -1.0, true)
		c.draw_circle(at + Vector2(r * 0.5, 0), r, Color(cb, a * 0.86), true, -1.0, true)
		var fs := int(r * 1.15)
		var w := Ink.width(P.display(), str(lv), fs)
		Kit.text(c, at + Vector2(-w / 2.0, fs * 0.36), str(lv), fs, Color(P.PAPER_HI, a), false, -1.0, P.display())


## 「和TA」那一页顶上：搭伙几级、离下一级多远、下一级多出来什么
class Bond extends Control:
	var lv := 1
	var now := ""
	var next := ""
	var k := 0.0
	var colors: Array = [P.QING, P.MEI]

	func _init(level: int, called: String, part: float, perk: String, ca: Color, cb: Color) -> void:
		lv = level
		now = called
		k = part
		next = perk
		colors = [ca, cb]
		custom_minimum_size = Vector2(0, 72)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		accessibility_name = "搭伙 %d 级，%s。%s" % [lv, now, next]

	func _draw() -> void:
		Mark.draw_bond(self, Vector2(48, 34), 27.0, lv, colors[0], colors[1])
		var x := 104.0
		Kit.text(self, Vector2(x, 30), "搭伙 %d 级" % lv, P.FS_LABEL, P.INK, false, -1.0, P.display())
		var w := Ink.width(P.display(), "搭伙 %d 级" % lv, P.FS_LABEL)
		Kit.text(self, Vector2(x + w + 16.0, 30), now, P.FS_CAPTION, colors[0], false, -1.0, P.display())
		var nw := minf(Ink.width(P.font(), next, P.FS_CAPTION), size.x * 0.6)
		Kit.text(self, Vector2(size.x - nw - 4.0, 30), next, P.FS_CAPTION, P.INK_MID, false, nw + 4.0)
		var bar := Rect2(x, 46, size.x - x - 4.0, 14)
		draw_rect(bar, P.PAPER_DARK)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(k, 0.0, 1.0), bar.size.y)), P.OVERLAP)
		draw_rect(bar, P.INK, false, 2.0)


## 搭伙升了一级：底下升上来一张，两边屏上同时看见
class Grow extends Control:
	var lv := 1
	var rank := ""
	var perk := ""
	var colors: Array = [P.QING, P.MEI]
	var stamp := 0.0

	func _init(level: int, called: String, more: String, ca: Color, cb: Color) -> void:
		lv = level
		rank = called
		perk = more
		colors = [ca, cb]
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var wide := maxf(Ink.width(P.serif(), _title(), P.FS_TITLE) + 20.0 + Ink.width(P.display(), rank, P.FS_BODY), Ink.width(P.font(), perk, P.FS_LABEL))
		size = Vector2(maxf(720.0, 212.0 + wide + 36.0), 140.0)
		pivot_offset = size / 2.0
		accessibility_name = "搭伙 %d 级，%s。%s" % [lv, rank, perk]

	func _title() -> String:
		return "搭伙 %d 级" % lv

	func _draw() -> void:
		Paper.sheet(get_canvas_item(), Rect2(Vector2.ZERO, size), P.PAPER_HI, P.INK, P.OVERLAP, Vector2(7, 9), 4.0)
		draw_rect(Rect2(4, 4, size.x / 2.0 - 4.0, 10), colors[0])
		draw_rect(Rect2(size.x / 2.0, 4, size.x / 2.0 - 4.0, 10), colors[1])
		if stamp > 0.0:
			Mark.draw_bond(self, Vector2(108.0, 76.0), 44.0 * lerpf(2.4, 1.0, clampf(stamp, 0.0, 1.0)), lv, colors[0], colors[1], minf(1.0, stamp * 1.4))
		Kit.text(self, Vector2(212.0, 66.0), _title(), P.FS_TITLE, P.INK, false, -1.0, P.serif())
		Kit.text(self, Vector2(232.0 + Ink.width(P.serif(), _title(), P.FS_TITLE), 62.0), rank, P.FS_BODY, P.OVERLAP, false, -1.0, P.display())
		Kit.text(self, Vector2(212.0, 110.0), perk, P.FS_LABEL, P.INK_MID, false, size.x - 236.0)


## 做成过的一样：名字、是件什么、几岁做的，底下一条是两个人各添了多少。还没做过的只有个虚框
class Done extends Control:
	const H := 124.0
	var title := ""
	var what := ""
	var share: Array = []
	var colors: Array = [P.QING, P.MEI]

	func _init(called: String, thing: String, halves: Array, ca: Color, cb: Color) -> void:
		title = called
		what = thing
		share = halves
		colors = [ca, cb]
		custom_minimum_size = Vector2(0, H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		accessibility_name = "%s，%s" % [title, what] if title != "" else "还没做过：" + what

	func _draw() -> void:
		var r := Rect2(Vector2(3, 4), size - Vector2(12, 14))
		var x := r.position.x + 22.0
		var room := r.size.x - 44.0
		if title == "":
			for a: Array in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.position.x, r.end.y), r.end], [r.position, Vector2(r.position.x, r.end.y)], [Vector2(r.end.x, r.position.y), r.end]]:
				draw_dashed_line(a[0], a[1], P.INK_SOFT, 2.0, 12.0)
			Kit.text(self, Vector2(x, r.position.y + 50.0), what, P.FS_LABEL, P.INK_MID, false, room)
			Kit.text(self, Vector2(x, r.position.y + 86.0), "还没做过", P.FS_CAPTION, P.INK_SOFT, false, room)
			return
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, P.SHADE, Vector2(5, 6), 3.0)
		var fs := P.FS_BODY
		while fs > P.FS_CAPTION and Ink.width(P.serif(), title, fs) > room:
			fs -= 1
		Kit.text(self, Vector2(x, r.position.y + 44.0), title, fs, P.INK, false, room, P.serif())
		Kit.text(self, Vector2(x, r.position.y + 78.0), what, P.FS_CAPTION, P.INK_MID, false, room)
		if share.size() == 2 and int(share[0]) + int(share[1]) > 0:
			var k := float(share[0]) / (int(share[0]) + int(share[1]))
			draw_rect(Rect2(x, r.end.y - 18.0, room * k, 8.0), colors[0])
			draw_rect(Rect2(x + room * k, r.end.y - 18.0, room * (1.0 - k), 8.0), colors[1])


## 点的那样做成了送过来：左边一条票根是做的人的颜色，盖着「给你的」，右边头一行是点的什么
class Gift extends Control:
	const STUB := 168.0
	const WIDE := 660.0
	var wish := ""
	var seal := ""
	var rows := PackedStringArray()
	var ink: Color = P.QING
	var stamp := 0.0

	## most：底边两头的按钮当中有多宽
	func _init(asked: String, text: String, word: String, by: Color, most := 1000.0) -> void:
		wish = asked
		seal = word
		ink = by
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		rows = Summary.wrap_text(text, clampf(most - STUB - 68.0, 400.0, WIDE), P.FS_BODY, true)
		var w := Ink.width(P.font(), wish, P.FS_CAPTION)
		for r in rows:
			w = maxf(w, Ink.width(P.font(), r, P.FS_BODY))
		size = Vector2(maxf(640.0, STUB + 32.0 + w + 36.0), 84.0 + rows.size() * 44.0)
		pivot_offset = size / 2.0
		accessibility_name = "%s。%s" % [asked, text]

	func _draw() -> void:
		var ci := get_canvas_item()
		Paper.sheet(ci, Rect2(Vector2.ZERO, size), P.PAPER_HI, P.INK, P.OVERLAP, Vector2(7, 9), 4.0)
		draw_rect(Rect2(4, 4, STUB - 4.0, size.y - 8.0), ink)
		var y := 14.0
		while y < size.y - 10.0:  # 撕口
			draw_circle(Vector2(STUB, y), 4.0, P.PAPER_HI, true, -1.0, true)
			y += 16.0
		if stamp > 0.0:
			var k := lerpf(1.9, 1.0, stamp)
			draw_set_transform(Vector2(STUB / 2.0, size.y / 2.0), -0.12, Vector2(k, k))
			var w := Ink.width(P.display(), seal, P.FS_BODY)
			draw_rect(Rect2(-w / 2.0 - 12.0, -28.0, w + 24.0, 56.0), Color(P.PAPER_HI, stamp), false, 3.0)
			Kit.text(self, Vector2(-w / 2.0, P.FS_BODY * 0.36), seal, P.FS_BODY, Color(P.PAPER_HI, stamp), false, -1.0, P.display())
			draw_set_transform(Vector2.ZERO)
		var x := STUB + 32.0
		Kit.text(self, Vector2(x, 48.0), wish, P.FS_CAPTION, P.INK_MID)
		for i in rows.size():
			Kit.text(self, Vector2(x, 94.0 + i * 44.0), rows[i], P.FS_BODY, P.INK)


## 天黑那几秒的一张小条：今天两个人一块儿过了什么，明天头一样盼什么
class Today extends Control:
	var day := 1
	var best := ""
	var next := ""
	var rows: Array = []       ## [[名字, 颜色, 添几笔, 帮几回], …]
	var gain := 0.0
	var k := 0.0               ## 0 到 1，攒的那几点数上来

	## got 是服务器的 today：[攒了多少, 青添, 青帮, 梅添, 梅帮, 最要紧的一桩, 明天盼什么]
	func _init(d: int, got: Array, qing: String, mei: String, ca: Color, cb: Color) -> void:
		day = d
		gain = float(got[0])
		rows = [[qing, ca, int(got[1]), int(got[2])], [mei, cb, int(got[3]), int(got[4])]]
		best = str(got[5])
		next = str(got[6])
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var wide := maxf(Ink.width(P.display(), best, P.FS_BODY), Ink.width(P.font(), next, P.FS_LABEL))
		var half := maxf(Ink.width(P.font(), said(rows[0]), P.FS_CAPTION), Ink.width(P.font(), said(rows[1]), P.FS_CAPTION)) + 48.0
		size = Vector2(clampf(maxf(wide + 88.0, half * 2.0 + 72.0), 680.0, 1100.0), 250.0 if best != "" else 196.0)
		accessibility_name = "第 %d 天。%s。%s，%s。%s" % [day, best, said(rows[0]), said(rows[1]), next]

	static func said(r: Array) -> String:
		var bits: Array[String] = []
		if int(r[2]) > 0:
			bits.append("添了 %d 笔" % int(r[2]))
		if int(r[3]) > 0:
			bits.append("帮了 %d 回" % int(r[3]))
		return "%s %s" % [r[0], "，".join(bits) if not bits.is_empty() else "忙自己的"]

	func _draw() -> void:
		Paper.sheet(get_canvas_item(), Rect2(Vector2.ZERO, size), P.PAPER_HI, P.INK, P.OVERLAP, Vector2(7, 9), 4.0)
		Kit.text(self, Vector2(36, 50), "第 %d 天" % day, P.FS_LABEL, P.INK_MID, false, -1.0, P.display())
		if gain > 0.0:
			var t := "搭伙 +%d" % roundi(gain * k)
			Kit.text(self, Vector2(size.x - 36.0 - Ink.width(P.display(), t, P.FS_LABEL), 50), t, P.FS_LABEL, P.OVERLAP, false, -1.0, P.display())
		var y := 104.0
		if best != "":
			Kit.text(self, Vector2(36, y), best, P.FS_BODY, P.INK, false, size.x - 72.0, P.display())
			y += 54.0
		var half := (size.x - 72.0) / 2.0
		for i in 2:
			var x := 36.0 + half * i
			draw_circle(Vector2(x + 9.0, y - 9.0), 9.0, rows[i][1])
			Kit.text(self, Vector2(x + 28.0, y), said(rows[i]), P.FS_CAPTION, P.INK, false, half - 36.0)
		y += 24.0
		draw_line(Vector2(36, y), Vector2(size.x - 36.0, y), P.PAPER_DARK, 3.0)
		Kit.text(self, Vector2(36, y + 42.0), next, P.FS_LABEL, P.INK_MID, false, size.x - 72.0)
