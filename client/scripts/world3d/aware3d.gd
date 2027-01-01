extends RefCounted
## 街坊知道旁边有人：有人走过来抬头看一眼，认出来了点个头、笑一笑，又低头忙自己的；挡了道就往旁边让一步，等人过去再回来。
## 只在四面走的时候有（「stars」这一组里有主角才算，free_figure.gd 进去的）；横版的台上没有，一个数不变。
## 距离、快慢照真人（出处和数在 docs/MOTION.md「街坊」）：路上看人一眼半秒上下，近了反倒把眼睛挪开；擦肩最少隔八十公分；
## 横着让一步半米不到，前脚零点四秒，抬一两公分，后脚跟上。世界里的人放大了 1.3 倍，下面写的都是世界里的米。

const Gaze := preload("res://scripts/world3d/gaze3d.gd")
const FAR := 7.5               ## 走到这么近，可能远远瞟一眼
const NEAR := 3.1              ## 走到这么近，抬头看
const EARS := 1.7              ## 从背后来的，这么近才听见
const SIDE := 1.95             ## 眼角能看见多偏
const ROOM := 1.05             ## 擦身过去，两个人当中至少隔这么多
const STEP_T := 0.42           ## 迈一步几秒
const WALKS := ["", "gaze", "talk", "read"]      ## 正做这几样、又是站着的，才让得开路
const PLAY := ["hop", "kick", "pass", "exercise"]      ## 正玩着，只转脸不停手

var greet := 0.0               ## 打招呼打到几成（点头、笑）
var off := Vector3.ZERO        ## 让开了多远（世界里的米）
var _f: Node3D
var _gaze: RefCounted
var _rng := RandomNumberGenerator.new()
var _who: Node3D = null        ## 正看着谁
var _left := 0.0               ## 还看几秒
var _rest := 0.0               ## 看过了，歇几秒再看
var _seen := {}                ## 谁 → 离多近看过了：0 没看，1 远远瞟过，2 近前看过
var _hear := 0.0
var _nod := -1.0
var _wave := -1.0
var _was := {}                 ## 谁（实例号）→ 上一帧在哪
var _vel := {}
var _mine := Vector3.INF
var _home := Vector3.INF
var _set := Vector3.INF
var _to := Vector3.ZERO        ## 要让到哪
var _hold := 0.0               ## 让开了，等几秒再回去
var _feet := {}                ## 脚 → {at 世界里踩在哪, yaw, t 迈到第几秒（-1 没迈）, from, turn}
var _base := Transform3D.IDENTITY
var _still := 9.0
var _folded := 0.0
var _held := false             ## 这一帧两只脚踩着地，归这儿管


func _init(f: Node3D) -> void:
	_f = f
	_rng.seed = hash(str(f.look.get("model", ""))) + f.get_instance_id()
	_gaze = Gaze.new(f)
	_gaze.bound = true


## 摆好这一帧的姿势以后喊：p 是姿势，stars 是街上走动的主角
func apply(p: Dictionary, stars: Array, dt: float) -> void:
	_watch(stars, dt)
	var body: float = _f.global_rotation.y + float(_f._yaw)
	_gaze.see = _eye_of(_who) if _who != null else Vector3.INF
	_gaze.apply(p, body, body, dt)
	_hello(p, dt)
	_make_way(p, dt)
	_held = _stands(p)


## 走着的街坊（walk/folk.gd）：只认人、点头、笑，往哪看交给他自己的 eyes；让路归走路那边管。返回看哪一点
func meet(p: Dictionary, stars: Array, dt: float) -> Vector3:
	_watch(stars, dt)
	_hello(p, dt)
	if _who == null:
		return Vector3.INF
	var to := _flat(_who.global_position - _f.global_position)      # 擦过去了就不拧着脖子追
	return _eye_of(_who) if absf(angle_difference(float(_f._yaw), atan2(to.x, to.z))) < 1.7 else Vector3.INF


func _eye_of(n: Node3D) -> Vector3:
	return n.global_position + Vector3.UP * float(n.height) * n.scale.x * 0.92


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


# ======================================================================
# 看一眼
# ======================================================================

func _watch(stars: Array, dt: float) -> void:
	_rest = maxf(0.0, _rest - dt)
	_left -= dt
	var me: Vector3 = _f.global_position
	var body: float = _f.global_rotation.y + float(_f._yaw)
	# 一起坐在车上的，车走不算他走
	var drift := _flat(me - _mine) if _mine.is_finite() else Vector3.ZERO
	_mine = me
	var near: Node3D = null
	var best := FAR
	var ids := stars.map(func(n: Node3D) -> int: return n.get_instance_id())
	for book: Dictionary in [_was, _vel, _seen]:      # 走了的、收掉了的，不留着
		for id: int in book.keys():
			if not id in ids:
				book.erase(id)
	for n: Node3D in stars:
		var id := n.get_instance_id()
		var at := n.global_position
		var v: Vector3 = _vel.get(id, Vector3.ZERO)
		if _was.has(id) and dt > 0.0:
			var now := (_flat(at - (_was[id] as Vector3)) - (drift if drift.length() > dt else Vector3.ZERO)) / dt
			v = v.lerp(now if now.length() < 9.0 else Vector3.ZERO, 1.0 - exp(-dt * 9.0))
		_was[id] = at
		_vel[id] = v
		var d := _flat(at - me).length()
		if d > FAR + 1.5:
			_seen.erase(id)
			continue
		if d < best and absf(at.y - me.y) < 2.2:
			best = d
			near = n
	if not is_instance_valid(_who):
		_who = null
	if _who != null and (_left <= 0.0 or not _who in stars):
		_who = null
		_rest = _rng.randf_range(5.0, 11.0)
	if near == null or _f.asleep:
		_hear = 0.0
		return
	var side := absf(angle_difference(body, atan2(near.global_position.x - me.x, near.global_position.z - me.z)))
	var sees := side < SIDE
	_hear = _hear + dt if not sees and best < EARS else 0.0
	var key := near.get_instance_id()
	var did := int(_seen.get(key, 0))
	var coming := (_vel[key] as Vector3).dot(_flat(me - near.global_position).normalized()) > 0.25
	if best < NEAR and did < 2 and (sees or _hear > 0.5):
		_seen[key] = 2
		_look_at(near, _rng.randf_range(1.5, 2.6) * (1.5 if _f.stage == "childhood" else 1.0))
		_nod = -_rng.randf_range(0.25, 0.5)      # 先认出来，再点头
		if _f.stage == "childhood" or _rng.randf() < 0.25:
			_wave = -_rng.randf_range(0.35, 0.6)
	elif did == 0 and sees and coming:
		_seen[key] = 1
		if _rng.randf() < 0.6:
			_look_at(near, _rng.randf_range(0.45, 0.9))
	elif _who == null and _rest <= 0.0 and best < NEAR and sees:      # 人站着没走：过一阵再看一眼
		_look_at(near, _rng.randf_range(0.7, 1.8))


func _look_at(n: Node3D, long: float) -> void:
	_who = n
	_left = maxf(long, 0.45 + 0.3)       # 头转过去要零点三秒


## 点头、笑，手闲着的招招手
func _hello(p: Dictionary, dt: float) -> void:
	var close := _who != null and int(_seen.get(_who.get_instance_id(), 0)) == 2
	greet = move_toward(greet, 1.0 if close else 0.0, dt * (3.0 if close else 1.2))
	if _nod > -1.0:
		_nod += dt
		if _nod > 0.0:
			var dip := sin(PI * clampf(_nod / 0.52, 0.0, 1.0))
			_f._add(p, "neck", Vector3(0.17 * dip, 0.0, 0.0))
			_f._add(p, "head", Vector3(0.10 * dip, 0.0, 0.0))
			_f._add(p, "chest", Vector3(0.05 * dip * float(_f.stage == "old"), 0.0, 0.0))
		if _nod > 0.55:
			_nod = -1.0
	if greet > 0.0:
		p.smile = lerpf(float(p.get("smile", 0.0)), maxf(float(p.get("smile", 0.0)), 0.75), greet)
		p.brow_up = maxf(float(p.get("brow_up", 0.0)), 0.5 * greet)
		p.brow_knit = float(p.get("brow_knit", 0.0)) * (1.0 - greet)
		p.press = float(p.get("press", 0.0)) * (1.0 - greet)
	if _wave > -1.0:
		_wave += dt
		var busy: bool = p.has("prop") or p.has("tool") or not _f.loop in ["", "gaze", "talk", "sit"] or _f.emote != ""
		if _wave < 0.0 and busy:
			_wave = -1.0
		elif _wave > 0.0:
			var e := smoothstep(0.0, 0.38, _wave) * (1.0 - smoothstep(1.35, 1.8, _wave))
			var kid: bool = _f.stage == "childhood"
			var high := 0.10 if kid else -0.25
			var wag := sin(_wave * 12.5) * 0.16 * smoothstep(0.25, 0.45, _wave)
			_f._hand_over(p, -1.0, _f._on_head(Vector3(-1.75 - wag, high, 0.75)), Vector3(-0.10 - wag * 2.2, 0.98, 0.12), Vector3(0.10, 0.0, 1.0), Vector3(-1.0, -0.8, -0.1), "palm", "open", e)
			if kid:
				p.open = maxf(float(p.get("open", 0.0)), 0.35 * e)
		if _wave > 1.8:
			_wave = -1.0


# ======================================================================
# 让路
# ======================================================================

func _can_step(p: Dictionary) -> bool:
	return _f.loop in WALKS and _f.emote == "" and not _f.walking and not _f.asleep and _f.place.get("table") == null \
		and not _f.place.has("seat") and not p.has("own_stool") and float(p.get("squat", 0.0)) < 0.1 and _f.is_inside_tree()


func _make_way(p: Dictionary, dt: float) -> void:
	var at: Vector3 = _f.position
	if not _set.is_finite() or at.distance_to(_set) > 0.02:      # 头一回，或者别人把他挪了地方
		_home = at
		off = Vector3.ZERO
		_to = Vector3.ZERO
	_hold -= dt
	if _can_step(p):
		for id: int in _vel:
			_dodge(_flat((_was[id] as Vector3) - _f.global_position), _vel[id])
	if _hold <= 0.0 and _to != Vector3.ZERO and not _was.values().any(func(w: Vector3) -> bool: return _flat(w - (_f.global_position - off)).length() < 1.9):
		_to = Vector3.ZERO
	var go := _to - off
	var far := go.length()
	if far > 0.0005:
		# 起步、收步都软着来，快不过半米多一秒（真人横着让一步胯最快零点五三，放大 1.3 倍）
		off += go * minf(1.0, minf(0.85, far * 4.2 + 0.05) * dt / far)
	_set = _home + off
	_f.position = _set


## at 他在我哪边，v 他往哪走
func _dodge(at: Vector3, v: Vector3) -> void:
	var d := at.length()
	if d > 2.6 or _hold > 1.0 and _to != Vector3.ZERO:
		return
	var away := Vector3.ZERO
	var need := 0.0
	var pace := v.length()
	if pace > 0.5:
		var dir := v / pace
		var ahead := -at.dot(dir)                     # 我在他前头多远
		if ahead < -0.2 or ahead / pace > 1.35:
			return
		var miss := -(at + dir * ahead)               # 他走到跟前的时候，我在他哪边
		need = ROOM - miss.length()
		away = miss.normalized() if miss.length() > 0.12 else Vector3(dir.z, 0.0, -dir.x) * (1.0 if _rng.randf() < 0.5 else -1.0)
	elif d < 0.72:
		need = 0.85 - d
		away = -at.normalized() if d > 0.05 else Vector3.RIGHT
	if need < 0.12:
		return
	var long := clampf(need, 0.30, 0.56)
	for way: Vector3 in [away, -away] if pace > 0.5 and need > ROOM - 0.3 else [away]:
		if _free(way, long):
			_to = (off + way * long).limit_length(0.9)
			_hold = 2.0
			return


## 那边站得下吗：膝盖高、胸口高各探一条线
func _free(way: Vector3, long: float) -> bool:
	var space := _f.get_world_3d().direct_space_state
	for y: float in [0.35, 1.1]:
		var from: Vector3 = _f.global_position + Vector3.UP * y
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * (long + 0.36))).is_empty():
			return false
	return true


# ======================================================================
# 脚：人挪了、转了，脚踩在原地不动，差得多了一只一只迈过去
# ======================================================================

## 姿势过完弹簧、胯摆好以后喊：接在弹簧后头，踩住的脚才真踩得住
func feet(dt: float) -> void:
	var turn: float = (_f.j.root as Node3D).rotation.y
	var now: Transform3D = _f.transform * Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)
	var face := now.basis.get_euler().y
	var moved := now.origin.distance_to(_base.origin) > 0.0004 or absf(angle_difference(face, _base.basis.get_euler().y)) > 0.0012
	_still = 0.0 if moved else _still + dt
	var first_time := _base == Transform3D.IDENTITY
	var was := _base
	_base = now
	if not _held or first_time:
		_feet = {}
		return
	# 闲站着的（小孩站不住，大人也隔一会儿换个站法）：脚也是抬起来换地方，不在地上蹭
	var restless: bool = _f.loop == ""
	if _feet.is_empty() and not moved and not restless:
		return
	var rest := _to - off
	var k: float = _f.scale.x
	var want := {}
	var gap := {}
	for sg: float in [1.0, -1.0]:
		var f: Array = _f._foot_now("l" if sg > 0.0 else "r")
		if not _feet.has(sg):
			_feet[sg] = {"at": was * (f[0] as Vector3), "yaw": was.basis.get_euler().y + float(f[1]), "t": -1.0}
		want[sg] = [now * (f[0] as Vector3), face + float(f[1]), f[2], f[0]]
		var s: Dictionary = _feet[sg]
		gap[sg] = _flat((want[sg][0] as Vector3) + rest - (s.at as Vector3)).length() + absf(angle_difference(float(s.yaw), want[sg][1])) * 0.22 * k
	if float(_feet[1.0].t) < 0.0 and float(_feet[-1.0].t) < 0.0:
		var least := 0.17 if _still < 0.12 else 0.025
		# 往哪边去，哪边的脚先迈，不打绊
		var side: float = signf((now.basis.inverse() * rest).x) if rest.length() > 0.05 else 0.0
		var first: float = side if side != 0.0 and float(gap[side]) > least else (1.0 if float(gap[1.0]) >= float(gap[-1.0]) else -1.0)
		if float(gap[first]) > least:
			var s: Dictionary = _feet[first]
			s.t = 0.0
			s.from = s.at
			s.turn = s.yaw
		elif _still >= 0.12 and not restless:
			_feet = {}
			return
	var inv := now.affine_inverse()
	var at := {}
	for sg: float in [1.0, -1.0]:
		var s: Dictionary = _feet[sg]
		var lift := 0.0
		if float(s.t) >= 0.0:
			s.t += dt
			var u := clampf(float(s.t) / STEP_T, 0.0, 1.0)
			var w := u * u * (3.0 - 2.0 * u)
			s.at = (s.from as Vector3).lerp((want[sg][0] as Vector3) + rest, w)
			s.yaw = float(s.turn) + angle_difference(float(s.turn), want[sg][1]) * w
			lift = sin(PI * u) * (0.030 if _f.stage != "childhood" else 0.050) * float(_f.height)
			if u >= 1.0:
				s.t = -1.0
		var goal := inv * (s.at as Vector3)
		goal.y = (want[sg][3] as Vector3).y + lift
		at[sg] = goal
	_plant(at, want, face)


## 两只脚踩到 at，胯够不着就落低一点
func _plant(at: Dictionary, want: Dictionary, face: float) -> void:
	var hips: Node3D = _f.j.hips
	var q := {"hips": _f._pose.get("hips", Vector3.ZERO), "x": hips.position.x, "y": hips.position.y - float(_f._hip_y), "z": hips.position.z}
	var most: float = (float(_f._spec.thigh) + float(_f._spec.shin)) * 0.995
	var drop := 0.0
	for sg: float in at:
		var d: Vector3 = hips.position + Basis.from_euler(q.hips) * _f._leg_at(sg) - (at[sg] as Vector3)
		drop = maxf(drop, d.y - sqrt(maxf(most * most - d.x * d.x - d.z * d.z, 0.0)))
	hips.position.y -= drop
	q.y = float(q.y) - drop
	for sg: float in at:
		var n := "l" if sg > 0.0 else "r"
		_f._leg_ik(q, n, sg, at[sg], float(want[sg][2]), sg * wrapf(float(_feet[sg].yaw) - face, -PI, PI))
		for w: String in ["th_", "kn_", "an_"]:
			(_f.j[w + n] as Node3D).rotation = q[w + n]


## 走近了后背才有褶子，六米外就看不出了，不算
func folds() -> void:
	if not _f._worn.has("cloth"):
		return
	var d := 99.0
	for at: Vector3 in _was.values():
		d = minf(d, _flat(at - _f.global_position).length())
	var k := (1.0 - smoothstep(4.5, 6.5, d)) * (0.40 if str(_f.look.get("season", "")) == "winter" else 0.65)
	if k > 0.0 or _folded > 0.0:
		_f._fold_back(k)
	_folded = k


func _stands(p: Dictionary) -> bool:
	return not _f.walking and not _f.asleep and not _f.place.has("seat") and not p.has("own_stool") and float(p.get("squat", 0.0)) < 0.1 and not _f.loop in PLAY
