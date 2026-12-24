extends RefCounted
## 「一二三」的界面：要两个人同时动手的默契事（一人一头 → 自己数一二三 → 第三下落在一起），和「等」的那张小签。
## 规则都在服务端（server/src/tandem.ts），文案在 content/duet.yaml 和 content/events/tandem.yaml，这里只管画、收手指头、让手机震。
## 设计见 docs/DUET.md 第六节。台子是 duet/tandem_stage.gd。
##
## main.gd 在这几处调进来：
##   _on_event_started     事件带 tandem → show（不摆选项，摆台子）
##   _on_world_state       → on_world（攥到哪一步、谁数了几下；谁在等谁）
##   net.tandem_beat       → on_beat（对门的每一下马上到：闪一下、震一下）
##   _show_mirror_result   结算 → finish（东西起来 / 歪在那儿）再 show_result
##   duet_ui.show_result   普通默契事的结算卡上也写「谁先到的」→ waited_line

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Stage := preload("res://scripts/duet/tandem_stage.gd")
const Near := preload("res://scripts/ui/near.gd")

const HEADLINE := {"tight": "分毫不差", "together": "齐了", "again": "齐了", "apart": "没齐"}
## 自己两下之间最少隔这么久（和服务器的 TANDEM_MIN_GAP 一个数：连点、手抖的那一下不发）
const MIN_GAP := 0.25
## 结了以后台子上演多久再翻结算卡
const FINISH_HOLD := 1.25

var m: Node  ## main.gd
var stage: Stage = null
var hint: Label = null
var event_id := ""
## 截图和测试用：不等台子上那一下演完，直接翻卡
var instant := false
## 震不震（菜单里没有开关，留给测试关掉）
var haptics := true

var _last_tap := -9.0
var _chip: Label = null       ## 「TA 在海河边等你」那张小签
var _early_said := ""         ## 这一回等已经提过一句了


func _init(main: Node) -> void:
	m = main


func _name(role: String) -> String:
	return str(m.names.get(role, P.ROLE_NAME.get(role, "TA")))


func _other() -> String:
	return m._other()


func _cue(cue_name: String, db := 0.0, pitch := 1.0) -> void:
	var audio: Node = m.get_node_or_null("Audio")
	if audio != null and audio.has_method("cue"):
		audio.cue(cue_name, db, pitch)


## 手机震一下（毫秒）。电脑上没有马达，什么也不发生
func buzz(ms: int) -> void:
	if haptics and ms > 0 and DisplayServer.get_name() != "headless":
		Input.vibrate_handheld(ms)


func _rules() -> Dictionary:
	var d: Variant = m.content.get("duet")
	if d is Dictionary and d.get("tandem") is Dictionary:
		return d.tandem
	return {}


# ----------------------------------------------------------------------
# 那张卡：正文底下一个台子
# ----------------------------------------------------------------------

## 这件事是不是要动手的：内容里带 tandem，服务器也认（事件里带着攥到哪一步）
static func handles(pe: Dictionary, ev: Dictionary) -> bool:
	return ev.get("tandem") is Dictionary and pe.get("tandem") is Dictionary


func is_open() -> bool:
	return stage != null and is_instance_valid(stage) and stage.is_inside_tree() and m.modal.visible


func show(pe: Dictionary, ev: Dictionary) -> void:
	event_id = str(pe.eventId)
	_last_tap = -9.0
	m._open_modal(m.MODAL_WIDE)
	m.modal.set_meta("waiting_event", pe.eventId)
	var box: VBoxContainer = m.modal_body
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	box.add_child(head)
	Kit.chip(head, "一人一头 · 数到三", P.role_color(m.my_role))
	m.cards.head_when(head)
	m._label(box, str(ev.get("title", "")), P.FS_TITLE + 4)
	Kit.rule(box)
	m._label(box, str(ev.get("text", "")), P.FS_BODY + 2, P.INK)
	stage = Stage.new(ev.tandem, m.my_role, m.names)
	stage.grip_pressed.connect(_on_grip)
	stage.tapped.connect(_on_tap)
	box.add_child(stage)
	hint = m._label(box, "", P.FS_LABEL, P.INK_MID, HORIZONTAL_ALIGNMENT_CENTER)
	hint.custom_minimum_size.y = 84.0
	_apply(pe.tandem)


func _apply(t: Dictionary) -> void:
	if not is_open():
		return
	stage.set_state(t)
	_say()


## 台子底下那两行：现在该干什么
func _say() -> void:
	if hint == null or not is_instance_valid(hint) or stage == null:
		return
	var other := _name(_other())
	var away: bool = stage.auto[_other()] == true
	var call := str(stage.def.get("call", "起"))
	var lines: Array = []
	if stage.result != "":
		hint.text = ""
		return
	if stage.phase == "grip":
		if stage.my_end() < 0:
			lines.append("点一头，攥住。另一头留给%s。" % other)
		else:
			lines.append("攥住了。等%s攥另一头……" % other)
	elif int(stage.taps[m.my_role]) >= 3:
		lines.append("等%s的第三下……" % other)
	else:
		lines.append("没人替你们喊。自己数：一、二、三，第三下一块儿%s。点哪儿都行。" % call)
		if away and m.solo_line:
			lines.append("%s跟着你的拍子起手。数稳一点，TA 才跟得上。" % other)
		elif away:
			lines.append("%s不在，影子跟着你的拍子。数稳一点，它才跟得上。" % other)
		else:
			lines.append("%s每点一下，你这边震一下。在一块儿就数出声。" % other)
	hint.text = "\n".join(lines)


func on_world(data: Dictionary) -> void:
	_show_early(data.get("early"))
	if not is_open():
		return
	var ev: Variant = data.get("event")
	if ev is Dictionary and str(ev.get("eventId", "")) == event_id and ev.get("tandem") is Dictionary:
		_apply(ev.tandem)


## 服务器马上转过来的一下：谁攥住了哪头 / 谁点了第几下 / 这一回没齐 / 我的手被弹开
func on_beat(d: Dictionary) -> void:
	if not is_open():
		return
	if d.has("bump"):
		if str(d.bump) == m.my_role:
			stage.bump(int(d.get("grip", 0)))
			buzz(60)
			_cue("error", -4.0)
			m._toast("这头%s先攥着了，你攥另一头。" % _name(_other()))
			_say()
		return
	if d.has("miss"):
		stage.miss(int(d.miss), int(d.get("round", stage.round_no + 1)))
		buzz(120)
		_cue("miss", -2.0)
		_say()
		return
	var role := str(d.get("role", ""))
	if role == "":
		if d.has("round"):  # 两头都有人了：开始数
			_cue("seal", -4.0)
			buzz(40)
		return
	if d.has("tap"):
		if role == m.my_role:
			return  # 自己那一下点的时候已经画了
		var n := int(d.tap)
		stage.pulse(role, n)
		buzz(90 if n >= 3 else 45)  # 对门的手劲：第三下重一点
		_cue("bead", -2.0, 1.0 + 0.12 * (n - 1))
		_say()
	elif d.has("grip"):
		var g: Variant = d.grip
		stage.set_grip(role, -1 if g == null else int(g))
		if g != null:
			_cue("tap", -4.0)
			if role != m.my_role:
				buzz(30)
		_say()


func _on_grip(end: int) -> void:
	if not is_open() or stage.phase != "grip":
		return
	if stage.my_end() == end:
		stage.set_grip(m.my_role, -1)  # 再点一下是松手
		m.net.tandem_grip(-1)
	elif stage.end_free(end):
		stage.set_grip(m.my_role, end)  # 先画上，不等回音；对门抢先了服务器会把手弹回来
		m.net.tandem_grip(end)
		buzz(20)
	else:
		stage.bump(end)
		_cue("error", -6.0)
	_say()


func _on_tap() -> void:
	if not is_open() or stage.phase != "count" or stage.result != "":
		return
	var n := int(stage.taps[m.my_role])
	var now := Time.get_ticks_usec() / 1000000.0
	if n >= 3 or now - _last_tap < MIN_GAP:
		return
	_last_tap = now
	m.net.tandem_tap()
	stage.pulse(m.my_role, n + 1)
	buzz(15)
	_cue("tap", 0.0, 1.0 + 0.12 * n)
	_say()


## 结了：台子上先演完（东西起来 / 歪在那儿），再翻结算卡
func finish(e: Dictionary, then: Callable) -> void:
	var mine: bool = is_open() and str(e.events.get(m.my_role, "")) == event_id
	if not mine or instant:
		stage = null
		then.call()
		return
	var ok: bool = e.get("resonance") == true
	stage.finish(ok)
	_say()
	if ok:
		buzz(260)
		_cue("stamp", 0.0)
	else:
		buzz(70)
		_cue("shake", -2.0)
	var held := stage
	m.settled()
	await m.get_tree().create_timer(FINISH_HOLD).timeout
	# 这一秒多里要是别的卡顶上来了（断线重连、日结），就不再翻
	if stage == held and is_open():
		stage = null
		then.call()


# ----------------------------------------------------------------------
# 结算卡
# ----------------------------------------------------------------------

## 「第三下差了 0.07 秒」
static func gap_text(ms: int) -> String:
	return "%.2f 秒" % (ms / 1000.0)


func show_result(e: Dictionary) -> void:
	var t: Dictionary = e.tandem
	var out := str(t.get("out", "apart"))
	var ok: bool = out != "apart"
	var ev: Dictionary = m.events_by_id.get(e.events.qing, {})
	var def: Dictionary = ev.get("tandem", {}) if ev.get("tandem") is Dictionary else {}
	var end_names: Array = def.get("ends", ["这头", "那头"])
	var box: VBoxContainer = m.cards.open_pair("res" if ok else "miss", null, "yes" if ok else "bad")
	m._keep_result()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	box.add_child(head)
	Kit.chip(head, str(HEADLINE.get(out, "齐了")), P.OVERLAP if ok else P.INK_SOFT)
	var when: Label = m._label(head, "%s · %s" % [str(e.label), str(ev.get("title", ""))], 30, P.INK_SOFT)
	when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# 谁攥的哪一头
	var ends: Dictionary = t.get("ends", {})
	for r in ["qing", "mei"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		box.add_child(row)
		Kit.chip(row, _name(r), P.role_color(r), 30)
		var mark := "（影子）" if e.shadow.has(r) else ""
		var idx := clampi(int(ends.get(r, 0)), 0, 1)
		var l: Label = m._label(row, str(end_names[idx]) + mark, 38, P.INK)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Kit.rule(box, Color(P.INK, 0.25))
	m._label(box, str(e.text), 44, P.OVERLAP if ok else P.INK)
	var notes: Array = []
	for line in t.get("lines", []):
		notes.append(str(line))
	# 差了多少：齐了的那一回；没齐的把几回都列出来
	if ok and t.get("gap") != null and not (out == "tight" and not notes.is_empty()):
		notes.append("第三下，两个人差了 %s。" % gap_text(int(t.gap)))
	elif not ok and not (t.get("gaps", []) as Array).is_empty():
		var parts: Array = []
		for g in t.gaps:
			parts.append("没数完" if int(g) < 0 else gap_text(int(g)))
		notes.append("数了 %d 回，第三下差了：%s。" % [parts.size(), "、".join(parts)])
	var w := waited_line(e)
	if w != "":
		notes.append(w)
	if not notes.is_empty():
		m._label(box, "\n".join(notes), 32, P.INK_SOFT)
	m._gap(box, 4)
	m._primary(box, "嗯", m._close_modal)
	m.modal.set_meta("turns", true)  # 照着心思过的时候，看够了自己翻（ui/focus_ui.gd）


# ----------------------------------------------------------------------
# 等：谁先到了地方
# ----------------------------------------------------------------------

## 结算里「谁先到的」那一句（普通默契事的结算卡也用）
static func waited_line(e: Dictionary) -> String:
	var w: Variant = e.get("waited")
	if w is Dictionary and w.get("line") is String:
		return str(w.line)
	return ""


static func clock_text(sec: int) -> String:
	return "%d:%02d" % [sec / 60, sec % 60]


## 「TA 在海河边等你」那张小签摆多高：顶上那排小签底下（HUD 收着、摊开都跟着走）
func early_top() -> float:
	return m.hud.tags_at().y + Hud.TAG_H + 22.0


## 那张小签的底边；没摆着是 0。引导的纸条（ui/guide.gd）让到它下面
func early_end() -> float:
	return _chip.get_rect().end.y if _chip != null and is_instance_valid(_chip) and _chip.visible else 0.0


## 一个人先到了地方：顶上一张小签。我在等，写「你在海河边等阿宁」；TA 在等，写「阿宁在海河边等你」，头一回再提一句
func early_text(early: Dictionary) -> String:
	var who := str(early.get("role", ""))
	var at := str(early.get("at", ""))
	var t := clock_text(int(early.get("sec", 0)))
	if who == m.my_role:
		return "你在%s等%s · %s" % [at, _name(_other()), t] if Near.known(m.life) else "%s好像有人要来 · %s" % [at, t]
	return "%s在%s等你 · %s" % [_name(who) if Near.known(m.life) else "一个同岁的孩子", at, t]  # 还没认识：名字不能先漏出来


func _show_early(early: Variant) -> void:
	if not early is Dictionary or m.world == null or m.hud == null:
		if _chip != null and is_instance_valid(_chip):
			_chip.visible = false
		return
	if _chip == null or not is_instance_valid(_chip):
		_chip = Kit.chip(m.ui, "", P.INK, P.FS_LABEL)
		_chip.anchor_left = 0.5
		_chip.anchor_right = 0.5
		_chip.grow_horizontal = Control.GROW_DIRECTION_BOTH
		m.ui.move_child(_chip, m.hud.get_index() + 1)
	var who := str(early.get("role", ""))
	_chip.text = early_text(early)
	(_chip.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = P.role_color(who)
	_chip.visible = not m.modal.visible and m.hud.visible
	_chip.offset_top = early_top()
	# TA 先到了：提一句，震一下（一回等只提一次）
	var key := "%s:%s:%d" % [who, str(early.get("at", "")), int(m.life.get("turn", 0))]
	if who != m.my_role and key != _early_said and int(early.get("sec", 0)) >= 2 and not m.modal.visible:
		_early_said = key
		m._toast("%s到了%s，在等你。" % [_name(who), str(early.get("at", ""))])
		buzz(40)
		_cue("act_knock", -6.0)
