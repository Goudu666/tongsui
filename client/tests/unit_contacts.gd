extends SceneTree
## 接触点表（world3d/contacts3d.gd）对着真的场景量一遍：表里写着坐面 0.41 米，那儿就得真有一块 0.41 米高的平面；
## 桌面也一样。家具挪了、换季收走了，表没跟着改，这里就红。
## 再查：一个人、两个人各坐哪；坐下以后屁股、手真的落在坐面和桌面上。

const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const Contacts := preload("res://scripts/world3d/contacts3d.gd")
const Figure := preload("res://scripts/world3d/figure3d.gd")
const WIDTH := {"building": 3200, "river": 3600, "across": 5600, "market": 3200, "park": 3200, "seaside": 3800, "village": 3600, "hospital": 2800, "away": 4000, "rental": 1920, "nook": 2560, "street": 4000}
const SLACK := 0.035   ## 量出来和表上差这么多（米）以内都算对

var failed := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		print("✗ ", what)


## q：[{at: Vector3, what}]。把这张图里朝上的平面过一遍，哪些点正上下 SLACK 以内有平面就划掉
func _measure(set3d: Node3D, q: Array) -> void:
	for m in set3d.find_children("*", "GeometryInstance3D", true, false):
		if not _shown(m, set3d):
			continue
		var mesh: Mesh = m.mesh if m is MeshInstance3D else null
		if mesh == null:
			continue
		var xf := _xf(m, set3d)
		var box := xf * mesh.get_aabb()
		var near: Array = q.filter(func(p: Dictionary) -> bool: return not p.ok and box.grow(0.05).has_point(p.at))
		if near.is_empty():
			continue
		for s in mesh.get_surface_count():
			if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arr := mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var n := idx.size() if not idx.is_empty() else v.size()
			for k in range(0, n - 2, 3):
				var a := xf * v[idx[k] if not idx.is_empty() else k]
				var hit := false
				for p: Dictionary in near:
					if absf(a.y - (p.at as Vector3).y) < SLACK:
						hit = true
				if not hit:
					continue
				var b := xf * v[idx[k + 1] if not idx.is_empty() else k + 1]
				var c := xf * v[idx[k + 2] if not idx.is_empty() else k + 2]
				if absf(a.y - b.y) > 0.02 or absf(a.y - c.y) > 0.02:
					continue
				for p: Dictionary in near:
					var at: Vector3 = p.at
					if not p.ok and absf(a.y - at.y) < SLACK and Geometry2D.point_is_inside_triangle(Vector2(at.x, at.z), Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)):
						p.ok = true


func _shown(n: Node, top: Node) -> bool:
	while n != null and n != top:
		if n is Node3D and not (n as Node3D).visible:
			return false
		n = n.get_parent()
	return true


func _xf(n: Node, top: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	while n != null and n != top:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


func _initialize() -> void:
	for id: String in Contacts.SPOTS:
		var set3d: Node3D = Stage3D.builder(id).new()
		root.add_child(set3d)
		set3d.build({"id": id, "width": WIDTH.get(id, 2800), "floors": [260, 720] if id == "building" else [760]}, "childhood", "summer")
		for when: Array in [["childhood", "summer"], ["young", "winter"], ["old", "autumn"]]:
			set3d.set_look(when[0])
			set3d.set_season(when[1])
			var q: Array = []
			for s: Dictionary in Contacts.SPOTS[id]:
				if s.has("only") and not when[0] in s.only:
					continue
				for i in 2:
					var c: Array = s.slots[i]
					var pos := Vector3(c[0] + 0.013, 0, c[1] + 0.017)   # 错开一点，别正好踩在两个三角形的缝上
					var tag := "%s x=%.1f 第 %d 个座（%s、%s）" % [id, s.x, i + 1, when[0], when[1]]
					if s.has("seat") and not (s.has("own") and int(s.own[i]) == 1):
						q.append({"at": pos + Vector3(0, s.seat, 0), "ok": false, "what": tag + " 坐面 %.2f 米那儿没有平面" % s.seat})
					if s.has("rail"):
						q.append({"at": pos + Vector3(0, s.rail, -float(s.back) - 0.017), "ok": false, "what": tag + " 栏杆 %.2f 米那儿没有东西" % s.rail})
					if s.has("table"):
						var out := Vector3(sin(deg_to_rad(c[2])), 0, cos(deg_to_rad(c[2])))
						q.append({"at": pos + out * (float(s.edge) + 0.09) + Vector3(0, s.table, 0), "ok": false, "what": tag + " 桌面 %.2f 米那儿没有平面" % s.table})
			_measure(set3d, q)
			for p: Dictionary in q:
				check(p.ok, p.what)
		set3d.free()
	_who_sits_where()
	_idle_seats()
	_rests_and_rises()
	_lands()
	_trades()
	if failed == 0:
		print("✓ unit_contacts：表里的坐面、桌面在场景里都量得到；人坐得实，手落得到")
	quit(1 if failed else 0)


func _who_sits_where() -> void:
	var l := Contacts.at("street", "chess", 19.64, 20.56, "chess")
	var r := Contacts.at("street", "chess", 20.56, 19.64, "chess")
	check(not l.is_empty() and not r.is_empty() and l.at.x < 20.1 and r.at.x > 20.1, "两个人下棋该一边一个")
	check((l.at + l.place.board).is_equal_approx(r.at + r.place.board), "两个人看的该是同一张棋盘")
	var w := Contacts.at("building", "write", 5.2, 5.8, "read")
	var d := Contacts.at("building", "read", 5.8, 5.2, "write")
	check(absf(w.at.x - d.at.x) > 0.4, "一个写作业一个看书，用同一张桌子也不能叠在一起")
	check(Contacts.at("street", "wave", 20.1).is_empty(), "招手不用坐下")
	check(not Contacts.at("village", "chess", 5.0, 6.0, "chess").is_empty(), "没有棋桌的地方也该有箱子当桌子")


## 站久了自己过去歇着的地方：两个人一人一个座，谁先坐下都不抢 TA 的；一个人在也坐得下
func _idle_seats() -> void:
	var n := 0
	for id: String in Contacts.SPOTS:
		for s: Dictionary in Contacts.SPOTS[id]:
			if not Contacts.restable(s):
				continue
			n += 1
			var x := float(s.x)
			var l := Contacts.rest(id, x - 0.3, x + 0.3)
			check(not l.is_empty(), "%s x=%.1f 站在跟前却坐不下" % [id, x])
			if l.is_empty():
				continue
			var r := Contacts.rest(id, x + 0.3, x - 0.3, l.at)
			check(not r.is_empty() and (l.at as Vector3).distance_to(r.at) > 0.40, "%s x=%.1f 两个人坐到一处去了" % [id, x])
			var late := Contacts.rest(id, x - 0.6, x + 0.3, l.at)      # 换到 TA 左边来，也是坐空着的那个
			check(late.is_empty() or (l.at as Vector3).distance_to(late.at) > 0.40, "%s x=%.1f 后来的坐到 TA 腿上了" % [id, x])
	check(n >= 15, "能歇脚的地方只剩 %d 处" % n)
	check(Contacts.rest("street", 20.1).is_empty(), "下棋的石墩不是歇脚的")
	print("能歇脚的地方 %d 处" % n)


class Someone extends Node2D:
	var stage := "young"
	var walking := false
	var asleep := false
	var face_to := 0
	var _loop := ""
	var _emote := ""


class Place extends Node2D:
	var actors := {}
	var paired := false
	var my_role := "qing"


## 站够了就去坐；TA 起身招手我接着坐；一迈步就起来；下雨不坐；点了名要抱一下先起来
func _rests_and_rises() -> void:
	var st := Stage3D.new()
	var w := Place.new()
	st.world = w
	st.scene_id = "park"
	var figs := {}
	for r: String in ["qing", "mei"]:
		w.actors[r] = Someone.new()
		(w.actors[r] as Node2D).position = Vector2(720 if r == "qing" else 850, 760)
		figs[r] = Figure.new()
		root.add_child(figs[r])
		figs[r].build(r, "young")
		figs[r].position = Vector3(7.2 if r == "qing" else 8.5, 0, 0)
	var go := func(secs: float) -> Array:
		var got := []
		for i in ceili(secs / 0.1):
			got = ["qing", "mei"].map(func(r: String) -> bool: return st._rests(r, w.actors[r], figs[r], 0.1, true))
		return got
	check(go.call(4.0) == [false, false], "才站四秒就坐下了")
	check(go.call(4.0) == [true, true], "站了八秒，长椅就在跟前，两个人都该坐下（阿蘅站得远一点，跟着小满过去）")
	w.actors.qing._emote = "wave"
	check(go.call(0.3) == [false, true], "小满起身招手，阿蘅该接着坐")
	check(st._up.has("qing"), "招手就站在长椅跟前，不先走回路上")
	w.actors.qing._emote = ""
	w.actors.mei.walking = true
	check(go.call(0.3) == [false, false], "一迈步就该起来")
	w.actors.mei.walking = false
	st.weather = "rain"
	check(go.call(9.0) == [false, false], "下着雨不坐湿椅子")
	st.weather = "clear"
	check(go.call(9.0) == [true, true], "雨停了再坐")
	st._ask = "hug"
	st._ask_left = 2.0
	check(go.call(0.1) == [false, false], "点了名要抱一下，得先起来")
	for r: String in figs:
		figs[r].free()
		w.actors[r].free()
	w.free()
	st.free()


## 坐在石墩上下棋：胯落在坐面上，走子那只手的指头够到棋盘
func _lands() -> void:
	for st in ["childhood", "young", "old"]:
		var f := Figure.new()
		root.add_child(f)
		f.scale = Vector3.ONE * Stage3D.FIG_SCALE
		f.build("qing", st)
		var got := Contacts.at("street", "chess", 19.6, 20.5, "chess")
		f.place = got.place
		f.loop = "chess"
		var low := INF
		var worst := 0.0
		for i in 200:
			f.animate(0.05)
			if i < 40:
				continue
			for n in ["l", "r"]:
				if float(f._pose.get("w_" + n, 0.0)) < 0.95:
					continue
				var tip: Vector3 = f._rel(f.j["hand_" + n]) * (f._pose["ik_of_" + n] as Vector3)
				worst = maxf(worst, tip.distance_to(f._pose["ik_at_" + n]) * f.scale.x)
				var board := f._here({"yaw": f.place.yaw}, f.place.board)
				if Vector2(tip.x - board.x, tip.z - board.z).length() < 0.16:
					low = minf(low, absf(tip.y - board.y) * f.scale.x)
		var seat: float = (f.j.hips as Node3D).position.y * f.scale.y
		check(seat > 0.41 and seat < 0.41 + 0.16 * f.scale.y, "%s 坐下以后胯该在石墩上头一点：%.2f" % [st, seat])
		check(worst < 0.03, "%s 手离该落的地方差了 %.0f 毫米" % [st, worst * 1000.0])
		check(low < 0.03, "%s 走子的手没落到棋盘上：差 %.0f 毫米" % [st, low * 1000.0])
		f.free()


## 每位街坊干活时都有自己的营生，不许回到两只手在空气里比划的「busy」；手也得够得着东西
func _trades() -> void:
	var folks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/folks.json"))
	folks = folks.get("folks", folks)
	var jobs := {}
	for sid: String in folks:
		for q: Dictionary in folks[sid]:
			check(Stage3D.FOLK_WORK.has(str(q.id)), "%s 的 %s 没写干活时做什么" % [sid, q.id])
			jobs[str(Stage3D.FOLK_WORK.get(str(q.id), ""))] = str(Stage3D.FOLK_KIND.get(str(q.id), "man"))
	check(not jobs.has("busy"), "街坊不许演 busy")
	for lp: String in jobs:
		var f := Figure.new()
		root.add_child(f)
		var row: Array = Stage3D.FOLK_LOOK[jobs[lp]]
		f.build("folk", str(row[0]), {"model": "folk_" + str(jobs[lp]), "stage": row[0], "height": row[1], "girl": jobs[lp] in ["woman", "aunt", "granny"]})
		f.loop = lp
		var worst := 0.0
		for i in 160:
			f.animate(0.05)
			if i < 30:
				continue
			for n in ["l", "r"]:
				if float(f._pose.get("w_" + n, 0.0)) > 0.95:
					var tip: Vector3 = f._rel(f.j["hand_" + n]) * (f._pose["ik_of_" + n] as Vector3)
					worst = maxf(worst, tip.distance_to(f._pose["ik_at_" + n]))
		check(worst < 0.06, "%s（%s）手离该落的地方差了 %.0f 毫米" % [lp, jobs[lp], worst * 1000.0])
		f.free()
