extends "res://scripts/pursuit/part.gd"
## 家（服务器那头是 server/src/part_home.ts、nest.ts，docs/HOME.md 第七节）：挣了钱，一样一样往屋里添。
## 点一样，底下出来能做的：钱够了「搬回来」，不够就「攒着它」，到了数自己搬；也能送进 TA 屋里，往 TA 攒的那份里添一把。
## 搬进来的东西 3D 里当场摆上（world3d/nest3d.gd），边上递一张小卡。墙上挂哪几件作品也在这儿挑。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Money := preload("res://scripts/ui/money.gd")
const Bits := preload("res://scripts/pursuit/free_bits.gd")
const Ink := preload("res://scripts/pursuit/free_ink.gd")
const T := preload("res://scripts/pursuit/free_text.gd")
const PaintArt := preload("res://scripts/pursuit/paint_art.gd")
const Nest := preload("res://scripts/world3d/nest3d.gd")
const SHEET := "res://art/nest/sheet.png"   ## 每样东西一格（tools/shots/nest_sheet.gd）。用到再读
const CELL := 192
const COLS := 8
const SHOPS := [["", "挑给我的"], ["book", "念书"], ["music", "音乐"], ["art", "画画"], ["sport", "跑跳"], ["live", "吃喝花草"], ["cozy", "舒坦"], ["folk", "街坊给的"], ["wall", "墙上"], ["house", "房子"]]
const PICKS := 8          ## 「挑给我的」摆几样
const CARD_SECS := 7.0
const HOMES := {"building": "老楼", "newhome": "新楼", "compound": "大院", "villa": "洋楼"}   ## 搬家那张整屏的卡：照片用 keyart/home_*.jpg
const SETTLE := 30        ## 几岁那道关要安家

var _shop := ""
var _hers := false        ## 看的是 TA 屋里
var _pick := ""           ## 点开的那样
var _seen := -1           ## 说到第几件了
var _cards: Array = []    ## 等着递进来的小卡
var _sheet: Texture2D
var _half := ""           ## 说过「攒到一半」的那样
var _stage := 0           ## 摆的是哪一个舞台：换了世界要重摆一回


func tab() -> Dictionary:
	return {} if now.is_empty() or not now.has(_me()) else {"mark": "家", "name": "家", "sub": str(_rank(_me()).get("name", ""))}


func note() -> Dictionary:
	var w: Array = T.list(_of(_me()).get("want"))
	if w.is_empty():
		return {}
	var d := thing(str(w[0]))
	return {"title": "攒%s" % d.name, "pct": clampi(int(100.0 * (_saved(w) + maxf(_money(), 0.0)) / price(_me(), d)), 0, 99)} if not d.is_empty() else {}


# ---------- 数 ----------

func _me() -> String:
	return str(ui.m.my_role)


func _you() -> String:
	return ui._other()


func _of(role: String) -> Dictionary:
	return T.dict(now.get(role))


func _nest() -> Dictionary:
	return T.dict(ui.m.content.get("nest"))


func things() -> Array:
	return T.list(_nest().get("items"))


func thing(id: String) -> Dictionary:
	for d: Dictionary in things():
		if str(d.id) == id:
			return d
	return {}


## 要多少钱。房子拿手上那套抵一部分，服务器算好了给
func price(role: String, d: Dictionary) -> float:
	return float(T.dict(_of(role).get("price")).get(str(d.id), d.price))


func _money() -> float:
	return float(T.dict(ui.m.last_world.get("money")).get(_me(), 0.0))


func _saved(w: Array) -> float:
	return float(w[1]) + float(w[2])


func _rank(role: String) -> Dictionary:
	var ranks := T.list(_nest().get("ranks"))
	var k := int(_of(role).get("rank", 0))
	return ranks[k] if k < ranks.size() else {}


func _known() -> bool:
	return "p_known" in ui._flags() and not bool(now.get("shared", false))


## 这样东西这会儿什么光景：[写什么, 要紧不要紧]。买得了的是空的
func why(role: String, id: String) -> String:
	return str(T.dict(_of(role).get("no")).get(id, ""))


## 挑给我的：正攒着的头一个；然后是钱够得着、我练的那几样用得上的；再往后摆两样大的，当个盼头
func picks(role: String) -> Array:
	var mine: Dictionary = ui.mine if role == _me() else ui.theirs
	var want := str(T.list(_of(role).get("want", [""]))[0])
	var can: Array = []
	var far: Array = []
	var house := {}   # 往上一处房子：摆在末一个，当个盼头
	for d: Dictionary in things():
		if str(d.id) == want or why(role, str(d.id)) != "":
			continue
		var v := float(d.nice) * 0.012
		for x: String in T.dict(d.get("x")):
			for h: Dictionary in T.list(T.dict(ui.m.content.get("pursuits")).get("list")):
				if str(h.id) == x or str(h.line) == x:
					v = maxf(v, float(d.x[x]) * (1.0 + T.level(mine, str(h.id))))
		if d.has("house"):
			if house.is_empty() or price(role, d) < price(role, house):
				house = d
			continue
		if float(d.price) <= maxf(_money(), 3.0):
			can.append([v, d])
		else:
			far.append([v, d])
	var by := func(a: Array, b: Array) -> bool: return a[0] > b[0]
	can.sort_custom(by)
	far.sort_custom(by)
	var out: Array = []
	if want != "":
		out.append(thing(want))
	out += can.slice(0, 5).map(func(a: Array) -> Dictionary: return a[1])
	var near := far.filter(func(a: Array) -> bool: return float(a[1].price) < 30.0)
	var big := far.filter(func(a: Array) -> bool: return float(a[1].price) >= 30.0)
	out += near.slice(0, maxi(0, PICKS - 2 - out.size())).map(func(a: Array) -> Dictionary: return a[1])
	out += big.slice(0, PICKS - out.size()).map(func(a: Array) -> Dictionary: return a[1])
	for a: Array in can.slice(5) + near:
		if out.size() < PICKS and not a[1] in out:
			out.append(a[1])
	if not house.is_empty():
		out = out.slice(0, PICKS - 1) + [house]
	return out


# ---------- 那一页 ----------

func fill(box: VBoxContainer) -> void:
	var c: Color = ui._color()
	if bool(now.get("shared", false)) or _shop == "wall":
		_hers = false
	var role := _you() if _hers else _me()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	if not bool(now.get("shared", false)) and "p_known" in ui._flags():
		for x: Array in [[false, "我屋里"], [true, "%s屋里" % ui._name()]]:
			var b := Bits.Pick.new(str(x[1]), 0, P.role_color(_you()) if x[0] else c, _hers == x[0])
			b.pressed.connect(func():
				_hers = x[0]
				_pick = ""
				ui.refill())
			row.add_child(b)
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(gap)
	var all: bool = ui.first.open("shops") or not T.list(_of(_me()).get("own")).is_empty()
	if not all:
		_shop = ""
	for x: Array in SHOPS:
		if not all or x[0] == "wall" and _hers or x[0] == "house" and ui._age() < 24:
			continue
		var b := Bits.Pick.new("挑给 TA 的" if x[0] == "" and _hers else str(x[1]), 0, c, _shop == x[0])
		b.pressed.connect(func():
			_shop = str(x[0])
			_pick = ""
			ui.refill())
		row.add_child(b)
	row.visible = row.get_child_count() > 0
	box.add_child(_Sum.new(self, role))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 2)
	box.add_child(grid)
	if _shop == "wall":
		_fill_wall(box, grid)
		return
	var list: Array = picks(role) if _shop == "" else things().filter(func(d: Dictionary) -> bool: return str(d.shop) == _shop)
	for d: Dictionary in list:
		grid.add_child(_Thing.new(self, d, role))
	for i in posmod(-list.size(), 4):
		var pad := Control.new()
		pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(pad)


func _fill_wall(box: VBoxContainer, grid: GridContainer) -> void:
	var hang: Array = T.list(_of(_me()).get("hang")).map(func(v: Variant) -> int: return int(v))
	var pin := int(_of(_me()).get("pin", -1))
	var works: Array = T.list(ui.m.life.get("works") if ui.m.life is Dictionary else []).filter(func(w: Dictionary) -> bool:
		var h: Dictionary = T.hobby(ui.m.content, str(w.p))
		return str(w.get("by", "")) == _me() and (str(h.get("line", "")) in ["paint", "sport", "study", "music", "read"] or str(w.p) in ["photo", "ink"]))
	works.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ka := hang.find(int(a.id))
		var kb := hang.find(int(b.id))
		return (ka if ka >= 0 else 99) < (kb if kb >= 0 else 99) or ka == kb and int(a.q) > int(b.q))
	for w: Dictionary in works.slice(0, 12):
		var up := int(w.id) in hang
		var b := _Frame.new(str(w.title), "%s · %d 岁" % [str(T.hobby(ui.m.content, str(w.p)).get("name", "")), int(w.get("age", 0))], T.stars(int(w.get("q", 60))), "摆在最当中" if int(w.id) == pin else ("挂着" if up else "点一下挂在当中"), ui._color(), int(w.id) == pin)
		b.pressed.connect(func():
			send({"pin": int(w.id)})
			ui.m.juice.cue("settle", -6.0))
		grid.add_child(b)
	for i in posmod(-mini(works.size(), 12), 4):
		var pad := Control.new()
		pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(pad)
	if works.is_empty():
		Kit.label(box, "墙还空着。画一张画、拿一张奖状、写成一首歌，自己就挂上去了。", P.FS_BODY, P.INK_MID)


func open_thing(id: String) -> void:
	_pick = "" if _pick == id else id
	ui.m.juice.cue("page", -12.0)
	ui.refill()


## 点开那样以后，底下能按的：[写什么, 发什么, 要紧的那个]
func acts(d: Dictionary, role: String) -> Array:
	var id := str(d.id)
	var out: Array = []
	var cost := price(role, d)
	var house := d.has("house")
	var w := T.list(_of(role).get("want"))
	var on := not w.is_empty() and str(w[0]) == id
	var left := maxf(0.0, cost - (_saved(w) if on else 0.0))
	if role == _me():
		if id == str(_of(role).get("past", "")) or d.has("folk"):   # 上辈子留下的、街坊给的，不卖
			return []
		if id in T.list(_of(role).get("own")):
			return [["卖了，得 %s" % Money.text(maxf(0.5, snappedf(cost * 0.4, 0.5))), {"sell": id}, false]]
		if why(role, id) == "":
			if _money() >= left:
				out.append(["搬过去" if house else "搬回来", {"buy": id}, true])
			elif on:
				out.append(["不攒了", {"want": ""}, false])
			else:
				out.append(["攒着它", {"want": id}, true])
		if _known() and why(_you(), id) == "" and _money() >= cost and not on and not house:
			out.append(["送%s" % ui._name(), {"gift": id}, false])
	elif on:
		if _money() >= 1.0:
			var some := snappedf(minf(maxf(1.0, left * 0.34), _money()), 0.1)
			if _money() >= left:
				out.append(["给添齐", {"chip": left}, true])
			if some < left:
				out.append(["添 %s" % Money.text(some), {"chip": some}, false])
	elif why(role, id) == "" and _money() >= cost and not house:
		out.append(["送%s" % ui._name(), {"gift": id}, true])
	return out


func act(body: Dictionary) -> void:
	send(body)
	_pick = ""
	ui.m.juice.cue("coin" if body.has("buy") or body.has("gift") or body.has("chip") else "settle", -4.0)
	if body.has("buy") and (_home_here() or thing(str(body.buy)).has("house")):
		ui.m._close_modal()   # 人就在屋里：让开，看着它落下来
	else:
		ui.refill()


func _home_here() -> bool:
	return ui.m.world != null and str(ui.m.world.scene.get("id", "")) == str(_of(_me()).get("at", "-"))


## 灰着的、要提醒的那句
func hint(d: Dictionary, role: String) -> String:
	var no := why(role, str(d.id))
	if no != "":
		return no
	var age: int = ui._age()
	if role == _me() and age >= 24 and age < SETTLE and float(d.price) >= 12.0:
		return "离安家还有 %d 年，留个数" % (SETTLE - age)
	return ""


# ---------- 来了新的一份 ----------

## 墙上那张画：这台手机上画过、存着的就用那一张
func picture(w: Dictionary) -> Texture2D:
	var path := PaintArt.path_of(ui.m, w)
	if path == "" or not (PaintArt._tex.has(path) or FileAccess.file_exists(path)):
		return null
	if PaintArt._tex.get(path) == null:
		var img := Image.load_from_file(path)
		if img == null:
			return null
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	return PaintArt._tex[path]


func on_state(_was: Dictionary) -> void:
	Nest.picture = picture
	var fresh := ""
	var news := T.list(now.get("news"))
	var top := int(news[-1].n) if not news.is_empty() else 0
	if _seen < 0 or top < _seen:   # 刚进门：以前的不再说一遍
		_seen = top
	for x: Dictionary in news:
		if int(x.n) <= _seen:
			continue
		_seen = int(x.n)
		if str(x.kind) in ["buy", "gift", "pass", "folk"]:
			fresh = str(x.get("id", ""))
		_tell(x)
	_put(fresh)
	var n := note()
	if n.is_empty() or int(n.pct) < 40:
		_half = ""
	elif int(n.pct) >= 50 and int(n.pct) < 95 and _half != str(n.title) and not _was.is_empty():
		_half = str(n.title)
		ui.tell("%s，过半了" % n.title)
	if ui.m.modal.visible and ui._page == key and ui.m.modal_body.get_node_or_null(NodePath(ui.BOX)) != null:
		ui.refill()


func _put(fresh := "") -> void:
	if ui.m.world != null and ui.m.world.get("stage3d") != null:
		_stage = ui.m.world.stage3d.get_instance_id()
		ui.m.world.stage3d.nest(now, fresh)


func _tell(x: Dictionary) -> void:
	var d := thing(str(x.get("id", "")))
	var name := str(d.get("name", ""))
	var kind := str(x.kind)
	var mine := str(x.role) == _me()
	var by_me := str(x.get("by", "")) == _me()
	var who: String = ui._name()
	if kind == "sold":
		if mine:
			ui.m._toast("%s卖了，%s" % [name, Money.signed_text(float(x.get("amt", 0)))])
		return
	if kind == "move" and (mine or bool(now.get("shared", false))):
		_moved(d, str(x.text))
		return
	if not mine and not by_me and not bool(now.get("shared", false)):
		if kind == "move":
			ui.tell("%s搬家了：%s" % [who, name])
		if kind == "buy":
			ui.tell("%s屋里添了%s" % [who, name])
		elif kind == "folk":
			ui.tell("%s屋里多了%s" % [who, name])
		elif kind == "rank":
			ui.tell("%s的屋子：%s" % [who, str(_rank(_you()).get("name", ""))])
		return
	var head := {"past": "上辈子留下的", "folk": "街坊送来的" if mine else "街坊送%s的" % who, "buy": "搬回来了", "gift": "%s送来的" % who, "pass": "%s搬过来的" % who, "chip": "%s添了 %s" % [who, Money.text(float(x.get("amt", 0)))], "rank": "屋里"}.get(kind, "") as String
	if by_me and not kind in ["buy", "past", "folk"]:
		head = {"gift": "给%s送到了" % who, "pass": "给%s搬过去了" % who, "chip": "给%s添了 %s" % [who, Money.text(float(x.get("amt", 0)))]}.get(kind, head)
	elif kind == "buy" and not mine:
		head = "%s搬回来的" % who
	var up := ""
	if x.has("rank") and (mine or bool(now.get("shared", false))):
		up = str(T.dict(T.list(_nest().get("ranks"))[int(x.rank)]).get("name", ""))
	_cards.append([head, name if name != "" else up, str(x.get("text", "")) if mine or kind == "chip" or not by_me else str(d.get("does", "")) + "。", str(d.get("id", "")), up if name != "" else "", P.role_color(str(x.get("by", x.role)))])


func tick(_delta: float) -> void:
	var m: Node = ui.m
	if m.world != null and m.world.get("stage3d") != null and m.world.stage3d.get_instance_id() != _stage and not now.is_empty():
		_put()   # 换了世界（搬家、重连）：屋里的重摆一回
	if _cards.is_empty() or is_instance_valid(ui._shown) or m.modal.visible or m.screen.visible or m.fx.is_busy():
		return
	var c: Array = _cards.pop_front()
	var b := _Card.new(self, c)
	ui._shown = b
	ui._low_at = INF
	ui.add_child(b)
	var at := Vector2(ui.SIDE + Kit.safe_sides(ui).x, clampf(m.hud.left_end() + 26.0, 0.0, ui.size.y - ui.BOTTOM - ui.KEY.y - b.size.y - 24.0))
	b.position = at + Vector2(-b.size.x - 60.0, 0)
	b.rotation = -0.02
	b.create_tween().tween_property(b, "position", at, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	m.juice.cue("stamp" if c[4] != "" or c[3] == "" else "settle", -5.0)
	if m.tandem != null:
		m.tandem.buzz(24)
	ui._go_away(b, CARD_SECS)


## 搬家：整屏一张
func _moved(d: Dictionary, line: String) -> void:
	var at := str(d.get("house", ""))
	var pages: Array = [
		["@photos", 0, [{"art": "home_" + at, "cap": str(HOMES.get(at, "")), "from": [0.0, 0.0, 1.0]}]],
		["%d 岁" % ui._age(), 36, Color(P.PAPER, 0.7)],
		["搬家了", 132, P.PAPER],
		[str(d.get("name", "")), 38, ui._color().lightened(0.22)],
		["@rule", 0, Color(P.PAPER, 0.3)]]
	for s: String in line.trim_suffix("。").split("。"):
		pages.append([s + "。", 32, Color(P.PAPER, 0.85)])
	ui.m.fx.era_cards([pages])
	ui.m.juice.cue("seal", -2.0)


## 那样东西的小图
func icon(ci: CanvasItem, id: String, r: Rect2, tint := Color.WHITE) -> void:
	if _sheet == null:
		_sheet = load(SHEET)
	var list := things()
	for i in list.size():
		if str(list[i].id) == id:
			ci.draw_texture_rect_region(_sheet, r, Rect2(Vector2(i % COLS, i / COLS) * CELL, Vector2(CELL, CELL)), tint)
			return


# ---------- 小部件 ----------

## 一样东西一张票。点一下打开，底下换成能按的
class _Thing extends BaseButton:
	const H := 232.0
	var part: RefCounted
	var d: Dictionary
	var role := ""
	var no := ""
	var own := false
	var on := false       ## 正攒着
	var have := 0.0       ## 攒了几成
	var open := false
	var color := P.QING

	func _init(p: RefCounted, def: Dictionary, r: String) -> void:
		part = p
		d = def
		role = r
		color = P.role_color(r)
		no = p.why(r, str(d.id))
		own = str(d.id) in T.list(p._of(r).get("own"))
		var w: Array = T.list(p._of(r).get("want"))
		on = not w.is_empty() and str(w[0]) == str(d.id)
		if on:
			have = clampf((p._saved(w) + (maxf(p._money(), 0.0) if r == p._me() else 0.0)) / p.price(r, d), 0.0, 1.0)
		open = p._pick == str(d.id)
		custom_minimum_size = Vector2(0, H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_NONE
		accessibility_name = "%s，%s，%s" % [d.name, Money.text(p.price(r, d)), d.does]
		pressed.connect(p.open_thing.bind(str(d.id)))
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		if open:
			var row := HBoxContainer.new()
			row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			row.offset_top = -84.0
			row.offset_bottom = -18.0
			row.offset_left = 16.0
			row.offset_right = -20.0
			row.add_theme_constant_override("separation", 6)
			add_child(row)
			for a: Array in p.acts(d, r):
				row.add_child(_Act.new(str(a[0]), color, bool(a[2]), p.act.bind(a[1])))

	func _draw() -> void:
		var r := Rect2(Vector2(3, 8), size - Vector2(12, 18))
		var shut := no != "" and not own
		Paper.sheet(get_canvas_item(), r, P.PAPER_DARK if shut else P.PAPER_HI, P.INK if not shut else P.INK_SOFT, color if open or on or is_hovered() else P.SHADE, Vector2(5, 6), 3.0)
		part.icon(self, str(d.id), Rect2(r.position + Vector2(8, 8), Vector2(128, 128)), Color(1, 1, 1, 0.45) if shut else Color.WHITE)
		var x := r.position.x + 146.0
		var w := r.end.x - x - 14.0
		var fs := P.FS_BODY
		while fs > P.FS_CAPTION and Ink.width(P.serif(), str(d.name), fs) > w:
			fs -= 1
		Kit.text(self, Vector2(x, r.position.y + 46.0), str(d.name), fs, P.INK if not shut else P.INK_MID, false, w, P.serif())
		var tag := Money.text(float(d.price) if shut else part.price(role, d))
		if d.has("folk"):
			tag = "在架子上" if own else "买不来"
		elif own:
			tag = "上辈子的" if str(d.id) == str(part._of(role).get("past", "")) else "在屋里了"
		var tw := Ink.width(P.display(), tag, P.FS_CAPTION) + 20.0
		draw_rect(Rect2(x - 2.0, r.position.y + 62.0, tw, 34.0), Color(P.LAMP, 0.85) if not own and not shut else (color if own else P.PAPER))
		Kit.text(self, Vector2(x + 8.0, r.position.y + 88.0), tag, P.FS_CAPTION, P.PAPER_HI if own else (P.INK if not shut else P.INK_MID), false, -1.0, P.display())
		if on:
			Ink.draw_bar(self, Rect2(x, r.position.y + 108.0, w - 4.0, 15.0), have, color)
		elif part._home_nice(d) != "":
			Kit.text(self, Vector2(x, r.position.y + 122.0), part._home_nice(d), P.FS_CAPTION, color.darkened(0.1) if not shut else P.INK_MID, false, w, P.display())
		if open and get_child_count() > 0 and get_child(0).get_child_count() > 0:
			return
		Kit.hair(self, Vector2(r.position.x + 16.0, r.position.y + 142.0), Vector2(r.end.x - 16.0, r.position.y + 142.0))
		var tip: String = part.hint(d, role) if open or shut else ""
		draw_multiline_string(P.font(), Vector2(r.position.x + 18.0, r.position.y + 170.0), tip if tip != "" and not own else str(d.does), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 32.0, P.FS_CAPTION, 2, P.INK if not shut else P.INK_MID)


class _Act extends BaseButton:
	var title := ""
	var color := P.QING
	var big := false

	func _init(t: String, c: Color, main: bool, on_press: Callable) -> void:
		title = t
		color = c
		big = main
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_NONE
		accessibility_name = t
		pressed.connect(on_press)
		button_down.connect(queue_redraw)

	func _draw() -> void:
		var r := Rect2(Vector2(1, 3 if button_pressed else 0), size - Vector2(6, 8))
		Paper.sheet(get_canvas_item(), r, color if big else P.PAPER_HI, P.INK, P.SHADE, Vector2(3, 4), 2.6)
		var fs := P.FS_LABEL
		while fs > 20 and Ink.width(P.display(), title, fs) > r.size.x - 14.0:
			fs -= 1
		Kit.text(self, Vector2(r.position.x + (r.size.x - Ink.width(P.display(), title, fs)) / 2.0, r.get_center().y + fs * 0.36), title, fs, P.PAPER_HI if big else P.INK, false, -1.0, P.display())


## 这间屋几分、到哪一等了，离下一等还差多少；右边是兜里的钱
class _Sum extends Control:
	var part: RefCounted
	var role := ""

	func _init(p: RefCounted, r: String) -> void:
		part = p
		role = r
		custom_minimum_size = Vector2(0, 84)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var v: Dictionary = part._of(role)
		var name := str(part._rank(role).get("name", ""))
		var x := 12.0
		x += Kit.text(self, Vector2(x, 38.0), name, P.FS_H, P.INK, false, -1.0, P.serif()) + 18.0
		var n: int = T.list(v.get("put")).size()
		Kit.text(self, Vector2(x, 36.0), "自己添了 %d 样%s" % [n, "，墙上挂着 %d 件" % T.list(v.get("hang")).size() if not T.list(v.get("hang")).is_empty() else ""], P.FS_CAPTION, P.INK_MID)
		var nx := int(v.get("next", 0))
		var bar := Rect2(12.0, 54.0, size.x * 0.42, 18.0)
		Ink.draw_bar(self, bar, float(v.get("score", 0)) / nx if nx > 0 else 1.0, P.role_color(role))
		var ranks := T.list(part._nest().get("ranks"))
		var k := int(v.get("rank", 0))
		Kit.text(self, Vector2(bar.end.x + 18.0, 72.0), "再添 %d 分，%s" % [maxi(1, nx - int(v.get("score", 0))), str(ranks[k + 1].name)] if nx > 0 and k + 1 < ranks.size() else "哪样都不缺了", P.FS_CAPTION, P.INK, false, -1.0, P.display())
		Kit.text(self, Vector2(size.x - 10.0, 38.0), "兜里 " + Money.held(maxf(part._money(), 0.0)), P.FS_BODY, P.INK, true, -1.0, P.display())
		var w: Array = T.list(v.get("want"))
		if not w.is_empty():
			var other := float(w[2])
			var s := "正攒%s" % str(part.thing(str(w[0])).get("name", ""))
			if other > 0.0:
				s += "，%s放了 %s" % [part.ui._name() if role == part._me() else "你", Money.text(other)]
			Kit.text(self, Vector2(size.x - 10.0, 72.0), s, P.FS_CAPTION, P.INK_MID, true)


class _Frame extends BaseButton:
	var title := ""
	var sub := ""
	var stars := 0
	var state := ""
	var color := P.QING
	var mid := false

	func _init(t: String, s: String, n: int, st: String, c: Color, top: bool) -> void:
		title = t
		sub = s
		stars = n
		state = st
		color = c
		mid = top
		custom_minimum_size = Vector2(0, 172)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_NONE
		accessibility_name = "%s，%s" % [t, st]

	func _draw() -> void:
		var r := Rect2(Vector2(3, 8), size - Vector2(12, 18))
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, color if mid else P.SHADE, Vector2(5, 6), 3.0)
		var w := r.size.x - 36.0
		var fs := P.FS_BODY
		while fs > P.FS_CAPTION and Ink.width(P.serif(), title, fs) > w:
			fs -= 1
		Kit.text(self, r.position + Vector2(18.0, 42.0), title, fs, P.INK, false, w, P.serif())
		Kit.text(self, r.position + Vector2(18.0, 74.0), sub, P.FS_CAPTION, P.INK_MID, false, w)
		for i in 5:
			Ink.draw_star(self, r.position + Vector2(30.0 + i * 27.0, 100.0), 11.0, i < stars)
		Kit.text(self, r.position + Vector2(18.0, 140.0), state, P.FS_CAPTION, color if state != "点一下挂在当中" else P.INK_MID, false, w, P.display())


## 东西进门：从左边递进来的一张小卡
class _Card extends Control:
	const W := 520.0
	var part: RefCounted
	var c: Array

	func _init(p: RefCounted, card: Array) -> void:
		part = p
		c = card
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tw := W - (190.0 if c[3] != "" else 48.0)
		var lines := P.font().get_multiline_string_size(str(c[2]), HORIZONTAL_ALIGNMENT_LEFT, tw, P.FS_CAPTION).y
		size = Vector2(W, maxf(176.0 if c[3] != "" else 0.0, 112.0 + lines) + (52.0 if c[4] != "" else 0.0))

	func _draw() -> void:
		Paper.sheet(get_canvas_item(), Rect2(Vector2.ZERO, size), P.PAPER_HI, P.INK, c[5], Vector2(5, 7), 3.4)
		Paper.tape(self, Vector2(size.x / 2.0, 2.0), 130.0)
		var x := 24.0
		if c[3] != "":
			part.icon(self, str(c[3]), Rect2(14.0, 18.0, 144.0, 144.0))
			x = 168.0
		Kit.text(self, Vector2(x, 44.0), str(c[0]), P.FS_CAPTION, c[5], false, -1.0, P.display())
		Kit.text(self, Vector2(x, 86.0), str(c[1]), P.FS_H, P.INK, false, W - x - 20.0, P.serif())
		draw_multiline_string(P.font(), Vector2(x, 98.0 + P.font().get_ascent(P.FS_CAPTION)), str(c[2]), HORIZONTAL_ALIGNMENT_LEFT, W - x - 22.0, P.FS_CAPTION, -1, P.INK_MID)
		if c[4] != "":
			draw_rect(Rect2(14.0, size.y - 52.0, W - 28.0, 38.0), Color(P.LAMP, 0.85))
			Kit.text(self, Vector2(26.0, size.y - 24.0), "屋里到了这一等：%s" % c[4], P.FS_CAPTION, P.INK, false, W - 52.0, P.display())


## 票上那行短的：帮哪样多快几成，或者歇着多缓多少
func _home_nice(d: Dictionary) -> String:
	var top := ""
	var v := 0.0
	for x: String in T.dict(d.get("x")):
		if float(d.x[x]) > v:
			v = float(d.x[x])
			var n := str(T.hobby(ui.m.content, x).get("name", ""))
			top = n if n != "" else ("念书" if x == "study" else str(T.line(ui.m.content, x).get("name", "")))
	if top != "":
		return "%s +%d%%" % [top, roundi(v * 100.0)]
	if d.has("house"):
		return "旧房抵掉了" if price(_me(), d) < float(d.price) and not _hers and why(_me(), str(d.id)) == "" else "东西跟着搬"
	return "屋里 +%d 分" % int(d.nice)
