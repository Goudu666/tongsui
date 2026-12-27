extends RefCounted
## 一生走完以后的两页：人生长卷（整屏一张纸，先照着结局曲放一遍，再拖着看）和「一生」那一页（小结、再来一世、留给河畔里），外加把纸存成图。
## 纸本身是别的脚本画的：长卷 life_scroll.gd，回放 life_replay.gd，「一生」life_summary.gd，再来一世和老物件 legacy_ui.gd。这里只管摆页面和按钮。
## 部件用 main.gd 的 _label / _quiet / _columns……，所以拿着 main（m）。照 legacy_ui.gd 的老办法：EndingPages.new(self)。
## 正在放的回放挂在 main.scroll_replay 上（声音那边 audio/main_observer.gd 看着它对拍子），所以那个变量留在 main.gd。
##
## main.gd 在这几处调进来：
##   _on_snapshot          → show_ending（快照说这一世走完了）
##   system_menu / 照相馆  → save_picture（把一张自己画的纸存进相册）

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const LifeScroll := preload("res://scripts/ui/life_scroll.gd")
const LifeReplay := preload("res://scripts/ui/life_replay.gd")
const LifeSummary := preload("res://scripts/ui/life_summary.gd")
const KeepWall := preload("res://scripts/duet/keep_wall.gd")
const SecretCard := preload("res://scripts/ui/secret_card.gd")
const Farewell := preload("res://scripts/ui/folk_farewell.gd")

var m: Node  ## main.gd
var _scroll_saving := false  ## 长卷 / 一生那张纸正在存图，再点不重来


func _init(main: Node) -> void:
	m = main


## 一生走完：先看长卷，再翻到「一生」那一页。已经翻过去了就留在那页（再来一世的票变了会重画它）
func show_ending() -> void:
	if m._page_id in ["scroll", "keeps"]:
		return
	if m._page_id == "ending" or not _has_scroll():
		show_ending_page()
	else:
		_show_scroll(true)


## 长卷要有关口才画得出来（很旧的存档、只拿到半截日志的时候没有）
func _has_scroll() -> bool:
	for e in m.life.get("log", []):
		if e is Dictionary and str(e.get("kind", "")) == "milestone":
			return true
	return false


## 人生长卷：整屏只有这一张纸，手指拖着看（ui/life_scroll.gd）。
## replay：一生刚走完的那一回，先盖上一层从头放一遍（ui/life_replay.gd），放完或点掉才是这张能拖的纸
func _show_scroll(replay := false) -> void:
	m._leave_world()
	m._show_screen("scroll", false)
	_scroll_saving = false
	var sides := Kit.safe_sides(m.screen)
	var view := LifeScroll.view(m.life, m.content, m.names, LifeScroll.HEIGHT, not replay)
	# 纸和底栏当一组，对着屏幕的竖向正中摆：1080 高时和原来一样，更高的屏（平板）上下的白平分
	view.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	view.offset_left = sides.x
	view.offset_right = -sides.y
	view.offset_top = -500.0
	view.offset_bottom = -500.0 + LifeScroll.HEIGHT
	m.screen.add_child(view)
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	bar.offset_left = sides.x + 70.0
	bar.offset_right = -sides.y - 70.0
	bar.offset_top = 404.0
	bar.offset_bottom = 504.0
	bar.add_theme_constant_override("separation", 26)
	bar.alignment = BoxContainer.ALIGNMENT_END
	m.screen.add_child(bar)
	var hint: Label = m._label(bar, "拖着看。两条线并成一条的地方，是你们走了同一条路。" if view.get_meta("scroll").model.slips.is_empty() else "拖着看。", 30, P.INK_SOFT)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	if not LifeScroll.DayAlbum.list(m.life).is_empty() or not LifeScroll.SnapAlbum.of_life(LifeScroll.DayAlbum.line, int(m.life.get("life", 1))).is_empty():
		m._quiet(bar, "翻相册", m.sysmenu.open_album.bind(false))
	m._quiet(bar, "再放一遍", func(): _play_scroll(view))
	var paper: LifeScroll = view.get_meta("scroll")
	m._quiet(bar, "存成一张图", _save_scroll.bind(paper, false))
	if not paper.model.slips.is_empty():
		m._quiet(bar, "连那两行字一起存", _save_scroll.bind(paper, true))  # 写给对方的话，印不印到图上由人挑
	for b in bar.get_children():
		if b is Button:
			b.autowrap_mode = TextServer.AUTOWRAP_OFF  # 「存成一张图」折成两行就比旁边的高一头
	m._primary(bar, "往下看", show_keeps).autowrap_mode = TextServer.AUTOWRAP_OFF
	if replay:
		_play_scroll(view)


## 各自留下的那几天（duet/keep_wall.gd，docs/KEEP.md）：先补最后这一章，再一张一张翻开。一天也没摆出来过的（很旧的存档）直接往下
func show_keeps() -> void:
	m._leave_world()
	m.keeps.on_life(m.life)
	if m.keeps.list.is_empty():
		show_ending_page()
		return
	m._show_screen("keeps", false)
	var wall := KeepWall.new(str(m.my_role), str(m.names.get(m._other(), "TA")))
	wall.titles = m.guide.chapters().map(func(c: Dictionary) -> String: return str(c.get("title", "")))
	wall.photo = func(d: Dictionary) -> Variant: return m.keeps.photos([d])[0]
	wall.art = m.keeps.chapter_art
	wall.cue.connect(func(cue_name: String, db: float) -> void: m.juice.cue(cue_name, db))
	wall.fill.connect(func(ch: int) -> void: m.keeps.ask(ch))
	m.screen.add_child(wall)
	var bar := KeepsBar.new()
	bar.wall = wall
	m.screen.add_child(bar)
	var go: Button = m._primary(bar, "往下看", show_ending_page)
	go.size_flags_horizontal = Control.SIZE_SHRINK_END
	go.autowrap_mode = TextServer.AUTOWRAP_OFF
	m.keeps.on_wall(wall)


## 墙底下那一行：翻完了才说那句话
class KeepsBar extends HBoxContainer:
	var wall: KeepWall
	var _say: Label

	func _ready() -> void:
		var sides := Kit.safe_sides(self)
		set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		offset_left = sides.x + 74.0
		offset_right = -sides.y - 74.0
		offset_top = -118.0
		offset_bottom = -24.0
		_say = Kit.label(self, "", P.FS_BODY, P.INK)
		_say.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_say.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		move_child(_say, 0)

	func _process(_delta: float) -> void:
		_say.text = wall.words() if wall.done() else ""


## 一生回放：盖在长卷页上面放。放完了被点掉、或者中途跳过，下面那张纸停在回放说的地方
func _play_scroll(view: ScrollContainer) -> void:
	if (is_instance_valid(m.scroll_replay) and not m.scroll_replay.is_queued_for_deletion()) or m._page_id != "scroll":
		return
	var rp := LifeReplay.new()
	rp.setup(m.life, m.content, m.names, Kit.safe_sides(m.screen))
	rp.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.screen.add_child(rp)
	m.scroll_replay = rp
	rp.closed.connect(func(at: float):
		m.scroll_replay = null
		if is_instance_valid(view):
			view.scroll_horizontal = int(at))


## 把整张长卷存进相册
func _save_scroll(scroll: LifeScroll, words: bool) -> void:
	scroll.with_words = words
	save_picture(scroll, "长卷", "scroll")


## 把一张自己画的纸（长卷、一生那张）存进相册。桌面版相册写不进去就放游戏自己的目录；
## 手机上那是玩家翻不到的私有目录，不算存好，直说没存进去。page 是存的时候在哪一页：存完人已经翻走了就不吭声
func save_picture(paper: Control, what: String, page: String, notify := Callable()) -> void:
	if _scroll_saving:
		return
	_scroll_saving = true
	var say: Callable = notify if notify.is_valid() else m._toast
	say.call("正在存……")
	await m.get_tree().process_frame
	await m.get_tree().process_frame
	if not is_instance_valid(paper) or not paper.is_inside_tree():
		_scroll_saving = false
		return
	var name := "同岁_%s_%s.png" % [what, Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_")]
	if OS.has_feature("web"):
		# 网页上没有相册（get_system_dir 给的是「.」，存进去玩家也拿不到）：先存进浏览器里的 user://，再交给浏览器下载
		var tmp := "user://" + name
		var web_err: Error = await paper.save_png(tmp)
		var bytes := FileAccess.get_file_as_bytes(tmp) if web_err == OK else PackedByteArray()
		var ud := DirAccess.open("user://")
		if ud != null:
			ud.remove(name)
		if not bytes.is_empty():
			JavaScriptBridge.download_buffer(bytes, name, "image/png")
		_scroll_saving = false
		if m._page_id == page and say.is_valid():
			say.call("「%s」交给浏览器下载了：%s" % [what, name] if not bytes.is_empty() else "没能存下来，截个屏吧。")
		return
	var err := ERR_CANT_CREATE
	var path := ""
	var pictures := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	# 没有相册：空串，或者给个「.」这样的相对路径（存进去的地方玩家找不着），都不往那儿存
	if pictures != "" and pictures.is_absolute_path():
		var dir := pictures.path_join("同岁")
		if DirAccess.make_dir_recursive_absolute(dir) == OK:
			path = dir.path_join(name)
			err = await paper.save_png(path)
	if err != OK and not OS.has_feature("mobile"):
		err = await paper.save_png("user://" + name)
		path = ProjectSettings.globalize_path("user://" + name)
	_scroll_saving = false
	if m._page_id == page and say.is_valid():
		say.call("「%s」存好了：%s" % [what, path] if err == OK else "没能存进相册，截个屏吧。")


func show_ending_page() -> void:
	m._leave_world()
	m._show_screen("ending")
	m.page_back.play("plain")
	_scroll_saving = false  # 上一页没存完就被换掉了（纸跟着收走，那次存图不会再回来）：别让它一直占着
	# 最上面是「一生」那张纸（ui/life_summary.gd）：一起走到的结局、两个人各自的一生、两个人之间
	var paper := LifeSummary.new()
	paper.name = "LifeSummary"
	paper.setup(m.life, m.content, m.names, m.body.custom_minimum_size.x)
	m.body.add_child(paper)
	var tools := HBoxContainer.new()
	tools.alignment = BoxContainer.ALIGNMENT_END
	tools.add_theme_constant_override("separation", 40)
	m.body.add_child(tools)
	if _has_scroll():
		var again_scroll: Button = m._quiet(tools, "再看一眼长卷", _show_scroll)
		again_scroll.size_flags_horizontal = Control.SIZE_SHRINK_END
		again_scroll.autowrap_mode = TextServer.AUTOWRAP_OFF  # Kit.button 默认会折行，缩在一排里宽度就成了 0
	var save: Button = m._quiet(tools, "存成一张图", func(): save_picture(paper, "一生", "ending"))
	save.size_flags_horizontal = Control.SIZE_SHRINK_END
	save.autowrap_mode = TextServer.AUTOWRAP_OFF
	# 两个人各瞒过什么：不印在能存成图的那张纸上，只在这一页看
	SecretCard.add(m.body, m.life, m.names, m.my_role)
	# 处过的街坊朋友，来送的、先走的（ui/folk_farewell.gd）
	Farewell.add(m.body, m.life, m.content, m.my_role)
	# 纸底下：左边是再来一世（街坊记住的事、头一回走到、差一点、两个圆），右边是各自留给河畔里的老物件。
	# 共同回忆已经串在纸上了（ui/life_summary.gd 的页脚），这里不再列一遍
	var cols: Array = m._columns(m.body, 1.0, 1.1)
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	# 服务器支持的话，再来一世；那样「回到标题」退成小字
	if m.legacy.again(left):
		m._quiet(left, "回到标题", m._show_title)
	else:
		m._primary(left, "回到标题", m._show_title)
	m.legacy.left_behind(right)
	m.sealed.ending_button(left)
	# 右栏底下空着的地方：这一世的相册，点开一章一页
	var tag: Button = m.sysmenu.AlbumTag.new()
	if tag.fill(m.life):
		tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tag.pressed.connect(m.sysmenu.open_album.bind(false))
		m._gap(right, 20)
		right.add_child(tag)
	else:
		tag.free()
