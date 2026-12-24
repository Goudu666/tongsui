extends Control
## 人走了以后。两件事：
##   离世那一页：整屏一张纸，走的那个人站在上头挥手（page()，和年代卡一条队，main.gd 的 _pump_era 等弹窗都关了才弹）；
##   我先走、TA 还在的那几年：镜头跟着 TA，我自己的牌子、按钮、卡片都收起来，屏幕底下一条字幕说 TA 的日子。
## 一个人过的时候，那几年服务器放得快（server/src/room.ts 的 roomSpeed）；两个人联机时 TA 照常过，我在旁边看着。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const DramaUi := preload("res://scripts/ui/drama_ui.gd")
const LifeTime := preload("res://scripts/ui/life_time.gd")
const HOLD := 6.5        ## 一句字幕留几秒
const FADE := 0.5
const HEIGHT := 112.0
const BOTTOM := 28.0
const WIDTH := 1180.0

var m: Node
var on := false          ## 正看着 TA 过
var _queue: Array = []   ## 排着的几句
var _line := ""
var _t := 0.0
var _paused := false     ## 字幕上正挂着「日子停着」
var _memory := 0         ## 接下来想起第几段共同回忆


func _init(main: Node) -> void:
	m = main
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func reset() -> void:
	on = false
	visible = false
	_queue.clear()
	_line = ""
	_paused = false
	_t = 0.0
	_memory = 0


## 这条讣告说的是谁。老服务器不带 gone，拿名字对
static func who(e: Dictionary, names: Dictionary) -> String:
	var r := str(e.get("gone", ""))
	if r == "qing" or r == "mei":
		return r
	for k in ["qing", "mei"]:
		if str(e.get("text", "")).begins_with(str(names.get(k, "？"))):
			return k
	return ""


## 我不在了、TA 还在：快照里的 persons 说了算
static func watching(life: Dictionary, me: String) -> bool:
	var persons: Variant = life.get("persons")
	if str(life.get("phase", "")) != "life" or not persons is Dictionary:
		return false
	var mine: Variant = persons.get(me)
	var theirs: Variant = persons.get("mei" if me == "qing" else "qing")
	return mine is Dictionary and theirs is Dictionary and mine.get("alive") == false and theirs.get("alive") != false


## 离世那一页上的字（Fx.era_cards 的写法）。season 是右边那个人穿哪个季节的衣服，和街上一样
static func page(role: String, me: String, age: int, life: Dictionary, names: Dictionary, content: Dictionary, season := "", words: Array = []) -> Array:
	var other := "mei" if me == "qing" else "qing"
	var out: Array = [["@people", 0, [{"role": role, "stage": "old", "season": season, "pose": "farewell", "side": 1, "at": 0.77, "big": 1.12}]]]
	var born := LifeTime.born_year(life, content)
	if born > 0:
		out.append(["%d 到 %d" % [born, born + age], 38, P.INK_MID])
	out.append([str(names.get(role, "TA")), 132, P.role_color(role)])
	out.append(["在 %d 岁那年离开了。" % age, 46, P.INK])
	out.append(["@rule", 0, P.role_color(role)])
	# TA 三岁那年做的那件事（content/drama.yaml 的 death）。有这一句，就不再报最后那段回忆叫什么
	for w in words:
		out.append([str(w.t), 40, P.INK])
	var kept := shared(life)
	if words.is_empty() and not kept.is_empty():
		out.append(["你们最后记下的一段，叫「%s」。" % kept[0], 34, P.INK_MID])
	if role == me:
		out.append(["%s还有几年。你在旁边看着。" % str(names.get(other, "TA")), 34, P.INK])
		out.append(["@cap", 0, "点一下，看 TA 往后的日子"])
	else:
		out.append(["往后的日子，你一个人过。", 34, P.INK])
	return out


## 还记得清的共同回忆，新的在前
static func shared(life: Dictionary) -> Array:
	var out: Array = []
	var list: Variant = life.get("memories")
	for e in (list if list is Array else []):
		if e is Dictionary and int(e.get("vivid", 1)) > 0 and str(e.get("title", "")) != "" and not out.has(str(e.title)):
			out.push_front(str(e.title))
	return out


## 开始看着 TA 过（离世那一页揭开以后、或者一进来我就已经不在了）
func begin() -> void:
	if on:
		return
	on = true
	visible = true
	m._held_logs.clear()
	m._held_event = {}
	if m.modal.visible:
		m._close_modal()
	say("往后的日子，%s一个人过。" % _their_name())


func say(text: String) -> void:
	if text != "" and text != _line and not _queue.has(text):
		_queue.append(text)
		if _queue.size() > 3:
			_queue.pop_front()


## 看着的时候来的长卷条目：都不弹卡，挑几样写成字幕
func on_entry(e: Dictionary) -> void:
	# TA 独自过的那一件，我在旁边看见的（content/drama.yaml 的 watch）：插到最前头说
	var seen := DramaUi.lines_for(e, str(m.my_role))
	seen.reverse()  # 一句一句往最前头插，先说的后插
	for w in seen:
		_queue.push_front(str(w.t))
	match str(e.get("kind", "")):
		"day":
			say(str(e.get("text", "")))
		"wish":
			var w: Variant = e.get("wish")
			if w is Dictionary and str(w.get("role", "")) != str(m.my_role) and str(w.get("id", "")) != "":
				say("%s了了一桩心愿：%s。" % [_their_name(), str(w.get("title", ""))])
		"era":
			say(str(e.get("text", "")))
		"sealed":
			# 小时候写给 TA 的那张，TA 一个人拆开了
			var x: Variant = e.get("sealed")
			if x is Dictionary and str(x.get("from", "")) == str(m.my_role) and str(x.get("text", "")) != "":
				say("%s拆开了你写的那张：「%s」" % [_their_name(), str(x.text)])


func _their_name() -> String:
	return str(m.names.get("mei" if str(m.my_role) == "qing" else "qing", "TA"))


func _process(delta: float) -> void:
	if not on:
		return
	visible = m.world != null and str(m._gone) == "" and not m.fx.is_busy() and not m.modal.visible
	if not visible:
		return
	_t += delta
	# TA 也不在：服务器让日子停着（server/src/wait.ts 的 waitRuns），这句一直挂着，等 TA 回来
	if m.waits.still():
		_line = "%s这会儿不在。日子停着，等 TA 回来接着过。" % _their_name()
		_t = clampf(_t, FADE, HOLD)
		_paused = true
		queue_redraw()
		return
	if _paused:
		_paused = false
		_line = ""
	if _line == "" or _t > HOLD + FADE:
		_t = 0.0
		if _queue.is_empty():
			_remember()
		_line = "" if _queue.is_empty() else str(_queue.pop_front())
	queue_redraw()


## 没新鲜事的时候，TA 想起你们的哪一段。想过一遍就不想了，别来回念
func _remember() -> void:
	var kept := shared(m.life)
	if _memory < kept.size():
		_queue.append("%s又想起「%s」。" % [_their_name(), kept[_memory]])
		_memory += 1


func _draw() -> void:
	if not on or _line == "":  # 想不出话的时候纸也收走，只剩 TA 在走
		return
	var w := minf(WIDTH, size.x - 120.0)
	var r := Rect2(((size.x - w) / 2.0), size.y - BOTTOM - HEIGHT, w, HEIGHT).abs()
	var color := P.role_color("mei" if str(m.my_role) == "qing" else "qing")
	Kit.draw_sheet(self, r, color)
	Paper.tape(self, Vector2(r.get_center().x, r.position.y + 1.0))
	var age := int(LifeTime.at(int(m.life.get("turn", 0))).age)
	Kit.text(self, r.position + Vector2(40, 40), "%s · %d 岁那几年" % [_their_name(), age], P.FS_CAPTION, color)
	var a := clampf(minf(_t / FADE, (HOLD + FADE - _t) / FADE), 0.0, 1.0)
	Kit.text(self, r.position + Vector2(40, 86), _line, 36, Color(P.INK, a), false, w - 80.0, P.serif())
