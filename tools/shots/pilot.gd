extends SceneTree
## 真机自动试玩：真客户端连真服务器，从标题一直玩到结局（再进一回下一世的投胎），一路像真人那样点屏幕上的按钮。
## 走路做事由服务器上的电脑替「我」走（TONGSUI_PILOT=1 开的一个人过 + 服务器 TONGSUI_DEBUG=1 才认），
## 事件、关口、日结卡、长卷、结局页这些界面都由这里像人一样点：找画面上能点的按钮，往它正中间发一次真的点击。
## 被别的东西盖住点不着、点了没反应、一个日子卡太久，都记下来、截图。
##
##   服务器：nakama ... --runtime.env TONGSUI_DEBUG=1 --runtime.env TONGSUI_SPEED=3
##   TONGSUI_PILOT=1 xvfb-run -a -s "-screen 0 1920x1080x24" godot --path client --rendering-driver opengl3 --resolution 1920x1080 \
##       --script res://../tools/shots/pilot.gd -- --out=<目录> [--every=20] [--minutes=240] [--lives=1]
## 出来：<目录>/timeline.jsonl（每几秒一行：现实秒、第几天、几岁、哪一页、弹窗标题、帧时间）、shot_*.png、stuck_*.png、summary.json

const Stage3D := preload("res://scripts/world3d/stage3d.gd")

var out_dir := "user://pilot"
var every := 20.0
var max_minutes := 240.0
var lives := 1
var resume := ""  ## --resume=<线 id>：接着过一条已经开了的线（查卡住的那一刻用），不新开
var main: Node
var t0 := 0
var _log: FileAccess
var _last_sig := ""
var _sig_since := 0.0
var _stuck_n := 0
var _shot_n := 0
var _last_shot := -999.0
var _seen_pages := {}
var _seen_modal := {}
var _presses := 0
var _ignored := 0
var _ended := 0
var _turn_times := {}
var _frame_ms: Array = []
var _modal_titles: Array = []
var _pressed_texts := {}
var _done := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--every="):
			every = float(a.trim_prefix("--every="))
		elif a.begins_with("--minutes="):
			max_minutes = float(a.trim_prefix("--minutes="))
		elif a.begins_with("--lives="):
			lives = int(a.trim_prefix("--lives="))
		elif a.begins_with("--resume="):
			resume = a.trim_prefix("--resume=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	DirAccess.remove_absolute("user://guide.cfg")  # 小纸条从头出，和头一回玩的人一样
	_log = FileAccess.open(out_dir + "/timeline.jsonl", FileAccess.WRITE)
	t0 = Time.get_ticks_msec()
	_run()


func _now() -> float:
	return (Time.get_ticks_msec() - t0) / 1000.0


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img != null:
		img.save_png("%s/%s.png" % [out_dir, name])


func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(1.0)
	main = current_scene
	if OS.get_environment("PILOT_2D") == "1":
		Stage3D.set_mode("off", false)  # 云容器的软件渲染跑 3D 一帧几秒：只看流程时用 2D
	await _wait(2.0)
	await _snap("000_title")
	_seen_pages["title"] = true
	if not await _press_text(["一个人过"]):
		print("PILOT 标题页找不到「一个人过」")
	await _wait(4.0)
	await _snap("001_solo")
	if resume != "":
		main.net.open_lifeline(resume)
	else:
		main.net.create_lifeline("小满", true, "阿蘅")
	while not _done:
		await _wait(0.5)
		_tick()
		if _now() > max_minutes * 60.0:
			print("PILOT 到点了（%d 分钟），停" % int(max_minutes))
			break
	_finish()


func _finish() -> void:
	var life: Dictionary = main.life if main.life is Dictionary else {}
	var summary := {
		"seconds": _now(), "turn": life.get("turn"), "phase": life.get("phase"), "endings": _ended,
		"presses": _presses, "ignored_presses": _ignored, "stuck": _stuck_n, "pages": _seen_pages.keys(),
		"modals": _modal_titles.size(), "turn_times": _turn_times, "pressed": _pressed_texts,
		"frame_ms_p50": _pct(_frame_ms, 0.5), "frame_ms_p95": _pct(_frame_ms, 0.95),
	}
	var f := FileAccess.open(out_dir + "/summary.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(summary, "  "))
	f.close()
	_log.close()
	print("PILOT done ", JSON.stringify(summary))
	quit(0)


static func _pct(a: Array, q: float) -> float:
	if a.is_empty():
		return 0.0
	var b := a.duplicate()
	b.sort()
	return b[int(clamp(q * (b.size() - 1), 0, b.size() - 1))]


var _next_line := 0.0
var _next_act := 0.0


func _tick() -> void:
	var now := _now()
	_frame_ms.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	if _frame_ms.size() > 20000:
		_frame_ms = _frame_ms.slice(10000)
	var life: Dictionary = main.life if main.life is Dictionary else {}
	var turn := int(life.get("turn", -1))
	var phase := str(life.get("phase", ""))
	var page := str(main._page_id)
	var w: Dictionary = main.last_world if main.last_world is Dictionary else {}
	var modal_title := _modal_title()
	if not _turn_times.has(str(turn)) and phase == "life":
		_turn_times[str(turn)] = int(now)
	var sig := "%s|%d|%s|%s|%s|%s" % [phase, turn, str(w.get("slot", "")), str(int(w.get("minute", 0)) / 30), page, modal_title]
	if sig != _last_sig:
		_last_sig = sig
		_sig_since = now
	if now >= _next_line:
		_next_line = now + 3.0
		_log.store_line(JSON.stringify({"t": int(now), "turn": turn, "phase": phase, "page": page, "slot": w.get("slot"), "minute": w.get("minute"),
			"modal": modal_title, "card": main.day_card != null, "fps": Engine.get_frames_per_second(), "proc_ms": snapped(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.1)}))
		_log.flush()
	if not _seen_pages.has(page):
		_seen_pages[page] = true
		_shot("page_" + page)
	if modal_title != "" and not _seen_modal.has(modal_title):
		_seen_modal[modal_title] = true
		_modal_titles.append(modal_title)
		_shot("modal")
	if now - _last_shot > every:
		_shot("t")
	# 一个画面一动不动太久：卡住了（快进 3 倍时一段最多几十秒）
	if now - _sig_since > 150.0:
		_stuck_n += 1
		_sig_since = now
		print("PILOT stuck #%d at %s: %s" % [_stuck_n, sig, _describe()])
		_shot("stuck")
	if now < _next_act:
		return
	_next_act = now + 1.2 + randf() * 0.8
	_act(phase, page)


func _shot(tag: String) -> void:
	_shot_n += 1
	_last_shot = _now()
	var life: Dictionary = main.life if main.life is Dictionary else {}
	_snap("%03d_%s_t%d_turn%s" % [_shot_n, tag, int(_now()), str(life.get("turn", "-"))])


func _modal_title() -> String:
	if main.modal == null or not main.modal.visible:
		return ""
	var labels := _find(main.modal_body, func(n): return n is Label and n.is_visible_in_tree() and str(n.text).strip_edges() != "")
	return str(labels[0].text).substr(0, 24) if not labels.is_empty() else "(modal)"


func _describe() -> String:
	var out := []
	for b in _buttons():
		out.append("[%s]" % str(b.text).replace("\n", " ").substr(0, 16))
	return "page=%s modal=%s card=%s buttons=%s" % [main._page_id, _modal_title(), str(main.day_card != null), " ".join(out)]


## 点不着的时候看看那一点上是谁：Godot 认的「鼠标底下那个」，再加上所有盖着这一点、会吃点击的界面节点（层号、路径、透明度）
func _under(pos: Vector2) -> String:
	var mv := InputEventMouseMotion.new()
	mv.position = pos
	mv.global_position = pos
	Input.parse_input_event(mv)
	var hov: Control = root.gui_get_hovered_control()
	var out := ["hovered=%s" % (str(hov.get_path()) if hov != null else "null")]
	for c in _find(root, func(n): return n is Control and n.is_visible_in_tree() and n.mouse_filter != Control.MOUSE_FILTER_IGNORE and n.get_global_rect().has_point(pos)):
		var layer := 0
		var p: Node = c
		while p != null:
			if p is CanvasLayer:
				layer = p.layer
				break
			p = p.get_parent()
		var ctl: Control = c
		if ctl is BaseButton or ctl == main.modal_body:
			continue
		out.append("L%d %s(%s a=%.2f)" % [layer, str(ctl.get_path()).replace("/root/Main/", ""), "STOP" if ctl.mouse_filter == Control.MOUSE_FILTER_STOP else "PASS", ctl.modulate.a * ctl.self_modulate.a])
	return " | ".join(out)


## 只找界面：3D 街景、2D 地图里的节点成千上万，不往里钻（钻一回要几百毫秒）
func _find(node: Node, pred: Callable) -> Array:
	var out := []
	if node == null:
		return out
	for c in node.get_children():
		if c is Node3D or c == main.world:
			continue
		if pred.call(c):
			out.append(c)
		out.append_array(_find(c, pred))
	return out


func _buttons(under: Node = null) -> Array:
	var vp := root.get_visible_rect()
	var r := _find(under if under != null else main, func(n):
		if not (n is BaseButton) or not n.is_visible_in_tree() or n.disabled:
			return false
		var rect: Rect2 = n.get_global_rect()
		return rect.size.x > 4 and vp.has_point(rect.get_center()))
	return r


const NEVER := ["回到标题", "回标题", "退出", "复制", "回大厅", "存成一张图", "先回大厅", "返回", "换手机", "服务器设置", "重新投胎", "住户本"]


func _act(phase: String, page: String) -> void:
	# 年代卡、怎么玩的墨卡：「点一下接着过」，往屏幕正中点一下
	if main.fx != null and main.fx.era_up():
		await _tap(root.get_visible_rect().get_center())
		return
	if main.screen.visible:
		match page:
			"roll":
				await _press_text(["出生吧", "就这样"])
			"scroll":
				await _snap("%03d_scroll" % _shot_n)
				await _press_text(["往下看"])
			"keeps":
				await _press_text(["往下看"])
			"ending":
				_ended += 1
				await _snap("%03d_ending_%d" % [_shot_n, _ended])
				if _ended > lives * 3:
					_done = true
					return
				if _ended == lives * 3:
					await _press_text(["再来一世"])
			_:
				pass
		return
	# 弹窗（事件、关口、揭晓、成长账）：点里面能点的，选项随手挑一个
	if main.modal.visible:
		var bs := _buttons(main.modal)
		bs = bs.filter(func(b): return not _never(b))
		if not bs.is_empty():
			await _press(bs[randi() % bs.size()])
		return
	if main.day_card != null and is_instance_valid(main.day_card):
		var cb := _buttons(main.day_card).filter(func(b): return not _never(b))
		if not cb.is_empty():
			await _press(cb[0])
			return
	# 别的盖在上面的东西（年代卡、章首卡、关口揭晓）：上面有按钮就点
	var over := _buttons().filter(func(b): return not _never(b) and not _in_hud(b))
	if not over.is_empty():
		await _press(over[0])


func _never(b: BaseButton) -> bool:
	var t := str(b.get("text")) if b.get("text") != null else ""
	for w in NEVER:
		if t.find(w) >= 0:
			return true
	return false


## 河畔里底下那一排（行动按钮、就这么过、菜单牌子）和 HUD：电脑在替我走路做事，这里不碰
func _in_hud(b: Node) -> bool:
	for n in [main.action_btn, main.slot_btn, main.fill_btn, main.menu_box, main.hud]:
		if n != null and (b == n or (n as Node).is_ancestor_of(b)):
			return true
	if main.sysmenu != null and main.sysmenu.is_ancestor_of(b):
		return true
	return false


func _press_text(words: Array) -> bool:
	for b in _buttons():
		var t := str(b.get("text"))
		for w in words:
			if t.find(w) >= 0:
				await _press(b)
				return true
	return false


func _tap(pos: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = pos
		e.global_position = pos
		Input.parse_input_event(e)
		await process_frame
	_pressed_texts["(tap card)"] = int(_pressed_texts.get("(tap card)", 0)) + 1


## 像人一样点：往按钮正中间发一次按下、抬起。点了以后按钮的 pressed 没响（被别的东西挡住了）就记一笔
func _press(b: BaseButton) -> void:
	var label := str(b.get("text")).replace("\n", " ").substr(0, 20)
	var c: Vector2 = b.get_global_rect().get_center()
	var xf: Transform2D = b.get_viewport().get_final_transform() if b.get_viewport() != null else Transform2D.IDENTITY
	var pos: Vector2 = xf * c
	var hit := [false]
	var cb := func(): hit[0] = true
	b.pressed.connect(cb, CONNECT_ONE_SHOT)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = pos
		e.global_position = pos
		Input.parse_input_event(e)
		await process_frame
	await process_frame
	_presses += 1
	_pressed_texts[label] = int(_pressed_texts.get(label, 0)) + 1
	if not hit[0]:
		_ignored += 1
		if is_instance_valid(b) and b.pressed.is_connected(cb):
			b.pressed.disconnect(cb)
		print("PILOT 点了没反应：「%s」 at %s  %s" % [label, str(pos), _describe()])
		if _ignored <= 40 or _ignored % 20 == 0:
			print("PILOT   底下是：%s" % _under(pos))
		if _ignored <= 12:
			_shot("ignored")
