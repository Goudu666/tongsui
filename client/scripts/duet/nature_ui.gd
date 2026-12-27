extends Node
## 「性子」在手上的那一半（docs/NATURE.md）：到了那几个岁数，说一句 TA 是个什么样的人；两个人都说了，翻开跟这些年真选过的比。
## 规则在服务端（server/src/nature.ts、room_nature.ts）。main.gd 在这几处调进来：_on_snapshot → on_life；net.nature_changed → on_nature；_leave_world → reset。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Page := preload("res://scripts/duet/nature_page.gd")
const LEAD := 1.4  ## 手上空下来等这么久再问，别糊脸
const REST := 6.0      ## 刚关上一张牌：静这么久再问，别关一张又来一张（docs/PACE.md）

var m: Node
var list: Array = []      ## 服务器给我看的那一份：[{ at, age, mine, ta, open }]
var _opened := {}         ## 翻开看过的那几回（at）
var _asked := {}          ## 这一趟问过、先没说的那几回
var _lead := LEAD
var _waiting: Label = null  ## 说完了还在等 TA：卡上那行字


func _init(main: Node) -> void:
	m = main


func reset() -> void:
	list = []
	_opened = {}
	_asked = {}
	_waiting = null


static func _list(v: Variant) -> Array:
	return v if v is Array else []


static func word(content: Dictionary, id: String) -> Dictionary:
	for d: Dictionary in _list(content.get("nature", {}).get("list")):
		if str(d.id) == id:
			return d
	return {}


## 选的那一项写着哪样性子，结果卡上写一个词
func of_choice(ev: Dictionary, option: Variant) -> String:
	for o: Dictionary in _list(ev.get("options")):
		if str(o.get("id", "")) == str(option) and not _list(o.get("tags")).is_empty():
			return str(word(m.content, str(o.tags[0])).get("name", ""))
	return ""


func their_name() -> String:
	return str(m.names.get(m._other(), "TA"))


## 快照：连上来、每过一天都有一份。早翻开过的不再翻
func on_life(life: Dictionary) -> void:
	var fresh := list.is_empty()
	list = _list(life.get("said"))
	if fresh:
		for x: Dictionary in list:
			if x.get("open") != null:
				_opened[int(x.at)] = true


func on_nature(data: Dictionary) -> void:
	list = _list(data.get("list"))
	if m.life is Dictionary:
		m.life["said"] = list
	if _waiting != null and is_instance_valid(_waiting) and not to_open().is_empty():
		m._close_modal()
		_lead = 0.0


## 该我说的那一回；没有是空的
func owed() -> Dictionary:
	var x: Dictionary = list[-1] if not list.is_empty() else {}
	return x if not x.is_empty() and x.get("mine") == null and not _asked.has(int(x.at)) else {}


## 两个人都说了、还没翻开看的那一回
func to_open() -> Dictionary:
	for x: Dictionary in list:
		if x.get("open") is Dictionary and not _opened.has(int(x.at)):
			return x
	return {}


func _process(delta: float) -> void:
	if list.is_empty() or m.world == null or m.offline_preview or not m.hud.visible or m.after.on:
		return
	if m.focus._covered() or m.hobby.on() or m.drama.on or m.last_world.get("event") is Dictionary or not m._held_event.is_empty() or m.keeps.busy():
		_lead = maxf(_lead, REST) if _lead > 0.0 else 0.0  # 两个人都说了，当场翻开，不等。岁数停着做爱好的时候不拿卡盖住人，接着过了再问
		return
	if to_open().is_empty() and owed().is_empty():
		_lead = LEAD
		return
	_lead -= delta
	if _lead > 0.0:
		return
	_lead = LEAD
	if not to_open().is_empty():
		open_truth(to_open())
	else:
		ask(owed())


func ask(x: Dictionary) -> void:
	_asked[int(x.at)] = true
	m._open_modal(m.MODAL_WIDE, false)
	Page.ask(m.modal_body, m.content, str(m.my_role), their_name(), bool(x.get("ta", false)), func(id: String) -> void:
		m.net.say_nature(int(x.at), id)
		_said(id))
	m._quiet(m.modal_body, "一时说不上来", m._close_modal)
	m.juice.cue("pass", -8.0)


## 说完了：TA 还没说就留一行字等着，合上也行
func _said(id: String) -> void:
	m._open_modal(m.MODAL_WIDTH, true)
	Kit.title(m.modal_body, "你说%s%s" % [their_name(), str(word(m.content, id).get("name", ""))], P.FS_TITLE, P.role_color(m._other()))
	_waiting = Kit.label(m.modal_body, "等%s也说完，就翻开。" % their_name(), P.FS_BODY, P.INK_MID)
	m._primary(m.modal_body, "先过日子", m._close_modal)


func open_truth(x: Dictionary) -> void:
	_opened[int(x.at)] = true
	m._open_modal(m.MODAL_WIDE, false)
	m._keep_result(true)
	Page.truth(m.modal_body, m.content, str(m.my_role), str(m.names.get(m.my_role, "")), their_name(), x.open)
	m._primary(m.modal_body, "知道了", m._close_modal)
	var right: bool = str(x.open.you.said) == str(x.open.you.is)
	m.juice.cue("resonance" if right else "pass", -4.0)
