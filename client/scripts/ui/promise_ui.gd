extends Control
## 「拉个钩」：纸带底下的一张小签，摆着钩的日子里才有（服务器 WORLD 的 promise.offer，promise.ts）。
## 点开是挑钩的卡；对门伸了手，小签换字、跳两下，头顶提示一句。拉上了 / 兑上了 / 没兑上的卡从长卷条目来（main.gd 转过来）。
## 和「打招呼」一样自己管自己：main.gd 只在收到 WORLD、长卷的时候叫一声。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Card := preload("res://scripts/ui/promise_card.gd")
const TAG_GAP := 12.0
const PULSE := 1.6
const CARD_W := 1240.0
const BOX := "PromiseOffer"

var m: Node
var tag: BaseButton
var _offer: Dictionary = {}
var _their_seen := ""   ## 对门伸的哪一个，已经提示过了
var _sig := ""          ## 开着的那张挑钩卡是照哪一份画的
var _pulse := 0.0
var _text := "拉个钩"


func _init(main: Node) -> void:
	m = main
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag = BaseButton.new()
	tag.focus_mode = Control.FOCUS_NONE
	tag.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tag.accessibility_name = "拉个钩"
	tag.visible = false
	tag.pressed.connect(open)
	tag.draw.connect(_draw_tag)
	add_child(tag)


func reset() -> void:
	_offer = {}
	_their_seen = ""
	_sig = ""
	_pulse = 0.0
	tag.visible = false


func _other() -> String:
	return "mei" if str(m.my_role) == "qing" else "qing"


func _their_name() -> String:
	return str(m.names.get(_other(), "TA"))


## 服务器发来新的 WORLD
func on_world(data: Dictionary) -> void:
	var offer := Card.offer_of(data)
	var theirs := Card.pick_of(offer, _other())
	if theirs != "" and theirs != _their_seen and theirs != Card.pick_of(offer, str(m.my_role)):
		_pulse = PULSE
		if not m.modal.visible:
			m._toast(Card.asked_text(offer, _other(), _their_name()))
	_their_seen = theirs
	_offer = offer
	tag.visible = not offer.is_empty()
	if tag.visible:
		_text = Card.tag_text(offer, str(m.my_role), _other(), _their_name())
		tag.accessibility_name = _text
		_place()
	# 挑钩的卡开着：对门伸了手、摆着的钩变了，就照新的重画；钩收了（拉上了、过了日子）就合上
	var box: Node = m.modal_body.get_node_or_null(BOX) if m.modal.visible else null
	if box != null:
		if offer.is_empty():
			m._close_modal()
		elif _sig != JSON.stringify(offer):
			_fill(box)
	tag.queue_redraw()


func _process(delta: float) -> void:
	if not tag.visible:
		return
	_place()
	if _pulse > 0.0:
		_pulse = maxf(0.0, _pulse - delta)
		tag.queue_redraw()


## 贴在主线小签的右边（没有主线小签就贴在零花钱右边）
func _place() -> void:
	var hud: Hud = m.hud
	var anchor: Rect2 = hud.story_rect if not hud.story.is_empty() and hud.story_rect.size.x > 0.0 else hud.money_rect
	var f := P.font()
	var w := Hud.TAG_H + f.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x + 30.0
	tag.size = Vector2(w, Hud.TAG_H)
	var x := anchor.end.x + TAG_GAP
	var limit: float = hud.strip_rect().end.x
	tag.position = Vector2(minf(x, maxf(anchor.position.x, limit - w)), anchor.position.y) if x + w <= limit else Vector2(anchor.position.x, anchor.end.y + TAG_GAP)


func _draw_tag() -> void:
	var r := Rect2(Vector2.ZERO, tag.size)
	var hop := -6.0 * absf(sin(_pulse * TAU * 1.5)) if _pulse > 0.0 else 0.0
	tag.draw_set_transform(Vector2(0, hop))
	var asked := Card.pick_of(_offer, _other()) != "" and Card.pick_of(_offer, _other()) != Card.pick_of(_offer, str(m.my_role))
	Kit.draw_sheet(tag, r, Color(0, 0, 0, 0), 4.0, P.PAPER_HI if not tag.is_hovered() else Color.WHITE, 2.0)
	tag.draw_rect(Rect2(Vector2.ZERO, Vector2(Hud.TAG_H, Hud.TAG_H)), P.role_color(_other()) if asked else P.OVERLAP)
	var f := P.font()
	var gw := f.get_string_size("钩", HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x
	tag.draw_string(f, Vector2((Hud.TAG_H - gw) / 2.0, 30), "钩", HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION, P.PAPER_HI)
	Kit.text(tag, Vector2(Hud.TAG_H + 15, 30), _text, P.FS_CAPTION, P.INK)


## 点开挑钩的卡
func open() -> void:
	if m.modal.visible or _offer.is_empty() or m.world == null:
		return
	m._open_modal(CARD_W)
	var box := VBoxContainer.new()
	box.name = BOX
	box.add_theme_constant_override("separation", 20)
	m.modal_body.add_child(box)
	_fill(box)
	m._gap(m.modal_body, 4)


func _fill(box: Node) -> void:
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()
	_sig = JSON.stringify(_offer)
	Card.build_offer(box, _offer, str(m.my_role), _other(), _their_name(), _pick, m._close_modal)


func _pick(id: String) -> void:
	if m.net != null:
		m.net.send_promise(id)


## 长卷来了一条 kind "promise" 的：拉上了 / 兑上了 / 没兑上。返回 true 是这儿接了（弹了卡，或者排进 held 等会儿弹）
func on_entry(e: Dictionary) -> void:
	var showing: bool = m.modal.visible and m.modal_body.get_node_or_null(BOX) != null
	if m.modal.visible and not showing:
		m._held_logs.append(e)  # 开着别的卡：排在后面
		return
	show_entry(e)


func show_entry(e: Dictionary) -> void:
	# 两个人的事，两个人站在卡两边：兑上了举手，没兑上低着头
	m._open_modal(m.cards.REVEAL_W)
	var pose: String = {"kept": "warm", "missed": "miss"}.get(Card.state(e), "good")
	m._stand([[m.my_role, pose], [_other(), pose]])
	m._keep_result()
	Card.build(m.modal_body, e)
	var made: bool = Card.state(e) == "made"
	m._primary(m.modal_body, "拉钩，说好了" if made else "嗯", func() -> void:
		m._close_modal()
		if made and m.world.stage3d != null:
			m.world.stage3d.ask_duet("pinky")
			m.cinema.owe("pinky"))      # 卡一收，台上两个人真把小指头勾上（duo3d.gd）
	m._gap(m.modal_body, 4)
	if Card.state(e) != "missed":
		m.juice.cue("stamp", -6.0)
