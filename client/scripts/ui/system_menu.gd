extends CanvasLayer
## 菜单：右上角一颗小按钮（河畔里在「对门」那张牌底下），点开是一张从右边滑进来的纸。
## 手机的返回键、电脑上的 Esc 也能开、能关。
##
## 河畔里，左边褪淡的那一半是「这会儿」：两个圆（亲近越多叠得越多）、两个人的名字、几岁几点；
## 右边那张纸：三条音量（音乐 / 街上的声音 / 动静）、这一世（成长账、下一道关），
## 最底下「接着过」，和回大厅、回标题、退出。
##
## 钟不会自己走（docs/GDD.md 一天的循环：你不点，这一段就等着你），所以这里不叫「暂停」，叫「歇一会儿」。
## 原来右上角那颗三档的「乐 / 响 / 静」按钮由它取代；老设置在 audio_director._load_settings 里换算。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const PageBack := preload("res://scripts/ui/page_back.gd")
const Icons := preload("res://scripts/ui/icons.gd")
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const Title3D := preload("res://scripts/world3d/title3d.gd")
const PhotoStudio := preload("res://scripts/ui/photo_studio.gd")
const Vistas := preload("res://scripts/world3d/vistas.gd")
const AlbumPage := preload("res://scripts/ui/album_page.gd")
## 画面：[设置里的值, 按钮上的字]
const VIDEO := [["auto", "自动"], ["on", "实时 3D"], ["off", "2D"]]

const Director := preload("res://scripts/world3d/director3d.gd")
const SongBook := preload("res://scripts/ui/song_book.gd")

const BUSY := "离开以后，手上的活接着练"   ## 停下来的日子里走开（server/src/free_away.ts）
const LAYER := 8                 ## 界面（1）、开局纸条（4）、搭伴小游戏（5）上面，转场（50）下面
const BUTTON_SIZE := Vector2(88, 60)
const BUTTON_TOP_MENU := 28.0
const BUTTON_TOP_WORLD := 204.0  ## hud.gd right_slot_top()：对门那张牌底下
const SHEET_W := 720.0
const SHEET_MARGIN := 24.0       ## 那张纸离屏幕上下、右边
const ROW_H := 68.0              ## 一条音量的高：手指按得住（再高，1080 高的屏放不下底下「回大厅 / 退出」那一行）
## 三条音量：总线、名字、底下一行小字
const VOLUMES := [
	["Music", "音乐", "配乐"],
	["Ambience", "街上", "叫卖、车、雨"],
	["Sfx", "动静", "按键、脚步"],
]

var main: Node                   ## scripts/main.gd
var button: Button
var camera_button: Button
var studio: PhotoStudio
var _vista := ""                ## 站在哪个取景点跟前（world3d/vistas.gd），写在相机钮底下
var album: AlbumPage             ## 翻开的相册（album_page.gd）
var _album_tag: AlbumTag        ## 左边那张相片：这一世最近留下的一张，点开是相册。一张也没有就不摆
var _sky_tag: Button            ## 左边下头：拼一片天（样机，duet/side_ui.gd）
var _dim: Control
var _hid_hud := false            ## 开菜单时把 HUD 藏了，关的时候要放回来
var _back_art: PageBack          ## 褪淡的世界和站着的我
var _info: Control               ## 左边：两个圆、名字、几岁几点
var _sheet: PanelContainer
var _body: VBoxContainer
var _open := false
var _tween: Tween
var _quit_armed := false
var _toggled_at := -1.0          ## 返回键在有的手机上会同时来一个按键和一个通知：0.25 秒里只认一回
var _boxes: Array[StyleBox] = []
var _tint := Color.TRANSPARENT
var _themed := false


func _ready() -> void:
	layer = LAYER
	_make_button()
	_dim = _Dim.new()
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.visible = false
	_dim.gui_input.connect(func(e: InputEvent):
		var mb := e as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			close())
	add_child(_dim)
	_back_art = PageBack.new()
	_back_art.visible = false
	add_child(_back_art)
	_info = _Info.new()
	_info.visible = false
	add_child(_info)
	_album_tag = AlbumTag.new()
	_album_tag.visible = false
	_album_tag.pressed.connect(open_album.bind(false))
	add_child(_album_tag)
	_sky_tag = Kit.button(self, "拼一片天（试做）", func() -> void: _then(main.skies.open))
	_sky_tag.autowrap_mode = TextServer.AUTOWRAP_OFF
	_sky_tag.anchor_top = 1.0
	_sky_tag.anchor_bottom = 1.0
	_sky_tag.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_sky_tag.offset_bottom = -372.0       # 相册底下、两个人的名字上头
	_sky_tag.visible = false
	_sheet = Kit.card(Kit.accent, 36.0, true, 12.0)
	_sheet.anchor_left = 1.0
	_sheet.anchor_right = 1.0
	_sheet.anchor_bottom = 1.0
	_sheet.grow_horizontal = Control.GROW_DIRECTION_BEGIN  # 里头的字再长，也是往左撑，不会伸出屏幕
	_sheet.visible = false
	add_child(_sheet)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", P.SP_S)
	_sheet.add_child(_body)


func is_open() -> bool:
	return _open or studio != null


func toggle() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _toggled_at < 0.25:
		return
	_toggled_at = now
	if _open:
		close()
	else:
		open()


# ---------------------------------------------------------------- 按钮 ----

func _make_button() -> void:
	button = Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = "菜单（Esc）"
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.pressed.connect(toggle)
	add_child(button)
	var g := Icons.Glyph.new("menu", 46.0)
	g.anchor_left = 0.5
	g.anchor_right = 0.5
	g.anchor_top = 0.5
	g.anchor_bottom = 0.5
	g.offset_left = -23
	g.offset_right = 23
	g.offset_top = -23
	g.offset_bottom = 23
	button.add_child(g)
	button.set_meta("glyph", g)
	camera_button = Button.new()
	camera_button.name = "Camera"
	camera_button.focus_mode = Control.FOCUS_NONE
	camera_button.tooltip_text = "留影"
	camera_button.anchor_left = 1.0
	camera_button.anchor_right = 1.0
	camera_button.visible = false
	camera_button.draw.connect(_camera_glyph)
	camera_button.pressed.connect(_open_studio)
	add_child(camera_button)


func _camera_glyph() -> void:
	var c := camera_button
	var p := c.size / 2.0 + Vector2(0, 2)
	c.draw_rect(Rect2(p + Vector2(-20, -13), Vector2(40, 27)), P.INK, false, 3.0, true)
	c.draw_rect(Rect2(p + Vector2(-9, -18), Vector2(18, 5)), P.INK)
	c.draw_circle(p + Vector2(2, 2), 9, Kit.accent, true, -1, true)
	c.draw_arc(p, 8, 0, TAU, 32, P.INK, 2.5, true)
	c.draw_circle(p + Vector2(14, -7), 2.4, P.MEI, true, -1, true)
	if _vista != "":   # 走到取景点跟前了：钮子底下挂一张小签，说这儿叫什么
		var w := P.display().get_string_size(_vista, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x + 28.0
		var r := Rect2(Vector2(c.size.x - w, c.size.y + 12.0), Vector2(w, 40.0))
		c.draw_rect(Rect2(r.position + Vector2(3, 3), r.size), P.SHADE)
		c.draw_rect(r, P.PAPER_HI)
		c.draw_rect(r, P.INK, false, 2.0)
		c.draw_string(P.display(), r.position + Vector2(14, 29), _vista, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION, P.INK)


## 这会儿站的地方有没有取景点
func _sniff_vista() -> void:
	var now := ""
	if main != null and main.world != null and camera_button.visible and main.world.stage3d != null and main.world.stage3d.active():
		var w: Node = main.world
		var me: Node2D = w.me()
		if me != null:
			now = str(Vistas.at(w.scene, me.position).get("n", ""))
	if now != _vista:
		_vista = now
		camera_button.queue_redraw()


func _can_shoot() -> bool:
	return _in_world() and not (main.get("skies") != null and main.skies.is_open()) and not _open and not _sheet.visible and not main.modal.visible and not main.fx.is_busy()


func _open_studio() -> void:
	if studio != null or not _can_shoot():
		return
	studio = PhotoStudio.new()
	studio.main = main
	studio.closed.connect(close_studio)
	add_child(studio)
	_cue("page")


## 翻相册：盖在菜单（或者长卷页）上面，合上还回到那儿
## wall：直接翻到照片墙；逛逛的时候点空格就去那儿
func open_album(wall := false) -> void:
	if album != null or main == null:
		return
	album = AlbumPage.new(main.life, main.content, wall, bool(main.get("offline_preview")))
	album.wanted.connect(func(map: String, season: String) -> void:
		if studio != null and studio.finder != null:
			studio.finder.visit(map, season))
	album.closed.connect(func() -> void:
		album = null
		_nap(false)
		_cue("back"))
	add_child(album)
	_nap(true)
	_cue("page")


## 相册是一整页纸，街景全盖住了：底下的 3D 先停着
func _nap(on: bool) -> void:
	var world: Variant = main.get("world")
	if world != null and is_instance_valid(world):
		world.stage3d.nap("album", on)


func close_studio() -> void:
	if studio != null:
		studio.finish()
		studio.queue_free()
		studio = null


## 按钮用主界面的主题（孔版框），框的留白收小一点；错开的色块是玩家自己的颜色
func _style_button() -> void:
	var ui: Control = main.get("ui") if main != null else null
	if not _themed and ui != null and ui.theme != null:
		_themed = true
		for st in ["normal", "hover", "pressed"]:
			if not ui.theme.has_stylebox(st, "Button"):
				continue
			var sb: StyleBox = ui.theme.get_stylebox(st, "Button").duplicate()
			sb.content_margin_left = 12
			sb.content_margin_right = 12
			sb.content_margin_top = 8
			sb.content_margin_bottom = 8
			button.add_theme_stylebox_override(st, sb)
			camera_button.add_theme_stylebox_override(st, sb)
			_boxes.append(sb)
	if Kit.accent != _tint:
		_tint = Kit.accent
		camera_button.queue_redraw()
		for sb in _boxes:
			if "block" in sb:
				sb.block = _tint
				sb.emit_changed()
		var g: Variant = button.get_meta("glyph")
		if g is Control:
			g.color = Color(_tint, 0.9)
			g.queue_redraw()


func _in_world() -> bool:
	if main == null:
		return false
	var world: Variant = main.get("world")
	var screen: Control = main.get("screen")
	return world != null and is_instance_valid(world) and (screen == null or not screen.visible)


func _process(_delta: float) -> void:
	if main == null:
		return
	_style_button()
	var modal: Control = main.get("modal")
	var page := str(main.get("_page_id"))
	# 弹窗（事件、结算）出来的时候让开；人生长卷那一页整屏都是那张纸，也让开；菜单开着就不用它了
	if studio != null and not _can_shoot():
		close_studio()
	# 定暗号、最后一回（duet/knock_ui.gd）整屏都是那一件事，也让开
	var knocks: Variant = main.get("knocks")
	var keeps: Variant = main.get("keeps")  # 章末挑相片（duet/keep_ui.gd）也是
	var backs: Variant = main.get("backs")  # 画条的那一页（duet/back_ui.gd）也是
	var hushed: bool = knocks != null and (knocks.busy() or knocks.hushed()) or keeps != null and keeps.busy() or backs != null and backs.busy() \
			or main.get("skies") != null and main.skies.is_open()
	button.visible = not is_open() and not (modal != null and modal.visible) and page not in ["scroll", "portraits"] and not hushed \
			and not (main.get("sealed") != null and main.sealed.mode != "")
	var top := BUTTON_TOP_MENU
	if _in_world() and main.get("offline_preview") != true:
		top = main.hud.right_slot_top() if main.get("hud") != null else BUTTON_TOP_WORLD
	var edge := -32.0 - Kit.safe_sides(button).y  # 刘海在右边时让开（和 HUD 的 SIDE 对齐）
	button.offset_left = edge - BUTTON_SIZE.x
	button.offset_right = edge
	button.offset_top = top
	button.offset_bottom = top + BUTTON_SIZE.y
	camera_button.visible = button.visible and _can_shoot()
	if camera_button.visible:
		camera_button.position = button.position - Vector2(BUTTON_SIZE.x + P.SP_S, 0)
		camera_button.size = BUTTON_SIZE
	_sniff_vista()
	if _sheet.visible:
		# 纸的上下边钉在屏幕上：刚建好内容那一帧，自动换行的字还不知道多宽，会把纸撑得老长，之后不会自己缩回来
		_sheet.offset_top = SHEET_MARGIN
		_sheet.offset_bottom = -SHEET_MARGIN


# ---------------------------------------------------------------- 返回键 / Esc ----

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		# 输入框里按 Esc 是不想打字了，不是要菜单
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit and not _open:
			return
		get_viewport().set_input_as_handled()
		_back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()


## 全屏的卡（年代卡、长大的成绩单）盖着的时候，返回键是「看完了」，不是开菜单
func _back() -> void:
	if main != null and main.get("sealed") != null and main.sealed.dismiss():
		_toggled_at = Time.get_ticks_msec() / 1000.0
		return
	if main != null and main.get("gestures") != null and main.gestures.dismiss():
		_toggled_at = Time.get_ticks_msec() / 1000.0
		return
	if main != null and main.get("_page_id") == "portraits":
		_toggled_at = Time.get_ticks_msec() / 1000.0
		main._show_title()
		return
	if not _open and main != null and main.get("modal") != null and main.modal.visible and bool(main.modal.get_meta("browse", false)):
		_toggled_at = Time.get_ticks_msec() / 1000.0
		main._close_modal()
		return
	if main != null and main.get("skies") != null and main.skies.dismiss():
		_toggled_at = Time.get_ticks_msec() / 1000.0
		return
	if studio != null:
		_toggled_at = Time.get_ticks_msec() / 1000.0
		close_studio()
		return
	if album != null:
		_toggled_at = Time.get_ticks_msec() / 1000.0
		album.close()
		return
	var fx: Variant = main.get("fx") if main != null else null
	if not _open and fx != null and fx.is_busy():
		fx.dismiss()
		return
	toggle()


# ---------------------------------------------------------------- 开 / 关 ----

func open() -> void:
	if main == null or is_open():
		return
	_open = true
	_quit_armed = false
	_build()
	var side := Kit.safe_sides(_sheet).y
	_sheet.custom_minimum_size = Vector2(SHEET_W, 0)
	_sheet.offset_left = -SHEET_W - SHEET_MARGIN - side
	_sheet.offset_right = -SHEET_MARGIN - side
	_sheet.offset_top = SHEET_MARGIN
	_sheet.offset_bottom = -SHEET_MARGIN
	_info.anchor_bottom = 1.0
	_info.anchor_right = 1.0
	_info.offset_left = 0
	_info.offset_top = 0
	_info.offset_bottom = 0
	_info.offset_right = _sheet.offset_left - 20.0
	_info.set("inset", Kit.safe_sides(_info).x)
	_fill_info()
	_dim.visible = true
	_info.visible = true
	_info.set("t", 0.0)
	_info.set_process(true)
	_album_tag.visible = _mode() != "page" and _album_tag.fill(main.life)
	_sky_tag.visible = _mode() != "page" and main.get("skies") != null
	_sky_tag.offset_left = 66.0 + Kit.safe_sides(_info).x
	_sky_tag.theme = _sheet.theme
	_album_tag.position = Vector2(66.0 + Kit.safe_sides(_info).x, 250.0)
	if _mode() != "page":
		var me := str(main.get("my_role"))
		_back_art.tone = Kit.accent
		_hid_hud = main.hud.visible
		main.hud.visible = false  # 菜单自己有几岁几点、亲近默契，别叠两层
		_back_art.play("pause", "", [{"role": me, "stage": str(main._stage_shown) if str(main._stage_shown) != "" else "childhood", "pose": "idle", "side": -1, "at": 0.43, "big": 1.06}])
	_sheet.visible = true
	_cue("page")
	# 纸从右边推进来；左边那个人同时走进来（page_back.gd）
	if _tween != null:
		_tween.kill()
	_dim.modulate.a = 0.0
	_sheet.pivot_offset = Vector2(SHEET_W / 2.0, 0)
	_sheet.position.x += SHEET_W * 0.6
	_sheet.rotation = 0.0
	var to_x := _sheet.position.x - SHEET_W * 0.6
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_dim, "modulate:a", 1.0, 0.1)
	_tween.tween_property(_sheet, "position:x", to_x, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_sheet, "rotation", 0.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func close() -> void:
	if not _open:
		return
	_open = false
	_cue("back")
	_show_hud()
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_dim, "modulate:a", 0.0, P.T_FAST)
	_info.visible = false
	_album_tag.visible = false
	_sky_tag.visible = false
	_back_art.stop()
	_tween.tween_property(_sheet, "position:x", _sheet.position.x + SHEET_W * 0.7, P.T_BASE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.chain().tween_callback(_hide_all)


func _show_hud() -> void:
	if _hid_hud:
		_hid_hud = false
		main.hud.visible = true


func _hide_all() -> void:
	_show_hud()
	_dim.visible = false
	_info.visible = false
	_album_tag.visible = false
	_sky_tag.visible = false
	_back_art.stop()
	_sheet.visible = false
	_sheet.rotation = 0.0


## 关菜单、再做一件事（换页、开弹窗）：不等滑出去的动画，免得纸还挂在新页面上
func _then(f: Callable) -> void:
	_open = false
	if _tween != null:
		_tween.kill()
	_hide_all()
	f.call()


func _audio() -> Node:
	return main.get_node_or_null("Audio") if main != null else null


func _cue(name: String) -> void:
	var a := _audio()
	if a != null and a.has_method("cue"):
		if name == "back":
			a.cue("tap", -2.0, 0.84)
		else:
			a.cue(name)


# ---------------------------------------------------------------- 内容 ----

func _mode() -> String:
	if not _in_world():
		return "page"
	if main.get("offline_preview") == true:
		return "preview"
	var net: Variant = main.get("net")
	if main.get("solo_line") == true:
		return "solo"
	return "solo" if net != null and net.has_method("is_local") and net.is_local() else "online"


func _build() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	var mode := _mode()
	(_sheet.get_theme_stylebox("panel") as StyleBox).set("block", Kit.accent)
	var ui: Control = main.get("ui")
	_sheet.theme = ui.theme if ui != null else null

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", P.SP_S)
	_body.add_child(head)
	var title := Kit.label(head, "设置", 64, P.INK)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var keys := Kit.label(head, "Esc / 返回键", P.FS_CAPTION, P.INK_SOFT, HORIZONTAL_ALIGNMENT_RIGHT)
	keys.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Kit.rule(_body, P.INK, 8.0)

	var a := _audio()
	for v in VOLUMES:
		var s := InkSlider.new()
		s.title = v[1]
		s.note = v[2]
		s.value = float(a.volume.get(v[0], 1.0)) if a != null and "volume" in a else 1.0
		s.custom_minimum_size = Vector2(0, ROW_H)
		var bus: String = v[0]
		s.changed.connect(func(val: float, done: bool):
			var au := _audio()
			if au != null and au.has_method("set_volume"):
				au.set_volume(bus, val, done)
			if done and bus != "Music":
				_cue_at(bus))
		if bus == "Music" and SongBook.any():
			# 两套配乐换着听
			s.note = "放着新歌" if SongBook.on else "放着老歌"
			var tune := HBoxContainer.new()
			tune.add_theme_constant_override("separation", P.SP_S)
			_body.add_child(tune)
			tune.add_child(s)
			var swap := _quiet(tune, "换老歌" if SongBook.on else "换新歌", _swap_songs)
			swap.size_flags_horizontal = Control.SIZE_SHRINK_END
			swap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		else:
			_body.add_child(s)

	Stage3D.want_3d()  # 读一下设置
	var vrow := HBoxContainer.new()
	vrow.add_theme_constant_override("separation", P.SP_M)
	_body.add_child(vrow)
	vrow.visible = not main.in_city()      # 城只有实时 3D 这一种
	for v in VIDEO:
		var m: String = v[0]
		var on := Stage3D.mode == m
		# 选中的那个涂成墨色块（原来前头加「● 」，「● 实时 3D」挤成两行，整张纸被撑出屏幕）
		var vb := Kit.button(vrow, str(v[1]), func(): _set_video(m))
		vb.autowrap_mode = TextServer.AUTOWRAP_OFF
		if on:
			Kit.make_primary(vb)
			(vb.get_theme_stylebox("normal") as StyleBox).set("fill", Kit.accent)
			(vb.get_theme_stylebox("normal") as StyleBox).set("ink", P.INK)
		vb.add_theme_font_size_override("font_size", P.FS_BODY)
		vb.alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vnote := "每处地方都是实时 3D；手机吃力会自动降画质"
	if Stage3D.mode == "auto" and Stage3D.auto_off:
		vnote = "这台设备跑 3D 有点卡，先换成了 2D；点「实时 3D」硬开"
	elif Stage3D.phone() and Stage3D.mode != "off":
		var told: String = Stage3D.Heat.words()
		vnote = told if told != "" else ("一直画满帧，手机会热一些" if Stage3D.smooth else "没人动的时候少画几帧，手机凉快")
	var nrow := HBoxContainer.new()
	nrow.add_theme_constant_override("separation", P.SP_S)
	_body.add_child(nrow)
	var note := Kit.label(nrow, vnote, P.FS_CAPTION, P.INK_MID)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# 要紧的时候切几个镜头（world3d/director3d.gd）：看着晕的人能关掉
	if Stage3D.phone() and Stage3D.mode != "off":
		var calm := _quiet(nrow, "换省电" if Stage3D.smooth else "换更顺", func() -> void:
			Stage3D.set_smooth(not Stage3D.smooth)
			_build())
		calm.size_flags_horizontal = Control.SIZE_SHRINK_END
		calm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if Stage3D.mode != "off":
		var film := _quiet(nrow, "关电影镜头" if Director.enabled() else "开电影镜头", func() -> void:
			Director.choose(not Director.enabled())
			_build())
		film.size_flags_horizontal = Control.SIZE_SHRINK_END
		film.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	if mode == "online" or mode == "solo":
		# 不另起「这一世」小标题：两个按钮自己说得清，省下的高度让底下「回大厅 / 退出」那行露出来
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", P.SP_S)
		_body.add_child(row)
		for pair in [["成长账", func(): main.info.show_growth()], ["下一道关", func(): main.info.show_goal_detail()], ["本事", func(): main.info.show_skills()], ["怎么玩", func(): main.show_intro()]]:
			var fn: Callable = pair[1]
			var b := Kit.button(row, pair[0], func(): _then(fn))
			b.alignment = HORIZONTAL_ALIGNMENT_CENTER
			# 四块排一行：字小一号、不折行，不然「下一道关」折成两行，底下「回大厅」那行被挤出屏幕
			b.autowrap_mode = TextServer.AUTOWRAP_OFF
			b.add_theme_font_size_override("font_size", P.FS_LABEL)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			for st in ["normal", "hover", "pressed", "hover_pressed"]:
				var sb: StyleBox = b.get_theme_stylebox(st).duplicate()
				sb.content_margin_left = 14.0
				sb.content_margin_right = 14.0
				b.add_theme_stylebox_override(st, sb)

	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(fill)

	var go := Button.new()
	go.text = "接着过" if mode != "page" else "回去"
	go.focus_mode = Control.FOCUS_NONE
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.pressed.connect(close)
	Kit.make_primary(go)
	_body.add_child(go)

	var leave := HBoxContainer.new()
	leave.alignment = BoxContainer.ALIGNMENT_CENTER
	leave.add_theme_constant_override("separation", P.SP_L)
	_body.add_child(leave)
	if mode == "online" or mode == "solo":
		_quiet(leave, "回大厅", func(): _then(main.leave_to_lobby))
	if mode != "page" or str(main.get("_page_id")) != "title":
		_quiet(leave, "回标题", func(): _then(main._show_title))
	if not OS.has_feature("web"):
		var q := _quiet(leave, "退出游戏", Callable())
		q.pressed.connect(func():
			if _quit_armed:
				main.get_tree().quit()
				return
			_quit_armed = true
			q.text = "再点一下退出"
			q.add_theme_color_override("font_color", P.MEI))
	if mode == "online":
		Kit.label(_body, (BUSY if _busy() else "离开以后，影子替你照常过") + "；回大厅点这条人生线就接上", P.FS_CAPTION, P.INK_MID, HORIZONTAL_ALIGNMENT_CENTER)
	elif mode == "solo":
		var local: bool = main.get("net") != null and main.net.has_method("is_local") and main.net.is_local()
		var where := BUSY if _busy() else ("存档在这台手机里" if main.in_city() else "存档在这个浏览器里" if local else "你不在的时候日子停着等你")
		Kit.label(_body, where + "；回大厅点这条人生线就接上", P.FS_CAPTION, P.INK_MID, HORIZONTAL_ALIGNMENT_CENTER)


## 日子停着、手上正做着一样
func _busy() -> bool:
	var h: Variant = main.get("hobby")
	return h is Object and h.has_method("on") and h.on() and not h._me().is_empty()


func _swap_songs() -> void:
	SongBook.choose(not SongBook.on)
	var a := _audio()
	if a != null and a.has_method("reload_songs"):
		a.reload_songs()
	_build()


func _set_video(m: String) -> void:
	Stage3D.set_mode(m)
	Title3D.forget_slow()  # 标题页量出来太卡记下的那一笔也清掉：再给一次机会
	var w: Variant = main.get("world")
	if w != null and is_instance_valid(w) and w.has_method("reapply_3d"):
		w.reapply_3d()
	_build()


func _quiet(parent: Container, text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	Kit.make_quiet(b)
	b.add_theme_font_size_override("font_size", P.FS_LABEL + 2)
	b.set_meta("sfx", "back")
	if on_press.is_valid():
		b.pressed.connect(on_press)
	parent.add_child(b)
	return b


## 松手时放一声那条总线上的声音，听听现在多响
func _cue_at(bus: String) -> void:
	var a := _audio()
	if a == null:
		return
	if bus == "Sfx":
		a.cue("tap")
	elif bus == "Ambience":
		a.cue("toast")


func _fill_info() -> void:
	var mode := _mode()
	var d := {}
	if mode == "page":
		pass  # 标题、大厅这些页自己有标志和字，左边只压暗，不再叠一套
	else:
		var names: Dictionary = main.get("names")
		var me := str(main.get("my_role"))
		var other := "mei" if me == "qing" else "qing"
		var hud: Variant = main.get("hud")
		var when := str(hud.time_label) if hud != null else ""
		var minute := float(hud.minute) if hud != null else 390.0
		var bond: Dictionary = hud.bond if hud != null else {}
		var near := clampf(float(bond.get("close", 0)) / 100.0, 0.0, 1.0)
		d = {
			"title": "%s · %s" % [str(names.get(me, P.ROLE_NAME.get(me, ""))), str(names.get(other, P.ROLE_NAME.get(other, "")))],
			"line": ("%s · %s" % [when, P.clock(minute)]) if when != "" else P.clock(minute),
			"close": int(bond.get("close", 0)),
			"sync": int(bond.get("sync", 0)),
			"bond": ("亲近 %d · 默契 %d" % [int(bond.get("close", 0)), int(bond.get("sync", 0))]) if not bond.is_empty() else "",
			"note": "钟不会自己走：你不点，这一段就一直等着你。" if mode != "preview" else "这会儿没联网，只是在河畔里逛逛。",
			# 亲近越多，两个圆叠得越多（和 HUD 对门那张牌上的两个圆一个意思）
			"gap": lerpf(1.7, 0.55, near),
			"me": me,
		}
	_info.set("data", d)
	_info.queue_redraw()


# ---------------------------------------------------------------- 画 ----

## 菜单底下接点击的那一层；褪色是 page_back.gd 的 "pause" 画的，从标题、大厅进来的（没有那张版面）自己盖一层薄纸
class _Dim extends ColorRect:
	const P := preload("res://scripts/ui/palette.gd")

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		color = Color(P.PAPER, 0.35)


## 左边贴着的一张相片：最近留下的那张，底下写「相册 · 几张」
class AlbumTag extends Button:
	const P := preload("res://scripts/ui/palette.gd")
	const Kit := preload("res://scripts/ui/kit.gd")
	const Paper := preload("res://scripts/ui/paper.gd")
	const DayAlbum := preload("res://scripts/ui/day_album.gd")
	const SnapAlbum := preload("res://scripts/ui/snap_album.gd")
	var tex: Texture2D
	var count := 0

	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		size = Vector2(396, 286)
		custom_minimum_size = size
		pivot_offset = size / 2.0
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		Kit.lively(self)

	func fill(life: Dictionary) -> bool:
		var all := DayAlbum.list(life)
		var own := SnapAlbum.of_life(DayAlbum.line, int(life.get("life", 1)))
		count = all.size() + own.size()
		if count == 0:
			return false
		if not own.is_empty():   # 自己拍的好看些，摆在最上头
			tex = SnapAlbum.texture(own[-1])
			accessibility_name = "相册，%d 张" % count
			queue_redraw()
			return tex != null
		all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.turn) < int(b.turn))
		tex = DayAlbum.texture(life, all[-1])
		accessibility_name = "相册，%d 张" % count
		queue_redraw()
		return tex != null

	func _draw() -> void:
		var ci := get_canvas_item()
		var r := Rect2(-180, -130, 360, 260)
		# 底下还压着两张
		for i in range(mini(count, 3) - 1, -1, -1):
			draw_set_transform(size / 2.0, deg_to_rad([-2.2, 3.0, -6.0][i]))
			Paper.sheet(ci, r, P.PAPER_HI, P.INK, Color(P.INK, 0.2), Vector2(5, 7), 2.6, 3.0)
		var pic := Rect2(r.position + Vector2(12, 12), Vector2(336, 189))
		draw_texture_rect(tex, pic, false)
		draw_rect(pic, Color(P.INK, 0.8), false, 1.6)
		draw_string(P.display(), Vector2(pic.position.x + 2.0, r.end.y - 18.0), "相册 · %d 张" % count, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, P.INK)
		Paper.tape(self, Vector2(0, r.position.y + 2.0), 96.0, Transform2D(deg_to_rad(-2.2), size / 2.0))
		draw_set_transform(Vector2.ZERO)


## 左边那一半：两个圆、名字、几岁几点、一句话。都印在压暗的墨上，纸色的字
class _Info extends Control:
	const P := preload("res://scripts/ui/palette.gd")
	const Kit := preload("res://scripts/ui/kit.gd")
	const Paper := preload("res://scripts/ui/paper.gd")
	var data: Dictionary = {}
	var inset := 0.0
	var t := 9.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()
		if t > 1.0:
			set_process(false)

	func _in(delay: float) -> float:
		return 1.0 - pow(1.0 - clampf((t - delay) / 0.2, 0.0, 1.0), 3.0)

	func _draw() -> void:
		if data.is_empty():
			return
		var left := 70.0 + inset
		var ci := get_canvas_item()
		var f := P.serif()
		var fs := 104
		var head := "歇一会儿"
		var hw := f.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		Paper.marker(ci, Rect2(left, 168.0, hw * _in(0.12), 22.0), Kit.accent, 1.0)
		draw_string(f, Vector2(left, 178.0), head, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P.INK)
		# 底下一张纸：名字、几岁几点、亲近和默契
		var y := size.y - 330.0
		y = _slip(left, y, str(data.get("title", "")), 52, _in(0.10))
		y = _slip(left, y, str(data.get("line", "")), 32, _in(0.15))
		if data.has("close"):
			var x := left + 4.0
			for pair in [["亲近", int(data.close)], ["默契", int(data.sync)]]:
				var num := str(pair[1])
				draw_string(P.display(), Vector2(x, y + 58.0), pair[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 32, P.INK_MID)
				draw_string(P.num(), Vector2(x + 78.0, y + 62.0), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 68, P.INK)
				x += 78.0 + P.num().get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 68).x + 44.0
			y += 84.0
		if str(data.get("note", "")) != "":
			_slip(left, y, str(data.note), 26, _in(0.25))

	## 白纸条上一行字；返回下一条该从哪儿起
	func _slip(x: float, y: float, s: String, fs: int, k: float) -> float:
		if s == "":
			return y
		var f: Font = P.face(fs) if fs > 30 else P.font()
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var h := fs * 1.5
		x -= (1.0 - k) * 60.0
		Paper.sheet(get_canvas_item(), Rect2(x, y, w + fs * 1.1, h), Color(P.PAPER_HI, k), Color(P.INK, k), Color(0, 0, 0, 0), Vector2.ZERO, 2.6)
		draw_string(f, Vector2(x + fs * 0.55, y + h * 0.5 + (f.get_ascent(fs) - f.get_descent(fs)) * 0.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(P.INK, k))
		return y + h + 10.0


## 一条音量：左边名字和一行小字，中间一把尺（十一道刻度，拖过的地方印我的颜色），右边数
class InkSlider extends Control:
	const P := preload("res://scripts/ui/palette.gd")
	const Kit := preload("res://scripts/ui/kit.gd")
	const Paper := preload("res://scripts/ui/paper.gd")
	signal changed(value: float, done: bool)
	var title := ""
	var note := ""
	var value := 1.0
	var _drag := false
	const LABEL_W := 196.0
	const VALUE_W := 84.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _track() -> Rect2:
		var x0 := LABEL_W + 16.0
		return Rect2(x0, size.y * 0.5 - 8.0, maxf(size.x - x0 - VALUE_W - 28.0, 40.0), 16.0)

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_drag = true
				_set_from(mb.position.x, false)
			elif _drag:
				_drag = false
				_set_from(mb.position.x, true)
			accept_event()
		var mm := event as InputEventMouseMotion
		if mm != null and _drag:
			_set_from(mm.position.x, false)
			accept_event()

	func _set_from(x: float, done: bool) -> void:
		var t := _track()
		var v := clampf((x - t.position.x) / t.size.x, 0.0, 1.0)
		v = roundf(v * 20.0) / 20.0  # 五格一档，拖到头一定是 0 和 100
		var moved := not is_equal_approx(v, value)
		value = v
		if moved or done:
			changed.emit(value, done)
		queue_redraw()

	func _draw() -> void:
		var f := P.font()
		var mid := size.y * 0.5
		draw_string(P.display(), Vector2(0, mid - 4.0), title, HORIZONTAL_ALIGNMENT_LEFT, LABEL_W, 40, P.INK)
		draw_string(f, Vector2(0, mid + 30.0), note, HORIZONTAL_ALIGNMENT_LEFT, LABEL_W, P.FS_CAPTION, P.INK_MID)
		# 十格，拖过的印我的颜色，一格比一格高；把手是一片白纸
		var t := _track()
		var y := t.end.y + 14.0
		var ci := get_canvas_item()
		var step := t.size.x / 10.0
		var kx := t.position.x + t.size.x * value
		for i in 10:
			var h := 16.0 + i * 2.8
			var r := Rect2(t.position.x + i * step, y - h, step - 5.0, h)
			Paper.slab(ci, r, P.PAPER_DARK)
			var part := clampf((kx - r.position.x) / step, 0.0, 1.0)
			if part > 0.0:
				Paper.slab(ci, Rect2(r.position, Vector2(r.size.x * part, h)), Kit.accent)
		Paper.sheet(ci, Rect2(kx - 10.0, y - 50.0, 20.0, 58.0), P.PAPER_HI, P.INK, P.SHADE, Vector2(2, 3), 3.0)
		# 数：拖到底写「关」
		var s := "关" if value <= 0.0 else str(int(roundf(value * 100.0)))
		var nf: Font = P.display() if value <= 0.0 else P.num()
		var sw := nf.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x
		draw_string(nf, Vector2(size.x - sw, mid + 20.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 50, P.INK if value > 0.0 else P.MEI)
