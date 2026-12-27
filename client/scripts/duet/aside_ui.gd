extends Control
## 插一手（规则在 server/src/aside.ts，设计见 docs/DUET.md 第八节）。
## TA 一个人碰上事：这边右手边递过来一张小的，什么事、几个选项都看得见。点一项就是指给 TA 看，一个年纪还能抢着替 TA 说一回。
## 我碰上事、TA 在看：我那张大卡上，TA 指哪一项，哪一项边上当场盖上 TA 的印；抢了话的，由着 TA 还是自己选，我说了算。
## 自己管自己：event_cards.gd 只在事情来的时候问一声 offer()，main.gd 在收到 WORLD、日志、ASIDE 的时候叫一声。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const WIDTH := 640.0
const TOP := 284.0             ## 让开右上角 TA 的牌子、相机和菜单
const STAMP := "AsideStamp"
const NOTE := "AsideNote"

var m: Node
var sheet: PanelContainer      ## 递过来的那张小的
var grab_btn: Button
var _data: Dictionary = {}     ## 眼前（或者压着）的是 TA 的哪件事：EVENT 的那一份
var _mine := ""                ## 我指的是哪一项
var _arm := false              ## 按了「抢着说」，下一下点哪项就替 TA 说哪项
var _done := false             ## 话抢出去了
var _in := 0.0


func _init(main: Node) -> void:
	m = main
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func reset() -> void:
	_data = {}
	_drop()


func showing() -> bool:
	return sheet != null


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


func _them() -> String:
	return "mei" if str(m.my_role) == "qing" else "qing"


func _name() -> String:
	return str(m.names.get(_them(), "TA"))


func _event_id() -> String:
	return str(_dict(_data.get("event")).get("eventId", ""))


## 别人的事，念出来「你」得换成名字：头一个写名字，后头写 TA。引号里是别人说的话，照旧
static func retell(text: String, who: String) -> String:
	var out := ""
	var depth := 0
	var told := false
	for i in text.length():
		var ch := text[i]
		if ch == "「":
			depth += 1
		elif ch == "」":
			depth -= 1
		if ch == "你" and depth == 0 and text.substr(i + 1, 1) not in ["们", "俩"]:
			out += "TA" if told else who
			told = true
		else:
			out += ch
	return out


## TA 碰上事了。插得上手就接过来（true），插不上（瞒着的、老服务器）照旧由外面说一句「TA 那边好像遇到了一件事」
func offer(data: Dictionary) -> bool:
	var who := _dict(_dict(data.get("event")).get("aside"))
	if str(who.get("by", "")) != str(m.my_role) or m.offline_preview:
		return false
	_drop()
	_data = data
	_mine = str(who.get("id", ""))
	_done = str(who.get("kind", "")) == "grab"
	return true


func on_world(world: Dictionary) -> void:
	if _data.is_empty() or not world.has("event"):
		return
	if str(_dict(world.get("event")).get("eventId", "")) != _event_id():
		reset()


## 开着别的卡（收工页、上一件事的结果、整屏的年代卡和章首卡、章末挑哪天留着）就等它合上再递
func _process(delta: float) -> void:
	if _data.is_empty():
		return
	if sheet == null:
		if not m.modal.visible and not m.drama.on and not m.fx.is_busy() and not m.keeps.busy():
			_show()
		return
	sheet.visible = not m.modal.visible and not m.keeps.busy()
	_in = minf(_in + delta / 0.34, 1.0)
	var k := 1.0 - pow(1.0 - _in, 3.0)
	var side := Kit.safe_sides(self)
	sheet.size = Vector2(WIDTH, 0.0)
	sheet.position = Vector2(size.x - side.y - (WIDTH + 28.0) * k, clampf((size.y - sheet.size.y) * 0.5 + 60.0, TOP, maxf(TOP, size.y - sheet.size.y - 24.0)))
	sheet.rotation = (1.0 - k) * 0.05


func _show() -> void:
	var pe := _dict(_data.get("event"))
	var ev := _dict(m.events_by_id.get(_event_id()))
	if ev.is_empty():
		_data = {}
		return
	_in = 0.0
	sheet = Kit.card(P.role_color(_them()), 28.0)
	sheet.custom_minimum_size.x = WIDTH
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	sheet.position.x = size.x
	add_child(sheet)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	sheet.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	col.add_child(head)
	Kit.chip(head, "%s碰上事了" % _name(), P.role_color(_them()), P.FS_LABEL)
	var room := Control.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(room)
	var close := Kit.button(head, "收起来", _put_away)
	Kit.make_quiet(close)
	close.autowrap_mode = TextServer.AUTOWRAP_OFF
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	var title := Kit.label(col, str(ev.get("title", "")), P.FS_H)
	title.add_theme_font_override("font", P.serif())
	Kit.label(col, retell(str(ev.get("text", "")), _name()), P.FS_LABEL, P.INK_MID)
	var locks := _dict(_dict(_data.get("locks", pe.get("locks"))).get(_them()))
	var i := 0
	for o in m.cards.story_options(ev, locks):
		var oid := str(o.id)
		var b := Kit.button(col, str(o.text), _tap.bind(oid))
		Kit.make_option(b)
		b.add_theme_font_size_override("font_size", P.FS_LABEL + 2)
		b.custom_minimum_size.y = 76.0
		Kit.option_seal(b, i)
		b.set_meta("oid", oid)
		b.disabled = locks.has(oid)
		i += 1
	grab_btn = Kit.button(col, "", _arm_grab)
	Kit.make_quiet(grab_btn)
	grab_btn.visible = bool(_dict(pe.get("aside")).get("grab", false)) and not _done
	_word()
	_stamp(sheet, _mine, str(m.my_role), _done)
	m.net.aside({"look": true})


func _word() -> void:
	if grab_btn == null:
		return
	grab_btn.text = "点哪一项，就替%s说哪一项" % _name() if _arm else "抢着说（这个年纪就一回）"


func _arm_grab() -> void:
	_arm = not _arm
	_word()


func _tap(oid: String) -> void:
	if _done or m.net == null:
		return
	if oid == _mine and not _arm:
		return
	_mine = oid
	if _arm:
		_done = true
		grab_btn.visible = false
		m.net.aside({"grab": oid})
	else:
		m.net.aside({"say": oid})
	_arm = false
	_word()
	_stamp(sheet, oid, str(m.my_role), _done)


## 收起来：这件事不看了
func _put_away() -> void:
	if m.net != null:
		m.net.aside({"look": false})
	reset()


func _drop() -> void:
	_arm = false
	_done = false
	_mine = ""
	grab_btn = null
	if sheet != null:
		sheet.queue_free()
		sheet = null


# ---------------------------------------------------------------- 我碰上事，TA 在看

## 事情摆到我眼前的时候，TA 已经指过了（断线重连）：补上那枚印
func on_mine(pe: Dictionary) -> void:
	var a := _dict(pe.get("aside"))
	if a.has("id"):
		_heard(str(a.get("kind", "say")), str(a.id))


## 服务器当场转来的一下
func on_beat(data: Dictionary) -> void:
	if str(data.get("by", "")) == str(m.my_role):
		return
	if str(data.get("event", "")) != str(m.modal.get_meta("waiting_event", "")) or not m.modal.visible or m.modal.has_meta("chosen"):
		return
	if str(data.get("kind", "")) == "look":
		if bool(data.get("on", false)):
			_note("%s凑过来看着呢。" % _name())
		elif m.modal_body.find_children(STAMP, "", true, false).is_empty():
			_note("")
		return
	_heard(str(data.kind), str(data.get("id", "")))


func _heard(kind: String, oid: String) -> void:
	var grab := kind == "grab"
	if not _stamp(m.modal_body, oid, _them(), grab):
		return
	if m.tandem != null:
		m.tandem.buzz(60 if grab else 25)
	if grab:
		_note("%s抢着替你说了。由着 TA，还是自己选？" % _name())
	else:
		_note("%s指了一项，听不听由你。" % _name())


## 卡底下那一行。空字就是拿掉
func _note(text: String) -> void:
	var l := m.modal_body.get_node_or_null(NOTE) as Label
	if l == null:
		if text == "":
			return
		l = Kit.label(m.modal_body, text, P.FS_LABEL, P.role_color(_them()))
		l.name = NOTE
	l.text = text


## 哪一项边上盖着谁的印。别的项上的先揭掉。没有这一项返回 false
func _stamp(root: Node, oid: String, who: String, grab: bool) -> bool:
	for old in root.find_children(STAMP, "", true, false):
		old.name = "Peeled"
		old.queue_free()
	if oid == "":
		return false
	for b in root.find_children("*", "Button", true, false):
		if str(b.get_meta("oid", "")) != oid:
			continue
		var by := "我" if who == str(m.my_role) else str(m.names.get(who, "TA"))
		var s := Seal.new("%s%s" % [by, "抢着说" if grab else "指的"], P.role_color(who), grab)
		s.name = STAMP
		b.add_child(s)
		return true
	return false


# ---------------------------------------------------------------- 结了

## 日志来了：听没听，说一声。结果卡上那一句由 after_card.gd 摆；没有结果卡的事，我这边也说一声
func on_entry(e: Dictionary) -> void:
	var a := _dict(e.get("aside"))
	if a.is_empty():
		return
	if str(a.by) != str(m.my_role):
		if str(e.get("text", "")) == "":
			m._toast(str(a.line))
		return
	var picked: String = m.cards.option_text(_dict(e.get("events")).get(_them()), _dict(e.get("choices")).get(_them()))
	if str(a.kind) == "grab":
		m._toast(("%s由着你说了。" if bool(a.heed) else "%s没让你抢，自己选了「{x}」。".replace("{x}", picked)) % _name())
	else:
		m._toast(("%s听了你的。" if bool(a.heed) else "%s没听你的，选了「{x}」。".replace("{x}", picked)) % _name())


## 盖在选项右头的一枚印：歪一点，落下来的时候先大后小
class Seal extends Control:
	var word: String
	var ink: Color
	var big: bool
	var t := 0.0
	var off := 0.0:       ## 同一项上不止一枚（商量着来，duet/talk_ui.gd）：往左让开这么多
		set(v):
			off = v
			queue_redraw()

	func _init(w: String, c: Color, b: bool) -> void:
		word = w
		ink = c
		big = b
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	## 有多宽（票矮的时候字小一号）
	func wide() -> float:
		var fs := (30 if big else 24) if size.y < 90.0 else (34 if big else 28)
		return P.display().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 28.0

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()
		if t > 0.3:
			set_process(false)

	func _draw() -> void:
		var small := size.y < 90.0
		var fs := (30 if big else 24) if small else (34 if big else 28)
		var f := P.display()
		var w := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var k := clampf(t / 0.22, 0.0, 1.0)
		var grow := lerpf(1.9, 1.0, 1.0 - pow(1.0 - k, 3.0))
		var box := Vector2(w + 28.0, fs + 20.0)
		# 盖在右上角，压着边：不挡选项的字
		draw_set_transform(Vector2(size.x - box.x * 0.5 - 10.0 - off, -4.0 if small else 6.0), -0.07, Vector2.ONE * grow)
		var r := Rect2(-box * 0.5, box)
		draw_rect(r, Color(P.PAPER_HI, 0.96 * k))
		draw_rect(r, Color(ink, k), false, 4.0)
		draw_string(f, Vector2(-w * 0.5, (f.get_ascent(fs) - f.get_descent(fs)) * 0.5), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(ink, k))
