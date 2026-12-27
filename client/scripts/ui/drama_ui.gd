extends Control
## 重场戏：主线里最重的几件事，弹卡之前先演几句，选完再演几句（content/drama.yaml，写法见 docs/DRAMA.md）。
## 世界暗下去，上下收成宽银幕，两个人站在两边，底下一句一句地出字；信和纸条是一张纸，写的人什么颜色，字就什么颜色。
## 点一下：字没出完先出完，出完了下一句。演着的时候弹窗算开着（m.modal.visible），别处不用另外认：新来的事、揭晓、小结照旧排在后头。
## 话是服务器拼好发来的（server/src/drama.ts）：EVENT 带的在选之前，LOG 那一条带的在选之后。老服务器不带，就没有这一层。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Cutin := preload("res://scripts/ui/cutin.gd")
const Keepsake := preload("res://scripts/ui/keepsake.gd")

const BAR := 118.0        ## 上下两条黑边多高
const IN := 0.45          ## 暗下去、黑边合上
const FS_LINE := 52
const FS_LAST := 34       ## 上一句，退到上头
const FS_PEN := 46
const CPS := 26.0         ## 一秒出几个字
const PEN_CPS := 15.0     ## 信上的字是写出来的，慢一点
const SOFT := 5.0         ## 出字的边上有几个字是半透明的
const PAPER_W := 860.0
const PAPER_BOTH := 660.0  ## 两边都站着人的时候窄一点，摆在两张脸当中
const GUARD := 0.14       ## 连着点太快的不算，别一下跳两句

## 站着是什么样子：事件 id 的开头 → [选之前, 选之后]。没写的是平常站着；对得上好几条的，写在后头的算
const POSES := {"s1_door": ["still", "idle"], "s4_leave": ["still", "still"], "m_wed": ["still", "still"], "s7_dig_": ["still", "still"],
	"s7_bench_": ["still", "still"], "ls_evening_shut": ["still", "still"], "ls_morning": ["still", "still"],
	"dq_": ["still", "still"], "tk_": ["still", "still"], "ww_": ["still", "idle"], "dk_teacher": ["still", "still"], "dk_desk": ["idle", "idle"], "dq_paper_lent": ["idle", "idle"], "dq_page_knew": ["still", "idle"], "dq_number_back": ["idle", "idle"],
	"y_fight_": ["still", "still"], "rf_": ["still", "idle"], "rf_night": ["still", "still"], "m_reunion_": ["still", "idle"], "fr_": ["still", "still"], "fg_": ["still", "still"]}
## 选之前的末一句，人忽然变个样子（门关上了，屋里一下子变得很大）
const TURNS := {"s1_door": "sad"}
## 选之前屏幕上只有我一个人的（还没碰上 TA）
const ALONE := ["s1_"]

## 一段演完了（点完或者跳过）。part 是 before / after
signal ended(event_id: String, part: String)

var m: Node
var on := false
var event_id := ""
var part := ""
var _lines: Array = []
var _i := -1
var _t := 0.0          ## 这一句出来多久了
var _open := 0.0       ## 这一段演了多久
var _then := Callable()
var _back: Control
var _hit: Button
var _skip: Button
var _hint: Label
var _both := true      ## 屏幕上两个人。只有一个人的时候，信摆到空着的那一边，别盖住脸
var _knock := 99.0     ## 敲过去多久了
var _live := false     ## 真在台上演（ui/cine_ui.gd 接了镜头）；不然是两张人像
var _figures := true   ## 两边站得出人像
var _after := -1.0     ## 话说完了，末一个镜头还留几秒；-1 没有
var _sake := ""        ## 手绢上这会儿摆着哪一样（ui/keepsake.gd），没有就是空
var _sake_t := 0.0     ## 摆上来多久了
var _cloth_t := 0.0    ## 手绢摊开多久了
var _beats: Array = []  ## 三下各在第几秒：定过暗号的，是两个人自己的节奏（duet/knock_ui.gd）


## 人像后头那层暗
class Dark extends Control:
	var host: Control

	func _init(h: Control) -> void:
		host = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var k: float = host.shut()
		if host._live:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color(P.INK, (0.78 if host._figures else 0.42) * k))  # 跑不动 3D、没有人像的机器：别压那么黑，街景里那两个小人就是演员
		# 底下再压深一层，字站得住
		var top := size.y * 0.52
		var deep := Color(P.INK, 0.9 * k)
		var none := Color(P.INK, 0.0)
		draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(size.x, top), size, Vector2(0, size.y)]), PackedColorArray([none, none, deep, deep]))


func _init(main: Node) -> void:
	m = main
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_back = Dark.new(self)
	_back.visible = false
	_hit = Button.new()
	_hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hit.set_meta("title", "接着看")
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		_hit.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	_hit.pressed.connect(tap)
	add_child(_hit)
	_hint = Kit.label(self, "点一下接着看", P.FS_CAPTION, Color(P.PAPER, 0.55), HORIZONTAL_ALIGNMENT_RIGHT)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	_skip = Button.new()
	_skip.text = "跳过"
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.add_theme_font_size_override("font_size", P.FS_LABEL)
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		_skip.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	for s in ["font_color", "font_hover_color", "font_pressed_color"]:
		_skip.add_theme_color_override(s, Color(P.PAPER, 0.7))
	_skip.pressed.connect(finish)
	add_child(_skip)


## 垫在人像后头的那层。main.gd 搭弹窗的时候放到人像前一个位置
func back() -> Control:
	return _back


## 演一段。then 是演完接着做的（弹选项卡、弹结果卡）
func play(id: String, which: String, lines: Array, roles: Array, then: Callable) -> void:
	m._open_modal()
	event_id = id
	part = which
	_lines = lines
	_then = then
	_i = -1
	_open = 0.0
	_knock = 99.0
	_sake = ""
	on = true
	if which == "before":
		m.modal.set_meta("waiting_event", id)  # 断线重连回来认得出：这件事正摆着呢
	else:
		m._keep_result()
	m.modal_center.visible = false
	m.modal_back.visible = false
	_back.visible = true
	visible = true
	var pose := "idle"
	for k in POSES:
		if id.begins_with(k):
			pose = POSES[k][0 if which == "before" else 1]
	var alone := which == "before" and ALONE.any(func(k): return id.begins_with(k))
	_after = -1.0
	_live = m.cinema.open(id, which, roles.size() > 1 and not alone)
	if _live:
		_both = false      # 信纸让到一边，别盖住镜头里那张脸
	else:
		_stand(pose, roles.size() > 1 and not alone)
	_hush(true)
	m.hush_toast()
	_next()
	_hit.grab_focus.call_deferred()


## 数字、牌子、路牌、飘着的小条都收走，只剩人和话
func _hush(quiet: bool) -> void:
	m.hud.modulate.a = 0.0 if quiet else 1.0
	m.juice.visible = not quiet
	if m.world != null and m.world.stage3d.visible:  # 平面画的时候街景就是它，不能收
		m.world.modulate.a = 0.0 if quiet else 1.0
	elif m.world != null:
		m.world.modulate.a = 1.0


## 人站哪儿：两个人一左一右，中间让给话；一个人偏左站着，右边空着
func _stand(pose: String, both: bool) -> void:
	_both = both
	_figures = m.world != null and Cutin.ok()
	if not _figures:
		_both = true
		return
	var out: Array = []
	for role in ([m.my_role, m._other()] if both else [m.my_role]):
		var a: Variant = m.world.actors.get(role)
		if a == null:
			continue
		var mine: bool = role == m.my_role
		out.append({"role": role, "stage": str(a.stage), "season": m.world.stage3d.clothes_season(role), "pose": pose, "side": -1 if mine else 1, "at": (0.2 if both else 0.27) if mine else 0.8, "big": 0.98, "wide": 1.25})
	m.modal_who.play(out)


## 收掉，不接着往下走（别的卡盖上来了、换了一页）
func stop() -> void:
	if not on:
		return
	on = false
	visible = false
	_live = false
	_after = -1.0
	m.cinema.shut()
	_back.visible = false
	_then = Callable()
	_lines = []
	m.modal_center.visible = true
	m.modal_back.visible = true
	_hush(false)
	m.modal_who.light("")


## 演完了：收掉，接着弹该弹的那张；那张要是用不着卡（一行字带过的），就照关卡片那样看看后头还排着什么
func finish() -> void:
	if not on:
		return
	var then := _then
	var id := event_id
	var which := part
	stop()
	m.modal.visible = false
	var was: bool = m._replaying
	m._replaying = true  # 下一张卡弹出来以前会先关一回弹窗，那一关别把排着的放出来
	if then.is_valid():
		then.call()
	m._replaying = was
	ended.emit(id, which)
	if not m.modal.visible and not was:
		m._close_modal()


func tap() -> void:
	if not on or _t < GUARD:
		return
	if _after >= 0.0:
		finish()
	elif _t < _need():
		_t = _need()
		queue_redraw()
	elif _i + 1 >= _lines.size():
		_after = m.cinema.tail() if _live else 0.0
		_t = 0.0
		if _after <= 0.0:
			finish()
	else:
		_next()


func _next() -> void:
	_i += 1
	_t = 0.0
	var line: Dictionary = _lines[_i]
	var text := str(line.get("t", ""))
	if str(line.get("c", "")) == "knock":
		_knock = 0.0
		_beats = m.knocks.beats()
		_strike()
	elif line.has("v"):
		m.juice.cue("page")
	_keepsake(line, text)
	if _live:
		m.cinema.line(_i, _lines.size(), line, _who(line, text))
	m.modal_who.light(_who(line, text))
	if part == "before" and _i == _lines.size() - 1 and not _live:
		for k in TURNS:
			if event_id.begins_with(k):
				m.modal_who.react(str(m.my_role), str(TURNS[k]))
	queue_redraw()


## 这一句说的是谁：信看是谁写的；「你」开头是我，TA 的名字开头是 TA。都不是，两个人一样亮
func _who(line: Dictionary, text: String) -> String:
	if line.has("v"):
		return str(line.v)
	if text.begins_with("你"):
		return str(m.my_role)
	var other: String = m._other()
	return other if text.begins_with(str(m.real_names.get(other, "？"))) else ""


## 手绢包：说到里头哪一样，就摆哪一样；说别的话，手绢收起来
func _keepsake(line: Dictionary, text: String) -> void:
	var now := "" if line.has("v") or part != "after" or not event_id.begins_with("ls_morning") else Keepsake.kind_of(text)
	if now == _sake:
		return
	if _sake == "":
		_cloth_t = 0.0
	_sake = now
	_sake_t = 0.0
	if now != "":
		m.juice.cue("page")


func _strike() -> void:
	for i in _beats.size():
		if i > 0:
			await get_tree().create_timer(float(_beats[i]) - float(_beats[i - 1])).timeout
			if not on:
				return
		m.juice.cue("knock_wood", 2.0)
		m.tandem.buzz(28)


## 两条黑边合上了几成
func shut() -> float:
	var k := clampf(_open / IN, 0.0, 1.0)
	return 1.0 - pow(1.0 - k, 3.0)


func _need() -> float:
	if _i < 0 or _i >= _lines.size():
		return 0.0
	var line: Dictionary = _lines[_i]
	return (str(line.get("t", "")).length() + SOFT) / (PEN_CPS if line.has("v") else CPS) + (0.35 if _i == 0 or line.has("v") else 0.0)


func _process(delta: float) -> void:
	if not on:
		return
	if not m.modal.visible:  # 换了一页（离开河畔、进结局）
		stop()
		return
	if m.fx.is_busy():
		return  # 上头还盖着一张墨卡（一出生的章首卡、年代卡）：等人看完了再开口，不然头一句在底下就写完了
	_t += delta
	_open += delta
	if _after > 0.0:
		_after -= delta
		if _after <= 0.0:
			finish()
			return
	_knock += delta
	_sake_t += delta
	_cloth_t += delta
	var sides := Kit.safe_sides(self)
	_hint.size = Vector2(320, 40)
	_hint.position = Vector2(size.x - sides.y - 48.0 - 320.0, size.y - BAR / 2.0 - 20.0)
	_hint.modulate.a = 0.0 if _t < _need() or _after >= 0.0 else clampf((_t - _need()) * 2.0, 0.0, 1.0) * (0.75 + 0.25 * sin(_t * 3.0))
	_skip.size = Vector2(140, 72)
	_skip.position = Vector2(size.x - sides.y - 28.0 - 140.0, (BAR - 72.0) / 2.0)
	_skip.modulate.a = shut()
	queue_redraw()
	_back.queue_redraw()


## 敲门：字跟着顿三下
func _kick() -> float:
	for at in _beats:
		var d: float = _knock - at
		if d >= 0.0 and d < 0.16:
			return sin(d / 0.16 * PI) * 9.0
	return 0.0


func _draw() -> void:
	if not on or _i < 0:
		return
	var bar := BAR * shut()
	draw_rect(Rect2(0, 0, size.x, bar), P.INK)
	draw_rect(Rect2(0, size.y - bar, size.x, bar), P.INK)
	if _after >= 0.0:
		return                 # 话说完了，光看
	var line: Dictionary = _lines[_i]
	var text := str(line.get("t", ""))
	if not line.has("v"):
		_draw_shade(bar)
	if line.has("v"):
		_draw_paper(text, str(line.v), str(line.get("n", "")))
		return
	if _sake != "":
		_draw_sake()
	var y := size.y - BAR - 74.0
	if _i > 0 and not _lines[_i - 1].has("v"):
		var k := clampf(_t / 0.25, 0.0, 1.0)
		_draw_line(str(_lines[_i - 1].get("t", "")), y - lerpf(0.0, 78.0, k), int(lerpf(FS_LINE, FS_LAST, k)), lerpf(1.0, 0.42, k), 999.0)
	_draw_line(text, y + _kick(), FS_LINE, 1.0, (_t - (0.35 if _i == 0 else 0.0)) * CPS)


## 字底下那层影子，压在人像前头：衣裳是浅色的，白字也看得清
func _draw_shade(bar: float) -> void:
	var low := size.y - bar
	var high := low - (210.0 if _live else 250.0)
	var mid := low - (70.0 if _live else 130.0)    # 真场景里人小，别把脚底下都埋了
	var none := Color(P.INK, 0.0)
	var deep := Color(P.INK, (0.55 if _live else 0.8) * shut())
	draw_polygon(PackedVector2Array([Vector2(0, high), Vector2(size.x, high), Vector2(size.x, mid), Vector2(0, mid)]), PackedColorArray([none, none, deep, deep]))
	draw_rect(Rect2(0, mid, size.x, low - mid), deep)


## 手绢摊在空着的那一边，东西落在上头
func _draw_sake() -> void:
	var open := 1.0 - pow(1.0 - clampf(_cloth_t / 0.5, 0.0, 1.0), 3.0)
	var k := 1.0 - pow(1.0 - clampf((_sake_t - (0.25 if _cloth_t < 0.6 else 0.0)) / 0.35, 0.0, 1.0), 3.0)
	var x := 0.5 if _both else 0.68 if not _live or m.cinema.free_side() > 0 else 0.32
	Keepsake.draw(self, _sake, m._other(), open, k, Vector2(size.x * x, size.y * 0.42), 0.96)


## 一行居中的字，从左往右一个一个显出来。shown 是出到第几个字
func _draw_line(text: String, y: float, fs: int, alpha: float, shown: float) -> void:
	var f := P.serif()
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var room := size.x - 220.0
	if w > room:
		fs = int(fs * room / w)
		w = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_draw_chars(f, text, Vector2((size.x - w) / 2.0, y), fs, Color(P.PAPER_HI, alpha), shown, true)


func _draw_chars(f: Font, text: String, at: Vector2, fs: int, color: Color, shown: float, rim := false) -> void:
	var x := at.x
	for i in text.length():
		var a := clampf((shown - i) / SOFT, 0.0, 1.0)
		if a <= 0.0:
			return
		var ch := text[i]
		var pos := Vector2(x, at.y + (1.0 - a) * 7.0)
		if rim:
			draw_char_outline(f, pos, ch, fs, 10, Color(P.INK, color.a * a * 0.7))
		draw_char(f, pos, ch, fs, Color(color, color.a * a))
		x += f.get_char_size(text.unicode_at(i), fs).x


## 信、纸条：一张纸，手写的字，写的人什么颜色就什么颜色
func _draw_paper(text: String, who: String, sign_as := "") -> void:
	var f: Font = load(P.FONT_PATH) if ResourceLoader.exists(P.FONT_PATH) else P.font()
	var ink := P.role_color(who).darkened(0.18)
	var wide := PAPER_BOTH if _both and Cutin.ok() else PAPER_W
	var side := 75.0 if wide == PAPER_W else 54.0
	var rows := letter_rows(text, f, FS_PEN, wide - side * 2.0)
	var step := FS_PEN * 1.62
	var h := rows.size() * step + 150.0
	var k := 1.0 - pow(1.0 - clampf(_t / 0.35, 0.0, 1.0), 3.0)
	var mid := Vector2(size.x * (0.5 if _both else (0.66 if m.cinema.free_side() > 0 else 0.34) if _live else 0.66), (size.y - 40.0) / 2.0 + (1.0 - k) * 70.0)
	draw_set_transform(mid, deg_to_rad(-1.4 if who == "qing" else 1.2), Vector2.ONE)
	var r := Rect2(-wide / 2.0, -h / 2.0, wide, h)
	draw_rect(Rect2(r.position + Vector2(10, 14), r.size), Color(0, 0, 0, 0.35 * k))
	draw_rect(r, Color(P.PAPER_HI, k))
	# 作业本的格线
	for i in rows.size():
		var gy := r.position.y + 78.0 + i * step + 16.0
		draw_line(Vector2(r.position.x + side - 19.0, gy), Vector2(r.end.x - side + 19.0, gy), Color(P.role_color(who), 0.22 * k), 1.5)
	# 折过的印子
	draw_line(Vector2(0, r.position.y), Vector2(0, r.end.y), Color(P.INK, 0.07 * k), 2.0)
	draw_line(Vector2(r.position.x, 0), Vector2(r.end.x, 0), Color(P.INK, 0.07 * k), 2.0)
	var shown := (_t - 0.35) * PEN_CPS
	for i in rows.size():
		_draw_chars(f, rows[i], Vector2(r.position.x + side, r.position.y + 78.0 + i * step), FS_PEN, ink, shown)
		shown -= str(rows[i]).length()
	var nm := sign_as if sign_as != "" else str(m.real_names.get(who, ""))
	var nw := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_BODY).x
	draw_string(f, Vector2(r.end.x - 64.0 - nw, r.end.y - 34.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_BODY, Color(ink, 0.85 * k))
	draw_set_transform(Vector2.ZERO)


## 信上的字怎么分行：外头那对引号不写在纸上；「老了的某某：」单占一行；标点不顶在行头
static func letter_rows(text: String, f: Font, fs: int, width: float) -> Array:
	var s := text.trim_prefix("「").trim_suffix("」")
	var out: Array = []
	var colon := s.find("：")
	if colon > 0 and colon < 12 and colon + 1 < s.length():
		out.append(s.substr(0, colon + 1))
		s = "　　" + s.substr(colon + 1)
	var row := ""
	for ch in s:
		if row != "" and f.get_string_size(row + ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width and not "，。、：；？！」』".contains(ch):
			out.append(row)
			row = ""
		row += ch
	if row != "":
		out.append(row)
	return out


## 这条带来的、给我看的几句
static func lines_for(data: Dictionary, role: String) -> Array:
	var d: Variant = data.get("drama")
	var mine: Variant = d.get(role) if d is Dictionary else null
	return (mine as Array).filter(func(x): return x is Dictionary and str(x.get("t", "")) != "") if mine is Array else []
