extends RefCounted
## 「工作」那页的几张纸（docs/WORK.md 第 7 节），只画，字和数都是 parts/work.gd 理好的：
##   Badge   工牌：哪一行、什么职位、十级的楼梯（我和对头各站在哪一级）、三个人各有多近、离考评还多远
##   Offer   换一行、开店的一张票
##   Task    今天交代的那件活：点一下就去干

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Icons := preload("res://scripts/ui/icons.gd")
const Seals := preload("res://scripts/ui/habit_sheet.gd")
const Ink := preload("res://scripts/pursuit/free_ink.gd")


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
		if seat != "":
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


class Task extends BaseButton:
	const H := 76.0
	var color := P.QING
	var head := ""   ## 处长交代
	var title := ""  ## 写材料
	var n := 0
	var need := 3
	var doing := false

	func _init(c: Color, d: Dictionary) -> void:
		color = c
		for k in d:
			set(k, d[k])
		custom_minimum_size = Vector2(0, H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		focus_mode = Control.FOCUS_NONE
		disabled = doing or n >= need
		mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
		accessibility_name = "%s，%s，%d / %d 轮" % [head, title, n, need]
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var r := Rect2(Vector2(3, 3), size - Vector2(12, 12))
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, P.LAMP if not disabled else P.SHADE, Vector2(4, 5), 3.0)
		var y := r.get_center().y
		var x := r.position.x + 20.0
		x += Kit.text(self, Vector2(x, y + 9.0), head, P.FS_CAPTION, P.INK_MID, false, -1.0, P.display()) + 16.0
		x += Kit.text(self, Vector2(x, y + 12.0), title, P.FS_BODY, P.INK, false, -1.0, P.serif()) + 20.0
		for i in need:
			var b := Rect2(x + i * 44.0, y - 9.0, 36.0, 18.0)
			draw_rect(b, color if i < n else P.PAPER_DARK)
			draw_rect(b, P.INK, false, 2.0)
		var tail := "交了" if n >= need else ("正干着" if doing else "点一下就去")
		Kit.text(self, Vector2(r.end.x - 20.0, y + 9.0), tail, P.FS_CAPTION, color.darkened(0.12), true, -1.0, P.display())
