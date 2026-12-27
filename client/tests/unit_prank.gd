extends SceneTree
## 背后贴条、互相起外号在手上的那一半（不需要服务器）：godot --headless --path client -s res://tests/unit_prank.gd
## 贴条：够得着才露那一角纸；画的笔画服务器认；来了事纸先攥着不丢；只有使坏的这台看得见 TA 背上那张；按住自己才摸；揭下来排队不顶别的卡。
## 外号：点了头才换名字，只换屏上叫法，本名还在；投胎那页、走完以后用本名；一问一答不重弹。


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent := []
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body.duplicate(true)])


const OP := preload("res://scripts/net/protocol.gd")
const Ink := preload("res://scripts/ui/ink_line.gd")
const Note3D := preload("res://scripts/world3d/note3d.gd")

const Headline := preload("res://scripts/ui/paper.gd").Headline

var fails := 0
var main: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func sent(op: int) -> Array:
	return main.net.sent.filter(func(s): return s[0] == op).map(func(s): return s[1])


func texts(n: Node) -> String:
	var out := ""
	for c in n.find_children("*", "", true, false):
		if c is Label or c is Button or c is Headline:
			out += str(c.text) + "|"
	return out


func press(c: Node, word: String) -> bool:
	for b in c.find_children("*", "Button", true, false):
		if str(b.text) == word and not b.disabled and not b.is_queued_for_deletion():
			b.pressed.emit()
			return true
	return false


func place(qx: float, mx: float) -> void:
	var y: float = main.world.me().position.y
	for q: Array in [["qing", qx], ["mei", mx]]:
		var a: Node2D = main.world.actors[q[0]]
		a.visible = true
		a.position = Vector2(q[1], y)
		a.net_target = a.position


func mouse(c: Control, at: Vector2, down: bool, move := false) -> void:
	if move:
		var mm := InputEventMouseMotion.new()
		mm.position = at
		c._gui_input(mm)
		return
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	c._gui_input(e)


func back_view(more := {}) -> Dictionary:
	return {"ready": true, "free": false, "place": "back", "put": "背上", "reach": 300, "points": 480, "on": null, "draws": ["turtle", "pig", "face", "kick", "flower"]}.merged(more, true)


func nick_view(more := {}) -> Dictionary:
	return {"ask": null, "answer": false, "mine": null, "theirs": null, "list": ["小豆包", "大个儿", "慢半拍", "门牙", "糖罐儿", "三分钟"], "max": 4}.merged(more, true)


func entry(how := "felt", who := "mei") -> Dictionary:
	return {"kind": "back", "turn": 8, "age": 7, "text": "阿蘅反手一摸，从背上揭下来一张纸。", "back": {"by": "qing" if who == "mei" else "mei", "who": who, "ink": ["q5k3c6k4c"], "place": "back", "put": "背上", "how": how, "age": 7}}


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._start_preview()
	for i in 60:
		if not main.fx.is_busy():
			break
		main.fx.dismiss()
		await process_frame
	main.net = FakeNet.new()
	main.my_role = "qing"
	main.real_names = {"qing": "小满", "mei": "阿蘅"}
	main.names = main.real_names
	main.offline_preview = false
	main.modal.visible = false
	main.life["phase"] = "life"
	var person := func(who: String) -> Dictionary: return {"name": who, "alive": true, "diedAtAge": null, "needs": {"hunger": 80, "energy": 80, "mood": 60}, "flags": ["p_known"]}
	main.life["persons"] = {"qing": person.call("小满"), "mei": person.call("阿蘅")}
	main.last_world["event"] = null
	var w: Node = main.world
	var street: Dictionary = w.scenes.street
	w.me().position = Vector2(1500, float((street.floors as Array)[-1]))
	w._enter_scene(street)
	place(1500, 1640)
	_backs(w)
	_nicks()
	_note(w)
	print("✓ unit_prank" if fails == 0 else "✗ unit_prank：%d 处" % fails)
	quit(1 if fails > 0 else 0)


func _backs(w: Node) -> void:
	var ui: Control = main.backs
	ui._process(0.1)
	check(not ui.tab.visible, "老服务器没说过话：什么都不露")
	ui.on_beat({"view": back_view()})
	ui._process(0.1)
	check(ui.tab.visible, "挨着 TA：露一角纸")
	place(1500, 2300)
	ui._process(0.1)
	check(not ui.tab.visible, "够不着：不露")
	place(1500, 1640)
	ui.on_beat({"view": back_view({"ready": false})})
	ui._process(0.1)
	check(not ui.tab.visible, "刚使过坏：不露")
	ui.on_beat({"view": back_view()})

	# ---------- 画 ----------
	ui._on_tab()
	check(ui.busy() and main.focus._covered(), "画的时候屏上算有东西盖着，日子等着")
	var page: Control = ui.page
	page._fit()
	var r: Rect2 = page.sheet_rect()
	mouse(page, r.get_center(), true)
	for i in 20:
		mouse(page, r.get_center() + Vector2(i * 12, sin(i) * 40), true, true)
	mouse(page, r.get_center(), false)
	check(page.ink.size() == 1 and str(page.ink[0]).begins_with("q") and (str(page.ink[0]).length() - 1) % 4 == 0, "一笔收成一串字")
	var pts: PackedVector2Array = Ink.decode(str(page.ink[0]).substr(1))
	check(pts[0].distance_to(Vector2(500, 320)) < 2.0, "纸上的格子对得上：%s" % pts[0])
	for i in 900:
		mouse(page, r.position + Vector2(40 + (i % 2) * 300, 40), true) if i == 0 else mouse(page, r.position + Vector2(40 + (i % 2) * 300, 40 + (i % 7) * 20), true, true)
	mouse(page, r.position, false)
	check(page.used() <= 480, "笔有画完的时候：%d" % page.used())
	page._clear()
	check(page.used() == 0, "擦掉重画")
	page._thumbs[0].pressed.emit()
	check(page.ink.size() >= 5 and page.ink.all(func(s): return str(s).begins_with("q")), "现成的王八，换成我的颜色")
	check(page._thumbs.size() == 5, "只摆这个岁数拿得到的样子")

	# ---------- 来了事 ----------
	main.modal.visible = true
	ui._process(0.1)
	check(ui.page == null and ui.draft.size() >= 5, "来了事：纸攥在手里，不丢")
	main.modal.visible = false
	place(1500, 2300)
	ui._send()
	check(sent(OP.BACK).is_empty(), "够不着：不发")
	place(1500, 1640)
	ui._on_tab()
	check(sent(OP.BACK).size() == 1 and sent(OP.BACK)[0].ink.size() >= 5, "手里有画好的：点一下就贴")
	ui.on_beat({"no": "够不着，走近一点"})
	check(ui.draft.size() >= 5, "没贴上：纸还在手里")
	ui._on_tab()
	ui.on_beat({"view": back_view({"ready": false, "on": {"ink": sent(OP.BACK)[1].ink, "put": "背上"}})})
	check(ui.draft.is_empty() and "别笑出声" in main.toast_label.text, "贴上了")
	check((w.stage3d.notes as Dictionary).keys() == ["mei"], "只挂在 TA 背上")

	# ---------- 摸 ----------
	main.net.sent.clear()
	ui._press = 0.0
	ui._process(0.1)
	check(sent(OP.BACK).is_empty(), "刚按上不算")
	ui._process(ui.HOLD)
	check(sent(OP.BACK) == [{"feel": true}] and ui._press < 0.0, "按够了，摸一把")
	ui.on_beat({"none": true, "again": false})
	check("后背上什么也没有" in main.toast_label.text, "没有")
	var y: float = w.me().position.y
	check(ui._mine_hit(Vector2(1500, y - 60)) and not ui._mine_hit(Vector2(1640, y - 60)) and not ui._mine_hit(Vector2(1700, y - 60)), "按的是自己，不是 TA")
	place(1500, 1560)
	check(ui._mine_hit(Vector2(1510, y - 60)) and not ui._mine_hit(Vector2(1545, y - 60)), "挨在一块：离谁近算谁")

	# ---------- 街坊 ----------
	main.modal.visible = false
	ui._tips = 0
	ui.on_beat({"say": 1, "who": "qing"})
	check(ui._tips == 1, "说的是我：头两回教一句怎么摸")
	ui.on_beat({"say": 99, "who": "qing"})
	check(ui._tips == 1, "没有的那一句不理")

	# ---------- 揭下来 ----------
	ui.on_beat({"view": back_view({"ready": false})})
	check((w.stage3d.notes as Dictionary).is_empty(), "揭了，背上就没了")
	main.last_world["event"] = null
	main.focus.skim.reset() if main.focus.skim.has_method("reset") else null
	main._on_log_entries({"entries": [entry()]})
	check(main.modal.visible and "阿蘅摸着了" in texts(main.modal_body) and "笑够了" in texts(main.modal_body) and not "还阿蘅一张" in texts(main.modal_body), "我贴的：看 TA 揭。" + texts(main.modal_body))
	ui.on_beat({"view": back_view({"free": true})})
	main._on_log_entries({"entries": [entry("day", "qing")]})
	check(main._held_logs.size() == 1, "手上还看着一张：排着")
	main._close_modal()
	check(main.modal.visible and "还阿蘅一张" in texts(main.modal_body) and main._held_logs.is_empty(), "合上接着看下一张：" + texts(main.modal_body))
	press(main.modal_body, "还阿蘅一张")
	check(ui.page != null and ui.page.free, "当场就能还")
	ui.page.closed.emit()
	check(ui.page == null, "收起来")
	main._on_log_entries({"entries": [entry("lost")]})
	check(not main.modal.visible, "到最后也没看着的，不弹")
	main._on_log_entries({"entries": [entry("gone", "qing")]})
	check(main.modal.visible and "药盒底下，还有一张" in texts(main.modal_body), "人不在了才翻着的那张")
	main._close_modal()


func _nicks() -> void:
	var ui: Node = main.nicks
	main.fx._busy_card = false
	ui.on_msg({"view": nick_view({"ask": "new", "past": "慢半拍"})})
	ui._process(9.0)
	check(main.modal.visible and "给阿蘅起个外号" in texts(main.modal_body) , "六岁：起一个。" + texts(main.modal_body))
	check(main.modal_body.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text == "上辈子叫 TA「慢半拍」，还这么叫"), "上辈子叫什么，一点就叫")
	check(main.modal_body.find_child("Nicks", true, false).get_child_count() == 6, "六个现成的")
	check(not press(main.modal_body, "就叫这个"), "空着不让按")
	press(main.modal_body, "糖罐儿")
	press(main.modal_body, "就叫这个")
	check(sent(OP.NICK) == [{"n": "糖罐儿"}] and not main.modal.visible, "发一回")
	ui._process(9.0)
	check(not main.modal.visible, "服务器回话之前不再问")
	ui.on_msg({"view": nick_view({"mine": {"n": "糖罐儿", "st": "ask"}})})
	check(main.names.mei == "阿蘅", "TA 还没点头：照叫本名")
	ui.on_msg({"view": nick_view({"mine": {"n": "糖罐儿", "st": "no"}, "ask": "redo"})})
	ui._process(9.0)
	check("阿蘅不许你叫「糖罐儿」" in texts(main.modal_body), "顶回来了")
	main._close_modal()
	ui.on_msg({"view": nick_view({"mine": {"n": "门牙", "st": "ok"}, "theirs": {"n": "大个儿", "st": "ask"}, "answer": true})})
	check(main.names.mei == "门牙" and main.real_names.mei == "阿蘅" and main.names.qing == "小满", "认了：屏上换成外号，本名还在")
	ui._process(9.0)
	check("「大个儿」" in texts(main.modal_body) and press(main.modal_body, "行吧"), "TA 给我起的，我点头")
	check(sent(OP.NICK)[-1] == {"yes": true}, "点头发出去了")
	ui.on_msg({"view": nick_view({"mine": {"n": "门牙", "st": "ok"}, "theirs": {"n": "大个儿", "st": "ask", "last": true}, "answer": true})})
	ui._process(9.0)
	check(not "不许叫" in texts(main.modal_body) and "认了" in texts(main.modal_body), "顶过一回的只能认")
	main._close_modal()
	ui.on_msg({"view": nick_view({"mine": {"n": "门牙", "st": "ok"}, "theirs": {"n": "大个儿", "st": "ok"}})})
	ui.on_msg({"view": nick_view({"mine": {"n": "门牙", "st": "ok"}, "theirs": {"n": "大个儿", "st": "ok"}, "ask": "still"})})
	ui._process(9.0)
	press(main.modal_body, "三分钟")
	check("就叫这个" in texts(main.modal_body) and not "还这么叫" in texts(main.modal_body), "写了新的：换一个")
	main.modal_body.find_child("NickEdit", true, false).clear()
	main.modal_body.find_child("NickEdit", true, false).text_changed.emit("")
	check(press(main.modal_body, "还这么叫") and sent(OP.NICK)[-1] == {"n": null} and not main.modal.visible, "二十六岁：没动就是还这么叫")
	ui.on_msg({"view": nick_view({"mine": {"n": "门牙", "st": "ok"}, "theirs": {"n": "大个儿", "st": "ok"}})})
	main._refresh_partner()
	check(main.world.actors.mei.display_name == "门牙" and str(main.hud.partner.get("name", "")) == "门牙", "头顶、牌子都写外号")
	check(ui.with_name("吃了吗", 3) == "大个儿，吃了吗" and ui.with_name("吃了吗", 4) == "吃了吗", "电脑那一位三句里喊一句")
	ui.call_out("mei")
	check(ui._call.text == "大个儿！", "TA 冲我招手，喊的是我的外号")
	main.life["phase"] = "ended"
	ui.rename()
	check(main.names.mei == "阿蘅", "走完以后用本名")
	main.life["phase"] = "life"


## 那张纸：贴图画得出来，换一张、揭掉都干净
func _note(w: Node) -> void:
	var ink: Array = main.content.prank.back.draws[0].ink
	var img: Image = Note3D.picture(ink)
	var red := 0
	for y in range(30, 200, 3):
		for x in range(8, 312, 3):
			var c := img.get_pixel(x, y)
			red += int(c.g < 0.75 and c.r < 0.95 and c.get_luminance() < 0.75)
	check(red > 80, "笔画印在纸上：%d" % red)
	var f: Node3D = load("res://scripts/world3d/figure3d.gd").new()
	w.add_child(f)
	f.build("mei", "young")
	f.animate(0.05)
	Note3D.sync(f, ink)
	var note: Node3D = f._skel.get_node_or_null("back_note")
	var back: float = (f._skel as Skeleton3D).get_bone_global_pose(f._skel.find_bone("chest")).origin.z        # 人站着会前后晃，跟胸口比，不跟原点比
	check(note != null and note.position.z < back - 0.03, "贴在背后：离胸口 %.3f" % (note.position.z - back if note != null else 0.0))
	Note3D.sync(f, ink)
	check(f._skel.find_children("back_note*", "", false, false).size() == 1, "没变就不重贴")
	Note3D.sync(f, [])
	check(f._skel.get_node_or_null("back_note") == null, "揭掉")
	f.queue_free()
