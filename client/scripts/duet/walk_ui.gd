extends Control
## 两个人一起走（规则在 server/src/room_walk.ts，设计见 docs/DUET.md 第九节）。
## 按住 TA 一小会儿就牵上：一个领着、一个跟着，步子一样快，过门、坐车、做事都一块儿。跟着的点一下地面就换自己领，TA 牌子上那张小签随时松手。
## TA 不在跟前：点右上 TA 的牌子，直接到 TA 那儿。该去的地方（贴边的箭头、出口底下挂着的提示）也是点一下就到，路上几张图不用一张一张走。
## 牵着的时候镜头推近（world_view 的 _push_in）、街坊冲着两个人说话（folks.gd）、手牵着手走（motion3d.gd）。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Near := preload("res://scripts/ui/near.gd")

const HOLD := 0.38        ## 按多久算按住（秒）：短了和点一下分不开，长了像没反应
const REACH := 300.0      ## 这么近才牵得上（服务器认 320，留一点路上的误差）
const BESIDE := 60.0      ## 走到 TA 边上站这么远
const FAR := 700.0        ## 同一张图上离得比这远，牌子上才写「去找」
const CHASE := 6.0        ## 按住了、人还远：走过去再牵，最多追这么久
const CFG := "user://walk.cfg"

var m: Node
var pair: Dictionary = {}      ## WORLD 的 walk：{lead, n, led}；没牵着是空的
var supported := false         ## 服务器认得牵手
var plate: Button              ## 盖在 TA 牌子上的那一片：去找 TA、松手
var _press := -1.0             ## 正按着 TA，按了多久；-1 没按
var _chase := 0.0              ## 正走过去牵
var _asked := 0.0              ## 牵手发出去了，等服务器
var _go_from := Vector2.INF    ## 赶路发出去的时候站在哪；INF 没在赶
var _go_x := NAN               ## 到了以后接着走到的横坐标；NAN 是走到 TA 边上
var _go_left := 0.0
var _take_x := NAN             ## 换我领着：接过来以后往这儿走
var _knows := false            ## 牵过一回了，不再提示
var _tip := 0.0


func _init(main: Node) -> void:
	m = main
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	plate = Button.new()
	plate.name = "GoFind"
	plate.flat = true
	plate.focus_mode = Control.FOCUS_NONE
	plate.visible = false
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		plate.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	plate.pressed.connect(func(): let_go() if on() else find())
	add_child(plate)
	var cfg := ConfigFile.new()
	if cfg.load(CFG) == OK:
		_knows = bool(cfg.get_value("walk", "held", false))


func reset() -> void:
	supported = false
	pair = {}
	_press = -1.0
	_chase = 0.0
	_asked = 0.0
	_go_left = 0.0
	_take_x = NAN
	_spread()


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


func _them() -> String:
	return "mei" if str(m.my_role) == "qing" else "qing"


func _name() -> String:
	return str(m.names.get(_them(), "TA"))


func on() -> bool:
	return not pair.is_empty()


## 我这会儿正被 TA 牵着走：人由服务器领着，和照着心思过的一样
func following() -> bool:
	return str(pair.get("led", "")) == str(m.my_role) and on()


func on_world(data: Dictionary) -> void:
	if not data.has("walk"):
		return
	if not supported and m.net != null:
		supported = true
		m.net.walk({"ready": true})
	var was := on()
	pair = _dict(data.walk) if _dict(data.walk).get("lead") != null else {}
	if on() and not was:
		_asked = 0.0
		_chase = 0.0
		_press = -1.0
		_learned()
	_spread()


## 牵着没牵着，世界里要知道的几处
func _spread() -> void:
	var w = m.world
	if w == null:
		return
	w.paired = on()
	for a in w.actors.values():
		a.hand = on()
	if w.street != null:
		w.street.together = on()
		if w.street.duo_lines.is_empty():
			w.street.duo_lines = _dict(_dict(_dict(m.content.get("duet")).get("walk")).get("folks"))


func _learned() -> void:
	if _knows:
		return
	_knows = true
	var cfg := ConfigFile.new()
	cfg.set_value("walk", "held", true)
	cfg.save(CFG)


## 服务器说的几样
func on_beat(data: Dictionary) -> void:
	var mine := str(data.get("by", "")) == str(m.my_role)
	match str(data.get("kind", "")):
		"hold":
			m._toast("牵上了。点地面，两个人一块儿走" if mine else "%s牵住了你" % _name())
			m.juice.cue("bell_duet", 0.0, 1.0)
		"drift":
			m.juice.cue("bell_duet", -4.0, 0.9)
		"pull":
			if not mine:
				m._toast("%s拉着你，一块儿%s" % [_name(), str(data.get("act", ""))])
		"off":
			if str(data.get("why", "")) == "off" and not mine:
				m._toast("%s松开了手" % _name())
			elif str(data.get("why", "")) == "shut":
				m._toast("那边%s进不去，手松开了" % ("你" if not mine else _name()))


# ---------- 牵 ----------

func let_go() -> void:
	if m.net != null and on():
		m.net.walk({"off": true})


func _clear() -> bool:
	return supported and m.world != null and m.net != null and not m.offline_preview and m.hud.visible and not m.focus._covered() \
		and not m.world.playing and not m.duo.is_open() and not m.aside.showing() and not m.last_world.get("event") is Dictionary and Near.known(m.life)


## 两个人手上都没事
func _idle(role: String) -> bool:
	var a = m.world.actors.get(role)
	return a != null and a.action_label == "" and not a.asleep


func _alive() -> bool:
	return bool(_dict(_dict(m.life.get("persons")).get(_them())).get("alive", false)) and m.world.watching == ""


## TA 在眼前这张图上、和我在一层：返回那个人；不在是 null
func _seen() -> Node2D:
	var a = m.world.me()
	var b = m.world.actors.get(_them())
	if a == null or b == null or not b.visible or absf(a.position.y - b.position.y) > 1.0:
		return null
	return b


## 点在 TA 身上了
func hits(at: Vector2) -> bool:
	var b := _seen()
	if b == null or not _alive():
		return false
	var h: float = b._height() * (b.BODY_3D_K if b.body_3d else 1.0)
	return Rect2(b.position.x + b.fig_dx - 58.0, b.position.y - h - 14.0, 116.0, h + 40.0).has_point(at)


## 点地面、按 TA、点出口底下挂着的提示
func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if m.world == null or m.world.free_walk or mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if not mb.pressed:
		if _press >= 0.0:
			_press = -1.0
			_beside()
		return
	if not _clear():
		return
	var at: Vector2 = m.world.get_global_mouse_position()
	if not on() and hits(at):
		_press = 0.0
		get_viewport().set_input_as_handled()
		return
	_chase = 0.0
	if on():
		if str(pair.get("lead", "")) != str(m.my_role):
			m.net.walk({"take": true})
			if m.focus.auto():
				m.focus.take()
			_take_x = at.x
			get_viewport().set_input_as_handled()
		return
	var zone := hinted(at)
	if zone != "" and go("zone:" + zone):
		get_viewport().set_input_as_handled()


## 出口的牌子底下挂着「哪儿有事」的那句：点的是哪个地方
func hinted(at: Vector2) -> String:
	var a = m.world.me()
	if a == null:
		return ""
	var here := str(m.world.scene.get("id", ""))
	for ex in m.world.map.get("exits", []):
		if str(ex.scene) != here or absf(float(ex.at[1]) - a.position.y) > 1.0 or not Rect2(float(ex.at[0]) - 120.0, float(ex.at[1]) - 330.0, 240.0, 290.0).has_point(at):
			continue
		for h: Dictionary in m.world.hints:
			if m.world.hint_exits(m.world.map, [h], str(m.my_role), here, a.position.y, m.world.slot).has(str(ex.id)):
				return str(h.zone)
	return ""


## 走到 TA 边上（从哪边来的站哪边）
func _beside() -> void:
	var b := _seen()
	var a = m.world.me()
	if b == null or a == null:
		return
	if m.focus.auto():
		m.focus.take()
	m.world.walk_to_x(b.position.x + (BESIDE if a.position.x > b.position.x else -BESIDE))


func _grab() -> void:
	_press = -1.0
	var b := _seen()
	if b == null:
		return
	if not _idle(_them()) or not _idle(str(m.my_role)):
		m._toast("%s手上正忙，等一会儿" % _name() if not _idle(_them()) else "手上的事先放下")
		return
	if absf(b.position.x - m.world.me().position.x) > REACH:
		_beside()
		_chase = CHASE
		return
	_asked = 1.0
	m.net.walk({"hold": true})


# ---------- 去找 TA、去该去的地方 ----------

## TA 那张牌右下角写什么：牵着是「松手」，不在跟前是「去找」，别的时候没有
func word() -> String:
	if on():
		return "松手" if _clear() else ""
	return "去找" if can_go() else ""


## TA 不在跟前、我又走得开
func can_go() -> bool:
	if not _clear() or on() or not _alive() or not _idle(str(m.my_role)):
		return false
	if m.world.free_walk:
		return m.world.ta_far()
	var srv := _dict(_dict(m.last_world.get("actors")).get(_them()))
	var a = m.world.me()
	if a == null or not srv.has("x"):
		return false
	var there := str(m.world.scene_at(float(srv.y)).get("id", ""))
	return there != "" and (there != str(m.world.scene.get("id", "")) or absf(float(srv.y) - a.position.y) > 1.0 or absf(float(srv.x) - a.position.x) > FAR)


func find() -> void:
	if not can_go():
		return
	if m.world.free_walk:
		if m.focus.auto():
			m.focus.take()
		m.world.walk_to_ta()
		return
	if _seen() != null:
		_beside()
		return
	_leave("mate", NAN)


## 直接到（"scene:…"、"zone:…"、点位的 id）。去不成（老服务器、正牵着、有事）返回 false，外面照旧一步一步走
func go(to: String, x := INF) -> bool:
	if m.world.free_walk or not _clear() or on() or not _idle(str(m.my_role)):  # 走着玩的没有「直接到」：自己走过去
		return false
	_leave(to, x)
	return true


## 贴边的箭头：该上的班、该回的床在别的图上，就直接到它跟前
func go_aim() -> bool:
	if m.world == null:
		return false
	var sp: Dictionary = _dict(m.world.aim().get("spot"))
	if sp.is_empty() or str(sp.get("scene", "")) == str(m.world.scene.get("id", "")):
		return false
	return go(str(sp.id), float(sp.at[0]))


func _leave(to: String, x: float) -> void:
	if m.focus.auto():
		m.focus.take()
	_go_from = m.world.me().position
	_go_x = x
	_go_left = 2.5
	m.world.begin_exit()   # 先站住，等服务器把人挪到那边
	m.net.walk({"go": to})


# ---------- 每帧 ----------

func _process(delta: float) -> void:
	if m.world == null:
		visible = false
		return
	visible = true
	var clear := _clear()
	plate.visible = clear and word() != ""
	if plate.visible:
		var r: Rect2 = m.hud.them_rect()
		plate.position = r.position + Vector2(m.hud.BOND_W, 0.0)
		plate.size = Vector2(r.size.x - m.hud.BOND_W, r.size.y)
	if not clear:
		_press = -1.0
		_chase = 0.0
	_asked = maxf(0.0, _asked - delta)
	if _press >= 0.0:
		_press += delta
		if _press >= HOLD:
			_grab()
	if _chase > 0.0:
		_chase -= delta
		var b := _seen()
		if b == null:
			_chase = 0.0
		elif absf(b.position.x - m.world.me().position.x) < REACH:
			_chase = 0.0
			_grab()
	# 接过来领了：往刚才点的那儿走
	if not is_nan(_take_x) and str(pair.get("lead", "")) == str(m.my_role) and not m.world.led:
		m.world.walk_to_x(_take_x)
		_take_x = NAN
	# 赶路到了：最后几步自己走
	if _go_left > 0.0:
		_go_left -= delta
		var a = m.world.me()
		if a != null and a.position.distance_to(_go_from) > 350.0:
			_go_left = 0.0
			if is_nan(_go_x):
				_beside()
			elif is_finite(_go_x):
				m.world.walk_to_x(_go_x)
	_tip += delta
	queue_redraw()


## 按着的时候 TA 身上一圈，慢慢合上；没牵过的，挨着的时候头上挂一句怎么牵
func _draw() -> void:
	if m.world == null or m.world.free_walk or not _clear() or on():
		return
	var b := _seen()
	if b == null or not _alive():
		return
	var xf: Transform2D = m.world.get_canvas_transform()
	var h: float = b._height() * (b.BODY_3D_K if b.body_3d else 1.0)
	var at: Vector2 = xf * (b.position + Vector2(b.fig_dx, -h * 0.52))
	var color := P.role_color(_them())
	if _press >= 0.0:
		var k := clampf(_press / HOLD, 0.0, 1.0)
		var r := h * 0.62 * xf.get_scale().x
		draw_arc(at, r, 0.0, TAU, 64, Color(P.PAPER_HI, 0.55), 9.0, true)
		draw_arc(at, r, -PI / 2.0, -PI / 2.0 + TAU * k, 64, color, 9.0, true)
	elif not _knows and _idle(_them()) and _idle(str(m.my_role)) and absf(b.position.x - m.world.me().position.x) < REACH:
		var word := "按住%s，牵着走" % _name()
		var w := P.display().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL).x + 36.0
		var top: Vector2 = xf * (b.position + Vector2(b.fig_dx, -h - 34.0)) + Vector2(0.0, sin(_tip * 2.6) * 4.0)
		var box := Rect2(clampf(top.x - w / 2.0, 20.0, size.x - w - 20.0), maxf(top.y - 52.0, 180.0), w, 52.0)
		Kit.draw_sheet(self, box, color, 4.0)
		Kit.text(self, Vector2(box.position.x + 18.0, box.position.y + 36.0), word, P.FS_LABEL, P.INK, false, -1.0, P.display())
