extends "res://scripts/pursuit/part.gd"
## 两个人之间的事（docs/PAIR.md）：合做一件、打赌、搭把手、偷偷给 TA 做一样。服务器那头是 server/src/part_pair.ts。
## 都是点一下，人自己去做。要答应、要起名字的走底边那一格（服务器的 asks），这里只有「两个人」那一页、顶上一张小签、落下来的话。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Speech := preload("res://scripts/ui/speech.gd")
const T := preload("res://scripts/pursuit/free_text.gd")
const Bits := preload("res://scripts/pursuit/free_bits.gd")
const Pair := preload("res://scripts/pursuit/pair_bits.gd")

const NAMED_SECS := 7.0
const PAST := 9                  ## 做成过的一页摆几样
const TODAY_SECS := 3.6    ## 天黑四秒，天亮了再留一会儿
const STEP_SECS := 14.0
const HERE_SECS := 30.0    ## 隔多久跟服务器报一声「我在」：隔久了没报，回来的时候 TA 这阵子做了什么说一遍
const TURN_SECS := 9.0     ## 手上有合做的又打着赌：小签上两件轮着写
## 落下来一句话的那几种；step 写在小签后头，cheer 冒在头上，named 摆横幅
const TOLD := ["joint", "made", "asked", "no", "swap", "start", "bet", "win", "tie", "owe", "paid", "sly", "serve", "thank", "secret", "ready", "left", "peek", "caught", "kept", "drop", "back", "kind", "later", "heed"]
const CUES := {"joint": "seal", "bet": "seal", "win": "settle", "made": "settle", "serve": "bell_duet", "thank": "bell_duet", "left": "page", "kept": "settle", "ready": "page", "later": "page", "heed": "bell_duet"}
const NEED := {"hungry": "肚子叫了", "tired": "直打哈欠", "low": "没精打采", "wall": "卡住了"}

var mine: Dictionary = {}      ## 只发给我的：偷偷做的是哪样、收着的、起过名字的
var _tab := "joint"
var _leaf := 0                   ## 做成过的翻到第几页
var _kind := ""
var _seen := -1
var _step := ""
var _step_until := 0.0
var _t := 0.0
var _asked := {}               ## 谁点着什么：{role: {line, i}}
var _line: Array = []          ## 等着落下来的话：一句一句来，别互相盖掉
var _next := 0.0
var _here := 0.0
var _dim: Array = []       ## 正淡下去的那几块牌子
var _dimmed := 0.0
var _touching := false
var _slept := false
var _low: Control = null
var board: Pair.Board


func _x() -> Dictionary:
	return T.dict(T.dict(ui.m.content.get("pursuits")).get("pair"))


func _find(list: Variant, id: String) -> Dictionary:
	for one in T.list(list):
		if str(one.id) == id:
			return one
	return {}


func _of(k: String, role: String) -> Variant:
	return T.dict(now.get(k)).get(role)


func _me() -> String:
	return str(ui.m.my_role)


func _pct() -> int:
	var j := T.dict(now.get("joint"))
	var a := 0
	var b := 0
	for i in T.list(j.get("need")).size():
		a += int(j.parts[i])
		b += int(j.need[i])
	return int(a * 100.0 / maxi(1, b))


# ---------- 服务器来的 ----------

func on_sight(got: Dictionary) -> void:
	mine = got


func on_state(was: Dictionary) -> void:
	if ui.m.world != null and ui.m.world.stage3d != null:
		ui.m.world.stage3d.strung(T.dict(now.get("line")))
	if now.is_empty():
		_seen = -1
		_here = 0.0
		return
	if now.has("today") and not _slept:
		_today(T.list(now.today))
	_slept = now.has("today")
	for r: String in ["qing", "mei"]:  # 送来的那一刻点的单子已经撤了，先记着点的是什么
		var w: Variant = T.dict(was.get("want")).get(r)
		if w is Dictionary:
			_asked[r] = w
	var news := T.list(now.get("news"))
	var top := _seen
	for one in news:
		var n := int(one.n)
		if n <= _seen:
			continue
		top = maxi(top, n)
		if _seen >= 0 and str(one.get("to", _me())) == _me():  # 刚进来：以前那几句不再落一遍
			_hear(one)
	_seen = maxi(top, 0)
	if _open() and _face(was) != _face(now):
		ui.refill()


## 那一页上摆的东西变了没有：变了才重摆，不然手指底下的票一直在换
func _face(d: Dictionary) -> Array:
	return [T.dict(d.get("joint")), d.get("menu"), T.dict(d.get("bet")), T.dict(d.get("owe")).get("who"), T.dict(d.get("offer")), d.get("need"), T.dict(d.get("hush")).keys(), T.dict(d.get("want")), T.dict(d.get("order")), d.get("rest"), d.get("apart"), d.get("made"), (d.get("bond", [1]) as Array)[0]]


func _open() -> bool:
	return ui.m.modal.visible and ui._page == key and ui.m.modal_body.has_node(ui.BOX)


func _hear(one: Dictionary) -> void:
	var k := str(one.k)
	var text := str(one.t)
	if one.get("quiet", false):  # 只演不出字：轻轻响一声，头上冒个表情
		ui.m.juice.cue(str(CUES.get(k, "page")), -10.0)
		if k == "serve" or k == "thank":
			_glad(_me())
		return
	match k:
		"step", "part":
			_step = text
			_step_until = _t + STEP_SECS
		"cheer", "chat", "want":
			var by := str(one.get("by", ui._other()))
			if by != _me() and not ui.m.juice._head(by) is Vector2:  # TA 不在眼前这张图上：头上冒的看不见，写成一句话
				if k != "chat":
					_line.append(["%s：%s" % [ui._name(), text], ""])
				return
			ui._say[by] = {"text": text, "from": _t_ui() + 0.6, "until": _t_ui() + 0.6 + Speech.seconds(text)}
		"grow":
			var got := text.split("|")
			if got.size() == 3:
				ui.drop(func(): return _grow(got), NAMED_SECS)
		"give":
			ui.drop(func(): return _gift(text, str(one.get("by", ""))), NAMED_SECS)
		"named":
			var bit := text.split("|")
			ui.drop(func(): return _named(bit), NAMED_SECS)
			if not mine.is_empty():
				mine["done"] = T.list(mine.get("done")) + [{"title": bit[0], "id": "", "age": ui._age()}]
		_:
			if k == "secret" or k == "left" or k == "kept":
				mine["secret"] = "" if k != "secret" else mine.get("secret", "")
			if k in TOLD:
				_line.append([text, str(CUES.get(k, ""))])


func _t_ui() -> float:
	return ui._t


func tick(delta: float) -> void:
	_t += delta
	_sign()
	_clear_sky(delta)
	_touch()
	var low: Control = ui._shown if is_instance_valid(ui._shown) else null
	if low != _low:  # 底下升起来一张、或者收走了：小纸条跟着让一让
		_low = low
		if ui.m._toast_at == "corner" and ui.m.toast.modulate.a > 0.0:
			ui.m._toast_place(ui.m._toast_drop)
	var sec := Time.get_ticks_msec() / 1000.0  # 照现实里的钟：手机卡的时候 _t 走得慢，会被当成出去了
	if _seen >= 0 and ui.on() and sec >= _here:
		_here = sec + HERE_SECS
		send({"here": true})
	if not _line.is_empty() and _t >= _next:
		var one: Array = _line.pop_front()
		_next = _t + 2.6
		ui.tell(one[0], one[1])


## 绳子上新夹了一样，镜头退开那几秒：上半屏的牌子淡下去，不然正盖着绳子
func _clear_sky(delta: float) -> void:
	var w: Node = ui.m.world
	var off: bool = w != null and w.stage3d != null and w.stage3d.active() and w.stage3d.look_wide > 0.4 and not ui.m.modal.visible and not ui.m.screen.visible
	if off and _dim.is_empty():
		for one: Node in ui.m.hud.get_children() + ui.get_children():
			if one is Control and one != ui and one.is_visible_in_tree() and one.get_global_rect().end.y < ui.size.y * 0.55:
				_dim.append(one)
	if _dim.is_empty():
		return
	_dimmed = move_toward(_dimmed, 1.0 if off else 0.0, delta / 0.5)
	for one in _dim:
		if is_instance_valid(one):
			one.modulate.a = 1.0 - _dimmed
	ui.m.hud.self_modulate.a = 1.0 - _dimmed
	if _dimmed <= 0.0:
		_dim.clear()


## 输了挂牌子的：牌子挂在胸前，跟着人走，两台机器上都看得见
func _sign() -> void:
	var s := str(now.get("sign", ""))
	var who := str(T.dict(now.get("owe")).get("who", ""))
	var face := Rect2()
	if s != "" and ui.on() and ui.m.world != null and not ui.m.modal.visible and not ui.m.screen.visible and ui.m.hud.visible and not bool(ui.state.get("night", false)):
		face = ui._face(who)
	if board == null:
		board = Pair.Board.new()
		ui.add_child(board)
		ui.move_child(board, 0)  # 压在那几条和按钮底下
	board.visible = face.size.x > 0.0
	if board.visible:
		board.put(s, P.role_color(who), face)


## 天黑了：屏幕正中一张小条，天亮就收
func _today(got: Array) -> void:
	if got.size() < 7 or ui.m.modal.visible or float(got[0]) <= 0.0:  # 今天各忙各的，就不念叨了
		return
	var c := Pair.Today.new(int(ui.state.get("day", 1)), got, str(ui.m.names.get("qing", "青")), str(ui.m.names.get("mei", "梅")), P.role_color("qing"), P.role_color("mei"))
	ui.add_child(c)
	c.position = ((ui.size - c.size) / 2.0).round() + Vector2(0, 40)
	c.modulate.a = 0.0
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", 1.0, 0.25)
	tw.parallel().tween_property(c, "position:y", c.position.y - 40.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float): c.k = v; c.queue_redraw(), 0.0, 1.0, 0.6)
	tw.tween_interval(TODAY_SECS)
	tw.tween_property(c, "modulate:a", 0.0, 0.4)
	tw.tween_callback(c.queue_free)
	ui.m.juice.cue("page", -8.0)


func _named(bit: PackedStringArray) -> Control:
	var title := bit[0]
	var a := str(bit[2]) if bit.size() > 2 else _me()
	var cut := 0
	for j in T.list(_x().get("joints")):
		for h in T.list(j.heads):
			if title.begins_with(str(h)) and str(h).length() > cut and title.substr(str(h).length()) in T.list(j.tails):
				cut = str(h).length()
	var b := "mei" if a == "qing" else "qing"
	var c := Pair.Named.new(title.substr(0, cut), title.substr(cut), "%s · 一人起了半个" % bit[1], P.role_color(a), P.role_color(b), minf(1100.0, _room()))
	var tw := c.create_tween()
	tw.tween_method(func(v: float): c.k = v; c.queue_redraw(), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		ui.m.juice.cue("stamp", -3.0)
		if ui.m.tandem != null:
			ui.m.tandem.buzz(40))
	return c


# ---------- 顶上那张小签 ----------

func note() -> Dictionary:
	var out: Array = []
	var j := T.dict(now.get("joint"))
	if not j.is_empty():
		var what := str(_find(_x().get("joints"), str(j.id)).get("name", ""))
		out.append({"title": "合着做 · " + what, "short": what if what.length() <= 5 else "合着做", "pct": _pct(), "step": _step if _t < _step_until else ""})
	var b := T.dict(now.get("bet"))
	var o := T.dict(now.get("owe"))
	if not b.is_empty():
		var k := _find(T.dict(_x().get("bets")).get("kinds"), str(b.kind))
		var vs := " · %d 比 %d" % [int(b.have[_me()]), int(b.have[ui._other()])] if k.has("goal") else ""
		out.append({"title": "赌" + str(k.get("name", "")) + vs, "short": "赌着呢" + vs})
	elif not o.is_empty():
		var me := str(o.who) == _me()
		out.append({"title": _owing(o, me)})
	var w: Variant = _of("want", ui._other())  # TA 点的，等着我做
	if w is Dictionary:
		out.append({"title": "%s点的 · %s" % [ui._name(), _wish(str(w.line), int(w.i))], "short": "「%s」" % _wish(str(w.line), int(w.i))})
	if out.is_empty():
		var k: Variant = _of("hush", _me())
		if k != null:
			out.append({"title": "瞒着%s做" % ui._name(), "pct": int(k)})
	return out[int(_t / TURN_SECS) % out.size()] if not out.is_empty() else {}


func _wish(line: String, i: int) -> String:
	var all := T.list(T.dict(_x().get("orders")).get(line))
	return str(all[i][0]) if i < all.size() else ""


func _owing(o: Dictionary, me: bool) -> String:
	var who: String = "你" if me else ui._name()
	match str(o.stake):
		"lead":
			return "%s听安排，再有 %d 个钟头" % [who, int(o.left)]
		"sign":
			return "%s挂着「%s」" % [who, str(now.get("sign", ""))]
	return "%s今天端茶倒水" % who


# ---------- 「两个人」那一页 ----------

func tab() -> Dictionary:
	if now.is_empty() or not ui.on():
		return {}
	return {"mark": "俩", "name": "和%s" % ui._name(), "sub": ""}


func fill(box: VBoxContainer) -> void:
	var c: Color = ui._color()
	var ta: String = ui._name()
	_fill_bond(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var b := T.dict(now.get("bet"))
	var need := str(_of("need", ui._other())) if _of("need", ui._other()) != null else ""
	var tabs := [
		["joint", "合", "合做一件", "做到 %d%%" % _pct() if now.has("joint") else ("挑一件，一人添一半" if not T.list(now.get("menu")).is_empty() else "还没到时候")],
		["bet", "赌", "打个赌", "赌着呢" if not b.is_empty() else ("还没两清" if now.has("owe") else "输了要认")],
		["serve", "帮", "搭把手", ta + str(NEED[need]) if NEED.has(need) else ("点了一样，等着呢" if _of("want", _me()) != null else ("跟%s点一样" % ta if _of("order", _me()) != null else "%s好着呢" % ta))],
		["gift", "瞒", "偷偷做一样", "枕头边有样东西" if str(mine.get("box", "")) != "" else "做到 %d%%" % int(_of("hush", _me())) if _of("hush", _me()) != null else ("%s好像在忙什么" % ta if _of("hush", ui._other()) != null else "谁也不告诉")]]
	for t in tabs:
		var k := str(t[0])
		var one := Bits.Tab.new(t[1], t[2], t[3], c, k == _tab)
		one.pressed.connect(func():
			_tab = k
			ui.refill())
		row.add_child(one)
	match _tab:
		"joint": _fill_joint(box, c, ta)
		"bet": _fill_bet(box, c, ta)
		"serve": _fill_serve(box, c, ta, need)
		"past": _fill_past(box)
		_: _fill_gift(box, c, ta)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 20)
	box.add_child(foot)
	var win := T.dict(now.get("win"))
	var sv := T.dict(now.get("serve"))
	var sum := "你和%s：搭把手 %d 比 %d，赌赢 %d 比 %d" % [ta, int(sv.get(_me(), 0)), int(sv.get(ui._other(), 0)), int(win.get(_me(), 0)), int(win.get(ui._other(), 0))]
	var l := Kit.label(foot, sum, P.FS_CAPTION, P.INK_MID)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if int(now.get("made", 0)) > 0:
		ui.m._quiet(foot, "做成的 %d 件" % int(now.made), func():
			_tab = "past"
			_leaf = 0
			ui.refill())
	var side: bool = _of("apart", _me()) == null
	ui.m._quiet(foot, "✓ 挨着做" if side else "各做各的", func(): send({"side": not side}))
	ui.m._quiet(foot, "接着手上的", ui.m._close_modal)


## 搭伙几级，下一级多出来什么
func _fill_bond(box: VBoxContainer) -> void:
	var at := T.list(now.get("bond"))
	var ls := T.list(T.dict(_x().get("bond")).get("levels"))
	if at.is_empty() or ls.is_empty():
		return
	var lv := clampi(int(at[0]), 1, ls.size())
	var l: Dictionary = ls[lv - 1]
	var more: Dictionary = ls[lv] if lv < ls.size() else {}
	var part := 1.0 if more.is_empty() else (float(at[1]) - float(l.need)) / (float(more.need) - float(l.need))
	box.add_child(Pair.Bond.new(lv, str(l.name), part, "%d 级：%s" % [lv + 1, more.perk] if not more.is_empty() else str(l.perk), P.role_color("qing"), P.role_color("mei")))


## 搭伙升级那一张
func _grow(bit: PackedStringArray) -> Control:
	var c := Pair.Grow.new(int(bit[0]), bit[1], bit[2], P.role_color("qing"), P.role_color("mei"))
	var tw := c.create_tween()
	tw.tween_interval(0.25)
	tw.tween_method(func(v: float): c.stamp = v; c.queue_redraw(), 0.0, 1.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): ui.m.juice.cue("seal", -4.0))
	return c


## 底边两头的按钮当中还有多宽
func _room() -> float:
	return ui.swap_key.position.x - ui.go_key.position.x - ui.go_key.size.x - 40.0 if ui.swap_key.position.x > 0.0 else 1000.0


## 点的那样送到了。单子上记着点的什么；断线回来的不知道，就只写谁点的
func _gift(text: String, by: String) -> Control:
	var to := "mei" if by == "qing" else "qing"
	var w := T.dict(_asked.get(to))
	var who: String = "你" if to == _me() else ui._name()
	var asked := who + "点的" + (" · " + _wish(str(w.line), int(w.i)) if not w.is_empty() else "")
	_asked.erase(to)
	var c := Pair.Gift.new(asked, text, "给你的" if to == _me() else "送到了", P.role_color(by), _room())
	var tw := c.create_tween()
	tw.tween_interval(0.35)
	tw.tween_method(func(v: float): c.stamp = v; c.queue_redraw(), 0.0, 1.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		ui.m.juice.cue("bell_duet", -4.0)
		_glad(to))
	return c


func _glad(role: String) -> void:
	var w: Node = ui.m.world
	if w != null and w.actors.has(role):
		w.actors[role].play_emote("joy", 1.8)


## 做成了凑到一块儿：两个人都站定了，照搭伙几级碰一下肩膀、挽着、抱一下（server 的 PAIR_TOUCH）
func _touch() -> void:
	var w: Node = ui.m.world
	if w == null or not w.actors.has("qing") or not w.actors.has("mei"):
		return
	var a: String = w.actors.qing.doing
	var on: bool = a.begins_with("kin_") and a == w.actors.mei.doing and not w.actors.qing.walking and not w.actors.mei.walking
	if on and not _touching:
		if w.stage3d != null and w.stage3d.active():
			w.stage3d.ask_duet(a.trim_prefix("kin_"), 11.0)
		else:
			for r in ["qing", "mei"]:
				w.actors[r].play_emote("five" if a in ["kin_clap", "kin_bump"] else "shy", 2.4)
	_touching = on


func _cards(box: VBoxContainer, n: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = n
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 2)
	box.add_child(g)
	return g


func _say(box: BoxContainer, text: String) -> void:
	Kit.label(box, text, P.FS_LABEL, P.INK_MID)


## 点了就合上，人接着做；话由服务器那头落下来
func _go(body: Dictionary) -> void:
	send(body)
	ui.m._close_modal()
	ui.m.juice.cue("seal", -4.0)


func _waiting(box: VBoxContainer, ta: String) -> bool:
	var o := T.dict(now.get("offer"))
	if o.is_empty():
		return false
	_say(box, "跟%s说了，等一声回话" % ta if str(o.by) == _me() else "%s正问你一件事呢，合上这页看底下" % ta)
	return true


## 做成过的，新的在前头；后头接着还没做过的，一页九样
func _fill_past(box: VBoxContainer) -> void:
	var all: Array = []
	var seen := {}
	for one: Dictionary in T.list(mine.get("done")):
		var j := _find(_x().get("joints"), str(one.get("id", "")))
		seen[str(one.get("id", ""))] = true
		var w := T.dict(one.get("who"))
		var what := "%d 岁" % int(one.get("age", 0)) + (" · " + str(j.name) if not j.is_empty() else "")
		all.push_front(["《%s》" % str(one.title), what, [int(w.get("qing", 0)), int(w.get("mei", 0))] if not w.is_empty() else []])
	var had := all.size()
	for j: Dictionary in T.list(_x().get("joints")):
		if not seen.has(str(j.id)) and int(j.ages[1]) >= ui._age():  # 过了岁数的不摆：看着也做不成了
			all.append(["", str(j.name), []])
	var pages := maxi(1, ceili(all.size() / float(PAST)))
	_leaf = clampi(_leaf, 0, pages - 1)
	var row := HBoxContainer.new()
	box.add_child(row)
	_say(row, "两个人做成过 %d 件，还有 %d 样没做过" % [had, all.size() - had] if all.size() > had else "没有一样是没做过的了")
	if pages > 1:
		ui.m._quiet(row, "再翻一页（%d/%d）" % [_leaf + 1, pages], func():
			_leaf = (_leaf + 1) % pages
			ui.refill())
	var g := _cards(box, 3)
	for one: Array in all.slice(_leaf * PAST, (_leaf + 1) * PAST):
		g.add_child(Pair.Done.new(one[0], one[1], one[2], P.role_color("qing"), P.role_color("mei")))


func _fill_joint(box: VBoxContainer, c: Color, ta: String) -> void:
	var o := T.dict(now.get("joint"))
	if o.is_empty():
		if now.has("naming"):
			_say(box, "刚做成一件，正起名字呢")
			return
		if T.list(now.get("menu")).is_empty():
			_say(box, "这会儿还没有两个人合得起来的，再大一点就有了" if ui._age() < 10 else "这阵子没有能合着做的，过些日子再来翻")
			return
		_say(box, "一人添一半，各做各的也算在里头。做成了一人起半个名字，谁也看不见谁挑的")
		if _waiting(box, ta):
			return
		var g := _cards(box, 3)
		for id in T.list(now.get("menu")):
			var j := _find(_x().get("joints"), str(id))
			if j.is_empty():
				continue
			var names := T.list(j.parts).map(func(p): return str(p.name))
			var card := Pair.Card.new(str(j.name), "、".join(PackedStringArray(names)), "叫上%s" % ta, c)
			card.pressed.connect(_go.bind({"joint": str(id)}))
			g.add_child(card)
		return
	var j := _find(_x().get("joints"), str(o.id))
	var rows: Array = []
	var all := 0
	var left: Array = []
	for i in T.list(j.get("parts")).size():
		var p: Dictionary = j.parts[i]
		var on: Array = []
		for r in [_me(), ui._other()]:
			if _at(j, o, r) == i:
				on.append("你" if r == _me() else ta)
		all += int(o.need[i])
		rows.append([str(p.name), int(o.parts[i]), int(o.need[i]), "、".join(PackedStringArray(on)) + ("正添着" if not on.is_empty() else "")])
		if int(o.parts[i]) < int(o.need[i]) and _at(j, o, _me()) != i:
			left.append([i, str(p.name)])
	box.add_child(Pair.Joint.new(str(j.get("name", "")), rows, [int(o.who[_me()]), int(o.who[ui._other()])], ["你", ta], [P.role_color(_me()), P.role_color(ui._other())], all))
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 16)
	box.add_child(keys)
	if _at(j, o, _me()) >= 0:
		_hint(keys, "你手上做的就在往里添")
	for x in left:
		ui.m._button(keys, "去添「%s」" % x[1], _go.bind({"go": x[0]}))
	ui.m._quiet(keys, "先搁下这件", func(): send({"drop": "joint"}))


func _hint(at: Control, text: String) -> void:
	var l := Kit.label(at, text, P.FS_LABEL, P.INK)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER


## 这个人手上做的，正往哪样活里添（和服务器 pairPart 一个算法）。-1 是没往里添
func _at(j: Dictionary, o: Dictionary, role: String) -> int:
	var d := T.dict(T.dict(ui.state.get("who")).get(role))
	if d.is_empty() or str(d.get("st", "")) == "hear":
		return -1
	for i in T.list(j.get("parts")).size():
		if int(o.parts[i]) < int(o.need[i]) and fits(T.list(j.parts[i].by), T.hobby(ui.m.content, str(d.id))):
			return i
	return -1


static func fits(by: Array, h: Dictionary) -> bool:
	return "any" in by or str(h.get("line", "")) in by or str(h.get("id", "")) in by


func _fill_bet(box: VBoxContainer, c: Color, ta: String) -> void:
	var B := T.dict(_x().get("bets"))
	var b := T.dict(now.get("bet"))
	var o := T.dict(now.get("owe"))
	if not b.is_empty():
		var k := _find(B.get("kinds"), str(b.kind))
		var st := _find(B.get("stakes"), str(b.stake))
		var days := int(b.get("left", 0))
		box.add_child(Pair.Versus.new(str(k.get("name", "")), "输的%s · %s" % [str(st.get("name", "")), "还有 %d 天" % days if days > 0 else "今天见分晓"], [int(b.have[_me()]), int(b.have[ui._other()])], ["你", ta], [P.role_color(_me()), P.role_color(ui._other())], not k.has("goal")))
		return
	if not o.is_empty():
		var me := str(o.who) == _me()
		box.add_child(Pair.Plain.new(_owing(o, me), "愿赌服输。还完了再赌下一回", P.role_color(str(o.who))))
		return
	if _waiting(box, ta):
		return
	_say(box, "赌什么")
	var kinds := T.list(B.get("kinds"))
	if not kinds.any(func(x): return str(x.id) == _kind) and not kinds.is_empty():
		_kind = str(kinds[0].id)
	var g := _cards(box, 4)
	for k in kinds:
		var id := str(k.id)
		var card := Pair.Card.new(str(k.name), "", "%d 天里见分晓" % int(k.days), c, id == _kind, 128.0)
		card.pressed.connect(func():
			_kind = id
			ui.refill())
		g.add_child(card)
	_say(box, "输的怎么着，点一样就去跟%s说" % ta)
	g = _cards(box, 3)
	for st in T.list(B.get("stakes")):
		var card := Pair.Card.new(str(st.name), "", "就赌这个", c, false, 128.0)
		card.pressed.connect(func(): _go({"bet": _kind, "stake": str(st.id)}))
		g.add_child(card)


func _fill_serve(box: VBoxContainer, c: Color, ta: String, need: String) -> void:
	if not NEED.has(need):
		var w: Variant = _of("want", _me())
		var may := T.list(_of("order", _me()))
		if w is Dictionary:
			box.add_child(Pair.Plain.new("跟%s点的：%s" % [ta, _wish(str(w.line), int(w.i))], "TA 这上头下一样做成了，就放下手里的给你送过来", c))
		elif may.is_empty():
			box.add_child(Pair.Plain.new("%s这会儿什么也不缺" % ta, "饿了、累了、没精神了、卡住了，这儿会亮起来，你过去一趟 TA 就不用停手", c))
		else:
			_say(box, "%s这会儿什么也不缺。跟 TA 点一样？下一样做成了，就给你送过来" % ta)
			var grid := _cards(box, 3)
			for i in may.size():
				var card := Pair.Card.new(_wish(str(may[i][0]), int(may[i][1])), "", "TA 手上正做着" if i < 2 else "TA 好一阵没碰了", c)
				card.pressed.connect(_go.bind({"want": may[i]}))
				grid.add_child(card)
		return
	var S := T.dict(T.dict(_x().get("serve")).get(need))
	box.add_child(Pair.Plain.new(ta + str(NEED[need]), "你放下手里的走过去，办完自己回来接着做。TA 不用停手", P.role_color(ui._other())))
	var keys := HBoxContainer.new()
	box.add_child(keys)
	ui.m._button(keys, str(S.get("yes", "过去看看")), _go.bind({"serve": true}))


func _fill_gift(box: VBoxContainer, c: Color, ta: String) -> void:
	var X := _x()
	var got := _find(X.get("gifts"), str(mine.get("box", "")))
	if not got.is_empty():  # 早上没顾上拆的：在这儿随时拆
		_say(box, str(got.get("open", "")))
		var ways := _cards(box, 3)
		for i in T.list(X.get("keep")).size():
			var card := Pair.Card.new(str(X.keep[i].label), "", "", c, false, 104.0)
			card.pressed.connect(func():
				mine["box"] = ""
				_go({"open": i}))
			ways.add_child(card)
		return
	var pct: Variant = _of("hush", _me())
	if pct != null:
		var g := _find(X.get("gifts"), str(mine.get("secret", "")))
		box.add_child(Pair.Plain.new(str(g.get("name", "瞒着%s做的一样" % ta)), "做着手上的，顺手就攒着。攒够了，等%s睡着搁到枕头边" % ta if int(pct) < 100 else "做好了，等%s睡着" % ta, c, int(pct)))
	elif _of("box", ui._other()) != null:
		box.add_child(Pair.Plain.new("上一样已经在%s枕头边了" % ta, "等 TA 拆开", c))
	elif _of("rest", _me()) != null:
		box.add_child(Pair.Plain.new("才送过一样", "过两天再做下一样，不然就不稀奇了", c))
	else:
		_say(box, "做着手上的，顺手给%s攒一样。TA 那边只看得见你在忙，看不见是什么" % ta)
		var grid := _cards(box, 4)
		for g in gifts(X, T.hobby(ui.m.content, str(ui._me().get("id", ""))), ui._age(), T.list(mine.get("kept")), _me()).slice(0, 8):
			var card := Pair.Card.new(str(g.name), "", "顺手攒 %d 轮" % int(g.need), c, false, 128.0)
			card.pressed.connect(func():
				mine["secret"] = str(g.id)
				_go({"gift": str(g.id)}))
			grid.add_child(card)
	var theirs: Variant = _of("hush", ui._other())
	if theirs == null and pct == null:
		return
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 16)
	box.add_child(keys)
	if theirs != null:
		ui.m._button(keys, "凑过去瞄一眼%s在忙什么" % ta, _go.bind({"peek": true}))
	if pct != null and int(pct) < 100:
		ui.m._quiet(keys, "不做这样了", func(): send({"drop": "gift"}))


## 挑的那页，票上写去哪儿做：在哪儿都做得了的，会搬到 TA 跟前（服务器 pairSide）
func place(hobby: Dictionary, way: Dictionary) -> String:
	var ta: Dictionary = ui._ta()
	if str(hobby.get("line", "")) == "work" or str(T.hobby(ui.m.content, str(ta.get("id", ""))).get("line", "")) == "work":
		return ""
	if now.is_empty() or _of("apart", _me()) != null or not bool(way.get("anywhere", false)) or way.has("near") or str(way.get("who", "")) == "duo" or not str(ta.get("st", "")) in ["do", "go"]:
		return ""
	return "挨着%s" % ui._name()


## 这会儿做得了哪几样（和服务器 pairGifts 一个算法）：岁数合、手上做的搭得上；没送过的先来
static func gifts(X: Dictionary, h: Dictionary, age: int, kept: Array, role: String) -> Array:
	var had := kept.filter(func(k): return str(k.by) == role).map(func(k): return str(k.id))
	var all := T.list(X.get("gifts")).filter(func(g):
		var a := T.list(g.get("ages"))
		return (a.is_empty() or (age >= int(a[0]) and age <= int(a[1]))) and ("any" in g.by or (not h.is_empty() and fits(T.list(g.by), h))))
	all.sort_custom(func(a, b): return int("any" in a.by) < int("any" in b.by))
	var fresh := all.filter(func(g): return not str(g.id) in had)
	return fresh if not fresh.is_empty() else all
