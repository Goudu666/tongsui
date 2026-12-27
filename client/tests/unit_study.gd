extends "res://tests/unit_pursuit.gd"
## 一直做一件事里念书、画大画那几样（study3d.gd）：踱步背书、黑板讲题、给人讲书、滴定、伏案写、站着画大画，量法和 unit_pursuit.gd 一样；
## 再看转身倒脚的时候踩着的那只脚滑不滑，粉笔头真落在字长到的地方，黑板不跟着人转
##   godot --headless --path client -s res://tests/unit_study.gd -- --say [--stage=teen]


func _which() -> Array:
	return Pursuit.Study.ALL


func _rest() -> void:
	_steps()
	_board()


## 踩在地上的脚：离地不到 4 毫米的时候，一秒里滑了多远（取最坏的一段）
func _steps() -> void:
	for who: String in ["mei_young", "qing_teen", "qing_old"]:
		var f := _build(who.get_slice("_", 0), who.get_slice("_", 1))
		for what: String in ["recite", "chalk", "mural"]:
			_start(f, what)
			var was := {}
			var slid := {"l": 0.0, "r": 0.0}
			var worst := 0.0
			var turned := 0.0
			var yaw: float = f._yaw
			for i in int(50.0 / DT):
				f.animate(DT)
				turned += absf(angle_difference(yaw, f._yaw))
				yaw = f._yaw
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
				if i % 30 == 0:
					slid = {"l": 0.0, "r": 0.0}
			if say:
				print("%s %s：踩着的脚一秒里最多滑 %.0f 毫米，五十秒一共转了 %.0f 度" % [who, what, worst * 1000.0, rad_to_deg(turned)])
			_need(worst < 0.075, "%s %s：踩着的脚滑了 %.0f 毫米" % [who, what, worst * 1000.0])
			_need(turned > 1.2, "%s %s：该转身的没转" % [who, what])
		f.free()


## 粉笔头离板面、离字长到的地方多远；人转来转去，黑板在地上没动
func _board() -> void:
	for who: String in ["mei_young", "qing_middle", "mei_teen"]:
		var f := _build(who.get_slice("_", 0), who.get_slice("_", 1))
		f.skill = 0.6
		_start(f, "chalk")
		var study: RefCounted = f._everyday().pursuit.study
		var home: Vector3 = (f.props.own_slate as Node3D).global_position
		var sum := 0.0
		var n := 0
		var moved := 0.0
		for i in int(40.0 / DT):
			f._everyday().pursuit._plan["chalk"] = [[1e6, 1.0, "dust"]]
			f.animate(DT)
			if i < 40:
				continue
			moved = maxf(moved, home.distance_to((f.props.own_slate as Node3D).global_position))
			var rows: float = study.last_rows
			if study.last_talk > 0.02 or fmod(rows, 1.0) < 0.05 or rows >= 5.0 or study.last_ink > 0.85:
				continue
			var tip: Vector3 = (f.j.root as Node3D).transform * (f._pose.stick_tip as Vector3)
			sum += tip.distance_to(study._on_board(fmod(rows, 1.0), floorf(rows)))
			n += 1
		if say:
			print("%s：写字的时候粉笔头离字平均 %.0f 毫米，黑板挪了 %.1f 毫米" % [who, sum / maxi(n, 1) * 1000.0, moved * 1000.0])
		_need(n > 100 and sum / maxi(n, 1) < 0.030, "%s：粉笔头离写到的地方 %.0f 毫米（%d 帧）" % [who, sum / maxi(n, 1) * 1000.0, n])
		_need(moved < 0.002, "%s：黑板跟着人挪了 %.0f 毫米" % [who, moved * 1000.0])
		f.free()
