extends RefCounted
## 替人走路：点一下远处自己走过去、没人连上时陪着走的那个、机器人走一千趟，都用它。
## 给一个地方，它问城（city.gd 的 route）要一条折线，一段一段走；走不动了重新问一遍。

const Map := preload("res://scripts/walk/map.gd")

var city: Node3D
var way := PackedVector2Array()
var goal := Vector2.INF
var stuck := 0                 ## 一共卡住过几回
var _still := 0.0
var _side := 0.0
var _side_way := 1.0


func _init(p_city: Node3D) -> void:
	city = p_city


func busy() -> bool:
	return not way.is_empty()


func stop() -> void:
	way = PackedVector2Array()
	goal = Vector2.INF


## 去 to（图上坐标）。y 高出地面的（房顶上）不绕路，直着走
func set_off(from: Vector3, to: Vector2) -> bool:
	goal = to
	_still = 0.0
	way = PackedVector2Array([to]) if from.y > 1.0 and city.get("deep") != true else city.route(Map.flat(from), to)
	return not way.is_empty()


## 这一帧往哪走：世界里的方向，长短是快慢。near 离终点多近就算到
func steer(w: CharacterBody3D, delta: float, fast := true, near := 0.35) -> Vector2:
	if way.is_empty():
		return Vector2.ZERO
	var me := Map.flat(w.position)
	var last := way.size() == 1
	if me.distance_to(way[0]) < (near if last else 0.45):
		way.remove_at(0)
		if way.is_empty():
			goal = Vector2.INF
			return Vector2.ZERO
	var to := way[0] - me
	var left := to.length()
	for i in range(1, way.size()):
		left += way[i - 1].distance_to(way[i])
	_still = _still + delta if w.pace < 0.3 and w.climbing.is_empty() else 0.0
	if _still > 0.9:
		stuck += 1
		_still = 0.0
		_side = 0.5
		_side_way = -_side_way
		if stuck % 3 == 0 and goal.is_finite():
			set_off(w.position, goal)
			if way.is_empty():
				return Vector2.ZERO
			to = way[0] - me
	var dir := to.normalized()
	if _side > 0.0:
		_side -= delta
		dir = dir.rotated(_side_way * 1.2)
	return Vector2(dir.x, -dir.y) * (1.0 if fast and left > 2.2 else 0.6)
