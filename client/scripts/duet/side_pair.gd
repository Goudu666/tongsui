extends Control
## 「拼一片天」在一台机器上看：桌上并排放着两台手机，两块屏都是真的那一份（side_sky.gd），中间只隔着一根假网线。
## TA 不在的时候从菜单里点进来看的是这个；录像、截图、单测也走这儿（tools/shots/side.gd、tests/unit_side.gd）。
## 手指（鼠标）从这台划到那台，跟真的两台一样：在这台的边上抬起来，在那台的边上按下去。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const SkyUI := preload("res://scripts/duet/side_sky.gd")

signal cue(cue_name: String, db: float, pitch: float)
signal buzz(ms: int)
signal covered(on: bool)
signal left

const SCREEN := Vector2(2340, 1080)     ## 一台手机的屏，画布的大小
const RIM := 0.034                      ## 黑边和壳有多宽（按屏高算）

var names := {"qing": "小满", "mei": "阿蘅"}
var lag := 0.07                         ## 假网线单程多少秒，外加服务器一秒十回的那一下等
var skews := {"qing": 0.0, "mei": 0.0}
var left_one := "qing"                  ## 谁的手机摆在左边
var note := ""                          ## 桌上写的一句：为什么看到的是这个
var hand := -1.0                        ## 出图用的钟
var sharp := 1.0                        ## 实景画多细
var sky := {}
var _views := {}
var _rects := {}
var _wire: Array = []                   ## [到的时刻, 给谁, 话]
var _clock := 0.0
var _touch := {}                        ## 手指 -> 这会儿在哪台上
var _rng := RandomNumberGenerator.new()


func _init(p_names := {}) -> void:
	names.merge(p_names, true)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rng.seed = 5


func _ready() -> void:
	for r: String in ["qing", "mei"]:
		var v := SubViewport.new()
		v.size_2d_override = Vector2i(SCREEN)
		v.size_2d_override_stretch = true
		v.disable_3d = true
		v.gui_disable_input = true
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(v)
		_views[r] = v
		var s := SkyUI.new(r, names)
		s.skew = skews[r]
		sky[r] = s
		s.said.connect(_carry.bind(r))
		s.cue.connect(func(n: String, db: float, pitch: float) -> void: cue.emit(n, db, pitch))
		s.buzz.connect(func(ms: int) -> void: buzz.emit(ms))
		s.left.connect(func() -> void: left.emit())
		s.covered.connect(func(on: bool) -> void:
			covered.emit(on)
			_fit_set(s))
	resized.connect(_lay)
	_lay()
	for r: String in sky:
		_views[r].add_child(sky[r])
		sky[r].set_process(false)      # 由这儿一起走钟。要放在进树以后：进树的时候引擎会把它又打开，一秒就走成两秒


func _right() -> String:
	return "mei" if left_one == "qing" else "qing"


## 两台手机并排摆在正中
func _lay() -> void:
	var a := SCREEN.x / SCREEN.y
	var side := Kit.safe_sides(self)
	var wide := size.x - side.x - side.y - 60.0
	var h := minf(wide / (2.0 * a + 4.0 * RIM), size.y * 0.8)
	var y := (size.y - h) / 2.0
	var x := side.x + (size.x - side.x - side.y) / 2.0
	_rects = {
		left_one: Rect2(x - h * RIM - h * a, y, h * a, h),
		_right(): Rect2(x + h * RIM, y, h * a, h),
	}
	var px := get_viewport().get_final_transform().get_scale().x if is_inside_tree() else 1.0
	for r: String in _views:
		_views[r].size = Vector2i((_rects[r].size * px).round()).maxi(2)
		if sky.has(r):
			_fit_set(sky[r])


func _fit_set(s: SkyUI) -> void:
	if s.back != null:
		s.back._render_scale = float((_views[s.my_role] as SubViewport).size.y) / SCREEN.y * sharp
		s.back._resize()


# ---- 假网线 ----

func _carry(body: Dictionary, from: String) -> void:
	var at := _clock + lag
	at = ceilf(at * 10.0 + _rng.randf() * 0.2) / 10.0 + lag * 0.5       # 服务器一秒转十回
	_wire.append([at, "mei" if from == "qing" else "qing", JSON.stringify(body)])


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	_clock += delta
	if hand >= 0.0:
		hand += delta
	for m: Array in _wire.duplicate():
		if float(m[0]) <= _clock:
			_wire.erase(m)
			sky[m[1]].on_msg(JSON.parse_string(m[2]))
	for r: String in sky:
		sky[r].hand = hand
		sky[r].tick(delta)
	queue_redraw()


# ---- 手指 ----

func _where(at: Vector2) -> String:
	for r: String in _rects:
		if (_rects[r] as Rect2).has_point(at):
			return r
	return ""


func _on(r: String, at: Vector2) -> Vector2:
	var b: Rect2 = _rects[r]
	return ((at - b.position) / b.size).clamp(Vector2.ZERO, Vector2.ONE) * SCREEN


func press(i: int, at: Vector2) -> void:
	var r := _where(at)
	# 指尖按在缝上：两台都算按着了边（一个人看的时候，一根手指当两个人的）
	if sky.qing.phase == "seam" and absf(at.x - size.x / 2.0) < 90.0 and at.y > _rects.qing.position.y and at.y < _rects.qing.end.y:
		_touch[i] = "both"
		sky[left_one].press(i, _on(left_one, Vector2(_rects[left_one].end.x - 2.0, at.y)))
		sky[_right()].press(i, _on(_right(), Vector2(_rects[_right()].position.x + 2.0, at.y)))
		return
	_touch[i] = r
	if r != "":
		sky[r].press(i, _on(r, at))


func drag(i: int, at: Vector2) -> void:
	var was: String = _touch.get(i, "")
	if was == "both":
		return
	var r := _where(at)
	if r == was:
		if r != "":
			sky[r].drag(i, _on(r, at))
		return
	if was != "":
		sky[was].drag(i, _on(was, at))
		sky[was].release(i, _on(was, at))
	_touch[i] = r
	if r != "":
		sky[r].press(i, _on(r, at))


func release(i: int, at: Vector2) -> void:
	var was: String = _touch.get(i, "")
	_touch.erase(i)
	for r: String in (["qing", "mei"] if was == "both" else [was]):
		if r != "":
			sky[r].release(i, _on(r, at))


func _gui_input(event: InputEvent) -> void:
	if SkyUI.feed(self, event, _touch.has(SkyUI.MOUSE)):
		accept_event()


# ---- 画：一张木头桌子，两台手机 ----

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#1A1420"))
	for i in 7:                                       # 桌板
		var y := size.y * i / 7.0
		var c := Color("#33232A").lerp(Color("#2A1D27"), fposmod(sin(i * 7.7) * 3.1, 1.0))
		draw_rect(Rect2(0.0, y, size.x, size.y / 7.0 - 3.0), c)
		for k in 4:
			var yy := y + size.y / 7.0 * (0.2 + 0.2 * k)
			draw_line(Vector2(0.0, yy), Vector2(size.x, yy + sin(i + k) * 6.0), Color(0, 0, 0, 0.10), 2.0)
	if _rects.is_empty():
		return
	if note != "":
		var top: float = _rects.qing.position.y - _rects.qing.size.y * RIM
		draw_string(P.display(), Vector2(0.0, maxf(top - 44.0, 40.0)), note, HORIZONTAL_ALIGNMENT_CENTER, size.x, P.FS_BODY, P.PAPER_HI)
	for r: String in _rects:
		var b: Rect2 = _rects[r]
		var rim := b.size.y * RIM
		var body := StyleBoxFlat.new()
		body.bg_color = Color("#08070B")
		body.set_corner_radius_all(int(b.size.y * 0.075))
		body.shadow_color = Color(0, 0, 0, 0.5)
		body.shadow_size = int(rim * 1.6)
		body.shadow_offset = Vector2(0, rim * 0.8)
		body.border_color = Color("#4A4652")
		body.set_border_width_all(int(maxf(1.0, rim * 0.16)))
		body.anti_aliasing = true
		draw_style_box(body, b.grow_individual(rim * 0.94, rim, rim * 0.94, rim))
	for r: String in _rects:
		draw_texture_rect((_views[r] as SubViewport).get_texture(), _rects[r], false)
