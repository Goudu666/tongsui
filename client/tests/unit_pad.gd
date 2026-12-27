extends "res://tests/unit_pursuit.gd"
## 踩跳舞毯（pad3d.gd）：点上那一刻脚真落在该踩的那格里，踩着的脚不打滑，两只脚不踩一块儿；亮的那格就是踩着的那格。
## 每句编得对：挨着的两拍不踩同一格，头尾接得上。顺便查每种做法认的动作都真有
##   godot --headless --path client -s res://tests/unit_pad.gd -- --say
const Toys := preload("res://scripts/world3d/toys3d.gd")


func _which() -> Array:
	return Pursuit.Pad.ALL


func _rest() -> void:
	var D := Figure.Daily
	for table: Dictionary in [D.WAYS, D.WAYS_OWN]:
		for k: String in table:
			_need(table[k] == "" or table[k] in D.ALL, "做法 %s 要演 %s，daily3d.gd 的 ALL 里没有" % [k, table[k]])
	_need(D.live_for("dn_pad", "dance", "") == "pad" and D.live_for("dn_radio", "dance", "") == "dance" and D.live_for("", "", "jog") == "jog", "做法认错了动作")
	for line: String in Pursuit.Pad.PHRASES:
		_need(line.length() == 8 and line[0] in "lj" and line[-1] == "r", "「%s」头尾接不上下一句" % line)
		for i in 7:
			_need(line[i] != line[i + 1], "「%s」第 %d 拍两只脚抢一格" % [line, i + 2])
	for role: String in ["qing", "mei"]:
		for stage: String in STAGES:
			_steps(role, stage, 0.9 if role == "qing" else 0.2)


func _steps(role: String, stage: String, skill: float) -> void:
	var f := _build(role, stage)
	f.skill = skill
	f.loop = "exercise"
	f.live = "pad"
	f.loop_t = 0.0
	var off := []
	var slip := []
	var near := INF
	var was := {}
	var dark := 0
	for i in int(50.0 / DT):
		f.animate(DT)
		var pad: RefCounted = f._everyday().pursuit.pad
		if i < 40 or pad.last.is_empty():
			continue
		var at := {}
		for row: Array in pad.last.feet:
			var sg: float = row[0]
			var ankle: Vector3 = (f._rel(f.j["an_" + ("l" if sg > 0.0 else "r")]) as Transform3D).origin
			at[sg] = Vector2(ankle.x, ankle.z)
			var c: float = fposmod(float(pad.last.beat), 1.0)
			if pad.last.ground[sg] and c > 0.16 and c < 0.36:
				off.append(at[sg].distance_to(Vector2(row[1].x, row[1].z)) * 1000.0)
				if was.has(sg):
					slip.append(at[sg].distance_to(was[sg]) / DT * 1000.0)
				var cell: String = pad._at(floori(pad.last.beat), sg)
				if float((pad.last.lit as Dictionary).get(cell, 0.0)) < 0.25:
					dark += 1
		near = minf(near, at[1.0].distance_to(at[-1.0]) * 1000.0)
		was = at
	off.sort()
	slip.sort()
	var name := "%s %s" % [stage, role]
	var a: float = off[int(off.size() * 0.95)]
	var b: float = slip[int(slip.size() * 0.95)]
	if say:
		print("%s：脚离格子正中 %.0f 毫米，踩着的脚一秒滑 %.0f，两只脚最近隔 %.0f" % [name, a, b, near])
	_need(a < Toys.PANEL * f.height * 0.5 * 1000.0 * 0.6, "%s：脚离该踩的那格正中 %.0f 毫米" % [name, a])
	_need(b < 90.0, "%s：踩着的脚一秒滑 %.0f 毫米" % [name, b])
	_need(near > 60.0, "%s：两只脚踩到一块儿，只隔 %.0f 毫米" % [name, near])
	_need(dark == 0, "%s：踩着的格子没亮，%d 帧" % [name, dark])
	f.free()
