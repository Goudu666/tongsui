extends Control
## 河畔里照相馆。快门只取游戏里的一帧，原彩和双色共用同一张底片。
## 取景框始终是 16:9，手机多出来的两边、平板多出来的上下不印在明信片上。

const Kit := preload("res://scripts/ui/kit.gd")
const P := preload("res://scripts/ui/palette.gd")
const Overlay := preload("res://scripts/ui/overlay.gd")
const PageBack := preload("res://scripts/ui/page_back.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Postcard := preload("res://scripts/ui/postcard.gd")
const PhotoStory := preload("res://scripts/ui/photo_story.gd")
const Develop := preload("res://scripts/ui/develop.gd")
const Finder := preload("res://scripts/ui/photo_finder.gd")
const SnapAlbum := preload("res://scripts/ui/snap_album.gd")
const DayAlbum := preload("res://scripts/ui/day_album.gd")
const LifeTime := preload("res://scripts/ui/life_time.gd")

signal closed

var main: Node
var finder: Finder        ## 3D 画面的取景框；画不动 3D 的机器上是空的，用底下那个只能拉近拉远的
var _full: Image          ## 刚洗出来的大图
var _kept := {}           ## 刚放进相册的那条
var _hidden: Array[Node] = []
var _mask: int
var _busy := false
var _live: Control       ## 平面画面的取景框
var _leave: Button
var _shutter: Button
var _clean: Button
var _zoom: Button
var _toss: Button
var _tray: Control
var _preview: TextureRect
var _actions: VBoxContainer
var _style: Button
var _notice: Label
var _paper: Postcard
var _vp: SubViewport
var _raw: Texture2D
var _print: Texture2D
var _meta: Dictionary
var _swap := false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = main.ui.theme
	for panel in [main.ui, main.juice, main.guide, main.fx]:
		if panel.visible:
			panel.hide()
			_hidden.append(panel)
	_mask = get_viewport().canvas_cull_mask
	get_viewport().canvas_cull_mask &= ~Overlay.LABEL_LAYER
	main.world.controllable = false
	main.world.set_photo_mode(true)
	if main.world.stage3d != null and main.world.stage3d.active():
		finder = Finder.new(main)
		finder.shot.connect(_take)
		finder.leave.connect(closed.emit)
		add_child(finder)
	else:
		_make_finder()
	_make_tray()
	resized.connect(_layout)
	_layout()


func finish() -> void:
	hide()
	if finder != null:
		finder.shut()
	get_viewport().canvas_cull_mask = _mask
	for panel in _hidden:
		panel.show()
	if main.world != null:
		main.world.set_photo_mode(false)


func _button(parent: Control, title: String, press: Callable) -> Button:
	var b := Kit.button(parent, title, press)
	b.focus_mode = FOCUS_NONE
	b.autowrap_mode = TextServer.AUTOWRAP_OFF
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_size_override("font_size", P.FS_BODY)
	for state in ["normal", "hover", "pressed"]:
		var sb := b.get_theme_stylebox(state).duplicate() as StyleBox
		sb.set_content_margin_all(12)
		b.add_theme_stylebox_override(state, sb)
	b.size = Vector2(156, 76)
	return b


func _make_finder() -> void:
	_live = Control.new()
	_live.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_live.mouse_filter = MOUSE_FILTER_IGNORE
	_live.draw.connect(_draw_finder)
	add_child(_live)
	_leave = _button(_live, "收起", closed.emit)
	_zoom = _button(_live, "", _toggle_zoom)
	_zoom.text = "看全景" if main.world.photo_close else "拉近点"
	_shutter = Button.new()
	_shutter.name = "Shutter"
	_shutter.pressed.connect(_take)
	_shutter.accessibility_name = "拍照"
	_shutter.focus_mode = FOCUS_NONE
	_shutter.size = Vector2(144, 144)
	for state in ["normal", "hover", "pressed"]:
		_shutter.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_shutter.draw.connect(_draw_shutter)
	_live.add_child(_shutter)
	_clean = _button(_live, "净屏", _live.hide)
	_clean.tooltip_text = "轻点画面恢复"


func _draw_shutter() -> void:
	var c := _shutter.size * 0.5
	_shutter.draw_circle(c, 72, P.INK, true, -1, true)
	_shutter.draw_circle(c, 68, P.PAPER_HI, true, -1, true)
	_shutter.draw_circle(c, 57, P.INK, true, -1, true)
	_shutter.draw_circle(c, 48 if _shutter.button_pressed else 53, P.MEI, true, -1, true)
	_shutter.draw_string(P.font(), c + Vector2(-50, 12), "拍照", HORIZONTAL_ALIGNMENT_CENTER, 100, P.FS_BODY, P.PAPER_HI)


func _gui_input(event: InputEvent) -> void:
	# 净屏时，点画面任何地方都能叫回快门。
	if finder == null and not _busy and not _tray.visible and event is InputEventMouseButton and event.pressed:
		_live.show()


func _toggle_zoom() -> void:
	main.world.photo_close = not main.world.photo_close
	_zoom.text = "看全景" if main.world.photo_close else "拉近点"


func _make_tray() -> void:
	_tray = ColorRect.new()
	_tray.color = P.PAPER
	_tray.draw.connect(_draw_tray)
	_tray.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_tray.hide()
	add_child(_tray)
	_preview = TextureRect.new()
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_tray.add_child(_preview)
	_vp = SubViewport.new()
	_vp.disable_3d = true
	_vp.size = Postcard.SIZE
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_paper = Postcard.new()
	_vp.add_child(_paper)
	_preview.texture = _vp.get_texture()
	_actions = VBoxContainer.new()
	_actions.add_theme_constant_override("separation", 36)
	_actions.size = Vector2(284, 0)
	_tray.add_child(_actions)
	Kit.title(_actions, "照相馆", 60)
	_style = _button(_actions, "双色显影", _toggle_print)
	var save := _button(_actions, "存成明信片" if finder != null else "存成图片", _save)
	if finder != null:   # 3D 的底片洗得出大图：不带纸边，当壁纸用
		save = _button(_actions, "存成大图", _save_full)
		_actions.move_child(save, 1)
	Kit.make_primary(save)
	Kit.tint(save, P.MEI)
	_button(_actions, "再拍一张", _retake)
	if finder != null:
		_toss = _button(_actions, "这张不要", _drop)
	_button(_actions, "收起", closed.emit)
	for item in _actions.get_children():
		if item is Button:
			item.custom_minimum_size.y = 80
	_notice = Kit.label(_tray, "", P.FS_CAPTION, P.INK_MID, HORIZONTAL_ALIGNMENT_CENTER)


## 洗出来的相片摊在方格纸上，底下压一道影子，上沿一截胶带
func _draw_tray() -> void:
	PageBack.grid(_tray, Rect2(Vector2.ZERO, _tray.size))
	var r := Rect2(_preview.position, _preview.size)
	var ci := _tray.get_canvas_item()
	Paper.slab(ci, Rect2(r.position + Vector2(9, 11), r.size), Color(P.INK, 0.2))
	Paper.stroke(ci, Paper.outline(r.grow(2.0), 2.0), P.INK, 4.0, true, 2.0)


static func frame(view: Vector2) -> Rect2:
	var window := Vector2(16, 9) * minf(view.x / 16.0, view.y / 9.0)
	return Rect2((view - window) / 2.0, window)


func _layout() -> void:
	var safe := Kit.safe_sides(self)
	var f := frame(size)
	var mid := size * 0.5
	if finder == null:
		_layout_live(f, mid, safe)
	_layout_tray(mid, safe)


func _layout_live(f: Rect2, mid: Vector2, safe: Vector2) -> void:
	_leave.position = Vector2(minf(f.end.x, size.x - safe.y) - 222, f.position.y + 62)
	var y := size.y - 106
	_zoom.position = Vector2(mid.x - 272, y - 38)
	_shutter.position = Vector2(mid.x, y) - Vector2(72, 72)
	_clean.position = Vector2(mid.x + 116, y - 38)
	_live.queue_redraw()


func _layout_tray(mid: Vector2, safe: Vector2) -> void:
	var area := size - Vector2(460 + safe.x + safe.y, 96)
	var paper := Vector2(Postcard.SIZE)
	_preview.size = paper * minf(area.x / paper.x, area.y / paper.y)
	var left := mid.x - (_preview.size.x + 360) * 0.5
	_preview.position = Vector2(left, mid.y - _preview.size.y * 0.5)
	var x := left + _preview.size.x + 72
	_actions.position = Vector2(x, mid.y - (410 if finder != null else 324))
	_notice.position = Vector2(x - 24, mid.y + (390 if finder != null else 290))
	_notice.size = Vector2(332, 220)
	_tray.queue_redraw()


func _draw_finder() -> void:
	var f := frame(size)
	for p in [f.position, Vector2(f.end.x, f.position.y), f.end, Vector2(f.position.x, f.end.y)]:
		var d: Vector2 = (size * 0.5 - p).sign()
		var at: Vector2 = p + d * 32
		var tick := PackedVector2Array([at + Vector2(0, d.y * 64), at, at + Vector2(d.x * 64, 0)])
		_live.draw_polyline(tick, Color(P.INK, 0.55), 9, true)
		_live.draw_polyline(tick, P.PAPER_HI, 5, true)
	# 相框外的部分压暗
	for r in [Rect2(Vector2.ZERO, Vector2(size.x, f.position.y)),
			Rect2(Vector2.ZERO, Vector2(f.position.x, size.y))]:
		if r.has_area():
			_live.draw_rect(r, Color(P.INK, 0.74))
			_live.draw_rect(Rect2(size - r.size, r.size), Color(P.INK, 0.74))


func _take() -> void:
	if _busy or _tray.visible:
		return
	if DisplayServer.get_name() == "headless":
		return
	_busy = true
	if finder != null:
		await _take_3d()
		return
	_live.hide()
	main.juice.cue("stamp", -5, 1.4)
	await RenderingServer.frame_post_draw
	if is_queued_for_deletion() or not is_inside_tree():
		return
	var image := get_viewport().get_texture().get_image()
	_busy = false
	if image == null or image.is_empty():
		closed.emit()
		main._toast("没能拍下来，再试一次吧。")
		return
	_meta = _description()
	var cut := frame(Vector2(image.get_size()))
	var crop := image.get_region(Rect2i(cut))
	if crop.get_width() > Postcard.WINDOW.size.x:
		crop.resize(int(Postcard.WINDOW.size.x), int(Postcard.WINDOW.size.y), Image.INTERPOLATE_LANCZOS)
	_raw = ImageTexture.create_from_image(crop)
	_tray.show()
	_notice.text = ""
	_show_paper(_raw)
	_preview.pivot_offset = _preview.size * 0.5
	_preview.scale = Vector2(0.94, 0.94)
	create_tween().tween_property(_preview, "scale", Vector2.ONE, P.T_BASE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## 3D：照底片洗一张大的，明信片用缩小的那张；顺手放进相册，不想要再拿掉
func _take_3d() -> void:
	main.juice.cue("act_photo")
	_meta = _description()
	var note := _note()
	_full = await finder.shoot()
	_busy = false
	if not is_inside_tree() or is_queued_for_deletion():
		return
	if _full == null or _full.is_empty():
		main._toast("没能拍下来，再试一次吧。")
		return
	_kept = SnapAlbum.keep(_full, note)
	var small: Image = _full.duplicate()
	small.resize(int(Postcard.WINDOW.size.x), int(Postcard.WINDOW.size.y), Image.INTERPOLATE_LANCZOS)
	_raw = ImageTexture.create_from_image(small)
	_print = null
	finder.hide()
	_tray.show()
	_toss.visible = not _kept.is_empty()
	_notice.text = "放进相册了" if not _kept.is_empty() else ""
	_show_paper(_raw)
	_preview.pivot_offset = _preview.size * 0.5
	_preview.scale = Vector2(0.94, 0.94)
	create_tween().tween_property(_preview, "scale", Vector2.ONE, P.T_BASE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## 相册里那条记录：哪一世、第几章、哪儿、什么季节，连底片
func _note() -> Dictionary:
	var world = main.world
	var turn := int(main.life.get("turn", 0))
	var out := {"map": str(world.scene.id), "place": _meta.get("place", ""), "season": world.stage3d.season, "minute": finder.minute, "weather": finder.weather, "stage": str(world.me().stage),
		"cap": str(_meta.get("caption", "")), "label": "随手留影", "film": finder.film()}
	if not main.offline_preview:
		var t := LifeTime.at(turn)
		out.merge({"line": DayAlbum.line, "life": int(main.life.get("life", 1)), "turn": turn, "ch": main.guide.chapter_at(int(t.age)), "label": "%d 岁 · %s" % [int(t.age), str(_meta.get("place", ""))]}, true)
	return out


func _drop() -> void:
	if _busy:
		return
	SnapAlbum.drop(_kept)
	_kept = {}
	_retake()


func _save_full() -> void:
	if _busy:
		return
	_busy = true
	var paper := FullSize.new()
	paper.img = _full
	add_child(paper)
	await main.ending.save_picture(paper, "风景", "world", func(s: String): _notice.text = s)
	paper.queue_free()
	_busy = false


## 大图走跟长卷一样的存法（ending_pages.save_picture 只认会自己存 png 的纸）
class FullSize extends Control:
	var img: Image
	func save_png(path: String) -> Error:
		return img.save_png(path) if img != null else ERR_CANT_CREATE


func _description() -> Dictionary:
	var world = main.world
	if finder != null:
		var seen := finder.seen()
		_swap = seen.swap
		return PhotoStory.describe(world.scene, main.life, main.content, seen.names, main.offline_preview, world.me().position)
	var in_frame := []
	var xs := []
	for role in ["qing", "mei"]:
		var a = world.actors[role]
		var center: Vector2 = a.global_position - Vector2(0, a._height() * 0.5)
		var on_screen: Vector2 = world.get_canvas_transform() * center
		if a.is_visible_in_tree() and frame(size).has_point(on_screen):
			in_frame.append(a.display_name)
			xs.append(on_screen.x)
	_swap = xs.size() == 2 and xs[0] > xs[1]
	return PhotoStory.describe(world.scene, main.life, main.content, in_frame, main.offline_preview, world.me().position)


func _show_paper(photo: Texture2D) -> void:
	_paper.setup(photo, _meta)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_style.text = "双色显影" if photo == _raw else "换回原彩"


func _toggle_print() -> void:
	if _busy:
		return
	_notice.text = ""
	if _paper._photo != _raw:
		_show_paper(_raw)
		return
	if _print == null:
		_busy = true
		_style.text = "正在显影…"
		var dev := Develop.new(true)
		add_child(dev)
		dev.set_photo(_raw.get_image())
		dev.set_split(0.5, _swap)
		dev.set_plates(0, 0, 0)
		# 先让测光小图拿到这一帧的亮度，印完立刻释放三个视口。
		for i in 3:
			await get_tree().process_frame
		_paper.setup(dev.texture(), _meta)
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var ink: Image = await dev.bake(true)
		dev.queue_free()
		_busy = false
		if ink == null:
			_show_paper(_raw)
			_notice.text = "显影没洗出来，原彩还能存。"
			return
		_print = ImageTexture.create_from_image(ink)
	main.juice.cue("page")
	_show_paper(_print)


func _retake() -> void:
	if _busy:
		return
	_tray.hide()
	if finder != null:
		finder.show()
	else:
		_live.show()
	_paper.setup(null, {})
	_raw = null
	_print = null


func _save() -> void:
	if _busy:
		return
	_busy = true
	await main.ending.save_picture(self, "留影", "world", func(s: String): _notice.text = s)
	_busy = false


func save_png(path: String) -> Error:
	var img := _vp.get_texture().get_image()
	return img.save_png(path) if img != null and not img.is_empty() else ERR_CANT_CREATE
