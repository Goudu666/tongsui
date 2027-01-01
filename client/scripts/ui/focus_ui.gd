extends Control
## 心思：每过一道关定一回「这几年心思放在哪儿」，定了日子自己往下过（服务器 WORLD 的 focus，focus.ts；设计说明见 docs/FOCUS.md）。
## 该定的时候递一张卡；照着过的时候右下角的大按钮写「我来」，点它、点地面，这一段就归人；要回来的那一段，「就这么过」变成「接着照过」。
## TA 在做别的事，底下问一声「过去吗」。收工页、平常事的结果卡看够了自己翻，碰一下就停住。纸带底下那张小签随时能改。
## 和习惯（habit_ui.gd）一样自己管自己：main.gd 只在收到 WORLD、长卷的时候叫一声。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Card := preload("res://scripts/ui/focus_card.gd")
const Sheet := preload("res://scripts/ui/focus_sheet.gd")
const Skim := preload("res://scripts/ui/skim_ui.gd")
const Unveil := preload("res://scripts/ui/unveil.gd")
const Seals := preload("res://scripts/ui/habit_sheet.gd")
const TagRow := preload("res://scripts/ui/tag_row.gd")
const LEAD := 1.6      ## 一天开头等这么久再递卡（先看清醒在哪儿）
const BOX := "FocusPick"

var m: Node
var tag: BaseButton
var ask_btn: Button   ## 岔口：「TA 在踢球，过去吗」
var skim: Skim         ## 剪接的日子：换场、地点牌、相片摞（铺在 HUD 底下）
var _view: Dictionary = {}
var _wait := -1.0
var _due := false
var _shown_turn := -1  ## 哪一天已经递过一回：合上了就不再自己弹
var _held := false     ## 告诉过服务器「先别走」
var _sent := false
var _mine_until := 0   ## 刚要回来：路上那几份旧 WORLD 还写着「照着过」，不听（毫秒）
var _seek := -1  ## 上回报过的那一次「TA 来叫你」
var _asked := -1
var _turn_card: Object = null  ## 正数着自己翻的那张卡（modal_body 的头一个孩子，换了卡就重数）
var _bar: Control = null
var _turn_left := -1.0
var _turn_all := 1.0


func _init(main: Node) -> void:
	m = main
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	tag = BaseButton.new()
	tag.focus_mode = Control.FOCUS_NONE
	tag.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tag.visible = false
	tag.pressed.connect(open)
	tag.draw.connect(_draw_tag)
	add_child(tag)
	ask_btn = Kit.button(self, "", _go_join)
	Kit.make_primary(ask_btn)
	ask_btn.autowrap_mode = TextServer.AUTOWRAP_OFF  # 一行写完，宽窄跟着字走
	ask_btn.visible = false
	skim = Skim.new(m)


func _ready() -> void:
	m.ui.add_child(skim)
	m.ui.move_child(skim, m.hud.get_index())


func reset() -> void:
	skim.reset()
	_view = {}
	_wait = -1.0
	_due = false
	_shown_turn = -1
	_held = false
	_sent = false
	_mine_until = 0
	_asked = -1
	_seek = -1
	_turn_left = -1.0
	tag.visible = false
	ask_btn.visible = false


func _other() -> String:
	return "mei" if str(m.my_role) == "qing" else "qing"


func _their_name() -> String:
	return str(m.names.get(_other(), "TA"))


func _stage() -> String:
	return Card.stage_at(int(m.world.age) if m.world != null else 0)


func _turn_no() -> int:
	return int(m.life.get("turn", 0)) if m.life is Dictionary else 0


func _color() -> Color:
	return P.role_color(str(m.my_role))


## 日子是不是自己在过
func auto() -> bool:
	return not m.hobby.on() and bool(_view.get("auto", false)) and Time.get_ticks_msec() >= _mine_until


## 正等着定心思
func due() -> bool:
	return _due


## 今天那张卡已经递过、又合上了（先不定）
func asked() -> bool:
	return (_shown_turn == _turn_no() or m.world != null and m.world.get("free_walk") == true) and not m.modal.visible      # 城里不自己递卡，别的牌子照常露面，不然「定个心思」也跟着不见


## 定了心思、开着，可这一段是人自己在过：按钮上写「接着照过」
func lent() -> bool:
	return bool(_view.get("on", false)) and not auto() and not _due and _view.get("id") != null


## 服务器发来新的 WORLD
func on_world(data: Dictionary) -> void:
	skim.on_world(data)
	_view = Card.view_of(data, str(m.my_role))
	var due := bool(_view.get("due", false)) and not Card._list(_view.get("can")).is_empty()
	if due and not _due and not (m.world != null and m.world.get("free_walk") == true):      # 在城里走着玩：不盖住街，上头那颗「定个心思」亮着等人点
		_wait = LEAD
	_due = due
	if m.world != null:
		_lead()
	tag.visible = not _view.is_empty() and (due or _view.get("id") != null) and Unveil.of(m) == Unveil.ALL
	if tag.visible:
		_place()
		tag.queue_redraw()
	_seen_seek(Card._dict(_view.get("seek")))
	var ask := Card._dict(_view.get("ask"))
	if ask.is_empty() or not auto():
		ask_btn.visible = false
	elif int(ask.n) != _asked:
		ask_btn.text = "%s在%s，过去吗" % [_their_name(), str(ask.act)]
		ask_btn.visible = true


## 谁领着这个人走。横版里日子自己过就带着人走；在城里脚还归人，日子在一边过
func _lead() -> void:
	m.world.drift = auto() and m.world.free_walk
	m.world.led = auto() and not m.world.free_walk or m.walk.following() or m.hobby.leads()


## 各忙各的时候，有一个放下手里的去找另一个：说一声，两边都看得见
func _seen_seek(seek: Dictionary) -> void:
	if seek.is_empty() or int(seek.n) == _seek:
		return
	_seek = int(seek.n)
	if str(seek.by) == str(m.my_role):
		if m.world == null or not m.world.free_walk:      # 在城里脚还归我，没真过去叫
			m._toast("去叫%s，一块儿%s" % [_their_name(), str(seek.act)])
	else:
		m._toast("%s来叫你，一块儿%s" % [_their_name(), str(seek.act)])


func _go_join() -> void:
	_asked = int(Card._dict(_view.get("ask")).get("n", -1))
	ask_btn.visible = false
	if m.net != null:
		m.net.send_focus({"join": true})


## 这一段归我
func take() -> void:
	if m.net == null or not auto():
		return
	m.net.send_focus({"mine": true})
	if bool(m.last_world.get("playing", false)):
		m._toast("这一段正过着，下一段你来")
		return
	_mine_until = Time.get_ticks_msec() + 900
	if m.world != null:
		_lead()


func give_back() -> void:
	_mine_until = 0
	if m.net != null:
		m.net.send_focus({"mine": false})


func set_on(on: bool) -> void:
	if m.net != null:
		m.net.send_focus({"on": on})
	m._toast("往后都自己来。想省事了，点上头那张小签" if not on else "日子照着心思往下过，你接着逛" if m.world != null and m.world.free_walk else "日子照着心思往下过。点一下地面，这一段就归你")


## 点地面就是要自己走：先把这一段要回来，人跟着就往那儿去（world_view 接着收到这一下）。在城里本来就能接着逛，不用要回来
func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and auto() and not _covered() and not (m.world != null and m.world.free_walk):
		take()


## 有东西盖着街面：卡、菜单、过场、相机
func _covered() -> bool:
	return m.modal.visible or m.sealed.mode != "" or m.screen.visible or m.sysmenu.is_open() or m.fx.is_busy() or m.knocks.busy() or m.keeps.busy() or m.backs.busy() or (m.world != null and m.world.taking_photo())


func _process(delta: float) -> void:
	if _view.is_empty() or m.world == null or m.offline_preview or m.hobby.on():
		return  # 停下来做爱好的时候（pursuit/free_ui.gd）日子冻着，不催、不翻页
	# 正看着东西：日子先别自己往下走。两边都只告诉一回
	var hold := _covered()
	if hold != _held and m.net != null and _view.get("id") != null:
		_held = hold
		m.net.send_focus({"hold": hold})
	_place()
	if ask_btn.visible:
		ask_btn.reset_size()
		ask_btn.position = Vector2((size.x - ask_btn.size.x) / 2.0, size.y - ask_btn.size.y - 30.0)
	_turn_page(delta)
	if _wait >= 0.0 and _due and _shown_turn != _turn_no():
		if hold or not m.hud.visible or not m._held_event.is_empty() or m.last_world.get("event") is Dictionary:
			_wait = maxf(_wait, 0.6)
			return
		_wait -= delta
		if _wait < 0.0:
			open()


# ---------- 自己翻页 ----------

## 正开着的这张卡能不能自己翻：收工页（来信的那天不翻，信要慢慢看）、平常事和两个人那些事的结果。关口揭晓、心愿、拉钩不翻
func _turns() -> bool:
	return bool(_view.get("on", false)) and m.modal.visible and bool(m.modal.get_meta("turns", false)) and not after_on() and not m.drama.on


func after_on() -> bool:
	return m.after != null and m.after.on


func _turn_page(delta: float) -> void:
	if not _turns():
		_turn_left = -1.0
		_turn_card = null
		return
	var first: Object = m.modal_body.get_child(0) if m.modal_body.get_child_count() > 0 else null
	if first != _turn_card:
		_turn_card = first
		_turn_all = Card.turn_secs(m.day_card != null, _chars(m.modal_body))
		_turn_left = _turn_all
		_bar = Sheet.Bar.new(_color())
		m.modal_body.add_child(_bar)
	if _turn_left < 0.0:
		return  # 碰过一下，停住了
	_turn_left -= delta
	if is_instance_valid(_bar):
		# 卡比一屏长，按钮钉在底下（main._pin_down）：线跟着按钮走，不留在滚动区最底下看不见
		if m.modal_foot.visible and _bar.get_parent() != m.modal_foot:
			_bar.reparent(m.modal_foot, false)
			_bar.lift = 16.0
			_bar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_bar.k = 1.0 - _turn_left / _turn_all
		_bar.queue_redraw()
	if _turn_left < 0.0:
		m._close_modal()


## 卡开着时碰了屏幕（没点中按钮也算）：不翻了，慢慢看
func _input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and _turn_left >= 0.0 and _turns():
		_turn_left = -1.0
		if is_instance_valid(_bar):
			_bar.modulate.a = 0.0


static func _chars(n: Node) -> int:
	var c := (n as Label).text.length() if n is Label else 0
	for ch in n.get_children():
		c += _chars(ch)
	return c


# ---------- 小签 ----------

func _tag_text() -> String:
	return "定个心思" if _due else Card.name_of(Card.find(m.content, str(_view.get("id", ""))), _stage())


## 字写全了多宽（怎么排在 ui/tag_row.gd）
func tag_w() -> float:
	return Hud.TAG_H + P.display().get_string_size(_tag_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x + 30.0


func _place() -> void:
	tag.accessibility_name = "心思：" + _tag_text()
	TagRow.lay(m)


func _draw_tag() -> void:
	var face := P.LAMP if _due else P.PAPER_HI
	Kit.draw_sheet(tag, Rect2(Vector2.ZERO, tag.size), Color(0, 0, 0, 0), 4.0, face.lightened(0.25) if tag.is_hovered() else face, 2.4)
	var h := Hud.TAG_H
	Seals.draw_seal(tag, Vector2(h / 2.0 + 4.0, h / 2.0), 16.0, "定" if _due else Card.mark(Card.find(m.content, str(_view.get("id", "")))), _color())
	tag.draw_set_transform(Vector2.ZERO)
	if not TagRow.tiny(tag):
		Kit.text(tag, Vector2(h + 12.0, 31), _tag_text(), P.FS_CAPTION, P.INK, false, -1.0, P.display())


# ---------- 定心思的那张卡 ----------

func open() -> void:
	if m.modal.visible or m.world == null or m.offline_preview:
		return
	var list := Card.choices(m.content, _view)
	if list.is_empty():
		return
	_wait = -1.0
	_sent = false
	_shown_turn = _turn_no()
	m._open_modal(m.MODAL_WIDE, not _due)
	var box := VBoxContainer.new()
	box.name = BOX
	box.add_theme_constant_override("separation", 10)
	m.modal_body.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 22)
	box.add_child(head)
	Kit.title(head, "这几年，心思放在哪儿", 54, _color())
	var why := Kit.label(head, "定了，日子就照着它自己过。碰上事才停下来问你", P.FS_LABEL, P.INK_MID, HORIZONTAL_ALIGNMENT_RIGHT)
	why.size_flags_vertical = Control.SIZE_SHRINK_END
	why.size_flags_stretch_ratio = 1.3
	var past := Card.recap(m.content, Card._dict(_view.get("last")), _their_name())
	if not past.is_empty():
		var told := VBoxContainer.new()
		told.add_theme_constant_override("separation", 0)
		box.add_child(told)
		Kit.label(told, str(past[0]), P.FS_CAPTION, P.INK_MID)
		Kit.label(told, str(past[1]), P.FS_CAPTION, P.INK)
	var grid := GridContainer.new()
	grid.columns = 4 if list.size() > 6 or list.size() == 4 else 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 4)
	box.add_child(grid)
	var theirs := str(Card.view_of(m.last_world, _other()).get("id", ""))
	var i := 0
	for f in list:
		var id := str(f.id)
		var t := Sheet.Ticket.new(f, _stage(), _color(), Card.aim_of(_view, id), id == str(_view.get("id", "")), _their_name() if id == theirs else "", P.role_color(_other()))
		t.pressed.connect(_pick.bind(id))
		grid.add_child(t)
		t.modulate.a = 0.0
		t.create_tween().tween_property(t, "modulate:a", 1.0, 0.14).set_delay(0.06 + i * 0.05)
		i += 1
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 20)
	box.add_child(foot)
	if _due or _view.get("id") == null:
		m._quiet(foot, "先不定，我自己来", m._close_modal)
	else:
		var on := bool(_view.get("on", false))
		m._quiet(foot, "往后都自己来" if on else "日子照着它过", func():
			set_on(not on)
			m._close_modal())
		m._primary(foot, "就这样，接着过", m._close_modal)
	m.juice.cue("pass", -8.0)


func _pick(id: String) -> void:
	if m.net == null or _sent:
		return
	_sent = true  # 连点两下只发一回
	_due = false
	m.net.send_focus({"id": id})
	m._close_modal()
	m.juice.cue("seal", -4.0)


## 长卷来了一条 kind "focus" 的：我的，一句话落下来；TA 的，一行字带过
func on_entry(e: Dictionary) -> void:
	var f := Card._dict(e.get("focus"))
	if str(f.get("role", "")) == str(m.my_role):
		m._toast(str(e.get("text", "")))
	elif str(f.get("id", "")) == str(_view.get("id", "-")):
		m._toast("%s也定了「%s」。两个人一个心思，劲头快一倍" % [_their_name(), str(f.get("name", ""))])
	else:
		m._toast("%s这几年的心思：%s" % [_their_name(), str(f.get("name", ""))])


## 大按钮「我来」底下那行
func sub_text() -> String:
	return Card.auto_sub(m.content, _view, _stage())
