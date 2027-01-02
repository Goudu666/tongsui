extends Control
## 背后贴条在手上的那一半（docs/PRANK.md）。规则在服务端（server/src/back.ts、room_prank.ts）。
##   使坏：挨近 TA、这会儿使得了坏，TA 身边露一角纸；点开画一张，贴上去。来了事纸先攥在手里，画了一半的不丢。
##   贴上了：只有我这台看得见 TA 背上那张（stage3d 的 notes），TA 头边另挂一张小的。TA 那边什么都没有。
##   摸：按住自己一小会儿，反手摸一把。街坊说了怪话的头两回提一句怎么摸。
##   揭下来：两边一起看那张卡（back_card.gd）。
## main.gd 在这几处调进来：net.back_beat → on_beat；_on_log_entries → on_entry；_leave_world → reset。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Ink := preload("res://scripts/ui/ink_line.gd")
const Page := preload("res://scripts/duet/back_page.gd")
const Card := preload("res://scripts/duet/back_card.gd")
const Cutin := preload("res://scripts/ui/cutin.gd")

const HOLD := 0.42       ## 按住自己多久算摸
const TAB := Vector2(104, 92)
const TIPS := 2          ## 街坊说了怪话，提几回怎么摸
const CFG := "user://prank.cfg"
## 摸哪儿：[提示里怎么说, 没摸着]
const FEEL := {
	"back": ["摸摸后背", "后背上什么也没有"], "coat": ["掏掏兜", "兜里什么也没有"],
	"lunch": ["看看饭盒盖底下", "饭盒盖底下什么也没有"], "pills": ["翻翻药盒", "药盒底下什么也没有"],
}

var m: Node
var view: Dictionary = {}      ## 服务器给我看的那一份：{ready, free, place, put, reach, points, on, draws}
var page: Page = null
var draft: Array = []          ## 画好了攥着的
var tab: Button                ## TA 身边那一角纸
var _wait_ok := false          ## 贴出去了，等服务器
var _press := -1.0             ## 正按着自己
var _tips := 0
var _t := 0.0


func _init(main: Node) -> void:
	m = main
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	tab = Button.new()
	tab.name = "PrankTab"
	tab.flat = true
	tab.focus_mode = Control.FOCUS_NONE
	tab.size = TAB
	tab.visible = false
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		tab.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	tab.draw.connect(_draw_tab)
	tab.pressed.connect(_on_tab)
	add_child(tab)
	var cfg := ConfigFile.new()
	if cfg.load(CFG) == OK:
		_tips = int(cfg.get_value("prank", "tips", 0))


func reset() -> void:
	view = {}
	draft = []
	_wait_ok = false
	_press = -1.0
	_shut()


func busy() -> bool:
	return page != null


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


func _name(role: String) -> String:
	return "你" if role == str(m.my_role) else str(m.names.get(role, "TA"))


func _on() -> Dictionary:
	return _dict(view.get("on"))


# ---------- 服务器说的 ----------

func on_beat(data: Dictionary) -> void:
	if data.has("view"):
		var had := not _on().is_empty()
		view = _dict(data.view)
		_show_note()
		if not had and not _on().is_empty() and _wait_ok:
			_landed()
	elif data.has("no"):
		if _wait_ok:
			_wait_ok = false
			m._toast(str(data.no))
	elif data.has("none"):
		m._toast("刚摸过，没有" if data.get("again", false) else str(FEEL.get(str(view.get("place", "back")), FEEL.back)[1]))
	elif data.has("say"):
		_folk(int(data.say), str(data.get("who", "")))


## 贴上了
func _landed() -> void:
	_wait_ok = false
	draft = []
	_shut()
	m._toast("%s了。别笑出声" % _where(str(_on().put)))
	m.juice.cue("stamp", -3.0)
	if m.world == null:
		return
	var f: Node3D = m.world.stage3d.figures.get(m._other())
	var note: Node = f._skel.get_node_or_null("back_note") if f != null and f._skel != null else null
	if note != null:
		note.slap()
	var a = m.world.me()
	if a != null and not a.asleep and a.loop_name() == "":
		a.play_emote("shy", 1.8)  # 捂着嘴乐：只有自己这台上演


func _where(put: String) -> String:
	return ("贴在 TA %s" if put == "背上" else "塞在 TA %s") % put


## TA 背上那张只在我这台上有。贴在兜里、药盒底下的不挂在人身上
func _show_note() -> void:
	if m.world == null:
		return
	m.world.stage3d.notes = {m._other(): _on().ink} if str(_on().get("put", "")) == "背上" else {}


## 街坊看见了说半句：挨着的那位街坊说；没有人在跟前就不知道是谁说的
func _folk(i: int, who: String) -> void:
	var list: Array = _dict(_dict(m.content.get("prank")).get("back")).get("folks", [])
	var a = m.world.actors.get(who) if m.world != null else null
	if i < 0 or i >= list.size() or a == null or not a.visible or m.focus._covered():
		return
	if not m.world.street.say_near(a.position, str(list[i])):
		m._toast("旁边有人说：%s" % str(list[i]))
	if who == str(m.my_role) and _tips < TIPS:
		_tips += 1
		var cfg := ConfigFile.new()
		cfg.set_value("prank", "tips", _tips)
		cfg.save(CFG)
		get_tree().create_timer(2.6).timeout.connect(func() -> void:
			if m.world != null and not m.focus._covered():
				m._toast("不对劲。按住自己，%s" % str(FEEL.get(str(view.get("place", "back")), FEEL.back)[0])))


# ---------- 画、贴 ----------

func _clear() -> bool:
	return not view.is_empty() and m.world != null and m.net != null and not m.offline_preview and m.hud.visible and not m.focus._covered() \
		and not m.duo.is_open() and not m.aside.showing() and not m.drama.on and not m.after.on and not m.last_world.get("event") is Dictionary


## TA 在眼前、够得着
func _near() -> bool:
	var b = m.walk._seen() if m.world != null else null
	return b != null and not b.asleep and absf(b.position.x - m.world.me().position.x) <= float(view.get("reach", 300))


func _on_tab() -> void:
	if draft.is_empty():
		open()
	else:
		_send()


func open() -> void:
	if page != null or view.is_empty():
		return
	var ids: Array = view.get("draws", [])
	var draws: Array = _dict(_dict(m.content.get("prank")).get("back")).get("draws", []).filter(func(d: Dictionary) -> bool: return str(d.id) in ids)
	var past := _dict(view.get("past"))
	if past.get("ink") is Array:  # 上辈子画的那张还在手里：摆头一个，现成的让出一格
		draws = [{"id": Page.PAST, "text": "上辈子没送到" if bool(past.get("lost", false)) else "上辈子那张", "ink": past.ink}] + draws.slice(0, 5)
	page = Page.new(str(m.my_role), str(m.names.get(m._other(), "TA")), _where(str(view.get("put", "背上"))), int(view.get("points", 480)), draws, draft, bool(view.get("free", false)))
	page.stick.connect(_send)
	page.closed.connect(_fold)
	page.cue.connect(func(n: String, db: float) -> void: m.juice.cue(n, db))
	m.ui.add_child(page)
	m.juice.cue("page", -4.0)


## 收起来：画了的攥在手里
func _fold() -> void:
	if page == null:
		return
	page._lift()
	draft = page.ink.duplicate()
	_shut()


func _shut() -> void:
	if page != null:
		page.queue_free()
		page = null


func _send() -> void:
	_fold()
	if draft.is_empty():
		return
	if not _near():
		m._toast("画好了，攥在手里。走近了再贴")
		return
	_wait_ok = true
	m.net.back({"ink": draft})


# ---------- 摸 ----------

func _mine_hit(at: Vector2, seen := Vector2.INF) -> bool:
	var a = m.world.me()
	if a == null or a.asleep:
		return false
	if m.world.free_walk:      # 城里按屏上看见的那个人算
		var head := _spot(a, 1.0)
		var foot := _spot(a, 0.0)
		var wide := absf(foot.y - head.y) * 0.22
		return Rect2(head.x - wide, head.y - 10.0, wide * 2.0, foot.y - head.y + 16.0).has_point(seen)
	var h: float = a._height() * (a.BODY_3D_K if a.body_3d else 1.0)
	if not Rect2(a.position.x + a.fig_dx - 52.0, a.position.y - h - 10.0, 104.0, h + 16.0).has_point(at):
		return false
	var b = m.walk._seen()  # 两个人挨着：点得离谁近算谁
	return b == null or absf(at.x - a.position.x - a.fig_dx) <= absf(at.x - b.position.x - b.fig_dx)


func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if not mb.pressed:
		_press = -1.0
		return
	if _clear() and int(view.get("reach", 0)) > 0 and _mine_hit(m.world.get_global_mouse_position(), (make_input_local(mb) as InputEventMouseButton).position):
		_press = 0.0  # 不拦：照样是点了一下地面，人就在原地


func feel() -> void:
	_press = -1.0
	var a = m.world.me()
	if a != null and a.loop_name() == "":
		a.play_emote("shy", 0.9)
	m.net.back({"feel": true})
	m.juice.cue("tap", -4.0)


func _process(delta: float) -> void:
	_t += delta
	if page != null:
		page.near = _near()
		# 来了事、TA 也动不了了：纸先攥着，把屏让出来
		if m.world == null or m.modal.visible or m.screen.visible or m.after.on or m.last_world.get("event") is Dictionary or m.drama.on:
			_fold()
	if m.world == null:
		tab.visible = false
		return
	var clear := page == null and _clear()
	if not clear:
		_press = -1.0
	elif _press >= 0.0:
		_press += delta
		if _press >= HOLD:
			feel()
	tab.visible = clear and bool(view.get("ready", false)) and not _wait_ok and _near() and m.walk._press < 0.0
	if tab.visible:
		var b: Node2D = m.walk._seen()
		var side := -1.0 if m.world.me().position.x < b.position.x else 1.0  # 露在两个人当中：从我手里递过去
		var at := _spot(b, 0.60)
		if absf(_spot(m.world.me(), 0.60).x - at.x) < 118.0 + TAB.x / 2.0 + 60.0:
			side = -side  # 挨着坐、挨着站的时候当中没地方，再摆就盖住我自己：露到 TA 那一头
		tab.position = Vector2(clampf(at.x + side * 118.0 - TAB.x / 2.0, 20.0, size.x - TAB.x - 20.0), clampf(at.y - TAB.y / 2.0, 140.0, size.y - TAB.y - 200.0))  # 城里 TA 贴着镜头站，那一点能算到屏幕外头几千去
		tab.queue_redraw()
	queue_redraw()


## 人身上高 k 那一点在屏上哪儿
func _spot(b: Node2D, k: float) -> Vector2:
	var h: float = b._height() * (b.BODY_3D_K if b.body_3d else 1.0)
	return m.world.on_screen(b, h * k)


func _draw_tab() -> void:
	var r := Rect2(Vector2(8, 10), TAB - Vector2(16, 30))
	tab.draw_set_transform(TAB / 2.0, 0.05 * sin(_t * 2.4), Vector2.ONE * (0.94 if tab.button_pressed else 1.0))
	r.position -= TAB / 2.0
	Paper.sheet(tab.get_canvas_item(), r, P.PAPER_HI, P.INK, P.role_color(str(m.my_role)), Vector2(4, 5), 3.0)
	if not draft.is_empty():
		Ink.draw_ink(tab, Ink.lines(draft), Rect2(r.position, Vector2(r.size.x, r.size.x * 0.64)), 24.0)
	else:
		# 一支笔，斜着
		var c := r.get_center()
		tab.draw_line(c + Vector2(-16, 14), c + Vector2(14, -16), P.role_color(str(m.my_role)), 8.0, true)
		tab.draw_line(c + Vector2(-16, 14), c + Vector2(-22, 20), P.INK, 4.0, true)
	var word := "贴！" if not draft.is_empty() else ("还一张" if view.get("free", false) else "使个坏")
	var w := P.display().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x
	Kit.draw_sheet(tab, Rect2(-w / 2.0 - 8.0, 22.0, w + 16.0, 30.0), Color(0, 0, 0, 0), 0.0, P.INK)
	tab.draw_string(P.display(), Vector2(-w / 2.0, 46.0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION, P.PAPER_HI)


## 贴上了：TA 头边挂一张小的，只有我看得见。正按着自己：身上一圈慢慢合上
func _draw() -> void:
	if m.world == null or page != null or not _clear():
		return
	if not _on().is_empty():
		var b = m.walk._seen()
		if b != null:
			var at := _spot(b, 1.0) + Vector2(74.0, 26.0)
			draw_set_transform(at, 0.09 + 0.03 * sin(_t * 1.9), Vector2.ONE)
			var r := Rect2(-41, -26, 82, 53)
			Kit.draw_sheet(self, r, P.SHADE, 3.0)
			Ink.draw_ink(self, Ink.lines(_on().ink), r, 22.0)
			draw_set_transform(Vector2.ZERO)
	if _press > 0.1:
		var a = m.world.me()
		var at := _spot(a, 0.55)
		var h: float = a._height() * (a.BODY_3D_K if a.body_3d else 1.0) * m.world.px_of(a)
		draw_arc(at, h * 0.6, 0.0, TAU, 64, Color(P.PAPER_HI, 0.55), 9.0, true)
		draw_arc(at, h * 0.6, -PI / 2.0, -PI / 2.0 + TAU * clampf(_press / HOLD, 0.0, 1.0), 64, P.role_color(str(m.my_role)), 9.0, true)


# ---------- 揭下来 ----------

## 长卷上来了一条 back：两边一起看。手上还看着东西就排在后头（main.gd 的 _held_logs）
func on_entry(e: Dictionary) -> void:
	if str(_dict(e.get("back")).get("how", "")) == "lost":
		return  # 走到最后也没看着：记在长卷里，不弹
	if m.modal.visible or m.drama.on or m.duo.is_open() or m.keeps.busy():
		m._held_logs.append(e)
		return
	_fold()
	reveal(e)


func title_of(x: Dictionary) -> String:
	var me := str(x.who) == str(m.my_role)
	if str(x.how) == "gone":
		return "药盒底下，还有一张"
	if me:
		return "%s干的" % _name(str(x.by)) if str(x.place) == "back" else "%s塞的" % _name(str(x.by))
	return "%s%s" % [_name(str(x.who)), "看见了" if str(x.how) != "felt" else "摸着了"]


func reveal(e: Dictionary) -> void:
	var x := _dict(e.get("back"))
	var mine := str(x.who) == str(m.my_role)
	var look := {}
	if str(x.place) == "back" and m.world != null and Cutin.ok():
		var a = m.world.actors.get(str(x.who))
		if a != null:
			look = {"stage": str(a.stage), "season": m.world.stage3d.clothes_season(str(x.who))}
	m._open_modal(1240.0 if not look.is_empty() else m.MODAL_WIDTH, false)
	m._keep_result(true)
	Card.build(m.modal_body, x, title_of(x), _name(str(x.by)), str(e.get("text", "")), look)
	if mine and bool(view.get("free", false)):
		m._primary(m.modal_body, "还%s一张" % str(m.names.get(m._other(), "TA")), func() -> void:
			m._close_modal()
			if not m.modal.visible:
				open())
		m._quiet(m.modal_body, "收着", m._close_modal)
	else:
		m._primary(m.modal_body, "收着" if mine else "笑够了", m._close_modal)
	m.juice.cue("bell_duet" if str(x.how) == "gone" else "page", -1.0)
