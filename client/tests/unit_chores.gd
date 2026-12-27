extends "res://tests/unit_pursuit.gd"
## 做饭、养花（chores3d.gd）：灶台前的三样、花架子前的三样，每样的每出小动作都演一遍；
## 手攥着的地方就是锅把、刀把；刀落下去挨着案板；挪到下一盆花时脚是一步一步倒的，没有滑过去
##   godot --headless --path client -s res://tests/unit_chores.gd -- --say
const Ware := preload("res://scripts/world3d/ware3d.gd")


func _which() -> Array:
	return Pursuit.Chores.ALL


func _rest() -> void:
	_held()
	_steps()


## 手和家什：炒菜的时候左手到锅把、右手到铲子；切菜的时候刀刃最低落到案板上不超过几毫米
func _held() -> void:
	for who: Array in [["qing", "young", 0.9], ["mei", "young", 0.2], ["mei", "childhood", 0.5], ["qing", "old", 0.7]]:
		var f := _build(who[0], who[1])
		f.skill = who[2]
		var H: float = f.height
		var ear := PackedFloat32Array()
		var low := INF
		var deep := INF
		for trial in 1:
			_start(f, "wok")
			for i in int(56.0 / DT):
				f.animate(DT)
				var wok: Node3D = f.props.wok
				if i < 60 or not wok.visible:
					continue
				var hand: Vector3 = f._rel(f.j.hand_l) * (f._pose.ik_of_l as Vector3)
				var rest: Node3D = f.props.own_range.get_node("rest")
				var hold := wok.transform * (Ware.EAR * H)
				if rest.visible and float(f._pose.w_l) > 0.98 and hold.distance_to(f._pose.ik_at_l) < 0.012 * H:      # 去撒盐、接汤汁的时候不算
					ear.append(hand.distance_to(hold))
				if f.props.has("cleaver") and (f.props.cleaver as Node3D).visible:
					var edge: Vector3 = (f.props.cleaver as Node3D).transform * (Vector3(0, -0.085, -Ware.BLADE) * H)
					var board: float = (f.props.own_range as Node3D).position.y + Ware.THICK * H
					var on: bool = absf(edge.x - Ware.BOARD.x * H) < 0.09 * H and absf(edge.z - (f.props.own_range as Node3D).position.z) < 0.05 * H
					if on:
						deep = minf(deep, edge.y - board)
						low = minf(low, absf(edge.y - board))
		ear.sort()
		var miss: float = ear[ear.size() * 95 / 100] * 1000.0 if ear.size() > 200 else INF
		_need(miss < 8.0, "%s %s 炒菜：左手攥着锅把时差到 %.0f 毫米（%d 帧）" % [who[0], who[1], miss, ear.size()])
		_need(low < 0.006 and deep > -0.012, "%s %s 切菜：刀刃离案板最近 %.0f 毫米、最深扎进 %.0f 毫米" % [who[0], who[1], low * 1000.0, -deep * 1000.0])
		if say:
			print("%s %s 炒菜：左手离锅把 %.1f 毫米；刀刃最近 %.1f、最深 %.1f 毫米" % [who[0], who[1], miss, low * 1000.0, deep * 1000.0])
		f.free()


## 养花：从这盆挪到那盆
func _steps() -> void:
	for who: Array in [["qing", "young"], ["mei", "teen"], ["mei", "old"]]:
		var f := _build(who[0], who[1])
		_start(f, "garden")
		var was := {}
		var slid := {"l": 0.0, "r": 0.0}
		var worst := 0.0
		var span := Vector2(INF, -INF)
		for i in int(55.0 / DT):
			f.animate(DT)
			if i < 60:
				continue
			for n: String in ["l", "r"]:
				var at: Vector3 = (f.j["an_" + n] as Node3D).global_position
				if _sole(f, n) < 0.004 and was.has(n):
					slid[n] = float(slid[n]) + Vector2(at.x - was[n].x, at.z - was[n].z).length()
					worst = maxf(worst, slid[n])
				else:
					slid[n] = 0.0
				was[n] = at
				span = Vector2(minf(span.x, at.x), maxf(span.y, at.x))
			if i % 30 == 0:
				slid = {"l": 0.0, "r": 0.0}
		_need(worst < 0.075, "%s %s 养花：踩着的脚一秒滑了 %.0f 毫米" % [who[0], who[1], worst * 1000.0])
		_need(span.y - span.x > 0.25 * f.height, "%s %s 养花：人没跟着花盆挪" % who)
		if say:
			print("%s %s 养花：脚一秒最多滑 %.0f 毫米，左右走开 %.0f 厘米" % [who[0], who[1], worst * 1000.0, (span.y - span.x) * 100.0])
		f.free()
