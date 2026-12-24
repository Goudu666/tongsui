extends CanvasLayer
## 相册：这一世收工时留下的相片（day_album.gd），一章一页。左边一栏写第几章，右边相片一张张落下来。
## 自己按快门拍的（snap_album.gd）跟在那一章后头，三张一页；再往后是照片墙（photo_wall.gd）：哪个地方、哪个季节，拍过的贴着，没拍的空着。
## 菜单里那张相片（system_menu.gd）和人生长卷底下的「翻相册」都开它；点右边、按左右键翻页，返回键 / Esc 合上。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const PageBack := preload("res://scripts/ui/page_back.gd")
const PhotoPile := preload("res://scripts/ui/photo_pile.gd")
const DayAlbum := preload("res://scripts/ui/day_album.gd")

const SnapAlbum := preload("res://scripts/ui/snap_album.gd")
const PhotoWall := preload("res://scripts/ui/photo_wall.gd")

signal closed
signal wanted(map: String, season: String)   ## 点了墙上的空格，要去那儿拍（逛逛的时候才有）

const LAYER := 9          ## 菜单（8）上面，转场（50）下面
const SIDE := 0.3         ## 左边那一栏占几成宽
const NUM := ["一", "二", "三", "四", "五", "六", "七", "八", "九"]

var pages: Array = []     ## [{ head, title, ages, photos }]
var at := 0
var _go := false
var _root: Control
var _pile: PhotoPile
var _wall: PhotoWall
var _big: Control         ## 放大看的那张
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
	var own := SnapAlbum.of_life(DayAlbum.line, int(life.get("life", 1)))
	for i in chapters.size():
		var mine := all.filter(func(p: Dictionary) -> bool: return int(p.ch) == i + 1)
		var snaps := own.filter(func(p: Dictionary) -> bool: return int(p.get("ch", 0)) == i + 1)
		if mine.is_empty() and snaps.is_empty():
			continue
		var c: Dictionary = chapters[i]
		var ages: Array = c.get("ages", [0, 0])
		var title := str(c.get("title", ""))
		var intro := str(c.get("intro", ""))
		var head := {"head": "第%s章" % NUM[i], "title": title, "intro": intro,
			"ages": "%d 岁起" % int(ages[0]) if int(ages[1]) > 120 else "%d 到 %d 岁" % [int(ages[0]), int(ages[1])]}
		for k in range(0, mine.size(), 3):
			out.append(head.merged({"photos": mine.slice(k, k + 3).map(func(p: Dictionary) -> Dictionary:
				return {"tex": DayAlbum.texture(life, p), "cap": str(p.get("label", "")) + (" · 我留的" if DayAlbum.held.get(int(p.turn), false) else "")})}))
		for k in range(0, snaps.size(), 3):
			out.append(head.merged({"intro": "自己按的快门。", "photos": snaps.slice(k, k + 3).map(func(p: Dictionary) -> Dictionary: return {"tex": SnapAlbum.texture(p), "cap": str(p.get("label", "")), "snap": p})}))
	return out


## wall：一打开就翻到照片墙（取景框里点进来的）；go：墙上的空格点了去得了
func _init(life: Dictionary, content: Dictionary, wall := false, go := false) -> void:
	layer = LAYER
	pages = pages_of(life, content) if not wall or not go else []
	at = maxi(0, pages.size() - 1)
	if wall or not SnapAlbum.all().is_empty():
		var n := pages.size()
		var got := PhotoWall.score(content)
		for rows: Array in PhotoWall.pages(content):
			pages.append({"head": "照片墙", "ages": "贴了 %d 格，一共 %d 格" % [got.x, got.y], "title": "四季", "intro": "一处地方，四个季节。空着的格，等着去拍。", "rows": rows})
		if wall:
			at = n
	_go = go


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
	_wall = PhotoWall.new()
	_wall.can_go = _go
	_wall.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wall.opened.connect(enlarge)
	_wall.wanted.connect(func(map: String, season: String) -> void:
		wanted.emit(map, season)
		close())
	_root.add_child(_wall)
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
	_wall.left = _pile.left + 20.0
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
	_pile.visible = pg.has("photos")
	_wall.visible = pg.has("rows")
	if pg.has("rows"):
		_wall.play(pg.rows)
	else:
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


## 放大看一张：铺满，底下题字和两个按钮
func enlarge(p: Dictionary) -> void:
	_big = ColorRect.new()
	(_big as ColorRect).color = P.INK
	_big.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_big)
	var pic := TextureRect.new()
	pic.texture = SnapAlbum.texture(p)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big.add_child(pic)
	_big.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			shrink())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", P.SP_S)
	row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.offset_right = -40.0 - Kit.safe_sides(_root).y
	row.offset_bottom = -32.0
	_big.add_child(row)
	var toss := Kit.button(row, "这张不要", func() -> void:
		SnapAlbum.drop(p)
		shrink()
		show_page(at))
	var back := Kit.button(row, "放回去", shrink)
	Kit.make_primary(back)
	for b: Button in [toss, back]:
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
	var cap := Kit.label(_big, "%s   %s" % [str(p.get("cap", "")), str(p.get("label", ""))], P.FS_BODY, P.PAPER_HI)
	cap.add_theme_color_override("font_outline_color", Color(P.INK, 0.8))
	cap.add_theme_constant_override("outline_size", 10)
	cap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	cap.autowrap_mode = TextServer.AUTOWRAP_OFF
	cap.grow_vertical = Control.GROW_DIRECTION_BEGIN
	cap.offset_left = 40.0 + Kit.safe_sides(_root).x
	cap.offset_bottom = -48.0


func shrink() -> void:
	if _big != null:
		_big.queue_free()
		_big = null


func close() -> void:
	if _big != null:
		shrink()
		return
	closed.emit()
	queue_free()


func _tap(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT or mb.position.x < _root.size.x * SIDE:
		return
	var i := _pile.hit(mb.position) if _pile.visible else -1
	if i >= 0 and pages[at].photos[i].has("snap"):
		enlarge(pages[at].photos[i].snap)
	elif at < pages.size() - 1:
		show_page(at + 1)


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_right"):
		show_page(at + 1)
	elif e.is_action_pressed("ui_left"):
		show_page(at - 1)


func _draw_page() -> void:
	_root.draw_rect(Rect2(Vector2.ZERO, _root.size), P.PAPER_DARK)
	PageBack.torn_sheet(_root, _root.size.x * SIDE)
