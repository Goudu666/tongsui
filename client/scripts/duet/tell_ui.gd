extends "res://scripts/ui/drama_ui.gd"
## 亲口告诉 TA（docs/TELL.md）：放榜那几道关，结果先只有自己看得见。挑一样怎么说，走过去；TA 看见你走过来是什么样子，挑一样怎么接；接了，纸才在 TA 那儿打开。
## 规则在服务端（server/src/tell.ts、room_tell.ts），那边发来的是「我看得见的那一份」（view），这里照着演：
##   mine  看自己那张卡，底下挑怎么说（ui/event_cards.gd 摆卡，ask_row 摆那几样）
##   tell  我走过去说了，等 TA 开口
##   come  TA 走过来了，我挑怎么接
##   wait  我这头没事了，TA 手里还攥着一张
##   open  接了：两块屏幕上是同一句话，接的人眼前那张纸打开
## 黑边、压暗、出字、没有 3D 时的两张人像都接着重场戏的用（drama_ui.gd）。
## main.gd 调进来的：_on_snapshot → on_life；net.tell_changed → on_tell；_open_modal / _close_modal → stop；_leave_world → reset。event_cards.gd：show_result 碰到压着的那一条 → begin。

const TellPaper := preload("res://scripts/duet/tell_paper.gd")

const WALK := {"run": 3.4, "plain": 1.15, "straight": 1.5, "guess": 1.5}   ## 走过来多快（米/秒）
const FACE := {"run": "glad", "plain": "worry", "straight": "", "guess": "hear"}  ## 站到跟前什么神气
const POSED := {"run": "glad", "plain": "worry", "straight": "still", "guess": "hear"}  ## 没有 3D 的时候，人像怎么站
## 接了以后，接的人什么神气 [过了, 没过]
const TOOK := {"hug": ["warm", "warm"], "jump": ["win", "warm"], "knew": ["good", "warm"], "sit": ["relief", "warm"], "beside": ["good", "warm"], "soda": ["bad", "warm"],
	"quiet": ["good", "so"], "go": ["glad", "so"], "stare": ["yes", "so"], "pass": ["yes", "so"], "fail": ["miss", "warm"], "food": ["good", "warm"], "grab": ["yes", "warm"]}
const LEAST := 1.0        ## 一句话至少留这么久才点得过去
const AFTER := 0.7        ## 站定了以后隔多久切到脸上、摆出怎么接

var view := {}
var step := ""
var knows := false        ## 这台服务器认不认这一套
var _entry := {}          ## 压着的那一条（只有我自己的结果）
var _full := {}           ## 都说完了，那一条的全文
var _seen := {}           ## 看过打开的那几张（谁的）
var _said := ""           ## 眼前这句
var _more := ""           ## 上头一行小字
var _row: HBoxContainer
var _paper: Control
var _near := false        ## 两个人已经站在一块儿了：后开口的不用再走一趟
var _due := -1.0          ## 站定以后还差几秒切到脸上
var _then_shot := Callable()
var _can_go := false      ## 这一步点一下就过
var _dots := 0.0


func _init(main: Node) -> void:
	super(main)
	_skip.visible = false
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 22)
	add_child(_row)


func reset() -> void:
	stop()
	view = {}
	_entry = {}
	_full = {}
	_seen = {}
	step = ""


## 顶上那条纸带、点开那一页：到了放榜这天，TA 的分先不写
func hides(their_goal: Variant) -> bool:
	return knows and their_goal is Dictionary and int(their_goal.get("turns", 1)) <= 0 and str(their_goal.get("id", "")) in m.content.get("tell", {}).get("gates", [])


func their() -> String:
	return str(m.names.get(m._other(), "TA"))


# ---------------------------------------------------------------- 服务器发来的 ----

## 快照：这台服务器认不认这一套（有没有 tell 这一栏），认就说一声我也懂。正压着的（断线回来）接着演
func on_life(life: Dictionary) -> void:
	knows = life.has("tell") and not m.offline_preview
	if not knows:
		return
	if str(life.get("phase", "")) == "life":
		m.net.tell({"hi": true})
	var v: Variant = life.tell
	if v is Dictionary:
		if view.is_empty() or int(view.get("turn", -1)) != int(v.get("turn", 0)):
			_seen = {}
			for r: String in v.get("told", {}):
				_seen[r] = true     # 我不在的时候打开的那张，回头在揭晓卡上看
		view = v
		if _entry.is_empty():
			var log: Array = life.log if life.get("log") is Array else []
			if not log.is_empty() and log[-1].get("hush") == true:
				begin.call_deferred(log[-1])
	elif not view.is_empty() and _full.is_empty():
		# 说到一半服务器重开了：不压着了，那一条直接摆出来
		var at := int(view.get("turn", -1))
		for e: Dictionary in (life.log if life.get("log") is Array else []):
			if str(e.get("kind", "")) == "milestone" and int(e.get("turn", -2)) == at:
				_full = e
		_go.call_deferred()


func on_tell(data: Dictionary) -> void:
	if data.get("tell") is Dictionary:
		view = data.tell
	elif data.get("done") is Dictionary:
		_full = data.done
	_go()


## 压着的那一条轮到我看了（event_cards.gd 的 show_result）
func begin(e: Dictionary) -> void:
	if not _entry.is_empty():
		return
	_entry = e
	if (e.get("results", {}) as Dictionary).get(m.my_role) == null and step == "":
		m._toast("%s手里攥着一张纸，好像有话说。" % their())
	_go()


## 往下走到该在的那一步
func _go() -> void:
	if _entry.is_empty() or step == "open" or m.drama.on:
		return
	var told: Dictionary = view.get("told", {})
	for r: String in [m._other(), m.my_role]:
		if told.has(r) and not _seen.has(r):
			_open_paper(r, told[r])
			return
	if not _full.is_empty():
		_finish()
		return
	var mine: Dictionary = view.mine if view.get("mine") is Dictionary else {}
	if not mine.is_empty() and mine.get("how") == null and not told.has(m.my_role):
		if step != "mine":
			step = "mine"
			m.cards.show_result_card(_entry.merged({"results": {m.my_role: _entry.results[m.my_role]}}, true))
	elif view.get("ta") is Dictionary:
		if step != "come":
			_come(view.ta)
	elif not mine.is_empty() and mine.get("how") != null and not told.has(m.my_role):
		if step != "tell":
			_tell(mine)
	elif bool(view.get("owes", false)) and step != "wait":
		_wait()


# ---------------------------------------------------------------- 一步一步 ----

## 自己那张卡底下：怎么跟 TA 说
func ask_row(box: Container) -> Array:
	var out: Array = []
	var far := bool(view.get("far", false))
	out.append(Kit.rule(box, Color(P.INK, 0.25)))
	out.append(Kit.label(box, ("%s还不知道。电话怎么打？" if far else "%s还不知道。怎么跟 TA 说？") % their(), P.FS_BODY, P.role_color(m._other())))
	var mine: Dictionary = view.mine if view.get("mine") is Dictionary else {}
	var hows: Array = mine.get("hows", [])
	var grid: GridContainer = m._options(box, hows.size())
	for h: Dictionary in hows:
		var b: Button = m._option(grid, str(h.text), _pick_how.bind(str(h.id)))
		b.set_meta("how", str(h.id))
	out.append(grid)
	return out


func _pick_how(id: String) -> void:
	if step != "mine":
		return
	m.net.tell({"how": id})
	m.juice.cue("pass", -6.0)
	for b: Button in m.modal_body.find_children("*", "Button", true, false):
		b.disabled = true


func _come(ta: Dictionary) -> void:
	step = "come"
	var how := str(ta.how)
	_scene(m._other(), how)
	_line(str(ta.see), str(ta.again) if ta.get("again") != null else "")
	_then_shot = func() -> void:
		_shot("close", "ta", {"ta": FACE.get(how, ""), "me": "hear"})
		for t: Dictionary in ta.takes:
			var b := Kit.button(_row, str(t.text), _take.bind(str(t.id)))
			Kit.make_option(b)
			b.set_meta("take", str(t.id))
			b.custom_minimum_size = Vector2(320, 84)
		_row.modulate.a = 0.0
		create_tween().tween_property(_row, "modulate:a", 1.0, 0.3)


func _take(id: String) -> void:
	if step != "come":
		return
	m.net.tell({"take": id})
	m.juice.cue("pass", -6.0)
	for b: Button in _row.get_children():
		b.disabled = true
		if str(b.get_meta("take")) != id:
			b.modulate.a = 0.25


func _tell(mine: Dictionary) -> void:
	step = "tell"
	var how := str(mine.how)
	_scene(m.my_role, how)
	_line(str(mine.see) if mine.get("see") != null else "", "")
	_dots = 0.0
	_then_shot = func() -> void: _shot("over", "ta", {"me": FACE.get(how, ""), "ta": "hear"})


func _wait() -> void:
	# 我没有自己的那张、TA 也还没走过来：先不占着屏幕，让人接着逛
	if not on:
		step = ""
		return
	step = "wait"
	_line("%s手里也攥着一张，还没说。" % their(), "")
	_shot("two", "", {"ta": "hear"})


## 接了（或者等不来人，纸自己打开）
func _open_paper(who: String, x: Dictionary) -> void:
	_seen[who] = true
	step = "open"
	var mine: bool = who == m.my_role
	if not on:
		_scene(who, str(x.how), false)
	_clear_row()
	_then_shot = Callable()
	_due = -1.0
	var ok := bool(x.ok)
	var take: Variant = x.get("take")
	_line(str(x.say), "")
	var res: Dictionary = x.result if x.get("result") is Dictionary else {}
	var ev: Dictionary = m.events_by_id.get(str(view.id), {})
	if take != null:
		var got: Array = TOOK.get(str(take), ["good", "so"])
		var feel := {"me" if mine else "ta": "win" if ok else "bad", "ta" if mine else "me": got[0 if ok else 1]}
		var put := {} if mine else {"put": [-0.36, 0.22]}
		if bool(view.get("far", false)):
			_shot("close", "me", {"me": feel.me})
		elif str(take) == "hug":
			_shot("tight" if mine else "two", "", {}, put, "hug")
		elif mine:
			_shot("low" if ok else "tight", "", feel)
		else:
			_shot("two", "", feel, put)
	if _live:
		m.cinema.cine.tell_slip("")
	if not mine:
		var has_line: bool = ev.get("options", []).any(func(o: Dictionary) -> bool: return o.has("min"))
		var audio: Node = m.get_node_or_null("Audio")
		_paper = TellPaper.new(str(m.names.get(who, "TA")), P.role_color(who), res, m.cards.option_text(str(view.id), x.get("choice")), has_line, audio.cue if audio != null else Callable())
		_paper.side = 1.0
		add_child(_paper)
		_paper.position = Vector2(size.x * (0.72 if _live else 0.5), size.y * 0.42) - _paper.size * 0.5
	m.juice.cue("page")
	_can_go = true


## 都说完了：重场戏的那几句（中考、高考）、两个人那句话，还有往后走哪条路，照旧一张卡
func _finish() -> void:
	var e := _full
	var was: bool = m._replaying
	step = ""
	_entry = {}
	_full = {}
	view = {}
	_seen = {}
	stop()
	m.modal.visible = false
	m._replaying = true
	m.cards.show_result(m.Near.say_all([e], m.life.get("abode"), m.events_by_id, m.my_role)[0])
	m._replaying = was
	if not m.modal.visible and not was:
		m._close_modal()


# ---------------------------------------------------------------- 台上 ----

## who 走到对面那个人跟前。已经站在一块儿了就不走
func _scene(who: String, how: String, walk := true) -> void:
	_clear_row()
	if on:
		_due = AFTER
		_slip_to(who, how)
		return
	m._open_modal()
	m._keep_result()
	_open = 0.0
	on = true
	m.modal_center.visible = false
	m.modal_back.visible = false
	_back.visible = true
	visible = true
	_after = -1.0
	var far := bool(view.get("far", false))
	_live = m.cinema.tell_open(who, far, float(WALK.get(how, 1.5)))
	if not _live:
		_stand("await", not far)
		m.modal_who.react(who, str(POSED.get(how, "hear")))
	elif not walk:
		m.cinema.cine.tell_shot("", "", {})
	_slip_to(who, how)
	_hush(true)
	m.hush_toast()
	_due = AFTER
	_hit.grab_focus.call_deferred()


func _slip_to(who: String, how: String) -> void:
	if _live and not bool(view.get("far", false)):
		# 举着跑过来的是一整张，直接说的叠成了小方块；绷着脸、让猜的，手里看不见
		m.cinema.cine.tell_slip(("me" if who == m.my_role else "ta") if how in ["run", "plain"] else "", how == "plain")


func _shot(kind: String, who: String, feel: Dictionary, more := {}, duet := "") -> void:
	if _live:
		m.cinema.cine.tell_shot(kind, who if not bool(view.get("far", false)) else "me", feel, more, duet)
	else:
		for k: String in feel:
			m.modal_who.react(m.my_role if k == "me" else m._other(), str(feel[k]) if str(feel[k]) != "" else "still")


func _line(text: String, small: String) -> void:
	_said = text
	_more = small
	_t = 0.0
	_can_go = false


func _clear_row() -> void:
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	if _paper != null and is_instance_valid(_paper):
		_paper.queue_free()
	_paper = null


## 收掉。别的卡盖上来的（断线回来重摆）也走这儿：下一回 _go 照 view 接着演
func stop() -> void:
	if not on:
		return
	super()
	_clear_row()
	_then_shot = Callable()
	_due = -1.0
	if step != "mine":
		step = ""


func tap() -> void:
	if not on or _t < GUARD:
		return
	if _t < _need():
		_t = _need()
	elif _can_go and _t > _need() + (LEAST if _paper == null else 0.4):
		_can_go = false
		step = ""
		_go()
		if on and step == "":     # TA 还没动静，先在这儿站着等
			_wait()


func _need() -> float:
	return (_said.length() + SOFT) / CPS + 0.3 + (1.9 if _paper != null else 0.0)


func _process(delta: float) -> void:
	if not on:
		return
	if not m.modal.visible:
		stop()
		return
	_t += delta
	_open += delta
	_dots += delta
	if _due >= 0.0 and not (_live and m.cinema.cine.walking_in()):
		_due -= delta
		if _due < 0.0 and _then_shot.is_valid():
			var f := _then_shot
			_then_shot = Callable()
			f.call()
	var sides := Kit.safe_sides(self)
	_hint.size = Vector2(320, 40)
	_hint.position = Vector2(size.x - sides.y - 48.0 - 320.0, size.y - BAR / 2.0 - 20.0)
	_hint.modulate.a = (0.75 + 0.25 * sin(_t * 3.0)) if _can_go and _t > _need() + LEAST else 0.0
	_row.size = Vector2(size.x - sides.x - sides.y - 80.0, 84.0)
	_row.position = Vector2(sides.x + 40.0, size.y - BAR + (BAR - 84.0) * 0.5 - 4.0)
	queue_redraw()
	_back.queue_redraw()


func _draw() -> void:
	if not on:
		return
	var bar := BAR * shut()
	draw_rect(Rect2(0, 0, size.x, bar), P.INK)
	draw_rect(Rect2(0, size.y - bar, size.x, bar), P.INK)
	_draw_shade(bar)
	var y := size.y - BAR - 58.0
	if _more != "":
		_draw_line(_more, y - 74.0, FS_LAST, 0.72, (_t - 1.2) * CPS)
	_draw_line(_said, y, FS_LINE, 1.0, (_t - 0.3 - (1.9 if _paper != null else 0.0)) * CPS)
	if step == "tell" and _t > _need() + 0.4:
		_draw_line("等%s开口%s" % [their(), "。".repeat(1 + int(_dots * 1.6) % 3)], size.y - bar * 0.5 + 12.0, FS_LAST, 0.6, 99.0)
	if bool(view.get("far", false)):
		_draw_wire(bar)


## 打电话：顶上那条黑边里一根电话线，说话的时候一颤一颤
func _draw_wire(bar: float) -> void:
	var pts := PackedVector2Array()
	var loud := 1.0 if _t < _need() else 0.15
	for i in 97:
		var u := i / 96.0
		var env := sin(u * PI)
		pts.append(Vector2(size.x * (0.3 + 0.4 * u), bar * 0.5 + sin(u * 58.0 + _open * 9.0) * 15.0 * env * loud * (0.55 + 0.45 * sin(_open * 5.0 + u * 7.0))))
	if pts.size() > 1 and bar > 40.0:
		draw_polyline(pts, Color(P.PAPER_HI, 0.75), 3.0, true)
		draw_circle(pts[0], 9.0, P.role_color(m.my_role))
		draw_circle(pts[-1], 9.0, P.role_color(m._other()))
