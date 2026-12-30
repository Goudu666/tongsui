extends RefCounted
## 「工作」那页的几张纸（docs/WORK.md 第 7 节），只画，字和数都是 parts/work.gd 理好的：
##   Badge   工牌：哪一行、什么职位、十级的楼梯（我和对头各站在哪一级）、三个人各有多近、离考评还多远
##   Offer   换一行、开店的一张票
##   Task    今天交代的那件活：点一下就去干；店里攒钱要添的那样也用它（画成一条）
##   Hand    手底下的一个人：站着的样子、长到几成，点一下多教教
##   Hard    别人做不了的难题：四件做成了几件、手上这件几成把握，点一下拉上对头
##   Front   自己的店面：招牌、橱窗里的招牌货、做大了几步、门口站着的熟客、今天来了几位

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Icons := preload("res://scripts/ui/icons.gd")
const Seals := preload("res://scripts/ui/habit_sheet.gd")
const Ink := preload("res://scripts/pursuit/free_ink.gd")
const Money := preload("res://scripts/ui/money.gd")


class Badge extends Control:
	const H := 268.0
	const STAIRS := 0.56      ## 楼梯占多宽
	var color := P.QING
	var mark := ""            ## 印上那个字
	var title := ""           ## 组长
	var trade := ""           ## 坐办公室 / 招牌
	var lv := 0
	var pct := 0
	var next := ""            ## 下一级叫什么
	var foe := 0              ## 对头几级
	var hot := false          ## 对头这一阵憋着劲
	var seat := ""            ## 八级那个位置：open 空着 / me 我坐着 / foe 让对头坐了
	var people: Array = []    ## [叫什么, 几分近（0~10）, 是什么人]
	var review := ""          ## 离季度考评还有 12 轮
	var perf := 0
	var stars := 0
	var ta := ""              ## 小满在后厨，二灶

	func _init(c: Color, d: Dictionary) -> void:
		color = c
		for k in d:
			set(k, d[k])
		custom_minimum_size = Vector2(0, H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		accessibility_name = "%s，%s，%d 级" % [trade, title, lv]

	## 第 i 级（1 到 10）的台面：左上角和宽
	func stair(i: int) -> Rect2:
		var w := (size.x * STAIRS - 60.0) / 10.0
		var rise := 11.0
		var y := 206.0 - rise * (i - 1)
		return Rect2(28.0 + w * (i - 1), y, w - 4.0, 232.0 - y)

	func _draw() -> void:
		var r := Rect2(Vector2(3, 4), size - Vector2(12, 14))
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, color, Vector2(6, 7), 3.4)
		Seals.draw_seal(self, Vector2(64.0, 58.0), 32.0, mark, color)
		var x := 112.0
		x += Kit.text(self, Vector2(x, 62.0), title, P.FS_TITLE - 4, P.INK, false, -1.0, P.serif()) + 18.0
		Kit.text(self, Vector2(x, 60.0), trade, P.FS_LABEL, color.darkened(0.12), false, size.x * STAIRS - x, P.display())
		for i in range(1, 11):
			var s := stair(i)
			var on := i <= lv
			draw_rect(s, color if on else P.PAPER_DARK)
			if i == lv + 1 and pct > 0:  # 正往上迈的那一级，走了几成填几成
				draw_rect(Rect2(s.position, Vector2(s.size.x * pct / 100.0, s.size.y)), Color(color, 0.45))
			draw_rect(s, P.INK, false, 2.0)
			if i in [1, 5, 8, 10] or i == lv:
				var n := str(i)
				var nw := Ink.width(P.num(), n, P.FS_CAPTION)
				if s.size.y > 30.0:
					Kit.text(self, Vector2(s.get_center().x - nw / 2.0, s.end.y - 8.0), n, P.FS_CAPTION, P.PAPER_HI if on else P.INK_MID, false, -1.0, P.num())
		if seat != "" and lv != 8 and foe != 8:  # 有人站在八级那一阶上，椅子就不画了，叠在一块儿看不清
			_chair(stair(8), {"me": color, "foe": P.MEI}.get(seat, P.PAPER_HI))
		if foe > 0 and people.size() == 3:
			_stand(foe, str(people[2][0]), P.MEI if hot else P.INK_MID, foe == lv)
		if lv > 0:
			_stand(lv, "我", color, false)
		# 右边：三个人，考评
		var left := size.x * STAIRS + 6.0
		var right := r.end.x - 22.0
		Kit.hair(self, Vector2(left - 18.0, 24.0), Vector2(left - 18.0, size.y - 34.0))
		var y := 46.0
		for p in people:
			Kit.text(self, Vector2(left, y), str(p[2]), P.FS_CAPTION, P.INK_MID)
			Kit.text(self, Vector2(left + 62.0, y + 1.0), str(p[0]), P.FS_LABEL, P.INK, false, 138.0, P.serif())
			for i in 5:
				var at := Vector2(left + 220.0 + i * 24.0, y - 9.0)
				var full := clampf(float(p[1]) / 2.0 - i, 0.0, 1.0)
				draw_circle(at, 8.0, P.PAPER_DARK)
				if full > 0.0:
					draw_circle(at, 8.0 * sqrt(full), color)
				draw_arc(at, 8.0, 0.0, TAU, 24, P.INK, 1.6, true)
			y += 42.0
		Kit.hair(self, Vector2(left, y - 24.0), Vector2(right, y - 24.0))
		Kit.text(self, Vector2(left, y + 10.0), review, P.FS_CAPTION, P.INK, false, right - left - 150.0)
		for i in mini(stars, 5):
			Ink.draw_star(self, Vector2(right - 12.0 - i * 26.0, y + 2.0), 11.0, true)
		Ink.draw_bar(self, Rect2(left, y + 24.0, right - left, 14.0), clampf(perf / 100.0, 0.0, 1.0), P.LAMP if perf >= 100 else color)
		if ta != "":
			Kit.text(self, Vector2(left, y + 72.0), ta, P.FS_CAPTION, P.INK_MID, false, right - left)
		elif next != "":
			Kit.text(self, Vector2(left, y + 72.0), next, P.FS_CAPTION, P.INK_MID, false, right - left)

	## 八级台阶上那把椅子：空着是白的，谁坐上了是谁的颜色
	func _chair(s: Rect2, c: Color) -> void:
		var o := Vector2(s.get_center().x - 11.0, s.position.y - 2.0)
		for q in [Rect2(o + Vector2(0, -34), Vector2(5, 34)), Rect2(o + Vector2(0, -17), Vector2(22, 5)), Rect2(o + Vector2(18, -13), Vector2(4, 13))]:
			draw_rect(q.grow(1.6), P.INK)
		for q in [Rect2(o + Vector2(0, -34), Vector2(5, 34)), Rect2(o + Vector2(0, -17), Vector2(22, 5)), Rect2(o + Vector2(18, -13), Vector2(4, 13))]:
			draw_rect(q, c)

	## 站在第几级上的一个小人，头顶写着是谁
	func _stand(i: int, who: String, c: Color, aside: bool) -> void:
		var s := stair(i)
		var at := Vector2(s.get_center().x + (14.0 if aside else 0.0), s.position.y)
		draw_circle(at + Vector2(0, -27), 8.0, c)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-9, 0), at + Vector2(-7, -18), at + Vector2(7, -18), at + Vector2(9, 0)]), c)
		var w := Ink.width(P.display(), who, P.FS_CAPTION)
		if aside:
			Kit.text(self, at + Vector2(14.0, -20.0), who, P.FS_CAPTION, c, false, -1.0, P.display())
		else:
			Kit.text(self, at + Vector2(-w / 2.0, -40.0), who, P.FS_CAPTION, c, false, -1.0, P.display())


class Offer extends BaseButton:
	const H := 224.0
	var color := P.QING
	var mark := ""
	var title := ""
	var line := ""     ## 从刷碗的干到总厨
	var brief := ""    ## 上面那句写不下时换这句：能干到总厨
	var note := ""     ## 起步 3 级 / 本钱 30
	var lock := ""

	func _init(c: Color, d: Dictionary) -> void:
		color = c
		for k in d:
			set(k, d[k])
		disabled = lock != ""
		custom_minimum_size = Vector2(0, H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if lock == "" else Control.CURSOR_ARROW
		focus_mode = Control.FOCUS_NONE
		accessibility_name = title + "，" + (lock if lock != "" else note)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var hot := is_hovered() and not disabled
		var r := Rect2(Vector2(3, 9.0 - (6.0 if hot and not button_pressed else 0.0)), size - Vector2(12, 20))
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI if not disabled else P.PAPER_DARK, P.INK if not disabled else P.INK_SOFT, color if hot else P.SHADE, Vector2(6, 7), 3.0)
		var x := r.position.x + 18.0
		var y := r.position.y
		var w := r.size.x - 36.0
		Seals.draw_seal(self, Vector2(x + 24.0, y + 44.0), 24.0, mark, color if not disabled else P.INK_SOFT)
		var fs := P.FS_BODY + 2
		while fs > P.FS_CAPTION and Ink.width(P.serif(), title, fs) > w - 62.0:
			fs -= 1
		Kit.text(self, Vector2(x + 62.0, y + 56.0), title, fs, P.INK if not disabled else P.INK_MID, false, w - 62.0, P.serif())
		var says := line if brief == "" or Ink.width(P.serif(), line, P.FS_CAPTION) <= w else brief
		Kit.text(self, Vector2(x, y + 104.0), says, P.FS_CAPTION, P.INK_MID, false, w)
		Kit.hair(self, Vector2(x, y + 122.0), Vector2(r.end.x - 18.0, y + 122.0))
		if disabled:
			Icons.draw(self, "lock", Vector2(x + 12.0, y + 148.0), 13.0, Color(0, 0, 0, 0), P.INK_MID)
			# 两样都收的（读书四级，或者念书六级）一行写不下，从逗号断开
			var cut := lock.find("，")
			var two := cut > 0 and Ink.width(P.display(), lock, P.FS_CAPTION) > w - 36.0
			Kit.text(self, Vector2(x + 36.0, y + 157.0), lock.left(cut) if two else lock, P.FS_CAPTION, P.INK_MID, false, w - 36.0, P.display())
			if two:
				Kit.text(self, Vector2(x + 36.0, y + 188.0), lock.substr(cut + 1), P.FS_CAPTION, P.INK_MID, false, w - 36.0, P.display())
		else:
			Kit.text(self, Vector2(x, y + 157.0), note, P.FS_CAPTION, color.darkened(0.12), false, w, P.display())


## 干活碰上的一位老熟人：来过几回（五回），上回来是怎么回事
class Known extends Control:
	const H := 92.0
	var color := P.QING
	var mark := ""
	var who := ""
	var n := 1
	var say := ""

	func _init(c: Color, d: Dictionary) -> void:
		color = c
		for k in d:
			set(k, d[k])
		custom_minimum_size = Vector2(0, H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		accessibility_name = "%s，来过 %d 回。%s" % [who, n, say]

	func _draw() -> void:
		var r := Rect2(Vector2(3, 3), size - Vector2(12, 12))
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, P.LAMP if n >= 5 else P.SHADE, Vector2(4, 5), 3.0)
		var x := r.position.x + 18.0
		var y := r.position.y
		Seals.draw_seal(self, Vector2(x + 20.0, r.get_center().y), 20.0, mark, color)
		x += 56.0
		var tw := Kit.text(self, Vector2(x, y + 33.0), who, P.FS_CAPTION, P.INK, false, -1.0, P.display())
		for i in 5:
			var at := Vector2(x + tw + 26.0 + i * 24.0, y + 25.0)
			draw_circle(at, 7.0, (P.LAMP if n >= 5 else color) if i < n else P.PAPER_DARK)
			draw_arc(at, 7.0, 0, TAU, 18, P.INK if i < n else P.INK_SOFT, 1.5, true)
		Kit.text(self, Vector2(x, y + 66.0), say, P.FS_CAPTION, P.INK_MID, false, r.end.x - x - 16.0)


## 履历上的一行当：升到哪一级、两件大活做成了哪件。没干过的是淡的
class Past extends BaseButton:
	const H := 184.0
	var color := P.QING
	var mark := ""
	var title := ""
	var rank := ""           ## 升到了哪一级；没干过是空的
	var lv := 0
	var greats: Array = []   ## 两件大活的名字，没做成的是 ""
	var here := false        ## 正干着这一行

	func _init(c: Color, d: Dictionary) -> void:
		color = c
		for k in d:
			set(k, d[k])
		custom_minimum_size = Vector2(0, H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
		accessibility_name = "%s，%s，大活：%s" % [title, rank if rank != "" else "没干过", "、".join(PackedStringArray(greats.map(func(x): return x if x != "" else "还没做")))]
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var done := lv > 0
		var full := not greats.has("")
		var r := Rect2(Vector2(3, 5), size - Vector2(12, 14))
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI if done else P.PAPER_DARK.lerp(P.PAPER_HI, 0.5), P.INK if done else P.INK_SOFT, P.LAMP if full else (color if here or (is_hovered() and not disabled) else P.SHADE), Vector2(5, 6), 3.0)
		var x := r.position.x + 18.0
		var y := r.position.y
		var w := r.size.x - 36.0
		Seals.draw_seal(self, Vector2(x + 20.0, y + 38.0), 20.0, mark, color if done else P.INK_SOFT)
		var tw := Kit.text(self, Vector2(x + 52.0, y + 49.0), title, P.FS_BODY, P.INK if done else P.INK_MID, false, -1.0, P.serif())
		var tail := rank if done else "没干过"
		if Ink.width(P.face(P.FS_CAPTION), tail, P.FS_CAPTION) > w - 64.0 - tw:
			tail = "%d 级" % lv
		Kit.text(self, Vector2(x + 64.0 + tw, y + 47.0), tail, P.FS_CAPTION, P.INK_MID, false, w - 64.0 - tw)
		var step := w / 10.0
		for i in 10:
			var b := Rect2(x + i * step, y + 68.0, step - 4.0, 12.0)
			draw_rect(b, (P.LAMP if lv >= 10 else color) if i < lv else P.PAPER_DARK)
			draw_rect(b, P.INK if done else P.INK_SOFT, false, 1.5)
		for i in greats.size():
			var at := y + 118.0 + i * 38.0
			var name := str(greats[i])
			draw_circle(Vector2(x + 9.0, at - 9.0), 8.0, P.LAMP if name != "" else P.PAPER_DARK)
			draw_arc(Vector2(x + 9.0, at - 9.0), 8.0, 0, TAU, 20, P.INK if name != "" else P.INK_SOFT, 2.0, true)
			Kit.text(self, Vector2(x + 28.0, at), name if name != "" else "还没做", P.FS_CAPTION, P.INK if name != "" else P.INK_SOFT, false, w - 28.0)


class Task extends BaseButton:
	const H := 76.0
	var color := P.QING
	var head := ""   ## 处长交代
	var title := ""  ## 写材料
	var n := 0
	var need := 3
	var doing := false
	var cost := 0.0  ## 不是 0 的：攒钱要添的东西，画成攒了几成
	var have := 0.0
	var lock := ""   ## 这会儿办不成的原因

	func _init(c: Color, d: Dictionary) -> void:
		color = c
		for k in d:
			set(k, d[k])
		custom_minimum_size = Vector2(0, H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		focus_mode = Control.FOCUS_NONE
		disabled = lock != "" if cost > 0.0 else (doing or n >= need)
		mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
		accessibility_name = "%s，%s，%s" % [head, title, Money.text(cost)] if cost > 0.0 else "%s，%s，%d / %d 轮" % [head, title, n, need]
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var r := Rect2(Vector2(3, 3), size - Vector2(12, 12))
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, P.LAMP if not disabled else P.SHADE, Vector2(4, 5), 3.0)
		var y := r.get_center().y
		var x := r.position.x + 20.0
		x += Kit.text(self, Vector2(x, y + 9.0), head, P.FS_CAPTION, P.INK_MID, false, -1.0, P.display()) + 16.0
		x += Kit.text(self, Vector2(x, y + 12.0), title, P.FS_BODY, P.INK, false, -1.0, P.serif()) + 20.0
		if cost > 0.0:
			var say := lock if lock != "" else "花 %s 添上" % Money.text(cost)
			var sw := Ink.width(P.display(), say, P.FS_CAPTION)
			Kit.text(self, Vector2(r.end.x - 20.0, y + 9.0), say, P.FS_CAPTION, P.INK_MID if disabled else color.darkened(0.12), true, -1.0, P.display())
			var tag := "%s / %s" % [Money.text(minf(have, cost)), Money.text(cost)]
			x += Kit.text(self, Vector2(x, y + 9.0), tag, P.FS_CAPTION, P.INK_MID, false, -1.0, P.num()) + 16.0
			Ink.draw_bar(self, Rect2(x, y - 7.0, r.end.x - 40.0 - sw - x, 14.0), clampf(have / cost, 0.0, 1.0), P.LAMP if have >= cost else color)
			return
		for i in need:
			var b := Rect2(x + i * 44.0, y - 9.0, 36.0, 18.0)
			draw_rect(b, color if i < n else P.PAPER_DARK)
			draw_rect(b, P.INK, false, 2.0)
		var tail := "交了" if n >= need else ("正干着" if doing else "点一下就去")
		Kit.text(self, Vector2(r.end.x - 20.0, y + 9.0), tail, P.FS_CAPTION, color.darkened(0.12), true, -1.0, P.display())


## 手上的大活：五步，做完一步砌上一块，底下是刚做成的那步
class Great extends Control:
	const H := 128.0
	var color := P.QING
	var title := ""  ## 一座走人的桥
	var k := 0       ## 做完几步
	var n := 0       ## 这一步干了几轮
	var need := 14
	var line := ""

	func _init(c: Color, d: Dictionary) -> void:
		color = c
		for x in d:
			set(x, d[x])
		custom_minimum_size = Vector2(0, H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		accessibility_name = "手上的大活，%s，五步做完 %d 步。%s" % [title, k, line]

	func _draw() -> void:
		var r := Rect2(Vector2(3, 3), size - Vector2(12, 12))
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, color, Vector2(4, 5), 3.0)
		var y := r.position.y + 42.0
		var x := r.position.x + 20.0
		x += Kit.text(self, Vector2(x, y), "手上的大活", P.FS_CAPTION, P.INK_MID, false, -1.0, P.display()) + 16.0
		x += Kit.text(self, Vector2(x, y + 3.0), title, P.FS_BODY, P.INK, false, -1.0, P.serif()) + 28.0
		var tail := "再干 %d 轮走一步" % maxi(1, need - n)
		var right := r.end.x - 20.0 - Ink.width(P.display(), tail, P.FS_CAPTION) - 20.0
		Kit.text(self, Vector2(r.end.x - 20.0, y), tail, P.FS_CAPTION, color.darkened(0.12), true, -1.0, P.display())
		var w := (right - x) / 5.0
		for i in 5:
			var b := Rect2(x + i * w, y - 22.0, w - 8.0, 26.0)
			draw_rect(b, P.PAPER_DARK)
			var full := 1.0 if i < k else (clampf(float(n) / need, 0.0, 1.0) if i == k else 0.0)
			draw_rect(Rect2(b.position, Vector2(b.size.x * full, b.size.y)), color if i < k else color.lerp(P.PAPER_HI, 0.45))
			draw_rect(b, P.INK, false, 2.0)
		Kit.text(self, Vector2(r.position.x + 20.0, r.end.y - 20.0), line if line != "" else "刚接下来，地方腾好了。", P.FS_LABEL, P.INK_MID, false, r.size.x - 40.0)


## 前头的人（八级起）：一条路上站着五位，你的小旗走到哪儿了；都赶上以后，后头有几个人跟着
class Ahead extends Control:
	const H := 216.0
	var color := P.QING
	var names: Array = []  ## 五位叫什么
	var k := 0             ## 赶上几位
	var pct := 0           ## 到下一位走了几成
	var met := false       ## 下一位听说了没有
	var behind := 0
	var tail := ""
	var line := ""

	func _init(c: Color, d: Dictionary) -> void:
		color = c
		for x in d:
			set(x, d[x])
		custom_minimum_size = Vector2(0, H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		accessibility_name = "%s，%s。%s" % [head(), tail, line]

	func head() -> String:
		return "前头没人了" if k >= names.size() else "前头还有 %d 位" % (names.size() - k)

	func _body(at: Vector2, h: float, fill: Color, edge: Color) -> void:
		var w := h * 0.36
		var pts := PackedVector2Array([at + Vector2(-w, 0)])
		for i in 9:
			var a := PI + PI * i / 8.0
			pts.append(at + Vector2(cos(a) * w, -h * 0.3 + sin(a) * h * 0.3))
		pts.append(at + Vector2(w, 0))
		draw_colored_polygon(pts, fill)
		pts.append(pts[0])
		draw_polyline(pts, edge, 2.0, true)
		draw_circle(at + Vector2(0, -h * 0.8), h * 0.2, fill)
		draw_arc(at + Vector2(0, -h * 0.8), h * 0.2, 0, TAU, 20, edge, 2.0, true)

	func _draw() -> void:
		var r := Rect2(Vector2(3, 3), size - Vector2(12, 12))
		var all := k >= names.size()
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, P.LAMP if all else color, Vector2(4, 5), 3.0)
		var left := r.position.x + 20.0
		var y := r.position.y + 42.0
		Kit.text(self, Vector2(left, y), head(), P.FS_BODY, P.INK, false, -1.0, P.display())
		Kit.text(self, Vector2(r.end.x - 20.0, y), tail, P.FS_CAPTION, color.darkened(0.12), true, -1.0, P.display())
		var road := y + 72.0
		var step := (r.size.x - 40.0) / (names.size() + (2.2 if all else 0.5))  # 都赶上了，路往前让出一截，后头的人跟在旗子后边
		var spot := func(i: float) -> float: return left + step * (i + 0.5)
		var me: float = r.end.x - 60.0 if all else lerpf(left + 6.0 if k == 0 else spot.call(k - 0.86), spot.call(k - 0.14), pct / 100.0)
		draw_line(Vector2(left, road), Vector2(r.end.x - 20.0, road), P.PAPER_DARK, 6.0)
		draw_line(Vector2(left, road), Vector2(me, road), P.LAMP if all else color, 6.0)
		for i in names.size():
			var at := Vector2(spot.call(i), road)
			var seen: bool = i < k or (i == k and met)
			_body(at, 52.0, P.LAMP if i < k else (color.lerp(P.PAPER_HI, 0.45) if seen else P.PAPER_DARK), P.INK if seen else P.INK_SOFT)
			var word := str(names[i]) if seen else "还没听说"
			Kit.text(self, Vector2(at.x - Ink.width(P.face(P.FS_CAPTION), word, P.FS_CAPTION) / 2.0, road + 32.0), word, P.FS_CAPTION, P.INK if seen else P.INK_SOFT)
		# 后头跟上来的：一个小人一个，站满十二个就不添了，数写在右上角
		for i in mini(behind, 12):
			_body(Vector2(me - 26.0 - i * 25.0, road), 26.0, color, P.INK)
		var top := Vector2(me, road - 60.0)
		draw_line(Vector2(me, road), top, P.INK, 3.0)
		draw_colored_polygon(PackedVector2Array([top, top + Vector2(30, 10), top + Vector2(0, 22)]), P.MEI)
		Kit.text(self, Vector2(left, r.end.y - 18.0), line, P.FS_LABEL, P.INK_MID, false, r.size.x - 40.0)


## 手底下的一个人（选了带人的）：越有本事站得越高，出挑了头上有星，去了别处的只剩一个影子
class Hand extends BaseButton:
	const H := 150.0
	var color := P.QING
	var title := ""     ## 小苗
	var at := 0         ## 0 刚来 / 1 长了本事 / 2 出挑了 / 3 去了别处
	var pct := 0
	var pick := false   ## 正多教着 TA

	func _init(c: Color, d: Dictionary) -> void:
		color = c
		for x in d:
			set(x, d[x])
		custom_minimum_size = Vector2(0, H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		focus_mode = Control.FOCUS_NONE
		disabled = at >= 2
		mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
		accessibility_name = "%s，%s" % [title, says()]
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func state() -> String:
		return ["刚来", "长了本事", "出挑了", "去了别处"][clampi(at, 0, 3)]

	func says() -> String:
		return state() if at >= 2 else ("正多教着" if pick else "点一下，多教教")

	func _draw() -> void:
		var hot := is_hovered() and not disabled
		var gone := at == 3
		var r := Rect2(Vector2(3, 3), size - Vector2(12, 12))
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI if not gone else P.PAPER_DARK.lerp(P.PAPER_HI, 0.5), P.INK if not gone else P.INK_SOFT, P.LAMP if at == 2 else (color if pick or hot else P.SHADE), Vector2(4, 5), 3.0)
		# 站着的人：脚底下的台子一级比一级高
		var x := r.position.x + 48.0
		var foot := r.end.y - 18.0
		var step := 8.0 + mini(at, 2) * 12.0
		var box := Rect2(x - 26.0, foot - step, 52.0, step)
		draw_rect(box, P.PAPER_DARK if gone else color.lerp(P.PAPER_HI, 0.45))
		draw_rect(box, P.INK_SOFT if gone else P.INK, false, 2.0)
		if not gone:
			var o := Vector2(x, box.position.y)
			var c := color if at < 2 else color.darkened(0.12)
			draw_circle(o + Vector2(0, -44), 11.0, c)
			draw_colored_polygon(PackedVector2Array([o + Vector2(-13, 0), o + Vector2(-10, -31), o + Vector2(10, -31), o + Vector2(13, 0)]), c)
			if at == 2:
				Ink.draw_star(self, o + Vector2(22.0, -52.0), 10.0, true)
		var left := x + 44.0
		var right := r.end.x - 18.0
		var w := Kit.text(self, Vector2(left, r.position.y + 44.0), title, P.FS_BODY, P.INK if not gone else P.INK_MID, false, -1.0, P.serif())
		if at < 2 and left + w + 14.0 + Ink.width(P.face(P.FS_CAPTION), state(), P.FS_CAPTION) < right:
			Kit.text(self, Vector2(left + w + 14.0, r.position.y + 42.0), state(), P.FS_CAPTION, P.INK_MID)
		if not gone:
			Ink.draw_bar(self, Rect2(left, r.position.y + 62.0, right - left, 14.0), clampf(pct / 100.0, 0.0, 1.0), P.LAMP if at == 2 else color)
		Kit.text(self, Vector2(left, r.end.y - 20.0), says(), P.FS_CAPTION, color.darkened(0.12) if at < 2 else P.INK_MID, false, right - left, P.display())


## 别人做不了的难题（选了磨手艺的）：左边四个印是做成了几件，手上有活的时候整张点得动，点一下拉上对头
class Hard extends BaseButton:
	const H := 172.0
	var color := P.QING
	var title := ""     ## 没有钥匙的锁
	var line := ""      ## 刚说的那句
	var done := 0       ## 做成了几件
	var odds := -1      ## 几成把握；手上没有的时候是 -1
	var pct := 0
	var tail := ""      ## 再干 9 轮，下一件就来
	var foe := ""
	var both := false   ## 拉上对头了

	func _init(c: Color, d: Dictionary) -> void:
		color = c
		for x in d:
			set(x, d[x])
		custom_minimum_size = Vector2(0, H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		focus_mode = Control.FOCUS_NONE
		disabled = odds < 0
		mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
		accessibility_name = "难题，%s，做成了 %d 件。%s" % [title, done, says()]
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func says() -> String:
		if odds < 0:
			return tail
		return "跟%s一起，功劳对半" % foe if both else "拉上%s一起" % foe

	func _draw() -> void:
		var hot := is_hovered() and not disabled
		var r := Rect2(Vector2(3, 3), size - Vector2(12, 12))
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, P.MEI if both else (color if hot or not disabled else P.SHADE), Vector2(4, 5), 3.0)
		var x := r.position.x + 20.0
		var y := r.position.y + 42.0
		var right := r.end.x - 20.0
		for i in 4:  # 四件：做成的盖了章，手上的是半个，没来的空着
			var at := Vector2(right - 16.0 - (3 - i) * 42.0, y - 8.0)
			draw_circle(at, 15.0, P.LAMP if i < done else P.PAPER_DARK)
			if i == done and odds >= 0:
				draw_arc(at, 9.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(pct / 100.0, 0.02, 1.0), 28, color, 7.0, true)
			draw_arc(at, 15.0, 0.0, TAU, 28, P.INK if i <= done else P.INK_SOFT, 2.0, true)
			if i < done:
				draw_polyline(PackedVector2Array([at + Vector2(-7, 0), at + Vector2(-2, 6), at + Vector2(8, -6)]), P.INK, 3.0, true)
		x += Kit.text(self, Vector2(x, y), "别人做不了的", P.FS_CAPTION, P.INK_MID, false, -1.0, P.display()) + 16.0
		Kit.text(self, Vector2(x, y + 3.0), title, P.FS_BODY, P.INK, false, right - 170.0 - x, P.serif())
		x = r.position.x + 20.0
		Kit.text(self, Vector2(x, y + 46.0), line, P.FS_LABEL, P.INK_MID, false, right - x)
		y = r.end.y - 20.0
		if odds < 0:
			Kit.text(self, Vector2(x, y), tail, P.FS_CAPTION, color.darkened(0.12), false, right - x, P.display())
			return
		x += Kit.text(self, Vector2(x, y), "%s成把握" % ["没", "一", "两", "三", "四", "五", "六", "七", "八", "九", "十"][clampi(odds, 0, 10)], P.FS_CAPTION, P.INK, false, -1.0, P.display()) + 16.0
		for i in 10:
			var b := Rect2(x + i * 24.0, y - 17.0, 18.0, 16.0)
			draw_rect(b, (P.MEI if both else color) if i < odds else P.PAPER_DARK)
			draw_rect(b, P.INK, false, 1.6)
		Kit.text(self, Vector2(right, y), says(), P.FS_CAPTION, P.MEI if both else color.darkened(0.12), true, -1.0, P.display())


class Front extends Control:
	const H := 292.0
	const GROUND := 236.0
	var color := P.QING
	var mark := ""             ## 印上那个字
	var sign := ""             ## 招牌
	var goods: Array = []      ## 五样招牌货叫什么
	var have := 0              ## 出来了几样
	var grow := 0              ## 做大了几步：1 旁边接出去一间、2 起了二楼、3 街那头有分店
	var regulars: Array = []   ## [叫什么, 来过几回（0~3）]
	var today := 0
	var best := 0
	var guests := 0

	func _init(c: Color, d: Dictionary) -> void:
		color = c
		for k in d:
			set(k, d[k])
		custom_minimum_size = Vector2(0, H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		accessibility_name = "%s，今天来了 %d 位，来过 %d 位" % [sign, today, guests]

	func _draw() -> void:
		var r := Rect2(Vector2(3, 4), size - Vector2(12, 14))
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, color, Vector2(6, 7), 3.4)
		var right := r.end.x - 22.0
		var split := size.x * 0.66
		draw_rect(Rect2(r.position.x + 4.0, GROUND, split - r.position.x - 26.0, 7.0), P.PAPER_DARK)
		draw_line(Vector2(r.position.x + 4.0, GROUND), Vector2(split - 22.0, GROUND), P.INK, 2.4)
		var wide := 430.0 if grow >= 1 else 300.0
		var house := Rect2(34.0, 96.0, wide, GROUND - 96.0)
		if grow >= 2:
			_upstairs(Rect2(house.position.x + 18.0, 38.0, wide - 36.0, 60.0))
		_house(house, grow >= 1)
		if grow >= 3:
			_branch(Vector2(split - 150.0, GROUND))
		_regulars(house.end.x + 46.0)
		# 右边：今天来了几位
		Kit.hair(self, Vector2(split - 4.0, 24.0), Vector2(split - 4.0, size.y - 34.0))
		var x := split + 20.0
		Kit.text(self, Vector2(x, 50.0), "今天来了", P.FS_CAPTION, P.INK_MID)
		var n := Kit.text(self, Vector2(x, 112.0), str(today), P.FS_TITLE + 14, color.darkened(0.1), false, -1.0, P.num())
		Kit.text(self, Vector2(x + n + 10.0, 110.0), "位", P.FS_LABEL, P.INK, false, -1.0, P.serif())
		Kit.text(self, Vector2(x, 148.0), "最多的一天 %d 位" % best if best > 0 else "头一天开张", P.FS_CAPTION, P.INK, false, right - x)
		Kit.text(self, Vector2(x, 180.0), "开张以来 %d 位" % guests, P.FS_CAPTION, P.INK_MID, false, right - x)
		Kit.hair(self, Vector2(x, 198.0), Vector2(right, 198.0))
		Kit.text(self, Vector2(x, 230.0), "新添的" if have > 0 else "头一样招牌货", P.FS_CAPTION, P.INK_MID)
		Kit.text(self, Vector2(x, 262.0), str(goods[have - 1]) if have > 0 else "还在琢磨", P.FS_LABEL, P.INK, false, right - x, P.serif())

	## 一层：墙、雨棚、招牌、橱窗、门。接出去的那间在右手边，多一扇窗
	func _house(h: Rect2, two: bool) -> void:
		draw_rect(h, P.PAPER)
		draw_rect(h, P.INK, false, 3.0)
		# 招牌
		var board := Rect2(h.position + Vector2(-8.0, -6.0), Vector2(h.size.x + 16.0, 44.0))
		draw_rect(board, color)
		draw_rect(board, P.INK, false, 3.0)
		var w := Ink.width(P.serif(), sign, P.FS_BODY)
		Kit.text(self, Vector2(board.get_center().x - w / 2.0, board.end.y - 11.0), sign, P.FS_BODY, P.PAPER_HI, false, -1.0, P.serif())
		# 雨棚：一条颜色一条白，下沿是圆的
		var y := board.end.y
		var bays := int(h.size.x / 30.0)
		var bw := h.size.x / bays
		for i in bays:
			var c := color.lightened(0.25) if i % 2 == 0 else P.PAPER_HI
			var at := Vector2(h.position.x + bw * i, y)
			draw_rect(Rect2(at, Vector2(bw, 14.0)), c)
			draw_circle(at + Vector2(bw / 2.0, 14.0), bw / 2.0, c)
			draw_arc(at + Vector2(bw / 2.0, 14.0), bw / 2.0, 0.0, PI, 10, P.INK, 1.6, true)
		draw_line(Vector2(h.position.x, y), Vector2(h.end.x, y), P.INK, 2.0)
		# 门
		var door := Rect2(h.position.x + 206.0, GROUND - 62.0, 50.0, 62.0)
		draw_rect(door, P.LAMP.lightened(0.35))
		draw_rect(door, P.INK, false, 2.4)
		draw_line(Vector2(door.get_center().x, door.position.y), Vector2(door.get_center().x, door.end.y), P.INK, 1.6)
		# 橱窗：五样招牌货一样占一格，没出来的空着
		var win := Rect2(h.position.x + 16.0, GROUND - 60.0, 176.0, 42.0)
		draw_rect(win, P.LAMP.lightened(0.55))
		draw_rect(win, P.INK, false, 2.4)
		for i in 5:
			var at := Vector2(win.position.x + 20.0 + i * 34.0, win.get_center().y)
			if i < have:
				_good(at, i)
			else:
				draw_arc(at, 9.0, 0.0, TAU, 20, P.INK_SOFT, 1.6, true)
		if two:
			var more := Rect2(h.position.x + 282.0, GROUND - 60.0, 130.0, 42.0)
			draw_rect(more, P.LAMP.lightened(0.55))
			draw_rect(more, P.INK, false, 2.4)
			draw_line(Vector2(h.position.x + 268.0, y + 26.0), Vector2(h.position.x + 268.0, GROUND), P.INK, 1.8)
			for i in 3:
				var o := Vector2(more.position.x + 24.0 + i * 41.0, more.end.y - 4.0)
				draw_rect(Rect2(o + Vector2(-13, -18), Vector2(26, 5)), color)
				draw_line(o + Vector2(0, -14), o, P.INK, 2.4)

	## 橱窗里一样东西：五样五个样子
	func _good(at: Vector2, i: int) -> void:
		var c: Color = [P.MEI, color, P.LAMP, P.OVERLAP, color.lightened(0.2)][i]
		match i:
			0: draw_circle(at, 11.0, c)
			1: draw_rect(Rect2(at - Vector2(10, 11), Vector2(20, 22)), c)
			2: draw_colored_polygon(PackedVector2Array([at + Vector2(0, -13), at + Vector2(12, 10), at + Vector2(-12, 10)]), c)
			3: draw_rect(Rect2(at - Vector2(13, 6), Vector2(26, 13)), c)
			4: Ink.draw_star(self, at, 13.0, true)

	func _upstairs(h: Rect2) -> void:
		draw_rect(h, P.PAPER)
		draw_rect(h, P.INK, false, 3.0)
		var n := int(h.size.x / 62.0)
		for i in n:
			var w := Rect2(h.position.x + h.size.x / n * (i + 0.5) - 16.0, h.position.y + 14.0, 32.0, 30.0)
			draw_rect(w, P.LAMP.lightened(0.35))
			draw_rect(w, P.INK, false, 2.0)
			draw_line(Vector2(w.get_center().x, w.position.y), Vector2(w.get_center().x, w.end.y), P.INK, 1.4)

	## 街那头的分店：小一号，招牌上还是那个印
	func _branch(foot: Vector2) -> void:
		var h := Rect2(foot + Vector2(0.0, -84.0), Vector2(108.0, 84.0))
		draw_rect(h, P.PAPER)
		draw_rect(h, P.INK, false, 2.4)
		var board := Rect2(h.position + Vector2(-5.0, -4.0), Vector2(118.0, 30.0))
		draw_rect(board, color)
		draw_rect(board, P.INK, false, 2.4)
		Kit.text(self, Vector2(board.get_center().x - Ink.width(P.serif(), "分店", P.FS_CAPTION) / 2.0, board.end.y - 7.0), "分店", P.FS_CAPTION, P.PAPER_HI, false, -1.0, P.serif())
		draw_rect(Rect2(h.position + Vector2(10, 38), Vector2(44, 26)), P.LAMP.lightened(0.55))
		draw_rect(Rect2(h.position + Vector2(10, 38), Vector2(44, 26)), P.INK, false, 2.0)
		draw_rect(Rect2(h.position + Vector2(66, 40), Vector2(28, 44)), P.LAMP.lightened(0.35))
		draw_rect(Rect2(h.position + Vector2(66, 40), Vector2(28, 44)), P.INK, false, 2.0)

	## 门口站着的熟客：来过一回亮一点。还没来过的不画
	func _regulars(x: float) -> void:
		for g in regulars:
			if int(g[1]) <= 0:
				continue
			var at := Vector2(x + 34.0, GROUND)
			draw_circle(at + Vector2(0, -52), 13.0, P.OVERLAP)
			draw_colored_polygon(PackedVector2Array([at + Vector2(-15, 0), at + Vector2(-12, -36), at + Vector2(12, -36), at + Vector2(15, 0)]), P.OVERLAP)
			var w := Ink.width(P.display(), str(g[0]), P.FS_CAPTION)
			Kit.text(self, at + Vector2(-w / 2.0, -82.0), str(g[0]), P.FS_CAPTION, P.OVERLAP, false, -1.0, P.display())
			for i in 3:
				var o := at + Vector2(-14.0 + i * 14.0, 20.0)
				draw_circle(o, 5.0, P.OVERLAP if i < int(g[1]) else P.PAPER_DARK)
				draw_arc(o, 5.0, 0.0, TAU, 14, P.INK, 1.4, true)
			x += maxf(w, 68.0) + 22.0
