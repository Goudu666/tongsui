extends Node
## 互相起外号（docs/PRANK.md）：六岁各给对方起一个，TA 当场点头或者「不许叫」；二十六岁再问一回还这么叫吗。
## 认了的那个，往后屏上叫 TA 的地方都换成它（main.gd 的 names，本名在 real_names）；TA 冲你招手的时候，头上喊的是 TA 给你起的。
## 规则在服务端（server/src/nick.ts、room_prank.ts）。main.gd 在这几处调进来：net.nick_changed → on_msg；_on_snapshot → rename；_leave_world → reset。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const LEAD := 1.2      ## 手上空下来等这么久再问
const REST := 6.0      ## 刚关上一张牌：静这么久再问，别关一张又来一张（docs/PACE.md）
const CALL_SECS := 2.2 ## 头上那一声喊多久

var m: Node
var view: Dictionary = {}  ## 服务器给我看的那一份：{ask, answer, mine, theirs, list, max, past?}
var _lead := LEAD
var _done := ""            ## 答过的那一问：服务器回话之前别再弹
var _seen := false        ## 这一趟收到过头一份了
var _call := {}            ## 正喊着的那一声：{role, text, left}
var _layer: Shout


func _init(main: Node) -> void:
	m = main
	_layer = Shout.new(self)


## 喊的那一声画在哪一层（main.gd 挂在 HUD 上）
func layer() -> Control:
	return _layer


func reset() -> void:
	view = {}
	_seen = false
	_done = ""
	_call = {}
	rename()


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


## 点了头的外号；还没点头的，从前叫惯的那个由服务器写在 st 里，这儿只认 ok
static func _settled(x: Variant) -> String:
	return str(_dict(x).get("n", "")) if str(_dict(x).get("st", "")) == "ok" else ""


## 我管 TA 叫什么（没有外号就是本名）
func theirs_name() -> String:
	return _settled(view.get("mine"))


## TA 管我叫什么；没起过是空的
func my_nick() -> String:
	return _settled(view.get("theirs"))


## 屏上叫 TA 的那个名字：一辈子里用外号，投胎那页和走完以后用本名
func rename() -> void:
	m.names = m.real_names.duplicate()
	var n := theirs_name()
	if n != "" and str(_dict(m.life).get("phase", "")) == "life" and m.names.has(m._other()):
		m.names[m._other()] = n


func on_msg(data: Dictionary) -> void:
	var was := theirs_name()
	view = _dict(data.get("view"))
	_done = ""
	rename()
	if m.world == null or m.offline_preview:
		return
	if not _seen:
		_seen = true  # 刚连上来，头一份：早就叫着了，不报
		return
	if theirs_name() != "" and theirs_name() != was:
		m._toast("%s认了。往后就叫「%s」" % [str(m.real_names.get(m._other(), "TA")), theirs_name()])
		m.juice.cue("bell_duet", 0.0, 1.1)


## 这会儿该问我哪一样：answer 点头 / new / redo / still；没有是空的
func owed() -> String:
	if bool(view.get("answer", false)):
		return "answer"
	return str(view.ask) if view.get("ask") != null else ""


func _process(delta: float) -> void:
	if not _call.is_empty():
		_call.left -= delta
		if float(_call.left) <= 0.0:
			_call = {}
		_layer.queue_redraw()
	if view.is_empty() or m.world == null or m.offline_preview or not m.hud.visible or m.after.on:
		return
	var what := owed()
	if what == "" or what + str(view.get("theirs")) == _done:
		_lead = LEAD
		return
	if m.focus._covered() or m.hobby.on() or m.drama.on or m.last_world.get("event") is Dictionary or not m._held_event.is_empty() or m.backs.busy():
		_lead = maxf(_lead, REST)  # 岁数停着做爱好的时候也不问：别拿卡盖住人
		return
	_lead -= delta
	if _lead > 0.0:
		return
	_lead = LEAD
	if what == "answer":
		answer()
	else:
		ask(what)


func _say(body: Dictionary) -> void:
	_done = owed() + str(view.get("theirs"))
	m.net.nick(body)


# ---------- 起一个 ----------

func ask(what: String) -> void:
	var ta := str(m.real_names.get(m._other(), "TA"))
	var color := P.role_color(m._other())
	var now := str(_dict(view.get("mine")).get("n", ""))
	m._open_modal(m.MODAL_WIDE, false)
	var body: Container = m.modal_body
	var head: String = {"new": "给%s起个外号" % ta, "redo": "%s不许你叫「%s」" % [ta, now], "still": "还叫 TA「%s」吗" % now}[what]
	var sub: String = {"new": "叫上了就是一辈子。TA 能顶回来一次。", "redo": "再起一个。这回 TA 说什么也得认。", "still": "叫了这么些年了。要是换一个，TA 还能顶回来一次。"}[what]
	Kit.title(body, head, P.FS_TITLE, color)
	Kit.label(body, sub, P.FS_LABEL, P.INK_MID)
	var edit := LineEdit.new()
	edit.name = "NickEdit"
	edit.placeholder_text = "自己起，最多%s个字" % ["", "一", "两", "三", "四", "五", "六"][clampi(int(view.get("max", 4)), 1, 6)]
	edit.max_length = int(view.get("max", 4))
	edit.context_menu_enabled = false
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.add_theme_font_override("font", P.hand())
	edit.add_theme_font_size_override("font_size", P.FS_HERO)
	edit.custom_minimum_size.y = 108.0
	var grid := GridContainer.new()
	grid.name = "Nicks"
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 12)
	for n: Variant in view.get("list", []):
		if str(n) == now:
			continue
		var b := Kit.button(grid, str(n), func() -> void:
			edit.text = str(n)
			edit.text_changed.emit(edit.text))
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", P.FS_BODY)
	body.add_child(edit)
	body.add_child(grid)
	if str(view.get("past", "")) != "":
		m._button(body, "上辈子叫 TA「%s」，还这么叫" % str(view.past), func() -> void:
			edit.text = str(view.past)
			edit.text_changed.emit(edit.text)
			edit.text_submitted.emit(edit.text))
	var still := what == "still"  # 问还叫不叫的那回：没动就是还这么叫，写了新的才是换
	var go: Button = m._primary(body, "还这么叫" if still else "就叫这个", func() -> void:
		var n := edit.text.strip_edges()
		if n == "" or n == now:
			if still:
				_say({"n": null})
				m._close_modal()
			return
		_say({"n": n})
		m._close_modal()
		if what != "redo":
			m._toast("喊了一声「%s」，看 TA 认不认" % n))
	go.disabled = not still
	edit.text_changed.connect(func(t: String) -> void:
		var same := t.strip_edges() == "" or t.strip_edges() == now
		go.disabled = same and not still
		if still:
			go.text = "还这么叫" if same else "就叫这个")
	edit.text_submitted.connect(func(_t: String) -> void:
		if not go.disabled:
			go.pressed.emit())
	if not still:
		m._quiet(body, "算了，还叫本名" if what == "redo" else "先叫着本名", func() -> void:
			_say({"n": null})
			m._close_modal())
	m.juice.cue("pass", -8.0)


# ---------- TA 给我起了一个 ----------

func answer() -> void:
	var x := _dict(view.get("theirs"))
	var ta: String = str(m.names.get(m._other(), "TA"))
	m._open_modal(m.MODAL_WIDTH, false)
	m._stand([[m._other(), "wave"]])
	var body: Container = m.modal_body
	Kit.label(body, "%s冲你喊了一声" % ta, P.FS_BODY, P.INK_MID)
	Kit.title(body, "「%s」" % str(x.get("n", "")), P.FS_HERO + 20, P.role_color(m._other()))
	Kit.label(body, "顶回去过一回了，这个得认。" if x.get("last", false) else "认了，往后一辈子 TA 都这么叫你。", P.FS_LABEL, P.INK_MID)
	m._primary(body, "认了" if x.get("last", false) else "行吧", func() -> void:
		_say({"yes": true})
		m.juice.cue("stamp", -4.0)
		m._close_modal())
	if not x.get("last", false):
		m._button(body, "不许叫", func() -> void:
			_say({"yes": false})
			m.juice.cue("miss", -6.0)
			m._close_modal())
	m.juice.cue("bell_duet", -2.0, 1.2)


# ---------- 喊一声 ----------

## TA 冲我招手（gesture_tray.gd）：TA 头上冒出 TA 给我起的那个；我冲 TA 招手，冒我给 TA 起的
func call_out(role: String) -> void:
	var n := my_nick() if role == m._other() else theirs_name()
	if n != "":
		_call = {"role": role, "text": n + "！", "left": CALL_SECS}


## 电脑那一位开口：三句里有一句先喊外号
func with_name(text: String, n: int) -> String:
	var nick := my_nick()
	return text if nick == "" or n % 3 != 0 or text.begins_with(nick) else "%s，%s" % [nick, text]


## 头上那一声
class Shout extends Control:
	const P := preload("res://scripts/ui/palette.gd")
	const Kit := preload("res://scripts/ui/kit.gd")
	var u: Node

	func _init(p: Node) -> void:
		u = p
		name = "NickShout"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if u._call.is_empty() or u.m.world == null or u.m.focus._covered():
			return
		var b = u.m.world.actors.get(u._call.role)
		if b == null or not b.visible:
			return
		var on := clampf((CALL_SECS - float(u._call.left)) / 0.16, 0.0, 1.0)
		var off := clampf(float(u._call.left) / 0.25, 0.0, 1.0)
		var xf: Transform2D = u.m.world.get_canvas_transform()
		var h: float = b._height() * (b.BODY_3D_K if b.body_3d else 1.0)
		var top: Vector2 = xf * (b.position + Vector2(b.fig_dx, -h - 40.0))
		var f := P.hand()
		var w := f.get_string_size(u._call.text, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_H).x + 48.0
		var at := Vector2(clampf(top.x, w / 2.0 + 20.0, size.x - w / 2.0 - 20.0), maxf(top.y - 40.0, 210.0))
		draw_set_transform(at, -0.05, Vector2.ONE * lerpf(0.5, 1.0, on))
		modulate.a = off
		Kit.draw_sheet(self, Rect2(-w / 2.0, -36.0, w, 68.0), P.role_color(u._call.role), 5.0)
		draw_string(f, Vector2(-w / 2.0 + 24.0, 14.0), u._call.text, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_H, P.INK)
		draw_set_transform(Vector2.ZERO)
