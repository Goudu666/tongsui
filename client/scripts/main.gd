extends Node
## 《同岁》入口：界面流程 + 联机消息分发。
##   标题 → 联机大厅（创建/输入配对码，ui/lobby_pages.gd）→ 抽卡（家庭、天赋、属性，ui/roll_page.gd）→ 河畔里（实时走动）→ 一生（长卷和结局页，ui/ending_pages.gd）
## 另有「先逛逛」：不联网，只能走动，用来调地图和美术。
## 界面全部用代码搭（M0），层级：
##   背景纸张（CanvasLayer -10）→ 世界（Node2D + Camera2D）→ UI（CanvasLayer 1：screen / hud / modal / toast）
## 横屏：设计稿 1920×1080，高固定、宽随手机变长（见 Kit.BASE）。菜单页用 _columns() 分左右两栏；
## 河畔里的 HUD 是「对门」构图（ui/hud.gd），底下那排按钮的逻辑在 action_dock.gd；弹窗用 _open_modal(宽度)，选项用 _options() 并排，
## 事件和关口的卡画在 ui/event_cards.gd，自己点开看的三张（下一道关、成长账、本事）在 ui/info_cards.gd。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const GestureTray := preload("res://scripts/ui/gesture_tray.gd")
const PromiseUi := preload("res://scripts/ui/promise_ui.gd")
const PhotoCall := preload("res://scripts/ui/photo_call.gd")
const LiftUi := preload("res://scripts/ui/lift_ui.gd")
const HabitUi := preload("res://scripts/ui/habit_ui.gd")
const SealedUi := preload("res://scripts/ui/sealed_ui.gd")
const FocusUi := preload("res://scripts/ui/focus_ui.gd")
const FreeUi := preload("res://scripts/pursuit/free_ui.gd")
const AfterMe := preload("res://scripts/ui/after_me.gd")
const KnockUi := preload("res://scripts/duet/knock_ui.gd")
const KeepUi := preload("res://scripts/duet/keep_ui.gd")
const TellUi := preload("res://scripts/duet/tell_ui.gd")
const NatureUi := preload("res://scripts/duet/nature_ui.gd")
const NickUi := preload("res://scripts/duet/nick_ui.gd")
const BackUi := preload("res://scripts/duet/back_ui.gd")
const DramaUi := preload("res://scripts/ui/drama_ui.gd")
const Unveil := preload("res://scripts/ui/unveil.gd")
const CineUi := preload("res://scripts/ui/cine_ui.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Fx := preload("res://scripts/ui/fx.gd")
const TitleArt := preload("res://scripts/ui/title_art.gd")
const TitleItem := preload("res://scripts/ui/title_item.gd")
const GoalPanel := preload("res://scripts/ui/goal_panel.gd")
const LifeTime := preload("res://scripts/ui/life_time.gd")
const NetClient := preload("res://scripts/net/lifeline_client.gd")
const Means3D := preload("res://scripts/world3d/means3d.gd")
const WorldView := preload("res://scripts/world/world_view.gd")
const CITY := "res://scripts/walk/city_view.gd"      ## 走着玩的包里换成能走的城（docs/WALK.md），用到才读
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const Rest3D := preload("res://scripts/world3d/rest3d.gd")
const Traces := preload("res://scripts/world3d/traces3d.gd")
const Near := preload("res://scripts/ui/near.gd")
const WorkWords := preload("res://scripts/ui/work_words.gd")
const Keepsake := preload("res://scripts/pursuit/keepsake.gd")
const ContentStore := preload("res://scripts/net/content_store.gd")
const DuetUI := preload("res://scripts/duet/duet_ui.gd")
const TalkUI := preload("res://scripts/duet/talk_ui.gd")
const AsideUI := preload("res://scripts/duet/aside_ui.gd")
const WalkUI := preload("res://scripts/duet/walk_ui.gd")
const DuoUI := preload("res://scripts/duet/duo_ui.gd")
const SideUI := preload("res://scripts/duet/side_ui.gd")
const TandemUI := preload("res://scripts/duet/tandem_ui.gd")
const WaitUI := preload("res://scripts/duet/wait_ui.gd")
const LetterCard := preload("res://scripts/ui/letter_card.gd")
const LegacyUI := preload("res://scripts/ui/legacy_ui.gd")
const Guide := preload("res://scripts/ui/guide.gd")
const DayCard := preload("res://scripts/ui/day_card.gd")
const DaySnap := preload("res://scripts/ui/day_snap.gd")
const Money := preload("res://scripts/ui/money.gd")
const WishCard := preload("res://scripts/ui/wish_card.gd")
const SecretCard := preload("res://scripts/ui/secret_card.gd")
const Juice := preload("res://scripts/ui/juice.gd")
const StatStrip := preload("res://scripts/ui/stat_strip.gd")
const Icons := preload("res://scripts/ui/icons.gd")
const Backdrop := preload("res://scripts/ui/backdrop.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Cutin := preload("res://scripts/ui/cutin.gd")
const PageBack := preload("res://scripts/ui/page_back.gd")
const Era := preload("res://scripts/ui/era.gd")
const PuppetBill := preload("res://scripts/ui/puppet_bill.gd")
const SystemMenu := preload("res://scripts/ui/system_menu.gd")
const LobbyPages := preload("res://scripts/ui/lobby_pages.gd")
const RollPage := preload("res://scripts/ui/roll_page.gd")
const EndingPages := preload("res://scripts/ui/ending_pages.gd")
const ActionText := preload("res://scripts/ui/action_text.gd")
const ActionDock := preload("res://scripts/action_dock.gd")
const EventCards := preload("res://scripts/ui/event_cards.gd")
const InfoCards := preload("res://scripts/ui/info_cards.gd")
const Speech := preload("res://scripts/ui/speech.gd")

var _base_content: Dictionary = {}  ## 内容原样（安装包里的，或者服务器下发的）
var _fitted_for := ""               ## content 是照哪一对住处改的（life.abode）
var content: Dictionary = {}
var _means_now := {}
var _means_key := 0
var events_by_id: Dictionary = {}
var families: Dictionary = {}
var talents: Dictionary = {}

var ui: Control
var fx: Fx               ## 转场（网点"印出来"、长大的过场卡）
var screen: Control      ## 全屏菜单页
var body: VBoxContainer  ## screen 里的内容（标题页没有）
var hud: Hud
var gestures: GestureTray
var photo_call: PhotoCall  ## 合影：叫 TA 一起、点头、底片到了洗一张（ui/photo_call.gd）
var promises: PromiseUi  ## 拉钩：纸带底下的小签和那几张卡（ui/promise_ui.gd）
var tells: TellUi  ## 亲口告诉 TA：放榜那天结果先只有自己看得见（duet/tell_ui.gd，docs/TELL.md）
var natures: NatureUi  ## 性子：说说 TA 是个什么样的人，翻开跟真选过的比（duet/nature_ui.gd，docs/NATURE.md）
var nicks: NickUi    ## 互相起的外号（duet/nick_ui.gd，docs/PRANK.md）
var backs: BackUi    ## 背后贴条：画、贴、摸、揭（duet/back_ui.gd，docs/PRANK.md）
var keeps: KeepUi  ## 留一天：一章过完各留一天，走到最后翻开（duet/keep_ui.gd，docs/KEEP.md）
var cinema: CineUi ## 剧情镜头（ui/cine_ui.gd，world3d/director3d.gd）：大事过后切几个镜头
var knocks: KnockUi  ## 敲三下：按钮、定暗号、最后一回（duet/knock_ui.gd，docs/KNOCK.md）
var drama: DramaUi  ## 重场戏：弹卡之前、选完以后一句一句演的那几句（ui/drama_ui.gd）
var after: AfterMe  ## 人走了以后：离世那一页、我先走了看着 TA 过的那几年（ui/after_me.gd）
var sealed: SealedUi  ## 封着的一行字：小时候写、老了拆（ui/sealed_ui.gd）
var hobby: FreeUi  ## 爱好：点一样就一直做下去，岁数停着，本事跟着涨（pursuit/free_ui.gd，docs/PURSUITS.md）
var focus: FocusUi  ## 心思：过一道关定一回这几年图什么，日子照着它自己过（ui/focus_ui.gd）
var lifts: LiftUi  ## 叫车、抄近路、上 TA 的车（ui/lift_ui.gd）
var habits: HabitUi  ## 习惯：过一道坎挑一个，和「这个人」那一页（ui/habit_ui.gd）
var goal_panel: GoalPanel  ## 下一个人生关口（HUD 里日历牌下面那条纸带，点开看全部的线）
var action_btn: Button
var action_title: Label    ## 行动按钮上的大字：做什么
var action_sub: Label      ## 下面一行小字：多久、多少钱、搭不搭伴
var action_glyph: Control  ## 行动按钮右头那颗圆（ui/icons.gd 的 Glyph）：能按是玩家的颜色，灰着是空圈
var slot_glyph: Control     ## 「就这么过」左边那个记号：定了心思、自己要回来的那一段换成「接着放」
var slot_btn: Button       ## 行动按钮左边的「就这么过」：这一段不做正经事
var slot_title: Label
var slot_sub: Label
var fill_btn: Button       ## 行动按钮左边的「做到 12:00」：这件事一直做到这一段完（不按它就是做一回、当场看结果）
var menu_box: HBoxContainer  ## 行动按钮上头一排小牌子：这个点位的菜单（茶社里听一段 / 上台 / 跑堂），点一块，大按钮换成那件事
var _puppet_recent: Array = []
var menu_always := false     ## 截图、单测用：不联网也摆菜单（tools/shots/menu.gd）
var fill_title: Label
var fill_sub: Label
var snaps: DaySnap          ## 一天留一张相片（day_snap.gd），收工的卡上贴出来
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
var modal_back: Backdrop  ## 弹窗后头那层薄纸
var _staging := false      ## stage_page 正在摆：换页时别把身后的版面撤了
var page_back: PageBack    ## 进世界之前那几页身后的墨和专色（stage_page 摆）
var modal_who: Cutin      ## 弹窗旁边站着的人像
var modal_center: CenterContainer
var modal_card: PanelContainer
var modal_scroll: ScrollContainer  ## 弹窗比屏幕高时，卡片里面滚
var modal_body: VBoxContainer
var modal_foot: MarginContainer    ## 卡片比屏幕高时，要按的那个钮挪到这儿：里头怎么滚它都在眼前（_pin）
var _pinned: Button = null         ## 这张卡要按的那个钮
var toast: PanelContainer
var toast_label: Label
var _toast_tween: Tween
var _toast_late := ""  ## 重场戏、双人戏演着的时候来的那句（只留最后一句），演完了再出
var _toast_box := Vector2.ZERO  ## 提示条这一回的大小
var _toast_at := "mid"          ## 提示条这会儿摆在哪：mid 下半截正中 / top 屏幕顶上（开着弹窗）/ corner 左下角（在河畔里走着）
var _toast_drop := 0.0
var _modal_tween: Tween
var _page_id := ""       ## 现在是哪一页；换页时才播转场
var scroll_replay: Control   ## 正盖在长卷页上放的一生回放（ui/life_replay.gd）；没在放是 null。声音那边看着它对拍子
var _stage_shown := ""   ## 河畔里现在显示的人生阶段
var _era_queue: Array = []  ## 新的一天开头来的年代大事（log kind "era"），等弹窗都关了再弹年代卡（ui/era.gd）
var _met := false        ## 不住一处的两个人刚认识（log 的 meet）：和年代卡一起排队弹
var _gone_words: Array = []  ## 讣告那一页上多出来的话（服务器拼的）
var _gone := ""         ## 刚走的是谁：离世那一页也排在这条队里
var _era_wait := 0.0     ## 条件都齐了以后再等这么久：几条连着来的、长大的墨卡，先让它们到齐
var banner: Label        ## 顶部「连接断了，正在重连」
var solo_line := false         ## 现在这条人生线是一个人过的（快照里的 solo）：回大厅回到一个人过那页

var world: WorldView
var paper: ColorRect       ## 最底下那张带颗粒的纸
var net: NetClient
var names: Dictionary = {"qing": "青", "mei": "梅"}       ## 屏上怎么叫：起过外号的，这一世里是外号（duet/nick_ui.gd）
var real_names: Dictionary = {"qing": "青", "mei": "梅"}  ## 本名：认长卷上的字、信、讣告、存下来的相片用它
var my_role := "qing"
var life: Dictionary = {}
var last_world: Dictionary = {}
var offline_preview := false
var duet: DuetUI  ## 「接话」的界面：搭上了 / 回话（见 docs/DUET.md）
var walk: WalkUI  ## 两个人一起走：按住 TA 就牵上，点 TA 的牌子就去找 TA（见 docs/DUET.md 第九节）
var talk: TalkUI  ## 商量着来、一人半句、猜拳定（见 docs/DUET.md 第十节）
var aside: AsideUI  ## 插一手：TA 一个人碰上的事，这边看得见、能指一项（见 docs/DUET.md 第八节）
var skies: SideUI  ## 拼一片天（样机，docs/SIDE.md）：菜单里点开，两台手机挨着放成一片夜空
var duo: DuoUI  ## 双人戏：满屏的一场，两个人四只手（见 docs/DUET.md 第七节）
var tandem: TandemUI  ## 「一二三」的界面：一人一头、数到三、等（见 docs/DUET.md 第六节）
var waits: WaitUI  ## 在等谁、还有几秒；「你不在的时候」（duet/wait_ui.gd）
var legacy: LegacyUI  ## 传承的界面：投胎页的老物件、结局页的再来一世（见 docs/LEGACY.md）
var lobby: LobbyPages  ## 进人生线之前的几页：联机大厅、一个人过、配对码、找回、服务器设置（ui/lobby_pages.gd）
var roll: RollPage  ## 投胎页：两张出生证、头一道关够不够得着（ui/roll_page.gd）
var ending: EndingPages  ## 一生走完以后：长卷页、「一生」那一页、把纸存成图（ui/ending_pages.gd）
var dock: ActionDock  ## 河畔里底下那排按钮说什么、按下去做什么（action_dock.gd）；按钮本身还是下面这几个变量
var cards: EventCards  ## 事件和关口的那几张卡：选择框、选路卡、等 TA、结果卡（ui/event_cards.gd）
var info: InfoCards  ## 自己点开看的三张卡：下一道关、成长账、本事（ui/info_cards.gd）
var guide: Guide  ## 开局引导：章首卡、主线路标、头几天的小纸条（ui/guide.gd）
var juice: Juice  ## 爽感层：做完一件事的飘字、搭伴的印、成长账（ui/juice.gd）
var hud_tap: Control       ## 收着的「我」那一小条：点一下摊开
var _hud_open := 0.0       ## 还摊开几秒
var stat_strip: StatStrip  ## HUD 左边四个圆表底下的成长账：体魄 / 心智 / 魅力（点开看成长曲线）
var sysmenu: SystemMenu  ## 菜单：右上角的小按钮 / 返回键 / Esc（音量、回大厅、回标题、退出，ui/system_menu.gd）
var _preview_minute := 390.0
const PAGE_WIDTH := 1560.0    ## 菜单页内容最宽这么多，再宽就居中（两栏）
const COLUMN_WIDTH := 1040.0  ## 只有一栏的页面
const STAGE_WIDTH := 900.0    ## 墨底整页左边那一栏（右边是人和专色，stage_page）
const MODAL_WIDTH := 1040.0   ## 普通弹窗
const MODAL_PAD := 20
const MODAL_WIDE := 1500.0    ## 选项并排、左右分栏的弹窗
const ACTION_SIZE := Vector2(600, 120)
const SLOT_SIZE := Vector2(264, 120)
const FILL_SIZE := Vector2(264, 120)
const MINE_SIZE := Vector2(440, 96)  ## 日子自己过的时候那颗「我来」：小一号
const HUD_OPEN := 9.0      ## 点开收着的牌子，摊开这么多秒
const DOCK_GAP := 20.0      ## 行动按钮和两个次要按钮之间
const DOCK_BOTTOM := 36.0   ## 离屏幕下沿
const MENU_WIDTH := 1300.0 ## 那排牌子最宽摆这么多（靠右对齐，从行动按钮右边往左排）
const CLOCK_SWEEP := 0.9  ## 做完一回，钟拨过去要几秒
const TOAST_ANCHOR := 0.72  ## 整页上提示条在屏高这么多的地方（别处见 _toast_place）


func _ready() -> void:
	duet = DuetUI.new(self)
	tandem = TandemUI.new(self)
	duo = DuoUI.new(self)
	talk = TalkUI.new(self)
	waits = WaitUI.new(self)
	legacy = LegacyUI.new(self)
	lobby = LobbyPages.new(self)
	roll = RollPage.new(self)
	ending = EndingPages.new(self)
	dock = ActionDock.new(self)
	cards = EventCards.new(self)
	info = InfoCards.new(self)
	Stage3D.apply_cap()
	add_child(Rest3D.new(self))
	_load_content()
	_build_layers()
	sysmenu = SystemMenu.new()
	sysmenu.main = self
	add_child(sysmenu)
	skies = SideUI.new(self)
	add_child(skies)
	photo_call = PhotoCall.new(self)
	sysmenu.add_child(photo_call)  # 跟取景框一层：正拿着相机也看得见 TA 在叫
	_show_title()


func _load_content() -> void:
	_apply_content(ContentStore.load_bundled())


## 换一份内容：开机时用安装包里带的；联机后服务器的内容不一样，就换成服务器下发的那一版
func _apply_content(c: Dictionary) -> void:
	if c.is_empty():
		return
	_base_content = c
	_fit_content()


## 照这一世两个人的住处改一份内容用（ui/near.gd）：不住一处的，别处人家的门不画，「对门」换成「TA」
## moving：同一条人生里搬了家（大杂院拆了），只换世界，挂着的卡、排着队的年代卡都留着
func _fit_content(moving := false) -> void:
	_fitted_for = _fit_key()
	content = Near.fit(_base_content, life.get("abode"), my_role, _moved_out(), _dict(life.get("part_home")))
	events_by_id.clear()
	families.clear()
	talents.clear()
	for ev in content.events:
		events_by_id[ev.id] = ev
	# 还没更新的服务器（内容是从它那儿下载的）把到点必演的那些单放在 story.events 里
	for ev in _dict(content.get("story")).get("events", []):
		events_by_id[ev.id] = ev
	# 拿掉了的旧事（content/retired.yaml）只留个名字：老存档的长卷、回忆里还记着它们
	var gone := _dict(content.get("retired"))
	for id: String in gone:
		if not events_by_id.has(id):
			events_by_id[id] = {"id": id, "title": str(gone[id]), "text": "", "options": []}
	for f in content.families:
		families[f.id] = f
	for t in content.talents:
		talents[t.id] = t
	if net != null:
		net.content_version = ContentStore.version_of(content)
	if world != null and not offline_preview:
		if moving:
			_move_house()
		else:
			_leave_world()  # 地图和行动表可能也变了：下一个快照到了按新内容重建


## 谁已经搬出去住了（三十岁买了房、成了一家）：路牌上那一家写「老屋」
func _moved_out() -> Array:
	return Near.moved_out(life, int(LifeTime.at(int(life.get("turn", 0))).age))


func _fit_key() -> String:
	return "%s%s%s%s" % [life.get("abode"), my_role, _moved_out(), _dict(life.get("part_home"))]


func _other() -> String:
	return "mei" if my_role == "qing" else "qing"


# ======================================================================
# 层级与小部件
# ======================================================================

## 3D 的街景铺满全屏、不透明，底下这张纸一点看不见，显卡却整屏照算一遍：铺满的时候收起来
func _tuck_paper() -> void:
	paper.visible = world == null or not world.stage3d.visible


func _build_layers() -> void:
	var bg := CanvasLayer.new()
	bg.layer = -10
	add_child(bg)
	paper = ColorRect.new()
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
	fx.people_hook = _card_people
	juice = Juice.new()
	juice.main = self
	add_child(juice)
	fx.report_hook = juice.stage_report
	fx.report_shown.connect(func(): juice.cue("settle", -2.0))

	# 全屏菜单（透明，透出底下带颗粒的纸）
	page_back = PageBack.new()
	page_back.visible = false
	ui.add_child(page_back)
	screen = Control.new()
	screen.visibility_changed.connect(func():
		if not screen.visible:
			page_back.stop())
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(screen)

	# 世界里的 HUD（不挡点击）
	hud = Hud.new()
	hud.visible = false
	ui.add_child(hud)
	gestures = GestureTray.new(self)
	hud.add_child(gestures)
	promises = PromiseUi.new(self)
	snaps = DaySnap.new(self)
	add_child(snaps)
	hud.add_child(promises)
	lifts = LiftUi.new(self)
	hud.add_child(lifts)
	habits = HabitUi.new(self)
	hud.add_child(habits)
	sealed = SealedUi.new(self)
	hud.add_child(sealed)
	focus = FocusUi.new(self)
	hud.add_child(focus)
	hobby = FreeUi.new(self)
	hud.add_child(hobby)
	after = AfterMe.new(self)
	hud.add_child(after)
	aside = AsideUI.new(self)
	hud.add_child(aside)
	walk = WalkUI.new(self)   # 排在心思后头：点地面这一下先问它（牵着的时候点地面是换我领路）
	hud.add_child(walk)
	backs = BackUi.new(self)
	hud.add_child(backs)
	nicks = NickUi.new(self)
	add_child(nicks)
	hud.add_child(nicks.layer())
	goal_panel = GoalPanel.new()
	goal_panel.visible = false
	goal_panel.pressed.connect(info.show_goal_detail)
	hud.add_child(goal_panel)
	stat_strip = StatStrip.new()
	stat_strip.visible = false
	stat_strip.pressed.connect(habits.show_page)
	hud.add_child(stat_strip)
	# 牌子收着的时候，左上那一小条点一下就摊开（_hud_mood）
	hud_tap = Control.new()
	hud_tap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hud_tap.accessibility_name = "摊开看看"
	hud_tap.visible = false
	hud_tap.gui_input.connect(func(e: InputEvent):
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
			hud_tap.accept_event()
			_hud_open = HUD_OPEN
			juice.cue("page", -8.0))
	hud.add_child(hud_tap)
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
	action_btn.add_to_group("dock_btn")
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
	action_glyph.set_look("play", P.INK, P.PAPER_HI)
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
	slot_btn.add_to_group("dock_btn")
	var slot_lines := VBoxContainer.new()
	slot_lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slot_lines.alignment = BoxContainer.ALIGNMENT_CENTER
	slot_lines.add_theme_constant_override("separation", 0)
	slot_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_btn.add_child(slot_lines)
	slot_lines.offset_left = 64
	slot_lines.offset_right = -16
	slot_glyph = _dock_glyph("pause")
	slot_btn.add_child(slot_glyph)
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
	modal.color = Color(P.INK, 0.0)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.visible = false
	ui.add_child(modal)
	modal_back = Backdrop.new()
	modal.add_child(modal_back)
	cinema = CineUi.new(self)
	ui.add_child(cinema)
	ui.move_child(cinema, modal.get_index())   # 黑边在按钮上头、卡片底下
	drama = DramaUi.new(self)
	modal.add_child(drama.back())
	tells = TellUi.new(self)
	modal.add_child(tells.back())
	modal_who = Cutin.new()
	modal.add_child(modal_who)
	modal_center = CenterContainer.new()
	modal_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(modal_center)
	modal_card = Kit.card(Kit.accent, 52.0)
	Kit._accent_boxes.append(modal_card.get_theme_stylebox("panel"))
	modal_card.custom_minimum_size = Vector2(MODAL_WIDTH, 0)
	modal_center.add_child(modal_card)
	modal_card.draw.connect(func(): Paper.tape(modal_card, Vector2(modal_card.size.x / 2.0, 1.0)))
	# 横屏只有 1080 高：内容比屏幕高的时候，卡片不再长，里面滚
	modal_scroll = ScrollContainer.new()
	modal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# 滚动条的位置一直留着：卡片的高跟着字走，滚动条一露一藏让卡片差出 8 像素宽，有句话正好卡在这 8 像素上多折一行，
	# 版面就来回翻个没完，消息队列撑爆闪退（两个真客户端 12-24，「三根手指头」那张卡）
	modal_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	var modal_col := VBoxContainer.new()
	modal_col.add_theme_constant_override("separation", 0)
	modal_card.add_child(modal_col)
	modal_col.add_child(modal_scroll)
	modal_foot = MarginContainer.new()
	modal_foot.visible = false
	for side in ["left", "right", "bottom", "top"]:
		modal_foot.add_theme_constant_override("margin_" + side, MODAL_PAD if side != "bottom" else 6)
	modal_col.add_child(modal_foot)
	modal_body = VBoxContainer.new()
	modal_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_body.add_theme_constant_override("separation", 22)
	# 里头再留一圈：选项票斜出去的角、错开的色块、停上去变大的那一截，都不能让滚动区切掉
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "bottom", "top"]:
		pad.add_theme_constant_override("margin_" + side, MODAL_PAD if side != "top" else 6)
	modal_scroll.add_child(pad)
	pad.add_child(modal_body)
	modal.add_child(drama)
	modal.add_child(tells)
	modal_body.minimum_size_changed.connect(_fit_modal)
	ui.resized.connect(_fit_modal)

	ui.add_child(sealed.stage)  # 盖在弹窗上头：写字、拆信的时候整屏就这一张纸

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
	ui.add_child(toast)
	knocks = KnockUi.new(self)
	drama.ended.connect(knocks.on_drama)
	ui.add_child(knocks)
	keeps = KeepUi.new(self)
	ui.add_child(keeps)
	natures = NatureUi.new(self)
	add_child(natures)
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


## 一条条往下错开摆的选项（四个以内、旁边站着人的那种卡）：像楼梯一样一级级往右让
func _option_stairs(parent: Container) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 20)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(col)
	return col


func _stair(col: VBoxContainer, text: String, on_press: Callable) -> Button:
	var i := col.get_child_count()
	var b := Kit.button(col, text, on_press)
	Kit.make_option(b)
	b.add_theme_font_size_override("font_size", P.FS_H)
	b.custom_minimum_size.y = 92
	Kit.option_seal(b, i)
	Kit.option_lines(b)
	return b


## 选项那张票：和普通按钮一个框，字居中，几张票一样高
func _option(grid: Container, text: String, on_press: Callable) -> Button:
	var b := Kit.button(grid, text, on_press)
	Kit.make_option(b)
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 120
	# 左头一枚小印：甲乙丙丁，像在表上勾一格
	Kit.option_seal(b, grid.get_child_count() - 1)
	Kit.option_lines(b)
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
	goal_panel.slim = hud.slim
	hud_tap.position = hud.me_rect().position
	hud_tap.size = hud.me_rect().size
	hud_tap.visible = hud.slim
	stat_strip.position = Vector2(hud.left(), hud.stats_top())
	action_btn.offset_right = -Hud.SIDE - inset.y
	var big := MINE_SIZE if str(action_btn.get_meta("mode", "")) == "mine" else ACTION_SIZE
	action_btn.offset_left = action_btn.offset_right - big.x
	action_btn.offset_bottom = -DOCK_BOTTOM
	action_btn.offset_top = action_btn.offset_bottom - big.y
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
	var tall := modal_body.get_combined_minimum_size().y + MODAL_PAD + 6
	if tall > room and is_instance_valid(_pinned) and _pinned.get_parent() != modal_foot:
		_pin_down.call_deferred(_pinned)
	if modal_foot.visible:
		room -= modal_foot.get_combined_minimum_size().y
	modal_scroll.custom_minimum_size.y = minf(tall, room)


## 这张卡要按的那个钮（「往下过」「下一个被记住的日子」）。卡片放得下就待在原处，放不下就挪到滚动区外头：
## 原来它在折叠线底下，卡上只看得见半截字，得先知道能往下拖才过得去（实机 12-23：七十岁那道关、来信那天）
func _pin(b: Button) -> void:
	_pinned = b
	_fit_modal()


func _pin_down(b: Button) -> void:
	if not is_instance_valid(b) or b != _pinned or b.get_parent() == modal_foot or b.is_queued_for_deletion():
		return
	b.reparent(modal_foot, false)
	modal_foot.visible = true
	_fit_modal()


func _clear(box: Container) -> void:
	if box == modal_body and modal_foot != null:
		_pinned = null
		modal_foot.visible = false
		_clear(modal_foot)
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


## 提示条摆在哪。整页上在屏幕下半截正中；开着弹窗时那里正是弹窗的按钮，纸条贴到屏幕顶上；
## 在河畔里走着的时候正中站着人（两个人搭上伴那一下最要看的就是人），贴到左下角，和右下角那排按钮一样高。drop 是落下来那一下还差多少
func _toast_place(drop: float) -> void:
	_toast_drop = drop
	toast.anchor_top = {"top": 0.0, "corner": 1.0}.get(_toast_at, TOAST_ANCHOR)
	toast.anchor_bottom = toast.anchor_top
	var mid := 0.0
	if _toast_at == "top":
		mid = _toast_box.y / 2.0 + 8.0
	elif _toast_at == "corner":
		mid = (banner.offset_top - 14.0 if banner.visible else action_btn.offset_bottom) - _toast_box.y / 2.0
		var key: Control = hobby.go_key if hobby.go_key.visible else hobby.entry  # 那个角上摆着「爱好」或者「接着往前过」
		if key.visible:
			mid = key.position.y - ui.size.y - 16.0 - _toast_box.y / 2.0
		if is_instance_valid(hobby._shown) and hobby._shown.position.x > toast.offset_left + 60.0 and hobby._shown.position.x < toast.offset_right + 8.0:  # 底下正当中升着一张：挪到它上头，别压着左半边
			mid = minf(mid, hobby._low_mid(hobby._shown.size).y - ui.size.y - 14.0 - _toast_box.y / 2.0)
		var tip: Rect2 = guide.tip_rect()  # 头一世指着「爱好」的那张纸条也在这儿：站到它上头
		if tip.has_area() and tip.end.y > ui.size.y * 0.6 and tip.position.x < toast.offset_right:
			mid = minf(mid, tip.position.y - ui.size.y - 14.0 - _toast_box.y / 2.0)
		if hobby.ask_box.visible and hobby.ask_box.position.x < toast.offset_right:  # 问话的那一排伸到这儿来了：站到它上头
			mid = minf(mid, hobby.ask_box.position.y - ui.size.y - 12.0 - _toast_box.y / 2.0)
	toast.offset_top = mid + drop - _toast_box.y / 2.0
	toast.offset_bottom = mid + drop + _toast_box.y / 2.0


## 提示条多大。弹窗开着时缩成窄窄一条，少压着卡；左下角那条别伸到右边那排按钮底下（按三个都在的时候算）
func _toast_fit() -> void:
	_toast_at = "top" if modal.visible else ("corner" if hud.visible and not screen.visible else "mid")
	var over := _toast_at == "top"
	var most := 1320.0 if over else 860.0  # 卡上头只有窄窄一条地方：宁可长，不折成两行压着卡
	if _toast_at == "corner":
		most = clampf(ui.size.x + action_btn.offset_left - FILL_SIZE.x - SLOT_SIZE.x - DOCK_GAP * 3.0 - banner.offset_left - 64.0, 420.0, 860.0)
	var text := toast_label.text
	var fs := P.FS_LABEL if over else (30 if _toast_at == "corner" else P.FS_BODY)
	toast_label.add_theme_font_size_override("font_size", fs)
	# 短的一行写完；长的折行，纸条的大小自己算（自动换行的 Label 报不准最小尺寸）
	var f := P.font()
	var text_size := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var wrap := text_size.x > most
	if wrap:
		text_size = f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, most, fs)
		text_size.x = most
		text_size.y *= 1.28
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if wrap and _toast_at == "corner" else HORIZONTAL_ALIGNMENT_CENTER
	var pad := 8.0 if over else (20.0 if _toast_at == "corner" else 26.0)
	var face := toast.get_theme_stylebox("panel")
	face.content_margin_top = pad
	face.content_margin_bottom = pad
	_toast_box = text_size + Vector2(64, pad * 2.0 + 8.0)
	toast.anchor_left = 0.0 if _toast_at == "corner" else 0.5
	toast.anchor_right = toast.anchor_left
	toast.offset_left = banner.offset_left if _toast_at == "corner" else -_toast_box.x / 2.0
	toast.offset_right = toast.offset_left + _toast_box.x
	toast.pivot_offset = _toast_box / 2.0


func _toast(text: String) -> void:
	if after != null and after.on:
		after.say(text)  # 看着 TA 过的那几年：底下就一条字幕，不再叠一张小纸条
		return
	if drama.on or tells.on or duo.is_open():
		_toast_late = text  # 正演着呢：演完再说，别贴在两个人脸上
		return
	toast_label.text = text
	_toast_fit()
	if _toast_tween:
		_toast_tween.kill()
	toast.modulate.a = 0.0
	_toast_place(40.0)
	_toast_tween = create_tween()
	_toast_tween.set_parallel(true)
	_toast_tween.tween_property(toast, "modulate:a", 1.0, 0.18)
	_toast_tween.tween_method(_toast_place, 40.0, 0.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tween.set_parallel(false)
	_toast_tween.tween_interval(2.6)
	_toast_tween.tween_property(toast, "modulate:a", 0.0, 0.6)


## 卡合上了，贴在卡上头那条窄地方的小纸条回到平常的角上，不然正盖着顶上那几行字
func _toast_back() -> void:
	if _toast_at == "top" and not modal.visible and toast.modulate.a > 0.0:
		_toast_fit()
		_toast_place(0.0)


## 整屏的一场要开了：还挂着的那张小纸条马上收，不然正贴在两个人的脸上
func hush_toast() -> void:
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(toast, "modulate:a", 0.0, 0.15)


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
	if not _staging:
		page_back.stop()


## 整页：左边方格纸上一栏字和按钮，右边人站在老楼的傍晚里（ui/page_back.gd）。返回内容栏。
## look、word、people 见 page_back.play；head 是大标题，不要就给空串
func stage_page(id: String, head: String, look: String, word := "", people: Array = [], width := STAGE_WIDTH) -> VBoxContainer:
	_staging = true
	page_back.play(look, word, people)
	_show_screen(id, true, width)
	_staging = false
	body.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	# 滚动区只占左边这一栏：滚动条别跑到人身后去
	var frame := screen.get_child(0) as MarginContainer
	var fit := func(): frame.add_theme_constant_override("margin_right", maxi(24, int(ui.size.x - width - 130.0 - Kit.safe_sides(ui).x)) if look != "split" else 24)
	fit.call()
	frame.resized.connect(fit)
	if head != "":
		Kit.title(body, head, 104, Kit.accent)
		_gap(body, 6)
	return body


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
	# 左边一张纸上是标志和一条条大字，右边是画（title_art.gd 定版面）
	var col := VBoxContainer.new()
	var slot := art.buttons_rect()
	col.position = slot.position
	col.size = Vector2(slot.size.x, 0)
	col.add_theme_constant_override("separation", 2)
	screen.add_child(col)
	if content.is_empty():
		_label(col, "没有找到 data/content.json，请先在仓库根目录运行 npm run content", 32, P.MEI)
		return
	# 一个人过：对门由电脑陪着（网页版在页面里跑，安装包连服务器），打开就能从投胎过到结局
	var first: Button = null
	for it in [["一个人过 · 有个同岁的人陪着", 62, P.QING, lobby.show_solo], ["两个人过 · 两台手机连着" if in_city() else "联机 · 和 TA 一起过一辈子", 62, P.MEI, lobby.show_online],
			["逛河畔里 · 拍照", 46, P.QING, _start_preview], ["人物册", 46, P.MEI, _show_portraits]]:
		var b := TitleItem.new(it[0], it[1], it[2], col.get_child_count())
		b.pressed.connect(it[3])
		col.add_child(b)
		if first == null:
			first = b
	first.grab_focus()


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
	real_names = names
	life = {"turn": 0}
	last_world = {}
	_enter_world()
	_preview_minute = 930.0       # 从下午走到黄昏：头一眼就是最好看的那阵光
	_stage_shown = "young"
	world.set_stage("young")
	_toast("点地面走动，右上角能拍照，三十个地方随便去。回标题选「一个人过」就能开始这一生。")


func _process(delta: float) -> void:
	if world == null:
		return
	if offline_preview:
		_preview_minute = fmod(_preview_minute + delta * 4.0 - 390.0, 930.0) + 390.0
		hud.minute = _preview_minute
		world.set_minute(_preview_minute)
	if _toast_late != "" and not drama.on and not tells.on and not duo.is_open():
		var late := _toast_late
		_toast_late = ""
		_toast(late)
	elif _toast_at == "corner" and toast.modulate.a > 0.0:
		_toast_place(_toast_drop)  # 说着的工夫底下换了一排（问话来了、「爱好」露出来了）：跟着让开
	world.watching = _other() if after.on else ""
	world.controllable = not modal.visible and not screen.visible and (not world.playing or world.drift) and not sysmenu.is_open() and not after.on and not knocks.busy() and not keeps.busy() and not backs.busy() and not skies.is_open() and sealed.mode == ""
	_pump_era(delta)
	_hud_mood(delta)
	_refresh_partner()
	_sweep_clock(delta)
	var veiled := not offline_preview and Unveil.of(self) != Unveil.ALL  # 一世头一天：牌子还没露全，底下也没什么可按
	world.hush = veiled or drama.on or tells.on or hobby.on()  # 停下来做爱好的时候，点位上的事都做不了
	if world.free_walk and "curtain" in world:
		world.curtain = drama.on or tells.on or cinema.hiding()
	if veiled or modal.visible or after.on or cinema.hiding() or aside.showing():  # TA 那件事没完，日子停着，底下没什么可按
		action_btn.visible = false
		slot_btn.visible = false
		fill_btn.visible = false
		menu_box.visible = false
		return
	fill_btn.visible = false
	menu_box.visible = false
	if hobby.on():  # 停下来做爱好：底下那几颗按钮是它自己的
		action_btn.visible = false
		slot_btn.visible = false
		return
	if focus.auto():
		dock.show_auto(focus.sub_text())
		return
	match dock.slot_state():
		"playing":
			# 这一段正在眼前过：什么都不用点
			action_btn.visible = false
			slot_btn.visible = false
		"full":
			# 一件一件把这一段做满了：等 TA，或者等这一段过去
			dock.set_action("", "这一段做满了", waits.slot_wait_text() if not dock.ready_of(_other()) else "", true)
			slot_btn.visible = false
		"decided":
			# 定下了还能改：按钮变成「改主意」，底下写定了什么、在等谁
			dock.set_action("cancel", "改主意", dock.decided_text() + waits.slot_tail(), false)
			slot_btn.visible = false
		"busy":
			# 前几段就开始的事（上学、上班）：撤不回，只等这一段过去
			dock.set_action("", dock.decided_text(), waits.slot_wait_text() if not dock.ready_of(_other()) else "", true)
			slot_btn.visible = false
		_:
			dock.show_spot_action()
			dock.set_slot_btn()
			dock.place_slot_btn()


## 牌子收着还是摊开。日子照着心思自己过的时候没什么要拿主意的：三块牌子收成一行，街和人让出来；
## 自己动手、等着定心思、点开看的那几秒、头一天牌子还没露全的时候摊开（docs/UI.md「收着和摊开」）
func _hud_mood(delta: float) -> void:
	_hud_open = maxf(0.0, _hud_open - delta)
	var slim := not offline_preview and not after.on and _hud_open <= 0.0 and (focus.auto() and not focus.due() or world.free_walk) and (world.free_walk or not hobby.on()) and Unveil.of(self) == Unveil.ALL
	if slim == hud.slim:
		return
	hud.slim = slim
	_layout_hud()
	stat_strip.visible = not slim and not stat_strip.stats.is_empty() and hud.visible


## 断线提示条最宽 740，但别压到底下那排按钮：16:9 的屏上会盖住「就这么过」左头的暂停记号
func _place_banner() -> void:
	if banner == null or slot_btn == null:
		return
	banner.offset_right = minf(banner.offset_left + 740.0, ui.size.x + slot_btn.offset_left - DOCK_GAP)


## 钟上显示几点：这一段在过就是大家的钟；还在定的时候是我自己的钟（一件一件做掉的已经拨过去了）；刚做完一回，钟在眼前拨过去
func _shown_minute() -> float:
	var m := float(last_world.get("minute", 390))
	if hobby.on():
		return hobby.minute()
	if _clock_to >= 0.0:
		return lerpf(_clock_from, _clock_to, ease(clampf(_clock_t / CLOCK_SWEEP, 0.0, 1.0), -2.0))
	var me: Dictionary = _dict(_dict(last_world.get("actors")).get(_other() if after.on else my_role))
	return maxf(m, float(me.get("pm", m)))


## 街上按几点摆人、亮灯：跟着我的钟走，但别走出服务器还在的这一段。
## 一段正好做满时我的钟停在段尾（比如 8:00），8:00 已经算下一段：街坊会按下一段整批重搭，
## 而下一个 WORLD 又把钟拨回这一段，一秒来回五趟；底下的按钮也会按下一段的空当说「还能改主意」
func _world_minute(m: float) -> float:
	if hobby.on():
		return m
	var s := clampi(int(last_world.get("slot", world.slot if world != null else 0)), 0, WorldView.SLOTS.size() - 1)
	if world != null and world.free_walk and float(last_world.get("minute", 0)) > float(WorldView.SLOTS[s][1]):
		return m  # 在街上耽搁过了这一段（服务器的 townClk）：天色照钟上的，别亮回去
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
		text = nicks.with_name(text, int(say.get("n", 0)))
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
	return "网有点慢"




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
		net.sealed_state.connect(sealed.on_state)
		net.failed.connect(func(_text: String): sealed.unsent())
		net.tandem_beat.connect(tandem.on_beat)
		net.duo_beat.connect(duo.on_msg)
		net.side_heard.connect(skies.on_msg)
		net.pursuit_heard.connect(hobby.on_msg)
		net.connection_changed.connect(skies.on_line)
		net.aside_beat.connect(aside.on_beat)
		net.talk_state.connect(talk.on_talk)
		net.walk_beat.connect(walk.on_beat)
		net.emote_received.connect(gestures.receive)
		net.photo_film.connect(photo_call.on_film)
		net.knock_heard.connect(knocks.on_knock)
		net.keep_changed.connect(keeps.on_keep)
		net.nature_changed.connect(natures.on_nature)
		net.nick_changed.connect(nicks.on_msg)
		net.back_beat.connect(backs.on_beat)
		net.tell_changed.connect(tells.on_tell)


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
		cards.on_refused()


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
		var they_gone := partner_gone(_dict(last_world.get("actors")), my_role, _other())
		if now_online:
			_toast("TA 上线了")
		elif not they_gone and not after.on:  # TA 走了以后只是在看：没有日子要影子替；我走了以后底下那条字幕会说日子停着
			_toast("TA 下线了，TA 的影子会替 TA 过日子")


# ======================================================================
# 快照：决定现在该显示哪一页
# ======================================================================

func _on_snapshot(data: Dictionary) -> void:
	real_names = data.names
	_set_role(str(data.you))
	juice.on_snapshot(data)
	talk.again()
	life = data.life
	nicks.rename()
	DaySnap.DayAlbum.line = str(data.get("lifelineId", ""))
	if _fit_key() != _fitted_for:
		_fit_content(true)
	if life.get("log") is Array:
		life.log = Near.say_all(life.log, life.get("abode"), events_by_id, my_role)
		WorkWords.from_log(events_by_id, life.log, my_role)
	var entries: Array = life.log if life.get("log") is Array else []
	_puppet_recent = entries.filter(func(e): return e is Dictionary and e.get("puppet") is Dictionary).slice(-2)
	keeps.on_life(life)
	natures.on_life(life)
	tells.on_life(life)
	hobby.on_life(life)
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
				world.stage3d.recall()
				world.on_life(life, solo_line)
			var w: Variant = life.get("world")
			if w is Dictionary:
				world.apply_snapshot_actors(w.get("actors"))
				last_world["minute"] = w.get("minute", 390)
				last_world["rest"] = w.get("rest", false)
				last_world["event"] = w.get("event")
				if w.has("slot"):
					last_world["slot"] = w.get("slot")  # 街上的钟夹在这一段里（_world_minute），别等第一条 WORLD
				_resume_event(w.get("event"))
			if AfterMe.watching(life, my_role):
				after.begin()
			_refresh_hud()
			if AfterMe.watching(life, my_role):
				return
			sealed.on_snapshot(life)
			waits.on_snapshot(data)  # 我不在的时候过了什么，先说一遍
			duet.on_snapshot()  # 影子替我选过的，现在问我
		"ended":
			after.reset()
			sealed.on_snapshot(life)
			_gone = ""  # 两个人都走了：直接放一生，离世那一页不再单独弹
			ending.show_ending()


## 重连时如果正卡在一件事里：把选择框弹回来（选过了就显示「等 TA」）
func _resume_event(pe: Variant) -> void:
	if not pe is Dictionary or not pe.roles.has(my_role):
		_held_event = {}  # 我不在的时候影子替我选完了：压着的那件已经结了
		if modal.has_meta("waiting_event"):
			_close_modal()
		if pe is Dictionary:
			aside.offer({"event": pe})
		return
	var mine: Variant = pe.get("mine")
	if modal.visible and str(modal.get_meta("waiting_event", "")) == str(pe.eventId):
		talk.resume(pe)
		duo.resume(pe)  # 双人戏：断着的那会儿对方动了什么，要一整份回来
		# 选是选了，消息正好断在路上：服务器那边还空着。替他再送一遍，不然两头都写着「等 TA」，谁也不动
		if mine == null and str(modal.get_meta("chosen", "")) != "":
			net.choose(str(modal.get_meta("chosen")))
		return
	if mine == null:
		var again: Dictionary = pe.duplicate()
		again.erase("ride")  # 车早到了，别再演一遍
		cards.on_event_started({"event": again})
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
	_build_world()
	_layout_hud()
	_refresh_hud()
	if not offline_preview:
		guide.enter()


## 搬家：旧的那张图拆掉，按新内容再搭一个。长大的过场卡要是也赶在这天，照旧由 _grow_up 弹
func _move_house() -> void:
	var stage := _stage_shown
	world.queue_free()
	_build_world()
	if stage != _stage_shown:
		_stage_shown = stage
		world.set_stage(stage)


## 这个包是不是走着玩的。桌面上试：godot --path client -- --city
static func in_city() -> bool:
	return OS.has_feature("walk") or "--city" in OS.get_cmdline_user_args()


func _build_world() -> void:
	world = load(CITY).new() if in_city() else WorldView.new()
	world.net = null if offline_preview else net
	add_child(world)
	world.setup(content, my_role, real_names)
	world.stage3d.visibility_changed.connect(_tuck_paper)
	_tuck_paper()
	var t := LifeTime.at(int(life.get("turn", 0)))
	_stage_shown = str(t.stage)
	world.set_stage(_stage_shown)
	world.set_look(_era_look())
	world.age = int(t.age)
	Money.set_age(int(t.age))
	world.set_home_look(_home_wealth(), Era.decade(_era_now()))
	world.on_life(life, solo_line)
	cinema.attach(world)
	world.move_report.connect(_on_move_report)
	world.note.connect(_toast)
	world.took.connect(focus.take)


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
	_tuck_paper()
	hud.visible = false
	gestures.reset()
	promises.reset()
	photo_call.reset()
	lifts.reset()
	habits.reset()
	knocks.reset()
	keeps.reset()
	natures.reset()
	nicks.reset()
	backs.reset()
	tells.reset()
	sealed.reset()
	focus.reset()
	hobby.reset()
	aside.reset()
	walk.reset()
	after.reset()
	_gone = ""
	hud.partner = {}
	hud.pointer = {}
	_era_queue.clear()
	_met = false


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


## 服务器发来的一句话：两个人不住一处，里头的「对门」换掉。没有就是 null
func _told(text: Variant) -> Variant:
	return Near.say(text, life.get("abode")) if text is String else null


## 两个人身上看得出的家境：穿富贵那身、清贫那身还是平常的（world3d/means3d.gd）。
## 一季算一回，身上的标记变了（买了房、挑了衣服）再算：兜里的钱一直在动，不能花着花着当街换了一身
func _means() -> Dictionary:
	var persons := _dict(life.get("persons"))
	var purse: Variant = last_world.get("money")
	var turn := int(life.get("turn", 0))
	var key := hash([turn, purse is Dictionary, _dict(persons.get("qing")).get("flags"), _dict(persons.get("mei")).get("flags")])
	if key != _means_key:
		_means_key = key
		_means_now = {}
		for r in ["qing", "mei"]:
			# WORLD 还没来，不知道兜里多少：先照投的胎穿
			var age := int(LifeTime.at(turn).age) if purse is Dictionary else 0
			_means_now[r] = Means3D.of(_dict(persons.get(r)), float(_dict(purse).get(r, 0.0)), age, _dict(content.get("birth")))
	return _means_now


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
		world.stage3d.set_means(_means())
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
	if after.on:
		# 我不在了：日历牌留着（TA 的岁数、几点了），我的四根条、钱、纸带、成长账都收起来
		hud.tag = ""
		hud.needs = {}
		hud.bond = last_world.get("bond", life.get("bond", {}))
		hud.money = -1
		hud.note = ""
		hud.story = {}
		hud.kid = {}
		goal_panel.visible = false
		stat_strip.visible = false
		return
	hud.slot_name = str(WorldView.SLOTS[world.slot][2]) if world != null else ""
	hud.playing = bool(last_world.get("playing", false))
	# 日历牌色条上的那个词：今天要去哪（上学 / 上班 / 出摊），不用去就是休息
	var my_track: Dictionary = _dict(_dict(last_world.get("tracks")).get(my_role))
	var duty: Dictionary = _dict(my_track.get("duty"))
	hud.tag = "岁数停着" if hobby.on() else str(duty.get("label", "")) if not duty.is_empty() else ("休息" if bool(last_world.get("rest", false)) and int(t.age) >= 6 else "")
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
	stat_strip.set_habits(content, _dict(_dict(last_world.get("habits")).get(my_role)))
	stat_strip.visible = not my_stats.is_empty() and hud.visible and not hud.slim
	hud.bond = last_world.get("bond", life.get("bond", {}))
	world.bond_close = float(hud.bond.get("close", 0.0))
	var st: Dictionary = _dict(last_world.get("story"))
	# 没有「下一件事」了（docs/CUES.md）：这张小签只有连着还没更新的服务器才出来
	var told: Variant = _told(_dict(st.get("next")).get(my_role))
	hud.story = {} if not (told is String and told != "") or hobby.on() else {"chapter": st.get("chapter", 0), "title": guide.chapter_title(int(st.get("chapter", 0)), str(st.get("title", ""))), "next": told, "force": st.get("force", false)}
	hud.kid = _kid_of(my_role)
	if world != null:
		world.kid_age = int(hud.kid.get("age", 0)) if not hud.kid.is_empty() else -1
	Unveil.dress(self)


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
	if walk.on():
		small = "和你牵着手 · " + where
	if decided:
		small = "定了 · " + small
	var color := P.role_color(_other())
	var their_name := str(names.get(_other(), "TA"))
	# 不住一个地方的：没在忙的时候，小字后头带一句住哪儿（快照 life.abode 和 rolls[TA].home，server/src/home.ts）
	var abode: Dictionary = _dict(life.get("abode"))
	if small.length() <= 5 and str(abode.get(my_role, "")) != str(abode.get(_other(), "")):
		var lives := str(_dict(_dict(_dict(life.get("rolls")).get(_other())).get("home")).get("place", ""))
		if Near.one_roof(life, world.age):
			small += " · 跟你住一块儿"
		elif lives != "":
			small += " · 住" + lives
	var tag := their_name if Near.known(life) else "？"  # 头顶的名牌、屏幕边那个圆
	if other.display_name != tag:
		other.display_name = tag
		other.queue_redraw()
	if not Near.known(life):
		# 还没碰上：不知道叫什么、在做什么，只知道城里有这么个人。认识了那张卡一弹，名字才写上
		their_name = "还不认识"
		big = "有个同岁的人"
		small = "住" + Near.place_of(content, abode, _other())
	hud.partner = {"name": their_name, "color": color, "online": online, "big": big, "small": small, "go": walk.word()}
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
	var at: Vector2 = world.on_screen(other)
	var view := Rect2(Vector2.ZERO, ui.size)
	if view.grow(-20.0).has_point(at) or modal.visible:
		hud.pointer = {}
		if said != "":
			# 人在画面里：纸条冒在头顶上（让开做事时头上那个小气泡）
			var lift := 84.0 if other.action_label != "" else 50.0  # 正做着事的，头上还有「……中」那行字和小气泡
			var head: Vector2 = world.on_screen(other, other._height() + lift)
			if cinema.rolling():
				head = cinema.over_head(_other())
			hud.speech = {"text": said, "at": head.round(), "side": Vector2.UP, "color": color}
		return
	var box_top := hud.left_end() + 24.0  # 让开左上的牌子
	var box := Rect2(70.0 + hud.inset.x, box_top, ui.size.x - 140.0 - hud.inset.x - hud.inset.y, ui.size.y - (230.0 if world.free_walk else 70.0) - box_top)      # 城里底下那一条留给手边的按钮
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
	if (action_btn.visible or slot_btn.visible) and edge.x > corner_x - 70.0 and edge.y > action_btn.position.y - 70.0:
		edge.y = action_btn.position.y - 70.0
	if world.free_walk:      # 城里左边还有小地图：别压在它上头
		edge.y = world.clear_mini(edge)
	hud.pointer = {"at": edge.round(), "dir": d.normalized().snappedf(0.02), "color": color, "name": tag}
	if said != "":
		# 走出画面了：纸条贴在屏幕边那个圆的里侧
		var inward := -d.normalized()
		var side := Vector2(signf(inward.x), 0.0) if absf(inward.x) >= absf(inward.y) else Vector2(0.0, signf(inward.y))
		hud.speech = {"text": said, "at": (edge + side * 40.0).round(), "side": side, "color": color}


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


func _refresh_goal(my_track: Dictionary) -> void:
	var goals: Dictionary = _dict(last_world.get("goals"))
	goal_panel.visible = last_world.has("goals") and hud.visible and not hobby.on()  # 停下来的时候那儿摆熟练度
	goal_panel.goal = goals.get(my_role)
	goal_panel.their_goal = goals.get(_other())
	goal_panel.hush = tells.hides(goal_panel.their_goal)
	goal_panel.alone = partner_gone(_dict(last_world.get("actors")), my_role, _other())
	goal_panel.my_color = P.role_color(my_role)
	goal_panel.their_color = P.role_color(_other())
	goal_panel.their_name = str(names.get(_other(), "TA")) if Near.known(life) else "TA"
	goal_panel.eff = float(_dict(last_world.get("eff")).get(my_role, 1.0))
	goal_panel.track = str(my_track.get("label", ""))
	goal_panel.stats = _dict(_dict(last_world.get("stats")).get(my_role))
	if world != null:
		world.goal_keys = goal_keys(goal_panel.goal, events_by_id)


## 对门走了没有：WORLD 的 actors 里我在、TA 那一格是空的（服务器 world.actors[role] = null）。WORLD 还没到不算
static func partner_gone(actors: Dictionary, me: String, them: String) -> bool:
	return actors.get(me) is Dictionary and actors.has(them) and not (actors.get(them) is Dictionary)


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


func _on_world_state(data: Dictionary) -> void:
	data = hobby.bend(data)
	last_world = data
	# 压着的那件事：EVENT 之后到的 WORLD 里没有它了（TA 先选完、影子替我选了），就是结了，关卡时别再弹
	if not _held_event.is_empty():
		var live: Variant = data.get("event")
		if not (live is Dictionary and str(live.get("eventId", "")) == str(_dict(_held_event.get("event")).get("eventId", "-"))):
			_held_event = {}
	juice.on_world(data)
	tandem.on_world(data)
	duo.on_world(data)
	aside.on_world(data)
	talk.on_world(data)
	waits.on_world(data)
	promises.on_world(data)
	photo_call.on_world(data)
	lifts.on_world(data)
	habits.on_world(data)
	knocks.on_world(data)
	walk.on_world(data)
	hobby.on_world(data)  # 在心思前头：人由谁领着走，要两边都看
	focus.on_world(data)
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
	cards.on_world(ev)
	if ev != null and modal.visible and modal.has_meta("waiting_event"):
		var s := modal_body.get_node_or_null("Status") as Label
		if s != null and ev.roles.has(_other()):
			s.text = WaitUI.partner_line(waits.hold(), bool(ev.chosen[_other()]))


# ======================================================================
# 弹窗的开合、日志进来怎么播、年代卡。事件和关口的那几张卡（选择框、选路、等 TA、结果、镜像、判定）在 ui/event_cards.gd；自己点开看的三张（下一道关、成长账、本事）在 ui/info_cards.gd
# ======================================================================


## width：卡片多宽。普通的 MODAL_WIDTH；选项并排或左右分栏的用 MODAL_WIDE / _options_width()
## browse：自己点开看的卡（下一道关、成长账、本事），返回键就合上；别的卡要按卡上的按钮
func _open_modal(width := MODAL_WIDTH, browse := false) -> void:
	drama.stop()  # 正演着又有卡要弹：卡要紧，戏收掉
	tells.stop()
	day_card = null
	_clear(modal_body)
	modal.set_meta("browse", browse)
	var fresh := not modal.visible
	modal_card.custom_minimum_size.x = minf(width, ui.size.x - 96.0)
	modal_card.size = Vector2.ZERO  # 上一张卡要是更宽更高，别把这张撑着
	modal_scroll.scroll_vertical = 0
	if modal.has_meta("waiting_event"):
		modal.remove_meta("waiting_event")
	if modal.has_meta("chosen"):
		modal.remove_meta("chosen")
	if modal.has_meta("result"):
		modal.remove_meta("result")
		_bring_home()
	if modal.has_meta("gate_only"):
		modal.remove_meta("gate_only")
	modal.set_meta("turns", false)
	modal.visible = true
	action_btn.visible = false
	slot_btn.visible = false
	if _toast_at != "top":  # 还挂着的提示条让到顶上去，别压住这张卡的按钮
		_toast_fit()
		_toast_place(_toast_drop)
	# 世界褪成淡的，卡片从底下递上来（docs/UI.md「动效」）
	modal_center.offset_left = 0.0
	modal_center.offset_right = 0.0
	modal_who.clear()
	modal_back.play(fresh)
	if _modal_tween:
		_modal_tween.kill()
	modal_card.modulate.a = 0.0
	modal_card.offset_transform_enabled = true
	modal_card.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	modal_card.offset_transform_position = Vector2(0.0, 90.0 if fresh else 30.0)
	modal_card.offset_transform_rotation = 0.012 if fresh else 0.0
	_modal_tween = create_tween().set_parallel(true)
	_modal_tween.tween_property(modal_card, "modulate:a", 1.0, 0.06).set_delay(0.04)
	_modal_tween.tween_property(modal_card, "offset_transform_position", Vector2.ZERO, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.04)
	_modal_tween.tween_property(modal_card, "offset_transform_rotation", 0.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.04)


## 整屏的卡（长大、年代、开场白）右边站着谁：两个人现在的样子。对门走了就只剩我
func _card_people() -> Array:
	var stage := _stage_shown if world != null and _stage_shown != "" else "childhood"
	var out: Array = []
	for role in ["qing", "mei"]:
		if role != my_role and partner_gone(_dict(last_world.get("actors")), my_role, role):
			continue
		out.append({"role": role, "stage": stage, "season": world.stage3d.clothes_season(role) if world != null else "", "pose": "wave" if role == my_role else "idle", "side": 1, "at": 0.67 if role == "qing" else 0.885, "big": 1.12 if role == my_role else 0.84})  # 招手那张取景远，不招手的缩一缩，两个人的头才一般大
	return out


## 弹窗旁边站上人像：people 是 [[role, pose], …]，一个人站左边、卡片往右让；两个人一左一右、卡片居中。
## 开完弹窗（_open_modal）再调。返回卡片最宽能多宽；没有人像（平面画面、扛不住 3D）时弹窗照旧，返回 -1
func _stand(people: Array) -> float:
	if world == null or people.is_empty() or not Cutin.ok():
		return -1.0
	var out: Array = []
	for i in people.size():
		var role := str(people[i][0])
		var a: Variant = world.actors.get(role)
		if a == null or partner_gone(_dict(last_world.get("actors")), my_role, role) and role != my_role:
			continue
		out.append({"role": role, "stage": str(a.stage), "season": world.stage3d.clothes_season(role), "pose": str(people[i][1]), "side": -1 if role == my_role else 1, "big": 0.92})
	if out.is_empty():
		return -1.0
	modal_who.play(out)
	var both := out.size() > 1
	var room := ui.size.x - (960.0 if both else 640.0)
	# 一个人站着，卡片往另一边让
	var left := not both and int(out[0].side) < 0
	modal_center.offset_left = 560.0 if left else 0.0
	modal_center.offset_right = 0.0 if both or left else -560.0
	modal_card.custom_minimum_size.x = minf(modal_card.custom_minimum_size.x, room)
	return room


## 结果卡收走的时候，卡片上演的高兴、难过带回街上：街上那两个人接着演，走路的样子也跟着变。
## 卡片按「往下过」关掉、卡片接着换卡片，两头都要叫
func _bring_home() -> void:
	for r: String in modal_who.shown:
		if world != null and world.actors.has(r):
			world.actors[r].feel(modal_who.shown[r])
	cinema.on_mood(str(modal_who.shown.get(my_role, "")))
	modal_who.shown = {}


func _close_modal() -> void:
	modal.set_meta("turns", false)
	drama.stop()
	tells.stop()
	modal.visible = false
	_toast_back.call_deferred()
	var dusk := day_card != null or str(modal.get_meta("result", "")) == "event"  # 小时候一眨眼的日子没有收工的卡，跟着一件事的结果问
	day_card = null
	if modal.has_meta("waiting_event"):
		modal.remove_meta("waiting_event")
	if modal.has_meta("chosen"):
		modal.remove_meta("chosen")
	if modal.has_meta("result"):
		modal.remove_meta("result")
		_bring_home()
	if modal.has_meta("gate_only"):
		modal.remove_meta("gate_only")
	if _replaying or ((dusk or keeps.busy()) and keeps.take_turn(_next_up)):
		return  # 一章过完了，收工的卡、事的结果合上：先各留一天，压着的事看完再说。刚合上的是心思、习惯这些小页子就不问，别一张接一张（docs/PACE.md）
	_next_up()


## 卡都合上了：压着的结果、压着的事、该等的、欠着的话，一样一样接着来
func _next_up() -> void:
	if _replay_held() or after.on:
		return
	if waits.check():
		return
	duet.check_owed()  # 还有欠着的话就接着问


## 这张卡是给人看结果的（关口揭晓、自己那件事的下文、默契结算、心愿、拉钩、讣告）：开卡以后调一下。
## 没关之前新来的事先压着（ui/event_cards.gd → on_event_started），关了再弹：过完关当场就有一件自己的事等着的那天，揭晓不会被它盖掉
## small：挑习惯、说说 TA、揭纸条这类小页子的结果，不是今天碰上的事，「留一天」不跟在它后头问
func _keep_result(small := false) -> void:
	modal.set_meta("result", "small" if small else "event")


## 正看着一张自己的卡：结果、收工页、挑习惯、定心思、说说 TA、你不在的时候、翻看的账。只有事情本身的卡（waiting_event）不算。
## 这时候新来的事和结果都排在后头（_held_event / _held_logs），合上一张再弹一张，别顶掉
func reading() -> bool:
	return modal.visible and not modal.has_meta("waiting_event")


## 台子上那件事已经结了，只是还在演最后那一下、结算卡还没翻：从这会儿起就算看着结果。
## 不说这一声，这一两秒里来的下一件事会当场弹出来，紧跟着又被翻出来的结算卡盖掉：那件事没地方选，卡死
func settled() -> void:
	modal.remove_meta("waiting_event")


## 日结卡、结果卡开着时压下来的：先补结果（关口揭晓、自己那件事），再弹那件事。
## 那件事要是在压着的时候已经结了（TA 先选完、我掉线影子替我选了），就不弹了，不然弹出来的「等 TA」永远关不掉
func _replay_held() -> bool:
	_replaying = true
	while not _held_logs.is_empty() and not modal.visible:
		var held_log: Dictionary = _held_logs.pop_front()
		if str(held_log.get("kind", "")) == "day":
			if not focus.skim.take_day(held_log):
				_show_day(held_log)
		elif str(held_log.get("kind", "")) == "back":
			backs.reveal(held_log)
		else:
			cards.show_result(held_log)
	if not modal.visible and not _held_event.is_empty():
		var held := _held_event
		_held_event = {}
		cards.on_event_started(held)  # 还压着就是还没结（结了的话 LOG / WORLD / 重连快照已经把它清掉了）
	_replaying = false
	return modal.visible


func _on_log_entries(data: Dictionary) -> void:
	data.entries = Near.say_all(data.entries, life.get("abode"), events_by_id, my_role)
	WorkWords.from_log(events_by_id, data.entries, my_role)
	if Traces.note(life, data.entries) and world != null:
		world.stage3d.recall()
	var mine_gone: bool = after.on or data.entries.any(func(x): return str(x.get("kind", "")) == "death" and AfterMe.who(x, real_names) == my_role)
	if not mine_gone:
		juice.on_log(data.entries)
	for e in data.entries:
		var kind := str(e.kind)
		if mine_gone and kind != "death":
			if after.on:
				after.on_entry(e)  # 我不在了：自己的小结、心愿、习惯都不再弹，挑几样写成底下的字幕
			continue
		aside.on_entry(e)
		if e.get("meet") == true and world != null and not offline_preview:
			_met = true
			Near.meet(life)
			_era_wait = maxf(_era_wait, 0.5)
		if drama.on:
			if drama.part == "before" and _dict(e.get("events")).get(my_role) == drama.event_id:
				drama.stop()  # 还没演完，这件事已经结了（影子替我选了）：直接看结果
			elif kind in ["mirror", "milestone", "solo", "day"]:
				_held_logs.append(e)  # 演着的时候来的都排在后头。最后那个傍晚一过就是夜里，别让日结卡把话盖掉
				continue
		var echo: bool = kind == "solo" and e.get("duet") is Dictionary and e.duet.get("echo") == true
		if kind in ["mirror", "milestone", "solo"] and not echo:
			if not _held_event.is_empty() and str(_dict(_held_event.get("event")).get("eventId", "")) in _dict(e.get("events")).values():
				_held_event = {}  # 压着的那件结了
			if reading() or modal.visible and modal.has_meta("gate_only"):
				_held_logs.append(e)  # 手上还看着一张、只剩一条路的那道关还没按：揭晓排在后面，别把这张卡盖掉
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
		elif kind == "back":
			backs.on_entry(e)
		elif kind == "habit":
			habits.on_entry(e)
		elif kind == "focus":
			focus.on_entry(e)
		elif kind == "pursuit":
			hobby.on_entry(e)
		elif kind == "hush":
			# TA 瞒着我的事（服务器 secret.ts）：只知道有这么一件。还不认识的人，连这一句也没有
			if Near.known(life):
				_toast(SecretCard.hush_line(str(names.get(_other(), "TA"))))
		elif kind == "together":
			if not (world.free_walk and world.drift and not world.ta_beside()):      # 人在街上逛着，TA 不在跟前：这句说的不是眼前
				_toast("同框 · " + str(e.text))
		elif kind in ["mirror", "milestone", "solo"] and not echo:
			cinema.on_entry(e)
			cards.show_result(e)
		elif echo:
			duet.show_echo(e)
		elif kind == "day":
			if reading():
				_held_logs.append(e)  # 上一张还没看完，收工页等一等
			elif not focus.skim.take_day(e):  # 剪着过的那天不弹收工页，相片落在旁边（ui/skim_ui.gd）
				_show_day(e)
		elif kind == "era":
			# 年代大事：「年代 · 标题」。在河畔里就排进年代卡（等关口揭晓、收工小结关了才弹，_pump_era），不在就一行字带过
			if world != null and not offline_preview:
				_era_queue.append(e)
				_era_wait = maxf(_era_wait, 0.5)
			else:
				_toast(Era.log_line(e))
		elif kind == "home":
			# 家里添了样东西（content/home.yaml）：一行字带过，不弹窗。屋里那样东西当天就摆出来了（home_life.gd）
			# 自己攒回来的（nest）不走这行：有自己的卡（pursuit/parts/home.gd）
			var h := _dict(e.get("home"))
			var thing := str(h.get("name", ""))
			if thing == "" or bool(h.get("nest", false)):
				continue
			if str(h.get("role", "")) == my_role:
				var line := str(e.get("text", ""))
				_toast("家里添了 · %s" % thing + ("　" + line if line != "" else ""))
			else:
				_toast(("对门家添了%s" if Near.next_door(life.get("abode")) else "TA 家添了%s") % thing)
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
			# 离世：整屏一页，等今天的小结合上再弹（_pump_era）
			_gone = AfterMe.who(e, real_names)
			_gone_words = DramaUi.lines_for(e, my_role)
			_era_wait = maxf(_era_wait, 0.5)


## 一天过完：撕下来的一页日历。分在外地和河畔里的时候，底下压着 TA 的信（post.ts）
func _show_day(e: Dictionary) -> void:
	var letters := LetterCard.mine(e, my_role)
	var has_goal := not _dict(_dict(e.get("goal")).get(my_role)).is_empty()
	_open_modal(MODAL_WIDE if not letters.is_empty() or has_goal or snaps.score > 0 else MODAL_WIDTH)
	var photo: Texture2D = snaps.photo() if letters.is_empty() else null  # 来信的那天，信就占满了
	var page: Container = modal_body
	var desk: Container = null
	var side: Container = null  ## 右栏：下一道关（没有信的时候）
	var head: Container = modal_body
	if photo != null:  # 左边是今天这张相片和一句话，右边是今天的账
		var cols3: Array = _columns(modal_body, 1.0, 1.06, 64)
		head = cols3[0]
		page = cols3[1]
		head.add_child(DayCard.Print.new(photo))
		snaps.keep(e, guide.chapter_at(int(e.get("age", LifeTime.at(int(e.get("turn", 0))).age))))
	Kit.chip(head, str(e.label), P.role_color(my_role))
	_label(head, str(e.text), P.FS_H, P.INK)
	if photo == null:
		Kit.rule(modal_body, P.HAIR)
	if photo != null:
		pass
	elif not letters.is_empty():
		var cols: Array = _columns(modal_body, 1.0, 1.25, 56)
		page = cols[0]
		desk = cols[1]
	elif has_goal:
		var cols2: Array = _columns(modal_body, 1.15, 1.0, 56)
		page = cols2[0]
		side = cols2[1]
	# 今天的时间花在哪、长了多少、朝下一道关挪了几分、照这样还要几个日子（day_card.gd）
	DayCard.build(page, e, my_role, _other(), names, side, head if photo != null else null)
	day_card = page
	habits.day_block(page)
	# 收工是想明天的时候：往后哪道关认哪样本事，提前说一句（只说一样）
	var soon := info.skills_soon(1)
	if not soon.is_empty():
		_label(side if side != null else page, GoalPanel.soon_line(soon[0]), P.FS_CAPTION, P.INK_MID)
	if desk != null:
		_label(page, "早上，信到了。", 32, P.role_color(_other()))
		for l in letters:
			LetterCard.build(desk, l, real_names)
		if e.get("crossed") is String:
			_label(desk, str(e.crossed), 30, P.INK_SOFT)
	# 有信的那天左栏最长（日结 + 关口 + 「信到了」），按钮跟在左栏底下会落到屏幕外头，
	# 得往下滚才看得见（真客户端试玩二十一岁那天就卡在这儿）。放到信底下；还是出了屏幕就钉在卡片下沿
	var go := _primary(side if side != null else (desk if desk != null else page), "下一个被记住的日子", _close_modal)
	_gap(page, 4)
	_pin(go)
	modal.set_meta("turns", letters.is_empty())  # 照着心思过的时候，看够了自己翻（focus_ui.gd）


## 年代卡：攒着的年代大事，等弹窗（关口揭晓、收工小结、事件）都关了、别的墨卡也揭开了，再一起弹。
## 几条连着来的排在一张卡里（Era.PER_CARD 一张），多了下一张
func _pump_era(delta: float) -> void:
	if _era_queue.is_empty() and not _met and _gone == "":
		return
	if modal.visible or screen.visible or fx.is_busy() or keeps.busy() or knocks.busy() or sealed.mode != "" or aside.showing():
		_era_wait = maxf(_era_wait, 0.35)
		return
	_era_wait -= delta
	if _era_wait > 0.0:
		return
	_flush_era()


## 攒着的年代卡现在就弹（fx 那一层盖在弹窗上面）。关口当天先看年代卡：这一年的大事刚挪了今天这道关的线
func _flush_era() -> void:
	if _era_queue.is_empty() and not _met and _gone == "":
		return
	var pages: Array = [Near.met_card(content, Near.born_in(life), real_names)] if _met else []
	_met = false
	if _gone != "":
		var person := _dict(_dict(life.get("persons")).get(_gone))
		pages.append(AfterMe.page(_gone, my_role, int(person.get("diedAtAge", LifeTime.at(int(life.get("turn", 0))).age)), life, real_names, content, world.stage3d.clothes_season(_gone) if world != null else "", _gone_words))
		_gone = ""
		_gone_words = []
	for pg in Era.pages(_era_queue, my_role, Era.decade(_era_now())):
		pages.append(Era.specs(pg))
	_era_queue.clear()
	if not pages.is_empty():
		fx.era_cards(pages)


## 「本事」那一页（ui/info_cards.gd）上一门课底下那行小字（要用 WorldView.learn_n，ui/ 不引用 world/，所以留在这儿）：「上了 1/3 回」「3 回 · 学费 25 块（钱不够）」「5 回 · 一回 1 块」「3 回 · 不要钱」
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
