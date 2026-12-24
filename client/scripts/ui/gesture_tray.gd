extends Control
## 「打招呼」在对门那张牌下面。跟行动菜单各走各的，发出去不占这一段时间。
## 只在收到房间回音时演，连自己那一下也是。两端都用 Actor 的动作和气泡，2D、3D 同步。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Bubble := preload("res://scripts/ui/bubble.gd")
const Op := preload("res://scripts/net/protocol.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Menu := preload("res://scripts/ui/system_menu.gd")
const KINDS := ["wave", "joy", "shy", "five", "sad", "beckon"]
const LABELS := ["招手", "乐了", "害羞", "击掌", "难过", "来这儿"]
const GLYPHS := ["wave", "spark", "heart", "clap", "cloud", "beckon"]
const COOLDOWN := 2.0
const PULSE := 1.5
const CALL := 2.5
const HANDLE_W := Hud.THEM_W - 2.0 * (Menu.BUTTON_SIZE.x + P.SP_S)
const CELL := Vector2(Hud.THEM_W / 3.0, 110.0)

var m: Node
var handle: BaseButton
var tray: Control
var _wait := 0.0
var _pulse := 0.0
var _call := 0.0
var _away := ""
var _keys := not OS.has_feature("mobile")


func _init(main: Node) -> void:
	m = main
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	handle = _button(self, "打招呼（E）")
	handle.size = Vector2(HANDLE_W, Menu.BUTTON_SIZE.y)
	handle.pressed.connect(_toggle)
	handle.draw.connect(_draw_handle)
	tray = Control.new()
	tray.position = Vector2(0, Menu.BUTTON_SIZE.y + P.SP_S)
	tray.size = CELL * Vector2(3, 2)
	tray.visible = false
	tray.draw.connect(_draw_tray)
	add_child(tray)
	for i in KINDS.size():
		var b := _button(tray, LABELS[i])
		b.position = Vector2(i % 3, floori(i / 3.0)) * CELL
		b.size = CELL
		b.pressed.connect(_send.bind(i))
		b.draw.connect(_draw_choice.bind(b, i))


func _button(parent: Control, label: String) -> BaseButton:
	var b := BaseButton.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = label
	parent.add_child(b)
	return b


func reset() -> void:
	visible = false
	_wait = 0.0
	_call = 0.0
	_pulse = 0.0
	dismiss()


func dismiss() -> bool:
	if not tray.visible:
		return false
	tray.visible = false
	handle.queue_redraw()
	return true


func _allowed() -> bool:
	if m.world == null or m.offline_preview or m.net == null or not m.net.can_emote():
		return false
	if not m.hud.visible or m.hud.bare or m.modal.visible or m.screen.visible or m.sysmenu.is_open() or m.fx.is_busy() or m.banner.visible:
		return false
	if int(m.legacy.protocols.get(m._other(), 0)) < Op.EMOTE_SINCE:
		return false
	var people: Dictionary = m.life.get("persons", {})
	for role in ["qing", "mei"]:
		var person: Variant = people.get(role)
		if not person is Dictionary or not person.get("alive", false):
			return false
	return m.life.get("phase") == "life"


func _process(delta: float) -> void:
	if _wait > 0.0:
		_wait = maxf(0.0, _wait - delta)
		handle.queue_redraw()
	if _pulse > 0.0 or _call > 0.0:
		_pulse = maxf(0.0, _pulse - delta)
		_call = maxf(0.0, _call - delta)
		queue_redraw()
	visible = _allowed()
	if not visible:
		dismiss()
		_call = 0.0
		_pulse = 0.0
		return
	position = Vector2(m.hud.right() - Hud.THEM_W, m.hud.right_slot_top())
	# 「敲三下」也在这一排：有它的时候这颗只留小手
	var w: float = Menu.BUTTON_SIZE.x if m.knocks != null and m.knocks.handle.visible else HANDLE_W
	if handle.size.x != w:
		handle.size.x = w
		handle.queue_redraw()
	handle.disabled = _wait > 0.0 or m.world.me().asleep
	if handle.disabled:
		dismiss()


func _toggle() -> void:
	if not dismiss() and _allowed() and not handle.disabled:
		tray.visible = true
		handle.queue_redraw()


func _send(i: int) -> void:
	if not dismiss() or _wait > 0.0 or not _allowed() or m.world.me().asleep:
		return
	_wait = COOLDOWN
	handle.disabled = true
	m.net.send_emote(KINDS[i])


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventMouseButton and event.pressed and tray.visible:
		var pt: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		if not tray.get_rect().has_point(pt) and not handle.get_rect().has_point(pt):
			dismiss()  # 走路、点行动按钮照常
		return
	if not event is InputEventKey or not event.pressed or event.echo or event.is_command_or_control_pressed() or event.alt_pressed:
		return
	if event.keycode == KEY_E:
		_toggle()
	elif tray.visible and event.keycode >= KEY_1 and event.keycode <= KEY_6:
		_send(event.keycode - KEY_1)
	else:
		return
	get_viewport().set_input_as_handled()


## 对门从另一张图上喊你，牌子里暂时写这一句话。
func away_card() -> Dictionary:
	if _call <= 0.0 or _away == m.world.scene.id:
		return {}
	var role: String = m._other()
	return {"name": m.names.get(role, "TA"), "color": P.role_color(role), "online": true,
		"big": "冲你招手", "small": "在%s，喊你过去" % m.world.scenes[_away].name}


func receive(data: Dictionary) -> void:
	if not _allowed():
		return
	var role := str(data.get("role", ""))
	var kind := str(data.get("kind", ""))
	var i := KINDS.find(kind)
	var scene := str(data.get("map", ""))
	if i < 0 or role not in ["qing", "mei"] or not m.world.scenes.has(scene):
		return
	var mine: bool = role == m.my_role
	if scene != m.world.scene.id:
		if not mine and kind == "beckon":
			_away = scene
			_call = CALL
			m.juice.cue("bell_duet", 0.0, 1.18)
		return
	var actor = m.world.actors[role]
	if not actor.visible:
		return
	if not mine:
		_pulse = PULSE
		_call = 0.0
	var other = m.world.actors[m._other() if mine else m.my_role]
	if not actor.asleep and actor.loop_name() == "":
		if other.visible:
			actor.face_to = 2 if actor.position.x <= other.position.x else 3
		actor.play_emote("wave" if kind == "beckon" else kind, PULSE)
	actor.bubble(GLYPHS[i], 1.85)
	if kind in ["wave", "beckon"]:
		m.nicks.call_out(role)
	m.juice.cue("bell_duet", -4.0 if mine else -1.0, 1.18 if kind == "beckon" else 1.0)


func _draw() -> void:
	var col := P.role_color(m._other())
	if _pulse > 0.0 and not m.hud.pointer.is_empty():
		var t := fmod(1.0 - _pulse / PULSE, 0.5) * 2.0
		var at: Vector2 = m.hud.pointer.at - position
		draw_arc(at, 35.0 + t * 30.0, 0, TAU, 48, Color(P.PAPER_HI, 1.0 - t), 9.0, true)
		draw_arc(at, 35.0 + t * 30.0, 0, TAU, 48, Color(col, 1.0 - t), 5.0, true)
	if _call > 0.0 and not m.hud.partner.is_empty():
		var r: Rect2 = m.hud.them_rect()
		r.position -= position
		var flash := 0.5 + 0.5 * sin((CALL - _call) * TAU * 1.5)
		draw_rect(r.grow(6), Color(col, (0.3 + 0.6 * flash) * minf(_call * 3.0, 1.0)), false, 5.0)


func _draw_handle() -> void:
	var down := handle.is_pressed() or tray.visible
	var r := Rect2(Vector2.ONE * (3.0 if down else 0.0), handle.size)
	var paper := P.PAPER_DARK if handle.disabled else (Color.WHITE if handle.is_hovered() else P.PAPER_HI)
	Kit.draw_sheet(handle, r, Kit.accent, 3 if down else 6, paper)
	var ink := P.INK_MID if handle.disabled else P.INK
	var ctr := r.get_center()
	if handle.size.x < HANDLE_W:
		Bubble.draw(handle, "wave", ctr, 20, Kit.accent, 0.25, 1.0)
		_draw_wait(r)
		return
	Bubble.draw(handle, "wave", Vector2(ctr.x - 80, ctr.y), 20, Kit.accent, 0.25, 1.0)
	Kit.text(handle, ctr + Vector2(-44, 11), "收起来" if down else "打招呼", P.FS_LABEL, ink)
	if _keys:
		handle.draw_rect(Rect2(ctr + Vector2(68, -16), Vector2(33, 32)), ink)
		Kit.text(handle, ctr + Vector2(77, 9), "E", P.FS_CAPTION, P.PAPER_HI)
	else:
		var at := ctr + Vector2(80, 0)
		var dy := 6.0 if not down else -6.0
		handle.draw_polyline(PackedVector2Array([at + Vector2(-10, -dy), at + Vector2(0, dy), at + Vector2(10, -dy)]), ink, 3.5, true)
	_draw_wait(r)


## 刚发过一下：底下一条线走满了才能再发
func _draw_wait(r: Rect2) -> void:
	if _wait > 0.0:
		handle.draw_rect(Rect2(r.position + Vector2(1, r.size.y - 6), Vector2((r.size.x - 2) * (1.0 - _wait / COOLDOWN), 4)), Kit.accent)


func _draw_tray() -> void:
	Kit.draw_sheet(tray, Rect2(Vector2.ZERO, tray.size), Kit.accent)
	Kit.hair(tray, Vector2(8, CELL.y), Vector2(tray.size.x - 8, CELL.y))
	for i in [1, 2]:
		Kit.hair(tray, Vector2(CELL.x * i, 8), Vector2(CELL.x * i, tray.size.y - 8))


func _draw_choice(b: BaseButton, i: int) -> void:
	var raised := b.is_hovered() or b.is_pressed()
	if raised:
		b.draw_rect(Rect2(Vector2.ZERO, b.size).grow(-4), Color(Kit.accent, 0.21 if b.is_pressed() else 0.09))
	var center := CELL / 2.0
	if _keys:
		Kit.text(b, Vector2(12, 30), str(i + 1), P.FS_CAPTION, P.INK_MID)
	Bubble.draw(b, GLYPHS[i], center + Vector2(0, -19), 27 if raised else 25, Kit.accent, 0.25, 1.0)
	b.draw_string(P.font(), Vector2(0, 96), LABELS[i], HORIZONTAL_ALIGNMENT_CENTER, CELL.x, P.FS_LABEL, P.INK)
