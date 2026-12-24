extends SceneTree
## 两个人一起走（server/src/room_walk.ts、duet/walk_ui.gd）的截图：五个年纪牵着走、按住 TA 那一圈、TA 的牌子上写着「去找」。
##   xvfb-run -a godot --path client --rendering-driver opengl3 --resolution 1920x1080 -s ../tools/shots/walk.gd -- --out=<目录> [--only=walk1,walk5] [--close]
## 不联网：喂和服务器一样结构的 WORLD。走路是一格一格推出来的（软件渲染慢，等不起真走）。--close：镜头再推近，看手对没对上。

class FakeNet extends "res://scripts/net/lifeline_client.gd":
	func _send(_op: int, _body: Dictionary) -> void:
		pass


const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const SHOTS := [
	{"name": "walk1", "stage": "childhood", "age": 8, "turn": 24, "scene": "river", "x": 1500, "minute": 1000, "season": "summer", "v": 265.0, "gap": -72, "secs": 1.75},
	{"name": "walk2", "stage": "teen", "age": 16, "turn": 60, "scene": "street", "x": 1500, "minute": 1080, "season": "autumn", "v": 165.0, "gap": 56, "secs": 2.0},
	{"name": "walk3", "stage": "young", "age": 24, "turn": 100, "scene": "river", "x": 2300, "minute": 1290, "season": "spring", "v": 165.0, "gap": 56, "secs": 2.1},
	{"name": "walk4", "stage": "middle", "age": 45, "turn": 130, "scene": "street", "x": 2500, "minute": 720, "season": "winter", "v": 158.0, "gap": 56, "left": true, "secs": 2.0},
	{"name": "walk5", "stage": "old", "age": 70, "turn": 150, "scene": "park", "x": 1700, "minute": 1020, "season": "autumn", "v": 122.0, "gap": 38, "secs": 2.2},
	{"name": "walk6", "stage": "young", "age": 24, "turn": 100, "scene": "street", "x": 1500, "minute": 600, "season": "spring", "v": 0.0, "gap": 150, "secs": 0.6, "press": 0.27},
	{"name": "walk7", "stage": "young", "age": 24, "turn": 100, "scene": "street", "x": 1500, "minute": 600, "season": "spring", "v": 0.0, "gap": 0, "secs": 0.6, "away": "park"},
]
var out_dir := "/tmp/walk"
var only: Array = []
var close := false
var main: Node


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--only="): only = a.trim_prefix("--only=").split(",")
		elif a == "--close": close = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	Stage3D.Cine.steady = true
	Stage3D.set_mode("on", false)
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(3)
	main = current_scene
	main._start_preview()
	main.guide._seen_chapter = 1   # 章首那张大卡盖着整屏
	await _frames(4)
	for i in 200:
		if not main.fx.is_busy():
			break
		main.fx.dismiss()
		await _frames(1)
	main.net = FakeNet.new()
	main.my_role = "qing"
	main.names = {"qing": "小满", "mei": "阿蘅"}
	for s: Dictionary in SHOTS:
		if only.is_empty() or s.name in only:
			await _one(s)
	quit()


func _one(s: Dictionary) -> void:
	var w: Node = main.world
	var st: Node = w.stage3d
	var sc: Dictionary = w.scenes[s.scene]
	var y := float((sc.floors as Array)[-1])
	var me: Node2D = w.me()
	var ta: Node2D = w.actors.mei
	for n: Node in [w, st, me, ta]:
		n.set_process(true)
	main.offline_preview = true
	me.position = Vector2(float(s.x), y)
	ta.position = Vector2(float(s.x) + float(s.gap), y)
	var far: Dictionary = w.scenes.get(str(s.get("away", "")), {})
	if not far.is_empty():
		ta.position = Vector2(900.0, float((far.floors as Array)[-1]))
	for a: Node2D in [me, ta]:
		a.walk_target = a.position
		a.net_target = a.position
		a.visible = a == me or far.is_empty()
		a.display_name = main.names[a.role]
	w.age = int(s.age)
	main.cinema._been[str(s.scene)] = true   # 头一回到这儿的开场大全景不拍
	w._enter_scene(sc)
	w.set_stage(str(s.stage))
	w.set_season(str(s.season), int(s.turn))
	main._preview_minute = float(s.minute)
	w._frame_camera(sc)
	main.modal.visible = false
	for c in main.ui.get_children():
		if c.has_method("skip"):
			c.skip()
	await _frames(6)
	# 服务器说牵着呢：小时候我拽着 TA，老了 TA 领着
	main.offline_preview = false
	var data: Dictionary = main.last_world.duplicate(true)
	data.erase("event")
	data["actors"] = {}
	for a: Node2D in [me, ta]:
		data.actors[a.role] = {"x": a.position.x, "y": a.position.y, "act": null, "spot": null, "sleep": false, "seq": 0}
	data["walk"] = {"lead": "qing", "n": 1, "led": "mei"} if s.v > 0.0 else {}
	data["minute"] = s.minute
	main.last_world = data
	main.life["persons"] = {"qing": {"alive": true, "flags": ["p_known"]}, "mei": {"alive": true, "flags": ["p_known"]}}
	main.life["phase"] = "life"
	main.hud.time_label = "%d 岁" % int(s.age)
	main.hud.stage = str(s.stage)
	main.walk.on_world(data)
	main._partner_online = true
	main.hud.visible = true
	await _frames(2)
	for n: Node in [w, st, me, ta]:
		n.set_process(false)
	var dt := 0.05
	for i in int(float(s.secs) / dt):
		for a: Node2D in [me, ta]:
			a.walking = s.v > 0.0
			a._dir = 3 if s.get("left", false) else 2
			a.going = float(s.v) * (-1.0 if s.get("left", false) else 1.0)
			a.position.x += a.going * dt
			a._phase += float(s.v) * dt / float(a.STRIDE.get(a.stage, 110.0)) * 8.0
		w.camera.position.x = me.position.x
		w._two_shot(dt)
		st._sync_actors(dt)
		for f: Node3D in st.figures.values():
			f.animate(dt)
	w.camera.reset_smoothing()
	w.camera.force_update_scroll()
	st._sync_camera()
	if close:
		var cam: Camera3D = st.cam
		var off: Vector2 = cam.frustum_offset * cam.position.z / st.NEAR
		cam.position = Vector3((me.position.x + ta.position.x) / 200.0 - off.x, 0.95 - off.y, cam.position.z)
		cam.size /= 1.9
	if s.v > 0.0 and w.street != null:   # 街坊正冲着两个人说一句
		var line: Array = w.street.duo_lines.get(s.stage, [])
		var best: Node2D = null
		for p in w.street._people:
			if is_instance_valid(p) and (best == null or absf(p.position.x - me.position.x) < absf(best.position.x - me.position.x)):
				best = p
		if best != null and not line.is_empty():
			best._say = str(line[0])
			best._say_t = 0.4
			best._over.queue_redraw()
	if s.has("press"):
		main.walk._press = float(s.press)
		main.walk.set_process(false)
		main.walk.queue_redraw()
	main.toast.visible = false
	main._refresh_partner()
	await _frames(2)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, s.name])
	print("shot ", s.name, " ", w.weather.kind, " 3d=", st.active(), " walk=", main.walk.visible, " clear=", main.walk._clear())
	main.walk.set_process(true)
	main.walk._press = -1.0
