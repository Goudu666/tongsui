extends "res://tests/unit_pursuit.gd"
## 一直做一件事里音乐那几样（music3d.gd）：唱歌、带合唱、写歌、拉二胡，量法和 unit_pursuit.gd 一样；再看两个人隔着球台打球对不对得上
##   godot --headless --path client -s res://tests/unit_pursuit_music.gd -- --say [--stage=teen]

const Stage3D := preload("res://scripts/world3d/stage3d.gd")


func _which() -> Array:
	return Pursuit.Music.ALL


func _rest() -> void:
	_across()
	_beside()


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


## 两个人凑一首：挨着坐。挑头的手点得到 TA 的本子，两颗头不撞到一块儿，各坐各的马扎
func _beside() -> void:
	for stage: String in ["childhood", "teen", "young", "middle", "old"]:
		var a := _build("qing", stage, 1)
		var b := _build("mei", stage, -1)
		var half: float = Stage3D._elbow(a, b)
		a.position = Vector3(-half, 0, 0)
		b.position = Vector3(half, 0, 0)
		for f: Node3D in [a, b]:
			f.loop = "write"
			f.live = "score"
		a.vs = b
		b.vs = a
		var near := {"qing": INF, "mei": INF}
		var heads := INF
		for i in int(2.0 * Pursuit.Music.SONG / DT):
			a.vs_t = i * DT
			b.vs_t = i * DT
			a.animate(DT)
			b.animate(DT)
			if i < 30:
				continue
			heads = minf(heads, _skull(a).distance_to(_skull(b)) / ((float(a._spec.hr) + float(b._spec.hr)) * a.scale.x))
			for q: Array in [[a, b, "ik_at_l"], [b, a, "ik_at_r"]]:
				var pad: Vector3 = (q[1].j.root as Node3D).global_transform * (q[1]._pose.prop_at as Vector3)
				var hand: Vector3 = (q[0].j.root as Node3D).global_transform * (q[0]._pose.get(q[2], Vector3.INF) as Vector3)
				near[q[0].role] = minf(near[q[0].role], hand.distance_to(pad) / a.scale.x)
		if say:
			print("%s 凑一首：青、梅的手离 TA 的本子最近 %.0f、%.0f 毫米，两颗头最近隔 %.2f 个头" % [stage, near.qing * 1000.0, near.mei * 1000.0, heads])
		_need(maxf(near.qing, near.mei) < 0.10, "%s 凑一首：手点不到 TA 的本子，青 %.0f、梅 %.0f 毫米" % [stage, near.qing * 1000.0, near.mei * 1000.0])
		_need(heads > 1.05, "%s 凑一首：两颗头撞上了，隔 %.2f 个头" % [stage, heads])
		_need([a, b].all(func(f: Node3D) -> bool: return f.props.has("own_stool") and (f.props.own_stool as Node3D).visible), "%s 凑一首：没坐下" % stage)
		a.free()
		b.free()


func _skull(f: Node3D) -> Vector3:
	return (f.j.root as Node3D).global_transform * (f._on_head(Vector3.ZERO) as Vector3)
