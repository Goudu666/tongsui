extends RefCounted
## 「双人戏」：一辈子里各演一回、两个人四只手都得动的几场（传纸条……）。规则在服务端（server/src/duo.ts 和一场一个的 duo_*.ts），
## 文案在 content/duo.yaml，设计见 docs/DUET.md 第七节。这里管：什么时候把台子摆出来、收发手上的每一下、演完翻哪张卡。
##
## main.gd 和别处在这几处调进来：
##   event_cards.gd → on_event_started   事件带 duo、还没演完 → show（不摆选项，摆台子）
##   main._on_world_state                → on_world（事情没了就收台子）
##   net.duo_beat                        → on_msg（对方的每一下、换幕、演完了）
##   event_cards.gd → show_mirror_result 整件事就是一场戏的 → finish（台子上演完）再 show_result
##   duet_ui.gd → show_result            挂在主线上的，结算卡上多一句「怎么成的」（entry.duo.line）

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Stage := preload("res://scripts/duet/duo_stage.gd")
const Note := preload("res://scripts/duet/duo_note.gd")
const Hands := preload("res://scripts/duet/duo_hands.gd")
const Bike := preload("res://scripts/duet/duo_bike.gd")
const Torch := preload("res://scripts/duet/duo_torch.gd")
const Rain := preload("res://scripts/duet/duo_rain.gd")
const Ward := preload("res://scripts/duet/duo_ward.gd")
const Stairs := preload("res://scripts/duet/duo_stairs.gd")
const Alibi := preload("res://scripts/duet/duo_alibi.gd")

var m: Node  ## main.gd
var stage: Stage = null
var event_id := ""
var _settling := false  ## 事情结了，台子上还在演最后那一下（main.settled）
var locks := {}   ## 戏演完接着摆选项：哪几条走不了（服务器随事件一起说的）。丢过一回，走不了的摆成能点的，点了服务器不认
var haptics := true   ## 测试关掉
var _napping := false
var instant := false  ## 截图和测试：不等台子上那一下演完


func _init(main: Node) -> void:
	m = main


## 这一场的台子。不认识的（服务器比安装包新）返回 null：照旧摆选项卡，选了服务器就替我动手
func _make(scene: String, ev: Dictionary) -> Stage:
	var title := str(ev.get("title", ""))
	var text := str(ev.get("text", ""))
	var intro: Variant = _dict(_dict(m.content.get("duo")).get(scene)).get("intro")  # 挂在主线上的，开场那张纸另有几句
	if intro is Dictionary:
		title = str(intro.title)
		text = str(intro.text)
	match scene:
		"note":
			return Note.new(m.my_role, m.names, title, text)
		"hands":
			return Hands.new(m.my_role, m.names, title, text)
		"bike":
			return Bike.new(m.my_role, m.names, title, text)
		"torch":
			return Torch.new(m.my_role, m.names, title, text)
		"rain":
			return Rain.new(m.my_role, m.names, title, text)
		"ward":
			return Ward.new(m.my_role, m.names, title, text)
		"stairs":
			return Stairs.new(m.my_role, m.names, title, text)
		"alibi":
			var one: Dictionary = _dict(_dict(_dict(_dict(m.content.get("duo")).get(scene)).get("cases")).get(str(ev.get("id", ""))))
			return Alibi.new(m.my_role, m.names, title, text, one, int(_dict(ev.get("requires")).get("minAge", 8)))
	return null


static func handles(pe: Dictionary) -> bool:
	return pe.get("duo") is Dictionary and pe.duo.get("over") == null and str(pe.duo.get("scene", "")) in ["note", "hands", "bike", "torch", "rain", "ward", "stairs", "alibi"]


func is_open() -> bool:
	return stage != null and is_instance_valid(stage) and stage.is_inside_tree()


func show(pe: Dictionary, ev: Dictionary) -> void:
	close()
	event_id = str(pe.eventId)
	locks = pe.get("locks") if pe.get("locks") is Dictionary else {}
	m._open_modal(m.MODAL_WIDE)
	m.modal.set_meta("waiting_event", pe.eventId)
	m.modal_card.visible = false
	m.hush_toast()
	stage = _make(str(pe.duo.scene), ev)
	stage.solo = bool(m.solo_line)
	stage.again = bool(pe.duo.get("again", false))
	if stage.again:
		stage.hint = str(_dict(_dict(m.content.get("duo")).get(str(pe.duo.scene))).get("again", ""))
	if m.world != null:
		stage.season = m.world.stage3d.clothes_season()
	stage.said.connect(func(body: Dictionary): m.net.duo(body))
	stage.cue.connect(_cue)
	stage.buzz.connect(_buzz)
	stage.covered.connect(_nap)
	m.modal.add_child(stage)
	stage.grab_focus.call_deferred()


func close() -> void:
	if stage != null and is_instance_valid(stage):
		stage.queue_free()
	stage = null
	_settling = false
	_nap(false)
	if m.modal_card != null:
		m.modal_card.visible = true


## 台子背后自己有一份实景的时候，街上那份 3D 先停着（反正全盖住了），一台机器同一时间只画一份
func _nap(on: bool) -> void:
	var s3: Node = m.world.stage3d if m.world != null else null
	if on == _napping or s3 == null or on and not s3.active():
		return
	_napping = on
	var mode := SubViewport.UPDATE_DISABLED if on or not s3.active() else SubViewport.UPDATE_ALWAYS
	s3.vp.render_target_update_mode = mode
	s3.soft_vp.render_target_update_mode = mode
	s3.root3d.process_mode = Node.PROCESS_MODE_DISABLED if on or not s3.active() else Node.PROCESS_MODE_INHERIT


func _cue(cue_name: String, db: float, pitch: float) -> void:
	var audio: Node = m.get_node_or_null("Audio")
	if audio != null and audio.has_method("cue"):
		audio.cue(cue_name, db, pitch)


func _buzz(ms: int) -> void:
	if haptics and ms > 0 and DisplayServer.get_name() != "headless":
		Input.vibrate_handheld(ms)


func on_msg(d: Dictionary) -> void:
	if not is_open():
		return
	stage.on_msg(d)
	# 挂在主线上的：戏演完了，接着摆那几个选项
	if d.has("over") and not _alone():
		var held := stage
		if not instant:
			await m.get_tree().create_timer(Stage.FINISH_HOLD).timeout
		if stage == held and is_open():
			var pe: Dictionary = {"eventId": event_id, "kind": "mirror", "roles": ["qing", "mei"]}
			var now: Variant = m.last_world.get("event")
			if now is Dictionary and str(now.get("eventId", "")) == event_id:
				pe.merge(now, true)
			pe.erase("duo")
			close()
			m.cards.on_event_started({"event": pe, "locks": locks})


## 断线重连，台子还摆着：漏掉的那几下问服务器要一整份；断着的时候已经演完了的，补上收场
func resume(pe: Dictionary) -> void:
	if not is_open() or not pe.get("duo") is Dictionary:
		return
	if pe.duo.get("over") != null:
		on_msg({"over": pe.duo.over})
	elif stage.opened:
		m.net.duo({"hi": true})


func _alone() -> bool:
	var ev: Dictionary = m.events_by_id.get(event_id, {})
	return ev.get("duo") is Dictionary and bool(ev.duo.get("alone", false))


## 弹窗换成别的卡了（重连、日结……）、事情已经没了：收台子
func on_world(data: Dictionary) -> void:
	if stage == null:
		return
	if not is_open():
		stage = null
		m.modal_card.visible = true
		return
	var on: bool = str(m.modal.get_meta("waiting_event", "")) == event_id or (_settling and m.reading() and not m.modal.has_meta("result"))
	if not m.modal.visible or not on:
		close()
		return
	var ev: Variant = data.get("event")
	if ev is Dictionary and str(ev.get("eventId", "")) == event_id:
		return
	if stage.ending == "":
		close()
		m._close_modal()


## 整件事就是一场戏的：台子上先停一下，再翻结算卡
func finish(e: Dictionary, then: Callable) -> void:
	if not is_open() or str(_dict(e.get("events")).get(m.my_role, "")) != event_id:
		close()
		then.call()
		return
	var held := stage
	m.settled()
	_settling = true
	if not instant:
		await m.get_tree().create_timer(Stage.FINISH_HOLD).timeout
	if stage == held:
		close()
		then.call()


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


# ----------------------------------------------------------------------
# 结算卡
# ----------------------------------------------------------------------

func show_result(e: Dictionary) -> void:
	var d: Dictionary = _dict(e.get("duo"))
	var ev: Dictionary = m.events_by_id.get(e.events.qing, {})
	var ok: bool = e.get("resonance") == true
	m._open_modal(m.MODAL_WIDE)
	var box: VBoxContainer = m.modal_body
	m._keep_result()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	Kit.chip(row, "双人戏", P.OVERLAP)
	var when: Label = m._label(row, "%s · %s" % [str(e.label), str(ev.get("title", ""))], 30, P.INK_SOFT)
	when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	match str(d.get("scene", "")):
		"note":
			Note.result(box, _dict(d.get("keep")), m.names, _auto_mark(e))
		"hands":
			Hands.result(box, _dict(d.get("keep")), m.names)
		"torch":
			Torch.result(box, _dict(d.get("keep")), m.names)
		"rain":
			Rain.result(box, _dict(d.get("keep")), m.names)
		"alibi":
			Alibi.result(box, _dict(d.get("keep")), m.names)
	m._label(box, str(e.text), 44, P.OVERLAP if ok else P.INK)
	var waited: Variant = e.get("waited")
	if waited is Dictionary and waited.get("line") is String:
		m._label(box, str(waited.line), 32, P.INK_SOFT)
	m._gap(box, 4)
	m._primary(box, "嗯", m._close_modal)


## 挂在主线上的，留下来的那样东西（结算卡最底下）：「后半夜」谁睡了哪几段、「下楼」在哪一层歇的
func keepsake(box: Container, d: Dictionary) -> void:
	if not d.get("keep") is Dictionary:
		return
	match str(d.get("scene", "")):
		"ward":
			Ward.result(box, d.keep, m.names)
		"stairs":
			Stairs.result(box, d.keep, m.names)


## 影子替谁动的手
func _auto_mark(e: Dictionary) -> Dictionary:
	var out := {}
	for r in e.get("shadow", []):
		out[str(r)] = "（影子）"
	return out


## 挂在主线上的：结算卡上多的那一句（duet_ui.gd）
static func line_of(e: Dictionary) -> String:
	return str(_dict(e.get("duo")).get("line", ""))
