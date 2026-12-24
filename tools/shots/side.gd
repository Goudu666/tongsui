extends SceneTree
## 「两台手机拼一片天」的录像和截图：一张桌上两台手机，两块屏都是真的那一份，手指照排好的单子动。
##   godot --path client --rendering-driver opengl3 --resolution 1920x1080 --script <仓库>/tools/shots/side.gd -- --out=<目录> [--at=3,8.5] [--sharp=0.6]
## 录像：--film=<每秒几帧>，一帧一张 JPEG 存进 out/，声音另记在 out/cues.json（什么时候响了什么）。--from、--to 只录一段（几个进程分着录）。

const SNAP := 29.3             ## 什么时候按「留下这一晚」

var out := "/tmp/side"
var ats: Array = []
var film := 0
var from := 0.0
var to := 999.0
var sharp := 1.0
var swap := false              ## --swap：阿蘅的手机摆在左边（只拍得到接上那一下）
var pair: Control
var t := 0.0
var cues: Array = []
var todo: Array = []           ## [什么时候, 哪只手, "down"|"move"|"up", 哪台, 格子]
var tips := {}                 ## 手 -> 画布上的位置（画指尖用）


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		elif a.begins_with("--at="): ats = Array(a.trim_prefix("--at=").split(",")).map(func(x): return float(x))
		elif a.begins_with("--film="): film = int(a.trim_prefix("--film="))
		elif a.begins_with("--from="): from = float(a.trim_prefix("--from="))
		elif a.begins_with("--to="): to = float(a.trim_prefix("--to="))
		elif a == "--swap": swap = true
		elif a.begins_with("--sharp="): sharp = float(a.trim_prefix("--sharp="))
	DirAccess.make_dir_recursive_absolute(out)
	_run()


## 桌面上的格子，落在总画面的哪儿
func _at(role: String, u: Vector2) -> Vector2:
	var s = pair.sky[role]
	var px: Vector2 = s.table.to_px(u)
	var b: Rect2 = pair._rects[role]
	return b.position + px / pair.SCREEN * b.size


## 一笔：从 t0 起，沿着几个点走 secs 秒
func _stroke(t0: float, secs: float, role: String, pts: Array, id := 0, keep := false) -> float:
	var n := maxi(int(secs * 60.0), 2)
	for i in n + 1:
		var u := float(i) / n
		var k := u * (pts.size() - 1)
		var a := mini(int(k), pts.size() - 2)
		var p: Vector2 = (pts[a] as Vector2).lerp(pts[a + 1], k - a)
		todo.append([t0 + secs * u, id, "down" if i == 0 else "move", role, p])
	if not keep:
		todo.append([t0 + secs + 0.001, id, "up", role, pts[-1]])
	return t0 + secs


## 甩：越甩越快，手抬起来的时候正快
func _flick(t0: float, role: String, a: Vector2, b: Vector2, id := 0, hold := 0.0) -> void:
	for i in 13:
		var u := i / 12.0
		todo.append([t0 + hold + 0.2 * u, id, "down" if i == 0 and hold == 0.0 else "move", role, a.lerp(b, u * u)])
	if hold > 0.0:
		todo.append([t0, id, "down", role, a])
	todo.append([t0 + hold + 0.201, id, "up", role, b])


func _script() -> void:
	const S := preload("res://scripts/duet/side_sky.gd")
	var st: Array = S.STARS
	# 指尖在缝上碰一下
	todo.append([1.6, 0, "down", "edge_q", Vector2(0, 33)])
	todo.append([2.3, 1, "down", "edge_m", Vector2(0, 33)])
	todo.append([3.9, 0, "up", "edge_q", Vector2(0, 33)])
	todo.append([4.0, 1, "up", "edge_m", Vector2(0, 33)])
	todo.append([5.3, 0, "tap", "qing", "lined"])
	# 甩过去、按住、甩回来
	_flick(6.2, "qing", Vector2(-82, 40), Vector2(-52, 47), 0)
	todo.append([7.7, 1, "catch", "mei", Vector2(30, 50)])
	todo.append([9.5, 0, "catch", "qing", Vector2(-34, 50)])
	todo.append([11.3, 1, "catch", "mei", Vector2(33, 53)])
	todo.append([13.0, 0, "catch", "qing", Vector2(-36, 50)])
	# 风筝：各连各的一半
	_stroke(15.4, 1.3, "qing", [st[0], st[3], st[4], st[5], st[6]], 0)
	_stroke(15.7, 1.3, "mei", [st[1], st[2], st[7], st[8], st[9]], 1)
	# 够不着的，拖到缝上递过去：左、右、左、右
	_stroke(17.6, 0.5, "qing", [st[0], st[0].lerp(Vector2(-3.4, 56.4), 1.0)], 0)
	_stroke(18.35, 0.45, "mei", [Vector2(4.6, 56.8), st[1]], 1)
	_stroke(19.2, 0.5, "mei", [st[2], Vector2(3.4, 37.0)], 1)
	_stroke(19.95, 0.45, "qing", [Vector2(-4.6, 36.6), st[3]], 0)
	_stroke(20.7, 0.5, "qing", [st[0], Vector2(-3.4, 49.1)], 0)
	_stroke(21.45, 0.5, "mei", [Vector2(4.6, 48.6), st[2]], 1)
	_stroke(22.3, 0.5, "mei", [st[1], Vector2(3.4, 49.0)], 1)
	_stroke(23.05, 0.5, "qing", [Vector2(-4.6, 47.6), st[3]], 0)
	todo.append([SNAP, 1, "tap", "mei", "snap"])
	todo.sort_custom(func(a, b): return a[0] < b[0])


## 接住：流星飞到哪儿就按在哪儿，攥一下，再往回甩
func _catch(id: int, role: String, to_u: Vector2) -> void:
	var s = pair.sky[role]
	for m: Dictionary in s.fallen:
		if m.by == role: continue
		var a: Vector2 = s._where(m)
		_flick(t, role, a, a.lerp(to_u, minf(30.0 / a.distance_to(to_u), 1.0)), id, 0.38)
		todo.sort_custom(func(x, y): return x[0] < y[0])
		return
	print("没有可接的 ", role, " ", t)


func _do(e: Array) -> void:
	var id: int = e[1]
	if e[2] == "catch":
		_catch(id, e[3], e[4])
		return
	if e[2] == "tap":
		var s = pair.sky[e[3]]
		if s._btn.has(e[4]):
			var r: Rect2 = s._btn[e[4]]
			var b: Rect2 = pair._rects[e[3]]
			tips[id] = [b.position + r.get_center() / pair.SCREEN * b.size, t + 0.35]
			s.press(50, r.get_center())
			s.release(50, r.get_center())
		else:
			print("没有这颗钮 ", e)
		return
	var role: String = e[3]
	if role.begins_with("edge"):
		role = "qing" if role == "edge_q" else "mei"
		var b: Rect2 = pair._rects[role]
		var px := Vector2(pair.SCREEN.x - 4.0 if role == pair.left_one else 4.0, pair.SCREEN.y * 0.46)
		tips[id] = [b.position + px / pair.SCREEN * b.size, INF]
		if e[2] == "down": pair.sky[role].press(id, px)
		else:
			pair.sky[role].release(id, px)
			tips.erase(id)
		return
	var s = pair.sky[role]
	var px: Vector2 = s.table.to_px(e[4])
	if e[2] == "up":
		s.release(id, px)
		tips.erase(id)
		return
	tips[id] = [_at(role, e[4]), INF]
	if e[2] == "down": s.press(id, px)
	else: s.drag(id, px)


class Tips extends Control:
	var of
	func _draw() -> void:      ## 指尖：一圈淡的，看得出谁在按哪儿
		for id: int in of.tips:
			var c: Color = Color("#8CF0E4") if id == 0 else Color("#FF9DB2")
			var p: Vector2 = of.tips[id][0]
			draw_circle(p, 17.0, Color(c, 0.35), true, -1, true)
			draw_arc(p, 17.0, 0, TAU, 40, Color(1, 1, 1, 0.9), 2.5, true)


func _run() -> void:
	load("res://scripts/world3d/stage3d.gd").mode = "on"
	await process_frame
	pair = load("res://scripts/duet/side_pair.gd").new()
	pair.theme = load("res://scripts/ui/kit.gd").theme()
	pair.hand = 500.0
	pair.left_one = "mei" if swap else "qing"
	pair.skews = {"qing": 0.0, "mei": 37.413}     # 两台机器的钟差着半分多钟
	pair.sharp = sharp
	pair.cue.connect(func(n, db, pitch): cues.append([snappedf(t, 0.001), n, db, pitch]))
	root.add_child(pair)
	pair.set_process(false)        # 进树以后再关：钟只由下头一格一格拨
	var tipc := Tips.new()
	tipc.of = self
	tipc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(tipc)
	# 实景先搭好再走钟
	while pair.sky.qing._set_todo != null or pair.sky.mei._set_todo != null:
		for r in pair.sky:
			if pair.sky[r]._set_todo != null: pair.sky[r]._raise_set()
		await process_frame
	for r in pair.sky:
		var b = pair.sky[r].back
		if b != null:
			b._watching = false
			b.set_process(false)
			b.vp.msaa_3d = Viewport.MSAA_2X if film > 0 else Viewport.MSAA_4X
			for f in b.figs: f.set_process(false)
	_script()
	var fps := film if film > 0 else 30
	var dt := 1.0 / fps
	var end: float = to if film > 0 else (ats[-1] + 0.01 if ats.size() > 0 else 0.0)
	_show(false)
	var n := 0
	while t <= end + 0.0001:
		var sub := 4
		for q in sub:
			var till := t + dt * (q + 1) / sub
			while todo.size() > 0 and float(todo[0][0]) <= till:
				_do(todo.pop_front())
			pair.tick(dt / sub)
		t += dt
		for id in tips.keys():
			if float(tips[id][1]) < t: tips.erase(id)
		for r in pair.sky:
			var b = pair.sky[r].back
			if b != null:
				b._process(dt)
				for f in b.figs: f._process(dt)
		var want := film > 0 and t >= from or ats.size() > 0 and t >= float(ats[0])
		var soon := film > 0 and t >= from - dt * 3 or ats.size() > 0 and t >= float(ats[0]) - dt * 2 or absf(t - SNAP - 0.4) < 0.12
		_show(soon)
		tipc.queue_redraw()
		if soon or n % 20 == 0:
			await process_frame
		if want:
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			if film > 0:
				img.convert(Image.FORMAT_RGB8)
				img.save_jpg("%s/f%05d.jpg" % [out, int(round(t * fps))], 0.94)
			else:
				img.save_png("%s/side_%05.1f.png" % [out, ats[0]])
				print("shot ", ats[0])
				ats.pop_front()
		n += 1
	var f := FileAccess.open(out + "/cues.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(cues))
	f.close()
	quit()


func _show(on: bool) -> void:
	for r in pair.sky:
		var mode := SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
		(pair._views[r] as SubViewport).render_target_update_mode = mode
		var b = pair.sky[r].back
		if b != null:
			for v in [b.vp, b.soft_vp, b.glow_vp]: v.render_target_update_mode = mode
