extends Control
## 习惯：属性过了一道坎，从三个里挑一个（服务器 WORLD 的 habits，habit.ts；设计说明见 docs/HABIT.md）。
## 过坎的那一刻头上先盖一方印，等飘字落完，挑习惯的卡自己递上来一回；「先不挑」就收成纸带底下一张小签，什么时候点都行。
## 说过先不挑的那一档不再自己弹：换一项、关了游戏再开都一样（记在手机里，OFF）；小签一直亮着。
## 养成了弹一张卡；养满十年、三十年记在收工那一页上；TA 养成了一行字带过。点 HUD 上的三项，看「这个人」一整页。
## 和拉钩（promise_ui.gd）一样自己管自己：main.gd 只在收到 WORLD、长卷的时候叫一声。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Card := preload("res://scripts/ui/habit_card.gd")
const Sheet := preload("res://scripts/ui/habit_sheet.gd")
const TagRow := preload("res://scripts/ui/tag_row.gd")
const LEAD := 3.4      ## 过坎以后等这么久再递卡（飘字、印先落完）
const REST := 6.0      ## 刚关上一张牌：静这么久再递，别关一张又来一张（docs/PACE.md）
const TEXT := "挑个习惯"
const BOX := "HabitOffer"
const DAY_BOX := "HabitDay"
const OFF := "user://habit_off.cfg"  ## 哪条线、第几世、第几档说过「先不挑」
const RESEND := 3.0    ## 点了一张、这么久没养成：那一下没送到，再点算数

var m: Node
var tag: BaseButton
var _view: Dictionary = {}
var _offer: Dictionary = {}
var _key := ""       ## 摆着的是哪一道坎
var _shown := {}     ## 盖过印的坎，不再盖
var _wait := -1.0
var _pulse := 0.0
var _sent := false
var _sent_for := 0.0


func _init(main: Node) -> void:
	m = main
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag = BaseButton.new()
	tag.focus_mode = Control.FOCUS_NONE
	tag.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tag.accessibility_name = TEXT
	tag.visible = false
	tag.pressed.connect(open)
	tag.draw.connect(_draw_tag)
	add_child(tag)


func reset() -> void:
	_view = {}
	_offer = {}
	_key = ""
	_shown = {}
	_wait = -1.0
	_pulse = 0.0
	_sent = false
	tag.visible = false


func _other() -> String:
	return "mei" if str(m.my_role) == "qing" else "qing"


func _their_name() -> String:
	return str(m.names.get(_other(), "TA"))


func _points() -> Dictionary:
	return Card._dict(Card._dict(m.last_world.get("fine")).get(m.my_role))


func _age() -> int:
	return int(m.world.age) if m.world != null else 0


## 服务器发来新的 WORLD
func on_world(data: Dictionary) -> void:
	_view = Card.view_of(data, str(m.my_role))
	_offer = Card.offer_of(_view)
	if m.world != null:
		var a: Variant = m.world.actors.get(m.my_role)
		if a != null:
			a.walk_k = Card.walk_factor(m.content, _view)
	_offered()
	tag.visible = _key != ""
	if tag.visible:
		_place()
		tag.queue_redraw()


## 摆着的坎换了没有：新的一道盖个印，等一会儿自己递一回；说过先不挑的那一档只亮小签
func _offered() -> void:
	var key := "" if _offer.is_empty() else "%s%d" % [_offer.stat, int(_offer.tier)]
	if key != _key:
		_key = key
		_sent = false
		_wait = -1.0
		if key != "" and not _shown.has(key):
			_shown[key] = true
			_pulse = 1.6
			if not off(_line(), int(_offer.tier)):
				_wait = LEAD
				_crossed()


## 这条线、这一世
func _line() -> String:
	return "%s.%d" % [str(m.net.lifeline_id) if m.net != null else "", int(m.life.get("life", 1)) if m.life is Dictionary else 1]


## 这一档说过先不挑没有
static func off(line: String, tier: int) -> bool:
	var f := ConfigFile.new()
	return f.load(OFF) == OK and (f.get_value("off", line, []) as Array).has(tier)


static func set_off(line: String, tier: int, on: bool) -> void:
	var f := ConfigFile.new()
	f.load(OFF)
	var list: Array = (f.get_value("off", line, []) as Array).filter(func(t: Variant) -> bool: return int(t) != tier)
	if on:
		list.append(tier)
	f.set_value("off", line, list if not list.is_empty() else null)
	f.save(OFF)


## 过坎的那一刻：头上盖一方大印「体魄过了 60 · 结实了」
func _crossed() -> void:
	if m.world == null or m.modal.visible:
		return
	var t := Card.tier_of(m.content, str(_offer.stat), int(_offer.tier))
	if not t.is_empty():
		m.juice._pop_circle(str(m.my_role), [["%s过了 %d ·" % [P.STAT_NAME[_offer.stat], int(t.need)], "%s了" % str(t.name).trim_suffix("的"), "tie"]], 1.0)


func _process(delta: float) -> void:
	if _sent:
		_sent_for += delta
		_sent = _sent_for < RESEND
	if not tag.visible:
		return
	_place()
	if _pulse > 0.0:
		_pulse = maxf(0.0, _pulse - delta)
		tag.queue_redraw()
	if _wait < 0.0:
		return
	# 自己递一回：别压在别的卡、过场、正要拿主意的事上
	if m.world == null or m.offline_preview or not m.hud.visible or m.hobby.on():
		return
	if m.focus._covered() or not m._held_event.is_empty() or m.last_world.get("event") is Dictionary:
		_wait = maxf(_wait, REST)
		return
	_wait -= delta
	if _wait < 0.0:
		open()


## 字写全了多宽（怎么排在 ui/tag_row.gd）
func tag_w() -> float:
	return Hud.TAG_H + P.display().get_string_size(TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x + 30.0


func _place() -> void:
	TagRow.lay(m)


func _draw_tag() -> void:
	var hop := -6.0 * absf(sin(_pulse * TAU * 1.5)) if _pulse > 0.0 else 0.0
	tag.draw_set_transform(Vector2(0, hop))
	Kit.draw_sheet(tag, Rect2(Vector2.ZERO, tag.size), Color(0, 0, 0, 0), 4.0, P.LAMP if not tag.is_hovered() else P.LAMP.lightened(0.25), 2.4)
	var h := Hud.TAG_H
	Sheet.draw_seal(tag, Vector2(h / 2.0 + 4.0, h / 2.0 + hop), 16.0, "习", P.role_color(str(m.my_role)))
	tag.draw_set_transform(Vector2(0, hop))
	if not TagRow.tiny(tag):
		Kit.text(tag, Vector2(h + 12.0, 31), TEXT, P.FS_CAPTION, P.INK, false, -1.0, P.display())


## 挑习惯的那张卡
func open() -> void:
	if m.modal.visible or _offer.is_empty() or m.world == null:
		return
	_wait = -1.0
	set_off(_line(), int(_offer.tier), true)  # 摆出来就记下：没挑就算先不挑，挑成了再擦掉（on_entry）
	var t := Card.tier_of(m.content, str(_offer.stat), int(_offer.tier))
	var my_c := P.role_color(str(m.my_role))
	m._open_modal(m.MODAL_WIDE)
	var box := VBoxContainer.new()
	box.name = BOX
	box.add_theme_constant_override("separation", 16)
	m.modal_body.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 22)
	box.add_child(head)
	Kit.title(head, "养成一个习惯", 60, my_c)
	var why := Kit.label(head, "%s过了 %d，人也%s了。挑一个，跟一辈子，养得越久越灵" % [P.STAT_NAME[_offer.stat], int(t.need), str(t.name).trim_suffix("的")], P.FS_LABEL, P.INK_MID, HORIZONTAL_ALIGNMENT_RIGHT)
	why.size_flags_vertical = Control.SIZE_SHRINK_END
	why.size_flags_stretch_ratio = 1.9
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	var theirs := Card._list(Card.view_of(m.last_world, _other()).get("got")).map(func(g): return str(g[0]))
	var i := 0
	for h in Card.choices(m.content, _offer):
		var b := Sheet.Ticket.new(h, my_c, _their_name() if theirs.has(str(h.id)) else "")
		b.pressed.connect(_pick.bind(str(h.id)))
		row.add_child(b)
		# 三张纸一张一张落下来
		b.modulate.a = 0.0
		b.create_tween().tween_property(b, "modulate:a", 1.0, 0.16).set_delay(0.1 + i * 0.09)
		i += 1
	Kit.make_quiet(Kit.button(box, "先不挑，回头点上头那张小签", m._close_modal))
	m._gap(m.modal_body, 2)
	m.juice.cue("pass", -8.0)


func _pick(id: String) -> void:
	if m.net == null or _sent:
		return
	_sent = true  # 连点两下只发一回
	_sent_for = 0.0
	m.net.send_habit(id)


## 长卷来了一条 kind "habit" 的
func on_entry(e: Dictionary) -> void:
	var i := Card.info(e)
	if str(i.get("role", "")) != str(m.my_role):
		if int(i.get("lv", 0)) == 0:
			m._toast("%s养成了一个习惯：%s　%s" % [_their_name(), str(i.get("name", "")), str(i.get("does", ""))])
		return
	if int(i.get("lv", 0)) > 0:
		_deeper(e)
		return
	for h in Card._list(Card._dict(m.content.get("habits")).get("list")):  # 挑成了：这一档里别的坎照旧自己递
		if str(h.id) == str(i.get("id", "")):
			set_off(_line(), int(h.tier), false)
	var picking: bool = m.modal.visible and m.modal_body.get_node_or_null(BOX) != null
	if m.modal.visible and not picking:
		m._held_logs.append(e)
		return
	show_entry(e)


## 养成了：人站在边上高兴一下，一枚大章
func show_entry(e: Dictionary) -> void:
	var i := Card.info(e)
	var h := Card.find(m.content, str(i.get("id", "")))
	var my_c := P.role_color(str(m.my_role))
	m._open_modal(m.cards.REVEAL_W)
	m._stand([[m.my_role, "yes"]])
	m._keep_result(true)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	m.modal_body.add_child(head)
	Kit.chip(head, "养成了", my_c)
	Kit.label(head, str(e.get("label", "")), 30, P.INK_SOFT).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 32)
	m.modal_body.add_child(row)
	var seal := Sheet.Seal.new(h if not h.is_empty() else i, my_c, 78.0)
	row.add_child(seal)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 6)
	row.add_child(words)
	Kit.title(words, str(i.get("name", "")), 72, my_c)
	Kit.label(words, str(i.get("does", "")), P.FS_BODY, P.INK)
	Kit.rule(m.modal_body, Color(P.INK, 0.25))
	Kit.label(m.modal_body, str(e.get("text", "")), P.FS_H, P.INK)
	var does := Card._list(h.get("does"))
	if does.size() == 3:
		Kit.label(m.modal_body, "养满十年到 %s，三十年到 %s。" % [Card.amount(str(does[1])), Card.amount(str(does[2]))], P.FS_LABEL, P.INK_MID)
	m._primary(m.modal_body, "记住了", m._close_modal)
	m.modal.set_meta("turns", true)  # 照着心思过的时候，看够了自己翻（ui/focus_ui.gd）
	m._gap(m.modal_body, 4)
	# 章从大往小砸下来
	seal.scale = Vector2.ONE * 2.2
	seal.modulate.a = 0.0
	seal.pivot_offset = seal.custom_minimum_size / 2.0
	var tw := seal.create_tween()
	tw.tween_interval(0.24)
	tw.tween_property(seal, "modulate:a", 1.0, 0.04)
	tw.parallel().tween_property(seal, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): m.juice.cue("seal", -2.0))


## 养满十年、三十年：收工那一页上添一条（一天可能好几条）；没开着那一页就一行字带过
func _deeper(e: Dictionary) -> void:
	var i := Card.info(e)
	var slot: Node = m.day_card.get_node_or_null(DAY_BOX) if m.day_card != null and m.modal.visible else null
	var years := "十年" if int(i.get("lv", 0)) == 1 else "三十年"
	if slot == null:
		m._toast("「%s」养了%s　%s" % [str(i.get("name", "")), years, str(i.get("does", ""))])
		return
	var my_c := P.role_color(str(m.my_role))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	slot.add_child(row)
	row.add_child(Sheet.Seal.new(Card.find(m.content, str(i.get("id", ""))), my_c, 34.0))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	Kit.label(words, "%s，养了%s。%s" % [str(i.get("name", "")), years, str(i.get("does", ""))], P.FS_LABEL, P.INK)
	Kit.label(words, str(e.get("text", "")), P.FS_CAPTION, P.INK_MID)
	m.juice.cue("seal", -8.0)


## 收工那一页留一块地方：先写离哪道坎最近，后到的「养满十年」也往这儿添
func day_block(page: Container) -> void:
	var box := VBoxContainer.new()
	box.name = DAY_BOX
	box.add_theme_constant_override("separation", 10)
	page.add_child(box)
	var soon := Card.soon_text(m.content, _view, _points(), _age())
	if soon != "":
		Kit.label(box, soon + "。", P.FS_CAPTION, P.INK_MID)


## 「这个人」：三项各长到哪儿、三道坎各养成了什么。点 HUD 上的三项打开
func show_page() -> void:
	if m.modal.visible or m.offline_preview or m.world == null:
		return
	if _view.is_empty():  # 旧服务器没有这一栏：照旧看成长账
		m.info.show_growth()
		return
	var my_c := P.role_color(str(m.my_role))
	var pts := _points()
	var slots := Card.slots(m.content, _view, pts, _age())
	m._open_modal(m.MODAL_WIDE, true)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	m.modal_body.add_child(body)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 22)
	body.add_child(head)
	Kit.title(head, "这个人", 60, my_c)
	var n := Card._list(_view.get("got")).size()
	var theirs := Card._list(Card.view_of(m.last_world, _other()).get("got")).map(func(g): return str(Card.find(m.content, str(g[0])).get("name", "")))
	var line := "养成了 %d 个习惯" % n if n > 0 else "长过一面小旗，就能养成一个习惯"
	if not theirs.is_empty():
		line += "　%s：%s" % [_their_name(), "、".join(theirs.slice(-3)) + (" 等 %d 个" % theirs.size() if theirs.size() > 3 else "")]
	var sub := Kit.label(head, line, P.FS_LABEL, P.INK_MID, HORIZONTAL_ALIGNMENT_RIGHT)
	sub.size_flags_vertical = Control.SIZE_SHRINK_END
	sub.size_flags_stretch_ratio = 2.4
	for k in Card.KEYS:
		var mine := slots.filter(func(s): return str(s.stat) == k)
		body.add_child(Sheet.Rung.new(k, float(pts.get(k, 0)), my_c, mine))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		body.add_child(row)
		for s in mine:
			var three := Card.choices(m.content, {"stat": k, "tier": s.tier}).map(func(h): return str(h.name))
			var c := Sheet.Slot.new(s, three, _age(), my_c)
			c.pressed.connect(func():
				m._close_modal()
				open())
			row.add_child(c)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 20)
	body.add_child(foot)
	m._quiet(foot, "看一路的长势", func():
		m._close_modal()
		m.info.show_growth())
	m._primary(foot, "接着过", m._close_modal)
