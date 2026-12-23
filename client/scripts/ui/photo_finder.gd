extends Control
## 3D 画面里的取景框：手指在画面上拖着绕人转，两根手指推拉和平移；底下四张纸：镜头、天光、人、胶卷。
## 逛逛的时候多一张「去处」：哪张图、哪个季节、几岁都随便挑，不用先投胎。
## 只改这台机器上的画面：钟点和天气是借的（stage3d.borrow_air），姿势只摆 3D 小人（stage3d.pose），关掉全还回去。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Bits := preload("res://scripts/ui/photo_bits.gd")
const Looks := preload("res://scripts/ui/photo_looks.gd")
const Rig := preload("res://scripts/world3d/photo_rig3d.gd")
const Lab := preload("res://scripts/world3d/photo_lab.gd")
const Stage := preload("res://scripts/world3d/stage3d.gd")
const Vistas := preload("res://scripts/world3d/vistas.gd")
const Duo := preload("res://scripts/world3d/duo3d.gd")

signal shot
signal leave

const DAWN := 280.0      ## 钟能拨到几点（分钟）：四点四十天没亮，到夜里十点
const DUSK := 1320.0
const SEASON := {"spring": "春", "summer": "夏", "autumn": "秋", "winter": "冬"}
const AGE := {"childhood": "小时候", "teen": "少年", "young": "二十来岁", "middle": "中年", "old": "老了"}
## 姿势：[名字, 怎么摆, 停在第几秒]。duet 是两个人碰得着的（duo3d.gd），emote、loop 是各摆各的
const POSES := [
	{"name": "站着就好"},
	{"name": "牵着手", "duet": "hands", "t": 3.2},
	{"name": "挽着胳膊", "duet": "arm", "t": 3.2},
	{"name": "咬耳朵", "duet": "whisper", "t": 2.6},
	{"name": "撞一下肩膀", "duet": "bump", "t": 1.5},
	{"name": "理领子", "duet": "collar", "t": 2.4},
	{"name": "拉钩", "duet": "pinky", "t": 2.2, "any": true},
	{"name": "拍手歌", "duet": "clap", "t": 2.0},
	{"name": "猜拳", "duet": "rps", "t": 2.4},
	{"name": "冲镜头招手", "emote": "wave", "t": 0.9},
	{"name": "蹦起来", "emote": "joy", "t": 0.55},
	{"name": "不好意思", "emote": "shy", "t": 0.9},
	{"name": "坐下歇会儿", "loop": "sit"},
	{"name": "看风景", "loop": "gaze"},
]
const TURNS := ["看镜头", "侧过去", "背对着"]
const TABS := ["镜头", "天光", "人", "胶卷", "去处"]

var main: Node
var stage: CanvasLayer
var rig: Rig
var tab := -1
var pose := 0
var minute := 600.0
var weather := ""
var thirds := false
var duo: Node                  ## 合影那一头（photo_call.gd）：该不该先叫一声、应了没有
var _want := 0                 ## 叫了 TA、等着点头的那个姿势
var _n := 0                    ## 摆过几回姿势
var _turn := {"qing": 0, "mei": 0}
var _ui: Control
var _tabs: Array = []
var _slip: Control             ## 摊开的那张纸
var _box: VBoxContainer
var _shutter: Button
var _close: Button
var _clean: Button
var _wall: Button
var _say: Label
var _curtain: ColorRect
var _touch := {}               ## 按着的手指：序号 → 在哪
var _press := Vector2.INF
var _moved := 0.0
var _mark := Vector2.INF       ## 对焦框画在哪
var _mark_t := 9.0
var _pan := false
var _busy := false
var _ease: Tween              ## 镜头自己挪过去的那一下；手一碰就停


func _init(p_main: Node) -> void:
	main = p_main
	stage = main.world.stage3d
	duo = main.photo_call


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	main.world.modulate.a = 0.0    # 2D 的圈、牌子、雨丝是跟平时的镜头对齐的，镜头一转就错位
	minute = stage.minute
	weather = stage.weather if stage.weather in ["rain", "snow"] else ""
	_air()
	rig = Rig.new(stage)
	stage.add_child(rig)
	stage.pose = {"n": 0}
	stage.hush = true
	rig.greet(Lab.who(main.world))
	stage.lens = rig
	_ui = Control.new()
	_ui.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_ui.mouse_filter = MOUSE_FILTER_IGNORE
	_ui.draw.connect(_draw_frame)
	add_child(_ui)
	for i in TABS.size():
		if i == 4 and not main.offline_preview:
			break
		var c := Bits.Chip.new(TABS[i], open_tab.bind(i), 76.0)
		c.custom_minimum_size.x = 128
		_ui.add_child(c)
		_tabs.append(c)
	_slip = Control.new()
	_slip.mouse_filter = MOUSE_FILTER_STOP
	_slip.draw.connect(func() -> void: Kit.draw_sheet(_slip, Rect2(Vector2.ZERO, _slip.size), P.SHADE, 6.0))
	_slip.hide()
	_ui.add_child(_slip)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	_box.position = Vector2(24, 20)
	_box.resized.connect(_layout)
	_slip.add_child(_box)
	_shutter = Button.new()
	_shutter.name = "Shutter"
	_shutter.accessibility_name = "拍照"
	_shutter.focus_mode = FOCUS_NONE
	_shutter.size = Vector2(152, 152)
	for st in ["normal", "hover", "pressed"]:
		_shutter.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_shutter.draw.connect(_draw_shutter)
	_shutter.pressed.connect(func() -> void: shot.emit())
	_ui.add_child(_shutter)
	_close = Bits.Chip.new("收起", leave.emit, 76.0)
	_ui.add_child(_close)
	_wall = Bits.Chip.new("照片墙", func() -> void: main.sysmenu.open_album(true), 76.0)
	_ui.add_child(_wall)
	_clean = Bits.Chip.new("净屏", func() -> void: _ui.hide(), 76.0)
	_clean.tooltip_text = "点一下画面叫回来"
	_ui.add_child(_clean)
	_say = Kit.label(_ui, "", P.FS_LABEL, P.PAPER_HI, HORIZONTAL_ALIGNMENT_CENTER)
	_say.add_theme_color_override("font_outline_color", Color(P.INK, 0.75))
	_say.add_theme_constant_override("outline_size", 10)
	_say.mouse_filter = MOUSE_FILTER_IGNORE
	_curtain = ColorRect.new()
	_curtain.color = P.INK
	_curtain.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_curtain.mouse_filter = MOUSE_FILTER_IGNORE
	_curtain.hide()
	add_child(_curtain)
	duo.answered.connect(_on_answer)
	duo.over.connect(_on_over)
	resized.connect(_layout)
	_layout()
	var here := _here()
	if here.is_empty():
		hint("拖着转，滚轮或两指推近，点谁对谁")
	else:      # 正站在取景点上：镜头自己让出那个角度，钟点天气还是这会儿的
		frame_at(here, true)
		hint(str(here.n) + "，站这儿正好")


## 全还回去：镜头、姿势、钟点、天气、2D 那一层
func shut() -> void:
	set_process(false)
	duo.answered.disconnect(_on_answer)
	duo.over.disconnect(_on_over)
	duo.leave()
	stage.pose = {}
	stage.hush = false
	if is_instance_valid(rig):
		rig.close()
	stage.borrow_air({})
	if main.world != null:
		main.world.modulate.a = 1.0


func hint(s: String) -> void:
	_say.text = s
	_say.modulate.a = 1.0
	var tw := _say.create_tween()
	tw.tween_interval(3.5)
	tw.tween_property(_say, "modulate:a", 0.0, 0.6)


func _air() -> void:
	stage.borrow_air({"minute": minute, "night": Stage.night_at(minute), "weather": weather})


# ---------------------------------------------------------------- 四张纸 ----

func open_tab(i: int) -> void:
	tab = -1 if tab == i else i
	for k in _tabs.size():
		_tabs[k].on = k == tab
	fill()


func fill() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_slip.visible = tab >= 0
	if tab < 0:
		return
	call(["_lens_page", "_air_page", "_pose_page", "_look_page", "_place_page"][tab])
	_box.reset_size()
	_layout.call_deferred()


## 一排签，摆不下就折行
func _row(chips: Array, head := "") -> void:
	var row := HFlowContainer.new()
	if head != "":
		var l := Kit.label(row, head, P.FS_LABEL, P.INK)
		l.add_theme_font_override("font", P.display())
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.size_flags_horizontal = SIZE_SHRINK_BEGIN
		l.custom_minimum_size = Vector2(0, 64)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	for c: Control in chips:
		row.add_child(c)
	_box.add_child(row)


func _lens_page() -> void:
	_spot_row()
	var chips: Array = []
	for mm: float in Rig.LENS:
		var c := Bits.Chip.new("%d" % int(mm), _zoom_to.bind(mm))
		c.on = absf(rig.mm - mm) < 0.5
		chips.append(c)
	var g := Bits.Chip.new("三分线", func() -> void:
		thirds = not thirds
		fill()
		_ui.queue_redraw())
	g.on = thirds
	chips.append(g)
	chips.append(Bits.Chip.new("重新框人", _reframe))
	_row(chips, "焦段")
	var b := Bits.Slide.new("虚化", 0.0, 1.0, func(v: float) -> String: return "关" if v < 0.02 else "%d" % int(round(v * 100.0)))
	b.put(rig.blur)
	b.moved.connect(func(v: float) -> void: rig.blur = v)
	_box.add_child(b)
	var r := Bits.Slide.new("倾斜", -20.0, 20.0, func(v: float) -> String: return "%d°" % int(round(v)))
	r.zero = 0.0
	r.put(rig.roll)
	r.moved.connect(func(v: float) -> void: rig.roll = v)
	_box.add_child(r)


## 这张图的取景点。平时要走过去才拍得着；逛逛的时候点一下人就过去
func _spot_row() -> void:
	var chips: Array = []
	var here := _here()
	for v: Dictionary in Vistas.of(str(main.world.scene.id)):
		var c := Bits.Chip.new(str(v.n), take.bind(v))
		c.on = here.get("n", "") == v.n
		c.modulate.a = 1.0 if c.on or main.offline_preview else 0.55
		chips.append(c)
	if not chips.is_empty():
		_row(chips, "取景点")


func _floor() -> int:
	var w: Node = main.world
	var best := 0
	for i in (w.scene.floors as Array).size():
		if absf(float(w.scene.floors[i]) - w.me().position.y) < absf(float(w.scene.floors[best]) - w.me().position.y):
			best = i
	return best


func _here() -> Dictionary:
	var w: Node = main.world
	return Vistas.near(str(w.scene.id), w.me().position.x, _floor(), (w.scene.floors as Array).size() - 1)


## keep：季节是人自己挑的，别动。
## 用这个取景点：人在跟前就摆镜头、借那会儿的光；离得远就说往哪边走
func take(v: Dictionary, keep := false) -> void:
	var w: Node = main.world
	var fl := int(v.floor) if int(v.floor) >= 0 else (w.scene.floors as Array).size() - 1
	if main.offline_preview:
		_curtain.show()
		if v.s != "" and stage.season != v.s and not keep:
			w.set_season(v.s, 0)
		stand(float(v.x), float(w.scene.floors[fl]))
		await get_tree().process_frame
		await get_tree().process_frame
		stage._sync_actors(0.0)
		_curtain.hide()
	elif fl != _floor():
		hint("在%s" % ("楼上" if fl < _floor() else "楼下"))
		return
	elif absf(w.me().position.x - float(v.x)) >= Vistas.NEAR:
		hint("再往%s走走" % ("右" if float(v.x) > w.me().position.x else "左"))
		return
	minute = float(v.m)
	weather = v.w if (v.w != "snow" or stage.season == "winter") and (v.w != "rain" or stage.season != "winter") else ""
	_air()
	if can_pose(int(v.pose), Lab.who(w)):
		pick(int(v.pose))
	_turn = {"qing": int(v.turn[0]), "mei": int(v.turn[1])}
	frame_at(v, false)
	rig.look = int(v.k)
	fill()


## 镜头摆成取景点那样。人站得有点偏也照他们站的地方对
func frame_at(v: Dictionary, soft: bool) -> void:
	var who := Lab.who(main.world)
	rig.greet(who)
	if who.is_empty():
		return
	var foot: float = (who[0] as Node3D).global_position.y
	var to := {"a": [rig.mark.x, foot + float(v.up), rig.mark.z], "y": v.y, "p": v.p, "d": v.d, "l": v.l, "b": v.b, "r": 0.0, "f": 0.0, "k": rig.look, "s": rig.look_k}
	if _ease != null:
		_ease.kill()
	if not soft:
		rig.load_frame(to)
		return
	var from := rig.frame()
	_ease = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_ease.tween_interval(0.35)
	_ease.tween_method(func(k: float) -> void:
		var f := to.duplicate()
		for key: String in ["y", "p", "d", "l", "b"]:
			f[key] = lerpf(float(from[key]), float(to[key]), k)
		f.a = [lerpf(from.a[0], to.a[0], k), lerpf(from.a[1], to.a[1], k), lerpf(from.a[2], to.a[2], k)]
		rig.load_frame(f), 0.0, 1.0, 1.1)


## 换焦段时人站着不变大：镜头跟着退或者进，变的是身后的景有多近
func _zoom_to(mm: float) -> void:
	rig.dist *= mm / rig.mm
	rig.mm = mm
	fill()


func _reframe() -> void:
	rig.greet(Lab.who(main.world))
	fill()


func _air_page() -> void:
	var s := Bits.Slide.new("几点", DAWN, DUSK, func(v: float) -> String: return P.clock(v))
	var band := PackedColorArray()
	for i in 48:
		var m := lerpf(DAWN, DUSK, (i + 0.5) / 48.0)
		var pal: Array = Stage.palette_at(m, Stage.night_at(m), 0.0)
		band.append((pal[3] as Color).lerp(pal[4], 0.5))
	s.band = band
	s.put(minute)
	s.moved.connect(func(v: float) -> void:
		minute = v
		_air())
	_box.add_child(s)
	var chips: Array = []
	for w: Array in [["", "晴"], ["cloudy", "阴"], ["rain", "雨"], ["snow", "雪"]]:
		if w[0] == "snow" and stage.season != "winter" or w[0] == "rain" and stage.season == "winter":
			continue
		var c := Bits.Chip.new(w[1], func() -> void:
			weather = w[0]
			_air()
			fill())
		c.on = weather == w[0]
		chips.append(c)
	for t: Array in [["日出", 345.0], ["正午", 720.0], ["黄昏", 1075.0], ["蓝调", 1135.0], ["深夜", 1260.0]]:
		chips.append(Bits.Chip.new(t[0], func() -> void:
			minute = t[1]
			_air()
			fill()))
	_row(chips)


func _pose_page() -> void:
	var who := Lab.who(main.world)
	var chips: Array = []
	for i in POSES.size():
		if not can_pose(i, who):
			continue
		var c := Bits.Chip.new(POSES[i].name, pick.bind(i))
		c.on = (_want if duo.waiting() else pose) == i
		chips.append(c)
	_row(chips)
	var p: Dictionary = POSES[pose]
	if p.has("duet") or p.has("emote"):
		var most: float = float(Duo.SHOW[p.duet].len) if p.has("duet") else 2.4
		var s := Bits.Slide.new("哪一刻", 0.1, most, func(v: float) -> String: return "%.1f 秒" % v)
		s.put(float(stage.pose.get("t", p.t)))
		s.moved.connect(func(v: float) -> void: stage.pose.t = v)
		_box.add_child(s)
	var turns: Array = []
	if not p.has("duet") and not p.has("loop"):
		for f: Node3D in who:
			var r: String = f.role
			turns.append(Bits.Chip.new("%s：%s" % [main.names.get(r, P.ROLE_NAME[r]), TURNS[_turn[r]]], func() -> void:
				_turn[r] = (_turn[r] + 1) % TURNS.size()
				fill()))
	var folk := Bits.Chip.new("路人入镜", func() -> void:
		stage.hush = not stage.hush
		fill())
	folk.on = not stage.hush
	turns.append(folk)
	_row(turns)


func can_pose(i: int, who: Array) -> bool:
	var p: Dictionary = POSES[i]
	if not p.has("duet"):
		return true
	return who.size() == 2 and who[0].stage == who[1].stage and absf(who[0].position.x - who[1].position.x) < 4.8 and (p.has("any") or who[0].stage in Duo.SHOW[p.duet].at)


## 点了一个姿势。对门是个在场的人，先叫一声，TA 点头了才摆；站好了以后随便换
func pick(i: int) -> void:
	if i > 0 and duo.should_ask():
		_want = i
		if not duo.waiting() or int(duo.now.get("pose", 0)) != i:
			duo.ask(i)
		hint("叫%s了，等 TA 点头" % duo.their_name())
		fill()
		return
	if duo.together() and duo.mine():
		duo.ask(i)
	strike(i)


func _on_answer(yes: bool) -> void:
	if yes:
		main.juice.cue("stamp", -8)
		hint("%s站过来了" % duo.their_name())
		var i := _want if can_pose(_want, Lab.who(main.world)) else 0
		strike(i)
	else:
		hint("%s这会儿不方便，先拍自己的" % duo.their_name())
		fill()
	_want = 0


func _on_over() -> void:
	hint("%s走开了" % duo.their_name())
	strike(0)


func strike(i: int) -> void:
	pose = i
	_n += 1
	stage.pose = (POSES[i] as Dictionary).duplicate()
	stage.pose.n = _n
	fill()


func _look_page() -> void:
	var chips: Array = []
	for i in Looks.LOOKS.size():
		var l: Dictionary = Looks.LOOKS[i]
		var sw: Array = [] if i == 0 else [Color(l.get("dark", Color("#444444")), 1.0), Color(l.get("light", Color("#dddddd")), 1.0)]
		var c := Bits.Chip.new(l.name, func() -> void:
			rig.look = i
			fill(), 64.0, sw)
		c.on = rig.look == i
		chips.append(c)
	_row(chips)
	if rig.look > 0:
		var s := Bits.Slide.new("浓淡", 0.0, 1.0, func(v: float) -> String: return "%d" % int(round(v * 100.0)))
		s.put(rig.look_k)
		s.moved.connect(func(v: float) -> void: rig.look_k = v)
		_box.add_child(s)


func _place_page() -> void:
	var w: Node = main.world
	var chips: Array = []
	for id: String in w.scenes:
		if not Stage.supports(id):
			continue
		var c := Bits.Chip.new(str(w.scenes[id].name), go.bind(id))
		c.on = str(w.scene.id) == id
		chips.append(c)
	_row(chips)
	var more: Array = []
	for s: String in SEASON:
		var c := Bits.Chip.new(SEASON[s], func() -> void:
			if weather == "rain" and s == "winter" or weather == "snow" and s != "winter":
				weather = ""
			w.set_season(s, 0)
			_air()
			fill())
		c.on = stage.season == s
		more.append(c)
	for g: String in AGE:
		var c := Bits.Chip.new(AGE[g], func() -> void:
			w.set_stage(g)
			_settle.call_deferred())
		c.on = str(w.me().stage) == g
		more.append(c)
	_row(more)


## 逛逛：换个地方，两个人一起过去
func go(id: String, keep := false) -> void:
	var w: Node = main.world
	var sc: Dictionary = w.scenes[id]
	stand(float(sc.width) * 0.45)
	if str(w.scene.id) == id:
		_settle()
		return
	_curtain.show()
	var y := float(sc.floors[-1])
	for r: String in w.actors:
		var a: Node2D = w.actors[r]
		a.position.y = y
		a.net_target = a.position
		a.walk_target = a.position
	w._enter_scene(sc)
	_air()
	await get_tree().process_frame
	_settle()
	var best: Array = Vistas.of(id)
	if best.is_empty():
		await get_tree().process_frame
		_curtain.hide()
	else:
		await take(best[0], keep)


## 照片墙上点了空格：换到那个季节，去那儿
func visit(map: String, season: String) -> void:
	main.world.set_season(season, 0)
	if weather == ("rain" if season == "winter" else "snow"):
		weather = ""
	await go(map, true)


func stand(x: float, y := NAN) -> void:
	var w: Node = main.world
	var me: Node2D = w.me()
	me.position.x = x
	if is_finite(y):
		me.position.y = y
	me.walk_target = me.position
	for r: String in w.actors:
		if r != w.my_role:
			var o: Node2D = w.actors[r]
			o.visible = true
			o.position = me.position + Vector2(95, 0)
			o.net_target = o.position
			o.walk_target = o.position


func _settle() -> void:
	stage._sync_actors(0.0)
	strike(0 if not can_pose(pose, Lab.who(main.world)) else pose)
	rig.greet(Lab.who(main.world))
	fill()


# ---------------------------------------------------------------- 手指 ----

func _gui_input(e: InputEvent) -> void:
	if _busy:
		return
	if _ease != null and (e is InputEventScreenTouch or e is InputEventMouseButton):
		_ease.kill()
		_ease = null
	var st := e as InputEventScreenTouch
	if st != null:
		if st.pressed:
			_touch[st.index] = st.position
		else:
			_touch.erase(st.index)
		_moved = 99.0 if _touch.size() > 1 else _moved
		return
	var sd := e as InputEventScreenDrag
	if sd != null:
		if _touch.size() == 2 and _touch.has(sd.index):
			var ids := _touch.keys()
			var other: Vector2 = _touch[ids[0] if ids[1] == sd.index else ids[1]]
			var was: Vector2 = _touch[sd.index]
			var a := was.distance_to(other)
			var b := sd.position.distance_to(other)
			if a > 8.0 and b > 8.0:
				dolly(a / b)
			pan((sd.position - was) * 0.5)
		_touch[sd.index] = sd.position
		return
	var mg := e as InputEventMagnifyGesture
	if mg != null:
		dolly(1.0 / maxf(mg.factor, 0.2))
		return
	var mb := e as InputEventMouseButton
	if mb != null:
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			dolly(0.92)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			dolly(1.0 / 0.92)
		elif mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if mb.pressed:
				_press = mb.position
				_moved = 0.0
				_pan = mb.button_index != MOUSE_BUTTON_LEFT or mb.shift_pressed
			else:
				if _moved < 14.0 and _press.is_finite():
					_tap(mb.position)
				_press = Vector2.INF
		return
	var mm := e as InputEventMouseMotion
	if mm != null and _press.is_finite() and _touch.size() < 2:
		_moved += mm.relative.length()
		if _moved > 10.0:
			if _pan:
				pan(mm.relative)
			else:
				orbit(mm.relative)


func orbit(by: Vector2) -> void:
	# 焦段越长转得越慢，手上的轻重才一样
	var k := 0.16 * clampf(40.0 / rig.mm, 0.25, 1.4)
	rig.yaw -= by.x * k
	rig.pitch += by.y * k * 0.7
	rig.hold()


func dolly(k: float) -> void:
	rig.dist *= k
	rig.hold()


## 平移：画面上的东西跟着手指走
func pan(by: Vector2) -> void:
	var m := 2.0 * rig.dist * Rig.SENSOR * 0.5 / rig.mm * rig.tall / maxf(size.y, 1.0)
	var b: Basis = stage.cam.global_basis
	rig.mark += (-b.x * by.x + b.y * by.y) * m
	var wide := float(main.world.scene.width) / 100.0
	rig.mark = Vector3(clampf(rig.mark.x, 0.5, wide - 0.5), clampf(rig.mark.y, 0.15, 7.0), clampf(rig.mark.z, -12.0, 1.5))


## 点到人就对着那个人，点到别处就对着那么远
func _tap(at: Vector2) -> void:
	if not _ui.visible:
		_ui.show()
		return
	var cam: Camera3D = stage.cam
	var k := Vector2(stage.vp.size) / size
	var best: Node3D = null
	for f: Node3D in Lab.who(main.world):
		var foot := cam.unproject_position(f.global_position) / k
		var head := cam.unproject_position(f.global_position + Vector3(0, float(f.height) * f.scale.y, 0)) / k
		var h := absf(foot.y - head.y)
		if Rect2(head.x - h * 0.2, head.y - h * 0.05, h * 0.4, h * 1.1).has_point(at):
			best = f
	if best != null:
		rig.subjects = [best]
		rig.focus = 0.0
	else:
		var from := cam.project_ray_origin(at * k)
		var ray := cam.project_ray_normal(at * k)
		var d := 40.0
		if ray.y < -0.01:
			d = minf(-from.y / ray.y, 40.0)
		if ray.z < -0.05:
			d = minf(d, (-6.0 - from.z) / ray.z if from.z > -6.0 else d) if ray.y >= -0.01 else d
		rig.focus = maxf(-(cam.global_transform.affine_inverse() * (from + ray * d)).z, 0.4)
	_mark = at
	_mark_t = 0.0
	main.juice.cue("tap", -6)


func _process(delta: float) -> void:
	var look := {}
	for r: String in _turn:
		look[r] = Lab.facing(_turn[r], rig.yaw, r == _left())
	stage.pose.turn = look
	if rig.subjects.any(func(x: Variant) -> bool: return not is_instance_valid(x)):
		rig.subjects = Lab.who(main.world)
	rig.tall = size.y / maxf(minf(size.y, size.x * 9.0 / 16.0), 1.0)
	if _mark_t < 1.2:
		_mark_t += delta
		_ui.queue_redraw()


## 站在画面左边的是谁：侧过去的时候朝着对方
func _left() -> String:
	return Lab.left_of(Lab.who(main.world))


# ---------------------------------------------------------------- 快门 ----

func shoot() -> Image:
	_busy = true
	_curtain.show()
	var img := await Lab.expose(stage, rig, _size)
	if is_inside_tree():
		_curtain.hide()
	_busy = false
	return img


var _size := Vector2i.ZERO   ## 洗多大；0 是照机器定（截图、测试用小的）


## 这张的底片：够在哪台机器上再洗一遍
func film() -> Dictionary:
	var w: Node = main.world
	var spots := []
	for f: Node3D in Lab.who(w):
		spots.append([f.role, snappedf(w.actors[f.role].position.x, 1.0)])
	return {"v": 1, "map": str(w.scene.id), "y": w.me().position.y, "m": roundf(minute), "w": weather, "se": stage.season, "st": str(w.me().stage), "who": spots, "pose": pose, "t": snappedf(float(stage.pose.get("t", 0.0)), 0.01), "turn": [_turn.qing, _turn.mei], "h": int(stage.hush), "on": rig.subjects.filter(is_instance_valid).map(func(x: Node3D) -> String: return x.role), "fr": rig.frame()}


## 相框里拍到了谁（名字先青后梅）、左右是不是反着的
func seen() -> Dictionary:
	var names := []
	var xs := []
	var cam: Camera3D = stage.cam
	for r: String in ["qing", "mei"]:
		var f: Node3D = stage.figures.get(r)
		if f == null or not f.visible or not Lab.who(main.world).has(f):
			continue
		var head := f.global_position + Vector3(0, float(f.height) * f.scale.y * 0.85, 0)
		if cam.is_position_behind(head):
			continue
		var at := cam.unproject_position(head) / Vector2(stage.vp.size) * size
		if frame_rect().has_point(at):
			names.append(main.world.actors[r].display_name)
			xs.append(at.x)
	return {"names": names, "swap": xs.size() == 2 and xs[0] > xs[1]}


func frame_rect() -> Rect2:
	var window := Vector2(16, 9) * minf(size.x / 16.0, size.y / 9.0)
	return Rect2((size - window) / 2.0, window)


# ---------------------------------------------------------------- 画 ----

func _layout() -> void:
	if _slip == null:
		return
	var safe := Kit.safe_sides(self)
	var left := 32.0 + safe.x
	var right := size.x - 32.0 - safe.y
	var x := left
	for c: Control in _tabs:
		c.size = c.custom_minimum_size
		c.position = Vector2(x, size.y - 28.0 - c.size.y)
		x += c.size.x + 8.0
	_box.size.x = minf(right - left - 220.0, 1180.0) - 48.0
	_slip.size = Vector2(_box.size.x + 48.0, _box.get_combined_minimum_size().y + 40.0)
	_slip.position = Vector2(left, size.y - 28.0 - 76.0 - 14.0 - _slip.size.y)
	_shutter.position = Vector2(right - 152.0, size.y * 0.5 - 76.0)
	_close.size = _close.custom_minimum_size
	_close.position = Vector2(right - _close.size.x, 28.0)
	_wall.size = _wall.custom_minimum_size
	_wall.position = Vector2(_close.position.x - _wall.size.x - 10.0, 28.0)
	_clean.size = _clean.custom_minimum_size
	_clean.position = Vector2(right - _clean.size.x, size.y - 28.0 - _clean.size.y)
	_say.position = Vector2(0, 40)
	_say.size = Vector2(size.x, 44)
	_ui.queue_redraw()


func _draw_shutter() -> void:
	var c := _shutter.size * 0.5
	_shutter.draw_circle(c, 74, Color(P.INK, 0.9), true, -1, true)
	_shutter.draw_circle(c, 70, P.PAPER_HI, true, -1, true)
	_shutter.draw_circle(c, 60, P.INK, true, -1, true)
	_shutter.draw_circle(c, 50 if _shutter.button_pressed else 56, P.MEI, true, -1, true)
	_shutter.draw_string(P.display(), c + Vector2(-50, 12), "拍照", HORIZONTAL_ALIGNMENT_CENTER, 100, P.FS_BODY, P.PAPER_HI)


func _draw_frame() -> void:
	var f := frame_rect()
	for p in [f.position, Vector2(f.end.x, f.position.y), f.end, Vector2(f.position.x, f.end.y)]:
		var d: Vector2 = (size * 0.5 - p).sign()
		var at: Vector2 = p + d * 18
		var tick := PackedVector2Array([at + Vector2(0, d.y * 52), at, at + Vector2(d.x * 52, 0)])
		_ui.draw_polyline(tick, Color(P.INK, 0.5), 7, true)
		_ui.draw_polyline(tick, P.PAPER_HI, 3.5, true)
	for r in [Rect2(Vector2.ZERO, Vector2(size.x, f.position.y)), Rect2(Vector2.ZERO, Vector2(f.position.x, size.y))]:
		if r.has_area():
			_ui.draw_rect(r, Color(P.INK, 0.62))
			_ui.draw_rect(Rect2(size - r.size, r.size), Color(P.INK, 0.62))
	if thirds:
		for i in [1, 2]:
			var x: float = f.position.x + f.size.x * i / 3.0
			var y: float = f.position.y + f.size.y * i / 3.0
			_ui.draw_line(Vector2(x, f.position.y), Vector2(x, f.end.y), Color(P.PAPER_HI, 0.42), 1.5)
			_ui.draw_line(Vector2(f.position.x, y), Vector2(f.end.x, y), Color(P.PAPER_HI, 0.42), 1.5)
	if _mark_t < 1.2:
		var k := 1.0 - pow(1.0 - clampf(_mark_t / 0.18, 0.0, 1.0), 3.0)
		var half := lerpf(74.0, 46.0, k)
		_ui.draw_rect(Rect2(_mark - Vector2.ONE * half, Vector2.ONE * half * 2.0), Color(P.LAMP, clampf((1.2 - _mark_t) * 3.0, 0.0, 1.0)), false, 3.0)
