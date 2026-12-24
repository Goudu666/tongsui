extends RefCounted
## 「商量着来」的界面（规则在 server/src/talk.ts，设计见 docs/DUET.md 第十节）。三种牌子一张卡：
##   商量着来（agree） 两个人的印当场盖在选项上。指到一块儿才算；说不拢，听 TA 的，要么猜拳
##   一人半句（half）  我这儿只有前半句，TA 那儿是后半句：得念给对方听，才知道点哪一项
##   猜拳定（fist）    没有选项，一把定。看见 TA 慢了半拍，喊一声「赖皮」
## 这里只画和收手指头；算不算数、谁赢，都等服务器说（每回变了发来自己看得见的那一份，OP.TALK）。
##
## main.gd 在这几处调进来：net.talk_state → on_talk，_on_world_state → on_world，_on_snapshot → again，_resume_event → resume
## event_cards.gd：on_event_started → show，show_mirror_result → show_result

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Fist := preload("res://scripts/duet/fist_stage.gd")
const Aside := preload("res://scripts/duet/aside_ui.gd")
const Tone := preload("res://scripts/ui/tone.gd")

const PLATE := {"agree": "商量着来", "half": "一人半句", "fist": "猜拳定"}
const HEADLINE := {"agree": "商量好了", "yield": "听{a}的", "fist": "{a}赢了", "tie": "三把都一样", "alone": "定了", "found": "对上了", "wrong": "都猜错了", "apart": "没对上"}
const READ_OUT := 10.0         ## 半句话摆出来多久，才给「念给 TA」那个按钮：先让两个人自己开口
const STAMP := "TalkStamp"

var m: Node
var state: Dictionary = {}     ## 服务器给我的那一份
var event_id := ""
var stage: Fist = null
var status: Label = null
var _told := false             ## 这一回连上以后，说过「我认得」了没有
var _row: HBoxContainer = null
var _built := ""               ## 眼前这张卡摆的是哪一样：agree / half / fist
var _sly := false              ## 这把慢半拍
var _heard := ""               ## 上回响过的那一步，别响两遍
var _ta_half: Label = null
var _hands: Array = []         ## 三个出手的按钮


func _init(main: Node) -> void:
	m = main


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


static func _s(v: Variant) -> String:
	return str(v) if v is String else ""


func _ta() -> String:
	return str(m.names.get(m._other(), "TA"))


func _cue(cue_name: String, db := 0.0, pitch := 1.0) -> void:
	var audio: Node = m.get_node_or_null("Audio")
	if audio != null and audio.has_method("cue"):
		audio.cue(cue_name, db, pitch)


func _send(body: Dictionary) -> void:
	if m.net != null:
		m.net.talk(body)


## 服务器认得、这件事也开了商量（旧服务器、对门的安装包旧，都没有 talk：照旧各选各的）
static func handles(pe: Dictionary) -> bool:
	return pe.get("talk") is Dictionary


func is_open() -> bool:
	return event_id != "" and m.modal.visible and not m.modal.has_meta("result") and str(m.modal.get_meta("waiting_event", "")) == event_id


## 重新连上了：再说一遍认得，服务器把整份再给一回
func again() -> void:
	_told = false


func on_world(data: Dictionary) -> void:
	if not _told and data.has("talk"):
		_told = true
		_send({"ready": true})


# ---------------------------------------------------------------- 摆卡

func show(pe: Dictionary, ev: Dictionary) -> void:
	event_id = str(pe.eventId)
	_sly = false
	_heard = ""
	if str(state.get("event", "")) != event_id:
		state = {}
	var given := _dict(pe.talk)
	if given.has("event"):
		state = given
	elif state.is_empty():
		state = {"event": event_id, "kind": str(given.get("kind", "agree")), "no": given.get("no", [])}
	_build(ev)


func resume(pe: Dictionary) -> void:
	if is_open() and handles(pe):
		on_talk(pe.talk)


func on_talk(view: Dictionary) -> void:
	state = view
	if not is_open() or str(view.get("event", "")) != event_id:
		return
	var want := "fist" if view.get("fist") is Dictionary else str(view.get("kind", "agree"))
	if want != _built:
		_build(m.events_by_id.get(event_id, {}))
	else:
		_apply()


func _build(ev: Dictionary) -> void:
	var kind := str(state.get("kind", "agree"))
	_built = "fist" if state.get("fist") is Dictionary or kind == "fist" else kind
	stage = null
	_row = null
	_ta_half = null
	_hands = []
	m._open_modal(1120.0)
	m.modal.set_meta("waiting_event", event_id)
	m._stand([[m.my_role, Tone.arrive(ev)], [m._other(), "hear"]])
	var box: VBoxContainer = m.modal_body
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	box.add_child(head)
	Kit.chip(head, PLATE.fist if _built == "fist" else PLATE[kind], P.OVERLAP)
	m.cards.head_when(head)
	Kit.title(box, str(ev.get("title", "")), P.FS_TITLE + 4 if _built == "fist" else P.FS_HERO + 12)
	match _built:
		"fist":
			_build_fist(box, ev, kind)
		"half":
			_build_half(box, ev)
		_:
			_build_agree(box, ev)
	_apply()


func _text(box: Container, ev: Dictionary) -> void:
	m._label(box, m.cards.body_text(ev, _dict(_dict(m.life.get("persons")).get(m.my_role)).get("flags")), P.FS_BODY, P.INK)


func _status(box: Container) -> void:
	status = m._label(box, "", P.FS_LABEL, P.INK_MID, HORIZONTAL_ALIGNMENT_CENTER)
	status.name = "TalkStatus"


func _options(box: Container, ev: Dictionary) -> void:
	if _built == "half":   # 上头还有两张纸条，四项摆成两排才放得下
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 20)
		grid.add_theme_constant_override("v_separation", 14)
		box.add_child(grid)
		for o in ev.get("options", []):
			var g: Button = m._option(grid, str(o.text), _point.bind(str(o.id)))
			g.set_meta("oid", str(o.id))
			g.custom_minimum_size.y = 88
			g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return
	var col: VBoxContainer = m._option_stairs(box)
	var tight: bool = (ev.get("options", []) as Array).size() > 3
	col.add_theme_constant_override("separation", 14 if tight else 20)
	for o in ev.get("options", []):
		var b: Button = m._stair(col, str(o.text), _point.bind(str(o.id)))
		b.set_meta("oid", str(o.id))
		if tight:
			b.custom_minimum_size.y = 80
			b.add_theme_font_size_override("font_size", P.FS_BODY)


func _build_agree(box: VBoxContainer, ev: Dictionary) -> void:
	_text(box, ev)
	_options(box, ev)
	_status(box)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 20)
	box.add_child(_row)
	Kit.make_quiet(Kit.button(_row, "行，听%s的" % _ta(), func(): _send({"give": true})))
	Kit.button(_row, "不服，猜拳", func(): _send({"fist": true}))


func _build_half(box: VBoxContainer, ev: Dictionary) -> void:
	_text(box, ev)
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 20)
	box.add_child(pair)
	_scrap(pair, "你这半句", str(state.get("mine", "")), str(m.my_role))
	_ta_half = _scrap(pair, "%s那半句" % _ta(), "", m._other())
	_options(box, ev)
	_status(box)
	_row = HBoxContainer.new()
	box.add_child(_row)
	var b := Kit.button(_row, "不在一块儿？把你这半句递给%s" % _ta(), func(): _send({"say": true}))
	Kit.make_quiet(b)
	_row.modulate.a = 0.0
	b.disabled = true
	var tw := b.create_tween()
	tw.tween_interval(READ_OUT)
	tw.tween_callback(func():
		if state.get("said") != true:
			_show_row(true))


## 撕成两半的那张纸条，一人一半
func _scrap(row: Container, who: String, text: String, role: String) -> Label:
	var card := Kit.card(P.role_color(role), 20.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 136.0
	row.add_child(card)
	var col := VBoxContainer.new()
	card.add_child(col)
	Kit.label(col, who, P.FS_CAPTION, P.role_color(role))
	var l := Kit.label(col, text, P.FS_H - 2, P.INK)
	l.add_theme_font_override("font", P.serif())
	return l


func _build_fist(box: VBoxContainer, ev: Dictionary, kind: String) -> void:
	if kind == "agree":   # 从商量那儿过来的：一人要一样，谁赢听谁的
		var pt := _dict(state.get("point"))
		for r in [m.my_role, m._other()]:
			m.duet._pick_row(box, r, m.cards.option_text(event_id, pt.get(r)))
	else:
		_text(box, ev)
		var go: Array = (ev.get("options", []) as Array).filter(func(o): return str(o.id) == "go")
		if not go.is_empty():
			m._label(box, "输了的：%s" % str(go[0].text), P.FS_BODY, P.OVERLAP)
	stage = Fist.new(m.my_role, m.names, 236.0)
	box.add_child(stage)
	_status(box)
	status.custom_minimum_size.y = 60.0
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 18)
	_row.custom_minimum_size.y = 116.0   # 喊的时候这一排是空的，地方照样占着
	box.add_child(_row)
	_buttons()


func _buttons() -> void:
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	_hands = []
	var f := _dict(state.get("fist"))
	var phase := str(f.get("phase", "hold"))
	if phase == "show" or (phase == "sly" and str(f.get("late", "")) == "ta"):
		# 自己耍的赖、自己赢了的、有人喊过了，都没得喊
		if f.get("armed") != true and not f.get("cry") is Dictionary and _s(f.get("win")) != str(m.my_role):
			var cry := Kit.button(_row, "赖皮！", _cry)
			Kit.make_primary(cry)
			cry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cry.custom_minimum_size.y = 100.0
		return
	if phase == "beat":
		return
	for h in Fist.HANDS:
		var b := Kit.button(_row, "", _hold.bind(h))
		Kit.make_option(b)
		b.custom_minimum_size = Vector2(150, 116)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.set_meta("hand", h)
		b.add_child(HandMark.new(h, P.role_color(m.my_role)))
		_hands.append(b)
	if phase == "hold" and f.get("sly") == true:
		var s := Kit.button(_row, "", _toggle_sly)
		Kit.make_quiet(s)
		s.name = "Sly"
		s.size_flags_horizontal = Control.SIZE_SHRINK_END
		s.autowrap_mode = TextServer.AUTOWRAP_OFF


# ---------------------------------------------------------------- 照服务器说的改

func _apply() -> void:
	if status == null or not is_instance_valid(status):
		return
	match _built:
		"fist":
			_apply_fist(_dict(state.get("fist")))
		"half":
			_apply_half()
		_:
			_apply_agree()


func _apply_agree() -> void:
	var pt := _dict(state.get("point"))
	var mine := _s(pt.get(m.my_role))
	var theirs := _s(pt.get(m._other()))
	_stamps({m.my_role: mine, m._other(): theirs})
	_shut()
	var split := mine != "" and theirs != "" and mine != theirs
	_show_row(split)
	if mine == "" and theirs == "":
		status.text = "两个人说好了，点同一项。%s指哪项，这儿看得见。" % _ta()
	elif mine == "":
		status.text = "%s指了一项。你说呢？" % _ta()
	elif theirs == "":
		status.text = "你指了，%s还在想。劝劝 TA？" % _ta()
	elif split:
		status.text = "说不到一块儿。接着劝，要么："
	else:
		status.text = "就这么定了。"
	_step("agree:%s:%s" % [mine, theirs], "stamp" if mine != "" and mine == theirs else "tap")


## 走不了的那几项，和别的卡一个规矩：不是给这户人家留的不摆，钱不够的灰着。
## 早先的服务器是卡摆好以后才说的，所以每回都照着手里最新的那份重来：原来只在摆卡时看一眼，
## 点了才说走不了，自己这边的印却盖上了；两个人都点了它，就都以为在等对方，谁也不动
func _shut() -> void:
	var no := {}
	for id in (state.get("no", []) if state.get("no") is Array else []):
		no[str(id)] = ""
	var shown: Array = m.cards.story_options(m.events_by_id.get(event_id, {}), no).map(func(o): return str(o.id))
	for b: Button in m.modal_body.find_children("*", "Button", true, false):
		if b.has_meta("oid"):
			b.disabled = no.has(str(b.get_meta("oid")))
			b.visible = shown.has(str(b.get_meta("oid")))


## 底下那一排给不给按。地方一直占着：忽然冒出来，上头的选项就在手指头底下挪了位
func _show_row(on: bool) -> void:
	_row.modulate.a = 1.0 if on else 0.0
	for b: Button in _row.get_children():
		b.disabled = not on


func _apply_half() -> void:
	var pick := _s(state.get("pick"))
	_stamps({m.my_role: pick})
	var got := _s(state.get("ta"))
	if _ta_half != null:
		_ta_half.text = got if got != "" else "问问 TA。"
		_ta_half.add_theme_color_override("font_color", P.INK if got != "" else P.INK_SOFT)
	if state.get("said") == true:
		_show_row(false)
	if pick != "":
		status.text = "你点好了。等%s也点一个……" % _ta()
	elif state.get("chosen") == true:
		status.text = "%s点好了，就等你。" % _ta()
	elif state.get("said") == true:
		status.text = "你那半句递过去了。"
	else:
		status.text = "念给%s听。两个半句凑上，只有一项对得上。" % _ta()
	_step("half:%s:%s:%s" % [pick, state.get("chosen"), got], "tap")


func _apply_fist(f: Dictionary) -> void:
	if f.is_empty():
		status.text = ""
		return
	var phase := str(f.get("phase", "hold"))
	var step := "%s:%s:%s" % [phase, f.get("round"), f.get("late")]
	if str(stage.get_meta("step", "")) != step:
		if int(f.get("round", 1)) > 1 and phase == "hold":
			_sly = f.get("armed") == true
		_buttons()
	stage.set_meta("step", step)
	stage.set_state(f)
	for b: Button in _hands:
		var on: bool = str(b.get_meta("hand")) == _s(f.get("mine")) and phase == "hold"
		b.modulate.a = 1.0 if on or _s(f.get("mine")) == "" or phase != "hold" else 0.45
	var sly := _row.get_node_or_null("Sly") as Button
	if sly != null:
		sly.text = "慢半拍：开" if _sly else "慢半拍…"
	# 输赢说得大声点，别的都是小字
	var loud := phase in ["show", "sly"]
	status.add_theme_font_size_override("font_size", P.FS_H if loud else P.FS_LABEL)
	status.add_theme_color_override("font_color", (P.role_color(_s(f.win)) if _s(f.get("win")) != "" else P.INK) if loud else P.INK_MID)
	match phase:
		"hold":
			if _sly:
				status.text = "这把你慢半拍出，先看看%s的。一个年纪就这一回，别叫 TA 逮住。" % _ta()
			elif _s(f.get("mine")) != "" and f.get("held") != true:
				status.text = "攥好了。等%s……" % _ta()
			elif _book(f) != "":
				status.text = _book(f)
			else:
				status.text = "出哪个？亮之前，%s看不见。" % _ta()
		"beat":
			status.text = "剪子、包袱、锤！"
		"sly":
			status.text = "%s出了%s！快换。" % [_ta(), Fist.HAND_NAME.get(_s(f.get("ta")), "")] if str(f.get("late")) == "me" else "%s怎么慢了半拍？" % _ta()
		"show":
			status.text = _verdict(f)
	var cue := {"beat": "bead", "sly": "shake", "show": "stamp"}
	_step("fist:%s:%s:%s" % [phase, f.get("round"), f.get("held")], str(cue.get(phase, "tap")))
	if phase == "show" and _s(f.get("win")) != "":
		m.modal_who.react(_s(f.win), "yes")
		m.modal_who.react("mei" if _s(f.win) == "qing" else "qing", "bad")


## TA 平常爱出什么：出过几把以后翻得出来
func _book(f: Dictionary) -> String:
	var bk := _dict(f.get("book"))
	var fav := _dict(bk.get("fav"))
	if fav.is_empty():
		return ""
	return "%s出过 %d 把，%d 把是%s。" % [_ta(), int(bk.get("n", 0)), int(fav.get("n", 0)), Fist.HAND_NAME.get(_s(fav.get("hand")), "")]


func _verdict(f: Dictionary) -> String:
	var who := func(r: String) -> String: return "你" if r == str(m.my_role) else _ta()
	var cry := _dict(f.get("cry"))
	if not cry.is_empty():
		return "%s喊了一声「赖皮」，%s。" % [who.call(str(cry.by)), "逮个正着" if cry.get("right") == true else "喊冤了"]
	if f.get("tie") == true:
		return "一样。再来！" if int(f.get("round", 1)) < 3 else "三把都一样，不争了。"
	return "你赢了！" if _s(f.get("win")) == str(m.my_role) else "%s赢了。" % _ta()


## 这一步头一回看见：响一声，手机震一下
func _step(key: String, cue_name: String) -> void:
	if key == _heard:
		return
	var first := _heard == ""
	_heard = key
	if first:
		return
	_cue(cue_name, -3.0)
	m.tandem.buzz(45 if cue_name == "stamp" else 20)


## 谁指了哪项，哪项边上就是谁的印
func _stamps(on: Dictionary) -> void:
	for b in m.modal_body.find_children("*", "Button", true, false):
		if not b.has_meta("oid"):
			continue
		var off := 0.0
		for r: String in on:
			var id := STAMP + r
			var old: Node = b.get_node_or_null(id)
			if str(on[r]) != str(b.get_meta("oid")):
				if old != null:
					old.name = "Peeled"
					old.queue_free()
				continue
			if old == null:
				old = Aside.Seal.new("我" if r == str(m.my_role) else _ta(), P.role_color(r), false)
				old.name = id
				b.add_child(old)
			old.off = off
			off += old.wide() + 8.0


# ---------------------------------------------------------------- 手指头

func _point(oid: String) -> void:
	if not is_open():
		return
	if _built == "half" and _s(state.get("pick")) != "":
		return
	_send({"point": oid})
	if _built == "half":
		state.pick = oid
	else:
		var pt := _dict(state.get("point")).duplicate()
		pt[m.my_role] = oid
		state.point = pt
	_apply()


func _hold(h: String) -> void:
	_send({"hold": h, "sly": _sly})
	var f := _dict(state.get("fist"))
	if str(f.get("phase", "")) == "hold":
		f.mine = h
		_apply()


func _toggle_sly() -> void:
	_sly = not _sly
	var h := _s(_dict(state.get("fist")).get("mine"))
	if h != "":
		_send({"hold": h, "sly": _sly})
	_apply()


func _cry() -> void:
	_send({"cry": true})
	for c in _row.get_children():
		c.queue_free()


# ---------------------------------------------------------------- 结果卡

func headline(t: Dictionary) -> String:
	var by := _s(t.get("by"))
	return str(HEADLINE.get(str(t.get("how", "")), "定了")).replace("{a}", str(m.names.get(by, "TA")))


func show_result(e: Dictionary) -> void:
	var t := _dict(e.get("talk"))
	var how := str(t.get("how", ""))
	var ev: Dictionary = m.events_by_id.get(e.events.qing, {})
	var ok: bool = e.get("resonance") == true
	var by := _s(t.get("by"))
	event_id = ""
	state = {}
	var box: VBoxContainer = m.cards.open_pair("res" if ok else "miss", null, Tone.pair("res" if ok else "miss"), 0.0)
	if by != "" and by in ["qing", "mei"]:
		m.modal_who.react(by, "yes")
	m._keep_result()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	box.add_child(head)
	Kit.chip(head, headline(t), P.role_color(by) if by != "" else (P.OVERLAP if ok else P.INK_SOFT))
	var when: Label = m._label(head, "%s · %s" % [str(e.label), str(ev.get("title", ""))], 30, P.INK_SOFT)
	when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if t.get("hands") is Dictionary:
		var hands := Fist.new(m.my_role, m.names, 230.0)
		box.add_child(hands)
		hands.set_done(t.hands, "" if how == "tie" else by)
	if str(t.get("kind", "")) != "fist":
		if e.choices.qing == e.choices.mei:
			m.duet._pick_row(box, "qing", m.cards.option_text(e.events.qing, e.choices.qing), "mei")
		else:
			for r in ["qing", "mei"]:
				m.duet._pick_row(box, r, m.cards.option_text(e.events[r], e.choices[r]))
	Kit.rule(box, Color(P.INK, 0.25))
	m._label(box, str(e.text), 42, P.OVERLAP if ok else P.INK)
	if _s(t.get("line")) != "":
		m._label(box, str(t.line), 32, P.INK_SOFT)
	m._gap(box, 4)
	m._primary(box, "嗯", m._close_modal)
	m.modal.set_meta("turns", true)  # 照着心思过的时候，看够了自己翻（ui/focus_ui.gd）


## 按钮上那只小手，底下写着叫什么
class HandMark extends Control:
	var hand: String
	var ink: Color

	func _init(h: String, c: Color) -> void:
		hand = h
		ink = c
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var k := size.y / 400.0
		draw_set_transform(Vector2(size.x * 0.5 + 12.0, size.y * 0.4), 0.0, Vector2.ONE * k)
		Fist.hand_draw(self, hand, ink)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var f := P.display()
		var s: String = Fist.HAND_NAME[hand]
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL).x
		draw_string(f, Vector2((size.x - w) * 0.5, size.y - 12.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, P.INK)
