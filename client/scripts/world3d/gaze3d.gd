extends RefCounted
## 四面走的时候头往哪看。横版里脸总往镜头那边偏一点（各处的 face_dir * 0.2、0.42），那是给固定镜头看的；
## 镜头跟在身后以后，头只该看三样：要去的方向、说话的那个人、街上的动静。
## 先后照真人：眼睛先到，头跟上，差得多了胸口才带过去一点。走弯路时头比身子早零点三秒左右（出处和数在 docs/MOTION.md「四面走」）。
## 谁用谁 new 一个，摆完姿势喊 apply。别处要他看哪儿，写 see（世界坐标），不看了写回 Vector3.INF。

const Muscles := preload("res://scripts/world3d/muscles3d.gd")
const EARLY := 0.28            ## 转弯的时候头早身子多少秒
const SIDE := 1.30             ## 头颈胸一共最多扭多少
const NEAR := 5.0              ## 离多近才算「旁边有个人」（米）
const HEAD := [0.12, 0.86]     ## 偏不到这么多光转眼珠；多出来的头转几成
const CHEST := [0.62, 0.42]    ## 偏过这么多胸口才跟；多出来的跟几成

var see := Vector3.INF         ## 有话要说、有东西要看：看这一点。谁设的谁收
var sights: Array = []         ## 这条街上值得看一眼的几处（世界坐标），有就挑近的看
var aim := NAN                 ## 摇杆想去哪（弧度）。不给也行，就照身子转得多快来猜
var at_mate := 0.0             ## 这会儿看着对方没有，0 到 1（笑一笑用）
var bound := false             ## 给街坊用的（aware3d.gd）：没叫他看就不管，叫了就连低着的头一块儿抬起来
var rate := 0.0                ## 身子转得多快（弧度每秒，往左为正）

var _f: Node3D
var _rng := RandomNumberGenerator.new()
var _was := NAN
var _mean := Vector2.ZERO      ## 姿势里原来就带着的那点偏，慢慢量出来减掉，只留活动的那一层
var _at := Vector2.ZERO        ## 头这会儿往哪偏：左为正、低头为正
var _v := Vector2.ZERO
var _on := 0.0
var _pick := Vector3.ZERO      ## 张望的那一眼：x 左右、y 高低、z 是不是看对方
var _spot := Vector3.INF
var _left := 0.0


func _init(f: Node3D) -> void:
	_f = f
	_rng.seed = hash(str(f.role) + str(f.stage)) + f.get_instance_id()


## body 身子这会儿真朝哪，face 该朝哪（站着转身时身子要等一会儿才跟上，头先过去）
func apply(p: Dictionary, body: float, face: float, dt: float) -> void:
	if dt > 0.0:
		rate = lerpf(rate, clampf(angle_difference(_was, face) / dt, -9.0, 9.0) if is_finite(_was) else 0.0, 1.0 - exp(-dt * 11.0))
	_was = face
	var has := Vector2.ZERO
	for n: String in ["hips", "spine", "chest", "neck", "head"]:
		has.y += (p.get(n, Vector3.ZERO) as Vector3).x
		has.x += (p.get(n, Vector3.ZERO) as Vector3).y
	_mean = _mean.lerp(has, 1.0 - exp(-dt / 0.35))
	var want: Variant = _goal(body, angle_difference(body, face), dt)
	_on = move_toward(_on, 0.0 if want == null else 1.0, dt * 4.0)
	var to: Vector2 = Vector2.ZERO if want == null else want
	to.x = clampf(to.x, -SIDE, SIDE)
	to.y = clampf(to.y, -0.34, 0.34)
	var om := 7.0 if _f.stage == "old" else 10.0
	var n := maxi(1, ceili(dt / 0.02))
	for i in n:
		_v += ((to - _at) * om * om - _v * 2.0 * 0.92 * om) * (dt / n)
		_at += _v * (dt / n)
	if _on <= 0.0:
		return
	var turn := signf(_at.x) * maxf(absf(_at.x) - HEAD[0], 0.0) * HEAD[1]
	var chest := signf(_at.x) * maxf(absf(_at.x) - CHEST[0], 0.0) * CHEST[1]
	var k := smoothstep(0.0, 1.0, _on)
	_add(p, "chest", Vector3(0.0, chest * k, 0.0))
	var rest := (turn - chest - _mean.x) * k
	var nod := (_at.y * 0.7 - (_mean.y if bound else 0.0)) * k      # 正弯着腰干活：先把低着的那些抵掉，脸才抬得起来
	nod = clampf(nod, -0.95, 0.5)
	_add(p, "neck", Vector3(nod * 0.5, rest * 0.5, -rest * 0.05))
	_add(p, "head", Vector3(nod * 0.5, rest * 0.5, 0.0))
	var eye := Vector2(clampf((to.x - turn) / Muscles.EYE_YAW, -1.0, 1.0), clampf(-(to.y - _at.y * 0.7) * 2.0, -0.6, 0.6))
	p.look = (p.get("look", Vector2.ZERO) as Vector2).lerp(eye, k)
	var close := _on if want != null and _pick.z > 0.5 else 0.0
	at_mate = move_toward(at_mate, close, dt * 2.5)
	p.smile = float(p.get("smile", 0.0)) + 0.28 * at_mate * clampf(1.0 + float(_f.felt) * 1.2, 0.0, 1.0)


func _add(p: Dictionary, key: String, v: Vector3) -> void:
	p[key] = (p.get(key, Vector3.ZERO) as Vector3) + v


## 那一点在我的哪边、多高；在背后太多就够不着了
func _toward(at: Vector3, face: float) -> Vector2:
	var eye: Vector3 = _f.global_position + Vector3.UP * float(_f.height) * _f.scale.x * 0.92
	var d := at - eye
	return Vector2(angle_difference(face, atan2(d.x, d.z)), -atan2(d.y, maxf(Vector2(d.x, d.z).length(), 0.3)))


func _mate_face() -> Vector3:
	var at: Vector3 = _f.mate
	if not at.is_finite() or Vector2(at.x - _f.position.x, at.z - _f.position.z).length() > NEAR:
		return Vector3.INF
	var who: Node3D = _f.partner
	var tall := float(who.height) * who.scale.x if is_instance_valid(who) else 1.9
	return at + Vector3.UP * tall * 0.92


## 往哪看：null 是这会儿不归我管（手上有活、演着一出）
func _goal(face: float, off: float, dt: float) -> Variant:
	if see.is_finite():
		_pick.z = 0.0
		return _toward(see, face)
	if bound:
		return null
	var mate := _mate_face()
	if _f.asleep:
		return null
	if _f.walking:
		return _ahead(face, off, dt, mate)
	if _f.loop == "talk" or _f.duet != "" or _f.emote == "wave":
		_pick.z = 0.0
		return _toward(mate, face) if mate.is_finite() else null
	if _f.emote != "" or not _f.loop in ["", "sit", "gaze"]:
		return null
	return _around(face, off, dt, mate)


## 走着：头先朝要拐过去的那边；路是直的，隔几秒往旁边瞟一眼，旁边有人就看看他
func _ahead(face: float, off: float, dt: float, mate: Vector3) -> Vector2:
	var lead := clampf(rate * EARLY + off * 0.5, -0.75, 0.75)
	if is_finite(aim):
		var gap := angle_difference(face, aim)
		lead = clampf(gap if absf(gap) > absf(lead) else lead, -0.75, 0.75)
	_left -= dt
	if absf(lead) > 0.10:
		_left = maxf(_left, 1.2)
		_pick = Vector3.ZERO
		return Vector2(lead, 0.0)
	if _left <= 0.0:
		if _pick != Vector3.ZERO:
			_pick = Vector3.ZERO
			_left = _rng.randf_range(2.6, 6.0)
		else:
			_left = _rng.randf_range(0.8, 1.6)
			if not _spy(face, mate, 0.6, 1.9):
				_pick = Vector3((1.0 if _rng.randf() < 0.5 else -1.0) * _rng.randf_range(0.35, 0.75), _rng.randf_range(-0.12, 0.03), 0.0)
	return _looking(face, mate) * (0.55 if _f._runs else 1.0) + Vector2(lead, 0.0)


## 站着：看一处，停一停，换一处。旁边有人就多看他；刚站住那一下先看着前头
func _around(face: float, off: float, dt: float, mate: Vector3) -> Vector2:
	if absf(off) > 0.10:      # 要转身了：头先过去
		_pick = Vector3.ZERO
		_left = 0.8
		return Vector2(off, 0.0)
	_left -= dt
	if _left <= 0.0:
		var hold := 0.65 if _f.stage == "childhood" else (1.35 if _f.stage == "old" else 1.0)
		if _pick != Vector3.ZERO and _rng.randf() < 0.45:
			_pick = Vector3.ZERO
			_left = _rng.randf_range(1.2, 3.2) * hold
		else:
			_left = _rng.randf_range(1.1, 2.6) * hold
			if not _spy(face, mate, 0.5, 2.0):
				var way := -signf(_pick.x) if _pick.x != 0.0 and _rng.randf() < 0.7 else (1.0 if _rng.randf() < 0.5 else -1.0)
				_pick = Vector3(way * _rng.randf_range(0.40, 1.15), _rng.randf_range(-0.22, 0.05), 0.0)
	return _looking(face, mate)


## 挑一个真有东西的地方：对方，或者近处值得看的那几样。没得挑返回 false
func _spy(face: float, mate: Vector3, chance: float, wide: float) -> bool:
	_spot = Vector3.INF
	if mate.is_finite() and absf(_toward(mate, face).x) < wide and _rng.randf() < chance:
		_pick = Vector3(0.01, 0.0, 1.0)
		return true
	var near: Array = sights.filter(func(at: Vector3) -> bool: return at.distance_to(_f.position) < 14.0 and absf(_toward(at, face).x) < 1.5)
	if near.is_empty() or _rng.randf() < 0.35:
		return false
	_spot = near[_rng.randi() % near.size()]
	_pick = Vector3(0.01, 0.0, 0.0)
	return true


func _looking(face: float, mate: Vector3) -> Vector2:
	if _pick.z > 0.5:
		if mate.is_finite():
			return _toward(mate, face)
		_pick = Vector3.ZERO
	elif _spot.is_finite() and _pick != Vector3.ZERO:
		return _toward(_spot, face)
	return Vector2(_pick.x, _pick.y)
