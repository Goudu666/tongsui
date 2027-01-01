extends "res://tests/unit_pursuit.gd"
## 手艺几级定住也看得出（rank3d.gd，T-VIS-48）：二级、八级各把五样演一遍，手照样够得着、脚照样踩得实；
## 架势真的不一样（生手头低、含着，高手立着；打球反过来，生手直挺挺，高手扎得低），家伙和成品换了档，换来换去不留旧的，画几遍不许涨太多。
##   godot --headless --path client -s res://tests/unit_rank.gd -- --say [--stage=teen]
const Rank := preload("res://scripts/world3d/rank3d.gd")
const ACTS := ["pore", "strum", "draw", "rally", "pen"]
const DESK := {"seat": 0.46, "table": 0.76, "edge": 0.30}


func _initialize() -> void:
	await process_frame
	say = "--say" in OS.get_cmdline_user_args()
	Figure.humans = true
	var only := STAGES
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--stage="):
			only = [s.get_slice("=", 1)]
	_scale()
	for stage: String in only:
		for role: String in ["qing", "mei"]:
			var f := _build(role, stage)
			for what: String in ACTS:
				for lv: float in [0.2, 0.8]:
					f.skill = lv
					_all_of(f, what, "%s_%s %s %d 级" % [stage, role, what, lv * 10])
			_stance(f, "%s_%s" % [stage, role])
			_swap(f, "%s_%s" % [stage, role])
			f.free()
	if bad == 0:
		print("✓ unit_rank：二级、八级手够得着、脚踩得实；架势、家伙、成品定住了也分得出")
	quit(1 if bad else 0)


func ok(yes: bool, what: String) -> void:
	if not yes:
		bad += 1
		printerr("✗ ", what)


func _scale() -> void:
	ok(Rank.raw(0.5) == 0.0 and Rank.sure(0.5) == 0.0 and Rank.tier(0.5) == 1, "没级数的（0.5）得跟从前一模一样")
	ok([0.2, 0.5, 0.8].map(Rank.tier) == [0, 1, 2], "二、五、八级不是三档")
	ok(Rank.raw(0.2) == 1.0 and Rank.sure(0.8) == 1.0, "二级、八级的架势没做足")
	for n in 4:
		var pick := [0.2, 0.5, 0.8].map(func(s: float) -> int: return Rank.subject(s, n, false))
		ok(pick[0] != pick[1] and pick[1] != pick[2], "画板上三档画的是同一张")
	ok(Rank.shown(0.2, 0.0) > 0.3 and Rank.shown(0.5, 0.0) > 0.2, "刚坐下的时候画板上是一张白纸，猜不出高低")


## 演稳了量几十帧：头多高、头比胯往前多少、脚隔多开（身高的几分之几）
func _measure(f: Node3D, what: String, lv: float, place := {}) -> Dictionary:
	f.place = place
	f.skill = lv
	f._t = 5.0      # 两档从同一刻量起：身子隔一阵自己晃一下，一档赶上一档没赶上，比的就不是架势了
	_start(f, what)
	f._everyday().pursuit._plan[what] = [[f.loop_t + 20.0, 1.0, Pursuit.DECK[what].keys()[0]]]
	var sum := {"high": 0.0, "fore": 0.0, "wide": 0.0}
	for i in 150:
		f.animate(DT)
		if i >= 60:
			var head: Vector3 = f._rel(f.j.head).origin
			var hips: Vector3 = f._rel(f.j.hips).origin
			sum.high += head.y / f.height / 90.0
			sum.fore += (head.z - hips.z) / f.height / 90.0
			sum.wide += (f._rel(f.j.ft_l).origin * Vector3(1, 0, 1)).distance_to(f._rel(f.j.ft_r).origin * Vector3(1, 0, 1)) / f.height / 90.0
	f.place = {}
	return sum


func _stance(f: Node3D, label: String) -> void:
	for what: String in ACTS:
		var place := DESK if what == "pen" else {}
		var a := _measure(f, what, 0.2, place)
		var b := _measure(f, what, 0.8, place)
		if say:
			print("%s %s 头高 %.3f → %.3f，探头 %.3f → %.3f，两脚 %.3f → %.3f" % [label, what, a.high, b.high, a.fore, b.fore, a.wide, b.wide])
		if what == "rally":
			ok(a.high - b.high > 0.015, "%s 打球：高手没比生手扎得低（头 %.3f 对 %.3f）" % [label, a.high, b.high])
			ok(b.wide - a.wide > 0.04, "%s 打球：高手没比生手站得开（%.3f 对 %.3f）" % [label, a.wide, b.wide])
		else:
			# 头抬高多少、收回来多少，加起来算（够远处的东西时身子会往前探，单看一样不准）
			ok(b.high - a.high > 0.0 and (b.high - a.high) + (a.fore - b.fore) > 0.025, "%s %s：高手和生手身子差不多（头高 %.3f 对 %.3f，探头 %.3f 对 %.3f）" % [label, what, a.high, b.high, a.fore, b.fore])


## 换了档，手里的家伙真换；换回来不留旧的；一件东西画几遍不许比一般那档多太多
func _swap(f: Node3D, label: String) -> void:
	var root_n: Node3D = f.j.root
	for q: Array in [["guitar", 4], ["book", 6], ["paddle", 4], ["palette", 4], ["brush", 3], ["pad", 4], ["pen", 3]]:
		var kind: String = q[0]
		var seen := []
		for lv: float in [0.2, 0.5, 0.8, 0.2]:
			f.skill = lv
			f._need(kind)
			var n: Node3D = f.props[kind]
			ok(int(n.get_meta("tier")) == Rank.tier(lv), "%s %s：%d 级拿的还是上一档的" % [label, kind, lv * 10])
			seen.append(_paint(n))
			if lv != 0.5:
				ok(n.find_children("*", "MeshInstance3D", true, false).size() <= int(q[1]), "%s %s：%d 级要画 %d 遍，没焊在一块" % [label, kind, lv * 10, n.find_children("*", "MeshInstance3D", true, false).size()])
		ok(seen[0] != seen[1] and seen[1] != seen[2] and seen[0] != seen[2] and seen[0] == seen[3], "%s %s：三档长得一样" % [label, kind])
		ok(root_n.get_children().filter(func(c: Node) -> bool: return String(c.name).begins_with(kind) and not c in f.props.values() and String(c.name).trim_prefix(kind).is_valid_int()).is_empty(), "%s %s：换下来的旧家伙没扔" % [label, kind])


## 一件东西的长相：多大、几个顶点
func _paint(n: Node3D) -> String:
	var out := ""
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		out += "%d/%s " % [(m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), m.get_aabb().size.snappedf(0.001)]
	return out
