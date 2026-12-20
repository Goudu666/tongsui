extends Node
## 《同岁》入口：界面流程 + 联机消息分发。
##   标题 → 联机大厅（创建/输入配对码，ui/lobby_pages.gd）→ 抽卡（家庭、天赋、属性，ui/roll_page.gd）→ 河畔里（实时走动）→ 一生（长卷和结局页，ui/ending_pages.gd）
## 另有「先逛逛」：不联网，只能走动，用来调地图和美术。
## 界面全部用代码搭（M0），层级：
##   背景纸张（CanvasLayer -10）→ 世界（Node2D + Camera2D）→ UI（CanvasLayer 1：screen / hud / modal / toast）
## 横屏：设计稿 1920×1080，高固定、宽随手机变长（见 Kit.BASE）。菜单页用 _columns() 分左右两栏；
## 河畔里的 HUD 是「对门」构图（ui/hud.gd），底下那排按钮的逻辑在 action_dock.gd；弹窗用 _open_modal(宽度)，选项用 _options() 并排，
## 事件和关口的卡画在 ui/event_cards.gd。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const GestureTray := preload("res://scripts/ui/gesture_tray.gd")
const PromiseUi := preload("res://scripts/ui/promise_ui.gd")
const PromiseCard := preload("res://scripts/ui/promise_card.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Fx := preload("res://scripts/ui/fx.gd")
const TitleArt := preload("res://scripts/ui/title_art.gd")
const GoalPanel := preload("res://scripts/ui/goal_panel.gd")
const GoalRow := preload("res://scripts/ui/goal_row.gd")
const LifeTime := preload("res://scripts/ui/life_time.gd")
const NetClient := preload("res://scripts/net/lifeline_client.gd")
const WorldView := preload("res://scripts/world/world_view.gd")
const ContentStore := preload("res://scripts/net/content_store.gd")
const DuetUI := preload("res://scripts/duet/duet_ui.gd")
const TandemUI := preload("res://scripts/duet/tandem_ui.gd")
const LetterCard := preload("res://scripts/ui/letter_card.gd")
const LegacyUI := preload("res://scripts/ui/legacy_ui.gd")
const Guide := preload("res://scripts/ui/guide.gd")
const DayCard := preload("res://scripts/ui/day_card.gd")
const Money := preload("res://scripts/ui/money.gd")
const WishCard := preload("res://scripts/ui/wish_card.gd")
const Juice := preload("res://scripts/ui/juice.gd")
const StatStrip := preload("res://scripts/ui/stat_strip.gd")
const Pull := preload("res://scripts/duet/pull_text.gd")
const Icons := preload("res://scripts/ui/icons.gd")
const Era := preload("res://scripts/ui/era.gd")
const PuppetBill := preload("res://scripts/ui/puppet_bill.gd")
const SystemMenu := preload("res://scripts/ui/system_menu.gd")
const LobbyPages := preload("res://scripts/ui/lobby_pages.gd")
const RollPage := preload("res://scripts/ui/roll_page.gd")
const EndingPages := preload("res://scripts/ui/ending_pages.gd")
const ActionText := preload("res://scripts/ui/action_text.gd")
const ActionDock := preload("res://scripts/action_dock.gd")
const EventCards := preload("res://scripts/ui/event_cards.gd")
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
var _puppet_recent: Array = []
var menu_always := false     ## 截图、单测用：不联网也摆菜单（tools/shots/menu.gd）
var fill_title: Label
var fill_sub: Label
var day_card: Control = null  ## 一天收工的小结卡正开着（爽感层 juice.gd 看它：开着的时候不飘字）
## 小结卡开着时到的事件：等卡合上再弹。服务器收完一天、下一跳（0.1 秒后）就发第二天一早的关口 / 主线，
## 原来直接把小结卡盖掉，一天的账一闪就没了
var _held_event: Dictionary = {}
var _held_logs: Array = []      ## 日结卡开着时到的结果（关口揭晓、自己那件事的结果），关了卡一条条补上
var _replaying := false
var _did_seen := {}        ## 每个人看过的最后一条 did（服务器当场结算的那一件）的序号
var _say_seen := -1        ## 对门说的话看到第几句了（WORLD actors[对门].say.n）；-1 是刚进来还没看过
var _say := {}             ## 对门正说着的那一句 { text, until: 留到几时（毫秒） }；一个人过才有（ui/speech.gd）
var _clock_from := -1.0    ## 钟正在从几点拨到几点（做完一回，钟在眼前走过去）
var _clock_to := -1.0
var _clock_t := 0.0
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
var scroll_replay: Control   ## 正盖在长卷页上放的一生回放（ui/life_replay.gd）；没在放是 null。声音那边看着它对拍子
var _stage_shown := ""   ## 河畔里现在显示的人生阶段
var _era_queue: Array = []  ## 新的一天开头来的年代大事（log kind "era"），等弹窗都关了再弹年代卡（ui/era.gd）
var _era_wait := 0.0     ## 条件都齐了以后再等这么久：几条连着来的、长大的墨卡，先让它们到齐
var banner: Label        ## 顶部「连接断了，正在重连」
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
var lobby: LobbyPages  ## 进人生线之前的几页：联机大厅、一个人过、配对码、找回、服务器设置（ui/lobby_pages.gd）
var roll: RollPage  ## 投胎页：两张出生证、头一道关够不够得着（ui/roll_page.gd）
var ending: EndingPages  ## 一生走完以后：长卷页、「一生」那一页、把纸存成图（ui/ending_pages.gd）
var dock: ActionDock  ## 河畔里底下那排按钮说什么、按下去做什么（action_dock.gd）；按钮本身还是下面这几个变量
var cards: EventCards  ## 事件和关口的那几张卡：选择框、选路卡、等 TA、结果卡（ui/event_cards.gd）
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
const MENU_WIDTH := 1300.0 ## 那排牌子最宽摆这么多（靠右对齐，从行动按钮右边往左排）
const CLOCK_SWEEP := 0.9  ## 做完一回，钟拨过去要几秒
const TOAST_ANCHOR := 0.72  ## 提示条平时在屏高这么多的地方；开着弹窗时贴到顶上


func _ready() -> void:
	duet = DuetUI.new(self)
	tandem = TandemUI.new(self)
	legacy = LegacyUI.new(self)
	lobby = LobbyPages.new(self)
	roll = RollPage.new(self)
	ending = EndingPages.new(self)
	dock = ActionDock.new(self)
	cards = EventCards.new(self)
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
	action_btn.pressed.connect(dock.on_action_pressed)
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
	slot_btn.pressed.connect(dock.on_slot_pressed)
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
	fill_btn.pressed.connect(dock.on_fill_pressed)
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
	menu_box.offset_top = menu_box.offset_bottom - ActionText.MENU_H
	fill_btn.offset_right = action_btn.offset_left - DOCK_GAP
	fill_btn.offset_left = fill_btn.offset_right - FILL_SIZE.x
	fill_btn.offset_bottom = action_btn.offset_bottom
	fill_btn.offset_top = action_btn.offset_top
	dock.place_slot_btn()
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
	_primary(col, "一个人过 · 对门有人陪着", lobby.show_solo)
	_button(col, "联机 · 和 TA 一起过一辈子", lobby.show_online)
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
	match dock.slot_state():
		"playing":
			# 这一段正在眼前过：什么都不用点
			action_btn.visible = false
			slot_btn.visible = false
		"full":
			# 一件一件把这一段做满了：等 TA，或者等这一段过去
			dock.set_action("", "这一段做满了", "等 TA 定这一段" if not dock.ready_of(_other()) else "", true)
			slot_btn.visible = false
		"decided":
			# 定下了还能改：按钮变成「改主意」，底下写定了什么、在等谁
			dock.set_action("cancel", "改主意", dock.decided_text(), false)
			slot_btn.visible = false
		"busy":
			# 前几段就开始的事（上学、上班）：撤不回，只等这一段过去
			dock.set_action("", dock.decided_text(), "等 TA 定这一段" if not dock.ready_of(_other()) else "", true)
			slot_btn.visible = false
		_:
			dock.show_spot_action()
			dock.set_slot_btn()


## 断线提示条最宽 740，但别压到底下那排按钮：16:9 的屏上会盖住「就这么过」左头的暂停记号
func _place_banner() -> void:
	if banner == null or slot_btn == null:
		return
	banner.offset_right = minf(banner.offset_left + 740.0, ui.size.x + slot_btn.offset_left - DOCK_GAP)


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


## HUD 上那一小行网络延迟：顺的时候不写（头一回玩的人看见「143 ms」只会多想），卡了才说
func _ping_text() -> String:
	if net == null or offline_preview or net.rtt_ms < 300.0:
		return ""
	return "网络有点慢 · %d ms" % int(net.rtt_ms)




func _on_move_report(pos: Vector2) -> void:
	if net != null and not offline_preview:
		net.move(pos)


# ======================================================================
# 联机：建连接、接信号、断线提示。连上之前的那几页（联机大厅、一个人过、配对码、找回、服务器设置）在 ui/lobby_pages.gd
# ======================================================================

func _make_net() -> void:
	if net == null:
		net = NetClient.new()
		add_child(net)
		net.status.connect(_set_status)
		net.failed.connect(_on_net_failed)
		net.created.connect(lobby.on_net_created)
		net.opened.connect(_on_net_opened)
		net.lifelines.connect(lobby.on_lifelines)
		net.partner_joined.connect(_on_partner_joined)
		net.connection_changed.connect(_on_connection_changed)
		net.recovered.connect(lobby.on_recovered)
		net.content_updated.connect(_apply_content)
		net.content_version = ContentStore.version_of(content)
		net.snapshot.connect(_on_snapshot)
		net.roll_state.connect(roll.on_roll_state)
		net.world_state.connect(_on_world_state)
		net.event_started.connect(cards.on_event_started)
		net.log_entries.connect(_on_log_entries)
		net.presence.connect(_on_presence)
		net.again_state.connect(legacy.on_again)
		net.tandem_beat.connect(tandem.on_beat)
		net.emote_received.connect(gestures.receive)


## 菜单里的「回大厅」：离开这条人生线（存档在服务器上，影子替你过着），回到挑人生线的那一页
func leave_to_lobby() -> void:
	var solo := net != null and (net.is_local() or solo_line)
	_leave_world()
	banner.visible = false
	if net != null:
		net.go_offline()
	if solo:
		lobby.show_solo()
	else:
		lobby.show_online()


func _drop_net() -> void:
	if net != null:
		net.go_offline()
		net.queue_free()
		net = null


func _on_net_opened(info: Dictionary) -> void:
	if info.get("matchId") == null and info.has("code"):
		lobby.on_net_created(str(info.code), str(info.lifelineId))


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
			roll.show_roll()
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
			ending.show_ending()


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
		cards.on_event_started({"event": pe})
	else:
		_open_modal()
		modal.set_meta("waiting_event", pe.eventId)
		cards.pick_shown(str(mine), cards.option_text(pe.eventId, mine), pe.roles.has(_other()))


# ======================================================================
# 滚动页的小工具、菜单里的「怎么玩」。抽卡（投胎页：家庭、天赋、属性）在 ui/roll_page.gd
# ======================================================================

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
	var decided := dock.ready_of(_other()) and not world.playing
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
	# 往后哪道关认哪样本事、这阵子就能去学（眼前这道关的写在左边它那几条线底下）
	GoalPanel.build_soon(right, _skills_soon(), my_c)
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
# 弹窗的开合、日志进来怎么播、年代卡、长大和本事页。事件和关口的那几张卡（选择框、选路、等 TA、结果、镜像、判定）在 ui/event_cards.gd
# ======================================================================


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
		cards.show_result(_held_logs.pop_front())
	if not modal.visible and not _held_event.is_empty():
		var held := _held_event
		_held_event = {}
		cards.on_event_started(held)  # 还压着就是还没结（结了的话 LOG / WORLD / 重连快照已经把它清掉了）
	_replaying = false
	return modal.visible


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
					cards.show_wish(e)
			elif WishCard.is_done(e):
				_toast("%s了了一桩心愿：%s" % [str(names.get(_other(), "TA")), str(_dict(e.get("wish")).get("title", ""))])
		elif kind == "promise":
			# 拉钩（服务器 promise.ts）：拉上了、兑上了、没兑上，两个人看的是同一张卡
			promises.on_entry(e)
		elif kind == "together":
			_toast("同框 · " + str(e.text))
		elif kind in ["mirror", "milestone", "solo"] and not echo:
			cards.show_result(e)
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
			# 收工是想明天的时候：往后哪道关认哪样本事，提前说一句（只说一样）
			var soon := _skills_soon(1)
			if not soon.is_empty():
				_label(side if side != null else page, GoalPanel.soon_line(soon[0]), P.FS_CAPTION, P.INK_MID)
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
## 返回 { got: [{ id, name, can }], open: [{ id, name, where, label, n, times, fee, per, use, use_at }], later: [{ id, name, age, where }] }
## （use_at：学成了挪的那道关在后头排第几近，0 最近；服务器 skills.use 的键是按关口从近到远放的。没有是 -1）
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
						"n": float(lr[0]), "times": int(lr[1]), "fee": float(lr[2]), "per": per, "use": "", "use_at": -1}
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
				best.use_at = use.keys().find(id)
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
## 往后用得着、现在就学得了的本事（GoalPanel.soon_list）：纸带详情摆两样，收工页说一样
func _skills_soon(limit := 2) -> Array:
	if world == null:
		return []
	var mine: Variant = _dict(last_world.get("goals")).get(my_role)
	var title := str(mine.get("title", "")) if mine is Dictionary and not bool(mine.get("wish", false)) else ""
	return GoalPanel.soon_list(skills_page(content, _dict(_dict(last_world.get("skills")).get(my_role)), world.age), title, world.age, limit)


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


## 检定：有些选项成不成要看本事和运气（服务端 growth.ts 掷的，结果跟着日志过来）。
## 两个人在默契事件里选了同一项，就是搭把手：按本事大的那个算。
const STAT_TEXT := {"body": "体魄", "mind": "心智", "charm": "魅力", "luck": "运气"}

