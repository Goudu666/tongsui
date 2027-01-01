extends SceneTree
## 四面走的小人（scripts/walk/free_figure.gd）一段一段拍：起步、急停、拐弯、掉头、原地转、张望、说话。空地上拍，不搭街。
##   xvfb-run -a godot --path client --rendering-driver opengl3 --fixed-fps 30 -s ../tools/shots/roam.gd -- \
##     --out=<目录> --who=qing:young,mei:childhood --acts=stop,turn [--yaw=180] [--n=10] [--px=480] [--report]
## 每段出一张长条图（<谁>_<哪段>.jpg）。--yaw：从人的哪一面看，180 是背后。--report：不拍，只报脚滑、歪多少、头早多少。

const Air := preload("res://scripts/town3d/town_air3d.gd")
const Walker := preload("res://scripts/walk/walker.gd")
const DT := 1.0 / 30.0
## 每段：[多久以后开始拍, 拍多久, [[从几秒起, 摇杆（x, z）]…]]。摇杆 1 是跑，0.6 是走
const ACTS := {
	"start": [0.9, 1.0, [[1.0, Vector2(0, 0.6)]]],
	"dash": [0.9, 1.0, [[1.0, Vector2(0, 1)]]],
	"stop": [1.9, 1.3, [[0.5, Vector2(0, 1)], [2.0, Vector2.ZERO]]],
	"halt": [1.9, 1.3, [[0.5, Vector2(0, 0.6)], [2.0, Vector2.ZERO]]],
	"turn": [1.9, 1.0, [[0.5, Vector2(0, 1)], [2.0, Vector2(1, 0)]]],
	"bend": [1.5, 1.6, [[0.5, Vector2(0, 1)]]],
	"corner": [1.9, 1.0, [[0.5, Vector2(0, 0.6)], [2.0, Vector2(0.6, 0)]]],
	"back": [1.9, 1.2, [[0.5, Vector2(0, 1)], [2.0, Vector2(0, -1)]]],
	"jog": [2.0, 0.75, [[0.5, Vector2(0, 1)]]],
	"walk": [2.0, 1.1, [[0.5, Vector2(0, 0.6)]]],
	"pivot": [0.9, 1.2, []],
	"idle": [1.0, 24.0, []],
	"talk": [1.0, 8.0, []],
}
var out := "/tmp/roam"
var who: Array = ["qing:young"]
var acts: Array = ACTS.keys()
var yaw := PI
var count := 10
var report := false
var tall_px := 480
var air: CanvasLayer


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--out="): out = v
		elif a.begins_with("--who="): who = Array(v.split(","))
		elif a.begins_with("--acts="): acts = Array(v.split(","))
		elif a.begins_with("--yaw="): yaw = deg_to_rad(float(v))
		elif a.begins_with("--n="): count = int(v)
		elif a.begins_with("--px="): tall_px = int(v)
		elif a == "--report": report = true
	DirAccess.make_dir_recursive_absolute(out)
	_run()


func _run() -> void:
	await process_frame
	RenderingServer.render_loop_enabled = false      # 走的时候不画，只在要拍的那几格开：要配 --fixed-fps
	air = Air.new()
	root.add_child(air)
	air.size_to(Vector2i(tall_px * 5 / 8, tall_px))
	air.vp.mesh_lod_threshold = 1.0
	air.clock(900.0)
	var ground := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	(box.shape as BoxShape3D).size = Vector3(400, 1, 400)
	box.position.y = -0.5
	ground.add_child(box)
	var floor_ := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	floor_.mesh = plane
	var mat := StandardMaterial3D.new()
	var tile := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			tile.set_pixel(x, y, Color("#b9ad98") if x < 2 or y < 2 else Color("#d8ceb8"))
	mat.albedo_texture = ImageTexture.create_from_image(tile)
	mat.uv1_scale = Vector3(120, 120, 1)
	floor_.material_override = mat
	ground.add_child(floor_)
	air.world.add_child(ground)
	for w: String in who:
		for a: String in acts:
			await _one(w, a)
	quit()


func _one(w: String, act: String) -> void:
	var me: CharacterBody3D = Walker.new()
	air.world.add_child(me)
	me.setup(w.get_slice(":", 0), w.get_slice(":", 1), Vector3.ZERO, air.skin)
	me.fig.set_process(false)
	var ta: CharacterBody3D = null
	if act in ["talk", "idle"]:
		ta = Walker.new()
		air.world.add_child(ta)
		ta.setup("mei" if w.begins_with("qing") else "qing", w.get_slice(":", 1), Vector3(1.3, 0, 0.9), air.skin)
		ta.face = -2.2
		ta._settle()
		ta.fig.set_process(false)
		for q: Array in [[me, ta], [ta, me]]:
			q[0].fig.partner = q[1].fig
			q[0].fig.mate = q[1].position
		if act == "talk":
			me.work("talk", me.position, 0.3)
			ta.work("talk", ta.position, -2.5)
	for f: GeometryInstance3D in air.world.find_children("*", "GeometryInstance3D", true, false):
		if me.fig.is_ancestor_of(f) or ta != null and ta.fig.is_ancestor_of(f):
			f.layers |= 2
	for i in 3:
		await physics_frame
	var plan: Array = ACTS[act]
	var t := 0.0
	var shots: Array = []
	var stats := {"slip": 0.0, "lean": 0.0, "early": 0.0, "low": 0.0}
	var feet := {}
	while shots.size() < count and t < 40.0:
		var want := Vector2.ZERO
		for k: Array in plan[2]:
			if t >= float(k[0]):
				want = k[1]
		if act == "bend" and t > 1.5:
			want = want.rotated(-(t - 1.5) * 1.6)
		if act == "pivot" and t >= 1.0:
			me.face = 2.6
		me.go(want, DT)
		if act == "pivot":
			me.fig.face = me.face      # walker.gd 站着时不把 face 交给小人，这儿先替它交
		me.fig.animate(DT)
		if ta != null:
			ta.go(Vector2.ZERO, DT)
			ta.fig.animate(DT)
		await process_frame
		t += DT
		_measure(me.fig, feet, stats, t > float(plan[0]))
		if t >= float(plan[0]) + float(plan[1]) * shots.size() / maxf(count - 1, 1.0):
			if report:
				if t > float(plan[0]) + float(plan[1]):
					break
				continue
			shots.append(await _snap(me.fig, act))
	print("ROAM %s %s 踩着的脚滑 %.1f 厘米 · 最多歪 %.1f° · 头比身子早转 %.0f°" % [w, act, stats.slip * 100.0, rad_to_deg(stats.lean), rad_to_deg(stats.early)])
	if not report:
		var one: Image = shots[0]
		var sheet := Image.create(one.get_width() * shots.size(), one.get_height(), false, one.get_format())
		for i in shots.size():
			sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, one.get_size()), Vector2i(i * one.get_width(), 0))
		sheet.save_jpg("%s/%s_%s.jpg" % [out, w.replace(":", "_"), act], 0.9)
	me.free()
	if ta != null:
		ta.free()


func _snap(f: Node3D, act: String) -> Image:
	var tall: float = f.height * f.scale.x
	var side: float = yaw + (f.face if act in ["walk", "jog", "bend"] else 0.0)
	var mid: Vector3 = f.position + Vector3.UP * tall * (0.52 if act != "talk" else 0.68)
	var back := tall * (1.45 if act != "talk" else 1.15)
	air.cam.look_at_from_position(mid + Vector3(sin(side), 0.12, cos(side)) * back, mid, Vector3.UP)
	air.eyes(f.position, -air.cam.global_basis.z * Vector3(1, 0, 1))
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = air.vp.get_texture().get_image()
	RenderingServer.render_loop_enabled = false
	img.convert(Image.FORMAT_RGB8)
	return img


## 两只脚里低的那只算踩着：它在世界里挪多快就是滑了多少，一段加起来
func _measure(f: Node3D, was: Dictionary, s: Dictionary, on: bool) -> void:
	var now := {}
	for n: String in ["l", "r"]:
		now[n] = (f.j["an_" + n] as Node3D).global_position
	if on and was.has("l"):
		var low := "l" if (now.l as Vector3).y < (now.r as Vector3).y else "r"
		var d: Vector3 = (now[low] as Vector3) - (was[low] as Vector3)
		if (now[low] as Vector3).y < (float(f._spec.ankle) + 0.012 * f.height) * f.scale.x:
			s.slip += Vector2(d.x, d.z).length()
			s.n = int(s.get("n", 0)) + 1
		s.lean = maxf(s.lean, absf((f.j.root as Node3D).rotation.z))
		var hips := (f.j.root as Node3D).global_basis.z
		var head := (f.j.head as Node3D).global_basis.z
		s.early = maxf(s.early, absf(angle_difference(atan2(hips.x, hips.z), atan2(head.x, head.z))))
	was.merge(now, true)
