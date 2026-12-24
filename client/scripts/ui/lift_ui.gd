extends Control
## 捎一程（服务器 server/src/lift.ts，docs/BIRTH.md 第十节）：富贵人家的「叫车」，穷人家孩子的「抄近路」，和 TA 那辆车来接我的「上车」。
## 纸带底下一张小签，点开是「去哪儿」的相片卡；定了地方，车从镜头前头开过来把人接走（world3d/ride3d.gd），那头车开走人站在那儿。
## 去得了去不了照旧由服务器定，这儿只管演。画面退回 2D 的设备没有车，直接到。
## 和「拉个钩」一样自己管自己：main.gd 只在收到 WORLD 的时候叫一声。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Near := preload("res://scripts/ui/near.gd")
const Card := preload("res://scripts/ui/lift_card.gd")
const Ride := preload("res://scripts/world3d/ride3d.gd")
const CARD_W := 1640.0
const BOX := "LiftPlaces"
const GAP := 12.0
const PULSE := 1.6
const COME := 1.6  ## 家里的车来接（fetched）：最多等这么久图换过去，换不过去也先把车演了
const CARD := 0.55 ## 两个人下了车，站一站再摆卡
const NO_ROAD := ["greatwall", "snowtown", "seaside", "lantern", "station"]  ## 车开不上去的图：下车那一段不演，人直接站在那儿
const VIEW := 2.2 ## 专门跑去看的风景：先让人看两眼再摆卡
const LOST := 3.0  ## 车等了这么久服务器还没把人挪过去：没去成，人下来

var m: Node
var tag: BaseButton
var _can := ""            ## 我会哪一种（car / lane / 空）
var _on: Dictionary = {}  ## 这一段里 TA 刚叫过的那一趟 {role, by, to}
var _on_key := ""
var _text := ""
var _pulse := 0.0
var _by := ""             ## 正坐着的是哪一种（空：没在路上）
var _to := ""
var _wait := 0.0
var _ride: Ride
var _driver: Node3D
var _then := Callable()   ## 家里的车把两个人接过来了：演完了叫它摆卡（空：没有这回事）
var _come := ""           ## 接到哪张图
var _come_wait := 0.0
var _out := ""            ## 接出来以后还在的那张图：从这儿一下子回了家，是车送的
var _ta_at := Vector2.INF ## 上一条 WORLD 里 TA 在我这张图上的位置（不在就是 INF）


func _init(main: Node) -> void:
	m = main
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag = BaseButton.new()
	tag.focus_mode = Control.FOCUS_NONE
	tag.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tag.visible = false
	tag.pressed.connect(press)
	tag.draw.connect(_draw_tag)
	add_child(tag)


func reset() -> void:
	_can = ""
	_on = {}
	_on_key = ""
	_by = ""
	_then = Callable()
	_out = ""
	_wait = 0.0
	_ride = null
	_driver = null
	_ta_at = Vector2.INF
	tag.visible = false


func _other() -> String:
	return "mei" if str(m.my_role) == "qing" else "qing"


func _ta() -> String:
	return str(m.names.get(_other(), "TA"))


func _here() -> String:
	return str(m.world.scene.get("id", "")) if m.world != null else ""


func _place(id: String) -> String:
	for sc in m.content.map.scenes:
		if str(sc.id) == id:
			return str(sc.name)
	return ""


## 服务器发来新的 WORLD（world.apply_world 之前）
func on_world(data: Dictionary) -> void:
	var v: Variant = data.get("lift")
	if m.world == null or not v is Dictionary:
		tag.visible = false
		return
	var can: Variant = (v.get("can", {}) as Dictionary).get(m.my_role)
	_can = str(can) if can is String else ""
	if m.world.street != null:
		m.world.street.standing = {"car": "rich", "lane": "poor"}.get(_can, "")  # 街坊见了搭的话（world/folks.gd）
	var on: Variant = v.get("on")
	_on = on if on is Dictionary else {}
	var key := "" if _on.is_empty() else "%s>%s@%s.%s" % [_on.role, _on.to, data.get("turn", 0), data.get("slot", 0)]
	if key != "" and key != _on_key and str(_on.role) == _other():
		_ta_rode()
	_on_key = key
	_guard_driver()
	var ta: Node2D = m.world.actors.get(_other())
	_ta_at = ta.position if ta != null and ta.visible else Vector2.INF
	_retag()


func _joinable() -> bool:
	return not _on.is_empty() and str(_on.role) == _other() and str(_on.to) != _here() and bool(_on.get("ok", true))


func _retag() -> void:
	var me: Node2D = m.world.me()
	var free: bool = me != null and me.visible and not m.world.playing and me.action_label == "" and not me.asleep
	tag.visible = free and _by == "" and not _then.is_valid() and (_can != "" or _joinable())
	if not tag.visible:
		return
	if _joinable():
		_text = ("上%s的车" if str(_on.by) == "car" else "跟上%s") % _ta()
	else:
		_text = Card.SAY[_can][0] if _can == "lane" else "叫车"
	tag.accessibility_name = _text
	_fit()
	tag.queue_redraw()


## TA 坐上车了：在我跟前走的，看着车把 TA 接走；到我这儿来的，看着 TA 从车上下来；都不是就提一句，车也来接我
func _ta_rode() -> void:
	var by := str(_on.by)
	if str(_on.to) == _here():
		var ta: Node2D = m.world.actors.get(_other())
		if _stage() != null and ta != null and _by == "":
			_stage().riding[_other()] = true
			var x := _door_x(str(_on.to))
			_ride_node().drop(by, x, func() -> void: _stage().riding.erase(_other()))
			_sound(by, false)
		return
	if _ta_at != Vector2.INF and _stage() != null and _by == "":
		_ride_node().drop(by, _ta_at.x / 100.0, Callable(), 0.1)
		_sound(by, true)
	if not bool(_on.get("ok", true)):
		return  # 那地方我还去不了：不邀
	_pulse = PULSE
	if not m.modal.visible:
		m._toast(("%s叫了车去%s，车也来接你" if by == "car" else "%s抄近路去%s了，跟得上") % [_ta(), _place(str(_on.to))])


func _door_x(scene_id: String) -> float:
	var stops: Dictionary = _dict(_dict(_dict(_dict(m.content.get("birth")).get("lift")).get(str(_on.get("by", "")))).get("stops"))
	if stops.has(scene_id):
		return float(stops[scene_id]) / 100.0
	for ex in m.content.map.exits:
		if str(ex.to) == scene_id:
			return float(ex.arrive[0]) / 100.0
	return 0.0


func _process(delta: float) -> void:
	if _pulse > 0.0:
		_pulse = maxf(0.0, _pulse - delta)
		tag.queue_redraw()
	if tag.visible:
		_fit()
	if _then.is_valid() and m.world != null:
		_come_wait += delta
		if _come_wait > 0.0 and (_here() == _come or _come_wait > COME):
			_come_wait = -INF  # 只演一回，等演完了叫
			_get_off()
	_sent_home()
	if _by == "" or m.world == null:
		return
	_wait += delta
	if _here() == _to and _wait > 0.05:
		_arrive()
	elif _wait > LOST:
		_drop_here()


## 它来得勤、去得也勤，所以排在那一排小签的最后头（主线、拉钩、习惯、心思、信），别把前头的挤来挤去；右边没地方了就另起一行
func _fit() -> void:
	var hud: Hud = m.hud
	var base: Rect2 = hud.story_rect if not hud.story.is_empty() and hud.story_rect.size.x > 0.0 else hud.money_rect
	var last := base
	for t in [m.promises.tag, m.habits.tag, m.focus.tag, m.sealed.tag]:
		if t.visible:
			last = t.get_rect()
	var w := Hud.TAG_H + P.font().get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x + 30.0
	tag.size = Vector2(w, Hud.TAG_H)
	var x := last.end.x + GAP
	tag.position = Vector2(x, last.position.y) if x + w <= hud.strip_rect().end.x else Vector2(hud.strip_rect().position.x, last.end.y + GAP)


func _draw_tag() -> void:
	var hop := -6.0 * absf(sin(_pulse * TAU * 1.5)) if _pulse > 0.0 else 0.0
	tag.draw_set_transform(Vector2(0, hop))
	Kit.draw_sheet(tag, Rect2(Vector2.ZERO, tag.size), Color(0, 0, 0, 0), 4.0, P.PAPER_HI if not tag.is_hovered() else Color.WHITE, 2.0)
	var h: float = Hud.TAG_H
	tag.draw_rect(Rect2(Vector2.ZERO, Vector2(h, h)), P.role_color(_other()) if _joinable() else P.INK)
	var by := str(_on.by) if _joinable() else _can
	var c := P.PAPER_HI
	if by == "car":  # 小汽车
		var u := h / 44.0
		tag.draw_colored_polygon(PackedVector2Array([Vector2(7, 26) * u, Vector2(8, 21) * u, Vector2(14, 20) * u, Vector2(18, 13) * u, Vector2(29, 13) * u, Vector2(33, 20) * u, Vector2(38, 22) * u, Vector2(38, 28) * u, Vector2(7, 28) * u]), c)
		for x in [14.0, 31.0]:
			tag.draw_circle(Vector2(x, 29) * u, 4.4 * u, P.INK)
			tag.draw_circle(Vector2(x, 29) * u, 2.8 * u, c)
	else:  # 翻墙：一道墙、一条拱过去的线
		var u := h / 44.0
		tag.draw_rect(Rect2(Vector2(19, 20) * u, Vector2(6, 16) * u), c)
		tag.draw_arc(Vector2(22, 26) * u, 14.0 * u, PI * 1.02, TAU * 0.99, 14, c, 3.0)
		tag.draw_colored_polygon(PackedVector2Array([Vector2(31, 24) * u, Vector2(41, 24) * u, Vector2(36, 31) * u]), c)
	Kit.text(tag, Vector2(h + 15, 30), _text, P.FS_CAPTION, P.INK)


## 点了小签：TA 的车在等就直接上，不然问去哪儿
func press() -> void:
	if m.modal.visible or m.world == null or _by != "":
		return
	if _joinable():
		_go("lift", str(_on.by), str(_on.to))
		return
	if _can == "":
		return
	var by := _can
	var ta_scene := ""
	var ta: Node2D = m.world.actors.get(_other())
	if ta != null and ta.visible:
		ta_scene = _here()
	else:
		var srv: Dictionary = _dict(_dict(m.last_world.get("actors")).get(_other()))
		if srv.has("y"):
			ta_scene = str(m.world.scene_at(float(srv.y)).get("id", ""))
	var list := Card.places(m.content, by, _here(), int(m.world.age), _homes(), _flags(), _duty_scene(), ta_scene, _ta())
	m._open_modal(CARD_W, true)
	var box := VBoxContainer.new()
	box.name = BOX
	box.add_theme_constant_override("separation", 18)
	m.modal_body.add_child(box)
	Card.build(box, by, list, _ta(), func(id: String) -> void:
		m._close_modal()
		_go("%s:%s" % [by, id], by, id))
	m._gap(m.modal_body, 4)


func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


## 自己家，认识了的话还有 TA 家
func _homes() -> Array:
	var abode := _dict(m.life.get("abode"))
	var out: Array = [str(abode.get(m.my_role, "building"))]
	if Near.known(m.life):
		out.append(str(abode.get(_other(), "building")))
	return out


func _flags() -> Array:
	var f: Variant = _dict(_dict(m.life.get("persons")).get(m.my_role)).get("flags")
	return f if f is Array else []


func _duty_scene() -> String:
	var d := _dict(_dict(_dict(m.last_world.get("tracks")).get(m.my_role)).get("duty"))
	if d.is_empty() or bool(m.last_world.get("rest", false)):
		return ""
	for sp in m.content.map.spots:
		if str(sp.id) == str(d.get("spot", "")):
			return str(sp.scene)
	return ""


# ---------------------------------------------------------------- 演

func _stage() -> Node:
	var st: Node = m.world.stage3d if m.world != null else null
	return st if st != null and st.active() else null


func _ride_node() -> Ride:
	if _ride == null or not is_instance_valid(_ride):
		_ride = Ride.new()
		_ride.stage = _stage()
		_stage().root3d.add_child(_ride)
		_ride.build({}, _stage().look, _stage().season)
	return _ride


func _sound(by: String, going: bool) -> void:
	if by == "car":
		m.juice.cue("act_ignition" if going else "door_open", -3.0)
	else:
		m.juice.cue("act_hop" if going else "act_run", -2.0)


func _go(exit_id: String, by: String, to: String) -> void:
	_by = by
	_to = to
	_wait = 0.0
	tag.visible = false
	m.world.begin_exit()
	var send := func() -> void:
		if m.world == null or m.net == null:
			return
		if _stage() != null:
			_stage().riding[m.my_role] = true
			m.juice.cue("door_close" if by == "car" else "act_hop", -2.0)
		_wait = 0.0
		m.world.begin_exit()
		m.net.exit(exit_id)
	if _stage() == null:
		send.call()
		return
	_wait = -2.0  # 车还没开到跟前
	_ride_node().fetch(by, m.world.me().position.x / 100.0, send)
	_sound(by, true)


## 服务器把人挪过来了，这张图也换好了：车停着，人下来
func _arrive() -> void:
	var by := _by
	_by = ""
	if _stage() == null:
		return
	_stage().riding[m.my_role] = true
	_ride_node().drop(by, m.world.me().position.x / 100.0, func() -> void:
		if _stage() != null:
			_stage().riding.erase(m.my_role))
	_sound(by, false)


## 没去成（那边不让进，main.gd 已经提了一句为什么）：车开走，人还在原地
func _drop_here() -> void:
	_to = _here()
	_arrive()


## 家里的车把两个人接过来了（server/src/treat.ts，事件带着 ride）：车先到、两个人下车，再摆那张卡。
## 接手了返回 true，演完用不带 ride 的那份再叫一遍 card；平面画面演不了车、正开着别的卡，返回 false 照常摆卡
func fetched(data: Dictionary, card: Callable) -> bool:
	if not bool(data.event.get("ride", false)) or _stage() == null or m.modal.visible or _then.is_valid():
		return false
	var rest := data.duplicate()
	rest.event = data.event.duplicate()
	rest.event.erase("ride")
	_then = card.bind(rest)
	_come = ""
	for z in m.content.map.zones:
		if str(z.id) == str(_dict(m.events_by_id.get(data.event.eventId)).get("where", "")):
			_come = str(z.scene)
	_come_wait = 0.0
	tag.visible = false
	if _come in NO_ROAD:
		m._toast(("一块儿赶到了%s" if _come == "station" else "说走就走，到%s了") % _place(_come))
		return true
	for r: String in data.event.roles:
		_stage().riding[r] = true
	m._toast("有车来，接你们俩")
	return true


## 接去的地方远，过完那件事的下一段车把人送回自己的床边（treat.ts → treatHome）：说一声，不然人忽然就在家了
func _sent_home() -> void:
	if _out == "" or m.world == null or _then.is_valid() or _here() == _out:
		return
	var walked: bool = m.content.map.exits.any(func(ex: Dictionary) -> bool: return str(ex.scene) == _out and str(ex.to) == _here())
	_out = ""
	if not walked and _by == "" and int(m.last_world.get("slot", 0)) > 0:  # 第二天早上在自己床上醒来的不算
		m._toast("天晚了，车把你送回来了")


func _get_off() -> void:
	_out = _come if _here() == _come else ""
	var off := func() -> void:
		if _stage() != null:
			_stage().riding.clear()
		get_tree().create_timer(VIEW if _come in NO_ROAD and _come != "station" else CARD).timeout.connect(_deal)
	if _stage() == null or m.world.me() == null:
		_deal()
		return
	if _come in NO_ROAD:
		off.call()
		return
	_ride_node().drop("car", m.world.me().position.x / 100.0, off)
	_sound("car", false)


## 摆卡。这几秒里那件事要是已经结了（影子替我选了），就不摆了
func _deal() -> void:
	var card := _then
	_then = Callable()
	if m.world == null or not card.is_valid():
		return
	if _stage() != null:
		_stage().riding.clear()
	var live: Variant = m.last_world.get("event")
	if live is Dictionary and str(live.get("eventId", "")) == str(card.get_bound_arguments()[0].event.eventId):
		card.call()


## 坐车来的这一段，司机在车门那儿候着
func _guard_driver() -> void:
	var want: bool = _stage() != null and not _on.is_empty() and str(_on.by) == "car" and str(_on.to) == _here()
	if _driver != null and not is_instance_valid(_driver):
		_driver = null
	if not want:
		if _driver != null:
			_driver.queue_free()
			_driver = null
		return
	if _driver == null:
		_driver = _stage().attendant(_door_x(str(_on.to)) - 1.25)
