extends "res://scripts/pursuit/part.gd"
## 街坊（服务器那头是 server/src/part_folk.ts，规矩在 docs/FOLK.md）：十二位有名有姓的人各过各的日子。
## 「想做点什么」里点「街坊」就是这一页：左边一位一张小票，右边是挑中的那位（在干嘛、能去做什么、出过哪些事、你们之间有过什么）。
## 平常日子里，走动得多的那位出了大事，顶上飘一句，一岁最多一句。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Book := preload("res://scripts/ui/folk_book.gd")
const Bits := preload("res://scripts/pursuit/free_bits.gd")
const Ink := preload("res://scripts/pursuit/free_ink.gd")
const T := preload("res://scripts/pursuit/free_text.gd")
const LEFT_W := 568.0
const FEED := 5            ## 近来的事摆几条（一条两行：出了什么事、跟我什么关系）
const LINES := 3           ## 一个人的日子先摆最近几条，「从头看」全摆
const BESIDE := 128.0       ## 站在跟前多远
const NEWS_WAIT := 2.6     ## 过了一天，等别的卡都落完再飘

var _pick := ""            ## 挑着哪位，"" 是整个院子
var _all := false          ## 从头看
var _news: Array = []      ## 等着飘的 [分量, 话]
var _news_at := 0.0
var _told := -1            ## 这个岁数飘过了


func _role() -> String:
	return str(ui.m.my_role)


func _slot() -> String:
	var street: Node = ui.m.world.street if ui.m.world != null else null
	return str(street.SLOT_IDS[street._slot_of(ui.m.world.minute)]) if street != null else "am"


func _age() -> int:
	return int(now.get("age", 0))


func _life(id: String) -> Array:
	return T.list(T.dict(now.get("who")).get(id))


## [几分, 第几层, 常走动, 冷着, 做过的事]
func _tie(id: String) -> Array:
	var t := T.list(T.dict(now.get(_role())).get(id))
	return t if t.size() >= 5 else [0, 0, 0, 0, ""]


func _ta_name() -> String:
	return str(ui.m.names.get("mei" if _role() == "qing" else "qing", "TA"))


## 对门那位：[名字, TA 和这位处到第几层, TA 为这位做过的事]
func _ta(id: String) -> Array:
	var you := "mei" if _role() == "qing" else "qing"
	var t := T.list(T.dict(now.get(you)).get(id))
	return [_ta_name(), int(t[1]) if t.size() >= 5 else 0, str(t[4]) if t.size() >= 5 else ""]


func _met() -> Array:
	return Book.defs(ui.m.content).filter(func(d): return not _life(str(d.id)).is_empty() and not T.list(T.dict(now.get(_role())).get(str(d.id))).is_empty())


func lock(hobby: Dictionary, way: Dictionary) -> String:
	return Book.call_lock(ui.m.content, now, _role(), str(way.id)) if str(hobby.get("line", "")) == "folk" else ""


# ---------- 那一页 ----------

func fill_line(box: VBoxContainer) -> void:
	var c: Color = ui._color()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	box.add_child(row)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = LEFT_W
	left.add_theme_constant_override("separation", 6)
	row.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	row.add_child(right)
	var met := _met()
	if not met.any(func(d): return str(d.id) == _pick):
		_pick = ""
	var hob := T.hobby(ui.m.content, "visit")
	var mine := T.row(ui.mine, "visit")
	var all := Whole.new(c, int(mine[0]), T.rank(hob, int(mine[0])), float(mine[1]) / 100.0, _pick == "")
	all.pressed.connect(_go.bind(""))
	left.add_child(all)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	left.add_child(grid)
	for d in met:
		var life := _life(str(d.id))
		var tie := _tie(str(d.id))
		var t := Card.new(Book.face(ui.m.content, d, _face_age(d, life)), Book.called(d, _face_age(d, life)), _state(d, life, tie).get_slice("，", 0) if life.size() <= 2 else _state(d, life, tie), Book.share(ui.m.content, tie), str(Book.book(ui.m.content).names[int(tie[1])]), c, str(d.id) == _pick, int(tie[2]) == 1, life.size() > 2)
		t.pressed.connect(_go.bind(str(d.id)))
		grid.add_child(t)
	if _pick == "":
		_fill_street(right, hob, mine, met)
	else:
		_fill_one(right, hob, mine, Book.find(ui.m.content, _pick))


func _go(id: String) -> void:
	_pick = id
	_all = false
	ui.m.juice.cue("page", -10.0)
	ui.refill()


## 人走了，像停在走的那年
func _face_age(d: Dictionary, life: Array) -> int:
	return int(life[3]) if life.size() > 3 else _age()


func _state(d: Dictionary, life: Array, tie: Array) -> String:
	if life.size() > 2:
		return "走了，%d 岁" % Book.years(d, int(life[3]))
	if int(tie[3]) == 1:
		return "正跟你闹别扭"
	return str(Book.doing(d, str(life[0]), _age(), _slot()).get("do", "在忙自己的"))


func _tickets(to: VBoxContainer, hob: Dictionary, lv: int, who: String) -> void:
	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 8)
	to.add_child(grid)
	var me: Dictionary = ui._me()
	var works: Array = T.list(ui.m.life.get("works")) if ui.m.life is Dictionary else []
	var n := 0
	var rows: Array = T.ways(hob, lv, ui._age(), ui._flags()).filter(func(x): return str(x[0].id).get_slice("_", 1) == who)
	var next := rows.map(func(x): return str(x[1]) == "").rfind(true) + 1
	for it in rows.slice(clampi(next - 2, 0, maxi(0, rows.size() - 3))).slice(0, 3):  # 一排三张：做得了的，再带下一样
		var w: Dictionary = it[0]
		var no := str(it[1])
		var why := lock(hob, w)
		var doing := str(me.get("way", "")) == str(w.id)
		var t := Bits.WayTicket.new(w, why if why != "" else no, ui._place(w), T.makes_text(T.makes(w, works, _role(), "visit")), ui._color(), doing)
		t.pressed.connect(func(): ui._choose("visit", str(w.id)))
		grid.add_child(t)
		n += 1
	while n < 3:
		var pad := Control.new()
		pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(pad)
		n += 1


## 整个院子：人缘几级、近来谁家出了什么事
func _fill_street(to: VBoxContainer, hob: Dictionary, mine: Array, met: Array) -> void:
	var lv := int(mine[0])
	var up := T.next_open(hob, lv, ui._age(), ui._flags())
	to.add_child(ui._Progress.new(ui._color(), mine, str(hob.get("name", "")), T.rank(hob, lv) + ("　%d 级会：%s" % [int(up[0]), str(up[1][0])] if not up.is_empty() else ""), [], [], "", T.grown(ui.m.content, ui._age()) if int(mine[2]) == 1 else T.pct_text(mine)))
	_tickets(to, hob, lv, "all")
	var rows: Array = []
	for d in met:
		for x in Book.marks(str(_life(str(d.id))[1])):
			var mem := str(_tie(str(d.id))[4])
			rows.append([int(x[0]), Book.turn_text(d, str(x[1]), mem), "", Book.touch(ui.m.content, d, str(x[1]), mem, _ta_name())])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	to.add_child(Sheet.new("近来谁家出了什么事", rows.slice(0, FEED), ui._color()))


func _fill_one(to: VBoxContainer, hob: Dictionary, mine: Array, d: Dictionary) -> void:
	var id := str(d.id)
	var life := _life(id)
	var tie := _tie(id)
	var gone := life.size() > 2
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	to.add_child(head)
	var top := Head.new(ui.m.content, d, life, tie, _face_age(d, life), _state(d, life, tie), ui._color())
	var ta := _ta(id)
	if ta[1] >= 1:
		top.also = "%s：%s" % [ta[0], Book.book(ui.m.content).names[ta[1]]]
		top.also_color = P.MEI if _role() == "qing" else P.QING
	head.add_child(top)
	if not gone:
		var keep: Bits.Key
		if int(tie[3]) == 1:
			keep = Bits.Key.new("primary", func(): send({"peace": id}))
			keep.put("去敲个门", "把那回的事说开", ui._color())
		else:
			var on := int(tie[2]) == 1
			keep = Bits.Key.new("primary" if on else "paper", func():
				send({"keep": id})
				ui.m.juice.cue("seal", -6.0))
			keep.put("常走动 ✓" if on else "常走动", "点一下放下" if on else "自己会来往", ui._color())
		keep.custom_minimum_size = Vector2(226, 100)
		keep.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		head.add_child(keep)
	to.add_child(Bond.new(ui.m.content, d, tie, gone, ui._color()))
	if not gone:
		_tickets(to, hob, int(mine[0]), id)
	# TA 自己的事和你们之间的事，照年头排在一张纸上：看得出哪件事是因为你
	var rows: Array = Book.marks(str(life[1])).map(func(x): return [int(x[0]), Book.turn_text(d, str(x[1]), str(tie[4])), "", Book.touch(ui.m.content, d, str(x[1]), str(tie[4]), _ta_name())])
	for x in Book.marks(str(tie[4])):
		var say := Book.between(ui.m.content, d, str(x[1]))
		if say != "":
			rows.append([int(x[0]), say, "cold" if str(x[1]).begins_with("!") else "you"])
	var told := str(tie[5]).split(",", false) if tie.size() > 5 else PackedStringArray()
	var heard: Array = []  # 刚听来的那一件：多早以前的事，也先摆出来
	for x in Book.marks(str(ta[2])):  # 对门为这位做过、听这位说起过的
		if told.has(str(x[1])):
			rows.append([int(x[0]), Book.theirs(str(ta[0]), Book.between(ui.m.content, d, str(x[1]))), "ta", ["听%s说的" % Book.called(d, _face_age(d, life)), false]])
			if told[-1] == str(x[1]):
				heard = rows[-1]
	var order := range(rows.size())
	order.sort_custom(func(a, b): return rows[a][0] > rows[b][0] or rows[a][0] == rows[b][0] and a > b)
	var sorted := order.map(func(i): return rows[i])
	var short := sorted.slice(0, LINES)
	if not heard.is_empty() and not short.has(heard):
		short[-1] = heard
	to.add_child(Sheet.new("%s的日子" % Book.called(d, _face_age(d, life)), sorted if _all else short, ui._color(), Callable() if _all or sorted.size() <= LINES else func():
		_all = true
		ui.refill()))


# ---------- 平常日子里飘一句 ----------

func on_state(was: Dictionary) -> void:
	if ui.m.world != null:
		ui.m.world.folk_book = Book.book(ui.m.content)
		ui.m.world.folk_now = now
		ui.m.world.sync_kin()
	if ui.m.modal.visible and ui._page == "" and ui._line == "folk" and ui.m.modal_body.has_node(ui.BOX) and _shape(was) != _shape(now):
		ui.refill()
	if was.is_empty() or T.dict(was.get("who")).is_empty():
		return
	for d in _met():
		var id := str(d.id)
		var old := T.list(T.dict(was.who).get(id))
		if old.is_empty():
			_news.append([5, "认得了%s，%s" % [str(d.name), str(d.kin)]])
			continue
		var had := Book.marks(str(old[1])).size()
		var got := Book.marks(str(_life(id)[1]))
		if got.size() <= had:
			continue
		var tie := _tie(id)
		var w := int(tie[1]) + (3 if int(tie[2]) == 1 else 0) + (10 if _life(id).size() > 2 and int(tie[1]) >= 1 else 0)
		if w >= 2:
			var mine: Array = Book.touch(ui.m.content, d, str(got[-1][1]), str(tie[4]), _ta_name())
			_news.append([w, Book.turn_text(d, str(got[-1][1]), str(tie[4])) + ("%s%s。" % ["有你的缘故：" if mine[1] else "", mine[0]] if mine[0] != "" else "")])
	if not _news.is_empty() and _news_at <= 0.0:
		_news_at = NEWS_WAIT


## 页上看得见的那几样变了才重画，不然几分涨一点就闪一下
func _shape(s: Dictionary) -> String:
	var mine := T.dict(s.get(_role()))
	return str(s.get("who")) + str(mine.keys().map(func(k): return T.list(mine[k]).slice(1)))


## 谁该站到跟前来：来敲门问话的那位、我（和 TA）正陪着的那位。站定了就不跟着挪
func _guests() -> void:
	var w: Node = ui.m.world
	var want := {}
	if ui.on() and not bool(ui.state.get("night", false)):
		var knock := T.dict(ui.state.get("knock"))
		if str(knock.get("part", "")) == "folk":
			want[str(knock.get("who", ""))] = str(knock.get("from", knock.get("role", "")))  # 问了 TA 的，人还站在来问的那个跟前
		for r in T.dict(ui.state.get("who")):
			var d := T.dict(ui.state.who[r])
			if str(d.get("id", "")) == "visit" and str(d.get("st", "")) == "do" and not want.has(str(d.way).get_slice("_", 1)):
				want[str(d.way).get_slice("_", 1)] = str(r)
	var out := {}
	for id in want:
		var a: Node2D = w.actors.get(want[id])
		if a == null or not a.visible or Book.find(ui.m.content, id).is_empty():
			continue
		if w.folk_guest.has(id) and absf(w.folk_guest[id].x - a.position.x) < BESIDE * 1.6 and absf(w.folk_guest[id].y - a.position.y) < 60.0:
			out[id] = w.folk_guest[id]
			continue
		if a.walking:
			continue
		var mate: Node2D = w.actors.get("mei" if want[id] == "qing" else "qing")
		var side := 1.0 if a.position.x < float(w.scene.get("width", 2000)) * 0.5 else -1.0
		if mate != null and mate.visible and signf(mate.position.x - a.position.x) == side and absf(mate.position.x - a.position.x) < 260.0:
			side = -side
		out[id] = a.position + Vector2(BESIDE * side, 0)
	if out != w.folk_guest:
		w.folk_guest = out
		w.sync_kin()


func tick(delta: float) -> void:
	_guests()
	if _news.is_empty():
		return
	if ui.m.modal.visible or ui.m.screen.visible or ui.m.fx.is_busy() or ui.m.cinema.hiding():
		_news_at = NEWS_WAIT
		return
	_news_at -= delta
	if _news_at > 0.0:
		return
	_news.sort_custom(func(a, b): return a[0] > b[0])
	if _told != _age():
		_told = _age()
		ui.tell(str(_news[0][1]))
	_news.clear()


# ---------- 几样画出来的 ----------

## 左边顶上那条：整个院子，人缘几级
class Whole extends BaseButton:
	var color := P.QING
	var lv := 0
	var rank := ""
	var k := 0.0
	var on := false

	func _init(c: Color, level: int, called: String, part: float, picked: bool) -> void:
		color = c
		lv = level
		rank = called
		k = part
		on = picked
		custom_minimum_size = Vector2(LEFT_W, 88)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_NONE
		accessibility_name = "这条街，人缘 %d 级" % lv
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var r := Rect2(Vector2(2, 4), size - Vector2(10, 14))
		Paper.sheet(get_canvas_item(), r, P.INK if on else P.PAPER_HI, P.INK, color if on or is_hovered() else P.SHADE, Vector2(4, 5), 3.0)
		var ink := P.PAPER_HI if on else P.INK
		Ink.draw_level(self, Vector2(r.position.x + 42.0, r.get_center().y), 26.0, lv, color, 0.0)
		var x := r.position.x + 84.0
		x += Kit.text(self, Vector2(x, r.position.y + 47.0), "这条街", P.FS_BODY, ink, false, -1.0, P.serif()) + 16.0
		Kit.text(self, Vector2(x, r.position.y + 46.0), rank if rank != "" else "谁也不认得呢", P.FS_CAPTION, Color(ink, 0.8), false, r.end.x - x - 190.0)
		Ink.draw_bar(self, Rect2(r.end.x - 172.0, r.get_center().y - 9.0, 150.0, 18.0), k, color)


## 一位一张小票：脸、名字、这会儿在干嘛、几层交情
class Card extends BaseButton:
	const W := 280.0
	const H := 101.0   ## 十二位都认得了，六行正好摆满一页
	var face: Texture2D
	var title := ""
	var sub := ""
	var k := 0.0
	var layer := ""
	var color := P.QING
	var on := false
	var keep := false
	var gone := false

	func _init(f: Texture2D, name_: String, state: String, share: float, called: String, c: Color, picked: bool, kept: bool, dead: bool) -> void:
		face = f
		title = name_
		sub = state
		k = share
		layer = called
		color = c
		on = picked
		keep = kept
		gone = dead
		custom_minimum_size = Vector2(W, H)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_NONE
		accessibility_name = "%s，%s，%s" % [title, layer, sub]
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var r := Rect2(Vector2(2, 4), size - Vector2(9, 13))
		Paper.sheet(get_canvas_item(), r, P.PAPER_DARK if gone else P.PAPER_HI, color if on else P.INK, color if on or is_hovered() else P.SHADE, Vector2(4, 5), 4.0 if on else 2.6)
		if face != null:
			draw_texture_rect(face, Rect2(r.position + Vector2(0, r.size.y - 84.0), Vector2(82, 82)), false, Color(1, 1, 1, 0.45) if gone else Color.WHITE)
		var x := r.position.x + 86.0
		var w := r.end.x - x - 8.0
		var ink := P.INK_MID if gone else P.INK
		Kit.text(self, Vector2(x, r.position.y + 31.0), title, P.FS_LABEL, ink, false, w, P.serif())
		if keep:
			Paper.pin(get_canvas_item(), Vector2(r.end.x - 19.0, r.position.y + 20.0), 9.0, color)
		Kit.text(self, Vector2(x, r.position.y + 56.0), sub, P.FS_CAPTION, P.INK_MID, false, w)
		var tag := Kit.text(self, Vector2(x, r.position.y + 81.0), layer, P.FS_CAPTION, ink, false, -1.0, P.display()) + 10.0
		if not gone and w - tag > 24.0:
			Ink.draw_bar(self, Rect2(x + tag, r.position.y + 67.0, w - tag, 12.0), k, color)


## 右边顶上那一块：大一点的像、名字、几岁、脾气、想要什么、这会儿在干嘛
class Head extends Control:
	const H := 172.0
	var face: Texture2D
	var d: Dictionary
	var title := ""
	var lines: Array = []
	var color := P.QING
	var also := ""             ## 对门和这位处到第几层
	var also_color := P.MEI

	func _init(content: Dictionary, def: Dictionary, life: Array, tie: Array, age: int, doing: String, c: Color) -> void:
		d = def
		face = Book.face(content, def, age)
		title = Book.called(def, age)
		var busy := life.size() <= 2 and int(tie[3]) == 0
		lines = ["%d 岁，%s" % [Book.years(def, age), str(def.kin)], "、".join(PackedStringArray(def.temper)), "想" + str(def.want), ("这会儿" if busy else "") + doing]
		color = c
		custom_minimum_size = Vector2(0, H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(2, 4, 158, 158)
		Paper.sheet(get_canvas_item(), r, Color(str(d.top)).lerp(P.PAPER_HI, 0.72), P.INK, color, Vector2(5, 6), 3.0)
		if face != null:
			draw_texture_rect(face, Rect2(r.position + Vector2(3, 5), Vector2(152, 152)), false)
		var x := 186.0
		var w := Kit.text(self, Vector2(x, 40.0), title, P.FS_H, P.INK, false, size.x - x, P.serif())
		if also != "":
			Kit.text(self, Vector2(x + w + 14.0, 38.0), also, P.FS_CAPTION, also_color.darkened(0.12), false, size.x - x - w - 14.0, P.display())
		for i in lines.size():
			Kit.text(self, Vector2(x, 74.0 + i * 30.0), str(lines[i]), P.FS_CAPTION, P.INK if i == lines.size() - 1 else P.INK_MID, false, size.x - x)


## 交情那一行：第几层、走了几成、再往上多一样什么
class Bond extends Control:
	var k := 0.0
	var layer := ""
	var next := ""
	var color := P.QING

	func _init(content: Dictionary, def: Dictionary, tie: Array, gone: bool, c: Color) -> void:
		color = c
		k = Book.share(content, tie)
		var names: Array = Book.book(content).names
		var lv := int(tie[1])
		layer = str(names[lv])
		if not gone and lv < 4:
			var up := maxi(lv + 1, 2)
			next = "%s：%s" % [str(names[up]), str(def.gives[str(up)].text)]
		elif lv >= 2:
			next = str(def.gives[str(lv)].text)
		custom_minimum_size = Vector2(0, 40)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var x := 4.0
		x += Kit.text(self, Vector2(x, 30.0), layer, P.FS_LABEL, color.darkened(0.12), false, -1.0, P.display()) + 14.0
		Ink.draw_bar(self, Rect2(x, 11.0, 190.0, 18.0), k, color)
		x += 208.0
		Kit.text(self, Vector2(x, 29.0), next, P.FS_CAPTION, P.INK_MID, false, size.x - x)


## 一张写着几行事的纸：几岁那年、出了什么、跟你什么关系（Book.touch）。和你有关的那几行是你的颜色，闹别扭的是红的
class Sheet extends PanelContainer:
	## more：还有更早的，标题那行右头摆一个「从头看」
	func _init(title: String, rows: Array, c: Color, more := Callable()) -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var none := StyleBoxEmpty.new()
		none.content_margin_left = 18
		none.content_margin_right = 20
		none.content_margin_top = 12
		none.content_margin_bottom = 18
		add_theme_stylebox_override("panel", none)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		add_child(box)
		var top := HBoxContainer.new()
		box.add_child(top)
		Kit.label(top, title, P.FS_LABEL, c.darkened(0.12)).add_theme_font_override("font", P.display())
		if more.is_valid():
			var b := Button.new()
			b.text = "从头看"
			b.flat = true
			b.focus_mode = Control.FOCUS_NONE
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			b.add_theme_font_size_override("font_size", P.FS_CAPTION)
			for k in ["normal", "hover", "pressed", "focus"]:
				b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
			for k in ["font_color", "font_hover_color", "font_pressed_color"]:
				b.add_theme_color_override(k, P.INK_MID)
			b.pressed.connect(more)
			top.add_child(b)
		for x in rows:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			box.add_child(row)
			var ink: Color = {"you": c.darkened(0.2), "cold": Color("#B4341F"), "ta": (P.QING if c == P.MEI else P.MEI).darkened(0.2)}.get(str(x[2]), P.INK)
			var when := Kit.label(row, "%d 岁" % int(x[0]), P.FS_CAPTION, P.INK_MID)
			when.autowrap_mode = TextServer.AUTOWRAP_OFF
			when.custom_minimum_size.x = 66
			when.size_flags_horizontal = Control.SIZE_FILL
			when.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			var side := VBoxContainer.new()
			side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			side.add_theme_constant_override("separation", -4)
			row.add_child(side)
			var lines: Array = [when, Kit.label(side, str(x[1]), P.FS_CAPTION, ink)]
			if x.size() > 3 and str(x[3][0]) != "":  # 跟我什么关系：里头有我的缘故的写成我的颜色
				lines.append(Kit.label(side, ("有你的缘故：" if x[3][1] else "") + str(x[3][0]), P.FS_CAPTION, c.darkened(0.2) if x[3][1] else P.INK_MID))
			for l in lines:
				l.add_theme_constant_override("line_spacing", -4)

	func _draw() -> void:
		Paper.sheet(get_canvas_item(), Rect2(Vector2(2, 2), size - Vector2(8, 10)), P.PAPER_HI, P.INK, P.SHADE, Vector2(4, 5), 2.2)
