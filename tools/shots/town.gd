extends SceneTree
## 全 3D 那片街的截图和账（docs/TOWN3D.md）。
##   xvfb-run -a godot --path client -s ../tools/shots/town.gd --resolution 1280x720 -- --spec=某.json --out=某目录 [--phone] [--bare] [--empty] [--count]
## spec 是一张单子：{"area": "hepan", "era": "now", "minute": 600, "season": "summer", "weather": "", "shots": [{"name": , "at": [x, y], "yaw": 往东为正的度数, "who": "mei:childhood", "pitch": 5, "high": 米, "back": 米, "minute": , "to": [x, y]}], "mate": "qing:young"}
## 位置都用总平面图的坐标（y 往北）。写了 to 就朝那一点看。写了 mate 就再站一个人，和主角并肩（单子上写一回，或者哪一张自己写）。--play 照真玩的时候省（走路那份 walk.gd 的规矩：近的人网格放粗、前头最多画几位街坊、远的不投影），报上限拿这个量。--bare 不放主角，--empty 不放街坊，--count 数哪种料多少面

const Town := preload("res://scripts/town3d/town3d.gd")
const Air := preload("res://scripts/town3d/town_air3d.gd")
const Figure := preload("res://scripts/world3d/figure3d.gd")

var out := "/tmp/town"
var spec := {}
var bare := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--spec="):
			spec = JSON.parse_string(FileAccess.get_file_as_string(a.trim_prefix("--spec=")))
		elif a == "--bare":
			bare = true
	DirAccess.make_dir_recursive_absolute(out)
	_run()


func _run() -> void:
	await process_frame
	RenderingServer.render_loop_enabled = false      # 云端没显卡：搭和摆的时候不画，拍之前才开
	var air := Air.new()
	root.add_child(air)
	air.size_to(root.size)
	if OS.get_cmdline_user_args().has("--noocc"):
		air.vp.use_occlusion_culling = false
	var town := Town.new()
	town.area = str(spec.get("area", "hepan"))
	var t0 := Time.get_ticks_msec()
	air.world.add_child(town)
	air.town = town
	town.area = str(spec.get("area", "hepan"))
	town.era = str(spec.get("era", "old"))
	town.build_town(str(spec.get("season", "summer")))
	print("BUILD %d ms, %d 面" % [Time.get_ticks_msec() - t0, town.tris])
	if OS.get_cmdline_user_args().has("--count"):
		var by := {}
		for m: MeshInstance3D in town.find_children("*", "MeshInstance3D", true, false):
			var k := str(m.name).get_slice("_", 0) + ("*" if m.cast_shadow == 0 else "")
			var n := 0
			for i in m.mesh.get_surface_count():
				n += (m.mesh as Mesh).surface_get_arrays(i)[Mesh.ARRAY_INDEX].size() / 3 if (m.mesh as Mesh).surface_get_arrays(i)[Mesh.ARRAY_INDEX] != null else 0
			by[k] = by.get(k, 0) + n
		var ks := by.keys()
		ks.sort_custom(func(a: String, c: String) -> bool: return by[a] > by[c])
		for k: String in ks.slice(0, 16):
			print("COUNT %s %d" % [k, by[k]])
	air.mood = str(spec.get("mood", "child"))
	var crowd: Node3D = null
	if not OS.get_cmdline_user_args().has("--empty"):
		crowd = preload("res://scripts/town3d/town_folk.gd").new()
		air.world.add_child(crowd)
		crowd.settle(str(spec.get("season", "summer")), town.area, str(spec.get("era", "old")))
		for i in 30:
			for f: Node3D in crowd.people:
				f.animate(0.05)
		air.figures.append_array(crowd.people)
	var folks := {}
	for s: Dictionary in [(spec.shots[0] as Dictionary).merged({"yaw": float(spec.shots[0].get("yaw", 0.0)) + 180.0}, true)] + (spec.shots as Array):      # 头一张前头先转个身：挡视线的盒子要转过一次镜头才算好
		var me := Vector3(float(s.at[0]), 0, -float(s.at[1]))
		var who := str(s.get("who", spec.get("who", "mei:childhood")))
		var kid := who.ends_with("childhood")
		var yaw := deg_to_rad(float(s.get("yaw", 0.0)))
		if s.has("to"):
			yaw = atan2(float(s.to[0]) - float(s.at[0]), float(s.to[1]) - float(s.at[1]))
		for f: Node3D in folks.values():
			f.visible = false
		var mate := str(s.get("mate", spec.get("mate", "")))
		for q: Array in [] if bare else [[who, 0.0], [mate, 0.95]]:      # [谁, 往右站开多少]
			if q[0] == "none" or q[0] == "":
				continue
			if not folks.has(q[0]):
				var made := Figure.new()
				air.world.add_child(made)
				made.build(str(q[0]).get_slice(":", 0), str(q[0]).get_slice(":", 1), {"season": str(spec.get("season", "summer"))})
				made.set_process(false)
				made.scale = Vector3.ONE * 1.3
				folks[q[0]] = made
				air.figures.append(made)
			var f: Node3D = folks[q[0]]
			f.visible = true
			f.position = me + Vector3(cos(yaw), 0, sin(yaw)) * float(q[1])
			f.walking = bool(s.get("walk", true))
			f.heading = 0.0
			f.place = {"yaw": 0.0}
			f.phase = 0.12 + float(q[1]) * 0.5
			for i in 12:
				f.animate(0.05)
			f.rotation.y = PI - yaw + deg_to_rad(float(s.get("turn", 0.0)))
		air.clock(float(s.get("minute", spec.get("minute", 600))), str(s.get("weather", spec.get("weather", ""))), spec.get("season", "") == "winter" and bool(spec.get("snow", false)))
		town.near_lamps(me)
		var high := float(s.get("high", 1.0 if kid else 1.75))
		var back: float = town.room_for(me, -Vector3(sin(yaw), 0, -cos(yaw)), float(s.get("back", 3.4 if kid else 4.4)), high)
		air.follow(me, yaw, deg_to_rad(float(s.get("pitch", 0.0))), high, back)
		if crowd != null:
			crowd.walk_to(0.02, me, air.cam.global_position)
		if OS.get_cmdline_user_args().has("--play"):
			_play(air, folks.values(), crowd.people if crowd != null else [])
		for f: Node3D in folks.values():      # 贴得太近就不画人，免得挡住半个画面
			f.visible = f.visible and back > 1.4
		if s.has("eye"):      # 随便放的机位：[x, y, 高]，看着 look
			air.cam.look_at_from_position(Vector3(s.eye[0], s.eye[2], -float(s.eye[1])), Vector3(s.look[0], s.look[2], -float(s.look[1])), Vector3.UP)
			air.eyes(Vector3(s.look[0], 0, -float(s.look[1])), Vector3(float(s.look[0]) - float(s.eye[0]), 0, float(s.eye[1]) - float(s.look[1])).normalized())
		RenderingServer.render_loop_enabled = true
		for i in (12 if OS.get_cmdline_user_args().has("--settle") else 2):      # 刚被墙挡住的要过几帧才不画，量准数的时候加 --settle
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, s.name], 0.9)
		RenderingServer.render_loop_enabled = false
		var rid := air.vp.get_viewport_rid()
		var info := func(kind: int, what: int) -> int: return RenderingServer.viewport_get_render_info(rid, kind, what)
		print("SHOT %s 面 %d+影%d 绘制 %d+影%d" % [s.name, info.call(0, 1), info.call(1, 1), info.call(0, 2), info.call(1, 2)])
		if OS.get_cmdline_user_args().has("--who-eats"):
			_who_eats(air)
	quit()


## 这一眼里（不算墙挡掉的）哪种料、多远的吃面最多（book_ 后头两位：远近档、高低层）
func _who_eats(air: Node) -> void:
	var by := {}
	var sums := {}
	var big: Array = []
	var cam: Camera3D = air.cam
	var planes := cam.get_frustum()
	for m: MeshInstance3D in air.world.find_children("*", "MeshInstance3D", true, false):
		if not m.is_visible_in_tree() or m.mesh == null:
			continue
		var box := m.global_transform * m.get_aabb()
		var d := cam.global_position.distance_to(box.get_center())
		if m.visibility_range_end > 0.0 and d > m.visibility_range_end or d < m.visibility_range_begin:
			continue
		var out_ := false
		for p: Plane in planes:
			var near := Vector3(box.position.x if p.normal.x > 0 else box.end.x, box.position.y if p.normal.y > 0 else box.end.y, box.position.z if p.normal.z > 0 else box.end.z)
			out_ = out_ or p.is_point_over(near)
		if out_:
			continue
		var up: Node = m
		while up.get_parent() != air.world and up.get_parent() != null and not up.get_parent().has_method("settle"):
			up = up.get_parent()
		var k := ("人" if up.get_script() == Figure else str(m.name).get_slice("_", 0)) + " %02d米" % (int(d / 12.0) * 12)
		var n := 0
		for i in m.mesh.get_surface_count():
			var ix: Variant = m.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX]
			n += (ix as PackedInt32Array).size() / 3 if ix != null else (m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		var was: Array = by.get(k, [0, 0])
		by[k] = [was[0] + n, was[1] + m.mesh.get_surface_count()]
		var kind := k.get_slice(" ", 0) + ("_" + str(m.name).get_slice("_", 1) if str(m.name).begins_with("book") else "")
		big.append([n, "%s %.0f米 在 %s" % [m.name, d, box.get_center().round()]])
		var all: Array = sums.get(kind, [0, 0])
		sums[kind] = [all[0] + n, all[1] + m.mesh.get_surface_count()]
	big.sort_custom(func(a: Array, c: Array) -> bool: return a[0] > c[0])
	for q: Array in big.slice(0, 12):
		print("COUNT     最大的 面 %d %s" % q)
	var ks := by.keys()
	ks.sort_custom(func(a: String, c: String) -> bool: return by[a][0] > by[c][0])
	for k: String in ks.slice(0, 14):
		print("COUNT   %s 面 %d 批 %d" % [k, by[k][0], by[k][1]])
	var kinds := sums.keys()
	kinds.sort_custom(func(a: String, c: String) -> bool: return sums[a][0] > sums[c][0])
	for k: String in kinds.slice(0, 12):
		print("COUNT   合计 %s 面 %d 批 %d" % [k, sums[k][0], sums[k][1]])


## 照走路那份省：数都从 walk.gd 里拿，那边改了这边跟着变
func _play(air: Node, two: Array, crowd: Array) -> void:
	var w: Dictionary = (load("res://scripts/walk/walk.gd") as Script).get_script_constant_map()
	air.vp.mesh_lod_threshold = w.LOD
	air.sun.directional_shadow_max_distance = w.SUN_FAR
	var cam: Camera3D = air.cam
	var look := -cam.global_basis.z
	var ahead: Array = []
	for n: Node3D in two + crowd:
		var deep := (n.global_position - cam.global_position).dot(look) - 0.25
		var k := snappedf(clampf(deep / 3.1, 0.08, 1.0), 0.08)
		var to := n.global_position - cam.global_position
		to.y = 0.0
		var mine := n in two
		var shade: bool = mine or (to.length() < w.SHADED and to.dot(look) > -2.0)
		for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
			if not g.has_meta("lod"):
				g.set_meta("lod", g.lod_bias * float(w.HEAVY.get(str(g.name), 1.0)) * (1.0 if mine else 0.6))
				g.set_meta("cast", g.cast_shadow)
			g.lod_bias = float(g.get_meta("lod")) * k
			g.cast_shadow = g.get_meta("cast") if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not mine:
			n.visible = n.visible and to.length() > 1.7 and to.length() < w.SEEN
			if n.visible and to.dot(look) > 0.0:
				ahead.append(n)
	ahead.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(cam.global_position) < b.global_position.distance_squared_to(cam.global_position))
	for n: Node3D in ahead.slice(w.MANY):
		n.visible = false
