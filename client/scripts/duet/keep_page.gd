extends Control
## 「留一天」的挑选页（docs/KEEP.md）：一章过完，桌上摆开那几年的几张相片，挑一张，装进信封。
## 装好以后等一句话：留的是不是同一天。是，两个圆合上；不是，只说不是，TA 留的哪天不说。
## 自己不碰规则，也不发消息：挑定了喊 kept，看完了喊 closed。是不是同一天由外头（keep_ui.gd）喂 tell()。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Print := preload("res://scripts/duet/keep_print.gd")

signal kept(turn: int)
signal closed(skipped: bool)
signal cue(name: String, db: float)

const CARD := Vector2(432, 456)
const GAP := 26.0
const DROP := 0.32
const TILTS := [-2.4, 1.3, -1.1, 2.2]
const POCKET := Vector2(470, 270)   ## 信封
const APART := 292.0                ## 两只信封各离正中多远
const MEET := 0.75                  ## 是同一天：两只信封并到一处要多久，相片再升起来
const SEAL := 0.75                  ## 相片落进信封多久
const LINGER := 9.0                 ## 没人碰，这么久自己收
const HOLD := 1.6                   ## 说完那句话至少留这么久才许点掉

var them := "TA"
var me := "qing"
var ch := 0
var head := ""
var prints: Array = []
var picked: Print = null
var ta := false            ## TA 已经留过了
var end := false           ## 这辈子已经走完了：补完就翻
var same: Variant = null   ## 是不是同一天；还不知道是 null
var _t := 0.0
var _sent := -1.0          ## 装信封开始多久了
var _told := -1.0          ## 知道是不是同一天以后多久了
var _go: Button
var _skip: Button
var _from := Vector2.ZERO
var _out := false


## days 是服务器摆的那几天；photos 和它一样长，没有相片的是 null
func _init(p_me: String, p_them: String, p_ch: int, p_head: String, days: Array, photos: Array, art: Texture2D) -> void:
	me = p_me
	them = p_them
	ch = p_ch
	head = p_head
	theme = Kit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i in days.size():
		var pr := Print.new()
		pr.set_day(days[i], photos[i], art, i)
		pr.toggle_mode = true
		pr.tilt = TILTS[i % TILTS.size()]
		pr.size = CARD
		pr.pressed.connect(_choose.bind(pr))
		add_child(pr)
		prints.append(pr)
	_go = Kit.button(self, "就留这一天", _keep)
	Kit.make_primary(_go)
	_go.autowrap_mode = TextServer.AUTOWRAP_OFF
	_go.visible = false
	_skip = Kit.button(self, "先不留", _leave)
	Kit.make_quiet(_skip)
	for st in ["font_color", "font_hover_color", "font_pressed_color"]:
		_skip.add_theme_color_override(st, Color(P.PAPER, 0.8 if st == "font_color" else 1.0))
	_skip.autowrap_mode = TextServer.AUTOWRAP_OFF


func _ready() -> void:
	resized.connect(_fit)
	_fit()


## 四张一排，屏幕窄了一起缩
func _k() -> float:
	var sides := Kit.safe_sides(self)
	var room := size.x - sides.x - sides.y - 120.0
	return minf(1.0, room / (CARD.x * prints.size() + GAP * (prints.size() - 1)))


func _fit() -> void:
	var k := _k()
	var w := (CARD.x * prints.size() + GAP * (prints.size() - 1)) * k
	var x := (size.x - w) / 2.0
	for i in prints.size():
		var pr: Print = prints[i]
		if pr == picked and _sent >= 0.0:
			continue
		pr.scale = Vector2.ONE * k
		pr.position = Vector2(x + i * (CARD.x + GAP) * k, _row_y(k) + (18.0 if i % 2 == 1 else 0.0))
	_go.reset_size()
	_go.position = Vector2((size.x - _go.size.x) / 2.0, size.y - _go.size.y - 70.0)
	_skip.reset_size()
	_skip.position = Vector2(size.x - Kit.safe_sides(self).y - _skip.size.x - 60.0, size.y - _skip.size.y - 70.0)


func _row_y(k: float) -> float:
	return size.y * 0.5 - CARD.y * k * 0.5 + 6.0


func _choose(pr: Print) -> void:
	if _sent >= 0.0:
		return
	picked = pr
	for other: Print in prints:
		other.set_pressed_no_signal(other == pr)
		other.dim = 0.0 if other == pr else 1.0
		other.queue_redraw()
	_go.visible = true
	_fit()
	cue.emit("tap", -4.0)


func _keep() -> void:
	if picked == null or _sent >= 0.0:
		return
	_sent = 0.0
	_from = picked.position
	_go.visible = false
	_skip.visible = false
	picked.move_to_front()
	for pr: Print in prints:
		pr.disabled = true
	cue.emit("page", -3.0)
	kept.emit(int(picked.day.turn))


func _leave() -> void:
	if _sent < 0.0 and not _out:
		_out = true
		closed.emit(true)


## 服务器说了：TA 留过没有，是不是同一天
func tell(p_ta: bool, p_same: Variant) -> void:
	ta = p_ta
	same = p_same


## 装进去、说完了
func said() -> bool:
	return _sent >= SEAL and (_told >= HOLD or same == null and _sent >= SEAL + HOLD)


func _done() -> void:
	if not _out:
		_out = true
		closed.emit(false)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if said():
			_done()


func _process(delta: float) -> void:
	_t += delta
	for i in prints.size():
		var pr: Print = prints[i]
		var on := clampf((_t - 0.25 - i * 0.13) / DROP, 0.0, 1.0)
		if _sent < 0.0 or pr != picked:
			pr.modulate.a = on if _sent < 0.0 else maxf(0.0, 1.0 - _sent / 0.4)
	if _sent >= 0.0:
		var was := _sent
		_sent += delta
		if was < SEAL + 0.15 and _sent >= SEAL + 0.15:
			cue.emit("settle", -3.0)
		if same != null and _sent >= SEAL + 0.9:
			if _told < 0.0:
				_told = 0.0
				cue.emit("page", -3.0)
			if same and _told < MEET and _told + delta >= MEET:
				cue.emit("seal", -1.0)
			_told += delta
		_carry()
		if _sent > SEAL + LINGER:
			_done()
	queue_redraw()


static func _ease(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


## 挑的那张走到哪儿了：先落进我的信封；是同一天，再从并好的信封里升起来
func _carry() -> void:
	var k := _ease((_sent - 0.15) / SEAL)
	if same == true and _told >= MEET:
		var up := 1.0 - pow(1.0 - clampf((_told - MEET) / 0.7, 0.0, 1.0), 3.0)
		picked.both = true
		picked.band = P.QING
		picked.tilt = -1.5
		picked.scale = Vector2.ONE * lerpf(0.6, 1.0, up)
		picked.position = Vector2(size.x / 2.0, lerpf(_pocket_y(), size.y * 0.42, up)) - CARD * picked.scale / 2.0
		picked.modulate.a = clampf(up * 3.0, 0.0, 1.0)
		picked.queue_redraw()
		return
	picked.scale = Vector2.ONE * lerpf(_k(), 0.6, k)
	var at := Vector2(size.x / 2.0 - APART, _pocket_y()) - CARD * picked.scale / 2.0
	picked.position = _from.lerp(at, k) - Vector2(0, sin(k * PI) * 60.0)
	picked.modulate.a = 1.0 - clampf((k - 0.86) / 0.14, 0.0, 1.0)


func _pocket_y() -> float:
	return size.y * 0.46


## 装好以后底下那句话
func words() -> String:
	if _told >= 0.0:
		return ("你们留的，是同一天。" if _told >= MEET else "") if same else "不是同一天。"
	if _sent < SEAL + 0.4:
		return ""
	return "装进去了。" if same != null else "%s还没留。留好了，会告诉你是不是同一天。" % them


func _note() -> String:
	if _told < 0.6:
		return ""
	if end:
		return ""
	return "" if same else "%s留的是哪天，走到最后才翻得开。等不及，就自己去问。" % them


func _draw() -> void:
	var on := clampf(_t / 0.3, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#1b1622", on))
	# 桌上一盏灯的光；是同一天的时候亮起来
	var warm := 0.006 + (0.012 * clampf((_told - MEET) / 0.8, 0.0, 1.0) if same == true else 0.0)
	for i in 30:
		draw_circle(Vector2(size.x / 2.0, size.y * 0.46), size.x * (0.56 - i * 0.017), Color(P.LAMP, warm * on), true, -1.0, true)
	var sides := Kit.safe_sides(self)
	var x := sides.x + 90.0
	if _sent < 0.0:
		draw_string(P.display(), Vector2(x, 92), head, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, Color(P.hot(me), on))
		draw_string(P.serif(), Vector2(x, 168), "这几年，留哪一天？", HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_HERO, Color(P.PAPER_HI, on))
		var side := "%s也在挑。留的是同一天，当场就知道。" % them if not ta else "%s已经留好了，不告诉你是哪天。" % them
		draw_string(P.font(), Vector2(x, 218), side, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, Color(P.PAPER, 0.8 * on))
		return
	# 两只信封：左边我的，右边 TA 的（还没留就只有一圈虚线）。火漆是各自的颜色
	var a := clampf((_sent - 0.05) / 0.3, 0.0, 1.0)
	var near := _ease(_told / MEET) if same == true else 0.0
	var gone := clampf((_told - MEET) / 0.35, 0.0, 1.0) if same == true else 0.0
	var off := APART * (1.0 - near) + (14.0 * _ease(_told / 0.5) if same == false else 0.0)
	var theirs := P.role_color("mei" if me == "qing" else "qing")
	var cx := size.x / 2.0
	var y := _pocket_y() + (1.0 - a) * 60.0
	_envelope(Vector2(cx + off, y), theirs, a * (1.0 - gone), ta or same != null, them)
	_envelope(Vector2(cx - off, y), P.role_color(me), a * (1.0 - gone), _sent >= SEAL, "你")
	if gone > 0.0:
		var ring := clampf((_told - MEET) / 0.9, 0.0, 1.0)
		if ring < 1.0:
			draw_arc(Vector2(cx, _pocket_y()), 90.0 + ring * 620.0, 0, TAU, 128, Color(P.LAMP, (1.0 - ring) * 0.8), 6.0, true)
	var base := size.y * 0.78
	var w := words()
	if w != "":
		var big := _told >= 0.0
		draw_string(P.serif(), Vector2(0, base), w, HORIZONTAL_ALIGNMENT_CENTER, size.x, P.FS_HERO if big else P.FS_H, P.PAPER_HI)
	var n := _note()
	if n != "":
		draw_string(P.font(), Vector2(0, base + 62.0), n, HORIZONTAL_ALIGNMENT_CENTER, size.x, P.FS_LABEL, Color(P.PAPER, 0.82 * clampf((_told - 0.6) / 0.4, 0.0, 1.0)))


func _envelope(at: Vector2, color: Color, a: float, full: bool, who: String) -> void:
	if a <= 0.0:
		return
	var r := Rect2(at - POCKET / 2.0, POCKET)
	if not full and who != "你":
		var n := 26
		for i in n:
			var p := float(i) / n
			for e in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.position.x, r.end.y), r.end]]:
				draw_line((e[0] as Vector2).lerp(e[1], p), (e[0] as Vector2).lerp(e[1], p + 0.5 / n), Color(P.PAPER, 0.4 * a), 3.0)
			if i < 15:
				for e in [[r.position, Vector2(r.position.x, r.end.y)], [Vector2(r.end.x, r.position.y), r.end]]:
					draw_line((e[0] as Vector2).lerp(e[1], i / 15.0), (e[0] as Vector2).lerp(e[1], (i + 0.5) / 15.0), Color(P.PAPER, 0.4 * a), 3.0)
		draw_string(P.font(), Vector2(r.position.x, at.y + 10.0), "%s还没留" % who, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, P.FS_LABEL, Color(P.PAPER, 0.7 * a))
		return
	Paper.sheet(get_canvas_item(), r, Color(P.PAPER_DARK, a), Color(P.INK, a), Color(0, 0, 0, 0.4 * a), Vector2(8, 11), 3.0, 4.0)
	var mid := Vector2(at.x, r.position.y + r.size.y * 0.56)
	for from: Vector2 in [r.position, Vector2(r.end.x, r.position.y)]:
		draw_line(from, mid, Color(P.INK, 0.7 * a), 3.0, true)
	if full:
		draw_circle(mid, 34.0, Color(color, a), true, -1.0, true)
		draw_arc(mid, 25.0, 0, TAU, 48, Color(P.PAPER_HI, 0.55 * a), 2.5, true)
	draw_string(P.serif(), Vector2(r.position.x, r.end.y - 28.0), "%s留的" % who, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, P.FS_LABEL, Color(P.INK, a))
