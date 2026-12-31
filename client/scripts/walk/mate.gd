extends RefCounted
## 没人连上的时候陪着走的那个 TA：平常自己东逛西逛，喊一声就跑过来，牵着就跟着走，也能换 TA 领着去个地方。
## 只在自己这台手机上，连上真人就收工。

const Map := preload("res://scripts/walk/map.gd")
const Pilot := preload("res://scripts/walk/pilot.gd")
const Walker := preload("res://scripts/walk/walker.gd")

var mode := "wander"          ## wander 自己逛 / come 过来 / stay 在跟前待着 / lead 领着走 / after 跟着翻
var pilot: RefCounted
var _wait := 1.0
var _ask := 0.0
var _climb := []
var _rng := RandomNumberGenerator.new()


func _init(city: Node3D, seed_ := 7) -> void:
	pilot = Pilot.new(city)
	_rng.seed = seed_


func called() -> void:
	if mode != "lead":
		mode = "come"
		_wait = 0.0
		_ask = 0.7
		pilot.stop()


func lead(on: bool) -> void:
	mode = "lead" if on else "stay"
	_wait = 0.4 if on else 40.0
	pilot.stop()


## 我刚翻过去：离得不远就跟着翻
func after(c: Dictionary, fwd: bool, ta: CharacterBody3D) -> void:
	var from := Walker.spot(c.a if fwd else c.b)
	if ta.position.distance_to(from) < 9.0 and ta.stage in c.ages:
		mode = "after"
		_climb = [c, fwd]
		_wait = 0.9
		pilot.way = PackedVector2Array([Map.flat(from)])


## 返回这一帧往哪走
func tick(me: CharacterBody3D, ta: CharacterBody3D, delta: float) -> Vector2:
	_wait -= delta
	var gap: float = Vector2(me.position.x - ta.position.x, me.position.z - ta.position.z).length()
	var level := absf(me.position.y - ta.position.y) < 1.0
	match mode:
		"after":
			if _wait > 0.0:
				return Vector2.ZERO
			var go: Vector2 = pilot.steer(ta, delta, true, 0.5)
			if not pilot.busy():
				ta.start_climb(_climb[0], _climb[1])
				mode = "stay"
				_wait = 40.0
			return go
		"come", "stay":
			if mode == "stay" and _wait < 0.0:
				mode = "wander"
				_wait = 0.0
			if gap < (1.5 if mode == "come" else 4.5) or not level:
				if mode == "come" and (gap < 1.5 or not pilot.busy()):
					mode = "stay"
					_wait = 40.0
				pilot.stop()
				_look(ta, me, delta)
				return Vector2.ZERO
			_ask -= delta
			if _ask <= 0.0 or not pilot.busy():
				_ask = 0.6
				pilot.set_off(ta.position, Map.flat(me.position))
			return pilot.steer(ta, delta, true, 1.2)
		_:
			if pilot.busy():
				_wait = _rng.randf_range(2.0, 5.0)
				return pilot.steer(ta, delta, false)
			if _wait > 0.0:
				return Vector2.ZERO
			var spots: Array = Map.plan["停得住人的"].values()
			var s: Array = spots[_rng.randi() % spots.size()]
			if ta.position.y < 1.0 and s[1] != 32:       # 楼顶那一处走不过去
				pilot.set_off(ta.position, Vector2(s[0], s[1]))
			_wait = 2.0
			return Vector2.ZERO


static func _look(who: CharacterBody3D, at: CharacterBody3D, delta: float) -> void:
	var to := at.position - who.position
	if Vector2(to.x, to.z).length() > 0.3:
		who.face = rotate_toward(who.face, atan2(to.x, to.z), delta * 5.0)
