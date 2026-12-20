extends Node
## 《同岁》入口：界面流程 + 联机消息分发。
##   标题 → 联机大厅（创建/输入配对码）→ 抽卡（家庭、天赋、属性）→ 河畔里（实时走动）→ 一生
## 另有「先逛逛」：不联网，只能走动，用来调地图和美术。
## 界面全部用代码搭（M0），层级：
##   背景纸张（CanvasLayer -10）→ 世界（Node2D + Camera2D）→ UI（CanvasLayer 1：screen / hud / modal / toast）
## 横屏：设计稿 1920×1080，高固定、宽随手机变长（见 Kit.BASE）。菜单页用 _columns() 分左右两栏；
## 河畔里的 HUD 是「对门」构图（ui/hud.gd）；弹窗用 _open_modal(宽度)，选项用 _options() 并排。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const GestureTray := preload("res://scripts/ui/gesture_tray.gd")
const PromiseUi := preload("res://scripts/ui/promise_ui.gd")
const PromiseCard := preload("res://scripts/ui/promise_card.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Fx := preload("res://scripts/ui/fx.gd")
const TitleArt := preload("res://scripts/ui/title_art.gd")
const Resonance := preload("res://scripts/ui/resonance.gd")
const GoalPanel := preload("res://scripts/ui/goal_panel.gd")
const GoalRow := preload("res://scripts/ui/goal_row.gd")
const LifeTime := preload("res://scripts/ui/life_time.gd")
const LifeScroll := preload("res://scripts/ui/life_scroll.gd")
const LifeReplay := preload("res://scripts/ui/life_replay.gd")
const LifeSummary := preload("res://scripts/ui/life_summary.gd")
const NetClient := preload("res://scripts/net/lifeline_client.gd")
const WorldView := preload("res://scripts/world/world_view.gd")
const ServerConfig := preload("res://scripts/net/config.gd")
const ServerSettings := preload("res://scripts/ui/server_settings.gd")
const ContentStore := preload("res://scripts/net/content_store.gd")
const DuetUI := preload("res://scripts/duet/duet_ui.gd")
const TandemUI := preload("res://scripts/duet/tandem_ui.gd")
const LetterCard := preload("res://scripts/ui/letter_card.gd")
const LegacyUI := preload("res://scripts/ui/legacy_ui.gd")
const Guide := preload("res://scripts/ui/guide.gd")
const DayCard := preload("res://scripts/ui/day_card.gd")
const AfterCard := preload("res://scripts/ui/after_card.gd")
const Money := preload("res://scripts/ui/money.gd")
const WishCard := preload("res://scripts/ui/wish_card.gd")
const Juice := preload("res://scripts/ui/juice.gd")
const StatStrip := preload("res://scripts/ui/stat_strip.gd")
const Reveal := preload("res://scripts/ui/reveal.gd")
const Pull := preload("res://scripts/duet/pull_text.gd")
const Icons := preload("res://scripts/ui/icons.gd")
const Era := preload("res://scripts/ui/era.gd")
const PuppetBill := preload("res://scripts/ui/puppet_bill.gd")
const PathRuler := preload("res://scripts/ui/path_ruler.gd")
const SystemMenu := preload("res://scripts/ui/system_menu.gd")
const Speech := preload("res://scripts/ui/speech.gd")

var content: Dictionary = {}
var events_by_id: Dictionary = {}
var families: Dictionary = {}
var talents: Dictionary = {}

var ui: Control
var fx: Fx               ## 转场（网点"印出来"、长大的过场卡）
var screen: Control      ## 全屏菜单页
var body: VBoxContainer  ## screen 里的内容（标题页没有）
var hud: Hud
var gestures: GestureTray
var promises: PromiseUi  ## 拉钩：纸带底下的小签和那几张卡（ui/promise_ui.gd）
var goal_panel: GoalPanel  ## 下一个人生关口（HUD 里日历牌下面那条纸带，点开看全部的线）
var action_btn: Button
var action_title: Label    ## 行动按钮上的大字：做什么
var action_sub: Label      ## 下面一行小字：多久、多少钱、搭不搭伴
var action_glyph: Control  ## 行动按钮右头那颗圆（ui/icons.gd 的 Glyph）：能按是玩家的颜色，灰着是空圈
var slot_btn: Button       ## 行动按钮左边的「就这么过」：这一段不做正经事
var slot_title: Label
var slot_sub: Label
var fill_btn: Button       ## 行动按钮左边的「做到 12:00」：这件事一直做到这一段完（不按它就是做一回、当场看结果）
var menu_box: HBoxContainer  ## 行动按钮上头一排小牌子：这个点位的菜单（茶社里听一段 / 上台 / 跑堂），点一块，大按钮换成那件事
var _menu_pick: Dictionary = {}  ## spot id -> 菜单上点中的那件事的 id（这一段里记着；换了段就回到头一件）
var _menu_sig := ""          ## 现在摆着的那排牌子是哪个点位、哪几件、点中哪件：一样就不重摆
var _puppet_recent: Array = []
var _menu_slot := -1
var menu_always := false     ## 截图、单测用：不联网也摆菜单（tools/shots/menu.gd）
var fill_title: Label
var fill_sub: Label
var day_card: Control = null  ## 一天收工的小结卡正开着（爽感层 juice.gd 看它：开着的时候不飘字）
## 小结卡开着时到的事件：等卡合上再弹。服务器收完一天、下一跳（0.1 秒后）就发第二天一早的关口 / 主线，
## 原来直接把小结卡盖掉，一天的账一闪就没了
var _held_event: Dictionary = {}
var _online_gen := 0            ## 第几回进联机页：慢网下来回点，旧的那回连上了就别再动页面
var _roll_sig := ""             ## 投胎页上我这张出生证上回画成什么样：只有它变了才把页脚滚进来
var _held_logs: Array = []      ## 日结卡开着时到的结果（关口揭晓、自己那件事的结果），关了卡一条条补上
var _replaying := false
var _did_seen := {}        ## 每个人看过的最后一条 did（服务器当场结算的那一件）的序号
var _say_seen := -1        ## 对门说的话看到第几句了（WORLD actors[对门].say.n）；-1 是刚进来还没看过
var _say := {}             ## 对门正说着的那一句 { text, until: 留到几时（毫秒） }；一个人过才有（ui/speech.gd）
var _clock_from := -1.0    ## 钟正在从几点拨到几点（做完一回，钟在眼前走过去）
var _clock_to := -1.0
var _clock_t := 0.0
var _action_dim: Variant = null  ## 行动按钮上的字现在是不是灰的（null：还没设过）
var modal: ColorRect
var modal_card: PanelContainer
var modal_scroll: ScrollContainer  ## 弹窗比屏幕高时，卡片里面滚
var modal_body: VBoxContainer
var toast: PanelContainer
var toast_label: Label
var _toast_tween: Tween
var _toast_box := Vector2.ZERO  ## 提示条这一回的大小
var _toast_over := false        ## 提示条是不是贴在顶上（开着弹窗）
var _toast_drop := 0.0
var _modal_tween: Tween
var _page_id := ""       ## 现在是哪一页；换页时才播转场
var _scroll_saving := false  ## 长卷 / 一生那张纸正在存图，再点不重来
var scroll_replay: Control   ## 正盖在长卷页上放的一生回放（ui/life_replay.gd）；没在放是 null。声音那边看着它对拍子
var _stage_shown := ""   ## 河畔里现在显示的人生阶段
var _era_queue: Array = []  ## 新的一天开头来的年代大事（log kind "era"），等弹窗都关了再弹年代卡（ui/era.gd）
var _era_wait := 0.0     ## 条件都齐了以后再等这么久：几条连着来的、长大的墨卡，先让它们到齐
var banner: Label        ## 顶部「连接断了，正在重连」
var lobby_list: VBoxContainer  ## 大厅里「继续」的人生线列表
var _lobby_solo := false       ## 这一页列的是一个人过的线（不是就列两个人的）
var solo_line := false         ## 现在这条人生线是一个人过的（快照里的 solo）：回大厅回到一个人过那页

var world: WorldView
var net: NetClient
var names: Dictionary = {"qing": "青", "mei": "梅"}
var my_role := "qing"
var life: Dictionary = {}
var last_world: Dictionary = {}
var offline_preview := false
var duet: DuetUI  ## 「接话」的界面：搭上了 / 回话（见 docs/DUET.md）
var tandem: TandemUI  ## 「一二三」的界面：一人一头、数到三、等（见 docs/DUET.md 第六节）
var legacy: LegacyUI  ## 传承的界面：投胎页的老物件、结局页的再来一世（见 docs/LEGACY.md）
var guide: Guide  ## 开局引导：章首卡、主线路标、头几天的小纸条（ui/guide.gd）
var juice: Juice  ## 爽感层：做完一件事的飘字、搭伴的印、成长账（ui/juice.gd）
var stat_strip: StatStrip  ## HUD 左边四个圆表底下的成长账：体魄 / 心智 / 魅力（点开看成长曲线）
var sysmenu: SystemMenu  ## 菜单：右上角的小按钮 / 返回键 / Esc（音量、回大厅、回标题、退出，ui/system_menu.gd）
var _preview_minute := 390.0
const PAGE_WIDTH := 1560.0    ## 菜单页内容最宽这么多，再宽就居中（两栏）
const COLUMN_WIDTH := 1040.0  ## 只有一栏的页面
const MODAL_WIDTH := 1040.0   ## 普通弹窗
const MODAL_WIDE := 1500.0    ## 选项并排、左右分栏的弹窗
const ACTION_SIZE := Vector2(600, 120)
const SLOT_SIZE := Vector2(264, 120)
const FILL_SIZE := Vector2(264, 120)
const DOCK_GAP := 20.0      ## 行动按钮和两个次要按钮之间
const DOCK_BOTTOM := 36.0   ## 离屏幕下沿
const MENU_H := 68.0       ## 点位菜单那排小牌子的高
const MENU_WIDTH := 1300.0 ## 那排牌子最宽摆这么多（靠右对齐，从行动按钮右边往左排）
const CLOCK_SWEEP := 0.9  ## 做完一回，钟拨过去要几秒
const TOAST_ANCHOR := 0.72  ## 提示条平时在屏高这么多的地方；开着弹窗时贴到顶上


func _ready() -> void:
	duet = DuetUI.new(self)
	tandem = TandemUI.new(self)
	legacy = LegacyUI.new(self)
	_load_content()
	_build_layers()
	sysmenu = SystemMenu.new()
	sysmenu.main = self
	add_child(sysmenu)
	_show_title()


func _load_content() -> void:
	_apply_content(ContentStore.load_bundled())


## 换一份内容：开机时用安装包里带的；联机后服务器的内容不一样，就换成服务器下发的那一版
func _apply_content(c: Dictionary) -> void:
	if c.is_empty():
		return
	content = c
	events_by_id.clear()
	families.clear()
	talents.clear()
	for ev in content.events:
		events_by_id[ev.id] = ev
	# 主线（content/story.yaml）：七章，每章三件一定会发生的事。和随机的事走同一套弹窗
	for ev in _dict(content.get("story")).get("events", []):
		events_by_id[ev.id] = ev
	for f in content.families:
		families[f.id] = f
	for t in content.talents:
		talents[t.id] = t
	if net != null:
		net.content_version = ContentStore.version_of(content)
	if world != null and not offline_preview:
		_leave_world()  # 地图和行动表可能也变了：下一个快照到了按新内容重建


func _other() -> String:
	return "mei" if my_role == "qing" else "qing"


# ======================================================================
# 层级与小部件
# ======================================================================

func _build_layers() -> void:
	var bg := CanvasLayer.new()
	bg.layer = -10
	add_child(bg)
	var paper := ColorRect.new()
	paper.color = P.PAPER
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/paper.gdshader")
	paper.material = mat
	bg.add_child(paper)

	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = Kit.theme()
	layer.add_child(ui)
	fx = Fx.new()
	add_child(fx)
	guide = Guide.new()
	guide.main = self
	add_child(guide)
	fx.card_hook = guide.card_lines
	juice = Juice.new()
	juice.main = self
	add_child(juice)
	fx.report_hook = juice.stage_report
	fx.report_shown.connect(func(): juice.cue("settle", -2.0))

	# 全屏菜单（透明，透出底下带颗粒的纸）
	screen = Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(screen)

	# 世界里的 HUD（不挡点击）
	hud = Hud.new()
	hud.visible = false
	ui.add_child(hud)
	gestures = GestureTray.new(self)
	hud.add_child(gestures)
	promises = PromiseUi.new(self)
	hud.add_child(promises)
	goal_panel = GoalPanel.new()
	goal_panel.visible = false
	goal_panel.pressed.connect(_show_goal_detail)
	hud.add_child(goal_panel)
	stat_strip = StatStrip.new()
	stat_strip.visible = false
	stat_strip.pressed.connect(_show_growth)
	hud.add_child(stat_strip)
	# 行动按钮：右下角，右手拇指够得着。两行字自己摆（按钮本身不带字）
	action_btn = Button.new()
	action_btn.anchor_left = 1.0
	action_btn.anchor_right = 1.0
	action_btn.anchor_top = 1.0
	action_btn.anchor_bottom = 1.0
	action_btn.visible = false
	action_btn.pressed.connect(_on_action_pressed)
	Kit.make_primary(action_btn)
	hud.add_child(action_btn)
	# 字靠左两行，右头一颗玩家颜色的圆「按」：一眼看出这是要按的那个
	var lines := VBoxContainer.new()
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lines.offset_left = 36
	lines.offset_right = -112
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", 2)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_btn.add_child(lines)
	action_title = Kit.label(lines, "", P.FS_H + 2, P.PAPER_HI)
	action_sub = Kit.label(lines, "", P.FS_CAPTION, Color(P.PAPER_HI, 0.78))
	action_glyph = Icons.Glyph.new("play", 64.0)
	action_glyph.anchor_left = 1.0
	action_glyph.anchor_right = 1.0
	action_glyph.anchor_top = 0.5
	action_glyph.anchor_bottom = 0.5
	action_glyph.offset_left = -96
	action_glyph.offset_right = -32
	action_glyph.offset_top = -32
	action_glyph.offset_bottom = 32
	action_glyph.set_look("play", P.INK, Kit.accent)
	action_btn.add_child(action_glyph)
	for l in [action_title, action_sub]:
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.clip_text = true
		# 小字一长（「一个钟头 · 精力 -6 · 长体魄、魅力 · 冲关口」）右头会被圆钮切掉半个字：收成省略号
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# 「就这么过」：纸色的次要按钮，贴在行动按钮左边
	slot_btn = Button.new()
	slot_btn.anchor_left = 1.0
	slot_btn.anchor_right = 1.0
	slot_btn.anchor_top = 1.0
	slot_btn.anchor_bottom = 1.0
	slot_btn.visible = false
	slot_btn.pressed.connect(_on_slot_pressed)
	hud.add_child(slot_btn)
	var slot_lines := VBoxContainer.new()
	slot_lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slot_lines.alignment = BoxContainer.ALIGNMENT_CENTER
	slot_lines.add_theme_constant_override("separation", 0)
	slot_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_btn.add_child(slot_lines)
	slot_lines.offset_left = 64
	slot_lines.offset_right = -16
	slot_btn.add_child(_dock_glyph("pause"))
	slot_title = Kit.label(slot_lines, "", P.FS_H - 6, P.INK)
	slot_sub = Kit.label(slot_lines, "", P.FS_CAPTION, P.INK_MID)
	for l in [slot_title, slot_sub]:
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.clip_text = true
	# 点位菜单：行动按钮正上方一排小牌子，靠右对齐
	menu_box = HBoxContainer.new()
	menu_box.anchor_left = 1.0
	menu_box.anchor_right = 1.0
	menu_box.anchor_top = 1.0
	menu_box.anchor_bottom = 1.0
	menu_box.alignment = BoxContainer.ALIGNMENT_END
	menu_box.add_theme_constant_override("separation", 14)
	menu_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	menu_box.visible = false
	hud.add_child(menu_box)
	# 「做到点」：和「就这么过」一样的纸色次要按钮，夹在两者中间
	fill_btn = Button.new()
	fill_btn.anchor_left = 1.0
	fill_btn.anchor_right = 1.0
	fill_btn.anchor_top = 1.0
	fill_btn.anchor_bottom = 1.0
	fill_btn.visible = false
	fill_btn.pressed.connect(_on_fill_pressed)
	hud.add_child(fill_btn)
	var fill_lines := VBoxContainer.new()
	fill_lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fill_lines.alignment = BoxContainer.ALIGNMENT_CENTER
	fill_lines.add_theme_constant_override("separation", 0)
	fill_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill_btn.add_child(fill_lines)
	fill_lines.offset_left = 64
	fill_lines.offset_right = -16
	fill_btn.add_child(_dock_glyph("clock"))
	fill_title = Kit.label(fill_lines, "", P.FS_H - 6, P.INK)
	fill_sub = Kit.label(fill_lines, "", P.FS_CAPTION, P.INK_MID)
	for l in [fill_title, fill_sub]:
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.clip_text = true

	# 弹窗（事件、结算、一天结束）：一张纸卡片，高度跟着内容走
	modal = ColorRect.new()
	modal.color = Color(P.INK, 0.5)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.visible = false
	ui.add_child(modal)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(center)
	modal_card = Kit.card(Kit.accent, 52.0)
	Kit._accent_boxes.append(modal_card.get_theme_stylebox("panel"))
	modal_card.custom_minimum_size = Vector2(MODAL_WIDTH, 0)
	center.add_child(modal_card)
	# 横屏只有 1080 高：内容比屏幕高的时候，卡片不再长，里面滚
	modal_scroll = ScrollContainer.new()
	modal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	modal_card.add_child(modal_scroll)
	modal_body = VBoxContainer.new()
	modal_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_body.add_theme_constant_override("separation", 22)
	modal_scroll.add_child(modal_body)
	modal_body.minimum_size_changed.connect(_fit_modal)
	ui.resized.connect(_fit_modal)

	# 提示条：一张贴歪的小纸条
	toast = Kit.card(Kit.accent, 26.0, false, 6.0)
	Kit._accent_boxes.append(toast.get_theme_stylebox("panel"))
	toast.anchor_left = 0.5
	toast.anchor_right = 0.5
	toast.anchor_top = TOAST_ANCHOR
	toast.anchor_bottom = TOAST_ANCHOR
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast.grow_vertical = Control.GROW_DIRECTION_BOTH
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.modulate.a = 0.0
	toast.rotation = -0.012
	ui.add_child(toast)
	toast_label = Kit.label(toast, "", 34, P.INK, HORIZONTAL_ALIGNMENT_CENTER)

	# 断线提示：左下角一条（顶上是 HUD，右下是行动按钮）
	banner = Label.new()
	banner.anchor_top = 1.0
	banner.anchor_bottom = 1.0
	banner.offset_left = 40
	banner.offset_right = 780
	banner.offset_top = -104
	banner.offset_bottom = -40
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 30)
	banner.add_theme_color_override("font_color", P.PAPER)
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(P.MEI, 0.92)
	banner.add_theme_stylebox_override("normal", bsb)
	banner.text = "连接断了，正在重连……你的影子先替你过着"
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.visible = false
	ui.add_child(banner)
	ui.resized.connect(_layout_hud)
	_layout_hud()


## 「就这么过」「做到点」左头的小图标
func _dock_glyph(kind: String) -> Control:
	var g := Icons.Glyph.new(kind, 36.0)
	g.color = Color(P.INK_SOFT, 0.45)
	g.anchor_top = 0.5
	g.anchor_bottom = 0.5
	g.offset_left = 22
	g.offset_right = 58
	g.offset_top = -18
	g.offset_bottom = 18
	return g


## 菜单页的内容区：可以上下滚，内容最宽 width，宽屏上居中；比一屏矮的时候上下也居中
func _scroll_column(parent: Control, width: float) -> VBoxContainer:
	var inset := Kit.safe_sides(ui)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", int(56 + inset.x) - 16)
	margin.add_theme_constant_override("margin_right", int(56 + inset.y) - 24)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	parent.add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	# 里面再留一圈边，框的出头线和错位色块才不会被滚动区裁掉
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 16)
	pad.add_theme_constant_override("margin_right", 24)
	pad.add_theme_constant_override("margin_top", 12)
	pad.add_theme_constant_override("margin_bottom", 24)
	scroll.add_child(pad)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = minf(width, ui.size.x - 112.0 - inset.x - inset.y)
	col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 26)
	pad.add_child(col)
	return col


## 左右两栏（横屏的菜单页大多是：左边是「这是什么」，右边是「要你做什么」）。
## 返回 [左栏, 右栏]；ratio 是两栏的宽度比
func _columns(parent: Container, left_ratio := 1.0, right_ratio := 1.0, gap := 80) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(row)
	var out: Array = []
	for ratio in [left_ratio, right_ratio]:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_stretch_ratio = ratio
		col.add_theme_constant_override("separation", 26)
		row.add_child(col)
		out.append(col)
	return out


## 并排的选项（事件、关口、猜 TA）：三个以内排一行，四个 2×2，再多三列。往返回的格子里加按钮就行
func _options(parent: Container, count: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = count if count <= 3 else (2 if count == 4 else 3)
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 22)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(grid)
	return grid


## 选项那张票：和普通按钮一个框，字居中，几张票一样高
func _option(grid: Container, text: String, on_press: Callable) -> Button:
	var b := Kit.button(grid, text, on_press)
	Kit.make_option(b)
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 120
	# 左头一枚小印：甲乙丙丁，像在表上勾一格
	Kit.option_seal(b, grid.get_child_count() - 1)
	return b


## 选项并排的弹窗该多宽：两个选项不用太宽，三个以上用宽卡
static func _options_width(count: int) -> float:
	return MODAL_WIDTH if count <= 1 else (1240.0 if count == 2 or count == 4 else MODAL_WIDE)


## HUD 上位置跟着屏幕宽度和刘海走的几样东西
func _layout_hud() -> void:
	if hud == null or goal_panel == null:
		return
	var inset := Kit.safe_sides(ui)
	hud.inset = inset
	var strip := hud.strip_rect()
	goal_panel.position = strip.position
	goal_panel.size = strip.size
	stat_strip.position = Vector2(hud.left(), hud.stats_top())
	action_btn.offset_right = -Hud.SIDE - inset.y
	action_btn.offset_left = action_btn.offset_right - ACTION_SIZE.x
	action_btn.offset_bottom = -DOCK_BOTTOM
	action_btn.offset_top = action_btn.offset_bottom - ACTION_SIZE.y
	menu_box.offset_right = action_btn.offset_right
	menu_box.offset_left = action_btn.offset_right - MENU_WIDTH
	menu_box.offset_bottom = action_btn.offset_top - DOCK_GAP
	menu_box.offset_top = menu_box.offset_bottom - MENU_H
	fill_btn.offset_right = action_btn.offset_left - DOCK_GAP
	fill_btn.offset_left = fill_btn.offset_right - FILL_SIZE.x
	fill_btn.offset_bottom = action_btn.offset_bottom
	fill_btn.offset_top = action_btn.offset_top
	_place_slot_btn()
	banner.offset_left = 40 + inset.x
	_place_banner()


## 弹窗卡片的高：跟着内容走，但不超过屏幕
func _fit_modal() -> void:
	if modal_scroll == null:
		return
	var room := ui.size.y - 64.0 - 104.0  # 上下各留 32，再去掉卡片自己的留白
	modal_scroll.custom_minimum_size.y = minf(modal_body.get_combined_minimum_size().y, room)


func _clear(box: Container) -> void:
	for c in box.get_children():
		box.remove_child(c)  # 立刻移除，避免与新节点重名
		c.queue_free()


func _label(parent: Container, text: String, font_size := 40, color := P.INK, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	return Kit.label(parent, text, font_size, color, align)


func _button(parent: Container, text: String, on_press: Callable) -> Button:
	return Kit.button(parent, text, on_press)


func _primary(parent: Container, text: String, on_press: Callable) -> Button:
	var b := Kit.button(parent, text, on_press)
	Kit.make_primary(b)
	return b


func _quiet(parent: Container, text: String, on_press: Callable) -> Button:
	var b := Kit.button(parent, text, on_press)
	Kit.make_quiet(b)
	return b


func _gap(parent: Container, h := 40) -> void:
	Kit.gap(parent, h)


func _status(parent: Container) -> Label:
	var l := _label(parent, "", 32, P.INK_SOFT)
	l.name = "Status"
	return l


func _set_status(text: String) -> void:
	if body == null:
		return
	# 分了栏以后「Status」不一定直接挂在 body 下面
	var s := body.find_child("Status", true, false) as Label
	if s == null:
		s = _status(body)
	s.text = text


## 提示条摆在哪：平时在屏幕下半截；开着弹窗时那里正是弹窗的按钮，纸条贴到屏幕顶上。drop 是落下来那一下还差多少
func _toast_place(drop: float) -> void:
	_toast_drop = drop
	toast.anchor_top = 0.0 if _toast_over else TOAST_ANCHOR
	toast.anchor_bottom = toast.anchor_top
	var mid := maxf(64.0, _toast_box.y / 2.0 + 8.0) if _toast_over else 0.0
	toast.offset_top = mid + drop - _toast_box.y / 2.0
	toast.offset_bottom = mid + drop + _toast_box.y / 2.0


func _toast(text: String) -> void:
	toast_label.text = text
	# 短的一行写完；长的折行，纸条的大小自己算（自动换行的 Label 报不准最小尺寸）
	var f := P.font()
	var text_size := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34)
	var wrap := text_size.x > 860.0
	if wrap:
		text_size = f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, 860.0, 34)
		text_size.x = 860.0
		text_size.y *= 1.28
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	var box := text_size + Vector2(64, 60)
	toast.offset_left = -box.x / 2.0
	toast.offset_right = box.x / 2.0
	toast.pivot_offset = box / 2.0
	if _toast_tween:
		_toast_tween.kill()
	toast.modulate.a = 0.0
	_toast_box = box
	_toast_over = modal.visible
	_toast_place(40.0)
	_toast_tween = create_tween()
	_toast_tween.set_parallel(true)
	_toast_tween.tween_property(toast, "modulate:a", 1.0, 0.18)
	_toast_tween.tween_method(_toast_place, 40.0, 0.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tween.set_parallel(false)
	_toast_tween.tween_interval(2.6)
	_toast_tween.tween_property(toast, "modulate:a", 0.0, 0.6)


func _role_text(role: String) -> String:
	return "「%s」" % str(names.get(role, P.ROLE_NAME[role]))


## 换页：页面种类变了才播"印出来"的转场（同一页刷新不播）
func _page(id: String) -> void:
	if id != _page_id:
		_page_id = id
		fx.print_in()


func _set_role(role: String) -> void:
	my_role = role
	Kit.set_accent(P.role_color(role))


func _show_screen(id: String, scroll := true, width := PAGE_WIDTH) -> void:
	if id != _page_id and legacy != null:
		legacy.close_ledger()
	_page(id)
	screen.visible = true
	hud.visible = false
	modal.visible = false
	day_card = null
	for c in screen.get_children():
		screen.remove_child(c)
		c.queue_free()
	body = _scroll_column(screen, width) if scroll else null


# ======================================================================
# 标题
# ======================================================================

func _show_title() -> void:
	_leave_world()
	if net != null:
		net.go_offline()
	banner.visible = false
	_show_screen("title", false)
	var art := TitleArt.new()
	screen.add_child(art)
	# 左边是标志和按钮，右边是那扇窗（title_art.gd 定版面）
	var col := VBoxContainer.new()
	var slot := art.buttons_rect()
	col.position = slot.position
	col.size = Vector2(slot.size.x, 0)
	col.add_theme_constant_override("separation", 30)
	screen.add_child(col)
	if content.is_empty():
		_label(col, "没有找到 data/content.json，请先在仓库根目录运行 npm run content", 32, P.MEI)
		return
	# 一个人过：对门由电脑陪着（网页版在页面里跑，安装包连服务器），打开就能从投胎过到结局
	_primary(col, "一个人过 · 对门有人陪着", _show_solo)
	_button(col, "联机 · 和 TA 一起过一辈子", _show_online)
	var extras := HBoxContainer.new()
	extras.alignment = BoxContainer.ALIGNMENT_CENTER
	extras.add_theme_constant_override("separation", 42)
	col.add_child(extras)
	var walk := _quiet(extras, "逛河畔里 · 拍照", _start_preview)
	var figures := _quiet(extras, "人物册", _show_portraits)
	for b in [walk, figures]:
		b.add_theme_color_override("font_color", P.INK_MID)


func _show_portraits() -> void:
	_show_screen("portraits", false)
	var book := preload("res://scripts/ui/portrait_book.gd").new()
	screen.add_child(book)
	book.closed.connect(_show_title)


# ======================================================================
# 离线逛逛：只能走动，用来看地图
# ======================================================================

func _start_preview() -> void:
	offline_preview = true
	_set_role("qing")
	names = {"qing": "青", "mei": "梅"}
	life = {"turn": 0}
	last_world = {}
	_enter_world()
	_preview_minute = 390.0
	_toast("点地面走动，右上角能拍照。回标题选「一个人过」就能开始这一生。")


func _process(delta: float) -> void:
	if world == null:
		return
	if offline_preview:
		_preview_minute = fmod(_preview_minute + delta * 4.0 - 390.0, 930.0) + 390.0
		hud.minute = _preview_minute
		world.set_minute(_preview_minute)
	world.controllable = not modal.visible and not screen.visible and not world.playing and not sysmenu.is_open()
	_pump_era(delta)
	_refresh_partner()
	_sweep_clock(delta)
	if modal.visible:
		action_btn.visible = false
		slot_btn.visible = false
		fill_btn.visible = false
		menu_box.visible = false
		return
	fill_btn.visible = false
	menu_box.visible = false
	match _slot_state():
		"playing":
			# 这一段正在眼前过：什么都不用点
			action_btn.visible = false
			slot_btn.visible = false
		"full":
			# 一件一件把这一段做满了：等 TA，或者等这一段过去
			_set_action("", "这一段做满了", "等 TA 定这一段" if not _ready_of(_other()) else "", true)
			slot_btn.visible = false
		"decided":
			# 定下了还能改：按钮变成「改主意」，底下写定了什么、在等谁
			_set_action("cancel", "改主意", _decided_text(), false)
			slot_btn.visible = false
		"busy":
			# 前几段就开始的事（上学、上班）：撤不回，只等这一段过去
			_set_action("", _decided_text(), "等 TA 定这一段" if not _ready_of(_other()) else "", true)
			slot_btn.visible = false
		_:
			_show_spot_action()
			_set_slot_btn()


## 这一段我这边的状态："preview" 离线逛逛 / "playing" 正在过 / "decided" 定了还能改 / "busy" 定了撤不回 / "full" 一件一件做满了 / "open" 还没定
func _slot_state() -> String:
	if offline_preview:
		return "preview"
	if bool(last_world.get("playing", false)):
		return "playing"
	if not _ready_of(my_role):
		return "open"
	var me: Dictionary = _dict(_dict(last_world.get("actors")).get(my_role))
	if me.get("act") == null and not bool(me.get("sleep", false)) and _time_left(me) < 20.0:
		return "full"
	var fr: Variant = me.get("fr")
	if (me.get("act") != null or bool(me.get("sleep", false))) and fr != null and int(fr) < int(last_world.get("slot", 0)):
		return "busy"
	return "decided"


func _ready_of(role: String) -> bool:
	return bool(_dict(last_world.get("ready")).get(role, false))


## 我这一段定了什么：「这一段：念书」/「这一段歇着」/「睡下了」
func _decided_text() -> String:
	var a = world.me()
	if a == null:
		return ""
	if a.asleep:
		return "睡下了"
	if a.action_label != "":
		return a.action_label + ("，和 TA 一起" if a.together else "")
	return "这一段歇着"


## 行动按钮：mode 是按下去做什么（act / cancel / ""），sub 是底下那行小字
func _set_action(mode: String, title: String, sub: String, dim: bool) -> void:
	action_btn.set_meta("mode", mode)
	action_title.text = title
	action_sub.text = sub
	action_sub.visible = sub != ""
	action_btn.disabled = dim
	# 字的颜色跟着按钮灰不灰走。只在变的时候设：同一个颜色再设一遍也会触发主题变更和重排，这里每帧都跑
	if _action_dim != action_btn.disabled:
		_action_dim = action_btn.disabled
		action_title.add_theme_color_override("font_color", P.INK_MID if _action_dim else P.PAPER_HI)
		action_sub.add_theme_color_override("font_color", P.INK_MID if _action_dim else Color(P.PAPER_HI, 0.78))
	action_glyph.set_look("pause" if _action_dim else "play", P.INK_MID if _action_dim else P.INK, P.HAIR if _action_dim else Kit.accent)
	action_btn.visible = true


## 还没定的时候：走近一个点位，按钮上写在这儿能做什么、花多久、累多少、长什么；站在门口、楼梯口，按钮是「下楼」「去海河边」
## 正经事按一下是「做一回」：自己的钟往前拨这件事的时长，当场结算（服务器 worldActOnce）。旁边的「做到点」把这一段剩下的都押上
func _show_spot_action() -> void:
	var spot := world.nearest_spot()
	var ex := world.nearest_exit()
	var me = world.me()
	if not ex.is_empty() and (spot.is_empty() or absf(float(ex.at[0]) - me.position.x) < absf(float(spot.at[0]) - me.position.x)):
		action_btn.set_meta("exit", str(ex.id))
		var to: Dictionary = world.scenes.get(str(ex.to), {})
		_set_action("exit", str(ex.label), exit_cost(ex, to, str(world.scene.get("id", ""))), false)
		return
	if spot.is_empty():
		action_btn.visible = false
		return
	if _menu_slot != world.slot:
		_menu_slot = world.slot
		_menu_pick.clear()
	var menu: Array = world.actions_of(spot) if _menu_ok() else []
	var want := str(_menu_pick.get(str(spot.id), ""))
	if want == "":
		# 没点过：TA 正在这儿做菜单上的哪一件，就先摆那一件（一按就是搭伴）
		for a in menu:
			if not bool(a.get("duty", false)) and (world.partner_doing(spot, a) or _partner_did_here(spot, a)):
				want = str(a.id)
				break
	if want == "" and bool(world.action_of(spot).get("_late", true)):
		# 原来那几件这会儿都不在钟点上：先摆菜单上现在就能做的那件
		for a in menu:
			if not bool(a.get("_late", false)) and not bool(a.get("duty", false)) and not bool(a.get("sleep", false)):
				want = str(a.id)
				break
	var act := world.action_of(spot, want)
	_show_menu(spot, menu, act)
	var cost: Array = []
	var mine: Dictionary = _dict(_dict(last_world.get("actors")).get(my_role))
	var left := _time_left(mine)
	var plain := not bool(act.get("sleep", false)) and not bool(act.get("duty", false)) and not bool(act.get("quick", false))
	if bool(act.get("sleep", false)):
		# 一睁眼就站在床边：大按钮写着「睡觉」，头一回玩的人一按，这一天就没了。天还亮着就说清楚，按两下才睡
		cost.append("睡到明天" if world.slot >= SLEEP_EARLY_BEFORE else ("再按一下，今天就过完了" if _sleep_armed() else "天还亮着，今天就过完了"))
	elif bool(act.get("duty", false)):
		cost.append("到 %s" % P.clock(float(act.get("until", 930))))
	elif bool(act.get("quick", false)):
		cost.append("顺手的事")
	else:
		cost = act_cost(act, left, _needs_factor(act))
	# 上课（content/skills.yaml）：学费、上到第几回摆在最前头；学到手能让关口哪条线低几分跟在后头
	var lr: Variant = act.get("_learn")
	if lr is Array:
		cost.push_front(WorldView.learn_text(lr, float(_dict(last_world.get("money")).get(my_role, 0))))
		var gain := learn_gain(_dict(_dict(last_world.get("goals")).get(my_role)), str(act.get("learns", "")), _dict(_dict(_dict(last_world.get("skills")).get(my_role)).get("use")))
		if gain != "":
			cost.insert(1, gain)  # 紧跟在学费后头：按钮上那一行摆不下会截尾巴，最要紧的放前面
	if int(act.get("money", 0)) < 0:
		cost.append(Money.cost(-float(act.money)))
	if str(act.get("id", "")) == "puppet_try":
		cost = ["打开戏单 · 看还能演哪一出"]
	elif act.has("puppet"):
		cost.push_front(str(act.puppet.hint))
	if str(act.get("id", "")) == "letter":
		cost.append("明天早上到 TA 手里")
	# TA 这一段也在这儿做同一件事：现在去做就是搭伴，两个人都长得快
	if world.partner_doing(spot, act) or _partner_did_here(spot, act):
		cost.append("和 TA 搭伴")
	elif plain and world.goal_stat(act) != "":
		cost.append("冲关口")
	action_btn.set_meta("spot", spot.id)
	action_btn.set_meta("act", str(act.get("id", "")))
	action_btn.set_meta("first", str(world.head_of(spot).get("id", "")))
	if bool(act.get("_late", false)):
		cost = [_late_text(act)]
	var spent := plain and not mine.is_empty() and left <= 0.0
	if spent:
		cost = ["这一段的时间用完了" if float(mine.get("sp", 0)) > 0.0 else "路上把这一段花掉了"]
	if not spent and act.has("puppet") and left < float(act.minutes) and not bool(act.get("_late", false)):
		spent = true
		cost = ["时间不够，下一段再来"]
	if offline_preview:
		cost = ["回标题，开始一生后能做"]
	_set_action("act", str(act.get("label", "")), fit_parts(P.font(), cost, P.FS_CAPTION, _action_sub_room()), offline_preview or spent or bool(act.get("_late", false)))
	# 剩的时间够做不止一回：旁边给一个「做到点」
	if plain and not act.has("puppet") and not spent and not offline_preview and left > float(act.get("minutes", 60)) + 5.0:
		fill_title.text = "做到 %s" % P.clock(float(WorldView.SLOTS[world.slot][1]))
		var fill_label := str(act.get("label", ""))
		fill_sub.text = ("一直" + fill_label) if fill_label.length() <= 5 else fill_label  # 「陪孩子写作业」再加「一直」就放不下了
		fill_btn.set_meta("spot", spot.id)
		fill_btn.set_meta("act", str(act.get("id", "")))
		fill_btn.set_meta("first", str(action_btn.get_meta("first", "")))
		fill_btn.visible = not bool(act.get("_late", false))
	_place_slot_btn()


## 这样本事学到手，眼前这道关（还有挂在 also 上的那一道）哪条线低得最多：「学成了关口的线低 4 分」。挪不动哪条线就是空的
## use 是服务器往后看出来的（skills.use：本事 id → [关口的名字, 低几分, 单位]）：眼前这道关用不上的，写后头最近用得着的那一道，
## 人才能提前几年打算。老服务器不发，只看眼前这一道
static func learn_gain(goal: Dictionary, skill_id: String, use: Dictionary = {}) -> String:
	var u: Variant = use.get(skill_id)
	if u is Array and u.size() >= 3 and int(u[1]) < 0:
		return "学成「%s」低 %d %s" % [str(u[0]), -int(u[1]), str(u[2])]
	var best := 0
	var unit := "分"
	var g: Variant = goal
	while g is Dictionary and not (g as Dictionary).is_empty():
		for l in (g as Dictionary).get("lines", []):
			if not l is Dictionary or not l.get("sk") is Array:
				continue
			for h in l.sk:
				if h is Dictionary and str(h.get("id", "")) == skill_id and int(h.get("d", 0)) < best:
					best = int(h.d)
					unit = str(l.get("unit", "分"))
		g = (g as Dictionary).get("also")
	return "学成「%s」低 %s" % [str(goal.get("title", "关口")), Money.amount(-best, unit)] if best < 0 else ""


## 行动按钮底下那行小字能摆多宽（按钮宽 − 左边的留白 − 右边的圆钮）
func _action_sub_room() -> float:
	return ACTION_SIZE.x - 36.0 - 112.0 - 4.0


## 按钮底下那行小字（「一个钟头 · 精力 -4 · 长体魄、魅力 · 和 TA 搭伴」）摆不下时，不截尾巴——尾巴上是「和 TA 搭伴」「冲关口」，
## 正是拿主意要看的——先拿掉最不耽误事的：精力（左上角那排圆里看得见）、「心情好」、要多久（做完钟自己会拨），再从倒数第二截往前拿。
## 头一截带「学」字的（学费、上到第几回）和最后一截留到最后。拿到只剩一截还摆不下，交给省略号
static func fit_parts(f: Font, parts: Array, fs: int, room: float, sep := " · ") -> String:
	var keep: Array = parts.duplicate()
	var fits := func(list: Array) -> bool:
		return f.get_string_size(sep.join(list), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= room
	while keep.size() > 1 and not fits.call(keep):
		var drop := -1
		for i in keep.size():
			if str(keep[i]).begins_with("精力"):
				drop = i
				break
		if drop < 0:
			drop = keep.find("心情好")
		if drop < 0 and (str(keep[0]).contains("钟头") or str(keep[0]).contains("分钟") or str(keep[0]).contains("刻钟")):
			drop = 0
		if drop < 0:
			drop = keep.size() - 2 if keep.size() > 2 else 1
		keep.remove_at(drop)
	return sep.join(keep)


## 关口结果卡最底下那行「从今天起：念重点初中。」：这一关把我放到了哪条路上。
## 孩子的关口不写：过关的是孩子，results 里的 track 还是爹妈自己那条（原来孩子中考的卡上写着「从今天起：做买卖。」）
static func gate_track_line(kid_gate: bool, track_label: String) -> String:
	return "" if kid_gate or track_label == "" else "从今天起：%s。" % track_label


## 一回正经事的按钮小字：「一个半钟头 · 精力 −10 · 长心智」。left 是这一段还剩的分钟，不够一整回就写只做一截
static func act_cost(act: Dictionary, left: float, needs_factor := 1.0) -> Array:
	var out: Array = []
	var mins := float(act.get("minutes", 60))
	var use := minf(mins, maxf(left, 0.0))
	out.append(duration_text(use) + ("（只够做一截）" if use < mins - 0.5 else ""))
	var en := float(_dict(act.get("needs")).get("energy", 0.0)) * needs_factor * (use / maxf(mins, 1.0))
	if en <= -1.0:
		out.append("精力 %d" % int(round(en)))
	elif en >= 1.0:
		out.append("精力 +%d" % int(round(en)))
	var grow: Array = []
	var stats: Dictionary = _dict(act.get("stats"))
	for k in ["mind", "body", "charm"]:
		if float(stats.get(k, 0.0)) >= 0.2:
			grow.append(P.STAT_NAME[k])
	# 带孩子的事（行动的 kid 字段）：长的是孩子，自己不长
	var kid_grow: Array = []
	var kid: Dictionary = _dict(act.get("kid"))
	for k in ["mind", "body", "charm"]:
		if float(kid.get(k, 0.0)) >= 0.2:
			kid_grow.append(P.STAT_NAME[k])
	if not grow.is_empty():
		out.append("长" + "、".join(grow))
	elif not kid_grow.is_empty():
		out.append("孩子长" + "、".join(kid_grow))
	elif float(_dict(act.get("needs")).get("mood", 0.0)) >= 8.0:
		out.append("心情好")
	if int(act.get("money", 0)) > 0:
		out.append(Money.earn(float(act.money)))
	return out


## 分钟写成人话：一个钟头 / 一个半钟头 / 两个钟头 / 四十分钟
static func duration_text(mins: float) -> String:
	var m := int(round(mins))
	if m < 60:
		return "%d 分钟" % m
	var h := m / 60
	var r := m % 60
	var num: Array = ["", "一", "两", "三", "四", "五"]
	var hs: String = num[h] if h < num.size() else str(h)
	if r == 0:
		return "%s个钟头" % hs
	if r == 30:
		return "%s个半钟头" % hs
	return "%s个钟头 %d 分钟" % [hs, r]


## 这一段我还剩多少分钟（服务器 worldTimeLeft：一段的长度 × slotUse，扣掉路上的和一件一件做掉的）
func _time_left(me: Dictionary) -> float:
	if me.is_empty():
		return 0.0
	var use := float(_dict(_dict(content.get("rules")).get("daily")).get("slotUse", 1.0))
	return slot_left(me, world.slot, use) - float(me.get("sp", 0))


## 一回累多少：一段做满 K 回，需求按 1 + (K − 1) × needsUse 回算，摊到每一回上（同 world.ts 的 worldNeedsFactor）
func _needs_factor(act: Dictionary) -> float:
	var daily: Dictionary = _dict(_dict(content.get("rules")).get("daily"))
	var u := float(daily.get("needsUse", 1.0))
	var span := float(int(WorldView.SLOTS[world.slot][1]) - int(WorldView.SLOTS[world.slot][0])) * float(daily.get("slotUse", 1.0))
	var mins := float(act.get("minutes", 60))
	if span <= 0.0 or mins <= 0.0:
		return 1.0
	return minf(1.0, u + (1.0 - u) * mins / span)


## TA 这一段刚在这个点一回一回地做过这件事（WORLD 的 did），我现在过去时间多半对得上
func _partner_did_here(spot: Dictionary, act: Dictionary) -> bool:
	var other: Dictionary = _dict(_dict(last_world.get("actors")).get(_other()))
	var did: Dictionary = _dict(other.get("did"))
	if did.is_empty() or str(did.get("a", "")) != str(act.get("id", "")) or float(other.get("sp", 0)) <= 0.0:
		return false
	return Vector2(float(other.get("x", 0)), float(other.get("y", 0))).distance_to(Vector2(float(spot.at[0]), float(spot.at[1]))) < 120.0


## 「就这么过」贴在最左边：中间有「做到点」就让开
func _place_slot_btn() -> void:
	var right := (fill_btn.offset_left if fill_btn.visible else action_btn.offset_left) - DOCK_GAP
	if slot_btn.offset_right != right:
		slot_btn.offset_right = right
		slot_btn.offset_left = right - SLOT_SIZE.x
		slot_btn.offset_bottom = action_btn.offset_bottom
		slot_btn.offset_top = action_btn.offset_top
		_place_banner()


## 断线提示条最宽 740，但别压到底下那排按钮：16:9 的屏上会盖住「就这么过」左头的暂停记号
func _place_banner() -> void:
	if banner == null or slot_btn == null:
		return
	banner.offset_right = minf(banner.offset_left + 740.0, ui.size.x + slot_btn.offset_left - DOCK_GAP)


## 菜单只在服务器认得 ACT 的 action 时摆（协议 8）；网页单机版跑的是同一份规则
func _menu_ok() -> bool:
	return menu_always or (net != null and net.server_has_menu())


## 按钮上记着的那件事：是菜单头一件就不带（和旧服务器一样），点了别的才带上
func _menu_act(b: Button) -> String:
	if not _menu_ok() or not b.has_meta("act"):
		return ""
	var id := str(b.get_meta("act"))
	return "" if id == str(b.get_meta("first", "")) else id


## 不在钟点上的那件：按钮上写几点开始
static func _late_text(act: Dictionary) -> String:
	var hours: Variant = _dict(act.get("requires")).get("hours")
	if hours is Array and hours.size() == 2:
		return "%s–%s 才有" % [P.clock(float(hours[0])), P.clock(float(hours[1]))]
	return "现在不是时候"


## 一排小牌子：这个点位能做的几件事。只有一件就不摆；摆着的和上一帧一样就不重摆
func _show_menu(spot: Dictionary, menu: Array, act: Dictionary) -> void:
	var picks: Array = []
	for a in menu:
		if bool(a.get("duty", false)) or bool(a.get("sleep", false)):
			continue
		picks.append(a)
	if picks.size() < 2:
		menu_box.visible = false
		return
	var sig := "%s|%s" % [str(spot.id), str(act.get("id", ""))]
	for a in picks:
		sig += "|%s%s%s" % [str(a.id), "~" if bool(a.get("_late", false)) else "", WorldView.learn_chip(a._learn) if a.get("_learn") is Array else ""]
	menu_box.visible = true
	if sig == _menu_sig:
		return
	_menu_sig = sig
	for ch in menu_box.get_children():
		ch.queue_free()
	for a in picks:
		# 上课的牌子后面跟着上到第几回（没报名的跟着学费）
		var b := menu_chip(str(a.label) + (WorldView.learn_chip(a._learn) if a.get("_learn") is Array else ""), str(a.id) == str(act.get("id", "")), bool(a.get("_late", false)))
		var sid := str(spot.id)
		var aid := str(a.id)
		b.pressed.connect(func():
			_menu_pick[sid] = aid
			_menu_sig = ""
		)
		menu_box.add_child(b)


## 菜单上的一块小牌子（docs/UI.md 的画法）：点中的是墨底纸字，别的是亮纸墨线；不在钟点上的字淡一档
static func menu_chip(text: String, on: bool, late: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, MENU_H)
	b.add_theme_font_size_override("font_size", P.FS_LABEL)
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = P.INK if on else (P.PAPER_HI if st != "pressed" else P.PAPER_DARK)
		if st == "hover" and not on:
			sb.bg_color = Color.WHITE.lerp(P.PAPER_HI, 0.4)
		sb.border_color = P.INK
		sb.set_border_width_all(int(round(P.LINE)))
		sb.content_margin_left = P.SP_M
		sb.content_margin_right = P.SP_M
		b.add_theme_stylebox_override(st, sb)
	var fg: Color = P.PAPER_HI if on else (P.INK_MID if late else P.INK)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, fg)
	return b


func _on_fill_pressed() -> void:
	if net != null and not offline_preview and fill_btn.has_meta("spot"):
		net.act(str(fill_btn.get_meta("spot")), false, _menu_act(fill_btn))


## 钟上显示几点：这一段在过就是大家的钟；还在定的时候是我自己的钟（一件一件做掉的已经拨过去了）；刚做完一回，钟在眼前拨过去
func _shown_minute() -> float:
	var m := float(last_world.get("minute", 390))
	if _clock_to >= 0.0:
		return lerpf(_clock_from, _clock_to, ease(clampf(_clock_t / CLOCK_SWEEP, 0.0, 1.0), -2.0))
	var me: Dictionary = _dict(_dict(last_world.get("actors")).get(my_role))
	return maxf(m, float(me.get("pm", m)))


## 街上按几点摆人、亮灯：跟着我的钟走，但别走出服务器还在的这一段。
## 一段正好做满时我的钟停在段尾（比如 8:00），8:00 已经算下一段：街坊会按下一段整批重搭，
## 而下一个 WORLD 又把钟拨回这一段，一秒来回五趟；底下的按钮也会按下一段的空当说「还能改主意」
func _world_minute(m: float) -> float:
	var s := clampi(int(last_world.get("slot", world.slot if world != null else 0)), 0, WorldView.SLOTS.size() - 1)
	return minf(m, float(WorldView.SLOTS[s][1]) - 0.5)


func _sweep_clock(delta: float) -> void:
	if _clock_to < 0.0 or hud == null:
		return
	_clock_t += delta
	hud.minute = _shown_minute()
	if world != null:
		world.set_minute(_world_minute(hud.minute))
	if _clock_t >= CLOCK_SWEEP:
		_clock_to = -1.0


## 对门开口了（一个人过时电脑陪着的那个人，WORLD actors[对门].say 的序号变了）：纸条冒一会儿（_refresh_partner 摆位置）
func _check_say(data: Dictionary) -> void:
	var say: Dictionary = _dict(_dict(_dict(data.get("actors")).get(_other())).get("say"))
	if Speech.is_new(_say_seen, say):
		var text := str(say.get("t", ""))
		_say = {"text": text, "until": Time.get_ticks_msec() + int(Speech.seconds(text) * 1000.0)}
	_say_seen = int(say.get("n", 0))


## 服务器当场结算了一件（WORLD actors[role].did 的序号变了）：我的钟在眼前拨过去，人在那个点上做一会儿那件事
func _check_did(data: Dictionary) -> void:
	var acts: Dictionary = _dict(data.get("actors"))
	for r in ["qing", "mei"]:
		var did: Dictionary = _dict(_dict(acts.get(r)).get("did"))
		if did.is_empty():
			# 新的一天服务器把 did 清了、序号从 1 重数：记成 0，不然昨天正好只做了一件（n = 1）的话，
			# 今天头一件也是 1，会被当成看过的，钟不拨、纸条不出。刚进来（再来一世、从大厅回来）也一样：
			# 还什么都没做，记成 0，头一件照常拨钟
			_did_seen[r] = 0
			continue
		var n := int(did.get("n", 0))
		var first := not _did_seen.has(r)
		var prev := int(_did_seen.get(r, -1))
		if not first and prev == n:
			continue
		_did_seen[r] = n
		if first:
			continue
		# j：TA 后到、把先做的那一回补成搭伴。先做的那一条已经看过了就只出一张纸条；
		# 同一跳里 TA 就赶上了（那一条被 j 顶掉、没看到过），就照常拨钟演一回，带上「和 TA 一起」
		if bool(did.get("j", false)) and prev == n - 1:
			if r == my_role:
				_toast("TA 也来了 · 刚才那一回%s算搭伴" % str(did.get("l", "")))
			continue
		if world != null:
			world.flash_doing(r, str(did.get("a", "")), str(did.get("l", "")), bool(did.get("tg", false)), did)
		if r != my_role:
			continue
		_clock_from = float(did.get("f", 0))
		_clock_to = float(did.get("t", 0))
		_clock_t = 0.0
		var line := "%s–%s　%s" % [P.clock(_clock_from), P.clock(_clock_to), str(did.get("l", ""))]
		if did.has("part"):
			line += "（做了一截）"
		if bool(did.get("tg", false)):
			line += "　和 TA 一起"
		# 排戏有自己的长卷纸条，别让同一跳的报时盖上去
		if not _dict(world.actions.get(str(did.get("a", "")))).has("puppet"):
			_toast(line)


## 这一段还能花在一件事上的分钟：一段的长度 × slotUse，扣掉过桥、坐车花掉的（WORLD 的 actors 带 rd；同 world.ts 的 worldSlotLeft）
static func slot_left(actor: Dictionary, slot: int, slot_use: float) -> float:
	var s: int = clampi(slot, 0, WorldView.SLOTS.size() - 1)
	var span := float(int(WorldView.SLOTS[s][1]) - int(WorldView.SLOTS[s][0])) * slot_use
	return span - float(actor.get("rd", 0))


## 出口按钮底下那行：去哪张图；过桥、坐车的写路上花多久（服务器从这一段里扣，见 world.ts 的 worldExit）
static func exit_cost(ex: Dictionary, to: Dictionary, here: String) -> String:
	var parts: Array = []
	if str(ex.get("id", "")) == "hall_up":
		return "右手边 · 楼顶影戏班"
	var dest := str(to.get("name", ""))
	# 牌子上已经写了去哪（「去公园」）就不在底下再写一遍「去公园」
	if str(ex.get("to", "")) != here and (dest == "" or not str(ex.get("label", "")).contains(dest)):
		parts.append("去" + dest)
	var ride := int(ex.get("ride", 0))
	if ride >= 180:
		parts.append("路上一整段")
	elif ride > 0:
		parts.append("路上 %s" % ("一个钟头" if ride == 60 else "%d 分钟" % ride))
	return " · ".join(parts)


## 「就这么过」：这一段不做正经事。TA 已经定了的话写一句，别让人干等
func _set_slot_btn() -> void:
	if offline_preview or world.me() == null or not world.me().visible:
		slot_btn.visible = false
		return
	slot_title.text = "就这么过"
	# 一个人过：对门是电脑，日子停着等你（菜单上也这么写），不催
	var alone := solo_line or (net != null and net.is_local())
	slot_sub.text = ("TA 定了，不急" if alone else "TA 定了，在等你") if _ready_of(_other()) else "这一段歇着"
	slot_btn.visible = true


## HUD 上那一小行网络延迟：顺的时候不写（头一回玩的人看见「143 ms」只会多想），卡了才说
func _ping_text() -> String:
	if net == null or offline_preview or net.rtt_ms < 300.0:
		return ""
	return "网络有点慢 · %d ms" % int(net.rtt_ms)


func _on_action_pressed() -> void:
	if offline_preview and str(action_btn.get_meta("mode", "")) == "exit":
		world.walk_through(str(action_btn.get_meta("exit")))  # 不联网也能楼上楼下、街上河边逛
		return
	if net == null or offline_preview:
		return
	match str(action_btn.get_meta("mode", "")):
		"act":
			if action_btn.has_meta("spot"):
				var sp := str(action_btn.get_meta("spot"))
				if sp == PuppetBill.SPOT and str(action_btn.get_meta("act", "")) == "puppet_try" and _menu_ok():
					_open_modal(MODAL_WIDE)
					var bill := PuppetBill.new()
					bill.name = "PuppetBill"
					modal_body.add_child(bill)
					bill.refresh(self, _puppet_recent)
					return
				if _sleep_early(sp) and not _sleep_armed():
					_sleep_armed_at = Time.get_ticks_msec()
					_toast("还早呢。真要睡，再按一下")
					return
				_sleep_armed_at = -1
				net.act(sp, true, _menu_act(action_btn))  # 正经事做一回；睡觉、上学、顺手的事服务器照旧
		"cancel":
			net.cancel_slot()
		"exit":
			if action_btn.has_meta("exit"):
				world.begin_exit()
				net.exit(str(action_btn.get_meta("exit")))


const SLEEP_EARLY_BEFORE := 3  ## 傍晚以前睡下算「早」：要按两下
var _sleep_armed_at := -1


## 这个点位现在是不是「天还亮着就去睡」
func _sleep_early(spot_id: String) -> bool:
	if world == null or world.slot >= SLEEP_EARLY_BEFORE:
		return false
	for sp in world.map.spots:
		if str(sp.id) == spot_id:
			return bool(world.action_of(sp).get("sleep", false))
	return false


## 按过一下「睡觉」，四秒内再按就真睡
func _sleep_armed() -> bool:
	return _sleep_armed_at >= 0 and Time.get_ticks_msec() - _sleep_armed_at < 4000


func _on_slot_pressed() -> void:
	if net != null and not offline_preview:
		net.pass_slot()


func _on_move_report(pos: Vector2) -> void:
	if net != null and not offline_preview:
		net.move(pos)


# ======================================================================
# 联机大厅
# ======================================================================

func _show_online() -> void:
	_online_gen += 1
	var gen := _online_gen
	_show_screen("online", true, COLUMN_WIDTH)
	_label(body, "联机", 96)
	if not NetClient.addon_available():
		_label(body, "没有找到 nakama-godot 插件（client/addons/com.heroiclabs.nakama）。\n确认 project.godot 里注册了 autoload「Nakama」，然后用 Godot 重新打开项目。", 36, P.MEI)
		_quiet(body, "返回", _show_title)
		return
	if net != null and net.is_local():
		_drop_net()
	_make_net()
	_status(body)
	var ok: bool = await net.connect_server()
	# 连的那几秒里人已经走了（返回键 → 菜单回标题），或者又点了一回「联机」（那一回自己接着连）：
	# 别再把人拽进大厅，也别往新的那页上再加一套按钮
	if gen != _online_gen or _page_id != "online" or body == null:
		return
	if not ok:
		_server_row(body)
		_primary(body, "重试", _show_online)
		_quiet(body, "返回", _show_title)
		return
	_show_lobby()


func _make_net() -> void:
	if net == null:
		net = NetClient.new()
		add_child(net)
		net.status.connect(_set_status)
		net.failed.connect(_on_net_failed)
		net.created.connect(_on_net_created)
		net.opened.connect(_on_net_opened)
		net.lifelines.connect(_on_lifelines)
		net.partner_joined.connect(_on_partner_joined)
		net.connection_changed.connect(_on_connection_changed)
		net.recovered.connect(_on_recovered)
		net.content_updated.connect(_apply_content)
		net.content_version = ContentStore.version_of(content)
		net.snapshot.connect(_on_snapshot)
		net.roll_state.connect(_on_roll_state)
		net.world_state.connect(_on_world_state)
		net.event_started.connect(_on_event_started)
		net.log_entries.connect(_on_log_entries)
		net.presence.connect(_on_presence)
		net.again_state.connect(legacy.on_again)
		net.tandem_beat.connect(tandem.on_beat)
		net.emote_received.connect(gestures.receive)


# ======================================================================
# 一个人过：对门由电脑陪着。网页版服务器规则在页面里跑（web/local.js），安装包连服务器（server/src/pal.ts）
# ======================================================================

func _show_solo() -> void:
	var local := NetClient.local_available()
	if local:
		if net != null and not net.is_local():
			_drop_net()
		_make_net()
		net.use_local()
		await net.connect_server()
	else:
		_online_gen += 1
		var gen := _online_gen
		_show_screen("solo", true, COLUMN_WIDTH)
		_label(body, "一个人过", 96)
		if not NetClient.addon_available():
			_label(body, "没有找到 nakama-godot 插件（client/addons/com.heroiclabs.nakama）。", 36, P.MEI)
			_quiet(body, "返回", _show_title)
			return
		if net != null and net.is_local():
			_drop_net()
		_make_net()
		_status(body)
		var ok: bool = await net.connect_server()
		if gen != _online_gen or _page_id != "solo" or body == null:
			return
		if not ok:
			_server_row(body)
			_primary(body, "重试", _show_solo)
			_quiet(body, "返回", _show_title)
			return
	_show_screen("solo")
	var cols := _columns(body, 1.0, 1.0)
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	_label(left, "一个人过", 96)
	_label(left, "你住三楼，是青。对门由电脑陪着：TA 有自己的日子，会来约你；你在做事，TA 多半过来一起。日子停着等你，不催。", 32, P.INK_SOFT)
	_label(left, "不用联网，存档留在这个浏览器里。" if local else "存档在服务器上。你不在的时候，日子停着等你。", 28, P.INK_SOFT)
	_lobby_solo = true
	lobby_list = VBoxContainer.new()
	lobby_list.add_theme_constant_override("separation", 20)
	left.add_child(lobby_list)
	net.list_lifelines()
	_quiet(left, "返回", _show_title)
	_gap(right, 24)
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "你的名字（空着就叫小满）"
	name_edit.max_length = 12
	right.add_child(name_edit)
	var partner_edit: LineEdit = null
	if not local:
		partner_edit = LineEdit.new()
		partner_edit.placeholder_text = "对门叫什么（空着就叫阿蘅）"
		partner_edit.max_length = 12
		right.add_child(partner_edit)
	Kit.tint(_primary(right, "从三岁开始（我是青）", func():
		var nm := name_edit.text.strip_edges()
		var pn := partner_edit.text.strip_edges() if partner_edit != null else ""
		net.create_lifeline(nm if nm != "" else "小满", true, pn)), P.QING)
	_status(right)


func _show_lobby() -> void:
	# 连上了：左边是「接着过」，右边是「新开一条 / 加入 TA 的」
	_show_screen("online")
	var cols := _columns(body, 1.0, 1.0)
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	_label(left, "联机", 96)
	_label(left, "一个人开一条人生线，把配对码发给另一个人。", 32, P.INK_SOFT)
	_lobby_solo = false

	# 继续之前的人生线
	lobby_list = VBoxContainer.new()
	lobby_list.add_theme_constant_override("separation", 20)
	left.add_child(lobby_list)
	net.list_lifelines()
	Kit.rule(left, Color(P.INK, 0.25))
	_label(left, "服务器：%s" % ServerConfig.url(), 28, P.INK_SOFT)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 26)
	left.add_child(tools)
	_button(tools, "换手机找回", _show_recovery)
	_button(tools, "服务器设置", _show_server_settings)
	_quiet(left, "返回", _show_title)

	_gap(right, 24)
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "你的名字（最多 12 个字）"
	name_edit.max_length = 12
	right.add_child(name_edit)
	Kit.tint(_primary(right, "开一条新的人生线（我是青）", func(): net.create_lifeline(name_edit.text)), P.QING)
	_gap(right, 10)
	Kit.rule(right, Color(P.INK, 0.25))
	var code_edit := LineEdit.new()
	code_edit.placeholder_text = "输入 TA 发给你的 6 位配对码"
	code_edit.max_length = 6
	right.add_child(code_edit)
	code_edit.text_changed.connect(func(_t: String): _set_status(""))  # 「配对码是 6 位」别在改的时候还挂着
	Kit.tint(_primary(right, "加入（我是梅）", func(): net.join_lifeline(code_edit.text.strip_edges(), name_edit.text)), P.MEI)
	_status(right)


## 菜单里的「回大厅」：离开这条人生线（存档在服务器上，影子替你过着），回到挑人生线的那一页
func leave_to_lobby() -> void:
	var solo := net != null and (net.is_local() or solo_line)
	_leave_world()
	banner.visible = false
	if net != null:
		net.go_offline()
	if solo:
		_show_solo()
	else:
		_show_online()


func _show_server_settings() -> void:
	_show_screen("server", true, COLUMN_WIDTH)
	var panel := ServerSettings.new()
	panel.done.connect(func(changed: bool):
		if changed:
			_drop_net()
		# 从哪页点进来的回哪页（一个人过那页连不上时也有这个按钮）
		if _lobby_solo:
			_show_solo()
		else:
			_show_online())
	body.add_child(panel)


func _drop_net() -> void:
	if net != null:
		net.go_offline()
		net.queue_free()
		net = null


## 服务器地址 + 设置入口（大厅和连不上时都显示）
func _server_row(parent: Container) -> void:
	_label(parent, "服务器：%s" % ServerConfig.url(), 28, P.INK_SOFT)
	_button(parent, "服务器设置", _show_server_settings)


## 换手机找回：显示这台手机的找回码；或者输入旧手机的找回码
func _show_recovery() -> void:
	_show_screen("recovery")
	var cols := _columns(body, 1.0, 1.0)
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	_label(left, "换手机找回", 72)
	_label(left, "把下面的找回码记下来。换手机、卸载重装之后，在新手机上输入它，就能回到你们的人生线。", 34, P.INK_SOFT)
	# 和配对码一样，印在一张票上
	var ticket := Kit.card(Kit.accent, 40.0)
	left.add_child(ticket)
	var code_label := _label(ticket, "生成中……", 84, P.INK, HORIZONTAL_ALIGNMENT_CENTER)
	var copy_slot := VBoxContainer.new()
	left.add_child(copy_slot)
	_gap(right, 30)
	_label(right, "我是从旧手机过来的", 44)
	var edit := LineEdit.new()
	edit.placeholder_text = "输入旧手机上的 10 位找回码"
	edit.max_length = 12
	right.add_child(edit)
	_primary(right, "找回", func(): net.recover(edit.text))
	_status(right)
	_quiet(right, "返回", _show_online)
	var code: String = await net.recovery_code()
	if not is_instance_valid(code_label):
		return
	code_label.text = code if code != "" else "（生成失败）"
	if code != "":
		_button(copy_slot, "复制找回码", func():
			DisplayServer.clipboard_set(code)
			_set_status("已复制，存到备忘录里"))


func _on_recovered(ok: bool, text: String) -> void:
	_set_status(text)
	if ok:
		_show_online()


func _on_lifelines(items: Array) -> void:
	if lobby_list == null or not is_instance_valid(lobby_list):
		return
	_clear(lobby_list)
	if items.is_empty():
		return
	# 一个人过那页只列一个人过的线，联机大厅只列两个人的（网页版全是电脑陪着的，都列）
	if not net.is_local():
		items = items.filter(func(it): return bool(it.get("solo", false)) == _lobby_solo)
		if items.is_empty():
			return
	_label(lobby_list, "继续", 40, P.INK_SOFT)
	var last := net.last_lifeline()
	# 上次玩的放最上面
	items.sort_custom(func(a, b): return str(a.lifelineId) == last and str(b.lifelineId) != last)
	for it in items:
		var role := str(it.role)
		var nm: Dictionary = it.names if it.names is Dictionary else {}
		var me := str(nm.get(role, P.ROLE_NAME.get(role, role)))
		var other_role := "mei" if role == "qing" else "qing"
		var text := ""
		if not bool(it.paired):
			text = "%s · 等 TA 输入配对码 %s" % [me, str(it.code)]
		else:
			var where := "投胎中"
			if str(it.phase) == "life":
				where = str(it.label)
			elif str(it.phase) == "ended":
				where = "一生已经过完"
			text = "%s & %s · %s%s" % [me, str(nm.get(other_role, "")), legacy.life_text(it), where]
		var id := str(it.lifelineId)
		# 色块用这条人生线里自己的颜色：一眼看出当时是青还是梅
		Kit.tint(_button(lobby_list, text, func(): net.open_lifeline(id)), P.role_color(role))


func _on_net_opened(info: Dictionary) -> void:
	if info.get("matchId") == null and info.has("code"):
		_on_net_created(str(info.code), str(info.lifelineId))


func _on_partner_joined(_lifeline_id: String, partner_name: String) -> void:
	_set_status("%s 来了，正在进屋……" % (partner_name if partner_name != "" else "TA"))


func _on_connection_changed(is_online: bool) -> void:
	# 一个人过：人不在，房间里的日子停着（不是影子替你过）
	banner.text = "连接断了，正在重连……日子停着等你" if solo_line else "连接断了，正在重连……你的影子先替你过着"
	banner.visible = not is_online
	if is_online and world != null:
		_toast("连回来了")


func _on_net_failed(text: String) -> void:
	if screen.visible:
		_set_status(text)
	else:
		_toast(text)


func _on_net_created(code: String, lifeline_id: String) -> void:
	_show_screen("code")
	var cols := _columns(body, 1.15, 1.0)
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	_label(left, "把配对码发给 TA", 44, P.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	# 配对码印在一张票上
	var ticket := Kit.card(P.QING, 40.0)
	left.add_child(ticket)
	# 三个一组（「YA7 PCD」）：一个字一个空格的写法在 1920 宽的屏上会把最后一个字挤到第二行
	var shown_code := (code.substr(0, 3) + " " + code.substr(3)) if code.length() == 6 else code
	_label(ticket, shown_code, 130, P.QING, HORIZONTAL_ALIGNMENT_CENTER)
	_label(left, "TA 输入之后，这里会自己进屋", 34, P.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	_primary(right, "复制配对码", func():
		DisplayServer.clipboard_set(code)
		_set_status("已复制，去微信粘贴给 TA"))
	_button(right, "TA 已经输好了，进去", func(): net.open_lifeline(lifeline_id))
	_status(right)
	_quiet(right, "先回大厅", _show_online)


var _partner_online: Variant = null


func _on_presence(data: Dictionary) -> void:
	legacy.on_protocols(data.get("protocols"))
	var now_online := bool(data.online[_other()])
	# PRESENCE 每次有人进出房间都会广播，只在 TA 的状态真的变了时提示
	if _partner_online != null and now_online == _partner_online:
		return
	var first := _partner_online == null
	_partner_online = now_online
	if world != null and not offline_preview and not (first and now_online):
		_toast("TA 上线了" if now_online else "TA 下线了，TA 的影子会替 TA 过日子")


# ======================================================================
# 快照：决定现在该显示哪一页
# ======================================================================

func _on_snapshot(data: Dictionary) -> void:
	names = data.names
	_set_role(str(data.you))
	juice.on_snapshot(data)
	life = data.life
	var entries: Array = life.log if life.get("log") is Array else []
	_puppet_recent = entries.filter(func(e): return e is Dictionary and e.get("puppet") is Dictionary).slice(-2)
	_partner_online = bool(data.online[_other()])
	solo_line = data.get("solo") == true
	legacy.on_protocols(data.get("protocols"))
	match str(life.phase):
		"roll":
			_leave_world()
			last_world = {}  # 再来一世：上一世的属性、关口都不作数了
			_show_roll()
		"life":
			if world == null:
				_enter_world()
			else:
				_grow_up(LifeTime.at(int(life.get("turn", 0))))
			var w: Variant = life.get("world")
			if w is Dictionary:
				world.apply_snapshot_actors(w.get("actors"))
				last_world["minute"] = w.get("minute", 390)
				last_world["rest"] = w.get("rest", false)
				last_world["event"] = w.get("event")
				if w.has("slot"):
					last_world["slot"] = w.get("slot")  # 街上的钟夹在这一段里（_world_minute），别等第一条 WORLD
				_resume_event(w.get("event"))
			_refresh_hud()
			duet.on_snapshot()  # 我不在的时候影子替我选过的，现在问我
		"ended":
			_show_ending()


## 重连时如果正卡在一件事里：把选择框弹回来（选过了就显示「等 TA」）
func _resume_event(pe: Variant) -> void:
	if not pe is Dictionary or not pe.roles.has(my_role):
		_held_event = {}  # 我不在的时候影子替我选完了：压着的那件已经结了
		if modal.has_meta("waiting_event"):
			_close_modal()
		return
	if modal.visible and str(modal.get_meta("waiting_event", "")) == str(pe.eventId):
		return
	var mine: Variant = pe.get("mine")
	if mine == null:
		_on_event_started({"event": pe})
	else:
		_open_modal()
		modal.set_meta("waiting_event", pe.eventId)
		_pick_shown(str(mine), _option_text(pe.eventId, mine), pe.roles.has(_other()))


# ======================================================================
# 抽卡：家庭、天赋、属性
# ======================================================================

func _on_roll_state(data: Dictionary) -> void:
	# 只是谁换了手里的老物件：原地改那几行，不整页重画（不然页面会跳回顶上，出生证也会再落一回）
	var same: bool = _page_id == "roll" and legacy.same_cards(life.get("rolls"), data.rolls)
	life.rolls = data.rolls
	if data.get("cohort") is Dictionary:
		same = same and Era.cohort_lines(data.cohort) == Era.cohort_lines(life.get("cohort"))
		life.cohort = data.cohort
	if str(life.get("phase", "")) != "roll":
		return
	if same:
		legacy.refresh_roll()
	else:
		_show_roll()


func _show_roll() -> void:
	# TA 重抽、TA 定下来也会整页重画：那时候别把正在看上面出生证的人拽到底，滚回原处
	var keep := -1
	if _page_id == "roll" and body != null:
		var was := _scroll_of(body)
		if was != null:
			keep = was.scroll_vertical
	_show_screen("roll")
	var mine: Dictionary = life.rolls[my_role]
	var theirs: Dictionary = life.rolls[_other()]
	# 对门：我的出生证在左，TA 的在右
	var cols := _columns(body, 1.25, 1.0)
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	legacy.roll_head(left)
	_cohort_head(left)
	var card := _roll_card(left, my_role, mine, true)
	_drop_in(card)  # 每抽一次，新卡片"啪"地落下来
	_label(right, "对门是", 40, P.INK_SOFT)
	_roll_card(right, _other(), theirs, false)
	legacy.their_offer(right)
	_label(right, "TA 已经定下来了" if bool(theirs.confirmed) else "TA 还在犹豫", 30, P.INK_SOFT)
	_status(right)
	_gate_preview(right, mine, theirs)
	# 第二世起，我面前摆着的老物件在两栏下面通栏排开，定下来的按钮跟到它下面；头一世按钮就在出生证下面
	legacy.my_offer(body)
	var foot: Container = left
	if legacy.has_offer():
		foot = _columns(body, 1.25, 1.0)[0]  # 和出生证一样宽，对齐在我这一边
	var last: Control
	if bool(mine.confirmed):
		last = _label(foot, "就这样了。等 TA 也定下来……", 36, P.INK_SOFT)
	else:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 30)
		foot.add_child(row)
		var b := _button(row, "重新投胎 · 剩 %d 次" % int(mine.rerollsLeft), func(): net.reroll())
		b.disabled = int(mine.rerollsLeft) <= 0
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		_primary(row, "就这样，出生吧", func(): net.confirm_roll())
		last = row
	# 横屏界面高 1080（几乎所有手机），这页装不下：「就这样，出生吧」掉在折叠线下面，
	# 每重抽一次、点完出生整页重画又滚回顶上。我这张变了（头一回画、我重抽、我定下来）就把最底下这一行滚进来
	var sig := var_to_str(mine)
	if keep < 0 or sig != _roll_sig:
		_roll_sig = sig
		_scroll_into_view(last)
	else:
		_scroll_back(body, keep)
	# 这台手机上头一回投胎：先翻几张墨卡说说这辈子怎么过（ui/guide.gd 的 INTRO；看过就不再放，菜单里「怎么玩」能再看）
	if int(life.get("life", 1)) <= 1 and not bool(mine.confirmed):
		guide.intro()


## 菜单里的「怎么玩」
func show_intro() -> void:
	guide.intro(true)

## 滚动页上把某一行（通常是页脚的按钮）滚进画面；等容器排好版再滚
func _scroll_into_view(c: Control) -> void:
	await get_tree().process_frame
	if not is_instance_valid(c) or not c.is_inside_tree():
		return
	var sc := _scroll_of(c)
	if sc != null:
		sc.ensure_control_visible(c)


## 重画以后滚回原来的位置（等排好版、内容撑开了再滚，不然会被夹到顶上）
func _scroll_back(c: Control, v: int) -> void:
	await get_tree().process_frame
	if not is_instance_valid(c) or not c.is_inside_tree():
		return
	var sc := _scroll_of(c)
	if sc != null:
		sc.scroll_vertical = v


func _scroll_of(c: Node) -> ScrollContainer:
	var p := c.get_parent()
	while p != null and not (p is ScrollContainer):
		p = p.get_parent()
	return p as ScrollContainer


## 这一世两个人生在哪个年代（服务器 life.cohort）：同一年生，一个名字、一句小字。老服务器不发就不写
func _cohort_head(parent: Container) -> void:
	var lines := Era.cohort_lines(life.get("cohort"))
	if lines.is_empty():
		return
	var row := HBoxContainer.new()
	row.name = "Cohort"
	row.add_theme_constant_override("separation", 18)
	parent.add_child(row)
	Kit.chip(row, "同一年生", P.OVERLAP, 28)
	var nl := _label(row, str(lines[0]), 44, P.INK)
	nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if lines.size() > 1:
		_label(parent, str(lines[1]), 28, P.INK_SOFT)


## 投胎页右下：这一把抽出来的本事，头一道关（六岁上小学）上够不够得着。抽卡的好坏一眼就有了着落，
## 落地以后 HUD 上那条纸带接着说的就是这几条线。实心点是我，空心点是 TA
func _gate_preview(parent: Container, mine: Dictionary, theirs: Dictionary) -> void:
	var gate: Dictionary = {}
	for id in events_by_id:
		var ev: Dictionary = events_by_id[id]
		if str(ev.get("kind", "")) != "milestone" or ev.get("age") == null:
			continue
		var lined := false
		for o in ev.get("options", []):
			if o is Dictionary and o.get("min") != null and not o.has("requires"):
				lined = true
		if lined and (gate.is_empty() or int(ev.age) < int(gate.age)):
			gate = ev
	if gate.is_empty():
		return
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	parent.add_child(head)
	Kit.chip(head, "头一道关", P.INK, 26)
	var t := _label(head, "%d 岁 · %s" % [int(gate.age), str(gate.get("title", ""))], 30)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var mine_c := P.role_color(my_role)
	var their_c := P.role_color(_other())
	for o in gate.get("options", []):
		if not o is Dictionary or o.get("min") == null or o.has("requires"):
			continue
		var w: Dictionary = o.score if o.get("score") is Dictionary else _dict(gate.get("score"))
		var keys: Array = []
		for k in w:
			if not k in ["body", "mind", "charm", "luck"]:
				keys = []
				break
			keys.append(P.STAT_NAME[k])
		if keys.is_empty():
			continue
		var need := int(floor(float(o.min) * 10.0 + 0.001))
		var have := _roll_points(mine, w)
		var short_text := str(o.get("text", "")).split("，")[0]
		var line := {"id": str(o.id), "text": short_text, "by": "和".join(keys), "unit": "分", "have": have, "need": need, "ok": have >= need}
		parent.add_child(GoalRow.new(line, float(_roll_points(theirs, w)), mine_c, their_c, true))


## 投胎时的四项（0~10 的整数）按关口的权重折成百分制
func _roll_points(r: Dictionary, w: Dictionary) -> int:
	var st: Dictionary = _dict(r.get("stats"))
	var total := 0.0
	for k in w:
		total += float(w[k]) * float(st.get(k, 0))
	return int(floor(total * 10.0 + 0.001))


## 卡片从上面一点落到它本来的位置。等容器排好版再动：位置是相对它自己该在的地方算的，
## 不然会把卡片挪到页面最顶上，盖住页头
func _drop_in(card: Control) -> void:
	card.modulate.a = 0.0
	await get_tree().process_frame
	if not is_instance_valid(card) or not card.is_inside_tree():
		return
	var y0 := card.position.y
	var box := card.get_parent() as Container
	var tw := card.create_tween().set_parallel(true)
	tw.tween_property(card, "modulate:a", 1.0, 0.2)
	tw.tween_method(func(v: float): card.position.y = y0 + v, -28.0, 0.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func(): box.queue_sort())  # 落的时候版面要是又变了，最后按容器的摆


## 一张"出生证"：色条上是名字和人家，下面是家境、天赋（盖的章）、四项属性
func _roll_card(parent: Container, role: String, r: Dictionary, full: bool) -> Control:
	var fam: Dictionary = families.get(r.familyId, {})
	var tal: Dictionary = talents.get(r.talentId, {})
	var color := P.role_color(role)
	var card := Kit.card(color, 44.0 if full else 34.0, true, 12.0 if full else 9.0)
	parent.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 22 if full else 14)
	card.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	col.add_child(head)
	Kit.chip(head, str(names.get(role, P.ROLE_NAME[role])), color, 40 if full else 30)
	var fam_label := _label(head, str(fam.get("name", r.familyId)), 50 if full else 36)
	fam_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_label(col, "%s · 零花钱 %d 块" % [P.WEALTH_NAME[int(fam.get("wealth", 1))], int(fam.get("money", 0))], 30, P.INK_SOFT)
	legacy.house_line(col, r)
	if full:
		_label(col, str(fam.get("desc", "")), 36)
		Kit.rule(col, Color(P.INK, 0.25))
	# 天赋：一枚梅红的章
	var stamp := HBoxContainer.new()
	stamp.add_theme_constant_override("separation", 20)
	col.add_child(stamp)
	var seal := Label.new()
	seal.text = str(tal.get("name", r.talentId))
	seal.add_theme_font_size_override("font_size", 34 if full else 28)
	seal.add_theme_color_override("font_color", P.MEI)
	var seal_box := StyleBoxFlat.new()
	seal_box.bg_color = Color(P.MEI, 0.08)
	seal_box.border_color = P.MEI
	seal_box.set_border_width_all(3)
	seal_box.set_corner_radius_all(4)
	seal_box.content_margin_left = 16
	seal_box.content_margin_right = 16
	seal_box.content_margin_top = 6
	seal_box.content_margin_bottom = 8
	seal.add_theme_stylebox_override("normal", seal_box)
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seal.rotation = -0.035
	stamp.add_child(seal)
	if full:
		var tal_desc := _label(stamp, str(tal.get("desc", "")), 30, P.INK_SOFT)
		tal_desc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_child(Kit.StatDots.new(r.stats, color, not full))
	return card


# ======================================================================
# 河畔里
# ======================================================================

func _enter_world() -> void:
	legacy.close_ledger()
	_page("world")
	screen.visible = false
	modal.visible = false
	day_card = null
	hud.visible = true
	world = WorldView.new()
	add_child(world)
	world.setup(content, my_role, names)
	var t := LifeTime.at(int(life.get("turn", 0)))
	_stage_shown = str(t.stage)
	world.set_stage(_stage_shown)
	world.set_look(_era_look())
	world.age = int(t.age)
	Money.set_age(int(t.age))
	world.set_home_look(_home_wealth(), Era.decade(_era_now()))
	world.net = null if offline_preview else net
	world.move_report.connect(_on_move_report)
	world.note.connect(_toast)
	_layout_hud()
	_refresh_hud()
	if not offline_preview:
		guide.enter()


func _leave_world() -> void:
	if sysmenu != null:
		sysmenu.close_studio()
	offline_preview = false
	_held_event = {}
	_held_logs.clear()
	day_card = null  # 卡还挂着就走了：不清的话回来以后飘字、搭伴印一直以为有卡开着，全哑了
	last_world = {}  # 换一条人生线进来别先用上一条的 HUD、年代
	_did_seen.clear()  # 换一条人生线进来，那边的序号和这边不相干
	_say_seen = -1
	_say = {}
	if world != null:
		world.queue_free()
		world = null
	hud.visible = false
	gestures.reset()
	promises.reset()
	hud.partner = {}
	hud.pointer = {}
	_era_queue.clear()


## 十八岁那张过场卡上多交代的一句：兜里的零花钱换成折子，数从此按年写（ui/money.gd，docs/MONEY.md）
const MONEY_NOTE := "家里把折子交到你手上。往后一天富余一块，折子上一年多三百。"


## 人生阶段变了：整版墨盖下来，写上年纪，盖住的时候换外观和纸色
func _grow_up(t: Dictionary) -> void:
	var stage := str(t.stage)
	if world == null or stage == _stage_shown:
		return
	_stage_shown = stage
	fx.stage_card("%d 岁" % int(t.age), _era_name(stage), P.INK, func():
		if world != null:
			world.set_stage(stage)
			world.set_look(_era_look()), MONEY_NOTE if stage == "young" else "")


## 两家的家境（屋里怎么摆）：0 清贫 1 小康 2 殷实，看投的那户人家（WEALTH_NAME 一样的读法）。
## 家道中落（fam_fallen）以后按小康算，和服务器 home.ts 一致
func _home_wealth() -> Dictionary:
	var out := {}
	for r in ["qing", "mei"]:
		var p := _dict(_dict(life.get("persons")).get(r))
		var fid: Variant = p.get("familyId")
		if fid == null:
			fid = _dict(_dict(life.get("rolls")).get(r)).get("familyId")
		var w := int(_dict(families.get(str(fid), {})).get("wealth", 1))
		var flags: Variant = p.get("flags")
		if w == 2 and flags is Array and (flags as Array).has("fam_fallen"):
			w = 1
		out[r] = clampi(w, 0, 2)
	return out


## 现在的年代（WORLD 的 era 新一点，没有就看 life view 的；老服务器两边都没有）
func _era_now() -> Dictionary:
	return Era.era_of(last_world, life)


## 街景 / 远景 / 声景用哪一套：有 era.look 用它，没有照人生阶段
func _look_now(stage: String) -> String:
	return Era.look_for(stage, _era_now())


## 服务器给的 era.look（认得的键）；没有是空的，世界就照人生阶段画
func _era_look() -> String:
	return Era.look_for("", _era_now())


## 过场卡上的小字。服务器给了年代名（era.decade）就用它；
## 不然地标线程的 data/street.json 里有五个年代的名字就用它，没有就写人生阶段
func _era_name(stage: String) -> String:
	var dn := Era.decade(_era_now())
	if dn != "":
		return dn
	var path := "res://data/street.json"
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary and parsed.has("eras"):
			var eras: Variant = parsed.eras
			var era: Variant = null
			if eras is Dictionary:
				era = eras.get(stage)
			elif eras is Array:
				for e in eras:
					if e is Dictionary and (e.get("stage") == stage or e.get("id") == stage):
						era = e
			if era is Dictionary and era.has("name"):
				return str(era.name)
			if era is String:
				return era
	return str(Hud.STAGE_NAME.get(stage, ""))


func _refresh_hud() -> void:
	var t := LifeTime.at(int(life.get("turn", 0)))
	hud.time_label = Era.hud_label(str(t.label), _era_now())
	hud.stage = str(t.stage)
	Money.set_age(int(t.age))
	if world != null:
		world.age = int(t.age)
		# 年代换了（九十年代 → 千禧年头上）：街上换一套，印一回。正在长大的墨卡下面就等它揭开时一起换
		if not fx.is_busy() and str(t.stage) == _stage_shown:
			var look := _look_now(_stage_shown)
			if look != world.scene_look():
				world.set_look(_era_look())
				fx.print_in(0.8)
		world.set_season(LifeTime.season_of(int(life.get("turn", 0))), int(life.get("turn", 0)))
		world.set_home_look(_home_wealth(), Era.decade(_era_now()))
	if offline_preview:
		hud.tag = "预览"
		hud.needs = {}
		hud.bond = {}
		hud.money = -1
		hud.note = ""
		hud.story = {}
		hud.kid = {}
		goal_panel.visible = false
		stat_strip.visible = false
		return
	hud.minute = _shown_minute()
	if world != null and not offline_preview:
		world.set_minute(_world_minute(hud.minute))
	hud.slot_name = str(WorldView.SLOTS[world.slot][2]) if world != null else ""
	hud.playing = bool(last_world.get("playing", false))
	# 日历牌色条上的那个词：今天要去哪（上学 / 上班 / 出摊），不用去就是休息
	var my_track: Dictionary = _dict(_dict(last_world.get("tracks")).get(my_role))
	var duty: Dictionary = _dict(my_track.get("duty"))
	hud.tag = str(duty.get("label", "")) if not duty.is_empty() else ("休息" if bool(last_world.get("rest", false)) and int(t.age) >= 6 else "")
	_refresh_goal(my_track)
	hud.note = _ping_text()
	var needs: Dictionary = last_world.get("needs", {}).get(my_role, {})
	if needs.is_empty() and life.get("persons") != null:
		needs = life.persons[my_role].needs
	hud.needs = needs
	hud.money = float(last_world.get("money", {}).get(my_role, 0))
	var my_stats: Dictionary = _dict(_dict(last_world.get("stats")).get(my_role))
	stat_strip.stats = my_stats
	stat_strip.fine = _dict(_dict(last_world.get("fine")).get(my_role))
	stat_strip.color = P.role_color(my_role)
	stat_strip.visible = not my_stats.is_empty() and hud.visible
	hud.bond = last_world.get("bond", life.get("bond", {}))
	var st: Dictionary = _dict(last_world.get("story"))
	hud.story = {} if st.is_empty() else {"chapter": st.get("chapter", 0), "title": st.get("title", ""), "next": _dict(st.get("next")).get(my_role), "force": st.get("force", false)}
	hud.kid = _kid_of(my_role)
	if world != null:
		world.kid_age = int(hud.kid.get("age", 0)) if not hud.kid.is_empty() else -1


## 某个人的孩子（WORLD actors[role].kid：{ name, age, stats, shared }，没孩子不发，见 docs/FAMILY.md）
func _kid_of(role: String) -> Dictionary:
	return _dict(_dict(_dict(last_world.get("actors")).get(role)).get("kid"))


## 对门的牌（HUD 右上）和屏幕边上的箭头：TA 在哪、在做什么；走出画面了就指个方向。每帧算一次
func _refresh_partner() -> void:
	var other: Variant = world.actors.get(_other())
	hud.speech = {}
	var call := gestures.away_card()
	if not call.is_empty():
		hud.partner = call
		hud.pointer = {}
		return
	# 不在我这张图上（我在楼里、TA 下楼了）：人看不见，牌子照样写 TA 在哪、在做什么（原来整张牌都没了，不知道 TA 去哪了）
	var srv: Dictionary = _dict(_dict(last_world.get("actors")).get(_other()))
	var elsewhere: bool = other != null and not other.visible and srv.has("x")
	if offline_preview or other == null or not (other.visible or elsewhere):
		hud.partner = {}
		hud.pointer = {}
		return
	var online: bool = _partner_online == true
	var where := world.place_name(Vector2(float(srv.x), float(srv.y)) if elsewhere else other.position, _other())
	var big := where
	var small := "闲着" if online else "影子替 TA 过着"
	var decided := _ready_of(_other()) and not world.playing
	if decided and other.action_label == "" and not other.asleep:
		big = "这一段歇着"
		small = where
	elif other.asleep:
		big = "睡着了"
		small = where
	elif other.action_label != "":
		big = other.action_label
		small = ("和你搭伴 · " if other.together else "") + where
	if decided:
		small = "定了 · " + small
	var color := P.role_color(_other())
	var their_name := str(names.get(_other(), "TA"))
	hud.partner = {"name": their_name, "color": color, "online": online, "big": big, "small": small}
	# 走出画面了：沿着「屏幕中心 → TA」这条线，贴到边上
	var said := "" if _say.is_empty() or modal.visible or Time.get_ticks_msec() > int(_say.get("until", 0)) else str(_say.get("text", ""))
	if elsewhere:
		# 隔着一张图说的话：纸条挂在牌子底下
		hud.pointer = {}
		if said != "":
			var card := hud.them_rect()
			# 相机、菜单和打招呼都在牌子下沿，纸条再让一行
			var top := hud.right_slot_top() + SystemMenu.BUTTON_SIZE.y + 6.0
			if gestures.tray.visible:
				top += gestures.tray.get_rect().end.y - SystemMenu.BUTTON_SIZE.y
			var keep := Rect2(0, 0, card.end.x + Speech.MARGIN, ui.size.y)
			hud.speech = {"text": said, "at": Vector2(card.get_center().x, top).round(), "side": Vector2.DOWN, "color": color, "view": keep}
		return
	var at: Vector2 = world.get_canvas_transform() * other.global_position
	var view := Rect2(Vector2.ZERO, ui.size)
	if view.grow(-20.0).has_point(at) or modal.visible:
		hud.pointer = {}
		if said != "":
			# 人在画面里：纸条冒在头顶上（让开做事时头上那个小气泡）
			var lift := 84.0 if other.action_label != "" else 50.0  # 正做着事的，头上还有「……中」那行字和小气泡
			var head: Vector2 = world.get_canvas_transform() * (other.global_position - Vector2(0, other._height() + lift))
			hud.speech = {"text": said, "at": head.round(), "side": Vector2.UP, "color": color}
		return
	var box_top := maxf(hud.stats_top() + StatStrip.SIZE.y, hud.kid_rect().end.y) + 24.0  # 让开左上的成长账、孩子的小牌
	var box := Rect2(70.0 + hud.inset.x, box_top, ui.size.x - 140.0 - hud.inset.x - hud.inset.y, ui.size.y - 70.0 - box_top)
	var c := view.get_center()
	var d := at - c
	var k := 1.0
	if absf(d.x) > 0.01:
		k = minf(k, ((box.end.x if d.x > 0.0 else box.position.x) - c.x) / d.x)
	if absf(d.y) > 0.01:
		k = minf(k, ((box.end.y if d.y > 0.0 else box.position.y) - c.y) / d.y)
	var edge := c + d * k
	# 别钻到行动按钮底下
	var corner_x := slot_btn.position.x if slot_btn.visible else action_btn.position.x
	if action_btn.visible and edge.x > corner_x - 70.0 and edge.y > action_btn.position.y - 70.0:
		edge.y = action_btn.position.y - 70.0
	hud.pointer = {"at": edge.round(), "dir": d.normalized().snappedf(0.02), "color": color, "name": their_name}
	if said != "":
		# 走出画面了：纸条贴在屏幕边那个圆的里侧
		var inward := -d.normalized()
		var side := Vector2(signf(inward.x), 0.0) if absf(inward.x) >= absf(inward.y) else Vector2(0.0, signf(inward.y))
		hud.speech = {"text": said, "at": (edge + side * 40.0).round(), "side": side, "color": color}


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


## 属性按百分制给人看（服务器里是 0~10，关口的线也是这么换的：sim.ts → lifePoints）
static func _points(v: Variant) -> int:
	return int(floor(float(v) * 10.0 + 0.001))


func _refresh_goal(my_track: Dictionary) -> void:
	var goals: Dictionary = _dict(last_world.get("goals"))
	goal_panel.visible = last_world.has("goals") and hud.visible
	goal_panel.goal = goals.get(my_role)
	goal_panel.their_goal = goals.get(_other())
	goal_panel.my_color = P.role_color(my_role)
	goal_panel.their_color = P.role_color(_other())
	goal_panel.their_name = str(names.get(_other(), "TA"))
	goal_panel.eff = float(_dict(last_world.get("eff")).get(my_role, 1.0))
	goal_panel.track = str(my_track.get("label", ""))
	goal_panel.stats = _dict(_dict(last_world.get("stats")).get(my_role))
	if world != null:
		world.goal_keys = goal_keys(goal_panel.goal, events_by_id)


## 纸带上正盯着的那条线看哪几项（mind / body / charm）：地上能长这几项的点位，标签用自己的颜色写「长魅力」
static func goal_keys(goal: Variant, evs: Dictionary) -> Array:
	var line := GoalPanel.target_line(goal)
	if line.is_empty() or bool(line.get("ok", false)):
		return []
	var ev: Dictionary = _dict(evs.get(str(goal.get("id", ""))))
	var w: Dictionary = _dict(ev.get("score"))
	for o in ev.get("options", []):
		if o is Dictionary and str(o.get("id", "")) == str(line.id) and o.get("score") is Dictionary:
			w = o.score
	var out: Array = []
	for k in ["mind", "body", "charm"]:
		if float(w.get(k, 0.0)) > 0.0:
			out.append(k)
	return out


## 点开目标纸带：这一关所有的线，两个人各在哪；下面是三项属性和「怎么长得快」
func _show_goal_detail() -> void:
	if modal.visible or world == null:
		return
	var goals: Dictionary = _dict(last_world.get("goals"))
	var mine: Variant = goals.get(my_role)
	var theirs: Variant = goals.get(_other())
	var stats: Dictionary = _dict(last_world.get("stats"))
	var my_c := P.role_color(my_role)
	var their_c := P.role_color(_other())
	# 左边是这一关所有的线，右边是三项属性和「怎么长得快」
	_open_modal(MODAL_WIDE)
	var cols := _columns(modal_body, 1.2, 1.0, 64)
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	left.add_theme_constant_override("separation", 14)
	right.add_theme_constant_override("separation", 14)
	if mine is Dictionary:
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 16)
		left.add_child(head)
		var is_wish := bool(mine.get("wish", false))  # 关口都过完了，纸带上摆的是心愿（服务器 wish.ts）
		Kit.chip(head, "心愿" if is_wish else "下一个关口", my_c)
		var when := _label(head, WishCard.tally(mine) if is_wish else "%d 岁 · %s" % [int(mine.age), GoalPanel.turns_text(int(mine.turns))], 30, P.INK_SOFT)
		when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_label(left, "心里搁着的事" if is_wish else str(mine.title), 64)
		Kit.rule(left)
		for l in mine.lines:
			left.add_child(GoalRow.new(l, -1.0 if is_wish else GoalPanel.their_have(theirs if theirs is Dictionary and theirs.id == mine.id else null, str(l.id)), my_c, their_c))
			if is_wish:
				_label(left, str(l.get("from", "")), 26, P.INK_SOFT)
				continue
			# 到时候谁能拉谁（考前就摆出来：要不要赌这一条，押时间时就能想）
			var same: Variant = theirs if theirs is Dictionary and theirs.id == mine.id else null
			var tl: Dictionary = GoalPanel.their_line(same, str(l.id))
			if l.get("pull") is Dictionary:
				_label(left, Pull.mine(l.pull, str(names.get(_other(), P.ROLE_NAME[_other()]))), 26, my_c.darkened(0.25))
			elif tl.get("pull") is Dictionary:
				_label(left, Pull.theirs(tl.pull, str(names.get(_other(), P.ROLE_NAME[_other()]))), 26, their_c.darkened(0.25))
		if theirs is Dictionary and theirs.id != mine.id:
			_label(left, "%s 要过的是另一关：%s。" % [_role_text(_other()), str(theirs.title)], 30, P.INK_SOFT)
		# 关口还在前头的时候，心愿挂在这道关上：摆在关口的线底下
		var wishes := WishCard.of(mine) if not is_wish else {}
		if not wishes.is_empty():
			Kit.rule(left)
			var wh := HBoxContainer.new()
			wh.add_theme_constant_override("separation", 16)
			left.add_child(wh)
			Kit.chip(wh, "心愿", my_c)
			var wt := _label(wh, WishCard.tally(wishes), 30, P.INK_SOFT)
			wt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			for wl in wishes.get("lines", []):
				left.add_child(GoalRow.new(wl, -1.0, my_c, their_c, true))
	else:
		Kit.chip(left, "往后的日子", my_c)
		_label(left, "没有非过不可的关了", 56)
	PromiseCard.build_open(left, PromiseCard.open_of(last_world))  # 拉上了还没到岁数的钩
	var mine_stats: Dictionary = _dict(stats.get(my_role))
	var their_stats: Dictionary = _dict(stats.get(_other()))
	Kit.chip(right, "现在的本事", P.INK)
	for k in ["body", "mind", "charm"]:
		if not mine_stats.has(k):
			continue
		var row := {"id": k, "text": P.STAT_NAME[k], "by": "", "unit": "分", "have": _points(mine_stats[k]), "need": 0, "ok": true}
		right.add_child(GoalRow.new(row, float(_points(their_stats[k])) if their_stats.has(k) else -1.0, my_c, their_c))
	_label(right, "实心的点是你，空心的是%s。两个人在同一个地方做同一件事，都长得快一半；心情好的时候学得快，饿着困着学不进去。" % str(names.get(_other(), "TA")), 28, P.INK_SOFT)
	_gap(right, 6)
	_primary(right, "知道了", _close_modal)
	_gap(modal_body, 4)


func _on_world_state(data: Dictionary) -> void:
	last_world = data
	# 压着的那件事：EVENT 之后到的 WORLD 里没有它了（TA 先选完、影子替我选了），就是结了，关卡时别再弹
	if not _held_event.is_empty():
		var live: Variant = data.get("event")
		if not (live is Dictionary and str(live.get("eventId", "")) == str(_dict(_held_event.get("event")).get("eventId", "-"))):
			_held_event = {}
	juice.on_world(data)
	tandem.on_world(data)
	promises.on_world(data)
	if world != null:
		world.apply_world(data)
		_check_did(data)
		_check_say(data)
		_refresh_hud()
		if modal.visible:
			var bill := modal_body.get_node_or_null("PuppetBill") as PuppetBill
			if bill != null:
				bill.refresh(self, _puppet_recent)
	var ev: Variant = data.get("event")
	if ev != null and modal.visible and modal.has_meta("waiting_event"):
		var s := modal_body.get_node_or_null("Status") as Label
		if s != null and ev.roles.has(_other()):
			s.text = "TA 已经选好了" if ev.chosen[_other()] else "TA 还在想……"


# ======================================================================
# 事件
# ======================================================================

func _on_event_started(data: Dictionary) -> void:
	var pe: Dictionary = data.event
	if not pe.roles.has(my_role):
		# 开着弹窗（日结卡、自己的事件）时不说：那时提示条只能贴到顶上，正好盖住纸带；对门卡上看得见 TA 在忙
		if not modal.visible:
			_toast("TA 那边好像遇到了一件事……")
		return
	if day_card != null and modal.visible:
		_held_event = data
		return
	var ev: Dictionary = events_by_id.get(pe.eventId, {})
	var mirror: bool = pe.kind == "mirror"
	if pe.kind == "milestone":
		_show_milestone(pe, ev, _dict(data.get("locks", pe.get("locks"))), _dict(data.get("pulls", pe.get("pulls"))))
		return
	# 要两个人同时动手的事：不摆选项，摆台子（一人一头，数到三）
	if TandemUI.handles(pe, ev):
		tandem.show(pe, ev)
		return
	# 主线的选项有门槛：家里给不了的那条不摆出来，积蓄不够的灰着写差多少（服务器在 locks 里说）
	var my_locks: Dictionary = _dict(_dict(data.get("locks", pe.get("locks"))).get(my_role))
	var opts: Array = story_options(ev, my_locks)
	_open_modal(_options_width(opts.size()))
	modal.set_meta("waiting_event", pe.eventId)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	modal_body.add_child(head)
	if ev.has("chapter"):
		var ch: Dictionary = _list_at(_dict(content.get("story")).get("chapters", []), int(ev.chapter) - 1)
		Kit.chip(head, "%s · %s" % [Hud.story_text({"chapter": ev.chapter})[0], str(ch.get("title", ""))], P.INK)
	if mirror:
		Kit.chip(head, "默契时刻 · 不要商量", P.role_color(my_role))
	_head_when(head)
	_label(modal_body, str(ev.get("title", "")), P.FS_TITLE + 4)
	Kit.rule(modal_body)
	_label(modal_body, str(ev.get("text", "")), P.FS_BODY + 2, P.INK)
	_gap(modal_body, 4)
	# 选项并排：一张张票摆在正文下面
	var grid := _options(modal_body, opts.size())
	for o in opts:
		var oid: String = o.id
		var otext: String = o.text
		if my_locks.has(oid):
			var b := _option(grid, "%s\n%s" % [otext, str(my_locks[oid])], func(): pass)
			b.disabled = true
		else:
			_option(grid, otext, _pick.bind(oid, otext, mirror))
	_gap(modal_body, 4)


## 摆出来的选项：带标记门槛、又走不了的（不是给这户人家留的）不摆；只是钱不够的摆着，灰的。
## 自己写了 lock 那句的（「你不会水」，content/events/skills.yaml）也摆着、灰的：让人知道有这条路，差的是一样学得来的本事
static func story_options(ev: Dictionary, locks: Dictionary) -> Array:
	var out: Array = []
	for o in ev.get("options", []):
		var rq: Dictionary = o.get("requires", {}) if o.get("requires") is Dictionary else {}
		var by_flag: bool = not (rq.get("flags", []) as Array).is_empty() or not (rq.get("notFlags", []) as Array).is_empty()
		if locks.has(str(o.id)) and by_flag and str(o.get("lock", "")) == "":
			continue
		out.append(o)
	return out


static func _list_at(list: Variant, i: int) -> Dictionary:
	if list is Array and i >= 0 and i < list.size() and list[i] is Dictionary:
		return list[i]
	return {}


## 关口上摆出来的路：写了 hide 的（升迁关上别的行当的路）标记不对就不摆，锁着的理由正是它的 lock 那句；
## 只是分数、积蓄不够的照旧灰着摆出来。没写 hide 的路（接班、托关系）照旧灰着给人看见
static func milestone_options(ev: Dictionary, locks: Dictionary) -> Array:
	var out: Array = []
	for o in ev.get("options", []):
		if o.get("hide", false) and str(locks.get(str(o.id), "")) == str(o.get("lock", "这条路不是给你留的")):
			continue
		out.append(o)
	return out


## 人生关口：够不着的路是灰的，写着差多少；够得着的路上写着对门走不走得了。
## 这是整个游戏里最重的一次选择：分数是平时一天天攒的，路是自己挑的，可以为了对门走低的那条。
func _show_milestone(pe: Dictionary, ev: Dictionary, locks: Dictionary, pulls: Dictionary = {}) -> void:
	_flush_era()  # 同一天来的年代大事先弹，盖在关口上面：先知道线为什么挪了，再选路
	var both: bool = pe.roles.has(_other())
	var opts: Array = milestone_options(ev, _dict(locks.get(my_role)))
	_open_modal(_options_width(opts.size()))
	modal.set_meta("waiting_event", pe.eventId)
	# 只有一条路可走的人，服务器已经替他定了：直接显示结果，等对门
	var fixed: Variant = _dict(pe.get("choices")).get(my_role, pe.get("mine"))
	if fixed != null:
		_pick_shown(str(fixed), _option_text(pe.eventId, fixed), both)
		return
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	modal_body.add_child(head)
	Kit.chip(head, "人生关口", P.INK)
	var sub := _label(head, "各选各的，可以商量" if both else "这一关只有你过", P.FS_LABEL, P.INK_MID)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sub.autowrap_mode = TextServer.AUTOWRAP_OFF
	_head_when(head)
	_label(modal_body, str(ev.get("title", "")), P.FS_TITLE + 4)
	Kit.rule(modal_body)
	_label(modal_body, str(ev.get("text", "")), P.FS_BODY + 2, P.INK)
	var luck := float(_dict(pe.get("swing")).get(my_role, 0.0))
	var swing := int(round(luck * 10.0))
	if swing != 0:
		_label(modal_body, "今天发挥得%s，%s %d 分。" % ["不错" if swing > 0 else "不大好", "多了" if swing > 0 else "少了", absi(swing)], 30, P.INK_SOFT)
	# 默契托住的分：已经算在上面的数里了，这里只是告诉他是谁托的
	var steady := int(round(float(_dict(pe.get("steady")).get(my_role, 0.0)) * 10.0))
	if steady > 0:
		_label(modal_body, "知道%s就在外头等着，心里踏实，少丢了 %d 分。" % [str(names.get(_other(), "TA")), steady], 30, P.INK_SOFT)
	_gap(modal_body, 4)
	var my_locks: Dictionary = _dict(locks.get(my_role))
	var their_locks: Dictionary = _dict(locks.get(_other()))
	var my_pulls: Dictionary = _dict(pulls.get(my_role))
	var their_pulls: Dictionary = _dict(pulls.get(_other()))
	var their_name := str(names.get(_other(), "TA"))
	# 拉一把（server/src/pull.ts）：差几分的路，对门有富余就拉得过去，要两个人都走这条
	if not my_pulls.is_empty() or not their_pulls.is_empty():
		_label(modal_body, Pull.headline(my_pulls, their_pulls, their_name), 30, P.role_color(_other() if not my_pulls.is_empty() else my_role))
	# 几条路并排摆着：够不着的是灰的，写着差多少；够得着的下面写对门走不走得了
	var grid := _options(modal_body, opts.size())
	var goals: Dictionary = _dict(last_world.get("goals"))
	var my_goal: Dictionary = _dict(goals.get(my_role))
	var their_goal: Dictionary = _dict(goals.get(_other()))
	for o in opts:
		var oid: String = o.id
		var otext: String = o.text
		var gated: bool = o.has("min") or o.has("cost")
		var b: Button
		if my_locks.has(oid) and my_pulls.has(oid):
			b = _option(grid, "%s\n%s" % [otext, Pull.mine(_dict(my_pulls[oid]), their_name)], _pick_path.bind(oid, otext, both))
		elif my_locks.has(oid):
			b = _option(grid, "%s\n%s" % [otext, str(my_locks[oid])], func(): pass)
			b.disabled = true
		else:
			var note := ""
			if their_pulls.has(oid):
				note = "\n" + Pull.theirs(_dict(their_pulls[oid]), their_name)
			elif both and gated:
				note = ("\n%s 够不着这条" if their_locks.has(oid) else "\n%s 也走得了") % their_name
			b = _option(grid, otext + note, _pick_path.bind(oid, otext, both))
		_path_ruler(b, my_goal, their_goal, pe, oid, my_locks.has(oid), their_locks.has(oid), opts.size() > 6)
	_gap(modal_body, 4)


## 弹窗头一行最右边：这是哪一天（「7 岁 · 立夏」），像日记本页眉
func _head_when(head: HBoxContainer) -> void:
	var when := str(hud.time_label) if hud != null else ""
	var room := Control.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(room)
	if when != "":
		var l := _label(head, when, P.FS_LABEL, P.INK_MID, HORIZONTAL_ALIGNMENT_RIGHT)
		l.size_flags_horizontal = Control.SIZE_SHRINK_END
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_OFF


## 路票底下垫一把小尺：这条路的线、我到哪了、对门到哪了（只有带分数线的路才有）。
## 尺上的点要和锁上那句话对得上：服务器锁路时用的是「本事 + 今天的发挥」（lifeOptionLock），
## lifeGoal 的 have 不带发挥，这里补上 swing；再以锁为准夹一下：锁着的点不过旗，没锁的点不落在旗前。
## compact：路多（超过 6 条）时票不另加高，尺子压进票底下一窄条，只给字让出这一条
func _path_ruler(b: Button, my_goal: Dictionary, their_goal: Dictionary, pe: Dictionary, option_id: String,
		locked: bool, their_locked: bool, compact: bool) -> void:
	var event_id := str(pe.get("eventId", ""))
	if str(my_goal.get("id", "")) != event_id:
		return
	var line: Dictionary = {}
	for l in my_goal.get("lines", []):
		if l is Dictionary and str(l.get("id", "")) == option_id:
			line = l.duplicate()
	if line.is_empty() or float(line.get("need", 0)) <= 0.0 or str(line.get("unit", "分")) != "分":
		return
	var swing: Dictionary = _dict(pe.get("swing"))
	if str(line.get("by", "")).contains("亲近"):  # 看亲近原数的线不算发挥（sim.ts lifeScoreRaw）
		swing = {}
	line["have"] = path_have(float(line.get("have", 0)), float(swing.get(my_role, 0.0)), float(line.need), locked)
	var theirs := GoalPanel.their_have(their_goal if str(their_goal.get("id", "")) == event_id else null, option_id)
	if theirs >= 0.0:
		theirs = path_have(theirs, float(swing.get(_other(), 0.0)), float(line.need), their_locked)
	var r := PathRuler.new(line, theirs, P.role_color(my_role), P.role_color(_other()), b.disabled)
	r.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	r.offset_left = 34
	r.offset_right = -30
	r.offset_top = -34 if compact else -46
	r.offset_bottom = -6 if compact else -14
	b.add_child(r)
	if not compact:
		b.custom_minimum_size.y = 168
	var lift := 12.0 if compact else 20.0
	for c in b.get_children():  # 甲乙丙那枚印跟着字往上挪，别落在尺子上
		if c is Label:
			c.offset_top -= lift
			c.offset_bottom -= lift
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb: StyleBox = b.get_theme_stylebox(st)
		if sb != null:
			sb.content_margin_bottom = 34.0 if compact else 52.0


## 路票尺子上的点：本事加今天的发挥（swing 是属性单位，×10 是分），再以锁为准
## 锁着又不够线：是分数锁，最多画到旗前一格。锁着但分数够：锁的是标记、家底或花销，照实画在旗后，让锁上那句话去解释。
## 没锁：分数一定够，往上夹到线（差得多了说明 line 和锁算的不是一个数，报一声）。
static func path_have(have: float, swing: float, need: float, locked: bool) -> float:
	var v := have + swing * 10.0
	if locked:
		return v if v >= need else minf(v, need - 1.0)
	if v < need - 3.0:
		push_warning("路票尺子：没锁的路 %.1f 分，线是 %.1f 分，和锁对不上" % [v, need])
	return maxf(v, need)


## 关口上选路。waiting：对门也过这一关，选完要等 TA
func _pick_path(option_id: String, option_text: String, waiting: bool) -> void:
	net.choose(option_id)
	_pick_shown(option_id, option_text, waiting)


func _pick(option_id: String, option_text: String, mirror: bool) -> void:
	net.choose(option_id)
	_pick_shown(option_id, option_text, mirror)


func _pick_shown(_option_id: String, option_text: String, mirror: bool) -> void:
	_clear(modal_body)
	modal_card.custom_minimum_size.x = MODAL_WIDTH
	_label(modal_body, "你选了", 32, P.INK_SOFT)
	_label(modal_body, option_text, 48, P.role_color(my_role))
	if mirror:
		Kit.rule(modal_body, Color(P.INK, 0.25))
		var s := _status(modal_body)
		s.text = "TA 还在想……"


## width：卡片多宽。普通的 MODAL_WIDTH；选项并排或左右分栏的用 MODAL_WIDE / _options_width()
func _open_modal(width := MODAL_WIDTH) -> void:
	day_card = null
	_clear(modal_body)
	modal_card.custom_minimum_size.x = minf(width, ui.size.x - 96.0)
	modal_card.size = Vector2.ZERO  # 上一张卡要是更宽更高，别把这张撑着
	modal_scroll.scroll_vertical = 0
	if modal.has_meta("waiting_event"):
		modal.remove_meta("waiting_event")
	modal.visible = true
	action_btn.visible = false
	slot_btn.visible = false
	if not _toast_over:  # 还挂着的提示条让到顶上去，别压住这张卡的按钮
		_toast_over = true
		_toast_place(_toast_drop)
	# 卡片像一张纸落在桌上：先歪一点、小一点，再放正
	if _modal_tween:
		_modal_tween.kill()
	modal.color.a = 0.0
	modal_card.modulate.a = 0.0
	modal_card.scale = Vector2.ONE * 0.94
	modal_card.rotation = -0.02
	await get_tree().process_frame
	modal_card.pivot_offset = modal_card.size / 2.0
	_modal_tween = create_tween().set_parallel(true)
	_modal_tween.tween_property(modal, "color:a", 0.5, 0.25)
	_modal_tween.tween_property(modal_card, "modulate:a", 1.0, 0.16)
	_modal_tween.tween_property(modal_card, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_modal_tween.tween_property(modal_card, "rotation", 0.0, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _close_modal() -> void:
	modal.visible = false
	day_card = null
	if modal.has_meta("waiting_event"):
		modal.remove_meta("waiting_event")
	if _replaying:
		return
	if _replay_held():
		return
	duet.check_owed()  # 还有欠着的话就接着问


## 日结卡开着时压下来的：先补结果（关口揭晓、自己那件事），再弹那件事。
## 那件事要是在压着的时候已经结了（TA 先选完、我掉线影子替我选了），就不弹了，不然弹出来的「等 TA」永远关不掉
func _replay_held() -> bool:
	_replaying = true
	while not _held_logs.is_empty() and not modal.visible:
		_show_result(_held_logs.pop_front())
	if not modal.visible and not _held_event.is_empty():
		var held := _held_event
		_held_event = {}
		_on_event_started(held)  # 还压着就是还没结（结了的话 LOG / WORLD / 重连快照已经把它清掉了）
	_replaying = false
	return modal.visible


func _option_text(event_id: Variant, option_id: Variant) -> String:
	if event_id == null or option_id == null:
		return ""
	var ev: Dictionary = events_by_id.get(event_id, {})
	for o in ev.get("options", []):
		if o.id == option_id:
			return str(o.text)
	return str(option_id)


## 一件事里上的课（长卷条目的 learn[role] = [{ l, n, t }]）说成一行：「练字 3/5 · 算报了名，剩下的自己去上」。没有就是空串
static func learn_note(notes: Variant) -> String:
	if not notes is Array:
		return ""
	var parts: Array[String] = []
	for it in notes:
		if it is Dictionary and str(it.get("l", "")) != "":
			parts.append("%s %s/%d" % [str(it.l), str(it.get("n", 0)).trim_suffix(".0"), int(it.get("t", 0))])
	if parts.is_empty():
		return ""
	return "　".join(parts) + " · 算报了名，剩下的自己去上"


## 一件事结了：镜像揭晓 / 关口揭晓 / 自己那件的检定结果，TA 的就一行字带过
func _show_result(e: Dictionary) -> void:
	match str(e.kind):
		"wish":
			_show_wish(e)
		"promise":
			promises.show_entry(e)
		"mirror":
			_show_mirror_result(e)
		"milestone":
			_show_milestone_result(e)
		"solo":
			if e.events[my_role] != null:
				_close_modal()
				var mine: Variant = e.get("checks", {}).get(my_role)
				# 学到的本事和日常变化共用一行，避免两条提示前后覆盖。
				var line := learn_note(_dict(e.get("learn")).get(my_role))
				if mine != null:
					_show_check_result(e, mine)
				elif str(e.get("text", "")) != "":
					_show_after(e)
				else:
					var changed := AfterCard.line(AfterCard.mine(e, my_role))
					if changed != "":
						line = changed if line == "" else line + "　" + changed
				if line != "":
					_toast(line)
			else:
				var other := _other()
				var ev: Dictionary = events_by_id.get(e.events[other], {})
				_toast("TA 遇到了「%s」，选了：%s" % [str(ev.get("title", "")), _option_text(e.events[other], e.choices[other])])


func _on_log_entries(data: Dictionary) -> void:
	juice.on_log(data.entries)
	for e in data.entries:
		var kind := str(e.kind)
		var echo: bool = kind == "solo" and e.get("duet") is Dictionary and e.duet.get("echo") == true
		if kind in ["mirror", "milestone", "solo"] and not echo:
			if not _held_event.is_empty() and str(_dict(_held_event.get("event")).get("eventId", "")) in _dict(e.get("events")).values():
				_held_event = {}  # 压着的那件结了
			if day_card != null and modal.visible:
				_held_logs.append(e)  # 一天的小结还在看：揭晓排在后面，别把这张卡盖掉
				continue
		if e.get("puppet") is Dictionary:
			_puppet_recent.append(e)
			_puppet_recent = _puppet_recent.slice(-2)
			_toast(str(e.puppet.get("memory", "楼顶影戏班")) + "　" + str(e.text))
		elif kind == "wish":
			# 心愿（服务器 wish.ts）：我的弹一张卡（开着别的弹窗就排在后面）；对门了了一桩，一行字带过
			if WishCard.mine(e, my_role):
				if modal.visible:
					_held_logs.append(e)
				else:
					_show_wish(e)
			elif WishCard.is_done(e):
				_toast("%s了了一桩心愿：%s" % [str(names.get(_other(), "TA")), str(_dict(e.get("wish")).get("title", ""))])
		elif kind == "promise":
			# 拉钩（服务器 promise.ts）：拉上了、兑上了、没兑上，两个人看的是同一张卡
			promises.on_entry(e)
		elif kind == "together":
			_toast("同框 · " + str(e.text))
		elif kind in ["mirror", "milestone", "solo"] and not echo:
			_show_result(e)
		elif echo:
			duet.show_echo(e)
		elif kind == "day":
			# 一天过完：撕下来的一页日历。分在外地和河畔里的时候，底下压着 TA 的信（post.ts）
			var letters := LetterCard.mine(e, my_role)
			var has_goal := not _dict(_dict(e.get("goal")).get(my_role)).is_empty()
			_open_modal(MODAL_WIDE if not letters.is_empty() or has_goal else MODAL_WIDTH)
			var page: Container = modal_body
			var desk: Container = null
			var side: Container = null  ## 右栏：下一道关（没有信的时候）
			Kit.chip(modal_body, str(e.label), P.role_color(my_role))
			_label(modal_body, str(e.text), P.FS_H, P.INK)
			Kit.rule(modal_body, P.HAIR)
			if not letters.is_empty():
				var cols: Array = _columns(modal_body, 1.0, 1.25, 56)
				page = cols[0]
				desk = cols[1]
			elif has_goal:
				var cols2: Array = _columns(modal_body, 1.15, 1.0, 56)
				page = cols2[0]
				side = cols2[1]
			# 今天的时间花在哪、长了多少、朝下一道关挪了几分、照这样还要几个日子（day_card.gd）
			DayCard.build(page, e, my_role, _other(), names, side)
			day_card = page
			if desk != null:
				_label(page, "早上，信到了。", 32, P.role_color(_other()))
				for l in letters:
					LetterCard.build(desk, l, names)
				if e.get("crossed") is String:
					_label(desk, str(e.crossed), 30, P.INK_SOFT)
			# 有信的那天左栏最长（日结 + 关口 + 「信到了」），按钮跟在左栏底下会落到屏幕外头，
			# 得往下滚才看得见（真客户端试玩二十一岁那天就卡在这儿）。放到信底下；还是出了屏幕就滚到它
			var go := _primary(side if side != null else (desk if desk != null else page), "下一个被记住的日子", _close_modal)
			_gap(page, 4)
			_scroll_into_view(go)
		elif kind == "era":
			# 年代大事：「年代 · 标题」。在河畔里就排进年代卡（等关口揭晓、收工小结关了才弹，_pump_era），不在就一行字带过
			if world != null and not offline_preview:
				_era_queue.append(e)
				_era_wait = maxf(_era_wait, 0.5)
			else:
				_toast(Era.log_line(e))
		elif kind == "home":
			# 家里添了样东西（content/home.yaml）：一行字带过，不弹窗。屋里那样东西当天就摆出来了（home_life.gd）
			var h := _dict(e.get("home"))
			var thing := str(h.get("name", ""))
			if thing == "":
				continue
			if str(h.get("role", "")) == my_role:
				var line := str(e.get("text", ""))
				_toast("家里添了 · %s" % thing + ("　" + line if line != "" else ""))
			else:
				_toast("对门家添了%s" % thing)
		elif kind == "skill":
			# 一样本事学到手了（content/skills.yaml）：一行字带过，大印在头上那张飘字里（juice.gd）
			var sk := _dict(e.get("skill"))
			var what := str(sk.get("name", ""))
			if what == "":
				continue
			if str(sk.get("role", "")) == my_role:
				var got := str(e.get("text", ""))
				_toast("学到手了 · %s" % what + ("　" + got if got != "" else ""))
			else:
				_toast("%s学到手了：%s" % [str(names.get(_other(), "TA")), what])
		elif kind == "death":
			_open_modal()
			_label(modal_body, str(e.text), 52, P.OVERLAP)
			_button(modal_body, "……", _close_modal)
			_gap(modal_body, 4)


## 年代卡：攒着的年代大事，等弹窗（关口揭晓、收工小结、事件）都关了、别的墨卡也揭开了，再一起弹。
## 几条连着来的排在一张卡里（Era.PER_CARD 一张），多了下一张
func _pump_era(delta: float) -> void:
	if _era_queue.is_empty():
		return
	if modal.visible or screen.visible or fx.is_busy():
		_era_wait = maxf(_era_wait, 0.35)
		return
	_era_wait -= delta
	if _era_wait > 0.0:
		return
	_flush_era()


## 攒着的年代卡现在就弹（fx 那一层盖在弹窗上面）。关口当天先看年代卡：这一年的大事刚挪了今天这道关的线
func _flush_era() -> void:
	if _era_queue.is_empty():
		return
	var pages: Array = []
	for pg in Era.pages(_era_queue, my_role, Era.decade(_era_now())):
		pages.append(Era.specs(pg))
	_era_queue.clear()
	if not pages.is_empty():
		fx.era_cards(pages)


## 关口揭晓：每个人考了多少、走上了哪条路；两个人都过这一关时，同路是两个圆叠住，分开走是各在一边
func _show_milestone_result(e: Dictionary) -> void:
	var results: Dictionary = _dict(e.get("results"))
	if not results.has(my_role):
		var theirs: Dictionary = _dict(results.get(_other()))
		if not theirs.is_empty():
			_toast("%s 过了一关：%s" % [_role_text(_other()), _option_text(e.events[_other()], theirs.get("option"))])
		return
	var ev: Dictionary = events_by_id.get(e.events[my_role], {})
	var both := results.size() == 2
	var same: bool = e.get("resonance") == true  # 一个人过的关是 null
	var has_line := false
	for o in ev.get("options", []):
		if o.has("min"):
			has_line = true
	# 只有一条路、也没有成绩可说的关（上小学、退休）：不弹卡，一行字带过
	if ev.get("options", []).size() <= 1:
		_close_modal()
		_toast("%s：%s" % [str(ev.get("title", "")), _option_text(e.events[my_role], results[my_role].get("option"))])
		return
	# 两个人都过这一关：两个圆在左，各自考了多少、走了哪条路在右
	var box := modal_body
	if both:
		_open_modal(MODAL_WIDE - 160.0)
		var cols := _columns(modal_body, 0.62, 1.0, 56)
		var emblem: VBoxContainer = cols[0]
		emblem.alignment = BoxContainer.ALIGNMENT_CENTER
		emblem.add_child(Resonance.new(same))
		box = cols[1]
		box.add_theme_constant_override("separation", 20)
	else:
		_open_modal()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	box.add_child(head)
	var kid_gate := ev.has("kidAge")  # 孩子的关口（kid_gates.yaml）：分是孩子的，路是爹妈替孩子选的
	Kit.chip(head, ("同路" if same else "各走各的") if both else ("孩子的关口" if kid_gate else "人生关口"), P.OVERLAP if same else P.INK)
	var when := _label(head, "%s · %s" % [str(e.label), str(ev.get("title", ""))], 30, P.INK_SOFT)
	when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# 揭晓：两个人的分同时往上数（ui/reveal.gd），数完了才露出各自走了哪条路、这一关的那句话
	var late: Array = []
	var reveals: Array = []
	var audio := get_node_or_null("Audio")
	var width := 740.0 if both else MODAL_WIDTH - 110.0
	for r in [my_role, _other()]:
		if not results.has(r):
			continue
		var res: Dictionary = results[r]
		var mark := "（影子）" if e.get("shadow", []).has(r) else ""
		var name := str(names.get(r, P.ROLE_NAME[r]))
		var pick_text := _option_text(e.events[r], res.get("option")) + mark
		if has_line and bool(res.get("scored", true)):
			var rv := Reveal.new()
			rv.who = name
			if kid_gate:
				var kid_name := str(_kid_of(r).get("name", ""))
				rv.who = "%s · %s" % [name, kid_name] if kid_name != "" else "%s 家的孩子" % name
			rv.color = P.role_color(r)
			rv.score = int(res.get("score", 0))
			rv.unit = str(res.get("unit", "分"))
			rv.line = int(res.get("line", -1)) if res.get("line") != null else -1
			rv.luck = int(res.get("luck", 0))
			rv.steady = int(res.get("steady", 0))
			var pulled: Dictionary = _dict(_dict(_dict(e.get("gate")).get("pull")).get(r))  # 对门拉了一把（pull.ts）
			if not pulled.is_empty() and str(pulled.get("unit", rv.unit)) == rv.unit:  # 尺子上只画同一个单位的（塞钱交学费的那种在 gate.pay，不画）
				var by := str(pulled.get("by", _other()))
				rv.pull = int(pulled.get("gap", 0))
				rv.pull_color = P.role_color(by)
				rv.pull_who = str(names.get(by, "TA"))
			rv.grade = str(res.grade) if res.get("grade") != null else ""
			rv.rank = Juice.rank_of(events_by_id.get(e.events[r], ev), rv.grade)
			if rv.rank != "":
				rv.grade = ""  # 名次另砸横章，方印只写「过线」
			var miss: Dictionary = _dict(res.get("near"))  # 差一点：和结局页「差一点」、锁上那句同一个数（atlas.ts → atlasMilestoneNear）
			if not miss.is_empty():
				miss = miss.duplicate()
				miss["text"] = _option_text(e.events[r], miss.get("option"))
				rv.miss = miss
			rv.delay = 0.45
			rv.custom_minimum_size.x = width
			if audio != null:
				rv.sound = audio.reveal_cue if r == my_role and audio.has_method("reveal_cue") else audio.cue
			box.add_child(rv)
			reveals.append(rv)
			var pick := _label(box, "→ " + pick_text, 34, P.INK)
			pick.modulate.a = 0.0
			late.append(pick)
		else:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 18)
			box.add_child(row)
			Kit.chip(row, name, P.role_color(r), 30)
			var pick := _label(row, pick_text, 38, P.INK)
			pick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track_label := ""
	for tr in content.get("tracks", []):
		if tr.id == results[my_role].get("track"):
			track_label = str(tr.label)
	if str(e.get("text", "")) != "":
		var rule := Kit.rule(box, Color(P.INK, 0.25))
		var said := _label(box, str(e.text), 44, P.OVERLAP if same else P.INK)
		if not reveals.is_empty():
			for c in [rule, said]:
				if c is CanvasItem:
					c.modulate.a = 0.0
					late.append(c)
	# 关口上两个人之间的那几句：谁拉了谁、没拉上、走散了又走到一块儿（pull.ts 的 entry.gate.lines）
	for gl in _dict(e.get("gate")).get("lines", []):
		if not gl is Dictionary:
			continue
		var who := str(gl.get("role", ""))
		var said2 := _label(box, str(gl.get("text", "")), 34, P.role_color(who) if who != "" else P.OVERLAP)
		if not reveals.is_empty():
			said2.modulate.a = 0.0
			late.append(said2)
	var track_line := gate_track_line(kid_gate, track_label)
	if track_line != "":
		var from := _label(box, track_line, 30, P.INK_SOFT)
		if not reveals.is_empty():
			from.modulate.a = 0.0
			late.append(from)
	_primary(box, "往下过", _close_modal)
	_gap(modal_body, 4)
	if reveals.is_empty():
		return
	var left := [reveals.size()]
	var any_pass := [false]
	for rv in reveals:
		rv.finished.connect(func(ok: bool):
			any_pass[0] = any_pass[0] or ok
			left[0] -= 1
			if left[0] > 0:
				return
			# 都数完了：卡片震一下（盖了印的话），露出走的路和那句话
			if any_pass[0]:
				_shake_card()
			var tw := create_tween()
			tw.tween_interval(0.35)
			for i in late.size():
				var c: CanvasItem = late[i]
				if is_instance_valid(c):
					tw.tween_property(c, "modulate:a", 1.0, 0.22)
		)


## 盖印的那一下：弹窗卡片跟着震一下
func _shake_card() -> void:
	var base := modal_card.position
	var tw := create_tween()
	for i in 5:
		var k := 1.0 - i / 5.0
		tw.tween_property(modal_card, "position", base + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 9.0 * k, 0.03)
	tw.tween_property(modal_card, "position", base, 0.04)


## 成长账：点开 HUD 左边那一条。这一阶段三项从多少到多少，一路过来的长势
func _show_growth() -> void:
	if modal.visible or offline_preview:
		return
	var report := juice.growth_report(MODAL_WIDE - 220.0)
	if report == null:
		return
	_open_modal(MODAL_WIDE - 100.0)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	modal_body.add_child(head)
	Kit.chip(head, "成长账", P.role_color(my_role))
	var sub := _label(head, "实线是你，细线是 %s。三项平均，百分制" % str(names.get(_other(), "TA")), 28, P.INK_SOFT)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	modal_body.add_child(report)
	_primary(modal_body, "接着过", _close_modal)
	_gap(modal_body, 4)


## 「本事」那一页要摆的东西（纯数据，单测 unit_day.gd）。content 是整份内容，view 是服务器 WORLD.skills[我]，age 是现在几岁。
## 返回 { got: [{ id, name, can }], open: [{ id, name, where, label, n, times, fee, per, use }], later: [{ id, name, age, where }] }
## （fee 是头一回要交的学费，per 是每一回另花的钱，像夜校一回一块）：
##   got    学到手的，按内容表的先后
##   open   现在学得了的（服务器说开着的课）；一样本事几处都教，挑学完一共花得最少的那处（下河不要钱，少年宫一回两块）
##   later  再大一些才学得了的（教它的事里最早的那个岁数还没到）。过了岁数的、外头还没有教的不摆
static func skills_page(content: Dictionary, view: Dictionary, age: int) -> Dictionary:
	var out := {"got": [], "open": [], "later": []}
	var map: Dictionary = content.get("map") if content.get("map") is Dictionary else {}
	var zone_name := {}
	for z in map.get("zones", []):
		zone_name[str(z.get("id", ""))] = "家里" if z.get("owner") != null and str(z.get("owner")) != "" else str(z.get("name", ""))
	var where_of := {}  # 行动 id -> 头一个摆着它的地方叫什么
	for sp in map.get("spots", []):
		for a in sp.get("actions", []):
			if not where_of.has(str(a)):
				where_of[str(a)] = str(zone_name.get(str(sp.get("zone", "")), ""))
	var got: Array = view.get("got") if view.get("got") is Array else []
	var open: Dictionary = view.get("open") if view.get("open") is Dictionary else {}
	var use: Dictionary = view.get("use") if view.get("use") is Dictionary else {}
	var defs: Dictionary = content.get("skills") if content.get("skills") is Dictionary else {}
	for sk in defs.get("list", []):
		var id := str(sk.get("id", ""))
		if got.has(id):
			out.got.append({"id": id, "name": str(sk.get("name", "")), "can": str(sk.get("can", ""))})
			continue
		var best := {}
		var soonest := -1
		var soon_where := ""
		for act in map.get("actions", []):
			if str(act.get("learns", "")) != id or not where_of.has(str(act.get("id", ""))):
				continue
			var aid := str(act.id)
			var lr: Variant = open.get(aid)
			if lr is Array and lr.size() >= 3:
				# 学完一共还要花多少：头一回的学费，加上剩下那几回每回另花的
				var per := maxf(0.0, -float(act.get("money", 0)))
				var total := float(lr[2]) + per * maxf(0.0, float(lr[1]) - float(lr[0]))
				if best.is_empty() or total < float(best.total):
					best = {"total": total,"id": id, "name": str(sk.get("name", "")), "where": str(where_of[aid]), "label": str(act.get("label", "")),
						"n": float(lr[0]), "times": int(lr[1]), "fee": float(lr[2]), "per": per, "use": ""}
				continue
			var rq: Dictionary = act.get("requires") if act.get("requires") is Dictionary else {}
			var from_age := int(rq.get("minAge", 0))
			if from_age > age and (soonest < 0 or from_age < soonest):
				soonest = from_age
				soon_where = str(where_of[aid])
		if not best.is_empty():
			var u: Variant = use.get(id)
			if u is Array and u.size() >= 3 and int(u[1]) < 0:
				best.use = "「%s」低 %d %s" % [str(u[0]), -int(u[1]), str(u[2])]
			out.open.append(best)
		elif soonest >= 0:
			out.later.append({"id": id, "name": str(sk.get("name", "")), "age": soonest, "where": soon_where})
	# 在学的排前头（上了几回的），再是不要钱的，再按学费
	out.open.sort_custom(func(a, b):
		if (a.n > 0.0) != (b.n > 0.0):
			return a.n > 0.0
		return a.fee < b.fee)
	out.later.sort_custom(func(a, b): return a.age < b.age)
	return out


## 「本事」那一页上一门课底下那行小字：「上了 1/3 回」「3 回 · 学费 25 块（钱不够）」「5 回 · 一回 1 块」「3 回 · 不要钱」
static func skills_how(o: Dictionary, money: float) -> String:
	var how := "上了 %s/%d 回" % [WorldView.learn_n(o.get("n", 0)), int(o.get("times", 0))] if float(o.get("n", 0)) > 0.0 else "%d 回" % int(o.get("times", 0))
	var fee := float(o.get("fee", 0))
	var per := float(o.get("per", 0))
	if fee > 0.0:
		how += " · 学费 %s%s" % [Money.text(fee), "（钱不够）" if money < fee else ""]
	if per > 0.0:
		how += " · 一回 %s" % Money.text(per)
	elif fee <= 0.0 and float(o.get("n", 0)) <= 0.0:
		how += " · 不要钱"
	return how


## 「本事」那一页（菜单里点开）：学到手的、现在学得了的（在哪儿、几回、多少钱、学成了哪道关低几分）、再大一些才学得了的。
## 课原来要走到点位上打开菜单才看得见；这一页把它们摆在一张纸上，人才好盘算这几年学什么
func _show_skills() -> void:
	if modal.visible or world == null:
		return
	var view: Dictionary = _dict(_dict(last_world.get("skills")).get(my_role))
	var page := skills_page(content, view, world.age)
	var my_c := P.role_color(my_role)
	var money := float(_dict(last_world.get("money")).get(my_role, 0))
	_open_modal(MODAL_WIDE)
	var cols := _columns(modal_body, 0.8, 1.6, 56)
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	left.add_theme_constant_override("separation", 12)
	right.add_theme_constant_override("separation", 12)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	left.add_child(head)
	Kit.chip(head, "本事", my_c)
	var sub := _label(head, "学到手 %d 样" % page.got.size(), 30, P.INK_SOFT)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if page.got.is_empty():
		_label(left, "还没有哪样是学到手的。", P.FS_BODY, P.INK_MID)
		_label(left, "右边是眼下学得了的：走到那个地方，点开菜单就是。", P.FS_LABEL, P.INK_SOFT).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for g in page.got:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		left.add_child(row)
		var gn := _label(row, str(g.name), P.FS_H, P.INK)
		gn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		gn.autowrap_mode = TextServer.AUTOWRAP_OFF
		var can := _label(row, str(g.can), P.FS_CAPTION, P.INK_SOFT)
		can.size_flags_vertical = Control.SIZE_SHRINK_END
	if not page.later.is_empty():
		Kit.rule(left, Color(P.INK, 0.25))
		_label(left, "再大一些", P.FS_LABEL, P.INK_SOFT)
		for l in (page.later as Array).slice(0, 5):
			_label(left, "%d 岁起　%s · %s" % [int(l.age), str(l.name), str(l.where)], P.FS_LABEL, P.INK_MID)

	_label(right, "眼下学得了的" if not page.open.is_empty() else "眼下没有学得了的", P.FS_LABEL, P.INK_SOFT)
	for o in (page.open as Array).slice(0, 7):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		right.add_child(row)
		var name := _label(row, str(o.name), P.FS_BODY, P.INK)
		name.autowrap_mode = TextServer.AUTOWRAP_OFF
		name.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		name.custom_minimum_size.x = 210
		var how := skills_how(o, money)
		var mid := VBoxContainer.new()
		mid.add_theme_constant_override("separation", 0)
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(mid)
		_label(mid, "%s · %s" % [str(o.where), str(o.label)], P.FS_LABEL, P.INK)
		_label(mid, how + (" · 学成" + str(o.use) if str(o.use) != "" else ""), P.FS_CAPTION, my_c if float(o.n) > 0.0 else P.INK_SOFT)
	if page.open.size() > 7:
		_label(right, "还有 %d 样，走到地方点开菜单看" % (page.open.size() - 7), P.FS_CAPTION, P.INK_SOFT)
	_primary(modal_body, "接着过", _close_modal)
	_gap(modal_body, 4)


## 默契事件的结算卡：共鸣 / 搭上了 / 错位（画在 duet_ui.gd 里）
func _show_mirror_result(e: Dictionary) -> void:
	# 要动手的事：台子上先演完那一下（东西起来 / 歪在那儿），再翻结算卡
	if e.get("tandem") is Dictionary:
		tandem.finish(e, tandem.show_result.bind(e))
		return
	duet.show_result(e)


## 检定：有些选项成不成要看本事和运气（服务端 growth.ts 掷的，结果跟着日志过来）。
## 两个人在默契事件里选了同一项，就是搭把手：按本事大的那个算。
const STAT_TEXT := {"body": "体魄", "mind": "心智", "charm": "魅力", "luck": "运气"}


func _check_verdict(c: Dictionary) -> String:
	var how := "没成"
	if bool(c.get("ok", false)):
		how = "搭把手，成了" if bool(c.get("help", false)) else "成了"
	return "%s · %s" % [str(STAT_TEXT.get(str(c.get("stat", "")), "")), how]


## 各自的事里挂着检定的选项：选完弹一张小卡，说成没成
func _show_check_result(e: Dictionary, c: Dictionary) -> void:
	_open_modal()
	var ev: Dictionary = events_by_id.get(e.events[my_role], {})
	var ok := bool(c.get("ok", false))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	modal_body.add_child(head)
	Kit.chip(head, _check_verdict(c), P.role_color(my_role) if ok else P.INK_SOFT)
	var when := _label(head, "%s · %s" % [str(e.label), str(ev.get("title", ""))], 30, P.INK_SOFT)
	when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Kit.rule(modal_body, Color(P.INK, 0.25))
	_label(modal_body, str(c.get("text", "")), 44, P.INK)
	AfterCard.add_tags(modal_body, AfterCard.mine(e, my_role), my_role)
	_primary(modal_body, "嗯", _close_modal)
	_gap(modal_body, 4)


## 各自的事选完：选了什么、发生了什么、身上变了什么（ui/after_card.gd）
## 心愿的卡：六十岁那天早上发的那几桩，或者了了一桩（wish_card.gd）
func _show_wish(e: Dictionary) -> void:
	_open_modal()
	WishCard.build(modal_body, e, my_role)
	_primary(modal_body, "嗯", _close_modal)
	_gap(modal_body, 4)


func _show_after(e: Dictionary) -> void:
	_open_modal()
	var ev: Dictionary = events_by_id.get(e.events[my_role], {})
	AfterCard.build(modal_body, e, my_role, str(ev.get("title", "")), _option_text(e.events[my_role], e.choices[my_role]))
	_primary(modal_body, "嗯", _close_modal)
	_gap(modal_body, 4)


# ======================================================================
# 一生
# ======================================================================

## 一生走完：先看长卷，再翻到「一生」那一页。已经翻过去了就留在那页（再来一世的票变了会重画它）
func _show_ending() -> void:
	if _page_id == "scroll":
		return
	if _page_id == "ending" or not _has_scroll():
		_show_ending_page()
	else:
		_show_scroll(true)


## 长卷要有关口才画得出来（很旧的存档、只拿到半截日志的时候没有）
func _has_scroll() -> bool:
	for e in life.get("log", []):
		if e is Dictionary and str(e.get("kind", "")) == "milestone":
			return true
	return false


## 人生长卷：整屏只有这一张纸，手指拖着看（ui/life_scroll.gd）。
## replay：一生刚走完的那一回，先盖上一层从头放一遍（ui/life_replay.gd），放完或点掉才是这张能拖的纸
func _show_scroll(replay := false) -> void:
	_leave_world()
	_show_screen("scroll", false)
	_scroll_saving = false
	var sides := Kit.safe_sides(screen)
	var view := LifeScroll.view(life, content, names, LifeScroll.HEIGHT, not replay)
	# 纸和底栏当一组，对着屏幕的竖向正中摆：1080 高时和原来一样，更高的屏（平板）上下的白平分
	view.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	view.offset_left = sides.x
	view.offset_right = -sides.y
	view.offset_top = -500.0
	view.offset_bottom = -500.0 + LifeScroll.HEIGHT
	screen.add_child(view)
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	bar.offset_left = sides.x + 70.0
	bar.offset_right = -sides.y - 70.0
	bar.offset_top = 404.0
	bar.offset_bottom = 504.0
	bar.add_theme_constant_override("separation", 26)
	bar.alignment = BoxContainer.ALIGNMENT_END
	screen.add_child(bar)
	var hint := _label(bar, "拖着看。两条线并成一条的地方，是你们走了同一条路。", 30, P.INK_SOFT)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	_quiet(bar, "再放一遍", func(): _play_scroll(view))
	_quiet(bar, "存成一张图", func(): _save_scroll(view.get_meta("scroll")))
	_primary(bar, "往下看", _show_ending_page)
	if replay:
		_play_scroll(view)


## 一生回放：盖在长卷页上面放。放完了被点掉、或者中途跳过，下面那张纸停在回放说的地方
func _play_scroll(view: ScrollContainer) -> void:
	if (is_instance_valid(scroll_replay) and not scroll_replay.is_queued_for_deletion()) or _page_id != "scroll":
		return
	var rp := LifeReplay.new()
	rp.setup(life, content, names, Kit.safe_sides(screen))
	rp.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(rp)
	scroll_replay = rp
	rp.closed.connect(func(at: float):
		scroll_replay = null
		if is_instance_valid(view):
			view.scroll_horizontal = int(at))


## 把整张长卷存进相册
func _save_scroll(scroll: Control) -> void:
	_save_picture(scroll, "长卷", "scroll")


## 把一张自己画的纸（长卷、一生那张）存进相册。桌面版相册写不进去就放游戏自己的目录；
## 手机上那是玩家翻不到的私有目录，不算存好，直说没存进去。page 是存的时候在哪一页：存完人已经翻走了就不吭声
func _save_picture(paper: Control, what: String, page: String, notify := Callable()) -> void:
	if _scroll_saving:
		return
	_scroll_saving = true
	var say := notify if notify.is_valid() else _toast
	say.call("正在存……")
	await get_tree().process_frame
	await get_tree().process_frame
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
		if _page_id == page and say.is_valid():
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
	if _page_id == page and say.is_valid():
		say.call("「%s」存好了：%s" % [what, path] if err == OK else "没能存进相册，截个屏吧。")


func _show_ending_page() -> void:
	_leave_world()
	_show_screen("ending")
	_scroll_saving = false  # 上一页没存完就被换掉了（纸跟着收走，那次存图不会再回来）：别让它一直占着
	# 最上面是「一生」那张纸（ui/life_summary.gd）：一起走到的结局、两个人各自的一生、两个人之间
	var paper := LifeSummary.new()
	paper.name = "LifeSummary"
	paper.setup(life, content, names, body.custom_minimum_size.x)
	body.add_child(paper)
	var tools := HBoxContainer.new()
	tools.alignment = BoxContainer.ALIGNMENT_END
	tools.add_theme_constant_override("separation", 40)
	body.add_child(tools)
	if _has_scroll():
		var again_scroll := _quiet(tools, "再看一眼长卷", _show_scroll)
		again_scroll.size_flags_horizontal = Control.SIZE_SHRINK_END
		again_scroll.autowrap_mode = TextServer.AUTOWRAP_OFF  # Kit.button 默认会折行，缩在一排里宽度就成了 0
	var save := _quiet(tools, "存成一张图", func(): _save_picture(paper, "一生", "ending"))
	save.size_flags_horizontal = Control.SIZE_SHRINK_END
	save.autowrap_mode = TextServer.AUTOWRAP_OFF
	# 纸底下：左边是再来一世（街坊记住的事、头一回走到、差一点、两个圆），右边是各自留给河畔里的老物件。
	# 共同回忆已经串在纸上了（ui/life_summary.gd 的页脚），这里不再列一遍
	var cols := _columns(body, 1.0, 1.1)
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	# 服务器支持的话，再来一世；那样「回到标题」退成小字
	if legacy.again(left):
		_quiet(left, "回到标题", _show_title)
	else:
		_primary(left, "回到标题", _show_title)
	legacy.left_behind(right)
