extends CanvasLayer
## 转场，盖在所有界面上面。
##   print_in()   一张纸往右抽走，纸边上带着青、梅两线，新画面跟着露出来（每次换页、进出河畔里）
##   stage_card() 长大了：一整版墨盖下来，写上年纪，再揭开（这一天也进了新的一章，卡上再多章名和章首那一句）
##   chapter_card() 进了新的一章（没赶上长大的那几章：6 岁、45 岁，还有头一天）
##   era_cards()    年代大事：一整版墨，上面年代名、大字标题、一段话、落到我头上的那一句；点一下揭开（ui/era.gd 排字）

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const PageBack := preload("res://scripts/ui/page_back.gd")
const SHADER := preload("res://shaders/print_in.gdshader")

var _sheet: ColorRect
var _mat: ShaderMaterial
var _tween: Tween
var _card: VBoxContainer
var _busy_card := false
## 盖卡的时候问一句要不要多写几行：返回 [[字, 字号, 颜色], …]（guide.gd 的 card_lines，进了新的一章就有）
var card_hook: Callable
## 长大的墨卡上要不要放一张阶段成绩单：返回一个 Control 或 null（juice.gd 的 stage_report）。有就放在字的右边，卡多停一会儿，点一下就揭开
var report_hook: Callable
var _hold_tween: Tween
var _report_up := false
signal report_shown  ## 成绩单露出来了（声音跟着响）
## 年代卡：还没弹的几张（每张是 Era.specs 排好的字），正盖着的那一张，从什么时候起点得掉
var _era_pages: Array = []
var _era_now: Array = []
var _era_up := false
var _era_tap_at := 0.0
const ERA_WIDTH := 860.0  ## 年代卡上的字最宽这么多（字在左，人和专色在右）
## 卡后头的版面：右边整片专色，两个人现在的样子站在前头（page_back.gd）。people_hook 由 main.gd 给，返回 [{ role, stage, … }]
var people_hook: Callable
var _back: PageBack
var _scene: Dictionary = {}  ## 这张卡用哪种版面 { look, word }，空的就只有墨


func is_busy() -> bool:
	return _busy_card


func _ready() -> void:
	layer = 50
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_sheet = ColorRect.new()
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.material = _mat
	_sheet.visible = false
	_sheet.gui_input.connect(_on_sheet_input)
	add_child(_sheet)
	_back = PageBack.new()
	_back.visible = false
	add_child(_back)
	_card = VBoxContainer.new()
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.alignment = BoxContainer.ALIGNMENT_CENTER
	_card.add_theme_constant_override("separation", 24)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 卡上的字、画、成绩单一律不接点击（点击都归 _sheet）。卡揭开以后这些节点还挂着、只是透明了：
	# 里头有一个默认吃点击的（空白的 Control、竖线 ColorRect），就会隐身盖在屏幕正中，吞掉底下弹窗选项的点击，
	# 一直吞到下一张卡来把它们换掉（真机试玩里一件默契事件因此三分钟点不动）
	_card.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_card.modulate.a = 0.0
	add_child(_card)


## 返回键 / Esc 盖在全屏卡上：当成点了一下（年代卡翻过去、成绩单快放），菜单在卡底下，开了也看不见
func dismiss() -> void:
	if _era_up:
		_close_era()
	elif _report_up and _tween != null and _tween.is_valid():
		_tween.set_speed_scale(6.0)


## 成绩单那张卡：点一下就揭开（剩下的动画快放）
func _on_sheet_input(event: InputEvent) -> void:
	var tap: bool = (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if tap and _era_up:
		_close_era()
		return
	if tap and _report_up and _tween != null and _tween.is_valid():
		_tween.set_speed_scale(6.0)


func _set_progress(v: float) -> void:
	_mat.set_shader_parameter("progress", v)


## cover：这一回是盖上来（真）还是撤走（假）。边都是从左往右走
func _start(color: Color, from: float, cover := false) -> void:
	if _tween:
		_tween.kill()
	# 软边的宽度跟着真实分辨率走，手机和电脑上看起来一样
	_mat.set_shader_parameter("cell", maxf(14.0, 30.0 * get_viewport().get_visible_rect().size.y / 1080.0 * _pixel_ratio()))
	_mat.set_shader_parameter("ink", color)
	_mat.set_shader_parameter("cover", cover)
	_set_progress(from)
	_sheet.visible = true
	_tween = create_tween()
	_tween.set_speed_scale(1.0)


func _pixel_ratio() -> float:
	var win := get_window()
	return float(win.size.x) / maxf(1.0, get_viewport().get_visible_rect().size.x)


## 新画面已经搭好了：先盖着一片墨，再斜着撤走
func print_in(duration := 0.42, color := P.PAPER) -> void:
	if _busy_card:
		return
	_start(color, 0.0)
	_tween.tween_method(_set_progress, 0.0, 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(func(): _sheet.visible = false)


## 长大了。swap 在整版盖住以后调用（换精灵、换年代都放这里）；note 是年纪底下多交代的一句（十八岁：钱从此按年算）
func stage_card(big: String, small: String, color: Color, swap := Callable(), note := "") -> void:
	_busy_card = true
	for c in _card.get_children():
		c.queue_free()
	var specs: Array = [[small, 40, P.INK_MID], [big, 150, P.INK]]
	if note != "":
		specs.append([note, 32, P.INK_MID])
	var extra: Array = card_hook.call() if card_hook.is_valid() else []
	var report: Variant = report_hook.call() if report_hook.is_valid() else null
	var hold := 1.5 + (1.2 if not extra.is_empty() else 0.0) + (1.4 if note != "" else 0.0)
	if report is Control:
		hold = maxf(hold, 4.6)
	_show_card(specs + extra, color, swap, hold, report if report is Control else null)


## 进了新的一章：上面一行小字（几岁），然后「第几章」、章名、章首那一句，最底下七个点
## pair：两个圆隔多远（按半径算，0.5 叠得多、2.5 分得最开），这一章两个人大概的远近；less 是底下的小字（新去处一行、这一章到哪道关一行）
## art：第几章（1~7），卡上放这一章的画（res://art/keyart/ch{N}.jpg，tools/art/keyart.py 出的横条）；0 不放
## homes：不住一处的头一章，放两家屋里的相片（keyart 里 home_{图}.jpg 的图名，青的在前），art 就不看了
func chapter_card(num: String, title: String, intro: String, dots: String, small := "", pair := -1.0, less := "", art := 0, homes: Array = []) -> void:
	_busy_card = true
	var specs: Array = []
	if small != "":
		specs.append([small, 36, P.INK_MID])
	if not homes.is_empty():
		specs.append(["@homes", 0, homes])
	elif art > 0:
		specs.append(["@art", art, 800.0])
	if pair >= 0.0:
		specs.append(["@pair", pair])
	specs.append([num, 44, P.INK_MID])
	specs.append([title, 150, P.INK])
	specs.append([intro, 38, P.INK_MID])
	if less != "":
		specs.append([less, 28, P.INK_MID])
	specs.append([dots, 34, P.INK_MID])
	_show_card(specs, P.PAPER, Callable(), 2.6)


func _show_card(specs: Array, color: Color, swap: Callable, hold: float, report: Control = null) -> void:
	# 年代卡正盖着，长大 / 新一章的卡插进来：年代卡退回去排第一个，这张揭开以后再弹
	if _era_up:
		_era_pages.push_front(_era_now)
		_era_up = false
	for c in _card.get_children():
		c.queue_free()
	var f := P.font()
	# 有成绩单：字在左、成绩单在右，中间一道竖线
	var into: Container = _card
	if report != null:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 72)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card.add_child(row)
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 20)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(col)
		var bar := ColorRect.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.color = P.HAIR
		bar.custom_minimum_size = Vector2(3, 520)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		row.add_child(report)
		into = col
		var cap := Label.new()
		cap.text = "点一下接着过"
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.add_theme_font_override("font", f)
		cap.add_theme_font_size_override("font_size", 24)
		cap.add_theme_color_override("font_color", P.INK_SOFT)
		_card.add_child(cap)
		var wide := get_viewport().get_visible_rect().size.x
		# 窄屏上字号收一收，别和成绩单挤
		for spec in specs:
			if spec.size() >= 3 and int(spec[1]) >= 100 and wide < 2100.0:
				spec[1] = 120
	# 长大了：字靠左，右边站着两个人长大以后的样子。有成绩单、有章画的照旧居中（那两样自己就是主角）
	var side := report == null and people_hook.is_valid() and PageBack.Cutin.ok() and not specs.any(func(x): return str(x[0]) == "@art")
	_scene = {"look": "scene" if side else "plain", "word": ""}
	_place(side)
	for spec in specs:
		if str(spec[0]) == "@pair":
			var pd := _Pair.new()
			pd.gap = float(spec[1])
			into.add_child(pd)
			continue
		if str(spec[0]) == "@homes":
			var row := HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 56)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for id in spec[2]:
				var hd := _Art.new()
				hd.tex = home_art(str(id))
				hd.custom_minimum_size = Vector2(440, 198)
				row.add_child(hd)
			into.add_child(row)
			continue
		if str(spec[0]) == "@art":
			var tex := chapter_art(int(spec[1]))
			if tex != null:
				var ad := _Art.new()
				ad.tex = tex
				# 有成绩单时字那一栏窄，画也跟着小
				var w := minf(float(spec[2]), 600.0) if report != null else float(spec[2])
				ad.custom_minimum_size = Vector2(w, w * 0.3)
				ad.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				into.add_child(ad)
			continue
		if int(spec[1]) >= 100:  # 章名、年纪：大标题
			var big := Paper.Headline.new(str(spec[0]), int(spec[1]), P.MEI if into.get_child_count() % 2 == 0 else P.QING)
			big.center = not side
			big.custom_minimum_size.x = 640.0 if report != null else (ERA_WIDTH if side else 1500.0)
			big.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if side else Control.SIZE_SHRINK_CENTER
			into.add_child(big)
			continue
		var l := Label.new()
		l.text = spec[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if side else HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", P.face(int(spec[1])))
		l.add_theme_font_size_override("font_size", spec[1])
		l.add_theme_color_override("font_color", _on_paper(spec[2]))
		if report != null or side:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 640.0 if report != null else ERA_WIDTH
		into.add_child(l)
	_start(color, 1.0, true)
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_report_up = report != null
	_tween.tween_method(_set_progress, 1.0, 0.0, 0.34).set_trans(Tween.TRANS_SINE)
	_tween.tween_callback(func():
		if swap.is_valid():
			swap.call())
	_tween.tween_callback(_enter_card)
	if report != null:
		_tween.tween_callback(func(): report_shown.emit())
	_tween.tween_interval(hold)
	_tween.tween_property(_card, "modulate:a", 0.0, 0.08)
	_tween.tween_callback(_back.stop)
	_tween.tween_callback(func(): _mat.set_shader_parameter("cover", false))
	_tween.tween_method(_set_progress, 0.0, 1.0, 0.4).set_trans(Tween.TRANS_SINE)
	_tween.tween_callback(func():
		_sheet.visible = false
		_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_report_up = false
		_busy_card = false
		_clear_card()
		_next_era())


## 卡上的字一行跟一行出来，不是整张淡进来
func _enter_card() -> void:
	_card.modulate.a = 1.0
	if not _scene.is_empty():
		var people: Array = people_hook.call() if people_hook.is_valid() and str(_scene.look) == "scene" else []
		people = _scene.get("people", people)
		_back.play(str(_scene.look), str(_scene.word), people, _scene.get("photos", []))
	var rows: Array = []
	for c in _card.get_children():
		if c is Container and c.get_child_count() > 1 and not c is CenterContainer:
			for g in c.get_children():
				if g is VBoxContainer:
					rows.append_array(g.get_children())
				else:
					rows.append(g)
		else:
			rows.append(c)
	var tw := create_tween().set_parallel(true)
	var i := 0
	for r in rows:
		if not r is Control or r.is_queued_for_deletion():
			continue
		var c: Control = r
		c.offset_transform_enabled = true
		c.offset_transform_position = Vector2(-60.0, 0.0)
		c.modulate.a = 0.0
		tw.tween_property(c, "modulate:a", 1.0, 0.12).set_delay(i * 0.05)
		tw.tween_property(c, "offset_transform_position", Vector2.ZERO, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(i * 0.05)
		i += 1


## 字摆哪儿：side 是靠左一栏（右边留给人），不然整屏居中
func _place(side: bool) -> void:
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if side:
		var wide := get_viewport().get_visible_rect().size.x
		_card.offset_left = 90.0 + Kit.safe_sides(_sheet).x
		_card.offset_right = _card.offset_left + ERA_WIDTH - wide


# ---------------------------------------------------------------- 年代卡 ----

func era_up() -> bool:
	return _era_up


## 弹几张年代卡（pages：每张一组 Era.specs 排好的字），一张一张来，点一下下一张。
## 别的卡正盖着就排在它后面；弹窗（关口揭晓、收工小结）由 main.gd 等它关了才调这里
func era_cards(pages: Array) -> void:
	for pg in pages:
		if pg is Array and not pg.is_empty():
			_era_pages.append(pg)
	if not _busy_card:
		_next_era()


func _next_era() -> void:
	if _era_pages.is_empty():
		return
	_deal_era()
	_card.modulate.a = 0.0
	_start(P.PAPER, 1.0, true)
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_era_tap_at = Time.get_ticks_msec() / 1000.0 + 0.6  # 刚盖下来那一下的点击不算（多半是关上一张卡的手还没抬）
	_tween.tween_method(_set_progress, 1.0, 0.0, 0.34).set_trans(Tween.TRANS_SINE)
	_tween.tween_callback(_enter_card)


## 把排第一的那张年代卡的字摆上
func _deal_era() -> void:
	_era_now = _era_pages.pop_front()
	_era_up = true
	_busy_card = true
	_report_up = false
	for c in _card.get_children():
		_card.remove_child(c)
		c.queue_free()
	var width := minf(ERA_WIDTH, get_viewport().get_visible_rect().size.x - 160.0)
	_card.add_child(era_column(_era_now, width, _era_pages.size()))
	_place(true)
	_scene = {"look": "scene", "word": ""}
	for spec in _era_now:
		if str(spec[0]) == "@photos":
			_scene = {"look": "album", "word": "", "photos": spec[2]}
		elif str(spec[0]) == "@people":  # 这张卡上站谁，自己带来（离世那一页）
			_scene["people"] = spec[2]


func _close_era() -> void:
	if Time.get_ticks_msec() / 1000.0 < _era_tap_at:
		return
	if not _era_pages.is_empty():  # 后面还有：墨不撤，只把字换了甩进来
		_deal_era()
		_era_tap_at = Time.get_ticks_msec() / 1000.0 + 0.35
		_enter_card()
		return
	_era_up = false
	_start(P.PAPER, 0.0)
	_back.stop()
	_card.modulate.a = 0.0
	_tween.tween_method(_set_progress, 0.0, 1.0, 0.4).set_trans(Tween.TRANS_SINE)
	_tween.tween_callback(func():
		_sheet.visible = false
		_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_busy_card = false
		_clear_card()
		_next_era())


## 卡揭开了：卡上的字、画、成绩单都拿掉（原来一直挂到下一张卡来，章首卡的画每帧还在重画）
func _clear_card() -> void:
	for c in _card.get_children():
		c.queue_free()


## 卡是纸底的：传来的要是纸色的字（老写法，那会儿是墨卡），换成墨色；青梅的字调亮过的压回去，不然看不清
static func _on_paper(c: Color) -> Color:
	if c.s < 0.2 and c.v > 0.75:
		return P.INK if c.a > 0.9 else P.INK_MID
	return c.darkened(0.15) if c.v > 0.7 and c.s < 0.75 else c


## 传来的是青或梅（这一页说的是谁）就用它，不然照旧
static func _own(c: Variant, usual: Color) -> Color:
	return c if c is Color and (c == P.QING or c == P.MEI) else usual


## 年代卡上的一栏字（Era.specs 排好的 [[字, 字号, 颜色], …]，"@rule" 是两件大事中间的一道细线，
## "@photos" 是右边那一页相片、"@people" 是右边站着谁，_deal_era 拿走了，这儿跳过；"@cap" 换掉最底下「点一下接着过」那行）。
## more：后面还有几张，底下的小字说一声
static func era_column(specs: Array, width: float, more := 0) -> VBoxContainer:
	var f := P.display()
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 18)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.custom_minimum_size.x = width
	var say := "点一下，还有 %d 张" % more if more > 0 else "点一下接着过"
	for spec in specs:
		if str(spec[0]) == "@cap":
			say = str(spec[2])
			continue
		if str(spec[0]) in ["@photos", "@people"]:
			continue
		if str(spec[0]) == "@rule":
			var holder := HBoxContainer.new()
			holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var bar := ColorRect.new()
			bar.color = _own(spec[2], P.QING if col.get_child_count() < 3 else P.MEI)
			bar.custom_minimum_size = Vector2(150, 12)
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(bar)
			col.add_child(holder)
			continue
		if int(spec[1]) >= 88:  # 一件大事：大标题
			var big := Paper.Headline.new(str(spec[0]), int(spec[1]), _own(spec[2], P.MEI))
			big.custom_minimum_size.x = width
			col.add_child(big)
			continue
		var l := Label.new()
		l.text = spec[0]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = width
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_override("font", P.face(int(spec[1])))
		l.add_theme_font_size_override("font_size", spec[1])
		l.add_theme_color_override("font_color", _on_paper(spec[2]))
		l.add_theme_constant_override("line_spacing", int(int(spec[1]) * 0.3))
		col.add_child(l)
	var cap := Label.new()
	cap.text = say
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_theme_font_override("font", f)
	cap.add_theme_font_size_override("font_size", 32)
	cap.add_theme_color_override("font_color", P.INK_MID)
	var gap := Control.new()  # 和正文隔开一点
	gap.custom_minimum_size.y = 24
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(gap)
	col.add_child(cap)
	return col


## 第几章的画（没有就是 null）
static func chapter_art(ch: int) -> Texture2D:
	var path := "res://art/keyart/ch%d.jpg" % ch
	return load(path) if ch > 0 and ResourceLoader.exists(path) else null


## 一处人家屋里的相片（还没拍的就是 null）
static func home_art(id: String) -> Texture2D:
	var path := "res://art/keyart/home_%s.jpg" % id
	return load(path) if ResourceLoader.exists(path) else null


## 章首卡上那一章的画：墨底上一张没裁的打样（纸色细框、四角裁切线），画面慢慢横移
class _Art extends Control:
	var tex: Texture2D
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		if tex == null:
			return
		var ts := Vector2(tex.get_size())
		# 取 94% 宽的一截，从右往左慢慢挪（人在中间，挪不出画）
		var src_w := ts.x * 0.94
		var src_h := src_w * size.y / size.x
		var k := clampf(_t / 4.0, 0.0, 1.0)
		var src := Rect2((ts.x - src_w) * lerpf(0.8, 0.2, k), (ts.y - src_h) * 0.5, src_w, src_h)
		var r := Rect2(Vector2.ZERO, size)
		# 一张带白边的相片，上沿一截胶带
		Paper.sheet(get_canvas_item(), r.grow(10.0), P.PAPER_HI, P.INK, Color(P.INK, 0.2), Vector2(7, 8), 3.0, 3.0)
		draw_texture_rect_region(tex, r, src)
		draw_rect(r, Color(P.INK, 0.8), false, 1.6)
		Paper.tape(self, Vector2(r.size.x * 0.5, -8), 150.0)


## 章首卡上的两个圆：这一章两个人隔多远
class _Pair extends Control:
	var gap := 1.0

	func _init() -> void:
		custom_minimum_size = Vector2(240, 90)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := 30.0
		Kit.draw_pair(self, size / 2.0, r, r * gap, 0.95, 0.0)

