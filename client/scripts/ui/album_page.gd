extends CanvasLayer
## 相册：这一世收工时留下的相片（day_album.gd），一章一页。左边一栏写第几章，右边相片一张张落下来。
## 菜单里那张相片（system_menu.gd）和人生长卷底下的「翻相册」都开它；点右边、按左右键翻页，返回键 / Esc 合上。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const PageBack := preload("res://scripts/ui/page_back.gd")
const PhotoPile := preload("res://scripts/ui/photo_pile.gd")
const DayAlbum := preload("res://scripts/ui/day_album.gd")

signal closed

const LAYER := 9          ## 菜单（8）上面，转场（50）下面
const SIDE := 0.3         ## 左边那一栏占几成宽
const NUM := ["一", "二", "三", "四", "五", "六", "七", "八", "九"]

var pages: Array = []     ## [{ head, title, ages, photos }]
var at := 0
var _root: Control
var _pile: PhotoPile
var _col: VBoxContainer
var _prev: Button
var _next: Button


## 有相片的那几章，按先后
static func pages_of(life: Dictionary, content: Dictionary) -> Array:
	var out: Array = []
	var story: Dictionary = content.get("story", {}) if content.get("story") is Dictionary else {}
	var chapters: Array = story.get("chapters", []) if story.get("chapters") is Array else []
	var all := DayAlbum.list(life)
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.turn) < int(b.turn))
	for i in chapters.size():
		var mine := all.filter(func(p: Dictionary) -> bool: return int(p.ch) == i + 1)
		if mine.is_empty():
			continue
		var c: Dictionary = chapters[i]
		var ages: Array = c.get("ages", [0, 0])
		var title := str(c.get("title", ""))
		var intro := str(c.get("intro", ""))
		out.append({"head": "第%s章" % NUM[i], "title": title, "intro": intro,
			"ages": "%d 岁起" % int(ages[0]) if int(ages[1]) > 120 else "%d 到 %d 岁" % [int(ages[0]), int(ages[1])],
			"photos": mine.map(func(p: Dictionary) -> Dictionary: return {"tex": DayAlbum.texture(life, p), "cap": str(p.get("label", ""))})})
	return out


func _init(life: Dictionary, content: Dictionary) -> void:
	layer = LAYER
	pages = pages_of(life, content)
	at = maxi(0, pages.size() - 1)


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = Kit.theme()
	_root.draw.connect(_draw_page)
	_root.gui_input.connect(_tap)
	add_child(_root)
	_pile = PhotoPile.new()
	_pile.wide = true
	_pile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_pile)
	_col = VBoxContainer.new()
	_col.anchor_bottom = 1.0
	_col.add_theme_constant_override("separation", P.SP_S)
	_root.add_child(_col)
	_root.resized.connect(_fit)
	_fit()
	show_page(at)


func _fit() -> void:
	var inset := Kit.safe_sides(_root).x
	_pile.left = _root.size.x * SIDE + 20.0
	_col.offset_left = 80.0 + inset
	_col.offset_right = _root.size.x * SIDE - 40.0
	_col.offset_top = 90.0
	_col.offset_bottom = -64.0
	_root.queue_redraw()


func show_page(n: int) -> void:
	if pages.is_empty():
		return
	at = clampi(n, 0, pages.size() - 1)
	var pg: Dictionary = pages[at]
	_pile.play(pg.photos)
	for c in _col.get_children():
		_col.remove_child(c)
		c.queue_free()
	Kit.title(_col, "相册", 104, Kit.accent)
	var gap := Control.new()
	gap.custom_minimum_size.y = 70
	_col.add_child(gap)
	Kit.label(_col, "%s · %s" % [pg.head, pg.ages], P.FS_LABEL, P.INK_MID)
	Kit.label(_col, pg.title, 72, P.INK)
	Kit.label(_col, pg.intro, P.FS_BODY, P.INK_MID)
	var room := Control.new()
	room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_col.add_child(room)
	Kit.label(_col, "第 %d 页，一共 %d 页" % [at + 1, pages.size()], P.FS_LABEL, P.INK_MID)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", P.SP_S)
	_col.add_child(row)
	_prev = Kit.button(row, "上一页", show_page.bind(at - 1))
	_next = Kit.button(row, "下一页", show_page.bind(at + 1))
	for b: Button in [_prev, _next]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prev.disabled = at == 0
	_next.disabled = at == pages.size() - 1
	Kit.make_primary(Kit.button(_col, "合上", close))


func close() -> void:
	closed.emit()
	queue_free()


func _tap(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and mb.position.x > _root.size.x * SIDE and at < pages.size() - 1:
		show_page(at + 1)


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_right"):
		show_page(at + 1)
	elif e.is_action_pressed("ui_left"):
		show_page(at - 1)


func _draw_page() -> void:
	_root.draw_rect(Rect2(Vector2.ZERO, _root.size), P.PAPER_DARK)
	PageBack.torn_sheet(_root, _root.size.x * SIDE)
