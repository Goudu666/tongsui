extends SceneTree
## 全 3D 那片街（docs/TOWN3D.md）：四季都搭得起来、灯不超八盏、路走得通、镜头不进墙、街坊各就各位。
##   godot --headless --path client -s res://tests/unit_town.gd

const Town := preload("res://scripts/town3d/town3d.gd")
const Folk := preload("res://scripts/town3d/town_folk.gd")
const Air := preload("res://scripts/town3d/town_air3d.gd")
const TRIS := 1300000                   ## 一块一共多少面（不是一屏）
const CLEAR := 1.8                      ## 摆了东西以后，路上至少留这么宽的一条道

var failed := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		print("✗ ", what)


## 街坊站的地方：在这一块里，两位不叠着，不站在墙里、家具里
func _folk(id: String) -> void:
	var town := Town.new()
	town.area = id
	root.add_child(town)
	town.build_town("summer")
	var all := Folk.who(id)
	check(not all.is_empty(), "%s 一位街坊也没有" % id)
	for i in all.size():
		var p := Vector2(all[i][3][0], all[i][3][1])
		check((Town.plan(id)["框"] as Rect2).grow(2.0).has_point(p), "%s 第 %d 位站到块外头去了" % [id, i])
		for q: Array in all.slice(i + 1):
			check(p.distance_to(Vector2(q[3][0], q[3][1])) > 0.6, "%s 第 %d 位和别人叠着" % [id, i])
		for one: Dictionary in town.P0["楼"]:      # 掏空了的铺子里头能站人
			if not town.hollow().has(one["名"]) and str(one["名"]) != "茶社":
				var box := PackedVector2Array((one["外框"] as Array).map(func(q: Array) -> Vector2: return Vector2(q[0], q[1])))
				check(not Geometry2D.is_point_in_polygon(p, box), "%s 第 %d 位站到%s里头去了" % [id, i, one["名"]])
	town.free()


## 这一串脚本共用一个命名空间：后一份的函数和前一份同名，前一份会被悄悄顶掉。只有底子里留着给人改的、或者喊了 super 的才许同名
func _names() -> void:
	var base := ["town_kit.gd", "town_house.gd", "town_base.gd", "town_year.gd", "town_bits.gd"]
	var find := RegEx.create_from_string("(?m)^(?:static )?func (\\w+)")
	var seen := {}
	var one: Script = Town
	while one.resource_path.contains("/town3d/"):
		var file := one.resource_path.get_file()
		for m: RegExMatch in find.search_all(one.source_code):
			var n := m.get_string(1)
			if seen.has(n) and not file in base and not ("super.%s(" % n) in (seen[n] as Script).source_code:
				check(false, "%s 和 %s 都有 %s()，前一份被顶掉了" % [(seen[n] as Script).resource_path.get_file(), file, n])
			seen[n] = one
		one = one.get_base_script()


## 按年代换街景：不是这一套的一样不搭，后头的随机数也不跟着挪；没写的那套用九十年代的
func _era() -> void:
	var town := Town.new()
	var made := [0]
	var some := func() -> void:
		made[0] += 1
		town._deco.randf()
	town._deco.seed = 7
	var want := town._deco.state
	town.era_only(["now"], some)
	check(made[0] == 0, "九十年代的街上搭出了现在才有的东西")
	town.era = "now"
	town.era_only(["now"], some)
	check(made[0] == 1 and town._deco.state == want, "换了一套街景，后头的东西跟着挪了")
	check(town.pick({"old": 1, "now": 2}) == 2 and town.pick({"old": 1, "mil": 3}) == 1, "没写的那套该用九十年代的")
	town.free()


func _initialize() -> void:
	await process_frame
	_names()
	_era()
	for id: String in Town.MINE:
		_area(id)

	var crowd := Folk.new()
	root.add_child(crowd)
	crowd.settle("winter")
	check(crowd.people.size() == Folk.WHO.size(), "街坊没到齐")
	for id: String in Town.MINE:
		_folk(id)
	var near: Node3D = crowd.people[0]
	crowd.walk_to(0.1, near.position)
	check(near.visible, "走到跟前，人该在")
	crowd.walk_to(0.1, near.position, near.position + Vector3(0.5, 1.7, 0))
	check(not near.visible, "贴着镜头的人该先收起来")
	crowd.walk_to(0.1, near.position + Vector3(Folk.GONE + 5.0, 0, 0))
	check(not near.visible, "离远了就不画")

	var air := Air.new()
	root.add_child(air)
	for m in [420, 720, 1080, 1320]:
		for w: String in ["", "rain"]:
			air.clock(float(m), w)
			check(air.lamp_on >= 0.0 and air.lamp_on <= 1.0, "%d 分灯开了 %f" % [m, air.lamp_on])
			air.follow(Vector3(3, 0, -25), 1.0)
	# 脸背着太阳，镜头这边补一盏灯：脸上的光还得是肤色，不能成了一张红脸；暗面也得比亮面暗
	for m in range(400, 1100, 50):
		for w: String in ["", "rain", "snow"]:
			air.clock(float(m), w, w == "snow")
			var dark: Color = air.env.ambient_light_color
			var got := []
			for k: Array in [[0, -1], [1, -1], [1, 2]]:
				var c := Vector3(dark.r, dark.g, dark.b) + Vector3(air.sun.light_color.r, air.sun.light_color.g, air.sun.light_color.b) * (air.skin[k[0]] as Vector3)
				if k[1] >= 0:
					c += Vector3(air.fill.light_color.r, air.fill.light_color.g, air.fill.light_color.b) * Air.FILL * (air.skin[k[1]] as Vector3)
				got.append(c)
			for i in [1, 2]:
				var c: Vector3 = got[i]
				check(c.x <= 1.06 and c.y / c.x > 0.68, "%d 分%s %s的脸太红：%s" % [m, w, ["", "暗面", "补着光"][i], c])
			check((got[1] as Vector3).x < (got[0] as Vector3).x - 0.08, "%d 分%s 脸上亮面暗面分不开" % [m, w])
	check(air.vp.use_occlusion_culling, "挡视线的盒子没开")
	air.free()
	crowd.free()
	if failed == 0:
		print("✓ 全 3D 的街：四季都在，路走得通，镜头不进墙，灯不超八盏")
	quit(1 if failed else 0)


func _taken(town: Node3D, p: Vector3) -> bool:
	for s: Array in town.solids:
		var v: Vector3 = Basis(Vector3.UP, s[2]).inverse() * (p - (s[0] as Vector3))
		if absf(v.x) < (s[1] as Vector2).x and absf(v.z) < (s[1] as Vector2).y:
			return true
	return false


## 一块里头；回这一块搭了多少面
func _area(id: String, era := "old") -> int:
	var plan := Town.plan(id)
	for n: String in Town.MINE[id]:
		check((plan["楼"] as Array).any(func(b: Dictionary) -> bool: return b["名"] == n), "细搭的「%s」在总平面图里找不到" % n)
	var town := Town.new()
	town.area = id
	town.era = era
	root.add_child(town)
	town.build_town("summer")
	check(town.tris > 200000 and town.tris < TRIS, "整片街 %d 面，该在二十万到 %d 之间" % [town.tris, TRIS])
	for m: MeshInstance3D in town.find_children("*", "MeshInstance3D", true, false):
		var b := m.global_transform * m.get_aabb()
		check(b.position.is_finite() and b.size.is_finite(), "%s 的盒子不是数" % m.name)
	var kinds := {}      # 一块地、一档远近只该有一件：料都并在一份料单里（town_kit._page），各画各的就又几百次绘制了
	for m: MeshInstance3D in town.find_children("book_*", "MeshInstance3D", true, false):
		kinds[m.material_override] = true
	check(kinds.size() == 1, "料单该是一份材质，现在 %d 份" % kinds.size())
	check(town._leaves.size() <= 64, "料单上 %d 样料，着色器只留了六十四格" % town._leaves.size())
	for s: String in ["spring", "autumn", "winter", "summer"]:
		town.set_season(s)
	town.light_up(1.0)
	var spots: Array = (plan["场景"] as Array).filter(func(q: Dictionary) -> bool: return q["id"] == id)[0]["点"]
	for k: String in spots:
		var me := Town.pt(plan["点"][k])
		town.near_lamps(me)
		var on := town.lamps.filter(func(l: Array) -> bool: return (l[0] as Node3D).visible).size()
		check(on <= 8, "%s 点着 %d 盏灯，一样东西最多吃八盏" % [k, on])

	# 路走得通：顺着路每半米横着量一遍，得有一条够宽的空道
	for r: Dictionary in plan["路"]:
		if not r["块"] is String or r["块"] != id:
			continue
		var a := Town.pt(plan["点"][r["从"]])
		var c := Town.pt(plan["点"][r["到"]])
		var way := (c - a).normalized()
		var left := Vector3(way.z, 0, -way.x)
		for i in int(a.distance_to(c) * 2.0) + 1:
			var at := a + way * i * 0.5
			var run := 0.0
			var best := 0.0
			var half := float(r["宽"]) * 0.5
			var q := -half
			while q <= half:
				run = run + 0.1 if not _taken(town, at + left * q) else 0.0
				best = maxf(best, run)
				q += 0.1
			if id == "yangfang" and at.distance_to(Town.pt([-45.0, -55.4])) < 2.6:      # 喷水池坐在正中，两边的圆场各有两米多，绕着走
				continue
			check(best >= CLEAR, "%s 从%s走出 %.1f 米的地方只剩 %.1f 米宽" % [r["名"], r["从"], i * 0.5, best])

	# 镜头：站在哪、朝哪看，退到的那一点都不在比它高的墙里
	for k: String in spots:
		var me := Town.pt(plan["点"][k])
		for d in 16:
			var dir := Vector3(sin(TAU * d / 16.0), 0, cos(TAU * d / 16.0))
			var back := town.room_for(me, dir, 4.4, 1.75)
			check(back >= 0.5 and back <= 4.4, "%s 朝 %d 退了 %.2f 米" % [k, d, back])
			var eye := me + dir * back
			for q: Array in town._blocks2d:
				if float(q[1]) > 1.75 and back > 0.51:
					check(not Geometry2D.is_point_in_polygon(Vector2(eye.x, eye.z), q[0]), "%s 朝 %d 的镜头进了墙" % [k, d])
	var tris: int = town.tris
	town.free()
	return tris
