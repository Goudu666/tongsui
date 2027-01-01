extends SceneTree
## TA 或者一棵树正好站在镜头和自己当中，镜头得自己绕开（walk/follow_cam.gd 的 _clear_view）。
## 每棵路边的树、每条路当中，八个方向各摆一回，四秒以后再看还挡着多少。
##   godot --headless --path client -s res://tests/unit_in_the_way.gd [-- --all]
const Map := preload("res://scripts/walk/map.gd")
const DT := 1.0 / 30.0
var w: Node3D
var bad := 0


func _initialize() -> void:
	w = load("res://scenes/walk.tscn").instantiate()
	w.quiet = true
	w.scouting = false
	root.add_child(w)
	while not w.on:
		await process_frame
	for area: String in Map.LAID if "--all" in OS.get_cmdline_user_args() else ["hepan"]:
		if area != Map.area:
			w.set_process(true)
			await w.travel(area, Map.P[Map.AREAS[area]["点"][0]], 0.0)
		w.set_process(false)
		for who: Node in [w.me, w.ta]:
			who.set_process(false)
		await physics_frame
		await physics_frame
		w.cam.auto = 1.0
		_sum(area + " 树、灯杆", _posts())
		_sum(area + " TA", _ta())
		_hands_off(area)
	quit(1 if bad > 0 else 0)


func _posts() -> Array:
	var out := []
	for q: Array in w.street.posts:
		for k in 8:
			var p: Vector3 = (q[0] - _back(k) * (float(q[1]) + 0.5)) * Vector3(1, 0, 1)
			if _off(p) < 2.0 and Vector2(p.x, -p.z).distance_to(w.city.near(Vector2(p.x, -p.z))) < 0.3:      # 花池子里、墙缝里人站不进去
				out.append(_one(p, k, q, Vector3.INF))
	return out


func _ta() -> Array:
	var out := []
	for r: Array in Map.ROADS:
		if r[0] in Map.points() and r[1] in Map.points():
			var p: Vector3 = Map.to3((Map.P[r[0]] + Map.P[r[1]]) * 0.5)
			for k in 8:
				var ta := p + _back(k) * (1.0 if k % 2 else 1.5)
				out.append(_one(p, k, [ta, 0.3], ta))
	return out


## 人自己正拖着镜头、或者菜单里把自动跟关了：不抢
func _hands_off(area: String) -> void:
	var r: Array = Map.ROADS.filter(func(q: Array) -> bool: return q[0] in Map.points() and q[1] in Map.points())[0]
	var p: Vector3 = Map.to3((Map.P[r[0]] + Map.P[r[1]]) * 0.5)
	for off in 2:
		_stand(p, 0)
		w.cam.auto = float(off)
		for i in 60:
			w.cam.track(w.me, DT, off == 1, p + _back(0) * 1.2)
		if absf(w.cam.yaw) > 0.01:
			bad += 1
			print("✗ %s %s，镜头还是自己转了" % [area, "人正拖着" if off else "关了自动跟"])
	w.cam.auto = 1.0


## 返回 [一开始挡几成, 四秒后挡几成, 最快一秒转多少]；一开始就没挡着的不算
func _one(p: Vector3, k: int, q: Array, ta: Vector3) -> Array:
	_stand(p, k)
	w.cam.posts = []
	for i in 15:
		w.cam.track(w.me, DT)
	var was := _cover(q)
	w.cam.posts = w.street.posts
	var fast := 0.0
	for i in 120:
		w.cam.track(w.me, DT, false, ta)
		fast = maxf(fast, w.cam.turned)
	return [was, _cover(q), fast]


func _stand(p: Vector3, k: int) -> void:
	w.me.position = p
	w.me.fig.position = p
	w.me.pace = 0.0
	w.me.face = wrapf(k * PI / 4.0, -PI, PI)
	w.cam.snap(w.me)
	w.cam.pull = 1.0


func _sum(what: String, all: Array) -> void:
	all = all.filter(func(v: Array) -> bool: return v[0] > 0.5)
	var left := all.filter(func(v: Array) -> bool: return v[1] > 0.3).size()
	var fast: float = all.map(func(v: Array) -> float: return v[2]).max() if not all.is_empty() else 0.0
	var ok := left <= all.size() * 0.08 and fast < 1.5
	bad += int(not ok)
	print("%s %s：挡着的 %d 回，让了四秒还挡三成以上的 %d 回，最快一秒转 %.2f" % ["✓" if ok else "✗", what, all.size(), left, fast])


## 从镜头真站的地方看过去，我这半米宽被盖住几成
func _cover(q: Array) -> float:
	var eye := Vector2(w.cam.position.x, w.cam.position.z)
	var to := Vector2(w.me.fig.position.x, w.me.fig.position.z) - eye
	var far := to.length()
	var v := Vector2(q[0].x, q[0].z) - eye
	var s := v.dot(to / far)
	if far < 1.2 and s < 0.15 and s > -0.7 and absf(v.cross(to / far)) < float(q[1]) + 0.15:
		return 1.0                 # 让树干顶到人后脑勺上了，也是看不见
	if s < 0.15 or s > far - 0.3:
		return 0.0
	var c := v.cross(to / far) * far / s
	var r := float(q[1]) * far / s
	return clampf((minf(c + r, 0.26) - maxf(c - r, -0.26)) / 0.52, 0.0, 1.0)


func _off(p: Vector3) -> float:
	return Map.ROADS.map(func(r: Array) -> float: return Map.off_road(Vector2(p.x, -p.z), r)).min()


static func _back(k: int) -> Vector3:
	return Vector3(-sin(k * PI / 4.0), 0.0, -cos(k * PI / 4.0))
