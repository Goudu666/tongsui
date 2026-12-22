extends RefCounted
## 「本事」那张卡里的两样小部件（info_cards.gd 摆）：
##   Stamp   一枚章：学到手的盖实了（自己的颜色），再大些才学得了的只有一圈虚线和「几岁起」
##   Ticket  一张听课票：眼下学得了的，圈里一个字、外圈是上到第几回；右边写在哪儿、几回多少钱、学成了哪道关低几分
## 只画，数都是 info_cards.skills_page() 理好的。

const P := preload("res://scripts/ui/palette.gd")
const Paper := preload("res://scripts/ui/paper.gd")

## 章上刻的那个字，两样部件都画它
class Seal extends Control:
	const MARK := {"swim": "泳", "taiji": "拳", "cook": "菜", "english": "外", "computer": "电", "diploma": "夜", "ledger": "账",
		"grade": "艺", "license": "驾", "brush": "字", "music": "琴", "abacus": "算", "run": "跑"}

	## 画在当前原点正中。没写的刻名字头一个字
	func glyph(id: String, named: String, fs: int, color: Color) -> void:
		var text := str(MARK.get(id, named.left(1)))
		var f := P.serif()
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, Vector2(-w / 2.0, fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


class Stamp extends Seal:
	const R := 48.0
	var id := ""
	var title := ""
	var note := ""
	var color := P.QING
	var got := false

	func _init(skill: Dictionary, c: Color, done: bool) -> void:
		id = str(skill.id)
		title = str(skill.name)
		note = "" if done else "%d 岁起" % int(skill.age)
		color = c
		got = done
		custom_minimum_size = Vector2(126, 172 if not done else 146)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		tooltip_text = title

	func _draw() -> void:
		var at := Vector2(size.x / 2.0, R + 4.0)
		# 手盖的章，一枚一个歪法
		draw_set_transform(at, deg_to_rad(float(id.hash() % 17) - 8.0) if got else 0.0)
		if got:
			draw_circle(Vector2.ZERO, R, color, true, -1.0, true)
			draw_arc(Vector2.ZERO, R - 8.0, 0.0, TAU, 56, P.PAPER_HI, 2.4, true)
			glyph(id, title, 52, P.PAPER_HI)
		else:
			for i in 20:
				var a := TAU * i / 20.0
				draw_arc(Vector2.ZERO, R - 3.0, a, a + TAU / 34.0, 5, Color(P.INK, 0.42), 2.4, true)
			glyph(id, title, 44, Color(P.INK, 0.4))
		draw_set_transform(Vector2.ZERO)
		draw_string(P.display(), Vector2(0, R * 2.0 + 40.0), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, P.FS_LABEL, P.INK if got else P.INK_MID)
		if note != "":
			draw_string(P.font(), Vector2(0, R * 2.0 + 70.0), note, HORIZONTAL_ALIGNMENT_CENTER, size.x, P.FS_CAPTION, P.INK_SOFT)


class Ticket extends Seal:
	const R := 46.0
	const TEXT_X := 134.0
	var lesson: Dictionary = {}
	var how := ""
	var color := P.QING

	func _init(l: Dictionary, how_text: String, c: Color) -> void:
		lesson = l
		how = how_text
		color = c
		custom_minimum_size = Vector2(0, 178 if str(l.use) != "" else 144)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _line(y: float, text: String, fs: int, c: Color, f: Font = P.font()) -> void:
		# 地方名、价钱长了就缩一点，缩到 20 还放不下才截
		var room := size.x - TEXT_X - 18.0
		while fs > 20 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
			fs -= 1
		draw_string(f, Vector2(TEXT_X, y), text, HORIZONTAL_ALIGNMENT_LEFT, room, fs, c)

	func _draw() -> void:
		var ci := get_canvas_item()
		var going := float(lesson.n) > 0.0
		Paper.sheet(ci, Rect2(2, 2, size.x - 10.0, size.y - 10.0), P.PAPER_HI, P.INK, color if going else Color(P.INK, 0.16), Vector2(5, 6), 2.8)
		draw_set_transform(Vector2(24.0 + R, 24.0 + R))
		draw_arc(Vector2.ZERO, R, 0.0, TAU, 56, Color(P.INK, 0.22), 7.0, true)
		if going:
			draw_arc(Vector2.ZERO, R, -PI / 2.0, -PI / 2.0 + TAU * clampf(float(lesson.n) / maxf(1.0, float(lesson.times)), 0.0, 1.0), 48, color, 9.0, true)
		glyph(str(lesson.id), str(lesson.name), 48, color if going else P.INK)
		draw_set_transform(Vector2.ZERO)
		_line(50.0, str(lesson.name), P.FS_BODY, P.INK, P.display())
		_line(86.0, "%s · %s" % [str(lesson.where), str(lesson.label)], P.FS_CAPTION, P.INK_MID)
		_line(119.0, how, P.FS_CAPTION, P.INK_SOFT)
		if str(lesson.use) != "":
			_line(152.0, "学成" + str(lesson.use), P.FS_CAPTION, color.darkened(0.2))
