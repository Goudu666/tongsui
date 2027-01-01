extends SceneTree
## 跟在身后的镜头不钻进坡顶（walk/follow_cam.gd、city.gd 的 EAVES）：贴着每条路的边走一遍，身后没地方时镜头会抬高，抬上去也得在瓦外头。
##   godot --headless --path client -s res://tests/unit_eaves.gd
const Map := preload("res://scripts/walk/map.gd")
const DT := 0.05


func _initialize() -> void:
	var w: Node3D = load("res://scenes/walk.tscn").instantiate()
	w.quiet = true
	w.scouting = false
	root.add_child(w)
	while not w.on:
		await process_frame
	w.set_process(false)
	w.me.set_process(false)
	await physics_frame
	await physics_frame
	var roofs: Array = w.street.roofs.map(func(q: Array) -> Array: return [(q[0] as Transform3D).affine_inverse(), q[1]])
	var n := 0
	var lifted := 0
	var inside := 0
	for r: Array in Map.ROADS:
		if not (r[0] in Map.points() and r[1] in Map.points()):
			continue
		for dir in 2:
			var a: Vector2 = Map.P[r[dir]]
			var b: Vector2 = Map.P[r[1 - dir]]
			var way := (b - a).normalized()
			var side := Vector2(way.y, -way.x) * (float(r[2]) * 0.5 - 0.35)
			w.me.face = atan2(way.x, -way.y)
			w.me.pace = 2.2
			_stand(w, a + side)
			w.cam.snap(w.me)
			var steps := int(a.distance_to(b) / 2.2 / DT)
			for i in steps:
				_stand(w, a.lerp(b, float(i) / steps) + side)
				w.cam.track(w.me, DT)
				n += 1
				lifted += int(w.cam._lift > 0.5)
				inside += int(roofs.any(func(q: Array) -> bool: return _in(q[0] * w.cam.position, q[1])))
	var ok := inside == 0 and lifted > 100 and roofs.size() > 5
	print("%s 镜头贴着路边走了 %d 步，抬高 %d 步，钻进房顶 %d 步（坡顶 %d 座）" % ["✓" if ok else "✗", n, lifted, inside, roofs.size()])
	quit(0 if ok else 1)


func _stand(w: Node3D, p: Vector2) -> void:
	w.me.position = Map.to3(p)
	w.me.fig.position = w.me.position


## v：脊两头、两道檐，street.gd 的 pitched
func _in(p: Vector3, v: Array) -> bool:
	return absf(p.x) < v[1].x and absf(p.z) < v[3].z and p.y > v[2].y and p.y < lerpf(v[0].y, v[2].y, absf(p.z) / v[3].z) + 0.05
