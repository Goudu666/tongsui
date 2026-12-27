extends "res://tests/unit_pursuit.gd"
## 一直做一件事里音乐那几样（music3d.gd）：唱歌、带合唱、写歌、拉二胡，量法和 unit_pursuit.gd 一样；再看两个人隔着球台打球对不对得上
##   godot --headless --path client -s res://tests/unit_pursuit_music.gd -- --say [--stage=teen]


func _which() -> Array:
	return Pursuit.Music.ALL


func _rest() -> void:
	_across()


## 两个人对打：球碰到谁的拍子，那会儿就在谁的拍面跟前；球不钻台子
func _across() -> void:
	for stage: String in ["childhood", "young", "old"]:
		var a := _build("qing", stage, 1)
		var b := _build("mei", stage, -1)
		a.position = Vector3(-1.3, 0, 0)
		b.position = Vector3(1.3, 0, 0)
		for f: Node3D in [a, b]:
			f.loop = "kick"
			f.live = "rally"
		a.vs = b
		b.vs = a
		var near := {"a": INF, "b": INF}
		var low := INF
		for i in 360:
			a.vs_t = i * DT
			b.vs_t = i * DT
			a.animate(DT)
			b.animate(DT)
			if i < 90:
				continue
			var ball: Vector3 = (a.j.root as Node3D).global_transform * (a._pose.pen_at as Vector3)
			for k: String in near:
				var f: Node3D = a if k == "a" else b
				near[k] = minf(near[k], ball.distance_to((f.props.paddle as Node3D).global_position))
			low = minf(low, ball.y)
		for k: String in near:
			_need(near[k] < 0.26, "%s 对打：球离 %s 的拍子最近还有 %.0f 毫米" % [stage, "左边" if k == "a" else "右边", near[k] * 1000.0])
		_need(low > 0.30 * a.height, "%s 对打：球掉到台子底下 %.2f 米" % [stage, low])
		if say:
			print("%s 对打：球离两只拍子最近 %.0f、%.0f 毫米，最低 %.2f 米" % [stage, near.a * 1000.0, near.b * 1000.0, low])
		a.free()
		b.free()
