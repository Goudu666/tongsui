extends Control
## 封着的一行字（服务器 sealed.ts，设计说明见 docs/SEALED.md）：小时候两个人各写一行，封起来，老了才拆。
##   写  埋了盒子、夹了纸条，结果卡一合上，纸就递过来：打一行字（或者挑一句现成的），封上。「回头再写」收成纸带底下一张小签
##   拆  挖出来了：一小方纸，写着给谁。点开，一折一折摊平，字一个一个显出来；纸条是拿手指头把涂掉的钢笔水抹开。
##       两张都拆了，并排摆着，这一屏是给人截图的
## 自己管自己：main.gd 只在快照、长卷、换屏的时候叫一声。几张纸到哪一步全听服务器的，封着的那张这边也没有字。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Sheet := preload("res://scripts/ui/sealed_paper.gd")
const Desk := preload("res://scripts/ui/sealed_desk.gd")
const TAG_GAP := 12.0
const LEAD := 0.7        ## 卡都关了以后再等这么久才递纸
const LETTER := 0.17     ## 拆开以后一个字隔多久显出来
const WORDS := {
	"box": {"head": "写一行字，压在盒底", "sub": "给老了的%s。封上就改不了，现在谁也看不见，挖出来那天才拆。", "seal": "封上", "done": "盖上盖，土拍实了。", "tag": "一行字还没写", "dig": "盒盖底下，压着两张折好的纸"},
	"note": {"head": "最底下，还空着一行", "sub": "写给%s。写完拿钢笔涂掉，现在谁也认不出。等老了，墨褪了，字还在。", "seal": "涂掉", "done": "墨干了，折四折，夹回课本里。", "tag": "一行字还没写", "dig": "五十来年，涂掉的那行，墨褪了"},
}

var m: Node
var tag: BaseButton
var stage: Control            ## 整屏那一层：main.gd 摆在弹窗上头、提示条底下
var cards: Array = []         ## 服务器给的那几张
var pens: Array = []          ## 谁正对着纸
var mode := ""                ## "" 没开 / write 写 / sealing 正在封 / sealed 封好了 / read 拆
var kind := "box"
var life_n := 1               ## 拆的是哪一世的
var _edit: LineEdit
var _mine: Sheet              ## 写的时候是我那张；拆的时候是 TA 写给我的那张
var _theirs: Sheet            ## 拆的时候：我写给 TA 的那张
var _box: Desk               ## 铁皮盒 / 数学书
var _lid: Desk               ## 盒盖（书没有）
var _moving := false         ## 盒子、盖子正在挪：别的先不接
var _over: Control            ## 往下落的柳叶，从纸底下、盒子上头过
var _head: Label
var _sub: Label
var _status: Label
var _caps: Array[Label] = []
var _buttons: Array[Button] = []
var _picks: Array[Button] = []
var _pick_at := 0
var _go: Button
var _later: Button
var _save: Button
var _wait := LEAD
var _snoozed := {}            ## 说了「回头再写」、看过了的：不再自己递
var _sent := false
var _touched := false         ## 正在拆的那张动过手了
var _opened := false          ## TA 写的那张字全显出来了
var _type := -1.0
var _type2 := -1.0
var _t := 0.0
var _pulse := 0.0
var _leaves: Array = []
var _lift := 0.0              ## 手机键盘弹上来，整层往上让多少
var _end_button: Button
var _saving := false


func _init(main: Node) -> void:
	m = main
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag = BaseButton.new()
	tag.focus_mode = Control.FOCUS_NONE
	tag.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tag.visible = false
	tag.pressed.connect(open)
	tag.draw.connect(_draw_tag)
	add_child(tag)
	stage = Control.new()
	stage.name = "Sealed"
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_STOP
	stage.visible = false
	stage.gui_input.connect(_on_stage_input)
	stage.resized.connect(_layout)


## 换了一条人生线、回标题：全忘掉
func reset() -> void:
	cards = []
	pens = []
	_snoozed = {}
	_shut()
	tag.visible = false


func _other() -> String:
	return "mei" if str(m.my_role) == "qing" else "qing"


func _their_name() -> String:
	return str(m.names.get(_other(), "TA"))


# ---------------------------------------------------------------- 服务器来的 ----

func on_snapshot(p_life: Dictionary) -> void:
	var list: Variant = p_life.get("sealed")
	on_state({"list": list if list is Array else [], "pen": []})
	unsent()  # 封到一半断的线，又没封上：字还在，再按一下就是
	if mode == "write" or mode == "read":
		_hold(true)  # 断线回来，纸还摊在眼前


## 发出去了没收下（断线、服务器说不行）：把笔还给他
func unsent() -> void:
	if mode == "write" and _sent:
		_sent = false
		_mine.caret = true
		_go.disabled = _mine.text.strip_edges() == ""


func on_state(data: Dictionary) -> void:
	cards = data.get("list") if data.get("list") is Array else []
	pens = data.get("pen") if data.get("pen") is Array else []
	if mode == "write" and _card(kind, str(m.my_role), life_n).get("can") != true:
		if _sent:
			_seal_up()
		else:
			_shut()  # 过了岁数（掉线的时候）
	elif mode == "read":
		_on_read_state()
	_status_text()
	_refresh_tag()


func _card(k: String, from: String, n: int) -> Dictionary:
	for c in cards:
		if c is Dictionary and str(c.get("k", "")) == k and str(c.get("from", "")) == from and int(c.get("n", 0)) == n:
			return c
	return {}


## 该我动手的那张：先拆后写。没有就是空的
func _todo() -> Dictionary:
	for c in cards:
		if c is Dictionary and str(c.get("from", "")) == _other() and str(c.get("st", "")) == "dug" and _may_read():
			return c
	for c in cards:
		if c is Dictionary and str(c.get("from", "")) == str(m.my_role) and c.get("can") == true:
			return c
	return {}


## 我还在，或者这一世已经走完了
func _may_read() -> bool:
	return str(m.life.get("phase", "")) == "ended" or not m.after.on


func _key(c: Dictionary) -> String:
	return "%s%d%s" % [c.get("k", ""), int(c.get("n", 0)), c.get("st", "")]


func _process(delta: float) -> void:
	if mode != "":
		_animate(delta)
		return
	if tag.visible:
		_place()
		if _pulse > 0.0:
			_pulse = maxf(0.0, _pulse - delta)
			tag.queue_redraw()
	var todo := _todo()
	if todo.is_empty():
		return
	if _snoozed.has(_key(todo)) or not _clear():
		_wait = LEAD
		return
	_wait -= delta
	if _wait <= 0.0:
		open()


## 眼前没有别的卡、过场、要拿主意的事
func _clear() -> bool:
	if m.fx.is_busy() or m.modal.visible or m.offline_preview or m.knocks.busy() or m.knocks.hushed() or m.keeps.busy():
		return false
	if m.screen.visible:
		return str(m._page_id) == "ending"
	return m.world != null and not m.world.taking_photo() and m.hud.visible and m._held_event.is_empty() and m._held_logs.is_empty() and not (m.last_world.get("event") is Dictionary) and m._era_queue.is_empty() and str(m._gone) == ""


# ---------------------------------------------------------------- 小签 ----

func _refresh_tag() -> void:
	var todo := _todo()
	tag.visible = not todo.is_empty() or _they_hold()
	if tag.visible:
		tag.accessibility_name = _tag_text(todo)
		_place()
		tag.queue_redraw()
	if is_instance_valid(_end_button):
		_end_button.visible = not todo.is_empty()


## TA 正对着纸，我这边没事了：日子停着，得说一声为什么
func _they_hold() -> bool:
	return pens.has(_other()) and str(m.life.get("phase", "")) == "life"


func _tag_text(todo: Dictionary) -> String:
	if todo.is_empty():
		for c in cards:
			if c.get("can") == true and str(c.get("from", "")) == _other():
				return "%s在写字，等一下" % _their_name()
		return "%s还捧着那张纸" % _their_name()
	return "%s写的，还没拆" % _their_name() if str(todo.get("st", "")) == "dug" else str(WORDS[str(todo.get("k", "box"))].tag)


## 贴在主线、拉钩、习惯、心思那排小签后头；放不下就另起一行
func _place() -> void:
	var hud: Hud = m.hud
	var anchor: Rect2 = hud.story_rect if not hud.story.is_empty() and hud.story_rect.size.x > 0.0 else hud.money_rect
	for t in [m.promises.tag, m.habits.tag, m.focus.tag]:
		if t.visible:
			anchor = Rect2(t.position, t.size)
	var w := Hud.TAG_H + P.display().get_string_size(_tag_text(_todo()), HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x + 30.0
	tag.size = Vector2(w, Hud.TAG_H)
	var x := anchor.end.x + TAG_GAP
	tag.position = Vector2(x, anchor.position.y) if x + w <= hud.strip_rect().end.x else Vector2(hud.strip_rect().position.x, anchor.end.y + TAG_GAP)


func _draw_tag() -> void:
	tag.draw_set_transform(Vector2(0, -6.0 * absf(sin(_pulse * TAU * 1.5)) if _pulse > 0.0 else 0.0))
	Kit.draw_sheet(tag, Rect2(Vector2.ZERO, tag.size), Color(0, 0, 0, 0), 4.0, P.PAPER_HI if not tag.is_hovered() else Color.WHITE, 2.0)
	var h := Hud.TAG_H
	var c := P.role_color(str(_todo().get("from", _other())))
	var r := Rect2(9, 11, h - 14, h - 22)
	tag.draw_rect(r, Color(c, 0.18))
	tag.draw_rect(r, c, false, 2.2)
	tag.draw_polyline(PackedVector2Array([r.position, r.position + Vector2(r.size.x / 2.0, r.size.y * 0.55), Vector2(r.end.x, r.position.y)]), c, 2.2, true)
	Kit.text(tag, Vector2(h + 6.0, 31), _tag_text(_todo()), P.FS_CAPTION, P.INK, false, -1.0, P.display())


# ---------------------------------------------------------------- 开、合 ----

func open() -> void:
	var todo := _todo()
	if mode != "" or todo.is_empty():
		return
	_wait = LEAD
	kind = str(todo.k)
	life_n = int(todo.n)
	_sweep()
	stage.visible = true
	stage.modulate.a = 0.0
	stage.create_tween().tween_property(stage, "modulate:a", 1.0, 0.3)
	_t = 0.0
	_hold(true)
	_scatter()
	var aged := 1.0 if str(todo.st) == "dug" else 0.0
	stage.add_child(Desk.new(kind, aged))
	_box = Desk.new("tin" if kind == "box" else "book", aged)
	stage.add_child(_box)
	if kind == "box":
		_lid = Desk.new("lid", aged)
		_lid.z_index = 2 if aged > 0.0 else 0  # 挖出来的时候盖子合着，压在纸上头
		stage.add_child(_lid)
	_over = Control.new()
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_leaves)
	stage.add_child(_over)
	_head = _line("", 60, P.PAPER_HI, P.serif())
	_sub = _line("", P.FS_LABEL, Color(P.PAPER_HI, 0.74), P.font())
	_status = _line("", P.FS_LABEL, P.PAPER_HI, P.font())
	if str(todo.st) == "dug":
		_open_read()
	else:
		_open_write()
	_layout()
	_refresh_tag()


## 收起来。later：回头再写、以后再拆（小签留着）
func _shut() -> void:
	if mode == "":
		return
	mode = ""
	_hold(false)
	_wait = LEAD
	stage.visible = false
	_sweep()
	_refresh_tag()


## 返回键：能收就收。返回 true 是这儿接了
func dismiss() -> bool:
	if mode == "":
		return false
	if mode == "write" or (mode == "read" and not _touched):
		_put_off()
	elif mode == "sealed" or (mode == "read" and _opened):
		_shut()
	return true


func _put_off() -> void:
	_snoozed[_key(_card(kind, str(m.my_role) if mode == "write" else _other(), life_n))] = true
	_pulse = 1.6
	_shut()


func _hold(on: bool) -> void:
	if m.net != null:
		m.net.hold_line(on)


func _sweep() -> void:
	for c in stage.get_children():
		stage.remove_child(c)
		c.queue_free()
	_caps.clear()
	_buttons.clear()
	_picks.clear()
	_edit = null
	_mine = null
	_theirs = null
	_box = null
	_lid = null
	_moving = false
	_go = null
	_later = null
	_save = null
	_sent = false
	_touched = false
	_opened = false
	_type = -1.0
	_type2 = -1.0
	_lift = 0.0


func _line(text: String, fs: int, color: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = 3
	stage.add_child(l)
	return l


func _button(text: String, on_press: Callable, primary := false) -> Button:
	var b := Kit.button(stage, text, on_press)
	b.autowrap_mode = TextServer.AUTOWRAP_OFF
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.z_index = 3
	if primary:
		Kit.make_primary(b)
	return b


# ---------------------------------------------------------------- 写 ----

func _open_write() -> void:
	mode = "write"
	_head.text = str(WORDS[kind].head)
	_sub.text = str(WORDS[kind].sub) % _their_name()
	_mine = Sheet.new(kind, str(m.my_role), _their_name())
	_mine.caret = true
	stage.add_child(_mine)
	_edit = LineEdit.new()
	_edit.placeholder_text = "点这儿写"
	_edit.max_length = _max()
	_edit.context_menu_enabled = false
	_edit.add_theme_font_override("font", P.hand())
	_edit.text_changed.connect(_on_typed)
	_edit.text_submitted.connect(func(_s: String): _seal())
	stage.add_child(_edit)
	_go = _button(str(WORDS[kind].seal), _seal, true)
	_later = _button("回头再写", _put_off)
	for i in 3:
		var b := _button("", func(): pass)
		b.add_theme_font_size_override("font_size", P.FS_LABEL)
		b.pressed.connect(_take.bind(b))
		_picks.append(b)
	var more := _button("换三句", _deal)
	more.add_theme_font_size_override("font_size", P.FS_LABEL)
	_picks.append(more)
	_pick_at = absi(hash("%s%s%s" % [m.names.get(m.my_role, ""), m.my_role, m.life.get("life", 1)])) % 3
	_deal()
	_on_typed("")
	if not OS.has_feature("mobile") and not OS.has_feature("web"):
		_edit.grab_focus()
	m.juice.cue("page", -4.0)


func _rule() -> Dictionary:
	var s: Variant = m.content.get("sealed")
	var kinds: Variant = s.get("kinds") if s is Dictionary else null
	var r: Variant = kinds.get(kind) if kinds is Dictionary else null
	return r if r is Dictionary else {}


func _max() -> int:
	var s: Variant = m.content.get("sealed")
	return int(s.get("max", 20)) if s is Dictionary else 20


func _deal() -> void:
	var list: Array = _rule().get("mine", [])
	for i in 3:
		_picks[i].visible = list.size() >= 3
		if list.size() >= 3:
			_picks[i].text = str(list[(_pick_at * 3 + i) % list.size()])
	_picks[3].visible = list.size() > 3
	_pick_at += 1
	_layout()


func _take(b: Button) -> void:
	_edit.text = b.text
	_edit.caret_column = b.text.length()
	_on_typed(b.text)
	m.juice.cue("tap", -6.0)


func _on_typed(s: String) -> void:
	if mode != "write":
		return
	var before := _mine.text.length()
	_mine.text = s
	_go.disabled = s.strip_edges() == ""
	if s.length() > before:
		m.juice.cue("type", -10.0, randf_range(0.92, 1.12))
	_status_text()


func _seal() -> void:
	var s := _edit.text.strip_edges()
	if mode != "write" or _sent or s == "" or m.net == null:
		return
	if not m.net.is_online():
		m._toast("这会儿没连上，等连回来再封")
		return
	_edit.release_focus()
	_mine.text = s
	_mine.caret = false
	_sent = true
	_go.disabled = true
	m.net.seal_line(kind, s)


## 服务器说封上了：纸条先拿钢笔涂掉，再折；盒子里那张直接折
func _seal_up() -> void:
	mode = "sealing"
	_mine.caret = false
	if kind == "box":
		_mine.film()
	for c in [_edit, _go, _later] + _picks:
		c.visible = false
	_status.text = ""
	_head.text = ""
	_sub.text = ""
	var tw := stage.create_tween()
	if kind == "note":
		m.juice.cue("act_brush", -4.0)
		tw.tween_property(_mine, "inked", 1.0, 1.5)
		tw.parallel().tween_method(func(_v: float): _mine.queue_redraw(), 0.0, 1.0, 1.5)
		tw.tween_interval(0.5)
	else:
		tw.tween_interval(0.35)
	if kind == "note":
		tw.tween_callback(_mine.film)
		tw.tween_interval(0.12)
	tw.tween_callback(func(): m.juice.cue("page", -2.0))
	tw.tween_method(_fold_mine, 0.0, 1.0, 1.1).set_trans(Tween.TRANS_SINE)
	_put_away(tw)
	tw.tween_callback(_sealed)


# ---------------------------------------------------------------- 盒子、书 ----

func _corner() -> Vector2:
	return Vector2(150, stage.size.y - 78) if kind == "box" else Vector2(96, stage.size.y - 110)


## 书比盒子高：在正中摆的时候缩一圈，别压着上下的字
func _small() -> float:
	return 1.0 if kind == "box" else 0.8


func _middle() -> Vector2:
	return Vector2(stage.size.x / 2.0, maxf(40.0, stage.size.y / 2.0 - 500.0) + 470.0)


## 盒子（书）摆哪儿：closed 合着，在正中；不然在左下角，盖子撂在右上角
func _place_box(closed: bool) -> void:
	_box.position = _middle() if closed else _corner()
	_box.scale = Vector2.ONE * (_small() if closed else 1.0)
	_box.rotation = -0.05 if closed else (-0.16 if kind == "box" else -0.13)
	if _lid != null:
		_lid.position = _middle() + Vector2(3, -5) if closed else Vector2(stage.size.x - 140, 96)
		_lid.rotation = -0.035 if closed else 0.2


func _glide(tw: Tween, c: Control, to: Vector2, turn: float, secs: float, with := false) -> void:
	(tw.parallel() if with else tw).tween_property(c, "position", to, secs).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(c, "rotation", turn, secs).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


## 折好的那张：放进盒子、盖上盖；或者从书页底下塞进去
func _put_away(tw: Tween) -> void:
	_moving = true
	var mid := _middle()
	var half := _mine.size / 2.0
	tw.tween_interval(0.25)
	if kind == "box":
		_glide(tw, _box, mid, -0.05, 0.6)
		tw.parallel().tween_property(_mine, "position", mid - half, 0.6)
		tw.tween_callback(func(): m.juice.cue("page", -8.0, 0.8))
		tw.tween_property(_mine, "scale", Vector2(0.62, 0.62), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(_mine, "rotation", -0.13, 0.35)
		tw.tween_callback(func(): _lid.z_index = 2)
		_glide(tw, _lid, mid + Vector2(3, -5), -0.035, 0.6)
		tw.tween_callback(func(): m.juice.cue("door_close", -4.0, 1.5))
	else:
		_box.z_index = 1  # 书盖在纸上头
		_glide(tw, _box, mid, -0.05, 0.6)
		tw.parallel().tween_property(_box, "scale", Vector2.ONE * _small(), 0.6)
		tw.parallel().tween_property(_mine, "position", mid - half + Vector2(560, 60), 0.6).set_trans(Tween.TRANS_CUBIC)
		tw.tween_callback(func(): m.juice.cue("page", -4.0, 0.85))
		tw.tween_property(_mine, "position", mid - half + Vector2(-20, 40), 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		_mine.visible = false
		_moving = false)


## 挖出来、翻出来：先看见合着的盒子（书），盖子挪开，那张纸到眼前，盒子让到角上
func _take_out() -> void:
	_moving = true
	var mid := _middle()
	var half := _mine.size / 2.0
	var tw := stage.create_tween()
	if kind == "box":
		_mine.scale = Vector2(0.62, 0.62)
		_mine.rotation = -0.13
		_mine.position = mid - half
		tw.tween_interval(1.3)
		tw.tween_callback(func(): m.juice.cue("door_open", -4.0, 1.5))
		_glide(tw, _lid, Vector2(stage.size.x - 140, 96), 0.2, 0.9)
		tw.tween_interval(0.35)
	else:
		_box.z_index = 1
		_mine.position = mid - half + Vector2(-20, 40)
		tw.tween_interval(1.0)
		tw.tween_callback(func(): m.juice.cue("page", -4.0, 0.85))
		tw.tween_property(_mine, "position", mid - half + Vector2(560, 60), 0.8).set_trans(Tween.TRANS_CUBIC)
	_glide(tw, _box, _corner(), -0.16 if kind == "box" else -0.13, 0.8)
	tw.parallel().tween_property(_box, "scale", Vector2.ONE, 0.8)
	tw.parallel().tween_property(_mine, "scale", Vector2.ONE, 0.8).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(_mine, "rotation", 0.0, 0.8)
	tw.parallel().tween_property(_mine, "position", mid - half, 0.8).set_trans(Tween.TRANS_CUBIC)
	tw.tween_callback(func():
		_moving = false
		_box.z_index = 0  # 往后纸都摊在盒子、盖子上头
		if _lid != null:
			_lid.z_index = 0
		_later.visible = true
		_status_text()
		_layout())


func _fold_mine(v: float) -> void:
	if is_instance_valid(_mine):
		_mine.fold = v
		_mine.queue_redraw()


func _sealed() -> void:
	mode = "sealed"
	_hold(false)
	_head.text = str(WORDS[kind].done)
	_sub.text = "老了才拆。写了什么，连你自己也看不着了。"
	_go = _button("接着过", _shut, true)
	_status_text()
	_layout()


# ---------------------------------------------------------------- 拆 ----

func _open_read() -> void:
	mode = "read"
	var past := _is_past()
	_head.text = "上一世，你俩埋的" if past else str(WORDS[kind].dig)
	_sub.text = ""
	_mine = Sheet.new(kind, _other(), str(m.names.get(m.my_role, "你")))
	_mine.old = 1.0
	_mine.fold = 1.0
	_mine.inked = 1.0 if kind == "note" else 0.0
	stage.add_child(_mine)
	_later = _button("先不拆", _put_off)
	_later.visible = false
	_place_box(true)
	_take_out()
	m.juice.cue("act_hoe" if kind == "box" else "page", -6.0)
	_status_text()


func _is_past() -> bool:
	return life_n < int(m.life.get("life", 1))


## 一小方纸上点一下：一折一折摊开
func _unfold() -> void:
	if _touched or _moving:
		return
	_touched = true
	_later.visible = false
	_mine.film()
	if m.net != null:
		m.net.read_line(kind, life_n)
	_head.text = ""
	var tw := stage.create_tween()
	tw.tween_interval(0.08)
	tw.tween_callback(func(): m.juice.cue("page", -2.0))
	tw.tween_method(_fold_mine, 1.0, 0.5, 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): m.juice.cue("page", -4.0, 0.92))
	tw.tween_method(_fold_mine, 0.5, 0.0, 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(0.5)
	tw.tween_callback(_on_flat)


func _on_flat() -> void:
	_mine.set_meta("flat", true)
	_status_text()
	_on_read_state()


## 又来了一份：TA 那张的字到了，或者 TA 拆了我那张
func _on_read_state() -> void:
	if _mine == null or not _mine.has_meta("flat"):
		return
	var got := _card(kind, _other(), life_n)
	if str(got.get("st", "")) == "read" and _mine.text == "" and not _opened and _type < 0.0:
		var s := str(got.get("text", ""))
		if s == "":
			_fold_mine(0.0)
			_mine.fade_ink(0.0)
			_finish()
		else:
			_mine.shown = 0.0 if kind == "box" else 999.0
			_mine.text = s
			_type = 0.0 if kind == "box" else -1.0
	if _opened:
		_answer()


## TA 写的那张看完了
func _finish() -> void:
	_opened = true
	_status_text()
	_answer()


## 我写给 TA 的那张摆上来：TA 拆了就摊开，没拆就还折着
func _answer() -> void:
	var c := _card(kind, str(m.my_role), life_n)
	if not c.is_empty() and _theirs == null:
		_theirs = Sheet.new(kind, str(m.my_role), _their_name())
		_theirs.old = 1.0
		_theirs.fold = 1.0
		_theirs.inked = 0.0
		_theirs.modulate.a = 0.0
		stage.add_child(_theirs)
		_theirs.create_tween().tween_property(_theirs, "modulate:a", 1.0, 0.5)
	if _go == null:
		_go = _button("收好", _shut, true)
		_save = _button("存成图片", _save_picture)
	if _theirs != null and str(c.get("st", "")) == "read" and _type2 < 0.0 and not _theirs.has_meta("open"):
		_theirs.set_meta("open", true)
		var s := str(c.get("text", ""))
		_theirs.shown = 0.0
		_theirs.text = s
		_theirs.film()
		var tw := stage.create_tween()
		tw.tween_interval(0.7)
		tw.tween_callback(func(): m.juice.cue("page", -3.0))
		tw.tween_method(func(v: float):
			if is_instance_valid(_theirs):
				_theirs.fold = v
				_theirs.queue_redraw(), 1.0, 0.0, 0.9)
		tw.tween_callback(func(): _type2 = 0.0)
	_status_text()
	_layout(true)


func _headline() -> String:
	if _is_past():
		return "上一世写的，这一世才拆"
	var c := _card(kind, _other(), life_n)
	var wrote := int(c.get("wrote", 0)) if int(c.get("wrote", 0)) > 0 else int(c.get("at", 8))
	return "%s岁写的，%s年以后才拆" % [Sheet.years(wrote), Sheet.years(maxi(1, int(c.get("opened", 65)) - wrote))]


func _caption(from: String) -> String:
	var c := _card(kind, from, life_n)
	var who := str(m.names.get(from, "TA"))
	if str(c.get("st", "")) != "read":
		if from == str(m.my_role):
			return "你写给%s的。%s" % [_their_name(), "TA 不在了，这张没人拆，你又折好了。" if _they_gone() else "TA 还没拆"]
		return ""
	if str(c.get("text", "")) == "":
		return "%s那张是白纸，折得整整齐齐。" % who
	return "%s，%s岁写" % [who, Sheet.years(int(c.get("wrote", 0)))]


func _they_gone() -> bool:
	var persons: Variant = m.life.get("persons")
	var p: Variant = persons.get(_other()) if persons is Dictionary else null
	return p is Dictionary and p.get("alive") == false and str(m.life.get("phase", "")) == "life"


func _status_text() -> void:
	if _status == null or not is_instance_valid(_status):
		return
	match mode:
		"write":
			var theirs := _card(kind, _other(), life_n)
			var s := "%d / %d 字" % [_mine.text.length(), _max()]
			if theirs.get("can") != true:
				s += "　　%s写好了，封上了" % _their_name()
			elif pens.has(_other()):
				s += "　　%s也在写，拿胳膊挡着" % _their_name()
			_status.text = s
		"sealed":
			var c := _card(kind, _other(), life_n)
			_status.text = "%s还在写" % _their_name() if c.get("can") == true else "%s那张也封好了" % _their_name()
		"read":
			if not _touched:
				_status.text = "" if _moving else "点一下，拆开"
			elif _opened:
				_status.text = ""
				_head.text = _headline()
			elif kind == "note" and _mine.has_meta("flat"):
				_status.text = "拿手指头，把最底下那行抹开"
			else:
				_status.text = ""
	for i in _caps.size():
		_caps[i].text = _caption(_other() if i == 0 else str(m.my_role))


func _on_stage_input(event: InputEvent) -> void:
	if mode != "read":
		return
	var press := event as InputEventMouseButton
	var move := event as InputEventMouseMotion
	if press != null and press.pressed and press.button_index == MOUSE_BUTTON_LEFT:
		if not _touched:
			_unfold()
		elif _type >= 0.0:
			_type = 99.0  # 等不及的：一下全显出来
		else:
			_rub(press.position, press.position)
	elif move != null and move.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_rub(move.position - move.relative, move.position)


func _rub(a: Vector2, b: Vector2) -> void:
	if kind != "note" or _opened or _mine == null or _mine.text == "" or not _mine.has_meta("flat"):
		return
	var inv := (_mine.get_transform()).affine_inverse()
	var steps := maxi(1, int(a.distance_to(b) / 24.0))
	var took := 0.0
	for i in steps:
		took += _mine.rub(inv * a.lerp(b, (i + 1.0) / steps), 0.16)
	if took > 2.0:
		m.juice.cue("act_brush", -22.0, randf_range(1.2, 1.5))
	if _mine.ink_left() < 0.42:
		_opened = true
		var tw := stage.create_tween()
		tw.tween_method(func(k: float):
			if is_instance_valid(_mine):
				_mine.fade_ink(k), 0.7, 0.03, 1.4)
		tw.tween_interval(0.9)
		tw.tween_callback(_finish)


func _animate(delta: float) -> void:
	_t += delta
	if mode == "read" and kind == "box":
		_over.queue_redraw()
	if _type >= 0.0 and _mine != null:
		var was := int(_type / LETTER)
		_type += delta
		_mine.shown = _type / LETTER
		_mine.queue_redraw()
		if int(_type / LETTER) > was and was < _mine.text.length() and _type < 90.0:
			m.juice.cue("type", -12.0, randf_range(0.8, 0.95))
		if _type / LETTER > _mine.text.length() + 7:
			_type = -1.0
			_finish()
	if _type2 >= 0.0 and _theirs != null:
		_type2 += delta
		_theirs.shown = _type2 / (LETTER * 0.6)
		_theirs.queue_redraw()
		if _theirs.shown > _theirs.text.length() + 1:
			_type2 = -2.0
	if mode == "write" and _edit != null:
		_dodge(delta)


## 手机键盘弹上来：整层往上让，写字那一格留在键盘上沿
func _dodge(delta: float) -> void:
	var want := 0.0
	if _edit.has_focus() and DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		var win := float(DisplayServer.window_get_size().y)
		var kb := float(DisplayServer.virtual_keyboard_get_height()) * stage.size.y / maxf(win, 1.0)
		if kb > 0.0:
			want = maxf(0.0, _base_edit_bottom() + 16.0 - (stage.size.y - kb))
	if absf(want - _lift) > 0.5:
		_lift = lerpf(_lift, want, minf(1.0, delta * 14.0))
		_layout()


# ---------------------------------------------------------------- 摆 ----

func _base_edit_bottom() -> float:
	return maxf(40.0, stage.size.y / 2.0 - 500.0) + 700.0


func _put(c: Control, at: Vector2, s: Vector2) -> void:
	c.position = at
	c.size = s


func _layout(glide := false) -> void:
	if mode == "" or _head == null or stage.size.x < 10.0:
		return
	var w := stage.size.x
	var cx := w / 2.0
	var top := maxf(40.0, stage.size.y / 2.0 - 500.0) - _lift
	var sides := Kit.safe_sides(stage)
	_put(_head, Vector2(0, top), Vector2(w, 84))
	_put(_sub, Vector2(0, top + 92), Vector2(w, 44))
	if not _moving and mode != "sealing":
		_place_box(mode == "sealed")
	if _mine != null and not _moving and mode != "sealing" and not (mode == "read" and _opened and _theirs != null):
		_mine.position = Vector2(cx - Sheet.W / 2.0, top + (166.0 if mode == "write" else 280.0))
	match mode:
		"write":
			_put(_edit, Vector2(cx - Sheet.W / 2.0, top + 582), Vector2(Sheet.W - 430, 92))
			_put(_later, Vector2(cx + Sheet.W / 2.0 - 412, top + 582), Vector2(210, 92))
			_put(_go, Vector2(cx + Sheet.W / 2.0 - 186, top + 582), Vector2(186, 92))
			_put(_status, Vector2(0, top + 694), Vector2(w, 44))
			var row := 0.0
			for b in _picks:
				if b.visible:
					row += b.get_combined_minimum_size().x + 18.0
			var room := w - sides.x - sides.y - 80.0  # 三句太长摆不下一排，就折成两排
			var x := cx - minf(row, room) / 2.0
			var y := top + 762.0
			for b in _picks:
				if not b.visible:
					continue
				var bw := b.get_combined_minimum_size().x
				if x + bw > w - sides.y - 40.0:
					x = sides.x + 40.0
					y += 92.0
				_put(b, Vector2(x, y), Vector2(bw, 80))
				x += bw + 18.0
		"sealing", "sealed":
			_put(_status, Vector2(0, top + 730), Vector2(w, 44))
			if _go != null and mode == "sealed":
				_put(_go, Vector2(cx - 170, top + 810), Vector2(340, 104))
		"read":
			_put(_status, Vector2(0, top + 730), Vector2(w, 44))
			if _later != null:
				_put(_later, Vector2(cx - 120, top + 850), Vector2(240, 92))
			if _opened and _go != null:
				_layout_pair(w, top, sides, glide)


## 两张并排：左边是 TA 写给我的，右边是我写给 TA 的
func _layout_pair(w: float, top: float, sides: Vector2, glide: bool) -> void:
	var cx := w / 2.0
	var pair := _theirs != null
	var k := minf(1.0, (w - sides.x - sides.y - 150.0) / 2.0 / Sheet.W) if pair else 1.0
	k = minf(k, 0.92)
	var y := top + 470.0
	if _caps.is_empty():
		for i in (2 if pair else 1):
			_caps.append(_line("", P.FS_BODY, P.PAPER_HI, P.font()))
		_status_text()
	var spots := [Vector2(cx - Sheet.W * k / 2.0 - 26.0, y), Vector2(cx + Sheet.W * k / 2.0 + 26.0, y)] if pair else [Vector2(cx, y)]
	var papers := [_mine, _theirs] if pair else [_mine]
	for i in papers.size():
		var at: Vector2 = spots[i] - Vector2(Sheet.W, Sheet.H) / 2.0
		var turn := (-0.012 if i == 0 else 0.014) if pair else 0.0
		if glide and i == 0 and not _mine.has_meta("moved"):
			_mine.set_meta("moved", true)
			var tw := stage.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(_mine, "position", at, 0.7)
			tw.tween_property(_mine, "scale", Vector2(k, k), 0.7)
			tw.tween_property(_mine, "rotation", turn, 0.7)
		elif not (i == 0 and glide):
			papers[i].position = at
			papers[i].scale = Vector2(k, k)
			papers[i].rotation = turn
		_put(_caps[i], Vector2(spots[i].x - Sheet.W * k / 2.0, y + Sheet.H * k / 2.0 + 34.0), Vector2(Sheet.W * k, 50))
	_put(_save, Vector2(cx - 330, top + 810), Vector2(310, 100))
	_put(_go, Vector2(cx + 20, top + 810), Vector2(310, 100))


# ---------------------------------------------------------------- 底子 ----

func _scatter() -> void:
	_leaves.clear()
	for i in 13:
		_leaves.append([randf(), randf(), randf_range(0.5, 1.2), randf() * TAU, randf_range(24.0, 44.0)])


## 老了那天坐在柳树底下：叶子往下落，从纸底下过，不挡字
func _draw_leaves() -> void:
	if mode != "read" or kind != "box":
		return
	var s := stage.size
	for l in _leaves:
		var fall := fmod(float(l[1]) + _t * 0.035 * float(l[2]), 1.1) - 0.05
		var at := Vector2(float(l[0]) * s.x + sin(_t * 0.7 * float(l[2]) + float(l[3])) * 46.0, fall * s.y)
		var spin := sin(_t * float(l[2]) + float(l[3])) * 1.1 + 0.6
		var n := float(l[4])
		_over.draw_set_transform(at, spin)
		var leaf := PackedVector2Array([Vector2(-n, 0), Vector2(-n * 0.3, -n * 0.15), Vector2(n * 0.5, -n * 0.11), Vector2(n, 0), Vector2(n * 0.5, n * 0.11), Vector2(-n * 0.3, n * 0.15)])
		_over.draw_set_transform(at + Vector2(16, 12), spin)
		_over.draw_colored_polygon(leaf, Color(0.05, 0.03, 0.05, 0.25))
		_over.draw_set_transform(at, spin)
		_over.draw_colored_polygon(leaf, Color(0.68, 0.66, 0.27).lerp(Color(0.80, 0.60, 0.22), float(l[0])))
		_over.draw_line(Vector2(-n, 0), Vector2(n, 0), Color(0.36, 0.30, 0.10, 0.7), 1.4, true)
	_over.draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- 存图、结局页 ----

func _save_picture() -> void:
	if _saving:
		return
	_saving = true
	await m.ending.save_picture(self, "封着的一行字", str(m._page_id), m._toast)
	_saving = false


## 存成图：把按钮收起来，这一屏原样拍下来（ending_pages.gd 的 save_picture 来叫）
func save_png(path: String) -> Error:
	for b in [_go, _save]:
		b.visible = false
	var note: float = m.toast.modulate.a
	m.toast.modulate.a = 0.0
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	for b in [_go, _save]:
		if is_instance_valid(b):
			b.visible = true
	m.toast.modulate.a = note
	return img.save_png(path) if img != null and not img.is_empty() else ERR_CANT_CREATE


## 结局页上的一颗钮：先走的那个人，这会儿才拆得了 TA 写给自己的那张
func ending_button(parent: Node) -> void:
	_end_button = m._quiet(parent, "拆开%s写给你的那张纸" % _their_name(), open)
	_end_button.visible = not _todo().is_empty()
