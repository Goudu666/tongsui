extends Control
## 合影：叫 TA 一起，两个人都点头才摆姿势；按了快门，底片到对门手里，两台机器各洗一张（服务器 photo.ts，WORLD 的 photo 那一栏）。
## 拿相机的那边在取景框里（photo_finder.gd）问这儿：该不该先叫一声、应了没有。被叫的这边：顶上一张条子，点头以后站好别动，
## 听见快门响，相片落下来。和拉钩、习惯一样自己管自己：main.gd 只在收到 WORLD、收到底片的时候叫一声。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Bits := preload("res://scripts/ui/photo_bits.gd")
const Finder := preload("res://scripts/ui/photo_finder.gd")
const Lab := preload("res://scripts/world3d/photo_lab.gd")
const SnapAlbum := preload("res://scripts/ui/snap_album.gd")
const DayAlbum := preload("res://scripts/ui/day_album.gd")
const PhotoStory := preload("res://scripts/ui/photo_story.gd")
const LifeTime := preload("res://scripts/ui/life_time.gd")

signal answered(yes: bool)     ## 我叫的那一声有了回音
signal over                    ## 本来站好了的，散了

const PRINT := Vector2(1040, 585)   ## 落下来那张相片多大
const RIM := 26.0
const STAY := 6.0

var m: Node
var now := {}                  ## WORLD 的 photo：{by, pose, st}，没人叫是空的
var ready_here := false        ## 这个服务器认得合影
var _box := {}                 ## 这会儿顶上那张条子的字和钮
var _slip: Control
var _text: Label
var _yes: Button
var _no: Button
var _posed := false            ## 台上的姿势是这儿摆的（取景框开着的时候归取景框）
var _n := 0
var _flash: ColorRect
var _print: Control
var _tex: Texture2D
var _cap := ""
var _busy := false


func _init(main: Node) -> void:
	m = main
	name = "PhotoCall"
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = m.ui.theme
	_flash = ColorRect.new()
	_flash.color = P.PAPER_HI
	_flash.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_flash.mouse_filter = MOUSE_FILTER_IGNORE
	_flash.hide()
	add_child(_flash)
	_slip = Control.new()
	_slip.mouse_filter = MOUSE_FILTER_STOP
	_slip.draw.connect(func() -> void:
		Kit.draw_sheet(_slip, Rect2(Vector2.ZERO, _slip.size), P.SHADE, 6.0)
		_slip.draw_rect(Rect2(0, 0, 12, _slip.size.y), P.role_color(_other())))
	_slip.hide()
	add_child(_slip)
	_text = Kit.label(_slip, "", P.FS_BODY, P.INK)
	_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	_yes = Bits.Chip.new("来", func() -> void: _say(true), 76.0)
	_no = Bits.Chip.new("等会儿", func() -> void: _say(false), 76.0)
	_yes.on = true
	_slip.add_child(_yes)
	_slip.add_child(_no)
	_print = Control.new()
	_print.size = PRINT + Vector2(RIM * 2.0, RIM + 92.0)
	_print.pivot_offset = _print.size * 0.5
	_print.draw.connect(_draw_print)
	_print.gui_input.connect(func(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.pressed:
			_put_away())
	_print.hide()
	add_child(_print)
	resized.connect(_layout)


func reset() -> void:
	now = {}
	ready_here = false
	_show_slip()
	_stand(false)
	if _print != null:
		_print.hide()


func _other() -> String:
	return "mei" if str(m.my_role) == "qing" else "qing"


func their_name() -> String:
	return str(m.names.get(_other(), "TA"))


# ---------------------------------------------------------------- 拿相机的那边 ----

## 摆姿势之前该不该先叫一声：对门是个在场的人（电脑陪着的也算），又站在画面里
func should_ask() -> bool:
	return ready_here and not m.offline_preview and m._partner_online == true and not together() and m.world != null and Lab.who(m.world).size() == 2


func together() -> bool:
	return now.get("st", "") == "yes"


func mine() -> bool:
	return str(now.get("by", "")) == str(m.my_role)


func waiting() -> bool:
	return mine() and now.get("st", "") == "ask"


func ask(pose: int) -> void:
	if m.net != null:
		m.net.send_photo({"ask": pose})


## 收起相机、不拍了
func leave() -> void:
	if m.net != null and mine() and now.get("st", "") in ["ask", "yes"]:
		m.net.send_photo({"yes": false})


func send_film(film: Dictionary) -> bool:
	if not together() or not mine() or m.net == null:
		return false
	m.net.send_photo({"film": film})
	return true


# ---------------------------------------------------------------- 收消息 ----

func on_world(data: Dictionary) -> void:
	ready_here = data.get("photo") is Dictionary
	var next: Dictionary = data.photo if ready_here else {}
	if next == now:
		return
	var was := now
	now = next
	var st := str(now.get("st", ""))
	if was.get("st", "") == "ask" and str(was.get("by", "")) == str(m.my_role):
		answered.emit(st == "yes")
	elif was.get("st", "") == "yes" and st != "yes":
		over.emit()
	if st == "ask" and not mine() and was.get("st", "") != "ask":
		m.juice.cue("page")
	_show_slip()
	_stand(st == "yes" and not mine())


## 被叫的这边：顶上那张条子
func _show_slip() -> void:
	if _slip == null:
		return
	var st := str(now.get("st", ""))
	_slip.visible = not mine() and st in ["ask", "yes"]
	if not _slip.visible:
		return
	move_to_front()
	var pose := clampi(int(now.get("pose", 0)), 0, Finder.POSES.size() - 1)
	var how := "" if pose == 0 else "：" + str(Finder.POSES[pose].name)
	_text.text = "%s想跟你合张影%s" % [their_name(), how] if st == "ask" else "%s在取景，站好别动" % their_name()
	_yes.visible = st == "ask"
	_no.say("等会儿" if st == "ask" else "不拍了")
	_layout()


func _say(yes: bool) -> void:
	if m.net == null:
		return
	if yes and m.sysmenu.studio != null:   # 我也正拿着相机：先收起来，站过去
		m.sysmenu.close_studio()
	m.net.send_photo({"yes": yes})
	m.juice.cue("tap", -6)
	_slip.hide()


## 点了头：自己这台上也摆成那样，看得见两个人站好了
func _stand(on: bool) -> void:
	var st: Node = m.world.stage3d if m.world != null else null
	if st == null or m.sysmenu.studio != null:
		_posed = false
		return
	if on:
		_n += 1
		_posed = true
		st.pose = pose_of(int(now.get("pose", 0)), -1.0, _n)
	elif _posed:
		_posed = false
		st.pose = {}


static func pose_of(i: int, t: float, n: int) -> Dictionary:
	var p: Dictionary = (Finder.POSES[clampi(i, 0, Finder.POSES.size() - 1)] as Dictionary).duplicate()
	if t > 0.0:
		p.t = t
	p.n = n
	return p


## 底片到了：照着洗一张，放进自己的相册，再落到眼前
func on_film(data: Dictionary) -> void:
	if _busy or not data.get("film") is Dictionary or m.world == null:
		return
	var film: Dictionary = data.film
	var st: Node = m.world.stage3d
	if st == null or not st.active() or str(m.world.scene.id) != str(film.map):
		m._toast("拍好了，相片在%s那儿" % their_name())
		return
	if m.sysmenu.studio != null:
		m.sysmenu.close_studio()
	_busy = true
	m.juice.cue("act_photo")
	move_to_front()
	_flash.modulate.a = 1.0
	_flash.show()
	var img: Image = await Lab.develop(m.world, film, pose_of(int(film.pose), float(film.t), 0))
	_busy = false
	if not is_inside_tree():
		return
	create_tween().tween_property(_flash, "modulate:a", 0.0, 0.5).finished.connect(_flash.hide)
	if m.world == null:
		return
	_stand(together() and not mine())
	if img == null or img.is_empty():
		return
	var meta := PhotoStory.describe(m.world.scene, m.life, m.content, [m.real_names.get("qing", ""), m.real_names.get("mei", "")], false, m.world.me().position)
	SnapAlbum.keep(img, note(m, film, meta))
	img.resize(int(PRINT.x), int(PRINT.y), Image.INTERPOLATE_LANCZOS)
	_drop_print(ImageTexture.create_from_image(img), str(meta.get("caption", "")))


## 相册里那条记录：哪一世、第几章、哪儿、什么季节，连底片
static func note(main: Node, film: Dictionary, meta: Dictionary) -> Dictionary:
	var out := {"map": film.map, "place": meta.get("place", ""), "season": film.se, "minute": film.m, "weather": film.w, "stage": film.st,
		"cap": str(meta.get("caption", "")), "label": "随手留影", "film": film}
	if not main.offline_preview:
		var turn := int(main.life.get("turn", 0))
		var t := LifeTime.at(turn)
		out.merge({"line": DayAlbum.line, "life": int(main.life.get("life", 1)), "turn": turn, "ch": main.guide.chapter_at(int(t.age)), "label": "%d 岁 · %s" % [int(t.age), str(meta.get("place", ""))]}, true)
	return out


# ---------------------------------------------------------------- 相片落下来 ----

func _drop_print(tex: Texture2D, cap: String) -> void:
	_tex = tex
	_cap = cap
	_print.show()
	_print.queue_redraw()
	_layout()
	_print.rotation = -0.12
	_print.scale = Vector2.ONE * 1.25
	_print.modulate.a = 0.0
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_print, "rotation", -0.025, 0.5)
	tw.tween_property(_print, "scale", Vector2.ONE, 0.5)
	tw.tween_property(_print, "modulate:a", 1.0, 0.2)
	get_tree().create_timer(STAY).timeout.connect(func() -> void:
		if is_instance_valid(self) and _tex == tex:
			_put_away())


func _put_away() -> void:
	if _tex == null:
		return
	_tex = null
	m.juice.cue("page", -4)
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(_print, "position:y", size.y + 80.0, 0.35)
	tw.tween_property(_print, "rotation", 0.1, 0.35)
	tw.chain().tween_callback(_print.hide)
	m._toast("放进相册了")


func _draw_print() -> void:
	var r := Rect2(Vector2.ZERO, _print.size)
	var ci := _print.get_canvas_item()
	Paper.slab(ci, Rect2(r.position + Vector2(10, 12), r.size), Color(P.INK, 0.28))
	Paper.slab(ci, r, P.PAPER_HI)
	Paper.stroke(ci, Paper.outline(r, 2.0), P.INK, 3.0, true, 2.0)
	if _tex != null:
		_print.draw_texture_rect(_tex, Rect2(Vector2(RIM, RIM), PRINT), false)
	_print.draw_string(P.display(), Vector2(RIM + 4, PRINT.y + RIM + 60), _cap, HORIZONTAL_ALIGNMENT_LEFT, PRINT.x * 0.62, P.FS_BODY, P.INK)
	_print.draw_string(P.font(), Vector2(RIM, PRINT.y + RIM + 58), "%s给你俩拍的" % their_name(), HORIZONTAL_ALIGNMENT_RIGHT, PRINT.x - 4, P.FS_LABEL, P.INK_MID)


func _layout() -> void:
	if _slip == null:
		return
	var w := 44.0 + P.font().get_string_size(_text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_BODY).x + 32.0
	_text.position = Vector2(44, 28)
	_text.size = Vector2(w - 76.0, 56)
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for b: Button in [_yes, _no]:
		if b.visible:
			b.size = b.custom_minimum_size
			b.position = Vector2(w, 18)
			w += b.size.x + 10.0
	_slip.size = Vector2(w + 14.0, 112)
	_slip.position = Vector2((size.x - _slip.size.x) * 0.5, 36)
	if _tex != null:
		_print.position = (size - _print.size) * 0.5
