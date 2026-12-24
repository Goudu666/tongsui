extends RefCounted
## 地方记得他们：两个人一起做过的事，在那个地方留一点痕迹，几十年都在。
##   3 号楼的门框上一年一道身高线；8 路车窗底下刻的「正」字，走的那个人冬天在后窗呵的手印；
##   售票处边上贴着的票根；旱冰场栏杆上拴在一块的两双鞋；商场柱子上的大头贴。
## 记账在服务端（LifeState.traces：哪件事 → 几岁那年一起做过，world.ts 的 worldTrace）。
## stage3d.recall 在换图、换快照、刚一起做完一件事的时候叫 put；账没变就什么都不做。
## 添一处：BUILD 里给那张图加一个函数，用 set3d 的 bx / bc / _label 搭，不带影子、不加灯。

const Kit := preload("res://scripts/world3d/kit3d.gd")
const QING := Color("#2e8b7a")
const MEI := Color("#d9485f")
const PALE := Color("#efe6d2")
const DOOR_FACE := -1.13      ## 3 号楼门框的前脸（street3d：FZ + 0.12）
const BODY := 1.3             ## 3D 里的人比真的高多少（stage3d.FIG_SCALE）
## 几岁多高，米
const TALL := {
	"qing": [[3, 0.96], [6, 1.17], [9, 1.35], [12, 1.51], [15, 1.69], [18, 1.75]],
	"mei": [[3, 0.94], [6, 1.15], [9, 1.33], [12, 1.52], [15, 1.61], [18, 1.63]],
}


## 刚收到的长卷里有搭伴做的事：先记进手上这份账，不等下一份快照。真添了返回 true
static func note(life: Dictionary, entries: Array) -> bool:
	var added := false
	for e: Dictionary in entries:
		var act := str(e.get("act", ""))
		if act == "":
			continue
		if not life.get("traces") is Dictionary:
			life["traces"] = {}
		var ages: Array = life.traces.get(act, [])
		var age := int(e.get("age", 0))
		if ages.is_empty() or int(ages[-1]) != age:
			life.traces[act] = ages + [age]
			added = true
	return added


static func height(role: String, age: int) -> float:
	var t: Array = TALL[role]
	if age <= int(t[0][0]):
		return t[0][1]
	for i in t.size() - 1:
		if age <= int(t[i + 1][0]):
			return lerpf(t[i][1], t[i + 1][1], float(age - int(t[i][0])) / float(int(t[i + 1][0]) - int(t[i][0])))
	return t[-1][1]


static func _ages(life: Dictionary, act: String) -> Array:
	var all: Variant = life.get("traces")
	return all.get(act, []) if all is Dictionary else []


static func _flag(life: Dictionary, names: Array) -> bool:
	for r in ["qing", "mei"]:
		var p: Variant = (life.get("persons", {}) as Dictionary).get(r)
		if p is Dictionary and p.get("flags") is Array:
			for f in names:
				if (p.flags as Array).has(f):
					return true
	return false


static func put(set3d: Node3D, id: String, life: Dictionary, season: String) -> void:
	if set3d == null or not id in ["street", "bus", "cinema", "across"]:
		return
	var left := id == "bus" and season == "winter" and _flag(life, ["left_city", "uni_away"])
	var key := "%s %s" % [life.get("traces"), left]
	if set3d.get_meta("traces", "") == key:
		return
	set3d.set_meta("traces", key)
	var old := set3d.get_node_or_null("traces")
	if old != null:
		set3d.remove_child(old)
		old.queue_free()
	var root := Node3D.new()
	root.name = "traces"
	set3d.add_child(root)
	set3d._begin()
	match id:
		"street":
			_heights(set3d, root, _ages(life, "play_alley") + _ages(life, "chess"))
		"bus":
			_tally(set3d, _ages(life, "bus_round").size())
			if left:
				_hand(set3d, root)
		"cinema":
			_stubs(set3d, _ages(life, "film"))
			if not _ages(life, "skate").is_empty():
				_laces(set3d)
		"across":
			_stickers(set3d, _ages(life, "window_shop"))
	set3d._commit(root, false)


## 门框上的身高：左边一道是他的，右边一道是她的；六岁、十二岁、十八岁那年边上写着数
static func _heights(s: Node3D, root: Node3D, ages: Array) -> void:
	var seen := {}
	for a in ages:
		var age := int(a)
		if age > 18 or seen.has(age):
			continue
		seen[age] = true
		var top := 0.0
		for r: String in ["qing", "mei"]:
			var y := height(r, age) * BODY
			var x := 15.965 if r == "qing" else 16.085
			s.bx("mark", x, x + 0.09, y, y + 0.016, DOOR_FACE, DOOR_FACE + 0.004, QING if r == "qing" else MEI)
			top = maxf(top, y)
		if age % 3 == 0:
			var l: Label3D = s._label(str(age), Vector3(15.905, top, -1.235), 0.0030, PALE)
			s.remove_child(l)
			root.add_child(l)


## 窗底下刻的「正」字：一年一起坐到头再坐回来一趟，添一笔
static func _tally(s: Node3D, n: int) -> void:
	# 一横、一竖、短横、短竖、底下一横：[正中 x, 正中 y, 宽, 高]，以字宽为 1
	var strokes := [[0.0, 0.45, 0.8, 0.11], [0.02, 0.0, 0.11, 0.9], [0.22, 0.05, 0.4, 0.11], [-0.27, -0.18, 0.11, 0.54], [0.0, -0.45, 1.0, 0.11]]
	for i in n:
		var c := Vector3(16.42 + 0.17 * float(i / 5), 0.74, -2.272)
		var k: Array = strokes[i % 5]
		s.bc("mark", c + Vector3(k[0], k[1], 0) * 0.13, Vector3(k[2] * 0.13, k[3] * 0.13, 0.004), 0.0, 0.0, PALE)


## 后窗上起了雾，雾里按了一只手：走的那个人留的。雾是白的，手印里透出外头的颜色
static func _hand(s: Node3D, root: Node3D) -> void:
	for f: Array in [[0.99, 1.52, 0.62], [1.52, 1.86, 0.46], [1.86, 2.12, 0.26]]:   # 底下厚，越往上越薄
		var fog := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.40, float(f[1]) - float(f[0]))
		fog.mesh = q
		fog.position = Vector3(17.30, (float(f[0]) + float(f[1])) * 0.5, -2.34)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.80, 0.86, 0.90, f[2])
		fog.material_override = m
		fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(fog)
	var c := Vector3(17.52, 1.50, -2.325)
	var clear := Color("#55707f")
	for f: Array in [[-0.055, 0.092, 0.095, 0.26], [-0.020, 0.112, 0.115, 0.08], [0.017, 0.112, 0.116, -0.06], [0.052, 0.090, 0.098, -0.22], [-0.092, 0.005, 0.085, 0.85]]:
		Kit.box_into(s._tool("mark"), Vector3(0.026, f[2], 0.003), Transform3D(Basis(Vector3.BACK, f[3]), c + Vector3(f[0], f[1], 0)), clear)
	s.bc("mark", c, Vector3(0.125, 0.115, 0.003), 0.0, 0.0, clear)
	for x: float in [-0.035, 0.03]:   # 顺着淌下来的水道子
		s.bc("mark", c + Vector3(x, -0.15 - x, 0), Vector3(0.008, 0.19, 0.003), 0.0, 0.0, clear)


## 票根：两张两张挨着，贴在售票处边上
static func _stubs(s: Node3D, ages: Array) -> void:
	var cols := [Color("#e8a7a0"), Color("#efe6d2"), Color("#a9c9bd"), Color("#ecc872")]
	for i in ages.size():
		var at := Vector3(11.30 + 0.20 * float(i % 2), 1.95 - 0.105 * float(i / 2), -2.99)
		for k in 2:
			var b := Basis(Vector3.BACK, 0.10 * sin(i * 2.3 + k))
			var p := at + Vector3(0.082 * k, 0.008 * k, 0.002 * k)
			Kit.box_into(s._tool("mark"), Vector3(0.078, 0.070, 0.003), Transform3D(b, p), cols[(int(ages[i]) + k) % cols.size()])
			Kit.box_into(s._tool("mark"), Vector3(0.050, 0.008, 0.004), Transform3D(b, p + Vector3(0, 0.012, 0)), QING if k == 0 else MEI)


## 旱冰场栏杆上挂着的两双鞋，鞋带系成一个结
static func _laces(s: Node3D) -> void:
	var knot := Vector3(22.95, 1.09, -0.86)
	for k in 4:
		var col := QING if k < 2 else MEI
		var foot := knot + Vector3(-0.21 + 0.14 * k, -0.40 - 0.05 * float(k % 2), 0.03)
		s.bc("mark", foot + Vector3(0.0, 0.07, 0), Vector3(0.085, 0.15, 0.09), 0.0, 0.0, col)
		s.bc("mark", foot + Vector3(0.03, -0.02, 0), Vector3(0.15, 0.07, 0.09), 0.0, 0.0, col)
		for w: float in [-0.02, 0.075]:
			s.bc("mark", foot + Vector3(w, -0.075, 0), Vector3(0.045, 0.045, 0.06), 0.0, 0.0, PALE)
		var mid := (knot + foot + Vector3(0, 0.14, 0)) * 0.5
		var d := foot + Vector3(0, 0.14, 0) - knot
		Kit.box_into(s._tool("mark"), Vector3(0.012, d.length(), 0.012), Transform3D(Basis(Vector3.BACK, atan2(-d.x, d.y)), mid), PALE)
	s.bc("mark", knot, Vector3(0.09, 0.05, 0.05), 0.0, 0.0, PALE)


## 大头贴：商场门口那根柱子上，一回一张，两个脑袋挤在一个框里
static func _stickers(s: Node3D, ages: Array) -> void:
	var z := -1.15
	for i in ages.size():
		var b := Basis(Vector3.BACK, 0.09 * sin(i * 1.9))
		var c := Vector3(28.14 + 0.155 * float(i % 2), 2.05 - 0.15 * float(i / 2), z)
		var put_box := func(at: Vector3, size: Vector2, layer: int, col: Color) -> void:
			Kit.box_into(s._tool("mark"), Vector3(size.x, size.y, 0.002), Transform3D(b, c + b * at + Vector3(0, 0, 0.003 * layer)), col)
		put_box.call(Vector3.ZERO, Vector2(0.135, 0.125), 1, Color("#fbf6ea"))
		put_box.call(Vector3(0, 0.004, 0), Vector2(0.117, 0.100), 2, [Color("#f3b6c2"), Color("#a8d8e6"), Color("#f6dc8a"), Color("#bfe0b4")][int(ages[i]) % 4])
		for k in 2:
			var x := -0.026 + 0.052 * k
			put_box.call(Vector3(x, 0.008, 0), Vector2(0.046, 0.050), 3, Color("#2b2a33") if k == 0 else Color("#6a3a30"))
			put_box.call(Vector3(x, 0.000, 0), Vector2(0.034, 0.034), 4, Color("#f4cfae"))
			put_box.call(Vector3(x, -0.034, 0), Vector2(0.046, 0.024), 4, QING if k == 0 else MEI)
