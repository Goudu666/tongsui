extends SceneTree
## 打招呼，沿用真的河畔里、HUD 和收发消息路径，只有最后的连接是替身。
## godot --headless --path client -s res://tests/unit_gesture.gd

const Op := preload("res://scripts/net/protocol.gd")
const Tray := preload("res://scripts/ui/gesture_tray.gd")
const Kit := preload("res://scripts/ui/kit.gd")
var _failed := 0
var main: Node


class Wire extends RefCounted:
	var sent: Array = []

	func send_match_state_async(_id: String, op: int, body: String) -> void:
		if op != Op.MOVE:  # 刚进河畔里时可能恰好赶上头一回报位置
			sent.append([op, JSON.parse_string(body)])


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("✗ ", what)


func _key(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	Input.parse_input_event(e)
	var up := InputEventKey.new()
	up.keycode = k
	Input.parse_input_event(up)


func _receive(role: String, kind: String, scene: String) -> void:
	main.net._on_message(Op.EMOTE, JSON.stringify({"role": role, "kind": kind, "map": scene, "x": 1700, "tick": 345}))


func _click(control: Control) -> void:
	var pt := control.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pt
		event.pressed = down
		root.push_input(event, true)
		await process_frame


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main._start_preview()
	await process_frame
	var g: Tray = main.gestures
	_check(not g.visible, "离线逛逛不该出现打招呼")
	main._make_net()
	main.guide.set_process(false)  # 人工切换预览到联机时不播章首卡
	main.net.set_process(false)
	var wire := Wire.new()
	main.net.socket = wire
	main.net.match_id = "test"
	main.net.connected = true
	main.offline_preview = false
	main.life = {"turn": 0, "phase": "life", "persons": {"qing": {"alive": true}, "mei": {"alive": true}}}
	main.legacy.protocols = {"qing": Op.VERSION, "mei": Op.VERSION}
	main.net.server_protocol = Op.EMOTE_SINCE - 1
	await process_frame
	_check(not g.visible, "老服务器不能发")
	main.net.server_protocol = Op.EMOTE_SINCE
	main.legacy.protocols.mei = Op.EMOTE_SINCE - 1
	await process_frame
	_check(not g.visible, "对门装的是旧包，看不见手势，不能发")
	main.legacy.protocols.mei = Op.EMOTE_SINCE
	for viewport_size in [Vector2(1920, 1080), Vector2(2400, 1080)]:
		Kit.safe_override = Vector2(110, 110)
		main.hud.size = viewport_size
		main._layout_hud()
		await process_frame
		_check(g.visible, "两人都在、协议对得上，应该露出入口")
		_check(g.position.y > main.hud.them_rect().end.y, "不能盖住对门的牌")
		_check(g.position.x + g.handle.size.x < main.hud.right() - 2 * main.sysmenu.BUTTON_SIZE.x, "要给相机和菜单留位置")
		_check(is_equal_approx(g.position.x + g.tray.size.x, main.hud.right()), "跟对门的牌对齐，避开刘海")
	Kit.safe_override = null
	main.hud.size = main.ui.size
	main._layout_hud()
	var scene := str(main.world.scene.id)
	var me: Node = main.world.me()
	var other: Node = main.world.actors.mei
	var before: Vector2 = me.walk_target
	me._emote = ""
	_key(KEY_E)
	await process_frame
	_check(g.tray.visible and g.tray.get_child_count() == 6, "E 应打开六个手势")
	main.sysmenu._back()
	_check(not g.tray.visible and not main.sysmenu.is_open(), "返回应先收起手势")
	g.handle.pressed.emit()
	_key(KEY_1)
	await process_frame
	_check(wire.sent == [[Op.EMOTE, {"kind": "wave"}]], "上行只带动作，不带位置")
	_check(not g.tray.visible and me._emote == "" and me.walk_target == before, "没收到回音不演，别动脚下的目标")
	_receive("qing", "wave", scene)
	_check(me._emote == "wave" and me._bubbles.back().kind == "wave", "自己也等回音，再挥手、冒气泡")
	g.handle.pressed.emit()
	_check(not g.tray.visible and g.handle.disabled, "两秒内不能连发")
	g._process(2.1)
	await _click(g.handle)
	_check(g.tray.visible, "点击未能展开手势面板")
	await _click(g.tray.get_child(5))
	_check(wire.sent.size() == 2 and wire.sent.back()[1] == {"kind": "beckon"}, "冷却好了，点来这儿")
	other.visible = true
	other.position = me.position + Vector2(90, 0)
	other.face_to = 3
	me.face_to = 2
	_check(me.bubble_side() < 0 and other.bubble_side() > 0, "面对面打招呼气泡要往两边让")
	other.position = me.position
	_check(me.bubble_side() != other.bubble_side(), "挤在同一个点上也要让开")
	for kind in Tray.KINDS:
		_receive("mei", kind, scene)
		_check(other._emote == ("wave" if kind == "beckon" else kind), "没接到对门的 " + kind)
	_check(g._pulse > 0.0, "对门在屏幕外发来招呼，箭头上得有脉冲")
	g._process(1.6)
	_check(g._pulse == 0.0, "一秒半后收掉脉冲")
	var away := "street" if scene != "street" else "building"
	other.visible = false
	main.last_world["actors"] = {"mei": {"x": 1550, "y": main.world.scenes[away].floors[0]}}
	main._say = {"text": "我在这儿呢。", "until": Time.get_ticks_msec() + 3000}
	main._refresh_partner()
	_check(main.hud.speech.at.y > g.position.y + g.handle.size.y, "跨图纸条会被打招呼按钮挡住")
	_receive("mei", "joy", away)
	_check(g.away_card().is_empty(), "在别处乐了不打扰")
	_receive("mei", "beckon", away)
	main._refresh_partner()
	_check(main.hud.partner.get("big") == "冲你招手" and str(main.world.scenes[away].name) in main.hud.partner.small, "在别处喊你，要知道对门在哪张图")
	g._process(2.6)
	_check(g.away_card().is_empty(), "两秒半后恢复原样")
	g.handle.pressed.emit()
	main.modal.visible = true
	await process_frame
	_receive("mei", "beckon", away)
	_check(not g.tray.visible and g.away_card().is_empty(), "弹窗上收起手势，不盖住事件")
	main.modal.visible = false
	main.life.persons.mei.alive = false
	await process_frame
	_check(not g.visible, "对门不在了就收起来")
	main.net.socket = null
	main.net.connected = false
	main.net.match_id = ""
	main._leave_world()
	_check(not g.visible and not g.tray.visible and g._wait == 0.0, "离开河畔里清状态")
	main.queue_free()
	await process_frame
	await process_frame
	if not _failed:
		print("✓ unit_gesture：两版协议、快捷键和按钮、回音、冷却、跨图呼唤与弹窗")
	quit(1 if _failed > 0 else 0)
