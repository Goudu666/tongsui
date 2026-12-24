extends RefCounted
## 两个人的日子里谁等谁（规则在 server/src/wait.ts，说明在 docs/TECH.md「两个人过一辈子」）。三件事：
##   在等谁、还有几秒影子替他定：等的那一边写在「等 TA」的卡和按钮底下，被等的那一边到最后一分钟提一句；
##   「你不在的时候」：回来头一眼，几天里影子替我定了什么、出了什么事（main.gd 的快照带着 away）；
##   只有走了的那个人在看时日子停着（ui/after_me.gd 的字幕问 still()）。
## 挂在 main.gd 里，和 duet_ui.gd 一样只拿着主场景。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")

const SAY_AT := [60, 20]     ## 被等的那一边，剩这么多秒时各提一句
const MOST := 6              ## 「你不在的时候」最多摆几件，多的说一声在长卷里
const HEAVY := {"death": 0, "milestone": 1, "solo": 2, "wish": 3, "home": 4, "mirror": 5}  ## 摆不下时先留谁

var m: Node
var _away: Dictionary = {}   ## 还没给人看的那份
var _said := ""              ## 这一回等已经提过哪一句


func _init(main: Node) -> void:
	m = main


# ----------------------------------------------------------------------
# 在等谁
# ----------------------------------------------------------------------

func hold() -> Dictionary:
	var h: Variant = m.last_world.get("hold")
	return h if h is Dictionary else {}


## 日子停着：走了的是我，TA 不在
func still() -> bool:
	return m.last_world.get("still") == true


static func span(sec: int) -> String:
	return "%d 秒" % sec if sec < 60 else "%d 分 %02d 秒" % [sec / 60, sec % 60]


## 等 TA 的卡底下那一行。TA 在、时间还多，就只说在想，不催
static func partner_line(h: Dictionary, chosen: bool) -> String:
	if chosen:
		return "TA 已经选好了"
	if h.is_empty() or h.get("slot") == true:
		return "TA 还在想……"
	var sec := int(h.get("sec", 0))
	if h.get("away") == true:
		return "TA 走开了。再等 %s，影子替 TA 选" % span(sec)
	return "TA 还在想…… 再等 %s，影子替 TA 选" % span(sec) if sec <= SAY_AT[0] else "TA 还在想……"


## 我定了、在等 TA，最后一分钟写出还有几秒：接在「等 TA 定这一段」「这一段：念书」后头。没在数就是空串
func slot_tail() -> String:
	var h := hold()
	if h.get("slot") == true and str(h.get("role", "")) != str(m.my_role) and int(h.get("sec", 99)) <= SAY_AT[0]:
		return " · 再等 %s" % span(int(h.sec))
	return ""


func slot_wait_text() -> String:
	return "等 TA 定这一段" + slot_tail()


## TA 定了、在等我：最后一分钟写出还有几秒。没在数就是空串
func slot_mine_text() -> String:
	var h := hold()
	if h.get("slot") == true and str(h.get("role", "")) == str(m.my_role) and int(h.get("sec", 99)) <= SAY_AT[0]:
		return "TA 在等你 · %s" % span(int(h.sec))  # 按钮窄，写不下「影子替你定」
	return ""


func on_world(_data: Dictionary) -> void:
	if m.sealed.mode != "":
		return  # 正写着字、拆着信：日子停着等，别在这会儿催
	var h := hold()
	if h.is_empty() or str(h.get("role", "")) != str(m.my_role):
		_said = ""
		return
	var sec := int(h.get("sec", 0))
	var step := -1
	for i in SAY_AT.size():
		if sec <= SAY_AT[i]:
			step = i
	if step < 0:
		_said = ""
		return
	var key := "%s:%d" % [h.get("slot"), step]
	if key == _said:
		return
	_said = key
	# 按钮上已经写着还有几秒；卡开着看不见按钮，或者是一件事，才用提示条说
	if h.get("slot") == true and not m.modal.visible:
		return
	m._toast("TA 在等你。再过 %s，影子替你%s" % [span(sec), "定这一段" if h.get("slot") == true else "选"])
	if m.tandem != null:
		m.tandem.buzz(40)


# ----------------------------------------------------------------------
# 你不在的时候
# ----------------------------------------------------------------------

## 快照进来（main.gd）：带着 away 就记下，这会儿有别的卡挡着就等它关了
func on_snapshot(data: Dictionary) -> void:
	var a: Variant = data.get("away")
	if a is Dictionary:
		_away = a
	check()


## 有没说的就说，说了返回 true。排在「回话」前头（duet_ui.gd 的 check_owed）：先知道过了什么，再答当时会怎么选
func check() -> bool:
	if _away.is_empty() or m.world == null or m.modal.visible or m.after.on or str(m.life.get("phase", "")) != "life":
		return false
	var a := _away
	_away = {}
	var rows := rows_of(m.life, a, str(m.my_role), m.events_by_id, m.names)
	var asks: int = m.duet.owed_list().size()
	if int(a.get("days", 0)) <= 0 and rows.list.is_empty():
		return false
	_show(a, rows, asks)
	return true


## 不在的那几天里，和我有关的几件：{ list: [{ when, title, text, by_shadow }], more }。
## 还欠着回话的那几件不写影子选了什么（问的时候才好凭自己答）
static func rows_of(life: Dictionary, away: Dictionary, me: String, events: Dictionary, names: Dictionary) -> Dictionary:
	var log: Array = life.log if life.get("log") is Array else []
	var skip := maxi(0, int(away.get("log", 0)) - (int(life.get("logTotal", log.size())) - log.size()))
	var owed := {}
	var d: Variant = life.get("duet")
	if d is Dictionary and d.get("owed") is Dictionary:
		for o in d.owed.get(me, []):
			owed["%d:%s" % [int(o.turn), str(o.eventId)]] = true
	var all: Array = []
	for i in range(skip, log.size()):
		var e: Variant = log[i]
		if not e is Dictionary:
			continue
		var row := _row(e, me, events, names, owed)
		if not row.is_empty():
			row["at"] = i
			all.append(row)
	var keep := all.duplicate()
	keep.sort_custom(func(a, b): return a.heavy < b.heavy if a.heavy != b.heavy else a.at > b.at)
	keep = keep.slice(0, MOST)
	keep.sort_custom(func(a, b): return a.at < b.at)
	return {"list": keep, "more": all.size() - keep.size()}


static func _row(e: Dictionary, me: String, events: Dictionary, names: Dictionary, owed: Dictionary) -> Dictionary:
	var kind := str(e.get("kind", ""))
	if not HEAVY.has(kind):
		return {}
	var out := {"when": str(e.get("label", "")), "title": "", "text": str(e.get("text", "")), "by_shadow": false, "heavy": int(HEAVY[kind])}
	match kind:
		"death":
			out.title = "%s走了" % str(names.get(str(e.get("gone", "")), "TA")) if str(e.get("gone", "")) != "" else "有人走了"
			return out
		"home":
			out.title = "家里添了东西"
			return out if out.text != "" else {}
		"wish":
			var w: Variant = e.get("wish")
			if not w is Dictionary or str(w.get("role", "")) != me or str(w.get("title", "")) == "":
				return {}
			out.title = "心愿：%s" % str(w.title)
			return out
	var ids: Variant = e.get("events")
	var id := str(ids.get(me, "")) if ids is Dictionary and ids.get(me) != null else ""
	if id == "" or owed.has("%d:%s" % [int(e.get("turn", -1)), id]):
		return {}
	var ev: Dictionary = events.get(id, {})
	out.title = str(ev.get("title", ""))
	var picks: Variant = e.get("choices")
	var pick := str(picks.get(me, "")) if picks is Dictionary and picks.get(me) != null else ""
	for o in ev.get("options", []):
		if str(o.id) == pick:
			out.text = str(o.text)
	out.by_shadow = e.get("shadow") is Array and me in e.shadow
	return out if out.title != "" else {}


func _show(a: Dictionary, rows: Dictionary, asks: int) -> void:
	var box: VBoxContainer = m.modal_body
	m._open_modal(m.MODAL_WIDTH + 120.0)
	m._keep_result()  # 没关之前新来的事先压着
	var color := P.role_color(str(m.my_role))
	Kit.chip(box, "你不在的时候", color)
	var days := int(a.get("days", 0))
	var shadow: bool = rows.list.any(func(r): return r.by_shadow)
	m._label(box, "过了 %d 个日子，你的影子替你过着。" % days if days > 0 else ("日子没走远，这件事影子替你定了。" if shadow else "日子没走远，有件事你还没听说。"), 44)
	if not rows.list.is_empty():
		Kit.rule(box)
	for r in rows.list:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 24)
		box.add_child(line)
		var when: Label = m._label(line, str(r.when), P.FS_LABEL, P.INK_SOFT)
		when.custom_minimum_size.x = 210.0
		when.size_flags_horizontal = Control.SIZE_FILL
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(col)
		m._label(col, str(r.title), 36)
		m._label(col, ("影子替你选了：%s" if r.by_shadow else "%s") % str(r.text), P.FS_LABEL, color if r.by_shadow else P.INK_SOFT)
	var tail: Array[String] = []
	if int(rows.more) > 0:
		tail.append("还有 %d 件，都记在长卷里。" % int(rows.more))
	if asks > 0:
		tail.append("有 %d 件事，TA 想听你自己说。" % asks)
	if not tail.is_empty():
		m._label(box, " ".join(tail), P.FS_LABEL, P.INK_SOFT)
	m._gap(box, 4)
	m._primary(box, "接着过", m._close_modal)
